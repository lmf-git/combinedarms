class_name SentryTurret
extends Node3D
## The SENTRY TURRET streak: a machine gun on a tripod that watches a street
## for its side and shoots whatever of the other side walks into its arc,
## until it is knocked out or has fired its belt.
##
## It sees as the men do (`Firearm.can_see`, so smoke blinds it too), shoots
## as they do (`Firearm.fire`), and is shot at as they are: the other side's
## riflemen find it in `CqbMatch.targets_of` and it takes hits like a man.

var team := 0
## Who put it down, for the kill feed.
var owner_node: Node = null
var arena: Node = null

## Where it is set to look, and how far either side of that it will turn.
var facing := 0.0
const ARC := deg_to_rad(75.0)
const RANGE := 70.0
const TURN := 2.6                     # radians a second
const BELT := 300
const CYCLE := 0.085                  # seconds a round
const SPREAD := 0.012
const BURST := 8
const PAUSE := 0.45
const HEALTH := 180.0
const GUN := "lmg"

var health := HEALTH
var alive := true
## How many rounds it starts with, and how many are left.
var belt := BELT
var rounds := BELT
var _yaw := 0.0
var _pitch := 0.0
var _target: Node3D = null
var _scan := 0.0
var _cd := 0.0
var _burst := 0
var _head: Node3D = null
var _gun: Node3D = null
var _muzzle: Node3D = null
var _dead_t := 0.0

## Another machine's sentry, drawn here (`NetSentries`): it turns and fires as
## that one does, its rounds hurt nothing, and a hit on it goes back there.
var ghost := false
var net_owner := 0
var net_key := 0
## Rounds it has fired, as last heard.
var net_shots := 0
var _net_yaw := 0.0
var _net_pitch := 0.0
var _net_owed := 0

func _ready() -> void:
	add_to_group("sentries")
	_yaw = facing
	var dark := MeshKit.mat(Color(0.18, 0.19, 0.17), 0.7, 0.3)
	var olive := MeshKit.mat(Color(0.29, 0.31, 0.22), 0.8, 0.1)
	# tripod: three legs out to the feet
	var legs := MeshKit.begin()
	for k in 3:
		var a: float = TAU * float(k) / 3.0
		var foot := Vector3(sin(a) * 0.42, 0.0, cos(a) * 0.42)
		MeshKit.box(legs, Vector3(0.05, 0.80, 0.05), foot * 0.75 + Vector3(0, 0.40, 0))
		MeshKit.box(legs, Vector3(0.09, 0.04, 0.09), foot)
	add_child(MeshKit.mi(MeshKit.finish(legs, dark), "Tripod"))
	# the head that turns, with the box of ammunition and the gun on it
	_head = Node3D.new()
	_head.position = Vector3(0, 0.78, 0)
	add_child(_head)
	var body := MeshKit.begin()
	MeshKit.box(body, Vector3(0.34, 0.26, 0.42), Vector3(0, 0.12, 0.05))
	MeshKit.box(body, Vector3(0.24, 0.20, 0.22), Vector3(0.24, 0.08, 0.10))
	_head.add_child(MeshKit.mi(MeshKit.finish(body, olive), "Body"))
	_gun = Node3D.new()
	_gun.position = Vector3(0, 0.22, 0)
	_head.add_child(_gun)
	var barrel := MeshKit.begin()
	MeshKit.box(barrel, Vector3(0.12, 0.12, 0.55), Vector3(0, 0, -0.10))
	MeshKit.box(barrel, Vector3(0.05, 0.05, 0.70), Vector3(0, 0.01, -0.70))
	MeshKit.box(barrel, Vector3(0.20, 0.03, 0.12), Vector3(0, 0.08, -0.05))  # sight
	_gun.add_child(MeshKit.mi(MeshKit.finish(barrel, dark), "Gun"))
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, 0.01, -1.07)
	_gun.add_child(_muzzle)
	_apply()

## As a man is, for anyone who asks.
func is_alive() -> bool:
	return alive

func hit_radius() -> float:
	return 0.7

## Where to shoot at it, and where a round goes into it: the gun and what it turns on.
## Nothing that asks what a round or a burst has met knew of one, nor of the machine gun
## posts and the dogs: they went through it, and it could not be shot by anybody.
func middle() -> Vector3:
	return global_position + Vector3(0.0, 0.92, 0.0)

## Steel, for the most part: a rifle takes half a magazine to stop it.
const TAKES := 0.4

func bullet_hit(from: Vector3, to: Vector3) -> Vector2:
	return Firearm.post_hit(global_position + Vector3(0.0, 0.3, 0.0), middle() + Vector3(0.0, 0.12, 0.0),
		0.24, from, to) * Vector2(TAKES, 1.0)

## A knife does for the wiring.
func melee_hit(_push: Vector3, amount: float, from: Node) -> void:
	take_hit(amount * 1.5, from)

func display_name() -> String:
	return what()

func take_hit(amount: float, from: Node = null) -> void:
	if not alive:
		return
	if ghost:
		if Sim.net != null and Sim.net.active:
			Sim.net.sentries.report_hit(self, amount)
		return
	health -= amount
	if health <= 0.0:
		_destroyed(from)

func _destroyed(_by: Node) -> void:
	alive = false
	_target = null
	var world := get_tree().current_scene
	var was_by: Array = Effects.burst_by(null, team)
	Effects.explosion(world, global_position + Vector3(0, 0.8, 0), 3.0, true)
	Effects.burst_over(was_by)
	var his: bool = owner_node is StreakHand and (owner_node as StreakHand).callsign == ""
	Sim.report("%s %s knocked out" % ["their" if team != 0 else ("your" if his else "our"), what()],
		Sim.Ev.BAD if team == 0 else Sim.Ev.GOOD)
	# it slumps on its tripod, and is gone a little after
	if is_instance_valid(_head):
		_head.rotation = Vector3(-0.6, _head.rotation.y, 0.4)

