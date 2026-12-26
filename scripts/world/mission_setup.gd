class_name MissionSetup
extends RefCounted
## Setting up each mission's own pieces once the world is built: the battle
## and its allied flights, a strike, the carrier approach, the ramp start and its
## line of airframes, a launch from the pad, the strategic strike, forces sent
## abroad, and the opposition sent up against you.
##
## Split out of `world.gd`, whose state it works on through `world`.

var world: World
var _flight_lead: AIPlane = null
var _cas_lead: AIPlane = null

## Our own flight and a pair of gunships, flying our side's hardware. They find
## their own fights the same way the opposition does, by team.
const ALLY_WINGS := 3

# ------------------------------------------------------------------ the rocket
var pad: Node3D = null
var _apron_count := 0

## Which nationalities the search could not find ground for. A map generated
## from noise does not guarantee every country holds territory within reach of
## this particular airfield, and saying so is better than quietly dropping them.
var _abroad_missed: Dictionary = {}

func _init(w: World) -> void:
	world = w

# ------------------------------------------------------------------ on foot
## Ramp start: the flown jet is parked and inert, and you begin beside it on
## foot with a line of other airframes to choose from.
## Battle modes: airborne start over the contested sectors, with the mode
## controller laying out objectives and keeping score.
func setup_battle(id: String) -> void:
	world.player.global_transform = Transform3D(Basis(), Vector3(-500.0, 3600.0, 7200.0))
	world.player.rotation.y = deg_to_rad(-4.0)
	if NetLink.local_team(0) == 1:
		# RED, in a session: from behind the far side's sectors, heading south
		# at the BLUE side coming up from the field
		world.player.global_transform = Transform3D(Basis(), Vector3(500.0, 3700.0, -12500.0))
		world.player.rotation.y = PI + deg_to_rad(4.0)
	world.player.linear_velocity = -world.player.global_transform.basis.z * world._entry_speed(250.0)
	world.player.gear_down = false
	world.player.gear_anim = 0.0
	world.player.throttle = 0.85
	world.player.power = 0.85
	world.mode = GameMode.new()
	world.mode.name = "GameMode"
	world.add_child(world.mode)
	world.mode.start(id)
	world.mode.finished.connect(world._on_mode_finished)
	world.hud.mode = world.mode
	# the war is fought over the sectors; the rest of the world waits
	world.street_fight.hide_beyond_sectors(world.mode._layout)
	var wings: int = 3 if id in ["tdm", "ffa"] else 3
	spawn_threats(wings)
	# Somebody on our side. Every battle mode put the player up alone against a
	# flight, a pair of gunships and the ground war -- a team deathmatch with a
	# team of one. Free for all is the one where there is no side to be on.
	if id != "ffa":
		_spawn_allies()

func _spawn_allies() -> void:
	if world.net != null and world.net.active and not world.net.is_host:
		return
	var nato: bool = JetSpec.bloc_of(Sim.selected_jet) == "nato"
	var jets: Array = World.NATO_JETS if nato else World.OPFOR_JETS
	var rotary: Array = World.NATO_HELIS if nato else World.OPFOR_HELIS
	var lead: AIPlane = null
	for i in ALLY_WINGS:
		var b := AIPlane.new()
		b.setup(jets[i % jets.size()])
		b.team = 0
		b.name = "Blue %d" % (i + 1)
		b.home = Vector3(1200.0 * i - 1200.0, 0.0, -2600.0)
		b.patrol_r = 2600.0 + i * 500.0
		world.add_child(b)
		# off the player's wing, heading the same way into the fight
		var at := Vector3(-500.0 + (i + 1) * 420.0, 3500.0 - i * 120.0, 7500.0 + i * 260.0)
		b.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-4.0)), at)
		b.linear_velocity = -b.global_transform.basis.z * 230.0
		if i % 2 == 1 and is_instance_valid(lead):
			b.leader = lead
			b.slot = Vector3(90.0, -18.0, 120.0)
		else:
			lead = b
		b.died.connect(_on_ally_down)
		world._reset_interp.call_deferred(b)
	for i in 2:
		var h := AIHeli.new()
		h.setup(rotary[i % rotary.size()])
		h.team = 0
		h.name = "Blue Gunship %d" % (i + 1)
		h.home = Vector3(-1200.0 + i * 2400.0, 0.0, -3400.0)
		world.add_child(h)
		var hz: float = 600.0 + i * 300.0
		var hx: float = -800.0 + i * 1600.0
		h.global_transform = Transform3D(Basis(Vector3.UP, 0.0),
			Vector3(hx, Sim.height_at(hx, hz) + 220.0, hz))
		h.died.connect(_on_ally_down)
		world._reset_interp.call_deferred(h)
	Sim.report("friendlies up: %d fighters and a pair of gunships on our side" % ALLY_WINGS,
		Sim.Ev.INFO)

