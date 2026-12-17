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
	# (its well as long as a .50 cartridge: fifteen centimetres)
	GunModel.slab(d, GunModel._p([0.100, -0.014, -0.212, -0.014, -0.212, -0.078, -0.042, -0.078, -0.036, -0.062,
		0.100, -0.062]), 0.030)
	# the fluted barrel, the carrying handle and the bipod folded under it
	# -- the barrel goes back into the upper with each shot (`Pilot._work_action`)
	var rc := k.at("recoil")
	GunModel.tube(rc, 0.017, 0.017, -0.24, -ln + 0.09, Vector3(0, 0.004, 0), 12)
	GunModel.tube(m, 0.024, 0.024, -0.298, -0.325, Vector3(0, 0.004, 0), 12)
	GunModel.slab(m, GunModel._p([-0.24, 0.048, -0.24, 0.092, -0.36, 0.092, -0.36, 0.030, -0.345, 0.030,
		-0.345, 0.080, -0.255, 0.080, -0.255, 0.048]), 0.007)
	GunModel.blk(m, Vector3(0.05, 0.020, 0.03), Vector3(0, -0.012, -0.32))
	# the muzzle brake: a plate over and one under, and three baffles swept
	# back between them, open at the sides -- two chambers the gas goes out of
	# to left and right (`Effects.brake_vent`). On the barrel, so it goes back
	# with it.
	var z0: float = -ln + 0.09
	for y in [-0.018, 0.026]:
		GunModel.slab(rc, GunModel._p([z0, y - 0.0025, -ln - 0.02, y - 0.0025, -ln - 0.02, y + 0.0025,
			z0, y + 0.0025]), 0.031)
	GunModel.tube(rc, 0.017, 0.024, z0 + 0.02, z0, Vector3(0, 0.004, 0), 12)
	GunModel.tube(rc, 0.0095, 0.0095, z0, -ln - 0.02, Vector3(0, 0.004, 0), 10)
	for zc in [z0 - 0.005, -ln + 0.036, -ln - 0.015]:
		GunModel.blk(rc, Vector3(0.026, 0.040, 0.010), Vector3(0, 0.004, zc))
		for sx in [-1.0, 1.0]:
			GunModel.blk(rc, Vector3(0.011, 0.040, 0.010), Vector3(sx * 0.0170, 0.004, zc + 0.006))
			GunModel.blk(rc, Vector3(0.011, 0.040, 0.010), Vector3(sx * 0.0265, 0.004, zc + 0.014))
	GunModel.pistol_grip(f, 1.0, 0.019)
	GunModel.trigger_guard(m, -0.07)
	# stock and the rear grip under it
	var b: float = 0.10 + sk
	GunModel.slab(f, GunModel._p([0.100, 0.044, b, 0.050, b, -0.135, b - 0.040, -0.135, b - 0.075, -0.062,
		0.100, -0.062]), 0.028)
	GunModel.slab(f, GunModel._p([b - 0.11, -0.060, b - 0.07, -0.060, b - 0.08, -0.135, b - 0.11, -0.135]), 0.014)
	GunModel.blk(m, Vector3(0.060, 0.19, 0.016), Vector3(0, -0.042, b - 0.006))
	GunModel.box_mag(k.at("mag"), "fifty", -0.206, -0.060, -0.078, float(g["mag_len"]) + 0.030, 0.0205)
	GunModel.sights(k, g, -0.275, 0.058)
