class_name Carrier
extends Vessel
## A nuclear fleet carrier, and one you can walk all over: the flight deck
## with its angled landing area, four arrestor wires, two bow catapults and
## the landing lens; under it the hangar, two hundred metres of it in three
## bays, reached by a stair trunk up into the island; and the island itself,
## five decks high -- flight deck control, the flag bridge, the navigation
## bridge, combat direction and Pri-Fly over the landing area -- with her
## mast and radars on top.
##
## Built the way the container ship is (`CargoShip`): in her own frame, every
## wall, floor and flight of stairs a box or a ramp in an interior space of her
## own in the field (`Obstacles.make_frame`), carried about by her frame as she
## steams and heaves, and written down as she is built in a `DeckPlan` so men
## aboard can find their way. Whoever is aboard her goes with her.
##
## The flight deck is also what the aeroplanes land on, and for that it is
## registered as decks in the ground (`Sim.register_deck`), which is what the
## wheels and the approach ask. A deck is the ground under it at every height,
## so whatever is in the hangar asks `Sim.height_under` instead (see there).
##
## Her frame: x across (port negative), y up from her waterline, z along her,
## the bow at -z. The landing area is angled to port: it starts at the stern
## and runs forward and out over the port side, so an aeroplane lands toward
## her bow, nine degrees to port of her course.


const LEN := 333.0
const HALF_LEN := 166.5
## Her beam at the waterline. The flight deck is nearly twice that.
const BEAM := 41.0
const DRAUGHT := 11.5
## The flight deck's height over the waterline, and its underside: the
## hangar's deckhead.
const DECK_Y := 20.5
const DECK_UNDER := 19.6
## What the field has of the flight deck: its top a little under the deck the
## wheels and boots stand on, so an airframe rolling on it is not inside it
## (`Aircraft._structure_strike`).
const SLAB_TOP := 19.95
## The hangar: its floor, its walls, its ends.
const HANGAR_Y := 12.0
const HANGAR_X := 18.3
const HANGAR_Z := Vector2(-104.0, 92.0)
## Where the bays are divided, by fire curtains rolled up into the deckhead.
const BAY_Z := [-38.0, 27.0]
## The stair trunk up from the hangar into the island, through the space
## outboard of the hangar's starboard side: its outboard wall, and its ends.
const TRUNK_X := 20.4
const TRUNK_Z := Vector2(15.7, 31.3)

## The landing area: where its centreline crosses the round-down at the stern,
## its angle off her centreline (to port), half its width and its length.
const ANGLE := deg_to_rad(9.0)
const RAMP := Vector2(2.0, 166.0)
const STRIP_HALF := 12.0
const STRIP_LEN := 228.0
## The four wires, metres up the landing area from the ramp, and where an
## approach is aimed: between the second and the third.
const WIRES := [52.0, 64.0, 76.0, 88.0]
const AIM_S := 70.0
## The glide slope the lens shows: steeper than a runway's.
const GLIDE := 3.5
const TOP_SPEED := 15.4

## The island: its base at flight deck level, the tower above it.
const ISLAND_BASE := Rect2(17.5, 8.0, 13.5, 34.0)
const ISLAND_TOP := Rect2(21.0, 10.0, 9.0, 30.0)
const STOREY := 3.2
const L1 := DECK_Y + STOREY
const L2 := DECK_Y + STOREY * 2.0
const L3 := DECK_Y + STOREY * 3.0
const L4 := DECK_Y + STOREY * 4.0
const ROOF := DECK_Y + STOREY * 5.0

## The flight deck's outline, in her frame (x, z), round from the bow to port:
## the bow, the starboard side with its three elevators, the stern, the port
## elevator, and the angled deck's sponson out over the port side.
const DECK_POLY := [
	Vector2(-12.0, -166.5), Vector2(12.0, -166.5), Vector2(22.0, -150.0), Vector2(28.0, -120.0),
	Vector2(33.0, -100.0), Vector2(33.0, -82.0), Vector2(43.0, -82.0), Vector2(43.0, -38.0),
	Vector2(33.0, -38.0), Vector2(33.0, 46.0), Vector2(43.0, 46.0), Vector2(43.0, 66.0),
	Vector2(33.0, 66.0), Vector2(33.0, 150.0), Vector2(31.0, 166.5), Vector2(-24.0, 166.5),
	Vector2(-26.0, 150.0), Vector2(-26.0, 92.0), Vector2(-42.0, 92.0), Vector2(-42.0, 70.0),
	Vector2(-28.8, 68.0), Vector2(-48.0, -62.0), Vector2(-48.0, -75.0), Vector2(-30.0, -100.0),
	Vector2(-20.0, -140.0), Vector2(-17.0, -155.0),
]
## The same as rectangles, for the ground (`Sim.register_deck`): x0, z0, x1, z1.
## The main deck is in four round the hole the stair trunk comes up through
## inside the island (`_trunk`): the ground is the deck at every height over
## a deck, and a man could not have gone down the stairs through it.
const DECK_RECTS := [
	[-26.0, -100.0, 18.3, 150.0],      # the main deck
	[20.1, -100.0, 33.0, 150.0],
	[18.3, -100.0, 20.1, 21.6],
	[18.3, 29.2, 20.1, 150.0],
	[-18.0, -166.5, 22.0, -100.0],     # the bow
	[-24.0, 150.0, 31.0, 166.5],       # the stern
	[-48.0, -75.0, -26.0, -25.0],      # the angled deck's sponson, in three
	[-41.0, -25.0, -26.0, 25.0],
	[-34.0, 25.0, -26.0, 80.0],
	[-42.0, 70.0, -26.0, 92.0],        # elevator 4, port
	[33.0, -82.0, 43.0, -38.0],        # elevators 1 and 2, starboard
	[33.0, 46.0, 43.0, 66.0],          # elevator 3
]
## The elevators' platforms, flush with the deck: x0, z0, x1, z1.
const ELEVATORS := [
	[29.0, -80.0, 43.0, -64.0], [29.0, -56.0, 43.0, -40.0],
	[29.0, 48.0, 43.0, 64.0], [-42.0, 72.0, -28.0, 90.0],
]
## The bow catapults: x, and the track from where the shuttle stands to where
## it lets go.
const CATS := [[-9.0, -64.0, -160.0], [7.0, -70.0, -162.0]]


var _lens_ball: MeshInstance3D = null
var _lens_wave: Array = []

func _init() -> void:
	vessel_name = "Fleet carrier"
	half_len = HALF_LEN
	beam = BEAM
	deck_y = DECK_Y
	roof_y = ROOF
	top_speed = TOP_SPEED
	deck_rects = DECK_RECTS
	deck_poly = DECK_POLY
	bounds = AABB(Vector3(-50.0, -DRAUGHT - 1.0, -HALF_LEN - 2.0),
		Vector3(95.0, ROOF + 31.0 + DRAUGHT, LEN + 4.0))
	conn_eye = Vector3(26.0, ROOF + 6.0, 25.0)
	heading = deg_to_rad(-20.0)

func _tick_visuals(_delta: float) -> void:
	_lens_tick()

# ------------------------------------------------------------------ building


func _make() -> void:
	kit = BoxKit.new()
	kit.xf = frame
	_materials()
	_hull()
	_flight_deck()
	_markings()
	_hangar()
	_trunk()
	_island()
	_mast()
	_weapons()
	_lens()
	_deck_gear()
	kit.commit(self, "Carrier")
	if not _preview:
		_parked()
		_lighting()


# ------------------------------------------------------------------- decks


# ------------------------------------------------------------------ under way


# ------------------------------------------------------------------ places


# ---------------------------------------------------------- the landing area
## Up the landing area, in her frame (x, z): toward the bow and out to port.
static func strip_dir() -> Vector2:
	return Vector2(-sin(ANGLE), -cos(ANGLE))

## To starboard across it.
static func strip_right() -> Vector2:
	return Vector2(cos(ANGLE), -sin(ANGLE))

