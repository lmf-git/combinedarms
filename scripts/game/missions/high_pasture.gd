extends CampaignMission
## HIGH PASTURE. A village in the hills, at night. Our man inside their side
## -- the one who told us about the freighter -- has been taken, and is being
## held in a house on the square until the morning, when they move him. The
## partisans who live round here know the way in and want him out as badly as
## we do. In with them in the dark, take him, and walk him out to the field
## where the helicopter can land before the garrison sorts itself out.

var _partisans: Array = []
var _asset: Soldier = null

func run() -> void:
	var mates: Array = squad(["Sgt. Marsh", "Pvt. Duarte"], pt(0, 118))
	(mates[0] as Soldier).health = 6000.0
	# "suppressed weapons": the section goes in with cans on, as he does
	for m in mates:
		(m as Soldier).quiet = true
	var lead: Array = [mates[0]]
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Marsh was killed.")
	# the partisans waiting at the edge of the orchards
	for i in 3:
		var nm: String = ["Danek", "Old Ilse", "Marku"][i]
		var p: Soldier = fight.spawn_man(0, pt(-34 + i * 3.0, 82), "ak", nm, pt(-34 + i * 3.0, 82))
		p.health = 220.0
		p.quiet = true          # they know the job: cans on, like the section
		_partisans.append(p)
	# the village asleep, but not all of it
	var sentries: Array = enemies([[-30, 40], [12, 52, "smg"], [36, 30]])
	var square: Array = enemies([[-14, -6], [10, -12, "shotgun"], [22, 4], [-26, -18, "smg"],
		[0, -24], [16, -30, "dmr"]])
	var house: Vector3 = inside(-8, -34)
	var keepers: Array = enemies([[-12, -36, "shotgun"], [-4, -40, "smg"]])
	await wait(5.0)

	say("Sgt. Marsh", "Lantern, Two-One. On the ground, south of the village. No moon.")
	say("Lantern", "Copy. Your friends should be at the orchard wall. They'll show you the way in.", HQ)
	await talk()
	objective("Meet the partisans at the orchard wall", pt(-32, 84))
	await reach(pt(-32, 84), 9.0)
	done()
	say("Danek", "You are late. They change the guard at two — we have until then.")
	say("Old Ilse", "Three on the lanes. Quietly, yes? If they shoot, the whole garrison wakes.")
	say("Sgt. Marsh", "Suppressed weapons, nobody fires till I do. Reyes, with Danek.")
	await talk()
	checkpoint()
	for p in _partisans:
		if is_instance_valid(p):
			(p as Soldier).remove_meta("post")

	# the lanes, quietly
	objective("Take out the sentries on the lanes", pt(0, 44))
	var loud := false
	while alive(sentries) > 0:
		if auto:
			await cleared(sentries)
			break
		marker(pt(0, 44))
		if not loud and _awake(square):
			loud = true
			say("Danek", "They heard! Now it is a fight — go, go!", ENEMY)
		await c.tick
	done()
	if not loud:
		say("Danek", "Good. Nobody heard. The house with the red shutters, on the square.")
	checkpoint()

	# the square, and the house
	objective("Clear the square", pt(0, -10))
	await cleared(square, 1)
	done()
	say("Sgt. Marsh", "Square's ours. Get in that house before they move him!")
	objective("Get the prisoner out of the house", house)
	await cleared(keepers)
	await reach(house, 4.0)
	done()
	_asset = fight.spawn_man(0, house, "pistol", "The prisoner", Vector3.INF)
	_asset.health = 400.0
	var him: Array = [_asset]
	c.fail_when(func() -> bool: return alive(him) == 0, "The prisoner was killed.")
	say("The prisoner", "You came. I did not think anyone would come.")
	say("Sgt. Marsh", "Can you walk? Good. Stay behind Reyes and don't stop.")
	say("Lantern", "Two-One, the garrison's awake. Trucks coming down from the barracks on the hill.", HQ)
	await talk()
	checkpoint()

	# out, with them after us
	var lz: Vector3 = pt(30, 118)
	var trucks: Array = wave(6, pt(-60, -120), pt(0, -10))
	var bmp: Tank = enemy_vehicle("bmp3", pt(40, -124), PI, pt(10, 20))
	say("Marku", "I know a way through the gardens. Follow!")
	move_squad(lz)
	objective("Get the prisoner to the landing zone", lz)
	while dist_to(lz) > 14.0 or (is_instance_valid(_asset) and _asset.global_position.distance_to(lz) > 24.0):
		if auto:
			_auto_put(lz)
			_asset.global_position = lz
		marker(lz)
		await c.tick
	done()
	say("Sgt. Marsh", "Lantern, Two-One at the LZ with the package. We need that bird now!")
	objective("Hold the landing zone until the helicopter lands", lz)
	survive(60.0, "HELICOPTER")
	var more: Array = wave(5, pt(-50, 40), lz)
	await wait(30.0)
	say("Danek", "We will hold them at the wall. Go with God, friend.")
	await wait(30.0)
	done()
	if standing([bmp]) > 0 or alive(trucks + more) > 0:
		say("Pvt. Duarte", "Bird's down! Everybody on!")
	say("The prisoner", "The freighter was only the first. There is a place in the mountains. I can show you on a map.")
	say("Sgt. Marsh", "Tell it to the people with the maps. Lantern, Two-One — we have him.")
	await talk()
	win()

## Has anyone in `group` got somebody in his sights: the shooting has started.
func _awake(group: Array) -> bool:
	for s in group:
		if is_instance_valid(s) and (s as Soldier).is_alive() and (s as Soldier).target != null:
			return true
	return false
