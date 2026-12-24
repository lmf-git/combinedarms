class_name AirRefuel
extends RefCounted
## Taking fuel in the air, both ends of it. Every aircraft has one as `refuel`;
## it does nothing on one that is neither a tanker nor can take fuel.
##
## Two ways, as on the real ones, and they do not mix. A BOOM is flown by the
## tanker's operator into a receptacle on the receiver's back; a DROGUE is a
## basket on a hose that the receiver flies a probe into. The KC-135 carries
## its boom and a hose pod under each wing, the Il-78 three hoses. Which a
## receiver has is `JetSpec.AAR`.
##
## Contact is geometry, not a range: the boom or the basket has to reach the
## receptacle or the probe, and is seen to. By hand you fly into the box behind
## the tanker and stay there; from the TAB menu the autopilot flies all of it,
## calling a tanker up first if there is none (`begin`, `fly`).
##
## Over the network only two things are sent: whether the receiver is open for
## fuel and whether he is plugged in (`flags`). Each machine moves its own boom
## and hoses to suit.

# The boom's envelope: what it can reach, and how far it can be dragged before
# it lets go.
const BOOM_LEN := 12.2
const BOOM_EL := deg_to_rad(30.0)
const IN_LEN := Vector2(9.2, 15.2)
const IN_EL := Vector2(deg_to_rad(17.0), deg_to_rad(43.0))
const IN_AZ := deg_to_rad(14.0)
const OUT_LEN := Vector2(8.7, 16.8)
const OUT_EL := Vector2(deg_to_rad(11.0), deg_to_rad(49.0))
const OUT_AZ := deg_to_rad(20.0)
## How near the basket the probe has to be brought, and how far hooked up the
## hose can be pushed or pulled about.
const BASKET := 1.6
const HOSE_SLACK := 5.0
const CLOSE_IN := 3.5            # m/s of mismatch to make contact
const CLOSE_OUT := 8.0           # and to be thrown off
const NEAR := 500.0              # trailing this close, the gear comes out
const DROGUE_RATE := 0.65        # a hose passes less than a boom

const TANKER_SPEED := 150.0
const TANKER_ALT := 4200.0

var ac: Aircraft
## Receiver: door open or probe out; being plugged in; how far open it is.
var ready := false
var plug := false
var open := 0.0
var tanker: Aircraft = null
var station := -1
## The autopilot: "" off, "call" waiting for one to turn up, "rejoin", "join",
## "pre", "contact", "back".
var phase := ""
## Where the port is from where it should be, metres: right, up, aft.
var error := Vector3.ZERO
var flow := 0.0                  # kilograms a second going in

var _kind := ""
var _stations: Array = []
var _users: Array = []
var _tips: Array = []            # where each boom or basket is, in the tanker's frame
var _deploy := 0.0
var _lamps_at := Vector2i(-1, -1)
var _t := 0.0
var _scan := randi() % 12
var _spin := 0.0
var _net_blend := 0.0
var _phase_t := 0.0
var _settled := 0.0
var _topped := false

func _init(owner_ac: Aircraft) -> void:
	ac = owner_ac

func setup() -> void:
	_kind = String(ac.spec.get("aar", {}).get("kind", ""))
	_stations = ac.spec.get("aar_stations", [])
	if _kind != "":
		ac.add_to_group("receivers")
	for i in _stations.size():
		_users.append(null)
		_tips.append(rest_of(i))

func can_receive() -> bool:
	return _kind != ""

## "boom" or "probe".
func kind() -> String:
	return _kind

func is_tanker() -> bool:
	return not _stations.is_empty()

# Fifty kilometres from the middle of the map a position is kept to four
# millimetres, and closing on a tanker at a third of a metre a second is three
# millimetres a step: it rounded away, and a C-17 sat for ever two metres short
# of the boom with its engines pushing. What each step loses is kept here and
# put back once there is enough of it to count. Only for the two ends of a
# refuelling; nothing else flies that close to anything.
var _fine := false
var _fine_at := Vector3.ZERO
var _fine_b := Basis()
var _lost := Vector3.ZERO

