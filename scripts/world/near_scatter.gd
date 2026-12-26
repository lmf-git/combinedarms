class_name NearScatter
extends Node
## The trees and rocks close round the man on foot, or the vehicle he is
## driving, made solid: a trunk he cannot walk or drive through and a round
## stops in, a rock that is in the way. They were only drawn -- the woods of
## `Undergrowth` and the world's own scatter (`Scenery._scatter_nature`) are a
## few hundred thousand of them, and none was ever in the field (`Obstacles`):
## a man walked through an oak and a car drove through a boulder.
##
## Only those near him, and only while they are: there are far too many to
## put them all in the field, and nobody else needs them. A box is kept for
## each within `REACH`, and when he has gone on it is moved to the next tree
## rather than a new one made -- the field does not grow as he travels. Bushes
## are left soft, as they were: walked and driven through.

static var _ours: Dictionary = {}
## Entry -> [kind, where it stands]: what a swing of the axe (`Gathering`)
## is put into.
static var _kinds: Dictionary = {}

## Whether entry `id` is one of these: what `Undergrowth` laying out a tile
## again is not to take for something built where the tree is.
static func owns(id: int) -> bool:
	return _ours.has(id)

const REACH := 70.0
## Let go a little further out than taken, so one at the edge is not taken
## and let go every look.
const LET_GO := 90.0
const EVERY := 0.25

## [x, z] to a tenth of a metre -> the entry standing there.
var _live: Dictionary = {}
var _free: PackedInt32Array = PackedInt32Array()
var _gen := -1
var _t := 0.0
## Where he was at the last look, how long ago that was, and what of it is still to be gone through: a tile
## of the woods a tick, and the world's own scatter. It was all of it in one, four times a second,
## whether he had moved or not: up to four thousandths of a second of whichever frame it fell in.
var _at := Vector3.INF
var _since := 0.0
var _todo: Array = []
const MOVED := 2.5
const ANYWAY := 1.5
## For the tests: how many are standing, and how many entries were ever made.
var made := 0

func _physics_process(delta: float) -> void:
	_t -= delta
	_since += delta
	if not _todo.is_empty() and Obstacles.generation == _gen:
		_step()
		return
	if _t > 0.0:
		return
	_t = EVERY
	if Obstacles.generation != _gen:
		# the field was cleared under us: what we had is gone with it
		_gen = Obstacles.generation
		_live.clear()
		_free = PackedInt32Array()
		_ours.clear()
		_at = Vector3.INF
	var c: Variant = _centre()
	if c != null and (_since > ANYWAY or (c as Vector3).distance_squared_to(_at) > MOVED * MOVED):
		_look(c as Vector3)

## Where he is: on foot, or driving. In the air nothing is near enough.
func _centre() -> Variant:
	var w: Node = get_parent()
	if w == null:
		return null
	if bool(w.get("on_foot")):
		# untyped first: a freed node put in a typed var is an error, not a null
		var wk: Variant = w.get("walker")
		if is_instance_valid(wk) and (wk as Node3D).get("frame") == null:
			return (wk as Node3D).global_position
		return null
	var t: Variant = w.get("tank")
	if is_instance_valid(t) and (t as Node3D).get("hold") == null:
		return (t as Node3D).global_position
	return null

## All of it at once.
func refresh(c: Vector3) -> void:
	_look(c)
	while not _todo.is_empty():
		_step()

func _look(c: Vector3) -> void:
	_at = c
	_since = 0.0
	_todo = [null]
	var ug: Undergrowth = Undergrowth.current
	if ug != null and is_instance_valid(ug):
		for key: Variant in ug._tiles:
			var t: Dictionary = ug._tiles[key]
			if not t.has("kinds"):
				continue
			var lo: Vector2 = t["lo"]
			var hi: Vector2 = t["hi"]
			if c.x > lo.x - REACH and c.x < hi.x + REACH and c.z > lo.y - REACH and c.z < hi.y + REACH:
				_todo.append(t["kinds"])
	# let go of what he has left behind
	for key in _live.keys():
		var at: Vector2 = Vector2(float((key as Vector2i).x), float((key as Vector2i).y)) * 0.1
		if at.distance_to(Vector2(c.x, c.z)) < LET_GO:
			continue
		var id: int = _live[key]
		Obstacles.remove(id)
		_free.append(id)
		_kinds.erase(id)
		_live.erase(key)

