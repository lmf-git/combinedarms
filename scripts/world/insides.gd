class_name Insides
extends RefCounted
## What is under his skin, drawn: the skeleton and the organs of `Organs`,
## the same shapes a round is traced through -- what you see through a hole
## is what the round went through.
##
## One mesh to a joint, made once for every man (`mesh_for`) and shared: the
## bones in one surface, dry, and the organs in another, wet, in their
## colours. Widened with his trunk (`Organs.trunk_scale`) by the instance,
## not by the mesh. Hung on his joints, so they move with him and go with him
## into the ragdoll.
##
## Inside him they cannot be seen, so they are only put in once he is opened
## up (`Wounds`): through a hole, a crater, a limb gone, they are what is
## there -- and a man nobody has hurt costs nothing for them.

static var _meshes: Dictionary = {}
static var _mat_bone: StandardMaterial3D = null
static var _mat_wet: StandardMaterial3D = null

static func _mats() -> void:
	if _mat_bone != null:
		return
	_mat_bone = StandardMaterial3D.new()
	_mat_bone.vertex_color_use_as_albedo = true
	_mat_bone.roughness = 0.6
	_mat_bone.metallic_specular = 0.4
	_mat_wet = StandardMaterial3D.new()
	_mat_wet.vertex_color_use_as_albedo = true
	_mat_wet.roughness = 0.22
	_mat_wet.metallic_specular = 0.65

## The few shapes the insides are made of, as [vertices, normals, indices]: a
## ball, the rounded end of a tube, and a tube a metre long and a metre thick.
enum {BALL, END, TUBE}
static var _shapes: Array = []

static func _ball_shape(around: int, rings: int) -> Array:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = around
	sm.rings = rings
	return _shape_of(sm)

static func _shape_of(m: PrimitiveMesh) -> Array:
	var a: Array = m.get_mesh_arrays()
	return [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX]]

## (The engine keeps its own shapes on the card and nowhere else: to have their
## corners back is a wait of four milliseconds each, so it is done at the start,
## `Rehearsal`, and not when the first round opens somebody.)
static func shapes() -> void:
	if not _shapes.is_empty():
		return
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 8
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	_shapes = [_ball_shape(14, 7), _ball_shape(8, 4), _shape_of(cm)]

## One surface of them, as it is listed: which shape, where, what colour. Made
## all at once, natively (`shapes.rs`): a trunk is a hundred and twenty shapes,
## and a corner at a time in script a round into a man already opened up was a
## twentieth of a second, and a tenth or more in the thick of it.
class Lot:
	var what := PackedByteArray()
	var to: Array[Transform3D] = []
	var c := PackedColorArray()

	func add(shape: int, xf: Transform3D, col: Color) -> void:
		what.append(shape)
		to.append(xf)
		c.append(col)

	func into(m: ArrayMesh, mat: Material) -> void:
		var got: Array = Sim.native.put_together(Insides._shapes, what, to, c)
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = got[0]
		a[Mesh.ARRAY_NORMAL] = got[1]
		a[Mesh.ARRAY_COLOR] = got[2]
		a[Mesh.ARRAY_INDEX] = got[3]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, mat)

## The insides of a joint of kind `kind` (`Organs`) on side `side`, as one
## mesh, made once and shared by everybody whose insides there are whole.
static func mesh_for(kind: String, side: int) -> Mesh:
	var key := "%s%d" % [kind, side]
	if not _meshes.has(key):
		_meshes[key] = _build(kind, side, [])
	return _meshes[key]

const WOUND := Color(0.30, 0.02, 0.03)
const CRACK := Color(0.16, 0.04, 0.03)

## The same with what rounds did there (`damage`): his own, made each time it
## changes. `dmg` [entry index, side of a pair, in (joint), out (joint),
## power], as `damage` keeps them.
static func _build(kind: String, side: int, dmg: Array) -> Mesh:
	shapes()
	_mats()
	var am := ArrayMesh.new()
	for bone in [true, false]:
		var st := Lot.new()
		for o in Organs.of_joint(kind):
			if bool(o[Organs.IS_BONE]) != bone:
				continue
			var sxs: Array = [-1.0, 1.0] if int(o[Organs.SIDE]) == Organs.PAIR else [1.0]
			for sx in sxs:
				_part(st, o, side, sx, _those_on(dmg, int(o[Organs.INDEX]), float(sx)))
		if not st.what.is_empty():
			st.into(am, _mat_bone if bone else _mat_wet)
	return am

