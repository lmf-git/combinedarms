class_name TankKiller
extends RefCounted
## How a man's missile for armour flies and sees (the Javelin's `WeaponSpec` entry). A
## small charge throws it out of the tube, its motor lights once it is clear of him,
## and then it goes one of two ways: up, and down onto the roof, where a tank is thin
## all over; or straight at it (`Missile.direct`), for one under a bridge or in a
## garage, or too near to come down on.
##
## What it steers by is a picture of what it was shown. Cover that for longer than
## `HOLD` -- the smoke out of the tank's own dischargers does (`TankSmoke`), or a house
## it has driven behind -- and it has lost it: it goes on to where it last saw it, and
## wide of that.
##
## A part of `Missile`, as `MissileBus` is: any round with a `direct` in its entry has one
## (`tank_killer`).

## How steeply it goes up, how steeply it comes down, and how high at most.
const CLIMB := deg_to_rad(42.0)
const DIVE := deg_to_rad(62.0)
const CEILING := 130.0
## Nearer than this there is no room to go over: it goes straight in.
const NEAR := 45.0
## The fastest its nose comes round, on the jet of its own motor.
const RATE := 2.4
## How long it can go without seeing what it is after.
const HOLD := 0.4
const LOOK := 0.08

## What it can be shown: a vehicle with somebody in it, a landing craft, and what
## stands on the ground and is not a man.
static func takes(n: Node) -> bool:
	if n is Tank:
		var t := n as Tank
		return not t.is_civil() or t.manned() or t.has_meta(&"net_unit") or t.has_meta(&"net_id")
	return n is LandingCraft or (n is GroundTarget and (n as GroundTarget).kind != "manpads")

var ms: Missile
## Going over the top: said at the start, and given up if there is no room for it.
var over := true
## Turned over, and on its way down.
var diving := false
## How fast it is let go: no faster than it can still come round in the room there is.
var _fast := 140.0
## The way out of the tube, and how far along it the way up is clear.
var _out := Vector3.FORWARD
var _clear := 0.0
var _look_t := 0.0
var _blind := 0.0
var _seen := true
## Where it was when it was last seen, and how it was going.
var _at := Vector3.INF
var _going := Vector3.ZERO

func _init(round_of: Missile) -> void:
	ms = round_of
	var from: Vector3 = ms._start_xf.origin
	_out = ms._axis
	over = not ms.direct
	var far: float = float(ms.ws["range"])
	if is_instance_valid(ms.target):
		_at = _point_on(ms.target)
		far = Vector2(_at.x - from.x, _at.z - from.z).length()
		_way_up(from, far)
	_fast = clampf(36.0 + far * 0.34, 50.0, float(ms.ws["ref_speed"]))
	if not over:
		# (a copy: the table is everybody's)
		ms.ws = ms.ws.duplicate()
		ms.ws["damage"] = float(ms.ws["direct"])

## Whether there is a way up at all, and how far out of the tube it begins: past the
## window he is firing from, or the awning in front of the shop.
func _way_up(from: Vector3, far: float) -> void:
	if not over:
		return
	var flat := Vector3(_at.x - from.x, 0.0, _at.z - from.z)
	if far < NEAR:
		over = false
		return
	var up: Vector3 = flat.normalized() * cos(CLIMB) + Vector3(0.0, sin(CLIMB), 0.0)
	for s: float in [3.0, 6.0, 10.0, 16.0]:
		var p: Vector3 = from + _out * s
		if Obstacles.segment(from, p) < 1.0:
			break
		if Obstacles.segment(p, p + up * minf(far * 0.5, 50.0)) >= 1.0:
			_clear = s
			return
	over = false

## Where on it to arrive: the middle of the roof, or of the side.
func _point_on(n: Node3D) -> Vector3:
	var up := 1.2
	if n is Tank:
		var b: AABB = (n as Tank).bounds
		up = clampf(b.position.y + b.size.y * (0.85 if over else 0.45), 0.5, 2.6)
	return n.global_position + n.global_basis.y.normalized() * up

static func _pace_of(n: Node3D) -> Vector3:
	return n.get("linear_velocity") if "linear_velocity" in n else Vector3.ZERO

