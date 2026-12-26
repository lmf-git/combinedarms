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
## The AI of both sides set them down and throw them as well (`Soldier`), and
## one of them who sees one lying there may shoot it.
##
## What he puts down for his own side is one of these too (`KITS`): a medic's bag and a box of
## ammunition, which see to whoever comes up to them until there is nothing left in them,
## and a beacon, which the player who left it comes in by after he has been killed. They do
## not go off: a round through one is the end of it, and no more. Each machine sees to the men it
## runs, from its own picture of one.
##
## Each is the placer's machine's to set off and to deal damage with; every
## other machine has a picture of it (`harmless`) that goes off when told,
## as a grenade's does (`NetLaunches.share_charge`), or goes when it is told
## that it has been taken away.

const KINDS := ["claymore", "mine", "c4", "medic", "ammo", "beacon", "repair", "quad"]
## (The repair tool is not put down: it stays in his hand, `WalkerArms._weld`. Nor is the drone,
## which flies: `Quadcopter`.)
const KITS := ["medic", "ammo", "beacon"]
const NAMES := {"claymore": "CLAYMORE", "mine": "MINE", "c4": "C4", "medic": "MEDIC BAG",
	"ammo": "AMMO BOX", "beacon": "BEACON", "repair": "REPAIR TOOL", "quad": "RECON DRONE"}
const NOTES := {
	"claymore": "Claymore — set it facing the way they will come; anyone of theirs a few paces in front of it sets it off",
	"mine": "Mine — buried at your feet; a man or a vehicle of theirs onto it sets it off",
	"c4": "C4 — thrown, sticks to walls and vehicles; Y sets it off. Opens walls and armour",
	"medic": "Medic bag — put down at your feet; whoever of yours is hurt gets better beside it, under fire or not",
	"ammo": "Ammo box — put down at your feet; a magazine at a time, and then grenades, for whoever of yours is beside it",
	"beacon": "Beacon — put down somewhere quiet; the next three times you are killed you come in beside it",
	"repair": "Repair tool — hold Y at the side of a vehicle: mends one of yours, burns through one of theirs",
	"quad": "Recon drone — Y puts it up and you see through it; whoever of theirs it sees is marked for your side. Y again: your own eyes"}
## How many he carries of each, from every deploy. (Of the repair tool's gas and the drone's
## battery, hundredths.)
const CARRY := {"claymore": 2, "mine": 2, "c4": 2, "medic": 2, "ammo": 2, "beacon": 1, "repair": 100, "quad": 100}
## What there is in one: health, things handed out, times it can be come in by. Nobody comes in by a
## beacon that one of theirs is this near to.
const STOCK := {"medic": 350.0, "ammo": 24.0, "beacon": 3.0}
const STOOD_OVER := 9.0
## How near he has to be, and how much better he gets in a second.
const SERVES := 3.2
const HEAL := 16.0
const SERVE_EVERY := 0.25
## At most this many of one man's out at once: the oldest goes first.
const OUT_MAX := 4
## How long one of the AI's lies there after the man who set it down is dead.
const LEFT := 50.0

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
## Which one across the wire; and whether its owner has been told that it was hit here.
var key := ""
var _told := false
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
## Put down by the player of this machine.
var mine := false
## What is left in it, and what has been had out of it on this machine since the others were told.
var stock := 0.0
var _had := 0.0
var _had_t := 0.0
## Who is beside a box of ammunition, and how long until he is handed something.
var _served := {}
## Set down by one of the AI: it does not outlive him for ever.
var _his := false
var _left := LEFT
## When it next looks for whoever is by it: often enough to miss nobody running, and
## each of them at its own moment.
const LOOK := 0.05
var _look := randf() * LOOK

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

