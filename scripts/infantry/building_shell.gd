class_name BuildingShell
extends Node3D
## A town block that can be knocked about a piece at a time.
##
## A block was one box in the obstacle field and one instance in a multimesh:
## its ground floor was opened up into rooms (`TownSet._hollow`) and the rest
## of it was solid, and a blast either brought the whole of it down or did
## nothing at all. A rocket into the fourth floor of a building left it as it
## was; so did every rocket into its front.
##
## So the walls are bays, a few metres wide, each its own box. The ground
## floor is built that way from the start; the storeys above it are built the
## first time a blast reaches the building (`ensure_upper`), and the block's
## own instance is put away. A blast takes out the bays it reaches -- a hole
## you can see into, shoot through and climb in at -- and a storey that has
## lost most of its walls comes down, and everything above it drops onto
## what is under it. The last storey down is the block down: its heap, as a
## bomb would leave it. A bomb still brings down the whole building at once.

## How wide a bay of wall is, at most.
const BAY := 3.0
## A floor (and a roof).
const SLAB := 0.3
## Share of a storey's outside wall that has to be gone for it to come down.
const GIVE := 0.6

var town: TownSet
## The block, in the field: after `ensure_upper` it is the slab of the first
## floor, which is what a bomb or the mortar wears down and takes away.
var block_id := -1
## Where the block stood when it was registered, for `Scenery`.
var block_at := Vector3.ZERO
var mat: Material
## The building's frame: at its foot (the lowest ground under it), turned with it.
var frame := Transform3D()
var half := Vector2.ONE
## [{"parts": [[size, middle, box id, alive, kind], ...], "mesh": MeshInstance3D,
##   "h": how tall}], from the ground up. Storey 0 is the ground floor. A part's
## kind is "wall" (outside, what holds the storey up), "inner" (a partition),
## "slab" (its floor) or "roof"; middles are in the building's frame.
var storeys: Array = []
var upper := false
## The stair core and lift shaft (`plan_core`), in the building's frame; empty
## for a building with no way up inside it.
var core: Dictionary = {}
## Whether the floors above can be walked: the stairs are standing.
var interior := false
## Every flight's sloping floor (`Obstacles.add_ramp`).
var _ramps: Array = []
## The lift, where there is one.
var lift: Lift = null
## Per storey: where a man can stand at a window, looking out --
## [[local spot, local outward normal], ...].
var windows: Array = []
## Per storey: its route grid, built the first time someone asks (`_grid`).
var _grids: Dictionary = {}
## The style the walls are drawn in (`Facade`).
var style := Color()
## The block's box as `TownSet` left it, to put it back that way (`restore`).
var _block_y := 0.0
var _block_h := 0.0
var _block_c := Vector3.ZERO
## The ground floor's level in the frame (`_ground_floor_y`).
var _gfy := 0.0
var _block_half := Vector2.ONE

## The ground floor, as `TownSet._hollow` built it.
func setup(t: TownSet, id: int, at: Vector3, xf: Transform3D, h2: Vector2, m: Material,
		ground_mesh: MeshInstance3D, parts: Array, core_plan := {}) -> void:
	core = core_plan
	town = t
	block_id = id
	block_at = at
	frame = xf
	half = h2
	mat = m
	storeys = [{"parts": parts, "mesh": ground_mesh, "h": TownSet.STOREY}]
	_block_y = Obstacles.centre_of(id).y
	_block_h = Obstacles.height_of(id)
	_block_c = Obstacles.centre_of(id)
	_block_half = Obstacles.half_of(id)
	_plan_base = _block_c.y
	_plan_n = maxi(1, roundi(_block_h / TownSet.STOREY))
	_plan_sh = _block_h / float(_plan_n)
	_built_top = _plan_base - frame.origin.y
	_gfy = _block_c.y - TownSet.STOREY - frame.origin.y
	Obstacles.set_shelled(id)
	for p in parts:
		if String(p[4]) in ["wall", "inner"]:
			_own(int(p[2]))

## A ruin's walls as a building's (`TownSet._ruin`): one storey of walls,
## standing on the ground at `o`, with no block over them -- a round chips
## them, cracks them and knocks pieces out; a blast takes bays away. `walls`
## [size, middle] each, in the world.
static func ruin(t: TownSet, o: Vector3, walls: Array, m: Material) -> BuildingShell:
	if walls.is_empty():
		return null
	var sh := BuildingShell.new()
	sh.is_ruin = true
	sh.name = "Ruin"
	sh.town = t
	sh.block_id = -1
	sh.block_at = o
	sh.frame = Transform3D(Basis(), o)
	sh.half = Vector2(6.3, 6.3)
	sh.mat = m
	t.add_child(sh)
	var mi := MeshInstance3D.new()
	mi.name = "Walls"
	sh.add_child(mi)
	mi.global_transform = sh.frame
	var parts: Array = []
	for w in walls:
		var size: Vector3 = w[0]
		var mid: Vector3 = (w[1] as Vector3) - o
		var id: int = sh._box(size, mid, 0.0)
		parts.append([size, mid, id, true, "wall"])
	sh.storeys = [{"parts": parts, "mesh": mi, "h": TownSet.STOREY}]
	sh._draw(0)
	return sh

## A ruin's walls (`ruin`): no block over them, no storeys to build above.
var is_ruin := false

## Put the block's box back the way `TownSet` left it.
func restore() -> void:
	if block_id < 0 or Obstacles.gone(block_id):
		return
	_break_core()
	# the first floor's slab may have been cut down to a tile of itself
	Obstacles.reshape(block_id, _block_c, _block_half.x, _block_h, _block_half.y)

## A wall `from` to `to` along `along` (in the building's frame), out at `off`,
## from `y0` to `y1`, as bays: [size, middle] each.
static func bays(along: Vector3, off: Vector3, from: float, to: float, y0: float, y1: float,
		thick: float) -> Array:
	var out: Array = []
	if to - from < 0.15 or y1 - y0 < 0.1:
		return out
	var n: int = maxi(1, ceili((to - from) / BAY))
	var w: float = (to - from) / float(n)
	var is_x: bool = absf(along.x) > 0.5
	for k in n:
		var a: float = from + w * float(k)
		var size := Vector3(w, y1 - y0, thick) if is_x else Vector3(thick, y1 - y0, w)
		out.append([size, off + along * (a + w * 0.5) + Vector3(0, (y0 + y1) * 0.5, 0)])
	return out

## How wide a tile of roof or floor is, at most.
const TILE := 4.0

## A roof or a floor, `y` its middle in the building's frame, as tiles: [size, middle] each.
func tiles(y: float) -> Array:
	var out: Array = []
	var nx: int = maxi(1, ceili(half.x * 2.0 / TILE))
	var nz: int = maxi(1, ceili(half.y * 2.0 / TILE))
	var w := Vector2(half.x * 2.0 / float(nx), half.y * 2.0 / float(nz))
	for i in nx:
		for j in nz:
			out.append([Vector3(w.x, SLAB, w.y), Vector3(-half.x + w.x * (float(i) + 0.5), y,
				-half.y + w.y * (float(j) + 0.5))])
	return out

## The storeys above the ground floor, in place of the solid block. In a
## building with a stair core (`core`), the floors the stairs go up to were
## built to be gone into (`build_interior`); this builds what is over them,
## the first time a blast reaches past them, as walls with their windows and
## floors -- and, with no stair core, everything over the ground floor.
func ensure_upper() -> void:
	if upper or Obstacles.gone(block_id):
		return
	upper = true
	if windows.is_empty():
		windows.append([])
	var yaw: float = frame.basis.get_euler().y
	var from_j: int = storeys.size()
	# the block is now the first tile of the lowest floor left to build,
	# and nothing is drawn of it
	if is_instance_valid(town.scenery) and town.scenery.has_method("hide_block"):
		town.scenery.hide_block(block_at)
	for j in range(from_j, _plan_n + 1):
		_build_storey(j, false, yaw, j == from_j)

## Storey `j` (1 the first floor) of the `_plan_n` over the ground floor:
## `inside`, a floor to be gone into -- holes for the stairs, rooms, the
## stairwell, the next flight up -- or walls and floors only. With `block`
## the block's own box is the first tile of its floor.
func _build_storey(j: int, inside: bool, yaw: float, block: bool) -> void:
	var n: int = _plan_n
	var sh: float = _plan_sh
	var t := TownSet.WALL_T
	var y0: float = _plan_base - frame.origin.y + sh * float(j - 1)
	var fy: float = y0 + SLAB
	var parts: Array = []
	if inside:
		_holed_slab(parts, j, y0, yaw, block)
		# a rail across the stairwell where the flight up into it starts,
		# a storey down: no stepping off the landing into the hole
		var ln: int = (j - 1) % 2
		var foot_s: float = float(core["s_a"]) + LAND if ln == 0 else float(core["s_b"]) - LAND
		var rs0: float = foot_s if ln == 0 else foot_s - CORE_T
		var rb: Array = _core_box(rs0, rs0 + CORE_T, LANE * ln, LANE * (ln + 1), fy, fy + 1.0)
		parts.append([rb[0], rb[1], _box(rb[0], rb[1], yaw), true, "inner"])
	else:
		# in tiles, as the roof is: a shell that comes in at the roof goes
		# on down through the floors under it
		var first := true
		for r in tiles(y0 + SLAB * 0.5):
			if block and first:
				Obstacles.reshape(block_id, frame * ((r[1] as Vector3) - Vector3(0, SLAB * 0.5, 0)),
					(r[0] as Vector3).x * 0.5, SLAB, (r[0] as Vector3).z * 0.5)
				parts.append([r[0], r[1], block_id, true, "slab"])
				first = false
				continue
			parts.append([r[0], r[1], _box(r[0], r[1], yaw), true, "slab"])
	var wall_top: float = y0 + sh - (SLAB if j == n else 0.0)
	var panes: Array = []
	var spots: Array = []
	# where the walls inside meet the outside ones, so that no window is cut
	# with a partition standing in the middle of it
	var plan: Array = _room_plan(j) if inside else []
	var meets: Array = _wall_meets(plan) if inside else []
	for f in [[Vector3(1, 0, 0), Vector3(0, 0, half.y - t * 0.5), half.x, Vector3(0, 0, 1)],
			[Vector3(1, 0, 0), Vector3(0, 0, -half.y + t * 0.5), half.x, Vector3(0, 0, -1)],
			[Vector3(0, 0, 1), Vector3(half.x - t * 0.5, 0, 0), half.y - t, Vector3(1, 0, 0)],
			[Vector3(0, 0, 1), Vector3(-half.x + t * 0.5, 0, 0), half.y - t, Vector3(-1, 0, 0)]]:
		if core.is_empty():
			for b in bays(f[0], f[1], -float(f[2]), float(f[2]), fy, wall_top, t):
				parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
			continue
		_windowed_wall(parts, panes, spots, f[0], f[1], f[3], float(f[2]), fy, wall_top, yaw, meets)
	if inside:
		_core_walls(parts, j, fy, wall_top, yaw)
		_rooms(parts, plan, fy, wall_top, yaw)
		if j < _inside_n:
			_flight(parts, j, fy, fy + sh)
	if j == n:
		# in tiles, as the walls are in bays: a shell through the roof is a
		# hole in it, not the roof gone or the roof untouched
		for r in tiles(y0 + sh - SLAB * 0.5):
			parts.append([r[0], r[1], _box(r[0], r[1], yaw), true, "roof"])
	var mi := MeshInstance3D.new()
	mi.name = "Storey"
	add_child(mi)
	storeys.append({"parts": parts, "mesh": mi, "h": sh, "fy": fy})
	windows.append(spots if inside else [])
	_draw(storeys.size() - 1)
	if not panes.is_empty():
		_glaze(mi, panes)

## How many floors over the ground floor are built to be gone into, at most:
## in a tower, the first few, and the block over them as it was. Every floor
## is two hundred boxes in the obstacle field, every one of which a man
## walking past, and every round fired past, is tested against.
const INSIDE_FLOORS := 4

## The storeys over the ground floor, worked out once from the block as
## `TownSet` raised it: how many, how high, and where the first starts.
var _plan_n := 0
var _plan_sh := TownSet.STOREY
var _plan_base := 0.0
## How many of them are built to be gone into (`build_interior`).
var _inside_n := 0
## How high, in the building's frame, the storeys built so far reach.
var _built_top := TownSet.STOREY

func _box(size: Vector3, mid: Vector3, yaw: float) -> int:
	var id: int = Obstacles.add_box(frame * (mid - Vector3(0, size.y * 0.5, 0)), size.x * 0.5,
		size.y, size.z * 0.5, yaw)
	town._boxes.append(id)
	_own(id)
	return id

## Draw one storey from what is left of it.
func _draw(k: int) -> void:
	var _pf := Sim.prof_at()
	_draw_now(k)
	Sim.prof_end(&"town.draw", _pf)

func _draw_now(k: int) -> void:
	var s: Dictionary = storeys[k]
	# untyped first: a freed node put in a typed var is an error, not a null
	var mv: Variant = s["mesh"]
	if not is_instance_valid(mv):
		return
	var mi: MeshInstance3D = mv
	var st := MeshKit.begin()
	var any := false
	# broken-up walls from what each last drew of itself (`_piece_arrays`)
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var cv := PackedVector3Array()
	var cnm := PackedVector3Array()
	for p in s["parts"]:
		if not bool(p[3]):
			continue
		var fr: Dictionary = _frac_of(p)
		if not fr.is_empty():
			var arr: Array = _piece_arrays(p, fr)
			pv.append_array(arr[0])
			pn.append_array(arr[1])
			cv.append_array(arr[2])
			cnm.append_array(arr[3])
			continue
		if String(p[4]) == "stair":
			# drawn step by step, where it has been carried to
			var shift: float = (p[1] as Vector3).y - float((p[5] as Dictionary)["y"])
			for b in (p[5] as Dictionary)["steps"]:
				MeshKit.box(st, b[0], (b[1] as Vector3) + Vector3(0, shift, 0))
			any = true
			continue
		var size: Vector3 = p[0]
		var mid: Vector3 = p[1]
		# what stands on the ground goes a little way into it
		var deep: float = TownSet.DEEP if mid.y - size.y * 0.5 <= 0.05 else 0.0
		MeshKit.box(st, size + Vector3(0, deep, 0), mid - Vector3(0, deep * 0.5, 0))
		any = true
	var am: ArrayMesh = null
	if any or not pv.is_empty():
		var a: Array = st.commit_to_arrays() if any else []
		var vv: PackedVector3Array = a[Mesh.ARRAY_VERTEX] if any else PackedVector3Array()
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if any else PackedVector3Array()
		vv.append_array(pv)
		nn.append_array(pn)
		am = _array_mesh(vv, nn, mat)
	mi.mesh = am
	if k > 0:
		mi.global_transform = frame
	_draw_furn(k, mi)
	# the cracks, over the face, as a mesh of their own
	var cn: Node = mi.get_node_or_null("Cracks")
	if not cv.is_empty():
		var cm: MeshInstance3D = cn as MeshInstance3D
		if cm == null:
			cm = MeshInstance3D.new()
			cm.name = "Cracks"
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(cm)
		cm.mesh = _array_mesh(cv, cnm, _cracks())
	elif cn != null:
		cn.queue_free()

