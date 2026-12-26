class_name Facade
extends RefCounted
## What the outside of a town building looks like: its walls and its windows,
## on every storey.
##
## A town block was a box with a panelled grey material: three greys to choose
## from, no windows at all above the ground floor -- the ground floor of a
## street-fight building is cut from walls, so it had real ones -- and every
## building on the map read as the same block. This draws the windows in the
## shader, a row to a storey, on every face, and gives each building a style of
## its own from where it stands: brick, render, concrete panel, curtain wall,
## stone or painted plaster, each in a range of colours, with its own storey
## height and window rhythm. Drawn rather than built, it costs nothing more per
## building than the box did.
##
## Where a building is built out of walls (`TownSet`, `BuildingShell`) the
## windows are real openings, and its walls take the same style with no
## windows drawn on them: `wall_material`.

## How many styles there are.
const STYLES := 6
const BRICK := 0
const RENDER := 1
const PANEL := 2
const GLASS := 3
const STONE := 4
const PLASTER := 5

## What each style is painted: four of each, one by its tint (in linear light, as the shader has them).
const PAINTS := [
	[Vector3(0.46, 0.20, 0.14), Vector3(0.55, 0.28, 0.18), Vector3(0.38, 0.19, 0.15), Vector3(0.60, 0.44, 0.30)],
	[Vector3(0.86, 0.82, 0.72), Vector3(0.80, 0.78, 0.74), Vector3(0.83, 0.76, 0.62), Vector3(0.74, 0.78, 0.76)],
	[Vector3(0.58, 0.58, 0.56), Vector3(0.64, 0.62, 0.58), Vector3(0.52, 0.53, 0.54), Vector3(0.62, 0.60, 0.55)],
	[Vector3(0.20, 0.23, 0.26), Vector3(0.28, 0.29, 0.30), Vector3(0.16, 0.20, 0.22), Vector3(0.32, 0.30, 0.27)],
	[Vector3(0.74, 0.68, 0.56), Vector3(0.66, 0.62, 0.54), Vector3(0.78, 0.74, 0.66), Vector3(0.62, 0.56, 0.46)],
	[Vector3(0.80, 0.62, 0.36), Vector3(0.72, 0.42, 0.32), Vector3(0.52, 0.60, 0.66), Vector3(0.60, 0.68, 0.52)],
]

static var _shader: Shader = null
static var _block_mat: ShaderMaterial = null
static var _walls: Dictionary = {}

## A building's style, from where it stands: the same answer for the block
## drawn in the town's batch and for the walls built in its place, because
## both stand on the same footprint. `x`, `z` on the chart the world was
## built on. As (style / 8, seed, tint, storey height share).
static func style_of(x: float, z: float) -> Color:
	var h: int = hash(Vector2i(roundi(x * 0.25), roundi(z * 0.25)))
	var rng := RandomNumberGenerator.new()
	rng.seed = h
	# fewer curtain walls than anything else: a town is mostly not offices
	var weights := [0.24, 0.2, 0.16, 0.08, 0.14, 0.18]
	var roll := rng.randf()
	var style := 0
	for k in weights.size():
		roll -= float(weights[k])
		if roll <= 0.0:
			style = k
			break
	return Color((float(style) + 0.5) / 8.0, rng.randf(), rng.randf(), rng.randf())

## The colour of a building's walls.
static func paint_of(s: Color) -> Vector3:
	return PAINTS[style_index(s)][clampi(int(s.b * 4.0), 0, 3)]

static func style_index(s: Color) -> int:
	return clampi(int(s.r * 8.0), 0, STYLES - 1)

## How far apart a style's windows are, centre to centre, in metres.
static func window_pitch(s: Color) -> float:
	match style_index(s):
		GLASS:
			return 1.6
		PANEL:
			return 2.4 + 0.6 * s.g
		_:
			return 2.8 + 1.0 * s.g

## Style `s` for a block that starts some floors up, over the ones built in its place: what is
## at the foot of it is not its ground floor, with a shopfront and the street's dirt on it.
static func raised(s: Color) -> Color:
	return Color(s.r, s.g, s.b, 2.0)

## The material for the town's blocks: the style comes from each instance's
## custom data (`style_of`), so one material draws them all.
static func block_material() -> ShaderMaterial:
	if _block_mat == null:
		_block_mat = ShaderMaterial.new()
		_block_mat.shader = _shade()
		_block_mat.set_shader_parameter("use_instance", true)
		_block_mat.set_shader_parameter("windows", true)
	return _block_mat

