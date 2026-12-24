class_name PlayerJet
extends Aircraft
## Keyboard/mouse pilot. Mouse mode treats cursor offset from screen centre as
## a spring-centred stick; the keyboard always works as a fallback.

var mouse_fly := false
var stick := Vector2.ZERO
var msg := ""
var msg_t := 0.0
var kills := 0
var _mouse := Vector2.ZERO
var auto := ""            # scripted pilot used by the test harness
var active := true        # false while parked and waiting for a pilot
## Nobody in the seat, in the air: the crew is up and about inside.
var unattended := false
var pod: Node = null      # targeting pod, supplies the gunship aim point
var _auto_t := 0.0
var turn_speed := 250.0    # entry speed the turn test holds
var hover_alt := 900.0     # height the scripted hover holds
var _dash_alt := 1000.0
var bank_deg := 0.0
var orbit_alt := 2500.0
## Leaving: where it started from, and how far off it is taken away.
var _depart_from := Vector3.INF
const DEPART_GONE := 4000.0
var orbit_speed := 120.0

func _ready() -> void:
	add_to_group("hittable")
	add_to_group("player")
	throttle = 0.0

func hit_radius() -> float:
	return 8.0

func _unhandled_input(e: InputEvent) -> void:
	if not alive:
		return
	# Not while ALT is held: the mouse is looking around then, or slewing the
	# sensor head. It flew the aeroplane as well, so aiming the pod with the
	# mouse stick on rolled the jet and broke the altitude hold.
	if e is InputEventMouseMotion and mouse_fly \
			and not Input.is_action_pressed(&"freelook"):
		var vp := get_viewport().get_visible_rect().size
		_mouse += Sim.mouse_rel(e as InputEventMouseMotion) / (vp.y * 0.42)
		_mouse.x = clampf(_mouse.x, -1.0, 1.0)
		_mouse.y = clampf(_mouse.y, -1.0, 1.0)

func _pilot(delta: float) -> void:
	msg_t = maxf(msg_t - delta, 0.0)
	if not active and unattended:
		# Up out of the seat in the air: it flies on, on the autopilot, until
		# somebody sits down again.
		if ap_mode == "":
			set_autopilot("hold")
		update_refuel(delta)
		fly_autopilot(delta)
		if ap_mode != "land":
			wheel_brake = false
		return
	if not active:
		throttle = 0.0
		in_pitch = 0.0
		in_roll = 0.0
		in_yaw = 0.0
		wheel_brake = true
		return
	if auto != "":
		_auto_pilot(delta)
		return
	if Sim.tapped(&"mouse_fly"):
		mouse_fly = not mouse_fly
		_mouse = Vector2.ZERO
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mouse_fly else Input.MOUSE_MODE_VISIBLE
		say("mouse stick " + ("ON" if mouse_fly else "OFF"))

	var kp := Sim.strength(&"pitch_up") - Sim.strength(&"pitch_down")
	var kr := Sim.strength(&"roll_right") - Sim.strength(&"roll_left")
	var target_stick := Vector2(kr, kp)
	if mouse_fly:
		target_stick = Vector2(clampf(_mouse.x + kr, -1, 1), clampf(-_mouse.y + kp, -1, 1))
		_mouse = _mouse.lerp(Vector2.ZERO, delta * 0.9)
	var rate := 7.5 if not mouse_fly else 14.0
	# Roll on its own, slower clock. A key is all or nothing, and at the pitch
	# axis's rate a tap of A or D was most of full aileron in a tenth of a
	# second on an aeroplane that rolls two hundred degrees a second: the wing
	# was down before the hand had finished pressing. Pitch has the airframe's
	# own inertia and the g limiter between the stick and the result; roll has
	# almost nothing, so the lag has to be here.
	var roll_rate := 3.6 if not mouse_fly else 9.0
	stick.x = lerpf(stick.x, target_stick.x, clampf(delta * roll_rate, 0.0, 1.0))
	stick.y = lerpf(stick.y, target_stick.y, clampf(delta * rate, 0.0, 1.0))
	in_roll = stick.x
	in_pitch = stick.y
	in_yaw = Sim.strength(&"yaw_right") - Sim.strength(&"yaw_left")

	var t := Sim.strength(&"throttle_up") - Sim.strength(&"throttle_down")
	throttle = clampf(throttle + t * delta * 0.55, 0.0, 1.0)
	# The autopilot has the stick unless the pilot takes it back. Taking hold of
	# it is the disconnect — there is no separate button to remember.
	if autopilot_on():
		if autopilot_interrupted(in_pitch, in_roll, in_yaw) or absf(t) > 0.01:
			set_autopilot("")
		else:
			fly_autopilot(delta)
	if not autopilot_on():
		_hover_assist(delta, t)
	# Fuel goes in whenever the boom or the basket can reach you: there is no
	# switch, the receptacle opens by itself in trail. Sitting still on the ground gets you rearmed instead.
	update_refuel(delta)
	update_ground_service(delta)
	# The autoland works the brakes itself, down the slope and on the rollout.
	if ap_mode != "land":
		airbrake = Sim.held(&"brakes") and not on_ground
		wheel_brake = Sim.held(&"brakes") and on_ground

	if Sim.tapped(&"gear"):
		if on_ground and gear_down:
			say("gear locked down — weight on wheels")
		else:
			toggle_gear()
			say("gear " + ("down" if gear_down else "up"))
	if Sim.tapped(&"flaps"):
		flaps = 0.0 if flaps > 0.5 else 1.0
		say("flaps " + ("down" if flaps > 0.5 else "up"))
	if Sim.tapped(&"bay"):
		if bays.values().any(func(b): return b["kind"] == "internal"):
			var opening := not any_bay_open()
			set_bays(opening)
			say("weapon bay " + ("opening" if opening else "closing"))
		elif has_hold():
			toggle_ramp()
			say("cargo ramp " + ("opening" if ramp_open else "closing"))
		else:
			say("no internal bays on this airframe")
	if Sim.tapped(&"assist"):
		assist = not assist
		Sim.assist = assist
		Sim.save_settings()
		say("fly-by-wire " + ("ON" if assist else "OFF — you are on your own"))
	if Sim.tapped(&"cycle_weapon"):
		cycle_weapon()
		_announce_weapon()
	for i in 8:
		if Sim.tapped(StringName("weapon_%d" % (i + 1))):
			if i < weapon_types.size():
				set_weapon(i)
				_announce_weapon()
			else:
				say("no station %d on this jet" % (i + 1))
	if Sim.tapped(&"cycle_target") \
			and not (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)):
		cycle_target()
		lock_presses_seen += 1
	if Sim.tapped(&"chaff"):
		drop_chaff()
	if Sim.tapped(&"flare"):
		if flares > 0:
			drop_flare()
		else:
			say("out of flares")
	if is_gunship_weapon(current_weapon()) and not Sim.ui_modal:
		if Sim.held(&"gun") or Sim.held(&"fire"):
			var aim := gunship_aim()
			if aim != Vector3.INF:
				battery.fire(get_tree().current_scene, aim)
			else:
				say("no aim point — ALT+right click for the pod, CTRL+T to designate")
	elif (Sim.held(&"gun") or Sim.held(&"fire")) and current_weapon() == "gun" \
			and not Sim.ui_modal:
		# Held, on either control. The trigger only fired the gun on the *tap*,
		# so with the gun selected and the trigger squeezed you got one burst
		# and nothing more until you let go and pulled again -- five seconds of
		# ammunition delivered four rounds at a time.
		if not fire_gun(get_tree().current_scene) and ammo <= 0:
			say("gun dry")
	if Sim.tapped(&"fire") and not Sim.ui_modal:
		if current_weapon() == "gun":
			pass                          # already firing, above, for as long as it is held
		else:
			var r := fire()
			if r == "":
				say("%s away" % WeaponSpec.get_spec(current_weapon())["short"])
			else:
				say(r)

## Where the battery is shooting: the pod point if it has one, otherwise a
## ray out of the left beam onto the ground.
func gunship_aim() -> Vector3:
	if pod != null and is_instance_valid(pod) and pod.active:
		var p: Vector3 = pod.aim_point()
		if p != Vector3.INF:
			return p
	var origin := global_position
	var dir := (-global_transform.basis.x - global_transform.basis.y * 1.4).normalized()
	var t := 40.0
	while t < 12000.0:
		var q := origin + dir * t
		if q.y <= Sim.height_at(q.x, q.z):
			return q
		t += 30.0
	return Vector3.INF

