class_name ZombieLoot
extends RefCounted
## What there is to find in ZOMBIE SURVIVAL, and where (`ZombieLand`).
##
## Each town's buildings are stocked the first time its set is standing
## (`TownSet`), by what kind of building each one is: a house has a pistol or
## a shotgun in it if anything, a shop a sub-machine gun, the police station
## the rifles and shotguns, and the army trucks parked in a town the military
## weapons. Ammunition boxes and first aid kits turn up in all of them. It
## lies in the rooms, on any floor the stairs go up to -- on the floor, or on a
## table, a desk or a counter -- where you have to walk in and look, and where
## the dead often are too. A building on the edge of town is stocked when it
## is opened up as you come near it (`TownSet.open_near`). It stays until it
## is picked up; a town that is taken down and built again later is stocked
## again.

## What each kind of place has in it: [what, weight]. "ammo" and "medkit" are
## `Supply`; anything else is a weapon off `Firearm.KIT`.
const TABLES := {
	"house": [["glock", 10], ["pistol", 8], ["m1911", 6], ["revolver", 6], ["makarov", 5],
		["qsz92", 4], ["shotgun", 14], ["ammo", 32], ["medkit", 28]],
	"shop": [["smg", 16], ["vector", 10], ["glock", 8], ["deagle", 3], ["ammo", 36], ["medkit", 30]],
	"police": [["carbine", 26], ["shotgun", 24], ["smg", 16], ["fiveseven", 8], ["revolver", 4],
		["ammo", 24], ["medkit", 10]],
	"military": [["ak", 22], ["scar", 14], ["dmr", 12], ["lmg", 9], ["sniper", 5],
		["carbine", 14], ["ammo", 24]],
}
## The chance a building of each kind has anything at all, and how many
## things at most.
const ODDS := {"house": [0.5, 1], "shop": [0.8, 2], "police": [1.0, 3], "military": [1.0, 3]}

var land: ZombieLand
## Every thing there is to find, by its number: {"what", "at", "rounds",
## "town" key, "node" -- or null where its town is not standing}. Kept while
## the town is taken down and built again, so what was taken stays taken and
## what was left is where it was; and kept between sessions (`save_state`).
var items: Dictionary = {}
var next_id := 1
## Town key -> {"t" when it was stocked (unix seconds), "c" its middle, "seen"
## {building key: true}, "ids" [its items' numbers]}.
var towns: Dictionary = {}
## TownSet -> the things put in it.
var _stocked: Dictionary = {}
## TownSet -> {block id: true} for each of its buildings stocked.
var _seen: Dictionary = {}
var _rng := RandomNumberGenerator.new()
## Every place stocked, for the harness: [kind, where, what].
var placed: Array = []          # [kind, at, what, node], for the harness

func _init(l: ZombieLand) -> void:
	land = l
	_rng.randomize()

func clear() -> void:
	for ts in _stocked:
		for n in _stocked[ts]:
			if is_instance_valid(n):
				(n as Node).queue_free()
	_stocked.clear()
	_seen.clear()
	for id in items:
		var n: Variant = items[id].get("node")
		if is_instance_valid(n):
			(n as Node).queue_free()
		items[id]["node"] = null

## Nothing found anywhere, and nothing remembered: the saves were cleared.
func reset() -> void:
	clear()
	items.clear()
	towns.clear()

func tick() -> void:
	# On a client in a session the loot is the host's, and comes over the
	# wire (`NetSurvival`): nothing is stocked here.
	if NetLink.mirroring():
		return
	# the things in a town that has been taken down go with it -- but are
	# remembered, to be put back as they were when it is built again
	for ts in _stocked.keys():
		if not is_instance_valid(ts):
			for n in _stocked[ts]:
				if is_instance_valid(n):
					(n as Node).queue_free()
			_stocked.erase(ts)
			_seen.erase(ts)
	for t in TownSet.live:
		if not is_instance_valid(t) or (t as TownSet).building or t is BuildSet:
			continue
		if not _stocked.has(t):
			_stock(t)
		elif (_seen[t] as Dictionary).size() < (t as TownSet)._hollowed.size():
			_stock_new(t)

# ------------------------------------------------------------- keeping it
static func _bkey(c: Vector3) -> String:
	return "%d_%d" % [roundi(c.x), roundi(c.z)]

