class_name WalkerArms
extends RefCounted
## What a man's hands do with weapons: changing them, the trigger and the selector, reloading, throwing, the launchers' seeker, the mortar on the ground, and the sights' power. Split out of `walker.gd`; every walker has one as `arms`.

var w: Walker

## What is in the hand that is throwing: "frag", or what he has besides (`Walker.lob`).
var _throwing := "frag"

## The mortar, when it is set up on the ground rather than carried.
var tube: MortarTube = null

var _tone_t := 0.0

var _burst_left := 0

var _queued := 0.0

var _reload_mark := 0

var _reload_empty := false
## A drum that swings out to load: "open", "load" once a round, "close"; ""
## for anything else. And whether the trigger has called off the loading.
var drum_stage := ""
var _drum_stop := false
const DRUM_OPEN := 0.70
const DRUM_CLOSE := 0.55
## How long the hand takes to work a pump, back and forward.
const PUMP_SPAN := 0.48

var _cycle_snd := "pump"

func _init(owner_node: Walker) -> void:
	w = owner_node

## The view is away on a round he has just fired (`Walker._tick_away`): his hands go on
## with what they were at -- the bolt, the pump, the magazine, a grenade on its way over --
## and R is answered; nothing else is begun.
func go_on(delta: float) -> void:
	_settle(delta)
	_go_on_throwing(delta)
	_work_pump(delta)
	var g: Dictionary = w.gun_spec()
	if _wants_reload(g):
		_begin_reload(g)
	if w.reloading > 0.0:
		_work_reload(delta, g, false)
	w._trigger_was = w._trigger()

## What passes of itself, whatever the hands are doing.
func _settle(delta: float) -> void:
	w._shot_cd = maxf(w._shot_cd - delta, 0.0)
	_queued = maxf(_queued - delta, 0.0)
	w.watched = maxf(w.watched - delta, 0.0)
	# a drone in his pack fills up again: a third of a minute from nothing
	if w.equip == "quad" and w.equip_n > 0 and w.equip_n < 100:
		_gas += delta * 5.0
		if _gas >= 1.0:
			_gas -= 1.0
			w.equip_n += 1
	# It settles in a fraction of a second, as the weapon does. At a flat
	# 0.035 rad/s a full bloom on a weapon with a loose hip figure (the LMG,
	# the DMR: 0.054 rad) took a second and a half to go, so every aimed
	# shot after the first went out with most of it still on.
	w._bloom = maxf(w._bloom * exp(-delta * 3.0) - delta * 0.004, 0.0)
	w._recoil = lerpf(w._recoil, 0.0, clampf(delta * 8.0, 0, 1))
	w.hit_t = maxf(w.hit_t - delta, 0.0)
	w.kill_t = maxf(w.kill_t - delta, 0.0)
	w.hurt_t = maxf(w.hurt_t - delta, 0.0)
	w._since_hit += delta
	w._supp_quiet += delta
	if w._supp_quiet > 0.8:
		w.suppression = maxf(w.suppression - delta * 0.35, 0.0)
	if w.regen and w._since_hit > 5.0 and w.suppression < 0.25 and w.health < 100.0:
		w.health = minf(w.health + delta * 22.0, 100.0)

func _go_on_throwing(delta: float) -> void:
	if w._throw_t < 0.0:
		return
	# it leaves the hand when the arm comes through, not when the key
	# goes down
	var was_t := w._throw_t
	w._throw_t += delta / 0.62
	if was_t < 0.62 and w._throw_t >= 0.62:
		_throw()
	if w._throw_t >= 1.0:
		w._throw_t = -1.0

## The shotgun has to be worked between shots, and a rifle's bolt.
func _work_pump(delta: float) -> void:
	if w._pump_t >= 0.0:
		w._pump_t += delta / PUMP_SPAN
		if w._pump_t >= 1.0:
			w._pump_t = -1.0
	if w._pump_in > 0.0:
		w._pump_in -= delta
		if w._pump_in <= 0.0:
			Sfx.play_at(w.get_tree().current_scene, _cycle_snd, w.global_position + Vector3(0, 1.4, 0), -8.0,
				randf_range(0.95, 1.05), 60.0)

func _wants_reload(g: Dictionary) -> bool:
	return Sim.tapped(&"reload") and w.reloading <= 0.0 and w.ammo < int(g["mag"]) and w.spare > 0

