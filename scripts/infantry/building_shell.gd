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
	if tall():
		_columns(parts, _gfy, _plan_base - frame.origin.y)
		if core.is_empty():
			_draw(0)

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
	finish_opening()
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
	if tall():
		# (from the foot of the slab, not the top of it: a column goes up through the floors,
		# and with a floor blown out from round it there was a hand's breadth of air in it)
		_columns(parts, y0, wall_top, plan)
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
	for pn in panes:
		Glass.window(mi, frame, pn[0], pn[1], float(pn[2]), float(pn[3]) * 0.5, _office())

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
	(storeys[k] as Dictionary).erase("stale")
	(storeys[k] as Dictionary).erase("standing")
	var _pf := Sim.prof_at()
	_draw_now(k)
	var mv: Variant = (storeys[k] as Dictionary)["mesh"]
	if is_instance_valid(mv):
		Glass.look_to(mv as Node)
	Sim.prof_end(&"town.draw", _pf)
	# its floor is the ceiling of the one under it
	if not lamps.is_empty():
		if _bare.is_empty():
			_drop_lamps.call_deferred()
		_bare[k] = true
		_bare[k - 1] = true

## Storey `k` has changed: drawn again, once, at the end of the tick, after whatever
## else is being done to the building in it. A shell that opened a wall, cracked the
## ones beside it and brought down what hung from them drew the storey for each, and
## two rounds into one wall drew it twice.
var _drawing_due := false
## How high up the building the last blast was, in its frame.
var _struck_y := 0.0

func _redraw(k: int) -> void:
	(storeys[k] as Dictionary)["stale"] = true
	(storeys[k] as Dictionary).erase("standing")
	if not _drawing_due:
		_drawing_due = true
		_draw_next.call_deferred()

## The storey nearest the blast, of those waiting to be drawn, and the next of them
## a tick later. A shell reaches three or four of them, and drawing them all was a
## third of what it cost the frame it went off in; the last of them is still drawn
## well inside its flash.
func _draw_next() -> void:
	_drawing_due = false
	if not is_inside_tree() or (not is_ruin and Obstacles.gone(block_id)):
		return                      # down, and about to be cleared away
	var first := -1
	var off := INF
	var waiting := 0
	for k in storeys.size():
		if (storeys[k] as Dictionary).has("stale"):
			waiting += 1
			var d: float = absf(_floor_y(k) + float((storeys[k] as Dictionary)["h"]) * 0.5 - _struck_y)
			if d < off:
				off = d
				first = k
	if first < 0:
		return
	_draw(first)
	if waiting > 1:
		_drawing_due = true
		get_tree().physics_frame.connect(_draw_next, CONNECT_ONE_SHOT)

## All that is waiting to be drawn, now: before something that goes by what is
## drawn (`_topple`).
func _draw_stale() -> void:
	if not is_ruin and Obstacles.gone(block_id):
		return
	for k in storeys.size():
		if (storeys[k] as Dictionary).has("stale"):
			_draw(k)

## A box into a mesh being made: one box, made once (`MeshKit.box`), stretched
## and put where it goes. Made corner by corner for every length of wall, a big
## building being opened was thirty milliseconds, most of it this.
static var _box_v := PackedVector3Array()
static var _box_n := PackedVector3Array()

static func _stamp(vv: PackedVector3Array, nn: PackedVector3Array, size: Vector3, mid: Vector3) -> void:
	_one_box()
	vv.append_array(Transform3D(Basis.from_scale(size), mid) * _box_v)
	nn.append_array(_box_n)

static func _one_box() -> void:
	if _box_v.is_empty():
		var st := MeshKit.begin()
		MeshKit.box(st, Vector3.ONE, Vector3.ZERO)
		var a: Array = st.commit_to_arrays()
		_box_v = a[Mesh.ARRAY_VERTEX]
		_box_n = a[Mesh.ARRAY_NORMAL]

func _draw_now(k: int) -> void:
	var s: Dictionary = storeys[k]
	# untyped first: a freed node put in a typed var is an error, not a null
	var mv: Variant = s["mesh"]
	if not is_instance_valid(mv):
		return
	var mi: MeshInstance3D = mv
	# the size and the middle of every box there is to it, by turns
	var plain := PackedVector3Array()
	# broken-up walls from what each last drew of itself (`_piece_arrays`)
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var cv := PackedVector3Array()
	var cnm := PackedVector3Array()
	var cuv := PackedVector2Array()
	# what is in it, and the floors over its slabs (`_draw_furn`)
	var within: Array = []
	for p in s["parts"]:
		if not bool(p[3]):
			continue
		if String(p[4]) in ["furn", "slab"]:
			within.append(p)
		if String(p[4]) in ["column", "stump"] and (p[5] as Dictionary).has("left"):
			_draw_column(mi, p)
			continue
		var fr: Dictionary = _frac_of(p)
		if not fr.is_empty():
			var arr: Array = _piece_arrays(p, fr)
			pv.append_array(arr[0])
			pn.append_array(arr[1])
			cv.append_array(arr[2])
			cnm.append_array(arr[3])
			cuv.append_array(arr[4])
			continue
		if String(p[4]) == "stair":
			# drawn step by step, where it has been carried to
			var shift: float = (p[1] as Vector3).y - float((p[5] as Dictionary)["y"])
			for b in (p[5] as Dictionary)["steps"]:
				plain.append(b[0])
				plain.append((b[1] as Vector3) + Vector3(0, shift, 0))
			continue
		# Furniture is drawn by `Furnish` as what it is, in the storey's
		# "Furniture" mesh. Boxed here as well, its bounding box was drawn in
		# the wall's material face to face with it, and the two fought.
		if String(p[4]) == "furn":
			continue
		var size: Vector3 = p[0]
		var mid: Vector3 = p[1]
		# what stands on the ground goes a little way into it
		var deep: float = TownSet.DEEP if mid.y - size.y * 0.5 <= 0.05 else 0.0
		plain.append(size + Vector3(0, deep, 0))
		plain.append(mid - Vector3(0, deep * 0.5, 0))
	var am: ArrayMesh = null
	if not plain.is_empty() or not pv.is_empty():
		_one_box()
		var stamped: Array = Sim.native.stamped(_box_v, _box_n, plain)
		var vv: PackedVector3Array = stamped[0]
		var nn: PackedVector3Array = stamped[1]
		vv.append_array(pv)
		nn.append_array(pn)
		am = _array_mesh(vv, nn, mat)
	mi.mesh = am
	if k > 0:
		mi.global_transform = frame
	_draw_furn(k, mi, within)
	# the cracks, over the face, as a mesh of their own
	var cn: Node = mi.get_node_or_null("Cracks")
	if not cv.is_empty():
		var cm: MeshInstance3D = cn as MeshInstance3D
		if cm == null:
			cm = MeshInstance3D.new()
			cm.name = "Cracks"
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(cm)
		cm.mesh = _array_mesh(cv, cnm, _cracks(), cuv)
	elif cn != null:
		cn.queue_free()

## A blast at `at`, `r` across: every bay of wall it reaches goes, and any
## storey left with too little wall comes down. Returns how many bays went.
##
## `power`: how hard it goes off, where that is more than the hole it makes in
## a wall -- a shell bursts through a small one -- for the columns.
func blast(at: Vector3, r: float, power := -1.0) -> int:
	if not is_ruin and Obstacles.gone(block_id):
		return 0
	# the doors near it off their hinges, whatever the walls do
	Door.blast(at, r)
	var lp: Vector3 = frame.affine_inverse() * at
	# not near it at all
	if absf(lp.x) > half.x + r or absf(lp.z) > half.y + r:
		return 0
	if _toppling or _wait_for_it(blast.bind(at, r, power)):
		return 0
	_struck_y = lp.y
	# reaching above the ground floor: the storeys over it are built now --
	# in a tower, only as far up as the blast reaches (`extend_to`), and not
	# at all far above what has been built: fifty floors of walls put up for
	# one rocket into the fiftieth were thousands of boxes in one frame
	if not is_ruin and lp.y + r > _built_top - 0.2:
		if tall() and interior and not upper:
			var want: int = _storey_at(lp.y + r) + 1
			if want > _inside_n + REACH_BUILD:
				Effects.dust(get_tree().current_scene, at, clampf(r, 1.5, 4.0))
				return 0
			if want <= _plan_n - 1:
				extend_to(want)
			else:
				extend_to(_plan_n - 1)
				ensure_upper()
		else:
			ensure_upper()
	var world: Node = get_tree().current_scene
	# whoever brought it down is who killed anyone under it
	if Effects.credit != null:
		_crusher = Effects.credit
	for f in lamps:
		if is_instance_valid(f) and (f as Node3D).position.distance_to(lp) < r + 1.0:
			Furnish.douse(f)
	_lumps_left = BLAST_LUMPS
	var gone := 0
	var stairs_hit := false
	var holed := false
	# as far as it does anything: to a wall already broken up, or to a column
	var most: float = maxf(r * CRACK_REACH, maxf(power, r) * COLUMN_REACH)
	for k in storeys.size():
		var s: Dictionary = storeys[k]
		var span: Vector2 = _reach_up(s)
		if span.x > lp.y + most or span.y < lp.y - most:
			continue
		var changed := false
		var stumps: Array = []
		for p in s["parts"]:
			# most of a storey is nowhere near it
			var off: Vector3 = (lp - (p[1] as Vector3)).abs() - (p[0] as Vector3) * 0.5
			if off.x > most or off.y > most or off.z > most:
				continue
			if bool(p[3]) and String(p[4]) == "stair" and _dist(lp, p[0], p[1]) < r * 0.7:
				stairs_hit = true
			if bool(p[3]) and String(p[4]) == "column":
				var took: int = _hit_column(k, p, lp, maxf(power, r), r, world)
				changed = changed or took > 0
				if took == 2:
					gone += 1
					_rubble(world, p[0], p[1], lp)
					stumps.append_array(_stumps(k, p, lp.y))
				continue
			if bool(p[3]) and String(p[4]) == "stump":
				if _dist(lp, p[0], p[1]) < r * 0.6:
					_kill_part(p)
					_rubble(world, p[0], p[1], lp)
					changed = true
					gone += 1
				else:
					_blast_cover(k, p, lp, r, world)
				continue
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
				gone += _blast_part(p, lp, r, world)
				changed = true
				holed = true
				continue
			changed = true
			gone += 1
			_kill_part(p)
			_rubble(world, p[0], p[1], lp)
		(s["parts"] as Array).append_array(stumps)
		if changed:
			_grids.erase(k)
			_redraw(k)
			if k > 0:
				_unglaze(k, lp, r + 3.0)
	if gone > 0 or holed:
		# what the blast took out from under or over the walls round it
		gone += _unhang(lp, r, world)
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
	if _wait_for_it(undermine.bind(at, r)):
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
		# be there to be held up, or to come down -- but a tower comes down
		# whole (`_topple`), and has no need of its floors built for it
		if not tall():
			ensure_upper()
		# A face that has lost most of its footing cannot stand on the rest:
		# that side goes, and the building with it.
		# (Not one on columns: their footings go down past any crater.)
		if not tall() and _worst_face() >= FACE_GIVE:
			for p in s["parts"]:
				if bool(p[3]) and String(p[4]) in ["wall", "inner"]:
					_kill_part(p)
		_redraw(0)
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
	if _standing(k).x >= 0.0:
		return COLUMN_NEED
	return minf(1.0 - GIVE + LOAD * float(_over(k)), NEED_MAX)

## How many storeys stand on storey `k`: in a tower not yet built up, the
## block over the floors there are is all of the rest of them.
func _over(k: int) -> int:
	if tall() and not upper:
		return maxi(_plan_n - k, storeys.size() - 1 - k)
	return storeys.size() - 1 - k

## Any storey without enough wall left to hold up what is over it comes down,
## the lowest first, and then -- when what it held up has landed -- anything
## that landing has left too weak, and so on down: a building that loses a
## floor low down pancakes, as they do.
func _settle() -> void:
	if _settling or _toppling:
		return
	finish_opening()
	for k in storeys.size():
		if Obstacles.gone(block_id):
			return
		if _left(k) >= _need(k):
			continue
		if tall() and _over(k) >= TOPPLE_MIN:
			_topple(k)
			return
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
	return _standing(k).y

## What is standing of storey `k`: of its columns, below nought if it has none, and
## of all that holds it up. Kept with it until something in it changes (`_redraw`):
## every storey was gone through for each piece that a round knocked out of any of
## them (`_settle`).
func _standing(k: int) -> Vector2:
	var s: Dictionary = storeys[k]
	if not s.has("standing"):
		var cols: float = _column_up(k)
		var walls: float = _walls_left(k)
		s["standing"] = Vector2(cols, walls if cols < 0.0 else COLUMN_SHARE * cols + (1.0 - COLUMN_SHARE) * walls)
	return s["standing"]

func _walls_left(k: int) -> float:
	var all := 0.0
	var up := 0.0
	for p in (storeys[k] as Dictionary)["parts"]:
		if String(p[4]) != "wall":
			continue
		var a: float = (p[0] as Vector3).x * (p[0] as Vector3).y + (p[0] as Vector3).z * (p[0] as Vector3).y
		all += a
		up += a * _frac_up(p)
	if all > 0.0:
		return up / all
	# One that has come down onto another with no wall left in either has
	# nothing to hold it up. It was taken for whole, and lay there as a floor.
	return 0.0 if bool((storeys[k] as Dictionary).get("fell", false)) else 1.0

# ------------------------------------------------------------ the columns
## A building of more than a few storeys stands on concrete columns up through
## the middle of it, not on its outside walls: they carry most of it, and what
## opens a wall up -- a grenade, a light rocket -- does not touch them. On its
## walls alone a skyscraper came down to a man with a grenade launcher walking
## round it.
const COLUMN := 1.0             # how thick
## What one takes, in the units of `_hit_column`: two charges of C4 against
## it, two or three tank shells, one heavy missile close by.
const COLUMN_HP := 300.0
## How much further than it makes a hole in a wall a blast reaches a column.
const COLUMN_REACH := 1.15
## A blast that comes to less than this at the column only scorches it.
const COLUMN_SCORCH := 60.0
## The share of a storey the columns hold up, the walls the rest, and what it
## needs of the two together: the columns hold it with every wall gone, the
## walls do not without a good few of the columns.
const COLUMN_SHARE := 0.7
const COLUMN_NEED := 0.5

## The columns of a floor, from `lo` to `hi`: two rows down the middle, one over the
## other all the way up.
func _columns(parts: Array, lo: float, hi: float, plan: Array = []) -> void:
	var yaw: float = frame.basis.get_euler().y
	var h := COLUMN * 0.5
	if core.is_empty():
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var size0 := Vector3(COLUMN, hi - lo, COLUMN)
				var mid0 := Vector3(sx * half.x * 0.35, (lo + hi) * 0.5, sz * half.y * 0.35)
				parts.append([size0, mid0, _box(size0, mid0, yaw), true, "column", {}, COLUMN_HP])
		return
	var up: Array = []
	for at: Vector2 in _column_spots():
		var sv: float = at.x
		if _in_doorway(plan, sv, at.y):
			# no room for that door anywhere else along its wall (`_doors_past_columns`)
			sv = _column_spot(at.x, at.y, up, plan)
			if is_nan(sv):
				continue
		up.append(Vector2(sv, at.y))
		var b: Array = _core_box(sv - h, sv + h, at.y - h, at.y + h, lo, hi)
		parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "column", {}, COLUMN_HP])

## Where they stand on every floor: how far along the stair wall, and how far in from it.
var _spots: Array = []

func _column_spots() -> Array:
	if _spots.is_empty():
		var run: float = core["run"]
		var dc: float = (2.0 * LANE + CORE_T + float(core["depth"])) * 0.5
		var n: int = clampi(roundi(run * 2.0 / 7.5), 3, 6)
		for row: float in [dc - 1.55, dc + 1.55]:
			for i in n:
				var sv: float = _column_spot(lerpf(-run * 0.74, run * 0.74, float(i) / float(n - 1)), row, _spots, [])
				if not is_nan(sv):
					_spots.append(Vector2(sv, row))
	return _spots

## The nearest place to `s` along row `row` for a column: clear of the stairs, the lift, the
## others `up` already and the doors of `plan`. NAN if there is none.
func _column_spot(s: float, row: float, up: Array, plan: Array) -> float:
	var h := COLUMN * 0.5
	for off: float in [0.0, 1.7, -1.7, 2.8, -2.8]:
		var sv: float = s + off
		if absf(sv) > float(core["run"]) - TownSet.WALL_T - 1.6 or _in_doorway(plan, sv, row):
			continue
		var rc: Rect2 = _rect_of(_core_box(sv - h, sv + h, row - h, row + h, 0.0, 1.0))
		var free := true
		for q: Rect2 in _core_rects():
			free = free and not q.intersects(rc)
		for o: Vector2 in up:
			free = free and (absf(o.x - sv) >= COLUMN + 0.9 or absf(o.y - row) >= COLUMN + 0.9)
		if free:
			return sv
	return NAN

