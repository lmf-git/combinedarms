extends RefCounted
## Cars that have come off the street -- a parked one somebody opened, got
## into or holed the tank of (`Crew.free_street_car`) -- the same ones, in the
## same state, on every machine in a match.
##
## Each is known by where it was parked: its town, and its place there
## (`CarWreck._name_of`). While nobody is driving it, what happens to it goes
## by that name (`CarSync`); while somebody is, every other machine puts its
## own away and shows his (`NetLink.veh_ghosts`), and when he gets out it is
## stood where he left it, with everything that has been done to it.
##
## Events, all through `CarSync` so they stay in order: ["u", key, uid, town,
## place] off the street; ["e", key, uid, peer] got into; ["s", key, uid,
## state] all there is to know of it (got out of, or told to a late joiner);
## ["m", key, uid, pose] shoved, or rolled to a stop; ["b", key, uid] gone up;
## ["y", "", uid, at] a pool of petrol lit.

const NEAR := 3.0
const LOG_MAX := 96

## key: {town, place, car, by, keep, log, at, kind, paint, faction, litres, dead, shown}
## `by` who is driving it (0 nobody, -1 it left with him), `keep` whose
## machine says where it stands.
static var all := {}
static var _freeing := ""
static var _t := 0.0

static func _me() -> int:
	var net: Node = CarSync._net()
	return int(net.get("my_id")) if net != null else 0

static func _entry(town: String, place: Vector2i) -> Dictionary:
	return {"town": town, "place": place, "car": null, "by": 0, "keep": 0, "log": [],
		"at": null, "kind": "", "paint": Color.WHITE, "faction": "", "litres": -1.0,
		"dead": false, "shown": false}

static func _car(e: Dictionary) -> Tank:
	var c: Variant = e["car"]
	return c as Tank if is_instance_valid(c) and not (c as Node).is_queued_for_deletion() else null

## The name `t` goes by while nobody drives it, or "".
static func key_of(t: Node) -> String:
	var k: String = String(t.get_meta("street_key", ""))
	return k if all.has(k) else ""

# --------------------------------------------------------- what happens here
## `t` has just been taken off the street, where it was `nm`.
static func freed(t: Tank, nm: Array) -> void:
	if CarSync._net() == null or nm.is_empty():
		return
	var key: String = _freeing if _freeing != "" else "%s|%d|%d" % [nm[0], nm[1].x, nm[1].y]
	var known: bool = all.has(key)
	if not known:
		all[key] = _entry(nm[0], nm[1])
	var e: Dictionary = all[key]
	e["car"] = t
	e["shown"] = true
	t.set_meta("street_key", key)
	if not known:
		e["keep"] = 0 if CarSync.applying else _me()
		CarSync.tell(key, ["u", nm[0], nm[1]])

static func note(key: String, ev: Array) -> void:
	if not all.has(key):
		return
	var l: Array = all[key]["log"]
	l.append(ev)
	if l.size() > LOG_MAX:
		l.pop_front()

static func entered(t: Tank) -> void:
	var key: String = key_of(t)
	if key == "" or CarSync._net() == null:
		return
	var e: Dictionary = all[key]
	e["by"] = _me()
	e["keep"] = _me()
	var l: Array = _renamed(e["log"], _me())
	if t.cargo != null:
		l.append(["q", _me(), CarSync.uid(), t.cargo.litres])
	CarSync.adopt(t, l)
	CarSync.tell(key, ["e", _me()])

static func left(t: Tank) -> void:
	var key: String = key_of(t)
	if key == "" or CarSync._net() == null or not t.alive or t.hold != null:
		return
	var e: Dictionary = all[key]
	e["log"] = _renamed(CarSync.log_of(t), key)
	e["by"] = 0
	CarSync.tell(key, ["s", _state(e)])

## It has gone up here.
static func blown(t: Tank) -> void:
	var key: String = key_of(t)
	if key == "":
		return
	all[key]["dead"] = true
	if int(all[key]["by"]) == 0:
		CarSync.tell(key, ["b"])

static func pool_lit(at: Vector3) -> void:
	CarSync.tell("", ["y", at])

