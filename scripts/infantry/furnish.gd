class_name Furnish
extends RefCounted
## What is in the rooms of a building that can be gone into (`BuildingShell`),
## and what is under foot in them.
##
## Every floor of every opened building was bare: walls, a slab, and the
## street's own paving running in under the door. Here each floor built to be
## gone into is furnished by what the building is -- flats have beds and
## wardrobes and a kitchen, offices desks and filing cabinets, the ground
## floor of a big block shelves of stock -- and floored in boards, tiles or
## lino.
##
## A piece of furniture is a part of its storey like a wall (`kind` "furn"):
## one box in the obstacle field the size of it, so it stops a man, and the men
## who route through a floor (`BuildingShell._grid`) go round it; it drops with
## its storey and is crushed when the one over it lands, and a blast in the room
## takes it. It is drawn as a few boxes in its own colours over the box, and
## those are what a round and a line of sight meet (`segment`): boards, books,
## and the air under a table.
##
## Every piece is chosen and put down from the building's own seed: the same
## rooms on every machine in a match.

## [width, height, depth, against a wall, top to put something on] and the
## boxes it is drawn as: [size, middle (x across it, y up from the floor, z
## out from the wall it stands against), colour key] each. Its back is at
## z = -depth / 2.
const WOOD := Color(0.42, 0.28, 0.17)
const DARK := Color(0.24, 0.16, 0.10)
const PALE := Color(0.70, 0.58, 0.42)
const WHITE := Color(0.86, 0.86, 0.83)
const STEEL := Color(0.46, 0.48, 0.50)
const BLACK := Color(0.09, 0.09, 0.10)
const LINEN := Color(0.84, 0.82, 0.76)

## What each kind of floor has in it: [piece, weight].
const TABLES := {
	"home": [["bed", 30], ["wardrobe", 20], ["bookcase", 16], ["sofa", 20], ["dresser", 16],
		["kitchen", 12], ["fridge", 10], ["tv", 12], ["desk", 8], ["dining", 18]],
	"office": [["desk", 40], ["filing", 22], ["bookcase", 14], ["sofa", 6], ["meeting", 10],
		["kitchen", 4], ["crates", 6]],
	"shop": [["shelf", 44], ["till", 8], ["crates", 14], ["gondola", 30], ["fridge", 8]],
}

## How much of each there is to go through, against a wall as thick
## (`Firearm.PEN` is in metres of that). Behind its doors a wardrobe is coats and
## air; a filing cabinet is steel, and paper all the way back. What is drawn
## thinner than `THIN` is a board, whatever it is part of.
const FULL := {"bed": 0.10, "wardrobe": 0.12, "bookcase": 0.28, "sofa": 0.12, "dresser": 0.16,
	"kitchen": 0.15, "fridge": 0.20, "tv": 0.16, "desk": 0.16, "filing": 0.42, "shelf": 0.20,
	"till": 0.16, "crates": 0.25, "dining": 0.16, "meeting": 0.16, "gondola": 0.20}
const THIN := 0.07
const BOARD := 0.3

## How many tries at a piece for every square metre of floor, and how many
## pieces to stop at.
const TRIES_PER_M2 := 0.11
const PIECES_PER_M2 := 0.045

## Off only to measure what it costs, or to tell it from something else
## (`--nofurniture`).
static var on := true

## The render layer what is only ever seen indoors is drawn on: furniture,
## floors, the lamps. The sky's blue fill light (`World`), which has no
## shadows and so came straight through the walls, leaves it out.
const INDOOR_LAYER := 1 << 13

static var _mat: StandardMaterial3D = null
static var _floor_shader: Shader = null
static var _floor_mats: Dictionary = {}

