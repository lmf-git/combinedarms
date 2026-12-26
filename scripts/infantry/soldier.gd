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

enum { ROAM, FIGHT, HUNT, COVER, FETCH, LAY, DAZED }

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
## In the JUGGERNAUT's suit: it takes four fifths of every hit and not half, and he goes at a
## walk under it.
var suited := false
const SUIT_PACE := 0.62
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
## What there is to be seen of the man he is on: nothing just now, his head over what he
## is behind, or the middle of him. How long he has been on him, and how long ago it was
## that there was anything to see. See `_sense`.
enum { NOTHING, HEAD, BODY }
var _shows: int = NOTHING
var _on_t := 0.0
var _hid_t := 0.0
var _since_look := 0.0
## Whether there is a way from his weapon to him as well, as of the last look and as of the
## last time he went to pull the trigger; how long there has not been one; and the place he
## is going to that there is one from (`_look_for_a_shot`).
var _line := false
var _bore := true
var _bore_t := 0.0
var _no_line := 0.0
var _spot := Vector3.INF
var _spot_wait := 0.0
## Closing with him though he is in reach: there was nowhere near to shoot at him from.
var _press := 0.0
## Knelt, there was something in front of his barrel: he stays up for a while.
var _stay_up := 0.0
## Where the man he is after was when he set off, whether he is going round (1) or straight
## in (2), and how much longer he looks at the place from the side first (`_hunt`).
var _hunt_at := Vector3.INF
var _hunt_leg := 0
var _hunt_look := 0.0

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

## Seconds left of not being able to see.
var _blind := 0.0

## The smoke and the glare of a fire he is in: he loses whoever he was on, and does what he
## was doing without him (`_sense`) -- which is to get out of it (`_out_of_the_fire`).
func blind(secs: float) -> void:
	_blind = maxf(_blind, secs)
	_let_him_go()

## A stun grenade went off in front of him. He lets go of everything -- the man he was on,
## where he was going, the tube on his shoulder -- and what he does instead is settled
## there and then, by lot: down on a knee with an arm over his eyes, groping about on his
## feet, or firing blind at where he last had somebody. (He used to lose his man, and walk
## on along his route as if nothing had happened to him.)
enum { DOWN, GROPING, WILD }
var _reels: int = DOWN
var _reel_way := Vector3.ZERO
var _reel_t := 0.0

func dazzle(secs: float) -> void:
	if ghost or not alive or secs < 0.2:
		return
	_blind = maxf(_blind, secs)
	if state == DAZED:
		return
	_let_him_go()
	_leave_off()
	if _heavy_aim > 0.0:
		_heavy_aim = 0.0
		_heavy_cd = 4.0
		body.equip(gun)
	_burst = 0
	_reload = 0.0
	var roll := randf()
	if melee_only or (roll < 0.35 and _may_grope()):
		_reels = GROPING
	else:
		_reels = WILD if roll > 0.72 and _rounds > 0 and _seen_t < 7.0 else DOWN
	state = DAZED
	_kneel = _reels == DOWN
	_reel_t = 0.0
	_reel_way = Vector3.ZERO
	_goal = Vector3.INF

## On the ground, where there is room to blunder about in: not up at a window, nor on the
## deck of a ship.
func _may_grope() -> bool:
	return arena.get("decks") == null \
		and global_position.y - Sim.height_at(global_position.x, global_position.z) < 1.2

## He can see again: wide awake, and after whoever it was if he had somebody.
func _come_round() -> void:
	state = HUNT if _seen_t < 7.0 else ROAM
	_kneel = false
	_goal = Vector3.INF
	_alert = 8.0
	_cd = maxf(_cd, 0.25)

## What his feet do meanwhile: nothing, or a few steps this way and a few that. [which way
## to go, which way to face]
func _blunder(delta: float) -> Array:
	_reel_t -= delta
	if _reel_t <= 0.0:
		_reel_t = randf_range(0.4, 0.9)
		var a: float = randf() * TAU
		_reel_way = Vector3(cos(a), 0.0, sin(a)) * randf_range(0.3, 1.0)
	match _reels:
		GROPING:
			return [_reel_way, lerp_angle(yaw, atan2(-_reel_way.x, -_reel_way.z), 0.35)]
		WILD:
			# backing off from where they were, his barrel wandering about over it
			var to: Vector3 = _seen_at - global_position
			var at: float = atan2(-to.x, -to.z) + _reel_way.x * 0.35
			return [(_reel_way * 0.5 - Vector3(to.x, 0.0, to.z).limit_length(1.0) * 0.5), at]
	return [Vector3.ZERO, yaw]

## Seconds since he last fired, near enough: a shot gives a man away.
var loud := 0.0
## What he carries on his back for the things a rifle does nothing to: "law"
## (an AT4), "rpg" or "javelin" for armour, "stinger" for aircraft, or nothing.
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

## Into the juggernaut's suit, with the gun that goes with it. On another machine's picture of
## him, only how he looks.
func suit_up() -> void:
	suited = true
	var was: Pilot = body
	body = Pilot.new()
	_dress()
	body.plate()
	add_child(body)
	if is_instance_valid(was):
		was.queue_free()
	if ghost:
		body.equip(gun)
		return
	_leave_off()
	armour = Walker.JUGG_ARMOUR
	health = 100.0
	launcher = ""
	frags = 0
	smokes = 0
	flashes = 0
	if side_out:
		_swap()
	kit = "minigun"
	_in_hand(Firearm.spec(kit))
	_rounds = int(gun["mag"])
	_spare = 0

func _ready() -> void:
	body = Pilot.new()
	_dress()
	add_child(body)
	gun = Firearm.spec(kit)
	# nothing in the hands of a man who has no weapon: no rifle to hold
	if not melee_only:
		body.equip(gun)
	_rounds = int(gun["mag"])
	_spare = Soldier.spare_of(gun)
	side_kit = "pistol" if team == 0 else "makarov"
	_put_by = [int(Firearm.spec(side_kit)["mag"]), Soldier.spare_of(Firearm.spec(side_kit))]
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

## Where to shoot a man: the middle of him, or of a gun or a dog that has no chest.
static func chest_of(n: Node3D) -> Vector3:
	if n.has_method(&"middle"):
		return n.middle()
	if (n.get("prone") == true):
		return n.global_position + Vector3(0.0, 0.25, 0.0)
	var low: bool = (n.get("crouching") == true)
	return n.global_position + Vector3(0.0, 0.75 if low else 1.15, 0.0)

## His head: what there is of a man who is behind something and looking over it, or round
## the end of it.
static func head_of(n: Node3D) -> Vector3:
	if n.has_method(&"head_at"):
		return n.head_at()
	return n.global_position + Vector3(0.0, 1.08 if n.get("crouching") == true else 1.62, 0.0)

## What the last thing to hurt him was, for the kill feed: see `KillFeed`.
var last_cause := ""

# --------------------------------------------------------- what he has to shoot with
## The rounds he has for what is in his hands, besides those in it; what he carries for
## when there is nothing in his rifle and no time to see to it; and what there is in
## whichever of the two is put by, [in it, besides]. He had one magazine that never ended:
## he changed it in the road, with somebody ten metres off, for as long as he lived.
var _spare := 0
var side_kit := "pistol"
var side_out := false
var _put_by := [0, 0]
## Nearer than this with an empty rifle, it is the pistol and not another magazine.
const DRAW_AT := 24.0

## What a man sets out with for `g`, besides what is in it.
static func spare_of(g: Dictionary) -> int:
	return int(g["spare"]) * (1 if g.get("shells", false) else int(g["mag"]))

## Every magazine full again, and something to throw: from a supply drop.
func rearm() -> void:
	if gun.is_empty() or melee_only:
		return
	_rounds = int(gun["mag"])
	_spare = Soldier.spare_of(gun)
	var by: Dictionary = Firearm.spec(kit if side_out else side_kit)
	_put_by = [int(by["mag"]), Soldier.spare_of(by)]
	frags = maxi(frags, 1)
	smokes = maxi(smokes, 1)
	flashes = maxi(flashes, 1)
	if charge != "":
		charges = maxi(charges, 1)
	if launcher != "" and launcher != "javelin":
		rounds_heavy = maxi(rounds_heavy, 2)

## The next thing that he is short of, out of a box of ammunition (`Charge`), as `Walker.top_up`.
func top_up() -> float:
	if melee_only or suited or gun.is_empty():
		return 0.0
	var g: Dictionary = Firearm.spec(kit)
	var full: int = Soldier.spare_of(g)
	var more: int = 6 if g.get("shells", false) else int(g["mag"])
	if side_out and int(_put_by[1]) < full:
		_put_by[1] = mini(int(_put_by[1]) + more, full)
		return 2.2
	if not side_out and _spare < full:
		_spare = mini(_spare + more, full)
		return 2.2
	if frags < 1:
		frags += 1
	elif smokes < 1:
		smokes += 1
	elif launcher != "" and launcher != "javelin" and rounds_heavy < 2:
		rounds_heavy += 1
	else:
		return 0.0
	return 9.0

## What is left for the rifle, wherever it is.
func _for_rifle() -> int:
	return int(_put_by[0]) + int(_put_by[1]) if side_out else _rounds + _spare

