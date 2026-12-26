class_name Breakage
extends Node3D
## What a storey of a building goes to as it bursts: the panels its walls were made of and the
## plates of its floor, each from the very place it stood in, thrown clear, turning over, and
## flat on the ground when it comes down. The big ones break up there into smaller; those lie
## a minute or so, and then are gone, a few at a time.
##
## A tower used to go into the ground whole, with a dozen lumps thrown off it: what it was made
## of was never seen to come apart. Now it is a storey less each time, and the storey is there
## in the street, in pieces.
##
## All of it is flown on the card. A piece is told once, as its storey bursts, where it starts,
## how it is thrown, when it will be down and how it will lie; the rest is the clock. So a tower
## is some thousands of them in two draws, and they cost the frame nothing as they fall. Only to
## look at: what is solid of a fallen tower is `FallenRubble`, and its heap.

const G := 9.81
## How long the pieces lie there, at the most (`SHADER`).
const LIE := 80.0
const GOING := 1.6
## Pieces anywhere. Past half of it a storey throws fewer, down to a third.
const BUDGET := 12000
## About how long a panel of wall is, and a plate of floor.
const PANEL := 4.2
const PLATE := 6.5
## What lies higher than this over the ground is not lain on: it may well be on its way down
## itself, and a piece that had come to rest on it would hang there.
const LOW := 4.0
## Room for this many times five of the bits that lumps break into, the oldest gone first.
const CRUMBS := 90

## How a storey goes: under what stands on it, where only what is round the outside of it is
## seen; with nothing over it, all of it; or only what it had for a floor.
enum { CRUSHED, OPEN, FLOOR }

static var off: bool = DisplayServer.get_name() == "headless"
static var _alive := 0
## The one all the lumps that break up as they land go into (`shatter`).
static var _crumbs: Breakage = null
static var _shader: Shader = null
static var _mesh: ArrayMesh = null

var _t := 0.0
var _until := 0.0
var _mat: ShaderMaterial = null
## The panels and the plates; and what those break up into.
var _big: MultiMeshInstance3D = null
var _small: MultiMeshInstance3D = null
var _nb := 0
var _ns := 0
var _room := Vector2i.ZERO
var _seen := AABB()
var _any := false

## Room for `storeys` of a building `half` across, in style `sty`: each of them is put in as it
## bursts (`storey`), and the whole goes by itself when the last piece of it has.
static func open(world: Node, storeys: int, half: Vector2, sty: Color) -> Breakage:
	if off or world == null or not world.is_inside_tree():
		return null
	var b := Breakage.new()
	b.name = "Breakage"
	var each: int = _along(half.x) * 2 + _along(half.y) * 2 + _across(half.x) * _across(half.y)
	b._room = Vector2i(maxi(each * storeys, 8), maxi(roundi(each * storeys * 1.3), 16))
	b._mat = ShaderMaterial.new()
	b._mat.shader = _shade()
	b._mat.set_shader_parameter("wall", Facade.paint_of(sty))
	b._mat.set_shader_parameter("office", Facade.style_index(sty) == Facade.GLASS)
	b._mat.set_shader_parameter("lie", LIE)
	world.add_child(b)
	return b

## One storey by itself.
static func one(world: Node, xf: Transform3D, half: Vector2, h: float, sty: Color, how: int,
		hard: float, push := Vector3.ZERO, only := Callable()) -> void:
	if off or Effects.px(xf.origin, PANEL) < 1.5:
		return
	var b := open(world, 1, half, sty)
	if b != null:
		b.storey(xf, half, h, how, hard, push, only)

static func _along(half: float) -> int:
	return clampi(roundi(half * 2.0 / PANEL), 1, 8)

static func _across(half: float) -> int:
	return clampi(roundi(half * 2.0 / PLATE), 1, 4)

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_big = _batch(_room.x)
	_small = _batch(_room.y)
	# (they are the size of a hand's breadth on the screen, and lie in the shadow of the rest)
	_small.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _batch(most: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _plate_mesh()
	mm.instance_count = most
	mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)
	return mmi

