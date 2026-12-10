extends RefCounted
## The FN SCAR-H, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.FDE, 0.78, 0.04)
	k.mats["dark"] = MeshKit.mat(GunModel.FDE.darkened(0.08), 0.6, 0.1)
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	# the long upper, rail all the way, and the charging handle on the side
	var fr: float = -0.11 - ln * 0.46
	GunModel.slab(d, GunModel._p([0.095, -0.018, 0.095, 0.032, fr, 0.032, fr, 0.0, fr + 0.03, -0.026,
		-0.11, -0.026, -0.11, -0.018]), 0.024)
	GunModel.rail(m, 0.09, fr, 0.032)
	GunModel.blk(m, Vector3(0.018, 0.012, 0.022), Vector3(-0.032, 0.014, -0.17))
	for side in [-1.0, 1.0]:
		GunModel.blk(m, Vector3(0.006, 0.012, 0.12), Vector3(side * 0.026, 0.0, fr + 0.08))
	GunModel.slab(f, GunModel._p([0.090, -0.018, -0.108, -0.018, -0.108, -0.066, -0.046, -0.066,
		-0.036, -0.052, 0.060, -0.052, 0.088, -0.030]), 0.023)
	GunModel.pistol_grip(f, 1.0, 0.017)
	GunModel.trigger_guard(m)
	# the folding stock: a hinge, a comb and an adjustable cheek
	var b: float = 0.09 + sk
	GunModel.slab(f, GunModel._p([0.090, 0.028, b - 0.03, 0.034, b, 0.030, b, -0.098, b - 0.026, -0.098,
		b - 0.07, -0.042, 0.120, -0.034, 0.090, -0.020]), 0.021)
	GunModel.blk(m, Vector3(0.046, 0.128, 0.012), Vector3(0, -0.034, b - 0.006))
	GunModel.tube(m, 0.010, 0.010, fr, -ln + 0.035, Vector3(0, 0.004, 0), 8)
	GunModel.blk(m, Vector3(0.022, 0.034, 0.024), Vector3(0, 0.006, fr - 0.04))
	GunModel.tube(m, 0.013, 0.013, -ln + 0.035, -ln - 0.02, Vector3(0, 0.004, 0), 8)
	GunModel.slab(k.at("mag"), GunModel.mag_prof(-0.103, -0.050, -0.032, float(g["mag_len"]) + 0.03, 0.006),
		0.014)
	GunModel.sights(k, g, fr - 0.01, 0.042)