## A tanker for `who`, of the sort that fits it, out in front and going its
## way: the KC-135 for a boom, or for a probe on that side, and the Il-78 for the
## other side's. The host's to put up; a client asks for it (`NetLink`).
const TANKER_AHEAD := 4500.0

func call_tanker(who: Aircraft, ahead: float = TANKER_AHEAD) -> Aircraft:
	if world.net != null and world.net.active and not world.net.is_host:
		world.net.ask_tanker()
		return null
	if who.refuel.nearest_tanker() != null:
		return null
	var id := "kc135"
	if who.refuel.kind() != "boom" and JetSpec.bloc_of(String(who.spec.get("id", ""))) == "opfor":
		id = "il78"
	var v := AirRefuel.velocity_of(who)
	var dir := Vector3(v.x, 0, v.z).normalized() if Vector2(v.x, v.z).length() > 20.0 \
		else -who.global_transform.basis.z
	var at: Vector3 = who.global_position + dir * ahead
	# clear of every hill on the way out
	var high := 0.0
	for k in 12:
		var q: Vector3 = at + dir * float(k) * 2500.0
		high = maxf(high, Sim.height_at(q.x, q.z))
	at.y = maxf(AirRefuel.TANKER_ALT, high + 1500.0)
	var t := AIPlane.new()
	t.setup(id)
	t.role = "tanker"
	t.team = who.team
	t.name = "Texaco" if id == "kc135" else "Midas"
	t.home = at
	world.add_child(t)
	t.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), at)
	t.linear_velocity = dir * AirRefuel.TANKER_SPEED
	t.throttle = 0.4
	t.power = 0.4
	t.died.connect(func(_w): Sim.report("the tanker is down", Sim.Ev.BAD))
	world._reset_interp.call_deferred(t)
	Sim.report("%s on station: %s, %.0f m" % [t.name, t.display_name(), at.y], Sim.Ev.INFO)
	return t

func _on_ally_down(who: Node) -> void:
	if world.mode and world.mode.running:
		world.mode.register_kill(0)
	Sim.report("%s is down" % who.name, Sim.Ev.BAD)

## The range with nothing on it that can hurt an aeroplane: armour columns,
## shipping and helicopters to find and hit, wave after wave.
func setup_strike() -> void:
	if world._drive_kind != "" or world._ship_kind != "":
		# in a vehicle or a boat: the ramp parks the aeroplanes and puts you
		# in the seat, and the range is laid out round it the same as ever
		setup_ramp()
	else:
		world.player.global_transform = Transform3D(Basis(), Vector3(-500.0, 3000.0, 6000.0))
		world.player.rotation.y = deg_to_rad(-4.0)
		world.player.linear_velocity = -world.player.global_transform.basis.z * world._entry_speed(230.0)
		world.player.gear_down = false
		world.player.gear_anim = 0.0
		world.player.throttle = 0.8
		world.player.power = 0.8
	world.mode = GameMode.new()
	world.mode.name = "GameMode"
	world.add_child(world.mode)
	world.mode.start("strike")
	world.mode.finished.connect(world._on_mode_finished)
	world.hud.mode = world.mode
	Sim.report("the column is up the valley, the shipping is offshore east; M for the map",
		Sim.Ev.INFO)

func in_rocket() -> bool:
	return is_instance_valid(world.rocket) and world.rocket.occupied

## The launch base there is, if this map has one (`Wayside.base`).
func _launch_base() -> Wayside:
	if is_instance_valid(world.scenery) and not (world.scenery as Scenery).wayside.base.is_empty():
		return (world.scenery as Scenery).wayside
	return null

## Where a rocket or the starship stands: on its pad at the launch base. Without
## one, somewhere level and dry near the field: east of the runway for choice, so
## the first thing it flies over is not the flight line.
func _pad_site(reach := 40.0) -> Vector3:
	var lb: Wayside = _launch_base()
	if lb != null:
		var on: Vector2 = LaunchBase.SHIP if reach > 60.0 else LaunchBase.ROCKET
		var q: Vector2 = lb.base_at(on.x, on.y)
		return Vector3(q.x, 0.0, q.y)
	var best := Vector3(2800.0, 0.0, -400.0)
	var best_rough := 1e9
	for o in [Vector2(2800, -400), Vector2(3600, 900), Vector2(2800, -2400),
			Vector2(4800, 0), Vector2(-2800, -400), Vector2(-3600, 1200),
			Vector2(0, -5200), Vector2(0, 5200)]:
		var c: Vector2 = o
		var h: float = Sim.height_at(c.x, c.y)
		if h < Sim.sea_at(c.x, c.y) + 3.0:
			continue
		var rough := 0.0
		for d in [Vector2(reach, 0), Vector2(-reach, 0), Vector2(0, reach), Vector2(0, -reach)]:
			rough = maxf(rough, absf(Sim.height_at(c.x + d.x, c.y + d.y) - h))
		if rough < best_rough:
			best_rough = rough
			best = Vector3(c.x, 0.0, c.y)
		if rough < 2.0:
			break
	return best