## The material for walls built for a building in style `s`: the same face,
## with no windows drawn on it -- they are cut in it.
##
## The style goes in as numbers, not as a colour: a Color handed to a shader is
## taken out of sRGB on the way, and style 1 of 8 came out as style 0, 3 as 1.
## A white block turned to brick as someone came near it and its walls were
## built. `roof`, the colour of its kind's roof, or none: the wall's, darker.
##
## An office block's walls are glass from floor to floor: `ext` (half across,
## half as high as its floors over the ground one, half along), the level its
## first floor starts at and how high a storey is, and the outside of its walls
## is drawn as the block is, mullions, spandrels and dark glass, round the real
## windows cut in it.
static func wall_material(s: Color, roof := Color(0, 0, 0, 0), ext := Vector3.ZERO, base := 0.0,
		storey := 0.0) -> ShaderMaterial:
	var key := "%d:%.3f:%.3f:%.3f:%s" % [style_index(s), s.g, s.b, s.a, roof.to_html()]
	var curtain: bool = style_index(s) == GLASS and storey > 0.0
	if curtain:
		key += ":%s:%.2f:%.3f" % [str(ext), base, storey]
	if not _walls.has(key):
		var m := ShaderMaterial.new()
		m.shader = _shade()
		m.set_shader_parameter("use_instance", false)
		m.set_shader_parameter("windows", false)
		m.set_shader_parameter("style_u", Vector4(s.r, s.g, s.b, s.a))
		m.set_shader_parameter("roof_u", _linear(roof))
		if curtain:
			m.set_shader_parameter("curtain", true)
			m.set_shader_parameter("ext_u", ext)
			m.set_shader_parameter("base_u", base)
			m.set_shader_parameter("storey_u", storey)
		_walls[key] = m
	return _walls[key]

static func _shade() -> Shader:
	if _shader == null:
		var code := SHADER
		for k in PAINTS.size():
			var four: Array = (PAINTS[k] as Array).map(func(c: Vector3) -> String: return "vec3(%.3f, %.3f, %.3f)" % [c.x, c.y, c.z])
			code = code.replace("PAINT_%d" % k, ", ".join(four))
		_shader = Shader.new()
		_shader.code = code
	return _shader

## A block's material of its own, for a length of it that is falling (`TowerFall.ClosedRun`).
## `roof`, what its roof is covered with: a block standing has that on a surface of its own.
static func falling_material(roof := Color(0, 0, 0, 0)) -> ShaderMaterial:
	var m: ShaderMaterial = block_material().duplicate()
	m.set_shader_parameter("roof_u", _linear(roof))
	return m

static func _linear(c: Color) -> Vector4:
	var l: Color = c.srgb_to_linear()
	return Vector4(l.r, l.g, l.b, c.a)

