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
## It sits on its belly, not its tail, and lands that way.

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

## Belly to the ground, nose level: the foot of the landing legs.
func _below() -> float:
	return 4.2

func _upright(up: Vector3) -> bool:
	return _att.y.dot(up) > 0.8

func _held() -> bool:
	return away != ""

func display_name() -> String:
	return "Starship"

# ------------------------------------------------------------------ the model
func _build_hull() -> void:
	var hull := MeshKit.mat(Color(0.80, 0.82, 0.85), 0.35, 0.55)
	var dark := MeshKit.mat(Color(0.14, 0.15, 0.18), 0.5, 0.4)
	_engine_mat = MeshKit.mat(Color(0.35, 0.75, 1.0), 0.2, 0.0, Color(0.6, 1.6, 3.2))
	var glass := MeshKit.mat(Color(0.10, 0.20, 0.30), 0.05, 0.6, Color(0.05, 0.12, 0.2))
	var root := Node3D.new()
	root.name = "Hull"
	# the body: an arrowhead seen from above, thick through the middle
	var st := MeshKit.begin()
	var plan := PackedVector2Array([Vector2(0, -34), Vector2(7, -14), Vector2(19, 14), Vector2(17, 20),
		Vector2(-17, 20), Vector2(-19, 14), Vector2(-7, -14)])
	var flat := PackedVector2Array()
	for q in plan:
		flat.append(Vector2(q.x, q.y))
	# MeshKit.prism extrudes a polygon in (u, v) along w: the plan in x and z,
	# the depth in y
	var th := PackedFloat32Array()
	th.resize(flat.size())
	th.fill(1.6)
	MeshKit.prism(st, flat, Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), th, Vector3(0, 0.4, 0))
	# the spine and the bridge on it
	MeshKit.box(st, Vector3(6.0, 2.2, 34.0), Vector3(0, 2.6, 2.0))
	MeshKit.cone(st, 2.6, 3.0, -16.0, 18.0, Vector3(0, 1.2, 0), 14)
	root.add_child(MeshKit.mi(MeshKit.finish(st, hull), "Body"))
	# the nacelles, out on pylons, and the glow down their length
	var nc := MeshKit.begin()
	var gl := MeshKit.begin()
	for sx in [-1.0, 1.0]:
		MeshKit.cone(nc, 0.9, 2.3, -6.0, 24.0, Vector3(sx * 15.0, 3.6, 0), 12)
		MeshKit.box(nc, Vector3(8.0, 0.8, 6.0), Vector3(sx * 11.5, 2.6, 12.0))
		MeshKit.box(gl, Vector3(0.6, 0.5, 24.0), Vector3(sx * (15.0 + 2.1), 3.6, 10.0))
		MeshKit.box(gl, Vector3(0.6, 0.5, 24.0), Vector3(sx * (15.0 - 2.1), 3.6, 10.0))
		MeshKit.cone(gl, 1.9, 1.9, 23.9, 24.2, Vector3(sx * 15.0, 3.6, 0), 12)
	root.add_child(MeshKit.mi(MeshKit.finish(nc, dark), "Nacelles"))
	root.add_child(MeshKit.mi(MeshKit.finish(gl, _engine_mat), "Glow"))
	# the main engine: a bank of three at the stern
	var en := MeshKit.begin()
	for ex in [-6.0, 0.0, 6.0]:
		MeshKit.cone(en, 2.0, 2.0, 19.9, 20.4, Vector3(ex, 1.0, 0), 12)
	root.add_child(MeshKit.mi(MeshKit.finish(en, _engine_mat), "Engines"))
	# the bridge's windows
	var wn := MeshKit.begin()
	MeshKit.box(wn, Vector3(4.0, 0.7, 2.0), Vector3(0, 3.3, -14.6))
	root.add_child(MeshKit.mi(MeshKit.finish(wn, glass), "Bridge"))
	# landing legs, under the belly
	var lg := MeshKit.begin()
	for at in [Vector3(-9, -2.0, 12), Vector3(9, -2.0, 12), Vector3(0, -2.0, -18)]:
		MeshKit.box(lg, Vector3(0.8, 4.4, 0.8), at)
		MeshKit.box(lg, Vector3(3.0, 0.4, 3.0), at + Vector3(0, -2.2, 0))
	root.add_child(MeshKit.mi(MeshKit.finish(lg, dark), "Legs"))
	add_child(root)
	_segs = [root]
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
	pm.emission_sphere_radius = 160.0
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
	_streaks.position = Vector3(0, 0, -260.0)
	add_child(_streaks)

# --------------------------------------------------------------------- flying
func _controls(delta: float) -> Vector3:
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
	super._physics_process(delta)
	if _charge >= 0.0:
		_charge += delta
		var k: float = clampf(_charge / CHARGE, 0.0, 1.0)
		if cam != null:
			cam.fov = lerpf(_fov0, 115.0, k * k)
		_streaks.emitting = k > 0.2
		_engine_mat.emission_energy_multiplier = 1.0 + k * 6.0
		if _charge >= CHARGE:
			_charge = -1.0
			_arrive(DESTS[dest])
	elif cam != null and cam.fov > _fov0 + 0.1:
		cam.fov = lerpf(cam.fov, _fov0, clampf(delta * 3.0, 0.0, 1.0))
		_engine_mat.emission_energy_multiplier = lerpf(_engine_mat.emission_energy_multiplier, 1.0,
			clampf(delta * 3.0, 0.0, 1.0))
	if _flash != null:
		_flash.color.a = maxf(_flash.color.a - delta * 1.4, 0.0)

## There: a new state, the view put right for it, and the flash of coming out.
func _arrive(where: String) -> void:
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
			var nose_w: Vector3 = side.cross(out_w).normalized()
			_att = Basis.looking_at(Sim.world_to_planet_dir(nose_w), Sim.world_to_planet_dir(out_w))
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
	_place()
	reset_physics_interpolation()
	_flash_in()
	Sim.report("out of warp — %s" % (where.to_lower() if away == "" else "in orbit over " + where.capitalize()),
		Sim.Ev.GOOD)

## In orbit is in orbit: the field off, or it would not be one.
func put_in_orbit(height: float) -> void:
	super.put_in_orbit(height)
	antigrav = false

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
	_flame.position = Vector3(0, 1.0, 20.4)
	if burning:
		_flame.scale = Vector3(1.8, 1.8, (0.6 + throttle * 1.6) * (0.94 + 0.12 * sin(met * 53.0)))
	_flame.rotation = Vector3.ZERO
	_glow.position = Vector3(0, 1.0, 26.0)
	_smoke.emitting = false

func mount(on: bool) -> void:
	super.mount(on)
	if on and cam != null:
		_fov0 = cam.fov
	if not on:
		_leave_away()

# -------------------------------------------------------------------- readout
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