## On the pad, in the capsule, with everything still to do.
func setup_launch(which := "orbital") -> void:
	setup_ramp()
	var big: bool = which == "starship"
	var at := _pad_site(85.0 if big else 40.0)
	var ground: float = maxf(Sim.height_at(at.x, at.z), Sim.sea_at(at.x, at.z))
	pad = Node3D.new()
	pad.name = "LaunchPad"
	var lb: Wayside = _launch_base()
	var st := MeshKit.begin()
	if lb != null and big:
		# the base's own apron, held level under her: she stands on her wheels and
		# her ramp comes down to it
		pad.tree_exiting.connect(Obstacles.remove.bind(
			Obstacles.add_box(Vector3(at.x, ground - 8.0, at.z), 115.0, 8.03, 75.0, lb.base_yaw())))
	elif lb != null:
		# its own table and tower; whose arms hold on to it until it goes
		pass
	elif big:
		# an apron to stand on, with room to walk round it and up the ramp:
		# it goes up off its own deck, and wants no tower. The ship lies nose
		# to the east on it, so it is longer that way.
		MeshKit.box(st, Vector3(230.0, 8.0, 150.0), Vector3(0.0, -3.97, 0.0))
		pad.tree_exiting.connect(Obstacles.remove.bind(
			Obstacles.add_box(Vector3(at.x, ground - 8.0, at.z), 115.0, 8.03, 75.0)))
		# and what grew there grubbed up
		if is_instance_valid(world.scenery):
			for dx in [-70.0, 0.0, 70.0]:
				world.scenery.bury(Vector3(at.x + float(dx), ground, at.z), 88.0)
	else:
		if is_instance_valid(world.scenery):
			world.scenery.bury(Vector3(at.x, ground, at.z), 130.0)
		MeshKit.box(st, Vector3(70.0, 8.0, 70.0), Vector3(0.0, -4.0, 0.0))
		# the flame trench, and the tower beside it
		MeshKit.box(st, Vector3(9.0, 108.0, 9.0), Vector3(22.0, 54.0, 0.0))
		for arm_y in [28.0, 58.0, 82.0, 96.0]:
			MeshKit.box(st, Vector3(16.0, 1.6, 2.4), Vector3(12.0, arm_y, 0.0))
	if lb == null:
		pad.add_child(MeshKit.mi(MeshKit.finish(st,
			MeshKit.mat(Color(0.52, 0.50, 0.47), 0.85, 0.1)), "Pad"))
	world.add_child(pad)
	pad.global_position = Vector3(at.x, ground, at.z)
	if which == "starship":
		world.rocket = Starship.new()
		world.rocket.name = "Starship"
	else:
		world.rocket = LaunchVehicle.new()
		world.rocket.name = "LaunchVehicle"
	world.rocket.setup(Vector3(at.x, ground, at.z), which, LaunchBase.TABLE if lb != null and not big else 0.0)
	world.add_child(world.rocket)
	if lb != null and not big:
		var arms := LaunchBase.Arms.new()
		arms.sc = world.scenery
		arms.rocket = world.rocket
		pad.add_child(arms)
	var in_orbit: bool = LaunchVehicle.orbit_start
	LaunchVehicle.orbit_start = false
	var approach: bool = big and String(Sim.mission) == "dock"
	var sun_approach: bool = big and String(Sim.mission) == "sundock"
	if big:
		# the carrier, holding station over the field: the same place on
		# every machine, since the pad is
		var cap := CapitalShip.new()
		cap.setup(Sim.world_to_space(Vector3(at.x, ground, at.z)).normalized())
		world.add_child(cap)
		pad.tree_exiting.connect(cap.queue_free)
		# and SOVEREIGN out by the sun, with a carrier docked in her: the
		# warp drive's last stop
		var sov := CapitalShip.new()
		sov.setup_sovereign()
		world.add_child(sov)
		pad.tree_exiting.connect(sov.queue_free)
		var inner := CapitalShip.new()
		inner.setup_nested(sov)
		world.add_child(inner)
		pad.tree_exiting.connect(inner.queue_free)
	if approach:
		(world.rocket as Starship).start_near(CapitalShip.live)
	elif sun_approach:
		(world.rocket as Starship).go_to_sovereign()
	elif in_orbit:
		world.rocket.put_in_orbit(LaunchVehicle.ORBIT_START_H)
	if big and is_instance_valid(world.net) and world.net.active and not world.net.is_host:
		# the one the host is flying: aboard it, on the bridge
		var ship: Starship = world.rocket
		_stand_aboard(ship, Starship.STAND[world.net.my_id % Starship.STAND.size()])
		Sim.report("aboard the starship — %s has the controls; U at the pilot's seat when it is free" %
			world.net.name_of(1), Sim.Ev.GOOD)
		return
	enter_rocket()
	if approach:
		Sim.report("SPACE APPROACH — the %s is 2.4 km ahead, her hangar open. Fly in and set down on the deck" %
			CapitalShip.NAME, Sim.Ev.GOOD)
		Sim.report("SHIFT the engine, R/F up and down, X the dampers to stop, G the gear. Under 4 m/s on the wheels",
			Sim.Ev.INFO)
	elif sun_approach:
		Sim.report("SUN APPROACH — SOVEREIGN is 4 km ahead, sixteen kilometres of her, her hangar open with a carrier docked inside",
			Sim.Ev.GOOD)
		Sim.report("Fly in and set down on her deck, or on into the carrier's mouth and onto hers. SHIFT the engine, R/F, X the dampers, G the gear",
			Sim.Ev.INFO)
	elif in_orbit:
		Sim.report("in orbit, %d km up over the field. Burn against the way you are going to come down" %
			int(LaunchVehicle.ORBIT_START_H / 1000.0), Sim.Ev.INFO)

