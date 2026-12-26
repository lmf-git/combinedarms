class_name ZombieLand
extends Node
## ZOMBIE SURVIVAL: the whole country, and the dead in it.
##
## No waves and no score to reach. You start on a road outside a town with a
## car and a pistol, and go where you like. The dead are where people were:
## thick in the towns, a few along the roads, the odd one out in the fields --
## and here and there a horde, a crowd of them together that you do not want
## to drive into the middle of. They are put down out of sight as you come
## near and taken away again once you are well past; the ones you kill stay
## dead for a while, so a town you have cleared stays clear.
##
## What there is to fight with is in the buildings (`ZombieLoot`): a pistol
## in a house, a shotgun or a rifle at the police station, the good stuff
## round the army trucks. Die and you start again somewhere else, with a car
## and a pistol; what you left is still lying where you left it.
##
## This is the arena the dead are given (`Soldier.arena`): it answers what a
## soldier asks of a street fight -- who is there to go for, what made that
## noise, how do I get there -- for the whole map. They never take cover.

## The country, in squares: each has its own number of the dead.
const CELL := 150.0
## Cells within this of you are peopled; nothing is put down nearer than
## SPAWN_MIN, nor nearer than SPAWN_SEEN where you could see it happen.
const ACTIVE_R := 330.0
const SPAWN_MIN := 95.0
const SPAWN_SEEN := 170.0
## Past this they are taken away again (not counted as dead).
const DESPAWN_R := 430.0
## The most of them in the world at once, and the most put down a tick.
const MAX_ALIVE := 56
const SPAWN_PER_TICK := 3
const TICK := 0.25
## Beyond this from you they stand still and are not thought about.
const AWAKE_R := 210.0
## The dead you killed come back after this long.
const REGROW := 420.0
## A share of them run.
const RUNNERS := 0.14
## Seconds after you die before you are back.
const RESPAWN := 6.0

var world: World = null
var mode: GameMode = null
var loot: ZombieLoot = null
var zombies: Array = []
## Cell -> {"cap", "dead", "regrow", "horde", "anchor"}.
var cells: Dictionary = {}
var kills := 0
var deaths := 0
var lives := 0
## When this life began, in seconds of game time.
var life_t := 0.0
var best_t := 0.0
var car: Tank = null
var spawned := 0
var despawned := 0
## Set for the harness: where the next life starts, if not left to chance.
var start_at := Vector3.INF
var seed_v := 0
var _tick := 0.0
var _dead_t := -1.0
var _rng := RandomNumberGenerator.new()
## The arena's centre, which a soldier sometimes asks for: wherever you are.
var centre := Vector2.ZERO


## A dedicated server's: the dead and the loot run round everybody else, and
## nobody is playing on this machine (`DedicatedServer`).
var server_only := false
## What has been built (`Builds`), and putting it up (`BuildMode`).
var builds: Builds = null
var build_mode: BuildMode = null
## Begun as somebody else's client: nothing here is ever written to this
## machine's own saves, even after the session is gone -- what was being
## played was the server's world, not this one's.
var remote := false
## Seconds left to wait for the server to say who this player was, on a
## client; below zero once it has (or once it is given up on).
var _awaiting := -1.0
## Seconds to the next save of this player and the world, here.
var _save_t := 20.0
## Seconds to the next report of this player to the server, on a client.
var _push_t := 3.0
## The world's save is this one's: offline and a listen host keep one in the
## user folder, a dedicated server its own (`ServerConfig.shard_id`).
static func shard() -> String:
	return ServerConfig.shard_id if DedicatedServer.on else "local"

func begin(w: World) -> void:
	world = w
	_rng.randomize()
	seed_v = _rng.randi()
	server_only = DedicatedServer.on
	# no aeroplane: the mode is started without one (`World.JETLESS`)
	world.parked = []
	mode = GameMode.new()
	mode.name = "GameMode"
	world.add_child(mode)
	world.mode = mode
	mode.start("zombies")
	mode.survival = self
	world.hud.mode = mode
	loot = ZombieLoot.new(self)
	builds = Builds.new()
	builds.name = "Builds"
	builds.world = world
	builds.land = self
	add_child(builds)
	if host_side():
		# the world as it was left: the dead put down, the loot taken, what
		# was built
		load_world(SurvivalSave.load_world(shard()))
	if server_only:
		print("[server] survival running: %d cells remembered, %d built, %d towns' loot" % [
			cells.size(), builds.recs.size(), loot.towns.size()])
		return
	build_mode = BuildMode.new()
	build_mode.name = "BuildMode"
	build_mode.land = self
	world.hud.get_parent().add_child(build_mode)
	if NetLink.mirroring():
		# who this is, and where he was, is the server's to say
		remote = true
		_awaiting = 8.0
		Sim.net.survival.hello()
	else:
		_new_life(SurvivalSave.load_player(SurvivalSave.my_token()))
	Sim.report("ZOMBIE SURVIVAL — a car, a pistol and the country full of the dead. The towns are thick with them; what to fight with is in the buildings. %s to build." % Sim.keys.label(&"build", "I"),
		Sim.Ev.INFO)