func _announce_weapon() -> void:
	var w := current_weapon()
	if w == "gun":
		say("gun selected — %d rounds" % ammo)
		return
	if is_gunship_weapon(w):
		say("%s selected" % weapon_label(w))
		return
	var ws := WeaponSpec.get_spec(w)
	var extra := ""
	if not any_bay_open() and bays.values().any(func(b): return b["kind"] == "internal"):
		extra = "  (press B to open the bay)"
	say("%s selected — %d left%s" % [ws["name"], count_remaining(w), extra])

## Threshold speed: 1.3 times the stall speed at the current weight, in knots
## indicated, which is what every approach in aviation is actually flown at.
func ref_speed_kt() -> float:
	var cl_max: float = spec["cl_alpha"] * spec["cl_max_aoa"] + float(spec.get("flap_cl", 0.42))
	var w: float = mass * 9.81
	var v_stall := sqrt(2.0 * w / (1.225 * spec["wing_area"] * maxf(cl_max, 0.4)))
	return v_stall * 1.3 * 1.94384

## Kilometres of final this aeroplane needs to come down from `entry_ms` to
## its approach speed, with gear and flap out and the throttle closed, on the
## three degree slope.
##
## Clean drag is all a heavy has to slow down with, and the slope is pushing it
## along at g sin 3: an airliner loses a knot in the time a fighter loses five.
## A twelve kilometre final for everything gave the fighters plenty and put the
## transports over the fence still forty knots fast.
func final_length(entry_ms: float) -> float:
	var want: float = ref_speed_kt() * 1.08 / 1.94384 + 2.0
	var g := 9.81
	var gam := deg_to_rad(Airbase.GLIDE)
	var w := mass * g * cos(gam)
	var s_area: float = spec["wing_area"]
	var k := 1.0 / (PI * float(spec["aspect"]) * float(spec["oswald"]))
	var v := entry_ms
	var run := 0.0
	const DT := 0.25
	while v > want and run < 60000.0:
		var q := 0.6125 * v * v
		var cl := w / (q * s_area)
		var cd: float = float(spec["cd0"]) + cl * cl * k + 0.054
		var a := q * s_area * cd / mass - g * sin(gam)
		if a <= 0.02:
			return 60000.0
		v -= a * DT
		run += v * DT
	# and settled at it a few kilometres before the threshold, not on it
	return run + 4000.0

## How many T presses actually reached the handler, for the harness.
var lock_presses_seen := 0

func cycle_target() -> void:
	var w := current_weapon()
	var ws := WeaponSpec.get_spec(w if w != "gun" else "aim9")
	# A bomb looks for things on the surface. Shipping is on the surface too,
	# and searching only "ground_targets" meant a warship could be locked with a
	# missile selected and became invisible the moment you reached for a bomb.
	var cand: Array = []
	var groups := ["hittable"]
	var air_only: bool = Aircraft.is_air_to_air(w)
	if String(ws["kind"]) == "bomb":
		groups = ["ground_targets", "ships"]
	for grp in groups:
		for n in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(n) or n == self:
				continue
			# An explicit hostile team, not merely the absence of a friendly
			# one. The carrier carries no `team` at all and sits in "hittable",
			# so it passed this test and the radar cycled onto your own ship.
			if not ("team" in n) or int(n.team) == team:
				continue
			if n.is_in_group("no_lock"):
				continue
			if n.has_method("is_alive") and not n.is_alive():
				continue
			# an air-to-air round is only offered things in the air
			if air_only and not Aircraft.is_airborne(n):
				continue
			if not cand.has(n):
				cand.append(n)
	if cand.is_empty() and (air_only or _own_spots(INF).is_empty()):
		say("no targets")
		target = null
		return
	if Sim.debug_weapons:
		print("[lock] %d hostile(s) in the world" % cand.size())
	# Ranked by where you are looking and then by range: see `target_cost`.
	var look := view_dir()
	var reach: float = float(Sim.RADAR_RANGES[Sim.radar_range_idx])
	var cost := func(n: Node3D) -> float:
		return target_cost(n, look, reach)
	cand = cand.filter(func(n): return \
		global_position.distance_to(n.global_position) < Sim.radar_reach(reach, n))
	# Terrain masking. A radar cannot see through a mountain: a contact in the
	# next valley is not a lock, and something sitting behind a ridge is hidden
	# until one of you comes up. Anything within a couple of kilometres stays
	# available so a target does not blink out as it crosses a hedge.
	var visible_now: Array = cand.filter(func(n): return \
		global_position.distance_to(n.global_position) < 2000.0 \
		or Sim.line_of_sight(global_position + Vector3(0, 4, 0),
			(n as Node3D).global_position + Vector3(0, 4, 0), 250.0))
	if Sim.debug_weapons:
		print("[lock] %d within radar range, %d of those not terrain masked" % [
			cand.size(), visible_now.size()])
	if not visible_now.is_empty():
		cand = visible_now
	else:
		cand = []
	# And our own laser spot, which is a mark rather than a contact: it is on
	# our side, so the hostile test above throws it out, and the pod is what is
	# looking at it, so terrain between it and the radar is beside the point.
	for sp in ([] if air_only else _own_spots(reach)):
		cand.append(sp)
	if cand.is_empty():
		say("no radar contacts — terrain masked")
		target = null
		return
	if Sim.debug_weapons:
		print("[lock] %d candidate(s) survived: reach %.0f km, weapon %s" % [
			cand.size(), reach * 0.001, w])
	_next_target(cand, cost)
	var d := global_position.distance_to(target.global_position) * 0.001
	say("target %s  %.1f km" % [Sim.label_of(target).left(18), d])

func on_weapon_hit(what: Node, _wid: String) -> void:
	if what.has_method("is_alive") and not what.is_alive():
		return
	say("splash")

func say(t: String) -> void:
	msg = t
	msg_t = 3.2

func explode(with_pilot := true) -> void:
	if alive:
		if abandoned:
			Sim.report("your aircraft has come down", Sim.Ev.INFO)
		else:
			Sim.report("AIRCRAFT DESTROYED", Sim.Ev.BAD)
	super.explode(with_pilot)


