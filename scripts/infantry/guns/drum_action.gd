extends RefCounted
## The MGL's drum at work (`gl.gd` draws it): it turns a tube with every shot,
## and to load it swings out to the left, drops the fired cases, and takes a
## round in each tube that wants one, turning the next up to the hand each
## time, before it is pushed home. `Pilot` has one while he holds the weapon.
##
## Which tube has what in it follows from two things the carrier already says:
## the shots since it was taken up, and how many rounds are left in it.

const Model := preload("res://scripts/infantry/guns/gl.gd")
const TUBES := 6
const STEP := TAU / 6.0
## How far the crane swings.
const SWING := 1.35
## Where in the loading of one round it is pushed home (`WalkerArms`).
const SEATED := 0.72
## How far behind the drum a round is lined up before it goes in.
const STANDOFF := 0.115

var crane: Node3D
var cyl: Node3D
## Tubes with nothing in them, not even a case: a bit each.
var _bare := 0
var _dumped := false
## How far the drum has been turned by hand, loading.
var _spin := 0.0
## When it was last worked, by the clock of the man who has it (`Pilot._clock`).
var _last_at := -1.0
var _drawn := Vector3i(-1, -1, -1)
var _live: MultiMeshInstance3D
var _cases: MultiMeshInstance3D
var _carried: MeshInstance3D
var _r := 0.0
var _rear := 0.0

func _init(gun_node: Node3D) -> void:
	crane = gun_node.get_node("Crane") as Node3D
	cyl = gun_node.get_node("Crane/Cylinder") as Node3D
	_live = cyl.get_node("Rounds") as MultiMeshInstance3D
	_cases = cyl.get_node("Cases") as MultiMeshInstance3D
	_r = Model.CH_R
	_rear = float(cyl.get_meta("rear"))
	_carried = MeshKit.mi(Model.grenade(), "Carried")
	_carried.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_carried.visible = false
	gun_node.add_child(_carried)

## Both sets in the drum, hung on it as the weapon is built.
static func fill(drum: Node3D, rear: float) -> void:
	drum.set_meta("rear", rear)
	for nm in ["Rounds", "Cases"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Model.grenade() if nm == "Rounds" else Model.spent_case()
		mm.instance_count = TUBES
		for i in TUBES:
			mm.set_instance_transform(i, _in_tube(i, rear))
		mm.visible_instance_count = TUBES if nm == "Rounds" else 0
		var mi := MultiMeshInstance3D.new()
		mi.name = nm
		mi.multimesh = mm
		drum.add_child(mi)

static func _in_tube(i: int, rear: float) -> Transform3D:
	var a: float = PI * 0.5 + STEP * float(i)
	return Transform3D(Basis.IDENTITY, Vector3(cos(a) * Model.CH_R, sin(a) * Model.CH_R, rear))

## [stage, how far through it, rounds in the drum]. A walker says which stage
## he is at; for anyone who only says how far through the whole reload he is,
## it is shared out here.
func _now(b: Pilot) -> Array:
	var left: int = b.in_rounds if b.in_rounds >= 0 else TUBES - b._fired
	left = clampi(left, 0, TUBES)
	if b.in_reload < 0.0:
		return ["", 0.0, left]
	var p: float = clampf(b.in_reload, 0.0, 1.0)
	if b.in_drum != "":
		return [b.in_drum, p, left]
	if p < 0.14:
		return ["open", p / 0.14, left]
	if p >= 0.86:
		return ["close", (p - 0.86) / 0.14, TUBES]
	var q: float = (p - 0.14) / 0.72 * float(TUBES - left)
	var local: float = fposmod(q, 1.0)
	return ["load", local, mini(left + int(q) + (1 if local >= SEATED else 0), TUBES)]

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

## One frame of it: `turns` shots since it was taken up, the last `t` s ago.
func work(b: Pilot, turns: int, t: float) -> void:
	var dt: float = clampf(b._clock - _last_at, 0.0, 0.1) if _last_at >= 0.0 else 0.0
	_last_at = b._clock
	_carried.visible = false
	var s: Array = _now(b)
	var stage: String = s[0]
	var p: float = s[1]
	var left: int = s[2]
	var out := 0.0
	var slid := 0.0
	match stage:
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
			_spin = move_toward(_spin, STEP * float(left), dt * 6.5)
		"close":
			out = 1.0 - smoothstep(0.35, 0.72, p)
			# the next one to fire back up under the barrel, the short way
			_spin = move_toward(_spin, TAU if left * 2 > TUBES else 0.0, dt * 10.0)
		_:
			_spin = 0.0
			_dumped = false
	crane.rotation = Vector3(0.0, 0.0, SWING * out)
	# the spring turns it once the round has gone
	var turn: float = float(turns - 1) + smoothstep(0.07, 0.24, t) if turns > 0 else 0.0
	cyl.rotation = Vector3(0.0, 0.0, fposmod(turn * STEP + _spin, TAU))
	_cases.position = Vector3(0.0, 0.0, 0.050 * slid if not _dumped else 0.0)
	_draw(turns, left)

## How many places round from being next to fire tube `i` is.
func _place(i: int, turns: int) -> int:
	return posmod(-i - turns, TUBES)

func _draw(turns: int, left: int) -> void:
	var key := Vector3i(posmod(turns, TUBES), left, _bare)
	if key == _drawn:
		return
	var nl := 0
	var nc := 0
	for i in TUBES:
		if _place(i, turns) < left:
			_bare &= ~(1 << i)
			_live.multimesh.set_instance_transform(nl, _in_tube(i, _rear))
			nl += 1
		elif _bare & (1 << i) == 0:
			_cases.multimesh.set_instance_transform(nc, _in_tube(i, _rear))
			nc += 1
	_live.multimesh.visible_instance_count = nl
	_cases.multimesh.visible_instance_count = nc
	_drawn = Vector3i(key.x, key.y, _bare)

## The fired cases out of it on to the ground; what has not been fired stays.
func _dump(b: Pilot, turns: int, left: int) -> void:
	_dumped = true
	var xf: Transform3D = _cases.global_transform
	var gb: Basis = xf.basis.orthonormalized()
	for i in TUBES:
		if _place(i, turns) < left or _bare & (1 << i) != 0:
			continue
		_bare |= 1 << i
		b.drop_case(xf * _in_tube(i, _rear).origin,
			gb * Vector3(randf_range(-0.25, 0.10), 0.0, randf_range(0.5, 0.9)) + Vector3(0, randf_range(-0.6, -0.1), 0),
			gb, Model.spent_case())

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
			var mouth: Vector3 = crane.transform * (cyl.position + Vector3(0.0, _r, _rear))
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
