class_name Airliner
extends Node3D
## The inside of a narrow-body airliner in the cruise, for a fight in its
## cabin: a single aisle between rows of three, a galley at each end, the
## cockpit door at the front. Built of boxes like the ship (`BoxKit`), with a
## plan of its floor for the men to find their way by (`DeckPlan`), and set
## down high in the sky over the middle of the chart, where all there is
## outside the windows is the cloud below and the wing.
##
## In its own frame: z along the fuselage, the nose at -z, x across, y up off
## the cabin floor.
##
## It is flying: the cabin is a space of its own in the field (`Obstacles`
## frames, as the ship's decks are), rocked about by the air -- a slow wallow,
## and every so often a jolt -- and everyone and everything in it carried
## with it (`frame_shift`). The cloud below streams past at its speed.

signal moved(xf: Transform3D)

var kit: BoxKit
var plan := DeckPlan.new()
var spots: Dictionary = {}
var _lights: Array = []
## Where it would be in still air, and where the air has put it.
var level := Transform3D.IDENTITY
var frame := Transform3D.IDENTITY
var _fid := -1
var _t := 0.0
var _fans: Array = []
## How rough the air is: 0 glass, 1 a bad night.
var rough := 0.6
## A jolt, decaying: [when it started, how hard].
var _jolt := Vector2(-100.0, 0.0)
var _cloud: MeshInstance3D = null
const RIDERS := ["walkers", "infantry", "grenades", "ragdolls", "pickups", "bullet_hole",
	"pools", "shells", "cases"]
const TAS := 230.0

const HALF_W := 2.6
const CEIL := 2.25
const REAR := 20.0
const FRONT := -22.0
const ROWS_FROM := -13.0
const ROWS_TO := 15.5
const PITCH := 0.84
const AISLE := 0.55

func build(where: Vector3, yaw := 0.0) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, yaw), where)
	kit = BoxKit.new()
	kit.xf = global_transform
	plan.set_frame(global_transform)
	kit.mats["cabin"] = MeshKit.panelled(Color(0.86, 0.85, 0.80), 0.7, 0.0, 1.0)
	kit.mats["bin"] = MeshKit.panelled(Color(0.78, 0.78, 0.74), 0.6, 0.0, 0.6)
	kit.mats["skin"] = MeshKit.panelled(Color(0.88, 0.89, 0.90), 0.4, 0.3, 3.0)
	_shell()
	_seats()
	_galleys()
	_outside()
	_lighting()
	kit.commit(self, "Cabin")
	plan.floor_rect(-AISLE, ROWS_FROM - 0.6, AISLE, ROWS_TO + 0.6, 0.0)
	plan.floor_rect(-HALF_W + 0.2, ROWS_TO + 0.5, HALF_W - 0.2, REAR - 0.3, 0.0)
	plan.floor_rect(-HALF_W + 0.2, -19.2, HALF_W - 0.2, ROWS_FROM - 0.5, 0.0)
	plan.floor_rect(-0.5, -19.7, 0.5, -19.1, 0.0)
	plan.floor_rect(-1.4, FRONT + 0.4, 1.4, -19.6, 0.0)
	plan.seal()
	level = global_transform
	frame = level
	_fid = Obstacles.make_frame(PackedInt32Array(kit.boxes), PackedInt32Array(kit.ramps), frame, 40.0)
	_cloud_deck()
	spots["rear"] = Vector3(0.0, 0.0, REAR - 1.2)
	spots["galley"] = Vector3(0.0, 0.0, -16.5)
	spots["cockpit"] = Vector3(0.0, 0.0, -20.8)

func spot(k: String) -> Vector3:
	return frame * (spots[k] as Vector3)

## A point on the cabin floor, in its frame.
func at(x: float, z: float) -> Vector3:
	return frame * Vector3(x, 0.0, z)

func _ready() -> void:
	# before the men aboard move, as the ship does
	process_physics_priority = -30
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

