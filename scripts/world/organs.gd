class_name Organs
extends RefCounted
## What is inside a man, for a round to go through, laid out as he is built:
##
##   the head: the skull, the brain and the cerebellum behind and under it,
##     the brainstem, the eyes, the nasal cavity, the jaw and the teeth, the
##     tongue, and the top three vertebrae of the neck;
##   the neck: four more vertebrae and the spinal cord in them, the windpipe
##     and the gullet, the carotid arteries and the jugular veins;
##   the chest: twelve thoracic vertebrae, twelve ribs a side curving round
##     from them and down to the breastbone, the collarbones and the shoulder
##     blades; the lungs, by lobe, the heart between them, the aorta up out of
##     it, over and down the back, the vena cava, the arteries out to the arms;
##   the belly: the liver, the stomach, the spleen, the pancreas, the kidneys
##     either side of the spine at the back, the bowel; five lumbar vertebrae;
##   the pelvis: its two wings, the sacrum, the pubis and the seat bones, the
##     bladder, the iliac arteries down into the legs;
##   the limbs: the humerus, the radius and the ulna, the brachial artery; the
##     femur, its head and neck, the femoral artery, the kneecap, the tibia and
##     the fibula, the artery behind the knee.
##
## Each a rounded shape -- an ellipsoid or a capsule -- in the frame of the
## joint it moves with (`Pilot`), with how badly a round through it hurts him.
## The trunk's are widened with him (`frames`): a broad man's ribs are as wide
## as his chest.
##
## `trace` follows a round's line into him and says what it passed through,
## in order, where it went in and out of each; `Pilot.bullet_hit` makes the
## damage of the hit from that, the bullet camera rides through it
## (`WoundView`), and the same list is what is drawn inside him when he is
## opened up (`Insides`).
##
## Only geometry and arithmetic on the joints he already has: nothing is added
## to the figure, so a crowd of the dead costs nothing until one of them is hit.

const BONE := Color(0.90, 0.86, 0.76)
const ARTERY := Color(0.86, 0.08, 0.08)
const VEIN := Color(0.36, 0.10, 0.30)
const NERVE := Color(0.96, 0.92, 0.70)

## Fields of an entry.
enum { NAME, JOINT, SHAPE, P, Q, R, K, COL, SIDE, IS_BONE, INDEX }
## Shapes: an ellipsoid (P its centre, Q its half-sizes) or a capsule (P to Q,
## R thick).
const ELL := 0
const CAP := 1
## Sides: one in the middle; one each side of the trunk, mirrored in X (his
## left is -X: he faces -Z); on a limb, on the inside of it (toward the middle
## of him), or on the outside.
const MID := 0
const PAIR := 1
const INSIDE := 2
const OUTSIDE := 3

const LIMBS := ["arm", "fore", "thigh", "shin"]

static var _list: Array = []
static var _by_joint: Dictionary = {}

## Every entry: [name, joint, shape, p, q, r, how hard he takes it, colour,
## side, a bone].
static func list() -> Array:
	if _list.is_empty():
		_build()
	return _list

static func of_joint(kind: String) -> Array:
	if _list.is_empty():
		_build()
	return _by_joint.get(kind, [])

static func _e(nm: String, j: String, c: Vector3, h: Vector3, k: float, col: Color, side := MID, bone := false) -> void:
	_list.append([nm, j, ELL, c, h, 0.0, k, col, side, bone])

static func _c(nm: String, j: String, a: Vector3, b: Vector3, r: float, k: float, col: Color, side := MID,
		bone := false) -> void:
	_list.append([nm, j, CAP, a, b, r, k, col, side, bone])