## The doorways of `plan` moved along their walls out of the way of the columns, as little as
## does it.
##
## The columns were moved out of the way of the doors, each floor's to suit that floor: most of those upstairs
## stood a metre or two to one side of the ones under them, and with the floor gone from between
## them, on nothing.
func _doors_past_columns(plan: Array) -> Array:
	if not tall():
		return plan
	for w: Array in plan:
		var cross: bool = String(w[0]) == "cross"
		var line: float = w[1]
		var gaps: Array = w[4]
		for i in gaps.size():
			var g: float = float(gaps[i]) if cross else float(gaps[i][0])
			var wide: float = DOOR_GAP * 0.5 if cross else float(gaps[i][1])
			# from where to where the middle of it can go: the wall, less what comes up against it
			var lo: float = float(w[2]) + wide + 0.35
			var hi: float = float(w[3]) - wide - 0.35
			# and where along that it cannot
			var shut: Array = []
			for at: Vector2 in _column_spots():
				if absf((at.x if cross else at.y) - line) < 1.6:
					var c: float = at.y if cross else at.x
					shut.append(Vector2(c, wide + COLUMN * 0.5 + 0.21))
			if not cross:
				for o: Array in plan:
					if String(o[0]) == "cross" and (absf(float(o[2]) - line) < 0.1 or absf(float(o[3]) - line) < 0.1):
						if float(o[1]) < g:
							lo = maxf(lo, float(o[1]) + wide + 0.2)
						else:
							hi = minf(hi, float(o[1]) - wide - 0.2)
				if core.has("shaft") and line > (2.0 * LANE + CORE_T + float(core["depth"])) * 0.5:
					var s0: float = core["shaft"]["s0"]
					var s1: float = core["shaft"]["s1"]
					shut.append(Vector2((s0 + s1) * 0.5, (s1 - s0) * 0.5 + 0.2 + DOOR_GAP))
			var best := NAN
			var tries: Array = [g]
			for z: Vector2 in shut:
				tries.append_array([z.x - z.y - 0.001, z.x + z.y + 0.001])
			for t: float in tries:
				var free: bool = t >= lo and t <= hi
				for z: Vector2 in shut:
					free = free and absf(t - z.x) >= z.y
				if free and (is_nan(best) or absf(t - g) < absf(best - g)):
					best = t
			if not is_nan(best):
				if cross:
					gaps[i] = best
				else:
					gaps[i][0] = best
	return plan

## Whether a column at (s, d) would stand in the way of a door in the walls of
## a floor laid out as `plan` (`_room_plan`).
static func _in_doorway(plan: Array, s: float, d: float) -> bool:
	for w in plan:
		for g in w[4]:
			if String(w[0]) == "cross":
				if absf(s - float(w[1])) < 1.6 and absf(d - float(g)) < DOOR_GAP * 0.5 + COLUMN * 0.5 + 0.2:
					return true
			elif absf(d - float(w[1])) < 1.6 \
					and absf(s - float(g[0])) < float(g[1]) + COLUMN * 0.5 + 0.2:
				return true
	return false

## How much of storey `k`'s columns are standing, 0 to 1; -1 where it has none.
func _column_up(k: int) -> float:
	var n := 0
	var up := 0
	for p in (storeys[k] as Dictionary)["parts"]:
		if String(p[4]) == "column":
			n += 1
			up += 1 if bool(p[3]) else 0
	return float(up) / float(n) if n > 0 else -1.0

## A blast of `power` metres at `lp` against storey `k`'s column `p`: by the cube of its
## size, falling away with distance. 0 nothing it feels, 1 the weaker for it, 2 gone.
## `r` is the hole the blast makes in a wall, which is what the cover of it goes by.
func _hit_column(k: int, p: Array, lp: Vector3, power: float, r: float, world: Node) -> int:
	# down to its core it is that much further off
	var size: Vector3 = p[0]
	if float(p[6]) <= COLUMN_HP * 0.6:
		size *= Vector3(0.74, 1.0, 0.74)
	var d: float = _dist(lp, size, p[1]) / (power * COLUMN_REACH)
	var hurt: float = pow(power, 3.0) * (1.0 - d) * (1.0 - d) if d < 1.0 else 0.0
	var took := 0
	if hurt >= COLUMN_SCORCH:
		took = 1
		p[6] = float(p[6]) - hurt
		if float(p[6]) <= 0.0:
			_kill_part(p)
			return 2
	_blast_cover(k, p, lp, r, world)
	return took

# A column shows what is done to it as the walls do. It is a core with a cover on it: the
# cover comes off in pieces, under rounds as under a blast, and whatever goes on hitting
# there eats into the core and lays its bars bare. It was a box that nothing marked until
# it vanished, in a room with its walls in tatters.
#
# None of which is what holds the building up: that is what is left of it in p[6], which
# only a blast takes from (`_hit_column`), and which shows as well -- the less there is, the
# more of the column round where it was hit is down to a wasted core.
#
# Its cover is kept with it, in p[5], from the first thing that marks it (`_cover_of`), and
# it is drawn by itself from then on, so that a machine gun at work on one is a few hundred
# triangles made again for each piece it takes off and not the whole of the storey.

## How thick the cover is, and how big the pieces are that it comes off in.
const COVER := 0.12
const COVER_BIT := 0.36
## What it takes to have one off: two or three rounds of a machine gun, half a dozen of a
## rifle's. And how much more in the same place eats the core as far in as it goes.
const COVER_HP := 45.0
const CORE_HP := 300.0
const CORE_BITE := 0.17

## Which way each of its sides looks, in the building's frame. The two across x have its
## corners, and the two across z are what is between them.
const COVER_OUT: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]

## The columns there is a piece off: box id -> [the building, its part]. What comes at one is
## stopped by what is left of it and not by its box (`core_met`, `Furnish.segment`).
static var bared := {}

static func _side_long(s: int) -> float:
	return COLUMN if s < 2 else COLUMN - COVER * 2.0

## The cover of column `p`, cut up where nothing has touched it yet: the same pieces on
## every machine, for being laid out from where it stands.
func _cover_of(p: Array) -> Dictionary:
	var c: Dictionary = p[5]
	if c.has("left"):
		return c
	var mid: Vector3 = p[1]
	var high: float = (p[0] as Vector3).y
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("c%d:%d:%d:%d:%d" % [roundi(mid.x * 20.0), roundi(mid.y * 20.0), roundi(mid.z * 20.0),
		roundi(block_at.x), roundi(block_at.z)])
	var up: int = maxi(1, roundi(high / COVER_BIT))
	var across := PackedInt32Array()
	var outline := PackedVector2Array()
	var seeds := PackedInt64Array()
	for s in 4:
		across.append(roundi(_side_long(s) / COVER_BIT))
		_cut_up(_side_long(s), high, across[s], up, rng, outline, seeds)
	var left := PackedFloat64Array()
	left.resize(seeds.size())
	left.fill(COVER_HP)
	var cracked := PackedFloat64Array()
	cracked.resize(seeds.size())
	# `left`: what each piece has still to take; under nought, what the core behind has had
	# since. `broken`: whether it ends short, at its foot and at its head (`_stumps`).
	c["up"] = up
	c["across"] = across
	c["outline"] = outline
	c["seeds"] = seeds
	c["left"] = left
	c["cracked"] = cracked
	c["broken"] = [false, false]
	return c

## The piece of cover at `q`, from the middle of a column `high`, or the one that was there.
static func _cover_at(c: Dictionary, q: Vector3, high: float) -> int:
	var core_half: float = COLUMN * 0.5 - COVER
	var by_x: bool = absf(q.x) >= absf(q.z) if maxf(absf(q.x), absf(q.z)) <= core_half else absf(q.x) > core_half
	var s: int = (0 if q.x > 0.0 else 1) if by_x else (2 if q.z > 0.0 else 3)
	var across: PackedInt32Array = c["across"]
	var from := 0
	for i in s:
		from += across[i]
	var up: int = c["up"]
	var u: float = (q.z if s < 2 else q.x) / _side_long(s) + 0.5
	return from * up + clampi(floori((q.y / high + 0.5) * float(up)), 0, up - 1) * across[s] \
		+ clampi(floori(u * float(across[s])), 0, across[s] - 1)

## Where piece `ci` of column `p`'s cover is: its middle, in the building's frame, and the
## side it is on.
static func _cover_place(p: Array, c: Dictionary, ci: int) -> Array:
	var across: PackedInt32Array = c["across"]
	var up: int = c["up"]
	var s := 0
	while ci >= across[s] * up:
		ci -= across[s] * up
		s += 1
	var u: float = _side_long(s) * ((float(ci % across[s]) + 0.5) / float(across[s]) - 0.5)
	var v: float = (p[0] as Vector3).y * ((floorf(float(ci) / float(across[s])) + 0.5) / float(up) - 0.5)
	return [(p[1] as Vector3) + COVER_OUT[s] * (COLUMN - COVER) * 0.5 \
		+ (Vector3(0, v, u) if s < 2 else Vector3(u, v, 0)), s]

## How far in the core is eaten behind a piece with `left` left.
static func _eaten(left: float) -> float:
	return clampf(-left / CORE_HP, 0.0, 1.0) * CORE_BITE

## `amount` of a round's wear at `lp` on column `p`, going `ldir`.
func _chip_column(k: int, p: Array, lp: Vector3, ldir: Vector3, amount: float, world: Node) -> void:
	var c: Dictionary = _cover_of(p)
	var ci: int = _cover_at(c, lp - (p[1] as Vector3), (p[0] as Vector3).y)
	var left: PackedFloat64Array = c["left"]
	var cracked: PackedFloat64Array = c["cracked"]
	var was: float = left[ci]
	left[ci] = maxf(was - amount, -CORE_HP)
	var redraw: bool = not c.has("mi")
	if was > 0.0:
		var step: int = int(cracked[ci] * 4.0)
		cracked[ci] = clampf(1.0 - left[ci] / COVER_HP, cracked[ci], 1.0)
		redraw = redraw or int(cracked[ci] * 4.0) != step
		if left[ci] <= 0.0:
			_shed(p, c, ci, world, ldir)
			redraw = true
	elif int(_eaten(was) * 40.0) != int(_eaten(left[ci]) * 40.0):
		redraw = true
	if redraw:
		_redraw_column(k, p)

## A blast `r` across at `lp`: the cover of column `p` off where it reaches, on the side of
## it that it is on, and cracked beyond that; the core behind the nearest of it bitten into.
func _blast_cover(k: int, p: Array, lp: Vector3, r: float, world: Node) -> void:
	if _dist(lp, p[0], p[1]) > r * 1.1:
		return
	var c: Dictionary = _cover_of(p)
	var left: PackedFloat64Array = c["left"]
	var cracked: PackedFloat64Array = c["cracked"]
	# how much of its strength has gone, and how far up and down from here that shows
	var lost: float = 1.0 - float(p[6]) / COLUMN_HP if p.size() > 6 else 0.0
	var waist: float = (p[0] as Vector3).y * lost * 0.5
	var n := 0
	for ci in left.size():
		var place: Array = _cover_place(p, c, ci)
		var from: Vector3 = lp - (place[0] as Vector3)
		var d: float = from.length()
		if from.dot(COVER_OUT[place[1]]) < 0.0:
			d *= 1.6                # in the shelter of the rest of it
		var was: float = left[ci]
		if d < r * 0.65:
			left[ci] = minf(was, 0.0) - CORE_HP * 0.6 * clampf(1.0 - d / (r * 0.45), 0.0, 1.0)
		elif d < r * 1.1 and was > 0.0:
			var near: float = 1.0 - (d - r * 0.65) / (r * 0.45)
			left[ci] = was - COVER_HP * 0.6 * near
			cracked[ci] = maxf(cracked[ci], 0.35 + 0.6 * near)
		if absf(from.y) < waist:
			left[ci] = minf(left[ci], -CORE_HP * lost * (1.0 - absf(from.y) / waist))
		left[ci] = maxf(left[ci], -CORE_HP)
		if was > 0.0 and left[ci] <= 0.0:
			_shed(p, c, ci, world, -from.normalized() * 0.5, n < 5)
			n += 1
	_redraw_column(k, p)

## Piece `ci` of column `p`'s cover off it, in flakes, out from the side it was on and
## after `push`.
func _shed(p: Array, c: Dictionary, ci: int, world: Node, push: Vector3, seen := true) -> void:
	if int(p[2]) >= 0:
		bared[int(p[2])] = [self, p]
	if not seen or world == null or _lumps_left <= 0:
		return
	_lumps_left -= 1
	var place: Array = _cover_place(p, c, ci)
	var at: Vector3 = frame * (place[0] as Vector3)
	var out: Vector3 = frame.basis * (COVER_OUT[place[1]] + push * 0.35)
	if world.get_tree().get_node_count_in_group("wreckage") < CHIP_LUMP_CAP:
		for i in 2:
			_shard(world, Vector3(randf_range(0.12, 0.26), randf_range(0.10, 0.22), randf_range(0.05, 0.10)),
				at + Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12), randf_range(-0.12, 0.12)),
				out * randf_range(0.8, 2.4) + Vector3(randf_range(-0.5, 0.5), randf_range(0.0, 1.6), randf_range(-0.5, 0.5)))
	Effects.dust(world, at + out * 0.1, 0.55)
	Sfx.play_at(world, "impact_hard", at, 0.0, randf_range(0.6, 0.85), 100.0)

