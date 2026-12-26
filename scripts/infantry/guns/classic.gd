extends RefCounted
## The older weapons, as `GunModel.build` draws them: the bolt-action rifles
## of the world wars, what was carried in Vietnam, the Cold War's battle
## rifles and machine guns, and a bow. One file, by id: most are a wooden
## stock, a receiver and a barrel, and differ in the proportions.
## Weapon space and the parts kit are `GunModel`'s.

## Where the knob of a turn-bolt sits, turned down: the sniper's, so the hand
## that works it (`Pilot._bolt_knob`) finds it on these too.
const BOLT_KNOB := Vector3(0.064, -0.004, 0.091)

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	match String(g["id"]):
		"mosin":
			_bolt_rifle(k, g, false)
		"enfield":
			_bolt_rifle(k, g, true)
		"m14":
			_wood_auto(k, g, "m14")
		"svd":
			_wood_auto(k, g, "svd")
		"fal":
			_battle(k, g, "fal")
		"g3":
			_battle(k, g, "g3")
		"m16a1":
			_m16a1(k, g)
		"ak47", "rpk":
			k.mats["furn"] = MeshKit.mat(GunModel.WOOD, 0.62, 0.02)
			(GunModel.MODELS["ak"] as GDScript).call("build", k, g)
			k.mats["mag"] = MeshKit.mat(Color(0.20, 0.18, 0.15), 0.55, 0.4)
		"uzi":
			_uzi(k, g)
		"m60":
			_m60(k, g)
		"m79":
			_m79(k, g)
		"bow":
			_bow(k, g)

# --------------------------------------------------------------- the stocks
## A one-piece wooden stock in the old way: from the butt, through a wrist the
## hand closes round, under the receiver and out along the barrel to `fore`.
## `drop` is how far the butt falls below the line of the bore.
static func _wood_stock(st: SurfaceTool, b: float, fore: float, drop: float, hw := 0.021,
		well := false) -> void:
	var cut: Array = []
	if well:
		# the magazine well, down through the wood, and the wood either side
		var za: float = GunModel.PORT_Z.x - 0.002
		var zb: float = GunModel.PORT_Z.y + 0.002
		cut = [za, -0.007, za, -0.045, zb, -0.045, zb, -0.007]
		for sx in [-1.0, 1.0]:
			GunModel.slab(st, GunModel._p([za, -0.045, zb, -0.045, zb, -0.007, za, -0.007]),
				(hw - 0.0100) * 0.5, sx * (hw + 0.0100) * 0.5)
	GunModel.slab(st, GunModel._p([fore, -0.004] + cut + [0.090, -0.008, 0.120, -0.016, b, -0.010 - drop * 0.3,
		b, -0.125 - drop, b - 0.03, -0.128 - drop, 0.13, -0.080, 0.075, -0.098,
		0.045, -0.104, 0.025, -0.070, -0.050, -0.050, fore + 0.02, -0.030, fore, -0.024]), hw)
	# the butt plate
	GunModel.blk(st, Vector3(hw * 2.0 + 0.002, 0.118, 0.006), Vector3(0, -0.068 - drop * 0.65, b + 0.002))

## A turn-bolt in its own part: lifted, drawn back and pushed home with every
## round (`Pilot._bolt_worked`), the handle out to the right. `bent`: turned
## down along the stock (the Enfield's), not straight out (the Mosin's).
static func _turn_bolt(k: GunModel.Kit, bent: bool) -> void:
	var bt := k.at("bolt")
	k.pivots["bolt"] = Vector3(0, 0.004, 0)
	k.mats["bolt"] = MeshKit.mat(Color(0.56, 0.56, 0.58), 0.30, 0.75)
	GunModel.tube(bt, 0.0110, 0.0110, 0.083, -0.088, Vector3(0, 0.004, 0), 12)
	# the extractor down the side of it, and the cocking piece at the back
	GunModel.blk(bt, Vector3(0.003, 0.005, 0.060), Vector3(0.0105, 0.008, -0.056))
	GunModel.tube(bt, 0.0125, 0.0115, 0.128, 0.083, Vector3(0, 0.004, 0), 12)
	GunModel.blk(bt, Vector3(0.050, 0.008, 0.009), Vector3(0.036, 0.002 if not bent else -0.002, 0.091))
	GunModel.blk(bt, Vector3(0.017, 0.017, 0.017), BOLT_KNOB)

