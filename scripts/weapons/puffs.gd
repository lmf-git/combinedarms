class_name Puffs
extends Node3D
## Smoke behind a rocket, a shower of sparks, a fire, a black column off a
## wreck: soft round pictures that face the camera, each let go at a moment and
## left to itself.
##
## These were the engine's particle systems, one for every exhaust, every burning
## car and every flare. The card runs each of those as jobs of its own, moved and
## then copied over, in every frame it is in view, be it fourteen puffs or a
## hundred and fifty; sixty of them in a battle were a sixth of the frame. And
## each came with a curve, a gradient, three materials and a mesh of its own,
## made as the thing was fired.
##
## A puff that has been let go needs none of it. Where it is, how big and how
## faint is a sum of where it started, how fast, and how long ago, and the vertex
## shader does that sum (`SHADER`). All there is to do for one is to write it
## down once, as it leaves.
##
## What is set on it is what a particle system had, by the same names.

## Let go a few at a time, `amount` of them over `lifetime`; false, and what is
## out drifts on until it has gone.
var emitting := false:
	set(on):
		if on == emitting:
			return
		emitting = on
		if on:
			_owed = 0.0
			_given = 0
			_was = Vector3.INF
			set_process(true)
## How many there are at once, and how long one lasts, in seconds.
var amount := 48
var lifetime := 2.4
## How many of those due are let go, 0 to 1.
var amount_ratio := 1.0
## Once through `amount` and no more; and how much of `lifetime` that is done
## in: 0 all of it, 1 at a stroke.
var one_shot := false
var explosiveness := 0.0

## Which way they go, in its own frame, how far off that (degrees), how fast at
## least and at most (m/s), and how much of it they lose a second.
var direction := Vector3(0.0, 0.0, 1.0)
var spread := 12.0
var speed := Vector2(0.5, 3.0)
var damping := Vector2(0.4, 1.2)
## Where they start: within a ball of this radius, or a box of these half sizes.
var ball := 0.0
var box := Vector3.ZERO
## How big one is across, in metres, and that times what, at least and at most.
var size := 0.6
var sizes := Vector2(0.7, 1.5)
## The colour of those let go from now on.
var tint := Color.WHITE
## Drawn at all: a column too far off to see goes on rising all the same.
var shown := true:
	set(on):
		shown = on
		_show()

## What it is made of (`LOOKS`).
var look := &"smoke"

## What a puff is painted with, how it grows and fades over its life, and which
## way it is pulled (m/s²). One material each, for everything made of it.
##
## [adds its light to what is behind it, grows as it goes, the pull, its shape
## across and along, and whether along is the way it is going (else up the
## screen)]
const LOOKS := {
	&"smoke": [false, true, Vector3(0.0, 0.6, 0.0), Vector2.ONE, false],
	&"spray": [false, true, Vector3(0.0, -16.0, 0.0), Vector2.ONE, false],
	&"ember": [true, false, Vector3(0.0, -4.0, 0.0), Vector2.ONE, false],
	&"fire": [true, false, Vector3(0.0, 3.0, 0.0), Vector2.ONE, false],
	# up, and off down the wind
	&"column": [false, true, Vector3(0.30, 0.10, 0.13), Vector2.ONE, false],
	# a thread off a wingtip, and the air going by
	&"thread": [false, false, Vector3.ZERO, Vector2(0.035, 1.0), true],
	&"streak": [true, false, Vector3.ZERO, Vector2(0.104, 1.0), true],
}
## Over the sea, the air and the clouds, which are drawn by priority. Whatever is
## seen through and may stand against the sky needs it: the air is laid over all
## that is drawn before it, over open sky the whole depth of it, and a fallen
## tower's dust hid the houses behind it and was hardly there beside them.
const OVER := 6
## Nothing goes this fast (m/s): it has been moved.
const LEAP := 12000.0

## Nothing to draw on: nothing is made, and a test can still ask what is going.
static var off: bool = DisplayServer.get_name() == "headless"

## The time by which they age: the game's own, so they slow down with it and
## stop with it. (The shader is told it once a frame: `tick`.)
static var now := 0.0
static var _looks := {}
static var _quad: QuadMesh = null