## What of `dmg` was done to the thing of that index, on that side of a pair.
static func _those_on(dmg: Array, index: int, sx: float) -> Array:
	return dmg.filter(func(d: Array) -> bool: return int(d[0]) == index and is_equal_approx(float(d[1]), sx))

## All that has been done to what `p` (one step of a round's path, `Organs.trace_in`) is, in
## `who` (`Pilot` or `Ragdoll`): the round of the path itself last. If he has it no longer, or
## there was no more to be done to it, as a round of `power` would have.
static func done_to(who: Object, p: Array, power: float) -> Array:
	var kept: Dictionary = who.get("inner_damage") if is_instance_valid(who) else {}
	var got: Array = _those_on(kept.get(p[16], []), int(p[14]), float(p[15]))
	if got.is_empty():
		var inv: Transform3D = (p[7] as Transform3D).affine_inverse()
		got.append([int(p[14]), float(p[15]), inv * (p[3] as Vector3), inv * (p[4] as Vector3), power])
	return got

## What `p` is by itself, with `hits` done to it (`done_to`) -- and the last of them, if not
## `through`, only as far as it has got on its way in. For the X-ray (`WoundView`): in the frame
## `own` of the joint's, and in colours for something that no light falls on.
static func one(p: Array, hits: Array, own: Transform3D, through: bool) -> Mesh:
	shapes()
	var st := Lot.new()
	_part(st, Organs.list()[int(p[14])], int(p[10]), float(p[15]), hits, through)
	var into_own: Transform3D = own.affine_inverse()
	for i in st.what.size():
		st.to[i] = into_own * st.to[i]
		# (a material's colour is made into light by the engine, a corner's is taken as it is)
		st.c[i] = st.c[i].srgb_to_linear()
	var am := ArrayMesh.new()
	st.into(am, null)
	return am

