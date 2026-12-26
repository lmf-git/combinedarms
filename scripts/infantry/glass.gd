class_name Glass
extends RefCounted
## Every pane of glass standing in a town: the shop fronts, the windows
## upstairs and those of the cars at the kerb. A round through one breaks it
## and goes on; a blast breaks every one near it.
##
## They were one list, and every round in the air was tried against the whole
## of it every step -- a couple of thousand panes in a built-up street, for a
## round that passes two or three. In a street fight that was nine
## milliseconds of every frame and very nearly all of every slow one. Each is
## filed now under the cubes of air it stands in, and a round looks only in
## the ones it has just flown through.
##
## They are filed by the numbers of the chart they were put up in. The chart
## never moves under a town that is standing -- its set is taken down first
## (`ChartFollow.rechart`) -- so nothing here has to be carried.

## What is kept of a pane: its node, its middle, the way it faces, the way
## along it, half its width and half its height, and which way is up it (not
## straight up, on a windscreen). All of it in the world.
enum { NODE, MID, FACE, ALONG, HALF_W, HALF_H, UP }

## How big a cube of air is: about what a rifle round flies in a step.
const CELL := 8.0
## How many panes of one blast throw their shards and are heard. A street of
## cars has a great many in it: the nearest do, and the rest just go.
const LOUD := 16

static var _panes: Dictionary = {}       # number -> what is kept of it
static var _cells: Dictionary = {}       # Vector3i -> PackedInt32Array of numbers
static var _next := 1

# ---------------------------------------------------------------- putting up
## A window: a pane of its own on `parent`, which stands at `frame`, with its
## middle at `mid` and its width along `along` (x or z), both in that frame.
static func window(parent: Node3D, frame: Transform3D, mid: Vector3, along: Vector3,
		half_w: float, half_h: float, office: bool) -> void:
	var is_x: bool = absf(along.x) > 0.5
	var g: MeshInstance3D = pane(parent, mid, is_x, half_w, half_h, office)
	var face := Vector3(0, 0, 1) if is_x else Vector3(1, 0, 0)
	# (it is set in what is round it: `look_to`)
	Obstacles.tell()
	put_up(g, frame * mid, (frame.basis * face).normalized(), (frame.basis * along).normalized(),
		half_w, half_h, Vector3.UP, true)

## The pane alone, about `mid` of `on`, across x or z: glass to look at, and nothing a round can
## find until it is `put_up`. A door's, which moves (`Door._glaze`).
static func pane(on: Node3D, mid: Vector3, is_x: bool, half_w: float, half_h: float, office: bool) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	g.name = "Pane"
	g.mesh = _window_mesh(is_x, half_w * 2.0, half_h * 2.0)
	g.material_override = material(office)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(g)
	g.position = mid
	return g

## `g` is glass, standing as given: see the enum. All in the world.
static func put_up(g: Node3D, mid: Vector3, face: Vector3, along: Vector3, half_w: float,
		half_h: float, up := Vector3.UP, in_wall := false) -> void:
	var id: int = _next
	_next += 1
	var p: Array = [g, mid, face, along, half_w, half_h, up]
	_panes[id] = p
	g.set_meta(&"glass", id)
	for key in _cubes_of(p):
		var ids: PackedInt32Array = _cells.get(key, PackedInt32Array())
		ids.append(id)
		_cells[key] = ids
	Sim.native.air_pane(id, mid, face, along, up, half_w, half_h, in_wall)

## The windows of a town come in a handful of sizes: one mesh for each, not
## one for every window, so a street of them is drawn together.
static var _window_meshes: Dictionary = {}

static func _window_mesh(is_x: bool, w: float, h: float) -> BoxMesh:
	var cm := Vector3i(roundi(w * 100.0), roundi(h * 100.0), int(is_x))
	if not _window_meshes.has(cm):
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, 0.02) if is_x else Vector3(0.02, h, w)
		_window_meshes[cm] = bm
	return _window_meshes[cm]

static var _clear: StandardMaterial3D = null
static var _tinted: StandardMaterial3D = null

