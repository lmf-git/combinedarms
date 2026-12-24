class_name AirframeDebris
extends Node3D
## A piece of airframe that has come off: a wing, a tailplane, a flap.
##
## It is a stiff body with the shape of the piece: it turns about its own
## middle, comes down on whatever corner of it is lowest, tips over off that,
## slides and lies there. It used to turn about the middle of the aeroplane --
## which is where a wing's node has its origin -- and to be taken away when
## that point reached the ground: a wing off anything big went through the
## ground to its tip, and off anything parked it was gone at once.

## Lying about at once; past this the one that has lain longest goes.
const MOST := 36
const GRIP := 0.55
static var down: Array = []

var visual: Node3D
var vel := Vector3.ZERO
var spin := Vector3.ZERO
var smoking := false
var life := 180.0                # in the air
## The furthest corners of it, from its middle, and how far the furthest is.
var pts := PackedVector3Array()
var reach := 1.0
var size := Vector3.ONE
var landed := false
var resting := false

var _has_smoke := false
var _trail: Puffs
var _inv := Vector3.ONE          # one over its inertia about each axis, a kilogram of it
var _quiet := 0.0
var _touch_t := 0.0
var _wet_t := 0.0

## `node` off an aircraft at `ac_at` moving at `v` and turning at `w`, and on
## its own from where it was (`xf`).
static func throw(world: Node, node: Node3D, xf: Transform3D, ac_at: Vector3, v: Vector3, w: Vector3,
		kick: float, smoke: bool) -> AirframeDebris:
	var got: PackedVector3Array = _corners_of(node)
	if world == null or got.is_empty():
		node.queue_free()
		return null
	var d := AirframeDebris.new()
	var box := AABB(got[0], Vector3.ZERO)
	for p in got:
		box = box.expand(p)
	var mid: Vector3 = box.get_center()
	for p in got:
		d.pts.append(p - mid)
		d.reach = maxf(d.reach, (p - mid).length())
	d.size = box.size
	var s: Vector3 = box.size.max(Vector3.ONE * 0.15)
	d._inv = Vector3(12.0 / (s.y * s.y + s.z * s.z), 12.0 / (s.x * s.x + s.z * s.z), 12.0 / (s.x * s.x + s.y * s.y))
	d.visual = node
	d.smoking = smoke
	d.top_level = true
	world.add_child(d)
	d.add_child(node)
	node.transform = Transform3D(Basis.IDENTITY, -mid)
	d.global_transform = Transform3D(xf.basis.orthonormalized(), xf * mid)
	var arm: Vector3 = d.global_position - ac_at
	d.vel = v + w.cross(arm) + arm.normalized() * randf_range(0.4, 1.0) * kick + Vector3(0.0, randf_range(0.0, 0.4) * kick, 0.0)
	# a flap flutters; thirty metres of wing turns over slowly
	var turn: float = clampf(14.0 / maxf(s.length(), 1.0), 0.35, 7.0)
	d.spin = w + Vector3(randf_range(-turn, turn), randf_range(-turn, turn) * 0.5, randf_range(-turn, turn))
	d._light_up()
	d.reset_physics_interpolation()
	return d

## The corners of everything drawn under `node`, in its frame: the furthest it
## goes each of twenty-six ways.
static func _corners_of(node: Node3D) -> PackedVector3Array:
	var ways: Array = []
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				if x != 0 or y != 0 or z != 0:
					ways.append(Vector3(x, y, z).normalized())
	var best := PackedVector3Array()
	var far := PackedFloat32Array()
	best.resize(ways.size())
	far.resize(ways.size())
	far.fill(-INF)
	var any := false
	var todo: Array = [[node, Transform3D.IDENTITY]]
	while not todo.is_empty():
		var e: Array = todo.pop_back()
		var n: Node = e[0]
		for c in n.get_children():
			if c is Node3D and (c as Node3D).visible:
				todo.append([c, (e[1] as Transform3D) * (c as Node3D).transform])
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for p: Vector3 in (e[1] as Transform3D) * _some_of(mi.mesh):
			any = true
			for k in ways.size():
				var q: float = p.dot(ways[k])
				if q > far[k]:
					far[k] = q
					best[k] = p
	var out := PackedVector3Array()
	if any:
		for p in best:
			if not out.has(p):
				out.append(p)
	return out

