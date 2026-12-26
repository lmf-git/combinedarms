class_name DamageSync
extends RefCounted
## What small arms do to the town, kept the same on every machine in a match.
##
## A round fired from somewhere else arrives here as a harmless copy
## (`NetLink.net_foot_shot`): it chips nothing and breaks nothing. So the
## machine whose round it was says what it did -- the wall it bit into, the
## crate it split, the lamp it put out -- and every other machine does the
## same thing to its own copy of the town. What is sent is what went in
## (which piece of which wall, how hard, where on it), not what came out: the
## walls break up the same way from the same blows everywhere, and the
## obstacle field everyone walks and shoots through stays the same field.
##
## Everything is named by what every machine built alike -- the town, a
## building by where it stands in it, a storey and a part by their order --
## and placed in the frame of the thing it hit, since each machine's floating
## origin is its own.
##
## Events: ["w", town, building, storey, part, at, dir, amount] a wall;
## ["p", town, prop, at, dir, dmg] a prop; ["f", code, dir, dmg] a bench or a
## kiosk; ["d", town, x, z, at, dir, dmg] a door; ["l", batch, index] a street lamp; ["i", town, building, index] a
## lamp indoors; ["x", town, building, floors] a tower built up to that many
## floors as someone climbed it (`BuildingShell.extend_to`); ["v", town, place,
## stage] a parked car dented, crippled, burnt out, run over or flattened
## (`CarWreck`); ["h", town, place, uid, what] one shot, in its panels or its
## glass; ["s", town, prop, push] a prop run over; ["k", town, how] the legs of its
## crane, by a tank.

static var out: Array = []
## Set while a remote event is being played: what it does is not sent back.
static var applying := false

static func live() -> bool:
	return not applying and Sim.net != null and Sim.net.active

static func push(ev: Array) -> void:
	if live():
		out.append(ev)

static func take() -> Array:
	var e: Array = out
	out = []
	return e

## A building's name within its town: where it stands from the middle.
static func building_key(ts: TownSet, sh: BuildingShell) -> Vector2i:
	# a built piece goes by its number (`BuildSet`)
	if sh.has_meta("build_key"):
		return sh.get_meta("build_key")
	return Vector2i(roundi((sh.block_at.x - ts.centre.x) * 2.0), roundi((sh.block_at.z - ts.centre.y) * 2.0))

static func find_building(town: String, b: Vector2i) -> BuildingShell:
	for t in TownSet.live:
		if not is_instance_valid(t) or (t as TownSet).key() != town:
			continue
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() > 6 and is_instance_valid(h[6]) \
					and building_key(t, h[6]) == b:
				return h[6]
		# a ruin's walls (`BuildingShell.ruin`)
		for rs in (t as TownSet).ruin_shells:
			if is_instance_valid(rs) and building_key(t, rs) == b:
				return rs
	return null

## The town a building stands in, and its name there; or empty.
static func where(sh: BuildingShell) -> Array:
	if sh == null or not is_instance_valid(sh.town):
		return []
	return [sh.town.key(), building_key(sh.town, sh)]

static func apply(events: Array) -> void:
	applying = true
	for ev in events:
		if ev is Array and not (ev as Array).is_empty():
			_play(ev)
	applying = false

## One of them. (By itself: one that goes wrong ends only this, and neither the rest
## of them nor `applying`, which held on would keep everything done here from being
## sent until the next lot that goes right.)
static func _play(e: Array) -> void:
	match String(e[0]):
		"w":
			var sh: BuildingShell = find_building(String(e[1]), e[2])
			if sh != null:
				sh.chip_remote(int(e[3]), int(e[4]), e[5], e[6], float(e[7]))
		"x":
			var sh3: BuildingShell = find_building(String(e[1]), e[2])
			if sh3 != null:
				sh3.extend_to(int(e[3]))
		"p":
			TownSet.prop_remote(String(e[1]), e[2], e[3], e[4], float(e[5]))
		"f":
			if Scenery.current != null and is_instance_valid(Scenery.current):
				Scenery.current.furniture_remote(int(e[1]), e[2], float(e[3]))
		"d":
			Door.shot_remote(String(e[1]), e[2], e[3], e[4], e[5], float(e[6]))
		"v":
			CarWreck.remote(String(e[1]), e[2], int(e[3]))
		"h":
			CarWreck.shot_remote(String(e[1]), e[2], int(e[3]), e[4])
		"s":
			TownSet.crush_remote(String(e[1]), e[2], e[3])
		"k":
			TowerCrane.rammed_remote(String(e[1]), e[2])
		"t", "c":
			Gathering.remote(e)
		"l":
			for s in StreetLamps.all:
				if is_instance_valid(s) and String((s as Node).get_parent().name) == String(e[1]):
					(s as StreetLamps).break_remote(int(e[2]))
		"i":
			var sh2: BuildingShell = find_building(String(e[1]), e[2])
			if sh2 != null and int(e[3]) < sh2.lamps.size() and is_instance_valid(sh2.lamps[int(e[3])]) \
					and not (sh2.lamps[int(e[3])] as Node).has_meta("out"):
				Furnish.lamp_out(sh2.lamps[int(e[3])])