static func _bolt_rifle(k: GunModel.Kit, g: Dictionary, enfield: bool) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.WOOD.darkened(0.08 if enfield else 0.0), 0.6, 0.02)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	var b: float = 0.09 + float(g["stock"])
	# the round receiver, and the magazine in the stock under it: five rounds
	# loaded down from the top off a clip (the Mosin's), or a box of ten
	# hanging under the stock (the Enfield's)
	GunModel.bolt_receiver(m, 0.017, Vector2(0.0, 128.0), true)
	_turn_bolt(k, enfield)
	var fore: float = -ln + (0.10 if enfield else 0.12)
	_wood_stock(f, b, fore, 0.010 if enfield else 0.018, 0.021, true)
	if enfield:
		# the wood runs out nearly to the muzzle, with a handguard over the top
		GunModel.slab(f, GunModel._p([-0.13, 0.010, fore + 0.02, 0.010, fore + 0.02, 0.024, -0.13, 0.026]), 0.015)
		GunModel.blk(m, Vector3(0.030, 0.050, 0.060), Vector3(0, -0.070, -0.085))
	else:
		GunModel.blk(m, Vector3(0.028, 0.034, 0.075), Vector3(0, -0.052, -0.070))
	GunModel.trigger_guard(m, -0.062)
	# the barrel bands, and the barrel out of the end of the wood
	for z in [-0.30, fore + 0.03]:
		GunModel.tube(m, 0.022, 0.022, float(z) + 0.012, float(z) - 0.012, Vector3(0, -0.008, 0), 10)
	GunModel.tube(m, 0.0105, 0.0095, -0.13, -ln - 0.01, Vector3(0, 0.004, 0), 8)
	# the front post in its hood, and the long-range leaf at the back
	var fz: float = -ln + 0.02
	GunModel.blk(m, Vector3(0.004, 0.022, 0.006), Vector3(0, 0.022, fz))
	GunModel.tube(m, 0.013, 0.013, fz + 0.012, fz - 0.012, Vector3(0, 0.022, 0), 8)
	GunModel.sights(k, g, fz, 0.026)

