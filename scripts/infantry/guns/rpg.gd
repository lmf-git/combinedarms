extends RefCounted
## The RPG-7, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.
##
## A steel tube with wooden heat guards round the middle, the flared venturi
## at the back, two grips under it and the optic on the left. The warhead sits
## out of the front of the tube until it is fired: it is the "mag", so the
## reload brings a new one and the hand leaves it where the old one was
## (`Pilot`, `Walker.in_spent`).

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(Color(0.42, 0.25, 0.13), 0.7, 0.0)
	k.mats["mag"] = MeshKit.mat(Color(0.28, 0.31, 0.22), 0.6, 0.2)
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	# the tube, the muzzle ring and the venturi flaring out behind
	GunModel.tube(d, 0.021, 0.021, -ln, 0.30, Vector3.ZERO, 12)
	GunModel.tube(m, 0.025, 0.025, -ln, -ln + 0.03, Vector3.ZERO, 12)
	GunModel.tube(d, 0.024, 0.046, 0.30, 0.42, Vector3.ZERO, 14)
	# the wooden guards, either side of where it sits on the shoulder
	GunModel.tube(f, 0.031, 0.031, -0.24, 0.06, Vector3.ZERO, 12)
	# the trigger grip and the fore grip
	GunModel.blk(m, Vector3(0.030, 0.10, 0.040), Vector3(0, -0.08, 0.04))
	GunModel.blk(m, Vector3(0.012, 0.03, 0.05), Vector3(0, -0.035, 0.02))
	GunModel.blk(m, Vector3(0.030, 0.085, 0.040), Vector3(0, -0.07, -0.20))
	# the optic on its bracket, off to the left, and the iron sights on top
	GunModel.blk(d, Vector3(0.030, 0.045, 0.15), Vector3(-0.050, 0.035, -0.03))
	GunModel.blk(m, Vector3(0.020, 0.012, 0.05), Vector3(-0.030, 0.015, -0.03))
	GunModel.blk(m, Vector3(0.010, 0.060, 0.010), Vector3(0, float(g["sight"]) - 0.03, -0.45))
	GunModel.blk(m, Vector3(0.030, 0.050, 0.012), Vector3(0, float(g["sight"]) - 0.025, -0.02))
	# the warhead, out of the muzzle, and the stub of its motor in the tube
	# (through `tube`, the same shape as `Firearm.Rocket.rpg_head`, so the
	# kit knows the part is drawn and the profile has it)
	var w := k.at("mag")
	var z0: float = -ln + 0.06
	GunModel.tube(w, 0.008, 0.010, z0 - 0.48, z0 - 0.40, Vector3.ZERO, 8)
	GunModel.tube(w, 0.012, 0.042, z0 - 0.40, z0 - 0.23, Vector3.ZERO, 14)
	GunModel.tube(w, 0.042, 0.042, z0 - 0.23, z0 - 0.15, Vector3.ZERO, 14)
	GunModel.tube(w, 0.042, 0.022, z0 - 0.15, z0 - 0.06, Vector3.ZERO, 14)
