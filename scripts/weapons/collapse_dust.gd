class_name CollapseDust
extends Node3D
## The cloud a storey coming down throws out: dust rolling out of every side of
## the building at the height it fell to and along the street at its foot,
## swelling for a few seconds, hanging, carried off down the wind and thinning.
## While it is thick nobody sees through it (`SmokeScreen.clouds`), as nobody
## does through the real one.
##
## It was round balls of solid yellow, each its own node moved a frame at a
## time: a cartoon of dust, and what it cost was why there could be so little
## of it that the buildings a tower fell on threw none. Now a cloud is one
## drawing of soft-edged grey puffs that face the eye, every puff worked out on
## the card from when it was thrown and how -- nothing moves them a frame at a
## time but the clock.

## Puffs alive anywhere, all clouds together. Past it a cloud is thinner, not
## refused: the last building hit is as dusty as the first, if less so.
const BUDGET := 2400
static var _alive := 0
static var _shader: Shader = null
static var _mat: ShaderMaterial = null
static var _tex: ImageTexture = null
static var _mesh: QuadMesh = null

const GROW := 2.6
const HOLD := 11.0
const THIN := 9.0
## The wind it goes off down, at height: the same wind the clouds overhead
## go by (`Weather`), as a steady breeze.
const WIND := Vector3(3.6, 0.0, 1.26)

var _t := 0.0
var _n := 0
var _life := 0.0
var _sight: Array = []
var _lamps_t := 0.0
var _mmi: MultiMeshInstance3D = null

## A cloud for a building of `half` (x, z) in the frame `xf`, from storey
## height `lo` to `hi` above the frame's origin, `strength` 0..1. `push`, the
## air something big coming down drives out ahead of it: the dust goes with it.
## `big`: how much bigger its puffs are than a house's, and how much further they roll: a tower
## throws fewer of them for it.
static func burst(world: Node, xf: Transform3D, half: Vector2, lo: float, hi: float,
		strength := 1.0, push := Vector3.ZERO, big := 1.0) -> void:
	if world == null:
		return
	var want: int = int((18.0 + 46.0 * clampf(strength, 0.2, 1.0))
		* clampf((half.x + half.y) / 24.0, 0.6, 2.2) / sqrt(big))
	# fewer the fuller the sky is of it, never none
	var room: int = int(want * clampf(1.0 - float(_alive) / float(BUDGET), 0.15, 1.0))
	var d := CollapseDust.new()
	world.add_child(d)
	d._make(xf, half, lo, hi, clampf(strength, 0.2, 1.0), maxi(room, 8), push, big)

static func _setup() -> void:
	if _shader != null:
		return
	_shader = Shader.new()
	_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled,
	skip_vertex_transform;
// Its light is worked out here, at the corners of a puff, from what the weather says
// of it (`Weather._tell_light`). Lit by the engine it was done at every pixel of every
// puff, one behind another: four cans of smoke before the eye took nine milliseconds of
// the card, and take under two like this.
global uniform vec3 sun_way;
global uniform vec3 sun_light;
global uniform vec3 fill_way;
global uniform vec3 fill_light;
global uniform vec3 sky_light;
uniform sampler2D puff_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 tint : source_color = vec3(0.56, 0.55, 0.53);
uniform vec3 wind = vec3(3.6, 0.0, 1.26);
// The rest is what a can of smoke has otherwise (`SmokePall`): how fast it goes on
// up, how long it is before the last puff comes out, how near the eye one is gone
// (whoever is in it has the veil the HUD draws instead), and how far from a wall it
// starts to thin.
uniform float rise = 0.3;
uniform float pour = 1.5;
uniform float near = 0.0;
uniform float touch = 4.0;
instance uniform float age = 0.0;
instance uniform float span = 20.0;
// the street lamps by it (`StreetLamps.on_cloud`)
instance uniform vec3 lamps = vec3(0.0);
varying float v_alpha;
varying vec3 v_light;
varying float v_rot;

