class_name BodySculpt
extends RefCounted
## A person sculpted as one surface (`Sculpt`, native): the trunk, the
## shoulders and the limbs as rounded shapes blended into one another --
## ribcage, pectorals, the trapezius up to the neck, deltoids, biceps and
## triceps, forearms, glutes, thighs, calves -- so an arm grows out of the
## shoulder the way it does on a person, and bends there. Built in the "A"
## pose (arms out, legs a little apart), where nothing touches that should
## not join, and bound to `Pilot`'s joints in that pose; the joints move it
## from then on (`BodySkin.pose`), exactly as they move the parts.
##
## Clothes are the colour of the body under them where they cover it, a
## few millimetres proud of it: a sleeve stops where the colour does. What
## it is made of rides in the colour's alpha (`Flesh` body shader): skin,
## cotton, denim, wool, leather.

## The arms out from the sides, and the legs, while it is sculpted.
const ARM_OUT := 0.30
const LEG_OUT := 0.07
## The grid it is meshed on: a centimetre and a bit.
const CELL := 0.013
## How far colour and bone weights blend between shapes.
const SOFT := 0.034

const SKIN_K := 1.0
const COTTON := 0.0
const DENIM := 0.2
const WOOL := 0.4
const LEATHER := 0.6

static func available() -> bool:
	return ClassDB.class_exists(&"Sculpt")

## The bones' rest transforms (his frame) in the A pose, by `BodySkin.bones_of`.
static func rest_pose(fig: Pilot) -> Array:
	var bl: Array = all_bones(fig)
	var out: Array = []
	var by := {}
	for i in bl.size():
		var nm: String = bl[i][0]
		var j: Node3D = bl[i][1]
		var rot := Basis()
		if nm.begins_with("arm") or nm.begins_with("fore"):
			rot = Basis(Vector3.BACK, ARM_OUT * (-1.0 if nm.ends_with("_l") else 1.0))
		elif nm.begins_with("leg") or nm.begins_with("shin") or nm.begins_with("foot"):
			rot = Basis(Vector3.BACK, LEG_OUT * (-1.0 if nm.ends_with("_l") else 1.0))
		elif j.has_meta("rest_b"):
			# a joint built turned (the thumb): turned so at rest
			rot = j.get_meta("rest_b")
		var par: String = bl[i][2]
		var xf: Transform3D
		if par == "":
			xf = Transform3D(rot, BodySkin._rest_of(fig, j))
		else:
			var pt: Transform3D = by[par]
			if nm.begins_with("arm") or nm.begins_with("fore") or nm.begins_with("leg") or nm.begins_with("shin") \
					or nm.begins_with("foot") or nm in ["head", "torso"]:
				xf = Transform3D(rot, pt * j.position)
			else:
				# a hand's: turned with what it hangs from, and its own turn on that
				xf = Transform3D(pt.basis * rot, pt * j.position)
		by[nm] = xf
		out.append(xf)
	return out

## Every bone, the body's and the hands' (`BodySkin`).
static func all_bones(fig: Pilot) -> Array:
	return BodySkin.bones_of(fig) + BodySkin.hand_bones(fig)

## A hand, sculpted on its bones: the palm, and each finger and the thumb a
## joint at a time, so the fingers close round what they hold (`Pilot.
## _grip_fingers`) as the flesh of a hand and not a bunch of capsules.
static func _hands(s: PackedFloat32Array, fig: Pilot, l: Dictionary, rest: Array, only := "") -> void:
	var bl: Array = all_bones(fig)
	var at := {}
	for i in bl.size():
		at[bl[i][0]] = i
	var skin: Color = l["skin"]
	var female: bool = l["female"]
	var k: float = 0.92 if female else 1.0
	for side in ["l", "r"]:
		if not at.has(side + "_palm") or (only != "" and side != only):
			continue
		var arm: String = String(l.get("arm_" + side, "arm"))
		var col: Color = skin
		var mat: float = SKIN_K
		if bool(l.get("helmet", false)):
			col = Pilot.GLOVE
			mat = LEATHER
		elif arm == "mech":
			col = Pilot.METAL
			mat = LEATHER
		var fit: float = 0.002 if mat != SKIN_K else 0.0
		var pi: int = at[side + "_palm"]
		var pb: Transform3D = rest[pi]
		# the palm: broad and flat, thicker at the heel
		_shape(s, 2, 0, pb * Vector3(0, -0.006, 0.0), Vector3(0.040, 0.044, 0.014) * k + Vector3.ONE * fit, 0.012, 0,
			0.014, pi, col, mat)
		# the heel of the hand, and the ball of the thumb
		_shape(s, 1, 0, pb * Vector3(0, 0.026, 0.002), Vector3(0.034, 0.024, 0.017) * k + Vector3.ONE * fit, 0, 0,
			0.016, at[side + "_wrist"], col, mat)
		var tsx: float = -1.0 if side == "r" else 1.0
		_shape(s, 1, 0, pb * Vector3(tsx * 0.024, 0.008, -0.008), Vector3(0.016, 0.022, 0.013) * k, 0, 0, 0.012, pi, col, mat)
		for fi in 4:
			for j in 3:
				var nm: String = "%s_f%d_%d" % [side, fi, j]
				if not at.has(nm):
					continue
				var bi: int = at[nm]
				var bx: Transform3D = rest[bi]
				var ln: float = float(Pilot.FINGER_LEN[j]) * (0.85 if absf(float(Pilot.FINGER_AT[fi])) > 0.02 else 1.0)
				# fuller than the bones they hang on, and one finger at the knuckles,
				# not three pieces
				var r: float = Pilot.FINGER_R * 1.06 * (1.0 - 0.08 * j) * k * (0.9 if fi == 3 else 1.0) + fit
				# into the palm softly; to the next finger only a crease
				_cone(s, bx.origin, bx * Vector3(0, -ln + r * 0.7, 0), r, r * 0.94, 0.007 if j == 0 else 0.0025,
					bi, col, mat)
		for j in 2:
			var tn: String = "%s_t%d" % [side, j]
			if not at.has(tn):
				continue
			var tb: Transform3D = rest[at[tn]]
			var tl: float = 0.040 if j == 0 else 0.032
			_cone(s, tb.origin, tb * Vector3(0, -tl, 0), (0.014 if j == 0 else 0.012) * k + fit, 0.0112 * k + fit,
				0.010, at[tn], col, mat)

# ------------------------------------------------------------------ shapes
static func _shape(out: PackedFloat32Array, kind: int, op: int, a: Vector3, b: Vector3, ra: float, rb: float,
		k: float, bone: int, col: Color, kind_a: float, owns := true) -> void:
	out.append_array(PackedFloat32Array([kind, op, a.x, a.y, a.z, b.x, b.y, b.z, ra, rb, k, bone,
		col.r, col.g, col.b, kind_a, 1.0 if owns else 0.0, 0, 0, 0]))

static func _cone(out: PackedFloat32Array, a: Vector3, b: Vector3, ra: float, rb: float, k: float, bone: int,
		col: Color, mat: float) -> void:
	_shape(out, 0, 0, a, b, ra, rb, k, bone, col, mat)

static func _ell(out: PackedFloat32Array, c: Vector3, r: Vector3, k: float, bone: int, col: Color, mat: float) -> void:
	_shape(out, 1, 0, c, r, 0, 0, k, bone, col, mat)

## Every shape of his body below the neck, in his frame, in the A pose.
## `l` his look (`Look`), `rest` from `rest_pose`.
static func body_shapes(fig: Pilot, l: Dictionary, rest: Array) -> PackedFloat32Array:
	return body_shapes_of(l, rest, fig.lost, fig.holes, bone_names(fig))

## The names of his bones, in order (`all_bones`): all that carving a hole
## wants of them.
static func bone_names(fig: Pilot) -> Array:
	var out: Array = []
	for b in all_bones(fig):
		out.append([b[0]])
	return out

