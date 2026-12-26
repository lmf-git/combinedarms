class_name Crags
extends Node3D
## Rock that stands up out of the ground: cliff bands along the steep slopes,
## a mass on a mass up the mountainside, outcrops on the high bare ground,
## boulders out on the rocky plains. The ground is a height field and cannot
## overhang, so a cliff is drawn as rock stood on it, broken rock, as the
## country's rocks are (`NatureMeshes.crag_mesh`).
##
## And it comes apart as a building does. A blast wears a mass down by how
## near and how big; when it is gone it breaks into lumps that lie where they
## fell (`FallenRubble`, in rock), and whatever was stood on it -- the mass
## above it on the cliff -- has nothing under it and comes down after it,
## onto the slope below. A pick at it (`Gathering`) takes stone a blow at a
## time.
##
## Where every mass stands comes from where it is, alone: a tile of the
## country laid out from its own seed is the same on every machine, whenever
## it is laid out. What has been done to them is kept by name (`_hp`), so a
## mass knocked down while nobody was near it is down when somebody comes,
## and every machine, replaying the same blasts (`Effects.explosion`), keeps
## the same.

static var current: Crags = null

const TILE := 160.0
## Laid out and drawn this far from the eye; solid this near.
const VIEW := 1500.0
const SOLID := 320.0
const VARIANTS := 4

## Mass name -> the health it has left (absent: whole). Below zero: gone.
static var _hp: Dictionary = {}
## Tile key -> its masses (`_lay_out`), kept once worked out.
static var _plans: Dictionary = {}
## Every box a crag is solid with: not something built where the next tile's
## rocks would go.
static var _ours: Dictionary = {}

## Tile key -> {"node", "mms": {variant -> its MultiMeshInstance3D}, "boxes":
## {mass name -> id}}
var _tiles: Dictionary = {}
## The tiles in view not laid out yet, the nearest last.
var _due: Array = []
var _rubble: FallenRubble = null
var _t := 0.0
var _gen := -1
## Where the eye was when it last looked round (in the boot frame). With it still there, near enough,
## there is nothing out there that was not there before: near three hundred tiles were gone through
## five times a second for a man stood still in a town.
var _looked := Vector3.INF
const MOVED := 6.0

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null
	for k in _tiles.keys():
		_drop(k)

## Everything mended for a new match: every rock whole again.
static func mend() -> void:
	_hp.clear()
	if current != null and is_instance_valid(current):
		for k in current._tiles.keys():
			current._drop(k)
		current._looked = Vector3.INF
		if is_instance_valid(current._rubble):
			current._rubble.queue_free()
		current._rubble = null

