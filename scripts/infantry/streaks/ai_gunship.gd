class_name AIGunship
extends UavDrone
## The AC-130 when it is one of the men who has sent for it: in from out of town, round it
## at nine hundred metres with its guns to the middle of it, and its crew at them, on whoever
## of the others they can see from up there. (The player is the gunner of his own:
## `StreetFight.cqb_gunship`.)
##
## It is flown round as the drone is and does nothing else, so that is all there is to it:
## a line in, a circle, a line out. On every other machine it is the same line and the same
## circle from the same place, hurting nobody, and its shells are told of one by one as
## a vehicle's are (`NetLaunches.share`).

const UP := 900.0
const OUT := 1300.0
const PACE := 90.0
## Seconds on the way in, over the town and on the way out.
const IN_FOR := 30.0
const OVER_FOR := 45.0
const OUT_FOR := 30.0
## Two men's missiles, as a rule.
const HEALTH := 260.0
## It is a while before its crew have the range of anybody: how far out the first of their
## rounds are, and the ones they get down to after `SETTLE` seconds on him.
const WIDE := 18.0
const CLOSE := 5.0
const SETTLE := 12.0
## So long between one clip of the forty and the next, and between two rounds of the hundred
## and five; and how far its fragments reach, as a share of what they do when it is a player
## at the guns. (With all of that, and as sure of its aim, it did for thirty men in half a
## minute: every round of the forty kills whoever is in the open nine metres from it.)
const CLIPS := Vector2(4.0, 7.0)
const HEAVIES := Vector2(14.0, 22.0)
const FRAGMENTS := 0.5
## No nearer than this to their own, a forty and a hundred and five; and to their armour.
const CLEAR := {"g40": 16.0, "g105": 30.0}
const CLEAR_HULL := 50.0

var owner_node: Node = null
## Only the look of it: see `CalledIn.picture`.
var picture := false
## How far along its way it is, in metres: nothing where it comes onto the circle.
var _along := 0.0
var _a0 := 0.0
var _guns := {}
var _cd := {"g40": 0.0, "g105": 7.0}
var _clip := 4
var _at: Node3D = null:
	get:
		return _at if is_instance_valid(_at) else null
var _on_t := 0.0
var _look_t := 0.0
var _roll := Vector3.ZERO

func _ready() -> void:
	add_to_group("hittable")
	add_to_group("drones")
	set_meta("streak", "gunship")
	health = HEALTH
	var spec: Dictionary = JetSpec.get_spec("ac130")
	for g: Dictionary in spec["guns"]:
		_guns[String(g["id"])] = g
	var m: Dictionary = JetFactory.build(spec)
	for g in m["gear"]:
		(g as Node3D).visible = false
	add_child(m["root"])

func station(over: Vector3, bearing := 0.0) -> void:
	_mid = over
	_a0 = bearing
	_along = -PACE * IN_FOR
	_fly(0.0)
	reset_physics_interpolation()
	Sfx.play_at(get_tree().current_scene, "roar", global_position, 8.0, 0.55, 9000.0)

func display_name() -> String:
	return "AC-130"

func hit_radius() -> float:
	return 14.0

## Is it round the town, or still on its way?
func over_town() -> bool:
	return alive and _along >= 0.0 and _along < PACE * OVER_FOR

## Round to the left: its guns are on that side.
func _fly(delta: float) -> void:
	_along += PACE * delta
	var on: float = clampf(_along, 0.0, PACE * OVER_FOR)
	var a: float = _a0 - on / OUT
	var way := Vector3(sin(a), 0.0, -cos(a))
	var at: Vector3 = _mid + Vector3(cos(a) * OUT, UP, sin(a) * OUT) + way * (_along - on)
	linear_velocity = way * PACE
	global_position = at
	look_at(at + way, Vector3.UP)
	# over into the turn as it comes to it, and level again after
	var turning: float = smoothstep(-1.5, 1.5, _along / PACE) * smoothstep(-1.5, 1.5, OVER_FOR - _along / PACE)
	rotate_object_local(Vector3.FORWARD, -atan(PACE * PACE / (9.81 * OUT)) * turning)

func _physics_process(delta: float) -> void:
	if not alive:
		_fall(delta)
		return
	_fly(delta)
	if _along > PACE * (OVER_FOR + OUT_FOR):
		queue_free()
	elif not picture and over_town() and is_instance_valid(arena):
		_work(delta)

# ------------------------------------------------------------------ its crew
func _work(delta: float) -> void:
	for g: String in _cd:
		_cd[g] = maxf(float(_cd[g]) - delta, 0.0)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.5
		var on: Node3D = _pick()
		if on != _at:
			_at = on
			_on_t = 0.0
	if _at == null:
		return
	_on_t += delta
	if _on_t < 1.5:
		return
	var mark: Vector3 = _middle(_at)
	# The forty, a clip of four and then the next; and the hundred and five for something
	# that is worth it.
	if float(_cd["g105"]) <= 0.0 and (_at is Tank or _about(mark, 12.0) >= 3) and not _ours_at(mark, "g105"):
		_send_round("g105", mark)
		_cd["g105"] = randf_range(HEAVIES.x, HEAVIES.y)
	elif float(_cd["g40"]) <= 0.0 and not _ours_at(mark, "g40"):
		_send_round("g40", mark)
		_clip -= 1
		_cd["g40"] = 60.0 / float(_guns["g40"]["rpm"])
		if _clip <= 0:
			_clip = 4
			_cd["g40"] = randf_range(CLIPS.x, CLIPS.y)