## Where the front of the spine is, at height `y` up the torso: the curves of
## the back -- forward at the neck, back over the chest, forward at the waist.
static func spine_z(y: float) -> float:
	var ys := [-0.12, 0.10, 0.25, 0.40, 0.47, 0.56, 0.62]
	var zs := [0.040, 0.036, 0.050, 0.046, 0.022, 0.006, 0.010]
	if y <= ys[0]:
		return zs[0]
	for i in range(1, ys.size()):
		if y <= ys[i]:
			return lerpf(zs[i - 1], zs[i], (y - ys[i - 1]) / (ys[i] - ys[i - 1]))
	return zs[zs.size() - 1]

static func _vertebra(nm: String, j: String, y: float, yt: float, r: float, k: float) -> void:
	# the body of it, and the spinous process out behind, down the back.
	# `y` up the torso, `yt` in the joint's own frame
	var z: float = spine_z(y)
	_c(nm, j, Vector3(0, yt + r * 0.35, z), Vector3(0, yt - r * 0.35, z), r, k, BONE, MID, true)
	_c(nm, j, Vector3(0, yt, z + r + 0.012), Vector3(0, yt - 0.012, z + r + 0.034), 0.0055, k, BONE, MID, true)

static func _build() -> void:
	_list = []
	# ---------------------------------------------------------------- head
	# (its frame: the top of the neck at the origin, the face toward -Z)
	_e("skull", "head", Vector3(0, 0.152, 0.008), Vector3(0.073, 0.072, 0.092), 1.5, BONE, MID, true)
	_e("brain", "head", Vector3(0, 0.153, 0.010), Vector3(0.064, 0.062, 0.082), 2.9, Color(0.86, 0.68, 0.68))
	_e("cerebellum", "head", Vector3(0, 0.112, 0.055), Vector3(0.046, 0.024, 0.030), 3.0, Color(0.80, 0.60, 0.62))
	_c("brainstem", "head", Vector3(0, 0.125, 0.028), Vector3(0, 0.070, 0.030), 0.013, 3.4, Color(0.82, 0.62, 0.60))
	_e("eye", "head", Vector3(0.031, 0.107, -0.075), Vector3(0.012, 0.012, 0.012), 1.8, Color(0.95, 0.95, 0.96), PAIR)
	_e("nasal cavity", "head", Vector3(0, 0.080, -0.068), Vector3(0.012, 0.022, 0.022), 1.1, Color(0.80, 0.45, 0.45))
	for sx in [-1.0, 1.0]:
		# the jaw, from in front of the ear down to its angle and round to the chin
		_c("jaw", "head", Vector3(sx * 0.047, 0.088, -0.002), Vector3(sx * 0.046, 0.036, -0.012), 0.007, 1.2, BONE, MID, true)
		_c("jaw", "head", Vector3(sx * 0.046, 0.036, -0.012), Vector3(sx * 0.012, 0.016, -0.050), 0.008, 1.2, BONE, MID, true)
	_e("teeth", "head", Vector3(0, 0.044, -0.056), Vector3(0.026, 0.013, 0.018), 1.0, Color(0.96, 0.94, 0.86), MID, true)
	_e("tongue", "head", Vector3(0, 0.040, -0.034), Vector3(0.020, 0.010, 0.028), 1.0, Color(0.80, 0.40, 0.42))
	_vertebra("C1 vertebra (atlas)", "head", 0.625, 0.065, 0.011, 3.0)
	_vertebra("C2 vertebra (axis)", "head", 0.595, 0.038, 0.011, 3.0)
	_vertebra("C3 vertebra", "head", 0.570, 0.010, 0.011, 2.8)
	_c("spinal cord (neck)", "head", Vector3(0, 0.075, 0.034), Vector3(0, -0.005, 0.030), 0.0065, 3.2, NERVE)
	# ---------------------------------------------------- neck and chest
	# (the torso's frame: the small of the back at the origin, the neck at
	# 0.47 and the head at 0.56)
	var cerv := ["C4", "C5", "C6", "C7"]
	for i in 4:
		var y: float = 0.550 - 0.024 * float(i)
		_vertebra("%s vertebra" % cerv[i], "torso", y, y, 0.011, 2.6)
	var ty: Array = []
	for i in 12:
		var y2: float = 0.450 - 0.0295 * float(i)
		ty.append(y2)
		_vertebra("T%d vertebra" % (i + 1), "torso", y2, y2, 0.013 + 0.0006 * float(i), 1.7)
	for i in 4:
		var y3: float = 0.095 - 0.031 * float(i)
		_vertebra("L%d vertebra" % (i + 1), "torso", y3, y3, 0.019, 1.6)
	# the cord down the canal behind the bodies, to the top of the lumbar
	# spine; below that the nerves (the cauda)
	var prev := Vector3(0, 0.560, spine_z(0.560) + 0.024)
	for y4 in [0.47, 0.40, 0.30, 0.20, 0.10]:
		var p := Vector3(0, y4, spine_z(y4) + 0.026)
		_c("spinal cord (neck)" if y4 >= 0.47 else "spinal cord", "torso", prev, p, 0.0065, 3.0 if y4 >= 0.47 else 2.6, NERVE)
		prev = p
	_c("cauda equina", "torso", prev, Vector3(0, -0.02, spine_z(-0.02) + 0.028), 0.0065, 1.8, NERVE)
	# twelve ribs a side, from the spine round to the front, falling as they
	# go; the first seven to the breastbone, the next three short of it, the
	# last two floating
	var rx := [0.062, 0.086, 0.100, 0.112, 0.120, 0.124, 0.126, 0.125, 0.121, 0.114, 0.104, 0.090]
	var rz := [0.050, 0.062, 0.070, 0.075, 0.079, 0.082, 0.084, 0.085, 0.084, 0.081, 0.077, 0.071]
	var reach := [2.86, 2.86, 2.86, 2.84, 2.82, 2.78, 2.72, 2.45, 2.30, 2.15, 1.80, 1.45]
	for i in 12:
		var ry: float = ty[i]
		var cz: float = spine_z(ry) + 0.012 - float(rz[i])
		var steps := 6
		var pv := Vector3.INF
		for s in steps + 1:
			var th: float = lerpf(0.18, float(reach[i]), float(s) / float(steps))
			var q := Vector3(float(rx[i]) * sin(th), ry - 0.075 * pow(th / PI, 1.4), cz + float(rz[i]) * cos(th))
			if pv != Vector3.INF:
				_c("rib %d" % (i + 1), "torso", pv, q, 0.0060, 0.9, BONE, PAIR, true)
			pv = q
	_c("sternum", "torso", Vector3(0, 0.445, -0.060), Vector3(0, 0.265, -0.086), 0.013, 1.0, BONE, MID, true)
	_c("sternum", "torso", Vector3(0, 0.265, -0.086), Vector3(0, 0.230, -0.080), 0.007, 1.0, BONE, MID, true)
	_c("clavicle", "torso", Vector3(0.022, 0.455, -0.064), Vector3(0.110, 0.462, -0.040), 0.0075, 0.9, BONE, PAIR, true)
	_c("clavicle", "torso", Vector3(0.110, 0.462, -0.040), Vector3(0.190, 0.458, 0.004), 0.0075, 0.9, BONE, PAIR, true)
	_e("scapula", "torso", Vector3(0.088, 0.355, 0.094), Vector3(0.048, 0.072, 0.010), 0.85, BONE, PAIR, true)
	_c("trachea", "torso", Vector3(0, 0.575, -0.034), Vector3(0, 0.390, -0.012), 0.0095, 1.7, Color(0.88, 0.78, 0.74))
	_c("bronchus", "torso", Vector3(0, 0.390, -0.012), Vector3(0.050, 0.350, 0.000), 0.0070, 1.5, Color(0.88, 0.78, 0.74), PAIR)
	_c("oesophagus", "torso", Vector3(0, 0.575, -0.012), Vector3(-0.012, 0.200, -0.010), 0.0065, 1.3, Color(0.82, 0.52, 0.50))
	_c("carotid artery", "torso", Vector3(0.022, 0.470, -0.026), Vector3(0.032, 0.610, -0.022), 0.0055, 2.1, ARTERY, PAIR)
	_c("jugular vein", "torso", Vector3(0.040, 0.470, -0.018), Vector3(0.044, 0.610, -0.008), 0.0070, 1.9, VEIN, PAIR)
	_c("subclavian artery", "torso", Vector3(0.022, 0.430, -0.030), Vector3(0.175, 0.432, 0.004), 0.0055, 1.6, ARTERY, PAIR)
	# the lungs: the right of three lobes, the left of two and smaller for the
	# heart in its side
	_e("right lung (upper lobe)", "torso", Vector3(0.072, 0.362, 0.004), Vector3(0.058, 0.076, 0.070), 1.35,
		Color(0.92, 0.62, 0.66))
	_e("right lung (middle lobe)", "torso", Vector3(0.078, 0.285, -0.044), Vector3(0.050, 0.040, 0.036), 1.3,
		Color(0.90, 0.58, 0.62))
	_e("right lung (lower lobe)", "torso", Vector3(0.076, 0.262, 0.024), Vector3(0.060, 0.074, 0.066), 1.3,
		Color(0.88, 0.56, 0.60))
	_e("left lung (upper lobe)", "torso", Vector3(-0.076, 0.360, 0.006), Vector3(0.055, 0.076, 0.068), 1.35,
		Color(0.92, 0.62, 0.66))
	_e("left lung (lower lobe)", "torso", Vector3(-0.082, 0.262, 0.028), Vector3(0.054, 0.072, 0.062), 1.3,
		Color(0.88, 0.56, 0.60))
	_e("heart", "torso", Vector3(-0.022, 0.290, -0.042), Vector3(0.048, 0.058, 0.042), 2.5, Color(0.62, 0.08, 0.10))
	_c("aorta", "torso", Vector3(-0.004, 0.300, -0.032), Vector3(-0.004, 0.372, -0.022), 0.0120, 2.3, ARTERY)
	_c("aorta", "torso", Vector3(-0.004, 0.372, -0.022), Vector3(-0.022, 0.382, 0.030), 0.0115, 2.3, ARTERY)
	_c("aorta", "torso", Vector3(-0.022, 0.372, 0.034), Vector3(-0.016, 0.100, 0.014), 0.0110, 2.2, ARTERY)
	_c("aorta", "torso", Vector3(-0.016, 0.100, 0.014), Vector3(-0.010, -0.010, 0.000), 0.0100, 2.1, ARTERY)
	_c("vena cava", "torso", Vector3(0.022, 0.380, -0.022), Vector3(0.022, 0.300, -0.024), 0.0110, 1.9, VEIN)
	_c("vena cava", "torso", Vector3(0.022, 0.240, 0.000), Vector3(0.020, -0.010, 0.004), 0.0110, 1.9, VEIN)
	# under the diaphragm
	_e("liver", "torso", Vector3(0.048, 0.172, -0.012), Vector3(0.088, 0.054, 0.074), 1.45, Color(0.45, 0.12, 0.10))
	_e("gallbladder", "torso", Vector3(0.060, 0.130, -0.058), Vector3(0.014, 0.022, 0.014), 1.1, Color(0.30, 0.45, 0.20))
	_e("stomach", "torso", Vector3(-0.056, 0.168, -0.040), Vector3(0.050, 0.044, 0.040), 1.05, Color(0.88, 0.62, 0.55))
	_e("spleen", "torso", Vector3(-0.092, 0.172, 0.036), Vector3(0.024, 0.044, 0.024), 1.5, Color(0.45, 0.10, 0.22))
	_e("pancreas", "torso", Vector3(-0.012, 0.122, 0.002), Vector3(0.062, 0.013, 0.018), 1.25, Color(0.90, 0.75, 0.55))
	_e("kidney", "torso", Vector3(0.062, 0.088, 0.046), Vector3(0.024, 0.048, 0.020), 1.35, Color(0.55, 0.16, 0.14), PAIR)
	_e("small intestine", "torso", Vector3(0, 0.035, -0.042), Vector3(0.085, 0.048, 0.050), 1.0, Color(0.86, 0.58, 0.55))
	_c("colon", "torso", Vector3(0.085, 0.062, -0.046), Vector3(-0.085, 0.066, -0.046), 0.020, 1.0, Color(0.74, 0.50, 0.44))
	# ---------------------------------------------------------------- hips
	_vertebra("L5 vertebra", "hips", -0.030, 0.082, 0.019, 1.5)
	_e("sacrum", "hips", Vector3(0, 0.030, 0.062), Vector3(0.036, 0.052, 0.018), 1.1, BONE, MID, true)
	_e("hip bone (ilium)", "hips", Vector3(0.086, 0.052, 0.010), Vector3(0.046, 0.050, 0.032), 1.0, BONE, PAIR, true)
	_e("hip bone (ischium)", "hips", Vector3(0.056, -0.075, 0.022), Vector3(0.020, 0.026, 0.020), 1.0, BONE, PAIR, true)
	_c("pubis", "hips", Vector3(0.070, -0.040, -0.020), Vector3(0.010, -0.072, -0.052), 0.012, 1.0, BONE, PAIR, true)
	_e("small intestine", "hips", Vector3(0, 0.072, -0.036), Vector3(0.090, 0.050, 0.052), 1.0, Color(0.86, 0.58, 0.55))
	_c("colon", "hips", Vector3(0.088, 0.000, -0.020), Vector3(0.088, 0.160, -0.030), 0.021, 1.0, Color(0.74, 0.50, 0.44))
	_c("colon", "hips", Vector3(-0.088, 0.160, -0.016), Vector3(-0.082, 0.000, -0.010), 0.019, 1.0, Color(0.74, 0.50, 0.44))
	_c("rectum", "hips", Vector3(-0.040, 0.000, 0.010), Vector3(0, -0.070, 0.040), 0.017, 1.0, Color(0.74, 0.50, 0.44))
	_e("bladder", "hips", Vector3(0, -0.058, -0.044), Vector3(0.034, 0.030, 0.030), 0.95, Color(0.92, 0.82, 0.55))
	_c("iliac artery", "hips", Vector3(-0.008, 0.120, 0.004), Vector3(0.080, -0.030, -0.022), 0.0075, 1.9, ARTERY, PAIR)
	# ---------------------------------------------------------------- arms
	_e("humerus (head)", "arm", Vector3(0, -0.005, 0.0), Vector3(0.022, 0.022, 0.022), 0.9, BONE, MID, true)
	_c("humerus", "arm", Vector3(0, -0.025, 0), Vector3(0, -0.285, 0), 0.0115, 0.85, BONE, MID, true)
	_c("brachial artery", "arm", Vector3(0.020, -0.040, -0.008), Vector3(0.012, -0.280, -0.018), 0.0045, 1.4, ARTERY, INSIDE)
	_c("radius", "fore", Vector3(0.009, -0.010, -0.004), Vector3(0.011, -0.255, -0.008), 0.0080, 0.75, BONE, OUTSIDE, true)
	_c("ulna", "fore", Vector3(-0.009, 0.010, 0.006), Vector3(-0.009, -0.250, 0.004), 0.0072, 0.75, BONE, OUTSIDE, true)
	_c("radial artery", "fore", Vector3(0.004, -0.030, -0.014), Vector3(0.012, -0.250, -0.014), 0.0035, 1.1, ARTERY, OUTSIDE)
	# ---------------------------------------------------------------- legs
	_e("femur (head)", "thigh", Vector3(0, 0.0, 0.0), Vector3(0.024, 0.024, 0.024), 1.1, BONE, MID, true)
	_c("femur (neck)", "thigh", Vector3(0, 0.0, 0.0), Vector3(0.030, -0.050, 0.004), 0.0150, 1.1, BONE, OUTSIDE, true)
	_c("femur", "thigh", Vector3(0.024, -0.055, 0.004), Vector3(0.0, -0.420, 0.0), 0.0150, 1.0, BONE, OUTSIDE, true)
	_c("femoral artery", "thigh", Vector3(0.024, -0.020, -0.030), Vector3(0.004, -0.380, 0.022), 0.0060, 1.8, ARTERY, INSIDE)
	_c("femoral vein", "thigh", Vector3(0.034, -0.020, -0.026), Vector3(0.010, -0.380, 0.026), 0.0065, 1.4, VEIN, INSIDE)
	_e("patella", "shin", Vector3(0, 0.010, -0.046), Vector3(0.020, 0.024, 0.010), 0.8, BONE, MID, true)
	_c("tibia", "shin", Vector3(0, -0.010, -0.014), Vector3(0, -0.410, -0.010), 0.0135, 0.85, BONE, MID, true)
	_c("fibula", "shin", Vector3(0.024, -0.030, 0.006), Vector3(0.020, -0.405, 0.002), 0.0070, 0.6, BONE, OUTSIDE, true)
	_c("popliteal artery", "shin", Vector3(0, 0.040, 0.028), Vector3(0.004, -0.090, 0.018), 0.0050, 1.5, ARTERY)
	_by_joint = {}
	for i in _list.size():
		(_list[i] as Array).append(i)
	for o in _list:
		var jn: String = o[JOINT]
		if not _by_joint.has(jn):
			_by_joint[jn] = []
		(_by_joint[jn] as Array).append(o)