# ---------------------------------------------------------------------------
## Scripted pilot: flies a circuit without a human. Used by the command line
## test harness and available as a demo.
func _auto_pilot(delta: float) -> void:
	_auto_t += delta
	var _kias := ias * 1.94384
	match auto:
		"depart":
			# done: wings level, climbing away, and gone once it is well off
			if _depart_from == Vector3.INF:
				_depart_from = global_position
			var bd := global_transform.basis
			var bank_d := atan2(-bd.x.y, bd.y.y)
			in_roll = clampf(-bank_d * 1.6 - angular_velocity.dot(-bd.z) * 0.9, -1.0, 1.0)
			in_yaw = 0.0
			in_pitch = clampf((8.0 - linear_velocity.y) * 0.05 + 0.08, -0.3, 0.5)
			throttle = 1.0
			if global_position.distance_to(_depart_from) > DEPART_GONE:
				queue_free()
		"takeoff":
			throttle = 1.0
			wheel_brake = _auto_t < 1.0
			if on_ground:
				flaps = 1.0
				in_pitch = 0.6 if ias > rotate_speed() else 0.0
				in_roll = 0.0
				in_yaw = clampf(-global_position.x * 0.05 - linear_velocity.x * 0.2, -0.5, 0.5)
			else:
				in_yaw = 0.0
				if agl > 40.0:
					gear_down = false
					flaps = 0.0
				if global_position.y < 550.0:
					_hold_pitch(14.0, 0.0)
				else:
					_hold(900.0, 0.0, 250.0)
		"land":
			_fly_approach()
		"fight":
			set_bays(true)
			if missile_warn > 0.0:
				# break into the missile and pump flares
				drop_flare()
				throttle = 1.0
				in_roll = 1.0
				in_pitch = 0.85
				in_yaw = 0.0
				return
			if target == null or not is_instance_valid(target) \
					or (target.has_method("is_alive") and not target.is_alive()):
				cycle_target()
			if target and is_instance_valid(target):
				var rel: Vector3 = target.global_position - global_position
				_hold_pitch(clampf(rad_to_deg(asin(clampf(rel.normalized().y, -1, 1))), -15.0, 20.0),
					rad_to_deg(atan2(rel.x, -rel.z)))
				throttle = 0.9
				var d := rel.length()
				var ang := rad_to_deg((-global_transform.basis.z).angle_to(rel))
				# Pick by range, then fall back to whatever is actually left.
				# Choosing the weapon and deciding to shoot were separate before,
				# so it emptied the Sidewinder rails at seven miles where they
				# cannot reach, then spent the rest of the fight pulling the
				# trigger on a rail with nothing on it.
				var want := "aim120" if d > 8000.0 else "aim9"
				if count_remaining(want) <= 0:
					want = "aim9" if want == "aim120" else "aim120"
				var reach := 22000.0 if want == "aim120" else 8000.0
				if ang < 12.0 and d < reach and fire_cd <= 0.0 \
						and count_remaining(want) > 0:
					selected = maxi(weapon_types.find(want), 0)
					var res := fire()
					if res != "":
						say(res)
				if d < 1200.0 and ang < 4.0:
					fire_gun(get_tree().current_scene)
			else:
				_hold(4000.0, 0.0, 250.0)
		"dash":
			# full burner, hold altitude, let it run out to its top speed
			throttle = 1.0
			_hold(_dash_alt, 0.0, 9999.0)
			throttle = 1.0
		"bank":
			# hold a commanded bank angle with the stick centred in pitch, so the
			# only thing acting on the flight path is where the lift vector points
			throttle = 0.72
			var b := global_transform.basis
			var bank := atan2(-b.x.y, b.y.y)
			in_roll = clampf((deg_to_rad(bank_deg) - bank) * 2.0, -1.0, 1.0)
			in_pitch = 0.0
			in_yaw = 0.0
		"turn":
			# Sustained turn: roll to the commanded bank and hold full aft stick,
			# with the throttle trimming to hold the entry speed. Leaving the
			# burner in instead just accelerates out of the turn, which measures
			# nothing -- the jet ends up at Mach 2 pulling the same g at a third
			# of the turn rate.
			throttle = clampf(0.5 + (turn_speed - linear_velocity.length()) * 0.03,
				0.0, 1.0)
			var tb := global_transform.basis
			var tbank := atan2(-tb.x.y, tb.y.y)
			in_roll = clampf((deg_to_rad(bank_deg) - tbank) * 2.2, -1.0, 1.0)
			in_pitch = 1.0 if _auto_t > 2.0 else 0.0
			in_yaw = 0.0
		"tumble":
			# through every attitude there is: continuous roll with the nose
			# tracing a loop, so the camera meets inverted flight, the vertical
			# and everything between
			throttle = 1.0
			in_roll = 1.0
			in_pitch = 0.55 + 0.45 * sin(_auto_t * 0.7)
			in_yaw = 0.0
		"hold":
			pass          # the harness drives the stick directly
		"hover":
			# Convert first, then add power. Swivelling the nozzle with the
			# throttle already open just accelerates the aeroplane down the
			# runway while the doors are still moving.
			hover_cmd = true
			in_roll = 0.0
			in_yaw = 0.0
			if jetborne < 0.98:
				throttle = 0.0
				in_pitch = 0.0
			else:
				# throttle is now a height lever
				throttle = clampf(0.62 + (hover_alt - global_position.y) * 0.05
					- linear_velocity.y * 0.11, 0.0, 1.0)
				# and the nose comes up to kill any drift, not down
				var fwd_v: float = linear_velocity.dot(-global_transform.basis.z)
				in_pitch = clampf(fwd_v * 0.06, -0.4, 0.4)
		"orbit":
			# left hand pylon turn: what the aircraft does while the crew is aft
			# working the guns
			var b := global_transform.basis
			var bank := atan2(-b.x.y, b.y.y)
			var want_bank := deg_to_rad(-24.0)
			# Round the mark, when the sensor is holding one. A fixed bank
			# circles wherever the aeroplane happened to be, so the mark swept
			# through the battery's arc once a lap and sat outside it the rest
			# of the time -- the guns can only train forty-five degrees either
			# side of the port beam.
			var mark := _orbit_mark()
			in_yaw = 0.0
			if mark != Vector3.INF:
				want_bank = _pylon_bank(mark)
				# The rudder keeps the mark on the beam; the bank only holds
				# the circle. Everything was done with roll, so every small
				# drift of the mark fore or aft was a change of bank, and the
				# aeroplane spent the whole orbit rocking from one to another
				# with the sight swinging under the gunner's hand. Positive is
				# nose right: the mark drawing ahead wants the turn eased.
				in_yaw = clampf(_pylon_err * 1.4, -0.6, 0.6)
			# and against its own rate of roll, so it settles on a bank
			# instead of wallowing through it
			var roll_rate: float = angular_velocity.dot(-b.z)
			in_roll = clampf((want_bank - bank) * 1.6 - roll_rate * 0.9, -1.0, 1.0)
			var err := orbit_alt - global_position.y
			var want_vs := clampf(err * 0.16, -12.0, 12.0)
			in_pitch = clampf((want_vs - linear_velocity.y) * 0.09 + 0.10, -0.4, 0.6)
			throttle = clampf(0.45 + (orbit_speed - linear_velocity.length()) * 0.02, 0.1, 1.0)
		"wait":
			throttle = 0.0
			in_pitch = 0.0
			in_roll = 0.0
			in_yaw = 0.0
			wheel_brake = true
		_:
			throttle = 0.75
			_hold(2000.0, 0.0, 240.0)

## The point the gunner is working, if there is one: an area or a point track.
## Slewing is not a mark -- the sight is being moved, and an orbit chasing it
## would chase the gunner's hand.
func _orbit_mark() -> Vector3:
	if pod == null or not is_instance_valid(pod) or not bool(pod.get("active")):
		return Vector3.INF
	if int(pod.get("mode")) == SensorPod.SLEW:
		return Vector3.INF
	return pod.call("aim_point")

## Bank for a left-hand pylon turn about `mark`: whatever holds this range at
## this speed, tightened while the mark is falling behind the port beam -- too
## little bank, the circle is wider than the range -- and eased off while it is
## drawing ahead, so it settles abeam, where the battery points.
var _pylon_err := 0.0

func _pylon_bank(mark: Vector3) -> float:
	var to := mark - global_position
	to.y = 0.0
	var r: float = maxf(to.length(), 1.0)
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	var port := -global_transform.basis.x
	port.y = 0.0
	if fwd.length() < 0.01 or port.length() < 0.01:
		return deg_to_rad(-24.0)
	# zero with the mark on the port beam, positive ahead of it, negative behind
	var ahead: float = atan2(to.dot(fwd.normalized()), to.dot(port.normalized()))
	var v: float = maxf(Vector2(linear_velocity.x, linear_velocity.z).length(), 30.0)
	var hold: float = atan(v * v / (9.81 * r))
	# And at a range the guns can work. Held at whatever range it started, a
	# mark designated nine kilometres out stayed nine kilometres out, where the
	# 105 has to be laid seventeen degrees above the horizon to reach it and
	# the mount stops at five. A gunship works from about as far out as it is
	# high: too far, and the mark is carried ahead of the beam so the circle
	# spirals in; too close, behind it so the circle opens out.
	var above: float = maxf(global_position.y - Sim.height_at(mark.x, mark.z), 300.0)
	# ...but never tighter than the aeroplane can actually fly at this speed
	# with bank left over to steer with. Asked for a circle it could not hold,
	# it sat at the stop, overshot, and swung wide for half a lap at a time.
	var r_fly: float = v * v / (9.81 * tan(deg_to_rad(28.0)))
	#
	# Twice its height out, and never inside three kilometres. At 1.2 times
	# and a floor of fifteen hundred metres the circle was as tight as the
	# aeroplane could fly at all: held at the bank stop the whole way round
	# with nothing left to correct with. At three kilometres and a hundred
	# metres a second it is nineteen degrees of bank and a lap in three minutes.
	var r0: float = maxf(clampf(above * 2.0, 3000.0, 5000.0), r_fly)
	var want_ahead: float = clampf((r - r0) / r0, -0.5, 1.0) * deg_to_rad(60.0)
	_pylon_err = ahead - want_ahead
	# Right bank allowed too, a little: with the mark dead ahead the way round
	# to having it on the port bow is a turn to starboard, and a left-only
	# orbit flew straight over it and took a whole lap to come back.
	var want: float = clampf(hold - (ahead - want_ahead) * 0.5,
		deg_to_rad(-25.0), deg_to_rad(35.0))
	return -want