## The air's hold on it at `t`: roll and pitch in degrees, heave in metres.
func _air_at(t: float) -> Transform3D:
	var k: float = rough
	var j: float = t - _jolt.x
	var bump: float = _jolt.y * exp(-j * 2.2) * sin(j * 13.0) if j >= 0.0 else 0.0
	var roll: float = deg_to_rad((2.2 * sin(TAU * t / 14.0) + 0.6 * sin(TAU * t / 3.7 + 0.8)) * k
		+ bump * 1.5)
	var pitch: float = deg_to_rad((0.7 * sin(TAU * t / 11.0 + 1.9) + 0.3 * sin(TAU * t / 2.9)) * k
		+ bump * 0.6)
	var heave: float = (0.35 * sin(TAU * t / 8.0 + 0.4) + 0.08 * sin(TAU * t / 1.7)) * k + bump * 0.25
	return Transform3D(Basis.from_euler(Vector3(pitch, 0.0, roll)), Vector3(0.0, heave, 0.0))

## A jolt through the airframe, `hard` from 0 to about 2.
func jolt(hard: float) -> void:
	_jolt = Vector2(_t, hard)

func _physics_process(delta: float) -> void:
	for f: Node3D in _fans:
		f.rotation.z = fposmod(f.rotation.z + delta * 28.0, TAU)
	if _fid < 0:
		return
	if not global_transform.is_equal_approx(frame):
		# carried by the chart: where it is now
		level = global_transform * _air_at(_t).affine_inverse()
		frame = global_transform
	_t += delta
	# now and then the air does something it was not expected to
	if randf() < delta * 0.025 * rough:
		jolt(randf_range(0.6, 1.4))
	var riders: Array = _riders()
	var was: Transform3D = frame
	frame = level * _air_at(_t)
	frame.basis = frame.basis.orthonormalized()
	var xf: Transform3D = Obstacles.between(was, frame)
	global_transform = frame
	plan.set_frame(frame)
	Obstacles.set_frame(_fid, frame)
	for n in riders:
		if n.has_method("frame_shift"):
			n.frame_shift(xf)
		else:
			(n as Node3D).global_transform = xf * (n as Node3D).global_transform
	if is_instance_valid(_cloud):
		_cloud.global_transform = Transform3D(level.basis, level * Vector3(0.0, -260.0, 0.0))
		(_cloud.material_override as ShaderMaterial).set_shader_parameter("run", _t * TAS)
	moved.emit(xf)

func _riders() -> Array:
	var out: Array = []
	var inv: Transform3D = frame.affine_inverse()
	for g in RIDERS:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D and is_instance_valid(n) and not out.has(n):
				var l: Vector3 = inv * (n as Node3D).global_position
				if absf(l.x) < HALF_W + 0.5 and l.z > FRONT - 1.0 and l.z < REAR + 1.0 \
						and l.y > -1.0 and l.y < CEIL + 0.5:
					out.append(n)
	return out

## The top of the cloud a few hundred metres down, going by at the speed the
## aircraft is flying -- the one thing out of the windows that says it is.
func _cloud_deck() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float run = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec2 p = (lp.xz + vec2(0.0, run)) / 900.0;
	float c = n(p) * 0.55 + n(p * 2.3) * 0.3 + n(p * 5.1) * 0.15;
	float edge = 1.0 - smoothstep(4000.0, 9000.0, length(lp.xz));
	ALBEDO = vec3(0.10, 0.11, 0.14) * (0.6 + c);
	ALPHA = smoothstep(0.35, 0.75, c) * edge * 0.9;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	var pm := PlaneMesh.new()
	pm.size = Vector2(18000.0, 18000.0)
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	_cloud = MeshInstance3D.new()
	_cloud.mesh = pm
	_cloud.material_override = m
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloud.top_level = true
	add_child(_cloud)
	_cloud.global_transform = Transform3D(level.basis, level * Vector3(0.0, -260.0, 0.0))

func _shell() -> void:
	var k := kit
	k.solid("carpet", -HALF_W - 0.2, -0.4, FRONT - 0.5, HALF_W + 0.2, 0.0, REAR + 0.5)
	k.solid("cabin", -HALF_W - 0.2, CEIL, FRONT - 0.5, HALF_W + 0.2, CEIL + 0.3, REAR + 0.5)
	# the sides, a window to every row
	var wins: Array = []
	var z := ROWS_FROM
	while z < ROWS_TO:
		wins.append([z + 0.3, 0.32, 0.95, 1.4])
		z += PITCH
	for side in [-1.0, 1.0]:
		k.wall_z("cabin", side * (HALF_W + 0.1), FRONT - 0.5, REAR + 0.5, 0.0, CEIL, wins, 0.2)
		# the bins over the seats
		k.vis("bin", side * HALF_W - side * 0.75, 1.85, ROWS_FROM - 0.5, side * HALF_W, CEIL, ROWS_TO + 0.5)
	k.wall_x("cabin", REAR + 0.4, -HALF_W, HALF_W, 0.0, CEIL)
	k.wall_x("cabin", FRONT - 0.4, -HALF_W, HALF_W, 0.0, CEIL)

