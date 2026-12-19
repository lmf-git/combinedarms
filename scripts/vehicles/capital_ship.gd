class_name CapitalShip
extends Node3D
## The carrier: a ship fourteen hundred metres long, holding station four
## hundred kilometres over the field on a field drive like the starship's,
## with a hangar right through her from one beam to the other. Its doors stand
## open, swung out from the hull like a pair of gates each side, and the
## starship can fly in through either mouth and set down on the deck.
##
## She does not move. The planet's frame does not turn (`Orbit`), so "where
## she is" is one point in it, the same on every machine, and nothing about her
## has to go over the network: a starship on her deck is a starship holding
## still, which the starship's own state already says.
##
## Her shape is asked two ways, like the starship's (`StarshipHull`): drawn, and
## as `solid`, a point in her frame inside her or not. The hangar is not.

## The carrier over the field (the SPACE APPROACH one), and every ship of
## this kind there is: the carrier, SOVEREIGN out by the sun, and the carrier
## docked in SOVEREIGN's hangar.
static var live: CapitalShip = null
static var all: Array = []

const NAME := "BASTION"
## How high she holds station.
const STATION_ALT := 400_000.0

## The hull, as sections fore to aft: z, half width, half height, middle.
## The hangar is the gap between the two lofts, z -150 to 250, and the frame
## of deck and roof across it.
const FORE := [[-720.0, 6.0, 6.0, -10.0], [-600.0, 40.0, 30.0, -5.0], [-450.0, 100.0, 60.0, 0.0],
	[-300.0, 140.0, 80.0, 0.0], [-150.0, 140.0, 80.0, 0.0]]
const AFT := [[250.0, 140.0, 80.0, 0.0], [450.0, 140.0, 80.0, 0.0], [560.0, 120.0, 70.0, 0.0],
	[600.0, 110.0, 66.0, 0.0]]
const POWER := 6.0
## The hangar: its two ends, its deck and its roof, and half its width (it is
## open at both sides, all the way across).
const HANGAR_Z0 := -150.0
const HANGAR_Z1 := 250.0
const DECK_Y := -50.0
const ROOF_Y := 40.0
const BEAM := 140.0
const BOTTOM := -80.0
const TOP := 80.0
## The rest of her, as boxes: [middle, size].
const BLOCKS := [
	[Vector3(0, 100, 150), Vector3(140, 40, 500)],           # the dorsal deckhouse
	[Vector3(0, 150, 290), Vector3(50, 60, 80)],             # the bridge
	[Vector3(155, 0, -300), Vector3(30, 60, 200)],           # the sponsons
	[Vector3(-155, 0, -300), Vector3(30, 60, 200)],
	[Vector3(155, 0, 400), Vector3(30, 60, 200)],
	[Vector3(-155, 0, 400), Vector3(30, 60, 200)],
]
## A door leaf: how thick, how tall, how long.
const LEAF := Vector3(4.0, ROOF_Y - DECK_Y, 200.0)
const LEAF_OPEN := deg_to_rad(95.0)

## Each of these, as numbers: BASTION is the constants above, as she always
## was. SOVEREIGN is a dreadnought sixteen kilometres long holding an orbit a
## third of the way in to the sun, with a hangar four kilometres long and
## nearly three across right through her -- big enough that a BASTION lies
## docked in it, starships parked on her deck round the carrier, and more
## parked in the carrier's own hangar. A starship can fly into SOVEREIGN, set
## down on her deck, lift off again, fly into the carrier inside her and set
## down on hers.
const BASTION := {"name": NAME, "fore": FORE, "aft": AFT, "hz0": HANGAR_Z0, "hz1": HANGAR_Z1,
	"deck": DECK_Y, "roof": ROOF_Y, "beam": BEAM, "bottom": BOTTOM, "top": TOP, "blocks": BLOCKS,
	"k": 1.0, "pads": [-80.0, 50.0, 180.0],
	"engines": [[-55.0, -32.0, 26.0], [55.0, -32.0, 26.0], [-55.0, 32.0, 26.0], [55.0, 32.0, 26.0]],
	"stern": 600.0, "parked": [],
	# where a ship can be set down: x and z on her deck
	"slots": [Vector2(0.0, -80.0), Vector2(0.0, 50.0), Vector2(0.0, 180.0)]}
