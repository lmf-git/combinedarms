class_name Door
extends Node3D
## A door in a doorway of a building that can be gone into. Shut, it is solid
## -- a box in `Obstacles`, so it stops a man, a round and a look -- and it is
## got through three ways:
##
##   walked into, it is pushed open;
##   run into, it is barged: flung back on its hinges with a bang;
##   kicked (the melee key, facing it, nobody in reach of the knife), it comes
##   off its hinges and goes across the room.
##
## A car through it, or a blast beside it, takes it off as well. The men the
## game moves walk into doors like anybody else, so they get through them the
## same way and their routes, which run through the doorways, still work.
##
## The towns' buildings had doorways and nothing in them.

const THICK := 0.06
const SWING := deg_to_rad(96.0)
const OPEN_RATE := 2.2          # radians a second, pushed
const BARGE_RATE := 11.0        # flung
## Faster than this into it is a barge, not a push.
const BARGE_SPEED := 4.2

enum { SHUT, OPEN, GONE }

static var by_box: Dictionary = {}
static var all: Array = []
static var _mat: StandardMaterial3D = null
static var _mat_dark: StandardMaterial3D = null

var state := SHUT
var width := 1.0
var height := 2.2
var box := -1
var _leaves: Array = []           # [pivot, hinge sign, leaf centre in pivot, leaf size]
var _angle := 0.0
var _target := 0.0
var _rate := OPEN_RATE
var _away := 1.0

## Hang a door in the opening whose box is `size` across, centred at `mid`
## (both in `frame`), standing on its floor. The thin side of the box is the
## wall it is in.
static func hang(parent: Node, frame: Transform3D, mid: Vector3, size: Vector3) -> Door:
	var d := Door.new()
	var thin_x: bool = size.x < size.z
	d.width = size.z if thin_x else size.x
	d.height = minf(size.y, TownSet.DOOR_H) - 0.02
	var yaw_l: float = PI * 0.5 if thin_x else 0.0
	var base := Vector3(mid.x, mid.y - size.y * 0.5, mid.z)
	parent.add_child(d)
	d.global_transform = frame * Transform3D(Basis(Vector3.UP, yaw_l), base)
	d.name = "Door"
	d._build()
	return d

func _build() -> void:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.36, 0.24, 0.15)
		_mat.roughness = 0.8
		_mat_dark = StandardMaterial3D.new()
		_mat_dark.albedo_color = Color(0.12, 0.11, 0.10)
		_mat_dark.metallic = 0.6
		_mat_dark.roughness = 0.4
	# two leaves in a wide opening, one in a narrow one
	var n: int = 2 if width > 1.6 else 1
	var leaf_w: float = width / float(n) - 0.02
	for i in n:
		var hinge: float = -1.0 if i == 0 else 1.0
		var pivot := Node3D.new()
		pivot.position = Vector3(hinge * width * 0.5, 0.0, 0.0)
		add_child(pivot)
		var st := MeshKit.begin()
		var cx: float = -hinge * leaf_w * 0.5
		MeshKit.box(st, Vector3(leaf_w, height, THICK), Vector3(cx, height * 0.5, 0.0))
		# a panel's worth of moulding, so it reads as a door and not a board
		MeshKit.box(st, Vector3(leaf_w * 0.7, height * 0.32, THICK + 0.02),
			Vector3(cx, height * 0.74, 0.0))
		MeshKit.box(st, Vector3(leaf_w * 0.7, height * 0.36, THICK + 0.02),
			Vector3(cx, height * 0.28, 0.0))
		pivot.add_child(MeshKit.mi(MeshKit.finish(st, _mat), "Leaf"))
		var kt := MeshKit.begin()
		MeshKit.box(kt, Vector3(0.05, 0.05, THICK + 0.12),
			Vector3(-hinge * (leaf_w - 0.1), 1.0, 0.0))
		pivot.add_child(MeshKit.mi(MeshKit.finish(kt, _mat_dark), "Handle"))
		_leaves.append([pivot, hinge, Vector3(cx, height * 0.5, 0.0),
			Vector3(leaf_w, height, THICK + 0.02)])
	var xf := global_transform
	var yaw: float = atan2(-xf.basis.z.x, -xf.basis.z.z)
	box = Obstacles.add_box(xf.origin, width * 0.5, height, THICK * 0.5 + 0.04, yaw)
	by_box[box] = self
	all.append(self)

func _exit_tree() -> void:
	_clear_box()
	all.erase(self)

func _clear_box() -> void:
	if box >= 0:
		Obstacles.remove(box)
		by_box.erase(box)
		box = -1

func is_shut() -> bool:
	return state == SHUT

## Which side of it `p` is: +1 in front (its +z), -1 behind.
func _side(p: Vector3) -> float:
	return signf((global_transform.affine_inverse() * p).z + 1e-4)

## Walked or run into by `who`, moving at `vel`.
func bump(who: Node3D, vel: Vector3, rushing: bool) -> void:
	if state != SHUT:
		return
	var into: float = Vector2(vel.x, vel.z).length()
	_open_from(who.global_position, rushing or into > BARGE_SPEED)