static func _wood_auto(k: GunModel.Kit, g: Dictionary, which: String) -> void:
	var svd: bool = which == "svd"
	k.mats["furn"] = MeshKit.mat(GunModel.WOOD if not svd else Color(0.40, 0.17, 0.08), 0.6, 0.02)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	var b: float = 0.09 + float(g["stock"])
	GunModel.slab(m, GunModel._p([0.090, -0.040, 0.090, 0.012, 0.070, 0.024, -0.120, 0.024, -0.130, 0.010,
		-0.130, -0.040]), 0.019)
	if svd:
		# the thumbhole: a skeleton stock with a cheek rest on it
		GunModel.slab(f, GunModel._p([0.09, 0.000, b, 0.004, b, -0.125, b - 0.03, -0.128, 0.18, -0.060,
			0.17, -0.040, 0.11, -0.040, 0.10, -0.020]), 0.019)
		GunModel.slab(f, GunModel._p([0.18, 0.000, b - 0.05, 0.030, b - 0.05, 0.004]), 0.020)
		GunModel.pistol_grip(f, 0.9, 0.017)
		GunModel.slab(f, GunModel._p([-0.13, 0.020, -0.36, 0.020, -0.36, -0.032, -0.14, -0.040]), 0.024)
		GunModel.tube(m, 0.010, 0.010, -0.13, -ln + 0.06, Vector3(0, 0.004, 0), 8)
		# the long slotted flash hider
		GunModel.tube(m, 0.0125, 0.0125, -ln + 0.06, -ln - 0.02, Vector3(0, 0.004, 0), 8)
		GunModel.slab(k.at("mag"), GunModel.mag_prof(-0.150, -0.085, -0.040, float(g["mag_len"]) + 0.02, 0.025),
			0.014)
		# the side mount the PSO goes on
		GunModel.blk(m, Vector3(0.010, 0.030, 0.12), Vector3(-0.024, 0.004, -0.02))
	else:
		_wood_stock(f, b, -ln * 0.62, 0.016)
		# the fibreglass handguard over the op rod, and the op rod down the right
		GunModel.slab(f, GunModel._p([-0.13, 0.010, -ln * 0.60, 0.010, -ln * 0.60, 0.026, -0.13, 0.028]), 0.016)
		GunModel.blk(m, Vector3(0.006, 0.010, ln * 0.45), Vector3(0.020, -0.010, -0.13 - ln * 0.22))
		GunModel.tube(m, 0.0105, 0.0105, -0.13, -ln + 0.05, Vector3(0, 0.004, 0), 8)
		# the gas cylinder under the barrel, and the flash suppressor's prongs
		GunModel.tube(m, 0.009, 0.009, -ln * 0.62, -ln + 0.08, Vector3(0, -0.018, 0), 8)
		GunModel.tube(m, 0.0135, 0.0120, -ln + 0.05, -ln - 0.02, Vector3(0, 0.004, 0), 8)
		GunModel.box_mag(k.at("mag"), "m14", -0.136, -0.034, -0.040, float(g["mag_len"]) + 0.03, 0.0125)
	GunModel.trigger_guard(m, -0.052)
	GunModel.sights(k, g, -ln + 0.03, 0.026)

## The FAL and the G3: black furniture, a pistol grip, a straight magazine.
static func _battle(k: GunModel.Kit, g: Dictionary, which: String) -> void:
	var fal: bool = which == "fal"
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var b: float = 0.09 + float(g["stock"])
	if fal:
		GunModel.slab(d, GunModel._p([0.095, -0.044, 0.095, 0.020, 0.080, 0.030, -0.115, 0.030, -0.125, 0.016,
			-0.125, -0.044]), 0.020)
		# the carrying handle folded down on the left
		GunModel.blk(m, Vector3(0.006, 0.012, 0.09), Vector3(-0.024, 0.010, -0.06))
	else:
		# the G3's stamped receiver: tall, with the cocking tube over the barrel
		GunModel.slab(d, GunModel._p([0.095, -0.046, 0.095, 0.022, -0.120, 0.022, -0.120, -0.046]), 0.020)
		GunModel.tube(m, 0.011, 0.011, -0.12, -ln * 0.66, Vector3(0, 0.028, 0), 8)
	GunModel.pistol_grip(f, 0.8, 0.017)
	GunModel.trigger_guard(m, -0.052)
	GunModel.slab(f, GunModel._p([0.095, 0.016, b, 0.010, b, -0.110, b - 0.03, -0.112, 0.15, -0.050,
		0.095, -0.040]), 0.020)
	GunModel.blk(m, Vector3(0.040, 0.118, 0.010), Vector3(0, -0.050, b - 0.003))
	var hg: float = -ln * (0.55 if fal else 0.60)
	if fal:
		GunModel.slab(f, GunModel._p([-0.125, 0.018, hg, 0.016, hg, -0.026, -0.125, -0.034]), 0.024)
	else:
		# ribbed, flaring out toward the front
		GunModel.slab(f, GunModel._p([-0.12, 0.014, hg, 0.020, hg, -0.034, -0.12, -0.030]), 0.025)
	GunModel.tube(m, 0.0105, 0.0105, hg, -ln + 0.04, Vector3(0, 0.004, 0), 8)
	GunModel.tube(m, 0.0135, 0.0135, -ln + 0.04, -ln - 0.02, Vector3(0, 0.004, 0), 8)
	var fz: float = -ln + 0.07
	GunModel.slab(m, GunModel._p([fz + 0.015, -0.010, fz - 0.015, -0.010, fz - 0.010, 0.040, fz + 0.004, 0.040]),
		0.010)
	GunModel.box_mag(k.at("mag"), which, -0.130, -0.040, -0.044, float(g["mag_len"]) + 0.025, 0.0125)
	GunModel.sights(k, g, fz, 0.034)