func _pitch_deg() -> float:
	return rad_to_deg(asin(clampf(-global_transform.basis.z.y, -1.0, 1.0)))

func _bank() -> float:
	var b := global_transform.basis
	return atan2(-b.x.y, b.y.y)

## Hold a pitch attitude and wings level on the given heading. `max_bank`, if
## given, is the most bank a turn may use: the default is kept small for a
## steady approach, which on a transport is a six kilometre turning circle.
func _hold_pitch(deg: float, hdg_deg: float, max_bank := 0.0) -> void:
	in_pitch = clampf((deg - _pitch_deg()) * 0.09, -0.6, 0.9)
	var fwd := -global_transform.basis.z
	var hdg := rad_to_deg(atan2(fwd.x, -fwd.z))
	var herr := wrapf(hdg_deg - hdg, -180.0, 180.0)
	# Bank authority has to match the aeroplane. Commanding 43 degrees on a
	# transport that rolls at 0.95 rad/s means the correction is still going in
	# long after it was needed, and the approach turns into a 1.5 Hz wallow.
	var auth: float = clampf(float(spec["max_roll_rate"]) / 4.1, 0.22, 1.0)
	var lim: float = maxf(0.75 * auth, deg_to_rad(max_bank))
	var want_bank := clampf(deg_to_rad(herr * 2.5 * auth), -lim, lim)
	# Damp on measured roll rate as well as bank error. Without it a large
	# aeroplane, which cannot roll anywhere near as fast as the loop expects,
	# overshoots every correction and wallows through plus and minus forty
	# degrees all the way down the approach.
	var roll_rate: float = angular_velocity.dot(-global_transform.basis.z)
	in_roll = clampf((want_bank - _bank()) * 1.8 - roll_rate * (0.8 / auth), -1.0, 1.0)
	in_yaw = 0.0

func _hold(alt: float, hdg_deg: float, spd: float, max_bank := 0.0) -> void:
	var err := alt - global_position.y
	var want_pitch := clampf(err * 0.02 - linear_velocity.y * 0.9, -12.0, 15.0)
	_hold_pitch(want_pitch, hdg_deg, max_bank)
	throttle = clampf(0.45 + (spd - linear_velocity.length()) * 0.02, 0.0, 1.0)

## The field this approach is flown to: whoever called the aircraft in sets
## it, and otherwise it is the home aerodrome.
var approach_base: Node3D = null
## The sink rate the flare began from; negative until it has.
var _flare_sink := -1.0

## Where the runway is, as a transform: the approach is flown in its frame.
##
## It was flown in the world's. That is the same thing only while the field is
## at sea level, and they no longer are: every one stands on its own ground. At
## a field three hundred metres up the slope "three degrees to the threshold"
## was aimed at a point three hundred metres under the concrete, so the traffic
## came down through the hills short of the runway at full descent rate.
func _approach_frame() -> Transform3D:
	if not is_instance_valid(approach_base):
		var sc := get_tree().current_scene
		var b: Variant = sc.get("base") if sc != null else null
		approach_base = b as Node3D if b is Node3D else null
	if is_instance_valid(approach_base):
		return approach_base.global_transform
	return Transform3D.IDENTITY

## Fly the 3 degree slope to runway 36 and flare. `frame_in` is the runway's
## frame turned to land toward local -z (`Airbase.landing_frame`); by default,
## runway 36 of the field this aircraft was called in to.
func _fly_approach(frame_in: Variant = null) -> void:
	var frame: Transform3D = frame_in if frame_in is Transform3D else _approach_frame()
	var p: Vector3 = frame.affine_inverse() * global_position
	var lv: Vector3 = frame.basis.inverse() * linear_velocity
	var d := Vector2(p.x, p.z - Airbase.AIM_Z).length()
	gear_down = true
	flaps = 1.0
	if on_ground:
		throttle = 0.0
		wheel_brake = linear_velocity.length() < 70.0
		airbrake = true
		in_pitch = clampf(0.3 - linear_velocity.length() * 0.006, -0.3, 0.4)
		in_roll = 0.0
		in_yaw = clampf(-p.x * 0.04 - lv.x * 0.15, -0.5, 0.5)
		return
	# The slope is referenced to the threshold, not to the aiming point. Flown
	# straight at the aim point the aeroplane is only eighteen metres up three
	# hundred metres out, so the flare begins before the runway and the wheels
	# arrive on the threshold lip: measured, an F-22 touching at z=+1474 with
	# the paved surface ending at 1500, hard, and reported as a landing off the
	# paved surface because a few metres either way put it outside. A real three
	# degree approach crosses the threshold at fifty feet and touches down in
	# the zone beyond it, which is what the bias buys.
	var want_y: float = maxf((d + Airbase.THRESH_BIAS) * tan(deg_to_rad(Airbase.GLIDE)), 0.0)
	var err := want_y - p.y
	# The slope's own sink rate, fed forward: chased on height error alone the
	# aeroplane always lags a descending path, and an airliner rode the whole
	# final fifty metres over it.
	var slope_vs: float = lv.z * tan(deg_to_rad(Airbase.GLIDE)) if p.z > Airbase.AIM_Z and lv.z < 0.0 else 0.0
	var want_vs := clampf(err * 0.28 + slope_vs, -8.0, 6.0)
	# Flare on HEIGHT, not on a fixed sink rate. The old law commanded a steady
	# -0.7 m/s from the moment the aim point was inside 260 m, which is 13.6 m
	# up on a three degree slope: nineteen seconds in the air and most of a
	# kilometre of runway floating. Anything that could not out-sink its own
	# autothrottle simply flew the length of the runway and went around. Sink
	# proportional to height arrives at the ground promptly and still touches
	# down at half a metre a second.
	var flaring := p.y < 26.0
	var want_pitch := clampf((want_vs - lv.y) * 1.1 + 3.0, -6.0, 11.0)
	if flaring:
		# Begun higher and shallower than it was. At 18 m the old law commanded
		# the eight metres a second the aeroplane was already doing, so there
		# was nothing left to arrest and a fighter arrived at 7.9 m/s — a hard
		# landing every time. Starting at 26 m with a gentler gradient gives the
		# elevator, which is clamped at eleven degrees, time to do the work.
		#
		# Never more sink than it came down the slope with, and steered from
		# the attitude it has. The flare asked for 0.28 m/s per metre of height
		# -- seven at the top, more than a slow approach is doing -- around a
		# fixed three degrees: a delta riding the slope at nine and a half
		# degrees nose up was pushed over to one, sank at seven and a half,
		# and was still sinking at seven when it reached the runway.
		if _flare_sink < 0.0:
			_flare_sink = maxf(-lv.y, 0.55)
		want_vs = -clampf(p.y * 0.28, 0.55, _flare_sink)
		want_pitch = clampf(_pitch_deg() + (want_vs - lv.y) * 2.0, -2.0, 11.0)
	else:
		_flare_sink = -1.0
	# a heading off the runway's centreline, then turned into the world's
	var hdg_err := clampf(-p.x * 0.10 - lv.x * 0.6, -14.0, 14.0)
	var steer: Vector3 = frame.basis * Vector3(sin(deg_to_rad(hdg_err)), 0.0,
		-cos(deg_to_rad(hdg_err)))
	_hold_pitch(want_pitch, rad_to_deg(atan2(steer.x, -steer.z)))
	# Approach speed comes from the airframe, not a number. A fixed 160 kt was
	# fine for one weight and wrong for every other: fly a light jet at it and
	# there is so much surplus lift that it climbs away at idle rather than
	# coming down the slope.
	var want_kt: float = ref_speed_kt() * (1.08 if d > 900.0 else 1.0)
	# Thrust flies the path as well as the speed. On a heavy aeroplane the
	# elevator alone cannot buy a steeper descent while the autothrottle is busy
	# holding the speed it just lost: the two settle against each other and the
	# approach arrives high. Feeding the glide slope error into the throttle is
	# what actually brings it down, and it does nothing on an aircraft that is
	# already on slope.
	throttle = clampf(0.30 + (want_kt / 1.94384 - ias) * 0.045
		+ clampf(err, -80.0, 80.0) * 0.005, 0.0, 1.0)
	if flaring:
		# Closed at the very end rather than the moment the flare begins. A
		# fighter on approach is holding a lot of its weight on thrust; taking
		# it all away twenty-five metres up simply drops the aeroplane onto the
		# runway, and no amount of elevator inside an eleven degree clamp gets
		# it back. Idle below four metres, as you would.
		throttle = minf(throttle, 0.05 if p.y < 4.0 else 0.24)

