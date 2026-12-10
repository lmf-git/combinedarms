class_name LandingCraft
extends Node3D
## The small craft an amphibious ship carries in her well (`AmphibShip`), and
## that you can take out of her: an air cushion landing craft, which rides on
## its cushion over water and land alike -- out of a dry well over the gate,
## across the sea and up the beach -- and an assault boat, which floats and
## does not, so it leaves the well only once the ship has ballasted down and
## the sea has come in over the floor.
##
## Moved by hand rather than by a physics body: where it is is worked out
## each tick from what is under it -- the sea (`Sim.sea_surface`), the ground,
## the floors in the field (`Obstacles.floor_under`), the well's floor among
## them -- and what is beside it is the walls of the field, which stop it. In
## the well it is carried by the ship (`Vessel.RIDERS`), and steamed off with
## her if nobody takes it out.

signal dismount_requested()

const KINDS := {
	"hover": {
		"name": "Air cushion landing craft", "len": 24.0, "beam": 13.4, "height": 2.2,
		# on its skirt: how high the cushion holds it over whatever is under it
		"cushion": 1.1, "draught": 0.0, "speed": 21.0, "accel": 3.0, "turn": 0.55,
		"side_grip": 0.6, "hover": true,
	},
	"boat": {
		"name": "Assault boat", "len": 11.0, "beam": 3.4, "height": 1.4,
		"cushion": 0.0, "draught": 0.55, "speed": 16.0, "accel": 3.6, "turn": 0.9,
		"side_grip": 3.0, "hover": false,
	},
}
const RIDERS_GROUP := "landing_craft"

var kind := "boat"
## Whose it is. Without one a hull counts it hostile -- "no team" is how a
## shore target is told -- and our own destroyer shelled the craft in the
## well, and whoever was walking about in the ship round them.
var team := 0
var spec: Dictionary = {}
var occupied := false
var alive := true
var heading := 0.0
var vel := Vector3.ZERO
var throttle := 0.0
var steer := 0.0
## On its cushion (a hover craft with its fans lit), afloat, or aground.
var lifted := false
var afloat := false
var cam: Camera3D
var aim_yaw := 0.0
var aim_pitch := deg_to_rad(-12.0)
var home: Node3D = null
var _fans: Array = []
var _skirt: MeshInstance3D = null

func setup(k: String, at: Vector3, hdg: float, ship: Node3D = null) -> void:
	kind = k if KINDS.has(k) else "boat"
	spec = KINDS[kind]
	heading = hdg
	home = ship
	global_transform = Transform3D(Basis(Vector3.UP, heading), at)
	_build()
	_settle(0.0, true)
	add_to_group(RIDERS_GROUP)
	add_to_group("boardable")
	add_to_group("hittable")
	cam = Camera3D.new()
	cam.far = 40000.0
	cam.fov = 66.0
	add_child(cam)
	process_physics_priority = -20

func display_name() -> String:
	return String(spec.get("name", "Craft"))

func is_alive() -> bool:
	return alive

func hit_radius() -> float:
	return float(spec["len"]) * 0.5

func has_gun() -> bool:
	return false

func take_hit(_amount: float, _from: Node = null) -> void:
	pass

## How far a man is from getting in: from its side, not its middle.
func hull_distance(p: Vector3) -> float:
	var l: Vector3 = global_transform.affine_inverse() * p
	var hx: float = float(spec["beam"]) * 0.5
	var hz: float = float(spec["len"]) * 0.5
	var dx: float = maxf(absf(l.x) - hx, 0.0)
	var dz: float = maxf(absf(l.z) - hz, 0.0)
	var dy: float = maxf(absf(l.y - 1.0) - 2.5, 0.0)
	return Vector3(dx, dy, dz).length()

## Where it lies in the ship whose well it is in, and its heading against
## hers: carried in her frame from one tick to the next, so that as she heaves,
## turns and is moved with the chart it stays where it was in her, rather
## than being shifted after her each time and drifting.
var _ride_l := Vector3.INF
var _ride_h := 0.0

## Carried by the ship it is in, as everything aboard her is.
func frame_shift(xf: Transform3D) -> void:
	global_transform = xf * global_transform
	vel = xf.basis * vel
	heading = wrapf(heading + xf.basis.get_euler().y, -PI, PI)

func mount(on: bool) -> void:
	occupied = on
	if on:
		cam.current = true
		aim_yaw = heading
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		throttle = 0.0
		steer = 0.0