## A point on the landing area, `s` metres up it from the ramp and `lat` to
## starboard of its centreline, on the deck, in her frame.
static func strip_at(s: float, lat: float, y := DECK_Y) -> Vector3:
	var p: Vector2 = RAMP + strip_dir() * s + strip_right() * lat
	return Vector3(p.x, y, p.y)

## Where a point in the world is against the landing area: (to starboard of
## the centreline, over the deck, up it from the ramp).
func on_strip(p: Vector3) -> Vector3:
	var l: Vector3 = frame.affine_inverse() * p
	var v := Vector2(l.x - RAMP.x, l.z - RAMP.y)
	return Vector3(v.dot(strip_right()), l.y - DECK_Y, v.dot(strip_dir()))

## The carrier whose deck `p` is over, if any.
static func under(tree: SceneTree, p: Vector3) -> Carrier:
	for n in tree.get_nodes_in_group("carrier"):
		var cv := n as Carrier
		if cv != null and is_instance_valid(cv) and cv._fid >= 0 and cv.aboard(p):
			return cv
	return null

## Which wire a hook going from `was` to `now` (both `on_strip`) crossed on
## the deck: 1 to 4, or 0.
static func wire_crossed(was: Vector3, now: Vector3) -> int:
	if absf(now.x) > STRIP_HALF + 1.0 or now.y > 1.2:
		return 0
	for i in WIRES.size():
		var ws: float = WIRES[i]
		if was.z < ws and now.z >= ws:
			return i + 1
	return 0

## The approach as a runway's is worked (`Airbase.landing_frame`): level,
## landing toward its -z, the aiming point at +`Airbase.AIM_Z` on the deck.
func landing_frame() -> Transform3D:
	# stood on the planet's vertical, as she is: far out on the chart the sea
	# falls away a hundred metres in the three kilometres astern of her, and
	# a slope laid level in the world's frame put the approach that far over
	# it
	var aim: Vector3 = frame * strip_at(AIM_S, 0.0)
	var b: Basis = _stand(aim, heading + ANGLE)
	return Transform3D(b, aim - b.z * Airbase.AIM_Z)

## The aiming point, in the world.
func aim_point() -> Vector3:
	return frame * strip_at(AIM_S, 0.0)

# ------------------------------------------------------------------ the conn


# --------------------------------------------------------------- materials


## A painted stripe on the landing area, from `s0` to `s1` up it, from `l0`
## to `l1` across it.
func _paint_strip(mat: String, s0: float, s1: float, l0: float, l1: float, y := DECK_Y + 0.02) -> void:
	var f := func(s: float, l: float) -> Vector2:
		var p: Vector3 = strip_at(s, l)
		return Vector2(p.x, p.z)
	_paint(mat, f.call(s0, l0), f.call(s1, l0), f.call(s1, l1), f.call(s0, l1), y)

# --------------------------------------------------------------------- hull
## Stations from stem to transom: z as a fraction of her length (the bow at
## -0.5), half-breadth and flat-of-bottom as fractions of the half beam, and
## how far the forefoot has risen towards the surface.
const STATIONS := [
	[-0.500, 0.10, 0.02, 0.88],
	[-0.480, 0.42, 0.08, 0.66],
	[-0.430, 0.70, 0.22, 0.38],
	[-0.340, 0.90, 0.46, 0.12],
	[-0.220, 0.98, 0.68, 0.02],
	[-0.060, 1.00, 0.78, 0.00],
	[ 0.120, 1.00, 0.80, 0.00],
	[ 0.300, 1.00, 0.80, 0.00],
	[ 0.440, 0.97, 0.76, 0.00],
	[ 0.500, 0.90, 0.70, 0.00],
]
const HULL_TOP := DECK_UNDER - 0.3

## The wetted section at a station: keel, flat of bottom, turn of bilge, up to
## the waterline, and back across it.
static func _under_ring(z: float, hb: float, kw: float, keel: float) -> PackedVector3Array:
	var d: float = -keel
	var r := PackedVector3Array()
	r.append(Vector3(0.0, keel, z))
	r.append(Vector3(kw, keel, z))
	r.append(Vector3(hb * 0.90, keel + d * 0.30, z))
	r.append(Vector3(hb, keel + d * 0.64, z))
	r.append(Vector3(hb, 0.0, z))
	r.append(Vector3(-hb, 0.0, z))
	r.append(Vector3(-hb, keel + d * 0.64, z))
	r.append(Vector3(-hb * 0.90, keel + d * 0.30, z))
	r.append(Vector3(-kw, keel, z))
	return r

## And the topside: waterline to the gallery deck under the flight deck,
## flaring out as it goes up -- most at the bow, which overhangs its stem.
static func _top_ring(z: float, hb: float, flare: float) -> PackedVector3Array:
	var r := PackedVector3Array()
	r.append(Vector3(hb, 0.0, z))
	r.append(Vector3(hb * (1.0 + flare * 0.3), HULL_TOP * 0.45, z))
	r.append(Vector3(hb * (1.0 + flare), HULL_TOP, z))
	r.append(Vector3(-hb * (1.0 + flare), HULL_TOP, z))
	r.append(Vector3(-hb * (1.0 + flare * 0.3), HULL_TOP * 0.45, z))
	r.append(Vector3(-hb, 0.0, z))
	return r

## Half her breadth at the waterline at `z` (her frame).
static func half_beam(z: float) -> float:
	var f: float = z / LEN
	for i in STATIONS.size() - 1:
		var a: Array = STATIONS[i]
		var b: Array = STATIONS[i + 1]
		if f >= float(a[0]) and f <= float(b[0]):
			var t: float = (f - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-4)
			return BEAM * 0.5 * lerpf(float(a[1]), float(b[1]), t)
	return BEAM * 0.05

