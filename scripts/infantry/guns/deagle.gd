extends RefCounted
## The Desert Eagle .50, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["metal"] = MeshKit.mat(GunModel.STAINLESS, 0.32, 0.85)
	k.mats["furn"] = MeshKit.mat(GunModel.STAINLESS.darkened(0.12), 0.38, 0.8)
	HandgunModel.build_pistol(k, g, false)
	# the barrel's flat top rib, the length of the slide
	GunModel.blk(k.at("metal"), Vector3(0.012, 0.006, float(g["len"])), Vector3(0, 0.044, -float(g["len"]) * 0.5))
