class_name AmphibShip
extends Vessel
## An amphibious assault ship: a flat deck the length of her for helicopters
## and jump jets, an island to starboard, and inside her, from the top down,
## a hangar, a vehicle deck, and aft of that the well deck -- a dock in her
## stern, ninety metres of it, closed by a gate that lowers to the sea. She
## carries her landing craft in it: two air cushion craft and two assault
## boats, each of which can be taken out of her.
##
## The well works as a real one does. Dry, its floor is a metre over the sea
## and the craft sit on it; the air cushion craft can lift and drive out over
## the lowered gate, but a boat cannot float. Ballasted down -- she takes on
## water and sits three metres deeper -- the sea comes in over the floor and
## the boats float off. The gate is lowered and raised with the ramp key, the
## ballast from the TAB menu at her conn (`ballast_down`, `gate_open`).
##
## Built the way the carrier is (`Vessel`): walkable all through, from the
## flight deck down the island's stairs to the hangar, the vehicle deck and
## the well, along the wing walls either side of the water, and out over the
## gate.

const LEN := 250.0
const HALF_LEN := 125.0
const BEAM := 32.0
const DRAUGHT := 8.0
const DECK_Y := 21.0
const DECK_UNDER := 20.2
## The solid of the flight deck, under the surface the wheels and boots
## stand on (see `Carrier.SLAB_TOP`).
const SLAB_TOP := 20.55
const HALF_DECK := 16.0
const HANGAR_Y := 13.0
const HANGAR_X := 12.5
const HANGAR_Z := Vector2(-45.0, 25.0)
const VEH_Y := 7.0
const VEH_Z := Vector2(-75.0, 30.0)
## The well: its floor over the waterline, how wide, from where to the gate.
const WELL_Y := 1.2
const WELL_X := 7.6
const WELL_Z := Vector2(30.0, 122.5)
const WELL_TOP := 12.6
## The ramp from the well's floor up to the vehicle deck: its half width, and
## where its head meets the vehicle deck.
const RAMP_W := 3.0
const RAMP_TOP_Z := 28.0
## The wing walls' walkways either side of the water.
const WING_X := 9.8
## The stern gate: hinged across the end of the well floor, this long, how far
## below level it lies when lowered, and how long it takes either way.
const GATE_LEN := 8.6
const GATE_DOWN := deg_to_rad(11.0)
const GATE_TIME := 12.0
## Ballasted down: how much deeper, and how long it takes.
const BALLAST_DROP := 3.0
const BALLAST_TIME := 40.0
const TOP_SPEED := 11.3
const STOREY := 3.1
const ISLAND := Rect2(10.6, -8.0, 5.0, 28.0)
const L1 := DECK_Y + STOREY
const L2 := DECK_Y + STOREY * 2.0
const L3 := DECK_Y + STOREY * 3.0
const ROOF := DECK_Y + STOREY * 4.0
## The stair from the vehicle deck to the hangar, and on up from the hangar
## into the island: both on this line, the hole each comes up through.
const STAIR_X := 11.3
const HOLE_HANGAR := [10.5, 13.4, 12.1, 22.0]
const HOLE_DECK := [10.5, -6.0, 12.1, 6.4]

const DECK_POLY := [
	Vector2(-3.0, -125.0), Vector2(3.0, -125.0), Vector2(11.0, -112.0), Vector2(HALF_DECK, -96.0),
	Vector2(HALF_DECK, 125.0), Vector2(-HALF_DECK, 125.0), Vector2(-HALF_DECK, -96.0),
	Vector2(-11.0, -112.0),
]
## Round the hole the island's stair comes up through.
const DECK_RECTS := [
	[-16.0, -96.0, 10.5, 125.0],
	[12.1, -96.0, 16.0, 125.0],
	[10.5, -96.0, 12.1, -6.0],
	[10.5, 6.4, 12.1, 125.0],
	[-11.0, -112.0, 11.0, -96.0],
	[-3.0, -125.0, 3.0, -112.0],
]

## What is asked of her from the conn: ballast down to flood the well, and the
## gate lowered. And where they have got to.
var ballast_down := false
var gate_open := false
var ballast := 0.0
var gate := 0.0
var _gate_kit: BoxKit
var _gate_fid := -1
var _gate_down := false
var _gate_node: Node3D
## Her landing craft, in her well.
var craft: Array = []

func _init() -> void:
	vessel_name = "Amphibious assault ship"
	half_len = HALF_LEN
	beam = BEAM
	deck_y = DECK_Y
	roof_y = ROOF
	top_speed = TOP_SPEED
	deck_rects = DECK_RECTS
	deck_poly = DECK_POLY
	bounds = AABB(Vector3(-20.0, -DRAUGHT - 1.0, -HALF_LEN - 2.0),
		Vector3(40.0, ROOF + 30.0 + DRAUGHT, LEN + GATE_LEN + 6.0))
	conn_eye = Vector3(13.6, ROOF + 4.0, 10.0)
	turn_rate = 0.07
	heading = deg_to_rad(-20.0)
	vessel_group = "amphibs"

func display_name() -> String:
	return vessel_name

func hit_radius() -> float:
	return BEAM * 0.6

# ------------------------------------------------------------ ballast, gate
## What the TAB menu at her conn offers, and does.
func toggle_ballast() -> void:
	ballast_down = not ballast_down
	Sim.report("ballast: %s" % ("flooding down — the well will take the sea" if ballast_down
		else "pumping out — coming up"), Sim.Ev.INFO)

func toggle_gate() -> void:
	gate_open = not gate_open
	Sim.report("stern gate %s" % ("lowering" if gate_open else "raising"), Sim.Ev.INFO)

## How deep the sea stands over the well's floor now: nothing, dry.
func well_depth() -> float:
	var p: Vector3 = frame * Vector3(0.0, WELL_Y, (WELL_Z.x + WELL_Z.y) * 0.5)
	return maxf(Sim.sea_surface(p.x, p.z) - p.y, 0.0)