## A blast at `at`, `r` across: every bay of wall it reaches goes, and any
## storey left with too little wall comes down. Returns how many bays went.
func blast(at: Vector3, r: float) -> int:
	if not is_ruin and Obstacles.gone(block_id):
		return 0
	# the doors near it off their hinges, whatever the walls do
	Door.blast(at, r)
	var lp: Vector3 = frame.affine_inverse() * at
	# not near it at all
	if absf(lp.x) > half.x + r or absf(lp.z) > half.y + r:
		return 0
	# reaching above the ground floor: the storeys over it are built now
	if not is_ruin and lp.y + r > _built_top - 0.2:
		ensure_upper()
	var world: Node = get_tree().current_scene
	# whoever brought it down is who killed anyone under it
	if is_instance_valid(Effects.credit):
		_crusher = Effects.credit
	_lumps_left = BLAST_LUMPS
	var gone := 0
	var stairs_hit := false
	for k in storeys.size():
		var s: Dictionary = storeys[k]
		var changed := false
		for p in s["parts"]:
			if bool(p[3]) and String(p[4]) == "stair" and _dist(lp, p[0], p[1]) < r * 0.7:
				stairs_hit = true
			# (a ruin has no block: its id is -1, which is also the id of
			# every wall of it once broken up, and those were passed over)
			if not bool(p[3]) or not (String(p[4]) in ["wall", "inner", "roof", "slab", "furn"]) \
					or (block_id >= 0 and int(p[2]) == block_id):
				continue
			var dd: float = _dist(lp, p[0], p[1])
			var walling: bool = String(p[4]) in ["wall", "inner"]
			# Past the blast's reach it only cracks a wall already broken up.
			# Breaking up every bay in a rocket's crack band was a few
			# hundred new boxes in the field a blast, and a frame lost.
			var reach: float = r * CRACK_REACH if walling and not _frac_of(p).is_empty() else r
			if dd > reach:
				continue
			# A wall the blast reaches only part of is holed, not taken
			# out whole: the pieces of it inside the blast go, and those
			# round the hole crack (`_blast_part`).
			if walling and (dd > r or _far(lp, p[0], p[1]) > r):
				var bit: int = _blast_part(p, lp, r, world)
				changed = true
				gone += bit
				continue
			changed = true
			gone += 1
			_kill_part(p)
			_rubble(world, p[0], p[1], lp)
		if changed:
			_grids.erase(k)
			_draw(k)
			if k > 0:
				_unglaze(k, lp, r + 3.0)
	if gone > 0:
		# what the blast took out from under or over the walls round it
		_unhang(lp, r, world)
	_lumps_left = 1 << 20
	if stairs_hit:
		_break_core()
	if gone > 0:
		Effects.dust(world, at, clampf(r, 1.5, 4.0))
		Effects.wake_debris(frame, half, lp.y - r)
		Sfx.play_at(world, "thump", at, -2.0, randf_range(0.8, 1.1), 400.0)
		_settle()
	return gone

## The ground has gone from under part of it: a crater `r` across at `at`.
## Every bay of the ground floor standing over the hole goes -- walls and
## partitions -- and with them whatever of the building they held up, as
## `_settle` finds it. A hole under the middle and none of the walls holds
## nothing up and takes nothing down.
func undermine(at: Vector3, r: float) -> int:
	if Obstacles.gone(block_id) or storeys.is_empty():
		return 0
	var lp: Vector3 = frame.affine_inverse() * at
	if absf(lp.x) > half.x + r or absf(lp.z) > half.y + r:
		return 0
	var world: Node = get_tree().current_scene
	var gone := 0
	var s: Dictionary = storeys[0]
	for p in s["parts"]:
		if not bool(p[3]) or not (String(p[4]) in ["wall", "inner"]):
			continue
		var mid: Vector3 = p[1]
		var size: Vector3 = p[0]
		# across the ground only: how far the hole is from the foot of the bay
		var d: Vector2 = (Vector2(lp.x, lp.z) - Vector2(mid.x, mid.z)).abs() \
			- Vector2(size.x, size.z) * 0.5
		if Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() > r * 0.85:
			continue
		_kill_part(p)
		gone += 1
		if randf() < 0.5:
			_rubble(world, size, mid, Vector3(lp.x, mid.y, lp.z))
	if gone > 0:
		# what is over the ground floor is what it is holding up: it has to
		# be there to be held up, or to come down
		ensure_upper()
		# A face that has lost most of its footing cannot stand on the rest:
		# that side goes, and the building with it.
		if _worst_face() >= FACE_GIVE:
			for p in s["parts"]:
				if bool(p[3]) and String(p[4]) in ["wall", "inner"]:
					_kill_part(p)
		_draw(0)
		Effects.wake_debris(frame, half, -1.0)
		_settle()
	return gone

## Share of one face's ground floor wall gone that brings a building down.
const FACE_GIVE := 0.6

## The most of any one face of the ground floor that has gone, 0 to 1.
func _worst_face() -> float:
	var all := {}
	var lost := {}
	for p in (storeys[0] as Dictionary)["parts"]:
		if String(p[4]) != "wall":
			continue
		var mid: Vector3 = p[1]
		var size: Vector3 = p[0]
		var face := ""
		if absf(mid.z) > half.y - 1.0:
			face = "z+" if mid.z > 0.0 else "z-"
		elif absf(mid.x) > half.x - 1.0:
			face = "x+" if mid.x > 0.0 else "x-"
		else:
			continue
		var a: float = maxf(size.x, size.z) * size.y
		all[face] = float(all.get(face, 0.0)) + a
		lost[face] = float(lost.get(face, 0.0)) + a * (1.0 - _frac_up(p))
	var worst := 0.0
	for f in all:
		if float(all[f]) > 0.0:
			worst = maxf(worst, float(lost.get(f, 0.0)) / float(all[f]))
	return worst

## Distance from `p` to the furthest corner of a box of `size` about `mid`.
static func _far(p: Vector3, size: Vector3, mid: Vector3) -> float:
	return ((p - mid).abs() + size * 0.5).length()

## Distance from `p` to a box of `size` about `mid`, all in the building's frame.
static func _dist(p: Vector3, size: Vector3, mid: Vector3) -> float:
	var d: Vector3 = (p - mid).abs() - size * 0.5
	return Vector3(maxf(d.x, 0.0), maxf(d.y, 0.0), maxf(d.z, 0.0)).length()

## A bay of wall blown out: lumps of it, away from the blast.
func _rubble(world: Node, size: Vector3, mid: Vector3, from: Vector3) -> void:
	var away: Vector3 = (mid - from)
	away.y = 0.0
	away = frame.basis * (away.normalized() if away.length() > 0.1 else Vector3(mid.x, 0, mid.z).normalized())
	var n: int = clampi(int(size.x * size.y * size.z / 0.6) + 2, 2, 5)
	for i in n:
		var sz := Vector3(randf_range(0.25, 0.7), randf_range(0.2, 0.5), randf_range(0.25, 0.6))
		var at: Vector3 = frame * (mid + Vector3(randf_range(-0.4, 0.4) * size.x,
			randf_range(-0.4, 0.4) * size.y, randf_range(-0.4, 0.4) * size.z))
		_shard(world, sz, at, away * randf_range(1.0, 4.0) + Vector3(0, randf_range(0.5, 3.0), 0))

## How much more wall a storey needs for each storey standing on it. The
## ground floor of a nine storey block held the whole of it up on two fifths
## of its walls, as a garden shed would; it carries eight floors.
const LOAD := 0.045
## The most of its wall a storey can need: even under twenty floors a ground
## floor with most of its walls standing holds.
const NEED_MAX := 0.85

## Is a collapse working its way down? One storey at a time, each when what
## fell onto it has landed.
var _settling := false

## What storey `k` needs left of its walls to hold up what is over it.
func _need(k: int) -> float:
	return minf(1.0 - GIVE + LOAD * float(storeys.size() - 1 - k), NEED_MAX)

## Any storey without enough wall left to hold up what is over it comes down,
## the lowest first, and then -- when what it held up has landed -- anything
## that landing has left too weak, and so on down: a building that loses a
## floor low down pancakes, as they do.
func _settle() -> void:
	if _settling:
		return
	for k in storeys.size():
		if Obstacles.gone(block_id):
			return
		if _left(k) >= _need(k):
			continue
		var t: float = _fall(k)
		if Obstacles.gone(block_id) or not is_inside_tree():
			return
		_settling = true
		get_tree().create_timer(maxf(t, 0.2), false).timeout.connect(func() -> void:
			_settling = false
			if is_instance_valid(self) and is_inside_tree():
				_settle())
		return

## How much of a storey's outside wall is still there, 0 to 1.
func _left(k: int) -> float:
	var all := 0.0
	var up := 0.0
	for p in (storeys[k] as Dictionary)["parts"]:
		if String(p[4]) != "wall":
			continue
		var a: float = (p[0] as Vector3).x * (p[0] as Vector3).y + (p[0] as Vector3).z * (p[0] as Vector3).y
		all += a
		up += a * _frac_up(p)
	return up / all if all > 0.0 else 1.0

## The most bays of a storey that come down that throw lumps.
const FALL_LUMPS := 12

## Storey `k` comes down: its walls go, and every storey above drops by its
## height onto its floor (the ground, for the ground floor). Returns how long
## the drop takes to land, for what comes next to wait on.
func _fall(k: int) -> float:
	var _pf := Sim.prof_at()
	var t: float = _fall_now(k)
	Sim.prof_end(&"town.fall", _pf)
	return t

func _fall_now(k: int) -> float:
	# what is over it has to be there to come down
	ensure_upper()
	# and nothing goes up or down inside it any more
	_break_core()
	var world: Node = get_tree().current_scene
	var s: Dictionary = storeys[k]
	var h: float = s["h"]
	var keep: Array = []
	# lumps from some of its walls, not all: the dust is most of a storey
	# coming down, and every lump is something falling, each tick, until it lands
	var lumps := 0
	for p in s["parts"]:
		if not bool(p[3]):
			continue
		if String(p[4]) in ["wall", "inner"]:
			_kill_part(p)
			if lumps < FALL_LUMPS and randf() < 0.5:
				lumps += 1
				_rubble(world, p[0], p[1], Vector3(0, (p[1] as Vector3).y, 0))
		elif String(p[4]) in ["roof", "furn"]:
			# with nothing under it the roof comes down too, and what was
			# in the storey is under all of it
			_kill_part(p)
		else:
			keep.append(p)
	if true:
		# the storey's glass goes with its walls
		var gm: Variant = s["mesh"]
		if is_instance_valid(gm):
			for ch in gm.get_children():
				if ch.name.begins_with("Pane"):
					ch.queue_free()
	var drop_t: float = sqrt(2.0 * h / 9.81)
	var above_n: int = storeys.size() - 1 - k
	# anyone in the storey is under what comes down onto it
	var lo: float = _floor_y(k)
	_after(drop_t * 0.8, func() -> void: _crush(lo, lo + h))
	if k + 1 >= storeys.size():
		# The top storey, or the only one. What it had for a floor is the
		# roof of the storey under it now.
		if k == 0:
			s["parts"] = keep
			_draw(0)
			_dust(world, k, h, 1.0)
			_down()
			return drop_t
		var under: Dictionary = storeys[k - 1]
		for p in keep:
			p[4] = "roof"
			p[1] = (p[1] as Vector3) - Vector3(0, h, 0)
			_move_part(p, -h)
			(under["parts"] as Array).append(p)
		var mi: Variant = s["mesh"]
		storeys.remove_at(k)
		if is_instance_valid(mi):
			mi.queue_free()
		_land(k - 1, 1)
		_draw(k - 1)
		_drop(k - 1, h, drop_t)
		_after(drop_t, func() -> void: _dust(world, k - 1, h, 0.5))
		Effects.wake_debris(frame, half, _floor_y(k - 1) - 0.5)
		return drop_t
	# What it held up drops onto what is under it. This storey keeps its floor
	# (its slab; the ground, for the ground floor); the storey above loses its
	# slab, which lands on that -- except the first floor's, which is the
	# block itself, and lies on the ground as the floor of what is left.
	var above: Dictionary = storeys[k + 1]
	for j in range(k + 1, storeys.size()):
		for p in (storeys[j] as Dictionary)["parts"]:
			p[1] = (p[1] as Vector3) - Vector3(0, h, 0)
			_move_part(p, -h)
	for p in above["parts"]:
		if not bool(p[3]):
			continue
		if String(p[4]) == "slab" and int(p[2]) != block_id:
			_kill_part(p)
			continue
		keep.append(p)
	s["parts"] = keep
	s["h"] = above["h"]
	var gone_mi: Variant = above["mesh"]
	storeys.remove_at(k + 1)
	if is_instance_valid(gone_mi):
		gone_mi.queue_free()
	_land(k, above_n)
	for j in range(k, storeys.size()):
		_draw(j)
		_drop(j, h, drop_t)
	# the dust as it lands, not as it lets go
	_after(drop_t, func() -> void: _dust(world, k, h, minf(0.4 + 0.12 * above_n, 1.0)))
	# and anything lying on a floor that has just come down a storey
	Effects.wake_debris(frame, half, _floor_y(k) - 0.5)
	return drop_t

