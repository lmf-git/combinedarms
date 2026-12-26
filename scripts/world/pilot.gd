class_name Pilot
extends Node3D
## Low-poly aircrew figure with procedural walk / climb / seated poses, and the
## ability to hand itself over to a physics ragdoll.

var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var fore_l: Node3D
var fore_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var shin_l: Node3D
var shin_r: Node3D

var foot_l: Node3D
var foot_r: Node3D

var _head_meshes: Array = []
var weapon_mount: Node3D

const SUIT := Color(0.30, 0.33, 0.26)
const HARNESS := Color(0.16, 0.17, 0.15)
const HELMET := Color(0.80, 0.81, 0.83)
const VISOR := Color(0.10, 0.09, 0.06)

func _bit(size: Vector3, at: Vector3, col: Color) -> MeshInstance3D:
	var key := "box%s" % str(size)
	if not _meshes.has(key):
		var bm := BoxMesh.new()
		bm.size = size
		_meshes[key] = bm
	return _put(_meshes[key], at, col)

# ------------------------------------------------------------------ shapes
# Rounded parts rather than boxes: a limb is a capsule, a head is a ball, a
# helmet is a dome. Every one of them is a shared resource, keyed on its size
# and its colour, so a squad of two dozen men makes each mesh and each
# material once -- the box figure built a fresh material for every part of
# every man.
static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}

static func _mat(col: Color) -> StandardMaterial3D:
	var k := col.to_html()
	if not _mats.has(k):
		var m := MeshKit.mat(col, 0.85, 0.0)
		# Whatever of him comes right up to the lens thins out instead of
		# filling it: looking down in first person the shoulders and the top of
		# the chest were twenty centimetres off the eye, and the view was the
		# inside of a sleeve. Further off he is solid -- he is not hidden, and
		# nobody else is ever that close to him. Not the hands, which are on
		# the weapon under the eye and are meant to be seen.
		if col != GLOVE:
			m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			m.distance_fade_min_distance = 0.22
			m.distance_fade_max_distance = 0.48
		_mats[k] = m
	return _mats[k]