func keep_fine(state: PhysicsDirectBodyState3D) -> void:
	if not (ready or _deploy > 0.0 or phase in ["join", "pre", "contact", "back"]):
		_fine = false
		return
	var xf := state.transform
	var grain: float = maxf(absf(xf.origin.x), absf(xf.origin.z)) * 1.2e-7 + 1e-5
	if _fine:
		# it turns about its centre of mass, which is what the velocity is of
		var went: Vector3 = xf.origin - _fine_at + (xf.basis * ac.center_of_mass - _fine_b * ac.center_of_mass)
		var short: Vector3 = state.linear_velocity * state.step - went
		if short.length() < grain * 4.0:
			_lost += short
		else:
			_lost = Vector3.ZERO       # put somewhere else, not flown there
		if maxf(absf(_lost.x), maxf(absf(_lost.y), absf(_lost.z))) > grain * 0.5:
			var was: Vector3 = xf.origin
			xf.origin += _lost
			state.transform = xf
			xf = state.transform
			_lost -= xf.origin - was
	else:
		_lost = Vector3.ZERO
	_fine = true
	_fine_at = xf.origin
	_fine_b = xf.basis

static func velocity_of(a: Aircraft) -> Vector3:
	return a.get_meta("net_vel") if a.has_meta("net_vel") else a.linear_velocity

## Where fuel goes into it, in the world.
func port() -> Vector3:
	return ac.global_transform * (ac._model["aar"]["tip"] as Vector3)

## Where station `i`'s boom or basket waits, in the tanker's own frame.
func rest_of(i: int) -> Vector3:
	var s: Dictionary = _stations[i]
	var at: Vector3 = s["at"]
	if String(s["kind"]) == "boom":
		return at + Vector3(0, -sin(BOOM_EL), cos(BOOM_EL)) * BOOM_LEN
	var l: float = float(s.get("hose", 15.0))
	return at + Vector3(0, -0.22, 0.97) * l

## Where station `i`'s boom or basket is now, in the tanker's frame.
func tip_of(i: int) -> Vector3:
	return _tips[i]

func fits(i: int, who: AirRefuel) -> bool:
	return (String(_stations[i]["kind"]) == "boom") == (who._kind == "boom")

func serves(who: AirRefuel) -> bool:
	for i in _stations.size():
		if fits(i, who):
			return true
	return false

static func _usable(v: Variant) -> bool:
	return is_instance_valid(v) and (v as Aircraft).alive

## Our side's nearest tanker that can fill this one, or null.
func nearest_tanker() -> Aircraft:
	var best: Aircraft = null
	var bd := INF
	for n in ac.get_tree().get_nodes_in_group("tankers"):
		var t := n as Aircraft
		if t == null or t == ac or not t.alive or t.team != ac.team or t.on_ground \
				or (t.ghost and not t.visible) or not t.refuel.serves(self):
			continue
		var d: float = ac.global_position.distance_to(t.global_position)
		if d < bd:
			bd = d
			best = t
	return best

## The station on `t` that is ours, or the nearest one nobody has.
func _pick_station(t: Aircraft) -> int:
	var r: AirRefuel = t.refuel
	var best := -1
	var bd := INF
	var p: Vector3 = t.global_transform.affine_inverse() * port()
	for i in r._stations.size():
		if not r.fits(i, self):
			continue
		if is_same(r._users[i], ac):
			return i
		if _usable(r._users[i]):
			continue
		var d: float = p.distance_to(r.rest_of(i)) - (20.0 if i == station else 0.0)
		if d < bd:
			bd = d
			best = i
	return best

