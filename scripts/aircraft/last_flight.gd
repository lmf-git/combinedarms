class_name LastFlight
extends RefCounted
## How an aircraft goes once nobody alive is flying it, and what becomes of its engines
## when it has been shot to pieces: drawn by lot as it happens, and never the same twice.
##
## It was one way for all of them. The stick went a little forward and a little to the
## right, the throttles stayed where they had been, and every one of them corkscrewed into
## the ground on full power. A dead man's weight goes somewhere, and not always there: he
## falls onto the stick or back off it, his hand takes the throttles with it or leaves
## them, a round has been through the fuel or it has not. And as the thing pitches about
## he slides, so whatever he was holding it to does not last either.

## What the engines are doing with nobody to tell them: as they were left; wherever his
## hand took the levers; dropping out and lighting again; the same, and going out; out.
enum { KEPT, SET, SURGING, FAILING, OUT }

## Nobody has flown it for this long and it is still up: the fuel is not going to last.
const LONG := 45.0

var ac: Aircraft
## How it turns over once it is in pieces, radians a second about each of the world's axes,
## and how much of the air it meets that way against one going end over end.
var spin := Vector3.ZERO
var drag := 1.0

var _t := 0.0
var _engines: int = KEPT
var _lever := 0.0                # the power they have been left asking for
var _next := 0.0                 # until something else becomes of them
var _cough := 0.0                # and until the next time they drop out

var _stick := Vector3.ZERO       # where his weight has the controls: pitch, roll, yaw
var _over := 1.0                 # how fast they go there
var _slide := 0.0                # until he slides off somewhere else
var _shake := 0.0                # how far they are knocked about meanwhile
var _beat := Vector3.ONE

var _bits := 0                   # pieces that have still to come off
var _bit_t := 0.0
var _turning := 1.0              # what is left of the rotors' and propellers' run

func _init(who: Aircraft) -> void:
	ac = who
	_lever = who.throttle

# ------------------------------------------------------- nobody at the controls

## Everybody who could fly it is dead.
func lose_hands() -> void:
	_t = 0.0
	if ac.emp_dead:
		# the engines are out and nothing answers the stick, whoever leans on it
		ac.assist = false
		_go(OUT, 0.0, INF)
		_slide = INF
		return
	# The flight computers do what he leans on as they would have done what he asked for,
	# if they are still in one piece themselves. Without them it departs.
	ac.assist = randf() < 0.55
	if ac.on_ground and ac.linear_velocity.length() < 12.0:
		# (nothing gets up and flies away by itself)
		_go(KEPT if randf() < 0.6 else FAILING, ac.throttle, randf_range(2.0, 8.0))
	else:
		_draw_lot()
	_lie()

## One tick of that: the levers and the stick, for whatever flies it (`_forces`).
func fly(delta: float) -> void:
	_t += delta
	ac.wheel_brake = false
	if _t > LONG and _engines < FAILING:
		_go(FAILING, _lever, randf_range(2.0, 9.0))
	_run_engines(delta)
	ac.throttle = _lever
	_slide -= delta
	if _slide <= 0.0:
		_lie()
	var k: float = _over * delta
	ac.in_pitch = move_toward(ac.in_pitch, _held(0), k)
	ac.in_roll = move_toward(ac.in_roll, _held(1), k)
	ac.in_yaw = move_toward(ac.in_yaw, _held(2), k)

func _held(i: int) -> float:
	return clampf(_stick[i] + sin(_t * _beat[i] + float(i) * 1.7) * _shake, -1.0, 1.0)

## Where he has ended up lying. The longer it goes on the likelier it is forward: sooner
## or later the nose goes down, and everything loose goes with it.
func _lie() -> void:
	var late: float = clampf(_t / LONG, 0.0, 1.0)
	var side: float = 1.0 if randf() < 0.5 else -1.0
	var r: float = randf()
	if r < 0.32 + late * 0.6:
		# forward, onto it
		_stick = Vector3(-randf_range(0.10, 0.90), randf_range(-0.35, 0.35), randf_range(-0.2, 0.2))
	elif r < 0.58:
		# over to one side, with an arm hanging on it
		_stick = Vector3(randf_range(-0.25, 0.25), side * randf_range(0.2, 1.0), randf_range(-0.5, 0.5))
	elif r < 0.82:
		# back in his seat, and his hand has not let go
		_stick = Vector3(randf_range(0.10, 0.70), randf_range(-0.40, 0.40), randf_range(-0.2, 0.2))
	else:
		# clear of it altogether: it flies itself for a while, a hair out of trim
		_stick = Vector3(randf_range(-0.05, 0.02), side * randf_range(0.0, 0.05), 0.0)
	if ac is Helicopter and randf() < 0.5:
		# a boot jammed on a pedal
		_stick.z = side * randf_range(0.5, 1.0)
	_over = randf_range(0.25, 2.6)
	_slide = randf_range(1.8, 9.0)
	_shake = randf_range(0.0, 0.16)
	_beat = Vector3(randf_range(0.8, 4.0), randf_range(0.8, 4.0), randf_range(0.5, 2.5))
	for c: Dictionary in ac.crew:
		if not bool(c["alive"]):
			FlightDeck.slump(c["node"] as Node3D, _stick)

# --------------------------------------------------------------- the engines

func _go(how: int, lever: float, for_secs: float) -> void:
	_engines = how
	_lever = lever
	_next = for_secs
	_cough = 0.0

