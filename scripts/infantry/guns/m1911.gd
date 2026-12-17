extends RefCounted
## The M1911A1, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	# blued steel, walnut grips
	k.mats["furn"] = MeshKit.mat(GunModel.BLACK.lightened(0.04), 0.45, 0.5)
	k.mats["panel"] = MeshKit.mat(GunModel.WOOD, 0.6, 0.02)
	HandgunModel.build_pistol(k, g, false, true)