# ------------------------------------------------------------ laying out
## A tile's masses: [name, foot (boot frame), size (across, up, along), yaw,
## variant, full health, what it stands on (name, or "")].
static func plan(tx: int, tz: int) -> Array:
	var key := Vector2i(tx, tz)
	if _plans.has(key):
		return _plans[key]
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(tx * 92821 + 7, tz * 68917 + 3))
	var x0: float = float(tx) * TILE
	var z0: float = float(tz) * TILE
	var n := 7
	# where each would stand, and the ground round each 120 m off, asked
	# for all at once
	var pts := PackedVector2Array()
	var wps: Array = []
	var rolls: Array = []
	for j in n:
		for i in n:
			var bx: float = x0 + (float(i) + rng.randf()) * TILE / n
			var bz: float = z0 + (float(j) + rng.randf()) * TILE / n
			var w := Sim.boot_to_world(Vector3(bx, 0, bz))
			wps.append(w)
			rolls.append([rng.randf(), rng.randf(), rng.randf(), rng.randi() % VARIANTS])
			pts.append(Vector2(w.x, w.z))
			for k in 6:
				var a: float = TAU * float(k) / 6.0
				pts.append(Vector2(w.x + cos(a) * 120.0, w.z + sin(a) * 120.0))
	var hs: PackedFloat32Array = Sim.native.grounds_at(pts, Sim.G_ALL)
	for si in wps.size():
		var w: Vector3 = wps[si]
		var roll: float = rolls[si][0]
		# most of it is nothing, and is not asked anything more about
		if roll >= 0.14:
			continue
		var sz_r: float = rolls[si][1]
		var yaw_r: float = rolls[si][2]
		var v: int = rolls[si][3]
		var y: float = hs[si * 7]
		if y < 2.0:
			continue
		var ring := 0.0
		for k in 6:
			ring += hs[si * 7 + 1 + k]
		var prom: float = y - ring / 6.0
		# only what stands up, or is rough, goes on
		if prom < 1.5 and roll > 0.04:
			continue
		var nrm: Vector3 = Sim.normal_at(w.x, w.z)
		var slope: float = 1.0 - nrm.y
		var size := Vector3.ZERO
		var stack := 0
		if slope > 0.05 or prom > 4.0:
			# a cliff band: broad across the slope, and steeper, stacked
			size = Vector3(lerpf(10.0, 22.0, sz_r), lerpf(7.0, 16.0, rng.randf()), lerpf(6.0, 11.0, rng.randf()))
			stack = 2 if (slope > 0.12 or prom > 8.0) else 1
		elif roll < 0.06:
			var kind: String = Sim.biomes.kind(w.x, w.z, y, slope)
			if slope > 0.012 or prom > 2.0 or kind == "rock" or kind == "snow":
				size = Vector3(lerpf(4.0, 10.0, sz_r), lerpf(3.0, 8.0, rng.randf()), lerpf(4.0, 9.0, rng.randf()))
			elif (kind == "steppe" or kind == "grass") and roll < 0.035:
				size = Vector3.ONE * lerpf(1.6, 4.2, sz_r) * Vector3(1.0, 0.7, 0.9)
		if size == Vector3.ZERO or not _clear_at(w, maxf(size.x, size.z) * 0.6 + 6.0):
			continue
		var down := Vector3(nrm.x, 0.0, nrm.z)
		var yaw: float = atan2(down.x, down.z) if down.length() > 0.01 else yaw_r * TAU
		# sunk into the slope: its foot at the low side of where it stands
		var foot_y: float = _low_ground(w, size, yaw) - 0.6
		var foot := Sim.world_to_boot(Vector3(w.x, foot_y, w.z))
		var mname := "%d:%d:%d" % [tx, tz, out.size()]
		out.append([mname, foot, size, yaw + (yaw_r - 0.5) * 0.4, v, _full(size), ""])
		# the next up the slope, standing on this one's top
		var under: String = mname
		var at: Vector3 = foot
		var sz: Vector3 = size
		for k in stack:
			var up_slope := Vector3(-down.x, 0.0, -down.z).normalized()
			var nsz := Vector3(sz.x * rng.randf_range(0.6, 0.9), sz.y * rng.randf_range(0.6, 0.9),
				sz.z * rng.randf_range(0.7, 1.0))
			# down into the top of the one under it: no daylight between
			var nat: Vector3 = at + up_slope * sz.z * 0.3 + Vector3(0, sz.y * 0.62, 0)
			var nm := "%d:%d:%d" % [tx, tz, out.size()]
			out.append([nm, nat, nsz, yaw + rng.randf_range(-0.25, 0.25), (v + k + 1) % VARIANTS, _full(nsz), under])
			under = nm
			at = nat
			sz = nsz
	_plans[key] = out
	return out

## How far the ground at `w` stands over the ground round it, 120 m off:
## a crest or a knoll, where the rock shows through.
static func prominence(w: Vector3) -> float:
	var y: float = Sim.height_at(w.x, w.z)
	var s := 0.0
	for k in 6:
		var a: float = TAU * float(k) / 6.0
		s += Sim.height_at(w.x + cos(a) * 120.0, w.z + sin(a) * 120.0)
	return y - s / 6.0

static func _full(size: Vector3) -> float:
	return clampf(size.x * size.y * size.z * 0.5, 30.0, 3000.0)

static func _low_ground(w: Vector3, size: Vector3, yaw: float) -> float:
	var b := Basis(Vector3.UP, yaw)
	var lo := INF
	for u in [-0.45, 0.45]:
		for v in [-0.45, 0.45]:
			var q: Vector3 = w + b * Vector3(size.x * float(u), 0, size.z * float(v))
			lo = minf(lo, Sim.height_at(q.x, q.z))
	return lo