## The box a piece is drawn as, and what it is: see the constants above.
static func piece(id: String, rng: RandomNumberGenerator) -> Dictionary:
	var fab := Color.from_hsv(rng.randf(), rng.randf_range(0.25, 0.55), rng.randf_range(0.35, 0.6))
	var wood: Color = [WOOD, DARK, PALE][rng.randi() % 3]
	var b: Array = []
	match id:
		"bed":
			var w: float = [0.95, 1.4, 1.6][rng.randi() % 3]
			b = [[Vector3(w, 0.3, 2.0), Vector3(0, 0.2, 0), wood],
				[Vector3(w - 0.08, 0.2, 1.92), Vector3(0, 0.45, 0.02), LINEN],
				[Vector3(w - 0.06, 0.06, 1.25), Vector3(0, 0.57, 0.32), fab],
				[Vector3(minf(w - 0.3, 0.9), 0.12, 0.38), Vector3(0, 0.6, -0.68), WHITE],
				[Vector3(w, 0.95, 0.07), Vector3(0, 0.475, -0.965), wood]]
			return {"w": w, "h": 0.6, "d": 2.0, "wall": true, "top": true, "boxes": b}
		"wardrobe":
			b = [[Vector3(1.2, 2.0, 0.6), Vector3(0, 1.0, 0), wood],
				[Vector3(0.015, 1.86, 0.02), Vector3(0, 1.0, 0.305), DARK],
				[Vector3(0.03, 0.2, 0.03), Vector3(-0.06, 1.05, 0.32), STEEL],
				[Vector3(0.03, 0.2, 0.03), Vector3(0.06, 1.05, 0.32), STEEL]]
			return {"w": 1.2, "h": 2.0, "d": 0.6, "wall": true, "top": false, "boxes": b}
		"bookcase":
			b = [[Vector3(1.0, 1.9, 0.04), Vector3(0, 0.95, -0.155), wood],
				[Vector3(0.04, 1.9, 0.35), Vector3(-0.48, 0.95, 0), wood],
				[Vector3(0.04, 1.9, 0.35), Vector3(0.48, 0.95, 0), wood]]
			for s in 5:
				var y: float = 0.06 + float(s) * 0.44
				b.append([Vector3(0.92, 0.03, 0.33), Vector3(0, y, 0), wood])
				if s < 4:
					# books, in runs
					var x: float = -0.44
					while x < 0.4:
						var bw: float = rng.randf_range(0.08, 0.22)
						var bh: float = rng.randf_range(0.2, 0.32)
						if rng.randf() < 0.85:
							b.append([Vector3(bw - 0.01, bh, 0.24), Vector3(x + bw * 0.5, y + 0.015 + bh * 0.5, -0.02),
								Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.7), rng.randf_range(0.25, 0.6))])
						x += bw
			return {"w": 1.0, "h": 1.9, "d": 0.35, "wall": true, "top": false, "boxes": b}
		"sofa":
			b = [[Vector3(2.0, 0.42, 0.9), Vector3(0, 0.21, 0), fab],
				[Vector3(2.0, 0.45, 0.22), Vector3(0, 0.62, -0.34), fab],
				[Vector3(0.2, 0.25, 0.9), Vector3(-0.9, 0.55, 0), fab.darkened(0.1)],
				[Vector3(0.2, 0.25, 0.9), Vector3(0.9, 0.55, 0), fab.darkened(0.1)],
				[Vector3(0.78, 0.12, 0.62), Vector3(-0.4, 0.48, 0.1), fab.lightened(0.08)],
				[Vector3(0.78, 0.12, 0.62), Vector3(0.4, 0.48, 0.1), fab.lightened(0.08)]]
			return {"w": 2.0, "h": 0.85, "d": 0.9, "wall": true, "top": false, "boxes": b}
		"dresser":
			b = [[Vector3(1.0, 0.85, 0.5), Vector3(0, 0.425, 0), wood]]
			for s in 3:
				b.append([Vector3(0.9, 0.012, 0.01), Vector3(0, 0.27 + float(s) * 0.25, 0.252), DARK])
				b.append([Vector3(0.14, 0.025, 0.025), Vector3(0, 0.17 + float(s) * 0.25, 0.26), STEEL])
			return {"w": 1.0, "h": 0.85, "d": 0.5, "wall": true, "top": true, "boxes": b}
		"kitchen":
			var kw: float = [1.8, 2.4, 3.0][rng.randi() % 3]
			b = [[Vector3(kw, 0.86, 0.6), Vector3(0, 0.43, 0), WHITE],
				[Vector3(kw + 0.02, 0.04, 0.62), Vector3(0, 0.88, 0.01), DARK],
				[Vector3(0.5, 0.02, 0.4), Vector3(kw * 0.25, 0.9, 0.02), STEEL],
				[Vector3(0.04, 0.3, 0.04), Vector3(kw * 0.25, 1.05, -0.2), STEEL],
				[Vector3(kw, 0.7, 0.35), Vector3(0, 1.85, -0.125), WHITE]]
			for s in int(kw / 0.6):
				b.append([Vector3(0.01, 0.7, 0.01), Vector3(-kw * 0.5 + 0.6 * float(s + 1), 0.43, 0.301), STEEL])
			return {"w": kw, "h": 0.9, "d": 0.6, "wall": true, "top": true, "boxes": b, "tall_back": 2.2}
		"fridge":
			b = [[Vector3(0.7, 1.8, 0.68), Vector3(0, 0.9, 0), WHITE if rng.randf() < 0.7 else STEEL],
				[Vector3(0.68, 0.01, 0.01), Vector3(0, 1.2, 0.342), STEEL],
				[Vector3(0.03, 0.4, 0.04), Vector3(0.28, 1.45, 0.36), STEEL]]
			return {"w": 0.7, "h": 1.8, "d": 0.68, "wall": true, "top": false, "boxes": b}
		"tv":
			b = [[Vector3(1.4, 0.5, 0.45), Vector3(0, 0.25, 0), wood],
				[Vector3(1.1, 0.64, 0.05), Vector3(0, 0.88, -0.05), BLACK],
				[Vector3(0.3, 0.06, 0.2), Vector3(0, 0.53, -0.05), BLACK]]
			return {"w": 1.4, "h": 0.6, "d": 0.45, "wall": true, "top": true, "boxes": b}
		"desk":
			b = _table(1.3, 0.75, 0.7, wood, Vector3(0, 0, -0.25))
			b.append_array(_chair(Vector3(0, 0, 0.3), fab, true))
			if rng.randf() < 0.6:
				b.append([Vector3(0.5, 0.32, 0.04), Vector3(0, 0.95, -0.45), BLACK])
				b.append([Vector3(0.12, 0.2, 0.12), Vector3(0, 0.84, -0.45), BLACK])
			return {"w": 1.3, "h": 0.76, "d": 1.2, "wall": true, "top": true, "boxes": b}
		"filing":
			b = [[Vector3(0.5, 1.3, 0.6), Vector3(0, 0.65, 0), STEEL]]
			for s in 4:
				b.append([Vector3(0.46, 0.01, 0.01), Vector3(0, 0.32 * float(s + 1) - 0.02, 0.302), DARK])
				b.append([Vector3(0.14, 0.02, 0.03), Vector3(0, 0.32 * float(s) + 0.2, 0.31), BLACK])
			return {"w": 0.5, "h": 1.3, "d": 0.6, "wall": true, "top": false, "boxes": b}
		"shelf":
			var sw: float = [1.8, 2.4][rng.randi() % 2]
			b = _shelves(sw, 1.8, 0.5, rng, true)
			return {"w": sw, "h": 1.8, "d": 0.5, "wall": true, "top": false, "boxes": b}
		"till":
			b = [[Vector3(1.8, 0.95, 0.7), Vector3(0, 0.475, 0), wood],
				[Vector3(1.82, 0.04, 0.72), Vector3(0, 0.97, 0), DARK],
				[Vector3(0.38, 0.22, 0.32), Vector3(0.5, 1.1, 0), BLACK]]
			return {"w": 1.8, "h": 1.0, "d": 0.7, "wall": true, "top": true, "boxes": b}
		"crates":
			b = []
			for i in 3:
				var cs: float = rng.randf_range(0.45, 0.6)
				var at := Vector3(rng.randf_range(-0.25, 0.25), cs * 0.5, rng.randf_range(-0.15, 0.15))
				if i == 1:
					at = Vector3(-0.3, cs * 0.5, 0.0)
				elif i == 2:
					at = Vector3(0.0, 0.6 + cs * 0.5, -0.05)
				b.append([Vector3(cs, cs, cs), at, Color(0.55, 0.42, 0.26).darkened(rng.randf() * 0.2)])
			return {"w": 1.2, "h": 1.15, "d": 0.75, "wall": true, "top": false, "boxes": b}
		"dining":
			b = _table(1.6, 0.76, 0.9, wood, Vector3.ZERO)
			for c in [[Vector3(-0.4, 0, -0.75), false], [Vector3(0.4, 0, -0.75), false],
					[Vector3(-0.4, 0, 0.75), true], [Vector3(0.4, 0, 0.75), true]]:
				b.append_array(_chair(c[0], fab, bool(c[1])))
			return {"w": 1.6, "h": 0.76, "d": 2.1, "wall": false, "top": true, "boxes": b, "coll_d": 0.9}
		"meeting":
			b = _table(2.6, 0.76, 1.1, wood, Vector3.ZERO)
			for i in 3:
				var x: float = -0.85 + 0.85 * float(i)
				b.append_array(_chair(Vector3(x, 0, -0.85), fab, false))
				b.append_array(_chair(Vector3(x, 0, 0.85), fab, true))
			return {"w": 2.6, "h": 0.76, "d": 2.3, "wall": false, "top": true, "boxes": b, "coll_d": 1.1}
		"gondola":
			b = _shelves(3.0, 1.5, 0.45, rng, false)
			for bx in _shelves(3.0, 1.5, 0.45, rng, false):
				var m: Vector3 = bx[1]
				b.append([bx[0], Vector3(m.x, m.y, -m.z), bx[2]])
			return {"w": 3.0, "h": 1.5, "d": 0.95, "wall": false, "top": false, "boxes": b}
	return {}

