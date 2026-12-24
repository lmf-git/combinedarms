class_name SolarSystem
extends Node3D
## The other planets: rough placeholders, each in the right part of the sky.
##
## None of them is a place yet the way the planet and the moon are -- no
## ground, no gravity in the sums -- only a ball of the right size and colour
## going round the sun on its own circle at its own rate, drawn the way the
## moon is (`Moon`): carried in to a fraction of the camera's far plane along
## the line to where it really is, shrunk by the same proportion. Real sizes
## would leave all of them a pixel or less, so each is drawn no smaller than a
## small disc: a placeholder is something to be seen.
##
## A starship can warp out to one (`Starship`), and then it is drawn as it
## would be from a low orbit round it -- the planet underneath, on its day
## side, the others where they would be from there -- while the home planet,
## its air and its cloud and the moon are put away (`Sim.away`). The light on
## it is the sky's own sun, wherever the clock has that: the ship is lit by
## the same one.
##
## Every surface is made up in the shader from the planet's own noise: rock
## and craters, a cloud deck, the bands of a gas giant, an ice giant's haze.

const AU := 1.495978707e11
## No planet is drawn smaller than this, radians across the eye.
const MIN_ANG := 0.0022
## How far out from the sun SOVEREIGN keeps, in AU (`CapitalShip`).
const SUN_ORBIT_AU := 0.3
## name, radius (m), distance from the sun (AU), year (days), where it starts
## (radians), the look (`KINDS`), two colours, and a ring.
const PLANETS := [
	["MERCURY", 2.4397e6, 0.387, 87.97, 1.1, "rock", Color(0.55, 0.53, 0.50), Color(0.33, 0.31, 0.29), false],
	["VENUS", 6.0518e6, 0.723, 224.7, 2.6, "cloud", Color(0.93, 0.84, 0.62), Color(0.80, 0.68, 0.45), false],
	["EARTH", 6.371e6, 1.0, 365.25, 0.0, "earth", Color(0.16, 0.34, 0.70), Color(0.30, 0.46, 0.22), false],
	["MARS", 3.3895e6, 1.524, 686.98, 4.1, "rock", Color(0.76, 0.38, 0.20), Color(0.45, 0.22, 0.12), false],
	["JUPITER", 6.9911e7, 5.203, 4332.6, 0.6, "bands", Color(0.86, 0.76, 0.62), Color(0.62, 0.42, 0.28), false],
	["SATURN", 5.8232e7, 9.537, 10759.2, 5.3, "bands", Color(0.90, 0.83, 0.62), Color(0.74, 0.64, 0.44), true],
	["URANUS", 2.5362e7, 19.19, 30688.5, 3.4, "ice", Color(0.66, 0.86, 0.88), Color(0.52, 0.76, 0.80), false],
	["NEPTUNE", 2.4622e7, 30.07, 60182.0, 1.9, "ice", Color(0.30, 0.46, 0.88), Color(0.20, 0.30, 0.70), false],
]
const KINDS := {"rock": 0, "cloud": 1, "bands": 2, "ice": 3, "earth": 4}
## The plane they go round in, as its axis in the planet's frame: the moon's
## is near enough for a placeholder.
const ECLIPTIC := Vector3(0.1908, 0.9063, 0.3772)

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform vec3 sun_dir = vec3(1.0, 0.0, 0.0);
uniform vec3 col_a : source_color = vec3(0.7);
uniform vec3 col_b : source_color = vec3(0.4);
uniform int kind = 0;
uniform float seed = 0.0;
uniform float show = 1.0;
varying vec3 onorm;
varying vec3 wnorm;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3) + seed);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += vnoise(p) * a;
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

