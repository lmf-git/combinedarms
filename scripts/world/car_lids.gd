class_name CarLids
extends Node3D
## A car's bonnet and boot lid (or tailgate), hung on their hinges
## (`StreetCars.lids`), shut flush in the body until something springs them.
##
## Shut, a lid is latched and still. Rounds into the front or the back of the
## car, a blast near it, or a hard enough knock to the car itself spring the
## latch; from then on the lid swings on its hinge, about a rest it has been
## bent to, under its own weight and whatever the car does under it -- a
## driven car's loose bonnet flaps over the bumps and flies up under braking.
## A car blown up throws its lids off; one run over has its bonnet buckled up.
##
## Each lid is a pivot under this node with its mesh under it, so it is drawn
## with the car and goes where the car goes.

## Every car's lids, for blasts to find (`blast`).
static var all: Array = []

## [pivot, open (signed, the furthest it swings), angle, rate, latched,
## rest, knocks taken while latched, kind, everything it has taken, being
## shut by hand] each.
var lids: Array = []
## A car someone drives: it keeps watching its own motion for knocks.
var driven := false
## The box in the street (`Obstacles`) that the "boot" lid shuts: a parked
## lorry's shutter (`StreetCars.lorry_solids`). Opened, it is lifted up out of
## the doorway, so a man can climb into the back; shut, it is put back. -1
## for none.
var gate := -1
var _gate_up := false
## How far it is lifted: from across the doorway to up under the roof.
const GATE_LIFT := 2.3

func _gate_to(up: bool) -> void:
	if gate < 0 or up == _gate_up or Obstacles.gone(gate):
		return
	_gate_up = up
	Obstacles.move_y(gate, GATE_LIFT if up else -GATE_LIFT)
var _last := Vector3.INF
var _last_vel := Vector3.ZERO
var _still := 0.0

const KNOCKS_TO_SPRING := 55.0
## All it takes, rounds and blows and blasts, before it is torn off its hinges.
const TEAR_OFF := 420.0
## A change of speed in one tick, metres a second, that springs a latch.
const JOLT := 3.5

static func attach(mi: Node3D, style: String, paint: Color, is_driven := false) -> CarLids:
	if mi == null:
		return null
	var geo: Array = StreetCars.lids(style, paint)
	if geo.is_empty():
		return null
	var cl := CarLids.new()
	cl.name = "Lids"
	cl.driven = is_driven
	mi.add_child(cl)
	for g in geo:
		var piv := Node3D.new()
		piv.name = String(g["kind"]).capitalize()
		piv.position = g["pivot"]
		cl.add_child(piv)
		var m := MeshInstance3D.new()
		m.mesh = g["mesh"]
		piv.add_child(m)
		# a hatch's back window, lifted with it
		var pq: Array = g.get("pane", [])
		if pq.size() == 4:
			var gl := MeshInstance3D.new()
			gl.name = "Glass"
			gl.mesh = StreetCars.pane_mesh("%s|hatch" % style, pq)
			gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piv.add_child(gl)
		cl.lids.append([piv, float(g["open"]), 0.0, 0.0, true, 0.0, 0.0, String(g["kind"]), 0.0, false])
	return cl

func _enter_tree() -> void:
	all.append(self)

func _exit_tree() -> void:
	all.erase(self)

func _ready() -> void:
	set_physics_process(driven)

## Something has hit the car at `at` (world) for `strength`: the lid at that
## end takes it -- a round's worth adds up, a blow springs it.
func kick(at: Vector3, strength: float) -> void:
	if lids.is_empty():
		return
	var lz: float = to_local(at).z
	var best: Array = lids[0]
	var bd := INF
	for l in lids:
		var d: float = absf((l[0] as Node3D).position.z - lz)
		if d < bd:
			bd = d
			best = l
	# nowhere near either end: a round into a door is not a lid's business
	if bd > 1.6 and strength < 40.0:
		return
	_hit(best, strength)

func _hit(l: Array, strength: float) -> void:
	l[8] = float(l[8]) + strength
	if float(l[8]) >= TEAR_OFF and is_inside_tree():
		if is_instance_valid(l[0]) and not (l[0] as Node).is_queued_for_deletion():
			_tear_off(l, (l[0] as Node3D).global_position - to_global(Vector3.ZERO))
			_prune.call_deferred()
		return
	l[9] = false
	if bool(l[4]):
		l[6] = float(l[6]) + strength
		if float(l[6]) < KNOCKS_TO_SPRING and strength < 40.0:
			return
		_spring(l)
	var s: float = signf(float(l[1]))
	l[3] = float(l[3]) + s * clampf(strength * 0.06, 0.5, 9.0)
	_wake()

func _spring(l: Array) -> void:
	l[4] = false
	# bent by whatever sprang it: it no longer comes all the way down
	l[5] = float(l[1]) * randf_range(0.03, 0.22)

## Lids torn off, out of the list (not while it is being walked).
func _prune() -> void:
	lids = lids.filter(func(l: Array) -> bool: return is_instance_valid(l[0]) and not (l[0] as Node).is_queued_for_deletion())

## The lid of `kind` ("bonnet", "boot", "tailgate"), or empty.
func lid(kind: String) -> Array:
	for l in lids:
		if String(l[7]) == kind and is_instance_valid(l[0]) and not (l[0] as Node).is_queued_for_deletion():
			return l
	return []

## Is it up -- off its latch and held, or hanging, open.
func is_open(kind: String) -> bool:
	var l: Array = lid(kind)
	return not l.is_empty() and not bool(l[4]) and absf(float(l[5])) > absf(float(l[1])) * 0.3