func _hull() -> void:
	var half := BEAM * 0.5
	var wet: Array = []
	var top: Array = []
	var band: Array = []
	for st0 in STATIONS:
		var sz: float = float(st0[0]) * LEN
		var hb: float = maxf(half * float(st0[1]), 0.4)
		var kw: float = half * float(st0[2])
		var keel: float = -DRAUGHT * (1.0 - float(st0[3]))
		wet.append(_under_ring(sz, hb, kw, keel))
		# the bow flares right out to carry the deck over it
		var flare: float = 0.04 + 0.9 * clampf((-sz - 70.0) / 96.0, 0.0, 1.0)
		top.append(_top_ring(sz, hb, flare))
		var r := PackedVector3Array()
		r.append(Vector3(hb * 1.006, 1.1, sz))
		r.append(Vector3(hb * 1.006, -1.9, sz))
		r.append(Vector3(-hb * 1.006, -1.9, sz))
		r.append(Vector3(-hb * 1.006, 1.1, sz))
		band.append(r)
	var su := MeshKit.begin()
	MeshKit.loft(su, wet, Vector3(0.0, -DRAUGHT * 0.5, 0.0))
	add_child(MeshKit.mi(MeshKit.finish(su, kit.mats["anti"]), "Underbody"))
	var stp := MeshKit.begin()
	MeshKit.loft(stp, top, Vector3(0.0, HULL_TOP * 0.5, 0.0))
	add_child(MeshKit.mi(MeshKit.finish(stp, kit.mats["hull"]), "Hull"))
	var sb := MeshKit.begin()
	MeshKit.loft(sb, band, Vector3.ZERO, false, false)
	add_child(MeshKit.mi(MeshKit.finish(sb, kit.mats["boot"]), "BootTopping"))
	# Solid all through, in slices as wide as she is: below the hangar where
	# it runs, up to the flight deck forward and aft of it.
	var z := -HALF_LEN
	while z < HALF_LEN - 0.1:
		var z1: float = minf(z + 8.0, HALF_LEN)
		var hb2: float = minf(half_beam(z), half_beam(z1))
		var in_hangar: bool = z >= HANGAR_Z.x - 0.1 and z1 <= HANGAR_Z.y + 0.1
		if in_hangar:
			kit.hit(-hb2, -DRAUGHT, z, hb2, HANGAR_Y - 0.4, z1)
			# the spaces outboard of the hangar, either side
			kit.hit(-hb2 - 1.0, HANGAR_Y - 0.4, z, -HANGAR_X - 0.4, DECK_UNDER, z1)
			# (round the stair trunk, which is in the starboard one: `_trunk`)
			if z1 > TRUNK_Z.x and z < TRUNK_Z.y:
				kit.hit(TRUNK_X + 0.4, HANGAR_Y - 0.4, z, hb2 + 1.0, DECK_UNDER, z1)
				if z < TRUNK_Z.x:
					kit.hit(HANGAR_X + 0.4, HANGAR_Y - 0.4, z, TRUNK_X + 0.4, DECK_UNDER, TRUNK_Z.x)
				if z1 > TRUNK_Z.y:
					kit.hit(HANGAR_X + 0.4, HANGAR_Y - 0.4, TRUNK_Z.y, TRUNK_X + 0.4, DECK_UNDER, z1)
			else:
				kit.hit(HANGAR_X + 0.4, HANGAR_Y - 0.4, z, hb2 + 1.0, DECK_UNDER, z1)
		else:
			kit.hit(-hb2, -DRAUGHT, z, hb2, DECK_UNDER, z1)
		z = z1
	# Sponsons under the overhang: the flight deck is nearly twice her beam.
	# Port, under the angled deck, a run of them on a knuckle the length of it;
	# starboard, under the island and the elevators.
	for p in [[-90.0, -60.0, -46.0], [-60.0, -20.0, -42.0], [-20.0, 20.0, -38.0],
			[20.0, 60.0, -33.0], [60.0, 92.0, -40.0], [92.0, 150.0, -25.0]]:
		var x_out: float = float(p[2]) + 1.0
		kit.solid("haze_dark", x_out, DECK_UNDER - 4.2, p[0] + 1.0, -half + 1.0, DECK_UNDER - 0.05, p[1] - 1.0)
		# the knee under it, back to the hull at the boot topping
		kit.vis("hull", minf(x_out + 6.0, -half), 4.0, p[0] + 3.0, -half + 0.5, DECK_UNDER - 4.2, p[1] - 3.0)
	for p in [[-100.0, -36.0, 31.0], [-36.0, 46.0, 31.0], [46.0, 66.0, 41.0], [66.0, 148.0, 31.0]]:
		kit.solid("haze_dark", half - 1.0, DECK_UNDER - 3.6, p[0] + 1.0, float(p[2]) - 1.0, DECK_UNDER - 0.05, p[1] - 1.0)
	# the gallery walkways round the deck edge, a man's height under it, with
	# their safety nets
	for e in [[-140.0, 140.0, 32.0], [-60.0, 60.0, -47.0], [92.0, 150.0, -25.5]]:
		var x0: float = float(e[2])
		var sx: float = signf(x0)
		kit.vis("rail", x0, DECK_Y - 1.6, e[0], x0 + sx * 1.6, DECK_Y - 1.5, e[1])
		kit.vis("net", x0 + sx * 1.6, DECK_Y - 1.6, e[0], x0 + sx * 1.65, DECK_Y - 0.3, e[1])
	# life rafts in their white canisters, in racks along the hull under the
	# gallery
	for k in 18:
		var rz: float = -120.0 + float(k) * 14.0
		for sx in [-1.0, 1.0]:
			var hb3: float = half_beam(rz) * 1.05
			kit.vis("radome", sx * hb3, HULL_TOP - 3.0, rz, sx * (hb3 + 0.8), HULL_TOP - 2.2, rz + 1.6)
	# the hawse pipes, and the anchors in them
	for sx in [-1.0, 1.0]:
		kit.vis("boot", sx * 8.6, 9.0, -150.0, sx * 9.4, 11.8, -147.0)
		kit.vis("cable", sx * 8.5, 8.2, -149.5, sx * 9.5, 9.6, -147.5)
	# the stern: the transom, and the fantail's openings in it
	kit.vis("hull", -half * 0.9, -1.0, HALF_LEN - 1.0, half * 0.9, DECK_UNDER, HALF_LEN + 0.5)
	for sx in [-12.0, -4.0, 4.0, 12.0]:
		kit.vis("boot", sx - 2.5, DECK_UNDER - 5.0, HALF_LEN + 0.5, sx + 2.5, DECK_UNDER - 2.0, HALF_LEN + 0.6)
	kit.hit(-half * 0.9, -1.0, HALF_LEN - 1.0, half * 0.9, DECK_UNDER, HALF_LEN + 0.5)
	# the island's bulk down the hull side under it
	kit.vis("haze_dark", half - 0.5, DECK_UNDER - 7.0, 6.0, 31.0, DECK_UNDER - 0.05, 44.0)

# ----------------------------------------------------------- the flight deck
func _flight_deck() -> void:
	var poly := PackedVector2Array()
	for v in DECK_POLY:
		poly.append(v)
	# drawn: the deck itself, a metre thick, and its edge a shade darker
	var st := MeshKit.begin()
	var th := PackedFloat32Array()
	th.resize(poly.size())
	th.fill((DECK_Y - DECK_UNDER) * 0.5)
	MeshKit.prism(st, poly, Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), th,
		Vector3(0.0, (DECK_Y + DECK_UNDER) * 0.5, 0.0))
	add_child(MeshKit.mi(MeshKit.finish(st, kit.mats["flight"]), "Deck"))
	# Solid, in slices as wide as the deck is there, so a round from above
	# stops on it and a man in the hangar has a deckhead. Under the surface
	# the wheels ride on (`SLAB_TOP`), with the hole the stair trunk comes up
	# through left out.
	var z := -HALF_LEN
	while z < HALF_LEN - 0.1:
		var z1: float = minf(z + 6.0, HALF_LEN)
		var span: Vector2 = _span_at((z + z1) * 0.5)
		if span.y > span.x:
			if z1 > 21.6 and z < 29.2:
				kit.hit(span.x, DECK_UNDER, z, 18.3, SLAB_TOP, z1)
				kit.hit(20.1, DECK_UNDER, z, span.y, SLAB_TOP, z1)
				# the part beside the hole, along it
				var za: float = maxf(z, 21.6)
				var zb: float = minf(z1, 29.2)
				if za > z:
					kit.hit(18.3, DECK_UNDER, z, 20.1, SLAB_TOP, za)
				if zb < z1:
					kit.hit(18.3, DECK_UNDER, zb, 20.1, SLAB_TOP, z1)
			else:
				kit.hit(span.x, DECK_UNDER, z, span.y, SLAB_TOP, z1)
		z = z1
	# the round-down at the stern: the deck's edge rolled over, as on every
	# carrier, so a hook dragging on it does not catch
	kit.vis("haze_dark", -24.0, DECK_UNDER - 1.2, HALF_LEN - 0.4, 31.0, DECK_Y - 0.25, HALF_LEN + 0.6)
	# The walking plan of the flight deck, round the island.
	# Every floor in her stops 0.2 m short of a wall, and every doorway is a
	# floor 0.2 m either side of its wall (`_doors`): the plan joins floors
	# whose edges meet, and only those (`DeckPlan.TOUCH`).
	plan.floor_rect(-25.0, -100.0, ISLAND_BASE.position.x - 0.2, 150.0, DECK_Y)
	plan.floor_rect(ISLAND_BASE.position.x - 0.2, -100.0, 32.0, ISLAND_BASE.position.y - 0.2, DECK_Y)
	plan.floor_rect(ISLAND_BASE.position.x - 0.2, ISLAND_BASE.end.y + 0.2, 32.0, 150.0, DECK_Y)
	plan.floor_rect(-16.0, -160.0, 21.0, -100.0, DECK_Y)
	plan.floor_rect(-23.0, 150.0, 30.0, 165.0, DECK_Y)
	spots["bow"] = Vector3(0.0, DECK_Y, -140.0)
	spots["stern"] = Vector3(4.0, DECK_Y, 150.0)
	spots["deck_island"] = Vector3(14.0, DECK_Y, 12.0)
	spots["deck_mid"] = Vector3(0.0, DECK_Y, 0.0)
	spots["landing"] = strip_at(AIM_S, 0.0)

