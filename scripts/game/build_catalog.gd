class_name BuildCatalog
extends RefCounted
## Everything that can be built in survival, and what it can be built of.
##
## Three shelves. STRUCTURE is the walls a town's buildings are made of --
## whole, with a window, with a doorway, low, a partition -- and the floors,
## foundations, pillars and stairs to put them together with; each is built
## as a building's walls are (`BuildingShell`), so a round chips it, a heavy
## one knocks pieces out of it and a blast takes it away. STREET is every
## prop a town's streets are dressed with (`TownSet._prop`): barriers,
## sandbags, crates, the cars, lorries and buses, containers, garden walls,
## fences, hedges, market stalls. FURNITURE is the rest of what stands in a
## street -- lamps, benches, kiosks, planters, chain-link, fuel drums -- and
## trees, bushes and rocks.
##
## A piece of structure is built of one of `MATERIALS`, in one of `COLOURS`.
## A street piece is built in the style of one of `STYLES`: a British car, a
## French advertising column, a Russian kiosk.

## How far apart the building grid's lines are: a building's bay.
const GRID := 3.0
## A wall's height, and a floor's thickness: a storey is the two together.
const WALL_H := 3.1
const SLAB := 0.3
const STOREY := WALL_H + SLAB
const WALL_T := 0.4

const SHELVES := ["STRUCTURE", "STREET", "FURNITURE"]

## [id, name, shelf, how it is built]. "shell" pieces are walls and floors,
## "stairs" a flight, "prop" a town prop by its `TownSet` kind, "mesh" a piece
## of street furniture, "barrel" a fuel drum.
const PIECES := [
	["wall", "WALL", 0, "shell"],
	["wall_window", "WALL, WINDOW", 0, "shell"],
	["wall_door", "WALL, DOORWAY", 0, "shell"],
	["wall_wide_door", "WALL, GATEWAY", 0, "shell"],
	["wall_half", "LOW WALL", 0, "shell"],
	["parapet", "PARAPET", 0, "shell"],
	["partition", "PARTITION", 0, "shell"],
	["pillar", "PILLAR", 0, "shell"],
	["floor", "FLOOR / ROOF", 0, "shell"],
	["foundation", "FOUNDATION", 0, "shell"],
	["stairs", "STAIRS", 0, "stairs"],
	["p_barrier", "CONCRETE BARRIER", 1, "prop", "barrier"],
	["p_sandbags", "SANDBAGS", 1, "prop", "sandbags"],
	["p_crates", "CRATES", 1, "prop", "crates"],
	["p_wall", "GARDEN WALL", 1, "prop", "wall"],
	["p_panel", "CONCRETE FENCING", 1, "prop", "panel"],
	["p_fence", "BOARD FENCE", 1, "prop", "fence"],
	["p_hedge", "HEDGE", 1, "prop", "hedge"],
	["p_stall", "MARKET STALL", 1, "prop", "stall"],
	["p_small", "STREET FIXTURE", 1, "prop", "small"],
	["p_stack", "STACK", 1, "prop", "stack"],
	["p_car", "CAR", 1, "prop", "car"],
	["p_truck", "LORRY", 1, "prop", "truck"],
	["p_army", "ARMY VEHICLE", 1, "prop", "army"],
	["p_bus", "BUS", 1, "prop", "bus"],
	["p_container", "CONTAINER", 1, "prop", "container"],
	["p_tree", "STREET TREE", 2, "prop", "tree"],
	["m_lamp", "STREET LAMP", 2, "mesh", "lamp"],
	["m_seat", "BENCH", 2, "mesh", "seat"],
	["m_kiosk", "KIOSK", 2, "mesh", "kiosk"],
	["m_planter", "PLANTER", 2, "mesh", "planter"],
	["m_chain", "CHAIN-LINK FENCE", 2, "mesh", "chain"],
	["m_bush", "BUSH", 2, "mesh", "bush"],
	["m_rock", "ROCK", 2, "mesh", "rock"],
	["m_pine", "PINE", 2, "mesh", "pine"],
	["barrel", "FUEL DRUM", 2, "barrel"],
]

