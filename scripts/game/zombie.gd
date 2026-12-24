class_name Zombie
extends Soldier
## One of the dead, out in the country of ZOMBIE SURVIVAL (`ZombieLand`).
##
## A `Soldier` underneath -- the same routes, doors, hits and ragdoll -- with
## everything a soldier does taken out of him. He is somebody who used to live
## here: a shopkeeper, a postman, a woman in a raincoat, in what they had on,
## torn up, some of them missing a hand or an arm (`Pilot.build_civilian`).
## He carries nothing and drops nothing.
##
## Left alone he mills about where he is, slowly, going nowhere. He sees the
## living if they are in front of him and not far off, and hears them close by
## whichever way he faces; a shot, a car, a man running brings him to where
## the noise was. Once he has somebody he walks at them -- or, one in a few, he
## runs -- and does not stop until he gets there or has lost them for long
## enough to forget. When he finds one he moans, and the others near him come
## too: that is how a street fills up.

## What a bite takes off, and how long between them.
var bite := 20.0
var bite_every := 1.3
## Bites that landed, for the harness.
var bites := 0
## A runner: comes at you at a run, not a walk.
var runner := false
## Where he was put down, and the cell of the country he belongs to.
var home := Vector3.ZERO
var cell := Vector2i.ZERO
## How far he sees the living in front of him, and hears them all round.
const SIGHT := 55.0
const NEAR := 9.0
## Lost for this long, he gives up and goes back to milling about.
const FORGET := 9.0
## The moan that brings the others, and how far it carries.
const CALL_R := 28.0
## Milling about: slow, and not far from where he stands.
const MILL := 0.55
const MILL_R := 14.0

var _rag := {}
var _lost_t := 0.0

## Clothes off the street: what people wear, in what colours they wear it.
const SHIRTS := [Color(0.62, 0.60, 0.55), Color(0.25, 0.32, 0.48), Color(0.55, 0.18, 0.16),
	Color(0.80, 0.78, 0.72), Color(0.30, 0.38, 0.26), Color(0.45, 0.40, 0.52),
	Color(0.70, 0.55, 0.30), Color(0.18, 0.18, 0.20), Color(0.52, 0.60, 0.66),
	Color(0.85, 0.70, 0.62), Color(0.35, 0.22, 0.30)]
const TROUSERS := [Color(0.18, 0.22, 0.34), Color(0.22, 0.20, 0.18), Color(0.40, 0.36, 0.28),
	Color(0.14, 0.14, 0.15), Color(0.32, 0.34, 0.36), Color(0.45, 0.42, 0.38),
	Color(0.20, 0.26, 0.40)]
const JACKETS := [Color(0.15, 0.15, 0.16), Color(0.38, 0.30, 0.20), Color(0.55, 0.50, 0.20),
	Color(0.22, 0.28, 0.20), Color(0.60, 0.20, 0.16), Color(0.25, 0.30, 0.42)]
const HAIR := [Color(0.10, 0.08, 0.06), Color(0.30, 0.20, 0.12), Color(0.55, 0.45, 0.30),
	Color(0.45, 0.45, 0.45), Color(0.62, 0.30, 0.15)]
## Skin gone grey and green, from paler to darker.
const SKIN := [Color(0.56, 0.58, 0.48), Color(0.48, 0.50, 0.40), Color(0.40, 0.40, 0.33),
	Color(0.62, 0.60, 0.52), Color(0.33, 0.33, 0.27), Color(0.52, 0.55, 0.50)]