func shut() -> void:
	save_now()
	if is_instance_valid(build_mode):
		build_mode.queue_free()
	for z in zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	zombies.clear()
	if loot != null:
		loot.clear()
	if is_instance_valid(car):
		car.queue_free()

# ------------------------------------------------------------------ saving
## This player, as he is kept: where he is and in what, what he carries, how
## long he has lived. Positions on this machine's chart (`SurvivalSave`).
func record() -> Dictionary:
	var at: Vector3 = you()
	# The game is coming down round him (the save on the way out): what he
	# was a moment ago, not a man nowhere -- which would be kept as dead.
	if not is_inside_tree() or (at == Vector3.INF and _dead_t < 0.0):
		return _last_rec.duplicate(true)
	if is_instance_valid(world.walker) and world.on_foot and not world.walker.dead:
		stow(world.walker)
	var yaw := 0.0
	var in_car := ""
	if is_instance_valid(world.tank) and world.tank.alive:
		in_car = String(world.tank.kind)
		yaw = world.tank.rotation.y
	elif is_instance_valid(world.walker):
		yaw = float(world.walker.yaw)
	var r := {"name": Sim.net.my_name if Sim.net != null else "", "kit": kit.duplicate(true),
		"yaw": yaw, "car": in_car, "kills": kills, "deaths": deaths, "lives": lives,
		"life_t": life_t, "best_t": best_t, "dead": _dead_t >= 0.0 or at == Vector3.INF,
		"chart": SurvivalSave.chart_tag(), "pouch": Gathering.save()}
	if at != Vector3.INF:
		r["pos"] = SurvivalSave.vec(at)
	_last_rec = r.duplicate(true)
	return r

## The last `record` taken while he was somewhere.
var _last_rec: Dictionary = {}

## The world as it is kept: the dead each square has lost, the loot, the
## builds, and the dice the country was peopled with.
func world_state() -> Dictionary:
	var c := {}
	for k in cells:
		var cd: Dictionary = cells[k]
		if int(cd["dead"]) > 0:
			c["%d,%d" % [(k as Vector2i).x, (k as Vector2i).y]] = [int(cd["dead"]), snappedf(float(cd["regrow"]), 0.1)]
	return {"seed": seed_v, "cells": c, "loot": loot.save_state(), "builds": builds.save_state(),
		"next_build": builds.next_id}

func load_world(d: Dictionary) -> void:
	if d.is_empty():
		return
	if not SurvivalSave.same_chart(d):
		push_warning("the survival save was made on another chart: the world starts fresh")
		return
	seed_v = int(d.get("seed", seed_v))
	var c: Dictionary = d.get("cells", {})
	for k in c:
		var xy := String(k).split(",")
		if xy.size() != 2:
			continue
		var info: Dictionary = cell_info(Vector2i(int(xy[0]), int(xy[1])))
		var v: Array = c[k]
		info["dead"] = int(v[0])
		info["regrow"] = float(v[1])
	loot.load_state(d.get("loot", {}))
	builds.next_id = maxi(int(d.get("next_build", 1)), 1)
	builds.load_state(d.get("builds", []))

## Write this player and the world now: alone or hosting. A client's player
## is the server's to keep (`NetSurvival`); a server writes its own.
func save_now() -> void:
	if world == null or loot == null or remote:
		return
	if host_side():
		SurvivalSave.save_world(shard(), world_state())
	if not server_only and not NetLink.mirroring() and _awaiting < 0.0:
		var r := record()
		if not r.is_empty():
			SurvivalSave.save_player(SurvivalSave.my_token(), r)

## What the server kept of this player, or nothing for somebody new.
func restore_from_server(rec: Dictionary) -> void:
	if _awaiting < 0.0 and lives > 0:
		return
	_awaiting = -1.0
	_new_life(rec)

## Everything there is of the world, gone: the saves have been cleared.
func wipe_world() -> void:
	for z in zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	zombies.clear()
	cells.clear()
	loot.reset()
	builds.clear_all()
	kills = 0
	deaths = 0
	lives = 0
	best_t = 0.0
	if not server_only:
		if is_instance_valid(world.tank):
			world.crew.leave_tank()
		_new_life()