## Where the ones this machine answers for stand, when that has changed.
static func tick(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	for key in all:
		var e: Dictionary = all[key]
		var t: Tank = _car(e)
		if t == null or int(e["by"]) != 0 or int(e["keep"]) != _me():
			continue
		var now: Transform3D = t.global_transform
		if e["at"] == null:
			e["at"] = now
			continue
		var was: Transform3D = e["at"]
		if was.origin.distance_to(now.origin) > 0.3 or was.basis.z.angle_to(now.basis.z) > 0.05:
			e["at"] = now
			CarSync.tell(key, ["m", now])

static func _renamed(l: Array, id: Variant) -> Array:
	var out: Array = []
	for a in l:
		var b: Array = (a as Array).duplicate()
		b[1] = id
		out.append(b)
	return out

static func _state(e: Dictionary) -> Dictionary:
	var t: Tank = _car(e)
	if t != null:
		e["at"] = t.global_transform
		e["kind"] = t.kind
		e["paint"] = t.paint
		e["faction"] = t.faction_look
		e["litres"] = t.cargo.litres if t.cargo != null else -1.0
	var s: Dictionary = e.duplicate()
	s.erase("car")
	s.erase("shown")
	return s

## All of them, for a machine that has just joined.
static func events() -> Array:
	var out: Array = []
	for key in all:
		out.append(["s", key, CarSync.uid(), _state(all[key])])
	return out

# ---------------------------------------------------------- told by another
static func play(a: Array) -> void:
	var key: String = a[1]
	var what: String = a[0]
	if what == "y":
		TankerLoad.light_pool(a[3])
		return
	if what == "u":
		if not all.has(key):
			all[key] = _entry(a[3], a[4])
			put(key)
		return
	if what == "s":
		_told_state(key, a[3])
		return
	if not all.has(key):
		return
	var e: Dictionary = all[key]
	var t: Tank = _car(e)
	match what:
		"e":
			e["by"] = int(a[3])
			e["keep"] = int(a[3])
			if t != null:
				t.queue_free()
			e["car"] = null
			put(key)
		"m":
			e["at"] = a[3]
			if t != null:
				t.unpark()
				t.global_transform = a[3]
				t.reset_physics_interpolation()
		"b":
			e["dead"] = true
			if t != null and t.alive:
				if t.cargo != null and not t.cargo.burning:
					t.cargo.hurts = false
				t.last_cause = "explosion"
				t.apply_damage(1.0e6)
		_:
			note(key, a)
			if t != null:
				CarSync._play(t, a)

static func _told_state(key: String, s: Dictionary) -> void:
	var was: Dictionary = all.get(key, {})
	# known here, and never driven: this is for somebody who has just joined
	if not was.is_empty() and int(was["by"]) == 0:
		return
	var e: Dictionary = s.duplicate()
	e["car"] = null
	e["shown"] = false
	all[key] = e
	if not was.is_empty():
		var g: Dictionary = CarSync._net().get("veh_ghosts")
		var gh: Variant = g.get(int(was["by"]))
		if is_instance_valid(gh):
			(gh as Node).queue_free()
		g.erase(int(was["by"]))
	put(key)

# -------------------------------------------------------- standing them up
## Each of them stood where it is, and off the street where it was parked: for
## a town built, or built again, since.
static func settle() -> void:
	for key in all.keys():
		put(key)

static func _parked_as(e: Dictionary) -> MeshInstance3D:
	for t in TownSet.live:
		if not is_instance_valid(t) or (t as TownSet).key() != String(e["town"]) or (t as TownSet).building:
			continue
		var ts: TownSet = t
		var pl: Vector2i = e["place"]
		var at := Vector2(ts.centre.x + pl.x * 0.5, ts.centre.y + pl.y * 0.5)
		var best: MeshInstance3D = null
		var off := NEAR
		for m in ts._cars:
			if not TownSet._drivable(m):
				continue
			var p: Vector3 = (m as Node3D).global_position
			var d: float = Vector2(p.x, p.z).distance_to(at)
			if d < off:
				off = d
				best = m
		return best
	return null

static func put(key: String) -> void:
	var net: Node = CarSync._net()
	if net == null or not all.has(key):
		return
	var e: Dictionary = all[key]
	var mi: MeshInstance3D = _parked_as(e)
	var there: bool = _car(e) != null or int(e["by"]) != 0 or (bool(e["dead"]) and bool(e["shown"]))
	if there:
		if mi != null:
			TownSet.take_car(mi)
		return
	var world: Node = net.get("world")
	var crew: Variant = world.get("crew") if world != null else null
	if crew == null:
		return
	var was: bool = CarSync.applying
	CarSync.applying = true
	_freeing = key
	var t: Tank = null
	if e["at"] == null:
		# (its town not built here yet: when it is)
		if mi != null:
			t = crew.call("free_street_car", mi)
	else:
		if mi != null:
			TownSet.take_car(mi)
		if VehicleSpec.KINDS.has(String(e["kind"])):
			t = crew.call("stand_car", e["kind"], e["paint"], e["faction"], e["at"])
			t.global_transform = e["at"]
			freed(t, [e["town"], e["place"]])
	_freeing = ""
	if t != null:
		for a in e["log"]:
			CarSync._play(t, a)
		if t.cargo != null and float(e["litres"]) >= 0.0:
			t.cargo.litres = float(e["litres"])
		if bool(e["dead"]):
			# it went up before this machine was looking
			t.alive = false
			t.remove_from_group("boardable")
			t._wreck()
	CarSync.applying = was

static func peer_left(id: int) -> void:
	for key in all:
		var e: Dictionary = all[key]
		if int(e["by"]) == id:
			e["by"] = -1
		if int(e["keep"]) == id:
			e["keep"] = 1

static func forget() -> void:
	for key in all:
		var t: Tank = _car(all[key])
		if t != null:
			t.remove_meta("street_key")
	all.clear()