## How hard a round that misses everything in the list still takes him, by
## the part it went into: the muscle and the fat.
const SOFT := {"head": 1.2, "torso": 0.75, "hips": 0.75, "arm": 0.55, "fore": 0.5, "thigh": 0.6, "shin": 0.55}

## The joints of `fig` by the names in the list, left and right: [joint, side].
static func joints(fig: Pilot) -> Array:
	return [["head", fig.head, 0], ["torso", fig.torso, 0], ["hips", fig.hips, 0],
		["arm", fig.arm_l, -1], ["arm", fig.arm_r, 1], ["fore", fig.fore_l, -1], ["fore", fig.fore_r, 1],
		["thigh", fig.leg_l, -1], ["thigh", fig.leg_r, 1], ["shin", fig.shin_l, -1], ["shin", fig.shin_r, 1]]

## How the trunk's insides are widened for the man they are in: [x, z].
static func trunk_scale(l: Dictionary) -> Vector3:
	if l.is_empty():
		return Vector3.ONE
	var bulk: float = float(l.get("bulk", 1.0))
	var mus: float = float(l.get("mus", 0.4))
	var bx: float = bulk * (0.91 if bool(l.get("female", false)) else 1.0) * (1.0 + (mus - 0.4) * 0.12)
	return Vector3(bx, 1.0, bulk)

