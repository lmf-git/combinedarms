extends CampaignMission
## TRIAL RUN. A training base of our own, out on open ground away from the
## towns: the rifle range, the assault course, and the shooting house against
## the clock. Nothing here shoots back. The day before the war starts.
##
## Built on its own site (`MissionSite`, "plain"): in its frame x is across, z
## along, +z our end. The range shoots north (-z) at the western side, the
## assault course runs north up the eastern side, and the shooting house
## stands across the far end.

var _site: MissionSite
var _civ_hit := 0
var _lane: Array = []
var _house: Array = []
var _house_civ: Array = []

const LINE_Z := 56.0
const HOUSE_Z := -50.0

func build(where: MissionSite) -> void:
	_site = where
	var k: BoxKit = where.kit
	where.spots["start"] = Vector3(0.0, 0.0, 84.0)
	# the range: a firing point of sandbags, the lane, and the bank behind it
	for i in 4:
		var x: float = -58.0 + i * 11.0
		k.low("sand", x - 3.0, LINE_Z - 1.4, x + 3.0, LINE_Z - 0.7, 0.9)
		k.vis("concrete", x - 0.2, 0.0, LINE_Z - 0.6, x + 0.2, 1.3, LINE_Z - 0.4)
	k.solid("sand", -72.0, 0.0, -2.0, -12.0, 4.5, 4.0)
	# the tower over the line
	k.solid("wood", -18.0, 0.0, LINE_Z + 2.0, -17.6, 4.0, LINE_Z + 2.4)
	k.solid("wood", -14.4, 0.0, LINE_Z + 2.0, -14.0, 4.0, LINE_Z + 2.4)
	k.solid("wood", -18.0, 0.0, LINE_Z + 5.6, -17.6, 4.0, LINE_Z + 6.0)
	k.solid("wood", -14.4, 0.0, LINE_Z + 5.6, -14.0, 4.0, LINE_Z + 6.0)
	k.vis("wood", -18.4, 4.0, LINE_Z + 1.6, -13.6, 4.3, LINE_Z + 6.4)
	k.vis("tin", -18.6, 6.6, LINE_Z + 1.4, -13.4, 6.8, LINE_Z + 6.6)
	# the assault course: walls to go over, low then high, a zigzag of sandbags
	var walls := [[44.0, 1.0], [32.0, 1.2], [20.0, 1.0], [6.0, 1.6], [-8.0, 1.1]]
	for wl in walls:
		k.low("plywood", 26.0, float(wl[0]) - 0.15, 52.0, float(wl[0]) + 0.15, float(wl[1]))
	for j in 3:
		var z: float = -18.0 - j * 6.0
		var x0: float = 26.0 if j % 2 == 0 else 33.0
		k.low("sand", x0, z - 0.5, x0 + 19.0, z + 0.5, 1.0)
	k.fence(Vector2(22.0, 60.0), Vector2(22.0, -38.0), 1.4)
	k.fence(Vector2(56.0, 60.0), Vector2(56.0, -38.0), 1.4)
	# the shooting house: plywood rooms, no roof, the doors open
	_house_walls(k)
	# huts at the near end, for the look of it
	k.hut("block", -40.0, 70.0, -26.0, 80.0, 3.0, {"s": [-33.0]}, {"e": [75.0], "n": [-33.0]}, "tin")
	k.hut("block", 26.0, 70.0, 44.0, 80.0, 3.0, {"s": [35.0]}, {"w": [75.0], "n": [30.0, 40.0]}, "tin")
	k.vis("steel", -1.0, 0.0, 74.0, -0.8, 9.0, 74.2)
	k.vis("red", -0.8, 7.6, 74.05, 1.6, 8.9, 74.15)