# ---------------------------------------------------------------- autoland
## The autopilot's "land": out to a fix on the extended centreline of the
## runway picked in the TAB menu, round onto it, down the same slope and flare
## as `_fly_approach`, and braked to a stop. Any stick or throttle takes it
## back, as with every other mode.
const LAND_FIX := 9000.0        # how far out the fix is, from the aiming point
var _land_final := false
## Turning onto the centreline: latched at the fix, so that flying inbound away
## from it does not send it back out there.
var _land_icpt := false
var _land_key := ""
var _land_top := 0.0            # height over the field it set out at
var _land_fresh := false        # first frame of an approach to this runway

func fly_autopilot(delta: float) -> void:
	if ap_mode == "land" and alive:
		_fly_autoland()
		return
	if _land_key != "":
		_land_key = ""
	super.fly_autopilot(delta)

## Whether the runway can still be made from here: "" if so, otherwise what is
## wrong. Height over the field has to come off at no more than six and a half
## degrees -- a three degree slope with a slip and the brakes out -- or less on
## an airframe that cannot slip much (`_slip_share`), and the excess speed has
## to bleed off -- dirty, at idle, going downhill -- before the last 900 m,
## which belong to the flare. Inside those it is committed.
func _land_energy(out: float, h: float, flying_it := false) -> String:
	var room: float = out - 900.0
	if room <= 0.0:
		return ""
	# To the far end of the touchdown zone, six hundred metres past the aiming
	# point -- there are another two kilometres of runway after that -- and a
	# degree more to give up an approach being flown than to refuse to start
	# one, so it does not flick between the two at the line.
	var steep: float = 3.0 + 3.5 * _slip_share() + (1.0 if flying_it else 0.0)
	if rad_to_deg(atan2(h, out + 600.0)) > steep:
		return "too high"
	# a few knots over at the threshold is the flare's to lose, not a reason
	# to go round
	var vref: float = ref_speed_kt() * 1.08 / 1.94384 + 8.0
	if ias > vref and ias * ias - vref * vref > 2.0 * 0.7 * room:
		return "too fast"
	return ""

## How much of a slip this airframe can hold: the bank that keeps it on track
## comes from the ailerons, and a transport has few.
func _slip_share() -> float:
	return clampf(float(spec["max_roll_rate"]) / 2.5, 0.25, 1.0)

## Over the slope or over the speed on final: the airbrake, and a forward slip.
## Rudder one way, and the centreline hold banks the other to keep the track,
## so the aeroplane goes down the approach crabwise -- the side of the fuselage
## into the wind is a great deal of drag, and it comes down steeper and slows
## without gaining speed. Taken out before the flare: nobody lands sideways.
## `drift` is metres off the centreline plus where the sideways speed is taking
## it: the slip gives way the moment the track does. A transport rolls too
## slowly to hold much of one at all.
func _land_bleed(out: float, h: float, drift: float) -> void:
	var high: float = h - _glide_h(out)
	var fast: float = ias - ref_speed_kt() * 1.08 / 1.94384
	airbrake = (fast > 3.0 or high > 25.0) and h > 15.0
	# Only for a real excess, and all of it gone by a hundred metres up -- a
	# kilometre and a half out -- so the centreline hold has the rest of the
	# approach to take out the drift it leaves. Slipped down to the flare, a
	# transport touched down moving sideways and cartwheeled.
	var slip: float = clampf(maxf((high - 25.0) / 60.0, (fast - 4.0) / 12.0), 0.0, 1.0) \
		* clampf((h - 100.0) / 60.0, 0.0, 1.0) \
		* clampf(1.0 - (drift - 10.0) / 40.0, 0.0, 1.0) \
		* _slip_share()
	if slip > 0.05:
		in_yaw = 0.9 * slip

## What the autoland is doing, for the map and the minimap: empty when it is
## not flying one. Points are in the world. "path" is the way it means to go
## from here -- to the fix and down the centreline, onto the centreline where
## the intercept will meet it, or straight down the slope -- and "phase" which
## of those it is on.
func autoland_plan() -> Dictionary:
	if ap_mode != "land" or not alive:
		return {}
	var ap := Airbase.approach_for(get_tree(), global_position, carrier_ok())
	if ap.is_empty():
		return {}
	var ab: Node3D = ap["base"]
	var end := int(ap["end"])
	_land_slope(ab)
	var f := Airbase.landing_frame(ab, end)
	var p: Vector3 = f.affine_inverse() * global_position
	var aim: Vector3 = f * Vector3(0.0, 0.0, Airbase.AIM_Z)
	var fix: Vector3 = f * Vector3(0.0, _glide_h(LAND_FIX), Airbase.AIM_Z + LAND_FIX)
	var stop: Vector3 = f * Vector3(0.0, 0.0, -Airbase.HALF) if ab is Airbase \
		else f * Vector3(0.0, 0.0, Airbase.AIM_Z - 90.0)
	var phase := "TO FIX"
	var path: Array = [global_position, fix, aim]
	if p.z - Airbase.AIM_Z < LAND_FIX:
		# the turn-round point beside the fix, as `_fly_autoland` flies it
		var v_i: float = ref_speed_kt() * 1.08 / 1.94384
		var side: float = signf(p.x) if absf(p.x) > 1.0 else 1.0
		var r2: float = 2.0 * v_i * v_i / (9.81 * tan(deg_to_rad(25.0)))
		path = [global_position, f * Vector3(side * r2, 0.0, Airbase.AIM_Z + LAND_FIX), fix, aim]
	if on_ground:
		phase = "ROLLOUT"
		path = [global_position, stop]
	elif _land_final:
		phase = "FINAL"
		path = [global_position, aim]
	elif _land_icpt:
		# the intercept cuts in at up to forty-five degrees, so it meets the
		# centreline about as far on as it is off it
		phase = "INTERCEPT"
		var jz: float = maxf(p.z - absf(p.x), Airbase.AIM_Z + 1500.0)
		path = [global_position, f * Vector3(0.0, 0.0, jz), aim]
	if ab is Carrier and carrier_vertical():
		# no slope and no wires: across on the fan and straight down
		phase = {"hover": "HOVER", "down": "VERTICAL"}.get(_vl_phase, "TO SHIP")
		path = [global_position, aim]
	return {
		"runway": Airbase.end_label(ab, end),
		"phase": phase,
		"path": path,
		"fix": fix,
		"fix_ft": int(_glide_h(LAND_FIX) * 3.28084),
		"fix_km": LAND_FIX * 0.001,
		"aim": aim,
		"threshold": f * Vector3(0.0, 0.0, Airbase.HALF if ab is Airbase else Airbase.AIM_Z + Carrier.AIM_S),
		"stop": stop,
	}

## Height over the field the slope passes at `out` metres short of the aim:
## a runway's three degrees to its threshold, or a carrier's three and a half
## straight to her wires (`_land_slope`).
func _glide_h(out: float) -> float:
	return maxf(out + _gs_bias, 0.0) * tan(deg_to_rad(_gs_deg))

## How far short of the aiming point the hook is flown onto the deck: between
## the first wire and the second, so that a little long is still on a wire.
const HOOK_SHORT := 12.0
## The attitude an aeroplane comes down a carrier's slope in, nose up.
const APPROACH_PITCH := 8.0
var _gs_deg := Airbase.GLIDE
var _gs_bias := Airbase.THRESH_BIAS

