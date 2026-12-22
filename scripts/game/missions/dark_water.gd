extends CampaignMission
## DARK WATER. Night, a storm, a freighter making for the coast in the gulf with
## the guidance sets for their SAM belt in her hold. In by helicopter, down
## the ropes onto her stern; up through the superstructure to the bridge to
## stop her; forward over the container deck to the hatch; down into the hold
## to find the cargo and put charges on it; and out to the bow, where the
## helicopter comes back for whoever gets there before the charges go.
##
## Everything is on `CargoShip`'s decks, and she is under way until she is
## stopped from her bridge: a place on her is asked for where it is now
## (`sp`, `ship.w`) whenever it is wanted, and anything that waits on one
## (`reach3`, `hold_at`) keeps it in her frame. The helicopters fly station on
## her (`InsertionHelo.ref`).

var ship: CargoShip
var helo: InsertionHelo
var mates: Array = []
## Men being carried, and where in the helicopter: [Soldier, seat] each.
var _carried: Array = []
var _carrier: InsertionHelo = null
## Seconds left on the charges once they are set; INF before.
var _fuse := INF

func run() -> void:
	ship = c.ship
	var deck: float = CargoShip.DECK
	# ---- the ride in
	helo = InsertionHelo.new()
	helo.name = "Stallion 1"
	helo.ref = ship
	world.add_child(helo)
	c.own(helo)
	# over her stern, wherever she has got to: asked fresh each time
	var hover := func() -> Vector3: return ship.w(0.0, deck + 15.0, 66.4)
	helo.place(hover.call() + Vector3(-60.0, 45.0, 760.0), 0.0)
	mates = squad(["Sgt. Marsh", "Pvt. Duarte", "Pvt. Kowalski"], sp("stern"))
	(mates[0] as Soldier).health = 6000.0
	var lead: Array = [mates[0]]
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Marsh was killed.")
	_board(helo, mates, [1, 2, 3])
	var me_w: Walker = world.walker
	if is_instance_valid(me_w):
		me_w.ride = helo
		me_w.ride_at = InsertionHelo.seat(0)
		# out of the starboard door
		me_w.yaw = -PI * 0.5
		me_w.pitch = -0.15
	c.tick.connect(_carry)
	await wait(3.0)
	say("Stallion 1", "Viper Two-One, two minutes. Sea state's climbing — I'll give you thirty seconds over her stern and not one more.", HQ)
	say("Sgt. Marsh", "Copy, Stallion. Lights on the water, there she is. She's making twelve knots for the coast.")
	say("Lantern", "Two-One, Lantern. That's the Corvina Star. Manifest says tractor parts. She's carrying the guidance sets for their whole SAM belt. They do not reach shore.", HQ)
	say("Sgt. Marsh", "Stop the ship, find the cargo, sink it. Reyes, right-hand rope, straight after me. Weapons tight till we're down.")
	objective("Stand by to fast-rope")
	helo.go_to(hover.call(), 0.0, 24.0)
	await until(func() -> bool: return not helo.is_moving())
	# (the scripted run does not wait the flight out: it is put there)
	if auto:
		helo.place(hover.call(), 0.0)
	await talk()
	# ---- down the ropes
	helo.ropes(helo.rope_top(0).y - ship.w(0, deck, 0).y)
	say("Stallion 1", "Over the deck. Ropes, ropes, ropes!", HQ)
	_slide(mates[0], 0, 0.3)
	_slide(mates[1], 1, 0.5)
	_slide(mates[2], 1, 2.4)
	await wait(1.6)
	objective("Fast-rope to the deck", sp("rope_r"))
	var key := Sim.keys.label(&"interact")
	c.hud.prompt = "Press %s to fast-rope" % key
	var waited := 0.0
	while not auto and not c.over and not Sim.tapped(&"interact") and waited < 12.0:
		waited += await c.tick
	c.hud.prompt = ""
	if is_instance_valid(me_w):
		me_w.ride = null
		if auto:
			me_w.global_position = sp("rope_r")
		else:
			var top: Vector3 = helo.rope_top(0)
			me_w.global_position = top - Vector3(0.0, 1.7, 0.0)
			me_w.rope = top
			# the rope goes where the helicopter goes, holding station on her
			while me_w.rope != Vector3.INF and not c.over:
				if is_instance_valid(helo):
					me_w.rope = helo.rope_top(0)
				await c.tick
	done()
	checkpoint()
	# the deck watch: out of the aft door and round the sides at the noise,
	# once he is down and can do something about it
	var stern_guys: Array = crew([
		[sp("aft_door"), "ak", false],
		[ship.w(-11.5, deck, 50.0), "ak", false],
		[ship.w(11.5, deck, 54.0), "smg", false],
		[ship.w(-8.0, deck, 77.0), "ak", true],
	])
	await wait(1.5)
	helo.ropes(0.0)
	helo.go_to(ship.w(-420.0, deck + 70.0, 260.0), -PI * 0.6, 18.0)
	say("Stallion 1", "Two-One, you're down. Stallion's clearing to the west. Call me for the pick-up.", HQ)
	# the bridge knows they have company: she puts her helm over
	ship.steer(deg_to_rad(22.0))
	# ---- the stern
	say("Pvt. Kowalski", "Contact! Aft door!")
	say("Sgt. Marsh", "She's coming round to port — they know we're aboard. Bridge, fast as you like.")
	objective("Clear the stern deck", sp("stern"))
	await cleared(stern_guys)
	done()
	say("Sgt. Marsh", "Stern's clear. Bridge is three decks up. Inside, on me — nice and tight.")
	checkpoint()
	# ---- up through the superstructure to the bridge
	var _l0: Array = crew([
		[sp("galley"), "smg", true],
		[sp("mess"), "pistol", true],
		[ship.w(-8.5, deck, 38.0), "ak", true],
		[sp("quarters"), "shotgun", true],
	])
	var _l1: Array = crew([
		[sp("cabin_port"), "smg", true],
		[sp("cabin_stbd"), "ak", true],
		[sp("corridor1"), "ak", true],
	])
	var bridge: Array = crew([
		[sp("bridge_port"), "ak", true],
		[sp("bridge_stbd"), "smg", true],
		[sp("chart_room"), "pistol", true],
		[sp("bridge"), "ak", true],
	])
	await talk()
	objective("Get inside", sp("aft_door"))
	await reach3(ship.w(0.0, deck, 58.0), 4.0)
	done()
	say("Sgt. Marsh", "Galley left, mess beyond it. Stairs are starboard side, aft. Clear as you go.")
	objective("Take the bridge", sp("bridge"))
	await reach3(sp("bridge"), 9.0)
	if alive(bridge) > 0:
		say("Sgt. Marsh", "Bridge! Drop them!")
		await cleared(bridge)
	done()
	checkpoint()
	say("Sgt. Marsh", "Bridge is ours. Reyes — engine controls, centre console. All stop.")
	objective("Stop the engines", sp("helm"))
	await hold_at(sp("helm"), 3.0, "Hold %s to ring down all stop")
	done()
	ship.engines(0.0)
	Sfx.play_at(world.get_tree().current_scene, "servo", sp("helm_look"), -4.0, 0.6, 40.0)
	say("Sgt. Marsh", "Lantern, Two-One. All stop on the Corvina Star — she's losing way. Dead in the water inside two minutes.")
	say("Lantern", "Good copy, Two-One. Now the cargo. Expect company on the deck — you've woken the whole ship.", HQ)
	checkpoint()
	# ---- forward over the containers
	var deck_a: Array = crew([
		[sp("aft_deck"), "ak", false],
		[ship.w(-7.0, deck, 22.0), "ak", true],
		[ship.w(11.5, deck, 12.0), "smg", true],
		[ship.w(0.0, deck, 8.0), "ak", true],
	])
	var _deck_b: Array = crew([
		[ship.w(-11.5, deck, -6.0), "ak", true],
		[ship.w(1.5, deck, 1.0), "shotgun", true],
		[ship.w(8.0, deck, -19.0), "ak", true],
		[ship.w(0.0, deck, -12.0), "dmr", true],
	])
	var deck_c: Array = crew([
		[sp("perch_1"), "dmr", true],
		[sp("perch_2"), "ak", true],
		[ship.w(-1.0, deck, -30.0), "ak", true],
		[ship.w(-9.0, deck, -39.0), "smg", true],
		[ship.w(8.0, deck, -40.5), "ak", true],
	])
	await talk()
	say("Sgt. Marsh", "Hold's forward — the aft hatch is dogged shut. Down the middle of the stacks and watch the tops of them.")
	objective("Fight forward to the hold hatch", sp("fore_hatch"))
	move_squad(Vector3.INF)
	await until(func() -> bool: return dist3(sp("aft_deck")) < 12.0 or alive(deck_a) < 3)
	say("Pvt. Duarte", "On the deck, front! Between the stacks!")
	await until(func() -> bool: return alive(deck_a) == 0 or dist3(ship.w(0, deck, 0.0)) < 10.0)
	checkpoint()
	say("Pvt. Kowalski", "Up top! On the containers!")
	await reach3(sp("fore_hatch"), 5.0)
	if alive(deck_c) > 0:
		objective("Clear the hatch", sp("fore_hatch"))
		await cleared(deck_c, 0)
	done()
	checkpoint()
	# ---- the hold
	say("Sgt. Marsh", "Duarte, Kowalski — hold this hatch. Nobody comes down behind us. Reyes, with me.")
	_post(1, ship.w(-10.0, deck, -41.0))
	_post(2, ship.w(8.5, deck, -38.0))
	var hold: Array = crew([
		[ship.w(-9.0, CargoShip.HOLD, -27.0), "ak", true],
		[ship.w(9.0, CargoShip.HOLD, -17.0), "smg", true],
		[ship.w(-5.0, CargoShip.HOLD, -20.0), "ak", true],
		[ship.w(9.0, CargoShip.HOLD, -7.0), "shotgun", true],
		[ship.w(-9.0, CargoShip.HOLD, 3.0), "ak", true],
		[ship.w(4.0, CargoShip.HOLD, 9.0), "dmr", true],
		[ship.w(-3.0, CargoShip.HOLD, 15.0), "ak", true],
	])
	objective("Find the cargo", sp("cargo"))
	await reach3(ship.w(0.0, CargoShip.HOLD, -30.0), 6.0)
	say("Sgt. Marsh", "Hold's lit. They're in here. Slow.")
	await until(func() -> bool: return dist3(sp("cargo")) < 9.0 or alive(hold) == 0)
	say("Sgt. Marsh", "That's it — olive cases on cradles, tarp half off. Stencils match. Lantern, we have the cargo.")
	say("Lantern", "Confirmed, Two-One. Sink it.", HQ)
	if alive(hold) > 0:
		objective("Clear the hold", sp("cargo"))
		await cleared(hold, 0)
	done()
	checkpoint()
	objective("Plant the charges on the cargo", sp("cargo"))
	await hold_at(sp("cargo"), 4.0, "Hold %s to plant the charges")
	done()
	# ---- out, with the clock running
	var fuse := 100.0
	say("Sgt. Marsh", "Charges set — a hundred seconds! Topside, go!")
	say("Sgt. Marsh", "Stallion, Two-One. Pick-up at the bow, one minute forty and counting.")
	say("Stallion 1", "Moving. Bow, one minute.", HQ)
	_post(1, Vector3.INF)
	_post(2, Vector3.INF)
	move_squad(Vector3.INF)
	# they come for the hatch from the bow and down the side walkways
	fight.push[1] = sp("fore_hatch")
	var counter: Array = []
	counter.append_array(wave_on(5, ship.w(0.0, deck, -66.0), ["ak", "ak", "smg", "shotgun", "ak"]))
	counter.append_array(wave_on(3, ship.w(11.5, deck, -26.0), ["ak", "smg", "ak"]))
	_fuse = fuse if not auto else 30.0
	c.tick.connect(_tick_fuse)
	c.fail_when(func() -> bool: return _fuse <= 0.0, "You were still aboard when the charges went.")
	objective("Get out of the hold", sp("fore_hatch"))
	await reach3(sp("fore_hatch"), 5.0)
	done()
	checkpoint()
	# the ride out comes in over the bow and holds low beside it
	var out := InsertionHelo.new()
	out.name = "Stallion 1 (pick-up)"
	out.ref = ship
	world.add_child(out)
	c.own(out)
	var pick := func() -> Vector3: return ship.w(0.0, deck + 1.0, -68.0)
	out.place(ship.w(-300.0, deck + 80.0, -500.0), PI * 0.5)
	out.go_to(pick.call(), PI * 0.5, 22.0)
	say("Pvt. Duarte", "More of them, coming down the port side!")
	objective("Get to the helicopter at the bow", sp("lz_bow"))
	await until(func() -> bool: return dist3(sp("lz_bow")) < 7.0 and not out.is_moving())
	c.clear_fail_conditions()
	c.hud.countdown = ""
	done()
	# aboard, and away
	if is_instance_valid(me_w):
		me_w.rope = Vector3.INF
		me_w.ride = out
		me_w.ride_at = InsertionHelo.seat(0)
		me_w.yaw = out.heading - PI * 0.5
	var aboard: Array = []
	for m in mates:
		if is_instance_valid(m) and (m as Soldier).is_alive():
			aboard.append(m)
	_board(out, aboard, [1, 2, 3])
	say("Sgt. Marsh", "Everybody's in! Go, go!")
	out.go_to(pick.call() + Vector3(-90.0, 60.0, -120.0), PI * 0.8, 9.0)
	# nobody waits out the clock with the whole squad aboard: it is a remote
	await wait(4.0)
	say("Sgt. Marsh", "We're clear of her. Blow it.")
	_fuse = minf(_fuse, 3.0)
	await until(func() -> bool: return _fuse <= 0.5)
	c.tick.disconnect(_tick_fuse)
	c.hud.countdown = ""
	_scuttle()
	say("Stallion 1", "Look at that.", HQ)
	say("Lantern", "Two-One, Lantern. Good work. Get some sleep — you're on the ground at first light.", HQ)
	await wait(4.0)
	await talk()
	win()