void vertex() {
	// the puff: where it was thrown from, how big it grows, how it was thrown
	vec3 p0 = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 v0 = INSTANCE_CUSTOM.xyz;
	float seed = INSTANCE_CUSTOM.w;
	float t = max(age - COLOR.a * pour, 0.0);
	float k = 0.9;
	float e = (1.0 - exp(-k * t)) / k;
	// it rolls out and stops; what goes up keeps going up, slowly; and all
	// of it goes off down the wind, the more the longer it has been out
	vec3 pos = p0 + vec3(v0.x, v0.y, v0.z) * e + vec3(0.0, rise * t, 0.0)
		+ wind * t * smoothstep(0.0, 6.0, t) * (0.6 + 0.4 * seed);
	float grow = clamp(t / 2.6, 0.0, 1.0);
	float s = size * (0.3 + 0.7 * (1.0 - (1.0 - grow) * (1.0 - grow))) * (1.0 + 0.035 * t);
	v_alpha = smoothstep(0.0, 0.5, t) * step(COLOR.a * pour, age)
		* (1.0 - smoothstep(span * 0.55, span, t));
	if (near > 0.0) {
		float gone = smoothstep(near * 0.4, near, distance(pos, CAMERA_POSITION_WORLD));
		v_alpha *= gone;
		s *= step(0.001, gone);
	}
	v_rot = seed * 6.2831 + t * 0.06 * (seed - 0.5);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float c = cos(v_rot);
	float sn = sin(v_rot);
	vec2 q = vec2(VERTEX.x * c - VERTEX.y * sn, VERTEX.x * sn + VERTEX.y * c);
	vec3 world = pos + (right * q.x + up * q.y) * s * 2.0;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	// lit as a soft ball is: round the edges towards the eye's sides. (The sums are the
	// engine's own for something rough that light wraps round.)
	vec3 nw = INV_VIEW_MATRIX[2].xyz + (right * q.x + up * q.y) * 1.2;
	v_light = COLOR.r * (sky_light + lamps + 0.12
		+ sun_light * 0.25 * max(dot(nw, sun_way) + 1.0, 0.0)
		+ fill_light * 0.25 * max(dot(nw, fill_way) + 1.0, 0.0));
}

