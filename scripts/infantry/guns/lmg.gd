extends RefCounted
## The M249 SAW, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["mag"] = MeshKit.mat(GunModel.OD, 0.9, 0.0)
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	# the receiver, and the feed cover hinged over the top of it
	GunModel.slab(d, GunModel._p([0.090, -0.052, 0.090, 0.034, -0.172, 0.034, -0.172, -0.052]), 0.030)
	GunModel.slab(m, GunModel._p([0.070, 0.034, -0.125, 0.034, -0.125, 0.046, -0.100, 0.052, 0.050, 0.052,
		0.070, 0.046]), 0.028)
	GunModel.rail(m, 0.04, -0.10, 0.052, 0.010)
	GunModel.blk(m, Vector3(0.014, 0.016, 0.03), Vector3(0.034, 0.010, -0.02))
	# handguard below the barrel, barrel with its heat shield and carrying handle
	GunModel.slab(f, GunModel._p([-0.172, -0.004, -0.335, -0.004, -0.335, -0.034, -0.320, -0.046,
		-0.172, -0.046]), 0.023)
	GunModel.tube(m, 0.011, 0.011, -0.172, -ln + 0.03, Vector3(0, 0.004, 0), 8)
	GunModel.slab(m, GunModel._p([-0.180, 0.016, -0.360, 0.016, -0.360, 0.024, -0.180, 0.024]), 0.012)
	GunModel.slab(m, GunModel._p([-0.180, 0.020, -0.180, 0.070, -0.300, 0.070, -0.300, 0.020, -0.286, 0.020,
		-0.286, 0.058, -0.194, 0.058, -0.194, 0.020]), 0.006)
	# gas block, front post, and the bipod folded forward under the barrel
	GunModel.slab(m, GunModel._p([-0.400, -0.030, -0.430, -0.030, -0.430, 0.020, -0.418, 0.046,
		-0.412, 0.046, -0.400, 0.020]), 0.013)
	GunModel.tube(m, 0.013, 0.013, -ln + 0.03, -ln - 0.02, Vector3(0, 0.004, 0), 8)
	GunModel.pistol_grip(f, 1.0, 0.017)
	GunModel.trigger_guard(m)
	# the skeleton stock
	var b: float = 0.09 + sk
	GunModel.slab(f, GunModel._p([0.090, 0.022, b, 0.026, b, -0.115, b - 0.030, -0.115, 0.120, -0.052,
		0.090, -0.052]), 0.022)
	GunModel.blk(m, Vector3(0.046, 0.142, 0.012), Vector3(0, -0.044, b - 0.006))
	# the box of belt hung under the left side
	var ml: float = float(g["mag_len"])
	GunModel.slab(k.at("mag"), GunModel._p([-0.012, -0.030, -0.112, -0.030, -0.116, -0.034 - ml,
		-0.008, -0.034 - ml]), 0.036, -0.022)
	GunModel.sights(k, g, -0.415, 0.052)
