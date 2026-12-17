class_name CarParts
extends Node3D
## The parts of a driven car that hang on clips and bolts and can be knocked
## loose, then off: its bumpers, its mirrors, its exhaust.
##
## Each is held at one or two points (`StreetCars.loose_parts`), every one of
## them with so much it can take. A knock near a point (`knock`, from
## `CarDamage.dent`) uses some of that up and pushes the part in with the
## body. One point of two gone and it hangs off the other, swinging with the
## car's every bump and turn, and once the loose end reaches the road it
## drags along it in sparks -- which wears through what still holds it, and
## it tears off and is left lying in the road. A mirror folds back on a light
## knock and snaps off on a hard one.
##
## The exhaust smokes out of its tailpipe while the engine runs, harder with
## the throttle and darker as the car is knocked about; and the hard knocks
## bend the wheels they land by, which then lean and pull the steering.
##
## It sits under the car's body mesh beside its `CarPanels`, in the body's
## frame: noses down -z.

var tank: Tank
var style := "saloon"
## [{kind, side, at, ends, hp (an entry an end), node, mesh, state, a, av,
## crush, hold, lim, mouth}] each; `state` is 0 on, 1 hanging, 2 gone or
## (a mirror) 1 folded.
var parts: Array = []
var _v_prev := Vector3.ZERO
var _think := 0.0
var _fumes: GPUParticles3D = null
var _fume_on := false
var _sparks: GPUParticles3D = null
var _scrape_t := 0.0

const CLIP_HP := 70.0
const MIRROR_HP := 26.0
const EXHAUST_HP := 55.0
## How far a bumper is pushed in with the body, at most.
const CRUSH_MAX := 0.12
## Exhausts smoking anywhere at once, and how far off one is still worth it.
const FUMES_MAX := 10
const FUMES_RANGE := 70.0
static var fumes_live := 0
static var all: Array = []

static func of(t: Node) -> CarParts:
	if t == null or not is_instance_valid(t):
		return null
	return t.get_node_or_null("Chassis/Parts") as CarParts

static func attach(body: MeshInstance3D, t: Tank, car_style: String, paint: Color, faction := "") -> CarParts:
	var cp := CarParts.new()
	cp.name = "Parts"
	cp.tank = t
	cp.style = car_style
	body.add_child(cp)
	cp._build(paint, faction)
	return cp

func _enter_tree() -> void:
	all.append(self)

func _exit_tree() -> void:
	all.erase(self)
	_set_fumes(false)

func _build(paint: Color, faction: String) -> void:
	var d: Dictionary = StreetCars.dims("saloon" if style == "police" else style)
	var back: float = float(d["len"]) * 0.5
	for pd in StreetCars.loose_parts(style, faction):
		var part: Dictionary = (pd as Dictionary).duplicate()
		var piv := Node3D.new()
		piv.name = String(part["kind"]).capitalize()
		piv.position = part["at"]
		add_child(piv)
		var mi := MeshInstance3D.new()
		mi.mesh = StreetCars.part_mesh(style, pd, paint, faction)
		piv.add_child(mi)
		var hp := PackedFloat32Array()
		var each: float = CLIP_HP
		match String(part["kind"]):
			"mirror":
				each = MIRROR_HP
			"exhaust":
				each = EXHAUST_HP
		for e in (part["ends"] as Array):
			hp.append(each)
		part.merge({"hp": hp, "node": piv, "mesh": mi, "state": 0, "a": 0.0, "av": 0.0,
			"crush": Vector3.ZERO, "hold": -1, "lim": 0.0})
		if String(part["kind"]) == "exhaust":
			# the tailpipe's mouth, in the part's own frame
			part["mouth"] = Vector3(0, 0, back + 0.07 - (part["at"] as Vector3).z)
		parts.append(part)

func find(kind: String, side := 0.0) -> Dictionary:
	for p in parts:
		if String(p["kind"]) == kind and (side == 0.0 or float(p["side"]) == side):
			return p
	return {}

