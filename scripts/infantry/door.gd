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
## Whether its leaves throw a shadow just now: see `_look_at_wall`.
var _shades := true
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
		var knob := MeshKit.mi(MeshKit.finish(kt, _mat_dark), "Handle")
		knob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		knob.visibility_range_end = 90.0
		pivot.add_child(knob)
		_leaves.append([pivot, hinge, Vector3(cx, height * 0.5, 0.0),
			Vector3(leaf_w, height, THICK + 0.02)])
	var xf := global_transform
	var yaw: float = atan2(-xf.basis.z.x, -xf.basis.z.z)
	box = Obstacles.add_box(xf.origin, width * 0.5, height, THICK * 0.5 + 0.04, yaw)
	Obstacles.set_door(box)
	# (a few centimetres of wood, to a round: it was as much masonry)
	Obstacles.set_light(box)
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

# ---------------------------------------------------------------- shot through
## A leaf is a panel door: a grid of boards that rounds splinter and knock
## out one at a time (`_split`, the first round that bites). What a board
## takes; how many go across and up a leaf.
const BOARD_HP := 55.0
const COLS := 3
const ROWS := 6
## Past this share of its boards gone, a leaf is no longer a door: what is
## left of it hangs off in pieces and the doorway is open.
const GONE_AT := 0.5

## A round has hit box `id` at `at`, going `dir`, for `dmg`: if it is a
## shut door, it is splintered. Returns whether it was one.
static func shot(id: int, at: Vector3, dir: Vector3, dmg: float) -> bool:
	if id < 0 or not by_box.has(id):
		return false
	var door: Door = by_box[id]
	if not is_instance_valid(door):
		by_box.erase(id)
		return false
	if DamageSync.live():
		var w: Array = door._where()
		if not w.is_empty():
			var inv: Transform3D = door.global_transform.affine_inverse()
			DamageSync.push(["d", w[0], w[1], w[2], inv * at, inv.basis * dir, dmg])
	door._hit(at, dir, dmg)
	return true

## Which town it is in, and where it stands from the middle: its name on
## every machine (`DamageSync`).
func _where() -> Array:
	var t: TownSet = null
	for s in TownSet.live:
		if is_instance_valid(s) and (s as TownSet).is_ancestor_of(self):
			t = s
	if t == null:
		return []
	var p: Vector3 = global_position
	return [t.key(), Vector2(p.x - t.centre.x, p.y), Vector2(p.z - t.centre.y, 0.0)]

## A round into a door on another machine.
static func shot_remote(town: String, ox: Vector2, oz: Vector2, lat: Vector3, ldir: Vector3, dmg: float) -> void:
	for d in all:
		if not is_instance_valid(d):
			continue
		var w: Array = (d as Door)._where()
		if w.is_empty() or String(w[0]) != town:
			continue
		if (w[1] as Vector2).distance_to(ox) < 0.05 and (w[2] as Vector2).distance_to(oz) < 0.05:
			var door: Door = d
			door._hit(door.global_transform * lat, door.global_transform.basis * ldir, dmg)
			return