## What the windows are glazed with: an office block's is tinted, as it is
## drawn from far off.
static func material(office := false) -> StandardMaterial3D:
	if _clear == null:
		_clear = MeshKit.mat(Color(0.55, 0.68, 0.74, 0.32), 0.05, 0.6)
		_tinted = MeshKit.mat(Color(0.09, 0.12, 0.15, 0.62), 0.08, 0.2)
		for m in [_clear, _tinted]:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _tinted if office else _clear

# ------------------------------------------------------------------ breaking
## A round has flown from `a` to `b`: any pane it went through breaks.
static func hit(a: Vector3, b: Vector3) -> void:
	if _cells.is_empty():
		return
	var through: Array[int] = []
	# a cube's length at a time: a long flight looks along its own line, not
	# in the whole of the box it is the diagonal of
	var n: int = maxi(ceili(a.distance_to(b) / CELL), 1)
	var p1: Vector3 = a
	for k in n:
		var p0: Vector3 = p1
		p1 = a.lerp(b, float(k + 1) / float(n))
		for key in _cubes(p0.min(p1), p0.max(p1)):
			var ids: Variant = _cells.get(key)
			if ids == null:
				continue
			for id in (ids as PackedInt32Array):
				var p: Array = _panes[id]
				var c: Vector3 = p[MID]
				var face: Vector3 = p[FACE]
				var d0: float = (a - c).dot(face)
				var d1: float = (b - c).dot(face)
				if d0 * d1 > 0.0:
					continue
				var t: float = d0 / (d0 - d1) if absf(d0 - d1) > 1e-6 else 0.0
				var q: Vector3 = a.lerp(b, t) - c
				if absf(q.dot(p[ALONG])) <= float(p[HALF_W]) and absf(q.dot(p[UP])) <= float(p[HALF_H]) \
						and not through.has(id):
					through.append(id)
	for id in through:
		CarWreck.pane_shot(_panes[id][NODE])
		_shatter(id, true)

## Everything glazed within `r` of a blast goes.
static func blast(at: Vector3, r: float) -> void:
	# In the cubes the blast reaches, or, where it reaches more of them than
	# there are with any glass in, in those.
	var reach := Vector3.ONE * r
	var side: int = ceili(2.0 * r / CELL) + 1
	var keys: Array = _cells.keys() if side * side * side > _cells.size() else _cubes(at - reach, at + reach)
	var near := {}
	for key in keys:
		for id in (_cells.get(key, PackedInt32Array()) as PackedInt32Array):
			var d: float = (_panes[id][MID] as Vector3).distance_to(at)
			if d < r:
				near[id] = d
	# nearest first; sorted as pairs, which the engine does by itself
	var order: Array = []
	for id in near:
		order.append([near[id], id])
	order.sort()
	for k in order.size():
		_shatter(order[k][1], k < LOUD)

## Pane `g` broken.
static func break_pane(g: Node) -> void:
	var id: int = g.get_meta(&"glass", 0)
	if _panes.has(id):
		_shatter(id, true)

## Every pane hung on `n` or anything under it goes: a car crushed, flattened
## or thrown about has none left in it, nor a storey whose walls have. Returns
## how many there were.
static func shatter_on(n: Node, loud := true) -> int:
	if not is_instance_valid(n):
		return 0
	var ids: Array[int] = _on(n)
	for id in ids:
		_shatter(id, loud)
	return ids.size()

## Of the windows that go with the wall round them, how many are heard and
## throw their shards.
const HEARD := 4

## Something has been done to the walls of a storey (`n`, its drawing): the
## windows that have lost any of what they were set in go with it. Blasts broke
## the glass they reached, and whatever else took a wall away -- rounds, the
## floor over it coming down, a crater under it -- left its windows standing in
## the air.
static func look_to(n: Node) -> void:
	var ids: Array[int] = _on(n)
	if ids.is_empty():
		return
	Obstacles.tell()
	var heard := 0
	for id in Sim.native.air_panes_loose(PackedInt32Array(ids)):
		_shatter(id, heard < HEARD)
		heard += 1

