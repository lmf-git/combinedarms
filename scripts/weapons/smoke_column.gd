class_name SmokeColumn
extends Node3D
## Black smoke going up off something burning: a car, a tank, an aeroplane in a
## field, a ship. It climbs, spreads and leans off down the wind, thick while
## the fire has something to burn and thinning after, and it can be seen from
## across the map -- which the puffs that used to sit on a wreck could not.
##
## It stands in the world, upright, over whatever it is following: a wreck on
## its side still smokes upwards, and what has gone up stays up once the wreck
## has been taken away.

## At once, the whole world over. Past this the one with least left to give
## stops for the new one.
const MOST := 22
## Smaller than this on every screen (pixels), it is not drawn.
const FAR_PX := 3.0

static var all: Array = []
## Meshes and particle materials by size: [mesh, column, belch].
static var _made := {}

## How big a fire it is off: about 1 for a car, 1.7 a tank, 4 a tanker.
var size := 1.0
var secs := 120.0
var belch := true

var _on: WeakRef = null
var _off := Vector3.ZERO
var _p: GPUParticles3D
var _b: GPUParticles3D
var _age := 0.0
var _out := false
var _look := 0.0
var _life := 14.0

## One off `at`, for `for_s` seconds, or off `on` (`at` then in its frame) for
## as long as that is there. `belch_first`: the ball of it that goes up with
## the bang, before the column.
static func rise(world: Node, at: Vector3, how_big: float, for_s: float, on: Node3D = null,
		belch_first := true) -> SmokeColumn:
	if world == null or not world.is_inside_tree() or DisplayServer.get_name() == "headless" and not testing:
		return null
	all = all.filter(func(c: Variant) -> bool: return is_instance_valid(c))
	var up: Array = all.filter(func(c: SmokeColumn) -> bool: return not c._out)
	if up.size() >= MOST:
		var least: SmokeColumn = up[0]
		for c: SmokeColumn in up:
			if c._worth() < least._worth():
				least = c
		if least._worth() > how_big * for_s * _near(on.global_position if on != null else at, how_big):
			return null
		least.stop()
	var s := SmokeColumn.new()
	s.size = clampf(how_big, 0.3, 9.0)
	s.secs = for_s
	s.belch = belch_first
	if on != null:
		s._on = weakref(on)
		s._off = at
	world.add_child(s)
	s.global_position = on.global_transform * at if on != null and on.is_inside_tree() else at
	all.append(s)
	return s

## Where something came down: nothing if it was still well up in the air, and
## not for long if it went into the sea.
static func crash(world: Node, at: Vector3, how_big: float, for_s: float) -> SmokeColumn:
	var g: float = Sim.height_at(at.x, at.z)
	var sea: float = Sim.sea_at(at.x, at.z)
	if at.y - maxf(g, sea) > 30.0:
		return null
	var wet: bool = sea > g + 0.5
	return rise(world, Vector3(at.x, maxf(g, sea) + 0.5, at.z), how_big, minf(for_s, 25.0) if wet else for_s)

## Those left standing where something has been and gone: a new match starts
## with a clear sky. (One following a wreck goes when the wreck does.)
static func clear() -> void:
	for c in all:
		if is_instance_valid(c) and (c as SmokeColumn)._on == null:
			(c as SmokeColumn).queue_free()

## A test counts them with nothing to draw them on.
static var testing := false

func _worth() -> float:
	return size * maxf(secs - _age, 0.0) * _near(global_position, size)

## One across the map gives way to one in the next field: by how big it is on
## whichever screen it is biggest on.
static func _near(p: Vector3, how_big: float) -> float:
	return clampf(Effects.px(p, 25.0 * how_big) / 200.0, 0.03, 1.0)

func _ready() -> void:
	name = "SmokeColumn"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var k: float = snappedf(size, 0.25) if size > 0.5 else 0.6
	_life = 12.0 + 3.0 * sqrt(k)
	if not _made.has(k):
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 11.0 * pow(k, 0.95)
		q.material = _paint()
		_made[k] = [q, _way(k, false), _way(k, true)]
	var got: Array = _made[k]
	_p = _puffs(got[0], got[1], int(84.0 + 10.0 * k), _life)
	_p.emitting = true
	if belch:
		_b = _puffs(got[0], got[2], int(26.0 + 8.0 * k), _life)
		_b.one_shot = true
		_b.explosiveness = 0.75
		_b.emitting = true

func _puffs(q: QuadMesh, pm: ParticleProcessMaterial, n: int, life: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.draw_pass_1 = q
	p.process_material = pm
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r: float = 60.0 + 45.0 * size
	p.visibility_aabb = AABB(Vector3(-r, -10.0, -r), Vector3(r * 2.0, r * 2.0, r * 2.0))
	add_child(p)
	return p

static var _mat: StandardMaterial3D = null

static func _paint() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mat.billboard_keep_scale = true
		_mat.albedo_texture = Effects.puff_texture()
		_mat.vertex_color_use_as_albedo = true
		_mat.disable_receive_shadows = true
		_mat.render_priority = 6      # over the sea; see Boom._ready
	return _mat

static func _way(k: float, bang: bool) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	var v: float = 5.2 * pow(k, 0.4)
	pm.direction = Vector3.UP
	pm.spread = 24.0 if bang else 9.0
	pm.initial_velocity_min = v * (0.9 if bang else 0.85)
	pm.initial_velocity_max = v * (2.0 if bang else 1.2)
	pm.damping_min = v * 0.03
	pm.damping_max = v * (0.14 if bang else 0.05)
	# up, and off down the wind
	pm.gravity = Vector3(0.30, 0.10, 0.13)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.6 * k
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -20.0
	pm.angular_velocity_max = 20.0
	pm.scale_min = 0.7
	pm.scale_max = 1.25
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.20))
	c.add_point(Vector2(0.2, 0.55))
	c.add_point(Vector2(1.0, 1.0))
	var ct := CurveTexture.new()
	ct.curve = c
	pm.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(0.09, 0.065, 0.055, 0.0))
	g.set_color(1, Color(0.20, 0.20, 0.21, 0.0))
	g.add_point(0.03, Color(0.045, 0.04, 0.04, 0.92))
	g.add_point(0.55, Color(0.09, 0.09, 0.095, 0.62))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	return pm

## No more of it: what is up drifts off, and then it is gone.
func stop() -> void:
	if _out:
		return
	_out = true
	_p.emitting = false
	get_tree().create_timer(_life + 0.5, false).timeout.connect(queue_free)

func _exit_tree() -> void:
	all.erase(self)

func _process(delta: float) -> void:
	_age += delta
	if _on != null:
		var o: Node3D = _on.get_ref() as Node3D
		if o == null or not o.is_inside_tree() or o.is_queued_for_deletion():
			_on = null
			stop()
		else:
			global_position = o.global_transform * _off
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.4
	visible = Effects.px(global_position + Vector3.UP * 20.0, 25.0 * size) >= FAR_PX
	if _out:
		return
	if _age >= secs:
		stop()
		return
	# hard for the first half of it, then thinner and thinner
	_p.amount_ratio = clampf(1.0 - (_age / secs - 0.5) * 1.1, 0.45, 1.0)