## A storey `h` high of a building `half` across goes: `xf`, the middle of its floor as it is at
## this moment, tipped over with the rest of the building or not. `hard`: how fast what crushed
## it was going, metres a second. `push`: the way it is all going, or the air driven out of it.
## `only`: a test of a point in the world, for where but part of the storey goes.
func storey(xf: Transform3D, half: Vector2, h: float, how: int, hard: float, push := Vector3.ZERO,
		only := Callable()) -> void:
	if not is_inside_tree() or Effects.px(xf.origin, PANEL) < 1.5:
		return
	var turned: Basis = xf.basis.orthonormalized()
	var share: float = clampf(1.7 - 1.4 * float(_alive) / float(BUDGET), 0.33, 1.0)
	for side in (4 if how != FLOOR else 0):
		var on_x: bool = side < 2
		var sg: float = 1.0 if side % 2 == 0 else -1.0
		var face: float = (half.x if on_x else half.y) * 2.0
		var n: int = _along(face * 0.5)
		var w: float = face / float(n)
		var out := Vector3(0.0, 0.0, sg) if on_x else Vector3(sg, 0.0, 0.0)
		# a panel's own frame: along the wall, out of it, and up it
		var b := turned * Basis(out.cross(Vector3.UP), out, Vector3.UP)
		# (what it is lying on is pressed flat under it, and never seen)
		if b.y.y < -0.6:
			continue
		for i in n:
			if share < 1.0 and randf() > share:
				continue
			var u: float = w * (float(i) + 0.5) - face * 0.5
			var at: Vector3 = xf * (Vector3(u, h * 0.5, sg * (half.y - 0.2)) if on_x
				else Vector3(sg * (half.x - 0.2), h * 0.5, u))
			if only.is_valid() and not only.call(at):
				continue
			var v: Vector3 = b.y * (randf_range(0.8, 2.4) + hard * randf_range(0.15, 0.6)) \
				+ push * randf_range(0.3, 1.0) + Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 2.6), randf_range(-1.0, 1.0))
			# (some whole, some half of what they were, some never seen for the dust)
			var part: float = 1.0 if randf() < 0.6 else randf_range(0.4, 0.75)
			if randf() < 0.1:
				continue
			_throw(at, b, Vector3(w * randf_range(0.86, 1.0) * part, randf_range(0.3, 0.46), h * randf_range(0.7, 1.0)), v, false, _t)
	if how == CRUSHED:
		_shown()
		return
	var nx: int = _across(half.x)
	var nz: int = _across(half.y)
	var sx: float = half.x * 2.0 / float(nx)
	var sz: float = half.y * 2.0 / float(nz)
	for i in nx:
		for j in nz:
			if share < 1.0 and randf() > share:
				continue
			var at2: Vector3 = xf * Vector3(sx * (float(i) + 0.5) - half.x, 0.15, sz * (float(j) + 0.5) - half.y)
			if only.is_valid() and not only.call(at2):
				continue
			var v2: Vector3 = push * randf_range(0.2, 0.7) \
				+ Vector3(randf_range(-1.4, 1.4), randf_range(-1.0, 1.0), randf_range(-1.4, 1.4))
			_throw(at2, turned, Vector3(sx * randf_range(0.8, 0.98), randf_range(0.28, 0.4), sz * randf_range(0.8, 0.98)),
				v2, true, _t)
	_shown()

## A lump of something `size` across that has come down hard at `at`: it breaks up there.
static func shatter(world: Node, at: Vector3, size: Vector3, vel: Vector3) -> void:
	if off or Effects.px(at, 0.5) < 2.0:
		return
	if not is_instance_valid(_crumbs) or _crumbs.is_queued_for_deletion() or _crumbs.get_parent() != world \
			or _crumbs._t > 600.0:
		_crumbs = open(world, CRUMBS, Vector2.ONE, Color(0.3, 0.0, 0.0, 0.5))
	var b: Breakage = _crumbs
	if b == null:
		return
	var n: int = clampi(roundi((size.x + size.y + size.z) * 1.6), 3, 7)
	for i in n:
		var s: Vector3 = size * randf_range(0.28, 0.5)
		b._scatter(at + Vector3(randf_range(-0.3, 0.3) * size.x, 0.05, randf_range(-0.3, 0.3) * size.z),
			Vector3(s.x, s.y * 0.8, s.z), Vector3(vel.x, 0.0, vel.z) * 0.35, at.y - size.y * 0.4, b._t)
	b._shown()

## A piece on its way: from `at`, turned as `b` has it (its thickness along its y), thrown at `v`.
func _throw(at: Vector3, b: Basis, size: Vector3, v: Vector3, plate: bool, from: float) -> void:
	# where it will be down, and when: on the ground there, or what lies low on it
	var floor_y: float = _under(at) + size.y * 0.5
	var fly: float = _falls(at.y - floor_y, v.y)
	var end := Vector3(at.x + v.x * fly, 0.0, at.z + v.z * fly)
	floor_y = _under(end) + size.y * 0.5 + randf_range(0.0, 0.12)
	fly = _falls(at.y - floor_y, v.y)
	end = Vector3(at.x + v.x * fly, floor_y, at.z + v.z * fly)
	var breaks: bool = at.y - floor_y > 1.0 and randf() < 0.72
	_put(_big, _nb, at, b, size, v, from, fly, (1 if plate else 0) + (2 if breaks else 0))
	_nb += 1
	_seen_to(at, end)
	if not breaks:
		return
	var n: int = 2 if maxf(size.x, size.z) < 4.6 else 3
	for i in n:
		var s := Vector3(size.x * randf_range(0.3, 0.52), size.y * randf_range(0.9, 1.5), size.z * randf_range(0.3, 0.55))
		_scatter(end + Vector3(randf_range(-0.35, 0.35) * size.x, 0.05, randf_range(-0.35, 0.35) * size.z),
			s, Vector3(v.x, 0.0, v.z) * 0.3, floor_y - size.y * 0.5, from + fly)

