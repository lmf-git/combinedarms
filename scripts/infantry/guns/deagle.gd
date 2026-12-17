extends RefCounted
## The Desert Eagle .50, as `GunModel.build` draws it: its finish and its
## shape. Weapon space and the parts kit are `GunModel`'s; the helpers it
## draws with (`slab`, `blk`, `tube`, `sights` ...) are there too.
##
## Not a pistol like the others: a gas-operated rifle action cut down. The
## barrel is fixed and runs the whole length of the gun on top -- tall, its
## sides sloping in to a flat top with a rail in it, the front sight on the end
## of it, a big square mouth at the muzzle -- and the slide is under and behind
## it, a heavy block with its serrations raked forward, the safety levers
## across its back and the ejection port in its right side. A squared trigger
## guard with a hook on its front, a spur hammer, and a fat grip in a rubber
## wrap round a magazine of seven.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["metal"] = MeshKit.mat(GunModel.STAINLESS, 0.28, 0.9)
	k.mats["barrel"] = MeshKit.mat(GunModel.STAINLESS.darkened(0.06), 0.24, 0.92)
	k.mats["furn"] = MeshKit.mat(GunModel.STAINLESS.darkened(0.14), 0.36, 0.85)
	k.mats["panel"] = MeshKit.mat(Color(0.06, 0.06, 0.065), 0.9, 0.0)
	k.mats["hammer"] = MeshKit.mat(GunModel.STAINLESS.darkened(0.2), 0.35, 0.85)
	k.mats["trigger"] = k.mats["hammer"]
	var m := k.at("metal")
	var bar := k.at("barrel")
	var f := k.at("furn")
	var sl := k.at("slide")
	var wd := k.at("white")
	var ln: float = g["len"]
	var front: float = -ln - 0.022
	var gd: Array = HandgunModel.GRIPS["deagle"]
	# ---- the barrel, fixed, the length of the gun: the wide lower part, the
	# sloped upper part, the flat top with the rail's slots in it, and the
	# mouth; it ends at the back over the slide
	var b_back := -0.012
	GunModel.slab(bar, GunModel._p([b_back, 0.020, front, 0.020, front, 0.044, b_back, 0.044]), 0.0125)
	GunModel.slab(bar, GunModel._p([b_back, 0.044, front, 0.044, front + 0.002, 0.050, b_back, 0.050]), 0.0085)
	GunModel.slab(bar, GunModel._p([b_back, 0.050, front + 0.003, 0.050, front + 0.004, 0.053, b_back, 0.053]),
		0.0055)
	for i in 7:
		GunModel.blk(k.at("dark"), Vector3(0.0112, 0.0012, 0.004), Vector3(0, 0.0532, front + 0.016 + i * 0.019))
	# the bevel round its front end, and the bore
	GunModel.slab(bar, GunModel._p([front, 0.022, front - 0.002, 0.024, front - 0.002, 0.042, front, 0.044]),
		0.0105)
	GunModel.tube(k.at("dark"), 0.0062, 0.0062, front - 0.0019, front - 0.0024, Vector3(0, 0.031, 0), 12)
	# the front sight on its end, its dot
	# -- a tall ramped blade, as the cartridge wants, and a wide square rear
	GunModel.slab(bar, GunModel._p([front + 0.020, 0.053, front + 0.009, 0.060, front + 0.005, 0.060,
		front + 0.003, 0.053]), 0.0018)
	GunModel.blk(wd, Vector3(0.0018, 0.0018, 0.0006), Vector3(0, 0.0574, front + 0.0135))
	# ---- the slide: under the barrel's back end and on behind it, with its
	# raked serrations, the port, the rear sight and the safety across it
	var sw := 0.0135
	GunModel.slab(sl, GunModel._p([0.060, -0.001, 0.060, 0.044, 0.052, 0.050, b_back, 0.050, b_back, 0.020,
		-0.060, 0.020, -0.066, 0.012, -0.066, -0.001]), sw)
	for i in 7:
		var z: float = 0.048 - i * 0.0048
		GunModel.slab(sl, GunModel._p([z, 0.004, z + 0.0014, 0.004, z + 0.0050, 0.040, z + 0.0036, 0.040]),
			sw + 0.0007)
	# the ejection port, dark, on the right
	GunModel.blk(k.at("dark"), Vector3(0.001, 0.010, 0.034), Vector3(sw + 0.0003, 0.030, 0.008))
	# rear sight, its two dots
	GunModel.IronSights._notch(sl, 0.060, 0.046, 0.0026, 0.0105, 0.0100, 0.008)
	for sx in [-1.0, 1.0]:
		GunModel.blk(k.at("sdot"), Vector3(0.0018, 0.0018, 0.0006), Vector3(sx * 0.0065, 0.0575, 0.0502))
	# the safety, a lever each side at the back
	for sx in [-1.0, 1.0]:
		GunModel.blk(sl, Vector3(0.004, 0.006, 0.014), Vector3(sx * (sw + 0.0015), 0.034, 0.050))
	# ---- the frame: the dust cover under the barrel's front, the slide stop
	# and the takedown, the guard with its hook
	GunModel.slab(f, GunModel._p([0.068, -0.002, -0.066, -0.002, -0.070, -0.004, -0.070, 0.016, front + 0.012,
		0.018, front + 0.010, 0.002, -0.120, -0.004, -0.120, -0.016, -0.040, -0.020, 0.004, -0.032, 0.052, -0.032,
		0.060, -0.022, 0.072, -0.012, 0.080, -0.006]), 0.0135)
	GunModel.blk(m, Vector3(0.003, 0.004, 0.030), Vector3(-0.0145, -0.006, -0.018))
	GunModel.blk(m, Vector3(0.0035, 0.008, 0.008), Vector3(-0.0148, -0.007, -0.002))
	GunModel.tube(m, 0.004, 0.004, -0.050, -0.0505, Vector3(-0.0138, 0.004, 0), 10)
	GunModel.blk(m, Vector3(0.004, 0.008, 0.008), Vector3(-0.0138, -0.028, 0.006))
	HandgunModel.guard_and_trigger(f, -0.022, -0.046, true)
	# the hook on the front of the guard
	GunModel.slab(f, GunModel._p([-0.046, -0.044, -0.052, -0.046, -0.050, -0.050, -0.046, -0.050]), 0.0055)
	# ---- the hammer, a spur on its pin
	var hm := k.at("hammer")
	k.pivots["hammer"] = Vector3(0, 0.002, 0.062)
	GunModel.slab(hm, GunModel._p([0.058, 0.000, 0.066, 0.000, 0.070, 0.018, 0.078, 0.030, 0.072, 0.033,
		0.064, 0.022, 0.059, 0.010]), 0.005)
	# ---- the grip: the frame's back and front straps, the rubber wrapped
	# round it, the magazine in it
	HandgunModel.grip(f, -0.060, float(gd[2]), float(gd[0]), float(gd[1]), 0.0014, 0.0008)
	HandgunModel.grip(k.at("panel"), -0.044, float(gd[2]) - 0.006, float(gd[0]) + 0.0012, float(gd[1]) + 0.0014,
		0.0016, 0.0, 0.10, 6)
	HandgunModel.mag_in_grip(k, g, 0.0, float(gd[2]), float(gd[0]), float(gd[1]))
	HandgunModel.hand_dot(k, g)