## What is left of storey `k`'s column `p`, blown through at height `y`: a stump on the floor
## and another under the ceiling, broken off, with the bars hanging out of them. They hold
## nothing up, and go with the floor each is part of (`_stump_held`).
func _stumps(k: int, p: Array, y: float) -> Array:
	var mid: Vector3 = p[1]
	var lo: float = mid.y - (p[0] as Vector3).y * 0.5
	var hi: float = lo + (p[0] as Vector3).y
	# (a column begins at the foot of the slab it comes up through)
	var ground: float = lo + (SLAB if k > 0 else 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("s%d:%d:%d:%d:%d" % [roundi(mid.x * 20.0), roundi(mid.y * 20.0), roundi(mid.z * 20.0),
		roundi(block_at.x), roundi(block_at.z)])
	var yaw: float = frame.basis.get_euler().y
	var out: Array = []
	for end in 2:
		var rise: float = rng.randf_range(0.35, 0.7) * clampf((y - ground if end == 0 else hi - y) * 0.9, 0.35, 1.0)
		var from: float = lo if end == 0 else hi - rise
		var to: float = ground + rise if end == 0 else hi
		var size := Vector3(COLUMN, to - from, COLUMN)
		var at := Vector3(mid.x, (from + to) * 0.5, mid.z)
		var q: Array = [size, at, _box(size, at, yaw), true, "stump", {}]
		var c: Dictionary = _cover_of(q)
		c["broken"] = [end == 1, end == 0]
		var left: PackedFloat64Array = c["left"]
		var cracked: PackedFloat64Array = c["cracked"]
		for ci in left.size():
			# off along the break, most of it, and cracked through under that
			var off: float = absf((_cover_place(q, c, ci)[0] as Vector3).y - (to if end == 0 else from))
			if rng.randf() < 1.15 - off * 2.2:
				left[ci] = 0.0
			cracked[ci] = rng.randf_range(0.4, 1.0)
		bared[int(q[2])] = [self, q]
		out.append(q)
	return out

## Does stump `p` of storey `k` still have the floor it stands on, or hangs under, or the
## column that goes on from it beyond that?
func _stump_held(k: int, p: Array) -> bool:
	var at := Vector2((p[1] as Vector3).x, (p[1] as Vector3).z)
	var stands: bool = not bool(((p[5] as Dictionary)["broken"] as Array)[0])
	if stands and k == 0:
		return true
	var next: int = k - 1 if stands else k + 1
	var top: bool = next >= storeys.size()
	if top and not upper:
		return true                 # under the block
	for q in (storeys[k if stands or top else next] as Dictionary)["parts"]:
		if bool(q[3]) and String(q[4]) in ["slab", "roof"] and _rect_of(q).has_point(at):
			return true
	if not top:
		for q in (storeys[next] as Dictionary)["parts"]:
			if bool(q[3]) and String(q[4]) == "column" and _rect_of(q).has_point(at):
				return true
	return false

## How far along the line from `a` to `b` what is left of the column that is box `id` is met,
## between `t` where the line goes into the box and `out` where it leaves it: its cover, or
## its core where that has gone. More than 1 if it goes by, past a corner that has.
static func core_met(id: int, a: Vector3, b: Vector3, t: float, out: float) -> float:
	var sv: Variant = bared[id][0]
	if not is_instance_valid(sv):
		bared.erase(id)
		return t
	var p: Array = bared[id][1]
	var c: Dictionary = p[5]
	var left: PackedFloat64Array = c["left"]
	var high: float = (p[0] as Vector3).y
	var inv: Transform3D = (sv as BuildingShell).frame.affine_inverse()
	var o: Vector3 = inv * a - (p[1] as Vector3)
	var d: Vector3 = inv.basis * (b - a)
	var step: float = 0.03 / maxf(d.length(), 0.03)
	var core_half: float = COLUMN * 0.5 - COVER
	var x: float = t
	while x < minf(out, 1.0):
		var q: Vector3 = o + d * (x + step * 0.1)
		var in_by: float = core_half - maxf(absf(q.x), absf(q.z))
		var on: float = left[_cover_at(c, q, high)]
		if on > 0.0 or in_by >= _eaten(on):
			return x
		x += step
	return 2.0

## Storey `k`'s column `p` is to be drawn again, once, when this tick is over: by itself, or,
## the first time, out of the storey's own drawing (`_draw_now`).
var _cols_due: Array = []

func _redraw_column(k: int, p: Array) -> void:
	var c: Dictionary = p[5]
	if c.has("stale"):
		return
	c["stale"] = true
	if not is_instance_valid(c.get("mi")):
		_redraw(k)
		return
	if _cols_due.is_empty():
		_draw_columns.call_deferred()
	_cols_due.append(p)

func _draw_columns() -> void:
	for p: Array in _cols_due:
		var mv: Variant = (p[5] as Dictionary).get("mi")
		if bool(p[3]) and is_instance_valid(mv):
			_draw_column((mv as Node).get_parent() as MeshInstance3D, p)
	_cols_due.clear()

## Column `p` as it is now, on its storey's drawing `under`: what cover it has, the cracks in
## that, and the core and its bars where it has none. Put together by the extension
## (`walls.rs`).
func _draw_column(under: MeshInstance3D, p: Array) -> void:
	var c: Dictionary = p[5]
	var mid: Vector3 = p[1]
	var cm: MeshInstance3D = null
	var mv: Variant = c.get("mi")
	if is_instance_valid(mv) and (mv as Node).get_parent() == under:
		cm = mv
		if not c.has("stale") and (c["at"] as Vector3) == mid:
			return
	else:
		cm = MeshInstance3D.new()
		cm.name = "Column"
		under.add_child(cm)
		c["mi"] = cm
	c.erase("stale")
	c["at"] = mid
	var left: PackedFloat64Array = c["left"]
	var cracked: PackedFloat64Array = (c["cracked"] as PackedFloat64Array).duplicate()
	var eaten := PackedFloat64Array()
	for i in left.size():
		eaten.append(_eaten(left[i]))
		if left[i] <= 0.0:
			cracked[i] = -1.0
	var across: PackedInt32Array = c["across"]
	var high: float = (p[0] as Vector3).y
	var broken: Array = c["broken"]
	# (what stands on the ground goes a little way into it)
	var a: Array = Sim.native.broken_column(PackedFloat64Array([COLUMN, high, COVER, c["up"],
		across[0], across[1], across[2], across[3], TownSet.DEEP if mid.y - high * 0.5 <= 0.05 else 0.0,
		float(bool(broken[0])), float(bool(broken[1]))]), mid, c["outline"], cracked, c["seeds"], eaten)
	var am := ArrayMesh.new()
	for s: Array in [[a[0], a[1], null, null, mat], [a[2], a[3], a[4], null, _cracks()],
			[a[5], a[6], null, a[7], Furnish.material()]]:
		if (s[0] as PackedVector3Array).is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s[0]
		arrays[Mesh.ARRAY_NORMAL] = s[1]
		arrays[Mesh.ARRAY_TEX_UV] = s[2]
		arrays[Mesh.ARRAY_COLOR] = s[3]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		am.surface_set_material(am.get_surface_count() - 1, s[4])
	cm.mesh = am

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
	_dropped = true
	_power_out()
	# what is over it has to be there to come down
	ensure_upper()
	# and nothing goes up or down inside it any more
	_break_core()
	# its doors, and those of everything that comes down onto it, in pieces
	_smash_doors(_floor_y(k), INF)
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
		if String(p[4]) in ["wall", "inner", "column", "stump"]:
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
	# its glass goes with its walls, and its lamps with its ceiling
	_strip(k)
	_lower_indoors(h)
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
		(storeys[j] as Dictionary).erase("reach")
		_bring_down(j, h)
	for p in above["parts"]:
		if not bool(p[3]):
			continue
		if String(p[4]) == "slab" and int(p[2]) != block_id:
			_kill_part(p)
			continue
		keep.append(p)
	s["parts"] = keep
	s.erase("reach")
	s["fell"] = true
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
	var who: Array = Effects.on_foot(get_tree())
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

## The glass and the lamps of storey `k` gone with what they were fixed to:
## its walls and ceiling came down and left them hanging there in the air.
func _strip(k: int) -> void:
	var mv: Variant = (storeys[k] as Dictionary)["mesh"]
	if not is_instance_valid(mv):
		return
	Glass.shatter_on(mv as Node, false)
	for f in _lamps_on(mv as Node):
		f.queue_free()

## Storey `j` has come down by `h`, and what is fixed to it with it: its lamps,
## and its windows, which do not live through it. They hang on its drawing,
## which stays where it is and is drawn again lower down (`_draw`): left to
## themselves they stayed a storey up, over nothing.
func _bring_down(j: int, h: float) -> void:
	var mv: Variant = (storeys[j] as Dictionary)["mesh"]
	if not is_instance_valid(mv):
		return
	Glass.shatter_on(mv as Node, false)
	for f in _lamps_on(mv as Node):
		f.position.y -= h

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
	Obstacles.clear_falling(block_id)
	_break_core()
	_smash_doors(-INF, INF)
	# a tower that fell over is lying in the street, not standing in its dust
	CollapseDust.burst(get_tree().current_scene, frame, half, 0.0,
		14.0 if _fell_over else _block_h * 0.6, 1.0)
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
## (`_piece_arrays`), the cracks reaching further the weaker it is and running
## on into the pieces round it, and a piece left hanging with nothing joining
## it to the floor or the ceiling falls out (`_drop_loose`). What a storey needs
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

static var _crack_mat: ShaderMaterial = null
static var _shards: Array = []

func _own(id: int) -> void:
	if id >= 0:
		_owner[id] = self
		_owned.append(id)
		Obstacles.indoors([id])

func _exit_tree() -> void:
	for id in _owned:
		if _owner.get(id) == self:
			_owner.erase(id)
	Obstacles.indoors(_owned, false)
	_owned = PackedInt32Array()
	Obstacles.indoors(_furn_owned, false)
	for id in _furn_owned:
		Furnish.by_box.erase(id)
	_furn_owned = PackedInt32Array()

## The furniture's boxes, which are not part of any wall (`chip` leaves them
## alone) but are left off the map with the building they stand in.
var _furn_owned := PackedInt32Array()

func own_furniture(id: int) -> void:
	if id >= 0:
		_furn_owned.append(id)
		Obstacles.indoors([id])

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
	if _wait_for_it(chip_remote.bind(k, pi, lat, ldir, amount)):
		return
	if k < 0 or k >= storeys.size():
		return
	var parts: Array = storeys[k]["parts"]
	if pi < 0 or pi >= parts.size():
		return
	# (it may have waited, `_wait_for_it`: still somebody else's, not to be
	# told to everyone again)
	var was: bool = DamageSync.applying
	DamageSync.applying = true
	# (the part itself and not its box: a wall in pieces has none, and nothing that hit one
	# after it had been broken up on another machine was ever seen on this)
	_bite(k, parts[pi], frame * lat, frame.basis * ldir, amount)
	DamageSync.applying = was

## Which storey and part box `id` belongs to: [k, part, piece index or -1],
## or empty. `y`, where it is known: how high up it is, in the building's frame, which
## in a tower is most of the looking saved.
func _find(id: int, y := NAN) -> Array:
	for k in storeys.size():
		if not is_nan(y):
			var span: Vector2 = _reach_up(storeys[k])
			if y < span.x - 0.3 or y > span.y + 0.3:
				continue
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
	# eight points round each piece, and the seed of the cracks in it: what the
	# extension draws it from (`_piece_arrays`)
	var outline := PackedVector2Array()
	var seeds := PackedInt64Array()
	_cut_up(L, H, nu, nv, rng, outline, seeds)
	if int(p[2]) >= 0 and int(p[2]) != block_id:
		Obstacles.remove(int(p[2]))
		_owner.erase(int(p[2]))
	p[2] = -1
	var yaw: float = frame.basis.get_euler().y
	var along := Vector3(1, 0, 0) if is_x else Vector3(0, 0, 1)
	var hp: float = float(CHUNK_HP.get(String(p[4]), 300.0))
	var ch: Array = []
	for j in nv:
		for i in nu:
			var bs := Vector3(du, dv, T) if is_x else Vector3(T, dv, du)
			var bm: Vector3 = mid + along * (-L * 0.5 + du * (float(i) + 0.5)) \
				+ Vector3(0, -H * 0.5 + dv * (float(j) + 0.5), 0)
			var id: int = _box(bs, bm, yaw)
			# [standing, strength left, how cracked, box, column, row]
			ch.append([true, hp, 0.0, id, i, j])
	var f := {"ch": ch, "outline": outline, "seeds": seeds, "nu": nu, "nv": nv, "is_x": is_x,
		"L": L, "H": H, "T": T, "du": du, "dv": dv, "hp": hp}
	if p.size() > 5:
		p[5] = f
	else:
		p.append(f)
	return f

## `L` by `H` of anything cut into `nu` by `nv` ragged pieces: eight points round each,
## from its middle, on the end of `outline`, and a number to draw its cracks from on the
## end of `seeds`.
static func _cut_up(L: float, H: float, nu: int, nv: int, rng: RandomNumberGenerator,
		outline: PackedVector2Array, seeds: PackedInt64Array) -> void:
	var du: float = L / float(nu)
	var dv: float = H / float(nv)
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
	for j in nv:
		for i in nu:
			outline.append_array([lat[j * (nu + 1) + i], hm[j * nu + i], lat[j * (nu + 1) + i + 1],
				vm[j * (nu + 1) + i + 1], lat[(j + 1) * (nu + 1) + i + 1], hm[(j + 1) * nu + i],
				lat[(j + 1) * (nu + 1) + i], vm[j * (nu + 1) + i]])
			seeds.append(rng.randi())

## A round's bite out of the wall at `at`: the piece it hit is weakened and
## cracks, the pieces round it crack a little, and if it has had enough it
## goes -- and anything it was holding up with it.
func _chip(id: int, at: Vector3, dir: Vector3, amount: float) -> void:
	var hit: Array = _find(id, (frame.affine_inverse() * at).y)
	if not hit.is_empty():
		_bite(hit[0], hit[1], at, dir, amount)

func _bite(k: int, p: Array, at: Vector3, dir: Vector3, amount: float) -> void:
	var pillar: bool = String(p[4]) in ["column", "stump"]
	if not bool(p[3]) or not (pillar or String(p[4]) in ["wall", "inner"]):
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
	var id: int = p[2]
	if not (p[5] as Dictionary).has("left") if pillar else _frac_of(p).is_empty():
		var have: float = float(_banked.get(id, 0.0)) + amount
		if have < BANK:
			_banked[id] = have
			return
		_banked.erase(id)
		amount = have
	var world: Node = get_tree().current_scene
	var lp: Vector3 = frame.affine_inverse() * at
	if pillar:
		_chip_column(k, p, lp, (frame.basis.inverse() * dir).normalized(), amount, world)
		return
	var f: Dictionary = _fracture(p)
	var ci: int = _piece_at(p, f, lp)
	if ci < 0:
		return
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
		_drop_loose({k: PackedInt32Array([(storeys[k]["parts"] as Array).find(p)])}, world, lp)
		_after_bite(k, p)
		return
	if redraw:
		_spoil(f)
		# a crack opening: a little of the face comes off as dust
		Effects.dust(world, at, 0.45)
		_redraw(k)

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

## Of the walls `near` lists -- storey -> places in its parts, in order -- whatever
## has nothing left to hold it comes down: pieces of a broken-up one with nothing
## joining them, through the pieces round them, to something standing under them or
## built in over them, a whole one with neither, and then whatever that leaves
## hanging. Returns how many went. `from` is where it was hit, the building's frame.
##
## The bottom row stands on whatever is under it -- the ground, a slab, the wall
## below -- and the top row is held by whatever is over it: a slab, the roof, the
## block. A ruin has nothing over its walls, so a wall eaten away at the foot
## comes down; it used to hang from a ceiling that was never there.
##
## Which they are is worked out by the extension, all of them together
## (`walls.rs`): asked a wall at a time, each against every part of the building,
## it was the longest part of a rocket's hit.
func _drop_loose(near: Dictionary, world: Node, from: Vector3) -> int:
	# the middle and the size of each, how many pieces along it and up it, and
	# whether each of those stands: the walls first, then what might bear on them
	var parts := PackedVector3Array()
	var grid := PackedInt32Array()
	var up := PackedByteArray()
	var walls: Array = []
	var box := AABB()
	for k: int in near:
		for i: int in near[k]:
			var p: Array = storeys[k]["parts"][i]
			var b := AABB((p[1] as Vector3) - (p[0] as Vector3) * 0.5, p[0])
			box = b if walls.is_empty() else box.merge(b)
			walls.append([k, p])
			_lay_out(p, parts, grid, up)
	if walls.is_empty():
		return 0
	box = box.grow(BEAR_GAP + 0.1)
	for k in storeys.size():
		var span: Vector2 = _reach_up(storeys[k])
		if span.x > box.end.y or span.y < box.position.y:
			continue
		var asked: PackedInt32Array = near.get(k, PackedInt32Array())
		var next := 0
		var all: Array = storeys[k]["parts"]
		for i in all.size():
			if next < asked.size() and asked[next] == i:
				next += 1
				continue
			var q: Array = all[i]
			if bool(q[3]) and String(q[4]) != "furn" \
					and box.intersects(AABB((q[1] as Vector3) - (q[0] as Vector3) * 0.5, q[0])):
				_lay_out(q, parts, grid, up)
	# the block, over what has been built of it, holds what reaches it
	var block: float = _built_top if not is_ruin and not upper and not Obstacles.gone(block_id) else INF
	var loose: PackedInt32Array = Sim.native.loose_pieces(parts, grid, up, walls.size(), _gfy, block)
	var i := 0
	while i < loose.size():
		var w: int = loose[i]
		var k: int = walls[w][0]
		var p: Array = walls[w][1]
		var f: Dictionary = _frac_of(p)
		if f.is_empty():
			_kill_part(p)
			_rubble(world, p[0], p[1], from)
			i += 2
		else:
			var n := 0
			while i < loose.size() and loose[i] == w:
				_knock_out(p, f, loose[i + 1], world, Vector3.ZERO, n < 6)
				n += 1
				i += 2
			Effects.dust(world, frame * (p[1] as Vector3), 1.2)
			if _frac_up(p) <= 0.0:
				p[3] = false
		_grids.erase(k)
		_redraw(k)
	return int(loose.size() * 0.5)

## Part `p` as the extension is told of it (`_drop_loose`).
static func _lay_out(p: Array, parts: PackedVector3Array, grid: PackedInt32Array, up: PackedByteArray) -> void:
	parts.append(p[1])
	parts.append(p[0])
	var f: Dictionary = _frac_of(p)
	if f.is_empty():
		grid.append(1)
		grid.append(1)
		up.append(1)
		return
	grid.append(int(f["nu"]))
	grid.append(int(f["nv"]))
	for c: Array in f["ch"]:
		up.append(int(bool(c[0])))

## How near, up or down, a face has to be to rest on or hold another (as `walls.rs`
## has it).
const BEAR_GAP := 0.3

## The foot and the top of all that storey `s` is made of. Kept with it, until
## it comes down onto what is under it (`_fall_now`) or something is added.
static func _reach_up(s: Dictionary) -> Vector2:
	var parts: Array = s["parts"]
	var kept: Array = s.get("reach", [])
	if kept.is_empty() or int(kept[0]) != parts.size():
		var r := Vector2(INF, -INF)
		for q: Array in parts:
			var half_h: float = (q[0] as Vector3).y * 0.5
			r.x = minf(r.x, (q[1] as Vector3).y - half_h)
			r.y = maxf(r.y, (q[1] as Vector3).y + half_h)
		kept = [parts.size(), r]
		s["reach"] = kept
	return kept[1]

## After a blast: any wall near it left with nothing under it and nothing
## over it -- a bay, or the pieces of a broken-up one -- comes down, and
## whatever that leaves hanging after it. Only near the blast: nothing far
## from it has lost what it stood on. Returns how many went.
func _unhang(lp: Vector3, r: float, world: Node) -> int:
	var reach: float = r + 4.0
	var near := {}
	for k in storeys.size():
		var span: Vector2 = _reach_up(storeys[k])
		if span.x > lp.y + reach or span.y < lp.y - reach:
			continue
		var mine := PackedInt32Array()
		var parts: Array = storeys[k]["parts"]
		for i in parts.size():
			var p: Array = parts[i]
			if bool(p[3]) and String(p[4]) in ["wall", "inner"] and _dist(lp, p[0], p[1]) <= reach:
				mine.append(i)
			elif bool(p[3]) and String(p[4]) == "stump" and not _stump_held(k, p):
				_kill_part(p)
				_rubble(world, p[0], p[1], lp)
				_redraw(k)
		if not mine.is_empty():
			near[k] = mine
	return _drop_loose(near, world, lp)

## After pieces have gone out of storey `k`'s part `p`: the part is down if
## none of it is left, the storey is drawn again, its routes are worked out
## afresh, and anything left too weak comes down.
func _after_bite(k: int, p: Array) -> void:
	if _frac_up(p) <= 0.0:
		p[3] = false
	_grids.erase(k)
	_redraw(k)
	_settle()

## Part `p` gone, whole: its box, or every piece of it that was still standing.
func _kill_part(p: Array) -> void:
	p[3] = false
	if String(p[4]) in ["column", "stump"]:
		bared.erase(int(p[2]))
		var mv: Variant = (p[5] as Dictionary).get("mi")
		if is_instance_valid(mv):
			(mv as Node).queue_free()
	if int(p[2]) >= 0 and int(p[2]) != block_id:
		Obstacles.remove(int(p[2]))
		_owner.erase(int(p[2]))
		Furnish.by_box.erase(int(p[2]))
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
## blast go and those near it crack. Returns how many went. (Those it leaves
## hanging go with whatever else it does: `_unhang`.)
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
	if _frac_up(p) <= 0.0:
		p[3] = false
	return n

## Storey `k`'s furniture and the floor over its slabs (`Furnish`), of those there
## are among `parts`, as a mesh of their own under its own: made again only when
## one of them has gone or the storey has come down.
func _draw_furn(k: int, mi: MeshInstance3D, parts: Array) -> void:
	var s: Dictionary = storeys[k]
	var sig := 0.0
	var n := 0
	for p in parts:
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
	if Furnish.draw(am, parts):
		mats.append(Furnish.material())
	var flst := MeshKit.begin()
	if Furnish.floor_over(flst, parts):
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
		if looked_in != 1:
			fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

## Whether anybody is near enough to see into its rooms: 1, 0, or -1 for not asked
## yet (`Furnish.lamps_near`). Only then are its lamps lit, and only then does what
## stands in it throw a shadow: every table and chair in the town was drawn into the
## sun's, a quarter of a million triangles, to darken floors nobody was looking at.
var looked_in := -1

func look_in(yes: bool) -> void:
	looked_in = int(yes)
	for s in storeys:
		var mv: Variant = (s as Dictionary).get("mesh")
		if is_instance_valid(mv):
			var fm := (mv as Node).get_node_or_null("Furniture") as GeometryInstance3D
			if fm != null:
				fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if yes \
					else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Whether its lights are on. They go with the first of it to come down: what
## is left standing after that stands in the dark, and nothing on its way down,
## or lying in the street, is lit.
var powered := true

func _power_out() -> void:
	if not powered:
		return
	powered = false
	for f in lamps:
		if is_instance_valid(f):
			Furnish.douse(f)
	# and the windows drawn on the outside of its walls, lit after dark: a
	# material of its own from here on, the rest of the street being on that
	if mat is ShaderMaterial:
		mat = mat.duplicate()
		(mat as ShaderMaterial).set_shader_parameter("lit_u", 0.0)
		for s in storeys:
			var mv: Variant = (s as Dictionary)["mesh"]
			if is_instance_valid(mv) and (mv as MeshInstance3D).mesh is ArrayMesh \
					and (mv as MeshInstance3D).mesh.get_surface_count() > 0:
				((mv as MeshInstance3D).mesh as ArrayMesh).surface_set_material(0, mat)
		for k in storeys.size():
			for p in (storeys[k] as Dictionary)["parts"]:
				if bool(p[3]) and String(p[4]) in ["column", "stump"] and (p[5] as Dictionary).has("mi"):
					_redraw_column(k, p)

## The lamps still up on `mi`, a storey's drawing.
func _lamps_on(mi: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for f in lamps:
		if is_instance_valid(f) and (f as Node).get_parent() == mi and not (f as Node).is_queued_for_deletion():
			out.append(f)
	return out

## The tiles still there of what storey `k` has for a ceiling, [size, middle]
## each and the building's frame: the floor of the storey over it, or its own
## roof -- or the block, where the storeys over it have not been built.
func ceiling_of(k: int) -> Array:
	if k + 1 >= storeys.size() and not upper:
		return [[Vector3.ONE * 1e4, Vector3.ZERO]]
	var out: Array = []
	for j in range(k, mini(k + 2, storeys.size())):
		for p in (storeys[j] as Dictionary)["parts"]:
			if bool(p[3]) and String(p[4]) in ["slab", "roof"]:
				out.append(p)
	return out

## Whether one of the tiles of `ceiling` (`ceiling_of`) is over `at`. (A
## storey's own floor is in there too, too far down to be.)
static func hangs(ceiling: Array, at: Vector3) -> bool:
	for p in ceiling:
		var d: Vector3 = (at - (p[1] as Vector3)).abs()
		var h: Vector3 = (p[0] as Vector3) * 0.5
		if d.x <= h.x and d.z <= h.z and d.y < h.y + 0.5:
			return true
	return false

## Lamps with nothing left over them come down with it. Looked for once, after
## everything that was done to the building in the frame, in the storeys that
## were drawn again (`_draw`) and those under them.
var _bare: Dictionary = {}

func _drop_lamps() -> void:
	var due: Array = _bare.keys()
	_bare.clear()
	if not is_inside_tree():
		return
	var heard := 0
	for k: int in due:
		if k < 0 or k >= storeys.size() or not is_instance_valid(storeys[k]["mesh"]):
			continue
		var ceiling: Array = ceiling_of(k)
		for f in _lamps_on(storeys[k]["mesh"]):
			if hangs(ceiling, f.position):
				continue
			if heard < 3 and not f.has_meta("out"):
				heard += 1
				StreetLamps.smash_fx(get_tree().current_scene, f.global_position)
			f.queue_free()

## What takes the sky's light out of its rooms (`Furnish.indoors`), no higher
## than it is now it has come down by `h`: it went on doing it over the heap.
func _lower_indoors(h: float) -> void:
	var gm: Variant = (storeys[0] as Dictionary)["mesh"]
	var pr: ReflectionProbe = (gm as Node).get_node_or_null("Indoors") as ReflectionProbe \
		if is_instance_valid(gm) else null
	if pr == null:
		return
	if pr.size.y - h < 2.0:
		pr.queue_free()
		return
	pr.size.y -= h
	pr.position.y -= h * 0.5

## One more floor of it furnished, the ground floor first (and floored):
## a building opened while someone walks about is furnished a floor a tick.
func furnish_step() -> int:
	if furnished:
		return 0
	# its floors first, then what is on them
	if open_more():
		return 0
	var top: int = mini(storeys.size() - 1, _inside_n) if interior else 0
	var k: int = _furnish_k
	_furnish_k += 1
	if _furnish_k > top or Obstacles.gone(block_id):
		furnished = true
	if k > top or k >= storeys.size():
		return 0
	var n: int = Furnish.fill(self, k)
	# (its walls are as they were drawn)
	var fmv: Variant = (storeys[k] as Dictionary)["mesh"]
	if is_instance_valid(fmv):
		_draw_furn(k, fmv as MeshInstance3D, (storeys[k] as Dictionary)["parts"])
	# and lit: under the first floor's slab, or the next floor's
	var smv: Variant = (storeys[k] as Dictionary)["mesh"]
	if is_instance_valid(smv):
		var ceil_y: float = (_plan_base - frame.origin.y) if k == 0 else floor_y(k) - SLAB + _plan_sh
		if k > 0 and k == _plan_n:
			ceil_y -= SLAB      # under its roof, not in it
		Furnish.light(self, smv as Node3D, ceil_y, k)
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
	var out: Array = _core_rects()
	# and the columns, wherever they stand on any floor
	for s in storeys:
		for p in (s as Dictionary)["parts"]:
			if String(p[4]) == "column":
				out.append(_rect_of(p).grow(0.35))
	return out

func _core_rects() -> Array:
	var out: Array = []
	if core.is_empty():
		return out
	out.append(_rect_of(_core_box(float(core["s_a"]), float(core["s_b"]), 0.0,
		2.0 * LANE + CORE_T, 0.0, 1.0)).grow(1.1))
	if core.has("shaft"):
		out.append(_rect_of(_core_box(float(core["shaft"]["s0"]), float(core["shaft"]["s1"]),
			0.0, SHAFT, 0.0, 1.0, true)).grow(1.6))
	return out

static func _array_mesh(v: PackedVector3Array, n: PackedVector3Array, m: Material,
		uv := PackedVector2Array()) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	if uv.size() == v.size() and not uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uv
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, m)
	return am

## A broken-up part's triangles, its pieces and its cracks, as
## [vertices, normals, crack vertices, crack normals, crack UVs]: kept, and made again
## only when the part has changed -- a piece out, a crack grown, the storey
## come down a floor (`_spoil`). A storey is drawn again whenever anything in
## it changes, and putting every piece of every holed wall in it back
## together vertex by vertex was most of a frame.
##
## Put together by the extension (`walls.rs`): a crack is a few lines out from near
## the middle of its piece, each a run of short kinked strokes, and only over wall
## that is there.
func _piece_arrays(p: Array, f: Dictionary) -> Array:
	var mid: Vector3 = p[1]
	if f.has("arr") and (f["at"] as Vector3) == mid:
		return f["arr"]
	# what stands on the ground goes a little way into it
	var deep: float = TownSet.DEEP if mid.y - float(f["H"]) * 0.5 <= 0.05 else 0.0
	# how cracked each piece is, below nought for one that is gone
	var cracked := PackedFloat64Array()
	for c: Array in f["ch"]:
		cracked.append(float(c[2]) if bool(c[0]) else -1.0)
	var how := PackedFloat64Array([f["nu"], f["nv"], f["L"], f["H"], f["T"], f["du"], f["dv"],
		1.0 if bool(f["is_x"]) else 0.0, deep])
	f["arr"] = Sim.native.broken_wall(how, mid, f["outline"], cracked, f["seeds"])
	f["at"] = mid
	return f["arr"]

## A broken-up part has changed: what it last drew of itself is stale.
static func _spoil(f: Dictionary) -> void:
	f.erase("arr")

## The cracks' look. They were near-black strips laid over the wall, the same
## on a white render, red brick and a pink site hoarding. Drawn now as so much
## more or less of what is there already -- the wall's colour, its pattern and
## its light -- darkened into the crack and a little lighter along its chipped
## lip, with a ragged edge: a crack in that wall, whatever it is made of, rather
## than a line drawn on it. (Multiplied into the picture, and not read out of it:
## anything that reads the screen has the card copy the whole of it first, every
## frame there is one in view, which came to a twentieth of everything it did.)
const CRACK_SHADER := """
shader_type spatial;
render_mode blend_mul, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

float hash(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float wob(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f) - 0.5;
}

void fragment() {
	// across the stroke, -1..1, wandering as a crack does along its length
	float x = UV.x * 2.0 - 1.0 + wob(UV.y * 55.0) * 0.55 + wob(UV.y * 190.0 + 7.0) * 0.25;
	float d = abs(x);
	float core = 1.0 - smoothstep(0.18, 0.36, d);
	float lip = 1.0 - smoothstep(0.36, 0.78, d);
	// broken here and there along it, as a hairline crack is
	float gap = smoothstep(-0.32, -0.18, wob(UV.y * 23.0 + 3.0));
	float much = max(core, lip * 0.45) * mix(0.55, 1.0, gap);
	ALBEDO = vec3(mix(1.0, mix(1.14, 0.22, core), much));
}
"""

static func _cracks() -> Material:
	if _crack_mat == null:
		var sh := Shader.new()
		sh.code = CRACK_SHADER
		_crack_mat = ShaderMaterial.new()
		_crack_mat.shader = sh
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
const DOOR_GAP := 1.25       # a doorway inside: a body (0.84) with room to come at it off square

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
##
## `staged`: opened as someone walks up to it. Built to its first floor only,
## the block over that, as a tower's is over its last; the others go in one at
## a time after (`open_more`), before any furniture does, and all at once if
## anything happens to it first (`finish_opening`). It is a whole building at
## every step, and the same one at the end of them.
func build_interior(staged := false) -> void:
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
	_open_to = mini(_plan_n, INSIDE_FLOORS)
	_inside_n = mini(_open_to, 1) if staged else _open_to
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
## An office block's, all but filling the bay between its mullions. (It keeps
## its sill: a pane stops nobody, and with none a man walks out of the tenth
## floor. What is under it outside is drawn as glass.)
const OFFICE_HEAD := 2.6
const OFFICE_HALF := 0.7

func _office() -> bool:
	return Facade.style_index(style) == Facade.GLASS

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
	var wh: float = OFFICE_HALF if _office() else WIN_HALF
	var head: float = minf(OFFICE_HEAD, top - fy - 0.1) if _office() else HEAD
	var cuts: Array = []
	for k in nb:
		var u: float = -run + (run * 2.0 - float(nb - 1) * pitch) * 0.5 + float(k) * pitch
		if absf(u) > run - 1.0:
			continue
		var clear := true
		for ko in keep_out:
			if u + wh > float(ko[0]) and u - wh < float(ko[1]):
				clear = false
		# and not in a wall another building stands against: terraced
		# blocks overlap, and their windows looked into the next one's walls
		if clear and _walled(off + along * u + Vector3(0, fy + (SILL + HEAD) * 0.5, 0), out):
			clear = false
		if clear:
			cuts.append(u)
	var from: float = -run
	for u in cuts:
		var lo: float = float(u) - wh
		for b in bays(along, off, from, lo, fy, top, t):
			parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
		for b in bays(along, off, lo, lo + wh * 2.0, fy, fy + SILL, t):
			parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
		for b in bays(along, off, lo, lo + wh * 2.0, fy + head, top, t):
			parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
		from = lo + wh * 2.0
		var mid: Vector3 = off + along * float(u) + Vector3(0, fy + (SILL + head) * 0.5, 0)
		panes.append([mid, along, wh, head - SILL])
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
		return _doors_past_columns(out)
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
	return _doors_past_columns(out)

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
		if not bool(p[3]) or not (String(p[4]) in ["wall", "inner", "column", "stump", "furn"]):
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
	g.fill_solid_region(g.region)
	g.fill_solid_region(_cells_in(inner), false)
	for rv: Rect2 in solid:
		g.fill_solid_region(_cells_in(rv))
	_grids[k] = g
	return g

## The cells of a floor's grid whose middles are in `r`, in the building's frame.
func _cells_in(r: Rect2) -> Rect2i:
	var lo := Vector2i(((r.position + half) / GRID - Vector2(0.5, 0.5)).ceil())
	return Rect2i(lo, Vector2i(((r.end + half) / GRID - Vector2(0.5, 0.5)).ceil()) - lo)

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
		if _can_stand(spot):
			return [spot, frame.basis * (w[1] as Vector3)]
	return []

## Still a floor there, with nothing standing in it?
func _can_stand(spot: Vector3) -> bool:
	return Obstacles.blocks(spot + Vector3(0, 0.15, 0), 0.3) < 0 \
		and Obstacles.floor_under(spot.x, spot.z, spot.y + 0.3) >= spot.y - 0.5

## The windows of storey `k` that `mark` can be seen from, the nearest to `from` first:
## where a man up there can go to for a shot at it.
func windows_onto(k: int, from: Vector3, mark: Vector3) -> PackedVector3Array:
	var found: Array = []
	if interior and k > 0 and k < windows.size():
		for w: Array in windows[k]:
			var spot: Vector3 = frame * (w[0] as Vector3)
			if (frame.basis * (w[1] as Vector3)).dot(mark - spot) > 0.0 and _can_stand(spot) \
					and Firearm.can_see(spot + Vector3(0, 1.5, 0), mark):
				found.append(spot)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(from) < b.distance_squared_to(from))
	return PackedVector3Array(found)

