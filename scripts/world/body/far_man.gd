class_name FarMan
extends RefCounted
## A man as he is drawn from across a street: one mesh, fast to his joints.
##
## Near, he is a sculpted body (`BodySculpt`). Further off he was the parts that
## stand in for it -- the pouches, the ears, the round of each shoulder, the whip
## of his radio, eight pieces of rifle -- and that is fifty-four things for a
## figure forty pixels high: each moved every frame, filed again under where it
## now is, and looked for in the view and in every split of the sun's shadow. With
## sixteen a side it was two and a half thousand of them, and a tenth of the frame.
##
## So past `Pilot.SKIN_NEAR` all that hangs on his hips is put out of sight, which
## is one switch, and with it the weapon in his hands; and he is drawn as this. It
## is made of the same parts, each fast to the joint it hung on, in flat colours at
## its corners and with fewer triangles the further off it goes, and it follows
## the joints he has: the animation, the hits, what is stuck in him and what he has
## lost are the figure's own, hidden or not.
##
## Men in one uniform and of one build are the same mesh, and only the colour of
## the skin is each man's own. Anybody in clothes of his own has one of his own.
##
## Far off is as he looks and not as he is (`Pilot._looks_off`): through a scope a
## man across a valley is near.

## His joints, each after the one it hangs on.
const JOINTS := ["hips", "torso", "head", "arm_l", "fore_l", "wrist_l", "arm_r", "fore_r", "wrist_r",
	"leg_l", "shin_l", "foot_l", "leg_r", "shin_r", "foot_r"]
## How far out the first of its levels may be, in metres: a pixel at `SKIN_NEAR` is
## four centimetres and a half, and two on a screen with twice the lines.
const FINE := 0.012
## ...of a weapon, which is also what lies on the ground where he fell, with whoever is
## to pick it up standing over it (`Firearm.Drop`).
const FINE_GUN := 0.001
## What is not drawn as far off as this anyway is left out of it (`MeshKit.thin`).
const SHOWN_TO := 140.0
## Room for him whichever way he is lying, from his feet or, fallen, from the
## middle of him: his corners are kept each by its own joint, so the engine cannot
## tell where he is from those.
const ROOM := AABB(Vector3(-1.4, -1.4, -2.0), Vector3(2.8, 3.7, 4.0))

## Nobody is looking: a server, or a run with no window.
static var off: bool = DisplayServer.get_name() == "headless"
## By uniform and build: his mesh, the last so many of them there were men in; and
## those being made, by the same, or by whose it is where it is one man's alone.
static var _men := {}
const KEPT := 48
static var _making := {}
## Weapons, by what is on them (`GunModel.build`); each what is making it until it
## is made.
static var _guns := {}

var mesh: ArrayMesh = null
var _mi: MeshInstance3D = null
var _skel := RID()
var _joints: Array[Node3D] = []
## For each joint the one it hangs on, among them; and where each is in his frame.
var _up := PackedInt32Array()
var _at: Array[Transform3D] = []
var _skin := Color.WHITE
var _key := ""
var _alone := false
var _gun_mi: MeshInstance3D = null
var _gun_of: Node3D = null
var _gun_key := ""

## `fig` as he is drawn from far off, begun: it is made off the main thread, and he
## is drawn as he was until it is there (`ready`).
static func of(fig: Pilot) -> FarMan:
	var f := FarMan.new()
	f._joints = joints_of(fig)
	for j in f._joints:
		f._up.append(f._joints.find(j.get_parent() as Node3D) if j.get_parent() is Node3D else -1)
		f._at.append(Transform3D.IDENTITY)
	f._skin = fig._skin_col
	f._alone = fig.far_key == ""
	f._key = fig.far_key if not f._alone else "of %d" % f.get_instance_id()
	if _men.has(f._key) or _making.has(f._key):
		return f
	var parts: Array = []
	var shells: Array = []
	_gather(fig, fig.hips, Transform3D.IDENTITY, 0, f, parts, shells)
	var rest := PackedVector3Array()
	for j in f._joints:
		rest.append(BodySkin._rest_of(fig, j))
	_making[f._key] = Errand.send(_make.bind(parts, shells, rest, not f._alone), &"far man")
	return f