static func _m16a1(k: GunModel.Kit, g: Dictionary) -> void:
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var b: float = 0.09 + float(g["stock"])
	GunModel.slab(d, GunModel._p([0.095, -0.016, 0.095, 0.030, -0.11, 0.030, -0.11, -0.016]), 0.021)
	GunModel.slab(d, GunModel._p([0.085, -0.016, -0.108, -0.016, -0.108, -0.064, -0.046, -0.064,
		-0.036, -0.050, 0.060, -0.050, 0.085, -0.030]), 0.022)
	# the carrying handle, with the rear sight in the back of it
	GunModel.slab(m, GunModel._p([0.085, 0.030, 0.085, 0.072, 0.060, 0.076, -0.080, 0.076, -0.095, 0.060,
		-0.095, 0.030, -0.075, 0.030, -0.075, 0.060, 0.050, 0.060, 0.060, 0.030]), 0.009)
	GunModel.pistol_grip(f)
	GunModel.trigger_guard(m)
	# the fixed stock, straight back from the receiver
	GunModel.slab(f, GunModel._p([0.09, 0.024, b, 0.020, b, -0.098, b - 0.03, -0.098, 0.13, -0.044,
		0.09, -0.030]), 0.021)
	GunModel.blk(m, Vector3(0.044, 0.120, 0.010), Vector3(0, -0.038, b - 0.003))
	# the triangular handguard, the A-frame front sight, the three-prong hider
	var hg: float = -0.11 - ln * 0.36
	GunModel.tube(f, 0.026, 0.020, -0.11, hg, Vector3(0, 0.002, 0), 6)
	GunModel.tube(m, 0.0095, 0.0095, hg, -ln + 0.04, Vector3(0, 0.004, 0), 8)
	var fsb: float = hg - 0.03
	GunModel.slab(m, GunModel._p([fsb + 0.018, -0.012, fsb - 0.018, -0.012, fsb - 0.006, 0.070,
		fsb + 0.006, 0.070]), 0.010)
	GunModel.tube(m, 0.0105, 0.0105, -ln + 0.04, -ln - 0.02, Vector3(0, 0.004, 0), 6)
	# the straight twenty-round magazine
	GunModel.slab(k.at("mag"), GunModel.mag_prof(-0.103, -0.049, -0.03, float(g["mag_len"]) + 0.03, 0.006), 0.013)
	GunModel.sights(k, g, fsb, 0.070)

static func _uzi(k: GunModel.Kit, g: Dictionary) -> void:
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	var b: float = 0.09 + float(g["stock"])
	# a stamped box, the bolt telescoped over the barrel inside it
	GunModel.slab(m, GunModel._p([0.10, -0.040, 0.10, 0.026, -ln + 0.06, 0.026, -ln + 0.06, -0.040]), 0.021)
	GunModel.tube(m, 0.0105, 0.0105, -ln + 0.06, -ln - 0.01, Vector3(0, 0.004, 0), 8)
	# the magazine up through the grip
	GunModel.slab(f, GunModel._p([0.012, -0.040, 0.058, -0.040, 0.066, -0.150, 0.020, -0.150]), 0.018)
	GunModel.slab(k.at("mag"), GunModel.mag_prof(0.018, 0.050, -0.040, float(g["mag_len"]) + 0.03, -0.004),
		0.012)
	GunModel.trigger_guard(m, -0.044)
	# the folding stock, out straight
	GunModel.slab(m, GunModel._p([0.10, -0.008, b, -0.020, b, -0.090, b - 0.012, -0.090, b - 0.012, -0.030,
		0.10, -0.022]), 0.016)
	GunModel.sights(k, g, -ln + 0.07, 0.028)