func _put(m: Mesh, at: Vector3, col: Color, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Bit"
	mi.mesh = m
	if _skin_on and col == _skin_col:
		mi.material_override = Flesh.skin(col, _dead)
	else:
		mi.material_override = _mat(col)
	mi.position = at
	mi.rotation = rot
	mi.scale = scl
	return mi

## Bare skin is drawn with `Flesh.skin` rather than a flat colour: whatever
## is put on him in `_skin_col` while `_skin_on`.
var _skin_col := Color(0, 0, 0, 0)
var _skin_on := false
var _dead := 0.0
## What hangs off him and swings (`Flesh.cloth` with a hang): given his lag.
var _hangs: Array = []
## His sculpted body with his clothes on it: a skirt on it swings too.
var _body_mi: MeshInstance3D = null
var _lag := Vector3.ZERO
var _lag_v := Vector3.ZERO
var _last_v := Vector3.ZERO

const GOLD := Color(0.83, 0.66, 0.28)
const SILVER := Color(0.78, 0.78, 0.80)
const DARK_METAL := Color(0.18, 0.19, 0.21)
const CHROME := Color(0.70, 0.72, 0.75)
const WOOD := Color(0.42, 0.28, 0.16)
const LEATHER := Color(0.22, 0.14, 0.09)

## Clothes: `mi` drawn as cloth of `kind` (`Flesh.cloth`).
func _wear(mi: MeshInstance3D, col: Color, kind := "cotton", hang := 0.0, top := 0.0, length := 0.3) -> MeshInstance3D:
	mi.material_override = Flesh.cloth(col, kind, hang, top, length)
	if hang > 0.0:
		_hangs.append(mi)
	return mi

## A ring round something: `r` its radius, `t` how thick, lying in XZ.
func _hoop(r: float, t: float, at: Vector3, col: Color, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var key := "hoop%.4f_%.4f" % [r, t]
	if not _meshes.has(key):
		var tm := TorusMesh.new()
		tm.inner_radius = r - t
		tm.outer_radius = r + t
		tm.rings = 16
		tm.ring_segments = 6
		_meshes[key] = tm
	return _put(_meshes[key], at, col, scl, rot)

## A tube `length` long, `r0` across at the top and `r1` at the bottom,
## open at both ends: a skirt, a cuff.
func _tube(r0: float, r1: float, length: float, at: Vector3, col: Color, scl := Vector3.ONE) -> MeshInstance3D:
	var key := "tube%.3f_%.3f_%.3f" % [r0, r1, length]
	if not _meshes.has(key):
		var cm := CylinderMesh.new()
		cm.top_radius = r0
		cm.bottom_radius = r1
		cm.height = length
		cm.radial_segments = 20
		cm.rings = 4
		cm.cap_top = false
		cm.cap_bottom = false
		_meshes[key] = cm
	return _put(_meshes[key], at, col, scl)

## Swing what hangs off him with how he moves: it lags behind when he
## speeds up and swings out past him when he stops. Only near the camera:
## nobody further off can see it, and further off the shader holds it still.
func _cloth_step(delta: float) -> void:
	if _hangs.is_empty() or delta <= 0.0 or not is_inside_tree():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > 900.0:
		return
	var acc: Vector3 = (_vel_s - _last_v) / delta
	_last_v = _vel_s
	# a damped spring: pulled back to hanging, pushed by his acceleration
	var want: Vector3 = (-acc * 0.012).limit_length(0.08)
	_lag_v += ((want - _lag) * 60.0 - _lag_v * 9.0) * delta
	_lag = (_lag + _lag_v * delta).limit_length(0.12)
	# into each piece's own frame: its parent turns with him
	for n in _hangs:
		var mi := n as MeshInstance3D
		if is_instance_valid(mi) and mi.is_inside_tree() and mi.visible:
			mi.set_instance_shader_parameter("lag", mi.global_basis.inverse() * _lag)
	if is_instance_valid(_body_mi) and _body_mi.is_visible_in_tree():
		_body_mi.set_instance_shader_parameter("lag", _body_mi.global_basis.inverse() * _lag)

## The face and the head: skull, eyes, brows, ears, a beard, earrings and
## glasses; then hair and a hat unless `hair_on` is false (under a helmet).
func _dress_face(l: Dictionary, hair_on := true) -> void:
	var skin: Color = l["skin"]
	var f: Dictionary = Look.face(l)
	var dead: bool = _dead > 0.0
	f["gape"] = dead
	# (his own is the sculpted one, near)
	var own: bool = not BodySculpt.available()
	if not own:
		f = Anatomy.stock(f)
	head.add_child(_hp(_face(Anatomy.head(f), skin)))
	if dead:
		_eyes(head, Color(0.55, 0.58, 0.48), skin, Color(0.78, 0.80, 0.70))
	else:
		_eyes(head, l["eyes"], skin)
	var hc: Color = l["hair_col"]
	head.add_child(_hp(_wear(_put(Anatomy.brows(float(l["brow_thick"]) if own else 1.0, f), Vector3.ZERO, hc), hc, "hair")))
	# ears, as big as they are
	var ek: float = float(l["ears"])
	for ex in [-0.079, 0.079]:
		head.add_child(_hp(_ball(0.021 * ek, Vector3(ex, 0.10, 0.008), skin, Vector3(0.38, 1.3, 0.8))))
	var beard: String = l["beard"]
	if beard != "none":
		# stubble is skin seen through short hair
		var bc: Color = hc.lerp(skin, 0.45) if beard == "stubble" else hc
		head.add_child(_hp(_wear(_put(Anatomy.beard(beard, f), Vector3.ZERO, bc), bc, "hair")))
	if bool(l["earrings"]):
		for ex in [-0.080, 0.080]:
			head.add_child(_hoop(0.0075, 0.0012, Vector3(ex, 0.068, 0.010), GOLD, Vector3(0, 0, PI * 0.5)))
	if bool(l["glasses"]):
		for ex in [-0.031, 0.031]:
			head.add_child(_hoop(0.017, 0.0013, Vector3(ex, 0.107, -0.099), DARK_METAL, Vector3(PI * 0.5, 0, 0),
				Vector3(1.0, 1.0, 0.8)))
		head.add_child(_bit(Vector3(0.026, 0.003, 0.003), Vector3(0, 0.110, -0.100), DARK_METAL))
		for ex in [-0.074, 0.074]:
			head.add_child(_bit(Vector3(0.003, 0.003, 0.10), Vector3(ex, 0.110, -0.052), DARK_METAL))
	if not hair_on:
		return
	var style: String = l["hair_style"]
	if style != "bald":
		var falls: bool = style in ["long", "bob"]
		head.add_child(_hp(_wear(_put(Anatomy.hair(style, f), Vector3.ZERO, hc), hc, "hair",
			0.8 if falls else 0.0, 0.06, 0.22)))
		if style == "ponytail":
			head.add_child(_wear(_cap(0.022, 0.22, Vector3(0, 0.03, 0.112), hc), hc, "hair", 1.0, 0.11, 0.22))
			head.add_child(_hoop(0.020, 0.004, Vector3(0, 0.125, 0.106), Color(0.6, 0.1, 0.2)))
		elif style == "bun":
			head.add_child(_wear(_ball(0.036, Vector3(0, 0.175, 0.085), hc), hc, "hair"))
	var hat_col: Color = l["hat_col"]
	match String(l["hat"]):
		"cap":
			head.add_child(_wear(_ball(0.095, Vector3(0, 0.135, 0.004), hat_col, Vector3(0.88, 0.85, 1.05), true), hat_col))
			head.add_child(_wear(_bit(Vector3(0.14, 0.008, 0.085), Vector3(0, 0.138, -0.125), hat_col), hat_col))
		"beanie":
			head.add_child(_wear(_ball(0.097, Vector3(0, 0.125, 0.004), hat_col, Vector3(0.88, 1.05, 1.05), true), hat_col, "wool"))
			head.add_child(_wear(_hoop(0.088, 0.010, Vector3(0, 0.150, 0.004), hat_col, Vector3(0.25, 0, 0),
				Vector3(0.95, 1.0, 1.14)), hat_col, "wool"))
		"helmet":
			head.add_child(_ball(0.125, Vector3(0, 0.135, 0.008), hat_col, Vector3(0.95, 0.95, 1.06), true))

## Whether `n` is a forearm he has lost.
func _gone(n: Node3D) -> bool:
	return (n == fore_l and lost.has("fore_l")) or (n == fore_r and lost.has("fore_r"))

## The round of the shoulder: the deltoid over the top of the arm, reaching
## in over the end of the collarbone so the arm grows out of the trunk
## instead of hanging off the side of it.
func _deltoid(s: float, col: Color, k: float, mus: float, fat: float) -> MeshInstance3D:
	var r: float = 0.056 * k * (1.0 + (mus - 0.4) * 0.35 + (fat - 0.3) * 0.15)
	var mi := _ball(r, Vector3(-s * 0.022, -0.012, 0.004), col, Vector3(1.25, 0.95, 1.05))
	mi.set_meta("body", true)
	return mi

## Something he wears the sculpted clothes stand in for, near (`BodySculpt`).
func _garment(mi: MeshInstance3D) -> MeshInstance3D:
	mi.set_meta("garment", true)
	return mi

## A part of his head the sculpted head stands in for, near (`BodySculpt`).
func _hp(mi: MeshInstance3D) -> MeshInstance3D:
	mi.set_meta("headpart", true)
	return mi

## A forearm of metal: a cup over the stump at the elbow, two struts and a
## piston down to a wrist joint.
func _mech_fore(fo: Node3D) -> void:
	fo.add_child(_cap(0.042, 0.09, Vector3(0, -0.04, 0), DARK_METAL))
	for x in [-0.019, 0.019]:
		fo.add_child(_cap(0.0075, 0.24, Vector3(x, -0.16, 0.004), METAL))
	fo.add_child(_cap(0.013, 0.15, Vector3(0, -0.14, -0.014), CHROME))
	fo.add_child(_cap(0.004, 0.20, Vector3(0.006, -0.16, 0.018), Color(0.6, 0.15, 0.1)))
	fo.add_child(_ball(0.022, Vector3(0, -0.27, 0), DARK_METAL))

## Below the knee, what he walks on instead of a leg: a wooden peg, or a
## metal pylon in a socket (the shoe goes on its foot). The trouser leg is
## cut off over the socket.
func _false_leg(kn: Node3D, kind: String, cover: Color) -> void:
	kn.add_child(_cap(0.056, 0.13, Vector3(0, -0.06, 0), cover))
	match kind:
		"peg":
			kn.add_child(_tube(0.034, 0.020, 0.30, Vector3(0, -0.28, 0), WOOD))
			kn.add_child(_ball(0.022, Vector3(0, -0.43, 0), DARK_METAL))
		"metal":
			kn.add_child(_cap(0.046, 0.11, Vector3(0, -0.12, 0), DARK_METAL))
			kn.add_child(_cap(0.012, 0.28, Vector3(0, -0.29, 0), CHROME))
			kn.add_child(_ball(0.020, Vector3(0, -0.42, 0), DARK_METAL))

## A part of him from `Anatomy`, in its joint's frame. Tagged as body: it
## goes into his skinned mesh when he is near (`BodySkin`).
func _body(m: Mesh, col: Color, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := _put(m, at, col)
	mi.set_meta("body", true)
	return mi

# ------------------------------------------------------------- skinned body
## Near enough to the camera to be drawn as one skinned body (`BodySkin`)
## rather than as his parts; built when he first comes this near, a few a
## frame across everybody, and dropped when he goes back out past it.
const SKIN_NEAR := 28.0
## How many may be built in one frame, between all the men there are.
const SKIN_BUILDS := 1
static var _skin_frame := -1
static var _skin_built_n := 0
## Off for the lot of them (a test, or a slow machine).
static var skinning := true
var _skel: Skeleton3D = null
var _skin_joints: Array = []
var _skin_parts: Array = []
var _skinned := false
var _skin_wait := 0
## The joint balls (elbows, knees), hidden while the skin is drawn: the
## skin bends there itself.
var _jballs: Array = []

# ------------------------------------------------------------- from far off
## Past `SKIN_NEAR` he is one mesh fast to his joints (`FarMan`), and all this is
## put out of sight. Who else looks just like it, or "" if nobody does: it is
## theirs as well.
var far_key := ""
## How far past it he has to go: walking along the line he is one or the other.
const FAR_AFTER := 1.5
var _far: FarMan = null
var _far_on := false
## How often his joints have been moved (`_rot`), and when the far one of him last
## followed them.
var _moves := 0
var _far_moves := -1

func _set_far(on: bool) -> void:
	if on:
		if _far == null:
			_far = FarMan.of(self)
		on = _far.ready()
	if on != _far_on:
		_far_on = on
		hips.visible = not on
		if is_instance_valid(weapon_mount):
			weapon_mount.visible = not on
		_far.show(self, on)
	elif on:
		_far.pose(self)

## Whoever he belongs to is gone at the end of this tick: the body he leaves may have
## what hangs on him (`Ragdoll.dress_as`), which is otherwise copied, thirty things to a
## man, and the thirty they were copied from thrown away.
var leaving := false

## The far one of him, for the body he leaves (`Ragdoll.dress_as`).
func give_far() -> FarMan:
	var f := _far
	_far = null
	_far_on = false
	return f

func _process(_delta: float) -> void:
	_skin_tick()
	if _far_on and _far_moves != _moves:
		_far_moves = _moves
		_far.pose(self)

## What he looks like (`Look`), kept for his sculpted body (`BodySculpt`).
var civilian_look: Dictionary = {}
## His sculpted body, as far as it has got; whoever he falls as goes on with it
## (`Ragdoll`).
var _sitting: Sitting = null
## Bodies sculpted, all told (for the tests).
static var sculpts_done := 0
const SCULPT_AT_ONCE := 4

## Whether some of him is being sculpted now.
func sculpting() -> bool:
	return _sitting != null and _sitting.busy()

## A step toward his sculpted body: sent for, or put on him when it is done.
func _sculpt_step() -> void:
	if not sculpting():
		if Errand.under_way(&"body") >= SCULPT_AT_ONCE:
			return
		_resculpt = false
		if _sitting == null:
			_sitting = Sitting.of(self)
		# his hands sculpted only near enough to see the fingers; until then
		# his jointed hands are drawn
		_sitting.begin(BodySculpt.hand_jobs(self, civilian_look, _sitting.rest)
			if _hands_near_cam() and not _hands_sculpted else [])
		return
	var made: Array = _sitting.take()
	if made.is_empty():
		return
	sculpts_done += 1
	# something it stands in for that it did not before: all of that is shown while
	# it is asked what there is, and then as he is shown now
	var was_skinned: bool = _skinned
	if made[Sitting.HANDS] != null:
		_set_skinned(false)
	if _skel == null:
		if made[Sitting.BODY] == null:
			_skel = Skeleton3D.new()
			add_child(_skel)
			return
		_skel = BodySculpt.skeleton(self, _sitting.rest)
		_skel.visible = false
		add_child(_skel)
		_skin_joints = []
		for b in BodySculpt.all_bones(self):
			_skin_joints.append(b[1])
		_stand_in()
	if made[Sitting.BODY] != null:
		# a skirt on it swings with what hangs off him (`_cloth_step`)
		_body_mi = BodySculpt.hang(_skel, Sitting.NAMES[Sitting.BODY], made[Sitting.BODY])
	if made[Sitting.HANDS] != null:
		BodySculpt.hang(_skel, Sitting.NAMES[Sitting.HANDS], made[Sitting.HANDS])
		_hands_sculpted = true
		# the hands' parts: the palm, the fingers, the mitt
		for h: Dictionary in [_hand_l, _hand_r]:
			if not h.is_empty():
				_jballs.append_array((h["wrist"] as Node).find_children("*", "MeshInstance3D", true, false))
	# the head: the face, the hair, the beard and the strands, on the head joint
	if made[Sitting.FACE] != null and is_instance_valid(head):
		for i in range(Sitting.FACE, Sitting.ALL):
			var mi: MeshInstance3D = head.get_node_or_null(String(Sitting.NAMES[i]))
			if mi == null and made[i] != null:
				mi = MeshInstance3D.new()
				mi.name = Sitting.NAMES[i]
				mi.visible = _skinned
				if i == Sitting.STRANDS:
					# their own material, near only
					mi.material_override = HairStrands.material()
					mi.visibility_range_end = HairStrands.FAR
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				head.add_child(mi)
				_head_sculpt.append(mi)
				_head_meshes.append(mi)
				# (not in front of whoever is looking out of it until he is next seen to)
				_eyes_told = false
				if looked_out_of:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if mi != null:
				mi.mesh = made[i]
	_set_skinned(was_skinned)

## What his sculpted body stands in for: every part of his body, and the joint
## balls.
func _stand_in() -> void:
	_skin_parts = []
	_jballs = []
	var pl: Array = BodySkin.plan(self)
	if not pl.is_empty():
		for p in pl[2]:
			_skin_parts.append(p[0])
	for j in [fore_l, fore_r, shin_l, shin_r, arm_l, arm_r]:
		if is_instance_valid(j):
			for c in (j as Node3D).get_children():
				var mi := c as MeshInstance3D
				if mi != null and mi.mesh is SphereMesh and (mi.position.length() < 0.001 or mi.has_meta("body")):
					_jballs.append(mi)
	# and the neck, which goes with his head in first person; and what the
	# clothes now are (the tie, the belt)
	if is_instance_valid(torso):
		for c in torso.get_children():
			if c is MeshInstance3D and c.has_meta("body") and not _skin_parts.has(c):
				_skin_parts.append(c)
	for c in find_children("*", "MeshInstance3D", true, false):
		if c.has_meta("garment") and not _skin_parts.has(c):
			_skin_parts.append(c)

## His skinned body, being worked out a part at a time (`BodySkin.plan`).
var _skin_plan: Array = []

func _skin_tick() -> void:
	if not _gore_pending.is_empty() or _gore_open:
		_gore_apply()
	_skin_wait -= 1
	if _skin_wait <= 0 or not _skin_plan.is_empty() or FarModel.racked_up() or (_sitting != null and _sitting.done()):
		_skin_wait = 12 + (get_instance_id() % 7)
		var shown: bool = skinning and is_visible_in_tree() and is_instance_valid(hips)
		var off: float = _looks_now() if shown else INF
		var want: bool = shown and off < SKIN_NEAR
		# a body being sculpted is collected when it is done, near or not, so
		# it does not hold its place in the queue
		if sculpting():
			_sculpt_step()
		elif want and civilian_look.size() > 0 and BodySculpt.available():
			if _skel == null or _resculpt or _hands_due():
				_sculpt_step()
		elif want and _skel == null:
			_build_skin()
		elif not want:
			_skin_plan = []
		_set_skinned(want and _skel != null)
		if shown and not FarMan.off and get_viewport() == get_tree().root:
			_set_far(off > SKIN_NEAR + (0.0 if _far_on else FAR_AFTER))
	if _skinned and is_instance_valid(_skel):
		BodySkin.pose(self, _skel, _skin_joints)

## Near enough to see his fingers: his hands are sculpted from here in.
const HAND_NEAR := 6.0

## Come close enough for his hands to be sculpted too, and they are not yet.
func _hands_due() -> bool:
	return not _hands_sculpted and _skel.get_child_count() > 0 and not (_hand_l.is_empty() and _hand_r.is_empty()) \
		and _hands_near_cam()

func _hands_near_cam() -> bool:
	if not near_fade:
		return true          # on a stage: as close as anyone likes
	var vp := get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return false
	return _looks_off(cam) < HAND_NEAR

func _skin_near() -> bool:
	return _looks_now() < SKIN_NEAR

## How far off he looks from wherever he is being looked at from now.
func _looks_now() -> float:
	var vp := get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	return _looks_off(cam) if cam != null else INF

## How far off he looks, in metres at a plain view of seventy degrees: as near
## as the closest of the views he might be in has him. Through a rifle's scope
## or a sensor's screen that is the picture in it, not the view round it --
## asked of the view alone, a man on the scope was drawn as he is across a
## field, and the same man through binoculars as he is across a room.
func _looks_off(cam: Camera3D) -> float:
	return looks_off(self, global_position, cam)

static func looks_off(n: Node, at: Vector3, cam: Camera3D) -> float:
	var d: float = cam.global_position.distance_to(at) * maxf(cam.fov / 70.0, 0.1)
	if n.get_viewport() != n.get_tree().root:
		return d             # on a stage of his own
	return minf(d, Effects.zoomed_off(at))

## A step toward his skinned body: one part worked out a frame, between
## everybody (`SKIN_BUILDS`), and the body put together once all of them
## are -- which, for parts somebody else already has, is at once.
func _build_skin() -> void:
	if _skin_plan.is_empty():
		_skin_plan = BodySkin.plan(self)
		if _skin_plan.is_empty() or (_skin_plan[2] as Array).is_empty():
			_skin_plan = []
			_skel = Skeleton3D.new()     # nothing to skin: an empty one, so it is not asked again
			add_child(_skel)
			return
	var todo: Array = BodySkin.missing(_skin_plan)
	if not todo.is_empty():
		var f: int = Engine.get_process_frames()
		if f != _skin_frame:
			_skin_frame = f
			_skin_built_n = 0
		if _skin_built_n >= SKIN_BUILDS:
			return
		_skin_built_n += 1
		BodySkin.prepare(todo[0])
		if todo.size() > 1:
			return
	var made: Array = BodySkin.build(self, _skin_plan)
	_skin_plan = []
	if made.is_empty():
		_skel = Skeleton3D.new()
		add_child(_skel)
		return
	_skel = made[0]
	_skin_joints = made[2]
	_skin_parts = made[3]
	add_child(_skel)
	for j in [fore_l, fore_r, shin_l, shin_r]:
		if is_instance_valid(j):
			for c in (j as Node3D).get_children():
				var mi := c as MeshInstance3D
				if mi != null and mi.mesh is SphereMesh and mi.position.length() < 0.001:
					_jballs.append(mi)

## Flesh taken out of him (`Wounds`): [bone, centre and direction in the
## bone's joint's frame, radius, depth]. Carved into his sculpted body.
var holes: Array = []
## The marks on him (`Wounds.mark`), oldest first.
var marks: Array = []
## What is in him to be seen where he is open (`Insides.give`), by its key ("arm-1").
var insides := {}
## Sculpted again (his holes changed) as soon as it can be.
var _resculpt := false

## Opened up (`Wounds`): his insides put in, to be seen through it.
func open_up() -> void:
	Insides.give(self)

## What rounds did inside him, by joint (`Insides.damage`).
var inner_damage := {}

## His insides at joint `key` drawn again, for what has been done to them.
func refresh_insides(key: String) -> void:
	Insides.redraw(insides.get(key), inner_damage.get(key, []))

func resculpt() -> void:
	_resculpt = true
	_skin_wait = 0

## Thinned out right up at the lens (first person); not on a stage.
var near_fade := true
## Whether his hands are part of the sculpted body.
var _hands_sculpted := false
## The sculpted head's meshes (`_sculpt_step`).
var _head_sculpt: Array = []

func _set_skinned(on: bool) -> void:
	if on == _skinned:
		return
	_skinned = on
	if is_instance_valid(_skel):
		_skel.visible = on
	for n in _skin_parts + _jballs:
		if is_instance_valid(n):
			(n as Node3D).visible = not on
	# the mitt only for a hand drawn far off, whichever way it is drawn
	for hd in [_hand_l, _hand_r]:
		var h: Dictionary = hd
		if not h.is_empty() and is_instance_valid(h.get("mitt")):
			(h["mitt"] as Node3D).visible = not bool(h["live"]) and not (on and _hands_sculpted)
	if not _head_sculpt.is_empty() and is_instance_valid(head):
		for c in head.get_children():
			if c.has_meta("headpart"):
				(c as Node3D).visible = not on
		for n in _head_sculpt:
			if is_instance_valid(n):
				(n as Node3D).visible = on
		for c in head.get_children():
			if c.has_meta("eye_z"):
				(c as Node3D).position.z = float(c.get_meta("eye_z")) + (0.006 if on else 0.0)

## The skinned body gone (a limb off, his look changed): built again, from
## what he has now, the next time he is near.
func drop_skin() -> void:
	_set_skinned(false)
	if _far != null:
		_set_far(false)
		_far.leave()
		_far = null
		far_key = ""
	_sitting = null
	if is_instance_valid(_skel):
		_skel.queue_free()
	_skel = null
	_hands_sculpted = false
	for n in _head_sculpt:
		if is_instance_valid(n):
			_head_meshes.erase(n)
			(n as Node).queue_free()
	_head_sculpt = []
	_skin_plan = []
	_skin_joints = []
	_skin_parts = []
	_jballs = []

## The head from `Anatomy`: its own material, coloured per vertex over the skin.
func _face(m: Mesh, skin: Color) -> MeshInstance3D:
	var mi := _put(m, Vector3.ZERO, skin)
	mi.material_override = Flesh.skin(skin, _dead)
	return mi

## Eyes in their sockets: whites, and the iris looking out of them.
func _eyes(parent: Node3D, iris: Color, skin: Color, white := Color(0.92, 0.90, 0.86)) -> void:
	for ex in [-0.031, 0.031]:
		var wb := _ball(0.0115, Vector3(ex, 0.107, -0.079), white)
		var ib := _ball(0.0056, Vector3(ex, 0.107, -0.0895), iris, Vector3(1.0, 1.0, 0.45))
		# set back into the sculpted head's sockets when it is shown
		wb.set_meta("eye_z", wb.position.z)
		ib.set_meta("eye_z", ib.position.z)
		parent.add_child(wb)
		parent.add_child(ib)
		# the upper lid over the top of it (the sculpted head has its own)
		parent.add_child(_hp(_ball(0.0128, Vector3(ex, 0.1115, -0.0795), skin.darkened(0.06),
			Vector3(1.1, 0.62, 1.04))))

## A capsule `len` long end to end, standing up its own Y.
func _cap(r: float, length: float, at: Vector3, col: Color, scl := Vector3.ONE,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var key := "cap%.3f_%.3f" % [r, length]
	if not _meshes.has(key):
		var cm := CapsuleMesh.new()
		cm.radius = r
		cm.height = maxf(length, r * 2.0 + 0.001)
		cm.radial_segments = 10
		cm.rings = 2
		_meshes[key] = cm
	return _put(_meshes[key], at, col, scl, rot)

func _ball(r: float, at: Vector3, col: Color, scl := Vector3.ONE, dome := false) -> MeshInstance3D:
	var key := "ball%.3f_%s" % [r, str(dome)]
	if not _meshes.has(key):
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * (1.0 if dome else 2.0)
		sm.is_hemisphere = dome
		sm.radial_segments = 14
		sm.rings = 6 if dome else 8
		_meshes[key] = sm
	return _put(_meshes[key], at, col, scl)

# -------------------------------------------------------------------- kit
# Pouches, grenades, a radio and a face. Each is one mesh coloured per
# vertex and shared by every man, so the detail is three draws a figure,
# not thirty.
static var _kit: Dictionary = {}
static var _kit_mat: StandardMaterial3D = null

func _kit_mi(part: String) -> MeshInstance3D:
	if not _kit.has(part):
		_kit[part] = _build_kit(part)
	if _kit_mat == null:
		_kit_mat = MeshKit.mat(Color.WHITE, 0.85, 0.0)
		_kit_mat.vertex_color_use_as_albedo = true
		_kit_mat.vertex_color_is_srgb = true
		_kit_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		_kit_mat.distance_fade_min_distance = 0.22
		_kit_mat.distance_fade_max_distance = 0.48
	var mi := MeshInstance3D.new()
	mi.name = "Kit"
	mi.mesh = _kit[part]
	mi.material_override = _kit_mat
	return mi

const POUCH := Color(0.25, 0.26, 0.21)
const FRAG := Color(0.24, 0.28, 0.17)
const SMOKE := Color(0.36, 0.38, 0.33)
const METAL := Color(0.45, 0.46, 0.47)

static func _build_kit(part: String) -> ArrayMesh:
	var st := MeshKit.begin()
	match part:
		"chest":
			# three magazine pouches across the front, flaps over them
			for x in [-0.085, 0.0, 0.085]:
				st.set_color(POUCH)
				MeshKit.box(st, Vector3(0.075, 0.10, 0.05), Vector3(x, 0.17, -0.172))
				st.set_color(HARNESS)
				MeshKit.box(st, Vector3(0.08, 0.022, 0.056), Vector3(x, 0.224, -0.172))
			# two frags high on the right, a smoke on the left
			for y in [0.30, 0.37]:
				st.set_color(FRAG)
				MeshKit.rod(st, Vector3(0.15, y - 0.032, -0.15), Vector3(0.15, y + 0.032, -0.15),
					0.027, 0.027, 8)
				st.set_color(METAL)
				MeshKit.box(st, Vector3(0.010, 0.05, 0.010), Vector3(0.178, y, -0.15))
			st.set_color(SMOKE)
			MeshKit.rod(st, Vector3(-0.155, 0.27, -0.145), Vector3(-0.155, 0.37, -0.145), 0.024, 0.024, 8)
			# a radio on the back of the left shoulder, and its whip
			st.set_color(POUCH)
			MeshKit.box(st, Vector3(0.07, 0.13, 0.08), Vector3(-0.13, 0.30, 0.15))
			st.set_color(HARNESS)
			MeshKit.rod(st, Vector3(-0.13, 0.36, 0.16), Vector3(-0.15, 0.64, 0.19), 0.004, 0.003, 4)
			# shoulder straps of the carrier
			for x in [-0.12, 0.12]:
				MeshKit.box(st, Vector3(0.05, 0.03, 0.26), Vector3(x, 0.46, 0.0))
		"belt":
			st.set_color(HARNESS)
			MeshKit.box(st, Vector3(0.35, 0.045, 0.20), Vector3(0.0, 0.10, 0.0))
			st.set_color(POUCH)
			# dump pouch on the right hip, a first aid kit at the back,
			# a pistol magazine pair on the left
			MeshKit.box(st, Vector3(0.08, 0.12, 0.09), Vector3(0.20, 0.04, 0.05))
			MeshKit.box(st, Vector3(0.15, 0.08, 0.06), Vector3(0.0, 0.08, 0.13))
			MeshKit.box(st, Vector3(0.06, 0.08, 0.05), Vector3(-0.20, 0.07, -0.04))
		"face":
			# the face itself is `Anatomy.head`: the chin strap down to the jaw
			st.set_color(HARNESS)
			for x in [-1.0, 1.0]:
				MeshKit.rod(st, Vector3(x * 0.104, 0.15, -0.01), Vector3(x * 0.05, 0.02, -0.07),
					0.005, 0.005, 4)
			# the night sight mount on the front of the helmet
			st.set_color(Color(0.10, 0.10, 0.11))
			MeshKit.box(st, Vector3(0.045, 0.035, 0.022), Vector3(0.0, 0.205, -0.135))
	return MeshKit.finish_kept(st)

func _joint(parent: Node3D, at: Vector3, nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = at
	parent.add_child(n)
	return n

## How tall he is drawn against the rig's own measurements: see `build`.
const STATURE := 0.94
const SKIN := Color(0.72, 0.58, 0.48)
const GLOVE := Color(0.20, 0.20, 0.22)
const BOOT := Color(0.12, 0.12, 0.13)

## `suit` and `helmet` are what he is wearing; `patch` is a flash on each
## shoulder, which is how you tell whose side a man is on across a street.
func build(suit := SUIT, helmet := HELMET, patch := Color(0, 0, 0, 0), look := {}) -> void:
	# his own face and build under the uniform (`Look`): the player's from the
	# character screen, anybody else's rolled
	var l: Dictionary = Look.full(look if not look.is_empty() else Look.random(randi()))
	var female: bool = bool(l["female"])
	_skin_col = l["skin"]
	_skin_on = true
	# sculpted near (`BodySculpt`) in his uniform, his hair under the helmet
	civilian_look = l.duplicate()
	civilian_look.merge({"top": "uniform", "top_col": suit, "jacket_col": suit, "bottom": "uniform",
		"bottom_col": suit.darkened(0.05), "shoes": "boots", "shoe_col": BOOT, "hair_style": "bald", "hunch": 0.0,
		"helmet": true}, true)
	# The rig is drawn at 1.91 m to the top of the helmet, eyes at 1.73; a
	# man is nearer 1.80 and 1.65, and everything he stood beside -- a door,
	# a hold, an aeroplane -- looked a size too small. Scaled as a whole so
	# every limb, reach and pose keeps its proportions.
	# men are not all one size: an inch or two either way, leaner or heavier
	scale = Vector3.ONE * STATURE * clampf(float(l["height"]), 0.9, 1.08)
	# soldiering keeps the worst of the fat off
	var fat: float = minf(float(l["fat"]), 0.7)
	var mus: float = maxf(float(l["mus"]), 0.3)
	hips = _joint(self, Vector3(0, 0.92, 0), "Hips")
	# the shapes of a man (`Anatomy`), the uniform a little loose over them
	var cut := func(part: String) -> MeshInstance3D:
		return _body(Anatomy.part(part, 1.0, female, Anatomy.UNIFORM[part], fat, mus), suit)
	hips.add_child(cut.call("pelvis"))

	torso = _joint(hips, Vector3(0, 0.12, 0), "Torso")
	# chest and belly as one rounded trunk, broader than it is deep
	# Its top at the shoulder line, not a hand above it: the trunk came up to
	# the chin, and in first person it was the first thing under the eye --
	# ten centimetres off, filling the view whenever he looked down.
	torso.add_child(cut.call("torso"))
	# plate carrier over it, and the strap down the back
	torso.add_child(_cap(0.20, 0.30, Vector3(0, 0.27, 0), HARNESS, Vector3(1.06, 1.0, 0.74)))
	torso.add_child(_bit(Vector3(0.12, 0.30, 0.05), Vector3(0, 0.30, 0.135), HARNESS))
	# the neck, so the head is not sitting straight on the shoulders
	var neck := _body(Anatomy.part("neck", 0.95 if female else 1.0, false, 0.0, fat, mus), _skin_col, Vector3(0, 0.48, 0))
	torso.add_child(neck)

	head = _joint(torso, Vector3(0, 0.56, 0), "Head")
	_dress_face(l, false)
	head.add_child(_ball(0.138, Vector3(0, 0.135, 0.008), helmet, Vector3(1.0, 0.95, 1.06), true))
	head.add_child(_cap(0.032, 0.21, Vector3(0, 0.12, -0.098), VISOR, Vector3(1.0, 1.0, 0.7),
		Vector3(0, 0, PI * 0.5)))
	head.add_child(_cap(0.04, 0.10, Vector3(-0.125, 0.07, -0.02), Color(0.2, 0.2, 0.2)))
	# a face under the visor, ears, a chin strap and a night sight mount
	head.add_child(_kit_mi("face"))
	_head_meshes = head.get_children()
	# the neck goes with the head: in first person the eye is just above it
	_head_meshes.append(neck)
	# what he carries: magazines, grenades and a radio on the plate carrier,
	# a belt with its pouches round the hips
	torso.add_child(_kit_mi("chest"))
	hips.add_child(_kit_mi("belt"))

	for s in [-1.0, 1.0]:
		var sh := _joint(torso, Vector3(s * 0.25, 0.44, 0), "Shoulder")
		sh.add_child(cut.call("upper_arm"))
		sh.add_child(_deltoid(s, suit, 1.0, mus, fat))
		if patch.a > 0.0:
			# a material of its own: the ones for everything else are not lit up
			var pm := MeshInstance3D.new()
			pm.mesh = MeshKit.once(&"patch", func() -> Mesh:
				var pbm := BoxMesh.new()
				pbm.size = Vector3(0.03, 0.10, 0.09)
				return pbm)
			pm.material_override = MeshKit.once(StringName("patch " + patch.to_html()), func() -> Material:
				var lit := MeshKit.mat(patch, 0.85, 0.0)
				lit.emission_enabled = true
				lit.emission = patch
				lit.emission_energy_multiplier = 0.6
				return lit)
			pm.position = Vector3(s * 0.055, -0.09, 0)
			sh.add_child(pm)
		var fo := _joint(sh, Vector3(0, -0.30, 0), "Elbow")
		fo.add_child(_ball(0.042, Vector3.ZERO, suit))
		if l["arm_l" if s < 0 else "arm_r"] == "mech":
			# metal from the elbow, and a metal hand on it
			_mech_fore(fo)
			_hand_col = METAL
		else:
			fo.add_child(cut.call("forearm"))
		var hand := _build_hand(fo, s)
		_hand_col = GLOVE
		if s < 0:
			arm_l = sh
			fore_l = fo
			_hand_l = hand
		else:
			arm_r = sh
			fore_r = fo
			_hand_r = hand

	for s in [-1.0, 1.0]:
		var hp := _joint(hips, Vector3(s * 0.11, -0.04, 0), "Hip")
		hp.add_child(cut.call("thigh"))
		var kn := _joint(hp, Vector3(0, -0.44, 0), "Knee")
		kn.add_child(_ball(0.050, Vector3.ZERO, suit))
		var leg: String = l["leg_l" if s < 0 else "leg_r"]
		if leg == "leg":
			kn.add_child(cut.call("shin"))
		else:
			_false_leg(kn, leg, suit)
		# The boot hangs off an ankle of its own. Fixed to the shin it could
		# only ever point where the shin pointed, so a planted foot stood on
		# its toe whenever the knee was bent.
		var an := _joint(kn, Vector3(0, -0.44, 0), "Ankle")
		if leg != "peg":
			an.add_child(_body(Anatomy.part("shoe", 1.0, false, Anatomy.BOOTS), BOOT))
		if leg == "leg":
			an.add_child(_cap(0.062, 0.12, Vector3(0, 0.05, 0.0), BOOT))
		if s < 0:
			leg_l = hp
			shin_l = kn
			foot_l = an
		else:
			leg_r = hp
			shin_r = kn
			foot_r = an
	MeshKit.thin(self, INSIDE_HIM)
	# from across a street one face is as good as another, and so is one beard; and
	# men built within a finger's breadth of each other are built alike
	var bearded := ""
	if not String(l["beard"]) in ["none", "stubble"]:
		bearded = "fair" if (l["hair_col"] as Color).get_luminance() > 0.35 else "dark"
	far_key = "|".join([suit.to_html(), helmet.to_html(), patch.to_html(), str(female), str(snappedf(fat, 0.5)),
		str(snappedf(mus, 0.5)), bearded, String(l["arm_l"]), String(l["arm_r"]), String(l["leg_l"]), String(l["leg_r"])])

## The plate of the JUGGERNAUT's suit over the uniform he has on: straight after `build`, before
## anything has been made of how he looks.
const PLATE := Color(0.075, 0.08, 0.085)
func plate() -> void:
	# back and breast over the carrier, a collar up to the jaw, a skirt over the hips
	torso.add_child(_cap(0.215, 0.36, Vector3(0.0, 0.27, 0.0), PLATE, Vector3(1.14, 1.0, 0.86)))
	torso.add_child(_bit(Vector3(0.26, 0.24, 0.07), Vector3(0.0, 0.31, -0.165), PLATE.lightened(0.06)))
	torso.add_child(_cap(0.105, 0.24, Vector3(0.0, 0.485, 0.0), PLATE, Vector3(1.25, 1.0, 1.1), Vector3(0.0, 0.0, PI * 0.5)))
	hips.add_child(_cap(0.185, 0.36, Vector3(0.0, 0.0, 0.0), PLATE, Vector3(1.06, 1.0, 0.86), Vector3(0.0, 0.0, PI * 0.5)))
	for sh: Node3D in [arm_l, arm_r]:
		sh.add_child(_ball(0.100, Vector3(0.0, -0.035, 0.0), PLATE.lightened(0.04), Vector3(1.0, 1.35, 1.05)))
	for fo: Node3D in [fore_l, fore_r]:
		fo.add_child(_cap(0.056, 0.20, Vector3(0.0, -0.14, 0.0), PLATE))
	for hp: Node3D in [leg_l, leg_r]:
		hp.add_child(_cap(0.104, 0.34, Vector3(0.0, -0.21, -0.012), PLATE))
	for kn: Node3D in [shin_l, shin_r]:
		kn.add_child(_cap(0.076, 0.32, Vector3(0.0, -0.20, -0.012), PLATE))
		kn.add_child(_ball(0.074, Vector3(0.0, 0.0, -0.02), PLATE.lightened(0.04)))
	# the visor down over his face
	var shield := _ball(0.128, Vector3(0.0, 0.10, -0.028), PLATE.lightened(0.02), Vector3(0.94, 1.08, 0.96))
	head.add_child(shield)
	_head_meshes.append(shield)
	MeshKit.thin(self, INSIDE_HIM)
	far_key += "|plate"

## Under this across, a part of him is inside the shadow of the rest: the balls
## his limbs bend on, his ears, his hands at any distance they are drawn like this.
const INSIDE_HIM := 0.15

# ------------------------------------------------------------- the dead
## Drawn as one of the dead (`Zombie`): ordinary clothes on an ordinary body,
## no helmet, no plate carrier, no kit -- and what has happened to him since.
## The joints are the same as `build`'s, so the hits, the ragdoll and the
## animation all work on him unchanged.
##
## `look`: "shirt", "trousers", "skin", "hair" (alpha 0 for none), "shoes",
## "jacket" (alpha 0 for none), "short" sleeves, "bulk" (girth), "height",
## "lost" (any of "hand_l", "hand_r", "fore_l", "fore_r"), "wounds" (how
## many), "seed".
var civilian := false
## Which parts he no longer has: see `look["lost"]`.
var lost := {}
## How many wounds were drawn on him, for the harness.
var wound_count := 0
const BLOOD := Color(0.30, 0.03, 0.02)
const BLOOD_DRY := Color(0.20, 0.06, 0.04)
const BONE := Color(0.82, 0.78, 0.66)
const GUTS := Color(0.55, 0.22, 0.24)

## Dressed as `look` (`Look`): his build, his face and hair, what he is
## wearing and carrying, and what he has lost or had replaced. One of the
## dead ("dead" in the look) has grey skin, an open mouth, milky eyes -- and
## what happened to him: "lost" (any of "hand_l", "hand_r", "fore_l",
## "fore_r"), "wounds" (how many), "ribs", "guts", "torn_jaw", "rot".
func build_civilian(look: Dictionary) -> void:
	civilian = true
	var l: Dictionary = Look.full(look)
	civilian_look = l
	var rng := RandomNumberGenerator.new()
	rng.seed = int(l["seed"])
	var skin: Color = l["skin"]
	_dead = 1.0 if bool(l["dead"]) else 0.0
	_skin_col = skin
	_skin_on = true
	_hand_col = skin
	var female: bool = l["female"]
	var fat: float = float(l["fat"])
	var mus: float = float(l["mus"])
	var bulk: float = float(l["bulk"])
	var hunch: float = snappedf(float(l["hunch"]), 0.25)
	for k in look.get("lost", []):
		lost[String(k)] = true
	for sd in ["_l", "_r"]:
		match String(l["arm" + sd]):
			"stump":
				lost["fore" + sd] = true
			"no_hand":
				lost["hand" + sd] = true
	scale = Vector3.ONE * STATURE * float(l["height"])
	# what he is wearing
	var top: String = l["top"]
	var top_col: Color = l["top_col"]
	var coat: bool = top in ["jacket", "suit"]
	var coat_col: Color = l["jacket_col"]
	var bottom: String = l["bottom"]
	var bot_col: Color = l["bottom_col"]
	var bot_kind: String = "denim" if bottom == "jeans" else "cotton"
	var skirted: bool = bottom == "skirt" or top == "dress"
	if top == "dress":
		bot_col = top_col
		bot_kind = "cotton"
	var bare_legs: bool = skirted or bottom == "shorts"
	var sleeves: String = "none" if top in ["tank", "dress"] else ("short" if top == "tee" else "long")
	var outer: Color = coat_col if coat else top_col
	var top_kind: String = "wool" if top == "hoodie" else "cotton"
	# where his front is, at the waist and at the chest, for what goes on it
	var waist: Vector3 = Anatomy.size_at("torso", 0.0, bulk, female, fat, mus)
	var chest: Vector3 = Anatomy.size_at("torso", 0.30, bulk, female, fat, mus)
	var collar: Vector3 = Anatomy.size_at("torso", 0.45, bulk, female, fat, mus)

	hips = _joint(self, Vector3(0, 0.92, 0), "Hips")
	hips.add_child(_wear(_body(Anatomy.part("pelvis", bulk, female, 0.006, fat, mus), bot_col), bot_col, bot_kind))
	if skirted:
		# from the waist to the knee, swinging as he goes
		var flare: float = bulk * (1.0 + maxf(fat - 0.3, 0.0) * 0.3)
		# (drawn far off; up close the sculpted body wears a skirt of its own,
		# `BodySculpt.garment_jobs_of`, and this is hidden with it)
		hips.add_child(_garment(_wear(_tube(0.16, 0.26, 0.44, Vector3(0, -0.15, 0), bot_col, Vector3(flare, 1.0, flare * 0.85)),
			bot_col, "cotton", 0.9, 0.22, 0.44)))
	torso = _joint(hips, Vector3(0, 0.12, 0), "Torso")
	torso.add_child(_wear(_body(Anatomy.part("torso", bulk, female, 0.006, fat, mus), top_col), top_col, top_kind))
	if coat:
		# open down the front: the shirt shows between the sides of it
		torso.add_child(_wear(_body(Anatomy.part("torso", bulk, female, 0.018, fat, mus), coat_col), coat_col, "wool"))
		var deep: float = maxf(chest.y, waist.y)
		torso.add_child(_garment(_wear(_bit(Vector3(0.07 * bulk, 0.40, 0.02), Vector3(0, 0.24, -deep - 0.012), top_col), top_col)))
	if top == "hoodie":
		# the hood in a heap behind the neck, a pouch in front
		torso.add_child(_wear(_ball(0.11, Vector3(0, 0.47, collar.z * 0.9), top_col, Vector3(1.1, 0.55, 0.7)), top_col, "wool"))
		torso.add_child(_wear(_bit(Vector3(0.20, 0.09, 0.012), Vector3(0, 0.10, -waist.y - 0.006), top_col.darkened(0.12)),
			top_col.darkened(0.12), "wool"))
	if bool(l["tie"]):
		var tc: Color = l["tie_col"]
		torso.add_child(_garment(_bit(Vector3(0.032, 0.026, 0.02), Vector3(0, 0.455, -collar.y - 0.006), tc)))
		var tie := _wear(_bit(Vector3(0.040, 0.30, 0.006), Vector3(0, 0.29, -chest.y - 0.010), tc), tc, "silk", 0.6, 0.15, 0.30)
		tie.set_meta("garment", true)
		tie.rotation.x = clampf((chest.y - waist.y) * 1.5, -0.3, 0.3)
		torso.add_child(tie)
	if bool(l["belt"]):
		var bw: Vector3 = Vector3(waist.x + 0.010, 1.0, (waist.y + waist.z) * 0.5 + 0.010)
		torso.add_child(_garment(_tube(1.0, 1.0, 0.035, Vector3(0, -0.005, (waist.z - waist.y) * 0.5), LEATHER, bw)))
		torso.add_child(_garment(_bit(Vector3(0.042, 0.032, 0.008), Vector3(0, -0.005, -waist.y - 0.012), CHROME)))
	if bool(l["necklace"]):
		var nr: float = 0.068 * (1.0 + (mus - 0.4) * 0.2 + (fat - 0.3) * 0.15)
		torso.add_child(_hoop(nr, 0.0016, Vector3(0, 0.468, -0.012), GOLD, Vector3(-0.45, 0, 0)))
		torso.add_child(_ball(0.008, Vector3(0, 0.432, -collar.y - 0.004), GOLD))
	# a hunched back: the top of the spine bowed, the head and shoulders
	# carried forward of it
	var hz: float = -0.09 * hunch
	var hy: float = -0.05 * hunch
	if hunch > 0.0:
		torso.add_child(_wear(_ball(0.13, Vector3(0, 0.40, collar.z * 0.7 + 0.03 * hunch), outer,
			Vector3(1.25, 0.95, 0.8)), outer, top_kind))
	var neck := _body(Anatomy.part("neck", 0.95 if female else 1.0, false, 0.0, fat, mus), skin, Vector3(0, 0.48 + hy * 0.6, hz * 0.6))
	neck.rotation.x = -0.6 * hunch
	torso.add_child(neck)
	head = _joint(torso, Vector3(0, 0.56 + hy, hz * 1.3), "Head")
	_dress_face(l, true)
	_head_meshes = head.get_children()
	_head_meshes.append(neck)
	if bool(l["holster"]):
		hips.add_child(_bit(Vector3(0.035, 0.15, 0.075), Vector3(0.17 * bulk + fat * 0.03, -0.08, 0.01), LEATHER))
		hips.add_child(_bit(Vector3(0.026, 0.07, 0.032), Vector3(0.17 * bulk + fat * 0.03, 0.02, 0.03), DARK_METAL))
	# in steps, so men of nearly one build share their parts (`BodySkin`)
	var wide: float = snappedf(1.0 + (mus - 0.4) * 0.12, 0.02)
	for s in [-1.0, 1.0]:
		var key: String = "_l" if s < 0 else "_r"
		var kind: String = l["arm" + key]
		var sh := _joint(torso, Vector3(s * (0.22 if female else 0.25) * wide, 0.44 - 0.03 * hunch, -0.04 * hunch), "Shoulder")
		var arm_k: float = bulk * (0.88 if female else 1.0)
		if sleeves == "long":
			sh.add_child(_wear(_body(Anatomy.part("upper_arm", arm_k, female, 0.008, fat, mus), outer), outer,
				"wool" if coat else top_kind))
		else:
			sh.add_child(_body(Anatomy.part("upper_arm", arm_k, female, 0.0, fat, mus), skin))
			if sleeves == "short":
				var sr: float = 0.068 * arm_k * (1.0 + (mus - 0.4) * 0.35 + (fat - 0.3) * 0.18)
				sh.add_child(_wear(_cap(sr, 0.13, Vector3(0, -0.04, 0), outer), outer, top_kind))
		var dl := _deltoid(s, outer if sleeves != "none" else skin, arm_k, mus, fat)
		sh.add_child(dl if sleeves == "none" else _wear(dl, outer, "wool" if coat else top_kind))
		var fo := _joint(sh, Vector3(0, -0.30, 0), "Elbow")
		var hand: Dictionary = {}
		var bare: bool = sleeves != "long"
		var fcol: Color = skin if bare else outer
		if lost.has("fore" + key):
			if _dead > 0.0:
				# gone at the elbow: a ragged end, the bone showing
				fo.add_child(_ball(0.055, Vector3.ZERO, BLOOD))
				fo.add_child(_cap(0.018, 0.07, Vector3(0, -0.03, 0), BONE))
			else:
				# long healed, the sleeve pinned up over it
				fo.add_child(_ball(0.045, Vector3(0, -0.015, 0), fcol, Vector3(1.0, 1.3, 1.0)))
		else:
			var elbow := _ball(0.039, Vector3.ZERO, fcol)
			fo.add_child(elbow if bare else _wear(elbow, fcol, top_kind))
			if kind == "mech":
				_mech_fore(fo)
				_hand_col = METAL
				hand = _build_hand(fo, s)
				_hand_col = skin
				_show_fingers(hand, false)
			else:
				var fm := _body(Anatomy.part("forearm", arm_k, female, 0.0 if bare else 0.008, fat, mus), fcol)
				fo.add_child(fm if bare else _wear(fm, fcol, "wool" if coat else top_kind))
				if kind == "hook":
					# a cuff on the wrist and the hook out of it
					fo.add_child(_cap(0.030, 0.07, Vector3(0, -0.27, 0), LEATHER))
					fo.add_child(_cap(0.006, 0.09, Vector3(0, -0.33, 0), CHROME))
					fo.add_child(_hoop(0.022, 0.005, Vector3(0, -0.385, -0.018), CHROME, Vector3(0, 0, PI * 0.5),
						Vector3(1.0, 1.0, 1.0)))
				elif lost.has("hand" + key):
					if _dead > 0.0:
						fo.add_child(_ball(0.04, Vector3(0, -0.275, 0), BLOOD))
						fo.add_child(_cap(0.014, 0.05, Vector3(0, -0.30, 0), BONE))
					else:
						fo.add_child(_ball(0.032, Vector3(0, -0.27, 0), skin, Vector3(1.0, 1.3, 1.0)))
				else:
					hand = _build_hand(fo, s)
					_show_fingers(hand, false)
			if s < 0 and bool(l["watch"]) and kind != "mech":
				# on the outside of the wrist
				fo.add_child(_hoop(0.030, 0.0045, Vector3(0, -0.245, 0), LEATHER, Vector3.ZERO, Vector3(1.0, 1.0, 0.85)))
				fo.add_child(_cap(0.012, 0.012, Vector3(s * 0.031, -0.245, 0), SILVER, Vector3(0.5, 1.0, 1.0),
					Vector3(0, 0, PI * 0.5)))
			if not hand.is_empty() and kind != "mech":
				var fingers: Array = hand["fingers"]
				for i in int(l["rings"]):
					var j: Node3D = (fingers[(i + 2) % fingers.size()] as Array)[0]
					j.add_child(_hoop(0.0105, 0.0017, Vector3(0, -0.016, 0), GOLD if i % 2 == 0 else SILVER))
		if s < 0:
			arm_l = sh
			fore_l = fo
			_hand_l = hand
		else:
			arm_r = sh
			fore_r = fo
			_hand_r = hand
	var shoes: String = l["shoes"]
	var shoe_col: Color = l["shoe_col"]
	for s in [-1.0, 1.0]:
		var leg: String = l["leg_l" if s < 0 else "leg_r"]
		# a woman's hip joints set wider in her wider pelvis
		var hp := _joint(hips, Vector3(s * (0.118 if female else 0.105), -0.04, 0), "Hip")
		var leg_k: float = maxf(bulk, 0.9)
		if bare_legs:
			hp.add_child(_body(Anatomy.part("thigh", leg_k, female, 0.0, fat, mus), skin))
			if bottom == "shorts":
				var thr: float = 0.085 * leg_k * (1.0 + (fat - 0.3) * 0.3 + (mus - 0.4) * 0.15)
				hp.add_child(_wear(_cap(thr, 0.24, Vector3(0, -0.10, 0), bot_col), bot_col, bot_kind))
		else:
			hp.add_child(_wear(_body(Anatomy.part("thigh", leg_k, female, 0.008, fat, mus), bot_col), bot_col, bot_kind))
		var kn := _joint(hp, Vector3(0, -0.44, 0), "Knee")
		var lcol: Color = skin if bare_legs else bot_col
		var kb := _ball(0.047, Vector3.ZERO, lcol)
		kn.add_child(kb if bare_legs else _wear(kb, lcol, bot_kind))
		if leg == "leg":
			var shm := _body(Anatomy.part("shin", leg_k, female, 0.0 if bare_legs else 0.010, fat, mus), lcol)
			kn.add_child(shm if bare_legs else _wear(shm, lcol, bot_kind))
		else:
			_false_leg(kn, leg, lcol)
		var an := _joint(kn, Vector3(0, -0.44, 0), "Ankle")
		if leg != "peg":
			var fk: float = 0.92 if female else 1.0
			match shoes:
				"bare":
					an.add_child(_body(Anatomy.part("shoe", fk * 0.94, false, 0.0), skin))
				"boots":
					an.add_child(_wear(_body(Anatomy.part("shoe", fk, false, 0.008), shoe_col), shoe_col, "leather"))
					an.add_child(_garment(_wear(_cap(0.060, 0.14, Vector3(0, 0.06, 0.0), shoe_col), shoe_col, "leather")))
				"dress":
					an.add_child(_wear(_body(Anatomy.part("shoe", fk * 0.97, false, 0.002), shoe_col), shoe_col, "leather"))
				_:
					an.add_child(_wear(_body(Anatomy.part("shoe", fk, false, 0.010), shoe_col), shoe_col))
					# a white sole
					an.add_child(_garment(_wear(_bit(Vector3(0.095, 0.022, 0.27), Vector3(0, -0.055, -0.06), Color(0.9, 0.9, 0.88)),
						Color(0.9, 0.9, 0.88), "leather")))
		if s < 0:
			leg_l = hp
			shin_l = kn
			foot_l = an
		else:
			leg_r = hp
			shin_r = kn
			foot_r = an
	# What was done to him: bites and tears, dark and wet or old and dry, and
	# the clothes torn open over some of them.
	var n: int = int(look.get("wounds", 0))
	var spots: Array = [
		[torso, Vector3(0.0, 0.25, -0.12), 0.09], [torso, Vector3(0.12, 0.35, -0.10), 0.07],
		[torso, Vector3(-0.13, 0.15, -0.10), 0.08], [torso, Vector3(0.0, 0.30, 0.12), 0.09],
		[torso, Vector3(0.10, 0.48, -0.06), 0.05], [head, Vector3(0.07, 0.11, -0.05), 0.04],
		[head, Vector3(-0.06, 0.18, 0.04), 0.05], [hips, Vector3(0.10, 0.02, -0.09), 0.06],
		[arm_l, Vector3(0.0, -0.18, -0.05), 0.05], [arm_r, Vector3(0.0, -0.12, -0.05), 0.05],
		[fore_l, Vector3(0.0, -0.12, -0.04), 0.04], [fore_r, Vector3(0.0, -0.15, -0.04), 0.04],
		[leg_l, Vector3(0.0, -0.20, -0.07), 0.06], [shin_r, Vector3(0.0, -0.15, -0.06), 0.05],
		[torso, Vector3(0.0, 0.53, -0.05), 0.05],
	]
	for i in n:
		var sp: Array = spots[rng.randi() % spots.size()]
		var at: Vector3 = sp[1] + Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.04, 0.04), 0.0)
		var r: float = float(sp[2]) * rng.randf_range(0.7, 1.3)
		var parent: Node3D = sp[0]
		# nothing drawn on an arm that is not there
		if _gone(parent):
			continue
		if rng.randf() < 0.4 and parent != head:
			# torn: skin through the hole, with the wound in it
			parent.add_child(_garment(_ball(r * 1.3, at * 1.02, skin, Vector3(1.0, 1.2, 0.35))))
		parent.add_child(_garment(_ball(r, at * 1.05, BLOOD if rng.randf() < 0.6 else BLOOD_DRY,
			Vector3(1.0, rng.randf_range(0.8, 1.6), 0.35))))
		# sculpted, the bite itself: flesh gone, the wet red in it (the balls
		# above are for him far off, drawn plain)
		_gore_hole(parent, at, r * 0.45, 0.055)
		wound_count += 1
	# The worst of them. Ribs through a torn side; what was inside hanging out
	# of the belly; a face half gone, the jaw with it, teeth showing.
	# Sculpted, they are holes in him, and what shows in them is what is in
	# him there (`Insides`): his own ribs, broken, the lung behind them; the
	# gut; the jaw, broken, and the teeth. Drawn plain, far off, the pieces.
	if bool(look.get("ribs", false)):
		var sx: float = -1.0 if rng.randf() < 0.5 else 1.0
		torso.add_child(_garment(_ball(0.11, Vector3(sx * 0.11, 0.28, -0.10), BLOOD, Vector3(0.8, 1.3, 0.35))))
		for i in 4:
			torso.add_child(_garment(_cap(0.012, 0.13, Vector3(sx * 0.11, 0.20 + float(i) * 0.05, -0.13), BONE,
				Vector3.ONE, Vector3(0, 0, PI * 0.5 - sx * 0.25))))
		var rib_at := Vector3(sx * 0.105, 0.27, -0.085)
		_gore_hole(torso, rib_at, 0.055, 0.075, Vector3(sx * 0.75, 0.0, -0.66).normalized())
		_gore_inside(torso, rib_at, Vector3(-sx * 0.75, 0.0, 0.66).normalized(), 140.0)
		_gore_inside(torso, rib_at + Vector3(0, -0.035, 0), Vector3(-sx * 0.75, 0.1, 0.66).normalized(), 90.0)
		wound_count += 1
	if bool(look.get("guts", false)):
		torso.add_child(_garment(_ball(0.10, Vector3(0.02, 0.06, -0.12), BLOOD, Vector3(1.0, 0.8, 0.4))))
		_gore_hole(torso, Vector3(0.02, 0.05, -0.10), 0.05, 0.07)
		_gore_inside(torso, Vector3(0.02, 0.05, -0.10), Vector3(0, 0, 1), 120.0)
		var gp := Vector3(0.02, 0.04, -0.15)
		for i in 5:
			var nx: Vector3 = gp + Vector3(rng.randf_range(-0.04, 0.04), -0.07, rng.randf_range(-0.03, 0.01))
			torso.add_child(_cap(0.026, 0.09, (gp + nx) * 0.5, GUTS if i % 2 == 0 else GUTS.darkened(0.25),
				Vector3.ONE, Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))))
			gp = nx
		wound_count += 1
	if bool(look.get("torn_jaw", false)):
		var fx: float = -1.0 if rng.randf() < 0.5 else 1.0
		head.add_child(_garment(_ball(0.06, Vector3(fx * 0.04, 0.07, -0.07), BLOOD, Vector3(1.0, 1.0, 0.5))))
		for tx in [-0.025, -0.008, 0.008, 0.025]:
			head.add_child(_garment(_bit(Vector3(0.012, 0.016, 0.01), Vector3(tx, 0.075, -0.098), Color(0.80, 0.74, 0.55))))
		head.add_child(_garment(_bit(Vector3(0.05, 0.08, 0.01), Vector3(0, 0.02, -0.096), BLOOD)))
		var jaw_at := Vector3(fx * 0.036, 0.045, -0.062)
		_gore_hole(head, jaw_at, 0.026, 0.06, Vector3(fx * 0.55, 0.0, -0.83).normalized())
		_gore_inside(head, jaw_at, Vector3(-fx * 0.55, 0.0, 0.83).normalized(), 160.0)
		wound_count += 1
	if float(look.get("rot", 0.0)) > 0.0:
		# skin gone in patches over the arms and the face: the grey under it
		for i in int(look.get("rot", 0.0) * 6.0):
			var sp2: Array = spots[rng.randi() % spots.size()]
			if _gone(sp2[0]):
				continue
			(sp2[0] as Node3D).add_child(_garment(_ball(float(sp2[2]) * 0.8, (sp2[1] as Vector3) * 1.04,
				Color(0.36, 0.30, 0.24) if rng.randf() < 0.5 else Color(0.42, 0.16, 0.14),
				Vector3(1.0, rng.randf_range(0.8, 1.5), 0.3))))
	# and down the front, where it ran
	if _dead > 0.0 and rng.randf() < 0.6:
		torso.add_child(_garment(_bit(Vector3(0.10, 0.22, 0.01), Vector3(rng.randf_range(-0.06, 0.06), 0.30, -0.125),
			BLOOD_DRY)))
		wound_count += 1
	MeshKit.thin(self, INSIDE_HIM)

## A wound of his look carved into his sculpted body: at `at` on joint `j`
## (its frame), `r` across, `depth` deep, into him along `inward` (or toward
## the joint's axis).
func _gore_hole(j: Node3D, at: Vector3, r: float, depth: float, outward := Vector3.ZERO) -> void:
	if holes.size() >= 10 or not is_instance_valid(j):
		return
	var o: Vector3 = outward
	if o == Vector3.ZERO:
		o = (at - Vector3(0, 0.12, 0)) if j == head else Vector3(at.x, 0.0, at.z)
		o = o.normalized() if o.length() > 1e-4 else Vector3(0, 0, -1)
	holes.append([_bone_of(j), at + o * 0.03, -o, r, depth + 0.03])
	# deep enough to see into him: his insides put in
	if depth >= 0.06:
		_gore_open = true

## What one of those did inside him, put in once he is in the world: a
## round's worth of damage (`Insides.damage`) along `dir` from `at`, on `j`.
func _gore_inside(j: Node3D, at: Vector3, dir: Vector3, power: float) -> void:
	_gore_pending.append([j, at, dir, power])

var _gore_pending: Array = []
var _gore_open := false

func _gore_apply() -> void:
	var todo: Array = _gore_pending
	_gore_pending = []
	var frs: Array = Organs.frames(self)
	for g in todo:
		var j: Node3D = g[0]
		if not is_instance_valid(j):
			continue
		var a: Vector3 = j.to_global((g[1] as Vector3) - (g[2] as Vector3) * 0.04)
		var b: Vector3 = j.to_global((g[1] as Vector3) + (g[2] as Vector3) * 0.12)
		Insides.damage(self, Organs.trace_in(frs, a, b), float(g[3]))
	if _gore_open:
		_gore_open = false
		Insides.give(self)

## The name of joint `j` as a bone (`BodySkin`).
func _bone_of(j: Node3D) -> String:
	for pr in [[head, "head"], [torso, "torso"], [hips, "hips"], [arm_l, "arm_l"], [arm_r, "arm_r"], [fore_l, "fore_l"],
			[fore_r, "fore_r"], [leg_l, "leg_l"], [leg_r, "leg_r"], [shin_l, "shin_l"], [shin_r, "shin_r"]]:
		if pr[0] == j:
			return pr[1]
	return "torso"

## The dead, moving: 0 a man, 1 the full shamble.
var shamble := 0.0
## What his arms do: 0 both out in front reaching, 1 one reaching and one
## hanging, 2 both hanging, 3 swinging loose.
var arms_style := 0
## The leg he drags: -1 the left, 1 the right, 0 neither.
var limp := 0.0
## The arm broken in him (`Insides.damage`), hanging: -1 the left, 1 the
## right, 0 neither.
var broken_arm := 0.0
## Which way his head has fallen, and how far.
var loll := 0.0
var _undead_t := 0.0

## Laid over whatever the stride and stance have made of him: hunched, head
## gone over to one side and wobbling, a lurch onto the bad leg, and the arms
## up after something or hanging dead. A bite brings both arms in and the
## head down to it.
func _undead(delta: float, moving: bool) -> void:
	_undead_t += delta
	var w: float = shamble
	var t: float = _undead_t
	var bite: float = 0.0
	if in_action == "stab":
		bite = sin(clampf(in_action_t, 0.0, 1.0) * PI)
	var lurch: float = sin(_gait_ph) if moving else sin(t * 1.1) * 0.3
	hips.transform.basis = Basis(Vector3.BACK, (lurch * 0.09 + limp * 0.06) * w) * hips.transform.basis
	if moving and limp != 0.0:
		# down onto the bad leg every time it takes him
		hips.position.y -= maxf(lurch * limp, 0.0) * 0.05 * w
	torso.transform.basis = Basis(Vector3.RIGHT, (-0.30 - 0.25 * bite) * w) \
		* Basis(Vector3.BACK, (loll * 0.12 - lurch * 0.06) * w) * torso.transform.basis
	head.transform.basis = Basis(Vector3.BACK, (loll * 0.45 + sin(t * 1.7) * 0.10) * w) \
		* Basis(Vector3.RIGHT, (0.12 + sin(t * 0.8) * 0.07 + 0.25 * bite) * w) * head.transform.basis
	for side in [-1.0, 1.0]:
		var arm: Node3D = arm_l if side < 0.0 else arm_r
		var fore: Node3D = fore_l if side < 0.0 else fore_r
		var reach: bool = (arms_style == 0 or (arms_style == 1 and side > 0.0)) and side != broken_arm
		var ph: float = t * 1.3 + (0.0 if side < 0.0 else 1.7)
		var up: float
		var out: float
		var bend: float
		if reach:
			# out in front at chest height, rising and falling, clawing
			up = 1.25 + sin(ph) * 0.12 + lurch * 0.08 * side
			out = -side * (0.06 + sin(ph * 0.7) * 0.05)
			bend = 0.25 + maxf(sin(ph * 1.6), 0.0) * 0.35
		elif arms_style == 3:
			# swung loose by the lurch, nothing in them
			up = lurch * side * 0.45 + 0.15
			out = -side * 0.10
			bend = 0.15
		else:
			# hanging dead at his side
			up = 0.04 + lurch * side * 0.12
			out = -side * 0.14
			bend = 0.08 + sin(ph) * 0.04
		# a bite: both hands come in for him whatever they were doing
		up = lerpf(up, 1.45, bite)
		out = lerpf(out, side * 0.12, bite)
		bend = lerpf(bend, 0.5, bite)
		arm.rotation = arm.rotation.lerp(Vector3(up, 0.0, out), w)
		fore.rotation = fore.rotation.lerp(Vector3(bend, 0.0, 0.0), w)

# ------------------------------------------------------------------ hands
# A hand is a wrist, a palm, four fingers of three joints and a thumb of two.
# Holding something, the wrist is turned to it and each finger is curled round
# it until it touches (see `_grip_fingers`); far from the camera the fingers
# are put away and a mitt is shown instead, which is one part to draw instead
# of fifteen.
const FINGER_LEN := [0.040, 0.028, 0.022]
const FINGER_AT := [-0.030, -0.010, 0.010, 0.030]
const FINGER_R := 0.0095
var _hand_l: Dictionary = {}
## What the hands are drawn in: gloves, or a civilian's bare skin.
var _hand_col := GLOVE
## Under a canopy: where each hand has hold of a riser, left then right, in
## world space. Empty otherwise. The owner hangs the rigging off these.
var risers: Array = []
var _hand_r: Dictionary = {}
## Live fingers only near the camera.
const FINGER_NEAR := 30.0

func _build_hand(fo: Node3D, side: float) -> Dictionary:
	var wrist := _joint(fo, Vector3(0, -0.275, 0), "Wrist")
	# at rest the palm faces his thigh and the thumb forward, as a hand hangs;
	# whatever he holds sets the wrist from the grip (`_grip_fingers`)
	wrist.rotation.y = -side * PI * 0.5
	wrist.set_meta("rest_b", wrist.basis)
	var palm := _joint(wrist, Vector3(0, -0.05, 0), "Palm")
	palm.add_child(_cap(0.022, 0.095, Vector3(0, -0.005, 0), _hand_col, Vector3(1.9, 1.0, 0.85)))
	var fingers: Array = []
	for fx in FINGER_AT:
		var chain: Array = []
		var parent: Node3D = palm
		var at := Vector3(fx, -0.045, 0.0)
		for k in FINGER_LEN.size():
			var j := _joint(parent, at, "Finger")
			var ln: float = FINGER_LEN[k] * (0.85 if absf(fx) > 0.02 else 1.0)
			j.add_child(_cap(FINGER_R * (1.0 - 0.1 * k), ln + FINGER_R, Vector3(0, -ln * 0.5, 0), _hand_col))
			chain.append(j)
			parent = j
			at = Vector3(0, -ln, 0)
		fingers.append(chain)
	# the thumb comes off the side of the palm toward the body's midline
	var tside: float = -side
	var t1 := _joint(palm, Vector3(tside * 0.040, -0.005, -0.012), "Thumb")
	# relaxed, along the side of the hand; spread round a grip (`_grip_fingers`)
	t1.rotation = Vector3(-0.25, 0.0, tside * 0.35)
	t1.set_meta("rest_b", t1.basis)
	t1.set_meta("grip_b", Basis.from_euler(Vector3(0.0, 0.0, tside * 0.75)))
	t1.add_child(_cap(0.011, 0.045, Vector3(0, -0.018, 0), _hand_col))
	var t2 := _joint(t1, Vector3(0, -0.036, 0), "Thumb")
	t2.add_child(_cap(0.010, 0.036, Vector3(0, -0.014, 0), _hand_col))
	var mitt := _cap(0.03, 0.12, Vector3(0, -0.075, 0.0), _hand_col, Vector3(1.5, 1.0, 1.0))
	mitt.visible = false
	wrist.add_child(mitt)
	return {"wrist": wrist, "palm": palm, "fingers": fingers, "thumb": [t1, t2],
		"mitt": mitt, "side": side, "live": true}

func _show_fingers(h: Dictionary, live: bool) -> void:
	if bool(h["live"]) == live:
		return
	h["live"] = live
	(h["palm"] as Node3D).visible = live
	# the sculpted hand is the hand while he is drawn sculpted
	(h["mitt"] as Node3D).visible = not live and not (_skinned and _hands_sculpted)

## Turn the wrist to what the hand is holding and curl each finger round it.
## `g` is the grip point, `axis` the line of the grip through it and `r` its
## radius, all in world space; `palm_to` is roughly which way the palm faces.
## The fingers are solved in the plane across the grip: a chain starting
## beside it, laid along it and bent toward it a step at a time until the next
## step would go into it -- which is the touch.
func _grip_fingers(h: Dictionary, g: Vector3, axis: Vector3, r: float, palm_to: Vector3,
		trigger: bool) -> void:
	var wrist: Node3D = h["wrist"]
	var fo: Node3D = wrist.get_parent()
	var a: Vector3 = axis.normalized()
	var fwd: Vector3 = -fo.global_transform.basis.y.normalized()
	var d0: Vector3 = fwd - a * fwd.dot(a)
	if d0.length() < 1e-3:
		return
	d0 = d0.normalized()
	var n: Vector3 = a.cross(d0)
	if n.dot(palm_to) < 0.0:
		n = -n
	# hand frame: fingers down -Y, palm toward +Z, curl about X
	var yv: Vector3 = -d0
	var xv: Vector3 = yv.cross(n).normalized()
	var bw := Basis(xv, yv, n)
	wrist.transform.basis = fo.global_transform.basis.orthonormalized().inverse() * bw
	var rho: float = r + FINGER_R
	# the knuckles beside the grip, on the palm's side of it
	var root: Vector3 = g - n * rho
	var palm_at: Vector3 = root - d0 * 0.045
	# the arm to the hand, not the hand off the end of the arm: the arm was
	# put with the middle of the fist on the grip's line, and the palm has to
	# be beside the grip by its radius and a finger -- moved there on its own
	# it came 4 to 8 cm off the end of the wrist, and the glove stood apart
	# from the sleeve. The wrist brought to where the palm has to be instead.
	_reach_palm(wrist, palm_at, bw)
	wrist.transform.basis = fo.global_transform.basis.orthonormalized().inverse() * bw
	(h["palm"] as Node3D).position = wrist.global_transform.affine_inverse() * palm_at
	(h["palm"] as Node3D).basis = Basis()
	var fingers: Array = h["fingers"]
	for fi in fingers.size():
		var chain: Array = fingers[fi]
		var th: float
		if trigger and fi == 0 and float(h["side"]) > 0.0:
			# the index finger along the trigger, not round the grip -- and
			# squeezed as he fires: the end two joints of it do that
			if _finger_to_trigger(h, chain):
				continue
			for k in chain.size():
				(chain[k] as Node3D).rotation = Vector3(-(0.30 * (0.8 if k == 0 else 1.0)
					+ trig_back * float([0.10, 0.34, 0.30][mini(k, 2)])), 0.0, 0.0)
			continue
		elif fi == 0 and trigger:
			th = _curl(rho, 0.85)
		else:
			th = _curl(rho, 1.0 - 0.08 * fi)
		for k in chain.size():
			(chain[k] as Node3D).rotation = Vector3(-th * (0.8 if k == 0 else 1.0), 0.0, 0.0)
	var thumb: Array = h["thumb"]
	# spread round the grip
	(thumb[0] as Node3D).basis = (thumb[0] as Node3D).get_meta("grip_b", (thumb[0] as Node3D).basis)
	(thumb[1] as Node3D).rotation = Vector3(-0.6, 0.0, 0.0)
	if trigger:
		# a firing hand's goes over the back of the grip and lies along the
		# far side of it: spread, it stood up beside the slide
		var across := Vector3(0.0, -0.22, 1.0).normalized()
		var tx: Vector3 = Vector3.RIGHT
		(thumb[0] as Node3D).basis = Basis(tx, -across, tx.cross(-across))
		(thumb[1] as Node3D).rotation = Vector3(1.15, 0.0, 0.0)

## The index finger bent so that its end lies on the trigger that is there:
## off it by a few millimetres until it is squeezed, and back with it then.
## Laid at one angle on every weapon it pointed along the slide.
func _finger_to_trigger(h: Dictionary, chain: Array) -> bool:
	if not is_instance_valid(_trig_n) or chain.size() < 3:
		return false
	var at: Vector3 = _trig_n.global_transform * Vector3(0.003, -0.011, -0.014 - 0.007 * (1.0 - trig_back))
	var root: Node3D = chain[0]
	var palm: Node3D = h["palm"]
	var t: Vector3 = palm.global_transform.affine_inverse() * at
	var l2: float = (chain[2] as Node3D).position.length() + float(FINGER_LEN[2]) * 0.8
	# the knuckle out to the side, the end of it in across the trigger
	_two_bone(root, chain[1], t, (chain[1] as Node3D).position.length(), l2, Vector3(0.0, -0.35, -1.0))
	(chain[2] as Node3D).rotation = Vector3(signf((chain[1] as Node3D).rotation.x) * (0.10 + 0.15 * trig_back), 0.0, 0.0)
	return true

## How far each joint of a finger bends to close round a grip `rho` from the
## knuckle line to its axis: stepped in until the chain would cut into it.
## In the plane across the grip, the finger starts at the origin heading +x and
## the grip's centre is at (0, rho).
func _curl(rho: float, scale_len: float) -> float:
	var best := 0.0
	var th := 0.0
	while th < 1.75:
		th += 0.06
		var p := Vector2.ZERO
		var heading := 0.0
		var inside := false
		for k in FINGER_LEN.size():
			heading += th * (0.8 if k == 0 else 1.0)
			p += Vector2(cos(heading), sin(heading)) * float(FINGER_LEN[k]) * scale_len
			if p.distance_to(Vector2(0.0, rho)) < rho - 0.003:
				inside = true
				break
		if inside:
			break
		best = th
	return best

## Fingers loosely curled: nothing in the hand.
func _relax_hand(h: Dictionary) -> void:
	var w: Node3D = h["wrist"]
	w.transform.basis = w.get_meta("rest_b", Basis())
	var t0: Node3D = (h["thumb"] as Array)[0]
	t0.basis = t0.get_meta("rest_b", t0.basis)
	(h["palm"] as Node3D).position = Vector3(0, -0.05, 0)
	for chain in h["fingers"]:
		for k in (chain as Array).size():
			((chain as Array)[k] as Node3D).rotation = Vector3(-0.35, 0.0, 0.0)

## Close to the camera the fingers are worked; further off they are a mitt.
func _hands_near() -> bool:
	var vp := get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return true
	return cam.global_position.distance_squared_to(global_position) < FINGER_NEAR * FINGER_NEAR

## Lowest foot in body space. Procedural poses swing the legs, so without this
## the figure hovers whenever neither leg is vertical.
func lowest_foot() -> float:
	# start high, not at zero: if both feet are above the hips the body has to
	# come *down* to meet the ground, and clamping at zero left it hovering
	var lo := 9.0
	for kn in [shin_l, shin_r]:
		if not is_instance_valid(kn):
			continue
		var foot: Vector3 = kn.global_transform * Vector3(0, -0.44, -0.06)
		var local: Vector3 = global_transform.affine_inverse() * foot
		lo = minf(lo, local.y - 0.045)
	return 0.0 if lo > 8.0 else lo

## Somebody is looking out of his eyes; and when he was last seen to for it.
var looked_out_of := false
var _eyes_at := 0.0
var _eyes_told := false

## Hide just the head (and neck) so the same body and animation can be used in
## first person. The chest, arms and legs stay: the eye is in the head, clear of
## them, so looking down shows your own body and the weapon sits on it.
##
## Hidden by drawing it into the shadow pass only: still there for the sun, so
## the shadow on the ground has a head on it, and nothing in front of the eye.
##
## And what is inside him not at all, of his head and his trunk: his skin is
## thinned out that near the lens and they were not, so that whoever had been
## shot looked down into his own ribs, and out through his skull.
func set_head_visible(v: bool) -> void:
	# (told every frame, for a player. It is done when it changes, and a few times
	# a second for whatever has been hung on him since.)
	if looked_out_of != v and absf(_clock - _eyes_at) < 0.2 and _eyes_told:
		return
	_eyes_at = _clock
	_eyes_told = true
	if looked_out_of == v:
		looked_out_of = not v
		Insides.mind_the_eyes(self)
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if v \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for m in _head_meshes:
		if is_instance_valid(m) and m is Node3D:
			_shadow_only(m as Node3D, mode)
	_arms_solid(not v)
	# what was shown for being near (or far) is shown so again
	if _skinned:
		_skinned = false
		_set_skinned(true)
	else:
		_skinned = true
		_set_skinned(false)

## His arms and hands, seen from his own eyes, without the thinning out close
## to the lens the rest of him has (`_mat`): the plain parts, that is, until
## the sculpted body is ready, whose shader knows an arm (`Flesh`).
func _arms_solid(on: bool) -> void:
	for a: Node3D in [arm_l, arm_r]:
		if not is_instance_valid(a):
			continue
		for n in a.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n
			if on and mi.material_override != null and not mi.has_meta(&"fades"):
				mi.set_meta(&"fades", mi.material_override)
				mi.material_override = _no_fade(mi.material_override)
			elif not on and mi.has_meta(&"fades"):
				mi.material_override = mi.get_meta(&"fades")
				mi.remove_meta(&"fades")

static var _solids: Dictionary = {}
static func _no_fade(m: Material) -> Material:
	if not _solids.has(m):
		var c: Material = m.duplicate()
		if c is StandardMaterial3D:
			(c as StandardMaterial3D).distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
		elif c is ShaderMaterial:
			(c as ShaderMaterial).set_shader_parameter("near_fade", 0.0)
		_solids[m] = c
	return _solids[m]

## The same down through a helmet, goggles, anything worn on the head.
static func _shadow_only(n: Node3D, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	var g := n as GeometryInstance3D
	if g != null:
		g.visible = true
		g.cast_shadow = mode
	for c in n.get_children():
		if c is Node3D:
			_shadow_only(c as Node3D, mode)

# --------------------------------------------------------------------------
func pose_idle() -> void:
	_rot(hips, 0, 0, 0)
	_rot(torso, 0, 0, 0)
	_rot(head, 0, 0, 0)
	_rot(arm_l, 0.10, 0, 0.10)
	_rot(arm_r, 0.10, 0, -0.10)
	_rot(fore_l, 0.30, 0, 0)
	_rot(fore_r, 0.30, 0, 0)
	_rot(leg_l, 0, 0, 0)
	_rot(leg_r, 0, 0, 0)
	_rot(shin_l, 0, 0, 0)
	_rot(shin_r, 0, 0, 0)

## Under way on his feet: the still part of it. The stride -- legs, pelvis,
## shoulders, arms -- is laid over this by `_procedural_legs`.
func _pose_move_base(jog: float) -> void:
	_rot(hips, 0, 0, 0)
	_rot(torso, -0.03 - 0.06 * jog, 0, 0)
	_rot(head, 0.02 + 0.05 * jog, 0, 0)
	_rot(arm_l, 0.06, 0, 0.12)
	_rot(arm_r, 0.06, 0, -0.12)
	_rot(fore_l, 0.30 + 0.25 * jog, 0, 0)
	_rot(fore_r, 0.30 + 0.25 * jog, 0, 0)
	_rot(leg_l, 0, 0, 0.02)
	_rot(leg_r, 0, 0, -0.02)
	_rot(shin_l, -0.1, 0, 0)
	_rot(shin_r, -0.1, 0, 0)

func pose_walk(t: float) -> void:
	_gait(t, 5.4, 0.52, 1.25, 0.40, 0.05)

## Shared gait. The knee is the thing that was missing: the old cycle only bent
## it behind the body, so the forward leg swung through dead straight and the
## foot skated along the ground looking for somewhere to land. A knee that
## flexes as the leg comes through, and an ankle that rolls with it, is most of
## what separates walking from sliding.
func _gait(t: float, freq: float, hip_amp: float, knee_amp: float,
		arm_amp: float, lean: float) -> void:
	var ph := t * freq
	var a := sin(ph)
	var b := sin(ph + PI)
	# knee flexes through the swing: rectified, phase led so the peak lands just
	# after the foot leaves the ground rather than at full stride
	var ka: float = knee_amp * pow(clampf(sin(ph + 2.0), 0.0, 1.0), 1.25)
	var kb: float = knee_amp * pow(clampf(sin(ph + 2.0 + PI), 0.0, 1.0), 1.25)
	# Forward is a NEGATIVE turn about x here: the figure faces -z, so a
	# positive one tips the head back over the heels. These were positive,
	# and he ran leaning backwards like a man being pulled along by a dog.
	_rot(hips, -lean * 0.6, 0, sin(ph * 2.0) * 0.03)
	_rot(torso, -lean, -a * 0.10, 0)         # shoulders counter-rotate the hips
	_rot(head, lean * 0.7, a * 0.05, 0)
	_rot(leg_l, a * hip_amp, 0, 0.02)
	_rot(leg_r, b * hip_amp, 0, -0.02)
	_rot(shin_l, -ka - 0.06, 0, 0)
	_rot(shin_r, -kb - 0.06, 0, 0)
	# arms oppose the legs, and the elbow closes as the arm comes forward
	_rot(arm_l, b * arm_amp + 0.10, 0, 0.12)
	_rot(arm_r, a * arm_amp + 0.10, 0, -0.12)
	_rot(fore_l, 0.42 + clampf(b, 0.0, 1.0) * 0.45, 0, 0)
	_rot(fore_r, 0.42 + clampf(a, 0.0, 1.0) * 0.45, 0, 0)

func pose_climb(t: float) -> void:
	var a := sin(t * 3.4)
	var b := -a
	_rot(hips, 0.12, 0, 0)
	_rot(torso, 0.10, 0, 0)
	_rot(head, -0.25, 0, 0)
	_rot(arm_l, 2.35 + a * 0.35, 0, 0.20)
	_rot(arm_r, 2.35 + b * 0.35, 0, -0.20)
	_rot(fore_l, 0.55, 0, 0)
	_rot(fore_r, 0.55, 0, 0)
	_rot(leg_l, 0.75 + b * 0.55, 0, 0)
	_rot(leg_r, 0.75 + a * 0.55, 0, 0)
	_rot(shin_l, -1.15 - maxf(b, 0.0) * 0.5, 0, 0)
	_rot(shin_r, -1.15 - maxf(a, 0.0) * 0.5, 0, 0)

## Run cycle: longer stride, forward lean, arms driving.
func pose_run(t: float) -> void:
	_gait(t, 8.6, 0.92, 1.95, 0.78, 0.17)

## Crouched: hips down, knees folded, weapon tucked in.
func pose_crouch(t: float, moving: bool) -> void:
	var a := sin(t * 4.4) * (1.0 if moving else 0.0)
	_rot(hips, 0.10, 0, 0)
	_rot(torso, -0.30, 0, 0)
	_rot(head, 0.22, 0, 0)
	_rot(leg_l, 1.05 + a * 0.35, 0, 0.10)
	_rot(leg_r, 1.05 - a * 0.35, 0, -0.10)
	_rot(shin_l, -1.55, 0, 0)
	_rot(shin_r, -1.55, 0, 0)
	_rot(arm_l, 1.10, 0, 0.28)
	_rot(arm_r, 1.10, 0, -0.28)
	_rot(fore_l, 0.75, 0, 0)
	_rot(fore_r, 0.75, 0, 0)

## In the air: legs trailing, arms out for balance.
func pose_air(up: bool) -> void:
	_rot(hips, 0.05, 0, 0)
	_rot(torso, 0.08, 0, 0)
	_rot(head, -0.10, 0, 0)
	_rot(arm_l, 1.25 if up else 0.65, 0, 0.45)
	_rot(arm_r, 1.25 if up else 0.65, 0, -0.45)
	_rot(fore_l, 0.60, 0, 0)
	_rot(fore_r, 0.60, 0, 0)
	_rot(leg_l, 0.55 if up else -0.25, 0, 0.05)
	_rot(leg_r, -0.35 if up else 0.35, 0, -0.05)
	_rot(shin_l, -0.95 if up else -0.35, 0, 0)
	_rot(shin_r, -0.55, 0, 0)

## Weapon up, both hands on it, torso squared to the aim direction.
const TORSO_BACK := 0.10         # back of the chest in torso space
const UPPER_ARM := 0.30          # shoulder to elbow
const FOREARM := 0.30            # elbow to hand
## Grips in weapon space: trigger hand and support hand.
const GRIP_R := Vector3(0.0, -0.07, 0.05)
const GRIP_L := Vector3(0.0, -0.05, -0.21)

func pose_aim(pitch_rad: float) -> void:
	# The weapon leads and the arms follow it, rather than the arms being posed
	# at fixed angles and the weapon hung wherever they happen to end up. Both
	# hands are solved onto the grips with two bone IK, so the elbows change
	# with the aim angle the way they have to.
	_rot(torso, clampf(-pitch_rad * 0.16, -0.20, 0.20), 0, 0)
	_rot(head, clampf(-pitch_rad * 0.34, -0.45, 0.45), 0, 0)
	aim_weapon(pitch_rad)
	if not is_instance_valid(weapon_mount) or not is_instance_valid(torso):
		return
	var to_torso := torso.global_transform.affine_inverse()
	_reach(arm_r, fore_r, to_torso * (weapon_mount.global_transform * GRIP_R), -1.0)
	_reach(arm_l, fore_l, to_torso * (weapon_mount.global_transform * GRIP_L), 1.0)

## Two bone IK. `target` is in the shoulder's parent space; `side` is -1 for the
## right arm and +1 for the left, and decides which way the elbow breaks. The
## limbs are modelled down the local -Y axis, so the solve builds a basis with
## -Y along the bone rather than the usual -Z.
func _reach(sh: Node3D, el: Node3D, target: Vector3, side: float) -> void:
	if not is_instance_valid(sh) or not is_instance_valid(el):
		return
	var v: Vector3 = target - sh.position
	var d: float = clampf(v.length(), 0.06, UPPER_ARM + FOREARM - 0.015)
	if v.length() < 1e-5:
		return
	var dir: Vector3 = v.normalized()
	# interior angle at the elbow, and how far the upper arm sits off the
	# straight line from shoulder to hand
	var ce: float = clampf((UPPER_ARM * UPPER_ARM + FOREARM * FOREARM - d * d)
		/ (2.0 * UPPER_ARM * FOREARM), -1.0, 1.0)
	var cs: float = clampf((UPPER_ARM * UPPER_ARM + d * d - FOREARM * FOREARM)
		/ (2.0 * UPPER_ARM * d), -1.0, 1.0)
	# a basis whose -Y runs to the target; the elbow breaks outward and back
	var ydir: Vector3 = -dir
	var hint := Vector3(side * 0.35, 0.0, 1.0).normalized()
	var xdir: Vector3 = ydir.cross(hint)
	if xdir.length() < 1e-4:
		xdir = Vector3(1, 0, 0)
	xdir = xdir.normalized()
	var zdir: Vector3 = xdir.cross(ydir).normalized()
	var flat := Basis(xdir, ydir, zdir)
	# Two solutions reach the same hand position: the elbow can break either
	# way round the shoulder-to-hand line. Picking by side alone put the right
	# arm's elbow behind the back -- the hand was on the grip and the limb was
	# routed round the wrong side of the body. Take whichever puts the elbow
	# lower, which is how a rifle is actually held.
	var lift := acos(cs)
	var bend := PI - acos(ce)
	# The shoulder swing and the elbow bend are a matched pair: mirroring one
	# without the other moves the hand off the grip entirely. Evaluate both
	# complete solutions and keep the one with the lower elbow.
	var b_neg := flat.rotated(xdir, -lift)
	var b_pos := flat.rotated(xdir, lift)
	var p_neg: Vector3 = sh.position + b_neg * Vector3(0, -UPPER_ARM, 0)
	var p_pos: Vector3 = sh.position + b_pos * Vector3(0, -UPPER_ARM, 0)
	# Score them: an elbow that ends up behind the shoulder blades is wrong
	# whatever else it has going for it, and after that lower is better.
	var e_neg: float = p_neg.y + (3.0 if p_neg.z > TORSO_BACK else 0.0)
	var e_pos: float = p_pos.y + (3.0 if p_pos.z > TORSO_BACK else 0.0)
	if e_pos < e_neg:
		sh.transform.basis = b_pos
		el.rotation = Vector3(-bend, 0, 0)
	else:
		sh.transform.basis = b_neg
		el.rotation = Vector3(bend, 0, 0)

## How far each hand is from its grip, in metres. Zero means the arms are
## actually holding the weapon rather than gesturing near it.
## Elbow positions in torso space, for checking the limb is not routed round
## the back of the body.
func elbow_pos() -> Array:
	return [fore_r.position if not is_instance_valid(fore_r) else
		(torso.global_transform.affine_inverse() * fore_r.global_position),
		fore_l.position if not is_instance_valid(fore_l) else
		(torso.global_transform.affine_inverse() * fore_l.global_position)]

func grip_error() -> Vector2:
	if not is_instance_valid(weapon_mount):
		return Vector2.ZERO
	var hr: Vector3 = fore_r.global_transform * Vector3(0, -FOREARM, 0)
	var hl: Vector3 = fore_l.global_transform * Vector3(0, -FOREARM, 0)
	return Vector2(hr.distance_to(weapon_mount.global_transform * GRIP_R),
		hl.distance_to(weapon_mount.global_transform * GRIP_L))

## A carbine on a mount fixed to the body. Hanging it off the end of the arm
## chain meant the shoulder and elbow angles decided where it pointed, which is
## why it ended up aimed at the sky; the mount is driven by the aim angle
## directly and the arms are posed to meet it.
func add_weapon() -> Node3D:
	weapon_mount = Node3D.new()
	weapon_mount.name = "WeaponMount"
	# Held closer in than it was: the support hand has to be able to reach the
	# foregrip, and at 0.17 out and 0.20 forward the left arm was 65 cm from a
	# shoulder that can only manage 58.
	weapon_mount.position = Vector3(0.10, 1.36, -0.16)
	add_child(weapon_mount)
	var w := Node3D.new()
	w.name = "Carbine"
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(0.06, 0.09, 0.62), Vector3(0, 0, -0.10))
	MeshKit.box(st, Vector3(0.05, 0.16, 0.16), Vector3(0, -0.11, 0.14))
	MeshKit.box(st, Vector3(0.04, 0.06, 0.30), Vector3(0, 0.08, -0.02))
	MeshKit.box(st, Vector3(0.05, 0.12, 0.10), Vector3(0, -0.10, -0.12))
	w.add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.13, 0.13, 0.14), 0.7, 0.2)), "M"))
	w.position = Vector3.ZERO
	weapon_mount.add_child(w)
	return w

