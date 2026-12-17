class_name Starship
extends LaunchVehicle
## A starship: the rocket's Newton, and three things no rocket has.
##
## It flies in the same sums as `LaunchVehicle` -- the planet's pull and the
## moon's, in doubles, in the planet's frame -- on one engine that never runs
## dry. What it adds:
##
## * a field that holds it up (G): the pull of the planet and the moon cancelled
##   while it is on, so it hovers where it is left, and goes where it is pushed;
## * lift (R) and sink (F), straight up and down through its own deck, and the
##   dampers (X, held), which take its way off against whatever it is nearest;
## * the warp drive. K picks where (`DESTS`), J charges it -- three seconds of
##   the view stretching and the stars streaking past -- and it is there: in a
##   low orbit round the planet or the moon, or out at one of the others
##   (`SolarSystem`), held in orbit over it to look at, and back again the same
##   way.
##
## It sits on its belly, not its tail, and lands that way -- and it has an
## inside (`StarshipDecks`). There is one space from the foot of the cargo ramp
## to the pilot's chair: a man walks up into it, gets into the seat at the front
## of the bridge and flies it looking out of the same windows, and gets up and
## walks about in it while it flies itself. Where the hull is, for a round from
## outside, is `StarshipHull`.

## The one there is, if there is one.
static var live: Starship = null

const DESTS := ["EARTH ORBIT", "MOON ORBIT", "MERCURY", "VENUS", "MARS", "JUPITER", "SATURN",
	"URANUS", "NEPTUNE"]
## The orbits the drive drops it into, metres above the surface.
const HOME_ORBIT := 420_000.0
const MOON_ORBIT := 110_000.0
## Lift and sink, and what the dampers can take off, m/s2.
const LIFT := 14.0
const DAMP := 30.0
const CHARGE := 3.0
## How deep in the planet's pull the drive will not be lit: in the air, it
## would take the air with it.
const WARP_FLOOR := 20_000.0

var antigrav := true
var dest := 1
## Where it is away at (`Sim.away`), or "".
var away := ""
var _charge := -1.0
var _flash: ColorRect = null
var _streaks: GPUParticles3D = null
var _engine_mat: StandardMaterial3D
var _fov0 := 60.0
## Up from the planet being visited, the world's frame.
var _away_up := Vector3.UP

func setup(at: Vector3, _which := "orbital") -> void:
	super.setup(at, "starship")
	has_chute = false
	# on its belly, nose to the east
	var p: Vector3 = Orbit.pos_of(_s)
	var up: Vector3 = p.normalized()
	var east: Vector3 = (Sim.chart_east - up * Sim.chart_east.dot(up)).normalized()
	_att = Basis.looking_at(east, up)
	sas = 1
	# on the pad with its ramp down
	ramp_open = true
	ramp_anim = 1.0
	_cam_dist = 230.0

## Belly to the ground, nose level: the foot of the landing legs. The origin
## is on the cargo deck, so this is how far the ramp comes down.
func _below() -> float:
	return 6.25

func _upright(up: Vector3) -> bool:
	return _att.y.dot(up) > 0.8

func _held() -> bool:
	return away != ""

func display_name() -> String:
	return "Starship"

# ------------------------------------------------------------------ the model
func _build_hull() -> void:
	var paint := MeshKit.panelled(Color(0.74, 0.76, 0.79), 0.42, 0.35, 3.2)
	var parts: Dictionary = StarshipHull.build(paint)
	_engine_mat = parts["engine"]
	_legs = parts["legs"]
	var root: Node3D = parts["root"]
	add_child(root)
	_decks = StarshipDecks.build(paint)
	add_child(_decks)
	_ramp = _decks.get_node("Ramp")
	_segs = [root, _decks]
	# a canopy the base will never open
	_canopy = MeshInstance3D.new()
	_canopy.visible = false
	add_child(_canopy)

