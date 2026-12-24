class_name Sitting
extends RefCounted
## Somebody sitting for his sculptor (`BodySculpt`): what he looks like and what has
## been done to him, how much of that is in what he has on, and the work under way.
##
## A man has one from when he is first seen close to (`Pilot`), and whoever he falls
## as goes on with it (`Ragdoll`), half done as it may be. Nothing here is asked of
## the figure, so there need not be one any more.
##
## He is three pieces of work, his body with the clothes on it, his head and his
## hands, and each is done again only when something in it has changed. He used to
## be done from head to foot again for a hole in his leg, or because somebody had
## come close enough to see his fingers.

## What there is of him when it is done, in this order: each a mesh, or null if it
## is as it was (or he has none). His body and his hands go on his bones, the rest on
## his head.
enum {BODY, HANDS, FACE, HAIR, BEARD, STRANDS, ALL}
const NAMES := ["BodySculpt", "HandSculpt", "SculptFace", "SculptHair", "SculptBeard", "SculptStrands"]

## How his bones are at rest (`BodySculpt.rest_pose`).
var rest: Array = []
## The holes in him (`Wounds`): the list is his own, and looked at again each time.
var holes: Array = []
var _look := {}
var _bones: Array = []
var _lost := {}
var _dead := false
var _hair := true
var _paint: Material = null

## What was carved in his body and in his head as he has them on, and as they are
## being made; null for not at all.
var _on: Array = [null, null]
var _due: Array = [null, null]
var _work: Errand = null

static func of(fig: Pilot) -> Sitting:
	var s := Sitting.new()
	var l: Dictionary = fig.civilian_look
	s._look = l
	s.rest = BodySculpt.rest_pose(fig)
	s.holes = fig.holes
	s._bones = BodySculpt.bone_names(fig)
	s._lost = fig.lost.duplicate()
	s._dead = fig._dead > 0.0
	s._hair = not bool(l.get("helmet", false)) and String(l["hat"]) != "helmet"
	s._paint = Flesh.body(fig._dead, fig.near_fade)
	return s

## How thick what he has on is, near enough: a shirt, trousers.
const CLOTH := 0.008

## Where a line from `from` to `to` (the world's) goes into him, or comes nearest to
## it: his body as he is sculpted, with each of his bones where it is in `now`, in the
## order they are at rest. The rounds go by a few plain shapes round him, wider than he
## is (`Pilot.bullet_hit`): right for whether he is hit, and as much as ten centimetres
## out in the air for where -- thirty beside an arm, held out in front of him.
func skin_met(now: Array, from: Vector3, to: Vector3) -> Vector3:
	var home: Array[Transform3D] = []
	for i in rest.size():
		home.append((rest[i] as Transform3D) * (now[i] as Transform3D).affine_inverse())
	var sc: Object = ClassDB.instantiate(&"Sculpt")
	var body: Vector2 = sc.call(&"met", BodySculpt.body_shapes_of(_look, rest, _lost, [], _bones), home, from, to, CLOTH)
	if not _lost.has("head"):
		# (shaped by itself, on its own joint)
		home[2] = (now[2] as Transform3D).affine_inverse()
		var face: Vector2 = sc.call(&"met", BodySculpt.head_shapes(_look, _dead), home, from, to, 0.0)
		var on_face: bool = face.y <= 0.0
		var on_body: bool = body.y < CLOTH
		if (on_face and (not on_body or face.x < body.x)) or (not on_face and not on_body and face.y < body.y):
			body = face
	return from.lerp(to, body.x)

func busy() -> bool:
	return _work != null

## What was sent for is there to be taken.
func done() -> bool:
	return _work != null and _work.done()

## Whatever of him is not as it should be, sent for; and his hands, if they are
## given (`BodySculpt.hand_jobs`).
func begin(hands: Array = []) -> void:
	var on_body: Array = []
	var on_head: Array = []
	for h: Array in holes:
		(on_head if h[0] == "head" else on_body).append(h)
	_due = [hash(on_body), hash(on_head)]
	var body: bool = _due[0] != _on[0]
	var head: bool = _due[1] != _on[1]
	if body or head or not hands.is_empty():
		_work = Errand.send(_sculpt.bind(body, head, hands, _look, rest, _lost, holes.duplicate(true), _bones, _dead, _hair,
			_paint), &"body")

## What was sent for, once it is done; empty until then.
func take() -> Array:
	if not done():
		return []
	var made: Array = _work.out
	made.resize(ALL)
	_work = null
	_on = _due
	return made

## On a worker: nothing here is anybody's but its own.
static func _sculpt(out: Array, off: Semaphore, body: bool, head: bool, hands: Array, l: Dictionary, at_rest: Array,
		lost: Dictionary, holed: Array, bones: Array, dead: bool, hair: bool, paint: Material) -> void:
	var made: Array = []
	made.resize(ALL)
	if body:
		var shapes: PackedFloat32Array = BodySculpt.body_shapes_of(l, at_rest, lost, holed, bones)
		var worn: Array = [BodySculpt.mesh(shapes, BodySculpt.bounds(at_rest))]
		if Errand.given_up(off):
			return
		worn.append_array(BodySculpt.garment_meshes(BodySculpt.garment_jobs_of(shapes, l, at_rest)))
		if Errand.given_up(off):
			return
		made[BODY] = BodySculpt.in_one(worn, paint, true)
	if not hands.is_empty():
		if Errand.given_up(off):
			return
		made[HANDS] = BodySculpt.in_one(BodySculpt.hand_meshes(hands), paint, true)
	if head:
		if Errand.given_up(off):
			return
		var h: Array = BodySculpt.head_meshes(l, dead, hair, holed)
		for i: int in [FACE, HAIR, BEARD]:
			made[i] = BodySculpt.in_one([h[i - FACE]], paint, false)
		if h.size() > 3 and (h[3] as Array).size() == Mesh.ARRAY_MAX:
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, h[3])
			made[STRANDS] = am
	out.append_array(made)
