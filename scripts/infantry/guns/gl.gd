extends RefCounted
## The Milkor MGL, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.OD, 0.8, 0.04)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	# a short fat barrel with its frame, and the revolving drum behind it
	GunModel.tube(m, 0.030, 0.030, -ln, -0.13, Vector3(0, 0.004, 0), 12)
	GunModel.tube(m, 0.034, 0.034, -ln - 0.02, -ln + 0.03, Vector3(0, 0.004, 0), 12)
	for i in 6:
		var a: float = TAU * float(i) / 6.0
		GunModel.tube(f, 0.021, 0.021, -0.13, 0.02, Vector3(cos(a) * 0.040, -0.012 + sin(a) * 0.040, 0), 10)
	GunModel.tube(m, 0.012, 0.012, -0.135, 0.025, Vector3(0, -0.012, 0), 8)
	GunModel.blk(m, Vector3(0.020, 0.020, 0.30), Vector3(0, 0.054, -0.12))
	for zc in [-0.14, 0.03]:
		GunModel.blk(m, Vector3(0.016, 0.080, 0.012), Vector3(0, 0.010, zc))
	# grips, the folding stock and the reflex sight
	GunModel.blk(f, Vector3(0.034, 0.095, 0.042), Vector3(0, -0.090, 0.07))
	GunModel.blk(f, Vector3(0.034, 0.080, 0.040), Vector3(0, -0.07, -0.26))
	GunModel.blk(m, Vector3(0.020, 0.024, 0.22), Vector3(0, -0.02, 0.15))
	GunModel.slab(f, GunModel._p([0.22, 0.010, 0.28, 0.010, 0.28, -0.090, 0.24, -0.090]), 0.020)
	for sx in [-1.0, 1.0]:
		GunModel.blk(m, Vector3(0.005, 0.036, 0.04), Vector3(sx * 0.018, float(g["sight"]) - 0.006, -0.05))
	GunModel.blk(m, Vector3(0.041, 0.005, 0.04), Vector3(0, float(g["sight"]) + 0.014, -0.05))