## One thing inside him, as it is: whole, or with what the rounds through it
## did to it; the last of them not all of it yet if it is not `through`.
static func _part(st: Lot, o: Array, side: int, sx: float, hits: Array, through := true) -> void:
	var pq: Array = Organs.placed(o, side, sx)
	var p: Vector3 = pq[0]
	var q: Vector3 = pq[1]
	var col: Color = o[Organs.COL]
	var bone: bool = o[Organs.IS_BONE]
	var rng := RandomNumberGenerator.new()
	if int(o[Organs.SHAPE]) == Organs.CAP:
		var r: float = float(o[Organs.R])
		if not through:
			hits = hits.slice(0, -1)
		if not bone or hits.is_empty():
			_tube(st, p, q, r, col)
			# a vessel or a gut torn where it went through: dark, and open
			for h in hits:
				_ball(st, ((h[2] as Vector3) + (h[3] as Vector3)) * 0.5, r * 1.5, WOUND)
			return
		# A long bone broken: in pieces either side of where the round went
		# through, the ends apart and out of line, splinters round the break
		# -- more of it, and further, the heavier the round.
		var cuts: Array = []
		for h in hits:
			var mid: Vector3 = ((h[2] as Vector3) + (h[3] as Vector3)) * 0.5
			var t: float = clampf((mid - p).dot(q - p) / maxf((q - p).length_squared(), 1e-8), 0.05, 0.95)
			cuts.append([t, clampf(float(h[4]) / 300.0, 0.15, 1.0), h])
		cuts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		var t0 := 0.0
		var along: Vector3 = q - p
		var lng: float = along.length()
		var dirn: Vector3 = along / maxf(lng, 1e-6)
		var perp: Vector3 = dirn.cross(Vector3.FORWARD if absf(dirn.z) < 0.9 else Vector3.RIGHT).normalized()
		var kink := Vector3.ZERO
		for c in cuts:
			var sev: float = c[1]
			var gap: float = (0.004 + 0.022 * sev)
			var tc: float = float(c[0])
			var t_end: float = tc - gap * 0.5 / maxf(lng, 1e-6)
			if t_end > t0:
				_tube(st, p + along * t0 + kink, p + along * t_end + kink, r, col)
			rng.seed = hash(c[2])
			var hb: Vector3 = p + along * tc
			var hd: Vector3 = ((c[2][3] as Vector3) - (c[2][2] as Vector3)).normalized()
			# the splinters: thrown on along the round's way, and the marrow
			for i in 3 + int(sev * 7.0):
				var off: Vector3 = (hd * rng.randf_range(0.0, 1.0) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1),
					rng.randf_range(-1, 1)) * 0.7).normalized() * rng.randf_range(r, r * (2.0 + 5.0 * sev))
				var sz := Vector3(rng.randf_range(0.3, 0.7), rng.randf_range(0.8, 1.8), rng.randf_range(0.2, 0.5)) * r
				var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
				st.add(BALL, Transform3D(b * Basis.from_scale(sz), hb + off), col.darkened(rng.randf_range(0.0, 0.25)))
			_ball(st, hb, r * 0.9, WOUND)
			# the rest of it knocked out of line
			kink += (perp.rotated(dirn, rng.randf() * TAU)) * r * (0.6 + 2.0 * sev)
			t0 = tc + gap * 0.5 / maxf(lng, 1e-6)
		if t0 < 1.0:
			_tube(st, p + along * t0 + kink, q + kink, r, col)
		return
	# an ellipsoid
	st.add(BALL, Transform3D(Basis.from_scale(q * (1.0 if bone else 0.92)), p), col)
	for h in hits:
		var a: Vector3 = h[2]
		var b2: Vector3 = h[3]
		var pw: float = float(h[4])
		var sev2: float = clampf(pw / 300.0, 0.15, 1.0)
		rng.seed = hash(h)
		if bone:
			# a flat or round bone -- the skull, a shoulder blade, the pelvis --
			# holed where it went in and out, the hole out the bigger, and
			# cracked out from both
			for e in [[a, 0.6], [b2, 1.0]] if through or not is_same(h, hits.back()) else [[a, 0.6]]:
				var at: Vector3 = e[0]
				_ball(st, at, (0.005 + 0.012 * sev2) * float(e[1]), CRACK)
				var nrm: Vector3 = ((at - p) / (q * q)).normalized()
				for i in 4 + int(sev2 * 6.0):
					var tg: Vector3 = nrm.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1),
						rng.randf_range(-1, 1))).normalized()
					var ln: float = rng.randf_range(0.012, 0.03 + 0.05 * sev2)
					var mid2: Vector3 = at + tg * ln * 0.5
					# kept on the surface of it
					mid2 = p + (mid2 - p).normalized() * ((at - p).length())
					_tube(st, at, mid2 + tg * ln * 0.5, 0.0014, CRACK)
		else:
			# an organ: a hole in and a bigger one out, and the track between
			# them; a heavy round's torn wider round the track. Kept inside
			# it: the marks drawn a little in from where the round crossed
			# its surface, and no bigger than it is
			var smallest: float = minf(q.x, minf(q.y, q.z))
			var rw: float = minf(0.0025 + 0.006 * sev2, smallest * 0.35)
			var ai: Vector3 = a.lerp(p, 0.08)
			var bi: Vector3 = b2.lerp(p, 0.08)
			_tube(st, ai, bi, rw, WOUND)
			_ball(st, ai, rw * 1.25, WOUND)
			_ball(st, bi, rw * 1.6, WOUND)
			if pw > 150.0:
				for i in 3:
					_ball(st, ai.lerp(bi, rng.randf_range(0.2, 0.8)), rw * rng.randf_range(1.2, 1.7), WOUND)

static func _ball(st: Lot, at: Vector3, r: float, col: Color) -> void:
	st.add(BALL, Transform3D(Basis.from_scale(Vector3.ONE * r), at), col)

static func _tube(st: Lot, p: Vector3, q: Vector3, r: float, col: Color) -> void:
	var d: Vector3 = q - p
	if d.length() < 1e-5:
		_ball(st, p, r, col)
		return
	var up: Vector3 = d.normalized()
	var sd: Vector3 = up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	st.add(TUBE, Transform3D(Basis(sd * r, up * d.length(), sd.cross(up) * r), (p + q) * 0.5), col)
	for e in [p, q]:
		st.add(END, Transform3D(Basis(sd * r, up * r, sd.cross(up) * r), e), col)

