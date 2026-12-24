class_name PoliceEscape
extends Race
## POLICE ESCAPE. The race's road out of the field, and the police on it: a
## patrol car on your tail with a man leaning out of its window shooting at
## you, more of them pulled across the road ahead with a gap to thread, and
## stingers laid across the lanes that take the tyres off whatever runs over
## them. Through every ring to the last one and you are away; stop, and they
## pull up behind, get out and drag you out of the driver's door; wrecked, and
## you are not away either.

const CHASERS := 2
## How far behind the first of them starts, and the second after it.
const CHASE_GAP := 45.0
## A chaser this far back, and out of your sight, is brought up behind you.
const CATCH_UP := 380.0
const STRIP_LEN := 4.2
const STRIP_HALF_W := 0.22

var busted := false
var escaped := false
var _bust := 0.0
var _strips: Array = []          # [a, b, node]
var _blocks := 0
## Each roadblock: [the station it is at, how far right of the line the way
## through it is].
var _gaps: Array = []
var _respawn := 0.0
var units_lost := 0
var _warned := 0
## Out of their cars on foot, for your door (`PoliceOfficer`).
var officers: Array = []
## Stopped this slow with one of them this near: they pull up and get out.
const PULL_UP_R := 28.0
const STOPPED_V := 2.5
## Of you, for the HUD and the test.
var tyres_out := 0

func begin(w: World, mine: Tank) -> void:
	world = w
	me = mine
	name = "PoliceEscape"
	# one road out of the field, not the race's run through the towns
	tour = false
	_lay_course()
	_plan_speeds()
	_build_rings()
	_build_hud()
	if is_instance_valid(me):
		racers.append({"tank": me, "cp": 0, "done": INF, "name": "you"})
	for i in CHASERS:
		_add_chaser(i)
	_grid()
	_lay_roadblocks()
	Sim.report("POLICE ESCAPE — %d checkpoints, %.1f km. Outrun them to the last ring. Roadblocks and stingers ahead; shoot out of your window with the trigger." %
		[checkpoints.size(), _course_len() / 1000.0], Sim.Ev.INFO)

func _add_chaser(i: int) -> Dictionary:
	var tk := Tank.new()
	tk.setup(1, "car_police")
	tk.name = "Police%d" % (i + 1)
	world.add_child(tk)
	tk.driven = true
	tk.passengers = 1
	if tk.car_guns != null:
		tk.car_guns.rider_kit = "pistol" if i % 2 == 0 else "smg"
		tk.car_guns.rider_skill = 1.6
		tk.car_guns.rider_dmg = 0.55
	_siren(tk)
	var r := {"tank": tk, "cp": 0, "done": INF, "name": "police", "at": 0,
		"skill": 1.0, "stuck": 0.0, "police": true}
	racers.append(r)
	return r

## Lights going round on the roof, and the wail.
func _siren(tk: Tank) -> void:
	var d: Dictionary = StreetCars.dims("saloon")
	var lt := OmniLight3D.new()
	lt.name = "Beacon"
	lt.omni_range = 14.0
	lt.light_energy = 2.5
	lt.position = Vector3(0, float(d["roof"]) + 0.3, (float(d["ws1"]) + float(d["rs1"])) * 0.5)
	tk.add_child(lt)
	if DisplayServer.get_name() != "headless":
		var snd := AudioStreamPlayer3D.new()
		snd.name = "Siren"
		snd.stream = Sfx.get_clip("siren")
		snd.bus = &"Effects"
		snd.max_distance = 400.0
		snd.unit_size = 10.0
		snd.volume_db = -4.0
		tk.add_child(snd)
		snd.play(randf() * 2.0)

## Your car for the run: whole again, and built to take a chase. A saloon's
## thirty-four went in forty seconds of a man leaning out at it, and the car
## died under you with nothing on the screen but the number in the corner.
const MY_HULL := 120.0

func _fresh_car() -> void:
	if not is_instance_valid(me) or not me.alive:
		return
	me.health = MY_HULL
	if me.damage_fx != null:
		me.damage_fx.max_hp = MY_HULL
		me.damage_fx.refresh()
	me.seat_hp = 100.0
	_warned = 0

