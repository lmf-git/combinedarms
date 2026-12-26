class_name WoundView
extends Node3D
## What the bullet camera shows when the round it is riding goes into a man:
## his insides drawn through him, as an X-ray -- his skeleton and his organs
## round where it went in, faint -- and the round going on through them, slowed
## right down, the camera still on it. Each bone and organ it meets lights up
## and is named as it gets there, and it crawls through each one, the bones
## breaking as they are broken in him from then on (`Insides.one`); out the far
## side, how hard he took it (`Organs.harm`).
##
## Made once, at the moment of the hit, where everything was then, and then
## kept on him: each bone and organ on the joint it belongs to, and the round's
## way through him on the joint it went in by (`_follow`). Made and left where
## he was, it stood there upright while he flinched, staggered and fell -- and
## in a shared match, where nothing is slowed, walked on without it. When the
## round kills him it goes on with the body he falls as (`Ragdoll`). Only
## for the round being ridden, so it costs nothing anywhere else. Its clock is
## the screen's, not the game's: the game is already slowed.

## How fast the ride goes through him, metres a real second; and inside
## something it hit.
const SPEED := 0.30
const SPEED_IN := 0.075
## How far before and after him the ride starts and ends.
const LEAD := 0.30
const TAIL := 0.30
## How long it holds once the ride is over.
const HOLD := 1.6
## How solid the things it goes through are drawn.
const LIT := 0.85

var _path: Array = []
var _entry := Vector3.ZERO
var _dir := Vector3.FORWARD
var _end := Vector3.ZERO
var _k := 1.0
## The ride's way along: metres from where it started (`LEAD` before him).
var _s := 0.0
var _len := 0.0
## One thing it goes through (`p`, a step of the path), and how far along the ride it goes
## into it and is out of it.
class Met:
	var mesh: MeshInstance3D
	var p: Array
	var into := 0.0
	var out := 0.0
	## And how far along it has done to it what it does: half way through a long bone,
	## which snaps then, and at the far side of anything else.
	var done := 0.0
	## What is said of it, the first time something of that name is met.
	var line := ""
	## What has been done to it, this round last (`Insides.done_to`).
	var hits: Array = []
	var lit := false
	var left := false

	func bone() -> bool:
		return p[13]

	## Not one that is holed, as the skull is, but one that snaps.
	func long() -> bool:
		return bone() and int(p[11]) == Organs.CAP

var _met: Array[Met] = []
var _trail: MeshInstance3D = null
var _sum: Label3D = null
var _log: Label = null
var _ride: Ride = null
var _done_at := -1
## The camera riding through him, and the round itself, held where it came
## out of him while the ride goes through (`ride_on`): when the ride gets out
## the far side the camera goes back onto it, flying on.
var _cam: ChaseCamera = null
var _round: Node3D = null
## Only the camera riding the round draws it: drawn over everything, the
## scope's own camera saw it through him from across the field long after the
## ride had gone (`ScopeView`).
const XRAY_LAYER := 1 << 18
## The names down the side of the screen.
var _names: CanvasLayer = null
## Whose insides these are, followed: the figure (`Pilot`), or the body he
## fell as (`Ragdoll`), either answering `Organs.frames`' keys.
var _src: Node = null
## The joint the round went in by, and its frame at the hit: everything not on
## a bone of its own (the ride, the trail, the wounds) moves with it.
var _anchor_key := ""
## This node's place in that joint's frame.
var _anchor_off := Transform3D()
## [mesh, joint key, its place in that joint's frame].
var _bones: Array = []

func _ready() -> void:
	# after whoever gives the screen to a camera or takes it back
	process_priority = 1000
	# Placed every frame onto him as he is drawn (`_follow`): interpolated as
	# well, it was drawn between two of its own frames, a step behind him.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

static var _mats: Dictionary = {}

## The round as the camera rides it through him: drawn over everything, and
## carrying what the camera asks of a ride.
class Ride extends Node3D:
	var vel := Vector3.FORWARD
	func ride_scale() -> float:
		return 0.032

static func _mat(col: Color, alpha: float, vcol := false) -> StandardMaterial3D:
	var k := "%s%.2f%s" % [col.to_html(), alpha, str(vcol)]
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true
		m.cull_mode = BaseMaterial3D.CULL_BACK
		m.albedo_color = Color(col.r, col.g, col.b, alpha)
		m.vertex_color_use_as_albedo = vcol
		m.render_priority = 10
		_mats[k] = m
	return _mats[k]