const SOVEREIGN := {"name": "SOVEREIGN",
	"fore": [[-9000.0, 30.0, 25.0, 0.0], [-7600.0, 320.0, 120.0, 0.0], [-5600.0, 760.0, 230.0, 0.0],
		[-3800.0, 1150.0, 320.0, 0.0], [-2400.0, 1300.0, 360.0, 0.0]],
	"aft": [[1600.0, 1300.0, 360.0, 0.0], [3400.0, 1300.0, 360.0, 0.0], [4800.0, 1100.0, 320.0, 0.0],
		[5600.0, 900.0, 280.0, 0.0]],
	"hz0": -2400.0, "hz1": 1600.0, "deck": -260.0, "roof": 220.0, "beam": 1300.0,
	"bottom": -360.0, "top": 360.0,
	"blocks": [
		[Vector3(0, 430, -2000), Vector3(520, 140, 6400)],       # the spine, stepped up aft
		[Vector3(0, 560, 1500), Vector3(360, 160, 3800)],
		[Vector3(0, 720, 2900), Vector3(230, 180, 1500)],
		[Vector3(0, 930, 3350), Vector3(170, 240, 280)],          # the command tower
		[Vector3(0, -430, 1600), Vector3(440, 140, 5200)],        # the keel
		[Vector3(1330, 0, 2700), Vector3(160, 280, 1500)],        # the broadside batteries
		[Vector3(-1330, 0, 2700), Vector3(160, 280, 1500)],
		[Vector3(980, 160, -4700), Vector3(140, 160, 1300)],
		[Vector3(-980, 160, -4700), Vector3(140, 160, 1300)],
	],
	"k": 9.0, "pads": [-1900.0, -1100.0, 300.0, 1100.0],
	"engines": [[-480.0, -110.0, 160.0], [480.0, -110.0, 160.0], [0.0, 130.0, 200.0],
		[-820.0, 110.0, 110.0], [820.0, 110.0, 110.0]],
	"stern": 5600.0,
	# starships on her deck round the carrier: where, and which way they face
	"parked": [[Vector3(-860.0, -260.0, -1700.0), 0.5], [Vector3(880.0, -260.0, -1800.0), -0.6],
		[Vector3(-900.0, -260.0, 900.0), 2.7], [Vector3(940.0, -260.0, 1050.0), PI]],
	# clear of the carrier lying in the middle of her hangar
	"slots": [Vector2(0.0, -1900.0), Vector2(0.0, 1100.0), Vector2(0.0, 1400.0), Vector2(-450.0, -2150.0)]}
## The carrier docked in SOVEREIGN: where she lies in her hangar.
const NESTED_AT := Vector3(0.0, -175.0, -400.0)
## How far out from home SOVEREIGN is kept in the planet's frame: far
## enough that nothing of home is near, while the sky says she is by the sun.
const SUN_ORBIT_AT := 1.2e9
## What it is called out there (`Sim.away`, `Starship.DESTS`).
const SUN_AWAY := "SOVEREIGN"

## This one's numbers (one of the designs above), and where it is seen:
## "" at home, or the `Sim.away` it belongs to.
var design: Dictionary = BASTION
var away_tag := ""
var title := NAME
var beam := BEAM
var deck_y := DECK_Y
var roof_y := ROOF_Y
var hz0 := HANGAR_Z0
var hz1 := HANGAR_Z1
## How far out from her middle anything of her reaches.
var reach := 1000.0
## Starships parked in her, as boxes in her frame: [centre, size, turn].
var _parked: Array = []
## The ship whose hangar she is docked in, if she is.
var host: CapitalShip = null

## Where she is, in doubles, in the planet's frame, and which way she lies.
var at := PackedFloat64Array([0.0, 0.0, 0.0])
var turn := Basis()
## The door leaves' frames in hers: hinge at the origin, the leaf along +z.
var _leaves: Array = []
var _framed := false

