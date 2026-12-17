class_name StreetLamps
extends Node3D
## The street lamps of one batch (`Scenery._detail_batch`, "Lamps_..."), lit
## after dark, and shot out.
##
## The posts are one MultiMesh; this hangs under it, in its frame, so where it
## is carried with the floating origin the lamps go with it. Each lantern has
## a glowing pane under it, and a pool of light painted on the street, each a
## MultiMesh of its own that brightens as the light goes; the few lanterns
## nearest the eye in the whole city carry a real light (`BUDGET`), a spot
## straight down that lights the pavement in sodium orange.
##
## A round through a lantern puts it out: glass and sparks, the pane gone,
## and no light from it again (`shot`, from `Tracer`). Lamps in buildings
## (`Furnish.light`) are shot out the same way.

## 0 by day, 1 at night: set by `Weather` with the sky.
static var night := 0.0
static var all: Array = []

## Where the lantern sits on a post, in the post's frame (`SceneryMeshes.lamp_mesh`).
const LANTERN := Vector3(0, 5.19, -0.95)
const LANTERN_R := 0.36
## How many real lights the whole city carries at once, for the lanterns
## nearest the eye, whichever batches they are in. Further off a lantern's
## light is a pool painted on the street (`_pools`): no light at all, a quad
## a lamp, one draw for the batch, seen from the air and through the pod.
const BUDGET := 18
const REAL_R := 75.0
const CELL := 16.0
const LIGHT_COLOUR := Color(1.0, 0.72, 0.40)
## How far off a lit street still shows, in metres.
const SEEN_TO := 4000.0

var _xf: Array = []                 # each post's transform, in this frame
var _pos: PackedVector3Array        # each lantern, in this frame
var _cells: Dictionary = {}         # Vector2i -> PackedInt32Array
var _broken: Dictionary = {}
var _glow: MultiMeshInstance3D
var _pools: MultiMeshInstance3D
var _lights: Array = []
var _aabb := AABB()

static var _glow_mat: StandardMaterial3D = null
static var _pool_mat: ShaderMaterial = null
static var _t := 0.0
static var _frame := -1