## You at the front of the road, them behind you, waiting for the lights.
func _grid() -> void:
	_fresh_car()
	var dir: Vector3 = _dir_at(4)
	var start: Vector3 = course[mini(4, course.size() - 1)]
	var yaw: float = atan2(-dir.x, -dir.z)
	var right: Vector3 = dir.cross(Vector3.UP).normalized()
	var k := 0
	for r in racers:
		var tk: Tank = r["tank"]
		if not is_instance_valid(tk):
			continue
		var at: Vector3 = start
		if tk != me:
			at = start - dir * (CHASE_GAP + float(k) * 14.0) + right * (2.4 if k % 2 == 0 else -2.4)
			k += 1
		_put(tk, at, yaw)
		r["cp"] = 0
		r["done"] = INF
		r["at"] = 0
		r["stuck"] = 0.0
		r["lost"] = 0.0
		tk.freeze = true
	t = -COUNTDOWN
	finished = false
	busted = false
	escaped = false
	_bust = 0.0
	_paint_rings()

# ------------------------------------------------------------- roadblocks
## Ahead of every third ring, two patrol cars across the road with a gap
## between them a car wide, and a stinger in the gap; a stinger on its own
## before some of the others.
func _lay_roadblocks() -> void:
	for ci in range(1, checkpoints.size() - 1):
		var st: int = checkpoints[ci] - 6
		if st < 20:
			continue
		var p: Vector3 = course[st]
		var dir: Vector3 = _dir_at(st)
		var rt := Vector3(-dir.z, 0.0, dir.x)
		if ci % 3 == 1:
			# the gap off to one side or the other
			var gap: float = 2.8 if randf() < 0.5 else -2.8
			for s in [-1.0, 1.0]:
				var off: float = gap + s * 4.4
				var q: Vector3 = p + rt * off
				var tk := Tank.new()
				tk.setup(1, "car_police")
				tk.name = "Roadblock%d" % _blocks
				world.add_child(tk)
				var yaw: float = atan2(-rt.x, -rt.z) + randf_range(-0.25, 0.25)
				tk.global_transform = Tank.ground_pose(Vector3(q.x, _ground(q.x, q.z, p.y), q.z),
					yaw, tk.rest_height())
				tk.remove_from_group("boardable")
				var lt := OmniLight3D.new()
				lt.name = "Beacon"
				lt.omni_range = 12.0
				lt.light_energy = 2.0
				lt.position = Vector3(0, 1.8, 0)
				tk.add_child(lt)
				_props.append(tk)
			_blocks += 1
			# and the stinger across the gap, a little before it
			# over half of it: the other half is the way through, for whoever
			# sees it in time
			var ss: float = 1.0 if randf() < 0.5 else -1.0
			_lay_strip(p - dir * 12.0 + rt * (gap + ss * 1.05), rt, 2.3)
			_gaps.append([st, gap - ss * 1.05])
		elif ci % 3 == 2:
			var so: float = randf_range(-2.5, 2.5)
			_lay_strip(p + rt * so, rt)
			# round it, on whichever side has more road
			_gaps.append([st, so - 3.4 if so > 0.0 else so + 3.4])
	print("[police] %d roadblocks, %d stingers" % [_blocks, _strips.size()])

func _lay_strip(mid: Vector3, across: Vector3, length := STRIP_LEN) -> void:
	var a: Vector3 = mid - across * length * 0.5
	var b: Vector3 = mid + across * length * 0.5
	a.y = _ground(a.x, a.z, mid.y)
	b.y = _ground(b.x, b.z, mid.y)
	var node := Node3D.new()
	node.name = "Stinger"
	var st := MeshKit.begin()
	st.set_color(Color(0.12, 0.12, 0.13))
	MeshKit.box(st, Vector3(length, 0.04, STRIP_HALF_W * 2.0), Vector3(0, 0.02, 0))
	st.set_color(Color(0.75, 0.76, 0.78))
	var n: int = 16
	for k in n:
		var x: float = -length * 0.5 + (float(k) + 0.5) * length / float(n)
		for zz in [-0.1, 0.1]:
			MeshKit.box(st, Vector3(0.03, 0.09, 0.03), Vector3(x, 0.07, zz))
	# and yellow at the ends, so it can be seen in time, just
	st.set_color(Color(0.95, 0.80, 0.10))
	for e in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.16, 0.05, STRIP_HALF_W * 2.0), Vector3(e * length * 0.5, 0.025, 0))
	var m: ArrayMesh = MeshKit.finish(st, StreetCars.material())
	node.add_child(MeshKit.mi(m, "Strip"))
	world.add_child(node)
	var mid2: Vector3 = (a + b) * 0.5
	var x_ax: Vector3 = (b - a).normalized()
	node.global_transform = Transform3D(Basis(Vector3.UP, atan2(-x_ax.z, x_ax.x)), mid2)
	_props.append(node)
	_strips.append([a, b, node])

