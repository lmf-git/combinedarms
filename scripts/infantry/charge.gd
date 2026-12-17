class_name Charge
extends Node3D
## Explosives a man sets down and leaves, from his loadout's EQUIPMENT
## (`Walker.equip`): a claymore, a mine, or C4.
##
## A claymore stands on its legs facing where he looked, and goes off when
## anyone of the other side comes within a few paces in front of it: a fan of
## steel balls thrown forward, each a round of its own (`Tracer`), so what it
## does to a man -- and to a wall, a car, the man behind the first -- is what
## the balls do. A mine lies buried at his feet until a man or a vehicle of
## the other side comes onto it. C4 is thrown, sticks to whatever it meets --
## a wall, the ground, the side of a vehicle, which carries it off -- and goes
## when he sets it off (`detonate`): it holes walls and opens vehicles.
##
## Each is the placer's machine's to set off and to deal damage with; every
## other machine has a picture of it (`harmless`) that goes off when told,
## as a grenade's does (`NetLaunches.share_charge`).

const KINDS := ["claymore", "mine", "c4"]
const NAMES := {"claymore": "CLAYMORE", "mine": "MINE", "c4": "C4"}
const NOTES := {
	"claymore": "Claymore — set it facing the way they will come; anyone of theirs a few paces in front of it sets it off",
	"mine": "Mine — buried at your feet; a man or a vehicle of theirs onto it sets it off",
	"c4": "C4 — thrown, sticks to walls and vehicles; Y sets it off. Opens walls and armour"}
## How many he carries of each, from every deploy.
const CARRY := {"claymore": 2, "mine": 2, "c4": 2}
## At most this many of one man's out at once: the oldest goes first.
const OUT_MAX := 4

## The equipment a class carries (`Firearm.CLASSES`, the deploy menu).
static func of(c: Dictionary) -> String:
	var k: String = String(c.get("equip", "claymore"))
	return k if KINDS.has(k) else "claymore"

var kind := "claymore"
var team := 0
## Who set it down: the kill is his.
var placer: Node = null
## A picture of one set down on another machine (see above).
var harmless := false
## Which one across the wire.
var key := ""
## Thrown (C4) until it meets something.
var vel := Vector3.ZERO
var flying := false
## How long after it is set down it will go off for anyone: a second to step
## away from it.
var arm_t := 1.2
var _gone := false
## Stuck to a vehicle: where on it, in its frame.
var _on: Node3D = null
var _on_xf := Transform3D.IDENTITY
## A claymore's or a mine's man found: it goes a moment later.
var _trip := -1.0
var _blink := 0.0
var _led: MeshInstance3D = null

## How near in front of a claymore, how wide its eye, how near a mine.
const CLAY_REACH := 2.6
const CLAY_COS := 0.5
const MINE_R := 0.75
## A claymore's balls: how many there are drawn as rounds, how hard each
## hits, the fan across and up, and how fast they go.
const BALLS := 48
const BALL_DMG := 34.0
const FAN := 0.55
const FAN_UP := 0.16
const BALL_SPEED := 1200.0
## What a round passing this near it does: sets it off.
const SHOT_R := 0.16

static var live := 0

func _enter_tree() -> void:
	add_to_group(&"charges")
	live += 1

