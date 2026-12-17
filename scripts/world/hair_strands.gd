class_name HairStrands
extends RefCounted
## Hair as hair: a thousand-odd thin ribbons, each a few strands wide, grown
## off the sculpted hair's surface (`BodySculpt.hair_shapes`) and combed the
## way the style goes -- flat over the scalp and back from the brow for short
## hair, away from the parting, over the head and then hanging for long
## hair, standing out and curling for curls. Drawn with the light running
## along the strands, darker at the roots, no two strands quite one colour.
##
## Only up close, on the sculpted head; it fades by `FAR`, and the shell
## under it is the hair from there on. Made with the head, off the main
## thread: nothing here touches the scene.

const FAR := 14.0
const SEGS := 6

## The strands' mesh arrays, from the hair shell's (`Sculpt.mesh` arrays),
## or empty. `style` as `Look`, `col` the hair colour, `seed_n` his.
static func build(shell: Array, style: String, col: Color, seed_n: int) -> Array:
	if shell.size() < 2 or style in ["bald", "buzz", "mohawk"]:
		return []
	var pv: PackedVector3Array = shell[0]
	var pn: PackedVector3Array = shell[1]
	if pv.is_empty():
		return []
	# natively, where it is: the same strands, a hundred times quicker
	var sc: Object = ClassDB.instantiate(&"Sculpt") if ClassDB.class_exists(&"Sculpt") else null
	if sc != null and sc.has_method(&"hair"):
		var h: Array = sc.call(&"hair", pv, pn, style, col, seed_n)
		if h.size() < 6:
			return []
		var na: Array = []
		na.resize(Mesh.ARRAY_MAX)
		na[Mesh.ARRAY_VERTEX] = h[0]
		na[Mesh.ARRAY_NORMAL] = h[1]
		na[Mesh.ARRAY_TANGENT] = h[2]
		na[Mesh.ARRAY_TEX_UV] = h[3]
		na[Mesh.ARRAY_COLOR] = h[4]
		na[Mesh.ARRAY_INDEX] = h[5]
		return na
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var long: bool = style in ["long", "bob"]
	var curls: bool = style in ["curly", "afro"]
	var want: int = 1700 if long else (1500 if curls else 1400)
	var stride: int = maxi(1, int(float(pv.size()) / float(want)))
	var length: float = {"short": 0.045, "side_part": 0.06, "balding": 0.03, "curly": 0.03, "afro": 0.035,
		"bob": 0.17, "long": 0.34, "ponytail": 0.05, "bun": 0.05}.get(style, 0.04)
	# each ribbon a lock of a few dozen hairs, not one
	var width: float = 0.011 if long else (0.007 if curls else 0.009)
	var crown := Vector3(0, 0.205, 0.03)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var i0: int = rng.randi() % stride
	var i: int = i0
	while i < pv.size():
		var root: Vector3 = pv[i]
		var n0: Vector3 = pn[i].normalized()
		i += stride
		# none along the cut edges of the shell, facing in or down, nor on its
		# very top, where a ribbon has no way to lie
		if n0.y < -0.6:
			continue
		var shade: float = rng.randf_range(0.82, 1.18)
		var c := Color(col.r * shade, col.g * shade, col.b * shade, 1.0)
		var ln: float = length * rng.randf_range(0.75, 1.15)
		var p: Vector3 = root + n0 * 0.0008
		var pts: Array = [p]
		var nrm: Array = [n0]
		var curl_ph: float = rng.randf() * TAU
		for k in SEGS:
			var n: Vector3 = _head_normal(p)
			var dir: Vector3
			if curls:
				# a tight curl, close to the head: round about the way it grows
				var t: float = float(k) / float(SEGS)
				var side: Vector3 = n.cross(Vector3.UP).normalized()
				var fwd: Vector3 = n.cross(side).normalized()
				dir = (n * (0.35 if style == "afro" else 0.15) + side * cos(curl_ph + t * 5.0) * 0.8
					+ fwd * sin(curl_ph + t * 5.0) * 0.8).normalized()
			else:
				# combed: back from the brow, out from the crown, down
				var away: Vector3 = p - crown
				away.y = 0.0
				dir = Vector3(0, -0.6, 0.55) + away.normalized() * 0.8
				if style == "side_part":
					dir += Vector3(signf(p.x - 0.02) * 0.9, 0.2, 0)
				if long and p.z < -0.02:
					# off the face: parted and swept to the side and back
					dir += Vector3(signf(p.x + 0.001) * 1.4, 0.1, 0.5)
				# lying along the head while it is on it
				dir = (dir - n * dir.dot(n)).normalized()
				if long and (p.y < 0.07 or p.z > 0.06) and not (p.z < 0.0 and absf(p.x) < 0.09):
					# off the head: hanging
					dir = (Vector3(0, -1, 0) + n * 0.15).normalized()
			p = p + dir * (ln / float(SEGS))
			# kept on the outside of the head while it lies on it
			if not curls:
				p = _keep_out(p)
				# and never down over the face: beside it
				if p.z < 0.005 and absf(p.x) < 0.088 and p.y < 0.16:
					p.x = signf(p.x + 0.0001) * 0.088
			pts.append(p)
			nrm.append(_head_normal(p))
		# the ribbon, flat against the head, narrowing to the tip
		var base: int = verts.size()
		for k in pts.size():
			var a: Vector3 = pts[k]
			var t2: float = float(k) / float(pts.size() - 1)
			var along: Vector3 = ((pts[mini(k + 1, pts.size() - 1)] as Vector3) - (pts[maxi(k - 1, 0)] as Vector3)).normalized()
			var nn: Vector3 = nrm[k]
			var across: Vector3 = along.cross(nn).normalized()
			var w: float = width * lerpf(1.0, 0.45, t2)
			for e in 2:
				var off: float = -0.5 if e == 0 else 0.5
				verts.append(a + across * w * off)
				norms.append(nn)
				tans.append_array(PackedFloat32Array([along.x, along.y, along.z, 1.0]))
				uvs.append(Vector2(0.0 if e == 0 else 1.0, t2))
				cols.append(c)
		for k in pts.size() - 1:
			var v0: int = base + k * 2
			idx.append_array(PackedInt32Array([v0, v0 + 2, v0 + 1, v0 + 1, v0 + 2, v0 + 3]))
	if verts.is_empty():
		return []
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays

## The head's outward direction at `p` (its frame): the skull's ellipsoid.
static func _head_normal(p: Vector3) -> Vector3:
	var q: Vector3 = p - Vector3(0, 0.125, 0.0)
	return Vector3(q.x / (0.08 * 0.08), q.y / (0.11 * 0.11), q.z / (0.10 * 0.10)).normalized()

## `p` kept just outside the skull, where hair lies on it.
static func _keep_out(p: Vector3) -> Vector3:
	var c := Vector3(0, 0.125, 0.0)
	var r := Vector3(0.081, 0.111, 0.101)
	var q: Vector3 = p - c
	var k: float = Vector3(q.x / r.x, q.y / r.y, q.z / r.z).length()
	if k < 1.0 and p.y > 0.05:
		return c + q / k
	return p

const SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D strands : filter_linear_mipmap, repeat_enable;
uniform float fade_to = 14.0;
varying float dist;
void vertex() {
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	vec4 t = texture(strands, vec2(UV.x, UV.y * 3.0));
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	// darker at the roots, under the rest of it; lighter strands among them
	ALBEDO = base * mix(0.55, 1.05, UV.y) * (0.8 + t.r * 0.4);
	ALPHA = t.a * (1.0 - smoothstep(fade_to - 4.0, fade_to, dist)) * (1.0 - UV.y * 0.35);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = 0.42;
	SPECULAR = 0.5;
	// the light running along the strands
	ANISOTROPY = 0.85;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
	BACKLIGHT = base * 0.25;
}
"""

static var _mat: ShaderMaterial = null

static func material() -> ShaderMaterial:
	if _mat != null:
		return _mat
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	# a few strands across each ribbon, of uneven weight
	var img := Image.create(32, 16, true, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var lanes: Array = []
	for k in 14:
		lanes.append([rng.randf_range(0.03, 0.97), rng.randf_range(0.025, 0.06), rng.randf_range(0.6, 1.0)])
	for y in 16:
		for x in 32:
			var u: float = (x + 0.5) / 32.0
			var a := 0.0
			var tone := 0.5
			for ln in lanes:
				var d: float = absf(u - float(ln[0])) / float(ln[1])
				if d < 1.0:
					a = maxf(a, 1.0 - d * d)
					tone = float(ln[2])
			img.set_pixel(x, y, Color(tone, tone, tone, a))
	img.generate_mipmaps()
	_mat.set_shader_parameter("strands", ImageTexture.create_from_image(img))
	_mat.set_shader_parameter("fade_to", FAR)
	return _mat