## What walls, floors and stairs can be made of. [name, "facade" style or
## "skin" pattern, its number, whether it is weak (boards, canvas, straw:
## a partition's strength, not a wall's)].
const MATERIALS := [
	["BRICK", "facade", Facade.BRICK, false],
	["RENDER", "facade", Facade.RENDER, false],
	["CONCRETE PANEL", "facade", Facade.PANEL, false],
	["CURTAIN GLASS", "facade", Facade.GLASS, false],
	["DRESSED STONE", "facade", Facade.STONE, false],
	["PLASTER", "facade", Facade.PLASTER, false],
	["BARE CONCRETE", "skin", PropSkin.CONCRETE, false],
	["BRICKWORK", "skin", PropSkin.BRICK, false],
	["RUBBLE STONE", "skin", PropSkin.STONE, false],
	["CORRUGATED IRON", "skin", PropSkin.RIBBED, false],
	["PAINTED", "skin", PropSkin.PAINT, false],
	["PLANKS", "skin", PropSkin.PLANKS, true],
	["LOGS", "skin", PropSkin.BARK, true],
	["SANDBAG", "skin", PropSkin.SACKING, false],
	["CANVAS", "skin", PropSkin.CLOTH, true],
	["THATCH", "skin", PropSkin.STRAW, true],
	["HEDGE", "skin", PropSkin.LEAVES, true],
]

const COLOURS := [
	Color(0.62, 0.60, 0.56), Color(0.78, 0.76, 0.70), Color(0.52, 0.33, 0.26),
	Color(0.72, 0.62, 0.45), Color(0.36, 0.38, 0.40), Color(0.20, 0.22, 0.24),
	Color(0.46, 0.34, 0.22), Color(0.30, 0.36, 0.24), Color(0.62, 0.20, 0.14),
	Color(0.18, 0.28, 0.46), Color(0.84, 0.82, 0.76), Color(0.70, 0.56, 0.20),
]

## The country a street piece is in the style of (`TownSet.faction`).
const STYLES := ["usa", "uk", "france", "russia", "china", "iran"]

static func count() -> int:
	return PIECES.size()

static func index_of(id: String) -> int:
	for i in PIECES.size():
		if String(PIECES[i][0]) == id:
			return i
	return -1

static func piece(id: String) -> Array:
	var i := index_of(id)
	return PIECES[i] if i >= 0 else []

static func how(id: String) -> String:
	var p := piece(id)
	return String(p[3]) if not p.is_empty() else ""

static func is_structure(id: String) -> bool:
	return how(id) in ["shell", "stairs"]

## The material for walls of material `m`, colour `c`.
static func material(m: int, c: int) -> Material:
	var e: Array = MATERIALS[clampi(m, 0, MATERIALS.size() - 1)]
	var col: Color = COLOURS[posmod(c, COLOURS.size())]
	if String(e[1]) == "facade":
		# (style / 8, seed, tint, storey share): the tint picks along the
		# style's own range of colours (`Facade`)
		var tint: float = float(posmod(c, COLOURS.size())) / float(COLOURS.size() - 1)
		return Facade.wall_material(Color((float(e[2]) + 0.5) / 8.0, 0.5, tint, 0.5))
	return PropSkin.mat(int(e[2]), col, 0.92)

static func weak(m: int) -> bool:
	return bool(MATERIALS[clampi(m, 0, MATERIALS.size() - 1)][3])

## A shell piece's boxes, in its own frame -- along x, through z, standing on
## y = 0 at the line or the square it was put on: [[size, middle], ...].
static func shell_parts(id: String) -> Array:
	var h := WALL_H
	var t := WALL_T
	match id:
		"wall":
			return [[Vector3(GRID, h, t), Vector3(0, h * 0.5, 0)]]
		"wall_window":
			# the sill and head of a town building's window (`BuildingShell`)
			var sill := 0.9
			var head := 2.2
			var gap := 1.2
			var side: float = (GRID - gap) * 0.5
			return [[Vector3(side, h, t), Vector3(-(gap + side) * 0.5, h * 0.5, 0)],
				[Vector3(side, h, t), Vector3((gap + side) * 0.5, h * 0.5, 0)],
				[Vector3(gap, sill, t), Vector3(0, sill * 0.5, 0)],
				[Vector3(gap, h - head, t), Vector3(0, (h + head) * 0.5, 0)]]
		"wall_door", "wall_wide_door":
			var gap: float = 1.1 if id == "wall_door" else 2.4
			var top := 2.25
			var side: float = (GRID - gap) * 0.5
			return [[Vector3(side, h, t), Vector3(-(gap + side) * 0.5, h * 0.5, 0)],
				[Vector3(side, h, t), Vector3((gap + side) * 0.5, h * 0.5, 0)],
				[Vector3(gap, h - top, t), Vector3(0, (h + top) * 0.5, 0)]]
		"wall_half":
			return [[Vector3(GRID, 1.05, t), Vector3(0, 0.525, 0)]]
		"parapet":
			return [[Vector3(GRID, 1.1, 0.3), Vector3(0, 0.55, 0)]]
		"partition":
			return [[Vector3(GRID, h, 0.14), Vector3(0, h * 0.5, 0)]]
		"pillar":
			return [[Vector3(0.5, h, 0.5), Vector3(0, h * 0.5, 0)]]
		"floor":
			return [[Vector3(GRID, SLAB, GRID), Vector3(0, SLAB * 0.5, 0)]]
		"foundation":
			return [[Vector3(GRID, 1.0, GRID), Vector3(0, 0.5, 0)]]
	return []