static func _table(w: float, h: float, d: float, c: Color, at: Vector3) -> Array:
	var out: Array = [[Vector3(w, 0.04, d), at + Vector3(0, h - 0.02, 0), c]]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append([Vector3(0.05, h - 0.04, 0.05),
				at + Vector3(sx * (w * 0.5 - 0.06), (h - 0.04) * 0.5, sz * (d * 0.5 - 0.06)), c.darkened(0.15)])
	return out

## A chair at `at`, its back away from the table: towards +z, or -z with
## `back_out` false.
static func _chair(at: Vector3, c: Color, back_out: bool) -> Array:
	var s: float = 1.0 if back_out else -1.0
	var out: Array = [[Vector3(0.44, 0.05, 0.44), at + Vector3(0, 0.45, 0), c],
		[Vector3(0.44, 0.48, 0.04), at + Vector3(0, 0.71, s * 0.2), c.darkened(0.2)]]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append([Vector3(0.035, 0.43, 0.035), at + Vector3(sx * 0.19, 0.215, sz * 0.19), STEEL])
	return out

## Shelving `w` wide, with stock on it: its back at z = -d / 2.
static func _shelves(w: float, h: float, d: float, rng: RandomNumberGenerator, backed: bool) -> Array:
	var out: Array = []
	if backed:
		out.append([Vector3(w, h, 0.03), Vector3(0, h * 0.5, -d * 0.5 + 0.015), STEEL])
	for sx in [-1.0, 1.0]:
		out.append([Vector3(0.04, h, d), Vector3(sx * (w * 0.5 - 0.02), h * 0.5, 0), STEEL])
	var n: int = 4
	for s in n:
		var y: float = 0.1 + float(s) * (h - 0.15) / float(n - 1)
		out.append([Vector3(w - 0.08, 0.03, d - 0.04), Vector3(0, y, 0), STEEL.lightened(0.15)])
		if s == n - 1:
			continue
		var x: float = -w * 0.5 + 0.06
		var hue: float = rng.randf()
		while x < w * 0.5 - 0.15:
			var gw: float = rng.randf_range(0.1, 0.3)
			var gh: float = rng.randf_range(0.12, 0.3)
			if rng.randf() < 0.75:
				out.append([Vector3(gw - 0.015, gh, d - 0.12), Vector3(x + gw * 0.5, y + 0.015 + gh * 0.5, 0),
					Color.from_hsv(fmod(hue + rng.randf_range(-0.08, 0.08) + 1.0, 1.0),
					rng.randf_range(0.4, 0.8), rng.randf_range(0.45, 0.85))])
			x += gw
	return out

## What floor `k` of `sh` is used as, from the building's seed and size.
static func use_of(sh: BuildingShell, k: int) -> String:
	return use_at(sh.half, sh.block_at, k)

static func use_at(half: Vector2, at: Vector3, k: int) -> String:
	# (a petrol station's shop is a shop, and the launch base's offices offices)
	if Scenery.current != null and is_instance_valid(Scenery.current):
		var known: String = Scenery.current.wayside.use_at(at, k)
		if known != "":
			return known
	var area: float = half.x * half.y * 4.0
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(roundi(at.x), roundi(at.z), 77))
	var office: bool = area > 300.0 and r.randf() < 0.4
	if k == 0:
		# the street floor of a big block is a shop more often than not
		if area > 220.0 and r.randf() < 0.65:
			return "shop"
		return "office" if office else "home"
	return "office" if office else "home"

## Furnish floor `k` of `sh`: pieces put down against its walls and in the
## middle of its rooms, each a part of the storey. Returns how many.
##
## Worked out on a plan of the floor drawn from the storey's own parts
## (`Plan`), not by asking the obstacle field: a few hundred tries a building
## at twenty questions of the field each was a tenth of a second a building.
static func fill(sh: BuildingShell, k: int) -> int:
	if k >= sh.storeys.size() or not on:
		return 0
	var use: String = use_of(sh, k)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(sh.block_at.x * 2.0), roundi(sh.block_at.z * 2.0), 31 + k))
	var parts: Array = (sh.storeys[k] as Dictionary)["parts"]
	var fy: float = sh.floor_y(k)
	var wt: float = TownSet.WALL_T + 0.02
	var hx: float = sh.half.x - wt
	var hz: float = sh.half.y - wt
	var area: float = hx * hz * 4.0
	# (a third as many again as there were: what is turned away from in
	# front of a window is put somewhere else, not left out)
	var tries: int = clampi(roundi(area * TRIES_PER_M2 * 1.35), 8, 80)
	var want: int = clampi(roundi(area * PIECES_PER_M2), 2, 24)
	var plan := Plan.new(hx, hz)
	plan.draw(sh, parts, fy)
	var table: Array = TABLES[use]
	var total := 0
	for e in table:
		total += int(e[1])
	var placed := 0
	for _t in tries:
		if placed >= want:
			break
		var pick: int = rng.randi() % total
		var id := ""
		for e in table:
			pick -= int(e[1])
			if pick < 0:
				id = String(e[0])
				break
		var pc: Dictionary = piece(id, rng)
		if pc.is_empty():
			continue
		pc["full"] = float(FULL[id])
		var at: Array = _spot(sh, k, fy, plan, pc, rng)
		if at.is_empty():
			continue
		_put(sh, parts, pc, at[0], at[1])
		plan.add_piece(at[0], at[1], pc)
		placed += 1
	return placed

