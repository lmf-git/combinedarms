extends CampaignMission
## RUST TOWN. A dead industrial estate out on the plain -- sheds, stacks,
## tanks, containers nobody came back for -- where the man who sells their
## side its missiles is meeting his buyers today. Two of us go in on foot in
## the morning, past their patrols without a shot, up the old water tower,
## and wait for him. One shot. Then out, with everybody looking.
##
## A "plain" site: we come in from +z; the yard where the meeting is is at the
## far (-z) end, a hundred and forty metres from the tower.

var _site: MissionSite
const TOWER := Vector3(-20.0, 0.0, 30.0)
const DECK := 7.0

func build(where: MissionSite) -> void:
	_site = where
	var k: BoxKit = where.kit
	where.spots["start"] = Vector3(10.0, 0.0, where.radius - 8.0)
	# sheds: long, tall, tin, doors at the ends
	for s in [[-90.0, 50.0], [40.0, 60.0], [-70.0, -30.0], [60.0, -20.0], [-20.0, -60.0]]:
		var x: float = s[0]
		var z: float = s[1]
		k.hut("tin", x - 14.0, z - 8.0, x + 14.0, z + 8.0, 7.0, {"n": [x - 6.0, x + 6.0], "s": [x],
			"e": [z], "w": [z]}, {"n": [x - 10.0], "s": [x - 9.0, x + 9.0]}, "rust")
	# stacks
	for s in [[-50.0, 10.0], [-44.0, 10.0], [90.0, 20.0]]:
		k.solid("brick", s[0] - 1.6, 0.0, s[1] - 1.6, s[0] + 1.6, 34.0, s[1] + 1.6)
	# tanks
	for s in [[10.0, 10.0], [24.0, 10.0], [10.0, -6.0]]:
		k.solid("rust", s[0] - 5.0, 0.0, s[1] - 5.0, s[0] + 5.0, 7.0, s[1] + 5.0)
	# containers, in stacks and rows
	var cols := ["red", "olive", "rust", "white"]
	for i in 10:
		var x: float = -110.0 + float(i) * 22.0
		var z: float = 100.0 + float(i % 3) * 6.0
		k.solid(cols[i % cols.size()], x, 0.0, z, x + 12.0, 2.6, z + 2.5)
		if i % 2 == 0:
			k.solid(cols[(i + 1) % cols.size()], x + 1.0, 2.6, z, x + 13.0, 5.2, z + 2.5)
	# the yard: a loading dock and a fence round it
	k.solid("concrete", -30.0, 0.0, -118.0, 30.0, 1.2, -112.0)
	k.fence(Vector2(-60.0, -100.0), Vector2(60.0, -100.0), 2.4, [60.0])
	# the water tower: four legs, a deck seven metres up with a rail, a stair
	var t := TOWER
	for dx in [-3.0, 3.0]:
		for dz in [-3.0, 3.0]:
			k.solid("rust", t.x + dx - 0.25, 0.0, t.z + dz - 0.25, t.x + dx + 0.25, DECK, t.z + dz + 0.25)
	k.solid("rust", t.x - 4.0, DECK - 0.3, t.z - 4.0, t.x + 4.0, DECK, t.z + 4.0)
	k.vis("rust", t.x - 3.0, DECK + 3.5, t.z - 3.0, t.x + 3.0, DECK + 8.0, t.z + 1.0)
	k.solid("rust", t.x - 4.0, DECK, t.z - 4.0, t.x + 4.0, DECK + 1.0, t.z - 3.9)
	k.solid("rust", t.x - 4.0, DECK, t.z - 4.0, t.x - 3.9, DECK + 1.0, t.z + 4.0)
	k.solid("rust", t.x + 3.9, DECK, t.z - 4.0, t.x + 4.0, DECK + 1.0, t.z + 4.0)
	k.stair(Vector3(t.x + 2.6, 0.0, t.z + 16.0), Vector3(t.x + 2.6, DECK, t.z + 4.0), 0.7)
	where.spots["hide"] = Vector3(t.x, DECK, t.z - 2.0)

func _sp(x: float, z: float, y := 0.0) -> Vector3:
	return _site.at(x, z, y)

func _men(list: Array, hold := true) -> Array:
	var out: Array = []
	for e in list:
		var at: Vector3 = _sp(float(e[0]), float(e[1]))
		var s: Soldier = fight.spawn_man(1, at, String(e[2]) if e.size() > 2 else "", "",
			at if hold else Vector3.INF)
		s.died.connect(_on_enemy_died)
		out.append(s)
	return out