## Point the weapon where the eye is looking.
func aim_weapon(pitch_rad: float) -> void:
	if is_instance_valid(weapon_mount):
		weapon_mount.rotation = Vector3(pitch_rad, 0.0, 0.0)

## Seated, the hands closed round what they hold: `grips` [left, right]
## (world), each round `axes` of `radii`, the palm toward `palms` (`_reach`,
## `_grip_fingers`). The driver's hands on a wheel and a lever.
func pose_driving(grips: Array, axes: Array, radii: Array, palms: Array, turn := Vector2.ZERO) -> void:
	pose_seated()
	if turn != Vector2.ZERO:
		_rot(torso, -0.14 - turn.x, turn.y, 0)
	var to_torso: Transform3D = torso.global_transform.affine_inverse()
	var sc: float = global_basis.get_scale().y
	var arms: Array = [[arm_l, fore_l, 1.0, _hand_l], [arm_r, fore_r, -1.0, _hand_r]]
	for i in 2:
		var a: Array = arms[i]
		var g: Vector3 = grips[i]
		var sh_w: Vector3 = (a[0] as Node3D).global_position
		# the wrist short of the grip, back toward the shoulder: the palm
		# and the fingers round it
		var wr: Vector3 = g + (sh_w - g).normalized() * 0.085 * sc
		_reach(a[0], a[1], to_torso * wr, float(a[2]))
		var h: Dictionary = a[3]
		if h.is_empty():
			continue
		_show_fingers(h, true)
		_grip_fingers(h, g, axes[i], float(radii[i]), palms[i], false)

## Seated at an aeroplane's controls: the hands as in `pose_driving`, and the
## soles on `feet` [left, right] (world), tipped down by `press` radians each.
## `turn` is how far he leans into it and turns his shoulders (left is +).
func pose_flying(grips: Array, axes: Array, radii: Array, palms: Array, feet: Array, press: Array, turn := Vector2.ZERO) -> void:
	pose_driving(grips, axes, radii, palms, turn)
	var to_hips: Transform3D = hips.global_transform.affine_inverse()
	var flat: Basis = global_basis.orthonormalized()
	for i in 2:
		var leg: Node3D = leg_l if i == 0 else leg_r
		var shin: Node3D = shin_l if i == 0 else shin_r
		var boot: Node3D = foot_l if i == 0 else foot_r
		_two_bone(leg, shin, to_hips * (feet[i] as Vector3), LEG_1, LEG_2, Vector3(-0.12 if i == 0 else 0.12, 1.0, -0.4))
		boot.transform.basis = shin.global_basis.orthonormalized().inverse() * flat * Basis(Vector3.RIGHT, 0.5 - float(press[i]))

