class_name CarGuns
extends Node
## Shooting from a car.
##
## Whoever drives can put a pistol out of his window -- the trigger, where the
## view is pointing -- or through the windscreen, which goes the first time.
## He cannot shoot back across himself through the far side of the car.
##
## Whoever sits beside him leans out of the window on his own side and
## shoots, on his own, at the nearest of the other side he can see: a
## passenger in the player's car fights for him, and the man beside a police
## driver leans out at whoever they are chasing.
##
## A car was something to drive and nothing more: the man in it could not
## fire a shot until he got out.

const DRIVER_KIT := "pistol"
const RIDER_KIT := "smg"
## How far out of the window a man leaning out is, from where he sits.
const LEAN_OUT := 0.55
const LEAN_UP := 0.22
## How far a passenger will shoot, and how often he looks for somebody to.
const RIDER_REACH := 70.0
const LOOK_EVERY := 0.4

var tank: Tank
## The driver's pistol: rounds in it, and spare magazines.
var ammo := 17
var mags := 6
var _cd := 0.0
var _reload := 0.0
var _screen_gone := false
var _driver_lean := 0.0

var rider_kit := RIDER_KIT
var _rider_target: Node3D = null
var _rider_look := 0.0
var _rider_cd := 0.0
var _rider_burst := 0
var _rider_lean := 0.0
var _rider_ammo := 30
var _rider_reload := 0.0
var _rider_err := Vector3.ZERO
## How well the passenger shoots: his spread is multiplied by this.
var rider_skill := 1.0
var rider_dmg := 1.0
var _rest: Array = []           # each seat's figure as it sits

var shots := 0
var rider_shots := 0

func _init(t: Tank) -> void:
	tank = t
	name = "CarGuns"

func _ready() -> void:
	for c in tank.crew:
		var n: Node3D = c["node"]
		_rest.append(n.transform if is_instance_valid(n) else Transform3D.IDENTITY)
		var parts := {}
		if is_instance_valid(n):
			for nm in UPPER_PARTS:
				var u: Node3D = n.get_node_or_null(nm) as Node3D
				if u != null:
					parts[nm] = u.transform
		_upper_rest.append(parts)

## What of a seated figure is his upper body, which leans out of the window
## over his hips -- his legs stay where they are, in the footwell, and do not
## go out through the door with him.
const UPPER_PARTS := ["Body", "HeadPivot"]
var _upper_rest: Array = []

## Seat `i`'s upper body to `upper` (about his hips, in his own frame).
func _set_upper(i: int, upper: Transform3D) -> void:
	var n: Node3D = tank.crew[i]["node"]
	n.transform = _rest[i]
	n.set_meta("upper", upper)
	var parts: Dictionary = _upper_rest[i]
	for nm in parts:
		var u: Node3D = n.get_node_or_null(nm) as Node3D
		if u != null:
			u.transform = upper * (parts[nm] as Transform3D)

## Which side of the car seat `i` is on: +1 right, -1 left.
func _side(i: int) -> float:
	if i >= _rest.size():
		return 1.0
	return signf((_rest[i] as Transform3D).origin.x + 1e-4)

func _dims() -> Dictionary:
	return StreetCars.dims(String(VehicleSpec.KINDS.get(tank.kind, {}).get("style", "saloon")))

## Where a man in seat `i` leaning out of his window has his weapon, in the
## car's frame.
func _window_point(i: int) -> Vector3:
	var d: Dictionary = _dims()
	var s: float = _side(i)
	var z: float = (_rest[i] as Transform3D).origin.z - 0.15 if i < _rest.size() else 0.0
	return Vector3(s * (float(d["w"]) * 0.5 + LEAN_OUT * 0.6), float(d["belt"]) + LEAN_UP + 0.15, z)

## Can a round from seat `i`'s window go along `dir` (world) without passing
## through the car? Out of his own side, and not back across the roof.
func _clear_from(i: int, dir: Vector3) -> bool:
	var l: Vector3 = tank.global_transform.basis.inverse() * dir
	return l.x * _side(i) > -0.05 and l.y < 0.75