## Who set the last blast off against it: a collapse is theirs.
var _crusher: Node = null

## Everyone standing in the building between `lo` and `hi` (its frame) when
## what was over them lands: men on foot and the player alike. A storey coming
## down onto the men in it left them standing in the rubble.
func _crush(lo: float, hi: float) -> void:
	if not is_inside_tree():
		return
	var inv: Transform3D = frame.affine_inverse()
	var who: Array = get_tree().get_nodes_in_group("infantry")
	for n in get_tree().get_nodes_in_group("hittable"):
		if n is Walker and not who.has(n):
			who.append(n)
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "explosion"
	for n in who:
		if not is_instance_valid(n) or not (n is Node3D) or not n.has_method("take_hit"):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var lp: Vector3 = inv * (n as Node3D).global_position
		if absf(lp.x) > half.x + 0.2 or absf(lp.z) > half.y + 0.2 \
				or lp.y < lo - 0.6 or lp.y > hi - 0.3:
			continue
		n.take_hit(1000.0, _crusher if is_instance_valid(_crusher) else null)
	KillFeed.cause = was_cause

## `n` storeys have come down onto storey `k`: the more that fell, the more of
## its walls the landing knocks out. The same bays on every machine in a
## match: chosen by where they are in the list, not at random.
func _land(k: int, n: int) -> void:
	var frac: float = clampf(0.22 + 0.09 * float(n), 0.22, 0.85)
	var i := 0
	for p in (storeys[k] as Dictionary)["parts"]:
		if not (String(p[4]) in ["wall", "inner"]) or not bool(p[3]):
			continue
		i += 1
		if fmod(float(i) * 0.618034, 1.0) < frac:
			_kill_part(p)
	_batter(k, frac)

## Most walls not killed outright on landing are not left whole either: they
## break up into their pieces and lose some, ragged, cracked through -- the
## storey that came down is not the box it was, a storey lower. A few walls a
## landing (`BATTER_PARTS`): breaking a wall up is the dearest thing in here.
const BATTER_PARTS := 6

func _batter(k: int, frac: float) -> void:
	var n := 0
	var j := 0
	for p in (storeys[k] as Dictionary)["parts"]:
		if n >= BATTER_PARTS:
			break
		if not (String(p[4]) in ["wall", "inner"]) or not bool(p[3]):
			continue
		j += 1
		if fmod(float(j) * 0.381966 + 0.13, 1.0) > 0.7:
			continue
		n += 1
		var f: Dictionary = _fracture(p)
		var ch: Array = f["ch"]
		var share: float = clampf(frac * 0.7 + 0.1, 0.15, 0.6)
		for ci in ch.size():
			if not bool(ch[ci][0]):
				continue
			var roll: float = fmod(float(ci) * 0.618034 + float(j) * 0.29, 1.0)
			if roll < share:
				_knock_out(p, f, ci, null, Vector3.ZERO, false)
			elif roll < share + 0.3:
				ch[ci][2] = maxf(float(ch[ci][2]), 0.55)
		_spoil(f)

## Storey `k`'s drawing falls the last `h` into place over `t` seconds, as a
## thing dropped does: it was there one frame and a storey lower the next.
func _drop(k: int, h: float, t: float) -> void:
	var mv: Variant = (storeys[k] as Dictionary)["mesh"]
	if not is_instance_valid(mv) or (mv as MeshInstance3D).mesh == null:
		return
	var mi: MeshInstance3D = mv
	var rest: Transform3D = mi.global_transform
	var up: Vector3 = frame.basis.y.normalized() * h
	mi.global_transform = Transform3D(rest.basis, rest.origin + up)
	var tw := mi.create_tween()
	tw.tween_method(func(f: float) -> void:
		if is_instance_valid(mi):
			mi.global_transform = Transform3D(rest.basis, rest.origin + up * (1.0 - f * f)),
		0.0, 1.0, t)

func _after(t: float, f: Callable) -> void:
	get_tree().create_timer(t, false).timeout.connect(func() -> void:
		if is_instance_valid(self):
			f.call())

## The dust of storey `k` coming down, `h` high.
func _dust(world: Node, k: int, h: float, strength: float) -> void:
	if not is_instance_valid(world):
		return
	var lo: float = _floor_y(k) if k < storeys.size() else 0.0
	CollapseDust.burst(world, frame, half, lo, lo + h * 1.4, strength)
	Sfx.play_at(world, "thump", frame * Vector3(0, lo, 0), 4.0, 0.55, 1200.0)

## Where storey `k`'s floor is, in the building's frame.
func _floor_y(k: int) -> float:
	var lo := INF
	for p in (storeys[k] as Dictionary)["parts"]:
		lo = minf(lo, (p[1] as Vector3).y - (p[0] as Vector3).y * 0.5)
	return 0.0 if lo == INF else lo

## Nothing left standing: the block comes down to its heap, as a bomb leaves it.
func _down() -> void:
	if Obstacles.gone(block_id):
		return
	_break_core()
	CollapseDust.burst(get_tree().current_scene, frame, half, 0.0, _block_h * 0.6, 1.0)
	Effects.wake_debris(frame, half, -1.0)
	# its box as tall as the building was, so its heap is that building's
	restore()
	var c: Vector3 = Obstacles.centre_of(block_id)
	for s in storeys:
		for p in (s as Dictionary)["parts"]:
			if int(p[2]) != block_id:
				_kill_part(p)
	if Scenery.current != null and is_instance_valid(Scenery.current):
		Scenery.current.damage_area(Vector3(c.x, c.y, c.z), 0.5)

## Every box that is still standing: for whoever takes it all away.
func boxes() -> Array:
	var out: Array = []
	for s in storeys:
		for p in (s as Dictionary)["parts"]:
			if bool(p[3]) and int(p[2]) >= 0 and int(p[2]) != block_id:
				out.append(int(p[2]))
			var f: Dictionary = _frac_of(p)
			if bool(p[3]) and not f.is_empty():
				for c in f["ch"]:
					if bool(c[0]):
						out.append(int(c[3]))
	return out


# ============================================================== chipping away
## A bay of wall is one box until something bites into it: a heavy round, a
## belt-fed gun, the edge of a blast. Then it is broken up (`_fracture`) into
## a grid of pieces about `CELL` across, each its own box with its own
## strength, and the bites take pieces out of it -- a hole the shape of what
## was knocked out, not a bay gone or a bay standing.
##
## The pieces are not boxes to look at. The corners of the grid are pushed
## about, and every edge between two pieces has a bend in it, both shared by
## the pieces either side: whole, the wall looks as it did; with pieces out,
## the hole has a ragged edge. A piece that has been hit cracks
## (`_crack_mesh`), the cracks reaching further the weaker it is and running
## on into the pieces round it, and a piece left hanging with nothing joining
## it to the floor or the ceiling falls out (`_crumble`). What a storey needs
## of its walls to stand (`_left`) is counted in pieces, so a wall chewed
## away low down brings down what is over it.

## How big a piece of a broken-up wall is, about.
const CELL := 0.75
## What it takes to knock one out: an outside wall, a partition.
const CHUNK_HP := {"wall": 300.0, "inner": 150.0}
## Damage taken by whole bays not yet broken up (`_chip`): box id -> how much.
var _banked: Dictionary = {}
## How much a whole bay takes before it is broken up and the damage shows.
const BANK := 45.0

## How far past a blast's reach its edge still cracks walls already broken up.
const CRACK_REACH := 1.45
## The most lumps of wall one blast throws as pieces come out of it: each is
## something falling and turning until it lands.
const BLAST_LUMPS := 6
## How many lumps lying about before a piece knocked out throws no more.
const CHIP_LUMP_CAP := 220
var _lumps_left := 1 << 20

## Which building every box of a wall is part of, by box id: for a round that
## hits one to find the wall it hit (`chip`).
static var _owner := {}
## The ids this building has put in `_owner`, to take out again.
var _owned := PackedInt32Array()

static var _crack_mat: StandardMaterial3D = null
static var _shards: Array = []

func _own(id: int) -> void:
	if id >= 0:
		_owner[id] = self
		_owned.append(id)

func _exit_tree() -> void:
	for id in _owned:
		if _owner.get(id) == self:
			_owner.erase(id)
	_owned = PackedInt32Array()

## A round has hit box `id` at `at`, going `dir`, hard enough to take `amount`
## out of a piece of wall. Anything that is not the wall of a building is
## left alone.
static func chip(id: int, at: Vector3, dir: Vector3, amount: float) -> void:
	if amount <= 0.0 or not _owner.has(id):
		return
	var sh: Variant = _owner[id]
	if not is_instance_valid(sh):
		_owner.erase(id)
		return
	(sh as BuildingShell)._chip(id, at, dir, amount)

## A round's bite as it was taken on another machine (`DamageSync`): storey
## `k`'s part `pi`, at `lat` going `ldir` in this building's frame.
func chip_remote(k: int, pi: int, lat: Vector3, ldir: Vector3, amount: float) -> void:
	if k < 0 or k >= storeys.size():
		return
	var parts: Array = storeys[k]["parts"]
	if pi < 0 or pi >= parts.size():
		return
	_chip(int(parts[pi][2]), frame * lat, frame.basis * ldir, amount)

## Which storey and part box `id` belongs to: [k, part, piece index or -1],
## or empty.
func _find(id: int) -> Array:
	for k in storeys.size():
		for p in (storeys[k] as Dictionary)["parts"]:
			if int(p[2]) == id:
				return [k, p, -1]
			var f: Dictionary = _frac_of(p)
			if f.is_empty():
				continue
			var ch: Array = f["ch"]
			for ci in ch.size():
				if int(ch[ci][3]) == id:
					return [k, p, ci]
	return []

## A part's pieces, if it has been broken up.
static func _frac_of(p: Array) -> Dictionary:
	if p.size() > 5 and p[5] is Dictionary and (p[5] as Dictionary).has("ch"):
		return p[5]
	return {}

## How much of a part is standing, 0 to 1.
static func _frac_up(p: Array) -> float:
	if not bool(p[3]):
		return 0.0
	var f: Dictionary = _frac_of(p)
	if f.is_empty():
		return 1.0
	var n := 0
	for c in f["ch"]:
		if bool(c[0]):
			n += 1
	return float(n) / float(maxi((f["ch"] as Array).size(), 1))

## The way along a part, and through it.
static func _axes(f: Dictionary) -> Array:
	return [Vector3(1, 0, 0), Vector3(0, 0, 1)] if bool(f["is_x"]) else [Vector3(0, 0, 1), Vector3(1, 0, 0)]

## The middle of piece `ci`, in the building's frame.
static func _piece_mid(p: Array, f: Dictionary, ci: int) -> Vector3:
	var c: Array = f["ch"][ci]
	var along: Vector3 = _axes(f)[0]
	var u: float = -float(f["L"]) * 0.5 + float(f["du"]) * (float(c[4]) + 0.5)
	var v: float = -float(f["H"]) * 0.5 + float(f["dv"]) * (float(c[5]) + 0.5)
	return (p[1] as Vector3) + along * u + Vector3(0, v, 0)

## Break part `p` up into pieces: its own box out of the field, one for each
## piece in. The same pieces, the same shapes, on every machine: they are
## laid out from where the part is, not at random.
func _fracture(p: Array) -> Dictionary:
	var have: Dictionary = _frac_of(p)
	if not have.is_empty():
		return have
	var _pf := Sim.prof_at()
	var made: Dictionary = _fracture_now(p)
	Sim.prof_end(&"town.fracture", _pf)
	return made

func _fracture_now(p: Array) -> Dictionary:
	var size: Vector3 = p[0]
	var mid: Vector3 = p[1]
	var is_x: bool = size.x >= size.z
	var L: float = size.x if is_x else size.z
	var H: float = size.y
	var T: float = size.z if is_x else size.x
	var nu: int = maxi(1, roundi(L / CELL))
	var nv: int = maxi(1, roundi(H / CELL))
	var du: float = L / float(nu)
	var dv: float = H / float(nv)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d:%d:%d:%d" % [roundi(mid.x * 20.0), roundi(mid.y * 20.0), roundi(mid.z * 20.0),
		roundi(block_at.x), roundi(block_at.z)])
	# the corners, pushed about inside, straight along the part's own edges
	var lat := PackedVector2Array()
	for j in nv + 1:
		for i in nu + 1:
			var q := Vector2(-L * 0.5 + du * float(i), -H * 0.5 + dv * float(j))
			if i > 0 and i < nu:
				q.x += rng.randf_range(-0.22, 0.22) * du
			if j > 0 and j < nv:
				q.y += rng.randf_range(-0.22, 0.22) * dv
			lat.append(q)
	# a bend in every edge between two pieces
	var hm := PackedVector2Array()
	for j in nv + 1:
		for i in nu:
			var m: Vector2 = (lat[j * (nu + 1) + i] + lat[j * (nu + 1) + i + 1]) * 0.5
			if j > 0 and j < nv:
				m.y += rng.randf_range(-0.2, 0.2) * dv
				m.x += rng.randf_range(-0.12, 0.12) * du
			hm.append(m)
	var vm := PackedVector2Array()
	for j in nv:
		for i in nu + 1:
			var m: Vector2 = (lat[j * (nu + 1) + i] + lat[(j + 1) * (nu + 1) + i]) * 0.5
			if i > 0 and i < nu:
				m.x += rng.randf_range(-0.2, 0.2) * du
				m.y += rng.randf_range(-0.12, 0.12) * dv
			vm.append(m)
	if int(p[2]) >= 0 and int(p[2]) != block_id:
		Obstacles.remove(int(p[2]))
		_owner.erase(int(p[2]))
	p[2] = -1
	var yaw: float = frame.basis.get_euler().y
	var along := Vector3(1, 0, 0) if is_x else Vector3(0, 0, 1)
	var hp: float = float(CHUNK_HP.get(String(p[4]), 300.0))
	var ch: Array = []
	var polys: Array = []
	for j in nv:
		for i in nu:
			var poly := PackedVector2Array([lat[j * (nu + 1) + i], hm[j * nu + i], lat[j * (nu + 1) + i + 1],
				vm[j * (nu + 1) + i + 1], lat[(j + 1) * (nu + 1) + i + 1], hm[(j + 1) * nu + i],
				lat[(j + 1) * (nu + 1) + i], vm[j * (nu + 1) + i]])
			polys.append(poly)
			var bs := Vector3(du, dv, T) if is_x else Vector3(T, dv, du)
			var bm: Vector3 = mid + along * (-L * 0.5 + du * (float(i) + 0.5)) \
				+ Vector3(0, -H * 0.5 + dv * (float(j) + 0.5), 0)
			var id: int = _box(bs, bm, yaw)
			# [standing, strength left, how cracked, box, column, row, seed]
			ch.append([true, hp, 0.0, id, i, j, rng.randi()])
	var f := {"ch": ch, "poly": polys, "nu": nu, "nv": nv, "is_x": is_x, "L": L, "H": H, "T": T,
		"du": du, "dv": dv, "hp": hp}
	if p.size() > 5:
		p[5] = f
	else:
		p.append(f)
	return f