func _tick_ship(delta: float) -> void:
	# the ramp key, as in an aeroplane with a ramp: her stern gate
	if occupied and Sim.tapped(&"bay"):
		toggle_gate()
	ballast = move_toward(ballast, 1.0 if ballast_down else 0.0, delta / BALLAST_TIME)
	sink = BALLAST_DROP * ballast
	gate = move_toward(gate, 1.0 if gate_open else 0.0, delta / GATE_TIME)

## The gate's frame: on its hinge, turned from up (shut) to down at its
## angle below level (open). Its own z runs from the hinge to its free edge.
func gate_xf() -> Transform3D:
	var ang: float = lerpf(-PI * 0.5, GATE_DOWN, gate)
	return frame * Transform3D(Basis(Vector3.RIGHT, ang), Vector3(0.0, WELL_Y, WELL_Z.y))

## The gate's hinge, square to her: what its collision is laid in. The field
## turns its boxes only about the vertical, so a gate turned on its hinge
## cannot be one box carried round with it -- stood up shut, that box lay
## flat in the air over the well, a floor where there was nothing and no wall
## where the gate was. It is a wall while the gate is anything short of
## down, and a ramp to the sea once it is.
func hinge_xf() -> Transform3D:
	return frame * Transform3D(Basis(), Vector3(0.0, WELL_Y, WELL_Z.y))

## How far down the gate must be before it is a ramp and not a wall.
const GATE_RAMP_AT := 0.9

func _gate_collision() -> void:
	var down: bool = gate >= GATE_RAMP_AT
	if _gate_fid >= 0 and down == _gate_down:
		return
	_gate_down = down
	if _gate_fid >= 0:
		Obstacles.drop_frame(_gate_fid)
		_gate_fid = -1
	if _gate_kit != null:
		_gate_kit.free_all()
	_gate_kit = BoxKit.new()
	_gate_kit.xf = hinge_xf()
	if down:
		var tip := Vector3(0.0, -sin(GATE_DOWN) * GATE_LEN, cos(GATE_DOWN) * GATE_LEN)
		_gate_kit.ramp(Vector3.ZERO, tip, WELL_X - 0.1)
	else:
		_gate_kit.hit(-WELL_X, 0.0, -0.4, WELL_X, GATE_LEN, 0.0)
	_gate_fid = Obstacles.make_frame(PackedInt32Array(_gate_kit.boxes), PackedInt32Array(_gate_kit.ramps),
		hinge_xf(), GATE_LEN + 4.0)

func _sync() -> void:
	super._sync()
	if _gate_fid >= 0:
		Obstacles.set_frame(_gate_fid, hinge_xf())
	_gate_collision()
	if is_instance_valid(_gate_node):
		_gate_node.transform = Transform3D(Basis(Vector3.RIGHT, lerpf(-PI * 0.5, GATE_DOWN, gate)),
			Vector3(0.0, WELL_Y, WELL_Z.y))

func _exit_tree() -> void:
	super._exit_tree()
	if _gate_fid >= 0:
		Obstacles.drop_frame(_gate_fid)
		_gate_fid = -1
		if _gate_kit != null:
			_gate_kit.free_all()

func _built() -> void:
	_gate_collision()
	_launch_craft()

# ------------------------------------------------------------------ making
func _make() -> void:
	kit = BoxKit.new()
	kit.xf = frame
	_materials()
	kit.mats["well"] = MeshKit.panelled(Color(0.33, 0.34, 0.33), 0.9, 0.1, 2.0)
	kit.mats["wet"] = MeshKit.mat(Color(0.20, 0.22, 0.22), 0.25, 0.3)
	_hull()
	_flight_deck()
	_hangar()
	_vehicle_deck()
	_well()
	_gate_model()
	_island()
	kit.commit(self, "Amphib")
	if not _preview:
		_lighting()

# ---------------------------------------------------------------- the hull
## Stations from stem to transom: z as a fraction of her length, half-breadth
## at the waterline and the flat of her bottom as fractions of the half beam,
## and how far the forefoot has risen. Full aft: she is a box with a dock in
## it, and her transom is the dock's mouth.
const STATIONS := [
	[-0.500, 0.08, 0.02, 0.80],
	[-0.470, 0.40, 0.10, 0.55],
	[-0.400, 0.72, 0.30, 0.25],
	[-0.300, 0.92, 0.55, 0.06],
	[-0.150, 1.00, 0.76, 0.00],
	[0.100, 1.00, 0.82, 0.00],
	[0.350, 1.00, 0.84, 0.00],
	[0.500, 1.00, 0.84, 0.00],
]

static func half_beam(z: float) -> float:
	var f: float = z / LEN
	for i in STATIONS.size() - 1:
		var a: Array = STATIONS[i]
		var b: Array = STATIONS[i + 1]
		if f >= float(a[0]) and f <= float(b[0]):
			var t: float = (f - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-4)
			return BEAM * 0.5 * lerpf(float(a[1]), float(b[1]), t)
	return BEAM * 0.04