## The other of the two into his hands.
func _swap() -> void:
	side_out = not side_out
	var was := [_rounds, _spare]
	_rounds = int(_put_by[0])
	_spare = int(_put_by[1])
	_put_by = was
	_in_hand(Firearm.spec(side_kit if side_out else kit))

func _in_hand(g: Dictionary) -> void:
	gun = g
	body.equip(gun)
	_reload = 0.0
	_burst = 0
	# bringing it up takes him as long as it takes the player
	_cd = maxf(_cd, 0.4)
	_near_sound("cloth", -10.0)

## The pistol, when the rifle is empty and there is somebody on top of him, or when there
## is nothing more to put in it; and the rifle again when there is time for it.
func _see_to_his_gun() -> void:
	if _heavy_aim > 0.0 or _grab_t >= 0.0 or gun.get("hand", false) and not side_out:
		return
	var far: float = global_position.distance_to(target.global_position) if _sees() else INF
	var close: bool = far < DRAW_AT
	if side_out:
		# (or when that is empty as well, whoever is there: a slow magazine beats none)
		if _for_rifle() > 0 and (_rounds + _spare <= 0 or not close and (_seen_t > 1.0 or far > DRAW_AT * 1.3)):
			_swap()
	elif _rounds <= 0 and int(_put_by[0]) + int(_put_by[1]) > 0 \
			and (_spare <= 0 or (close and (_reload <= 0.0 or _reload > 0.9))):
		_swap()

## Something on the ground he can use, or a crate his side has been sent: what he is going
## to, and how far through reaching down for it he is.
var _fetch: Node3D = null
var _fetch_wait := 0.0
var _grab_t := -1.0
const GRAB_SPAN := 0.75
const FETCH_FAR := 45.0

## Hurt enough to go and be seen to.
const HURT := 60.0

func _spare_short() -> bool:
	return _for_rifle() < Soldier.spare_of(Firearm.spec(kit)) * 0.6

func is_short() -> bool:
	return _for_rifle() <= int(Firearm.spec(kit)["mag"])

## With next to nothing left for his rifle, the nearest there is of either; and with nobody to
## see to, a vest if there is one to be had.
func _look_for_gun() -> bool:
	if _fetch_wait > 0.0 or launcher != "" and _heavy_aim > 0.0:
		return false
	var dry: bool = _for_rifle() <= int(Firearm.spec(kit)["mag"]) >> 2
	# hurt, and there is a bag of theirs about: to that, before anything
	if (health < HURT or dry) and not _sees():
		var kit_by: Charge = Charge.kit_near(get_tree(), team, "medic" if health < HURT else "ammo",
			global_position, FETCH_FAR)
		if kit_by != null:
			_fetch_wait = randf_range(1.2, 2.0)
			_fetch = kit_by
			state = FETCH
			_kneel = false
			_set_goal(kit_by.global_position)
			return true
	if not dry and (SupplyCrate.vests <= 0 or armour > 0.0 or state != ROAM):
		return false
	_fetch_wait = randf_range(1.2, 2.0)
	var best: Node3D = null
	var best_d := FETCH_FAR
	for n in get_tree().get_nodes_in_group("pickups"):
		if not is_instance_valid(n) or not _of_use(n) or not dry and not (n is SupplyCrate):
			continue
		var gap: Vector3 = (n as Node3D).global_position - global_position
		# (one on another floor is further off than it looks)
		var d: float = gap.length() + (12.0 if absf(gap.y) > 2.0 else 0.0)
		if d < best_d:
			best_d = d
			best = n
	if best == null:
		return false
	_fetch = best
	best.set_meta(&"wanted", get_instance_id())
	state = FETCH
	_kneel = false
	_set_goal(best.global_position)
	return true

func _of_use(n: Node) -> bool:
	if n is SupplyCrate:
		return (n as SupplyCrate).has_for(self)
	if n is Charge:
		return (n as Charge).is_alive() and (n as Charge).stock > 0.0 \
			and (health < 92.0 if (n as Charge).kind == "medic" else _spare_short())
	var d := n as Firearm.Drop
	# (what a mission or the country has put down for the player is not his)
	if d == null or d.rounds <= 0 or not is_finite(d.life) or d.life < 8.0:
		return false
	var g: Dictionary = Firearm.spec(d.kit)
	if g.has("launcher") or g.get("hand", false) or g.get("flame", false) or g.get("bow", false) \
			or d.kit == "minigun":
		return false
	# nor is one that somebody else is already on his way to
	var who := instance_from_id(int(d.get_meta(&"wanted", 0))) as Soldier
	return who == null or who == self or not who.alive or who._fetch != d

## Going to it: false when that is over, one way or another.
func _fetching() -> bool:
	if _grab_t >= 0.0:
		return true
	if is_instance_valid(_fetch) and _of_use(_fetch) and _state_t < 14.0 and _pinned < PINNED \
			and not (_sees() and _rounds > 0 and global_position.distance_to(target.global_position) < 15.0):
		var gap: Vector3 = _fetch.global_position - global_position
		if absf(gap.y) < 1.4 and Vector2(gap.x, gap.z).length() < 1.4:
			if _fetch is Charge:
				# a bag or a box: down beside it for as long as it takes
				_kneel = true
			else:
				_grab_t = 0.0
			return true
		if not _arrived(0.6):
			return true
		# as near as there is a way to it, and that is not near enough
		_fetch_wait = 8.0
	_leave_off()
	return false

func _leave_off() -> void:
	_fetch = null
	_grab_t = -1.0
	if state == LAY:
		state = _was_doing
	elif state == FETCH:
		_kneel = false
		state = HUNT if _seen_t < 7.0 else ROAM
		_goal = Vector3.INF

## Down for it and up again: his by the time he is half way, as the player's is.
func _reach_down(delta: float) -> void:
	var was: float = _grab_t
	_grab_t += delta / GRAB_SPAN
	if was < 0.5 and _grab_t >= 0.5:
		if state == LAY:
			charges -= 1
			if charge == "quad":
				_let_it_go()
			else:
				Charge.lay(get_tree().current_scene, self, team, charge, global_position, _lay_way)
		elif is_instance_valid(_fetch):
			_pick_up(_fetch)
	if _grab_t >= 1.0:
		_leave_off()

func _pick_up(item: Node3D) -> void:
	if item is SupplyCrate:
		(item as SupplyCrate).resupply(self)
		return
	var d := item as Firearm.Drop
	var g: Dictionary = Firearm.spec(d.kit)
	if d.kit == kit:
		if side_out:
			_swap()
		_spare += d.rounds
	else:
		# his own, with nothing in it, left where this was; and the pistol away
		Firearm.drop(get_parent(), kit, int(_put_by[0]) if side_out else _rounds,
			global_position + Vector3(cos(yaw), 0.0, -sin(yaw)) * 0.5,
			body.gun_node if body.has_gun() and not side_out else null)
		if side_out:
			side_out = false
			_put_by = [_rounds, _spare]
		kit = d.kit
		_rounds = mini(d.rounds, int(g["mag"]))
		_spare = d.rounds - _rounds + (10 if g.get("shells", false) else int(g["mag"]) * 2)
		_in_hand(g)
	_near_sound("mag_in", -10.0)
	d.queue_free()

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
		var taken: float = minf(amount * (0.8 if suited else 0.5), armour)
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
	if from != null and from != self and is_instance_valid(from) and from is Node3D:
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
	leave_post()
	remove_from_group("infantry")
	var u: Array = _uniform()
	var world := get_parent()
	if not melee_only:
		# (never quite empty: there is always something in his pouches)
		var full: int = int(Firearm.spec(kit)["mag"])
		Firearm.drop(world, kit, clampi(_for_rifle(), full >> 1, full),
			global_position + Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5)),
			body.gun_node if body.has_gun() and String(body.gun["id"]) == kit else null)
	var from_dir := Vector3.ZERO
	if is_instance_valid(killer) and killer is Node3D:
		from_dir = (global_position - (killer as Node3D).global_position).normalized()
	body.leaving = true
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
	_spot_wait = maxf(_spot_wait - delta, 0.0)
	_fetch_wait = maxf(_fetch_wait - delta, 0.0)
	_stay_up = maxf(_stay_up - delta, 0.0)
	_press = maxf(_press - delta, 0.0)
	_bore_t = maxf(_bore_t - delta, 0.0)
	_since_look += delta
	_on_t += delta
	_pinned = maxf(_pinned - delta * 0.22, 0.0)
	_pin_try = maxf(_pin_try - delta, 0.0)
	_hurt_recent = maxf(_hurt_recent - delta, 0.0)
	_shot_by_t = maxf(_shot_by_t - delta, 0.0)
	_no_cover = maxf(_no_cover - delta, 0.0)
	_wait_t = maxf(_wait_t - delta, 0.0)
	loud = maxf(loud - delta, 0.0)
	_think -= delta
	if _think <= 0.0:
		_think = 0.16 + randf() * 0.08
		var _ps := Sim.prof_at()
		_look_beside()
		if state == DAZED and _blind <= 0.0:
			_come_round()
		if state != DAZED:
			_sense()
			_since_look = 0.0
			if gun_post != null:
				_stay_on_it()
			else:
				_decide()
				_watchdog()
		Sim.prof_end(&"ai.sense", _ps)
	_acquired = _acquired + delta if is_instance_valid(target) else 0.0
	_state_t += delta
	if state != FIGHT and not is_instance_valid(target) and vel.length() < 0.5:
		_idle += delta
	else:
		_idle = 0.0
	if gun_post != null:
		_work_the_gun(delta)
		return
	var before := global_position
	var _ph := Sim.prof_at()
	var shouldered: bool = state != DAZED and _heavy(delta)
	if _stuck_on != null:
		_wait_to_blow(delta)
	Sim.prof_end(&"ai.heavy", _ph)
	if shouldered:
		# the tube is on his shoulder: he stands, turns to it and lets go
		vel = Vector3.ZERO
		_pose(delta, Vector3.ZERO)
		return
	if _grab_t >= 0.0:
		_reach_down(delta)
	var _pm := Sim.prof_at()
	_move(delta)
	Sim.prof_end(&"ai.move", _pm)
	var _pf := Sim.prof_at()
	_shoot(delta)
	Sim.prof_end(&"ai.shoot", _pf)
	var _pp := Sim.prof_at()
	_pose(delta, (global_position - before) / maxf(delta, 0.001))
	Sim.prof_end(&"ai.pose", _pp)