## His body's shapes, from what he is (`l`), how he stands at rest (`rest`),
## the parts he has lost, the holes in him and his bones' names -- nothing of
## the figure itself, so a body can be sculpted again after he is gone
## (`Ragdoll`).
static func body_shapes_of(l: Dictionary, rest: Array, lost: Dictionary, holes: Array, bones: Array) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	var female: bool = l["female"]
	var fat: float = float(l["fat"])
	var mus: float = float(l["mus"])
	var bulk: float = float(l["bulk"])
	var skin: Color = l["skin"]
	var top: String = l["top"]
	var top_col: Color = l["top_col"]
	var coat: bool = top in ["jacket", "suit"]
	var outer: Color = l["jacket_col"] if coat else top_col
	var bottom: String = l["bottom"]
	var bot_col: Color = l["bottom_col"]
	var skirted: bool = bottom == "skirt" or top == "dress"
	if top == "dress":
		bot_col = top_col
	var bot_mat: float = DENIM if bottom == "jeans" else COTTON
	var top_mat: float = WOOL if top == "hoodie" or coat else COTTON
	var sleeves: String = "none" if top in ["tank", "dress"] else ("short" if top == "tee" else "long")
	var bare_legs: bool = skirted or bottom == "shorts"
	var shoes: String = l["shoes"]
	var shoe_col: Color = skin if shoes == "bare" else (l["shoe_col"] as Color)
	var shoe_mat: float = SKIN_K if shoes == "bare" else LEATHER
	var fit: float = 0.006 if not coat else 0.012
	var W: float = bulk * (1.0 + (fat - 0.3) * 0.25)
	var F: float = 1.0 + maxf(fat - 0.3, 0.0) * 0.9
	var M: float = 1.0 + (mus - 0.4) * 0.5
	var hips_at: Vector3 = (rest[0] as Transform3D).origin
	var torso_at: Vector3 = (rest[1] as Transform3D).origin
	var head_at: Vector3 = (rest[2] as Transform3D).origin
	var y0: float = torso_at.y        # the waist
	# -------------------------------------------------------------- pelvis
	# A woman wider at the hips than at the ribs, a man the other way round:
	# her pelvis broader and her seat fuller and set wider, and the curve out
	# over the top of each thigh below her waist; his hips narrow under a
	# wider back
	var pw: float = (0.178 if female else 0.148) * W
	_ell(s, hips_at + Vector3(0, -0.01, 0.0), Vector3(pw, 0.11, 0.105 * W), 0.0, 0, bot_col, bot_mat)
	for sx in [-1.0, 1.0]:
		# the seat
		_ell(s, hips_at + Vector3(sx * (0.074 if female else 0.066), -0.045, 0.058 if female else 0.052),
			Vector3(0.078, 0.085, 0.075) * W * (1.14 if female else 0.98), 0.04, 0, bot_col, bot_mat)
		if female:
			_ell(s, hips_at + Vector3(sx * 0.125, -0.075, 0.005), Vector3(0.062, 0.095, 0.075) * W * (1.0 + fat * 0.4),
				0.05, 0, bot_col, bot_mat)
	# ------------------------------------------------------------- the trunk
	var waist_w: float = (0.116 if female else 0.140) * W
	_ell(s, Vector3(0, y0 + 0.04, -0.005), Vector3(waist_w, 0.12, 0.098 * W * F) + Vector3.ONE * fit, 0.05, 1, top_col, top_mat)
	if fat > 0.35:
		# a belly, forward and low
		_ell(s, Vector3(0, y0 + 0.01, -0.045), Vector3(0.12, 0.10, 0.08) * W * (fat - 0.1), 0.06, 1, top_col, top_mat)
	# the ribcage, broader than deep, and the back over it
	var chest_w: float = (0.143 if female else 0.168) * bulk * (1.0 + (mus - 0.4) * 0.12)
	_ell(s, Vector3(0, y0 + 0.24, 0.0), Vector3(chest_w, 0.17, 0.105 * bulk) + Vector3.ONE * fit, 0.05, 1, top_col, top_mat)
	_ell(s, Vector3(0, y0 + 0.28, 0.04), Vector3(chest_w * 1.05, 0.13, 0.075) + Vector3.ONE * fit, 0.05, 1, top_col, top_mat)
	if female:
		for sx in [-1.0, 1.0]:
			# high on the chest, under the collarbones, the upper slope full
			# down into them
			var bk: float = 0.9 + fat * 0.35
			_ell(s, Vector3(sx * 0.070, y0 + 0.315, -0.085), Vector3(0.060, 0.056, 0.050) * bk + Vector3.ONE * fit,
				0.035, 1, top_col, top_mat)
			_ell(s, Vector3(sx * 0.064, y0 + 0.355, -0.070), Vector3(0.055, 0.045, 0.030) * bk + Vector3.ONE * fit,
				0.04, 1, top_col, top_mat)
	else:
		for sx in [-1.0, 1.0]:
			# pectorals: flat across the top of the chest, fuller with muscle
			_ell(s, Vector3(sx * 0.072, y0 + 0.345, -0.072), Vector3(0.075, 0.050, 0.032 * M) + Vector3.ONE * fit,
				0.04, 1, top_col, top_mat)
			# the lats: the back wide under the arms, tapering to the waist --
			# the V a man's trunk is
			_ell(s, Vector3(sx * 0.118, y0 + 0.25, 0.035), Vector3(0.050, 0.14, 0.060) * (0.85 + M * 0.2) + Vector3.ONE * fit,
				0.06, 1, top_col, top_mat)
	# The shoulder girdle: the trunk is widest across the shoulders, and
	# full between the collarbones and the chest -- not a ribcage with a bar
	# laid across its top
	var sw: float = absf((rest[3] as Transform3D).origin.x)
	_ell(s, Vector3(0, y0 + 0.405, 0.008), Vector3(sw * (0.86 if female else 0.92), 0.075, 0.088 * bulk) + Vector3.ONE * fit,
		0.06, 1, top_col, top_mat)
	_ell(s, Vector3(0, y0 + 0.37, -0.03), Vector3(chest_w * 0.95, 0.085, 0.075 * bulk) + Vector3.ONE * fit, 0.06, 1,
		top_col, top_mat)
	# the trapezius, sloping up from each shoulder into the neck, and the
	# collarbones
	var neck_base := Vector3(0, y0 + 0.47, 0.01)
	for b in [3, 5]:
		var sh: Vector3 = (rest[b] as Transform3D).origin
		# (a woman's slighter: her neck longer for it, her shoulders sloping)
		var tk: float = M * (0.72 if female else 1.08)
		_cone(s, neck_base + Vector3(0, 0.03, 0.018), sh + Vector3(-signf(sh.x) * 0.07, 0.0, 0.015), 0.040 * tk, 0.034 * tk,
			0.05, 1, top_col, top_mat)
		_cone(s, Vector3(signf(sh.x) * 0.02, y0 + 0.455, -0.045), sh + Vector3(-signf(sh.x) * 0.03, 0.01, -0.02),
			0.024, 0.022, 0.03, 1, top_col, top_mat)
	if float(l["hunch"]) > 0.0:
		_ell(s, Vector3(0, y0 + 0.38, 0.09), Vector3(0.13, 0.11, 0.08) * float(l["hunch"]), 0.07, 1, outer, top_mat)
	# the neck, up under the jaw: the lower half his trunk's, the upper his head's
	var nk: float = (0.046 if female else 0.060) * (1.0 + (mus - 0.4) * 0.2 + (fat - 0.3) * 0.15)
	_cone(s, neck_base, head_at + Vector3(0, -0.02, 0.01), nk * 1.05, nk * 0.95, 0.045, 1, skin, SKIN_K)
	_cone(s, head_at + Vector3(0, -0.03, 0.01), head_at + Vector3(0, 0.06, 0.015), nk * 0.95, nk * 0.85, 0.02, 2, skin, SKIN_K)
	# ---------------------------------------------------------------- arms
	for side in [[3, 4], [5, 6]]:
		var ab: Transform3D = rest[side[0]]
		var fb: Transform3D = rest[side[1]]
		var sh: Vector3 = ab.origin
		var el: Vector3 = fb.origin
		var d: Vector3 = (el - sh).normalized()
		var wr: Vector3 = fb * Vector3(0, -0.275, 0)
		var fwd := Vector3(0, 0, -1)
		var out_v: Vector3 = d.cross(fwd).normalized() * signf(sh.x) * -1.0
		var arm_k: float = bulk * (0.84 if female else 1.02)
		var up_col: Color = outer if sleeves != "none" else skin
		var up_mat: float = (WOOL if coat else top_mat) if sleeves != "none" else SKIN_K
		var lo_col: Color = outer if sleeves == "long" else skin
		var lo_mat: float = (WOOL if coat else top_mat) if sleeves == "long" else SKIN_K
		var sf: float = fit if sleeves != "none" else 0.0
		# the deltoid over the top of the arm, reaching in over the shoulder
		# (wrapping the top of the arm, not a pad on it)
		var dk: float = arm_k * (1.0 + (mus - 0.4) * 0.6 + (fat - 0.3) * 0.2)
		_ell(s, sh + d * 0.045 + Vector3(-signf(sh.x) * 0.004, 0.0, 0.0),
			Vector3(0.050, 0.060, 0.052) * dk + Vector3.ONE * sf, 0.05, side[0], up_col, up_mat)
		# the upper arm: the sleeve's colour down to where a short one stops
		var mid: Vector3 = sh + d * 0.14
		# girth with his build: fat round the top of the arm, muscle in it
		var ua: float = 0.043 * arm_k * (1.0 + (fat - 0.3) * 0.65 + (mus - 0.4) * 0.25)
		_cone(s, sh + d * 0.02, mid, ua + sf, ua * 0.95 + sf, 0.03, side[0], up_col, up_mat)
		_cone(s, mid, el, ua * 0.95 + (sf if sleeves == "long" else 0.0), 0.038 * arm_k + (sf if sleeves == "long" else 0.0),
			0.02, side[0], lo_col if sleeves != "none" else skin, lo_mat if sleeves != "none" else SKIN_K)
		# biceps in front, triceps behind
		var MA: float = 1.0 + (mus - 0.4) * 1.1
		_cone(s, sh + d * 0.09 + fwd * 0.016, sh + d * 0.23 + fwd * 0.014, 0.029 * MA * arm_k, 0.024 * MA * arm_k, 0.03,
			side[0], up_col if sleeves == "long" else (up_col if sleeves == "short" else skin), up_mat)
		_cone(s, sh + d * 0.07 - fwd * 0.018, sh + d * 0.22 - fwd * 0.016, 0.030 * MA * arm_k, 0.023 * arm_k, 0.03,
			side[0], up_col if sleeves == "long" else (up_col if sleeves == "short" else skin), up_mat)
		# the forearm, thick below the elbow and narrow to the wrist
		var lost_f: bool = lost.has("fore" + ("_l" if side[0] == 3 else "_r"))
		if not lost_f and (l["arm" + ("_l" if side[0] == 3 else "_r")] as String) != "mech":
			var fa: float = 0.038 * arm_k * (1.0 + (mus - 0.4) * 0.6 + (fat - 0.3) * 0.25)
			var fsf: float = fit if sleeves == "long" else 0.0
			var wrist_r: float = 0.025 * arm_k * (1.0 + (mus - 0.4) * 0.2)
			if sleeves == "long":
				# the sleeve to just short of the wrist, a cuff rolled at its end,
				# and the wrist coming out from under it into the hand
				_cone(s, el, wr - d * 0.03, fa + fsf, wrist_r + fsf + 0.002, 0.028, side[1], lo_col, lo_mat)
				_cone(s, wr - d * 0.045, wr - d * 0.010, wrist_r + fsf + 0.005, wrist_r + fsf + 0.005, 0.004, side[1],
					lo_col, lo_mat)
				# (gloved, that is glove too)
				var gloved: bool = l.get("helmet", false)
				_cone(s, wr - d * 0.03, wr, wrist_r, wrist_r * 0.95, 0.008, side[1], Pilot.GLOVE if gloved else skin,
					LEATHER if gloved else SKIN_K)
			else:
				_cone(s, el, wr + d * 0.02, fa, wrist_r * 0.95, 0.028, side[1], skin, SKIN_K)
			_cone(s, el + d * 0.03 + out_v * 0.012, el + d * 0.14 + out_v * 0.008, 0.028 * M * arm_k, 0.02, 0.03,
				side[1], lo_col, lo_mat)
	# ---------------------------------------------------------------- legs
	for side in [[7, 8, 9], [10, 11, 12]]:
		var hb: Transform3D = rest[side[0]]
		var kb: Transform3D = rest[side[1]]
		var fb2: Transform3D = rest[side[2]]
		var hp: Vector3 = hb.origin
		var kn: Vector3 = kb.origin
		var an: Vector3 = fb2.origin
		var dl: Vector3 = (kn - hp).normalized()
		var leg_k: float = maxf(bulk, 0.9)
		var th_col: Color = skin if skirted else bot_col
		var th_mat: float = SKIN_K if skirted else bot_mat
		var tf: float = 0.0 if skirted else fit
		var thr: float = (0.088 if female else 0.082) * leg_k * (1.0 + (fat - 0.3) * 0.35)
		if bottom == "shorts":
			# (painted to well under where the shorts' own hem comes: `garment_jobs`)
			var mid: Vector3 = hp + dl * 0.15
			_cone(s, hp + Vector3(0, 0.03, 0), mid, thr + fit, thr * 0.85 + fit, 0.04, side[0], bot_col, bot_mat)
			_cone(s, mid, kn, thr * 0.85, 0.052 * leg_k, 0.02, side[0], skin, SKIN_K)
		else:
			_cone(s, hp + Vector3(0, 0.03, 0), kn, thr + tf, 0.052 * leg_k + tf, 0.04, side[0], th_col, th_mat)
		# the quadriceps in front, a little to the outside
		var fwd := Vector3(0, 0, -1)
		var q_col: Color = th_col if bottom != "shorts" else bot_col
		_cone(s, hp + dl * 0.10 + fwd * 0.03, hp + dl * 0.36 + fwd * 0.025, 0.050 * M * leg_k + tf, 0.034 * leg_k + tf,
			0.04, side[0], q_col, th_mat if bottom != "shorts" else bot_mat)
		var sh_col: Color = skin if bare_legs else bot_col
		var sh_mat: float = SKIN_K if bare_legs else bot_mat
		var sf2: float = 0.0 if bare_legs else fit
		var leg: String = l["leg_l" if side[0] == 7 else "leg_r"]
		if leg == "leg":
			# the shin, and the calf behind it, high and full with muscle
			_cone(s, kn, an + Vector3(0, 0.03, 0), 0.050 * leg_k + sf2, 0.031 * leg_k + sf2, 0.03, side[1], sh_col, sh_mat)
			_cone(s, kn + dl * 0.07 - fwd * 0.032, kn + dl * 0.24 - fwd * 0.022, 0.047 * M * leg_k + sf2, 0.030 * leg_k + sf2,
				0.035, side[1], sh_col, sh_mat)
			_foot(s, an, side[2], female, shoes, shoe_col, shoe_mat, skin, signf(an.x))
		else:
			# a stump in the socket of what he walks on (the false leg itself is
			# a part, not sculpted)
			_cone(s, kn, kn + dl * 0.10, 0.050 * leg_k + sf2, 0.045 * leg_k + sf2, 0.03, side[1], sh_col, sh_mat)
	_carve(s, holes, rest, bones, false)
	return s

