class_name PopTarget
extends Node3D
## A plywood man on a hinge, for a training course: raised, he stands facing
## the way he is put down; a round through him and he goes over backwards.
## Painted a hostile -- a man with a rifle -- or a civilian, who is not to be
## shot, and is counted against you when he is.

signal downed(t: PopTarget)

var civilian := false
var team := 1
var up := false
## How far over he is: 0 standing, 1 flat.
var _lay := 1.0
var _card: Node3D
const W := 0.55
const H := 1.75

func _ready() -> void:
	add_to_group("hittable")
	add_to_group("range_target")
	add_to_group("no_lock")
	_card = Node3D.new()
	add_child(_card)
	var col: Color = Color(0.25, 0.42, 0.70) if civilian else Color(0.48, 0.30, 0.18)
	var face := MeshKit.mat(Color(0.82, 0.70, 0.55), 0.9, 0.0)
	var body := MeshKit.mat(col, 0.9, 0.0)
	_part(Vector3(W, H - 0.34, 0.03), Vector3(0, (H - 0.34) * 0.5, 0), body)
	_part(Vector3(0.24, 0.30, 0.03), Vector3(0, H - 0.17, 0), face)
	if not civilian:
		# the rifle across him, which is what makes him one
		_part(Vector3(0.75, 0.07, 0.035), Vector3(0.05, H * 0.6, 0.02), MeshKit.mat(Color(0.1, 0.1, 0.1), 0.6, 0.3))
	else:
		# hands up, empty
		_part(Vector3(0.08, 0.45, 0.03), Vector3(-0.32, H - 0.15, 0), body)
		_part(Vector3(0.08, 0.45, 0.03), Vector3(0.32, H - 0.15, 0), body)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 0.12, 0.35)
	base.mesh = bm
	base.material_override = MeshKit.mat(Color(0.3, 0.3, 0.3), 0.8, 0.4)
	base.position = Vector3(0, 0.06, 0)
	add_child(base)
	_pose()

func _part(size: Vector3, at: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = at + Vector3(0, 0.12, 0)
	_card.add_child(mi)

func raise() -> void:
	if up:
		return
	up = true

func lower() -> void:
	up = false

func is_alive() -> bool:
	return up and _lay < 0.3

func hit_radius() -> float:
	return 1.3

## A round from `a` to `b`: through the board, standing, is a hit.
func bullet_hit(a: Vector3, b: Vector3) -> Vector2:
	var inv := global_transform.affine_inverse()
	var la: Vector3 = inv * a
	var lb: Vector3 = inv * b
	if (la.z > 0.0) == (lb.z > 0.0) or absf(lb.z - la.z) < 1e-6:
		return Vector2.ZERO
	var t: float = la.z / (la.z - lb.z)
	var q: Vector3 = la.lerp(lb, t)
	if absf(q.x) > W * 0.5 + (0.15 if not civilian else 0.0) or q.y < 0.12 or q.y > H + 0.12:
		return Vector2.ZERO
	return Vector2(2.0 if q.y > H - 0.2 else 1.0, t)

func take_hit(_amount: float, _from: Node = null) -> void:
	if not up:
		return
	up = false
	downed.emit(self)

func _process(delta: float) -> void:
	var want: float = 0.0 if up else 1.0
	if absf(_lay - want) > 0.001:
		_lay = move_toward(_lay, want, delta * (2.5 if up else 5.0))
		_pose()

func _pose() -> void:
	if _card != null:
		_card.rotation.x = -_lay * PI * 0.5