# --------------------------------------------------- what the side has been sent
## Has he a hand free for the radio?
func has_a_hand() -> bool:
	return alive and not ghost and gun_post == null and not state in [DAZED, LAY, FETCH] \
		and _heavy_aim <= 0.0 and _throw_t < 0.0 and _grab_t < 0.0 and _melee_t < 0.0

## The heavy machine gun he is on (`GunPost`), if he is on one.
var gun_post: GunPost = null:
	get:
		return gun_post if is_instance_valid(gun_post) else null
## How long there has been nobody in front of it.
var _nobody_t := 0.0
const NOBODY := 30.0

## Onto it, his rifle on his back.
func man_post(p: GunPost) -> void:
	_leave_off()
	gun_post = p
	p.man = self
	_path = PackedVector2Array()
	_goal = Vector3.INF
	_spot = Vector3.INF
	_kneel = false
	crouching = false
	_nobody_t = 0.0
	_burst = 0
	_show_gun(false)

func leave_post() -> void:
	var p: GunPost = gun_post
	if p == null:
		return
	gun_post = null
	if p.man == self:
		p.man = null
	_burst = 0
	_show_gun(true)

func _show_gun(on: bool) -> void:
	if is_instance_valid(body) and body.has_gun() and is_instance_valid(body.gun_node):
		body.gun_node.visible = on

## Whether he does stay: as long as there may be somebody to use it on and nobody on him from
## where it does not turn to.
func _stay_on_it() -> void:
	if _run_from_one() or _out_of_the_fire() or _run_from_the_bomb():
		leave_post()
		return
	var here: bool = _sees()
	var bears: bool = here and gun_post.bears(_mark())
	state = FIGHT if here else ROAM
	_nobody_t = 0.0 if bears else _nobody_t + 0.2
	if health < 30.0 or _nobody_t > NOBODY or here and not bears \
			and global_position.distance_to(target.global_position) < 45.0:
		leave_post()

## Laid on whoever he sees, and fired in bursts once it is.
func _work_the_gun(delta: float) -> void:
	var p: GunPost = gun_post
	_pause = maxf(_pause - delta, 0.0)
	var from: Vector3 = p.middle()
	var mark := Vector3.INF
	if _sees() and p.bears(_mark()):
		mark = _mark()
		if "vel" in target:
			mark += (target.vel as Vector3) * (from.distance_to(mark) / float(p.gun_spec()["muzzle"]))
	var off: float = p.swing(mark, delta) if mark != Vector3.INF else INF
	yaw = p._yaw
	pitch = p._pitch
	rotation.y = yaw
	vel = Vector3.ZERO
	global_position = p.seat(yaw)
	_pose(delta, Vector3.ZERO)
	if off > 0.035 or _acquired < 0.5 / skill or _pause > 0.0:
		return
	if _bore_t <= 0.0 or not _bore:
		_bore_t = 0.1
		_bore = _way_clear(p._muzzle.global_position, mark)
	if not _bore or not p.ready_to_fire():
		return
	if _burst <= 0:
		_burst = randi_range(6, 14)
	var err: float = 0.0085 / skill * (1.0 + from.distance_to(mark) / 130.0) * (1.0 + 2.2 * _pinned) \
		* (1.0 + 1.3 * exp(-_acquired * 1.2))
	_burst -= 1
	if _burst <= 0:
		_pause = randf_range(0.5, 1.2)
	_report(from)
	p.shoot(self, err, dmg_scale if target is Walker else 1.0)

## A warhead on its way to somewhere he would not live through where he is: he runs, whoever
## he was busy with. Everybody has been told (`Killstreaks.falls_on`).
func _run_from_the_bomb() -> bool:
	if melee_only or not arena is CqbMatch:
		return false
	var at: Vector3 = (arena as CqbMatch).streaks.falls_on(global_position)
	if at == Vector3.INF:
		return false
	if state == COVER and _goal != Vector3.INF and not _arrived(1.5):
		return true
	var here: Vector3 = global_position
	var away := Vector3(here.x - at.x, 0.0, here.z - at.z)
	var go: float = Killstreaks.TAC_LETHAL * 1.3 - away.length()
	away = away.normalized() if away.length() > 0.5 else Vector3(sin(yaw), 0.0, cos(yaw))
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var way: Vector3 = away.rotated(Vector3.UP, turn)
		var p: Vector3 = arena.free_near(here + way * maxf(go, 8.0))
		if p == Vector3.INF or Vector2(p.x - at.x, p.z - at.z).length() < Vector2(here.x - at.x, here.z - at.z).length():
			continue
		_leave_off()
		_kneel = false
		state = COVER
		_cover_from = at
		_hold = 2.0
		_set_goal(p)
		return true
	return false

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
		crouching = launcher != "stinger"
		_heavy_aim -= delta
		if (launcher == "javelin" or _heavy_aim <= 0.0) and not _in_sight(_heavy_at):
			# gone behind something, or into its own smoke: nothing to show the missile, or
			# only a wall to put the rocket into
			_heavy_aim = 0.0
			_heavy_cd = 3.0
			body.equip(gun)
			return false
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
			elif launcher == "javelin":
				Firearm.javelin(world, self, team, from, dir, _heavy_at)
			else:
				Firearm.sam(world, self, team, from, dir, _heavy_at)
			rounds_heavy -= 1
			_heavy_cd = {"stinger": 16.0, "javelin": 22.0}.get(launcher, 9.0)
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
		if not Sim.foe(n, team):
			continue
		var d2: float = eye().distance_to((n as Node3D).global_position)
		if launcher == "law" or launcher == "rpg":
			# (nor from where it would have him as well)
			if not (n is Tank) or d2 > 170.0 or d2 < 13.0:
				continue
			if not Firearm.can_see(eye(), (n as Node3D).global_position + Vector3(0, 1.6, 0)):
				continue
		elif launcher == "javelin":
			# from further off, and not wasted on somebody's car
			if not (n is Tank) or (n as Tank).is_civil() or d2 > 1500.0 or d2 < 35.0 or not _in_sight(n):
				continue
		else:
			# A drone is fair game even where the aeroplanes are left alone:
			# it is the other side's eyes, and it is why he carries the tube. So is
			# whatever has been sent for to hunt him.
			var drone: bool = n.is_in_group("drones") or n.has_meta(&"streak_by")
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
	_heavy_aim = (1.1 if launcher != "javelin" else 2.2) / skill
	body.equip(Firearm.spec(launcher))
	return true

func _in_sight(n: Node3D) -> bool:
	var at: Vector3 = n.global_position + Vector3(0, 1.6 if n is Tank else 0.0, 0)
	return Firearm.can_see(eye(), at) and Sim.line_of_sight(eye(), at)

# --------------------------------------------------------------------- senses
## Those of his own side near enough to be walked into before he next looks round:
## the only ones he keeps clear of (`_move`). It was all of them, every frame, and a
## horde was every one of the dead against every other.
var _beside: Array = []
const BESIDE := 5.0

func _look_beside() -> void:
	_beside.clear()
	for o in arena.friends_of(team):
		if o != self and is_instance_valid(o) \
				and (o as Node3D).global_position.distance_squared_to(global_position) < BESIDE * BESIDE:
			_beside.append(o)

## How long he stays on a man he has taken on before he so much as thinks of another, and
## how long he waits for one who has gone behind something to come out again. In that time
## he turns only to somebody as good as on top of him, or -- the one he is on not being
## who is hitting him -- to whoever is. He weighed all of them up afresh five times a
## second, and was on none of them for one second together: the sights never settled.
const HOLD := 3.5
const LOST := 1.3
const ON_TOP := 8.0