## Holes (`Pilot.holes`) carved out, the walls of each the red of what is
## under the skin. `rest` and `bones` place them in the A pose; for the head,
## in the head's own frame.
static func _carve(s: PackedFloat32Array, holes: Array, rest: Array, bones: Array, head: bool) -> void:
	var at := {}
	for i in bones.size():
		at[bones[i][0]] = i
	for h in holes:
		var bn: String = h[0]
		if (bn == "head") != head:
			continue
		var xf := Transform3D.IDENTITY
		if not head:
			if not at.has(bn):
				continue
			xf = rest[at[bn]]
		var c: Vector3 = xf * (h[1] as Vector3)
		var d: Vector3 = (xf.basis * (h[2] as Vector3)).normalized()
		var r: float = float(h[3])
		var depth: float = float(h[4])
		var a: Vector3 = c - d * 0.03
		var b: Vector3 = c + d * depth
		_shape(s, 0, 1, a, b, r, r * 0.8, r * 0.5, 2 if head else 1, Color.BLACK, 0.0, false)
		s.append_array(PackedFloat32Array([0, 3, a.x, a.y, a.z, b.x, b.y, b.z, r + 0.012, r + 0.010, 0,
			2 if head else 1, 0.32, 0.03, 0.03, 0.97, 1.0, 9.0, 0, 0]))

## A foot, or the shoe on it, hanging from the ankle at `an`: its sole on
## the ground 4.5 cm under the ankle (where the game stands him: `Pilot.
## lowest_foot`), the heel behind, the toes forward (-Z). `sx` which side.
static func _foot(s: PackedFloat32Array, an: Vector3, bone: int, female: bool, shoes: String, col: Color, mat: float,
		skin: Color, sx: float) -> void:
	var k: float = 0.92 if female else 1.0
	var ground: float = an.y - 0.045
	if shoes == "bare":
		# the heel, the arch to the ball of the foot, the toes; the ankle
		# bones either side
		_ell(s, Vector3(an.x, ground + 0.022, an.z + 0.025), Vector3(0.026, 0.024, 0.032) * k, 0.0, bone, skin, SKIN_K)
		_cone(s, an + Vector3(0, -0.012, 0.0), Vector3(an.x - sx * 0.004, ground + 0.016, an.z - 0.120 * k), 0.032 * k, 0.020,
			0.025, bone, skin, SKIN_K)
		_shape(s, 2, 0, Vector3(an.x - sx * 0.004, ground + 0.012, an.z - 0.060 * k), Vector3(0.036, 0.011, 0.075) * k, 0.010, 0,
			0.02, bone, skin, SKIN_K)
		for t in 5:
			var tx: float = an.x + sx * (-0.022 + 0.011 * float(t)) * k * -1.0
			var tl: float = [0.030, 0.024, 0.022, 0.019, 0.016][t] * k
			var tor: float = [0.0085, 0.0062, 0.0058, 0.0055, 0.005][t] * k
			var tz: float = an.z - (0.128 - 0.006 * float(t)) * k
			_cone(s, Vector3(tx, ground + 0.011, tz + 0.01), Vector3(tx, ground + 0.008, tz - tl), tor, tor * 0.9, 0.004, bone,
				skin, SKIN_K)
		for e in [-1.0, 1.0]:
			_ell(s, an + Vector3(e * 0.026 * k, -0.004 + (0.006 if e * sx > 0.0 else 0.0), 0.004), Vector3(0.008, 0.01, 0.01),
				0.008, bone, skin, SKIN_K)
		return
	var sole_col: Color = Color(0.92, 0.92, 0.90) if shoes == "trainers" else col.darkened(0.45)
	var fw: float = 0.050 * k
	# the sole: flat under it, the length of the foot and a little more
	_shape(s, 2, 0, Vector3(an.x, ground + 0.008, an.z - 0.048 * k), Vector3(fw, 0.008, 0.130 * k), 0.006, 0, 0.0, bone,
		sole_col, LEATHER)
	# the heel counter round the back, the toe box narrowing to the toe, the
	# instep between
	_ell(s, Vector3(an.x, ground + 0.035, an.z + 0.030), Vector3(fw * 0.85, 0.035, 0.045 * k), 0.02, bone, col, mat)
	_cone(s, an + Vector3(0, -0.010, -0.005), Vector3(an.x, ground + 0.022, an.z - 0.150 * k), 0.042 * k, 0.026 * k, 0.03,
		bone, col, mat)
	_shape(s, 2, 0, Vector3(an.x, ground + 0.024, an.z - 0.070 * k), Vector3(fw * 0.92, 0.020, 0.090 * k), 0.016, 0, 0.02,
		bone, col, mat)
	if shoes == "boots":
		_cone(s, an + Vector3(0, -0.02, 0.008), an + Vector3(0, 0.13, 0.0), 0.054, 0.048, 0.02, bone, col, mat)
	elif shoes == "dress":
		# a heel under the heel
		_shape(s, 2, 0, Vector3(an.x, ground + 0.008, an.z + 0.045), Vector3(fw * 0.7, 0.012, 0.028), 0.004, 0, 0.0, bone,
			sole_col, LEATHER)

