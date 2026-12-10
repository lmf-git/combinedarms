extends RefCounted
## The FIM-92 Stinger, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.OD.darkened(0.1), 0.8, 0.04)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	# the launch tube, its frangible front cover, and the back end
	GunModel.tube(f, 0.040, 0.040, -ln + 0.05, 0.40, Vector3.ZERO, 14)
	GunModel.tube(m, 0.046, 0.046, -ln - 0.03, -ln + 0.05, Vector3.ZERO, 14)
	GunModel.tube(m, 0.046, 0.052, 0.38, 0.45, Vector3.ZERO, 14)
	# the gripstock: the hand grip, the battery under it, the sight frame
	GunModel.blk(m, Vector3(0.034, 0.10, 0.040), Vector3(0, -0.095, 0.04))
	GunModel.slab(m, GunModel._p([0.10, -0.040, -0.22, -0.040, -0.24, -0.070, 0.08, -0.070]), 0.020)
	GunModel.tube(m, 0.022, 0.022, -0.16, -0.06, Vector3(0, -0.10, 0), 10)
	GunModel.blk(m, Vector3(0.012, 0.06, 0.05), Vector3(0, float(g["sight"]) - 0.03, -0.05))
	GunModel.blk(m, Vector3(0.050, 0.014, 0.12), Vector3(-0.05, 0.03, -0.06))
	# the IFF antenna: a grid folded out on the left
	GunModel.slab(m, GunModel._p([-ln + 0.12, 0.02, -ln + 0.26, 0.02, -ln + 0.26, 0.11, -ln + 0.12, 0.11]),
		0.003, -0.07)
	GunModel.blk(m, Vector3(0.03, 0.012, 0.012), Vector3(-0.055, 0.03, -ln + 0.19))