## What there is to find, for the save: each town's items as they lie.
func save_state() -> Dictionary:
	var out := {}
	for k in towns:
		var trec: Dictionary = towns[k]
		var list: Array = []
		for id in trec["ids"]:
			if not items.has(id):
				continue
			var it: Dictionary = items[id]
			list.append([int(id), String(it["what"]), SurvivalSave.vec(it["at"]), int(it["rounds"])])
		out[k] = {"t": float(trec["t"]), "c": [(trec["c"] as Vector2).x, (trec["c"] as Vector2).y],
			"r": float(trec.get("r", TownSet.HALF)),
			"seen": (trec["seen"] as Dictionary).keys(), "items": list}
	return {"next": next_id, "towns": out}

func load_state(d: Dictionary) -> void:
	next_id = maxi(int(d.get("next", next_id)), next_id)
	var tw: Dictionary = d.get("towns", {})
	for k in tw:
		var trec: Dictionary = tw[k]
		var seen := {}
		for b in trec.get("seen", []):
			seen[String(b)] = true
		var ids: Array = []
		for e in trec.get("items", []):
			var id: int = int(e[0])
			items[id] = {"what": String(e[1]), "at": SurvivalSave.unvec(e[2]), "rounds": int(e[3]),
				"town": String(k), "node": null}
			ids.append(id)
			next_id = maxi(next_id, id + 1)
		var cv: Array = trec.get("c", [0.0, 0.0])
		towns[String(k)] = {"t": float(trec.get("t", 0.0)), "c": Vector2(float(cv[0]), float(cv[1])),
			"r": float(trec.get("r", TownSet.HALF)),
			"seen": seen, "ids": ids}

## Item `id` has been picked up: gone from the world and from the town's
## list, here and -- through `NetSurvival` -- on every screen it is on.
func taken(id: int) -> void:
	if not items.has(id):
		return
	var it: Dictionary = items[id]
	items.erase(id)
	if towns.has(it["town"]):
		(towns[it["town"]]["ids"] as Array).erase(id)
	var n: Variant = it.get("node")
	if is_instance_valid(n) and not (n as Node).is_queued_for_deletion() and not (n as Node).has_meta("granted"):
		(n as Node).queue_free()
	if Sim.net != null and Sim.net.active and Sim.net.is_host:
		Sim.net.survival.loot_gone(id)

## Somebody is reaching for `item`. Whether he may have it now: a thing of the
## world's own is the host's to give, and on a client he waits for its answer
## (`NetSurvival.ask_loot`). A first aid kit he does not need stays put.
static func claim(item: Node, w: Node) -> bool:
	if not item.has_meta("loot_id") or item.has_meta("granted"):
		return true
	if item is Supply and (item as Supply).what == "medkit" and float(w.get("health")) >= 100.0:
		return true
	var id: int = int(item.get_meta("loot_id"))
	if NetLink.mirroring():
		Sim.net.survival.ask_loot(id)
		return false
	var zl: Variant = Sim.net.world.get("zombie_land") if Sim.net != null and Sim.net.world != null else null
	if zl != null and is_instance_valid(zl):
		(zl as ZombieLand).loot.taken(id)
	return true

## A thing of the world's put down here: on the host as it is stocked, on a
## client as the host describes it.
static func make(world: Node, id: int, what: String, at: Vector3, rounds: int) -> Node3D:
	var n: Node3D
	if what == "ammo" or what == "medkit":
		var s := Supply.new()
		s.what = what
		n = s
	else:
		var d := Firearm.Drop.new()
		d.kit = what
		d.rounds = rounds
		d.life = INF
		n = d
	n.set_meta("loot_id", id)
	world.add_child(n)
	n.global_position = at
	return n

## The buildings of `ts` that can be walked into: [centre, half size, yaw,
## its shell or null, its block id].
static func rooms_of(ts: TownSet) -> Array:
	var out: Array = []
	for h in ts._hollowed:
		var id: int = int(h[0])
		if Obstacles.gone(id):
			continue
		var sh: Variant = h[6] if (h as Array).size() > 6 and is_instance_valid(h[6]) else null
		if sh != null:
			# its own frame: the block's box is the ground-floor slab by
			# now, a strip of it, not the building
			var b: BuildingShell = sh
			var bx: Vector3 = b.frame.basis.x
			out.append([b.frame.origin, b.half, atan2(-bx.z, bx.x), sh, id])
			continue
		out.append([Obstacles.centre_of(id), Obstacles.half_of(id), Obstacles.yaw_of(id), sh, id])
	return out

