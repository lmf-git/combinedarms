class_name Precipitation
extends Node3D
## Rain, wind and lightning: what is falling and flashing under the cloud
## deck. Part of the weather (`Weather` makes one and sets it from each
## preset's "rain" and "lightning"), so any preset that rains rains wherever
## you are -- on foot, in a car, flying under the cloud -- and every peer on
## the same preset sees the same weather.
##
## The rain is a box of streaks over the eye that goes where the eye goes,
## a little ahead of it when it is moving fast, and stops under a roof:
## anything solid over the camera (`Obstacles.top_at`) puts it away until he
## is out again, and the wind drops with it. Above the cloud base it is not
## falling at all.

const LIGHTNING_EVERY := Vector2(9.0, 22.0)

## How hard it is raining, 0 to 1, and whether there is lightning.
var rain := 0.0
var lightning := false
## Under this height (the cloud base) it rains.
var ceiling := 1e9

var _rain: GPUParticles3D
var _wind: AudioStreamPlayer
var _flash: DirectionalLight3D
var _next_flash := 6.0
var _flash_t := -1.0
var _thunder_in := -1.0
var _indoor_k := 0.0
var _eye_was := Vector3.INF
var _eye_vel := Vector3.ZERO

func _ready() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = 6000
	_rain.lifetime = 1.1
	_rain.preprocess = 1.1
	_rain.visibility_aabb = AABB(Vector3(-30, -40, -30), Vector3(60, 60, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22.0, 0.5, 22.0)
	pm.direction = Vector3(0.18, -1.0, 0.1)
	pm.spread = 3.0
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 30.0
	pm.gravity = Vector3(0.0, -9.8, 0.0)
	_rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.75)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 0.75, 0.8, 0.22)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.render_priority = Puffs.OVER
	# (a drop a hand's breadth from the lens was a white bar down the picture)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.4
	m.distance_fade_max_distance = 2.0
	q.material = m
	_rain.draw_pass_1 = q
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.local_coords = false
	_rain.emitting = false
	add_child(_rain)
	_wind = AudioStreamPlayer.new()
	_wind.stream = Sfx.get_clip("wind")
	_wind.volume_db = -80.0
	_wind.bus = &"Effects"
	add_child(_wind)
	_flash = DirectionalLight3D.new()
	_flash.name = "Lightning"
	_flash.light_color = Color(0.8, 0.85, 1.0)
	_flash.light_energy = 0.0
	_flash.shadow_enabled = false
	_flash.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	_flash.visible = false
	add_child(_flash)

## Set from a weather preset.
func set_weather(amount: float, storm: bool, base: float) -> void:
	rain = clampf(amount, 0.0, 1.0)
	lightning = storm
	ceiling = base
	_next_flash = randf_range(3.0, 8.0)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye: Vector3 = cam.global_position
	if _eye_was != Vector3.INF and delta > 0.0:
		_eye_vel = _eye_vel.lerp((eye - _eye_was) / delta, clampf(delta * 4.0, 0.0, 1.0))
	_eye_was = eye
	var falling: bool = rain > 0.01 and eye.y < ceiling
	var roofed: bool = falling and Obstacles.top_at(eye.x, eye.z) > eye.y + 0.2 \
		and Obstacles.floor_under(eye.x, eye.z, eye.y + 30.0) > eye.y + 0.2
	_indoor_k = move_toward(_indoor_k, 1.0 if roofed else 0.0, delta * 3.0)
	var out_k: float = (1.0 - _indoor_k) * (1.0 if falling else 0.0)
	_rain.emitting = falling
	_rain.visible = falling and _indoor_k < 0.5
	_rain.amount_ratio = clampf(rain, 0.05, 1.0)
	# where he will be in half a second: a fast eye otherwise outruns the box
	var lead: Vector3 = _eye_vel.limit_length(400.0) * 0.5
	_rain.global_position = eye + lead + Vector3(-3.0, 14.0, -2.0)
	# the wind, louder in the open and with the rain
	var wv: float = rain * lerpf(1.0, 0.25, _indoor_k) if eye.y < ceiling + 300.0 else 0.0
	if wv > 0.02:
		if not _wind.playing:
			_wind.play()
		_wind.volume_db = linear_to_db(wv) - 14.0
	elif _wind.playing:
		_wind.stop()
	# lightning: a double flicker, and the thunder after it
	if not lightning:
		_flash.visible = false
		_flash_t = -1.0
		return
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = randf_range(LIGHTNING_EVERY.x, LIGHTNING_EVERY.y)
		_flash_t = 0.0
		_thunder_in = randf_range(0.8, 3.0)
		_flash.rotation_degrees = Vector3(randf_range(-70.0, -35.0), randf_range(0.0, 360.0), 0.0)
	if _flash_t >= 0.0:
		_flash_t += delta
		var e: float = 0.0
		if _flash_t < 0.08:
			e = 2.4
		elif _flash_t < 0.16:
			e = 0.3
		elif _flash_t < 0.30:
			e = 1.6
		elif _flash_t < 0.6:
			e = lerpf(1.0, 0.0, (_flash_t - 0.3) / 0.3)
		else:
			_flash_t = -1.0
		_flash.light_energy = e * lerpf(1.0, 0.2, _indoor_k)
		_flash.visible = e > 0.0
	if _thunder_in > 0.0:
		_thunder_in -= delta
		if _thunder_in <= 0.0:
			var a: float = randf() * TAU
			Sfx.play_at(get_tree().current_scene, "boom",
				eye + Vector3(cos(a), 0.3, sin(a)) * 400.0, -2.0 + 6.0 * (out_k - 1.0),
				randf_range(0.3, 0.45), 4000.0)