## The deck's breadth across her at `z`: (port edge, starboard edge).
static func _span_at(z: float) -> Vector2:
	var xs: Array = []
	var n: int = DECK_POLY.size()
	for i in n:
		var a: Vector2 = DECK_POLY[i]
		var b: Vector2 = DECK_POLY[(i + 1) % n]
		if (a.y <= z and b.y > z) or (b.y <= z and a.y > z):
			var t: float = (z - a.y) / (b.y - a.y)
			xs.append(lerpf(a.x, b.x, t))
	if xs.size() < 2:
		return Vector2(0.0, -1.0)
	xs.sort()
	return Vector2(float(xs[0]), float(xs[xs.size() - 1]))

# ---------------------------------------------------------------- markings
func _markings() -> void:
	var y := DECK_Y + 0.02
	# the landing area: its edges in white, dashed down the middle, and the
	# foul line in red and white along its starboard side
	for side in [-1.0, 1.0]:
		_paint_strip("paint_w", 0.0, STRIP_LEN, side * STRIP_HALF - 0.25, side * STRIP_HALF + 0.25)
	var s := 4.0
	while s < STRIP_LEN - 4.0:
		_paint_strip("paint_w", s, s + 6.0, -0.3, 0.3)
		s += 14.0
	s = 0.0
	var red := true
	while s < STRIP_LEN - 1.0:
		_paint_strip("paint_r" if red else "paint_w", s, minf(s + 3.0, STRIP_LEN),
			STRIP_HALF + 1.0, STRIP_HALF + 1.5)
		red = not red
		s += 3.0
	# where the wheels go down, black with the rubber of every trap
	_paint_strip("stain", 30.0, 110.0, -4.5, 4.5, y - 0.005)
	_paint_strip("stain", 40.0, 95.0, -7.0, -4.5, y - 0.006)
	# the ramp's own stripe across the stern, and the wires
	_paint_strip("paint_w", 1.0, 2.2, -STRIP_HALF, STRIP_HALF)
	for ws in WIRES:
		var f: float = float(ws)
		# the pendant, a hand's breadth off the deck on its bow springs
		_paint_strip("cable", f - 0.04, f + 0.04, -STRIP_HALF - 1.0, STRIP_HALF + 1.0, DECK_Y + 0.09)
		_paint_strip("paint_y", f - 0.6, f + 0.6, -STRIP_HALF - 1.6, -STRIP_HALF - 0.4, y + 0.003)
		_paint_strip("paint_y", f - 0.6, f + 0.6, STRIP_HALF + 0.4, STRIP_HALF + 1.6, y + 0.003)
		for side in [-1.0, 1.0]:
			var p: Vector3 = strip_at(f, side * (STRIP_HALF + 1.0))
			kit.vis("cable", p.x - 0.25, DECK_Y, p.z - 0.25, p.x + 0.25, DECK_Y + 0.18, p.z + 0.25)
	# the bow catapults: the slot, the shuttle, the line a nose wheel is put
	# on, and the blast deflectors flat behind each
	for c in CATS:
		var cx: float = c[0]
		_paint_rect("cable", cx - 0.18, c[2], cx + 0.18, c[1], y + 0.004)
		_paint_rect("paint_w", cx - 0.6, c[2], cx - 0.45, c[1], y + 0.002)
		_paint_rect("paint_w", cx + 0.45, c[2], cx + 0.6, c[1], y + 0.002)
		kit.vis("haze_dark", cx - 0.35, DECK_Y, float(c[1]) - 1.2, cx + 0.35, DECK_Y + 0.22, float(c[1]))
		kit.vis("haze_dark", cx - 6.0, DECK_Y, float(c[1]) + 4.0, cx + 6.0, DECK_Y + 0.12, float(c[1]) + 8.5)
		for k in 6:
			kit.vis("cable", cx - 6.0 + 2.0 * k + 0.95, DECK_Y + 0.12, float(c[1]) + 4.0,
				cx - 6.0 + 2.0 * k + 1.05, DECK_Y + 0.13, float(c[1]) + 8.5)
	# the yellow lines: up from the landing area to the bow, and along the
	# starboard side where the aeroplanes are parked
	_paint_rect("paint_y", -1.2, -150.0, -0.9, -40.0)
	var ka: Vector3 = strip_at(150.0, 0.0)
	_paint("paint_y", Vector2(ka.x - 0.15, ka.z), Vector2(ka.x + 0.15, ka.z),
		Vector2(-0.9, -40.0), Vector2(-1.2, -40.0), y)
	_paint_rect("paint_y", 24.0, -110.0, 24.3, 150.0)
	for k in 9:
		var pz: float = -96.0 + k * 13.0
		if pz > ISLAND_BASE.position.y - 4.0 and pz < ISLAND_BASE.end.y + 2.0:
			continue
		_paint("paint_y", Vector2(24.3, pz), Vector2(24.6, pz), Vector2(31.0, pz - 5.0),
			Vector2(30.7, pz - 5.0), y)
	# the elevators' edges, and the deck edge round all of it
	for e in ELEVATORS:
		_paint_rect("paint_y", e[0], e[1], e[2], e[1] + 0.3, y + 0.003)
		_paint_rect("paint_y", e[0], e[3] - 0.3, e[2], e[3], y + 0.003)
		_paint_rect("paint_y", e[0], e[1], e[0] + 0.3, e[3], y + 0.003)
		_paint_rect("paint_y", e[2] - 0.3, e[1], e[2], e[3], y + 0.003)
	# her number on the bow, big enough to read from the groove
	_digits("77", -7.5, -158.0, 2.2, y)
	# the tie-down spots in rows: the starboard side forward and aft of the
	# island
	for gz in range(-104, 160, 8):
		for gx in [20.0, 26.0, 32.0]:
			if float(gz) > ISLAND_BASE.position.y - 2.0 and float(gz) < ISLAND_BASE.end.y + 2.0 and gx < 32.0:
				continue
			_paint_rect("stain", gx - 0.12, float(gz) - 0.12, gx + 0.12, float(gz) + 0.12, y - 0.004)


