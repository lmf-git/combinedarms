extends CampaignMission
## SALT LINE. A landing on a beach below a coastal village, at first light,
## for the radio station on the ridge behind it: the one their air defence
## talks to. Up the sand under the pillboxes, through the wire, through the
## village, and the transmitter put off the air before their aircraft can be
## told where the landing is.
##
## Built on a "coast" site: its +z faces the sea, so the landing comes in
## from +z and the station stands at the far (-z) end.

var _site: MissionSite
var _shore := 140.0

func build(where: MissionSite) -> void:
	_site = where
	var k: BoxKit = where.kit
	# how far out the water starts, along +z
	_shore = where.radius
	while _shore < where.radius + 600.0:
		var q: Vector3 = where.global_transform * Vector3(0.0, 0.0, _shore)
		if Sim.height_at(q.x, q.z) < Sim.sea_at(q.x, q.z) + 0.4:
			break
		_shore += 4.0
	where.spots["start"] = Vector3(0.0, 0.0, _shore - 6.0)
	print("[salt line] the water is %.0f m out from the middle" % _shore)
	# the pillboxes over the beach, and a trench of sandbags between them
	for x in [-40.0, 0.0, 40.0]:
		_pillbox(k, x, 70.0)
	for x0 in [-34.0, 6.0]:
		k.low("sand", x0, 72.0, x0 + 28.0, 73.2, 1.2)
	k.fence(Vector2(-95.0, 88.0), Vector2(95.0, 88.0), 1.6, [55.0, 130.0])
	# steel on the sand, out to the water
	var z := 100.0
	var i := 0
	while z < _shore - 12.0:
		for x in [-60.0, -24.0, 14.0, 48.0]:
			_hedgehog(k, x + float(i % 3) * 7.0 - 7.0, z)
		z += 22.0
		i += 1
	# the village
	k.hut("plaster", -50.0, 18.0, -34.0, 30.0, 3.2, {"n": [-42.0], "e": [24.0]}, {"s": [-46.0, -38.0], "w": [24.0]}, "red")
	k.hut("plaster", -20.0, 24.0, -6.0, 36.0, 3.2, {"n": [-13.0]}, {"s": [-16.0, -10.0], "e": [30.0]}, "red")
	k.hut("plaster", 10.0, 14.0, 26.0, 26.0, 3.2, {"n": [18.0], "w": [20.0]}, {"s": [14.0, 22.0]}, "red")
	k.hut("plaster", 36.0, 26.0, 52.0, 40.0, 3.2, {"w": [33.0]}, {"s": [40.0, 48.0], "n": [44.0]}, "red")
	k.hut("plaster", -30.0, -12.0, -14.0, 0.0, 3.2, {"s": [-22.0], "e": [-6.0]}, {"n": [-26.0, -18.0]}, "red")
	k.hut("plaster", 24.0, -14.0, 40.0, -2.0, 3.2, {"s": [32.0], "w": [-8.0]}, {"n": [28.0, 36.0]}, "red")
	k.low("block", -6.0, 4.0, 6.0, 4.6, 1.0)
	k.low("block", -60.0, -6.0, -56.0, 10.0, 1.1)
	# the station on the ridge: a block building, a mast, a wall round it
	k.hut("concrete", -10.0, -76.0, 10.0, -62.0, 3.6, {"s": [0.0], "e": [-70.0]}, {"s": [-6.0, 6.0], "w": [-69.0]}, "concrete")
	k.vis("steel", 16.0, 0.0, -72.0, 17.0, 42.0, -71.0)
	for y in range(4, 42, 6):
		k.vis("steel", 14.0, float(y), -74.0, 19.0, float(y) + 0.2, -69.0)
	k.vis("red_lamp", 16.0, 42.0, -72.0, 17.0, 42.6, -71.0)
	k.wall_x("block", -50.0, -24.0, 26.0, 0.0, 1.8, [[0.0, 4.0, 0.0, 1.8]])
	k.wall_z("block", -24.0, -88.0, -50.0, 0.0, 1.8)
	k.wall_z("block", 26.0, -88.0, -50.0, 0.0, 1.8)
	where.spots["station"] = Vector3(0.0, 0.0, -58.0)
	where.spots["mast"] = Vector3(20.0, 0.0, -67.0)

func _pillbox(k: BoxKit, x: float, z: float) -> void:
	# a squat concrete box with a slot facing the sea, the way in behind it
	k.wall_x("concrete", z + 3.0, x - 4.0, x + 4.0, 0.0, 2.4, [[x, 5.0, 1.1, 1.6, "slot"]], 0.6)
	k.wall_x("concrete", z - 3.0, x - 4.0, x + 4.0, 0.0, 2.4, [[x - 1.6, BoxKit.DOOR_W, 0.0, 2.0]], 0.6)
	k.wall_z("concrete", x - 4.0, z - 2.7, z + 2.7, 0.0, 2.4, [], 0.6)
	k.wall_z("concrete", x + 4.0, z - 2.7, z + 2.7, 0.0, 2.4, [], 0.6)
	k.vis("concrete", x - 4.6, 2.4, z - 3.6, x + 4.6, 3.0, z + 3.6)

func _hedgehog(k: BoxKit, x: float, z: float) -> void:
	var q: Vector3 = _site.global_transform * Vector3(x, 0.0, z)
	var y: float = Sim.height_at(q.x, q.z) - _site.floor_y
	k.turned("rust", Vector2(x - 1.2, z - 1.2), Vector2(x + 1.2, z + 1.2), y, y + 1.4, 0.25)
	k.turned("rust", Vector2(x - 1.2, z + 1.2), Vector2(x + 1.2, z - 1.2), y, y + 1.4, 0.25)

