class_name BodySkin
extends RefCounted
## A man's body as one skinned mesh, for when he is near enough to see how
## he is put together. The parts `Pilot` hangs on its joints -- trunk,
## pelvis, upper arms, forearms, thighs, shins, feet, the round of each
## shoulder -- are merged into one mesh weighted to the joints: each vertex
## to its own joint, and near the pivot it shares with the next joint, half
## and half to that one. So an arm raised pulls the shoulder up with it, an
## elbow or a knee bends as one piece of flesh, and nothing is a ball on a
## stick.
##
## The joints are still the joints: the animation, the hit tests, the
## ragdoll and the lost limbs all work on them as before. The skeleton only
## copies them (`pose`). Further off he goes back to the separate parts,
## which cost nothing to move (`Pilot._skin_tick`).
##
## The surface's own pattern -- pores, mottling, the weave -- is drawn where
## the vertex is at rest, not where the bones have moved it (carried in the
## UVs, `Flesh` `rest_uv`), so it does not crawl over him as he moves, and
## it is the same pattern the separate parts show.

## Past this distance (to the shared pivot) a vertex is all its own joint's.
const BLEND := 0.10
## Inside this, half and half.
const CORE := 0.03

## The joints that are bones, by name, with the joint each hangs from.
static func bones_of(fig: Pilot) -> Array:
	return [["hips", fig.hips, ""], ["torso", fig.torso, "hips"], ["head", fig.head, "torso"],
		["arm_l", fig.arm_l, "torso"], ["fore_l", fig.fore_l, "arm_l"],
		["arm_r", fig.arm_r, "torso"], ["fore_r", fig.fore_r, "arm_r"],
		["leg_l", fig.leg_l, "hips"], ["shin_l", fig.shin_l, "leg_l"], ["foot_l", fig.foot_l, "shin_l"],
		["leg_r", fig.leg_r, "hips"], ["shin_r", fig.shin_r, "leg_r"], ["foot_r", fig.foot_r, "shin_r"]]

## The bones of his hands, after `bones_of`: the wrist, the palm, three to
## each finger and two to the thumb, named "<side>_wrist", "<side>_palm",
## "<side>_f<finger>_<joint>", "<side>_t<joint>". Only for a hand he has.
static func hand_bones(fig: Pilot) -> Array:
	var out: Array = []
	for side in ["l", "r"]:
		var h: Dictionary = fig._hand_l if side == "l" else fig._hand_r
		if h.is_empty() or not is_instance_valid(h.get("wrist")):
			continue
		out.append([side + "_wrist", h["wrist"], "fore_" + side])
		out.append([side + "_palm", h["palm"], side + "_wrist"])
		var fingers: Array = h["fingers"]
		for fi in fingers.size():
			var chain: Array = fingers[fi]
			for k in chain.size():
				out.append(["%s_f%d_%d" % [side, fi, k], chain[k],
					side + "_palm" if k == 0 else "%s_f%d_%d" % [side, fi, k - 1]])
		var th: Array = h["thumb"]
		out.append([side + "_t0", th[0], side + "_palm"])
		out.append([side + "_t1", th[1], side + "_t0"])
	return out

## Where joint `n` is in `fig`'s own frame at rest: every joint straight, so
## only where each sits on the one before.
static func _rest_of(fig: Pilot, n: Node3D) -> Vector3:
	var at := Vector3.ZERO
	var c: Node = n
	while c != null and c != fig:
		at += (c as Node3D).position
		c = c.get_parent()
	return at

## What his skinned body is made of: [bones (joints), rest origins, parts]
## -- each part [mesh instance, bone, pivots in its joint's frame, key] --
## or empty if he has not the joints for it.
static func plan(fig: Pilot) -> Array:
	var bl: Array = bones_of(fig)
	var idx := {}
	var joints: Array = []
	var rest: Array = []
	for i in bl.size():
		var b: Array = bl[i]
		if not is_instance_valid(b[1]):
			return []
		idx[b[1]] = i
		joints.append(b[1])
		rest.append(_rest_of(fig, b[1]))
	# for each bone: the pivots it shares with others, [point, other bone]
	var parts: Array = []
	for i in bl.size():
		var pv: Array = []
		var par: String = bl[i][2]
		for k in bl.size():
			if bl[k][0] == par or bl[k][2] == bl[i][0]:
				# with its parent at its own origin; with a child at the child's
				var at: Vector3 = (rest[i] as Vector3) if bl[k][0] == par else (rest[k] as Vector3)
				pv.append([at - (rest[i] as Vector3), k])
		for c in (joints[i] as Node3D).get_children():
			var mi := c as MeshInstance3D
			if mi == null or not mi.visible or not mi.has_meta("body") or fig._head_meshes.has(mi):
				continue
			parts.append([mi, i, pv, _key(mi, i, pv)])
	return [joints, rest, parts]

static func _key(mi: MeshInstance3D, bi: int, pv: Array) -> String:
	var pk: Array = []
	for p in pv:
		pk.append("%s:%d" % [str(((p[0] as Vector3) * 1000.0).round()), int(p[1])])
	return "%d|%s|%d|%s" % [mi.mesh.get_rid().get_id(), str(mi.transform), bi, ",".join(pk)]

## The parts of `pl` (`plan`) not yet worked out.
static func missing(pl: Array) -> Array:
	var out: Array = []
	for p in pl[2]:
		if not _parts.has(p[3]):
			out.append(p)
	return out