# ---------------------------------------------------------------- damage
## What a round did inside `who` (`Pilot` or `Ragdoll`), going through `path`
## (`Organs.trace_in`) with `power`: kept, by joint, in its `inner_damage`,
## and drawn into its insides if they are in him to be seen. A leg bone broken
## lames him.
static func damage(who: Object, path: Array, power: float) -> void:
	if path.is_empty() or power < 8.0:
		return
	var dm: Dictionary = who.get("inner_damage")
	var changed := {}
	for p in path:
		if (p as Array).size() < 17:
			continue
		var key: String = p[16]
		var inv: Transform3D = (p[7] as Transform3D).affine_inverse()
		if not dm.has(key):
			dm[key] = []
		var lst: Array = dm[key]
		if lst.size() >= 24:
			continue
		lst.append([int(p[14]), float(p[15]), inv * (p[3] as Vector3), inv * (p[4] as Vector3), power])
		changed[key] = true
		# a broken leg: he goes on it badly from now on
		var nm: String = p[0]
		if who is Pilot and bool(p[13]) and (nm.contains("femur") or nm.contains("tibia")) and (who as Pilot).limp == 0.0:
			(who as Pilot).limp = -1.0 if nm.begins_with("left") else 1.0
		# a broken arm: it hangs, and he reaches with it no more
		if who is Pilot and bool(p[13]) and (nm.contains("humerus") or nm.contains("radius") or nm.contains("ulna")):
			(who as Pilot).broken_arm = -1.0 if nm.begins_with("left") else 1.0
	for key in changed:
		who.call(&"refresh_insides", key)

## Each part of him by its name in `Pilot.holes`: the key of what is inside it, the part
## it hangs on, and where on that.
const PARTS := {
	"hips": ["hips0", "", Vector3.ZERO],
	"torso": ["torso0", "hips", Vector3(0, 0.12, 0)],
	"head": ["head0", "torso", Vector3(0, 0.56, 0)],
	"arm_l": ["arm-1", "torso", Vector3(-0.25, 0.44, 0)], "arm_r": ["arm1", "torso", Vector3(0.25, 0.44, 0)],
	"fore_l": ["fore-1", "arm_l", Vector3(0, -0.30, 0)], "fore_r": ["fore1", "arm_r", Vector3(0, -0.30, 0)],
	"leg_l": ["thigh-1", "hips", Vector3(-0.11, -0.04, 0)], "leg_r": ["thigh1", "hips", Vector3(0.11, -0.04, 0)],
	"shin_l": ["shin-1", "leg_l", Vector3(0, -0.44, 0)], "shin_r": ["shin1", "leg_r", Vector3(0, -0.44, 0)]}
## How near the edge of a hole has to come to the joint between two parts of him for
## what is in the other one to be seen through it as well, in metres; and at his waist,
## where his gut goes from the one on into the other.
const NEXT_DOOR := 0.10
const AT_THE_WAIST := 0.19

## What of his insides there is any way to see: the keys ("arm-1") of what is in each part
## with one of `holes` in it, or close by, and in what each of the parts `gone` hung on.
## (The first hole anywhere used to put in the lot, and a man shot in the chest had his
## kneecaps and the bones of his hips and shoulders standing out through his clothes as
## soon as he bent.)
static func laid_open(holes: Array, gone: Array) -> Dictionary:
	var out := {}
	for h: Array in holes:
		var bone: String = h[0]
		if not PARTS.has(bone):
			continue
		out[PARTS[bone][0]] = true
		var from: Vector3 = h[1]
		var to: Vector3 = from + (h[2] as Vector3) * float(h[4])
		for other: String in PARTS:
			var joint: Vector3
			if PARTS[bone][1] == other:
				joint = Vector3.ZERO
			elif PARTS[other][1] == bone:
				joint = PARTS[other][2]
			else:
				continue
			var near: float = AT_THE_WAIST if bone + other in ["hipstorso", "torsohips"] else NEXT_DOOR
			if Geometry3D.get_closest_point_to_segment(joint, from, to).distance_to(joint) < near + float(h[3]):
				out[PARTS[other][0]] = true
	for g: String in gone:
		if PARTS.has(g) and PARTS.has(PARTS[g][1]):
			out[PARTS[PARTS[g][1]][0]] = true
	return out