## What he looks like and how he moves, all from one number, so the same
## seed is the same man.
static func roll(seed_n: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	var lost: Array = []
	var roll_lost: float = r.randf()
	if roll_lost < 0.10:
		lost.append("fore_l" if r.randf() < 0.5 else "fore_r")
	elif roll_lost < 0.22:
		lost.append("hand_l" if r.randf() < 0.5 else "hand_r")
	elif roll_lost < 0.25:
		lost.append_array(["hand_l", "fore_r"] if r.randf() < 0.5 else ["fore_l", "hand_r"])
	# who he was (`Look`), and what has been done to him since
	var l: Dictionary = Look.random(seed_n, true)
	l.merge({
		"shirt": l["top_col"],
		"trousers": l["bottom_col"],
		"lost": lost,
		"wounds": r.randi_range(3, 9),
		"ribs": r.randf() < 0.22,
		"guts": r.randf() < 0.18,
		"torn_jaw": r.randf() < 0.15,
		"rot": r.randf_range(0.2, 1.0),
		"arms": [0, 0, 1, 1, 2, 3][r.randi() % 6],
		"limp": [-1.0, 0.0, 0.0, 1.0][r.randi() % 4],
		"loll": r.randf_range(-1.0, 1.0),
	}, true)
	return l

func _init() -> void:
	melee_only = true
	kit = "pistol"
	quiet = true

## Set before he is added: what he looks like (`roll`).
func dress(look: Dictionary) -> void:
	_rag = look

func _uniform() -> Array:
	var sh: Color = _rag.get("shirt", Color(0.4, 0.4, 0.4))
	var legs: Color = _rag.get("trousers", Color(0.2, 0.2, 0.2))
	return [sh, legs, Color(0, 0, 0, 0)]

func _dress() -> void:
	if _rag.is_empty():
		_rag = roll(randi())
	body.build_civilian(_rag)
	body.shamble = 0.75 if runner else 1.0
	body.arms_style = int(_rag.get("arms", 0))
	body.limp = 0.0 if runner else float(_rag.get("limp", 0.0))
	body.loll = float(_rag.get("loll", 0.0))

func _ready() -> void:
	super._ready()
	if laser != null:
		laser.queue_free()
		laser = null
	_rounds = 0
	# one-armed, he has half the reach and half the grip
	if body.lost.size() > 0:
		bite *= 0.8

## Who he notices: what he can see in front of him, what is right beside him,
## and -- once he has somebody -- that same one for as long as he is near.
func _sense() -> void:
	var from := eye()
	var facing := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var best: Node3D = null
	var best_d := INF
	for n in arena.targets_of(team):
		if not is_instance_valid(n) or not n.is_alive():
			continue
		var at: Vector3 = (n as Node3D).global_position + Vector3(0, 1.0, 0)
		var d: float = from.distance_to(at)
		var noticed := false
		if n == target and d < SIGHT * 1.4 and _lost_t < FORGET:
			# already after him: he keeps on, seen or not, for a while
			noticed = true
		elif d < NEAR * (0.5 if n.get("crouching") == true else 1.0):
			noticed = true
		elif d < SIGHT * (0.6 if n.get("crouching") == true else 1.0):
			var ahead: float = facing.dot((at - from).normalized())
			if ahead > -0.1 and Firearm.can_see(from, at):
				noticed = true
		if noticed and d < best_d:
			best_d = d
			best = n
	if best != null:
		var fresh: bool = target == null
		if best == target and not Firearm.can_see(from, (best as Node3D).global_position + Vector3(0, 1.0, 0)) \
				and best_d > NEAR:
			_lost_t += 0.2
		else:
			_lost_t = 0.0
		target = best
		_seen_at = best.global_position
		_seen_t = 0.0
		_alert = 8.0
		if fresh:
			_groan()
	else:
		target = null

## Found one: a moan, and the dead within earshot come to it.
func _groan() -> void:
	Sfx.play_at(get_tree().current_scene, "hurt", global_position + Vector3(0, 1.6, 0),
		-8.0, randf_range(0.45, 0.6), 45.0)
	if arena.has_method("heard"):
		arena.heard(global_position, -1, CALL_R)

func _decide() -> void:
	_kneel = false
	_pinned = 0.0
	if is_instance_valid(target):
		state = FIGHT
		return
	if _seen_t < 20.0 and _seen_at != Vector3.ZERO:
		# where the noise was, or where he last had somebody
		state = HUNT
		if _goal == Vector3.INF or _goal.distance_to(_seen_at) > 4.0:
			_set_goal(_seen_at)
		if _arrived(2.5):
			_seen_t = 99.0
			_goal = Vector3.INF
		return
	state = ROAM
	if _goal == Vector3.INF or (_arrived(1.5) and _hold <= 0.0):
		# a few steps one way, stand, a few steps another
		var ang := randf() * TAU
		var to: Vector3 = home + Vector3(cos(ang), 0.0, sin(ang)) * randf_range(2.0, MILL_R)
		_mill_to(to)
		_hold = randf_range(2.0, 7.0)

## A short walk in a straight line: no route asked for. Whatever is in the way
## he walks into and slides along, which is how they move.
func _mill_to(at: Vector3) -> void:
	_goal = at
	_path = PackedVector2Array([Vector2(at.x, at.z)])
	_path_y = PackedFloat32Array()
	_path_i = 0
	_goal_up = false

## A noise: he goes to it.
func hear(at: Vector3) -> void:
	if not alive or is_instance_valid(target):
		return
	_seen_at = at + Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0))
	_seen_t = 0.0