func _strips_tick() -> void:
	for v in get_tree().get_nodes_in_group("vehicles"):
		if not (v is Tank):
			continue
		var tk: Tank = v
		if not is_instance_valid(tk) or tk.tyres == null or absf(tk.speed) < 0.5:
			continue
		for s in _strips:
			var a: Vector3 = s[0]
			if Vector2(a.x - tk.global_position.x, a.z - tk.global_position.z).length() > 12.0:
				continue
			var hit: int = tk.tyres.over_strip(a, s[1], STRIP_HALF_W)
			if hit > 0 and tk == me:
				Sim.report("STINGER — %d tyre%s going" % [hit, "s" if hit > 1 else ""], Sim.Ev.BAD)

# ---------------------------------------------------------------- the chase
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if t < 0.0:
		return
	# a stinger is still a stinger once it is over
	_strips_tick()
	if finished:
		return
	_beacons()
	_check_bust(delta)
	_reinforce(delta)
	if is_instance_valid(me) and me.tyres != null:
		tyres_out = 0
		for s in me.tyres.state:
			if s != Tyres.OK:
				tyres_out += 1

func _beacons() -> void:
	var on_red: bool = int(t * 4.0) % 2 == 0
	for n in get_tree().get_nodes_in_group("vehicles"):
		var lt: OmniLight3D = (n as Node).get_node_or_null("Beacon") as OmniLight3D
		if lt != null:
			lt.light_color = Color(1.0, 0.1, 0.08) if on_red else Color(0.15, 0.3, 1.0)

## A police car at the wheel: along the road as fast as it goes, and once it is
## on you, at you -- alongside and into the back corner, to put you round.
func _drive(r: Dictionary, delta: float) -> void:
	super._drive(r, delta)
	_thread_gap(r)
	if not r.has("police") or not is_instance_valid(me):
		return
	var tk: Tank = r["tank"]
	if not tk.alive or tk.crew_dead:
		return
	# its crew out on foot: parked where it stopped, until they are back in
	if int(tk.get_meta("officers_out", 0)) > 0:
		tk.in_throttle = 0.0
		tk.in_steer = 0.0
		tk.in_brake = true
		return
	elif tk.has_meta("officers_out"):
		tk.remove_meta("officers_out")
		tk.driven = true
		tk.passengers = 1
	var pos: Vector3 = tk.global_position
	var to_me: Vector3 = me.global_position - pos
	# you have stopped: not into you, but up behind you and out, for your door
	if me.linear_velocity.length() < STOPPED_V and to_me.length() < PULL_UP_R and not busted:
		_pull_up(r, tk, to_me)
		return
	to_me.y = 0.0
	var dist: float = to_me.length()
	var fwd: Vector3 = -tk.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = tk.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var top: float = float(VehicleSpec.KINDS[tk.kind].get("top", 50.0))
	var my_v: Vector3 = me.linear_velocity
	if dist < 55.0 and to_me.dot(fwd) > 0.0:
		# for your rear quarter, where you will be
		var lead: Vector3 = me.global_position + my_v * clampf(dist / 30.0, 0.2, 1.0)
		var side: Vector3 = me.global_transform.basis.x
		side.y = 0.0
		lead += side.normalized() * (1.2 if (pos - me.global_position).dot(side) > 0.0 else -1.2)
		var to := Vector3(lead.x - pos.x, 0.0, lead.z - pos.z)
		var err: float = atan2(to.dot(right), to.dot(fwd))
		tk.in_steer = clampf(err * 2.6, -1.0, 1.0)
		# up to you fast, then no faster than a nudge: a shove into the back
		# corner to turn you, not a ram that wrecks both cars
		var mine_v: float = my_v.length()
		var want: float = mine_v + (14.0 if dist > 20.0 else 3.5)
		var v: float = tk.linear_velocity.length()
		tk.in_throttle = clampf((want - v) / 6.0 + mine_v / top, 0.0, 1.0)
		tk.in_brake = v > want + 3.0
	elif to_me.dot(fwd) < -6.0 and dist < 80.0:
		# gone past you: ease off and let you come up to it
		tk.in_throttle = clampf(my_v.length() / top * 0.8, 0.1, 0.8)
	elif dist > 80.0:
		# a long way behind: everything it has, whatever the bend says
		tk.in_throttle = maxf(tk.in_throttle, 0.95)
		tk.in_brake = tk.in_brake and absf(tk.in_steer) > 0.7

