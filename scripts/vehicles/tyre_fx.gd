class_name TyreFx
extends AudioStreamPlayer3D
## Tyres sliding, heard and seen: they squeal on a road and smoke, and off it
## they throw up dirt without a sound of their own. How fast each is sliding
## is the suspension's to say (`Tank.tyre_slide`), so this is also how a driver
## knows how near the edge he is.

## Heard this far off, and seen this far off.
const REACH := 120.0
## Below this a tyre only scrubs, m/s; by this much more it is all of it.
const FROM := 1.5
const FULL := 7.0

var tank: Tank
var _puffs: Array = []       # an emitter a wheel, made when first wanted
var _loud := 0.0

func _init(t: Tank) -> void:
	tank = t
	name = "TyreFx"

func _ready() -> void:
	stream = Sfx.get_clip("tyre_squeal")
	bus = &"Engines"
	max_distance = REACH
	unit_size = 6.0
	volume_db = -60.0

func _process(delta: float) -> void:
	var n: int = tank.tyre_slide.size()
	var cam: Camera3D = get_viewport().get_camera_3d()
	var near: bool = cam != null \
		and cam.global_position.distance_squared_to(global_position) < REACH * REACH
	# parked, its last step's figures are still standing in the array
	var live: bool = near and not tank.freeze and tank.hold == null \
		and tank.linear_velocity.length_squared() > 4.0
	var most := 0.0
	for i in n:
		var k: float = clampf((tank.tyre_slide[i] - FROM) / FULL, 0.0, 1.0) if live else 0.0
		var paved: bool = tank.tyre_road[i] > 0.75
		if paved:
			most = maxf(most, k)
		_puff(i, k, paved)
	_loud = lerpf(_loud, most, clampf(delta * 12.0, 0.0, 1.0))
	if _loud < 0.03:
		if playing:
			stop()
		return
	if not playing:
		play(randf() * 0.9)
	pitch_scale = lerpf(0.82, 1.08, _loud) * Sfx.slow
	volume_db = linear_to_db(_loud * 0.7) - 4.0

func _puff(i: int, k: float, paved: bool) -> void:
	if _puffs.size() <= i:
		_puffs.resize(i + 1)
	var p: GPUParticles3D = _puffs[i]
	if k < 0.12:
		if p != null:
			p.emitting = false
		return
	if p == null:
		p = Effects.trail_particles(Color.WHITE, 0.7, 28)
		p.lifetime = 1.3
		tank.add_child(p)
		_puffs[i] = p
	var pm := p.process_material as ParticleProcessMaterial
	pm.color = Color(0.92, 0.92, 0.94, 0.55) if paved else Color(0.56, 0.47, 0.34, 0.6)
	p.amount_ratio = clampf(k, 0.2, 1.0)
	p.position = tank._w_lp[i] - Vector3(0.0, tank._w_r[i] * 0.85, 0.0)
	p.emitting = true