## Where a man is put down getting out: on whatever is beside it, or on it.
func step_off_point() -> Vector3:
	var hx: float = float(spec["beam"]) * 0.5 + 1.2
	for sx in [-1.0, 1.0]:
		var p: Vector3 = global_transform * Vector3(sx * hx, 1.5, 0.0)
		var fl: float = Obstacles.floor_under(p.x, p.z, p.y + 1.0)
		if fl > Sim.sea_surface(p.x, p.z) + 0.1 and fl > p.y - 4.0:
			return Vector3(p.x, fl + 0.2, p.z)
	# nothing dry beside it: on its deck, aft
	return global_transform * Vector3(0.0, float(spec["height"]) * 0.5 + 0.3,
		float(spec["len"]) * 0.3)

func _unhandled_input(e: InputEvent) -> void:
	if not occupied:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := Sim.mouse_rel(e as InputEventMouseMotion)
		aim_yaw -= mm.x * 0.003
		aim_pitch = clampf(aim_pitch - mm.y * 0.0022, deg_to_rad(-60.0), deg_to_rad(30.0))

# ------------------------------------------------------------------ moving
func _physics_process(delta: float) -> void:
	if spec.is_empty():
		return
	if occupied:
		var t := Sim.strength(&"pitch_down") - Sim.strength(&"pitch_up")
		throttle = clampf(t, -0.5, 1.0)
		steer = Sim.strength(&"roll_right") - Sim.strength(&"roll_left")
		if Sim.tapped(&"interact"):
			dismount_requested.emit()
	var v: Vessel = home as Vessel if is_instance_valid(home) else null
	if v != null and _ride_l != Vector3.INF:
		var p: Vector3 = v.frame * _ride_l
		heading = wrapf(v.heading + _ride_h, -PI, PI)
		global_transform = Transform3D(Basis(Vector3.UP, heading), p)
	_drive(delta)
	_settle(delta, false)
	if v != null and v.aboard(global_position):
		_ride_l = v.local(global_position)
		_ride_h = heading - v.heading
	else:
		_ride_l = Vector3.INF
	if occupied:
		_camera()
	for f in _fans:
		if is_instance_valid(f):
			(f as Node3D).rotation.z += delta * (6.0 + 30.0 * absf(throttle)) * (1.0 if lifted else 0.0)

## Thrust and turn: a hover craft goes where its fans push it and skids
## round its turns; a boat grips the water. Aground, a boat goes nowhere.
func _drive(delta: float) -> void:
	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	var side := Vector3(cos(heading), 0.0, -sin(heading))
	var flat := Vector3(vel.x, 0.0, vel.z)
	var moving: bool = lifted or afloat
	var spd: float = flat.dot(fwd)
	if moving:
		var want: float = throttle * float(spec["speed"])
		flat += fwd * clampf(want - spd, -1.0, 1.0) * float(spec["accel"]) * delta
		var rate: float = float(spec["turn"]) * clampf(0.25 + absf(spd) / 6.0, 0.25, 1.0)
		heading = wrapf(heading - steer * rate * delta * (1.0 if spd >= -0.5 else -1.0), -PI, PI)
		# sideways: a boat's hull takes it out, a cushion hardly at all
		flat -= side * flat.dot(side) * clampf(float(spec["side_grip"]) * delta, 0.0, 1.0)
		flat *= 1.0 - 0.06 * delta
	else:
		flat = flat.move_toward(Vector3.ZERO, 6.0 * delta)
	var step: Vector3 = flat * delta
	var was: Vector3 = global_position
	var to: Vector3 = was + step
	if step.length_squared() > 1e-8 and _blocked(to, heading):
		# into a wall: stop against it, keep what runs along it
		var along: Vector3 = Vector3(step.x, 0.0, 0.0)
		if not _blocked(was + along, heading):
			to = was + along
			flat.z = 0.0
		else:
			along = Vector3(0.0, 0.0, step.z)
			if not _blocked(was + along, heading):
				to = was + along
				flat.x = 0.0
			else:
				to = was
				flat = Vector3.ZERO
	vel = Vector3(flat.x, vel.y, flat.z)
	global_transform = Transform3D(Basis(Vector3.UP, heading), Vector3(to.x, global_position.y, to.z))

## Whether the craft standing at `p` turned to `hdg` would be inside a wall.
func _blocked(p: Vector3, hdg: float) -> bool:
	var b := Basis(Vector3.UP, hdg)
	var hx: float = float(spec["beam"]) * 0.5 - 0.2
	var hz: float = float(spec["len"]) * 0.5 - 0.2
	var y: float = p.y + float(spec["height"]) * 0.5
	for c in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(-hx, hz), Vector2(hx, hz),
			Vector2(-hx, 0.0), Vector2(hx, 0.0), Vector2(0.0, -hz), Vector2(0.0, hz)]:
		var q: Vector3 = Vector3(p.x, y, p.z) + b * Vector3(c.x, 0.0, c.y)
		if Obstacles.blocks(q, 0.25) >= 0:
			return true
	return false