func guide(delta: float) -> void:
	var fast: float = maxf(ms.vel.length(), 1.0)
	if fast >= _fast:
		ms._burnt = true
	var mark: Vector3 = _follow(delta, fast)
	if mark == Vector3.INF:
		return
	var here: Vector3 = ms.global_position
	var to: Vector3 = mark - here
	var off: float = Vector2(to.x, to.z).length()
	var ahead: Vector3 = Vector3(to.x, 0.0, to.z) / maxf(off, 0.01)
	var turn: float = minf(float(ms.ws["max_g"]) * 9.81 / fast, RATE)
	var want: Vector3 = to.normalized()
	if over and not diving:
		var up: float = asin(clampf(ms.vel.y / fast, -1.0, 1.0))
		var r: float = fast / turn
		# The way down begins where the turn onto it does: this far before the corner
		# the two lines would make.
		var corner: float = r * tan(clampf((up + DIVE) * 0.5, 0.0, 1.3))
		diving = off - corner * cos(up) <= (corner * sin(up) - to.y) / tan(DIVE)
		if diving:
			pass
		elif here.distance_to(ms._start_xf.origin) < _clear:
			want = _out
		elif CEILING + to.y > r * (1.0 - cos(maxf(up, 0.0))):
			want = ahead * cos(CLIMB) + Vector3(0.0, sin(CLIMB), 0.0)
		else:
			want = ahead
	ms._axis = _turned(ms._axis, want, RATE * delta)
	ms.vel = _turned(ms.vel / fast, want, turn * delta) * fast

static func _turned(a: Vector3, b: Vector3, most: float) -> Vector3:
	var ang: float = a.angle_to(b)
	if ang <= most:
		return b
	var axis: Vector3 = a.cross(b)
	if axis.length_squared() < 1e-9:
		axis = Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT
	return a.rotated(axis.normalized(), most).normalized()

## Where to steer for: what it is after, led by as far as that will have gone; or where
## that was last seen.
func _follow(delta: float, fast: float) -> Vector3:
	var after: Node3D = ms.target if is_instance_valid(ms.target) else null
	if after == null:
		ms.target = null
		return ms._last_aim
	if after.has_method("is_alive") and not after.is_alive():
		ms._last_aim = _point_on(after)
		ms.target = null
		return ms._last_aim
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = LOOK
		_seen = _sees(_point_on(after))
	if _seen:
		_blind = 0.0
		_at = _point_on(after)
		_going = _pace_of(after)
	else:
		_blind += delta
		_at += _going * delta
		if _blind > HOLD:
			_lose(after)
			return ms._last_aim
	ms._last_aim = _at
	return _at + _going * minf(ms.global_position.distance_to(_at) / fast, 4.0)

func _sees(p: Vector3) -> bool:
	return Firearm.can_see(ms.global_position, p) and Sim.line_of_sight(ms.global_position, p)

func _lose(after: Node3D) -> void:
	ms.target = null
	ms._last_aim = _at
	if not (after is Tank):
		return
	ms._last_aim = wide_of(ms, after as Tank, _at)
	var smoke: bool = SmokeScreen.blocks(ms.global_position, _at)
	if smoke:
		(after as Tank).smoke.lost()
	if not ms.harmless and ms.shooter is Walker:
		Sim.report("LOCK LOST — %s" % ("it is in smoke" if smoke else "it is out of sight"), Sim.Ev.BAD)

## Where a round that can no longer see the tank it was after comes down: on the ground
## beside where that was, further out the further off it was when it lost it. The same
## side on every machine, for each flies its own picture of the round.
static func wide_of(m: Missile, t: Tank, last: Vector3) -> Vector3:
	var from: Vector3 = m.global_position
	var way := Vector3(last.x - from.x, 0.0, last.z - from.z).normalized()
	var o: Vector3 = m._start_xf.origin
	var side: float = 1.0 if posmod(int(floorf(o.x) + floorf(o.z)), 2) == 0 else -1.0
	var b: AABB = t.bounds
	var out: float = Vector2(b.size.x, b.size.z).length() * 0.5 + 3.0 \
		+ minf(from.distance_to(last) * 0.03, 7.0)
	var p: Vector3 = last + way.cross(Vector3.UP) * side * out
	p.y = Sim.height_under(p.x, last.y + 1.0, p.z)
	return p

## Has it met anything on the way from `from` to `to`? On the metal and not near it: what
## it does, it does by touching. Whatever enemy vehicle is in its way, not only the one
## it was sent at.
func met(from: Vector3, to: Vector3) -> bool:
	Sim.hit_scan()
	var pos: PackedVector3Array = Sim.hit_pos
	var best := 2.0
	var what: Node = null
	for i in pos.size():
		if pos[i].distance_squared_to(to) > 400.0:
			continue
		var n: Variant = Sim.hit_nodes[i]
		if not is_instance_valid(n) or n == ms.shooter or (Sim.hit_team[i] == ms.team and n != ms.target):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var at := 2.0
		if n is Tank:
			var c: Array = (n as Tank).hull_cross(from, to)
			if not c.is_empty():
				at = float(c[0])
		else:
			var mid: Vector3 = (n as Node3D).global_position
			var near: Vector3 = Geometry3D.get_closest_point_to_segment(mid, from, to)
			if near.distance_to(mid) < (n.hit_radius() if n.has_method("hit_radius") else 3.0):
				at = from.distance_to(near) / maxf(from.distance_to(to), 0.001)
		if at < best:
			best = at
			what = n
	if what == null:
		return false
	ms.global_position = from.lerp(to, clampf(best, 0.0, 1.0))
	ms._hit(what, 0.0)
	return true
