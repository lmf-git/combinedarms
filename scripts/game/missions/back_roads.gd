extends CampaignMission
## BACK ROADS. A Hog pilot is down in a town their patrols are still in, and
## the nearest thing with wheels is a civilian SUV. In, past or through their
## roadblock, pick her up, and out again with their armoured cars after you.
## Nothing in it shoots back but what is chasing it: the car is the weapon and
## the armour, and the town's walls are in the way or the way through.

func run() -> void:
	var car: Tank = world.tank
	if is_instance_valid(car):
		car.name = "the SUV"
		# A street car is two hits from their armoured cars' guns: as it was,
		# the roadblock's machine gun finished it before it was through. Given
		# enough to take a few bursts, by how hard their guns hit at this
		# difficulty, and still shown dented and smoking as it goes.
		car.health = 300.0 / float(Campaign.DIFF_DMG[Campaign.difficulty])
		if car.damage_fx != null:
			car.damage_fx.max_hp = car.health
		var mine: Array = [car]
		c.fail_when(func() -> bool: return standing(mine) == 0, "The SUV was wrecked.")
	# her: in a doorway on the far side of town, keeping her head down
	var pilot_at := inside(-22, -46)
	var pilot: Soldier = fight.spawn_man(0, pilot_at, "carbine", "Capt. Lindqvist", pilot_at)
	pilot.health = 6000.0
	var her: Array = [pilot]
	c.fail_when(func() -> bool: return alive(her) == 0 and not _picked, "Capt. Lindqvist was killed.")
	# their roadblock across the main road, and the men on it
	# two vans pulled across it: nobody in them, and nothing to stop a car
	# that hits them hard enough but the car
	for v in [[-3.0, 30.0], [3.5, 31.5]]:
		var van: Tank = enemy_vehicle("car_van", pt(v[0], v[1]), PI / 2.0 + randf_range(-0.2, 0.2))
		van.ai = false
	var _block_men: Array = enemies([[-12, 26], [8, 34, "smg"], [14, 22]])
	await wait(5.0)

	say("Lantern", "Reyes, Lantern. Hog One punched out over the town. She's alive, she's hiding, and their patrols are looking.", HQ)
	say("Cpl. Reyes", "Nearest ride's this SUV, Lantern. Keys are in it.", ME)
	say("Lantern", "Then drive. Main road's blocked halfway up — go round by the side streets, or go through.", HQ)
	await talk()
	objective("Get past the roadblock", pt(0, 30))
	await reach(pt(0, 0), 30.0)
	say("Cpl. Reyes", "Through! Lindqvist, where are you?", ME)
	done()
	checkpoint()

	# her
	say("Capt. Lindqvist", "Ground, Hog One. Blue door, north side of the square. I hear engines.")
	objective("Pick up the pilot", pilot_at)
	marker(pilot_at)
	if auto:
		_auto_put(pilot_at)
	# pull up beside her and stop: she runs out and climbs in
	while not c.over:
		var m := me()
		var close: bool = m != null and dist_to(pilot_at) < 9.0
		var slow: bool = m is Tank and absf((m as Tank).speed) < 3.0
		if auto or (close and slow):
			break
		if close and not slow and c.hud.prompt == "":
			c.hud.prompt = "Stop beside her"
		elif not close:
			c.hud.prompt = ""
		await c.tick
	c.hud.prompt = ""
	await _climb_in(pilot, car)
	done()
	say("Capt. Lindqvist", "Go, go! Thanks for the lift!")
	checkpoint()

	# out, with their armoured cars after you
	await wait(1.5)
	say("Lantern", "Reyes, two armoured cars coming in from the north. They've seen you.", HQ)
	say("Capt. Lindqvist", "They've got guns on those things — don't let them line up on us!")
	var chase: Array = [
		enemy_vehicle("tigr", pt(-40, -126), 0.0, pt(0, 60)),
		enemy_vehicle("tigr", pt(36, -130), 0.0, pt(0, 90)),
	]
	var stragglers: Array = enemies([[-20, 60, "law"], [22, 74], [-6, 88, "smg"]], false)
	objective("Get out of town to the south", pt(0, 120))
	await reach(pt(0, 120), 16.0)
	done()
	if standing(chase) > 0 or alive(stragglers) > 0:
		say("Cpl. Reyes", "Clear of the town. They won't follow us into the open.", ME)
	say("Lantern", "Good copy, Reyes. Bring her home.", HQ)
	say("Capt. Lindqvist", "Next time I'll take the bus.")
	await talk()
	win()

var _picked := false

## She comes out to the car and gets in: the seat beside the driver is hers
## from now on, and she is in it.
func _climb_in(pilot: Soldier, car: Tank) -> void:
	_picked = true
	if is_instance_valid(pilot) and is_instance_valid(car) and not auto:
		# out of her doorway and across to the passenger door
		var t := 0.0
		while t < 6.0 and is_instance_valid(pilot) and pilot.is_alive() \
				and pilot.global_position.distance_to(car.global_position) > 2.8:
			pilot.set_meta("post", car.global_position + car.global_transform.basis.x * 1.6)
			t += await c.tick
	if is_instance_valid(pilot):
		pilot.queue_free()
	if is_instance_valid(car):
		car.passengers = maxi(car.passengers, 1)
