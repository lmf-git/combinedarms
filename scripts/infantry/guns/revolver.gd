extends RefCounted
## The .357 revolver, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.
##
## A double-action revolver: the barrel with its full-length lug, the frame
## and the top strap, the cylinder, the hammer and a rubber grip.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["metal"] = MeshKit.mat(GunModel.STAINLESS, 0.32, 0.85)
	k.mats["furn"] = MeshKit.mat(GunModel.BLACK, 0.85, 0.02)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	var by := 0.014
	# barrel and the lug under it
	GunModel.tube(m, 0.0085, 0.0085, -0.045, -ln - 0.02, Vector3(0, by, 0), 10)
	GunModel.blk(m, Vector3(0.012, 0.012, ln - 0.03), Vector3(0, by - 0.010, -(ln + 0.02 + 0.045) * 0.5))
	# front sight blade
	GunModel.blk(m, Vector3(0.004, 0.012, 0.014), Vector3(0, by + 0.014, -ln - 0.008))
	# the cylinder: six rounds round the axis below the bore
	GunModel.tube(m, 0.019, 0.019, 0.012, -0.045, Vector3(0, by - 0.006, 0), 16)
	# the frame round it, the top strap over it, and the grip frame going down
	# behind it to meet the grip
	GunModel.slab(m, GunModel._p([0.054, -0.034, 0.052, 0.000, 0.040, 0.022, 0.012, 0.030,
		-0.048, 0.030, -0.048, -0.014, -0.030, -0.022, 0.008, -0.026, 0.014, -0.034]), 0.0155)
	GunModel.blk(m, Vector3(0.012, 0.005, 0.07), Vector3(0, 0.032, -0.012))
	GunModel.blk(m, Vector3(0.010, 0.008, 0.006), Vector3(0, 0.037, 0.034))
	# hammer spur
	GunModel.slab(m, GunModel._p([0.036, 0.022, 0.046, 0.040, 0.054, 0.042, 0.050, 0.034,
		0.044, 0.020]), 0.0035)
	HandgunModel.guard_and_trigger(m, -0.024, -0.034)
	# the grip: round-butted rubber, finger grooves left to the imagination
	var gd: Array = HandgunModel.GRIPS["revolver"]
	HandgunModel.grip(f, -0.048, gd[2], gd[0], gd[1], 0.0022, 0.0, 0.10)
	HandgunModel.hand_dot(k, g)