## The frame each joint's insides are in: [kind, frame (world, with his scale
## and the trunk's widening), side, a key for it ("arm-1")]. `shown`: where
## each is drawn this frame, between physics ticks, rather than where the last
## tick left it -- for something drawn on him (`WoundView`).
static func frames(fig: Pilot, shown := false) -> Array:
	var out: Array = []
	var ts: Vector3 = trunk_scale(fig.civilian_look)
	var hs: Vector3 = hips_scale(fig.civilian_look)
	for jn in joints(fig):
		var j: Node3D = jn[1]
		if not is_instance_valid(j) or not j.is_visible_in_tree():
			continue
		var jx: Transform3D = j.get_global_transform_interpolated() if shown else j.global_transform
		out.append([jn[0], frame_of(jx, String(jn[0]), ts, hs), int(jn[2]), "%s%d" % [jn[0], jn[2]]])
	return out

## A joint's frame, widened as its insides are (`trunk_scale`).
static func frame_of(xf: Transform3D, kind: String, ts: Vector3, hs := Vector3.ZERO) -> Transform3D:
	if kind == "hips" and hs != Vector3.ZERO:
		return xf * Transform3D(Basis.from_scale(hs), Vector3.ZERO)
	if kind in ["torso", "hips"]:
		return xf * Transform3D(Basis.from_scale(ts), Vector3.ZERO)
	return xf