# ------------------------------------------------------------------ gore
## Where the last round went into him, and which way.
var _gore_at := Vector3.INF
var _gore_dir := Vector3.ZERO
## What each limb has taken: past `SEVER` it comes off.
var _limb: Dictionary = {}
const SEVER := 45.0

func bullet_hit(from: Vector3, to: Vector3) -> Vector2:
	var r: Vector2 = super.bullet_hit(from, to)
	if r.x > 0.0:
		_gore_at = from.lerp(to, r.y)
		_gore_dir = (to - from).normalized()
	return r

## Shot, he comes apart: the round's way out of him sprays, an arm hit hard
## enough comes off at the elbow, and the round that kills him through the
## head takes the head. What lands is on the ground under him for a while.
func take_hit(amount: float, from: Node = null) -> void:
	if alive and _gore_at != Vector3.INF and is_instance_valid(body):
		_gore(amount)
	_gore_at = Vector3.INF
	super.take_hit(amount, from)

func _gore(amount: float) -> void:
	var world: Node = get_parent()
	var at: Vector3 = _gore_at
	var dir: Vector3 = _gore_dir
	if world == null or not Effects.seen(at, 0.5):
		return
	var part: String = body.last_part
	Effects.gore_burst(world, at + dir * 0.18, dir, 3 + int(amount / 12.0), 2.5 + amount / 25.0)
	if randf() < 0.4:
		Effects.blood_pool(world, Vector3(at.x, Sim.height_at(at.x, at.z), at.z) + dir * randf_range(0.3, 1.2),
			randf_range(0.25, 0.6))
	var skin: Color = _rag.get("skin", Color(0.5, 0.5, 0.42))
	if part == "":
		return
	_limb[part] = float(_limb.get(part, 0.0)) + amount
	var lethal: bool = health - amount <= 0.0
	if part == "head" and lethal and (amount >= 55.0 or randf() < 0.5):
		var h: Vector3 = body.sever("head")
		if h != Vector3.INF:
			for i in 7:
				var col: Color = [skin, Pilot.BLOOD, Pilot.BONE, Color(0.55, 0.40, 0.42)][i % 4]
				Effects.chunk(world, h, dir * randf_range(3.0, 7.0)
					+ Vector3(randf_range(-2, 2), randf_range(1.0, 4.0), randf_range(-2, 2)),
					Vector3.ONE * randf_range(0.04, 0.09), col, 40.0)
			Effects.gore_burst(world, h, dir + Vector3.UP * 0.3, 16, 6.0)
	elif part.begins_with("fore") or part.begins_with("arm"):
		if float(_limb[part]) >= SEVER:
			var a: Vector3 = body.sever(part)
			if a != Vector3.INF:
				Effects.chunk(world, a, dir * 4.0 + Vector3(0, 2.0, 0), Vector3(0.09, 0.30, 0.09), skin, 60.0)
				Effects.gore_burst(world, a, dir, 10, 4.5)
				bite *= 0.8