## The stairs are gone, and with them every way up: whatever comes down.
func _break_core() -> void:
	# the lift first, whatever else there is: a tower never gone into still
	# has a lift's doors standing at every floor it was built up to
	if is_instance_valid(lift):
		lift.break_down()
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
			_redraw(k)
	if is_instance_valid(lift):
		lift.break_down()

## The glass of storey `k`'s windows goes, for a blast near it (its frame): all
## of the storey's together.
func _unglaze(k: int, lp: Vector3, r: float) -> void:
	var mv: Variant = (storeys[k] as Dictionary)["mesh"]
	if not is_instance_valid(mv):
		return
	var mi: MeshInstance3D = mv
	var lo: float = _floor_y(k)
	if lp.y < lo - r or lp.y > lo + float((storeys[k] as Dictionary)["h"]) + r:
		return
	if Glass.shatter_on(mi, false) > 0 and is_inside_tree():
		Sfx.play_at(get_tree().current_scene, "glass", frame * lp, -4.0, 1.0, 90.0)


# ================================================================== the map
## What a map draws for the buildings in a rectangle of ground: each building
## that has been opened up as its own outline, once, and everything else in
## the field as it is.
##
## An opened building is hundreds of boxes -- every bay of wall, every tile of
## floor, every chair -- and a map asks for the first so many boxes it finds.
## A street of opened buildings used that up, and whatever was filed after it
## was not drawn: whole blocks missing from the map and the minimap. So the
## boxes of an opened building are left out, and so is anything standing
## inside its outline, and the outline is drawn in their place.
##
## One mesh, to be drawn at one go, in metres from `at` (`Obstacles.mapped`).
static func map_mesh(lo: Vector2, hi: Vector2, at: Vector2, limit: int, thin: float,
		high: Color, low: Color) -> ArrayMesh:
	var outlines := PackedFloat32Array()
	for t in TownSet.live:
		if not is_instance_valid(t):
			continue
		var shells: Array = []
		for h in (t as TownSet)._hollowed:
			if h.size() > 6 and is_instance_valid(h[6]):
				shells.append(h[6])
		for rs in (t as TownSet).ruin_shells:
			if is_instance_valid(rs):
				shells.append(rs)
		for sv in shells:
			var sh: BuildingShell = sv
			var o: Vector3 = sh.frame.origin
			var r: float = sh.half.length()
			if o.x + r < lo.x or o.x - r > hi.x or o.z + r < lo.y or o.z - r > hi.y:
				continue
			if not sh.is_ruin and (Obstacles.gone(sh.block_id) or Obstacles.is_rubble(sh.block_id)):
				continue
			outlines.append_array([o.x, o.z, sh.half.x, sh.half.y, sh.frame.basis.get_euler().y,
				3.0 if sh.is_ruin else sh._block_h + TownSet.STOREY])
	var got: Array = Obstacles.mapped(lo, hi, at, limit, thin, outlines, high, low)
	var am := ArrayMesh.new()
	if not (got[0] as PackedVector2Array).is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = got[0]
		a[Mesh.ARRAY_COLOR] = got[1]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return am


