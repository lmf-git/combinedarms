class_name WalkerCover
extends RefCounted
## Taking cover: back to a wall, or down behind something waist high, and
## fighting from there. Split out of `walker.gd`; every walker has one as
## `cover`.
##
## B against something solid puts him into it. In it he moves along it and
## not away from it, and stops where it ends rather than walking out past the
## corner. Behind low cover he is down on a knee.
##
## From it he can:
##   blind-fire -- the trigger without the sights: the weapon goes up over
##     the top of low cover, or out round the corner at the end of a wall,
##     and he stays where he is. It goes roughly where he is looking.
##   pop out -- the sights: up over low cover, or leaned out round the corner
##     at the end of a wall, to aim properly, and back when he lets go.
##
## B again, a jump, or running off it gets him out.

const REACH := 1.5           # how far from a wall B finds it
const GAP := 0.08            # his back off it
## Blind, the most the aim is let be off his body's heading.
const BLIND_TURN := 1.0
const LOW_PROBE := 0.6
var _turn_sign := 0.0       # a low wall is solid at this height over his feet
const HIGH_PROBE := 1.55     # and a high one at this
const EDGE_STEP := 0.42      # how far along it the end is looked for
## Blind fire: how much worse than from the hip.
const BLIND_SPREAD := 3.0
const BLIND_ADD := 0.045

var w: Walker
var active := false
var n := Vector3.ZERO        # out of the wall, towards him
var along := Vector3.ZERO    # along it, to his right as he faces out
var low := false             # waist high: crouched behind it, over it to shoot
## At an end of it: -1 the left (along -along), +1 the right, 0 neither.
var edge := 0
## How far into the pose of each, 0 to 1, for the body and the camera.
var blind_s := 0.0
var pop_s := 0.0
var _off_t := 0.0
var _gone_t := 0.0
## Blind-fire, as asked of the body: x round the side (-1 left, +1 right),
## y over the top.
var pose := Vector2.ZERO
var blind_shots := 0
## Which way his body faces: out from the wall, his back to it, while the
## view -- the aim -- goes round him freely as with ALT. Up on the sights he
## turns to it.
var body_yaw := 0.0

func _init(owner: Walker) -> void:
	w = owner

## B: into the nearest cover, or out of it.
func toggle() -> void:
	if active:
		leave()
		return
	enter()

func leave() -> void:
	if not active:
		return
	active = false
	edge = 0
	pose = Vector2.ZERO
	if low and w.stance == 1:
		w.stance = 0

## The wall or low cover nearest him within reach, if there is one: into it.
func enter() -> bool:
	if w.prone or not w.on_floor or w.swimming or w._trav != "" or w._wall >= 0:
		return false
	var feet: Vector3 = w.global_position
	var best_d := REACH
	var best_id := -1
	var best_car: Tank = null
	_cars = _cars_near(feet)
	for k in 16:
		var a: float = TAU * float(k) / 16.0
		var d := Vector3(-sin(a), 0.0, -cos(a))
		for h in [LOW_PROBE, HIGH_PROBE]:
			var s: float = Walker.BODY_R
			while s < best_d:
				var q: Vector3 = feet + d * s + Vector3(0, h, 0)
				var id: int = Obstacles.hit(q, 0.04)
				if id >= 0 and not Door.by_box.has(id):
					best_d = s
					best_id = id
					best_car = null
					break
				var car: Tank = _car_at(q)
				if car != null:
					best_d = s
					best_id = -1
					best_car = car
					break
				s += 0.1
	if best_id < 0 and best_car == null:
		return false
	if best_car != null:
		n = _car_face(best_car, feet)
	else:
		var f: Dictionary = Obstacles.face_of(best_id, feet)
		n = f["n"]
	along = Vector3(-n.z, 0.0, n.x)
	# how high it is, where he is
	low = not _solid_at(feet, HIGH_PROBE)
	active = true
	body_yaw = w.rotation.y
	_off_t = 0.0
	_gone_t = 0.0
	# back to it
	var p: Vector3 = feet
	for i in 20:
		var q: Vector3 = p - n * 0.05
		if Obstacles.blocks(q, Walker.BODY_R + GAP) >= 0:
			break
		if best_car != null and best_car.hull_distance(q + Vector3(0, LOW_PROBE, 0)) < Walker.BODY_R + GAP:
			break
		p = q
	w.global_position = Vector3(p.x, w.global_position.y, p.z)
	w.vel = Vector3.ZERO
	if low:
		w.stance = 1
	_find_edge()
	return true

