class_name CarDamage
extends Node
## What a car looks like after it has hit things: the bodywork pushed in where
## it struck, the glass on that side gone, and as it is knocked about more, a
## wisp of steam from under the bonnet, then smoke, then the engine bay on
## fire -- before `Tank._wreck` takes over at the end.
##
## A car out of the street had one look until it blew up. It could go into a
## wall at a hundred kilometres an hour, come off with a third of its health,
## and drive away shining.

## Health left, as a fraction, below which each stage shows.
const STEAM_AT := 0.7
const SMOKE_AT := 0.4
const FIRE_AT := 0.18
## The furthest any part of the body is pushed in, however often it is hit.
const MAX_CRUSH := 0.42
## Two knocks closer together than this are one knock: a car scraping along a
## wall asks every tick.
const DENT_GAP := 0.12

var tank: Tank
var max_hp := 1.0
var _body: MeshInstance3D = null
var _rest := PackedVector3Array()     # the body as built, per surface 0
var _mesh: ArrayMesh = null
## What the body is made of, a surface at a time, and what each is drawn with:
## kept, not asked for back. Reading a mesh out of the card stops the game until
## the card has finished everything it has been given, and a knock did it six times.
var _skin: Array = []
var _mats: Array = []
var _glass: Array = []                # [node, centre in body space]
var _stage := 0
var _fx: Array = []
var _dent_t := 0.0
var _soot := false
## How far the frame itself has been bent: each end kinked (pitch, yaw) on
## its crumple line, and the middle bowed in from the side.
var _kink := {"f": Vector2.ZERO, "b": Vector2.ZERO}
var _bow := 0.0
const KINK_MAX := 0.075
const BOW_MAX := 0.07

func _init(t: Tank) -> void:
	tank = t
	name = "CarDamage"

func _ready() -> void:
	max_hp = maxf(tank.health, 1.0)
	_body = tank.get_node_or_null("Chassis") as MeshInstance3D
	# the panes in the body, and those in the doors (`CarPanels`)
	var inv: Transform3D = tank.global_transform.affine_inverse()
	for c in tank.find_children("Glass*", "MeshInstance3D", true, false):
		var m: Mesh = (c as MeshInstance3D).mesh
		var mid: Vector3 = inv * (c as Node3D).global_position
		if m != null:
			mid = inv * ((c as Node3D).global_transform * m.get_aabb().get_center())
		_glass.append([c, mid])

func _process(delta: float) -> void:
	_dent_t = maxf(_dent_t - delta, 0.0)

## The body as this car's own, the first time it is bent: the street's car
## mesh is shared by every car of the same style and paint.
func _own_body() -> bool:
	if _mesh != null:
		return true
	if not is_instance_valid(_body) or _body.mesh == null:
		return false
	var src: Mesh = _body.mesh
	_mesh = ArrayMesh.new()
	for s in src.get_surface_count():
		_skin.append(MeshKit.arrays_of(src, s).duplicate())
		_mats.append(src.surface_get_material(s))
	_put_back()
	_body.mesh = _mesh
	# its far self is whole: only for when it is too small for a dent to show
	tank.far_self.below = FarModel.BELOW_VEHICLE / 3.0
	_rest = _skin[0][Mesh.ARRAY_VERTEX]
	return true

## The body drawn as it is now. Its surfaces cannot be replaced one at a time.
func _put_back() -> void:
	_mesh.clear_surfaces()
	for s in _skin.size():
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _skin[s])
		_mesh.surface_set_material(s, _mats[s])

## A knock at `at` (world), the body driven in along `dir` (world, into the
## car) by something closing at `speed` m/s.
func dent(at: Vector3, dir: Vector3, speed: float, force := false) -> void:
	if speed < 2.5 or not tank.alive or (_dent_t > 0.0 and not force):
		return
	dent_local(tank.to_local(at), tank.global_basis.inverse() * dir, speed, true)