## Up behind you and stop; stopped, out of it on foot.
func _pull_up(r: Dictionary, tk: Tank, to_me: Vector3) -> void:
	var dist: float = to_me.length()
	var fwd: Vector3 = -tk.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = tk.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var v: float = tk.linear_velocity.length()
	if dist > 9.0:
		var err: float = atan2(to_me.dot(right), to_me.dot(fwd))
		tk.in_steer = clampf(err * 2.0, -1.0, 1.0)
		var want: float = clampf((dist - 8.0) * 0.8, 0.0, 10.0)
		tk.in_throttle = clampf((want - v) / 4.0, 0.0, 0.6)
		tk.in_brake = v > want + 1.0
	else:
		tk.in_throttle = 0.0
		tk.in_steer = 0.0
		tk.in_brake = true
	if dist < 14.0 and v < 1.2 and not tk.has_meta("officers_out"):
		_get_out(r, tk)

func _get_out(_r: Dictionary, tk: Tank) -> void:
	var n := 0
	for seat in [0, 1]:
		if seat == 1 and tk.passengers < 1:
			continue
		var o := PoliceOfficer.new()
		o.car = tk
		o.target = me
		o.seat = seat
		o.name = "%s officer %d" % [tk.name, seat]
		var b: AABB = tk.bounds
		var x: float = b.position.x - 0.6 if seat == 0 else b.end.x + 0.6
		# (on the deck of a bridge he is on it, and not over its side)
		var at: Vector3 = Crew.room_beside(tk, Vector3(x, 0.3, b.get_center().z))
		if at == Vector3.INF:
			at = Crew.room_beside(tk, Vector3(-x, 0.3, b.get_center().z + 0.8))
		if at == Vector3.INF:
			at = tk.global_transform * Vector3(x, 0.0, b.get_center().z)
			at.y = Sim.height_at(at.x, at.z)
		var face: Vector3 = me.global_position - at
		o.yaw = atan2(-face.x, -face.z)
		world.add_child(o)
		o.global_position = at
		o.died.connect(_officer_down.bind(tk))
		officers.append(o)
		_props.append(o)
		n += 1
	tk.set_meta("officers_out", n)
	tk.set_meta("officers_lost", 0)
	tk.set_meta("officers_n", n)
	tk.driven = false
	tk.passengers = 0
	Sim.report("They're out of the car and coming for your door", Sim.Ev.BAD)

func _officer_down(o: PoliceOfficer, tk: Tank) -> void:
	officers.erase(o)
	if not is_instance_valid(tk):
		return
	tk.set_meta("officers_out", int(tk.get_meta("officers_out", 1)) - 1)
	tk.set_meta("officers_lost", int(tk.get_meta("officers_lost", 0)) + 1)
	# all of its crew down: it is out of it, and another is sent
	if int(tk.get_meta("officers_lost", 0)) >= int(tk.get_meta("officers_n", 1)):
		tk.crew_dead = true

## A roadblock coming up: through the open half of the gap in it, and slow
## enough to make it.
func _thread_gap(r: Dictionary) -> void:
	var tk: Tank = r["tank"]
	var at: int = int(r.get("at", 0))
	for g in _gaps:
		var st: int = g[0]
		if st - at < -1 or st - at > 9:
			continue
		var dir: Vector3 = _dir_at(st)
		var rt := Vector3(-dir.z, 0.0, dir.x)
		var aim: Vector3 = course[st] + rt * float(g[1]) + dir * 4.0
		var pos: Vector3 = tk.global_position
		var fwd: Vector3 = -tk.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right: Vector3 = tk.global_transform.basis.x
		right.y = 0.0
		right = right.normalized()
		var to := Vector3(aim.x - pos.x, 0.0, aim.z - pos.z)
		var err: float = atan2(to.dot(right), to.dot(fwd))
		tk.in_steer = clampf(err * 2.6, -1.0, 1.0)
		var v: float = tk.linear_velocity.length()
		var top: float = float(VehicleSpec.KINDS[tk.kind].get("top", 50.0))
		if v > 20.0:
			tk.in_throttle = 0.0
			tk.in_brake = true
		else:
			tk.in_throttle = clampf(18.0 / top, 0.2, 1.0)
			tk.in_brake = false
		return

