class_name Crew
extends RefCounted
## Getting into and out of things: the walk out to an aircraft and the climb
## in, getting out again or ejecting, taking a vehicle, a ship or the carrier,
## riding in another aircraft's hold or at its gun station, and the man on foot
## that every one of those puts back on the ground.
##
## Split out of `world.gd`, whose state it works on through `world`.

var world: World
var _pre_gun_auto := ""
var station_walker: Node = null

func _init(w: World) -> void:
	world = w

## The man on foot put away: he has got into something.
func _put_away_walker() -> void:
	world.on_foot = false
	# what a survivor carries goes into the car with him (`ZombieLand.stow`)
	if is_instance_valid(world.zombie_land) and is_instance_valid(world.walker):
		world.zombie_land.stow(world.walker)
	if is_instance_valid(world.walker):
		world.walker.queue_free()
	world.walker = null
	world.hud.walker = null

# ------------------------------------------------------------- boarding
## The man getting in, while he is (`Boarding`).
var _boarding: Boarding = null
## Where he was as he went to get in, and whether that was inside it.
var _board_at := Vector3.INF
var _board_aboard := false

## In by the way the aircraft has, and into the seat. Any key skips it.
func begin_boarding() -> void:
	var from: Vector3 = _board_at
	var aboard: bool = _board_aboard
	_board_at = Vector3.INF
	_board_aboard = false
	# Nobody climbs into a drone: it is flown from a ground station.
	if world.skip_board or world._auto != "" or bool(world.player.spec.get("unmanned", false)):
		world.player.set_canopy(false, true)
		return
	world.boarding = true
	world.player.seat_empty = true
	# (one that is flying itself goes on doing it until he is in the seat)
	if not aboard:
		world.player.auto = "wait"
		if world.player.has_canopy():
			world.player.set_canopy(true, true)
	world.pilot = Pilot.new()
	world.pilot.build()
	world.player.add_child(world.pilot)
	world.pilot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.board_cam = Camera3D.new()
	world.board_cam.far = 45000.0
	world.board_cam.fov = 48.0
	world.board_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.player.add_child(world.board_cam)
	world.board_cam.current = true
	world.hud.visible = false
	_boarding = Boarding.new(world.player, world.pilot, world.board_cam, from, aboard)
	if not aboard:
		Sim.report("Crew boarding. Press any key to skip.", Sim.Ev.INFO)

func end_boarding() -> void:
	if _boarding != null and _boarding.held and not _boarding.done:
		return                     # a test is stepping it: a key does not skip it
	world.boarding = false
	if _boarding != null:
		_boarding.finish()
		_boarding = null
	if is_instance_valid(world.pilot):
		world.pilot.queue_free()
	if is_instance_valid(world.board_cam):
		world.board_cam.queue_free()
	if is_instance_valid(world.player):
		world.player.seat_empty = false
		if world.player.auto == "wait":
			world.player.auto = world._auto
		world.player.set_canopy(false)
	world.hud.visible = true
	if world.cam:
		world.cam.current = true

func tick_boarding(delta: float) -> void:
	if not is_instance_valid(world.player) or not is_instance_valid(world.pilot) or _boarding == null:
		end_boarding()
		return
	_boarding.tick(delta)
	if _boarding.done:
		end_boarding()

## `thrown` puts the man in the air with that velocity, which is what an
## ejection is. Left at zero he is simply stood on the ground.
func spawn_walker(at: Vector3, thrown := Vector3.ZERO) -> void:
	# A man put on his feet does not fire until the trigger has been let go.
	# The left button and K fire his rifle, and they are the cockpit's fire
	# and cannon too -- and the action menu's EJECT is clicked with the left
	# button -- so whatever was held as he left the aircraft went straight on
	# firing his rifle, for nothing, until it was released: phantom gunfire
	# after ejecting, after a crash, and from the LAUNCH click on the range.
	Sim.block_until_released([&"foot_fire", &"fire", &"gun"])
	world.on_foot = true
	world.walker = Walker.new()
	world.walker.name = "Walker"
	world.add_child(world.walker)
	if thrown == Vector3.ZERO:
		# on the ground, or afloat where there is water over it: put down
		# "on the ground" at sea was on the seabed
		var y: float = maxf(Sim.height_at(at.x, at.z),
			Sim.sea_surface(at.x, at.z) - Walker.SWIM_FEET)
		# and on whatever floor is under the spot: a checkpoint on a ship's
		# deck or up a building is not on the seabed or the street under it
		y = maxf(y, Obstacles.floor_under(at.x, at.z, at.y + 0.3))
		world.walker.global_position = Vector3(at.x, y, at.z)
	else:
		world.walker.global_position = at
		world.walker.vel = thrown
		world.walker.on_floor = false
	world.walker.yaw = deg_to_rad(90.0)
	world.walker.board_requested.connect(board)
	world.walker.seat_requested.connect(take_seat)
	world.walker.died.connect(on_walker_died)
	world.walker.station_requested.connect(take_hold_station)
	world.walker.activate()
	world.hud.walker = world.walker
	world.hud.aircraft = null
	world.veil.aircraft = null
	if world.audio:
		world.audio.aircraft = null