## Everything the hands do in a tick: change weapon, reload, throw, shoot.
func _fight(delta: float) -> void:
	_settle(delta)
	var world := w.get_tree().current_scene
	var g: Dictionary = w.gun_spec()

	for wi in w.slots.size():
		if Sim.tapped(StringName("weapon_%d" % (wi + 1))) and wi != w.slot and w._grab_t < 0.0:
			w._rounds[w.kit_idx] = w.ammo
			w._spare[w.kit_idx] = w.spare
			w.slot = wi
			w._take_up(int(w.slots[wi]))
			return
	_equipment_key(delta)
	var want_frag: bool = Sim.tapped(&"grenade") and w.grenades > 0
	var want_lob: bool = Sim.tapped(&"flashbang") and w.lobs > 0
	if (want_frag or want_lob) and w._shot_cd < 0.2 and w._throw_t < 0.0 \
			and w.reloading <= 0.0:
		_throwing = "frag" if want_frag else w.lob
		w._throw_t = 0.0
		w._shot_cd = 0.75
		Sfx.play_ui(world, "pin", -6.0)
	# the knife
	if Sim.tapped(&"melee") and w._melee_t < 0.0 and w._throw_t < 0.0 and w._grab_t < 0.0 \
			and w._trav == "" and not w.prone:
		w._melee_t = 0.0
		w.melee_landed = false
		w._shot_cd = maxf(w._shot_cd, Melee.SPAN)
		Melee.swish(w)
	if w._melee_t >= 0.0:
		w._melee_t += delta / Melee.SPAN
		if not w.melee_landed and w._melee_t >= Melee.STRIKE:
			w.melee_landed = true
			var face := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
			var v: Node3D = Melee.victim(w, w.side, face)
			# nobody to put the knife in, and a shut door in front: it is kicked in
			var dr: Door = Door.facing(w.global_position + Vector3(0, 1.0, 0), face) \
				if v == null else null
			var car: Tank = _car_in_reach(face) if v == null and dr == null else null
			if dr != null:
				dr.smash(face * 7.0)
			elif car != null:
				# the knife's butt, or a boot, into a car where he is facing it
				var cp := CarPanels.of(car)
				var at: Vector3 = w.global_position + Vector3(0, 0.9, 0) + face * 0.6
				var lp: Vector3 = car.to_local(at)
				at = car.to_global(lp.clamp(car.bounds.position, car.bounds.end))
				if cp != null:
					cp.melee(at, face, 25.0, w)
				else:
					car.take_hit(2.5, w)
			elif v != null or not Gathering.strike(w, face):
				Melee.strike(w, v)
		if w._melee_t >= 1.0:
			w._melee_t = -1.0
	_go_on_throwing(delta)
	_work_pump(delta)

	if w.binos and w._trigger():
		# the first pull puts the glasses down; it takes a second to shoot
		w.binos = false
		w._ui_click = true
	w._steady(delta)
	# the selector
	if Sim.tapped(&"fire_mode"):
		var ms: Array = Walker.modes_of(g)
		if ms.size() > 1:
			var nxt: String = String(ms[(ms.find(w.mode_now()) + 1) % ms.size()])
			w.fire_mode[w.kit_idx] = nxt
			_burst_left = 0
			Sfx.play_ui(world, "clink", -12.0, 1.3)
			Sim.report("%s — %s" % [String(g["name"]), Walker.mode_name(nxt)], Sim.Ev.INFO)
	var pulled: bool = w._trigger() and w._block < 0.4 and w._melee_t < 0.0
	var edge: bool = pulled and not w._trigger_was
	w._trigger_was = pulled
	if _wants_reload(g):
		_begin_reload(g)
	if w.reloading > 0.0:
		_work_reload(delta, g, edge)
		return
	if String(g.get("launcher", "")) == "mortar":
		_work_mortar(delta, g, edge)
		return

	# Down the sights it goes where it is pointed; from the hip it does not.
	var s: float = lerpf(float(g["hip"]), float(g["ads"]), w._ads)
	# held up over the wall, or out round it, and not looked along
	if w.cover.blind_now():
		s = w.cover.blind_spread(s)
	var loose: float = 1.0 - 0.75 * w._ads
	if w.prone:
		s *= 0.45
	elif w.crouching:
		s *= 0.7
	s += clampf(Vector2(w.vel.x, w.vel.z).length() / Walker.RUN, 0.0, 1.0) * float(g["hip"]) * 1.4 * loose
	if not w.on_floor:
		s += float(g["hip"]) * 2.0
	# The bloom is the weapon jumping about from the hip. On the sights the
	# recoil is in the view (the climb and the side kick, which the eye has
	# to bring back), not in where the rounds go besides: a quarter of the
	# hip bloom there put a sustained burst from a SAW, or a DMR fired at
	# its rate, five times wider than the sights' own spread.
	var bloom_k: float = 1.0 - 0.92 * w._ads
	if w.mounted or w.prone:
		bloom_k *= 0.5
	s += w._bloom * bloom_k
	# under fire: nobody holds a sight picture with rounds cracking past
	s = s * (1.0 + 1.2 * w.suppression) + float(g["hip"]) * 0.5 * w.suppression
	w.spread_now = s

	if edge:
		_queued = 0.12
	_seek(delta, g)
	var mode: String = w.mode_now()
	if edge and mode == "burst":
		_burst_left = 3
	var want: bool
	match mode:
		"auto":
			want = pulled
		"burst":
			want = _burst_left > 0
		_:
			want = _queued > 0.0
	if not want or w._shot_cd > 0.0 or w.body._ready_s < 0.75:
		return
	_queued = 0.0
	if _burst_left > 0:
		_burst_left -= 1
	if w.ammo <= 0:
		_burst_left = 0
		if edge or mode != "auto":
			Sfx.play_ui(world, "dry", -6.0)
		if w.spare > 0:
			_begin_reload(g)
		else:
			w._shot_cd = 0.25
		return
	w._shot_cd = float(g["cd"])
	w.ammo -= 1
	w._rounds[w.kit_idx] = w.ammo
	var from: Vector3 = w.body.muzzle_pos()
	# the end of the barrel, wherever the round is sent from
	var mouth: Vector3 = from
	# The round leaves the muzzle but it goes where the eye is looking: find
	# what is under the crosshair and send it there. Fired parallel to the
	# view instead, a rifle held beside the head puts every shot a hand's
	# width off, and a camera over the shoulder puts them a pace off.
	var look := -w._aim_xf.basis.z
	var eye := w._aim_xf.origin
	var skip: float = maxf((w.body.eye_pos() - eye).dot(look), 0.0) + 0.6
	var start: Vector3 = eye + look * skip
	# What is under the crosshair: the first wall, prop or piece of ground the
	# line of sight meets.
	#
	# Ground under the crosshair used to be pushed out to sixty metres, to
	# keep a fold in the road from catching the rounds -- which put the mark
	# underground, and from a muzzle lower than the eye every round aimed at
	# the road came down metres short of it. Lying down that is every shot.
	# The fold is dealt with below, for what it is.
	var seen: float = Firearm.sight_range(start, look, 600.0)
	var mark: Vector3 = start + look * seen
	# And held up for the drop over that distance, so it lands where it is
	# pointed. Laid flat on the crosshair, a rifle round at three hundred
	# metres is half a metre low, and along a line skimming the road that is
	# a hundred metres short.
	# Only for something actually there: with nothing under the crosshair the
	# "mark" is just how far the look was taken, and holding up for six
	# hundred metres lobs the round over the line of sight on the way.
	# What it falls under: a rifle round all of it, a rocket a little (its
	# motor holds it up), a guided missile none. The launcher table calls the
	# AT4 a "rocket" -- this asked for "law" and so held an AT4 up for a
	# rifle round's drop.
	var launcher := String(g.get("launcher", ""))
	var guided: bool = launcher == "sam" or launcher == "atgm"
	var fall: float = 3.0 if launcher == "rocket" else (0.0 if guided else 9.81)
	var speed: float = float(g["muzzle"])
	# rounds and the 40 mm fly the whole model; the AT4's motor holds it up
	var air_k: float = Firearm.drag_of(g) if launcher != "rocket" else -1.0
	# A rifle is sighted in, not ranged. It used to be laid for the drop over
	# however far it was to whatever was under the crosshair -- and people
	# are not in that answer, only walls and ground: a man in a doorway with a
	# wall three hundred metres behind him had every round laid for three
	# hundred metres and sent over his head. Now the round crosses the line of
	# sight at the weapon's zero, and the turrets move it from there: closer
	# than the zero it is a touch high, further out it drops, and the drop is
	# the shooter's to hold over or dial. Launchers range themselves.
	var zeroed: bool = launcher == ""
	var lay_at: Vector3 = mark
	var sky: bool = seen >= 599.0
	if zeroed:
		lay_at = start + look * w.zero_of(g)
		sky = false
	var aim: Vector3 = _lay(from, lay_at, speed, fall, sky, air_k)
	# a grenade launcher is laid well above the line of sight at range
	var off_line: float = 0.0 if launcher == "gl" else 0.5
	if mark.distance_to(from) < 1.6 or aim.dot(look) < off_line:
		aim = look
	elif _fouled(from, mark) and not _fouled(start, mark):
		# The muzzle cannot see what the eye can: a hump in the road a few
		# metres in front of a man lying down, the sill a rifle is rested on,
		# or anything below an over-the-shoulder view. The round goes from the
		# line of sight, which on the screen is clear all the way, instead of
		# into the ground in front of him. Only the round: what is seen and
		# heard of the shot is at the barrel (`mouth`).
		from = start
		aim = _lay(start, lay_at, speed, fall, sky, air_k)
	if zeroed:
		aim = w.turrets(aim, look, w.kit_idx)
	if g.get("flame", false):
		# Pointed, not laid. Laid like a round to the weapon's zero at a
		# muzzle speed of seventeen metres a second, the only solution was a
		# lob nearly straight up, and the jet went into the sky. Its sag is
		# drawn by `Flame`; where it goes is where he is looking.
		aim = look
	var quiet: bool = w.is_quiet()
	if g.has("launcher"):
		if guided:
			if not is_instance_valid(w.lock_target) or w.lock_t < w.lock_time():
				# no tone, no shot: it will not leave the tube without a lock
				w.ammo += 1
				w._rounds[w.kit_idx] = w.ammo
				w._shot_cd = 0.3
				Sfx.play_ui(world, "dry", -6.0)
				Sim.report("no lock — hold the sights on %s" % (
					"an aircraft" if launcher == "sam" else "a vehicle of theirs"), Sim.Ev.BAD)
				return
			# (nothing low stops one in its first quarter of a second)
			if launcher == "sam":
				Firearm.sam(world, w, w.side, mouth, look, w.lock_target)
			else:
				Firearm.javelin(world, w, w.side, mouth, look, w.lock_target, mode == "direct")
			w.lock_t = 0.0
		elif String(g["launcher"]) == "gl":
			Firearm.grenade40(world, w, w.side, g, from, aim, mouth)
		else:
			Firearm.rocket(world, w, w.side, g, from, aim, mouth)
	else:
		# Inside an aircraft the round has the aircraft's speed as well as its
		# own. Where it goes from there -- out over the ramp, or into the
		# inside of the fuselage -- is the round's business: `Effects.hull_hit`.
		var carrier_vel := Vector3.ZERO
		# (aboard a starship it goes with the ship instead: `Tracer._ride`)
		if w.frame != null and is_instance_valid(w.frame_owner) and not (w.frame_owner is Starship):
			carrier_vel = w.frame_owner.get_meta("net_vel") if w.frame_owner.has_meta("net_vel") \
				else (w.frame_owner.get("linear_velocity") if "linear_velocity" in w.frame_owner else Vector3.ZERO)
		Firearm.fire(world, w, w.side, g, from, aim, s, 1.0, quiet, carrier_vel, w.body.muzzle, mouth)
		ServiceRecord.shot(String(g["id"]))
		if w.cover.blind_now():
			w.cover.blind_shots += 1
		# and on everyone else's screen: the flash, the report and the round
		var nl: Variant = world.get("net") if world != null else null
		if nl != null and is_instance_valid(nl) and (nl as NetLink).active:
			# a shotgun's load with it ("shotgun/bird"): the pattern and the
			# wounds it leaves are drawn from it there
			var kit_s: String = String(g["id"]) + ("/" + String(g["load"]) if g.has("load") else "")
			(nl as NetLink).send_foot_shot(from, aim, kit_s, quiet, carrier_vel)
	if is_instance_valid(w.arena) and w.arena.has_method("heard"):
		# a suppressed shot is heard by whoever is in the same yard, no further
		w.arena.heard(from, w.side, 14.0 if quiet else 75.0)
	# The kick: most of it comes back on its own, some of it you have to pull
	# down yourself, and it never climbs quite straight.
	var k: float = float(g["kick"]) * (1.0 - 0.35 * w._ads) \
		* (0.55 if w.prone else (0.8 if w.crouching else 1.0))
	# rested on something, the something takes most of it
	if w.mounted:
		k *= 0.45
	w.pitch = minf(w.pitch + k * 0.45, 1.35)
	w._recoil = minf(w._recoil + k * 0.9, 0.12)
	w.yaw += randf_range(-1.0, 1.0) * float(g["side"]) * (1.0 - 0.3 * w._ads) * (0.4 if w.mounted else 1.0)
	w._bloom = minf(w._bloom + float(g["hip"]) * 0.22, float(g["hip"]) * 1.6)
	w.body.kick(clampf(float(g["kick"]) * 34.0, 0.3, 1.5))
	# Working the action between shots: a pump, a bolt, or nothing -- a drum
	# launcher is loaded one round at a time but fires straight off the next.
	var cyc := String(g.get("cycle", "pump" if g.get("shells", false) else ""))
	if cyc != "":
		_cycle_snd = cyc
		w._pump_in = 0.24 if cyc == "pump" else 0.40
		if cyc == "pump":
			# the support hand runs the pump back and forward again: the
			# sound is it reaching the back of its stroke
			w._pump_t = 0.0