# ------------------------------------------------------------------ driver
## The player's trigger, from `Tank._drive_input`: `held` is the button down.
func player_fire(held: bool, tapped: bool, delta: float) -> void:
	_cd = maxf(_cd - delta, 0.0)
	_driver_lean = maxf(_driver_lean - delta, 0.0)
	# on the sights: out of his window with it, one hand on the wheel
	var aiming: bool = Sim.held(&"ads") and not tank.crew_dead
	ads_k = move_toward(ads_k, 1.0 if aiming else 0.0, delta * 4.0)
	if aiming:
		_drv_up = 1.2
		_driver_lean = maxf(_driver_lean, 0.6 * ads_k)
	if _reload > 0.0:
		_reload -= delta
		if _reload <= 0.0:
			ammo = 17
		return
	if Sim.tapped(&"reload") and ammo < 17 and mags > 0:
		_start_reload()
		return
	if not (tapped or held) or _cd > 0.0:
		return
	if not tapped:
		# a pistol: one round a pull
		return
	if ammo <= 0:
		if mags > 0:
			_start_reload()
		return
	var cam: Camera3D = tank.cam
	if cam == null:
		return
	var look: Vector3 = -cam.global_transform.basis.z
	var reach: float = Firearm.sight_range(cam.global_position, look, 400.0)
	var aim_at: Vector3 = cam.global_position + look * maxf(reach, 4.0)
	var g: Dictionary = Firearm.spec(DRIVER_KIT)
	var muzzle: Vector3
	var dir: Vector3
	# through the windscreen when it is ahead; out of his window otherwise
	var lfwd: Vector3 = tank.global_transform.basis.inverse() * look
	if lfwd.z < -0.8 and ads_k < 0.5:
		var d: Dictionary = _dims()
		var at_l := Vector3((_rest[0] as Transform3D).origin.x * 0.6,
			float(d["belt"]) + 0.08, float(d["ws0"]) - 0.12)
		muzzle = tank.global_transform * at_l
		dir = (aim_at - muzzle).normalized()
		if not _screen_gone and tank.damage_fx != null:
			_screen_gone = true
			tank.damage_fx.shatter_nearest(at_l + Vector3(0, 0.3, 0.3))
	else:
		muzzle = tank.global_transform * _window_point(0)
		dir = (aim_at - muzzle).normalized()
		if not _clear_from(0, dir):
			Sim.report("can't shoot across the car", Sim.Ev.INFO)
			_cd = 0.4
			return
		_driver_lean = 0.6
	# out of the weapon in his hand, where it is up
	var rig_m: Vector3 = _rig_muzzle(0)
	if rig_m != Vector3.INF:
		muzzle = rig_m
		dir = (aim_at - muzzle).normalized()
	_drv_up = 1.5
	_kick(0)
	_cd = float(g["cd"])
	ammo -= 1
	shots += 1
	# one hand, and the other on the wheel: worse than on his feet
	var spread: float = float(g["hip"]) * 1.6 + absf(tank.speed) * 0.0007
	var world: Node = tank.get_tree().current_scene
	Firearm.fire(world, tank, tank.team, g, muzzle, dir, spread, 1.0, false, tank.linear_velocity,
		_barrel(0))

func _start_reload() -> void:
	mags -= 1
	_reload = float(Firearm.spec(DRIVER_KIT)["reload"]) * 1.3
	Sim.report("reloading", Sim.Ev.INFO)

# --------------------------------------------------------------- passenger
func _process(delta: float) -> void:
	if not tank.alive:
		_lean(1, 0.0, delta, Vector3.ZERO)
		for i in _rigs:
			_put_down(i)
		return
	_rider(delta)
	_show_driver_lean(delta)
	_pose_rigs()

