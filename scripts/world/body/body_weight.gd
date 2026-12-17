extends RefCounted
## Where a man's weight is, and how it gets up him.
##
## The legs were stepped under a trunk that did not know they were there: the
## pelvis rode at one height over the middle of his feet, and the chest was
## turned back exactly as far as the hips had turned, so it stayed dead level
## over a pair of legs doing all the work -- a tailor's dummy on a slider.
##
## Three masses here, each hung off the one below by a soft spring. The pelvis
## is thrown by the things that really push a man about: a foot landing, a knee
## driving off the ground, speeding up, stopping, turning at a run. The spine
## takes a share of what the pelvis does, a moment after it, and the head gives
## some of that back, which is what keeps his eyes level. `Pilot` lays the
## result over whatever pose he is in, so the legs reach from the pelvis to
## their feet after it has moved, not before.

## How much of what the pelvis does gets up into the chest...
const SPINE_SHARE := 0.30
## ...and how much of what the chest does the neck takes out again.
const HEAD_LEVEL := 0.60

## The pelvis: metres off where the pose has it, and radians (pitch, yaw, roll).
var pelvis := Vector3.ZERO
var tip := Vector3.ZERO
## The chest and the head on top of it: radians, the same way.
var chest := Vector3.ZERO
var head := Vector3.ZERO
## What the chest has come after the pelvis, sideways and up: metres.
var lag := Vector3.ZERO

var _pelvis_v := Vector3.ZERO
var _tip_v := Vector3.ZERO
var _chest_v := Vector3.ZERO
var _head_v := Vector3.ZERO
var _lag_v := Vector3.ZERO
var _vel := Vector3.ZERO
var _acc := Vector3.ZERO
var _yaw := 0.0
var _primed := false

## Springs, a second squared and a second: about two a second at the hips,
## looser up the spine, each with a swing or so left in it as it settles.
const PELVIS_K := 170.0
const PELVIS_C := 13.0
const CHEST_K := 95.0
const CHEST_C := 8.5
const HEAD_K := 150.0
const HEAD_C := 13.0

## A foot comes down on `side` (-1 left, +1 right), `hard` 0 for a walk to 1
## flat out: he sinks onto it, goes over toward it, and the chest nods.
func land(side: float, hard: float) -> void:
	_pelvis_v += Vector3(side * lerpf(0.05, 0.05, hard), -lerpf(0.10, 0.34, hard), 0.0)
	_tip_v += Vector3(-lerpf(0.10, 0.35, hard), 0.0, side * lerpf(0.25, 0.45, hard))
	_chest_v += Vector3(-lerpf(0.15, 0.75, hard), side * lerpf(0.10, 0.35, hard), -side * lerpf(0.12, 0.40, hard))

## A knee drives off the ground on `side`, lying down: the hips lift off that
## leg and go over onto the other, and the shoulders twist after them.
func shove(side: float, hard: float) -> void:
	_pelvis_v += Vector3(-side * 0.12, 0.10, -0.16) * hard
	_tip_v += Vector3(0.0, side * 0.30, side * 0.45) * hard
	_chest_v += Vector3(0.10, -side * 0.35, side * 0.45) * hard

## One step. `vel` is how he is moving in his own frame (m/s, -z ahead), `yaw`
## which way he faces, `stride` what the gait has done to the pelvis this
## frame (pitch, yaw, roll), `shift` the same sideways and up.
func step(delta: float, vel: Vector3, yaw: float, stride: Vector3, shift: Vector3) -> void:
	if delta <= 0.0:
		return
	if not _primed:
		_primed = true
		_vel = vel
		_yaw = yaw
	# what he feels: the change of speed, and round a corner the pull inward
	var turn: float = clampf(wrapf(yaw - _yaw, -PI, PI) / delta, -5.0, 5.0)
	var a: Vector3 = (vel - _vel) / delta + Vector3(turn * vel.z, 0.0, -turn * vel.x)
	_vel = vel
	_yaw = yaw
	_acc = _acc.lerp(a.limit_length(14.0), 1.0 - exp(-delta * 9.0))
	# he leans the way he is being pushed, or he would fall over: forward to
	# get going, back to stop, in to a turn
	var lean := Vector3(_acc.z, 0.0, -_acc.x) * 0.017
	var want_p := Vector3(_acc.x, 0.0, _acc.z) * 0.0030
	var want_c: Vector3 = lean + stride * SPINE_SHARE
	var n: int = clampi(ceili(delta / 0.012), 1, 8)
	var h: float = minf(delta, 0.1) / float(n)
	for i in n:
		_pelvis_v += ((want_p - pelvis) * PELVIS_K - _pelvis_v * PELVIS_C) * h
		pelvis += _pelvis_v * h
		_tip_v += ((lean * 0.35 - tip) * PELVIS_K - _tip_v * PELVIS_C) * h
		tip += _tip_v * h
		_chest_v += ((want_c + tip * SPINE_SHARE - chest) * CHEST_K - _chest_v * CHEST_C) * h
		chest += _chest_v * h
		_head_v += ((-(chest + tip) * HEAD_LEVEL - head) * HEAD_K - _head_v * HEAD_C) * h
		head += _head_v * h
		_lag_v += (((shift + pelvis) * SPINE_SHARE - lag) * CHEST_K - _lag_v * CHEST_C) * h
		lag += _lag_v * h
	pelvis = pelvis.clamp(Vector3(-0.07, -0.09, -0.07), Vector3(0.07, 0.03, 0.07))
	tip = tip.clamp(Vector3.ONE * -0.20, Vector3.ONE * 0.20)
	chest = chest.clamp(Vector3.ONE * -0.30, Vector3.ONE * 0.30)
	head = head.clamp(Vector3.ONE * -0.30, Vector3.ONE * 0.30)

## Put somewhere else, or not being animated: start again from still.
func still() -> void:
	pelvis = Vector3.ZERO
	tip = Vector3.ZERO
	chest = Vector3.ZERO
	head = Vector3.ZERO
	lag = Vector3.ZERO
	_pelvis_v = Vector3.ZERO
	_tip_v = Vector3.ZERO
	_chest_v = Vector3.ZERO
	_head_v = Vector3.ZERO
	_lag_v = Vector3.ZERO
	_acc = Vector3.ZERO
	_primed = false
