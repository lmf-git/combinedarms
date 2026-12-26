class_name TankerLoad
extends Node3D
## The petrol in a fuel tanker, and what becomes of it.
##
## A round through the tank, or a hard enough knock, holes it. It runs out of
## every hole that is under the level of what is left, in a stream, onto the
## road: a pool where it stands, a trail where it is driven. Any of it can be
## lit -- by a flame, a blast, now and then by the round or the crash itself --
## and fire runs along it from pool to pool, and back to the tanker. With fire
## under it or on it the tanker goes up some seconds later, and how big that is
## goes by how much was left in it.
##
## A driven one is the same on every machine: the hole and the lighting are
## sent (`CarSync`), and each machine runs its own streams and pools from
## them. Only the machine that did it hurts anybody with the fire. One nobody is
## driving is the same too (`CarSync.LOOSE`): it goes up when it does there.

## Litres a second out of a bullet's hole, and out of a split seam.
const LEAK_SHOT := 6.0
const LEAK_SPLIT := 110.0
const HOLES_MAX := 10
## Kilograms a litre.
const DENSITY := 0.75
## A round into a tank already leaking lights it this often; a knock that
## splits it, by how hard (at `SPARK_V` m/s and over, `SPARK_MOST`).
const SPARK_SHOT := 0.10
const SPARK_MOST := 0.45
const SPARK_V := 22.0
const SPLIT_V := 9.0
## From catching fire to going up, seconds.
const COOK := Vector2(7.0, 12.0)

## Parked ones by the boxes they stand in the street as: box id -> its mesh.
static var parked := {}
## Every one with a hole in it.
static var leaking: Array = []
## How fast it comes out, m/s, and how near a round has to pass to light it.
const JET := 2.6
const JET_R := 0.22

var tank: Tank
var litres := 0.0
var full := 1.0
var holes: Array = []          # [place in the tank's frame, litres a second, its stream]
var burning := false
var hurts := true              # the fire harms people on this machine
var copy := false              # lit on another machine, which says when it goes
## Whoever lit it, and nobody once he has gone: it cooks for seven seconds and
## more, by which time he can have been shot and cleared away himself. Handed
## on as he was, he stopped the explosion half way through.
var by: Node = null:
	get:
		return by if is_instance_valid(by) else null
var _cook := 0.0
var _hot := 0.0                # how long it has stood in fire that is not its own
var _dry := 0.0                # its weight empty
var _fire: Puffs = null
var _pool: Spill = null
var _look := 0.0

func _init(t: Tank, carries: float) -> void:
	tank = t
	full = carries
	litres = carries
	name = "TankerLoad"

func _ready() -> void:
	_dry = tank.mass - full * DENSITY

static func of(n: Object) -> TankerLoad:
	return (n as Tank).cargo as TankerLoad if n is Tank and is_instance_valid(n) else null

func share() -> float:
	return clampf(litres / maxf(full, 1.0), 0.0, 1.0)

## How high what is left stands in the tank, in the tanker's frame.
func level() -> float:
	return StreetCars.TANK_AT.y - StreetCars.TANK_R.y + 2.0 * StreetCars.TANK_R.y * share()

# ------------------------------------------------------------------- holes
## A round at `at` (world): into the tank, if that is where it went.
func round_at(at: Vector3, who: Node = null) -> void:
	var lp: Vector3 = tank.to_local(at)
	if not _in_tank(lp):
		return
	if who != null and is_instance_valid(who):
		by = who
	var was_wet: bool = not holes.is_empty()
	hole(lp if absf(lp.z - StreetCars.TANK_AT.z) > (StreetCars.TANK_Z.y - StreetCars.TANK_Z.x) * 0.5 - 0.03 else _on_skin(lp), LEAK_SHOT)
	if was_wet and randf() < SPARK_SHOT:
		light(by)