## Shown for the hit just taken by `fig` (its `last_path`), in `parent`.
static func show_hit(parent: Node, fig: Pilot, k: float) -> WoundView:
	if not is_instance_valid(fig) or fig.last_part == "":
		return null
	return show_path(parent, fig.last_path, fig.last_entry, fig.last_dir, Organs.frames(fig), k, fig)

## Shown for a round that went in at `entry` going `dir` through `path`
## (`Organs.trace_in`) of a man whose insides are in `frs` (`Organs.frames`).
## `src`, when given, is whose they are: followed as he moves (`_follow`).
static func show_path(parent: Node, path: Array, entry: Vector3, dir: Vector3, frs: Array, k: float,
		src: Node = null) -> WoundView:
	# where it breaks his skin, and not where it met the plain shapes he is hit by
	if src != null and src.has_method("skin_met"):
		entry = src.call("skin_met", entry, dir.normalized())
	var v := WoundView.new()
	v.name = "WoundView"
	v.top_level = true
	parent.add_child(v)
	v._src = src
	v._frames0 = frs
	v._build(path, entry, dir, frs, k)
	v._pin(entry)
	# onto him as he is drawn from the first frame: the round is traced through
	# him as the last tick had him, a step off that
	v._follow()
	return v

var _frames0: Array = []

## The key of the joint in `frs` whose frame is nearest `at`.
static func _nearest(frs: Array, at: Vector3) -> int:
	var best := -1
	var bd := INF
	for i in frs.size():
		var d: float = ((frs[i][1] as Transform3D).origin).distance_squared_to(at)
		if d < bd:
			bd = d
			best = i
	return best

## Each piece onto its joint, and the rest onto the one the round went in by.
## Built while this sits at the origin, so the world is its own frame here.
func _pin(entry: Vector3) -> void:
	if _src == null or _frames0.is_empty():
		return
	var ai := _nearest(_frames0, entry)
	_anchor_key = String(_frames0[ai][3])
	_anchor_off = (_frames0[ai][1] as Transform3D).affine_inverse()
	for b in _bones:
		var mi := b[0] as MeshInstance3D
		var fi: int = _nearest(_frames0, b[1] as Vector3) if b[1] is Vector3 else int(b[1])
		var fxf: Transform3D = _frames0[fi][1]
		b[1] = String(_frames0[fi][3])
		b.append(fxf.affine_inverse() * mi.global_transform)

## Onto where he is now. A figure that has fallen is followed into the body
## it fell as; one with nothing left to follow is left where it last was.
func _follow() -> void:
	if _src == null or _anchor_key == "":
		return
	var rebase := false
	if is_instance_valid(_src) and _src.has_meta(&"ragdoll"):
		var rd: Variant = _src.get_meta(&"ragdoll")
		if is_instance_valid(rd) and (rd as Node).is_inside_tree():
			_src = rd
			rebase = true
	if not is_instance_valid(_src):
		_src = null
		return
	# as he is drawn this frame: the raw physics pose moves in ticks while
	# the body on the screen glides between them
	var frs: Array = Organs.frames(_src as Pilot, true) if _src is Pilot else _src.call("frames", true)
	var now := {}
	for fr in frs:
		now[String(fr[3])] = fr[1]
	if now.is_empty():
		return
	if rebase:
		# Onto the body he fell as from exactly where everything is: its
		# joints are not quite where the figure's were, and taken as they
		# came, everything jumped as he went down.
		if now.has(_anchor_key):
			_anchor_off = (now[_anchor_key] as Transform3D).affine_inverse() * global_transform
		for b in _bones:
			var bm := b[0] as MeshInstance3D
			if b.size() > 2 and is_instance_valid(bm) and now.has(b[1]):
				bm.scale = bm.get_meta("base", bm.scale)
				b[2] = (now[b[1]] as Transform3D).affine_inverse() * bm.global_transform
		return
	if now.has(_anchor_key):
		global_transform = (now[_anchor_key] as Transform3D) * _anchor_off
	for b in _bones:
		var mi := b[0] as MeshInstance3D
		if b.size() > 2 and is_instance_valid(mi) and now.has(b[1]):
			mi.global_transform = (now[b[1]] as Transform3D) * (b[2] as Transform3D)
			if mi.has_meta("base"):
				mi.set_meta("base", mi.scale)