## The buildings opened since the town was stocked: on its edge, as someone
## came near them. A house, or a shop if it is a big one.
func _stock_new(ts: TownSet) -> void:
	var seen: Dictionary = _seen[ts]
	var put: Array = _stocked[ts]
	var trec: Dictionary = towns.get(ts.key(), {})
	for room in rooms_of(ts):
		var id: int = room[4]
		if seen.has(id):
			continue
		# when its rooms have been furnished, so nothing is put down on it
		if room[3] != null and not (room[3] as BuildingShell).furnished:
			continue
		seen[id] = true
		# stocked in an earlier visit, or an earlier session: what is in it
		# is in the town's list already
		var bk := _bkey(room[0])
		if not trec.is_empty() and (trec["seen"] as Dictionary).has(bk):
			continue
		if not trec.is_empty():
			trec["seen"][bk] = true
		var hv: Vector2 = room[1]
		var kind: String = "shop" if hv.x * hv.y > 160.0 and _rng.randf() < 0.4 else "house"
		if ts is WaySet:
			kind = (ts as WaySet).stocked_as(room[0])
		_fill(room, kind, put, ts.key())
	# and those taken down since, so the count can catch up
	for h in ts._hollowed:
		if Obstacles.gone(int(h[0])):
			seen[int(h[0])] = true

## Building `room`, stocked as a `kind`.
func _fill(room: Array, kind: String, put: Array, town := "") -> void:
	var odds: Array = ODDS[kind]
	if _rng.randf() > float(odds[0]):
		return
	# a building with floors to go up to has more in it, spread over them
	var n: int = _rng.randi_range(1, int(odds[1]))
	if room[3] != null:
		n += _rng.randi_range(0, mini((room[3] as BuildingShell).storeys.size() - 1, 2))
	for k in n:
		var at: Vector3 = room_spot(room)
		if at == Vector3.INF:
			continue
		put.append(_place(_pick(kind), at, kind, town))

func _stock(ts: TownSet) -> void:
	var put: Array = []
	_stocked[ts] = put
	var seen: Dictionary = {}
	_seen[ts] = seen
	for h in ts._hollowed:
		seen[int(h[0])] = true
	var rooms: Array = rooms_of(ts)
	if rooms.is_empty():
		return
	var key := ts.key()
	var now: float = Time.get_unix_time_from_system()
	var trec: Dictionary = towns.get(key, {})
	if not trec.is_empty() and now - float(trec["t"]) < ServerConfig.loot_respawn_min * 60.0:
		# as it was left: what has not been taken, where it was
		for id in trec["ids"]:
			if items.has(id):
				var it: Dictionary = items[id]
				var n := make(land.world, int(id), String(it["what"]), it["at"], int(it["rounds"]))
				it["node"] = n
				put.append(n)
		return
	# stocked afresh: anything left from before goes
	if not trec.is_empty():
		for id in trec["ids"]:
			var it: Variant = items.get(id)
			if it != null and is_instance_valid((it as Dictionary).get("node")):
				((it as Dictionary)["node"] as Node).queue_free()
			items.erase(id)
			if Sim.net != null and Sim.net.active and Sim.net.is_host:
				Sim.net.survival.loot_gone(int(id))
	trec = {"t": now, "c": ts.centre, "r": ts.own_r, "seen": {}, "ids": []}
	towns[key] = trec
	for r in rooms:
		trec["seen"][_bkey(r[0])] = true
	# The biggest building is the supermarket; the one nearest the middle of
	# town, if it is not that, is the police station.
	var biggest := 0
	var middle := 0
	var mid_d := INF
	for i in rooms.size():
		var hv: Vector2 = rooms[i][1]
		var bv: Vector2 = rooms[biggest][1]
		if hv.x * hv.y > bv.x * bv.y:
			biggest = i
		var c: Vector3 = rooms[i][0]
		var d: float = Vector2(c.x - ts.centre.x, c.z - ts.centre.y).length()
		if d < mid_d:
			mid_d = d
			middle = i
	if middle == biggest and rooms.size() > 1:
		middle = (biggest + 1) % rooms.size()
	for i in rooms.size():
		var hv: Vector2 = rooms[i][1]
		var kind := "house"
		if i == biggest:
			kind = "shop"
		elif i == middle:
			kind = "police"
		elif hv.x * hv.y > 160.0 and _rng.randf() < 0.4:
			kind = "shop"
		if ts is WaySet:
			kind = (ts as WaySet).stocked_as(rooms[i][0])
		_fill(rooms[i], kind, put, key)
	# the army's trucks, with what the army left in them
	for pr in ts.props:
		if String(pr[0]) != "army":
			continue
		for k in _rng.randi_range(1, int(ODDS["military"][1])):
			var p: Vector3 = pr[1]
			var off := Vector3(_rng.randf_range(-3.5, 3.5), 0.0, _rng.randf_range(-3.5, 3.5))
			var q: Vector3 = p + off
			q.y = Firearm.floor_for(Vector3(q.x, Sim.height_at(q.x, q.z) + 1.0, q.z))
			# on the ground beside the truck, not on its roof or in its bed
			if q.y > Sim.height_at(q.x, q.z) + 0.4 or Obstacles.blocks(q + Vector3(0, 0.5, 0), 0.25) >= 0:
				continue
			put.append(_place(_pick("military"), q, "military", key))