## The mortar is worked from the ground: the first pull sets it up where he
## stands (stand still for it), the sights button -- or a pull with nothing
## plotted -- opens the map to lay it on a fire mission, and each pull after
## that puts a round down the tube onto the mission. Moving off it, or taking
## up another weapon, packs it up.
func _work_mortar(delta: float, g: Dictionary, edge: bool) -> void:
	var world := w.get_tree().current_scene
	var moving: bool = Vector2(w.vel.x, w.vel.z).length() > 0.8 or not w.on_floor or w.frame != null
	if not is_instance_valid(tube):
		tube = null
		if edge:
			if moving:
				Sim.report("mortar: stand still to set it up", Sim.Ev.BAD)
			else:
				tube = MortarTube.new()
				tube.spec = g
				world.add_child(tube)
				var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
				var at: Vector3 = w.global_position + fwd * 0.7
				tube.global_position = Vector3(at.x, w.global_position.y, at.z)
				if is_instance_valid(w.body.gun_node):
					w.body.gun_node.visible = false
				Sfx.play_ui(world, "cloth", -6.0, 0.8)
				Sim.report("setting up the mortar…", Sim.Ev.INFO)
		return
	if moving or Vector2(tube.global_position.x - w.global_position.x,
			tube.global_position.z - w.global_position.z).length() > MortarTube.STAY:
		_pack_tube()
		Sim.report("mortar packed up", Sim.Ev.INFO)
		return
	if tube.work(delta):
		Sfx.play_ui(world, "clink", -8.0, 0.9)
		Sim.report("mortar ready — RMB to plot a fire mission on the map", Sim.Ev.GOOD)
	if not tube.ready_to_fire():
		return
	if Sim.tapped(&"ads") or (edge and tube.mission == Vector3.INF):
		_plot_mission()
		return
	if not edge or w._shot_cd > 0.0 or tube.mission == Vector3.INF:
		return
	if w.ammo <= 0:
		Sfx.play_ui(world, "dry", -6.0)
		if w.spare > 0:
			_begin_reload(g)
		return
	w._shot_cd = float(g["cd"])
	w.ammo -= 1
	w._rounds[w.kit_idx] = w.ammo
	var mr: MortarRound = tube.fire(w, w.arena)
	world.add_child(mr)
	if Sim.net != null:
		Sim.net.launches.share_round(mr)
	Sfx.play_at(world, "thump", mr.from, 2.0, 0.9, 1500.0)
	Effects.dust(world, tube.global_position, 1.2)
	if is_instance_valid(w.arena) and w.arena.has_method("heard"):
		w.arena.heard(mr.from, w.side, 90.0)
	Sim.report("round out — %d m, %.0f seconds" % [int(Vector2(tube.mission.x - mr.from.x,
		tube.mission.z - mr.from.z).length()), mr.flight], Sim.Ev.INFO)