## How a pelvis is widened: as his trunk is, but a woman's the wider for
## it -- wider across the hips, where her trunk is narrower.
static func hips_scale(l: Dictionary) -> Vector3:
	var ts: Vector3 = trunk_scale(l)
	if bool(l.get("female", false)):
		ts.x *= 1.15
	return ts

## An entry placed for the side it is on: [centre or one end, other end].
static func placed(o: Array, side: int, sx: float) -> Array:
	var p: Vector3 = o[P]
	var q: Vector3 = o[Q]
	match int(o[SIDE]):
		PAIR:
			p.x *= sx
			if int(o[SHAPE]) == CAP:
				q.x *= sx
		INSIDE:
			p.x *= float(-side)
			if int(o[SHAPE]) == CAP:
				q.x *= float(-side)
		OUTSIDE:
			p.x *= float(side)
			if int(o[SHAPE]) == CAP:
				q.x *= float(side)
	return [p, q]

## Its name as he has it: left or right.
static func named(o: Array, kind: String, side: int, sx: float) -> String:
	var nm: String = o[NAME]
	if nm.begins_with("left ") or nm.begins_with("right "):
		return nm
	if int(o[SIDE]) == PAIR:
		return ("left " if sx < 0.0 else "right ") + nm
	if kind in LIMBS:
		return ("left " if side < 0 else "right ") + nm
	return nm