## The slope for this approach: a runway's or a carrier's.
func _land_slope(base: Node3D) -> void:
	if base is Carrier:
		# The lens is set for the hook, not the pilot: flown with the middle
		# of the aeroplane down the slope to the aiming point the hook, two
		# and a half metres under it and eight behind, met the deck fifty
		# metres short and took the first wire every time. Flown so the hook
		# meets it at the aiming point, between the second wire and the
		# third, it takes the third. At the attitude it comes down the slope
		# in, nose up, which lowers the hook further.
		_gs_deg = Carrier.GLIDE
		var tip: Vector3 = Basis(Vector3.RIGHT, deg_to_rad(APPROACH_PITCH)) * _hook_local()
		_gs_bias = maxf(tip.z, 0.0) + maxf(-tip.y, 0.0) / tan(deg_to_rad(_gs_deg)) - HOOK_SHORT
	else:
		_gs_deg = Airbase.GLIDE
		_gs_bias = Airbase.THRESH_BIAS

## Down the carrier's lens: on the slope all the way to the deck, with no
## flare -- the aeroplane is flown onto the wires, sinking, at the speed it
## came down the slope at -- on the centreline, on speed, hook down. Height
## is held with the throttle as much as the stick, as it is done.
func _fly_ball(frame: Transform3D, p: Vector3, lv: Vector3) -> void:
	gear_down = true
	flaps = 1.0
	hook_down = true
	airbrake = false
	wheel_brake = false
	var out: float = p.z - Airbase.AIM_Z
	var want_y: float = _glide_h(out)
	var err: float = want_y - p.y
	var slope_vs: float = lv.z * tan(deg_to_rad(_gs_deg)) if lv.z < 0.0 else 0.0
	var want_vs: float = clampf(err * 0.35 + slope_vs, -7.0, 4.0)
	# In close it is not flared, and not climbed back up to the slope from a
	# little under it either: the aeroplane that did floated over every wire.
	# Low is the throttle's to fix, and the wave-off's if it is low enough to
	# matter; a little early onto the deck is an earlier wire.
	if out < 200.0:
		want_vs = minf(want_vs, slope_vs * 0.7)
	# damped on how fast the nose is already moving: on the sink alone the
	# approach porpoised down the slope, nought to six metres a second and
	# back every eight seconds, five metres over it on the average
	# -- and in close, over the deck, where the ground effect lifts it and it
	# floated down the wires at half the sink it was asked for, held harder
	# and damped less
	var close: float = clampf((250.0 - out) / 150.0, 0.0, 1.0)
	var q_deg: float = rad_to_deg(angular_velocity.dot(global_transform.basis.x))
	var want_pitch: float = clampf(_pitch_deg() + (want_vs - lv.y) * lerpf(1.6, 2.6, close)
		- q_deg * lerpf(1.2, 0.5, close), -4.0, 12.0)
	# in close the line-up is everything: a few metres off is off the wires
	var hdg_err: float = clampf(-p.x * 0.16 - lv.x * 0.9, -10.0, 10.0)
	var steer: Vector3 = frame.basis * Vector3(sin(deg_to_rad(hdg_err)), 0.0,
		-cos(deg_to_rad(hdg_err)))
	_hold_pitch(want_pitch, rad_to_deg(atan2(steer.x, -steer.z)))
	var want_kt: float = ref_speed_kt() * (1.12 if out > 1500.0 else 1.04)
	# low is fixed with power, at once: a pilot low in close does not wait
	# for the nose to bring it back
	throttle = clampf(0.42 + (want_kt / 1.94384 - lv.length()) * 0.05
		+ clampf(err, -40.0, 40.0) * (0.05 if err > 0.0 else 0.012)
		+ clampf(want_vs - lv.y, -5.0, 5.0) * 0.06 * close, 0.08, 1.0)

## On the deck: on a wire, idle and brakes and done; rolling and not caught,
## a bolter -- full power, fly off the end of the angled deck and round again.
func _on_deck(cv: Carrier, frame: Transform3D, lv: Vector3) -> void:
	if trapped or lv.length() < 14.0:
		throttle = 0.0
		airbrake = false
		in_pitch = 0.0
		in_roll = 0.0
		in_yaw = 0.0
		wheel_brake = not trapped
		if lv.length() < 2.0:
			wheel_brake = true
			_land_key = ""
			set_autopilot("")
			_ap_say("trapped, %d wire — autopilot off" % last_trap_wire if last_trap_wire > 0
				else "stopped on deck — autopilot off")
		return
	# past the wires and still rolling: power on, keep straight, rotate
	var q: Vector3 = cv.on_strip(global_position)
	if q.z > Carrier.WIRES[Carrier.WIRES.size() - 1] + 4.0:
		if _land_final:
			_ap_say("bolter, bolter — round again")
		_land_final = false
		_land_icpt = false
	throttle = 1.0
	wheel_brake = false
	var p: Vector3 = frame.affine_inverse() * global_position
	in_yaw = clampf(-p.x * 0.05 - lv.x * 0.2, -0.5, 0.5)
	in_roll = 0.0
	in_pitch = clampf(0.55 - lv.length() * 0.002, 0.2, 0.6) if lv.length() > ref_speed_kt() * 0.45 else 0.0

## The F-35B on the fan, hand flown: the stick asks for a speed over the
## ground -- forward and back, left and right -- and the throttle for a rate
## of climb or sink, its middle holding the height, the way the real jet's
## hover modes work. Raw, the stick was the wingborne pitch and roll rates and
## the throttle the fan's thrust: moving at all meant leaning the jet over and
## catching it again while juggling the lift by hand.
const HV_FWD := 22.0       # m/s over the ground at full stick forward
const HV_SIDE := 12.0      # and to the side
const HV_VS := 6.0         # m/s up or down at the ends of the throttle
var _hv_on := false
var _hv_lever := 0.5
var _hv_ivs := 0.0

func _hover_assist(delta: float, t_in: float) -> void:
	if not bool(spec.get("stovl", false)) or jetborne < 0.5 or not hover_cmd:
		if _hv_on:
			_hv_on = false
			say("wingborne — stick and throttle direct")
		return
	if not _hv_on:
		_hv_on = true
		_hv_lever = 0.5
		_hv_ivs = 0.0
		say("hover: stick moves you, throttle climbs and sinks")
	_hv_lever = clampf(_hv_lever + t_in * delta * 0.55, 0.0, 1.0)
	var lv: float = (_hv_lever - 0.5) * 2.0
	# a small middle that holds the height exactly
	var vs_want: float = signf(lv) * maxf(absf(lv) - 0.08, 0.0) / 0.92 * HV_VS
	var b := global_transform.basis
	var fwd_h := Vector3(-b.z.x, 0.0, -b.z.z).normalized()
	var right_h := Vector3(b.x.x, 0.0, b.x.z).normalized()
	var v := linear_velocity
	if on_ground:
		# sat on the deck: level, and off the lift unless it is asked up
		in_pitch = 0.0
		in_roll = 0.0
		_hv_ivs = 0.0
		throttle = 0.0 if vs_want <= 0.0 else 0.85
		return
	var acc := Vector2((stick.x * HV_SIDE - v.dot(right_h)) * 0.6,
		(stick.y * -HV_FWD - v.dot(fwd_h)) * -0.6)
	_hover_steer(acc)
	var dt: float = get_physics_process_delta_time()
	_hv_ivs = clampf(_hv_ivs + (vs_want - v.y) * dt * 0.08, -0.3, 0.4)
	throttle = clampf(0.62 + (vs_want - v.y) * 0.15 + _hv_ivs, 0.0, 1.0)

## Lean the hovering jet to get `acc` over the ground, m/s/s: x to the right,
## y aft (so a positive y is a lean back, nose up). How a jet on its fan
## moves: the lift tilted is the push.
func _hover_steer(acc: Vector2) -> void:
	var a_max: float = 9.81 * tan(deg_to_rad(VL_TILT))
	if acc.length() > a_max:
		acc = acc.normalized() * a_max
	var pitch_want: float = rad_to_deg(atan(acc.y / 9.81))
	var roll_want: float = rad_to_deg(atan(acc.x / 9.81))
	# still flying on the wing: leaning back at speed would only balloon
	if ias > 60.0:
		pitch_want = minf(pitch_want, 6.0)
	var b := global_transform.basis
	var q: float = angular_velocity.dot(b.x)
	var r_rate: float = angular_velocity.dot(-b.z)
	in_pitch = clampf((pitch_want - _pitch_deg()) * 0.15 - q * 1.5, -1.0, 1.0)
	in_roll = clampf((deg_to_rad(roll_want) - _bank()) * 2.0 - r_rate * 0.6, -1.0, 1.0)