func _sense() -> void:
	if _blind > 0.0:
		_let_him_go()
		return
	var from := eye()
	var facing := Vector3(-sin(yaw), 0.0, -cos(yaw))
	# Everybody near enough, by how much he would want to be on them. Whether they can be
	# seen is asked after, of the one he wants most first, and of nobody past the first he
	# can: it was asked of every one of them, and most are behind a dozen walls.
	var who: Array = []
	var want := PackedFloat32Array()
	var his := INF
	var about: Array = arena.targets_of(team)
	if Charge.live > 0 and arena.has_method("may_throw"):
		_notice(from, facing, about)
	for n in about:
		if not is_instance_valid(n) or not n.is_alive():
			continue
		var at: Vector3 = chest_of(n)
		var d: float = from.distance_to(at)
		if d > SEE:
			continue
		if n is Charge:
			# (anybody at all is more to him than a thing lying in the road)
			d += 60.0
		elif n is Quadcopter:
			# (or than one of those over his head, and he has to have noticed it)
			if not (n as Quadcopter).noticed(self):
				continue
			d += 45.0
		if n == target:
			his = d
			continue
		# Eyes in the front of his head, unless something has his attention:
		# a man who has just been shot at looks round.
		if _alert <= 0.0 and d > 7.0 and facing.dot((at - from).normalized()) < -0.15:
			continue
		who.append(n)
		want.append(d * (0.4 if n == _shot_by and _shot_by_t > 0.0 else 1.0))
	# the one he is on first, and what another has to be for him to turn to that one
	var worth := SEE
	if his == INF:
		if _shows != NOTHING:
			# seen to fall: nobody to go and look for
			_seen_t = 99.0
		_let_him_go()
	else:
		_shows = _what_shows(from, target)
		_hid_t = 0.0 if _shows != NOTHING else _hid_t + _since_look
		# (on his way round to where he can shoot at him he will lose sight of him)
		if _hid_t > (LOST if _spot == Vector3.INF else 5.0):
			_let_him_go()
		elif _hid_t < 0.5:
			worth = minf(his * 0.5, ON_TOP) if _on_t < HOLD else his * 0.65
			if _shot_by_t > 0.0 and _shot_by != target and _on_t > 1.2:
				worth = his * 0.65
	while not want.is_empty():
		var k := 0
		for i in range(1, want.size()):
			if want[i] < want[k]:
				k = i
		if want[k] >= worth:
			break
		var shows: int = _what_shows(from, who[k])
		if shows != NOTHING:
			target = who[k]
			_shows = shows
			_acquired = 0.0
			_on_t = 0.0
			_hid_t = 0.0
			_spot = Vector3.INF
			_bore = true
			_no_line = 0.0
			break
		who.remove_at(k)
		want.remove_at(k)
	_line = false
	if not _sees():
		return
	_alert = 8.0
	if not (target is Charge or target is Quadcopter):
		_seen_at = target.global_position
		_seen_t = 0.0
		arena.contact(team, _seen_at)
	var mark: Vector3 = _mark()
	_line = _way_clear(_gun_at(mark, crouching), mark)
	_no_line = 0.0 if _line and _bore else _no_line + _since_look

## What they have left lying about for him to walk on to. One man in three sees it for what
## it is once it is in front of him, and shoots it where it lies; the others find out.
var _knows: Dictionary = {}
const NOTICE := 14.0
const TOO_NEAR := 5.0
## (Not from in front of it, unless there is no getting out from in front of it.)
const STEP_OUT := 2.5

func _notice(from: Vector3, facing: Vector3, about: Array) -> void:
	for n in get_tree().get_nodes_in_group(&"charges"):
		var c := n as Charge
		if c == null or c.team == team or c.flying or not c.is_alive():
			continue
		var to: Vector3 = c.global_position - from
		if to.length() > NOTICE or to.length() < TOO_NEAR:
			continue
		var id: int = c.get_instance_id()
		if not _knows.has(id):
			if facing.dot(to.normalized()) < 0.6:
				continue
			_knows[id] = randf() < 0.14 + 0.2 * skill
		if _knows[id]:
			about.append(c)

func _let_him_go() -> void:
	target = null
	_shows = NOTHING
	_hid_t = 0.0
	_acquired = 0.0
	_spot = Vector3.INF

## Has he somebody in front of his sights, and not only in mind?
func _sees() -> bool:
	return _shows != NOTHING and is_instance_valid(target)

func _what_shows(from: Vector3, n: Node3D) -> int:
	if _way_clear(from, chest_of(n)):
		return BODY
	if n.get("prone") == true or n.has_method(&"middle"):
		return NOTHING
	return HEAD if _way_clear(from, head_of(n)) else NOTHING

## Is there nothing at all between `from` and `at`: nothing built, no smoke, no hull, and
## not the ground, which in a town is level and is asked about only further off?
func _way_clear(from: Vector3, at: Vector3) -> bool:
	if not Firearm.can_see(from, at) or Tank.hull_between(from, at):
		return false
	return from.distance_squared_to(at) < 900.0 or Sim.ground_line(from, at) >= 1.0

## What he has his sights on: as much of the man as shows, or where he last was. Never the
## man himself through whatever he has gone behind.
func _mark() -> Vector3:
	match _shows:
		BODY:
			return chest_of(target)
		HEAD:
			return head_of(target)
	return _seen_at + Vector3(0.0, 1.2, 0.0)

## About where the end of his barrel is with his sights on `mark`.
func _gun_at(mark: Vector3, low: bool) -> Vector3:
	var to := Vector3(mark.x - global_position.x, 0.0, mark.z - global_position.z)
	return global_position + Vector3(0.0, 1.05 if low else 1.56, 0.0) + to.limit_length(0.6)

## He knows where the man is, and there is something between him and his weapon: off his
## knee, and then to the nearest place there is nothing. Or there is only a head to shoot
## at, and he is one of those who go and find a better place. He used to stand where he
## was, and put his magazine into the wall.
func _look_for_a_shot() -> void:
	if _spot != Vector3.INF:
		if (_line and _bore) or _arrived(0.6):
			_spot = Vector3.INF
			_no_line = 0.0
		return
	if _shows == NOTHING or _spot_wait > 0.0 or _pinned > PINNED or not arena.has_method("find_shot"):
		return
	var none: bool = _no_line > 0.35
	if none and crouching:
		_kneel = false
		_stay_up = 3.0
		_no_line = 0.1
		return
	if not none and not (_shows == HEAD and _on_t > 2.0 and randf() < 0.12):
		return
	if not arena.may_search():
		return
	_spot_wait = randf_range(1.0, 1.8)
	var at: Vector3 = arena.find_shot(self, chest_of(target),
		maxf(float(gun["reach"]) * 1.15, global_position.distance_to(target.global_position) + 3.0))
	if at != Vector3.INF:
		_spot = at
		_set_goal(at)
	elif none:
		_press = 2.5
		_repath = 0.0

## Is he on his way to `p`, or as good as?
func going_to(p: Vector3) -> bool:
	return _spot != Vector3.INF and _spot.distance_squared_to(p) < 2.0

## After somebody who has gone out of sight. One man in three goes in where he was last
## seen; the others come round to where they can see the place from one side of it or the
## other, look at it for a moment, and go in from there. All of them went down the one
## street after him, one behind the other, into whatever he was waiting with.
func _hunt() -> void:
	if _hunt_at == Vector3.INF or _hunt_at.distance_to(_seen_at) > 4.0:
		_hunt_at = _seen_at
		_hunt_leg = 2
		_hunt_look = randf_range(0.8, 2.4)
		var part: int = int(get_meta("slot", 0)) % 3
		if part != 0 and arena.has_method("find_round") and arena.may_search():
			var side: Vector3 = arena.find_round(global_position, _seen_at, 1.0 if part == 1 else -1.0)
			if side != Vector3.INF:
				_hunt_leg = 1
				_set_goal(side)
				return
		_set_goal(_seen_at)
	elif _hunt_leg == 1 and _goal != Vector3.INF and _arrived(1.2):
		_hunt_look -= 0.2
		if _hunt_look <= 0.0:
			_hunt_leg = 2
			_set_goal(_seen_at)
	elif _goal == Vector3.INF:
		_hunt_leg = 2
		_set_goal(_seen_at)

# ------------------------------------------------------------------- grenades
## What he has to throw: one that kills, one that hides him, one that blinds.
var frags := 1
var smokes := 1
var flashes := 1
## His arm coming over: how far through it he is (-1 for not at all), what is in the
## hand, and how it will leave it.
var _throw_t := -1.0
var _throwing := "frag"
var _throw_way := Vector3.ZERO
## As long as the player's (`WalkerArms._fight`), and gone at the same point of it.
const THROW_SPAN := 0.62
const THROW_GOES := 0.62
const THROW_FAST := 19.0
## As near as he will throw one that kills, and as far as he can.
const FRAG_NEAR := 11.0
const FRAG_FAR := 34.0
## One has gone over: he does not follow it round the corner until it has gone off.
var _wait_t := 0.0
## The one he has run from, or has not noticed.
var _shy := 0
var _shies := false

## At somebody he knows is there and cannot see, with nobody of his own by him: one
## over the wall. The side takes turns at it (`CqbMatch.may_throw`).
func _lob_one() -> bool:
	if not _might_kill() or not arena.may_throw(team, "frag"):
		return false
	# (thrown by a man who is guessing: a good one guesses nearer)
	return _wind_up("frag", _beside_him(3.2 / maxf(skill, 0.5)))

