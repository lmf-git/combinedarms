extends CampaignMission
## LONG ROAD. It is over, nearly: the last of their commanders is on the run,
## and so are we, with what we know, in a pickup with the squad in the back.
## In at the south end of a town, up through it and out into the country
## to the bridge where the column is waiting, with their armoured cars on
## the road behind and their helicopters over it. Drive. The men in the back
## will do the shooting, and so can you, leaning out, when the road is
## straight.

var _car: Tank = null

func run() -> void:
	_car = world.tank
	if is_instance_valid(_car):
		_car.name = "the pickup"
		_car.health = 420.0 / float(Campaign.DIFF_DMG[Campaign.difficulty])
		if _car.damage_fx != null:
			_car.damage_fx.max_hp = _car.health
		_car.passengers = maxi(_car.passengers, 3)
		var mine: Array = [_car]
		c.fail_when(func() -> bool: return standing(mine) == 0, "The pickup was wrecked.")
	await wait(4.0)

	say("Sgt. Marsh", "Reyes, put your foot down! North, through the town — the column's holding the bridge for us!")
	say("Pvt. Duarte", "Armoured cars behind us! Two — no, three!")
	say("Lantern", "Two-One, the bridge is two kilometres north of the town. They will not wait long.", HQ)
	await talk()
	# after us, and kept after us: sent to where we are every few seconds
	var chase: Array = [
		enemy_vehicle("tigr", pt(-30, 128), PI),
		enemy_vehicle("tigr", pt(30, 126), PI),
		enemy_vehicle("mengshi", pt(0, 132), PI),
	]
	_hound(chase)
	var block: Array = enemies([[-14, -20, "law"], [10, -26], [18, -14, "smg"], [-20, -34, "law"]])
	objective("Get through the town", pt(0, -60))
	await reach(pt(0, -60), 26.0)
	done()
	checkpoint()

	# out of town: the helicopters
	say("Sgt. Marsh", "Helicopter! Low, coming up the road behind us!")
	var helis: Array = []
	for i in 2:
		var h := AIHeli.new()
		h.setup(World.OPFOR_HELIS[i % World.OPFOR_HELIS.size()])
		h.team = 1
		h.name = "Hostile helicopter %d" % (i + 1)
		h.home = pt(0, -200)
		world.add_child(h)
		c.own(h)
		var at: Vector3 = pt(-200.0 + i * 400.0, 600.0)
		h.global_transform = Transform3D(Basis(), at + Vector3(0.0, 140.0, 0.0))
		world._reset_interp.call_deferred(h)
		helis.append(h)
	_follow(helis)
	var bridge: Vector3 = pt(-40, -560)
	var stops := [pt(30, -220), pt(-20, -400), bridge]
	for i in stops.size():
		objective("Get to the bridge", stops[i])
		await reach(stops[i], 30.0)
		if i == 0:
			say("Pvt. Kowalski", "Stinger! Who's got the Stinger? — I've got it, hold her steady!")
			if auto:
				_auto_kill(helis.slice(0, 1))
			else:
				_kowalski_shot(helis)
		elif i == 1:
			say("Lantern", "Two-One, we see you. Keep coming, the gun line will cover your last few hundred metres.", HQ)
			_column_fire(chase)
		checkpoint()
	done()
	say("Sgt. Marsh", "We're over! We're over the bridge! Lantern, Two-One — we're home.")
	say("Lantern", "Welcome back, Two-One. Get some sleep. All of you.", HQ)
	await talk()
	if alive(block) > 0:
		print("[campaign] %d of the roadblock left standing" % alive(block))
	win()

## Keep their cars on our tail: sent to wherever the pickup is, every few
## seconds, for as long as there is a mission.
func _hound(cars: Array) -> void:
	while not c.over:
		for t in cars:
			if is_instance_valid(t) and (t as Tank).is_alive() and is_instance_valid(_car):
				(t as Tank).set_meta("cqb_goal", _car.global_position)
		await wait(3.0)

func _follow(helis: Array) -> void:
	while not c.over:
		for h in helis:
			if is_instance_valid(h) and is_instance_valid(_car):
				(h as AIHeli).home = _car.global_position
		await wait(2.0)

## A missile out of the back of the truck, a few seconds later.
func _kowalski_shot(helis: Array) -> void:
	await wait(6.0)
	for h in helis:
		if is_instance_valid(h) and (h as Node3D).has_method("is_alive") and h.is_alive():
			Effects.explosion(world, (h as Node3D).global_position, 8.0)
			h.take_hit(1e6, null)
			say("Pvt. Kowalski", "Got him! Scratch one!")
			return

## The column's guns on what is still behind us.
func _column_fire(cars: Array) -> void:
	await wait(5.0)
	for t in cars:
		if is_instance_valid(t) and (t as Tank).is_alive():
			Effects.he_impact(world, (t as Node3D).global_position, 1.5, 0.0)
			(t as Tank).apply_damage(1e6)
			await wait(1.5)
