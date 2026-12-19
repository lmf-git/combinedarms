class_name Incoming
extends AudioStreamPlayer3D
## What something coming down sounds like to whoever it is coming down on.
##
## A shell whistles, the note falling as it nears; a salvo of rockets tears
## the sky like canvas; a warhead coming back from space is a rising roar,
## then a scream. Hung on the round (`GunShell`, `Icbm`) and woken only once
## it is on its way down and near enough the ear to matter: going up, or a
## county away, it says nothing. Loud on purpose -- it is the warning.
##
## (A warhead really arrives ahead of its own noise. The game lets you hear
## it come, which is the point of a warning.)

## "shell", "rocket" or "warhead".
var kind := "shell"
## How far off the ear it is first heard, metres.
var reach := 1800.0
var _src: Node3D = null
var _on := false
var _t := 0.0

static func attach(round_node: Node3D, what: String) -> Incoming:
	var p := Incoming.new()
	p.kind = what
	p.reach = {"shell": 1800.0, "rocket": 2600.0, "warhead": 40000.0}.get(what, 1800.0)
	p._src = round_node
	p.stream = Sfx.get_clip("incoming_" + what)
	p.bus = &"Effects"
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	# heard from a long way: the unit size is how far it stays at full voice
	p.unit_size = {"shell": 90.0, "rocket": 140.0, "warhead": 2500.0}.get(what, 90.0)
	p.max_distance = p.reach * 1.2
	p.max_db = 6.0
	p.volume_db = -80.0
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	round_node.add_child(p)
	return p

func _physics_process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.05
	if not is_instance_valid(_src):
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var vel: Vector3 = _src.get("vel") if _src.get("vel") is Vector3 else Vector3.ZERO
	if cam == null or vel.length_squared() < 1.0:
		_quiet()
		return
	var at: Vector3 = _src.global_position
	var to_ear: Vector3 = cam.global_position - at
	var d: float = to_ear.length()
	var up: Vector3 = Sim.up_at(at) if Sim.globe else Vector3.UP
	# coming down, and coming this way (or near enough overhead)
	var falling: bool = vel.dot(up) < -0.05 * vel.length()
	var closing: float = vel.normalized().dot(to_ear / maxf(d, 0.01))
	if not falling or d > reach or closing < -0.3:
		_quiet()
		return
	if not _on:
		_on = true
		pitch_scale = 1.0
		play()
	# Seconds until it is here, near enough: the note falls and the voice
	# swells over the last of them.
	var eta: float = d / maxf(vel.length(), 1.0)
	var near: float = 1.0 - clampf(eta / (10.0 if kind == "warhead" else 6.0), 0.0, 1.0)
	match kind:
		"shell":
			pitch_scale = lerpf(1.35, 0.72, near)
		"rocket":
			pitch_scale = lerpf(1.15, 0.85, near)
		_:
			pitch_scale = lerpf(0.75, 1.15, near)
	# fades in from the edge of hearing rather than starting at full voice
	var edge: float = clampf((reach - d) / (reach * 0.25), 0.0, 1.0)
	volume_db = lerpf(-30.0, 4.0 if kind != "warhead" else 10.0, edge) + near * 4.0

func _quiet() -> void:
	if _on:
		_on = false
		stop()