func _exit_tree() -> void:
	live -= 1

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var st := MeshKit.begin()
	var dark := MeshKit.begin()
	match kind:
		"claymore":
			# the curved green box, convex face to -Z, on two pairs of legs
			MeshKit.box(st, Vector3(0.09, 0.085, 0.035), Vector3(0, 0.10, -0.006))
			for sx in [-1.0, 1.0]:
				MeshKit.box(st, Vector3(0.075, 0.085, 0.035), Vector3(sx * 0.078, 0.10, 0.006))
				MeshKit.box(dark, Vector3(0.006, 0.07, 0.006), Vector3(sx * 0.085, 0.035, -0.012))
				MeshKit.box(dark, Vector3(0.006, 0.07, 0.006), Vector3(sx * 0.085, 0.035, 0.022))
			# the detonator well on top
			MeshKit.box(dark, Vector3(0.02, 0.02, 0.016), Vector3(0.03, 0.15, 0.0))
			add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.30, 0.34, 0.20), 0.75, 0.05)), "Body"))
		"mine":
			# a round case, most of it under the ground; the pressure plate on top
			MeshKit.cone(st, 0.11, 0.11, -0.02, 0.02, Vector3.ZERO, 16)
			MeshKit.cone(dark, 0.04, 0.04, -0.01, 0.01, Vector3(0, 0, -0.022), 10)
			var mm := MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.26, 0.27, 0.20), 0.85, 0.05)), "Body")
			mm.rotation.x = -PI * 0.5
			mm.position.y = -0.005
			add_child(mm)
			var pm := MeshKit.mi(MeshKit.finish(dark, MeshKit.mat(Color(0.16, 0.16, 0.14), 0.8, 0.1)), "Plate")
			pm.rotation.x = -PI * 0.5
			add_child(pm)
			# kicked-over earth round it
			var dirt := MeshKit.begin()
			MeshKit.cone(dirt, 0.17, 0.12, -0.012, 0.012, Vector3.ZERO, 12)
			var dm := MeshKit.mi(MeshKit.finish(dirt, MeshKit.mat(Color(0.30, 0.25, 0.19), 0.95, 0.0)), "Dirt")
			dm.rotation.x = -PI * 0.5
			dm.position.y = -0.01
			add_child(dm)
			return
		"c4":
			# a block of putty in its wrapping, a detonator in the end, its light
			MeshKit.box(st, Vector3(0.17, 0.05, 0.09), Vector3(0, 0.025, 0))
			MeshKit.box(dark, Vector3(0.03, 0.025, 0.025), Vector3(0.06, 0.06, 0))
			add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.82, 0.80, 0.70), 0.9, 0.0)), "Body"))
			_led = MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.006
			sm.height = 0.012
			_led.mesh = sm
			_led.material_override = MeshKit.mat(Color(1, 0.1, 0.05), 0.3, 0.0, Color(4.0, 0.3, 0.1))
			_led.position = Vector3(0.06, 0.078, 0)
			add_child(_led)
	add_child(MeshKit.mi(MeshKit.finish(dark, MeshKit.mat(Color(0.15, 0.15, 0.13), 0.7, 0.3)), "Parts"))

func _physics_process(delta: float) -> void:
	if _gone:
		return
	if flying:
		_fly(delta)
		return
	if _on != null:
		if not is_instance_valid(_on) or not _on.is_inside_tree():
			_on = null
		else:
			global_transform = _on.global_transform * _on_xf
	if _led != null:
		_blink += delta
		_led.visible = fmod(_blink, 1.0) < 0.15
	if harmless:
		return
	arm_t -= delta
	if _trip >= 0.0:
		_trip -= delta
		if _trip < 0.0:
			go()
		return
	if arm_t > 0.0:
		return
	match kind:
		"claymore":
			if _someone_in_front():
				# the click, and it goes
				Sfx.play_at(get_tree().current_scene, "clink", global_position, -6.0, 0.7, 20.0)
				_trip = 0.12
		"mine":
			if _someone_on():
				Sfx.play_at(get_tree().current_scene, "clink", global_position, -4.0, 0.5, 20.0)
				_trip = 0.05

## Thrown C4: it falls, and sticks to the first thing it meets.
func _fly(delta: float) -> void:
	vel.y -= 9.81 * delta
	var was := global_position
	var to := was + vel * delta
	# a vehicle first: it sticks to the side of it and goes where it goes
	for v in get_tree().get_nodes_in_group("hittable"):
		if v is Tank and is_instance_valid(v) and (v as Tank).alive and (v as Tank).hull_distance(to) < 0.05:
			_stick(to, -vel.normalized(), v as Node3D)
			return
	var t_wall: float = Obstacles.segment(was, to)
	if t_wall < 1.0:
		var at: Vector3 = was.lerp(to, t_wall)
		var n := Vector3.UP
		if Obstacles.seg_id >= 0:
			n = Obstacles.face_of(Obstacles.seg_id, at)["n"]
		_stick(at + n * 0.01, n, null)
		return
	var fl: float = Firearm.floor_for(to)
	if to.y <= fl:
		_stick(Vector3(to.x, fl, to.z), Vector3.UP, null)
		return
	global_position = to
	rotation += Vector3(5.0, 2.0, 4.0) * delta