func enter_rocket() -> void:
	if not is_instance_valid(world.rocket):
		return
	# one seat, and one ship, between everybody in the session
	if world.rocket is Starship and is_instance_valid(world.net) and not world.net.starship.claim():
		return
	world.on_foot = false
	if is_instance_valid(world.walker):
		world.walker.queue_free()
	world.walker = null
	world.hud.walker = null
	if not world.rocket.dismount_requested.is_connected(leave_rocket):
		world.rocket.dismount_requested.connect(leave_rocket)
	# the press that sat him down is not the one that gets him up again
	Sim.block_until_released([&"interact"])
	world.rocket.mount(true)
	world.hud.rocket = world.rocket
	if world.rocket is Starship:
		Sim.report("STARSHIP — R lifts it off the pad, SHIFT the main engine, G the gear, V the gravity field, X the dampers",
			Sim.Ev.GOOD)
		Sim.report("P the view from the seat or from outside, B the cargo ramp, U up out of the seat to walk about",
			Sim.Ev.INFO)
		Sim.report("the warp drive: K picks where (the moon, home, the other planets), J goes. Above 20 km.",
			Sim.Ev.INFO)
		return
	Sim.report("%s — hold SHIFT for full throttle; it lifts when thrust beats weight, or H flies it" %
		world.rocket.display_name().to_upper(), Sim.Ev.GOOD)
	Sim.report("straight up first, then lean east a little at a time. T sets the attitude hold; SPACE drops a dry stage",
		Sim.Ev.INFO)
	Sim.report("orbit is about 7.8 km/s ACROSS at 200 km, not up. The panel shows the orbit's high and low points",
		Sim.Ev.INFO)

## On his feet in the ship, at `at` in it, facing forward.
func _stand_aboard(ship: Starship, at: Vector3) -> void:
	world.crew.spawn_walker(ship.global_position)
	world.walker.enter_frame(ship.hold_node(), ship)
	world.walker.position = at
	world.walker.yaw = 0.0
	world.walker.rotation.y = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func leave_rocket() -> void:
	if not is_instance_valid(world.rocket):
		return
	if world.rocket is Starship and world.rocket.alive:
		# it looks after itself: up out of the seat at any time, in the air or
		# out of it, and it is the same space he was sitting in
		var ship: Starship = world.rocket
		ship.leave_seat()
		world.hud.rocket = null
		Sim.block_until_released([&"interact"])
		_stand_aboard(ship, ship.hold_node().get_meta("helm"))
		return
	if world.rocket.alive and (not world.rocket.landed or world.rocket.throttle > 0.01):
		Sim.report("not from up here: put it on the ground first", Sim.Ev.BAD)
		return
	var at: Vector3 = world.rocket.global_position + Vector3(16.0, 0.0, 6.0)
	world.rocket.mount(false)
	world.hud.rocket = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.crew.spawn_walker(Vector3(at.x, maxf(Sim.height_at(at.x, at.z), Sim.sea_at(at.x, at.z)) + 1.2, at.z))

## Three km final on the boat.
func setup_carrier_approach() -> void:
	# down the landing area's line, which is nine degrees off her course
	var f: Transform3D = world.carrier.landing_frame()
	var aim: Vector3 = world.carrier.aim_point()
	var out := 3400.0
	world.player.global_transform = Transform3D(f.basis, aim + f.basis.z * out
		+ f.basis.y * out * tan(deg_to_rad(Carrier.GLIDE)))
	world.player.linear_velocity = -world.player.global_transform.basis.z * world._entry_speed(72.0)
	world.player.gear_down = true
	world.player.gear_anim = 1.0
	world.player.flaps = 1.0
	world.player.hook_down = true
	world.player.hook_anim = 1.0
	world.player.throttle = 0.45
	world.player.power = 0.45
	Sim.report("Carrier three miles. Hook is down, aim for the two wire.", Sim.Ev.INFO)
	Sim.report("TAB opens aircraft actions if you need to reset anything.", Sim.Ev.INFO)