## How far each hand's grip is from where it was put, and each foot (world, the
## same four `pose_flying` was given): for checking the reach.
func reach_error(grips: Array, feet: Array) -> Vector4:
	var sc: float = global_basis.get_scale().y
	var out: Array = []
	for i in 2:
		# the middle of the palm lies beside the line of a grip, not on it
		var h: Dictionary = _hand_l if i == 0 else _hand_r
		out.append(maxf((h["palm"] as Node3D).global_position.distance_to(grips[i]) - 0.07 * sc, 0.0))
	for i in 2:
		out.append((foot_l if i == 0 else foot_r).global_position.distance_to(feet[i]))
	return Vector4(out[0], out[1], out[2], out[3])

## Placed by where he touches things (`Boarding`): the hips where the body is
## put, `lean` at the waist, the soles on `feet` [left, right] and the hands to
## `hands` [[where, how much of the way there from his side], ...] (world).
func pose_keyed(lean: float, feet: Array, hands: Array, delta: float) -> void:
	hips.position = Vector3(0.0, HIP_Y, 0.0)
	_rot(hips, lean * 0.35, 0, 0)
	_rot(torso, lean * 0.65, 0, 0)
	_rot(head, -lean * 0.55, 0, 0)
	var to_hips: Transform3D = hips.global_transform.affine_inverse()
	var to_torso: Transform3D = torso.global_transform.affine_inverse()
	var up: Vector3 = global_basis.y
	var flat: Basis = global_basis.orthonormalized()
	for i in 2:
		var sd: float = -1.0 if i == 0 else 1.0
		var leg: Node3D = leg_l if i == 0 else leg_r
		var shin: Node3D = shin_l if i == 0 else shin_r
		var boot: Node3D = foot_l if i == 0 else foot_r
		_two_bone(leg, shin, to_hips * ((feet[i] as Vector3) + up * SOLE), LEG_1, LEG_2,
			Vector3(sd * 0.16, 0.25, -1.0))
		boot.transform.basis = shin.global_basis.orthonormalized().inverse() * flat
		var arm: Node3D = arm_l if i == 0 else arm_r
		var fore: Node3D = fore_l if i == 0 else fore_r
		var w: float = hands[i][1]
		var side: Vector3 = arm.position + Vector3(sd * 0.05, -0.54, -0.14)
		# (what he cannot reach yet he does not hold his arm out at)
		w *= 1.0 - smoothstep(0.66, 0.90, (to_torso * (hands[i][0] as Vector3)).distance_to(arm.position))
		var at: Vector3 = side.lerp(to_torso * (hands[i][0] as Vector3), w) if w > 0.0 else side
		_two_bone(arm, fore, at, ARM_1, ARM_2, Vector3(sd * 0.7, -0.6, 0.5))
	if delta > 0.0:
		_cloth_step(delta)

func pose_seated() -> void:
	_rot(hips, 0, 0, 0)
	_rot(torso, -0.14, 0, 0)
	_rot(head, 0.05, 0, 0)
	_rot(arm_l, 1.05, 0, 0.20)
	_rot(arm_r, 1.05, 0, -0.20)
	_rot(fore_l, 0.55, 0, 0)
	_rot(fore_r, 0.55, 0, 0)
	_rot(leg_l, 1.52, 0, 0.05)
	_rot(leg_r, 1.52, 0, -0.05)
	_rot(shin_l, -1.25, 0, 0)
	_rot(shin_r, -1.25, 0, 0)

func _rot(n: Node3D, x: float, y: float, z: float) -> void:
	_moves += 1
	if is_instance_valid(n):
		n.rotation = Vector3(x, y, z)

## Where a round from `from` to `to` meets the figure as it is drawn now, and
## what part: Vector2(how hard that part takes it, how far along the line), or
## nought for a miss. Head 2.4, chest and hips 1, arms and legs 0.75.
##
## The man was an upright column with a ball on it, whatever he was doing: a
## rifle arm held out in front of him, a knee down in a crouch, a lean out
## round a corner. Rounds through any of that went through him without a mark,
## and rounds into the air beside the drawn arm hit him.
func bullet_hit(from: Vector3, to: Vector3) -> Vector2:
	if not is_instance_valid(hips) or not is_inside_tree():
		return Vector2.ZERO
	var span: float = from.distance_to(to)
	if span < 1e-4:
		return Vector2.ZERO
	var sc: float = global_basis.get_scale().y
	var best := Vector2.ZERO
	best.y = INF
	# [a, b, radius, how hard it takes it]
	var parts: Array = []
	if not lost.has("head"):
		parts.append([head.to_global(Vector3(0, 0.06, 0)), head.to_global(Vector3(0, 0.2, 0)), 0.13, 2.4, "head"])
	parts.append([torso.to_global(Vector3(0, 0.08, 0)), torso.to_global(Vector3(0, 0.42, 0)), 0.19, 1.0, "torso"])
	parts.append([hips.to_global(Vector3(0, -0.02, 0)), hips.to_global(Vector3(0, 0.12, 0)), 0.15, 1.0, "hips"])
	for pr in [[arm_l, fore_l, "fore_l", "arm_l"], [arm_r, fore_r, "fore_r", "arm_r"]]:
		var sh: Node3D = pr[0]
		var el: Node3D = pr[1]
		parts.append([sh.global_position, el.global_position, 0.065, 0.75, pr[3]])
		if not lost.has(pr[2]):
			parts.append([el.global_position, el.to_global(Vector3(0, -ARM_2, 0)), 0.06, 0.75, pr[2]])
	for pr in [[leg_l, shin_l, foot_l, "_l"], [leg_r, shin_r, foot_r, "_r"]]:
		parts.append([(pr[0] as Node3D).global_position, (pr[1] as Node3D).global_position, 0.09, 0.75, "thigh" + pr[3]])
		parts.append([(pr[1] as Node3D).global_position, (pr[2] as Node3D).global_position, 0.075, 0.75, "shin" + pr[3]])
	last_part = ""
	var surf_t := 0.0
	for p in parts:
		var pts: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
			from, to, p[0], p[1])
		if pts.size() == 2 and pts[0].distance_to(pts[1]) < float(p[2]) * sc:
			var t: float = from.distance_to(pts[0]) / span
			# the nearer part along the line takes it, the head before the
			# hand in front of it only when it is nearer
			if t < best.y - 0.002 or (absf(t - best.y) <= 0.002 and float(p[3]) > best.x):
				best = Vector2(float(p[3]), t)
				last_part = p[4]
				# where the line meets the part's surface, not its middle:
				# back along the line from the nearest point to its axis
				var rr: float = float(p[2]) * sc
				var off: float = pts[0].distance_to(pts[1])
				surf_t = t - sqrt(maxf(rr * rr - off * off, 0.0)) / span
	last_path = []
	if best.x <= 0.0:
		return Vector2.ZERO
	# what it went through once it was in him (`Organs`): from where it went
	# in, on through the depth of a man. How hard he takes it is what it
	# found there -- through the heart or the spine, or only the meat of him.
	var dir: Vector3 = (to - from) / span
	var entry: Vector3 = from.lerp(to, maxf(surf_t, 0.0))
	last_path = Organs.trace(self, entry - dir * 0.03, entry + dir * 0.75 * sc)
	last_entry = entry
	last_dir = dir
	best.x = Organs.harm(last_part, last_path)
	return best

## What the last round to find him went through inside him, in order
## (`Organs.trace`), and where and which way it went in.
var last_path: Array = []
var last_entry := Vector3.ZERO
var last_dir := Vector3.ZERO

## Where a round going `dir`, and taken to be into him at `at` (`last_entry`), breaks
## his skin, as he is drawn. `at` again if he is not somebody who is sculpted.
func skin_met(at: Vector3, dir: Vector3) -> Vector3:
	if civilian_look.is_empty() or not BodySculpt.available():
		return at
	var who: Sitting = _sitting if _sitting != null else Sitting.of(self)
	var now: Array = []
	for b in BodySculpt.all_bones(self):
		now.append((b[1] as Node3D).global_transform)
	return who.skin_met(now, at - dir * 0.25, at + dir * 0.6) if now.size() == who.rest.size() else at

## Which part the last round to find him went into (`bullet_hit`): "head",
## "torso", "hips", "arm_l", "fore_l", "thigh_r", "shin_r" and so on.
var last_part := ""

## Part `part` taken off him -- a forearm at the elbow, the head at the neck
## -- and what is left a ragged, bloody end with the bone in it. Returns where
## it was, to throw what came off from; INF if there was nothing to take.
func sever(part: String) -> Vector3:
	drop_skin()
	match part:
		"head":
			if lost.has("head") or not is_instance_valid(head):
				return Vector3.INF
			lost["head"] = true
			var at: Vector3 = head.to_global(Vector3(0, 0.12, 0))
			for c in head.get_children():
				if c is MeshInstance3D:
					_head_meshes.erase(c)
					c.queue_free()
			head.add_child(_ball(0.07, Vector3(0, 0.0, 0), BLOOD, Vector3(1.0, 0.5, 1.0)))
			head.add_child(_cap(0.022, 0.07, Vector3(0, 0.02, 0.01), BONE))
			open_up()
			return at
		"fore_l", "fore_r", "arm_l", "arm_r":
			var key: String = "fore_" + part.substr(part.length() - 1)
			var fo: Node3D = fore_l if key == "fore_l" else fore_r
			if lost.has(key) or not is_instance_valid(fo):
				return Vector3.INF
			lost[key] = true
			var at2: Vector3 = fo.to_global(Vector3(0, -0.14, 0))
			for c in fo.get_children():
				if c is Node3D:
					(c as Node3D).visible = false
			fo.add_child(_ball(0.055, Vector3.ZERO, BLOOD))
			fo.add_child(_cap(0.018, 0.08, Vector3(0, -0.035, 0), BONE))
			open_up()
			return at2
	return Vector3.INF

# ============================================================================
# The armed rig.
#
# The poses above are fixed angles: a walk is a walk whatever the ground is
# doing, and the weapon was a box bolted to the chest that the arms were posed
# to meet. Seen from outside that is a man holding a rifle. Seen from inside his
# head it is a rifle that stays where the chest is while the view goes
# somewhere else -- look up and it drops out of the bottom of the screen, bring
# the sights up and nothing comes up.
#
# So the order is turned round. The eye leads: the weapon is placed where the
# eye needs it (on the sight line when aiming, down and across the body when
# running), the hands are solved onto it, and the feet are solved onto whatever
# is actually under them. The owner says what the man is doing by setting the
# `in_` values and calls `animate` once a frame; nothing else here needs to
# know whether he is a player or an AI.
# ============================================================================

const ARM_1 := 0.30              # shoulder to elbow
const ARM_2 := 0.33              # elbow to the middle of the fist
const LEG_1 := 0.44
const LEG_2 := 0.44
const HIP_Y := 0.92
const SOLE := 0.045
## Where the eye is, in the head joint's space.
const EYE_AT := Vector3(0.0, 0.15, -0.08)

var gun: Dictionary = {}
var gun_node: Node3D = null
var muzzle: Node3D = null
var _mag: Node3D = null

## Planar velocity in the body's own frame: x to his right, y forward.
var in_move := Vector2.ZERO
var in_crouch := false
## Crouched and resting the weapon on something: metres the kneeling body has
## come up (or down) to lay it on top. See `Walker._rest_up`.
var in_rest := 0.0
## Ducking under something low over his head -- a cockpit's overhead panel,
## the curve of a fuselage -- 0 upright to 1 well bent, without going down
## into a crouch: shoulders forward, head down, knees a little soft.
var in_stoop := 0.0
var _stoop_s := 0.0
## A pump being worked after a shot, 0 to 1 (-1 not), and whether this
## reload is from empty -- which ends with the charging handle pulled.
var in_pump := -1.0
var in_reload_empty := false
## Loading by clips: this one follows another, and another follows this one --
## the bolt is not worked between them.
var in_clip_again := false
var in_clip_more := false
## Nothing in it: a launcher whose round sits out of the front of it (the
## RPG's warhead) shows the bare tube until it is loaded again.
var in_spent := false
## The weapon is laid on something (a wall top, or the ground, lying down):
## a bipod comes down onto it.
var in_mount := false
## Flat on his front.
var in_prone := false
## How far down he actually is, 0 up to 1 flat. `in_prone` is what he has
## decided; this is where the body has got to. Every part of lying down --
## the pose, where the hips are, the eye, the weapon -- was switched on
## `in_prone` itself, so a man went from his feet to his belly, and back up
## again, inside a frame or two. Getting down takes about half a second and
## getting up a little longer, by way of a knee both times.
var _prone_s := 0.0
const PRONE_DOWN := 0.55
const PRONE_UP := 0.70

## Lying down. The pose is worked back from the eye: that is where the sights
## are, so the head goes there, cheek down on the stock, the neck under it, the
## chest up off the ground as far as the neck needs, and the pelvis and legs
## out behind. It was the other way about -- a fixed pelvis, a fixed bend at
## the waist, and wherever the head came out of that -- and it came out a hand's
## breadth over the eye and ahead of it, looking down on his own scope.
const LIE_EYE := Vector3(0.0, 0.40, -0.10)
## How much the eye comes up as he looks up, propped higher on his elbows.
const LIE_RISE := 0.30
const LIE_WAIST := 0.155
const CRAWL_STROKE := 0.38
const CRAWL_PUSH := 0.56
var _crawl_ph := 0.0
var _crawl_w := 0.0
var _crawl_dir := Vector3(0.0, 0.0, -1.0)
var _crawl_side := 0.0
## The ground under his head, his hips and each foot, against his own origin.
var _lie_g := [0.0, 0.0, 0.0, 0.0]

const BodyWeight := preload("res://scripts/world/body/body_weight.gd")
const BodyRig := preload("res://scripts/world/body/body_rig.gd")
## His weight going about over his feet (`BodyWeight`), in every stance.
var weight := BodyWeight.new()
## His chest and head have real mass, and what they run into moves them
## (`BodyRig`): asked for by whoever owns him, when he is close enough to see.
var in_physical := false
var rig: BodyRig = null
## Where the rig has pushed his eye to, in his own frame.
var _rig_eye := Vector3.ZERO
var _was_down := [false, false]
## What the stride has done to the pelvis: turned, and moved.
var _stride_tip := Vector3.ZERO
var _stride_at := Vector3.ZERO

func prone_amount() -> float:
	return _prone_s * _prone_s * (3.0 - 2.0 * _prone_s)
## 0 on the ground, +1 going up, -1 coming down.
var in_air := 0
var in_pitch := 0.0
## 1 with the weapon up and ready, 0 carried low: sprinting, or nothing to do.
var in_ready := 1.0
var in_ads := 0.0
## 1 with the muzzle lifted clear of a wall in front of him.
var in_block := 0.0
## -1 leaning left round a corner, +1 right.
var in_lean := 0.0
## Blind fire from cover: x the weapon held out round the side of it (-1
## left, +1 right), y up over the top of it, with him still behind it.
var in_blind := Vector2.ZERO
## 1 with a stun grenade just gone off in front of him: bent over, his face turned away and
## -- unless he is shooting all the same -- the arm that is not on the grip over his eyes.
var in_dazed := 0.0
var _dazed_s := 0.0
## The aim's heading against his body's (radians, + left): in cover his back
## stays to the wall and the weapon goes round to where he is looking -- all
## the way, held up over his head, blind; only so far otherwise.
var in_aim_yaw := 0.0
## How far through a reload, 0 to 1, or negative when not reloading.
var in_reload := -1.0
## How many rounds this one puts in: as many as there is room for, or as he has.
## -1 for somebody who does not say.
var in_take := -1
## The aim held through a reload, 0 to 1: the weapon is kept up in front of him.
var in_kept := 0.0
## Which part of it he is at, for a weapon whose drum swings out to load
## (`drum_action.gd`): "open", "load" (once a round) or "close", `in_reload`
## being how far through that part. "" if all that is known is the whole.
var in_drum := ""
## How fast the view is turning (yaw, pitch), for the weapon to lag behind.
var in_turn := Vector2.ZERO
## The sights' wander (`Walker.sway`): yaw, pitch. The view wanders by it, and
## on the sights the weapon goes with the view.
var in_sway := Vector2.ZERO
var in_foot_ik := true

## Something the whole body is doing, start to finish: "vault" over a low
## wall, "climb" onto a high one, "grab" a weapon off the ground, "slide" out
## of a sprint. And two that last as long as they last: "seat", sat on the
## floor in an open door with his legs out over the edge (the body's origin
## is the floor at his seat), and "rope", coming down a fast rope with both
## hands on it -- `in_point` is a point on the rope, which hangs straight down
## through it, and `in_action_t` how fast he is going down it, 0 to 1. `in_action_t` runs 0 to 1 through it and `in_point` is the
## place in the world the hands are going to -- the top of the wall, the rifle.
var in_action := ""
## Going up in an ejection seat ("seat"): the weapon on its sling, and both
## hands on the handle between his knees.
var in_strapped := false
var in_action_t := 0.0
var in_point := Vector3.ZERO

## Counts footfalls. The owner watches it change and makes the noise.
var steps := 0

var _phase := 0.0
var _gait_ph := 0.0
var _ready_s := 1.0
var _kick := 0.0
var _draw := 0.0
var _hips_yaw := 0.0
var _pelvis := 0.0
var _g_l := 0.0
var _g_r := 0.0
var _sway := Vector2.ZERO
var _breath := 0.0
## Sat on the floor: how high the hips are over it, and the eye.
const SEAT_HIP := 0.13
const SEAT_EYE := 0.95
## On the rope: the body hangs this far behind it, so the hands are on it in
## front of the chest and not through it.
const ROPE_BACK := 0.36
## ...and this far to his left of it: the rope runs down past his right
## shoulder, not in front of his nose.
const ROPE_SIDE := -0.15
var _rope_ph := 0.0
var _blend: Dictionary = {}
var _step_sign := 1.0
var _eye_s := Vector3(0.0, 1.73, EYE_FWD)
var _climb_ph := 0.0
var _pull := Vector3.ZERO
## How much of the view's pitch the chest takes. Looking down he bends at the
## waist as well as the neck: with the chest held up, a rifle pointed at his
## feet pivoted about the eye and its butt swung up over his shoulder and out
## through his back.
## Looking up, likewise: he leans back into it and the shoulders come up with
## the sights. Held at a third of the view, the shoulders stayed below a rifle
## pointed at the sky, the arms could not reach it, and it was pulled down to
## them -- off the line of sight and back into the lens.
func _chest_follow(look: float) -> float:
	if look >= 0.0:
		return lerpf(0.30, 0.62, clampf(look / 1.0, 0.0, 1.0))
	return lerpf(0.30, 0.60, clampf(-look / 1.2, 0.0, 1.0))

## Leaning back to look up pivots the chest at the waist, and that swung the
## shoulders a fifth of a metre back behind an eye that stays where it is:
## the weapon, pulled in to arms that short, came back into the lens. The
## hips go forward under him by this much instead -- an arched back, the feet
## where they were -- and the shoulders come with them, under the eye and a
## little ahead of where they stand, as they are on a man aiming high. Only
## looking up: looking down the bend at the waist is what keeps the butt out
## of his back.
const SHOULDER_UP := 0.44
const ARCH_FWD := 0.15
func _shoulders_back(look: float) -> float:
	if look <= 0.0:
		return 0.0
	return SHOULDER_UP * sin(look * _chest_follow(look)) + ARCH_FWD * clampf(look, 0.0, 1.4)

## The chest the weapon is kept clear of, smoothed: see `_place_weapon`.
var _chest_s := Transform3D()
## How far the support hand has come back along the fore-end to reach it.
var _grip_slide := 0.0
## A bipod, and how far down it is: 0 folded, 1 standing on its feet.
var _bipod_n: Node3D = null
var _bipod := 0.0
## The support hand goes to the legs and flips them down (or up) in the
## first part of this; they swing in the rest.
const BIPOD_TIME := 0.7
const BIPOD_REACH := 0.4

## Swing the legs to where `_bipod` has them.
func _swing_bipod(delta: float) -> void:
	if not is_instance_valid(_bipod_n):
		return
	_bipod = move_toward(_bipod, 1.0 if (in_mount and in_reload < 0.0) else 0.0, delta / BIPOD_TIME)
	var e: float = smoothstep(BIPOD_REACH, 1.0, _bipod)
	# Down as far as the thing it is laid on, not through it: a wall top or
	# the ground under a man lying behind it stops the feet.
	var drop_ang: float = PI * 0.5
	if e > 0.0:
		var h: Vector3 = _bipod_n.global_transform * (_bipod_n.get_child(0) as Node3D).position
		var surf: float = maxf(global_position.y + _floor_under(h), Obstacles.top_at(h.x, h.z))
		var ln: float = float((_bipod_n.get_child(0) as Node3D).get_meta("len"))
		var drop: float = h.y - surf
		if drop < ln:
			drop_ang = clampf(asin(clampf(drop / ln, 0.0, 1.0)), 0.25, PI * 0.5)
	for leg in _bipod_n.get_children():
		var l := leg as Node3D
		# folded forward along the barrel, then down onto it and splayed
		l.rotation = Vector3(-drop_ang * e, 0.0, -float(l.get_meta("side")) * 0.32 * e)

## How much of the support hand is on the bipod rather than the fore-end:
## all of it while the legs are being flipped, none once they are.
func _bipod_hand() -> float:
	if not is_instance_valid(_bipod_n) or _bipod <= 0.0 or _bipod >= 1.0:
		return 0.0
	# out to the legs, flip, and back to the fore-end
	return clampf(sin(PI * _bipod) * 1.6, 0.0, 1.0)

## Where the hand takes hold of the legs, in world space.
func _bipod_grip() -> Vector3:
	var leg := _bipod_n.get_child(0) as Node3D
	return leg.global_transform * Vector3(0.012, 0.0, -float(leg.get_meta("len")) * 0.45)

## How far the support shoulder has come forward onto a long gun, 0 to 1.
var _protract := 0.0
const SHOULDER_L := Vector3(-0.25, 0.44, 0.0)
const PROTRACT := Vector3(0.05, -0.015, -0.13)
const GRIP_SLIDE_MAX := 0.20
## Where the butt of a stocked weapon sits, along the line of sight from the
## eye (negative is ahead of it): at the hip, and shouldered.
const BUTT_HIP := -0.01
const BUTT_ADS := 0.01
## How far forward of the middle of him the eye is, standing. It was 7 cm:
## the head sat square over a chest that is 25 cm through, so in first person
## the eye was over the middle of the plate carrier, the chest filled the
## bottom of the view and the shoulders came up round the camera. A man
## looking down his sights has his head forward of his chest.
const EYE_FWD := -0.19
## How far back the eye goes, looking straight up: see `_eye_target`.
const EYE_TIP_BACK := 0.09
## ...and further at a run, where the whole of him leans into it.
const EYE_RUN := 0.12
var _sh_r := Vector3.INF
var _sh_l := Vector3.INF

## Put a weapon in his hands, replacing whatever was there.
func equip(g: Dictionary, quiet := false) -> void:
	if not is_instance_valid(weapon_mount):
		weapon_mount = Node3D.new()
		weapon_mount.name = "WeaponMount"
		weapon_mount.visible = not _far_on
		add_child(weapon_mount)
	if is_instance_valid(gun_node):
		gun_node.queue_free()
	# Which of its chambers have something in them, and which have not even a fired case, is
	# as it was when he has it in his hands again. A launcher put away in the middle of being
	# loaded had, taken up again, a case in every tube without a round, and at the next reload
	# out came the lot: cases of rounds he had never fired.
	if _chambers != null:
		_emptied[String(gun["id"])] = Vector2i(_chambers.bare, posmod(_cyl_turns, GunModel.Chambers.N))
	elif not _breech.is_empty():
		_emptied[String(gun["id"])] = Vector2i(1 if _case_out else 0, 0)
	# its own copy: the table's entries are shared, and some are read-only
	gun = Firearm.seat_hand(g.duplicate())
	g = gun
	gun_node = Firearm.build(g, quiet)
	weapon_mount.add_child(gun_node)
	muzzle = gun_node.get_node("Muzzle") as Node3D
	_mag = gun_node.get_node("Mag") as Node3D
	_mag_box = AABB()
	for c in _mag.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			_mag_box = (c as MeshInstance3D).get_aabb()
	_bipod_n = gun_node.get_node_or_null("Bipod") as Node3D
	_pump_n = gun_node.get_node_or_null("Pump") as Node3D
	_slide_n = gun_node.get_node_or_null("Slide") as Node3D
	_trig_n = gun_node.get_node_or_null("Trigger") as Node3D
	_ham_n = gun_node.get_node_or_null("Hammer") as Node3D
	_bolt_n = gun_node.get_node_or_null("Bolt") as Node3D
	_recoil_n = gun_node.get_node_or_null("Recoil") as Node3D
	_bolt_home = _bolt_n.position if _bolt_n != null else Vector3.ZERO
	_rounds_mm = _mag.get_node_or_null("Rounds") as MultiMeshInstance3D
	_shot_at = -1.0
	_fired = 0
	_mag_fresh = false
	_crane_n = gun_node.get_node_or_null("Crane") as Node3D
	_cyl_n = gun_node.get_node_or_null("Crane/Cylinder") as Node3D
	var was: Vector2i = _emptied.get(String(g["id"]), Vector2i.ZERO)
	_cyl_turns = was.y
	_rev_out = false
	_rev_in = false
	_chambers = GunModel.Chambers.new(_cyl_n, was.x) if _cyl_n != null and _cyl_n.has_node(^"Cases") else null
	_drum = GunModel.DrumAction.new(gun_node, _chambers) if g.get("swing_drum", false) else null
	_breech = []
	if g.get("break", false) and _crane_n != null:
		_case_out = was.x == 1
		for m: Mesh in [GunModel.DrumAction.Model.grenade(), GunModel.DrumAction.Model.spent_case()]:
			var mi := MeshKit.mi(m, "InBreech")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = BREECH
			mi.visible = false
			_crane_n.add_child(mi)
			_breech.append(mi)
	_held_item(g)
	_bipod = 0.0
	_draw = 1.0
	_rear_high = gun_node.get_meta(&"rear", -INF)

## See `GunModel._rear_at_eye`; -INF for a weapon with nothing up there.
var _rear_high := -INF
## How far in front of the eye the nearest of that has to stay.
const EYE_RELIEF := 0.05

func has_gun() -> bool:
	return is_instance_valid(gun_node)

# ------------------------------------------------------------------ knife
var _knife: MeshInstance3D = null

## The knife in the support hand, out only while it is being used.
func _show_knife(yes: bool) -> void:
	if not yes:
		if _knife != null and is_instance_valid(_knife):
			_knife.visible = false
		return
	if _knife == null or not is_instance_valid(_knife):
		var st := MeshKit.begin()
		# grip in the fist, guard, and the blade on past the fingers
		MeshKit.box(st, Vector3(0.024, 0.11, 0.030), Vector3(0, -0.02, 0))
		MeshKit.box(st, Vector3(0.05, 0.012, 0.034), Vector3(0, -0.08, 0))
		var blade := MeshKit.begin()
		MeshKit.prism(blade, PackedVector2Array([Vector2(-0.014, -0.086), Vector2(0.016, -0.086),
			Vector2(0.012, -0.22), Vector2(-0.002, -0.27), Vector2(-0.014, -0.23)]),
			Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), PackedFloat32Array([0.003, 0.003, 0.002, 0.001, 0.002]))
		var m := MeshKit.finish(st, MeshKit.mat(Color(0.10, 0.10, 0.10), 0.7, 0.1))
		blade.commit(m)
		m.surface_set_material(1, MeshKit.mat(Color(0.55, 0.56, 0.58), 0.25, 0.9))
		_knife = MeshInstance3D.new()
		_knife.mesh = m
		_knife.name = "Knife"
		var palm: Node3D = (_hand_l.get("palm") as Node3D) if not _hand_l.is_empty() else null
		if palm != null and is_instance_valid(palm):
			palm.add_child(_knife)
			_knife.position = Vector3(0, -0.03, 0.0)
		else:
			fore_l.add_child(_knife)
			_knife.position = Vector3(0, -0.33, 0.0)
	_knife.visible = true

# ------------------------------------------------------------------ hit
## How a hit moves him: the chest (pitch, twist, roll), the head and the hips,
## each a spring knocked by the hit and settling back where the pose has it.
## Nothing else in the rig knows about it -- the pose is worked out as ever and
## this is put on top -- so a man takes a round mid-stride, on the sights or
## reloading, and goes on with what he was doing.
var _fl := Vector3.ZERO
var _fl_v := Vector3.ZERO
var _flh := Vector3.ZERO
var _flh_v := Vector3.ZERO
var _flp := Vector3.ZERO
var _flp_v := Vector3.ZERO
const FL_K := 150.0              # the chest's spring: back in about a third of a second
const FL_C := 12.0
const FLH_K := 230.0             # the neck's, quicker
const FLH_C := 15.0
const FLP_K := 110.0             # the hips', a stagger
const FLP_C := 12.0

## Knocked: `push` the way it shoved him, in the world; `at_h` how high on
## him it landed, metres over his feet; `force` from a graze (0.2) to a
## heavy round in the chest or a blast close by (1 and over).
func flinch(push: Vector3, at_h: float, force: float) -> void:
	var l: Vector3 = global_transform.basis.orthonormalized().inverse() * push
	l.y = 0.0
	l = l.normalized() if l.length() > 0.01 else Vector3(0, 0, 1)
	force = clampf(force, 0.0, 1.6)
	var low: bool = at_h < 0.9
	var on_head: bool = at_h > 1.5
	var chest: float = 0.45 if low else 1.0
	# the top of him goes the way he was pushed, and one shoulder first
	_fl_v += Vector3(l.z * 7.5 * chest, randf_range(-3.5, 3.5) * chest, -l.x * 6.0 * chest) * force
	# the head snaps with a round to it, and lags a little behind the chest
	# when the chest goes
	if on_head:
		_flh_v += Vector3(l.z * 16.0, randf_range(-7.0, 7.0), -l.x * 12.0) * force
	else:
		_flh_v += Vector3(-l.z * 2.5, randf_range(-2.0, 2.0), l.x * 2.5) * force
	# a leg knocked out from under him drops the hips; the rest shove them
	_flp_v += (Vector3(l.x, 0.0, l.z) * (1.1 if low else 0.55) + Vector3(0, -1.3 if low else -0.35, 0)) * force
	_kick = minf(_kick + 0.5 * force, 1.6)

## One step of the springs; false once they have all settled.
func _flinch_step(delta: float) -> bool:
	if _fl == Vector3.ZERO and _fl_v == Vector3.ZERO and _flh == Vector3.ZERO \
			and _flh_v == Vector3.ZERO and _flp == Vector3.ZERO and _flp_v == Vector3.ZERO:
		return false
	var n: int = maxi(1, ceili(delta / 0.016))
	var h: float = delta / float(n)
	for i in n:
		_fl_v += (-FL_K * _fl - FL_C * _fl_v) * h
		_fl += _fl_v * h
		_flh_v += (-FLH_K * _flh - FLH_C * _flh_v) * h
		_flh += _flh_v * h
		_flp_v += (-FLP_K * _flp - FLP_C * _flp_v) * h
		_flp += _flp_v * h
	_fl = _fl.clamp(Vector3(-0.6, -0.5, -0.5), Vector3(0.6, 0.5, 0.5))
	_flh = _flh.clamp(Vector3(-0.7, -0.6, -0.6), Vector3(0.7, 0.6, 0.6))
	_flp = _flp.clamp(Vector3(-0.25, -0.30, -0.25), Vector3(0.25, 0.05, 0.25))
	if _fl.length() + _fl_v.length() * 0.05 + _flh.length() + _flh_v.length() * 0.05 \
			+ _flp.length() + _flp_v.length() * 0.05 < 0.002:
		_fl = Vector3.ZERO
		_fl_v = Vector3.ZERO
		_flh = Vector3.ZERO
		_flh_v = Vector3.ZERO
		_flp = Vector3.ZERO
		_flp_v = Vector3.ZERO
	return true

## The shot going off: the weapon comes back into the shoulder and settles.
func kick(amount: float) -> void:
	_kick = minf(_kick + amount, 1.6)
	_shot_at = _clock
	_cyl_turns += 1
	_fired += 1
	match _action():
		"auto":
			_eject()
		"bolt":
			# when the bolt comes back (`_bolt_worked`)
			_eject_in = BOLT_AT + _bolt_span() * 0.46
		"pump":
			# when the pump reaches the back of its stroke (`_tick_eject`);
			# a man with no pump worked (an AI, a ghost) throws it anyway
			_eject_in = 0.30
			_pump_was = -1.0

## How the spent case comes out: "auto" with the shot, "bolt" or "pump" when
## the action is worked, "" not at all -- a launcher, a flamethrower, a drum
## of grenades that are fired from where they sit.
func _action() -> String:
	# a revolver keeps its empties until it is opened (`_work_revolver`)
	if gun.has("launcher") or gun.get("flame", false) or gun.get("revolver", false):
		return ""
	var cyc := String(gun.get("cycle", "pump" if gun.get("shells", false) else ""))
	if cyc == "pump" or cyc == "bolt":
		return cyc
	return "" if gun.get("shells", false) else "auto"