func _rider(delta: float) -> void:
	if player_seat == 1:
		return
	var have: bool = not tank.freeze and tank.passengers >= 1 and tank.crew.size() > 1 \
		and bool(tank.crew[1]["alive"]) and (tank.occupied or tank.ai or tank.driven)
	if not have:
		_rider_target = null
		_lean(1, 0.0, delta, Vector3.ZERO)
		return
	_rider_look -= delta
	_rider_cd = maxf(_rider_cd - delta, 0.0)
	if _rider_look <= 0.0:
		_rider_look = LOOK_EVERY
		_rider_target = _pick_target()
	var t: Node3D = _rider_target
	if t == null or not is_instance_valid(t):
		_lean(1, 0.0, delta, Vector3.ZERO)
		return
	var aim_at: Vector3 = _aim_point(t)
	var muzzle: Vector3 = tank.global_transform * _window_point(1)
	var dir: Vector3 = (aim_at - muzzle).normalized()
	if not _clear_from(1, dir):
		_lean(1, 0.0, delta, Vector3.ZERO)
		return
	_lean(1, 1.0, delta, dir)
	if _rider_lean < 0.8:
		return
	if _rider_reload > 0.0:
		_rider_reload -= delta
		if _rider_reload <= 0.0:
			_rider_ammo = int(Firearm.spec(rider_kit)["mag"])
		return
	if _rider_cd > 0.0:
		return
	var g: Dictionary = Firearm.spec(rider_kit)
	if _rider_burst <= 0:
		# a burst, and a breath before the next
		_rider_burst = randi_range(3, 6)
		_rider_cd = randf_range(0.5, 1.1)
		_rider_err = Vector3(randfn(0, 1), randfn(0, 0.5), randfn(0, 1))
		return
	_rider_burst -= 1
	_rider_cd = float(g["cd"])
	_rider_ammo -= 1
	if _rider_ammo <= 0:
		_rider_reload = float(g["reload"])
	rider_shots += 1
	# from a moving car at a moving car: wild, and worse the faster it is all
	# going
	var rel: float = (tank.linear_velocity - _vel_of(t)).length()
	var spread: float = (float(g["hip"]) * 1.2 + 0.012 + rel * 0.0009) * rider_skill
	var d2: float = muzzle.distance_to(aim_at)
	var off: Vector3 = _rider_err * d2 * 0.02 * rider_skill
	var rig_m: Vector3 = _rig_muzzle(1)
	if rig_m != Vector3.INF:
		muzzle = rig_m
	dir = (aim_at + off - muzzle).normalized()
	_kick(1)
	var world: Node = tank.get_tree().current_scene
	Firearm.fire(world, tank, tank.team, g, muzzle, dir, spread, rider_dmg, false, tank.linear_velocity,
		_barrel(1))

func _vel_of(n: Node3D) -> Vector3:
	if n is RigidBody3D:
		return (n as RigidBody3D).linear_velocity
	if "vel" in n:
		return n.get("vel")
	return Vector3.ZERO

## Where to put the rounds: the middle of a car, a man's chest -- and ahead of
## it by as far as it goes while they are on their way.
func _aim_point(t: Node3D) -> Vector3:
	var p: Vector3 = t.global_position + Vector3(0, 1.0 if t is Tank else 1.2, 0)
	var g: Dictionary = Firearm.spec(rider_kit)
	var tof: float = tank.global_position.distance_to(p) / maxf(float(g["muzzle"]), 100.0)
	return p + (_vel_of(t) - tank.linear_velocity) * tof