## Open the map to lay the tube on a fire mission: a line from the tube to
## the cursor with the range on it, and a click where it is to go.
func _plot_mission() -> void:
	var world := w.get_tree().current_scene
	var map: Variant = world.get("map") if world != null else null
	if map == null or not is_instance_valid(map) or not is_instance_valid(tube):
		return
	var t: MortarTube = tube
	(map as MapView).pick("FIRE MISSION", func(p: Vector3):
		if not is_instance_valid(t):
			return
		var why: String = t.cannot_reach(p)
		if why != "":
			Sim.report("mortar: " + why, Sim.Ev.BAD)
			return
		t.lay_on(p)
		Sim.report("fire mission laid — %d m. Fire when ready" % int(Vector2(p.x - t.global_position.x,
			p.z - t.global_position.z).length()), Sim.Ev.GOOD))
	# measured from the tube, not from wherever the map's last line began
	(map as MapView).pick_from = tube.global_position

## Take the mortar back up off the ground.
func _pack_tube() -> void:
	if is_instance_valid(tube):
		tube.queue_free()
	tube = null
	if is_instance_valid(w.body) and is_instance_valid(w.body.gun_node):
		w.body.gun_node.visible = true

## The seeker. With the missile up and the sights on something that flies,
## it takes a moment to settle; look away and it lets go.
## Which way to send a round so it comes down on the mark: the arc for its
## speed and what it falls under, or as far as it will go toward the mark if
## the mark is out of reach. With nothing under the crosshair there is no
## distance to allow for, and it goes the way it is pointed.
func _lay(from: Vector3, mark: Vector3, speed: float, fall: float, open_sky: bool,
		k := -1.0) -> Vector3:
	if open_sky or fall <= 0.0:
		return (mark - from).normalized()
	var d: Vector3 = Firearm.lob(from, mark, speed, fall)
	if d != Vector3.ZERO:
		if k >= 0.0:
			# The vacuum arc is the first guess; the round flies through air on
			# a turning planet, so the guess is corrected against that until it
			# comes down on the mark. Inside the first thirty metres the two are
			# the same and this costs a step or two.
			var sol: Dictionary = Ballistics.solve(from, mark, speed, k, d)
			if not sol.is_empty():
				return sol["dir"]
		return d
	var h := Vector3(mark.x - from.x, 0.0, mark.z - from.z)
	return (h.normalized() + Vector3.UP).normalized() if h.length() > 0.01 \
		else (mark - from).normalized()

