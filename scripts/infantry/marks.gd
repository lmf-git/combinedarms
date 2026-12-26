class_name Marks
extends Node
## What somebody on your side has pointed at: a place, one of theirs, or where a
## fire team has been sent. It is on the glass of everybody on the side, on the
## compass and on the maps (`MarksHud`).
##
## J on foot or driving, or the side button of the mouse, marks whatever is in the
## middle of the view. One of theirs stays marked for a few seconds wherever he
## goes, and the side's own men hear of him as they do from one another
## (`CqbMatch.contact`). Held down it is an order: the men of your own fire team
## go there and keep it (`CqbMatch.order`) until they are sent somewhere else, or
## called back by being shown the ground at your feet.
##
## In a session it is the pointing that is sent and not what came of it: a kind and
## a place. Which of theirs is standing there every machine finds out for itself,
## and only the host, who has the men, gives them the order.

## (NOBODY only ever goes over the wire: there was nobody to give the order to.)
enum { PLACE, FOE, ORDER, NOBODY }

## How long each of them lasts, in seconds; an order until it is called off.
const LASTS := [40.0, 9.0, 1.0e9]
## The key held this long is an order. (As long as the detonator's: `WalkerArms`.)
const HOLD := 0.35
## How far off a man, and anything bigger, is made out with the naked eye.
const SEES_MAN := 450.0
const SEES_HULL := 2500.0
## How far from the middle of the view one of theirs can be and still be what was
## meant, in degrees, with the naked eye.
const OFF := 1.6
## How far away a place can be marked.
const REACH := 5000.0
## An order given this close to one's own feet is "to me".
const AT_FEET := 5.0
## The most of theirs marked at a time: past that the oldest goes.
const FOES := 8
## And so many more that something up in the air has seen (`seen`).
const FROM_ABOVE := 16

class Mark:
	var kind := 0
	var at := Vector3.ZERO
	var left := 0.0
	## Whose it is: the number of a player in the session, and his name.
	var by := 1
	var who := ""
	## What it is on, and how far over the middle of that it is drawn.
	var on: Node3D = null:
		get:
			return on if is_instance_valid(on) else null
	var over := 0.0
	## Something of ours in the air has seen it, and nobody has pointed at it.
	var above := false

	func where() -> Vector3:
		var o: Node3D = on
		if o == null:
			return at
		return o.get_global_transform_interpolated().origin + Vector3(0.0, over, 0.0)

static var all: Array[Mark] = []
static var _held := -1.0
## The last tick it was asked about.
static var _asked := -10

func _exit_tree() -> void:
	all.clear()

func _process(delta: float) -> void:
	for i in range(all.size() - 1, -1, -1):
		var m: Mark = all[i]
		m.left -= delta
		if m.left <= 0.0 or (m.kind == FOE and not _stands(m.on)):
			all.remove_at(i)

static func _stands(n: Node3D) -> bool:
	return n != null and n.is_inside_tree() and (not n.has_method("is_alive") or bool(n.call("is_alive")))

## This player's number in the session; 1 without one.
static func me() -> int:
	return Sim.net.my_id if Sim.net != null and Sim.net.active else 1

## The key, for whoever is looking through `eye` with his feet at `feet`: every tick.
static func key(eye: Camera3D, feet: Vector3, delta: float) -> void:
	var now: int = Engine.get_physics_frames()
	if now - _asked > 1:
		# just back on his feet: a key that is down already was for something else
		# (J is how he got up from a gunship's guns)
		_held = HOLD if Sim.held(&"mark") else -1.0
	_asked = now
	if Sim.held(&"mark"):
		var was: float = maxf(_held, 0.0)
		_held = was + delta
		if was < HOLD and _held >= HOLD:
			_point(eye, feet, true)
		return
	if _held >= 0.0 and _held < HOLD:
		_point(eye, feet, false)
	_held = -1.0