# ------------------------------------------------------------------ hangar
func _hangar() -> void:
	var z0: float = HANGAR_Z.x
	var z1: float = HANGAR_Z.y
	var x: float = HANGAR_X
	var fy: float = HANGAR_Y
	var top: float = DECK_UNDER
	# the floor, and the deckhead's frames and the lights in them
	kit.solid("hangar_floor", -x - 0.4, fy - 0.4, z0, x + 0.4, fy, z1)
	var fz: float = z0 + 3.0
	while fz < z1 - 1.0:
		kit.vis("deckhead", -x, top - 0.7, fz - 0.25, x, top, fz + 0.25)
		fz += 6.0
	for lx in [-11.0, 0.0, 11.0]:
		kit.vis("deckhead", lx - 0.4, top - 1.0, z0, lx + 0.4, top - 0.7, z1)
		var lz: float = z0 + 6.0
		while lz < z1 - 3.0:
			kit.vis("lamp",
				lx - 0.5, top - 1.05, lz - 1.2, lx + 0.5, top - 1.0, lz + 1.2)
			lz += 12.0
	# The sides, with the elevator doors in them, shut, and the ends.
	kit.solid("inside", -x - 0.4, fy, z0, -x, top, z1)
	# starboard: in three, round the stair trunk (`_trunk`)
	kit.solid("inside", x, fy, z0, x + 0.4, top, 16.0)
	kit.solid("inside", x, fy, 31.0, x + 0.4, top, z1)
	kit.solid("inside", -x - 0.4, fy, z0 - 0.4, x + 0.4, top, z0)
	kit.solid("inside", -x - 0.4, fy, z1, x + 0.4, top, z1 + 0.4)
	for e in ELEVATORS:
		var sx: float = signf(float(e[0]))
		var dz0: float = float(e[1]) + 1.0
		var dz1: float = float(e[3]) - 1.0
		var at: float = sx * (x - 0.05)
		kit.vis("haze_dark", at - 0.05, fy, dz0, at + 0.05, fy + 7.0, dz1)
		kit.vis("paint_y", at - 0.07, fy, dz0, at + 0.07, fy + 0.4, dz1)
		var seg: float = (dz1 - dz0) / 6.0
		for k in 6:
			kit.vis("cable", at - 0.07, fy + 0.4, dz0 + seg * k, at + 0.07, fy + 7.0, dz0 + seg * k + 0.12)
	# the fire curtains between the bays, rolled up into the deckhead, and the
	# frames they come down in
	for bz in BAY_Z:
		kit.vis("haze_dark", -x, top - 1.6, bz - 0.6, x, top - 0.7, bz + 0.6)
		kit.vis("fire", -x, top - 2.0, bz - 0.15, x, top - 1.6, bz + 0.15)
		for sx in [-1.0, 1.0]:
			kit.solid("haze_dark", sx * x - 0.6 * sx, fy, bz - 0.5, sx * x, top, bz + 0.5)
	# lines on the floor: the bays' parking rows and the walkways
	for lx in [-6.0, 6.0]:
		_paint_rect("paint_y", lx - 0.08, z0 + 2.0, lx + 0.08, z1 - 2.0, fy + 0.02)
	for bz in BAY_Z:
		_paint_rect("paint_r", -x, bz - 1.0, x, bz - 0.85, fy + 0.02)
		_paint_rect("paint_r", -x, bz + 0.85, x, bz + 1.0, fy + 0.02)
	# what is down here: tow tractors, an ordnance cart with its load, crates,
	# a fire truck, the starting carts, tool chests
	_tractor(Vector3(-12.0, fy, -70.0), 0.4)
	_tractor(Vector3(10.0, fy, 52.0), -1.2)
	_tractor(Vector3(-3.0, fy, 70.0), 1.7)
	for c in [[-15.0, -95.0], [-15.0, -91.0], [-12.0, -95.0], [15.0, -95.0], [-15.0, 86.0], [-11.5, 86.0]]:
		kit.solid("wood", c[0] - 1.4, fy, c[1] - 1.4,
			c[0] + 1.4, fy + 1.6, c[1] + 1.4)
	for k in 3:
		var bz: float = 32.0 + 4.0 * k
		kit.solid("tractor", -15.5, fy, bz, -13.5, fy + 0.6, bz + 3.0)
		for sx in [-0.45, 0.45]:
			kit.vis("bomb", -14.5 + sx - 0.22, fy + 0.6, bz + 0.2, -14.5 + sx + 0.22, fy + 1.05, bz + 2.8)
	kit.solid("fire", 12.0, fy, -100.0, 16.5, fy + 2.6, -93.0)
	for c in [[-16.5, -20.0], [-16.5, -12.0], [-16.5, 10.0], [16.6, -30.0], [16.6, 40.0]]:
		kit.solid("paint_r", c[0] - 0.9, fy, c[1] - 0.5, c[0] + 0.9, fy + 1.3, c[1] + 0.5)
	# the walking plan: all of it, but the stair trunk in the starboard side
	plan.floor_rect(-x + 0.3, z0 + 0.3, 15.8, z1 - 0.3, fy)
	plan.floor_rect(15.8, z0 + 0.3, x - 0.3, 15.7, fy)
	plan.floor_rect(15.8, 31.3, x - 0.3, z1 - 0.3, fy)
	spots["hangar_fwd"] = Vector3(0.0, fy, -70.0)
	spots["hangar_mid"] = Vector3(0.0, fy, -5.0)
	spots["hangar_aft"] = Vector3(0.0, fy, 60.0)


# ------------------------------------------------------------- stair trunk
## Up from the hangar's starboard side into the island: two flights with a
## landing between, in a trunk of their own, coming up through the flight
## deck inside the island's base.
func _trunk() -> void:
	var fy: float = HANGAR_Y
	var mid: float = (HANGAR_Y + DECK_Y) * 0.5
	var x0 := 16.0
	var x1 := 20.4
	var z0 := 16.0
	var z1 := 31.0
	# its walls: the port one with a door at the foot of the first flight
	kit.wall_z("inside", x0, z0, z1, fy, DECK_UNDER, [[29.6, DOOR_W, 0.0, DOOR_H]], 0.3)
	kit.solid("inside", x0, fy, z0 - 0.3, x1, DECK_UNDER, z0)
	kit.solid("inside", x0, fy, z1, x1, DECK_UNDER, z1 + 0.3)
	kit.solid("inside", x1, fy, z0, x1 + 0.4, DECK_UNDER, z1)
	# the first flight up toward the bow, the landing, the second back aft
	# up through the hole in the deck
	_stair(Vector3(17.0, fy, 28.6), Vector3(17.0, mid, 21.2), 0.75)
	kit.solid("steel", x0 + 0.15, mid - 0.3, z0 + 0.1, x1 - 0.1, mid, 21.2)
	_stair(Vector3(19.25, mid, 21.2), Vector3(19.25, DECK_Y, 28.6), 0.75)
	# a rail between the flights where the second climbs past the first
	kit.solid("rail", 18.1, mid, 21.2, 18.2, mid + 1.0, 28.6)
	plan.floor_rect(x0 + 0.2, z0 + 0.2, x1 - 0.2, 21.2, mid)
	plan.floor_rect(x0 + 0.2, 28.6, 18.0, z1 - 0.2, fy)
	plan.floor_rect(x0 - 0.2, 29.6 - DOOR_W * 0.5, x0 + 0.2, 29.6 + DOOR_W * 0.5, fy)
	spots["trunk_foot"] = Vector3(15.2, fy, 29.6)
	spots["trunk_head"] = Vector3(19.25, DECK_Y, 29.4)


## The wall across each of the island tower's decks forward of the stairwell.
const STAIR_WALL := 33.4