## Off every airfield -- the ground it is levelled over, and the approach off
## each end -- and out of every town: asked of the places themselves, not of
## what happens to be standing in them. A runway has no box, and a street none.
static func _off_places(w: Vector3, r: float) -> bool:
	for fd in Sim.fields:
		var l: Vector2 = Sim.field_local(fd, w.x, w.z)
		if absf(l.x) < 950.0 + r and absf(l.y) < 2600.0 + r:
			return false
		if absf(l.x) < 260.0 + r and absf(l.y) < 5200.0 + r:
			return false
	if Scenery.current != null and is_instance_valid(Scenery.current):
		var b: Vector3 = Sim.world_to_boot(w)
		for s in Scenery.current.sites:
			if Vector2(b.x, b.z).distance_to(s["c"] as Vector2) < float(s["r"]) * 1.15 + r:
				return false
		if Scenery.current.wayside.bare(Vector2(b.x, b.z), r):
			return false
	return true

## Nothing built there, and no road through it.
static func _clear_at(w: Vector3, r: float) -> bool:
	if not _off_places(w, r):
		return false
	for id in Obstacles.ids_in(Vector2(w.x - r, w.z - r), Vector2(w.x + r, w.z + r)):
		# what the town built, standing or knocked down since: the same answer
		# whenever and wherever the tile is laid out
		if Obstacles.height_of(id) > 1.0 and not NearScatter.owns(id) and not _ours.has(id) \
				and not FallenRubble.owns(id):
			return false
	return Sim.roads.road_distance(w.x, w.z, r + 9.0) >= r + 8.0

## Whether none of the country's rock stands in the way from `a` to `b`. A mass has its box only
## while somebody is near it (`SOLID`), so whoever looks further than that finds nothing there in
## the obstacle field and has to ask the country itself: the firing range laid its boards out
## over open ground, the rocks came up round it as he walked to the line, and the board at four
## hundred metres stood behind one of them.
static func clear(a: Vector3, b: Vector3) -> bool:
	var p: Vector3 = Sim.world_to_boot(a)
	var q: Vector3 = Sim.world_to_boot(b)
	# (a mass stands out over the edge of the tile it is counted in)
	const OVER := 24.0
	for tz in range(floori((minf(p.z, q.z) - OVER) / TILE), floori((maxf(p.z, q.z) + OVER) / TILE) + 1):
		for tx in range(floori((minf(p.x, q.x) - OVER) / TILE), floori((maxf(p.x, q.x) + OVER) / TILE) + 1):
			var mid := Vector2((float(tx) + 0.5) * TILE, (float(tz) + 0.5) * TILE)
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(mid, Vector2(p.x, p.z), Vector2(q.x, q.z))
			if near.distance_to(mid) > TILE * 0.71 + OVER:
				continue
			for m: Array in plan(tx, tz):
				if float(_hp.get(m[0], float(m[5]))) <= 0.0:
					continue
				var sz: Vector3 = m[2]
				var foot: Vector3 = m[1]
				# as it is made solid (`_solid`), and a little over for the rough of it
				var box := AABB(Vector3(-sz.x * 0.45, 0.0, -sz.z * 0.45), Vector3(sz.x * 0.9, sz.y, sz.z * 0.9))
				var into := Basis(Vector3.UP, -float(m[3]))
				if box.intersects_segment(into * (p - foot), into * (q - foot)) != null:
					return false
	return true

# ------------------------------------------------------------ drawing
func _physics_process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		_look_round()
	# One a step. Six at once, five times a second, was fifty milliseconds of
	# one frame and nothing of the twenty-three after it.
	if not _due.is_empty():
		var key: Vector2i = _due.pop_back()
		_tiles[key] = {"node": null, "mms": {}, "boxes": {}}
		_draw(key)
		if _looked != Vector3.INF:
			_solid(key, _is_near(key, _looked))