## Rounds going past do not make him duck.
func suppress(_amount: float, _from: Vector3) -> void:
	pass

func _process(delta: float) -> void:
	# milling about is slow; going for something is his own pace
	var want: float = _pace if state != ROAM else _pace * MILL
	pace = lerpf(pace, want, clampf(delta * 3.0, 0.0, 1.0))
	super._process(delta)

## His walking speed, when he has somewhere to go.
var _pace := 2.4

func set_pace(p: float) -> void:
	_pace = p
	pace = p

## Hands and teeth: a lunge when he is near enough, a bite at the end of it.
func _shoot(delta: float) -> void:
	_melee_cd = maxf(_melee_cd - delta, 0.0)
	if _melee_t >= 0.0:
		_melee_t += delta / Melee.SPAN
		if not _melee_done and _melee_t >= Melee.STRIKE:
			_melee_done = true
			var v: Node3D = Melee.victim(self, team, Vector3(-sin(yaw), 0.0, -cos(yaw)))
			# The man he went for, if he is still in reach: the player on
			# foot is not in "infantry" (`Melee.victim` looks there).
			if v == null and is_instance_valid(target) and _in_reach(target):
				v = target
			if v != null:
				_bite(v)
		if _melee_t >= 1.0:
			_melee_t = -1.0
		return
	if not is_instance_valid(target) or _melee_cd > 0.0 or _stagger > 0.0:
		return
	if _in_reach(target, 0.85):
		var to: Vector3 = target.global_position - global_position
		yaw = atan2(-to.x, -to.z)
		_melee_t = 0.0
		_melee_done = false
		_melee_cd = bite_every
		Melee.swish(self)

## How far he can get his hands on `n` from: a man is an arm's length; a car
## is its own size and an arm.
func _reach_of(n: Node3D) -> float:
	if n is Tank:
		return (n as Tank).hull_radius() + 0.9
	return Melee.REACH

## Close enough to grab, on his level, and nothing solid between them.
func _in_reach(n: Node3D, k := 1.0) -> bool:
	if not is_instance_valid(n) or (n.has_method("is_alive") and not n.is_alive()):
		return false
	var to: Vector3 = n.global_position - global_position
	if absf(to.y) > 1.6 or Vector2(to.x, to.z).length() > _reach_of(n) * k:
		return false
	if n is Tank:
		return true
	return Obstacles.segment(global_position + Vector3(0, 1.1, 0), n.global_position + Vector3(0, 1.1, 0)) >= 1.0

func _bite(v: Node3D) -> void:
	var dir: Vector3 = v.global_position - global_position
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(-sin(yaw), 0.0, -cos(yaw))
	if v is Tank:
		# beating on the bodywork, where he is at it: the lamps, a door, the
		# glass, the radiator (`CarPanels.melee`)
		var t := v as Tank
		var lp: Vector3 = t.to_local(global_position + Vector3(0, 1.0, 0))
		var at: Vector3 = t.to_global(lp.clamp(t.bounds.position, t.bounds.end))
		var cp := CarPanels.of(t)
		if cp != null:
			cp.melee(at, dir, bite, self)
		else:
			Sfx.play_at(get_tree().current_scene, "impact_hard", at, -10.0, randf_range(0.7, 0.9), 40.0)
			t.take_hit(bite * 0.1, self)
		return
	bites += 1
	Sfx.play_at(get_tree().current_scene, "hit_body", v.global_position + Vector3(0, 1.1, 0),
		-4.0, randf_range(0.7, 0.85), 40.0)
	if v.has_method("melee_hit"):
		v.call("melee_hit", dir, bite, self)
	elif v.has_method("take_hit"):
		v.call("take_hit", bite, self)