## Hand the aircraft to the orbit autopilot and move the player back to the
## gun sight. Leaving puts them back in the front seat.
func toggle_gunner() -> void:
	if not is_instance_valid(world.player) or not world.player.spec.get("gunship", false):
		return
	world.gunning = not world.gunning
	if world.gunning:
		_pre_gun_auto = world.player.auto
		world.player.auto = "orbit"
		if "orbit_alt" in world.player and world.player is PlayerHeli:
			# a helicopter's is height above the ground, and low
			world.player.orbit_alt = float(world.player.spec.get("orbit_agl", 250.0))
			world.player.orbit_speed = float(world.player.spec.get("orbit_speed", 30.0))
		elif "orbit_alt" in world.player:
			world.player.orbit_alt = maxf(world.player.global_position.y, 1200.0)
			# Slow, the way a gunship works. Kept at the entry speed -- usually
			# a hundred and forty-odd metres a second -- the circle round the
			# mark was so wide that, banked to fly it, the sight line ran along
			# the port wing and the battery, which points below it, could not
			# reach. At a hundred it orbits a mark three kilometres out at
			# twenty degrees of bank with the mark well under the wing, and
			# still has a third over its stall in the turn.
			world.player.orbit_speed = float(world.player.spec.get("orbit_speed", 100.0))
		if not world.pod.active:
			world.pod.toggle()
		world.pod.set_fullscreen(true)
		world.cam.pod_slew = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		Sim.report("gunner station — mouse slews, CTRL+T tracks, 1/2/3 pick a gun",
			Sim.Ev.INFO)
		Sim.report("the aircraft is holding a left orbit; press G again to go forward",
			Sim.Ev.INFO)
	else:
		world.player.auto = _pre_gun_auto
		world.pod.set_fullscreen(false)
		if world.pod.active:
			world.pod.toggle()
		world.cam.pod_slew = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Sim.report("back in the front seat", Sim.Ev.INFO)

## Gunner controls: the aircraft is on autopilot so the stick is free.
func gunner_input(_delta: float) -> void:
	if not world.gunning or not is_instance_valid(world.player):
		return
	if not world.player.alive:
		toggle_gunner()
		return
	_weapon_keys()
	# The page says "L laser" at the gun station as well, and L was only ever
	# read on the pilot's sensor page: once it was on here it stayed on.
	if Input.is_action_just_pressed(&"laser") and not Sim.ui_modal:
		world.pod.toggle_laser()
	if (Input.is_action_pressed(&"gun") or Input.is_action_pressed(&"fire")) \
			and not Sim.ui_modal:
		var aim: Vector3 = world.pod.aim_point()
		if aim != Vector3.INF:
			world.player.battery.fire(world, aim)

## 1 to 8 pick a store, at the gun station and on the sensor page alike.
func _weapon_keys() -> void:
	for i in 8:
		if Input.is_action_just_pressed(StringName("weapon_%d" % (i + 1))) \
				and i < world.player.weapon_types.size() and not Sim.menu_keys:
			world.player.set_weapon(i)
			Sim.report(world.player.weapon_label(world.player.current_weapon()), Sim.Ev.INFO)