## Where the body is, to mesh in: his frame, the A pose.
static func bounds(rest: Array) -> AABB:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for x in rest:
		var p: Vector3 = (x as Transform3D).origin
		lo = lo.min(p)
		hi = hi.max(p)
	# the wrists past the forearm bones, the feet below the ankles
	for i in [4, 6]:
		var p2: Vector3 = (rest[i] as Transform3D) * Vector3(0, -0.48, 0)
		lo = lo.min(p2)
		hi = hi.max(p2)
	lo -= Vector3(0.14, 0.12, 0.20)
	hi += Vector3(0.14, 0.14, 0.18)
	return AABB(lo, hi - lo)

## Mesh the body: the arrays from `Sculpt.mesh`. Safe to run off the main
## thread: it touches nothing but what it is given.
static func mesh(shapes: PackedFloat32Array, box: AABB) -> Array:
	var sc: Object = ClassDB.instantiate(&"Sculpt")
	if sc == null:
		return []
	return sc.call(&"mesh", shapes, CELL, box.position, box.end, SOFT, 0.9)

## The hands, sculpted finer than the body (a finger is a centimetre and a
## half across): for each, [shapes, box], to mesh with `HAND_CELL`.
const HAND_CELL := 0.0034

static func hand_jobs(fig: Pilot, l: Dictionary, rest: Array) -> Array:
	var out: Array = []
	var bl: Array = all_bones(fig)
	for side in ["l", "r"]:
		var pi := -1
		var wi := -1
		for i in bl.size():
			if bl[i][0] == side + "_palm":
				pi = i
			elif bl[i][0] == side + "_wrist":
				wi = i
		if pi < 0:
			continue
		var s := PackedFloat32Array()
		# the wrist coming into it, the hand's skin over the end of the arm's
		var wr: Transform3D = rest[wi]
		var skin: Color = l["skin"]
		var col: Color = skin
		var mat: float = SKIN_K
		if bool(l.get("helmet", false)):
			col = Pilot.GLOVE
			mat = LEATHER
		# (round at the joint itself and nothing back of it: a stub of it up the
		# sleeve swung out through the cuff when the wrist bent)
		_cone(s, wr.origin, wr * Vector3(0, -0.03, 0), 0.0265, 0.026, 0.01, wi, col, mat)
		_hands(s, fig, l, rest, side)
		# fitted to the hand's own bones and the flesh round them: the
		# fingertips past the last joints, the wrist above the palm
		var box := AABB((rest[wi] as Transform3D).origin, Vector3.ZERO)
		for i in bl.size():
			var nm: String = bl[i][0]
			if nm.begins_with(side + "_"):
				var bx: Transform3D = rest[i]
				box = box.expand(bx.origin)
				if nm.ends_with("_2") or nm == side + "_t1":
					box = box.expand(bx * Vector3(0, -0.035, 0))
		out.append([s, box.grow(0.035)])
	return out

## Mesh the hands (`hand_jobs`): a list of `Sculpt.mesh` arrays. On a worker.
static func hand_meshes(jobs: Array) -> Array:
	var sc: Object = ClassDB.instantiate(&"Sculpt")
	var out: Array = []
	if sc == null:
		return out
	for j in jobs:
		var box: AABB = j[1]
		out.append(sc.call(&"mesh", j[0], HAND_CELL, box.position, box.end, 0.006, 0.6))
	return out

## Pieces from `Sculpt.mesh` as one mesh, a surface to each, and what is drawn of
## them from further off; null if there is nothing in any of them. `on_bones`: to be
## hung on his bones, not on a joint. On a worker: a body is a hundred thousand
## triangles, and working out its levels took the frame he was put on in fifty
## milliseconds, and his head twenty.
static func in_one(pieces: Array, mat: Material, on_bones: bool) -> ArrayMesh:
	var im := ImporterMesh.new()
	for m: Array in pieces:
		if m.size() < 8:
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = m[0]
		arrays[Mesh.ARRAY_NORMAL] = m[1]
		arrays[Mesh.ARRAY_COLOR] = m[2]
		arrays[Mesh.ARRAY_INDEX] = m[3]
		if on_bones:
			arrays[Mesh.ARRAY_BONES] = m[4]
			arrays[Mesh.ARRAY_WEIGHTS] = m[5]
		# the pattern where it is at rest (see `Flesh`)
		arrays[Mesh.ARRAY_TEX_UV] = m[6]
		arrays[Mesh.ARRAY_TEX_UV2] = m[7]
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat)
	if im.get_surface_count() == 0:
		return null
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

## His bones at rest, with nothing on them yet.
static func skeleton(fig: Pilot, rest: Array) -> Skeleton3D:
	var skel := Skeleton3D.new()
	skel.name = "BodySkel"
	var bl: Array = all_bones(fig)
	for i in rest.size():
		skel.add_bone(String(bl[i][0]))
		skel.set_bone_rest(i, rest[i])
	return skel

## `mesh` on the bones of `skel` as `nm`, in place of what was there by that name.
static func hang(skel: Skeleton3D, nm: String, m: Mesh) -> MeshInstance3D:
	var mi: MeshInstance3D = skel.get_node_or_null(nm)
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = nm
		# one binding for all there is on them
		var other: MeshInstance3D = skel.get_child(0) if skel.get_child_count() > 0 else null
		mi.skin = other.skin if other != null else skel.create_skin_from_rest_transforms()
		mi.mesh = m
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
	mi.mesh = m
	return mi

# ------------------------------------------------------------------ the head
## The head is sculpted finer than the body, in the head joint's frame (the
## face to -Z), as a mesh that moves with the head: the skull and the face
## -- brow, sockets, cheekbones, a nose with a bridge and a tip and wings and
## nostrils, lips, a jaw to a chin, ears -- painted with the brows, the lips
## and the shadow of a beard. Hair and a beard are shells of the same head,
## cut at a hairline, so they fit it.
const HEAD_CELL := 0.0032
const HAIR := 0.8

static func _paint(out: PackedFloat32Array, kind: int, a: Vector3, b: Vector3, ra: float, rb: float, col: Color,
		strength: float) -> void:
	out.append_array(PackedFloat32Array([kind, 3, a.x, a.y, a.z, b.x, b.y, b.z, ra, rb, 0, 2,
		col.r, col.g, col.b, col.a, 1.0, strength, 0, 0]))

static func _sub(out: PackedFloat32Array, kind: int, a: Vector3, b: Vector3, ra: float, rb: float, k: float) -> void:
	out.append_array(PackedFloat32Array([kind, 1, a.x, a.y, a.z, b.x, b.y, b.z, ra, rb, k, 2,
		0, 0, 0, 1, 0.0, 0, 0, 0]))

static func _skull(s: PackedFloat32Array, l: Dictionary, grow: float, col: Color, mat: float, owns := true) -> void:
	var female: bool = l["female"]
	var g := Vector3.ONE * grow
	var fk: float = 0.96 if female else 1.0
	# the cranium: about fifteen centimetres across, nineteen front to back
	_shape(s, 1, 0, Vector3(0, 0.132, 0.004), Vector3(0.073, 0.088, 0.094) * fk + g, 0, 0, 0.0, 2, col, mat, owns)