## A round's bite out of the wall at `at`: the piece it hit is weakened and
## cracks, the pieces round it crack a little, and if it has had enough it
## goes -- and anything it was holding up with it.
func _chip(id: int, at: Vector3, dir: Vector3, amount: float) -> void:
	var hit: Array = _find(id)
	if hit.is_empty():
		return
	var k: int = hit[0]
	var p: Array = hit[1]
	if not bool(p[3]) or not (String(p[4]) in ["wall", "inner"]):
		return
	if DamageSync.live():
		var w: Array = DamageSync.where(self)
		if not w.is_empty():
			var inv: Transform3D = frame.affine_inverse()
			DamageSync.push(["w", w[0], w[1], k, (storeys[k]["parts"] as Array).find(p),
				inv * at, inv.basis * dir, amount])
	# Small rounds into a whole wall are kept count of until they come to
	# something: breaking a bay up into its pieces for every pistol round
	# that touched it would fill the field with boxes nobody is shooting at.
	if _frac_of(p).is_empty():
		var have: float = float(_banked.get(id, 0.0)) + amount
		if have < BANK:
			_banked[id] = have
			return
		_banked.erase(id)
		amount = have
	var f: Dictionary = _fracture(p)
	var lp: Vector3 = frame.affine_inverse() * at
	var ci: int = _piece_at(p, f, lp)
	if ci < 0:
		return
	var world: Node = get_tree().current_scene
	var c: Array = f["ch"][ci]
	var hp0: float = float(f["hp"])
	var step0: int = int(float(c[2]) * 4.0)
	c[1] = float(c[1]) - amount
	c[2] = clampf(1.0 - float(c[1]) / hp0, float(c[2]), 1.0)
	# the cracks run on into what is round it
	var redraw: bool = int(float(c[2]) * 4.0) != step0
	for nb in _neighbours(f, ci):
		var n: Array = f["ch"][nb]
		if bool(n[0]):
			var was: int = int(float(n[2]) * 4.0)
			n[2] = minf(float(n[2]) + amount / hp0 * 0.3, maxf(float(c[2]) * 0.7, float(n[2])))
			redraw = redraw or int(float(n[2]) * 4.0) != was
	var push: Vector3 = (frame.basis.inverse() * dir).normalized()
	if float(c[1]) <= 0.0:
		_knock_out(p, f, ci, world, push * 3.0)
		_crumble(p, f, world)
		_after_bite(k, p)
		return
	if redraw:
		_spoil(f)
		# a crack opening: a little of the face comes off as dust
		Effects.dust(world, at, 0.45)
		_draw(k)

## The piece of a broken-up part nearest `lp` (the building's frame) that is
## still standing, or -1.
func _piece_at(p: Array, f: Dictionary, lp: Vector3) -> int:
	var along: Vector3 = _axes(f)[0]
	var rel: Vector3 = lp - (p[1] as Vector3)
	var u: float = rel.dot(along) + float(f["L"]) * 0.5
	var v: float = rel.y + float(f["H"]) * 0.5
	var i: int = clampi(int(floor(u / float(f["du"]))), 0, int(f["nu"]) - 1)
	var j: int = clampi(int(floor(v / float(f["dv"]))), 0, int(f["nv"]) - 1)
	var best := -1
	var best_d := 1e9
	var ch: Array = f["ch"]
	for ci in ch.size():
		if not bool(ch[ci][0]):
			continue
		var d: float = absf(float(ch[ci][4]) - float(i)) + absf(float(ch[ci][5]) - float(j))
		if d < best_d and d <= 1.5:
			best_d = d
			best = ci
	return best

func _neighbours(f: Dictionary, ci: int) -> Array:
	var nu: int = f["nu"]
	var nv: int = f["nv"]
	var i: int = ci % nu
	var j: int = int(float(ci) / float(nu))
	var out: Array = []
	if i > 0:
		out.append(ci - 1)
	if i < nu - 1:
		out.append(ci + 1)
	if j > 0:
		out.append(ci - nu)
	if j < nv - 1:
		out.append(ci + nu)
	return out

## Piece `ci` out of the wall: out of the field, and thrown, `push` its way
## (in the building's frame), as lumps and grit.
func _knock_out(p: Array, f: Dictionary, ci: int, world: Node, push: Vector3, lumps := true) -> void:
	var c: Array = f["ch"][ci]
	if not bool(c[0]):
		return
	c[0] = false
	_spoil(f)
	Obstacles.remove(int(c[3]))
	_owner.erase(int(c[3]))
	if not lumps or world == null or _lumps_left <= 0:
		return
	_lumps_left -= 1
	var at: Vector3 = frame * _piece_mid(p, f, ci)
	var cell: float = minf(float(f["du"]), float(f["dv"]))
	var away: Vector3 = frame.basis * push
	# with the street already full of lumps, a piece is grit and dust only:
	# every lump is something that ticks until it lands, and is woken again
	# whenever anything near it moves
	var lumpy: bool = world.get_tree().get_node_count_in_group("wreckage") < CHIP_LUMP_CAP
	for i in (2 if lumpy else 0):
		var sz := Vector3(randf_range(0.35, 0.6), randf_range(0.3, 0.5), randf_range(0.3, 0.55)) \
			* cell * Vector3(1.0, 1.0, minf(float(f["T"]) / cell * 1.4, 1.0))
		_shard(world, sz, at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2),
			randf_range(-0.2, 0.2)) * cell, away * randf_range(0.6, 1.4)
			+ Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 2.0), randf_range(-1.0, 1.0)))
	# and the grit and dust of it: a spray, not things that have to land
	Effects.bullet_impact(world, at, true, away.normalized() if away.length() > 0.01 else Vector3.UP,
		away.normalized() if away.length() > 0.01 else Vector3.UP)
	Effects.dust(world, at, 0.8)
	Sfx.play_at(world, "impact_hard", at, 2.0, randf_range(0.5, 0.7), 120.0)

## Pieces with nothing joining them, through the pieces round them, to
## something standing under them or built in over them fall out. The bottom
## row stands on whatever is under it -- the ground, a slab, the wall below --
## and the top row is held by whatever is over it: a slab, the roof, the
## block. A ruin has nothing over its walls, so a wall eaten away at the foot
## comes down; it used to hang from a ceiling that was never there.
func _crumble(p: Array, f: Dictionary, world: Node) -> int:
	var ch: Array = f["ch"]
	var nu: int = f["nu"]
	var nv: int = f["nv"]
	var size: Vector3 = p[0]
	var mid: Vector3 = p[1]
	var lo: float = mid.y - size.y * 0.5
	var hi: float = mid.y + size.y * 0.5
	var near: Array = _near_parts(p, mid, size)
	var held := {}
	var todo: Array = []
	for ci in ch.size():
		var j: int = int(ch[ci][5])
		if not bool(ch[ci][0]) or (j != 0 and j != nv - 1):
			continue
		var r: Rect2 = _piece_rect(p, f, ci)
		if (j == 0 and _bears(lo, r, false, near)) or (j == nv - 1 and _bears(hi, r, true, near)):
			held[ci] = true
			todo.append(ci)
	while not todo.is_empty():
		var at: int = todo.pop_back()
		for nb in _neighbours(f, at):
			if bool(ch[nb][0]) and not held.has(nb):
				held[nb] = true
				todo.append(nb)
	var n := 0
	for ci in ch.size():
		if bool(ch[ci][0]) and not held.has(ci):
			_knock_out(p, f, ci, world, Vector3.ZERO, n < 6)
			n += 1
	if nu > 0 and n > 0:
		Effects.dust(world, frame * (p[1] as Vector3), 1.2)
	return n

## How near, up or down, a face has to be to rest on or hold another.
const BEAR_GAP := 0.3

## A part's footprint across the ground, in the building's frame.
static func _rect_xz(size: Vector3, mid: Vector3) -> Rect2:
	return Rect2(mid.x - size.x * 0.5, mid.z - size.z * 0.5, size.x, size.z)

## Piece `ci`'s footprint across the ground.
static func _piece_rect(p: Array, f: Dictionary, ci: int) -> Rect2:
	var m: Vector3 = _piece_mid(p, f, ci)
	var t: float = float(f["T"])
	var du: float = float(f["du"])
	return _rect_xz(Vector3(du, 0.0, t) if bool(f["is_x"]) else Vector3(t, 0.0, du), m)

## What might hold up or stand on `p`: every standing box -- a part, or each
## standing piece of one broken up -- that reaches its foot or its top and
## is over or under it. [lo, hi, footprint] each. Found once, for every
## piece of `p` to be tried against.
func _near_parts(p: Array, mid: Vector3, size: Vector3) -> Array:
	var lo: float = mid.y - size.y * 0.5
	var hi: float = mid.y + size.y * 0.5
	var foot: Rect2 = _rect_xz(size, mid).grow(0.05)
	var out: Array = []
	for s in storeys:
		for q in (s as Dictionary)["parts"]:
			if q == p or not bool(q[3]) or String(q[4]) == "furn":
				continue
			var qs: Vector3 = q[0]
			var qm: Vector3 = q[1]
			var qlo: float = qm.y - qs.y * 0.5
			var qhi: float = qm.y + qs.y * 0.5
			# reaching neither the foot nor the top
			if not ((qlo < lo + BEAR_GAP and qhi > lo - BEAR_GAP)
					or (qlo < hi + BEAR_GAP and qhi > hi - BEAR_GAP)):
				continue
			if not _rect_xz(qs, qm).intersects(foot):
				continue
			var qf: Dictionary = _frac_of(q)
			if qf.is_empty():
				out.append([qlo, qhi, _rect_xz(qs, qm)])
				continue
			var dv: float = float(qf["dv"])
			for ci in (qf["ch"] as Array).size():
				if not bool(qf["ch"][ci][0]):
					continue
				var pm: Vector3 = _piece_mid(q, qf, ci)
				out.append([pm.y - dv * 0.5, pm.y + dv * 0.5, _piece_rect(q, qf, ci)])
	return out

## Does anything bear on a face at height `y` over `r` (the building's
## frame): with `up`, something over it holding it; else something under it
## for it to stand on. Boxes beside it, sharing only an edge, are neither.
func _bears(y: float, r: Rect2, up: bool, near: Array) -> bool:
	if up:
		# the block, over what has been built of it
		if not is_ruin and not upper and not Obstacles.gone(block_id) and y >= _built_top - BEAR_GAP:
			return true
	elif y <= _gfy + BEAR_GAP:
		# the ground
		return true
	for b in near:
		var blo: float = b[0]
		var bhi: float = b[1]
		if up:
			if blo > y + BEAR_GAP or bhi < y + 0.05:
				continue
		elif bhi < y - BEAR_GAP or blo > y - 0.05:
			continue
		var x: Rect2 = r.intersection(b[2])
		if x.size.x > 0.05 and x.size.y > 0.05:
			return true
	return false

## Is whole part `p` neither standing on anything nor held from over it?
func _hangs(p: Array) -> bool:
	var size: Vector3 = p[0]
	var mid: Vector3 = p[1]
	var near: Array = _near_parts(p, mid, size)
	var r: Rect2 = _rect_xz(size, mid)
	return not _bears(mid.y - size.y * 0.5, r, false, near) \
		and not _bears(mid.y + size.y * 0.5, r, true, near)

## After a blast: any wall near it left with nothing under it and nothing
## over it -- a bay, or the pieces of a broken-up one -- comes down, and
## whatever that leaves hanging after it. Only near the blast: nothing far
## from it has lost what it stood on.
func _unhang(lp: Vector3, r: float, world: Node) -> void:
	var reach: float = r + 4.0
	for _pass in 4:
		var any := false
		for k in storeys.size():
			var s: Dictionary = storeys[k]
			var changed := false
			for p in s["parts"]:
				if not bool(p[3]) or not (String(p[4]) in ["wall", "inner"]):
					continue
				if _dist(lp, p[0], p[1]) > reach:
					continue
				var f: Dictionary = _frac_of(p)
				if not f.is_empty():
					if _crumble(p, f, world) > 0:
						changed = true
						if _frac_up(p) <= 0.0:
							p[3] = false
					continue
				if _hangs(p):
					_kill_part(p)
					_rubble(world, p[0], p[1], lp)
					changed = true
			if changed:
				any = true
				_grids.erase(k)
				_draw(k)
		if not any:
			return

## After pieces have gone out of storey `k`'s part `p`: the part is down if
## none of it is left, the storey is drawn again, its routes are worked out
## afresh, and anything left too weak comes down.
func _after_bite(k: int, p: Array) -> void:
	if _frac_up(p) <= 0.0:
		p[3] = false
	_grids.erase(k)
	_draw(k)
	_settle()

## Part `p` gone, whole: its box, or every piece of it that was still standing.
func _kill_part(p: Array) -> void:
	p[3] = false
	if int(p[2]) >= 0 and int(p[2]) != block_id:
		Obstacles.remove(int(p[2]))
		_owner.erase(int(p[2]))
	var f: Dictionary = _frac_of(p)
	if f.is_empty():
		return
	for c in f["ch"]:
		if bool(c[0]):
			c[0] = false
			Obstacles.remove(int(c[3]))
			_owner.erase(int(c[3]))

