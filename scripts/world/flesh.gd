class_name Flesh
extends RefCounted
## The materials of a person, made in code. Skin is not one flat colour:
## blood under it reddens the cheeks, the nose, the ears, the knuckles and
## lips; it is mottled and has pores and fine lines that catch the light;
## the light that goes into it comes back warm at the edges. The dead are
## grey-green, blotched with bruising, veined, wet in places.
##
## Fabric the same way: a weave, a little fuzz at the edges. Anything that
## hangs -- hair, a tie, a skirt, the hem of a coat -- swings with how he
## moves (`lag`, set by `Pilot` only while he is near enough to see it) and a
## breath of wind. Every detail fades out with distance, so a man a hundred
## metres off costs the same as the flat colour did.

const SKIN_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 skin : source_color = vec3(0.76, 0.57, 0.44);
uniform float dead = 0.0;
uniform float near_fade = 1.0;
uniform float rest_uv = 0.0;
varying vec3 lp;
varying float dist;

float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
float fbm(vec3 p) { return vn(p) * 0.5 + vn(p * 2.03) * 0.25 + vn(p * 4.1) * 0.125 + vn(p * 8.3) * 0.0625; }

void vertex() {
	// skinned (`BodySkin`): where it is at rest, carried in the UVs, so the
	// pattern stays on him as he moves
	lp = rest_uv > 0.5 ? vec3(UV.x, UV.y, UV2.x) : VERTEX;
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	// close to the lens he thins out (first person), as the flat colours did
	if (near_fade > 0.5) {
		float f = smoothstep(0.22, 0.48, dist);
		if (f < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	}
	// detail only where it can be seen: gone by forty metres
	float near = 1.0 - smoothstep(6.0, 40.0, dist);
	vec3 base = skin * COLOR.rgb;
	// mottling: blood nearer the surface in patches
	float blot = fbm(lp * 18.0);
	vec3 flush = mix(base, base * vec3(1.10, 0.86, 0.82), 0.55);
	base = mix(base, flush, smoothstep(0.45, 0.75, blot) * 0.6 * near);
	// freckles and moles, fine
	float fr = vn(lp * 260.0);
	base *= 1.0 - smoothstep(0.86, 0.95, fr) * 0.12 * near;
	// the dead: grey-green, bruised purple-brown, black-veined, sore red edges
	if (dead > 0.0) {
		float bruise = smoothstep(0.50, 0.80, fbm(lp * 9.0 + 3.1));
		base = mix(base, vec3(0.30, 0.22, 0.28), bruise * 0.55 * dead);
		float v = abs(fbm(lp * 26.0 + 7.0) - 0.5);
		float vein = 1.0 - smoothstep(0.0, 0.035, v);
		base = mix(base, vec3(0.16, 0.18, 0.20), vein * 0.55 * dead * near);
		float sore = smoothstep(0.62, 0.70, fbm(lp * 14.0 + 11.0));
		base = mix(base, vec3(0.45, 0.12, 0.10), sore * 0.6 * dead);
	}
	ALBEDO = base;
	// pores and fine lines: rougher between them, a little sheen on the high places
	float pore = vn(lp * 900.0);
	ROUGHNESS = mix(0.58, 0.70, pore * near) - (dead > 0.0 ? 0.25 * smoothstep(0.6, 0.8, blot) * dead : 0.0);
	SPECULAR = 0.35;
	// tiny bumps in the normal, from the pores
	float e = 0.0012;
	vec3 g = vec3(vn((lp + vec3(e,0,0)) * 900.0) - pore, vn((lp + vec3(0,e,0)) * 900.0) - pore,
		vn((lp + vec3(0,0,e)) * 900.0) - pore);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(g, 0.0)).xyz * 0.07 * near);
	// light that went in comes back warm, strongest at the edges
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	BACKLIGHT = vec3(0.45, 0.14, 0.10) * (1.0 - dead * 0.7) * 0.18;
	EMISSION = skin * vec3(0.10, 0.04, 0.03) * rim * (1.0 - dead) * near;
}
"""

const CLOTH_SHADER := """
shader_type spatial;
render_mode diffuse_burley, cull_disabled;
uniform vec3 cloth : source_color = vec3(0.5);
uniform float weave = 1.0;
uniform float sheen = 0.0;
uniform float near_fade = 1.0;
/// how much it hangs: 0 a shirt on his back, 1 hair or a skirt
uniform float hang = 0.0;
/// the local height it hangs from, and how long it is
uniform float hang_top = 0.0;
uniform float hang_len = 0.3;
/// set per figure by `Pilot`: which way and how far it lags behind him
instance uniform vec3 lag = vec3(0.0);
uniform float rest_uv = 0.0;
varying vec3 lp;
varying float dist;

float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }

