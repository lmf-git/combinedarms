extends RefCounted
## The MGL's drum at work (`gl.gd` draws it): it turns a tube with every shot,
## and to load it swings out to the left, drops the fired cases, and takes a
## round in each tube that wants one, turning the next up to the hand each
## time, before it is pushed home. `Pilot` has one while he holds the weapon.
##
## Which tube has what in it is `Chambers`' to say.

const Model := preload("res://scripts/infantry/guns/gl.gd")
const Chambers := preload("res://scripts/infantry/guns/chambers.gd")
const TUBES := Chambers.N
const STEP := Chambers.STEP
## How far the crane swings.
const SWING := 1.35
## Where in the loading of one round it is pushed home (`WalkerArms`).
const SEATED := 0.72
## How far behind the drum a round is lined up before it goes in.
const STANDOFF := 0.115
## How far the cases are pushed out of the tubes before they drop.
const PUSHED := 0.050

var crane: Node3D
var cyl: Node3D
var tubes: Chambers
var _dumped := false
## How far the drum has been turned by hand, loading.
var _spin := 0.0
## When it was last worked, by the clock of the man who has it (`Pilot._clock`).
var _last_at := -1.0
var _carried: MeshInstance3D

func _init(gun_node: Node3D, in_it: Chambers) -> void:
	crane = gun_node.get_node("Crane") as Node3D
	cyl = gun_node.get_node("Crane/Cylinder") as Node3D
	tubes = in_it
	_carried = MeshKit.mi(Model.grenade(), "Carried")
	_carried.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_carried.visible = false
	gun_node.add_child(_carried)

## [stage, how far through it, rounds in the drum, and how many more have been
## put in that he does not count yet]. A walker says which stage he is at and
## counts each as it goes in; for anyone who only says how far through the whole
## reload he is, it is shared out here.
func _now(b: Pilot) -> Array:
	var left: int = Chambers.left_in(b)
	if b.in_reload < 0.0:
		return ["", 0.0, left, 0]
	var p: float = clampf(b.in_reload, 0.0, 1.0)
	if b.in_drum != "":
		return [b.in_drum, p, left, 0]
	var fresh: int = b.fresh(left)
	if p < 0.14:
		return ["open", p / 0.14, left, 0]
	if p >= 0.86:
		return ["close", (p - 0.86) / 0.14, left, fresh]
	var q: float = (p - 0.14) / 0.72 * float(fresh)
	var local: float = fposmod(q, 1.0)
	return ["load", local, left, mini(int(q) + (1 if local >= SEATED else 0), fresh)]

## How far over the weapon is tipped to get at the drum, 0 to 1.
func tipped(b: Pilot) -> float:
	var s: Array = _now(b)
	match String(s[0]):
		"open":
			return smoothstep(0.0, 0.45, s[1])
		"load":
			return 1.0
		"close":
			return 1.0 - smoothstep(0.50, 1.0, s[1])
	return 0.0

## One frame of it: `turns` shots since it was full, the last `t` s ago.
func work(b: Pilot, turns: int, t: float) -> void:
	var dt: float = clampf(b._clock - _last_at, 0.0, 0.1) if _last_at >= 0.0 else 0.0
	_last_at = b._clock
	_carried.visible = false
	var s: Array = _now(b)
	var p: float = s[1]
	var left: int = s[2]
	var coming: int = s[3]
	var out := 0.0
	var slid := 0.0
	match String(s[0]):
		"open":
			out = smoothstep(0.18, 0.50, p)
			# the next tube to fill is brought round to the top of it
			_spin = STEP * float(left) * out
			slid = smoothstep(0.50, 0.66, p)
			if p >= 0.66 and not _dumped:
				_dump(b, turns, left)
		"load":
			out = 1.0
			if not _dumped:
				_dump(b, turns, left)
			_spin = move_toward(_spin, STEP * float(left + coming), dt * 6.5)
		"close":
			out = 1.0 - smoothstep(0.35, 0.72, p)
			# the next one to fire back up under the barrel, the short way
			_spin = move_toward(_spin, TAU if (left + coming) * 2 > TUBES else 0.0, dt * 10.0)
		_:
			_spin = 0.0
			_dumped = false
	crane.rotation = Vector3(0.0, 0.0, SWING * out)
	# the spring turns it once the round has gone
	var turn: float = float(turns - 1) + smoothstep(0.07, 0.24, t) if turns > 0 else 0.0
	cyl.rotation = Vector3(0.0, 0.0, fposmod(turn * STEP + _spin, TAU))
	tubes.push(PUSHED * slid if not _dumped else 0.0)
	tubes.draw(turns, left, coming)

## The fired cases out of it on to the ground; what has not been fired stays.
func _dump(b: Pilot, turns: int, left: int) -> void:
	_dumped = true
	var gb: Basis = tubes.way()
	for at in tubes.clear(turns, left):
		b.drop_case(at, gb * Vector3(randf_range(-0.25, 0.10), 0.0, randf_range(0.5, 0.9))
			+ Vector3(0, randf_range(-0.6, -0.1), 0), gb, Model.spent_case())

## The support hand, in the weapon's frame: [point, magazine offset, holding],
## as `Pilot._reload_hand` has it.
func hand(b: Pilot, fore: Vector3, pouch: Vector3) -> Array:
	var s: Array = _now(b)
	var p: float = s[1]
	var aside := Vector3(-0.07, -0.05, 0.03)
	var axis: Vector3 = crane.transform * cyl.position
	var flank: Vector3 = axis + Vector3(-0.072, -0.022, 0.0)
	match String(s[0]):
		"open":
			if p < 0.18:
				return [Pilot._arc(fore, flank, aside * 0.6, smoothstep(0.0, 0.18, p)), Vector3.ZERO, ""]
			if p < 0.50:
				return [flank, Vector3.ZERO, ""]
			return [Pilot._arc(flank, pouch, aside, smoothstep(0.50, 1.0, p)), Vector3.ZERO, ""]
		"load":
			var mouth: Vector3 = crane.transform * (cyl.position + tubes.at(0))
			var lined: Vector3 = mouth + Vector3(0.0, 0.0, STANDOFF)
			if p >= SEATED:
				return [Pilot._arc(mouth + Vector3(0, 0, 0.012), pouch, aside, smoothstep(SEATED, 1.0, p)), Vector3.ZERO, ""]
			var u: float = smoothstep(0.50, SEATED, p)
			var base: Vector3 = Pilot._arc(pouch, lined, aside, smoothstep(0.0, 0.50, p)) if p < 0.50 \
				else lined.lerp(mouth, u)
			_carried.position = base
			_carried.visible = true
			# held round the case, and pushed home with the end of the fingers
			return [base + Vector3(0.0, 0.0, lerpf(-0.022, 0.012, u)), Vector3.ZERO, "round"]
		"close":
			if p < 0.35:
				return [Pilot._arc(pouch, flank, aside, smoothstep(0.0, 0.35, p)), Vector3.ZERO, ""]
			if p < 0.72:
				return [flank, Vector3.ZERO, ""]
			return [Pilot._arc(flank, fore, aside * 0.6, smoothstep(0.72, 1.0, p)), Vector3.ZERO, ""]
	return [fore, Vector3.ZERO, ""]