func _hull() -> void:
	var half := BEAM * 0.5
	var wet: Array = []
	var top: Array = []
	for st0 in STATIONS:
		var sz: float = float(st0[0]) * LEN
		var hb: float = maxf(half * float(st0[1]), 0.4)
		var kw: float = half * float(st0[2])
		var keel: float = -DRAUGHT * (1.0 - float(st0[3]))
		wet.append(Carrier._under_ring(sz, hb, kw, keel))
		# flared out at the bow to carry the deck; straight-sided aft
		var flare: float = clampf((-sz - 40.0) / 85.0, 0.0, 1.0) * 0.55
		var r := PackedVector3Array()
		r.append(Vector3(hb, 0.0, sz))
		r.append(Vector3(hb * (1.0 + flare * 0.3), DECK_UNDER * 0.45, sz))
		r.append(Vector3(maxf(hb * (1.0 + flare), HALF_DECK * 0.2 if sz < -100.0 else hb), DECK_UNDER, sz))
		r.append(Vector3(-maxf(hb * (1.0 + flare), HALF_DECK * 0.2 if sz < -100.0 else hb), DECK_UNDER, sz))
		r.append(Vector3(-hb * (1.0 + flare * 0.3), DECK_UNDER * 0.45, sz))
		r.append(Vector3(-hb, 0.0, sz))
		top.append(r)
	var su := MeshKit.begin()
	MeshKit.loft(su, wet, Vector3(0.0, -DRAUGHT * 0.5, 0.0), true, false)
	add_child(MeshKit.mi(MeshKit.finish(su, kit.mats["anti"]), "Underbody"))
	var stp := MeshKit.begin()
	MeshKit.loft(stp, top, Vector3(0.0, DECK_UNDER * 0.5, 0.0), true, false)
	add_child(MeshKit.mi(MeshKit.finish(stp, kit.mats["hull"]), "Hull"))
	# Solid all through in slices, but where she is hollow: the hangar, the
	# vehicle deck and the well, each built in its own part.
	var z := -HALF_LEN
	while z < HALF_LEN - 0.1:
		var z1: float = minf(z + 5.0, HALF_LEN)
		var hb2: float = minf(half_beam(z), half_beam(z1))
		var zm: float = (z + z1) * 0.5
		if zm > WELL_Z.x:
			# under the well's floor, and the wing walls either side, solid
			# to the walkways, and over them up to the deck
			kit.hit(-hb2, -DRAUGHT, z, hb2, WELL_Y - 0.4, z1)
			for sx in [-1.0, 1.0]:
				kit.hit(sx * (WELL_X + 0.3), WELL_Y - 0.4, z, sx * hb2, VEH_Y, z1)
				kit.hit(sx * (WING_X + 0.3), VEH_Y, z, sx * hb2, DECK_UNDER, z1)
			kit.hit(-hb2, WELL_TOP, z, hb2, DECK_UNDER, z1)
		elif zm > VEH_Z.x:
			if z1 > RAMP_TOP_Z:
				# under the head of the ramp down into the well: open to
				# the ramp, either side of it the vehicle deck's footing
				kit.hit(-hb2, -DRAUGHT, z, hb2, WELL_Y - 0.4, z1)
				kit.hit(-hb2, WELL_Y - 0.4, z, -RAMP_W - 0.2, VEH_Y - 0.4, z1)
				kit.hit(RAMP_W + 0.2, WELL_Y - 0.4, z, hb2, VEH_Y - 0.4, z1)
				kit.hit(-hb2, -DRAUGHT, z, hb2, VEH_Y - 0.4, RAMP_TOP_Z)
			else:
				kit.hit(-hb2, -DRAUGHT, z, hb2, VEH_Y - 0.4, z1)
			for sx in [-1.0, 1.0]:
				kit.hit(sx * (HANGAR_X + 0.4), VEH_Y - 0.4, z, sx * (hb2 + 0.5), DECK_UNDER, z1)
			if zm < HANGAR_Z.x or zm > HANGAR_Z.y:
				kit.hit(-HANGAR_X - 0.4, WELL_TOP, z, HANGAR_X + 0.4, DECK_UNDER, z1)
		else:
			kit.hit(-hb2, -DRAUGHT, z, hb2, DECK_UNDER, z1)
		z = z1
	# the transom, either side of the dock's mouth and over it
	for sx in [-1.0, 1.0]:
		kit.solid("hull", sx * (WELL_X + 0.3), WELL_Y - 0.4, HALF_LEN - 1.0, sx * half, DECK_UNDER, HALF_LEN)
	kit.solid("hull", -WELL_X - 0.3, WELL_Y + GATE_LEN + 0.2, HALF_LEN - 1.0, WELL_X + 0.3, DECK_UNDER, HALF_LEN)
	# her number down both sides of the bow, and on the transom
	_digits_on("8", -half - 0.6, -1.0, -95.0, DECK_UNDER - 2.5, 1.3)
	_digits_on("8", half + 0.6, 1.0, -95.0, DECK_UNDER - 2.5, 1.3)
	# boat booms, rafts, the anchors
	for k in 10:
		var rz: float = -70.0 + k * 13.0
		for sx in [-1.0, 1.0]:
			kit.vis("radome", sx * half * 1.02, DECK_UNDER - 3.0, rz, sx * (half * 1.02 + 0.8), DECK_UNDER - 2.2, rz + 1.6)
	for sx in [-1.0, 1.0]:
		kit.vis("boot", sx * 5.4, 6.0, -112.0, sx * 6.2, 8.4, -109.0)