func _build(path: Array, entry: Vector3, dir: Vector3, frs: Array, k: float) -> void:
	_path = path
	_entry = entry
	_dir = dir.normalized()
	_k = k
	# out of the last thing it is in -- not the last it goes into: a lung is
	# entered before a rib at the back of it and left after
	var through := 0.30
	if not path.is_empty():
		through = 0.0
		for p in path:
			through = maxf(through, ((p[4] as Vector3) - entry).dot(_dir))
	_end = entry + _dir * through
	_len = LEAD + through + TAIL
	# his skeleton and organs round the wound, faint: every joint the line
	# comes near
	for fi in frs.size():
		var fr: Array = frs[fi]
		var xf: Transform3D = fr[1]
		var c: Vector3 = xf * Vector3(0, 0.2, 0)
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(c, entry - _dir * 0.3, _end + _dir * 0.3)
		if near.distance_to(c) > 0.55:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = Insides.mesh_for(String(fr[0]), int(fr[2]))
		mi.material_override = _mat(Color.WHITE, 0.13, true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_transform = xf
		_bones.append([mi, fi])
	# the ones it goes through: lit as it gets to them, and named the first
	# time it meets each
	# named, as it gets to each, in a list beside the wound: one line a thing
	var named := {}
	# (on the screen, not in the world: the camera is a hand's width off)
	var layer := CanvasLayer.new()
	_names = layer
	layer.layer = 5
	add_child(layer)
	_log = Label.new()
	_log.add_theme_font_size_override("font_size", 22)
	_log.add_theme_color_override("font_color", Color(1.0, 0.92, 0.75))
	_log.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_log.add_theme_constant_override("outline_size", 6)
	_log.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_log.position = Vector2(-420, -160)
	_log.size = Vector2(400, 320)
	_log.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_log.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_log)
	for p in path:
		var m := Met.new()
		m.p = p
		m.mesh = _shape(p, LIT)
		m.mesh.visible = false
		_bones.append([m.mesh, (p[7] as Transform3D).origin])
		if not named.has(p[0]):
			named[p[0]] = true
			m.line = String(p[0]).to_upper() + ("  (bone)" if m.bone() else "")
		if m.bone():
			m.hits = Insides.done_to(_src, p, 100.0 * k)
		m.into = LEAD + maxf(((p[3] as Vector3) - entry).dot(_dir), 0.0)
		m.out = LEAD + maxf(((p[4] as Vector3) - entry).dot(_dir), 0.0)
		m.done = (m.into + m.out) * 0.5 if m.long() else m.out
		_met.append(m)
	# the line it has taken so far
	_trail = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0025
	cm.bottom_radius = 0.0025
	cm.height = 1.0
	cm.radial_segments = 6
	cm.rings = 1
	_trail.mesh = cm
	_trail.material_override = _mat(Color(1.0, 0.85, 0.3), 0.9)
	_trail.visible = false
	add_child(_trail)
	var dot := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.006
	sm.height = 0.012
	dot.mesh = sm
	dot.material_override = _mat(Color(1.0, 0.9, 0.4), 1.0)
	add_child(dot)
	dot.global_position = entry
	# the round itself, ridden
	_ride = Ride.new()
	_ride.name = "Ride"
	_ride.set_meta(&"bullet_ride", true)
	add_child(_ride)
	var b := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.0035
	bm.height = 0.016
	b.mesh = bm
	b.material_override = _mat(Color(0.95, 0.75, 0.35), 1.0)
	b.rotation = Vector3(PI * 0.5, 0, 0)
	_ride.add_child(b)
	_ride.vel = _dir * 60.0
	_place_ride()
	_sum = Label3D.new()
	var names: Array = []
	for p in Organs.merged(path):
		names.append(String(p[0]))
	_sum.text = "%s  ×%.1f" % [", ".join(names) if not names.is_empty() else "flesh wound", k]
	_sum.font_size = 28
	_sum.outline_size = 8
	_sum.pixel_size = 0.0010
	_sum.no_depth_test = true
	_sum.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sum.modulate = Color(1.0, 0.9, 0.5)
	_sum.render_priority = 12
	_sum.visible = false
	add_child(_sum)
	_sum.global_position = _end + Vector3(0, -0.10, 0)
	_layers(self)

## Straight to the end of its way through him, everything lit: for a picture.
func reveal() -> void:
	_s = _len - TAIL
	for m in _met:
		_light(m)
		_leave(m)
	_sum.visible = true
	_place_ride()