## A knock at `hit` m/s, at `at` (world).
func knocked(at: Vector3, hit: float) -> void:
	if hit < SPLIT_V or litres <= 0.0:
		return
	# split low down along the side it took it on
	var lp: Vector3 = tank.to_local(at)
	var sx: float = signf(lp.x) if absf(lp.x) > 0.6 else (1.0 if randf() < 0.5 else -1.0)
	var z: float = clampf(lp.z, StreetCars.TANK_Z.x + 0.4, StreetCars.TANK_Z.y - 0.4)
	hole(_on_skin(Vector3(sx * 0.9, StreetCars.TANK_AT.y - 0.7, z)), LEAK_SPLIT * clampf(hit / 20.0, 0.5, 1.5))
	if randf() < SPARK_MOST * clampf(hit / SPARK_V, 0.0, 1.0):
		light(tank.last_by)

func _in_tank(lp: Vector3) -> bool:
	return lp.z > StreetCars.TANK_Z.x - 0.35 and lp.z < StreetCars.TANK_Z.y + 0.35 \
		and lp.y > StreetCars.TANK_AT.y - StreetCars.TANK_R.y - 0.15

## The nearest place to `lp` on the outside of the tank.
func _on_skin(lp: Vector3) -> Vector3:
	var u := Vector2(lp.x / StreetCars.TANK_R.x, (lp.y - StreetCars.TANK_AT.y) / StreetCars.TANK_R.y)
	u = u.normalized() if u.length() > 0.05 else Vector2.RIGHT
	return Vector3(u.x * StreetCars.TANK_R.x, StreetCars.TANK_AT.y + u.y * StreetCars.TANK_R.y,
		clampf(lp.z, StreetCars.TANK_Z.x, StreetCars.TANK_Z.y))

## Holed at `lp` (on its skin, its own frame), letting out `rate` litres a
## second while the petrol stands over it.
func hole(lp: Vector3, rate: float) -> void:
	if holes.size() >= HOLES_MAX:
		# no more streams: the last one runs harder
		holes[HOLES_MAX - 1][1] = float(holes[HOLES_MAX - 1][1]) + rate
	else:
		var p := _stream(rate)
		add_child(p)
		p.position = lp
		var out: Vector3 = _way_out(lp)
		# the stream's place is in the tanker's frame; its particles are not
		(p.process_material as ParticleProcessMaterial).direction = out
		holes.append([lp, rate, p])
		if not leaking.has(self):
			leaking.append(self)
	CarSync.tank_holed(tank, lp, rate)

## Which way a hole at `lp` faces, in the tanker's frame.
static func _way_out(lp: Vector3) -> Vector3:
	if lp.z < StreetCars.TANK_Z.x + 0.03:
		return Vector3.FORWARD
	if lp.z > StreetCars.TANK_Z.y - 0.03:
		return Vector3.BACK
	return Vector3(lp.x / StreetCars.TANK_R.x, (lp.y - StreetCars.TANK_AT.y) / StreetCars.TANK_R.y, 0.0).normalized()

static func _stream(rate: float) -> GPUParticles3D:
	var big: float = clampf(sqrt(rate / LEAK_SHOT), 1.0, 4.5)
	var pm := ParticleProcessMaterial.new()
	pm.spread = 4.0 + big * 2.0
	pm.initial_velocity_min = 2.2
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0.0, -9.8, 0.0)
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.14) * big
	q.material = MeshKit.once(&"petrol", func() -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.62, 0.50, 0.22, 0.6)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
		m.metallic_specular = 0.8
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		m.render_priority = Puffs.OVER
		return m)
	var p := GPUParticles3D.new()
	p.process_material = pm
	p.draw_pass_1 = q
	p.amount = int(28.0 * minf(big, 2.5))
	p.lifetime = 0.62
	p.local_coords = false
	p.emitting = false
	return p

# -------------------------------------------------------------------- fire
## Alight. It goes up when it has cooked.
func light(who: Node = null, cook := COOK) -> void:
	if burning or not tank.alive or litres <= 0.0:
		return
	burning = true
	if who != null:
		by = who
	_cook = randf_range(cook.x, cook.y)
	_fire = Spill.flames(3.6)
	add_child(_fire)
	_fire.position = Vector3(0.0, StreetCars.TANK_AT.y - 0.5, StreetCars.TANK_AT.z)
	if is_instance_valid(_pool):
		_pool.light(by, hurts)
	Sfx.play_at(get_tree().current_scene, "launch", global_position, 0.0, 0.5, 300.0)
	CarSync.tank_lit(tank)
	if tank.occupied:
		Sim.report("the tanker is on fire -- get out and get clear", Sim.Ev.BAD)

