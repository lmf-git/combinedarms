extends RefCounted
## The FGM-148 Javelin, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.
##
## The tube lies on his right shoulder, beside his head, and what is in front of his
## face is the launch unit he looks through: so the bore is off to one side of
## where his hands are (`bore` in its entry), which is where the missile comes out.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.OD.darkened(0.16), 0.86, 0.03)
	k.mats["dark"] = MeshKit.mat(GunModel.OD.darkened(0.42), 0.8, 0.06)
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var b: Vector3 = g["bore"]
	# the tube, and the thick pads on its ends that it is dropped on
	GunModel.tube(f, 0.068, 0.068, -ln + 0.05, 0.46, b, 16)
	GunModel.tube(m, 0.086, 0.100, -ln - 0.02, -ln + 0.03, b, 16)
	GunModel.tube(m, 0.100, 0.076, -ln + 0.03, -ln + 0.07, b, 16)
	GunModel.tube(m, 0.076, 0.100, 0.42, 0.46, b, 16)
	GunModel.tube(m, 0.100, 0.088, 0.46, 0.53, b, 16)
	for z: float in [-0.40, -0.12, 0.22]:
		GunModel.tube(d, 0.072, 0.072, z, z + 0.022, b, 16)
	# the bottle that cools its seeker, under the front, and the pad on his shoulder
	GunModel.tube(d, 0.030, 0.030, -0.50, -0.33, b + Vector3(-0.02, -0.092, 0.0), 10)
	GunModel.blk(d, Vector3(0.09, 0.022, 0.17), b + Vector3(0.0, -0.076, 0.17))
	# the launch unit: a box on the side of the tube, its two windows in front, a hood
	# over them, and the eyepiece he has his face in behind
	var sy: float = g["sight"]
	GunModel.blk(f, Vector3(0.215, 0.185, 0.225), Vector3(-0.030, sy - 0.055, -0.085))
	GunModel.blk(f, Vector3(0.185, 0.012, 0.055), Vector3(-0.030, sy + 0.036, -0.222))
	GunModel.blk(k.at("glass"), Vector3(0.090, 0.090, 0.008), Vector3(-0.072, sy - 0.030, -0.200))
	GunModel.blk(k.at("glass"), Vector3(0.050, 0.050, 0.008), Vector3(0.028, sy - 0.012, -0.200))
	GunModel.tube(m, 0.033, 0.033, 0.026, 0.052, Vector3(0.0, sy, 0.0), 12)
	GunModel.tube(m, 0.033, 0.042, 0.052, 0.086, Vector3(0.0, sy, 0.0), 12)
	GunModel.blk(d, Vector3(0.070, 0.050, 0.060), Vector3(-0.105, sy - 0.060, 0.045))
	# a grip under either side of it
	GunModel.blk(m, Vector3(0.034, 0.110, 0.042), Vector3(0.0, -0.095, 0.035))
	GunModel.blk(m, Vector3(0.034, 0.110, 0.042), Vector3(-0.135, -0.095, 0.000))
	GunModel.blk(m, Vector3(0.012, 0.030, 0.014), Vector3(0.0, -0.062, 0.004))
