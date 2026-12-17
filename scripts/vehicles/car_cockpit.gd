class_name CarCockpit
extends Node3D
## The driver's end of a car that is driven: a steering wheel that turns with
## the front wheels, a gear lever that goes through an H, and where his hands
## are on them -- at ten to two, the inside one going over to the lever when
## the gearbox changes (`hand_targets`). His arms are drawn to them by the
## seat's rig (`CarArms`), which also takes them off the wheel to a weapon.
##
## The street car's mesh bakes its wheel in, which cannot turn; a car built to
## be driven leaves it out (`StreetCars.car(..., false)`) and this puts one in.

## The wheel's turn at full lock, either way: a little over a third of a turn,
## so the hands stay on it at ten to two however hard it is turned. It was the
## road wheels' angle times fourteen -- a turn and a quarter to full lock,
## covered in the third of a second the front wheels take, so the wheel and
## the hands on it whipped round instead of being turned.
const FULL_LOCK := 1.9
const HANDS := 9.0                # how quickly the wheel follows, per second
const RING_R := 0.18
const SHIFT_T := 0.55             # hand over, lever across, hand back

var tank: Tank
var _steer: Node3D                # turned about its own z, which faces the driver
var _tilt: Basis
var _lever: Node3D
var _lever_tilt := Vector2.ZERO   # fore-aft, across
## Where his hands are this frame (the car's frame): [outboard, inboard].
var _grips: Array = [Vector3.ZERO, Vector3.ZERO]
var _drv := -1.0                  # which side the driver sits: -1 left
var _gear_seen := 0
var _shift := SHIFT_T
var _from_tilt := Vector2.ZERO
var _ang := 0.0                   # the wheel's turn as drawn
## How far the inside hand has gone over to the lever, 0 to 1.
var _reach_k := 0.0

static func make(tk: Tank, at: Array, drv: float, shift: Vector3, _sxw: float, _shirt: Color,
		_skin: Color) -> CarCockpit:
	var c := CarCockpit.new()
	c.name = "Cockpit"
	c.tank = tk
	c._drv = drv
	var wc: Vector3 = at[0]
	var wn: Vector3 = at[1]
	var lever_at: Vector3 = at[3]
	c._steer = Node3D.new()
	c._steer.position = wc + shift
	c._tilt = Basis(Vector3.RIGHT, -atan2(wn.y, wn.z))
	c._steer.basis = c._tilt
	c.add_child(c._steer)
	var st := MeshKit.begin()
	st.set_color(Color(0.05, 0.05, 0.05))
	StreetCars._ring(st, Vector3.ZERO, RING_R, Vector3.BACK)
	# a boss in the middle, so it reads as turning when the spoke is hidden
	MeshKit.box(st, Vector3(0.09, 0.09, 0.05), Vector3.ZERO)
	MeshKit.box(st, Vector3(0.03, RING_R - 0.02, 0.02), Vector3(0, -(RING_R - 0.02) * 0.5, 0))
	c._steer.add_child(MeshKit.mi(MeshKit.finish(st, StreetCars.cabin_material()), "Wheel"))
	# the lever: a stick and a knob, pivoted at the console
	c._lever = Node3D.new()
	c._lever.position = lever_at + shift
	c.add_child(c._lever)
	var ls := MeshKit.begin()
	ls.set_color(Color(0.10, 0.10, 0.10))
	MeshKit.box(ls, Vector3(0.10, 0.03, 0.12), Vector3(0, 0.0, 0))
	ls.set_color(Color(0.55, 0.55, 0.56))
	MeshKit.box(ls, Vector3(0.016, 0.20, 0.016), Vector3(0, 0.10, 0))
	ls.set_color(Color(0.06, 0.06, 0.06))
	MeshKit.box(ls, Vector3(0.05, 0.05, 0.05), Vector3(0, 0.21, 0))
	c._lever.add_child(MeshKit.mi(MeshKit.finish(ls, StreetCars.cabin_material()), "Lever"))
	for n in c.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c._lever_tilt = _gate(0)
	c._from_tilt = c._lever_tilt
	return c

## Where the lever stands in each gear: an H, first up on the left, reverse
## down on the right. (fore-aft, across) in radians.
static func _gate(g: int) -> Vector2:
	if g < 0:
		return Vector2(0.28, 0.30)
	return Vector2(-0.28 if g % 2 == 0 else 0.28, (float(int(g / 2.0)) - 1.0) * 0.30)

## Each frame: the wheel to where the front wheels are (`lock`, -1 to 1 of
## full lock), the lever and the hands.
func update(delta: float, lock: float) -> void:
	_ang = lerpf(_ang, clampf(lock, -1.0, 1.0) * FULL_LOCK, 1.0 - exp(-HANDS * delta))
	var ang: float = _ang
	_steer.basis = _tilt * Basis(Vector3.BACK, ang)
	if tank.gear != _gear_seen:
		_gear_seen = tank.gear
		_shift = 0.0
		_from_tilt = _lever_tilt
	_shift = minf(_shift + delta, SHIFT_T)
	# hand over (0-0.15), lever across (0.15-0.40), hand back
	var reach: float = clampf(_shift / 0.15, 0.0, 1.0) if _shift < 0.40 \
		else clampf(1.0 - (_shift - 0.40) / 0.15, 0.0, 1.0)
	var move: float = smoothstep(0.15, 0.40, _shift)
	_reach_k = reach
	_lever_tilt = _from_tilt.lerp(_gate(_gear_seen), move)
	_lever.basis = Basis(Vector3.RIGHT, _lever_tilt.x) * Basis(Vector3.BACK, -_lever_tilt.y)
	var hold: float = ang
	var knob: Vector3 = _lever.transform * Vector3(0, 0.21, 0)
	for i in 2:
		var outer: bool = i == 0
		var s: float = _drv if outer else -_drv
		# ten to two: the outboard hand on the side the driver sits
		var a0: float = PI - deg_to_rad(30.0) if s < 0.0 else deg_to_rad(30.0)
		var on_rim := Vector3(cos(a0 + hold), sin(a0 + hold), 0.0) * RING_R
		var grip: Vector3 = _steer.transform * on_rim
		if not outer:
			grip = grip.lerp(knob + Vector3(0, 0.03, 0), reach)
		_grips[i] = grip

## His hands, [left, right], in the car's frame: on the wheel and the lever.
func hand_targets() -> Array:
	return [_grips[0], _grips[1]] if _drv < 0.0 else [_grips[1], _grips[0]]

## What each hand is holding, in the same order as `hand_targets` and the
## car's frame: [the axis of what it closes round, its radius, which way the
## palm faces]. On the wheel, round the rim; on the lever, over the knob.
func grip_frames() -> Array:
	var c: Vector3 = _steer.position
	var nrm: Vector3 = _steer.basis.z.normalized()
	var out: Array = []
	for i in 2:
		var g: Vector3 = _grips[i]
		var radial: Vector3 = (g - c).normalized()
		var rim: Array = [nrm.cross(radial).normalized(), 0.014, (-nrm * 0.8 - radial * 0.6).normalized()]
		if i == 1 and _reach_k > 0.5:
			var up: Vector3 = _lever.basis.y.normalized()
			out.append([_lever.basis.x.normalized(), 0.022, -up])
		else:
			out.append(rim)
	return [out[0], out[1]] if _drv < 0.0 else [out[1], out[0]]