# ------------------------------------------------------------------ island
func _island() -> void:
	var bx0: float = ISLAND_BASE.position.x
	var bx1: float = ISLAND_BASE.end.x
	var bz0: float = ISLAND_BASE.position.y
	var bz1: float = ISLAND_BASE.end.y
	var ux0: float = ISLAND_TOP.position.x
	var ux1: float = ISLAND_TOP.end.x
	var uz0: float = ISLAND_TOP.position.y
	var uz1: float = ISLAND_TOP.end.y
	var t := 0.25
	# The floors: the base's roof (a walkway round the tower) and each of the
	# tower's decks, the stairwells cut out of them, and the roof.
	var hole_a := [ux0 + 1.9, 35.5, ux1 - 1.4, 37.3]       # flights going outboard
	var hole_b := [ux0 + 1.4, 37.7, ux1 - 1.9, 39.5]       # and coming back
	_slab("tile", bx0, bz0, bx1, bz1, L1, 0.3, [hole_a])
	_slab("tile", ux0, uz0, ux1, uz1, L2, 0.3, [hole_b])
	_slab("tile", ux0, uz0, ux1, uz1, L3, 0.3, [hole_a])
	_slab("tile", ux0, uz0, ux1, uz1, L4, 0.3, [hole_b])
	_slab("haze", ux0 - 0.3, uz0 - 0.3, ux1 + 0.3, uz1 + 0.3, ROOF, 0.35)
	kit.vis("tile", bx0, DECK_Y, bz0, bx1, DECK_Y + 0.04, bz1)
	# ---- the base, on the flight deck: flight deck control forward, the
	# stairs aft; doors out onto the deck to port and aft
	var y0: float = DECK_Y
	var h0: float = L1 - 0.3
	kit.wall_z("haze", bx0, bz0, bz1, y0, h0, [_door(12.0), _win(17.0), _win(22.0), _door(34.0)], t)
	kit.wall_z("haze", bx1, bz0, bz1, y0, h0, [_win(14.0), _win(26.0)], t)
	kit.wall_x("haze", bz0, bx0, bx1, y0, h0, [_win(21.0), _win(26.0)], t)
	kit.wall_x("haze", bz1, bx0, bx1, y0, h0, [_door(24.0)], t)
	kit.wall_x("inside", 31.0, bx0 + 0.15, bx1 - 0.15, y0, h0, [_door(21.5), _door(27.0)], 0.15)
	# flight deck control: the deck on a table -- the "Ouija board" -- with
	# the aeroplanes on it, the handler's desk, the screens
	kit.solid("haze_dark", 22.0, y0, 13.0, 27.0, y0 + 0.9, 23.0)
	kit.vis("paint_w", 22.1, y0 + 0.9, 13.1, 26.9, y0 + 0.92, 22.9)
	for k in 9:
		kit.vis("paint_y" if k % 3 else "paint_r", 22.5 + (k % 3) * 1.5, y0 + 0.92, 14.0 + float(k / 3.0) * 2.6,
			22.8 + (k % 3) * 1.5, y0 + 0.97, 14.4 + float(k / 3.0) * 2.6)
	kit.solid("haze_dark", bx1 - 1.0, y0, 9.0, bx1 - 0.15, y0 + 1.0, 20.0)
	kit.vis("screen", bx1 - 0.9, y0 + 1.0, 9.5, bx1 - 0.2, y0 + 1.6, 19.5)
	kit.solid("seat", 28.6, y0, 12.0, 29.4, y0 + 0.5, 12.8)
	kit.solid("seat", 28.6, y0, 15.0, 29.4, y0 + 0.5, 15.8)
	# rails round the hole the trunk comes up through
	_rail_z(18.2, 21.6, 29.2, y0)
	_rail_z(20.2, 21.6, 29.2, y0)
	_rail_x(21.55, 18.2, 20.2, y0)
	spots["fdc"] = Vector3(24.5, y0, 25.0)
	spots["island_aft"] = Vector3(24.0, y0, 36.0)
	plan.floor_rect(bx0 + 0.2, bz0 + 0.2, bx1 - 0.2, 21.4, y0)
	plan.floor_rect(bx0 + 0.2, 21.4, 18.0, 30.8, y0)
	plan.floor_rect(20.4, 21.4, bx1 - 0.2, 30.8, y0)
	plan.floor_rect(18.0, 29.2, 20.4, 30.8, y0)
	plan.floor_rect(bx0 + 0.2, 31.2, bx1 - 0.2, bz1 - 0.2, y0)
	_doors(y0, [[bx0, 12.0], [bx0, 34.0]], [[bz1, 24.0], [31.0, 21.5], [31.0, 27.0]])
	# ---- the tower, four decks of it on the base
	for lv in 4:
		var fy: float = L1 + STOREY * lv
		var top: float = fy + STOREY - 0.3
		var fwd: Array = []
		var aft: Array = []
		var port: Array = []
		var stbd: Array = []
		match lv:
			0:
				# the flag bridge: windows forward and down the port side, and
				# the door out onto the walkway on the base's roof
				fwd = [_win(22.5), _win(25.5), _win(28.5)]
				port = [_door(14.0), _win(19.0), _win(25.0)]
				stbd = [_win(16.0), _win(24.0)]
				aft = [_win(26.0)]
			1:
				# the navigation bridge: glass right round the front and sides
				for k in 4:
					fwd.append([ux0 + 1.2 + k * 2.2, 1.9, 1.0, 2.5])
				for k in 4:
					port.append([12.0 + k * 3.0, 2.4, 1.0, 2.5])
					stbd.append([12.0 + k * 3.0, 2.4, 1.0, 2.5])
			2:
				# combat direction: no windows at all, screens
				fwd = []
			3:
				# Pri-Fly, looking down on the landing area: glass to port
				# and aft, where the aeroplanes come in from
				for k in 9:
					port.append([12.0 + k * 3.0, 2.6, 0.8, 2.6])
				aft = [[22.5, 1.8, 0.8, 2.6], [25.5, 1.8, 0.8, 2.6], [28.5, 1.8, 0.8, 2.6]]
				fwd = [_win(25.5, 2.4)]
		kit.wall_x("haze", uz0, ux0, ux1, fy, top, fwd, t)
		kit.wall_x("haze", uz1, ux0, ux1, fy, top, aft, t)
		kit.wall_z("haze", ux0, uz0 + t * 0.5, uz1 - t * 0.5, fy, top, port, t)
		kit.wall_z("haze", ux1, uz0 + t * 0.5, uz1 - t * 0.5, fy, top, stbd, t)
		# the stairwell's wall forward of it, with its door: far enough
		# forward of the hole's rail for a landing a man can turn on
		kit.wall_x("inside", STAIR_WALL, ux0 + 0.15, ux1 - 0.15, fy, top, [_door(23.0)], 0.15)
		plan.floor_rect(ux0 + 0.2, uz0 + 0.2, ux1 - 0.2, STAIR_WALL - 0.2, fy)
		_doors(fy, [], [[STAIR_WALL, 23.0]])
	# the flag bridge: the admiral's table and chairs
	kit.solid("haze_dark", 23.0, L1, 18.0, 28.0, L1 + 0.78, 22.0)
	for c in [[22.3, 19.0], [22.3, 21.0], [28.7, 19.0], [28.7, 21.0]]:
		kit.solid("seat", c[0] - 0.3, L1, c[1] - 0.3, c[0] + 0.3, L1 + 0.5, c[1] + 0.3)
	spots["flag_bridge"] = Vector3(25.5, L1, 24.0)
	spots["walkway"] = Vector3(19.2, L1, 14.0)
	# the walkway round the tower on the base's roof, railed
	_rail_z(bx0 + 0.1, bz0, bz1, L1)
	_rail_x(bz0 + 0.1, bx0, bx1, L1)
	_rail_z(bx1 - 0.1, bz0, bz1, L1)
	plan.floor_rect(bx0 + 0.2, bz0 + 0.2, ux0 - 0.2, bz1 - 0.2, L1)
	_doors(L1, [[ux0, 14.0]], [])
	# the navigation bridge: the console under the windows, the helm and the
	# captain's chair to port
	kit.solid("haze_dark", ux0 + 0.6, L2, uz0 + 0.3, ux1 - 0.6, L2 + 1.05, uz0 + 1.3)
	kit.vis("screen", ux0 + 1.0, L2 + 1.05, uz0 + 0.4,
		ux1 - 1.0, L2 + 1.1, uz0 + 1.2)
	kit.solid("haze_dark", 25.0, L2, 14.2, 26.0, L2 + 1.15, 15.0)
	kit.vis("red_lamp", 25.2, L2 + 1.15, 14.4, 25.8, L2 + 1.2, 14.8)
	kit.solid("seat", ux0 + 0.5, L2, 13.0, ux0 + 1.3, L2 + 1.2, 13.8)
	spots["bridge"] = Vector3(25.5, L2, 20.0)
	spots["helm"] = Vector3(25.5, L2, 15.8)
	# combat direction: consoles down both sides, dim
	for k in 4:
		var cz: float = 13.0 + k * 5.0
		for sx in [ux0 + 0.3, ux1 - 1.1]:
			kit.solid("haze_dark", sx, L3, cz, sx + 0.8, L3 + 1.2, cz + 3.6)
			kit.vis("screen", sx + (0.75 if sx < 25.0 else -0.05),
				L3 + 0.6, cz + 0.3, sx + (0.8 if sx < 25.0 else 0.0), L3 + 1.15, cz + 3.3)
	spots["cic"] = Vector3(25.5, L3, 22.0)
	# Pri-Fly: the air boss's chairs up against the glass, facing the deck
	for c in [16.0, 22.0]:
		kit.solid("haze_dark", ux0 + 0.3, L4, c - 2.0, ux0 + 1.3, L4 + 1.0, c + 2.0)
		kit.solid("seat", ux0 + 1.6, L4, c - 0.4, ux0 + 2.4, L4 + 1.2, c + 0.4)
	spots["prifly"] = Vector3(24.0, L4, 20.0)
	# ---- the stairs: up the base to the tower, and on up it, turning back
	# on themselves each deck
	_stair(Vector3(ux0 + 1.4, DECK_Y, 36.4), Vector3(ux1 - 1.4, L1, 36.4), 0.8)
	_stair(Vector3(ux1 - 1.4, L1, 38.6), Vector3(ux0 + 1.4, L2, 38.6), 0.8)
	_stair(Vector3(ux0 + 1.4, L2, 36.4), Vector3(ux1 - 1.4, L3, 36.4), 0.8)
	_stair(Vector3(ux1 - 1.4, L3, 38.6), Vector3(ux0 + 1.4, L4, 38.6), 0.8)
	for lv in 4:
		var fy2: float = L1 + STOREY * lv
		var going_out: bool = lv % 2 == 0      # the hole in this deck is hole_a
		var hole: Array = hole_a if going_out else hole_b
		_rail_x(float(hole[1]) - 0.05, float(hole[0]), float(hole[2]), fy2)
		_rail_x(float(hole[3]) + 0.05, float(hole[0]), float(hole[2]), fy2)
		if going_out:
			_rail_z(float(hole[0]) - 0.05, float(hole[1]), float(hole[3]), fy2)
		else:
			_rail_z(float(hole[2]) + 0.05, float(hole[1]), float(hole[3]), fy2)
		# the landing across the stairwell's forward end, and the strip down
		# its open side, where the flight below comes up and the one above
		# goes on: walked round the hole and its rails, not across them
		plan.floor_rect(ux0 + 0.2, STAIR_WALL + 0.2, ux1 - 0.2, 35.0, fy2)
		if going_out:
			plan.floor_rect(29.0, 35.0, ux1 - 0.15, uz1 - 0.2, fy2)
		else:
			plan.floor_rect(ux0 + 0.15, 35.0, 22.0, uz1 - 0.2, fy2)
	# ---- outside: her number down both sides of the tower, the bridge
	# wings, the lights
	_digits_on("77", ux1 + 0.02, 1.0, 25.0, L4 - 0.4, 0.9)
	_digits_on("77", ux0 - 0.02, -1.0, 25.0, L4 - 0.4, 0.9)
	for wz in [uz0 + 0.5]:
		kit.solid("haze", ux1, L2 - 0.3, wz, ux1 + 3.0, L2, wz + 3.0)
		kit.solid("rail", ux1 + 2.9, L2, wz, ux1 + 3.0, L2 + 1.1, wz + 3.0)
	kit.vis("red_lamp", ux0 - 0.4, L2 + 2.3, uz0 + 0.5, ux0 - 0.1, L2 + 2.6, uz0 + 0.9)
	kit.vis("green_lamp", ux1 + 0.1, L2 + 2.3, uz0 + 0.5, ux1 + 0.4, L2 + 2.6, uz0 + 0.9)
	spots["roof"] = Vector3(25.5, ROOF, 25.0)