func _pick(kind: String) -> String:
	var table: Array = TABLES[kind]
	var total := 0
	for e in table:
		total += int(e[1])
	var r: int = _rng.randi() % total
	for e in table:
		r -= int(e[1])
		if r < 0:
			return String(e[0])
	return String(table[0][0])

## A clear spot in a building (`rooms_of`): on any of its floors the stairs
## go up to, and now and then on a table, a desk or a counter.
func room_spot(room: Array) -> Vector3:
	var sh: BuildingShell = room[3] if room.size() > 3 and room[3] != null and is_instance_valid(room[3]) else null
	if sh != null:
		sh.finish_opening()
		var top: int = mini(sh.storeys.size() - 1, sh._inside_n) if sh.interior else 0
		var k: int = _rng.randi_range(0, top)
		var p: Vector3 = _furniture_top(sh, k) if _rng.randf() < 0.45 else Vector3.INF
		if p == Vector3.INF and k > 0:
			p = _floor_spot(sh, k)
		if p != Vector3.INF:
			return p
	return _ground_spot(room)

## On top of a piece of furniture on floor `k` that things can be put on.
func _furniture_top(sh: BuildingShell, k: int) -> Vector3:
	var tops: Array = []
	for p in (sh.storeys[k] as Dictionary)["parts"]:
		if bool(p[3]) and String(p[4]) == "furn" and bool((p[5] as Dictionary).get("top", false)):
			tops.append(p)
	if tops.is_empty():
		return Vector3.INF
	var p: Array = tops[_rng.randi() % tops.size()]
	var size: Vector3 = p[0]
	var mid: Vector3 = p[1]
	var lp := Vector3(mid.x + _rng.randf_range(-0.25, 0.25) * size.x, mid.y + size.y * 0.5,
		mid.z + _rng.randf_range(-0.25, 0.25) * size.z)
	return sh.frame * lp

## On the floor of upper floor `k`, somewhere clear with a floor under it.
func _floor_spot(sh: BuildingShell, k: int) -> Vector3:
	var fy: float = sh.floor_y(k)
	var hx: float = sh.half.x - TownSet.WALL_T - 0.8
	var hz: float = sh.half.y - TownSet.WALL_T - 0.8
	var keep_out: Array = sh.keep_out_rects()
	for _t in 10:
		var lp := Vector3(_rng.randf_range(-hx, hx), fy, _rng.randf_range(-hz, hz))
		var inside := false
		for r in keep_out:
			if (r as Rect2).has_point(Vector2(lp.x, lp.z)):
				inside = true
		if inside:
			continue
		var w: Vector3 = sh.frame * lp
		if Obstacles.blocks(w + Vector3(0, 0.05, 0), 0.3) >= 0:
			continue
		if absf(Obstacles.floor_under(w.x, w.z, w.y + 0.3) - w.y) > 0.25:
			continue
		return w
	return Vector3.INF

## A clear spot on the ground floor of a room.
func _ground_spot(room: Array) -> Vector3:
	var c: Vector3 = room[0]
	var half: Vector2 = room[1]
	var bs := Basis(Vector3.UP, float(room[2]))
	for k in 8:
		var off := Vector3(_rng.randf_range(-1.0, 1.0) * maxf(half.x - 1.4, 0.5), 0.0,
			_rng.randf_range(-1.0, 1.0) * maxf(half.y - 1.4, 0.5))
		var p: Vector3 = c + bs * off
		var g: float = Sim.height_at(p.x, p.z)
		p.y = Firearm.floor_for(Vector3(p.x, g + 1.2, p.z))
		if p.y > g + 1.0:
			continue
		if Obstacles.blocks(p + Vector3(0, 0.6, 0), 0.3) >= 0:
			continue
		return p
	return Vector3.INF

