extends RefCounted
## The flamethrower, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.
##
## A flamethrower wand: a pistol grip and a fore grip on a long tube, the
## nozzle with its igniter at the front, and the fuel tank slung under it.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.OD, 0.8, 0.04)
	k.mats["mag"] = MeshKit.mat(Color(0.30, 0.31, 0.24), 0.6, 0.3)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	GunModel.tube(m, 0.022, 0.022, 0.06, -ln + 0.06, Vector3(0, 0.004, 0), 10)
	GunModel.tube(m, 0.030, 0.026, -ln + 0.06, -ln - 0.02, Vector3(0, 0.004, 0), 10)
	# the igniter on top of the nozzle, the valve body over the grip
	GunModel.blk(m, Vector3(0.024, 0.024, 0.07), Vector3(0, 0.032, -ln + 0.05))
	GunModel.blk(m, Vector3(0.05, 0.06, 0.12), Vector3(0, 0.0, -0.02))
	GunModel.pistol_grip(f)
	GunModel.trigger_guard(m)
	# a short stock and the tank under the wand, with its hose up into it
	GunModel.slab(f, GunModel._p([0.06, 0.02, 0.06 + sk, 0.024, 0.06 + sk, -0.09, 0.06 + sk - 0.03, -0.09,
		0.08, -0.04]), 0.018)
	GunModel.tube(k.at("mag"), 0.05, 0.05, 0.02, -0.26, Vector3(0, -0.10, 0), 12)
	GunModel.blk(m, Vector3(0.02, 0.06, 0.02), Vector3(0, -0.04, -0.04))
	GunModel.sights(k, g, -ln + 0.12, 0.034)
