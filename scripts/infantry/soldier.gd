class_name Soldier
extends Node3D
## An AI rifleman. The same body, the same rig and the same weapons as the
## player on foot -- he fires through `Firearm.fire`, his rounds are the same
## projectiles and a wall stops them the same way -- so what he can do to you is
## exactly what you can do to him.
##
## He is not in "hittable". That group is the radar picture and the lock list,
## and a man with a rifle has no business on either; rifle rounds and grenades
## look in "infantry" as well.

signal died(who, killer, head)

enum { ROAM, FIGHT, HUNT, COVER }

const RUN := 5.6
const JOG := 4.4
const WALK := 2.7
const BODY_R := 0.36
const SEE := 150.0

const UNIFORM := {
	0: [Color(0.27, 0.31, 0.22), Color(0.24, 0.27, 0.20), Color(0.15, 0.45, 1.0)],
	1: [Color(0.36, 0.30, 0.22), Color(0.17, 0.16, 0.15), Color(1.0, 0.16, 0.10)],
}

var team := 0
var health := 100.0
## Vest left, as `Walker.armour`.
var armour := 0.0
var alive := true
var arena: Node = null
var callsign := ""
var kit := "carbine"
## How good he is: quicker to react and tighter on the trigger above 1.
var skill := 1.0
var dmg_scale := 1.0

var body: Pilot
var gun: Dictionary = {}
## A can on whatever he carries that takes one: his shots are heard in the
## same yard and no further, as the player's are.
var quiet := false
## Teeth and hands, no rifle (`Zombie`): he closes on his man at `pace` and
## never stands off to shoot, drops nothing when he falls, and reaches out
## with both arms rather than carrying a weapon.
var melee_only := false
var pace := JOG

## His colours: the side's uniform, as `UNIFORM`.
func _uniform() -> Array:
	return UNIFORM.get(team, UNIFORM[1])

func _quiet_shot() -> bool:
	return quiet and Firearm.can_suppress(gun)

## His body, from above a step to the top of his head, inside a bridge deck.
func _in_deck(at: Vector3) -> bool:
	return Sim.roads.deck_overlaps(at, BODY_R, Sim.roads.BRIDGE_STEP + 0.1,
		0.98 if crouching else 1.75)

## Who hears a shot of his, and how far it carries.
func _report(from: Vector3) -> void:
	var q := _quiet_shot()
	arena.heard(from, team, 14.0 if q else 75.0)
	loud = 0.6 if q else 1.6
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var crouching := false
var state := ROAM
var target: Node3D = null

var _path := PackedVector2Array()
var _path_i := 0
var _goal := Vector3.INF
var _repath := 0.0
var _hold := 0.0
var _seen_at := Vector3.ZERO
var _seen_t := 99.0
var _acquired := 0.0
var _think := 0.0
var _alert := 0.0
var _rounds := 0
var _cd := 0.0
var _burst := 0
var _pause := 0.0
var _reload := 0.0
var _reload_span := 1.0
var _strafe := 0.0
var _strafe_t := 0.0
var _stuck := 0.0
var _was := Vector3.ZERO
## Times in a row the stuck check has found him not moving. A corner that the
## route keeps walking him back into is given up on after a few.
var _stuck_n := 0
## A sidestep off whatever has him wedged, and how long it lasts.
var _nudge := Vector3.ZERO
var _nudge_t := 0.0
## Seconds before he will try to walk up to the man he is fighting again.
var _close_block := 0.0
## How long he has been in the state he is in.
var _state_t := 0.0
var _last_state := ROAM
## Seconds with no enemy, no route and nothing happening: a man left standing
## in the road. Past a few, he is given somewhere to go.
var _idle := 0.0
var _steps_seen := 0
var _hurt_recent := 0.0
## Who last hit him, and for how much longer that matters.
var _shot_by: Node3D = null
var _shot_by_t := 0.0
## Seconds before he will go to ground behind something again, after the
## last place he went to was no use.
var _no_cover := 0.0
## What the cover he is going to was picked against, and when it is next
## looked at again.
var _cover_from := Vector3.INF
var _cover_check := 0.0
## How close to the spot is being in cover. A step off it, on a corner, is
## being back in view.
const COVER_AT := 0.7
var _last_head := false
var _kneel := false
var _last_amount := 0.0
var _last_low := false
## How pinned down he is, 0 to 1. Rounds going close past him put it up --
## a big round more than a small one, a near one more than a wide one -- and
## it drains away when they stop. A man under fire shoots worse and in
## shorter bursts, and past `PINNED` he stops what he was doing and gets
## behind something until it eases: which is what makes firing at somebody
## you cannot quite hit worth doing.
var _pinned := 0.0
var _pin_from := Vector3.ZERO
var _pin_try := 0.0
const PINNED := 0.6

func suppress(amount: float, from: Vector3) -> void:
	if not alive:
		return
	_pinned = minf(_pinned + amount / maxf(skill, 0.5), 1.0)
	_pin_from = from
	_alert = 8.0
	# he knows roughly where it is coming from, whether or not he saw it
	if target == null and _seen_t > 1.0:
		_seen_at = from
		_seen_t = 0.8

## Seconds left of not being able to see: a stun grenade went off in front of
## him. He loses whoever he was shooting at and cannot find anybody else.
var _blind := 0.0

func blind(secs: float) -> void:
	_blind = maxf(_blind, secs)
	target = null
	_acquired = 0.0
	_burst = 0
## Seconds since he last fired, near enough: a shot gives a man away.
var loud := 0.0
## What he carries on his back for the things a rifle does nothing to: "law"
## (an AT4) or "rpg" for armour, "stinger" for aircraft, or nothing.
var launcher := ""
var rounds_heavy := 3
var _heavy_cd := 4.0
var _heavy_aim := 0.0
var _heavy_at: Node3D = null
## The rig is posed every frame near the eye and less often further off: four
## limbs of two-bone IK and a weapon placed in the eye's frame is the most a
## man costs, and at a hundred and fifty metres nobody can see it run at a
## quarter of the frame rate. Staggered, so the squad does not all pose on the
## same frame.
var _anim_acc := 0.0
var _anim_n := 0
## A picture of a man the host is running, on a client in a session: posed
## from the host's packets, never thinking for himself, and anything that hits
## him is sent to the host to decide. See `NetUnits.net_units`.
var ghost := false
## Rounds fired, counted so a client can see each burst: see `ghost_shot`.
var shots := 0

var laser: IrLaser = null

## His body, as he is drawn: the side's uniform and kit.
func _dress() -> void:
	var u: Array = _uniform()
	body.build(u[0], u[1], u[2])

func _ready() -> void:
	body = Pilot.new()
	_dress()
	add_child(body)
	gun = Firearm.spec(kit)
	# nothing in the hands of a man who has no weapon: no rifle to hold
	if not melee_only:
		body.equip(gun)
	_rounds = int(gun["mag"])
	add_to_group("infantry")
	# Ours carry an IR laser, seen through night vision; theirs do not, which
	# is the whole advantage of owning the night.
	if team == 0 and not ghost:
		laser = IrLaser.new()
		add_child(laser)
	# moved at the frame rate, so there is nothing for the physics to smooth
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_think = randf() * 0.25
	_anim_n = randi() % 4
	_was = global_position
	rotation.y = yaw

func is_alive() -> bool:
	return alive

func hit_radius() -> float:
	return 0.9

