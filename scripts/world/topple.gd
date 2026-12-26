class_name Topple
extends Node3D
## Something tall and thin coming down: a mast, a tower, a lamp on a pole. It goes
## over its own foot, slowly and then not, away from whatever knocked it, and
## lies where it lands with what it landed on under it.
##
## They went the way a house does, straight to a heap of rubble where they had
## stood: a mast a hundred and twenty metres high was there and then was not.
##
## Every machine works its own out, and comes to the same: which way it goes is
## from where the blast was, and nothing in it is left to chance but the dust.

## How it is drawn, how tall it is and half how thick.
var _mesh: Mesh = null
var _up := 10.0
var _half := 1.0
var _axis := Vector3.RIGHT
var _ang := 0.02
var _w := 0.0
var _stand := Transform3D.IDENTITY
var _down := false
var _box := -1

## A thing drawn as `mesh` at `xf` (in the world), `height` tall, gone over away
## from `from`.
static func over(sc: Scenery, mesh: Mesh, xf: Transform3D, height: float, half: float, from: Vector3) -> Topple:
	var t := Topple.new()
	t._mesh = mesh
	t._up = height
	t._half = half
	var way := Vector3(xf.origin.x - from.x, 0.0, xf.origin.z - from.z)
	# (something let go of right at its foot: any way, but the same one for everybody)
	way = way.normalized() if way.length() > 0.5 else Vector3(1, 0, 0).rotated(Vector3.UP, fposmod(xf.origin.x * 0.7 + xf.origin.z * 0.3, TAU))
	t._axis = Vector3.UP.cross(way).normalized()
	t._stand = xf
	sc.add_child(t)
	return t

## How hard it is set going, against how fast it would fall by itself: what
## brings one down pushes it, and from a standstill a mast a hundred and twenty
## metres high took a quarter of a minute to make up its mind.
const PUSH := 0.15

func _ready() -> void:
	name = "Topple"
	_w = PUSH * sqrt(1.5 * 9.8 / _up)
	add_to_group("rubble")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mi := MeshKit.mi(_mesh, "Fallen")
	add_child(mi)
	global_transform = _stand
	var world := get_tree().current_scene
	Effects.dust(world, _stand.origin + Vector3(0, 1.0, 0), 3.0)
	Sfx.play_at(world, "impact_hard", _stand.origin + Vector3(0, 2.0, 0), 4.0, 0.5, 900.0)

## Where along it `k` (0 its foot, 1 its top) is now.
func _along(k: float) -> Vector3:
	return _stand.origin + Vector3.UP.rotated(_axis, _ang) * _up * k

func _physics_process(delta: float) -> void:
	if _down:
		return
	# a pole on its end: what turns it is its own weight, and it goes the slower
	# the taller it is
	_w += 1.5 * 9.8 / _up * sin(_ang) * delta
	var was: float = _ang
	_ang = minf(_ang + _w * delta, PI * 0.6)
	global_transform = Transform3D(Basis(_axis, _ang) * _stand.basis, _stand.origin)
	if _ang < 0.35:
		return
	# until its top end is on something, or something is under the rest of it
	for k: float in [1.0, 0.8, 0.6, 0.4]:
		var p: Vector3 = _along(k)
		var on: float = maxf(Sim.height_at(p.x, p.z), Sim.sea_at(p.x, p.z))
		if p.y - _half * 0.5 <= on:
			_ang = was
			_land()
			return
		var id: int = Obstacles.blocks(p, minf(_half, 0.6))
		if id >= 0 and not _through.has(id):
			# what is lower goes under it, and it goes on; not for ever
			_through[id] = true
			var world := get_tree().current_scene
			Effects.dust(world, p, 3.0)
			if Scenery.current != null and is_instance_valid(Scenery.current):
				Scenery.current.batter(p, 3.0, 0.7)
			_w *= 0.72
			if _through.size() > 3:
				_land()
				return

var _through: Dictionary = {}

## Down: what was under it is crushed, and it stays there.
func _land() -> void:
	_down = true
	global_transform = Transform3D(Basis(_axis, _ang) * _stand.basis, _stand.origin)
	var world := get_tree().current_scene
	var a: Vector3 = _along(0.0)
	var b: Vector3 = _along(1.0)
	var n: int = clampi(roundi(_up / 9.0), 2, 14)
	var paint: Material = StreetCars.debris_material(_mesh)
	for i in n:
		var p: Vector3 = _along((float(i) + 0.5) / float(n))
		p.y = maxf(p.y, Sim.height_at(p.x, p.z) + 0.3)
		Effects.dust(world, p, clampf(_up * 0.05, 1.2, 4.5))
		TownSet.crush(p, _half + 0.4, Vector3(_axis.z, 0.0, -_axis.x) * 4.0)
		TownSet.chips(world, p, Vector3.UP, paint, 2, 0.15, 0.5)
	Sfx.play_at(world, "thump", (a + b) * 0.5, 6.0, clampf(30.0 / _up, 0.4, 1.1), 1800.0)
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye != null:
		var near: float = Geometry3D.get_closest_point_to_segment(eye.global_position, a, b).distance_to(eye.global_position)
		var hard: float = clampf(_up / 60.0, 0.2, 1.0) * (1.0 - near / 90.0)
		var man: Variant = world.get("walker")
		if hard > 0.0 and is_instance_valid(man) and man is Walker:
			(man as Walker).shaken(hard * 0.35)
		elif hard > 0.0 and world.get("cam") is ChaseCamera:
			(world.get("cam") as ChaseCamera).shake(hard)
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "explosion"
	for who: Variant in Effects.on_foot(get_tree()) + get_tree().get_nodes_in_group("vehicles"):
		if not is_instance_valid(who) or not (who is Node3D) or not (who as Node).has_method("take_hit"):
			continue
		if (who as Node).has_method("is_alive") and not who.is_alive():
			continue
		var at: Vector3 = (who as Node3D).global_position + Vector3(0, 0.9, 0)
		if Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at) < _half + 0.9:
			who.take_hit((140.0 if who is Tank and not (who as Tank).is_civil() else 1000.0), null)
	KillFeed.cause = was_cause
	# and it is something to climb over
	var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
	if flat.length() < 2.0:
		return
	var mid: Vector3 = (a + b) * 0.5
	var low: float = minf(Sim.height_at(a.x, a.z), Sim.height_at(b.x, b.z))
	_box = Obstacles.add_box(Vector3(mid.x, low - 0.3, mid.z), flat.length() * 0.5,
		clampf(_half * 1.6, 0.5, 5.0) + 0.3, _half, atan2(-flat.z, flat.x))

## Taken away again, with the rest of what the fighting left (`Scenery.mend`).
func clear_now() -> void:
	queue_free()

func _exit_tree() -> void:
	if _box >= 0:
		Obstacles.remove(_box)
		_box = -1
