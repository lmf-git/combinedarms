class_name Tyres
extends Node
## A car's four tyres, and what is left of them.
##
## A round through one, or a stinger across the road, lets the air out: from a
## bullet hole over some seconds, from a strip of spikes in one. Flat, the tyre
## is a smaller wheel that holds the road worse and drags, and the car pulls
## towards it. Driven on flat, the rubber comes apart and off, and what is left
## is the steel rim on the road: less grip again, and sparks. A car that blows
## up throws some of its wheels.
##
## `Tank._forces_tank` asks `radius_k`, `grip_k`, `drag_k` and `gone` of each.

enum { OK, LEAKING, FLAT, RIM, GONE }

## What is left of the radius, flat and on the rim.
const FLAT_K := 0.80
const RIM_K := 0.64
## How long the air takes to go: a bullet hole, a spike strip.
const LEAK_SHOT := 6.0
const LEAK_SPIKE := 0.6
## How far it goes on flat before the tyre comes off the rim (at about
## forty km/h; sooner faster, later slower).
const SHRED_M := 120.0

var tank: Tank
var state := PackedInt32Array()
var air := PackedFloat32Array()        # 1 full .. 0 flat
var _leak := PackedFloat32Array()      # air lost a second
var _shred := PackedFloat32Array()     # metres driven flat
var _sparks: Array = []                # an emitter a wheel, when on the rim
var _rest_r := PackedFloat32Array()
var _rim_mat: StandardMaterial3D = null
var touching := PackedByteArray()      # on the ground this step (from Tank)

func _init(t: Tank) -> void:
	tank = t
	name = "Tyres"

func _ready() -> void:
	var n: int = tank._road_wheels.size()
	state.resize(n)
	air.resize(n)
	_leak.resize(n)
	_shred.resize(n)
	touching.resize(n)
	_rest_r.resize(n)
	_sparks.resize(n)
	for i in n:
		air[i] = 1.0
		_rest_r[i] = float(tank._road_wheels[i].get("r", 0.32))

func count() -> int:
	return state.size()

func radius_k(i: int) -> float:
	match state[i]:
		RIM, GONE:
			return RIM_K
		LEAKING, FLAT:
			return lerpf(FLAT_K, 1.0, air[i])
	return 1.0

## Sideways and along: a flat squirms, a rim skates.
func grip_k(i: int) -> float:
	match state[i]:
		RIM:
			return 0.45
		GONE:
			return 0.3
		LEAKING, FLAT:
			return lerpf(0.62, 1.0, air[i])
	return 1.0

## Extra rolling drag, as a share of the load on it.
func drag_k(i: int) -> float:
	match state[i]:
		RIM:
			return 0.12
		LEAKING, FLAT:
			return lerpf(0.09, 0.0, air[i])
	return 0.0

func gone(i: int) -> bool:
	return state[i] == GONE

func any_down() -> bool:
	for s in state:
		if s != OK:
			return true
	return false

## Let the air out of wheel `i`: `spike` fast, otherwise a hole.
func puncture(i: int, spike := false) -> void:
	if i < 0 or i >= state.size() or state[i] >= FLAT:
		if i >= 0 and i < state.size() and state[i] == FLAT and spike:
			# a second strip under a flat: the rest of it off at once
			_shred[i] = SHRED_M
		return
	state[i] = LEAKING
	_leak[i] = maxf(_leak[i], 1.0 / (LEAK_SPIKE if spike else LEAK_SHOT))
	var world: Node = tank.get_tree().current_scene
	if spike:
		Sfx.play_at(world, "thump", wheel_world(i), -6.0, 1.6, 50.0)

## A round has gone into the car at `at`: the tyre it went into, if any.
func shot_at(at: Vector3) -> void:
	var best := -1
	var bd := 1e9
	for i in state.size():
		var c: Vector3 = wheel_world(i)
		var d: float = c.distance_to(at)
		if d < _rest_r[i] + 0.18 and d < bd:
			bd = d
			best = i
	if best >= 0:
		puncture(best)

func wheel_world(i: int) -> Vector3:
	var n: Node3D = tank._road_wheels[i]["node"]
	return n.global_position if is_instance_valid(n) else tank.global_position