# ------------------------------------------------------------ flight deck
func _flight_deck() -> void:
	var poly := PackedVector2Array()
	for v in DECK_POLY:
		poly.append(v)
	var st := MeshKit.begin()
	# Drawn in four pieces round the hole the island's stair comes up through,
	# as its solid is: drawn whole, the stair from the hangar climbed into a
	# deck with no way through it to be seen, the hole there only to walk.
	var wind: float = _wound(poly)
	var far := 200.0
	var hx0: float = HOLE_DECK[0]
	var hz0: float = HOLE_DECK[1]
	var hx1: float = HOLE_DECK[2]
	var hz1: float = HOLE_DECK[3]
	for r in [Rect2(-far, -far, hx0 + far, far * 2.0), Rect2(hx1, -far, far, far * 2.0),
			Rect2(hx0, -far, hx1 - hx0, hz0 + far), Rect2(hx0, hz1, hx1 - hx0, far)]:
		var rp := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
			Vector2(r.position.x, r.end.y)])
		for piece in Geometry2D.intersect_polygons(poly, rp):
			var pc: PackedVector2Array = piece
			if pc.size() < 3:
				continue
			if _wound(pc) * wind < 0.0:
				pc.reverse()
			var th := PackedFloat32Array()
			th.resize(pc.size())
			th.fill((DECK_Y - DECK_UNDER) * 0.5)
			MeshKit.prism(st, pc, Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), th,
				Vector3(0.0, (DECK_Y + DECK_UNDER) * 0.5, 0.0))
	add_child(MeshKit.mi(MeshKit.finish(st, kit.mats["flight"]), "Deck"))
	# solid under the surface, round the island stair's hole
	var z := -HALF_LEN
	while z < HALF_LEN - 0.1:
		var z1: float = minf(z + 5.0, HALF_LEN)
		var span: Vector2 = _span((z + z1) * 0.5)
		if span.y > span.x:
			if z1 > HOLE_DECK[1] and z < HOLE_DECK[3]:
				kit.hit(span.x, DECK_UNDER, z, HOLE_DECK[0], SLAB_TOP, z1)
				kit.hit(HOLE_DECK[2], DECK_UNDER, z, span.y, SLAB_TOP, z1)
				if z < HOLE_DECK[1]:
					kit.hit(HOLE_DECK[0], DECK_UNDER, z, HOLE_DECK[2], SLAB_TOP, HOLE_DECK[1])
				if z1 > HOLE_DECK[3]:
					kit.hit(HOLE_DECK[0], DECK_UNDER, HOLE_DECK[3], HOLE_DECK[2], SLAB_TOP, z1)
			else:
				kit.hit(span.x, DECK_UNDER, z, span.y, SLAB_TOP, z1)
		z = z1
	# markings: the landing spots down the port side, numbered, the
	# centreline, the jump jets' pads
	var y := DECK_Y + 0.02
	_paint_rect("paint_w", -6.15, -110.0, -5.85, 118.0, y)
	for k in 6:
		var sz: float = -84.0 + k * 34.0
		_paint_ring(Vector3(-6.0, y, sz), 5.4, 0.3)
		_digits(str(k + 1), -7.0, sz + 5.8, 0.6, y)
		_paint_rect("paint_y", -14.5, sz - 0.15, 2.5, sz + 0.15, y + 0.002)
	_paint_rect("paint_y", -12.0, 80.0, 0.0, 104.0, y - 0.004)
	_paint_rect("stain", -11.0, 81.0, -1.0, 103.0, y)
	# the deck edge elevators, one to port amidships, one starboard aft
	kit.vis("haze_dark", -HALF_DECK - 0.2, DECK_Y - 0.9, -10.0, -HALF_DECK + 0.1, DECK_Y - 0.1, 10.0)
	_paint_rect("paint_y", -HALF_DECK, -10.0, -HALF_DECK + 14.0, -9.7, y + 0.003)
	_paint_rect("paint_y", -HALF_DECK, 9.7, -HALF_DECK + 14.0, 10.0, y + 0.003)
	_paint_rect("paint_y", HALF_DECK - 14.0, 40.0, HALF_DECK, 40.3, y + 0.003)
	_paint_rect("paint_y", HALF_DECK - 14.0, 55.7, HALF_DECK, 56.0, y + 0.003)
	# the walking plan of the deck, round the island
	plan.floor_rect(-15.0, -96.0, ISLAND.position.x - 0.2, 124.0, DECK_Y)
	plan.floor_rect(ISLAND.position.x - 0.2, -96.0, 15.5, ISLAND.position.y - 0.2, DECK_Y)
	plan.floor_rect(ISLAND.position.x - 0.2, ISLAND.end.y + 0.2, 15.5, 124.0, DECK_Y)
	plan.floor_rect(-10.0, -110.0, 10.0, -96.0, DECK_Y)
	spots["deck_mid"] = Vector3(-4.0, DECK_Y, 0.0)
	spots["deck_island"] = Vector3(8.0, DECK_Y, 10.0)
	spots["bow"] = Vector3(0.0, DECK_Y, -105.0)
	spots["deck_aft"] = Vector3(0.0, DECK_Y, 110.0)