func bullet_hit(from: Vector3, to: Vector3) -> Vector2:
	# against him as he is drawn (`Pilot.bullet_hit`), the column only when
	# there is no figure to ask
	var r: Vector2 = body.bullet_hit(from, to) if is_instance_valid(body) and body.visible \
		else Firearm.body_hit(global_position, crouching, from, to)
	if r.x > 0.0:
		# from the figure, by where it went in; the column only has a number
		var part: String = body.last_part if is_instance_valid(body) and body.visible else ""
		if part != "":
			_last_head = part == "head"
			_last_low = part.begins_with("thigh") or part.begins_with("shin")
		else:
			_last_head = r.x > 2.0
			_last_low = r.x < 0.9
		_shot_now = true
		_hit_dir = (to - from).normalized()
	return r

## The way the last round to find him was going.
var _hit_dir := Vector3.ZERO
## A moment after a hit when his feet are not his own.
var _stagger := 0.0

## Knocked by a round: his body (`Pilot.flinch`), a step the way it pushed
## him, and a moment before he is walking where he means to again.
func _knocked(push: Vector3, at_h: float, force: float) -> void:
	if not alive or ghost:
		return
	if is_instance_valid(body):
		body.flinch(push, at_h, force)
	var flat := Vector3(push.x, 0.0, push.z)
	if flat.length() > 0.01:
		vel += flat.normalized() * 2.6 * force
	_stagger = maxf(_stagger, 0.25 + 0.25 * force)

## Stabbed: thrown by it, and the wound (`Melee.strike`).
func melee_hit(push: Vector3, amount: float, from: Node) -> void:
	if not alive:
		return
	_knocked(push, 1.2, 1.4)
	var was: String = KillFeed.cause
	KillFeed.cause = "knife"
	take_hit(amount, from)
	KillFeed.cause = was

## His own knife: how far through the stab he is (-1 not stabbing), whether
## it has landed yet, and how long before he can again.
var _melee_t := -1.0
var _melee_done := false
var _melee_cd := 0.0

## A blast went off at `at`; `k` 1 on top of it, 0 at the edge of its reach.
func blast_push(at: Vector3, k: float) -> void:
	if not alive or ghost:
		return
	var away: Vector3 = global_position + Vector3(0, 0.9, 0) - at
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	if is_instance_valid(body):
		body.flinch(away, 1.2, 0.5 + 1.1 * k)
	vel += away * (2.0 + 7.0 * k)
	_stagger = maxf(_stagger, 0.35 + 0.6 * k)

## A round found him just now: the damage that follows is a round's, and he
## falls whole from it (`Ragdoll.fall`). Explosions do not come through here.
var _shot_now := false
var _last_shot := false

func eye() -> Vector3:
	return global_position + Vector3(0.0, 1.15 if crouching else 1.68, 0.0)

## Where to shoot a man: the middle of what is showing.
static func chest_of(n: Node3D) -> Vector3:
	if (n.get("prone") == true):
		return n.global_position + Vector3(0.0, 0.25, 0.0)
	var low: bool = (n.get("crouching") == true)
	return n.global_position + Vector3(0.0, 0.75 if low else 1.15, 0.0)

## What the last thing to hurt him was, for the kill feed: see `KillFeed`.
var last_cause := ""

## Full magazine again, from a supply drop.
func rearm() -> void:
	if not gun.is_empty():
		_rounds = int(gun["mag"])

func take_hit(amount: float, from: Node = null) -> void:
	if not alive:
		return
	if ghost:
		if amount > 0.0 and Sim.net != null and Sim.net.active:
			Sim.net.units.report_hit(self, amount, KillFeed.weapon_of(from), _last_head)
		_last_head = false
		return
	last_cause = KillFeed.weapon_of(from)
	_last_shot = _shot_now
	_shot_now = false
	if armour > 0.0:
		var taken: float = minf(amount * 0.5, armour)
		armour -= taken
		amount -= taken
	health -= amount
	_last_amount = amount
	if _last_shot and health > 0.0 and _hit_dir != Vector3.ZERO:
		_knocked(_hit_dir, 1.68 if _last_head else (0.5 if _last_low else 1.2),
			clampf(amount / 45.0, 0.3, 1.3))
	if amount >= 120.0:
		_last_head = false
	_hurt_recent = 2.5
	_alert = 8.0
	if from != null and is_instance_valid(from) and from is Node3D:
		# he knows roughly where it came from, whether or not he saw it --
		# and whoever he was busy with, the man hitting him comes first
		_shot_by = from as Node3D
		_shot_by_t = 4.0
		if target == null:
			_seen_at = (from as Node3D).global_position
			_seen_t = minf(_seen_t, 0.5)
		if state == COVER:
			# hit where he went to get out of it: it is not cover
			_cover_failed()
	if health <= 0.0:
		_die(from)

func _die(killer: Node) -> void:
	alive = false
	remove_from_group("infantry")
	var u: Array = _uniform()
	var world := get_parent()
	if not melee_only:
		Firearm.drop(world, kit, maxi(_rounds, int(float(gun["mag"]) * 0.5)),
			global_position + Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5)))
	var from_dir := Vector3.ZERO
	if is_instance_valid(killer) and killer is Node3D:
		from_dir = (global_position - (killer as Node3D).global_position).normalized()
	Ragdoll.fall(world, global_transform, vel, u[0], u[1], _last_amount, _last_head, _last_low,
		from_dir, 16.0, body, _last_shot)
	died.emit(self, killer if is_instance_valid(killer) else null, _last_head)
	queue_free()

## The side has a new plan. Drop whatever street he was wandering to and ask
## where his fire team is going now.
func new_orders() -> void:
	if state == ROAM:
		_goal = Vector3.INF
		_hold = 0.0

## Something loud happened over there.
func hear(at: Vector3) -> void:
	if not alive or target != null:
		return
	_alert = maxf(_alert, 6.0)
	if _seen_t > 1.5:
		_seen_at = at + Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0))
		_seen_t = 1.0

func _process(delta: float) -> void:
	if ghost:
		_ghost_tick(delta)
		return
	if not alive or not is_instance_valid(arena):
		if laser != null:
			laser.visible = false
		return
	if laser != null and body.has_gun():
		# down the barrel, wherever the barrel is pointing: a man running with
		# his rifle across his chest does not have his laser on his target
		var ldir: Vector3 = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
		if body.has_gun() and is_instance_valid(body.muzzle):
			ldir = -body.muzzle.global_transform.basis.z
		laser.aim(body.muzzle_pos() if body.has_gun() else eye(), ldir)
	delta = minf(delta, 0.1)
	_seen_t += delta
	_alert = maxf(_alert - delta, 0.0)
	_blind = maxf(_blind - delta, 0.0)
	_pinned = maxf(_pinned - delta * 0.22, 0.0)
	_pin_try = maxf(_pin_try - delta, 0.0)
	_hurt_recent = maxf(_hurt_recent - delta, 0.0)
	_shot_by_t = maxf(_shot_by_t - delta, 0.0)
	_no_cover = maxf(_no_cover - delta, 0.0)
	loud = maxf(loud - delta, 0.0)
	_think -= delta
	if _think <= 0.0:
		_think = 0.16 + randf() * 0.08
		var _ps := Sim.prof_at()
		_sense()
		_decide()
		_watchdog()
		Sim.prof_end(&"ai.sense", _ps)
	_acquired = _acquired + delta if is_instance_valid(target) else 0.0
	_state_t += delta
	if state != FIGHT and not is_instance_valid(target) and vel.length() < 0.5:
		_idle += delta
	else:
		_idle = 0.0
	var before := global_position
	var _ph := Sim.prof_at()
	var shouldered: bool = _heavy(delta)
	Sim.prof_end(&"ai.heavy", _ph)
	if shouldered:
		# the tube is on his shoulder: he stands, turns to it and lets go
		vel = Vector3.ZERO
		_pose(delta, Vector3.ZERO)
		return
	var _pm := Sim.prof_at()
	_move(delta)
	Sim.prof_end(&"ai.move", _pm)
	var _pf := Sim.prof_at()
	_shoot(delta)
	Sim.prof_end(&"ai.shoot", _pf)
	var _pp := Sim.prof_at()
	_pose(delta, (global_position - before) / maxf(delta, 0.001))
	Sim.prof_end(&"ai.pose", _pp)

