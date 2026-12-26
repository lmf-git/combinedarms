extends Node3D
## The chest and the head as things with mass, in the physics world.
##
## The pose says where they ought to be; this is where they get to. Two rigid
## bodies, the chest pinned to the pelvis at the waist and the head to the chest
## at the neck, each turned toward the pose by a drive with a limited stiffness.
## So a beam at head height pushes his head back and the neck takes the chest
## with it, something swung into his shoulder turns him, and all of it springs
## back. What comes out is only an angle for each joint, laid over the pose by
## `Pilot`: the bones stay together whatever the solver does.
##
## It is for what meets him and nothing else. What his own legs do to him is in
## the pose already (`BodyWeight`), so both bodies are carried along whole with
## the waist; rocked by it here as well, he swayed twice over at every step.
##
## With the clock all but stopped the engine's solver is no use: a tick is then a
## hundredth of itself, a millimetre out of place over that is metres a second,
## and at some kilometres from the middle of the map a coordinate goes by half a
## millimetre at a time. So the two angles go on by themselves meanwhile
## (`_by_hand`), and the bodies are put where they have got to when it is over.
##
## Looks only. Nothing here moves the man, and nobody else needs to be told of
## it: each machine works it out for the figures it draws. A few at once (`MAX`),
## the nearest to the eye, as their owners ask for it (`Pilot.in_physical`).

const MAX := 8
static var live := 0

## On a layer of their own: they meet the world's boxes and the fallen (4) and
## anything loose that looks for them here, and never each other.
const LAYER := 1 << 5
const MEETS := 4

const CHEST_MASS := 30.0
const HEAD_MASS := 6.0
## The waist's drive and the neck's: a second squared, and a second. Standing
## loose, and braced with a weapon up at the eye.
const WAIST_K := 85.0
const WAIST_C := 13.0
const NECK_K := 210.0
const NECK_C := 20.0
## Further than this and it is stuck in something, not bumped by it.
const STUCK := 1.15

## The chest's and the head's turn away from the pose, in the world.
var chest_off := Quaternion.IDENTITY
var head_off := Quaternion.IDENTITY
## How firmly he is holding himself, 0 loose to 1 on the sights.
var brace := 0.0

var chest: RigidBody3D
var head: RigidBody3D
var _waist: AnimatableBody3D
var _pins: Array = []
## The pose to be driven to, in the figure's own frame: waist point, chest
## basis, neck point, head basis. Set by `Pilot` as it finishes each pose.
var _p_waist := Vector3.ZERO
var _p_chest := Basis.IDENTITY
var _p_neck := Vector3.ZERO
var _p_head := Basis.IDENTITY
var _has_pose := false
var _built := false
## Last tick's, in the world.
var _w_chest := Quaternion.IDENTITY
var _w_head := Quaternion.IDENTITY
var _w_waist := Vector3.ZERO
var _w_vel := Vector3.ZERO
## The clock is all but stopped; and the two angles meanwhile, each a turn about
## an axis, and how fast they are changing.
var _slowed := false
var _hand := [Vector3.ZERO, Vector3.ZERO]
var _hand_v := [Vector3.ZERO, Vector3.ZERO]
var _ghost := 0.0
var _size := 1.0

func _init() -> void:
	name = "BodyRig"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _enter_tree() -> void:
	live += 1

func _exit_tree() -> void:
	live -= 1

func pose(waist: Vector3, chest_b: Basis, neck: Vector3, head_b: Basis) -> void:
	_p_waist = waist
	_p_chest = chest_b.orthonormalized()
	_p_neck = neck
	_p_head = head_b.orthonormalized()
	_has_pose = true

func _limb(nm: String, mass: float, inertia: float, shapes: Array) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.name = nm
	b.mass = mass
	b.inertia = Vector3.ONE * inertia
	b.gravity_scale = 0.0
	b.can_sleep = false
	b.collision_layer = LAYER
	b.collision_mask = MEETS
	b.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	b.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	b.linear_damp = 0.0
	b.angular_damp = 0.0
	var m := PhysicsMaterial.new()
	m.friction = 0.25
	m.bounce = 0.0
	b.physics_material_override = m
	for s in shapes:
		var cs := CollisionShape3D.new()
		cs.shape = s[0]
		cs.transform = s[1]
		b.add_child(cs)
	add_child(b)
	return b

