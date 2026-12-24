class_name PoliceOfficer
extends Node3D
## A policeman out of his car on foot (`PoliceEscape`): to the driver's door of
## the car he has stopped, a hand on the handle, and the driver out of it --
## or, if it gets away, back to his own car and in.
##
## A man in the "infantry" group as far as a round is concerned
## (`bullet_hit`, `take_hit`): he can be shot, and he falls.

signal died(who: PoliceOfficer)

const SUIT := Color(0.10, 0.13, 0.24)
const CAP := Color(0.06, 0.07, 0.12)
const RUN := 4.6
const WALK := 1.6
## How long a hand on the door handle takes to have the driver out.
const DRAG_T := 1.4

enum { OUT, TO_DOOR, AT_DOOR, BACK }

var state := OUT
var car: Tank             # his own
var target: Tank          # the one he is after
var seat := 0             # his seat in his own: 0 the driver
var side := 1             # the police are their own side
var team := 1
var alive := true
var health := 100.0
var body: Pilot
var yaw := 0.0
var at_door_t := 0.0
## His hand's been on the handle long enough: the driver comes out.
var dragged := false
var _out_t := 0.0
var _last_head := false
var _last_low := false
var _last_amount := 0.0

func _ready() -> void:
	body = Pilot.new()
	body.build(SUIT, CAP, Color(0.85, 0.75, 0.2))
	add_child(body)
	body.equip(Firearm.spec("pistol"))
	add_to_group("infantry")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	rotation.y = yaw

func is_alive() -> bool:
	return alive

func hit_radius() -> float:
	return 0.9

func bullet_hit(from: Vector3, to: Vector3) -> Vector2:
	var r: Vector2 = body.bullet_hit(from, to) if is_instance_valid(body) \
		else Firearm.body_hit(global_position, false, from, to)
	if r.x > 0.0:
		_last_head = r.x > 2.0
		_last_low = r.x < 0.9
	return r

func take_hit(amount: float, from: Node = null) -> void:
	if not alive:
		return
	_last_amount = amount
	health -= amount
	if health <= 0.0:
		_die(from)

func _die(killer: Node) -> void:
	alive = false
	remove_from_group("infantry")
	var from_dir := Vector3.ZERO
	if is_instance_valid(killer) and killer is Node3D:
		from_dir = (global_position - (killer as Node3D).global_position).normalized()
	if is_instance_valid(body):
		body.leaving = true
	Ragdoll.fall(get_parent(), global_transform, Vector3.ZERO, SUIT, CAP, _last_amount,
		_last_head, _last_low, from_dir, 16.0, body, true)
	died.emit(self)
	queue_free()

## The driver's door of `t`, from outside: by its front seat, a little off the
## side of it.
static func door_of(t: Tank) -> Vector3:
	var b: AABB = t.bounds
	var lp := Vector3(b.position.x - 0.55, 0.0, b.get_center().z - b.size.z * 0.08)
	var p: Vector3 = t.global_transform * lp
	p.y = Sim.height_at(p.x, p.z)
	return p

## The door, or first the corner of the car to get round to its side: from
## behind it he walked into its boot and stood there.
func _round_to_door() -> Vector3:
	var b: AABB = target.bounds
	var inv: Transform3D = target.global_transform.affine_inverse()
	var lp: Vector3 = inv * global_position
	if lp.x < b.position.x - 0.3:
		return door_of(target)
	# the nearer corner on the driver's side, a pace out from it
	var z: float = b.end.z + 0.8 if lp.z > b.get_center().z else b.position.z - 0.8
	var c: Vector3 = target.global_transform * Vector3(b.position.x - 0.8, 0.0, z)
	if _flat(c - global_position).length() < 0.4:
		return door_of(target)
	return c

