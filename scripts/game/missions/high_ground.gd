extends CampaignMission
## HIGH GROUND. A bald hill above the valley road that their columns have to
## pass to reach the city, and whoever has it can see them coming for ten
## kilometres. We have it. They want it back, and they come at it all
## afternoon, from three sides, with more each time. Hold until the relief
## column gets up the road -- and spend the air support we have been given
## where it does the most good.
##
## A "hill" site: the crest levelled under the positions, the slopes falling
## away from it on every side.

var _site: MissionSite
var _strikes := 2
var _called := false

func build(where: MissionSite) -> void:
	_site = where
	var k: BoxKit = where.kit
	where.spots["start"] = Vector3(0.0, 0.0, 8.0)
	# sangars at the points of the crest, a trench line between
	for a in [0.0, 1.25, 2.5, 3.75, 5.0]:
		var p := Vector2(sin(a), cos(a)) * 38.0
		k.sangar(p.x, p.y, 3.2, a + PI)
	for i in 10:
		var a0: float = TAU * float(i) / 10.0 + 0.3
		var a1: float = a0 + 0.42
		k.turned("sand", Vector2(sin(a0), cos(a0)) * 30.0, Vector2(sin(a1), cos(a1)) * 30.0, 0.0, 1.05, 0.9)
	# the command bunker in the middle, dug in: walls and a roof of logs
	k.hut("sand", -5.0, -4.0, 5.0, 4.0, 2.2, {"s": [0.0], "n": [2.0]}, {"e": [0.0], "w": [0.0]}, "wood")
	# ammunition and a radio mast
	k.low("olive", 8.0, 6.0, 10.0, 7.2, 0.8)
	k.low("olive", 8.0, 8.0, 10.0, 9.2, 0.8)
	k.vis("steel", -8.0, 0.0, 6.0, -7.8, 11.0, 6.2)

func _sp(x: float, z: float) -> Vector3:
	return _site.at(x, z)

func run() -> void:
	var mates: Array = squad(["Sgt. Marsh", "Pvt. Duarte", "Pvt. Kowalski", "Pvt. Ibarra"], _sp(0.0, 10.0))
	(mates[0] as Soldier).health = 6000.0
	var lead: Array = [mates[0]]
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Marsh was killed.")
	var crest: Vector3 = _sp(0.0, 0.0)
	move_squad(crest)
	await wait(4.0)

	say("Lantern", "Two-One, the relief column is twenty minutes out. That hill is the only thing between their armour and the road. Hold it.", HQ)
	say("Sgt. Marsh", "Everybody in a hole. Reyes, take the north sangar.")
	say("Lantern", "You have two fire missions from the battery. Use them well — that's all there is today.", HQ)
	await talk()
	c.hud.prompt = ""

	# three waves, each heavier, from round the hill
	var sides := [[0.0, -1.0], [-1.0, 0.3], [1.0, 0.4]]
	for n in 3:
		var tag: String = ["first", "second", "third"][n]
		var gs: Array = []
		objective("Hold the hill — %s attack" % tag, crest)
		checkpoint()
		for i in n + 1:
			var side: Array = sides[(n + i) % 3]
			var from: Vector3 = _sp(float(side[0]) * 240.0, float(side[1]) * 240.0)
			gs += wave(6 + n * 2, from, crest, ["ak", "ak", "smg", "law", "ak", "dmr"])
		if n >= 1:
			var dir: Array = sides[n % 3]
			gs.append(enemy_vehicle("bmp3", _sp(float(dir[0]) * 320.0, float(dir[1]) * 320.0),
				atan2(-float(dir[0]), -float(dir[1])), _sp(float(dir[0]) * 50.0, float(dir[1]) * 50.0)))
		say("Pvt. Kowalski", ["Movement, north slope! Here they come!",
			"Two groups — west and north! BMP with them!",
			"Everything they've got, three sides!"][n])
		_strike_offer(gs)
		await _beaten(gs)
		done()
		say("Sgt. Marsh", ["They're pulling back. Reload, redistribute ammo.",
			"Hold steady. They'll come again.",
			"That's the last of it, or near enough."][n])
		await wait(10.0)

	say("Lantern", "Two-One, relief column is at the foot of the hill. Outstanding work.", HQ)
	say("Sgt. Marsh", "Tell them to bring water. And more ammo. Lots of ammo.")
	await talk()
	win()

## Until no more than a couple of them are left on their feet (the vehicles
## have to go, all of them).
func _beaten(group: Array) -> void:
	if auto:
		await wait(1.0)
		_auto_kill(group)
	while true:
		var men := 0
		var cars := 0
		for g in group:
			if not is_instance_valid(g) or not g.is_alive():
				continue
			if g is Tank:
				cars += 1
			else:
				men += 1
		if men <= 2 and cars == 0:
			return
		await c.tick

## While a wave is on the hill, the interact key calls the battery down on the
## thickest part of it -- twice in the mission.
func _strike_offer(group: Array) -> void:
	while not c.over and _strikes > 0:
		var n := 0
		var mid := Vector3.ZERO
		for g in group:
			if is_instance_valid(g) and g.is_alive() and g is Soldier:
				var gp: Vector3 = (g as Node3D).global_position
				if gp.distance_to(_sp(0.0, 0.0)) > 45.0:
					mid += gp
					n += 1
		if n < 3:
			if n == 0:
				c.hud.prompt = ""
				return
			await c.tick
			continue
		c.hud.prompt = "Hold %s to call the battery (%d left)" % [Sim.keys.label(&"interact"), _strikes]
		if Sim.held(&"interact") or (auto and not _called):
			_called = true
			_strikes -= 1
			c.hud.prompt = ""
			var aim: Vector3 = mid / float(n)
			say("Cpl. Reyes", "Lantern, fire mission! Troops in the open, my mark!", ME)
			say("Lantern", "Shot, over. Splash in ten.", HQ)
			await wait(4.0 if not auto else 0.5)
			for i in 8:
				var p: Vector3 = aim + Vector3(randf_range(-22.0, 22.0), 0.0, randf_range(-22.0, 22.0))
				p.y = Sim.height_at(p.x, p.z)
				Effects.he_impact(world, p, 1.6, 400.0)
				for g in group:
					if is_instance_valid(g) and g is Soldier and g.is_alive() \
							and (g as Node3D).global_position.distance_to(p) < 9.0:
						(g as Soldier).take_hit(400.0, null)
				await wait(0.3)
			return
		await c.tick
	c.hud.prompt = ""