# -------------------------------------------------------------------- mast
## The mast on the island's roof, and what is on it: the air search radar
## turning on its platform aft, the three-dimensional one forward, the
## satellite domes, the whips.
func _mast() -> void:
	var r0: float = ROOF
	# the lattice: four legs, braced
	var mx := 25.5
	var mz := 26.0
	for lx in [-1.4, 1.4]:
		for lz in [-1.4, 1.4]:
			kit.vis("haze", mx + lx - 0.12, r0, mz + lz - 0.12, mx + lx * 0.4 + 0.12, r0 + 18.0, mz + lz * 0.4 + 0.12)
	for k in 6:
		var y: float = r0 + 1.5 + k * 3.0
		var sp: float = lerpf(1.4, 0.6, float(k) / 6.0)
		kit.vis("haze", mx - sp, y, mz - sp - 0.06, mx + sp, y + 0.12, mz - sp + 0.06)
		kit.vis("haze", mx - sp, y, mz + sp - 0.06, mx + sp, y + 0.12, mz + sp + 0.06)
		kit.vis("haze", mx - sp - 0.06, y, mz - sp, mx - sp + 0.06, y + 0.12, mz + sp)
		kit.vis("haze", mx + sp - 0.06, y, mz - sp, mx + sp + 0.06, y + 0.12, mz + sp)
	# yards and platforms, a pole mast on top, the masthead lights
	kit.vis("haze", mx - 4.0, r0 + 12.0, mz - 0.15, mx + 4.0, r0 + 12.25, mz + 0.15)
	kit.vis("haze", mx - 1.6, r0 + 8.0, mz - 2.5, mx + 1.6, r0 + 8.25, mz + 2.5)
	kit.vis("haze", mx - 0.12, r0 + 18.0, mz - 0.12, mx + 0.12, r0 + 26.0, mz + 0.12)
	kit.vis("lamp", mx - 0.2, r0 + 26.0, mz - 0.2,
		mx + 0.2, r0 + 26.4, mz + 0.2)
	kit.vis("red_lamp", mx - 0.2, r0 + 22.0, mz - 0.2, mx + 0.2, r0 + 22.3, mz + 0.2)
	# the satellite domes either side
	for d in [[ISLAND_TOP.position.x + 1.3, 37.5], [ISLAND_TOP.end.x - 1.3, 37.5],
			[ISLAND_TOP.position.x + 1.3, 12.5]]:
		if not kit._st.has("radome"):
			kit._st["radome"] = MeshKit.begin()
		_dome(Vector3(d[0], r0, d[1]), 1.1)
	# whips round the edge of the roof
	for wv in [[ISLAND_TOP.position.x, 11.0], [ISLAND_TOP.end.x, 11.0], [ISLAND_TOP.end.x, 33.0]]:
		kit.vis("rail", wv[0] - 0.04, r0, wv[1] - 0.04, wv[0] + 0.04, r0 + 7.0, wv[1] + 0.04)
	# the radars turn: each on a node of its own
	_radar(Vector3(mx, r0 + 12.25, mz - 0.3), Vector3(7.0, 2.6, 0.25), 1.3, "planar")
	_radar(Vector3(ISLAND_TOP.end.x - 2.5, L4 + 3.4 + 0.2, ISLAND_TOP.end.y + 1.5),
		Vector3(9.5, 3.6, 0.3), 0.7, "mesh")


# ----------------------------------------------------------------- weapons
## The close-in guns, the missile launchers and their sponsons at the
## corners of the deck.
func _weapons() -> void:
	var y: float = DECK_Y - 2.4
	for p in [[30.0, -110.0], [-28.0, -112.0], [-30.0, 156.0], [30.0, 158.0]]:
		var x: float = p[0]
		var sx: float = signf(x)
		var bx: float = x + sx * 4.0
		kit.solid("haze_dark", minf(x, bx), y - 0.4, p[1] - 4.0, maxf(x, bx) + sx * 2.0, y, p[1] + 4.0)
		_rail_x(float(p[1]) - 3.95, minf(x, bx + sx * 2.0), maxf(x, bx + sx * 2.0), y)
		# the gun: its mount, the white dome over its radar, the barrels
		var g := Vector3(bx, y, float(p[1]) - 1.5)
		kit.vis("haze", g.x - 0.9, g.y, g.z - 0.9, g.x + 0.9, g.y + 1.0, g.z + 0.9)
		if not kit._st.has("radome"):
			kit._st["radome"] = MeshKit.begin()
		_dome(g + Vector3(0, 1.0, 0), 0.75)
		kit.vis("cable", g.x - 0.1, g.y + 1.2, g.z - 2.4, g.x + 0.1, g.y + 1.4, g.z - 0.6)
		# the launcher behind it: an eight-cell box on its trainer
		var l := Vector3(bx, y, float(p[1]) + 2.2)
		kit.vis("haze", l.x - 0.6, l.y, l.z - 0.6, l.x + 0.6, l.y + 0.8, l.z + 0.6)
		kit.vis("haze_dark", l.x - 0.9, l.y + 0.8, l.z - 1.6, l.x + 0.9, l.y + 2.0, l.z + 1.6)
		for k in 4:
			kit.vis("boot", l.x - 0.8 + k * 0.42, l.y + 1.0, l.z - 1.62, l.x - 0.5 + k * 0.42, l.y + 1.8, l.z - 1.6)

