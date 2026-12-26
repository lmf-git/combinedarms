class_name FlareLight
extends Node3D
## What an illumination flare comes to once it is up there (`Grenade`, "flare"): a candle hung from a
## small parachute, which sinks for the better part of a minute and has the streets under it as light
## as a dull afternoon, with the shadows of everything in them swinging as it swings.
##
## One lamp looking straight down, with a shadow of its own -- the sun throws none at night, so there
## is the room for it in the frame -- and a small one without for what it hangs beside when it is low.

const LASTS := 40.0
const FADES := 5.0
const SINKS := 1.7
## How far to either side it swings, along and across.
const SWING := Vector2(3.2, 2.4)
## No more of them than this at a time: whichever have burnt longest go out for the next.
const MOST := 2
const REACH := 190.0
const BRIGHT := 24.0
const COLOUR := Color(1.0, 0.91, 0.74)

static var burning: Array[FlareLight] = []

var _left := LASTS
var _age := 0.0
## Where it would hang if it hung still.
var _at := Vector3.ZERO
var _lamp: SpotLight3D
var _glow: OmniLight3D
var _core: MeshInstance3D
var _chute: MeshInstance3D

static func hang(world: Node, at: Vector3) -> FlareLight:
	var f := FlareLight.new()
	f._at = at
	f.position = at
	world.add_child(f)
	f.reset_physics_interpolation()
	Sfx.play_at(world, "launch", at, -12.0, 2.4, 500.0)
	return f

func _enter_tree() -> void:
	burning.append(self)
	for i in burning.size() - MOST:
		burning[i]._left = minf(burning[i]._left, FADES * 0.3)

func _exit_tree() -> void:
	burning.erase(self)

func _ready() -> void:
	_lamp = SpotLight3D.new()
	_lamp.rotation.x = -PI * 0.5
	_lamp.light_color = COLOUR
	_lamp.light_energy = 0.0
	_lamp.light_specular = 0.25
	_lamp.spot_range = REACH
	_lamp.spot_angle = 72.0
	_lamp.spot_angle_attenuation = 0.5
	_lamp.spot_attenuation = 0.7
	_lamp.shadow_enabled = int(Sim.SHADOWS[Sim.shadows_on]["size"]) > 0
	_lamp.shadow_bias = 0.1
	_lamp.shadow_normal_bias = 2.0
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 1200.0
	_lamp.distance_fade_length = 400.0
	_lamp.distance_fade_shadow = 600.0
	add_child(_lamp)
	_glow = OmniLight3D.new()
	_glow.light_color = COLOUR
	_glow.light_energy = 0.0
	_glow.omni_range = 38.0
	_glow.shadow_enabled = false
	# (nothing stops this one: it would light the rooms through their walls)
	_glow.light_cull_mask &= ~Furnish.INDOOR_LAYER
	add_child(_glow)
	_core = MeshInstance3D.new()
	_core.mesh = Decoys.Flare.look()
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	_chute = MeshInstance3D.new()
	_chute.mesh = Walker.canopy()
	_chute.scale = Vector3.ONE * 0.28
	_chute.position.y = 2.4
	# (it is over the lamp: its own shadow is on nothing)
	_chute.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_chute)
	var smoke: Puffs = Effects.trail_particles(Color(0.82, 0.80, 0.76, 0.30), 1.4, 36)
	smoke.lifetime = 3.0
	smoke.direction = Vector3.UP
	smoke.emitting = true
	add_child(smoke)

func _physics_process(delta: float) -> void:
	_age += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	var low: float = maxf(Sim.height_under(_at.x, _at.y, _at.z), Obstacles.floor_under(_at.x, _at.z, _at.y)) + 0.3
	_at.y = maxf(_at.y - SINKS * delta, low)
	# down on a roof or in the street it lies there and burns out
	var hangs: float = clampf((_at.y - low) / 6.0, 0.0, 1.0)
	global_position = _at + Vector3(sin(_age * 0.90) * SWING.x, 0.0, cos(_age * 0.73) * SWING.y) * hangs
	_chute.visible = hangs > 0.0
	var lit: float = clampf(_age / 0.4, 0.0, 1.0) * clampf(_left / FADES, 0.0, 1.0) \
		* (0.94 + 0.06 * sin(_age * 37.0) * sin(_age * 23.0))
	_lamp.light_energy = BRIGHT * lit
	_glow.light_energy = 2.0 * lit
	_core.scale = Vector3.ONE * (0.6 + 1.6 * lit)
