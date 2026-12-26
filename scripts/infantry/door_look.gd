class_name DoorLook
extends RefCounted
## What a door looks like and is made of, from the building it hangs in: the panelled pair of a
## house, in that house's own colour; the glass one of an office block, in the metal of its front,
## or of a shop; the steel one of a concrete block. And indoors the plain painted doors of flats,
## and an office's, veneered, with a strip of glass in them to see who is coming.
##
## They were all one brown door of planks, in and out, whatever they were hung in -- in the middle
## of a wall of glass too. And each of them was cut out of boxes of its own: five hundred doors in
## a town, five hundred meshes, and a tenth of a millisecond for every door of a floor being opened
## up. A mesh is made here once for each look and size there is.

enum { PANELLED, GLAZED, STEEL, FLUSH }

const BRASS := Color(0.66, 0.50, 0.24)
const CHROME := Color(0.70, 0.72, 0.74)
const IRON := Color(0.13, 0.13, 0.14)
const PANE := Color(0.13, 0.16, 0.19)

## What the doors on the street are painted, by what the house is built of (`Facade`).
const ON_BRICK := [Color(0.13, 0.27, 0.19), Color(0.13, 0.18, 0.31), Color(0.40, 0.11, 0.10), Color(0.11, 0.11, 0.12), Color(0.80, 0.78, 0.71)]
const ON_RENDER := [Color(0.24, 0.42, 0.50), Color(0.22, 0.36, 0.24), Color(0.44, 0.30, 0.18), Color(0.36, 0.12, 0.10), Color(0.30, 0.32, 0.35)]
const ON_STONE := [Color(0.27, 0.17, 0.10), Color(0.12, 0.23, 0.17), Color(0.11, 0.11, 0.12)]
const ON_PANEL := [Color(0.42, 0.44, 0.46), Color(0.33, 0.42, 0.37), Color(0.26, 0.34, 0.43), Color(0.50, 0.26, 0.19)]
## The metal round an office's glass: dark, bright and bronzed. And what is indoors.
const METAL := [Color(0.17, 0.175, 0.185), Color(0.66, 0.67, 0.69), Color(0.33, 0.27, 0.20)]
const IN_HOMES := [Color(0.86, 0.85, 0.81), Color(0.82, 0.77, 0.65), Color(0.62, 0.46, 0.29), Color(0.38, 0.25, 0.15)]
const IN_OFFICES := [Color(0.71, 0.55, 0.37), Color(0.68, 0.69, 0.70), Color(0.53, 0.36, 0.22)]
const IN_BLOCKS := [Color(0.62, 0.69, 0.60), Color(0.80, 0.76, 0.66), Color(0.50, 0.58, 0.63)]

var kind := PANELLED
var inside := false
## Its glass is an office block's, tinted as the windows are.
var tinted := false
var paint := Color.WHITE
var trim := Color.WHITE          # of what is round it
var fitting := BRASS             # its handle and plates
var foot := 0.22                 # how high the glass of a glazed one begins
var strip := false               # a strip of glass by the lock

static var _all: Dictionary = {}
static var _metal: StandardMaterial3D = null
var _leaves: Dictionary = {}
var _casings: Dictionary = {}

## The doors of a building drawn in style `sty` (`Facade.style_of`), on a floor used as `use`
## (`Furnish.use_of`): of its front, or `within` it. All of one building's match.
static func of(sty: Color, within: bool, use: String) -> DoorLook:
	var style: int = Facade.style_index(sty)
	# (out of two of its numbers, so that not every house of one colour has the same door)
	var pick: int = int(fmod(sty.g * 5.3 + sty.a * 3.1, 1.0) * 60.0)
	var key := "%d:%s:%s:%d" % [style, within, use, pick]
	if not _all.has(key):
		var d := DoorLook.new()
		d.inside = within
		d._choose(style, use, pick)
		_all[key] = d
	return _all[key]

static func _one(of_these: Array, pick: int) -> Color:
	return of_these[pick % of_these.size()]