func _physics_process(delta: float) -> void:
	if not tank.alive or tank.hold != null:
		return
	var out := 0.0
	var where := Vector3.ZERO
	var top: float = level()
	for h in holes:
		var runs: bool = litres > 0.0 and (h[0] as Vector3).y < top
		(h[2] as GPUParticles3D).emitting = runs
		if runs:
			var q: float = minf(float(h[1]) * delta, litres)
			litres -= q
			out += q
			where += tank.to_global((h[0] as Vector3) + _way_out(h[0]) * 0.75) * q
	if out > 0.0:
		_spill(where / out, out)
		# and it is that much lighter for it
		var now: float = _dry + litres * DENSITY
		if absf(now - tank.mass) > 200.0:
			tank.inertia *= now / tank.mass
			tank.mass = now
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		if not burning:
			# fire under it, or right beside it: a leak catches at once
			var near: Spill = Spill.burning_by(tank, 1.0)
			_hot = _hot + 0.25 if near != null else 0.0
			if near != null and (out > 0.0 or _hot > 5.0):
				hurts = near.hurts
				copy = not hurts
				var was_ap: bool = CarSync.applying
				CarSync.applying = was_ap or copy
				light(near.by)
				CarSync.applying = was_ap
	if burning and not tank.has_meta("net_id"):
		_cook -= delta
		# (or by itself, if he has gone and nobody will say)
		if _cook <= (-10.0 if copy else 0.0):
			if by != null:
				tank.last_by = by
			tank.last_cause = "explosion"
			tank.apply_damage(1.0e6)

## `q` litres onto the ground at `at`: into the pool being filled, or a new
## one once the tanker has moved on from it.
func _spill(at: Vector3, q: float) -> void:
	var g: float = Sim.roads.bridge_floor(at.x, at.z, at.y) if not Sim.roads.road_bridges.is_empty() else -INF
	at.y = maxf(Sim.height_at(at.x, at.z), g)
	if not is_instance_valid(_pool) or _pool.global_position.distance_to(at) > Spill.STEP:
		_pool = Spill.put(get_tree().current_scene, at)
		if burning:
			_pool.light(by, hurts)
	_pool.litres += q

## It has gone up: how big, and what is left burning round it.
## Returns [fireball, hole in what it is against], metres.
func went_up() -> Array:
	var k: float = share()
	var world: Node = get_tree().current_scene
	var mine: bool = hurts and not tank.has_meta("net_id")
	for h in holes:
		(h[2] as GPUParticles3D).emitting = false
	if is_instance_valid(_fire):
		_fire.emitting = false
	# what did not burn in the air comes down alight round it
	var n: int = int(ceil(k * 16.0))
	for i in n:
		var a: float = TAU * (float(i) + randf() * 0.6) / float(n)
		var p: Vector3 = tank.global_position + Vector3(cos(a), 0.0, sin(a)) * randf_range(4.0, 8.0 + 20.0 * k)
		p.y = Sim.height_at(p.x, p.z)
		var s := Spill.put(world, p)
		s.litres = lerpf(15.0, 160.0, k) * randf_range(0.6, 1.4)
		s.light(by, mine)
	litres = 0.0
	var ball: float = lerpf(12.0, 48.0, sqrt(k))
	var fb := Fireball.new()
	fb.r = ball
	world.add_child(fb)
	fb.global_position = tank.global_position + Vector3(0.0, 1.5, 0.0)
	Sfx.play_at(world, "boom", tank.global_position, 8.0, 0.45, 9000.0)
	if mine:
		# nobody walks out of the ball itself: past what the blast does
		var was: String = KillFeed.cause
		KillFeed.cause = "explosion"
		for man in Effects.on_foot(get_tree()):
			if is_instance_valid(man) and man.has_method("take_hit") and not (man.has_method("is_alive") and not man.is_alive()) \
					and (man as Node3D).global_position.distance_to(tank.global_position) < ball * 0.55:
				man.take_hit(400.0, by)
		KillFeed.cause = was
		# and whatever else is on wheels near it
		for v in get_tree().get_nodes_in_group("vehicles"):
			if not is_instance_valid(v) or not (v is Tank) or v == tank or not (v as Tank).alive:
				continue
			var t: Tank = v
			var d: float = maxf(t.hull_distance(tank.global_position + Vector3(0, 1.5, 0)), 0.0)
			if d < ball * 0.7:
				var hurt: float = 260.0 * k * (1.0 - d / (ball * 0.7)) * (1.0 if t.is_civil() else 0.35)
				t.take_hit.call_deferred(hurt, by)
	return [ball, lerpf(1.5, 7.0, sqrt(k))]

