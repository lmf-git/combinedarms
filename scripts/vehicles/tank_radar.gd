class_name TankRadar
extends RefCounted
## The radar of a vehicle that is there to shoot at aircraft: the aerial on it, which of
## theirs in the air it is following, and where the gun has to point to meet that.
##
## The driver has its picture in a corner of the screen (`DriverPanels`, `HUD._draw_radar_at`).
## It takes the nearest there is by itself, T goes on to the next, and his missiles go at
## the one it is on: they went at whatever aircraft of theirs was nearest, a parked one
## behind a mountain as soon as any other, and he was never told which. A crew on its own
## looks for itself (`Tank._ai_think`).
##
## The ground stands in its way, and nothing smaller than a hill does. A part of `Tank`, as
## `TankLaunchers` is.

## How often it is asked what is up there, and how long it stays with one that has gone
## behind a hill.
const EVERY := 0.25
const KEEP := 2.0
## Off the ground by this much, and it is flying.
const UP := 8.0
## How fast one turns that does not go round, but faces what it follows; and how fast the
## beam goes round on one with nothing to turn.
const TRAIN := 0.9
const BEAM := 3.0

var tk: Tank
## How far it sees, metres; 0 on what has none.
var reach := 0.0
## What of it turns (`TankModel._build_aerial`), and how fast, radians a second: 0 for one
## that faces what it follows, and with nothing here at all it is plates that never move.
var aerial: Node3D = null
var rate := 0.0
## Which way it faces, in the frame of what it stands on.
var turn := 0.0
## What it is following, while there is any of it.
var mark: Node3D = null:
	get:
		return mark if is_instance_valid(mark) else null
var _by_hand := false
var _next := 0.0
var _gone := 0.0

func _init(owner_node: Tank) -> void:
	tk = owner_node

## Whether it is switched on: with somebody aboard, here or on the machine it is run from.
func on() -> bool:
	return reach > 0.0 and tk.alive and tk.crewed()

func tick(delta: float) -> void:
	if not on():
		return
	if tk.occupied:
		_next -= delta
		if _next <= 0.0:
			_next = EVERY
			_look()
	if rate > 0.0 or aerial == null:
		turn = wrapf(turn - (rate if aerial != null else BEAM) * delta, -PI, PI)
	else:
		var at: Node3D = mark
		if at == null and is_instance_valid(tk._ai_target):
			at = tk._ai_target
		if at != null:
			var to: Vector3 = (aerial.get_parent() as Node3D).global_basis.inverse() \
				* (at.global_position - tk.global_position)
			turn += clampf(wrapf(atan2(-to.x, -to.z) - turn, -PI, PI), -TRAIN * delta, TRAIN * delta)
	if aerial != null and not tk.far_self.on:
		aerial.rotation.y = turn

## Which way the beam is going now, as a bearing: nought is north, and east of it is more.
func bearing() -> float:
	var on_what: Node3D = aerial.get_parent() if aerial != null else tk
	var f: Vector3 = on_what.global_basis * Vector3(-sin(turn), 0.0, -cos(turn))
	return atan2(f.x, -f.z)

## How far his picture of it goes: all of what it sees, or a half, a quarter of it.
func shown() -> float:
	return reach / float(1 << Sim.scope_step)

static func flies(n: Variant) -> bool:
	if not (n is Aircraft or n is UavDrone or n is Switchblade):
		return false
	var p: Vector3 = (n as Node3D).global_position
	return p.y - Sim.height_at(p.x, p.z) > UP

func _sees(p: Vector3) -> bool:
	return Sim.line_of_sight(tk.global_position + Vector3(0.0, 4.0, 0.0), p)

## Everything of theirs in the air that it sees, the nearest first.
func contacts() -> Array[Node3D]:
	var here: Vector3 = tk.global_position
	var far: Array = []
	Sim.hit_scan()
	for i in Sim.hit_nodes.size():
		var d: float = here.distance_to(Sim.hit_pos[i])
		if Sim.hit_team[i] == tk.team or d > reach:
			continue
		var n: Variant = Sim.hit_nodes[i]
		if is_instance_valid(n) and flies(n) and _sees(Sim.hit_pos[i]):
			far.append([d, n])
	far.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array[Node3D] = []
	for f: Array in far:
		out.append(f[1])
	return out

func _look() -> void:
	var all: Array[Node3D] = contacts()
	var was: Node3D = mark
	if was != null and all.has(was):
		_gone = 0.0
		# (the nearest, but not to and fro between two of them)
		if not _by_hand and all[0] != was and tk.global_position.distance_to(all[0].global_position) \
				< tk.global_position.distance_to(was.global_position) * 0.6:
			mark = all[0]
	else:
		_gone += EVERY
		if was == null or _gone > KEEP or not was.is_alive():
			mark = all[0] if not all.is_empty() else null
			_by_hand = false
			_gone = 0.0
	if mark is Aircraft:
		(mark as Aircraft).spike(tk)

## T: on to the next one out, and round again to the nearest.
func next() -> void:
	var all: Array[Node3D] = contacts()
	if all.is_empty():
		Sim.report("nothing on the radar", Sim.Ev.INFO)
		return
	mark = all[(all.find(mark) + 1) % all.size()]
	_by_hand = true
	_gone = 0.0
	Sim.report("tracking %s, %.1f km" % [Sim.label_of(mark),
		tk.global_position.distance_to(mark.global_position) * 0.001], Sim.Ev.INFO)

static func pace_of(n: Node3D) -> Vector3:
	if "linear_velocity" in n:
		return n.get("linear_velocity")
	return n.get("vel") if "vel" in n else Vector3.ZERO

## What a missile of its is sent at.
func best() -> Node3D:
	if mark != null:
		return mark
	var all: Array[Node3D] = contacts()
	return all[0] if not all.is_empty() else null

## Where the barrel has to point for a round to meet what it is following; INF with
## nothing to follow, or none that the gun reaches.
func lead() -> Vector3:
	if mark == null or tk.global_position.distance_to(mark.global_position) > tk.gun_reach() * 1.15:
		return Vector3.INF
	return tk.lay_for(mark.global_position, pace_of(mark), 4)
