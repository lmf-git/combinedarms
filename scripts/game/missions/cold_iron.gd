extends CampaignMission
## COLD IRON. The place in the mountains the prisoner told us about: a launch
## site for the long-range missiles, a fence round a shelf of levelled rock,
## barracks, two launchers on their pads and the control bunker that fires
## them. In through the wire before dawn. When they know we are there, they
## start the count -- and the count is the mission.
##
## A "mountain" site: we come up from +z, the bunker is at the far end.

var _site: MissionSite
const COUNT := 300.0
var _t_end := INF
var _clock_on := true

func build(where: MissionSite) -> void:
	_site = where
	var k: BoxKit = where.kit
	where.spots["start"] = Vector3(-40.0, 0.0, where.radius + 10.0)
	# the wire: a square, a gate on our side, a gap where the ground is soft
	k.fence(Vector2(-100.0, 100.0), Vector2(100.0, 100.0), 3.0, [100.0, 60.0])
	k.fence(Vector2(-100.0, -100.0), Vector2(100.0, -100.0), 3.0)
	k.fence(Vector2(-100.0, -100.0), Vector2(-100.0, 100.0), 3.0)
	k.fence(Vector2(100.0, -100.0), Vector2(100.0, 100.0), 3.0)
	k.vis("red", -3.5, 1.0, 99.9, 3.5, 1.3, 100.1)
	# sangars inside each corner
	for p in [Vector2(-88.0, 88.0), Vector2(88.0, 88.0), Vector2(-88.0, -88.0), Vector2(88.0, -88.0)]:
		k.sangar(p.x, p.y, 3.0, atan2(-p.x, -p.y))
	# barracks and a motor pool
	k.hut("block", -70.0, 40.0, -40.0, 52.0, 3.2, {"n": [-55.0], "e": [46.0]}, {"s": [-66.0, -58.0, -50.0, -44.0]}, "tin")
	k.hut("block", -70.0, 10.0, -40.0, 22.0, 3.2, {"n": [-55.0], "e": [16.0]}, {"s": [-66.0, -58.0, -50.0, -44.0]}, "tin")
	k.hut("block", 40.0, 30.0, 70.0, 46.0, 5.0, {"w": [38.0]}, {"s": [46.0, 60.0]}, "tin")
	# the pads: concrete aprons, blast walls between
	for x in [-34.0, 34.0]:
		k.vis("concrete", x - 9.0, -0.02, -52.0, x + 9.0, 0.06, -20.0)
		k.solid("concrete", x - 12.0, 0.0, -54.0, x - 11.0, 4.0, -18.0)
		k.solid("concrete", x + 11.0, 0.0, -54.0, x + 12.0, 4.0, -18.0)
	# the control bunker: thick walls, a mound of earth over it, one way in
	k.hut("concrete", -12.0, -90.0, 12.0, -74.0, 3.2, {"s": [0.0]}, {}, "sand")
	k.wall_z("concrete", -2.0, -89.8, -80.0, 0.0, 3.2, [[-84.0, BoxKit.DOOR_W, 0.0, BoxKit.DOOR_H]])
	k.vis("sand", -16.0, 3.2, -94.0, 16.0, 5.0, -70.0)
	for x in [-9.0, -6.0, 3.0, 6.0, 9.0]:
		k.low("steel", x - 1.0, -89.6, x + 1.0, -88.6, 1.6)
		k.vis("screen", x - 0.8, 1.0, -88.58, x + 0.8, 1.5, -88.5)
	where.spots["console"] = Vector3(6.0, 0.0, -86.5)
	where.spots["door"] = Vector3(0.0, 0.0, -71.0)
	for z in [80.0, 20.0, -40.0]:
		where.lamp(Vector3(0.0, 6.0, z), 26.0, 1.4)

func _sp(x: float, z: float) -> Vector3:
	return _site.at(x, z)

func _men(list: Array, hold := true) -> Array:
	var out: Array = []
	for e in list:
		var at: Vector3 = _sp(float(e[0]), float(e[1]))
		var s: Soldier = fight.spawn_man(1, at, String(e[2]) if e.size() > 2 else "", "",
			at if hold else Vector3.INF)
		s.died.connect(_on_enemy_died)
		out.append(s)
	return out

