extends RefCounted
## The M110 marksman rifle, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

const Carbine := preload("res://scripts/infantry/guns/carbine.gd")

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.FDE, 0.8, 0.03)
	Carbine.ar(k, g, true)