# ------------------------------------------------------------------ a life
## A road outside a town, a car on it and a man in the car with a pistol.
##
## `rec` is this player as he was kept (`record`): a man still alive comes
## back where he was, as he was -- in his car if he was in one -- and somebody
## who died, or is new, starts on the road. What he has done is kept either way.
func _new_life(rec: Dictionary = {}) -> void:
	if not rec.is_empty():
		kills = int(rec.get("kills", kills))
		deaths = int(rec.get("deaths", deaths))
		lives = int(rec.get("lives", lives))
		best_t = float(rec.get("best_t", best_t))
	Gathering.load_from(rec.get("pouch"))
	var back: bool = not rec.is_empty() and not bool(rec.get("dead", true)) and rec.has("pos") \
		and SurvivalSave.same_chart(rec) and _kit_ok(rec.get("kit"))
	if not back:
		lives += 1
	life_t = float(rec.get("life_t", 0.0)) if back else 0.0
	_dead_t = -1.0
	var spot: Array = _start_spot()
	var at: Vector3 = spot[0]
	var yaw: float = spot[1]
	if back:
		at = SurvivalSave.unvec(rec["pos"])
		yaw = float(rec.get("yaw", 0.0))
		# on whatever is there now: the ground, or a floor that is still up
		at.y = maxf(Sim.height_at(at.x, at.z), Obstacles.floor_under(at.x, at.z, at.y + 0.4))
	if is_instance_valid(world.walker):
		world.walker.queue_free()
		world.walker = null
	var in_car: String = String(rec.get("car", "")) if back else "?"
	world.crew.spawn_walker(at + (Basis(Vector3.UP, yaw) * Vector3(-3.5, 0.0, 0.0) if in_car != "" else Vector3.ZERO))
	var w: Walker = world.walker
	if back:
		kit = (rec["kit"] as Dictionary).duplicate(true)
	else:
		var pistol: int = Firearm.index_of("pistol")
		var rounds: Array = []
		var spare: Array = []
		for i in Firearm.KIT.size():
			rounds.append(0)
			spare.append(0)
		rounds[pistol] = int(Firearm.KIT[pistol]["mag"])
		spare[pistol] = int(Firearm.KIT[pistol]["mag"])
		kit = {"slots": [pistol], "slot": 0, "rounds": rounds, "spare": spare, "health": 100.0}
	unstow(w)
	if back and in_car == "":
		w.yaw = yaw
	if in_car != "":
		var kinds := ["car_hatch", "car_saloon", "car_estate", "car_pickup", "car_suv", "car_taxi"]
		var kind: String = in_car if in_car in kinds else kinds[_rng.randi() % kinds.size()]
		car = world._spawn_tank(at, yaw, 0, kind)
		world.crew.enter_tank(car)
	# what is kept if the game goes before the next save
	_last_rec = {}
	record.call_deferred()
	if back:
		Sim.report("back where you left off — %s survived so far" % clock(life_t), Sim.Ev.INFO)
	elif lives > 1:
		Sim.report("back on the road with a car and a pistol — life %d" % lives, Sim.Ev.INFO)

## Whether a kept kit is one this build of the game can carry; and if it is from an
## older one, brought up to it.
func _kit_ok(k: Variant) -> bool:
	if not (k is Dictionary):
		return false
	var d: Dictionary = k
	for key in ["slots", "slot", "rounds", "spare", "health"]:
		if not d.has(key):
			return false
	# Weapons are only ever added at the end of the table, so a kit kept before the last
	# of them were is right in all it has, and short by those: none of them. It was
	# turned down for that, and the man came back with a pistol.
	for key in ["rounds", "spare"]:
		var n: Array = d[key]
		if n.size() > Firearm.KIT.size():
			return false
		while n.size() < Firearm.KIT.size():
			n.append(0)
	# (JSON has no whole numbers. A pistol read back as 4.0 was none of his to
	# `slots.has(4)`: the rounds of another one he found were not offered him, and taking
	# it, he lost what was in his own.)
	for key in ["slots", "rounds", "spare"]:
		var n: Array = d[key]
		for i in n.size():
			n[i] = int(n[i])
	if (d["slots"] as Array).is_empty():
		return false
	for s in d["slots"]:
		if int(s) < 0 or int(s) >= Firearm.KIT.size():
			return false
	return true

## Where a life starts: on a road a few hundred metres out of a town, facing
## into it. [position, yaw].
## Why start spots were turned down, for the harness.
var start_why: Dictionary = {}

