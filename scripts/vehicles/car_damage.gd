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
		var arr: Array = src.surface_get_arrays(s)
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_mesh.surface_set_material(s, src.surface_get_material(s))
	_body.mesh = _mesh
	_rest = _mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return true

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
	_bend_frame(p, d, speed)
	var reach: float = clampf(0.35 + speed * 0.035, 0.4, 1.4)
	var depth: float = clampf(speed * 0.011, 0.02, 0.28)
	for s in _mesh.get_surface_count():
		var arr: Array = _mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var rest: PackedVector3Array = _rest if s == 0 else v
		var moved := false
		for i in v.size():
			var q: Vector3 = v[i]
			var dist: float = q.distance_to(p)
			if dist >= reach:
				continue
			var f: float = 1.0 - dist / reach
			f *= f
			# crumpled, not pressed: a little of it each way
			var crinkle: float = 0.75 + 0.5 * absf(sin(q.x * 37.0 + q.y * 53.0 + q.z * 29.0))
			var nq: Vector3 = q + d * depth * f * crinkle
			if s == 0 and i < rest.size():
				var off: Vector3 = nq - rest[i]
				if off.length() > MAX_CRUSH:
					nq = rest[i] + off.normalized() * MAX_CRUSH
			v[i] = nq
			moved = true
		if not moved:
			continue
		arr[Mesh.ARRAY_VERTEX] = v
		_renormal(arr)
		var mat: Material = _mesh.surface_get_material(s)
		_rebuild_surface(s, arr, mat)
	# the glass nearest it, on a hard enough knock, and more of it the harder
	var hard: int = 0 if speed < 7.0 else (1 if speed < 16.0 else 2)
	if hard > 0:
		_break_glass(p, hard)
	if speed > 12.0 and not _soot:
		_scuff()

## A knock hard enough bends more than the panel it landed on: into either
## end, that end kinks down and round on its crumple line, the bonnet left
## standing proud of it; into the side, the whole car bows in about it. What
## hangs on the body -- lids, lamps, doors, bumpers, the glass -- goes with it.
func _bend_frame(p: Vector3, d: Vector3, speed: float) -> void:
	if speed < 9.0:
		return
	var cp := CarPanels.of(tank)
	if cp == null:
		return
	var e: float = (speed - 9.0) * 0.0045
	var warp := Callable()
	if p.z < cp._bonnet_z - 0.2 and d.z > 0.3:
		warp = _kink_warp("f", cp._bonnet_z, -1.0, e, d.x)
	elif p.z > cp._tail_z + 0.1 and d.z < -0.3:
		warp = _kink_warp("b", cp._tail_z, 1.0, e, d.x)
	elif absf(d.x) > 0.6:
		var add: float = minf(_bow + e, BOW_MAX) - _bow
		_bow += add
		if add > 1e-4:
			var push := Vector3(signf(d.x) * add, 0, 0)
			var span: float = _mesh.get_aabb().size.z * 0.45
			var pz: float = p.z
			warp = func(q: Vector3) -> Vector3:
				var t: float = (q.z - pz) / span
				return q + push * maxf(1.0 - t * t, 0.0)
	if warp.is_valid():
		_warp_all(warp)

## The end `key` kinked by `e` more, about its line at `hz`, round towards
## `side`: the warp that does it, or an invalid one at its limit.
func _kink_warp(key: String, hz: float, end: float, e: float, side: float) -> Callable:
	var was: Vector2 = _kink[key]
	var now := Vector2(minf(was.x + e, KINK_MAX), clampf(was.y + e * side, -KINK_MAX, KINK_MAX))
	_kink[key] = now
	var dl: Vector2 = now - was
	if dl.length() < 1e-4:
		return Callable()
	var b := Basis(Vector3.UP, end * dl.y) * Basis(Vector3.RIGHT, end * dl.x)
	var h := Vector3(0, 0.5, hz)
	return func(q: Vector3) -> Vector3:
		var w: float = clampf((q.z - hz) * end / 0.35, 0.0, 1.0)
		if w <= 0.0:
			return q
		return q.lerp(h + b * (q - h), w)