## FREE FLIGHT from the carrier: on the catapult picked in the hangar
## (`StartSpot.cat`), hooked up, flaps down, waiting for full power.
func setup_deck_start() -> void:
	var cv: Carrier = world.carrier
	if not is_instance_valid(cv):
		Sim.report("No carrier at sea — starting in the air.", Sim.Ev.BAD)
		return
	# a joiner in something the deck will not take, when the host started
	# here: the free-flight air start instead
	if not JetSpec.deck_launch(Sim.selected_jet):
		Sim.report("Too big for the carrier's deck — starting in the air.", Sim.Ev.INFO)
		return
	# The chart moved under her first, as a far runway start does. Left on the
	# home field she lies a hundred and more kilometres out, where the sphere
	# has fallen kilometres away from the chart: while the satellite view came
	# down (which holds the chart where it is) the wheels found no deck under
	# them and the aeroplane was set down on the sea and destroyed. And the
	# ground and the view then have to be built where she is anyway.
	StartSpot._chart_to(world, cv.global_position.x, cv.global_position.z)
	cv.resync()
	world.player.gear_down = true
	world.player.gear_anim = 1.0
	world.player.flaps = 1.0
	world.player.flap_anim = 1.0
	world.player.power = 0.0
	world.player.seat_on_catapult(cv, StartSpot.cat)
	world._reset_interp(world.player)
	Sim.report("On catapult %d. Full power and hold it to launch." % (StartSpot.cat + 1), Sim.Ev.INFO)
	Sim.report("Gear up with G once you are climbing away.", Sim.Ev.INFO)

## The chart under the ship you start in now, on the way in, rather than
## whenever the view first got far enough from the field to notice: she can
## be a couple of hundred kilometres out, and the ground and the sea there
## were the far edge of a chart built for the runway. One rebuild here,
## before the satellite view comes down to her, not a stall at the end of it
## -- for the carrier and the amphibious ship too, which came down onto a
## ship and a sea still being built the first time.
func _chart_onto(n: Node3D) -> void:
	if not is_instance_valid(n) or not Sim.globe:
		return
	var sp: Vector3 = n.global_position
	if Vector2(sp.x, sp.z).length() > 5000.0:
		world.chart_follow.rechart(Sim.chart_to_dir(sp.x, sp.z))

## A place on the field's flight line, `x` and `z` as the field was laid out
## in the chart the world was built on, as it is in the chart now: nose west
## as the line is parked, on the apron, `lift` over it. The hangar's view of
## the planet moves the chart to whatever it is held over -- the fleet, for a
## ship -- and the line laid at the old numbers stood a few hundred metres
## over the sea beside her, and fell into it.
func _on_ramp(x: float, z: float, lift: float) -> Transform3D:
	var b := Vector3(x, 0.0, z)
	var p: Vector3 = Sim.boot_affine(b) * b
	var yaw: Basis = Basis(Vector3.UP, deg_to_rad(-90.0) + _ramp_turn())
	var up: Vector3 = Sim.up_at(p) if Sim.globe else Vector3.UP
	return Transform3D(Basis(Quaternion(Vector3.UP, up)) * yaw,
		Vector3(p.x, world._apron_y(p.x, p.z) + lift, p.z))

## How far the field's axes are turned in the chart now from the chart it was
## laid out in: nothing, while the chart is that one.
func _ramp_turn() -> float:
	var bx: Vector3 = Sim.boot_affine(Vector3(150.0, 0.0, -300.0)).basis.x
	return atan2(-bx.z, bx.x)