func _build_fx() -> void:
	super._build_fx()
	# the engine burns blue, from the stern rather than below
	(_flame.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(0.45, 0.75, 1.0, 0.8)
	_glow.light_color = Color(0.55, 0.8, 1.0)
	# streaks for the warp: points of light rushing past, stretched along it
	_streaks = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	pm.emission_sphere_radius = 220.0
	pm.direction = Vector3(0, 0, 1)
	pm.spread = 0.0
	pm.initial_velocity_min = 900.0
	pm.initial_velocity_max = 1400.0
	pm.gravity = Vector3.ZERO
	_streaks.process_material = pm
	var qm := BoxMesh.new()
	qm.size = Vector3(0.7, 55.0, 0.7)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.albedo_color = Color(0.75, 0.88, 1.0, 1.0)
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	qm.material = sm
	# stood along the way they go: the box is long in y, turned onto z
	pm.particle_flag_align_y = true
	_streaks.draw_pass_1 = qm
	_streaks.amount = 260
	_streaks.lifetime = 0.45
	_streaks.local_coords = true
	_streaks.emitting = false
	_streaks.position = Vector3(0, 0, -380.0)
	add_child(_streaks)
	# two main engines, and one flame in the base
	_flame2 = _flame.duplicate() as MeshInstance3D
	add_child(_flame2)

# --------------------------------------------------------------------- flying
func _controls(delta: float) -> Vector3:
	if Sim.tapped(&"camera"):
		cockpit = not cockpit
	if Sim.tapped(&"bay"):
		toggle_ramp()
	if Sim.tapped(&"gear"):
		antigrav = not antigrav
		Sim.report("gravity field %s" % ("ON — it holds where it is left" if antigrav else "OFF — falling free"),
			Sim.Ev.INFO)
	if Input.is_physical_key_pressed(KEY_K) and not _k_was:
		dest = (dest + 1) % DESTS.size()
		Sim.report("warp to: %s — J to engage" % DESTS[dest], Sim.Ev.INFO)
	_k_was = Input.is_physical_key_pressed(KEY_K)
	if Input.is_physical_key_pressed(KEY_J) and not _j_was:
		engage_warp()
	_j_was = Input.is_physical_key_pressed(KEY_J)
	_lift_in = Sim.strength(&"stovl") - Sim.strength(&"dive")
	_damp_in = Sim.held(&"brakes")
	return super._controls(delta)

var _k_was := false
var _j_was := false
var _lift_in := 0.0
var _damp_in := false

## No stages: SPACE does nothing. And no autopilot: the drive is the long way.
func next_stage() -> void:
	pass

func engage() -> void:
	Sim.report("no autopilot: K picks a destination, J takes you there", Sim.Ev.INFO)

## The field, the lift and the dampers.
func _assist(p: Vector3, up: Vector3, _delta: float) -> Vector3:
	var acc := Vector3.ZERO
	if antigrav and not on_moon:
		# what pulls on it here, and the same the other way
		var o := PackedFloat64Array([0.0, 0.0, 0.0])
		Orbit._acc(p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, o)
		acc -= Vector3(o[0], o[1], o[2])
	var deck: Vector3 = _att.y
	acc += deck * _lift_in * LIFT
	if _damp_in:
		var v: Vector3 = Orbit.vel_of(Orbit.about_moon(_s, Orbit.now)) if by_moon() else Orbit.vel_of(_s)
		acc -= v.normalized() * minf(v.length() * 2.0, DAMP) if v.length() > 0.01 else Vector3.ZERO
	# sat on the ground with the field on, nothing pushes it down into it
	if landed and antigrav and _lift_in <= 0.0:
		acc -= up * maxf(acc.dot(up), 0.0)
	return acc

# ----------------------------------------------------------------- the drive
func engage_warp() -> void:
	if _charge >= 0.0:
		return
	if away == "" and not on_moon and alt() < WARP_FLOOR and not by_moon():
		Sim.report("too deep in the air for the drive: climb above %d km (R lifts)" % int(WARP_FLOOR / 1000.0),
			Sim.Ev.BAD)
		return
	if (DESTS[dest] == "EARTH ORBIT" and away == "" and not by_moon() and alt() > HOME_ORBIT * 0.8
			and alt() < HOME_ORBIT * 1.2) or (DESTS[dest] == away):
		Sim.report("already there", Sim.Ev.INFO)
		return
	_charge = 0.0
	throttle = 0.0
	Sim.report("warp drive charging — %s" % DESTS[dest], Sim.Ev.GOOD)

func _physics_process(delta: float) -> void:
	xf_was = global_transform
	var w: Walker = _crew()
	aboard = w != null
	if followed():
		_follow(delta)
	else:
		super._physics_process(delta)
	_share_away()
	if not alive:
		return
	_work_ramp(delta)
	_work_legs(delta)
	if _charge >= 0.0:
		_charge += delta
		var k: float = clampf(_charge / CHARGE, 0.0, 1.0)
		if cam != null:
			cam.fov = lerpf(_fov0, 115.0, k * k)
		_streaks.emitting = k > 0.2
		_engine_mat.emission_energy_multiplier = 1.0 + k * 6.0
		if _charge >= CHARGE:
			_charge = -1.0
			# flown by somebody else, it is there when he says it is
			if not followed():
				_arrive(DESTS[dest])
	elif cam != null and cam.fov > _fov0 + 0.1:
		cam.fov = lerpf(cam.fov, _fov0, clampf(delta * 3.0, 0.0, 1.0))
		_engine_mat.emission_energy_multiplier = lerpf(_engine_mat.emission_energy_multiplier, 1.0,
			clampf(delta * 3.0, 0.0, 1.0))
	if _flash != null:
		_flash.color.a = maxf(_flash.color.a - delta * 1.4, 0.0)

## There: a new state, the view put right for it, and the flash of coming out.
func _arrive(where: String) -> void:
	_jumps += 1
	_streaks.emitting = false
	landed = false
	on_moon = false
	Orbit.sync()
	match where:
		"EARTH ORBIT":
			_leave_away()
			var p: Vector3 = Orbit.pos_of(_s)
			var dir: Vector3 = p.normalized() if p.length() > 1.0 else Vector3.UP
			# from the moon's neighbourhood, the near side of the planet to it
			if by_moon() or p.length() > 3.0 * (Sim.PLANET_R + HOME_ORBIT):
				dir = Vector3(Orbit.mx, Orbit.my, Orbit.mz).normalized()
			_circular(dir, Sim.PLANET_R + HOME_ORBIT, Orbit.GM, PackedFloat64Array([0, 0, 0, 0, 0, 0]))
		"MOON ORBIT":
			_leave_away()
			var m: PackedFloat64Array = Orbit.moon_state(Orbit.now)
			# over the side of it the sun is on, leaning to the side that
			# faces home: dark under a new moon it would be nothing at all
			var dir: Vector3 = -Vector3(m[0], m[1], m[2]).normalized()
			var w: World = get_tree().current_scene as World
			if w != null:
				var sun_p: Vector3 = Sim.world_to_planet_dir(w.sun_toward().normalized())
				dir = (sun_p * 0.8 + dir * 0.35).normalized()
			_circular(dir, Orbit.MOON_R + MOON_ORBIT, Orbit.MOON_GM, m)
		_:
			# Out to another planet: held over it, home put away. The state is
			# left in a high orbit round home, where none of home's ground is
			# near the eye, until it comes back.
			_circular(Vector3.UP, Sim.PLANET_R + HOME_ORBIT, Orbit.GM, PackedFloat64Array([0, 0, 0, 0, 0, 0]))
			away = where
			Sim.away = where
			# Over the day side, a little round toward the evening so there
			# is a terminator to give it shape: the deck faces out, the planet
			# is under it.
			var sun_w := Vector3.UP
			var w: World = get_tree().current_scene as World
			if w != null:
				sun_w = w.sun_toward().normalized()
			var side: Vector3 = sun_w.cross(Vector3.FORWARD if absf(sun_w.z) < 0.9 else Vector3.RIGHT).normalized()
			var out_w: Vector3 = (sun_w * 0.72 + side * 0.69).normalized()
			_away_up = out_w
			# The camera turned to have the sun behind it, a little above the
			# ship, and the planet put ahead of it and below: what you see on
			# coming out is its day side, the ship over it.
			var ref: Vector3 = out_w.cross(Vector3.RIGHT)
			if ref.length() < 0.1:
				ref = out_w.cross(Vector3.BACK)
			ref = ref.normalized()
			var side2: Vector3 = out_w.cross(ref).normalized()
			var sun_h: Vector3 = (sun_w - out_w * sun_w.dot(out_w)).normalized()
			_cam_yaw = atan2(sun_h.dot(side2), sun_h.dot(ref))
			_cam_pitch = 0.3
			var flat: Vector3 = ref * cos(_cam_yaw) + side2 * sin(_cam_yaw)
			var look: Vector3 = -(flat * cos(_cam_pitch) + out_w * sin(_cam_pitch))
			# and the nose that way as well: it is what is outside the windows
			# -- down at it, so the planet stands in them rather than under them
			var nose_w: Vector3 = -flat * cos(0.55) - out_w * sin(0.55)
			_att = Basis.looking_at(Sim.world_to_planet_dir(nose_w), Sim.world_to_planet_dir(out_w))
			if w != null and is_instance_valid(w.solar):
				w.solar.visit_down = (look * 0.8 - out_w * 0.6).normalized()
				w.solar.visit_alt = 0.6
				# Saturn from far enough out to have its rings round it, and
				# straight ahead
				if where == "SATURN":
					w.solar.visit_down = (look * 0.96 - out_w * 0.28).normalized()
					w.solar.visit_alt = 3.2
	# into an orbit, so falling free in it: with the field on it would not
	# be one, and would go off along a straight line
	antigrav = false
	if away == "":
		_nose_down()
	_place()
	reset_physics_interpolation()
	_flash_in()
	Sim.report("out of warp — %s" % (where.to_lower() if away == "" else "in orbit over " + where.capitalize()),
		Sim.Ev.GOOD)

## In orbit is in orbit: the field off, or it would not be one.
func put_in_orbit(height: float) -> void:
	super.put_in_orbit(height)
	_jumps += 1
	antigrav = false
	_nose_down()
	ramp_open = false
	ramp_anim = 0.0

## In a low orbit the edge of the planet is twenty degrees under the nose, and
## from the seat there was nothing out of the windows but stars. Tipped down to
## it, so there is somewhere to be over.
const ORBIT_PITCH := 0.30

func _nose_down() -> void:
	_att = _att * Basis(Vector3.RIGHT, -ORBIT_PITCH)

func _cam_up(at: Vector3) -> Vector3:
	return _away_up if away != "" else super._cam_up(at)

func _leave_away() -> void:
	away = ""
	Sim.away = ""

func _flash_in() -> void:
	if _flash == null:
		var cl := CanvasLayer.new()
		cl.layer = 50
		add_child(cl)
		_flash = ColorRect.new()
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(_flash)
	_flash.color = Color(0.85, 0.93, 1.0, 0.9)

## Flame at the stern, not below.
func _dress(burning: bool, h: float) -> void:
	super._dress(burning, h)
	_flame.position = Vector3(-14.0, 3.4, 63.0)
	if burning:
		_flame.scale = Vector3(2.3, 2.3, (1.2 + throttle * 4.0) * (0.94 + 0.12 * sin(met * 53.0)))
	_flame.rotation = Vector3.ZERO
	if _flame2 != null:
		_flame2.visible = _flame.visible
		_flame2.scale = _flame.scale
		_flame2.position = Vector3(14.0, 3.4, 63.0)
	_glow.position = Vector3(0, 3.0, 84.0)
	_smoke.emitting = false

func mount(on: bool) -> void:
	super.mount(on)
	if on and cam != null:
		_look = Vector2.ZERO
		_fov0 = cam.fov
	if not on:
		_let_go()
		_leave_away()
		_ground_shown(true)
		Sim.leave_space_frame()

## Up out of the seat, with the ship left to itself: not `mount(false)`, which
## is the end of it.
func leave_seat() -> void:
	occupied = false
	_let_go()
	aboard = true
	throttle = 0.0
	sas = maxi(sas, 1)
	autopilot = false
	if cam != null:
		cam.fov = _fov0
	if not landed and not antigrav and away == "" and alt() < 120000.0:
		antigrav = true
		Sim.report("the gravity field has it: it stays where it is left", Sim.Ev.INFO)

func _exit_tree() -> void:
	if live == self:
		live = null
		_ground_shown(true)
		Sim.leave_space_frame()

# ---------------------------------------------------------------- the inside
var _decks: Node3D = null
var _ramp: Node3D = null
var _legs: Node3D = null
var _flame2: MeshInstance3D = null
var _legs_up := 0.0
## Somebody up and about in it (`Walker.frame_owner`).
var aboard := false
var ramp_open := false
var ramp_anim := 0.0
## The same names an aircraft with a hold has, for what asks either of them.
var spec: Dictionary = {}
## How far from the origin the foot of the ramp can be: see `Walker._ramp_floor`.
var board_reach := 110.0
## Where it was before this tick moved it (`Tracer._ride`).
var xf_was := Transform3D()
## What something let go of from it goes away with.
var linear_velocity: Vector3:
	get:
		return Vector3.ZERO if Sim.space_frame else vel

func _enter_tree() -> void:
	live = self
	add_to_group("boardable")
	add_to_group("holds")

func crewed() -> bool:
	return occupied or aboard

func has_hold() -> bool:
	return _decks != null

func hold_node() -> Node3D:
	return _decks

## Boarded up its ramp, never with a key from the ground beside it.
func hull_distance(_p: Vector3) -> float:
	return INF

func _crew() -> Walker:
	var w: World = get_tree().current_scene as World
	if w == null or not is_instance_valid(w.walker):
		return null
	var m := w.walker as Walker
	return m if m != null and m.frame_owner == self else null

## Where he is, and the way to wherever he is likely to be going.
func way(p: Vector3) -> String:
	if p.z < -36.0:
		return "the bridge — U at the pilot's seat to fly"
	if p.y > 2.5:
		return "the bridge is up forward, the cargo bay aft and down"
	if p.z < 10.0:
		return "forward and up the stairs to the bridge, aft to the cargo bay"
	return "the ramp is down, aft" if ramp_open else "ramp shut — its switch is on the starboard wall, aft"

## Above this the ramp stays shut: there is nothing out there to breathe.
const RAMP_CEILING := 6000.0

func toggle_ramp() -> void:
	if followed():
		_net().ask_ramp()
		return
	if not ramp_open and (away != "" or on_moon or alt() > RAMP_CEILING):
		Sim.report("the ramp stays shut: there is no air out there", Sim.Ev.BAD)
		return
	ramp_open = not ramp_open
	Sim.report("cargo ramp %s" % ("coming down" if ramp_open else "coming up"), Sim.Ev.INFO)

func _work_ramp(delta: float) -> void:
	if ramp_open and (away != "" or on_moon or alt() > RAMP_CEILING):
		ramp_open = false
		Sim.report("out of the air: the ramp is coming up", Sim.Ev.INFO)
	ramp_anim = move_toward(ramp_anim, 1.0 if ramp_open else 0.0, delta / 4.0)
	_ramp.rotation.x = Walker._ramp_tilt(_decks, ramp_anim)

## The gear, up into the belly once it is clear of the ground.
func _work_legs(delta: float) -> void:
	var up := true
	if landed or on_moon:
		up = false
	elif away == "" and alt() < 12000.0:
		var at: Vector3 = global_position
		up = at.y - _below() - maxf(Sim.height_at(at.x, at.z), Sim.sea_at(at.x, at.z)) > 25.0
	_legs_up = move_toward(_legs_up, 1.0 if up else 0.0, delta / 2.5)
	_legs.position.y = 5.2 * smoothstep(0.0, 1.0, _legs_up)

## Lost with people in it.
func _wreck(hit: float) -> void:
	_wrecked_at = hit
	var w: Walker = _crew()
	super._wreck(hit)
	if w != null:
		w.exit_frame(get_tree().current_scene)
		w.take_hit(1000.0)
	aboard = false

## How far along `a` to `b` (the world's) something first meets the ship: its
## skin from outside, or the inside of a wall when it came in by the ramp. 2 if
## it does not. Asked a quarter of a metre at a time and then closed in on, so
## the hole is in the skin and not beside it.
func skin_hit(a: Vector3, b: Vector3) -> float:
	var inv: Transform3D = global_transform.affine_inverse()
	var la: Vector3 = inv * a
	var lb: Vector3 = inv * b
	if Geometry3D.get_closest_point_to_segment(Vector3.ZERO, la, lb).length_squared() > 110.0 * 110.0:
		return 2.0
	var n: int = clampi(int(ceil(la.distance_to(lb) / 0.25)), 1, 4000)
	for i in n + 1:
		var t: float = float(i) / float(n)
		if not _solid(la.lerp(lb, t)):
			continue
		var lo: float = maxf(t - 1.0 / float(n), 0.0)
		var hi: float = t
		for k in 6:
			var m: float = (lo + hi) * 0.5
			if _solid(la.lerp(lb, m)):
				hi = m
			else:
				lo = m
		return lo
	return 2.0

func _solid(p: Vector3) -> bool:
	if StarshipHull.inside(p):
		return HoldSpace.at(_decks, self, p) != HoldSpace.OPEN
	# the lowered ramp, out behind it
	return p.z > StarshipDecks.STERN and p.z < StarshipDecks.STERN + StarshipDecks.RAMP_LEN and absf(p.x) < StarshipDecks.RAMP_HALF \
		and absf(p.y + (p.z - StarshipDecks.STERN) * tan(Walker._ramp_tilt(_decks, ramp_anim)) + 0.2) < 0.2

# ---------------------------------------------------- flown on another machine
## Where somebody stands who is put aboard (`MissionSetup`), by who he is, and
## where the figure of whoever is flying it sits, for everyone else.
const STAND: Array[Vector3] = [Vector3(-3.0, 5.0, -40.5), Vector3(3.0, 5.0, -40.5), Vector3(-1.2, 5.0, -39.0),
	Vector3(1.2, 5.0, -39.0)]
const SAT := Vector3(0.0, 4.78, -48.5)
## How many things `net_state` is.
const NET_FIELDS := 16
## No word for this long and it is left where it was last heard of.
const NET_LOST_MS := 1000

## Times it has been put somewhere else outright, by the drive or a start in
## orbit: everyone's copy goes there at once rather than being eased.
var _jumps := 0
var _wrecked_at := 0.0
## The last heard of it, and the state carried on from there to now.
var _told: Array = []
var _told_s := PackedFloat64Array()
var _told_ms := 0
var _told_clock := 0.0
## Round the planet being visited: which way is down to it and how high over it,
## the planet's frame (`SolarSystem`).
var _visit_down := Vector3.DOWN
var _visit_alt := 0.6

func _net() -> NetStarship:
	var l := Sim.net as NetLink
	return l.starship if l != null and is_instance_valid(l) and l.active else null

## Whether it is another machine's to fly, and only shown and walked about in
## here: see `NetStarship`.
func followed() -> bool:
	var n := _net()
	return n != null and not n.mine()

func _let_go() -> void:
	var n := _net()
	if n != null:
		n.let_go()

func _solar() -> Node:
	var w: World = get_tree().current_scene as World if is_inside_tree() else null
	return w.solar if w != null and is_instance_valid(w.solar) else null

## Everything another machine needs to have it where it is.
func net_state() -> Array:
	var so := _solar()
	if so != null and away != "" and crewed():
		_visit_down = Sim.world_to_planet_dir(so.visit_down)
		_visit_alt = so.visit_alt
	var fl: int = (1 if antigrav else 0) | (2 if landed else 0) | (4 if on_moon else 0) \
		| (8 if ramp_open else 0) | (16 if alive else 0) | (32 if _lifted else 0)
	return [_s, _att.orthonormalized().get_rotation_quaternion(), fl, throttle, _charge, dest, away, _jumps,
		Sim.space_time, Sim.space_rate if crewed() else 1.0, _moon_off, met, _wrecked_at, _visit_down, _visit_alt,
		Sim.world_to_planet_dir(_away_up)]

## Another machine has it from here: what was last heard, before this one had
## it, is out of date.
func hand_over() -> void:
	_told = []

func net_take(a: Array) -> void:
	var first: bool = _told.is_empty()
	_told = a
	_told_s = (a[0] as PackedFloat64Array).duplicate()
	_told_ms = Time.get_ticks_msec()
	_told_clock = a[8]
	if not alive:
		return
	var fl: int = a[2]
	antigrav = fl & 1 != 0
	landed = fl & 2 != 0
	on_moon = fl & 4 != 0
	ramp_open = fl & 8 != 0
	_lifted = fl & 32 != 0
	throttle = a[3]
	var ch: float = a[4]
	if ch < 0.0 or absf(_charge - ch) > 0.25:
		_charge = ch
	if ch < 0.0:
		_streaks.emitting = false
	dest = clampi(int(a[5]), 0, DESTS.size() - 1)
	_moon_off = a[10]
	met = a[11]
	_visit_down = a[13]
	_visit_alt = a[14]
	_away_up = Sim.planet_to_world_dir(a[15])
	var jumped: bool = int(a[7]) != _jumps or String(a[6]) != away
	_jumps = a[7]
	away = a[6]
	if fl & 16 == 0:
		_s = _told_s.duplicate()
		_wreck(a[12])
		return
	if not jumped:
		return
	_s = _told_s.duplicate()
	_att = Basis(a[1] as Quaternion)
	if crewed():
		Sim.space_time = _told_clock
	Orbit.sync()
	_share_away()
	_place()
	reset_physics_interpolation()
	if crewed() and not first:
		_flash_in()
		Sim.report("out of warp — %s" % ("in orbit" if away == "" else "in orbit over " + away.capitalize()),
			Sim.Ev.GOOD)

## A tick of it on a machine that is not flying it: carried on from the last
## that was heard at the speed it had, and eased onto that. Not flown here from
## the pilot's stick: two copies of the same sums, a packet apart, part company.
func _follow(delta: float) -> void:
	if not alive:
		return
	var snap := false
	if not _told.is_empty():
		var rate: float = maxf(float(_told[9]), 0.0)
		var span: float = delta * rate if Time.get_ticks_msec() - _told_ms < NET_LOST_MS else 0.0
		_told_clock += span
		# The space clock is his as well, for anyone aboard: the moon has to be
		# where his flight says it is.
		if crewed():
			Sim.space_time = _told_clock
			Sim.space_rate = rate
		Orbit.sync()
		if away == "" and not landed and span > 0.0:
			if rate > 1.5 and not on_moon:
				# coasting on time warp: minutes to a packet, round a curve
				var left: float = span
				var steps := 0
				while left > 1e-9 and steps < 600:
					var dt: float = minf(left, Orbit.fair_step(_told_s))
					Orbit.step(_told_s, dt)
					left -= dt
					steps += 1
				Orbit.sync()
			else:
				for i in 3:
					_told_s[i] += _told_s[i + 3] * span
		var off: float = Vector3(_told_s[0] - _s[0], _told_s[1] - _s[1], _told_s[2] - _s[2]).length()
		var k: float = 1.0 - exp(-10.0 * delta)
		if off > maxf(500.0, Orbit.speed(_told_s) * rate * 0.5):
			k = 1.0
			snap = true
		for i in 3:
			_s[i] += (_told_s[i] - _s[i]) * k
			_s[i + 3] = _told_s[i + 3]
		_att = Basis(_att.orthonormalized().get_rotation_quaternion().slerp(_told[1] as Quaternion, k))
	_place()
	if snap:
		reset_physics_interpolation()
	var h: float = 1.0e9 if away != "" else alt()
	_dress(throttle > 0.001 and away == "", h)
	if away == "":
		_heat(h)

## Where the sky is: out at another planet for whoever is in the ship, and home
## for everybody else, who cannot see it from there.
func _share_away() -> void:
	if _net() == null:
		return
	var there: String = away if crewed() and alive else ""
	if Sim.away != there:
		Sim.away = there
	visible = crewed() or away == ""
	var so := _solar()
	if so != null and there != "" and followed():
		so.visit_down = Sim.planet_to_world_dir(_visit_down)
		so.visit_alt = _visit_alt

# --------------------------------------------------------------- where it is
## How big the planet's neighbourhood is drawn for somebody inside, metres
## from its centre to his eye. Small, because the lens has to see both the
## planet's edge and the rifle in his hands, and there is only so far apart
## the two can be (`Planet.FAR_OVER_NEAR`).
const INSIDE_SPAN := 250_000.0
const SPACE_IN := 120_000.0
const SPACE_OUT := 108_000.0

## Above the air the ship stays put and the planet goes round it: see
## `Sim.space_frame`.
func _place() -> void:
	var w: World = get_tree().current_scene as World if is_inside_tree() else null
	var sat: bool = w != null and is_instance_valid(w.sat_view) and w.sat_view.active()
	var out: bool = crewed() and alive and not sat and w != null \
		and (away != "" or alt() > (SPACE_OUT if Sim.space_frame else SPACE_IN))
	if out != Sim.space_frame:
		_ground_shown(not out)
		if not out:
			Sim.leave_space_frame()
		Sim.space_frame = out
		if not out:
			Sim.view_scale = 1.0
	if not out:
		super._place()
		if not _framed:
			return
		_framed = false
		reset_physics_interpolation()
		return
	var r: float = Orbit.radius(_s)
	var k: float = (INSIDE_SPAN if aboard or cockpit else minf(r, Sim.PLANET_R + VIEW_CAP)) / r
	Sim.view_scale = k
	Sim.view_moon = Vector3(Orbit.mx - _s[0], Orbit.my - _s[1], Orbit.mz - _s[2])
	Sim.planet_centre = Sim.SPACE_AT - Sim.planet_to_world_dir(Orbit.pos_of(_s) * k)
	vel = Sim.planet_to_world_dir(Orbit.vel_of(_s))
	var b := Basis(Sim.planet_to_world_dir(_att.x), Sim.planet_to_world_dir(_att.y),
		Sim.planet_to_world_dir(_att.z))
	global_transform = Transform3D(b.orthonormalized(), Sim.SPACE_AT)
	if not _framed:
		_framed = true
		reset_physics_interpolation()

var _framed := false
## What was put away while the ship is out there: it is at its own place in
## the world's numbers, which from the ship's would be a few kilometres off.
var _put_away: Array = []

func _ground_shown(on: bool) -> void:
	if on:
		for n in _put_away:
			if is_instance_valid(n):
				(n as Node3D).visible = true
		_put_away = []
		return
	var w: World = get_tree().current_scene as World
	if w == null:
		return
	var all: Array = w.bases.duplicate()
	for g in ["hittable", "vehicles", "ships", "parked", "zones", "boardable"]:
		all.append_array(get_tree().get_nodes_in_group(g))
	all.append(w.missions.pad)
	all.append(w.player)
	for n in all:
		if is_instance_valid(n) and n is Node3D and n != self and not is_ancestor_of(n) and (n as Node3D).visible:
			(n as Node3D).visible = false
			_put_away.append(n)

# -------------------------------------------------------------- the two views
## From the seat, out of the bridge's windows, or from outside.
var cockpit := true
var _look := Vector2.ZERO

func _unhandled_input(e: InputEvent) -> void:
	if occupied and cockpit and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := Sim.mouse_rel(e as InputEventMouseMotion)
		_look.x = clampf(_look.x - mm.x * 0.0026, -2.6, 2.6)
		_look.y = clampf(_look.y - mm.y * 0.0026, -1.2, 1.2)
		return
	super._unhandled_input(e)

func _process(delta: float) -> void:
	if cam == null or not cam.current:
		return
	if cockpit and alive:
		cam.set_meta(&"near_need", 0.05)
		var xf: Transform3D = get_global_transform_interpolated()
		cam.global_transform = xf * Transform3D(Basis(Vector3.UP, _look.x) * Basis(Vector3.RIGHT, _look.y), StarshipDecks.EYE)
		return
	if cam.has_meta(&"near_need"):
		cam.remove_meta(&"near_need")
	_cam_dist = clampf(_cam_dist, 110.0, 900.0 if Sim.space_frame else 4000.0)
	super._process(delta)

# -------------------------------------------------------------------- readout
func keys_line() -> String:
	return "R/F lift, sink  SHIFT/CTRL engines  X dampers  W/S A/D Q/E attitude  G field  K/J warp  B ramp  P view  M map  U up out of the seat"

func readout() -> PackedStringArray:
	if away != "":
		var o := PackedStringArray()
		o.append("STARSHIP — IN ORBIT OVER %s" % away)
		o.append("a long way from home: the drive (J) is the way back")
		o.append("WARP TO  %s   (K picks, J goes)" % DESTS[dest])
		return o
	var out: PackedStringArray = super.readout()
	if out.size() > 0:
		out[0] = "STARSHIP   T+%s" % _clock(met)
	for i in out.size():
		if out[i].begins_with("THROTTLE"):
			out[i] = "THROTTLE %d%%   DRIVE: NO PROPELLANT TO RUN OUT OF" % int(throttle * 100.0)
	out.append("GRAVITY FIELD %s (G)   LIFT R / SINK F   DAMPERS X" % ("ON" if antigrav else "OFF"))
	var st := "WARP TO  %s   (K picks, J goes)" % DESTS[dest]
	if _charge >= 0.0:
		st = "WARP DRIVE CHARGING  %d%%" % int(_charge / CHARGE * 100.0)
	out.append(st)
	return out