func _choose(style: int, use: String, pick: int) -> void:
	var office: bool = style == Facade.GLASS or use == "office"
	tinted = style == Facade.GLASS
	if inside:
		var plain: bool = office or use == "shop" or style == Facade.PANEL
		kind = FLUSH if plain else PANELLED
		paint = _one(IN_OFFICES if office else (IN_BLOCKS if plain else IN_HOMES), pick)
		strip = office
		fitting = CHROME if plain else BRASS
		return
	if office:
		kind = GLAZED
		paint = _one(METAL, pick)
		trim = paint
		fitting = BRASS if paint == METAL[2] else CHROME
	elif use == "shop":
		kind = GLAZED
		foot = 0.74
		paint = _one(ON_PANEL if style == Facade.PANEL else ON_BRICK, pick)
		trim = paint
	elif style == Facade.PANEL:
		kind = STEEL
		paint = _one(ON_PANEL, pick)
		trim = paint.darkened(0.25)
		fitting = CHROME
	else:
		paint = _one(ON_BRICK if style == Facade.BRICK else (ON_STONE if style == Facade.STONE else ON_RENDER), pick)
		trim = Color(0.85, 0.83, 0.77)
		fitting = IRON if style == Facade.STONE else BRASS

## Metal, or painted wood.
func material() -> Material:
	if not metal():
		return Furnish.material()
	if _metal == null:
		_metal = StandardMaterial3D.new()
		_metal.vertex_color_use_as_albedo = true
		_metal.metallic = 0.45
		_metal.roughness = 0.38
	return _metal

func metal() -> bool:
	return kind == STEEL or (kind == GLAZED and foot < 0.4)

## What its splinters are of.
func scrap() -> Material:
	return Effects.bit_mat(paint)

# ------------------------------------------------------------------- its leaves
var _vv := PackedVector3Array()
var _nn := PackedVector3Array()
var _cc := PackedColorArray()

## A leaf `w` wide and `h` high, hung on its left edge as `hinge` is -1 and its right as it is 1:
## it reaches from there, at x = 0, across the doorway.
func leaf(w: float, h: float, hinge: float) -> ArrayMesh:
	var key := Vector3i(roundi(w * 100.0), roundi(h * 100.0), int(hinge))
	if not _leaves.has(key):
		var out: float = -hinge
		var far := 7
		match kind:
			PANELLED:
				_panelled(out, w, h)
			GLAZED:
				_glazed(out, w, h)
				far = 4
			STEEL:
				_steel(out, w, h)
				far = 4
			FLUSH:
				_flush(out, w, h)
				far = 1
		_leaves[key] = _made(far)
	return _leaves[key]

## The boards put down so far as a mesh. Of those the first `far` are what is left of it to be seen
## from across the street: they are all that is drawn from where five centimetres are less than a
## dot on the screen.
func _made(far: int) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _vv
	a[Mesh.ARRAY_NORMAL] = _nn
	a[Mesh.ARRAY_COLOR] = _cc
	var each := PackedInt32Array(range(_vv.size()))
	a[Mesh.ARRAY_INDEX] = each
	var few: int = far * BuildingShell.box_corners()
	var m := ArrayMesh.new()
	# (one with no more to it than that is drawn as it is at any distance)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [],
		{0.05: each.slice(0, few)} if few < each.size() else {})
	m.surface_set_material(0, material())
	_vv = PackedVector3Array()
	_nn = PackedVector3Array()
	_cc = PackedColorArray()
	return m

## A box of it, `size` across, about `at`.
func _box(size: Vector3, at: Vector3, col: Color) -> void:
	var from: int = _vv.size()
	BuildingShell._stamp(_vv, _nn, size, at)
	var c := PackedColorArray()
	c.resize(_vv.size() - from)
	c.fill(col.srgb_to_linear())
	_cc.append_array(c)

## A board of a leaf from `u0` to `u1` out from the hinges and from `y0` to `y1` up, `thick`
## through, its middle `z` off the middle of the leaf.
func _board(out: float, u0: float, u1: float, y0: float, y1: float, thick: float, col: Color, z := 0.0) -> void:
	_box(Vector3(u1 - u0, y1 - y0, thick), Vector3(out * (u0 + u1) * 0.5, (y0 + y1) * 0.5, z), col)