# ---------------------------------------------------------------- helpers






## Post one of the squad to hold a spot (INF lets him go again). He may be
## dead by now and his node freed: then there is nobody to post.
func _post(i: int, at: Vector3) -> void:
	var m: Variant = mates[i] if i < mates.size() else null
	if not is_instance_valid(m):
		return
	if at == Vector3.INF:
		(m as Node).remove_meta("post")
	else:
		(m as Node).set_meta("post", at)

## A named place on her, where it is now.
func sp(k: String) -> Vector3:
	return ship.spot(k)

## Distance in three dimensions, near enough: across the deck, and a floor
## off counts as far.
func dist3(at: Vector3) -> float:
	var m := me()
	if m == null:
		return INF
	var d: float = Vector2(m.global_position.x - at.x, m.global_position.z - at.z).length()
	return d + maxf(absf(m.global_position.y - at.y) - 1.5, 0.0) * 10.0

## Until he is within `r` of `at` -- a place on her, kept in her frame while
## she steams on (and the marker on it with her: see `Campaign`).
func reach3(at: Vector3, r: float) -> void:
	marker(at)
	if auto:
		_auto_put(at)
	var l: Vector3 = ship.local(at)
	while dist3(ship.frame * l) > r and not c.over:
		await c.tick

## Their men aboard, one per entry: [where, kit, hold?].
func crew(list: Array) -> Array:
	var out: Array = []
	for e in list:
		var at: Vector3 = e[0]
		var keep: bool = bool(e[2]) if (e as Array).size() > 2 else true
		var s: Soldier = fight.spawn_man(1, at, String(e[1]), "", at if keep else Vector3.INF)
		s.died.connect(_on_enemy_died)
		out.append(s)
	return out