## Is tile `key` near enough to an eye at `eb` (the boot frame) for what stands on it to be solid?
static func _is_near(key: Vector2i, eb: Vector3) -> bool:
	return Vector2((float(key.x) + 0.5) * TILE, (float(key.y) + 0.5) * TILE).distance_to(
		Vector2(eb.x, eb.z)) < SOLID + TILE

## Which tiles there should be, from where the eye is now: what is out of view
## let go, what has come into it put down to be laid out, and what is near
## made solid.
func _look_round() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	if cam == null or Sim.altitude(eye) > 20000.0:
		_due.clear()
		_looked = Vector3.INF
		return
	if Obstacles.generation == _gen and _looked != Vector3.INF \
			and Sim.world_to_boot(eye).distance_squared_to(_looked) < MOVED * MOVED:
		return
	_due.clear()
	if Obstacles.generation != _gen:
		_gen = Obstacles.generation
		for k in _tiles.keys():
			(_tiles[k] as Dictionary)["boxes"] = {}
	var eb: Vector3 = Sim.world_to_boot(eye)
	_looked = eb
	var r: int = ceili(VIEW / TILE)
	var cx: int = floori(eb.x / TILE)
	var cz: int = floori(eb.z / TILE)
	var want := {}
	var todo: Array = []
	for j in range(cz - r, cz + r + 1):
		for i in range(cx - r, cx + r + 1):
			var mid := Vector2((float(i) + 0.5) * TILE, (float(j) + 0.5) * TILE)
			var dd: float = mid.distance_to(Vector2(eb.x, eb.z))
			if dd > VIEW:
				continue
			var key := Vector2i(i, j)
			want[key] = true
			if not _tiles.has(key):
				todo.append([dd, key])
	# the nearest first: what is in front of him before what is on the skyline
	todo.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for e in todo:
		_due.append(e[1])
	for k in _tiles.keys():
		if not want.has(k):
			_drop(k)
	# solid near, not far
	for k in _tiles:
		_solid(k, _is_near(k, eb))

func _draw(key: Vector2i) -> void:
	var t: Dictionary = _tiles[key]
	var mms: Dictionary = t["mms"]
	var lists: Array = []
	for v in VARIANTS:
		lists.append([])
	for m in plan(key.x, key.y):
		var hp: float = _hp.get(m[0], float(m[5]))
		if hp <= 0.0:
			continue
		(lists[int(m[4])] as Array).append([m, hp / float(m[5])])
	for v in VARIANTS:
		var l: Array = lists[v]
		# most tiles are bare, and few have one of every shape
		if not mms.has(v):
			if l.is_empty():
				continue
			mms[v] = _instances(t, key, v)
		var mmi: MultiMeshInstance3D = mms[v]
		var mm: MultiMesh = mmi.multimesh
		MeshKit.set_count(mm, l.size())
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for i in l.size():
			var m: Array = l[i][0]
			var foot: Vector3 = Sim.boot_to_world(m[1])
			var sz: Vector3 = m[2]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(m[3])) * Basis.from_scale(sz), foot))
			# knocked about: paler where the weathered face has come off
			var k: float = float(l[i][1])
			mm.set_instance_color(i, Color(1, 1, 1).lerp(Color(1.25, 1.2, 1.12), 1.0 - k))
			lo = lo.min(foot - sz)
			hi = hi.max(foot + sz)
		if l.size() > 0:
			mmi.custom_aabb = AABB(lo, hi - lo)

func _instances(t: Dictionary, key: Vector2i, v: int) -> MultiMeshInstance3D:
	if t["node"] == null:
		var n := Node3D.new()
		n.name = "Crag%d_%d" % [key.x, key.y]
		add_child(n)
		t["node"] = n
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = NatureMeshes.crag_mesh(v)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	(t["node"] as Node).add_child(mmi)
	return mmi