# ------------------------------------------------------------ every tick
## The moving parts of both ends, on every machine, flown or a picture.
func tick(delta: float) -> void:
	if _kind == "" and _stations.is_empty():
		return
	_t += delta
	if _kind != "":
		open = move_toward(open, 1.0 if ready else 0.0, delta / 2.2)
	if _stations.is_empty():
		return
	_scan -= 1
	if _scan <= 0:
		_scan = 12
		_assign()
	var wanted := false
	for u in _users:
		wanted = wanted or _usable(u)
	_deploy = move_toward(_deploy, 1.0 if wanted else 0.0, delta / 5.0)
	if _deploy <= 0.0:
		return
	var inv: Transform3D = ac.global_transform.affine_inverse()
	for i in _stations.size():
		var rest := rest_of(i)
		# the air is never still: the basket wanders a little, the boom less
		var sway: float = 0.10 if String(_stations[i]["kind"]) == "drogue" else 0.04
		var want: Vector3 = rest + Vector3(sin(_t * 0.9 + i * 2.1), sin(_t * 1.3 + i), 0.0) * sway
		var u: Variant = _users[i]
		var near := false
		if _usable(u) and (u as Aircraft).refuel.plug:
			want = _in_reach(i, inv * (u as Aircraft).refuel.port())
			near = (_tips[i] as Vector3).distance_to(want) < 0.35
		# plugged in, it goes where he goes; otherwise it is flown there
		_tips[i] = want if near else (_tips[i] as Vector3).move_toward(want, delta * 3.0)

## The nearest to `p` this station can be put: nothing is drawn stretched.
func _in_reach(i: int, p: Vector3) -> Vector3:
	var at: Vector3 = _stations[i]["at"]
	var d := p - at
	if String(_stations[i]["kind"]) == "boom":
		var el: float = clampf(atan2(-d.y, d.z), OUT_EL.x, OUT_EL.y)
		var az: float = clampf(atan2(d.x, Vector2(d.y, d.z).length()), -OUT_AZ, OUT_AZ)
		var l: float = clampf(d.length(), OUT_LEN.x, OUT_LEN.y)
		return at + Vector3(sin(az), -cos(az) * sin(el), cos(az) * cos(el)) * l
	var rest := rest_of(i)
	return rest + (p - rest).limit_length(HOSE_SLACK * 1.2)

func _assign() -> void:
	for i in _users.size():
		var u: Variant = _users[i]
		if not _usable(u) or not (u as Aircraft).refuel.ready or (u as Aircraft).team != ac.team \
				or (u as Aircraft).global_position.distance_to(ac.global_position) > NEAR * 1.4:
			_users[i] = null
	if not ac.alive:
		return
	for n in ac.get_tree().get_nodes_in_group("receivers"):
		var r := n as Aircraft
		if r == null or r == ac or not r.alive or r.team != ac.team or not r.refuel.ready \
				or r.global_position.distance_to(ac.global_position) > NEAR or _users.has(r):
			continue
		var i: int = r.refuel._pick_station(ac)
		if i >= 0:
			_users[i] = r

## The parts put where `tick` has them: from `Aircraft._animate`.
func draw(delta: float) -> void:
	if _kind != "":
		var g: Dictionary = ac._model["aar"]
		if _kind == "boom":
			for d in g["doors"]:
				(d as Node3D).rotation.z = -float((d as Node3D).get_meta("side")) * deg_to_rad(112.0) * smoothstep(0.0, 1.0, open)
			(g["lamps"] as Node3D).visible = open > 0.6
		elif not bool(g["fixed"]):
			var arm: Node3D = g["arm"]
			arm.visible = open > 0.02
			var k: float = 1.0 - smoothstep(0.0, 1.0, open)
			arm.rotation = Vector3(-deg_to_rad(26.0) * k, float(g["side"]) * deg_to_rad(32.0) * k, 0.0)
	if _stations.is_empty():
		return
	var rigs: Array = ac._model["aar_rigs"]
	for i in rigs.size():
		var rig: Dictionary = rigs[i]
		var at: Vector3 = _stations[i]["at"]
		var d: Vector3 = (_tips[i] as Vector3) - at
		if String(rig["kind"]) == "boom":
			var k: float = smoothstep(0.0, 1.0, _deploy)
			var az: float = atan2(d.x, Vector2(d.y, d.z).length())
			var el: float = atan2(-d.y, d.z)
			(rig["pivot"] as Node3D).rotation = Vector3(lerpf(RefuelGear.BOOM_STOW, el, k), az * k, 0.0)
			(rig["slide"] as Node3D).position.z = lerpf(RefuelGear.BOOM_TUBE + 0.4, d.length(), k)
			continue
		if not is_instance_valid(rig["pod"]):
			continue                  # gone with the wing
		_draw_hose(rig, d * smoothstep(0.0, 1.0, _deploy))
		_spin += delta * (4.0 + 30.0 * _deploy)
		(rig["turbine"] as Node3D).rotation.z = _spin
	_draw_lamps()