func _seats() -> void:
	var k := kit
	var row := 0
	var z := ROWS_FROM
	while z < ROWS_TO:
		for side in [-1.0, 1.0]:
			var x0: float = side * AISLE
			var x1: float = side * (HALF_W - 0.05)
			# cushion, then back: one box each across the row of three
			k.solid("seat", x0, 0.0, z, x1, 0.45, z + 0.5)
			k.solid("seat", x0, 0.45, z + 0.45, x1, 1.15, z + 0.6)
			# somebody in about two seats in three, keeping their heads down
			for s in 3:
				if (row * 7 + s * 3 + int(side + 1.0)) % 3 == 0:
					continue
				var sx: float = lerpf(x0, x1, (float(s) + 0.5) / 3.0)
				var tone: String = ["seat", "dark", "olive", "red"][(row + s) % 4]
				k.vis(tone, sx - 0.2, 0.45, z + 0.12, sx + 0.2, 0.95, z + 0.42)
				k.vis("plaster", sx - 0.09, 0.82, z + 0.15, sx + 0.09, 1.02, z + 0.33)
		row += 1
		z += PITCH

func _galleys() -> void:
	var k := kit
	# rear galley: carts and ovens along the back wall
	k.solid("steel", -HALF_W, 0.0, REAR - 0.1, HALF_W, 2.0, REAR + 0.35)
	k.solid("steel", -HALF_W, 0.0, REAR - 3.2, -HALF_W + 0.8, 1.05, REAR - 1.8)
	# front galley and the bulkhead to the cockpit, one door in it
	k.solid("steel", 1.2, 0.0, -18.8, HALF_W, 1.05, -17.0)
	k.wall_x("cabin", -19.4, -HALF_W, HALF_W, 0.0, CEIL, [[0.0, 0.9, 0.0, 2.0]], 0.2)
	# the cockpit: two seats, the panel, the glass
	for x in [-0.7, 0.7]:
		k.solid("dark", x - 0.3, 0.0, -21.3, x + 0.3, 1.1, -20.6)
	k.solid("dark", -1.4, 0.6, FRONT, 1.4, 1.2, -21.4)
	k.vis("screen", -1.2, 1.0, -21.45, 1.2, 1.18, -21.38)

## What is outside the windows: the skin and the wings.
func _outside() -> void:
	var k := kit
	for side in [-1.0, 1.0]:
		k.vis("skin", side * (HALF_W + 0.35), -1.0, -2.0, side * (HALF_W + 16.0), -0.75, 4.5)
		_fans.append(JetFactory._add_fan(self, Vector3(side * (HALF_W + 4.8), -1.85, -1.6), 0.95, 3.6, "up",
			kit.mats["skin"], MeshKit.mat(Color(0.05, 0.05, 0.06), 0.8, 0.1)))
	k.vis("skin", -0.2, CEIL + 0.3, REAR + 2.0, 0.2, CEIL + 6.0, REAR + 7.0)

func _lighting() -> void:
	for z in [REAR - 2.0, 8.0, 0.0, -8.0, -16.5]:
		var l := OmniLight3D.new()
		l.omni_range = 7.0
		l.light_energy = 0.9
		l.light_color = Color(1.0, 0.94, 0.82)
		l.shadow_enabled = false
		add_child(l)
		l.position = Vector3(0.0, CEIL - 0.2, z)
		_lights.append(l)

func lights(on: bool) -> void:
	for l in _lights:
		if is_instance_valid(l):
			(l as OmniLight3D).light_color = Color(1.0, 0.94, 0.82) if on else Color(0.9, 0.1, 0.08)

func _exit_tree() -> void:
	if _fid >= 0:
		Obstacles.drop_frame(_fid)
		_fid = -1
	if kit != null:
		kit.free_all()
