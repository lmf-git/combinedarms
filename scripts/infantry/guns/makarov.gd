extends RefCounted
## The Makarov PM, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.BLACK.lightened(0.03), 0.5, 0.45)
	k.mats["panel"] = MeshKit.mat(Color(0.32, 0.16, 0.10), 0.7, 0.02)
	HandgunModel.build_pistol(k, g, false, true)