## `quiet` is the race: the flight line and the car, and nothing else -- no
## vehicle park (whose ASAT launcher put a constellation up) and nobody's kit
## abroad (which stood a hostile SAM site in range of the course).
func setup_ramp(quiet := false) -> void:
	var row := [["f22", -150.0], ["f35", -220.0], ["f16", -290.0], ["f15", -360.0]]
	var idx := 0
	for i in row.size():
		if row[i][0] == Sim.selected_jet:
			idx = i
	var slot: Array = row[idx]
	world.player.global_transform = _on_ramp(150.0, float(slot[1]), world._stance(world.player.spec))
	world.player.gear_down = true
	world.player.gear_anim = 1.0
	world.player.throttle = 0.0
	world.player.active = false
	world.player.add_to_group("boardable")
	world.parked = [world.player]
	for i in row.size():
		if i == idx:
			continue
		var j: Aircraft
		if JetSpec.is_rotary(row[i][0]):
			j = PlayerHeli.new()
		else:
			j = PlayerJet.new()
		j.setup(row[i][0])
		j.team = 0
		j.name = "Parked %s" % row[i][0]
		j.active = false
		world.add_child(j)
		j.global_transform = _on_ramp(150.0, float(row[i][1]), world._stance(j.spec))
		j.gear_down = true
		j.gear_anim = 1.0
		j.set_canopy(true, true)
		j.add_to_group("boardable")
		j.add_to_group("hittable")
		world._reset_interp.call_deferred(j)
		world.parked.append(j)
	world.player.set_canopy(true, true)
	# The apron parks OUR vehicles, and only ours. It used to lay out a T-90, a
	# ZTZ-99 and a Msta on the home flight line alongside the Abrams and hand
	# them all to the player on team 0 — a Russian tank in American markings
	# parked outside an American hangar, friendly to the side it belongs to the
	# other of. Everybody else's kit belongs in their own country, and this
	# world already knows where that is: `Sim.region_faction` says whose ground
	# any point on the map is.
	var mine := String(JetSpec.get_spec(Sim.selected_jet).get("faction", "usa"))
	var garage := PackedStringArray()
	var abroad := PackedStringArray()
	for k in VehicleSpec.KINDS:
		var f := String(VehicleSpec.KINDS[k].get("faction", ""))
		if f == mine:
			garage.append(String(k))
		elif f != "" and not bool(VehicleSpec.KINDS[k].get("civil", false)):
			abroad.append(String(k))
	var lot: Array[Tank] = []
	if quiet:
		garage.clear()
		abroad.clear()
	for i in garage.size():
		# Twenty-four metres apart, not fifteen: an ASAT launcher is over
		# fourteen metres long and a Patriot not much less, so at the old
		# spacing the long vehicles sat almost nose to tail.
		var lt: Transform3D = _on_ramp(196.0, -424.0 - i * 24.0, 0.0)
		lot.append(world._spawn_tank(lt.origin,
			deg_to_rad(-90.0) + _ramp_turn(), 0, garage[i]))
	_apron_count = garage.size()
	if not abroad.is_empty():
		deploy_abroad(abroad)
	# Stand clear of the nose, however big the aeroplane is. A fixed fourteen
	# metres to the side is outside an F-22 and inside an AC-130's wing.
	var nose: float = maxf(absf(world.player.bounds.position.z), absf(world.player.bounds.end.z))
	world.crew.spawn_walker(world.player.global_transform * Vector3(0.0, 0.0, -(nose + 5.0)))
	if world._ship_kind == "carrier":
		world._ship_kind = ""
		world.crew.enter_carrier()
		_chart_onto(world.carrier)
		return
	if world._ship_kind == "amphib":
		world._ship_kind = ""
		world.crew.enter_carrier(world.amphib)
		_chart_onto(world.amphib)
		return
	if world._ship_kind != "":
		# put the captain on a ship of the chosen type rather than on the ramp
		var pick: Ship = null
		for sh in world.get_tree().get_nodes_in_group("ships"):
			if is_instance_valid(sh) and (sh as Ship).kind == world._ship_kind:
				pick = sh
				break
		if pick == null:
			pick = Ship.new()
			pick.setup(world._ship_kind, 0)
			world.add_child(pick)
			var at := world.fleet_yard.deep_water(Vector3(26000.0, 0, 2400.0))
			pick.global_position = Vector3(at.x, Sim.sea_surface(at.x, at.z), at.z)
		world._ship_kind = ""
		world.crew.enter_ship(pick)
		# The chart under her now, on the way in, rather than whenever the
		# view first got far enough from the field to notice: she can be a
		# couple of hundred kilometres out, and the ground and the sea there
		# were the far edge of a chart built for the runway. One rebuild here,
		# before the satellite view comes down to her, not a stall at the end
		# of it.
		_chart_onto(pick)
		return
	if world.arty_test != "" and world._drive_kind == "":
		world._drive_kind = world.arty_test
	if world._drive_kind != "":
		# only the vehicles just parked on the ramp, never a group search
		var got: Tank = null
		# FREE FLIGHT in something that drives: on the runway or in the town
		# picked for it in the hangar, not the field's vehicle park
		var placed: Array = StartSpot.drive_spot(world) if world._free_start else []
		if not placed.is_empty():
			got = world._spawn_tank(placed[0], float(placed[1]), 0, world._drive_kind)
			lot.append(got)
		for v in lot:
			if got != null:
				break
			if is_instance_valid(v) and v.kind == world._drive_kind:
				got = v
				break
		if got == null:
			# The ramp parks a fixed set, and anything outside it — a launcher,
			# say — was offered in the menu, previewed, and then left you
			# standing on the apron beside an aeroplane wondering what happened.
			# If it is not parked, put one there.
			var spot: Vector3 = Vector3(-260.0, 0.0, 900.0)
			if is_instance_valid(world.player):
				spot = world.player.global_position + Vector3(-38.0, 0.0, 26.0)
			got = world._spawn_tank(spot, deg_to_rad(90.0), 0, world._drive_kind)
			lot.append(got)
		if is_instance_valid(got):
			got.apply_loadout()
			world.crew.enter_tank(got)
		world._drive_kind = ""
		return
	Sim.report("Walk to a jet and press U to climb in.", Sim.Ev.INFO)
	Sim.report("WASD walk, SHIFT run, CTRL crouch, SPACE jump, V fire, C view.", Sim.Ev.INFO)