static func _point(eye: Camera3D, feet: Vector3, order: bool) -> void:
	# riding a round: the middle of the screen is not where he is looking
	if not is_instance_valid(eye) or not eye.current:
		return
	var dir: Vector3 = -eye.global_transform.basis.z
	# over his shoulder: from beside him, not from behind him
	var from: Vector3 = eye.global_position
	from += dir * maxf((feet + Vector3(0.0, 1.5, 0.0) - from).dot(dir), 0.0)
	# (what he sees through a scope is nearer than his own view of it is)
	var foe: Node3D = _along(from, dir, float(eye.get_meta(&"look_fov", eye.fov)))
	var at: Vector3 = foe.global_position if foe != null else place(from, dir)
	if at == Vector3.INF:
		Sim.report("nothing there to point at", Sim.Ev.INFO)
		return
	var kind: int = FOE if foe != null else PLACE
	if order:
		kind = ORDER
		if at.distance_to(feet) < AT_FEET:
			at = Vector3.INF
	Sfx.play_ui((Engine.get_main_loop() as SceneTree).current_scene, "clink", -14.0, 1.6)
	if Sim.net != null and Sim.net.active:
		Sim.net.send_mark(kind, at)
		# the men are the host's: an order is one once he says so
		if kind == ORDER and not Sim.net.is_host:
			return
	take(kind, at, me(), 0, foe)

## The place in the middle of the view: the wall or the ground, or INF for the sky.
static func place(from: Vector3, dir: Vector3) -> Vector3:
	var at: Vector3 = Sim.ground_along(from, dir, REACH)
	var to: Vector3 = at if at != Vector3.INF else from + dir * REACH
	var wall: float = Obstacles.segment(from, to)
	if wall < 1.0:
		# this side of it: somewhere a man can be sent to
		return from.lerp(to, wall) - dir * 0.6
	return at

## Which of theirs is meant by the middle of the view, if any: the one nearest to
## it of those that can be seen. Glasses and scopes see further, and finer.
static func _along(from: Vector3, dir: Vector3, fov: float) -> Node3D:
	Sim.hit_scan()
	var power: float = Walker.BASE_FOV / maxf(fov, 1.0)
	var slack: float = tan(deg_to_rad(OFF / power))
	var found: Array = []
	for k in Sim.man_nodes.size():
		if Sim.man_team[k] == 1:
			_weigh(found, Sim.man_nodes[k], Sim.man_pos[k] + Vector3(0.0, 1.1, 0.0), 0.5,
				SEES_MAN * power, from, dir, slack)
	for k in Sim.hit_nodes.size():
		if Sim.hit_team[k] == 1 and not (Sim.hit_nodes[k] as Node).is_in_group("no_lock"):
			_weigh(found, Sim.hit_nodes[k], Sim.hit_pos[k], Sim.hit_rad[k] * 0.7,
				SEES_HULL * power, from, dir, slack)
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for f: Array in found:
		var p: Vector3 = f[2]
		if Firearm.can_see(from, p) and Sim.line_of_sight(from, p):
			return f[1]
	return null

static func _weigh(found: Array, n: Node3D, p: Vector3, r: float, sees: float, from: Vector3,
		dir: Vector3, slack: float) -> void:
	var out: float = (p - from).dot(dir)
	if out < 1.0 or out > sees:
		return
	var off: float = (from + dir * out).distance_to(p) / (r + out * slack)
	if off < 1.0:
		found.append([off, n, p])

## The nearest of theirs to where somebody else on the side said one was.
static func _near(at: Vector3) -> Node3D:
	Sim.hit_scan()
	var best: Node3D = null
	var best_d := 8.0
	for k in Sim.man_nodes.size():
		var d: float = Sim.man_pos[k].distance_to(at)
		if Sim.man_team[k] == 1 and d < best_d:
			best_d = d
			best = Sim.man_nodes[k]
	for k in Sim.hit_nodes.size():
		var d: float = Sim.hit_pos[k].distance_to(at) - Sim.hit_rad[k]
		if Sim.hit_team[k] == 1 and d < best_d:
			best_d = d
			best = Sim.hit_nodes[k]
	return best