# ------------------------------------------------------------------ knocks
## A knock at `at` (world), along `dir` (into the car), closing at `speed`:
## the clips near it, the parts pushed in, a wheel near it bent.
func knock(at: Vector3, dir: Vector3, speed: float) -> void:
	knock_local(to_local(at), global_basis.inverse() * dir, speed, tank.to_local(at))

## The same, `lp` and `ld` in this (the body's) frame and `tp` in the car's.
func knock_local(lp: Vector3, ld: Vector3, speed: float, tp: Vector3) -> void:
	if ld.length_squared() > 1e-6:
		ld = ld.normalized()
	var reach: float = 0.6 + speed * 0.03
	for p in parts:
		if int(p["state"]) == 2:
			continue
		var kind := String(p["kind"])
		var hp: PackedFloat32Array = p["hp"]
		var ends: Array = p["ends"]
		var hurt := false
		for i in ends.size():
			if hp[i] <= 0.0:
				continue
			var dist: float = lp.distance_to(ends[i])
			var share := 1.0
			# a bumper's whole face takes it, the clip nearer where it landed
			# the more of it
			if kind == "bumper":
				dist = minf(dist, _to_bar(lp, p))
				var span: float = absf((ends[1] as Vector3).x - (ends[0] as Vector3).x)
				share = clampf(1.0 - absf(lp.x - (ends[i] as Vector3).x) / maxf(span, 0.1), 0.12, 1.0)
			if dist >= reach:
				continue
			var f: float = 1.0 - dist / reach
			hp[i] -= speed * speed * 0.9 * f * share
			hurt = true
		p["hp"] = hp
		if not hurt:
			continue
		if kind == "bumper" and int(p["state"]) == 0:
			var c: Vector3 = (p["crush"] as Vector3) + ld * clampf(speed * 0.008, 0.0, 0.06)
			if c.length() > CRUSH_MAX:
				c = c.normalized() * CRUSH_MAX
			p["crush"] = c
			(p["node"] as Node3D).position = (p["at"] as Vector3) + c
		p["av"] = float(p["av"]) + speed * 0.25
		_settle(p, -ld)
	_bend_wheels(tp, speed)
	if not is_physics_processing():
		_v_prev = tank.linear_velocity
	set_physics_process(true)

## Told from elsewhere (`CarSync`): part `i` hanging off end `hold`.
func net_hang(i: int, hold: int) -> void:
	if i < 0 or i >= parts.size():
		return
	var p: Dictionary = parts[i]
	if int(p["state"]) != 0 or String(p["kind"]) == "mirror":
		return
	var hp: PackedFloat32Array = p["hp"]
	for k in hp.size():
		if k != hold:
			hp[k] = 0.0
	p["hp"] = hp
	_hang(p, hold)
	set_physics_process(true)

## Told from elsewhere: part `i` off.
func net_off(i: int) -> void:
	if i >= 0 and i < parts.size():
		_off(parts[i], Vector3(0, 0.3, 1))

## The body under them bent (`CarDamage._bend_frame`): where each is fixed
## moved with it.
func carry(warp: Callable) -> void:
	for p in parts:
		if int(p["state"]) == 2:
			continue
		p["at"] = warp.call(p["at"])
		var ends: Array = p["ends"]
		for i in ends.size():
			ends[i] = warp.call(ends[i])
		var piv: Node3D = p["node"]
		var c: Vector3 = p["crush"]
		if int(p["state"]) == 1 and String(p["kind"]) != "mirror":
			var h: Vector3 = (ends[int(p["hold"])] as Vector3) + c
			piv.position = h
			(p["mesh"] as Node3D).position = (p["at"] as Vector3) + c - h
		else:
			piv.position = (p["at"] as Vector3) + c

## How far `lp` is from the face of bumper `p`.
func _to_bar(lp: Vector3, p: Dictionary) -> float:
	var e0: Vector3 = p["ends"][0]
	var e1: Vector3 = p["ends"][1]
	var at: Vector3 = p["at"]
	var q := Vector3(clampf(lp.x, minf(e0.x, e1.x), maxf(e0.x, e1.x)), at.y, at.z)
	return lp.distance_to(q)