## Whether something stands between two points: a wall or a prop anywhere
## along it, or the ground in the first stretch of it, where a line from a man
## lying down is closest to the road. The far end is the mark itself, which is
## on whatever it hit, so the last few per cent do not count.
func _fouled(a: Vector3, b: Vector3) -> bool:
	var span: float = a.distance_to(b)
	if span < 0.5:
		return false
	if Obstacles.segment(a, b) < 0.97:
		return true
	var dir: Vector3 = (b - a) / span
	var near: float = minf(span * 0.97, 25.0)
	var s := 0.4
	while s < near:
		var p: Vector3 = a + dir * s
		if p.y < Sim.height_at(p.x, p.z):
			return true
		s += 0.5
	return false

func _seek(delta: float, g: Dictionary) -> void:
	var armour: bool = String(g.get("launcher", "")) == "atgm"
	if not (armour or String(g.get("launcher", "")) == "sam") or w._ads < 0.6 or w.ammo <= 0:
		w.lock_target = null
		w.lock_t = 0.0
		return
	var eye := w._aim_xf.origin
	var look := -w._aim_xf.basis.z
	var best: Node3D = null
	var best_a := deg_to_rad(w.seek_cone())
	# as far as the round can fly, and a little short of it
	var far: float = float(WeaponSpec.get_spec("javelin" if armour else "manpads")["range"]) * 0.95
	var near: float = 25.0 if armour else 60.0
	Sim.hit_scan()
	for i in Sim.hit_nodes.size():
		if Sim.hit_team[i] == w.side:
			continue
		var to: Vector3 = Sim.hit_pos[i] - eye
		var d: float = to.length()
		if d > far or d < near:
			continue
		# (anywhere on it will do, and near to a tank is a wide thing)
		var ang: float = look.angle_to(to) - (atan(2.5 / d) if armour else 0.0)
		if ang >= best_a:
			continue
		var n: Variant = Sim.hit_nodes[i]
		if not is_instance_valid(n) or not n.is_alive() or not (TankKiller.takes(n) if armour else n is Aircraft):
			continue
		var at: Vector3 = (n as Node3D).global_position
		# the hull of it, or with that behind a wall the turret
		if _sees(eye, at + Vector3.UP * 1.2) or _sees(eye, at + Vector3.UP * 2.2) if armour else _sees(eye, at):
			best_a = ang
			best = n
	if best != w.lock_target:
		w.lock_t = 0.0
	w.lock_target = best
	if best != null:
		var before := w.lock_t
		w.lock_t += delta
		if before < w.lock_time() and w.lock_t >= w.lock_time():
			Sfx.play_ui(w.get_tree().current_scene, "killmark", -6.0, 1.4)
		# The seeker's tone: a slow tick while it is working on something,
		# quick and higher once it has it. The eye is on the aeroplane, not on
		# the words under the ring, and this is what says "now".
		_tone_t -= delta
		if _tone_t <= 0.0:
			var has_it: bool = w.lock_t >= w.lock_time()
			_tone_t = 0.27 if has_it else 0.6
			Sfx.play_ui(w.get_tree().current_scene, "beep", -14.0 if has_it else -20.0,
				2.0 if has_it else 1.0)
	else:
		_tone_t = 0.0

## Nothing in the way of it: no wall, no smoke, no hill.
static func _sees(from: Vector3, at: Vector3) -> bool:
	return Firearm.can_see(from, at) and Sim.line_of_sight(from, at)

func _begin_reload(g: Dictionary) -> void:
	clip_again = false
	w._reload_span = maxf(float(g["reload"]), 0.05)
	drum_stage = ""
	_drum_stop = false
	if g.get("swing_drum", false):
		drum_stage = "open"
		w._reload_span = DRUM_OPEN
	w.reloading = w._reload_span
	_reload_mark = 0
	_reload_empty = w.ammo <= 0
	w._pump_in = 0.0
	w._pump_t = -1.0