func _pick_target() -> Node3D:
	Sim.hit_scan()
	var here: Vector3 = tank.global_transform * _window_point(1)
	var best: Node3D = null
	var best_d := RIDER_REACH
	for pass_i in 2:
		var pos: PackedVector3Array = Sim.hit_pos if pass_i == 0 else Sim.man_pos
		var whose: PackedInt32Array = Sim.hit_team if pass_i == 0 else Sim.man_team
		var nodes: Array = Sim.hit_nodes if pass_i == 0 else Sim.man_nodes
		for i in pos.size():
			if whose[i] == tank.team or whose[i] < 0:
				continue
			var n: Variant = nodes[i]
			if not is_instance_valid(n) or n == tank or n is Aircraft or n is Quadcopter:
				continue
			if (n as Node).has_method("is_alive") and not n.is_alive():
				continue
			# nothing parked: a car nobody is in is nobody's
			if n is Tank and not ((n as Tank).occupied or (n as Tank).ai or (n as Tank).driven):
				continue
			var d: float = here.distance_to(pos[i])
			if d >= best_d:
				continue
			var at: Vector3 = pos[i] + Vector3(0, 1.0, 0)
			if not _clear_from(1, (at - here).normalized()):
				continue
			if not Firearm.can_see(here, at):
				continue
			best_d = d
			best = n
	return best

## Seat `i`'s figure out of the window by `want` (0 sat, 1 leaning out),
## turned towards `dir`.
func _lean(i: int, want: float, delta: float, dir: Vector3) -> void:
	if i >= tank.crew.size() or i >= _rest.size():
		return
	var n: Node3D = tank.crew[i]["node"]
	if not is_instance_valid(n) or not bool(tank.crew[i]["alive"]):
		return
	var cur: float = _rider_lean if i == 1 else _driver_lean
	cur = move_toward(cur, want, delta * 3.0)
	if i == 1 and dir != Vector3.ZERO:
		_rider_dir = dir
	if i == 1:
		_rider_lean = cur
	if cur <= 0.001:
		_set_upper(i, Transform3D.IDENTITY)
		return
	_set_upper(i, _lean_xf(i, cur, dir))

## His upper body leaning out by `k` over his hips, turned (as far as a man
## turns at the waist) to `dir`.
func _lean_xf(i: int, k: float, dir: Vector3) -> Transform3D:
	var s: float = _side(i)
	var roll := Basis(Vector3(0, 0, 1), -s * deg_to_rad(44.0) * k)
	var yaw := Basis.IDENTITY
	if dir != Vector3.ZERO:
		var l: Vector3 = (tank.global_transform.basis * (_rest[i] as Transform3D).basis).inverse() * dir
		var a: float = clampf(atan2(-l.x, -l.z), -1.3, 1.3)
		yaw = Basis(Vector3.UP, a * k)
	return Transform3D(yaw * roll, Vector3(s * LEAN_OUT * 0.75, LEAN_UP * 0.9, 0.0) * k)

func _show_driver_lean(_delta: float) -> void:
	# the player's own body is not drawn from his seat; from outside, the
	# driver's figure comes out of the window as he shoots
	if tank.crew.is_empty() or not is_instance_valid(tank.crew[0]["node"]):
		return
	var k: float = clampf(_driver_lean / 0.3, 0.0, 1.0) * 0.6
	_set_upper(0, _lean_xf(0, k, _last_dir[0]) if k > 0.001 else Transform3D.IDENTITY)


# ------------------------------------------------------- the player beside
## Which seat the player is in: 0 at the wheel, 1 beside it.
var player_seat := 0
## His own weapon out of the passenger's window: rounds in it, and spare.
var p_ammo := -1
var p_spare := 0
var _p_cd := 0.0
var _p_reload := 0.0
var _p_lean := 0.0
var p_shots := 0
## How the driver goes when the player is not driving: along the road ahead.
const CRUISE := 16.0

func _player_kit() -> Dictionary:
	var w: Node = tank.get_tree().current_scene.get("walker") if tank.is_inside_tree() else null
	if w != null and is_instance_valid(w) and w.has_method("gun_spec"):
		var g: Dictionary = w.gun_spec()
		# nothing over the shoulder that will not go through a car window
		if not g.get("launcher", false) and not g.has("rocket") and int(g.get("pellets", 1)) >= 1 \
				and String(g.get("id", "")) not in ["law", "stinger", "at", "aa", "mortar", "gl"]:
			return g
	return Firearm.spec("carbine")

