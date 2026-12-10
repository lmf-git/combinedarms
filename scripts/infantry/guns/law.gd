extends RefCounted
## The AT4, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.OD.lightened(0.08), 0.85, 0.02)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	# the tube, with a black shock absorber on each end
	GunModel.tube(f, 0.050, 0.050, -ln + 0.05, 0.36, Vector3.ZERO, 14)
	GunModel.tube(m, 0.059, 0.059, -ln - 0.03, -ln + 0.05, Vector3.ZERO, 14)
	GunModel.tube(m, 0.060, 0.074, 0.36, 0.46, Vector3.ZERO, 14)
	for zc in [-0.20, 0.10]:
		GunModel.tube(f, 0.053, 0.053, zc, zc - 0.012, Vector3.ZERO, 14)
	# the grip and trigger, the fore grip, the shoulder pad and the cocking lever
	GunModel.blk(m, Vector3(0.030, 0.10, 0.040), Vector3(0, -0.095, 0.04))
	GunModel.blk(m, Vector3(0.030, 0.080, 0.040), Vector3(0, -0.085, -0.22))
	GunModel.blk(m, Vector3(0.034, 0.016, 0.12), Vector3(0, -0.056, 0.17))
	GunModel.blk(m, Vector3(0.012, 0.022, 0.05), Vector3(0.034, 0.048, 0.20))
	# folding sights: a post at the front and a peep at the back
	GunModel.blk(m, Vector3(0.012, 0.06, 0.05), Vector3(0, float(g["sight"]) - 0.03, -0.05))
	GunModel.blk(m, Vector3(0.014, 0.05, 0.03), Vector3(0, float(g["sight"]) - 0.025, 0.12))