## The sensor page doubles as a weapon station: pick a store, shoot at whatever
## the pod is holding. Helicopters and gunships live here.
func sensor_input() -> void:
	# The rest of this reads the aeroplane's stores. A tank commander's sight
	# has none of that -- it lases, and the laid piece is fired from the normal
	# gunnery controls -- so take that path out before touching `player`.
	if not is_instance_valid(world.player) or (world.pod.platform != null and world.pod.platform != world.player):
		if Input.is_action_just_pressed(&"laser"):
			world.pod.toggle_laser()
		return
	_weapon_keys()
	if Input.is_action_just_pressed(&"laser"):
		world.pod.toggle_laser()
	# The gun is held, the stores are not. The whole block was entered on the
	# press of the fire button, so with the chin gun selected and the trigger
	# squeezed on the sensor page an Apache put out one shot and stopped until
	# the button was let go and pulled again.
	var gun_sel: bool = world.player.current_weapon() == "gun" \
		or world.player.is_gunship_weapon(world.player.current_weapon())
	if Input.is_action_just_pressed(&"fire") or Input.is_action_pressed(&"gun") \
			or (gun_sel and Input.is_action_pressed(&"fire")):
		var w: String = world.player.current_weapon()
		var aim: Vector3 = world.pod.aim_point()
		if world.player.is_gunship_weapon(w):
			# The pilot can work the battery off the sensor page when nobody is
			# on it. If somebody *is*, they have it: two people firing the same
			# guns at two different marks is not a division of labour.
			if is_instance_valid(station_walker):
				Sim.report("the gunner has the battery", Sim.Ev.INFO)
			elif aim != Vector3.INF:
				world.player.battery.fire(world, aim)
		elif w == "gun":
			# On the fire button as well as the gun key, and for as long as it
			# is down: see below. Reaching this branch on the press alone gave
			# a chin gun one shot per click.
			world.player.fire_gun(world)
		elif Input.is_action_just_pressed(&"fire"):
			var res: String = world.player.fire()
			if res != "":
				Sim.report(res, Sim.Ev.INFO)

## How fast the seat goes up its rails, m/s.
const RAILS := 30.0

## Leaving the aeroplane. You go with the seat: the pilot is the player from
## here, up clear of the fin, then under canopy, and lands as a man on foot
## rather than as a ragdoll somebody else watches fall.
##
## The aeroplane loses its canopy and the seat (`Aircraft.abandon`) and flies
## on without you. It was blown up, whatever state it was in.
func eject() -> void:
	var jet: Aircraft = world.player
	if not is_instance_valid(jet) or not jet.alive or world.on_foot:
		return
	if world.gunning:
		toggle_gunner()
	Sim.report("EJECT — canopy out", Sim.Ev.BAD)
	var xf: Transform3D = jet.global_transform
	# his feet, sat in it: the seat takes his hips out from where they were
	var at: Vector3 = xf * jet.seat_offset() - Vector3.UP * Pilot.SEAT_HIP * Pilot.STATURE
	# up its rails, and as fast along as the aeroplane was going
	var thrown: Vector3 = jet.linear_velocity + xf.basis.y.lerp(Vector3.UP, 0.6).normalized() * RAILS
	var ahead: Vector3 = -xf.basis.z
	var hips: Vector3 = jet.seat_offset()
	var seat: Node3D = jet.abandon()
	spawn_walker(at, thrown)
	world.walker.yaw = atan2(-ahead.x, -ahead.z)
	world.walker.ride_seat(seat, hips)

## Take command of a ship. The helm is the same stick as a tank's, the mount is
## laid with the mouse, and U puts you back where you came from.
func enter_ship(sh: Ship) -> void:
	if not is_instance_valid(sh) or not sh.alive:
		return
	_put_away_walker()
	world.ship = sh
	# so the map can lay a strategic aiming point, which needs to know which
	# boat is asking whether it has a round to send
	world.map.ship = sh
	# so the weapon camera can ride a round out of her tubes
	if not sh.store_released.is_connected(world._on_store_released):
		sh.store_released.connect(world._on_store_released)
	sh.mount(true)
	if world.net != null and world.net.active:
		world.net.ships.take_conn(sh.fleet_idx, true)
	world.pod.platform = sh
	world.hud.ship = sh
	Sim.report("you have the conn — W/S engine order, A/D helm", Sim.Ev.INFO)
	Sim.report("mouse lays the battery, left click fires, U to hand over", Sim.Ev.INFO)

