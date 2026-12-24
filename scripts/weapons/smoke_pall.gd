class_name SmokePall
extends Node3D
## The smoke out of a can somebody has thrown, or out of a vehicle's dischargers: it
## pours for a few seconds from where it lies, rolls out along the ground as far as
## the walls round it let it, hangs, and thins. While it hangs nobody sees through
## it, whichever side he is on (`SmokeScreen.blocks`), and whoever is standing in it
## sees nothing else (`SmokeScreen.thick_at`).
##
## Drawn as the dust of a building coming down is (`CollapseDust`): one drawing of
## soft puffs, each of them worked out on the card from when it came out and which
## way it went. In a room they are sent only as far as its walls.

## A can somebody has thrown: how long it pours, how long it is all there and how
## long it takes to go; how far it spreads with nothing in the way, and how high; the
## puffs in it, and how big they are.
const CAN := {"pour": 3.5, "hang": 16.0, "thin": 6.0, "reach": 4.6, "high": 3.2, "puffs": 30,
	"big": 1.0}
const SPAN := 3.5 + 16.0 + 6.0
## One of a vehicle's (`TankSmoke`), which is a burst: more of it, and all at once.
const SCREEN := {"pour": 0.8, "hang": 15.0, "thin": 8.0, "reach": 6.4, "high": 4.8, "puffs": 32,
	"big": 1.4}
## How fast one that burst overhead comes down on what is under it.
const SINK := 0.35
## The ways out from the can it feels for a wall.
const WAYS := 10
## What a puff thrown at a speed of one comes to in the end (`CollapseDust`).
const CARRY := 1.11
## At most this many hanging anywhere: past it the oldest goes. (A harness that fires on
## two dozen tanks at once asks for more.)
static var most := 48

static var live: Array[SmokePall] = []

var _how: Dictionary = CAN
var _aloft := false
var _t := 0.0
var _next := 0.0
## For the lines of sight: how it stands in `SmokeScreen.clouds`, and what it comes
## to when it is all there.
var _cloud: Array = [Vector3.ZERO, 0.0, PackedVector3Array(), PackedFloat32Array()]
var _at := PackedVector3Array()
var _wide := PackedFloat32Array()
var _drawn: MultiMeshInstance3D = null

static func pour(world: Node, at: Vector3, how := CAN, aloft := false) -> SmokePall:
	var p := SmokePall.new()
	p._how = how
	p._aloft = aloft
	world.add_child(p)
	p.global_position = at
	p._spread()
	return p

func _enter_tree() -> void:
	live.append(self)
	if live.size() > most:
		live[0].queue_free()
		live.remove_at(0)

func _exit_tree() -> void:
	live.erase(self)
	SmokeScreen.clouds.erase(_cloud)

static func _paint(how: Dictionary, aloft: bool) -> ShaderMaterial:
	var what: String = "smoke pall" if how == CAN else ("smoke aloft" if aloft else "smoke screen")
	return MeshKit.once(StringName(what), func() -> Resource:
		CollapseDust._setup()
		var m: ShaderMaterial = CollapseDust._mat.duplicate()
		m.set_shader_parameter("tint", Color(0.80, 0.80, 0.79))
		m.set_shader_parameter("wind", CollapseDust.WIND * 0.03)
		m.set_shader_parameter("rise", -SINK if aloft else 0.03)
		m.set_shader_parameter("pour", how["pour"])
		m.set_shader_parameter("near", 2.2)
		m.set_shader_parameter("touch", 1.2)
		return m)

## Out over the floor from the can, as far as there is room.
func _spread() -> void:
	var reach: float = _how["reach"]
	var high: float = _how["high"]
	var from: Vector3 = global_position + Vector3(0.0, 0.6, 0.0)
	var roof: float = Obstacles.segment(from, from + Vector3(0.0, high, 0.0)) * high
	var room: PackedFloat32Array = []
	for k in WAYS:
		var a: float = TAU * float(k) / float(WAYS)
		var out := Vector3(cos(a), 0.0, sin(a))
		room.append(Obstacles.segment(from, from + out * reach) * reach)
	_at = PackedVector3Array([from + Vector3(0.0, minf(roof, high) * 0.25, 0.0)])
	_wide = PackedFloat32Array([reach * 0.45])
	for k in WAYS:
		var a: float = TAU * float(k) / float(WAYS)
		_at.append(from + Vector3(cos(a), 0.12, sin(a)) * room[k] * 0.55)
		_wide.append(maxf(room[k] * 0.48, 0.3))
	_cloud[0] = from
	SmokeScreen.clouds.append(_cloud)
	if DisplayServer.get_name() != "headless":
		_draw(room, roof)