## Part `p`'s boxes down by `dy`, with the storey it is in.
func _move_part(p: Array, dy: float) -> void:
	if not bool(p[3]):
		return
	if int(p[2]) >= 0:
		Obstacles.move_y(int(p[2]), dy)
	var f: Dictionary = _frac_of(p)
	if f.is_empty():
		return
	for c in f["ch"]:
		if bool(c[0]):
			Obstacles.move_y(int(c[3]), dy)

## A blast's edge through part `p`: it is broken up, the pieces inside the
## blast go and those near it crack. Returns how many went.
func _blast_part(p: Array, lp: Vector3, r: float, world: Node) -> int:
	var f: Dictionary = _fracture(p)
	var ch: Array = f["ch"]
	var half_c := Vector3(float(f["du"]), float(f["dv"]), float(f["T"])) * 0.5
	var n := 0
	for ci in ch.size():
		var c: Array = ch[ci]
		if not bool(c[0]):
			continue
		var m: Vector3 = _piece_mid(p, f, ci)
		var d3: Vector3 = (lp - m).abs() - half_c
		var d: float = Vector3(maxf(d3.x, 0.0), maxf(d3.y, 0.0), maxf(d3.z, 0.0)).length()
		if d < r:
			var away: Vector3 = m - lp
			_knock_out(p, f, ci, world, away.normalized() * 4.0, n < 8)
			n += 1
		elif d < r * CRACK_REACH:
			_spoil(f)
			var k: float = 1.0 - (d - r) / (r * (CRACK_REACH - 1.0))
			c[1] = float(c[1]) - float(f["hp"]) * 0.45 * k
			c[2] = maxf(float(c[2]), clampf(0.35 + 0.6 * k, 0.0, 1.0))
			if float(c[1]) <= 0.0:
				_knock_out(p, f, ci, world, (m - lp).normalized() * 2.0, n < 8)
				n += 1
	n += _crumble(p, f, world)
	if _frac_up(p) <= 0.0:
		p[3] = false
	return n

## Storey `k`'s furniture and the floor over its slabs (`Furnish`), as a
## mesh of their own under its own: made again only when one of them has gone
## or the storey has come down.
func _draw_furn(k: int, mi: MeshInstance3D) -> void:
	var s: Dictionary = storeys[k]
	var sig := 0.0
	var n := 0
	for p in s["parts"]:
		if bool(p[3]) and String(p[4]) in ["furn", "slab"]:
			var m: Vector3 = p[1]
			n += 1
			sig += m.y * 7.0 + m.x * 0.13 + m.z * 0.29
	sig += float(n) * 1000.0
	var fn: Node = mi.get_node_or_null("Furniture")
	if n == 0:
		if fn != null:
			fn.queue_free()
		s.erase("furn_sig")
		return
	if fn != null and float(s.get("furn_sig", -1.0)) == sig:
		return
	s["furn_sig"] = sig
	var am := ArrayMesh.new()
	var mats: Array = []
	var fst := MeshKit.begin()
	if Furnish.draw(fst, s["parts"]):
		fst.commit(am)
		mats.append(Furnish.material())
	var flst := MeshKit.begin()
	if Furnish.floor_over(flst, s["parts"]):
		flst.commit(am)
		mats.append(Furnish.floor_material(Furnish.floor_style(self, k)))
	for i in mats.size():
		am.surface_set_material(i, mats[i])
	var fm: MeshInstance3D = fn as MeshInstance3D
	if fm == null:
		fm = MeshInstance3D.new()
		fm.layers = Furnish.INDOOR_LAYER
		# seen through the windows, from the street or a scope; not from the air
		fm.visibility_range_end = 260.0
		fm.visibility_range_end_margin = 30.0
		fm.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		fm.name = "Furniture"
		mi.add_child(fm)
	fm.mesh = am if am.get_surface_count() > 0 else null

## Every floor of it that is gone into furnished (`Furnish`), and the ground
## floor floored. Returns how many pieces went in.
func furnish() -> int:
	var n := 0
	while not furnished:
		n += furnish_step()
	return n

## Whether every floor of it that is gone into has been furnished.
var furnished := false
## The lamps hung in it (`Furnish.light`), in the order they were hung: the
## same on every machine, so a lamp shot out is named by its place here.
var lamps: Array = []
var _furnish_k := 0

## One more floor of it furnished, the ground floor first (and floored):
## a building opened while someone walks about is furnished a floor a tick.
func furnish_step() -> int:
	if furnished:
		return 0
	var top: int = mini(storeys.size() - 1, _inside_n) if interior else 0
	var k: int = _furnish_k
	_furnish_k += 1
	if _furnish_k > top or Obstacles.gone(block_id):
		furnished = true
	if k > top or k >= storeys.size():
		return 0
	var n: int = Furnish.fill(self, k)
	_draw(k)
	# and lit: under the first floor's slab, or the next floor's
	var smv: Variant = (storeys[k] as Dictionary)["mesh"]
	if is_instance_valid(smv):
		var ceil_y: float = (_plan_base - frame.origin.y) if k == 0 else floor_y(k) - SLAB + _plan_sh
		Furnish.light(self, smv as Node3D, ceil_y)
	if k == 0:
		var gm: Variant = (storeys[0] as Dictionary)["mesh"]
		if is_instance_valid(gm):
			(gm as Node).add_child(Furnish.ground_floor(self))
			# indoors is lit by its lamps and its windows, not by the sky
			var hi: float = floor_y(top) + _plan_sh
			(gm as Node).add_child(Furnish.indoors(self, _ground_floor_y() - 0.5, hi))
	return n

## Where on its floors nothing is to be put down, in the building's frame:
## the stairwell and the lift, and the way into each.
func keep_out_rects() -> Array:
	var out: Array = []
	if core.is_empty():
		return out
	out.append(_rect_of(_core_box(float(core["s_a"]), float(core["s_b"]), 0.0,
		2.0 * LANE + CORE_T, 0.0, 1.0)).grow(1.1))
	if core.has("shaft"):
		out.append(_rect_of(_core_box(float(core["shaft"]["s0"]), float(core["shaft"]["s1"]),
			0.0, SHAFT, 0.0, 1.0, true)).grow(1.6))
	return out

static func _array_mesh(v: PackedVector3Array, n: PackedVector3Array, m: Material) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, m)
	return am

## A broken-up part's triangles, its pieces and its cracks, as
## [vertices, normals, crack vertices, crack normals]: kept, and made again
## only when the part has changed -- a piece out, a crack grown, the storey
## come down a floor (`_spoil`). A storey is drawn again whenever anything in
## it changes, and putting every piece of every holed wall in it back
## together vertex by vertex was most of a frame.
func _piece_arrays(p: Array, f: Dictionary) -> Array:
	if f.has("arr") and (f["at"] as Vector3) == (p[1] as Vector3):
		return f["arr"]
	var st := MeshKit.begin()
	var cr := MeshKit.begin()
	var cracked: bool = _draw_pieces(st, cr, p, f)
	var out: Array = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var a: Array = st.commit_to_arrays()
	if not a.is_empty() and a[Mesh.ARRAY_VERTEX] != null:
		out[0] = a[Mesh.ARRAY_VERTEX]
		out[1] = a[Mesh.ARRAY_NORMAL]
	if cracked:
		var c: Array = cr.commit_to_arrays()
		if not c.is_empty() and c[Mesh.ARRAY_VERTEX] != null:
			out[2] = c[Mesh.ARRAY_VERTEX]
			out[3] = c[Mesh.ARRAY_NORMAL]
	f["arr"] = out
	f["at"] = p[1]
	return out

## A broken-up part has changed: what it last drew of itself is stale.
static func _spoil(f: Dictionary) -> void:
	f.erase("arr")

## The pieces of a broken-up part still standing, drawn into `st`, and their
## cracks into `cr`.
func _draw_pieces(st: SurfaceTool, cr: SurfaceTool, p: Array, f: Dictionary) -> bool:
	var mid: Vector3 = p[1]
	var ax: Array = _axes(f)
	var along: Vector3 = ax[0]
	var thru: Vector3 = ax[1]
	var half_t: float = float(f["T"]) * 0.5
	# what stands on the ground goes a little way into it
	var low: float = -float(f["H"]) * 0.5
	var deep: float = TownSet.DEEP if mid.y + low <= 0.05 else 0.0
	var cracked := false
	var ch: Array = f["ch"]
	for ci in ch.size():
		var c: Array = ch[ci]
		if not bool(c[0]):
			continue
		var poly: PackedVector2Array = f["poly"][ci]
		if deep > 0.0 and int(c[5]) == 0:
			poly = poly.duplicate()
			for q in poly.size():
				if poly[q].y <= low + 1e-4:
					poly[q] = Vector2(poly[q].x, poly[q].y - deep)
		_slab(st, poly, along, thru, half_t, mid, _open_sides(f, ci))
		if float(c[2]) > 0.12:
			_crack_mesh(cr, mid, along, thru, half_t, f, ci)
			cracked = true
	return cracked

## Which sides of piece `ci` are open to be seen -- [bottom, right, top,
## left] -- where the piece next to it is gone or it is the part's own edge.
static func _open_sides(f: Dictionary, ci: int) -> Array:
	var nu: int = f["nu"]
	var nv: int = f["nv"]
	var ch: Array = f["ch"]
	var i: int = ci % nu
	var j: int = int(float(ci) / float(nu))
	return [j == 0 or not bool(ch[ci - nu][0]), i == nu - 1 or not bool(ch[ci + 1][0]),
		j == nv - 1 or not bool(ch[ci + nu][0]), i == 0 or not bool(ch[ci - 1][0])]

## One piece: its outline `poly` (along the part and up) both faces, fanned
## from its middle, and round its edge only where that can be seen (`open`,
## per side, two of the outline's edges to a side).
static func _slab(st: SurfaceTool, poly: PackedVector2Array, along: Vector3, thru: Vector3,
		ht: float, mid: Vector3, open: Array) -> void:
	var n: int = poly.size()
	var c2 := Vector2.ZERO
	for q in poly:
		c2 += q
	c2 /= float(n)
	var pts := PackedVector3Array()
	for q in poly:
		pts.append(mid + along * q.x + Vector3(0, q.y, 0))
	var cf: Vector3 = mid + along * c2.x + Vector3(0, c2.y, 0)
	for face in [1.0, -1.0]:
		var o: Vector3 = thru * ht * float(face)
		for i in n:
			MeshKit.tri_n(st, cf + o, pts[i] + o, pts[(i + 1) % n] + o, thru * float(face))
	for i in n:
		if n == 8 and not bool(open[int(float(i) * 0.5)]):
			continue
		var a2: Vector2 = poly[i]
		var b2: Vector2 = poly[(i + 1) % n]
		var d: Vector2 = b2 - a2
		var e := Vector2(d.y, -d.x)
		if e.length_squared() < 1e-10:
			continue
		if e.dot((a2 + b2) * 0.5 - c2) < 0.0:
			e = -e
		e = e.normalized()
		var a3: Vector3 = pts[i]
		var b3: Vector3 = pts[(i + 1) % n]
		MeshKit.quad_n(st, a3 + thru * ht, b3 + thru * ht, b3 - thru * ht, a3 - thru * ht,
			along * e.x + Vector3(0, e.y, 0))

## The cracks in piece `ci`: a few lines out from near its middle, each a run
## of short kinked strokes, more of them and longer the more cracked it is,
## on both faces. They run out over its neighbours a little, as cracks do.
func _crack_mesh(cr: SurfaceTool, mid: Vector3, along: Vector3, thru: Vector3, half_t: float,
		f: Dictionary, ci: int) -> void:
	var c: Array = f["ch"][ci]
	var amount: float = float(c[2])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c[6])
	var du: float = f["du"]
	var dv: float = f["dv"]
	var ctr := Vector2(-float(f["L"]) * 0.5 + du * (float(c[4]) + 0.5), -float(f["H"]) * 0.5 + dv * (float(c[5]) + 0.5))
	var lim := Vector2(float(f["L"]) * 0.5, float(f["H"]) * 0.5)
	var branches: int = 2 + int(amount * 3.0)
	var steps: int = 2 + int(amount * 5.0)
	var seg: float = minf(du, dv) * 0.22
	for b in branches:
		var q: Vector2 = ctr + Vector2(rng.randf_range(-0.2, 0.2) * du, rng.randf_range(-0.2, 0.2) * dv)
		var ang: float = rng.randf() * TAU
		var w: float = 0.012 + 0.022 * amount
		for s in steps:
			ang += rng.randf_range(-0.7, 0.7)
			var nq: Vector2 = q + Vector2(cos(ang), sin(ang)) * seg * rng.randf_range(0.6, 1.3)
			if absf(nq.x) > lim.x or absf(nq.y) > lim.y:
				break
			var side: Vector2 = Vector2(-sin(ang), cos(ang)) * w * 0.5
			for face in [1.0, -1.0]:
				var o: Vector3 = mid + thru * (half_t + 0.006) * float(face)
				var a0: Vector3 = o + along * (q.x - side.x) + Vector3(0, q.y - side.y, 0)
				var a1: Vector3 = o + along * (q.x + side.x) + Vector3(0, q.y + side.y, 0)
				var b1: Vector3 = o + along * (nq.x + side.x * 0.7) + Vector3(0, nq.y + side.y * 0.7, 0)
				var b0: Vector3 = o + along * (nq.x - side.x * 0.7) + Vector3(0, nq.y - side.y * 0.7, 0)
				MeshKit.quad_n(cr, a0, a1, b1, b0, thru * float(face))
			q = nq
			w *= 0.8

static func _cracks() -> StandardMaterial3D:
	if _crack_mat == null:
		_crack_mat = StandardMaterial3D.new()
		_crack_mat.albedo_color = Color(0.07, 0.06, 0.055)
		_crack_mat.roughness = 1.0
		_crack_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _crack_mat

## A lump of broken wall, `size` across, thrown from `at` at `vel`: a rough
## stone of a thing, not a box.
func _shard(world: Node, size: Vector3, at: Vector3, vel: Vector3) -> void:
	if world == null or world.get_tree().get_node_count_in_group("wreckage") >= TownSet.PIECE_BUDGET:
		return
	if not Effects.seen(at, maxf(size.x, maxf(size.y, size.z)) * 1.5):
		return
	if _shards.is_empty():
		_make_shards()
	var d := Effects.Debris.new()
	var m := MeshInstance3D.new()
	m.mesh = _shards[randi() % _shards.size()]
	m.material_override = mat
	m.scale = size
	if size.x < 0.2 and size.z < 0.2:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_child(m)
	d.vel = vel
	d.spin = Vector3(randf_range(-6.0, 6.0), randf_range(-3.0, 3.0), randf_range(-6.0, 6.0))
	d.rest_offset = minf(size.x, minf(size.y, size.z)) * 0.45
	d.bounce = 0.25
	d.lie = size
	d.life = 45.0
	world.add_child(d)
	d.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at)