## A floor's plan, a fifth of a metre a cell, in the building's frame: what
## stands in each cell at a knee's, a chest's and a head's height, what a man
## standing there would walk into, and where nothing is to go (doorways, the
## stairwell, the lift). Off the floor counts as all of them.
class Plan:
	const CELL := 0.2
	const KNEE := 1
	const CHEST := 2
	const HEAD := 4
	const BODY := 8
	const KEEP := 16
	var hx := 0.0
	var hz := 0.0
	var nx := 0
	var nz := 0
	var bits := PackedByteArray()
	## What stands at knee height, as rects, for finding the wall a piece
	## goes against exactly.
	var walls: Array = []
	## The outside walls, which stand past the plan's edge: [rect, bits] each.
	var outer: Array = []

	func _init(half_x: float, half_z: float) -> void:
		hx = half_x
		hz = half_z
		nx = ceili(hx * 2.0 / CELL)
		nz = ceili(hz * 2.0 / CELL)
		bits.resize(nx * nz)

	func mark(r: Rect2, b: int) -> void:
		var i0: int = maxi(0, int(floor((r.position.x + hx) / CELL)))
		var i1: int = mini(nx - 1, int(floor((r.end.x + hx) / CELL)))
		var j0: int = maxi(0, int(floor((r.position.y + hz) / CELL)))
		var j1: int = mini(nz - 1, int(floor((r.end.y + hz) / CELL)))
		for j in range(j0, j1 + 1):
			var row: int = j * nx
			for i in range(i0, i1 + 1):
				bits[row + i] = bits[row + i] | b

	## Whether any cell in `r` has any of `b`.
	func any(r: Rect2, b: int) -> bool:
		if r.position.x < -hx or r.position.y < -hz or r.end.x > hx or r.end.y > hz:
			return true
		var a0: int = int(floor((r.position.x + hx) / CELL))
		var a1: int = mini(nx - 1, int(floor((r.end.x + hx) / CELL)))
		var c0: int = int(floor((r.position.y + hz) / CELL))
		var c1: int = mini(nz - 1, int(floor((r.end.y + hz) / CELL)))
		for jj in range(c0, c1 + 1):
			var rw: int = jj * nx
			for ii in range(a0, a1 + 1):
				if bits[rw + ii] & b:
					return true
		return false

	func at(x: float, z: float) -> int:
		if absf(x) >= hx or absf(z) >= hz:
			# in the outside wall: what of it stands there. It was all of it
			# taken for solid, and wardrobes stood across the windows.
			if absf(x) > hx + TownSet.WALL_T or absf(z) > hz + TownSet.WALL_T:
				return 31
			var b := 0
			for w in outer:
				if (w[0] as Rect2).has_point(Vector2(x, z)):
					b |= int(w[1])
			return b
		return bits[int(floor((z + hz) / CELL)) * nx + int(floor((x + hx) / CELL))]

	## The storey's walls, stairs and what is already in it, at `fy`.
	func draw(sh: BuildingShell, parts: Array, fy: float) -> void:
		for p in parts:
			if not bool(p[3]) or not (String(p[4]) in ["wall", "inner", "furn", "stair"]):
				continue
			var size: Vector3 = p[0]
			var mid: Vector3 = p[1]
			var lo: float = mid.y - size.y * 0.5
			var hi: float = mid.y + size.y * 0.5
			var b := 0
			if lo <= fy + 0.4 and hi >= fy + 0.4:
				b |= KNEE
			if lo <= fy + 1.45 and hi >= fy + 1.45:
				b |= CHEST
			if lo <= fy + 2.05 and hi >= fy + 2.05:
				b |= HEAD
			if hi > fy + 0.05 and lo < fy + 1.85:
				b |= BODY
			if b == 0:
				continue
			var r := Rect2(mid.x - size.x * 0.5, mid.z - size.z * 0.5, size.x, size.z)
			mark(r, b)
			if r.position.x < -hx or r.position.y < -hz or r.end.x > hx or r.end.y > hz:
				outer.append([r, b])
			if b & KNEE:
				walls.append(r)
		for r in sh.keep_out_rects():
			mark(r, KEEP)
		# the doorways: a door's own, and room to come through it
		var inv: Transform3D = sh.frame.affine_inverse()
		var fw: Vector3 = sh.frame * Vector3(0, fy, 0)
		for dn in Door.near(fw, Vector2(hx, hz).length() + 3.0):
			var dp: Vector3 = dn.global_position
			if absf(dp.y - fw.y) > 2.6:
				continue
			var l: Vector3 = inv * dp
			if absf(l.x) > hx + 2.0 or absf(l.z) > hz + 2.0:
				continue
			mark(Rect2(l.x - 1.5, l.z - 1.5, 3.0, 3.0), KEEP)
		# the gaps left in the walls, which have no door to find: two
		# lengths of wall in line with a man's width or a door's between them
		var lines: Dictionary = {}
		for r in walls:
			var rr: Rect2 = r
			var thin_x: bool = rr.size.x < rr.size.y
			if minf(rr.size.x, rr.size.y) > 0.6:
				continue
			var key: int = roundi((rr.get_center().x if thin_x else rr.get_center().y) * 5.0) * 2 + (1 if thin_x else 0)
			if not lines.has(key):
				lines[key] = []
			(lines[key] as Array).append(rr)
		for key in lines:
			var run: Array = lines[key]
			var thin: bool = (int(key) & 1) == 1
			run.sort_custom(func(a: Rect2, b2: Rect2) -> bool:
				return (a.position.y if thin else a.position.x) < (b2.position.y if thin else b2.position.x))
			for i in range(run.size() - 1):
				var ra: Rect2 = run[i]
				var rb: Rect2 = run[i + 1]
				var e0: float = ra.end.y if thin else ra.end.x
				var s1: float = rb.position.y if thin else rb.position.x
				var gap: float = s1 - e0
				if gap < 0.5 or gap > 3.2:
					continue
				var m: float = (e0 + s1) * 0.5
				var o: float = ra.get_center().x if thin else ra.get_center().y
				var gc := Vector2(o, m) if thin else Vector2(m, o)
				mark(Rect2(gc - Vector2(gap * 0.5 + 0.6, gap * 0.5 + 0.6),
					Vector2(gap + 1.2, gap + 1.2)), KEEP)

	## How far from `q` along `dir` (one of the four ways) the nearest thing
	## standing at knee height is, or INF.
	func to_wall(q: Vector2, dir: Vector2) -> float:
		var best: float = INF
		# the plan's own edge is the outside wall's face
		if dir.x > 0.5:
			best = hx - q.x
		elif dir.x < -0.5:
			best = q.x + hx
		elif dir.y > 0.5:
			best = hz - q.y
		else:
			best = q.y + hz
		for r in walls:
			var rr: Rect2 = r
			if absf(dir.x) > 0.5:
				if q.y < rr.position.y or q.y > rr.end.y:
					continue
				var dd: float = (rr.position.x - q.x) if dir.x > 0.0 else (q.x - rr.end.x)
				if dd >= -0.01 and dd < best:
					best = dd
			else:
				if q.x < rr.position.x or q.x > rr.end.x:
					continue
				var dd2: float = (rr.position.y - q.y) if dir.y > 0.0 else (q.y - rr.end.y)
				if dd2 >= -0.01 and dd2 < best:
					best = dd2
		return best

	func add_piece(c: Vector3, back: Vector3, pc: Dictionary) -> void:
		var r: Rect2 = Furnish._foot(c, back, pc)
		var h: float = pc["h"]
		var b: int = BODY | KNEE
		if h > 1.3:
			b |= CHEST
		if h > 1.9:
			b |= HEAD
		mark(r, b)