## One set down by `by`, who is standing at `feet` and facing `way`: at his feet, a little
## in front, on whatever is under it there; here and on every other machine.
static func lay(world: Node, by: Node, side: int, what: String, feet: Vector3, way: Vector3) -> Charge:
	var face := Vector3(way.x, 0.0, way.z)
	face = face.normalized() if face.length() > 0.05 else Vector3.FORWARD
	var at: Vector3 = feet + face * 0.7
	if Obstacles.segment(feet + Vector3(0, 0.3, 0), at + Vector3(0, 0.3, 0)) < 1.0:
		at = feet + face * 0.25
	at.y = Firearm.floor_for(at + Vector3(0, 0.4, 0))
	return _put(world, by, side, what, Transform3D(Basis.looking_at(face, Vector3.UP), at), Vector3.ZERO)

## C4, out of the hand of `by` at `from`.
static func toss(world: Node, by: Node, side: int, from: Vector3, speed: Vector3) -> Charge:
	return _put(world, by, side, "c4", Transform3D(Basis.IDENTITY, from), speed)

static func _put(world: Node, by: Node, side: int, what: String, xf: Transform3D, speed: Vector3) -> Charge:
	var c := Charge.new()
	c.kind = what
	c.team = side
	c.placer = by
	c._his = by is Soldier
	c.mine = by is Walker
	c.vel = speed
	c.flying = speed != Vector3.ZERO
	world.add_child(c)
	c.global_transform = xf
	if Sim.net != null:
		Sim.net.launches.share_charge(c)
	Sfx.play_at(world, "cloth", xf.origin, -8.0, 0.9, 25.0)
	return c

func _enter_tree() -> void:
	add_to_group(&"charges")
	live += 1

func _exit_tree() -> void:
	live -= 1

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stock = float(STOCK.get(kind, 0.0))
	var st := MeshKit.begin()
	var dark := MeshKit.begin()
	match kind:
		"medic":
			# a soft bag laid open: the two halves of it, what is in the pockets, a cross on the flap
			MeshKit.box(st, Vector3(0.46, 0.13, 0.30), Vector3(0, 0.065, 0.02))
			MeshKit.box(st, Vector3(0.46, 0.30, 0.05), Vector3(0, 0.24, 0.19))
			add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.33, 0.35, 0.24), 0.95, 0.0)), "Body"))
			for k in 4:
				MeshKit.box(dark, Vector3(0.07, 0.05, 0.16), Vector3(-0.15 + 0.10 * float(k), 0.145, 0.0))
			var white := MeshKit.begin()
			MeshKit.box(white, Vector3(0.22, 0.22, 0.006), Vector3(0, 0.25, 0.162))
			add_child(MeshKit.mi(MeshKit.finish(white, MeshKit.mat(Color(0.86, 0.87, 0.84), 0.9, 0.0)), "Flap"))
			var cross := MeshKit.begin()
			MeshKit.box(cross, Vector3(0.16, 0.055, 0.006), Vector3(0, 0.25, 0.157))
			MeshKit.box(cross, Vector3(0.055, 0.16, 0.006), Vector3(0, 0.25, 0.156))
			add_child(MeshKit.mi(MeshKit.finish(cross, MeshKit.mat(Color(0.08, 0.42, 0.20), 0.8, 0.0)), "Cross"))
		"ammo":
			# a steel box with its lid back, and the magazines stood up in it
			MeshKit.box(st, Vector3(0.44, 0.17, 0.22), Vector3(0, 0.085, 0))
			MeshKit.box(st, Vector3(0.44, 0.22, 0.02), Vector3(0, 0.27, 0.115))
			add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.27, 0.31, 0.21), 0.7, 0.25)), "Body"))
			for k in 7:
				MeshKit.box(dark, Vector3(0.026, 0.10, 0.075), Vector3(-0.165 + 0.055 * float(k), 0.20, -0.01))
			var band := MeshKit.begin()
			MeshKit.box(band, Vector3(0.30, 0.03, 0.004), Vector3(0, 0.09, -0.112))
			add_child(MeshKit.mi(MeshKit.finish(band, MeshKit.mat(Color(0.85, 0.72, 0.20), 0.7, 0.0)), "Band"))
		"beacon":
			# a radio on the ground with its whip up, and a light on it
			MeshKit.box(st, Vector3(0.24, 0.20, 0.13), Vector3(0, 0.12, 0))
			MeshKit.box(st, Vector3(0.28, 0.02, 0.17), Vector3(0, 0.01, 0))
			add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.24, 0.27, 0.19), 0.75, 0.15)), "Body"))
			MeshKit.rod(dark, Vector3(0.09, 0.22, 0.03), Vector3(0.11, 0.98, 0.05), 0.006, 0.0025)
			MeshKit.box(dark, Vector3(0.17, 0.10, 0.006), Vector3(-0.01, 0.13, -0.067))
			_lamp(Vector3(-0.08, 0.232, 0.0), Color(0.15, 0.55, 1.0), Color(0.4, 1.6, 4.0))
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
			_lamp(Vector3(0.06, 0.078, 0), Color(1, 0.1, 0.05), Color(4.0, 0.3, 0.1))
	add_child(MeshKit.mi(MeshKit.finish(dark, MeshKit.mat(Color(0.15, 0.15, 0.13), 0.7, 0.3)), "Parts"))