void fragment() {
	vec4 tx = texture(puff_tex, UV);
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 sv = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	sv.xyz /= sv.w;
	// soft where it meets the ground and the walls, not cut off along them
	float soft = clamp((VERTEX.z - sv.z) / touch, 0.0, 1.0);
	ALBEDO = tint * v_light * (0.78 + 0.32 * tx.r);
	ALPHA = tx.a * v_alpha * soft * 0.82;
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.render_priority = Puffs.OVER
	_mat.set_shader_parameter("wind", WIND)
	# soft lumps of puff: round, broken at the edge, darker and lighter in it
	var n := FastNoiseLite.new()
	n.seed = 4441
	n.frequency = 0.09
	n.fractal_octaves = 4
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var dx: float = (float(x) - 31.5) / 31.5
			var dy: float = (float(y) - 31.5) / 31.5
			var r: float = sqrt(dx * dx + dy * dy)
			var nv: float = n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var a: float = clampf(1.0 - smoothstep(0.35, 1.0, r + (nv - 0.5) * 0.45), 0.0, 1.0)
			a *= 0.55 + 0.45 * nv
			img.set_pixel(x, y, Color(nv, nv, nv, a))
	img.generate_mipmaps()
	_tex = ImageTexture.create_from_image(img)
	_mat.set_shader_parameter("puff_tex", _tex)
	_mesh = QuadMesh.new()
	_mesh.size = Vector2(1.0, 1.0)

func _make(xf: Transform3D, half: Vector2, lo: float, hi: float, strength: float,
		room: int, push: Vector3, big: float) -> void:
	_setup()
	var b: Basis = xf.basis.orthonormalized()
	var ground: float = Sim.height_at(xf.origin.x, xf.origin.z)
	var perim: float = 4.0 * (half.x + half.y)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _mesh
	mm.instance_count = room
	var lo_b := Vector3(INF, INF, INF)
	var hi_b := -lo_b
	for i in room:
		# round the walls, out of the side it is on
		var u: float = randf() * perim
		var lp: Vector3
		var out: Vector3
		if u < 2.0 * half.x:
			var sx: float = u - half.x
			var sz: float = half.y if i % 2 == 0 else -half.y
			lp = Vector3(sx, 0, sz)
			out = Vector3(0, 0, signf(sz))
		else:
			var v: float = fmod(u - 2.0 * half.x, 2.0 * half.y) - half.y
			var sx2: float = half.x if i % 2 == 0 else -half.x
			lp = Vector3(sx2, 0, v)
			out = Vector3(signf(sx2), 0, 0)
		if big > 1.2 and i % 4 == 1:
			# (some of it out of the middle: with the building gone from there it stood as a
			# ring round nothing)
			lp = Vector3(randf_range(-0.8, 0.8) * half.x, 0.0, randf_range(-0.8, 0.8) * half.y)
		# a third of it along the street at the foot of the building: the
		# dust falls and rolls out under what is still coming down
		var low: bool = i % 3 == 0
		lp.y = (ground - xf.origin.y + 1.5) if low else randf_range(lo, hi)
		var at: Vector3 = xf.origin + b * lp
		var size: float = randf_range(2.6, 5.0) * (0.7 + 0.5 * strength) * (1.35 if low else 1.0) * big
		var vel: Vector3 = (b * out) * randf_range(2.5, 7.0) * (1.6 if low else 1.0) * big \
			+ Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.4), randf_range(-1.0, 1.0)) \
			+ push * randf_range(0.5, 1.2) * (1.4 if low else 0.8)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), at))
		# lower is darker: it is in the shadow of what is over it
		var hf: float = clampf((at.y - ground) / maxf(hi - lo + 4.0, 8.0), 0.0, 1.0)
		mm.set_instance_color(i, Color(0.72 + 0.28 * hf + randf_range(-0.05, 0.05), 0.0, 0.0,
			randf() * clampf((hi - lo) / 30.0, 0.15, 1.0)))
		mm.set_instance_custom_data(i, Color(vel.x, vel.y, vel.z, randf()))
		lo_b = lo_b.min(at)
		hi_b = hi_b.max(at)
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = mm
	_mmi.material_override = _mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_life = GROW + HOLD * (0.6 + 0.4 * strength) + THIN
	# what the card moves them through: rolled out, risen, and carried off
	var drift: Vector3 = WIND * _life + push * 2.0
	var lo2: Vector3 = lo_b.min(lo_b + drift) - Vector3(30, 10, 30)
	var hi2: Vector3 = hi_b.max(hi_b + drift) + Vector3(30, 20 + 0.3 * _life, 30)
	_mmi.custom_aabb = AABB(lo2, hi2 - lo2)
	_mmi.set_instance_shader_parameter("span", _life)
	add_child(_mmi)
	_n = room
	_alive += room
	# for the lines of sight: the thick of it, at the foot and up the side
	var c: Vector3 = xf.origin + b * Vector3(0, (lo + hi) * 0.5, 0)
	var foot: Vector3 = Vector3(xf.origin.x, ground + 1.5, xf.origin.z)
	var reach: float = maxf(half.x, half.y) + 3.0
	_sight = [[c, 0.0, reach], [foot, 0.0, reach * 1.3]]
	for e in _sight:
		SmokeScreen.clouds.append(e)

func _process(delta: float) -> void:
	_t += delta
	if _mmi != null:
		_mmi.set_instance_shader_parameter("age", _t)
	var grow: float = clampf(_t / GROW, 0.0, 1.0)
	var thin: float = clampf((_t - _life * 0.55) / (_life * 0.45), 0.0, 1.0)
	var wf: float = clampf(_t / 6.0, 0.0, 1.0)
	for e in _sight:
		e[1] = float(e[2]) * grow * (1.0 - thin)
		e[0] = (e[0] as Vector3) + WIND * delta * wf
	_lamps_t -= delta
	if _lamps_t <= 0.0 and _mmi != null and not _sight.is_empty():
		_lamps_t = 0.25
		_mmi.set_instance_shader_parameter("lamps", StreetLamps.on_cloud(_sight[0][0], _sight[0][2]))
	if _t >= _life:
		Effects.over(self)

func _exit_tree() -> void:
	for e in _sight:
		SmokeScreen.clouds.erase(e)
	_sight.clear()
	_alive -= _n
	_n = 0