## Stopped, with them on you.
func _check_bust(_delta: float) -> void:
	if not is_instance_valid(me) or busted:
		return
	if not me.alive:
		busted = true
		finished = true
		_shout("WRECKED")
		_big_t = 4.0
		Sim.report("Your car was shot to pieces. BACKSPACE to run again.", Sim.Ev.BAD)
		return
	if me.crew_dead:
		busted = true
		finished = true
		_shout("SHOT")
		_big_t = 4.0
		Sim.report("Shot dead at the wheel. BACKSPACE to run again.", Sim.Ev.BAD)
		return
	# and before it comes to that: the car going, and you hit
	var hull_k: float = me.health / MY_HULL
	if _warned < 1 and hull_k < 0.5:
		_warned = 1
		Sim.report("CAR BADLY DAMAGED -- half gone", Sim.Ev.BAD)
	elif _warned < 2 and hull_k < 0.25:
		_warned = 2
		Sim.report("CAR ABOUT TO GO -- a few more hits and it's finished", Sim.Ev.BAD)
	# a hand on your door handle and you not moving: out you come
	var reach := 0.0
	for o in officers:
		if is_instance_valid(o) and (o as PoliceOfficer).state == PoliceOfficer.AT_DOOR:
			reach = maxf(reach, (o as PoliceOfficer).at_door_t)
			if (o as PoliceOfficer).dragged:
				busted = true
				finished = true
				me.in_throttle = 0.0
				me.in_brake = true
				_shout("BUSTED")
				Sim.report("Dragged out of the car: BUSTED in %s. BACKSPACE to run again." % _clock(t), Sim.Ev.BAD)
				return
	_bust = reach

## A chaser lost far behind, or knocked out: another one brought up on the
## road behind you, out of sight.
func _reinforce(delta: float) -> void:
	if not is_instance_valid(me):
		return
	var my_r: Dictionary = {}
	for r in racers:
		if r["tank"] == me:
			my_r = r
	var at_me: int = int(my_r.get("at", 0))
	_respawn = maxf(_respawn - delta, 0.0)
	var active := 0
	for r in racers.duplicate():
		if not r.has("police"):
			continue
		var tk: Tank = r["tank"]
		if not is_instance_valid(tk) or not tk.alive or tk.crew_dead:
			racers.erase(r)
			units_lost += 1
			if is_instance_valid(tk):
				_props.append(tk)
			continue
		active += 1
		if tk.global_position.distance_to(me.global_position) > CATCH_UP \
				and not _seen(tk.global_position):
			_up_behind(r, at_me)
	if active < CHASERS and _respawn <= 0.0:
		_respawn = 12.0
		var r: Dictionary = _add_chaser(units_lost + CHASERS)
		_up_behind(r, at_me)

func _seen(p: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return false
	return not cam.is_position_behind(p) and cam.global_position.distance_to(p) < 300.0

func _up_behind(r: Dictionary, at_me: int) -> void:
	var st: int = clampi(at_me - int(160.0 / STATION), 0, course.size() - 1)
	var dir: Vector3 = _dir_at(st)
	var tk: Tank = r["tank"]
	_put(tk, course[st], atan2(-dir.x, -dir.z))
	tk.freeze = false
	tk.linear_velocity = dir * minf(me.linear_velocity.length(), 30.0)
	r["at"] = st
	r["lost"] = 0.0
	r["stuck"] = 0.0

func _finish(_r: Dictionary) -> void:
	if busted:
		return
	finished = true
	escaped = true
	var rec := ""
	if t < best:
		best = t
		rec = "  — best time"
	_shout("ESCAPED")
	Sim.report("ESCAPED in %s%s, %d police cars put out of it. BACKSPACE to run again." %
		[_clock(t), rec, units_lost], Sim.Ev.GOOD)
	_paint_rings()

func _update_hud() -> void:
	if _line == null or not is_instance_valid(me):
		return
	var mine: Dictionary = {}
	for r in racers:
		if r["tank"] == me:
			mine = r
	var near := INF
	for r in racers:
		if r.has("police") and is_instance_valid(r["tank"]):
			near = minf(near, (r["tank"] as Tank).global_position.distance_to(me.global_position))
	var txt := "POLICE ESCAPE   %d/%d   %s" % [int(mine.get("cp", 0)), checkpoints.size(), _clock(t)]
	if near < INF:
		txt += "   police %d m" % int(near)
	# how much of you and of the car is left: either at nothing ends the run
	txt += "   YOU %d%%  CAR %d%%" % [int(ceilf(maxf(me.seat_hp, 0.0))),
		int(ceilf(maxf(me.health, 0.0) / MY_HULL * 100.0))]
	if tyres_out > 0:
		txt += "   TYRES %d DOWN" % tyres_out
	if _bust > 0.0 and not busted:
		txt += "   AT YOUR DOOR — GO!"
	if is_instance_valid(me.car_guns):
		txt += "   pistol %d/%d" % [me.car_guns.ammo, me.car_guns.mags]
	_line.text = txt