func _draw_hose(rig: Dictionary, d: Vector3) -> void:
	var hose: MultiMeshInstance3D = rig["hose"]
	var bask: Node3D = rig["drogue"]
	hose.visible = d.length() > 0.8
	if not hose.visible:
		bask.position = Vector3(0, 0, 0.1)
		bask.basis = Basis()
		return
	# out of the pod level and bowed down to the basket, which sits along the
	# end of it; `end` is the coupling, where the hose joins
	var end: Vector3 = d - Vector3(0, 0, 0.42)
	var mid: Vector3 = Vector3(end.x * 0.35, end.y * 0.35 - end.length() * 0.02, end.z * 0.5)
	var last := Vector3.ZERO
	var n: int = hose.multimesh.instance_count
	for i in n:
		var t: float = float(i + 1) / float(n)
		var p: Vector3 = mid * (2.0 * t * (1.0 - t)) + end * (t * t)
		var v := p - last
		var z := v.normalized()
		var x := Vector3.UP.cross(z).normalized()
		hose.multimesh.set_instance_transform(i, Transform3D(Basis(x, z.cross(x), v), last))
		last = p
	bask.position = d

## The director lights, for whoever is on the boom.
func _draw_lamps() -> void:
	var rows: Array = ac._model.get("aar_lamps", [])
	if rows.is_empty():
		return
	var at := Vector2i(-1, -1)
	for i in _stations.size():
		if String(_stations[i]["kind"]) == "boom" and _usable(_users[i]) and _deploy > 0.5:
			var e: Vector3 = ac.global_transform.affine_inverse() * (_users[i] as Aircraft).refuel.port() - rest_of(i)
			at = Vector2i(clampi(2 + roundi(e.y / 1.6), 0, 4), clampi(2 + roundi(e.z / 1.6), 0, 4))
	if at == _lamps_at:
		return
	_lamps_at = at
	for r in 2:
		for i in 5:
			(rows[r][i] as MeshInstance3D).material_override = RefuelGear.director(i, true) if i == at[r] else null

# ---------------------------------------------------- taking it, by hand
## Every tick, by whoever is flying. True while fuel is going in.
func receive(delta: float) -> bool:
	flow = 0.0
	if _kind == "":
		return false
	var cap: float = float(ac.spec["fuel"])
	var full: bool = ac.fuel >= cap - 0.5
	if full:
		_topped = true
	elif ac.fuel < cap * 0.97:
		_topped = false              # thirsty enough to open up again
	if phase == "":
		tanker = nearest_tanker()
	elif not _usable(tanker):
		tanker = null
	var close := false
	if tanker != null:
		var rel: Vector3 = tanker.global_transform.affine_inverse() * ac.global_position
		close = rel.z > 0.0 and rel.length() < NEAR and not ac.on_ground \
			and (velocity_of(ac) - velocity_of(tanker)).length() < 60.0
	# nobody has to find a switch: in trail behind one, it opens
	ready = close and not (_topped and phase in ["", "back"]) and phase != "back"
	station = _pick_station(tanker) if tanker != null else -1
	if not ready or station < 0 or open < 0.98:
		_drop("boom disconnect" if _kind == "boom" else "off the basket")
		error = _port_error() if station >= 0 else Vector3.ZERO
		return false
	error = _port_error()
	var tk: AirRefuel = tanker.refuel
	var mine: bool = is_same(tk._users[station], ac) and tk._deploy >= 1.0
	var dv: float = (velocity_of(ac) - velocity_of(tanker)).length()
	var was := plug
	plug = mine and not full and _holds(tk, plug) and dv < (CLOSE_OUT if plug else CLOSE_IN)
	if not plug:
		plug = was
		_drop("boom disconnect" if _kind == "boom" else "off the basket")
		return false
	var at: Vector3 = tanker.global_transform.affine_inverse() * port()
	if not ac.refuelling:
		if (tk._tips[station] as Vector3).distance_to(at) > 0.35:
			return false             # on its way in
		ac.refuelling = true
		Sfx.play_ui(ac.get_tree().current_scene, "beep", -14.0, 1.3)
		ac._ap_say("contact — taking fuel from %s" % tanker.display_name())
	flow = float(tanker.spec.get("tanker", 40.0)) * (1.0 if _kind == "boom" else DROGUE_RATE)
	ac.fuel = minf(ac.fuel + flow * delta, cap)
	ac._refresh_mass()
	if ac.fuel >= cap - 0.5:
		_topped = true
		ac._ap_say("full — %d kg" % int(ac.fuel))
	return true