void vertex() {
	onorm = normalize(VERTEX);
	wnorm = normalize((MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(onorm);
	vec3 col;
	float rim_air = 0.0;
	if (kind == 0) {
		// rock: plains and highlands, and craters at three sizes
		float h = fbm(n * 3.0);
		col = mix(col_b, col_a, smoothstep(0.35, 0.65, h));
		for (int o = 0; o < 3; o++) {
			float f = 7.0 * pow(3.0, float(o));
			vec3 cell = floor(n * f);
			vec3 c = (cell + vec3(hash(cell), hash(cell + 7.0), hash(cell + 13.0))) / f;
			float d = length(n - c) * f;
			float sz = 0.18 + 0.2 * hash(cell + 3.0);
			col *= 1.0 + (smoothstep(sz, sz * 0.8, d) * -0.25
				+ smoothstep(sz * 1.25, sz, d) * smoothstep(sz * 0.8, sz, d) * 0.3)
				* step(0.5, hash(cell + 21.0));
		}
		// white caps at the poles, as Mars has
		col = mix(col, vec3(0.92), smoothstep(0.86, 0.93, abs(n.y)) * step(0.6, col_a.r));
	} else if (kind == 1) {
		// a deck of cloud, streaked along the latitudes
		float s = fbm(vec3(n.x * 2.0, n.y * 9.0, n.z * 2.0) + fbm(n * 4.0) * 1.5);
		col = mix(col_b, col_a, s);
		rim_air = 0.5;
	} else if (kind == 2) {
		// bands, wound by the turbulence between them, and the odd storm
		float lat = n.y + (fbm(n * 6.0) - 0.5) * 0.12;
		float b = sin(lat * 26.0) * 0.5 + 0.5;
		col = mix(col_b, col_a, b) * (0.88 + fbm(n * 14.0) * 0.24);
		float st = length(vec2(atan(n.z, n.x) - 0.8, (n.y + 0.36) * 2.2));
		col = mix(col, vec3(0.72, 0.36, 0.24), smoothstep(0.22, 0.12, st) * step(0.5, col_a.r - col_a.b + 0.4));
		rim_air = 0.35;
	} else if (kind == 3) {
		// an ice giant: haze, faint bands
		col = mix(col_b, col_a, 0.5 + 0.5 * sin(n.y * 9.0) * 0.3 + fbm(n * 5.0) * 0.2);
		rim_air = 0.45;
	} else {
		// home, from far off: sea, land, cloud
		float land = smoothstep(0.52, 0.56, fbm(n * 2.6));
		col = mix(col_a, col_b, land);
		col = mix(col, vec3(0.95), smoothstep(0.55, 0.75, fbm(n * 5.0 + 3.0)) * 0.8);
		col = mix(col, vec3(0.95), smoothstep(0.88, 0.94, abs(n.y)));
		rim_air = 0.6;
	}
	float l = dot(normalize(wnorm), sun_dir);
	float lit = smoothstep(-0.05, 0.15, l);
	// what air it has scatters a little light round the limb
	float limb = pow(1.0 - abs(dot(normalize(wnorm), normalize(VIEW * -1.0))), 3.0);
	ALBEDO = (col * (0.015 + lit * 1.15) + vec3(0.5, 0.6, 0.8) * limb * rim_air * lit * 0.5) * show;
}
"""

const RING_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, blend_mix;

uniform vec3 col : source_color = vec3(0.85, 0.78, 0.62);
uniform float lit = 1.0;
varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float r = length(lpos.xz);
	// the gaps, and ringlets inside the rings
	float a = smoothstep(1.24, 1.30, r) * smoothstep(2.30, 2.22, r);
	a *= 1.0 - smoothstep(1.92, 1.95, r) * smoothstep(2.00, 1.97, r) * 0.9;
	a *= 0.55 + 0.45 * sin(r * 90.0);
	ALBEDO = col * (0.15 + 0.85 * lit);
	ALPHA = a * 0.85;
}
"""

var _body: Array = []          # MeshInstance3D a planet, in PLANETS order
var _mats: Array = []
var _ball: ArrayMesh
## What they were last put in the sky for: [visiting, the camera's reach].
var _put_for: Array = []
var _ring: MeshInstance3D
var _ring_mat: ShaderMaterial
## The planet the eye is at, or "" for home; and which way is down to it
## there, in the world's frame, as it was on arriving.
var visiting := ""
var visit_down := Vector3.DOWN
## How high above it the eye is, in its radii.
var visit_alt := 0.6

func build() -> void:
	_ball = MeshKit.globe(MeshKit.even_rings(64), 128, 1.0, true, true).commit()
	var sh := Shader.new()
	sh.code = SHADER
	for i in PLANETS.size():
		var pd: Array = PLANETS[i]
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("col_a", pd[6])
		m.set_shader_parameter("col_b", pd[7])
		m.set_shader_parameter("kind", int(KINDS[pd[5]]))
		m.set_shader_parameter("seed", float(i) * 0.37)
		var mi := MeshInstance3D.new()
		mi.name = String(pd[0]).capitalize()
		mi.mesh = MeshKit.dot()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384.0
		mi.visible = false
		add_child(mi)
		_body.append(mi)
		_mats.append(m)
	# Saturn's rings: a flat annulus out to 2.3 of its radii
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 96
	for k in seg:
		var a0: float = TAU * float(k) / float(seg)
		var a1: float = TAU * float(k + 1) / float(seg)
		var i0 := Vector3(cos(a0), 0, sin(a0)) * 1.24
		var o0 := Vector3(cos(a0), 0, sin(a0)) * 2.30
		var i1 := Vector3(cos(a1), 0, sin(a1)) * 1.24
		var o1 := Vector3(cos(a1), 0, sin(a1)) * 2.30
		for v in [i0, o0, o1, i0, o1, i1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	_ring_mat = ShaderMaterial.new()
	var rsh := Shader.new()
	rsh.code = RING_SHADER
	_ring_mat.shader = rsh
	_ring = MeshInstance3D.new()
	_ring.name = "SaturnRings"
	_ring.mesh = st.commit()
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.extra_cull_margin = 16384.0
	_ring.visible = false
	add_child(_ring)

static func index_of(nm: String) -> int:
	for i in PLANETS.size():
		if String(PLANETS[i][0]) == nm:
			return i
	return -1

## Where planet `i` is from the sun, metres, in the planet's frame, given
## which way the sun is from home (also in the planet's frame): home is put
## where that says, and the rest where their years have taken them since.
static func helio(i: int, sun_from_home: Vector3, days: float) -> Vector3:
	var e1: Vector3 = -sun_from_home.normalized()
	var nrm: Vector3 = ECLIPTIC.normalized()
	e1 = (e1 - nrm * e1.dot(nrm)).normalized()
	var e2: Vector3 = nrm.cross(e1)
	var pd: Array = PLANETS[i]
	var home: Array = PLANETS[2]
	# the angle each has come round since, less home's: home stays on e1
	var d: float = float(pd[4]) + days * TAU / float(pd[3]) - days * TAU / float(home[3])
	if i == 2:
		d = 0.0
	return (e1 * cos(d) + e2 * sin(d)) * float(pd[2]) * AU

## Put them in the sky for this camera, lit from `sun` (where the light comes
## from, the world's frame).
func follow(cam: Camera3D, sun: Vector3) -> void:
	if _body.is_empty() or cam == null or not is_instance_valid(cam):
		return
	var sun_p: Vector3 = Sim.world_to_planet_dir(sun.normalized())
	var days: float = Sim.space_time / 86400.0
	var at_i: int = index_of(visiting) if visiting != "" else 2
	var eye_p: Vector3
	if at_i < 0:
		# somewhere that is not a planet: SOVEREIGN's orbit, a third of the
		# way in from home to the sun, along the line to home
		eye_p = helio(2, sun_p, days) * SUN_ORBIT_AU
	else:
		var here: Vector3 = helio(at_i, sun_p, days)
		# the eye, when away: above the planet being visited, down being `visit_down`
		eye_p = here
		if visiting != "":
			eye_p = here - Sim.world_to_planet_dir(visit_down) * float(PLANETS[at_i][1]) * (1.0 + visit_alt)
	var eye: Vector3 = cam.global_position
	var carry_most: float = cam.far * 0.9
	# They are carried round the eye together, and one of them is worked out
	# afresh each frame: from home none of them moves a pixel in a minute. All
	# of them, visiting one, or on first coming away.
	global_position = eye
	var put_for: Array = [visiting, cam.far]
	var all: bool = visiting != "" or put_for != _put_for
	_put_for = put_for
	var turn: int = Engine.get_process_frames() % PLANETS.size()
	for i in PLANETS.size():
		if not all and i != turn:
			continue
		var mi: MeshInstance3D = _body[i]
		if bool(PLANETS[i][8]):
			_ring.visible = false
		# home is the planet itself, drawn by `Planet`, until it is far off
		if i == 2 and visiting == "":
			mi.visible = false
			continue
		var pd: Array = PLANETS[i]
		var to_p: Vector3 = helio(i, sun_p, days) - eye_p
		var dist: float = maxf(to_p.length(), 1.0)
		var to_w: Vector3 = Sim.planet_to_world_dir(to_p / dist)
		var r: float = float(pd[1])
		var ang: float = r / dist
		var shown_r: float = maxf(ang, MIN_ANG * 0.5)
		var carry: float = carry_most * (0.98 if i == at_i else 1.0)
		mi.visible = true
		mi.position = to_w * carry
		mi.scale = Vector3.ONE * (shown_r * carry)
		var ball: ArrayMesh = MeshKit.dot() if MeshKit.is_dot(shown_r, get_viewport()) else _ball
		if mi.mesh != ball:
			mi.mesh = ball
		# lit from where the sun is from it: the one being visited from where
		# the sky's own sun is, so it and the ship are lit alike
		var from_sun: Vector3 = Sim.planet_to_world_dir(-helio(i, sun_p, days).normalized())
		if i == at_i and visiting != "":
			from_sun = sun.normalized()
		var m: ShaderMaterial = _mats[i]
		m.set_shader_parameter("sun_dir", from_sun)
		m.set_shader_parameter("show", 1.0 if visiting != "" else _daylight(eye, sun))
		if bool(pd[8]):
			_ring.visible = true
			_ring.position = mi.position
			_ring.basis = Basis(Vector3.RIGHT, 0.47).scaled(mi.scale)
			_ring_mat.set_shader_parameter("lit", clampf(from_sun.dot(Vector3.UP) * 0.5 + 0.7, 0.2, 1.0))

## How much a planet shows through the sky: from inside the lit air, hardly.
func _daylight(eye: Vector3, sun: Vector3) -> float:
	var up_here: Vector3 = Sim.up_at(eye)
	var day: float = smoothstep(-0.12, 0.10, up_here.dot(sun.normalized()))
	var air: float = clampf(1.0 - Sim.altitude(eye) / 60000.0, 0.0, 1.0)
	return 1.0 - 0.85 * day * air
