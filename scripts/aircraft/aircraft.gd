class_name Aircraft
extends RigidBody3D
## Rigid-body flight model shared by the player and the AI. Aerodynamics run in
## _integrate_forces; gear, bays and stores are simulated on top of it.

signal store_released(node)
signal touched_down(info)
signal died(who)

const RHO0 := 1.225
const Q_REF := 38000.0          # dynamic pressure where control power is 100 %

var spec: Dictionary
var pilot_name := "Viper 1"
var team := 0                    # 0 = player side, 1 = hostile

# ---- control inputs (set by _pilot) --------------------------------------
var in_pitch := 0.0
var in_roll := 0.0
## The roll rate the flight controls are working up to: see `_integrate_forces`.
var _rr_want := 0.0
var in_yaw := 0.0
var throttle := 0.0
var wheel_brake := false
var airbrake := false
var flaps := 0.0
var assist := true
## The fly-by-wire's wings-level capture: hands off and near level, it takes
## the bank out by itself. Switched from the TAB menu, for anyone who wants a
## small bank to stay where they left it.
var auto_level := true

# ---- state ---------------------------------------------------------------
## The side guns, if this is a gunship: see `GunshipBattery`.
var battery := GunshipBattery.new(self)
var power := 0.0                 # spooled engine setting 0..1
var fuel := 0.0
var ammo := 0
var health := 100.0
var alive := true
var gear_down := true
var gear_anim := 1.0             # 0 up, 1 down
var flap_anim := 0.0
var bays := {}                   # id -> {open, anim, drag, kind}
var stores := []                 # {bay, idx, weapon, node, gone}
var selected := 0                # index into weapon_types
var weapon_types: Array = []
var _reach_cache: Dictionary = {}
var gun_cd := 0.0
var fire_cd := 0.0
var target: Node3D = null
var lock_time := 0.0
var locked := false
var designated := Vector3.INF    # laser spot from the pod, world space
var designated_node: Node3D = null  # and the thing it is on, when point tracking
var missile_warn := 0.0
## Seconds until the nearest round guiding on this aircraft arrives, kept by
## the audio rig of whichever one is being flown; INF when nothing is.
var missile_tti := INF

# ---- telemetry -----------------------------------------------------------
var aoa := 0.0
var beta := 0.0
var g_load := 1.0
var mach := 0.0
var ias := 0.0
var agl := 0.0
var on_ground := true
var vspeed := 0.0
var stalling := false
var last_touchdown := {}
var _was_airborne := false
var _model := {}
var _stab_l: Node3D
var _stab_r: Node3D
var _ab: Array = []
var _gear_nodes: Array = []
var _flaps: Array = []
var _ailerons: Array = []
var _rudders: Array = []
var _wheels: Array = []
var _canards: Array = []
var _props: Array = []
var _fan_spin := 0.0
var _burners: Array = []
var _rotors: Array = []
var _rotor_spin := 0.0
var _prop_spin := 0.0
var _wheel_spin := 0.0
var _vortex: Array = []
var _shock: MeshInstance3D
static var _shock_mesh: ArrayMesh = null
var _streaks: Puffs
var air_anim := 0.0
var canopy_open := false
var _door_open := 0.0
## The airliner's forward door: opened when the stairs come up to it, shut
## when it moves off, and otherwise as the crew leave it (`toggle_cabin_door`).
var cabin_door_open := false
var _stairs_were := false

func has_cabin_door() -> bool:
	return is_instance_valid(_model.get("cabin_door"))

func toggle_cabin_door() -> void:
	if not has_cabin_door():
		return
	var st: Variant = _model.get("airstairs")
	var parked_up: bool = (st as Node3D).visible if is_instance_valid(st) \
		else on_ground and linear_velocity.length() < 0.6
	if not cabin_door_open and not parked_up:
		say_if("the door stays shut while it is moving")
		return
	cabin_door_open = not cabin_door_open

func say_if(text: String) -> void:
	if has_method("say"):
		call("say", text)
	else:
		Sim.report(text, Sim.Ev.INFO)
var canopy_anim := 0.0
var lost := {}                   # part id -> true once it has been shot off
var wrecked := false
var ghost := false               # replicated remote aircraft: no local physics
var hover_cmd := false           # STOVL: pilot has asked for the jet to swivel
var jetborne := 0.0              # 0 wingborne, 1 hanging on the nozzle
var nozzle_pitch := 0.0          # nozzle deflection, radians, +ve nose up demand
var nozzle_yaw := 0.0
var _nozzle_arm := Vector3.ZERO  # mean nozzle position in body coordinates
var _nozzles: Array = []         # pivots, on vectoring aircraft only
var bounds := AABB()             # local model extents, for hull_distance()
var _pen_lift := 1.0
var g_strain := 0.0              # 0 clear sight, 1 blacked out
var g_red := 0.0                 # negative-g redout, same scale
var g_peak := 0.0                # highest +Gz this sortie
var g_min := 0.0                 # and the lowest
var _pr_i := 0.0                 # fly-by-wire pitch rate integrator
var _rr_i := 0.0                 # and roll
var _pen_roll_bias := 0.0
var _pen_pitch := 1.0
var _pen_yaw := 1.0
var _pen_drag := 0.0
var _pen_roll_auth := 1.0
## What is left of the thrust, with engines gone with a wing.
var _pen_thrust := 1.0
var _wreck_t := 0.0
var _ghost_down := false

## On its own from here: the host said it was shot down, and has nothing more
## to say about it. It falls as it was going, comes apart, and hits the ground.
var _on_its_own := false

func fall_dead() -> void:
	if not alive:
		return
	alive = false
	wrecked = true
	_on_its_own = true
	remove_from_group("hittable")
	wreck_visuals()

## Somebody else's wreck coming down on this screen: the bang and the smoke
## where it hits. The damage it does is its own machine's to deal.
func _ghost_fall(delta: float) -> void:
	_wreck_t += delta
	var stale: bool = Time.get_ticks_msec() - int(get_meta("t_rx", 0)) > 1200
	if _on_its_own:
		var v: Vector3 = _slowed(get_velocity() + Vector3.DOWN * 9.81 * delta, global_position, delta)
		set_meta("net_vel", v)
		last.fall(delta)
		var w: Vector3 = last.spin
		var b: Basis = global_transform.basis.orthonormalized()
		if w.length_squared() > 1e-6:
			b = Basis(w.normalized(), w.length() * delta) * b
		global_transform = Transform3D(b, global_position + v * delta)
		stale = false
	var g: float = maxf(Sim.height_at(global_position.x, global_position.z), Sim.sea_at(global_position.x, global_position.z))
	if global_position.y - g > 6.0 and _wreck_t < 125.0 and not stale:
		return
	_ghost_down = true
	visible = false
	remove_from_group("hittable")
	Effects.explosion(get_tree().current_scene, global_position, 26.0, true, false, 0.0, false)
	Effects.SMOKE.crash(get_tree().current_scene, global_position, _smoke_size(), 200.0)
	if _on_its_own:
		queue_free()

## How big a fire it leaves where it comes down: a drone, a fighter, an airliner.
func _smoke_size() -> float:
	return clampf(pow(mass / 5000.0, 0.45), 0.7, 5.0)

var _life_t := 0.0
var _overspeed_warn := 0.0
var _pending_fire := false
var ramp_open := false
var ramp_anim := 0.0
var hook_down := false
var hook_anim := 0.0
var trapped := false
## Which wire the last trap took, 1 to 4: three is the one aimed for.
var last_trap_wire := 0
var _trap_t := 0.0
## Where the hook was last tick against the landing area of the carrier it
## was over (`Carrier.on_strip`), and the carrier that has it on a wire.
var _prev_hook := Vector3(0.0, 99.0, -1e9)
var _trap_cv: Carrier = null
## On one of a carrier's bow catapults (`hook_catapult`): "" not, "hooked"
## held at the shuttle waiting for full power, "stroke" being thrown down it.
var cat_state := ""
var _cat_cv: Carrier = null
var _cat_i := 0
var _cat_t := 0.0
var _cat_s := 0.0
var _cat_v := 0.0
var _burn := 0.0
var _rcs := 1.0
## Countermeasures. A fighter's dispensers hold rather more than this used to
## allow: a full load is a couple of hundred cartridges a side, and you are
## meant to be able to pump them through a whole engagement rather than
## rationing six salvos. Flares seduce an infra-red seeker; chaff blooms a cloud
## of dipoles that a radar seeker can lock onto instead — before this there was
## nothing at all that worked against a radar round, so a SAM site was simply
## unbeatable once it had fired.
var flares := 240
var chaff := 240
var _flare_t := 0.0
var _flare_cd := 0.0
var _chaff_t := 0.0
var _chaff_cd := 0.0
var debug_forces := false
var _dbg_lift := 0.0
var _dbg_drag := 0.0
var _dbg_gear := Vector3.ZERO
var _dbg_gear_fwd := 0.0
var surf_pitch := 0.0
var surf_roll := 0.0
var surf_yaw := 0.0
# low-pass copies used only for the animation, so a busy control loop does not
# make the surfaces strobe
var _vis_pitch := 0.0
var _vis_roll := 0.0
var _vis_yaw := 0.0

# --------------------------------------------------------------------------
## Turn this aircraft into a kinematic stand-in driven by network state.
func make_ghost() -> void:
	ghost = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	gravity_scale = 0.0
	set_meta("ghost", true)

## The player's own: it carries the stores chosen in the hangar (`Loadout`).
var loaded := false
## Another player's stores, as he announced them (`NetLink`): set on his ghost
## before `setup`.
var loadout: Array = []

## `of` as it comes to a street fight, with nothing nuclear on it. A B-2 came to
## a match about one town with a B83 in the bay, and one release ended it for
## both sides. The same stations carry cluster bombs there instead -- what the
## carpet-bombing B-2 is loaded with -- on every aeroplane, either side's.
static func street_load(of: Dictionary) -> Dictionary:
	var out: Dictionary = of
	for b in (of["bays"] as Array).size():
		var stations: Array = of["bays"][b]["stations"]
		for i in stations.size():
			if bool(WeaponSpec.get_spec(String(stations[i]["weapon"])).get("nuclear", false)):
				if is_same(out, of):
					# its own copy: the table is everybody's
					out = of.duplicate(true)
				out["bays"][b]["stations"][i]["weapon"] = "cbu97"
	return out

func setup(id: String) -> void:
	spec = JetSpec.get_spec(id)
	if loaded:
		spec = Loadout.apply_jet(spec, id)
	elif not loadout.is_empty():
		spec = Loadout.apply_jet(spec, id, loadout)
	if Sim.mission in [&"cqb", &"ground", &"arms", &"campaign"]:
		spec = street_load(spec)
	_model = JetFactory.build(spec)
	add_child(_model["root"])
	(_model["far"] as FarModel).woke = _pose.bind(1.0)
	# rounds treat a hold as a hollow in the airframe: see `Effects.hull_hit`
	if _model.has("hold"):
		add_to_group("holds")
	# A flying wing has no tailplane: it controls in pitch on the elevons along
	# its own trailing edge. Reaching for stabs[0] on one threw before the
	# stores were read, which left the aeroplane with no weapons at all.
	var stabs: Array = _model["stabs"]
	_stab_r = stabs[0] if stabs.size() > 0 else null
	_stab_l = stabs[1] if stabs.size() > 1 else null
	_ab = _model["ab"]
	_nozzles = _model.get("nozzles", [])
	_gear_nodes = _model["gear"]
	_flaps = _model["flaps"]
	_ailerons = _model["ailerons"]
	_rudders = _model["rudders"]
	_wheels = _model["wheels"]
	_canards = _model.get("canards", [])
	_props = _model.get("props", [])
	_burners = _model.get("burners", [])
	_rotors = _model.get("rotors", [])
	_chin = _model.get("chin_gun", {})
	for f in _model.get("crew", []):
		crew.append({"node": f, "alive": true})
	if not crew.is_empty():
		add_to_group("crewed")
	_refresh_crew()
	_build_aero_fx()
	_build_lights()
	if bool(spec.get("awacs", false)):
		add_to_group("awacs")
	if float(spec.get("tanker", 0.0)) > 0.0:
		add_to_group("tankers")
	refuel.setup()

	mass = spec["mass"]
	inertia = spec["inertia"]
	fuel = spec["fuel"]
	# Not every aeroplane has one. A bomber carries no gun at all, and reaching
	# for its rounds threw here — before the stores were read, so it came out
	# of the hangar with an empty weapon list.
	ammo = int((spec.get("gun", {}) as Dictionary).get("rounds", 0))
	can_sleep = false
	continuous_cd = true
	# The project default damping would otherwise be *added* to ours and quietly
	# eat energy; this model supplies all of its own damping aerodynamically.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	gravity_scale = 1.0
	max_contacts_reported = 0
	collision_layer = 0
	collision_mask = 0

	var shape := CollisionShape3D.new()
	var cap := BoxShape3D.new()
	cap.size = Vector3(spec["span"] * 0.6, 2.2, 12.0)
	shape.shape = cap
	add_child(shape)

	for bay in spec["bays"]:
		bays[bay["id"]] = {
			"open": bay["kind"] == "external",
			"anim": 1.0 if bay["kind"] == "external" else 0.0,
			"drag": bay.get("drag", 0.0),
			"kind": bay["kind"],
			"time": maxf(bay.get("open_time", 1.0), 0.01),
		}
		var i := 0
		for stn in bay["stations"]:
			stores.append({
				"bay": bay["id"], "idx": i, "weapon": stn["weapon"],
				"node": _model["stores"][str(bay["id"], "#", i)], "gone": false,
			})
			i += 1
	weapon_types = ["gun"] if spec.has("gun") else []
	for s in stores:
		if not weapon_types.has(s["weapon"]):
			weapon_types.append(s["weapon"])
	selected = 1 if weapon_types.size() > 1 else 0
	if spec.get("gunship", false):
		# a gunship's battery replaces the nose gun in the selection list, and
		# this has to happen after the generic list is built or it is overwritten
		weapon_types = []
		for g in spec["guns"]:
			weapon_types.append(String(g["id"]))
		for st2 in stores:
			if not weapon_types.has(st2["weapon"]):
				weapon_types.append(st2["weapon"])
		selected = 0
	_cache_bounds()
	var nz: Array = spec["shape"]["nozzles"]
	if not nz.is_empty():
		var sum := Vector3.ZERO
		for n in nz:
			sum += n as Vector3
		_nozzle_arm = sum / float(nz.size())
	_refresh_mass()

## Local half extents of the whole model, used to work out how close somebody on
## foot actually is to the machine rather than to the point it is measured from.
func _cache_bounds() -> void:
	bounds = MeshKit.local_bounds(self)

## The marks our own sensor is holding, inside `reach`.
func _own_spots(reach: float) -> Array:
	var out: Array = []
	for sp in get_tree().get_nodes_in_group("laser_spots"):
		if is_instance_valid(sp) and bool(sp.get("on")) and int(sp.get("team")) == team \
				and global_position.distance_to((sp as Node3D).global_position) < reach:
			out.append(sp)
	return out

## Who to fight (for the AI pilots), looked for a few times a second rather than on every tick.
## Every AI pilot walked every contact on the map at 120 Hz -- twice a tick for
## a wingman, which asks once to decide whether to formate and again to fight
## -- to find a nearest that cannot change in a hundredth of a second. What is
## held is let go at once if it dies or goes away.
var _foe_at := {}

func _held(kind: String, scan: Callable) -> Node3D:
	var c: Variant = _foe_at.get(kind)
	if c != null and _life_t < float(c[0]):
		var n: Variant = c[1]
		if n == null:
			return null
		if is_instance_valid(n) and (not n.has_method("is_alive") or n.is_alive()):
			return n
	var got: Node3D = scan.call()
	_foe_at[kind] = [_life_t + 0.25 + randf() * 0.1, got]
	return got

## T: the next target from `cand`. Two orders, deliberately. Which contact to
## take when nothing is held is a question about the here and now, so that one
## is ranked on `cost`. Which contact comes *next* must not be: cost is
## boresight angle plus range, you turn toward whatever you just locked, that
## makes it rank first again, and the next press hands back the same neighbour.
## T walked between two contacts for ever and never reached the third -- which
## is exactly what "it works sometimes" looks like from the cockpit.
## Step the lock along `cand` in order of `cost`: the best first, and each
## press after that the next best. It stepped through them in the order they
## happened to have been made after the first pick, so the second press went
## to anything at all -- often something behind you.
func _next_target(cand: Array, cost: Callable) -> void:
	var order := cand.duplicate()
	var c := {}
	for n in order:
		c[n] = float(cost.call(n))
	order.sort_custom(func(a, b): return float(c[a]) < float(c[b]))
	var i := order.find(target)
	target = order[0] if i < 0 else order[(i + 1) % order.size()]
	lock_time = 0.0

## Which way the pilot is looking: the camera, when it is ours and he has
## turned his head or swung the view round; the nose otherwise.
func view_dir() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and cam.get_parent() != null and not (cam is SatView):
		return -cam.global_transform.basis.z
	return -global_transform.basis.z

## How good a lock something would be: what is inside the cone the pilot is
## looking down comes first, nearest the middle of it first; what is outside
## it only after, however close. Range counts, but less than where he is
## looking -- the radar used to take whatever was nearest the nose.
const LOCK_CONE := deg_to_rad(25.0)
func target_cost(n: Node3D, look: Vector3, reach: float) -> float:
	var rel: Vector3 = n.global_position - global_position
	var ang: float = look.angle_to(rel)
	var off_cone: float = 0.0 if ang <= LOCK_CONE else 2.0 + (ang - LOCK_CONE) * 2.0
	return ang + off_cone + rel.length() / maxf(reach, 1.0) * 0.6

## Distance from a world point to this machine's hull, not to its origin. A
## transport measured from the centre reads as fifteen metres away while you are
## standing under the wing.
func hull_distance(p: Vector3) -> float:
	return MeshKit.box_distance(bounds, global_transform.affine_inverse() * p)

## Kilograms of explosive still on it: what is left on the rails and in the
## bays, the charge about a third of each store's weight.
func explosive_aboard() -> float:
	var kg := 0.0
	for s in stores:
		if not s["gone"]:
			kg += float(WeaponSpec.get_spec(s["weapon"]).get("mass", 0.0)) * 0.35
	return kg

func _refresh_mass() -> void:
	var m: float = spec["mass"] + fuel
	for s in stores:
		if not s["gone"]:
			m += WeaponSpec.get_spec(s["weapon"])["mass"]
	mass = m

## The inside a man walks about in that is reached from the seat: the hold of
## a transport with its flight deck ahead of it, or an airliner's cabin. Null
## for an aircraft with nowhere to walk.
func interior() -> Node3D:
	var c: Variant = _model.get("cabin")
	if is_instance_valid(c):
		return c as Node3D
	var h: Variant = _model.get("hold")
	if is_instance_valid(h) and (h as Node3D).has_meta("helm"):
		return h as Node3D
	return null

## The stair truck at an airliner's door while it stands still on the
## ground: where it is in the world and the cabin at the top of it, or empty.
## The stair truck's tread under world point `p` (NAN off it), for feet.
func stair_tread(p: Vector3) -> float:
	var st: Variant = _model.get("airstairs")
	if not is_instance_valid(st):
		return NAN
	var n := st as Node3D
	return FlightDeck.treads_at(n.get_parent().global_transform, n.get_meta("treads", []), p)

## The stair truck's foot and top in the world, whether it is out yet or not
## (the boarding walk is planned before the first tick puts it there).
func stairs_points() -> Dictionary:
	var st: Variant = _model.get("airstairs")
	if not is_instance_valid(st):
		return {}
	var n := st as Node3D
	var xf: Transform3D = n.get_parent().global_transform
	return {"top": xf * (n.get_meta("top") as Vector3), "foot": xf * (n.get_meta("foot") as Vector3)}