func leave_ship() -> void:
	if not is_instance_valid(world.ship):
		return
	world.ship.mount(false)
	if world.net != null and world.net.active:
		world.net.ships.take_conn(world.ship.fleet_idx, false)
	world.stow_pod()
	# Over the side, to port, and into the water alongside her. He was put
	# twelve metres over her middle, fell through a deck that is not a floor,
	# and went on down to the seabed and walked about on it.
	# She heaves to for him -- the AI captain took her straight on at
	# whatever speed she was making, and she was out of reach in seconds --
	# and he is put where she will come to rest, so she drifts up alongside.
	var sh: Ship = world.ship
	sh.hove_to = 180.0
	var beam: float = float(Ship.KINDS[sh.kind]["beam"])
	var rest: Vector3 = sh.rest_point()
	var at: Vector3 = rest + sh.global_transform.basis * Vector3(-(beam * 0.5 + 3.0), 0.0, 0.0)
	at.y = Sim.sea_surface(at.x, at.z) + 0.5
	world.hud.ship = null
	world.map.ship = null
	world.ship = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# ...and nothing else after it. `Crew.spawn_walker` makes the man's own camera
	# current, and forcing the chase camera live again immediately afterwards
	# handed the view back to whatever it was still following — the aeroplane
	# parked on the apron. Handing over the conn put you in a jet you were not
	# in and could not fly. Leaving a tank has never done this because it does
	# not touch the camera at all.
	spawn_walker(at)

## Take the conn of the carrier. She is not a `Ship` -- she has no gun, no
## tubes and a deck instead -- so she gets her own pair rather than being bent
## into the ship plumbing that expects a main mount.
##
## The same for any ship that is walked about in (`Vessel`): the amphibious
## ship's conn is taken at her helm the same way, and it is hers that is
## `world.conn` then.
func enter_carrier(v: Vessel = null) -> void:
	if v == null:
		v = world.carrier
	if not is_instance_valid(v) or not v.alive:
		return
	_put_away_walker()
	world.conn = v
	if not v.dismount_requested.is_connected(leave_carrier):
		v.dismount_requested.connect(leave_carrier)
	v.mount(true)
	world.hud.carrier = v
	# The sensor is hers while she is crewed. Left alone it stayed hung off the
	# aeroplane parked on the ramp, and the page that opened from the bridge
	# was that jet's -- its gun, its stores, its weapon select.
	world.pod.platform = v
	Sim.report("you have the conn — W/S engine order, A/D helm", Sim.Ev.INFO)
	Sim.report("mouse looks out from the island, RMB sensor page, U to hand over",
		Sim.Ev.INFO)
	if v is AmphibShip:
		Sim.report("TAB: ballast down to flood the well; %s lowers the stern gate" % Sim.keys.label(&"bay"),
			Sim.Ev.INFO)

## At the carrier's conn. She has no gun and no seat to climb out of, and the
## aeroplane left parked on the ramp is not what is being commanded -- but the
## aeroplane's keys went on reaching it from here: the sensor page opened on a
## jet two hundred kilometres away with its gun and stores, J put you in a
## gunship's gunner station, TAB listed its stores and U climbed out of it.
func at_conn() -> bool:
	return is_instance_valid(world.conn) and world.conn.occupied

## Crewing a hull that is not an aeroplane, a ship or a tank -- a conn, or a
## landing craft: the aeroplane's keys are not for it.
func hull_crewed() -> bool:
	return at_conn() or is_instance_valid(world.landing_craft)

func leave_carrier() -> void:
	var v: Vessel = world.conn
	if not is_instance_valid(v):
		return
	v.mount(false)
	world.conn = null
	world.hud.carrier = null
	world.stow_pod()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# The captain stands back from the helm on his own bridge, where U gives
	# her back to him: put down on the flight deck, the helm was two decks up
	# the island's stairs and nothing anywhere said so -- the conn handed over
	# looked like a conn that could not be had again. The stairs down to the
	# deck are behind him.
	Sim.block_until_released([&"interact"])
	if v.has_spot("helm") and v.has_spot("bridge"):
		var helm: Vector3 = v.spot("helm")
		var back: Vector3 = v.spot("bridge") - helm
		spawn_walker(helm + back.normalized() * 1.0 + v.frame.basis.y * 0.1)
	else:
		spawn_walker(v.spot("deck_island") + Vector3(0.0, 0.3, 0.0))

## Into a landing craft (`LandingCraft`): out of the amphibious ship's well,
## or wherever it has been left. Driven from a camera behind it; U gets out
## onto whatever is beside it, or onto its deck.
func enter_craft(c: LandingCraft) -> void:
	if not is_instance_valid(c) or not c.alive:
		return
	_put_away_walker()
	world.landing_craft = c
	if not c.dismount_requested.is_connected(leave_craft):
		c.dismount_requested.connect(leave_craft)
	c.mount(true)
	Sim.report("%s — W/S throttle, A/D steer, U to get out" % c.display_name(), Sim.Ev.INFO)
	if c.kind == "boat":
		Sim.report("a boat floats off a flooded well: ballast the ship down first", Sim.Ev.INFO)