const CHEST_UP := 0.30           # waist to the middle of the chest
const NECK_UP := 0.56            # waist to the neck
const HEAD_UP := 0.14            # neck to the middle of the head

func _build(at: Transform3D) -> void:
	_built = true
	_size = at.basis.get_scale().y
	_waist = AnimatableBody3D.new()
	_waist.sync_to_physics = false
	_waist.collision_layer = 0
	_waist.collision_mask = 0
	add_child(_waist)
	# the chest, and across the shoulders
	var trunk := CapsuleShape3D.new()
	trunk.radius = 0.13 * _size
	trunk.height = 0.42 * _size
	var across := CapsuleShape3D.new()
	across.radius = 0.085 * _size
	across.height = 0.58 * _size
	chest = _limb("Chest", CHEST_MASS, 1.1, [[trunk, Transform3D.IDENTITY],
		[across, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.14 * _size, 0.0))]])
	var skull := SphereShape3D.new()
	skull.radius = 0.135 * _size
	head = _limb("Head", HEAD_MASS, 0.10, [[skull, Transform3D.IDENTITY]])
	head.add_collision_exception_with(chest)
	_place(at)
	for j in [[_waist, chest, _waist.global_position], [chest, head,
			chest.global_transform * Vector3(0.0, (NECK_UP - CHEST_UP) * _size, 0.0)]]:
		var pin := PinJoint3D.new()
		add_child(pin)
		pin.global_position = j[2]
		pin.node_a = pin.get_path_to(j[0])
		pin.node_b = pin.get_path_to(j[1])
		_pins.append(pin)

## Everything exactly where the pose has it, going at `v`.
func _place(at: Transform3D, v := Vector3.ZERO) -> void:
	var bas: Basis = at.basis.orthonormalized()
	var cb: Basis = bas * _p_chest
	var hb: Basis = bas * _p_head
	_w_waist = at * _p_waist
	_waist.global_transform = Transform3D(Basis.IDENTITY, _w_waist)
	chest.global_transform = Transform3D(cb, _w_waist + cb.y * CHEST_UP * _size)
	head.global_transform = Transform3D(hb, _w_waist + (cb.y * NECK_UP + hb.y * HEAD_UP) * _size)
	for b in [chest, head]:
		(b as RigidBody3D).linear_velocity = v
		(b as RigidBody3D).angular_velocity = Vector3.ZERO
	_w_chest = cb.get_rotation_quaternion()
	_w_head = hb.get_rotation_quaternion()
	_w_vel = v
	chest_off = Quaternion.IDENTITY
	head_off = Quaternion.IDENTITY

func _physics_process(delta: float) -> void:
	var fig := get_parent() as Node3D
	if fig == null or not _has_pose or delta <= 0.0:
		return
	var at: Transform3D = fig.global_transform
	if not _built:
		_build(at)
		return
	var bas: Quaternion = at.basis.orthonormalized().get_rotation_quaternion()
	var waist: Vector3 = at * _p_waist
	var cq: Quaternion = (bas * _p_chest.get_rotation_quaternion()).normalized()
	var hq: Quaternion = (bas * _p_head.get_rotation_quaternion()).normalized()
	if delta * float(Engine.physics_ticks_per_second) < 0.5:
		_by_hand(delta, waist, cq, hq)
		return
	if _slowed:
		_back(waist, cq, hq)
		return
	# How far the step just taken left them from the pose it was driving at.
	var c_now: Quaternion = chest.global_basis.get_rotation_quaternion()
	var h_now: Quaternion = head.global_basis.get_rotation_quaternion()
	chest_off = (c_now * _w_chest.inverse()).normalized()
	head_off = (h_now * _w_head.inverse()).normalized()
	var v: Vector3 = (waist - _w_waist) / delta
	# picked up and put somewhere else (the chart moving, a spawn, a door):
	# not a blow
	if waist.distance_to(_w_waist) > 0.6 or not chest.global_position.is_finite():
		_place(at, Vector3.ZERO)
		return
	# jammed inside something: let go of the world until he is out of it
	if _ghost > 0.0:
		_ghost -= delta
		if _ghost <= 0.0:
			_meet(MEETS)
	elif _angle(chest_off) > STUCK or _angle(head_off) > STUCK + 0.35 \
			or chest.global_position.distance_to(waist) > 0.75:
		_ghost = 0.5
		_meet(0)
		_place(at, v)
		return
	var stiff: float = lerpf(1.0, 2.2, brace)
	# carried along with him, whatever he does
	chest.linear_velocity += v - _w_vel
	head.linear_velocity += v - _w_vel
	# (about the joint, not about its own middle: the arm it hangs on counts)
	var arm: float = CHEST_UP * _size
	var i_c: float = 1.1 + CHEST_MASS * arm * arm + HEAD_MASS * pow(NECK_UP * _size, 2.0)
	var i_h: float = 0.10 + HEAD_MASS * pow(HEAD_UP * _size, 2.0)
	_drive(chest, c_now, cq, _spin(_w_chest, cq, delta), i_c, WAIST_K * stiff, WAIST_C * sqrt(stiff))
	_drive(head, h_now, hq, _spin(_w_head, hq, delta), i_h, NECK_K * stiff, NECK_C * sqrt(stiff))
	_waist.global_position = waist
	_w_waist = waist
	_w_vel = v
	_w_chest = cq
	_w_head = hq