## Where his own seat's door is, to get back in by.
func _own_door() -> Vector3:
	var b: AABB = car.bounds
	var x: float = b.position.x - 0.55 if seat == 0 else b.end.x + 0.55
	var p: Vector3 = car.global_transform * Vector3(x, 0.0, b.get_center().z - b.size.z * 0.08)
	p.y = Sim.height_at(p.x, p.z)
	return p

func _physics_process(delta: float) -> void:
	if not alive:
		return
	_out_t += delta
	var goal: Vector3 = global_position
	var pace := 0.0
	match state:
		OUT:
			# a moment to get out and round the door
			if _out_t > 0.6:
				state = TO_DOOR
		TO_DOOR:
			if not is_instance_valid(target) or not target.alive or target.linear_velocity.length() > 4.0:
				state = BACK
			else:
				goal = _round_to_door()
				pace = RUN
				if _flat(door_of(target) - global_position).length() < 0.35:
					state = AT_DOOR
					at_door_t = 0.0
		AT_DOOR:
			if not is_instance_valid(target) or target.linear_velocity.length() > 2.0:
				# it got away from under his hand
				body.in_action = ""
				state = BACK if not is_instance_valid(target) or target.linear_velocity.length() > 4.0 else TO_DOOR
			else:
				goal = door_of(target)
				# hold to the door as the car rocks
				global_position = global_position.lerp(goal, clampf(delta * 8.0, 0.0, 1.0))
				at_door_t += delta
				# the hand on the handle, and pulling
				var handle: Vector3 = target.global_transform * Vector3(target.bounds.position.x,
					target.bounds.position.y + target.bounds.size.y * 0.55,
					target.bounds.get_center().z - target.bounds.size.z * 0.02)
				body.in_action = "grab"
				body.in_point = handle
				body.in_action_t = clampf(at_door_t / DRAG_T, 0.0, 0.95)
				_face(handle - global_position, delta)
				if at_door_t >= DRAG_T:
					dragged = true
		BACK:
			body.in_action = ""
			if not is_instance_valid(car) or not car.alive:
				pace = 0.0
			else:
				goal = _own_door()
				pace = RUN
				if _flat(goal - global_position).length() < 0.5:
					# in, and gone from the road
					car.set_meta("officers_out", int(car.get_meta("officers_out", 1)) - 1)
					queue_free()
					return
	var move := Vector3.ZERO
	if pace > 0.0:
		var to: Vector3 = _flat(goal - global_position)
		if to.length() > 0.05:
			var step: float = minf(pace * delta, to.length())
			move = to.normalized() * step
			var next: Vector3 = global_position + move
			# round a car rather than through it
			# -- only a step further into it: one that has rolled onto him he
			# walks out of, where he stood stuck inside it
			for v in [target, car]:
				if not is_instance_valid(v):
					continue
				var dn: float = (v as Tank).hull_distance(next + Vector3(0, 0.8, 0))
				var d0: float = (v as Tank).hull_distance(global_position + Vector3(0, 0.8, 0))
				if dn < 0.35 and dn < d0:
					var away: Vector3 = _flat(next - (v as Tank).global_position).normalized()
					var tangent := Vector3(-away.z, 0.0, away.x)
					if tangent.dot(to) < 0.0:
						tangent = -tangent
					move = tangent * step
					next = global_position + move
			global_position = next
			_face(to, delta)
	global_position.y = Sim.height_at(global_position.x, global_position.z)
	rotation.y = yaw
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var v: Vector3 = move / maxf(delta, 0.001)
	body.in_move = Vector2(v.dot(right), v.dot(fwd))
	body.in_pitch = 0.0
	body.in_ready = 0.0 if state != AT_DOOR else 0.3
	body.animate(delta)

func _face(dir: Vector3, delta: float) -> void:
	var d: Vector3 = _flat(dir)
	if d.length() < 0.01:
		return
	yaw = lerp_angle(yaw, atan2(-d.x, -d.z), clampf(delta * 10.0, 0.0, 1.0))

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