func leave_craft() -> void:
	var c: LandingCraft = world.landing_craft
	if not is_instance_valid(c):
		return
	c.mount(false)
	world.landing_craft = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sim.block_until_released([&"interact"])
	spawn_walker(c.step_off_point())

func enter_tank(t: Tank) -> void:
	if not is_instance_valid(t) or not t.alive:
		return
	if Sim.debug_weapons:
		print("[mount] %s at %s, %.1f m above ground, mission=%s" % [t.kind,
			str(t.global_position.round()),
			t.global_position.y - Sim.height_at(t.global_position.x, t.global_position.z),
			str(Sim.mission)])
	# knocked out with him in it, outside a street fight (which has its own
	# way back): the choice of what to go back in as
	if not is_instance_valid(world.cqb) and not t.died.is_connected(world.session.on_crew_down):
		t.died.connect(world.session.on_crew_down)
	_put_away_walker()
	world.tank = t
	CarSync.LOOSE.entered(t)
	# in through the door he opened, and it shut behind him (`CarPanels`)
	var cp_in := CarPanels.of(t)
	if cp_in != null:
		cp_in.got_in()
	# so the weapon camera can ride a round off a launcher
	if not t.store_released.is_connected(world._on_store_released):
		t.store_released.connect(world._on_store_released)
	t.mount(true)
	world.hud.tank = t
	world.map.tank = t
	if not t.is_civil():
		Sim.report("in the driver's seat — W/S drive, A/D steer, mouse lays the gun", Sim.Ev.INFO)
	# A light 4x4 has no main gun and no coaxial: it has the thing on the roof.
	if t.is_civil():
		Sim.report("in the driver's seat — W/S drive and brake, A/D steer, %s handbrake, U to get out" % Sim.keys.label(&"brakes"), Sim.Ev.INFO)
	else:
		# (by the keys as they are: these said C for the sight and V for the coaxial
		# long after both had moved)
		var say := PackedStringArray(["SPACE %s" % t.weapon_label().to_lower()])
		if t.has_coax():
			say.append("%s coaxial" % Sim.keys.label(&"gun"))
		say.append("%s sight" % Sim.keys.label(&"camera"))
		if t.smoke.fitted:
			say.append("%s smoke" % Sim.keys.label(&"smoke_screen"))
		if t.radar.reach > 0.0:
			say.append("%s next on the radar" % Sim.keys.label(&"cycle_target"))
		say.append("U to get out")
		Sim.report(", ".join(say), Sim.Ev.INFO)

## Where a man stands who has got out of `t` at `local`, in its own frame: on
## the road, or the deck of a bridge or a ship it is on. INF if something is in
## the way there, or it is over the side: put at the ground's height, a driver
## who got out on a bridge was in the valley under it.
static func room_beside(t: Node3D, local: Vector3) -> Vector3:
	var p: Vector3 = t.global_transform * local
	p.y = maxf(Sim.height_under(p.x, p.y, p.z), Obstacles.floor_under(p.x, p.z, p.y + 0.3))
	if p.y < t.global_position.y - 2.0 or Obstacles.blocks(p, 0.3) >= 0:
		return Vector3.INF
	return p