func _start_spot() -> Array:
	if start_at != Vector3.INF:
		return [Vector3(start_at.x, Sim.height_at(start_at.x, start_at.z), start_at.z), 0.0]
	var sites: Array = Scenery.current.sites if Scenery.current != null else []
	# The stretches on the ground. `road_lines` is every line whole, bridges and
	# tunnels included, and a start picked on one of those put the car on the
	# valley floor under the deck or on the hill over the bore -- ninety metres
	# from any road it could drive on.
	var legs: Array = Sim.roads.ROADS if Sim.roads != null else []
	start_why = {"sites": sites.size(), "legs": legs.size()}
	for k in 40:
		if sites.is_empty() or legs.is_empty():
			break
		var st: Dictionary = sites[_rng.randi() % sites.size()]
		var c: Vector2 = st["c"]
		var want: float = float(st.get("r", 150.0)) + _rng.randf_range(220.0, 420.0)
		# the point on any road nearest that far out from the town, sampled
		# along each stretch so a long straight one is not missed
		var best := Vector2.INF
		var best_dir := Vector2.ZERO
		var best_e := 40.0
		for leg in legs:
			var a: Vector2 = leg[0]
			var b: Vector2 = leg[1]
			if minf(a.distance_to(c), b.distance_to(c)) > want + a.distance_to(b) + 40.0:
				continue
			var n: int = maxi(int(a.distance_to(b) / 15.0), 1)
			for j in n + 1:
				var q: Vector2 = a.lerp(b, float(j) / float(n))
				var e: float = absf(q.distance_to(c) - want)
				if e < best_e:
					best_e = e
					best = q
					best_dir = b - a
		if best == Vector2.INF:
			start_why["far"] = int(start_why.get("far", 0)) + 1
			continue
		var at := Vector3(best.x, Sim.height_at(best.x, best.y), best.y)
		if _wet(at) or Obstacles.blocks(at + Vector3(0, 1.0, 0), 3.0) >= 0:
			start_why["blocked"] = int(start_why.get("blocked", 0)) + 1
			continue
		# along the road, the way that goes towards the town
		if best_dir.dot(c - best) < 0.0:
			best_dir = -best_dir
		return [at, atan2(-best_dir.x, -best_dir.y)]
	# no roads: beside the field
	return [Vector3(-300.0, Sim.height_at(-300.0, 600.0), 600.0), 0.0]

## What the survivor has on him, kept while he is in a car: the walker is
## freed when he gets in and a new one made when he gets out (`Crew`).
var kit: Dictionary = {}

func stow(w: Walker) -> void:
	if w.dead:
		return
	var rounds: Array = w._rounds.duplicate()
	var spare: Array = w._spare.duplicate()
	rounds[w.kit_idx] = w.ammo
	spare[w.kit_idx] = w.spare
	kit = {"slots": w.slots.duplicate(), "slot": w.slot, "rounds": rounds, "spare": spare,
		"health": w.health}

## He is on foot again: the same man, with the same things and the same wounds.
func unstow(w: Walker) -> void:
	w.arena = self
	w.side = 0
	w.regen = false
	w.grenades = 0
	w.lobs = 0
	w.equip_n = 0
	if kit.is_empty():
		return
	w.slots = (kit["slots"] as Array).duplicate()
	w._rounds = (kit["rounds"] as Array).duplicate()
	w._spare = (kit["spare"] as Array).duplicate()
	w.slot = clampi(int(kit["slot"]), 0, w.slots.size() - 1)
	w._mods = {}
	w._take_up(int(w.slots[w.slot]), false)
	w.health = float(kit["health"])

func player_died() -> void:
	if _dead_t >= 0.0:
		return
	deaths += 1
	best_t = maxf(best_t, life_t)
	_dead_t = 0.0
	# kept as dead at once: a man who quits while he lies there starts again
	if NetLink.mirroring():
		Sim.net.survival.push(record())
	else:
		save_now()
	mode.result = "YOU DIED — survived %s, %d of them put down" % [clock(life_t), kills]
	Sim.report(mode.result, Sim.Ev.BAD)

## The car went with him in it.
func car_lost() -> void:
	if is_instance_valid(world.tank) and world.tank == car:
		world.crew.leave_tank()
	Sim.report("the car is finished — on foot now", Sim.Ev.BAD)

static func clock(t: float) -> String:
	return "%d:%02d" % [int(t / 60.0), int(fmod(t, 60.0))]