## Somewhere within `off` of where he last had somebody, and on his side of the walls: what
## comes down there finds him, and in front of the wall he is behind it does nothing.
func _beside_him(off: float) -> Vector3:
	for k in 4:
		var at: Vector3 = _seen_at + Vector3(randf_range(-off, off), 0.0, randf_range(-off, off))
		if Obstacles.segment(at + Vector3(0.0, 0.5, 0.0), _seen_at + Vector3(0.0, 1.2, 0.0)) >= 1.0:
			return at
	return _seen_at

func _might_kill() -> bool:
	if frags <= 0 or _sees() or _seen_t < 0.5 or _seen_t > 6.0:
		return false
	var d: float = global_position.distance_to(_seen_at)
	if d < FRAG_NEAR or d > FRAG_FAR:
		return false
	for o in arena.friends_of(team):
		if is_instance_valid(o) and (o as Node3D).global_position.distance_to(_seen_at) < Grenade.RADIUS + 2.0:
			return false
	return true

## As near as he will throw one that blinds, and as far as it is any use to: he means to be
## in there before they can see again.
const FLASH_NEAR := 6.0
const FLASH_FAR := 26.0

## In through the door ahead of him, or round the corner, and in after it. Where one that
## kills would do as well, every other man throws that.
func _flash_in() -> bool:
	if flashes <= 0 or _sees() or _seen_t < 0.4 or _seen_t > 7.0 \
			or not arena.may_throw(team, "flash"):
		return false
	var d: float = global_position.distance_to(_seen_at)
	if d < FLASH_NEAR or d > FLASH_FAR or _blinds_a_player(_seen_at):
		return false
	if int(get_meta("slot", 0)) % 2 == 1 and _might_kill() and arena.may_throw(team, "frag"):
		return false
	return _wind_up("flash", _beside_him(1.2))

## Would it have a player of his own side in it as well? The AI know that it is coming, and
## nobody has told him.
func _blinds_a_player(at: Vector3) -> bool:
	for o in arena.friends_of(team):
		if not is_instance_valid(o) or o is Soldier or not o.is_alive():
			continue
		var eyes: Vector3 = o.eye() if o.has_method("eye") else (o as Node3D).global_position + Vector3(0.0, 1.5, 0.0)
		if eyes.distance_to(at) < Grenade.FLASH_RADIUS + 2.0 \
				and Obstacles.segment(at + Vector3(0.0, 0.4, 0.0), eyes) >= 1.0:
			return true
	return false

## It is on its way: in after it, to be there just as it has gone off -- he, and whoever of
## his side is by him and after the same man.
func _go_in_after() -> void:
	_let_him_go()
	state = HUNT
	for o in arena.friends_of(team):
		if not is_instance_valid(o) or not (o is Soldier):
			continue
		var s := o as Soldier
		if s != self and (s.state != HUNT or s._seen_at.distance_to(_seen_at) > 8.0
				or s.global_position.distance_to(global_position) > 16.0):
			continue
		s._wait_t = maxf(float(Grenade.FUSE["flash"]) - (s.global_position.distance_to(_seen_at) - 6.0) / RUN,
			0.1) + randf_range(0.0, 0.3)
		s._hunt_at = s._seen_at
		s._hunt_leg = 2
		s._seen_t = minf(s._seen_t, 1.5)
		s._goal = Vector3.INF

# ------------------------------------------------------- what he leaves behind him
## Explosives (`Charge`): which sort he was given, and how many of them he has left.
var charge := ""
var charges := 0
## Putting one down (`LAY`): what he was about before that, and which way it is to face.
var _was_doing := ROAM
var _lay_way := Vector3.ZERO
## Not with somebody he knows of nearer than this; and a claymore no further than that from
## whatever it is that men go along there.
const LAY_CLEAR := 16.0
const LAY_BESIDE := 4.0

## On his way somewhere, with nobody near, and his side's turn for it (`CqbMatch.may_lay`): a
## claymore beside a wall or a car, looking the way that theirs will come; a mine in the
## road, where there are tracks. Down on a knee, a moment, and on. (Not
## where he has been sent to stand: in a town with thirty men in it nobody stands anywhere
## for long.)
func _leave_one() -> bool:
	if charge in Charge.KITS:
		return _see_to_ours()
	if charge == "quad":
		return _send_up()
	if charges <= 0 or charge == "c4" or vel.length() < 1.5 or _pinned > 0.2 \
			or (_seen_t < 8.0 and _seen_at.distance_to(global_position) < LAY_CLEAR) \
			or not arena.has_method("may_lay") or not arena.may_lay(team, global_position):
		return false
	var way := Vector3(vel.x, 0.0, vel.z).normalized()
	if charge == "mine":
		if not arena.in_the_tracks(global_position):
			return false
	else:
		var low: Vector3 = global_position + Vector3(0.0, 0.5, 0.0)
		var side := Vector3(-way.z, 0.0, way.x) * LAY_BESIDE
		if Obstacles.segment(low, low + side) >= 1.0 and Obstacles.segment(low, low - side) >= 1.0:
			return false
	# up the way he is going or back down it, whichever they are at the end of
	var to: Vector3 = (_seen_at if _seen_t < 12.0 else arena.their_end(team)) - global_position
	_lay_way = way if way.dot(to) >= 0.0 else -way
	arena.laying(team)
	_was_doing = state
	state = LAY
	_grab_t = 0.0
	return true

## A drone, with nothing seen of them for a while and none of his side's up: he goes down on a knee
## under the open sky, and it goes to look where the last of them was heard of, or else
## towards where they come from.
const SENT_OUT := 75.0
func _send_up() -> bool:
	if charges <= 0 or _seen_t < 5.0 or _pinned > 0.2 or not arena.has_method("may_throw") \
			or arena.scripted or suited or not arena.may_throw(team, "quad") or float(Killstreaks.emp_t[team]) > 0.0 \
			or Quadcopter.up_for(get_tree(), team) \
			or Obstacles.segment(eye(), eye() + Vector3(0.0, 40.0, 0.0)) < 1.0:
		return false
	_lay_way = Vector3(-sin(yaw), 0.0, -cos(yaw))
	_was_doing = state
	state = LAY
	_grab_t = 0.0
	return true

func _let_it_go() -> void:
	var to: Vector3 = arena.last_heard(team) - global_position
	to.y = 0.0
	var q := Quadcopter.send(get_tree().current_scene, self, team, global_position, yaw)
	q.over = global_position + to.limit_length(SENT_OUT)
	arena.threw(team, "quad")

## It has come back to him: he can send it up again.
func drone_back(_share: float) -> void:
	charges = maxi(charges, 1)

## A medic's bag, or a box of ammunition, put down where there is somebody beside him who has a use
## for it, himself among them, and none of theirs in front of him.
const KIT_BY := 14.0
func _see_to_ours() -> bool:
	if charges <= 0 or _seen_t < 3.0 or _pinned > 0.3 or not arena.has_method("may_lay") or arena.scripted:
		return false
	var want := 0
	for m in arena.friends_of(team):
		if not is_instance_valid(m) or not m.is_alive() \
				or (m as Node3D).global_position.distance_squared_to(global_position) > KIT_BY * KIT_BY:
			continue
		if charge == "medic":
			# (how another player is, only his own machine knows)
			want += 2 if "health" in m and float(m.health) < HURT + 10.0 else 0
		elif m is Soldier and (m as Soldier).is_short():
			want += 1
	if want < 2 or Charge.kit_near(get_tree(), team, charge, global_position, KIT_BY * 1.6) != null:
		return false
	_lay_way = Vector3(-sin(yaw), 0.0, -cos(yaw))
	_was_doing = state
	state = LAY
	_grab_t = 0.0
	return true

## C4 of his on something, or lying by it: he waits until he is out of the way of it.
var _stuck_on: Charge = null
var _stuck_t := 0.0
const TOSS := 13.0
const TOSS_FAR := 14.0
## (Out of its reach: it does not know whose it is.)
const BLOW_FROM := 7.5
const BLOW_ANYHOW := 5.0
## How far off he goes for armour: with somebody in front of him, and with nobody. (It
## stands off, and shoots down the length of a street: nobody comes across it by himself.)
const ARMOUR_BY := 45.0
const ARMOUR_FAR := 130.0

## Armour of theirs as near as he can throw it, and nothing in between: on to the side of it.
func _stick_it_on() -> bool:
	if charge != "c4" or charges <= 0 or _stuck_on != null or not arena.may_throw(team, "c4"):
		return false
	var from: Vector3 = eye() + Vector3(0.0, 0.15, 0.0)
	for hull: Tank in arena.armour_of(1 - team):
		if hull.hull_distance(global_position) > TOSS_FAR:
			continue
		var at: Vector3 = hull.global_transform * hull.bounds.get_center()
		if not Firearm.can_see(from, at):
			continue
		# where it will be by then, at the pace that it is going
		var t: float = maxf(from.distance_to(at) / TOSS, 0.15)
		at += hull.linear_velocity * t
		_throw_way = (at - from) / t + Vector3.UP * 4.905 * t
		_throwing = "c4"
		_throw_t = 0.0
		arena.threw(team, "c4")
		return true
	return false