# ---------------------------------------------------------------- heavy weapons
## Armour and aircraft. A rifleman can do nothing about either and does not
## try; the man with the tube looks for them every time he looks round, and
## when one is in reach and in sight it comes before anything else.
func _heavy(delta: float) -> bool:
	if launcher == "" or rounds_heavy <= 0:
		return false
	_heavy_cd -= delta
	if _heavy_aim > 0.0:
		if not is_instance_valid(_heavy_at) or not _heavy_at.is_alive():
			_heavy_aim = 0.0
			body.equip(gun)
			return false
		var to: Vector3 = _heavy_at.global_position - global_position
		yaw = rotate_toward(yaw, atan2(-to.x, -to.z), delta * 6.0)
		rotation.y = yaw
		var aim0: Vector3 = _heavy_at.global_position + Vector3(0, 1.4, 0) - eye()
		pitch = lerpf(pitch, atan2(aim0.y, Vector2(aim0.x, aim0.z).length()), clampf(delta * 8.0, 0.0, 1.0))
		state = FIGHT
		crouching = launcher == "law" or launcher == "rpg"
		_heavy_aim -= delta
		if _heavy_aim <= 0.0:
			var world := get_tree().current_scene
			var from: Vector3 = eye() + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.5
			var dir: Vector3 = (_heavy_at.global_position + Vector3(0, 1.2, 0) - from).normalized()
			if launcher == "law" or launcher == "rpg":
				# lead it, and miss by a little: it is a tube, not a gun sight
				var d: float = from.distance_to(_heavy_at.global_position)
				var lead := Vector3.ZERO
				if "linear_velocity" in _heavy_at:
					lead = (_heavy_at.linear_velocity as Vector3) * (d / 150.0)
				dir = (_heavy_at.global_position + lead + Vector3(0, 1.2 + d * 0.012, 0) - from).normalized()
				var b := Basis.looking_at(dir, Vector3.UP)
				dir = (b * Vector3(randfn(0.0, 0.016 / skill), randfn(0.0, 0.012 / skill), -1.0)).normalized()
				Firearm.rocket(world, self, team, Firearm.spec(launcher), from, dir)
			else:
				Firearm.sam(world, self, team, from, dir, _heavy_at)
			rounds_heavy -= 1
			_heavy_cd = 9.0 if launcher != "stinger" else 16.0
			loud = 2.5
			arena.heard(from, team)
			body.equip(gun)
		return true
	if _heavy_cd > 0.0:
		return false
	_heavy_cd = 0.7
	var best: Node3D = null
	var best_d := 1e9
	for n in get_tree().get_nodes_in_group("hittable"):
		if not is_instance_valid(n) or not n.has_method("is_alive") or not n.is_alive():
			continue
		if not ("team" in n) or n.team == team:
			continue
		var d2: float = eye().distance_to((n as Node3D).global_position)
		if launcher == "law" or launcher == "rpg":
			if not (n is Tank) or d2 > 170.0 or d2 < 9.0:
				continue
			if not Firearm.can_see(eye(), (n as Node3D).global_position + Vector3(0, 1.6, 0)):
				continue
		else:
			# A drone is fair game even where the aeroplanes are left alone:
			# it is the other side's eyes, and it is why he carries the tube.
			var drone: bool = n.is_in_group("drones")
			if not (n is Aircraft or drone) or (Sim.no_air_threat and not drone) \
					or d2 > 4000.0 or d2 < 150.0:
				continue
			var up: float = (n as Node3D).global_position.y - Sim.height_at(
				(n as Node3D).global_position.x, (n as Node3D).global_position.z)
			if up < 25.0 or not Firearm.can_see(eye(), (n as Node3D).global_position) \
					or not Sim.line_of_sight(eye(), (n as Node3D).global_position):
				continue
		if d2 < best_d:
			best_d = d2
			best = n
	if best == null:
		return false
	_heavy_at = best
	_heavy_aim = 1.1 / skill
	body.equip(Firearm.spec(launcher))
	return true

# --------------------------------------------------------------------- senses
func _sense() -> void:
	if _blind > 0.0:
		target = null
		return
	var from := eye()
	var facing := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var best: Node3D = null
	var best_d := SEE
	for n in arena.targets_of(team):
		if not is_instance_valid(n) or not n.is_alive():
			continue
		var at: Vector3 = chest_of(n)
		var d: float = from.distance_to(at)
		if d > SEE:
			continue
		# Eyes in the front of his head, unless something has his attention:
		# a man who has just been shot at looks round.
		var ahead: float = facing.dot((at - from).normalized())
		if _alert <= 0.0 and ahead < -0.15 and d > 7.0:
			continue
		if not Firearm.can_see(from, at) and ((n.get("prone") == true)
				or not Firearm.can_see(from, n.global_position + Vector3(0, 1.6, 0))):
			continue
		# stay on the one he is already shooting at unless another is much
		# nearer -- or is the one putting rounds into him
		var score: float = d * (0.75 if n == target else 1.0)
		if n == _shot_by and _shot_by_t > 0.0:
			score *= 0.4
		if score < best_d:
			best_d = score
			best = n
	if best != target:
		_acquired = 0.0
	target = best
	if best != null:
		_seen_at = best.global_position
		_seen_t = 0.0
		_alert = 8.0
		arena.contact(team, _seen_at)

