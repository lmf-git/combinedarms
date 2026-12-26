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
##
## What it looks like and is made of comes from the building (`DoorLook`): boards that splinter,
## a glass one that is seen through and whose pane breaks, a steel one that comes off whole.

const THICK := 0.06
const SWING := deg_to_rad(96.0)
const OPEN_RATE := 2.2          # radians a second, pushed
const BARGE_RATE := 11.0        # flung
## Faster than this into it is a barge, not a push.
const BARGE_SPEED := 4.2

enum { SHUT, OPEN, GONE }

static var by_box: Dictionary = {}
static var all: Array = []
## The same by squares of ground, for whoever asks after those about a place (`near`): a blast, a
## building coming down, a man with his boot up. There are five hundred of them in a town, and all
## five hundred were asked where they were, every time.
const SQUARE := 24.0
static var _squares: Dictionary = {}
var _square := Vector2i.ZERO

var state := SHUT
var look: DoorLook = null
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
## The boards round a street door. They stay in the wall when the door has gone out of it.
var _casing: MeshInstance3D = null
## What rounds have done to a steel one.
var _worn := 0.0

## Hang a door in the opening whose box is `size` across, centred at `mid`
## (both in `frame`), standing on its floor. The thin side of the box is the
## wall it is in.
static func hang(parent: Node, frame: Transform3D, mid: Vector3, size: Vector3, as_a: DoorLook) -> Door:
	var d := Door.new()
	d.look = as_a
	var thin_x: bool = size.x < size.z
	d.width = size.z if thin_x else size.x
	d.height = minf(size.y, TownSet.DOOR_H) - 0.02
	var yaw_l: float = PI * 0.5 if thin_x else 0.0
	var base := Vector3(mid.x, mid.y - size.y * 0.5, mid.z)
	parent.add_child(d)
	d.global_transform = frame * Transform3D(Basis(Vector3.UP, yaw_l), base)
	d.name = "Door"
	d._build()
	if not as_a.inside:
		d._casing = MeshKit.mi(as_a.casing(d.width, d.height, size.x if thin_x else size.z), "Casing")
		d._casing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d._casing.visibility_range_end = 120.0
		d.add_child(d._casing)
	return d

func _build() -> void:
	# two leaves in a wide opening, one in a narrow one
	var n: int = 2 if width > 1.6 else 1
	var leaf_w: float = width / float(n) - (0.004 if n == 2 else 0.012)
	var glass: Rect2 = look.pane(leaf_w, height)
	for i in n:
		var hinge: float = -1.0 if i == 0 else 1.0
		var pivot := Node3D.new()
		pivot.position = Vector3(hinge * width * 0.5, 0.0, 0.0)
		add_child(pivot)
		var cx: float = -hinge * leaf_w * 0.5
		pivot.add_child(MeshKit.mi(look.leaf(leaf_w, height, hinge), "Leaf"))
		if glass.has_area():
			Glass.pane(pivot, Vector3(cx, glass.get_center().y, 0.0), true, glass.size.x * 0.5,
				glass.size.y * 0.5, look.tinted)
		_leaves.append([pivot, hinge, Vector3(cx, height * 0.5, 0.0),
			Vector3(leaf_w, height, THICK + 0.02)])
	var xf := global_transform
	var yaw: float = atan2(-xf.basis.z.x, -xf.basis.z.z)
	box = Obstacles.add_box(xf.origin, width * 0.5, height, THICK * 0.5 + 0.04, yaw)
	Obstacles.set_door(box)
	if look.kind == DoorLook.GLAZED:
		# in the way of whoever comes to it, and of no round and no look: those meet the glass
		Obstacles.set_open(box)
		_glaze()
	else:
		# (a few centimetres of wood, to a round: it was as much masonry)
		Obstacles.set_light(box)
	by_box[box] = self
	all.append(self)
	_square = Vector2i(floori(xf.origin.x / SQUARE), floori(xf.origin.z / SQUARE))
	if not _squares.has(_square):
		_squares[_square] = []
	(_squares[_square] as Array).append(self)