## Something solid behind his back at `h` over his feet, from `p`.
func _solid_at(p: Vector3, h: float) -> bool:
	for dd in [0.2, 0.35, 0.55]:
		var q: Vector3 = p - n * (Walker.BODY_R + float(dd)) + Vector3(0, h, 0)
		if Obstacles.hit(q, 0.04) >= 0 or _car_at(q) != null:
			return true
	return false

# ------------------------------------------------------------------ cars
## A car, a truck or an armoured vehicle in one piece is cover as much as a
## wall is: it is not in `Obstacles` (it moves), so its hull is asked of
## directly. A wreck has a box of its own there already.
var _cars: Array = []
var _cars_t := 0.0

func _cars_near(p: Vector3) -> Array:
	var out: Array = []
	if not w.is_inside_tree():
		return out
	for v in w.get_tree().get_nodes_in_group("vehicles"):
		if v is Tank and is_instance_valid(v) and (v as Tank).hold == null \
				and (v as Tank)._wreck_box < 0 \
				and (v as Node3D).global_position.distance_to(p) < 10.0:
			out.append(v)
	return out

## The vehicle whose hull `q` is inside, if any.
func _car_at(q: Vector3) -> Tank:
	for v in _cars:
		if not is_instance_valid(v):
			continue
		var t: Tank = v
		var lq: Vector3 = t.global_transform.affine_inverse() * q
		var b: AABB = t.bounds
		# the hull, not the air between the wheels under it
		var lo_y: float = b.position.y + (b.size.y * 0.18)
		if lq.x > b.position.x and lq.x < b.end.x and lq.z > b.position.z and lq.z < b.end.z \
				and lq.y > lo_y and lq.y < b.end.y:
			return t
	return null

## The side of `t` that `p` is off: out of it, level.
func _car_face(t: Tank, p: Vector3) -> Vector3:
	var lp: Vector3 = t.global_transform.affine_inverse() * p
	var b: AABB = t.bounds
	var c: Vector3 = b.get_center()
	var dx: float = (b.size.x * 0.5) - absf(lp.x - c.x)
	var dz: float = (b.size.z * 0.5) - absf(lp.z - c.z)
	var ln := Vector3(signf(lp.x - c.x), 0, 0) if dx < dz else Vector3(0, 0, signf(lp.z - c.z))
	var wn: Vector3 = t.global_transform.basis * ln
	wn.y = 0.0
	return wn.normalized()

## Does it go on another step along, each way?
func _find_edge() -> void:
	var p: Vector3 = w.global_position
	var h: float = LOW_PROBE if low else HIGH_PROBE
	edge = 0
	if not _solid_at(p + along * EDGE_STEP, h):
		edge = 1
	elif not _solid_at(p - along * EDGE_STEP, h):
		edge = -1