func stairs_info() -> Dictionary:
	var st: Variant = _model.get("airstairs")
	if not is_instance_valid(st) or not (st as Node3D).visible:
		return {}
	var n := st as Node3D
	var xf: Transform3D = n.get_parent().global_transform
	return {"top": xf * (n.get_meta("top") as Vector3), "foot": xf * (n.get_meta("foot") as Vector3),
		"half_w": 0.5, "frame": _model.get("cabin"), "open": cabin_door_open}

## Whether a point in this aircraft's own frame is inside its fuselage: its
## cross-section at that station, not the box round the whole aeroplane.
func in_fuselage(lp: Vector3) -> bool:
	var secs: Array = (spec.get("shape", {}) as Dictionary).get("sections", [])
	if secs.is_empty():
		return bounds.has_point(lp)
	if lp.z < float(secs[0][0]) or lp.z > float(secs[secs.size() - 1][0]):
		return false
	var sec: Array = JetFactory._section_at(secs, lp.z)
	if absf(lp.y - float(sec[3])) > float(sec[2]):
		return false
	return absf(lp.x) <= JetFactory._half_width(sec, lp.y, 0.0)

func has_hold() -> bool:
	return _model.has("hold")

func hold_node() -> Node3D:
	return _model.get("hold")

func toggle_ramp() -> void:
	ramp_open = not ramp_open

func toggle_hook() -> void:
	hook_down = not hook_down

## How far open the STOVL doors are: they open first, as the conversion is
## asked for, and the nozzle comes round behind them as the aeroplane goes
## jetborne (`jetborne`), and they shut again only once it is wingborne.
var stovl_doors := 0.0

func _animate_stovl(delta: float) -> void:
	var sw: Array = _model.get("swivel", [])
	if sw.is_empty():
		return
	var want: float = 1.0 if (hover_cmd or jetborne > 0.01) else 0.0
	stovl_doors = move_toward(stovl_doors, want, delta / 1.6)
	# the doors ahead of the nozzle: it does not turn until they are open
	var turn: float = minf(jetborne, stovl_doors)
	for pv in sw:
		if is_instance_valid(pv):
			(pv as Node3D).rotation.x = deg_to_rad(95.0 / 3.0) * turn
	for d in _model.get("stovl_doors", []):
		var n: Node3D = d[0]
		if is_instance_valid(n):
			n.rotation = (d[1] as Vector3) * stovl_doors
	for wl in _model.get("stovl_wells", []):
		if is_instance_valid(wl):
			(wl as Node3D).visible = stovl_doors > 0.02
	var fan: Node3D = _model.get("lift_fan")
	if fan != null and is_instance_valid(fan):
		fan.rotation.y += delta * 70.0 * jetborne * clampf(power, 0.2, 1.0)

## How far the hook swings down from stowed: the shank trailing at about
## forty degrees below the fuselage, the point on the deck.
const HOOK_DOWN := deg_to_rad(52.0)

## World position of the hook point, where it is now on its arc: what meets
## the arrestor wires.
func hook_tip() -> Vector3:
	var hk := _part("hook")
	if hk == null:
		return global_transform * Vector3(0, -1.0, 6.0)
	var l: float = float(_model.get("hook_len", 2.5))
	var a: float = _hook_swing() * hook_anim
	return global_transform * (hk.position + Vector3(0.0, -l * sin(a) - 0.14, l * cos(a)))

## Where the hook's point is with it all the way down, in the aeroplane's own
## frame: what a carrier approach is flown for (`PlayerJet._land_slope`).
func _hook_local() -> Vector3:
	var hk := _part("hook")
	if hk == null:
		return Vector3(0, -1.0, 6.0)
	var l: float = float(_model.get("hook_len", 2.5))
	var a: float = _hook_swing()
	return hk.position + Vector3(0.0, -l * sin(a) - 0.14, l * cos(a))

var _hook_max := -1.0

## As far as the hook swings: down to the ground under the wheels and no
## further, so on the deck its point rides the deck instead of going through.
func _hook_swing() -> float:
	if _hook_max >= 0.0:
		return _hook_max
	_hook_max = HOOK_DOWN
	var hk := _part("hook")
	if hk == null:
		return _hook_max
	var ground := INF
	for g in spec.get("gear", []):
		ground = minf(ground, float((g["pos"] as Vector3).y) - float(g.get("r", 0.4)))
	if ground < INF:
		var l: float = float(_model.get("hook_len", 2.5))
		var drop: float = hk.position.y - ground - 0.14
		if drop > 0.0 and drop < l:
			_hook_max = minf(HOOK_DOWN, asin(drop / l))
	return _hook_max

func has_canopy() -> bool:
	return _model.has("canopy")

func set_canopy(open: bool, instant := false) -> void:
	if not has_canopy():
		canopy_open = false
		canopy_anim = 0.0
		return
	canopy_open = open
	if instant:
		canopy_anim = 1.0 if open else 0.0
		_animate(0.0)

## The boarding ladder: its foot, its top, and the cockpit sill beside it.
func ladder_line() -> Dictionary:
	return _model["ladder_line"] if _model.has("ladder_line") \
		else {"foot": Vector3(-1.4, -2.0, -4.0), "top": Vector3(-0.8, 0.8, -4.0), "sill": Vector3(-0.7, 0.8, -4.0)}

## The top of the skin at `x` out and `z` along: what is stood on there.
func skin_top(x: float, z: float) -> float:
	return JetFactory.skin_at(spec["shape"], x, z).x

func ladder_offset() -> Vector3:
	return _model.get("ladder_pos", Vector3(-1.6, 0, -4.0))

## Where a seated figure's hips belong, in body coordinates.
func seat_offset() -> Vector3:
	return _model.get("seat", cockpit_offset() + Vector3(0, -0.55, 0.12))

func cockpit_offset() -> Vector3:
	return _model.get("cockpit", Vector3(0, 1.0, -2.0))

# --------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	var _pa := Sim.prof_at()
	_tick_physics(delta)
	Sim.prof_end(&"air.total", _pa)

## Everything the airframe does at the physics rate.
##
## Split out so the whole of it can be timed at once. The step runs at 120 Hz
## against a frame rate around 75, so a millisecond in here is nearer two on the
## frame -- and none of it showed up in the breakdown, which only ever wrapped
## `_process`.
func _tick_physics(delta: float) -> void:
	if ghost:
		# remote aircraft still animate their moving parts, they just do not fly
		refuel.tick(delta)
		_animate_paced(delta)
		_ghost_gun(delta)
		# somebody else's, come down: it smokes on this screen too
		if wrecked and not _ghost_down:
			_ghost_fall(delta)
		return
	if wrecked:
		_wreck_t += delta
		last.fall(delta)
		var g := Sim.height_at(global_position.x, global_position.z)
		# (from ten kilometres it is the best part of a minute)
		if global_position.y - g < 3.0 or _wreck_t > 120.0:
			Effects.explosion(get_tree().current_scene, global_position, 26.0, true, true, -1.0, false)
			# the hole it leaves: its weight at the speed it hit, the bombs
			# and missiles still on it, its fuel (`Craters.wreck`)
			Craters.wreck(global_position, mass, linear_velocity.length(), explosive_aboard(), fuel)
			Effects.SMOKE.crash(get_tree().current_scene, global_position, _smoke_size(), 200.0)
			queue_free()
		return
	if not alive:
		return
	_life_t += delta
	refuel.tick(delta)
	_rest_on_ramp(delta)
	var _pp := Sim.prof_at()
	if crew_dead:
		_limp(delta)
	else:
		_pilot(delta)
	Sim.prof_end(&"air.pilot", _pp)
	var _pn := Sim.prof_at()
	_animate_paced(delta)
	Sim.prof_end(&"air.animate", _pn)
	# a shot held up by the doors goes as soon as they are open
	if _pending_fire and alive:
		var w := current_weapon()
		if w == "gun":
			_pending_fire = false
		else:
			var st := next_store(w)
			if st.is_empty():
				_pending_fire = false
			elif bays[st["bay"]]["anim"] >= 0.96:
				fire()
	_flare_t = maxf(_flare_t - delta, 0.0)
	_flare_cd = maxf(_flare_cd - delta, 0.0)
	_chaff_t = maxf(_chaff_t - delta, 0.0)
	_chaff_cd = maxf(_chaff_cd - delta, 0.0)
	gun_cd = maxf(gun_cd - delta, 0.0)
	battery.tick(delta)
	_gun_snd = maxf(_gun_snd - delta, 0.0)
	# trigger off: stop the buzzsaw rather than leaving it running
	if _gun_snd <= 0.0 and is_instance_valid(_gun_audio) and _gun_audio.playing:
		_gun_audio.stop()
	fire_cd = maxf(fire_cd - delta, 0.0)
	missile_warn = maxf(missile_warn - delta, 0.0)
	var _pl := Sim.prof_at()
	_update_lock(delta)
	Sim.prof_end(&"air.lock", _pl)

## Override in subclasses to drive the stick.
func _pilot(_delta: float) -> void:
	pass

## The moving parts, as often as anybody could see them move.
##
## Every aeroplane in the world set the angle of every door, flap, rudder,
## nozzle, wheel and burner plume it has at 120 Hz -- forty-odd transforms an
## airframe a tick, each one pushed through to the renderer -- including the
## ones twenty kilometres away that are two pixels of a contact box. The one
## being watched still gets every tick; the rest are done every second, fourth
## or eighth, with the time that has passed, so a door takes exactly as long to
## open and a bay is ready to fire at the same moment it always was.
var _anim_dt := 0.0
var _anim_wait := randi() % 8

func _animate_paced(delta: float) -> void:
	_anim_dt += delta
	_anim_wait -= 1
	if _anim_wait > 0:
		return
	_animate(_anim_dt)
	_anim_dt = 0.0
	_anim_wait = 1
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	# as far as it looks, not as far as it is: a long lens brings it closer
	var far: float = eye.global_position.distance_to(global_position) \
		* clampf(float(eye.get_meta(&"look_fov", eye.fov)) / 70.0, 0.05, 1.0)
	if far > 6000.0:
		_anim_wait = 8
	elif far > 2000.0:
		_anim_wait = 4
	elif far > 500.0:
		_anim_wait = 2

func _animate(delta: float) -> void:
	# nobody in the seats of a parked aeroplane, or while its pilot climbs in
	var act: Variant = get("active")
	var manned: bool = not abandoned and not (act is bool and act == false) and get("auto") != "wait"
	# and the right-hand seat: whoever flies it with you stays at the controls
	# while you are up out of yours -- walking the flight deck, or back in the
	# hold with the autopilot holding it
	#
	# Not while he is up and walking about in it, though: the man left in the
	# other seat read as a copy of himself still at the controls. The
	# autopilot flies it; the seats are empty until he sits back down.
	var aboard: bool = manned
	# nor his own seat filled before he has sat down in it (`Boarding`)
	manned = manned and not seat_empty
	if manned != _crew_shown or aboard != _second_shown:
		_crew_shown = manned
		_second_shown = aboard
		_refresh_crew()
	_work_controls(delta)
	ramp_anim = move_toward(ramp_anim, 1.0 if ramp_open else 0.0, delta / 3.0)
	_animate_stovl(delta)
	hook_anim = move_toward(hook_anim, 1.0 if hook_down else 0.0, delta / 1.4)
	canopy_anim = move_toward(canopy_anim, 1.0 if canopy_open else 0.0, delta / 2.6)
	var ladder_n := _part("ladder")
	if ladder_n != null:
		ladder_n.visible = canopy_anim > 0.02
	# the stair truck stands at the door only while it is stopped on the ground
	var stn: Variant = _model.get("airstairs")
	if is_instance_valid(stn):
		var vel: Vector3 = get_meta("net_vel") if (ghost and has_meta("net_vel")) else linear_velocity
		(stn as Node3D).visible = on_ground and vel.length() < 0.6 and gear_anim > 0.9
		# and the door it serves opens out to it, and shuts again
		var stairs_now: bool = (stn as Node3D).visible
		if stairs_now and not _stairs_were:
			cabin_door_open = true
		if not stairs_now:
			cabin_door_open = false
		_stairs_were = stairs_now
	var leaf: Variant = _model.get("cabin_door")
	if is_instance_valid(leaf):
		if not is_instance_valid(stn) and cabin_door_open and linear_velocity.length() > 3.0:
			cabin_door_open = false
		_door_open = move_toward(_door_open, 1.0 if cabin_door_open else 0.0, delta / 1.2)
	var target_gear := 1.0 if gear_down else 0.0
	gear_anim = move_toward(gear_anim, target_gear, delta / float(spec.get("gear_time", 2.4)))
	flap_anim = move_toward(flap_anim, flaps, delta / 1.6)
	air_anim = move_toward(air_anim, 1.0 if airbrake else 0.0, delta / 0.8)
	# nothing hanging open that its far self has shut, unless it is a speck
	var gaping: bool = ramp_anim > 0.02 or canopy_anim > 0.02 or _door_open > 0.02
	for id in bays:
		var b: Dictionary = bays[id]
		if b["kind"] == "external":
			continue
		b["anim"] = move_toward(b["anim"], 1.0 if b["open"] else 0.0, delta / b["time"])
		gaping = gaping or float(b["anim"]) > 0.02
		for s in stores:
			if s["bay"] == id:
				s["node"].visible = not s["gone"] and b["anim"] > 0.04
	var far: FarModel = _model["far"]
	far.below = FarModel.BELOW / 3.0 if gaping else FarModel.BELOW
	if far.on:
		for g: Node3D in _gear_nodes:
			g.visible = gear_anim > 0.01
	else:
		_pose(delta)
	_aim_chin(delta)
	refuel.draw(delta)
	draw_engines(delta)
	_update_aero_fx()

## What the engines turn and burn, for the power they are giving. `turning` is what is left
## of the run of a rotor or a propeller with nothing driving it (`LastFlight`).
func draw_engines(delta: float, turning := 1.0) -> void:
	delta *= turning
	if not _rotors.is_empty():
		_rotor_spin += delta * (6.0 + power * 26.0)
		for r in _rotors:
			var rn: Node3D = r["node"]
			if is_instance_valid(rn):
				# About its OWN shaft. `rotate_y` turns a node about its
				# parent's upright, which is the shaft only for a rotor that
				# stands upright: the tail rotor's hub is laid on its side, so
				# it was being swung round the fin like a weathercock instead
				# of spinning on its axle.
				rn.rotate_object_local(Vector3.UP, delta * float(r["rate"]) * (0.25 + power * 0.85))
			var dsc: MeshInstance3D = r["disc"]
			if is_instance_valid(dsc):
				dsc.visible = power > 0.35
	_prop_spin += delta * (14.0 + power * 42.0)
	for pnode in _props:
		if is_instance_valid(pnode):
			(pnode as Node3D).rotation.z = _prop_spin
	for bn in _burners:
		if is_instance_valid(bn):
			(bn as MeshInstance3D).set_instance_shader_parameter(&"lit", 0.6 + power * 6.5)
	# afterburner plume
	var ab_t: float = clampf((power - 0.78) / 0.22, 0.0, 1.0)
	var core: float = clampf(power * 1.1, 0.0, 1.0)
	for f in _ab:
		var flame := f as MeshInstance3D
		flame.set_instance_shader_parameter(&"heat", 0.25 + 0.75 * ab_t)
		flame.set_instance_shader_parameter(&"flicker", randf_range(-0.10, 0.10) * (0.3 + ab_t))
		var s: float = 0.25 * core + 0.9 * ab_t
		for bl in _burn_lights:
			if is_instance_valid(bl):
				# dim at military power, fierce in reheat
				(bl as OmniLight3D).light_energy = 1.2 * core + 16.0 * ab_t
		var flick := 1.0 + randf_range(-0.08, 0.08) * (1.0 if s > 0.01 else 0.0)
		f.scale = Vector3(maxf(0.05, 0.35 + 0.65 * ab_t), maxf(0.05, 0.35 + 0.65 * ab_t),
			maxf(0.001, s * flick))
		f.visible = s > 0.02

## Every part of the airframe itself that moves, put where it is, `delta` on
## from the last time. Forty-odd transforms, and nothing but a picture: not done
## while it is too far off to be drawn in its parts (`FarModel`), and done at
## once, a whole second on, as it comes near enough to be again.
func _pose(delta: float) -> void:
	# The cans follow the vector. A nose up demand deflects the exhaust upward,
	# which is the opposite way from the force it puts on the airframe, so the
	# pitch sign is negated here.
	for i in _nozzles.size():
		var pv := _nozzles[i] as Node3D
		if not is_instance_valid(pv):
			continue
		if pv.has_meta("flaps"):
			# a flat nozzle's box is part of the body: only the two flaps move, and the
			# plume between them
			for fl: Node3D in pv.get_meta("flaps"):
				fl.rotation.x = -nozzle_pitch
		else:
			pv.rotation = Vector3(-nozzle_pitch, nozzle_yaw, 0.0)
	var ramp_n := _part("ramp")
	if ramp_n != null:
		# from lying along the belly, shut, to tipped down to the ground
		ramp_n.rotation.x = lerpf(-float(ramp_n.get_meta("shut_angle", 0.0)),
			deg_to_rad(22.0), ramp_anim)
	# and the upper door up into the tail, out of the way first
	var door_n := _part("cargo_door")
	if door_n != null:
		if not door_n.has_meta("rest"):
			door_n.set_meta("rest", door_n.position)
		var dk: float = clampf(ramp_anim * 1.6, 0.0, 1.0)
		var lift: float = float(door_n.get_meta("lift", 1.0))
		door_n.position = (door_n.get_meta("rest") as Vector3) + Vector3(0, lift * 0.6 * dk, 0)
		door_n.scale = Vector3(1.0 - 0.18 * dk, 1.0 - 0.6 * dk, 1.0)
	var hook_n := _part("hook")
	if hook_n != null:
		# down is a turn about +x: it takes the shank's aft end (+z) below
		hook_n.rotation.x = _hook_swing() * hook_anim
	var canopy_n := _part("canopy")
	if canopy_n != null:
		if canopy_n.has_meta("sideways"):
			canopy_n.rotation.z = deg_to_rad(-62.0) * canopy_anim
		else:
			canopy_n.rotation.x = deg_to_rad(34.0) * canopy_anim
	var leaf: Variant = _model.get("cabin_door")
	if is_instance_valid(leaf):
		(leaf as Node3D).rotation.y = -PI * 0.5 * smoothstep(0.0, 1.0, _door_open)
	JetFactory.pose_gear(_model, gear_anim)
	for gi in _gear_nodes.size():
		_draw_oleo(_gear_nodes[gi], gi, delta)
	for bay in spec["bays"]:
		var b: Dictionary = bays[bay["id"]]
		if b["kind"] == "external":
			continue
		var ang: float = deg_to_rad(bay["door_angle"])
		for d in _model["doors"].get(bay["id"], []):
			if d.has_meta("axis"):
				# cut from the skin: on its own hinge line
				d.transform.basis = Basis(d.get_meta("axis") as Vector3, float(d.get_meta("ang")) * b["anim"])
			else:
				d.rotation.z = ang * b["anim"] * float(d.get_meta("side"))
	# control surfaces follow the fly-by-wire outputs, not the raw stick, so you
	# can see the jet trimming itself
	var lp: float = clampf(delta * 7.0, 0.0, 1.0)
	_vis_pitch = lerpf(_vis_pitch, surf_pitch, lp)
	_vis_roll = lerpf(_vis_roll, surf_roll, lp)
	_vis_yaw = lerpf(_vis_yaw, surf_yaw, lp)
	var sd := deg_to_rad(17.0)
	for pair in [[_stab_r, 1.0], [_stab_l, -1.0]]:
		var tail: Node3D = pair[0]
		if not is_instance_valid(tail):
			continue
		if tail.has_meta("hinge"):
			# an elevator on a fixed tailplane: both together, for pitch only,
			# about its own hinge line
			tail.transform.basis = Basis(tail.get_meta("hinge") as Vector3,
				deg_to_rad(22.0) * clampf(_vis_pitch, -1.0, 1.0))
		else:
			tail.rotation.x = sd * clampf(_vis_pitch + _vis_roll * 0.45 * float(pair[1]), -1.0, 1.0)
	for cnd in _canards:
		if is_instance_valid(cnd):
			cnd.rotation.x = deg_to_rad(-14.0) * _vis_pitch
	var fd := deg_to_rad(34.0) * flap_anim
	for f in _flaps:
		_deflect(f, fd)
	for a in _ailerons:
		_deflect(a["node"], fd * 0.35 - deg_to_rad(21.0) * _vis_roll * float(a["side"]))
	# split rudders double as the speedbrake: trailing edges swing inboard
	for r in _rudders:
		var side := float(r.get_meta("side", 1.0))
		_deflect(r, deg_to_rad(23.0) * _vis_yaw - side * deg_to_rad(30.0) * air_anim)
	# a big fan is slow to turn over and never quite stops in the wind
	_fan_spin = fposmod(_fan_spin + delta * (2.0 + power * 34.0 if power > 0.01 or not on_ground else 0.0), TAU)
	for fan in _model.get("fans", []):
		if is_instance_valid(fan):
			(fan as Node3D).rotation.z = _fan_spin
	# wheels spin up with ground speed and keep turning after lift-off
	if on_ground and not _wheels.is_empty():
		_wheel_spin += linear_velocity.dot(-global_transform.basis.z) / maxf(float(_wheels[0]["r"]), 0.1) * delta
	var turned := Basis(Vector3(1, 0, 0), _wheel_spin) * Basis(Vector3(0, 0, 1), PI * 0.5)
	for w in _wheels:
		(w["node"] as Node3D).transform.basis = turned