## Those of `JOINTS` he has.
static func joints_of(fig: Pilot) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var hands := {"wrist_l": fig._hand_l, "wrist_r": fig._hand_r}
	for n: String in JOINTS:
		var j: Variant = (hands[n] as Dictionary).get("wrist") if hands.has(n) else fig.get(n)
		if is_instance_valid(j):
			out.append(j)
	return out

func ready() -> bool:
	if mesh == null and _making.has(_key):
		var job: Errand = _making[_key]
		if not job.done():
			return false
		_making.erase(_key)
		if not job.out.is_empty():
			mesh = _of_arrays(job.out)
			mesh.custom_aabb = ROOM
			if not _alone:
				_men[_key] = mesh
				if _men.size() > KEPT:
					_men.erase(_men.keys()[0])
	if mesh == null and _men.has(_key):
		# (the last in is the last to go)
		mesh = _men[_key]
		_men.erase(_key)
		_men[_key] = mesh
	return mesh != null

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _alone:
			_making.erase(_key)
		if _skel.is_valid():
			RenderingServer.free_rid(_skel)

## No more of him as this: he is not what it was made of.
func leave() -> void:
	for n: Variant in [_mi, _gun_mi]:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_mi = null
	_gun_mi = null
	_gun_of = null

## On to `n` from the figure it was on, which is about to go.
func give(n: Node3D) -> void:
	_mi.get_parent().remove_child(_mi)
	n.add_child(_mi)
	_joints.clear()
	_gun_mi = null
	_gun_of = null

## Fallen (`Ragdoll`): each joint to where the limb it was on has got to. `on` is
## [which of `limbs`, where it sits on it] for each; what was on a limb he no
## longer has comes to a point inside him.
func pose_fallen(limbs: Dictionary, on: Array) -> void:
	var core: Node3D = limbs.get("pelvis", limbs.get("torso"))
	if core == null or not is_instance_valid(core):
		return
	var mid: Vector3 = core.global_position
	_mi.global_transform = Transform3D(Basis.IDENTITY, mid)
	var inv := Transform3D(Basis.IDENTITY, -mid)
	for i in on.size():
		var b: Variant = limbs.get(on[i][0])
		RenderingServer.skeleton_bone_set_transform(_skel, i, inv * ((b as Node3D).global_transform * (on[i][1] as Transform3D))
			if is_instance_valid(b) else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))

## Drawn as this, on `fig`, or not.
func show(fig: Pilot, yes: bool) -> void:
	if not yes:
		if is_instance_valid(_mi):
			_mi.visible = false
		if is_instance_valid(_gun_mi):
			_gun_mi.visible = false
		return
	if not is_instance_valid(_mi):
		_skel = RenderingServer.skeleton_create()
		RenderingServer.skeleton_allocate_data(_skel, _joints.size())
		_mi = MeshInstance3D.new()
		_mi.name = "FarMan"
		_mi.mesh = mesh
		_mi.material_override = FarModel.paint()
		_mi.set_instance_shader_parameter(&"coat", _skin)
		_mi.set_notify_transform(false)
		_mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		# hung on the engine's skeleton itself and not on a `Skeleton3D`, which would
		# be another node to a man and three calls to a joint; and hung on it again
		# whenever he comes into the tree, which takes it off
		_mi.tree_entered.connect(_hang)
		fig.add_child(_mi)
	_mi.visible = true
	pose(fig)

func _hang() -> void:
	RenderingServer.instance_attach_skeleton(_mi.get_instance(), _skel)