func _draw(room: PackedFloat32Array, roof: float) -> void:
	var reach: float = _how["reach"]
	var high: float = _how["high"]
	var puffs: int = _how["puffs"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var paint: ShaderMaterial = _paint(_how, _aloft)
	mm.mesh = CollapseDust._mesh
	mm.instance_count = puffs
	# It takes the sun's light whatever stands between (`CollapseDust`), so in the
	# shade of a building it is made darker here, once: it does not go anywhere.
	var lit := 1.0
	var sun: Variant = get_tree().current_scene.get("_sun")
	if is_instance_valid(sun):
		var top: Vector3 = global_position + Vector3(0.0, high, 0.0)
		if Obstacles.segment(top, top + (sun as Node3D).global_basis.z * 300.0) < 1.0:
			lit = 0.36
	for i in puffs:
		# all round, and evenly over what there is of the floor
		var way: float = float(i) * 0.618034 * TAU
		var open: float = room[posmod(roundi(way / TAU * float(WAYS)), WAYS)]
		var size: float = randf_range(1.5, 2.3) * float(_how["big"]) * clampf(open / reach, 0.35, 1.0)
		var far: float = maxf(open - size * 0.6, 0.0) * sqrt((float(i) + 0.5) / float(puffs))
		var up: float = clampf(minf(roof, high) - size * 0.7, 0.0, high) * randf() * (1.0 - far / reach * 0.6)
		var to := Vector3(cos(way) * far, up, sin(way) * far) / CARRY
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size),
			global_position + Vector3(0.0, 0.5, 0.0)))
		mm.set_instance_color(i, Color(randf_range(0.86, 1.0) * lit, 0.0, 0.0, float(i) / float(puffs)))
		mm.set_instance_custom_data(i, Color(to.x, to.y, to.z, randf()))
	_drawn = MultiMeshInstance3D.new()
	_drawn.top_level = true
	_drawn.multimesh = mm
	_drawn.material_override = paint
	_drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drawn.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var half := Vector3(reach + 4.0, high + (SINK * _span() if _aloft else 3.0), reach + 4.0)
	_drawn.custom_aabb = AABB(global_position - half, half * 2.0)
	_drawn.set_instance_shader_parameter("span", _span())
	add_child(_drawn)

func _span() -> float:
	return float(_how["pour"]) + float(_how["hang"]) + float(_how["thin"])

func _process(delta: float) -> void:
	_t += delta
	if _drawn != null:
		_drawn.set_instance_shader_parameter("age", _t)
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.1
	var full: float = _how["pour"]
	var there: float = clampf(_t / full, 0.0, 1.0) \
		* (1.0 - smoothstep(full + float(_how["hang"]), _span(), _t))
	var down := Vector3(0.0, SINK * _t if _aloft else 0.0, 0.0)
	_cloud[0] = global_position + Vector3(0.0, 0.6, 0.0) - down
	var at := PackedVector3Array()
	var wide := PackedFloat32Array()
	var far := 0.0
	for k in _at.size():
		var p: Vector3 = _at[0].lerp(_at[k], sqrt(there)) - down
		at.append(p)
		wide.append(_wide[k] * there)
		far = maxf(far, p.distance_to(_cloud[0]) + _wide[k] * there)
	_cloud[1] = far
	_cloud[2] = at
	_cloud[3] = wide
	if _drawn != null:
		_drawn.set_instance_shader_parameter("lamps", StreetLamps.on_cloud(global_position, _how["reach"]))
	if _t >= _span():
		Effects.over(self)
		set_process(false)
