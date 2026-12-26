extends CampaignMission
## FLIGHT LEVEL. After it is over: a regional airliner taken over in the
## cruise by the last of them that are still fighting, with a member of the
## new government aboard. A team has come across from a tanker on a line in
## the dark and is at the rear door. Through the cabin, row by row, with a
## hundred people in their seats and no room to miss -- and the man in the
## front galley with a pistol at the minister's head.

var plane: Airliner

func run() -> void:
	plane = c.plane
	var mates: Array = squad(["Sgt. Marsh", "Pvt. Duarte"], plane.spot("rear"))
	for m in mates:
		(m as Soldier).health = 6000.0
	# them: in the aisle, at the galleys, at the cockpit door
	var aisle: Array = []
	for e in [[0.0, 11.0, "smg"], [0.0, 4.0, "pistol"], [0.0, -3.0, "smg"], [0.0, -9.0, "pistol"]]:
		aisle.append(_man(plane.at(e[0], e[1]), String(e[2])))
	var front: Array = [_man(plane.at(1.6, -15.5), "smg"), _man(plane.at(-1.5, -17.5), "shotgun")]
	var holder: Soldier = _man(plane.at(0.6, -18.5), "pistol")
	var minister: Soldier = fight.spawn_man(0, plane.at(-0.6, -18.5), "pistol", "The minister",
		plane.at(-0.6, -18.5))
	minister.health = 160.0
	# He is not in the fight: nobody's target, and nobody he goes for. Left
	# standing a moment to take his pose, then still.
	(fight.friends_of(0) as Array).erase(minister)
	# Nor is the man behind him anybody's but the player's: the squad shot him over the seats
	# before the story had got to him, and it stopped there.
	(fight.friends_of(1) as Array).erase(holder)
	var him: Array = [minister]
	c.fail_when(func() -> bool: return alive(him) == 0, "The minister was killed.")
	# nobody up front knows we are at the door until it opens
	for m in aisle + front + [holder]:
		(m as Soldier).blind(30.0)
	await wait(0.3)
	minister.set_process(false)
	await wait(2.7)

	say("Sgt. Marsh", "Door's open. Four in the aisle, two more forward, and the one with the minister.")
	say("Sgt. Marsh", "Every seat has somebody in it. Shoot what's standing up and holding a weapon. On three.")
	await talk()
	say("Sgt. Marsh", "Three!")
	for m in aisle + front + [holder]:
		if is_instance_valid(m):
			(m as Soldier).set("_blind", 0.6)
	objective("Clear the cabin")
	# the first seconds through the door, as they are remembered
	if not auto:
		Engine.time_scale = 0.35
		c.slowed = true
		await wait(1.2)
		Engine.time_scale = 1.0
		c.slowed = false
	await cleared(aisle)
	done()
	checkpoint()
	say("Pvt. Duarte", "Aisle clear! Forward galley!")
	objective("Clear the forward galley", plane.spot("galley"))
	move_squad(plane.spot("galley"))
	await cleared(front)
	done()
	# the pilots, told to by whoever is in the cockpit with them, throw it about
	plane.jolt(1.8)
	var mark: Array = [holder]
	if alive(mark) > 0:
		say("Hijacker", "Stay back! Stay back or he dies!", ENEMY)
		say("Sgt. Marsh", "Reyes... you've got the angle. Your shot.")
		objective("Kill the hijacker holding the minister", holder.global_position)
	var t0: float = c.elapsed
	while alive(mark) > 0:
		if auto:
			await cleared(mark)
			break
		# he will not wait for ever
		if c.elapsed - t0 > 12.0:
			say("Hijacker", "You think I'm bluffing?", ENEMY)
			if alive(him) > 0:
				minister.take_hit(1e6, holder)
			return
		c.hud.countdown = "%.0f" % maxf(12.0 - (c.elapsed - t0), 0.0)
		marker(holder.global_position)
		await c.tick
	c.hud.countdown = ""
	done()
	say("The minister", "Thank you. Thank you — is it over?")
	say("Sgt. Marsh", "It's over, sir. Lantern, Two-One. The aircraft is ours. Tell the pilots they can have it back.")
	plane.lights(true)
	await talk()
	win()

func _man(at: Vector3, kit: String) -> Soldier:
	var s: Soldier = fight.spawn_man(1, at, kit, "", at)
	s.died.connect(_on_enemy_died)
	return s