## A handful of rough stones a unit across, made once: points pushed about
## on a ball and closed over.
static func _make_shards() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	for s in 5:
		var pts := PackedVector3Array()
		for i in 10:
			var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			if v.length() < 0.1:
				v = Vector3.UP
			pts.append(v.normalized() * 0.5 * Vector3(rng.randf_range(0.7, 1.1), rng.randf_range(0.6, 1.0),
				rng.randf_range(0.7, 1.1)))
		var st := MeshKit.begin()
		# every face of the hull of the points: each triangle all the others
		# lie behind
		for a in pts.size():
			for b in range(a + 1, pts.size()):
				for c in range(b + 1, pts.size()):
					var n: Vector3 = (pts[b] - pts[a]).cross(pts[c] - pts[a])
					if n.length_squared() < 1e-8:
						continue
					n = n.normalized()
					var side := 0
					var ok := true
					for e in pts.size():
						if e == a or e == b or e == c:
							continue
						var sd: float = n.dot(pts[e] - pts[a])
						if absf(sd) < 1e-5:
							continue
						var sg: int = 1 if sd > 0.0 else -1
						if side == 0:
							side = sg
						elif sg != side:
							ok = false
							break
					if ok:
						MeshKit.tri(st, pts[a], pts[b], pts[c], Vector3.ZERO)
		_shards.append(MeshKit.finish(st))


# ================================================================ the inside
## How the stairs and the lift go in a building `half` across (its frame):
## the stairs against one long wall, at one end of it, in two lanes that the
## flights take turn about (a dog-leg stair), and a lift shaft against the
## other long wall, in buildings tall enough to want one. Empty where there
## is no room for a stair. Distances along the wall are `s`; `d` is how far in
## from the inside face of that wall.
const LANE := 1.3            # one flight's width
const LAND := 1.2            # the landing at either end
const RUN := 5.4             # a flight's run
const PLAT := 0.45           # the level step at its head, onto the floor
const CORE_T := 0.14         # the stairwell's own walls
const SHAFT := 2.2           # the lift shaft, square
const LIFT_DOOR := 1.2
const DOOR_GAP := 1.1        # a doorway inside

static func plan_core(h2: Vector2, storeys_n: int, rng: RandomNumberGenerator) -> Dictionary:
	var along_x: bool = h2.x >= h2.y
	var run: float = h2.x if along_x else h2.y
	var depth: float = (h2.y if along_x else h2.x) * 2.0 - TownSet.WALL_T * 2.0
	var length: float = 2.0 * LAND + RUN + PLAT
	if run * 2.0 - TownSet.WALL_T * 2.0 < length + 0.6 or depth < 2.0 * LANE + 3.5:
		return {}
	var s_a: float = -run + TownSet.WALL_T + 0.05
	var out := {"along_x": along_x, "sgn": 1.0 if rng.randf() < 0.5 else -1.0,
		"s_a": s_a, "s_b": s_a + length, "depth": depth, "run": run}
	if storeys_n >= 3 and depth >= 2.0 * LANE + SHAFT + 5.0 and rng.randf() < 0.6 \
			and run - TownSet.WALL_T > 3.8:
		out["shaft"] = {"s0": 1.0, "s1": 1.0 + SHAFT}
	return out

## A point in the building's frame, `s` along the stair wall and `d` in from
## it -- or, with `far`, in from the wall across from it -- at height `y`.
func core_point(sv: float, d: float, y: float, far := false) -> Vector3:
	var sg: float = float(core["sgn"]) * (-1.0 if far else 1.0)
	if bool(core["along_x"]):
		return Vector3(sv, y, sg * (half.y - TownSet.WALL_T - d))
	return Vector3(sg * (half.x - TownSet.WALL_T - d), y, sv)

## A box in the building's frame from s0..s1 along and d0..d1 in, y0..y1 up.
func _core_box(s0: float, s1: float, d0: float, d1: float, y0: float, y1: float,
		far := false) -> Array:
	var a: Vector3 = core_point(s0, d0, y0, far)
	var b: Vector3 = core_point(s1, d1, y1, far)
	var size: Vector3 = (b - a).abs()
	return [size, (a + b) * 0.5 + Vector3(0, 0, 0)]

## Ranges along the stair wall and the wall across from it that must have
## no door and no window in them: [face sign, s0, s1] each.
func core_spans() -> Array:
	if core.is_empty():
		return []
	var out: Array = [[float(core["sgn"]), float(core["s_a"]) - 0.4, float(core["s_b"]) + 0.4]]
	if core.has("shaft"):
		out.append([-float(core["sgn"]), float(core["shaft"]["s0"]) - 0.5,
			float(core["shaft"]["s1"]) + 0.5])
	return out

static func plan_spans(plan: Dictionary) -> Array:
	if plan.is_empty():
		return []
	var out: Array = [[float(plan["sgn"]), float(plan["s_a"]) - 0.4, float(plan["s_b"]) + 0.4]]
	if plan.has("shaft"):
		out.append([-float(plan["sgn"]), float(plan["shaft"]["s0"]) - 0.5,
			float(plan["shaft"]["s1"]) + 0.5])
	return out

## The ground floor's part of the core, once `TownSet` has built its walls:
## the first flight, the stairwell's wall with its way in, the space under
## the second lane shut off, and the lift shaft. Then everything above.
func build_interior() -> void:
	if core.is_empty() or storeys.is_empty():
		return
	var parts: Array = (storeys[0] as Dictionary)["parts"]
	var yaw: float = frame.basis.get_euler().y
	var gy: float = _ground_floor_y()
	var ceil_y: float = _plan_base - frame.origin.y
	var y_top: float = ceil_y + SLAB
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	# the second lane, and the far landing, are under the first floor's
	# landing: a cupboard, not a way round under the stairs
	var c1: Array = _core_box(s_a + LAND, s_b, LANE, 2.0 * LANE, gy - 0.1, gy + 2.3)
	parts.append([c1[0], c1[1], _box(c1[0], c1[1], yaw), true, "inner"])
	var c2: Array = _core_box(s_b - LAND, s_b, 0.0, LANE, gy - 0.1, gy + 2.3)
	parts.append([c2[0], c2[1], _box(c2[0], c2[1], yaw), true, "inner"])
	# the stairwell's wall, with the way in at the near landing
	_wall_with_gaps(parts, 2.0 * LANE + CORE_T * 0.5, s_a, s_b,
		[[s_a + LAND * 0.5, DOOR_GAP * 0.5]], gy, ceil_y, yaw, false)
	# from the street where the stairs start: the ground under a building
	# is not all at the height of its highest corner
	var fw: Vector3 = frame * core_point(s_a + LAND, LANE * 0.5, 0.0)
	var foot_y: float = clampf(Sim.height_at(fw.x, fw.z) - frame.origin.y, 0.0, gy)
	_flight(parts, 0, foot_y, y_top)
	if core.has("shaft"):
		_shaft_walls(parts, gy, ceil_y, yaw)
	_draw(0)
	# the floors over it that the stairs go up to
	_inside_n = mini(_plan_n, INSIDE_FLOORS)
	windows.append([])
	var all_in: bool = _inside_n >= _plan_n
	var from_y: float = _plan_base + _plan_sh * float(_inside_n)
	if not all_in:
		# a tower: what is over the last of them is the block, as it was,
		# from there up -- in the field as one box, and taken up there before
		# the floors under it are built, which ask the field what is outside
		# each window (`_walled`) and found the block itself
		Obstacles.reshape(block_id, Vector3(_block_c.x, from_y, _block_c.z), _block_half.x,
			_block_h - (from_y - _plan_base), _block_half.y)
	for j in range(1, _inside_n + 1):
		# in a building no taller than that, the block is the first tile of
		# the first floor, as it is when the floors are built by a blast
		_build_storey(j, true, yaw, all_in and j == 1)
	_built_top = _plan_base - frame.origin.y + _plan_sh * float(_inside_n)
	if all_in:
		upper = true
		if is_instance_valid(town.scenery) and town.scenery.has_method("hide_block"):
			town.scenery.hide_block(block_at)
	else:
		# and drawn from there up
		if is_instance_valid(town.scenery) and town.scenery.has_method("raise_block"):
			town.scenery.raise_block(block_at, from_y - block_at.y)
	interior = true
	if core.has("shaft"):
		# the street level in the shaft, not the floor's highest ground
		var sm: float = (float(core["shaft"]["s0"]) + float(core["shaft"]["s1"])) * 0.5
		var sw: Vector3 = frame * core_point(sm, SHAFT * 0.5, 0.0, true)
		var tops: Array = [minf(Sim.height_at(sw.x, sw.z) - frame.origin.y, gy)]
		for j2 in range(1, _inside_n + 1):
			tops.append(float(storeys[j2]["fy"]))
		lift = Lift.new()
		lift.name = "Lift"
		add_child(lift)
		lift.setup(self, core["shaft"], tops)

## The ground floor's level in the frame: the highest ground under it, which
## is where `TownSet` stood its walls from.
func _ground_floor_y() -> float:
	return _gfy

## Floor `j`'s slab, with the holes in it: over the lane the flight from the
## floor below comes up in, and the lift shaft.
func _holed_slab(parts: Array, j: int, y0: float, yaw: float, first: bool) -> void:
	var holes: Array = []
	var lane: int = (j - 1) % 2
	var h1: Array = _core_box(float(core["s_a"]) + LAND, float(core["s_b"]) - LAND,
		LANE * lane, LANE * (lane + 1), y0, y0 + SLAB)
	holes.append(_rect_of(h1))
	if core.has("shaft"):
		var sh2: Array = _core_box(float(core["shaft"]["s0"]), float(core["shaft"]["s1"]), 0.0,
			SHAFT, y0, y0 + SLAB, true)
		holes.append(_rect_of(sh2))
	var rects: Array = _minus(Rect2(-half.x, -half.y, half.x * 2.0, half.y * 2.0), holes)
	var used_block := false
	for rc in rects:
		var r: Rect2 = rc
		for tile in _tile_rect(r):
			var tr2: Rect2 = tile
			var size := Vector3(tr2.size.x, SLAB, tr2.size.y)
			var mid := Vector3(tr2.get_center().x, y0 + SLAB * 0.5, tr2.get_center().y)
			if first and not used_block:
				# the block itself is the first of the first floor's tiles
				Obstacles.reshape(block_id, frame * (mid - Vector3(0, SLAB * 0.5, 0)),
					size.x * 0.5, SLAB, size.z * 0.5)
				parts.append([size, mid, block_id, true, "slab"])
				used_block = true
			else:
				parts.append([size, mid, _box(size, mid, yaw), true, "slab"])

static func _rect_of(b: Array) -> Rect2:
	var size: Vector3 = b[0]
	var mid: Vector3 = b[1]
	return Rect2(mid.x - size.x * 0.5, mid.z - size.z * 0.5, size.x, size.z)

## `r` less every rectangle in `holes`, as rectangles.
static func _minus(r: Rect2, holes: Array) -> Array:
	var out: Array = [r]
	for hv in holes:
		var h: Rect2 = hv
		var next: Array = []
		for pv in out:
			var p: Rect2 = pv
			if not p.intersects(h):
				next.append(p)
				continue
			var i: Rect2 = p.intersection(h)
			# above, below, then left and right in the band between
			if i.position.y > p.position.y + 0.01:
				next.append(Rect2(p.position.x, p.position.y, p.size.x, i.position.y - p.position.y))
			if i.end.y < p.end.y - 0.01:
				next.append(Rect2(p.position.x, i.end.y, p.size.x, p.end.y - i.end.y))
			if i.position.x > p.position.x + 0.01:
				next.append(Rect2(p.position.x, i.position.y, i.position.x - p.position.x, i.size.y))
			if i.end.x < p.end.x - 0.01:
				next.append(Rect2(i.end.x, i.position.y, p.end.x - i.end.x, i.size.y))
		out = next
	return out

## A rectangle cut into tiles no bigger than `TILE`.
static func _tile_rect(r: Rect2) -> Array:
	var nx: int = maxi(1, ceili(r.size.x / TILE))
	var nz: int = maxi(1, ceili(r.size.y / TILE))
	var w := Vector2(r.size.x / float(nx), r.size.y / float(nz))
	var out: Array = []
	for i in nx:
		for j in nz:
			out.append(Rect2(r.position + Vector2(w.x * i, w.y * j), w))
	return out

## An outside wall with windows in it, a storey high: piers, the wall under
## each window and over it. `out` is the face's outward normal.
const SILL := 0.9
const HEAD := 2.2
const WIN_HALF := 0.6