const POOL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
global uniform float city_night;
uniform vec3 colour = vec3(1.0, 0.62, 0.28);
varying float far_k;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// the real light takes over near the eye
	far_k = smoothstep(REAL_IN, REAL_OUT, length(w - CAMERA_POSITION_WORLD));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(clamp(1.0 - r, 0.0, 1.0), 1.8);
	ALBEDO = colour * a * 0.55 * city_night * far_k * COLOR.r;
}
"""

func setup(xforms: Array) -> void:
	name = "StreetLamps"
	_xf = xforms
	_pos = PackedVector3Array()
	for i in xforms.size():
		var p: Vector3 = (xforms[i] as Transform3D) * LANTERN
		_pos.append(p)
		var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		var arr: PackedInt32Array = _cells.get(key, PackedInt32Array())
		arr.append(i)
		_cells[key] = arr
		_aabb = AABB(p, Vector3.ZERO) if i == 0 else _aabb.expand(p)
	if _glow_mat == null:
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.albedo_color = Color(0.9, 0.85, 0.7)
		_glow_mat.emission_enabled = true
		_glow_mat.emission = LIGHT_COLOUR
		_glow_mat.emission_energy_multiplier = 0.0
		var sh := Shader.new()
		sh.code = POOL_SHADER.replace("REAL_IN", "%.1f" % (REAL_R * 0.6)).replace("REAL_OUT", "%.1f" % REAL_R)
		_pool_mat = ShaderMaterial.new()
		_pool_mat.shader = sh
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.03, 0.52)
	bm.material = _glow_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = xforms.size()
	var pm := PlaneMesh.new()
	pm.size = Vector2(15.0, 15.0)
	pm.material = _pool_mat
	var mp := MultiMesh.new()
	mp.transform_format = MultiMesh.TRANSFORM_3D
	mp.use_colors = true
	mp.mesh = pm
	mp.instance_count = xforms.size()
	for i in xforms.size():
		var xf: Transform3D = xforms[i]
		mm.set_instance_transform(i, Transform3D(xf.basis, _pos[i]))
		var foot: Vector3 = xf * Vector3(0, 0, -0.95)
		foot.y = xf.origin.y + 0.12
		mp.set_instance_transform(i, Transform3D(Basis(), Vector3(_pos[i].x, foot.y, _pos[i].z)))
		mp.set_instance_color(i, Color.WHITE)
	_glow = _instances(mm)
	_pools = _instances(mp)

func _instances(mm: MultiMesh) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SEEN_TO
	add_child(mi)
	return mi

func _enter_tree() -> void:
	all.append(self)

func _exit_tree() -> void:
	all.erase(self)

func _process(delta: float) -> void:
	# one of them does it for all of them, once a frame
	var f := Engine.get_process_frames()
	if f == _frame:
		return
	_frame = f
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	_allot(get_viewport().get_camera_3d())

## The city's few real lights handed to the lanterns nearest the eye.
static func _allot(eye: Camera3D) -> void:
	if _glow_mat != null:
		_glow_mat.emission_energy_multiplier = 7.0 * night
	var near: Array = []
	if night > 0.05 and eye != null:
		for s in all:
			if is_instance_valid(s):
				(s as StreetLamps)._near(eye.global_position, near)
		near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var want: Dictionary = {}
	for k in mini(BUDGET, near.size()):
		var sl: StreetLamps = near[k][1]
		if not want.has(sl):
			want[sl] = []
		(want[sl] as Array).append(int(near[k][2]))
	for s in all:
		if is_instance_valid(s):
			(s as StreetLamps)._light(want.get(s, []))
	# and the lamps in buildings: lit only in those the eye is in or by
	if eye != null:
		Furnish.lamps_near(eye.global_position)

func _near(eye: Vector3, into: Array) -> void:
	var here: Vector3 = global_transform.affine_inverse() * eye
	if not _aabb.grow(REAL_R).has_point(here):
		return
	var c := Vector2i(floori(here.x / CELL), floori(here.z / CELL))
	var n: int = ceili(REAL_R / CELL)
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var arr: Variant = _cells.get(c + Vector2i(dx, dz))
			if arr == null:
				continue
			for i in (arr as PackedInt32Array):
				var d: float = _pos[i].distance_squared_to(here)
				if d < REAL_R * REAL_R and not _broken.has(i):
					into.append([d, self, i])

func _light(which: Array) -> void:
	while _lights.size() < which.size():
		var l := SpotLight3D.new()
		l.light_color = LIGHT_COLOUR
		l.spot_range = 15.0
		l.spot_angle = 64.0
		l.spot_attenuation = 0.9
		l.shadow_enabled = false
		l.light_specular = 0.3
		add_child(l)
		_lights.append(l)
	for k in _lights.size():
		var l: SpotLight3D = _lights[k]
		if k >= which.size():
			l.visible = false
			continue
		var i: int = which[k]
		l.visible = true
		l.light_energy = 5.0 * night
		l.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), _pos[i] - Vector3(0, 0.05, 0))

## A round from `from` to `to` (world): the lanterns it went through, out.
func _shot_here(from: Vector3, to: Vector3) -> bool:
	var inv: Transform3D = global_transform.affine_inverse()
	var a: Vector3 = inv * from
	var b: Vector3 = inv * to
	if not _aabb.grow(LANTERN_R + 1.0).intersects(AABB(a, Vector3.ZERO).expand(b)):
		return false
	var hit := false
	var lo := Vector2i(floori(minf(a.x, b.x) / CELL) - 1, floori(minf(a.z, b.z) / CELL) - 1)
	var hi := Vector2i(floori(maxf(a.x, b.x) / CELL) + 1, floori(maxf(a.z, b.z) / CELL) + 1)
	if (hi.x - lo.x) * (hi.y - lo.y) > 64:
		return false
	for cz in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var arr: Variant = _cells.get(Vector2i(cx, cz))
			if arr == null:
				continue
			for i in (arr as PackedInt32Array):
				if _broken.has(i):
					continue
				var q: Vector3 = Geometry3D.get_closest_point_to_segment(_pos[i], a, b)
				if q.distance_to(_pos[i]) < LANTERN_R:
					_break(i)
					hit = true
	return hit

func _break(i: int) -> void:
	_broken[i] = true
	DamageSync.push(["l", String(get_parent().name), i])
	_glow.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), _pos[i]))
	_pools.multimesh.set_instance_color(i, Color.BLACK)
	smash_fx(get_tree().current_scene, global_transform * _pos[i])
	_t = 0.0

## Lantern `i` shot out on another machine (`DamageSync`).
func break_remote(i: int) -> void:
	if i >= 0 and i < _pos.size() and not _broken.has(i):
		_break(i)

## Glass and sparks where a light has been shot out.
static func smash_fx(world: Node, at: Vector3) -> void:
	if world == null:
		return
	Effects.bullet_impact(world, at, true, Vector3.DOWN, Vector3.DOWN)
	Effects.muzzle_flash(world, at, Vector3.DOWN, 0.35)
	Sfx.play_at(world, "glass", at, -4.0, randf_range(1.1, 1.4), 120.0)

## A round has flown `from` `to` (world): any street lamp or light in a
## building it went through is shot out. Returns whether one was.
static func shot(from: Vector3, to: Vector3) -> bool:
	var hit := false
	for s in all:
		if is_instance_valid(s) and (s as StreetLamps)._shot_here(from, to):
			hit = true
	if Furnish.lamp_cells.is_empty():
		return hit
	var c0 := Vector2i(floori(minf(from.x, to.x) / Furnish.LAMP_CELL), floori(minf(from.z, to.z) / Furnish.LAMP_CELL))
	var c1 := Vector2i(floori(maxf(from.x, to.x) / Furnish.LAMP_CELL), floori(maxf(from.z, to.z) / Furnish.LAMP_CELL))
	if (c1.x - c0.x + 1) * (c1.y - c0.y + 1) > 36:
		return hit
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var arr: Variant = Furnish.lamp_cells.get(Vector2i(cx, cz))
			if arr == null:
				continue
			for f in (arr as Array):
				if not is_instance_valid(f) or (f as Node3D).has_meta("out"):
					continue
				var p: Vector3 = (f as Node3D).global_position
				if Geometry3D.get_closest_point_to_segment(p, from, to).distance_to(p) < 0.4:
					Furnish.lamp_out(f)
					hit = true
	return hit