## The glass in its leaves put on file where it is now, shut or swung open: while it swings no
## round finds it.
func _glaze() -> void:
	for l in _leaves:
		var pivot: Node3D = l[0]
		var g: Node3D = pivot.get_node_or_null(^"Pane")
		if g != null and not g.is_queued_for_deletion():
			var xf: Transform3D = g.global_transform
			var size: Vector2 = look.pane((l[3] as Vector3).x, height).size
			Glass.put_up(g, xf.origin, xf.basis.z.normalized(), xf.basis.x.normalized(), size.x * 0.5, size.y * 0.5)

func _exit_tree() -> void:
	_clear_box()
	if look.kind == DoorLook.GLAZED and is_instance_valid(Sim):
		Glass.let_go(self)
	all.erase(self)
	_unfile()

func _unfile() -> void:
	var here: Array = _squares.get(_square, [])
	here.erase(self)
	if here.is_empty():
		_squares.erase(_square)

## Every door still hanging that may be within `r` of `at` on the flat, and no more than a square
## or two of others.
static func near(at: Vector3, r: float) -> Array[Door]:
	var out: Array[Door] = []
	var a := Vector2i(floori((at.x - r) / SQUARE), floori((at.z - r) / SQUARE))
	var b := Vector2i(floori((at.x + r) / SQUARE), floori((at.z + r) / SQUARE))
	# (a reach of half the town: those there are, and not the squares it has)
	var wide: bool = (b.x - a.x + 1) * (b.y - a.y + 1) > _squares.size()
	for sq: Vector2i in _squares.keys() if wide else _around(a, b):
		if wide and (sq.x < a.x or sq.x > b.x or sq.y < a.y or sq.y > b.y):
			continue
		for d in _squares[sq]:
			if is_instance_valid(d) and (d as Door).state != GONE:
				out.append(d)
	return out

static func _around(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			if _squares.has(Vector2i(i, j)):
				out.append(Vector2i(i, j))
	return out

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
	if look.kind == DoorLook.GLAZED:
		Glass.let_go(self)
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
## takes; how many go across and up a leaf. A steel one is not splintered: it
## is holed, and hangs there until its hinges have had enough, `STEEL_HP` a
## leaf.
const BOARD_HP := 55.0
const STEEL_HP := 900.0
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
	if look.metal():
		TownSet.chips(world, at - dir * 0.04, -dir, look.scrap(), 2, 0.015, 0.05)
		Sfx.play_at(world, "clink", at, -4.0, randf_range(0.55, 0.75), 70.0)
	else:
		TownSet.chips(world, at - dir * 0.04, -dir, look.scrap(), 2, 0.03, 0.12)
		Sfx.play_at(world, "impact_soft", at, -8.0, randf_range(1.2, 1.5), 60.0)
	if look.kind == DoorLook.STEEL:
		_worn += dmg
		if _worn >= STEEL_HP * float(_leaves.size()):
			smash(dir * 2.5)
		return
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

## A leaf broken up into its boards (`DoorLook.pieces`), each drawn by itself:
## the whole leaf it was goes.
func _split(l: Array) -> void:
	var pivot: Node3D = l[0]
	for c in pivot.get_children():
		if c.name == "Leaf":
			c.queue_free()
	var boards: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(global_position.x * 10.0), roundi(global_position.z * 10.0), int(l[1])))
	for b in look.pieces((l[3] as Vector3).x, height, float(l[1])):
		var mid: Vector3 = b[0]
		var mi := MeshKit.mi(Effects.unit_box(), "Board")
		mi.material_override = look.scrap()
		mi.scale = b[1]
		# a little ragged at its edges, not a cut tile
		mi.position = mid + Vector3(rng.randf_range(-0.012, 0.012), rng.randf_range(-0.02, 0.02), 0.0)
		mi.cast_shadow = _shadow()
		pivot.add_child(mi)
		boards.append([mi, true, BOARD_HP, mid, b[1]])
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
	# (the size of it is the board's own: that stays on it)
	d.global_transform = Transform3D(keep.basis.orthonormalized(), keep.origin)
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
## goes in pieces, not as a board; a boot takes it off whole, and a steel one
## goes whole whatever took it off.
func smash(push: Vector3) -> void:
	if state == GONE:
		return
	state = GONE
	if look.kind == DoorLook.GLAZED:
		_glaze_again()
		Glass.shatter_on(self)
	if push.length() > 3.0 and look.kind != DoorLook.STEEL:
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
			if c.is_queued_for_deletion():
				continue               # (its glass)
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
	if _casing == null:
		queue_free()
		return
	# the frame it hung in is still in the wall, for as long as the wall is there (`_look_at_wall`)
	for l in _leaves:
		if is_instance_valid(l[0]):
			(l[0] as Node).queue_free()
	_leaves.clear()
	_unfile()
	set_physics_process(false)