func _drop(why: String) -> void:
	if ac.refuelling and not _topped:
		ac._ap_say(why)
	ac.refuelling = false
	plug = false

func _port_error() -> Vector3:
	return tanker.global_transform.affine_inverse() * port() - tanker.refuel.rest_of(station)

## Whether our port is where station can reach it: tighter to make contact than
## to keep it.
func _holds(tk: AirRefuel, on: bool) -> bool:
	if _kind != "boom":
		return error.length() < (HOSE_SLACK if on else BASKET)
	var d: Vector3 = error + tk.rest_of(station) - (tk._stations[station]["at"] as Vector3)
	var el: float = atan2(-d.y, d.z)
	var az: float = absf(atan2(d.x, Vector2(d.y, d.z).length()))
	var ls := OUT_LEN if on else IN_LEN
	var es := OUT_EL if on else IN_EL
	return d.length() > ls.x and d.length() < ls.y and el > es.x and el < es.y \
		and az < (OUT_AZ if on else IN_AZ)

# ------------------------------------------------------------- the network
const NET_READY := 1 << 13
const NET_PLUG := 1 << 14

func flags() -> int:
	return (NET_READY if ready else 0) | (NET_PLUG if plug else 0)

func net_apply(f: int) -> void:
	if _kind == "":
		return
	ready = (f & NET_READY) != 0
	plug = (f & NET_PLUG) != 0
	ac.refuelling = plug

## A picture of somebody plugged in, put on the end of the boom. His packets
## place him against the tanker on HIS machine; here the two are each late by
## their own amount, which at a hundred and fifty metres a second is tens of
## metres of daylight between the boom and the aeroplane on it.
func net_hold(delta: float) -> void:
	if _kind == "":
		return
	if not plug and _net_blend <= 0.0:
		return
	_net_blend = move_toward(_net_blend, 1.0 if plug else 0.0, delta / 1.5)
	if not _usable(tanker):
		tanker = nearest_tanker()
	if tanker == null:
		return
	station = _pick_station(tanker)
	if station < 0:
		return
	var want: Vector3 = tanker.global_transform * tanker.refuel.rest_of(station)
	ac.global_position += (want - port()) * smoothstep(0.0, 1.0, _net_blend)

# ----------------------------------------------------------- the autopilot
## For the TAB menu: what picking it would do, or is doing.
func menu_note() -> String:
	if phase != "":
		return status()
	var t := nearest_tanker()
	if t == null:
		return "CALL A TANKER"
	return "%s  %.0f km" % [String(t.spec["name"]).get_slice(" ", 0),
		ac.global_position.distance_to(t.global_position) * 0.001]

func status() -> String:
	match phase:
		"call":
			return "TANKER ON ITS WAY"
		"rejoin":
			return "REJOIN"
		"join":
			return "ASTERN"
		"pre":
			return "PRE-CONTACT"
		"contact":
			return "CONTACT" if ac.refuelling else "CLOSING"
		"back":
			return "BACKING OFF"
	return "CONTACT" if ac.refuelling else ""

## Engage: "" if it will, or why not.
func begin() -> String:
	if _kind == "":
		return "this aircraft cannot refuel in the air"
	if ac.on_ground:
		return "refuelling: airborne first"
	if ac.fuel >= float(ac.spec["fuel"]) * 0.97:
		return "the tanks are full"
	tanker = nearest_tanker()
	_topped = false
	_thr = ac.power
	_vs0 = ac.linear_velocity.y
	_ay = 0.0
	if tanker == null:
		if not ac.get_tree().current_scene.has_method("call_tanker"):
			return "no tanker in the air"
		ac.get_tree().current_scene.call("call_tanker", ac)
		_to("call")
	else:
		_to("rejoin")
	return ""