## A bit of what broke up at `at`, `floor_y` the ground there: a hop, a turn, and it lies.
func _scatter(at: Vector3, size: Vector3, along: Vector3, floor_y: float, from: float) -> void:
	var a: float = randf() * TAU
	var v: Vector3 = along + Vector3(cos(a), 0.0, sin(a)) * randf_range(0.6, 2.8) + Vector3(0.0, randf_range(0.8, 3.0), 0.0)
	var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, randf_range(-1.2, 1.2))
	var end_y: float = floor_y + size.y * 0.5
	var fly: float = _falls(at.y - end_y, v.y)
	_put(_small, _ns, at, b, size, v, from, fly, 1 if randf() < 0.6 else 0)
	_ns += 1
	_seen_to(at, at + v * fly)

## How long something let go `drop` over where it lies, thrown up at `up`, is in the air.
static func _falls(drop: float, up: float) -> float:
	return maxf((up + sqrt(maxf(up * up + 2.0 * G * maxf(drop, 0.0), 0.0))) / G, 0.06)

static func _under(at: Vector3) -> float:
	var g: float = Sim.height_at(at.x, at.z)
	return maxf(g, Obstacles.floor_under(at.x, at.z, g + LOW))

## Written down for the card: where it starts and how it will lie, how it is thrown and when,
## and how much of a turn it has to make between the two.
func _put(into: MultiMeshInstance3D, n: int, at: Vector3, b: Basis, size: Vector3, v: Vector3, from: float,
		fly: float, kind: int) -> void:
	var mm: MultiMesh = into.multimesh
	var k: int = n % mm.instance_count
	# flat, one way up or the other, its length left lying about the way it was going
	var x: Vector3 = b.x
	var yaw: float = atan2(-x.z, x.x) + randf_range(-0.7, 0.7)
	var lies := Basis(Vector3.UP, yaw)
	if b.y.y < 0.0 or (absf(b.y.y) < 0.3 and randf() < 0.65):
		lies = lies * Basis(Vector3.RIGHT, PI)
	var q: Quaternion = (b * lies.transposed()).get_rotation_quaternion()
	var ang: float = q.get_angle()
	var way: Vector3 = q.get_axis() if ang > 0.001 else Vector3.RIGHT
	# a long way down it goes right over as well
	if fly > 1.5 and randf() < 0.7:
		ang += TAU * (1.0 if randf() < 0.5 else -1.0)
	mm.set_instance_transform(k, Transform3D(lies * Basis.from_scale(size), at))
	mm.set_instance_custom_data(k, Color(v.x, v.y, v.z, from))
	var turn: Vector3 = way * ang
	mm.set_instance_color(k, Color(turn.x, turn.y, turn.z, from + fly + 1000.0 * float(kind)))
	_until = maxf(_until, from + fly + LIE + GOING)

func _seen_to(a: Vector3, b: Vector3) -> void:
	if not _any:
		_any = true
		_seen = AABB(a, Vector3.ZERO)
	_seen = _seen.expand(a).expand(b)

## What was put in is drawn from now on.
func _shown() -> void:
	var was: int = _big.multimesh.visible_instance_count + _small.multimesh.visible_instance_count
	_big.multimesh.visible_instance_count = mini(_nb, _room.x)
	_small.multimesh.visible_instance_count = mini(_ns, _room.y)
	_alive += _big.multimesh.visible_instance_count + _small.multimesh.visible_instance_count - was
	_big.custom_aabb = _seen.grow(8.0)
	_small.custom_aabb = _seen.grow(8.0)

func _process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter("now", _t)
	if _t > _until + 0.5 and _any:
		Effects.over(self)

func _exit_tree() -> void:
	if _big != null:
		_alive -= _big.multimesh.visible_instance_count + _small.multimesh.visible_instance_count

## Nothing more is coming: if nothing ever was put in, it goes now.
func close() -> void:
	if not _any:
		queue_free()