## How far from the deck spot the F-35B swivels its nozzle and starts to
## come back on the fan, the height over the deck it is brought across at,
## and the most it leans over in the hover to move.
const VL_CONVERT := 3200.0
const VL_HOVER_H := 12.0
const VL_TILT := 16.0
## How hard it plans to slow across the water on the fan, m/s/s: well inside
## what leaning back VL_TILT gives (about 2.8), so it has some in hand.
const VL_DECEL := 1.5
## Wingborne speed it brings the aeroplane in toward the conversion at, kt.
const VL_ENTRY_KT := 150.0
## "" wingborne, "hover" on the fan and closing, "down" over the spot.
var _vl_phase := ""
var _vl_ivs := 0.0

## The F-35B's way back aboard: no hook and no wires. Wingborne to astern of
## her, the nozzle swivelled on the way in, then a hover that keeps station
## with the moving deck, brought across over the landing spot and let down
## onto it. Worked in her landing frame (`Carrier.landing_frame`): the spot at
## +AIM_Z, the deck at y 0, her up for up.
func _fly_vertical(cv: Carrier, frame: Transform3D, p: Vector3, lv: Vector3) -> void:
	var dt: float = get_physics_process_delta_time()
	var e := Vector2(-p.x, Airbase.AIM_Z - p.z)
	var d: float = e.length()
	gear_down = gear_down or d < 6000.0
	if on_ground:
		throttle = 0.0
		hover_cmd = false
		wheel_brake = true
		in_pitch = 0.0
		in_roll = 0.0
		in_yaw = 0.0
		if d < 60.0 or _vl_phase == "down":
			_land_key = ""
			_vl_phase = ""
			set_autopilot("")
			_ap_say("down on the deck of the %s — autopilot off" % String(cv.display_name()).to_lower())
		return
	# Wingborne, round to astern of her and in toward the spot at a speed the
	# nozzle may be swivelled at.
	if _vl_phase == "":
		# Convert where it can still stop on the spot from the speed it has:
		# a fixed 3.2 km was too short from 230 kt, which needs seven, and
		# it sailed over her and had to come back on the fan at a walk.
		var close_v: float = maxf(-lv.z, 0.0)
		var conv_at: float = maxf(VL_CONVERT * 0.5, close_v * close_v / (2.0 * VL_DECEL) + 400.0)
		if d < conv_at and p.z > Airbase.AIM_Z:
			_vl_phase = "hover"
			_ap_say("converting — coming aboard on the fan")
		else:
			hover_cmd = false
			var g := Vector2(0.0, Airbase.AIM_Z + VL_CONVERT * 0.8)
			var to: Vector3 = frame.basis * Vector3(g.x - p.x, 0.0, g.y - p.z)
			# fast while far off, back to the entry speed for the last few km
			var spd_kt: float = minf(ref_speed_kt() * 1.2, 230.0)
			spd_kt = lerpf(maxf(VL_ENTRY_KT, ref_speed_kt() * 0.9), spd_kt, clampf((d - 6000.0) / 6000.0, 0.0, 1.0))
			var spd: float = spd_kt / 1.94384
			# Down to 180 m on a flight path, not an attitude: `_hold` sets the
			# nose, and slowed with the gear out the wing wants eight degrees
			# more of it than at cruise, so the same nose was a steady sink
			# straight on into the sea.
			var vs_w: float = clampf((180.0 - p.y) * 0.08, -8.0, 6.0)
			var gamma: float = rad_to_deg(asin(clampf((vs_w - linear_velocity.y) * 0.6 / maxf(linear_velocity.length(), 30.0)
				+ vs_w / maxf(linear_velocity.length(), 30.0), -0.4, 0.4)))
			_hold_pitch(clampf(gamma + rad_to_deg(aoa), -12.0, 18.0), rad_to_deg(atan2(to.x, -to.z)), 25.0)
			throttle = clampf(0.45 + (spd - linear_velocity.length()) * 0.02, 0.0, 1.0)
			return
	hover_cmd = true
	flaps = 1.0
	# Across the water: as fast as it can still stop on the spot, slower
	# all the way in.
	# The stop is planned from a little further on than it is now: the lean
	# that slows it takes a second to come in, and planned from here it was
	# still going when it got there and stopped a few metres past.
	var en: Vector2 = e / d if d > 0.01 else Vector2.ZERO
	var closing: float = maxf(Vector2(lv.x, lv.z).dot(en), 0.0)
	var d_eff: float = maxf(d - 0.5 - closing * 0.9, 0.0)
	var mag: float = minf(sqrt(2.0 * VL_DECEL * d_eff), 125.0)
	var v_des: Vector2 = en * mag
	# Nose on her landing line the whole way, so forward is her -z and right
	# her +x: leaning is how a hovering jet moves.
	_hover_steer((v_des - Vector2(lv.x, lv.z)) * 0.6)
	var b := global_transform.basis
	var y_rate: float = -angular_velocity.dot(b.y)
	var line: Vector3 = frame.basis * Vector3(0.0, 0.0, -1.0)
	var fwd: Vector3 = -b.z
	var herr: float = wrapf(atan2(line.x, -line.z) - atan2(fwd.x, -fwd.z), -PI, PI)
	in_yaw = clampf(herr * 2.0 - y_rate * 0.8, -1.0, 1.0)
	# Height: down from the approach to the hover height as it closes, and
	# over the spot and still, straight down.
	# It lets down as soon as it is over the spot and nearly still against
	# the deck -- the station keeping goes on all the way down -- rather than
	# waiting to be dead still at hover height first.
	if _vl_phase == "hover" and d < 5.0 and Vector2(lv.x, lv.z).length() < 2.5:
		_vl_phase = "down"
		_ap_say("over the spot — letting down")
	elif _vl_phase == "down" and d > 12.0:
		_vl_phase = "hover"
	# down toward hover height as it closes, on a slope it can hold
	var h_want: float = VL_HOVER_H + clampf((d - 30.0) * 0.08, 0.0, 150.0)
	var vs_want: float = clampf((h_want - p.y) * 0.4, -5.0, 5.0)
	if _vl_phase == "down":
		vs_want = -2.5 if p.y > 5.0 else -1.0
	if jetborne < 0.9:
		# convert first, then the fan carries it (`auto` "hover")
		throttle = 0.0
		return
	_vl_ivs = clampf(_vl_ivs + (vs_want - lv.y) * dt * 0.08, -0.3, 0.4)
	throttle = clampf(0.62 + (vs_want - lv.y) * 0.15 + _vl_ivs, 0.0, 1.0)

