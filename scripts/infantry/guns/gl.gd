extends RefCounted
## The Milkor MGL, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.
##
## A 40 mm revolver: a short fat barrel you can see down, the yoke it screws
## into, a railed strap over the top to the plate behind, and between the two
## the drum -- six tubes round a hub, the top one in line with the barrel. The
## drum turns a tube a shot, and swings out to the left on a crane to be
## emptied and filled (`drum_action.gd`).

const BORE_Y := 0.004
## The drum: how far its tubes are from its axis, the axis, and its two ends.
const CH_R := 0.042
const AXIS_Y := BORE_Y - CH_R
const REAR := -0.046
const FRONT := -0.172
## A tube of it, inside and out, and the plates it turns between.
const TUBE_IN := 0.0200
const TUBE_OUT := 0.0209
const PLATE := 0.012
## The crane's hinge, along the bore below the drum.
const HINGE := Vector3(-0.014, -0.110, 0.0)

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["metal"] = MeshKit.mat(Color(0.135, 0.138, 0.142), 0.50, 0.22)
	k.mats["dark"] = MeshKit.mat(Color(0.045, 0.045, 0.048), 0.75, 0.1)
	k.mats["furn"] = MeshKit.mat(Color(0.095, 0.098, 0.092), 0.86, 0.02)
	k.mats["barrel"] = MeshKit.mat(Color(0.175, 0.178, 0.182), 0.42, 0.30)
	k.mats["cylinder"] = MeshKit.mat(Color(0.27, 0.285, 0.22), 0.46, 0.22)
	k.mats["crane"] = k.mats["metal"]
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var end: float = -ln - 0.02
	var back: float = 0.09 + float(g["stock"])
	var y := BORE_Y
	var yoke: float = FRONT - 0.008
	# ---- the barrel, open all the way through: a collar where it goes into
	# the yoke, cooling rings, and a thicker lip at the muzzle
	var b := k.at("barrel")
	pipe(b, TUBE_IN, 0.0245, yoke, end, Vector3(0, y, 0), 24, d)
	pipe(m, 0.0240, 0.0300, yoke - 0.010, yoke - 0.032, Vector3(0, y, 0), 24)
	for i in 4:
		var rz: float = end + 0.030 + float(i) * 0.011
		pipe(b, 0.0240, 0.0268, rz, rz - 0.005, Vector3(0, y, 0), 24)
	pipe(m, TUBE_IN, 0.0285, end + 0.014, end, Vector3(0, y, 0), 24, d)
	# ---- the yoke in front of the drum: up to the strap, down to the hinge
	var cheek := GunModel._p([yoke, 0.034, yoke - 0.010, 0.034, yoke - 0.016, 0.020, yoke - 0.016, -0.030,
		yoke - 0.010, -0.118, yoke, -0.118])
	for sx in [-1.0, 1.0]:
		GunModel.slab(m, cheek, 0.0035, sx * 0.0240)
	GunModel.slab(m, GunModel._p([yoke, -0.020, yoke - 0.012, -0.020, yoke - 0.009, -0.118, yoke, -0.118]), 0.0215)
	GunModel.slab(m, GunModel._p([yoke, 0.027, yoke - 0.012, 0.027, yoke - 0.010, 0.036, yoke, 0.036]), 0.0215)
	# ---- the strap over the drum and the rail along it, out over the barrel
	GunModel.slab(m, GunModel._p([REAR + 0.030, 0.0290, REAR + 0.030, 0.034, REAR + 0.022, 0.0400,
		yoke - 0.060, 0.0400, yoke - 0.068, 0.0350, yoke - 0.060, 0.0310, yoke - 0.012, 0.0290]), 0.0125)
	GunModel.rail(m, REAR + 0.022, yoke - 0.058, 0.0390, 0.0105)
	# lightening cuts down its sides
	for i in 4:
		GunModel.blk(d, Vector3(0.0256, 0.0040, 0.016), Vector3(0, 0.0345, REAR - 0.022 - float(i) * 0.027))
	# ---- the plate behind it, which closes the tubes: round, a flat down to
	# the hinge, and a ring of bolts
	var pz: float = REAR + 0.003
	GunModel.tube(m, 0.0600, 0.0600, pz, pz + PLATE * 0.6, Vector3(0, AXIS_Y, 0), 30)
	GunModel.tube(m, 0.0600, 0.0510, pz + PLATE * 0.6, pz + PLATE, Vector3(0, AXIS_Y, 0), 30)
	GunModel.slab(m, GunModel._p([pz, -0.070, pz + PLATE * 0.8, -0.070, pz + PLATE * 0.8, -0.118, pz, -0.118]), 0.0230)
	GunModel.slab(m, GunModel._p([pz, 0.0, pz + PLATE, 0.0, pz + PLATE, 0.036, pz, 0.036]), 0.0200)
	for i in 6:
		var a: float = TAU * (float(i) + 0.5) / 6.0
		GunModel.tube(d, 0.0032, 0.0032, pz + PLATE * 0.8, pz + PLATE + 0.0012,
			Vector3(cos(a) * 0.044, AXIS_Y + sin(a) * 0.044, 0), 8)
	# the release on the left of it, under the support hand's thumb
	GunModel.blk(d, Vector3(0.006, 0.016, 0.018), Vector3(-0.0590, AXIS_Y + 0.006, pz + 0.008))
	# ---- the receiver behind the plate, the trigger and the pistol grip
	var rz0: float = pz + PLATE - 0.002
	GunModel.slab(m, GunModel._p([rz0, -0.052, rz0, 0.026, 0.000, 0.026, 0.052, 0.014, 0.078, 0.008,
		0.078, -0.034, 0.062, -0.050]), 0.0165)
	GunModel.slab(d, GunModel._p([-0.020, -0.034, -0.020, 0.010, 0.030, 0.006, 0.046, -0.004, 0.046, -0.034]), 0.0172)
	for sx in [-1.0, 1.0]:
		# the safety, and the pins through it
		GunModel.blk(m, Vector3(0.005, 0.006, 0.020), Vector3(sx * 0.0185, -0.040, 0.030))
		for sp in [Vector2(-0.024, -0.044), Vector2(0.056, -0.012)]:
			GunModel.blk(d, Vector3(0.0012, 0.0055, 0.0055), Vector3(sx * 0.0169, sp.y, sp.x))
	GunModel.pistol_grip(f)
	GunModel.trigger_guard(m)
	# ---- the stock: two rods back from the hinge block, a cheek piece on
	# them, and the butt
	GunModel.blk(m, Vector3(0.036, 0.040, 0.020), Vector3(0, -0.013, 0.082))
	for ry in [0.000, -0.028]:
		GunModel.tube(m, 0.0065, 0.0065, 0.085, back - 0.016, Vector3(0, ry, 0), 10)
	GunModel.slab(f, GunModel._p([0.122, -0.006, 0.122, 0.012, 0.134, 0.018, back - 0.014, 0.018,
		back - 0.014, -0.006]), 0.0150)
	GunModel.slab(f, GunModel._p([back - 0.022, 0.026, back - 0.004, 0.028, back, 0.010, back - 0.002, -0.040,
		back + 0.002, -0.094, back - 0.014, -0.098, back - 0.030, -0.040]), 0.0175)
	for i in 5:
		GunModel.blk(d, Vector3(0.0352, 0.0030, 0.004), Vector3(0, 0.010 - float(i) * 0.020, back - 0.001))
	# ---- the crane: an arm in front of the drum down to the hinge, and the
	# pin along it under the drum
	var cr := k.at("crane")
	k.pivots["crane"] = HINGE
	GunModel.slab(cr, GunModel._p([FRONT - 0.002, AXIS_Y + 0.012, FRONT - 0.007, AXIS_Y + 0.012,
		FRONT - 0.007, HINGE.y - 0.006, FRONT - 0.002, HINGE.y - 0.006]), 0.0110, HINGE.x * 0.5)
	GunModel.tube(cr, 0.0055, 0.0055, REAR, FRONT - 0.007, HINGE, 10)
	# ---- the drum
	var cy := k.at("cylinder")
	var cc := Vector3(0, AXIS_Y, (REAR + FRONT) * 0.5)
	k.pivots["cylinder"] = cc
	k.pivots["chambers"] = [CH_R, REAR - cc.z]
	GunModel.tube(cy, 0.0212, 0.0212, REAR - 0.002, FRONT + 0.002, Vector3(0, AXIS_Y, 0), 18)
	GunModel.tube(cy, 0.0100, 0.0100, REAR + 0.002, FRONT - 0.003, Vector3(0, AXIS_Y, 0), 12)
	for i in 6:
		var a: float = PI * 0.5 + TAU * float(i) / 6.0
		var at := Vector3(cos(a) * CH_R, AXIS_Y + sin(a) * CH_R, 0)
		pipe(cy, TUBE_IN, TUBE_OUT, REAR, FRONT, at, 24, k.at("bores"))
		# bands round it, front and back
		for bz in [REAR - 0.006, REAR - 0.070, FRONT + 0.014]:
			pipe(cy, TUBE_OUT - 0.0004, TUBE_OUT + 0.0012, bz, bz - 0.008, at, 24)
		# the web in the flute between two of them
		var w: float = a + TAU / 12.0
		GunModel.tube(cy, 0.0050, 0.0050, REAR - 0.001, FRONT + 0.001,
			Vector3(cos(w) * 0.0455, AXIS_Y + sin(w) * 0.0455, 0), 8)
	GunModel.sights(k, g, end + 0.03, 0.0480)