## The two angles let go back to nothing by themselves, on whatever is left of the
## clock, with the bodies standing still.
func _by_hand(delta: float, waist: Vector3, cq: Quaternion, hq: Quaternion) -> void:
	if not _slowed:
		_slowed = true
		_hand = [_turn(chest_off), _turn(head_off)]
		_hand_v = [chest.angular_velocity.limit_length(6.0), head.angular_velocity.limit_length(6.0)]
		chest.freeze = true
		head.freeze = true
	for i in 2:
		var v: Vector3 = _hand_v[i]
		v -= ((_hand[i] as Vector3) * [WAIST_K, NECK_K][i] + v * [WAIST_C, NECK_C][i]) * delta
		_hand_v[i] = v
		_hand[i] = (_hand[i] as Vector3) + v * delta
	chest_off = _of_turn(_hand[0])
	head_off = _of_turn(_hand[1])
	_waist.global_position = waist
	_w_waist = waist
	_w_vel = Vector3.ZERO
	_w_chest = cq
	_w_head = hq

## The clock going again: both put where those have got to, and let go.
func _back(waist: Vector3, cq: Quaternion, hq: Quaternion) -> void:
	_slowed = false
	var cb := Basis(chest_off * cq)
	var hb := Basis(head_off * hq)
	_waist.global_position = waist
	chest.global_transform = Transform3D(cb, waist + cb.y * CHEST_UP * _size)
	head.global_transform = Transform3D(hb, waist + (cb.y * NECK_UP + hb.y * HEAD_UP) * _size)
	for i in 2:
		var b: RigidBody3D = [chest, head][i]
		b.freeze = false
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = _hand_v[i]
	_w_waist = waist
	_w_vel = Vector3.ZERO
	_w_chest = cq
	_w_head = hq

func _meet(mask: int) -> void:
	chest.collision_mask = mask
	head.collision_mask = mask
	chest.collision_layer = LAYER if mask != 0 else 0
	head.collision_layer = LAYER if mask != 0 else 0

static func _drive(b: RigidBody3D, now: Quaternion, want: Quaternion, spin: Vector3, inertia: float,
		k: float, c: float) -> void:
	b.apply_torque((_turn(want * now.inverse()) * k + (spin - b.angular_velocity) * c) * inertia)

## A turn as an axis times its angle, the short way round.
static func _turn(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var a: float = 2.0 * acos(clampf(q.w, -1.0, 1.0))
	return q.get_axis() * a if a > 1e-5 else Vector3.ZERO

static func _of_turn(v: Vector3) -> Quaternion:
	var a: float = v.length()
	return Quaternion(v / a, a) if a > 1e-5 else Quaternion.IDENTITY

## A turn, but no further than `most`: as far as a back or a neck goes, eased
## up to rather than stopped at.
static func no_more(q: Quaternion, most: float) -> Quaternion:
	var v: Vector3 = _turn(q)
	var a: float = v.length()
	if a < most * 0.5:
		return q
	return Quaternion(v / a, most * 0.5 + most * 0.5 * tanh((a - most * 0.5) / (most * 0.5)))

static func _angle(q: Quaternion) -> float:
	return 2.0 * acos(clampf(absf(q.w), 0.0, 1.0))

static func _spin(was: Quaternion, now: Quaternion, delta: float) -> Vector3:
	return (_turn(now * was.inverse()) / delta).limit_length(14.0)
