extends RefCounted
## The .357 revolver, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.
##
## A double-action revolver, stainless: the barrel with its rib and its
## full-length lug shrouding the ejector rod, a ramp front sight with its red
## insert and a notch at the back of the top strap; the frame round the
## cylinder -- the top strap over it, the bottom under it, the recoil shield
## behind it -- open at the sides, where the cylinder stands proud of it; the
## fluted cylinder, one chamber lined up under the bore, on the crane it swings
## out on to the left to load (`Pilot._work_revolver`); the hammer with its
## spur, the latch, and a rubber grip with finger grooves.

## The cylinder: its axis, its radius, where it starts and ends, and the
## circle its chambers are on (`GunModel._rounds_in_cylinder`).
const BORE_Y := 0.014
const CH_R := 0.0125
const CYL_Y := BORE_Y - CH_R
const CYL_R := 0.019
const CYL_REAR := 0.012
const CYL_FRONT := -0.046
## The crane's hinge, along the bore below and left of the cylinder.
const HINGE := Vector3(-0.007, CYL_Y - 0.021, 0.0)

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["metal"] = MeshKit.mat(GunModel.STAINLESS, 0.30, 0.88)
	k.mats["furn"] = MeshKit.mat(Color(0.07, 0.07, 0.075), 0.9, 0.0)
	k.mats["panel"] = MeshKit.mat(Color(0.95, 0.25, 0.08), 0.5, 0.0, Color(0.5, 0.1, 0.03))
	k.mats["hammer"] = MeshKit.mat(GunModel.STAINLESS.darkened(0.15), 0.35, 0.85)
	k.mats["trigger"] = k.mats["hammer"]
	k.mats["crane"] = k.mats["metal"]
	k.mats["cylinder"] = k.mats["metal"]
	var m := k.at("metal")
	var ln: float = g["len"]
	var by: float = BORE_Y
	var zb0 := -0.058
	# ---- the barrel: its tube, the rib along the top, the lug under it the
	# whole way, and the muzzle crowned
	GunModel.tube(m, 0.0088, 0.0088, zb0, -ln - 0.02, Vector3(0, by, 0), 14)
	GunModel.tube(k.at("dark"), 0.0046, 0.0046, -ln - 0.0195, -ln - 0.0205, Vector3(0, by, 0), 10)
	GunModel.blk(m, Vector3(0.0075, 0.005, ln + 0.02 + zb0), Vector3(0, by + 0.0095, (zb0 - ln - 0.02) * 0.5))
	GunModel.slab(m, GunModel._p([zb0, by - 0.003, -ln - 0.02, by - 0.003, -ln - 0.02, by - 0.014,
		-ln - 0.012, by - 0.021, zb0, by - 0.021]), 0.0068)
	# the ramp front sight, its red insert
	GunModel.slab(m, GunModel._p([-ln - 0.016, by + 0.012, -ln + 0.010, by + 0.012, -ln - 0.010, by + 0.0245,
		-ln - 0.016, by + 0.0250]), 0.0016)
	GunModel.slab(k.at("panel"), GunModel._p([-ln - 0.009, by + 0.0245, -ln - 0.0112, by + 0.0247,
		-ln - 0.004, by + 0.0188, -ln - 0.002, by + 0.0188]), 0.0017)
	# ---- the frame: in front of the cylinder, where the barrel goes in
	GunModel.slab(m, GunModel._p([CYL_FRONT - 0.001, -0.025, zb0, -0.022, zb0, 0.030, CYL_FRONT - 0.001, 0.031]),
		0.0105)
	# the top strap over the cylinder, the notch of the rear sight at its back
	GunModel.blk(m, Vector3(0.017, 0.0075, CYL_REAR - CYL_FRONT + 0.002),
		Vector3(0, CYL_Y + CYL_R + 0.0062, (CYL_REAR + CYL_FRONT) * 0.5))
	# -- a leaf that adjusts, its notch outlined in white
	GunModel.IronSights._notch(m, 0.0390, CYL_REAR + 0.004, 0.0022, 0.0095, 0.0085, 0.008)
	for sx in [-1.0, 1.0]:
		GunModel.blk(k.at("white"), Vector3(0.0008, 0.0040, 0.0005), Vector3(sx * 0.0028, 0.0368, CYL_REAR + 0.0082))
	GunModel.blk(k.at("white"), Vector3(0.0064, 0.0008, 0.0005), Vector3(0, 0.0344, CYL_REAR + 0.0082))
	# the bottom under it, and the crane's arm forward of it (the crane's own)
	GunModel.blk(m, Vector3(0.023, 0.008, CYL_REAR - CYL_FRONT + 0.002),
		Vector3(0, CYL_Y - CYL_R - 0.0055, (CYL_REAR + CYL_FRONT) * 0.5))
	# behind it: the recoil shield, the frame back to the hammer and down to
	# the grip, the trigger guard under it
	GunModel.slab(m, GunModel._p([CYL_REAR, -0.026, CYL_REAR, 0.031, 0.026, 0.032, 0.040, 0.027,
		0.050, 0.012, 0.055, -0.006, 0.058, -0.030, 0.042, -0.040, 0.014, -0.034]), 0.0145)
	# the cylinder latch, on the left behind it
	GunModel.blk(m, Vector3(0.003, 0.007, 0.014), Vector3(-0.0158, 0.008, CYL_REAR + 0.010))
	# the side plate's screws
	for sp in [Vector2(0.034, 0.012), Vector2(0.040, -0.018), Vector2(0.022, -0.020)]:
		GunModel.blk(k.at("dark"), Vector3(0.0302, 0.0035, 0.0035), Vector3(0, sp.y, sp.x))
	HandgunModel.guard_and_trigger(m, -0.024, -0.034)
	# ---- the crane: its arm in front of the cylinder down to the hinge, and
	# the hinge pin along the frame
	var cr := k.at("crane")
	k.pivots["crane"] = HINGE
	GunModel.blk(cr, Vector3(0.007, CYL_Y - HINGE.y + 0.004, 0.005),
		Vector3(HINGE.x * 0.5, (CYL_Y + HINGE.y) * 0.5, CYL_FRONT - 0.0035))
	GunModel.tube(cr, 0.0032, 0.0032, CYL_REAR - 0.004, CYL_FRONT - 0.006, HINGE, 8)
	# ---- the cylinder, turning about its own axis: the chambers' walls
	# standing round the core, the flutes between them, a chamfer at the
	# front; the ejector rod forward out of it into the lug
	var cy := k.at("cylinder")
	var cc := Vector3(0, CYL_Y, (CYL_REAR + CYL_FRONT) * 0.5)
	k.pivots["cylinder"] = cc
	k.pivots["chambers"] = [CH_R, CYL_REAR - 0.0005 - cc.z]
	GunModel.tube(cy, CYL_R - 0.0035, CYL_R - 0.0035, CYL_REAR, CYL_FRONT, Vector3(0, CYL_Y, 0), 16)
	for i in 6:
		var a: float = PI * 0.5 + TAU * float(i) / 6.0
		var at := Vector3(cos(a) * CH_R, CYL_Y + sin(a) * CH_R, 0)
		GunModel.tube(cy, CYL_R - CH_R, CYL_R - CH_R, CYL_REAR, CYL_FRONT + 0.003, at, 10)
		GunModel.tube(cy, CYL_R - CH_R, (CYL_R - CH_R) * 0.8, CYL_FRONT + 0.003, CYL_FRONT, at, 10)
	GunModel.tube(cy, 0.0028, 0.0028, CYL_FRONT, zb0 - 0.004, Vector3(0, CYL_Y, 0), 8)
	# ---- the hammer, on its pin, its spur checkered
	var hm := k.at("hammer")
	k.pivots["hammer"] = Vector3(0, 0.010, 0.040)
	GunModel.slab(hm, GunModel._p([0.034, 0.012, 0.044, 0.010, 0.050, 0.023, 0.060, 0.030, 0.057, 0.034,
		0.046, 0.030, 0.036, 0.022]), 0.0042)
	for i in 3:
		GunModel.blk(hm, Vector3(0.0085, 0.0012, 0.003), Vector3(0, 0.0325 - i * 0.0020, 0.056 - i * 0.003))
	# ---- the grip: round-butted rubber, three finger grooves down its front
	var gd: Array = HandgunModel.GRIPS["revolver"]
	var f := k.at("furn")
	HandgunModel.grip(f, -0.044, gd[2], gd[0], gd[1], 0.0022, 0.0, 0.10)
	var hold: Vector2 = HandgunModel._hold()
	var ax: Vector2 = HandgunModel.AXIS.normalized()
	var fw := Vector2(-ax.y, ax.x)
	if fw.x > 0.0:
		fw = -fw
	for i in 3:
		var c: Vector2 = hold + ax * (-0.010 + float(i) * 0.016) + fw * (float(gd[0]) * 0.92)
		GunModel.blk(f, Vector3(float(gd[1]) * 1.85, 0.0062, 0.0062), Vector3(0, c.y, c.x))
	HandgunModel.hand_dot(k, g)
