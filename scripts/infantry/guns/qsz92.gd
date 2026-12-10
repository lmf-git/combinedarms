extends RefCounted
## The QSZ-92, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.OD.darkened(0.25), 0.82, 0.03)
	HandgunModel.build_pistol(k, g, false)