func _take(d: Dictionary) -> void:
	design = d
	title = String(d["name"])
	beam = float(d["beam"])
	deck_y = float(d["deck"])
	roof_y = float(d["roof"])
	hz0 = float(d["hz0"])
	hz1 = float(d["hz1"])
	var far := 0.0
	for list in [d["fore"], d["aft"]]:
		for sc in list:
			far = maxf(far, absf(float(sc[0])))
	for b in d["blocks"]:
		far = maxf(far, (b[0] as Vector3).length() + (b[1] as Vector3).length() * 0.5)
	reach = far + 50.0

## SOVEREIGN, out by the sun: as far as home's numbers go, a fixed point a
## long way off in the planet's frame, the same on every machine.
func setup_sovereign() -> void:
	_take(SOVEREIGN)
	away_tag = SUN_AWAY
	var dir: Vector3 = SolarSystem.ECLIPTIC.cross(Vector3.RIGHT).normalized()
	at = PackedFloat64Array([float(dir.x) * SUN_ORBIT_AT, float(dir.y) * SUN_ORBIT_AT,
		float(dir.z) * SUN_ORBIT_AT])
	turn = Basis.looking_at(SolarSystem.ECLIPTIC.cross(dir).normalized(), SolarSystem.ECLIPTIC.normalized())
	name = "Sovereign"
	process_physics_priority = 50
	_build()

## A BASTION docked in `host`'s hangar, with starships parked in hers.
func setup_nested(host_ship: CapitalShip) -> void:
	_take(BASTION)
	away_tag = host_ship.away_tag
	at = host_ship.planet_of(NESTED_AT)
	turn = host_ship.turn
	name = "Bastion_Docked"
	host = host_ship
	process_physics_priority = 50
	design = BASTION.duplicate()
	design["parked"] = [[Vector3(0.0, DECK_Y, -80.0), PI * 0.5], [Vector3(0.0, DECK_Y, 180.0), -PI * 0.5]]
	_build()

## Hung over `dir` (a direction from the planet's centre), nose to the east.
func setup(dir: Vector3) -> void:
	var up: Vector3 = dir.normalized()
	var r: float = Orbit.R + STATION_ALT
	at = PackedFloat64Array([float(up.x) * r, float(up.y) * r, float(up.z) * r])
	var east: Vector3 = Sim.chart_east - up * Sim.chart_east.dot(up)
	if east.length() < 0.1:
		east = up.cross(Vector3.FORWARD)
	turn = Basis.looking_at(east.normalized(), up)
	name = "CapitalShip"
	process_physics_priority = 50
	_build()

func _enter_tree() -> void:
	if away_tag == "":
		live = self
	all.append(self)

func _exit_tree() -> void:
	if live == self:
		live = null
	all.erase(self)

## Where a craft `size` across (x), high (y) and long (z) can be set down,
## for an autoland: [ship, slot in her frame (the deck under it), how far]
## for every free slot in a hangar it fits through, in every one of them in
## reach, the nearest first. A hangar lower than it, or narrower than it is
## long, is passed over; so is a slot with a ship parked on it.
static func landing_choices(s: PackedFloat64Array, away: String, size: Vector3) -> Array:
	var out: Array = []
	for c in all:
		var cs: CapitalShip = c
		if not is_instance_valid(cs) or cs.away_tag != away:
			continue
		var lp: Vector3 = cs.local_of(s)
		if lp.length() > cs.reach + 40_000.0:
			continue
		if cs.roof_y - cs.deck_y < size.y + 20.0 or cs.beam * 2.0 < size.z + 40.0:
			continue
		for sl in cs.design.get("slots", []):
			var at_v := Vector3((sl as Vector2).x, cs.deck_y, (sl as Vector2).y)
			if not cs._slot_free(at_v, size):
				continue
			out.append([cs, at_v, lp.distance_to(at_v)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) < float(b[2]))
	return out