func stop() -> void:
	phase = ""

func _to(p: String) -> void:
	phase = p
	_phase_t = 0.0
	_settled = 0.0

## Fly it. Sets the stick and the throttle, as the rest of the autopilot does.
func fly(delta: float) -> void:
	_phase_t += delta
	ac.airbrake = false
	ac.flaps = 0.0
	if ac.gear_down:
		ac.gear_down = false
	if not _usable(tanker) and phase != "call":
		ac._ap_say("the tanker is gone")
		ac.set_autopilot("hold")
		return
	if phase == "call":
		tanker = nearest_tanker()
		if tanker != null:
			_to("rejoin")
		elif _phase_t > 20.0:
			ac._ap_say("no tanker available")
			ac.set_autopilot("hold")
			return
		_steer(delta, _heading(), ac.ap_alt, maxf(velocity_of(ac).length(), 140.0), 30.0)
		return
	if station < 0:
		station = _pick_station(tanker)
	if station < 0:
		# every hose is in use: wait astern
		_trail(delta, tanker.global_transform * Vector3(60.0, -30.0, 150.0))
		return
	var tk: AirRefuel = tanker.refuel
	var off := Vector3.ZERO
	var vmax := 30.0
	match phase:
		"rejoin", "join":
			off = Vector3(0, -12.0, 80.0)
		"pre":
			off = Vector3(0, -1.5, 16.0)
			vmax = 4.0
		"contact":
			vmax = 1.2
		"back":
			off = Vector3(0, -16.0, 70.0)
			vmax = 6.0
	var want: Vector3 = tanker.global_transform * (tk.rest_of(station) + off)
	if phase == "rejoin":
		_trail(delta, want)
		return
	var frame := Basis(Vector3.UP, tanker.global_rotation.y)
	var e: Vector3 = frame.inverse() * (want - port())
	_form(delta, e, frame, vmax)
	var v: Vector3 = frame.inverse() * (velocity_of(ac) - velocity_of(tanker))
	var snug: float = 8.0 if phase == "join" else (0.9 if _kind == "boom" else 0.55)
	_settled = _settled + delta if e.length() < snug and v.length() < 1.2 else 0.0
	match phase:
		"join":
			if e.length() > 1600.0:
				_to("rejoin")
			elif _settled > 1.0:
				_to("pre")
		"pre":
			if _settled > 1.0 and open >= 0.98 and tk._deploy >= 1.0:
				_to("contact")
		"contact":
			if _topped:
				ac._ap_say("refuelling complete — %d kg" % int(ac.fuel))
				_to("back")
			elif error.z < -3.0 or (not ac.refuelling and _phase_t > 45.0):
				_to("pre")             # past it, or it will not go in: back and again
		"back":
			if e.length() < 12.0 or _phase_t > 30.0:
				ac.set_autopilot("hold")
				ac.ap_alt = ac.global_position.y - 120.0

## Getting to it from anywhere: at where it will be, up to its height, and in
## from behind.
func _trail(delta: float, want: Vector3) -> void:
	var tv := velocity_of(tanker)
	var rel: Vector3 = tanker.global_transform.affine_inverse() * ac.global_position
	var to: Vector3 = want - ac.global_position
	var turn: float = absf(wrapf(_heading() - atan2(tv.x, -tv.z), -PI, PI))
	if phase == "rejoin" and rel.z > 20.0 and to.length() < 1300.0 and turn < deg_to_rad(35.0):
		_to("join")
		return
	if rel.z < 200.0:
		# ahead of it or abeam: round behind first
		to = tanker.global_transform * Vector3(signf(rel.x) * 900.0, 0.0, 3000.0) - ac.global_position
	var flat := Vector3(to.x, 0, to.z)
	var over: float = clampf(sqrt(1.3 * flat.length()), 4.0, 75.0)
	var spd: float = minf(tv.length() + over, _tas(float(ac.spec["vne"]) * 0.92 / 1.94384))
	if rel.z < 200.0:
		spd = clampf(tv.length(), 130.0, spd)
	var aim: Vector3 = flat + tv * clampf(flat.length() / maxf(spd, 60.0), 0.0, 30.0)
	_steer(delta, atan2(aim.x, -aim.z), want.y, spd, 45.0)