func _decide() -> void:
	if state == COVER:
		# Somewhere the man he is fighting can see him is not cover. He knelt
		# there, waiting for the rounds to stop coming in, while they came
		# in from the man he could see -- never firing back, because a man in
		# cover does not shoot, and never leaving, because he was still
		# under fire: in the open, aiming at nothing, until he was dead.
		# -- unless the rounds are coming in too thick to come up into: then he
		# stays down and puts his weapon over the top blind (`_blind_fire`)
		if _arrived(COVER_AT) and is_instance_valid(target) and _pinned < PINNED:
			_cover_failed()
			return
		# Still cover? What made it -- a wall, a car, a cloud of smoke -- may
		# have been blown away or blown off, and the men he hid from move.
		if _arrived(COVER_AT):
			_cover_check -= 0.2
			if _cover_check <= 0.0:
				_cover_check = 0.5
				if not _still_covered():
					_cover_failed()
					return
		# stay put until the weapon is ready and the worst has passed
		if _arrived(COVER_AT):
			_kneel = true
			# and not while the rounds are still coming in
			if _reload <= 0.0 and _hold <= 0.0 and _pinned < PINNED * 0.6:
				_kneel = false
				state = HUNT
				_goal = Vector3.INF
		# Cover he cannot get to, or has been crouched behind for long
		# enough: back into it. He only came here to get out of the way.
		if _state_t > 9.0 or (_state_t > 4.0 and not _arrived(COVER_AT) and vel.length() < 0.3):
			_kneel = false
			state = HUNT
			_goal = Vector3.INF
		return
	# With his side being killed from the air, getting under a roof comes
	# before the man in front of him: in the street he is what the next pass
	# is aimed at. Once inside he fights from there like anyone else.
	if arena.has_method("under_air") and arena.under_air(team) and not arena.indoors(global_position):
		if _goal == Vector3.INF or not arena.indoors(_goal):
			var roof: Vector3 = arena.indoor_spot(global_position)
			if roof != Vector3.INF:
				_set_goal(roof)
		if _goal != Vector3.INF and arena.indoors(_goal):
			_kneel = false
			state = ROAM
			return
	var sheltering: bool = arena.has_method("under_air") and arena.under_air(team)
	# Pinned: behind something if there is something, and down where he is
	# if there is not.
	if _pinned > PINNED:
		_kneel = true
		if _pin_try <= 0.0 and _no_cover <= 0.0:
			_pin_try = 1.5
			var threat: Vector3 = Soldier.chest_of(target) + Vector3(0, 0.4, 0) \
				if is_instance_valid(target) else _pin_from
			var behind: Vector3 = arena.find_cover(global_position, threat, _threats(threat))
			if behind != Vector3.INF:
				_cover_from = threat
				state = COVER
				_set_goal(behind)
				_hold = randf_range(1.5, 3.0)
				return
	if is_instance_valid(target):
		var d: float = global_position.distance_to(target.global_position)
		# indoors with aircraft overhead: fights from the window, does not
		# go out after him
		if sheltering:
			_close_block = maxf(_close_block, 1.0)
		var hurt: bool = health < 45.0 and _hurt_recent > 0.0
		var dry: bool = _rounds <= 0 and d < 60.0
		if (hurt or dry) and _no_cover <= 0.0:
			var tp: Vector3 = Soldier.chest_of(target) + Vector3(0, 0.4, 0)
			var spot: Vector3 = arena.find_cover(global_position, tp, _threats(tp))
			if spot != Vector3.INF:
				_cover_from = tp
				state = COVER
				_set_goal(spot)
				_hold = randf_range(1.2, 2.6)
				return
		state = FIGHT
		return
	_kneel = false
	if _seen_t < 7.0 and not sheltering:
		state = HUNT
		if _goal == Vector3.INF or _goal.distance_to(_seen_at) > 4.0:
			_set_goal(_seen_at)
		return
	state = ROAM
	if _goal == Vector3.INF or (_arrived(3.0) and _hold <= 0.0):
		_set_goal(arena.objective_for(self))
		_hold = randf_range(2.0, 6.0)

## The other side's men who can see him from where they are, as the points
## a round would come from: the four nearest, leaving out `besides`.
func _threats(besides: Vector3 = Vector3.INF) -> Array:
	var me: Vector3 = global_position + Vector3(0, 1.1, 0)
	var found: Array = []
	for n in arena.targets_of(team):
		if not is_instance_valid(n) or not n.is_alive():
			continue
		var at: Vector3 = Soldier.chest_of(n) + Vector3(0, 0.4, 0)
		var d: float = at.distance_to(me)
		if d > SEE or (besides != Vector3.INF and at.distance_to(besides) < 1.0):
			continue
		if Firearm.can_see(me, at):
			found.append([d, at])
	found.sort_custom(func(x, y) -> bool: return float(x[0]) < float(y[0]))
	var out: Array = []
	for f in found.slice(0, 4):
		out.append(f[1])
	return out

## Is where he has gone to ground still hiding him -- from what it was picked
## against, and from anybody who can see him now?
func _still_covered() -> bool:
	if _cover_from != Vector3.INF and not arena.covered_from(global_position, _cover_from):
		return false
	return _threats().is_empty()

## Where he went to ground is no good: seen there, or hit there. Somewhere
## out of the line of whoever hit him if there is such a place near, and if not
## he fights from where he is, down on one knee, and does not try for cover
## again for a few seconds.
func _cover_failed() -> void:
	_no_cover = 5.0
	_hold = 0.0
	var threat := Vector3.INF
	if is_instance_valid(_shot_by) and _shot_by_t > 0.0 and _shot_by != target:
		threat = Soldier.chest_of(_shot_by) + Vector3(0, 0.4, 0)
	if threat != Vector3.INF:
		var spot: Vector3 = arena.find_cover(global_position, threat, _threats(threat))
		if spot != Vector3.INF and spot.distance_to(global_position) > 2.5 \
				and not (is_instance_valid(target) and Firearm.can_see(spot + Vector3(0, 1.1, 0),
					Soldier.chest_of(target))):
			_cover_from = threat
			state = COVER
			_set_goal(spot)
			return
	_kneel = is_instance_valid(target)
	state = FIGHT if is_instance_valid(target) else HUNT
	if state == HUNT:
		_seen_at = _shot_by.global_position if is_instance_valid(_shot_by) else _seen_at
		_seen_t = minf(_seen_t, 0.5)
		_set_goal(_seen_at)

## The things that leave a man standing still with a fight going on round
## him. Each one has a way out.
func _watchdog() -> void:
	if state != _last_state:
		_last_state = state
		_state_t = 0.0
		_idle = 0.0
	if _idle < 4.0:
		return
	if state == HUNT:
		# He got to where it came from and there is nobody there. Look
		# round the next corner rather than stare at the last one.
		_idle = 0.0
		var ang := randf() * TAU
		var probe: Vector3 = _seen_at + Vector3(cos(ang), 0.0, sin(ang)) * randf_range(10.0, 22.0)
		var near: Vector3 = arena.free_near(probe)
		if near == Vector3.INF:
			_seen_t = 99.0
			_goal = Vector3.INF
		else:
			_seen_at = near
			_set_goal(near)
	elif state == ROAM and _idle > 9.0:
		# a hold never runs past six: anything longer is a goal he will not reach
		_idle = 0.0
		_goal = Vector3.INF
		_hold = 0.0

func _at_goal(within: float) -> bool:
	return _goal != Vector3.INF \
		and Vector2(global_position.x - _goal.x, global_position.z - _goal.z).length() < within \
		and (not _goal_up or absf(global_position.y - _goal.y) < 1.6)

## As near as the route will take him. A goal across a wall or inside a
## courtyard with no way in gets a route that stops short of it, and a man who
## waited to be within a metre or two of the goal itself waited for ever.
func _route_done(within := 1.2) -> bool:
	if _goal == Vector3.INF or _path.is_empty():
		return true
	if _path_i < _path.size() - 1:
		return false
	var wp: Vector2 = _path[_path.size() - 1]
	return Vector2(wp.x - global_position.x, wp.y - global_position.z).length() < within

func _arrived(within: float) -> bool:
	return _at_goal(within) or _route_done(maxf(within, 0.5) if within < 1.2 else 1.2)

func _set_goal(at: Vector3) -> void:
	_goal = at
	_path_i = 0
	_repath = randf_range(2.0, 3.2)
	_path_y = PackedFloat32Array()
	_goal_up = false
	# Up or down a building's stairs: a route through its floors
	if _floors_route(at):
		return
	# Off the street fight's own grid -- a goal out of town, or a man who has
	# walked out of it -- the route is the map-wide one, which comes back in a
	# frame or two: until it does he heads straight for it.
	if Nav.current != null and arena != null and arena.has_method("covers") \
			and not (arena.covers(global_position) and arena.covers(at)):
		if _far_req < 0 or _far_goal.distance_to(at) > 8.0:
			if _far_req >= 0:
				Nav.current.cancel(_far_req)
			_far_goal = at
			_path = PackedVector2Array([Vector2(at.x, at.z)])
			_far_req = Nav.current.route(Nav.FOOT, global_position, at, _far_route)
		return
	var _pp := Sim.prof_at()
	_path = arena.path(global_position, at)
	Sim.prof_end(&"ai.path", _pp)