func _sp(x: float, z: float) -> Vector3:
	return _site.at(x, z)

func run() -> void:
	var beach: Vector3 = _sp(0.0, _shore - 6.0)
	var mates: Array = squad(["Sgt. Marsh", "Pvt. Duarte", "Pvt. Kowalski", "Pvt. Ibarra"], beach)
	(mates[0] as Soldier).health = 6000.0
	var lead: Array = [mates[0]]
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Marsh was killed.")
	_boats()
	var pill: Array = _men([[-40, 66, "lmg"], [0, 66, "lmg"], [40, 66, "lmg"], [-22, 70], [20, 70], [-50, 74, "dmr"]])
	var village: Array = _men([[-42, 14], [-13, 20, "smg"], [18, 10, "shotgun"], [44, 22], [-22, -4], [32, -6, "law"], [0, 8]], false)
	var station: Array = _men([[-6, -56], [6, -58, "smg"], [0, -70, "shotgun"], [-18, -60, "dmr"], [18, -56]])
	var tx: GroundTarget = site("radar", _sp(20.0, -67.0))
	tx.name = "the transmitter"
	await wait(3.0)

	say("Coxswain", "Thirty seconds! Ramp's going down!", HQ)
	say("Sgt. Marsh", "Off the ramp and up the sand, don't stop on the beach! Get to the wire!")
	await talk()
	objective("Get off the beach", _sp(0.0, 92.0))
	move_squad(_sp(0.0, 92.0))
	_shells(_sp(0.0, 100.0), 6, 28.0)
	await reach(_sp(0.0, 92.0), 20.0)
	done()
	checkpoint()

	say("Sgt. Marsh", "Gaps in the wire, left and right! Kill those pillboxes!")
	objective("Knock out the pillboxes", _sp(0.0, 66.0))
	move_squad(_sp(0.0, 76.0))
	await cleared(pill, 0)
	done()
	say("Pvt. Duarte", "Beach is ours!")
	say("Lantern", "Two-One, good work on the beach. The station's up on the ridge behind the village. It's still transmitting.", HQ)
	await talk()
	checkpoint()

	objective("Fight through the village", _sp(0.0, 10.0))
	move_squad(_sp(0.0, 10.0))
	await reach(_sp(0.0, 20.0), 20.0)
	await cleared(village, 1)
	done()
	checkpoint()

	objective("Clear the radio station", _site.spot("station"))
	move_squad(_site.spot("station"))
	await cleared(station, 1)
	done()
	say("Sgt. Marsh", "Reyes, charge on the transmitter. Take that thing off the air.")
	objective("Destroy the transmitter", tx.global_position)
	plant(tx.global_position, tx, 3.0, 5.0, 4.5)
	await destroyed([tx])
	c.hud.prompt = ""
	c.hud.progress = -1.0
	done()
	say("Lantern", "Their net just went quiet. Good work, Two-One. Hold the ridge — the second wave is coming in behind you.", HQ)
	await talk()
	checkpoint()

	var hold: Vector3 = _site.spot("station")
	objective("Hold the station until the second wave lands", hold)
	move_squad(hold)
	survive(75.0, "SECOND WAVE")
	wave(6, _sp(-90.0, -140.0), hold)
	await wait(35.0)
	say("Pvt. Kowalski", "Trucks on the coast road!")
	wave(6, _sp(90.0, -130.0), hold, ["ak", "law", "smg", "ak"])
	await wait(40.0)
	done()
	say("Sgt. Marsh", "There's the second wave. Lantern, the ridge is ours.")
	await talk()
	win()

## Their men, on the site's own plan rather than the town's: [x, z, kit?].
func _men(list: Array, hold := true) -> Array:
	var out: Array = []
	for e in list:
		var at: Vector3 = _sp(float(e[0]), float(e[1]))
		var s: Soldier = fight.spawn_man(1, at, String(e[2]) if e.size() > 2 else "", "",
			at if hold else Vector3.INF)
		s.died.connect(_on_enemy_died)
		out.append(s)
	return out

## Landing craft behind us at the water's edge: steel boxes, ramps down.
func _boats() -> void:
	var k := BoxKit.new()
	var root := Node3D.new()
	world.add_child(root)
	c.own(root)
	var q: Vector3 = _site.global_transform * Vector3(0.0, 0.0, _shore + 9.0)
	root.global_transform = Transform3D(_site.global_transform.basis,
		Vector3(q.x, Sim.sea_at(q.x, q.z), q.z))
	k.xf = root.global_transform
	for x in [-26.0, 0.0, 26.0]:
		k.vis("olive", x - 2.4, -1.0, -5.0, x + 2.4, 0.6, 6.0)
		k.vis("olive", x - 2.6, 0.6, -5.0, x - 2.2, 2.0, 6.0)
		k.vis("olive", x + 2.2, 0.6, -5.0, x + 2.6, 2.0, 6.0)
		k.vis("olive", x - 2.6, 0.6, 5.6, x + 2.6, 2.6, 6.0)
		k.turned("olive", Vector2(x, -5.0), Vector2(x, -8.0), -0.6, -0.2, 4.6)
	k.commit(root, "Boats")
	root.set_meta("kit", k)
	root.tree_exiting.connect(k.free_all)

## Their mortars on the sand round `at`, while we are on it.
func _shells(at: Vector3, n: int, spread: float) -> void:
	for i in n:
		await wait(randf_range(1.2, 3.0))
		if c.over:
			return
		var p := at + Vector3(randf_range(-spread, spread), 0.0, randf_range(-spread, spread))
		Effects.he_impact(world, Vector3(p.x, Sim.height_at(p.x, p.z), p.z), 1.0, 0.0)