## A reload is something the hands do in stages, each of which you can hear.
func _work_reload(delta: float, g: Dictionary, trigger_edge: bool) -> void:
	var world := w.get_tree().current_scene
	var at := w.global_position + Vector3(0, 1.35, 0)
	w.reloading -= delta
	var p: float = 1.0 - clampf(w.reloading / w._reload_span, 0.0, 1.0)
	if drum_stage != "":
		_work_drum(p, g, trigger_edge, at)
		return
	if g.has("clip") or g.get("bow", false) or g.get("break", false) or g.get("revolver", false):
		_work_by_hand(p, g, at)
		return
	if g.get("shells", false):
		# one at a time into the tube, and the trigger breaks off the loading
		if _reload_mark == 0 and p > 0.55:
			_reload_mark = 1
			w.ammo += 1
			w.spare -= 1
			Sfx.play_at(world, "shell", at, -9.0, randf_range(0.95, 1.1), 40.0)
		if w.reloading <= 0.0:
			w._rounds[w.kit_idx] = w.ammo
			w._spare[w.kit_idx] = w.spare
			if w.ammo < int(g["mag"]) and w.spare > 0 and not trigger_edge and not w._trigger():
				w.reloading = w._reload_span
				_reload_mark = 0
			else:
				w.reloading = 0.0
				if _reload_empty and String(g.get("cycle", "pump")) != "":
					Sfx.play_at(world, String(g.get("cycle", "pump")), at, -8.0, 1.0, 60.0)
					w._shot_cd = 0.3
		return
	if _reload_mark == 0 and p > 0.22:
		_reload_mark = 1
		Sfx.play_at(world, "mag_out", at, -9.0, randf_range(0.95, 1.05), 40.0)
	elif _reload_mark == 1 and p > 0.66:
		_reload_mark = 2
		Sfx.play_at(world, "mag_in", at, -8.0, randf_range(0.95, 1.05), 40.0)
	elif _reload_mark == 2 and p > 0.86:
		_reload_mark = 3
		if _reload_empty:
			Sfx.play_at(world, String(g["work"]), at, -8.0, randf_range(0.95, 1.05), 40.0)
	if w.reloading <= 0.0:
		w.reloading = 0.0
		var take: int = mini(int(g["mag"]) - w.ammo, w.spare)
		w.ammo += take
		w.spare -= take
		w._rounds[w.kit_idx] = w.ammo
		w._spare[w.kit_idx] = w.spare

## A reload that is a man's hands and not a magazine: what each stage of it
## sounds like, as [when, clip, dB, pitch]; and the rounds go in at the end.
const BY_HAND := {
	# a turn-bolt with a stripper clip: the bolt up and back, the clip into
	# its guides, the thumb running the rounds down off it, the empty clip
	# flicked away, the bolt home and turned down
	"clip": [[0.09, "bolt", -7.0, 0.80], [0.56, "mag_in", -9.0, 1.30], [0.64, "shell", -8.0, 1.45],
		[0.70, "shell", -9.0, 1.35], [0.77, "clink", -15.0, 1.6], [0.88, "bolt", -6.0, 1.05]],
	# an arrow drawn from the quiver and its nock pressed on to the string
	"bow": [[0.30, "cloth", -12.0, 1.4], [0.68, "clink", -18.0, 0.55]],
	# the M79 broken open (the empty out with it), a grenade in, snapped shut
	"break": [[0.08, "mag_out", -7.0, 0.62], [0.22, "clink", -14.0, 0.7], [0.58, "shell", -7.0, 0.62],
		[0.90, "bolt", -5.0, 0.58]],
	# a revolver's cylinder pushed out, the rod pressed, a loader's rounds in, shut
	"cylinder": [[0.05, "clink", -12.0, 0.75], [0.21, "mag_out", -10.0, 1.3], [0.60, "mag_in", -9.0, 1.3],
		[0.88, "bolt", -8.0, 1.3]],
}

func _work_by_hand(p: float, g: Dictionary, at: Vector3) -> void:
	var world := w.get_tree().current_scene
	var kind: String = "clip" if g.has("clip") else ("bow" if g.get("bow", false) \
		else ("cylinder" if g.get("revolver", false) else "break"))
	var marks: Array = BY_HAND[kind]
	while _reload_mark < marks.size() and p >= float(marks[_reload_mark][0]):
		var m: Array = marks[_reload_mark]
		# between two clips the bolt stays open: neither drawn nor shut
		if kind == "clip" and ((_reload_mark == 0 and clip_again) \
				or (_reload_mark == marks.size() - 1 and clip_more(g))):
			_reload_mark += 1
			continue
		Sfx.play_at(world, String(m[1]), at, float(m[2]), float(m[3]) * randf_range(0.96, 1.04), 40.0)
		_reload_mark += 1
	if w.reloading <= 0.0:
		w.reloading = 0.0
		# a clip's worth at a time, however many it holds
		var take: int = mini(int(g["mag"]) - w.ammo, w.spare)
		if g.has("clip"):
			take = mini(take, int(g["clip"]))
		w.ammo += take
		w.spare -= take
		w._rounds[w.kit_idx] = w.ammo
		w._spare[w.kit_idx] = w.spare
		# the Enfield takes two clips: the second goes straight in after
		if g.has("clip") and w.ammo < int(g["mag"]) and w.spare > 0:
			w.reloading = w._reload_span
			_reload_mark = 0
			clip_again = true

## This clip follows another straight in, the bolt still open from it.
var clip_again := false
## Another clip will follow this one.
func clip_more(g: Dictionary) -> bool:
	var n: int = int(g.get("clip", 0))
	return n > 0 and w.ammo + n < int(g["mag"]) and w.spare > n