static func _m60(k: GunModel.Kit, g: Dictionary) -> void:
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var b: float = 0.09 + float(g["stock"])
	GunModel.slab(d, GunModel._p([0.10, -0.048, 0.10, 0.034, -0.16, 0.034, -0.17, 0.010, -0.17, -0.048]), 0.026)
	# the feed cover, and the belt box hanging on the left
	GunModel.blk(m, Vector3(0.050, 0.010, 0.13), Vector3(0, 0.040, -0.04))
	GunModel.blk(m, Vector3(0.070, 0.100, 0.11), Vector3(-0.055, -0.080, -0.06))
	GunModel.pistol_grip(f, 0.8, 0.018)
	GunModel.trigger_guard(m, -0.056)
	GunModel.slab(f, GunModel._p([0.10, 0.020, b, 0.010, b, -0.110, b - 0.03, -0.112, 0.16, -0.060,
		0.10, -0.044]), 0.022)
	# the fore-end round the gas cylinder, the barrel, its carrying handle
	GunModel.tube(f, 0.026, 0.026, -0.17, -0.38, Vector3(0, -0.008, 0), 8)
	GunModel.tube(m, 0.0125, 0.0125, -0.17, -ln + 0.03, Vector3(0, 0.004, 0), 8)
	GunModel.slab(m, GunModel._p([-0.42, 0.012, -0.42, 0.060, -0.50, 0.060, -0.50, 0.012, -0.49, 0.012,
		-0.49, 0.052, -0.43, 0.052, -0.43, 0.012]), 0.006)
	GunModel.tube(m, 0.0155, 0.0155, -ln + 0.03, -ln - 0.03, Vector3(0, 0.004, 0), 8)
	GunModel.sights(k, g, -ln + 0.05, 0.034)

## The M79: a fat single barrel that breaks open at the front of the
## receiver, a wooden stock, and the ladder sight stood up on top.
static func _m79(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.WOOD, 0.6, 0.02)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	var b: float = 0.09 + float(g["stock"])
	GunModel.slab(m, GunModel._p([0.09, -0.040, 0.09, 0.024, -0.03, 0.030, -0.03, -0.040]), 0.024)
	# the barrel on its hinge under the front of the receiver: it tips down
	# to load (`Pilot._work_break`), and the leaf sight on it goes with it
	var br := k.at("crane")
	k.pivots["crane"] = Vector3(0, -0.030, -0.03)
	# (open from end to end, and the breech in the back of it is what he looks
	# down into to load it: it was a bar, and the grenade went nowhere)
	GunModel.DrumAction.Model.pipe(br, 0.0208, 0.026, -0.03, -ln, Vector3.ZERO, 22, k.at("breech"))
	GunModel.blk(br, Vector3(0.004, 0.014, 0.004), Vector3(0, 0.032, -ln + 0.02))
	_wood_stock(f, b, -0.02, 0.020, 0.024)
	# a short fore-end under the barrel, and on it: it tips with it (it stayed
	# where it was, and the barrel went down through the wood)
	k.mats["fore"] = k.mats["furn"]
	GunModel.slab(k.at("fore"), GunModel._p([-0.04, -0.020, -0.20, -0.020, -0.20, -0.040, -0.05, -0.044]), 0.022)
	GunModel.trigger_guard(m, -0.052)
	# the leaf sight, flipped up
	GunModel.slab(br, GunModel._p([-0.10, 0.026, -0.098, 0.090, -0.108, 0.090, -0.112, 0.026]), 0.010)