## Which way an outline is wound: the sign of its area.
static func _wound(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var j: int = (i + 1) % p.size()
		a += p[i].x * p[j].y - p[j].x * p[i].y
	return a

## A painted ring on the deck.
func _paint_ring(c: Vector3, r: float, w: float) -> void:
	for k in 24:
		var a0: float = TAU * k / 24.0
		var a1: float = TAU * (k + 1) / 24.0
		_paint("paint_w", Vector2(c.x + cos(a0) * r, c.z + sin(a0) * r),
			Vector2(c.x + cos(a1) * r, c.z + sin(a1) * r),
			Vector2(c.x + cos(a1) * (r - w), c.z + sin(a1) * (r - w)),
			Vector2(c.x + cos(a0) * (r - w), c.z + sin(a0) * (r - w)), c.y)

static func _span(z: float) -> Vector2:
	if z < -112.0:
		var t: float = (z + 125.0) / 13.0
		return Vector2(-lerpf(3.0, 11.0, t), lerpf(3.0, 11.0, t))
	if z < -96.0:
		var t2: float = (z + 112.0) / 16.0
		return Vector2(-lerpf(11.0, HALF_DECK, t2), lerpf(11.0, HALF_DECK, t2))
	return Vector2(-HALF_DECK, HALF_DECK)

# ------------------------------------------------------------------ hangar
func _hangar() -> void:
	var z0: float = HANGAR_Z.x
	var z1: float = HANGAR_Z.y
	var x: float = HANGAR_X
	var fy: float = HANGAR_Y
	# its floor, the vehicle deck's deckhead, with the stair's hole in it
	_slab("hangar_floor", -x, z0, x, z1, fy, fy - WELL_TOP, [HOLE_HANGAR])
	kit.solid("inside", -x - 0.4, fy, z0, -x, DECK_UNDER, z1)
	kit.solid("inside", x, fy, z0, x + 0.4, DECK_UNDER, z1)
	kit.solid("inside", -x - 0.4, fy, z0 - 0.4, x + 0.4, DECK_UNDER, z0)
	kit.solid("inside", -x - 0.4, fy, z1, x + 0.4, DECK_UNDER, z1 + 0.4)
	var fz: float = z0 + 2.0
	while fz < z1:
		if fz + 0.2 > HOLE_DECK[1] and fz - 0.2 < HOLE_DECK[3]:
			# not across the stair's way up through the deck
			kit.vis("deckhead", -x, DECK_UNDER - 0.6, fz - 0.2, HOLE_DECK[0], DECK_UNDER, fz + 0.2)
			kit.vis("deckhead", HOLE_DECK[2], DECK_UNDER - 0.6, fz - 0.2, x, DECK_UNDER, fz + 0.2)
		else:
			kit.vis("deckhead", -x, DECK_UNDER - 0.6, fz - 0.2, x, DECK_UNDER, fz + 0.2)
		fz += 5.0
	for lx in [-7.0, 0.0, 7.0]:
		var lz: float = z0 + 5.0
		while lz < z1 - 2.0:
			kit.vis("lamp", lx - 0.4, DECK_UNDER - 0.65, lz - 1.0, lx + 0.4, DECK_UNDER - 0.6, lz + 1.0)
			lz += 10.0
	# the elevators' doors, shut
	kit.vis("haze_dark", -x - 0.05, fy, -9.0, -x + 0.05, fy + 7.0, 9.0)
	kit.vis("haze_dark", x - 0.05, fy, 41.0, x + 0.05, fy + 7.0, 55.0)
	# helicopters folded in the hangar: drawn with the same models the flying
	# ones are, solid as a box their size
	_tractor(Vector3(-8.0, fy, -38.0), 0.3)
	_tractor(Vector3(6.0, fy, 18.0), -0.6)
	for c in [[-10.0, 20.0], [-10.0, 16.5], [9.0, -40.0]]:
		kit.solid("wood", c[0] - 1.2, fy, c[1] - 1.2, c[0] + 1.2, fy + 1.4, c[1] + 1.2)
	# rails round the stair's hole
	_rail_z(HOLE_HANGAR[0] - 0.05, HOLE_HANGAR[1], HOLE_HANGAR[3], fy)
	_rail_x(HOLE_HANGAR[3] + 0.05, HOLE_HANGAR[0] - 0.05, HOLE_HANGAR[2], fy)
	plan.floor_rect(-x + 0.3, z0 + 0.3, HOLE_HANGAR[0], z1 - 0.3, fy)
	plan.floor_rect(HOLE_HANGAR[0], z0 + 0.3, x - 0.3, HOLE_DECK[1] - 0.1, fy)
	plan.floor_rect(HOLE_HANGAR[0], HOLE_DECK[3] - 0.3, x - 0.3, HOLE_HANGAR[1], fy)
	plan.floor_rect(HOLE_HANGAR[0], HOLE_HANGAR[3], x - 0.3, z1 - 0.3, fy)
	spots["hangar"] = Vector3(-4.0, fy, -10.0)
	# the stair on up into the island: toward the stern, through the deck
	_stair(Vector3(STAIR_X, fy, HOLE_DECK[1]), Vector3(STAIR_X, DECK_Y, HOLE_DECK[3] - 0.4), 0.75)

# ------------------------------------------------------------ vehicle deck
func _vehicle_deck() -> void:
	var z0: float = VEH_Z.x
	var z1: float = VEH_Z.y
	var x: float = HANGAR_X
	var fy: float = VEH_Y
	# its floor, out to the edge of the well either side of the ramp's head
	kit.solid("well", -x - 0.4, fy - 0.4, z0, x + 0.4, fy, RAMP_TOP_Z)
	for sx in [-1.0, 1.0]:
		kit.solid("well", sx * (RAMP_W + 0.2), fy - 0.4, RAMP_TOP_Z, sx * (x + 0.4), fy, z1)
		_rail_x(z1 + 0.05, minf(sx * (RAMP_W + 0.2), sx * WELL_X), maxf(sx * (RAMP_W + 0.2), sx * WELL_X), fy)
	# its ends: forward, and aft the well, which it looks down into
	kit.solid("inside", -x - 0.4, fy, z0 - 0.4, x + 0.4, WELL_TOP, z0)
	# Its sides, and its deckhead where the hangar's floor is not over it.
	# The hull round it is solid but was never drawn, and the hull's own
	# skin is not seen from inside: the deck was open to the sea both sides.
	for sx in [-1.0, 1.0]:
		kit.solid("inside", sx * x, fy - 0.4, z0 - 0.4, sx * (x + 0.4), WELL_TOP, WELL_Z.x)
		# and aft, across from it to the well's wing wall, where the well begins
		kit.vis("inside", sx * (WING_X + 0.3), fy, WELL_Z.x, sx * (x + 0.4), WELL_TOP, WELL_Z.x + 0.3)
	kit.vis("inside", -x - 0.4, WELL_TOP, z0 - 0.4, x + 0.4, WELL_TOP + 0.4, HANGAR_Z.x)
	kit.vis("inside", -x - 0.4, WELL_TOP, HANGAR_Z.y, x + 0.4, WELL_TOP + 0.4, WELL_Z.x + 0.3)
	# vehicles parked in rows: trucks and light armour, boxes their size
	var rows := [[-8.0, -66.0], [-8.0, -54.0], [-8.0, -42.0], [0.0, -66.0], [0.0, -54.0],
		[8.0, -66.0], [8.0, -54.0], [8.0, -30.0], [-8.0, -18.0]]
	for r in rows:
		kit.solid("olive", r[0] - 1.25, fy, r[1] - 3.6, r[0] + 1.25, fy + 2.4, r[1] + 3.6)
		kit.vis("tyre", r[0] - 1.3, fy, r[1] - 2.8, r[0] + 1.3, fy + 0.9, r[1] - 1.8)
		kit.vis("tyre", r[0] - 1.3, fy, r[1] + 1.8, r[0] + 1.3, fy + 0.9, r[1] + 2.8)
	for k in 8:
		kit.vis("lamp", -0.5, WELL_TOP - 0.45, z0 + 6.0 + k * 12.0, 0.5, WELL_TOP - 0.4, z0 + 7.5 + k * 12.0)
	_paint_rect("paint_y", -0.1, z0 + 2.0, 0.1, z1 - 2.0, fy + 0.02)
	# the stair up to the hangar, toward the bow along her starboard side
	_stair(Vector3(STAIR_X, fy, HOLE_HANGAR[3]), Vector3(STAIR_X, HANGAR_Y, HOLE_HANGAR[1]), 0.75)
	# round the foot of the stair up to the hangar, and out to the well
	plan.floor_rect(-x + 0.3, z0 + 0.3, HOLE_HANGAR[0] - 0.15, RAMP_TOP_Z, fy)
	plan.floor_rect(HOLE_HANGAR[0] - 0.15, z0 + 0.3, x - 0.3, HOLE_HANGAR[1] - 0.2, fy)
	plan.floor_rect(HOLE_HANGAR[0] - 0.15, HOLE_HANGAR[3] + 0.2, x - 0.3, z1 - 0.2, fy)
	for sx in [-1.0, 1.0]:
		var a: float = sx * (RAMP_W + 0.3)
		var b: float = sx * (HOLE_HANGAR[0] - 0.15) if sx > 0.0 else sx * (x - 0.3)
		plan.floor_rect(minf(a, b), RAMP_TOP_Z, maxf(a, b), z1 - 0.2, fy)
	spots["vehicle_deck"] = Vector3(-4.0, fy, -20.0)
	spots["stair_foot"] = Vector3(STAIR_X, fy, HOLE_HANGAR[3] + 1.2)

# -------------------------------------------------------------------- well
## The dock: its floor, its walls, the wing walls' walkways either side over
## it with their rails, the ramp from its floor up to the vehicle deck, and
## the craft's lanes painted on it.
func _well() -> void:
	var z0: float = WELL_Z.x
	var z1: float = WELL_Z.y
	var x: float = WELL_X
	var fy: float = WELL_Y
	kit.solid("well", -x, fy - 0.4, z0 - 2.0, x, fy, z1)
	for sx in [-1.0, 1.0]:
		# the walls of the dock, up to the walkway, and the wing walls above
		kit.solid("inside", sx * x, fy, z0, sx * (x + 0.3), VEH_Y, z1)
		kit.solid("well", sx * x, VEH_Y - 0.3, z0, sx * WING_X, VEH_Y, z1 - 3.0)
		kit.solid("inside", sx * WING_X, VEH_Y, z0, sx * (WING_X + 0.3), WELL_TOP, z1)
		_rail_z(sx * (x + 0.05), z0, z1 - 3.0, VEH_Y)
		# fenders down the dock walls, and the bollards on the walkways
		var fz: float = z0 + 4.0
		while fz < z1 - 4.0:
			kit.vis("boot", sx * (x - 0.25), fy + 0.4, fz - 0.4, sx * x, fy + 3.8, fz + 0.4)
			kit.vis("cable", sx * (x + 0.9) - 0.2, VEH_Y, fz - 0.2, sx * (x + 0.9) + 0.2, VEH_Y + 0.7, fz + 0.2)
			fz += 9.0
		plan.floor_rect(minf(sx * (x + 0.35), sx * (WING_X - 0.2)), z0 - 0.2,
			maxf(sx * (x + 0.35), sx * (WING_X - 0.2)), z1 - 3.2, VEH_Y)
	# The deckhead itself, over the dock and the walkways: the hull over it
	# is solid to walk into but was never drawn, and from the dock floor the
	# sky showed over the wing walls.
	kit.vis("deckhead", -WING_X - 0.3, WELL_TOP, z0 - 2.0, WING_X + 0.3, WELL_TOP + 0.3, z1)
	# the deckhead over the dock, its frames and its lights
	var fz2: float = z0 + 2.0
	while fz2 < z1:
		kit.vis("deckhead", -WING_X, WELL_TOP - 0.7, fz2 - 0.25, WING_X, WELL_TOP, fz2 + 0.25)
		kit.vis("lamp", -0.6, WELL_TOP - 0.75, fz2 + 2.0, 0.6, WELL_TOP - 0.7, fz2 + 3.5)
		fz2 += 7.0
	# lanes on the floor for the craft, and the wet stain the sea leaves
	_paint_rect("paint_y", -0.12, z0 + 18.0, 0.12, z1 - 1.0, fy + 0.02)
	_paint_rect("paint_w", -x + 0.6, z0 + 18.0, -x + 0.8, z1 - 1.0, fy + 0.02)
	_paint_rect("paint_w", x - 0.8, z0 + 18.0, x - 0.6, z1 - 1.0, fy + 0.02)
	kit.vis("wet", -x + 0.05, fy, z0 + 16.0, x - 0.05, fy + 0.005, z1)
	# the ramp from the dock floor up to the vehicle deck
	var lo := Vector3(0.0, fy, z0 + 16.0)
	var hi := Vector3(0.0, VEH_Y, RAMP_TOP_Z)
	kit.ramp(lo, hi, RAMP_W)
	_sloped_slab("well", lo, hi, RAMP_W)
	for k in 8:
		var p0: Vector3 = lo.lerp(hi, float(k) / 8.0)
		var p1: Vector3 = lo.lerp(hi, float(k + 1) / 8.0)
		if p1.y - 0.4 > fy + 0.1:
			kit.hit(-RAMP_W, fy, p1.z, RAMP_W, p1.y - 0.4, p0.z)
	_flights.append([lo, hi, RAMP_W])
	# the dock's floor, either side of the ramp and aft of it
	plan.floor_rect(-x + 0.3, z0 + 16.3, x - 0.3, z1 - 0.3, fy)
	spots["well"] = Vector3(0.0, fy, 80.0)
	spots["well_walk"] = Vector3(-(x + 1.1), VEH_Y, 70.0)
	spots["gate_top"] = Vector3(0.0, fy, z1 - 1.0)

## A sloping slab drawn from `lo` to `hi`, along z, `half_w` either side.
func _sloped_slab(mat: String, lo: Vector3, hi: Vector3, half_w: float) -> void:
	if not kit._st.has(mat):
		kit._st[mat] = MeshKit.begin()
	var st: SurfaceTool = kit._st[mat]
	var a := Vector3(-half_w, lo.y, lo.z)
	var b := Vector3(half_w, lo.y, lo.z)
	var c := Vector3(half_w, hi.y, hi.z)
	var d := Vector3(-half_w, hi.y, hi.z)
	var n: Vector3 = (b - a).cross(d - a).normalized()
	if n.y < 0.0:
		n = -n
	MeshKit.quad_n(st, a, b, c, d, n)
	MeshKit.quad_n(st, a - Vector3(0, 0.3, 0), b - Vector3(0, 0.3, 0), c - Vector3(0, 0.3, 0),
		d - Vector3(0, 0.3, 0), -n)

# -------------------------------------------------------------------- gate
func _gate_model() -> void:
	_gate_node = Node3D.new()
	_gate_node.name = "SternGate"
	add_child(_gate_node)
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(WELL_X * 2.0 - 0.2, 0.35, GATE_LEN), Vector3(0, -0.175, GATE_LEN * 0.5))
	# its ribs on the outside, and the hinges
	for k in 7:
		MeshKit.box(st, Vector3(0.25, 0.3, GATE_LEN - 0.4),
			Vector3(-WELL_X + 1.2 + k * (WELL_X * 2.0 - 2.4) / 6.0, -0.45, GATE_LEN * 0.5))
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(1.0, 0.6, 0.6), Vector3(sx * (WELL_X - 1.0), -0.2, 0.2))
	_gate_node.add_child(MeshKit.mi(MeshKit.finish(st, kit.mats["haze_dark"]), "Gate"))
	var tread := MeshKit.begin()
	for k in 14:
		MeshKit.box(tread, Vector3(WELL_X * 2.0 - 1.0, 0.06, 0.12), Vector3(0, 0.02, 0.4 + k * 0.6))
	_gate_node.add_child(MeshKit.mi(MeshKit.finish(tread, kit.mats["paint_y"]), "Treads"))
	_gate_node.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, WELL_Y, WELL_Z.y))