## The same, in the car's own frame. Everything after this is worked from
## these numbers alone, which are what is sent: tens of kilometres out a
## round trip through the world is millimetres out, and a knock a hair
## inside the crumple line on one machine was a hair outside it on another.
func dent_local(lp: Vector3, ld: Vector3, speed: float, force := false) -> void:
	if speed < 2.5 or not tank.alive or (_dent_t > 0.0 and not force):
		return
	_dent_t = DENT_GAP
	# Knocked, it is off its brakes: a parked car is frozen, and what hangs
	# off it would never swing or drag. (A ghost is never parked this way.)
	if tank._parked:
		tank.unpark()
	# the same knock on every other machine in the match (`CarSync`)
	CarSync.knocked(tank, lp, ld, speed)
	if not is_instance_valid(_body):
		return
	var bx: Transform3D = _body.transform.affine_inverse()
	var p: Vector3 = bx * lp
	var d: Vector3 = bx.basis * ld
	var parts := CarParts.of(tank)
	if parts != null:
		parts.knock_local(p, d, speed, lp)
	if not _own_body():
		return
	if d.length_squared() < 1e-6:
		return
	d = d.normalized()
	# onto the body: a contact worked out from the hull's row of circles can
	# be a little outside the panel it struck, or inside it
	var ab: AABB = _mesh.get_aabb()
	p = p.clamp(ab.position, ab.end)
	var moved: bool = _bend_frame(p, d, speed)
	var reach: float = clampf(0.35 + speed * 0.035, 0.4, 1.4)
	var depth: float = clampf(speed * 0.011, 0.02, 0.28)
	for s in _skin.size():
		var arr: Array = _skin[s]
		var got: Array = Sim.native.dent_panels(arr[Mesh.ARRAY_VERTEX], _rest if s == 0 else PackedVector3Array(),
			arr[Mesh.ARRAY_NORMAL], p, d, reach, depth, MAX_CRUSH)
		if not got.is_empty():
			arr[Mesh.ARRAY_VERTEX] = got[0]
			arr[Mesh.ARRAY_NORMAL] = got[1]
			moved = true
	if moved:
		_put_back()
	# the glass nearest it, on a hard enough knock, and more of it the harder
	var hard: int = 0 if speed < 7.0 else (1 if speed < 16.0 else 2)
	if hard > 0:
		_break_glass(p, hard)
	if speed > 12.0 and not _soot:
		_scuff()

## A way the frame of it is bent: one end kinked about its crumple line, or the
## whole of it bowed in. The body goes through it all at once
## (native/src/panels.rs), and what hangs on the body a point at a time.
class Bend:
	var z := 0.0                      # the line it is bent about
	var end := 0.0                    # which end: -1 the front, 1 the back, or nought and it is bowed
	var turn := Basis.IDENTITY
	var span := 1.0
	var by := 0.0
	func all(v: PackedVector3Array) -> PackedVector3Array:
		return Sim.native.bend_panels(v, z, end, turn, span, by)
	func of(q: Vector3) -> Vector3:
		return all(PackedVector3Array([q]))[0]

## A knock hard enough bends more than the panel it landed on: into either
## end, that end kinks down and round on its crumple line, the bonnet left
## standing proud of it; into the side, the whole car bows in about it. What
## hangs on the body -- lids, lamps, doors, bumpers, the glass -- goes with it.
## Whether it did.
func _bend_frame(p: Vector3, d: Vector3, speed: float) -> bool:
	if speed < 9.0:
		return false
	var cp := CarPanels.of(tank)
	if cp == null:
		return false
	var e: float = (speed - 9.0) * 0.0045
	var bend: Bend = null
	if p.z < cp._bonnet_z - 0.2 and d.z > 0.3:
		bend = _kinked("f", cp._bonnet_z, -1.0, e, d.x)
	elif p.z > cp._tail_z + 0.1 and d.z < -0.3:
		bend = _kinked("b", cp._tail_z, 1.0, e, d.x)
	elif absf(d.x) > 0.6:
		var add: float = minf(_bow + e, BOW_MAX) - _bow
		_bow += add
		if add > 1e-4:
			bend = Bend.new()
			bend.z = p.z
			bend.span = _mesh.get_aabb().size.z * 0.45
			bend.by = signf(d.x) * add
	if bend == null:
		return false
	_bend_all(bend)
	return true

## The end `key` kinked by `e` more, about its line at `hz`, round towards
## `side`: the bend that does it, or none at its limit.
func _kinked(key: String, hz: float, end: float, e: float, side: float) -> Bend:
	var was: Vector2 = _kink[key]
	var now := Vector2(minf(was.x + e, KINK_MAX), clampf(was.y + e * side, -KINK_MAX, KINK_MAX))
	_kink[key] = now
	var dl: Vector2 = now - was
	if dl.length() < 1e-4:
		return null
	var b := Bend.new()
	b.z = hz
	b.end = end
	b.turn = Basis(Vector3.UP, end * dl.y) * Basis(Vector3.RIGHT, end * dl.x)
	return b