## Every wheel over the strip from `a` to `b` (world): punctured.
func over_strip(a: Vector3, b: Vector3, half_w: float) -> int:
	var hit := 0
	for i in state.size():
		if state[i] >= RIM:
			continue
		var c: Vector3 = wheel_world(i)
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(c, a, b)
		if Vector2(c.x - q.x, c.z - q.z).length() < half_w + 0.12 \
				and c.y - q.y < _rest_r[i] + 0.35:
			if state[i] == OK:
				hit += 1
			puncture(i, true)
	return hit

func _process(delta: float) -> void:
	var moving: float = absf(tank.speed)
	for i in state.size():
		match state[i]:
			LEAKING:
				air[i] = maxf(air[i] - _leak[i] * delta, 0.0)
				if air[i] <= 0.0:
					state[i] = FLAT
					_look(i)
			FLAT:
				if touching.size() > i and touching[i] != 0:
					# the faster, the sooner: it heats and tears
					_shred[i] += moving * delta * (0.5 + moving / 20.0)
				if _shred[i] >= SHRED_M:
					_to_rim(i)
		_spark(i, state[i] == RIM and touching.size() > i and touching[i] != 0 and moving > 2.5)
		if state[i] == LEAKING:
			_look(i)

## The wheel as drawn: smaller as the air goes; the bare rim, grey.
func _look(i: int) -> void:
	var n: Node3D = tank._road_wheels[i]["node"]
	if not is_instance_valid(n):
		return
	var wm: MeshInstance3D = n.get_node_or_null("Wheel") as MeshInstance3D
	if wm == null:
		return
	var k: float = radius_k(i)
	# the wheel is built across x, and its radius in y and z
	wm.scale = Vector3(1.0, k, k) if state[i] != RIM else Vector3(0.8, k, k)
	if state[i] == RIM:
		if _rim_mat == null:
			_rim_mat = StandardMaterial3D.new()
			_rim_mat.albedo_color = Color(0.62, 0.63, 0.65)
			_rim_mat.metallic = 0.85
			_rim_mat.roughness = 0.35
		wm.material_override = _rim_mat

func _to_rim(i: int) -> void:
	state[i] = RIM
	_look(i)
	# the rubber, off in strips
	var world: Node = tank.get_tree().current_scene
	var at: Vector3 = wheel_world(i)
	Sfx.play_at(world, "thump", at, -4.0, 0.7, 60.0)
	for k in 4:
		Effects.chunk(world, at, tank.linear_velocity * 0.5 + Vector3(randf_range(-3, 3),
			randf_range(1, 4), randf_range(-3, 3)), Vector3(0.25, 0.05, randf_range(0.3, 0.7)),
			Color(0.06, 0.06, 0.06))

func _spark(i: int, on: bool) -> void:
	var p: GPUParticles3D = _sparks[i]
	if on and p == null:
		p = Effects.ember_particles(Color(1.0, 0.78, 0.35), 0.10, 40)
		tank.add_child(p)
		_sparks[i] = p
	if p != null:
		if on:
			var lp: Vector3 = tank.to_local(wheel_world(i))
			lp.y -= _rest_r[i] * RIM_K * 0.95
			p.position = lp
		p.emitting = on

## Blown up: some of the wheels off it, and away.
func throw_off(push: Vector3) -> void:
	var world: Node = tank.get_tree().current_scene
	var n: int = state.size()
	var off: int = randi_range(1, mini(3, n))
	var order: Array = range(n)
	order.shuffle()
	for k in off:
		var i: int = order[k]
		var wn: Node3D = tank._road_wheels[i]["node"]
		if not is_instance_valid(wn) or state[i] == GONE:
			continue
		state[i] = GONE
		var keep: Transform3D = wn.global_transform
		var d := Effects.Debris.new()
		d.name = "%s wheel" % tank.name
		for c in wn.get_children():
			wn.remove_child(c)
			d.add_child(c)
		world.add_child(d)
		d.global_transform = keep
		var out: Vector3 = (keep.origin - tank.global_position)
		out.y = 0.0
		d.vel = tank.linear_velocity + push + out.normalized() * randf_range(4.0, 9.0) \
			+ Vector3(0, randf_range(5.0, 10.0), 0)
		d.spin = Vector3(randf_range(-12, 12), randf_range(-4, 4), randf_range(-12, 12))
		d.rest_offset = _rest_r[i] * 0.3
		d.life = 300.0
	for i in n:
		_spark(i, false)