## The little light on it, which blinks.
func _lamp(at: Vector3, col: Color, glow: Color) -> void:
	_led = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.006
	sm.height = 0.012
	_led.mesh = sm
	_led.material_override = MeshKit.mat(col, 0.3, 0.0, glow)
	_led.position = at
	add_child(_led)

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
	if kind in ["medic", "ammo"]:
		_serve(delta)
	if harmless:
		return
	if _his and not (is_instance_valid(placer) and placer.is_alive()):
		_left -= delta
		if _left <= 0.0:
			take_away()
			return
	if is_kit():
		return
	arm_t -= delta
	if _trip >= 0.0:
		_trip -= delta
		if _trip < 0.0:
			go()
		return
	if arm_t > 0.0:
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK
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

func is_kit() -> bool:
	return kind in KITS

## Whoever of its side is beside a bag or a box, seen to. (Those that this machine runs: the
## others have their own picture of it, where they are run.)
func _serve(delta: float) -> void:
	_look -= delta
	if _look > 0.0 or stock <= 0.0:
		return
	_look = SERVE_EVERY
	var here := {}
	for n in Effects.on_foot(get_tree()):
		if not (n is Walker or n is Soldier) or KillFeed.team_of(n) != team or not n.is_alive() or n.get("ghost") == true:
			continue
		var gap: Vector3 = (n as Node3D).global_position - global_position
		if gap.length_squared() > SERVES * SERVES or absf(gap.y) > 1.8:
			continue
		if kind == "medic":
			var better: float = minf(minf(100.0 - float(n.health), HEAL * SERVE_EVERY), stock - _had)
			if better > 0.0:
				n.health += better
				_had += better
		else:
			var id: int = n.get_instance_id()
			var wait: float = float(_served.get(id, 0.7)) - SERVE_EVERY
			if wait <= 0.0:
				wait = n.top_up()
				if wait > 0.0:
					_had += 1.0
			here[id] = wait
	_served = here
	_had_t += SERVE_EVERY
	if _had > 0.0 and (_had_t >= 1.0 or _had >= stock):
		if Sim.net != null:
			Sim.net.launches.share_charge_used(self, _had)
		var out: float = _had
		_had = 0.0
		_had_t = 0.0
		used(out)

## So much has been had out of it, here or on another machine: with the last of it, it goes.
func used(amount: float) -> void:
	stock -= amount
	if stock <= 0.0 and not harmless:
		take_away()

## The player's beacon, if he has one out.
static func beacon(tree: SceneTree) -> Charge:
	for g in tree.get_nodes_in_group(&"charges"):
		var c := g as Charge
		if c != null and c.mine and c.kind == "beacon" and c.is_alive():
			return c
	return null

## The nearest bag or box (`what`) of `side`'s within `r` of `at` with anything left in it.
static func kit_near(tree: SceneTree, side: int, what: String, at: Vector3, r: float) -> Charge:
	var best: Charge = null
	if live <= 0:
		return best
	for g in tree.get_nodes_in_group(&"charges"):
		var c := g as Charge
		if c == null or c.kind != what or c.team != side or not c.is_alive() or c.stock <= 0.0:
			continue
		var gap: Vector3 = c.global_position - at
		# (one on another floor is further off than it looks)
		var d: float = gap.length() + (12.0 if absf(gap.y) > 2.0 else 0.0)
		if d < r:
			r = d
			best = c
	return best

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
	# (a dog, but not a gun on its legs, which was there before it or was stood there after)
	return not (n is SentryTurret or n is GunPost)