# ------------------------------------------------- blasts, and parked ones
## A blast at `at`, `r` across: pools in it light, a tanker in it is split
## and lit, and one parked in the street with them.
static func blast(world: Node, at: Vector3, r: float) -> void:
	if world == null or not world.is_inside_tree():
		return
	var mine: bool = not Effects.mute_blast
	for s in Spill.all.duplicate():
		if is_instance_valid(s) and (s as Spill).global_position.distance_to(at) < r + (s as Spill).radius():
			(s as Spill).light(Effects.credit, mine)
	var done := {}
	for id in parked.keys():
		var mi: Variant = parked.get(id)
		if not is_instance_valid(mi):
			parked.erase(id)
		elif not done.has(mi) and MeshKit.box_distance((mi as MeshInstance3D).mesh.get_aabb(),
				(mi as Node3D).global_transform.affine_inverse() * at) < r * 0.6:
			done[mi] = true
			_as(mine, func() -> void: _free(world, int(id)))
	# a rocket or a bomb sets it off all but at once; a grenade lights it
	var soon: Vector2 = Vector2(0.4, 1.4) if r >= 5.0 else Vector2(3.0, 6.0)
	for v in world.get_tree().get_nodes_in_group("vehicles"):
		var tl := of(v)
		if tl == null or not tl.tank.alive or tl.tank.has_meta("net_id"):
			continue
		if tl.tank.hull_distance(at) < r * 0.6:
			_as(mine, tl._caught.bind(at, mine, soon))

## `what` done as the machine whose blast it is, or as one that is only
## showing it: that one says nothing, for the other has.
static func _as(mine: bool, what: Callable) -> void:
	var was: bool = CarSync.applying
	CarSync.applying = was or not mine
	what.call()
	CarSync.applying = was

func _caught(at: Vector3, mine: bool, soon: Vector2) -> void:
	if not burning:
		hurts = mine
		copy = not mine
	hole(_on_skin(tank.to_local(at)), LEAK_SPLIT)
	light(Effects.credit, soon)

## A parked one worn out by blasts further off (`CarWreck.blast`): it does not
## burn out like a car, it goes up.
static func parked_caught(world: Node, id: int, at: Vector3) -> void:
	var mine: bool = not Effects.mute_blast
	_as(mine, func() -> void:
		var tl := _free(world, id)
		if tl != null:
			tl._caught(at, mine, Vector2(1.0, 3.0)))

## The pool nearest `at`, lit on another machine.
static func light_pool(at: Vector3) -> void:
	var best: Spill = null
	var off := 3.0
	for s in Spill.all:
		if is_instance_valid(s) and (s as Spill).global_position.distance_to(at) < off + (s as Spill).radius():
			best = s
			off = (s as Spill).global_position.distance_to(at) - (s as Spill).radius()
	if best != null:
		best.light(null, false)

## Parked: `ids` are the boxes `mi` stands in the street as.
static func park(mi: MeshInstance3D, ids: PackedInt32Array) -> void:
	for id in ids:
		parked[id] = mi

## Off the street as a tanker of its own, which can leak and burn.
static func _free(world: Node, id: int) -> TankerLoad:
	var mi: Variant = parked.get(id)
	parked.erase(id)
	# the field starts again with each map, and its numbers with it
	if not is_instance_valid(mi) or not TownSet._drivable(mi) \
			or not (((mi as Node).get_meta("street_car") as Array)[3] as PackedInt32Array).has(id):
		return null
	var crew: Variant = world.get("crew") if world != null else null
	if crew == null or not crew.has_method("free_street_car"):
		return null
	return of(crew.call("free_street_car", mi))