## Shipping. A screen around the carrier, a submarine off the group, and some
## civil traffic further out so the ocean is not an empty blue plane.
## Call a strategic strike from a friendly submarine onto whatever is currently
## designated: the sensor aim point, or the map fire mission if one is set.
func strategic_strike() -> void:
	var at := Vector3.INF
	if world.pod != null and world.pod.active:
		at = world.pod.aim_point()
	if at == Vector3.INF and world.map != null and world.map.has_method("target_point"):
		at = world.map.target_point()
	if at == Vector3.INF:
		Sim.report("strategic strike: designate a target first", Sim.Ev.BAD)
		return
	var boat: Ship = null
	for sh in world.get_tree().get_nodes_in_group("ships"):
		if is_instance_valid(sh) and (sh as Ship).team == 0 and (sh as Ship).can_launch():
			boat = sh
			break
	if boat == null:
		Sim.report("strategic strike: no boat on station", Sim.Ev.BAD)
		return
	boat.launch_strategic(at)

## Kept here for the scripts that reach it by name: see `FleetYard.deep_water_near`.
func deep_water_near(at: Vector3, rings: int) -> Vector3:
	return world.fleet_yard.deep_water_near(at, rings)

## Put everybody else's vehicles where they belong: on ground that is actually
## theirs. The map is generated with a nationality per region, so this walks out
## looking for a patch that answers to the right country and leaves the vehicle
## standing on it — friendly or hostile according to which bloc it is from,
## rather than everything being handed to the player.
func deploy_abroad(kinds: PackedStringArray) -> void:
	var placed := 0
	for k in kinds:
		var want := String(VehicleSpec.KINDS[k].get("faction", ""))
		if want == "":
			continue
		var at := Vector3.INF
		# A ring search out from the field: near enough to find on a sortie,
		# far enough to be somebody else's country. Widened after measuring —
		# a narrower ring left about a third of the foreign kit unplaced,
		# because a given nationality does not necessarily hold much ground
		# within thirty kilometres of this particular airfield.
		# Across the world, not across a theatre.
		#
		# The ring used to stop at 120 km because that was as far as the
		# authored square went, and a nationality that held no ground inside it
		# simply had no kit anywhere. There is no square now: the terrain, the
		# coastlines and the borders all run to the far side of the planet, so
		# the search does too. It walks outward -- near ground first, because
		# kit you can reach on a sortie is worth more than kit you cannot -- and
		# only goes long if the near country belongs to somebody else.
		for attempt in 1400:
			var a := randf() * TAU
			var reach: float = lerpf(20_000.0, 2_400_000.0,
				pow(float(attempt) / 1400.0, 2.0))
			var r: float = randf_range(8000.0, reach)
			var q := Vector3(cos(a) * r, 0.0, sin(a) * r)
			if Sim.region_faction(q.x, q.z) != want:
				continue
			# not in the sea, and not up a cliff
			var h := Sim.height_at(q.x, q.z)
			if h < Sim.sea_at(q.x, q.z) + 6.0:
				continue
			var n := Sim.normal_at(q.x, q.z)
			if n.dot(Vector3.UP) < 0.93:
				continue
			at = Vector3(q.x, h, q.z)
			break
		if at == Vector3.INF:
			_abroad_missed[want] = int(_abroad_missed.get(want, 0)) + 1
			continue
		# Hostile or not according to which side WE are on, not according to a
		# fixed idea of who the good guys are. Flying for Russia, an Abrams
		# standing in Kansas is the enemy; `Tank.team_of` alone would have
		# handed it to the player as a friend.
		var mine_bloc := String(JetSpec.FACTIONS.get(
			String(JetSpec.get_spec(Sim.selected_jet).get("faction", "usa")), {}
			).get("bloc", "nato"))
		var their_bloc := String(JetSpec.FACTIONS.get(want, {}).get("bloc", "nato"))
		var t := world._spawn_tank(at, randf() * TAU,
			0 if their_bloc == mine_bloc else 1, k)
		t.ai = true
		placed += 1
	var miss := PackedStringArray()
	for f2 in _abroad_missed:
		miss.append("%s x%d" % [String(f2), int(_abroad_missed[f2])])
	print("[garage] flying %s (%s): %d of ours on the apron, %d foreign vehicle(s) in their own country%s"
		% [Sim.selected_jet,
			String(JetSpec.get_spec(Sim.selected_jet).get("faction", "?")),
			_apron_count, placed,
			"" if miss.is_empty() else
			"; no ground found for " + ", ".join(miss)])