# --------------------------------------------------------------------------
## Wingtip vortices, the transonic vapour cone and low-level speed streaks.
## Navigation lights, the burner glow and a flood lamp.
##
## None of these existed: the aeroplane carried an emissive nozzle that lit
## nothing, and after dark it was an unlit shape with no way to see the ground
## under it. Real lights are always on -- they simply cannot be seen against
## daylight -- so nothing here is switched by the clock except the lamp, which
## is switched by the pilot.
## Time left on the cannon's report. Refreshed on every burst and run down by
## the physics step, so the sound stops shortly after the trigger does.
var _gun_snd := 0.0
var _gun_audio: AudioStreamPlayer3D = null
var _nav: Array = []
## The lamps themselves, so switching the navigation lights off puts out
## something you can see as well as something that lights the skin.
var _nav_bulbs: Array = []
static var _tail_bulb: SphereMesh = null
var _burn_lights: Array = []
var _flood: SpotLight3D = null
var lights_on := false
## Navigation lights. On is the normal state -- they cannot be seen in daylight
## anyway -- but there are nights when being the only lit thing in the valley is
## exactly what you do not want.
var nav_on := true

func _build_lights() -> void:
	var back: float = maxf(float(spec.get("length", 14.0)) * 0.45, 3.0)
	# On the wingtips the model actually has. Half the span from the data table
	# put them outboard of a swept wing and well ahead of it, which is why the
	# F-16's lamps hung in clear air beside the aeroplane.
	var half: float = maxf(float(spec.get("span", 10.0)) * 0.5, 2.0)
	var tips: Array = _model.get("nav_tips",
		[Vector3(-half, 0.0, 0.0), Vector3(half, 0.0, 0.0)])
	# port red, starboard green, tail white: the arrangement every aircraft has
	for e in [[tips[0], Color(1.0, 0.10, 0.08), true],
			[tips[1], Color(0.12, 1.0, 0.22), true],
			[Vector3(0.0, 0.6, back), Color(1.0, 1.0, 0.96), false]]:
		var l := OmniLight3D.new()
		l.position = e[0]
		l.light_color = e[1]
		l.light_energy = 1.6
		l.omni_range = 9.0
		l.shadow_enabled = false
		add_child(l)
		_nav.append(l)
		# The wingtip lamps are part of the airframe already -- the factory puts
		# them on the tip it built -- so only the tail one is wanted here.
		if bool(e[2]):
			continue
		var b := MeshInstance3D.new()
		if _tail_bulb == null:
			_tail_bulb = SphereMesh.new()
			_tail_bulb.radius = 0.13
			_tail_bulb.height = 0.26
			_tail_bulb.radial_segments = 8
			_tail_bulb.rings = 4
			var bm := StandardMaterial3D.new()
			bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bm.albedo_color = e[1]
			bm.emission_enabled = true
			bm.emission = e[1]
			bm.emission_energy_multiplier = 3.0
			_tail_bulb.material = bm
		b.mesh = _tail_bulb
		b.position = e[0]
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		_nav_bulbs.append(b)
	for lm in _model.get("lights", []):
		if is_instance_valid(lm):
			_nav_bulbs.append(lm)
	# One light per nozzle, driven by the burner. An afterburner is the
	# brightest thing for miles and it was casting nothing at all.
	for n in _burners:
		if not is_instance_valid(n):
			continue
		var bl := OmniLight3D.new()
		bl.light_color = Color(1.0, 0.62, 0.30)
		bl.light_energy = 0.0
		bl.omni_range = 26.0
		bl.shadow_enabled = false
		(n as Node3D).add_child(bl)
		_burn_lights.append(bl)
	# The flood lamp: a landing light in the nose, off until it is asked for.
	_flood = SpotLight3D.new()
	_flood.position = Vector3(0.0, -0.5, -back * 0.7)
	_flood.rotation = Vector3(deg_to_rad(-9.0), 0.0, 0.0)
	_flood.light_color = Color(1.0, 0.97, 0.90)
	_flood.light_energy = 0.0
	_flood.spot_range = 420.0
	_flood.spot_angle = 26.0
	_flood.spot_attenuation = 0.8
	_flood.shadow_enabled = false
	add_child(_flood)

# --------------------------------------------------------------------------
## Electronic warfare.
##
## Chaff and flares were the only counters in the game — there was no jamming of
## any kind, so a radar round could be decoyed but never denied a lock in the
## first place. A jammer does the other half: it does not break a round already
## tracking you, it makes you harder to acquire and it degrades a radar seeker
## that is looking at you, at the cost of telling everybody exactly where you
## are while it is running.
var jammer := false

func toggle_jammer() -> void:
	jammer = not jammer
	_ap_say("jammer %s" % ("ON — you are lit up on every RWR for a hundred miles"
		if jammer else "off"))

## How much a radar seeker's tracking of this aircraft is degraded, 0 to 1. Only
## radar: an infrared round is looking at the engines and does not care.
func jam_strength(at: Vector3) -> float:
	if not jammer or not alive:
		return 0.0
	# Burn-through: close enough and the return beats the noise, which is why
	# jamming does not save you from something already on top of you.
	var d: float = global_position.distance_to(at)
	return clampf((d - 1800.0) / 9000.0, 0.0, 0.85)

# --------------------------------------------------------------------------
## Ground servicing: fuel, ammunition, stores and repair.
##
## You could land and you could not do anything about it. A sortie ended when
## the aeroplane was empty, and the only way to get another one was to restart
## the mission — `rearm` and `restock` appear nowhere in this project, and the
## one mention of resupply is a comment on a tank saying its rounds are
## "refilled on resupply", which nothing implemented.
##
## Stopped, on the ground, near somewhere friendly: the crew come out. It takes
## time proportional to what you have used, so coming back empty and shot up is
## a longer turnaround than topping off.
const SERVICE_RADIUS := 260.0     # how near the apron the crew will come out
const SERVICE_FUEL := 120.0       # kg a second
const SERVICE_REPAIR := 6.0       # hull points a second
## What a whole airframe is worth. `health` starts here and nothing recorded a
## maximum, because until now nothing ever put any back.
const FULL_HEALTH := 100.0

var servicing := false
var _svc_said := false

## Somewhere with people and fuel: an airbase apron, or a carrier deck.
func near_service() -> bool:
	# A carrier is in a group; an airbase is not, so it is found by type.
	for n in get_tree().get_nodes_in_group("carrier"):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if ("team" in n) and int(n.team) != team:
			continue
		if global_position.distance_to((n as Node3D).global_position) < SERVICE_RADIUS:
			return true
	for n2 in get_tree().current_scene.get_children():
		var base := n2 as Airbase
		if base == null:
			continue
		# Anywhere on the field: the runway end to end, and the apron and the
		# hangars beside it. It was a circle about the middle of the runway, a
		# kilometre across: a jet that rolled out to the far end of a three
		# kilometre strip was on the airfield and got nothing, and one parked
		# in a field off the side of it got the full service.
		var l: Vector3 = base.global_transform.affine_inverse() * global_position
		if absf(l.z) < Airbase.HALF + 350.0 and l.x > -200.0 and l.x < 500.0 \
				and absf(l.y) < 80.0:
			return true
	return false

func needs_service() -> bool:
	if fuel < float(spec["fuel"]) - 1.0:
		return true
	if health < FULL_HEALTH - 0.5:
		return true
	if ammo < int((spec.get("gun", {}) as Dictionary).get("rounds", 0)):
		return true
	for st in stores:
		if st["gone"]:
			return true
	return false

func update_ground_service(delta: float) -> bool:
	if not alive or not on_ground or linear_velocity.length() > 1.5:
		if servicing:
			servicing = false
			_svc_said = false
		return false
	if not near_service() or not needs_service():
		if servicing:
			servicing = false
			_svc_said = false
			_ap_say("ready — fuel %d kg, %d rounds" % [int(fuel), ammo])
		return false
	if not servicing:
		servicing = true
		_ap_say("ground crew out — rearming and refuelling")
	fuel = minf(fuel + SERVICE_FUEL * delta, float(spec["fuel"]))
	health = minf(health + SERVICE_REPAIR * delta, FULL_HEALTH)
	# Stores and belted ammunition come back a bit at a time too, so a rearm is
	# something you wait for rather than something that happens on touchdown.
	_svc_accum += delta
	if _svc_accum > 2.5:
		_svc_accum = 0.0
		var full: int = int((spec.get("gun", {}) as Dictionary).get("rounds", 0))
		if ammo < full:
			ammo = mini(ammo + maxi(int(full / 6.0), 1), full)
		for st in stores:
			if st["gone"]:
				# the bay update drives the node's visibility off this flag
				# every frame, so putting the round back is the whole job
				st["gone"] = false
				_refresh_mass()
				break
	_refresh_mass()
	return true

var _svc_accum := 0.0

# --------------------------------------------------------------------------
## Aerial refuelling: see `AirRefuel`, which has both ends of it.
var refuel := AirRefuel.new(self)
var refuelling := false

## Called every physics tick by whoever is flying. Returns true while fuel is
## actually going in.
func update_refuel(delta: float) -> bool:
	return refuel.receive(delta)

func display_name() -> String:
	return String(spec.get("name", "aircraft"))

# --------------------------------------------------------------------------
## Autopilot. Two modes and nothing else: hold what you have, or orbit where you
## are. Both exist because there are long stretches of this game — a transit, a
## drone on station over a sector, a bomber waiting for a mark — where flying
## the aeroplane by hand is not the interesting part.
##
## "" is off, "hold" keeps the altitude and wings level, "loiter" keeps the
## altitude and holds a steady turn. `ap_turn` is +1 for a clockwise orbit seen
## from above and -1 for anticlockwise.
var ap_mode := ""
var ap_alt := 0.0
var ap_turn := 1.0
## The orbit is flown to a RADIUS, not to a bank angle. A fixed thirty degrees
## looks reasonable until something fast uses it: radius is V^2/(g*tan(bank)),
## so at 250 m/s that is an eleven kilometre circle, and an F-16 asked to loiter
## swept fifty-two degrees in a minute — a shape you cannot see the middle of.
## Holding a radius instead banks according to speed, which is what "orbit this
## place" actually means.
const AP_RADIUS := 1800.0
const AP_BANK_MIN := deg_to_rad(12.0)
const AP_BANK_MAX := deg_to_rad(50.0)

## Only the aeroplane somebody is sitting in has a voice: `say` is the crewed
## aircraft's, and an unmanned one on station has nobody to tell.
func _ap_say(text: String) -> void:
	if has_method("say"):
		call("say", text)

func autopilot_on() -> bool:
	return ap_mode != ""

## Flown by something other than the hand on the stick: the autopilot, or a
## scripted pilot (`PlayerJet.auto`).
func _autoflown() -> bool:
	if ap_mode != "":
		return true
	var a: Variant = get("auto")
	return a is String and a != ""

## Whether "land" can be asked of this airframe: the player's fixed wing
## aircraft fly the approach (`PlayerJet._fly_autoland`).
func can_autoland() -> bool:
	return has_method("_fly_autoland")

## Whether this airframe lands on a carrier, and the autoland may take it to
## one: on the wires with a hook, or straight down onto the deck from a hover
## (`JetSpec.CARRIER`, `carrier_vertical`).
func carrier_ok() -> bool:
	return String(spec.get("carrier", "")) != ""

## Comes back aboard on its lift fan, not on the wires: the F-35B.
func carrier_vertical() -> bool:
	return String(spec.get("carrier", "")) == "vertical"

## Engage, or change mode. Engaging captures the altitude you are at, which is
## what "hold" means to a pilot: it holds THIS, not some number typed in.
func set_autopilot(mode: String) -> void:
	if mode == ap_mode:
		mode = ""
	ap_mode = mode
	refuel.stop()
	if ap_mode != "":
		ap_alt = global_position.y
	match ap_mode:
		"goto":
			if Sim.objective == Vector3.INF:
				ap_mode = ""
				_ap_say("no objective marked — set one on the map with shift and click")
			else:
				var d: float = global_position.distance_to(Sim.objective)
				_ap_say("autopilot: to the objective, %.1f km" % (d * 0.001))
		"fuel":
			var why := refuel.begin()
			if why != "":
				ap_mode = ""
				_ap_say(why)
			elif refuel.phase == "call":
				_ap_say("autopilot: refuelling — tanker called")
			else:
				_ap_say("autopilot: joining %s" % refuel.tanker.display_name())
		"hold":
			_ap_say("autopilot: holding %d ft" % int(ap_alt * 3.28084))
		"loiter":
			_ap_say("autopilot: orbit %s at %d ft" % [
				"right" if ap_turn > 0.0 else "left", int(ap_alt * 3.28084)])
		"land":
			if not can_autoland():
				ap_mode = ""
				_ap_say("no autoland on this airframe")
			else:
				# AUTO is resolved here and kept, so the field does not change
				# under it as the nearest one changes on the way there
				if Airbase.pick.is_empty():
					var ap := Airbase.approach_for(get_tree(), global_position, carrier_ok())
					if not ap.is_empty():
						Airbase.pick = {"base": ap["base"], "end": ap["end"]}
				if Airbase.pick.is_empty():
					ap_mode = ""
					_ap_say("no runway to land on")
				else:
					_ap_say("autopilot: landing at %s" % Airbase.pick_label(get_tree(), global_position,
						carrier_ok()))
		_:
			_ap_say("autopilot off")

func toggle_orbit_direction() -> void:
	ap_turn = -ap_turn
	if ap_mode == "loiter":
		_ap_say("orbit reversed — turning %s" % (
			"right" if ap_turn > 0.0 else "left"))

## The speed the clean wing stalls at in level flight, at this weight.
func _ap_stall_speed() -> float:
	var cl_top: float = float(spec["cl_alpha"]) * float(spec["cl_max_aoa"])
	return sqrt(2.0 * mass * 9.81 / maxf(1.225 * float(spec["wing_area"]) * maxf(cl_top, 0.4), 1.0))

## The steepest bank the autopilot may hold: what the wing can carry round at
## this speed with a margin to the stall, and no harder than the airframe is
## meant to be flown -- a fighter fifty degrees, an airliner about forty. A
## faster aeroplane then flies a wider circle, instead of falling out of a
## tight one.
func _ap_bank_max() -> float:
	var spare: float = pow(ias / maxf(_ap_stall_speed(), 1.0), 2.0) * 0.62
	var most_g: float = minf(1.0 + (float(spec["g_limit"]) - 1.0) * 0.25, spare)
	return minf(acos(1.0 / maxf(most_g, 1.005)), AP_BANK_MAX)

## Fly it. Sets the same stick and throttle the pilot would, so everything
## downstream — the flight model, the fly-by-wire, the g limiter — is untouched.
func fly_autopilot(_delta: float) -> void:
	if ap_mode == "" or not alive:
		return
	if ap_mode == "fuel":
		refuel.fly(_delta)
		return
	# Height: how far off, turned into a climb rate, turned into a pitch demand.
	# Going straight from altitude error to stick is what makes an autopilot
	# porpoise — it arrives at the height with all its climb rate still on.
	var err: float = ap_alt - global_position.y
	var want_vs: float = clampf(err * 0.20, -35.0, 35.0)
	var vs: float = linear_velocity.y
	var tas: float = maxf(linear_velocity.length(), 55.0)
	# short of speed, it stops climbing before it stops flying
	var slow: float = clampf((ias / maxf(_ap_stall_speed(), 1.0) - 1.15) / 0.20, 0.0, 1.0)
	want_vs = minf(want_vs, lerpf(-6.0, 35.0, slow))
	# Bank: wings level, held over in the orbit, or turned onto a course.
	var bank: float = 0.0
	if ap_mode == "goto" and Sim.objective != Vector3.INF:
		# Fly to the objective the player marked on the map. This is the
		# navigation the game did not have: waypoints existed for road routing
		# and cruise-missile terrain following, never for the pilot.
		var to: Vector3 = Sim.objective - global_position
		var want_hdg: float = atan2(to.x, -to.z)
		var hdg: float = global_rotation.y
		var hdg_err: float = wrapf(-want_hdg - hdg, -PI, PI)
		bank = clampf(hdg_err * 1.4, -_ap_bank_max(), _ap_bank_max())
		# Arriving: hold over it rather than flying past and turning round.
		if Vector2(to.x, to.z).length() < AP_RADIUS * 1.2:
			ap_mode = "loiter"
			_ap_say("overhead the objective — holding")
	elif ap_mode == "loiter":
		var v: float = maxf(linear_velocity.length(), 40.0)
		var most: float = _ap_bank_max()
		bank = clampf(atan((v * v) / (9.81 * AP_RADIUS)), minf(AP_BANK_MIN, most), most) \
			* ap_turn
	# The true roll angle, on its back as well: by the wing's drop alone, past
	# ninety degrees it read as coming level again and was rolled on over.
	var b: Basis = global_transform.basis
	var roll_now: float = atan2(-b.x.y, b.y.y)
	# Asked for as rates, and put to the stick as the fly-by-wire reads it.
	var roll_max: float = maxf(float(spec["max_roll_rate"]), 0.1)
	in_roll = clampf(clampf((bank - roll_now) * 0.9, -minf(0.6, roll_max * 0.35), minf(0.6, roll_max * 0.35)) / roll_max, -0.85, 0.85)
	# The pull is what the turn itself takes, and what is wanted to change the
	# climb on top of that. Without the first an orbit sank until the error in
	# height was big enough to hold the nose up: five hundred metres, in an A320.
	var c: float = cos(roll_now)
	var pull: float = clampf((want_vs - vs) * 1.1, -6.0, 6.0) * c / tas
	if c > 0.25:
		pull += 9.81 / tas * (1.0 - c * c) / c
	var unit: float = minf(float(spec["max_pitch_rate"]),
		9.81 * (float(spec["g_limit"]) if pull > 0.0 else 3.5) / tas)
	in_pitch = clampf(pull / maxf(unit, 0.01), -0.55, 0.8)
	in_yaw = 0.0
	# and enough power to stay up. A turn costs speed, so the orbit needs more
	# than straight and level does.
	var ias_want: float = maxf(float(spec.get("vne", 600.0)) * 0.33, 95.0)
	var hold: float = 0.55 if ap_mode == "hold" else 0.68
	throttle = clampf(hold + (ias_want - ias) * 0.004, 0.15, 1.0)
	airbrake = false