## Over into the other seat, or back to the wheel. Somebody takes the wheel
## from him: in a race the course's own driver, otherwise one who keeps to
## the road ahead.
func swap_seat() -> void:
	if tank.crew.size() < 2:
		return
	player_seat = 1 - player_seat
	var race: Node = tank.get_tree().current_scene.get("race") if tank.is_inside_tree() else null
	if race != null and is_instance_valid(race) and race.get("me") == tank:
		race.set("autopilot", player_seat == 1)
		if player_seat == 1:
			for r in race.get("racers"):
				if r["tank"] == tank:
					r["skill"] = 0.88
					r["stuck"] = 0.0
					r["lost"] = 0.0
	if player_seat == 1:
		var g: Dictionary = _player_kit()
		if p_ammo < 0:
			p_ammo = int(g["mag"])
			p_spare = int(g["mag"]) * 4
		Sim.report("in the passenger seat: somebody else is driving. Trigger to shoot out of the window; J to take the wheel back", Sim.Ev.INFO)
	else:
		Sim.report("back at the wheel", Sim.Ev.INFO)
	tank._show_crew()

## Where his eyes are from the passenger seat: in it, and out of the window
## as far as he is leaning.
## Where his eyes are at the wheel: in his seat, and out of his window as
## far as he is on the sights.
func driver_eye() -> Vector3:
	var out: Vector3 = _window_point(0) + Vector3(0, 0.22, 0.05)
	return tank.eye_local.lerp(out, ads_k * 0.85)

func passenger_eye() -> Vector3:
	var e: Vector3 = tank.eye_local
	e.x = -e.x
	var out: Vector3 = _window_point(1) + Vector3(0, 0.25, 0)
	return e.lerp(out, _p_lean)

## Off the road by more than half its width is off it: driving the way the
## road goes, from a fan of headings ahead, the one that stays on it.
func cruise(_delta: float) -> void:
	var race: Node = tank.get_tree().current_scene.get("race")
	if race != null and is_instance_valid(race) and race.get("me") == tank:
		return           # the race's driver has it
	var xf: Transform3D = tank.global_transform
	var fwd: Vector3 = -xf.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var v: float = tank.linear_velocity.length()
	var look: float = clampf(v * 1.2, 12.0, 35.0)
	var best_a := 0.0
	var best := INF
	for k in range(-8, 9):
		var a: float = deg_to_rad(float(k) * 6.0)
		var d: Vector3 = fwd.rotated(Vector3.UP, a)
		var p: Vector3 = xf.origin + d * look
		var rd: float = Sim.roads.road_distance(p.x, p.z) if Sim.roads != null else 0.0
		var cost: float = rd + absf(a) * 3.0
		if cost < best:
			best = cost
			best_a = a
	# + is to the left about up; the car's steer wants + right
	tank.in_steer = clampf(-best_a * 2.2, -1.0, 1.0)
	var want: float = CRUISE * clampf(1.0 - absf(best_a) * 1.2, 0.4, 1.0)
	var top: float = tank.top_speed()
	tank.in_throttle = clampf((want - v) / 5.0 + want / maxf(top, 1.0), 0.0, 1.0)
	tank.in_brake = v > want + 4.0
	if Sim.held(&"brakes"):
		# he can still tell the driver to stop
		tank.in_throttle = 0.0
		tank.in_brake = true