## The next of it, and what he has come to in it taken.
func _step() -> void:
	var c: Vector3 = _at
	var want: Dictionary = {}
	var kinds: Variant = _todo.pop_back()
	if kinds == null:
		_gather_scenery(c, want)
	else:
		_gather_undergrowth(c, kinds as Array, want)
	for key in want:
		if _live.has(key):
			continue
		var d: Array = want[key]
		var kind: String = d[0]
		var p: Vector3 = d[1]
		var sc: float = d[2]
		var sy: float = d[3]
		var hx: float
		var h: float
		if kind == "rock":
			hx = 1.5 * sc
			h = 2.0 * sy
		else:
			# the trunk: a box inside the round of it, up to the crown
			hx = (0.42 if kind == "tree" else 0.34) * sc * 0.85
			h = (4.2 if kind == "tree" else 5.0) * sy
		var id: int
		if _free.is_empty():
			id = Obstacles.add_box(p, hx, h, hx)
			made += 1
		else:
			id = _free[_free.size() - 1]
			_free.remove_at(_free.size() - 1)
			Obstacles.move_box(id, p, hx, h, hx)
		_ours[id] = true
		_kinds[id] = [kind, p]
		_live[key] = id

func standing() -> int:
	return _live.size()

static func _key(x: float, z: float) -> Vector2i:
	return Vector2i(roundi(x * 10.0), roundi(z * 10.0))

## What there is of one tile of the woods (its `kinds`) round `c`.
func _gather_undergrowth(c: Vector3, kinds: Array, want: Dictionary) -> void:
	for kb: Array in kinds:
		var kind: String = kb[0]
		if kind == "bush":
			continue
		var buf: PackedFloat32Array = kb[1]
		for r in range(0, buf.size(), 12):
			var x: float = buf[r + 3]
			if absf(x - c.x) > REACH:
				continue
			var z: float = buf[r + 11]
			if absf(z - c.z) > REACH or Vector2(x - c.x, z - c.z).length() > REACH:
				continue
			var sc: float = Vector3(buf[r], buf[r + 4], buf[r + 8]).length()
			var sy: float = Vector3(buf[r + 1], buf[r + 5], buf[r + 9]).length()
			# a stone a car rolls over is not in the way of anything
			if kind == "rock" and 2.0 * sy < 0.7:
				continue
			want[_key(x, z)] = [kind, Vector3(x, buf[r + 7], z), sc, sy]

func _gather_scenery(c: Vector3, want: Dictionary) -> void:
	var sc_node: Scenery = Scenery.current
	if sc_node == null or not is_instance_valid(sc_node):
		return
	var moved: bool = Sim.off_boot_chart()
	var cb: Vector3 = Sim.world_to_boot(c) if moved else c
	for mmi in sc_node._nature_near(cb, REACH):
		var kind: String = String((mmi as Node).name).split("_")[0]
		if kind == "bush":
			continue
		var idx: Dictionary = sc_node._nature_idx[mmi]
		var xs: Array = sc_node._nature_xf[mmi]
		var n: int = ceili(REACH / Scenery.NATURE_CELL)
		var cx: int = floori(cb.x / Scenery.NATURE_CELL)
		var cz: int = floori(cb.z / Scenery.NATURE_CELL)
		for j in range(cz - n, cz + n + 1):
			for i in range(cx - n, cx + n + 1):
				var list: Variant = idx.get(Vector2i(i, j))
				if list == null:
					continue
				for ii in (list as PackedInt32Array):
					var t: Transform3D = xs[ii]
					var sx: float = t.basis.x.length()
					if sx < 0.01:
						continue          # dug out by a crater
					var o: Vector3 = Sim.boot_to_world(t.origin) if moved else t.origin
					if Vector2(o.x - c.x, o.z - c.z).length() > REACH:
						continue
					var sy: float = t.basis.y.length()
					if kind == "rock" and 2.0 * sy < 0.7:
						continue
					want[_key(o.x, o.z)] = [kind, o, sx, sy]
