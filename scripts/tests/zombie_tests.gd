class_name ZombieTests
extends TestSuite
## ZOMBIE SURVIVAL, headless: how the dead look and move, where they are,
## what they notice, the loot, and a life ending and the next beginning.
##
## godot --headless --path . -- --preset=zombies:foot --zombietest
## Command-line tests: see `TestHarness`.

func parse_arg(a: String) -> bool:
	if a == "--zombietest":
		_zt = true
		return true
	return false


#region --zombietest
var _zt := false
var _bad: Array = []

func tick_zombie() -> void:
	if _zt and is_instance_valid(world.zombie_land) and world.zombie_land.lives > 0:
		_zt = false
		_run()

func _check(ok: bool, what: String) -> void:
	print("[zombie] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_bad.append(what)

func _frames(n: int) -> void:
	for i in n:
		await world.get_tree().physics_frame

func _secs(s: float) -> void:
	await _frames(int(s * Engine.physics_ticks_per_second))

## Somewhere dry and open, `r` metres from `from` along `ang` or near it.
func _open_spot(from: Vector3, r: float, ang: float) -> Vector3:
	for k in 24:
		var a: float = ang + float(k) * 0.4
		var p := Vector3(from.x + cos(a) * r, 0.0, from.z + sin(a) * r)
		p.y = Sim.height_at(p.x, p.z)
		if Sim.sea_surface(p.x, p.z) > p.y:
			continue
		if Obstacles.blocks(p + Vector3(0, 0.9, 0), 1.0) >= 0:
			continue
		return p
	return Vector3.INF

## Somewhere free in the middle of town `i`, where it is on the chart now.
func _town_point(land: ZombieLand, i: int) -> Vector3:
	var c: Vector2 = Scenery.current.sites[i]["c"]
	var at: Vector3 = land.free_near(Vector3(c.x, Sim.height_at(c.x, c.y), c.y))
	return at if at != Vector3.INF else Vector3(c.x, Sim.height_at(c.x, c.y), c.y)

## Stand him there, facing `face`.
func _put(w: Walker, at: Vector3, face := 0.0) -> void:
	w.global_position = Vector3(at.x, Firearm.floor_for(at + Vector3(0, 1.0, 0)), at.z)
	w.vel = Vector3.ZERO
	w.yaw = face

func _clear_dead(land: ZombieLand) -> void:
	for z in land.zombies.duplicate():
		if is_instance_valid(z):
			(z as Node).queue_free()
	land.zombies.clear()
	await _frames(2)

## Somewhere well out of any town, off the roads, on dry land, no horde near.
func _countryside(land: ZombieLand) -> Vector3:
	for k in 400:
		var p := Vector3(randf_range(-20000.0, 20000.0), 0.0, randf_range(-20000.0, 20000.0))
		p.y = Sim.height_at(p.x, p.z)
		if land._wet(p) or land.town_weight(p) > 0.0:
			continue
		if Sim.roads != null and Sim.roads.road_distance(p.x, p.z) < 600.0:
			continue
		var ok := true
		var c0: Vector2i = land.cell_of(p)
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				if bool(land.cell_info(Vector2i(c0.x + dx, c0.y + dz))["horde"]):
					ok = false
		if ok:
			return p
	return Vector3.INF

func _run() -> void:
	await _secs(1.0)
	var land: ZombieLand = world.zombie_land
	var t0 := Time.get_ticks_msec()

	# ---------------------------------------------------- how it starts
	_check(is_instance_valid(world.tank) and world.tank.is_civil() and not world.on_foot,
		"starts in the driver's seat of a car (%s)" % (world.tank.kind if is_instance_valid(world.tank) else "none"))
	var pistol: int = Firearm.index_of("pistol")
	# he is in the car: what he has is what he will have when he gets out
	world.crew.leave_tank()
	await _frames(5)
	var w: Walker = world.walker
	_check(is_instance_valid(w) and w.slots == [pistol], "out of the car, carrying a pistol and nothing else (%s)" % str(w.slots))
	_check(w.ammo + w.spare == 2 * int(Firearm.KIT[pistol]["mag"]), "and two magazines for it (%d + %d)" % [w.ammo, w.spare])
	_check(not w.regen and w.arena == land, "his wounds do not heal by themselves; the dead hear him")
	w.ammo -= 5
	w.health = 64.0
	world.crew.enter_tank(land.car)
	await _frames(5)
	world.crew.leave_tank()
	await _frames(5)
	w = world.walker
	_check(w.ammo + w.spare == 2 * int(Firearm.KIT[pistol]["mag"]) - 5 and absf(w.health - 64.0) < 0.1,
		"in and out of the car he is the same man: same rounds, same wounds (%d, %.0f)" % [w.ammo + w.spare, w.health])
	world.crew.enter_tank(land.car)
	await _frames(5)
	var cp: Vector3 = world.tank.global_position
	var rd: float = Sim.roads.road_distance(cp.x, cp.z) if Sim.roads != null else -1.0
	_check(rd >= 0.0 and rd < 12.0, "the car is on a road (%.1f m off it) %s" % [rd, str(land.start_why)])
	_check(land.town_weight(cp) < 0.5, "outside a town, not in the middle of one (%.2f)" % land.town_weight(cp))
	_check(world.mode != null and world.mode.mode == "zombies" and world.mode.running, "the mode is running")
	_check(not ResourceLoader.exists("res://scripts/game/zombie_horde.gd"), "no waves: the wave director is gone")

	# ---------------------------------------------------- where they are
	var town_caps: Array = []
	var road_caps: Array = []
	var land_caps: Array = []
	var hordes := 0
	var wet := 0
	var n_cells := 0
	for gx in range(-60, 60, 3):
		for gz in range(-60, 60, 3):
			var info: Dictionary = land.cell_info(Vector2i(gx, gz))
			n_cells += 1
			if String(info["kind"]) == "water":
				wet += int(info["cap"])
				continue
			if bool(info["horde"]):
				hordes += 1
				continue
			match String(info["kind"]):
				"town": town_caps.append(int(info["cap"]))
				"road": road_caps.append(int(info["cap"]))
				"country": land_caps.append(int(info["cap"]))
	var mean := func(a: Array) -> float:
		var t := 0.0
		for v in a:
			t += float(v)
		return t / maxf(float(a.size()), 1.0)
	var mt: float = mean.call(town_caps)
	var mr: float = mean.call(road_caps)
	var mc: float = mean.call(land_caps)
	print("[zombie]      %d cells: town %.1f each (%d), road %.1f (%d), country %.1f (%d), %d hordes" % [
		n_cells, mt, town_caps.size(), mr, road_caps.size(), mc, land_caps.size(), hordes])
	_check(town_caps.size() > 0 and mt > 2.5 * mr and mr > mc, "thick in the towns, fewer on the roads, fewest in the fields")
	_check(hordes > 0 and float(hordes) / float(n_cells) < 0.1, "hordes here and there, not everywhere (%d of %d)" % [hordes, n_cells])
	_check(wet == 0, "none in the water")

	# ---------------------------------------------------- what they look like
	var shirts := {}
	var lost := 0
	var armless := 0
	var styles := {}
	var limps := 0
	for i in 400:
		var lk: Dictionary = Zombie.roll(i * 7919 + 13)
		shirts[(lk["shirt"] as Color).to_html()] = true
		if not (lk["lost"] as Array).is_empty():
			lost += 1
		for part in lk["lost"]:
			if String(part).begins_with("fore"):
				armless += 1
		styles[int(lk["arms"])] = true
		if float(lk["limp"]) != 0.0:
			limps += 1
	_check(shirts.size() >= 8, "dressed differently: %d shirts among 400" % shirts.size())
	_check(lost > 50 and lost < 160, "%d of 400 missing a hand or an arm (%d forearms)" % [lost, armless])
	_check(styles.size() == 4, "four ways of holding their arms (%d)" % styles.size())
	_check(limps > 100 and limps < 300, "%d of 400 dragging a leg" % limps)

	# the bodies themselves, as built
	world.crew.leave_tank()
	await _frames(10)
	w = world.walker
	w.health = 1e6
	land.set_process(false)
	await _clear_dead(land)
	var here: Vector3 = _open_spot(w.global_position, 25.0, 0.0)
	_put(w, here)
	var c_here: Vector2i = land.cell_of(here)
	var lk_reach: Dictionary = Zombie.roll(5)
	lk_reach["arms"] = 0
	lk_reach["lost"] = []
	lk_reach["limp"] = 1.0
	var lk_hang: Dictionary = Zombie.roll(6)
	lk_hang["arms"] = 2
	lk_hang["lost"] = ["fore_l", "hand_r"]
	var far1: Vector3 = _open_spot(here, 150.0, 1.0)
	var far2: Vector3 = _open_spot(here, 150.0, 2.2)
	var zr: Zombie = land._spawn(c_here, far1, lk_reach)
	var zh: Zombie = land._spawn(c_here, far2, lk_hang)
	await _frames(3)
	var ok_body: bool = true
	for z in [zr, zh]:
		var zz: Zombie = z
		if not zz.body.civilian or zz.body.has_gun() or zz.body.wound_count < 1:
			ok_body = false
	_check(ok_body, "civilian bodies, wounded, with nothing in their hands")
	_check(zh.body.lost.has("fore_l") and zh.body.lost.has("hand_r")
		and zh.body.fore_l.get_child_count() <= 2, "the one-armed one has a stump where his left forearm was")
	var hit_l: Vector2 = zh.body.bullet_hit(zh.body.fore_l.to_global(Vector3(0, -0.15, -1.0)),
		zh.body.fore_l.to_global(Vector3(0, -0.15, 1.0)))
	_check(hit_l.x == 0.0 or hit_l.x > 0.75, "a round through where his forearm was does not hit a forearm (%.2f)" % hit_l.x)

	# arms: reaching out in front, or hanging -- never round a rifle
	await _secs(2.0)
	var reach_ok := true
	var hang_ok := true
	var worst := ""
	for k in 20:
		await _frames(6)
		var to_r: Transform3D = zr.global_transform.affine_inverse()
		for wr in [zr.body.fore_l, zr.body.fore_r]:
			var p: Vector3 = to_r * (wr as Node3D).to_global(Vector3(0, -0.28, 0))
			# out in front of him and well up off his thighs (hunched, so not shoulder high)
			if p.z > -0.25 or p.y < 0.85:
				reach_ok = false
				worst = "hand at %s, arm %s, state %d, moving %.1f" % [str(p), str(zr.body.arm_l.rotation),
					zr.state, zr.vel.length()]
		var to_h: Transform3D = zh.global_transform.affine_inverse()
		var hand_r: Vector3 = to_h * zh.body.fore_r.to_global(Vector3(0, -0.28, 0))
		if hand_r.y > 1.0 or hand_r.z < -0.35:
			hang_ok = false
	_check(reach_ok, "the reaching one has both hands out in front at chest height %s" % worst)
	_check(hang_ok, "the other's arm hangs at his side")
	var tilt: float = (zr.body.torso.global_basis.y.normalized()).dot(-zr.global_basis.z.normalized())
	_check(tilt > 0.12, "hunched forward over his feet (%.2f)" % tilt)

	# the walk: slower steps, feet barely lifted, compared with a man's
	var gait := func(dead: bool) -> Array:
		var p := Pilot.new()
		if dead:
			p.build_civilian(Zombie.roll(3))
			p.shamble = 1.0
			p.limp = 1.0
		else:
			p.build()
		world.add_child(p)
		p.global_position = here + Vector3(0, 0, 400)
		p.in_move = Vector2(0.0, 2.2)
		p.in_ready = 0.0
		var hi := -INF
		var lo := INF
		var steps0: int = p.steps
		for f in 240:
			p.animate(1.0 / 60.0)
			var fr: Vector3 = p.to_local(p.foot_r.global_position)
			if f > 30:
				hi = maxf(hi, fr.y)
				lo = minf(lo, fr.y)
		var out: Array = [p.steps - steps0, hi - lo]
		p.queue_free()
		return out
	var g_man: Array = gait.call(false)
	var g_dead: Array = gait.call(true)
	print("[zombie]      4 s at 2.2 m/s: a man %d steps, feet up %.2f; the dead %d steps, feet up %.2f" % [
		g_man[0], g_man[1], g_dead[0], g_dead[1]])
	_check(int(g_dead[0]) < int(g_man[0]) * 0.85, "the dead take slower, longer steps")
	_check(float(g_dead[1]) < float(g_man[1]) * 0.85, "and hardly lift the bad foot")

	# ---------------------------------------------------- what they notice
	await _clear_dead(land)
	var face := 0.0
	_put(w, here, face)
	var fwd := Vector3(-sin(face), 0.0, -cos(face))
	# one in front of him, facing him; one behind him, facing away
	var ahead: Vector3 = here + fwd * 38.0
	var behind: Vector3 = here - fwd * 38.0
	ahead.y = Firearm.floor_for(ahead + Vector3(0, 1.0, 0))
	behind.y = Firearm.floor_for(behind + Vector3(0, 1.0, 0))
	var za: Zombie = land._spawn(c_here, ahead)
	var zb: Zombie = land._spawn(c_here, behind)
	za.yaw = face + PI
	zb.yaw = face + PI
	za.home = ahead
	zb.home = behind
	var seen_ok: bool = Firearm.can_see(ahead + Vector3(0, 1.6, 0), here + Vector3(0, 1.6, 0))
	# held where they are and as they face: what each notices from there
	za.set_process(false)
	zb.set_process(false)
	await _frames(2)
	za._sense()
	zb._sense()
	if seen_ok:
		_check(za.target == w, "the one in front of him at 38 m sees him")
	else:
		print("[zombie]      (no clear line to the one in front: sight not tested)")
	_check(zb.target == null, "the one behind him, facing away, does not")
	w.crouching = true
	za.target = null
	za._sense()
	_check(za.target == null, "crouched, the one in front does not pick him out at 38 m")
	w.crouching = false
	za.set_process(true)
	zb.set_process(true)
	land.heard(w.global_position, 0, 75.0)
	await _secs(1.0)
	_check(zb.state == Soldier.HUNT or zb.target == w, "a shot brings the one behind him (state %d)" % zb.state)
	# they come, and they bite
	var hp0: float = w.health
	var bitten := -1.0
	for i in 120 * 60:
		await world.get_tree().physics_frame
		if w.health < hp0 - 1.0:
			bitten = float(i) / 120.0
			break
	_check(bitten >= 0.0, "they reach him and bite (%.1f s)" % bitten)

	# he gets away: out of sight and far off, they forget him
	var gone_to: Vector3 = _open_spot(here, 260.0, 0.7)
	_put(w, gone_to)
	await _secs(Zombie.FORGET + 4.0)
	var still := 0
	for z in [za, zb]:
		if is_instance_valid(z) and (z as Zombie).target == w:
			still += 1
	_check(still == 0, "two hundred and sixty metres off, they lose him (%d still after him)" % still)

	# one that finds him calls the others near it
	await _clear_dead(land)
	_put(w, here, face)
	var zc: Zombie = land._spawn(c_here, ahead)
	zc.yaw = face + PI
	zc.home = ahead
	var side_p: Vector3 = ahead + Vector3(fwd.z, 0, -fwd.x) * 14.0
	side_p.y = Firearm.floor_for(side_p + Vector3(0, 1.0, 0))
	var zd: Zombie = land._spawn(c_here, side_p)
	zd.yaw = face           # looking away from him
	zd.home = side_p
	await _secs(2.5)
	if zc.target == w:
		_check(zd.target == w or zd.state == Soldier.HUNT, "the one beside it comes too when it moans (state %d)" % zd.state)

	# ---------------------------------------------------- run over
	await _clear_dead(land)
	land.set_process(true)
	world.crew.enter_tank(land.car)
	await _frames(5)
	var car: Tank = land.car
	var road_at: Vector3 = car.global_position
	var cfwd: Vector3 = -car.global_basis.z
	var zv: Zombie = land._spawn(land.cell_of(road_at), road_at + cfwd * 9.0 + Vector3(0, 0.2, 0))
	zv.set_process(false)
	var k0: int = land.kills
	for i in 90:
		car.linear_velocity = cfwd * 14.0
		await world.get_tree().physics_frame
		if not is_instance_valid(zv) or not zv.alive:
			break
	_check(not is_instance_valid(zv) or not zv.alive, "driven into, it goes down")
	_check(land.kills == k0 + 1, "and it is counted to you (%d)" % (land.kills - k0))
	car.linear_velocity = Vector3.ZERO
	await _secs(1.0)

	# ---------------------------------------------------- the dead as you go
	world.crew.leave_tank()
	await _frames(5)
	w = world.walker
	w.health = 1e6
	w.regen = false
	var sites: Array = Scenery.current.sites
	var ti := 0
	for k in sites.size():
		if float(sites[k].get("r", 0.0)) > float(sites[ti].get("r", 0.0)):
			ti = k
	var town: Dictionary = sites[ti]
	# Read again every time it is wanted: the biggest town can be a couple of
	# hundred kilometres from where the car started, and going there moves the
	# chart, which renumbers the world but not a position kept in here.
	var in_town: Vector3 = _town_point(land, ti)
	await _clear_dead(land)
	_put(w, in_town)
	var near_spawn := 0
	var seen := {}
	for i in 120 * 12:
		await world.get_tree().physics_frame
		for z in land.zombies:
			if not seen.has(z):
				seen[z] = true
				var dz: float = (z as Zombie).global_position.distance_to(w.global_position)
				# put down nearer than allowed (they have had a tick to walk)
				if dz < ZombieLand.SPAWN_MIN - 3.0:
					near_spawn += 1
		# this is a count, not a fight
		w.health = 1e6
	var town_n: int = land.zombies.size()
	_check(near_spawn == 0, "none put down within %d m of him (%d were)" % [int(ZombieLand.SPAWN_MIN), near_spawn])
	var field: Vector3 = _countryside(land)
	await _clear_dead(land)
	_put(w, field)
	for i in 120 * 12:
		await world.get_tree().physics_frame
		w.health = 1e6
	var field_n: int = land.zombies.size()
	print("[zombie]      round him after 12 s: %d in %s, %d out in the country" % [town_n, String(town.get("name", "town")), field_n])
	_check(town_n > field_n * 2 and town_n >= 12, "a town has far more of them about than the fields")
	_check(land.zombies.size() <= ZombieLand.MAX_ALIVE, "never more than %d at once" % ZombieLand.MAX_ALIVE)
	# back to town, then away: the ones left behind are taken away
	in_town = _town_point(land, ti)
	_put(w, in_town)
	await _secs(8.0)
	var before: int = land.despawned
	in_town = _town_point(land, ti)
	var far_away: Vector3 = _open_spot(in_town, 1500.0, 0.3)
	_put(w, far_away)
	await _secs(3.0)
	var left_far := 0
	for z in land.zombies:
		if (z as Zombie).global_position.distance_to(w.global_position) > ZombieLand.DESPAWN_R + 10.0 \
				and not is_instance_valid((z as Zombie).target):
			left_far += 1
	_check(land.despawned > before and left_far == 0, "a kilometre and a half on, the ones behind are gone (%d taken away)" % [
		land.despawned - before])
	# the dead you killed stay dead there
	in_town = _town_point(land, ti)
	var tinfo: Dictionary = land.cell_info(land.cell_of(in_town))
	tinfo["dead"] = int(tinfo["cap"])
	var refill := 0
	_put(w, in_town)
	await _clear_dead(land)
	await _secs(3.0)
	for z in land.zombies:
		if (z as Zombie).cell == land.cell_of(in_town):
			refill += 1
	_check(refill == 0, "a cleared part of town stays clear (%d came back)" % refill)
	tinfo["dead"] = 0

	# ---------------------------------------------------- loot
	in_town = _town_point(land, ti)
	var stocked := false
	var stock_why := ""
	for i in 120 * 90:
		await world.get_tree().physics_frame
		w.health = 1e6
		if i % 120 == 0:
			var n_live := 0
			for e in land.loot.placed:
				if is_instance_valid(e[3]):
					n_live += 1
			# every town set standing near him stocked, and something lying in them
			var pending := false
			var mine: TownSet = null
			for t in TownSet.live:
				if is_instance_valid(t) and Vector2(in_town.x - (t as TownSet).centre.x,
						in_town.z - (t as TownSet).centre.y).length() < TownSet.HALF:
					mine = t
			if mine == null or mine.building or not land.loot._stocked.has(mine):
				pending = true
			stock_why = "%d live sets, his %s, %d lying" % [TownSet.live.size(),
				"none" if mine == null else ("building" if mine.building else
				("stocked" if land.loot._stocked.has(mine) else "waiting")), n_live]
			if n_live > 0 and not pending:
				stocked = true
				break
	_check(stocked, "the town's buildings are stocked once it is standing (%s)" % stock_why)
	if stocked:
		var kinds := {}
		var weapons := 0
		var inside := 0
		var on_ground_floor := 0
		var lying: Array = []
		for e in land.loot.placed:
			if is_instance_valid(e[3]):
				lying.append(e)
		for e in lying:
			kinds[String(e[0])] = int(kinds.get(String(e[0]), 0)) + 1
			if not String(e[2]) in ["ammo", "medkit"]:
				weapons += 1
			var at: Vector3 = e[1]
			if absf(at.y - Sim.height_at(at.x, at.z)) < 1.0:
				on_ground_floor += 1
			var in_one := false
			for ts in TownSet.live:
				for room in ZombieLoot.rooms_of(ts):
					var rc: Vector3 = room[0]
					var hv: Vector2 = room[1]
					var lp: Vector3 = Basis(Vector3.UP, float(room[2])).inverse() * (at - rc)
					if absf(lp.x) < hv.x and absf(lp.z) < hv.y:
						in_one = true
			if in_one:
				inside += 1
		print("[zombie]      stocked: %s; %d weapons" % [str(kinds), weapons])
		_check(kinds.has("house") and kinds.has("police"), "houses and the police station have things in them")
		_check(weapons > 0, "weapons among it")
		_check(inside >= lying.size() - int(kinds.get("military", 0)),
			"all of it inside buildings, but what is round the army trucks (%d of %d)" % [inside, lying.size()])
		_check(on_ground_floor == lying.size(), "on the ground floor (%d of %d)" % [on_ground_floor, lying.size()])
		var lasting := true
		for n in world.get_tree().get_nodes_in_group("pickups"):
			if n is Firearm.Drop and (n as Firearm.Drop).life < 1e6:
				lasting = false
		_check(lasting, "what is found does not vanish after a minute")
	# picked up: a long gun goes beside the pistol, a box is rounds, a kit is health
	var d := Firearm.Drop.new()
	d.kit = "shotgun"
	d.rounds = 4
	d.life = INF
	world.add_child(d)
	d.global_position = w.global_position
	w._take(d)
	_check(w.slots.size() == 2 and w.slots.has(pistol) and w.slots.has(Firearm.index_of("shotgun")),
		"a shotgun goes beside the pistol, not in place of it (%s)" % str(w.slots))
	var spare0: int = w.spare
	var box := ZombieLoot.Supply.new()
	box.what = "ammo"
	world.add_child(box)
	box.global_position = w.global_position
	w._take(box)
	_check(w.spare > spare0, "an ammunition box is rounds (%d -> %d)" % [spare0, w.spare])
	w.health = 30.0
	var kit := ZombieLoot.Supply.new()
	kit.what = "medkit"
	world.add_child(kit)
	kit.global_position = w.global_position
	w._take(kit)
	_check(w.health > 70.0, "a first aid kit is health (%.0f)" % w.health)

	# ---------------------------------------------------- the cost of them
	var cost := func(secs: float) -> float:
		var work := 0.0
		var n := 0
		for i in int(secs * 120.0):
			await world.get_tree().physics_frame
			w.health = 1e6
			work += (Performance.get_monitor(Performance.TIME_PROCESS)
				+ Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
			n += 1
		return work / maxf(float(n), 1.0)
	await _secs(4.0)
	var n_about: int = land.zombies.size()
	Sim.profiling = true
	Sim.prof_reset()
	var with_ms: float = await cost.call(4.0)
	var top: Array = Sim.prof_report().slice(0, 8)
	Sim.profiling = false
	land.set_process(false)
	await _clear_dead(land)
	await _secs(1.0)
	var without_ms: float = await cost.call(3.0)
	land.set_process(true)
	print("[zombie]      %d about: %.2f ms of process + physics a frame; %.2f ms with none (headless)" % [
		n_about, with_ms, without_ms])
	for e in top:
		print("[zombie]        %s %.0f us a frame (%d)" % [e[0], float(e[1]), int(e[2])])

	# ---------------------------------------------------- dying, and again
	var lives0: int = land.lives
	# the next life near here, so this town and what is in it stays standing
	in_town = _town_point(land, ti)
	land.start_at = _open_spot(in_town, 420.0, 2.0)
	var loot_n: int = world.get_tree().get_nodes_in_group("pickups").size()
	w.health = 10.0
	w.take_hit(500.0, null)
	await _frames(10)
	_check(String(world.mode.result).begins_with("YOU DIED"), "killed: '%s'" % world.mode.result)
	await _secs(ZombieLand.RESPAWN + 1.5)
	_check(land.lives == lives0 + 1, "back again (life %d)" % land.lives)
	_check(is_instance_valid(world.tank) and world.tank.is_civil() and not world.on_foot,
		"in a car again")
	world.crew.leave_tank()
	await _frames(5)
	_check(is_instance_valid(world.walker) and world.walker.slots == [pistol] and world.walker.health >= 99.0,
		"as somebody new: a pistol and nothing else, unhurt (%s)" % (str(world.walker.slots) if is_instance_valid(world.walker) else "-"))
	_check(String(world.mode.result) == "" and world.mode.running, "and the game goes on")
	_check(world.get_tree().get_nodes_in_group("pickups").size() >= loot_n - 1,
		"what was lying about is still lying about")

	print("[zombie] %.0f s" % (float(Time.get_ticks_msec() - t0) * 0.001))
	print("[zombie] RESULT: %s" % ("ok" if _bad.is_empty() else "FAILED — " + "; ".join(_bad)))
	world.get_tree().quit()
#endregion