static func head_shapes(l: Dictionary, dead: bool) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	var female: bool = l["female"]
	var skin: Color = l["skin"]
	var hc: Color = l["hair_col"]
	var nose: float = float(l["nose"])
	var jaw: float = float(l["jaw"]) * (0.92 if female else 1.0)
	var brow: float = float(l["brow"]) * (0.7 if female else 1.0)
	var cheek: float = float(l["cheek"])
	var lips: float = float(l["lips"])
	var chin: float = float(l["chin"])
	var ears: float = float(l["ears"])
	var fat: float = float(l["fat"])
	var K := 1.0
	_skull(s, l, 0.0, skin, K)
	# the face: one mass from the cheekbones down to the chin, narrowing as
	# it goes, its front the plane the features stand out of
	var fw: float = 0.060 * (0.95 if female else 1.0)
	_cone(s, Vector3(0, 0.100, -0.030), Vector3(0, 0.014, -0.051), fw, 0.032 * jaw, 0.035, 2, skin, K)
	# the lower head: the jaw from under the ears round to the chin, so there
	# is a head under the cheeks and not only a face
	_ell(s, Vector3(0, 0.058, -0.014), Vector3(0.056 * jaw, 0.046, 0.060), 0.035, 2, skin, K)
	# the sockets the eyes sit back in
	for sx in [-1.0, 1.0]:
		_sub(s, 1, Vector3(sx * 0.031, 0.106, -0.083), Vector3(0.0165, 0.0125, 0.0115), 0, 0, 0.008)
	# the brow ridge over them, and the cheekbones under them
	_cone(s, Vector3(-0.042, 0.124, -0.088), Vector3(0.042, 0.124, -0.088), 0.008 * brow, 0.008 * brow, 0.016, 2, skin, K)
	for sx in [-1.0, 1.0]:
		# the cheekbone: there, not a shelf -- the slider makes more of it
		_ell(s, Vector3(sx * 0.046, 0.086, -0.068), Vector3(0.017, 0.010, 0.012) * (0.7 + 0.3 * cheek), 0.026, 2, skin, K)
		_ell(s, Vector3(sx * 0.037, 0.056, -0.064), Vector3(0.022, 0.024, 0.02) * (1.0 + (fat - 0.3) * 0.5), 0.025, 2, skin, K)
		# the angle of the jaw under the ear, and its line to the chin
		_cone(s, Vector3(sx * 0.056 * jaw, 0.048, 0.004), Vector3(sx * 0.019, 0.002, -0.074), 0.013 * jaw, 0.011,
			0.022, 2, skin, K)
	# the mouth's muzzle, and the chin below it
	_ell(s, Vector3(0, 0.038, -0.078), Vector3(0.029, 0.025, 0.016), 0.02, 2, skin, K)
	_ell(s, Vector3(0, 0.006, -0.080), Vector3(0.019, 0.016, 0.0135) * Vector3(1.0, chin, chin), 0.016, 2, skin, K)
	# the nose: a bridge down from between the eyes, widening to the tip;
	# the tip; the wings either side of it
	var tip_z: float = -0.116 - (nose - 1.0) * 0.010
	var tip := Vector3(0, 0.066, tip_z)
	# the body of it: a wedge from the face out to the bridge, as wide at the
	# bottom as the wings
	_shape(s, 1, 0, Vector3(0, 0.080, -0.094), Vector3(0.0105, 0.026, 0.014) * Vector3(nose * 0.9 + 0.1, 1.0, 1.0), 0, 0,
		0.012, 2, skin, K)
	_cone(s, Vector3(0, 0.110, -0.094), tip + Vector3(0, 0.005, 0.006), 0.0068, 0.0080 * nose, 0.010, 2, skin, K)
	_ell(s, tip, Vector3(0.0095, 0.0085, 0.0088) * nose, 0.006, 2, skin, K)
	for sx in [-1.0, 1.0]:
		# the wings, on the face either side of the tip
		_ell(s, Vector3(sx * 0.0118 * nose, 0.0628, -0.100 - (nose - 1.0) * 0.004), Vector3(0.0085, 0.0075, 0.0105) * nose,
			0.007, 2, skin, K)
	# the lips
	var lip_col: Color = skin.lerp(Color(0.72, 0.36, 0.36), 0.35) if not dead else skin.lerp(Color(0.35, 0.25, 0.32), 0.4)
	_ell(s, Vector3(0, 0.0405, -0.0935), Vector3(0.020, 0.0052, 0.0062) * Vector3(1.0, lips, lips), 0.004, 2, lip_col, 0.97)
	_ell(s, Vector3(0, 0.0295, -0.0925), Vector3(0.017, 0.0062, 0.0068) * Vector3(1.0, lips, lips), 0.004, 2, lip_col, 0.97)
	for sx in [-1.0, 1.0]:
		# the ear: a thin shell standing off the side of the head, its rim
		# rolled round the top and the back (the helix), a ridge inside it
		# (the antihelix), and the lobe hanging at the bottom
		var ex: float = sx * 0.081
		var ec := Vector3(ex, 0.100, 0.018)
		_ell(s, ec, Vector3(0.0050, 0.028, 0.018) * ears, 0.006, 2, skin, K)
		# joined to the head along its front edge, as an ear is
		_ell(s, Vector3(sx * 0.075, 0.097, 0.006), Vector3(0.009, 0.022, 0.011) * ears, 0.008, 2, skin, K)
		var prev := Vector3.INF
		for i in 11:
			# from the front at the top, round over and down the back
			var a: float = lerpf(-0.3, PI * 1.05, float(i) / 10.0)
			var p := ec + Vector3(sx * 0.004, cos(a) * 0.026, sin(a) * 0.017) * ears
			if prev != Vector3.INF:
				_cone(s, prev, p, 0.0048, 0.0048, 0.002, 2, skin, K)
			prev = p
		_cone(s, ec + Vector3(sx * 0.003, 0.016, 0.004) * ears, ec + Vector3(sx * 0.003, -0.006, 0.010) * ears,
			0.003, 0.0028, 0.003, 2, skin, K)
		_ell(s, ec + Vector3(0, -0.029, 0.002) * ears, Vector3(0.005, 0.009, 0.0075) * ears, 0.004, 2, skin, K)
		# the groove inside the rim, between it and the ridge
		var pg := Vector3.INF
		for i in 8:
			var a2: float = lerpf(0.0, PI * 0.95, float(i) / 7.0)
			var q := ec + Vector3(sx * 0.0075, cos(a2) * 0.0195, sin(a2) * 0.0115) * ears
			if pg != Vector3.INF:
				_sub(s, 0, pg, q, 0.0026, 0.0026, 0.0012)
			pg = q
		# the tragus, a little flap in front of the hole
		_ell(s, ec + Vector3(sx * 0.003, -0.006, -0.011) * ears, Vector3(0.0035, 0.0045, 0.003), 0.003, 2, skin, K)
		# the lids: skin over the whole eye, a little bigger than it; the
		# opening between them is cut below
		_ell(s, Vector3(sx * 0.031, 0.1072, -0.0735), Vector3(0.0127, 0.0127, 0.0127), 0.004, 2, skin, K)
	# --- cut in: between the lids onto the eye, the nostrils, the ear's bowl,
	# the mouth
	for sx in [-1.0, 1.0]:
		# the almond between the lids, onto the eye under them
		_sub(s, 1, Vector3(sx * 0.031, 0.1066, -0.0880), Vector3(0.0118, 0.0047, 0.0115), 0, 0, 0.0015)
		# the nostrils, going up into the nose
		_sub(s, 0, Vector3(sx * 0.0066 * nose, 0.0575, tip_z + 0.010), Vector3(sx * 0.0058, 0.0665, tip_z + 0.018),
			0.0036, 0.0030, 0.0015)
		# the bowl of the ear, and the hole going in from it
		var ecc := Vector3(sx * 0.0865, 0.094, 0.010)
		_sub(s, 1, ecc, Vector3(0.0045, 0.010, 0.0075) * ears, 0, 0, 0.002)
		_sub(s, 0, ecc, ecc + Vector3(-sx * 0.012, 0.0, -0.002), 0.0028, 0.0022, 0.001)
	# the mouth: open between the lips, a dark inside behind them, and the
	# teeth -- a little parted in the living, hanging open on the dead
	var mo: Vector3 = Vector3(0.015, 0.010, 0.014) if dead else Vector3(0.0165, 0.0026, 0.012)
	_sub(s, 1, Vector3(0, 0.0348 - (0.005 if dead else 0.0), -0.094), mo, 0, 0, 0.0015)
	_sub(s, 1, Vector3(0, 0.032, -0.080), Vector3(0.017, 0.012 if dead else 0.007, 0.012), 0, 0, 0.002)
	var teeth := Color(0.92, 0.89, 0.80, 0.60) if not dead else Color(0.70, 0.62, 0.42, 0.60)
	_shape(s, 2, 0, Vector3(0, 0.0372, -0.0875), Vector3(0.0125, 0.0024, 0.004), 0.0015, 0, 0.0, 2, teeth, 0.6)
	if dead:
		_shape(s, 2, 0, Vector3(0, 0.0255, -0.0865), Vector3(0.011, 0.0022, 0.0035), 0.0015, 0, 0.0, 2, teeth, 0.6)
	# dark in there: the mouth's inside, the nostrils', the ear's
	_paint(s, 1, Vector3(0, 0.032, -0.082), Vector3(0.016, 0.009, 0.012), 0, 0, Color(0.16, 0.04, 0.04, 0.97), 6.0)
	for sx in [-1.0, 1.0]:
		_paint(s, 0, Vector3(sx * 0.0066 * nose, 0.0585, tip_z + 0.012), Vector3(sx * 0.0058, 0.0665, tip_z + 0.018),
			0.0035, 0.003, Color(0.18, 0.08, 0.07, 0.97), 5.0)
		_paint(s, 0, Vector3(sx * 0.0865, 0.094, 0.010), Vector3(sx * 0.075, 0.094, 0.008), 0.003, 0.0025,
			Color(0.2, 0.1, 0.09, 0.97), 4.0)
	# --- painted: the brows, a flush in the cheeks, a beard's shadow
	var brow_t: float = float(l["brow_thick"])
	for sx in [-1.0, 1.0]:
		_paint(s, 0, Vector3(sx * 0.011, 0.127, -0.096), Vector3(sx * 0.049, 0.129, -0.086),
			0.0035 * brow_t, 0.0022 * brow_t, Color(hc.r, hc.g, hc.b, 0.97), 6.0)
		if not dead:
			_paint(s, 1, Vector3(sx * 0.040, 0.064, -0.074), Vector3(0.02, 0.018, 0.02), 0, 0,
				Color(skin.r * 1.04, skin.g * 0.92, skin.b * 0.90, 1.0), 0.5)
		else:
			_paint(s, 1, Vector3(sx * 0.031, 0.104, -0.092), Vector3(0.021, 0.016, 0.02), 0, 0,
				Color(0.22, 0.17, 0.20, 1.0), 1.2)
	# hair cut to the scalp: painted on it, not a shell over it
	if String(l["hair_style"]) in ["buzz", "short", "side_part", "curly", "balding"]:
		var sc_col := Color(lerpf(skin.r, hc.r, 0.7), lerpf(skin.g, hc.g, 0.7), lerpf(skin.b, hc.b, 0.7), 0.97)
		_paint(s, 1, Vector3(0, 0.185, 0.035), Vector3(0.085, 0.085, 0.095), 0, 0, sc_col, 2.5)
	if String(l["beard"]) == "stubble":
		var sh_col := Color(lerpf(skin.r, hc.r, 0.45), lerpf(skin.g, hc.g, 0.45), lerpf(skin.b, hc.b, 0.45), 0.97)
		for sx in [-1.0, 1.0]:
			_paint(s, 0, Vector3(sx * 0.055, 0.050, -0.005), Vector3(sx * 0.016, 0.004, -0.078), 0.018, 0.016, sh_col, 1.4)
		_paint(s, 0, Vector3(-0.018, 0.047, -0.094), Vector3(0.018, 0.047, -0.094), 0.005, 0.005, sh_col, 1.4)
	return s