func _windowed_wall(parts: Array, panes: Array, spots: Array, along: Vector3, off: Vector3,
		out: Vector3, run: float, fy: float, top: float, yaw: float, meets := []) -> void:
	var t := TownSet.WALL_T
	var face_sgn: float = out.z if bool(core["along_x"]) else out.x
	var along_core: bool = (absf(along.x) > 0.5) == bool(core["along_x"])
	var keep_out: Array = []
	if along_core:
		for sp in core_spans():
			if absf(float(sp[0]) - face_sgn) < 0.1:
				keep_out.append([float(sp[1]), float(sp[2])])
	# and where a wall inside comes up against this one
	var out_sgn: float = out.x + out.z
	for mt in meets:
		if bool(mt[0]) == along_core and absf(float(mt[1]) - out_sgn) < 0.1:
			keep_out.append([float(mt[2]) - CORE_T * 0.5 - 0.15, float(mt[2]) + CORE_T * 0.5 + 0.15])
	var pitch: float = Facade.window_pitch(style)
	var nb: int = int((run * 2.0 - 2.0) / pitch)
	var cuts: Array = []
	for k in nb:
		var u: float = -run + (run * 2.0 - float(nb - 1) * pitch) * 0.5 + float(k) * pitch
		if absf(u) > run - 1.0:
			continue
		var clear := true
		for ko in keep_out:
			if u + WIN_HALF > float(ko[0]) and u - WIN_HALF < float(ko[1]):
				clear = false
		# and not in a wall another building stands against: terraced
		# blocks overlap, and their windows looked into the next one's walls
		if clear and _walled(off + along * u + Vector3(0, fy + (SILL + HEAD) * 0.5, 0), out):
			clear = false
		if clear:
			cuts.append(u)
	var from: float = -run
	for u in cuts:
		var lo: float = float(u) - WIN_HALF
		for b in bays(along, off, from, lo, fy, top, t):
			parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
		for b in bays(along, off, lo, lo + WIN_HALF * 2.0, fy, fy + SILL, t):
			parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
		for b in bays(along, off, lo, lo + WIN_HALF * 2.0, fy + HEAD, top, t):
			parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
		from = lo + WIN_HALF * 2.0
		var mid: Vector3 = off + along * float(u) + Vector3(0, fy + (SILL + HEAD) * 0.5, 0)
		panes.append([mid, along])
		# where a man stands to look out of it
		spots.append([off + along * float(u) - out * 0.75 + Vector3(0, fy, 0), out])
	for b in bays(along, off, from, run, fy, top, t):
		parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])

## Is there anything solid across the line through a window's middle `c`
## (the frame), from a metre inside it to a metre and a half out? Nothing of
## the building's own is there while its walls are going up -- the window's
## own hole is in the way of nothing -- so it is somebody else's.
func _walled(c: Vector3, out: Vector3) -> bool:
	return Obstacles.segment(frame * (c - out * 1.0), frame * (c + out * 1.5)) < 1.0

## The glass in a storey's windows: one mesh, gone with the storey or the
## first blast that reaches it.
##
## Each pane its own, in `TownSet.panes` with the ground floor's: they were
## one mesh for the storey that no round was ever asked about, so a window
## on the ground floor could be shot out and none above it could. (And it was
## hung half a pane low, across the sill.)
static var _pane_meshes := {}

func _glaze(mi: MeshInstance3D, panes: Array) -> void:
	for pv in panes:
		var mid: Vector3 = pv[0]
		var along: Vector3 = pv[1]
		var is_x: bool = absf(along.x) > 0.5
		if not _pane_meshes.has(is_x):
			var bm := BoxMesh.new()
			bm.size = Vector3(WIN_HALF * 2.0, HEAD - SILL, 0.02) if is_x \
				else Vector3(0.02, HEAD - SILL, WIN_HALF * 2.0)
			_pane_meshes[is_x] = bm
		var g := MeshInstance3D.new()
		g.name = "Pane"
		g.mesh = _pane_meshes[is_x]
		g.material_override = TownSet.glass_material()
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(g)
		# the storey's mesh stands at the building's frame
		g.transform = Transform3D(Basis(), mid)
		var n_l := Vector3(0, 0, 1) if is_x else Vector3(1, 0, 0)
		TownSet.panes.append([g, frame * mid, (frame.basis * n_l).normalized(),
			(frame.basis * along).normalized(), WIN_HALF, (HEAD - SILL) * 0.5])

## A wall across the building `d` in from the stair wall, from `s0` to `s1`,
## with doorways in it ([where, half width] each), a storey high.
func _wall_with_gaps(parts: Array, d: float, s0: float, s1: float, gaps: Array, fy: float,
		top: float, yaw: float, far: bool, doors := false) -> void:
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var from: float = s0
	for g in gaps:
		var lo: float = float(g[0]) - float(g[1])
		var hi: float = float(g[0]) + float(g[1])
		if lo > from + 0.05:
			var b1: Array = _core_box(from, lo, d - CORE_T * 0.5, d + CORE_T * 0.5, fy, top, far)
			parts.append([b1[0], b1[1], _box(b1[0], b1[1], yaw), true, "inner"])
		if doors:
			var db: Array = _core_box(lo, hi, d - CORE_T * 0.5, d + CORE_T * 0.5,
				fy, fy + TownSet.DOOR_H, far)
			Door.hang(self, frame, db[1], db[0])
		# over the doorway
		if top - (fy + TownSet.DOOR_H) > 0.1:
			var b2: Array = _core_box(lo, hi, d - CORE_T * 0.5, d + CORE_T * 0.5,
				fy + TownSet.DOOR_H, top, far)
			parts.append([b2[0], b2[1], _box(b2[0], b2[1], yaw), true, "inner"])
		from = hi
	if s1 > from + 0.05:
		var b3: Array = _core_box(from, s1, d - CORE_T * 0.5, d + CORE_T * 0.5, fy, top, far)
		parts.append([b3[0], b3[1], _box(b3[0], b3[1], yaw), true, "inner"])

## A wall running in from the stair wall (across the building) at `s`, from
## `d0` to `d1` in, with doorways at depths in `gaps`.
func _cross_wall(parts: Array, sv: float, d0: float, d1: float, gaps: Array, fy: float,
		top: float, yaw: float, doors := false) -> void:
	gaps.sort_custom(func(a: float, b: float) -> bool: return a < b)
	var from: float = d0
	for g in gaps:
		var lo: float = float(g) - DOOR_GAP * 0.5
		var hi: float = float(g) + DOOR_GAP * 0.5
		if lo > from + 0.05:
			var b1: Array = _core_box(sv - CORE_T * 0.5, sv + CORE_T * 0.5, from, lo, fy, top)
			parts.append([b1[0], b1[1], _box(b1[0], b1[1], yaw), true, "inner"])
		if doors:
			var db: Array = _core_box(sv - CORE_T * 0.5, sv + CORE_T * 0.5, lo, hi,
				fy, fy + TownSet.DOOR_H)
			Door.hang(self, frame, db[1], db[0])
		if top - (fy + TownSet.DOOR_H) > 0.1:
			var b2: Array = _core_box(sv - CORE_T * 0.5, sv + CORE_T * 0.5, lo, hi,
				fy + TownSet.DOOR_H, top)
			parts.append([b2[0], b2[1], _box(b2[0], b2[1], yaw), true, "inner"])
		from = hi
	if d1 > from + 0.05:
		var b3: Array = _core_box(sv - CORE_T * 0.5, sv + CORE_T * 0.5, from, d1, fy, top)
		parts.append([b3[0], b3[1], _box(b3[0], b3[1], yaw), true, "inner"])

## The stairwell on floor `j`: its wall with a way in at both landings, and
## the wall between the two lanes along the flights.
func _core_walls(parts: Array, _j: int, fy: float, top: float, yaw: float) -> void:
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	_wall_with_gaps(parts, 2.0 * LANE + CORE_T * 0.5, s_a, s_b,
		[[s_a + LAND * 0.5, DOOR_GAP * 0.5], [s_b - LAND * 0.5, DOOR_GAP * 0.5]], fy, top, yaw, false)
	var mid: Array = _core_box(s_a + LAND, s_b - LAND, LANE - CORE_T * 0.5, LANE + CORE_T * 0.5,
		fy, top)
	parts.append([mid[0], mid[1], _box(mid[0], mid[1], yaw), true, "inner"])
	if core.has("shaft"):
		_shaft_walls(parts, fy, top, yaw)

## The lift shaft's walls on a floor from `fy` to `top`: its two sides and
## its front, with the doorway the lift's door fills.
func _shaft_walls(parts: Array, fy: float, top: float, yaw: float) -> void:
	var s0: float = core["shaft"]["s0"]
	var s1: float = core["shaft"]["s1"]
	for sv in [s0, s1]:
		var b: Array = _core_box(float(sv) - CORE_T * 0.5, float(sv) + CORE_T * 0.5, 0.0, SHAFT,
			fy, top, true)
		parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "inner"])
	var mids: float = (s0 + s1) * 0.5
	_wall_with_gaps(parts, SHAFT, s0, s1, [[mids, LIFT_DOOR * 0.5]], fy, top, yaw, true)

## The rooms on floor `j`: open, cut in two across the middle, or a corridor
## down the length with rooms off it -- whichever the floor is given, chosen
## the same way on every machine.
func _room_plan(j: int) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(block_at.x), roundi(block_at.z), j))
	var run: float = core["run"]
	var depth: float = core["depth"]
	var d_in: float = 2.0 * LANE + CORE_T          # the stairwell's wall
	var s_lo: float = -run + TownSet.WALL_T
	var s_hi: float = run - TownSet.WALL_T
	var roll: float = rng.randf()
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	if roll < 0.2:
		return out
	# a corridor in front of the lift's doors would be a wall in front of them
	var lift_room: bool = not core.has("shaft") \
		or depth - SHAFT - ((d_in + depth) * 0.5 + 0.9) > 2.5
	if roll < 0.5 or depth - d_in < 8.0 or run < 7.0 or not lift_room:
		# halves: one wall across, beyond the stairwell, with a door in it
		var sv: float = clampf(s_b + (s_hi - s_b) * 0.5, s_b + 1.5, s_hi - 2.0)
		if core.has("shaft") and absf(sv - (float(core["shaft"]["s0"]) + SHAFT * 0.5)) < SHAFT:
			sv = float(core["shaft"]["s1"]) + 1.5
		if sv > s_hi - 1.5:
			return out
		out.append(["cross", sv, 0.0, depth, [rng.randf_range(1.5, depth - 1.5)]])
		return out
	# a corridor down the middle of what the stairwell leaves
	var dc: float = (d_in + depth) * 0.5
	var c_half := 0.9
	var near_doors: Array = []
	var far_doors: Array = []
	# rooms either side, five or six metres long
	var cuts: Array = []
	var sv2: float = s_lo + rng.randf_range(4.5, 6.0)
	while sv2 < s_hi - 3.5:
		cuts.append(sv2)
		sv2 += rng.randf_range(4.5, 6.5)
	var bounds: Array = [s_lo] + cuts + [s_hi]
	for i in bounds.size() - 1:
		var a: float = bounds[i]
		var b: float = bounds[i + 1]
		var m: float = (a + b) * 0.5
		near_doors.append([m, DOOR_GAP * 0.5])
		var fm: float = m
		if core.has("shaft"):
			var sh0: float = core["shaft"]["s0"]
			var sh1: float = core["shaft"]["s1"]
			if fm + DOOR_GAP > sh0 - 0.2 and fm - DOOR_GAP < sh1 + 0.2:
				fm = sh1 + DOOR_GAP if sh1 + DOOR_GAP < b - 0.6 else sh0 - DOOR_GAP
		far_doors.append([fm, DOOR_GAP * 0.5])
	out.append(["along", dc - c_half, s_lo, s_hi, near_doors])
	out.append(["along", dc + c_half, s_lo, s_hi, far_doors])
	for cv in cuts:
		var c: float = cv
		# not through the stairwell's ways in, nor the lift
		if c < s_a - 0.3 or c > s_b + 0.3:
			out.append(["cross", c, d_in, dc - c_half, []])
		var far_ok := true
		if core.has("shaft"):
			far_ok = c < float(core["shaft"]["s0"]) - 0.4 or c > float(core["shaft"]["s1"]) + 0.4
		if far_ok:
			out.append(["cross", c, dc + c_half, depth, []])
	return out

## The rooms on a floor, as `_room_plan` laid them out.
func _rooms(parts: Array, plan: Array, fy: float, top: float, yaw: float) -> void:
	for w in plan:
		if String(w[0]) == "cross":
			_cross_wall(parts, float(w[1]), float(w[2]), float(w[3]), (w[4] as Array).duplicate(), fy, top, yaw, true)
		else:
			_wall_with_gaps(parts, float(w[1]), float(w[2]), float(w[3]), (w[4] as Array).duplicate(),
				fy, top, yaw, false, true)

## Where the walls inside a floor (its rooms, and the stairwell's) come up
## against its outside walls: [on a face along the stair wall, that face's
## outward sign in the frame, where along the face] each.
func _wall_meets(plan: Array) -> Array:
	var out: Array = []
	var sg: float = core["sgn"]
	var depth: float = core["depth"]
	var run: float = core["run"]
	var half_d: float = half.y if bool(core["along_x"]) else half.x
	var walls: Array = plan.duplicate()
	# the stairwell's wall runs from the end of the building
	walls.append(["along", 2.0 * LANE + CORE_T * 0.5, float(core["s_a"]), float(core["s_b"]), []])
	for w in walls:
		if String(w[0]) == "cross":
			# across the building at s: it meets the stair wall's face at d 0,
			# and the one across from it at the full depth
			if float(w[2]) <= 0.05:
				out.append([true, sg, float(w[1])])
			if float(w[3]) >= depth - 0.05:
				out.append([true, -sg, float(w[1])])
		else:
			# along it at d: it meets the ends, where s runs out
			var u: float = sg * (half_d - TownSet.WALL_T - float(w[1]))
			if float(w[2]) <= -run + TownSet.WALL_T + 0.1:
				out.append([false, -1.0, u])
			if float(w[3]) >= run - TownSet.WALL_T - 0.1:
				out.append([false, 1.0, u])
	return out