## Every organ and bone of `fig` the line `a` to `b` (world) passes through.
static func trace(fig: Pilot, a: Vector3, b: Vector3) -> Array:
	return trace_in(frames(fig), a, b)

## Every organ and bone in `frames` (`frames`) the line `a` to `b` passes
## through, in the order it meets them: [name, t_in, t_out, in (world), out
## (world), k, colour, frame, p, q, side, shape, r, bone, the entry's index
## in `list`, which side of a pair, the frame's key]. `t` along a-b.
static func trace_in(frs: Array, a: Vector3, b: Vector3) -> Array:
	var out: Array = []
	for fr in frs:
		var xf: Transform3D = fr[1]
		var inv: Transform3D = xf.affine_inverse()
		var la: Vector3 = inv * a
		var lb: Vector3 = inv * b
		# nothing in a joint the line does not come within half a metre of
		var mid: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3(0, 0.15, 0), la, lb)
		if mid.distance_to(Vector3(0, 0.15, 0)) > 0.6:
			continue
		var side: int = fr[2]
		var key: String = fr[3] if fr.size() > 3 else "%s%d" % [fr[0], side]
		for o in of_joint(String(fr[0])):
			var sxs: Array = [-1.0, 1.0] if int(o[SIDE]) == PAIR else [1.0]
			for sx in sxs:
				var pq: Array = placed(o, side, sx)
				var tt: Vector2 = _ell_hit(la, lb, pq[0], pq[1]) if int(o[SHAPE]) == ELL \
					else _cap_hit(la, lb, pq[0], pq[1], float(o[R]))
				if tt.x > tt.y:
					continue
				out.append([named(o, String(fr[0]), side, sx), tt.x, tt.y, a.lerp(b, tt.x), a.lerp(b, tt.y),
					float(o[K]), o[COL], xf, pq[0], pq[1], side, int(o[SHAPE]), float(o[R]), bool(o[IS_BONE]),
					int(o[INDEX]), float(sx), key])
	out.sort_custom(func(p: Array, q: Array) -> bool: return float(p[1]) < float(q[1]))
	return out

