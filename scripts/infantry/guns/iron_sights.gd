extends RefCounted
## The iron sights, each weapon its own: an M4's A-frame front with its
## wings and a folding aperture behind, an AK's hooded post and its leaf with
## a notch right out on the receiver, a SAW's drum, a Glock's plastic dot and
## white-lined notch, a 1911's little blade. Every gun had the same stalk and
## the same square of metal at the back, and every pistol the same three dots.
##
## What is looked over -- the tip of the front, the top of the notch or the
## middle of the ring -- is at the weapon's `sight` height (`Firearm.IRON_Y`),
## which is where the eye is put, so they line up when he aims.

## ---- a long gun: `front_z` where its front sight stands, `base` the top of
## what the pair of them stand on.
static func rifle(k: GunModel.Kit, g: Dictionary, front_z: float, base: float) -> void:
	var m := k.at("metal")
	var f := k.at("furn")
	var y: float = g["sight"]
	match String(g["id"]):
		"carbine":
			# the A-frame's top: a round post between two wings that splay
			# out, and the folding aperture at the back of the rail
			_post(m, y, front_z, 0.028, 0.0022)
			_wings(m, y, front_z, 0.0075, 0.004, 0.013)
			_ring_rear(m, y, 0.060, base, 0.0046, 0.0080)
			GunModel.blk(m, Vector3(0.006, 0.008, 0.008), Vector3(0.015, base + 0.008, 0.060))
		"dmr":
			# a pair that fold: a fine post in a round hood, a small aperture
			_post(m, y, front_z, 0.004, 0.0016)
			_ring(m, y, front_z, 0.0082, 0.0100, 0.008)
			_ring_rear(m, y, 0.062, base, 0.0036, 0.0072)
			GunModel.tube(m, 0.006, 0.006, 0.058, 0.066, Vector3(0.0105, y - 0.004, 0), 10)
		"scar":
			# the post on the gas block between two square ears; the rear on
			# its own block, the ring between two plates that guard it
			_post(m, y, front_z, 0.012, 0.0022)
			for sx in [-1.0, 1.0]:
				GunModel.blk(m, Vector3(0.0030, 0.020, 0.012), Vector3(sx * 0.0095, y - 0.005, front_z))
			GunModel.blk(m, Vector3(0.022, 0.006, 0.012), Vector3(0, y - 0.016, front_z))
			_ring_rear(m, y, 0.066, base, 0.0044, 0.0072)
			for sx in [-1.0, 1.0]:
				GunModel.blk(k.at("dark"), Vector3(0.003, y - base + 0.006, 0.014),
					Vector3(sx * 0.0125, (y + base) * 0.5 + 0.001, 0.066))
		"ak":
			# the post in its hood, open at the top; and no aperture: a leaf
			# on the block ahead of the receiver with a U cut in the end of it
			_post(m, y, front_z, 0.040, 0.0020)
			_ring(m, y - 0.0015, front_z, 0.0078, 0.0100, 0.010, 0.9)
			var rz := -0.142
			GunModel.slab(m, GunModel._p([-0.085, 0.034, rz - 0.004, 0.036, rz - 0.004, y - 0.008,
				-0.090, 0.038]), 0.0075)
			_notch(m, y, rz, 0.0030, 0.0085, 0.0055, 0.004)
			# the slide that sets its range
			GunModel.blk(m, Vector3(0.021, 0.005, 0.010), Vector3(0, 0.041, -0.112))
		"smg":
			# the MP7's fold down into a pair of pistol sights; up, a post
			# between ears and a ring
			_post(m, y, front_z, base, 0.0022)
			_wings(m, y, front_z, 0.0065, 0.002, 0.012)
			_ring_rear(m, y, 0.075, base, 0.0048, 0.0078)
		"vector":
			# polymer folders: thick tapered wings, a square housing round
			# the ring at the back
			_post(m, y, front_z, base, 0.0024)
			for sx in [-1.0, 1.0]:
				GunModel.slab(f, GunModel._p([front_z - 0.012, base - 0.002, front_z + 0.012, base - 0.002,
					front_z + 0.006, y + 0.003, front_z - 0.004, y + 0.003]), 0.0022, sx * 0.0100)
			GunModel.blk(f, Vector3(0.024, 0.006, 0.026), Vector3(0, base, front_z))
			_ring_rear(f, y, 0.070, base, 0.0046, 0.0076)
			for sx in [-1.0, 1.0]:
				GunModel.blk(f, Vector3(0.0035, y - base + 0.010, 0.010),
					Vector3(sx * 0.0115, (y + base) * 0.5 + 0.003, 0.070))
		"lmg":
			# a hooded post on a stalk off the gas block, and at the back the
			# aperture on its slide with the drums either side that set it
			_post(m, y, front_z, 0.040, 0.0022)
			_ring(m, y, front_z, 0.0088, 0.0108, 0.012)
			GunModel.blk(m, Vector3(0.012, y - 0.050, 0.012), Vector3(0, (y + 0.030) * 0.5, front_z))
			_ring_rear(m, y, 0.052, base - 0.004, 0.0042, 0.0074)
			GunModel.blk(m, Vector3(0.034, 0.010, 0.022), Vector3(0, base + 0.004, 0.052))
			for sx in [-1.0, 1.0]:
				_disc(m, 0.0075, sx * 0.017, sx * 0.023, base + 0.007, 0.052)
		"aa20":
			# a ghost ring, big enough to lose, and a fat post with a white
			# line down it
			_post(m, y, front_z, base - 0.010, 0.0036)
			GunModel.blk(k.at("white"), Vector3(0.0014, 0.008, 0.0006), Vector3(0, y - 0.005, front_z + 0.0027))
			_wings(m, y, front_z, 0.0095, 0.001, 0.016)
			_ring_rear(m, y, 0.070, base, 0.0066, 0.0094)
		"fifty":
			_post(m, y, front_z, base - 0.010, 0.0024)
			_wings(m, y, front_z, 0.0085, 0.003, 0.016)
			_ring_rear(m, y, 0.076, base, 0.0044, 0.0084)
			GunModel.blk(m, Vector3(0.026, 0.010, 0.026), Vector3(0, base + 0.002, 0.076))
		"sniper":
			_post(m, y, front_z, base, 0.0018)
			_wings(m, y, front_z, 0.0075, 0.002, 0.012)
			_ring_rear(m, y, 0.062, base, 0.0036, 0.0070)
		_:
			# a plain blade and a notch
			_post(m, y, front_z, base, 0.0030)
			_notch(m, y, 0.03, 0.0034, 0.0100, y - base, 0.008)