func _hit(at: Vector3, dir: Vector3, dmg: float) -> void:
	if state == GONE:
		return
	var world: Node = get_tree().current_scene
	TownSet.chips(world, at - dir * 0.04, -dir, _mat, 2, 0.03, 0.12)
	Sfx.play_at(world, "impact_soft", at, -8.0, randf_range(1.2, 1.5), 60.0)
	# the leaf it went into: the nearer pivot's
	var best: Array = []
	var bd := INF
	for l in _leaves:
		var pivot: Node3D = l[0]
		if not is_instance_valid(pivot):
			continue
		var lp: Vector3 = pivot.global_transform.affine_inverse() * at
		var d: float = absf(lp.x - (l[2] as Vector3).x)
		if d < bd:
			bd = d
			best = l
	if best.is_empty():
		return
	if best.size() < 5:
		_split(best)
	var lp2: Vector3 = (best[0] as Node3D).global_transform.affine_inverse() * at
	var boards: Array = best[4]
	# the board it went into, and a little to those round it
	var near_i := -1
	var near_d := INF
	for bi in boards.size():
		var b: Array = boards[bi]
		if not bool(b[1]):
			continue
		var d2: float = Vector2(lp2.x, lp2.y).distance_squared_to(Vector2((b[3] as Vector3).x, (b[3] as Vector3).y))
		if d2 < near_d:
			near_d = d2
			near_i = bi
	if near_i < 0:
		return
	for bi in boards.size():
		var b2: Array = boards[bi]
		if not bool(b2[1]):
			continue
		var reach: float = (b2[3] as Vector3).distance_to((boards[near_i][3] as Vector3))
		var share: float = 1.0 if bi == near_i else (0.25 if reach < 0.6 else 0.0)
		if share <= 0.0:
			continue
		b2[2] = float(b2[2]) - dmg * share
		# splintered: darker, and knocked a little askew
		var mi: MeshInstance3D = b2[0]
		var hurt: float = 1.0 - clampf(float(b2[2]) / BOARD_HP, 0.0, 1.0)
		mi.rotation = Vector3(randf_range(-0.04, 0.04), 0.0, randf_range(-0.05, 0.05)) * hurt
		if float(b2[2]) <= 0.0:
			_knock(b2, dir * 2.5)
	_check_gone(dir)

## A leaf broken up into its boards, each its own mesh: the whole leaf it was
## drawn as goes.
func _split(l: Array) -> void:
	var pivot: Node3D = l[0]
	for c in pivot.get_children():
		if c.name == "Leaf":
			c.queue_free()
	var size: Vector3 = l[3]
	var cx: float = (l[2] as Vector3).x
	var bw: float = size.x / float(COLS)
	var bh: float = height / float(ROWS)
	var boards: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(global_position.x * 10.0), roundi(global_position.z * 10.0), int(l[1])))
	for r in ROWS:
		for c in COLS:
			var mid := Vector3(cx - size.x * 0.5 + bw * (float(c) + 0.5), bh * (float(r) + 0.5), 0.0)
			var st := MeshKit.begin()
			# a board, a little ragged at its edges, not a cut tile
			var j := Vector3(rng.randf_range(-0.012, 0.012), rng.randf_range(-0.02, 0.02), 0.0)
			MeshKit.box(st, Vector3(bw - 0.004, bh - 0.004, THICK + (0.02 if r in [1, 4] else 0.0)), j)
			var mi := MeshKit.mi(MeshKit.finish(st, _mat), "Board")
			mi.position = mid
			mi.cast_shadow = _shadow()
			pivot.add_child(mi)
			boards.append([mi, true, BOARD_HP, mid, Vector3(bw, bh, THICK)])
	l.append(boards)

## One board out, thrown along `push`.
func _knock(b: Array, push: Vector3) -> void:
	b[1] = false
	var mi: MeshInstance3D = b[0]
	if not is_instance_valid(mi):
		return
	var world: Node = get_tree().current_scene
	if world == null or not Effects.seen(mi.global_position, 0.4) \
			or world.get_tree().get_node_count_in_group("wreckage") >= TownSet.PIECE_BUDGET:
		mi.queue_free()
		return
	var keep: Transform3D = mi.global_transform
	var d := Effects.Debris.new()
	mi.get_parent().remove_child(mi)
	mi.position = Vector3.ZERO
	mi.rotation = Vector3.ZERO
	d.add_child(mi)
	d.add_to_group("wreckage")
	world.add_child(d)
	d.global_transform = keep
	d.vel = push + Vector3(randf_range(-0.8, 0.8), randf_range(0.5, 1.8), randf_range(-0.8, 0.8))
	d.spin = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	d.lie = b[4]
	d.rest_offset = THICK * 0.5
	d.life = 60.0