var _eject_in := -1.0
## How fast he is going, smoothed: a case keeps it as it leaves.
var _vel_s := Vector3.ZERO
var _last_at := Vector3.INF
var _pump_was := -1.0
## Spent cases are thrown only this close to the camera.
const EJECT_NEAR := 35.0

func _tick_eject(delta: float) -> void:
	if _eject_in < 0.0:
		_pump_was = in_pump
		return
	_eject_in -= delta
	# a worked pump throws the hull as it comes to the back
	var pumped: bool = in_pump >= 0.45 and _pump_was < 0.45 and _pump_was >= 0.0
	_pump_was = in_pump
	if pumped or _eject_in <= 0.0:
		_eject_in = -1.0
		_eject()

## The ejection port: the right side of the receiver, a little ahead of the
## grip; on a pistol, the slide.
func _port() -> Vector3:
	if gun.get("hand", false):
		return Vector3(0.016, 0.020, -0.025)
	return Vector3(0.028, 0.010, -0.035)

func _eject() -> void:
	if not has_gun() or not is_inside_tree() or not visible:
		return
	var vp := get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null or cam.global_position.distance_squared_to(global_position) > EJECT_NEAR * EJECT_NEAR:
		return
	var gx: Transform3D = gun_node.global_transform
	var gb: Basis = gx.basis.orthonormalized()
	var at: Vector3 = gx * _port()
	var id := String(gun.get("id", ""))
	var size: Vector3
	var col := Color(0.80, 0.62, 0.30)
	var hull: Mesh = null
	if Firearm.shell_gun(gun):
		size = Vector3.ONE
		col = Firearm.shell_col(gun)
		hull = GunModel.shotshell(col)
	else:
		size = Firearm.case_size(id)
	# out to the right, up a little and a little back, never quite the same
	var v: Vector3 = gb * Vector3(randf_range(1.6, 2.6), randf_range(1.2, 2.0),
		randf_range(0.4, 1.0))
	if id == "minigun":
		v = gb * Vector3(randf_range(-0.3, 0.3), -randf_range(1.5, 2.5), 0.3)
	# Standing in an interior (a hold, a cabin) the case lands on its floor,
	# in its frame: the man's speed is then the aircraft's, which the case
	# shares without being given it.
	var frame: Node3D = null
	var up_n: Node = get_parent()
	while up_n != null and up_n is Node3D:
		if up_n.has_meta("walk"):
			frame = up_n
			break
		up_n = up_n.get_parent()
	if frame == null:
		# and the way the man was going
		v += _vel_s
	Effects.casing(get_tree().current_scene, at, v, gb * Basis(Vector3.UP, randf_range(-0.4, 0.4)),
		size, col, frame, floor_fn if frame == null else Callable(), hull)

func muzzle_pos() -> Vector3:
	return muzzle.global_position if is_instance_valid(muzzle) \
		else global_transform * Vector3(0.1, 1.4, -0.6)

## Where he is looking from.
##
## Not the head joint. The head rides the torso and the torso rides the gait,
## so an eye fixed in it comes down with every footfall and swings with every
## counter-rotation of the shoulders -- and the weapon, which is placed from
## the eye, shook in step whenever he walked with the sights up. The eye is a
## steady point for the stance he is in; the body moves underneath it and the
## arms take up the difference, which is what a man holding a rifle on a
## target while he walks is doing with his own.
func eye_pos() -> Vector3:
	return global_transform * _eye_s

func _eye_target() -> Vector3:
	# over, up and down for something: there the body really is leading
	if in_action in ["vault", "climb", "wall", "ladder", "grab"]:
		return global_transform.affine_inverse() * (head.global_transform * EYE_AT)
	var e := Vector3(0.0, 1.73, EYE_FWD)
	if in_action == "seat":
		return Vector3(0.0, SEAT_EYE, EYE_FWD)
	if in_action == "rope":
		return Vector3(ROPE_SIDE, 1.73, EYE_FWD + ROPE_BACK)
	if in_action == "slide":
		e = Vector3(0.0, 0.80, -0.05)
	elif in_crouch:
		e = Vector3(0.0, 1.34 + in_rest, EYE_FWD - 0.06)
	else:
		# (not on the sights: the eye is where the weapon is placed from)
		e.z -= EYE_RUN * clampf((in_move.length() - 3.0) / 4.0, 0.0, 1.0) \
			* (1.0 - clampf(in_ads, 0.0, 1.0))
	# Looking steeply up the head tips back on the neck and the eye goes
	# back with it, over the shoulders: held where it was, the weapon pulled
	# in to his arms ended a few centimetres from it.
	e.z += EYE_TIP_BACK * smoothstep(0.6, 1.35, in_pitch) * (1.0 - prone_amount())
	# the eye goes down with the body, not ahead of it
	e = e.lerp(_lie_eye(), prone_amount())
	e.x += in_lean * 0.26
	e.y -= absf(in_lean) * 0.04
	# bent under a low ceiling the eye goes down and forward with the head
	e.y -= STOOP_EYE_DOWN * _stoop_s
	e.z -= STOOP_EYE_FWD * _stoop_s
	return e

## Stepping. Each foot is planted and the body goes over it, then it is
## lifted and carried through to land ahead -- ahead along whichever way he
## is going, so a step sideways is a step sideways and backwards is
## backwards. Laid out in his own frame and put on the legs with the knee
## IK; `_plant_feet` then fits them to the ground (or a stair's treads).
##
## One phase drives all of it -- the legs, the pelvis, the shoulders, the
## arms -- so nothing swings out of time with the feet. A planted foot goes
## back under him at exactly the speed he goes forward, so it does not skate:
## how long it is down for (`duty`) is what makes a walk, a jog and a run.
var _step_ph := 0.0
var _step_dir := Vector3(0.0, 0.0, -1.0)
## 0 standing to 1 under way: how much of the stride's swing is on the body.
var _loco := 0.0
## What the pelvis has to come down for the planted foot to be reached.
var _drop := 0.0
var _foot_pitch := [0.0, 0.0]
var _foot_yaw := [0.0, 0.0]
var _proc_on := false
var _lock_on := false
## The stride's numbers this frame, for the upper body.
var _gait_k := {"jog": 0.0, "run": 0.0, "duty": 0.6, "fwd": 1.0}
## How far down the hips come crouched, which the feet are raised by here
## so that `_plant_feet` lowers the body to meet them.
const CROUCH_DROP := 0.27
## Where the hip joints are in the hips' frame, and the leg's reach with the
## knee never quite locked.
const HIP_AT := Vector3(0.11, -0.04, 0.0)
const REACH := (LEG_1 + LEG_2) * 0.985

func _procedural_legs(delta: float, speed: float) -> void:
	var lm := Vector3(in_move.x, 0.0, -in_move.y)
	if lm.length() < 0.05:
		return
	_proc_on = true
	# turned by its angle: a slerp from straight ahead to straight back has no
	# way round to go, and he backed away on feet still stepping forwards
	var a_now: float = atan2(_step_dir.x, -_step_dir.z)
	var a_want: float = atan2(lm.x, -lm.z)
	var a_new: float = lerp_angle(a_now, a_want, _k(delta, 9.0))
	_step_dir = Vector3(sin(a_new), 0.0, -cos(a_new))
	var jog: float = clampf((speed - 2.4) / 1.4, 0.0, 1.0)
	var run: float = clampf((speed - 4.8) / 2.4, 0.0, 1.0)
	var fwd_part: float = maxf(-_step_dir.z, 0.0)
	# steps a second: brisker the faster he goes, a little slower crouched
	var cad: float = clampf(1.65 + 0.27 * speed, 1.8, 3.4) * (0.86 if in_crouch else 1.0) \
		* lerpf(1.3, 1.0, fwd_part) * lerpf(1.0, 0.72, shamble)
	var cyc: float = speed * 2.0 / cad          # ground covered in a cycle (two steps)
	# the planted foot can only go so far under him before the leg runs out;
	# past that he is in the air between steps, which is a jog
	# (sideways the legs open across him, which is less room than fore and aft)
	var reach_run: float = (0.95 if in_crouch else 0.74) * lerpf(0.62, 1.0, fwd_part)
	var duty: float = clampf(minf(lerpf(0.62, 0.38, jog), reach_run / maxf(cyc, 0.01)), 0.13, 0.66)
	var span: float = duty * cyc                # how far a planted foot goes under him
	_step_ph = fposmod(_step_ph + delta * cad * 0.5, 1.0)
	_gait_ph = _step_ph * TAU
	_gait_k = {"jog": jog, "run": run, "duty": duty, "fwd": fwd_part}
	var lift_h: float = (lerpf(0.07, 0.15, jog) + 0.08 * run) * (0.8 if in_crouch else 1.0) \
		* lerpf(1.0, 0.55, shamble)
	var raise: float = CROUCH_DROP if in_crouch else 0.0
	var width: float = lerpf(0.105, 0.08, jog) + 0.05 * shamble
	var tgt: Array = [Vector3.ZERO, Vector3.ZERO]
	var down: Array = [false, false]
	for i in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var c: float = fposmod(_step_ph + 0.5 * float(i), 1.0)
		var rel: float
		var up := 0.0
		var pitch := 0.0
		var back := 0.0
		if c < duty:
			var s: float = c / duty
			rel = lerpf(0.5, -0.5, s)
			down[i] = true
			# walking, the heel comes up and he rolls off the toe; running
			# he is on the ball of the foot throughout
			var heel: float = smoothstep(0.62, 1.0, s) * (1.0 - jog * 0.7)
			up = 0.085 * heel
			pitch = -0.55 * heel - 0.12 * run
		else:
			var u: float = (c - duty) / (1.0 - duty)
			rel = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, u))
			up = lift_h * sin(PI * pow(u, 0.8))
			# a runner's heel comes up behind him before the knee drives through
			# (high: low behind him, with the knee bent forward, he knelt)
			var heel_up: float = maxf(run, jog * 0.45) * sin(PI * clampf(u / 0.6, 0.0, 1.0))
			back = heel_up * 0.10
			up += heel_up * 0.42
			# toe down as it leaves, toe up to land on the heel
			pitch = lerpf(-0.55 + 0.25 * jog, 0.22 * (1.0 - jog), smoothstep(0.05, 0.9, u))
			up += 0.02 * maxf(pitch, 0.0)
		# Going sideways each foot keeps to its own side, out as far as its
		# share of the step needs, so they close up and open out again -- a
		# shuffle -- and never cross. Held to its side instead, the trailing
		# foot was dragged along the ground.
		if limp != 0.0 and side == limp:
			# the bad leg: scuffed along, toe down, hardly lifted
			up *= 0.3
			pitch = minf(pitch, 0.0) * 0.4 - 0.15 * shamble
		var lane: float = maxf(width, 0.05 + span * 0.5 * absf(_step_dir.x))
		var p := Vector3(side * lane, SOLE + raise + up, 0.0) + _step_dir * (rel * span - back)
		tgt[i] = p
		_foot_pitch[i] = pitch
	# The pelvis goes down as far as the planted leg needs to reach its foot
	# -- lowest with the feet apart, highest passing over the one foot, which
	# is the rise and fall of a walk -- and a runner sinks onto each landing.
	var need := 0.0
	for i in 2:
		if not down[i]:
			continue
		var p: Vector3 = tgt[i]
		var hip := Vector3(HIP_AT.x * (-1.0 if i == 0 else 1.0), HIP_Y + HIP_AT.y, 0.0)
		var horiz: float = Vector2(p.x - hip.x, p.z - hip.z).length()
		var v_need: float = sqrt(maxf(REACH * REACH - horiz * horiz, 0.04))
		need = maxf(need, (hip.y - p.y) - v_need)
		var c: float = fposmod(_step_ph + 0.5 * float(i), 1.0)
		need = maxf(need, 0.0) + 0.035 * jog * sin(PI * c / duty)
	# Crouched there is leg to spare and nothing above asks for any of it: he
	# went along at one height as though on rails. He still sinks between
	# steps and comes up over each foot.
	if in_crouch:
		need += 0.030 * (0.5 - 0.5 * cos(2.0 * TAU * (_step_ph - duty * 0.5)))
	_drop = lerpf(_drop, need, _k(delta, 30.0))
	for i in 2:
		if down[i] and not _was_down[i]:
			weight.land(-1.0 if i == 0 else 1.0, clampf(jog * 0.5 + run * 0.5, 0.0, 1.0),
				absf(in_move.y) / maxf(in_move.length(), 0.01))
		_was_down[i] = down[i]
	hips.position.y = HIP_Y - _drop
	_loco_body(_loco)
	_weigh(delta)
	var to_hips := hips.transform.affine_inverse()
	_two_bone(leg_l, shin_l, to_hips * (tgt[0] as Vector3), LEG_1, LEG_2, Vector3(-0.14, 0.0, -1.0))
	_two_bone(leg_r, shin_r, to_hips * (tgt[1] as Vector3), LEG_1, LEG_2, Vector3(0.14, 0.0, -1.0))
	# what the pose blend carries on from when he stops
	for n in [leg_l, leg_r, shin_l, shin_r]:
		_blend[n] = (n as Node3D).quaternion

## The stride on the top half, `w` of it: the pelvis over the planted foot,
## dropping on the side that is swinging and turning with the leg that is
## coming through; the shoulders turning back against it; the arms swinging
## against the legs; a lean into the way he is going.
func _loco_body(w: float) -> void:
	if w < 0.005:
		return
	var jog: float = _gait_k["jog"]
	var run: float = _gait_k["run"]
	var duty: float = _gait_k["duty"]
	var fwd: float = _gait_k["fwd"]
	var u: float = _step_ph
	var over_l: float = cos(TAU * (u - duty * 0.5))     # 1 over the left foot, -1 the right
	# over the foot that is holding him up, and down on the side that is not
	var sway: float = -lerpf(0.034, 0.018, jog) * over_l * w
	var roll: float = -lerpf(0.065, 0.055, jog) * over_l * w
	var yaw: float = -lerpf(0.10, 0.17, jog) * fwd * cos(TAU * u) * w
	var lean: float = (0.03 + 0.06 * jog + 0.06 * run) * lerpf(0.4, 1.0, fwd) * w
	var steady: bool = has_gun() and _ready_s > 0.5
	if steady:
		lean *= 0.6
	var axis: Vector3 = Vector3.UP.cross(_step_dir)
	hips.position.x += sway
	var tilt := Basis.IDENTITY
	if axis.length() > 0.01:
		tilt = Basis(axis.normalized(), lean)
	hips.transform.basis = tilt * Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * hips.transform.basis
	_stride_tip = Vector3(0.0, yaw, roll)
	_stride_at = Vector3(sway, 0.0, 0.0)
	# The shoulders against the hips: square to the front with a rifle up.
	# Nearly. Turned back by exactly what the hips had turned they never moved
	# at all; a share of it gets through (more of it late, by `BodyWeight`),
	# and next to none on the sights.
	var keep: float = lerpf(0.80, 0.97, clampf(in_ads, 0.0, 1.0))
	torso.transform.basis = Basis(Vector3.UP, -yaw * (keep if steady else 1.7)) \
		* Basis(Vector3.BACK, -roll * keep) * torso.transform.basis
	# (the neck takes out most of what the shoulders are left with)
	head.transform.basis = Basis(Vector3.BACK, -roll * (1.0 - keep) * 0.7) * head.transform.basis
	if not has_gun():
		var amp: float = lerpf(0.32, 0.75, jog) * fwd * w
		var sw_l: float = -cos(TAU * u) * amp
		arm_l.rotation.x += sw_l
		arm_r.rotation.x -= sw_l
		fore_l.rotation.x += maxf(sw_l, 0.0) * 0.6 + jog * 0.7 * w
		fore_r.rotation.x += maxf(-sw_l, 0.0) * 0.6 + jog * 0.7 * w

## Standing: each foot stays where it was put while he turns or shifts over
## it, and when it has been left too far behind -- turned on the spot, or
## just stopped from a walk -- it is picked up and put down where it belongs,
## one foot at a time. Held where he stands (`_ref_xf`), so a man standing in
## a flying aircraft's hold keeps his feet on its floor.
var _lock: Array = [null, null]
var _lock_yaw := [0.0, 0.0]
var _lock_t := [-1.0, -1.0]
var _lock_from: Array = [Vector3.ZERO, Vector3.ZERO]
var _lock_from_yaw := [0.0, 0.0]

func _ref_xf() -> Transform3D:
	var p := get_parent()
	if p is Node3D and p.get_parent() is Node3D:
		return (p.get_parent() as Node3D).global_transform
	return Transform3D.IDENTITY

func _clear_locks() -> void:
	_lock = [null, null]
	_lock_t = [-1.0, -1.0]

func _idle_feet(delta: float) -> void:
	if not is_inside_tree():
		return
	_lock_on = true
	var ref: Transform3D = _ref_xf()
	var to_body: Transform3D = global_transform.affine_inverse() * ref
	var to_ref: Transform3D = ref.affine_inverse() * global_transform
	var body_yaw: float = (ref.basis.orthonormalized().inverse() * global_transform.basis.orthonormalized()).get_euler().y
	var armed: bool = has_gun()
	var rests: Array = [Vector3(-0.13, SOLE, -0.14), Vector3(0.14, SOLE, 0.10)] if armed \
		else [Vector3(-0.11, SOLE, 0.0), Vector3(0.11, SOLE, 0.0)]
	var feet: Array = [foot_l, foot_r]
	var inv := global_transform.affine_inverse()
	var to_hips := hips.transform.affine_inverse()
	for i in 2:
		var rest: Vector3 = rests[i]
		if _lock[i] == null:
			# from where the foot is now, so a stop finishes its step
			var now: Vector3 = inv * (feet[i] as Node3D).global_position
			now.y = SOLE
			_lock[i] = to_ref * now
			_lock_yaw[i] = body_yaw
			_lock_t[i] = -1.0
		var lb: Vector3 = to_body * (_lock[i] as Vector3)
		if lb.distance_to(rest) > 0.9:
			_lock[i] = to_ref * rest
			_lock_yaw[i] = body_yaw
			lb = rest
		var fy: float = wrapf(float(_lock_yaw[i]) - body_yaw, -PI, PI)
		if _lock_t[i] < 0.0:
			var off: float = Vector2(lb.x - rest.x, lb.z - rest.z).length()
			if (off > 0.12 or absf(fy) > 0.5) and _lock_t[1 - i] < 0.0:
				_lock_t[i] = 0.0
				_lock_from[i] = _lock[i]
				_lock_from_yaw[i] = _lock_yaw[i]
		var target: Vector3 = Vector3(lb.x, rest.y, lb.z)
		var pitch := 0.0
		if _lock_t[i] >= 0.0:
			_lock_t[i] = float(_lock_t[i]) + delta / 0.24
			var s: float = smoothstep(0.0, 1.0, minf(float(_lock_t[i]), 1.0))
			var from_b: Vector3 = to_body * (_lock_from[i] as Vector3)
			target = Vector3(lerpf(from_b.x, rest.x, s), rest.y + sin(PI * s) * 0.07, lerpf(from_b.z, rest.z, s))
			fy = lerp_angle(wrapf(float(_lock_from_yaw[i]) - body_yaw, -PI, PI), 0.0, s)
			pitch = -0.25 * sin(PI * s)
			if float(_lock_t[i]) >= 1.0:
				_lock[i] = to_ref * rest
				_lock_yaw[i] = body_yaw
				_lock_t[i] = -1.0
				fy = 0.0
		_foot_yaw[i] = fy
		_foot_pitch[i] = pitch
		if i == 0:
			_two_bone(leg_l, shin_l, to_hips * target, LEG_1, LEG_2, Vector3(-0.14, 0.0, -1.0))
		else:
			_two_bone(leg_r, shin_r, to_hips * target, LEG_1, LEG_2, Vector3(0.14, 0.0, -1.0))
	for n in [leg_l, leg_r, shin_l, shin_r]:
		_blend[n] = (n as Node3D).quaternion

## Where the eye is, lying down.
func _lie_eye() -> Vector3:
	return LIE_EYE + Vector3(0.0, LIE_RISE * sin(clampf(in_pitch, 0.0, 1.3)) + float(_lie_g[0]), 0.0)

## His weight on the pelvis, the chest and the head (`BodyWeight`), over the
## pose and before the legs are put to the ground under it.
func _weigh(delta: float) -> void:
	weight.step(delta, Vector3(in_move.x, 0.0, -in_move.y), global_rotation.y, _stride_tip, _stride_at)
	if in_action != "" or in_air != 0:
		return
	# the sights are held still by the arms and the neck, not by the legs:
	# the hips go on moving, and less of it comes up him
	var up_k: float = lerpf(1.0, 0.35, clampf(in_ads, 0.0, 1.0))
	hips.position += Vector3(weight.pelvis.x, 0.0, weight.pelvis.z)
	hips.transform.basis = Basis.from_euler(weight.tip) * hips.transform.basis
	torso.transform.basis = Basis.from_euler(weight.chest * up_k) * torso.transform.basis
	head.transform.basis = Basis.from_euler(weight.head * up_k) * head.transform.basis

## Flat on his front, `w` of the way there: see `LIE_EYE`. Moving, he goes on
## his elbows and the insides of his knees: a leg is drawn up beside him, its
## foot stays where it is on the ground, and he is pushed past it -- the hips
## coming up off that leg and over onto the other, and the chest after them.
func _lie(delta: float, look: float, speed: float, w: float) -> void:
	var going: bool = speed > 0.15 and w > 0.9
	_crawl_w = lerpf(_crawl_w, 1.0 if going else 0.0, _k(delta, 6.0))
	if going:
		var d := Vector3(in_move.x, 0.0, -in_move.y).normalized()
		_crawl_dir = _crawl_dir.lerp(d, _k(delta, 8.0))
		if _crawl_dir.length() < 0.1:
			_crawl_dir = d
		_crawl_ph = fposmod(_crawl_ph + delta * speed * CRAWL_PUSH / CRAWL_STROKE, 1.0)
		_gait_ph = _crawl_ph * TAU
		var pushing: float = -1.0 if _crawl_ph < 0.5 else 1.0
		if pushing != _crawl_side:
			_crawl_side = pushing
			weight.shove(pushing, clampf(speed, 0.3, 1.2))
	else:
		_crawl_side = 0.0
	var over: float = sin(TAU * _crawl_ph) * _crawl_w          # +1 pushing with the left
	var heave: float = absf(sin(TAU * _crawl_ph)) * _crawl_w
	_stride_tip = Vector3(0.0, -0.11 * over, -0.13 * over)
	_stride_at = Vector3(0.038 * over, 0.020 * heave, 0.0)
	weight.step(delta, Vector3(in_move.x, 0.0, -in_move.y), global_rotation.y, _stride_tip, _stride_at)
	var ads: float = clampf(in_ads, 0.0, 1.0)
	var up_k: float = lerpf(1.0, 0.35, ads)

	# the ground he is lying on, which is not flat
	var inv: Transform3D = global_transform.affine_inverse()
	if in_foot_ik and is_inside_tree():
		var spots: Array = [Vector3(0.0, 0.0, LIE_EYE.z), Vector3(0.0, 0.0, 0.65),
			Vector3(-0.2, 0.0, 1.4), Vector3(0.2, 0.0, 1.4)]
		for i in 4:
			_lie_g[i] = lerpf(float(_lie_g[i]), _floor_under(global_transform * (spots[i] as Vector3)), _k(delta, 10.0))
	else:
		for i in 4:
			_lie_g[i] = lerpf(float(_lie_g[i]), 0.0, _k(delta, 10.0))

	# the head, where the eye is, tipped over onto the stock
	var long_gun: bool = has_gun() and not gun.get("hand", false)
	var cheek: float = -0.16 * (ads if long_gun else 0.0)
	var hb: Basis = Basis(Vector3.RIGHT, clampf(look, -0.6, 1.0)) * Basis(Vector3.BACK, cheek) \
		* Basis.from_euler(weight.head * up_k)
	var neck: Vector3 = _eye_s - hb * EYE_AT + weight.lag * up_k
	# The waist: behind the neck by the length of the back, as low as he lies.
	# Off to the left of the line of sight, which is what brings the shoulder
	# in behind the butt.
	var drop: Vector3 = _stride_at + weight.pelvis * Vector3(1.0, 1.0, 1.4)
	var waist := Vector3(neck.x - (0.13 if long_gun else 0.0) + drop.x,
		LIE_WAIST + float(_lie_g[1]) + maxf(drop.y, -0.03), 0.0)
	var side_y: Vector2 = Vector2(waist.x - neck.x, waist.y - neck.y).limit_length(BACK * 0.9)
	waist = neck + Vector3(side_y.x, side_y.y, sqrt(BACK * BACK - side_y.length_squared()) + drop.z)
	var tb: Basis = _prone_basis(neck - waist) \
		* Basis(Vector3.UP, (_stride_tip.z * SPINE_ROLL + weight.chest.z) * up_k)
	# the pelvis, flat behind it, turned and rolled by the leg that is pushing
	var back_dir: Vector3 = Vector3(neck.x - waist.x, 0.03, neck.z - waist.z).normalized()
	back_dir = Basis(Vector3.UP, _stride_tip.y + weight.tip.y) * back_dir
	var pb: Basis = _prone_basis(back_dir) * Basis(Vector3.UP, _stride_tip.z + weight.tip.z)
	var hip_at: Vector3 = waist - pb * WAIST_AT

	var pq := pb.get_rotation_quaternion()
	var tq := (pb.inverse() * tb).get_rotation_quaternion()
	var hq := (tb.inverse() * hb).get_rotation_quaternion()
	hips.position = hips.position.lerp(hip_at, w)
	hips.quaternion = hips.quaternion.slerp(pq, w)
	torso.quaternion = torso.quaternion.slerp(tq, w)
	head.quaternion = head.quaternion.slerp(hq, w)

	# the legs, from a pelvis that has already moved
	var to_hips: Transform3D = hips.transform.affine_inverse()
	var long_way: float = absf(_crawl_dir.z)
	for i in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var c: float = fposmod(_crawl_ph + 0.5 * float(i), 1.0)
		var rel: float
		var out := 0.0
		if c < CRAWL_PUSH:
			rel = 0.5 - c / CRAWL_PUSH
		else:
			var u: float = (c - CRAWL_PUSH) / (1.0 - CRAWL_PUSH)
			rel = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, u))
			out = sin(PI * u)
		# drawn up it lies out to the side, knee wide; pushed out, behind him
		# (from where the hips lie, not from where this push has put them: a
		# foot on the ground does not move because the hips did)
		var rest := Vector3((-0.17 if long_gun else 0.0) + side * 0.20, 0.07 + float(_lie_g[2 + i]),
			LIE_EYE.z + 1.60)
		var foot: Vector3 = rest + Vector3(side * (0.05 + 0.05 * out) * _crawl_w, 0.03 * out * _crawl_w,
			-0.22 * _crawl_w * long_way) + _crawl_dir * rel * CRAWL_STROKE * _crawl_w * lerpf(0.55, 1.0, long_way)
		var leg: Node3D = leg_l if i == 0 else leg_r
		var shin: Node3D = shin_l if i == 0 else shin_r
		var lq: Quaternion = leg.quaternion
		var sq: Quaternion = shin.quaternion
		_two_bone(leg, shin, to_hips * foot, LEG_1, LEG_2,
			to_hips.basis * Vector3(side, -0.12, -0.15))
		leg.quaternion = lq.slerp(leg.quaternion, w)
		shin.quaternion = sq.slerp(shin.quaternion, w)
		# the toe out behind, the instep down
		var f: Node3D = foot_l if i == 0 else foot_r
		f.quaternion = f.quaternion.slerp(Quaternion(Vector3.RIGHT, -1.2), w)
	if going and w >= 1.0:
		for n in [leg_l, leg_r, shin_l, shin_r]:
			_blend[n] = (n as Node3D).quaternion
	_lie_seen = inv * head.global_transform * EYE_AT

## Where his drawn eye came out, lying down (for the tests).
var _lie_seen := Vector3.ZERO
## The waist in the pelvis's frame, the length of the back from there to the
## neck, and how much of the pelvis's roll the chest takes lying on it.
const WAIST_AT := Vector3(0.0, 0.12, 0.0)
const BACK := 0.56
const SPINE_ROLL := 0.30

## A part lying on its front with its top toward `along`.
static func _prone_basis(along: Vector3) -> Basis:
	var y: Vector3 = along.normalized()
	var x: Vector3 = y.cross(Vector3.UP).normalized()
	return Basis(x, y, x.cross(y))

## The rig: told where the pose has him, and what it has made of it laid over.
func _physical() -> void:
	var want: bool = in_physical and is_inside_tree() and visible \
		and in_action in ["", "throw", "stab", "grab", "vault", "slide"]
	if not is_instance_valid(rig):
		rig = null
	if not want:
		if rig != null:
			rig.queue_free()
			rig = null
		_rig_eye = Vector3.ZERO
		return
	if rig == null:
		if BodyRig.live >= BodyRig.MAX:
			return
		rig = BodyRig.new()
		add_child(rig)
	var hx: Transform3D = hips.transform
	var tx: Transform3D = hx * torso.transform
	var dx: Transform3D = tx * head.transform
	rig.brace = clampf(in_ads, 0.0, 1.0)
	rig.pose(tx.origin, tx.basis, dx.origin, dx.basis)
	var bas: Quaternion = global_transform.basis.orthonormalized().get_rotation_quaternion()
	var c_off: Quaternion = bas.inverse() * BodyRig.no_more(rig.chest_off, 0.55) * bas
	var h_off: Quaternion = bas.inverse() * BodyRig.no_more(rig.head_off, 0.80) * bas
	var t2 := Basis(c_off) * tx.basis
	torso.transform.basis = hx.basis.inverse() * t2
	head.transform.basis = t2.inverse() * Basis(h_off) * dx.basis
	_rig_eye = hx * torso.transform * head.transform * EYE_AT - dx * EYE_AT

const STOOP_EYE_DOWN := 0.26
const STOOP_EYE_FWD := 0.16
## Bend at the waist and the knees for `in_stoop`, over whatever stance the
## legs are in. Not when he is already down in a crouch.
func _stoop(delta: float) -> void:
	_stoop_s = lerpf(_stoop_s, 0.0 if in_crouch else clampf(in_stoop, 0.0, 1.0), _k(delta, 7.0))
	var s: float = _stoop_s
	if s < 0.002:
		return
	hips.position.y -= 0.11 * s
	torso.transform.basis = Basis(Vector3.RIGHT, -0.50 * s) * torso.transform.basis
	head.transform.basis = Basis(Vector3.RIGHT, 0.28 * s) * head.transform.basis
	for leg in [leg_l, leg_r]:
		(leg as Node3D).rotation.x += 0.42 * s
	for shin in [shin_l, shin_r]:
		(shin as Node3D).rotation.x -= 0.85 * s

func _k(delta: float, rate: float) -> float:
	return 1.0 - exp(-delta * rate)

## Feet apart, one ahead of the other, weight forward: standing to shoot.
func pose_stance() -> void:
	_rot(hips, -0.03, 0, 0)
	_rot(torso, -0.08, 0, 0)
	_rot(head, 0.05, 0, 0)
	_rot(leg_l, 0.20, 0, 0.07)
	_rot(leg_r, -0.13, 0, -0.08)
	_rot(shin_l, -0.24, 0, 0)
	_rot(shin_r, -0.16, 0, 0)

## One knee nearly down, the other up: small behind cover and steady to shoot.
func pose_kneel(t: float, moving: bool) -> void:
	if moving:
		pose_crouch(t, true)
		return
	_rot(hips, 0.0, 0, 0)
	_rot(torso, -0.14, 0, 0)
	_rot(head, 0.08, 0, 0)
	_rot(leg_l, 1.30, 0, 0.10)
	_rot(shin_l, -1.50, 0, 0)
	_rot(leg_r, 0.22, 0, -0.12)
	_rot(shin_r, -1.75, 0, 0)