## Is it still there to go off: what a man of the AI who means to shoot it asks.
func is_alive() -> bool:
	return not _gone

## Stuck to a vehicle, which carries it about.
func is_on_something() -> bool:
	return is_instance_valid(_on)

## Where to shoot it.
func middle() -> Vector3:
	return global_position + global_basis.y * (0.13 if is_kit() else 0.09 if kind == "claymore" else 0.03)

## Which way out from in front of it a man at `p` has to go before it goes off, or nothing
## where he is out of its way already: off to the side of what a claymore throws, and
## straight away from the others.
func way_out(p: Vector3) -> Vector3:
	if is_kit():
		return Vector3.ZERO
	var to := Vector3(p.x - global_position.x, 0.0, p.z - global_position.z)
	var far: float = to.length()
	if kind != "claymore":
		return to / maxf(far, 0.01) if far < (6.0 if kind == "mine" else 7.5) else Vector3.ZERO
	var face := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z).normalized()
	if far > 22.0 or to.dot(face) < far * cos(FAN * 0.5 + 0.15):
		return Vector3.ZERO
	var side := Vector3(-face.z, 0.0, face.x)
	return side if to.dot(side) >= 0.0 else -side

## Gone without going off: here, and on every machine that has a picture of it.
func take_away() -> void:
	if _gone:
		return
	_gone = true
	if not harmless and Sim.net != null:
		Sim.net.launches.share_charge_off(self)
	queue_free()

func _someone_in_front() -> bool:
	var me: Vector3 = global_position + Vector3(0, 0.1, 0)
	var face: Vector3 = -global_basis.z
	face.y = 0.0
	face = face.normalized()
	for n in Effects.on_foot(get_tree()):
		# (how near first: that is what nearly all of them are not)
		if not is_instance_valid(n) or not (n is Node3D) \
				or (n as Node3D).global_position.distance_squared_to(me) > 12.0 or not _foe(n):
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
	for n in Effects.on_foot(get_tree()):
		if not is_instance_valid(n) or not (n is Node3D) \
				or (n as Node3D).global_position.distance_squared_to(me) > 2.0 or not _foe(n):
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
	if is_kit():
		# only shot to pieces, wherever it is seen
		Effects.dust(world, middle(), 1.2)
		Sfx.play_at(world, "clink", at, -4.0, 0.8, 40.0)
		if mine and kind == "beacon":
			Sim.report("your beacon has been shot to pieces", Sim.Ev.BAD)
		queue_free()
		return
	var was_cause: String = KillFeed.cause
	KillFeed.cause = kind
	# (his side is spared it, whatever sort of a fight it is; he who put it there is not)
	var was_by: Array = Effects.burst_by(placer, team, true)
	var was_mute: bool = Effects.mute_blast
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
	Effects.burst_over(was_by)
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
			t.loose = true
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

## The step from `a` to `b` of a round fired on this machine, through any of them: it goes
## off -- on the placer's machine, which is told if it is another one. (It was left to the
## picture of the round there, which goes much the same way and not to the finger's breadth
## it takes to hit one of these.)
static func struck(tree: SceneTree, a: Vector3, b: Vector3) -> void:
	if live <= 0 or tree == null:
		return
	for g in tree.get_nodes_in_group(&"charges"):
		var c := g as Charge
		if c == null or c._gone or c.flying:
			continue
		var p: Vector3 = c.global_position + Vector3(0, 0.06, 0)
		var r: float = SHOT_R
		if c.is_kit():
			p = c.middle()
			r = 0.22
		if Geometry3D.get_closest_point_to_segment(p, a, b).distance_squared_to(p) >= r * r:
			continue
		if not c.harmless:
			c.go()
		elif not c._told and Sim.net != null:
			c._told = true
			Sim.net.launches.share_charge_shot(c)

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