func _fly_autoland() -> void:
	var ap := Airbase.approach_for(get_tree(), global_position, carrier_ok())
	if ap.is_empty():
		set_autopilot("")
		return
	var ab: Node3D = ap["base"]
	var end := int(ap["end"])
	var cv := ab as Carrier
	_land_slope(ab)
	var frame := Airbase.landing_frame(ab, end)
	var p: Vector3 = frame.affine_inverse() * global_position
	# against the deck, which may be steaming away from it
	var ship_v: Vector3 = cv.velocity() if cv != null else Vector3.ZERO
	var lv: Vector3 = frame.basis.inverse() * (linear_velocity - ship_v)
	# A new field -- or the same one at the other end -- starts the whole
	# approach again, from wherever the aeroplane is now.
	var key := "%d:%d" % [ab.get_instance_id(), end]
	if key != _land_key:
		_land_key = key
		_land_final = false
		_land_icpt = false
		_land_fresh = true
		_land_top = maxf(p.y, _glide_h(LAND_FIX))
		_vl_phase = ""
		_vl_ivs = 0.0
	if cv != null and carrier_vertical():
		_fly_vertical(cv, frame, p, lv)
		return
	var out: float = p.z - Airbase.AIM_Z      # positive: short of the aiming point

	if cv != null:
		hook_down = true
		if on_ground or trapped:
			_on_deck(cv, frame, lv)
			return
	elif on_ground:
		_fly_approach(frame)
		if linear_velocity.length() < 2.5:
			throttle = 0.0
			wheel_brake = true
			_land_key = ""
			set_autopilot("")
			_ap_say("landed at %s — autopilot off" % Airbase.end_label(ab, end))
		return

	# Established: lined up, inbound, short of the field and not far over the
	# slope. From here it is the approach the circuit traffic flies.
	var track: float = absf(rad_to_deg(atan2(lv.x, -lv.z)))
	var inbound: bool = lv.z < 0.0 and track < 15.0
	var why := _land_energy(out, p.y, _land_final)
	if _land_fresh:
		# engaged too close in, or too high or fast, to land straight ahead
		_land_fresh = false
		if why != "" and out < LAND_FIX:
			_ap_say("%s to land from here — out to the fix and round" % why)
	# room to settle on the slope: half a minute of it, which for an airliner
	# is nearly three kilometres
	var gate: float = maxf(1200.0, ias * 30.0)
	# A carrier's ball can be joined on a short final, lined up and on it: the
	# deck is not a runway's length that has to be settled onto
	var on_ball: bool = cv != null and out > 200.0 and absf(p.x) < 8.0 + out * 0.01 \
		and absf(p.y - _glide_h(out)) < 12.0 + out * 0.01
	if not _land_final and (out > gate or on_ball) and out < LAND_FIX + 3000.0 \
			and absf(p.x) < out * 0.01 + 15.0 and absf(lv.x) < 3.0 and inbound \
			and p.y < _glide_h(out) + 120.0 and why == "":
		_land_final = true
		_ap_say("established — on the slope to %s" % Airbase.end_label(ab, end))
	if _land_final:
		# Still in the air halfway down the runway, blown well off the
		# centreline, or with more height or speed than the runway left can
		# take: round again, early, rather than dive at it or float off the
		# far end.
		var off: bool = absf(p.x) > 500.0 + maxf(out, 0.0) * 0.3
		# The decision point: inside 800 m it has to be over the runway, or it
		# lands beside it -- an airliner touched down 22 m off the centreline
		# and put a wingtip into the field edge.
		var wide: bool = out < 800.0 and out > -1000.0 \
			and absf(p.x) > Sim.RUNWAY_HALF_W * 0.5
		if cv != null:
			# The landing signal officer's wave-off: a deck is twenty-four
			# metres wide and the wires are under the middle of it. Lined up
			# badly, or low, in close -- round again.
			wide = out < 700.0 and out > 0.0 and (absf(p.x) > 4.0 + out * 0.01
				or p.y < _glide_h(out) - 9.0 - out * 0.01)
			off = off or out < -300.0
		if out < -1600.0 or off or wide or why != "":
			_land_final = false
			_land_icpt = false
			_ap_say("going around — %s" % (why if why != "" else
				"off the centreline" if off else "not lined up" if wide else "long"))
		elif cv != null:
			_fly_ball(frame, p, lv)
			return
		else:
			_fly_approach(frame)
			_land_bleed(out, p.y, absf(p.x) + absf(lv.x) * 4.0)
			return

	# Not established: fly to the fix, or, near it, onto the centreline.
	var fix := Vector2(0.0, Airbase.AIM_Z + LAND_FIX)
	var spd_icpt: float = ref_speed_kt() * 1.08 / 1.94384
	# Coming from the field side it has to turn right round at the fix, and a
	# turn is a turning circle wide: flown at the fix itself, an airliner came
	# out of it four kilometres off the centreline and was still converging at
	# one kilometre out. So it goes to a point beside the fix by its own
	# turning diameter, and the turn back in ends on the centreline.
	var r_turn: float = spd_icpt * spd_icpt / (9.81 * tan(deg_to_rad(25.0)))
	var side: float = signf(p.x) if absf(p.x) > 1.0 else 1.0
	var tgt := fix
	if out < LAND_FIX:
		tgt = fix + Vector2(side * 2.0 * r_turn, 0.0)
	var to := tgt - Vector2(p.x, p.z)
	var h: float           # degrees off the landing direction, + to the right
	var want_h: float      # metres over the field
	var fix_h := _glide_h(LAND_FIX)
	if to.length() < 1500.0 or out > LAND_FIX:
		_land_icpt = true
	elif out < gate:
		_land_icpt = false          # inside the gate and not established: out again
	elif _land_icpt and why != "" and out < LAND_FIX * 0.7:
		# Lined up but with too much height or speed to make the runway from
		# here: back out to the fix and come round again, rather than try a
		# slope or a slowdown the aeroplane cannot fly.
		_land_icpt = false
		_ap_say("extending the approach — %s" % why)
	# the height wanted here and a second on, so the descent is flown at the
	# rate the path falls, not only toward where it is now
	var p1: Vector3 = p + lv
	var want_h1: float
	if _land_icpt:
		# the intercept: a cut toward the centreline that shrinks as it nears,
		# and down to the slope it is about to join
		h = clampf(-p.x * 0.06 - lv.x * 0.5, -45.0, 45.0)
		# Still pointing away from the runway, at the start of the teardrop:
		# turn the way that brings it in toward the centreline, not whichever
		# way round a 180 degree error happens to fall.
		var track_h: float = rad_to_deg(atan2(lv.x, -lv.z))
		if absf(wrapf(h - track_h, -180.0, 180.0)) > 100.0:
			h = track_h + 60.0 * side
		want_h = maxf(_glide_h(out), 150.0)
		want_h1 = maxf(_glide_h(p1.z - Airbase.AIM_Z), 150.0)
		gear_down = true
		flaps = 1.0
	else:
		h = rad_to_deg(atan2(to.x, -to.y))
		# down from the height it set out at, to be at the fix's height by it
		# on a three degree line of its own: anything steeper and a transport
		# arrives at the fix too high to join the slope
		want_h = clampf(fix_h + (to.length() - 1500.0) * 0.05, fix_h, _land_top)
		want_h1 = clampf(fix_h + ((tgt - Vector2(p1.x, p1.z)).length() - 1500.0) * 0.05,
			fix_h, _land_top)
	var steer: Vector3 = frame.basis * Vector3(sin(deg_to_rad(h)), 0.0, -cos(deg_to_rad(h)))
	var alt: float = global_position.y + (want_h - p.y)
	# the fields stand in hills: never let the descent take it into them --
	# less margin on the intercept, which has to come down to join the slope
	var floor_h: float = 120.0 if _land_icpt else 250.0
	if agl < floor_h:
		alt = maxf(alt, global_position.y + floor_h - agl)
	var spd: float = minf(ref_speed_kt() * (1.08 if _land_icpt else 1.35),
		float(spec.get("vne", 600.0)) * 0.85) / 1.94384
	_hold(alt, rad_to_deg(atan2(steer.x, -steer.z)), spd, 25.0)
	# Height by climb rate rather than by attitude. `_hold` asks for an
	# attitude, and a heavy aeroplane given a couple of degrees nose down
	# hardly comes down at all: it reached the fix two hundred metres over it
	# and could never join the slope.
	if _land_icpt:
		# Bank flown straight off the track error. Through the heading hold a
		# four degree error is under two degrees of bank on an airliner -- it
		# wandered a hundred metres either side of the centreline and never
		# settled close enough to call itself established.
		var trk: float = rad_to_deg(atan2(lv.x, -lv.z))
		var bank_want: float = deg_to_rad(clampf(wrapf(h - trk, -180.0, 180.0) * 1.2, -25.0, 25.0))
		var auth: float = clampf(float(spec["max_roll_rate"]) / 4.1, 0.22, 1.0)
		var rr: float = angular_velocity.dot(-global_transform.basis.z)
		in_roll = clampf((bank_want - _bank()) * 1.8 - rr * (0.8 / auth), -1.0, 1.0)
	var want_vs: float = clampf((alt - global_position.y) * 0.08
		+ minf(want_h1 - want_h, 0.0), -12.0, 10.0)
	in_pitch = clampf((want_vs - linear_velocity.y) * 0.055, -0.55, 0.55)
	airbrake = ias > spd + 8.0
	wheel_brake = false