# ------------------------------------------------------------------ you
## Where the living one is: in the car or on foot.
func you() -> Vector3:
	if is_instance_valid(world.tank) and world.tank.alive and world.tank.is_inside_tree():
		return world.tank.global_position
	if is_instance_valid(world.walker) and world.walker.is_inside_tree():
		return world.walker.global_position
	return Vector3.INF

func _process(delta: float) -> void:
	if world == null:
		return
	if server_only:
		_tick -= delta
		_save_t -= delta
		if _tick <= 0.0:
			_tick = TICK
			_host_tick()
		if _save_t <= 0.0:
			_save_t = ServerConfig.autosave_sec
			save_now()
		return
	if _awaiting >= 0.0:
		# told nothing by the server in time: a new life, on the road
		_awaiting -= delta
		if _awaiting < 0.0:
			Sim.report("the server did not say where you were — starting on the road", Sim.Ev.INFO)
			_new_life()
		return
	_save_t -= delta
	if _save_t <= 0.0:
		_save_t = 20.0
		if not NetLink.mirroring():
			save_now()
	if NetLink.mirroring():
		_push_t -= delta
		if _push_t <= 0.0:
			_push_t = 3.0
			Sim.net.survival.push(record())
	if _dead_t >= 0.0:
		_dead_t += delta
		if _dead_t >= RESPAWN:
			mode.result = ""
			_new_life()
		return
	life_t += delta
	var me: Vector3 = you()
	if me == Vector3.INF:
		return
	centre = Vector2(me.x, me.z)
	_under_wheels()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	var _p := Sim.prof_at()
	if not host_side():
		# In a session the host has the dead, round every one of the
		# living, and this machine is shown them (`NetUnits`).
		loot.tick()
		Sim.prof_end(&"zombies", _p)
		return
	_host_tick()
	Sim.prof_end(&"zombies", _p)

## The dead round every one of the living, the loot, and the squares of the
## country slowly filling up again: this machine's to do, alone, hosting or
## serving.
func _host_tick() -> void:
	var everyone: Array = players()
	_living = everyone
	_keep(everyone)
	for p in everyone:
		_people(p)
	loot.tick()
	for c in cells:
		var cd: Dictionary = cells[c]
		if int(cd["dead"]) > 0:
			cd["regrow"] = float(cd["regrow"]) - TICK
			if float(cd["regrow"]) <= 0.0:
				cd["dead"] = int(cd["dead"]) - 1
				cd["regrow"] = REGROW

## Everyone living this tick: nothing is put down on top of any of them.
var _living: Array = []

## Whether the dead are this machine's to run: alone, or the host.
func host_side() -> bool:
	return Sim.net == null or not Sim.net.active or Sim.net.is_host

## Where the living are: you, and in a session everyone else on foot or in a
## car. The country is peopled round each of them.
func players() -> Array:
	var out: Array = []
	var me: Vector3 = you()
	if me != Vector3.INF:
		out.append(me)
	if Sim.net != null and Sim.net.active:
		# on foot, in a car, in the air: wherever each of them is
		for d in [Sim.net.foot_ghosts, Sim.net.veh_ghosts, Sim.net.ghosts]:
			for pid in d:
				var g: Variant = d[pid]
				if is_instance_valid(g) and (g as Node3D).is_visible_in_tree():
					out.append((g as Node3D).global_position)
	return out

## The ones too far off from all of the living go; the ones out of mind are
## left standing.
func _keep(everyone: Array) -> void:
	var keep: Array = []
	for z in zombies:
		if not is_instance_valid(z) or not (z as Zombie).alive:
			continue
		var zz: Zombie = z
		var d := INF
		for p in everyone:
			d = minf(d, zz.global_position.distance_to(p))
		if d > DESPAWN_R and not is_instance_valid(zz.target):
			despawned += 1
			zz.queue_free()
			continue
		var awake: bool = d < AWAKE_R or is_instance_valid(zz.target)
		if zz.is_processing() != awake:
			zz.set_process(awake)
		keep.append(zz)
	zombies = keep

# ------------------------------------------------------------------ density
## How many of the dead belong in cell `c`, and whether they are a horde.
func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

func cell_mid(c: Vector2i) -> Vector3:
	var x: float = (float(c.x) + 0.5) * CELL
	var z: float = (float(c.y) + 0.5) * CELL
	return Vector3(x, Sim.height_at(x, z), z)