func _solid(key: Vector2i, yes: bool) -> void:
	var t: Dictionary = _tiles[key]
	var boxes: Dictionary = t["boxes"]
	if not yes:
		for nm in boxes:
			Obstacles.remove(int(boxes[nm]))
			_ours.erase(int(boxes[nm]))
		boxes.clear()
		return
	for m in plan(key.x, key.y):
		var alive: bool = float(_hp.get(m[0], float(m[5]))) > 0.0
		if alive and not boxes.has(m[0]):
			var foot: Vector3 = Sim.boot_to_world(m[1])
			var sz: Vector3 = m[2]
			# a little inside what is drawn: it is a rough lump, not a box
			boxes[m[0]] = Obstacles.add_box(foot, sz.x * 0.42, sz.y * 0.92, sz.z * 0.42, float(m[3]))
			_ours[int(boxes[m[0]])] = true
		elif not alive and boxes.has(m[0]):
			Obstacles.remove(int(boxes[m[0]]))
			_ours.erase(int(boxes[m[0]]))
			boxes.erase(m[0])

func _drop(key: Vector2i) -> void:
	if not _tiles.has(key):
		return
	_solid(key, false)
	var n: Variant = _tiles[key]["node"]
	if is_instance_valid(n):
		(n as Node).queue_free()
	_tiles.erase(key)

# ------------------------------------------------------------ damage
## A blast of reach `r` at `pos` (world): on every machine alike.
static func blast_all(pos: Vector3, r: float) -> void:
	if current != null and is_instance_valid(current):
		current.blast(pos, r)

func blast(pos: Vector3, r: float) -> void:
	var big: float = pow(maxf(r, 1.0) / 7.0, 2.0)
	var reach: float = r + 2.0
	for m in _near(pos, reach + 30.0):
		var d: float = _dist(m, pos)
		if d > reach:
			continue
		hurt(m, 90.0 * big * (1.0 - d / reach), pos)

## Take `amount` off mass `m` ([name, ...] as `plan` gives); if that is the
## last of it, it breaks up and what stood on it comes down. Returns whether
## it went.
func hurt(m: Array, amount: float, from: Vector3) -> bool:
	var nm: String = m[0]
	var hp: float = _hp.get(nm, float(m[5]))
	if hp <= 0.0:
		return false
	hp -= amount
	_hp[nm] = hp
	var key: Vector2i = _key_of(nm)
	if hp > 0.0:
		if _tiles.has(key):
			_draw(key)
		return false
	# what stood on it has nothing under it now, and what stood on that
	var falls: Array = []
	var gone := {nm: true}
	var more := true
	while more:
		more = false
		for t in _plans.get(key, []):
			if gone.has(String(t[6])) and not gone.has(String(t[0])) \
					and float(_hp.get(t[0], float(t[5]))) > 0.0:
				_hp[t[0]] = -1.0
				gone[String(t[0])] = true
				falls.append(t)
				more = true
	# out of the field first, so what it breaks into lies on the ground
	# and not on its own ghost
	if _tiles.has(key):
		_draw(key)
		_solid(key, true)
	_break(m, from)
	for t in falls:
		_break(t, from, true)
	return true