var _mm := RID()
var _in := RID()
var _room := 0
## Where the picture stands: what is written down is measured from here.
var _from := Vector3.ZERO
var _next := 0
## Owed, of the next one; let go since it started; and where it was, and when,
## as the last of them went.
var _owed := 0.0
var _given := 0
var _was := Vector3.INF
var _was_t := 0.0
var _last := -INF
## What they are all inside of: those of this lifetime and those of the last.
var _now_in := AABB()
var _was_in := AABB()
var _since := 0.0
var _told := AABB()

## Once a frame, before anything is drawn.
static func tick(delta: float) -> void:
	now += delta
	for m: ShaderMaterial in _looks.values():
		m.set_shader_parameter(&"now", now)

static func paint(of: StringName) -> ShaderMaterial:
	var m: ShaderMaterial = _looks.get(of)
	if m != null:
		return m
	var l: Array = LOOKS[of]
	m = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER.replace("BLEND", "blend_add" if l[0] else "blend_mix")
	m.shader = sh
	m.render_priority = OVER
	m.set_shader_parameter(&"paint", Effects.glow_texture() if l[0] else
		(Effects.streak_texture() if of == &"thread" else Effects.puff_texture()))
	m.set_shader_parameter(&"shape", l[3])
	m.set_shader_parameter(&"laid", 1.0 if l[4] else 0.0)
	m.set_shader_parameter(&"grows", 1.0 if l[1] else 0.0)
	m.set_shader_parameter(&"pull", l[2])
	m.set_shader_parameter(&"now", now)
	var c := Curve.new()
	var g := Gradient.new()
	match of:
		&"column":
			c.add_point(Vector2(0.0, 0.20))
			c.add_point(Vector2(0.2, 0.55))
			c.add_point(Vector2(1.0, 1.0))
			g.set_color(0, Color(0.09, 0.065, 0.055, 0.0))
			g.set_color(1, Color(0.20, 0.20, 0.21, 0.0))
			g.add_point(0.03, Color(0.045, 0.04, 0.04, 0.92))
			g.add_point(0.55, Color(0.09, 0.09, 0.095, 0.62))
		&"thread":
			g.set_color(0, Color(1, 1, 1, 0.0))
			g.set_color(1, Color(1, 1, 1, 0.0))
			g.add_point(0.16, Color(1, 1, 1, 0.72))
			g.add_point(0.62, Color(1, 1, 1, 0.34))
		&"smoke", &"spray":
			c.add_point(Vector2(0.0, 0.25))
			c.add_point(Vector2(0.25, 1.0))
			c.add_point(Vector2(1.0, 1.0))
			g.set_color(0, Color(1.0, 0.95, 0.88, 0.85))
			g.set_color(1, Color(0.78, 0.79, 0.82, 0.0))
			g.add_point(0.18, Color(0.92, 0.92, 0.93, 0.55))
		_:
			g.set_color(0, Color(1.0, 0.96, 0.80, 1.0))
			g.set_color(1, Color(1.0, 0.35, 0.05, 0.0))
	if l[1]:
		var ct := CurveTexture.new()
		ct.curve = c
		m.set_shader_parameter(&"over_life", ct)
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.set_shader_parameter(&"fades", gt)
	_looks[of] = m
	return m

static func quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	return _quad

func _init() -> void:
	set_process(false)

func _enter_tree() -> void:
	_was = Vector3.INF
	if _in.is_valid():
		RenderingServer.instance_set_scenario(_in, get_world_3d().scenario)

func _exit_tree() -> void:
	if _in.is_valid():
		RenderingServer.instance_set_scenario(_in, RID())

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_show()
	elif what == NOTIFICATION_PREDELETE:
		# (this is told first, and only then is it taken out of the tree)
		if _in.is_valid():
			RenderingServer.free_rid(_in)
			_in = RID()
		if _mm.is_valid():
			RenderingServer.free_rid(_mm)
			_mm = RID()

func _show() -> void:
	if _in.is_valid():
		RenderingServer.instance_set_visible(_in, shown and is_visible_in_tree() and now < _last)