func _slot_free(at_v: Vector3, size: Vector3) -> bool:
	# set down facing across her, so long in x and narrow in z
	var ex: float = size.z * 0.5 + 4.0
	var ez: float = size.x * 0.5 + 4.0
	var r: float = maxf(ex, ez)
	for pk in _parked:
		var pc: Vector3 = pk[0]
		var b2: Basis = pk[2]
		var hh: Vector3 = (pk[1] as Vector3) * 0.5
		# the parked box's own extent along her x and z
		var px: float = absf(b2.x.x) * hh.x + absf(b2.z.x) * hh.z
		var pz: float = absf(b2.x.z) * hh.x + absf(b2.z.z) * hh.z
		if absf(pc.x - at_v.x) < ex + px and absf(pc.z - at_v.z) < ez + pz:
			return false
	# not under a carrier docked in her
	for c in all:
		var inner: CapitalShip = c
		if is_instance_valid(inner) and inner.host == self:
			var ic: Vector3 = turn.inverse() * Vector3(inner.at[0] - at[0], inner.at[1] - at[1], inner.at[2] - at[2])
			if absf(at_v.x - ic.x) < inner.reach * 0.25 + r and absf(at_v.z - ic.z) < inner.reach + r:
				return false
	return true

## The one of them a starship at `s`, out at `away`, is in reach of, the
## nearest; null if none.
static func near(s: PackedFloat64Array, away: String) -> Array:
	var out: Array = []
	for c in all:
		var cs: CapitalShip = c
		if not is_instance_valid(cs) or cs.away_tag != away:
			continue
		var lp: Vector3 = cs.local_of(s)
		if lp.length() < cs.reach + 2500.0:
			out.append(cs)
	return out

# --------------------------------------------------------------- her frame
## A state's place, in her frame.
func local_of(s: PackedFloat64Array) -> Vector3:
	var rel := Vector3(s[0] - at[0], s[1] - at[1], s[2] - at[2])
	return turn.inverse() * rel

## A point in her frame, back in the planet's, in doubles.
func planet_of(lp: Vector3) -> PackedFloat64Array:
	var v: Vector3 = turn * lp
	return PackedFloat64Array([at[0] + v.x, at[1] + v.y, at[2] + v.z])

static func _sec(list: Array, z: float) -> Array:
	for i in list.size() - 1:
		var a: Array = list[i]
		var b: Array = list[i + 1]
		if z >= float(a[0]) and z <= float(b[0]):
			var t: float = (z - float(a[0])) / (float(b[0]) - float(a[0]))
			return [lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t)]
	return []

## Inside her (her frame): the hull, the deck and roof over the hangar, the
## deckhouse, the sponsons and the open doors. Not the hangar.
func solid(p: Vector3) -> bool:
	if p.length() > reach:
		return false
	for pk in _parked:
		var q: Vector3 = (pk[2] as Basis).inverse() * (p - (pk[0] as Vector3))
		var hh: Vector3 = (pk[1] as Vector3) * 0.5
		if absf(q.x) < hh.x and absf(q.y) < hh.y and absf(q.z) < hh.z:
			return true
	var s: Array = []
	if p.z <= hz0:
		s = _sec(design["fore"], p.z)
	elif p.z >= hz1:
		s = _sec(design["aft"], p.z)
	else:
		if absf(p.x) < beam and ((p.y > float(design["bottom"]) and p.y < deck_y)
				or (p.y > roof_y and p.y < float(design["top"]))):
			return true
	if not s.is_empty():
		var u: float = absf(p.x) / float(s[0])
		var v: float = absf(p.y - float(s[2])) / float(s[1])
		if u < 1.0 and v < 1.0 and pow(u, POWER) + pow(v, POWER) < 1.0:
			return true
	for b in design["blocks"]:
		var d: Vector3 = (p - (b[0] as Vector3)).abs()
		var h: Vector3 = (b[1] as Vector3) * 0.5
		if d.x < h.x and d.y < h.y and d.z < h.z:
			return true
	for lf in _leaves:
		var q: Vector3 = (lf as Transform3D).affine_inverse() * p
		var lf_sz: Vector3 = _leaf()
		if absf(q.x) < lf_sz.x * 0.5 and q.y > 0.0 and q.y < lf_sz.y and q.z > 0.0 and q.z < lf_sz.z:
			return true
	return false