# ------------------------------------------------------------------ as drawn
## A broken plate a metre each way, its thickness along y: a rectangle with its corners off and
## its edges out of true. The one shape for all of them, at every size and turn.
static func _plate_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var rim := PackedVector2Array([Vector2(-0.5, -0.40), Vector2(-0.37, -0.5), Vector2(0.08, -0.45),
		Vector2(0.5, -0.5), Vector2(0.45, -0.06), Vector2(0.5, 0.38), Vector2(0.31, 0.5),
		Vector2(-0.16, 0.46), Vector2(-0.5, 0.5), Vector2(-0.44, 0.09)])
	var st := MeshKit.begin()
	var n: int = rim.size()
	for i in n:
		var a: Vector2 = rim[i]
		var b: Vector2 = rim[(i + 1) % n]
		MeshKit.tri_n(st, Vector3(0.0, 0.5, 0.0), Vector3(a.x, 0.5, a.y), Vector3(b.x, 0.5, b.y), Vector3.UP)
		MeshKit.tri_n(st, Vector3(0.0, -0.5, 0.0), Vector3(a.x, -0.5, a.y), Vector3(b.x, -0.5, b.y), Vector3.DOWN)
		var out: Vector3 = Vector3(b.y - a.y, 0.0, a.x - b.x).normalized()
		if out.dot(Vector3(a.x + b.x, 0.0, a.y + b.y)) < 0.0:
			out = -out
		MeshKit.quad_n(st, Vector3(a.x, -0.5, a.y), Vector3(b.x, -0.5, b.y), Vector3(b.x, 0.5, b.y), Vector3(a.x, 0.5, a.y), out)
	_mesh = MeshKit.finish(st)
	return _mesh

## Its material and its shape, for the `Rehearsal`.
static func look() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shade()
	return m

static func _shade() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	return _shader

const SHADER := """
shader_type spatial;
render_mode skip_vertex_transform;

uniform float now = 0.0;
uniform float lie = 80.0;
uniform vec3 wall = vec3(0.6);
uniform bool office = false;

varying vec3 at;
varying flat float kind;
varying flat float seed;

vec3 turned(vec3 v, vec3 w) {
	float a = length(w);
	if (a < 1e-4) {
		return v;
	}
	vec3 k = w / a;
	float c = cos(a);
	return v * c + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - c);
}

void vertex() {
	// how it is thrown and when; how far it has to turn, when it is down, and what it is: a
	// panel of wall 0, a plate of floor 1, and 2 more for what breaks up as it lands
	kind = floor(COLOR.a / 1000.0);
	float land = COLOR.a - kind * 1000.0;
	float from = INSTANCE_CUSTOM.w;
	float fly = max(land - from, 0.01);
	float t = clamp(now - from, 0.0, fly);
	seed = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	// not there before its time, gone as it breaks up, and gone when it has lain long enough
	float there = step(from, now) * (kind > 1.5 ? step(now, land)
		: 1.0 - smoothstep(0.0, 1.6, now - land - lie * (0.55 + 0.45 * seed)));
	vec3 left = COLOR.rgb * (1.0 - t / fly);
	vec3 p = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * t - vec3(0.0, 4.905 * t * t, 0.0);
	at = VERTEX;
	vec3 c0 = MODEL_MATRIX[0].xyz;
	vec3 c1 = MODEL_MATRIX[1].xyz;
	vec3 c2 = MODEL_MATRIX[2].xyz;
	vec3 v = c0 * VERTEX.x + c1 * VERTEX.y + c2 * VERTEX.z;
	vec3 n = c0 * (NORMAL.x / max(dot(c0, c0), 1e-6)) + c1 * (NORMAL.y / max(dot(c1, c1), 1e-6))
		+ c2 * (NORMAL.z / max(dot(c2, c2), 1e-6));
	VERTEX = (VIEW_MATRIX * vec4(p + turned(v, left) * there, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(turned(normalize(n), left), 0.0)).xyz);
}

void fragment() {
	bool plate = mod(kind, 2.0) > 0.5;
	vec3 concrete = vec3(0.38, 0.365, 0.34);
	vec3 c = concrete;
	float rough = 0.95;
	if (!plate && abs(at.y) > 0.48) {
		c = wall;
		// the window that was in it: the dark where the glass was
		vec2 q = abs(at.xz - vec2(0.0, 0.05));
		if (office ? (q.x < 0.43 && q.y < 0.4 && abs(q.x - 0.14) > 0.012) : (q.x < 0.19 && q.y < 0.2)) {
			c = vec3(0.035, 0.04, 0.045);
			rough = 0.5;
		}
	}
	float g = fract(sin(dot(floor(at * 7.0) + seed * 17.0, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	// knocked about: the paint off it in places, and all of it grey with the dust
	if (g > 0.8) {
		c = concrete;
	}
	ALBEDO = mix(c, vec3(0.44, 0.425, 0.4), 0.25) * (0.74 + 0.36 * seed) * (0.9 + 0.2 * g);
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
"""