## The round has got to it.
func _light(m: Met) -> void:
	if m.lit:
		return
	m.lit = true
	m.mesh.visible = true
	if not m.bone():
		_tear(m.p[3])
	elif not m.long():
		_break(m)
		_splinter(m.p[3], 2 + int(_k))
	# on their own layer from the moment they are there: left to the next
	# frame, each was seen for one by every camera there is
	_layers(self)
	if m.line != "":
		_log.text += ("\n" if _log.text != "" else "") + m.line

## It has done to it all it is going to (`Met.done`).
func _leave(m: Met) -> void:
	if m.left:
		return
	m.left = true
	if not m.bone():
		_tear(m.p[4])
	else:
		_break(m)
		_splinter(((m.p[3] as Vector3) + (m.p[4] as Vector3)) * 0.5 if m.long() else m.p[4], 6 + int(_k * 3.0))
	_layers(self)

## A dark mouth where it goes into something soft, or out of it.
func _tear(at: Vector3) -> void:
	var w := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.006 + 0.008 * clampf(_k / 3.0, 0.0, 1.0)
	sm.height = sm.radius * 2.0
	w.mesh = sm
	w.material_override = _mat(Insides.WOUND, 0.95)
	add_child(w)
	w.position = at

## The bone as the round has it by now: in two, with the ends out of line, or holed and cracked
## out from the hole.
##
## The crack was a dark plate laid across the bone, square to the round. The camera is right
## behind the round, so that all there was to be seen of it was a black square in the air.
func _break(m: Met) -> void:
	m.mesh.mesh = Insides.one(m.p, m.hits, _place_of(m.p), m.left)
	m.mesh.material_override = _mat(Color.WHITE, LIT, true)

## The round, to be ridden on `cam` from here on; `real` the round it is,
## which, if it goes on out of him, is held where it came out until the ride
## gets there and then ridden on.
func ride_on(cam: ChaseCamera, real: Node3D = null) -> void:
	if cam != null and is_instance_valid(_ride):
		# On from where the round was last seen, if that is nearer him already than
		# the ride starts: the view stepped back those few centimetres first.
		if cam.weapon_cam == real and cam.settled():
			_s = clampf(LEAD + (to_local(cam.ridden_at) - _entry).dot(_dir), 0.0, LEAD)
			_place_ride()
		cam.weapon_cam = _ride
		cam.hold_next = HOLD
		_cam = cam
		if is_instance_valid(real) and real.has_method("hold_still"):
			_round = real
			real.call("hold_still", true)

## Let the round go on, and the camera back onto it if it still has it.
##
## From where the ride has got to. The round was stopped in him, at the last
## bone it met or where it went in if it met none, and he has moved since: gone
## back to there, the view went from the far side of him to the middle or the
## front of him, and out through him again.
func _hand_back() -> bool:
	if not is_instance_valid(_round) or _round.is_queued_for_deletion():
		_round = null
		return false
	var r: Node3D = _round
	_round = null
	r.call("hold_still", false)
	if is_instance_valid(_cam) and (_cam.weapon_cam == _ride or _cam.weapon_cam == null):
		if is_instance_valid(_ride):
			r.global_position = _ride.global_position
			r.reset_physics_interpolation()
		_cam.hold_next = 0.0
		_cam.weapon_cam = r
		return true
	return false

func _exit_tree() -> void:
	# never leave the real round hanging in the air
	if is_instance_valid(_round):
		_round.call("hold_still", false)
		_round = null

func _layers(n: Node) -> void:
	for c in n.get_children():
		if c is VisualInstance3D:
			(c as VisualInstance3D).layers = XRAY_LAYER
		_layers(c)

## Where what `p` is lies in its joint's frame: the middle of it, with its length up, and with an
## ellipsoid's half-sizes in the scale.
static func _place_of(p: Array) -> Transform3D:
	var a: Vector3 = p[8]
	var b: Vector3 = p[9]
	if int(p[11]) == Organs.ELL:
		return Transform3D(Basis.from_scale(b), a)
	var up: Vector3 = (b - a).normalized()
	var sd: Vector3 = up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(sd, up, sd.cross(up)), (a + b) * 0.5)