# ================================================================== towers
## A tower: more floors over its ground floor than are built to be gone into
## at first (`INSIDE_FLOORS`). The rest are built as they are wanted -- as
## someone climbs to them (`extend_to`), or as a blast reaches them -- and
## it comes down as a tower does (`_topple`), not a floor at a time.
func tall() -> bool:
	return not is_ruin and _plan_n > INSIDE_FLOORS

## How far over the floors built a blast may reach and have the floors up to
## it built for it. Past that it scorches the face and nothing more.
const REACH_BUILD := 8
## How many floors are kept built ahead of someone climbing, one at a time.
const EXTEND_STEP := 3

## The storey (1 the first floor) that `y` (its frame) is in.
func _storey_at(y: float) -> int:
	return maxi(1, 1 + floori((y - (_plan_base - frame.origin.y)) / _plan_sh))

## Floors up to `to` built to be gone into, over the ones there are: the
## flight up from the one that was the top, the floors with their rooms, the
## stairwell and the lift shaft, the lift's stops, and the block over them
## taken up to start above. The roof storey stays the block. The same floors
## on every machine, in the same order: a floor built here is built there
## (`DamageSync`, "x"). Returns whether any were.
## The floors it is being opened to (`build_interior`, staged).
var _open_to := 0

## One more of them. Returns whether there was one to build.
func open_more() -> bool:
	if not interior or upper or _open_to <= _inside_n or _toppling or _settling \
			or Obstacles.gone(block_id):
		return false
	if _inside_n + 1 < _plan_n:
		return extend_to(_inside_n + 1)
	# The top one, and nothing left over it: the block is the first tile of
	# the first floor now, as it is in one built all at once.
	var old: int = _inside_n
	var yaw: float = frame.basis.get_euler().y
	var top_s: Dictionary = storeys[old]
	var fy: float = float(top_s["fy"])
	_flight(top_s["parts"], old, fy, fy + _plan_sh)
	_inside_n = _plan_n
	var tile: Array = ((storeys[1] as Dictionary)["parts"] as Array)[0]
	var ts: Vector3 = tile[0]
	Obstacles.remove(int(tile[2]))
	Obstacles.reshape(block_id, frame * ((tile[1] as Vector3) - Vector3(0, ts.y * 0.5, 0)),
		ts.x * 0.5, ts.y, ts.z * 0.5)
	tile[2] = block_id
	_grids.erase(1)
	_grids.erase(old)
	_draw(old)
	_build_storey(_plan_n, true, yaw, false)
	_built_top = _plan_base - frame.origin.y + _plan_sh * float(_plan_n)
	upper = true
	if is_instance_valid(town.scenery) and town.scenery.has_method("hide_block"):
		town.scenery.hide_block(block_at)
	if is_instance_valid(lift):
		lift.add_stop(float(storeys[_plan_n]["fy"]))
	return true

## Whether there are floors of it still to go in.
func opening() -> bool:
	return interior and not upper and _open_to > _inside_n and not _toppling \
		and not Obstacles.gone(block_id)

## The rest of them now, and what was done to it meanwhile: for what cannot
## wait -- a tower coming down on it, a wall of it giving way.
func finish_opening() -> void:
	while open_more():
		pass
	_play_waiting()

## What has been done to it while it was being opened: [what, whose] each, in
## the order it came. All of it done to the whole building, once that is
## there, so it breaks the same as it does on a machine that had it whole
## already -- and not by building the rest of it in the frame it was hit.
var _waiting: Array = []
var _playing := false

## Put `what` off till it is all there. False if it is, and to be done now.
func _wait_for_it(what: Callable) -> bool:
	if _playing or (_waiting.is_empty() and not opening()):
		return false
	_waiting.append([what, Effects.credit])
	if _waiting.size() == 1:
		_hurry()
	return true

## A floor a tick from here on, whoever else is waiting to be opened.
func _hurry() -> void:
	while opening():
		await get_tree().physics_frame
		if not is_inside_tree() or not open_more():
			break
	_play_waiting()

func _play_waiting() -> void:
	if _playing or _waiting.is_empty():
		return
	_playing = true
	var was: Variant = Effects.credit
	for w in _waiting:
		if Obstacles.gone(block_id) or not is_inside_tree():
			break
		Effects.credit = w[1] if is_instance_valid(w[1]) else null
		(w[0] as Callable).call()
	Effects.credit = was if is_instance_valid(was) else null
	_waiting.clear()
	_playing = false

func extend_to(to: int) -> bool:
	if not interior or upper or _toppling or _settling or Obstacles.gone(block_id):
		return false
	to = mini(to, _plan_n - 1)
	var old: int = _inside_n
	if to <= old or storeys.size() != old + 1 or old < 1:
		return false
	var _pf := Sim.prof_at()
	var yaw: float = frame.basis.get_euler().y
	var top_s: Dictionary = storeys[old]
	var fy: float = float(top_s["fy"])
	_flight(top_s["parts"], old, fy, fy + _plan_sh)
	_inside_n = to
	var from_y: float = _plan_base + _plan_sh * float(to)
	# the block first: the floors under it ask the field what is outside
	# their windows (`_walled`), and found the block where they stand
	Obstacles.reshape(block_id, Vector3(_block_c.x, from_y, _block_c.z), _block_half.x,
		_block_h - (from_y - _plan_base), _block_half.y)
	_grids.erase(old)
	_draw(old)
	for j in range(old + 1, to + 1):
		_build_storey(j, true, yaw, false)
	_built_top = _plan_base - frame.origin.y + _plan_sh * float(to)
	if is_instance_valid(town.scenery) and town.scenery.has_method("raise_block"):
		town.scenery.raise_block(block_at, from_y - block_at.y)
	if is_instance_valid(lift):
		for j in range(old + 1, to + 1):
			lift.add_stop(float(storeys[j]["fy"]))
	if furnished:
		furnished = false
		_furnish_k = old + 1
		town._furnish_q.append(self)
	Sim.prof_end(&"town.extend", _pf)
	return true

## Someone at `p` in it: the floors over them built, if they are near the top
## of what there is. Returns how many floors it has now, or 0 if none were built.
func climb_near(p: Vector3) -> int:
	if not tall() or not interior or upper or _inside_n >= _plan_n - 1:
		return 0
	var lv: int = level_at(p)
	if lv < 0 or lv < _inside_n - EXTEND_STEP:
		return 0
	if extend_to(_inside_n + 1):
		return _inside_n
	return 0

## Whether any of it has come down, or is: what is bolted to its face -- a
## scaffold, a ladder -- comes off it then (`TownSet._fall_with_buildings`).
var _dropped := false

func came_down() -> bool:
	return _dropped or _toppling or _fell_over

## The tower is coming down (`_topple`), and has come down over.
var _toppling := false
var _fell_over := false
## How many storeys over a failed one make it a tower coming down whole.
const TOPPLE_MIN := 6

## The most of each face of storey `k`'s outside wall gone: face -> 0 to 1.
func _face_loss(k: int) -> Dictionary:
	var all := {}
	var lost := {}
	for p in (storeys[k] as Dictionary)["parts"]:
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
	var out := {}
	for f in ["x+", "x-", "z+", "z-"]:
		out[f] = float(lost.get(f, 0.0)) / float(all[f]) if float(all.get(f, 0.0)) > 0.0 else 0.0
	return out

const _FACE_DIR := {"x+": Vector3(1, 0, 0), "x-": Vector3(-1, 0, 0), "z+": Vector3(0, 0, 1),
	"z-": Vector3(0, 0, -1)}
const _OPPOSITE := {"x+": "x-", "x-": "x+", "z+": "z-", "z-": "z+"}

## Storey `k` has given way under a tower. Everything over it comes down as
## one piece -- leaning toward the side that lost the most, the more so the
## more lopsided the loss -- the floors under it are smashed as it comes
## down through them, and where it lands, it lands on whatever is there: the
## walls and the floors of the buildings in the way, the blocks not opened
## up, the cars in the street and the men in it. Then the heap.
##
## Nothing in it is chosen at random: the side it falls to and how far it
## leans come from which walls are gone, which every machine in a match
## agrees on, so it falls the same way on every one of them, and what it
## falls on is knocked down the same way too.
func _topple(k: int) -> void:
	_toppling = true
	_settling = true
	_power_out()
	_lower_indoors(INF)
	if is_instance_valid(town):
		town._gone_t = 0.0      # what is bolted to it goes now, not when next looked at
	_break_core()
	var world: Node = get_tree().current_scene
	# which way, and how far over
	var loss: Dictionary = _face_loss(k)
	var face := "x+"
	for f in ["x+", "x-", "z+", "z-"]:
		if float(loss[f]) > float(loss[face]) + 0.001:
			face = f
	var lop: float = float(loss[face]) - float(loss[_OPPOSITE[face]])
	var dir: Vector3 = _FACE_DIR[face]
	var y_fail: float = _floor_y(k)
	var top_y: float = _plan_base + _block_h - frame.origin.y
	if upper:
		top_y = _floor_y(storeys.size() - 1) + float((storeys[-1] as Dictionary)["h"])
	var h_up: float = maxf(top_y - y_fail, _plan_sh)
	# the hinge: the foot of the side it goes over to, at the failed floor
	var hp := Vector3(dir.x * half.x, y_fail, dir.z * half.y)
	# the doors over it go with the piece that falls; those of the failed
	# floor are broken up, and those under it as the floors they hang in are
	_smash_doors(y_fail + _plan_sh, INF, true)
	_smash_doors(y_fail - 0.5, y_fail + _plan_sh)
	# what falls is what stood there, with every hole there is in it: the
	# floors that were built go over with it as they are
	var base := Transform3D(frame.basis, frame * hp)
	var piece := TowerFall.new()
	piece.name = "FallingTower"
	piece.shell = self
	world.add_child(piece)
	piece.global_transform = base
	_draw_stale()
	var sec0: Dictionary = _tower_piece(piece, k, hp, y_fail, h_up)
	for j in range(k, storeys.size()):
		var sj: Dictionary = storeys[j]
		for p in sj["parts"]:
			if not bool(p[3]) or int(p[2]) == block_id:
				continue
			if j > k or String(p[4]) in ["wall", "inner", "column", "stump", "roof", "furn"]:
				_kill_part(p)
		if j > k:
			sj["mesh"] = null
		else:
			_strip(j)
			_draw(j)
			if j == 0:
				_wreck_floor()
	if is_instance_valid(town.scenery) and town.scenery.has_method("hide_block"):
		town.scenery.hide_block(block_at)
	# the block's box out of the air while it falls, and still standing in
	# the field, as the building's, until the heap (`_down`)
	Obstacles.reshape(block_id, frame * Vector3(0, _gfy, 0), 0.5, 0.3, 0.5)
	_fallen = FallenRubble.make(town if is_instance_valid(town) else world, town)
	piece.grow_heap(Transform3D(Basis(Vector3.UP, frame.basis.get_euler().y),
		Vector3(_block_c.x, Sim.height_at(_block_c.x, _block_c.z), _block_c.z)), _block_half,
		(_plan_base + _block_h - Sim.height_at(_block_c.x, _block_c.z)) * Scenery.BLOCK_HEAP - 0.4)
	CollapseDust.burst(world, frame, half, y_fail - 2.0, y_fail + _plan_sh * 2.0, 1.0,
		(frame.basis * dir).normalized() * 6.0)
	Sfx.play_at(world, "thump", frame * hp, 8.0, 0.4, 3000.0)
	var lop_c: float = clampf(lop, 0.0, 1.0)
	_f = {"piece": piece, "base": base, "hp": hp, "h_up": h_up,
		"g0": frame * Vector3(hp.x, _gfy, hp.z), "dir0": (frame.basis * dir).normalized(),
		"across": (Vector3(0, 0, half.y) if absf(dir.x) > 0.5 else Vector3(half.x, 0, 0)).length(),
		"axis": Vector3(0, 0, 1) if absf(dir.x) > 0.5 else Vector3(1, 0, 0),
		# a turn about z takes up towards -x; about x, towards +z
		"sgn": -dir.x if absf(dir.x) > 0.5 else dir.z,
		"th": 0.02 + 0.06 * lop_c, "w": 0.04 + 0.3 * lop_c, "psi": 0.0, "psi_to": 0.0,
		"sink": 0.0, "sink_v": 0.0, "hinge_h": y_fail - _gfy,
		# square on, it mostly comes straight down into itself; lopsided, over
		"sink_max": y_fail - _gfy + h_up * 0.7 * (1.0 - lop_c),
		"struck": {}, "crush": [], "tops": {}, "psi_v": 0.0, "t": 0.0,
		"secs": [sec0], "y_fail": y_fail, "bur": 0.0, "hurt": 0.0, "puff": 0.0}
	sec0["th"] = _f["th"]
	sec0["w"] = _f["w"]
	_place_secs()
	piece.reset_physics_interpolation()
	# the floors under it, smashed as it comes down through them, from the
	# top of them down
	var est: float = clampf(sqrt(2.0 * h_up / 9.81) * 1.5, 3.0, 9.0)
	for j in range(k - 1, -1, -1):
		var at_t: float = est * (0.15 + 0.5 * float(k - 1 - j) / float(maxi(k, 1)))
		_after(at_t, func() -> void:
			if j < storeys.size():
				_land(j, 8)
				_strip(j)
				_draw(j)
				if j == 0:
					_wreck_floor()
				_smash_doors(_floor_y(j) - 0.5, _floor_y(j) + _plan_sh - 0.5)
				_dust(world, j, _plan_sh, 0.8))
	# anyone in it
	_after(est * 0.4, func() -> void: _crush(-INF, INF))

## How long a length of the fallen tower is landed at a time (`_impact`).
const STRIP := 9.0
## How far past the edges of what lands the walls and floors round it are
## broken too: a tower coming down tears out the bays beside where it hits,
## on every side, not a clean cut the width of itself.
const SPLASH := 5.0