## ---- a hand gun: on its slide, whose top is at `top` and whose nose is at
## `sf`. The dots are the kit's "sdot", which goes back with the slide.
static func pistol(k: GunModel.Kit, g: Dictionary, top: float, sf: float) -> void:
	var sl := k.at("slide")
	var dt := k.at("sdot")
	var y: float = Firearm.IRON_Y.get(String(g["id"]), 0.039)
	var fz: float = sf + 0.011
	match String(g["id"]):
		"pistol":
			# the M17's: steel, square, and three lamps of tritium
			k.mats["sdot"] = MeshKit.mat(Color(0.45, 1.0, 0.50), 0.5, 0.0, Color(0.15, 0.55, 0.18))
			_blade(sl, y, fz, top, 0.0034, 0.0075)
			_disc_back(dt, 0.0011, Vector3(0, y - 0.0028, fz + 0.0040))
			_notch(sl, y, 0.045, 0.0024, 0.0095, y - top, 0.009)
			for sx in [-1.0, 1.0]:
				_disc_back(dt, 0.0011, Vector3(sx * 0.0058, y - 0.0028, 0.0497))
		"glock":
			# plastic: one fat white dot, and the notch outlined in white
			_blade(sl, y, fz, top, 0.0040, 0.0065)
			_disc_back(dt, 0.0015, Vector3(0, y - 0.0026, fz + 0.0035))
			_notch(sl, y, 0.046, 0.0027, 0.0098, y - top, 0.010)
			for sx in [-1.0, 1.0]:
				GunModel.blk(dt, Vector3(0.0009, 0.0042, 0.0005), Vector3(sx * 0.0034, y - 0.0023, 0.0512))
			GunModel.blk(dt, Vector3(0.0077, 0.0009, 0.0005), Vector3(0, y - 0.0048, 0.0512))
		"m1911":
			# the army's: a little half-moon blade and a small U in a dovetail,
			# nothing on either of them
			GunModel.slab(sl, GunModel._p([fz + 0.006, top, fz + 0.003, y - 0.0012, fz, y, fz - 0.004, y - 0.0016,
				fz - 0.007, top]), 0.0010)
			_notch(sl, y, 0.044, 0.0016, 0.0070, y - top, 0.007, 0.0026)
		"makarov":
			# lower still: a blade that is part of the slide, at the end of a
			# matted rib that runs back to a narrow notch
			GunModel.slab(sl, GunModel._p([fz + 0.010, top, fz, y, fz - 0.004, y, fz - 0.006, top]), 0.0011)
			for i in 14:
				GunModel.blk(sl, Vector3(0.0060, 0.0010, 0.0014), Vector3(0, top + 0.0022, fz + 0.014 + i * 0.0060))
			_notch(sl, y, 0.046, 0.0016, 0.0062, y - top, 0.008, 0.0028)
		"fiveseven":
			# tall, for the long sight line: a square target rear on its
			# ramp, adjustable, three white dots
			_blade(sl, y, fz, top, 0.0032, 0.010)
			_disc_back(dt, 0.0012, Vector3(0, y - 0.0032, fz + 0.0053))
			GunModel.slab(sl, GunModel._p([0.054, top, 0.052, y - 0.006, 0.040, y - 0.007, 0.024, top]), 0.0085)
			_notch(sl, y, 0.048, 0.0024, 0.0105, 0.0070, 0.005)
			for sx in [-1.0, 1.0]:
				_disc_back(dt, 0.0012, Vector3(sx * 0.0064, y - 0.0032, 0.0507))
			GunModel.tube(sl, 0.0022, 0.0022, 0.047, 0.049, Vector3(0.0112, y - 0.004, 0), 8)
		"qsz92":
			# a blade with a bar under the notch: a dot over a line
			_blade(sl, y, fz, top, 0.0034, 0.0070)
			_disc_back(dt, 0.0011, Vector3(0, y - 0.0026, fz + 0.0038))
			_notch(sl, y, 0.045, 0.0024, 0.0088, y - top, 0.008)
			GunModel.blk(dt, Vector3(0.0050, 0.0008, 0.0005), Vector3(0, y - 0.0052, 0.0492))
		_:
			_blade(sl, y, fz, top, 0.0035, 0.006)
			_notch(sl, y, 0.044, 0.0024, 0.0088, y - top, 0.007)