## What has become of them, this time.
func _draw_lot() -> void:
	var r: float = randf()
	if r < 0.36:
		_go(KEPT, ac.throttle, randf_range(6.0, 40.0))
	elif r < 0.68:
		# his hand went with him: to the stops, shut, or anywhere between
		_go(SET, 1.0 if randf() < 0.4 else randf_range(0.0, 0.9), randf_range(6.0, 40.0))
	elif r < 0.85:
		_go(SURGING, ac.throttle, randf_range(3.0, 14.0))
	else:
		_go(FAILING, ac.throttle, randf_range(0.5, 6.0))

func _run_engines(delta: float) -> void:
	if _engines != OUT and ac.fuel <= 0.0:
		_go(OUT, 0.0, INF)
	_next -= delta
	if _next <= 0.0:
		if _engines == FAILING:
			_bang()
			_go(OUT, 0.0, INF)
		else:
			_draw_lot()
	if _engines == SURGING or _engines == FAILING:
		_cough -= delta
		if _cough <= 0.0:
			_cough = randf_range(0.12, 1.3)
			# out, and lit again, on as much as it cares to give
			_lever = randf_range(0.0, 1.0 if _engines == SURGING else 0.5)
			if randf() < 0.55:
				_bang()

## A surge: the air goes out through the front of it, the fire goes out of the back, and
## what it was pushing with goes from under it all at once.
func _bang() -> void:
	ac.power *= randf_range(0.1, 0.6)
	var world: Node = ac.get_tree().current_scene
	var out: Transform3D = ac.tail_pipe()
	if Effects.seen(out.origin, 4.0):
		Effects.muzzle_flash(world, out.origin, out.basis.z, randf_range(1.6, 3.4), ac)
		Sfx.play_at(world, "thump", out.origin, -3.0, randf_range(0.55, 0.85), 2500.0)
	# (one side of it before the other)
	ac.angular_velocity += ac.global_basis * Vector3(randf_range(-0.06, 0.06),
		randf_range(-0.16, 0.16), randf_range(-0.10, 0.10))

# ----------------------------------------------------------------- in pieces

## Shot to pieces. That is the end of the engines too, as a rule: at once, or coughing for
## a second or two. Now and then one burns on by itself, or runs away on whatever is left
## in the pipes, and drives the wreck about the sky until it is done.
func break_up() -> void:
	_t = 0.0
	_bits = randi_range(1, 3)
	_bit_t = randf_range(0.25, 2.2)
	spin = _turn_over()
	ac.angular_velocity = spin
	var r: float = randf()
	if ac.ghost:
		# (its owner says what they are doing, if it has one: see `NetLink.net_state`)
		_go(OUT, 0.0, INF)
		ac.throttle = 0.0
		ac.power = 0.0
	elif r < 0.60 or ac.power < 0.08:
		_go(OUT, 0.0, INF)
	elif r < 0.82:
		_go(FAILING, ac.power, randf_range(0.6, 3.0))
	elif r < 0.94:
		_go(KEPT, ac.power, randf_range(0.8, 4.5))
	else:
		_go(SET, 1.0, randf_range(0.6, 2.2))
	if _engines == OUT:
		ac.power *= 0.3
	ac.put_out()

## One tick of the way down: what still burns, what still turns, and what has still to
## come off it.
func fall(delta: float) -> void:
	_t += delta
	if not ac.ghost:
		_next -= delta
		if _next <= 0.0 and _engines != OUT:
			_bang()
			_go(OUT, 0.0, INF)
		if _engines == FAILING:
			_cough -= delta
			if _cough <= 0.0:
				_cough = randf_range(0.08, 0.5)
				_lever = randf_range(0.0, 0.8)
				_bang()
		ac.throttle = _lever
		ac.power = move_toward(ac.power, _lever, delta / 0.35)
	if _engines == OUT:
		_turning = move_toward(_turning, 0.0, delta / 5.0)
	if ac.power > 0.0 or _turning > 0.0:
		ac.draw_engines(delta, _turning)
	_bit_t -= delta
	if _bits > 0 and _bit_t <= 0.0:
		_bits -= 1
		_bit_t = randf_range(0.4, 3.2)
		_come_apart()

## Another piece of it gone, with what was burning behind it, and the rest goes over some
## other way.
func _come_apart() -> void:
	ac.break_part(ac.a_part())
	var at: Vector3 = ac.global_position
	if Effects.seen(at, 6.0):
		var e := Effects.Boom.new()
		e.radius = randf_range(2.5, 5.0)
		ac.get_tree().current_scene.add_child(e)
		e.global_position = at
		Sfx.play_at(ac.get_tree().current_scene, "boom", at, -10.0, randf_range(1.1, 1.5), 3000.0)
	spin = spin * randf_range(0.2, 0.8) + _turn_over() * randf_range(0.3, 0.9)
	ac.angular_velocity = spin

## Rolling along its length, going round flat, or end over end, with some of the other two
## in it; and an airliner takes longer about it than a fighter.
func _turn_over() -> Vector3:
	var v := Vector3(randf_range(-0.8, 0.8), randf_range(-0.6, 0.6), randf_range(-1.0, 1.0))
	var most: float = randf_range(0.8, 4.4) * (1.0 if randf() < 0.5 else -1.0)
	match randi_range(0, 2):
		0:
			# like a dart, most of its speed still on it
			v.z += most
			drag = randf_range(0.25, 0.6)
		1:
			# like a leaf
			v.y += most * 0.6
			drag = randf_range(1.3, 2.6)
		2:
			v.x += most * 0.7
			drag = randf_range(0.8, 1.3)
	return ac.global_basis.orthonormalized() * v \
		* clampf(15.0 / maxf(float(ac.spec.get("span", 12.0)), 1.0), 0.3, 1.0)