## Somebody of `team` has pointed at something, here or on another machine. False
## for an order there was nobody to give to.
static func take(kind: int, at: Vector3, by: int, team: int, foe: Node3D = null) -> bool:
	var going := 0
	var cq: CqbMatch = _match()
	if cq != null and not NetLink.mirroring():
		if kind == FOE:
			cq.contact(team, at)
		elif kind == ORDER:
			going = cq.order(team, at, by)
			if going < 0:
				return nobody(by)
	elif kind == ORDER and not NetLink.mirroring():
		return nobody(by)
	if team != 0:
		return true
	if kind == FOE and foe == null:
		foe = _near(at)
		if foe == null:
			return true
	_put(kind, at, by, foe)
	var mine: bool = by == me()
	var name_of: String = "" if mine else Sim.net.name_of(by) + ": "
	match kind:
		FOE:
			Sim.report("%s%s — %s" % [name_of, what(foe), way_to(at)], Sim.Ev.INFO)
		ORDER:
			if at == Vector3.INF:
				Sim.report(name_of + "fire team, on me", Sim.Ev.INFO)
			else:
				Sim.report("%sfire team, take that — %s%s" % [name_of, way_to(at),
					"  ( when they are back up )" if mine and going == 0 and not NetLink.mirroring() else ""],
					Sim.Ev.INFO)
		_:
			if not mine:
				Sim.report("%smarked — %s" % [name_of, way_to(at)], Sim.Ev.INFO)
	return true

## One of theirs that a drone of ours can see from where it is (`Quadcopter`), flown by `by`: marked
## for as long as it does and `secs` more, and nobody has to be told.
static func seen(n: Node3D, secs: float, by: int) -> void:
	var others := 0
	for m in all:
		if m.kind == FOE and m.on == n:
			m.left = maxf(m.left, secs)
			return
		others += int(m.above)
	if others >= FROM_ABOVE:
		return
	_put(FOE, n.global_position, by, n, true)
	all[-1].left = secs

static func nobody(by: int) -> bool:
	if by == me():
		Sim.report("you have no men to send", Sim.Ev.INFO)
	return false

static func _match() -> CqbMatch:
	var world: Node = (Engine.get_main_loop() as SceneTree).current_scene
	var cq: Variant = world.get("cqb") if world != null else null
	return cq if is_instance_valid(cq) and cq is CqbMatch else null

static func _put(kind: int, at: Vector3, by: int, foe: Node3D, above := false) -> void:
	var foes := 0
	for i in range(all.size() - 1, -1, -1):
		var o: Mark = all[i]
		if kind == FOE:
			# (what a drone sees does not push out what somebody has pointed at)
			foes += 1 if o.kind == FOE and not o.above and not above else 0
			if o.kind == FOE and (o.on == foe or (foes >= FOES and not o.above)):
				all.remove_at(i)
		elif o.kind == kind and o.by == by:
			all.remove_at(i)
	# (nobody is sent to "me")
	if at == Vector3.INF:
		return
	var m := Mark.new()
	m.kind = kind
	m.by = by
	# (0: it was not anybody, but something of ours up in the air)
	m.who = "" if by == me() or by == 0 else Sim.net.name_of(by)
	m.left = LASTS[kind]
	m.above = above
	m.at = at
	if kind == FOE:
		m.on = foe
		m.over = 2.05 if foe is Soldier or foe is NetMan else float(foe.call("hit_radius")) * 0.6 + 1.0 \
			if foe.has_method("hit_radius") else 2.0
	all.append(m)

## Whether somebody here has `n` marked, and it was this player who did it.
static func mine_on(n: Node3D) -> bool:
	for m in all:
		if m.kind == FOE and m.on == n and m.by == me():
			return true
	return false

static func what(n: Node3D) -> String:
	if n is Zombie:
		return "one of them"
	return "infantry" if n is Soldier or n is NetMan else Sim.label_of(n)

const POINTS := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]

## How far and which way from here: "140 m north-east".
static func way_to(at: Vector3) -> String:
	var eye: Camera3D = (Engine.get_main_loop() as SceneTree).root.get_camera_3d()
	if eye == null:
		return "there"
	var to: Vector3 = at - eye.global_position
	var far: float = to.length()
	return "%s %s" % ["%d m" % int(round(far)) if far < 1000.0 else "%.1f km" % (far * 0.001),
		POINTS[posmod(roundi(atan2(to.x, -to.z) / (TAU / 8.0)), 8)]]