## Up to a thousand or so of the corners of each surface of `m`. Kept with it: a
## mesh is every aircraft's of its kind, and asking for its corners reads them
## back from the card, which stops the frame -- eight or ten times over as an
## aeroplane broke up.
static func _some_of(m: Mesh) -> PackedVector3Array:
	if m.has_meta(&"corners"):
		return m.get_meta(&"corners")
	var out := PackedVector3Array()
	for s in m.get_surface_count():
		var vs: PackedVector3Array = MeshKit.arrays_of(m, s)[Mesh.ARRAY_VERTEX]
		for i in range(0, vs.size(), maxi(int(float(vs.size()) / 500.0), 1)):
			out.append(vs[i])
	m.set_meta(&"corners", out)
	return out

## Ask for them now, of everything under `node`, while they are to be had for
## nothing (`MeshKit.note`).
static func learn(node: Node3D) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		_some_of((node as MeshInstance3D).mesh)
	for c in node.get_children():
		if c is Node3D:
			learn(c)

func _light_up() -> void:
	# only if the world can afford another plume
	if smoking and Effects.smoke_slot():
		_has_smoke = true
		_trail = Effects.trail_particles(Color(0.32, 0.31, 0.30), 2.4, 24)
		_trail.emitting = true
		add_child(_trail)

func _exit_tree() -> void:
	down.erase(self)
	_no_trail()

func _no_trail() -> void:
	if _has_smoke:
		Effects.release_smoke_slot()
		_has_smoke = false
	if is_instance_valid(_trail):
		_trail.emitting = false

## What is under (x, z) for something at `y`: ground, a bridge, a roof.
func _floor(x: float, z: float, y: float, slack: float) -> float:
	return maxf(maxf(Sim.height_at(x, z), Sim.roads.bridge_floor(x, z, y) if Sim.roads != null else -INF),
		Obstacles.floor_under(x, z, y + slack))

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0 and not landed:
		queue_free()
		return
	vel.y -= 9.81 * delta
	vel -= vel * minf(vel.length() * 0.0016 * delta, 0.5)
	spin *= 1.0 - 0.12 * delta
	var was: Vector3 = global_position
	var to: Vector3 = was + vel * delta
	# the side of a building: off it
	if vel.length_squared() > 4.0:
		var t: float = Obstacles.segment(was, to)
		if t < 1.0 and Obstacles.seg_id >= 0:
			var n: Vector3 = Obstacles.normal_at(Obstacles.seg_id, was.lerp(to, t))
			var into: float = vel.dot(n)
			if absf(n.y) < 0.5 and into < 0.0:
				_thump(-into)
				vel = (vel - n * into * 1.2) * 0.8
				to = was.lerp(to, maxf(t - 0.05, 0.0)) + n * 0.05
	var b: Basis = global_transform.basis
	var w: float = spin.length()
	if w > 1e-4:
		b = (Basis(spin / w, w * delta) * b).orthonormalized()
	global_transform = Transform3D(b, to)
	var sea: float = Sim.sea_at(to.x, to.z)
	if to.y < sea and sea > Sim.height_at(to.x, to.z) + 0.5:
		_sink(delta, sea)
		return
	_ground(delta)

## Into the sea: a splash, and down.
func _sink(delta: float, sea: float) -> void:
	if _wet_t == 0.0:
		_no_trail()
		if vel.length() > 6.0:
			Effects.splash(get_tree().current_scene, Vector3(global_position.x, sea, global_position.z),
				clampf(reach * 0.5, 1.0, 6.0))
	_wet_t += delta
	vel *= maxf(1.0 - 3.0 * delta, 0.0)
	vel.y += 6.5 * delta
	spin *= maxf(1.0 - 2.0 * delta, 0.0)
	if _wet_t > 12.0:
		queue_free()