## A round has stopped in box `id` at `at`: if that is a parked tanker.
static func parked_shot(world: Node, id: int, at: Vector3, dir: Vector3, who: Node) -> void:
	if not parked.has(id):
		return
	var tl := _free(world, id)
	if tl == null:
		return
	# on the metal, not on the box it was stood in the street as
	var hc: Array = tl.tank.hull_cross(at - dir * 1.5, at + dir * 3.0)
	if not hc.is_empty():
		tl.tank.round_at((at - dir * 1.5).lerp(at + dir * 3.0, hc[0]), 30.0, who)

## A round from `a` to `b`: through a stream of petrol, or into a pool of it,
## it lights it.
static func fuel_shot(a: Vector3, b: Vector3, who: Node) -> void:
	if Spill.all.is_empty():
		return
	for s in Spill.all.duplicate():
		if not is_instance_valid(s) or (s as Spill).lit:
			continue
		var c: Vector3 = (s as Spill).global_position
		if minf(a.y, b.y) > c.y + 0.25 or maxf(a.y, b.y) < c.y - 0.5:
			continue
		var at: Vector3 = b
		if absf(b.y - a.y) > 0.001:
			at = a.lerp(b, clampf((c.y - a.y) / (b.y - a.y), 0.0, 1.0))
		if Vector2(at.x - c.x, at.z - c.z).length() < (s as Spill).radius() + 0.15:
			(s as Spill).light(who)
			CarSync.LOOSE.pool_lit(c)
	for l in leaking.duplicate():
		if not is_instance_valid(l):
			leaking.erase(l)
			continue
		var tl: TankerLoad = l
		if tl.burning or not tl.tank.alive or tl.litres <= 0.0:
			continue
		for h in tl.holes:
			if not (h[2] as GPUParticles3D).emitting:
				continue
			var p: Vector3 = tl.tank.to_global(h[0])
			if Geometry3D.get_closest_point_to_segment(p, a, b).distance_squared_to(p) > 16.0:
				continue
			var v: Vector3 = tl.tank.global_transform.basis * _way_out(h[0]) * JET
			for k in 4:
				var q: Vector3 = p + v * 0.16 + Vector3(0.0, -4.9 * 0.16 * (0.16 + 0.32 * float(k)), 0.0)
				var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(p, q, a, b)
				if near[0].distance_to(near[1]) < JET_R:
					tl.light(who)
					break
				p = q
			if tl.burning:
				break

