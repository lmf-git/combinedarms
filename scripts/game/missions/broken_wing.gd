extends CampaignMission
## BROKEN WING. The helicopter taking the platoon forward is hit coming in
## over a town and goes down on the edge of it. Whoever walked away from it
## has to get across the town on foot to where another one can land, with
## half the garrison coming to see what fell -- and a pair of our gunships
## overhead, which is the only reason any of it is possible.

var _guns: Array = []

func run() -> void:
	var start: Vector3 = pt(-20, 104)
	_wreck(start + Vector3(6.0, 0.0, 4.0))
	var mates: Array = squad(["Sgt. Marsh", "Pvt. Kowalski"], start)
	(mates[0] as Soldier).health = 6000.0
	var lead: Array = [mates[0]]
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Marsh was killed.")
	# the ones coming to look
	var first: Array = wave(6, pt(-40, 40), start, ["ak", "ak", "smg", "ak"])
	await wait(3.0)

	say("Sgt. Marsh", "Reyes! Reyes, on your feet! You're all right — get up!")
	say("Pvt. Kowalski", "Pilots are gone. It's just us.")
	say("Sgt. Marsh", "Lantern, Viper Two-One. Stallion Four is down at the south edge of the town. Three walking.", ALLY)
	say("Lantern", "Copy, Two-One. Saber flight is turning back for you. Can you move?", HQ)
	await talk()
	objective("Get away from the wreck", pt(-30, 70))
	await cleared(first, 2)
	await reach(pt(-30, 70), 16.0)
	done()
	checkpoint()

	_gunships()
	say("Saber 1", "Viper, Saber One and Two, on station. Mark your position — we'll keep their heads down.", HQ)
	say("Sgt. Marsh", "Saber, we're moving north through the town to the football pitch. Anything near us that isn't us is fair game.")
	await talk()
	var lz: Vector3 = pt(30, -100)
	var legs := [[pt(-26, 20), "Move through the town to the north", [[-10, 10], [-36, 0, "smg"], [-20, -6, "law"], [0, 14]]],
		[pt(10, -40), "Keep moving north", [[20, -30, "dmr"], [-6, -50], [16, -56, "smg"], [32, -42, "shotgun"], [-14, -36]]]]
	for leg in legs:
		var group: Array = enemies(leg[2], false)
		wave(4, pt(80, (leg[0] as Vector3).z - centre().z + 20.0), leg[0])
		objective(String(leg[1]), leg[0])
		move_squad(leg[0])
		await reach(leg[0], 16.0)
		await cleared(group, 1)
		done()
		checkpoint()
		say("Saber 2", ["Good hits, Viper. You're clear to the next block.",
			"Viper, armour moving in from the west. We'll handle it — keep going."][legs.find(leg)], HQ)
	var bmp: Tank = enemy_vehicle("bmp3", pt(-100, -60), PI * 0.5, pt(-20, -70))
	_send_guns(bmp)
	say("Lantern", "Two-One, Stallion Six is three minutes out. Get to the pitch and hold it.", HQ)
	objective("Get to the landing zone", lz)
	move_squad(lz)
	await reach(lz, 16.0)
	done()
	objective("Hold the landing zone", lz)
	survive(90.0, "STALLION SIX")
	wave(6, pt(-80, -126), lz)
	await wait(30.0)
	say("Pvt. Kowalski", "They're coming over the wall!")
	wave(6, pt(90, -110), lz, ["ak", "law", "smg", "ak"])
	await wait(30.0)
	say("Stallion 6", "Viper, Stallion Six, short final. Pop smoke.", HQ)
	wave(4, pt(0, -30), lz)
	await wait(30.0)
	done()
	say("Sgt. Marsh", "That's us! Everybody on! Saber — thank you. Drinks are on me.")
	say("Saber 1", "We'll hold you to that. Saber flight, RTB.", HQ)
	await talk()
	win()

## What is left of the helicopter: the cabin on its side, the tail off, the
## rotor bent into the ground, burning.
func _wreck(at: Vector3) -> void:
	var k := BoxKit.new()
	var root := Node3D.new()
	world.add_child(root)
	c.own(root)
	root.global_transform = Transform3D(Basis(Vector3.UP, 0.6), Vector3(at.x, Sim.height_at(at.x, at.z), at.z))
	k.xf = root.global_transform
	k.solid("olive", -1.6, 0.0, -4.0, 1.6, 2.4, 3.0)
	k.vis("dark", -1.4, 0.4, 3.0, 1.4, 2.0, 3.3)
	k.turned("olive", Vector2(0.0, 3.0), Vector2(1.8, 9.5), 0.6, 1.4, 0.7)
	k.turned("olive", Vector2(2.5, 11.0), Vector2(4.5, 13.0), 0.0, 1.2, 0.5)
	k.vis("dark", -7.0, 2.4, -0.3, 6.0, 2.55, 0.3)
	k.vis("dark", -0.3, 0.0, -9.0, 0.3, 0.15, 1.0)
	k.commit(root, "Wreck")
	# (kept on it, so it lives as long as the boxes it put in the field)
	root.set_meta("kit", k)
	root.tree_exiting.connect(k.free_all)
	Effects.spare_player = true
	Effects.explosion(world, at + Vector3(0, 1.5, 0), 6.0)
	Effects.spare_player = false
	Effects.dust(world, at + Vector3(0, 1.0, 0), 5.0)

## Two of ours, attack helicopters, over the town for the rest of it.
func _gunships() -> void:
	for i in 2:
		var h := AIHeli.new()
		h.setup(World.NATO_HELIS[0])
		h.team = 0
		h.name = "Saber %d" % (i + 1)
		var m := centre()
		h.home = m + Vector3(-50.0 + i * 100.0, 0.0, 40.0)
		world.add_child(h)
		c.own(h)
		var at := m + Vector3(-80.0 + i * 160.0, 0.0, 1600.0)
		h.global_transform = Transform3D(Basis(), Vector3(at.x, Sim.height_at(at.x, at.z) + 180.0, at.z))
		world._reset_interp.call_deferred(h)
		_guns.append(h)

func _send_guns(at_node: Node3D) -> void:
	for h in _guns:
		if is_instance_valid(h) and is_instance_valid(at_node):
			(h as AIHeli).home = at_node.global_position