## Onto `n`'s face at `at`, flat against it, and onto `on` if it is a vehicle.
func _stick(at: Vector3, n: Vector3, on: Node3D) -> void:
	flying = false
	vel = Vector3.ZERO
	var up: Vector3 = n.normalized()
	var fwd: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	global_transform = Transform3D(Basis(up.cross(fwd), up, -fwd).orthonormalized(), at)
	if on != null:
		_on = on
		_on_xf = on.global_transform.affine_inverse() * global_transform
	Sfx.play_at(get_tree().current_scene, "clink", at, -10.0, 0.6, 25.0)

## Is somebody of the other side `who` -- living, a man.
func _foe(n: Node) -> bool:
	if not is_instance_valid(n) or not (n is Node3D):
		return false
	if n.has_method("is_alive") and not n.is_alive():
		return false
	if n == placer:
		return false
	if "team" in n and int(n.team) == team:
		return false
	if "side" in n and int(n.side) == team:
		return false
	return true

func _men() -> Array:
	var out: Array = get_tree().get_nodes_in_group("infantry")
	return out

func _someone_in_front() -> bool:
	var me: Vector3 = global_position + Vector3(0, 0.1, 0)
	var face: Vector3 = -global_basis.z
	face.y = 0.0
	face = face.normalized()
	for n in _men():
		if not _foe(n):
			continue
		var at: Vector3 = (n as Node3D).global_position + Vector3(0, 0.4, 0)
		var d: Vector3 = at - me
		if absf(d.y) > 1.6:
			continue
		var flat := Vector3(d.x, 0, d.z)
		var r: float = flat.length()
		if r > CLAY_REACH or r < 0.05:
			continue
		if flat.normalized().dot(face) < CLAY_COS:
			continue
		if Obstacles.segment(me, at) < 1.0:
			continue
		return true
	return false

func _someone_on() -> bool:
	var me: Vector3 = global_position
	for n in _men():
		if not _foe(n):
			continue
		var at: Vector3 = (n as Node3D).global_position
		if absf(at.y - me.y) < 0.5 and Vector2(at.x - me.x, at.z - me.z).length() < MINE_R:
			return true
	# and a vehicle of theirs over it
	for v in get_tree().get_nodes_in_group("hittable"):
		if not (v is Tank and is_instance_valid(v) and (v as Tank).alive):
			continue
		var t: Tank = v
		if t.team == team and (t.ai or t.occupied or t.driven):
			continue
		if not (t.ai or t.occupied or t.driven):
			continue
		if t.hull_distance(me) < 0.35:
			return true
	return false

## Set it off, now: by its own trigger, its placer's word, a round through it.
func go() -> void:
	if _gone:
		return
	_gone = true
	if not harmless and Sim.net != null:
		Sim.net.launches.share_charge_pop(self)
	var world := get_tree().current_scene
	var at: Vector3 = global_position
	var was_cause: String = KillFeed.cause
	KillFeed.cause = kind
	var was_credit: Node = Effects.credit
	var was_spare: int = Effects.spare_team
	var was_mute: bool = Effects.mute_blast
	Effects.credit = placer if is_instance_valid(placer) else null
	Effects.spare_team = team
	# a picture: seen and heard, hurting nobody
	Effects.mute_blast = harmless
	match kind:
		"claymore":
			_claymore(world, at)
		"mine":
			Effects.explosion(world, at + Vector3(0, 0.1, 0), 4.0, true, false)
			Effects.dust(world, at, 3.5)
			if not harmless:
				_vehicles(at, 3.0, 150.0, 0.9)
		"c4":
			# against a wall it holes it; on the open ground it is a big bang
			Effects.explosion(world, at, 6.5, true, false, 3.2)
			Effects.he_impact(world, at, 2.2)
			if not harmless:
				_vehicles(at, 4.5, 190.0, 1.0)
	Effects.mute_blast = was_mute
	Effects.credit = was_credit
	Effects.spare_team = was_spare
	KillFeed.cause = was_cause
	queue_free()