# ------------------------------------------------------------------- pools
## Petrol on the ground: it spreads as more runs into it, and burns.
class Spill extends MeshInstance3D:
	## How far apart a moving tanker leaves them, and how far fire jumps from
	## the edge of one to the edge of the next: enough to run along a trail.
	const STEP := 2.2
	const JUMP := 1.7
	const MAX := 70
	## Flames at once: past this the one nearest burning out gives its up.
	const FIRES := 40
	const DPS := 24.0
	## Unlit, it has soaked away or gone off by now, seconds.
	const LIFE := 150.0

	static var all: Array = []
	static var fires := 0
	static var _disc: CylinderMesh = null

	var litres := 0.0
	var lit := false
	var hurts := true
	var by: Node = null:          # whoever lit it, while he is about
		get:
			return by if is_instance_valid(by) else null
	var _r := 0.3
	var _age := 0.0
	var _left := 0.0
	var _tick := 0.0
	var _fire: Puffs = null

	static func put(world: Node, at: Vector3) -> Spill:
		if all.size() >= MAX:
			var old: Variant = all[0]
			for s in all:
				if is_instance_valid(s) and not (s as Spill).lit:
					old = s
					break
			all.erase(old)
			if is_instance_valid(old):
				(old as Node).queue_free()
		var sp := Spill.new()
		world.add_child(sp)
		sp.global_position = at + Vector3(0.0, 0.035 + randf() * 0.01, 0.0)
		all.append(sp)
		return sp

	## One alight under `t`, or within `d` of its sides.
	static func burning_by(t: Tank, d: float) -> Spill:
		for s in all:
			if is_instance_valid(s) and (s as Spill).lit \
					and t.hull_distance((s as Spill).global_position) < d + (s as Spill).radius():
				return s
		return null

	## A fire `r` across.
	static func flames(r: float) -> Puffs:
		var f: Puffs = NapalmStrike._fire()
		f.amount = clampi(int(8.0 + r * 8.0), 10, 44)
		f.scale = Vector3.ONE * clampf(r / 3.9, 0.22, 1.3)
		f.emitting = true
		return f

	func _init() -> void:
		name = "Spill"

	func _ready() -> void:
		if _disc == null:
			_disc = CylinderMesh.new()
			_disc.top_radius = 1.0
			_disc.bottom_radius = 1.0
			_disc.height = 0.01
			_disc.radial_segments = 18
			_disc.rings = 1
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.07, 0.06, 0.05, 0.72)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.06
			m.metallic = 0.25
			m.metallic_specular = 0.9
			_disc.material = m
		mesh = _disc
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		rotation.y = randf() * TAU
		scale = Vector3(_r, 1.0, _r)

	func _exit_tree() -> void:
		all.erase(self)
		_put_out()

	func radius() -> float:
		return _r

	func light(who: Node = null, harms := true) -> void:
		if lit:
			return
		lit = true
		# it takes a moment to run on to the next: a brisk run along a trail
		_tick = 0.35
		hurts = harms
		by = who
		_left = clampf(7.0 + litres * 0.12, 7.0, 40.0)
		if fires >= FIRES:
			var last: Spill = null
			for s in all:
				if is_instance_valid(s) and (s as Spill)._fire != null \
						and (last == null or (s as Spill)._left < last._left):
					last = s
			if last != null:
				last._left = 0.0
				last._put_out()
		fires += 1
		_fire = flames(maxf(_r, 0.6))
		get_parent().add_child(_fire)
		_fire.global_position = global_position + Vector3(0.0, 0.2, 0.0)

	## Its flames die down, and go once the last of them has.
	func _put_out() -> void:
		if _fire == null:
			return
		fires -= 1
		if is_instance_valid(_fire):
			_fire.emitting = false
			if _fire.is_inside_tree():
				_fire.get_tree().create_timer(2.0).timeout.connect(_fire.queue_free)
		_fire = null

	func _process(delta: float) -> void:
		_age += delta
		# half a centimetre deep, and no further across than a road
		var want: float = clampf(sqrt(litres / (PI * 5.0)), 0.45, 5.5)
		_r = move_toward(_r, want, delta * maxf(0.8, (want - _r) * 1.5))
		scale = Vector3(_r, 1.0, _r * 0.88)
		if not lit:
			if _age > LIFE:
				queue_free()
			return
		_left -= delta
		if _left <= 0.0:
			_put_out()
			# scorched, and then gone
			transparency = clampf(-_left / 3.0, 0.0, 1.0)
			if _left < -3.0:
				queue_free()
			return
		_tick -= delta
		if _tick > 0.0:
			return
		_tick = 0.25
		if _fire != null:
			_fire.scale = Vector3.ONE * clampf(_r / 3.9, 0.22, 1.3)
		for s in all.duplicate():
			var o: Spill = s if is_instance_valid(s) else null
			if o != null and not o.lit and o.global_position.distance_to(global_position) < _r + o._r + JUMP:
				o.light(by, hurts)
		if hurts:
			_burn(0.25)

	func _burn(dt: float) -> void:
		var was: String = KillFeed.cause
		KillFeed.cause = "explosion"
		var who: Node = by
		var done := {}
		for grp in ["infantry", "vehicles"]:
			for n in (Effects.on_foot(get_tree()) if grp == "infantry" else get_tree().get_nodes_in_group(grp)):
				if done.has(n) or not is_instance_valid(n) or not (n is Node3D) or not n.has_method("take_hit"):
					continue
				var on: Vector3 = (n as Node3D).global_position
				var car: bool = n is Tank
				if absf(on.y - global_position.y) > 2.5 \
						or Vector2(on.x - global_position.x, on.z - global_position.z).length() > _r + (1.2 if car else 0.25):
					continue
				if n.has_method("is_alive") and not n.is_alive():
					continue
				# armour sits in it; a car burns; the tanker sees to itself
				if car and (not (n as Tank).is_civil() or (n as Tank).cargo != null):
					continue
				done[n] = true
				n.take_hit((3.0 if car else DPS) * dt, who)
		KillFeed.cause = was