## It is where he threw it: off with it as soon as he is far enough away, or has been waiting
## long enough to put up with some of it.
func _wait_to_blow(delta: float) -> void:
	if not is_instance_valid(_stuck_on) or not _stuck_on.is_alive():
		_stuck_on = null
		return
	if _stuck_on.flying:
		return
	_stuck_t += delta
	var off: float = _stuck_on.global_position.distance_to(global_position)
	if _stuck_t > 0.9 and (off > BLOW_FROM or (_stuck_t > 5.0 and off > BLOW_ANYHOW)):
		_stuck_on.go()
		_stuck_on = null

## Too near to his own: away from it, before he sets it off.
func _leave_it_to_blow() -> bool:
	if not is_instance_valid(_stuck_on) or _stuck_on.flying \
			or _stuck_on.global_position.distance_to(global_position) > BLOW_FROM:
		return false
	if state == COVER and _goal != Vector3.INF and not _arrived(1.0):
		return true
	return _get_clear_of(_stuck_on.global_position, BLOW_FROM)

## With some to put on it: up to whatever armour of theirs there is within `far`.
func _after_armour(far: float) -> bool:
	if charge != "c4" or charges <= 0 or not arena.has_method("armour_for"):
		return false
	var by: Vector3 = arena.armour_for(self, far)
	if by == Vector3.INF:
		return false
	state = ROAM
	if _goal == Vector3.INF or _goal.distance_to(by) > 12.0 or _arrived(2.0):
		_set_goal(by)
	return true

## Rounds coming in and nothing to get behind: smoke, between him and them.
func _hide_behind_smoke(threat: Vector3) -> bool:
	if smokes <= 0 or not arena.has_method("may_throw") or not arena.may_throw(team, "smoke"):
		return false
	var gap: Vector3 = threat - global_position
	gap.y = 0.0
	if gap.length() < 14.0:
		return false
	return _wind_up("smoke", global_position + gap.normalized() * minf(gap.length() * 0.4, 13.0))

func _wind_up(what: String, at: Vector3) -> bool:
	_throw_way = Grenade.arc(eye() + Vector3(0.0, 0.15, 0.0), at, THROW_FAST)
	if _throw_way == Vector3.ZERO:
		return false
	_throwing = what
	_throw_t = 0.0
	arena.threw(team, what)
	_near_sound("pin", -8.0)
	return true

## His arm, and what is in the hand gone when it comes through.
func _throw(delta: float) -> void:
	var was_t: float = _throw_t
	_throw_t += delta / THROW_SPAN
	if was_t < THROW_GOES and _throw_t >= THROW_GOES and not ghost:
		var hand: Vector3 = body.fore_l.global_transform * Vector3(0, -Pilot.ARM_2, 0)
		var from: Vector3 = eye() + Vector3(0.0, 0.15, 0.0)
		if hand.distance_to(from) < 1.0:
			from = hand
		if _throwing == "c4":
			charges -= 1
			_stuck_on = Charge.toss(get_tree().current_scene, self, team, from, _throw_way)
			_stuck_t = 0.0
			return
		Grenade.throw(get_tree().current_scene, self, team, _throwing, from, _throw_way)
		match _throwing:
			"frag":
				frags -= 1
				_wait_t = 3.2
			"flash":
				flashes -= 1
				_go_in_after()
			"flare":
				pass
			_:
				smokes -= 1
	if _throw_t >= 1.0:
		_throw_t = -1.0

## At night, with some of them known to be about: a flare up over that way, so that everybody can see
## what he is at. (The other side as well: that is what they are like.)
func _send_one_up() -> bool:
	if StreetLamps.night < 0.7 or _seen_t > 12.0 or suited or melee_only or not arena.has_method("may_throw") \
			or not arena.may_throw(team, "flare") \
			or Obstacles.segment(eye(), eye() + Vector3(0.0, 40.0, 0.0)) < 1.0:
		return false
	var to := Vector3(_seen_at.x - global_position.x, 0.0, _seen_at.z - global_position.z)
	_throw_way = (to * 0.25).limit_length(12.0) + Vector3(0.0, Grenade.FLARE_UP, 0.0)
	_throwing = "flare"
	_throw_t = 0.0
	arena.threw(team, "flare")
	return true

## One that kills, near enough to him to: he is off, if he has noticed it.
func _run_from_one() -> bool:
	if melee_only or Grenade.live <= 0:
		return false
	var g: Grenade = Grenade.near(get_tree(), global_position, Grenade.RADIUS * 0.9)
	if g == null:
		return false
	if g.get_instance_id() == _shy:
		return _shies
	_shy = g.get_instance_id()
	_shies = false
	if randf() > 0.45 + 0.3 * skill:
		return false
	_shies = _get_clear_of(g.global_position, Grenade.RADIUS * 0.8)
	return _shies

## As far from what is about to go off at `at` as there is a way to go, or somewhere with a wall between, and at least `r`.
func _get_clear_of(at: Vector3, r: float) -> bool:
	var away: Vector3 = global_position - at
	away.y = 0.0
	away = away.normalized() if away.length() > 0.3 else Vector3(sin(yaw), 0.0, cos(yaw))
	var spot := Vector3.INF
	var best: float = r
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var p: Vector3 = arena.free_near(global_position + away.rotated(Vector3.UP, turn) * 9.0)
		if p == Vector3.INF:
			continue
		var good: float = p.distance_to(at) - absf(turn)
		if arena.covered_from(p, at + Vector3(0.0, 0.3, 0.0)):
			good += 4.0
		if good > best:
			best = good
			spot = p
	if spot == Vector3.INF:
		return false
	_kneel = false
	state = COVER
	_cover_from = at
	_hold = randf_range(0.6, 1.4)
	_set_goal(spot)
	return true

## In a fire, or a step or two from walking into one: out of it, by the shortest way there is
## that is not through another, and he stands off until it has burnt down. (Those who come
## at you with their hands do not care.)
func _out_of_the_fire() -> bool:
	if melee_only or NapalmStrike.lit.is_empty():
		return false
	var here: Vector3 = global_position
	var fire: Vector3 = NapalmStrike.near(here, 0.5)
	if fire == Vector3.INF and vel.length() > 0.5:
		fire = NapalmStrike.near(here + vel.normalized() * 2.5, 0.5)
	if fire == Vector3.INF:
		return false
	if state == COVER and _goal != Vector3.INF and not _arrived(1.0) \
			and NapalmStrike.near(_goal, 0.5) == Vector3.INF:
		return true
	var away := Vector3(here.x - fire.x, 0.0, here.z - fire.z)
	away = away.normalized() if away.length() > 0.3 else Vector3(sin(yaw), 0.0, cos(yaw))
	for far: float in [5.0, 9.0, 14.0]:
		for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.6]:
			var p: Vector3 = arena.free_near(here + away.rotated(Vector3.UP, turn) * far)
			if p == Vector3.INF or NapalmStrike.near(p, 1.0) != Vector3.INF:
				continue
			_leave_off()
			_kneel = false
			state = COVER
			_cover_from = fire
			_hold = randf_range(2.0, 4.0)
			_set_goal(p)
			return true
	return false

func _decide() -> void:
	if _run_from_one() or _out_of_the_fire() or _run_from_the_bomb() or _leave_it_to_blow():
		return
	if _throw_t >= 0.0:
		return
	if state != FIGHT:
		_spot = Vector3.INF
	if state != FETCH and _grab_t < 0.0:
		_fetch = null
	_see_to_his_gun()
	if state == FETCH and _fetching():
		return
	if state == LAY or (arena.has_method("armour_of") and _stick_it_on()):
		return
	if state == COVER:
		# Somewhere the man he is fighting can see him is not cover. He knelt
		# there, waiting for the rounds to stop coming in, while they came
		# in from the man he could see -- never firing back, because a man in
		# cover does not shoot, and never leaving, because he was still
		# under fire: in the open, aiming at nothing, until he was dead.
		# -- unless the rounds are coming in too thick to come up into: then he
		# stays down and puts his weapon over the top blind (`_blind_fire`)
		if _arrived(COVER_AT) and _sees() and _pinned < PINNED:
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
				if _sees() else _pin_from
			var behind: Vector3 = arena.find_cover(global_position, threat, _threats(threat))
			if behind != Vector3.INF:
				_cover_from = threat
				state = COVER
				_set_goal(behind)
				_hold = randf_range(1.5, 3.0)
				return
			if _hide_behind_smoke(threat):
				return
	# next to nothing left to shoot: something off the ground, unless there is somebody
	# there that what is in his hands will do for
	if not sheltering and not (_rounds > 0 and _sees()
			and global_position.distance_to(target.global_position) < DRAW_AT) and _look_for_gun():
		return
	if is_instance_valid(target):
		var d: float = global_position.distance_to(target.global_position)
		# gone behind something, and near enough to throw one at
		if _shows == NOTHING and _hid_t > 0.4 and not sheltering and arena.has_method("may_throw") \
				and (_flash_in() or _lob_one()):
			return
		if d > 20.0 and not sheltering and _after_armour(ARMOUR_BY):
			return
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
		if not sheltering:
			_look_for_a_shot()
		return
	_kneel = false
	if not sheltering and (_send_one_up() or _leave_one() or _after_armour(ARMOUR_BY if _seen_t < 7.0 else ARMOUR_FAR)):
		return
	# (longer, if he is on his way round)
	if _seen_t < (12.0 if state == HUNT and _hunt_leg == 1 else 7.0) and not sheltering:
		state = HUNT
		if _wait_t > 0.0 or (arena.has_method("may_throw") and (_flash_in() or _lob_one())):
			_kneel = _throw_t < 0.0
			_goal = Vector3.INF
			return
		_hunt()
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
				and not (_sees() and Firearm.can_see(spot + Vector3(0, 1.1, 0), Soldier.chest_of(target))):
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
			_hunt_at = near
			_hunt_leg = 2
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
	if state == FETCH:
		_to_the_spot(at)
	Sim.prof_end(&"ai.path", _pp)