## Over the hangar deck, in her frame (x and z only).
func over_deck(p: Vector3) -> bool:
	if not (absf(p.x) < beam - 2.0 and p.z > hz0 + 2.0 and p.z < hz1 - 2.0):
		return false
	# not where a ship is parked
	for pk in _parked:
		var q: Vector3 = (pk[2] as Basis).inverse() * (p - (pk[0] as Vector3))
		var hh: Vector3 = (pk[1] as Vector3) * 0.5
		if absf(q.x) < hh.x and absf(q.z) < hh.z:
			return false
	return true

## A door leaf: how thick, how tall, how long.
func _leaf() -> Vector3:
	return Vector3(4.0 * float(design["k"]), roof_y - deck_y, (hz1 - hz0) * 0.5)

# ----------------------------------------------------------------- where
func _physics_process(_delta: float) -> void:
	_place()

func _place() -> void:
	var ship: Starship = Starship.live
	var b := Basis(Sim.planet_to_world_dir(turn.x), Sim.planet_to_world_dir(turn.y),
		Sim.planet_to_world_dir(turn.z)).orthonormalized()
	var framed: bool = Sim.space_frame and is_instance_valid(ship) and ship.away == away_tag
	if framed:
		# out with the ship, where she is from it, worked out in doubles
		var s: PackedFloat64Array = ship._s
		var rel := Vector3(at[0] - s[0], at[1] - s[1], at[2] - s[2])
		visible = rel.length() < 90_000.0 + reach
		global_transform = Transform3D(b, Sim.SPACE_AT + Sim.planet_to_world_dir(rel))
	elif away_tag != "":
		# out by the sun: nowhere anybody at home can see
		visible = false
	else:
		visible = not Sim.space_frame
		global_transform = Transform3D(b, Sim.space_to_world(Vector3(at[0], at[1], at[2])))
	if framed != _framed:
		_framed = framed
		reset_physics_interpolation()