## What part `p` does now its clips are as they are.
func _settle(p: Dictionary, push: Vector3) -> void:
	var hp: PackedFloat32Array = p["hp"]
	var kind := String(p["kind"])
	if kind == "mirror":
		if hp[0] <= 0.0:
			_off(p, push)
		elif hp[0] < MIRROR_HP * 0.6 and int(p["state"]) == 0:
			# folded back on its hinge
			p["state"] = 1
			(p["node"] as Node3D).basis = Basis(Vector3.UP, -float(p["side"]) * 1.15)
			Sfx.play_at(get_tree().current_scene, "snap", global_position, -14.0, 1.6, 30.0)
		return
	var alive: Array = []
	for i in hp.size():
		if hp[i] > 0.0:
			alive.append(i)
	if alive.is_empty():
		_off(p, push)
	elif alive.size() < hp.size() and int(p["state"]) == 0:
		_hang(p, int(alive[0]))

## Hung off end `hold`, the other loose.
func _hang(p: Dictionary, hold: int) -> void:
	var piv: Node3D = p["node"]
	var mi: MeshInstance3D = p["mesh"]
	var h: Vector3 = (p["ends"][hold] as Vector3) + (p["crush"] as Vector3)
	var at: Vector3 = (p["at"] as Vector3) + (p["crush"] as Vector3)
	piv.position = h
	mi.position = at - h
	p["state"] = 1
	p["hold"] = hold
	CarSync.part_hung(tank, parts.find(p), hold)
	# as far as it can drop before its loose end is on the road
	var loose: Vector3 = p["ends"][1 - hold]
	var r: Vector3 = loose - (p["ends"][hold] as Vector3)
	var low: float = 0.10 if String(p["kind"]) == "bumper" else 0.03
	p["lim"] = asin(clampf((loose.y - low) / maxf(r.length(), 0.05), 0.03, 1.0))
	Sfx.play_at(get_tree().current_scene, "snap", to_global(loose), -6.0, randf_range(0.8, 1.0), 60.0)

## Off altogether: a piece of the road, thrown along `push`.
func _off(p: Dictionary, push: Vector3) -> void:
	if int(p["state"]) == 2 or not is_inside_tree():
		return
	p["state"] = 2
	CarSync.part_off(tank, parts.find(p))
	var piv: Node3D = p["node"]
	var mi: MeshInstance3D = p["mesh"]
	if String(p["kind"]) == "exhaust":
		_set_fumes(false)
		if is_instance_valid(_fumes):
			_fumes.queue_free()
		_fumes = null
	var world := get_tree().current_scene
	var xf: Transform3D = mi.global_transform
	var deb := Effects.Debris.new()
	mi.reparent(deb, false)
	mi.transform = Transform3D.IDENTITY
	var ab: AABB = mi.mesh.get_aabb()
	deb.lie = ab.size
	deb.vel = tank.linear_velocity * 0.85 + global_basis * push.normalized() * randf_range(1.0, 2.5) \
		+ Vector3(0, randf_range(0.5, 2.0), 0)
	deb.spin = Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3))
	deb.rest_offset = minf(ab.size.y, ab.size.z) * 0.5
	deb.life = 90.0
	world.add_child(deb)
	deb.global_transform = xf.translated_local(ab.get_center())
	mi.position = -ab.get_center()
	piv.queue_free()
	Sfx.play_at(world, "impact_hard", xf.origin, -4.0, randf_range(0.8, 1.1), 70.0)

## A round into the car at `at` (world), `dmg` of it.
func round_at(at: Vector3, dmg: float) -> void:
	var lp: Vector3 = to_local(at)
	for p in parts:
		if int(p["state"]) == 2:
			continue
		var hp: PackedFloat32Array = p["hp"]
		var ends: Array = p["ends"]
		var near := false
		for i in ends.size():
			var dist: float = lp.distance_to(ends[i])
			if String(p["kind"]) == "bumper":
				dist = minf(dist, _to_bar(lp, p))
			if dist < 0.25 and hp[i] > 0.0:
				hp[i] -= dmg * 0.6
				near = true
		p["hp"] = hp
		if near:
			_settle(p, lp - (p["at"] as Vector3))
			set_physics_process(true)