func cell_info(c: Vector2i) -> Dictionary:
	if cells.has(c):
		return cells[c]
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(c.x, c.y, seed_v))
	var mid: Vector3 = cell_mid(c)
	var cap := 0
	var horde := false
	var kind := "country"
	var town: float = town_weight(mid)
	if _wet(mid):
		cap = 0
		kind = "water"
	elif town > 0.0:
		# a big town is thicker with them than a village
		var size: float = _town_size(mid)
		cap = roundi(lerpf(2.0, lerpf(6.0, 14.0, size), town) * r.randf_range(0.75, 1.25))
		kind = "town"
	else:
		var road: bool = Sim.roads != null and Sim.roads.road_distance(mid.x, mid.z, CELL) < CELL * 0.5
		cap = r.randi_range(1, 3) if road else (1 if r.randf() < 0.45 else 0)
		kind = "road" if road else "country"
	# where the people were made to stay: the airfields' aprons and hangars,
	# the army's depot. Thick with them, a horde as often as not.
	var post: float = _post_weight(mid)
	if post > 0.0 and kind != "water":
		cap += roundi(lerpf(4.0, 16.0, post) * r.randf_range(0.8, 1.2))
		kind = "post"
	# A horde: a crowd of them together, anywhere but the water. A big town
	# has more of them, and bigger -- a city's square can have a hundred --
	# and the posts most of all.
	var horde_p: float = 0.035
	var horde_n := Vector2i(14, 26)
	if kind == "town":
		var big: float = _town_size(mid)
		horde_p = lerpf(0.05, 0.16, big * town)
		horde_n = Vector2i(roundi(lerpf(14.0, 28.0, big)), roundi(lerpf(26.0, 60.0, big)))
	elif kind == "post":
		horde_p = lerpf(0.2, 0.5, post)
		horde_n = Vector2i(20, 45)
	if kind != "water" and r.randf() < horde_p:
		cap += r.randi_range(horde_n.x, horde_n.y)
		horde = true
	var anchor := Vector3.INF
	if horde:
		var ax: float = mid.x + r.randf_range(-CELL * 0.3, CELL * 0.3)
		var az: float = mid.z + r.randf_range(-CELL * 0.3, CELL * 0.3)
		anchor = Vector3(ax, Sim.height_at(ax, az), az)
	var info := {"cap": cap, "dead": 0, "regrow": REGROW, "horde": horde, "anchor": anchor,
		"kind": kind}
	cells[c] = info
	return info

## 1 in the middle of a town, falling to 0 a street or two past its edge.
func town_weight(p: Vector3) -> float:
	var best := 0.0
	if Scenery.current == null:
		return 0.0
	for st in Scenery.current.sites:
		var c: Vector2 = st["c"]
		var r: float = float(st.get("r", 150.0))
		var d: float = Vector2(p.x - c.x, p.z - c.y).length()
		best = maxf(best, 1.0 - smoothstep(r * 0.6, r + 120.0, d))
	return best

## 1 on an airfield's apron or in the depot, falling off past their edges.
func _post_weight(p: Vector3) -> float:
	var best := 0.0
	for fd in Sim.fields:
		var at: Vector2 = (fd as Dictionary)["at"]
		var d: float = Vector2(p.x - at.x, p.z - at.y).length()
		best = maxf(best, 1.0 - smoothstep(500.0, 1300.0, d))
	for ko in Sim.keep_out:
		var c: Vector2 = ko[0]
		var r: float = float(ko[1])
		best = maxf(best, 1.0 - smoothstep(r * 0.7, r + 250.0, Vector2(p.x - c.x, p.z - c.y).length()))
	return best

func _town_size(p: Vector3) -> float:
	if Scenery.current == null:
		return 0.0
	var best := 0.0
	var best_d := INF
	for st in Scenery.current.sites:
		var c: Vector2 = st["c"]
		var d: float = Vector2(p.x - c.x, p.z - c.y).length()
		if d < best_d:
			best_d = d
			best = clampf((float(st.get("r", 150.0)) - 120.0) / 260.0, 0.0, 1.0)
	return best

func _wet(p: Vector3) -> bool:
	return Sim.sea_surface(p.x, p.z) > Sim.height_at(p.x, p.z) + 0.3