## Outer walls 24 by 18, a corridor down the middle, two rooms each side.
func _house_walls(k: BoxKit) -> void:
	var x0 := -12.0
	var x1 := 12.0
	var z0 := HOUSE_Z - 9.0
	var z1 := HOUSE_Z + 9.0
	var hh := 2.6
	var dw := BoxKit.DOOR_W + 0.3
	# in at the south (our end), out at the north
	k.wall_x("plywood", z1, x0, x1, 0.0, hh, [[0.0, dw, 0.0, hh]])
	k.wall_x("plywood", z0, x0, x1, 0.0, hh, [[0.0, dw, 0.0, hh]])
	k.wall_z("plywood", x0, z0, z1, 0.0, hh)
	k.wall_z("plywood", x1, z0, z1, 0.0, hh)
	# the corridor's walls, a door into each room
	k.wall_z("plywood", -2.0, z0 + 0.2, z1 - 0.2, 0.0, hh, [[HOUSE_Z + 4.5, dw, 0.0, hh], [HOUSE_Z - 4.5, dw, 0.0, hh]])
	k.wall_z("plywood", 2.0, z0 + 0.2, z1 - 0.2, 0.0, hh, [[HOUSE_Z + 4.5, dw, 0.0, hh], [HOUSE_Z - 4.5, dw, 0.0, hh]])
	# rooms split front and back
	k.wall_x("plywood", HOUSE_Z, x0 + 0.2, -2.1, 0.0, hh, [[-7.0, dw, 0.0, hh]])
	k.wall_x("plywood", HOUSE_Z, 2.1, x1 - 0.2, 0.0, hh, [[7.0, dw, 0.0, hh]])
	# a table and a cupboard or two to look round
	k.low("wood", -9.0, HOUSE_Z + 5.0, -6.5, HOUSE_Z + 6.2, 0.8)
	k.low("wood", 8.0, HOUSE_Z - 7.5, 11.0, HOUSE_Z - 6.8, 1.9)

func _pop(x: float, z: float, facing: float, civ := false) -> PopTarget:
	var t := PopTarget.new()
	t.civilian = civ
	world.add_child(t)
	c.own(t)
	t.global_transform = Transform3D(Basis(Vector3.UP, _site.rotation.y + facing), _site.at(x, z))
	t.downed.connect(_on_down)
	return t

func _on_down(t: PopTarget) -> void:
	if t.civilian:
		_civ_hit += 1
		say("Sgt. Vance", "That was a civilian, Reyes! Check your targets!", ENEMY)

func _up_count(ts: Array) -> int:
	var n := 0
	for t in ts:
		if is_instance_valid(t) and (t as PopTarget).up and not (t as PopTarget).civilian:
			n += 1
	return n

## Until every hostile among them is down.
func _all_down(ts: Array) -> void:
	if auto:
		await wait(1.0)
		for t in ts:
			if is_instance_valid(t) and not (t as PopTarget).civilian:
				(t as PopTarget).take_hit(1.0)
	while _up_count(ts) > 0:
		await c.tick