# ----------------------------------------------------------------- drawn
func _build() -> void:
	var d: Dictionary = design
	var k: float = float(d["k"])
	var fore: Array = d["fore"]
	var aft: Array = d["aft"]
	var bottom: float = float(d["bottom"])
	var top: float = float(d["top"])
	var paint := MeshKit.panelled(Color(0.40, 0.42, 0.45), 0.6, 0.45, 14.0 * k)
	var dark := MeshKit.panelled(Color(0.16, 0.17, 0.19), 0.7, 0.4, 6.0 * k)
	var deck_m := MeshKit.panelled(Color(0.24, 0.25, 0.27), 0.85, 0.2, 10.0 * k)
	var glow := MeshKit.mat(Color(0.5, 0.8, 1.0), 0.3, 0.0, Color(1.2, 2.2, 3.6))
	var amber := MeshKit.mat(Color(1.0, 0.75, 0.35), 0.3, 0.0, Color(3.0, 2.0, 0.8))
	var hull := MeshKit.begin()
	for list in [fore, aft]:
		var rings: Array = []
		for sc in list:
			rings.append(MeshKit.ring(float(sc[1]), float(sc[2]), float(sc[3]), float(sc[0]), POWER, 24))
		MeshKit.loft(hull, rings, Vector3(0, 0, (float(list[0][0]) + float(list[-1][0])) * 0.5))
	# the frame over and under the hangar
	var span: float = hz1 - hz0
	var zc: float = (hz0 + hz1) * 0.5
	MeshKit.box(hull, Vector3(beam * 2.0, deck_y - bottom, span), Vector3(0, (bottom + deck_y) * 0.5, zc))
	MeshKit.box(hull, Vector3(beam * 2.0, top - roof_y, span), Vector3(0, (roof_y + top) * 0.5, zc))
	for b in d["blocks"]:
		MeshKit.box(hull, b[1], b[0])
	add_child(MeshKit.mi(MeshKit.finish(hull, paint), "Hull"))
	# engines, greebles, the rows of lit ports down her flanks
	var dk := MeshKit.begin()
	var gl := MeshKit.begin()
	var am := MeshKit.begin()
	var stern: float = float(d["stern"])
	for e in d["engines"]:
		var c := Vector3(float(e[0]), float(e[1]), 0)
		var r: float = float(e[2])
		MeshKit.cone(dk, r, r * 1.23, stern, stern + r * 1.9, c, 24, false)
		MeshKit.cone_in(dk, r * 0.92, r * 1.15, stern, stern + r * 1.9, c, 24)
		MeshKit.cone(gl, r * 0.92, r * 0.92, stern + r * 0.15, stern + r * 0.19, c, 24)
	var z0: float = float(fore[1][0])
	var z1: float = float(aft[-1][0]) - 40.0 * k
	var step: float = 80.0 * k
	var z: float = z0
	var n := 0
	while z < z1:
		n += 1
		z += step
		if z > hz0 - 10.0 * k and z < hz1 + 10.0 * k:
			continue
		var sec: Array = _sec(fore if z < hz0 else aft, z)
		if sec.is_empty():
			continue
		var hw: float = float(sec[0])
		MeshKit.box(dk, Vector3(30.0, 6.0, 24.0) * k, Vector3((-0.43 if n % 2 == 0 else 0.43) * hw,
			float(sec[1]) * 0.98 + 3.0 * k, z))
		for sx in [-1.0, 1.0]:
			# a row of ports, and on a ship this size three of them
			for row in ([0.25] if k < 2.0 else [-0.35, 0.05, 0.45]):
				MeshKit.box(gl, Vector3(0.6 * k, 2.0 * k, 50.0 * k), Vector3(sx * (hw + 0.4 * k),
					float(row) * float(sec[1]), z))
	if k < 2.0:
		MeshKit.box(am, Vector3(52.0, 4.0, 1.0), Vector3(0, 165.0, 249.6))
		MeshKit.box(dk, Vector3(3.0, 60.0, 3.0), Vector3(0, 210.0, 300.0))
	else:
		# the command tower's windows, and its masts
		for b in d["blocks"]:
			var bc: Vector3 = b[0]
			var bs: Vector3 = b[1]
			if bc.y > 0.0:
				MeshKit.box(am, Vector3(bs.x * 0.8, 3.0 * k, 1.0 * k), bc + Vector3(0, bs.y * 0.25, -bs.z * 0.5 - 0.5 * k))
		MeshKit.box(dk, Vector3(3.0, 60.0, 3.0) * k, Vector3(0, 1150.0, 3350.0))
	add_child(MeshKit.mi(MeshKit.finish(dk, dark), "Fittings"))
	# the hangar: its deck, the pads marked on it, lamps along the roof
	var dm := MeshKit.begin()
	MeshKit.box(dm, Vector3(beam * 2.0, 0.4 * k, span - 0.4), Vector3(0, deck_y + 0.2 * k, zc))
	add_child(MeshKit.mi(MeshKit.finish(dm, deck_m), "Deck"))
	var pw: float = 60.0 * k if k < 2.0 else 140.0 * 3.0
	for pz in d["pads"]:
		for e in [[Vector3(pw * 2.0, 0.1, 2.0 * k), Vector3(0, 0, -pw * 0.75)],
				[Vector3(pw * 2.0, 0.1, 2.0 * k), Vector3(0, 0, pw * 0.75)],
				[Vector3(2.0 * k, 0.1, pw * 1.53), Vector3(-pw, 0, 0)], [Vector3(2.0 * k, 0.1, pw * 1.53), Vector3(pw, 0, 0)]]:
			MeshKit.box(am, e[0], (e[1] as Vector3) + Vector3(0, deck_y + 0.45 * k, float(pz)))
		# a line in from each mouth to the pad
		for sx in [-1.0, 1.0]:
			MeshKit.box(gl, Vector3(beam - pw - 10.0, 0.1, 1.0 * k), Vector3(sx * (beam + pw) * 0.5,
				deck_y + 0.45 * k, float(pz)))
	var lamps: int = 7 if k < 2.0 else 30
	for li in lamps:
		var lz: float = hz0 + span * (float(li) + 0.5) / float(lamps)
		MeshKit.box(gl, Vector3(beam * 1.8, 0.4 * k, 2.0 * k), Vector3(0, roof_y - 0.3 * k, lz))
	# lit edges round each mouth
	for sx in [-1.0, 1.0]:
		MeshKit.box(am, Vector3(1.0, 1.5, 1.0) * k + Vector3(0, 0, span - k), Vector3(sx * (beam + 0.3 * k), deck_y + 0.8 * k, zc))
		MeshKit.box(am, Vector3(1.0, 1.5, 1.0) * k + Vector3(0, 0, span - k), Vector3(sx * (beam + 0.3 * k), roof_y - 0.8 * k, zc))
	add_child(MeshKit.mi(MeshKit.finish(gl, glow), "Glow"))
	add_child(MeshKit.mi(MeshKit.finish(am, amber), "Lamps"))
	for pz in d["pads"]:
		var om := OmniLight3D.new()
		om.position = Vector3(0, roof_y - 12.0 * k, float(pz))
		om.omni_range = (230.0 if k < 2.0 else 1400.0)
		om.light_energy = 3.0
		om.light_color = Color(0.85, 0.9, 1.0)
		om.shadow_enabled = false
		add_child(om)
	# the screen that keeps the air in, across each mouth
	var scr := StandardMaterial3D.new()
	scr.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	scr.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	scr.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	scr.cull_mode = BaseMaterial3D.CULL_DISABLED
	scr.albedo_color = Color(0.3, 0.6, 1.0, 0.05)
	var sm := MeshKit.begin()
	for sx in [-1.0, 1.0]:
		MeshKit.quad_n(sm, Vector3(sx * beam, deck_y, hz0), Vector3(sx * beam, deck_y, hz1),
			Vector3(sx * beam, roof_y, hz1), Vector3(sx * beam, roof_y, hz0), Vector3(sx, 0, 0))
	var screen: MeshInstance3D = MeshKit.mi(MeshKit.finish(sm, scr), "Screen")
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)
	# the doors: a leaf hinged at each end of each mouth, swung out
	var leaf: Vector3 = _leaf()
	var lm := MeshKit.begin()
	MeshKit.box(lm, leaf, Vector3(0, leaf.y * 0.5, leaf.z * 0.5))
	for fk in 5:
		MeshKit.box(lm, Vector3(leaf.x + 1.0 * k, 3.0 * k, leaf.z - 6.0 * k),
			Vector3(0, leaf.y * (0.11 + float(fk) * 0.19), leaf.z * 0.5))
	var leaf_mesh: ArrayMesh = MeshKit.finish(lm, dark)
	_leaves = []
	for sx in [-1.0, 1.0]:
		for end in [0, 1]:
			var hz: float = hz0 if end == 0 else hz1
			# the fore leaf lies aft along the mouth when shut, the aft one
			# forward; both swing out
			var shut := Basis() if end == 0 else Basis(Vector3.UP, PI)
			var swing: float = LEAF_OPEN * sx * (1.0 if end == 0 else -1.0)
			var xf := Transform3D(Basis(Vector3.UP, swing) * shut, Vector3(sx * (beam + 2.0 * k), deck_y, hz))
			_leaves.append(xf)
			var mi: MeshInstance3D = MeshKit.mi(leaf_mesh, "Door")
			mi.transform = xf
			add_child(mi)
	# starships parked in her: a hull each, ramp down, and a box for each
	# that a ship coming in meets
	_parked = []
	if not (d["parked"] as Array).is_empty():
		var ship_paint := MeshKit.panelled(Color(0.74, 0.76, 0.79), 0.42, 0.35, 3.2)
		for pk in d["parked"]:
			var pos: Vector3 = pk[0]
			var yaw: float = pk[1]
			var parts: Dictionary = StarshipHull.build(ship_paint)
			var hull_n: Node3D = parts["root"]
			hull_n.name = "Parked"
			var b2 := Basis(Vector3.UP, yaw)
			hull_n.transform = Transform3D(b2, pos + Vector3(0, PARKED_BELOW, 0))
			add_child(hull_n)
			_parked.append([pos + Vector3(0, PARKED_BELOW, 0) + b2 * PARKED_BOX_AT, PARKED_BOX, b2])

## A starship's cargo deck over its feet, and the box round one parked.
const PARKED_BELOW := 6.25
const PARKED_BOX := Vector3(100.0, 26.0, 172.0)
const PARKED_BOX_AT := Vector3(0.0, 4.0, -5.0)
