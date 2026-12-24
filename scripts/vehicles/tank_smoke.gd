class_name TankSmoke
extends RefCounted
## The smoke a fighting vehicle throws round itself, and what its crew know of a missile
## that is on its way to them. Two banks of tubes on the turret's cheeks (`TankModel`)
## send six canisters out in a fan ahead of it and four up over the roof, and each bursts
## in the air into a bank of smoke (`Grenade` "screen", `SmokePall`). What stands behind
## that is not to be seen, by a gunner or by a missile that goes by what it sees
## (`TankKiller`, `Missile._masked`); the four overhead are for the one that comes down
## from there, and the fan goes towards whichever it is.
##
## The driver has a key for it (`smoke_screen`) and two salvos, each of them loaded again
## in `RELOAD` seconds. A crew on its own throws one when it is warned of a missile, or
## has been hit, and backs away behind it; or, from one that comes over the top, stays
## where it is, under it.
##
## A part of `Tank`, as `TankLaunchers` is.

const SALVOS := 2
const RELOAD := 45.0
## Pairs of them, one from either side, this far apart in time.
const GAP := 0.05
## What a tube on the right sends: how far round from ahead and how steeply up it goes
## (degrees), how fast, and how long before it bursts. The left has the same, mirrored.
const TUBES := [[11.0, 16.0, 20.0, 0.90], [33.0, 16.0, 20.0, 0.90], [55.0, 16.0, 20.0, 0.90],
	[17.0, 46.0, 19.0, 0.80], [24.0, 74.0, 14.0, 0.75]]
## A crew on its own takes this long to see to it, and does not throw the second salvo
## into what is left of the first.
const REACT := Vector2(0.5, 1.2)
const AGAIN := 12.0
## A blow it answers with smoke: not a rifle's.
const HARD := 30.0

var tk: Tank
## Whether there are any on it, and where on the turret the right-hand bank is.
var fitted := false
var bank := Vector3(1.5, 0.45, -0.95)
var loaded := SALVOS
## Until the next salvo is in the tubes, and since the last one went.
var loading := 0.0
var since := 1e6
var _left := 0
var _next := 0.0
var _way := 0.0
## The missiles that have it locked. (Freed under it as they go off: `coming`.)
var _after: Array = []
## The crew's own: how long until they do it, what they turn the smoke towards, and how
## long they sit still under it.
var stay := 0.0
var _react := -1.0
var _threat := Vector3.INF

func _init(owner_node: Tank) -> void:
	tk = owner_node

## Which vehicles have them: what fights, not what stands off and launches.
static func suits(t: Tank) -> bool:
	match t.vclass():
		"mbt", "ifv", "spg", "spaag":
			return true
		"lav":
			var ch: Dictionary = VehicleSpec.KINDS[t.kind].get("chassis", {})
			return String(ch.get("mount", "ring")) in ["ring", "open"]
	return false

func tick(delta: float) -> void:
	since += delta
	if stay > 0.0:
		stay = stay - delta if coming() != null else 0.0
	if loaded < SALVOS:
		loading -= delta
		if loading <= 0.0:
			loaded += 1
			loading = RELOAD
	if _left > 0:
		_next -= delta
		if _next <= 0.0:
			_next = GAP
			_left -= 1
			_send(TUBES[_left])
	if _react >= 0.0:
		_react -= delta
		if _react < 0.0 and tk.ai and not tk.occupied and pop(_threat):
			var m: Missile = coming()
			if m != null and m.tank_killer != null and m.tank_killer.over:
				stay = 7.0
			else:
				_back_off()

## A salvo, towards `at`, or the missile that is coming, or else the way the turret
## faces. False if there is none.
func pop(at := Vector3.INF) -> bool:
	if not fitted or loaded <= 0 or _left > 0 or not tk.is_inside_tree():
		return false
	if at == Vector3.INF and coming() != null:
		at = coming().global_position
	if loaded == SALVOS:
		loading = RELOAD
	loaded -= 1
	since = 0.0
	_left = TUBES.size()
	_next = 0.0
	var f: Vector3 = at - tk.global_position if at != Vector3.INF else -tk._turret.global_basis.z
	_way = atan2(-f.x, -f.z)
	return true

## One tube on either side.
func _send(tube: Array) -> void:
	var world: Node = tk.get_tree().current_scene
	var ring: Transform3D = tk._turret.global_transform
	for side: float in [-1.0, 1.0]:
		var out: Basis = Basis(Vector3.UP, _way - side * deg_to_rad(tube[0])) \
			* Basis(Vector3.RIGHT, deg_to_rad(tube[1]))
		var from: Vector3 = ring * Vector3(bank.x * side, bank.y, bank.z)
		Grenade.throw(world, tk, tk.team, "screen", from, tk.linear_velocity - out.z * float(tube[2]),
			null, null, float(tube[3]))
		Effects.dust(world, from - out.z * 0.4, 0.5)

## A missile has it locked (`Missile._ready`).
func warn(m: Missile) -> void:
	if not fitted:
		return
	_after = _after.filter(func(x: Variant) -> bool: return is_instance_valid(x))
	_after.append(m)
	_threat = m.global_position
	if tk.ai and not tk.occupied and _react < 0.0 and since > AGAIN and randf() < 0.8:
		_react = randf_range(REACT.x, REACT.y)

## The nearest of those still after it, or null.
func coming() -> Missile:
	var best: Missile = null
	var near := INF
	for x in _after:
		if not is_instance_valid(x) or (x as Missile).target != tk:
			continue
		var d: float = (x as Missile).global_position.distance_squared_to(tk.global_position)
		if d < near:
			near = d
			best = x
	return best

## Hit for `amount` by `by`, and still in one piece.
func struck(amount: float, by: Node) -> void:
	if not fitted or amount < HARD or not tk.ai or tk.occupied or _react >= 0.0 or since < AGAIN:
		return
	if by is Node3D and by != tk:
		_threat = (by as Node3D).global_position
		_react = randf_range(REACT.x, REACT.y)

## One of them cannot see it any more.
func lost() -> void:
	if tk.occupied:
		Sim.report("the missile has lost you in the smoke", Sim.Ev.GOOD)

## Away from what it was thrown at, in reverse or straight on, if there is anywhere to
## go. (Always in reverse, one that had it behind him came out through his own smoke.)
func _back_off() -> void:
	var from: Vector3 = tk.global_position + Vector3(0.0, 1.5, 0.0)
	var back: Vector3 = tk.global_basis.z
	var astern: bool = back.dot(from - _threat) >= 0.0
	if Obstacles.segment(from, from + (back if astern else -back) * 16.0) < 1.0:
		return
	if astern:
		tk._unstick_t = 2.8
		tk._unstick_steer = randf_range(-0.4, 0.4)
	else:
		tk._push_t = 2.8