func run() -> void:
	var vance: Soldier = fight.spawn_man(0, _site.at(-20.0, LINE_Z + 8.0), "carbine", "Sgt. Vance",
		_site.at(-20.0, LINE_Z + 8.0))
	vance.health = 6000.0
	for x in [-58.0, -47.0, -36.0, -25.0]:
		for z in [40.0, 30.0, 20.0, 12.0]:
			_lane.append(_pop(x + randf_range(-3.0, 3.0), z, 0.0, false))
	await wait(4.0)

	say("Sgt. Vance", "Reyes. You're the last of the platoon through requalification, and you're shipping out tonight, so we're doing all of it in one afternoon.")
	say("Sgt. Vance", "Range first. Firing point, lane two.")
	await talk()
	var lane_pt: Vector3 = _site.at(-47.0, LINE_Z + 0.6)
	objective("Go to the firing line", lane_pt)
	await reach(lane_pt, 3.0)
	done()

	# one at a time, near to far
	say("Sgt. Vance", "Targets will come up downrange. Put them down. Take your time — aim, then squeeze.")
	await talk()
	objective("Engage the targets on the range")
	for z_i in 4:
		var row: Array = []
		for i in _lane.size():
			if i % 4 == z_i:
				(_lane[i] as PopTarget).raise()
				row.append(_lane[i])
		await _all_down(row)
		await wait(0.6)
	done()
	say("Sgt. Vance", "Good. Now again, faster — and not everyone out there is the enemy.")
	await talk()
	# all of them at once, and two in blue among them
	var civs: Array = [_pop(-50.0, 26.0, 0.0, true), _pop(-30.0, 16.0, 0.0, true)]
	for c2 in civs:
		(c2 as PopTarget).raise()
	for t in _lane:
		(t as PopTarget).raise()
	var t0: float = c.elapsed
	objective("Engage the hostile targets only")
	while _up_count(_lane) > 0:
		if auto:
			await _all_down(_lane)
			break
		c.hud.countdown = "TIME  %s" % Campaign.clock(c.elapsed - t0)
		await c.tick
	c.hud.countdown = ""
	done()
	for c2 in civs:
		(c2 as PopTarget).lower()
	say("Sgt. Vance", "%.1f seconds. %s" % [c.elapsed - t0,
		"Clean." if _civ_hit == 0 else "And you shot a farmer. Again, in the house, and get it right."])
	checkpoint()

	# the assault course
	var course: Array = [_site.at(39.0, 52.0), _site.at(39.0, 26.0), _site.at(39.0, 0.0),
		_site.at(39.0, -35.0)]
	say("Sgt. Vance", "Assault course. Over the walls, through the bags, to the far end. Clock starts when you cross the line.")
	await talk()
	objective("Run the assault course", course[0])
	await reach(course[0], 4.0)
	done()
	t0 = c.elapsed
	for i in range(1, course.size()):
		objective("Run the assault course", course[i])
		while dist_to(course[i]) > 5.0:
			if auto:
				_auto_put(course[i])
			c.hud.countdown = "COURSE  %s" % Campaign.clock(c.elapsed - t0)
			marker(course[i])
			await c.tick
	c.hud.countdown = ""
	done()
	var run_t: float = c.elapsed - t0
	say("Sgt. Vance", "%s — %s" % [Campaign.clock(run_t),
		"not bad at all." if run_t < 40.0 else "my nan does it quicker, and she's dead."])
	checkpoint()

	# the shooting house
	_house = [_pop(-7.0, HOUSE_Z + 6.0, PI * 0.5), _pop(-9.5, HOUSE_Z + 2.0, PI * 0.5),
		_pop(8.0, HOUSE_Z + 6.5, -PI * 0.5), _pop(0.0, HOUSE_Z - 2.0, 0.0),
		_pop(-8.0, HOUSE_Z - 6.0, PI * 0.5), _pop(-5.0, HOUSE_Z - 3.0, 0.0),
		_pop(9.0, HOUSE_Z - 3.0, -PI * 0.5), _pop(6.0, HOUSE_Z - 7.5, 0.0)]
	_house_civ = [_pop(-4.5, HOUSE_Z + 7.5, PI * 0.5, true), _pop(10.0, HOUSE_Z - 7.0, -PI * 0.5, true)]
	var door: Vector3 = _site.at(0.0, HOUSE_Z + 11.0)
	say("Sgt. Vance", "Last one: the house. Eight hostiles inside and people who live there. Clear every room and come out the far side.")
	await talk()
	objective("Stack up at the shooting house door", door)
	await reach(door, 3.0)
	done()
	_civ_hit = 0
	for t in _house + _house_civ:
		(t as PopTarget).raise()
	say("Sgt. Vance", "Go go go!")
	t0 = c.elapsed
	objective("Clear the shooting house")
	while _up_count(_house) > 0:
		if auto:
			await _all_down(_house)
			break
		c.hud.countdown = "HOUSE  %s" % Campaign.clock(c.elapsed - t0)
		await c.tick
	var out_pt: Vector3 = _site.at(0.0, HOUSE_Z - 12.0)
	objective("Get out the far door", out_pt)
	while dist_to(out_pt) > 3.0:
		if auto:
			_auto_put(out_pt)
		c.hud.countdown = "HOUSE  %s" % Campaign.clock(c.elapsed - t0)
		marker(out_pt)
		await c.tick
	c.hud.countdown = ""
	done()
	var house_t: float = c.elapsed - t0
	if _civ_hit > 0:
		say("Sgt. Vance", "%s, and %d dead civilians. On a real job that's the end of you. It'll do for today — but think about it." % [Campaign.clock(house_t), _civ_hit])
	elif house_t < 45.0:
		say("Sgt. Vance", "%s and nobody who didn't have it coming. That's how it's done." % Campaign.clock(house_t))
	else:
		say("Sgt. Vance", "%s. Slow, but nobody innocent got hurt. Speed comes." % Campaign.clock(house_t))
	say("Sgt. Vance", "Get your kit squared away and get some sleep. Wheels up at midnight.")
	await talk()
	win()