## A length of the tower landing: `at` the middle of it on the ground, `dir_w`
## the way it fell, `across` half its width, `t` how far along it this is
## (0 its foot, 1 its top). Everything under that length is under a tower:
## the walls of the opened buildings there, down from the top, so that what
## is left of them comes down as theirs does -- a tower beside it can be
## brought down by it, and that one onto the next; the blocks not opened,
## down whole; the cars and the men. And dust where it lands, on what it
## lands on.
func _impact(at: Vector3, dir_w: Vector3, across: float, t: float, gradual := false) -> void:
	var world: Node = get_tree().current_scene if is_inside_tree() else null
	if world == null:
		return
	var along_h: float = STRIP * 0.5 + 1.0
	var across_h: float = across + 1.0
	var side_w := Vector3(dir_w.z, 0.0, -dir_w.x)
	var inside := func(p: Vector3, pad: float) -> bool:
		var q: Vector3 = p - at
		return absf(q.dot(dir_w)) < along_h + pad and absf(q.dot(side_w)) < across_h + pad
	var reach: float = Vector2(along_h, across_h).length()
	var tallest := 0.0
	# the opened buildings: their walls under it
	for tv in TownSet.live:
		if not is_instance_valid(tv):
			continue
		var shells: Array = []
		for h in (tv as TownSet)._hollowed:
			if h.size() > 6 and is_instance_valid(h[6]) and h[6] != self:
				shells.append(h[6])
		for rs in (tv as TownSet).ruin_shells:
			if is_instance_valid(rs):
				shells.append(rs)
		for sv in shells:
			var other: BuildingShell = sv
			var o: Vector3 = other.frame.origin
			if Vector2(o.x - at.x, o.z - at.z).length() > reach + SPLASH + other.half.length():
				continue
			if gradual and not _f.is_empty():
				# down through it from the top as the tower comes down onto
				# it (`_fall_tick`), not gone from under it all at once
				var g_o: float = Sim.height_at(o.x, o.z)
				var top_o: float = other._plan_base + other._block_h - g_o
				(_f["crush"] as Array).append([other, inside, float(_f["t"]), _sink_time(top_o), g_o, top_o])
				tallest = maxf(tallest, top_o)
				continue
			var hit_top: float = other.crushed_under(inside, SPLASH)
			tallest = maxf(tallest, hit_top)
	# the blocks not opened, down whole: each one any of whose footprint is under it
	if Scenery.current != null and is_instance_valid(Scenery.current):
		for id in Obstacles.ids_in(Vector2(at.x - reach - 15.0, at.z - reach - 15.0),
				Vector2(at.x + reach + 15.0, at.z + reach + 15.0)):
			if Obstacles.gone(id) or Obstacles.is_rubble(id) or Obstacles._shelled.has(id) \
					or not Obstacles._squash.has(id) or id == block_id:
				continue
			var c: Vector3 = Obstacles.centre_of(id)
			var hv: Vector2 = Obstacles.half_of(id)
			if hv.x < 2.0 or hv.y < 2.0:
				continue
			if not inside.call(c, minf(hv.x, hv.y) + SPLASH * 0.5):
				continue
			tallest = maxf(tallest, Obstacles.height_of(id))
			_block_falls(id, dir_w, world)
			var b_yaw := Basis(Vector3.UP, Obstacles.yaw_of(id)).inverse()
			var b_top: float = Obstacles.top_of(id) + 2.5
			_crush_who(func(p: Vector3) -> bool:
				var q: Vector3 = b_yaw * (p - c)
				return absf(q.x) < hv.x + 0.5 and absf(q.z) < hv.y + 0.5 and p.y < b_top)
			Scenery.current.damage_area(Vector3(c.x, c.y, c.z), 0.5)
	var g: float = Sim.height_at(at.x, at.z)
	# (on a roof, it is not in the street yet: `_length_down`, when it is)
	if not gradual:
		_street_under(at, dir_w, across)
	# the dust where it comes down, as high as what it came down on
	var yaw: float = atan2(dir_w.x, dir_w.z)
	CollapseDust.burst(world, Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, g, at.z)),
		Vector2(across, STRIP * 0.5), 0.0, maxf(10.0, tallest * 0.8) + 6.0 * (1.0 - t), 0.8,
		dir_w * 9.0)
	if tallest > 0.0 or int(t * 10.0) % 3 == 0:
		Sfx.play_at(world, "thump", Vector3(at.x, g + 2.0, at.z), 6.0, randf_range(0.45, 0.6), 1500.0)

## The cars and whoever is in the street under a length of it that is down.
func _street_under(at: Vector3, dir_w: Vector3, across: float) -> void:
	var g: float = Sim.height_at(at.x, at.z)
	var side_w := Vector3(dir_w.z, 0.0, -dir_w.x)
	for s2 in [-0.7, 0.0, 0.7]:
		var q2: Vector3 = at + side_w * across * float(s2)
		TownSet.crush(Vector3(q2.x, g, q2.z), STRIP * 0.6, dir_w * 4.0)
	_crush_at(Vector3(at.x, g, at.z), maxf(across, STRIP * 0.5) + 1.0)

var _was_crushed := false

## A falling tower has come down on part of it: every wall and floor whose
## middle `under` (a test of a point in the world) says is under it goes, on
## every storey, and then whatever no longer has enough under it comes down
## (`_settle`). Returns the height of the top it was hit at over its foot, 0
## if none of it was under.
func crushed_under(under: Callable, pad := 0.0, above := -INF) -> float:
	if _toppling or (not is_ruin and (Obstacles.gone(block_id) or Obstacles.is_rubble(block_id))):
		return 0.0
	finish_opening()
	var world: Node = get_tree().current_scene
	var any := false
	var top := 0.0
	_lumps_left = BLAST_LUMPS
	# whoever is in that part of it, or on its roof
	var inv: Transform3D = frame.affine_inverse()
	var roof_y: float = (_plan_base + _block_h if not is_ruin else frame.origin.y + 6.0) + 2.5
	_crush_who(func(p: Vector3) -> bool:
		var q: Vector3 = inv * p
		return absf(q.x) < half.x + 0.5 and absf(q.z) < half.y + 0.5 and p.y > above and p.y < roof_y \
			and bool(under.call(p, pad)))
	for k in storeys.size():
		var changed := false
		for p in (storeys[k] as Dictionary)["parts"]:
			if not bool(p[3]) or (block_id >= 0 and int(p[2]) == block_id):
				continue
			if not (String(p[4]) in ["wall", "inner", "column", "stump", "roof", "slab", "furn"]):
				continue
			var mid: Vector3 = p[1]
			var wm: Vector3 = frame * mid
			if wm.y < above or not under.call(wm, pad):
				continue
			_kill_part(p)
			if String(p[4]) == "wall":
				_rubble(world, p[0], mid, Vector3(0, mid.y + 3.0, 0))
			changed = true
			top = maxf(top, mid.y)
		if changed:
			any = true
			_grids.erase(k)
			_redraw(k)
	_lumps_left = 1 << 20
	# a tower not built up: what is over its floors is its block, and the
	# tower falling on it is on that
	if not any and tall() and not upper and under.call(frame * Vector3(0, _built_top, 0), half.length()):
		any = true
	# Crushed from the top down, a low one has nothing left to take by the last
	# of it: it still has to come down. It was left as its floor.
	if not any and not (above == -INF and _was_crushed):
		return 0.0
	_was_crushed = true
	_power_out()
	_smash_doors(-INF, INF)
	_break_core()
	Effects.wake_debris(frame, half, -1.0)
	if above > -INF:
		_smash_doors(above - frame.origin.y, INF)
		return top
	_settle()
	return maxf(top, _built_top) if tall() else top

## Everyone `under` (a test of a point in the world) says something has come
## down on, on foot or in a vehicle.
func _crush_who(under: Callable) -> void:
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "explosion"
	var by: Node = _crusher if is_instance_valid(_crusher) else null
	for n in Effects.on_foot(get_tree()) + get_tree().get_nodes_in_group("vehicles"):
		if not is_instance_valid(n) or not (n is Node3D) or not n.has_method("take_hit"):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		if under.call((n as Node3D).global_position + Vector3(0, 0.9, 0)):
			n.take_hit(1.0e5 if n is Tank else 1000.0, by)
	KillFeed.cause = was_cause

## Everyone within `r` of `at`, flat, and under 20 m over it.
func _crush_at(at: Vector3, r: float) -> void:
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "explosion"
	var who: Array = Effects.on_foot(get_tree())
	for n in who:
		if not is_instance_valid(n) or not (n is Node3D) or not n.has_method("take_hit"):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var p: Vector3 = (n as Node3D).global_position
		if Vector2(p.x - at.x, p.z - at.z).length() < r and p.y - at.y < 20.0:
			n.take_hit(1000.0, _crusher if is_instance_valid(_crusher) else null)
	KillFeed.cause = was_cause

## The tower as it falls, in one length to begin with (`_break_at`): the floors
## that were built, moved over to it as they stood, holes and cracks and all;
## over them the block, drawn as it was; and across the foot of it what it
## broke off at. Lengths are measured up it from the floor that failed.
func _tower_piece(piece: TowerFall, k: int, hp: Vector3, y_fail: float, h_up: float) -> Dictionary:
	var node := Node3D.new()
	node.name = "Section"
	piece.add_child(node)
	var off := Vector3(-hp.x, -y_fail, -hp.z)
	var floors: Array = []
	for j in range(k, storeys.size()):
		var mv: Variant = (storeys[j] as Dictionary)["mesh"]
		if not is_instance_valid(mv):
			continue
		var mi: MeshInstance3D = mv
		if j == k:
			# what is left of the floor that failed stays where it was
			var copy := MeshInstance3D.new()
			copy.mesh = mi.mesh
			for nm in ["Cracks", "Furniture"]:
				var ch: MeshInstance3D = mi.get_node_or_null(nm) as MeshInstance3D
				if ch != null:
					var c2 := MeshInstance3D.new()
					c2.mesh = ch.mesh
					c2.transform = ch.transform
					copy.add_child(c2)
			for cv: MeshInstance3D in _columns_drawn(j):
				var c3 := MeshInstance3D.new()
				c3.mesh = cv.mesh
				copy.add_child(c3)
			mi = copy
			node.add_child(mi)
		else:
			# (its columns go over with it, and not with the boxes they had)
			for p in (storeys[j] as Dictionary)["parts"]:
				if String(p[4]) in ["column", "stump"]:
					(p[5] as Dictionary).erase("mi")
			mi.reparent(node, false)
		mi.transform = Transform3D(Basis(), off)
		mi.reset_physics_interpolation()
		var lo: float = 0.0 if j == k else _floor_y(j) - y_fail
		if not floors.is_empty():
			floors[-1][2] = lo
		floors.append([mi, lo, h_up])
	# the glass goes with it, but is nothing a round can find any more
	Glass.let_go(node)
	var sec := {"node": node, "y0": 0.0, "y1": h_up, "th": 0.0, "w": 0.0, "held": [], "floors": floors,
		"block": null, "born": 0.0}
	if not upper:
		var foot: float = clampf(_built_top - y_fail, 0.0, h_up - 1.0)
		if not floors.is_empty():
			floors[-1][2] = foot
		piece.block_foot = foot
		piece.block_tall = h_up - foot
		sec["block"] = _block_length(piece, node, foot, h_up, 0.0, hp)
	var torn := _torn_base()
	piece.torn = torn.mesh
	torn.position = Vector3(-hp.x, 0.0, -hp.z)
	node.add_child(torn)
	sec["foot"] = torn
	return sec

## The drawings of storey `k`'s columns that are drawn by themselves (`_draw_column`).
func _columns_drawn(k: int) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for p in (storeys[k] as Dictionary)["parts"]:
		if bool(p[3]) and String(p[4]) in ["column", "stump"]:
			var mv: Variant = (p[5] as Dictionary).get("mi")
			if is_instance_valid(mv):
				out.append(mv)
	return out

## The block from `lo` to `hi` up the tower, on `node`, which starts at `y0`:
## the same windows on it, wherever it is cut.
func _block_length(piece: TowerFall, node: Node3D, lo: float, hi: float, y0: float, hp: Vector3) -> Array:
	var mmi: MultiMeshInstance3D = block_drawn(Vector3(half.x * 2.0, hi - lo, half.y * 2.0),
		style if style != Color() else Facade.style_of(block_at.x, block_at.z))
	var m: ShaderMaterial = Facade.falling_material()
	m.set_shader_parameter("foot_u", lo - piece.block_foot)
	m.set_shader_parameter("tall_u", piece.block_tall)
	m.set_shader_parameter("lit_u", 0.0)
	mmi.material_override = m
	mmi.position = Vector3(-hp.x, lo - y0, -hp.z)
	node.add_child(mmi)
	return [mmi, lo, hi, m]

## How many lengths a tower breaks into at most, and the least of one.
const LENGTHS := 5
const LENGTH_MIN := 12.0

## It breaks across at `y` up it, in its length `s`: what is over that goes on
## falling by itself. Nothing here is chosen at random but what flies off.
func _break_at(s: int, y: float, w: float) -> bool:
	var secs: Array = _f["secs"]
	var a: Dictionary = secs[s]
	if a["block"] == null or y < float((a["block"] as Array)[1]):
		# through built floors: between one and the next
		var to := INF
		for fl in a["floors"]:
			if float(fl[1]) >= y:
				to = minf(to, fl[1])
		if a["block"] != null:
			to = minf(to, (a["block"] as Array)[1])
		y = to
	if secs.size() >= LENGTHS or y > float(a["y1"]) - LENGTH_MIN \
			or y < maxf(float(a["y0"]), float(_f["bur"])) + LENGTH_MIN * 0.6:
		return false
	var piece: TowerFall = _f["piece"]
	var hp: Vector3 = _f["hp"]
	var node := Node3D.new()
	node.name = "Section"
	piece.add_child(node)
	var b := {"node": node, "y0": y, "y1": a["y1"], "th": a["th"], "w": w, "held": [], "floors": [],
		"block": null, "born": _f["t"], "foot": null}
	a["y1"] = y
	var keep: Array = []
	for fl in a["floors"]:
		if float(fl[1]) < y - 0.1:
			keep.append(fl)
			continue
		var mi: Node3D = fl[0]
		mi.reparent(node, false)
		mi.transform = Transform3D(Basis(), Vector3(-hp.x, -float(_f["y_fail"]) - y, -hp.z))
		mi.reset_physics_interpolation()
		(b["floors"] as Array).append(fl)
	a["floors"] = keep
	if a["block"] != null:
		var bl: Array = a["block"]
		(bl[0] as Node).queue_free()
		a["block"] = null
		if float(bl[1]) < y - 0.1:
			a["block"] = _block_length(piece, a["node"], bl[1], y, a["y0"], hp)
		b["block"] = _block_length(piece, node, maxf(y, bl[1]), bl[2], y, hp)
	# the break, seen from either side as it opens
	var under := MeshKit.mi(piece.torn, "Torn")
	under.position = Vector3(-hp.x, 0.0, -hp.z)
	node.add_child(under)
	var over := MeshKit.mi(piece.torn, "Torn")
	over.transform = Transform3D(Basis(Vector3.RIGHT, PI), Vector3(-hp.x, y - float(a["y0"]), -hp.z))
	(a["node"] as Node3D).add_child(over)
	secs.insert(s + 1, b)
	_f["hurt"] = float(_f["hurt"]) + 0.3
	_place_secs()
	node.reset_physics_interpolation()
	var world: Node = get_tree().current_scene
	var at: Vector3 = node.global_transform * Vector3(-hp.x, 0.0, -hp.z)
	CollapseDust.burst(world, Transform3D(Basis(Vector3.UP, float(_f["psi"])) * frame.basis, at), half, -5.0, 7.0, 0.7)
	for i in 14:
		var lp := Vector3(randf_range(-1, 1) * half.x, randf_range(-2.0, 2.0), randf_range(-1, 1) * half.y)
		var out: Vector3 = node.global_transform.basis * Vector3(lp.x, 0.0, lp.z).normalized()
		_shard(world, Vector3(randf_range(0.7, 2.2), randf_range(0.5, 1.3), randf_range(0.7, 2.0)),
			node.global_transform * (lp - Vector3(hp.x, 0.0, hp.z)), out * randf_range(2.0, 7.0) + Vector3(0, randf_range(0.0, 4.0), 0))
	Sfx.play_at(world, "thump", at, 8.0, 0.5, 2500.0)
	return true

## Every length of it put where it is: the first turned about its foot in the
## street, as much of it as has gone down into its own heap (`bur`) cut off
## there; each of the others about the end of the one before, on the side it is
## falling to, so that the break opens along its back.
func _place_secs() -> void:
	var secs: Array = _f["secs"]
	var base: Transform3D = _f["base"]
	var axis: Vector3 = _f["axis"]
	var sgn: float = _f["sgn"]
	var bur: float = _f["bur"]
	var hurt: float = clampf(float(_f["hurt"]) + float(_f["t"]) * 0.1 + float(_f["th"]) * 0.45, 0.0, 1.0)
	var at := Transform3D(Basis(Vector3.UP, float(_f["psi"])) * base.basis,
		base.origin - Vector3.UP * minf(float(_f["sink"]), float(_f["hinge_h"])))
	var was := 0.0
	for i in secs.size():
		var s: Dictionary = secs[i]
		at.basis = at.basis * Basis(axis, sgn * (float(s["th"]) - was))
		was = s["th"]
		var gt: Transform3D = at
		if i == 0:
			gt = at * Transform3D(Basis(), Vector3(0, -bur, 0))
			if not s.has("gone"):
				(s["foot"] as Node3D).position.y = bur
				for fl in s["floors"]:
					(fl[0] as Node3D).visible = float(fl[2]) > bur + 0.3
		else:
			# not quite in line, once it has come off
			var tw: float = fmod(float(i * 7 + block_id) * 0.618034, 1.0) - 0.5
			gt.basis = gt.basis * Basis(Vector3.UP, tw * 0.16 * clampf((float(_f["t"]) - float(s["born"])) / 1.5, 0.0, 1.0))
		if not s.has("gone"):
			(s["node"] as Node3D).global_transform = gt
		if s["block"] != null:
			var m: ShaderMaterial = (s["block"] as Array)[3]
			m.set_shader_parameter("broken", hurt)
			m.set_shader_parameter("cut_u", (bur if i == 0 else 0.0) - (_f["piece"] as TowerFall).block_foot)
		at.origin = gt * Vector3(0, float(s["y1"]) - float(s["y0"]), 0)