## A blast at `at`, `r` across: the parts of every car near it.
static func blast(at: Vector3, r: float) -> void:
	var reach: float = r * 2.0 + 2.0
	for c in all:
		if not is_instance_valid(c):
			continue
		var cp: CarParts = c
		var d: float = cp.global_position.distance_to(at)
		if d > reach:
			continue
		cp.knock(at, (cp.global_position - at).normalized(), 30.0 * (1.0 - d / reach) * randf_range(0.7, 1.2))

## The car blown up: most of what can come off, does.
func wreck(push: Vector3) -> void:
	_set_fumes(false)
	for p in parts:
		if int(p["state"]) == 2:
			continue
		if randf() < 0.6:
			_off(p, global_basis.inverse() * (push + Vector3(0, 4.0, 0)))
		elif String(p["kind"]) != "mirror" and int(p["state"]) == 0:
			_hang(p, randi() % 2)
	set_physics_process(true)

# ------------------------------------------------------------------ wheels
## A hard knock by a wheel bends it: it leans and toes out, and if it is one
## that steers, the car pulls to that side.
func _bend_wheels(tp: Vector3, speed: float) -> void:
	if speed < 8.0:
		return
	# laid out on the first physics step: a copy hit before it has had one
	if tank._w_node.size() != tank._road_wheels.size():
		tank._plan_wheels()
	for i in tank._w_node.size():
		var wl: Vector3 = tank._w_lp[i]
		# by it, or on the corner ahead of or behind it
		if absf(tp.x - wl.x) > 0.75 or absf(tp.z - wl.z) > 1.4:
			continue
		var k: float = clampf((speed - 8.0) * 0.010, 0.0, 0.12)
		# the same on every machine from the same knock (`CarSync`)
		var h: float = absf(sin(tp.x * 12.9898 + tp.z * 78.233 + speed * 3.1))
		tank.bend_wheel(i, k * (0.6 + 0.4 * h), k * (0.4 + 0.4 * (1.0 - h)))

# --------------------------------------------------------------- each tick
func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(tank):
		return
	var v: Vector3 = tank.linear_velocity
	var acc: Vector3 = global_basis.inverse() * ((v - _v_prev) / delta)
	_v_prev = v
	# what a part hanging in the car feels: gravity, less the car's own
	# shove (a bump flings it down, a dip floats it)
	var g: Vector3 = global_basis.inverse() * Vector3(0, -9.8, 0) - acc.limit_length(60.0)
	var speed: float = v.length()
	var scraping := Vector3.INF
	var hanging := false
	for p in parts:
		if int(p["state"]) != 1 or String(p["kind"]) == "mirror":
			continue
		hanging = true
		var hold: int = p["hold"]
		var r: Vector3 = (p["ends"][1 - hold] as Vector3) - (p["ends"][hold] as Vector3)
		var axis: Vector3 = r.cross(Vector3.DOWN)
		if axis.length_squared() < 1e-6:
			axis = Vector3.RIGHT
		axis = axis.normalized()
		var a: float = p["a"]
		var av: float = p["av"]
		var lim: float = p["lim"]
		# a pendulum on its one clip: the pull down its swing, the bend in
		# what is left of the clip, and the air
		var pull: float = -g.y / 9.8 * cos(a) * 14.0 + (g - Vector3(0, g.y, 0)).dot(r.normalized()) * 0.4
		av += (pull - a * 3.0 - av * 2.2) * delta
		a += av * delta
		if a > lim:
			a = lim
			av = -absf(av) * 0.3
			if speed > 2.0:
				# on the road and dragged: sparks, and the clip wearing through
				scraping = (p["node"] as Node3D).global_transform * (r.rotated(axis, a))
				var hp: PackedFloat32Array = p["hp"]
				# (a copy of somebody else's car waits to be told it is off:
				# it is dragged where he is, not where the copy is eased to)
				if not CarSync.ghost(tank):
					hp[hold] -= speed * delta * 1.6
				p["hp"] = hp
				if hp[hold] <= 0.0:
					_off(p, Vector3(0, 0, 1))
					continue
		elif a < 0.0:
			a = 0.0
			av = absf(av) * 0.3
		p["a"] = a
		p["av"] = av
		var yaw := 0.0
		if String(p["kind"]) == "bumper":
			yaw = -float(p["side"]) * signf(r.x) * 0.14 * clampf(a / maxf(lim, 0.01), 0.0, 1.0)
		(p["node"] as Node3D).basis = Basis(Vector3.UP, yaw) * Basis(axis, a)
	_drag(scraping, speed, delta)
	if not hanging and _sparks == null:
		set_physics_process(false)