## Its joints to where his are, and the weapon to where that is.
func pose(fig: Pilot) -> void:
	for i in _joints.size():
		var xf: Transform3D = _joints[i].transform
		if _up[i] >= 0:
			xf = _at[_up[i]] * xf
		_at[i] = xf
		RenderingServer.skeleton_bone_set_transform(_skel, i, xf)
	var held: Node3D = fig.gun_node if is_instance_valid(fig.gun_node) else null
	if held != _gun_of:
		_take_up(fig, held)
	if _gun_mi != null:
		if _gun_mi.mesh == null:
			_gun_mi.mesh = FarMan.gun(_gun_key)
		_gun_mi.visible = held.visible
		_gun_mi.transform = fig.weapon_mount.transform * held.transform

# ---------------------------------------------------------------- the weapon
## Another weapon in his hands, or none.
func _take_up(fig: Pilot, held: Node3D) -> void:
	_gun_of = held
	if held == null:
		if is_instance_valid(_gun_mi):
			_gun_mi.queue_free()
		_gun_mi = null
		return
	_gun_key = String(held.get_meta(&"far_key", ""))
	if _gun_mi == null:
		_gun_mi = MeshInstance3D.new()
		_gun_mi.name = "FarGun"
		_gun_mi.material_override = FarModel.paint()
		_gun_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gun_mi.set_notify_transform(false)
		fig.add_child(_gun_mi)
	_gun_mi.mesh = FarMan.gun(_gun_key)

## Weapon `n`, just put together for the first time (`GunModel.build`), as it is
## from far off: made now, while what its parts are made of is still to hand.
static func keep_gun(key: String, n: Node3D) -> void:
	n.set_meta(&"far_key", key)
	if off or _guns.has(key):
		return
	var parts: Array = []
	_gather_plain(n, Transform3D.IDENTITY, parts)
	_guns[key] = Errand.send(_make.bind(parts, [], PackedVector3Array([Vector3.ZERO]), false, FINE_GUN), &"far gun")

## The weapon of `key`, or null until it has been made, in one piece and one paint
## (`FarModel.paint`).
static func gun(key: String) -> ArrayMesh:
	var e: Errand = _guns.get(key) as Errand
	if e != null and e.done():
		_guns[key] = null
		if not e.out.is_empty():
			e.out[0][Mesh.ARRAY_BONES] = null
			e.out[0][Mesh.ARRAY_WEIGHTS] = null
			_guns[key] = _of_arrays(e.out)
	return _guns.get(key) as ArrayMesh

# ------------------------------------------------------------------- made once
## What is drawn from far off of all that hangs on joint `bone`, `n`, and on the
## joints below it: [mesh, where it is in its joint's frame, joint, what it is
## painted with] for each -- or what the mesh is made of in its place. His skin,
## his hair and his beard, which are all the one
## skull lifted off itself (`Anatomy._shell`), go into `shells`.
static func _gather(fig: Pilot, n: Node3D, xf: Transform3D, bone: int, f: FarMan, parts: Array, shells: Array) -> void:
	for c in n.get_children():
		var d := c as Node3D
		if d == null:
			continue
		var k: int = f._joints.find(d)
		if k >= 0:
			if d.visible:
				_gather(fig, d, Transform3D.IDENTITY, k, f, parts, shells)
			continue
		var at: Transform3D = xf * d.transform
		# from here his hand is a mitten, whichever is being drawn now; and he has a
		# head, though it is hidden from himself
		var there: bool = d.visible or fig._hand_l.get("mitt") == d or fig._hand_r.get("mitt") == d \
			or fig._head_meshes.has(d)
		if fig._hand_l.get("palm") == d or fig._hand_r.get("palm") == d or fig._head_sculpt.has(d) or not there:
			continue
		var mi := d as MeshInstance3D
		if mi != null and mi.mesh != null and (mi.visibility_range_end <= 0.0 or mi.visibility_range_end > SHOWN_TO):
			var l: Array = _look(mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0))
			if mi.mesh.has_meta(&"few"):
				# (stubble is each man's own skin through short hair: not on a face
				# that others are to have as well)
				var few: Array = mi.mesh.get_meta(&"few")
				if fig.far_key == "" or few[3] != "stubble":
					shells.append([few, at, bone, l])
			elif not l.is_empty():
				parts.append([mi.mesh, at, bone, l])
		_gather(fig, d, at, bone, f, parts, shells)