const SHADER := """
shader_type spatial;
render_mode cull_back;

uniform bool use_instance = true;
// 0 by day, 1 at night (`Weather`): some of the windows are lit
global uniform float city_night;
uniform bool windows = true;
uniform vec4 style_u = vec4(0.06, 0.5, 0.5, 0.5);
// its roof, linear; no alpha, none given
uniform vec4 roof_u = vec4(0.0);
// built walls of an office block, drawn as its glass (`wall_material`)
uniform bool curtain = false;
uniform vec3 ext_u = vec3(1.0);
uniform float base_u = 0.0;
uniform float storey_u = 3.1;
// a length of a block that is falling (`TowerFall.ClosedRun`): how far up the whole of it
// this starts, how high the whole of it is, and how knocked about it is by now, 0 to 1
uniform float foot_u = 0.0;
uniform float tall_u = 0.0;
uniform float broken = 0.0;
// its lights, 0 once the building has lost its power (`BuildingShell`)
uniform float lit_u = 1.0;

varying vec3 lpos;
varying vec3 lnrm;
varying vec3 half_ext;
varying vec4 sty;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float h31(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz));
	if (!use_instance) {
		sc = vec3(1.0);
	}
	lpos = VERTEX * sc;
	lnrm = NORMAL;
	half_ext = curtain ? ext_u : sc * 0.5;
	if (tall_u > 0.0) {
		lpos.y += foot_u;
		half_ext.y = tall_u * 0.5;
	}
	sty = use_instance ? INSTANCE_CUSTOM : style_u;
}

// How much of a pixel `w` wide (in units of the pattern) centred on `x` is
// joint, the joint being where fract(x) > `edge`: the pattern averaged over
// the pixel, exactly, rather than sampled at its middle. Sampled, a course of
// brick a few metres off was finer than a pixel and each pixel landed on
// mortar or brick at random -- which is the moire that crawled over every
// brick and stone face in town as the eye moved.
float joint_f(float x, float edge, float w) {
	w = max(w, 1e-4);
	float a = x - 0.5 * w;
	float b = x + 0.5 * w;
	float fa = floor(a) * (1.0 - edge) + max(fract(a) - edge, 0.0);
	float fb = floor(b) * (1.0 - edge) + max(fract(b) - edge, 0.0);
	return clamp((fb - fa) / w, 0.0, 1.0);
}

vec3 pick(float t, vec3 a, vec3 b, vec3 c, vec3 d) {
	return t < 0.25 ? a : (t < 0.5 ? b : (t < 0.75 ? c : d));
}

// ragged patches, 0 to 1
float patchy(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
		mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 glow = vec3(0.0);
	int style = clamp(int(sty.r * 8.0), 0, 5);
	float seed = sty.g;
	float tint = sty.b;
	float storey = mix(3.0, 3.5, sty.a);
	if (use_instance) {
		// the storeys it is built with when its walls are (`BuildingShell`)
		storey = half_ext.y * 2.0 / max(1.0, floor(half_ext.y * 2.0 / 3.1 + 0.5));
	}
	// it starts some floors up (`raised`)
	bool up = use_instance && sty.a > 1.5;
	vec3 n = normalize(lnrm);
	bool side = abs(n.y) < 0.5;
	// across the face, and how long the face is either way of its middle
	float u = abs(n.x) > 0.5 ? lpos.z * sign(n.x) : -lpos.x * sign(n.z);
	float run = abs(n.x) > 0.5 ? half_ext.z : half_ext.x;
	float v = lpos.y;
	if (!side) {
		u = lpos.x;
		v = lpos.z;
	}
	// metres a pixel, across and up the face (out of every branch below:
	// derivatives are only good where all four pixels of a quad take them)
	float du = max(fwidth(u), 1e-4);
	float dv = max(fwidth(v), 1e-4);
	float dl = max(du, dv);

	// ------------------------------------------------------------ the wall
	vec3 wall;
	float rough = 0.9;
	// a third of a metre a cell: averaged out once a cell is under a pixel
	float grain = mix(h31(floor(lpos * 3.0)), 0.5, smoothstep(0.15, 0.4, dl));
	float mott = h31(floor(lpos * 0.35 + seed * 13.0));
	if (style == 0) {
		// brick: courses, the joints set back and lighter
		wall = pick(tint, PAINT_0);
		float row = floor(v / 0.075);
		float bx = (u + mod(row, 2.0) * 0.115) / 0.23;
		float jv = joint_f(v / 0.075, 0.86, dv / 0.075);
		float jh = joint_f(bx, 0.93, du / 0.23);
		float joint = 1.0 - (1.0 - jv) * (1.0 - jh);
		// each brick its own shade, while a brick is bigger than a pixel
		float each = 1.0 - smoothstep(0.25, 0.7, max(dv / 0.075, du / 0.23));
		wall *= 1.0 + 0.3 * (h21(vec2(floor(bx), row)) - 0.5) * each;
		wall = mix(wall, vec3(0.62, 0.6, 0.56), joint * 0.7);
		rough = 0.95;
	} else if (style == 1) {
		// render: smooth, pale, a little weathered toward the ground
		wall = pick(tint, PAINT_1);
		wall *= 0.92 + 0.08 * (up ? 1.0 : smoothstep(0.0, 2.5, v));
		rough = 0.85;
	} else if (style == 2) {
		// concrete panels: seams a storey high, streaks down from the joints
		wall = pick(tint, PAINT_2);
		float py = fract(v / storey);
		float seam = max(joint_f(u / 3.6 + 0.015, 0.97, du / 3.6), joint_f(v / storey, 0.97, dv / storey));
		float streak = mix(h21(vec2(floor(u * 3.0), 0.0)), 0.5, smoothstep(0.15, 0.4, du))
			* smoothstep(1.0, 0.0, py) * 0.08;
		wall *= (1.0 - seam * 0.35) * (1.0 - streak);
		rough = 0.92;
	} else if (style == 3) {
		// curtain wall: the spandrels dark, the mullions bright
		wall = pick(tint, PAINT_3);
		rough = 0.5;
	} else if (style == 4) {
		// stone: ashlar blocks
		wall = pick(tint, PAINT_4);
		float row2 = floor(v / 0.45);
		float bx2 = (u + mod(row2, 2.0) * 0.4) / 0.8;
		float joint2 = 1.0 - (1.0 - joint_f(v / 0.45, 0.94, dv / 0.45))
			* (1.0 - joint_f(bx2, 0.97, du / 0.8));
		float each2 = 1.0 - smoothstep(0.25, 0.7, max(dv / 0.45, du / 0.8));
		wall *= 0.98 + 0.16 * (h21(vec2(floor(bx2), row2)) - 0.5) * each2;
		wall *= 1.0 - joint2 * 0.25;
		rough = 0.93;
	} else {
		// painted plaster, in a colour
		wall = pick(tint, PAINT_5);
		rough = 0.88;
	}
	wall *= 0.94 + 0.1 * mott + 0.03 * grain;
	// a band at every floor, on the masonry styles
	if (side && (style == 0 || style == 4) && (up || v > 0.5)) {
		wall *= 1.0 + 0.18 * joint_f(v / storey + 0.04, 0.96, dv / storey);
	}

	vec3 col = wall;
	float metal = 0.0;
	float spec = 0.5;

	// ------------------------------------------------------------ windows
	bool drawn = windows;
	float fl_up = 0.0;
	if (curtain) {
		// the outside of the outside walls only
		drawn = abs(n.x) > 0.5 ? lpos.x * sign(n.x) > half_ext.x - 0.05
			: lpos.z * sign(n.z) > half_ext.z - 0.05;
		v -= base_u;
		storey = storey_u;
		fl_up = 1.0;
	}
	if (drawn && side && run > 1.6) {
		float pitch = style == 3 ? 1.6 : (style == 2 ? 2.4 + 0.6 * seed : 2.8 + 1.0 * seed);
		float fl = floor(v / storey) + fl_up;
		float fy = fract(v / storey);
		// the bays centred on the face, none within a metre of the corner
		float nb = floor((run * 2.0 - 2.0) / pitch);
		float off = (run * 2.0 - nb * pitch) * 0.5;
		float k = floor((u + run - off) / pitch);
		float fx = (u + run - off) / pitch - k;
		bool in_bay = k >= 0.0 && k < nb && abs(u) < run - 0.6;
		float wx0 = style == 3 ? 0.04 : 0.24;
		float wy0 = style == 3 ? 0.06 : 0.30;
		float wy1 = style == 3 ? 0.96 : 0.78;
		if (style != 3) {
			// the size and the height of the real ones (`WIN_HALF`, `SILL`)
			wx0 = 0.5 - 0.6 / pitch;
			wy0 = 1.2 / storey;
			wy1 = 2.5 / storey;
		}
		// Which of its faces this is, and which row, counted down from the roof. That stays
		// where it is when a block is opened from the foot up, so every pane keeps the shade
		// it had. (They were told apart by the metre along the wall they were on, which put
		// two or three shades into one sheet of glass and half a blind into another.)
		float way = abs(n.x) > 0.5 ? (n.x > 0.0 ? 1.0 : 2.0) : (n.z > 0.0 ? 3.0 : 4.0);
		float down = floor((half_ext.y * 2.0 - v) / storey);
		// the parapet over the top row, as deep as over the real ones: under it the frames
		// close as they do in the rows below
		float parapet = style == 3 ? 0.35 : 0.55;
		bool under_top = v < half_ext.y * 2.0 - parapet;
		if (down < 0.5) {
			wy1 = min(wy1, 1.0 - parapet / storey);
		}
		// a shopfront on the ground floor of some
		bool shop = fl < 0.5 && !up && (style == 1 || style == 5) && seed > 0.45;
		if (shop) {
			wx0 = 0.08;
			wy0 = 0.08;
			wy1 = 0.82;
		}
		if (in_bay && under_top && fx > wx0 && fx < 1.0 - wx0 && fy > wy0 && fy < wy1) {
			float ex = min(fx - wx0, 1.0 - wx0 - fx) * pitch;
			float ey = min(fy - wy0, wy1 - fy) * storey;
			float frame_w = style == 3 ? 0.05 : 0.07;
			if (min(ex, ey) < frame_w) {
				// the frame
				col = style == 3 ? vec3(0.62, 0.64, 0.66) : (tint > 0.5 ? vec3(0.9) : vec3(0.22, 0.2, 0.18));
				rough = 0.6;
			} else {
				// glass: dark, a little of the sky in it, some lit inside
				float pane = h21(vec2(k + seed * 31.0, down + way * 37.0));
				vec3 glass = mix(vec3(0.05, 0.07, 0.09), vec3(0.16, 0.2, 0.24), pane);
				float fres = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 3.0);
				col = mix(glass, vec3(0.45, 0.55, 0.65), fres * 0.6);
				// blinds drawn in some
				if (pane > 0.78 && fy > wy1 - (wy1 - wy0) * 0.45) {
					col = vec3(0.55, 0.52, 0.46);
				}
				// and after dark, a light on in some of them: warm, cold, a
				// television's blue
				float on = h21(vec2(down * 1.31 + seed * 7.0, k * 0.77 + way * 23.0));
				if (city_night > 0.01 && on < 0.38) {
					vec3 lamp = on < 0.05 ? vec3(0.45, 0.55, 1.0) : (on < 0.12 ? vec3(0.95, 0.95, 0.88) : vec3(1.0, 0.74, 0.42));
					glow = lamp * (0.7 + pane * 0.8);
				}
				rough = 0.08;
				metal = 0.2;
				spec = 0.8;
				if (broken > 0.0 && h21(vec2(k * 1.7 + 3.0, fl * 2.3 + seed * 5.0)) < broken * 1.1) {
					// blown out: the dark of the room behind it
					col = vec3(0.02);
					glow = vec3(0.0);
					rough = 1.0;
					metal = 0.0;
					spec = 0.1;
				}
			}
		} else if (in_bay && under_top && style != 3 && fy > wy0 - 0.04 && fy < wy0
				&& fx > wx0 - 0.02 && fx < 1.0 - wx0 + 0.02) {
			// the sill
			col = wall * 1.25;
		}
		// the curtain wall's spandrel bands between the floors
		if (style == 3 && (fy <= wy0 || fy >= wy1)) {
			col = wall * 0.8;
		}
		// Far enough off that a window is a few pixels, its edges flicker as
		// each pixel lands in or out of it: so there the bay is drawn as what
		// it averages to, glass and frame and wall in their shares.
		float px_bay = min(pitch / du, storey / dv);
		float far_w = 1.0 - smoothstep(3.0, 7.0, px_bay);
		if (far_w > 0.0 && in_bay && under_top) {
			float share = (1.0 - 2.0 * wx0) * (wy1 - wy0);
			vec3 glass_avg = vec3(0.10, 0.13, 0.16);
			vec3 avg = style == 3 ? mix(wall * 0.8, glass_avg, share) : mix(wall, glass_avg, share);
			col = mix(col, avg, far_w);
			glow = mix(glow, vec3(1.0, 0.76, 0.46) * share * 0.38, far_w);
			rough = mix(rough, 0.5, far_w);
			metal = mix(metal, 0.1, far_w);
		}
	}
	if (broken > 0.0 && side) {
		// cracked across, and its face off it in places down to the concrete (nothing in it
		// straight or round: it was as regular as a giraffe)
		vec2 p = vec2(u, v) + vec2(seed * 45.0 + n.x * 15.0, n.z * 25.0);
		p += vec2(patchy(p * 0.42), patchy(p * 0.42 + 31.0)) * 4.0 + vec2(patchy(p * 1.7 + 7.0), patchy(p * 1.7 + 53.0));
		vec2 q = p / 5.0;
		vec2 qi = floor(q);
		float f1 = 9.0;
		float f2 = 9.0;
		float own = 0.0;
		for (int a = -1; a <= 1; a++) {
			for (int b = -1; b <= 1; b++) {
				vec2 c = qi + vec2(float(a), float(b));
				vec2 o = c + vec2(h21(c), h21(c + 17.3)) - q;
				float dd = length(o);
				if (dd < f1) {
					f2 = f1;
					f1 = dd;
					own = h21(c + 5.1);
				} else if (dd < f2) {
					f2 = dd;
				}
			}
		}
		float off = patchy(p * 0.3 + 11.0) * 0.6 + patchy(p * 0.9 + 3.0) * 0.28 + patchy(p * 3.1) * 0.12;
		if (off < 0.18 + broken * 0.2) {
			col = vec3(0.40, 0.385, 0.36) * (0.75 + 0.4 * h21(floor(vec2(u, v) * 1.5)));
			glow = vec3(0.0);
			rough = 0.96;
			metal = 0.0;
			spec = 0.3;
		}
		// (a crack starts somewhere and stops somewhere)
		float wide = 0.045 * smoothstep(own * 0.8, own * 0.8 + 0.2, broken) * smoothstep(0.42, 0.6, patchy(p * 0.5 + 19.0));
		float line = 1.0 - smoothstep(wide * 0.6, wide + dl * 0.12, f2 - f1);
		col *= 1.0 - 0.85 * line * step(0.002, wide);
	}
	// the top of the box is its roof's: a parapet line round it
	if (!side) {
		col = roof_u.a > 0.5 && n.y > 0.0 ? roof_u.rgb : wall * 0.7;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = glow * city_night * 1.6 * lit_u;
}
"""