## Sparks off whatever is dragging on the road at `at` (INF: nothing is).
func _drag(at: Vector3, speed: float, delta: float) -> void:
	var on: bool = at != Vector3.INF
	if on and _sparks == null and Effects.seen(at, 1.0):
		_sparks = Effects.ember_particles(Color(1.0, 0.62, 0.22), 0.10, 28)
		_sparks.lifetime = 0.5
		get_tree().current_scene.add_child(_sparks)
	if _sparks != null:
		_sparks.emitting = on
		if on:
			_sparks.global_position = at + Vector3(0, 0.02, 0)
	if on:
		_scrape_t -= delta
		if _scrape_t <= 0.0:
			_scrape_t = 0.22
			Sfx.play_at(get_tree().current_scene, "impact_hard", at, -16.0 + minf(speed, 20.0) * 0.3,
				randf_range(1.6, 2.1), 50.0)

func _process(delta: float) -> void:
	_think -= delta
	if _think > 0.0:
		return
	_think = 0.3
	# the exhaust: while the engine runs, and someone is near enough to see
	var ex: Dictionary = find("exhaust")
	var running: bool = tank.alive and (tank.occupied or tank.ai or tank.driven or CarSync.ghost(tank)) \
		and not ex.is_empty() and int(ex["state"]) != 2
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if running and cam != null and cam.global_position.distance_to(global_position) > FUMES_RANGE:
		running = false
	_set_fumes(running)
	if _fumes != null and _fume_on:
		var thr: float = clampf(absf(tank.in_throttle), 0.0, 1.0)
		_fumes.amount_ratio = 0.3 + 0.7 * thr
		# a knocked-about engine burns oil
		var full: float = tank.damage_fx.max_hp if tank.damage_fx != null else tank.health
		var hurt: float = 1.0 - clampf(tank.health / maxf(full, 0.01), 0.0, 1.0)
		var pm := _fumes.process_material as ParticleProcessMaterial
		pm.color = Color(0.78, 0.79, 0.80, 0.30).lerp(Color(0.16, 0.16, 0.18, 0.7), hurt)
		pm.initial_velocity_max = 1.2 + thr * 2.0
	if _sparks != null and not _sparks.emitting and not is_physics_processing():
		_sparks.queue_free()
		_sparks = null

func _set_fumes(on: bool) -> void:
	if on == _fume_on:
		return
	if on:
		if fumes_live >= FUMES_MAX:
			return
		var ex: Dictionary = find("exhaust")
		if _fumes == null:
			_fumes = Effects.trail_particles(Color(0.78, 0.79, 0.80, 0.30), 0.30, 16)
			_fumes.name = "Fumes"
			_fumes.lifetime = 1.6
			var pm := _fumes.process_material as ParticleProcessMaterial
			pm.initial_velocity_min = 0.4
			pm.initial_velocity_max = 1.4
			pm.spread = 18.0
			(ex["mesh"] as Node3D).add_child(_fumes)
			_fumes.position = ex["mouth"]
		_fumes.emitting = true
		fumes_live += 1
		_fume_on = true
	else:
		if is_instance_valid(_fumes):
			_fumes.emitting = false
		fumes_live -= 1
		_fume_on = false