## Height: on the cushion over the highest of the sea and the ground under
## its skirt; a boat afloat on the sea where there is water enough under it,
## and on the ground where there is not.
func _settle(delta: float, snap: bool) -> void:
	var p: Vector3 = global_position
	var water: float = Sim.sea_surface(p.x, p.z)
	var ground: float = _ground_under(p)
	var want: float
	if bool(spec["hover"]):
		lifted = true
		afloat = water > ground
		want = maxf(water, ground) + float(spec["cushion"])
	else:
		afloat = water - ground > float(spec["draught"]) + 0.1
		lifted = false
		want = water - float(spec["draught"]) if afloat else ground
	if snap:
		vel.y = 0.0
		global_position = Vector3(p.x, want, p.z)
		return
	# held to it like a float on a spring, and falling to it under gravity
	var y: float = p.y
	if y > want + 0.05:
		vel.y -= 9.81 * delta
	else:
		vel.y = lerpf(vel.y, (want - y) * 4.0, clampf(6.0 * delta, 0.0, 1.0))
	y = maxf(y + vel.y * delta, ground)
	if y < want - 0.6:
		y = want - 0.6
	global_position = Vector3(p.x, y, p.z)

## The ground under it: the highest floor in the field under its middle and
## its ends, below where it rides, or the land.
func _ground_under(p: Vector3) -> float:
	var top: float = p.y + 1.6
	var g: float = Sim.height_under(p.x, top, p.z)
	var hz: float = float(spec["len"]) * 0.4
	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	for off in [0.0, -hz, hz]:
		var q: Vector3 = p + fwd * off
		g = maxf(g, Obstacles.floor_under(q.x, q.z, top))
	return g

func _camera() -> void:
	var eye: Vector3 = global_position + Vector3(0.0, float(spec["height"]) + 1.5, 0.0)
	var back := Vector3(sin(aim_yaw) * cos(aim_pitch), -sin(aim_pitch), cos(aim_yaw) * cos(aim_pitch))
	var reach: float = float(spec["len"]) * 1.3 + 6.0
	cam.global_position = eye + back * reach
	cam.look_at(eye, Vector3.UP)