## The drum swung out and the cases dropped, a round into each tube that wants
## one, and the drum pushed home. The trigger breaks off the loading with
## whatever is in it; it fires once it is shut.
func _work_drum(p: float, g: Dictionary, trigger_edge: bool, at: Vector3) -> void:
	var world := w.get_tree().current_scene
	if trigger_edge and w.ammo > 0:
		_drum_stop = true
	var full: int = int(g["mag"])
	match drum_stage:
		"open":
			if _reload_mark == 0 and p > 0.18:
				_reload_mark = 1
				Sfx.play_at(world, "mag_out", at, -8.0, 0.85, 40.0)
		"load":
			if _reload_mark == 0 and p >= GunModel.DrumAction.SEATED:
				_reload_mark = 1
				w.ammo += 1
				w.spare -= 1
				w._rounds[w.kit_idx] = w.ammo
				w._spare[w.kit_idx] = w.spare
				Sfx.play_at(world, "shell", at, -8.0, randf_range(0.72, 0.80), 40.0)
		"close":
			if _reload_mark == 0 and p > 0.66:
				_reload_mark = 1
				Sfx.play_at(world, "mag_in", at, -7.0, 0.82, 40.0)
	if w.reloading > 0.0:
		return
	_reload_mark = 0
	if drum_stage == "close":
		drum_stage = ""
		w.reloading = 0.0
		if _drum_stop:
			_queued = 0.12
		return
	var more: bool = w.ammo < full and w.spare > 0 and not _drum_stop
	drum_stage = "load" if more else "close"
	w._reload_span = maxf(float(g["reload"]), 0.05) if more else DRUM_CLOSE
	w.reloading = w._reload_span

func _throw() -> void:
	if _throwing == "frag":
		w.grenades -= 1
	else:
		w.lobs -= 1
	var look := -w._aim_xf.basis.z
	# out of the hand that threw it
	var hand: Vector3 = w.body.fore_l.global_transform * Vector3(0, -Pilot.ARM_2, 0)
	var start: Vector3 = hand if hand.distance_to(w.body.eye_pos()) < 1.2 \
		else w.body.eye_pos() + look * 0.5
	var on := Vector3(w.vel.x, 0, w.vel.z) * 0.6
	var world := w.get_tree().current_scene
	if w.frame != null and is_instance_valid(w.frame):
		# inside a hold: thrown in the hold, and gentler -- it is a few
		# metres long -- with his own walking (already the hold's) on it
		var inv: Basis = w.frame.global_transform.basis.orthonormalized().inverse()
		Grenade.throw(world, w, w.side, _throwing, start, inv * (look * 9.0) + Vector3(0, 2.0, 0) + on,
			w.frame, w.frame_owner)
		return
	if _throwing == "flare":
		# up, and a little on ahead of him
		var ahead := Vector3(look.x, 0.0, look.z).normalized() * 9.0
		Grenade.throw(world, w, w.side, _throwing, start, ahead + Vector3(0.0, Grenade.FLARE_UP, 0.0) + on)
		return
	# A good overarm throw: eighteen metres a second with some loft on it --
	# about twenty metres thrown level, thirty-odd at a slight lob, and a little
	# over forty at best, which is what a strong arm manages. It fell sixteen
	# metres out at best under a heavy gravity, short of the next doorway.
	Grenade.throw(world, w, w.side, _throwing, start, look * 18.0 + Vector3(0, 4.0, 0) + on)

## A car he is facing and near enough to hit.
func _car_in_reach(face: Vector3) -> Tank:
	var p: Vector3 = w.global_position + Vector3(0, 0.9, 0) + face * 0.7
	for n in w.get_tree().get_nodes_in_group("boardable"):
		if n is Tank and (n as Tank).is_civil() and (n as Tank).alive and (n as Tank).hull_distance(p) < 0.45:
			return n
	return null

## How long the equipment key has been held, or -1.
var _equip_held := -1.0
## Past this, held, it is the detonator and not a tap.
const DETONATE_HOLD := 0.35

## The equipment key: a tap sets one down (a claymore, a mine) or throws it
## (C4); held, it sets off the C4 he has out.
func _equipment_key(delta: float) -> void:
	# (with ALT it is the weapon camera: `WorldControls._equipment_first`)
	if Sim.held(&"freelook"):
		at_work = null
		_equip_held = -1.0
		return
	if w.equip == "repair":
		_weld(delta, Sim.held(&"equipment"))
		return
	if w.equip == "quad":
		_drone(delta, Sim.held(&"equipment"))
		return
	if Sim.held(&"equipment"):
		if _equip_held < 0.0:
			_equip_held = 0.0
		var was: float = _equip_held
		_equip_held += delta
		if was < DETONATE_HOLD and _equip_held >= DETONATE_HOLD:
			var n: int = Charge.detonate(w.get_tree(), w)
			if n > 0:
				Sfx.play_at(w.get_tree().current_scene, "clink", w.global_position, -12.0, 2.2, 10.0)
		return
	if _equip_held >= 0.0 and _equip_held < DETONATE_HOLD and w.equip_n > 0 and w._throw_t < 0.0 \
			and w._melee_t < 0.0:
		_set_down()
	_equip_held = -1.0