func _spotted(group: Array) -> bool:
	for s in group:
		if is_instance_valid(s) and (s as Soldier).is_alive() and (s as Soldier).target != null:
			return true
	return false

func run() -> void:
	var brandt: Soldier = fight.spawn_man(0, _sp(14.0, _site.radius - 10.0), "dmr", "Sgt. Brandt",
		_sp(14.0, _site.radius - 10.0))
	brandt.health = 6000.0
	var lead: Array = [brandt]
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Brandt was killed.")
	var sentries: Array = _men([[-60.0, 80.0], [50.0, 76.0, "smg"], [-30.0, 40.0], [70.0, 30.0, "dmr"]])
	await wait(4.0)

	say("Sgt. Brandt", "Right. Nobody knows we're here, and that's how it stays until I say. Patrol coming — get down and let them by.")
	await talk()
	# the patrol, across our front, out and back
	var patrol: Array = _men([[-120.0, 92.0], [-124.0, 95.0, "smg"], [-128.0, 90.0]], false)
	fight.push[1] = _sp(130.0, 92.0)
	objective("Stay out of sight while the patrol passes")
	var t := 0.0
	var compromised := false
	while t < 40.0:
		if _spotted(patrol + sentries):
			compromised = true
			break
		if auto:
			break
		t += await c.tick
	done()
	if compromised:
		say("Sgt. Brandt", "They've seen us! Drop them, fast, before they get on the radio!", ENEMY)
		objective("Kill the patrol", _sp(0.0, 92.0))
		await cleared(patrol)
		done()
	else:
		say("Sgt. Brandt", "Good. Patience — that's the whole job.")
		for s in patrol:
			if is_instance_valid(s):
				(s as Soldier).queue_free()
	checkpoint()

	var hide: Vector3 = _site.spot("hide")
	say("Sgt. Brandt", "The water tower. Up the stair and flat on the deck. Mind the sentry by the tanks.")
	objective("Get to the top of the water tower", hide)
	await reach(hide, 3.0)
	if auto:
		world.walker.global_position = hide
	done()
	brandt.set_meta("post", _sp(TOWER.x - 6.0, TOWER.z + 6.0))
	checkpoint()

	# the meeting
	say("Sgt. Brandt", "Now we wait. Yard, past the fence. Hundred and forty metres, little wind left to right.")
	await talk()
	await wait(8.0)
	var _guards: Array = _men([[-8.0, -110.0], [8.0, -108.0, "smg"], [-20.0, -114.0], [18.0, -116.0, "shotgun"]])
	var car: Tank = enemy_vehicle("car_suv", _sp(0.0, -150.0), 0.0)
	car.ai = false
	var broker: Soldier = fight.spawn_man(1, _sp(2.0, -114.0), "pistol", "The broker", _sp(2.0, -114.0))
	broker.died.connect(_on_enemy_died)
	say("Sgt. Brandt", "Car. That's him — grey coat, by the loading dock. Take him when you're ready. One shot.")
	objective("Take the shot", broker.global_position)
	var mark: Array = [broker]
	while alive(mark) > 0:
		if auto:
			await cleared(mark)
			break
		marker(broker.global_position)
		await c.tick
	done()
	say("Sgt. Brandt", "Target down. Lovely. Now they're all going to come and have a look at us.")
	await talk()
	checkpoint()

	# out
	var heli := AIHeli.new()
	heli.setup(World.OPFOR_HELIS[0])
	heli.team = 1
	heli.name = "Hostile helicopter"
	heli.home = _sp(0.0, 0.0)
	world.add_child(heli)
	c.own(heli)
	var hp := _sp(-600.0, -900.0)
	heli.global_transform = Transform3D(Basis(), hp + Vector3(0.0, 160.0, 0.0))
	world._reset_interp.call_deferred(heli)
	wave(6, _sp(-60.0, -90.0), hide, ["ak", "ak", "smg", "dmr"])
	wave(5, _sp(80.0, -40.0), hide, ["ak", "smg", "law"])
	var exfil: Vector3 = _sp(110.0, _site.radius + 30.0)
	say("Sgt. Brandt", "Off the tower! Helicopter coming in from the west — keep under the sheds and head for the pickup, north-east corner.")
	objective("Get to the extraction point", exfil)
	move_squad(exfil)
	brandt.remove_meta("post")
	await reach(exfil, 14.0)
	done()
	objective("Hold until the pickup arrives", exfil)
	survive(45.0, "PICKUP")
	wave(5, _sp(40.0, 40.0), exfil)
	await wait(45.0)
	done()
	say("Sgt. Brandt", "That's our ride. Not bad, for a first time. Not bad at all.")
	await talk()
	win()