# ----------------------------------------------------------------- drawing
func _build() -> void:
	var grey := MeshKit.panelled(Color(0.36, 0.38, 0.37), 0.75, 0.15, 1.4)
	var dark := MeshKit.mat(Color(0.12, 0.12, 0.13), 0.85, 0.05)
	var rubber := MeshKit.mat(Color(0.07, 0.07, 0.08), 0.95, 0.0)
	var glass := MeshKit.mat(Color(0.25, 0.3, 0.32), 0.1, 0.5)
	var L: float = spec["len"]
	var B: float = spec["beam"]
	if kind == "hover":
		# the skirt: a fat rubber bag right round it, the deck on top, the
		# cargo well down its middle with ramps at either end
		var sk := MeshKit.begin()
		var rings: Array = []
		for k in 9:
			var z: float = lerpf(-L * 0.5, L * 0.5, float(k) / 8.0)
			var r: PackedVector3Array = MeshKit.ring(B * 0.5, 0.75, 0.45, z, 3.2, 16)
			rings.append(r)
		MeshKit.loft(sk, rings, Vector3(0, 0.45, 0), true, true, false, Callable(), true)
		_skirt = MeshKit.mi(MeshKit.finish(sk, rubber), "Skirt")
		add_child(_skirt)
		var st := MeshKit.begin()
		MeshKit.box(st, Vector3(B - 1.0, 0.4, L - 1.0), Vector3(0, 1.3, 0))
		for sx in [-1.0, 1.0]:
			# the side structures, with the engines in them, either side of
			# the well
			MeshKit.box(st, Vector3(2.4, 1.6, L - 4.0), Vector3(sx * (B * 0.5 - 1.7), 2.3, 1.0))
		# ramps, bow and stern, folded up
		MeshKit.box(st, Vector3(B - 6.0, 1.8, 0.3), Vector3(0, 2.3, -L * 0.5 + 0.8))
		MeshKit.box(st, Vector3(B - 6.0, 1.2, 0.3), Vector3(0, 2.0, L * 0.5 - 0.8))
		add_child(MeshKit.mi(MeshKit.finish(st, grey), "Hull"))
		# the pilot house, forward on the starboard side structure
		var ph := MeshKit.begin()
		MeshKit.box(ph, Vector3(2.2, 1.8, 3.2), Vector3(B * 0.5 - 1.7, 4.0, -L * 0.5 + 4.5))
		add_child(MeshKit.mi(MeshKit.finish(ph, grey), "PilotHouse"))
		var gl := MeshKit.begin()
		MeshKit.box(gl, Vector3(2.0, 0.6, 0.05), Vector3(B * 0.5 - 1.7, 4.4, -L * 0.5 + 2.88))
		add_child(MeshKit.mi(MeshKit.finish(gl, glass), "Glass"))
		# the two big ducted propellers aft, and their rudders
		for sx in [-1.0, 1.0]:
			var duct := MeshKit.begin()
			var dr: Array = [MeshKit.ring(2.3, 2.3, 0.0, -0.6, 2.0, 20), MeshKit.ring(2.3, 2.3, 0.0, 0.6, 2.0, 20)]
			MeshKit.loft(duct, dr, Vector3.ZERO, false, false)
			MeshKit.loft(duct, dr, Vector3.ZERO, false, false, true)
			var dn := MeshKit.mi(MeshKit.finish(duct, grey), "Duct")
			dn.position = Vector3(sx * 3.4, 4.4, L * 0.5 - 1.4)
			add_child(dn)
			var fan := Node3D.new()
			fan.position = dn.position
			var fst := MeshKit.begin()
			for b in 4:
				var a: float = TAU * b / 4.0
				MeshKit.box(fst, Vector3(0.35, 2.0, 0.08), Vector3(cos(a + PI * 0.5) * 1.05, sin(a + PI * 0.5) * 1.05, 0))
			var fm := MeshKit.mi(MeshKit.finish(fst, dark), "Fan")
			fm.rotation.z = 0.0
			fan.add_child(fm)
			add_child(fan)
			_fans.append(fan)
			var rud := MeshKit.begin()
			for rx in [-0.8, 0.8]:
				MeshKit.box(rud, Vector3(0.12, 3.6, 1.0), Vector3(sx * 3.4 + rx, 4.4, L * 0.5 + 0.6))
			add_child(MeshKit.mi(MeshKit.finish(rud, grey), "Rudders"))
	else:
		# a planing hull: a vee wedge, a console amidships, an outboard pair
		var hull := MeshKit.begin()
		var rings2: Array = []
		for k in 7:
			var f: float = float(k) / 6.0
			var z: float = lerpf(-L * 0.5, L * 0.5, f)
			var hw: float = B * 0.5 * clampf(0.25 + f * 1.8, 0.0, 1.0)
			var deep: float = lerpf(0.2, 0.7, clampf(f * 1.5, 0.0, 1.0))
			var r := PackedVector3Array()
			r.append(Vector3(0.0, -deep, z))
			r.append(Vector3(hw * 0.9, -deep * 0.35, z))
			r.append(Vector3(hw, 0.9 - f * 0.1, z))
			r.append(Vector3(-hw, 0.9 - f * 0.1, z))
			r.append(Vector3(-hw * 0.9, -deep * 0.35, z))
			rings2.append(r)
		MeshKit.loft(hull, rings2, Vector3(0, 0.3, 0), true, true, false, Callable(), true)
		add_child(MeshKit.mi(MeshKit.finish(hull, grey), "Hull"))
		var tube := MeshKit.begin()
		for sx in [-1.0, 1.0]:
			MeshKit.box(tube, Vector3(0.5, 0.5, L * 0.85), Vector3(sx * (B * 0.5 - 0.1), 1.0, 0.4))
		add_child(MeshKit.mi(MeshKit.finish(tube, dark), "Tubes"))
		var con := MeshKit.begin()
		MeshKit.box(con, Vector3(1.2, 1.1, 1.0), Vector3(0.0, 1.45, -0.5))
		MeshKit.box(con, Vector3(1.4, 0.1, 1.6), Vector3(0.0, 2.6, 0.0))
		for px in [-0.6, 0.6]:
			MeshKit.box(con, Vector3(0.06, 1.2, 0.06), Vector3(px, 2.0, 0.7))
		MeshKit.box(con, Vector3(0.6, 1.3, 0.7), Vector3(-0.55, 0.9 + 0.6, L * 0.5 - 0.2))
		MeshKit.box(con, Vector3(0.6, 1.3, 0.7), Vector3(0.55, 0.9 + 0.6, L * 0.5 - 0.2))
		add_child(MeshKit.mi(MeshKit.finish(con, dark), "Console"))