## Flight `j`, from floor `j` (at `y0`) to the one over it (at `y1`): in lane
## `j` % 2, up from the near landing for even `j` and back from the far one
## for odd. A sloping floor (`Obstacles.add_ramp`) to walk, drawn as steps.
func _flight(parts: Array, j: int, y0: float, y1: float) -> void:
	var lane: int = j % 2
	var up: bool = lane == 0
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	var foot: float = s_a + LAND if up else s_b - LAND
	var dir: float = 1.0 if up else -1.0
	var d_mid: float = LANE * (float(lane) + 0.5)
	var w: float = LANE - CORE_T
	# the slope, then the level step at the head
	var slope_mid: Vector3 = core_point(foot + dir * RUN * 0.5, d_mid, 0.0)
	var plat_mid: Vector3 = core_point(foot + dir * (RUN + PLAT * 0.5), d_mid, 0.0)
	# the ramp's own z runs the way the building's s does, near end at -s
	var along_yaw: float = frame.basis.get_euler().y + (PI * 0.5 if bool(core["along_x"]) else 0.0)
	# (Basis(UP, a) takes z to (sin a, 0, cos a): a quarter turn, to +x)
	var r_y0: float = y0 if dir > 0.0 else y1
	var r_y1: float = y1 if dir > 0.0 else y0
	var wy: float = frame.origin.y
	var r1: int = Obstacles.add_ramp(frame * slope_mid, along_yaw, w * 0.5, RUN * 0.5,
		r_y0 + wy, r_y1 + wy)
	var r2: int = Obstacles.add_ramp(frame * plat_mid, along_yaw, w * 0.5, PLAT * 0.5 + 0.05,
		y1 + wy, y1 + wy)
	_ramps.append_array([r1, r2])
	# drawn as solid steps, each from the floor up to its tread
	var steps: Array = []
	var n: int = maxi(6, roundi((y1 - y0) / 0.19))
	for i in n:
		var s0: float = foot + dir * RUN * float(i) / float(n)
		var s1: float = foot + dir * RUN * float(i + 1) / float(n)
		var tread: float = y0 + (y1 - y0) * float(i + 1) / float(n)
		var b: Array = _core_box(minf(s0, s1), maxf(s0, s1), LANE * lane + CORE_T * 0.5,
			LANE * (lane + 1) - CORE_T * 0.5, y0, tread)
		steps.append(b)
	var bp: Array = _core_box(minf(foot + dir * RUN, foot + dir * (RUN + PLAT)),
		maxf(foot + dir * RUN, foot + dir * (RUN + PLAT)), LANE * lane + CORE_T * 0.5,
		LANE * (lane + 1) - CORE_T * 0.5, y1 - 0.25, y1)
	steps.append(bp)
	# shut in under its top end, from the floor it leaves: no walking in
	# under a flight from its far end and standing inside the steps
	if j > 0:
		# begun where the flight is well over its top: whoever is walking up
		# it is a body's width over the box by then, not brushing its edge
		var clear_h := 1.7
		var s_from: float = foot + dir * RUN * clampf((clear_h + 0.6) / maxf(y1 - y0, 0.1), 0.0, 1.0)
		var ub: Array = _core_box(minf(s_from, foot + dir * (RUN + PLAT)),
			maxf(s_from, foot + dir * (RUN + PLAT)), LANE * lane + CORE_T * 0.5,
			LANE * (lane + 1) - CORE_T * 0.5, y0, y0 + clear_h)
		parts.append([ub[0], ub[1], _box(ub[0], ub[1], frame.basis.get_euler().y), true, "inner"])
	var size: Vector3 = (_core_box(minf(foot, foot + dir * (RUN + PLAT)),
		maxf(foot, foot + dir * (RUN + PLAT)), LANE * lane, LANE * (lane + 1), y0, y1))[0]
	var mid: Vector3 = (_core_box(minf(foot, foot + dir * (RUN + PLAT)),
		maxf(foot, foot + dir * (RUN + PLAT)), LANE * lane, LANE * (lane + 1), y0, y1))[1]
	parts.append([size, mid, -1, true, "stair", {"steps": steps, "ramps": [r1, r2], "j": j,
		"y": mid.y}])

## Where flight `j` starts (on its landing, floor `j`) and where it comes out
## (the landing over, floor `j` + 1), and the way between, in the world.
func flight_points(j: int) -> PackedVector3Array:
	var lane: int = j % 2
	var up: bool = lane == 0
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	var foot: float = s_a + LAND if up else s_b - LAND
	var dir: float = 1.0 if up else -1.0
	var d_mid: float = LANE * (float(lane) + 0.5)
	var y0: float = floor_y(j)
	var y1: float = floor_y(j + 1)
	var out := PackedVector3Array()
	out.append(frame * core_point(foot - dir * LAND * 0.5, d_mid, y0))
	out.append(frame * core_point(foot + dir * 0.3, d_mid, y0 + 0.2))
	out.append(frame * core_point(foot + dir * (RUN - 0.3), d_mid, y1 - 0.2))
	out.append(frame * core_point(foot + dir * (RUN + PLAT + LAND * 0.5), d_mid, y1))
	return out

## Floor `j`'s level in the building's frame.
func floor_y(j: int) -> float:
	if j <= 0:
		return _ground_floor_y()
	if j < storeys.size() and (storeys[j] as Dictionary).has("fy"):
		return float(storeys[j]["fy"])
	return _ground_floor_y() + TownSet.STOREY * float(j)

## Which floor `p` (world) is on, inside this building: -1 outside it.
func level_at(p: Vector3) -> int:
	var lp: Vector3 = frame.affine_inverse() * p
	if absf(lp.x) > half.x - 0.1 or absf(lp.z) > half.y - 0.1:
		return -1
	if not interior:
		return 0
	var best := 0
	for j in range(1, mini(storeys.size(), _inside_n + 1)):
		if lp.y + 0.6 >= floor_y(j):
			best = j
	return best

## The way from `p0` on floor `k0` to `p1` on floor `k1`, inside this
## building, by its stairs; `ground` answers for the ground floor's legs
## (the street fight's own grid). Empty if there is no way.
func route(k0: int, p0: Vector3, k1: int, p1: Vector3, ground: Callable) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not interior:
		return out
	var k: int = k0
	var p: Vector3 = p0
	var first := true
	var guard := 0
	while k != k1 and guard < 20:
		guard += 1
		var fp: PackedVector3Array
		if k < k1:
			fp = flight_points(k)
		else:
			fp = flight_points(k - 1)
			fp.reverse()
		if first:
			# into the stairwell by its door: the route grid's cells are
			# a metre across, the landings hardly more, and a point on a
			# landing taken to the nearest free cell was as often as not
			# the far side of the stairwell's wall
			var dp: PackedVector3Array = door_points(k, fp[0])
			out.append_array(_leg(k, p, dp[1], ground))
			out.append(dp[0])
			first = false
		# and from one flight onto the next across the landing they share
		out.append_array(fp)
		p = fp[fp.size() - 1]
		k += 1 if k < k1 else -1
	if first:
		out.append_array(_leg(k, p, p1, ground))
		return out
	var dp2: PackedVector3Array = door_points(k, p)
	out.append(dp2[0])
	out.append(dp2[1])
	out.append_array(_leg(k, dp2[1], p1, ground))
	return out

## The way through the stairwell's wall on floor `k` from the landing at
## `at` (the world): a step inside it and a step outside, the world.
func door_points(k: int, at: Vector3) -> PackedVector3Array:
	var lp: Vector3 = frame.affine_inverse() * at
	var s_here: float = lp.x if bool(core["along_x"]) else lp.z
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	# the ground floor's only way in is at the near landing
	var near: bool = k == 0 or absf(s_here - (s_a + LAND * 0.5)) < absf(s_here - (s_b - LAND * 0.5))
	var gs: float = s_a + LAND * 0.5 if near else s_b - LAND * 0.5
	var y: float = floor_y(k)
	var out := PackedVector3Array()
	out.append(frame * core_point(gs, 2.0 * LANE - 0.55, y))
	out.append(frame * core_point(gs, 2.0 * LANE + CORE_T + 1.2, y))
	return out

func _leg(k: int, a: Vector3, b: Vector3, ground: Callable) -> PackedVector3Array:
	if k == 0:
		return ground.call(a, b)
	var g: AStarGrid2D = _grid(k)
	if g == null:
		return PackedVector3Array()
	var ca: Vector2i = _grid_cell(a, g)
	var cb: Vector2i = _grid_cell(b, g)
	ca = _grid_free(g, ca)
	cb = _grid_free(g, cb)
	if ca.x < 0 or cb.x < 0:
		return PackedVector3Array()
	var cells: PackedVector2Array = g.get_point_path(ca, cb, true)
	var out := PackedVector3Array()
	var y: float = floor_y(k)
	for c in cells:
		out.append(frame * Vector3(-half.x + (c.x + 0.5) * GRID, y, -half.y + (c.y + 0.5) * GRID))
	out.append(b)
	return out

## A floor's route grid, half a metre to a cell, in the building's frame:
## solid wherever a man would walk into a wall -- every wall and partition
## standing on the floor, drawn into it grown by a man's width -- and over
## the stairwell's lanes, which are the stairs and not the floor. Drawn from
## the storey's own parts, not asked of the obstacle field cell by cell.
const GRID := 0.5
const GRID_BODY := 0.42
func _grid(k: int) -> AStarGrid2D:
	if _grids.has(k):
		return _grids[k]
	if k <= 0 or k >= storeys.size():
		return null
	var g := AStarGrid2D.new()
	var nx: int = ceili(half.x * 2.0 / GRID)
	var nz: int = ceili(half.y * 2.0 / GRID)
	g.region = Rect2i(0, 0, nx, nz)
	g.cell_size = Vector2.ONE
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var fy: float = floor_y(k)
	var solid: Array = []
	solid.append(_rect_of(_core_box(float(core["s_a"]) + LAND, float(core["s_b"]) - LAND,
		0.0, 2.0 * LANE, 0.0, 1.0)).grow(0.15))
	if core.has("shaft"):
		solid.append(_rect_of(_core_box(float(core["shaft"]["s0"]), float(core["shaft"]["s1"]),
			0.0, SHAFT, 0.0, 1.0, true)).grow(0.1))
	for p in (storeys[k] as Dictionary)["parts"]:
		if not bool(p[3]) or not (String(p[4]) in ["wall", "inner", "furn"]):
			continue
		var size: Vector3 = p[0]
		var mid: Vector3 = p[1]
		var lo: float = mid.y - size.y * 0.5
		var hi: float = mid.y + size.y * 0.5
		if lo > fy + 1.8 or hi < fy + 0.05:
			continue
		var fg: Dictionary = _frac_of(p)
		if not fg.is_empty():
			# a wall with holes in it: only what is standing, at a man's height
			var cs := Vector3(float(fg["du"]), float(fg["dv"]), float(fg["T"]))
			var cs3: Vector3 = cs if bool(fg["is_x"]) else Vector3(cs.z, cs.y, cs.x)
			for ci in (fg["ch"] as Array).size():
				var c: Array = fg["ch"][ci]
				var cm: Vector3 = _piece_mid(p, fg, ci)
				if not bool(c[0]) or cm.y - cs.y * 0.5 > fy + 1.8 or cm.y + cs.y * 0.5 < fy + 0.05:
					continue
				solid.append(Rect2(cm.x - cs3.x * 0.5, cm.z - cs3.z * 0.5, cs3.x, cs3.z).grow(GRID_BODY))
			continue
		solid.append(Rect2(mid.x - size.x * 0.5, mid.z - size.z * 0.5, size.x, size.z).grow(GRID_BODY))
	# the outside walls' inner faces, all round
	var inner := Rect2(-half.x + TownSet.WALL_T + GRID_BODY, -half.y + TownSet.WALL_T + GRID_BODY,
		(half.x - TownSet.WALL_T - GRID_BODY) * 2.0, (half.y - TownSet.WALL_T - GRID_BODY) * 2.0)
	for i in nx:
		for j in nz:
			var q := Vector2(-half.x + (i + 0.5) * GRID, -half.y + (j + 0.5) * GRID)
			var is_solid: bool = not inner.has_point(q)
			if not is_solid:
				for rv in solid:
					if (rv as Rect2).has_point(q):
						is_solid = true
						break
			g.set_point_solid(Vector2i(i, j), is_solid)
	_grids[k] = g
	return g

func _grid_cell(p: Vector3, g: AStarGrid2D) -> Vector2i:
	var lp: Vector3 = frame.affine_inverse() * p
	return Vector2i(clampi(int(floor((lp.x + half.x) / GRID)), 0, g.region.size.x - 1),
		clampi(int(floor((lp.z + half.y) / GRID)), 0, g.region.size.y - 1))

func _grid_free(g: AStarGrid2D, c: Vector2i) -> Vector2i:
	if not g.is_point_solid(c):
		return c
	# the nearest free cell, not the first found
	for r in range(1, 4):
		var best := Vector2i(-1, -1)
		var bd := 1e9
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var q := c + Vector2i(di, dj)
				if g.region.has_point(q) and not g.is_point_solid(q) and di * di + dj * dj < bd:
					bd = di * di + dj * dj
					best = q
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

## Somewhere to stand at a window on an upper floor, looking out: [world
## spot, outward normal] or empty.
func window_spot(rng: RandomNumberGenerator) -> Array:
	if not interior or storeys.size() < 2:
		return []
	for _tries in 6:
		var k: int = rng.randi_range(1, mini(_inside_n, storeys.size() - 1))
		if k >= windows.size() or (windows[k] as Array).is_empty():
			continue
		var w: Array = (windows[k] as Array)[rng.randi() % (windows[k] as Array).size()]
		var spot: Vector3 = frame * (w[0] as Vector3)
		# still a floor there, with nothing standing in it
		if Obstacles.blocks(spot + Vector3(0, 0.15, 0), 0.3) >= 0:
			continue
		if Obstacles.floor_under(spot.x, spot.z, spot.y + 0.3) < spot.y - 0.5:
			continue
		return [spot, frame.basis * (w[1] as Vector3)]
	return []

## The stairs are gone, and with them every way up: whatever comes down.
func _break_core() -> void:
	if not interior and _ramps.is_empty():
		return
	interior = false
	for r in _ramps:
		Obstacles.remove_ramp(int(r))
	_ramps.clear()
	_grids.clear()
	for k in storeys.size():
		var changed := false
		for p in (storeys[k] as Dictionary)["parts"]:
			if String(p[4]) == "stair" and bool(p[3]):
				p[3] = false
				changed = true
		if changed:
			_draw(k)
	if is_instance_valid(lift):
		lift.break_down()

## The glass of storey `k`'s windows near a blast (its frame) goes. All of a
## storey's panes are one mesh: they go together.
func _unglaze(k: int, lp: Vector3, r: float) -> void:
	var mv: Variant = (storeys[k] as Dictionary)["mesh"]
	if not is_instance_valid(mv):
		return
	var mi: MeshInstance3D = mv
	var lo: float = _floor_y(k)
	if lp.y < lo - r or lp.y > lo + float((storeys[k] as Dictionary)["h"]) + r:
		return
	for ch in mi.get_children():
		if ch.name.begins_with("Pane"):
			if is_inside_tree():
				Sfx.play_at(get_tree().current_scene, "glass", frame * lp, -4.0, 1.0, 90.0)
			ch.queue_free()