func _ground(delta: float) -> void:
	var at: Vector3 = global_position
	var slack: float = maxf(-vel.y * delta, 0.0) + 0.5
	# well up in the air: one question asked, not one a corner
	if at.y - _floor(at.x, at.z, at.y, slack) > reach + 6.0:
		return
	var b: Basis = global_transform.basis
	var touching := false
	var deep := 0.0
	var deep_n := Vector3.UP
	var hits: Array = []
	for p in pts:
		var r: Vector3 = b * p
		var q: Vector3 = at + r
		var g: float = _floor(q.x, q.z, maxf(q.y, at.y) if q.y < Sim.height_at(q.x, q.z) else q.y, slack)
		var pen: float = g - q.y
		if pen < -0.02:
			continue
		var n: Vector3 = Sim.normal_at(q.x, q.z) if g <= Sim.height_at(q.x, q.z) + 0.01 else Vector3.UP
		hits.append([r, n])
		touching = true
		if pen > deep:
			deep = pen
			deep_n = n
	var hard := 0.0
	for turn in 3:
		for h in hits:
			var r: Vector3 = h[0]
			var n: Vector3 = h[1]
			var v: Vector3 = vel + spin.cross(r)
			var vn: float = v.dot(n)
			if vn >= 0.0:
				continue
			hard = maxf(hard, -vn)
			var j: float = -vn * (1.12 if vn < -3.0 else 1.0) / _give(b, r, n)
			_push(b, r, n * j)
			# and it drags where it touches
			v = vel + spin.cross(r)
			var slip: Vector3 = v - n * v.dot(n)
			var sl: float = slip.length()
			if sl > 0.01:
				var d: Vector3 = slip / sl
				_push(b, r, -d * minf(GRIP * j, sl / _give(b, r, d)))
	if deep > 0.02:
		global_position += deep_n * minf((deep - 0.02) * 0.5, 1.5)
	if not touching:
		_quiet = 0.0
		return
	_thump(hard)
	if not landed:
		landed = true
		_no_trail()
		if smoking:
			Effects.SMOKE.rise(get_tree().current_scene, Vector3.ZERO, clampf(reach / 7.0, 0.5, 1.6), 100.0, self, false)
	_touch_t += delta
	spin *= maxf(1.0 - 1.5 * delta, 0.0)
	_quiet = _quiet + delta if vel.length() < 0.4 and spin.length() * reach < 0.6 else 0.0
	if _quiet > 0.4 or _touch_t > 15.0:
		_rest()

## How readily it gives at `r` pushed along `n`.
func _give(b: Basis, r: Vector3, n: Vector3) -> float:
	return 1.0 + n.dot(_turned(b, r.cross(n)).cross(r))

func _turned(b: Basis, l: Vector3) -> Vector3:
	return b * ((b.transposed() * l) * _inv)

func _push(b: Basis, r: Vector3, j: Vector3) -> void:
	vel += j
	spin += _turned(b, r.cross(j))

var _thump_t := 0

func _thump(v: float) -> void:
	var now: int = Time.get_ticks_msec()
	if v < 4.0 or now - _thump_t < 250:
		return
	_thump_t = now
	Effects.dust(get_tree().current_scene, global_position - Vector3(0.0, size.y * 0.4, 0.0), clampf(reach * 0.6, 1.0, 6.0))
	Sfx.play_at(get_tree().current_scene, "thump", global_position, clampf(-14.0 + v * 0.4 + reach * 0.5, -14.0, 2.0),
		clampf(1.6 - reach * 0.06, 0.6, 1.5))

## Down and still: nothing more is asked of it but whether what it is lying on
## is still there.
func _rest() -> void:
	resting = true
	vel = Vector3.ZERO
	spin = Vector3.ZERO
	set_physics_process(false)
	down.erase(self)
	down.append(self)
	if down.size() > MOST:
		var old: Node = down.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	_look_under(180.0 if reach > 3.0 else 70.0, _under())

func _under() -> float:
	return _floor(global_position.x, global_position.z, global_position.y, 0.5)

func _look_under(left: float, lay: float) -> void:
	await get_tree().create_timer(1.5, false).timeout
	if not is_inside_tree() or not resting:
		return
	if left <= 0.0:
		queue_free()
	elif _under() < lay - 0.4:
		resting = false
		_quiet = 0.0
		_touch_t = 0.0
		set_physics_process(true)
	else:
		_look_under(left - 1.5, lay)