static func _gather_plain(n: Node3D, xf: Transform3D, parts: Array) -> void:
	for c in n.get_children():
		var d := c as Node3D
		if d == null or not d.visible:
			continue
		var at: Transform3D = xf * d.transform
		var mi := d as MeshInstance3D
		if mi != null and mi.mesh != null and (mi.visibility_range_end <= 0.0 or mi.visibility_range_end > SHOWN_TO):
			for s in mi.mesh.get_surface_count():
				var l: Array = _look(mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(s))
				if not l.is_empty():
					parts.append([MeshKit.arrays_of(mi.mesh, s), at, 0, l])
		_gather_plain(d, at, parts)

## What a material comes to from far off: [colour, how rough, how metal, whether
## the corners' own colours go over it, whether it is his skin].
static func _look(m: Material) -> Array:
	var h := m as ShaderMaterial
	if h != null:
		var skin: Variant = h.get_shader_parameter("skin")
		if skin is Color:
			return [skin, 0.6, 0.0, true, true]
		var cloth: Variant = h.get_shader_parameter("cloth")
		if cloth is Color:
			return [cloth, 0.9, 0.0, true, false]
	var l: Array = FarModel._look_of(m)
	if l.is_empty():
		return []
	if l.size() > 4:
		return [(l[0] as Color).linear_to_srgb(), l[1], l[2], false, false]
	var s := m as StandardMaterial3D
	# what shines of itself: the flash on his shoulder
	if s != null and s.emission_enabled:
		l[2] = 1.0 + s.emission_energy_multiplier
	l.append(false)
	return l