## `n` of them coming aboard from around `at`, sent at `fight.push[1]`.
func wave_on(n: int, at: Vector3, kits: Array) -> Array:
	var out: Array = []
	for i in n:
		var off := Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0))
		var s: Soldier = fight.spawn_man(1, at + off, String(kits[i % kits.size()]))
		s.died.connect(_on_enemy_died)
		out.append(s)
	return out

## Hold the interact key at `at` for `secs`. `text` takes the key's name.
func hold_at(at: Vector3, secs: float, text: String) -> void:
	marker(at)
	if auto:
		_auto_put(at)
		return
	var held := 0.0
	var key := Sim.keys.label(&"interact")
	var l: Vector3 = ship.local(at)
	while held < secs and not c.over:
		var near: bool = dist3(ship.frame * l) < 2.6 and world.on_foot
		c.hud.prompt = (text % key) if near else ""
		if near and Sim.held(&"interact"):
			held += await c.tick
			c.hud.progress = held / secs
			continue
		held = maxf(held - 0.05, 0.0)
		c.hud.progress = held / secs if held > 0.0 else -1.0
		await c.tick
	c.hud.prompt = ""
	c.hud.progress = -1.0

## Men in a helicopter: out of the fight's hands and put in their seats
## every tick until they are let go (`_slide`).
func _board(h: InsertionHelo, men: Array, seats: Array) -> void:
	_carrier = h
	_carried.clear()
	for i in men.size():
		var s: Soldier = men[i]
		if not is_instance_valid(s):
			continue
		s.process_mode = Node.PROCESS_MODE_DISABLED
		_carried.append([s, int(seats[i % seats.size()])])