## Enough boards gone that it no longer shuts anything: the doorway's open,
## and what is left of it comes down board by board.
func _check_gone(dir: Vector3) -> void:
	var n := 0
	var out := 0
	for l in _leaves:
		if l.size() < 5:
			n += COLS * ROWS
			continue
		for b in (l[4] as Array):
			n += 1
			if not bool(b[1]):
				out += 1
	if float(out) / float(maxi(n, 1)) >= GONE_AT:
		smash(dir * 1.5)

## Off its hinges, thrown along `push`. Hard enough -- a blast, a car -- and it
## goes in pieces, not as a board; a boot takes it off whole.
func smash(push: Vector3) -> void:
	if state == GONE:
		return
	state = GONE
	if push.length() > 3.0:
		for l in _leaves:
			if l.size() < 5 and is_instance_valid(l[0]):
				_split(l)
	for l in _leaves:
		if l.size() >= 5:
			for b in (l[4] as Array):
				if bool(b[1]):
					_knock(b, push * randf_range(0.5, 1.1))
	if is_inside_tree():
		TownSet.scar_at(global_position)
	_clear_box()
	var world: Node = get_tree().current_scene
	Sfx.play_at(world, "impact_hard", global_position + Vector3(0, 1.1, 0), -2.0,
		randf_range(0.85, 1.05), 120.0)
	Effects.dust(world, global_position + Vector3(0, 1.0, 0), 0.9)
	for l in _leaves:
		var pivot: Node3D = l[0]
		if not is_instance_valid(pivot) or l.size() >= 5:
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

## Gone with no show: inside a piece of building that is drawn falling as
## one (`BuildingShell._topple`), where nobody would see it go.
func remove_quietly() -> void:
	if state == GONE:
		return
	state = GONE
	_clear_box()
	queue_free()

func _ready() -> void:
	set_physics_process(false)

## The wall it hangs in, beside the opening, as it has been seen standing: 1, on
## its -x side, and 2, on the other. Once what a leaf hangs on is not there any
## more, nor is the door; nor when there is none left on either side.
var _wall_seen := 0

func _look_at_wall() -> void:
	if state == GONE:
		return
	# Shut, its shadow is what keeps the sun off the floor behind it, for whoever
	# is near enough to see that floor. Every door in the town threw one, and they
	# were a third of all there was to draw into the sun's shadows.
	var shades: bool = Effects.px(global_position, height) > 24.0
	if shades != _shades:
		_shades = shades
		for l in _leaves:
			if is_instance_valid(l[0]):
				for c in (l[0] as Node).get_children():
					if c.name != "Handle":
						(c as GeometryInstance3D).cast_shadow = _shadow()
	var stands := 0
	for side: int in [1, 2]:
		var q: Vector3 = global_transform * Vector3((width * 0.5 + 0.3) * (-1.0 if side == 1 else 1.0), 1.2, 0.0)
		if Obstacles.hit(q, 0.05) >= 0:
			stands |= side
	var hung_on: int = 3 if _leaves.size() > 1 else 1
	if _wall_seen & ~stands & hung_on != 0 or (_wall_seen != 0 and stands == 0):
		smash(Vector3(0, -1.0, 0))
	_wall_seen |= stands

func _shadow() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shades else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static var _looks := 0.0
static var _next := 0

## Every door's wall looked at about once a second, a few of them a frame. Each
## had a clock of its own to say when, and there are five hundred doors in a
## town: five hundred clocks wound every frame to look at eight walls.
static func look_round(delta: float) -> void:
	_looks = minf(_looks + delta * float(all.size()), float(all.size()))
	while _looks >= 1.0:
		_looks -= 1.0
		_next = (_next + 1) % all.size()
		(all[_next] as Door)._look_at_wall()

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

## The last blast the doors were asked about: the tick, where, and how far it
## reaches. Every building near it asks, and there are five hundred doors in a town.
static var _asked := [-1, Vector3.ZERO, 0.0]

## Every door within `r` of a blast is off its hinges.
static func blast(at: Vector3, r: float) -> void:
	var tick: int = Engine.get_physics_frames()
	if int(_asked[0]) == tick and (_asked[1] as Vector3) == at and float(_asked[2]) >= r:
		return
	_asked = [tick, at, r]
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