# ------------------------------------------------------------------ island
## The stairwell at the island's after end: flights along z turning back each
## level, one up the port side going aft (A), the next up the starboard side
## going forward (B), with a landing across the after end between them.
const FLIGHT_A_X := 11.6
const FLIGHT_B_X := 14.6
const FLIGHT_LO := 12.0
const FLIGHT_HI := 18.2
const FLIGHT_W := 0.7
## Where a man's head passes up through the slab over each flight.
const HOLE_A := [10.8, 13.0, 12.4, 18.2]
const HOLE_B := [13.8, 12.0, 15.4, 17.6]

func _island() -> void:
	var x0: float = ISLAND.position.x
	var x1: float = ISLAND.end.x
	var z0: float = ISLAND.position.y
	var z1: float = ISLAND.end.y
	var t := 0.25
	# its base on the flight deck: the door out to port, the stair up
	# through the deck from the hangar coming up inside it, against the
	# port wall
	# (its floor round the stair's hole, not over it)
	kit.vis("tile", x0, DECK_Y, z0, x1, DECK_Y + 0.04, HOLE_DECK[1])
	kit.vis("tile", x0, DECK_Y, HOLE_DECK[3], x1, DECK_Y + 0.04, z1)
	kit.vis("tile", x0, DECK_Y, HOLE_DECK[1], HOLE_DECK[0], DECK_Y + 0.04, HOLE_DECK[3])
	kit.vis("tile", HOLE_DECK[2], DECK_Y, HOLE_DECK[1], x1, DECK_Y + 0.04, HOLE_DECK[3])
	kit.wall_z("haze", x0, z0, z1, DECK_Y, L1 - 0.3, [_door(8.5), _win(-1.0)], t)
	kit.wall_z("haze", x1, z0, z1, DECK_Y, L1 - 0.3, [_win(0.0), _win(10.0)], t)
	kit.wall_x("haze", z0, x0, x1, DECK_Y, L1 - 0.3, [_win(13.0)], t)
	kit.wall_x("haze", z1, x0, x1, DECK_Y, L1 - 0.3, [], t)
	_rail_z(HOLE_DECK[2] + 0.05, HOLE_DECK[1], HOLE_DECK[3] - 1.2, DECK_Y)
	_rail_x(HOLE_DECK[1] - 0.05, x0, HOLE_DECK[2] + 0.1, DECK_Y)
	# the levels over it, each with the hole the last flight comes up through
	_slab("tile", x0, z0, x1, z1, L1, 0.3, [HOLE_A])
	_slab("tile", x0, z0, x1, z1, L2, 0.3, [HOLE_B])
	_slab("tile", x0, z0, x1, z1, L3, 0.3, [HOLE_A])
	_slab("haze", x0 - 0.3, z0 - 0.3, x1 + 0.3, z1 + 0.3, ROOF, 0.35)
	for lv in 3:
		var fy: float = L1 + STOREY * lv
		var top: float = fy + STOREY - 0.3
		var fwd: Array = []
		var side_p: Array = []
		var side_s: Array = []
		if lv == 1:
			# the bridge: glass forward and down both sides
			for k in 2:
				fwd.append([x0 + 1.5 + k * 2.0, 1.6, 1.0, 2.5])
			for k in 4:
				side_p.append([z0 + 2.0 + k * 3.0, 2.4, 1.0, 2.5])
				side_s.append([z0 + 2.0 + k * 3.0, 2.4, 1.0, 2.5])
		elif lv == 2:
			# flight control, looking aft down the deck and out to port
			for k in 4:
				side_p.append([z0 + 2.0 + k * 3.0, 2.6, 0.8, 2.6])
		else:
			side_p = [_win(0.0), _win(6.0)]
			fwd = [_win(x0 + 2.5, 1.4)]
		kit.wall_x("haze", z0, x0, x1, fy, top, fwd, t)
		kit.wall_x("haze", z1, x0, x1, fy, top, [], t)
		kit.wall_z("haze", x0, z0 + t * 0.5, z1 - t * 0.5, fy, top, side_p, t)
		kit.wall_z("haze", x1, z0 + t * 0.5, z1 - t * 0.5, fy, top, side_s, t)
	# The flights, and rails round each hole on the level it comes up into:
	# A from the deck to L1 and from L2 to L3, B from L1 to L2.
	var levels := [DECK_Y, L1, L2, L3]
	for k in 3:
		var lo_y: float = levels[k]
		var hi_y: float = levels[k + 1]
		if k % 2 == 0:
			_stair(Vector3(FLIGHT_A_X, lo_y, FLIGHT_LO), Vector3(FLIGHT_A_X, hi_y, FLIGHT_HI), FLIGHT_W)
			_rail_x(HOLE_A[1] - 0.05, x0, HOLE_A[2] + 0.05, hi_y)
			_rail_z(HOLE_A[2] + 0.05, HOLE_A[1], HOLE_A[3] - 0.3, hi_y)
		else:
			_stair(Vector3(FLIGHT_B_X, lo_y, FLIGHT_HI), Vector3(FLIGHT_B_X, hi_y, FLIGHT_LO), FLIGHT_W)
			_rail_x(HOLE_B[3] + 0.05, HOLE_B[0] - 0.05, x1, hi_y)
			_rail_z(HOLE_B[0] - 0.05, HOLE_B[1] + 0.3, HOLE_B[3], hi_y)
	# The walking plan of each level: forward of the stairwell, the landing
	# across its after end, and the strip between the two flights.
	var ix0: float = x0 + 0.2
	var ix1: float = x1 - 0.2
	var fwd_end: float = FLIGHT_LO - 0.2
	var land: float = FLIGHT_HI + 0.2
	for k in 4:
		var fy2: float = levels[k]
		if k == 0:
			# round the hole the hangar's stair comes up through
			plan.floor_rect(HOLE_DECK[2] + 0.15, z0 + 0.25, ix1, fwd_end, fy2)
			plan.floor_rect(ix0, HOLE_DECK[3], HOLE_DECK[2] + 0.15, fwd_end, fy2)
		else:
			plan.floor_rect(ix0, z0 + 0.25, ix1, fwd_end, fy2)
		plan.floor_rect(ix0, land, ix1, z1 - 0.25, fy2)
		plan.floor_rect(HOLE_A[2] + 0.15, fwd_end, HOLE_B[0] - 0.15, land, fy2)
	_doors(DECK_Y, [[x0, 8.5]], [])
	spots["island"] = Vector3(13.6, DECK_Y, 8.5)
	spots["bridge"] = Vector3(13.6, L2, 5.0)
	spots["helm"] = Vector3(13.6, L2, -5.0)
	spots["prifly"] = Vector3(13.0, L3, 2.0)
	# the mast, the radars
	var mx := 13.1
	var mz := 6.0
	kit.vis("haze", mx - 0.8, ROOF, mz - 0.8, mx + 0.8, ROOF + 10.0, mz + 0.8)
	kit.vis("haze", mx - 3.0, ROOF + 7.0, mz - 0.15, mx + 3.0, ROOF + 7.25, mz + 0.15)
	kit.vis("haze", mx - 0.1, ROOF + 10.0, mz - 0.1, mx + 0.1, ROOF + 17.0, mz + 0.1)
	kit.vis("red_lamp", mx - 0.2, ROOF + 17.0, mz - 0.2, mx + 0.2, ROOF + 17.3, mz + 0.2)
	if not kit._st.has("radome"):
		kit._st["radome"] = MeshKit.begin()
	_dome(Vector3(x0 + 1.0, ROOF, z1 - 1.5), 0.9)
	_dome(Vector3(x1 - 1.0, ROOF, z1 - 1.5), 0.9)
	_radar(Vector3(mx, ROOF + 10.2, mz), Vector3(5.0, 2.0, 0.25), 1.2, "planar")
	_radar(Vector3(mx, L3 + 3.2, z1 + 1.0), Vector3(6.5, 2.6, 0.3), 0.7, "mesh")
	_digits_on("8", x1 + 0.02, 1.0, 4.0, L3 + 2.4, 0.8)
	_digits_on("8", x0 - 0.02, -1.0, 4.0, L3 + 2.4, 0.8)