## The box to mesh a head in (the head joint's frame).
static func head_box() -> AABB:
	return AABB(Vector3(-0.115, -0.045, -0.135), Vector3(0.23, 0.30, 0.25))

## Hair: the skull grown by how thick it is, kept above the hairline -- a
## slope from high on the forehead to the nape -- and off the ears; and the
## style's own volume. Empty for no hair.
static func hair_shapes(l: Dictionary) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	var style: String = l["hair_style"]
	var hc: Color = Color((l["hair_col"] as Color).r, (l["hair_col"] as Color).g, (l["hair_col"] as Color).b, HAIR)
	var t: float = {"bald": 0.0, "buzz": 0.0025, "short": 0.008, "side_part": 0.011, "curly": 0.014, "afro": 0.040,
		"balding": 0.006, "mohawk": 0.002, "bob": 0.012, "long": 0.012, "ponytail": 0.006, "bun": 0.006}.get(style, 0.008)
	if t <= 0.0 or style == "buzz":
		return s
	_skull(s, l, t, hc, HAIR)
	if style == "short" or style == "side_part":
		# fuller on top
		_shape(s, 1, 0, Vector3(0.008 if style == "side_part" else 0.0, 0.19, -0.01), Vector3(0.06, 0.04, 0.075), 0, 0,
			0.02, 2, hc, HAIR)
	if style == "bob" or style == "long":
		# down the back and the sides, clear of the face
		var down: float = -0.02 if style == "bob" else -0.17
		_shape(s, 2, 0, Vector3(0, (0.13 + down) * 0.5, 0.035), Vector3(0.084, (0.13 - down) * 0.5, 0.065), 0.035, 0,
			0.03, 2, hc, HAIR)
	if style == "mohawk":
		_shape(s, 2, 0, Vector3(0, 0.205, 0.0), Vector3(0.012, 0.035, 0.085), 0.010, 0, 0.012, 2, hc, HAIR)
	# the hairline: a slope from high on the forehead down to the nape, and
	# whatever is in front of the ears
	var front_y: float = 0.175 if style != "balding" else 0.205
	var fpt := Vector3(0, front_y, -0.09)
	var bpt := Vector3(0, 0.02 if style != "long" and style != "bob" else -0.20, 0.10)
	var fb: Vector3 = bpt - fpt
	var n: Vector3 = Vector3.RIGHT.cross(fb).normalized()
	if n.y > 0.0:
		n = -n
	# a full head of hair is soft at its edge; a short one is a line
	var edge: float = 0.022 if style in ["afro", "curly"] else 0.006
	_shape(s, 3, 2, fpt, n, 0, 0, edge, 2, hc, HAIR, false)
	# and off the temples, down to the top of the ears in front of them
	_shape(s, 3, 2, Vector3(0, 0.135, -0.035), Vector3(0, -0.6, -0.8), 0, 0, edge + 0.002, 2, hc, HAIR, false)
	if style != "long" and style != "bob" and style != "afro":
		# above the ears and behind them, not in front
		for sx in [-1.0, 1.0]:
			_shape(s, 1, 1, Vector3(sx * 0.085, 0.095, 0.0), Vector3(0.022, 0.03, 0.026), 0, 0, 0.008, 2, hc, HAIR, false)
	else:
		# long hair leaves the face open
		_shape(s, 2, 1, Vector3(0, 0.07, -0.12), Vector3(0.062, 0.09, 0.06), 0.03, 0, 0.012, 2, hc, HAIR, false)
	if style == "balding":
		_shape(s, 1, 1, Vector3(0, 0.215, -0.01), Vector3(0.06, 0.04, 0.08), 0, 0, 0.015, 2, hc, HAIR, false)
	return s

## A beard: the jaw, the chin and the lip grown by its thickness, kept below
## the cheekbones, the mouth left open. Empty for none (stubble is painted).
static func beard_shapes(l: Dictionary) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	var style: String = l["beard"]
	if style in ["none", "stubble"] or bool(l["female"]):
		return s
	var hc: Color = Color((l["hair_col"] as Color).r, (l["hair_col"] as Color).g, (l["hair_col"] as Color).b, HAIR)
	var jaw: float = float(l["jaw"])
	var t: float = {"full": 0.012, "goatee": 0.009, "chinstrap": 0.005, "moustache": 0.006, "handlebar": 0.006}.get(style, 0.008)
	if style in ["full", "chinstrap"]:
		for sx in [-1.0, 1.0]:
			_cone(s, Vector3(sx * 0.056 * jaw, 0.058, 0.004), Vector3(sx * 0.019, 0.002, -0.074), 0.013 * jaw + t, 0.011 + t,
				0.02, 2, hc, HAIR)
	if style in ["full", "goatee", "chinstrap"]:
		# from under the lip, over the point of the chin
		_cone(s, Vector3(0, 0.022, -0.090), Vector3(0, -0.008, -0.084), 0.009 + t * 0.4, 0.012 + t * 0.6,
			0.012, 2, hc, HAIR)
	if style in ["full", "goatee", "moustache", "handlebar"]:
		_cone(s, Vector3(-0.020, 0.0465, -0.0925), Vector3(0.020, 0.0465, -0.0925), 0.004 + t * 0.4, 0.004 + t * 0.4,
			0.01, 2, hc, HAIR)
	if style == "handlebar":
		for sx in [-1.0, 1.0]:
			_cone(s, Vector3(sx * 0.02, 0.0465, -0.092), Vector3(sx * 0.034, 0.053, -0.082), 0.004, 0.0025, 0.006, 2, hc, HAIR)
	if s.is_empty():
		return s
	# below the cheekbones; the lips left clear
	if style in ["full", "chinstrap"]:
		_shape(s, 3, 2, Vector3(0, 0.075, 0), Vector3(0, 1, 0), 0, 0, 0.008, 2, hc, HAIR, false)
	_shape(s, 1, 1, Vector3(0, 0.0350, -0.096), Vector3(0.017, 0.0075 if style != "chinstrap" else 0.04, 0.02), 0, 0,
		0.004, 2, hc, HAIR, false)
	return s

