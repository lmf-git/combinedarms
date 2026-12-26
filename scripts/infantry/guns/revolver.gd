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
## circle its chambers are on (`Chambers`).
const BORE_Y := 0.014
const CH_R := 0.0125
const CYL_Y := BORE_Y - CH_R
const CYL_R := 0.019
const CYL_REAR := 0.012
const CYL_FRONT := -0.046
## Its back, a hair in front of the recoil shield; and how far behind that the
## heads of the rounds stand, their rims lying on it.
const CYL_BACK := CYL_REAR - 0.0014
const HEADS := 0.0012
## A chamber, a tenth of a millimetre wider than a .357's case all round.
const CHAMBER := 0.00575
## The flutes between them: how deep, how far to either side of the middle of
## one it goes, and where it begins to come in and has its whole depth.
const FLUTE := 0.0042
const FLUTE_HALF := deg_to_rad(11.0)
const FLUTE_FROM := -0.0094
const FLUTE_FULL := -0.0184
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
	k.pivots["chambers"] = [CH_R, CYL_BACK + HEADS - cc.z]
	if GunModel._rec_on:
		GunModel.tube(cy, CYL_R, CYL_R, CYL_REAR, CYL_FRONT, Vector3(0, CYL_Y, 0), 16)
	else:
		_bored(cy, k.at("bores"))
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

## The cylinder as it is cut: six chambers bored right through it from end to
## end, so that the rounds go in and what is left of them comes out; round at
## the back, where the stop has to have something to run on, and fluted between
## the chambers from there on; its front edge taken off. It was a bar with six
## more bars let into the sides of it, and nothing for a round to go into: swung
## out to load, there were cartridges standing in solid steel. `dark` is the
## inside of the chambers.
static func _bored(st: SurfaceTool, dark: SurfaceTool) -> void:
	GunModel._touched[st] = true
	GunModel._touched[dark] = true
	# one sixth of it, a chamber in the middle: the angles at which it is cut,
	# closer together where the edge of the hole turns
	var edge: float = asin(CHAMBER / CH_R)
	var cut := PackedFloat32Array([-PI / 6.0])
	for j in range(-6, 7):
		cut.append(asin(sin(edge) * sin(PI * float(j) / 12.0)))
	cut.append(PI / 6.0)
	# along it: [where, how much is off its radius, how much of the flute]
	var along := [[CYL_BACK, 0.0005, 0.0], [CYL_BACK - 0.0005, 0.0, 0.0]]
	for j in 5:
		var u: float = float(j) / 4.0
		along.append([lerpf(FLUTE_FROM, FLUTE_FULL, u), 0.0, sqrt(1.0 - (1.0 - u) * (1.0 - u))])
	along.append([CYL_FRONT + 0.0020, 0.0, 1.0])
	along.append([CYL_FRONT, 0.0014, 1.0])
	for i in 6:
		var mid: float = PI * 0.5 + TAU * float(i) / 6.0
		for j in cut.size() - 1:
			var a0: float = cut[j]
			var a1: float = cut[j + 1]
			var ways := [mid + a0, mid + a1]
			var out: Vector3 = _round(1.0, (float(ways[0]) + float(ways[1])) * 0.5, 0.0) - Vector3(0, CYL_Y, 0)
			# the outside of it
			for s in along.size() - 1:
				var z0: Array = along[s]
				var z1: Array = along[s + 1]
				var p00: Vector3 = _round(_rim(a0, z0), ways[0], z0[0])
				var p01: Vector3 = _round(_rim(a1, z0), ways[1], z0[0])
				var p10: Vector3 = _round(_rim(a0, z1), ways[0], z1[0])
				var p11: Vector3 = _round(_rim(a1, z1), ways[1], z1[0])
				_tri(st, p00, p01, p11, out)
				_tri(st, p00, p11, p10, out)
			# its two ends, but for the hole in them
			var holed: bool = j > 0 and j < cut.size() - 2
			for e in [along[0], along[-1]]:
				var z: float = e[0]
				var face := Vector3(0, 0, signf(z - (CYL_BACK + CYL_FRONT) * 0.5))
				var hub := Vector3(0, CYL_Y, z)
				var r0: Vector2 = _hole(a0)
				var r1: Vector2 = _hole(a1)
				if not holed:
					_tri(st, hub, _round(_rim(a0, e), ways[0], z), _round(_rim(a1, e), ways[1], z), face)
					continue
				_tri(st, hub, _round(r0.x, ways[0], z), _round(r1.x, ways[1], z), face)
				_tri(st, _round(r0.y, ways[0], z), _round(_rim(a0, e), ways[0], z), _round(_rim(a1, e), ways[1], z), face)
				_tri(st, _round(r0.y, ways[0], z), _round(_rim(a1, e), ways[1], z), _round(r1.y, ways[1], z), face)
			if not holed:
				continue
			# and the chamber's wall, near side and far
			var axis: Vector3 = _round(CH_R, mid, 0.0)
			for far: bool in [false, true]:
				var q0: Vector2 = _hole(a0)
				var q1: Vector2 = _hole(a1)
				var b0: Vector3 = _round(q0.y if far else q0.x, ways[0], CYL_BACK)
				var b1: Vector3 = _round(q1.y if far else q1.x, ways[1], CYL_BACK)
				var f0 := Vector3(b0.x, b0.y, CYL_FRONT)
				var f1 := Vector3(b1.x, b1.y, CYL_FRONT)
				var to_axis: Vector3 = axis - Vector3((b0.x + b1.x) * 0.5, (b0.y + b1.y) * 0.5, 0.0)
				_tri(dark, b0, b1, f1, to_axis)
				_tri(dark, b0, f1, f0, to_axis)

## `r` out from the cylinder's axis at angle `a`, at `z`.
static func _round(r: float, a: float, z: float) -> Vector3:
	return Vector3(cos(a) * r, CYL_Y + sin(a) * r, z)

## How far out the cylinder goes at `a` from the middle of a chamber, at `at`
## along it: [where, how much is off, how much of the flute there is].
static func _rim(a: float, at: Array) -> float:
	var off: float = absf(PI / 6.0 - absf(a)) / FLUTE_HALF
	var cut: float = pow(cos(minf(off, 1.0) * PI * 0.5), 2.0)
	return CYL_R - float(at[1]) - FLUTE * cut * float(at[2])

## Where the line out from the axis at `a` from the middle of a chamber goes
## into it, and where it comes out.
static func _hole(a: float) -> Vector2:
	var s: float = CH_R * sin(a)
	var h: float = sqrt(maxf(CHAMBER * CHAMBER - s * s, 0.0))
	return Vector2(CH_R * cos(a) - h, CH_R * cos(a) + h)

## A face of it put down as it is, however small. (`MeshKit.tri` leaves out
## whatever is under a square millimetre, which is most of this.)
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var raw: Vector3 = (b - a).cross(c - a)
	if raw.length_squared() < 1e-18:
		return
	var flat: Vector3 = raw.normalized()
	if flat.dot(n) < 0.0:
		flat = -flat
	else:
		# (front faces go round with the clock, seen from outside)
		var t := b
		b = c
		c = t
	for v: Vector3 in [a, b, c]:
		st.set_normal(flat)
		st.add_vertex(v)