## Piece `pc`'s footprint, at `c` (frame) with its back to `back`.
static func _foot(c: Vector3, back: Vector3, pc: Dictionary) -> Rect2:
	var hw: float = float(pc["w"]) * 0.5
	var hd: float = float(pc["d"]) * 0.5
	var ex: float = absf(back.z) * hw + absf(back.x) * hd
	var ez: float = absf(back.x) * hw + absf(back.z) * hd
	return Rect2(c.x - ex, c.z - ez, ex * 2.0, ez * 2.0)

## Where piece `pc` can go on floor `k`: [middle on the floor (frame), the way
## its back faces (frame, flat, along x or z)] or empty.
static func _spot(sh: BuildingShell, k: int, fy: float, plan: Plan, pc: Dictionary,
		rng: RandomNumberGenerator) -> Array:
	var w: float = pc["w"]
	var d: float = pc["d"]
	var h: float = pc["h"]
	var tall: float = maxf(h, float(pc.get("tall_back", 0.0)))
	var dirs: Array = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var q := Vector3(rng.randf_range(-plan.hx + 0.6, plan.hx - 0.6), 0.0,
		rng.randf_range(-plan.hz + 0.6, plan.hz - 0.6))
	var back: Vector3 = dirs[rng.randi() % 4]
	var c: Vector3 = q
	if bool(pc["wall"]):
		var dist: float = plan.to_wall(Vector2(q.x, q.z), Vector2(back.x, back.z))
		if dist == INF or dist > 14.0:
			return []
		c = q + back * (dist - d * 0.5 - 0.03)
	c.y = fy
	var along := Vector3(-back.z, 0, back.x)
	var half_w: float = w * 0.5
	var half_d: float = d * 0.5
	var foot: Rect2 = _foot(c, back, pc)
	if plan.any(foot.grow(-0.03), Plan.BODY | Plan.KEEP):
		return []
	if bool(pc["wall"]):
		# the wall solid behind the whole of it and a little past each end --
		# not a doorway, not a window where it stands tall, not a corner
		# with a door just round it
		var need: int = Plan.KNEE
		# up past the sill (`BuildingShell.SILL`): not in front of the glass
		if tall > BuildingShell.SILL - 0.05:
			need |= Plan.CHEST
		if tall > 1.75:
			need |= Plan.HEAD
		# Felt for every third of a metre along it. It was five points, and
		# along a wide piece they were further apart than a window is wide:
		# a wardrobe could stand with a window between two of them.
		var reach: float = half_w + 0.55
		var n_s: int = maxi(4, ceili(reach * 2.0 / 0.3))
		for i in n_s + 1:
			var sv: float = -reach + reach * 2.0 * float(i) / float(n_s)
			var b2: Vector3 = c + along * sv + back * (half_d + 0.13)
			if (plan.at(b2.x, b2.z) & need) != need:
				return []
		# room in front of it to use it, and not a corridor
		var front_c: Vector3 = c - back * (half_d + 0.45)
		var front: Rect2 = _foot(front_c, back, {"w": maxf(w - 0.3, 0.4), "d": 0.8})
		if plan.any(front, Plan.BODY):
			return []
		var out_d: float = plan.to_wall(Vector2(c.x, c.z) - Vector2(back.x, back.z) * half_d,
			-Vector2(back.x, back.z))
		if out_d < 1.6:
			return []
	else:
		# room all round it to get past
		if plan.any(foot.grow(0.8), Plan.BODY | Plan.KEEP):
			return []
	# on the ground floor the floor is the ground: level enough under it
	if k == 0:
		var fr: Transform3D = sh.frame
		var lo := INF
		var hi := -INF
		for sx in [0.0, 1.0]:
			for sz in [0.0, 1.0]:
				var g: Vector3 = fr * Vector3(foot.position.x + foot.size.x * sx, 0,
					foot.position.y + foot.size.y * sz)
				var gy: float = Sim.height_at(g.x, g.z) - fr.origin.y
				lo = minf(lo, gy)
				hi = maxf(hi, gy)
		if hi - lo > 0.22:
			return []
		c.y = (lo + hi) * 0.5
	return [c, back]