## A route ends in the middle of a square of the grid, up to a step and a half short of whatever is lying there, and
## he gave it up as out of his reach: on to the spot itself, if there is nothing between.
func _to_the_spot(at: Vector3) -> void:
	if _path.is_empty():
		return
	var last: Vector2 = _path[_path.size() - 1]
	var d: float = last.distance_to(Vector2(at.x, at.z))
	if d > 0.3 and d < 3.0 and Obstacles.segment(
			Vector3(last.x, at.y + 0.5, last.y), at + Vector3(0.0, 0.5, 0.0)) >= 1.0:
		_path.append(Vector2(at.x, at.z))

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
	if _spot != Vector3.INF:
		_spot = xf * _spot
	if _hunt_at != Vector3.INF:
		_hunt_at = xf * _hunt_at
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
	if state == FETCH:
		_to_the_spot(_goal)

# ------------------------------------------------------------------- movement
func _move(delta: float) -> void:
	_hold = maxf(_hold - delta, 0.0) if (_arrived(3.0) or state == COVER) else _hold
	_repath -= delta
	var wish := Vector3.ZERO
	var speed := JOG
	var face := yaw
	var fighting: bool = state == FIGHT and is_instance_valid(target)
	if state == DAZED:
		var blunder: Array = _blunder(delta)
		wish = blunder[0]
		face = blunder[1]
		speed = 1.7
	elif fighting:
		# where he is, or where he was the last there was to be seen of him
		var his: Vector3 = target.global_position if melee_only or _shows != NOTHING else _seen_at
		var to: Vector3 = his - global_position
		var d: float = Vector2(to.x, to.z).length()
		face = atan2(-to.x, -to.z)
		# with nothing left in anything there is still the knife
		var reach: float = float(gun["reach"]) if _rounds + _spare + _for_rifle() > 0 else 0.8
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
		elif target is Charge:
			# a few steps out of the way of what it will throw, and then he shoots it
			var out: Vector3 = (target as Charge).way_out(global_position)
			wish = out * _step_to(1.0, out) if out != Vector3.ZERO else out
			speed = JOG
			_kneel = false
		elif _spot != Vector3.INF:
			# round to where there is a way to him, the sights on him for the last of it
			wish = _along_path()
			speed = JOG
			_kneel = false
			if not _line and wish.length() > 0.1 \
					and Vector2(_spot.x - global_position.x, _spot.z - global_position.z).length() > 4.0:
				face = atan2(-wish.x, -wish.z)
		elif (d > reach * 1.15 or _press > 0.0) and _close_block <= 0.0:
			# close the distance, along the streets rather than at the wall
			if _repath <= 0.0 or _goal == Vector3.INF:
				_set_goal(his)
			wish = _along_path()
			speed = JOG
			_kneel = false
		elif _shows == NOTHING:
			# gone behind something: the sights stay where he went, for when he comes out
			_strafe_t = 0.0
		else:
			# Inside his weapon's reach he works the angle: a few steps one
			# way, a pause to shoot, a few steps back.
			var side := Vector3(-to.z, 0.0, to.x).normalized()
			_strafe_t -= delta
			if _strafe_t <= 0.0:
				_strafe_t = randf_range(0.6, 1.5)
				var roll := randf()
				_strafe = _step_to(0.0 if roll < 0.45 else (1.0 if roll < 0.72 else -1.0), side)
				_kneel = _strafe == 0.0 and d > 14.0 and _stay_up <= 0.0 and randf() < 0.55 \
					and _way_clear(_gun_at(_mark(), true), _mark())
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
		speed = RUN if state == COVER or state == FETCH else (WALK + 0.8 if (state == HUNT and _at_goal(14.0)) else JOG)
		if melee_only:
			speed = pace
		elif suited:
			speed *= SUIT_PACE
		if wish.length() > 0.1:
			face = atan2(-wish.x, -wish.z)
		elif state == HUNT:
			var look: Vector3 = _seen_at - global_position
			face = atan2(-look.x, -look.z)
	if _throw_t >= 0.0:
		wish = Vector3.ZERO
		face = atan2(-_throw_way.x, -_throw_way.z)
	if _grab_t >= 0.0:
		wish = Vector3.ZERO
		if is_instance_valid(_fetch):
			face = atan2(global_position.x - _fetch.global_position.x, global_position.z - _fetch.global_position.z)
		elif state == LAY:
			face = atan2(-_lay_way.x, -_lay_way.z)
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
	for o in _beside:
		if not is_instance_valid(o):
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
	# (Not while he is in the air: the last half metre of a fall was taken for a stair, and none of them was
	# ever hurt by one.)
	if was.y - under < 0.45 and _vy > -2.5:
		p.y = under
		_vy = 0.0
	else:
		_vy -= 9.81 * delta
		p.y = maxf(under, was.y + _vy * delta)
		if p.y <= under:
			# a long way down hurts, and a vest is no help with it
			var hurt: float = Walker.fall_hurts(_vy * _vy / (2.0 * 9.81))
			_vy = 0.0
			if hurt > 0.0:
				var vest: float = armour
				armour = 0.0
				KillFeed.cause = "fall"
				take_hit(hurt, null)
				KillFeed.cause = ""
				armour = vest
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
				var held_by: int = Obstacles.blocks(p, BODY_R)
				if Obstacles.is_rail(held_by):
					# a bridge's parapet: back onto the deck, not to the
					# nearest clear ground, which is under it
					p += Obstacles.push_out(held_by, p, BODY_R + 0.05)
					global_position = p
				elif held_by >= 0 and _path_y.is_empty():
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
		var aim: Vector3 = (Soldier.chest_of(target) if melee_only else _mark()) - eye()
		want_pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
	pitch = lerpf(pitch, clampf(want_pitch, -1.2, 1.2), clampf(delta * 8.0, 0.0, 1.0))

## The few steps he takes to one side, that way or the other: only to where he can still see
## his man from. Half of the time they put him behind the corner he was standing at.
func _step_to(way: float, side: Vector3) -> float:
	if way == 0.0:
		return 0.0
	for w: float in [way, -way]:
		var p: Vector3 = global_position + side * w * 1.6
		if Obstacles.blocks(p + Vector3(0.0, 0.1, 0.0), BODY_R) < 0 \
				and _way_clear(_gun_at(_mark(), false) + side * w * 1.6, _mark()):
			return w
	return 0.0

## Somewhere he keeps failing to get to. Wherever it was, it is not worth it.
func _give_up_goal() -> void:
	_goal = Vector3.INF
	_hold = 0.0
	_path = PackedVector2Array()
	_spot = Vector3.INF
	if state == FETCH:
		_fetch_wait = 8.0
		_leave_off()
		return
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
	if _throw_t >= 0.0:
		_throw(delta)
		return
	if _grab_t >= 0.0:
		return
	# a man in arm's reach gets the knife, not the rifle: there is no time to
	# bring it round on him
	if _sees() and _melee_cd <= 0.0 and target.has_method("melee_hit"):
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
	if state == DAZED:
		_fire_wild()
		return
	var world := get_tree().current_scene
	if _reload > 0.0:
		_reload -= delta
		if _rounds > 0 and _sees() and _reload > 0.8:
			# only topping it up, and there is somebody: what is in it will do
			_reload = 0.0
		elif _reload <= 0.0:
			var fresh: int = mini(int(gun["mag"]) - _rounds, _spare)
			_rounds += fresh
			# (in a story there is always another magazine: it says how long a fight goes on)
			if arena.get("scripted") != true:
				_spare -= fresh
			_near_sound("mag_in", -10.0)
		return
	# empty; or half empty with nobody about, or behind something
	if _spare > 0 and (_rounds <= 0 or (_rounds * 2 < int(gun["mag"]) and not _sees()
			and (_seen_t > 2.5 or (state == COVER and _arrived(COVER_AT))))):
		_reload_span = float(gun["reload"]) * (3.2 if gun.get("shells", false) else 1.0)
		_reload = _reload_span
		_near_sound("mag_out", -11.0)
		return
	if _rounds <= 0:
		_burst = 0
		return
	if state == COVER:
		_blind_fire(delta)
		return
	body.in_blind = Vector2.ZERO
	if state != FIGHT or not _sees() or not target.is_alive() or (target is Charge
			and _state_t < STEP_OUT and (target as Charge).way_out(global_position) != Vector3.ZERO):
		_burst = 0
		return
	# It takes a moment to register a man and put the sights on him.
	var react: float = (0.28 if _alert > 0.0 else 0.55) / skill
	if _acquired < react:
		return
	var from: Vector3 = body.muzzle_pos()
	var mark: Vector3 = _mark()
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
		if suited and is_auto:
			_burst = randi_range(20, 45)
	if _cd > 0.0:
		return
	# The way his rounds will go, from the barrel and not from the eye, as far as the man
	# they are for. It was looked at for two metres, and one in five went into a wall.
	if _bore_t <= 0.0 or not _bore:
		_bore_t = 0.1
		_bore = _way_clear(from, mark)
	if not _bore:
		_burst = 0
		_cd = 0.12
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
		dmg_scale if target is Walker else 1.0, _quiet_shot(), Vector3.ZERO, body.muzzle)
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
	var threat: Vector3 = _seen_at
	if _arrived(COVER_AT) and _seen_t < 8.0 and _rounds > 0 \
			and threat.distance_to(global_position) < 90.0:
		_blind_look -= delta
		if _blind_look <= 0.0:
			_blind_look = 1.0
			_blind_side = _blind_way(threat)
			if not _gets_there(threat):
				_blind_side = Vector2.ZERO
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
	_loose_off(threat + Vector3(randf_range(-2.0, 2.0), randf_range(0.6, 2.2), randf_range(-2.0, 2.0)), 0.06 / skill)
	blind_shots += 1
	if _burst <= 0:
		_pause = randf_range(1.2, 2.8)