## By hand: lifted and propped all the way open, or let down and pressed
## shut until the latch takes it.
func toggle(kind: String) -> bool:
	var l: Array = lid(kind)
	if l.is_empty():
		return false
	if kind == "boot":
		_gate_to(not is_open(kind))
	if is_open(kind):
		l[5] = 0.0
		l[9] = true
		l[3] = -signf(float(l[1])) * 1.5
	else:
		l[4] = false
		l[9] = false
		l[5] = float(l[1]) * 0.96
		l[3] = signf(float(l[1])) * 2.5
	var world: Node = get_tree().current_scene if is_inside_tree() else null
	if world != null:
		Sfx.play_at(world, "clink", (l[0] as Node3D).global_position, -8.0, 0.55, 20.0)
	_wake()
	return true

## Off its hinges, thrown `push` way: a piece of the street from now on.
func _tear_off(l: Array, push: Vector3) -> void:
	if not is_instance_valid(l[0]):
		return
	var piv: Node3D = l[0]
	# nothing across the doorway now
	if String(l[7]) == "boot":
		_gate_to(true)
	var world: Node = get_tree().current_scene
	var xf: Transform3D = piv.global_transform
	var d := Effects.Debris.new()
	FarModel.part(piv)
	for c in piv.get_children():
		(c as Node).reparent(d, false)
	d.vel = push.normalized() * randf_range(2.0, 5.0) + Vector3(randf_range(-1.5, 1.5), randf_range(2.5, 6.0),
		randf_range(-1.5, 1.5))
	d.spin = Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-6, 6))
	d.rest_offset = 0.04
	d.life = 60.0
	world.add_child(d)
	d.global_transform = xf
	piv.queue_free()
	Sfx.play_at(world, "impact_hard", xf.origin, -2.0, 0.75, 60.0)

func _wake() -> void:
	_still = 0.0
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	var p: Vector3 = global_position
	var acc := Vector3.ZERO
	if _last != Vector3.INF and delta > 0.0:
		var vel: Vector3 = (p - _last) / delta
		var dv: Vector3 = vel - _last_vel
		_last_vel = vel
		# a hard knock to the car: a latch goes, and the lid flies
		if dv.length() > JOLT and _last_vel != Vector3.ZERO:
			for l in lids:
				_hit(l, dv.length() * 14.0)
		acc = global_transform.basis.inverse() * (dv / delta)
	_last = p
	var moving := false
	for l in lids:
		if bool(l[4]) or not is_instance_valid(l[0]) or (l[0] as Node).is_queued_for_deletion():
			continue
		var open: float = l[1]
		var s: float = signf(open)
		var a: float = l[2]
		var v: float = l[3]
		# its weight brings it down onto its rest; what the car does under
		# it throws it about: braking (the car's frame accelerating
		# backwards, +z) lifts a bonnet and drops a boot lid, a bump up
		# lifts both
		var ext: float = (acc.z * 0.035 * (1.0 if open > 0.0 else -1.0) + acc.y * 0.03 * s) \
			if String(l[7]) != "tailgate" else acc.z * 0.03
		var spring: float = 14.0 if String(l[7]) != "tailgate" else 4.0
		v += (-(a - float(l[5])) * spring - v * 2.2 + ext) * delta
		a += v * delta
		# its stops: shut on the body, and as far as the hinge goes
		var lo: float = minf(0.0, open)
		var hi: float = maxf(0.0, open)
		if a < lo:
			a = lo
			v = -v * 0.3
		# let down by hand: it latches as it comes down onto the body
		if bool(l[9]) and absf(a) < 0.03:
			l[4] = true
			l[9] = false
			l[6] = 0.0
			a = 0.0
			v = 0.0
		elif a > hi:
			a = hi
			v = -v * 0.25
		l[2] = a
		l[3] = v
		(l[0] as Node3D).basis = Basis(Vector3.RIGHT, a)
		if absf(v) > 0.02 or absf(a - float(l[5])) > 0.01:
			moving = true
	if moving or driven:
		_still = 0.0
	else:
		_still += delta
		if _still > 1.0:
			_last = Vector3.INF
			_last_vel = Vector3.ZERO
			set_physics_process(false)

## The car is a wreck now (`CarWreck`), `how`, sunk `drop` onto its rims:
## run over, the bonnet buckles up and stays; blown up, the lids go.
func wreck(how: String, push: Vector3, drop: float) -> void:
	position.y -= drop
	var world: Node = get_tree().current_scene if is_inside_tree() else null
	for l in lids:
		if not is_instance_valid(l[0]):
			continue
		var piv: Node3D = l[0]
		if how == "crushed":
			l[4] = true
			l[2] = float(l[1]) * randf_range(0.08, 0.3)
			piv.basis = Basis(Vector3.RIGHT, float(l[2]))
			continue
		# off its hinges, and away
		if world == null or randf() < 0.35:
			l[4] = true
			l[2] = float(l[1]) * randf_range(0.4, 1.0)
			piv.basis = Basis(Vector3.RIGHT, float(l[2]))
			continue
		_tear_off(l, push * 1.6 + Vector3(0, 2.5, 0))
	lids = lids.filter(func(l: Array) -> bool: return is_instance_valid(l[0]) and not (l[0] as Node).is_queued_for_deletion())
	set_physics_process(false)

## A blast at `at`, `r` across: every car near it has its lids knocked, the
## nearer the harder.
static func blast(at: Vector3, r: float) -> void:
	var reach: float = r * 3.0 + 3.0
	for c in all:
		if not is_instance_valid(c):
			continue
		var cl: CarLids = c
		var d: float = cl.global_position.distance_to(at)
		if d > reach:
			continue
		var k: float = 1.0 - d / reach
		for l in cl.lids:
			cl._hit(l, 30.0 + 140.0 * k * randf_range(0.6, 1.0))