func spawn_threats(count := -1) -> void:
	# in a session, only the host simulates the opposition; clients receive it
	if world.net != null and world.net.active and not world.net.is_host:
		return
	# the opposition flies the other bloc's hardware
	var enemy: Array = World.OPFOR_JETS if JetSpec.bloc_of(Sim.selected_jet) == "nato" else World.NATO_JETS
	var n: int = 3 if count < 0 else count
	for i in n:
		var b := AIPlane.new()
		b.setup(enemy[i % enemy.size()])
		b.team = 1
		b.name = "Bandit %d" % (i + 1)
		b.home = Vector3(1400.0 * i - 1400.0, 0, -4200.0)
		b.patrol_r = 2400.0 + i * 600.0
		world.add_child(b)
		b.global_transform = Transform3D(Basis(), Vector3(-1700.0 + i * 1900.0, 3900.0 + i * 450.0, -2600.0 - i * 900.0))
		b.rotation.y = deg_to_rad(170.0 + 8.0 * i)   # nose-on to the player
		b.linear_velocity = -b.global_transform.basis.z * 240.0
		world._reset_interp.call_deferred(b)
		b.died.connect(world._on_bandit_down)
		# Pairs: number one leads, number two flies his wing, and so on down the
		# flight. They cruise in the slot and split when there is something to
		# fight, which is what a patrol actually looks like.
		if i % 2 == 1 and _flight_lead != null and is_instance_valid(_flight_lead):
			b.leader = _flight_lead
			b.slot = Vector3(90.0, -18.0, 120.0) if (i / 2.0) < 1.0 \
				else Vector3(-90.0, -18.0, 120.0)
			# in the slot from the start: a flight takes off together, and
			# making the wingman rejoin from two kilometres every match just
			# means he spends the first minute of it catching up
			b.global_transform = Transform3D(_flight_lead.global_transform.basis,
				_flight_lead.global_transform * b.slot)
			b.linear_velocity = _flight_lead.linear_velocity
		else:
			_flight_lead = b
	var picks := [["sam", Vector3(-900, 0, -8300)], ["sam", Vector3(1400, 0, -9400)],
		["radar", Vector3(200, 0, -8900)], ["fuel", Vector3(700, 0, -8600)],
		["hangar", Vector3(-300, 0, -9200)]]
	# a pair of gunships working low over the sectors
	if world.mode == null or world.mode.mode not in ["tdm", "ffa"]:
		var rotary: Array = World.OPFOR_HELIS if JetSpec.bloc_of(Sim.selected_jet) == "nato" \
			else World.NATO_HELIS
		for i in 2:
			var h := AIHeli.new()
			h.setup(rotary[i % rotary.size()])
			h.team = 1
			h.name = "Gunship %d" % (i + 1)
			h.home = Vector3(-1200.0 + i * 2400.0, 0, -5200.0)
			world.add_child(h)
			var hx: float = h.home.x
			var hz: float = h.home.z + 400.0
			h.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(180.0)),
				Vector3(hx, Sim.height_at(hx, hz) + 260.0, hz))
			h.died.connect(world._on_bandit_down)
			world._reset_interp.call_deferred(h)
	if world.mode != null and world.mode.mode in ["tdm", "ffa"]:
		return
	# A pair working the ground: the aeroplanes that are not trying to shoot
	# you down are the ones that make the field feel busy.
	var cas: Array = World.OPFOR_CAS if JetSpec.bloc_of(Sim.selected_jet) == "nato" \
		else World.NATO_CAS
	for i in 2:
		var m := AIPlane.new()
		m.setup(cas[i % cas.size()])
		m.role = "cas"
		m.team = 1
		m.name = "Mud Mover %d" % (i + 1)
		m.home = Vector3(-2000.0 + i * 3800.0, 0, -7000.0)
		m.patrol_r = 3200.0
		world.add_child(m)
		var mx: float = m.home.x
		var mz: float = m.home.z - 5000.0
		m.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(180.0 + 10.0 * i)),
			Vector3(mx, Sim.height_at(mx, mz) + 2400.0 + i * 300.0, mz))
		m.linear_velocity = -m.global_transform.basis.z * 175.0
		m.died.connect(world._on_bandit_down)
		if i == 1 and is_instance_valid(_cas_lead):
			m.leader = _cas_lead
			m.slot = Vector3(-110.0, -20.0, 150.0)
			m.global_transform = Transform3D(_cas_lead.global_transform.basis,
				_cas_lead.global_transform * m.slot)
			m.linear_velocity = _cas_lead.linear_velocity
		else:
			_cas_lead = m
		world._reset_interp.call_deferred(m)
	# and one transport on a milk run, which is a target rather than a threat
	var hauler := AIPlane.new()
	hauler.setup(World.AI_TRANSPORTS[randi() % World.AI_TRANSPORTS.size()])
	hauler.role = "transport"
	hauler.team = 1
	hauler.name = "Heavy 1"
	hauler.home = Vector3(0, 0, -12000.0)
	world.add_child(hauler)
	hauler.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(120.0)),
		Vector3(6000.0, Sim.height_at(6000.0, -16000.0) + 5200.0, -16000.0))
	hauler.linear_velocity = -hauler.global_transform.basis.z * 150.0
	hauler.died.connect(world._on_bandit_down)
	world._reset_interp.call_deferred(hauler)
	for p in picks:
		var g := GroundTarget.new()
		g.team = 1
		g.setup(p[0])
		world.add_child(g)
		var pos: Vector3 = p[1]
		g.global_position = Vector3(pos.x, Sim.height_at(pos.x, pos.z), pos.z)
		g.name = "%s site" % p[0]
