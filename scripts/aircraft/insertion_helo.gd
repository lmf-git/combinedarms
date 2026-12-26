class_name InsertionHelo
extends Node3D
## A utility helicopter flown by the script, not by anybody's hands: the ride
## in and the ride out of a boarding. It goes where it is sent (`go_to`), in
## the time it is given, leaning into the start and flaring at the end the way
## a helicopter has to, and hovers -- never quite still -- when it gets there.
##
## Its cabin is open both sides, with a fast rope at each door (`ropes`). The
## men in it are put where `seat` says, in its frame, every tick: see
## `Walker.ride` for the player, and `CampaignMission` for the rest.
##
## Nothing shoots at it and nothing collides with it; it is the stage the
## mission's first and last minutes are played on.

## The cabin floor is y = 0 in its frame; the nose is -z; the doors are at
## either side of it, x = +-CABIN_HALF.
const CABIN_HALF := 1.15
const ROTOR_R := 8.2

var vel := Vector3.ZERO
var heading := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _from_yaw := 0.0
var _to_yaw := 0.0
var _t := 0.0
var _span := 0.0
var _moving := false
var _age := 0.0
var _rotor: Node3D
var _tail_rotor: Node3D
var _ropes: Array = []
var _rope_len := 0.0
var _sound: AudioStreamPlayer3D
var _lean := Vector2.ZERO
## Flying station on something that moves -- a ship under way, turning: every
## place it is sent, and the way it is sent to face, is held in `ref`'s frame,
## so it hovers over the same spot of her deck while she steams on and comes
## round, and flies in to it however far she has gone. Her level frame, not
## her roll: a pilot holds station on the ship, not on her mast swinging.
## Null: places are places in the world.
var ref: Node3D = null

func _base() -> Transform3D:
	if not is_instance_valid(ref):
		return Transform3D.IDENTITY
	if ref is CargoShip:
		return (ref as CargoShip).level
	return ref.global_transform

func _base_yaw() -> float:
	var x: Vector3 = _base().basis.x
	return atan2(-x.z, x.x)

signal arrived()

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Before the men it carries: they are put in its cabin from where it is
	# this tick, not where it was the last.
	process_physics_priority = -20
	_build()
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = Sfx.get_clip("rotor")
	_sound.unit_size = 40.0
	_sound.max_distance = 3000.0
	_sound.volume_db = -2.0
	_sound.bus = &"Effects"
	add_child(_sound)
	_sound.play()

## Put it somewhere at once, facing `yaw`, already moving at `v`.
func place(at: Vector3, yaw: float, v := Vector3.ZERO) -> void:
	global_position = at
	heading = yaw
	vel = v
	_from = _base().affine_inverse() * at
	_to = _from
	_from_yaw = yaw - _base_yaw()
	_to_yaw = _from_yaw
	_moving = false
	rotation = Vector3(0.0, yaw, 0.0)

## Fly to `at`, facing `yaw` on arrival, taking `secs` over it: gathering
## speed, then flaring off the end of it. `arrived` when there.
func go_to(at: Vector3, yaw: float, secs: float) -> void:
	_from = _base().affine_inverse() * global_position
	_to = _base().affine_inverse() * at
	_from_yaw = heading - _base_yaw()
	_to_yaw = yaw - _base_yaw()
	_t = 0.0
	_span = maxf(secs, 0.5)
	_moving = true

func is_moving() -> bool:
	return _moving

## Where a man sits or crouches in it, in its frame: the door gunners' places
## and the cabin behind them. 0 and 1 are the starboard door, 2 and 3 port.
static func seat(i: int) -> Vector3:
	var side: float = 1.0 if i % 4 < 2 else -1.0
	var aft: float = 0.0 if i % 2 == 0 else 1.1
	return Vector3(side * (CABIN_HALF - 0.35), 0.0, -0.6 + aft)

## The top of a door's rope, in the world: 0 starboard, 1 port.
func rope_top(side: int) -> Vector3:
	return global_transform * Vector3((1.0 if side == 0 else -1.0) * (CABIN_HALF + 0.35), 1.9, -0.2)

## Throw the ropes out, `reach` metres long, or pull them back in (0).
func ropes(reach: float) -> void:
	_rope_len = reach
	for i in _ropes.size():
		var r: MeshInstance3D = _ropes[i]
		r.visible = reach > 0.1