## The trigger from the passenger seat: lean out, and his own weapon.
func passenger_fire(held: bool, tapped: bool, delta: float) -> void:
	_p_cd = maxf(_p_cd - delta, 0.0)
	var aiming: bool = held or Sim.held(&"ads")
	_p_lean = move_toward(_p_lean, 1.0 if aiming else 0.0, delta * 4.0)
	ads_k = move_toward(ads_k, 1.0 if Sim.held(&"ads") else 0.0, delta * 4.0)
	var cam: Camera3D = tank.cam
	var look: Vector3 = -cam.global_transform.basis.z if cam != null else -tank.global_transform.basis.z
	# his figure out of the window with him, from outside
	_lean(1, _p_lean, delta, look)
	_rider_lean = _p_lean
	var g: Dictionary = _player_kit()
	if _p_reload > 0.0:
		_p_reload -= delta
		if _p_reload <= 0.0:
			var take: int = mini(int(g["mag"]), p_spare)
			p_spare -= take
			p_ammo = take
		return
	if Sim.tapped(&"reload") and p_ammo < int(g["mag"]) and p_spare > 0:
		_p_reload = float(g["reload"])
		return
	var auto: bool = bool(g.get("auto", false))
	if not (tapped or (auto and held)) or _p_cd > 0.0 or _p_lean < 0.85:
		return
	if p_ammo <= 0:
		if p_spare > 0:
			_p_reload = float(g["reload"])
			Sim.report("reloading", Sim.Ev.INFO)
		return
	var reach: float = Firearm.sight_range(cam.global_position, look, 600.0)
	var aim_at: Vector3 = cam.global_position + look * maxf(reach, 4.0)
	var muzzle: Vector3 = tank.global_transform * _window_point(1)
	var dir: Vector3 = (aim_at - muzzle).normalized()
	if not _clear_from(1, dir):
		_p_cd = 0.3
		Sim.report("can't shoot across the car", Sim.Ev.INFO)
		return
	var rig_m: Vector3 = _rig_muzzle(1)
	if rig_m != Vector3.INF:
		muzzle = rig_m
		dir = (aim_at - muzzle).normalized()
	_kick(1)
	_p_cd = float(g["cd"])
	p_ammo -= 1
	p_shots += 1
	var spread: float = float(g["hip"]) * 1.1 + absf(tank.speed) * 0.0005
	var world: Node = tank.get_tree().current_scene
	Firearm.fire(world, tank, tank.team, g, muzzle, dir, spread, 1.0, false, tank.linear_velocity,
		_barrel(1))


# ------------------------------------------------------------ in his hands
## A weapon in each seat's hands, with arms to it (`CarArms`), while it is up.
var _rigs := {}
var _rider_dir := Vector3.ZERO
## The player's weapon is up for this long yet, at the wheel.
var _drv_up := 0.0
## On the sights, 0 to 1: out of the window, the view along the weapon.
var ads_k := 0.0

func _kit_for(i: int) -> Dictionary:
	if tank.occupied and i == player_seat:
		return Firearm.spec(DRIVER_KIT) if i == 0 else _player_kit()
	return Firearm.spec(rider_kit if i == 1 else DRIVER_KIT)

## The player's own figure in the driver's seat (`Pilot`, built as he is on
## foot), made the first time he is seen there.
var _me: Pilot = null

## Shown in place of the seat's figure, or the seat's figure again.
func _own_body(fig: Node3D, on: bool) -> Pilot:
	if on and (_me == null or not is_instance_valid(_me)):
		_me = Pilot.new()
		_me.name = "Driver"
		_me.build(Pilot.SUIT, Pilot.HELMET, Color(0, 0, 0, 0), Look.mine())
		tank.add_child(_me)
	if _me != null and is_instance_valid(_me):
		_me.visible = on
		if on:
			_me.pose_seated()
			# his hips where the seat's figure has its own
			_me.position = fig.position - Vector3(0, _me.hips.position.y * _me.scale.y, 0)
			_me.rotation = fig.rotation
	for c in fig.get_children():
		if c is VisualInstance3D:
			(c as VisualInstance3D).visible = not on
	return _me