func _shape(p: Array, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = _mat(p[6], alpha)
	if int(p[11]) == Organs.ELL:
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 16
		sm.rings = 8
		mi.mesh = sm
	else:
		var r: float = float(p[12])
		var cm := CapsuleMesh.new()
		cm.radius = r
		cm.height = maxf((p[8] as Vector3).distance_to(p[9]) + r * 2.0, r * 2.0 + 0.001)
		cm.radial_segments = 10
		cm.rings = 2
		mi.mesh = cm
	add_child(mi)
	mi.global_transform = (p[7] as Transform3D) * _place_of(p)
	mi.set_meta("base", mi.scale)
	return mi

func _place_ride() -> void:
	var at: Vector3 = _entry - _dir * LEAD + _dir * _s
	if not is_instance_valid(_ride):
		return
	_ride.transform = Transform3D(Basis.looking_at(_dir, Vector3.UP if absf(_dir.y) < 0.95 else Vector3.RIGHT), at)
	# the line behind it, from where it went in
	var into: float = _s - LEAD
	if into > 0.002:
		_trail.visible = true
		var a: Vector3 = _entry
		var b: Vector3 = _entry + _dir * into
		var up: Vector3 = _dir
		var sd: Vector3 = up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
		_trail.transform = Transform3D(Basis(sd, up * a.distance_to(b), sd.cross(up)), (a + b) * 0.5)

## Splinters, flying: [node, velocity (metres a real second), spin].
var _shards: Array = []

## A splinter, to be scaled: with a point to it, and not a little brick.
static func _shard() -> Mesh:
	return MeshKit.once(&"splinter", func() -> Mesh: return PrismMesh.new())

## `n` splinters thrown out of a bone at `at`, along the round's way, slowly.
func _splinter(at: Vector3, n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at) + _shards.size()
	for i in n:
		var sh := MeshInstance3D.new()
		sh.mesh = _shard()
		sh.material_override = _mat(Organs.BONE, 1.0)
		add_child(sh)
		sh.position = at
		sh.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		sh.scale = Vector3(rng.randf_range(0.002, 0.005), rng.randf_range(0.004, 0.013), rng.randf_range(0.001, 0.003))
		var v: Vector3 = (_dir * rng.randf_range(0.4, 1.0) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1),
			rng.randf_range(-1, 1)) * 0.6).normalized() * rng.randf_range(0.02, 0.07)
		_shards.append([sh, v, Vector3(rng.randf_range(-6, 6), rng.randf_range(-6, 6), rng.randf_range(-6, 6))])

func _process(delta: float) -> void:
	# Only while the screen is the camera's that rode it in. Drawn over
	# everything, it was seen through the walls from his own eyes when the
	# view went back to him before it was done.
	if _cam != null and is_instance_valid(_cam):
		visible = _cam.current
		_names.visible = visible
	# nobody watching it any more -- the camera taken off it, the weapon
	# camera switched off -- and it goes at once
	if _cam != null and (not is_instance_valid(_cam) or (_cam.weapon_cam != _ride and not _cam.riding())
			or (_cam.weapon_cam != null and _cam.weapon_cam != _ride)):
		_hand_back()
		queue_free()
		return
	_follow()
	# the screen's seconds: the game's are slowed
	var real: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	real = minf(real, 0.1)
	if _done_at >= 0:
		if Time.get_ticks_msec() - _done_at > int(HOLD * 1000.0) + 200:
			queue_free()
		return
	# slowed right down inside whatever it is going through
	var inside: bool = _met.any(func(m: Met) -> bool: return _s >= m.into and _s <= m.out)
	_s += real * (SPEED_IN if inside else SPEED)
	for m in _met:
		if _s >= m.into:
			_light(m)
		if _s >= m.done:
			_leave(m)
	for sd in _shards:
		var sn := sd[0] as Node3D
		if is_instance_valid(sn):
			sn.position += (sd[1] as Vector3) * real
			sn.rotation += (sd[2] as Vector3) * real
			sd[1] = (sd[1] as Vector3) * (1.0 - minf(real * 0.6, 1.0))
	# the lit ones beat
	var pulse: float = 1.0 + 0.06 * sin(float(Time.get_ticks_msec()) * 0.014)
	for m in _met:
		if m.lit:
			m.mesh.scale = (m.mesh.get_meta("base") as Vector3) * pulse
	if _s >= _len - TAIL and is_instance_valid(_round):
		# out the far side, and the round flies on: back onto it, at its
		# calibre, from where it came out
		_place_ride()
		if _hand_back():
			queue_free()
			return
	if _s >= _len:
		_s = _len
		_sum.visible = true
		_done_at = Time.get_ticks_msec()
		# off the ride: the camera holds where it is (`ChaseCamera.hold_next`)
		if is_instance_valid(_ride):
			_ride.queue_free()
		return
	_place_ride()
