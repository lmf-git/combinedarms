extends RefCounted
## The M224 mortar, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.
##
## The M224 in its handheld fit: the tube, the base plate at the back and the
## trigger grip, carried like a launcher.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.OD.darkened(0.15), 0.8, 0.04)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	GunModel.tube(f, 0.036, 0.036, -ln + 0.05, 0.30, Vector3.ZERO, 14)
	GunModel.tube(m, 0.042, 0.042, -ln - 0.01, -ln + 0.06, Vector3.ZERO, 14)
	# the base plate, square on the breech end
	GunModel.blk(m, Vector3(0.20, 0.20, 0.025), Vector3(0, 0, 0.34))
	# grip and trigger, and the sight on its bracket on the left
	GunModel.blk(m, Vector3(0.030, 0.10, 0.040), Vector3(0, -0.090, 0.12))
	GunModel.blk(m, Vector3(0.030, 0.07, 0.040), Vector3(0, -0.075, -0.25))
	GunModel.blk(m, Vector3(0.040, 0.05, 0.08), Vector3(-0.06, float(g["sight"]) - 0.02, 0.02))