void vertex() {
	// skinned (`BodySkin`): where it is at rest, carried in the UVs, so the
	// pattern stays on him as he moves
	lp = rest_uv > 0.5 ? vec3(UV.x, UV.y, UV2.x) : VERTEX;
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	if (hang > 0.0) {
		// further from where it hangs, the more it swings; past thirty metres
		// nobody can see it swing, so it does not
		float w = clamp((hang_top - VERTEX.y) / hang_len, 0.0, 1.0);
		w = w * w * hang * (1.0 - smoothstep(20.0, 30.0, dist));
		vec3 wind = vec3(sin(TIME * 2.1 + VERTEX.y * 9.0), 0.0, cos(TIME * 1.7 + VERTEX.x * 7.0)) * 0.006;
		vec3 d = (lag + wind) * w;
		// pushed out, never into him: lifts it as it swings
		VERTEX += d + vec3(0.0, length(d) * 0.4, 0.0);
	}
}

void fragment() {
	if (near_fade > 0.5) {
		float f = smoothstep(0.22, 0.48, dist);
		if (f < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	}
	float near = 1.0 - smoothstep(4.0, 25.0, dist);
	vec3 base = cloth * COLOR.rgb;
	// the weave: threads across and along, and wear
	float wx = sin(lp.x * 900.0 + lp.z * 900.0) * sin(lp.y * 900.0);
	base *= 1.0 + wx * 0.05 * weave * near;
	float wear = vn(lp * 30.0);
	base *= 0.92 + wear * 0.12;
	ALBEDO = base;
	ROUGHNESS = 0.92 - sheen * 0.5;
	SPECULAR = 0.2 + sheen * 0.4;
	// fuzz along the edges, where it turns from the eye
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO += cloth * rim * 0.12 * weave;
}
"""

## A sculpted body (`BodySculpt`): one mesh, its colour per vertex, what
## each vertex is made of in the colour's alpha -- 1 skin, 0 cotton, 0.2
## denim, 0.4 wool, 0.6 leather -- and its shading in creases already in the
## colour (ambient occlusion, baked).
const BODY_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float dead = 0.0;
uniform float near_fade = 1.0;
varying vec3 lp;
varying float dist;

float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }

/// set per figure by `Pilot`: which way and how far what hangs off him lags
/// behind him
instance uniform vec3 lag = vec3(0.0);

void vertex() {
	lp = vec3(UV.x, UV.y, UV2.x);
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	if (UV2.y > 0.0) {
		// a skirt: swung by how loose each vertex of it is (UV2.y,
		// `BodySculpt._hang`); past thirty metres nobody can see it swing
		float w = UV2.y * (1.0 - smoothstep(20.0, 30.0, dist));
		vec3 wind = vec3(sin(TIME * 2.1 + lp.y * 9.0), 0.0, cos(TIME * 1.7 + lp.x * 7.0)) * 0.006;
		vec3 d = (lag + wind) * w;
		// out and up as it swings, never in through his legs
		VERTEX += d + vec3(0.0, length(d) * 0.4, 0.0);
	}
}

void fragment() {
	if (near_fade > 0.5) {
		// (his chest and shoulders: his arms and hands are out in front of him
		// on what he is holding, and are meant to be seen. At rest they hang
		// clear of his sides, so how far out a point is there says which.)
		// His neck from further off: looked down past, it stood up in front of him
		// like a horn.
		float arm = smoothstep(0.18, 0.22, abs(lp.x));
		float neck = smoothstep(0.85, 0.95, COLOR.a) * smoothstep(1.32, 1.40, lp.y);
		float f = smoothstep(mix(mix(0.22, 0.50, neck), 0.07, arm), mix(mix(0.48, 0.85, neck), 0.13, arm), dist);
		if (f < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	}
	float near = 1.0 - smoothstep(5.0, 30.0, dist);
	float kind = COLOR.a;
	float is_skin = smoothstep(0.85, 0.95, kind);
	// the colours came in as the game writes them (sRGB)
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	// skin: a little uneven, warmer where blood is near the surface
	float blot = vn(lp * 14.0) * 0.6 + vn(lp * 37.0) * 0.4;
	vec3 sk = base * mix(vec3(0.97, 0.99, 1.0), vec3(1.04, 0.97, 0.95), blot);
	if (dead > 0.0) {
		float bruise = smoothstep(0.55, 0.85, vn(lp * 9.0 + 3.1));
		sk = mix(sk, vec3(0.28, 0.22, 0.26), bruise * 0.45 * dead);
		float v = abs(vn(lp * 30.0 + 7.0) - 0.5);
		sk = mix(sk, sk * vec3(0.55, 0.6, 0.65), (1.0 - smoothstep(0.0, 0.03, v)) * 0.5 * dead * near);
	}
	// cloth: the weave, finer for cotton, coarse twill for denim, knit for wool
	float wscale = kind < 0.1 ? 900.0 : (kind < 0.3 ? 520.0 : 300.0);
	float weave = sin(lp.x * wscale + lp.z * wscale) * sin(lp.y * wscale);
	float wamp = kind < 0.1 ? 0.035 : (kind < 0.3 ? 0.08 : (kind < 0.5 ? 0.07 : 0.0));
	vec3 cl = base * (1.0 + weave * wamp * near) * (0.95 + vn(lp * 25.0) * 0.08);
	float leather = smoothstep(0.5, 0.6, kind) * (1.0 - smoothstep(0.7, 0.75, kind));
	// hair: strands running down it, and a sheen along them
	float is_hair = smoothstep(0.75, 0.78, kind) * (1.0 - is_skin);
	float strand = vn(vec3(lp.x * 900.0, lp.y * 60.0, lp.z * 900.0));
	vec3 hr = base * (0.75 + strand * 0.5);
	ALBEDO = mix(mix(cl, hr, is_hair), sk, is_skin);
	ROUGHNESS = mix(mix(mix(0.9, 0.45, leather), 0.5, is_hair), 0.55 + 0.1 * blot, is_skin);
	SPECULAR = mix(mix(0.25, 0.5, is_hair), 0.45, is_skin);
	// light through skin comes back warm; cloth has a little fuzz at its edges
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	BACKLIGHT = vec3(0.40, 0.12, 0.08) * is_skin * (1.0 - dead) * 0.25;
	ALBEDO += base * rim * 0.10 * (1.0 - is_skin) * (1.0 - leather) * (1.0 - is_hair);
}
"""

static var _body_sh: Shader = null

## The sculpted body's material.
static func body(dead := 0.0, near_fade := true) -> ShaderMaterial:
	var k := "body%.1f%s" % [dead, str(near_fade)]
	if not _mats.has(k):
		if _body_sh == null:
			_body_sh = Shader.new()
			_body_sh.code = BODY_SHADER
		var m := ShaderMaterial.new()
		m.shader = _body_sh
		m.set_shader_parameter("dead", dead)
		m.set_shader_parameter("near_fade", 1.0 if near_fade else 0.0)
		_mats[k] = m
	return _mats[k]

static var _skin_sh: Shader = null
static var _cloth_sh: Shader = null
static var _mats: Dictionary = {}

## Skin of colour `col`; `dead` from 0 to 1.
static func skin(col: Color, dead := 0.0, near_fade := true) -> ShaderMaterial:
	var k := "s%s%.1f%s" % [col.to_html(), dead, str(near_fade)]
	if not _mats.has(k):
		if _skin_sh == null:
			_skin_sh = Shader.new()
			_skin_sh.code = SKIN_SHADER
		var m := ShaderMaterial.new()
		m.shader = _skin_sh
		m.set_shader_parameter("skin", col)
		m.set_shader_parameter("dead", dead)
		m.set_shader_parameter("near_fade", 1.0 if near_fade else 0.0)
		_mats[k] = m
	return _mats[k]

## Cloth of colour `col`. `kind`: "cotton", "denim", "wool", "leather",
## "silk", "hair". `hang` and its top and length for a part that swings.
static func cloth(col: Color, kind := "cotton", hang := 0.0, hang_top := 0.0, hang_len := 0.3) -> ShaderMaterial:
	var k := "c%s%s%.2f%.3f%.3f" % [col.to_html(), kind, hang, hang_top, hang_len]
	if not _mats.has(k):
		if _cloth_sh == null:
			_cloth_sh = Shader.new()
			_cloth_sh.code = CLOTH_SHADER
		var m := ShaderMaterial.new()
		m.shader = _cloth_sh
		m.set_shader_parameter("cloth", col)
		m.set_shader_parameter("weave", {"cotton": 1.0, "denim": 2.2, "wool": 1.6, "leather": 0.2,
			"silk": 0.3, "hair": 0.0}.get(kind, 1.0))
		m.set_shader_parameter("sheen", {"leather": 0.6, "silk": 0.8, "hair": 0.5}.get(kind, 0.0))
		m.set_shader_parameter("hang", hang)
		m.set_shader_parameter("hang_top", hang_top)
		m.set_shader_parameter("hang_len", hang_len)
		_mats[k] = m
	return _mats[k]

## `m` for a skinned body (`BodySkin`): its pattern from where the surface is
## at rest. Anything else as it is.
static func rest_version(m: Material) -> Material:
	var sm := m as ShaderMaterial
	if sm == null or (sm.shader != _skin_sh and sm.shader != _cloth_sh):
		return m
	var k := "rest%d" % sm.get_instance_id()
	if not _mats.has(k):
		var d: ShaderMaterial = sm.duplicate()
		d.set_shader_parameter("rest_uv", 1.0)
		_mats[k] = d
	return _mats[k]