# ---------------------------------------------------------------- fireball
## A tank of petrol going up: a ball of flame that boils out and climbs, and
## the black smoke it turns into, standing over the place for half a minute.
class Fireball extends Node3D:
	var r := 40.0
	var _light: OmniLight3D
	var _age := 0.0

	func _ready() -> void:
		name = "Fireball"
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.58, 0.22)
		_light.omni_range = r * 5.0
		_light.light_energy = 22.0
		add_child(_light)
		_light.position = Vector3(0.0, r * 0.4, 0.0)
		# the flash of it low and wide, then the ball going up through it
		for p: GPUParticles3D in [
				_puffs(r, 46, 1.5, r * 0.42, Vector2(r * 0.35, r * 0.75), 88.0, -2.0, 0.95, true),
				_puffs(r, 54, 3.4, r * 0.40, Vector2(r * 0.25, r * 0.55), 38.0, 3.0, 0.7, true),
				_puffs(r, 64, 15.0, r * 0.55, Vector2(r * 0.14, r * 0.30), 30.0, 0.7, 0.35, false)]:
			add_child(p)
			p.emitting = true
		get_tree().create_timer(32.0, false, true).timeout.connect(queue_free)

	## `n` of them out of a ball `ball` across: of flame, or of the smoke it turns into.
	static func _puffs(ball: float, n: int, life: float, size: float, speed: Vector2, spread: float,
			lift: float, burst: float, fire: bool) -> GPUParticles3D:
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3.UP
		pm.spread = spread
		pm.initial_velocity_min = speed.x
		pm.initial_velocity_max = speed.y
		pm.damping_min = speed.y * (0.5 if fire else 0.09)
		pm.damping_max = speed.y * (0.8 if fire else 0.15)
		pm.gravity = Vector3(0.0, lift, 0.0) if fire else Vector3(1.0, lift, 0.4)
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = ball * 0.10
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.angular_velocity_min = -25.0
		pm.angular_velocity_max = 25.0
		pm.scale_min = 0.6
		pm.scale_max = 1.2
		pm.scale_curve = MeshKit.once(&"fireball grows", func() -> Texture2D:
			var c := Curve.new()
			c.add_point(Vector2(0.0, 0.2))
			c.add_point(Vector2(0.25, 0.8))
			c.add_point(Vector2(1.0, 1.0))
			var ct := CurveTexture.new()
			ct.curve = c
			return ct)
		pm.color_ramp = MeshKit.once(&"fireball burns" if fire else &"fireball smokes", _fades.bind(fire))
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		q.material = MeshKit.once(&"fireball fire" if fire else &"fireball smoke", _paint.bind(fire))
		var p := GPUParticles3D.new()
		p.process_material = pm
		p.draw_pass_1 = q
		p.amount = n
		p.lifetime = life
		p.one_shot = true
		p.explosiveness = burst
		p.local_coords = false
		p.visibility_aabb = AABB(Vector3.ONE * -ball * 5.0, Vector3.ONE * ball * 10.0)
		p.emitting = false
		return p

	static func _fades(fire: bool) -> Texture2D:
		var g := Gradient.new()
		if fire:
			g.set_color(0, Color(1.0, 0.93, 0.62, 1.0))
			g.set_color(1, Color(0.06, 0.05, 0.05, 0.0))
			g.add_point(0.18, Color(1.0, 0.62, 0.16, 0.95))
			g.add_point(0.50, Color(0.80, 0.25, 0.05, 0.85))
			g.add_point(0.75, Color(0.16, 0.08, 0.06, 0.7))
		else:
			g.set_color(0, Color(0.10, 0.07, 0.06, 0.0))
			g.set_color(1, Color(0.16, 0.16, 0.17, 0.0))
			g.add_point(0.12, Color(0.05, 0.045, 0.045, 0.8))
			g.add_point(0.60, Color(0.09, 0.09, 0.095, 0.55))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		return gt

	static func _paint(fire: bool) -> Material:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.albedo_texture = Effects.puff_texture()
		m.vertex_color_use_as_albedo = true
		m.disable_receive_shadows = true
		m.render_priority = 7 if fire else 6
		return m

	func _process(delta: float) -> void:
		_age += delta
		_light.light_energy = 22.0 * pow(maxf(1.0 - _age / 3.2, 0.0), 1.6)
		_light.visible = _age < 3.2