## One part worked out and kept (the slow bit: a few milliseconds).
static func prepare(p: Array) -> void:
	_part_data(p[0], int(p[1]), p[2], p[3])

## His skinned body, from `pl` (`plan`), every part of which is worked out
## already: fast. [Skeleton3D, MeshInstance3D, bones, the parts it stands in
## for].
static func build(fig: Pilot, pl: Array = []) -> Array:
	if pl.is_empty():
		pl = plan(fig)
	if pl.is_empty() or (pl[2] as Array).is_empty():
		return []
	var joints: Array = pl[0]
	var rest: Array = pl[1]
	var skel := Skeleton3D.new()
	skel.name = "BodySkel"
	var skin := Skin.new()
	var bl: Array = bones_of(fig)
	for i in joints.size():
		skel.add_bone(String(bl[i][0]))
		var rx := Transform3D(Basis(), rest[i])
		skel.set_bone_rest(i, rx)
		skin.add_bind(i, rx.affine_inverse())
	var am := ArrayMesh.new()
	var mats: Array = []
	var parts: Array = []
	for p in pl[2]:
		var mi: MeshInstance3D = p[0]
		var data: Array = _part_data(mi, int(p[1]), p[2], p[3])
		var arrays: Array = data.duplicate()
		# from the joint's frame to his: at rest only moved
		arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis(), rest[int(p[1])]) * (data[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mats.append(Flesh.rest_version(mi.material_override))
		parts.append(mi)
	var mi_out := MeshInstance3D.new()
	mi_out.name = "BodySkin"
	mi_out.mesh = am
	for k in mats.size():
		mi_out.set_surface_override_material(k, mats[k])
	mi_out.skin = skin
	skel.add_child(mi_out)
	mi_out.skeleton = NodePath("..")
	return [skel, mi_out, joints, parts]

## A part's surface, weighted, in its joint's frame: worked out once for each
## shape of part in each place and kept -- a crowd is made of a few dozen
## shapes of part, and working the weights out is the slow bit.
static var _parts: Dictionary = {}

static func _part_data(mi: MeshInstance3D, bi: int, pv: Array, key: String) -> Array:
	if _parts.has(key):
		return _parts[key]
	if _parts.size() > 3000:
		_parts.clear()
	var xf: Transform3D = mi.transform
	var arrs: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = xf * (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	# normals through the inverse transpose; nobody's parts are skewed much
	var norms: PackedVector3Array = Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) \
		* (arrs[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	var n: int = verts.size()
	var uv := PackedVector2Array()
	uv.resize(n)
	var uv2 := PackedVector2Array()
	uv2.resize(n)
	var bones := PackedInt32Array()
	bones.resize(n * 4)
	var weights := PackedFloat32Array()
	weights.resize(n * 4)
	var pts := PackedVector3Array()
	for p in pv:
		pts.append(p[0])
	var r2: float = (CORE + BLEND) * (CORE + BLEND)
	for vi in n:
		var v: Vector3 = verts[vi]
		# the pattern where it is at rest, in the joint's frame
		uv[vi] = Vector2(v.x, v.y)
		uv2[vi] = Vector2(v.z, 0.0)
		var near := false
		for q in pts:
			if v.distance_squared_to(q) < r2:
				near = true
				break
		if near:
			_weigh(v, bi, pv, bones, weights, vi * 4)
		else:
			# the most of them: all its own joint's
			bones[vi * 4] = bi
			weights[vi * 4] = 1.0
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_TEX_UV2] = uv2
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = arrs[Mesh.ARRAY_INDEX]
	_parts[key] = out
	return out

## Vertex `v` (his frame) of a part on bone `own`: its own bone, and the
## other bone at each pivot it is near, half and half at the pivot itself.
static func _weigh(v: Vector3, own: int, pv: Array, bones: PackedInt32Array, weights: PackedFloat32Array, at: int) -> void:
	var ids: Array = [own]
	var ws: Array = [1.0]
	for p in pv:
		var d: float = maxf(v.distance_to(p[0]) - CORE, 0.0)
		var w: float = 0.5 * (1.0 - smoothstep(0.0, BLEND, d))
		if w > 0.01:
			ids.append(int(p[1]))
			ws.append(w)
	# the shares of the others first, out of what is the vertex's own
	var other := 0.0
	for k in range(1, ws.size()):
		other += float(ws[k])
	if other > 0.5:
		for k in range(1, ws.size()):
			ws[k] = float(ws[k]) * 0.5 / other
		other = 0.5
	ws[0] = 1.0 - other
	# four at most, the biggest
	while ids.size() > 4:
		var lo: int = 1
		for k in range(2, ws.size()):
			if float(ws[k]) < float(ws[lo]):
				lo = k
		ws[0] = float(ws[0]) + float(ws[lo])
		ids.remove_at(lo)
		ws.remove_at(lo)
	for k in ids.size():
		bones[at + k] = int(ids[k])
		weights[at + k] = float(ws[k])

## The skeleton to where the joints are now.
static func pose(fig: Pilot, skel: Skeleton3D, joints: Array) -> void:
	if not is_instance_valid(skel):
		return
	var inv: Transform3D = fig.global_transform.affine_inverse()
	for i in joints.size():
		var j := joints[i] as Node3D
		if not is_instance_valid(j):
			continue
		var xf: Transform3D = inv * j.global_transform
		skel.set_bone_pose_position(i, xf.origin)
		skel.set_bone_pose_rotation(i, xf.basis.get_rotation_quaternion())
		skel.set_bone_pose_scale(i, xf.basis.get_scale())