## The claymore's fan: a flash and dust out in front, the back-blast close
## behind it, and the balls -- each a round from where it stood, across its
## fan, the kill its placer's.
func _claymore(world: Node, at: Vector3) -> void:
	var face: Vector3 = -global_basis.z
	face.y = 0.0
	face = face.normalized() if face.length() > 0.01 else Vector3.FORWARD
	var mouth: Vector3 = at + Vector3(0, 0.11, 0) + face * 0.06
	Effects.muzzle_flash(world, mouth, face, 1.4)
	Effects.dust(world, mouth + face * 2.0, 3.0)
	Sfx.play_at(world, "frag", mouth, 4.0, randf_range(1.05, 1.15), 900.0)
	# the back-blast: close behind it, and anyone standing on it
	Effects._blast_infantry(world, at - face * 0.4, 2.2)
	var side: Vector3 = face.cross(Vector3.UP).normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) if key != "" else randi()
	for i in BALLS:
		var a: float = rng.randf_range(-FAN, FAN) * 0.5
		var u: float = rng.randf_range(-0.2, 1.0) * FAN_UP * 0.5
		var d: Vector3 = (face * cos(a) + side * sin(a) + Vector3.UP * u).normalized()
		var t: Tracer = Effects.bullet(world, mouth, d * BALL_SPEED * rng.randf_range(0.9, 1.05),
			placer if is_instance_valid(placer) and not harmless else null, 0.0 if harmless else BALL_DMG,
			team, 0.0, 0.5, 0.006, 0.05)
		if t != null:
			t.cause = "claymore"
			t.ball_d = 0.0032
			t.wound_power = BALL_DMG

## What it does to vehicles: by how near it went off to each hull, and
## underneath -- or stuck on -- in full; `k_armour` of it to armour.
func _vehicles(at: Vector3, reach: float, dmg: float, k_armour: float) -> void:
	for v in get_tree().get_nodes_in_group("hittable"):
		if not (is_instance_valid(v) and v is Tank and (v as Tank).alive):
			continue
		var t: Tank = v
		if t.team == team and (t.ai or t.occupied or t.driven):
			continue
		var hd: float = t.hull_distance(at)
		if hd > reach:
			continue
		var k: float = pow(1.0 - hd / reach, 1.1)
		if _on == t:
			k = 1.0
		var lp: Vector3 = t.global_transform.affine_inverse() * at
		var under: bool = lp.y < t.bounds.position.y + t.bounds.size.y * 0.3 \
			and absf(lp.x) < t.bounds.size.x * 0.5 and absf(lp.z) < t.bounds.size.z * 0.5
		var hit: float = dmg * k
		if not t.is_civil():
			hit *= k_armour if (under or _on == t) else k_armour * 0.4
		t.take_hit(hit, placer if is_instance_valid(placer) else null)
		var push: Vector3 = t.global_position - at
		push.y = maxf(push.y, 0.8)
		t.apply_central_impulse(push.normalized() * t.mass * 2.2 * k)
		if t.damage_fx != null:
			var near_pt: Vector3 = t.global_transform * lp.clamp(t.bounds.position, t.bounds.end)
			t.damage_fx.dent(near_pt, (t.global_position - at).normalized(), 14.0 * k + 4.0)
			if t.damage_fx.has_method("_break_glass"):
				t.damage_fx._break_glass(lp, 2 + int(k * 4.0))
		if t.tyres != null:
			for i in t.tyres.count():
				if t.tyres.wheel_world(i).distance_to(at) < reach * 0.6:
					t.tyres.puncture(i, true)

## A round's step from `a` to `b` through any of them sets it off. On the
## placer's machine only, as a grenade's.
static func struck(tree: SceneTree, a: Vector3, b: Vector3) -> void:
	if live <= 0 or tree == null:
		return
	for g in tree.get_nodes_in_group(&"charges"):
		var c := g as Charge
		if c == null or c.harmless or c._gone or c.flying:
			continue
		var p: Vector3 = c.global_position + Vector3(0, 0.06, 0)
		if Geometry3D.get_closest_point_to_segment(p, a, b).distance_squared_to(p) < SHOT_R * SHOT_R:
			c.go()

## Every piece of C4 `who` has out, set off.
static func detonate(tree: SceneTree, who: Node) -> int:
	var n := 0
	if tree == null:
		return n
	for g in tree.get_nodes_in_group(&"charges"):
		var c := g as Charge
		if c != null and not c.harmless and c.kind == "c4" and c.placer == who and not c._gone:
			c.go()
			n += 1
	return n

## How many of `who`'s are out.
static func out_of(tree: SceneTree, who: Node) -> Array:
	var out: Array = []
	if tree == null:
		return out
	for g in tree.get_nodes_in_group(&"charges"):
		var c := g as Charge
		if c != null and c.placer == who and not c._gone:
			out.append(c)
	return out