## Thin in its panels and thick in the frame round them, a field raised in each; on the street with
## glass over the panels and a plate for the letters.
func _panelled(out: float, w: float, h: float) -> void:
	var t := Door.THICK
	var e := 0.12
	var mid: float = w * 0.5
	_board(out, 0.0, w, 0.0, h, 0.03, paint.darkened(0.18))
	for u: float in [0.0, w - e]:
		_board(out, u, u + e, 0.0, h, t, paint)
	var rails: Array[Vector2] = [Vector2(0.0, 0.23), Vector2(0.92, 1.07), Vector2(1.66, 1.76), Vector2(h - 0.13, h)]
	for r in rails:
		_board(out, e, w - e, r.x, r.y, t, paint)
	for i in rails.size() - 1:
		var y0: float = rails[i].y
		var y1: float = rails[i + 1].x
		if i == 2 and not inside:
			_board(out, e, w - e, y0, y1, 0.034, PANE)
			for k: float in [1.0, 2.0]:
				var u: float = lerpf(e, w - e, k / 3.0)
				_board(out, u - 0.015, u + 0.015, y0, y1, 0.054, paint)
			continue
		_board(out, mid - 0.045, mid + 0.045, y0, y1, 0.056, paint)
		for a: Vector2 in [Vector2(e, mid - 0.045), Vector2(mid + 0.045, w - e)]:
			_board(out, a.x + 0.045, a.y - 0.045, y0 + 0.045, y1 - 0.045, 0.046, paint.darkened(0.05))
	if inside:
		_lever(out, w)
		return
	if out > 0.0:
		_board(out, mid - 0.14, mid + 0.14, 0.965, 1.025, t + 0.012, fitting)
	# a knob to pull it by, on a plate
	_board(out, w - 0.095, w - 0.035, 0.93, 1.17, t + 0.01, fitting)
	_board(out, w - 0.09, w - 0.04, 1.03, 1.08, t + 0.12, fitting)

const EDGE := 0.08
const HEAD := 0.09

## A frame round one pane (`pane`), and a long pull on either side of it, stood off on two feet.
func _glazed(out: float, w: float, h: float) -> void:
	for u: float in [0.0, w - EDGE]:
		_board(out, u, u + EDGE, 0.0, h, 0.05, paint)
	_board(out, EDGE, w - EDGE, h - HEAD, h, 0.05, paint)
	_board(out, EDGE, w - EDGE, 0.0, foot, 0.05, paint)
	if foot > 0.4:
		_board(out, EDGE + 0.05, w - EDGE - 0.05, 0.07, foot - 0.07, 0.058, paint.darkened(0.18))
	for s: float in [-1.0, 1.0]:
		_board(out, w - 0.055, w - 0.025, 0.85, 1.65, 0.028, fitting, s * 0.085)
		for y: float in [0.92, 1.55]:
			_board(out, w - 0.055, w - 0.025, y, y + 0.03, 0.05, fitting, s * 0.048)

## The glass in a leaf: how far out from the hinges and up it begins, and its size. None, but in a
## glazed one. It is a pane as a window's is (`Glass`): seen through, and broken by a round.
func pane(w: float, h: float) -> Rect2:
	return Rect2(EDGE, foot, w - EDGE * 2.0, h - HEAD - foot) if kind == GLAZED else Rect2()

## Folded sheet: a plate along its foot, a slit of wired glass by the lock, hinges that show.
func _steel(out: float, w: float, h: float) -> void:
	_board(out, 0.0, w, 0.0, h, 0.05, paint)
	_board(out, 0.05, w - 0.05, 0.03, 0.30, 0.055, fitting.darkened(0.3))
	_board(out, w - 0.42, w - 0.18, 1.26, 1.90, 0.057, paint.lightened(0.1))
	_board(out, w - 0.395, w - 0.205, 1.285, 1.875, 0.061, PANE)
	for u: float in [0.0, w - 0.03]:
		_board(out, u, u + 0.03, 0.0, h, 0.058, paint.lightened(0.07))
	_board(out, w - 0.13, w - 0.05, 0.92, 1.20, 0.056, fitting)
	for s: float in [-1.0, 1.0]:
		_board(out, w - 0.105, w - 0.075, 0.94, 1.18, 0.02, fitting, s * 0.075)
		for y: float in [0.95, 1.14]:
			_board(out, w - 0.105, w - 0.075, y, y + 0.03, 0.04, fitting, s * 0.046)
	for y: float in [0.25, 1.05, 1.88]:
		_board(out, 0.0, 0.024, y, y + 0.13, 0.08, paint.darkened(0.35))