## Put piece `pc` down at `c` (frame, on the floor), its back to `back`.
static func _put(sh: BuildingShell, parts: Array, pc: Dictionary, c: Vector3, back: Vector3) -> void:
	var along := Vector3(-back.z, 0, back.x)
	var w: float = pc["w"]
	var d: float = float(pc.get("coll_d", pc["d"]))
	var h: float = pc["h"]
	var size: Vector3 = (along * w + back * d).abs() + Vector3(0, h, 0)
	var mid: Vector3 = c + Vector3(0, h * 0.5, 0)
	var look: Array = []
	for bx in pc["boxes"]:
		var s: Vector3 = bx[0]
		var m: Vector3 = bx[1]
		# x across it, z out from the wall: out from the wall is -back
		var off: Vector3 = along * m.x - back * m.z + Vector3(0, m.y - h * 0.5, 0)
		var s2: Vector3 = (along * s.x + back * s.z).abs() + Vector3(0, s.y, 0)
		look.append([s2, off, bx[2]])
	var yaw: float = sh.frame.basis.get_euler().y
	var id: int = Obstacles.add_box(sh.frame * (mid - Vector3(0, h * 0.5, 0)), size.x * 0.5, h, size.z * 0.5, yaw)
	Obstacles.set_light(id)
	sh.town._boxes.append(id)
	sh.own_furniture(id)
	var p: Array = [size, mid, id, true, "furn", {"look": look, "top": bool(pc["top"]), "full": pc["full"]}]
	parts.append(p)
	by_box[id] = [sh, p]

# -------------------------------------------------------- what goes through it
## Box -> [the building, its part], for each piece standing.
static var by_box := {}
## What the last line asked about met of a piece of furniture (`met`), or nothing
## if it was something else; and the pieces it went through on the way, where it
## was not to stop at them.
static var struck: Array = []
static var through: Array = []

## `Obstacles.segment`, for whatever goes by what is there to be seen: a round, a
## line of sight, a laser. A piece of furniture is to it the boxes it is drawn
## as, and not the one box a man walks into: rounds stopped in the air under a
## table, and in a wardrobe as in so much masonry. With `stops` false, for a
## round nothing in a room holds up, only what is not furniture is in its way.
##
## And a column that has lost some of its cover is what is left of it
## (`BuildingShell.core_met`).
static func segment(from: Vector3, to: Vector3, stops := true) -> float:
	struck = []
	if not through.is_empty():
		through = []
	var t: float = Obstacles.segment(from, to)
	if t >= 1.0 or not (by_box.has(Obstacles.seg_id) or BuildingShell.bared.has(Obstacles.seg_id)):
		return t
	var past := 0.0
	for _k in 16:
		# (this far along what is left of it, and so far along the whole of it)
		var left: float = 1.0 - past
		t = past + t * left
		Obstacles.seg_exit = past + Obstacles.seg_exit * left
		if BuildingShell.bared.has(Obstacles.seg_id):
			t = BuildingShell.core_met(Obstacles.seg_id, from, to, t, Obstacles.seg_exit)
			if t <= 1.0:
				return t
		elif not by_box.has(Obstacles.seg_id):
			return t
		var m: Array = met(Obstacles.seg_id, from, to) if by_box.has(Obstacles.seg_id) else []
		if not m.is_empty() and float(m[0]) <= 1.0:
			if stops:
				struck = m
				Obstacles.seg_exit = m[1]
				return m[0]
			through.append(m)
		past = Obstacles.seg_exit + 0.005 / maxf(from.distance_to(to), 0.005)
		if past >= 1.0:
			break
		t = Obstacles.segment(from.lerp(to, past), to)
		if t >= 1.0:
			break
	Obstacles.seg_id = -1
	return 1.0

## What a line from `a` to `b`, and on, meets of the piece that is box `id`: how far
## along it goes in, and where it is last out of it, each as a part of the line; how
## much it has gone through, in metres of wall; which way the faces look that
## it goes in and comes out by; and the colour of what it meets first. Nothing if
## it goes clean by: under the table, between two shelves.
static func met(id: int, a: Vector3, b: Vector3) -> Array:
	var sv: Variant = by_box[id][0]
	if not is_instance_valid(sv):
		by_box.erase(id)
		return []
	var p: Array = by_box[id][1]
	var full: float = p[5]["full"]
	var fr: Transform3D = (sv as BuildingShell).frame
	var inv: Transform3D = fr.affine_inverse()
	var o: Vector3 = inv * a - (p[1] as Vector3)
	var d: Vector3 = inv.basis * (b - a)
	for k in 3:
		# (nothing is divided by nought)
		if absf(d[k]) < 1e-6:
			d[k] = 1e-6
	var by: Vector3 = Vector3.ONE / d
	var goes_in := INF
	var out := -INF
	var much := 0.0
	var n_in := Vector3.ZERO
	var n_out := Vector3.ZERO
	var col := Color.BLACK
	for bx: Array in p[5]["look"]:
		var size: Vector3 = bx[0]
		var u: Vector3 = ((bx[1] as Vector3) - size * 0.5 - o) * by
		var v: Vector3 = ((bx[1] as Vector3) + size * 0.5 - o) * by
		var near: Vector3 = u.min(v)
		var far: Vector3 = u.max(v)
		var t0: float = maxf(maxf(near.x, near.y), near.z)
		var t1: float = minf(minf(far.x, far.y), far.z)
		if t0 >= t1 or t1 <= 0.0:
			continue
		much += (t1 - maxf(t0, 0.0)) * (BOARD if minf(minf(size.x, size.y), size.z) < THIN else full)
		if t0 < goes_in:
			goes_in = t0
			n_in = _face(near, t0, d) * -1.0
			col = bx[2]
		if t1 > out:
			out = t1
			n_out = _face(far, t1, d)
	if out < 0.0:
		return []
	return [maxf(goes_in, 0.0), out, much * d.length(), fr.basis * n_in, fr.basis * n_out, col]

## Along whichever axis `t` is in `ts`, the way `d` goes.
static func _face(ts: Vector3, t: float, d: Vector3) -> Vector3:
	if ts.x == t:
		return Vector3(signf(d.x), 0.0, 0.0)
	if ts.y == t:
		return Vector3(0.0, signf(d.y), 0.0)
	return Vector3(0.0, 0.0, signf(d.z))

## Draw the furniture of a storey's parts as a surface of `am`, in its colours.
static func draw(am: ArrayMesh, parts: Array) -> bool:
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	for p in parts:
		if not bool(p[3]) or String(p[4]) != "furn":
			continue
		var mid: Vector3 = p[1]
		for bx in (p[5] as Dictionary)["look"]:
			var from: int = vv.size()
			BuildingShell._stamp(vv, nn, bx[0], mid + (bx[1] as Vector3))
			var c := PackedColorArray()
			c.resize(vv.size() - from)
			c.fill(bx[2])
			cc.append_array(c)
	if vv.is_empty():
		return false
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vv
	arrays[Mesh.ARRAY_NORMAL] = nn
	arrays[Mesh.ARRAY_COLOR] = cc
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return true

