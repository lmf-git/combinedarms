class_name CarSync
extends RefCounted
## A driven car's damage, kept the same on every machine in a match.
##
## What is sent is what went in, not what came out: the knock (where on the
## car, which way, how hard), replayed through `CarDamage.dent` on every
## other machine's copy, so the body dents, kinks and bows the same, the same
## glass goes and the same clips give. What only one machine can know -- a
## bumper dragged along the road until it tears off, a round that took a door
## off its hinges or put a lamp out -- goes as what happened to which part.
##
## A car is named by the peer driving it: this machine's own car is its
## `my_id`, and a ghost the id it stands for (`NetLink.veh_ghosts`). Every
## event carries a name of its own, so that the driver's history of everything
## that has happened to his car (sent with its look, `NetLink._tick_cars`)
## can catch up a machine that joined late, or a ghost just built, without
## anything being done twice.
##
## Events: ["k", car, uid, at, dir, speed] a knock, `at` and `dir` in the
## car's frame; ["h", car, uid, part, hold] a part hanging off end `hold`;
## ["o", car, uid, part] a part off; ["d", car, uid, door] a door off its
## hinges; ["l", car, uid, lamp] a lamp put out;
## ["f", car, uid, at, rate] a tanker holed; ["i", car, uid] a tanker alight;
## ["q", car, uid, litres] what is left in it. A car off the street that nobody
## is driving goes by a name of its own in place of the peer (`LOOSE`), and has
## a few events of its own.

const LOOSE := preload("res://scripts/net/loose_cars.gd")

static var out: Array = []
## Set while a remote event is being played: what it does is not sent back.
static var applying := false
## Everything that has happened to this machine's own car, oldest first.
static var history: Array = []
static var _log_car := 0
static var _n := 0
const LOG_MAX := 96

## A stand-in for the link, for a test that plays both ends in one process.
static var stand_in: Node = null

static func _net() -> Node:
	if stand_in != null:
		return stand_in
	return Sim.net if Sim.net != null and bool(Sim.net.get("active")) else null

## The peer whose car `t` is; the name of one off the street that nobody is
## driving; or -1.
static func owner_of(t: Node) -> Variant:
	var net: Node = _net()
	if net == null or t == null or not is_instance_valid(t):
		return -1
	if t.has_meta("net_id"):
		return int(t.get_meta("net_id"))
	if net.get("world") != null and (net.get("world") as Node).get("tank") == t:
		return int(net.get("my_id"))
	var key: String = LOOSE.key_of(t)
	if key != "":
		return key
	return -1

## A copy of a car somebody else is driving.
static func ghost(t: Node) -> bool:
	return t != null and t.has_meta("net_id")

static func _push(t: Node, ev: Array) -> void:
	if applying:
		return
	var id: Variant = owner_of(t)
	if id is int and id < 0:
		return
	var net: Node = _net()
	ev.insert(1, id)
	ev.insert(2, uid())
	out.append(ev)
	var seen: Dictionary = t.get_meta("car_seen", {})
	seen[ev[2]] = true
	t.set_meta("car_seen", seen)
	if id is String:
		LOOSE.note(id, ev)
	elif id == int(net.get("my_id")):
		_remember(t, ev)

static func uid() -> int:
	_n += 1
	return int(_net().get("my_id")) * 1000000 + _n

## Something about a car off the street (`LOOSE`), by its name.
static func tell(key: String, ev: Array) -> void:
	if applying or _net() == null:
		return
	ev.insert(1, key)
	ev.insert(2, uid())
	out.append(ev)

## This machine's player is in `t`, and `l` is what had happened to it.
static func adopt(t: Node, l: Array) -> void:
	_log_car = t.get_instance_id()
	history = l

static func forget() -> void:
	out.clear()
	history = []
	_log_car = 0
	LOOSE.forget()

## `at` and `dir` in the car's own frame.
static func knocked(t: Tank, at: Vector3, dir: Vector3, speed: float) -> void:
	_push(t, ["k", at, dir, speed])

static func part_hung(t: Tank, part: int, hold: int) -> void:
	_push(t, ["h", part, hold])

static func part_off(t: Tank, part: int) -> void:
	_push(t, ["o", part])

static func door_off(t: Tank, door: int) -> void:
	_push(t, ["d", door])

static func lamp_out(t: Tank, lamp: int) -> void:
	_push(t, ["l", lamp])

## A fuel tanker holed at `lp` (its own frame), and alight (`TankerLoad`).
static func tank_holed(t: Tank, lp: Vector3, rate: float) -> void:
	_push(t, ["f", lp, rate])

static func tank_lit(t: Tank) -> void:
	_push(t, ["i"])

static func take() -> Array:
	var e: Array = out
	out = []
	return e

## Into the history of this machine's own car: a new car starts a new one.
static func _remember(t: Node, ev: Array) -> void:
	var key: int = t.get_instance_id()
	if key != _log_car:
		_log_car = key
		history.clear()
	history.append(ev)
	if history.size() > LOG_MAX:
		history.pop_front()

## The history, if `t` is the car it is of.
static func log_of(t: Node) -> Array:
	return history if t != null and t.get_instance_id() == _log_car else []

## Events from elsewhere, done here to the cars they name.
static func apply(ev: Array) -> void:
	var net: Node = _net()
	if net == null:
		return
	applying = true
	for e in ev:
		var a: Array = e
		if a.size() < 3:
			continue
		if a[1] is String:
			LOOSE.play(a)
			continue
		var t := _car(net, int(a[1]))
		if t == null:
			continue
		var seen: Dictionary = t.get_meta("car_seen", {})
		if seen.has(a[2]):
			continue
		seen[a[2]] = true
		t.set_meta("car_seen", seen)
		if int(a[1]) == int(net.get("my_id")):
			_remember(t, a)
		_play(t, a)
	applying = false

static func _car(net: Node, id: int) -> Tank:
	if id == int(net.get("my_id")):
		var tk = (net.get("world") as Node).get("tank") if net.get("world") != null else null
		return tk as Tank if tk is Tank and is_instance_valid(tk) else null
	var g: Dictionary = net.get("veh_ghosts")
	var t = g.get(id)
	return t as Tank if t is Tank and is_instance_valid(t) else null

static func _play(t: Tank, a: Array) -> void:
	match String(a[0]):
		"k":
			if t.damage_fx != null:
				t.damage_fx.dent_local(a[3], a[4], float(a[5]), true)
		"h":
			var cp := CarParts.of(t)
			if cp != null:
				cp.net_hang(int(a[3]), int(a[4]))
		"o":
			var cp := CarParts.of(t)
			if cp != null:
				cp.net_off(int(a[3]))
		"d":
			var pn := CarPanels.of(t)
			if pn != null and int(a[3]) < pn.doors.size():
				pn._door_off(int(a[3]), Vector3.UP)
		"f":
			if t.cargo != null:
				t.cargo.hole(a[3], float(a[4]))
		"i":
			if t.cargo != null:
				if not t.cargo.burning:
					t.cargo.hurts = false
					t.cargo.copy = true
				t.cargo.light()
		"q":
			if t.cargo != null:
				t.cargo.litres = minf(t.cargo.litres, float(a[3]))
		"l":
			var pn := CarPanels.of(t)
			if pn != null and int(a[3]) < pn.lamps.size() and not bool(pn.lamps[int(a[3])]["broken"]):
				pn._break_lamp(pn.lamps[int(a[3])])