## The drone (`Quadcopter`): a tap puts it up and gives him its eyes, or gives him them again if it
## is up already; held, it comes back to him.
func _drone(delta: float, on: bool) -> void:
	if on:
		var was: float = maxf(_equip_held, 0.0)
		_equip_held = was + delta
		if was < DETONATE_HOLD and _equip_held >= DETONATE_HOLD and w.quad != null:
			w.quad.call_home()
		return
	var tap: bool = _equip_held >= 0.0 and _equip_held < DETONATE_HOLD
	_equip_held = -1.0
	if not tap or not w.is_alive() or w._throw_t >= 0.0 or w._melee_t >= 0.0:
		return
	if w.quad == null:
		# (his from before he was killed, or got into something: it is still his)
		w.quad = Quadcopter.of_mine(w.get_tree())
		if w.quad != null:
			w.quad.owner_node = w
	if w.quad == null and w.equip_n > 0:
		if float(Killstreaks.emp_t[0]) > 0.0:
			Sim.report("the drone is dead: nothing electronic works", Sim.Ev.BAD)
		elif not w.on_floor or w.swimming or w.frame != null:
			Sim.report("not from here", Sim.Ev.INFO)
		else:
			w.quad = Quadcopter.send(w.get_tree().current_scene, w, w.side, w.global_position, w.yaw,
				Quadcopter.BATTERY * float(w.equip_n) / 100.0)
			w.equip_n = 0
	if w.quad != null:
		w.quad.look_through()

## The repair tool, held to the side of a vehicle that he is facing and near enough to: so much
## of its strength back in a second, or out of one of theirs. What is left in the bottle is
## `w.equip_n`, in hundredths, and it goes at so many a second.
const MEND := 16.0
const BURN := 26.0
const GAS := 4.0
const ARM := 2.4
var at_work: Tank = null:
	get:
		return at_work if is_instance_valid(at_work) else null
var _gas := 0.0
var _weld_t := 0.0

func _weld(delta: float, on: bool) -> void:
	at_work = null
	var hull: Tank = null
	var at := Vector3.ZERO
	var from: Vector3 = w._aim_xf.origin
	var to: Vector3 = from - w._aim_xf.basis.z * ARM
	if w.is_alive() and w.equip_n > 0 and w._throw_t < 0.0:
		var near := 1.01
		for n in w.get_tree().get_nodes_in_group("vehicles"):
			var t := n as Tank
			if t == null or not t.alive or t.global_position.distance_to(from) > t.hull_radius() + ARM:
				continue
			var met: Array = t.hull_cross(from, to)
			if not met.is_empty() and float(met[0]) < near:
				near = met[0]
				hull = t
				at = from.lerp(to, near)
	at_work = hull
	var theirs: bool = hull != null and hull.crewed() and hull.team != w.side
	var busy: bool = on and hull != null and (theirs or hull.health < hull.full_health())
	if not busy:
		return
	_gas += GAS * delta
	if _gas >= 1.0:
		_gas -= 1.0
		w.equip_n -= 1
	# (four times a second: on another machine's it is a message each time)
	_weld_t += delta
	if _weld_t < 0.25:
		return
	var world: Node = w.get_tree().current_scene
	Sfx.play_at(world, "hiss", at, -14.0, randf_range(1.7, 2.0), 45.0)
	# (a shower at a time, each of them gone by itself: he may be killed at it)
	var sparks: Puffs = Effects.ember_particles(Color(1.0, 0.86, 0.55), 0.035, 12)
	sparks.lifetime = 0.35
	sparks.speed = Vector2(0.6, 3.2)
	sparks.one_shot = true
	Effects._one_shot(world, sparks, 0.6)
	sparks.global_position = at
	sparks.emitting = true
	if theirs:
		hull.take_hit(BURN * _weld_t, w)
	else:
		hull.mend(MEND * _weld_t)
	_weld_t = 0.0

## One of his equipment, out of his hands: in front of his feet facing the
## way he looks, or thrown.
func _set_down() -> void:
	if not w.is_alive():
		return
	var world := w.get_tree().current_scene
	var look: Vector3 = -w._aim_xf.basis.z
	if w.equip == "c4":
		# a short underarm throw, lighter than a grenade's
		var hand: Vector3 = w.body.fore_l.global_transform * Vector3(0, -Pilot.ARM_2, 0)
		Charge.toss(world, w, w.side,
			hand if hand.distance_to(w.body.eye_pos()) < 1.2 else w.body.eye_pos() + look * 0.5,
			look * 11.0 + Vector3(0, 2.5, 0) + Vector3(w.vel.x, 0, w.vel.z) * 0.6)
	else:
		Charge.lay(world, w, w.side, w.equip, w.global_position, look)
	w.equip_n -= 1
	# no more than so many of his out, and one of a bag, a box or a beacon: the oldest goes (quietly)
	var out: Array = Charge.out_of(w.get_tree(), w)
	if w.equip in Charge.KITS:
		# (his by what he is, not by who: he may have been killed since)
		out = w.get_tree().get_nodes_in_group(&"charges").filter(
			func(c: Charge) -> bool: return c.mine and c.kind == w.equip and c.is_alive())
	if out.size() > (1 if w.equip in Charge.KITS else Charge.OUT_MAX):
		(out[0] as Charge).take_away()

## A round of yours landed.
func hit_confirm(head: bool, killed: bool) -> void:
	w.hit_t = 0.22
	w.hit_head = head
	var world := w.get_tree().current_scene
	if killed:
		w.kill_t = 0.6
		Sfx.play_ui(world, "killmark", -9.0)
	else:
		Sfx.play_ui(world, "hitmark", -9.0, 1.25 if head else 1.0)

## The field of view through the sights of `g`, with a variable scope's
## power worked in.
func scope_fov(g: Dictionary) -> float:
	return float(g["fov"]) / clampf(float(w.scope_mag.get(w.kit_idx, 1.0)), 1.0,
		maxf(float(g.get("zoom_max", 1.0)), 1.0))

## True while looking through glass rather than over iron.
func scoped() -> bool:
	return not w.third and w._ads > 0.9 and w.gun_spec().get("scope", false)

# ------------------------------------------------------------------ the figure