func run() -> void:
	var start: Vector3 = _site.spot("start")
	var mates: Array = squad(["Sgt. Marsh", "Pvt. Duarte", "Pvt. Kowalski", "Pvt. Ibarra"], start)
	(mates[0] as Soldier).health = 6000.0
	var lead: Array = [mates[0]]
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Marsh was killed.")
	var wire: Array = _men([[-88.0, 88.0, "lmg"], [88.0, 88.0, "lmg"], [-20.0, 80.0], [24.0, 74.0, "smg"]])
	var camp: Array = _men([[-55.0, 30.0], [-48.0, 56.0, "smg"], [-62.0, 6.0], [54.0, 26.0, "shotgun"],
		[60.0, 50.0], [0.0, 30.0, "dmr"]], false)
	var pads: Array = _men([[-34.0, -14.0], [34.0, -16.0, "smg"], [-20.0, -40.0, "law"], [20.0, -44.0],
		[0.0, -60.0, "lmg"]])
	var bunker: Array = _men([[-6.0, -82.0, "shotgun"], [8.0, -78.0, "smg"], [-8.0, -88.0]])
	var tels: Array = []
	for x in [-34.0, 34.0]:
		var t: Tank = enemy_vehicle("tel_yars", _sp(x, -36.0), PI)
		t.ai = false
		tels.append(t)
	var console: GroundTarget = site("radar", _site.spot("console"))
	console.name = "the launch console"
	await wait(4.0)

	say("Sgt. Marsh", "Lantern, Two-One. At the wire. It's exactly where he said it would be.")
	say("Lantern", "Copy. Two launchers on the pads, control bunker at the north end. Nothing leaves the ground, Two-One. Nothing.", HQ)
	say("Sgt. Marsh", "Gap in the fence, left of the gate. Quiet as you like, until it isn't.")
	await talk()
	var gap: Vector3 = _sp(-40.0, 100.0)
	objective("Get through the wire", gap)
	await reach(gap, 8.0)
	done()
	checkpoint()

	objective("Clear the perimeter", _sp(0.0, 80.0))
	move_squad(_sp(0.0, 80.0))
	await cleared(wire, 1)
	done()
	# and they know
	say("Lantern", "Two-One, we're picking up their launch net. They've started the count. You have five minutes.", ENEMY)
	say("Sgt. Marsh", "Then we run. Straight through the camp to that bunker — go!")
	await talk()
	_t_end = c.elapsed + COUNT
	c.fail_when(func() -> bool: return c.elapsed > _t_end, "The missiles were launched.")
	_run_clock()
	checkpoint()

	objective("Fight through to the launch pads", _sp(0.0, -20.0))
	move_squad(_sp(0.0, -20.0))
	await reach(_sp(0.0, -10.0), 24.0)
	await cleared(camp + pads, 3)
	done()
	objective("Get into the control bunker", _site.spot("door"))
	move_squad(_site.spot("door"))
	await reach(_site.spot("door"), 6.0)
	await cleared(bunker)
	done()
	objective("Wreck the launch console", console.global_position)
	plant(console.global_position, console, 4.0, 3.0, 3.0)
	await destroyed([console])
	_clock_on = false
	c.hud.countdown = ""
	c.clear_fail_conditions()
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Marsh was killed.")
	c.hud.prompt = ""
	c.hud.progress = -1.0
	done()
	say("Lantern", "...The count's stopped. Their net has gone dead. Two-One, you did it.", HQ)
	say("Sgt. Marsh", "Charges on the launchers on the way out, lads. Nobody comes back here and starts again.")
	await talk()
	for t in tels:
		if is_instance_valid(t) and t.is_alive():
			objective("Destroy the launcher", t.global_position)
			plant(t.global_position, t, 3.0, 5.0, t.hull_radius() + 2.5)
			await destroyed([t])
			c.hud.prompt = ""
			c.hud.progress = -1.0
			done()
	checkpoint()
	var out: Vector3 = _sp(40.0, 112.0)
	wave(8, _sp(-80.0, -160.0), _sp(0.0, -20.0), ["ak", "ak", "smg", "law", "dmr"])
	say("Pvt. Duarte", "Trucks coming up the mountain road!")
	say("Sgt. Marsh", "Out the front gate to the LZ. Move!")
	objective("Get to the extraction", out)
	move_squad(out)
	await reach(out, 14.0)
	done()
	say("Sgt. Marsh", "Lantern, Two-One. Site's finished. Bring us home.")
	await talk()
	win()

## The launch count on the screen, until it is stopped.
func _run_clock() -> void:
	while _clock_on and not c.over:
		c.hud.countdown = "LAUNCH  %s" % Campaign.clock(_t_end - c.elapsed)
		await c.tick
