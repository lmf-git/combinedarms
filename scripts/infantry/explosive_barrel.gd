class_name ExplosiveBarrel
extends Node3D
## A red drum of fuel standing in a yard or at a kerb. A few rounds into it
## and it goes up: a blast that hurts whatever is round it, sets off any
## other drum close by, and leaves nothing standing where it was.
##
## In a session every machine has the same drums -- the town puts them down
## from its own seed (`TownSet`), so the n-th drum of a town is the same drum
## everywhere. The machine whose round (or blast) sets one off does the
## damage, as it does for a grenade it threw, and tells the others
## (`NetLink.barrel_blown`), which show the blast and take the drum away
## without hurting anybody a second time.

## Its town (`TownSet.key`) and which drum of that town it is.
var set_key := ""
var idx := -1
## The box that stops a man walking through it, until it goes.
var box := -1
## Nobody's: every side's rounds can hit it.
var team := -1
var hp := 36.0
var gone := false

const HEIGHT := 0.9
const RADIUS := 0.30
## How far the blast reaches, and how far it sets off another drum.
const BLAST := 6.0
const CHAIN := 5.5
var chain := CHAIN

static var _mesh: ArrayMesh = null

func _ready() -> void:
	add_to_group("hittable")
	add_to_group("barrels")
	# shootable, but nobody's: no sensor locks on it or boxes it as a target
	add_to_group("no_lock")
	if _mesh == null:
		_mesh = _build_mesh()
	var mi := MeshInstance3D.new()
	mi.name = "Drum"
	mi.mesh = _mesh
	# the node is at the middle of the drum, where rounds are aimed and found
	mi.position = Vector3(0.0, -HEIGHT * 0.5, 0.0)
	add_child(mi)

static func _build_mesh() -> ArrayMesh:
	var st := MeshKit.begin()
	var red := Color(0.62, 0.11, 0.08)
	var rim := Color(0.30, 0.07, 0.05)
	st.set_color(red)
	MeshKit.cone(st, RADIUS, RADIUS, 0.0, HEIGHT, Vector3.ZERO, 14, true)
	# rolling hoops round it, and the bung on the lid
	st.set_color(rim)
	for y in [HEIGHT * 0.33, HEIGHT * 0.66]:
		MeshKit.cone(st, RADIUS + 0.012, RADIUS + 0.012, y - 0.02, y + 0.02, Vector3.ZERO, 14, false)
	st.set_color(Color(0.85, 0.78, 0.25))
	# a hazard band on the front (built lying along z, like the drum)
	MeshKit.box(st, Vector3(0.30, 0.012, 0.16), Vector3(0.0, RADIUS + 0.004, HEIGHT * 0.5))
	# MeshKit.cone lofts along z: stand it up
	var arr: Array = st.commit_to_arrays()
	var up := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
	arr[Mesh.ARRAY_VERTEX] = up * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	arr[Mesh.ARRAY_NORMAL] = up * (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	# painted steel, knocked about: the colours are the mesh's own
	return MeshKit.from_arrays(arr, PropSkin.mat(PropSkin.PAINT, Color.WHITE, 0.6, 0.35, 1.0, true))

## Out to the corners of its box: a round is stopped on the box, and a ball
## any smaller than the box let it stop short of the drum and hit nothing.
func hit_radius() -> float:
	return Vector2(RADIUS, HEIGHT * 0.5).length() + 0.04

## What there is of it to hit, in its own frame: its box, and a little over.
func _shape() -> AABB:
	return AABB(Vector3(-RADIUS, -HEIGHT * 0.5, -RADIUS), Vector3(RADIUS * 2.0, HEIGHT, RADIUS * 2.0)).grow(0.05)

## Where on its way from `a` to `b` a round meets it, as a share of that: -1 if it
## goes by. (The ball that holds a drum reaches a foot out past its sides, and a
## round in passing set it off.)
func crossed(a: Vector3, b: Vector3) -> float:
	var inv: Transform3D = global_transform.affine_inverse()
	var la: Vector3 = inv * a
	var lb: Vector3 = inv * b
	var at: Variant = _shape().intersects_segment(la, lb)
	if at == null:
		return -1.0
	return la.distance_to(at as Vector3) / maxf(la.distance_to(lb), 0.001)

## Its box goes when it does: a town taken down left the boxes of its drums where
## they had stood, in everybody's way and nowhere to be seen, for good.
func _exit_tree() -> void:
	if box >= 0:
		Obstacles.remove(box)
		box = -1

func is_alive() -> bool:
	return not gone

func take_hit(amount: float, from: Node = null) -> void:
	if gone or amount <= 0.0:
		return
	hp -= amount
	if hp <= 0.0:
		blow(from)

## Set off here: the blast hurts, the drums near it follow, and everybody
## else is told.
func blow(by: Node = null) -> void:
	if gone:
		return
	_burst(true, by)
	if Sim.net != null and Sim.net.active and Sim.net.has_method("barrel_blown"):
		Sim.net.barrel_blown(set_key, idx)

## Set off on another machine: the same blast, hurting nobody here.
func blow_remote() -> void:
	if gone:
		return
	_burst(false, null)

func _burst(hurt: bool, by: Node) -> void:
	gone = true
	remove_from_group("hittable")
	if box >= 0:
		Obstacles.remove(box)
		box = -1
	visible = false
	var world := get_tree().current_scene
	var at := global_position
	var was_cause: String = KillFeed.cause
	var was_mute: bool = Effects.mute_blast
	KillFeed.cause = "explosion"
	var was_by: Array = Effects.burst_by(by, KillFeed.team_of(by if is_instance_valid(by) else null))
	Effects.mute_blast = not hurt
	Effects.explosion(world, at, BLAST, true, false)
	Effects.he_impact(world, at, 2.4, 260.0 if hurt else 0.0, by if is_instance_valid(by) else null)
	Effects.mute_blast = was_mute
	Effects.burst_over(was_by)
	KillFeed.cause = was_cause
	if hurt:
		# the drums beside it go up a moment after, one after another
		for b in get_tree().get_nodes_in_group("barrels"):
			var other := b as ExplosiveBarrel
			if other == null or other == self or other.gone:
				continue
			var d: float = other.global_position.distance_to(at)
			if d < chain:
				var t := get_tree().create_timer(0.12 + d * 0.04)
				# held weakly: either may be freed before the timer is
				var other_w: WeakRef = weakref(other)
				var who_w: WeakRef = weakref(by) if is_instance_valid(by) else null
				t.timeout.connect(func() -> void:
					var o: Object = other_w.get_ref()
					if o != null:
						o.take_hit(999.0, who_w.get_ref() if who_w != null else null))
	get_tree().create_timer(4.0, true, true).timeout.connect(queue_free)