## Somewhere inside a building within `r` of `near`, for one of the dead.
func inside_spot(near: Vector3, r: float) -> Vector3:
	for t in TownSet.live:
		if not is_instance_valid(t) or (t as TownSet).building:
			continue
		var ts: TownSet = t
		if Vector2(near.x - ts.centre.x, near.z - ts.centre.y).length() > (ts as TownSet).own_r + r:
			continue
		var rooms: Array = rooms_of(ts)
		if rooms.is_empty():
			continue
		for k in 4:
			var room: Array = rooms[_rng.randi() % rooms.size()]
			var c: Vector3 = room[0]
			if Vector2(c.x - near.x, c.z - near.z).length() > r:
				continue
			var p: Vector3 = room_spot(room)
			if p != Vector3.INF:
				return p
	return Vector3.INF

## `town` is the key of the town it is put in.
func _place(what: String, at: Vector3, kind: String, town := "") -> Node3D:
	var rounds := 0
	if what != "ammo" and what != "medkit":
		var g: Dictionary = Firearm.spec(what)
		rounds = _rng.randi_range(maxi(int(int(g["mag"]) * 0.3), 1), int(g["mag"]))
	var id := next_id
	next_id += 1
	var n := make(land.world, id, what, at, rounds)
	items[id] = {"what": what, "at": at, "rounds": rounds, "town": town, "node": n}
	if towns.has(town):
		(towns[town]["ids"] as Array).append(id)
	placed.append([kind, at, what, n])
	return n


## A box of rounds or a first aid kit, picked up as anything is (`Walker._take`):
## rounds for every weapon carried, or fifty points of health back.
class Supply extends Node3D:
	var what := "ammo"
	const HEAL := 50.0

	func _ready() -> void:
		add_to_group("pickups")
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var m := StandardMaterial3D.new()
		if what == "medkit":
			bm.size = Vector3(0.34, 0.12, 0.24)
			m.albedo_color = Color(0.88, 0.88, 0.85)
			var cross := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.16, 0.01, 0.05)
			var cmat := StandardMaterial3D.new()
			cmat.albedo_color = Color(0.75, 0.08, 0.06)
			cm.material = cmat
			cross.mesh = cm
			cross.position = Vector3(0, 0.125, 0)
			add_child(cross)
			var cross2 := cross.duplicate() as MeshInstance3D
			cross2.rotation.y = PI * 0.5
			add_child(cross2)
		else:
			bm.size = Vector3(0.30, 0.18, 0.16)
			m.albedo_color = Color(0.28, 0.32, 0.20)
		bm.material = m
		box.mesh = bm
		box.position = Vector3(0, bm.size.y * 0.5, 0)
		box.rotation.y = randf() * TAU
		add_child(box)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.30
		tm.outer_radius = 0.34
		tm.rings = 20
		tm.ring_segments = 4
		var lit := StandardMaterial3D.new()
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_color = Color(0.5, 1.0, 0.5, 0.5) if what == "medkit" else Color(1.0, 0.8, 0.3, 0.55)
		lit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.material = lit
		ring.mesh = tm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(0.0, 0.02, 0.0)
		add_child(ring)

	func label() -> String:
		return "FIRST AID KIT" if what == "medkit" else "AMMUNITION"

	func resupply(who: Node) -> void:
		var w := who as Walker
		if w == null:
			return
		if what == "medkit":
			if w.health >= 100.0:
				Sim.report("you are not hurt — the first aid kit is left where it is", Sim.Ev.INFO)
				return
			w.health = minf(w.health + HEAL, 100.0)
			Sim.report("patched up: %d health" % int(w.health), Sim.Ev.GOOD)
		else:
			for id in w.slots:
				var g: Dictionary = Firearm.KIT[int(id)]
				var n: int = int(g["spare"]) if g.get("shells", false) else int(g["mag"])
				if int(id) == w.kit_idx:
					w.spare += n
				else:
					w._spare[int(id)] = int(w._spare[int(id)]) + n
			Sim.report("ammunition: a magazine for everything you carry", Sim.Ev.GOOD)
		Sfx.play_ui(get_tree().current_scene, "mag_in", -8.0)
		queue_free()