static func _middle(n: Node3D) -> Vector3:
	return n.global_position + Vector3(0.0, 1.4, 0.0) if n is Tank else Soldier.chest_of(n)

## Whoever is worth the most of those they can see: with others round him, or a missile on
## his shoulder, or in armour. (No more than a few looks at a time: it is a long way down.)
func _pick() -> Node3D:
	var best: Node3D = null
	var most := 0.0
	var looks := 5
	var them: Array = arena.enemies_of(team).duplicate()
	them.shuffle()
	them.append_array(arena.armour_of(1 - team))
	for n in them:
		if not is_instance_valid(n) or not n.is_alive():
			continue
		var at: Vector3 = _middle(n)
		var worth: float = Tank.threat_to_aircraft(n) + 0.6 * float(_about(at, 12.0)) + (0.9 if n == _at else 0.0)
		if worth <= most or _ours_at(at, "g40"):
			continue
		looks -= 1
		if Firearm.can_see(global_position, at):
			most = worth
			best = n
		if looks <= 0:
			break
	return best

## How many of the others are within `r` of `at`.
func _about(at: Vector3, r: float) -> int:
	var n := 0
	for m in arena.enemies_of(team):
		if is_instance_valid(m) and m.is_alive() and (m as Node3D).global_position.distance_to(at) < r:
			n += 1
	return n

func _ours_at(at: Vector3, gid: String) -> bool:
	for m in arena.friends_of(team):
		if is_instance_valid(m) and m.is_alive() and (m as Node3D).global_position.distance_to(at) < float(CLEAR[gid]):
			return true
	for t: Tank in arena.armour_of(team):
		if t.global_position.distance_to(at) < CLEAR_HULL:
			return true
	return false

func _send_round(gid: String, mark: Vector3) -> void:
	var world: Node = get_tree().current_scene
	var g: Dictionary = _guns[gid]
	# (a player is one man with a sixteenth of a side after him: they take longer over him)
	var settle: float = SETTLE * (1.0 if _at is Soldier or _at is Tank else 1.8)
	var off: float = lerpf(WIDE, CLOSE, clampf(_on_t / settle, 0.0, 1.0)) * sqrt(randf())
	var a: float = randf() * TAU
	var from: Vector3 = global_transform * Vector3(-2.4, -0.6, 0.0)
	var vt := Vector3.ZERO
	if "vel" in _at:
		vt = _at.get("vel")
	elif "linear_velocity" in _at:
		vt = _at.get("linear_velocity")
	var dir: Vector3 = GunshipBattery.laid_on(mark + Vector3(cos(a), 0.0, sin(a)) * off, from,
		float(g["muzzle"]), linear_velocity, vt)
	var shell := GunShell.new()
	shell.vel = dir * float(g["muzzle"]) + linear_velocity
	shell.drag = 0.0
	shell.damage = float(g["damage"])
	shell.blast = float(g["blast"])
	shell.frag = float(g.get("frag", 0.0)) * FRAGMENTS
	shell.shooter = self
	shell.team = team
	world.add_child(shell)
	shell.global_position = from
	if Sim.net != null and Sim.net.active:
		Sim.net.launches.share(self, shell)
	var heavy: bool = gid == "g105"
	Effects.muzzle_flash(world, from, dir, 2.6 if heavy else 1.3, self)
	Sfx.play_at(world, "boom" if heavy else "rifle", from, -2.0 if heavy else -6.0, 0.55 if heavy else 0.8, 3000.0)

# ------------------------------------------------------------- shot down
func _tell_down() -> void:
	if is_instance_valid(arena):
		arena.streaks.came_down("gunship", team)

## Down it comes, burning, along the way it was going.
func go_down() -> void:
	alive = false
	remove_from_group("hittable")
	remove_from_group("drones")
	Effects.explosion(get_tree().current_scene, global_position, 12.0)
	_roll = Vector3(randf_range(-0.18, -0.05), randf_range(-0.12, 0.12), randf_range(0.25, 0.8) * (1.0 if randf() < 0.5 else -1.0))
	var smoke: Puffs = Effects.trail_particles(Color(0.22, 0.20, 0.19), 5.0, 40)
	smoke.lifetime = 3.6
	smoke.emitting = true
	add_child(smoke)
	var fire: Puffs = Effects.ember_particles(Color(1.0, 0.55, 0.18), 3.0, 26)
	fire.emitting = true
	add_child(fire)

func _fall(delta: float) -> void:
	linear_velocity += Vector3.DOWN * 8.0 * delta
	linear_velocity *= 1.0 - 0.04 * delta
	global_position += linear_velocity * delta
	global_transform.basis = (global_transform.basis * Basis.from_euler(_roll * delta)).orthonormalized()
	var at: Vector3 = global_position
	if at.y < Sim.height_under(at.x, at.y + 5.0, at.z) + 2.0:
		var was: Array = Effects.burst_by(null, -1)
		Effects.mute_blast = picture
		Effects.explosion(get_tree().current_scene, at, 22.0, true)
		Effects.mute_blast = false
		Effects.burst_over(was)
		queue_free()