## Every corner of the body through `bend` (not drawn yet: `_put_back`), and all
## that hangs on it.
func _bend_all(bend: Bend) -> void:
	for arr: Array in _skin:
		arr[Mesh.ARRAY_VERTEX] = bend.all(arr[Mesh.ARRAY_VERTEX])
		arr[Mesh.ARRAY_NORMAL] = Sim.native.flat_normals(arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL])
	_rest = bend.all(_rest)
	# the lids on their hinges, and anything else hung straight on the body
	var lids := _body.get_node_or_null("Lids")
	if lids != null:
		for c in lids.get_children():
			(c as Node3D).position = bend.of((c as Node3D).position)
	for c in _body.get_children():
		if c is MeshInstance3D:
			(c as Node3D).position = bend.of((c as Node3D).position)
	var cp := CarPanels.of(tank)
	if cp != null:
		cp.carry(bend.of)
	var parts := CarParts.of(tank)
	if parts != null:
		parts.carry(bend.of)
	# the fixed glass is the car's own, not the body's: by its middle
	for c in tank.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("Glass") and (c as MeshInstance3D).mesh != null:
			var g := c as MeshInstance3D
			var mid: Vector3 = g.position - _body.position + g.mesh.get_aabb().get_center()
			g.position += bend.of(mid) - mid
	for gl in _glass:
		if is_instance_valid(gl[0]) and (gl[0] as Node).get_parent() == tank:
			gl[1] = bend.of((gl[1] as Vector3) - _body.position) + _body.position

## The pane nearest `p_body` (the car's frame) gone: shot out from inside.
func shatter_nearest(p_body: Vector3) -> void:
	_break_glass(p_body, 1)

func _break_glass(p_body: Vector3, n: int) -> void:
	var order: Array = []
	for g in _glass:
		if is_instance_valid(g[0]) and (g[0] as Node3D).visible:
			order.append([(g[1] as Vector3).distance_to(p_body), g])
	order.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(n, order.size()):
		_shatter(order[k][1][0])

func _shatter(g: MeshInstance3D) -> void:
	if not is_instance_valid(g) or not g.visible:
		return
	g.visible = false
	var world: Node = tank.get_tree().current_scene
	var c: Vector3 = g.global_transform * (g.mesh.get_aabb().get_center() if g.mesh else Vector3.ZERO)
	Sfx.play_at(world, "glass", c, -4.0, randf_range(0.9, 1.15), 70.0)
	for k in 5:
		Glass.shard(world, c + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.2), randf_range(-0.3, 0.3)),
			Vector3(randf_range(0.06, 0.22), randf_range(0.06, 0.25), 0.012),
			tank.linear_velocity * 0.6 + Vector3(randf_range(-2, 2), randf_range(0.5, 2.5),
			randf_range(-2, 2)))

## Paint knocked dull: the body's material, a shade darker and rougher.
func _scuff() -> void:
	if _soot or not _own_body():
		return
	_soot = true
	for s in _mats.size():
		_mats[s] = MeshKit.worn(_mats[s], 0.15, 0.25)
		_mesh.surface_set_material(s, _mats[s])

## Health has changed: the stage it has come to.
func refresh() -> void:
	if not tank.alive:
		for p in _fx:
			if is_instance_valid(p):
				(p as Puffs).emitting = false
		return
	var f: float = tank.health / max_hp
	var want := 0
	if f < FIRE_AT:
		want = 3
	elif f < SMOKE_AT:
		want = 2
	elif f < STEAM_AT:
		want = 1
	if want <= _stage:
		return
	_stage = want
	for p in _fx:
		if is_instance_valid(p):
			(p as Puffs).emitting = false
	_fx.clear()
	var ab: AABB = tank.bounds
	# under the bonnet: the front is towards -z
	var bonnet := Vector3(0.0, ab.end.y * 0.62, ab.position.z + 0.7)
	match _stage:
		1:
			_add_fx(Effects.trail_particles(Color(0.82, 0.83, 0.85, 0.5), 0.5, 18), bonnet)
		2:
			_add_fx(Effects.trail_particles(Color(0.32, 0.32, 0.33), 1.1, 30), bonnet)
			_scuff()
		3:
			_add_fx(Effects.trail_particles(Color(0.10, 0.10, 0.11), 1.8, 40), bonnet)
			_add_fx(Effects.ember_particles(Color(1.0, 0.48, 0.12), 0.55, 18), bonnet)
			_scuff()
			_break_glass(bonnet, 2)

func _add_fx(p: Puffs, at: Vector3) -> void:
	p.emitting = true
	p.position = at
	tank.add_child(p)
	_fx.append(p)