## Whether a piece goes on the lines between squares (a wall) or in the
## middle of a square (a floor).
static func on_line(id: String) -> bool:
	return id in ["wall", "wall_window", "wall_door", "wall_wide_door", "wall_half", "parapet",
		"partition"]

## Where on the grid a piece goes, for a point aimed at and a turn (0..3, a
## quarter each): [the piece's origin, its yaw].
static func snap(id: String, at: Vector3, turn: int) -> Array:
	var yaw: float = float(posmod(turn, 4)) * PI * 0.5
	var cx: float = (floorf(at.x / GRID) + 0.5) * GRID
	var cz: float = (floorf(at.z / GRID) + 0.5) * GRID
	var h := how(id)
	if h == "shell" and on_line(id):
		# on the side of the square the point is nearest, along the turn
		if posmod(turn, 2) == 0:
			return [Vector3(cx, at.y, roundf(at.z / GRID) * GRID), 0.0]
		return [Vector3(roundf(at.x / GRID) * GRID, at.y, cz), PI * 0.5]
	if id == "pillar":
		return [Vector3(roundf(at.x / GRID) * GRID, at.y, roundf(at.z / GRID) * GRID), 0.0]
	if h == "shell":
		return [Vector3(cx, at.y, cz), 0.0]
	if h == "stairs":
		# two squares long, on the line between them, in the middle of the
		# square across
		if posmod(turn, 2) == 0:
			return [Vector3(cx, at.y, roundf(at.z / GRID) * GRID), yaw]
		return [Vector3(roundf(at.x / GRID) * GRID, at.y, cz), yaw]
	# anything else on the town's own two-metre grid, on the odd metres
	# (`TownSet._snap`: a square's middle is on an even hundred), turned an
	# eighth at a time
	return [Vector3(snappedf(at.x - 1.0, 2.0) + 1.0, at.y, snappedf(at.z - 1.0, 2.0) + 1.0),
		float(posmod(turn, 8)) * PI * 0.25]

## What a piece takes up, roughly, for the outline shown while it is being
## put down: [[size, middle], ...] in its own frame.
static func outline(id: String) -> Array:
	var h := how(id)
	if h == "shell":
		return shell_parts(id)
	if h == "stairs":
		return [[Vector3(STAIR_W, STOREY, STAIR_L), Vector3(0, STOREY * 0.5, 0)]]
	var p := piece(id)
	var k: String = String(p[4]) if p.size() > 4 else ""
	var s: Vector3 = PROP_SIZE.get(k, Vector3(1, 1, 1))
	return [[s, Vector3(0, s.y * 0.5, 0)]]

## Stairs: a flight a storey high, two squares long and a man and a half wide.
const STAIR_W := 1.4
const STAIR_L := 6.0
const STAIR_RUN := 5.4

const PROP_SIZE := {"barrier": Vector3(3.2, 1.1, 0.62), "sandbags": Vector3(2.8, 1.1, 0.8),
	"crates": Vector3(1.3, 1.9, 1.3), "wall": Vector3(4.0, 1.25, 0.4), "panel": Vector3(4.2, 2.4, 0.26),
	"fence": Vector3(4.0, 1.85, 0.1), "hedge": Vector3(4.0, 1.35, 0.9), "stall": Vector3(2.6, 2.3, 1.0),
	"small": Vector3(1.6, 2.4, 1.4), "stack": Vector3(2.4, 1.7, 1.2), "car": Vector3(1.9, 1.5, 4.5),
	"truck": Vector3(2.5, 3.4, 7.5), "army": Vector3(2.6, 2.6, 6.5), "bus": Vector3(2.5, 3.6, 10.4),
	"container": Vector3(2.44, 2.6, 6.06), "tree": Vector3(1.4, 6.0, 1.4), "lamp": Vector3(0.4, 5.0, 0.4),
	"seat": Vector3(1.8, 0.9, 0.7), "kiosk": Vector3(2.2, 2.6, 1.8), "planter": Vector3(1.4, 0.8, 1.4),
	"chain": Vector3(3.0, 2.0, 0.1), "bush": Vector3(1.6, 1.2, 1.6), "rock": Vector3(1.8, 1.2, 1.6),
	"pine": Vector3(1.6, 7.0, 1.6), "barrel": Vector3(0.6, 0.9, 0.6)}

## How much shooting a piece of street furniture takes (`BuildSet._prop_hit`).
const MESH_HP := {"lamp": 260.0, "seat": 150.0, "kiosk": 700.0, "planter": 480.0, "chain": 200.0,
	"bush": 120.0, "rock": 4000.0, "pine": 900.0, "stairs": 1600.0}
