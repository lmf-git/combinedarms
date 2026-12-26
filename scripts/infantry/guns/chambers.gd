extends RefCounted
## What is in the six of a weapon that turns to fire -- a revolver's cylinder,
## the MGL's drum: in each of them a round, a fired case, or nothing.
##
## Which has what follows from two things its owner says anyway, the shots since
## he took it up and how many rounds are left in it, and from which of them have
## been emptied. That last nobody says, so it is kept here, and by his body when
## he puts the weapon away (`Pilot.equip`): a launcher taken up again half loaded
## was thought to have a fired case in every tube without a round, and threw
## them all out at the next reload, cases of rounds he had never fired.

const N := 6
const STEP := TAU / 6.0

## Those with nothing in them, not even a case: a bit each.
var bare := 0
var _live: MultiMeshInstance3D
var _cases: MultiMeshInstance3D
var _ring := 0.0
var _rear := 0.0
var _drawn := Vector4i(-1, -1, -1, -1)

## Both sets, rounds and fired cases, hung on `drum` as the weapon is built:
## `ring` how far they are from its axis, `rear` where their bases are.
static func fill(drum: Node3D, ring: float, rear: float, live: Mesh, spent: Mesh) -> void:
	drum.set_meta(&"ring", ring)
	drum.set_meta(&"rear", rear)
	for m: Mesh in [live, spent]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = N
		for i in N:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, _at(i, ring, rear)))
		mm.visible_instance_count = N if m == live else 0
		var mi := MultiMeshInstance3D.new()
		mi.name = "Rounds" if m == live else "Cases"
		mi.multimesh = mm
		drum.add_child(mi)

## Number `i` of them, in the drum's own frame: the first at the top, under the
## barrel, and round from there against the clock as he sees it.
static func _at(i: int, ring: float, rear: float) -> Vector3:
	var a: float = PI * 0.5 + STEP * float(i)
	return Vector3(cos(a) * ring, sin(a) * ring, rear)

func _init(drum: Node3D, emptied := 0) -> void:
	_live = drum.get_node("Rounds") as MultiMeshInstance3D
	_cases = drum.get_node("Cases") as MultiMeshInstance3D
	_ring = float(drum.get_meta(&"ring"))
	_rear = float(drum.get_meta(&"rear"))
	bare = emptied

## Where the base of whatever is in number `i` is.
func at(i: int) -> Vector3:
	return _at(i, _ring, _rear)

## How many places round from being next to fire number `i` is, after `turns`.
static func place(i: int, turns: int) -> int:
	return posmod(-i - turns, N)

## The one that is `p` places round from being next.
static func at_place(p: int, turns: int) -> int:
	return posmod(-p - turns, N)

## How many are left in it, for somebody who may not say (another player's
## picture): six, less the shots since he took it up -- and when there have been
## more than six, he has loaded it where nobody saw.
static func left_in(b: Pilot) -> int:
	if b.in_rounds >= 0:
		return mini(b.in_rounds, N)
	if b._fired > N:
		b._fired = 1
	return N - b._fired

## Drawn as they are after `turns` shots with `left` rounds in it, and `coming`
## more that a loader has just put in but which are not his yet.
func draw(turns: int, left: int, coming := 0) -> void:
	var key := Vector4i(posmod(turns, N), left, coming, bare)
	if key == _drawn:
		return
	var nl := 0
	var nc := 0
	for i in N:
		var p: int = place(i, turns)
		if p < left:
			bare &= ~(1 << i)
		if p < left + coming:
			_live.multimesh.set_instance_transform(nl, Transform3D(Basis.IDENTITY, at(i)))
			nl += 1
		elif bare & (1 << i) == 0:
			_cases.multimesh.set_instance_transform(nc, Transform3D(Basis.IDENTITY, at(i)))
			nc += 1
	_live.multimesh.visible_instance_count = nl
	_cases.multimesh.visible_instance_count = nc
	_drawn = Vector4i(key.x, key.y, key.z, bare)

## The fired cases pushed back out of it by `d`; what has not been fired stays.
func push(d: float) -> void:
	_cases.position = Vector3(0.0, 0.0, d)

## The fired cases taken out of it: where the base of each of them is, in the
## world.
func clear(turns: int, left: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var xf: Transform3D = _cases.global_transform
	for i in N:
		if place(i, turns) >= left and bare & (1 << i) == 0:
			bare |= 1 << i
			out.append(xf * at(i))
	return out

## How they lie: along the bore, noses forward.
func way() -> Basis:
	return _cases.global_transform.basis.orthonormalized()
