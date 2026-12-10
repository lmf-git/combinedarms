extends RefCounted
## The Barrett M107, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.PARK, 0.7, 0.2)
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	# a big square upper the barrel recoils into, and the lower under it
	GunModel.slab(d, GunModel._p([0.100, -0.014, 0.100, 0.048, -0.300, 0.048, -0.300, -0.014]), 0.031)
	GunModel.rail(m, 0.095, -0.295, 0.048, 0.012)
	GunModel.slab(d, GunModel._p([0.100, -0.014, -0.125, -0.014, -0.125, -0.078, -0.050, -0.078, -0.040, -0.062,
		0.100, -0.062]), 0.030)
	# the fluted barrel, the carrying handle and the bipod folded under it
	GunModel.tube(m, 0.017, 0.017, -0.30, -ln + 0.09, Vector3(0, 0.004, 0), 12)
	GunModel.slab(m, GunModel._p([-0.24, 0.048, -0.24, 0.092, -0.36, 0.092, -0.36, 0.030, -0.345, 0.030,
		-0.345, 0.080, -0.255, 0.080, -0.255, 0.048]), 0.007)
	GunModel.blk(m, Vector3(0.05, 0.020, 0.03), Vector3(0, -0.012, -0.32))
	# the muzzle brake: two chambers, a slab with the sides cut away
	GunModel.slab(m, GunModel._p([-ln + 0.09, -0.022, -ln - 0.02, -0.022, -ln - 0.02, 0.030, -ln + 0.09, 0.030]),
		0.030)
	for zc in [-ln + 0.06, -ln + 0.01]:
		GunModel.blk(m, Vector3(0.064, 0.036, 0.018), Vector3(0, 0.004, zc))
	GunModel.pistol_grip(f, 1.0, 0.019)
	GunModel.trigger_guard(m, -0.07)
	# stock and the rear grip under it
	var b: float = 0.10 + sk
	GunModel.slab(f, GunModel._p([0.100, 0.044, b, 0.050, b, -0.135, b - 0.040, -0.135, b - 0.075, -0.062,
		0.100, -0.062]), 0.028)
	GunModel.slab(f, GunModel._p([b - 0.11, -0.060, b - 0.07, -0.060, b - 0.08, -0.135, b - 0.11, -0.135]), 0.014)
	GunModel.blk(m, Vector3(0.060, 0.19, 0.016), Vector3(0, -0.042, b - 0.006))
	GunModel.slab(k.at("mag"), GunModel.mag_prof(-0.118, -0.046, -0.07, float(g["mag_len"]) + 0.02, 0.0), 0.024)
	GunModel.sights(k, g, -0.36, 0.058)