## The height of each point of `_path` where it matters -- on the stairs and
## the floors above the street -- and `NO_Y` where it does not. Empty for a
## route on the street alone.
var _path_y := PackedFloat32Array()
const NO_Y := -1e9
## The goal is up a building's stairs: he is not there until he is on its floor.
var _goal_up := false
## How fast he is falling: off a landing, or a floor that has gone.
var _vy := 0.0

## Carried by what he is standing on -- a ship under way (`CargoShip`): he
## goes with it by `d`, and so does everywhere he has in mind on it -- his
## route, his goal, where he last saw them, where he is posted.
func frame_shift(xf: Transform3D) -> void:
	var was_y: float = global_position.y
	global_position = xf * global_position
	var turn: float = atan2(-xf.basis.x.z, xf.basis.x.x)
	yaw += turn
	rotation.y += turn
	vel = xf.basis * vel
	# each at the height it is at -- the height of the floor it is on where
	# he has one, his own where not: under a deck that rolls, a point is
	# swung across by how high it is
	var here_y: float = was_y
	for i in _path.size():
		var py: float = _path_y[i] if i < _path_y.size() and _path_y[i] != NO_Y else here_y
		var q: Vector3 = xf * Vector3(_path[i].x, py, _path[i].y)
		_path[i] = Vector2(q.x, q.z)
		if i < _path_y.size() and _path_y[i] != NO_Y:
			_path_y[i] = q.y
	if _goal != Vector3.INF:
		_goal = xf * _goal
	if _far_goal != Vector3.INF:
		_far_goal = xf * _far_goal
	if _cover_from != Vector3.INF:
		_cover_from = xf * _cover_from
	_seen_at = xf * _seen_at
	_pin_from = xf * _pin_from
	_was = xf * _was
	var post: Vector3 = get_meta("post", Vector3.INF)
	if post != Vector3.INF:
		set_meta("post", xf * post)

## A goal on an upper floor, or a man on one: the way there is by the stairs
## (`BuildingShell.route`), the street legs of it on the fight's own grid.
## False when neither end is upstairs, or there is no way.
func _floors_route(at: Vector3) -> bool:
	if arena != null and arena.get("decks") != null:
		return _deck_route(at)
	if arena == null or TownSet.live.is_empty():
		return false
	var here: BuildingShell = TownSet.shell_at(global_position)
	var there: BuildingShell = TownSet.shell_at(at)
	var k0: int = here.level_at(global_position) if here != null else 0
	var k1: int = there.level_at(at) if there != null else 0
	if k0 <= 0 and k1 <= 0:
		return false
	var street := func(a: Vector3, b: Vector3) -> PackedVector3Array:
		var out := PackedVector3Array()
		var inside: BuildingShell = TownSet.shell_at(b)
		var flat: PackedVector2Array = arena.path_inside(a, b, inside) \
			if inside != null and arena.has_method("path_inside") else arena.path(a, b)
		for q in flat:
			out.append(Vector3(q.x, NO_Y, q.y))
		out.append(Vector3(b.x, NO_Y, b.z))
		return out
	var pts := PackedVector3Array()
	if here != null and here == there:
		pts = here.route(k0, global_position, k1, at, street)
	else:
		var from: Vector3 = global_position
		if here != null and k0 > 0:
			# down and out of the stairwell's door onto the ground floor
			var out_pt: Vector3 = here.door_points(0, here.flight_points(0)[0])[1]
			var down: PackedVector3Array = here.route(k0, from, 0, out_pt, street)
			if down.is_empty():
				return false
			pts.append_array(down)
			from = out_pt
		if there != null and k1 > 0:
			var up: PackedVector3Array = there.route(0, from, k1, at, street)
			if up.is_empty():
				return false
			pts.append_array(up)
		else:
			pts.append_array(street.call(from, at))
	if pts.is_empty():
		return false
	_path = PackedVector2Array()
	_path_y = PackedFloat32Array()
	for q in pts:
		_path.append(Vector2(q.x, q.z))
		_path_y.append(q.y)
	_goal_up = k1 > 0
	return true

## On a ship's decks every route is one of these: through its doors and up
## and down its stairs (`DeckPlan.route`), every point with its height.
func _deck_route(at: Vector3) -> bool:
	var pts: PackedVector3Array = (arena.get("decks") as DeckPlan).route(global_position, at)
	_path = PackedVector2Array()
	_path_y = PackedFloat32Array()
	for q in pts:
		_path.append(Vector2(q.x, q.z))
		_path_y.append(q.y)
	_goal_up = true
	return true

## A map-wide route, asked for when the goal was off the fight's grid.
var _far_req := -1
var _far_goal := Vector3.INF

func _far_route(pts: PackedVector3Array, _ok: bool) -> void:
	_far_req = -1
	if not is_instance_valid(self) or _goal == Vector3.INF or _goal.distance_to(_far_goal) > 8.0:
		return
	var p2 := PackedVector2Array()
	for p in pts:
		p2.append(Vector2(p.x, p.z))
	if p2.is_empty():
		p2.append(Vector2(_goal.x, _goal.z))
	_path = p2
	_path_y = PackedFloat32Array()
	_path_i = 0

