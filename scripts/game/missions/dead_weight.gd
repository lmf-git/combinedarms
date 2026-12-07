extends CampaignMission
## DEAD WEIGHT. Sgt. Okonkwo's tank, Hammer 3, threw a track in the middle of
## a town on the way out of the IRON ROAD fight and has sat there all night
## with its crew working on it. The platoon holds round it until the track is
## back on; then it moves, and the men on foot clear the alleys ahead of it,
## because every alley has a man with a rocket in it and a tank cannot look
## down an alley.

var _tank: Tank = null

func run() -> void:
	var mates: Array = squad(["Sgt. Marsh", "Pvt. Duarte", "Pvt. Kowalski"], pt(0, 92))
	(mates[0] as Soldier).health = 6000.0
	var lead: Array = [mates[0]]
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Marsh was killed.")
	_tank = friendly_vehicle("m1a2", pt(0, 70), PI)
	_tank.name = "Hammer 3"
	_tank.health *= 3.0
	var mine: Array = [_tank]
	c.fail_when(func() -> bool: return standing(mine) == 0, "Hammer 3 was destroyed.")
	await wait(5.0)

	say("Sgt. Okonkwo", "Viper, Hammer 3. Track's off and the idler's cracked. Give us twenty minutes and nobody near the hull.")
	say("Sgt. Marsh", "We'll keep them off you. Spread out round the tank — watch the side streets.")
	await talk()
	objective("Protect Hammer 3 while the crew repairs the track", _tank.global_position)
	move_squad(_tank.global_position)
	survive(120.0, "REPAIRS")
	wave(5, pt(-90, 40), _tank.global_position, ["ak", "ak", "law", "smg"])
	await wait(35.0)
	say("Pvt. Kowalski", "Rocket team, east side!")
	wave(5, pt(90, 60), _tank.global_position, ["law", "ak", "ak", "law"])
	await wait(40.0)
	say("Sgt. Okonkwo", "Track's on! Testing it now...")
	wave(6, pt(0, -40), _tank.global_position, ["ak", "smg", "law", "ak", "shotgun"])
	await wait(45.0)
	done()
	say("Sgt. Okonkwo", "Hammer 3 is mobile. Lead us out of here, Viper. Main street north, and slow.")
	await talk()
	checkpoint()

	# out, a block at a time: the street ahead cleared, then the tank moves up
	var legs := [[pt(0, 30), [[-18, 22, "law"], [16, 14], [-10, 6, "smg"], [20, 26, "law"]]],
		[pt(0, -20), [[-22, -14, "law"], [14, -26, "ak"], [-6, -32, "law"], [26, -18, "dmr"]]],
		[pt(0, -78), [[-20, -70, "law"], [18, -84, "law"], [0, -96, "ak"], [-30, -90, "smg"], [24, -64]]]]
	for i in legs.size():
		var leg: Array = legs[i]
		var to: Vector3 = leg[0]
		var rpgs: Array = enemies(leg[1])
		say("Sgt. Marsh", ["First block. Clear it before the tank moves.",
			"Next block — rockets in the upper windows, watch it!",
			"Last stretch. Their armour's somewhere at the north end."][i])
		objective("Clear the street ahead of the tank", to)
		move_squad(to)
		await cleared(rpgs, 0)
		done()
		say("Sgt. Okonkwo", "Moving up.")
		_tank.set_meta("cqb_goal", to)
		objective("Escort Hammer 3", to)
		while _tank.is_alive() and _tank.global_position.distance_to(to) > 14.0:
			if auto:
				_tank.global_transform = Tank.ground_pose(to, _tank.rotation.y, _tank.rest_height())
				break
			marker(_tank.global_position)
			await c.tick
		done()
		checkpoint()

	# what was waiting at the end
	var t90: Tank = enemy_vehicle("t90", pt(10, -124), 0.0)
	say("Sgt. Okonkwo", "Contact! Tank, north end, hull down! We're turning to face it!")
	say("Sgt. Marsh", "Reyes, get a rocket on that tank, or get a charge on it — Hammer can't win that duel alone!")
	objective("Destroy the enemy tank", t90.global_position)
	plant(t90.global_position, t90, 3.0, 5.0, t90.hull_radius() + 2.2)
	await destroyed([t90])
	c.hud.prompt = ""
	c.hud.progress = -1.0
	done()
	say("Sgt. Okonkwo", "Target! Viper, that's a beer I owe every one of you.")
	say("Sgt. Marsh", "Make it a crate. Lantern, Two-One — Hammer 3 is out. Moving to the phase line.")
	await talk()
	win()