func leave_tank() -> void:
	if not is_instance_valid(world.tank):
		return
	var out: Vector3 = world.tank.global_transform * Vector3(-3.4, 0.5, 0.0)
	if not world.tank.is_civil():
		# (over the side of a bridge, off the edge of a deck: another side)
		for lp: Vector3 in [Vector3(-3.4, 0.5, 0.0), Vector3(3.4, 0.5, 0.0), Vector3(0.0, 0.5, 5.5)]:
			if room_beside(world.tank, lp) != Vector3.INF:
				out = world.tank.global_transform * lp
				break
	else:
		# out of the driver's door, beside it -- or the other side's, if
		# the car is up against a wall or another car on this one, or behind
		# it with both sides shut in
		var bb: AABB = world.tank.bounds
		var out_sx := 1.0
		out = Vector3.INF
		for sx in [-1.0, 1.0]:
			var x: float = (bb.position.x - 0.55) if sx < 0.0 else (bb.end.x + 0.55)
			out = room_beside(world.tank, Vector3(x, 0.3, -0.3))
			out_sx = sx
			if out != Vector3.INF:
				break
		if out == Vector3.INF:
			out = room_beside(world.tank, Vector3(0.0, 0.3, bb.end.z + 0.55))
		if out == Vector3.INF:
			out = world.tank.global_transform * Vector3(bb.end.x + 0.55, 0.3, -0.3)
		# out through that side's front door, left open behind him
		var cp_out := CarPanels.of(world.tank)
		if cp_out != null:
			cp_out.got_out(out_sx)
	# Off a vehicle riding in a hold: beside it, on the floor of the hold,
	# and aboard -- not out through the side of the fuselage onto nothing.
	var in_hold: Node3D = world.tank.hold
	var hold_owner: Node = world.tank.hold_owner
	if in_hold != null:
		var half: Vector3 = in_hold.get_meta("half", Vector3(2.0, 2.2, 6.0))
		var lp: Vector3 = in_hold.global_transform.affine_inverse() * world.tank.global_position
		var side: float = -1.0 if lp.x >= 0.0 else 1.0
		var lx: float = clampf(lp.x + side * 1.1, -half.x + 0.4, half.x - 0.4)
		out = in_hold.global_transform * Vector3(lx, 0.05, minf(lp.z, half.z - 0.5))
	world.tank.mount(false)
	world.tank.in_throttle = 0.0
	world.tank.in_steer = 0.0
	world.tank.in_brake = true
	world.tank.sight_active = false
	if world.pod and world.pod.platform == world.tank:
		world.stow_pod()
		if world.cam:
			world.cam.pod_slew = false
	world.hud.tank = null
	world.map.tank = null
	CarSync.LOOSE.left(world.tank)
	world.tank = null
	# U is getting out and getting in: the press that got him out is not
	# also the one that puts him straight back in
	Sim.block_until_released([&"interact"])
	spawn_walker(out)
	# back in the street fight as its man, with his kit: the one who got in
	# was put away, and a man nobody had told about the fight was left
	if is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		world.cqb.set_player(world.walker)
		world.cqb.set_away(false)
	if is_instance_valid(world.zombie_land) and is_instance_valid(world.walker):
		world.zombie_land.unstow(world.walker)
	if in_hold != null and is_instance_valid(world.walker):
		world.walker.enter_frame(in_hold, hold_owner)

func on_walker_died(where: Vector3) -> void:
	# ZOMBIE SURVIVAL has its own way back: somewhere else, with a car
	if is_instance_valid(world.zombie_land):
		ServiceRecord.died()
		world.zombie_land.player_died()
		return
	var fight := world.cqb
	# Killed where he stood while he was up on a gunship's guns: his body is
	# left on the street, hidden, and a blast there still finds it. The guns
	# go, and he comes back the way any dead man does. Left alone, the death
	# was ignored (he was not on foot), and when the gunship went off station
	# it handed him the aircraft parked at the start of the match instead of
	# the man -- sitting in a jet on the ground somewhere out of town.
	if is_instance_valid(station_walker) and bool(station_walker.get("dead")):
		var sw: Node = station_walker
		station_walker = null
		if world.gunning:
			toggle_gunner()
		world.walker = sw
		world.on_foot = true
		if is_instance_valid(world.called_gunship):
			world.street_fight._cqb_gunship_done()
		world.hud.walker = sw
		world.hud.aircraft = null
		world.veil.aircraft = null
	if is_instance_valid(fight):
		var by: Variant = world.walker.last_attacker if is_instance_valid(world.walker) else null
		# The one who did it may be gone already (a grenade that blew, a man
		# freed the same frame): a freed object cannot go on as a Node.
		if not is_instance_valid(by):
			by = null
		# In a session the round that did it was fired on the host, and only
		# its name came over with the damage.
		var net_by: String = String(world.walker.get_meta("net_by", "")) \
			if is_instance_valid(world.walker) else ""
		# (nobody, if it was his own doing)
		var by_name := ""
		var by_id := 0
		if is_instance_valid(by) and not fight.streaks.is_his(by):
			by_name = KillFeed.name_of(Killstreaks.whose(by))
		elif net_by != "" and by != world.walker:
			by_name = net_by
			by_id = int(world.walker.get_meta("net_by_id", 0))
		var cause := String(world.walker.last_cause) if is_instance_valid(world.walker) else "explosion"
		Sim.report("you were dropped by %s" % by_name if by_name != "" else KillFeed.own_doing(cause), Sim.Ev.BAD)
		ServiceRecord.died(by_name)
		fight.feed_player(by if by != world.walker else null, cause, net_by if by == null else "")
		fight.player_down()
		if is_instance_valid(world.campaign):
			world.campaign.player_died()
		if world.net != null and world.net.active:
			world.net.report_down(world.net.name_of(world.net.my_id),
				by_name, cause,
				bool(world.walker._last_head) if is_instance_valid(world.walker) else false, by_id)
	else:
		Sim.report("pilot down", Sim.Ev.BAD)
		var who: Variant = world.walker.last_attacker if is_instance_valid(world.walker) else null
		ServiceRecord.died(KillFeed.name_of(who) if is_instance_valid(who) and who != world.walker else "")
		# outside a street fight: choose what to go back in as
		world.session.offer_redeploy()
		return
	await world.get_tree().create_timer(3.5).timeout
	if not world.is_inside_tree():
		return
	if not world.on_foot:
		# Into something since -- a vehicle, an aircraft of his own, the guns
		# again: he stays in it. Anything else in a street fight, and he is
		# put back on the street: the aircraft left parked at the start of
		# the match is never somewhere to come back to.
		var in_own: bool = is_instance_valid(world.tank) or is_instance_valid(station_walker) \
			or (is_instance_valid(world.player) and world.player != world.cqb_parked
				and world.player.is_alive() and bool(world.player.get("active")))
		if in_own or not is_instance_valid(fight):
			return
	if is_instance_valid(world.walker):
		world.walker.queue_free()
	# Back in with the rest of the side, not six paces from where it happened:
	# in a street fight that is six paces from whoever did it.
	if is_instance_valid(fight) and fight == world.cqb:
		if is_instance_valid(world.campaign):
			# back at the last checkpoint, with the fight as it was left
			if not world.campaign.respawns():
				return
			spawn_walker(world.campaign.checkpoint)
			world.walker.yaw = world.campaign.checkpoint_yaw
			fight.set_player(world.walker)
			return
		spawn_walker(fight.spawn_point(0, 0))
		world.walker.yaw = 0.0
		fight.set_player(world.walker)
		world.street_fight.cqb_deploy(false)
		return
	if is_instance_valid(world.cqb) or is_instance_valid(fight):
		return
	spawn_walker(where + Vector3(6.0, 0, 6.0))