## Each step, with what he asked of his legs (`wish`): only along the wall,
## and not past its end. Returns what he may do.
func tick(wish: Vector3, delta: float) -> Vector3:
	if not active:
		blind_s = move_toward(blind_s, 0.0, delta * 6.0)
		pop_s = move_toward(pop_s, 0.0, delta * 6.0)
		pose = Vector2.ZERO
		return wish
	# out of it: a jump, a sprint off it, or prone
	if w.prone or not w.on_floor or w.swimming:
		leave()
		return wish
	var away: float = wish.dot(n)
	if away > 0.6:
		_off_t += delta
		if _off_t > 0.18:
			leave()
			return wish
	else:
		_off_t = 0.0
	# the cars about, now and then: they come and go
	_cars_t -= delta
	if _cars_t <= 0.0:
		_cars_t = 0.5
		_cars = _cars_near(w.global_position)
	# still something there? Blown down, driven off, or walked off the end of
	var h: float = LOW_PROBE if low else HIGH_PROBE
	if not _solid_at(w.global_position, h) and not _solid_at(w.global_position, LOW_PROBE):
		_gone_t += delta
		if _gone_t > 0.3:
			leave()
			return wish
	else:
		_gone_t = 0.0
	# the face turns under him round a long wall made of many pieces: keep
	# to the one he is against now
	var id: int = Obstacles.hit(w.global_position - n * (Walker.BODY_R + 0.3) + Vector3(0, h, 0), 0.05)
	if id >= 0:
		var f: Dictionary = Obstacles.face_of(id, w.global_position)
		var nn: Vector3 = f["n"]
		if nn.dot(n) > 0.5:
			n = nn
			along = Vector3(-n.z, 0.0, n.x)
	else:
		# a car: it can be pushed round, or drive off (then there is nothing
		# behind him, and he is out of cover above)
		var car: Tank = _car_at(w.global_position - n * (Walker.BODY_R + 0.3) + Vector3(0, LOW_PROBE, 0))
		if car != null:
			var nc: Vector3 = _car_face(car, w.global_position)
			if nc.dot(n) > 0.5:
				n = nc
				along = Vector3(-n.z, 0.0, n.x)
	# low or high where he is now
	low = not _solid_at(w.global_position, HIGH_PROBE)
	_find_edge()
	var aiming: bool = Sim.held(&"ads") or w.hold_ads or w.ads_latched
	var firing: bool = w._trigger()
	# the sights: up out of it, or out round the end
	var pop: bool = aiming and (low or edge != 0)
	pop_s = move_toward(pop_s, 1.0 if pop else 0.0, delta * 6.0)
	# the trigger without them: blind
	var blind: bool = firing and not aiming and (low or edge != 0)
	blind_s = move_toward(blind_s, 1.0 if blind else 0.0, delta * 9.0)
	# at the end of it, round the corner -- low cover too: over the top of
	# it only where there is no end to go round
	# (on the sights, up over low cover wherever he is along it)
	if low:
		w.stance = 0 if pop else 1
	if low and edge == 0:
		pose = Vector2(0.0, blind_s)
	else:
		pose = Vector2(_corner_side(body_yaw) * blind_s, 0.0)
	# along it, and no further than its end
	var go: float = wish.dot(along)
	if (go > 0.0 and edge == 1) or (go < 0.0 and edge == -1):
		go = 0.0
	return along * go

## His body's heading this step: out from the wall, or round to the aim on
## the sights.
func face(delta: float) -> float:
	var out_yaw: float = atan2(-n.x, -n.z)
	var want: float = w.yaw if pop_s > 0.5 else out_yaw
	if blind_s <= 0.05:
		_turn_sign = 0.0
	# Firing blind he turns as far as he must for his arms to reach the
	# weapon pointed where he is looking: with his back square to the wall a
	# rifle aimed back over it was held behind his own head, the arms wrung
	# through it. As near his back to the wall as that allows.
	if blind_s > 0.05 and pop_s <= 0.5:
		var off: float = wrapf(out_yaw - w.yaw, -PI, PI)
		# which way round, kept: aimed straight back over the wall it is a
		# tie, and the kick of every round had him swing from one side to
		# the other
		if _turn_sign == 0.0:
			_turn_sign = signf(off + 1e-4)
		elif signf(off) != _turn_sign and absf(off) > PI - 0.6:
			off -= signf(off) * TAU
		var turned: float = w.yaw + clampf(off, -BLIND_TURN, BLIND_TURN)
		want = lerp_angle(out_yaw, turned, clampf(blind_s * 1.5, 0.0, 1.0))
	body_yaw = lerp_angle(body_yaw, want, clampf(delta * 10.0, 0.0, 1.0))
	return body_yaw

## The trigger is down, without the sights, where there is a way round or
## over: the weapon is on its way out, so nothing should hold it back.
func tick_wants_blind() -> bool:
	if not active or not (low or edge != 0):
		return false
	return w._trigger() and not (Sim.held(&"ads") or w.hold_ads or w.ads_latched)

## How far to lean, for `Walker._animate`: round the end he is at, on the
## sights.
func lean() -> float:
	if not active or low:
		return 0.0
	return _corner_side(w.yaw) * pop_s

## The end he is at, as his own left (-1) or right (+1) the way he is facing
## now: "along the wall" is his right with his back to it and his left
## turned round to look out over it.
func _corner_side(facing: float) -> float:
	if edge == 0:
		return 0.0
	var right := Vector3(cos(facing), 0.0, -sin(facing))
	return signf(right.dot(along * float(edge)) + 1e-4)

## Is a round fired now a blind one?
func blind_now() -> bool:
	return active and blind_s > 0.5 and pop_s < 0.3

## The spread on it.
func blind_spread(s: float) -> float:
	return s * BLIND_SPREAD + BLIND_ADD

## Out round the end on the sights: his feet a little past it.
func pop_offset() -> Vector3:
	if not active or low or edge == 0:
		return Vector3.ZERO
	return along * float(edge) * 0.35 * pop_s