## The player's own hands on the wheel and the lever: true if drawn so.
func _drive_body(fig: Node3D, first := false) -> bool:
	var ck: CarCockpit = tank.cockpit as CarCockpit if tank.cockpit != null and is_instance_valid(tank.cockpit) else null
	if ck == null:
		return false
	var me: Pilot = _own_body(fig, true)
	# from his own eyes: his body, not the inside of his head
	if me.get_meta("first", false) != first:
		me.set_meta("first", first)
		me.set_head_visible(not first)
	var xf: Transform3D = tank.global_transform
	var tg: Array = ck.hand_targets()
	var fr: Array = ck.grip_frames()
	var grips: Array = []
	var axes: Array = []
	var radii: Array = []
	var palms: Array = []
	for h in 2:
		var f: Array = fr[h]
		grips.append(xf * (tg[h] as Vector3))
		axes.append(xf.basis * (f[0] as Vector3))
		radii.append(float(f[1]))
		palms.append(xf.basis * (f[2] as Vector3))
	me.pose_driving(grips, axes, radii, palms)
	return true

## Seat `i`'s arms, made the first time they are wanted.
func _rig(i: int) -> CarArms:
	var r: CarArms = _rigs.get(i, null)
	if r != null and is_instance_valid(r):
		return r
	var fig: Node3D = tank.crew[i]["node"]
	r = CarArms.new()
	r.setup(fig.get_meta("sleeve", null), fig.get_meta("glove", null))
	tank.add_child(r)
	_rigs[i] = r
	return r

func _rig_muzzle(i: int) -> Vector3:
	var r: CarArms = _rigs.get(i, null)
	if r == null or not is_instance_valid(r):
		return Vector3.INF
	return r.muzzle_world()

## What the flash of seat `i`'s weapon goes with: the weapon, where it is out,
## and the car itself where there is none to be seen.
func _barrel(i: int) -> Node3D:
	return (_rigs[i] as CarArms).muzzle if _rig_muzzle(i) != Vector3.INF else tank as Node3D

func _kick(i: int) -> void:
	var r: CarArms = _rigs.get(i, null)
	if r != null and is_instance_valid(r):
		r.kick = 1.0

func _put_down(i: int) -> void:
	var r: CarArms = _rigs.get(i, null)
	if r != null and is_instance_valid(r):
		r.visible = false

## How far each seat's hands are from where they rest to the weapon, 0 to 1.
var _up := [0.0, 0.0]
var _last_dir := [Vector3.ZERO, Vector3.ZERO]

## Which way seat `i` has his weapon pointed, or ZERO when it is not up.
func _aim_dir(i: int) -> Vector3:
	if tank.occupied and i == player_seat:
		var up: bool = (_drv_up > 0.0 or ads_k > 0.05) if i == 0 else _p_lean > 0.05
		if up and tank.cam != null:
			return -tank.cam.global_transform.basis.z
		return Vector3.ZERO
	if i == 1 and _rider_lean > 0.05:
		return _rider_dir
	return Vector3.ZERO

## The hands to the weapon and back, on the game's clock.
func _physics_process(delta: float) -> void:
	for i in 2:
		_up[i] = move_toward(_up[i], 1.0 if _aim_dir(i) != Vector3.ZERO else 0.0, delta * 5.0)
	_drv_up = maxf(_drv_up - delta, 0.0)