## A mass in lumps: lying round where it stood, the ones off a mass that fell
## from up the cliff thrown down the slope from it.
func _break(m: Array, from: Vector3, fell := false) -> void:
	var world: Node = get_tree().current_scene if is_inside_tree() else null
	if world == null:
		return
	if not is_instance_valid(_rubble):
		_rubble = FallenRubble.make(self, null)
		_rubble.rock = true
	var foot: Vector3 = Sim.boot_to_world(m[1])
	var sz: Vector3 = m[2]
	var yaw: float = m[3]
	var nrm: Vector3 = Sim.normal_at(foot.x, foot.z)
	var down := Vector3(nrm.x, 0.0, nrm.z)
	down = down.normalized() if down.length() > 0.01 else (foot - from).normalized()
	# broken where it stood, into lumps that fill the shape of it, each thrown
	# away from the blast and out from the middle. The same on every machine:
	# from its own name. (By a hash a lump, the hashes of "..1" and "..2" are
	# next to each other, and every lump of it came down in one place, in a
	# stack.)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(m[0]) + " broken")
	var turn := Basis(Vector3.UP, yaw)
	var edge: float = maxf(pow(sz.x * sz.y * sz.z / 14.0, 1.0 / 3.0), 1.0)
	var nx: int = clampi(roundi(sz.x / edge), 1, 5)
	var ny: int = clampi(roundi(sz.y / edge), 1, 3)
	var nz: int = clampi(roundi(sz.z / edge), 1, 4)
	var cell := Vector3(sz.x / nx, sz.y / ny, sz.z / nz)
	var core: Vector3 = foot + Vector3(0, sz.y * 0.4, 0)
	for iy in ny:
		for ix in nx:
			for iz in nz:
				var local := Vector3((ix + 0.5) * cell.x - sz.x * 0.5, (iy + 0.5) * cell.y, (iz + 0.5) * cell.z - sz.z * 0.5)
				local += Vector3(rng.randf_range(-0.15, 0.15), 0.0, rng.randf_range(-0.15, 0.15)) * cell
				var at: Vector3 = foot + turn * (local * 0.85)
				var ps := Vector3(cell.x * rng.randf_range(0.55, 0.95), cell.y * rng.randf_range(0.55, 0.9), cell.z * rng.randf_range(0.55, 0.95))
				var out_v: Vector3 = at - core
				var blown: Vector3 = at - from
				var v: Vector3 = out_v.normalized() * rng.randf_range(0.5, 1.8)
				if fell:
					v += down * rng.randf_range(1.5, 3.5)
				else:
					v += blown.normalized() * rng.randf_range(1.0, 4.0) + Vector3(0, rng.randf_range(0.5, 3.0), 0) + down * 1.0
				var spin := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.5), rng.randf_range(-1, 1)) * 2.5
				_rubble.throw_lump(at, ps, Quaternion(turn * Basis(Vector3.UP, rng.randf_range(-0.5, 0.5))), v, spin,
					rng.randi() % FallenRubble.SHAPES, Color(0.42, 0.40, 0.37))
	Effects.wake_near(foot, maxf(sz.x, sz.z) + 6.0)
	CollapseDust.burst(world, Transform3D(Basis(Vector3.UP, yaw), foot), Vector2(sz.x, sz.z) * 0.5,
		0.0, sz.y * 1.2, clampf(sz.y / 12.0, 0.3, 1.0), down * 4.0)
	Sfx.play_at(world, "thump", foot + Vector3(0, sz.y * 0.5, 0), 4.0 + sz.y * 0.3,
		randf_range(0.4, 0.6), 1500.0)

static func _key_of(nm: String) -> Vector2i:
	var p: PackedStringArray = nm.split(":")
	return Vector2i(int(p[0]), int(p[1]))

## The masses within `r` of `pos` (world), whole ones only.
func _near(pos: Vector3, r: float) -> Array:
	var out: Array = []
	var b: Vector3 = Sim.world_to_boot(pos)
	for tz in range(floori((b.z - r) / TILE), floori((b.z + r) / TILE) + 1):
		for tx in range(floori((b.x - r) / TILE), floori((b.x + r) / TILE) + 1):
			for m in plan(tx, tz):
				if float(_hp.get(m[0], float(m[5]))) <= 0.0:
					continue
				var f: Vector3 = m[1]
				if Vector2(f.x - b.x, f.z - b.z).length() < r + maxf((m[2] as Vector3).x, (m[2] as Vector3).z):
					out.append(m)
	return out

## How far `pos` (world) is from a mass's box.
static func _dist(m: Array, pos: Vector3) -> float:
	var foot: Vector3 = Sim.boot_to_world(m[1])
	var sz: Vector3 = m[2]
	var lp: Vector3 = Basis(Vector3.UP, float(m[3])).inverse() * (pos - foot)
	var q := Vector3(clampf(lp.x, -sz.x * 0.5, sz.x * 0.5), clampf(lp.y, 0.0, sz.y),
		clampf(lp.z, -sz.z * 0.5, sz.z * 0.5))
	return lp.distance_to(q)

## The mass whose face `p` (world) is at or in, within `reach`: for a pick.
func mass_at(p: Vector3, reach: float) -> Array:
	var best: Array = []
	var bd: float = reach
	for m in _near(p, reach + 2.0):
		var d: float = _dist(m, p)
		if d <= bd:
			bd = d
			best = m
	return best