func _open_from(from: Vector3, barge: bool) -> void:
	state = OPEN
	_clear_box()
	# away from whoever pushed it
	_away = -_side(from)
	_target = SWING
	_rate = BARGE_RATE if barge else OPEN_RATE
	var world: Node = get_tree().current_scene
	var at: Vector3 = global_position + Vector3(0, 1.1, 0)
	if barge:
		Sfx.play_at(world, "thump", at, -2.0, randf_range(0.8, 1.0), 90.0)
	else:
		Sfx.play_at(world, "thump", at, -18.0, randf_range(1.5, 1.8), 25.0)
	set_physics_process(true)

## Off its hinges, thrown along `push`.
func smash(push: Vector3) -> void:
	if state == GONE:
		return
	state = GONE
	if is_inside_tree():
		TownSet.scar_at(global_position)
	_clear_box()
	var world: Node = get_tree().current_scene
	Sfx.play_at(world, "impact_hard", global_position + Vector3(0, 1.1, 0), -2.0,
		randf_range(0.85, 1.05), 120.0)
	Effects.dust(world, global_position + Vector3(0, 1.0, 0), 0.9)
	for l in _leaves:
		var pivot: Node3D = l[0]
		if not is_instance_valid(pivot):
			continue
		# about the middle of the leaf, not its hinge: turned about the foot
		# of its hinge edge, and set down there, it landed stood up on end
		var mid: Vector3 = l[2]
		var keep: Transform3D = pivot.global_transform * Transform3D(Basis.IDENTITY, mid)
		var d := Effects.Debris.new()
		for c in pivot.get_children():
			pivot.remove_child(c)
			d.add_child(c)
			(c as Node3D).position -= mid
		world.add_child(d)
		d.global_transform = keep
		d.vel = push + Vector3(randf_range(-1.0, 1.0), randf_range(1.0, 2.5), randf_range(-1.0, 1.0))
		d.spin = Vector3(randf_range(-4, 4), randf_range(-6, 6), randf_range(-4, 4))
		# it lands flat on its face, whatever it was turning through
		d.lie = l[3]
		d.rest_offset = THICK * 0.5
		d.life = 120.0
	queue_free()

func _ready() -> void:
	set_physics_process(false)
	_probe_t = randf_range(1.5, 2.5)

## The wall it hangs in, beside the opening: once that has been seen standing
## and then is not, the building has come down round it and so does the door.
var _probe_t := 2.0
var _wall_seen := false

func _process(delta: float) -> void:
	_probe_t -= delta
	if _probe_t > 0.0:
		return
	_probe_t = 1.0
	var stood := false
	for sx in [-1.0, 1.0]:
		var q: Vector3 = global_transform * Vector3(sx * (width * 0.5 + 0.3), 1.2, 0.0)
		if Obstacles.hit(q, 0.05) >= 0:
			stood = true
			break
	if stood:
		_wall_seen = true
	elif _wall_seen:
		smash(Vector3(0, -1.0, 0))
	elif state != SHUT:
		# never had a wall to check against, and nothing to stand in the way of
		set_process(false)

func _physics_process(delta: float) -> void:
	_angle = move_toward(_angle, _target, _rate * delta)
	for l in _leaves:
		var pivot: Node3D = l[0]
		if is_instance_valid(pivot):
			# each leaf swings its free edge the way it was pushed
			pivot.rotation.y = _angle * _away * float(l[1])
	if is_equal_approx(_angle, _target):
		set_physics_process(false)

# ---------------------------------------------------------------- finding them
## The shut door `who`, standing at `at` and facing `dir`, could kick: in
## front of him and within a leg's reach.
static func facing(at: Vector3, dir: Vector3, reach := 1.6) -> Door:
	var best: Door = null
	var best_d := reach
	var f := Vector3(dir.x, 0.0, dir.z).normalized()
	for d in all:
		var door: Door = d
		if not is_instance_valid(door) or door.state != SHUT:
			continue
		var mid: Vector3 = door.global_position + Vector3(0, 1.0, 0)
		var to: Vector3 = mid - at
		to.y = 0.0
		var dist: float = to.length()
		if dist > best_d + door.width * 0.5 or absf(mid.y - at.y) > 2.0:
			continue
		if dist > 0.05 and to.normalized().dot(f) < 0.55:
			continue
		# across its face, not off the end of it
		var lp: Vector3 = door.global_transform.affine_inverse() * at
		if absf(lp.x) > door.width * 0.5 + 0.4:
			continue
		var d_face: float = absf(lp.z)
		if d_face < best_d:
			best_d = d_face
			best = door
	return best

## Every door within `r` of a blast is off its hinges.
static func blast(at: Vector3, r: float) -> void:
	for d in all.duplicate():
		var door: Door = d
		if is_instance_valid(door) and door.state != GONE \
				and door.global_position.distance_to(at) < r + door.width * 0.5:
			var push: Vector3 = door.global_position - at
			push.y = 0.0
			door.smash(push.normalized() * 6.0 if push.length() > 0.1 else Vector3.UP)

## Whatever `Obstacles` box a mover ran into: if it is a door, the door's
## business. True if it was one, and is no longer in the way.
static func ran_into(id: int, who: Node3D, vel: Vector3, rushing: bool) -> bool:
	if id < 0 or not by_box.has(id):
		return false
	var door: Door = by_box[id]
	if not is_instance_valid(door):
		by_box.erase(id)
		return false
	door.bump(who, vel, rushing)
	return true