## A tube open at both ends: its outside, its bore (into `inner`, for one that
## is another colour inside) and its two lips.
static func pipe(st: SurfaceTool, ri: float, ro: float, z0: float, z1: float, at: Vector3, seg := 20,
		inner: SurfaceTool = null) -> void:
	if GunModel._rec_on:
		GunModel.tube(st, ro, ro, z0, z1, at, seg)
		return
	GunModel._touched[st] = true
	var bore: SurfaceTool = inner if inner != null else st
	GunModel._touched[bore] = true
	var c := Vector3(at.x, at.y, 0.0)
	MeshKit.cone(st, ro, ro, z0, z1, c, seg, false)
	MeshKit.cone_in(bore, ri, ri, z0, z1, c, seg)
	for e in [[z0, signf(z0 - z1)], [z1, signf(z1 - z0)]]:
		var o: Vector3 = c + Vector3(0, 0, e[0])
		for i in seg:
			var a0: float = TAU * float(i) / float(seg)
			var a1: float = TAU * float(i + 1) / float(seg)
			var u := Vector3(cos(a0), sin(a0), 0)
			var v := Vector3(cos(a1), sin(a1), 0)
			MeshKit.quad_n(st, o + u * ri, o + u * ro, o + v * ro, o + v * ri, Vector3(0, 0, e[1]))