func _physics_process(delta: float) -> void:
	_age += delta
	var was: Vector3 = global_position
	var want: Vector3
	if _moving:
		_t += delta
		var f: float = clampf(_t / _span, 0.0, 1.0)
		# speed builds up and comes off again: smootherstep, so it starts
		# and stops without a jolt
		var e: float = f * f * f * (f * (f * 6.0 - 15.0) + 10.0)
		want = _from.lerp(_to, e)
		heading = lerp_angle(_from_yaw, _to_yaw, clampf(f * 1.6, 0.0, 1.0)) + _base_yaw()
		if f >= 1.0:
			_moving = false
			arrived.emit()
	else:
		want = _to
		heading = _to_yaw + _base_yaw()
	# never quite still in the hover: the gusts, and a pilot working them
	var drift := Vector3(sin(_age * 0.7) * 0.35, sin(_age * 1.1) * 0.25, cos(_age * 0.5) * 0.3)
	var at: Vector3 = _base() * want + drift * (0.3 if _moving else 1.0)
	var new_vel: Vector3 = (at - was) / maxf(delta, 0.0001)
	var accel: Vector3 = (new_vel - vel) / maxf(delta, 0.0001)
	vel = new_vel
	# A helicopter goes where its rotor is tilted: nose down to go, nose up to
	# stop, a wing down into a turn. Read back off the acceleration.
	var b := Basis(Vector3.UP, heading)
	var fwd: Vector3 = -b.z
	var right: Vector3 = b.x
	var want_lean := Vector2(clampf(accel.dot(fwd) * 0.045, -0.35, 0.35),
		clampf(accel.dot(right) * 0.045, -0.3, 0.3))
	_lean = _lean.lerp(want_lean, clampf(delta * 3.0, 0.0, 1.0))
	global_transform = Transform3D(b * Basis(Vector3.RIGHT, -_lean.x) * Basis(Vector3.BACK, -_lean.y), at)
	if is_instance_valid(_rotor):
		_rotor.rotate_y(delta * 27.0)
	if is_instance_valid(_tail_rotor):
		_tail_rotor.rotate_x(delta * 70.0)
	# the ropes hang straight down from the doors whatever it is doing
	for i in _ropes.size():
		var r: MeshInstance3D = _ropes[i]
		if not r.visible:
			continue
		var top: Vector3 = rope_top(i)
		r.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, _rope_len, 1.0)),
			top - Vector3(0.0, _rope_len * 0.5, 0.0))