## Lights in floor `k`'s ceiling, `ceil_y` in the building's frame, hung on
## `mi` (the storey's own drawing, so they come down with it): a fitting
## every seven metres or so, each a warm light that fades out with distance.
## Inside, the rooms were lit by the sky alone, blue and flat.
##
## None where there is no ceiling to hang it from -- over the stairs and the
## lift, or a hole already blown in it -- but its place is kept in the list,
## which is how a lamp is named to the other machines.
static var _lamp_mesh: BoxMesh = null
const LAMP_EVERY := 7.0
const LAMP_FADE := 45.0

static func light(sh: BuildingShell, mi: Node3D, ceil_y: float, k: int) -> int:
	if not on or mi == null or not sh.powered:
		return 0
	if not lit_shells.has(sh):
		lit_shells.append(sh)
	if _lamp_mesh == null:
		_lamp_mesh = BoxMesh.new()
		_lamp_mesh.size = Vector3(0.9, 0.05, 0.3)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.97, 0.9)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.92, 0.78)
		m.emission_energy_multiplier = 2.5
		_lamp_mesh.material = m
	var hx: float = sh.half.x - TownSet.WALL_T
	var hz: float = sh.half.y - TownSet.WALL_T
	var nx: int = maxi(1, roundi(hx * 2.0 / LAMP_EVERY))
	var nz: int = maxi(1, roundi(hz * 2.0 / LAMP_EVERY))
	var n := 0
	var hung := PackedVector3Array()
	var ceiling: Array = sh.ceiling_of(k)
	for i in nx:
		for j in nz:
			var at := Vector3(-hx + hx * 2.0 * (float(i) + 0.5) / float(nx), ceil_y - 0.03,
				-hz + hz * 2.0 * (float(j) + 0.5) / float(nz))
			if not BuildingShell.hangs(ceiling, at):
				sh.lamps.append(null)
				continue
			var fit := MeshInstance3D.new()
			fit.mesh = _lamp_mesh
			fit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fit.position = at
			fit.layers = INDOOR_LAYER
			fit.visibility_range_end = 140.0
			fit.name = "Lamp"
			mi.add_child(fit)
			sh.lamps.append(fit)
			# to be shot out (`StreetLamps.shot`)
			var wp: Vector3 = fit.global_position if fit.is_inside_tree() else sh.frame * at
			var key := Vector2i(floori(wp.x / LAMP_CELL), floori(wp.z / LAMP_CELL))
			if not lamp_cells.has(key):
				lamp_cells[key] = []
			(lamp_cells[key] as Array).append(fit)
			hung.append(wp)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.86, 0.66)
			l.light_energy = 1.9
			l.omni_range = LAMP_EVERY * 0.95
			l.omni_attenuation = 1.2
			l.shadow_enabled = false
			l.light_specular = 0.2
			l.distance_fade_enabled = true
			l.distance_fade_begin = LAMP_FADE
			l.distance_fade_length = 12.0
			l.position = Vector3(0, -0.25, 0)
			fit.add_child(l)
			n += 1
	Sim.native.air_lamps(hung, LAMP_R, false)
	return n

## The inside of a building, `lo` to `hi` in its frame: a probe that takes
## the sky's light out of it and puts a dim warm light in its place. The sky
## came in through the walls as much as the windows, and every room was the
## blue of the day outside. It draws nothing itself: its reflections are of
## nothing, which is what a room's are next to the sky's.
static func indoors(sh: BuildingShell, lo: float, hi: float) -> ReflectionProbe:
	var p := ReflectionProbe.new()
	p.name = "Indoors"
	p.interior = true
	p.cull_mask = 0
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	p.ambient_color = Color(0.62, 0.56, 0.48)
	p.ambient_color_energy = 0.55
	p.intensity = 0.25
	p.blend_distance = 0.6
	p.size = Vector3((sh.half.x - 0.05) * 2.0, hi - lo, (sh.half.y - 0.05) * 2.0)
	p.position = Vector3(0, (lo + hi) * 0.5, 0)
	return p

## The lamps in buildings by where they hang, for rounds to find: Vector2i
## cell -> [fitting]. Freed ones are passed over, and swept out now and then.
static var lamp_cells: Dictionary = {}
const LAMP_CELL := 6.0
## How near one a round has to go by to put it out.
const LAMP_R := 0.4
static var _dark_mat: StandardMaterial3D = null

## The buildings that are gone into, lamps and furniture in them.
static var lit_shells: Array = []
## How near the eye a building's lamps are lit: they light its rooms, and
## from further off what shows is the windows (`Facade`, `city_night`).
const LAMPS_TO := 70.0

static func lamps_near(eye: Vector3) -> void:
	var keep: Array = []
	for sh in lit_shells:
		if not is_instance_valid(sh):
			continue
		keep.append(sh)
		var b: BuildingShell = sh
		var reach: float = LAMPS_TO + maxf(b.half.x, b.half.y)
		var lit: bool = b.block_at.distance_squared_to(eye) < reach * reach
		if b.looked_in == int(lit):
			continue
		b.look_in(lit)
		for f in b.lamps:
			if is_instance_valid(f):
				for c in (f as Node).get_children():
					if c is Light3D:
						(c as Light3D).visible = lit
	lit_shells = keep

## Lamp `f` shot out: dark, and glass on the floor.
static func lamp_out(f: Node3D) -> void:
	if DamageSync.live():
		var sh: Node = f.get_parent()
		while sh != null and not (sh is BuildingShell):
			sh = sh.get_parent()
		if sh != null:
			var w: Array = DamageSync.where(sh)
			if not w.is_empty():
				DamageSync.push(["i", w[0], w[1], (sh as BuildingShell).lamps.find(f)])
	douse(f)
	StreetLamps.smash_fx(f.get_tree().current_scene, f.global_position)

## Lamp `f` dark for good, whatever put it out: shot, blown out, or its
## building's power gone (`BuildingShell._power_out`). Nothing for a round to
## find any more.
static func douse(f: Node3D) -> void:
	if f.has_meta("out"):
		return
	f.set_meta("out", true)
	for c in f.get_children():
		if c is Light3D:
			c.queue_free()
	if _dark_mat == null:
		_dark_mat = StandardMaterial3D.new()
		_dark_mat.albedo_color = Color(0.25, 0.25, 0.24)
	(f as MeshInstance3D).material_override = _dark_mat