## Drive the whole figure for one frame from the `in_` values.
func animate(delta: float) -> void:
	if not is_instance_valid(hips):
		return
	_clock += delta
	if delta > 0.0:
		var gp: Vector3 = global_position
		if _last_at != Vector3.INF:
			_vel_s = _vel_s.lerp((gp - _last_at) / delta, _k(delta, 10.0))
			if _vel_s.length() > 60.0:
				_vel_s = Vector3.ZERO
		_last_at = gp
	_cloth_step(delta)
	_tick_eject(delta)
	var speed: float = in_move.length()
	var moving: bool = speed > 0.4
	# Which way the legs are going. They can only swing fore and aft, so the
	# hips turn to face the way he is moving and the chest turns back to face
	# the way he is looking; past side-on he is walking backwards instead.
	var ang: float = atan2(in_move.x, in_move.y) if moving else 0.0
	var backward: bool = absf(ang) > deg_to_rad(105.0)
	if backward:
		ang = wrapf(ang + PI, -PI, PI)
	# The hips turn a little into a forward diagonal and no further: the feet
	# step whichever way he is going (`_procedural_legs`). Turned the whole
	# way to face the direction of travel, a sidestep twisted him sixty
	# degrees at the waist and the legs scissored across each other.
	var hip_want: float = clampf(-ang * 0.5, -0.45, 0.45) if absf(ang) < 1.2 else 0.0
	_hips_yaw = lerp_angle(_hips_yaw, hip_want, _k(delta, 8.0))
	_phase += delta * clampf(speed / 4.2, 0.0, 2.2) * (-1.0 if backward else 1.0)

	var armed: bool = has_gun()
	var act: float = clampf(in_action_t, 0.0, 1.0)
	_proc_on = false
	_lock_on = false
	var grounded: bool = in_air == 0 and in_action == "" and not in_prone
	_loco = lerpf(_loco, 1.0 if (moving and grounded) else 0.0, _k(delta, 7.0))
	if not moving:
		_drop = lerpf(_drop, 0.0, _k(delta, 10.0))
	var lying: bool = in_prone and in_action == "" and in_air == 0
	_prone_s = move_toward(_prone_s, 1.0 if in_prone else 0.0,
		delta / (PRONE_DOWN if in_prone else PRONE_UP))
	var ps: float = prone_amount()
	var shifting: bool = _prone_s > 0.0 and _prone_s < 1.0
	if in_action == "seat":
		# Sat in the door: thighs out level over the sill, shins hanging,
		# swinging a little in the downwash; leaning out a touch to see
		_breath += delta
		var swing: float = sin(_breath * 1.7) * 0.06
		_rot(hips, 0.0, 0, 0)
		_rot(torso, -0.16, 0, 0)
		_rot(head, 0.10, 0, 0)
		_rot(leg_l, 1.42, 0, 0.14)
		_rot(leg_r, 1.36, 0, -0.10)
		_rot(shin_l, -1.38 + swing, 0, 0)
		_rot(shin_r, -1.30 - swing, 0, 0)
		_rot(arm_l, 0.45, 0, 0.18)
		_rot(arm_r, 0.45, 0, -0.18)
		_rot(fore_l, 0.70, 0, 0)
		_rot(fore_r, 0.70, 0, 0)
		_gait_ph = 0.0
	elif in_action == "rope":
		# Down the rope: the rope between the boots, one knee up round it,
		# head down to watch the deck come up
		_rot(hips, 0.08, 0, 0)
		_rot(torso, 0.04, 0, 0)
		_rot(head, 0.45, 0, 0)
		_rot(leg_l, 0.42, 0, 0.04)
		_rot(shin_l, -0.70, 0, 0)
		_rot(leg_r, 0.16, 0, -0.04)
		_rot(shin_r, -0.28, 0, 0)
		_gait_ph = 0.0
	elif in_action == "chute":
		# Hanging in the harness: legs together and a little forward, knees
		# soft for the landing, head up to the canopy. It was the jump pose --
		# arms out, one knee up -- held for the whole descent, with a rifle at
		# the shoulder.
		var sway: float = sin(_breath * 1.3) * 0.05
		_rot(hips, 0.10, 0, sway)
		_rot(torso, -0.06, in_lean * -0.25, -in_lean * 0.18)
		_rot(head, -0.30, 0, 0)
		_rot(leg_l, 0.30, 0, 0.03)
		_rot(leg_r, 0.24, 0, -0.03)
		_rot(shin_l, -0.42, 0, 0)
		_rot(shin_r, -0.36, 0, 0)
		_breath += delta
		_gait_ph = 0.0
	elif in_action == "wall" or in_action == "ladder":
		# On a wall or a ladder. The pose is only where the limbs start from:
		# every hand and foot is then solved onto the face, or onto a rung.
		_climb_ph += delta * clampf(speed, 0.0, 3.5) * 1.5 * signf(in_move.y + 0.001)
		pose_climb(0.0)
		_rot(hips, 0.06, 0, sin(_climb_ph * 3.4) * 0.07)
		_rot(torso, 0.04, sin(_climb_ph * 3.4) * 0.10, 0)
		_rot(head, -0.35, 0, 0)
		_gait_ph = 0.0
	elif lying and _prone_s > 0.3:
		# flat, chest propped on the elbows, and a leopard crawl to move
		# (the first part of going down is spent getting onto a knee, which is
		# the crouch below: he does not pitch forward off his feet)
		var crawl: float = sin(_phase * 7.0) * (1.0 if moving else 0.0)
		_rot(hips, -1.44, 0, crawl * 0.10)
		_rot(torso, 0.20, crawl * -0.12 * (1.0 - clampf(in_ads, 0.0, 1.0)), 0)
		_rot(head, 1.00, 0, 0)
		_rot(leg_l, 0.06 + maxf(crawl, 0.0) * 0.55, 0, 0.16)
		_rot(leg_r, 0.06 + maxf(-crawl, 0.0) * 0.55, 0, -0.16)
		_rot(shin_l, -maxf(crawl, 0.0) * 0.9, 0, 0)
		_rot(shin_r, -maxf(-crawl, 0.0) * 0.9, 0, 0)
		_rot(arm_l, 2.2, 0, 0.3)
		_rot(arm_r, 2.2, 0, -0.3)
		_gait_ph = _phase * 3.5
	elif in_action == "vault":
		# one hand on the top, both knees up and through
		pose_air(true)
		_rot(hips, 0.25, 0, -0.30 * sin(act * PI))
		_rot(torso, -0.40 * sin(act * PI), 0, 0)
		_rot(leg_l, 1.25, 0, 0.10)
		_rot(leg_r, 1.05, 0, -0.10)
		_rot(shin_l, -1.50, 0, 0)
		_rot(shin_r, -1.25, 0, 0)
		_gait_ph = 0.0
	elif in_action == "climb":
		# hauling up on the arms, then a knee over the edge
		pose_climb(act * 3.2)
		if act > 0.62:
			var over: float = smoothstep(0.62, 1.0, act)
			_rot(leg_l, lerpf(0.75, 1.55, over), 0, 0.15)
			_rot(shin_l, -1.65, 0, 0)
			_rot(torso, -0.10 - 0.45 * sin(over * PI), 0, 0)
		_gait_ph = 0.0
	elif in_action == "slide":
		# on one hip with the lead leg out, weapon still up
		_rot(hips, 0.55, 0, 0.16)
		_rot(torso, -0.30, 0, 0)
		_rot(head, -0.20, 0, 0)
		_rot(leg_l, 1.20, 0, 0.06)
		_rot(shin_l, -0.22, 0, 0)
		_rot(leg_r, 1.15, 0, -0.30)
		_rot(shin_r, -1.70, 0, 0)
		_gait_ph = 0.0
	elif in_action == "grab":
		# down on a knee and a hand to the ground
		pose_kneel(0.0, false)
		_rot(torso, -0.10 - 0.55 * sin(act * PI), 0, 0)
		_gait_ph = 0.0
	elif in_air != 0:
		pose_air(in_air > 0)
		_gait_ph = 0.0
	elif in_crouch:
		# moving, the legs are stepped (`_procedural_legs`) over a still pose
		if moving:
			pose_crouch(_phase, false)
		elif armed:
			pose_kneel(_phase, false)
		else:
			pose_crouch(_phase, false)
		_gait_ph = _phase * 4.4
	elif moving:
		_pose_move_base(clampf((speed - 2.4) / 1.4, 0.0, 1.0))
	else:
		if armed:
			pose_stance()
		else:
			pose_idle()
		_gait_ph = 0.0
	# a footfall each time the stride passes through the middle
	if moving and in_air == 0:
		var sg: float = signf(sin(_gait_ph))
		if sg != 0.0 and sg != _step_sign:
			_step_sign = sg
			steps += 1

	# Ease between poses. Each of those functions writes angles outright, so
	# stopping, crouching or leaving the ground was a single-frame snap.
	# ...and getting down or up is slower than any of those: it is the whole
	# body going through a right angle, not a knee bending.
	var kb: float = _k(delta, 7.0 if shifting else 18.0)
	for n in [hips, torso, head, leg_l, leg_r, shin_l, shin_r, arm_l, arm_r, fore_l, fore_r]:
		var q: Quaternion = (n as Node3D).quaternion
		var was: Quaternion = _blend.get(n, q)
		q = was.slerp(q, kb)
		_blend[n] = q
		(n as Node3D).quaternion = q

	if in_action == "throw":
		var wind: float = sin(clampf(act / 0.5, 0.0, 1.0) * PI * 0.5) if act < 0.5 \
			else 1.0 - smoothstep(0.5, 0.75, act) * 1.6
		torso.quaternion = torso.quaternion * Quaternion(Vector3.UP, wind * 0.45) \
			* Quaternion(Vector3.RIGHT, -0.18 * maxf(-wind, 0.0))
	_ready_s = lerpf(_ready_s, in_ready if armed else 0.0, _k(delta, 9.0))
	# With the weapon up the top half stops swinging. A walk throws the
	# shoulders about, and a man carrying a rifle at the ready holds his chest
	# still over legs that are doing all of it.
	# only a man on the ground is any part of the way to lying on it
	var ps_l: float = ps if (in_action == "" and in_air == 0) else 0.0
	if armed and ps_l < 1.0 and in_action == "":
		var still: float = _ready_s * 0.8 * (1.0 - ps_l)
		torso.quaternion = torso.quaternion.slerp(Quaternion(Vector3.RIGHT, -0.08), still)
		var hq: Quaternion = hips.quaternion
		hips.quaternion = hq.slerp(Quaternion(Vector3.RIGHT, hq.get_euler().x), still * 0.7)
	var long_gun: bool = armed and not gun.get("hand", false)
	var blade: float = (-0.40 if long_gun else 0.0) * _ready_s
	var look: float = in_pitch * lerpf(0.35, 1.0, _ready_s)

	# Layer the look and the lean over the gait.
	_stride_tip = Vector3.ZERO
	_stride_at = Vector3.ZERO
	if ps_l >= 1.0:
		_lie(delta, look, speed, 1.0)
	elif ps_l > 0.0:
		# On the way down, or the way up: part of each of the two below. The
		# hips travel from where a standing man has them to where a lying one
		# does, and the turning at the waist goes out as he gets lower.
		var up: float = 1.0 - ps_l
		hips.transform.basis = Basis(Vector3.UP, _hips_yaw * up) \
			* Basis(Vector3.BACK, -in_lean * 0.22 * up) * hips.transform.basis
		_pelvis = lerpf(_pelvis, 0.0, _k(delta, 12.0))
		hips.position = Vector3(in_lean * 0.13, HIP_Y + _pelvis, 0.0).lerp(
			Vector3(0.0, 0.20, 0.55), ps_l)
		torso.transform.basis = Basis(Vector3.UP, (-_hips_yaw + blade) * up) \
			* Basis(Vector3.RIGHT, look * _chest_follow(look) * up) * torso.transform.basis
		var head_up := Quaternion(Basis(Vector3.UP, -blade) * Basis(Vector3.RIGHT, look * 0.42))
		head.quaternion = head_up.slerp(head.quaternion, ps_l)
		for f in [foot_l, foot_r]:
			(f as Node3D).transform.basis = Basis(Vector3.RIGHT, -0.2)
		_lie(delta, look, speed, ps_l)
	else:
		hips.transform.basis = Basis(Vector3.UP, _hips_yaw) \
			* Basis(Vector3.BACK, -in_lean * 0.22) * hips.transform.basis
		hips.position = Vector3(in_lean * 0.13, HIP_Y, -_shoulders_back(look))
		torso.transform.basis = Basis(Vector3.UP, -_hips_yaw + blade) \
			* Basis(Vector3.RIGHT, look * _chest_follow(look)) * torso.transform.basis
		head.transform.basis = Basis(Vector3.UP, -blade) * Basis(Vector3.RIGHT, look * 0.42)
		if moving and in_air == 0 and in_action == "" and ps_l <= 0.0:
			_procedural_legs(delta, speed)
		else:
			_loco_body(_loco)
			_weigh(delta)
			_was_down = [false, false]
		if not moving and in_air == 0 and in_action == "" and not in_crouch and ps_l <= 0.0:
			_idle_feet(delta)
		else:
			if not moving:
				_clear_locks()
		if moving:
			_clear_locks()
		_plant_feet(delta)
		_stoop(delta)
	if in_action == "seat":
		hips.position = Vector3(0.0, SEAT_HIP, 0.0)
	elif in_action == "rope":
		hips.position = Vector3(ROPE_SIDE, HIP_Y, ROPE_BACK)
	_physical()
	# knocked by a round or a blast, and springing back (`flinch`)
	if _flinch_step(delta) and ps_l < 1.0:
		torso.transform.basis = Basis.from_euler(_fl * (1.0 - ps_l)) * torso.transform.basis
		hips.position += _flp * (1.0 - ps_l)
		if ps_l <= 0.0:
			head.transform.basis = Basis.from_euler(_flh) * head.transform.basis
	_dazed_s = move_toward(_dazed_s, in_dazed, delta * (7.0 if in_dazed > _dazed_s else 2.5))
	if _dazed_s > 0.0 and ps_l <= 0.0:
		var reel: float = _dazed_s * (0.8 + 0.2 * sin(_clock * 2.6))
		torso.transform.basis = Basis(Vector3.RIGHT, -0.30 * reel) \
			* Basis(Vector3.BACK, sin(_clock * 1.9) * 0.07 * _dazed_s) * torso.transform.basis
		head.transform.basis = Basis(Vector3.UP, 0.30 * _dazed_s) \
			* Basis(Vector3.RIGHT, -0.42 * reel) * head.transform.basis
	if in_action == "slide":
		hips.position.y = 0.36
	# the eye settles to where this stance puts it, with only a breath of the
	# stride left in it
	var want_eye: Vector3 = _eye_target()
	if moving and in_air == 0 and in_action == "":
		var bob: float = 0.011 * (1.0 - 0.85 * clampf(in_ads, 0.0, 1.0)) \
			* (1.8 if speed > 6.2 else 1.0)
		want_eye.y -= absf(sin(_gait_ph)) * bob
		want_eye.x += sin(_gait_ph) * bob * 0.5
	# His eyes are in a head on a neck on a chest: some of what his weight is
	# doing gets to them, and next to nothing down the sights, where he is
	# holding them still on purpose.
	var loose_eye: float = 1.0 - clampf(in_ads, 0.0, 1.0)
	want_eye += (weight.lag * Vector3(0.8, 0.5, 0.8) + _rig_eye * 0.35) * loose_eye
	_eye_s = _eye_s.lerp(want_eye, _k(delta, 13.0))

	if shamble > 0.0 and not armed:
		_undead(delta, moving)
	if not armed or in_action in ["chute", "wall", "ladder", "climb", "rope"]:
		_protract = 0.0
		arm_l.position = SHOULDER_L
	if in_action == "rope":
		if armed:
			_sling_weapon()
		_rope_hands(delta)
		return
	if in_strapped:
		if armed:
			_sling_weapon()
		var to_chest := torso.global_transform.affine_inverse()
		for sgn in [-1.0, 1.0]:
			_two_bone(arm_r if sgn > 0.0 else arm_l, fore_r if sgn > 0.0 else fore_l,
				to_chest * (global_transform * Vector3(sgn * 0.05, SEAT_HIP + 0.17, -0.26)), ARM_1, ARM_2,
				Vector3(sgn * 0.8, -0.4, 0.5))
		return
	if not armed:
		return
	if in_action == "chute":
		# weapon on its sling, hands up on the risers: the one he is pulling
		# down on comes lower than the other
		_sling_weapon()
		var to_t := torso.global_transform.affine_inverse()
		var up: Vector3 = global_transform.basis.y
		var rt: Vector3 = global_transform.basis.x
		risers.clear()
		for sgn in [-1.0, 1.0]:
			var pull: float = clampf(in_lean * sgn, 0.0, 1.0)
			var riser: Vector3 = global_transform.origin + up * (2.02 - pull * 0.22) \
				+ rt * sgn * 0.27 - global_transform.basis.z * 0.02
			_two_bone(arm_r if sgn > 0.0 else arm_l, fore_r if sgn > 0.0 else fore_l,
				to_t * riser, ARM_1, ARM_2, Vector3(sgn * 0.9, -0.3, -0.5))
			risers.append(riser)
			# and the hand shut round the riser rather than open beside it
			var h: Dictionary = _hand_r if sgn > 0.0 else _hand_l
			if not h.is_empty():
				var near: bool = _hands_near() and visible
				_show_fingers(h, near)
				if near:
					_grip_fingers(h, riser, up, 0.012,
						-rt * sgn - global_transform.basis.z * 0.4, false)
		return
	if in_action == "wall" or in_action == "ladder":
		_sling_weapon()
		_climb_limbs(delta)
		return
	if in_action == "climb":
		_sling_weapon()
		_hands_to_ledge(act)
		return
	# The support shoulder comes forward round the chest onto a long gun, as
	# it does on a man holding one: square to it, a 63 cm arm fell five or
	# six centimetres short of the fore-end, and the hand was slid back to
	# the magazine well with daylight between it and the handguard.
	var prot: float = _ready_s if not gun.get("hand", false) else 0.0
	if in_reload >= 0.0:
		prot *= 0.5
	_protract = lerpf(_protract, prot, _k(delta, 8.0))
	_place_weapon(delta, look, moving, speed)
	_swing_bipod(delta)
	_hold_weapon()
	if _dazed_s > 0.0 and in_action == "" and ps_l <= 0.0:
		# off the weapon, and the forearm across his eyes
		var tt := torso.global_transform.affine_inverse()
		var held: Vector3 = tt * (weapon_mount.global_transform * _grip_l())
		var eyes: Vector3 = tt * (head.global_transform * EYE_AT)
		_two_bone(arm_l, fore_l, held.lerp(eyes + Vector3(0.13, 0.02, -0.07),
			_dazed_s * (1.0 - _ready_s)), ARM_1, ARM_2, Vector3(-0.9, 0.35, -0.5))
	if in_action == "throw":
		# The support hand: off the weapon, to the pouch, back past the ear,
		# and through. The rifle stays in the other one.
		var tt := torso.global_transform.affine_inverse()
		var held: Vector3 = tt * (weapon_mount.global_transform * _grip_l())
		var pouch := Vector3(-0.17, 0.04, -0.15)
		var cocked := Vector3(-0.34, 0.60, 0.24)
		var thrown := Vector3(-0.10, 0.52, -0.56)
		var hand: Vector3
		if act < 0.22:
			hand = held.lerp(pouch, smoothstep(0.0, 0.22, act))
		elif act < 0.50:
			hand = pouch.lerp(cocked, smoothstep(0.22, 0.50, act))
		elif act < 0.68:
			hand = cocked.lerp(thrown, smoothstep(0.50, 0.68, act))
		else:
			hand = thrown.lerp(held, smoothstep(0.68, 1.0, act))
		_two_bone(arm_l, fore_l, hand, ARM_1, ARM_2,
			Vector3(-0.8, -0.2 if act > 0.3 and act < 0.7 else -1.0, 0.4))
	_show_knife(in_action == "stab")
	if in_action == "stab":
		# The support hand off the weapon, down to the knife at the hip, and
		# a thrust out at chest height; the chest turns into it and he leans
		# in behind the blade.
		#
		# Brought up into the eye line before it goes in, and in at a little
		# under eye height (the eye is about 0.6 over the torso's root): the
		# thrust was at the chest, 0.4 m under the eye and past the arm's
		# reach, so in first person it happened off the bottom of the screen
		# and all there was to see of a knifing was the rifle dipping.
		var tt := torso.global_transform.affine_inverse()
		var held: Vector3 = tt * (weapon_mount.global_transform * _grip_l())
		var drawn := Vector3(-0.22, 0.06, -0.10)
		var raised := Vector3(-0.20, 0.50, -0.24)
		var out := Vector3(-0.08, 0.56, -0.52)
		var hand: Vector3
		if act < 0.20:
			hand = held.lerp(drawn, smoothstep(0.0, 0.20, act))
		elif act < 0.32:
			hand = drawn.lerp(raised, smoothstep(0.20, 0.32, act))
		elif act < 0.42:
			hand = raised.lerp(out, smoothstep(0.32, 0.42, act))
		elif act < 0.60:
			hand = out
		else:
			hand = out.lerp(held, smoothstep(0.60, 1.0, act))
		# elbow out and down, so the forearm lies along the thrust and the
		# blade, which runs on past the fingers, points where it is going
		_two_bone(arm_l, fore_l, hand, ARM_1, ARM_2, Vector3(-0.9, -0.7, 0.1))
	if in_action == "vault" or in_action == "grab":
		# the support hand leaves the weapon for the wall, or the ground
		var w: float = sin(act * PI)
		w = clampf(w * 1.6, 0.0, 1.0)
		var to_torso := torso.global_transform.affine_inverse()
		var on_gun: Vector3 = to_torso * (weapon_mount.global_transform * _grip_l())
		var side: Vector3 = global_transform.basis.x * (-0.22 if in_action == "vault" else 0.0)
		_two_bone(arm_l, fore_l, on_gun.lerp(to_torso * (in_point + side), w), ARM_1, ARM_2,
			Vector3(-0.45, -1.0, 0.15))

## Both hands on the rope in front of him, one over the other. Slow, he goes
## hand over hand, each letting go above the other in turn; fast, both stay
## clamped on it and it runs through them.
func _rope_hands(delta: float) -> void:
	var up: Vector3 = global_transform.basis.y.normalized()
	var rt: Vector3 = global_transform.basis.x.normalized()
	var fwd: Vector3 = -global_transform.basis.z.normalized()
	var to_t := torso.global_transform.affine_inverse()
	var base: Vector3 = global_position
	# the rope where it hangs past him: straight down through `in_point`
	var line := Vector3(in_point.x, base.y, in_point.z)
	var fast: float = clampf(in_action_t, 0.0, 1.0)
	_rope_ph += delta * lerpf(3.2, 0.0, fast)
	var near: bool = _hands_near() and visible
	for sgn in [-1.0, 1.0]:
		# right over left; slow, each takes its turn going up the rope
		var over: float = 1.0 if sgn > 0.0 else 0.0
		var climb: float = sin(_rope_ph + (PI if sgn > 0.0 else 0.0)) * 0.12 * (1.0 - fast)
		# at the chest, below the eye: looking down he sees his hands and
		# the deck past them, not his own forearms
		var h: float = lerpf(1.08, 1.40, over) + climb
		var grip: Vector3 = line + up * h
		_two_bone(arm_r if sgn > 0.0 else arm_l, fore_r if sgn > 0.0 else fore_l,
			to_t * grip, ARM_1, ARM_2, Vector3(sgn * 0.9, -0.5, 0.3))
		var hd: Dictionary = _hand_r if sgn > 0.0 else _hand_l
		if not hd.is_empty():
			_show_fingers(hd, near)
			if near:
				# shut round the rope, palm in to it from his side
				_grip_fingers(hd, grip, up, 0.016, -rt * sgn + fwd * 0.4, false)

## How far apart a ladder's rungs are.
const RUNG := 0.30

## All four limbs onto what he is climbing. `in_point` is a point on the face
## in front of his chest. On a wall each limb reaches in turn, opposite hand
## and foot together; on a ladder they go to the rungs, which do not move, so a
## hand stays where it is until it lets go for the next one up -- that is what
## makes it read as climbing rather than as paddling at the wall.
func _climb_limbs(delta: float) -> void:
	if in_action != "ladder":
		_limb_rung.clear()
	var up: Vector3 = global_transform.basis.y
	var right: Vector3 = global_transform.basis.x
	var to_torso := torso.global_transform.affine_inverse()
	var to_hips := hips.global_transform.affine_inverse()
	var ladder: bool = in_action == "ladder"
	var beat: float = _climb_ph * 3.4
	for lr in [-1.0, 1.0]:
		var sgn: float = lr
		# the hand on this side, and the foot on the other, move together
		var reach: float = sin(beat) * sgn
		var hand: Vector3 = in_point + right * sgn * (0.20 if ladder else 0.24) \
			+ up * reach * 0.19
		var foot: Vector3 = in_point + right * sgn * (0.13 if ladder else 0.17) \
			- up * (1.52 + reach * 0.19)
		if ladder:
			# Onto the rungs: the nearest one, held until the next is nearer,
			# and then carried up (or down) to it, off the ladder and back
			# on. Snapped straight to it, every hand and foot jumped a rung
			# in one frame.
			var back: Vector3 = global_transform.basis.z
			var hy: Vector2 = _rung_track("h%d" % int(sgn), snappedf(hand.y, RUNG), delta)
			hand.y = hy.x
			hand += back * hy.y * 0.08
			var fy: Vector2 = _rung_track("f%d" % int(sgn), snappedf(foot.y, RUNG), delta)
			foot.y = fy.x
			foot += back * fy.y * 0.07
		else:
			# the foot stands off the wall a little; it is on a hold, not in it
			foot += global_transform.basis.z * 0.06
		var arm: Node3D = arm_r if sgn > 0.0 else arm_l
		var fore: Node3D = fore_r if sgn > 0.0 else fore_l
		var leg: Node3D = leg_r if sgn > 0.0 else leg_l
		var shin: Node3D = shin_r if sgn > 0.0 else shin_l
		var boot: Node3D = foot_r if sgn > 0.0 else foot_l
		_two_bone(arm, fore, to_torso * hand, ARM_1, ARM_2, Vector3(sgn * 0.9, -0.5, 0.3))
		# knees out and forward, the way they go against a wall
		_two_bone(leg, shin, to_hips * (foot + up * SOLE), LEG_1, LEG_2, Vector3(sgn * 0.7, 0.3, -1.0))
		# toes to the wall, heel dropped
		boot.transform.basis = shin.global_transform.basis.orthonormalized().inverse() \
			* (global_transform.basis.orthonormalized() * Basis(Vector3.RIGHT, 0.25))

## Each hand and foot on a ladder: [from y, to y, 0..1 of the move between].
var _limb_rung := {}
const RUNG_MOVE := 0.26

## Where limb `key` is on the ladder with `want` the rung it should be on:
## (its height, how far off the ladder it is lifted for the move, 0 to 1).
func _rung_track(key: String, want: float, dt: float) -> Vector2:
	var st: Array = _limb_rung.get(key, [])
	if st.is_empty() or absf(float(st[1]) - want) > RUNG * 3.5:
		# just got on (or was put somewhere): straight there
		st = [want, want, 1.0]
	elif absf(float(st[1]) - want) > 0.001:
		var e0: float = smoothstep(0.0, 1.0, float(st[2]))
		st = [lerpf(float(st[0]), float(st[1]), e0), want, 0.0]
	st[2] = minf(float(st[2]) + dt / RUNG_MOVE, 1.0)
	_limb_rung[key] = st
	var e: float = smoothstep(0.0, 1.0, float(st[2]))
	return Vector2(lerpf(float(st[0]), float(st[1]), e), sin(PI * float(st[2])))

## Across the back, out of the way of both hands.
func _sling_weapon() -> void:
	if not _hand_r.is_empty():
		_relax_hand(_hand_r)
		_relax_hand(_hand_l)
	var to_body := global_transform.affine_inverse()
	var back: Transform3D = to_body * torso.global_transform
	weapon_mount.transform = back * Transform3D(
		Basis(Vector3.BACK, 0.9) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.02, 0.30, 0.17))

## Both hands on the edge while he hauls, then pressing down on it as the
## chest comes level.
func _hands_to_ledge(act: float) -> void:
	var to_torso := torso.global_transform.affine_inverse()
	var right: Vector3 = global_transform.basis.x
	for pair in [[arm_l, fore_l, -1.0], [arm_r, fore_r, 1.0]]:
		var sgn: float = pair[2]
		var hold: Vector3 = in_point + right * sgn * 0.22
		if in_action == "wall":
			# one hand going up as the other takes the weight
			hold += global_transform.basis.y * sgn * sin(_climb_ph * 3.4) * 0.17
		_two_bone(pair[0] as Node3D, pair[1] as Node3D, to_torso * hold, ARM_1, ARM_2,
			Vector3(sgn * 0.8, -0.4 if act < 0.6 else 0.6, 0.5))

## Stand him on what is actually there. The gait swings the legs through the
## air as if the ground were a table; this finds the ground under each foot,
## drops the pelvis until the lower one reaches, and bends the other knee.
func _plant_feet(delta: float) -> void:
	if in_action == "seat":
		hips.position.y = SEAT_HIP
		for f in [foot_l, foot_r]:
			(f as Node3D).transform.basis = Basis(Vector3.RIGHT, 0.35)
		return
	if in_action in ["wall", "ladder", "chute", "rope"]:
		hips.position.y = HIP_Y
		for f in [foot_l, foot_r]:
			(f as Node3D).transform.basis = Basis(Vector3.RIGHT, -0.3) if in_action == "chute" \
				else Basis.IDENTITY
		return
	if in_air != 0 or not is_inside_tree() or in_action in ["vault", "climb", "slide"]:
		_pelvis = lerpf(_pelvis, 0.0, _k(delta, 12.0))
		hips.position.y = HIP_Y + _pelvis
		for f in [foot_l, foot_r]:
			(f as Node3D).transform.basis = Basis(Vector3.RIGHT, -0.45)
		return
	var inv := global_transform.affine_inverse()
	var a_l: Vector3 = inv * foot_l.global_position
	var a_r: Vector3 = inv * foot_r.global_position
	# how far the gait left the lower foot off the floor, with the hips at
	# their nominal height
	# (the ankle rides half a boot above the sole)
	var lift: float = SOLE - minf(a_l.y, a_r.y)
	# stepping, the stride has put the pelvis where it goes (`_drop`): both
	# feet off the ground between a runner's steps is not a reason to sink
	if _proc_on:
		lift = -(CROUCH_DROP if in_crouch else 0.0)
	var g_l := 0.0
	var g_r := 0.0
	if in_foot_ik:
		g_l = _floor_under(global_transform * a_l)
		g_r = _floor_under(global_transform * a_r)
	_g_l = lerpf(_g_l, g_l, _k(delta, 16.0))
	_g_r = lerpf(_g_r, g_r, _k(delta, 16.0))
	# the pelvis comes down for the lower foot, never up for the higher one
	_pelvis = lerpf(_pelvis, lift + minf(minf(_g_l, _g_r), 0.0), _k(delta, 14.0))
	# kneeling up, or down, to rest the weapon: the legs take it, the feet
	# stay where they are
	hips.position.y = HIP_Y + _pelvis - _drop + (in_rest if in_crouch else 0.0) + weight.pelvis.y
	var to_hips := hips.transform.affine_inverse()
	var swing_l: float = a_l.y + lift
	var swing_r: float = a_r.y + lift
	a_l.y = swing_l + _g_l
	a_r.y = swing_r + _g_r
	_two_bone(leg_l, shin_l, to_hips * a_l, LEG_1, LEG_2, Vector3(-0.14, 0.0, -1.0))
	_two_bone(leg_r, shin_r, to_hips * a_r, LEG_1, LEG_2, Vector3(0.14, 0.0, -1.0))
	# Flat on the ground when it is on the ground, toe down as it comes
	# through the air.
	var gb: Basis = global_transform.basis.orthonormalized()
	var fi := 0
	for pair in [[foot_l, shin_l, swing_l], [foot_r, shin_r, swing_r]]:
		var toe: float = -clampf(float(pair[2]) * 3.0, 0.0, 0.75)
		var fyaw: float = _hips_yaw
		if _proc_on or _lock_on:
			toe = float(_foot_pitch[fi])
		if _lock_on:
			fyaw = float(_foot_yaw[fi])
		fi += 1
		var want: Basis = gb * Basis(Vector3.UP, fyaw) * Basis(Vector3.RIGHT, toe)
		(pair[0] as Node3D).transform.basis = \
			(pair[1] as Node3D).global_transform.basis.orthonormalized().inverse() * want

## How far above or below his own origin the floor is at a point.
## Where the floor is under a point, in the world, when he is standing on
## something the ground does not know about -- a stair truck's treads, an
## aircraft's deck: NAN for "the ground".
var floor_fn: Callable

func _floor_under(at: Vector3) -> float:
	if floor_fn.is_valid():
		var fy: float = floor_fn.call(at)
		if not is_nan(fy):
			return clampf(fy - global_position.y, -0.45, 0.45)
	# What his body stands on, so the feet and the body agree: the drawn
	# ground, not the sampled one, and a roof, a deck or the road up to one
	# only if he could be standing on it. On the true ground his feet went
	# into the grass or hung over it wherever the mesh cut a corner.
	var y: float = Terrain.foot_ground(at.x, at.z, global_position.y + 0.1,
		global_position + Vector3(0.0, 1.7, 0.0))
	return clampf(y - global_position.y, -0.45, 0.45)

## The magazine through a reload, in step with the support hand
## (`_hold_weapon`): pulled down out of the well and let go, then the fresh
## one brought up from the pouch in the hand and pushed home. It was hidden
## for the middle of the reload and appeared in the well all at once.
const MAG_OUT := 0.15
## The magazine as it was built, in the weapon's frame (zero size: none).
var _mag_box := AABB()

## Where the support hand closes on the magazine while it is in the well, in
## the weapon's frame: low on its body, below the receiver, or under the base
## of a pistol's. It was one point for every weapon, (0, -0.16, -0.07), which
## is inside an M4's magazine, in front of an AK's and nowhere near an MP7's
## (in its grip), so the hand went through whichever it was.
func _mag_hold() -> Vector3:
	if gun.get("shells", false):
		# under the loading port, a shell pushed up into it
		return Vector3(0.0, -0.075, -0.10)
	var hand: bool = gun.get("hand", false)
	if _mag_box.size == Vector3.ZERO:
		return Firearm.GRIP_R + Vector3(0.0, -0.085, 0.0) if hand else Vector3(0.0, -0.16, -0.07)
	var c: Vector3 = _mag_box.get_center()
	if hand or _mag_wide():
		return Vector3(c.x, _mag_box.position.y - 0.012, c.z)
	return Vector3(c.x, minf(_mag_box.position.y + _mag_box.size.y * 0.35, -0.085), c.z)