## A door that is swinging has its glass off the file (`_open_from`): on it again, to be broken.
func _glaze_again() -> void:
	if is_physics_processing():
		_glaze()

## Gone with no show: inside a piece of building that is drawn falling as
## one (`BuildingShell._topple`), where nobody would see it go.
func remove_quietly() -> void:
	if state == GONE:
		return
	state = GONE
	_clear_box()
	if look.kind == DoorLook.GLAZED:
		Glass.let_go(self)
	queue_free()

func _ready() -> void:
	set_physics_process(false)

## The wall it hangs in, beside the opening, as it has been seen standing: 1, on
## its -x side, and 2, on the other. Once what a leaf hangs on is not there any
## more, nor is the door; nor when there is none left on either side.
var _wall_seen := 0

func _look_at_wall() -> void:
	if state == GONE:
		if _casing != null and _wall_seen & ~_walls() != 0:
			queue_free()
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
					if c.name != "Pane":
						(c as GeometryInstance3D).cast_shadow = _shadow()
	var stands: int = _walls()
	var hung_on: int = 3 if _leaves.size() > 1 else 1
	if _wall_seen & ~stands & hung_on != 0 or (_wall_seen != 0 and stands == 0):
		smash(Vector3(0, -1.0, 0))
		if _casing != null:
			queue_free()
	_wall_seen |= stands

## On which sides of it there is a wall now, as `_wall_seen` has it.
func _walls() -> int:
	var stands := 0
	for side: int in [1, 2]:
		var q: Vector3 = global_transform * Vector3((width * 0.5 + 0.3) * (-1.0 if side == 1 else 1.0), 1.2, 0.0)
		if Obstacles.hit(q, 0.05) >= 0:
			stands |= side
	return stands

func _shadow() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shades else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static var _looks := 0.0
static var _next := 0

## Every door's wall looked at about once a second, a few of them a frame. Each
## had a clock of its own to say when, and there are five hundred doors in a
## town: five hundred clocks wound every frame to look at eight walls.
## (Never more than `AT_ONCE`, however long the last frame was: time made up for in the next
## one made that long as well.)
const AT_ONCE := 12.0
static func look_round(delta: float) -> void:
	_looks = minf(_looks + delta * float(all.size()), minf(float(all.size()), AT_ONCE))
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
		if look.kind == DoorLook.GLAZED:
			_glaze()

# ---------------------------------------------------------------- finding them
## The shut door `who`, standing at `at` and facing `dir`, could kick: in
## front of him and within a leg's reach.
static func facing(at: Vector3, dir: Vector3, reach := 1.6) -> Door:
	var best: Door = null
	var best_d := reach
	var f := Vector3(dir.x, 0.0, dir.z).normalized()
	for door in near(at, reach + 2.0):
		if door.state != SHUT:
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
## reaches. Every building near it asks.
static var _asked := [-1, Vector3.ZERO, 0.0]

## Every door within `r` of a blast is off its hinges.
static func blast(at: Vector3, r: float) -> void:
	var tick: int = Engine.get_physics_frames()
	if int(_asked[0]) == tick and (_asked[1] as Vector3) == at and float(_asked[2]) >= r:
		return
	_asked = [tick, at, r]
	for door in near(at, r + 2.0):
		if door.global_position.distance_to(at) < r + door.width * 0.5:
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