# ------------------------------------------------------------------ the parts

## A post on its stem, its tip at `y`.
static func _post(st: SurfaceTool, y: float, z: float, base: float, w: float) -> void:
	GunModel.blk(st, Vector3(w, 0.011, w), Vector3(0, y - 0.0055, z))
	GunModel.blk(st, Vector3(0.012, maxf(y - 0.011 - base, 0.003), 0.013), Vector3(0, (y - 0.011 + base) * 0.5, z))

## The wings either side of it, `gap` out from the middle at the foot and
## `splay` further at the top, up past the tip.
static func _wings(st: SurfaceTool, y: float, z: float, gap: float, splay: float, deep: float) -> void:
	for sx in [-1.0, 1.0]:
		for i in 4:
			var t: float = float(i) / 3.0
			GunModel.blk(st, Vector3(0.0024, 0.0056, deep * (1.0 - 0.35 * t)),
				Vector3(sx * (gap + splay * t * t), y - 0.0115 + 0.0155 * t, z))
	GunModel.blk(st, Vector3(gap * 2.0 + 0.0024, 0.004, deep), Vector3(0, y - 0.0130, z))

## A blade with a flat back, square to the eye.
static func _blade(st: SurfaceTool, y: float, z: float, base: float, w: float, deep: float) -> void:
	GunModel.slab(st, GunModel._p([z + deep * 0.5, base, z + deep * 0.5, y, z - deep * 0.1, y,
		z - deep * 0.6, base]), w * 0.5)