## The pilot taking hold of the stick again. Any real input drops the
## autopilot, which is what every autopilot does and saves having to remember to
## switch it off before manoeuvring.
func autopilot_interrupted(pitch: float, roll: float, yaw: float) -> bool:
	return absf(pitch) > 0.15 or absf(roll) > 0.15 or absf(yaw) > 0.15

## The lamp the pilot switches.
func toggle_lights() -> void:
	lights_on = not lights_on
	if is_instance_valid(_flood):
		_flood.light_energy = 14.0 if lights_on else 0.0
	Sim.report("landing lamp %s" % ("on" if lights_on else "off"), Sim.Ev.INFO)

## Navigation lights out. Both the lamps and the light they cast go, or the
## aeroplane still glows red and green from a mile away with the bulbs dark.
func set_nav_lights(on: bool) -> void:
	nav_on = on
	for l in _nav:
		if is_instance_valid(l):
			(l as Light3D).visible = on
	for b in _nav_bulbs:
		if is_instance_valid(b):
			(b as Node3D).visible = on

func toggle_nav_lights() -> void:
	set_nav_lights(not nav_on)
	Sim.report("nav lights %s" % ("on" if nav_on else "off"), Sim.Ev.INFO)

func _build_aero_fx() -> void:
	for tip in _model.get("tips", []):
		var p := Effects.vortex_particles(Color(1, 1, 1), 3.2, 40)
		p.emitting = false
		p.position = tip
		_model["root"].add_child(p)
		_vortex.append(p)

	# Prandtl-Glauert vapour: only the grazing silhouette should glow, so the
	# cone is shaded by a fresnel term instead of being additively flooded.
	# One cone and one shader for every aeroplane, how thick it is each one's.
	if _shock_mesh == null:
		var st := MeshKit.begin()
		MeshKit.cone(st, 0.35, 3.1, -2.6, 3.4, Vector3.ZERO, 18, false)
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
instance uniform float amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = vec3(0.82, 0.90, 1.0);
	ALPHA = pow(f, 3.0) * amount;
}
"""
		var air := ShaderMaterial.new()
		air.shader = sh
		air.render_priority = Puffs.OVER
		_shock_mesh = MeshKit.finish(st, air)
	_shock = MeshKit.mi(_shock_mesh, "ShockCone")
	_shock.position = Vector3(0, 0, 1.2)
	_shock.visible = false
	_shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model["root"].add_child(_shock)
	(_model["far"] as FarModel).keep[_shock] = true

	_streaks = Puffs.new()
	_streaks.look = &"streak"
	_streaks.tint = Color(0.92, 0.95, 1.0)
	_streaks.size = 2.4
	_streaks.sizes = Vector2.ONE
	_streaks.amount = 90
	_streaks.lifetime = 1.4
	_streaks.box = Vector3(34.0, 16.0, 34.0)
	# hanging in the air, and just enough of a drift to lie along
	_streaks.spread = 0.0
	_streaks.speed = Vector2(0.01, 0.01)
	_streaks.damping = Vector2.ZERO
	add_child(_streaks)

func _update_aero_fx() -> void:
	var q_norm: float = clampf(ias / 150.0, 0.0, 1.0)
	# vapour needs load and moist low air: strong pulls down low, little up high
	var moist: float = clampf(1.0 - global_position.y / 7000.0, 0.05, 1.0)
	var pull: float = clampf((absf(g_load) - 3.0) / 5.0, 0.0, 1.0)
	var alpha_v: float = clampf((rad_to_deg(absf(aoa)) - 9.0) / 14.0, 0.0, 1.0)
	var vortex: float = clampf(maxf(pull, alpha_v * 0.8) * moist * q_norm, 0.0, 1.0)
	for p in _vortex:
		var g: Puffs = p
		g.emitting = vortex > 0.05 and alive
		if not g.emitting:
			continue
		# one line off the tip along the way it has come, and not along the way
		# the nose points: each thread as long as it is to the next, and the
		# less vapour there is the fainter, not the fewer
		var v: float = linear_velocity.length()
		g.size = maxf(3.2, v * g.lifetime / float(g.amount) * 1.3)
		g.direction = g.global_basis.inverse() * (-linear_velocity / maxf(v, 1.0))
		g.tint.a = clampf(vortex, 0.12, 1.0)

	if _shock:
		# a narrow window right around Mach 1, and only in damp low air
		var m := clampf(1.0 - absf(mach - 1.0) / 0.055, 0.0, 1.0)
		var a: float = m * 0.85 * moist
		_shock.visible = a > 0.02 and alive
		if _shock.visible:
			_shock.set_instance_shader_parameter(&"amount", a)
			_shock.scale = Vector3.ONE * lerpf(0.75, 1.1, m)

	if _streaks:
		var fast: float = clampf((linear_velocity.length() - 150.0) / 230.0, 0.0, 1.0)
		var low: float = clampf(1.0 - agl / 1200.0, 0.0, 1.0)
		var amt: float = fast * low
		# (there to be flown through: from across a field they are specks)
		_streaks.emitting = amt > 0.03 and alive and Effects.px(global_position, 2.4) > 3.0
		_streaks.amount_ratio = clampf(amt, 0.03, 1.0)

## Rotate a control surface about its own hinge, preserving the rest frame.
func _deflect(node: Node3D, angle: float) -> void:
	if not is_instance_valid(node):
		return
	var rest: Basis = node.get_meta("rest", Basis())
	node.transform.basis = rest * Basis(Vector3(0, 1, 0), angle)

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if ghost:
		return
	if not alive:
		_tumble(state)
		return
	var _pf := Sim.prof_at()
	refuel.keep_fine(state)
	_forces(state)
	if cat_state != "":
		_catapult(state)
	Sim.prof_end(&"air.forces", _pf)

## A wreck: nothing holds it up, and end over end the whole of it is in the way of the air,
## down to the speed it falls at. It was let go with no air on it at all, and went on for
## miles as fast as it had been flying. Whatever is still burning pushes it whichever way it
## happens to be pointing.
const WRECK_CD := 0.35
func _tumble(state: PhysicsDirectBodyState3D) -> void:
	var v: Vector3 = _slowed(state.linear_velocity, state.transform.origin, state.step)
	if power > 0.0:
		v += _wreck_push(state.transform) * state.step
	state.linear_velocity = v

## What that gives it, in metres a second a second.
func _wreck_push(xf: Transform3D) -> Vector3:
	return -xf.basis.z * thrust_at(power, RHO0 * exp(-maxf(Sim.altitude(xf.origin), 0.0) / 8500.0)) / mass

## What the engines push with, giving `p` of their power in air as thick as `rho`: newtons.
func thrust_at(p: float, rho: float) -> float:
	var t_mil: float = spec["thrust_mil"]
	var thrust: float = t_mil * (p / 0.78) if p <= 0.78 \
		else lerpf(t_mil, float(spec["thrust_ab"]), (p - 0.78) / 0.22)
	return thrust * pow(clampf(rho / RHO0, 0.15, 1.0), 0.65) * _pen_thrust

## `v` after `dt` of that at `at`.
func _slowed(v: Vector3, at: Vector3, dt: float) -> Vector3:
	var rho: float = RHO0 * exp(-maxf(Sim.altitude(at), 0.0) / 8500.0)
	var k: float = 0.5 * rho * float(spec["wing_area"]) * WRECK_CD * last.drag / maxf(mass, 1.0)
	# (worked out exactly for the step, so it cannot overshoot at any speed)
	return v / (1.0 + k * v.length() * dt)

# ---------------------------------------------------------------- catapults

## Whether there is a catapult to be had here: stood still on a carrier's
## deck, an aeroplane rather than a helicopter.
func catapult_here() -> Carrier:
	if not on_ground or has_method("toggle_hover_hold"):
		return null
	var cv: Carrier = Carrier.under(get_tree(), global_position)
	if cv == null or (linear_velocity - cv.velocity()).length() > 4.0:
		return null
	return cv

## Onto the free catapult nearer this aeroplane, the nose wheel on the
## shuttle and the launch bar down. Fired at full power (`_catapult`).
func hook_catapult() -> bool:
	var cv := catapult_here()
	if cv == null:
		return false
	var l: Vector3 = cv.frame.affine_inverse() * global_position
	var best := 0
	var bd := INF
	for i in Carrier.CATS.size():
		var c: Array = Carrier.CATS[i]
		var d := Vector2(l.x - float(c[0]), l.z - float(c[1])).length()
		if d < bd:
			bd = d
			best = i
	_cat_cv = cv
	_cat_i = best
	_cat_t = 0.0
	_cat_s = 0.0
	_cat_v = 0.0
	cat_state = "hooked"
	throttle = 0.0
	wheel_brake = false
	if is_in_group("player"):
		Sim.report("on catapult %d — full power to launch" % (best + 1), Sim.Ev.INFO)
	return true

## Put on catapult `i` of `cv` as a match starts there: what `hook_catapult`
## does, without waiting to be stood on her deck first -- an aeroplane made
## this frame has not touched anything yet (`on_ground` comes with the first
## physics step), and `_catapult` holds it on the shuttle from here.
func seat_on_catapult(cv: Carrier, i: int) -> void:
	var gear_h := 0.0
	for g in spec["gear"]:
		gear_h = maxf(gear_h, absf((g["pos"] as Vector3).y) + float(g["r"]))
	var c: Array = Carrier.CATS[clampi(i, 0, Carrier.CATS.size() - 1)]
	global_transform = Transform3D(cv.frame.basis,
		cv.frame * Vector3(float(c[0]), Carrier.DECK_Y + gear_h + 0.02, float(c[1])))
	linear_velocity = cv.velocity()
	angular_velocity = Vector3.ZERO
	_cat_cv = cv
	_cat_i = clampi(i, 0, Carrier.CATS.size() - 1)
	_cat_t = 0.0
	_cat_s = 0.0
	_cat_v = 0.0
	cat_state = "hooked"
	throttle = 0.0
	wheel_brake = false

func unhook_catapult() -> void:
	if cat_state == "hooked":
		cat_state = ""
		if is_in_group("player"):
			Sim.report("off the catapult", Sim.Ev.INFO)

## Held at the shuttle until the engine is at full power, then thrown the
## length of the track to flying speed in a couple of seconds -- against the
## ship, which is steaming into the wind under it. Worked as the position and
## the velocity each tick, not as a force: the shuttle has the aeroplane, the
## wheels and the wing are along for the ride.
func _catapult(state: PhysicsDirectBodyState3D) -> void:
	var cv := _cat_cv
	if not is_instance_valid(cv) or not alive:
		cat_state = ""
		return
	var c: Array = Carrier.CATS[_cat_i]
	var gear_h := 0.0
	for g in spec["gear"]:
		gear_h = maxf(gear_h, absf((g["pos"] as Vector3).y) + float(g["r"]))
	var z0: float = c[1]
	var length: float = absf(float(c[2]) - z0)
	var ship_v: Vector3 = cv.velocity()
	# off the end at a margin over the speed it flies at, whatever it weighs
	var v_end: float = rotate_speed() * 1.1 + 5.0
	if cat_state == "hooked":
		_cat_t = _cat_t + state.step if throttle >= 0.95 else 0.0
		if _cat_t > 1.5:
			cat_state = "stroke"
			Sfx.play_at(get_tree().current_scene, "thump", global_position, -2.0, 0.6)
			if is_in_group("player"):
				Sim.report("CATAPULT", Sim.Ev.GOOD)
	elif cat_state == "stroke":
		var a: float = v_end * v_end / (2.0 * length)
		_cat_v += a * state.step
		_cat_s += _cat_v * state.step
		if _cat_s >= length:
			cat_state = ""
			state.linear_velocity = ship_v + cv.frame.basis * Vector3(0.0, 0.0, -_cat_v)
			return
	var at := Vector3(float(c[0]), Carrier.DECK_Y + gear_h + 0.02, z0 - _cat_s)
	state.transform = Transform3D(cv.frame.basis, cv.frame * at)
	state.linear_velocity = ship_v + cv.frame.basis * Vector3(0.0, 0.0, -_cat_v)
	state.angular_velocity = Vector3.ZERO

## The flight model itself.
func _forces(state: PhysicsDirectBodyState3D) -> void:
	var xf := state.transform
	var b := xf.basis
	var pos := xf.origin
	var vel := state.linear_velocity
	var av := state.angular_velocity
	var speed := vel.length()
	var fwd := -b.z
	var up := b.y
	var right := b.x

	# the ground, or a bridge's deck if it is under the wheels
	var ground := maxf(Sim.height_at(pos.x, pos.z), Sim.roads.bridge_floor(pos.x, pos.z, pos.y))
	agl = pos.y - ground
	# The engine pulls a rigid body straight down; the planet pulls it toward
	# its centre. Over this world those differ by up to eight tenths of a
	# degree, so the correction is the difference between the two — small, but
	# it is the difference between flying over a sphere and flying over a plate.
	# Applied as an acceleration so it is independent of what the aeroplane
	# weighs.
	state.apply_central_force((Sim.gravity_at(pos) - Vector3.DOWN * 9.81) * mass)
	vspeed = vel.y
	var rho: float = RHO0 * exp(-maxf(Sim.altitude(pos), 0.0) / 8500.0)
	var q := 0.5 * rho * speed * speed
	ias = speed * sqrt(rho / RHO0)
	mach = speed / (340.3 - 0.0039 * clampf(pos.y, 0.0, 11000.0))

	var lv := b.inverse() * vel
	var vf := -lv.z
	if speed > 2.0:
		aoa = atan2(-lv.y, maxf(absf(vf), 1.0))
		beta = atan2(lv.x, maxf(absf(vf), 1.0))
	else:
		aoa = 0.0
		beta = 0.0

	# ---- engine ----------------------------------------------------------
	var spool: float = spec["spool"]
	# Overspeed protection: with the assist in, the engines are pulled back before
	# the airframe is over-stressed, the way a modern jet's limiter behaves. Fly
	# it with the assist off and you can tear the wings off.
	var demand := throttle
	if assist or ap_mode != "":
		var kias_now := ias * 1.94384
		var lim: float = float(spec["vne"])
		if kias_now > lim * 0.94:
			demand = minf(demand, clampf(1.0 - (kias_now - lim * 0.94) / (lim * 0.10),
				0.05, 1.0))
	power = move_toward(power, demand if fuel > 0.0 else 0.0, state.step / spool)
	var t_mil: float = spec["thrust_mil"]
	var t_ab: float = spec["thrust_ab"]
	var thrust: float = thrust_at(power, rho)
	# Now that thrust is a real figure this is a real specific consumption:
	# thrust in newtons times sfc gives kilograms a second.
	const BURN_SCALE := 33800.0
	var burn: float = (t_mil * spec["sfc_mil"] if power <= 0.78 else t_ab * spec["sfc_ab"]) \
		* (power / BURN_SCALE) * state.step
	fuel = maxf(fuel - burn, 0.0)
	_burn += burn
	if _burn > 25.0:
		_burn = 0.0
		_refresh_mass()

	var force := fwd * thrust
	var torque := Vector3.ZERO

	# ---- aerodynamics ----------------------------------------------------
	var ge := 1.0 + 0.32 * clampf(1.0 - agl / maxf(spec["span"] * 0.85, 1.0), 0.0, 1.0)
	var stall_a: float = spec["cl_max_aoa"]
	var cl_lin: float = spec["cl_alpha"] * aoa
	var blend := clampf((absf(aoa) - stall_a) / deg_to_rad(12.0), 0.0, 1.0)
	var cl := lerpf(cl_lin, 1.5 * sin(2.0 * aoa), blend) * ge * _pen_lift
	# how much the high lift devices are worth. A fighter's plain flap is a
	# different thing from an airliner's slats and triple slotted flaps, and
	# giving the transports a fighter's increment is what made them need a
	# fighter's runway.
	cl += flap_anim * float(spec.get("flap_cl", 0.42))
	stalling = blend > 0.25 and speed > 20.0
	var cd: float = spec["cd0"]
	cd += cl * cl / (PI * spec["aspect"] * spec["oswald"])
	cd += 0.024 * gear_anim + 0.030 * flap_anim + (0.07 if airbrake else 0.0)
	cd += (1.0 - health / 100.0) * 0.02 + _pen_drag
	_rcs = spec["stealth"]
	for id in bays:
		var bb: Dictionary = bays[id]
		if bb["kind"] == "internal":
			cd += bb["drag"] * bb["anim"]
			_rcs += 1.4 * bb["anim"]
	# Wave drag: a hump centred just past Mach 1 that falls away again once the
	# shock system is established. Holding it on as a flat penalty pinned every
	# jet at about Mach 1.2 no matter how much thrust it had.
	if mach > 0.80:
		var m := (mach - 1.05) / 0.34
		cd += 0.022 * exp(-m * m)
	# skin friction and heating climb steeply once well supersonic, which is what
	# actually gives an airframe a top speed rather than a hard clamp
	if mach > 1.5:
		cd += 0.034 * pow(mach - 1.5, 2.0)

	# over the never-exceed speed the airframe starts coming apart
	var kias := ias * 1.94384
	if kias > spec["vne"]:
		var over: float = (kias - float(spec["vne"])) / 100.0
		cd += 0.012 * over
		_damage(over * over * 1.2 * state.step, "overspeed")
		_overspeed_warn -= state.step
		if is_in_group("player") and _overspeed_warn <= 0.0:
			_overspeed_warn = 3.0
			Sim.report("OVERSPEED — %d kt over the limit, the airframe is taking it"
				% int(kias - float(spec["vne"])), Sim.Ev.BAD)
	if speed > 1.0:
		var vdir := vel / speed
		var lift_dir := right.cross(vdir).normalized()
		var s_area: float = spec["wing_area"]
		var lift := lift_dir * q * s_area * cl
		var drag := -vdir * q * s_area * cd
		var side := -right * q * s_area * 1.35 * beta
		# a missing wing takes its lift with it, which is what rolls you over
		if absf(_pen_roll_bias) > 0.001:
			torque += fwd * _pen_roll_bias * q * spec["wing_area"] * 0.9
		force += lift + drag + side
		_dbg_lift = lift.length()
		_dbg_drag = drag.length()
	else:
		g_load = 0.0

	# ---- control power ---------------------------------------------------
	# Raw authority is deliberately large (a real stabilator makes megawatt-metres
	# of moment at speed). What keeps it flyable is the fly-by-wire law below,
	# which turns stick position into a *rate* command and closes the loop on
	# measured body rates, with AoA and G protection folded in. Switch the assist
	# off and you get the bare, relaxed-stability airframe.
	var qn := clampf(q / Q_REF, 0.0, 1.35)
	# What the aerodynamic surfaces can do. Vectoring aircraft keep a little of
	# this at low speed for the tails sitting in the jet wash, but most of their
	# low speed authority now comes from the nozzles themselves, below.
	var tvc: float = float(spec.get("tvc", 0.0)) * clampf(power, 0.15, 1.0)
	var auth := maxf(qn, tvc * 0.35)
	var rr := av.dot(fwd)
	var pr := av.dot(right)
	var yr := av.dot(up)
	var p_cmd := in_pitch
	var r_cmd := in_roll
	var y_cmd := in_yaw
	# The autopilot flies through the law whatever the pilot's own switch says:
	# it asks for rates. With the switch off its stick went straight to the
	# elevator, and an airliner porpoised itself into a red-out and a stall.
	var law: bool = assist or ap_mode != ""
	if not law:
		_pr_i = 0.0
		_rr_i = 0.0
	if law:
		var v := maxf(speed, 55.0)
		var rate_cap: float = spec["max_pitch_rate"]
		# rate that corresponds to a true limit-g turn; the g feedback below
		# trims it if the airframe actually exceeds the limit, so this can be
		# generous instead of guessing low
		var g_cap: float = 9.81 * spec["g_limit"] / v
		var want_pr: float = in_pitch * (minf(rate_cap, g_cap) if in_pitch > 0.0 \
			else minf(rate_cap, 9.81 * 3.5 / v))
		var a_lim: float = spec["cl_max_aoa"]
		# Ride up to the limit rather than bouncing off it. A gain of 3 shoved
		# the nose back the instant the wing reached max lift, which is what
		# made the law feel like it was fighting the pilot instead of holding
		# the aeroplane at the edge of what the wing can do.
		if aoa > a_lim:
			want_pr = minf(want_pr, -(aoa - a_lim) * 1.7)
		elif aoa < -a_lim * 0.6:
			want_pr = maxf(want_pr, (-aoa - a_lim * 0.6) * 1.7)
		# below manoeuvre speed the law walls off the nose-high attitude that
		# would otherwise let you hang on the engines and mush
		var ias_kt := ias * 1.94384
		if ias_kt < 220.0:
			var att := asin(clampf(-b.z.y, -1.0, 1.0))
			var lim := deg_to_rad(lerpf(12.0, 55.0, clampf((ias_kt - 95.0) / 125.0, 0.0, 1.0)))
			if att > lim:
				want_pr = minf(want_pr, (lim - att) * 1.6)
		if on_ground and gear_anim > 0.9:
			want_pr = in_pitch * 0.35
		# A proportional-only rate loop settles with a standing error: at 250 m/s
		# it wanted 0.36 rad/s, held 0.28, and left the stabilator at a quarter
		# deflection while the pilot had the stick on the back stop. The integral
		# term is what actually closes the loop, so full aft stick delivers the
		# commanded rate instead of two thirds of it.
		var p_err := want_pr - pr
		var p_raw := p_err * 3.2 + _pr_i
		# Wind the integrator in at a rate the airframe can actually answer.
		# A gain tuned on a Raptor, which rolls at 4 rad/s, drives a Hercules at
		# 0.95 rad/s into a limit cycle: it demands authority faster than the
		# aeroplane can produce it, overshoots, and wallows.
		var i_auth: float = float(spec["max_pitch_rate"]) / 0.92
		if absf(p_raw) < 1.0 or signf(p_err) != signf(p_raw):
			_pr_i = clampf(_pr_i + p_err * state.step * 6.0 * i_auth, -1.0, 1.0)
		p_cmd = clampf(p_err * 3.2 + _pr_i, -1.0, 1.0)
		# hard g protection sits on top of the rate loop
		# A transient overshoot is allowed, as it is on a real jet: the limiter
		# holds the sustained case and does not clip every snatch of the stick.
		if g_load > spec["g_limit"] + 0.8 and p_cmd > 0.0:
			p_cmd *= clampf(1.0 - (g_load - spec["g_limit"] - 0.8) / 1.2, 0.0, 1.0)
		elif g_load < -3.2 and p_cmd < 0.0:
			p_cmd *= clampf(1.0 - (-g_load - 3.2) / 1.0, 0.0, 1.0)
		# roll is only trimmed close to the AoA limit, where it would depart
		var aoa_fade: float = clampf(1.0 - (absf(aoa) - a_lim * 0.78) / (a_lim * 0.5), 0.5, 1.0)
		# ...and the roll rate asked for is run up to, not jumped to: full rate
		# takes a third of a second to come on and as long to come off, which is
		# about what an aileron and a wing's worth of inertia really allow.
		var rr_goal: float = in_roll * spec["max_roll_rate"] * aoa_fade
		_rr_want = move_toward(_rr_want, rr_goal,
			float(spec["max_roll_rate"]) * 3.0 * state.step)
		var want_rr: float = _rr_want
		# Wings-level capture. The law commands a roll *rate*, so with the
		# stick centred it held whatever bank there was -- and a degree or two
		# of it, which is all a keyboard tap or a twitch of the mouse leaves,
		# was a slow turn one way or the other that had to be chased with
		# more taps. Hands off and within a few degrees of level it takes the
		# bank out itself, fading out by fifteen so a turn you have set up is
		# still held where you left it.
		# Not under an autopilot, though: its own small corrections are exactly
		# what this takes for hands off, and on an airliner it levelled every
		# one of them, leaving the autoland a steady hundred metres off the
		# centreline.
		if auto_level and not _autoflown() and not on_ground \
				and absf(in_roll) < 0.08 and absf(b.z.y) < 0.85:
			var bank_now: float = asin(clampf(-b.x.y, -1.0, 1.0))
			var near: float = clampf(1.0 - (absf(bank_now) - deg_to_rad(8.0)) / deg_to_rad(7.0),
				0.0, 1.0)
			want_rr -= bank_now * 1.8 * near * (1.0 - absf(in_roll) / 0.08)
		var r_err := want_rr - rr
		var r_raw := r_err * 1.4 + _rr_i
		var r_auth: float = float(spec["max_roll_rate"]) / 4.1
		if absf(r_raw) < 1.0 or signf(r_err) != signf(r_raw):
			_rr_i = clampf(_rr_i + r_err * state.step * 2.5 * r_auth, -1.0, 1.0)
		r_cmd = clampf(r_err * 1.4 + _rr_i, -1.0, 1.0)
		# turn coordination: kill sideslip unless the pilot asks for it
		# beta > 0 means the nose sits left of the flight path, so the correcting
		# rudder command is *positive* (nose right). Getting this backwards makes
		# the damper drive the sideslip instead of killing it.
		# Not on the fan: hanging in the air there is next to no airflow, the
		# sideslip swings through anything from one breath of it to the next,
		# and chasing it turned a hovering F-35B right round. The hover holds
		# its heading on the reaction jets instead.
		var coord: float = 1.0 - jetborne
		y_cmd = clampf(in_yaw + (beta * 4.0 + yr * 0.35) * coord, -1.0, 1.0)
	surf_pitch = p_cmd
	surf_roll = r_cmd
	surf_yaw = y_cmd

	# ---- thrust vectoring -------------------------------------------------
	# The nozzles take the same commands as the tails and swivel at a finite
	# rate. Deflecting the exhaust up pushes the tail down and the nose up, so
	# the force on the airframe tilts the other way from the jet; the moment
	# then falls out of where the nozzles are relative to the centre of mass,
	# rather than being a number invented for the purpose.
	# ---- STOVL ------------------------------------------------------------
	# The nozzle swivels down and the lift fan spins up. In the real aeroplane
	# the two are placed so their thrust is balanced about the centre of mass --
	# that is what the fan is for -- so the net effect is lift and attitude
	# control rather than an enormous pitching moment. Conversion is only
	# allowed slowly: at wingborne speed the doors would be torn off.
	if bool(spec.get("stovl", false)):
		var may_hover: bool = ias * 1.94384 < 260.0
		var want_h: float = 1.0 if (hover_cmd and may_hover) else 0.0
		jetborne = move_toward(jetborne, want_h, state.step / 3.5)
	else:
		jetborne = 0.0
	if jetborne > 0.001:
		# Against WEIGHT, not against the engine number. Sim thrust is about
		# fifteen times life so the jets feel right against the map, and hanging
		# the aeroplane off 92% of that gave twenty-seven g straight up. A STOVL
		# jet has a bit over one to one in the hover, and that is what this is.
		# The nozzle is pointing at the ground, so it is not pointing aft: take
		# the axial thrust away as the conversion proceeds, or the aeroplane
		# accelerates down the runway at full power while hovering.
		force -= fwd * thrust * jetborne
		force += up * (mass * 9.81 * 1.22) * clampf(power, 0.0, 1.0) * jetborne
		# reaction controls at the nose, tail and wingtips: attitude authority
		# that does not care what the airspeed is
		torque += right * p_cmd * spec["pitch_torque"] * 0.55 * jetborne
		torque += fwd * r_cmd * spec["roll_torque"] * 0.55 * jetborne
		torque += -up * y_cmd * spec["yaw_torque"] * 0.55 * jetborne
		# and a lot of damping, or it wallows around the hover like a pendulum
		torque -= av * mass * 2.2 * jetborne

	var tv_p: float = deg_to_rad(float(spec.get("tvc_pitch", 0.0)))
	var tv_y: float = deg_to_rad(float(spec.get("tvc_yaw", 0.0)))
	if (tv_p > 0.0 or tv_y > 0.0) and thrust > 0.0:
		var slew: float = deg_to_rad(80.0) * state.step
		nozzle_pitch = clampf(p_cmd * tv_p, nozzle_pitch - slew, nozzle_pitch + slew)
		nozzle_yaw = clampf(y_cmd * tv_y, nozzle_yaw - slew, nozzle_yaw + slew)
		var dir := (fwd * cos(nozzle_pitch) * cos(nozzle_yaw)
			- up * sin(nozzle_pitch) - right * sin(nozzle_yaw)).normalized()
		# swap the axial thrust already in the force sum for the vectored one
		force += (dir - fwd) * thrust
		torque += (b * (_nozzle_arm - center_of_mass)).cross(dir * thrust)
	else:
		nozzle_pitch = 0.0
		nozzle_yaw = 0.0
	torque += right * p_cmd * spec["pitch_torque"] * auth * _pen_pitch
	torque += fwd * r_cmd * spec["roll_torque"] * maxf(qn, tvc * 0.25) * _pen_roll_auth
	torque += -up * y_cmd * spec["yaw_torque"] * auth

	# aerodynamic damping and static stability (always present)
	torque -= fwd * rr * spec["roll_damp"] * (qn + 0.04)
	torque -= right * pr * spec["pitch_damp"] * (qn + 0.04)
	torque -= up * yr * spec["yaw_damp"] * (qn + 0.04)
	torque -= right * aoa * spec["pitch_stab"] * qn
	torque += -up * beta * spec["yaw_stab"] * qn * _pen_yaw
	# dihedral effect, but not while the undercarriage is holding the wings level
	torque -= fwd * beta * spec["roll_torque"] * (0.02 if on_ground else 0.10) * qn

	# ---- undercarriage ---------------------------------------------------
	var contacts := 0
	if gear_anim > 0.9:
		contacts = _gear_forces(state, force, torque, ground)
	on_ground = contacts > 0
	if on_ground:
		# An aircraft on its wheels is held straight by the tyres, not the fin,
		# and the damping has to rise with speed or a fast touchdown ground
		# loops: the F-35 lands at 170 kt and would swing 20 degrees off the
		# centreline and cartwheel. Roll is damped too, because once a main
		# wheel unloads the other one has the leverage to flip the aircraft.
		torque -= up * av.dot(up) * mass * (3.2 + 0.40 * speed)
		torque -= fwd * av.dot(fwd) * mass * (2.0 + 0.15 * speed)
	if on_ground and not _was_airborne:
		pass
	if _was_airborne and on_ground and _life_t > 1.2:
		_register_touchdown(vel, b)
	_was_airborne = not on_ground

	# ---- crash test ------------------------------------------------------
	# The airframe itself on the ground: see `_hull_contacts`. It was a sum --
	# below a metre with the wheels up, or banked over on them, and it blew up
	# -- with nothing touching anything: no belly landing, no wingtip dragged
	# along the runway, no tail strike, just the explosion.
	_hull_contacts(state)
	# Buildings, hangars, masts and pylons. Nothing in the world used to be
	# solid except the ground, so a low pass down a main street went straight
	# through the office blocks. Only asked for below the height of the tallest
	# thing standing, which is where the answer can be anything but "no".
	if alive and agl < OBSTACLE_CEILING:
		_structure_strike(state.transform, vel)
	if agl < -2.0:
		_impact(200.0)
	_midair(pos, vel)
	var sea_p: float = Sim.sea_at(pos.x, pos.z)
	if pos.y < sea_p and ground < sea_p:
		Effects.dust(get_tree().current_scene, Vector3(pos.x, sea_p, pos.z), 8.0)
		_impact(200.0)

	if debug_forces and Engine.get_physics_frames() % 120 == 0:
		print("  thrust=%9.0f  lift=%9.0f  drag=%9.0f  cl=%.3f cd=%.3f q=%.0f  gearN=%d  torque=%s" % [
			thrust, _dbg_lift, _dbg_drag, cl, cd, q, contacts, str(torque.round())])
		print("     mass=%.0f  vel=%.2f  step=%.5f" % [mass, state.linear_velocity.length(), state.step])
		print("     gear total=%s  fwd=%9.0f  av=%s" % [str(_dbg_gear.round()), _dbg_gear_fwd, str(state.angular_velocity)])
	# Arrestor wires: the hook crossing one on a carrier's landing area stops
	# the aeroplane in about ninety metres -- relative to the ship, which may
	# be steaming into the wind under it.
	if trapped:
		var ship_v: Vector3 = _trap_cv.velocity() if is_instance_valid(_trap_cv) else Vector3.ZERO
		var rel: Vector3 = state.linear_velocity - ship_v
		var spd := rel.length()
		_trap_t += state.step
		if spd > 1.2:
			force += -rel.normalized() * mass * 9.81 * 3.6
		if spd < 1.5 or _trap_t > 6.0:
			trapped = false
	elif hook_anim > 0.75 and not Sim.decks.is_empty():
		var tip := hook_tip()
		var cv: Carrier = Carrier.under(get_tree(), tip)
		if cv == null:
			_prev_hook = Vector3(0.0, 99.0, -1e9)
		else:
			var now: Vector3 = cv.on_strip(tip)
			var wire: int = Carrier.wire_crossed(_prev_hook, now) \
				if (state.linear_velocity - cv.velocity()).length() > 12.0 else 0
			_prev_hook = now
			if wire > 0:
				trapped = true
				_trap_cv = cv
				_trap_t = 0.0
				last_trap_wire = wire
				Effects.dust(get_tree().current_scene, tip, 2.0)
				Sfx.play_at(get_tree().current_scene, "thump", tip, -2.0, 0.8)
				if is_in_group("player"):
					Sim.report("TRAPPED — %d wire" % wire, Sim.Ev.GOOD)

	# Load factor, worked out once everything is in the force sum. An
	# accelerometer strapped to the pilot reads the whole non-gravitational
	# specific force along his spine -- not just lift and thrust. Leaving drag
	# and side force out meant a hard turn with any sideslip or high alpha read
	# lower than it was, and the grey-out would let go part way through a
	# manoeuvre that was still pulling seven g.
	if not on_ground or contacts > 0:
		g_load = force.dot(up) / (mass * 9.81)
	_g_physiology(state.step)
	state.apply_central_force(force)
	state.apply_torque(torque)

## How far each leg is pushed up into its oleo, from the last physics tick:
## what `_draw_oleo` shows. The legs were drawn rigid, so on the runway the
## wheels went into the tarmac by however much the spring was compressed and
## a landing showed nothing taking the weight.
var gear_comp := PackedFloat32Array()
var _oleo_s := PackedFloat32Array()

## One leg drawn at the compression it is under: the wheel up the leg, the leg
## shorter by the same, eased so the picture does not flicker tick to tick.
func _draw_oleo(pivot: Node3D, gi: int, delta: float) -> void:
	if pivot.get_child_count() < 2 or gi >= (spec["gear"] as Array).size():
		return
	if _oleo_s.size() != _gear_nodes.size():
		_oleo_s.resize(_gear_nodes.size())
	var glen: float = float(pivot.get_meta("leg", spec["gear"][gi]["len"]))
	var want: float = gear_comp[gi] if gi < gear_comp.size() else 0.0
	_oleo_s[gi] = lerpf(_oleo_s[gi], minf(want, glen * 0.5), clampf(delta * 18.0, 0.0, 1.0))
	var sh: float = _oleo_s[gi]
	var strut := pivot.get_child(0) as Node3D
	var wheel := pivot.get_child(1) as Node3D
	wheel.position.y = -glen + sh
	strut.scale.y = maxf((glen - sh) / glen, 0.05)
	strut.position.y = -(glen - sh) * 0.5

func _gear_forces(state: PhysicsDirectBodyState3D, _force: Vector3, _torque: Vector3, _g: float) -> int:
	var xf := state.transform
	var com := xf.origin + xf.basis * center_of_mass
	var hits := 0
	_dbg_gear = Vector3.ZERO
	_dbg_gear_fwd = 0.0
	if gear_comp.size() != (spec["gear"] as Array).size():
		gear_comp.resize((spec["gear"] as Array).size())
	gear_comp.fill(0.0)
	var gi := -1
	for g in spec["gear"]:
		gi += 1
		var lp: Vector3 = g["pos"]
		var wp: Vector3 = xf * lp
		var gh := Sim.height_at(wp.x, wp.z)
		# A road bridge's deck is ground to a wheel or a skid at its level, as
		# it is to a vehicle (`Sim.roads.bridge_floor`). Without it a helicopter set
		# down on a viaduct went through the deck to the valley floor.
		var deck: float = Sim.roads.bridge_floor(wp.x, wp.z, wp.y)
		var on_deck: bool = deck > gh
		if on_deck:
			gh = deck
		var comp: float = (gh + g["r"]) - wp.y
		if comp <= 0.0:
			continue
		comp = minf(comp, 0.55)
		gear_comp[gi] = comp
		hits += 1
		var n := Vector3.UP if on_deck else Sim.normal_at(wp.x, wp.z)
		var arm := wp - com
		var pv := state.linear_velocity + state.angular_velocity.cross(arm)
		var vn := pv.dot(n)
		# About five centimetres a leg at rest, and the rest of its travel for
		# a landing. It was two: a leg you could not see work, on the ground
		# or in a touchdown.
		var k: float = mass * 9.81 * 3.4 / 0.50
		var c: float = 1.1 * sqrt(k * mass / 3.0)
		var fn: float = maxf(k * comp - c * vn, 0.0)
		fn = minf(fn, mass * 9.81 * 9.0)
		var f := n * fn
		# tyre friction in the ground plane
		var grip: float = 1.0 if on_deck else Sim.surface_grip(wp.x, wp.z)
		var roll_dir := -xf.basis.z
		if g["steer"]:
			# a tail wheel turns the other way to bring the nose round
			var steer := deg_to_rad(20.0 if float((g["pos"] as Vector3).z) < 2.0 else -20.0) * -in_yaw * clampf(1.0 - pv.length() / 45.0, 0.06, 1.0)
			roll_dir = (-xf.basis.z).rotated(Vector3.UP, steer)
		roll_dir = (roll_dir - n * roll_dir.dot(n)).normalized()
		var lat_dir := n.cross(roll_dir).normalized()
		var v_lat := pv.dot(lat_dir)
		var v_roll := pv.dot(roll_dir)
		# tyres hold hard sideways; without this the jet skates down the runway
		var mu_lat: float = 1.7 * grip
		var f_lat: float = clampf(-v_lat * mass * 2.4, -mu_lat * fn, mu_lat * fn)
		var mu_roll: float = (0.62 if (wheel_brake and g["brake"]) else 0.022) * grip
		var f_roll: float = clampf(-v_roll * mass * 0.35, -mu_roll * fn, mu_roll * fn)
		f += lat_dir * f_lat + roll_dir * f_roll
		_dbg_gear += f
		_dbg_gear_fwd += f.dot(-xf.basis.z)
		state.apply_force(f, arm)
		if fn > mass * 9.81 * 6.0:
			_damage(6.0, "hard landing")
	return hits

func _register_touchdown(vel: Vector3, b: Basis) -> void:
	var pos := global_position
	var info := {
		"vs": vel.y,
		"gs": Vector2(vel.x, vel.z).length(),
		"offset": pos.x,
		"on_runway": Sim.on_runway(pos.x, pos.z),
		"remaining": (pos.z + Sim.RUNWAY_LEN * 0.5) if (-b.z).z < 0.0 else (Sim.RUNWAY_LEN * 0.5 - pos.z),
		"pitch": rad_to_deg(asin(clampf(-b.z.y, -1.0, 1.0))),
		"bank": rad_to_deg(atan2(b.x.y, b.y.y)),
	}
	last_touchdown = info
	# (one with nobody in it is nobody's landing)
	if not abandoned:
		touched_down.emit(info)
	if vel.y < -7.0:
		_damage(minf((-vel.y - 7.0) * 12.0, 100.0), "hard landing")

# --------------------------------------------------------------------------
func toggle_gear() -> void:
	if on_ground and gear_down:
		return
	gear_down = not gear_down

func toggle_bay(id := "") -> void:
	for k in bays:
		var b: Dictionary = bays[k]
		if b["kind"] != "internal":
			continue
		if id != "" and k != id:
			continue
		b["open"] = not b["open"]

func set_bays(open: bool) -> void:
	for k in bays:
		if bays[k]["kind"] == "internal":
			bays[k]["open"] = open

func any_bay_open() -> bool:
	for k in bays:
		var b: Dictionary = bays[k]
		if b["kind"] == "internal" and b["anim"] > 0.02:
			return true
	return false

## Display name and remaining count for any weapon id, gunship guns included.
func weapon_label(w: String) -> String:
	if w == "gun":
		return "GUN"
	for g in spec.get("guns", []):
		if String(g["id"]) == w:
			return String(g["name"])
	return String(WeaponSpec.get_spec(w)["name"])

func weapon_count(w: String) -> int:
	if w == "gun":
		return ammo
	for g in spec.get("guns", []):
		if String(g["id"]) == w:
			return -1                      # belt fed, no meaningful count
	return count_remaining(w)

func is_gunship_weapon(w: String) -> bool:
	for g in spec.get("guns", []):
		if String(g["id"]) == w:
			return true
	return false

func current_weapon() -> String:
	return weapon_types[selected] if selected < weapon_types.size() else "gun"

func cycle_weapon() -> void:
	for i in weapon_types.size():
		selected = (selected + 1) % weapon_types.size()
		if current_weapon() == "gun" or count_remaining(current_weapon()) > 0:
			return

func count_remaining(w: String) -> int:
	var n := 0
	for s in stores:
		if s["weapon"] == w and not s["gone"]:
			n += 1
	return n

func next_store(w: String) -> Dictionary:
	for s in stores:
		if s["weapon"] == w and not s["gone"]:
			return s
	return {}

## Returns "" if the shot went out, otherwise the reason it did not.
## Changing weapon abandons anything queued behind the bay doors. Without this
## a shot asked for with one store selected went off the moment the doors opened
## -- with whatever store you had switched to in the meantime.
func _note(t: String) -> void:
	if has_method("say"):
		call("say", t)

func set_weapon(idx: int) -> void:
	if idx == selected:
		return
	selected = idx
	if _pending_fire:
		_pending_fire = false
		_note("release cancelled")

func fire() -> String:
	if fire_cd > 0.0 or not alive or crew_dead:
		return "reloading"
	var w := current_weapon()
	if w == "gun":
		return "gun"
	var s := next_store(w)
	if s.is_empty():
		return "winchester"
	var bay: Dictionary = bays[s["bay"]]
	if bay["kind"] == "internal" and bay["anim"] < 0.96:
		# the jet has several bays; treat them as one switch so the pilot never
		# has to guess which door the selected round lives behind
		set_bays(true)
		_pending_fire = true
		return "bay opening — shot will go when the doors are clear"
	var ws := WeaponSpec.get_spec(w)
	# No lock is not a refusal. A radar round can be fired at any time; without
	# a lock it simply leaves with nothing to follow and flies where it was
	# pointed, which is the pilot's business rather than the rail's.
	var unguided: bool = ws["kind"] == "radar" and not locked
	var node: Node3D = s["node"]
	var xf := node.global_transform
	_pending_fire = false
	s["gone"] = true
	node.visible = false
	_refresh_mass()
	var m := Missile.new()
	# A guided bomb follows the designation if there is one: the pod's laser
	# spot beats whatever the radar happens to be holding, which is the whole
	# point of having a pod. Everything else keeps the radar target.
	var aim_node: Node3D = null if unguided else target
	# A point track is on a thing, and things move. Freezing the designation into
	# a spot at release meant a bomb aimed at a ship arrived where the ship had
	# been twenty seconds earlier, which is outside the lethal radius.
	# The laser spot beats the radar contact for anything aimed at the ground,
	# not only for bombs. A Maverick launched while you were lasing a target
	# ignored the spot entirely and took whatever the radar happened to hold —
	# which, if that was nothing, meant it left the rail unguided and hit the
	# dirt while the screen still said LOCK.
	var ground_weapon: bool = String(ws["kind"]) == "bomb" \
		or String(ws["kind"]) == "cruise" \
		or bool(ws.get("air_to_ground", false))
	# The spot itself, when that is what is selected: it moves with the laser,
	# so a round sent at it goes where the laser is now rather than where it
	# was at release -- which is what a laser-guided round is.
	var spot_held: bool = is_instance_valid(target) and target.is_in_group("laser_spots") \
		and bool(target.get("on"))
	if ground_weapon and spot_held:
		aim_node = target
	elif ground_weapon and is_instance_valid(designated_node):
		aim_node = designated_node
	elif ground_weapon and designated != Vector3.INF:
		var spot := DesignatedSpot.new()
		# Parented before positioned, for the same reason as the submarine's
		# aim point: setting a global position on an orphan raises and leaves
		# the mark sitting at the world origin.
		get_tree().current_scene.add_child(spot)
		spot.global_position = designated
		aim_node = spot
	# A guided weapon with nothing to guide on does not leave the rail. It used
	# to: a Harpoon or a Maverick released with no aim source flew where it was
	# pointed and hit the ground, while the HUD had said LOCK the whole time.
	# Either the shot works or the aeroplane says why it cannot.
	# A rocket is the exception: with nothing to follow it goes where it is
	# pointed, which is how a rocket has always been fired.
	var needs_aim: bool = (String(ws["kind"]) == "cruise" \
		or bool(ws.get("air_to_ground", false))) and not bool(ws.get("free_fire", false))
	if needs_aim and not is_instance_valid(aim_node):
		s["gone"] = false
		node.visible = true
		_refresh_mass()
		_note("no lock — nothing for it to follow")
		return "no lock — nothing for it to follow"
	# Following a laser, a round with a guidance kit steers like one: a Hydra
	# is a three g dart on its own and a twelve g one with the seeker on it.
	m.laser_guided = is_instance_valid(aim_node) and (spot_held
		or aim_node == designated_node or aim_node is DesignatedSpot)
	m.launch(w, xf, linear_velocity, self, aim_node)
	get_tree().current_scene.add_child(m)
	store_released.emit(m)
	Sfx.play_at(get_tree().current_scene, "launch", xf.origin, -3.0, randf_range(0.92, 1.06))
	fire_cd = 0.55
	if unguided:
		_note("away — no lock, unguided")
	return ""

## Where the gun's rounds and flash come out, in the aeroplane's own frame.
##
## The table's gun position, carried out to the skin if it is under it. Most
## of them sit a hand's breadth inside the fuselage -- the gun is in there, and
## the muzzle is at a port in the skin beside it -- and the flash was being lit
## inside the aeroplane, half of it hidden and the rest sitting on the
## structure. Pushed out along the cross-section from its centre, so a gun in
## the wing root comes out of the wing root and one in the nose out of the nose.
var _muzzle_local := Vector3.INF

func gun_muzzle() -> Vector3:
	# on a turret: the end of the barrel, wherever the turret has it
	if not _chin.is_empty() and is_instance_valid(_chin["tip"]):
		return global_transform.affine_inverse() * (_chin["tip"] as Node3D).global_position
	if _muzzle_local != Vector3.INF:
		return _muzzle_local
	var gp: Vector3 = (spec.get("gun", {}) as Dictionary).get("pos", Vector3.ZERO)
	_muzzle_local = gp
	var secs: Array = (spec.get("shape", {}) as Dictionary).get("sections", [])
	for i in secs.size() - 1:
		var z0: float = secs[i][0]
		var z1: float = secs[i + 1][0]
		if gp.z < minf(z0, z1) or gp.z > maxf(z0, z1):
			continue
		var f: float = (gp.z - z0) / maxf(z1 - z0, 0.001)
		var hw: float = maxf(lerpf(float(secs[i][1]), float(secs[i + 1][1]), f), 0.05)
		var hh: float = maxf(lerpf(float(secs[i][2]), float(secs[i + 1][2]), f), 0.05)
		var cy: float = lerpf(float(secs[i][3]), float(secs[i + 1][3]), f)
		var pw: float = maxf(lerpf(float(secs[i][4]), float(secs[i + 1][4]), f), 1.0)
		var dy: float = gp.y - cy
		var e: float = pow(absf(gp.x) / hw, pw) + pow(absf(dy) / hh, pw)
		if e > 1e-4 and e < 1.0:
			# out to just past the skin along the line from the section's centre
			var k: float = pow(e, -1.0 / pw) * 1.04
			_muzzle_local = Vector3(gp.x * k, cy + dy * k, gp.z)
		break
	return _muzzle_local

## Where an AI gunner has laid a helicopter's chin gun, or INF: the same as the
## player's sensor holding a point, for the crew with no sensor page.
var gun_aim := Vector3.INF

## When the gun last fired, in ms (`Time.get_ticks_msec`).
var _last_shot_ms := -100000
## On another machine's copy: its gun is firing over there (`NetLink`).
var remote_firing := false

## Whether the gun is firing just now, for the network.
func gun_firing() -> bool:
	return Time.get_ticks_msec() - _last_shot_ms < 200

## A ghost's gun, firing while the one it stands for is: tracer and flash and
## the sound from the end of its barrel, and no harm in any of it.
func _ghost_gun(delta: float) -> void:
	# a gunship's battery laid on the mark its owner's is on; the shells
	# themselves come over on their own (`NetLaunches.share`)
	if bool(spec.get("gunship", false)):
		if gun_aim != Vector3.INF:
			battery.lay(gun_aim)
		return
	gun_cd = maxf(gun_cd - delta, 0.0)
	_gun_snd = maxf(_gun_snd - delta, 0.0)
	if _gun_snd <= 0.0 and is_instance_valid(_gun_audio) and _gun_audio.playing:
		_gun_audio.stop()
	if remote_firing and alive and visible:
		fire_gun(get_tree().current_scene)

## The turret under an attack helicopter's chin, as `JetFactory._add_chin_gun`
## built it -- {yaw, pitch, gun, tip} -- or empty.
var _chin: Dictionary = {}
## How far back the gun is from its last round, 1 just fired, easing to 0.
var _chin_kick := 0.0
## How fast the turret swings to where it is wanted, rad/s.
const CHIN_SLEW := 3.5

## Which way a helicopter's gun wants to point from `muzzle`, in the world,
## or ZERO for straight ahead. It looks where the sight looks: with the
## sensor up and holding something, or a gunner's mark, the rounds go there
## -- raised for the drop over the distance -- as long as it is somewhere the
## mount can reach: not up through the disc, and not behind.
func _gun_want(muzzle: Vector3) -> Vector3:
	var mark: Vector3 = gun_mark()
	if mark == Vector3.INF:
		return Vector3.ZERO
	var v: float = float((spec.get("gun", {}) as Dictionary).get("muzzle", 800.0))
	var to: Vector3 = mark - muzzle
	var tof: float = to.length() / maxf(v, 1.0)
	to += Vector3.UP * 4.9 * tof * tof - linear_velocity * tof
	var want: Vector3 = to.normalized()
	var b := global_transform.basis.orthonormalized()
	if want.dot(-b.z) > -0.35 and want.dot(b.y) < 0.2:
		return want
	return Vector3.ZERO

## The point a helicopter's gun is laid on, in the world, or INF: a gunner's
## mark, or what the sensor is holding. What goes over the network for the
## turret on everyone else's copy (`NetLink.net_state`, `net_ai_state`).
func gun_mark() -> Vector3:
	# a gunship's side battery: wherever it was last laid
	if bool(spec.get("gunship", false)):
		return battery.mark()
	if not bool(spec.get("rotary", false)):
		return Vector3.INF
	if gun_aim != Vector3.INF:
		return gun_aim
	var sight: Variant = get("pod") if "pod" in self else null
	if sight != null and is_instance_valid(sight) and bool(sight.get("active")) \
			and sight.get("platform") == self:
		return sight.call("aim_point")
	return Vector3.INF

## Swing the chin turret toward where the gun wants to point, `delta` at its
## slew rate (0 snaps it there, for the instant a round goes), and run the
## barrel back and forward again after each round.
func _aim_chin(delta: float) -> void:
	if _chin.is_empty():
		return
	var yaw_n: Node3D = _chin["yaw"]
	var pitch_n: Node3D = _chin["pitch"]
	if not is_instance_valid(yaw_n) or not is_instance_valid(pitch_n):
		_chin = {}
		return
	var want: Vector3 = _gun_want(yaw_n.global_position)
	var ty := 0.0
	# stowed, the barrel droops a little, fore and aft
	var tp := deg_to_rad(-4.0)
	if want != Vector3.ZERO:
		var loc: Vector3 = global_transform.basis.orthonormalized().inverse() * want
		ty = clampf(atan2(-loc.x, -loc.z), deg_to_rad(-110.0), deg_to_rad(110.0))
		tp = clampf(atan2(loc.y, Vector2(loc.x, loc.z).length()), deg_to_rad(-60.0), deg_to_rad(11.0))
	if delta <= 0.0:
		yaw_n.rotation.y = ty
		pitch_n.rotation.x = tp
	else:
		var step: float = CHIN_SLEW * delta
		yaw_n.rotation.y = move_toward(yaw_n.rotation.y, ty, step)
		pitch_n.rotation.x = move_toward(pitch_n.rotation.x, tp, step)
		_chin_kick = move_toward(_chin_kick, 0.0, delta * 9.0)
	var gun_n: Node3D = _chin["gun"]
	if is_instance_valid(gun_n):
		gun_n.position.z = 0.09 * _chin_kick

func fire_gun(world: Node) -> bool:
	if ammo <= 0 or gun_cd > 0.0 or not alive or crew_dead:
		return false
	if not spec.has("gun"):
		return false
	_last_shot_ms = Time.get_ticks_msec()
	var g: Dictionary = spec["gun"]
	# One tracer stands for four rounds on a fast gun, so a 6000 rpm cannon is
	# not drawing a hundred of them a second. A slow one fires every round:
	# four to a tracer at 625 rpm put one out every 0.38 s, which on an Apache's
	# chin gun read as single pops and short bursts rather than a gun firing.
	var per: int = 4 if float(g["rpm"]) >= 1500.0 else 1
	gun_cd = 60.0 / float(g["rpm"]) * float(per)
	if not ghost:
		ammo = maxi(ammo - per, 0)
	_aim_chin(0.0)
	var muzzle := global_transform * gun_muzzle()
	var dir := -global_transform.basis.z
	var v: float = g["muzzle"]
	var want: Vector3 = _gun_want(muzzle)
	if want != Vector3.ZERO:
		dir = want
	_chin_kick = 1.0
	var shot: Tracer = Effects.tracer(world, muzzle, dir * v + linear_velocity, self,
		g["damage"] * float(per), team, float(g.get("he", 0.0)))
	# Another machine's aircraft: its rounds are drawn here, and whatever they
	# do is done on the machine that fired them.
	if ghost:
		shot.harmless = true
	Effects.muzzle_flash(world, muzzle, dir, 1.1, self)
	# The one gun in the game you could not hear. The tank's coaxial, the
	# gunship's battery and the man on foot all make a noise when they fire;
	# an aeroplane's cannon put tracer and a muzzle flash out in silence.
	#
	# One player that runs while the trigger is down, not a clip per burst. The
	# "gun" clip is a looping buzzsaw — that is what a gatling sounds like — and
	# firing it as a one-shot twelve times a second left twelve immortal loops a
	# second behind, because a looping stream never reports finishing. The gun
	# went on firing for the rest of the sortie after you let go.
	# Long enough to carry over to the next shot, or a slow gun's report cut
	# out between rounds and stuttered.
	_gun_snd = maxf(0.12, gun_cd + 0.06)
	if _gun_audio == null or not is_instance_valid(_gun_audio):
		_gun_audio = AudioStreamPlayer3D.new()
		_gun_audio.stream = Sfx.get_clip("gun")
		_gun_audio.volume_db = -3.0
		_gun_audio.max_distance = 2400.0
		_gun_audio.unit_size = 26.0
		_gun_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_gun_audio.bus = &"Effects"
		Sfx.slowed(_gun_audio)
		add_child(_gun_audio)
		_gun_audio.position = gun_muzzle()
	if not _gun_audio.playing:
		_gun_audio.play()
	return true

# --------------------------------------------------------------------------
## Can the selected weapon actually get there from here?
##
## A lock is a promise, and for a bomb it is one the aeroplane cannot always
## keep: a JDAM has no motor, so its reach is whatever height and speed you give
## it. Showing LOCK on a target twelve kilometres away from two thousand feet
## says a release will work when it cannot — toss it and it lands miles short,
## which looks like the weapon failing rather than the shot being impossible.
## An air-to-air round: a seeker made to find something against the sky.
static func is_air_to_air(w: String) -> bool:
	if w == "gun":
		return false
	var ws := WeaponSpec.get_spec(w)
	var k := String(ws["kind"])
	return (k == "ir" or k == "radar") and not bool(ws.get("air_to_ground", false))

## Something in the air: an aeroplane or a helicopter off the ground, or a drone.
static func is_airborne(n: Node) -> bool:
	if not is_instance_valid(n):
		return false
	if n.is_in_group("drones"):
		return true
	return n is Aircraft and not (n as Aircraft).on_ground

func weapon_reaches(w: String, tgt: Node3D) -> bool:
	if not is_instance_valid(tgt):
		return false
	# A Sidewinder or an AMRAAM on a tank was a lock, a tone and a launch, and
	# the round flew into the ground beside it. Their seekers look for an
	# aeroplane against the sky; a vehicle, a ship, a laser spot or an
	# aeroplane sitting on the apron is not something they can hold.
	if is_air_to_air(w) and not is_airborne(tgt):
		return false
	var ws := WeaponSpec.get_spec(w if w != "gun" else "aim9")
	var rel: Vector3 = tgt.global_position - global_position
	var flat := Vector2(rel.x, rel.z).length()
	if String(ws["kind"]) != "bomb":
		if rel.length() >= float(ws["range"]):
			return false
		# Inside the table's range is not the same as able to get there. A
		# powered air-to-ground round is a short burn and a long coast, and at
		# the range its entry advertises it arrives in the dirt well short --
		# with LOCKED on the glass the whole way down. Fly it forward and see.
		if bool(ws.get("air_to_ground", false)) or String(ws["kind"]) == "cruise":
			# Flying the round forward is a few hundred steps of arithmetic and
			# the lock asks this every frame, so the answer is held for a
			# moment. Nothing about the geometry changes meaningfully in a
			# third of a second at these ranges.
			var key := "%s|%d" % [w, tgt.get_instance_id()]
			var now := float(Time.get_ticks_msec()) * 0.001
			var got: Variant = _reach_cache.get(key)
			if got != null and now - float((got as Array)[0]) < 0.33:
				return bool((got as Array)[1])
			var v0: Vector3 = linear_velocity
			if v0.length() < 40.0:
				v0 = -global_transform.basis.z * 120.0
			var ok := WeaponSpec.can_reach(w, global_position, v0, tgt.global_position)
			_reach_cache[key] = [now, ok]
			return ok
		return true
	# Ballistic reach: how far it travels while it falls, plus what the tail kit
	# can add by gliding. Directly below is a miss too — it needs room to turn
	# onto the line.
	var drop: float = global_position.y - tgt.global_position.y
	if drop < 60.0:
		return false
	var fall: float = sqrt(2.0 * drop / 9.81)
	var reach: float = maxf(linear_velocity.length(), 60.0) * fall * 1.45
	return flat < reach and flat > 150.0

## Why the shot is not on, or "" when it is.
func shot_blocked(w: String, tgt: Node3D) -> String:
	var ws0 := WeaponSpec.get_spec(w if w != "gun" else "aim9")
	var needs: bool = (String(ws0["kind"]) == "cruise" \
		or bool(ws0.get("air_to_ground", false))) and not bool(ws0.get("free_fire", false))
	if needs and not is_instance_valid(tgt) and not is_instance_valid(designated_node) \
			and designated == Vector3.INF:
		return "NO AIM"
	if not is_instance_valid(tgt):
		return "NO TGT"
	if is_air_to_air(w) and not is_airborne(tgt):
		return "AIR ONLY"
	if weapon_reaches(w, tgt):
		return ""
	var ws := WeaponSpec.get_spec(w if w != "gun" else "aim9")
	if String(ws["kind"]) != "bomb":
		return "RANGE"
	var drop: float = global_position.y - tgt.global_position.y
	if drop < 60.0:
		return "TOO LOW"
	var flat := Vector2(tgt.global_position.x - global_position.x,
		tgt.global_position.z - global_position.z).length()
	return "SHORT" if flat > 150.0 else "OVERHEAD"

## How far off boresight the aircraft's own radar can hold a contact.
const RADAR_GIMBAL := 60.0

func _update_lock(delta: float) -> void:
	if target == null or not is_instance_valid(target) \
			or (target.has_method("is_alive") and not target.is_alive()):
		target = null
		locked = false
		lock_time = 0.0
		return
	# A laser spot is a mark only while there is one: with the laser off and no
	# track held it is a place nobody is pointing at.
	var spot: bool = target.is_in_group("laser_spots")
	if spot and not bool(target.get("on")):
		target = null
		locked = false
		lock_time = 0.0
		return
	var to: Vector3 = target.global_position - global_position
	var dist := to.length()
	var ang := rad_to_deg((-global_transform.basis.z).angle_to(to))
	var w := current_weapon()
	var ws := WeaponSpec.get_spec(w if w != "gun" else "aim9")
	# The gate is the *aircraft's* radar, not the missile's seeker head. Those
	# are different instruments and conflating them made every look-down attack
	# fail in the same way: run in on a ship from fifteen hundred metres and the
	# target slides below the nose as you close, so the lock is acquired at 30
	# degrees down and dropped again at 33 — which is the AIM-120's seeker gate
	# — about half a second before you press the trigger. The round then leaves
	# the rail with nothing to follow, flies where it was pointed, and the ship
	# steams on. A fighter radar scans a good deal wider than that.
	var fov: float = 60.0 if w == "gun" else maxf(float(ws["seeker_fov"]) * 0.6,
		RADAR_GIMBAL)
	var rng: float = 20000.0 if w == "gun" else ws["range"] * 1.15
	# And a targeting pod holding a point track keeps the lock whatever the nose
	# is doing. Holding a target off boresight is the entire purpose of putting
	# the sensor on a gimbal.
	var pod_holds: bool = (is_instance_valid(designated_node) and designated_node == target) \
		or spot
	# A lock the weapon cannot honour is not a lock.
	if not weapon_reaches(w, target):
		lock_time = maxf(lock_time - delta * 2.0, 0.0)
		locked = false
		return
	if (ang < fov and dist < rng) or pod_holds:
		lock_time += delta
		locked = lock_time > (0.6 if w == "gun" else ws["lock_time"])
	else:
		lock_time = maxf(lock_time - delta * 2.0, 0.0)
		locked = false

## The speed this airframe will actually fly off the ground at: a shade over
## the stall, worked out from its own wing and weight rather than assumed. A
## fixed number is a fighter's number — a hundred and forty-five knots is
## nothing to an F-16 and more than a heavy bomber will see before the end of
## the runway, which is why the B-2 rolled the full length and never rotated.
func rotate_speed() -> float:
	var w: float = mass * 9.81
	var area: float = float(spec.get("wing_area", 40.0))
	var cl_max: float = float(spec.get("cl_alpha", 4.5)) \
		* float(spec.get("cl_max_aoa", deg_to_rad(20.0))) * 0.72
	cl_max += float(spec.get("flap_cl", 0.0)) * 0.6
	var v_stall: float = sqrt(2.0 * w / maxf(1.225 * area * maxf(cl_max, 0.4), 1.0))
	return v_stall * 1.12

func hit_radius() -> float:
	return 8.0

## Half the longer of its length and its span: how far from its middle this
## airframe reaches, for running into another one.
func body_reach() -> float:
	if bounds.size == Vector3.ZERO:
		return 8.0
	return maxf(bounds.size.x, bounds.size.z) * 0.5

## Into another aircraft. Nothing at all happened: aircraft had no collision
## with one another, so two could fly through each other, a wingman could sit
## inside his leader and a taxiing jet drove through the ones parked on the
## line. Each machine asks for its own aircraft -- a ghost of somebody else's
## is something to hit, not something that checks -- so in a session each
## player finds out from his own side of it.
var _midair_n := 0

func _midair(pos: Vector3, vel: Vector3) -> void:
	_midair_n += 1
	if _midair_n % 3 != 0 or not alive or ghost:
		return
	var mine: float = body_reach()
	Sim.hit_scan()
	for n in Sim.hit_nodes:
		if n == self or not is_instance_valid(n) or not (n is Aircraft):
			continue
		var o := n as Aircraft
		if not o.alive:
			continue
		# about where the two airframes actually meet: boxes are not balls
		var reach: float = (mine + o.body_reach()) * 0.5
		var d: float = pos.distance_to(o.global_position)
		if d > reach:
			continue
		var ov: Vector3 = o.get_meta("net_vel") if o.has_meta("net_vel") else o.linear_velocity
		var closing: float = (vel - ov).length()
		# two standing still where they were put down is a parking problem,
		# not a collision: only aircraft moving into one another
		if closing < 4.0:
			continue
		if Sim.debug_weapons:
			print("[midair] %s into %s at %.0f m/s, %.1f m apart" % [name, o.name, closing, d])
		# Each by where on it the other is: out along a wing, that wing; the
		# fuselage, the lot. A wingtip through a wingtip used to bring both
		# down as surely as nose into nose.
		var mine_part: String = _part_toward(o.global_position)
		var theirs: String = o._part_toward(pos)
		if mine_part != "":
			break_part(mine_part)
			_damage(40.0, "collision")
		else:
			_impact(maxf(closing, 13.0))
		# and the other, if this machine is the one flying it: once one has
		# come apart the other no longer finds anything alive to hit
		if not o.ghost and o.alive:
			if theirs != "":
				o.break_part(theirs)
				o._damage(40.0, "collision")
			else:
				o._impact(maxf(closing, 13.0))
		return

## The wing on the side of `p`, if `p` is out past the fuselage along it and
## the wing is still there; "" for the fuselage.
func _part_toward(p: Vector3) -> String:
	var local: Vector3 = global_transform.affine_inverse() * p
	var half_body: float = 2.0
	var sh: Dictionary = spec.get("shape", {})
	for sec in sh.get("sections", []):
		half_body = maxf(half_body, float(sec[1]))
	if absf(local.x) < half_body + 1.5:
		return ""
	var id: String = "wing_r" if local.x > 0.0 else "wing_l"
	if lost.has(id) or not _model.get("parts", {}).has(id):
		return ""
	return id

## How many salvos have gone, so a seeker judges each one once.
var flare_salvo := 0
var chaff_salvo := 0

func flare_active() -> bool:
	return _flare_t > 0.0

## One press dispenses a salvo, not a single cartridge.
func drop_flare() -> void:
	if flares <= 0 or _flare_cd > 0.0:
		return
	_flare_cd = 0.45
	_flare_t = 3.4                      # window in which an IR seeker can be spoofed
	flare_salvo += 1
	var n: int = mini(6, flares)
	flares -= n
	var b := global_transform.basis
	for i in n:
		var f := Decoys.Flare.new()
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var spread := float(i) * 0.35
		f.vel = linear_velocity * 0.80 + b.x * side * randf_range(6.0, 16.0) \
			+ b.y * -randf_range(5.0, 13.0) + b.z * randf_range(3.0, 11.0)
		get_tree().current_scene.add_child(f)
		f.global_position = global_position + b.z * (2.2 + spread) \
			+ b.y * -0.6 + b.x * side * randf_range(0.5, 1.4)

func chaff_active() -> bool:
	return _chaff_t > 0.0

## Chaff is a cloud, not a light. It hangs where it was dropped and slows to the
## airspeed of the air around it almost at once, so it works by putting a bigger
## radar return behind you than you are.
func drop_chaff() -> void:
	if chaff <= 0 or _chaff_cd > 0.0:
		return
	_chaff_cd = 0.45
	_chaff_t = 4.2                      # a cloud lingers longer than a flare burns
	chaff_salvo += 1
	var n: int = mini(8, chaff)
	chaff -= n
	var b := global_transform.basis
	for i in n:
		var c := Decoys.Chaff.new()
		var side: float = -1.0 if i % 2 == 0 else 1.0
		c.vel = linear_velocity * 0.35 + b.x * side * randf_range(3.0, 9.0) \
			+ b.y * -randf_range(2.0, 6.0)
		get_tree().current_scene.add_child(c)
		c.global_position = global_position + b.z * (2.0 + float(i) * 0.3) \
			+ b.y * -0.5 + b.x * side * randf_range(0.4, 1.2)

## Both dispensers at once, which is what you actually do when something is
## coming at you and you do not yet know what is guiding it.
func dispense_all() -> void:
	drop_flare()
	drop_chaff()

## Flares, and chaff as well when a radar round is actually coming: what is
## shouldered at a low helicopter is a heat seeker, and chaff dumped over a
## town draws off the radar rockets fired into it -- your own side's included.
func counter_incoming() -> void:
	drop_flare()
	for m in get_tree().get_nodes_in_group("missiles"):
		if m is Missile and (m as Missile).target == self and not (m as Missile).dead \
				and (m as Missile).seeker() == "radar":
			drop_chaff()
			return

## The last round a warning was raised for, so the warning can say what it
## is after the round has broken off or been decoyed.
var warned_by: Missile = null

## Radars tracking this aircraft: who, what kind of thing it is, and until
## when the mark holds -- each shooter renews it while it keeps tracking. Before
## a launch there was nothing to tell you that you were being tracked; the
## first warning was the missile.
var _spikes := {}
const SPIKE_HOLD_MS := 1800

## A radar on `by` is tracking this aircraft.
func spike(by: Node) -> void:
	if by == null or not is_instance_valid(by):
		return
	var what := "SAM"
	if by is Aircraft:
		what = "FIGHTER" if not bool((by as Aircraft).spec.get("rotary", false)) else "HELICOPTER"
	elif by is Ship:
		what = "SHIP"
	_spikes[by.get_instance_id()] = [what, Time.get_ticks_msec() + SPIKE_HOLD_MS]

## The things tracking this aircraft now, for the map to mark.
func spiking_nodes() -> Array:
	var out: Array = []
	var now: int = Time.get_ticks_msec()
	for k in _spikes.keys():
		var n: Object = instance_from_id(int(k))
		if int((_spikes[k] as Array)[1]) >= now and is_instance_valid(n) and n is Node3D:
			out.append(n)
	return out

## The kinds of radar tracking this aircraft now, nothing if none.
func spiked_by() -> PackedStringArray:
	var out := PackedStringArray()
	var now: int = Time.get_ticks_msec()
	for k in _spikes.keys():
		var e: Array = _spikes[k]
		if int(e[1]) < now or not is_instance_valid(instance_from_id(int(k))):
			_spikes.erase(k)
		elif not out.has(String(e[0])):
			out.append(String(e[0]))
	return out

func warn_missile() -> void:
	missile_warn = 2.0

func radar_cross_section() -> float:
	return _rcs

func _damage(amount: float, _cause := "") -> void:
	if not alive:
		return
	health -= amount
	if health <= 0.0:
		explode()

## Parked on the ground with nobody in it, nothing running and not moving:
## held where it stands instead of a whole flight model, wheels and all, every
## tick of the match for an aeroplane that is going nowhere -- three of them
## on the ramp under a moon shot were a third of its physics. Let go the moment
## anybody gets in, the engine is started or it is hit. Not on a carrier's
## deck: she moves, and a held aeroplane would be left behind in the air.
var _air_rest := 0.0
var _air_held := false
const AIR_REST_AFTER := 2.0

func _rest_on_ramp(delta: float) -> void:
	var may: bool = get("active") == false and get("unattended") != true and on_ground \
		and throttle <= 0.0 and cat_state == "" and not ghost
	if may and not _air_held:
		var p: Vector3 = global_position
		var ground: float = Sim.height_at(p.x, p.z)
		may = ground > Sim.sea_surface(p.x, p.z) and p.y - ground < 8.0
	if _air_held:
		if not may or not freeze:
			_air_held = false
			_air_rest = 0.0
			freeze = false
		return
	if may and linear_velocity.length_squared() < 0.0025 and angular_velocity.length_squared() < 0.0004:
		_air_rest += delta
		if _air_rest > AIR_REST_AFTER:
			_air_held = true
			freeze = true
	else:
		_air_rest = 0.0

func wake_from_rest() -> void:
	_air_rest = 0.0
	if _air_held:
		_air_held = false
		freeze = false

## Who hit it last, if he is still about, and with what: whose it is when it comes down.
var last_by: Node = null:
	get:
		return last_by if is_instance_valid(last_by) else null
var last_cause := ""

func take_hit(amount: float, from: Node = null) -> void:
	wake_from_rest()
	if is_instance_valid(from):
		last_by = from
		last_cause = KillFeed.weapon_of(from)
		if has_meta(&"net_by"):
			remove_meta(&"net_by")
	# A ghost is a picture of an aircraft somebody else is simulating; it has no
	# authority over its own state. Report the hit and let the owner apply it,
	# or the shooter watches a kill that never happened.
	if ghost and Sim.net != null and Sim.net.active:
		Sim.net.report_damage(self, amount, from if is_instance_valid(from) else null)
		return
	# a solid hit is as likely to remove a control surface as it is to kill you
	# -- but not a rifle round's worth: a hole is not a wing gone
	var chance: float = clampf(amount / 90.0, 0.0, 0.85) if amount >= 4.0 else 0.0
	if amount > 55.0 or randf() < chance:
		break_part(a_part())
	_damage(amount)

## One of the parts still on it, the most fragile first.
func a_part() -> String:
	var order := ["canard_l", "canard_r", "stab_l", "stab_r", "fin_l", "fin_r",
		"canopy", "wing_l", "wing_r"]
	var avail: Array = []
	for id in order:
		if not lost.has(id) and _model.get("parts", {}).has(id):
			avail.append(id)
	if avail.is_empty():
		return ""
	# weight the tails and canopy well above the wings
	for i in avail.size():
		if randf() < 0.55:
			return avail[i]
	return avail[avail.size() - 1]

## Detach a part: it becomes tumbling debris and the airframe pays for it.
## A named piece of the model, or null if it has been shot off. `_model` keeps
## its entry after `break_part` reparents the node away and the debris is later
## freed, so a plain cast raises — and the raise takes the rest of the animation
## with it, every frame, for as long as the aeroplane exists. Measured on an
## aircraft that had lost its canopy.
func _part(id: String) -> Node3D:
	if not _model.has(id):
		return null
	var n = _model[id]
	return n as Node3D if is_instance_valid(n) else null

func break_part(id: String) -> void:
	if id == "" or lost.has(id):
		return
	var parts: Dictionary = _model.get("parts", {})
	if not parts.has(id):
		return
	var node: Node3D = parts[id]
	if not is_instance_valid(node):
		return
	lost[id] = true
	# its far self has all its parts, and always will have
	(_model["far"] as FarModel).hold()
	var xf := node.global_transform
	node.get_parent().remove_child(node)
	# (`get_velocity`: a picture of somebody else's has no speed of its own)
	AirframeDebris.throw(get_tree().current_scene, node, xf, global_position, get_velocity(),
		Vector3.ZERO if ghost else angular_velocity, 8.0, id.begins_with("wing"))
	Effects.dust(get_tree().current_scene, xf.origin, 2.4)
	Sfx.play_at(get_tree().current_scene, "thump", xf.origin, -6.0, 1.5)
	# drop any control surface that lived on the part
	match id:
		"wing_l", "wing_r":
			var side := -1.0 if id == "wing_l" else 1.0
			# what was hung on it went with it: its engines' thrust, the
			# stores on its pylons, the light on its tip
			var props: Array = _model.get("props", [])
			var gone_props := 0
			for pr in props:
				if is_instance_valid(pr) and node.is_ancestor_of(pr):
					gone_props += 1
			if not props.is_empty() and gone_props > 0:
				_pen_thrust = maxf(_pen_thrust - float(gone_props) / float(props.size()), 0.0)
			for st in stores:
				if is_instance_valid(st["node"]) and node.is_ancestor_of(st["node"]):
					st["gone"] = true
			var tip_light: int = 0 if id == "wing_l" else 1
			if tip_light < _nav.size() and is_instance_valid(_nav[tip_light]):
				(_nav[tip_light] as Node3D).visible = false
			_pen_lift = maxf(_pen_lift - 0.42, 0.16)
			_pen_roll_bias += -side * 0.42
			_pen_drag += 0.055
			_pen_roll_auth *= 0.45
			for a in _ailerons.duplicate():
				if signf(float(a["side"])) == signf(side):
					_shed(a["node"])
					_ailerons.erase(a)
			if _flaps.size() > 0:
				_shed(_flaps.pop_back())
		"canard_l", "canard_r":
			_pen_pitch *= 0.72
			_pen_drag += 0.008
		"stab_l", "stab_r":
			_pen_pitch *= 0.5
			_pen_drag += 0.012
			if id == "stab_l":
				_stab_l = null
			else:
				_stab_r = null
		"fin_l", "fin_r":
			_pen_yaw *= 0.5
			_pen_drag += 0.010
			if _rudders.size() > 0:
				_shed(_rudders.pop_back())
		"canopy":
			_pen_drag += 0.014
			canopy_open = false
			canopy_anim = 0.0
	if is_instance_valid(self):
		_report_part(id)

func _shed(node: Node3D) -> void:
	if not is_instance_valid(node):
		return
	(_model["far"] as FarModel).hold()
	var xf := node.global_transform
	node.get_parent().remove_child(node)
	AirframeDebris.throw(get_tree().current_scene, node, xf, global_position, get_velocity(),
		Vector3.ZERO if ghost else angular_velocity, 6.0, false)

func _report_part(id: String) -> void:
	if not is_in_group("player"):
		return
	var pretty: String = {"canard_l": "left canard", "canard_r": "right canard",
		"wing_l": "left wing", "wing_r": "right wing", "stab_l": "left stabilator",
		"stab_r": "right stabilator", "fin_l": "left fin", "fin_r": "right fin",
		"canopy": "canopy"}.get(id, id)
	Sim.report("%s gone" % pretty, Sim.Ev.BAD)

# ------------------------------------------------------------- the airframe
## Points along the airframe to test against the ground and what stands on
## it, in the aircraft's own frame: [where, how far round it counts, part].
## The part is "" for the fuselage -- hitting anything with that is the end of
## it -- or the wing the point is on, which is torn off instead.
##
## The whole aircraft was one ball half its span across, asked about only at
## its middle: a transport's wing went through a hangar or a block of flats
## untouched if the middle was clear, or the whole aeroplane blew up from a
## ball twenty metres round that the wings did not fill; and a wingtip put
## into the ground in a bank was not noticed at all.
var _frame_pts: Array = []
var _frame_far := 0.0             # the furthest any of it is from the middle

func _frame_points() -> Array:
	if not _frame_pts.is_empty():
		return _frame_pts
	var sh: Dictionary = spec.get("shape", {})
	# the fuselage: down its middle, as fat as it is there
	for sec in sh.get("sections", []):
		var r: float = minf(float(sec[1]), float(sec[2])) * 0.8
		# [where, reach for buildings, part, on the ground, how far down its
		# belly is from the middle -- the section's own half height]
		_frame_pts.append([Vector3(0.0, float(sec[3]), float(sec[0])), maxf(r, 0.4), "", true,
			float(sec[2])])
		# and its lower corners, so that on the ground it has some width to
		# stand on: down its middle alone it rolled over like a log
		for cs in [-1.0, 1.0]:
			_frame_pts.append([Vector3(cs * float(sec[1]) * 0.7, float(sec[3]) - float(sec[2]) * 0.7,
				float(sec[0])), 0.3, "", true, 0.0])
	# each wing from root to tip, down the middle of its chord
	var w: Dictionary = sh.get("wing", {})
	var poly: Array = w.get("poly", [])
	var parts: Dictionary = _model.get("parts", {})
	if poly.size() >= 4:
		var root := Vector2(float(poly[0].x), (float(poly[0].y) + float(poly[poly.size() - 1].y)) * 0.5)
		var tip := Vector2(float(poly[1].x), (float(poly[1].y) + float(poly[2].y)) * 0.5)
		var wy: float = float(w.get("y", 0.0))
		for side in [1.0, -1.0]:
			var id: String = "wing_r" if side > 0.0 else "wing_l"
			if not parts.has(id):
				continue
			for k in range(1, 6):
				var f: float = float(k) / 5.0
				var q: Vector2 = root.lerp(tip, f)
				_frame_pts.append([Vector3(q.x * side, wy, q.y), 0.6, id, true, 0.25])
	var winged := false
	for fp in _frame_pts:
		winged = winged or String(fp[2]) != ""
		_frame_far = maxf(_frame_far, (fp[0] as Vector3).length() + float(fp[4]))
	if not winged:
		# no wing to lose -- a helicopter's rotor, a missile carrier: the
		# whole span round the middle, as it always was
		# (for buildings only: on the ground it would float on its rotor disc)
		_frame_pts.append([Vector3.ZERO, float(spec.get("span", 12.0)) * 0.5, "", false, 0.0])
	return _frame_pts

## The airframe, point by point, against the ground and everything standing on
## it. The fuselage into anything is a crash; a wing into it is a wing gone,
## torn off where it hit, and the rest flies on -- or does not -- without it.
func _structure_strike(xf: Transform3D, vel: Vector3) -> void:
	var sc := Scenery.current
	for fp in _frame_points():
		var part: String = fp[2]
		if part != "" and lost.has(part):
			continue
		var at: Vector3 = xf * (fp[0] as Vector3)
		var r: float = fp[1]
		# the ground is `_hull_contacts`: something to slide on, not a wall
		var hit_id: int = Obstacles.hit(at, r)
		if hit_id < 0:
			continue
		var pv: Vector3 = vel + angular_velocity.cross(at - xf.origin)
		var speed: float = pv.length()
		if hit_id >= 0 and is_instance_valid(sc):
			TownSet.fell_towers(Obstacles.centre_of(hit_id), maxf(r * 4.0, 8.0), false)
			sc.damage_area(Obstacles.centre_of(hit_id), maxf(r * 4.0, 8.0), false, true)
		if part == "":
			_impact(maxf(speed, 30.0))
			return
		if speed < 4.0:
			# touching, not hitting: a wingtip resting on a hangar door
			continue
		if speed < 12.0:
			_damage(10.0, "scrape")
			continue
		Effects.dust(get_tree().current_scene, at, 4.0)
		break_part(part)
		_damage(clampf(speed * 0.5, 15.0, 60.0), "wing strike")
		return

## Into the ground this fast at a fuselage point, square to it, is a crash.
## Slower than that it lands on its belly and slides.
const HULL_CRASH_VN := 11.0
## A wing put into the ground this fast is torn off; so is one dug in more
## than `WING_DIG` deep while moving along at more than `WING_DIG_SPEED` -- the
## start of a cartwheel. Less than that it scrapes: a low wing on a belly
## landing rocks down onto its tip, and that is all.
const WING_TEAR_VN := 12.0
const WING_DIG := 1.0
const WING_DIG_SPEED := 40.0
var _scrape_fx := 0.0

## The airframe against the ground, the way the wheels are (`_gear_forces`):
## each point along the fuselage and the wings that is down in it is pushed
## back out, and drags along it. The underside of the fuselage slides on the
## belly, a wingtip scrapes, the tail strikes on a rotation too steep -- and
## only a real blow into the ground is the end of the aircraft, or of a wing.
func _hull_contacts(state: PhysicsDirectBodyState3D) -> int:
	var xf := state.transform
	var points: Array = _frame_points()
	# None of it can be down where the ground under its middle is further off
	# than any slope could make up over its own length -- unless there is a
	# deck beside it, a ship's or a bridge's, for a wing to come down on. Asked
	# whatever the height, an airliner at ten kilometres looked up the ground
	# and every bridge under thirty points of itself every step.
	if agl > _frame_far * 4.0 and not Sim.deck_near(xf.origin.x, xf.origin.z, _frame_far):
		return 0
	var com := xf.origin + xf.basis * center_of_mass
	var hits := 0
	var worst_slide := 0.0
	var down := -xf.basis.y
	for fp in points:
		if not bool(fp[3]):
			continue
		var part: String = fp[2]
		if part != "" and lost.has(part):
			continue
		# the underside of the section round the point, or a wing's skin
		var reach: float = float(fp[4])
		var wp: Vector3 = xf * (fp[0] as Vector3) + down * reach
		var g: float = maxf(Sim.height_at(wp.x, wp.z), Sim.roads.bridge_floor(wp.x, wp.z, wp.y))
		var pen: float = g - wp.y
		if pen <= 0.0:
			continue
		hits += 1
		var n: Vector3 = Sim.normal_at(wp.x, wp.z)
		var arm := wp - com
		var pv := state.linear_velocity + state.angular_velocity.cross(arm)
		var vn: float = pv.dot(n)
		var vt: Vector3 = pv - n * vn
		var slide: float = vt.length()
		if part == "" and -vn > HULL_CRASH_VN:
			_impact(-vn + slide * 0.1)
			return hits
		if part != "" and (-vn > WING_TEAR_VN or (pen > WING_DIG and slide > WING_DIG_SPEED)):
			Effects.dust(get_tree().current_scene, wp, 4.0)
			break_part(part)
			_damage(clampf(slide * 0.3, 10.0, 40.0), "wing strike")
			continue
		pen = minf(pen, 0.8)
		var k: float = mass * 9.81 * 2.5 / 0.3
		var c: float = 1.0 * sqrt(k * mass / 4.0)
		var fn: float = clampf(k * pen - c * vn, 0.0, mass * 9.81 * 6.0)
		var f := n * fn
		# skin on the ground slides, it does not roll
		if slide > 0.05:
			var mu: float = 0.6 * Sim.surface_grip(wp.x, wp.z)
			f -= vt / slide * minf(mu * fn, slide * mass * 0.5)
		state.apply_force(f, arm)
		if slide > worst_slide:
			worst_slide = slide
		if slide > 3.0:
			_scrape_fx -= state.step
			if _scrape_fx <= 0.0:
				_scrape_fx = 0.12
				Effects.dust(get_tree().current_scene, Vector3(wp.x, g, wp.z), 1.6)
	# the skin wearing through, once for the airframe however much of it is
	# down: point by point, a belly slide cost it twenty a second
	if worst_slide > 3.0:
		_damage(state.step * clampf(worst_slide * 0.03, 0.2, 2.5), "scrape")
	return hits

## Above this there is nothing to hit: the tallest mast on the map plus the
## span of the biggest thing that can fly into it.
const OBSTACLE_CEILING := 220.0

func _impact(speed: float) -> void:
	if Sim.debug_weapons:
		print("[impact] %s at %.0f m/s, agl=%.0f alive=%s" % [name, speed, agl, str(alive)])
	if speed > 12.0:
		explode()
	else:
		_damage(35.0, "scrape")

## Grey-out and red-out. Tolerance is not a hard wall: vision goes at a rate
## set by how far over you are, and comes back slower than it went, which is
## why a series of hard pulls costs more than one long one.
const G_TOL := 5.5               # sustained +Gz a strained pilot in a suit holds
const G_TOL_NEG := -1.8
func _g_physiology(dt: float) -> void:
	# Square the overage rather than scaling it linearly. A pilot in a suit
	# holding a good strain sits at six g more or less indefinitely and loses
	# sight at nine in a few seconds, and only a quadratic gives you both: a
	# linear rate that greys you out at nine also greys you out at six.
	var over := g_load - G_TOL
	if over > 0.0:
		g_strain = clampf(g_strain + over * over * dt * 0.030, 0.0, 1.0)
	else:
		g_strain = clampf(g_strain - dt * 0.42, 0.0, 1.0)
	# negative g has far less headroom and arrives much faster
	var under := G_TOL_NEG - g_load
	if under > 0.0:
		g_red = clampf(g_red + under * under * dt * 0.35, 0.0, 1.0)
	else:
		g_red = clampf(g_red - dt * 0.60, 0.0, 1.0)
	g_peak = maxf(g_peak, g_load)
	g_min = minf(g_min, g_load)

func is_alive() -> bool:
	return alive and not crew_dead

# ------------------------------------------------------------------ crew
## The people in it: {node, alive}. The first is whoever sits at the eye.
var crew: Array = []
## Everyone at the controls is dead: the aeroplane flies on with nobody
## flying it until it hits something.
var crew_dead := false
## And how it does that, and how it comes down in the end.
var last: LastFlight = null
var _crew_shown := true
var seat_empty := false
## The seats after the first: shown while anyone is aboard, not only while
## somebody is in the left seat.
var _second_shown := true
var _eye_view := false
var _died_sent := false

## The camera is in the seat: the man in it is not drawn, or the view is
## the inside of his head.
func set_eye_view(on: bool) -> void:
	if on == _eye_view:
		return
	_eye_view = on
	_refresh_crew()

## What the pilot has his hands on, and his instruments: made the first time
## somebody is near enough to see them, and worked while they are.
var controls: FlightControls = null
func _work_controls(delta: float) -> void:
	if not _model.has("controls_at"):
		return
	var eye: Camera3D = get_viewport().get_camera_3d()
	var near: bool = _eye_view or (eye != null and visible \
		and eye.global_position.distance_squared_to(to_global(cockpit_offset())) < FlightControls.NEAR * FlightControls.NEAR)
	if controls == null:
		if not near:
			return
		controls = FlightControls.make(self, _model["controls_at"])
		(_model["root"] as Node3D).add_child(controls)
	if not is_instance_valid(controls):
		return
	controls.visible = near
	if near:
		controls.update(delta, _eye_view and _crew_shown)

func _refresh_crew() -> void:
	var bow: Variant = _model.get("bow", null)
	if is_instance_valid(bow) and bow is Node3D:
		(bow as Node3D).visible = _eye_view
	for i in crew.size():
		var n: Node3D = crew[i]["node"] as Node3D
		if is_instance_valid(n):
			n.visible = (_crew_shown if i == 0 else _second_shown) and not (i == 0 and _eye_view)

## Where along `from`-`to` it first passes through one of the crew still
## alive, as (fraction, index); x is -1 if it misses them all.
func crew_cross(from: Vector3, to: Vector3) -> Vector2:
	if crew.is_empty() or not (_crew_shown or _second_shown):
		return Vector2(-1.0, -1.0)
	# the left seat is empty while its pilot is up and about
	return FlightDeck.crew_cross(self, crew, from, to, [] if _crew_shown else [0])

## One of the crew hit. A ghost's crew belong to whoever is flying it: the
## round is told to them as a kill on the aeroplane, which is what it is.
func hit_crew(idx: int, at: Vector3, by: Node = null) -> void:
	if idx < 0 or idx >= crew.size() or not bool(crew[idx]["alive"]) or not alive:
		return
	if ghost and Sim.net != null and Sim.net.active:
		Sim.net.report_damage(self, health + 50.0, by if is_instance_valid(by) else null)
		return
	crew[idx]["alive"] = false
	FlightDeck.slump(crew[idx]["node"] as Node3D)
	Effects.blood(get_tree().current_scene, at)
	for c in crew:
		if bool(c["alive"]):
			return
	_lose_crew(by)

func _lose_crew(by: Node) -> void:
	crew_dead = true
	ap_mode = ""
	last = LastFlight.new(self)
	last.lose_hands()
	if Sim.debug_weapons:
		print("[crew] %s: nobody left at the controls (by %s)" % [name, str(by.name) if is_instance_valid(by) else "-"])
	if not _died_sent:
		_died_sent = true
		died.emit(self)

## Knocked out by an EMP (`Killstreaks.emp_burst`): engines, controls and
## the crew's instruments all dead, and it comes down.
var emp_dead := false

func emp_kill(by: Node = null) -> void:
	if ghost or not alive or emp_dead:
		return
	emp_dead = true
	throttle = 0.0
	_lose_crew(by)

## Its pilot has gone out of it in his seat (`Crew.eject`), and it is none the
## worse for that but for the canopy and the seat.
var abandoned := false
var _left_t := 0.0
## Which way it rolls off once there is nobody to stop it.
var _left_side := 1.0

## Left by its pilot. The canopy goes and the seat comes out of it, which is
## handed back for him to ride (null: it has none), and it flies on with a free
## stick and nobody aboard until it meets the ground. It used to blow up under
## him.
func abandon() -> Node3D:
	if not alive or abandoned:
		return null
	abandoned = true
	crew_dead = true
	ap_mode = ""
	auto_level = false
	_left_side = 1.0 if randf() < 0.5 else -1.0
	if "active" in self:
		set(&"active", false)
	if "hover_hold" in self:
		set(&"hover_hold", false)
	# (what is asked of the player's own is not asked of this any more)
	remove_from_group("player")
	break_part("canopy")
	var seat: Node3D = null
	var fittings: Array = _model.get("cockpit_parts", [])
	for n in fittings:
		if is_instance_valid(n) and String((n as Node).name).begins_with("Seat"):
			seat = n
	if seat != null:
		(_model["far"] as FarModel).hold()
		fittings.erase(seat)
		seat.get_parent().remove_child(seat)
	# it is lost to him from here, whatever it does next
	if not ghost and not _died_sent:
		_died_sent = true
		died.emit(self)
	return seat

## Nobody flying it: it goes as a dead man has it (`LastFlight`), or as its pilot left it
## when he got out.
func _limp(delta: float) -> void:
	if abandoned and not bool(spec.get("rotary", false)):
		# A free stick, and the flight computers still in: on the way it was
		# going, a hair out of trim, more and more as nobody puts it right.
		_left_t += delta
		var out: float = 0.004 * (1.0 + _left_t * 0.05)
		in_pitch = move_toward(in_pitch, -out * 0.5, delta * 2.0)
		in_roll = move_toward(in_roll, out * _left_side, delta * 2.0)
		in_yaw = move_toward(in_yaw, 0.0, delta * 2.0)
		return
	if last == null:
		last = LastFlight.new(self)
		last.lose_hands()
	last.fly(delta)

## What a shooter should lead. For a ghost the rigid body's own velocity is
## whatever the physics server derived from the last teleport, which is noise;
## the replicated value is the real one.
func get_velocity() -> Vector3:
	if ghost:
		return get_meta("net_vel", Vector3.ZERO)
	return linear_velocity

## What goes out on it as it comes apart: its lights, and the vapour off its wings. A wreck's
## moving parts are not worked any more, so what was on at that moment stayed on -- the
## reheat too, which burned at full stretch all the way to the ground (`LastFlight.fall`).
func put_out() -> void:
	set_nav_lights(false)
	_update_aero_fx()
	draw_engines(0.0)

## Where the fire comes out of it, its z the way it goes: the tail end of an engine, or the
## exhausts over the back of a helicopter.
func tail_pipe() -> Transform3D:
	var at := Transform3D(global_basis.orthonormalized(), global_position)
	if not _ab.is_empty() and is_instance_valid(_ab[0]):
		at.origin = (_ab[0] as Node3D).global_position
	elif bool(spec.get("rotary", false)):
		at.origin = to_global(Vector3(0.0, bounds.end.y * 0.6, 0.0))
	else:
		at.origin = to_global(Vector3(0.0, 0.0, bounds.end.z * 0.8))
	return at

## Everything a destroyed aeroplane *looks* like, with none of the consequences.
## A ghost of somebody else's aircraft has to come apart and burn on this screen
## too — otherwise a jet you have just shot down goes still and stays whole —
## but it must not emit `died`, which is what scores the kill and would score it
## once on every machine in the session.
func wreck_visuals() -> void:
	spill_hold()
	Effects.explosion(get_tree().current_scene, global_position, 14.0)
	# (one or two of them now, and the others on the way down)
	for i in randi_range(1, 2):
		break_part(a_part())
	last = LastFlight.new(self)
	last.break_up()
	var burn_trail := Effects.trail_particles(Color(0.35, 0.33, 0.32), 4.0, 40)
	burn_trail.lifetime = 3.2
	burn_trail.emitting = true
	add_child(burn_trail)
	var embers := Effects.ember_particles(Color(1.0, 0.55, 0.18), 2.2, 26)
	embers.emitting = true
	add_child(embers)

## Everyone in the hold out into the world before the aircraft goes, at the
## speed it was going. They were its children, so they went with the wreck:
## the man riding in the back was deleted along with it, and another player's
## figure left the network layer holding a freed object -- "Trying to assign
## invalid previously freed instance" on the next packet about him.
func spill_hold() -> void:
	if not has_hold():
		return
	var h: Node3D = hold_node()
	if h == null or not is_instance_valid(h):
		return
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene == null:
		return
	for c in h.get_children():
		if c is Walker:
			(c as Walker).exit_frame(scene)
		elif c is Pilot:
			var xf: Transform3D = (c as Node3D).global_transform
			h.remove_child(c)
			scene.add_child(c)
			(c as Node3D).global_transform = Transform3D(Basis(Vector3.UP,
				xf.basis.get_euler().y), xf.origin)

## `with_pilot` throws a body clear as the aeroplane comes apart. An ejection
## has already taken the pilot out under a canopy, and leaving this on gave two
## of them: a ragdoll falling next to the man the player is now flying.
func explode(with_pilot := true) -> void:
	if not alive:
		return
	alive = false
	wrecked = true
	health = 0.0
	wreck_visuals()
	# nobody aboard a drone to throw clear, nor anyone alive in this one
	if not with_pilot or bool(spec.get("unmanned", false)) or crew_dead:
		if not _died_sent:
			_died_sent = true
			died.emit(self)
		return
	Ragdoll.thrown_clear(get_tree().current_scene, Transform3D(global_transform.basis, global_transform * cockpit_offset()),
		linear_velocity * 0.35 + Vector3(0, 6.0, 0))
	if not _died_sent:
		_died_sent = true
		died.emit(self)