## What its owner's machine says: how the gun is laid, how many rounds it has
## fired, whether it still stands.
func net_picture(yaw: float, pitch: float, shots: int, up: bool) -> void:
	_net_yaw = yaw
	_net_pitch = pitch
	var more: int = (shots - net_shots) & 0xFFFF
	net_shots = shots
	# a packet ten times a second, a round every twelfth of one: a few owed
	# at once, and no more than that made up after a lost packet
	_net_owed = mini(_net_owed + more, 4)
	if not up and alive:
		_destroyed(null)

func _ghost_tick(delta: float) -> void:
	_yaw = _yaw + clampf(wrapf(_net_yaw - _yaw, -PI, PI), -TURN * 2.0 * delta, TURN * 2.0 * delta)
	_pitch = move_toward(_pitch, _net_pitch, TURN * 2.0 * delta)
	_apply()
	_cd = maxf(_cd - delta, 0.0)
	if _net_owed <= 0 or _cd > 0.0 or not is_instance_valid(_muzzle):
		return
	_net_owed -= 1
	_cd = cycle()
	var world := get_tree().current_scene
	var dir: Vector3 = -_gun.global_transform.basis.z
	var g: Dictionary = gun_spec()
	Effects.muzzle_flash(world, _muzzle.global_position + dir * 0.1, dir, Firearm.flash_of(g), _muzzle)
	Firearm.report(world, g, _muzzle.global_position)
	_cycled()
	Effects.bullet(world, _muzzle.global_position, dir * float(g["muzzle"]), null, 0.0, team,
		1.0, 3.5, Firearm.drag_of(g), 0.0, String(g.get("id", "")))

## The gun has fired, here or on the machine that owns it: whatever of it moves.
func _cycled() -> void:
	pass

func _physics_process(delta: float) -> void:
	if ghost and alive:
		_ghost_tick(delta)
		return
	if not alive:
		_dead_t += delta
		# a picture goes when its owner's sentry stops being sent
		if _dead_t > 12.0 and not ghost:
			queue_free()
		return
	_cd = maxf(_cd - delta, 0.0)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.25
		_target = _pick()
	var want_yaw := facing
	var want_pitch := 0.0
	var aim_at := Vector3.INF
	if is_instance_valid(_target):
		aim_at = _chest(_target)
		var to: Vector3 = aim_at - _muzzle_root()
		want_yaw = atan2(-to.x, -to.z)
		want_pitch = atan2(to.y, Vector2(to.x, to.z).length())
	else:
		# sweeping its arc while there is nothing to shoot
		want_yaw = facing + sin(Sim.sea_time * 0.6) * ARC * 0.8
	var dy: float = clampf(wrapf(want_yaw - _yaw, -PI, PI), -TURN * delta, TURN * delta)
	_yaw = _clamp_arc(_yaw + dy)
	_pitch = move_toward(_pitch, clampf(want_pitch, -0.5, 0.6), TURN * delta)
	_apply()
	if aim_at == Vector3.INF or rounds <= 0:
		return
	var dir: Vector3 = -_gun.global_transform.basis.z
	var off: float = dir.angle_to(aim_at - _muzzle.global_position)
	if off > 0.06 or _cd > 0.0:
		return
	var world := get_tree().current_scene
	# his kill (`Killstreaks.whose`), but the feed puts it down to the turret (the rounds
	# carry it), and whoever is hit looks to the turret for it
	var was: String = KillFeed.cause
	KillFeed.cause = "sentry"
	Firearm.fire(world, self, team,
		Firearm.spec(GUN), _muzzle.global_position, dir, SPREAD, 1.0, false, Vector3.ZERO, _muzzle)
	KillFeed.cause = was
	rounds -= 1
	_burst += 1
	_cd = CYCLE
	if _burst >= BURST:
		_burst = 0
		_cd = PAUSE
	if rounds <= 0:
		Sim.report("%s sentry is out of ammunition" % ("your" if team == 0 else "their"),
			Sim.Ev.INFO)
		alive = false

## What it is called in a message.
func what() -> String:
	return "sentry"

## What it fires, and how fast: for a picture of it to draw the same.
func gun_spec() -> Dictionary:
	return Firearm.spec(GUN)

func cycle() -> float:
	return CYCLE

func _apply() -> void:
	if is_instance_valid(_head):
		_head.global_rotation = Vector3(0.0, _yaw, 0.0)
	if is_instance_valid(_gun):
		_gun.rotation = Vector3(_pitch, 0.0, 0.0)

func _muzzle_root() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)

func _clamp_arc(y: float) -> float:
	var off: float = wrapf(y - facing, -PI, PI)
	return facing + clampf(off, -ARC, ARC)

func _chest(n: Node3D) -> Vector3:
	return Soldier.chest_of(n)

## The nearest of the other side in its arc and in sight.
func _pick() -> Node3D:
	if arena == null or not is_instance_valid(arena):
		return null
	var from: Vector3 = _muzzle_root()
	var best: Node3D = null
	var best_d := RANGE
	for n in arena.enemies_of(team):
		if not is_instance_valid(n) or not n.is_alive():
			continue
		var at: Vector3 = _chest(n)
		# (the one it is on, unless there is another a good deal nearer)
		var d: float = from.distance_to(at) * (0.7 if n == _target else 1.0)
		if d > best_d:
			continue
		var to: Vector3 = at - from
		var y: float = atan2(-to.x, -to.z)
		if absf(wrapf(y - facing, -PI, PI)) > ARC:
			continue
		if not Firearm.can_see(from, at):
			continue
		best = n
		best_d = d
	return best