## The head's meshes, all of them: [face, hair, beard], each the arrays from
## `Sculpt.mesh` or empty. On a worker.
static func head_meshes(l: Dictionary, dead: bool, hair_on: bool, holes: Array = []) -> Array:
	var sc: Object = ClassDB.instantiate(&"Sculpt")
	if sc == null:
		return [[], [], []]
	var box: AABB = head_box()
	var out: Array = []
	var hs0: PackedFloat32Array = head_shapes(l, dead)
	_carve(hs0, holes, [], [], true)
	out.append(sc.call(&"mesh", hs0, HEAD_CELL, box.position, box.end, 0.006, 0.8))
	var hs: PackedFloat32Array = hair_shapes(l) if hair_on else PackedFloat32Array()
	if not hs.is_empty():
		# a hole through his head goes through his hair
		_carve(hs, holes, [], [], true)
	var hb: AABB = box.grow(0.05)
	hb.position.y -= 0.18
	hb.size.y += 0.18
	out.append(sc.call(&"mesh", hs, HEAD_CELL * 1.2, hb.position, hb.end, 0.006, 0.5) if not hs.is_empty() else [])
	var bs: PackedFloat32Array = beard_shapes(l)
	out.append(sc.call(&"mesh", bs, HEAD_CELL, box.position, box.end, 0.006, 0.4) if not bs.is_empty() else [])
	# and the strands over the hair (`HairStrands`)
	out.append(HairStrands.build(out[1], String(l["hair_style"]), l["hair_col"], int(l.get("seed", 1))))
	return out

# ----------------------------------------------------------------- clothes
## Clothes as clothes: each garment its own layer over him, not his skin
## coloured. A garment is his body grown outward by the cloth's thickness
## and kept only where the garment covers (a shirt to its sleeves' ends and
## its neckline, trousers to their hems), so a sleeve has an edge, a trouser
## leg a hem, a shoe a top; and it bends with him on his own bones. The tie
## is a strip of the shirt's layer, so it lies on his chest the way his chest
## goes. Each: [shapes, box], meshed with `GARMENT_CELL`.
const GARMENT_CELL := 0.011

static func _op(s: PackedFloat32Array, op: int, a := Vector3.ZERO, k := 0.0) -> void:
	s.append_array(PackedFloat32Array([0, op, a.x, a.y, a.z, 0, 0, 0, 0, 0, k, -1, 0, 0, 0, 0, 0.0, 0, 0, 0]))

## A region shape (colour only): what a garment covers, and its colour there.
static func _cover(s: PackedFloat32Array, kind: int, op: int, a: Vector3, b: Vector3, ra: float, rb: float, k: float,
		col: Color, mat: float, box: Array) -> void:
	s.append_array(PackedFloat32Array([kind, op, a.x, a.y, a.z, b.x, b.y, b.z, ra, rb, k, -1,
		col.r, col.g, col.b, mat, 1.0, 0, 1, 0]))
	if op == 0:
		var r: float = maxf(ra, rb) + 0.06
		var lo: Vector3
		var hi: Vector3
		if kind == 0:
			lo = a.min(b) - Vector3.ONE * r
			hi = a.max(b) + Vector3.ONE * r
		else:
			lo = a - b - Vector3.ONE * 0.06
			hi = a + b + Vector3.ONE * 0.06
		if box.is_empty():
			box.append(AABB(lo, hi - lo))
		else:
			box[0] = (box[0] as AABB).merge(AABB(lo, hi - lo))

static func garment_jobs(fig: Pilot, l: Dictionary, rest: Array) -> Array:
	return garment_jobs_of(body_shapes(fig, l, rest), l, rest)