func _flush(out: float, w: float, h: float) -> void:
	_board(out, 0.0, w, 0.0, h, 0.044, paint)
	if strip:
		_board(out, w - 0.36, w - 0.21, 0.96, 1.96, 0.05, fitting)
		_board(out, w - 0.345, w - 0.225, 0.975, 1.945, 0.054, PANE)
		_board(out, 0.03, w - 0.03, 0.02, 0.24, 0.049, fitting.darkened(0.15))
	for y: float in [0.25, 1.05, 1.88]:
		_board(out, 0.0, 0.02, y, y + 0.1, 0.07, fitting.darkened(0.3))
	_lever(out, w)

func _lever(out: float, w: float) -> void:
	_board(out, w - 0.095, w - 0.045, 0.94, 1.14, Door.THICK + 0.008, fitting)
	for s: float in [-1.0, 1.0]:
		_board(out, w - 0.085, w - 0.055, 1.035, 1.065, 0.05, fitting, s * 0.05)
		_board(out, w - 0.20, w - 0.055, 1.04, 1.06, 0.016, fitting, s * 0.075)

# ------------------------------------------------------------- what is round it
## The boards round a doorway `w` by `h` in a wall `thick` through, on both faces of it.
func casing(w: float, h: float, thick: float) -> ArrayMesh:
	var key := Vector3i(roundi(w * 100.0), roundi(h * 100.0), roundi(thick * 100.0))
	if not _casings.has(key):
		var old: bool = kind == PANELLED
		var b: float = 0.14 if old else 0.07
		var d: float = 0.035 if old else 0.022
		for s: float in [-1.0, 1.0]:
			var z: float = s * (thick * 0.5 + d * 0.5 - 0.004)
			for x: float in [-1.0, 1.0]:
				_box(Vector3(b, h + b, d), Vector3(x * (w + b) * 0.5, (h + b) * 0.5, z), trim)
			_box(Vector3(w, b, d), Vector3(0.0, h + b * 0.5, z), trim)
		if old:
			# and a ledge over it, to keep the rain off
			for s: float in [-1.0, 1.0]:
				_box(Vector3(w + b * 2.0 + 0.1, 0.05, d + 0.07),
					Vector3(0.0, h + b + 0.025, s * (thick * 0.5 + d + 0.03)), trim)
		_casings[key] = _made(6)
	return _casings[key]

# ------------------------------------------------------------------- in pieces
## How a leaf comes apart: [middle, from its hinges, and size] of each piece. Boards, three across
## and six up; a glazed one, whose glass has gone by then, the four sides of its frame.
func pieces(w: float, h: float, hinge: float) -> Array:
	var out: Array = []
	if kind == GLAZED:
		for u: float in [EDGE * 0.5, w - EDGE * 0.5]:
			out.append([Vector3(-hinge * u, h * 0.5, 0.0), Vector3(EDGE, h, 0.05)])
		out.append([Vector3(-hinge * w * 0.5, foot * 0.5, 0.0), Vector3(w - EDGE * 2.0, foot, 0.05)])
		out.append([Vector3(-hinge * w * 0.5, h - HEAD * 0.5, 0.0), Vector3(w - EDGE * 2.0, HEAD, 0.05)])
		return out
	var bw: float = w / float(Door.COLS)
	var bh: float = h / float(Door.ROWS)
	for r in Door.ROWS:
		for c in Door.COLS:
			out.append([Vector3(-hinge * bw * (float(c) + 0.5), bh * (float(r) + 0.5), 0.0),
				Vector3(bw - 0.004, bh - 0.004, Door.THICK + (0.02 if r in [1, 4] else 0.0))])
	return out