func _lighting() -> void:
	var warm := Color(1.0, 0.92, 0.78)
	for lz in [-35.0, -5.0, 18.0]:
		_omni(Vector3(0.0, DECK_UNDER - 1.4, lz), 18.0, 1.2, warm)
	for lz in [-60.0, -30.0, 0.0, 22.0]:
		_omni(Vector3(0.0, WELL_TOP - 1.2, lz), 16.0, 1.1, warm)
	for lz in [45.0, 70.0, 95.0, 115.0]:
		_omni(Vector3(0.0, WELL_TOP - 1.4, lz), 18.0, 1.3, Color(0.9, 0.95, 1.0))
	_omni(Vector3(STAIR_X, HANGAR_Y + 2.0, 0.0), 8.0, 0.9, warm)
	_omni(Vector3(13.0, L2 - 0.7, 5.0), 9.0, 0.9, warm)

# -------------------------------------------------------------- the craft
## Her landing craft, put in her dock: an air cushion craft forward and one
## aft on its centreline lane, and two assault boats side by side between --
## all bow to the gate, so they drive out ahead.
func _launch_craft() -> void:
	var place := [["hover", Vector3(0.0, WELL_Y, 58.0)], ["boat", Vector3(-3.2, WELL_Y, 80.0)],
		["boat", Vector3(3.2, WELL_Y, 80.0)], ["hover", Vector3(0.0, WELL_Y, 104.0)]]
	for p in place:
		var c := LandingCraft.new()
		c.name = "Craft"
		craft.append(c)
		_place_craft.call_deferred(c, String(p[0]), p[1] as Vector3)

## Put one in the field where it lies in her well, from where she is when it
## goes in: not where she was a frame before, as she settled.
func _place_craft(c: LandingCraft, k: String, at: Vector3) -> void:
	if not is_inside_tree():
		c.free()
		return
	# her frame as she is now: the chart may have moved her since she was
	# built (`ChartFollow.rechart`), and her own tick has not read it back yet
	resync()
	get_parent().add_child(c)
	# turned to face her stern: its heading is measured as hers is
	c.setup(k, frame * at, wrapf(heading + PI, -PI, PI), self)