## The garments over the body `body` (`body_shapes_of`).
static func garment_jobs_of(body: PackedFloat32Array, l: Dictionary, rest: Array) -> Array:
	var base: PackedFloat32Array = body.duplicate()
	# his body, for its shape and its bones, not its colour -- but the blood
	# round a hole (`_carve`'s paint) soaks the cloth over it too
	for i in range(0, base.size(), 20):
		if int(base[i + 1]) != 3:
			base[i + 18] = 2.0
	var out: Array = []
	var female: bool = l["female"]
	var top: String = l["top"]
	var top_col: Color = l["top_col"]
	var coat: bool = top in ["jacket", "suit"]
	var bottom: String = l["bottom"]
	var bot_col: Color = l["bottom_col"]
	var skirted: bool = bottom == "skirt" or top == "dress"
	var shoes: String = l["shoes"]
	var y0: float = (rest[1] as Transform3D).origin.y
	var hips: Vector3 = (rest[0] as Transform3D).origin
	var sw: float = absf((rest[3] as Transform3D).origin.x)
	var top_mat: float = WOOL if top == "hoodie" else COTTON
	var sleeves: String = "none" if top in ["tank", "dress"] else ("short" if top == "tee" else "long")
	# ------------------------------------------------------------- the top
	var tops: Array = [[top_col, top_mat, 0.0065 if top != "hoodie" else 0.011, sleeves, false]]
	if coat:
		tops.append([l["jacket_col"], WOOL, 0.017, "long", true])
	for tp in tops:
		var s: PackedFloat32Array = base.duplicate()
		var box: Array = []
		var col: Color = tp[0]
		_op(s, 7, Vector3(float(tp[2]), 0, 0))
		_op(s, 4)
		var wide: float = sw * 0.92 if String(tp[3]) != "none" else (0.15 if female else 0.17)
		# down to the belt line, a coat to the hips; a shirt's tail is tucked
		# into his trousers, which lie over it (below): both the same
		# distance off his skin, the two fought where they met and the shirt
		# showed through in a ragged fringe below the belt
		var hem: float = -0.10 if bool(tp[4]) else -0.025
		var tt: float = y0 + 0.47
		_cover(s, 2, 0, Vector3(0, (tt + y0 + hem) * 0.5, 0.0), Vector3(wide, (tt - y0 - hem) * 0.5, 0.22), 0.04, 0, 0.0,
			col, tp[1], box)
		if String(tp[3]) != "none":
			for side in [[3, 4], [5, 6]]:
				var sh: Vector3 = (rest[side[0]] as Transform3D).origin
				var el: Vector3 = (rest[side[1]] as Transform3D).origin
				var wr: Vector3 = (rest[side[1]] as Transform3D) * Vector3(0, -0.275, 0)
				var d: Vector3 = (el - sh).normalized()
				if String(tp[3]) == "short":
					_cover(s, 0, 0, sh - d * 0.04, sh + d * 0.15, 0.095, 0.085, 0.0, col, tp[1], box)
				else:
					_cover(s, 0, 0, sh - d * 0.04, el, 0.095, 0.08, 0.0, col, tp[1], box)
					_cover(s, 0, 0, el, wr - (wr - el).normalized() * 0.035, 0.08, 0.07, 0.0, col, tp[1], box)
		if bool(tp[4]):
			# a coat open at the front: a V from the collar down to its button
			_cover(s, 0, 1, Vector3(0, y0 + 0.50, -0.17), Vector3(0, y0 + 0.21, -0.17), 0.075, 0.012, 0.006, col, tp[1], box)
		_op(s, 6, Vector3.ZERO, 0.008)
		out.append([s, (box[0] as AABB)])
	# ------------------------------------------------------------- the tie
	if bool(l["tie"]):
		var s2: PackedFloat32Array = base.duplicate()
		var box2: Array = []
		var tc: Color = l["tie_col"]
		_op(s2, 7, Vector3(0.0125, 0, 0))
		_op(s2, 4)
		# a strip down the middle of his chest, widening to its point
		_cover(s2, 2, 0, Vector3(0, y0 + 0.33, -0.16), Vector3(0.019, 0.12, 0.12), 0.004, 0, 0.0, tc, COTTON, box2)
		_cover(s2, 0, 0, Vector3(0, y0 + 0.24, -0.16), Vector3(0, y0 + 0.15, -0.16), 0.028, 0.032, 0.02, tc, COTTON, box2)
		_cover(s2, 1, 0, Vector3(0, y0 + 0.455, -0.10), Vector3(0.017, 0.016, 0.06), 0, 0, 0.0, tc, COTTON, box2)
		_op(s2, 6, Vector3.ZERO, 0.004)
		out.append([s2, (box2[0] as AABB)])
	# -------------------------------------------------- trousers and shorts
	if not skirted:
		var s3: PackedFloat32Array = base.duplicate()
		var box3: Array = []
		var bmat: float = DENIM if bottom == "jeans" else COTTON
		# over the tucked shirt's tail (above); the belt over both
		_op(s3, 7, Vector3(0.0095, 0, 0))
		_op(s3, 4)
		# the waistband under the belt, where one is worn
		var wb: float = y0 + (0.008 if bool(l["belt"]) else 0.03)
		_cover(s3, 2, 0, Vector3(0, (wb + hips.y - 0.16) * 0.5, 0.0),
			Vector3(0.24, (wb - (hips.y - 0.16)) * 0.5, 0.2), 0.02, 0, 0.0, bot_col, bmat, box3)
		for side in [[7, 8, 9], [10, 11, 12]]:
			var hp: Vector3 = (rest[side[0]] as Transform3D).origin
			var kn: Vector3 = (rest[side[1]] as Transform3D).origin
			var an: Vector3 = (rest[side[2]] as Transform3D).origin
			if bottom == "shorts":
				_cover(s3, 0, 0, hp, hp + (kn - hp) * 0.55, 0.14, 0.12, 0.0, bot_col, bmat, box3)
			else:
				_cover(s3, 0, 0, hp, kn, 0.14, 0.11, 0.0, bot_col, bmat, box3)
				# down over the top of the shoe
				_cover(s3, 0, 0, kn, an - Vector3(0, 0.012, 0), 0.11, 0.095, 0.0, bot_col, bmat, box3)
		_op(s3, 6, Vector3.ZERO, 0.008)
		out.append([s3, (box3[0] as AABB)])
	# ---------------------------------------------------- a skirt, a dress
	# Not painted on his thighs: cloth, hanging. His body below the waist
	# grown a little, joined smoothly to a cone flaring from his hips to the
	# hem; the inside of the cone taken out, so it is open underneath and
	# stands off his legs; then cut to what it covers, waist to hem. Its
	# bones from the body inside it -- the hips, and each thigh toward the
	# hem -- so it goes with his legs as he walks (`Pilot._cloth_step` swings
	# it as well).
	if skirted:
		var s5: PackedFloat32Array = base.duplicate()
		var box5: Array = []
		var sc: Color = l["top_col"] if top == "dress" else l["bottom_col"]
		var bulk: float = float(l.get("bulk", 1.0))
		var flare: float = bulk * (1.0 + maxf(float(l.get("fat", 0.3)) - 0.3, 0.0) * 0.3)
		var kn_y: float = ((rest[8] as Transform3D).origin.y + (rest[11] as Transform3D).origin.y) * 0.5
		var hem: float = kn_y + (0.06 if top != "dress" else -0.03)
		var top_y: float = hips.y - 0.02
		var ra: float = 0.150 * flare
		var rb: float = (0.215 if top != "dress" else 0.235) * flare
		var cz: float = 0.012
		_op(s5, 7, Vector3(0.007, 0, 0))
		_cover(s5, 0, 0, Vector3(0, top_y, cz), Vector3(0, hem, cz), ra, rb, 0.05, sc, COTTON, box5)
		# the inside: from inside his hips down past the hem, a cloth's
		# thickness in from the outside
		var th: float = 0.006
		var hem_lo: float = hem - 0.12
		var rin_lo: float = rb - th + (rb - ra) / maxf(top_y - hem, 0.05) * (hem - hem_lo)
		_cover(s5, 0, 1, Vector3(0, top_y - 0.10, cz), Vector3(0, hem_lo, cz), ra * 0.55, rin_lo, 0.0, sc, COTTON, [])
		_op(s5, 4)
		var cut_hi: float = y0 + (0.012 if top != "dress" else 0.10)
		_cover(s5, 2, 0, Vector3(0, (cut_hi + hem) * 0.5, cz), Vector3(0.4, (cut_hi - hem) * 0.5, 0.4), 0.0, 0, 0.0,
			sc, COTTON, box5)
		_op(s5, 6, Vector3.ZERO, 0.0)
		# and how it hangs: from his hips, the length of it (`garment_meshes`)
		out.append([s5, (box5[0] as AABB), Vector2(top_y, top_y - hem)])
	# --------------------------------------------------------- the belt
	if bool(l["belt"]) and not skirted:
		var s4: PackedFloat32Array = base.duplicate()
		var box4: Array = []
		_op(s4, 7, Vector3(0.012, 0, 0))
		_op(s4, 4)
		_cover(s4, 2, 0, Vector3(0, y0 + 0.0, 0), Vector3(0.3, 0.019, 0.3), 0.004, 0, 0.0, Pilot.LEATHER, LEATHER, box4)
		_op(s4, 6, Vector3.ZERO, 0.002)
		out.append([s4, (box4[0] as AABB)])
	# ------------------------------------------------- shoes, and socks
	for side in [9, 12]:
		var an2: Vector3 = (rest[side] as Transform3D).origin
		var ground: float = an2.y - 0.045
		if shoes != "bare":
			var s5: PackedFloat32Array = base.duplicate()
			var box5: Array = []
			var sc: Color = l["shoe_col"]
			var sole: Color = Color(0.92, 0.92, 0.90) if shoes == "trainers" else sc.darkened(0.45)
			_op(s5, 7, Vector3(0.003, 0, 0))
			_op(s5, 4)
			# a boot's leg only where no trouser leg comes down over it
			var long_legs: bool = not skirted and bottom != "shorts"
			var up: float = 0.15 if shoes == "boots" and not long_legs else 0.03
			_cover(s5, 2, 0, Vector3(an2.x, (ground - 0.02 + an2.y + up) * 0.5, an2.z - 0.05),
				Vector3(0.08, (an2.y + up - ground + 0.02) * 0.5, 0.17), 0.01, 0, 0.0, sc, LEATHER, box5)
			_cover(s5, 2, 0, Vector3(an2.x, ground + 0.005, an2.z - 0.05), Vector3(0.08, 0.013, 0.17), 0.0, 0, 0.0,
				sole, LEATHER, box5)
			_op(s5, 6, Vector3.ZERO, 0.002)
			out.append([s5, (box5[0] as AABB)])
			if (skirted or bottom == "shorts") and shoes != "boots":
				var s6: PackedFloat32Array = base.duplicate()
				var box6: Array = []
				_op(s6, 7, Vector3(0.0025, 0, 0))
				_op(s6, 4)
				_cover(s6, 2, 0, an2 + Vector3(0, 0.03, 0.0), Vector3(0.07, 0.05, 0.08), 0.01, 0, 0.0,
					Color(0.92, 0.92, 0.9), COTTON, box6)
				_op(s6, 6, Vector3.ZERO, 0.002)
				out.append([s6, (box6[0] as AABB)])
	return out

## Mesh the garments (`garment_jobs`): a list of `Sculpt.mesh` arrays. On a worker.
## Each with only the shapes of him near it: a shoe has no need of his
## shoulders, and every shape is asked about at every point.
static func garment_meshes(jobs: Array) -> Array:
	var sc: Object = ClassDB.instantiate(&"Sculpt")
	var out: Array = []
	if sc == null:
		return out
	for j in jobs:
		var box: AABB = j[1]
		var m: Array = sc.call(&"mesh", _near_box(j[0], box.grow(0.12)), GARMENT_CELL, box.position, box.end, 0.010, 0.5)
		if (j as Array).size() > 2 and m.size() >= 8:
			_hang(m, j[2])
		out.append(m)
	return out

## How loosely each of `m`'s vertices hangs, into its second UVs' y (`Flesh`
## swings it by that): nothing where it hangs from (`h.x`, at rest), all of
## it at the length `h.y` below, easing in between.
static func _hang(m: Array, h: Vector2) -> void:
	var v: PackedVector3Array = m[0]
	var uv2: PackedVector2Array = m[7]
	for i in v.size():
		var w: float = clampf((h.x - v[i].y) / maxf(h.y, 0.05), 0.0, 1.0)
		uv2[i] = Vector2(uv2[i].x, w * w)
	m[7] = uv2

## `s` without the body's shapes (bones only, `_op`-free) that lie wholly
## outside `box`.
static func _near_box(s: PackedFloat32Array, box: AABB) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in range(0, s.size(), 20):
		var kind: int = int(s[i])
		var op: int = int(s[i + 1])
		var mode: int = int(s[i + 18])
		if op == 0 and mode == 2 and kind <= 2:
			var a := Vector3(s[i + 2], s[i + 3], s[i + 4])
			var b := Vector3(s[i + 5], s[i + 6], s[i + 7])
			var r: float = maxf(s[i + 8], s[i + 9]) + s[i + 10]
			var sb: AABB
			if kind == 0:
				sb = AABB(a.min(b) - Vector3.ONE * r, (a.max(b) - a.min(b)) + Vector3.ONE * r * 2.0)
			else:
				var e: Vector3 = b + Vector3.ONE * (r + 0.01)
				sb = AABB(a - e, e * 2.0)
			if not sb.intersects(box):
				continue
		out.append_array(s.slice(i, i + 20))
	return out