func _make(at: Vector3) -> void:
	_from = at
	_next = 0
	_room = maxi(amount, 1)
	_now_in = AABB()
	_was_in = AABB()
	_told = AABB()
	_since = now
	if not _mm.is_valid():
		_mm = RenderingServer.multimesh_create()
		RenderingServer.multimesh_set_mesh(_mm, quad().get_rid())
		_in = RenderingServer.instance_create2(_mm, get_world_3d().scenario)
		RenderingServer.instance_geometry_set_cast_shadows_setting(_in,
			RenderingServer.SHADOW_CASTING_SETTING_OFF)
	RenderingServer.multimesh_allocate_data(_mm, _room, RenderingServer.MULTIMESH_TRANSFORM_3D)
	RenderingServer.instance_geometry_set_material_override(_in, paint(look).get_rid())
	RenderingServer.instance_set_transform(_in, Transform3D(Basis.IDENTITY, _from))

func _process(delta: float) -> void:
	if not emitting:
		if now >= _last:
			set_process(false)
			_show()
		return
	var over: float = maxf(lifetime * (1.0 - explosiveness), 0.001) if one_shot else lifetime
	var each: float = over / float(maxi(amount, 1))
	_owed += delta / each
	var n: int = int(_owed)
	if one_shot:
		n = mini(n, amount - _given)
	if n <= 0:
		return
	_owed -= float(n)
	_given += n
	if not off:
		_let_go(n, each)
	if one_shot and _given >= amount:
		emitting = false

## The next `n` of them, one every `each` seconds up to now.
func _let_go(n: int, each: float) -> void:
	var xf: Transform3D = get_global_transform_interpolated()
	# the first of them; or the last went long ago, and it starts again from
	# where it is
	if not _mm.is_valid() or _room != maxi(amount, 1) or now > _last + 1.0:
		_make(xf.origin)
	# new here, or put down somewhere else altogether: nothing in between
	var since: float = maxf(now - _was_t, 1e-5)
	if _was == Vector3.INF or _was.distance_to(xf.origin) > 50.0 + LEAP * since:
		_was = xf.origin
	# the way they go, and two ways across it
	var along: Vector3 = direction.normalized() if direction != Vector3.ZERO else Vector3(0.0, 0.0, 1.0)
	var side: Vector3 = Vector3.UP.cross(along)
	side = side.normalized() if side.length_squared() > 1e-8 else Vector3(0.0, 0.0, 1.0)
	var way: Basis = xf.basis * Basis(side, side.cross(along), along)
	var wide: float = deg_to_rad(spread)
	var rg := float(tint.r8 * 256 + tint.g8)
	var ba := float(tint.b8 * 256 + tint.a8)
	var grown := false
	for k in n:
		if amount_ratio < 1.0 and randf() > amount_ratio:
			continue
		# each when it was due and from where the thing was then: fired out at
		# a round's speed they are as far apart as they should be
		var ago: float = minf((_owed + float(n - 1 - k)) * each, since)
		var at: Vector3 = xf.origin.lerp(_was, ago / since)
		if ball > 0.0:
			at += xf.basis * (Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized() * ball * randf())
		elif box != Vector3.ZERO:
			at += xf.basis * (Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * box)
		var a: float = randf_range(-wide, wide)
		var b: float = randf_range(-wide, wide)
		var flat: float = cos(b)
		flat = signf(flat) * sqrt(absf(flat))
		var v: Vector3 = way * (Vector3(sin(a) * flat, sin(b), cos(a) * flat).normalized() * randf_range(speed.x, speed.y))
		RenderingServer.multimesh_instance_set_transform(_mm, _next, Transform3D(v,
			Vector3(now - ago, lifetime, size * randf_range(sizes.x, sizes.y)),
			Vector3(randf_range(damping.x, damping.y), rg, ba), at - _from))
		_next = (_next + 1) % _room
		grown = _take_in(at - _from, v) or grown
	_was = xf.origin
	_was_t = now
	var idle: bool = now >= _last
	_last = maxf(_last, now + lifetime)
	if idle:
		_show()
	# what was let go a lifetime ago has gone, and the box can be let in again
	if now - _since > lifetime:
		_since = now
		_was_in = _now_in
		_now_in = AABB()
		grown = true
	if grown:
		_tell_box()

