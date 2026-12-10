extends RefCounted
## The Remington 870, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.WOOD, 0.62, 0.02)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	# receiver: a steel box with a rounded top edge
	GunModel.slab(m, GunModel._p([0.030, -0.046, 0.030, 0.014, 0.014, 0.024, -0.130, 0.024, -0.142, 0.012,
		-0.142, -0.046]), 0.021)
	GunModel.blk(m, Vector3(0.010, 0.005, 0.06), Vector3(0, -0.075, -0.004))
	GunModel.blk(m, Vector3(0.010, 0.030, 0.006), Vector3(0, -0.060, -0.034))
	GunModel.blk(m, Vector3(0.004, 0.018, 0.006), Vector3(0, -0.058, 0.002))
	GunModel.blk(m, Vector3(0.010, 0.005, 0.07), Vector3(0, -0.049, 0.0))
	# barrel and the magazine tube under it, the cap on its end
	GunModel.tube(m, 0.0115, 0.0115, -0.142, -ln - 0.02, Vector3(0, 0.004, 0), 10)
	GunModel.tube(m, 0.0110, 0.0110, -0.142, -ln * 0.62 - 0.14, Vector3(0, -0.026, 0), 10)
	GunModel.tube(m, 0.0125, 0.0125, -ln * 0.62 - 0.14, -ln * 0.62 - 0.16, Vector3(0, -0.026, 0), 10)
	GunModel.blk(m, Vector3(0.010, 0.020, 0.01), Vector3(0, -0.011, -ln * 0.62 - 0.15))
	# the wooden pump, ringed so the hand finds it: its own part, which the
	# hand works back and forward between shots (`Pilot._hold_weapon`)
	var pump := k.at("pump")
	GunModel.tube(pump, 0.0235, 0.0235, -0.255, -0.41, Vector3(0, -0.022, 0), 12)
	for i in 5:
		GunModel.tube(pump, 0.0255, 0.0255, -0.27 - i * 0.03, -0.282 - i * 0.03, Vector3(0, -0.022, 0), 12)
	# the stock: a wooden wrist the hand closes round, a comb and the butt
	var b: float = 0.09 + sk
	GunModel.slab(f, GunModel._p([0.030, 0.014, 0.120, -0.008, b - 0.012, 0.004, b - 0.012, -0.128,
		b - 0.03, -0.130, 0.150, -0.104, 0.090, -0.096, 0.055, -0.088, 0.030, -0.046]), 0.020)
	GunModel.slab(m, GunModel._p([b - 0.012, 0.004, b + 0.006, 0.006, b + 0.006, -0.130, b - 0.012, -0.128]),
		0.022)
	if not g.get("scope", false) and not g.get("dot", false):
		# a bead on the end of the barrel: what a shotgun is aimed with
		GunModel.tube(m, 0.004, 0.004, -ln + 0.012, -ln + 0.02, Vector3(0, float(g["sight"]) - 0.004, 0), 6)
		GunModel.blk(m, Vector3(0.004, maxf(float(g["sight"]) - 0.02, 0.004), 0.004),
			Vector3(0, (float(g["sight"]) + 0.012) * 0.5, -ln + 0.016))
	else:
		GunModel.rail(m, 0.020, -0.13, 0.024)
		GunModel.sights(k, g, -ln + 0.02, 0.034)