## Where the segment la-lb is in an ellipsoid: (t_in, t_out), or in > out.
static func _ell_hit(la: Vector3, lb: Vector3, c: Vector3, r: Vector3) -> Vector2:
	var p0: Vector3 = (la - c) / r
	var d: Vector3 = (lb - la) / r
	var aa: float = d.dot(d)
	if aa < 1e-12:
		return Vector2(1, 0)
	var bb: float = 2.0 * p0.dot(d)
	var cc: float = p0.dot(p0) - 1.0
	var disc: float = bb * bb - 4.0 * aa * cc
	if disc <= 0.0:
		return Vector2(1, 0)
	var sq: float = sqrt(disc)
	return _clip((-bb - sq) / (2.0 * aa), (-bb + sq) / (2.0 * aa))

static func _clip(t0: float, t1: float) -> Vector2:
	if t1 < 0.0 or t0 > 1.0:
		return Vector2(1, 0)
	return Vector2(maxf(t0, 0.0), minf(t1, 1.0))

## Where the segment la-lb is in a capsule p-q of radius r.
static func _cap_hit(la: Vector3, lb: Vector3, p: Vector3, q: Vector3, r: float) -> Vector2:
	var d: Vector3 = lb - la
	# a quick miss first: the line's nearest to the bone's middle
	var mid: Vector3 = (p + q) * 0.5
	var reach: float = p.distance_to(q) * 0.5 + r
	var near_p: Vector3 = Geometry3D.get_closest_point_to_segment(mid, la, lb)
	if near_p.distance_squared_to(mid) > reach * reach:
		return Vector2(1, 0)
	var t_in := INF
	var t_out := -INF
	var ba: Vector3 = q - p
	var oa: Vector3 = la - p
	var baba: float = ba.dot(ba)
	var bard: float = ba.dot(d)
	var baoa: float = ba.dot(oa)
	var dd: float = d.dot(d)
	if dd < 1e-12:
		return Vector2(1, 0)
	# the side of it: roots on the cylinder between its ends
	var a: float = baba * dd - bard * bard
	if absf(a) > 1e-12:
		var b: float = baba * d.dot(oa) - baoa * bard
		var c: float = baba * oa.dot(oa) - baoa * baoa - r * r * baba
		var h: float = b * b - a * c
		if h >= 0.0:
			var sh: float = sqrt(h)
			for t in [(-b - sh) / a, (-b + sh) / a]:
				var y: float = baoa + t * bard
				if y >= 0.0 and y <= baba:
					t_in = minf(t_in, t)
					t_out = maxf(t_out, t)
	# and its round ends
	for e in [p, q]:
		var oe: Vector3 = la - e
		var bb: float = oe.dot(d)
		var cc: float = oe.dot(oe) - r * r
		var hh: float = bb * bb - dd * cc
		if hh >= 0.0:
			var s: float = sqrt(hh)
			t_in = minf(t_in, (-bb - s) / dd)
			t_out = maxf(t_out, (-bb + s) / dd)
	if t_in > t_out:
		return Vector2(1, 0)
	return _clip(t_in, t_out)

## The same thing gone through twice (a rib's two pieces, the aorta's arch and
## its way down) said once: the path as it reads.
static func merged(path: Array) -> Array:
	var out: Array = []
	var seen := {}
	for p in path:
		var nm: String = p[0]
		if seen.has(nm):
			continue
		seen[nm] = true
		out.append(p)
	return out

## How hard a round that went through `path` into `part` takes him: the
## worst thing it went through, and a little more for each other organ, and
## less for each bone, it went through.
static func harm(part: String, path: Array) -> float:
	var key: String = part.trim_suffix("_l").trim_suffix("_r")
	var k: float = float(SOFT.get(key, 0.75))
	var worst := 0.0
	var extra := 0.0
	for p in merged(path):
		worst = maxf(worst, float(p[5]))
		extra += 0.03 if bool(p[13]) else 0.08
	if worst > 0.0:
		k = maxf(k, worst) + maxf(extra - 0.08, 0.0)
	return minf(k, 3.6)