## The support hand through a reload: where it is going, in the weapon's frame,
## and whether it has something in it. Between the fore-end, the magazine and
## the pouch it goes round the weapon, under it and out to the left, and not
## through it in a straight line: from the fore-end to an M4's magazine that
## line went in at the front of the magazine and out of its back.
## Returns [hand point, mag offset (or null: hidden), "mag" / "shell" / ""].
func _reload_hand(p: float, fore: Vector3, pouch: Vector3) -> Array:
	var hold: Vector3 = _mag_hold()
	var down := Vector3(0.0, -1.0, 0.0)
	var below: Vector3 = hold + down * MAG_OUT
	var aside := Vector3(-0.045, -0.06, 0.0)
	if _drum != null:
		return _drum.hand(self, fore, pouch)
	if gun.has("clip"):
		# the right hand has the bolt open; the left to the pouch for a clip,
		# into the guides over the open action, the rounds thumbed down off
		# it, and back to the fore-end
		# (the hand is over the top round, a thumb's breadth forward of it;
		# `_pose_clip` puts the clip itself under it)
		var grip_at := Vector3(-0.004, CLIP_STEP * float(_clip_take() - 1) + 0.006, -0.034)
		var top: Vector3 = CLIP_IN + grip_at
		var pushed := Vector3(top.x, 0.026, top.z)
		var over := Vector3(-0.05, 0.07, 0.0)
		if p < 0.18:
			return [fore, Vector3.ZERO, ""]
		if p < 0.36:
			return [_arc(fore, pouch, aside, smoothstep(0.18, 0.36, p)), Vector3.ZERO, ""]
		if p < 0.56:
			# up over the action first, then straight down into the guides
			var above: Vector3 = top + Vector3(0.0, 0.055, 0.0)
			if p < 0.50:
				return [_arc(pouch, above, over, smoothstep(0.36, 0.50, p)), Vector3.ZERO, "clip"]
			return [above.lerp(top, smoothstep(0.50, 0.56, p)), Vector3.ZERO, "clip"]
		if p < 0.72:
			return [Vector3(top.x, maxf(top.y - _clip_push(p), pushed.y), top.z), Vector3.ZERO, "clip"]
		return [_arc(pushed, fore, over, smoothstep(0.72, 0.95, p)), Vector3.ZERO, ""]
	if gun.get("bow", false):
		# an arrow from the quiver at his hip, its nock to the string, and
		# the hand back to the riser with it lying on the rest
		var nock := Vector3(0.0, 0.0, -0.06)
		if p < 0.12:
			return [fore, null, ""]
		if p < 0.40:
			return [_arc(fore, pouch, aside, smoothstep(0.12, 0.40, p)), null, ""]
		if p < 0.70:
			return [_arc(pouch, nock, Vector3(-0.08, 0.06, 0.0), smoothstep(0.40, 0.70, p)), null, "arrow"]
		return [_arc(nock, fore, aside, smoothstep(0.70, 1.0, p)), Vector3.ZERO, ""]
	if _chambers != null:
		return _cylinder_hand(p, fore, pouch)
	if not _breech.is_empty():
		return _breech_hand(p, fore, pouch)
	if gun.get("shells", false):
		if p < 0.22:
			return [_arc(fore, hold, aside, smoothstep(0.0, 0.22, p)), Vector3.ZERO, ""]
		if p < 0.46:
			return [_arc(hold, pouch, aside, smoothstep(0.22, 0.46, p)), Vector3.ZERO, ""]
		if p < 0.72:
			return [_arc(pouch, hold, aside, smoothstep(0.46, 0.72, p)), Vector3.ZERO, "shell"]
		return [_arc(hold, fore, aside, smoothstep(0.72, 1.0, p)), Vector3.ZERO, ""]
	if p < 0.22:
		return [_arc(fore, hold, aside, smoothstep(0.0, 0.22, p)), Vector3.ZERO,
			"mag" if p > 0.16 else ""]
	if p < 0.30:
		var out: Vector3 = down * MAG_OUT * smoothstep(0.22, 0.30, p)
		return [hold + out, out, "mag"]
	if p < 0.46:
		# let go of the old one; to the pouch
		return [_arc(below, pouch, aside, smoothstep(0.30, 0.46, p)), null, ""]
	if p < 0.62:
		# the fresh one up from the pouch to under the well, from the side
		var h: Vector3 = _arc(pouch, below, aside, smoothstep(0.46, 0.62, p))
		return [h, h - hold, "mag"]
	if p < 0.72:
		var o: Vector3 = down * MAG_OUT * (1.0 - smoothstep(0.62, 0.72, p))
		return [hold + o, o, "mag"]
	return [_arc(hold, fore, aside, smoothstep(0.72, 1.0, p)), Vector3.ZERO, ""]

## The same at a revolver. The fingers push the cylinder out and the thumb goes
## to the rod in front of it, and the fired cases come out of the back; to the
## pouch for a loader, its rounds lined up behind the chambers that want them
## and pushed home; the loader let go of, and the cylinder shut with the palm.
func _cylinder_hand(p: float, fore: Vector3, pouch: Vector3) -> Array:
	var aside := Vector3(-0.045, -0.06, 0.0)
	var cyl: Transform3D = _crane_n.transform * _cyl_n.transform
	var flank: Vector3 = cyl.origin + Vector3(-0.031, -0.006, 0.0)
	var rod: Vector3 = cyl.origin + Vector3(-0.024, -0.014, -0.036 + 0.014 * smoothstep(0.19, 0.27, p))
	if p < 0.12:
		return [_arc(fore, flank, aside, smoothstep(0.0, 0.12, p)), Vector3.ZERO, ""]
	if p < 0.29:
		return [flank.lerp(rod, smoothstep(0.13, 0.19, p)), Vector3.ZERO, ""]
	if p < 0.41:
		return [_arc(rod, pouch, aside, smoothstep(0.29, 0.41, p)), Vector3.ZERO, ""]
	var heads: Vector3 = cyl * Vector3(0.0, 0.0, _chambers.at(0).z)
	if p < LOADED_AT:
		var behind: Vector3 = heads + cyl.basis.z * LINED_UP
		var at: Vector3 = _arc(pouch, behind, aside, smoothstep(0.41, 0.54, p)) if p < 0.54 \
			else behind.lerp(heads, smoothstep(0.54, LOADED_AT, p))
		_pose_loader(Transform3D(cyl.basis, at))
		return [at + cyl.basis.z * KNOB, Vector3.ZERO, "loader"]
	if p < 0.90:
		return [_arc(heads + cyl.basis.z * KNOB, flank, Vector3(-0.03, 0.0, 0.0), smoothstep(LOADED_AT, 0.74, p)),
			Vector3.ZERO, ""]
	return [_arc(flank, fore, aside, smoothstep(0.90, 1.0, p)), Vector3.ZERO, ""]

## When a loader's rounds are home; how far behind the cylinder it is lined up;
## and how far behind their heads he has hold of it.
const LOADED_AT := 0.62
const LINED_UP := 0.037
const KNOB := 0.021

## The loader, square to the cylinder wherever that is swung and turned to, with
## a round in it for each chamber that this reload fills and no more.
func _pose_loader(xf: Transform3D) -> void:
	if not is_instance_valid(_held):
		return
	_held.transform = xf
	var left: int = GunModel.Chambers.left_in(self)
	var n: int = fresh(left)
	var mm: MultiMesh = (_held.get_node("Rounds") as MultiMeshInstance3D).multimesh
	mm.visible_instance_count = n
	for i in n:
		var at: Vector3 = _chambers.at(GunModel.Chambers.at_place(left + i, _cyl_turns))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(at.x, at.y, 0.0)))

## How many rounds a reload puts into one that turns, with `left` in it still.
func fresh(left: int) -> int:
	var room: int = GunModel.Chambers.N - left
	return room if in_take < 0 else clampi(in_take, 0, room)

## The same at one that breaks open: the hand tips the barrel down on its hinge
## and goes to the pouch, a round is lined up with the breech and pushed into
## it, and the barrel is shut.
func _breech_hand(p: float, fore: Vector3, pouch: Vector3) -> Array:
	var aside := Vector3(-0.07, -0.05, 0.03)
	# (on the fore-end, which goes with the barrel)
	var on: Vector3 = _crane_n.transform * (fore - _crane_n.position)
	if p < 0.15 or p >= 0.80:
		return [on, Vector3.ZERO, ""]
	if p < 0.33:
		return [_arc(on, pouch, aside, smoothstep(0.15, 0.33, p)), Vector3.ZERO, ""]
	var mouth: Transform3D = _crane_n.transform * Transform3D(Basis.IDENTITY, BREECH)
	if p < IN_BREECH_AT:
		var u: float = smoothstep(0.50, IN_BREECH_AT, p)
		var behind: Vector3 = mouth.origin + mouth.basis.z * 0.106
		var at: Vector3 = _arc(pouch, behind, aside, smoothstep(0.33, 0.50, p)) if p < 0.50 \
			else behind.lerp(mouth.origin, u)
		if is_instance_valid(_held):
			_held.transform = Transform3D(mouth.basis, at)
		return [at + mouth.basis.z * lerpf(-0.022, 0.012, u), Vector3.ZERO, "round"]
	return [_arc(mouth.origin + mouth.basis.z * 0.012, on, aside, smoothstep(IN_BREECH_AT, 0.80, p)), Vector3.ZERO, ""]

## Where the base of a round in the breech is, in the barrel's own frame about
## its hinge; and when it is home.
const BREECH := Vector3(0.0, 0.030, -0.0015)
const IN_BREECH_AT := 0.60

## A clip of rounds, in the weapon's frame: the bottom one of them where the
## clip stands in its guides, bullets forward; from one to the next; and where
## the top round of a full magazine lies under the bolt.
const CLIP_IN := Vector3(0.0, 0.021, -0.0065)
const CLIP_STEP := 0.0099
const CLIP_SEAT := -0.0085
## The rounds in the magazine, seen down the open action.
var _well_mm: MultiMesh = null

## How many rounds of the clip there is room for.
func _clip_take() -> int:
	var room: int = clampi(int(gun.get("mag", 5)) - maxi(in_rounds, 0), 1, int(gun.get("clip", 5)))
	return room if in_take < 0 else clampi(in_take, 1, room)

## How far the thumb has run them down off the clip.
func _clip_push(p: float) -> float:
	return (CLIP_IN.y - CLIP_SEAT + CLIP_STEP * float(_clip_take() - 1)) * smoothstep(0.58, 0.71, p)

## The clip and the rounds, wherever they are in the reload. The clip is kept
## square to the weapon, not to the palm: carried in the hand's own frame it
## lay along the side of the receiver with its bullets pointing back at him.
func _pose_clip(p: float, hand_at: Vector3) -> void:
	if not gun.has("clip") or _well_mm == null:
		return
	var take: int = _clip_take()
	var shown: int = maxi(in_rounds, 0) if in_rounds >= 0 or p >= 0.0 else _well_mm.instance_count
	var top_y: float = CLIP_SEAT
	if p >= 0.71:
		shown += take
	elif p >= 0.0:
		# those already in it go down ahead of the ones coming in
		top_y = minf(top_y, CLIP_IN.y - _clip_push(p) - CLIP_STEP)
	shown = mini(shown, _well_mm.instance_count)
	_well_mm.visible_instance_count = shown
	for i in shown:
		_well_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY,
			Vector3(0.0012 * (1.0 if i % 2 == 0 else -1.0), top_y - CLIP_STEP * float(i), CLIP_IN.z)))
	if not is_instance_valid(_held):
		return
	_held.visible = p >= 0.36 and p < 0.80
	if not _held.visible:
		return
	var rounds := _held.get_node("Rounds") as MultiMeshInstance3D
	rounds.visible = p < 0.71
	rounds.multimesh.visible_instance_count = take
	rounds.position = Vector3(0.0, -_clip_push(p), 0.0)
	_held.rotation = Vector3.ZERO
	if p < 0.56:
		_held.position = hand_at - Vector3(-0.004, CLIP_STEP * float(take - 1) + 0.006, -0.034)
	else:
		_held.position = CLIP_IN
		# empty, it is flicked out of the guides and away to the right
		var off: float = clampf((p - 0.72) / 0.08, 0.0, 1.0)
		_held.position += Vector3(0.16 * off, 0.10 * off - 0.12 * off * off, 0.03 * off)
		_held.rotation = Vector3(0.0, 0.0, -2.5 * off)

## A box or a drum rather than a stick magazine.
func _mag_wide() -> bool:
	return _mag_box.size.x > 0.04

## From `a` to `b` bowed out by `bow` in the middle.
static func _arc(a: Vector3, b: Vector3, bow: Vector3, t: float) -> Vector3:
	return a.lerp(b, t) + bow * (4.0 * t * (1.0 - t))

## Where the weapon goes: built in the eye's frame, so that wherever he looks
## it is where the eye expects it.
func _place_weapon(delta: float, look: float, moving: bool, speed: float) -> void:
	var inv := global_transform.affine_inverse()
	var eye: Vector3 = _eye_s
	var hand: bool = gun.get("hand", false)
	var sight: float = gun.get("sight", 0.08)
	var hip := Vector3(0.09, -0.15, -0.36) if hand else Vector3(0.125, -0.150, -0.25)
	# (`carry`: lower, for one with a box where his face goes, until he wants it there)
	hip = gun.get("carry", hip)
	var ads := Vector3(0.0, -sight, -0.40) if hand else Vector3(0.0, -sight, -0.235)
	# A long gun with a stock is placed by its butt, not by its receiver: the
	# butt goes into the pocket of the shoulder, at the front of the chest, and
	# the rest of the weapon is wherever that puts it. Placed a fixed distance
	# ahead of the eye, every stock longer than a carbine's went through the
	# shoulder and out of the back, and in first person ended in the lens.
	var butt: float = (0.09 + float(gun.get("stock", 0.0))) if not hand else 0.0
	if float(gun.get("stock", 0.0)) > 0.0:
		hip.z = BUTT_HIP - butt
		ads.z = BUTT_ADS - butt
	# and on the sights, nothing that is at the height of the eye comes back
	# into it: the weapon goes forward, along the line, until it is clear
	if _rear_high > -INF:
		ads.z = minf(ads.z, -EYE_RELIEF - _rear_high)
	# Lying down behind a scope the weapon is drawn back until the eyepiece is
	# where the eye needs it, the butt in the shoulder beside his neck. He
	# cannot put his head forward to it as he can standing: he is lying on it.
	if gun.get("scope", false):
		ads.z = lerpf(ads.z, -ScopeView.EYE_RELIEF / scale.z - float(GunModel.eyepiece(gun)["z"]),
			prone_amount())
	var low := Vector3(0.10, -0.42, -0.22) if hand else Vector3(0.03, -0.37, -0.20)
	# propped on the elbows: the weapon is up at the eye, not down at a
	# hip he is lying on, or the muzzle is in the dirt
	var down: float = prone_amount()
	hip.y = lerpf(hip.y, -0.09, down)
	low.y = lerpf(low.y, -0.12, down)
	var a: float = clampf(in_ads, 0.0, 1.0)
	a = a * a * (3.0 - 2.0 * a)
	var r: float = _ready_s
	var off: Vector3 = low.lerp(hip.lerp(ads, a), r)
	# With the aim held he does not take it down to load it. It went to his hip, out of the
	# corner of the picture, and he was looking at the road over a magazine being changed
	# somewhere under the edge of it. Now it comes a hand's breadth down off the line, so
	# that what he was aiming at is still there over the top of it, and further out, where
	# the well and the hand at it are in front of his eyes.
	var kept: float = clampf(in_kept, 0.0, 1.0)
	kept = kept * kept * (3.0 - 2.0 * kept) * r
	if kept > 0.0:
		var up := Vector3(0.030, -sight - 0.050, -0.40) if hand else Vector3(0.055, -sight - 0.030, ads.z - 0.17)
		if _chambers != null or gun.has("clip") or not _breech.is_empty():
			# (these are brought up to be looked down into as it is: below)
			up = hip.lerp(up, 0.45)
		off = off.lerp(up, kept)
	var yaw_r: float = (0.0 if hand else 0.70) * (1.0 - r)
	var pitch_r: float = (-0.95 if hand else -0.62) * (1.0 - r)
	var roll_r := 0.0
	var loose: float = 1.0 - 0.8 * a
	# On a glass sight the scope is a few centimetres from the eye, and a
	# millimetre of bob there is a degree of the body of the scope swimming
	# about the view. The cheek is down on the comb: the weapon and the head
	# move as one, and what wanders is the view itself (`Walker._steady`).
	var held_k: float = 1.0 - a if gun.get("scope", false) else 1.0
	loose *= held_k
	# the weapon has weight: it trails the view as it turns
	_sway = _sway.lerp(Vector2(clampf(in_turn.x, -6.0, 6.0), clampf(in_turn.y, -6.0, 6.0)),
		_k(delta, 9.0))
	# On the sights the weapon may move but not turn away from the eye: any
	# rotation there points the sight picture somewhere other than where the
	# rounds are going, which is the centre of the view.
	var turn: float = loose * (1.0 - a)
	off.x += _sway.x * 0.010 * loose
	off.y += _sway.y * 0.008 * loose
	yaw_r += _sway.x * 0.018 * turn
	pitch_r -= _sway.y * 0.014 * turn
	roll_r += _sway.x * 0.020 * loose
	# and it rides the stride
	if moving and in_air == 0:
		var amp: float = (0.013 if speed > 6.2 else 0.006) * loose
		off.y -= absf(sin(_gait_ph)) * amp
		off.x += sin(_gait_ph) * amp * 0.7
		roll_r += sin(_gait_ph) * amp * 1.4
	_breath += delta
	off.y += sin(_breath * 1.7) * 0.0022 * (1.0 - 0.5 * a) * held_k
	off.x += sin(_breath * 1.1) * 0.0014 * (1.0 - 0.5 * a) * held_k
	# recoil: back into the shoulder, muzzle up
	_kick = lerpf(_kick, 0.0, _k(delta, 15.0))
	# Aimed, the climb is the view's (the owner lifts it with the recoil) and
	# the weapon goes with it; the muzzle flipping on its own here put the
	# sights a degree or more off the rounds through every burst -- six or
	# seven on a pistol.
	off.z += _kick * (0.030 if not hand else 0.022)
	pitch_r += _kick * (0.035 if not hand else 0.16) * (1.0 - a)
	off.y += _kick * 0.004 * (1.0 - a)
	# a hit throws the weapon with the chest it is held against
	if _fl != Vector3.ZERO:
		pitch_r += _fl.x * 0.9
		yaw_r += _fl.y * 0.8
		roll_r += _fl.z * 0.7
		off += Vector3(-_fl.z * 0.40 + _flp.x, _flp.y - absf(_fl.x) * 0.05, _fl.x * 0.30 + _flp.z)
	# reloading: the weapon rolls over and tips up so the magazine well is
	# where the other hand can get at it
	if in_reload >= 0.0:
		var dip: float = sin(clampf(in_reload, 0.0, 1.0) * PI)
		dip = pow(dip, 0.6)
		if _drum != null:
			# over once, and held there while round after round goes in
			dip = _drum.tipped(self)
		if _drum != null:
			# up in front of him and level, to look down into the tubes
			off += Vector3(-0.045, 0.030, -0.130) * dip
			roll_r -= 0.42 * dip
			pitch_r -= 0.10 * dip
			yaw_r += 0.10 * dip
		elif gun.has("clip"):
			# up and out in front of him, the open action turned to the eye:
			# dipped like a magazine rifle it was worked below the view
			var up_k: float = smoothstep(0.0, 0.10, in_reload) * (1.0 - smoothstep(0.92, 1.0, in_reload))
			if in_clip_again:
				up_k = 1.0 - smoothstep(0.92, 1.0, in_reload)
			elif in_clip_more:
				up_k = smoothstep(0.0, 0.10, in_reload)
			off += Vector3(-0.060, 0.030, -0.150) * up_k
			roll_r += 0.12 * up_k
			pitch_r += 0.10 * up_k
			yaw_r += 0.14 * up_k
		elif _chambers != null or not _breech.is_empty():
			# up in front of him, and what is open turned to his eye: its muzzle to the sky
			# while the cases drop out of it, and down for the rounds to go in
			var p: float = clampf(in_reload, 0.0, 1.0)
			var up_k: float = smoothstep(0.0, 0.12, p) * (1.0 - smoothstep(0.88, 1.0, p))
			var sky: float = smoothstep(0.13, 0.20, p) * (1.0 - smoothstep(0.29, 0.40, p))
			if _breech.is_empty():
				off += Vector3(-0.050, 0.050, -0.030) * up_k
				roll_r -= 0.16 * up_k
				yaw_r += 0.10 * up_k
				pitch_r += lerpf(-0.24, 0.42, sky) * up_k
			else:
				off += Vector3(-0.055, 0.010, -0.120) * up_k
				roll_r -= 0.30 * up_k
				yaw_r += 0.12 * up_k
				pitch_r += lerpf(0.16, 0.34, sky) * up_k
		else:
			off += Vector3(-0.03, -0.055, 0.02) * dip * (1.0 - kept)
			# (a long one kept up is not tipped up as well, its muzzle would be in the way,
			# but turned further over: the well out to the side the hand comes from)
			roll_r -= 0.55 * dip * (1.0 if hand else 1.0 + 0.55 * kept)
			pitch_r += 0.30 * dip * (1.0 if hand else 1.0 - 0.85 * kept)
			yaw_r += 0.18 * dip * (1.0 if hand else 1.0 - 0.3 * kept)
	# the same for a bolt worked after a shot, or to chamber the first round
	var bt_u: float = _bolt_t()
	if bt_u >= 0.0:
		var bk: float = smoothstep(0.0, 0.22, bt_u) * (1.0 - smoothstep(0.78, 1.0, bt_u)) * (1.0 - a)
		off += Vector3(-0.045, 0.045, -0.110) * bk
		roll_r += 0.10 * bk
		yaw_r += 0.10 * bk
		# On the sights his cheek stays on the stock, and the rifle rocks under it: over to
		# the left as the handle goes up, back into him with the bolt and forward with it
		# again. It lay dead still, and through a scope, where the hand is under the edge of
		# the picture, there was nothing at all to be seen of the bolt being worked. (Only
		# the rifle: where he is aiming is where he is looking.)
		var stroke: Vector3 = _bolt_worked() * a
		roll_r -= 0.085 * stroke.y
		pitch_r += 0.014 * stroke.z
		off += Vector3(-0.0035 * stroke.y, -0.0045 * stroke.z - 0.002 * stroke.x, 0.014 * stroke.z)
	# coming up out of the holster or off the sling
	_draw = move_toward(_draw, 0.0, delta * 3.2)
	var dr: float = _draw * _draw
	off.y -= 0.26 * dr
	pitch_r -= 0.9 * dr

	# up against a wall: muzzle to the sky, weapon drawn in to the chest
	var bl: float = in_block * in_block * (3.0 - 2.0 * in_block)
	off += Vector3(-0.02, -0.10, 0.10) * bl
	pitch_r += 1.15 * bl

	# Carried low at a run it is held across the body, not pointed where he is
	# looking: tipping it with the view swung the butt up over the shoulder and
	# through his back whenever he looked down mid-sprint.
	# Off the sights it follows the view down only so far: a rifle held at the
	# hip and pointed at his boots has its butt behind his shoulder.
	var held: float = lerpf(maxf(look, -0.75), look, a)
	var ay: float = in_aim_yaw if in_blind != Vector2.ZERO else clampf(in_aim_yaw, -1.1, 1.1)
	var aim := Basis(Vector3.UP, ay) * Basis(Vector3.BACK, -in_lean * 0.10) \
		* Basis(Vector3.RIGHT, held * lerpf(0.25, 1.0, r))
	var wb: Basis = aim * Basis(Vector3.UP, yaw_r) * Basis(Vector3.RIGHT, pitch_r) \
		* Basis(Vector3.BACK, roll_r)
	var at: Vector3 = eye + aim * off
	# blind: up over the wall at arm's length, or out round the end of it on
	# its side, canted -- the hands go where the reach below lets them
	if in_blind != Vector2.ZERO:
		at += Vector3(in_blind.x * 0.50, in_blind.y * 0.48, -0.10 * (absf(in_blind.x) + in_blind.y))
		wb = wb * Basis(Vector3.BACK, -in_blind.x * 0.7)
	# Arms are only so long. If the trigger hand cannot get there the weapon
	# comes to the hand, not the other way about -- otherwise looking straight
	# up leaves a rifle floating a hand's breadth beyond the fingers.
	# Where the shoulders are on average, not where this instant of the
	# stride has thrown them. They move with every step, so a weapon pulled in
	# to suit them exactly brings the stride into the sights by another road.
	var ks: float = _k(delta, 3.0)
	if _sh_r == Vector3.INF:
		ks = 1.0
		_sh_r = Vector3.ZERO
		_sh_l = Vector3.ZERO
	arm_l.position = SHOULDER_L + PROTRACT * _protract
	_sh_r = _sh_r.lerp(inv * arm_r.global_position, ks)
	_sh_l = _sh_l.lerp(inv * arm_l.global_position, ks)
	var sh_r: Vector3 = _sh_r
	var v: Vector3 = at + wb * Firearm.GRIP_R - sh_r
	var reach: float = ARM_1 + ARM_2 - 0.035
	var pull := Vector3.ZERO
	if v.length() > reach:
		pull = v.normalized() * (v.length() - reach)
	var sh_l: Vector3 = _sh_l
	# The support hand comes back along the fore-end before the weapon comes
	# back toward the body: pulling the weapon in put the butt into the chest.
	_grip_slide = 0.0
	var v2: Vector3 = at - pull + wb * _grip_l() - sh_l
	# (not off a fore grip, which is bolted where it is, nor off a pump,
	# which is what the hand is there to work)
	if v2.length() > reach and not hand and not gun.has("foregrip") \
			and not Firearm.is_shotgun(gun):
		var along: Vector3 = wb * Vector3.BACK
		var need: float = v2.length() - reach
		# how far back along the weapon closes that gap, roughly
		var k: float = maxf(-v2.normalized().dot(along), 0.35)
		_grip_slide = minf(need / k, GRIP_SLIDE_MAX)
		v2 = at - pull + wb * _grip_l() - sh_l
	if v2.length() > reach and in_reload < 0.0:
		pull += v2.normalized() * (v2.length() - reach) * 0.85
	# On the sights the weapon stays on the line of sight whatever the arms
	# would like: pulled toward the shoulders it went off the eye by five or
	# six centimetres looking up, and back toward the lens. The hands stretch
	# the last bit instead.
	pull *= 1.0 - a
	_pull = pull
	var placed: Vector3 = at - _pull
	if not hand and float(gun.get("stock", 0.0)) > 0.0:
		# Against where the chest is on average, not where this instant of
		# the stride has put it: measured against the swaying chest, the
		# weapon was shoved along its line and back with every step, and on
		# the sights it pumped toward the eye and away by ten centimetres.
		var chest_now: Transform3D = inv * torso.global_transform
		if _chest_s == Transform3D():
			_chest_s = chest_now
		else:
			var kc: float = _k(delta, 1.5)
			_chest_s = Transform3D(
				_chest_s.basis.orthonormalized().slerp(chest_now.basis.orthonormalized(), kc),
				_chest_s.origin.lerp(chest_now.origin, kc))
		# Not lying down. Pointed along his spine there is no way out of the
		# chest in the weapon's own line, so it went straight out from it
		# instead, which is down: every scope sat three centimetres under an
		# eye that was looking over the top of it. The butt is beside his neck.
		placed += _clear_of_chest(_chest_s, placed, wb, butt) * (1.0 - prone_amount())
	# The wander is the man's whole aim drifting -- head, cheek and weapon
	# together. It moved the view and left the weapon behind, so on the sights
	# the scope swam about the view by the wander's whole size (twenty pixels
	# and more on a scope at the eye) and a dot drifted off its own aim point.
	if a > 0.0 and in_sway != Vector2.ZERO:
		var rs := Basis(Vector3.UP, in_sway.x * a) * Basis(Vector3.RIGHT, in_sway.y * a)
		placed = eye + rs * (placed - eye)
		wb = rs * wb
	weapon_mount.transform = Transform3D(wb, placed)

## Out of the chest. Whatever the pose has done -- carried low across him at a
## run, the view tipped down so the weapon swings in under the chin, the chest
## leaning into a stride, the arms too short and pulling it in -- the stock
## does not go into the body: the weapon slides forward along its own line
## until it is clear, which moves it without pointing it anywhere else.
## How far forward along its own line the weapon has to go, from `at` with
## basis `wb` (both in the body's frame), for no point of its stock to be inside
## the chest. `chest` is the torso joint in the body's frame.
## The trunk and the plate carrier, as a box in the torso's frame: across, up
## from the joint, and how far in front of it the front of the chest is.
const CHEST_HALF := 0.22
const CHEST_TOP := 0.52
const CHEST_FRONT := -0.155
func _clear_of_chest(chest: Transform3D, at: Vector3, wb: Basis, butt: float) -> Vector3:
	var to_t: Transform3D = chest.affine_inverse()
	var fwd: Vector3 = (wb * Vector3.FORWARD).normalized()
	# the chest's own forward, in the body's frame: what "in front" means
	var out_t: Vector3 = (to_t.basis * fwd)
	var gain: float = -out_t.z
	# How far in, with soft edges. A box with hard sides made the answer jump:
	# a point of the stock just off the side of the chest counted for nothing,
	# the push for some other point brought it round in front, and the next
	# frame it counted in full -- the weapon pumped toward the eye and away.
	var need := 0.0
	for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var q: Vector3 = to_t * (at + wb * Vector3(0.0, -0.03, butt * f))
		# full strength anywhere over the chest, fading only outside it
		var wx: float = 1.0 - smoothstep(CHEST_HALF, CHEST_HALF + 0.10, absf(q.x))
		var wy: float = smoothstep(-0.20, -0.10, q.y) \
			* (1.0 - smoothstep(CHEST_TOP, CHEST_TOP + 0.10, q.y))
		need = maxf(need, (q.z - CHEST_FRONT) * wx * wy)
	if need <= 0.0:
		return Vector3.ZERO
	# Along its own line while that line has some way out of the chest in it.
	# Pointed at the ground across him -- carried at a run and looking down --
	# it has next to none, and the weapon is not being aimed anyway: it comes
	# straight out from the chest instead. Blended, not switched.
	var t: float = smoothstep(0.2, 0.45, gain)
	return fwd * (need / maxf(gain, 0.2)) * t \
		+ chest.basis.orthonormalized() * Vector3(0.0, 0.0, -need) * (1.0 - t)

func _grip_l() -> Vector3:
	return gun.get("grip_l", Vector3(0.0, -0.05, -0.22)) + Vector3(0.0, 0.0, _grip_slide + _pump_back())

## The parts of the action that move, and the rounds in the magazine
## (`GunModel`): a slide, a bolt, the trigger, a hammer.
var _slide_n: Node3D = null
var _trig_n: Node3D = null
var _ham_n: Node3D = null
var _bolt_n: Node3D = null
var _rounds_mm: MultiMeshInstance3D = null
## His own clock: the seconds he has been animated for, which are the game's and not the
## Mac's. The bolt, the slide, the trigger, a cylinder and a drum all went by the computer's
## clock, and the weapon being ready again, its case and the reload by the game's: in slow
## motion, or with the view away on the round just fired, the bolt had been worked before
## anybody could see it, and the rifle still would not fire.
var _clock := 0.0
## When the last round went, by that clock; -1 for none yet.
var _shot_at := -1.0
## How far back the trigger is, 0 to 1, and when it was last worked; and
## whether it is being held, where that is known (`Walker`).
var trig_back := 0.0
var _pull_at := 0.0
var squeezing := false
## Rounds left in the magazine, set by whoever carries him (-1: not known,
## drawn full).
var in_rounds := -1
## A barrel that recoils (the M107's), the brake on the end of it.
var _recoil_n: Node3D = null
## Where the bolt lies shut: a bolt action's turns about the bore.
var _bolt_home := Vector3.ZERO
const RECOIL_TRAVEL := 0.042
## A bolt worked by hand: how long after the shot the hand goes to it, how
## long the whole of it takes, how far it is lifted and how far it is drawn.
const BOLT_AT := 0.12
const BOLT_SPAN := 0.95
const BOLT_LIFT := 1.15
const BOLT_DRAW := 0.085

## The whole of it done before the next shot can go: the Enfield's is quicker.
func _bolt_span() -> float:
	return minf(BOLT_SPAN, maxf(float(gun.get("cd", 9.0)) - BOLT_AT, 0.4))