# ------------------------------------------------------------------ the round
const CASE_LEN := 0.046
static var _live: ArrayMesh = null
static var _spent: ArrayMesh = null

## A 40 mm round, base at z 0 and nose forward (-z): the aluminium case with
## its rim and primer, and the olive body, copper band and gold nose out of it.
## Of one in a tube there is only the base to be seen, and that says which it is:
## gold with a bright copper primer, where a fired one is grey with soot round a
## black hole. (They were the same silver disc, and with some of each in the drum
## it was not to be seen that the ones thrown out were the fired ones.)
static func grenade() -> ArrayMesh:
	if _live == null:
		_live = _case(true)
		var body := MeshKit.begin()
		MeshKit.cone(body, 0.0186, 0.0186, -CASE_LEN, -0.070, Vector3.ZERO, 18)
		_add(_live, body, MeshKit.mat(Color(0.27, 0.30, 0.17), 0.6, 0.1))
		var band := MeshKit.begin()
		MeshKit.cone(band, 0.0192, 0.0192, -CASE_LEN - 0.003, -CASE_LEN - 0.008, Vector3.ZERO, 18)
		_add(_live, band, MeshKit.mat(Color(0.72, 0.40, 0.22), 0.35, 0.9))
		var nose := MeshKit.begin()
		MeshKit.cone(nose, 0.0186, 0.0165, -0.070, -0.083, Vector3.ZERO, 18)
		MeshKit.cone(nose, 0.0165, 0.0105, -0.083, -0.094, Vector3.ZERO, 18)
		MeshKit.cone(nose, 0.0105, 0.0040, -0.094, -0.099, Vector3.ZERO, 18)
		_add(_live, nose, MeshKit.mat(Color(0.83, 0.65, 0.22), 0.35, 0.8))
	return _live

## The case alone, fired: its mouth open and black inside.
static func spent_case() -> ArrayMesh:
	if _spent == null:
		_spent = _case(false)
		var soot := MeshKit.begin()
		MeshKit.cone_in(soot, 0.0178, 0.0178, -0.006, -CASE_LEN, Vector3.ZERO, 18)
		MeshKit.cone(soot, 0.0178, 0.0178, -0.004, -0.006, Vector3.ZERO, 18)
		_add(_spent, soot, MeshKit.mat(Color(0.05, 0.045, 0.04), 0.95, 0.0))
	return _spent

static func _case(full: bool) -> ArrayMesh:
	var st := MeshKit.begin()
	MeshKit.cone(st, 0.0192, 0.0192, -0.0010, -CASE_LEN, Vector3.ZERO, 20, full)
	var m: ArrayMesh = MeshKit.finish(st, MeshKit.mat(Color(0.66, 0.67, 0.66) if full
		else Color(0.40, 0.39, 0.38), 0.34 if full else 0.6, 0.85))
	# the rim is as wide as the mouth of the tube, so it stops there
	var rim := MeshKit.begin()
	MeshKit.cone(rim, 0.0206, 0.0206, 0.0015, -0.0010, Vector3.ZERO, 20)
	_add(m, rim, MeshKit.mat(Color(0.80, 0.63, 0.24) if full else Color(0.27, 0.265, 0.26), 0.36 if full else 0.7,
		0.85 if full else 0.6))
	var pr := MeshKit.begin()
	MeshKit.cone(pr, 0.0058 if full else 0.0066, 0.0058 if full else 0.0066, 0.0022 if full else 0.0017, 0.0,
		Vector3.ZERO, 12)
	_add(m, pr, MeshKit.mat(Color(0.86, 0.45, 0.26) if full else Color(0.03, 0.028, 0.025), 0.3 if full else 0.95,
		0.85 if full else 0.0))
	return m

static func _add(m: ArrayMesh, st: SurfaceTool, mat: Material) -> void:
	st.commit(m)
	m.surface_set_material(m.get_surface_count() - 1, mat)