## Crew in the back of a gunship can take the gun station without flying it.
func take_hold_station(jet: Node) -> void:
	if not is_instance_valid(jet) or not jet.spec.get("gunship", false):
		return
	if not is_instance_valid(world.walker):
		return
	station_walker = world.walker
	world.walker.visible = false
	world.walker.set_process(false)
	world.walker.set_physics_process(false)
	world.hud.walker = null
	world.on_foot = false
	world.player = jet as Aircraft
	world.hud.aircraft = world.player
	world.veil.aircraft = world.player
	world.pod.platform = world.player
	world.map.aircraft = world.player
	if "pod" in world.player:
		world.player.pod = world.pod
	if world.audio:
		world.audio.aircraft = world.player
	world.gunning = false
	toggle_gunner()

func leave_hold_station() -> void:
	if not is_instance_valid(station_walker):
		return
	if world.gunning:
		toggle_gunner()
	var w := station_walker
	station_walker = null
	w.visible = true
	w.set_process(true)
	w.set_physics_process(true)
	w.activate()
	world.walker = w
	world.hud.walker = w
	world.hud.aircraft = null
	world.veil.aircraft = null
	world.on_foot = true

func board(jet: Node) -> void:
	if is_instance_valid(jet) and jet.has_meta("street_car"):
		take_street_car(jet as MeshInstance3D)
		return
	if jet is Ship:
		enter_ship(jet as Ship)
		return
	if jet is Vessel:
		enter_carrier(jet as Vessel)
		return
	if jet is LandingCraft:
		enter_craft(jet as LandingCraft)
		return
	if jet is Tank:
		enter_tank(jet as Tank)
		return
	if not is_instance_valid(jet) or not (jet is Aircraft):
		return
	if jet.is_in_group("remote"):
		return                     # another player's: its hold, never its seat
	if is_instance_valid(world.walker):
		_board_at = world.walker.global_position
		_board_aboard = world.walker.frame != null and world.walker.frame_owner == jet
	_put_away_walker()
	world.player = jet as Aircraft
	world.player.active = true
	if "unattended" in world.player:
		world.player.set("unattended", false)
	world.parked.erase(world.player)
	world.player.remove_from_group("boardable")
	# into another aeroplane on the line: that is what the others now see
	if world.net != null and world.net.active:
		world.net.set_jet(world.net._kind_of(world.player))
	for j in world.parked:
		if is_instance_valid(j) and j != world.player:
			j.set_canopy(false)
	world.show_player()
	if world.audio:
		world.audio.aircraft = world.player
	if not world.player.died.is_connected(on_player_died):
		world.player.died.connect(on_player_died)
	if not world.player.touched_down.is_connected(world._on_touchdown):
		world.player.touched_down.connect(world._on_touchdown)
	if world.player.spec.is_empty():
		Sim.selected_jet = String(JetSpec.ids()[0])
	begin_boarding()