## A square notch: `gap` half its width, `half` half the width of the whole,
## `h` how far it stands under its top edge, `cut` how deep the notch is.
static func _notch(st: SurfaceTool, y: float, z: float, gap: float, half: float, h: float, deep: float,
		cut := 0.0044) -> void:
	for sx in [-1.0, 1.0]:
		GunModel.blk(st, Vector3(half - gap, h, deep), Vector3(sx * (half + gap) * 0.5, y - h * 0.5, z))
	if h > cut:
		GunModel.blk(st, Vector3(gap * 2.0 + 0.0002, h - cut, deep), Vector3(0, y - cut - (h - cut) * 0.5, z))

## An aperture on its stem.
static func _ring_rear(st: SurfaceTool, y: float, z: float, base: float, r: float, rr: float) -> void:
	_ring(st, y, z, r, rr, 0.005)
	var h: float = y - rr - base + 0.002
	if h > 0.0:
		GunModel.blk(st, Vector3(0.011, h, 0.006), Vector3(0, base + h * 0.5, z))
	GunModel.blk(st, Vector3(0.022, 0.005, 0.018), Vector3(0, base + 0.0015, z))

## A ring square to the bore, seen through: `r` its hole, `rr` its outside,
## `open` how much of the top is cut away (radians either side of straight up).
static func _ring(st: SurfaceTool, y: float, z: float, r: float, rr: float, deep: float, open := 0.0) -> void:
	if GunModel._rec_on:
		GunModel._rec.append(GunModel._p([z - deep * 0.5, y - rr, z + deep * 0.5, y - rr, z + deep * 0.5, y + rr,
			z - deep * 0.5, y + rr]))
		return
	GunModel._touched[st] = true
	var c := Vector3(0, y, z)
	var n := 20
	var a0: float = PI * 0.5 + open
	var span: float = TAU - open * 2.0
	var h := Vector3(0, 0, deep * 0.5)
	for i in n:
		var a: float = a0 + span * float(i) / n
		var b: float = a0 + span * float(i + 1) / n
		var da := Vector3(cos(a), sin(a), 0)
		var db := Vector3(cos(b), sin(b), 0)
		var dm: Vector3 = (da + db).normalized()
		MeshKit.quad_n(st, c + da * r + h, c + da * rr + h, c + db * rr + h, c + db * r + h, Vector3(0, 0, 1))
		MeshKit.quad_n(st, c + da * r - h, c + da * rr - h, c + db * rr - h, c + db * r - h, Vector3(0, 0, -1))
		MeshKit.quad_n(st, c + da * rr - h, c + da * rr + h, c + db * rr + h, c + db * rr - h, dm)
		MeshKit.quad_n(st, c + da * r - h, c + da * r + h, c + db * r + h, c + db * r - h, -dm)
	if open > 0.0:
		for a: float in [a0, a0 + span]:
			var d := Vector3(cos(a), sin(a), 0)
			MeshKit.quad_n(st, c + d * r - h, c + d * rr - h, c + d * rr + h, c + d * r + h, Vector3(0, 1, 0))

## A dot let into the back of a sight.
static func _disc_back(st: SurfaceTool, r: float, at: Vector3) -> void:
	GunModel.tube(st, r, r, at.z - 0.0006, at.z + 0.0002, Vector3(0, at.y, 0) + Vector3(at.x, 0, 0), 12)

## A knob on the side: a short drum across the gun.
static func _disc(st: SurfaceTool, r: float, x0: float, x1: float, y: float, z: float) -> void:
	var pts: Array = []
	for i in 12:
		pts.append(z + cos(TAU * float(i) / 12.0) * r)
		pts.append(y + sin(TAU * float(i) / 12.0) * r)
	GunModel.slab(st, GunModel._p(pts), absf(x1 - x0) * 0.5, (x0 + x1) * 0.5)