# ------------------------------------------------------------------- model
func _build() -> void:
	var paint := MeshKit.panelled(Color(0.13, 0.15, 0.13), 0.6, 0.2, 1.1)
	var dark := MeshKit.mat(Color(0.05, 0.05, 0.06), 0.6, 0.3)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.1, 0.14, 0.16, 0.55)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	var st := MeshKit.begin()
	# the cabin: floor, roof, the bulkhead to the cockpit and the back wall,
	# open both sides between them
	MeshKit.box(st, Vector3(CABIN_HALF * 2.0, 0.12, 3.6), Vector3(0, -0.06, -0.2))
	MeshKit.box(st, Vector3(CABIN_HALF * 2.0, 0.14, 3.6), Vector3(0, 1.93, -0.2))
	MeshKit.box(st, Vector3(CABIN_HALF * 2.0, 2.0, 0.1), Vector3(0, 0.95, 1.55))
	MeshKit.box(st, Vector3(CABIN_HALF * 2.0, 0.8, 0.1), Vector3(0, 1.55, -1.95))
	# the belly under it
	MeshKit.box(st, Vector3(CABIN_HALF * 2.0 - 0.2, 0.55, 4.2), Vector3(0, -0.4, -0.4))
	# door posts
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.12, 2.0, 0.14), Vector3(sx * CABIN_HALF, 0.95, -1.95))
		MeshKit.box(st, Vector3(0.12, 2.0, 0.14), Vector3(sx * CABIN_HALF, 0.95, 1.55))
	# the cockpit and the nose
	MeshKit.box(st, Vector3(CABIN_HALF * 2.0, 1.1, 1.7), Vector3(0, 0.4, -2.85))
	MeshKit.box(st, Vector3(1.6, 0.8, 1.1), Vector3(0, 0.1, -4.2))
	# the engines and the gearbox on top
	MeshKit.box(st, Vector3(1.9, 0.75, 3.2), Vector3(0, 2.35, -0.3))
	# the tail boom, the fin and the stabiliser
	MeshKit.cone(st, 0.65, 0.28, 1.5, 9.4, Vector3(0, 1.3, 0), 8)
	MeshKit.box(st, Vector3(0.18, 2.2, 1.1), Vector3(0, 2.4, 9.3))
	MeshKit.box(st, Vector3(3.2, 0.08, 0.7), Vector3(0, 1.4, 8.9))
	var body := MeshKit.mi(MeshKit.finish(st, paint), "Body")
	add_child(body)
	# the windscreen
	var gs := MeshKit.begin()
	MeshKit.box(gs, Vector3(CABIN_HALF * 2.0 - 0.1, 0.9, 0.05), Vector3(0, 1.0, -3.4))
	MeshKit.box(gs, Vector3(0.05, 0.8, 1.4), Vector3(-CABIN_HALF + 0.02, 1.0, -2.8))
	MeshKit.box(gs, Vector3(0.05, 0.8, 1.4), Vector3(CABIN_HALF - 0.02, 1.0, -2.8))
	var screen := MeshKit.mi(MeshKit.finish(gs, glass), "Glass")
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)
	# wheels
	var ws := MeshKit.begin()
	for p in [Vector3(-1.2, -0.8, -2.6), Vector3(1.2, -0.8, -2.6), Vector3(0.0, -0.6, 8.6)]:
		MeshKit.box(ws, Vector3(0.25, 0.55, 0.55), p)
		MeshKit.box(ws, Vector3(0.1, 0.5, 0.1), p + Vector3(0.0, 0.35, 0.0))
	add_child(MeshKit.mi(MeshKit.finish(ws, dark), "Wheels"))
	# the main rotor: four blades on a hub, turning
	_rotor = Node3D.new()
	_rotor.name = "Rotor"
	_rotor.position = Vector3(0.0, 3.0, -0.3)
	add_child(_rotor)
	var rs := MeshKit.begin()
	MeshKit.box(rs, Vector3(0.6, 0.25, 0.6), Vector3.ZERO)
	for k in 4:
		var a: float = TAU * float(k) / 4.0
		var d := Vector3(sin(a), 0.0, cos(a))
		var mid: Vector3 = d * (ROTOR_R * 0.5 + 0.3)
		# a blade is a long thin box laid along `d`
		var bs := MeshKit.begin()
		MeshKit.box(bs, Vector3(0.5, 0.06, ROTOR_R), Vector3.ZERO)
		var blade := MeshKit.mi(MeshKit.finish(bs, dark), "Blade%d" % k)
		blade.position = mid
		blade.rotation.y = a
		_rotor.add_child(blade)
	_rotor.add_child(MeshKit.mi(MeshKit.finish(rs, dark), "Hub"))
	# the blur of the disc, faint
	var disc_m := StandardMaterial3D.new()
	disc_m.albedo_color = Color(0.05, 0.05, 0.05, 0.12)
	disc_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc_m.render_priority = Puffs.OVER
	var disc := CylinderMesh.new()
	disc.top_radius = ROTOR_R
	disc.bottom_radius = ROTOR_R
	disc.height = 0.02
	disc.radial_segments = 32
	var disc_mi := MeshInstance3D.new()
	disc_mi.mesh = disc
	disc_mi.material_override = disc_m
	disc_mi.position = Vector3(0.0, 3.0, -0.3)
	disc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc_mi)
	# the tail rotor
	_tail_rotor = Node3D.new()
	_tail_rotor.position = Vector3(0.25, 2.6, 9.4)
	add_child(_tail_rotor)
	for k in 2:
		var ts := MeshKit.begin()
		MeshKit.box(ts, Vector3(0.04, 2.6, 0.2), Vector3.ZERO)
		var tb := MeshKit.mi(MeshKit.finish(ts, dark), "TailBlade%d" % k)
		tb.rotation.x = PI * 0.5 * k
		_tail_rotor.add_child(tb)
	# lights: a red anti-collision beacon, and a dim red cabin light
	var beacon := MeshKit.mi(_ball(0.12), "Beacon")
	beacon.material_override = MeshKit.mat(Color(0.4, 0.02, 0.02), 0.3, 0.0, Color(1.0, 0.1, 0.05))
	beacon.position = Vector3(0.0, 2.8, 1.2)
	add_child(beacon)
	var cabin := OmniLight3D.new()
	cabin.light_color = Color(1.0, 0.25, 0.2)
	cabin.light_energy = 0.6
	cabin.omni_range = 3.0
	cabin.position = Vector3(0.0, 1.7, -0.2)
	add_child(cabin)
	# the ropes, coiled until they are wanted
	var rope_m := MeshKit.mat(Color(0.22, 0.21, 0.16), 0.9, 0.0)
	for i in 2:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.025
		cyl.bottom_radius = 0.025
		cyl.height = 1.0
		cyl.radial_segments = 6
		var r := MeshInstance3D.new()
		r.mesh = cyl
		r.material_override = rope_m
		r.top_level = true
		r.visible = false
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r)
		_ropes.append(r)

static func _ball(r: float) -> Mesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	return s