## How far through working the bolt he is, 0 to 1 (-1 not): after a shot, and
## at the end of a reload from empty, to put the first one up.
func _bolt_t() -> float:
	if _action() != "bolt" or not is_instance_valid(_bolt_n):
		return -1.0
	if in_reload >= 0.0:
		return (in_reload - 0.72) / 0.28 if in_reload_empty and in_reload >= 0.72 else -1.0
	if _shot_at < 0.0:
		return -1.0
	var u: float = (_clock - _shot_at - BOLT_AT) / _bolt_span()
	return u if u >= 0.0 and u <= 1.0 else -1.0

## [how far the firing hand is off the grip and onto the knob, how far the
## bolt is lifted, how far it is drawn back], each 0 to 1.
func _bolt_worked() -> Vector3:
	if in_reload >= 0.0 and gun.has("clip"):
		# loaded through the top: the bolt held open the whole time
		var p: float = clampf(in_reload, 0.0, 1.0)
		# -- and left open between one clip and the next
		var opening: bool = not in_clip_again
		var closing: bool = not in_clip_more
		var on := 0.0
		var up := 1.0
		var back := 1.0
		if opening:
			on = smoothstep(0.0, 0.05, p) * (1.0 - smoothstep(0.18, 0.24, p))
			up = smoothstep(0.05, 0.10, p)
			back = smoothstep(0.10, 0.17, p)
		if closing:
			on += smoothstep(0.74, 0.80, p) * (1.0 - smoothstep(0.95, 1.0, p))
			up *= 1.0 - smoothstep(0.89, 0.94, p)
			back *= 1.0 - smoothstep(0.81, 0.89, p)
		return Vector3(on, up, back)
	var u: float = _bolt_t()
	if u < 0.0:
		return Vector3.ZERO
	return Vector3(smoothstep(0.0, 0.20, u) * (1.0 - smoothstep(0.80, 1.0, u)),
		smoothstep(0.20, 0.31, u) * (1.0 - smoothstep(0.69, 0.80, u)),
		smoothstep(0.31, 0.46, u) * (1.0 - smoothstep(0.52, 0.69, u)))

## The knob of the bolt where it is now, in the weapon's frame.
func _bolt_knob(wk: Vector3) -> Vector3:
	var rel: Vector3 = GunModel.MODELS["sniper"].BOLT_KNOB - _bolt_home
	var own: Variant = (GunModel.MODELS.get(String(gun.get("id", "")), GunModel.MODELS["sniper"]) as GDScript) \
		.get_script_constant_map().get("BOLT_KNOB")
	if own is Vector3:
		rel = (own as Vector3) - _bolt_home
	return _bolt_home + rel.rotated(Vector3(0, 0, 1), BOLT_LIFT * wk.y) + Vector3(0, 0, BOLT_DRAW * wk.z)

const SLIDE_TRAVEL := 0.030
const BOLT_TRAVEL := 0.028

## Each shot: the trigger pulled and let go, the slide (or the bolt) back
## and home again -- and held back on an empty magazine, as a slide stop holds
## it -- the hammer down and cocked again by the slide; and only as many
## rounds in the magazine as are left in it.
func _work_action() -> void:
	var t: float = _clock - _shot_at if _shot_at >= 0.0 else 99.0
	# the trigger, and the finger on it (`_grip_fingers`): back with the shot
	# and let go -- kept back while it is being held, or, for a man whose hand
	# nobody here is told about, while the shots keep coming
	var cd: float = float(gun.get("cd", 1.0))
	var stay: float = maxf(0.09, cd * 1.4 if cd < 0.25 else 0.0)
	var step: float = clampf(_clock - _pull_at, 0.0, 0.1)
	_pull_at = _clock
	var want: bool = in_reload < 0.0 and (t < stay or squeezing)
	trig_back = move_toward(trig_back, 1.0 if want else 0.0, step * (30.0 if want else 9.0))
	var hand: bool = gun.get("hand", false)
	var big: bool = is_instance_valid(_recoil_n)
	var span: float = 0.075 if hand else (0.13 if big else 0.055)
	var u: float = clampf(t / span, 0.0, 1.0)
	var back: float = sin(PI * u) if u < 1.0 else 0.0
	# empty: the follower lifts the stop and it stays back
	var locked: bool = in_rounds == 0 and _action() == "auto"
	if locked and (u >= 0.5 or _shot_at < 0.0):
		back = 1.0
	if is_instance_valid(_slide_n):
		_slide_n.position = Vector3(0.0, 0.0, back * SLIDE_TRAVEL)
	if is_instance_valid(_bolt_n):
		if _action() == "bolt":
			var wk: Vector3 = _bolt_worked()
			_bolt_n.position = _bolt_home + Vector3(0.0, 0.0, BOLT_DRAW * wk.z)
			_bolt_n.rotation = Vector3(0.0, 0.0, BOLT_LIFT * wk.y)
		else:
			_bolt_n.position = Vector3(0.0, 0.0, back * float(_bolt_n.get_meta("travel", BOLT_TRAVEL)))
	if big:
		# the barrel slammed back, and its springs bringing it home slower
		_recoil_n.position = Vector3(0.0, 0.0, RECOIL_TRAVEL * smoothstep(0.0, 0.022, t)
			* (1.0 - smoothstep(0.035, 0.20, t)))
	if is_instance_valid(_trig_n):
		_trig_n.rotation = Vector3(-0.30 * trig_back, 0.0, 0.0)
	if is_instance_valid(_ham_n):
		# down on the pin when it fires; cocked again as the slide goes back
		var fallen: float = 0.0
		if t < span:
			fallen = 1.0 - smoothstep(span * 0.15, span * 0.5, t) if is_instance_valid(_slide_n) or locked \
				else 1.0 - smoothstep(0.1, 0.35, t)
		_ham_n.rotation = Vector3(-0.85 * fallen, 0.0, 0.0)
	_feed_rounds(t, span)
	if _drum != null:
		_drum.work(self, _cyl_turns, t)
	elif is_instance_valid(_cyl_n):
		_work_revolver(t)
	elif gun.get("break", false) and is_instance_valid(_crane_n):
		_work_break()

## A break-open launcher: the barrel tipped down on its hinge, the fired case
## drawn out of it and dropped, a round put in, and shut again.
const BREAK_OPEN := 0.78
## [the round in its breech, the fired case], on the barrel; and that case thrown
## out already.
var _breech: Array = []
var _case_out := false
func _work_break() -> void:
	var p: float = clampf(in_reload, 0.0, 1.0) if in_reload >= 0.0 else 0.0
	_crane_n.rotation = Vector3(-BREAK_OPEN * smoothstep(0.02, 0.14, p) * (1.0 - smoothstep(0.82, 0.92, p)), 0.0, 0.0)
	var live: Node3D = _breech[0]
	var spent: Node3D = _breech[1]
	if in_reload < 0.0:
		spent.position = BREECH
		live.visible = in_rounds != 0
		if in_rounds != 0:
			_case_out = false
	else:
		live.visible = p >= IN_BREECH_AT
		var out: float = smoothstep(0.13, 0.21, p)
		spent.position = BREECH + Vector3(0.0, 0.0, 0.050 * out)
		if p >= 0.21 and not _case_out:
			_case_out = true
			var bas: Basis = spent.global_transform.basis.orthonormalized()
			drop_case(spent.global_position, bas * Vector3(randf_range(-0.2, 0.2), 0.3, 0.8), bas,
				GunModel.DrumAction.Model.spent_case())
	spent.visible = not live.visible and not _case_out

## Shots since the magazine in it went in: what is left in it, for a man
## whose count nobody here has been told (another player's).
var _fired := 0
## This reload: the old magazine is out, and what goes in next is full.
var _mag_fresh := false

## The rounds in the magazine: one fewer with every shot, and the rest pushed
## up a place by the spring as the bolt goes forward over them. Where a window
## shows the whole of it the stack gets shorter from the bottom, shot by shot;
## through the lips alone only the last few are ever seen to go.
func _feed_rounds(t: float, span: float) -> void:
	if not is_instance_valid(_rounds_mm) or _rounds_mm.multimesh == null:
		return
	var full: int = maxi(int(gun.get("mag", 1)), 1)
	if in_reload < 0.0:
		if _mag_fresh:
			_fired = 0
		_mag_fresh = false
	elif is_instance_valid(_mag) and not _mag.visible:
		_mag_fresh = true
	var left: int = in_rounds
	if _mag_fresh:
		left = full
	elif left < 0:
		# more than it holds: he changed it where it was not seen
		if _fired > full:
			_fired = 1
		left = full - _fired
	# how far the next one has come up: as the bolt comes home
	var fed := 1.0
	if _shot_at >= 0.0 and not _mag_fresh and in_reload < 0.0:
		fed = smoothstep(0.52, 0.69, (t - BOLT_AT) / _bolt_span()) if _action() == "bolt" \
			else smoothstep(0.5, 1.0, t / span)
	if fed <= 0.0:
		# not stripped off the top yet
		left += 1
		fed = 1.0
	left = clampi(left, 0, full)
	var mm: MultiMesh = _rounds_mm.multimesh
	var n: int = mm.instance_count
	mm.visible_instance_count = ceili(float(n * left) / float(full)) if _rounds_mm.get_meta("whole", false) \
		else mini(left, n)
	_rounds_mm.position = (_rounds_mm.get_meta("step", Vector3.ZERO) as Vector3) * (1.0 - fed)
	# the top one is on the other side each time
	_rounds_mm.scale.x = -1.0 if _rounds_mm.get_meta("rows", false) and left % 2 == 1 else 1.0

## A grenade launcher's drum, while he has one (`drum_action.gd`).
var _drum: GunModel.DrumAction = null
## What is in the chambers of a weapon that turns to fire, while he has one; and
## of those he has put away, by the weapon's id, which had nothing in them and how
## far round it was.
var _chambers: GunModel.Chambers = null
var _emptied := {}

## A case let go of, its base at `at` in the world, going `v` besides his own way.
func drop_case(at: Vector3, v: Vector3, bas: Basis, mesh: Mesh) -> void:
	if not is_inside_tree() or not visible:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > EJECT_NEAR * EJECT_NEAR:
		return
	Effects.casing(get_tree().current_scene, at + bas * mesh.get_aabb().get_center(), v + _vel_s, bas, Vector3.ONE,
		Color.WHITE, null, floor_fn, mesh)

## A revolver's cylinder and its crane (`GunModel`, `revolver.gd`).
var _crane_n: Node3D = null
var _cyl_n: Node3D = null
## Chambers the cylinder has turned on since it was full.
var _cyl_turns := 0
## This reload: the fired ones are out, and the fresh ones in and the loader
## that brought them let go of.
var _rev_out := false
var _rev_in := false
const CRANE_OPEN := 1.35

## The cylinder turns a chamber, the next one up under the hammer as it is
## cocked by the trigger -- a sixth of a turn, anticlockwise from behind; and
## to reload the crane swings out to the left, the rod throws out those that
## have been fired, a loader puts one in each chamber that has none, and it
## swings home.
func _work_revolver(t: float) -> void:
	var turn: float = float(_cyl_turns - 1) + smoothstep(0.03, 0.16, t) if _cyl_turns > 0 else 0.0
	_cyl_n.rotation = Vector3(0.0, 0.0, fposmod(turn * GunModel.Chambers.STEP, TAU))
	var left: int = GunModel.Chambers.left_in(self)
	var p: float = clampf(in_reload, 0.0, 1.0) if in_reload >= 0.0 else 0.0
	_crane_n.rotation = Vector3(0.0, 0.0,
		CRANE_OPEN * smoothstep(0.02, 0.14, p) * (1.0 - smoothstep(0.76, 0.90, p)))
	if in_reload < 0.0:
		_rev_out = false
		_rev_in = false
	_chambers.push(0.024 * smoothstep(0.19, 0.27, p) if not _rev_out else 0.0)
	if p >= 0.27 and not _rev_out:
		_rev_out = true
		var bas: Basis = _chambers.way()
		for at in _chambers.clear(_cyl_turns, left):
			drop_case(at, bas * Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(0.3, 0.7))
				+ Vector3(0.0, randf_range(-0.9, -0.3), 0.0), bas, GunModel.spent_brass(String(gun["id"])))
	if p >= LOADED_AT and not _rev_in:
		_rev_in = true
		if is_instance_valid(_held):
			var hx: Transform3D = _held.global_transform
			drop_case(hx.origin + hx.basis.z * 0.004, hx.basis * Vector3(-0.25, 0.0, 0.35), hx.basis.orthonormalized(),
				_loader())
	_chambers.draw(_cyl_turns, left, fresh(left) if p >= LOADED_AT else 0)

## A loader with nothing in it: a disc and the knob that lets go of the rounds.
static func _loader() -> Mesh:
	return MeshKit.once(&"speedloader", func() -> Mesh:
		var st := MeshKit.begin()
		MeshKit.cone(st, 0.0180, 0.0185, 0.012, 0.0016, Vector3.ZERO, 18)
		MeshKit.cone(st, 0.0075, 0.0085, 0.027, 0.012, Vector3.ZERO, 12)
		return MeshKit.finish(st, MeshKit.mat(Color(0.075, 0.075, 0.08), 0.6, 0.15)))

## What the support hand brings from the pouch while reloading: a shell for a
## gun loaded a shell at a time, in its load's colour; six rounds in a
## speedloader for a revolver. Hung in the hand, shown only while it is held.
var _held: Node3D = null

func _held_item(g: Dictionary) -> void:
	if is_instance_valid(_held):
		_held.queue_free()
	_held = null
	_well_mm = null
	if g.get("revolver", false):
		# (which rounds are in it, and where: `_pose_loader`)
		_held = Node3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = GunModel.cartridge(String(g["id"]))
		mm.instance_count = GunModel.Chambers.N
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Rounds"
		mmi.multimesh = mm
		_held.add_child(mmi)
		_held.add_child(MeshKit.mi(_loader(), "Loader"))
	elif g.has("clip"):
		# a stripper clip: the rounds one over another on a strip of steel
		_held = Node3D.new()
		var n: int = int(g["clip"])
		var cm: ArrayMesh = GunModel.cartridge(String(g["id"]))
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.mesh = cm
		mm2.instance_count = n
		for i in n:
			mm2.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, float(i) * CLIP_STEP, 0.0)))
		var mmi2 := MultiMeshInstance3D.new()
		mmi2.name = "Rounds"
		mmi2.multimesh = mm2
		_held.add_child(mmi2)
		# the strip, up the back of the rims, its edges turned in over them
		var cs := MeshKit.begin()
		var sh: float = float(n) * CLIP_STEP + 0.004
		var sc: float = float(n - 1) * CLIP_STEP * 0.5
		MeshKit.box(cs, Vector3(0.0125, sh, 0.0012), Vector3(0.0, sc, 0.0010))
		for sx in [-1.0, 1.0]:
			MeshKit.box(cs, Vector3(0.0010, sh, 0.0040), Vector3(sx * 0.0060, sc, -0.0010))
		_held.add_child(MeshKit.mi(MeshKit.finish(cs, MeshKit.mat(Color(0.42, 0.42, 0.43), 0.4, 0.8)), "Strip"))
		# and what is in the magazine
		_well_mm = MultiMesh.new()
		_well_mm.transform_format = MultiMesh.TRANSFORM_3D
		_well_mm.mesh = cm
		_well_mm.instance_count = 5
		# (one of them put somewhere before it is hung on the gun: see
		# `MeshKit.own_batch`)
		_well_mm.set_instance_transform(0, Transform3D.IDENTITY)
		var wmi := MultiMeshInstance3D.new()
		wmi.name = "WellRounds"
		wmi.multimesh = _well_mm
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gun_node.add_child(wmi)
	elif g.get("bow", false):
		_held = MeshKit.mi(Arrows.mesh(), "Arrow")
	elif g.get("break", false):
		_held = MeshKit.mi(GunModel.DrumAction.Model.grenade(), "Grenade")
	elif Firearm.shell_gun(g) and g.get("shells", false):
		_held = MeshKit.mi(GunModel.shotshell(Firearm.shell_col(g)), "Shell")
	if _held == null:
		return
	_held.name = "Held"
	_held.visible = false
	for c in _held.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _held is GeometryInstance3D:
		(_held as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if g.has("clip") or _chambers != null or not _breech.is_empty():
		# square to the weapon (`_pose_clip`), or to what of it is open (`_pose_loader`, `_breech_hand`)
		gun_node.add_child(_held)
	elif not _hand_l.is_empty() and is_instance_valid(_hand_l.get("palm")):
		(_hand_l["palm"] as Node3D).add_child(_held)
		# across the fingers, a little off the palm
		_held.position = Vector3(0.0, -0.035, 0.025)
		_held.rotation = Vector3(0.0, PI * 0.5, 0.0)
	else:
		_held.queue_free()
		_held = null

## The pump's part, and how far back it is.
var _pump_n: Node3D = null
const PUMP_STROKE := 0.085
func _pump_back() -> float:
	if in_pump < 0.0 or not is_instance_valid(_pump_n):
		return 0.0
	return PUMP_STROKE * sin(PI * clampf(in_pump, 0.0, 1.0))

## The charging handle, for the pull at the end of a reload from empty: on
## the top at the back of an AR, the left side of a SCAR, and the bolt carrier
## on the right of an AK. Where it is, which way the hand's palm faces to take
## it, and where the elbow goes to get there. The hand went to the handle
## itself, centre of the fist on it, and the AK's is on the far side of the
## receiver from the support hand: the arm went through the weapon to reach it.
func _charge_at() -> Vector3:
	match String(gun.get("id", "")):
		"fifty":
			return _bolt_n.get_meta("handle", Vector3(0.059, 0.014, -0.08)) if is_instance_valid(_bolt_n) \
				else Vector3(0.059, 0.014, -0.08)
		"ak":
			return Vector3(0.034, 0.012, -0.05)
		"scar":
			return Vector3(-0.040, 0.014, -0.17)
		_:
			return Vector3(0.0, 0.030, 0.105)

## [palm faces (weapon frame), grip axis, grip radius, elbow pole (torso)]
func _charge_grip() -> Array:
	match String(gun.get("id", "")):
		"ak", "fifty":
			# over the top, fingers down onto the knob on the right
			return [Vector3(0.35, -1.0, 0.0), Vector3(0.0, 0.0, 1.0), 0.010, Vector3(-0.7, 0.7, 0.3)]
		"scar":
			# from the left side, as the handle is
			return [Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), 0.010, Vector3(-1.0, -0.2, 0.3)]
		_:
			# from above, two fingers either side of the T and pulled back
			return [Vector3(0.0, -1.0, -0.5), Vector3(1.0, 0.0, 0.0), 0.008, Vector3(-0.8, 0.5, 0.3)]

## Both hands onto it. The support hand leaves the fore-end during a reload and
## goes to the magazine, to the pouch on his belt, and back.
func _hold_weapon() -> void:
	var to_torso := torso.global_transform.affine_inverse()
	var wm := weapon_mount.global_transform
	var gn: Transform3D = wm * gun_node.transform if is_instance_valid(gun_node) else wm
	var gb: Basis = gn.basis.orthonormalized()
	if is_instance_valid(_pump_n):
		_pump_n.position = Vector3(0.0, 0.0, _pump_back())
	_work_action()
	# the firing hand on the grip, or off it to the bolt
	var bw: Vector3 = _bolt_worked()
	var on_r: Vector3 = wm * Firearm.GRIP_R
	if bw.x > 0.0:
		var knob: Vector3 = gn * _bolt_knob(bw)
		# out to the right of the stock on the way, not through it
		on_r = on_r.lerp(knob, bw.x) + gb * Vector3(0.05, -0.01, 0.0) * sin(PI * bw.x)
	# lying down the elbows are what he is propped on: out, and on the ground
	var lie: float = prone_amount()
	var dn: Vector3 = to_torso.basis.orthonormalized() * -global_transform.basis.y.normalized()
	_two_bone(arm_r, fore_r, to_torso * on_r, ARM_1, ARM_2,
		Vector3(0.55, -1.0, 0.35).lerp(dn + Vector3(0.45, 0.0, 0.0), lie))
	var grip: Vector3 = to_torso * (wm * _grip_l())
	var pole := Vector3(-0.45, -1.0, 0.15).lerp(dn + Vector3(-0.45, 0.0, 0.0), lie)
	# what the support hand closes on through a reload: [point, axis, radius,
	# palm], all in the world, or empty for an open hand
	var hold: Array = []
	if in_reload >= 0.0:
		var p: float = clampf(in_reload, 0.0, 1.0)
		var to_gun: Transform3D = gn.affine_inverse()
		var fore: Vector3 = to_gun * (wm * _grip_l())
		var pouch: Vector3 = to_gun * (torso.global_transform * Vector3(-0.17, 0.04, -0.15))
		var r: Array = _reload_hand(p, fore, pouch)
		var at: Vector3 = r[0]
		if is_instance_valid(_mag):
			_mag.visible = r[1] != null
			_mag.position = r[1] if r[1] != null else Vector3.ZERO
		match String(r[2]):
			"mag":
				if gun.get("hand", false) or _mag_wide():
					# under the base of the grip (or of a box or a drum, too
					# wide to get the fingers round), palm up, pushing it home
					hold = [gn * at, gb * Vector3(0.0, 0.0, 1.0), 0.014, gb * Vector3(0.0, 1.0, 0.0)]
				else:
					# palm on the left side of it, fingers round the front
					var rad: float = clampf(minf(_mag_box.size.z, 0.07) * 0.5, 0.016, 0.034) \
						if _mag_box.size != Vector3.ZERO else 0.025
					hold = [gn * at, gb * Vector3(0.0, -1.0, 0.0), rad, gb * Vector3(1.0, 0.0, 0.0)]
			"round":
				hold = [gn * at, gb * Vector3(0.0, 0.0, 1.0), 0.020, gb * Vector3(0.5, 1.0, 0.0).normalized()]
			"shell", "loader", "clip", "arrow":
				var rr: float = {"shell": 0.012, "loader": 0.012, "clip": 0.010, "arrow": 0.006}[String(r[2])]
				hold = [gn * at, gb * Vector3(0.0, 0.0, 1.0), rr, gb * Vector3(0.0, 1.0, 0.0)]
				if String(r[2]) == "loader":
					# by the knob at the back of it, from below and to the left
					hold[3] = gb * Vector3(0.55, 0.85, 0.0).normalized()
				if String(r[2]) == "clip":
					# from over the top of it, the palm down
					hold[3] = gb * Vector3(0.35, -1.0, 0.0).normalized()
		if is_instance_valid(_held):
			_held.visible = String(r[2]) in ["shell", "loader", "clip", "arrow", "round"]
		_pose_clip(p, at)
		var tgt: Vector3 = gn * at
		if not hold.is_empty():
			# the fist sits to the palm's side of what it holds, not in it
			tgt -= (hold[3] as Vector3).normalized() * (float(hold[2]) + FINGER_R) * 0.8
		grip = to_torso * tgt
	elif is_instance_valid(_mag):
		_mag.visible = not in_spent
		_mag.position = Vector3.ZERO
	if in_reload < 0.0 and is_instance_valid(_held):
		_held.visible = false
		_pose_clip(-1.0, Vector3.ZERO)
	# On a bipod a fifty is steadied from under the butt, not the fore-end:
	# the support hand goes back to the rear grip once the legs are down.
	if is_instance_valid(_bipod_n) and String(gun.get("id", "")) == "fifty" and in_reload < 0.0:
		var rear := Vector3(0.0, -0.10, 0.10 + float(gun.get("stock", 0.0)) - 0.09)
		grip = grip.lerp(to_torso * (wm * rear), smoothstep(0.75, 1.0, _bipod))
	# From empty, the fresh magazine in, the hand goes up to the charging
	# handle, pulls it back and lets it fly, then back to the fore-end.
	var charging := false
	if in_reload >= 0.72 and in_reload_empty and not gun.get("shells", false) \
			and not gun.get("hand", false) and _action() != "bolt":
		var q: float = (in_reload - 0.72) / 0.28
		var pull: float = 0.07 * smoothstep(0.40, 0.65, q) * (1.0 - smoothstep(0.72, 0.78, q))
		var cg: Array = _charge_grip()
		var handle_w: Vector3 = gn * (_charge_at() + Vector3(0.0, 0.0, pull))
		var palm: Vector3 = (gb * (cg[0] as Vector3)).normalized()
		var on: Vector3 = to_torso * (handle_w - palm * (float(cg[2]) + FINGER_R) * 0.8)
		var k: float = smoothstep(0.0, 0.32, q) * (1.0 - smoothstep(0.82, 1.0, q))
		# up and over, not straight through the receiver
		var lift: Vector3 = to_torso.basis * (gb * Vector3(-0.06, 0.07, 0.0)) * sin(PI * k) * 0.6
		grip = grip.lerp(on, k) + lift
		pole = pole.lerp(cg[3], smoothstep(0.0, 0.6, k))
		charging = k > 0.5
		if charging:
			hold = [handle_w, gb * (cg[1] as Vector3), float(cg[2]), palm]
	var bh: float = _bipod_hand()
	if bh > 0.0:
		grip = grip.lerp(to_torso * _bipod_grip(), bh)
	_two_bone(arm_l, fore_l, grip, ARM_1, ARM_2, pole)
	if bh > 0.5:
		# a hand round a leg, not holding the fore-end
		_relax_hand(_hand_l)
		_show_fingers(_hand_l, _hands_near() and visible)
		_hands_on_weapon_r(wm)
		return
	if in_reload >= 0.0 or charging:
		_hands_on_weapon_r(wm)
		if _hand_l.is_empty():
			return
		var near: bool = _hands_near() and visible
		_show_fingers(_hand_l, near)
		if hold.is_empty() or not near:
			_relax_hand(_hand_l)
		else:
			_grip_fingers(_hand_l, hold[0], hold[1], hold[2], hold[3], false)
		return
	_hands_on_weapon(wm, grip)

## Only the firing hand on the weapon.
func _hands_on_weapon_r(wm: Transform3D) -> void:
	if _hand_r.is_empty():
		return
	var near: bool = _hands_near() and visible
	_show_fingers(_hand_r, near)
	if near:
		_grip_right(wm)

## The firing hand's fingers: round the grip, one on the trigger; or round
## the knob of a bolt while he works it.
func _grip_right(wm: Transform3D) -> void:
	var wb: Basis = wm.basis.orthonormalized()
	var bw: Vector3 = _bolt_worked()
	if bw.x > 0.6 and is_instance_valid(gun_node):
		var up: Vector3 = Vector3(0.0, 1.0, 0.0).rotated(Vector3(0, 0, 1), BOLT_LIFT * bw.y)
		_grip_fingers(_hand_r, wm * gun_node.transform * _bolt_knob(bw), wb * Vector3(0.0, 0.0, -1.0),
			0.010, wb * -up, false)
		return
	_grip_fingers(_hand_r, wm * Firearm.GRIP_R, wb * Vector3(0.0, -0.96, 0.27).normalized(),
		0.016, wb * Vector3(-1.0, 0.0, 0.0), true)

## The fingers round the pistol grip and the fore-end, while the weapon is in
## the hands and somebody is close enough to see them.
func _hands_on_weapon(wm: Transform3D, grip_l_t: Vector3) -> void:
	if _hand_r.is_empty():
		return
	var near: bool = _hands_near() and visible
	_show_fingers(_hand_r, near)
	_show_fingers(_hand_l, near)
	if not near:
		return
	var wb: Basis = wm.basis.orthonormalized()
	var hand_gun: bool = gun.get("hand", false)
	# the pistol grip raked back a little, its line up and down the weapon
	var grip_axis: Vector3 = wb * Vector3(0.0, -0.96, 0.27).normalized()
	_grip_right(wm)
	if in_reload >= 0.0:
		_relax_hand(_hand_l)
		return
	if hand_gun:
		# the support hand cups the firing hand
		_grip_fingers(_hand_l, wm * (Firearm.GRIP_R + Vector3(0.0, -0.01, 0.0)), grip_axis, 0.03,
			wb * Vector3(1.0, 0.0, 0.0), false)
		return
	if gun.has("foregrip"):
		# round the fore grip, up and down it, the palm on its left side
		_grip_fingers(_hand_l, torso.global_transform * grip_l_t, wb * Vector3(0.0, -1.0, 0.06),
			0.014, wb * Vector3(1.0, 0.0, 0.0), false)
		return
	# under the fore-end, along the barrel
	_grip_fingers(_hand_l, torso.global_transform * grip_l_t, wb * Vector3(0.0, 0.0, -1.0), 0.022,
		wb * Vector3(0.0, 1.0, 0.0), false)

## How far a hand is off the grip at `g` (radius `r`): its knuckles a finger
## off the grip's surface, when its fingers are worked (`_grip_fingers`);
## the middle of the fist on it otherwise.
func _hand_off(h: Dictionary, fo: Node3D, g: Vector3, r: float) -> float:
	if not h.is_empty() and bool(h.get("live", false)) and is_instance_valid(h.get("palm")) \
			and (h["palm"] as Node3D).is_visible_in_tree():
		var kn: Vector3 = (h["palm"] as Node3D).global_transform * Vector3(0, -0.045, 0)
		return absf(kn.distance_to(g) - (r + FINGER_R))
	return (fo.global_transform * Vector3(0, -ARM_2, 0)).distance_to(g)

## The arm `wrist` is on bent again so the wrist is where a palm at `palm_at`
## (in a hand turned to `bw`) hangs from it at rest -- elbow kept where it
## points. Only if that is more than a little way from where it is.
const PALM_REST := Vector3(0, -0.05, 0)
func _reach_palm(wrist: Node3D, palm_at: Vector3, bw: Basis) -> void:
	var fo := wrist.get_parent() as Node3D
	var arm := fo.get_parent() as Node3D if fo != null else null
	var par := arm.get_parent() as Node3D if arm != null else null
	if par == null or not (arm == arm_l or arm == arm_r):
		return
	var want: Vector3 = palm_at - bw * PALM_REST
	if want.distance_squared_to(wrist.global_position) < 0.008 * 0.008:
		return
	var t: Vector3 = par.global_transform.affine_inverse() * want
	var pole: Vector3 = arm.transform * fo.position - arm.position
	_two_bone(arm, fo, t, fo.position.length(), wrist.position.length(), pole)

## Two bone IK with a pole. `root` and `mid` are a limb modelled down its own
## -Y; `target` is in the root's parent space; `pole` says which way the joint
## in the middle should point, in that same space. Arms and legs both come
## through here -- the only difference between an elbow and a knee is the pole.
func _two_bone(root: Node3D, mid: Node3D, target: Vector3, l1: float, l2: float,
		pole: Vector3) -> void:
	var v: Vector3 = target - root.position
	var dist: float = v.length()
	if dist < 1e-4:
		return
	var dir: Vector3 = v / dist
	var d: float = clampf(dist, absf(l1 - l2) + 0.02, l1 + l2 - 0.003)
	var p: Vector3 = pole - dir * pole.dot(dir)
	if p.length() < 1e-3:
		p = Vector3.FORWARD - dir * Vector3.FORWARD.dot(dir)
	if p.length() < 1e-3:
		p = Vector3.RIGHT
	p = p.normalized()
	var ca: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var sa: float = sqrt(1.0 - ca * ca)
	var upper: Vector3 = dir * ca + p * sa
	var joint: Vector3 = root.position + upper * l1
	var lower: Vector3 = (root.position + dir * d - joint).normalized()
	var x_axis: Vector3 = dir.cross(p).normalized()
	var y_axis: Vector3 = -upper
	var b := Basis(x_axis, y_axis, x_axis.cross(y_axis))
	root.transform.basis = b
	var ll: Vector3 = b.inverse() * lower
	mid.rotation = Vector3(atan2(-ll.z, -ll.y), 0.0, 0.0)

## How far each hand is from where it should be on the current weapon, and how
## far each foot is from the floor: what the rig is for, as numbers.
func rig_error() -> Dictionary:
	var out := {"hand_r": 0.0, "hand_l": 0.0, "foot_l": 0.0, "foot_r": 0.0}
	if has_gun():
		var wm := weapon_mount.global_transform
		out["hand_r"] = _hand_off(_hand_r, fore_r, wm * Firearm.GRIP_R, 0.016)
		# a hand gun's support hand cups the firing hand (`_hands_on_weapon`)
		var lg: Vector3 = Firearm.GRIP_R + Vector3(0.0, -0.01, 0.0) if gun.get("hand", false) else _grip_l()
		out["hand_l"] = _hand_off(_hand_l, fore_l, wm * lg, 0.03 if gun.get("hand", false) else 0.022)
	# on a wall: how far each hand and foot is from the face it should be on
	if in_action in ["wall", "ladder"]:
		var fwd: Vector3 = -global_transform.basis.z
		out["hand_r"] = absf((fore_r.global_transform * Vector3(0, -ARM_2, 0) - in_point).dot(fwd))
		out["hand_l"] = absf((fore_l.global_transform * Vector3(0, -ARM_2, 0) - in_point).dot(fwd))
		out["foot_l"] = absf((foot_l.global_position - in_point).dot(fwd))
		out["foot_r"] = absf((foot_r.global_position - in_point).dot(fwd))
		return out
	for pair in [["foot_l", foot_l], ["foot_r", foot_r]]:
		var at: Vector3 = (pair[1] as Node3D).global_position
		out[pair[0]] = at.y - SOLE - (global_position.y + _floor_under(at))
	return out