## The box they are inside of, let out for one from `at` going `v`: true if it
## had to be. (All of the way it would go by itself, and all of that again by as
## far as it can be pulled: the top of an arc is in it as well as its ends.)
func _take_in(at: Vector3, v: Vector3) -> bool:
	var pull: Vector3 = LOOKS[look][2]
	var in_box := AABB(at, Vector3.ZERO).expand(at + v * lifetime)
	in_box = in_box.merge(AABB(in_box.position + pull * (0.5 * lifetime * lifetime), in_box.size))
	in_box = in_box.grow(size * sizes.y)
	var r: float = size * sizes.y
	if _now_in.size == Vector3.ZERO:
		_now_in = in_box
		return true
	if _now_in.encloses(in_box):
		return false
	# a little more than it needs, so that it is not said again for the next
	_now_in = _now_in.merge(in_box.grow(r))
	return true

func _tell_box() -> void:
	var b: AABB = _now_in if _was_in.size == Vector3.ZERO \
		else (_was_in if _now_in.size == Vector3.ZERO else _now_in.merge(_was_in))
	if b == _told or b.size == Vector3.ZERO:
		return
	_told = b
	RenderingServer.multimesh_set_custom_aabb(_mm, b)
	RenderingServer.instance_set_custom_aabb(_in, b)

## What is written down for one, where a mesh's instance has its place and its
## turn: the way it set off (x), when, for how long and how big (y), how fast it
## slows and its colour (z), and where from.
const SHADER := """
shader_type spatial;
render_mode unshaded, BLEND, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
uniform sampler2D paint : source_color, filter_linear, repeat_disable;
uniform sampler2D over_life : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D fades : filter_linear, repeat_disable;
uniform float grows = 1.0;
uniform vec3 pull = vec3(0.0);
uniform vec2 shape = vec2(1.0);
uniform float laid = 0.0;
uniform float now = 0.0;
varying vec4 tone;

// a colour as it is picked, to the light it is
vec3 light_of(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThanEqual(c, vec3(0.04045)));
}

void vertex() {
	float age = now - MODEL_MATRIX[1].x;
	float life = MODEL_MATRIX[1].y;
	NORMAL = vec3(0.0, 0.0, 1.0);
	tone = vec4(0.0);
	if (age < 0.0 || age >= life) {
		// not let go yet, or gone: all its corners in one place, behind the eye
		VERTEX = vec3(0.0, 0.0, 1.0);
	} else {
		float k = age / life;
		vec3 v = MODEL_MATRIX[0].xyz;
		vec3 p = MODEL_MATRIX[3].xyz;
		float slows = MODEL_MATRIX[2].x;
		float dt = age / 10.0;
		for (int i = 0; i < 10; i++) {
			vec3 w = v + pull * dt;
			float s = length(w);
			w *= max(s - slows * dt, 0.0) / max(s, 0.00001);
			p += (v + w) * (0.5 * dt);
			v = w;
		}
		float across = MODEL_MATRIX[1].z * mix(1.0, textureLod(over_life, vec2(k, 0.5), 0.0).r, grows);
		vec2 corner = VERTEX.xy * shape * across;
		if (laid > 0.5) {
			// along the way it set off, as that lies on the screen; seen from
			// straight behind, it is as short as it looks
			vec3 d = (VIEW_MATRIX * vec4(normalize(MODEL_MATRIX[0].xyz + vec3(0.0, 0.0, 0.00001)), 0.0)).xyz;
			float f = length(d.xy);
			vec2 u = f > 0.001 ? d.xy / f : vec2(0.0, 1.0);
			corner = vec2(u.y, -u.x) * corner.x + d.xy * corner.y + u * sign(corner.y) * abs(corner.x);
		}
		VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(corner, 0.0);
		vec2 rg = MODEL_MATRIX[2].yy;
		vec2 ba = MODEL_MATRIX[2].zz;
		tone = vec4(floor(rg.x / 256.0), mod(rg.y, 256.0), floor(ba.x / 256.0), mod(ba.y, 256.0)) / 255.0;
		tone.rgb = light_of(tone.rgb);
		tone *= textureLod(fades, vec2(k, 0.5), 0.0);
	}
}

void fragment() {
	vec4 t = texture(paint, UV) * tone;
	ALBEDO = t.rgb;
	ALPHA = t.a;
}
"""