# ------------------------------------------------------------------- movement
func _move(delta: float) -> void:
	_hold = maxf(_hold - delta, 0.0) if (_arrived(3.0) or state == COVER) else _hold
	_repath -= delta
	var wish := Vector3.ZERO
	var speed := JOG
	var face := yaw
	var fighting: bool = state == FIGHT and is_instance_valid(target)
	if fighting:
		var to: Vector3 = target.global_position - global_position
		var d: float = Vector2(to.x, to.z).length()
		face = atan2(-to.x, -to.z)
		var reach: float = float(gun["reach"])
		speed = WALK
		_close_block = maxf(_close_block - delta, 0.0)
		if melee_only:
			# Straight at him when there is nothing in the way, along the
			# streets when there is; and on him, not standing off.
			speed = pace
			if d < 1.1:
				wish = Vector3.ZERO
			elif d < 14.0 and absf(to.y) < 1.5 and Obstacles.segment(
					global_position + Vector3(0, 1.0, 0), target.global_position + Vector3(0, 1.0, 0)) >= 1.0:
				wish = Vector3(to.x, 0.0, to.z).normalized()
			else:
				if _repath <= 0.0 or _goal == Vector3.INF \
						or _goal.distance_to(target.global_position) > 3.0:
					_set_goal(target.global_position)
				wish = _along_path()
			_kneel = false
		elif d > reach * 1.15 and _close_block <= 0.0:
			# close the distance, along the streets rather than at the wall
			if _repath <= 0.0 or _goal == Vector3.INF:
				_set_goal(target.global_position)
			wish = _along_path()
			speed = JOG
			_kneel = false
		else:
			# Inside his weapon's reach he works the angle: a few steps one
			# way, a pause to shoot, a few steps back.
			_strafe_t -= delta
			if _strafe_t <= 0.0:
				_strafe_t = randf_range(0.6, 1.5)
				var roll := randf()
				_strafe = 0.0 if roll < 0.45 else (1.0 if roll < 0.72 else -1.0)
				_kneel = _strafe == 0.0 and d > 14.0 and randf() < 0.55
			var side := Vector3(-to.z, 0.0, to.x).normalized()
			wish = side * _strafe
			if d < 5.0:
				wish -= Vector3(to.x, 0.0, to.z).normalized() * 0.8
	else:
		# All the way into cover: a metre short of a corner is round it, in
		# view of whoever he was getting away from.
		if _goal != Vector3.INF and not _at_goal(0.35 if state == COVER else 1.0):
			# The same route to the same place, asked for again every couple of
			# seconds by every man who was walking anywhere: the town has not
			# moved, and from a point on the route the answer is the route. It
			# is only worth asking again when he is no longer on it -- pushed
			# off by the man beside him, or stepped round a corner -- and being
			# properly stuck has its own check below.
			if _repath <= 0.0 and state != COVER:
				_repath = randf_range(2.0, 3.2)
				if _off_route():
					_set_goal(_goal)
			wish = _along_path()
		speed = RUN if state == COVER else (WALK + 0.8 if (state == HUNT and _at_goal(14.0)) else JOG)
		if melee_only:
			speed = pace
		if wish.length() > 0.1:
			face = atan2(-wish.x, -wish.z)
		elif state == HUNT:
			var look: Vector3 = _seen_at - global_position
			face = atan2(-look.x, -look.z)
	if _nudge_t > 0.0:
		_nudge_t -= delta
		wish = wish * 0.35 + _nudge
	if _stagger > 0.0:
		# knocked: his feet are getting back under him
		_stagger -= delta
		wish *= 0.25
	crouching = _kneel and wish.length() < 0.1
	if crouching:
		speed = 1.8

	# keep off each other: two men in one doorway is one target
	for o in arena.friends_of(team):
		if o == self or not is_instance_valid(o):
			continue
		var gap: Vector3 = global_position - (o as Node3D).global_position
		gap.y = 0.0
		var gl: float = gap.length()
		if gl < 1.3 and gl > 0.01:
			wish += gap / gl * (1.3 - gl) * 1.6
	if wish.length() > 1.0:
		wish = wish.normalized()

	var flat := Vector3(vel.x, 0.0, vel.z).lerp(wish * speed, clampf(delta * 9.0, 0.0, 1.0))
	vel = flat
	var was := global_position
	var p: Vector3 = was + flat * delta
	# On the ground as it is drawn, the deck of a bridge, a floor, a flight
	# of stairs: what his legs reach for (see `Pilot._floor_under`), so they
	# do not fold into the grass or hang over it. Off the edge of one, he
	# falls.
	var under: float = Terrain.foot_ground(p.x, p.z, was.y, was + Vector3(0.0, 1.7, 0.0))
	if was.y - under < 0.45:
		p.y = under
		_vy = 0.0
	else:
		_vy -= 9.81 * delta
		p.y = maxf(under, was.y + _vy * delta)
		if p.y <= under:
			# a long way down hurts
			if _vy < -13.0:
				take_hit((-_vy - 13.0) * 7.5, null)
			_vy = 0.0
	var hit_id: int = Obstacles.blocks(p, BODY_R)
	# a shut door in his way: he opens it, and goes on through
	if Door.ran_into(hit_id, self, flat, false):
		hit_id = Obstacles.blocks(p, BODY_R)
	if hit_id >= 0:
		var try_x := Vector3(p.x, p.y, was.z)
		var try_z := Vector3(was.x, p.y, p.z)
		# Along the face he walked into, whichever way it is turned. Taking
		# the step a world axis at a time slid him along a wall square to
		# the axes and nothing else: against one set at an angle -- a block
		# on a skewed street, a wall across a corner -- both halves went in
		# and he stood pressed against it.
		var along: Vector3 = p + Obstacles.push_out(hit_id, p, BODY_R + 0.01)
		along.y = p.y
		# Already inside its margin where he stood -- come round a door's
		# frame on the diagonal, say: every step from there is "into the
		# wall", the one he is standing in too, and he stood in the frame.
		# Out to its face, however far that is.
		var held: bool = Obstacles.blocks(was, BODY_R) == hit_id
		if (held or along.distance_to(was) <= flat.length() * delta + 0.05) \
				and Obstacles.blocks(along, BODY_R) < 0:
			p = along
		elif Obstacles.blocks(try_x, BODY_R) < 0:
			p = try_x
		elif Obstacles.blocks(try_z, BODY_R) < 0:
			p = try_z
		else:
			p = Vector3(was.x, p.y, was.z)
	# and a bridge's deck, where it comes down low enough to walk into: not
	# in the obstacle field, so asked here. Already in one -- put down there,
	# or a span settled onto him -- he is let walk out of it.
	if _in_deck(p) and not _in_deck(was):
		var dx := Vector3(p.x, p.y, was.z)
		var dz := Vector3(was.x, p.y, p.z)
		if not _in_deck(dx) and Obstacles.blocks(dx, BODY_R) < 0:
			p = dx
		elif not _in_deck(dz) and Obstacles.blocks(dz, BODY_R) < 0:
			p = dz
		else:
			p = Vector3(was.x, was.y, was.z)
	global_position = p

	# Wanting to move and not moving is being stuck on a corner. Ask for the
	# route again from where he actually is, and step sideways off whatever
	# has him while it comes back.
	if wish.length() > 0.5:
		_stuck += delta
		if _stuck > 0.8:
			if _was.distance_to(p) < 0.35:
				_stuck_n += 1
				if Obstacles.blocks(p, BODY_R) >= 0 and _path_y.is_empty():
					# Inside something -- shouldered into it by the man beside
					# him, or put down on its edge. Every step from in there is
					# refused, the one he is standing in included, and he stood
					# in the wall for the rest of the match. Out to the nearest
					# clear ground.
					var out: Vector3 = arena.free_near(p)
					if out != Vector3.INF and out.distance_to(p) < 6.0:
						p = Vector3(out.x, p.y, out.z)
						global_position = p
				if _goal != Vector3.INF:
					_set_goal(_goal)
				_strafe = -_strafe if _strafe != 0.0 else 1.0
				_strafe_t = 0.6
				# Off the corner sideways: the strafe only counts in a fight,
				# and the same route walks him straight back into it.
				var flat_w := Vector3(wish.x, 0.0, wish.z).normalized()
				_nudge = Vector3(-flat_w.z, 0.0, flat_w.x) * (1.0 if randf() < 0.5 else -1.0)
				_nudge_t = 0.7
				if _stuck_n >= 4:
					_stuck_n = 0
					_give_up_goal()
			else:
				_stuck_n = 0
			_stuck = 0.0
			_was = p
	else:
		_stuck = 0.0
		_was = p

	yaw = rotate_toward(yaw, face, delta * (7.5 if fighting else 5.5))
	rotation.y = yaw
	var want_pitch := 0.0
	if fighting:
		var aim: Vector3 = Soldier.chest_of(target) - eye()
		want_pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
	pitch = lerpf(pitch, clampf(want_pitch, -1.2, 1.2), clampf(delta * 8.0, 0.0, 1.0))

## Somewhere he keeps failing to get to. Wherever it was, it is not worth it.
func _give_up_goal() -> void:
	_goal = Vector3.INF
	_hold = 0.0
	_path = PackedVector2Array()
	# In a fight the route to the target was asked for again on the very next
	# frame, and it was the route he had just failed to walk: he pressed into
	# the same corner for as long as the target stayed where it was. A few
	# seconds of working the angle from here instead.
	if state == FIGHT:
		_close_block = 3.0
	if state == COVER:
		_kneel = false
		state = HUNT
	elif state == HUNT:
		_seen_t = 99.0
		state = ROAM