func _heading() -> float:
	var f := -ac.global_transform.basis.z
	return atan2(f.x, -f.z)

## True airspeed for an indicated one, up here.
func _tas(ias_ms: float) -> float:
	return ias_ms * exp(maxf(ac.global_position.y, 0.0) / 17000.0)

# The loops. Every airframe from an F-16 to a C-17 flies on these, so each
# output is worked back through that airframe's own numbers -- the roll it can
# make, the pitch rate its stick asks for, the thrust it has for its weight --
# rather than being tuned to one of them.
var _thr := 0.5                  # the throttle that holds this speed
var _vs0 := 0.0
var _ay := 0.0

func _steer(delta: float, hdg: float, alt: float, spd: float, bank_deg: float) -> void:
	var v: float = maxf(velocity_of(ac).length(), 40.0)
	var herr: float = wrapf(hdg - _heading(), -PI, PI)
	var lim: float = deg_to_rad(bank_deg)
	_roll_to(clampf(herr * 1.5, -lim, lim))
	var climb: float = v * 0.16
	var goal: float = alt
	if ac.agl < 400.0:
		goal = maxf(alt, ac.global_position.y + 400.0 - ac.agl)
	_climb_at(delta, clampf((goal - ac.global_position.y) * 0.12, -climb, climb))
	_accelerate(delta, clampf((spd - v) * 0.3, -2.5, 4.0), 1.0)
	ac.airbrake = v > spd + 25.0

## Hold station: `e` is the way to go and `frame` the tanker's heading.
func _form(delta: float, e: Vector3, frame: Basis, vmax: float) -> void:
	var tv := velocity_of(tanker)
	var v: Vector3 = frame.inverse() * (velocity_of(ac) - tv)
	var side: float = clampf(e.x * 0.22, -minf(vmax, 9.0), minf(vmax, 9.0))
	var up: float = clampf(e.y * 0.25, -minf(vmax, 8.0), minf(vmax, 8.0))
	# no faster than it can be stopped from
	var fore: float = clampf(-e.z * 0.20, -vmax, vmax)
	fore = clampf(fore, -sqrt(0.9 * absf(e.z) + 0.01), sqrt(0.9 * absf(e.z) + 0.01))
	var tb: Basis = tanker.global_transform.basis
	var bank: float = atan2(-tb.x.y, tb.y.y)
	if _heavy():
		# Four lags in a row -- place, drift, bank, roll rate -- and a transport's
		# roll is the slowest of them. On the fighters' gains an E-3 swung wider
		# every time it came back; these put all four at the one pace it can fly.
		side = clampf(e.x * HEAVY_PACE * 0.25, -minf(vmax, 4.0), minf(vmax, 4.0))
		_roll_to(bank + clampf(atan((side - v.x) * HEAVY_PACE * 0.667 / 9.81), -0.20, 0.20))
	else:
		_roll_to(bank + clampf(atan((side - v.x) * 0.55 / 9.81), -0.40, 0.40))
	_climb_at(delta, tv.y + up)
	_accelerate(delta, clampf((fore + v.z) * 0.45, -2.5, 2.5), 0.78)
	ac.airbrake = -v.z > fore + 6.0

## How quickly a transport is asked to settle on station, per second.
const HEAVY_PACE := 0.4

## A wing too big for its ailerons to move quickly: transports and the bombers.
func _heavy() -> bool:
	return float(ac.spec["roll_torque"]) < 3.0 * (ac.spec["inertia"] as Vector3).z