## Every seat's arms, every frame: drawn wherever the man is -- his figure
## shown, or the player in his own seat looking out of his own eyes -- with
## his hands at rest (the wheel, the lever, his lap) or on his weapon, and
## the one eased into the other.
func _pose_rigs() -> void:
	for i in mini(tank.crew.size(), 2):
		var fig: Node3D = tank.crew[i]["node"]
		if not is_instance_valid(fig) or not fig.has_meta("hand_rest"):
			continue
		var mine: bool = tank.occupied and i == player_seat
		var first: bool = mine and tank.gunner and tank.cam != null and tank.cam.current
		var shown: bool = (fig.visible or first) and bool(tank.crew[i]["alive"])
		if not shown:
			_put_down(i)
			if i == 0:
				_own_body(fig, false)
			continue
		# the player at the wheel, seen from outside: himself, as he is on foot
		# (`Look.mine`), his hands round the wheel and on the lever -- until a
		# weapon comes up, which the seat's rig holds
		if i == 0:
			if mine and _up[0] <= 0.01 and _drive_body(fig, first):
				_put_down(0)
				continue
			_own_body(fig, false)
		var r: CarArms = _rig(i)
		r.visible = true
		var dir: Vector3 = _aim_dir(i)
		# going down, it goes down from where it was pointed
		if dir != Vector3.ZERO:
			_last_dir[i] = dir
		dir = _last_dir[i]
		var k: float = smoothstep(0.0, 1.0, _up[i])
		if dir == Vector3.ZERO:
			k = 0.0
		# at rest: the driver's on the wheel and the lever, the other's in his lap
		var rest: Array = []
		if i == 0 and tank.cockpit != null and is_instance_valid(tank.cockpit):
			rest = (tank.cockpit as CarCockpit).hand_targets()
		else:
			# a wheel in front of a driver; a passenger's in his lap
			for hs in [-1.0, 1.0]:
				var lp: Vector3 = Vector3(hs * 0.17, 0.40, -0.40) if i == 0 else Vector3(hs * 0.11, 0.10, -0.30)
				rest.append(fig.transform * lp)
		# in first person his shoulders go with his eyes, wherever his head is
		# -- in the seat or out of the window -- so what is held at his eye
		# is in reach of them
		var shoulders: Array = []
		if first:
			var inv0: Transform3D = tank.global_transform.affine_inverse()
			var eb: Basis = (inv0.basis * tank.cam.global_transform.basis).orthonormalized()
			var flat_b := Basis(Vector3.UP, atan2(-(eb * Vector3.FORWARD).x, -(eb * Vector3.FORWARD).z))
			var ep: Vector3 = inv0 * tank.cam.global_position
			for hs in [-1.0, 1.0]:
				shoulders.append(ep + flat_b * Vector3(hs * 0.19, -0.24, 0.10))
		if k <= 0.001:
			r.pose(fig, rest, Transform3D.IDENTITY, false, shoulders)
			continue
		r.hold(_kit_for(i))
		var inv: Transform3D = tank.global_transform.affine_inverse()
		var ld: Vector3 = (inv.basis * dir).normalized()
		var side: float = _side(i)
		var gun_xf: Transform3D
		if first:
			# from his own eyes: held out in front, and up into the line of
			# sight on the sights
			var cb: Basis = (inv.basis * tank.cam.global_transform.basis).orthonormalized()
			var ce: Vector3 = inv * tank.cam.global_position
			var one: bool = r.one_handed()
			var hip := Vector3(0.11 * side, -0.19, -0.42 if one else -0.30)
			var sight := Vector3(0.0, -float(r.gun.get("sight", 0.07)), -0.46 if one else -0.24)
			gun_xf = Transform3D(cb, ce + cb * hip.lerp(sight, ads_k))
		else:
			# from outside: out in front of him as he leans, along the aim
			var up_xf: Transform3D = fig.transform * (fig.get_meta("upper", Transform3D.IDENTITY) as Transform3D)
			var at: Vector3 = up_xf * Vector3(0.06 * side, 0.42, -0.36)
			gun_xf = Transform3D(Basis.looking_at(ld, Vector3.UP), at)
		# from the lap up to it: the weapon comes up with the hands
		var low: Vector3 = (rest[0] + rest[1]) * 0.5
		gun_xf.origin = low.lerp(gun_xf.origin, k)
		# the trigger hand: the outboard one on a pistol at the wheel -- the
		# other stays on the wheel -- the right on anything in both hands
		var one_h: bool = r.one_handed()
		var trig_side: float = side if one_h else 1.0
		var hands: Array = []
		for h in 2:
			var hs: float = -1.0 if h == 0 else 1.0
			var on_gun: Vector3
			if hs == trig_side:
				on_gun = r.grip_at(gun_xf, true, hs)
			elif i == 0 and one_h:
				on_gun = rest[h]          # driving with it
			else:
				on_gun = r.grip_at(gun_xf, false, hs)
			hands.append((rest[h] as Vector3).lerp(on_gun, k))
		r.pose(fig, hands, gun_xf, k > 0.35, shoulders)