## A recurve bow held out on the left: the riser where the left hand closes,
## the limbs swept back toward him, the string drawn to his cheek at the
## origin, and the arrow on the rest along the line of sight.
static func _bow(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(Color(0.30, 0.17, 0.08), 0.55, 0.02)
	k.mats["dark"] = MeshKit.mat(Color(0.10, 0.10, 0.10), 0.5, 0.1)
	var f := k.at("furn")
	var d := k.at("dark")
	var m := k.at("metal")
	var rz: float = -float(g["len"]) + 0.07
	# the riser: thick at the grip, cut away for the arrow above it
	GunModel.slab(f, GunModel._p([rz + 0.03, -0.20, rz + 0.05, -0.08, rz + 0.04, -0.02, rz + 0.01, -0.012,
		rz + 0.01, 0.012, rz + 0.03, 0.03, rz + 0.04, 0.16, rz + 0.02, 0.20, rz - 0.02, 0.20, rz - 0.02, -0.20]),
		0.016)
	# the limbs: out from the riser and swept back toward the archer, then
	# recurved forward at the tips
	var pts: Array = []
	for s in [-1.0, 1.0]:
		var prev := Vector2(rz, 0.19 * s)
		for i in 7:
			var t: float = float(i + 1) / 7.0
			var y: float = (0.19 + 0.48 * t) * s
			var z: float = rz + 0.30 * t * t - (0.06 * smoothstep(0.75, 1.0, t))
			var at := Vector2(z, y)
			var mid: Vector2 = (prev + at) * 0.5
			var ln: float = prev.distance_to(at)
			var tilt: float = atan2(at.x - prev.x, at.y - prev.y)
			var w: float = lerpf(0.020, 0.008, t)
			var c: float = cos(tilt)
			var sn: float = sin(tilt)
			var hl: float = ln * 0.5 + 0.002
			GunModel.slab(d, GunModel._p([mid.x - sn * hl - c * w * 0.5, mid.y - c * hl + sn * w * 0.5,
				mid.x - sn * hl + c * w * 0.5, mid.y - c * hl - sn * w * 0.5,
				mid.x + sn * hl + c * w * 0.5, mid.y + c * hl - sn * w * 0.5,
				mid.x + sn * hl - c * w * 0.5, mid.y + c * hl + sn * w * 0.5]), lerpf(0.016, 0.008, t))
			prev = at
		pts.append(prev)
	# the string: from each tip back to the nock, at the origin
	for tip in pts:
		var tp: Vector2 = tip
		var mid2: Vector2 = tp * 0.5
		var ln2: float = tp.length()
		var a: float = atan2(tp.x, tp.y)
		var c2: float = cos(a)
		var s2: float = sin(a)
		var hl2: float = ln2 * 0.5
		var w2 := 0.0015
		GunModel.slab(m, GunModel._p([mid2.x - s2 * hl2 - c2 * w2, mid2.y - c2 * hl2 + s2 * w2,
			mid2.x - s2 * hl2 + c2 * w2, mid2.y - c2 * hl2 - s2 * w2,
			mid2.x + s2 * hl2 + c2 * w2, mid2.y + c2 * hl2 - s2 * w2,
			mid2.x + s2 * hl2 - c2 * w2, mid2.y + c2 * hl2 + s2 * w2]), 0.0012)
	# the arrow on the string, its head past the riser: in the magazine's
	# part, so it is gone once it is loosed and back when the next is nocked
	var ar := k.at("mag")
	GunModel.tube(ar, 0.0040, 0.0040, 0.010, rz - 0.05, Vector3(0, 0.0, 0), 6)
	GunModel.tube(ar, 0.0075, 0.0005, rz - 0.05, rz - 0.10, Vector3(0, 0.0, 0), 4)
	for fx in [-1.0, 1.0]:
		GunModel.slab(ar, GunModel._p([0.0, 0.0, 0.06, 0.0, 0.05, 0.012 * float(fx)]), 0.0008)
	# no sights: the arrow is what he looks down
