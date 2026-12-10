extends RefCounted
## The AK-74M, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["dark"] = MeshKit.mat(Color(0.13, 0.13, 0.135), 0.5, 0.5)
	k.mats["mag"] = MeshKit.mat(GunModel.PLUM, 0.7, 0.02)
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	# receiver: a stamped box with the dust cover rounded over the top of it
	GunModel.slab(d, GunModel._p([0.100, -0.046, 0.100, 0.008, 0.086, 0.024, 0.040, 0.030, -0.085, 0.030,
		-0.120, 0.022, -0.120, -0.046]), 0.019)
	# the long safety lever down the right side, and the rear sight block
	GunModel.blk(m, Vector3(0.004, 0.010, 0.095), Vector3(0.021, -0.004, 0.028))
	GunModel.slab(d, GunModel._p([-0.120, 0.004, -0.160, 0.004, -0.160, 0.028, -0.120, 0.036]), 0.016)
	GunModel.blk(m, Vector3(0.016, 0.010, 0.08), Vector3(0, 0.036, -0.155))
	# gas tube and the upper handguard over it, the lower handguard round the barrel
	GunModel.tube(f, 0.013, 0.013, -0.165, -0.33, Vector3(0, 0.026, 0), 8)
	GunModel.slab(f, GunModel._p([-0.150, 0.012, -0.335, 0.012, -0.335, -0.016, -0.310, -0.034,
		-0.165, -0.034, -0.150, -0.022]), 0.024)
	GunModel.slab(m, GunModel._p([-0.335, -0.012, -0.365, -0.012, -0.365, 0.042, -0.335, 0.042]), 0.013)
	GunModel.tube(m, 0.0085, 0.0085, -0.335, -ln + 0.045, Vector3(0, 0.004, 0), 8)
	# the front sight: a block with ears round the post
	var fz: float = -ln + 0.06
	GunModel.slab(m, GunModel._p([fz + 0.015, -0.010, fz - 0.015, -0.010, fz - 0.012, 0.012, fz - 0.004, 0.044,
		fz + 0.004, 0.044, fz + 0.012, 0.012]), 0.012)
	# the AK-74's muzzle brake: a fat can with the end cut square
	GunModel.tube(m, 0.0125, 0.0125, -ln + 0.045, -ln - 0.02, Vector3(0, 0.004, 0), 10)
	GunModel.tube(m, 0.014, 0.014, -ln - 0.008, -ln - 0.02, Vector3(0, 0.004, 0), 10)
	GunModel.pistol_grip(f, 0.75, 0.017)
	GunModel.blk(m, Vector3(0.010, 0.005, 0.058), Vector3(0, -0.075, -0.002))
	GunModel.blk(m, Vector3(0.010, 0.026, 0.006), Vector3(0, -0.062, -0.031))
	GunModel.blk(m, Vector3(0.004, 0.018, 0.006), Vector3(0, -0.060, 0.006))
	# the folding solid stock, dropping away from the line of the bore
	var b: float = 0.10 + sk
	GunModel.slab(f, GunModel._p([0.100, 0.004, b, -0.010, b, -0.118, b - 0.03, -0.118, b - 0.07, -0.10,
		0.100, -0.046]), 0.019)
	GunModel.blk(m, Vector3(0.042, 0.112, 0.010), Vector3(0, -0.064, b - 0.004))
	# and the magazine: curved hard enough to see from across a street
	GunModel.slab(k.at("mag"), GunModel.mag_prof(-0.112, -0.060, -0.040, float(g["mag_len"]) + 0.015, 0.06),
		0.014)
	if not g.get("scope", false) and not g.get("dot", false):
		# the tangent sight on the block does the job of the rear aperture
		GunModel.blk(m, Vector3(0.014, maxf(float(g["sight"]) - 0.036, 0.004), 0.012),
			Vector3(0, (float(g["sight"]) + 0.036) * 0.5 - 0.004, -0.14))
		GunModel.blk(m, Vector3(0.004, 0.012, 0.004), Vector3(0, float(g["sight"]) - 0.006, fz))
	else:
		# a side rail and the mount that reaches over the top from it
		GunModel.blk(m, Vector3(0.010, 0.030, 0.10), Vector3(-0.024, 0.006, 0.0))
		GunModel.sights(k, g, fz, 0.034)