# -------------------------------------------------------------------- lens
## The Fresnel lens beside the landing area: the green datum bars, the amber
## ball between them that a pilot flies, red wave-off lights. The ball shows
## where the aeroplane on the approach is against the glide slope: centred on
## it, high above it, low below -- and red at the bottom, very low.
func _lens() -> void:
	var p: Vector3 = strip_at(AIM_S - 12.0, -(STRIP_HALF + 6.0))
	var n := Node3D.new()
	n.name = "Lens"
	n.position = p
	# square across the landing area, facing down it to the stern
	n.rotation.y = ANGLE
	add_child(n)
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(1.2, 2.0, 1.2), Vector3(0, 1.0, 0))
	MeshKit.box(st, Vector3(1.6, 3.6, 0.6), Vector3(0, 3.4, 0))
	n.add_child(MeshKit.mi(MeshKit.finish(st, kit.mats["haze_dark"]), "LensBox"))
	var gl := MeshKit.begin()
	for sx in [-1.0, 1.0]:
		for k in 5:
			MeshKit.box(gl, Vector3(0.32, 0.18, 0.08), Vector3(sx * (1.25 + k * 0.42), 3.4, 0.32))
	n.add_child(MeshKit.mi(MeshKit.finish(gl, kit.mats["green_lamp"]), "Datum"))
	var red := MeshKit.begin()
	for sx in [-1.0, 1.0]:
		MeshKit.box(red, Vector3(0.18, 0.4, 0.08), Vector3(sx * 0.95, 4.6, 0.32))
	var wo := MeshKit.mi(MeshKit.finish(red, kit.mats["red_lamp"]), "WaveOff")
	wo.visible = false
	n.add_child(wo)
	_lens_wave = [wo]
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.36, 0.08)
	_lens_ball = MeshInstance3D.new()
	_lens_ball.name = "Ball"
	_lens_ball.mesh = bm
	_lens_ball.material_override = kit.mats["amber_lamp"]
	_lens_ball.position = Vector3(0, 3.4, 0.33)
	n.add_child(_lens_ball)
	spots["lens"] = p
	kit.hit(p.x - 0.8, DECK_Y, p.z - 0.8, p.x + 0.8, DECK_Y + 5.2, p.z + 0.8)

## Where the ball is for whoever is on the approach now.
func _lens_tick() -> void:
	if _lens_ball == null or _preview:
		return
	var who: Node3D = null
	for n in get_tree().get_nodes_in_group("player"):
		if n is Aircraft and is_instance_valid(n):
			who = n as Node3D
			break
	var dev := 0.0
	var low_low := false
	if who != null:
		var q: Vector3 = on_strip(who.global_position)
		var out: float = AIM_S - q.z
		if out > 30.0 and out < 6000.0 and absf(q.x) < out * 0.3 + 60.0:
			var ang: float = rad_to_deg(atan2(q.y, out))
			dev = ang - GLIDE
			low_low = dev < -1.2
	_lens_ball.position.y = 3.4 + clampf(dev / 0.25, -4.0, 4.0) * 0.36
	_lens_ball.material_override = kit.mats["red_lamp"] if low_low else kit.mats["amber_lamp"]
	for wo in _lens_wave:
		(wo as Node3D).visible = low_low

# -------------------------------------------------------------- deck gear
## What stands about on the flight deck: the crash crane, tractors, the fire
## truck, the starting carts -- and the jet blast deflectors.
func _deck_gear() -> void:
	# the crash crane by the island
	var c := Vector3(14.0, DECK_Y, 46.0)
	kit.solid("tractor", c.x - 1.6, c.y, c.z - 3.5, c.x + 1.6, c.y + 2.2, c.z + 3.5)
	kit.vis("tractor", c.x - 0.4, c.y + 2.2, c.z - 6.0, c.x + 0.4, c.y + 2.8, c.z + 1.0)
	kit.vis("cable", c.x - 0.05, c.y + 0.6, c.z - 6.0, c.x + 0.05, c.y + 2.2, c.z - 5.9)
	_tractor(Vector3(28.0, DECK_Y, -20.0), 1.6)
	_tractor(Vector3(14.0, DECK_Y, 100.0), 0.2)
	_tractor(Vector3(28.0, DECK_Y, 120.0), -1.5)
	kit.solid("fire", 26.0, DECK_Y, 80.0, 30.0, DECK_Y + 2.3, 86.0)
	for p in [[22.0, -40.0], [22.0, -10.0], [26.0, 140.0]]:
		kit.solid("paint_y", p[0] - 0.8, DECK_Y, p[1] - 0.6, p[0] + 0.8, DECK_Y + 1.1, p[1] + 0.6)

# ------------------------------------------------------------------ parked
## Aeroplanes on deck and in the hangar: the air wing's fighters, drawn with
## the same models the flying ones are (`JetFactory`), each solid as a box the
## size of its fuselage.
func _parked() -> void:
	var spec: Dictionary = JetSpec.get_spec("fa18")
	if spec.is_empty():
		return
	var row: Array = [
		# on deck along the starboard side, noses in, forward of the island
		[Vector3(27.0, DECK_Y, -92.0), -PI * 0.5 + 0.6], [Vector3(27.0, DECK_Y, -79.0), -PI * 0.5 + 0.6],
		[Vector3(27.0, DECK_Y, -66.0), -PI * 0.5 + 0.6], [Vector3(27.0, DECK_Y, -1.0), -PI * 0.5 + 0.6],
		# and aft of it
		[Vector3(27.0, DECK_Y, 112.0), -PI * 0.5 + 0.6], [Vector3(27.0, DECK_Y, 128.0), -PI * 0.5 + 0.6],
		# in the hangar
		[Vector3(-9.0, HANGAR_Y, -78.0), 0.0], [Vector3(8.0, HANGAR_Y, -62.0), PI],
		[Vector3(-9.0, HANGAR_Y, 2.0), 0.0], [Vector3(9.0, HANGAR_Y, 66.0), PI],
	]
	for e in row:
		var m: Dictionary = JetFactory.build(spec.duplicate(true))
		JetFactory.stand(m)
		var root: Node3D = m["root"]
		var ab: AABB = MeshKit.local_bounds(root)
		var at: Vector3 = e[0]
		root.transform = Transform3D(Basis(Vector3.UP, float(e[1])), Vector3(at.x, at.y - ab.position.y, at.z))
		root.name = "Parked%d" % row.find(e)
		add_child(root)
		var f: Vector3 = Basis(Vector3.UP, float(e[1])) * Vector3(0, 0, 1)
		var hl: float = ab.size.z * 0.45
		var hw := 1.1
		var hx: float = absf(f.x) * hl + absf(f.z) * hw
		var hz: float = absf(f.z) * hl + absf(f.x) * hw
		kit.hit(at.x - hx, at.y, at.z - hz, at.x + hx, at.y + minf(ab.size.y, 3.0), at.z + hz)

# ---------------------------------------------------------------- lighting
func _lighting() -> void:
	var warm := Color(1.0, 0.92, 0.78)
	for lx in [-11.0, 11.0]:
		var lz: float = HANGAR_Z.x + 16.0
		while lz < HANGAR_Z.y:
			_omni(Vector3(lx, DECK_UNDER - 1.6, lz), 22.0, 1.3, warm)
			lz += 34.0
	_omni(Vector3(18.2, (HANGAR_Y + DECK_Y) * 0.5 + 1.0, 24.0), 9.0, 1.0, warm)
	_omni(Vector3(24.5, L1 - 0.7, 18.0), 10.0, 1.0, warm)
	_omni(Vector3(24.5, L1 - 0.7, 37.0), 8.0, 0.9, warm)
	for lv in 4:
		_omni(Vector3(25.5, L2 - 0.7 + STOREY * lv, 22.0), 12.0, 1.0 if lv != 2 else 0.4,
			warm if lv != 2 else Color(0.5, 0.7, 1.0))
		_omni(Vector3(25.5, L2 - 0.7 + STOREY * lv, 37.5), 6.0, 0.8, warm)
	# floodlights off the island down onto the deck
	_spot(Vector3(ISLAND_TOP.position.x - 0.3, L4 + 2.6, 14.0), Vector3(0.0, DECK_Y, -40.0), 160.0, 40.0, 2.0)
	_spot(Vector3(ISLAND_TOP.position.x - 0.3, L4 + 2.6, 36.0), Vector3(-6.0, DECK_Y, 100.0), 160.0, 40.0, 2.0)