## The cells' freed fittings swept out: when a town is taken down.
static func sweep_lamps() -> void:
	if not is_instance_valid(Sim):
		return                      # the game is closing down
	var left := PackedVector3Array()
	for k in lamp_cells.keys():
		var arr: Array = (lamp_cells[k] as Array).filter(func(n: Variant) -> bool: return is_instance_valid(n))
		if arr.is_empty():
			lamp_cells.erase(k)
			continue
		lamp_cells[k] = arr
		for f: Node3D in arr:
			if f.is_inside_tree() and not f.has_meta("out"):
				left.append(f.global_position)
	Sim.native.air_lamps(left, LAMP_R, true)

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.82
	return _mat

## What a floor is laid in: boards, tiles or lino, from the building.
static func floor_style(sh: BuildingShell, k: int) -> int:
	match use_of(sh, k):
		"shop":
			return 1
		"office":
			return 2 if (roundi(sh.block_at.x) + k) % 3 != 0 else 1
	return 0 if (roundi(sh.block_at.z) + k) % 4 != 0 else 1

static func floor_material(style: int) -> ShaderMaterial:
	if _floor_mats.has(style):
		return _floor_mats[style]
	if _floor_shader == null:
		_floor_shader = Shader.new()
		_floor_shader.code = FLOOR_SHADER
	var m := ShaderMaterial.new()
	m.shader = _floor_shader
	m.set_shader_parameter("style", style)
	var cols: Array = [[Color(0.47, 0.32, 0.19), Color(0.36, 0.23, 0.13)],
		[Color(0.78, 0.77, 0.72), Color(0.42, 0.44, 0.46)],
		[Color(0.50, 0.52, 0.47), Color(0.44, 0.46, 0.42)]][style]
	m.set_shader_parameter("base", cols[0])
	m.set_shader_parameter("alt", cols[1])
	_floor_mats[style] = m
	return m

## A floor laid over the tops of a storey's slabs, `y` up from each: boards,
## tiles or lino, keyed to the building's frame by UV so the boards run
## square to its walls.
static func floor_over(st: SurfaceTool, parts: Array) -> bool:
	var any := false
	for p in parts:
		if not bool(p[3]) or String(p[4]) != "slab":
			continue
		var size: Vector3 = p[0]
		var mid: Vector3 = p[1]
		var y: float = mid.y + size.y * 0.5 + 0.004
		var x0: float = mid.x - size.x * 0.5
		var x1: float = mid.x + size.x * 0.5
		var z0: float = mid.z - size.z * 0.5
		var z1: float = mid.z + size.z * 0.5
		_quad_up(st, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1))
		any = true
	return any

static func _quad_up(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# Godot's front faces wind clockwise seen from above
	for v in [a, b, c, a, c, d]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2((v as Vector3).x, (v as Vector3).z))
		st.add_vertex(v)

## The ground floor's floor: laid over the ground inside the walls, following
## it, as a mesh in the building's frame.
static func ground_floor(sh: BuildingShell) -> MeshInstance3D:
	var wt: float = TownSet.WALL_T
	var hx: float = sh.half.x - wt
	var hz: float = sh.half.y - wt
	var nx: int = maxi(1, ceili(hx * 2.0 / 1.5))
	var nz: int = maxi(1, ceili(hz * 2.0 / 1.5))
	var fr: Transform3D = sh.frame
	var ys: Array = []
	for i in nx + 1:
		var row: Array = []
		for j in nz + 1:
			var lx: float = -hx + hx * 2.0 * float(i) / float(nx)
			var lz: float = -hz + hz * 2.0 * float(j) / float(nz)
			var w: Vector3 = fr * Vector3(lx, 0, lz)
			row.append(Sim.height_at(w.x, w.z) - fr.origin.y + 0.025)
		ys.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nx:
		for j in nz:
			var x0: float = -hx + hx * 2.0 * float(i) / float(nx)
			var x1: float = -hx + hx * 2.0 * float(i + 1) / float(nx)
			var z0: float = -hz + hz * 2.0 * float(j) / float(nz)
			var z1: float = -hz + hz * 2.0 * float(j + 1) / float(nz)
			_quad_up(st, Vector3(x0, ys[i][j], z0), Vector3(x1, ys[i + 1][j], z0),
				Vector3(x1, ys[i + 1][j + 1], z1), Vector3(x0, ys[i][j + 1], z1))
	var mi := MeshInstance3D.new()
	mi.name = "Floor"
	mi.mesh = st.commit()
	mi.material_override = floor_material(floor_style(sh, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = INDOOR_LAYER
	mi.visibility_range_end = 260.0
	return mi

const FLOOR_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform int style = 0;
uniform vec3 base : source_color;
uniform vec3 alt : source_color;
varying vec2 p;
void vertex() { p = UV; }
float h1(vec2 v) { return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = base;
	float r = 0.8;
	if (style == 0) {
		// boards, a hand wide, of staggered lengths
		float row = floor(p.y / 0.16);
		float off = h1(vec2(row, 3.0)) * 1.4;
		float col = floor((p.x + off) / 1.4);
		float n = h1(vec2(row, col));
		c = mix(base, alt, n * 0.8);
		float gx = fract((p.x + off) / 1.4);
		float gy = fract(p.y / 0.16);
		float seam = clamp(step(gx, 0.005) + step(0.965, gy), 0.0, 1.0);
		c *= 1.0 - 0.4 * seam;
		c *= 0.93 + 0.07 * sin(p.x * 37.0 + n * 23.0 + sin(p.y * 71.0) * 2.0);
		r = 0.55;
	} else if (style == 1) {
		// tiles, half a metre, in a check
		vec2 id = floor(p / 0.5);
		vec2 t = fract(p / 0.5);
		c = mix(base, alt, mod(id.x + id.y, 2.0) * 0.35);
		c *= 0.94 + 0.06 * h1(id);
		float g = clamp(step(t.x, 0.025) + step(t.y, 0.025), 0.0, 1.0);
		c = mix(c, vec3(0.32), g * 0.55);
		r = 0.3;
	} else {
		// lino, scuffed
		c = mix(base, alt, h1(floor(p * 3.0)) * 0.5);
		float g = clamp(step(fract(p.x / 2.0), 0.004) + step(fract(p.y / 2.0), 0.004), 0.0, 1.0);
		c *= 1.0 - 0.25 * g;
		r = 0.7;
	}
	ALBEDO = c;
	ROUGHNESS = r;
}
"""
