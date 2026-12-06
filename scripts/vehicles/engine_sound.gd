class_name EngineSound
extends AudioStreamPlayer3D
## The engine of a vehicle on the ground, heard from where it is: a petrol four
## in a car, a diesel in anything with armour on it. Its note is the engine's
## revs -- a car's from its gearbox (`Tank.rpm`), so it climbs through each
## gear and drops at every change up -- and its loudness how hard it is
## being worked.
##
## The cars and the armour drove about in silence.

## The revs each loop was made at (`Sfx` "motor_petrol" / "motor_diesel").
const PETROL_AT := 1500.0
const DIESEL_AT := 800.0
## Heard this far off, and no further.
const REACH := 160.0

var tank: Tank
var _diesel := false
var _rpm := 0.0
var _load := 0.0

func _init(t: Tank) -> void:
	tank = t
	name = "EngineSound"

func _ready() -> void:
	_diesel = not tank.is_civil()
	stream = Sfx.get_clip("motor_diesel" if _diesel else "motor_petrol")
	bus = &"Engines"
	max_distance = REACH
	unit_size = 6.0
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	volume_db = -60.0
	position = Vector3(0, 0.8, -1.0 if not _diesel else 1.0)
	_rpm = _idle()

func _idle() -> float:
	return 750.0 if not _diesel else 600.0

## What it is turning at: the gearbox's revs where there is one, and for a
## tracked hull, how fast it is going against its top speed, and the pedal.
func _revs() -> float:
	if tank.has_gearbox():
		return maxf(tank.rpm, _idle())
	var red: float = 2600.0
	var frac: float = clampf(absf(tank.speed) / maxf(tank.top_speed(), 1.0), 0.0, 1.0)
	var thr: float = absf(tank.in_throttle)
	return lerpf(_idle(), red, clampf(frac * 0.75 + thr * 0.35, 0.0, 1.0))

func _process(delta: float) -> void:
	var on: bool = tank.alive and (tank.occupied or tank.ai or tank.driven)
	# beyond earshot, not playing at all
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var far: bool = cam == null or cam.global_position.distance_to(global_position) > REACH
	if not on or far:
		if playing:
			stop()
		return
	if not playing:
		play(randf() * 0.9)
	_rpm = lerpf(_rpm, _revs(), clampf(delta * 14.0, 0.0, 1.0))
	var want_load: float = absf(tank.in_throttle)
	_load = lerpf(_load, want_load, clampf(delta * 6.0, 0.0, 1.0))
	pitch_scale = clampf(_rpm / (DIESEL_AT if _diesel else PETROL_AT), 0.35, 5.0) * Sfx.slow
	# idling it is a murmur; worked hard it is most of what there is to hear
	var lin: float = 0.22 + _load * 0.55 + clampf(_rpm / 6500.0, 0.0, 1.0) * 0.25
	if _diesel:
		lin *= 1.4
	# from inside the car, through the bulkhead
	if tank.occupied and tank.gunner:
		lin *= 0.6
	volume_db = linear_to_db(maxf(lin, 0.001)) - 2.0