## All of it in one, thinned, on a worker: [its arrays, its levels] into `out`.
## `coated`: the colour of his skin is left for each man to put in. `fine`: how far
## out the first of its levels may be.
static func _make(out: Array, _off: Semaphore, parts: Array, shells: Array, rest: PackedVector3Array, coated: bool,
		fine := FINE) -> void:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	# what shines is a hand across and says whose side he is on: it is there, all of
	# it, however few triangles the rest of him comes to
	var kept := PackedInt32Array()
	var bs := PackedInt32Array()
	var all: Array = []
	for p: Array in parts:
		var arr: Array = p[0] if p[0] is Array else MeshKit.known_arrays(p[0])
		if not arr.is_empty():
			all.append([arr, p[1], p[2], p[3]])
	if not shells.is_empty():
		all.append(_head(shells))
	for p: Array in all:
		var arr: Array = p[0]
		var xf: Transform3D = p[1]
		var l: Array = p[3]
		var from: int = vs.size()
		var v: PackedVector3Array = Transform3D(xf.basis, xf.origin + rest[p[2]]) * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var many: int = v.size()
		vs.append_array(v)
		ns.append_array(Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		var c: Color = l[0]
		c.a = 0.0 if coated and bool(l[4]) else 1.0
		var col := PackedColorArray()
		if l.size() > 5:
			col = arr[Mesh.ARRAY_COLOR]
		elif bool(l[3]) and c.a > 0.0 and arr[Mesh.ARRAY_COLOR] is PackedColorArray:
			col = (arr[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
			for i in many:
				var q: Color = col[i]
				col[i] = Color(q.r * c.r, q.g * c.g, q.b * c.b, 1.0 if q.a > 0.0 else 0.0)
		else:
			col.resize(many)
			col.fill(c)
		cs.append_array(col)
		var how := PackedVector2Array()
		how.resize(many)
		how.fill(Vector2(float(l[1]), float(l[2])))
		uv.append_array(how)
		var on := PackedInt32Array()
		on.resize(many)
		on.fill(p[2])
		bs.append_array(on)
		var ii: PackedInt32Array
		if arr[Mesh.ARRAY_INDEX] is PackedInt32Array and not (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			ii = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
		else:
			ii = PackedInt32Array(range(many))
		if xf.basis.determinant() < 0.0:
			ii.reverse()
		for i in ii.size():
			ii[i] += from
		if float(l[2]) > 1.0:
			kept.append_array(ii)
		else:
			ix.append_array(ii)
	if ix.is_empty():
		return
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_INDEX] = ix
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(25.0, 60.0, [])
	var first: PackedInt32Array = ix
	var levels := {}
	for k in im.get_surface_lod_count(0):
		var by: float = im.get_surface_lod_size(0, k)
		if by <= fine:
			first = im.get_surface_lod_indices(0, k)
		else:
			levels[by] = im.get_surface_lod_indices(0, k)
	# only the corners those have between them, each in its own joint's frame
	var to := PackedInt32Array()
	to.resize(vs.size())
	to.fill(-1)
	var left := PackedInt32Array()
	first = first + kept
	for by: float in levels:
		levels[by] = (levels[by] as PackedInt32Array) + kept
	var lists: Array = [first]
	lists.append_array(levels.values())
	for l: PackedInt32Array in lists:
		for i in l:
			if to[i] < 0:
				to[i] = left.size()
				left.append(i)
	var fewer: Array = []
	fewer.resize(Mesh.ARRAY_MAX)
	var v2 := PackedVector3Array()
	var n2 := PackedVector3Array()
	var c2 := PackedColorArray()
	var u2 := PackedVector2Array()
	var b2 := PackedInt32Array()
	for i in left:
		var b: int = bs[i]
		v2.append(vs[i] - rest[b])
		n2.append(ns[i].normalized())
		c2.append(cs[i])
		u2.append(uv[i])
		for q in 4:
			b2.append(b)
	fewer[Mesh.ARRAY_VERTEX] = v2
	fewer[Mesh.ARRAY_NORMAL] = n2
	fewer[Mesh.ARRAY_COLOR] = c2
	fewer[Mesh.ARRAY_TEX_UV] = u2
	fewer[Mesh.ARRAY_BONES] = b2
	var w := PackedFloat32Array()
	w.resize(b2.size())
	w.fill(0.25)
	fewer[Mesh.ARRAY_WEIGHTS] = w
	fewer[Mesh.ARRAY_INDEX] = _through(to, first)
	var fewest := {}
	for by: float in levels:
		fewest[by] = _through(to, levels[by])
	out.append(fewer)
	out.append(fewest)

static func _through(to: PackedInt32Array, ix: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(ix.size())
	for i in ix.size():
		out[i] = to[ix[i]]
	return out

## One head out of his skin, his hair and his beard. They are the same points of
## the same skull, each lifted off it where it grows and sunk under it where it
## does not: so at each point the outermost of them is what is seen, and one
## surface has all three of them. (Each made thinner by itself, the hair came
## through his face.)
static func _head(shells: Array) -> Array:
	var skin: Array = shells[0]
	var at: PackedVector3Array = (skin[0][0] as PackedVector3Array).duplicate()
	var ns: PackedVector3Array = (skin[0][1] as PackedVector3Array).duplicate()
	var cs := PackedColorArray()
	cs.resize(at.size())
	for i in at.size():
		var best := -1.0
		for s: Array in shells:
			var few: Array = s[0]
			var p: Vector3 = (few[0] as PackedVector3Array)[i]
			var d: float = p.distance_squared_to(Anatomy.SKULL_AT)
			if d > best:
				best = d
				at[i] = p
				ns[i] = (few[1] as PackedVector3Array)[i]
				var c: Color = (s[3][0] as Color).srgb_to_linear()
				var q: Color = (few[2] as PackedColorArray)[i]
				# clear through where it is his skin, for whose it is to go in
				var on := Color(c.r * q.r, c.g * q.g, c.b * q.b).linear_to_srgb()
				on.a = 0.0 if bool(s[3][4]) else 1.0
				cs[i] = on
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_COLOR] = cs
	a[Mesh.ARRAY_INDEX] = Anatomy.few_grid()
	return [a, skin[1], skin[2], [Color.WHITE, 0.6, 0.0, true, false, true]]

static func _of_arrays(out: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out[0], [], out[1])
	return m