## How far off they are drawn at all, metres: through a hole the size of a fist,
## from across a street, they are a dark spot.
const SEEN_R := 30.0

## Those to be drawn again for what has been done to them since, [insides, what
## has been done].
static var _due: Array = []

## Drawn again for what has been done to them since: as soon as there is
## somebody near enough to see them, and one a frame. In the thick of it a man is
## hit a dozen times in a second and most men further off than this, and every
## time all the shapes in the joint were put together again, there and then.
static func redraw(mi: Variant, dmg: Array) -> void:
	if not is_instance_valid(mi) or (mi as Node).has_meta(&"inside_due"):
		return                                # (it has `dmg` itself, not a copy)
	mi.set_meta(&"inside_due", true)
	_due.append([mi, dmg])
	if _due.size() == 1:
		(Engine.get_main_loop() as SceneTree).process_frame.connect(_draw_due, CONNECT_ONE_SHOT)

static func _draw_due() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var eye: Camera3D = tree.root.get_camera_3d()
	_due = _due.filter(func(d: Array) -> bool: return is_instance_valid(d[0]))
	var best: Array = []
	var best_d: float = SEEN_R * 1.1
	for d in _due:
		var off: float = (d[0] as Node3D).global_position.distance_to(eye.global_position) \
			if eye != null and (d[0] as Node3D).is_inside_tree() else INF
		if off < best_d:
			best = d
			best_d = off
	if not best.is_empty():
		var mi: MeshInstance3D = best[0]
		_due.erase(best)
		mi.remove_meta(&"inside_due")
		mi.mesh = _build(mi.get_meta(&"inside_kind", ""), int(mi.get_meta(&"inside_side", 0)), best[1])
	if _due.is_empty():
		return
	if best.is_empty():
		# nobody near any of them: looked at again in a while
		tree.create_timer(0.1, true, false, true).timeout.connect(_draw_due)
	else:
		tree.process_frame.connect(_draw_due, CONNECT_ONE_SHOT)

## Put into `fig` wherever he is open (`laid_open`), or `all` of them; each once.
static func give(fig: Pilot, all := false) -> void:
	if not is_instance_valid(fig.torso):
		return
	var open: Dictionary = {} if all else laid_open(fig.holes, fig.lost.keys())
	for jn in Organs.joints(fig):
		var key := "%s%d" % [jn[0], jn[2]]
		if fig.insides.has(key) or not (all or open.has(key)) or not is_instance_valid(jn[1]):
			continue
		fig.insides[key] = put(jn[1], String(jn[0]), int(jn[2]),
			Organs.hips_scale(fig.civilian_look) if jn[0] == "hips" else Organs.trunk_scale(fig.civilian_look),
			fig.inner_damage.get(key, []))
	mind_the_eyes(fig)

## Shown or not, those of his head and his trunk, by whether somebody is looking
## out of his eyes (`Pilot.set_head_visible`). His arms and his legs keep theirs.
static func mind_the_eyes(fig: Pilot) -> void:
	for key: String in ROUND_THE_EYE:
		if is_instance_valid(fig.insides.get(key)):
			(fig.insides[key] as Node3D).visible = not fig.looked_out_of

const ROUND_THE_EYE := ["head0", "torso0", "hips0"]

## The insides of joint `j` (of kind `kind`, on side `side`) hung on it.
static func put(j: Node3D, kind: String, side: int, ts: Vector3, dmg: Array = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Inside"
	mi.set_meta(&"inside_key", "%s%d" % [kind, side])
	mi.set_meta(&"inside_kind", kind)
	mi.set_meta(&"inside_side", side)
	mi.mesh = mesh_for(kind, side)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SEEN_R
	if kind in ["torso", "hips"]:
		mi.scale = ts
	j.add_child(mi)
	if not dmg.is_empty():
		redraw(mi, dmg)
	return mi