func _roll_to(want: float) -> void:
	var b := ac.global_transform.basis
	var bank: float = atan2(-b.x.y, b.y.y)
	var can: float = float(ac.spec["max_roll_rate"])
	var rr: float = ac.angular_velocity.dot(-b.z)
	if _heavy():
		# The stick asks for a rate and these take seconds to reach one, so the
		# acceleration wanted is worked back through the ailerons, the damping
		# and the flight law (`Aircraft`, "want_rr") to the stick that gives it.
		var iz: float = (ac.spec["inertia"] as Vector3).z
		var qn: float = clampf(0.6125 * ac.ias * ac.ias / Aircraft.Q_REF, 0.03, 1.35)
		var acc: float = wrapf(want - bank, -PI, PI) * 6.0 * HEAVY_PACE * HEAVY_PACE - rr * 4.0 * HEAVY_PACE
		var cmd: float = (acc * iz + rr * float(ac.spec["roll_damp"]) * (qn + 0.04)) \
			/ (float(ac.spec["roll_torque"]) * qn)
		ac.in_roll = clampf(((cmd - ac._rr_i) / 1.4 + rr) / can, -1.0, 1.0)
		ac.in_yaw = 0.0
		return
	# the rate that takes the bank out in a second, as a share of what it has
	ac.in_roll = clampf((wrapf(want - bank, -PI, PI) * 1.3 - rr * 0.35) / can, -1.0, 1.0)
	ac.in_yaw = 0.0

func _climb_at(delta: float, want_vs: float) -> void:
	var v: float = maxf(ac.linear_velocity.length(), 40.0)
	var vs: float = ac.linear_velocity.y
	_ay = lerpf(_ay, (vs - _vs0) / maxf(delta, 0.001), clampf(delta * 5.0, 0.0, 1.0))
	_vs0 = vs
	var b := ac.global_transform.basis
	var bank: float = atan2(-b.x.y, b.y.y)
	var q: float = (want_vs - vs) / v * 0.95 - _ay / v * 0.8
	# and what a level turn needs, or it sinks in one
	q += 9.81 / v * tan(clampf(bank, -1.0, 1.0)) * sin(bank)
	var cap: float = float(ac.spec["max_pitch_rate"])
	cap = minf(cap, 9.81 * (float(ac.spec["g_limit"]) if q > 0.0 else 3.5) / v)
	ac.in_pitch = clampf(q / cap, -0.8, 0.8)

func _accelerate(delta: float, a: float, top: float) -> void:
	var rho: float = exp(-maxf(ac.global_position.y, 0.0) / 8500.0)
	var per: float = ac.mass * 0.78 / (float(ac.spec["thrust_mil"]) * pow(clampf(rho, 0.15, 1.0), 0.65))
	var t: float = _thr + a * per
	if t > 0.0 and t < top:
		_thr = clampf(_thr + a * per * 0.35 * delta, 0.0, top)
	ac.throttle = clampf(t, 0.0, top)

# ---------------------------------------------------------------- the tanker
var _track := 0.0
var _track_alt := 0.0
var _leg_t := 0.0
var _on_track := false

## The tanker's own pilot: a long racetrack at one height and one speed, gentle
## enough to be followed round. It does not turn for the next leg while anyone
## is on it or coming in, and slows down for a receiver that cannot keep up.
func fly_tanker(delta: float) -> void:
	if not _on_track:
		_on_track = true
		_track = _heading()
		_track_alt = ac.global_position.y
		_thr = ac.power
	var busy := false
	var spd := TANKER_SPEED
	for n in ac.get_tree().get_nodes_in_group("receivers"):
		var r := n as Aircraft
		if r == null or not r.alive:
			continue
		if _users.has(r) or (is_same(r.refuel.tanker, ac) and r.refuel.phase != ""):
			busy = true
			spd = minf(spd, _tas(float(r.spec["vne"]) * 0.80 / 1.94384))
	_leg_t += delta
	if _leg_t > 150.0 and not busy or _leg_t > 1500.0:
		_leg_t = 0.0
		_track = wrapf(_track + PI, -PI, PI)
	# over the hills, seen a minute off
	var f := velocity_of(ac) * 60.0
	var p := ac.global_position + f
	_track_alt = maxf(_track_alt, maxf(Sim.height_at(p.x, p.z), Sim.height_at(p.x - f.x * 0.5, p.z - f.z * 0.5)) + 1500.0)
	_steer(delta, _track, _track_alt, spd, 14.0)