## Has he strayed from the route he was given? True with no route at all.
func _off_route() -> bool:
	if _path_i >= _path.size():
		return true
	var wp: Vector2 = _path[_path_i]
	if _path_i < _path_y.size() and _path_y[_path_i] > NO_Y * 0.5 \
			and absf(_path_y[_path_i] - global_position.y) > 3.2:
		return true
	return Vector2(wp.x - global_position.x, wp.y - global_position.z).length() > 5.0

## The next stretch of the route, as a direction to walk in.
func _along_path() -> Vector3:
	while _path_i < _path.size():
		var wp: Vector2 = _path[_path_i]
		var to := Vector3(wp.x - global_position.x, 0.0, wp.y - global_position.z)
		# on the stairs a point is passed on its own floor, not under it
		var level_ok: bool = _path_i >= _path_y.size() or _path_y[_path_i] < NO_Y * 0.5 \
			or absf(_path_y[_path_i] - global_position.y) < 1.4
		if to.length() < (0.7 if _path_y.size() > 0 else 1.1) and level_ok \
				and _path_i < _path.size() - 1:
			_path_i += 1
			continue
		if to.length() < 0.3:
			return Vector3.ZERO
		return to.normalized()
	return Vector3.ZERO

# -------------------------------------------------------------------- shooting
func _shoot(delta: float) -> void:
	_melee_cd = maxf(_melee_cd - delta, 0.0)
	if _melee_t >= 0.0:
		_melee_t += delta / Melee.SPAN
		if not _melee_done and _melee_t >= Melee.STRIKE:
			_melee_done = true
			Melee.strike(self, Melee.victim(self, team, Vector3(-sin(yaw), 0.0, -cos(yaw))))
		if _melee_t >= 1.0:
			_melee_t = -1.0
		return
	# a man in arm's reach gets the knife, not the rifle: there is no time to
	# bring it round on him
	if is_instance_valid(target) and _melee_cd <= 0.0 and target.has_method("melee_hit"):
		var to: Vector3 = target.global_position - global_position
		var alive_t: bool = target.is_alive() if target.has_method("is_alive") else true
		if alive_t and absf(to.y) < 1.2 and Vector2(to.x, to.z).length() < Melee.REACH * 0.9:
			yaw = atan2(-to.x, -to.z)
			_melee_t = 0.0
			_melee_done = false
			_melee_cd = 1.1 / skill
			Melee.swish(self)
			return
	_cd = maxf(_cd - delta, 0.0)
	_pause = maxf(_pause - delta, 0.0)
	var world := get_tree().current_scene
	if _reload > 0.0:
		_reload -= delta
		if _reload <= 0.0:
			_rounds = int(gun["mag"])
			_near_sound("mag_in", -10.0)
		return
	if _rounds <= 0:
		_reload_span = float(gun["reload"]) * (3.2 if gun.get("shells", false) else 1.0)
		_reload = _reload_span
		_near_sound("mag_out", -11.0)
		return
	if state == COVER:
		_blind_fire(delta)
		return
	body.in_blind = Vector2.ZERO
	if state != FIGHT or not is_instance_valid(target) or not target.is_alive():
		_burst = 0
		return
	# It takes a moment to register a man and put the sights on him.
	var react: float = (0.28 if _alert > 0.0 else 0.55) / skill
	if _acquired < react:
		return
	var from: Vector3 = body.muzzle_pos()
	var mark: Vector3 = Soldier.chest_of(target)
	var d: float = from.distance_to(mark)
	if "vel" in target:
		mark += (target.vel as Vector3) * (d / float(gun["muzzle"]))
	var aim: Vector3 = (mark - from).normalized()
	var facing := Vector3(-sin(yaw), 0.0, -cos(yaw))
	if facing.dot(Vector3(aim.x, 0.0, aim.z).normalized()) < 0.96:
		return
	if _burst <= 0:
		if _pause > 0.0:
			return
		var is_auto: bool = gun["auto"]
		_burst = randi_range(3, 6) if is_auto else (1 if gun.get("shells", false) else randi_range(1, 2))
		if d > 45.0 and is_auto:
			_burst = randi_range(2, 3)
	if _cd > 0.0:
		return
	# his own cover, right in front of the muzzle
	if Obstacles.segment(from, from + aim * 2.2) < 1.0:
		_strafe = 1.0 if randf() < 0.5 else -1.0
		_strafe_t = 0.5
		_kneel = false
		_cd = 0.2
		return
	# How far off he is. Worse at range, worse on the move, worse at a target
	# that is moving, and much worse in the first moment after seeing it --
	# which is the moment you have to get behind something.
	var err: float = 0.0095 / skill
	err *= 1.0 + d / 80.0
	# his sight dead under an EMP: shooting over the irons he has left, or
	# along the barrel
	if float(Killstreaks.emp_t.get(team, 0.0)) > 0.0:
		err *= 2.6
	if vel.length() > 1.0:
		err *= 1.6
	if "vel" in target and (target.vel as Vector3).length() > 3.0:
		err *= 1.4
	if crouching:
		err *= 0.75
	# with rounds going past his head he is not taking aim, he is pointing
	err *= 1.0 + 2.2 * _pinned
	err *= 1.0 + 1.3 * exp(-(_acquired - react) * 1.5)
	var b := Basis.looking_at(aim, Vector3.UP)
	aim = (b * Vector3(randfn(0.0, err), randfn(0.0, err), -1.0)).normalized()
	# `dmg_scale` is the allowance made for the player, who is one man being
	# shot at by six. Between the two squads a round is a round.
	Firearm.fire(world, self, team, gun, from, aim, float(gun["ads"]) + 0.002,
		dmg_scale if target is Walker else 1.0, _quiet_shot())
	_report(from)
	body.kick(clampf(float(gun["kick"]) * 34.0, 0.3, 1.5))
	_rounds -= 1
	shots += 1
	_burst -= 1
	_cd = float(gun["cd"]) if gun["auto"] else maxf(float(gun["cd"]), 0.26) + randf() * 0.25
	if _burst <= 0:
		_pause = randf_range(0.35, 0.95) / skill * (1.0 + 2.0 * _pinned)

## Down behind cover with rounds coming in, he does not look over it -- but he
## can put his weapon over it, or round the side of it, and fire back towards
## where he last saw them: wild, and enough to make them keep their heads down
## too. A man in cover used to wait in silence until it was quiet.
var _blind_side := Vector2.ZERO
var _blind_look := 0.0
var blind_shots := 0