## Is `p` in what is falling?
func in_fall(p: Vector3, pad := 0.0) -> bool:
	if _f.is_empty():
		return false
	var hp: Vector3 = _f["hp"]
	for i in (_f["secs"] as Array).size():
		var s: Dictionary = _f["secs"][i]
		if s.has("gone"):
			continue
		var q: Vector3 = (s["node"] as Node3D).global_transform.affine_inverse() * p
		if absf(q.x + hp.x) < half.x + pad and absf(q.z + hp.z) < half.y + pad \
				and q.y > (float(_f["bur"]) if i == 0 else 0.0) and q.y < float(s["y1"]) - float(s["y0"]) + pad:
			return true
	return false

## What a tower that has gone over leaves where it stood, until its heap is
## laid (`_down`): the ground floor broken up under the weight that came down
## on it. The floor it had -- its tiles or its boards, not a scratch on them --
## was left lying there as the tower turned off it.
func _wreck_floor() -> void:
	if get_node_or_null("Wreck") != null:
		return
	var gm: Variant = (storeys[0] as Dictionary)["mesh"]
	if is_instance_valid(gm):
		for nd in (gm as Node).find_children("Floor*", "MeshInstance3D", true, false):
			(nd as Node).queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = block_id * 6151 + 29
	var st := MeshKit.begin()
	var lay := func(x: float, z: float, size: Vector3, tilt: float, up: float) -> void:
		var w: Vector3 = frame * Vector3(x, 0.0, z)
		var y: float = Sim.height_at(w.x, w.z) - frame.origin.y
		var axis := Vector3(rng.randf_range(-1, 1), 0.0, rng.randf_range(-1, 1))
		axis = axis.normalized() if axis.length() > 0.01 else Vector3.RIGHT
		Scenery.Rubble._box_at(st, Basis(axis, tilt) * Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)),
			size, Vector3(x, y + up, z))
	# the slab, broken into plates heaved up and driven down out of level
	var nx: int = maxi(3, roundi(half.x * 2.0 / 3.6))
	var nz: int = maxi(3, roundi(half.y * 2.0 / 3.6))
	var tx: float = half.x * 2.0 / nx
	var tz: float = half.y * 2.0 / nz
	for i in nx:
		for j in nz:
			lay.call(-half.x + tx * (i + 0.5), -half.y + tz * (j + 0.5),
				Vector3(tx * rng.randf_range(0.86, 1.08), 0.5, tz * rng.randf_range(0.86, 1.08)),
				rng.randf_range(0.02, 0.17), rng.randf_range(-0.12, 0.12))
	# the foot of its outside walls, snapped off
	for side in 4:
		var on_x: bool = side < 2
		var sg: float = 1.0 if side % 2 == 0 else -1.0
		var run: float = half.x if on_x else half.y
		var s: float = -run
		while s < run - 0.3:
			var w2: float = minf(rng.randf_range(0.8, 2.6), run - s)
			var h: float = rng.randf_range(0.3, 1.9)
			var o: float = sg * ((half.y if on_x else half.x) - TownSet.WALL_T * 0.5)
			var u: float = s + w2 * 0.5
			if rng.randf() < 0.75:
				lay.call(u if on_x else o, o if on_x else u,
					Vector3(w2, h, TownSet.WALL_T) if on_x else Vector3(TownSet.WALL_T, h, w2),
					rng.randf_range(0.0, 0.14), h * 0.4)
			s += w2
	# and what came down inside it, the most of it towards the middle
	for k in clampi(int(half.x * half.y / 3.0), 40, 130):
		var q := Vector2(rng.randf_range(-0.95, 0.95), rng.randf_range(-0.95, 0.95))
		var big: float = lerpf(2.6, 0.7, clampf(q.length(), 0.0, 1.0)) * rng.randf_range(0.5, 1.2)
		lay.call(q.x * half.x, q.y * half.y, Vector3(big * rng.randf_range(0.8, 1.7),
			big * rng.randf_range(0.3, 0.7), big * rng.randf_range(0.8, 1.5)),
			rng.randf_range(0.1, 0.7), big * 0.25)
	var mi := MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.47, 0.45, 0.42), 0.95, 0.0)), "Wreck")
	add_child(mi)
	mi.global_transform = frame

static var _torn_mat: Material = null

## The underside of the piece that falls, where it broke off the floors under
## it: the slab it stood on, and hanging from that what is left of the storey
## that gave way -- lengths of its outside wall snapped off short, columns,
## stubs of partition, and the bars out of the ends of them. A block has four
## sides and a roof, and as it went over there was nothing across the bottom:
## an empty box, seen into.
func _torn_base() -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = block_id * 7919 + 13
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var hx: float = half.x
	var hz: float = half.y
	var bar := func(x: float, z: float, y: float) -> void:
		var l: float = rng.randf_range(0.4, 1.3)
		_stamp(vv, nn, Vector3(0.07, l, 0.07), Vector3(x, y - l * 0.5, z))
	# the slab, its underside a hand below the foot of the walls
	_stamp(vv, nn, Vector3(hx * 2.0 - 0.04, SLAB, hz * 2.0 - 0.04), Vector3(0.0, SLAB * 0.5 - 0.12, 0.0))
	# round the edge, the wall broken off at whatever height
	var t := TownSet.WALL_T
	for side in 4:
		var on_x: bool = side < 2
		var sg: float = 1.0 if side % 2 == 0 else -1.0
		var run: float = hx if on_x else hz
		var s: float = -run
		while s < run - 0.2:
			var w: float = minf(rng.randf_range(0.7, 2.2), run - s)
			var h: float = rng.randf_range(0.3, 1.6) if rng.randf() < 0.6 else rng.randf_range(1.6, 3.6)
			var u: float = s + w * 0.5
			var o: float = sg * ((hz if on_x else hx) - t * 0.5 - 0.03)
			_stamp(vv, nn, Vector3(w, h, t) if on_x else Vector3(t, h, w),
				Vector3(u, -h * 0.5, o) if on_x else Vector3(o, -h * 0.5, u))
			if rng.randf() < 0.5:
				bar.call(u if on_x else o, o if on_x else u, -h)
			s += w
	# under the floor: beams both ways, and columns where they cross
	var nx: int = maxi(2, roundi(hx * 2.0 / 6.0))
	var nz: int = maxi(2, roundi(hz * 2.0 / 6.0))
	for i in range(1, nx):
		_stamp(vv, nn, Vector3(0.4, 0.8, hz * 2.0 - t * 2.0), Vector3(-hx + 2.0 * hx * i / nx, -0.45, 0.0))
	for j in range(1, nz):
		_stamp(vv, nn, Vector3(hx * 2.0 - t * 2.0, 0.7, 0.4), Vector3(0.0, -0.45, -hz + 2.0 * hz * j / nz))
	for i in range(1, nx):
		for j in range(1, nz):
			var x: float = -hx + 2.0 * hx * i / nx
			var z: float = -hz + 2.0 * hz * j / nz
			var h: float = rng.randf_range(1.2, 4.2)
			_stamp(vv, nn, Vector3(0.6, h, 0.6), Vector3(x, -h * 0.5, z))
			for q in [Vector2(-0.2, -0.2), Vector2(0.2, 0.2), Vector2(0.2, -0.2)]:
				bar.call(x + q.x, z + q.y, -h)
			# and a stub of partition off it
			if rng.randf() < 0.6:
				var l2: float = rng.randf_range(1.5, 4.0)
				var h2: float = rng.randf_range(0.8, 3.0)
				_stamp(vv, nn, Vector3(l2, h2, TownSet.PARTITION_T), Vector3(x + l2 * 0.5 + 0.3, -h2 * 0.5, z))
	if _torn_mat == null:
		_torn_mat = MeshKit.mat(Color(0.60, 0.575, 0.54), 0.96, 0.0)
	return MeshKit.mi(_array_mesh(vv, nn, _torn_mat), "TornBase")

static var _piece_mesh: ArrayMesh = null

## A town block's mesh, closed underneath as well: what stands on the ground
## has no need of it, and what is in the air does.
static func _make_piece_mesh() -> ArrayMesh:
	var m: ArrayMesh = SceneryMeshes.block_mesh(1.0, 1.0, 1.0, Color(0.22, 0.23, 0.25), Color(0.58, 0.59, 0.60))
	m.surface_set_material(0, Facade.block_material())
	var st := MeshKit.begin()
	MeshKit.quad_n(st, Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5), Vector3(0.5, 0, -0.5),
		Vector3(-0.5, 0, -0.5), Vector3.DOWN)
	return MeshKit.from_arrays(st.commit_to_arrays(), MeshKit.mat(Color(0.36, 0.345, 0.325), 0.96, 0.0), m)

## A block drawn as the town's are, `size` across, standing on its foot at the
## origin, in style `sty`.
static func block_drawn(size: Vector3, sty: Color) -> MultiMeshInstance3D:
	if _piece_mesh == null:
		_piece_mesh = _make_piece_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _piece_mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis().scaled(size), Vector3.ZERO))
	mm.set_instance_custom_data(0, sty)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi

## The piece of a tower that is falling: driven a physics tick at a time by
## the building it came off (`_fall_tick`), so it falls the same way on every
## machine, tick for tick.
##
## Down, it is not swapped for its debris: over `FADE` it goes to pieces into
## the ground while the slabs come up through it (`FallenRubble`). And all the
## while it falls the heap grows round its foot, the one that will lie there
## when it is down (`Scenery.Rubble`), with the spill of it out past the walls.
class TowerFall extends Node3D:
	const FADE := 2.4
	var shell: BuildingShell = null
	var block_foot := 0.0
	var block_tall := 1.0
	var torn: Mesh = null
	var depth := 10.0
	var _heap: Scenery.Rubble = null
	var _spill: MeshInstance3D = null
	var _grown := 0.0
	var _going := -1.0
	## The lengths of it lying down and going to pieces: [node, how long, what is drawn of it].
	var _fades: Array = []

	func _physics_process(delta: float) -> void:
		_fade(delta)
		if _going >= 0.0:
			_go(delta)
			return
		if not is_instance_valid(shell):
			queue_free()
			return
		shell._fall_tick(delta)

	func grow_heap(xf: Transform3D, h2: Vector2, peak: float) -> void:
		_heap = Scenery.Rubble.ghost_of(self, xf, h2, maxf(peak, 1.0))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(xf.origin.round())
		var st := MeshKit.begin()
		var run: float = (h2.x + h2.y) * 4.0
		for k in clampi(int(run * 1.6), 60, 220):
			var side: int = k % 4
			var u: float = rng.randf_range(-1.05, 1.05)
			var far: float = pow(rng.randf(), 1.8) * 6.0
			var p := Vector3(u * h2.x, 0.0, (h2.y + far) * (1.0 if side == 0 else -1.0)) if side < 2 \
				else Vector3((h2.x + far) * (1.0 if side == 2 else -1.0), 0.0, u * h2.y)
			var big: float = lerpf(2.6, 0.5, far / 6.0) * rng.randf_range(0.6, 1.2)
			var w: Vector3 = xf * p
			p.y = Sim.height_at(w.x, w.z) - xf.origin.y + big * 0.12
			Scenery.Rubble._box_at(st, Basis(Vector3(rng.randf_range(-1, 1), 0.0, 1.0).normalized(), rng.randf_range(-0.5, 0.5))
				* Basis(Vector3.UP, rng.randf() * TAU), Vector3(big * 1.3, big * 0.6, big), p)
		_spill = MeshKit.mi(MeshKit.finish(st, Scenery.Rubble._mat()), "Spill")
		_spill.top_level = true
		_spill.transform = xf
		add_child(_spill)
		heap_up(0.0)

	## How much of the heap has come down, 0 to 1. It never goes back.
	func heap_up(e: float) -> void:
		_grown = maxf(_grown, clampf(e, 0.03, 1.0))
		for n in [_heap, _spill]:
			if is_instance_valid(n):
				var b: Basis = (n as Node3D).transform.basis.orthonormalized()
				(n as Node3D).transform.basis = b * Basis.from_scale(Vector3(1.0, _grown, 1.0))

	func go() -> void:
		_going = 0.0

	func fade(n: Node3D) -> void:
		_fades.append([n, 0.0, n.find_children("*", "GeometryInstance3D", true, false)])

	func _fade(delta: float) -> void:
		for q in _fades.duplicate():
			var was: float = smoothstep(0.0, 1.0, float(q[1]) / FADE)
			q[1] = float(q[1]) + delta
			(q[0] as Node3D).global_position.y -= depth * (smoothstep(0.0, 1.0, float(q[1]) / FADE) - was)
			var thin: float = clampf((float(q[1]) / FADE - 0.35) / 0.65, 0.0, 1.0)
			for n in q[2]:
				if is_instance_valid(n):
					(n as GeometryInstance3D).transparency = thin
			if float(q[1]) >= FADE:
				(q[0] as Node3D).visible = false
				_fades.erase(q)

	func _go(delta: float) -> void:
		_going += delta
		heap_up(1.0)
		if is_instance_valid(_spill):
			_spill.position.y -= delta * 0.9
		# the real one is laid: the same heap, in the same place
		if is_instance_valid(_heap):
			for h in Scenery.Rubble.live:
				if is_instance_valid(h) and Vector2(h.global_position.x - _heap.global_position.x,
						h.global_position.z - _heap.global_position.z).length() < 2.0:
					_heap.queue_free()
					_heap = null
					break
		if _going > FADE and (not is_instance_valid(_heap) or _going > FADE + 1.0):
			queue_free()

## The fall under way (`_topple`, `_fall_tick`), and what it leaves lying.
var _f: Dictionary = {}
var _fallen: FallenRubble = null

## How far from its walls a heavy bomb still cuts a tower's legs from under it,
## and how many it takes up where its floors are not built out: a skyscraper
## hit once on the roof stands.
const FELL_NEAR := 8.0
const FELL_HIGH := 3
var _high_hits := 0

## A heavy bomb against it: near its foot, or in it low down, it comes down as
## a tower does, from the floor the bomb went off at.
func fell(at: Vector3) -> void:
	if is_ruin or _toppling or _settling or Obstacles.gone(block_id):
		return
	if _wait_for_it(fell.bind(at)):
		return
	var lp: Vector3 = frame.affine_inverse() * at
	var y: float = lp.y
	if Vector2(maxf(absf(lp.x) - half.x, 0.0), maxf(absf(lp.z) - half.y, 0.0)).length() > FELL_NEAR:
		return
	if y > _built_top + 12.0:
		_high_hits += 1
		if _high_hits < FELL_HIGH:
			return
	_topple(0 if y < _plan_base - frame.origin.y else clampi(_storey_at(y), 0, storeys.size() - 1))