## Put the dead down in the cells round you, out of your sight, a few a tick.
func _people(me: Vector3) -> void:
	var here: Dictionary = {}
	for z in zombies:
		var zc: Vector2i = (z as Zombie).cell
		here[zc] = int(here.get(zc, 0)) + 1
	# a share of the room for each of the living, in a session
	var cap: int = MAX_ALIVE + 30 * maxi(players().size() - 1, 0)
	var budget: int = mini(SPAWN_PER_TICK, cap - zombies.size())
	if budget <= 0:
		return
	var c0: Vector2i = cell_of(me)
	var span: int = ceili(ACTIVE_R / CELL)
	var want: Array = []
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			var c := Vector2i(c0.x + dx, c0.y + dz)
			var mid: Vector3 = cell_mid(c)
			if Vector2(mid.x - me.x, mid.z - me.z).length() > ACTIVE_R + CELL * 0.5:
				continue
			var info: Dictionary = cell_info(c)
			var short: int = int(info["cap"]) - int(info["dead"]) - int(here.get(c, 0))
			if short > 0:
				want.append([c, short, Vector2(mid.x - me.x, mid.z - me.z).length()])
	# the nearest first
	want.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) < float(b[2]))
	for wnt in want:
		if budget <= 0:
			break
		var c: Vector2i = wnt[0]
		for k in mini(int(wnt[1]), budget):
			var at: Vector3 = _spot_in(c, me)
			if at == Vector3.INF:
				break
			_spawn(c, at)
			budget -= 1

## Somewhere in cell `c` for one of them: in the open, on dry ground, not in
## anything, not on top of you and not where you are looking at it.
func _spot_in(c: Vector2i, me: Vector3) -> Vector3:
	var info: Dictionary = cell_info(c)
	var eye: Vector3 = me + Vector3(0, 1.6, 0)
	for k in 8:
		var p: Vector3
		if bool(info["horde"]):
			var a: Vector3 = info["anchor"]
			p = a + Vector3(_rng.randf_range(-12.0, 12.0), 0.0, _rng.randf_range(-12.0, 12.0))
		elif String(info["kind"]) == "town" and _rng.randf() < 0.3:
			p = loot.inside_spot(cell_mid(c), CELL * 0.7)
			if p == Vector3.INF:
				continue
		else:
			p = Vector3((float(c.x) + _rng.randf()) * CELL, 0.0, (float(c.y) + _rng.randf()) * CELL)
		p.y = Firearm.floor_for(Vector3(p.x, maxf(p.y, Sim.height_at(p.x, p.z)) + 1.2, p.z))
		var d: float = Vector2(p.x - me.x, p.z - me.z).length()
		if d < SPAWN_MIN or _wet(p):
			continue
		var by_other := false
		for q in _living:
			if Vector2(p.x - (q as Vector3).x, p.z - (q as Vector3).z).length() < SPAWN_MIN:
				by_other = true
		if by_other:
			continue
		if Obstacles.blocks(p + Vector3(0, 0.9, 0), Soldier.BODY_R + 0.1) >= 0:
			continue
		if d < SPAWN_SEEN and Firearm.can_see(eye, p + Vector3(0, 1.4, 0)):
			continue
		return p
	return Vector3.INF

func _spawn(c: Vector2i, at: Vector3, look := {}) -> Zombie:
	var info: Dictionary = cell_info(c)
	var z := Zombie.new()
	spawned += 1
	var look_seed: int = _rng.randi()
	z.set_meta("look_seed", look_seed)
	z.dress(look if not look.is_empty() else Zombie.roll(look_seed))
	z.runner = _rng.randf() < RUNNERS
	z.set_pace(_rng.randf_range(4.6, 5.4) if z.runner else _rng.randf_range(1.6, 2.6))
	z.health = _rng.randf_range(80.0, 120.0)
	z.bite = _rng.randf_range(14.0, 22.0)
	z.team = 1
	z.arena = self
	z.cell = c
	z.home = at
	if bool(info["horde"]):
		z.home = info["anchor"]
	z.callsign = "Runner" if z.runner else "Zombie"
	z.name = "%s %d" % [z.callsign, spawned]
	z.yaw = _rng.randf() * TAU
	add_child(z)
	z.global_position = at
	z.died.connect(_on_died)
	zombies.append(z)
	return z

func _on_died(who: Soldier, killer: Node, head: bool) -> void:
	zombies.erase(who)
	var z := who as Zombie
	if z != null:
		var info: Dictionary = cell_info(z.cell)
		info["dead"] = int(info["dead"]) + 1
	var mine: bool = is_instance_valid(killer) and (killer == world.walker or killer == car
		or (is_instance_valid(world.tank) and killer == world.tank))
	if mine:
		kills += 1
		Sim.kill("YOU", 0, who.callsign, 1, who.last_cause, head)
	elif Sim.net != null and Sim.net.active and Sim.net.is_host and is_instance_valid(killer):
		# somebody else's: his machine keeps his count
		var peer := 0
		if killer is NetMan:
			peer = (killer as NetMan).peer
		elif killer.has_meta("net_id"):
			peer = int(killer.get_meta("net_id"))
		if peer > 1:
			Sim.net.survival.credit_kill(peer, who.callsign, head)