func _blind_fire(delta: float) -> void:
	var want := Vector2.ZERO
	var threat: Vector3 = _cover_from if _cover_from != Vector3.INF else _seen_at
	if is_instance_valid(target):
		threat = target.global_position
	var fresh: bool = _seen_t < 8.0 and threat != Vector3.INF
	if _arrived(COVER_AT) and fresh and _rounds > 0 \
			and threat.distance_to(global_position) < 90.0:
		_blind_look -= delta
		if _blind_look <= 0.0:
			_blind_look = 1.0
			_blind_side = _blind_way(threat)
		want = _blind_side
	var k: float = clampf(delta * 6.0, 0.0, 1.0)
	body.in_blind = body.in_blind.lerp(want, k)
	if want == Vector2.ZERO or body.in_blind.length() < 0.8:
		_burst = 0
		return
	# turned to them, behind the wall
	var to: Vector3 = threat - global_position
	yaw = lerp_angle(yaw, atan2(-to.x, -to.z), k)
	if _burst <= 0:
		if _pause > 0.0:
			return
		_burst = randi_range(3, 7) if bool(gun["auto"]) else randi_range(1, 3)
	if _cd > 0.0:
		return
	var from: Vector3 = body.muzzle_pos()
	var mark: Vector3 = threat + Vector3(randf_range(-2.0, 2.0), randf_range(0.6, 2.2), randf_range(-2.0, 2.0))
	var aim: Vector3 = (mark - from).normalized()
	var err: float = 0.06 / skill
	var b := Basis.looking_at(aim, Vector3.UP)
	aim = (b * Vector3(randfn(0.0, err), randfn(0.0, err), -1.0)).normalized()
	var world := get_tree().current_scene
	Firearm.fire(world, self, team, gun, from, aim, float(gun["hip"]) * 2.0,
		dmg_scale if threat == _seen_at else 1.0, _quiet_shot())
	_report(from)
	body.kick(clampf(float(gun["kick"]) * 34.0, 0.3, 1.5))
	_rounds -= 1
	shots += 1
	blind_shots += 1
	_burst -= 1
	_cd = float(gun["cd"]) if gun["auto"] else maxf(float(gun["cd"]), 0.3) + randf() * 0.3
	if _burst <= 0:
		_pause = randf_range(1.2, 2.8)

## Which way his weapon can get out from behind this cover towards `threat`:
## over the top (0, 1), round the left (-1, 0) or right (+1, 0), or not at all.
func _blind_way(threat: Vector3) -> Vector2:
	var p: Vector3 = global_position
	var to: Vector3 = threat - p
	to.y = 0.0
	if to.length() < 0.5:
		return Vector2.ZERO
	to = to.normalized()
	var right := Vector3(-to.z, 0.0, to.x)
	var hit_low: bool = Obstacles.segment(p + Vector3(0, 0.8, 0), p + Vector3(0, 0.8, 0) + to * 2.0) < 1.0
	var hit_top: bool = Obstacles.segment(p + Vector3(0, 1.75, 0), p + Vector3(0, 1.75, 0) + to * 2.0) < 1.0
	if not hit_low:
		return Vector2.ZERO          # nothing in front of him: that is not cover
	# round the end of it where there is one, low or high; over the top
	# only where there is not
	var probe_h: float = 0.8 if not hit_top else 1.3
	for sd in [1.0, -1.0]:
		var o: Vector3 = p + right * sd * 0.75 + Vector3(0, probe_h, 0)
		if Obstacles.segment(o, o + to * 2.0) >= 1.0:
			return Vector2(sd, 0.0)
	if not hit_top:
		return Vector2(0.0, 1.0)
	return Vector2.ZERO

func _near_sound(id: String, db: float) -> void:
	var ear := get_viewport().get_camera_3d()
	if ear != null and ear.global_position.distance_to(global_position) < 35.0:
		Sfx.play_at(get_tree().current_scene, id, global_position + Vector3(0, 1.3, 0),
			db, randf_range(0.95, 1.05), 40.0)

# ---------------------------------------------------------------------- figure
func _pose(delta: float, moved: Vector3) -> void:
	var ear := get_viewport().get_camera_3d()
	var far: float = 0.0 if ear == null else ear.global_position.distance_to(global_position)
	# as far as he looks, not as far as he is: through a scope a man at three
	# hundred metres fills as much of the screen as one at forty
	var looks: float = far
	var ear_fov: float = float(ear.get_meta(&"look_fov", ear.fov)) if ear != null else 74.0
	if ear_fov < 60.0:
		looks *= ear_fov / 60.0
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	body.in_move = Vector2(moved.dot(right), moved.dot(fwd))
	body.in_crouch = crouching
	body.in_air = 0
	body.in_pitch = pitch
	var busy: bool = state == FIGHT or state == COVER or (state == HUNT and _at_goal(14.0))
	body.in_ready = 1.0 if busy or _alert > 0.0 and moved.length() < 4.9 else 0.0
	body.in_ads = 1.0 if state == FIGHT else 0.0
	body.in_reload = (1.0 - clampf(_reload / _reload_span, 0.0, 1.0)) if _reload > 0.0 else -1.0
	body.in_rounds = _rounds
	body.in_foot_ik = far < 45.0
	# near enough to see him knocked about: kept a little further than it is
	# given, so a man walking the edge of it is not made and unmade
	body.in_physical = looks < (22.0 if body.in_physical else 18.0)
	if _melee_t >= 0.0:
		body.in_action = "stab"
		body.in_action_t = _melee_t
	elif body.in_action == "stab":
		body.in_action = ""
	_anim_acc += delta
	_anim_n += 1
	var every: int = 1 if looks < 60.0 else (2 if looks < 130.0 else 4)
	if _anim_n >= every:
		_anim_n = 0
		body.animate(_anim_acc)
		_anim_acc = 0.0
	if body.steps != _steps_seen:
		_steps_seen = body.steps
		if far < 32.0 and moved.length() > 1.0:
			Sfx.play_at(get_tree().current_scene, ["step_a", "step_b", "step_c"][randi() % 3],
				global_position, -13.0 if moved.length() > 4.0 else -19.0,
				randf_range(0.88, 1.1), 40.0)


# ------------------------------------------------------------------ in a session
## Eased onto where the host last put him, and animated by how he moved.
func _ghost_tick(delta: float) -> void:
	if not alive or not has_meta("target_pos"):
		return
	delta = minf(delta, 0.1)
	var before := global_position
	var want: Vector3 = get_meta("target_pos")
	if before.distance_to(want) > 6.0:
		global_position = want
	else:
		global_position = before.lerp(want, clampf(delta * 10.0, 0.0, 1.0))
	yaw = lerp_angle(yaw, float(get_meta("net_yaw", yaw)), clampf(delta * 12.0, 0.0, 1.0))
	rotation.y = yaw
	_pose(delta, (global_position - before) / maxf(delta, 0.001))

## The host's man fired: the flash, the report and a round down his line of
## sight that hurts nothing. What it hit comes over on its own.
func ghost_shot() -> void:
	if not alive or gun.is_empty() or not is_inside_tree():
		return
	var world := get_tree().current_scene
	var aim := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var muzzle: Vector3 = body.muzzle_pos() if body != null and body.has_gun() else eye()
	Effects.muzzle_flash(world, muzzle + aim * 0.12, aim, Firearm.flash_of(gun))
	Firearm.report(world, gun, muzzle)
	var cp: Tracer = Effects.bullet(world, muzzle, aim * float(gun["muzzle"]), null, 0.0, team, 1.0, 3.5,
		Firearm.drag_of(gun), 0.0, String(gun.get("id", "")))
	# what it was, for the wound it leaves here (`Wounds`)
	if cp != null:
		cp.wound_power = float(gun.get("dmg", 26.0))
		cp.wound_through = float(gun.get("pen", 0.0)) >= Tracer.MAN_COST

## The host says he died: he falls here the way he fell there.
func ghost_die(head: bool) -> void:
	if not alive:
		return
	alive = false
	remove_from_group("infantry")
	var u: Array = _uniform()
	if is_instance_valid(arena) and arena.has_method("forget_ghost"):
		arena.forget_ghost(self)
	Ragdoll.fall(get_tree().current_scene, global_transform, Vector3.ZERO, u[0], u[1],
		100.0, head, false, Vector3.ZERO, 16.0, body)
	queue_free()