func _carry(dt: float) -> void:
	if not is_instance_valid(_carrier):
		return
	for e in _carried:
		var s: Soldier = e[0]
		if not is_instance_valid(s):
			continue
		var seat: Vector3 = InsertionHelo.seat(int(e[1]))
		# sat on the sill of his door, legs out over the edge
		seat.x += signf(seat.x) * 0.22
		s.global_position = _carrier.global_transform * seat
		# facing out of his door
		s.rotation.y = _carrier.heading + (-PI * 0.5 if seat.x > 0.0 else PI * 0.5)
		s.yaw = s.rotation.y
		# (he is out of the fight's hands, so nothing else poses him)
		s.body.in_action = "seat"
		s.body.in_move = Vector2.ZERO
		s.body.in_ready = 0.0
		s.body.in_pitch = -0.2
		s.body.animate(dt)

func _tick_fuse(dt: float) -> void:
	_fuse -= dt
	if not c.over and _fuse > 0.0:
		c.hud.countdown = "CHARGES  %s" % Campaign.clock(_fuse)

## One of them down a rope (0 starboard, 1 port) after `delay`, and back in
## the fight at the bottom.
func _slide(s: Soldier, side: int, delay: float) -> void:
	await wait(delay)
	if not is_instance_valid(s) or not is_instance_valid(helo):
		return
	for e in _carried:
		if e[0] == s:
			_carried.erase(e)
			break
	# down the rope under the helicopter, which holds station on her as she
	# steams and rolls, onto whatever of her deck is under him when he gets
	# there -- or the sea if she has gone from under it: never a fall through
	# the bottom of the world
	var drop := 1.6
	while is_instance_valid(s) and is_instance_valid(helo) and not c.over:
		var top: Vector3 = helo.rope_top(side)
		var floor_y: float = maxf(Obstacles.floor_under(top.x, top.z, top.y - drop),
			Sim.sea_surface(top.x, top.z))
		var left: float = top.y - drop - floor_y
		if left <= 0.0:
			s.global_position = Vector3(top.x, floor_y, top.z)
			break
		s.global_position = top - Vector3(0.0, drop, 0.0)
		# facing in to the helicopter, both hands on the rope
		s.rotation.y = helo.heading + (PI * 0.5 if side == 0 else -PI * 0.5)
		s.yaw = s.rotation.y
		var speed: float = clampf(left * 1.4, 2.2, Walker.RAPPEL)
		s.body.in_action = "rope"
		s.body.in_point = top
		s.body.in_action_t = clampf((speed - 2.2) / (Walker.RAPPEL - 2.2), 0.0, 1.0)
		s.body.in_move = Vector2.ZERO
		s.body.in_air = 0
		var dt: float = await c.tick
		# shot on the rope, and gone, while this was waiting
		if not is_instance_valid(s):
			return
		s.body.animate(dt)
		drop += minf(clampf(left * 1.4, 2.2, Walker.RAPPEL) * dt, left)
	if is_instance_valid(s):
		s.body.in_action = ""
		s.process_mode = Node.PROCESS_MODE_INHERIT

## The charges going: down in the hold, up through both hatches, the
## lights going out all over her, and the fire.
func _scuttle() -> void:
	var scene: Node = world.get_tree().current_scene
	var spots := [sp("cargo"), sp("hold_mid"), sp("hold_fore"), sp("hold_aft")]
	Effects.spare_player = true
	for i in spots.size():
		Effects.explosion(scene, (spots[i] as Vector3) + Vector3(0.0, 1.5, 0.0), 30.0)
	Effects.explosion(scene, sp("fore_hatch") + Vector3(0.0, 2.0, 0.0), 22.0)
	Effects.explosion(scene, sp("aft_hatch") + Vector3(0.0, 2.0, 0.0), 22.0)
	Effects.spare_player = false
	ship.lights(false)
	# everyone left aboard goes with her
	for s in fight.soldiers:
		if is_instance_valid(s) and (s as Soldier).team == 1 and (s as Soldier).is_alive():
			(s as Soldier).take_hit(1e6, null)