## Into a car parked in the street: it comes off the street and a driven one
## of the same style and paint is put where it stood, with him at the wheel.
func take_street_car(mi: MeshInstance3D) -> void:
	var t: Tank = free_street_car(mi)
	if t == null:
		return
	# out of the fight on foot while he drives: the man who got in is put away
	if is_instance_valid(world.cqb):
		world.cqb.set_away(true)
	enter_tank(t)

## A car parked in the street off it, and a car of its own -- with doors that
## open (`CarPanels`) -- where it stood, nobody in it yet.
func free_street_car(mi: MeshInstance3D) -> Tank:
	var nm: Array = CarWreck._name_of(mi) if is_instance_valid(mi) else []
	var got: Array = TownSet.take_car(mi)
	if got.is_empty() or not VehicleSpec.KINDS.has(String(got[0])):
		return null
	var t: Tank = stand_car(String(got[0]), got[1], String(got[2]), got[3])
	CarSync.LOOSE.freed(t, nm)
	return t

## A car of `kind` stood at `xf`, nobody in it.
func stand_car(kind: String, paint: Color, faction: String, xf: Transform3D) -> Tank:
	var t := Tank.new()
	t.paint = paint
	t.faction_look = faction
	t.setup(0, kind)
	t.name = "Car"
	world.add_child(t)
	# facing the way it was parked: the street's car and the driven one both
	# have their noses down -z
	var fwd: Vector3 = -xf.basis.z
	var yaw: float = atan2(-fwd.x, -fwd.z)
	t.global_transform = Tank.ground_pose(xf.origin, yaw, t.rest_height())
	t.dismount_requested.connect(leave_tank)
	world._reset_interp.call_deferred(t)
	return t

func on_player_died(w: Node) -> void:
	if not (w as Aircraft).abandoned:
		Sim.report("you were shot down", Sim.Ev.BAD)
		ServiceRecord.died(KillFeed.had_by(w))

## Leave the jet: only with the wheels stopped and the throttle closed.
## From inside the aircraft, at its helm: round into the seat and down, with no
## walk out -- he is already there.
func take_seat(jet: Node) -> void:
	if jet is Starship:
		if jet == world.rocket and (jet as Starship).alive:
			world.missions.enter_rocket()
		return
	if not is_instance_valid(jet) or not (jet is Aircraft) or jet.is_in_group("remote"):
		return
	board(jet)

func try_dismount() -> void:
	if not is_instance_valid(world.player) or world.on_foot or world.boarding:
		return
	# Something with an inside -- a transport, an airliner -- can be got up
	# out of at any time: the autopilot holds it while you walk about.
	var walkable: bool = world.player.has_method("interior") and world.player.interior() != null
	var moving: bool = not world.player.on_ground or world.player.linear_velocity.length() > 1.5
	if not walkable and (moving or world.player.throttle > 0.02):
		if is_instance_valid(world.player):
			world.player.say("stop the jet and close the throttle first")
		return
	world.player.active = false
	if "unattended" in world.player:
		world.player.set("unattended", moving)
	if moving:
		# holding the height it is at, whatever was set before
		world.player.ap_mode = ""
		world.player.set_autopilot("hold")
		world.player.say("up out of the seat — autopilot holding the height")
	else:
		world.player.set_canopy(true)
	world.player.add_to_group("boardable")
	if not moving and not world.parked.has(world.player):
		world.parked.append(world.player)
	var out: Vector3 = world.player.to_global(world.player.ladder_offset() + Vector3(-1.6, 0, 0))
	# Out of the seat of something with an inside to it: up, and standing
	# behind the seat on its flight deck, not out on the apron.
	var inside: Node3D = world.player.interior()
	# U is getting out and getting in. The press that got him out was still
	# latched as "interact", and the man stood beside the aircraft read it on
	# his first step and climbed straight back in: the boarding sequence again,
	# every time.
	Sim.block_until_released([&"interact"])
	spawn_walker(out)
	if inside != null and is_instance_valid(world.walker):
		world.walker.enter_frame(inside, world.player)
		world.walker.position = inside.get_meta("helm") as Vector3
		world.walker.yaw = 0.0