## Driven into: the car goes through them.
func _under_wheels() -> void:
	var t: Tank = world.tank if is_instance_valid(world.tank) else null
	if t == null or not t.alive or t.linear_velocity.length() < 3.0:
		return
	var reach: float = t.hull_radius() + 0.3
	for z in zombies.duplicate():
		if not is_instance_valid(z) or not (z as Zombie).alive:
			continue
		var rel: Vector3 = (z as Node3D).global_position - t.global_position
		if absf(rel.y) > 2.5 or Vector2(rel.x, rel.z).length() > reach:
			continue
		if rel.dot(t.linear_velocity) < 0.0:
			continue
		KillFeed.cause = "roadkill"
		(z as Zombie).take_hit(600.0, t)
		KillFeed.cause = ""

# ------------------------------------------------ what a soldier asks of it
## The living: you, on foot or in the car.
func targets_of(team: int) -> Array:
	if team != 1:
		return zombies
	var out: Array = []
	if is_instance_valid(world.walker) and world.on_foot and world.walker.is_alive() \
			and not world.walker.sheltered:
		out.append(world.walker)
	elif is_instance_valid(world.tank) and world.tank.alive:
		out.append(world.tank)
	# and everyone else in the session: a bite on one goes to his machine
	# (`NetMan.take_hit`)
	for n in get_tree().get_nodes_in_group("net_men"):
		if is_instance_valid(n) and n.has_method("is_alive") and n.is_alive() \
				and (n as Node3D).is_visible_in_tree():
			out.append(n)
	return out

## A client's picture of one of the host's dead (`NetUnits`).
func adopt_ghost(z: Zombie) -> void:
	z.arena = self
	add_child(z)
	zombies.append(z)
	z.tree_exiting.connect(func() -> void: zombies.erase(z), CONNECT_ONE_SHOT)

func enemies_of(team: int) -> Array:
	return targets_of(team)

func friends_of(team: int) -> Array:
	return zombies if team == 1 else []

## A noise at `at`: every one of the dead in earshot goes to see.
func heard(at: Vector3, by_team: int, radius := 75.0) -> void:
	if by_team == 1:
		return
	for z in zombies:
		if is_instance_valid(z) and (z as Zombie).global_position.distance_to(at) < radius:
			(z as Zombie).hear(at)

func contact(_team: int, _at: Vector3) -> void:
	pass

## The whole map is out of a street fight's grid: every route is a map-wide one.
func covers(_p: Vector3, _margin := 6.0) -> bool:
	return false

func path(_from: Vector3, to: Vector3) -> PackedVector2Array:
	return PackedVector2Array([Vector2(to.x, to.z)])

func free_near(p: Vector3) -> Vector3:
	for k in 6:
		var q: Vector3 = p + (Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3)) if k > 0 else Vector3.ZERO)
		q.y = Firearm.floor_for(Vector3(q.x, maxf(q.y, Sim.height_at(q.x, q.z)) + 1.0, q.z))
		if not _wet(q) and Obstacles.blocks(q + Vector3(0, 0.9, 0), Soldier.BODY_R) < 0:
			return q
	return Vector3.INF

func find_cover(_from: Vector3, _threat: Vector3, _others: Array = []) -> Vector3:
	return Vector3.INF

func covered_from(_p: Vector3, _from: Vector3) -> bool:
	return false

func objective_for(s: Soldier) -> Vector3:
	return (s as Zombie).home if s is Zombie else s.global_position

func under_air(_team: int) -> bool:
	return false

func indoors(_p: Vector3) -> bool:
	return false

func indoor_spot(_p: Vector3) -> Vector3:
	return Vector3.INF

# ------------------------------------------------------------------ the HUD
func near_count(r := 60.0) -> int:
	var me: Vector3 = you()
	var n := 0
	for z in zombies:
		if is_instance_valid(z) and (z as Zombie).global_position.distance_to(me) < r:
			n += 1
	return n

func chasing() -> int:
	var n := 0
	for z in zombies:
		if is_instance_valid(z) and is_instance_valid((z as Zombie).target):
			n += 1
	return n

func state() -> Dictionary:
	var here: Dictionary = cell_info(cell_of(you())) if you() != Vector3.INF else {}
	return {"alive_t": life_t, "best_t": best_t, "killed": kills, "near": near_count(),
		"chasing": chasing(), "lives": lives, "dead": _dead_t >= 0.0,
		"area": String(here.get("kind", "")), "horde": bool(here.get("horde", false))}