## The glass on `n` stays on it and goes where it goes, but is nothing a round
## can find any more: a length of building on its way down.
static func let_go(n: Node) -> void:
	for id in _on(n):
		_forget(id)

## Everything there is, each as the enum has it.
static func all() -> Array:
	return _panes.values()

## What went with the town it stood in, out of the file.
static func sweep() -> void:
	if not is_instance_valid(Sim):
		return                      # the game is closing down
	for id in _panes.keys():
		if not is_instance_valid(_panes[id][NODE]):
			_forget(id)

static func _shatter(id: int, loud: bool) -> void:
	var p: Array = _panes[id]
	_forget(id)
	if not is_instance_valid(p[NODE]):
		return
	var g: Node3D = p[NODE]
	var c: Vector3 = p[MID]
	TownSet.scar_at(c)
	if not g.is_inside_tree():
		return
	if loud:
		var world: Node = g.get_tree().current_scene
		Sfx.play_at(world, "glass", c, -4.0, randf_range(0.9, 1.15), 70.0)
		# a few shards out of the frame, both ways, glinting as they go
		for k in 6:
			var off: Vector3 = (p[ALONG] as Vector3) * randf_range(-1.0, 1.0) * float(p[HALF_W]) \
				+ (p[UP] as Vector3) * randf_range(-1.0, 1.0) * float(p[HALF_H])
			var d := shard(world, c + off, Vector3(randf_range(0.08, 0.3), randf_range(0.08, 0.35), 0.015),
				(p[FACE] as Vector3) * randf_range(-3.0, 3.0) + Vector3(randf_range(-1, 1),
				randf_range(-0.5, 1.5), randf_range(-1, 1)))
			# only what is under it: from the frame of a car's window, the top
			# of the cabin's box was "the floor" and every shard sat on the roof
			d.reach_up = -0.6
	g.queue_free()

static var _splinter: BoxMesh = null

## One splinter of glass, `size` across, thrown from `at` at `vel`. All of
## them are the one small box, stretched: a blast that puts a street's windows
## in throws a hundred in a frame, and a mesh was being built for each.
static func shard(world: Node, at: Vector3, size: Vector3, vel: Vector3) -> Effects.Debris:
	if _splinter == null:
		_splinter = BoxMesh.new()
		_splinter.size = Vector3.ONE
		_splinter.material = material()
	var mi := MeshKit.mi(_splinter, "Shard")
	mi.scale = size
	var d := Effects.Debris.new()
	d.add_child(mi)
	d.vel = vel
	d.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	d.rest_offset = 0.02
	d.life = 25.0
	world.add_child(d)
	d.global_position = at
	return d

# ---------------------------------------------------------------- the filing
static func _forget(id: int) -> void:
	var p: Array = _panes[id]
	_panes.erase(id)
	Sim.native.air_pane_gone(id)
	for key in _cubes_of(p):
		var ids: PackedInt32Array = _cells[key]
		ids.remove_at(ids.find(id))
		if ids.is_empty():
			_cells.erase(key)
		else:
			_cells[key] = ids

## The panes hung on `n` or anything under it.
static func _on(n: Node) -> Array[int]:
	var out: Array[int] = []
	for g in n.find_children("*", "MeshInstance3D", true, false):
		var id: int = g.get_meta(&"glass", 0)
		if _panes.has(id):
			out.append(id)
	return out

## The cubes a pane stands in, a little over: a round that crosses it on the
## face between two is in one of them whichever way it rounds.
static func _cubes_of(p: Array) -> Array[Vector3i]:
	var r: Vector3 = (p[ALONG] as Vector3).abs() * float(p[HALF_W]) \
		+ (p[UP] as Vector3).abs() * float(p[HALF_H]) + Vector3.ONE * 0.05
	var c: Vector3 = p[MID]
	return _cubes(c - r, c + r)

static func _cubes(lo: Vector3, hi: Vector3) -> Array[Vector3i]:
	var a := Vector3i((lo / CELL).floor())
	var b := Vector3i((hi / CELL).floor())
	var out: Array[Vector3i] = []
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				out.append(Vector3i(x, y, z))
	return out