## One round at `mark`, or `err` or so wide of it, with nobody looking along the barrel.
func _loose_off(mark: Vector3, err: float) -> void:
	var from: Vector3 = body.muzzle_pos()
	var b := Basis.looking_at((mark - from).normalized(), Vector3.UP)
	var aim: Vector3 = (b * Vector3(randfn(0.0, err), randfn(0.0, err), -1.0)).normalized()
	Firearm.fire(get_tree().current_scene, self, team, gun, from, aim, float(gun["hip"]) * 2.0,
		dmg_scale, _quiet_shot(), Vector3.ZERO, body.muzzle)
	_report(from)
	body.kick(clampf(float(gun["kick"]) * 34.0, 0.3, 1.5))
	_rounds -= 1
	shots += 1
	_burst -= 1
	_cd = float(gun["cd"]) if gun["auto"] else maxf(float(gun["cd"]), 0.3) + randf() * 0.3

## Blinded, and one of those who fire back all the same: from the hip, down a barrel that
## wanders over where he last had somebody, for as long as there is anything in it.
func _fire_wild() -> void:
	body.in_blind = Vector2.ZERO
	if _reels != WILD or _rounds <= 0 or _cd > 0.0 or (_burst <= 0 and _pause > 0.0):
		return
	if _burst <= 0:
		_burst = randi_range(3, 8) if bool(gun["auto"]) else randi_range(1, 2)
	_loose_off(body.muzzle_pos() + Vector3(-sin(yaw), randf_range(-0.03, 0.05), -cos(yaw)) * 20.0, 0.05)
	if _burst <= 0:
		_pause = randf_range(0.4, 1.2)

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

## Would rounds put over his cover, or round it, get as far as `threat` -- or only into the
## next wall along? He is guessing where they are, not what is between.
func _gets_there(threat: Vector3) -> bool:
	if _blind_side == Vector2.ZERO:
		return false
	var to := Vector3(threat.x - global_position.x, 0.0, threat.z - global_position.z).normalized()
	var out: Vector3 = global_position + to * 0.4 + (Vector3(0.0, 1.75, 0.0) if _blind_side.x == 0.0
		else Vector3(-to.z, 0.0, to.x) * _blind_side.x * 0.75 + Vector3(0.0, 1.3, 0.0))
	var at: Vector3 = threat + Vector3(0.0, 1.1, 0.0)
	return out.distance_to(at) * (1.0 - Furnish.segment(out, at)) < 3.0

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
	body.in_dazed = 1.0 if state == DAZED else 0.0
	if state == DAZED:
		body.in_ready = 1.0 if _reels == WILD else 0.0
	body.in_reload = (1.0 - clampf(_reload / _reload_span, 0.0, 1.0)) if _reload > 0.0 else -1.0
	body.in_rounds = _rounds
	body.in_take = mini(maxi(int(gun["mag"]) - _rounds, 0), _spare)
	body.in_foot_ik = far < 45.0
	# near enough to see him knocked about: kept a little further than it is
	# given, so a man walking the edge of it is not made and unmade
	body.in_physical = looks < (22.0 if body.in_physical else 18.0)
	if _melee_t >= 0.0:
		body.in_action = "stab"
		body.in_action_t = _melee_t
	elif _throw_t >= 0.0:
		body.in_action = "throw"
		body.in_action_t = _throw_t
	elif _grab_t >= 0.0:
		body.in_action = "grab"
		body.in_action_t = _grab_t
		body.in_point = (_fetch.global_position if is_instance_valid(_fetch) else global_position + fwd * 0.6) \
			+ Vector3(0.0, 0.08, 0.0)
	elif body.in_action in ["stab", "throw", "grab"]:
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
	if _throw_t >= 0.0:
		_throw(delta)
	_pose(delta, (global_position - before) / maxf(delta, 0.001))

## What another machine is told of him besides where he is, and what his picture there makes
## of it.
func net_flags() -> int:
	var wild: bool = state == DAZED and _reels == WILD
	return 1 | (2 if crouching else 0) | (4 if state == FIGHT or wild else 0) | (8 if state == DAZED else 0) \
		| (16 if suited else 0) | (32 if gun_post != null else 0)

func ghost_flags(f: int) -> void:
	crouching = (f & 2) != 0
	_reels = WILD if (f & 4) != 0 else DOWN
	state = DAZED if (f & 8) != 0 else (FIGHT if (f & 4) != 0 else ROAM)
	if (f & 16) != 0 and not suited:
		suit_up()
	if body.has_gun() and is_instance_valid(body.gun_node) and body.gun_node.visible == ((f & 32) != 0):
		_show_gun((f & 32) == 0)

## The host's man has let go of a grenade: the rest of the swing.
func ghost_throw() -> void:
	_throw_t = THROW_GOES

## The host's man fired: the flash, the report and a round down his line of
## sight that hurts nothing. What it hit comes over on its own.
func ghost_shot() -> void:
	if not alive or gun.is_empty() or not is_inside_tree():
		return
	var world := get_tree().current_scene
	var aim := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var armed: bool = body != null and body.has_gun()
	var muzzle: Vector3 = body.muzzle_pos() if armed else eye()
	Effects.muzzle_flash(world, muzzle + aim * 0.12, aim, Firearm.flash_of(gun),
		body.muzzle if armed else self as Node3D)
	Firearm.report(world, gun, muzzle)
	var cp: Tracer = Effects.bullet(world, muzzle, aim * float(gun["muzzle"]), null, 0.0, team, 1.0, 3.5,
		Firearm.drag_of(gun), 0.0, String(gun.get("id", "")))
	# what it was, for the wound it leaves here (`Wounds`)
	if cp != null:
		cp.wound_power = float(gun.get("dmg", 26.0))
		cp.wound_through = float(gun.get("pen", 0.0)) >= Tracer.MAN_COST

## What is in the hands of the host's man, by its place in `Firearm.KIT`: his pistol, a
## gun he has picked up, the tube on his shoulder.
func ghost_hands(i: int) -> void:
	if melee_only or not body.has_gun() or i < 0 or i >= Firearm.KIT.size() \
			or String(body.gun["id"]) == String(Firearm.KIT[i]["id"]):
		return
	var g: Dictionary = Firearm.KIT[i]
	body.equip(g)
	if g.has("launcher"):
		return                       # (his rifle is still what he fires bursts with)
	gun = g
	if not g.get("hand", false):
		kit = String(g["id"])

## The host says he died: he falls here the way he fell there.
func ghost_die(head: bool) -> void:
	if not alive:
		return
	alive = false
	remove_from_group("infantry")
	# and what he carried is there for whoever is on this machine to pick up, as it is
	# there for whoever is on the host
	if not melee_only:
		Firearm.drop(get_tree().current_scene, kit, int(Firearm.spec(kit)["mag"]) >> 1, global_position,
			body.gun_node if body.has_gun() and String(body.gun["id"]) == kit else null)
	var u: Array = _uniform()
	if is_instance_valid(arena) and arena.has_method("forget_ghost"):
		arena.forget_ghost(self)
	body.leaving = true
	# (what killed him nobody has said: the burst he has just been caught in, or else a
	# round, and there a rifle's. As neither he lost an arm by it, every time)
	Ragdoll.fall(get_tree().current_scene, global_transform, Vector3.ZERO, u[0], u[1],
		35.0, head, false, Vector3.ZERO, 16.0, body, Ragdoll.caught(global_position).is_empty())
	queue_free()