## Every corner of the body through `warp`, and all that hangs on it.
func _warp_all(warp: Callable) -> void:
	var all_arr: Array = []
	var mats: Array = []
	for s in _mesh.get_surface_count():
		var arr: Array = _mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i] = warp.call(v[i])
		arr[Mesh.ARRAY_VERTEX] = v
		_renormal(arr)
		all_arr.append(arr)
		mats.append(_mesh.surface_get_material(s))
	for i in _rest.size():
		_rest[i] = warp.call(_rest[i])
	_mesh.clear_surfaces()
	for k in all_arr.size():
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all_arr[k])
		_mesh.surface_set_material(k, mats[k])
	# the lids on their hinges, and anything else hung straight on the body
	var lids := _body.get_node_or_null("Lids")
	if lids != null:
		for c in lids.get_children():
			(c as Node3D).position = warp.call((c as Node3D).position)
	for c in _body.get_children():
		if c is MeshInstance3D:
			(c as Node3D).position = warp.call((c as Node3D).position)
	var cp := CarPanels.of(tank)
	if cp != null:
		cp.carry(warp)
	var parts := CarParts.of(tank)
	if parts != null:
		parts.carry(warp)
	# the fixed glass is the car's own, not the body's: by its middle
	for c in tank.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("Glass") and (c as MeshInstance3D).mesh != null:
			var g := c as MeshInstance3D
			var mid: Vector3 = g.position - _body.position + g.mesh.get_aabb().get_center()
			g.position += (warp.call(mid) as Vector3) - mid
	for gl in _glass:
		if is_instance_valid(gl[0]) and (gl[0] as Node).get_parent() == tank:
			gl[1] = (warp.call((gl[1] as Vector3) - _body.position) as Vector3) + _body.position

## Normals for the bent surface: the car is drawn flat shaded, three corners to
## a face, so each face's own.
func _renormal(arr: Array) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if arr[Mesh.ARRAY_INDEX] != null and (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
		return
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null \
		else PackedVector3Array()
	if n.size() != v.size():
		return
	for t in range(0, v.size() - 2, 3):
		var fn: Vector3 = (v[t + 1] - v[t]).cross(v[t + 2] - v[t])
		if fn.length_squared() < 1e-12:
			continue
		fn = fn.normalized()
		# keep the side the builder chose
		if fn.dot(n[t] + n[t + 1] + n[t + 2]) < 0.0:
			fn = -fn
		n[t] = fn
		n[t + 1] = fn
		n[t + 2] = fn
	arr[Mesh.ARRAY_NORMAL] = n

## Surfaces cannot be replaced one at a time, so the lot are put back in order.
func _rebuild_surface(s: int, arr: Array, mat: Material) -> void:
	var all: Array = []
	var mats: Array = []
	for k in _mesh.get_surface_count():
		all.append(arr if k == s else _mesh.surface_get_arrays(k))
		mats.append(mat if k == s else _mesh.surface_get_material(k))
	_mesh.clear_surfaces()
	for k in all.size():
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all[k])
		_mesh.surface_set_material(k, mats[k])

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
		var st := MeshKit.begin()
		MeshKit.box(st, Vector3(randf_range(0.06, 0.22), randf_range(0.06, 0.25), 0.012), Vector3.ZERO)
		var d := Effects.Debris.new()
		d.add_child(MeshKit.mi(MeshKit.finish(st, TownSet.glass_material()), "Shard"))
		d.vel = tank.linear_velocity * 0.6 + Vector3(randf_range(-2, 2), randf_range(0.5, 2.5),
			randf_range(-2, 2))
		d.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		d.rest_offset = 0.02
		d.life = 20.0
		world.add_child(d)
		d.global_position = c + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.2), randf_range(-0.3, 0.3))

## Paint knocked dull: the body's material, a shade darker and rougher.
func _scuff() -> void:
	if _soot or not _own_body():
		return
	_soot = true
	for s in _mesh.get_surface_count():
		var m: Material = _mesh.surface_get_material(s)
		if m is StandardMaterial3D:
			var dm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
			dm.albedo_color = dm.albedo_color.darkened(0.15)
			dm.roughness = minf(dm.roughness + 0.25, 1.0)
			_mesh.surface_set_material(s, dm)
		elif m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			var sm := (m as ShaderMaterial).duplicate() as ShaderMaterial
			for u in ["dirt", "wear", "damage"]:
				if sm.get_shader_parameter(u) != null:
					sm.set_shader_parameter(u, 0.6)
			_mesh.surface_set_material(s, sm)

## Health has changed: the stage it has come to.
func refresh() -> void:
	if not tank.alive:
		for p in _fx:
			if is_instance_valid(p):
				(p as GPUParticles3D).emitting = false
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
			(p as GPUParticles3D).emitting = false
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

func _add_fx(p: GPUParticles3D, at: Vector3) -> void:
	p.emitting = true
	p.position = at
	tank.add_child(p)
	_fx.append(p)
