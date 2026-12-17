extends RefCounted
## The M4 carbine, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	ar(k, g, false)

# --------------------------------------------------------------- AR family
## The M4 and, longer and heavier and in flat dark earth, the M110.
static func ar(k: GunModel.Kit, g: Dictionary, heavy: bool) -> void:
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	var hw: float = 0.024 if heavy else 0.021
	# upper: flat top, ejection port side, forward assist
	GunModel.slab(d, GunModel._p([0.095, -0.016, 0.095, 0.030, -0.11, 0.030, -0.11, -0.016]), hw)
	GunModel.rail(m, 0.09, -0.11, 0.030)
	GunModel.blk(m, Vector3(0.032, 0.008, 0.02), Vector3(0, 0.026, 0.102))
	GunModel.blk(m, Vector3(0.012, 0.014, 0.028), Vector3(hw + 0.004, 0.016, 0.058))
	GunModel.blk(m, Vector3(0.004, 0.016, 0.05), Vector3(hw + 0.001, 0.006, -0.03))
	# lower, magazine well and grip
	# (the M110's well is longer, for a 7.62 cartridge)
	var well: float = -0.141 if heavy else -0.108
	GunModel.slab(d, GunModel._p([0.085, -0.016, well, -0.016, well, -0.064, -0.046, -0.064,
		-0.036, -0.050, 0.060, -0.050, 0.085, -0.030]), hw + 0.001)
	GunModel.pistol_grip(f)
	GunModel.trigger_guard(m)
	# buffer tube and stock
	var b: float = 0.09 + sk
	GunModel.tube(m, 0.0155, 0.0155, 0.085, b - 0.02, Vector3(0, 0.002, 0), 10)
	if heavy:
		GunModel.slab(f, GunModel._p([0.10, 0.026, b, 0.032, b, -0.105, b - 0.035, -0.105,
			b - 0.08, -0.06, 0.12, -0.040, 0.10, -0.030]), 0.021)
	else:
		GunModel.slab(f, GunModel._p([b - 0.135, 0.024, b, 0.028, b, -0.092, b - 0.024, -0.092,
			b - 0.135, -0.026]), 0.020)
	GunModel.blk(m, Vector3(0.044, 0.124, 0.012), Vector3(0, -0.032, b - 0.006))
	# handguard, rail on it, barrel and what is on the end
	var hg_end: float = -0.11 - ln * (0.62 if heavy else 0.47)
	GunModel.tube(f, 0.027, 0.027, -0.11, hg_end, Vector3(0, 0.002, 0), 8)
	GunModel.rail(m, -0.112, hg_end, 0.030)
	GunModel.tube(m, 0.011 if heavy else 0.0095, 0.0095, hg_end, -ln + 0.035, Vector3(0, 0.004, 0), 8)
	var fsb: float = hg_end - 0.025
	if not heavy:
		# the A-frame front sight base: gas block and post in one
		GunModel.slab(m, GunModel._p([fsb + 0.018, -0.012, fsb - 0.018, -0.012, fsb - 0.006, 0.030,
			fsb + 0.006, 0.030]), 0.011)
	GunModel.tube(m, 0.012, 0.012, -ln + 0.035, -ln - 0.02, Vector3(0, 0.004, 0), 8)
	if heavy:
		GunModel.box_mag(k.at("mag"), "dmr", -0.136, -0.030, -0.064, float(g["mag_len"]) + 0.03, 0.0125)
	else:
		GunModel.slab(k.at("mag"), GunModel.mag_prof(-0.103, -0.049, -0.03, float(g["mag_len"]) + 0.03, 0.026), 0.013)
	GunModel.sights(k, g, fsb if not heavy else -ln + 0.06, 0.040)