## One tick of the tower going over: as a rod pivoting on its foot, pulled
## over by its own weight, its foot crumbling under it. Each length of it,
## from the foot out, meets whatever stands under it when it has turned far
## enough to: that is crushed (`_impact`), and takes some of its way off it
## -- a tall building a lot, the ground none -- and, struck off to one side,
## turns it aside. When it is down it breaks up where it lies.
func _fall_tick(delta: float) -> void:
	if _f.is_empty():
		return
	var f: Dictionary = _f
	var piece: TowerFall = f["piece"]
	var L: float = f["h_up"]
	var secs: Array = f["secs"]
	var now: float = float(f["t"]) + delta
	f["t"] = now
	var sink: float = f["sink"]
	if sink < float(f["sink_max"]):
		f["sink_v"] = float(f["sink_v"]) + 9.81 * 0.35 * delta
		sink = minf(sink + float(f["sink_v"]) * delta, float(f["sink_max"]))
	f["sink"] = sink
	# where it turns, over the street: gone down into itself, it turns at
	# the heap of its own floors, not under the street, and what has gone
	# down into that is gone from the foot of it
	var hinge_h: float = maxf(float(f["hinge_h"]) - sink, 0.0)
	var bur: float = maxf(sink - float(f["hinge_h"]), 0.0)
	f["bur"] = bur
	# held off to one side, it slides off that side: turned away from it
	var psi_v: float = float(f["psi_v"]) * (1.0 - minf(delta * 0.8, 1.0))
	# (in pieces, it is not one long lever any more; with some of it down, not at all)
	var turn: float = 1.0 if secs.size() == 1 else 0.15
	if (secs[0] as Dictionary).has("gone"):
		turn = 0.0
		psi_v = 0.0
	var psi: float = clampf(float(f["psi"]) + psi_v * delta, -0.9, 0.9)
	var dir: Vector3 = Basis(Vector3.UP, psi) * (f["dir0"] as Vector3)
	var across: float = f["across"]
	var struck: Dictionary = f["struck"]
	var tops: Dictionary = f["tops"]
	var tick: int = int(now * 60.0)
	var n_seg: int = ceili((L - bur) / STRIP)
	# each length of it a rod of its own, about the end of the one before it:
	# `jx` out along the street from the foot, `jy` over it
	var jx := 0.0
	var jy := hinge_h
	var down := true
	var s := 0
	while s < secs.size():
		var sec: Dictionary = secs[s]
		var y0: float = maxf(float(sec["y0"]), bur)
		var run: float = maxf(float(sec["y1"]) - y0, 1.0)
		if sec.has("gone"):
			jx += run
			s += 1
			continue
		var th: float = sec["th"]
		var w: float = float(sec["w"]) + 1.5 * 9.81 / (L if secs.size() == 1 else run) * sin(th) * delta
		var want: float = th + w * delta
		# flat on the street; or, broken off up on something, down till the
		# end of it is
		var lim: float = PI * 0.5 if s == 0 or jy < 0.3 else minf(acos(-minf(jy / run, 1.0)), 2.3)
		want = minf(want, lim)
		# what it is lying on now: each length it has come down on holds it up
		# as high as that still stands, and that is going down under it
		var lean := 0.0
		for hv in sec["held"]:
			var h_eff: float = _sinking_top(hv, now)
			var dx: float = float(hv[0]) - jx
			if h_eff < 1.0 or dx < 0.5 or (s == 0 and h_eff <= jy + 0.5):
				continue
			# (short of it now, or past the end of it: it has slid off that)
			if Vector2(dx, h_eff - jy).length() > run + STRIP * 0.5:
				continue
			var c_ang: float = atan2(dx, h_eff - jy)
			if c_ang < lim:
				lim = c_ang
				lean = float(hv[2])
		# and what it comes down on next: every length of it not down yet, not
		# only the next one out -- a tall building well along it is reached long
		# before the street nearer the foot is, and it went through that
		for i in n_seg:
			if struck.has(i):
				continue
			var d: float = (float(i) + 0.5) * STRIP
			if (s > 0 and d + bur < y0) or (s < secs.size() - 1 and d + bur >= float(sec["y1"])):
				continue
			var hit: Array = tops.get(i, [])
			if hit.is_empty() or tick - int(hit[2]) > 12:
				var th2: Array = _top_under((f["g0"] as Vector3) + dir * d, dir, across)
				hit = [th2[0], th2[1], tick]
				tops[i] = hit
			var hh: float = float(hit[0])
			if hh <= 1.0 or (s == 0 and hh <= jy + 0.5):
				continue
			# its face meets the top of it at the near side of that length
			var near: float = maxf(d - STRIP * 0.5, 0.5)
			var dx2: float = maxf(near - jx, 0.5)
			var th_c: float = atan2(dx2, hh - jy)
			if want < th_c:
				continue
			struck[i] = true
			_impact((f["g0"] as Vector3) + dir * d, dir, across, d / L, true)
			# it takes the blow: the more of the tower's weight it stops, the
			# taller it is and the nearer the foot
			var r: float = clampf(hh / L, 0.0, 1.0) * clampf(1.2 - d / L, 0.3, 1.0)
			var w0: float = w
			w *= clampf(1.0 - r * 1.8, 0.05, 0.8)
			psi_v -= float(hit[1]) * (0.12 + 0.5 * r) * turn
			(sec["held"] as Array).append([near, hh, float(hit[1]), now, _sink_time(hh)])
			if th_c < lim:
				lim = th_c
				lean = float(hit[1])
			# and its back is broken over it: what is past it goes on down
			var on: float = Vector2(dx2, hh - jy).length() + 1.0
			var broke := false
			if hh > 6.0 and th > 0.25 and w0 > 0.06:
				broke = _break_at(s, y0 + on, w0 * 0.9)
				if not broke and on > run - LENGTH_MIN and _break_at(s, y0 + run * 0.5, w):
					# caught by its end, with nothing under the middle of it: it
					# goes there, and the far half is what lies on that
					broke = true
					(secs[s + 1]["held"] as Array).append((sec["held"] as Array).pop_back())
					sec["w"] = w0
					w = w0
					lim = PI * 0.5
					for hv2 in sec["held"]:
						var dx3: float = float(hv2[0]) - jx
						if dx3 > 0.5 and _sinking_top(hv2, now) > jy + 0.5:
							lim = minf(lim, atan2(dx3, _sinking_top(hv2, now) - jy))
			if broke:
				# (it goes no further down into its foot)
				f["sink_max"] = maxf(sink, float(f["hinge_h"]))
				run = maxf(float(sec["y1"]) - y0, 1.0)
				break
		if want > lim:
			# resting on it: no faster than it gives way under it -- and if it
			# had gone into it, back out onto it
			want = lim
			w = minf(w, maxf(0.0, (lim - th) / maxf(delta, 1e-4)))
			psi_v -= lean * 0.35 * delta * turn
		sec["th"] = want
		sec["w"] = w
		down = down and want >= PI * 0.5 - 0.01 and jy < 0.5
		if down:
			# this much of it is down, whatever the rest is still lying on
			sec["rest"] = float(sec.get("rest", 0.0)) + delta
			if float(sec["rest"]) > 0.2:
				_length_down(sec, dir, bur)
		jx += sin(want) * run
		jy = maxf(jy + cos(want) * run, 0.0)
		s += 1
	_crush_jobs(now, false)
	f["th"] = secs[0]["th"]
	f["w"] = secs[0]["w"]
	f["psi"] = psi
	f["psi_v"] = psi_v
	_place_secs()
	piece.heap_up(maxf(sink / maxf(float(f["sink_max"]), 12.0), float(f["th"]) / 1.1))
	# dust out of its foot for as long as it is going down into it
	if sink < float(f["sink_max"]) and now - float(f["puff"]) > 0.7:
		f["puff"] = now
		CollapseDust.burst(get_tree().current_scene, frame, half, 0.0, 7.0, 0.35)
	# and whoever it is on now, where it is: in the street, on a roof it has
	# reached, on a floor it is coming down through. What it lands on was asked
	# by lengths along the ground, once, and a man on a roof was over all that.
	if tick % 4 == 0:
		_crush_who(func(p: Vector3) -> bool: return in_fall(p, 0.5))
	if now <= 30.0 and secs.any(func(q: Dictionary) -> bool: return not q.has("gone")):
		return
	for q in secs:
		if not (q as Dictionary).has("gone"):
			_length_down(q, dir, bur)
	_crush_jobs(INF, true)
	_f = {}
	var world: Node = get_tree().current_scene
	piece.go()
	# low, round its own foot: what was over it is lying in the street now
	CollapseDust.burst(world, frame, half, 0.0, 14.0, 1.0, dir * 5.0)
	_toppling = false
	_settling = false
	_fell_over = true
	_down()

## One length of it lying along the street: what it is on that it had not
## reached yet is hit, its slabs are laid, and it goes to pieces into them.
func _length_down(sec: Dictionary, dir: Vector3, bur: float) -> void:
	var f: Dictionary = _f
	sec["gone"] = true
	var lo: float = maxf(float(sec["y0"]) - bur, 0.0)
	var hi: float = maxf(float(sec["y1"]) - bur, lo + 1.0)
	var struck: Dictionary = f["struck"]
	for i in range(int(lo / STRIP), ceili(hi / STRIP)):
		var d: float = (float(i) + 0.5) * STRIP
		if d < lo or (d >= hi and hi < float(f["h_up"]) - bur - 0.1):
			continue
		if struck.has(i):
			_street_under((f["g0"] as Vector3) + dir * d, dir, f["across"])
			continue
		struck[i] = true
		_impact((f["g0"] as Vector3) + dir * d, dir, float(f["across"]), d / float(f["h_up"]))
	_lay_slabs(f, dir, lo, hi)
	var piece: TowerFall = f["piece"]
	piece.depth = 2.0 * (half.x if absf((f["axis"] as Vector3).z) > 0.5 else half.y)
	piece.fade(sec["node"])

## The opened buildings the tower is coming down into, taken down from the
## top as it comes: a few times a second, everything of them under it higher
## than it has got to; and when it has got to the bottom, all of it there,
## and the rest of the building left to stand or fall as it can.
func _crush_jobs(now: float, all: bool) -> void:
	if _f.is_empty():
		return
	var jobs: Array = _f["crush"]
	if jobs.is_empty() or (not all and int(now * 60.0) % 6 != 0):
		return
	for jb in jobs.duplicate():
		if not is_instance_valid(jb[0]):
			jobs.erase(jb)
			continue
		var other: BuildingShell = jb[0]
		var e: float = 1.0 if all else clampf((now - float(jb[2])) / float(jb[3]), 0.0, 1.0)
		if e >= 1.0:
			other.crushed_under(jb[1], SPLASH)
			jobs.erase(jb)
		else:
			other.crushed_under(jb[1], SPLASH, float(jb[4]) + float(jb[5]) * (1.0 - e * e))

## How long something `h` high takes to go down under a tower lying on it.
static func _sink_time(h: float) -> float:
	return clampf(sqrt(maxf(h, 1.0)) * 0.55, 1.6, 5.0)

## How high what a held length lies on still stands, `now`: [along, height,
## side, when it was hit, how long it takes to go].
static func _sinking_top(hv: Array, now: float) -> float:
	var e: float = clampf((now - float(hv[3])) / float(hv[4]), 0.0, 1.0)
	return float(hv[1]) * (1.0 - e * e)

## The tower lying along the street, broken into slabs: as long as a few
## storeys each, two across if it is broad, flattened to a third of its depth,
## each laid on whatever is under it -- the heap of what it fell on included.
## Worked out from where it lies, so it lies the same on every machine.
func _lay_slabs(f: Dictionary, dir: Vector3, lo: float, hi: float) -> void:
	if not is_instance_valid(_fallen):
		return
	var L: float = hi - lo
	var across: float = f["across"]
	var side_w := Vector3(dir.z, 0.0, -dir.x)
	var hp: Vector3 = f["hp"]
	# its depth along the way it fell: the side now facing up
	var depth: float = 2.0 * half.x if absf((f["axis"] as Vector3).z) > 0.5 else 2.0 * half.y
	var n: int = clampi(int(L / 12.0), 1, 22)
	var m: int = 2 if across * 2.0 > 22.0 else 1
	var seg: float = L / float(n)
	var sty: Color = style if style != Color() else Facade.style_of(block_at.x, block_at.z)
	var g0: Vector3 = f["g0"]
	var off: float = 1.0 + lo    # from its foot, where it lies
	for i in n:
		for jx in m:
			var hsh: float = fmod(float((i + int(lo)) * 13 + jx * 7 + block_id) * 0.618034, 1.0)
			var w_one: float = across * 2.0 / float(m)
			var lat: float = (float(jx) + 0.5) * w_one - across
			var at: Vector3 = g0 + dir * (off + (float(i) + 0.5) * seg) + side_w * lat
			var thick: float = clampf(depth * (0.28 + 0.14 * hsh), 3.5, 13.0)
			# no thicker than it can lie flat at
			thick = minf(thick, minf(w_one, seg) * 0.7)
			# its length along the fall. Laid across it, each lay over the
			# next one's place and on top of it: a tower that had come down was
			# a stair of slabs up in the air, and came down again.
			var yaw: float = atan2(dir.x, dir.z) + (hsh - 0.5) * 0.12
			_fallen.add_piece(at, Vector3(w_one * 0.94, thick, seg * 0.92), yaw, sty)
	_fallen.set_meta("from", hp)

## The tallest thing standing under a length of the fall, over the ground
## there, and how far off to one side of its line it stands (-1 to 1):
## [height, side].
func _top_under(at: Vector3, dir: Vector3, across: float) -> Array:
	var side_w := Vector3(dir.z, 0.0, -dir.x)
	var g: float = Sim.height_at(at.x, at.z)
	var best := 0.0
	var off := 0.0
	var reach: float = Vector2(STRIP, across).length() + 30.0
	for tv in TownSet.live:
		if not is_instance_valid(tv):
			continue
		for h in (tv as TownSet)._hollowed:
			if h.size() < 7 or not is_instance_valid(h[6]) or h[6] == self:
				continue
			var o: BuildingShell = h[6]
			if Obstacles.gone(o.block_id) or Obstacles.is_rubble(o.block_id):
				continue
			var q: Vector3 = o.frame.origin - at
			var pad: float = minf(o.half.x, o.half.y)
			if absf(q.dot(dir)) > STRIP * 0.5 + pad or absf(q.dot(side_w)) > across + pad:
				continue
			var top: float = o._plan_base + o._block_h - g
			if top > best:
				best = top
				off = clampf(q.dot(side_w) / (across + pad), -1.0, 1.0)
	for id in Obstacles.ids_in(Vector2(at.x - reach, at.z - reach), Vector2(at.x + reach, at.z + reach)):
		if Obstacles.gone(id) or Obstacles.is_rubble(id) or id == block_id or not Obstacles._squash.has(id) \
				or Obstacles._shelled.has(id):
			continue
		var hv: Vector2 = Obstacles.half_of(id)
		if hv.x < 2.0 or hv.y < 2.0:
			continue
		var q2: Vector3 = Obstacles.centre_of(id) - at
		var pad2: float = minf(hv.x, hv.y)
		if absf(q2.dot(dir)) > STRIP * 0.5 + pad2 or absf(q2.dot(side_w)) > across + pad2:
			continue
		var top2: float = Obstacles.top_of(id) - g
		if top2 > best:
			best = top2
			off = clampf(q2.dot(side_w) / (across + pad2), -1.0, 1.0)
	return [best, off]

## A town block the fall has come down on, brought down where it can be seen:
## it goes down into its own dust, leaning away from the blow, while its heap
## is laid under it; lumps of it thrown the way it was hit.
func _block_falls(id: int, push: Vector3, world: Node) -> void:
	var c: Vector3 = Obstacles.centre_of(id)
	var hv: Vector2 = Obstacles.half_of(id)
	var h: float = Obstacles.height_of(id)
	var yaw: float = Obstacles.yaw_of(id)
	var sty: Color = Scenery.current.block_style(c) if Scenery.current != null \
		and is_instance_valid(Scenery.current) else Facade.style_of(c.x, c.z)
	var size := Vector3(hv.x * 2.0, h, hv.y * 2.0)
	var node := Node3D.new()
	node.name = "BlockFalling"
	node.add_child(block_drawn(size, sty))
	world.add_child(node)
	var bs := Basis(Vector3.UP, yaw)
	node.global_transform = Transform3D(bs, c)
	node.reset_physics_interpolation()
	var p: Vector3 = Vector3(push.x, 0.0, push.z).normalized() if Vector3(push.x, 0.0, push.z).length() > 0.01 \
		else Vector3.RIGHT
	var lean_axis: Vector3 = Vector3.UP.cross(p).normalized()
	var t: float = _sink_time(h)
	var tw := node.create_tween()
	tw.tween_method(func(f: float) -> void:
		if is_instance_valid(node):
			var e: float = f * f
			node.global_transform = Transform3D(Basis(lean_axis, 0.22 * e) * bs, c - Vector3.UP * h * 0.92 * e),
		0.0, 1.0, t)
	tw.tween_callback(node.queue_free)
	CollapseDust.burst(world, Transform3D(bs, c), hv, 0.0, h * 0.9, 0.9, p * 7.0)
	# the top of it broken off and thrown down the way it was struck: slabs
	# that lie with the tower's, on its heap and in the street past it
	if is_instance_valid(_fallen) and h > 8.0:
		_after(t * 0.7, func() -> void: _block_top_slabs(c, hv, h, yaw, p, sty))

## The top of a block the tower came down on, broken off and lying past it.
func _block_top_slabs(c: Vector3, hv: Vector2, h: float, yaw: float, p: Vector3, sty: Color) -> void:
	if is_instance_valid(_fallen):
		var top_h: float = h * 0.3
		var n_s: int = 2 if maxf(hv.x, hv.y) < 14.0 else 3
		var side_p := Vector3(p.z, 0.0, -p.x)
		for k2 in n_s:
			var u: float = (float(k2) + 0.5) / float(n_s) * 2.0 - 1.0
			var at2: Vector3 = c + p * (maxf(hv.x, hv.y) * 0.6 + h * 0.2) + side_p * u * maxf(hv.x, hv.y) * 0.6
			_fallen.add_piece(at2, Vector3(hv.x * 2.0 / float(n_s) * 0.9, clampf(top_h * 0.5, 2.0, 7.0),
				hv.y * 1.2), yaw + u * 0.15, sty)

## The heap it leaves along where it fell: low mounds of it, in the field
## Every door hung in it between `lo` and `hi` (its frame, the door's foot),
## its own and the street doors of its ground floor alike: off its hinges and
## in pieces -- or, `quiet`, simply gone. A building down round them left
## them stood in the heap: a door asks whether the wall beside it is still
## there, and the heap was.
func _smash_doors(lo: float, hi: float, quiet := false) -> void:
	var inv: Transform3D = frame.affine_inverse()
	var n := 0
	for d in Door.all.duplicate():
		if not is_instance_valid(d):
			continue
		var door: Door = d
		if door.state == Door.GONE:
			continue
		var lp: Vector3 = inv * door.global_position
		if absf(lp.x) > half.x + 0.6 or absf(lp.z) > half.y + 0.6 or lp.y < lo - 0.3 or lp.y >= hi:
			continue
		if quiet:
			door.remove_quietly()
			continue
		# out from the middle and down; broken up only so many at once
		var out: Vector3 = frame.basis * Vector3(lp.x, 0.0, lp.z).normalized()
		n += 1
		door.smash(out * (5.0 if n <= 24 else 2.0) + Vector3(0, -1.0, 0))
