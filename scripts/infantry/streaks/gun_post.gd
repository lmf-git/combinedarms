class_name GunPost
extends SentryTurret
## The HMG EMPLACEMENT streak: a heavy machine gun on a pedestal behind a
## horseshoe of sandbags, set down where he stands facing the way he looks.
##
## Unlike the sentry it does nothing on its own. A man of its side gets on it
## (U), lays it with the mouse and fires it, and gets off it again (U or
## SPACE): see `Walker._tick_post`. It traverses `POST_ARC` either side of the
## way it was set down, has a belt of `POST_BELT`, and a barrel that gets too
## hot to fire if it is held down for long.
##
## One of the men can have the use of it instead (`Soldier.man_post`): the one who sent for it.
##
## A sentry in every other way: it is shot at and takes hits as one, its kills
## go in the feed as its own, and every other machine draws it turning and
## firing as this one does (`NetSentries`). The sandbags are solid: rounds
## stop in them and men walk round them.

const POST_ARC := deg_to_rad(70.0)
const PITCH_MIN := -0.32
const PITCH_MAX := 0.45
const POST_BELT := 400
const POST_HEALTH := 320.0
## About 550 rounds a minute.
const POST_CYCLE := 0.11
const POST_SPREAD := 0.0035
## What a round does to the barrel, and how fast it cools once the trigger
## has been off it for `REST`: at 1 (about thirty-five rounds held down) it is
## too hot to fire, until it is back down to `COOLED`.
const HEAT_SHOT := 0.029
const COOL := 0.30
const REST := 0.35
const COOLED := 0.35
## How high the gun's pivot stands, how far behind it the gunner stands, and
## how close he has to be to get on.
const PIVOT_Y := 1.18
const SEAT := 0.85
const REACH := 1.8
## The sandbag horseshoe: its radius about the pivot, and how high it is.
const BAG_R := 1.05
const BAG_H := 0.68
## The line of the sights over the gun's pivot, and how far behind it the
## gunner's eye comes down to when he is on them.
const SIGHT_Y := 0.215
const SIGHT_EYE := 0.42
const IronSights := preload("res://scripts/infantry/guns/iron_sights.gd")

## Who is on it, if anybody: the player, or one of the men.
var gunner: Walker = null
var man: Soldier = null:
	get:
		return man if is_instance_valid(man) else null
## How fast one of them brings it round.
const SWING := 1.9
var heat := 0.0
var overheated := false
var _since_shot := 9.0
## The action, from a round going off (1) to the next one home (0): the barrel
## back in its jacket and out again, the belt drawn one round further in.
var _action := 0.0
var _barrel: Node3D = null
var _belt: Array[MultiMesh] = []
const ACTION := 0.075
const BARREL_BACK := 0.028
## The belt in sight, out of the can and over into the feed way, and how far
## apart the rounds are in it.
const BELT_PATH: Array[Vector2] = [Vector2(-0.150, 0.040), Vector2(-0.149, 0.085), Vector2(-0.126, 0.106),
	Vector2(-0.062, 0.104)]
const BELT_STEP := 0.021
const BELT_SEEN := 7
var _boxes: Array = []
var _box_gen := -1

static var _hmg: Dictionary = {}

func _init() -> void:
	belt = POST_BELT
	rounds = POST_BELT
	health = POST_HEALTH

func gun_spec() -> Dictionary:
	if _hmg.is_empty():
		# the .50's round, report and reach, on a belt
		_hmg = Firearm.spec("fifty").duplicate()
		_hmg["name"] = "M2 .50 CAL"
		_hmg["auto"] = true
		# a flash hider on this one, not the rifle's brake
		_hmg["brake"] = false
		_hmg["cd"] = POST_CYCLE
		_hmg["dmg"] = 80.0
		_hmg["mag"] = POST_BELT
	return _hmg

func cycle() -> float:
	return POST_CYCLE

func what() -> String:
	return "heavy machine gun"

func hit_radius() -> float:
	return 0.6

func middle() -> Vector3:
	return global_position + Vector3(0.0, PIVOT_Y + 0.08, 0.0)

## The nearest one of side `side` within reach of `at` that is free to get on.
static func near(at: Vector3, side: int) -> GunPost:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var best: GunPost = null
	var best_d := REACH
	for n in tree.get_nodes_in_group("sentries"):
		var gp := n as GunPost
		if gp == null or gp.ghost or not gp.alive or gp.team != side or gp.rounds <= 0 \
				or is_instance_valid(gp.gunner) or gp.man != null or gp.is_queued_for_deletion():
			continue
		var d: float = Vector2(at.x - gp.global_position.x, at.z - gp.global_position.z).length()
		if d < best_d:
			best = gp
			best_d = d
	return best

## `y` held to its traverse.
func clamp_yaw(y: float) -> float:
	return facing + clampf(wrapf(y - facing, -PI, PI), -POST_ARC, POST_ARC)

## Where the gunner stands with the gun laid on `y`: behind the grips, swung
## round with it.
func seat(y: float) -> Vector3:
	return global_position + Vector3(sin(y), 0.0, cos(y)) * SEAT

func _ready() -> void:
	add_to_group("sentries")
	_yaw = facing
	if _made.is_empty():
		_make()
	add_child(MeshKit.mi(_made["bags"], "Sandbags"))
	add_child(MeshKit.mi(_made["stand"], "Pedestal"))
	# the cradle, which turns
	_head = Node3D.new()
	_head.position = Vector3(0, PIVOT_Y, 0)
	add_child(_head)
	_head.add_child(MeshKit.mi(_made["cradle"], "Cradle"))
	# the gun, which elevates
	_gun = Node3D.new()
	_gun.position = Vector3(0, 0.05, 0)
	_head.add_child(_gun)
	_gun.add_child(MeshKit.mi(_made["gun"], "Gun"))
	# the barrel, which goes back with every round
	_barrel = MeshKit.mi(_made["barrel"], "Barrel")
	_gun.add_child(_barrel)
	_gun.add_child(MeshKit.mi(_made["can"], "AmmoCan"))
	# The belt: the same .50 the gun fires and the sniper's magazine holds, each
	# in its link, and no more of them than are left. It was a brass block.
	for mesh: Mesh in [GunModel.cartridge("fifty"), _made["link"]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = BELT_SEEN
		_belt.append(mm)
	# (laid before it is hung on the gun: see `MeshKit.own_batch`)
	_draw_action()
	for mm in _belt:
		var bi := MultiMeshInstance3D.new()
		bi.multimesh = mm
		bi.name = "Belt"
		_gun.add_child(bi)
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, 0.05, -1.42)
	_gun.add_child(_muzzle)
	_apply()
	_solid.call_deferred()

## What it is made of, by name, put together for the first there is and shared
## by every one after: it was a dozen milliseconds' work each time one was set
## down.
static var _made := {}

static func _make() -> void:
	var dark := MeshKit.mat(Color(0.15, 0.16, 0.15), 0.55, 0.45)
	var olive := MeshKit.mat(Color(0.29, 0.31, 0.22), 0.85, 0.1)
	var sand := MeshKit.mat(Color(0.55, 0.49, 0.36), 0.97, 0.0)
	# the sandbags, three courses round the front, each course staggered
	var bags := MeshKit.begin()
	for row in 3:
		var n: int = 7 - row % 2
		for k in n:
			var a: float = lerpf(-POST_ARC - 0.15, POST_ARC + 0.15,
				(float(k) + (0.5 if row % 2 == 1 else 0.0)) / 6.0)
			var at := Vector3(-sin(a) * BAG_R, 0.12 + float(row) * 0.22, -cos(a) * BAG_R)
			_bag(bags, at, a, 0.50, 0.21, 0.32)
	_made["bags"] = MeshKit.finish(bags, sand)
	# the pedestal: three feet out, a post up to the pintle
	var stand := MeshKit.begin()
	MeshKit.box(stand, Vector3(0.08, PIVOT_Y - 0.08, 0.08), Vector3(0, (PIVOT_Y - 0.08) * 0.5, 0))
	for k in 3:
		var fa: float = TAU * float(k) / 3.0 + PI / 3.0
		var foot := Vector3(sin(fa), 0.0, cos(fa)) * 0.5
		MeshKit.box(stand, Vector3(0.06, 0.06, 0.06), foot + Vector3(0, 0.03, 0))
		for s in 4:
			var t: float = (float(s) + 0.5) / 4.0
			MeshKit.box(stand, Vector3(0.05, 0.13, 0.05), foot.lerp(Vector3(0, 0.55, 0), t))
	_made["stand"] = MeshKit.finish(stand, dark)
	var cradle := MeshKit.begin()
	MeshKit.box(cradle, Vector3(0.10, 0.10, 0.20), Vector3(0, -0.02, 0))
	_made["cradle"] = MeshKit.finish(cradle, dark)
	var g := MeshKit.begin()
	MeshKit.box(g, Vector3(0.15, 0.16, 0.62), Vector3(0, 0.05, 0.05))        # receiver
	MeshKit.box(g, Vector3(0.16, 0.03, 0.30), Vector3(0, 0.145, 0.0))        # feed cover
	MeshKit.box(g, Vector3(0.16, 0.13, 0.04), Vector3(0, 0.05, 0.38))        # back plate
	for sx in [-0.065, 0.065]:
		MeshKit.box(g, Vector3(0.035, 0.12, 0.035), Vector3(sx, 0.04, 0.43))  # spade grips
	MeshKit.cone(g, 0.045, 0.045, -0.26, -0.50, Vector3(0, 0.05, 0), 10)   # barrel support
	# The M2's own sights: a blade between two ears on the front of the
	# receiver, and a leaf stood up on the back of it with a peep in it. They
	# were two blocks, one higher than the other, and nothing to look along.
	MeshKit.box(g, Vector3(0.034, 0.05, 0.05), Vector3(0, 0.115, -0.28))
	MeshKit.box(g, Vector3(0.0035, SIGHT_Y - 0.14, 0.014), Vector3(0, 0.14 + (SIGHT_Y - 0.14) * 0.5, -0.28))
	for sx in [-0.017, 0.017]:
		MeshKit.box(g, Vector3(0.003, 0.10, 0.034), Vector3(sx, 0.185, -0.28))
	MeshKit.box(g, Vector3(0.064, 0.024, 0.06), Vector3(0, 0.142, 0.235))
	for sx in [-0.026, 0.026]:
		MeshKit.box(g, Vector3(0.006, 0.115, 0.006), Vector3(sx, 0.205, 0.235))
	MeshKit.box(g, Vector3(0.058, 0.006, 0.006), Vector3(0, 0.262, 0.235))
	for sx in [-0.0185, 0.0185]:
		MeshKit.box(g, Vector3(0.011, 0.010, 0.006), Vector3(sx, SIGHT_Y, 0.235))
	IronSights._ring(g, SIGHT_Y, 0.235, 0.0095, 0.0135, 0.006)
	_made["gun"] = MeshKit.finish(g, dark)
	var bl := MeshKit.begin()
	MeshKit.cone(bl, 0.022, 0.022, -0.46, -1.30, Vector3(0, 0.05, 0), 8)
	MeshKit.cone(bl, 0.032, 0.028, -1.30, -1.40, Vector3(0, 0.05, 0), 8)    # flash hider
	_made["barrel"] = MeshKit.finish(bl, dark)
	var can := MeshKit.begin()
	MeshKit.box(can, Vector3(0.11, 0.18, 0.28), Vector3(-0.15, -0.03, 0.02))
	_made["can"] = MeshKit.finish(can, olive)
	var link := MeshKit.begin()
	var lr: float = Firearm.case_size("fifty").x * 0.54
	MeshKit.cone(link, lr, lr, -0.030, -0.052, Vector3.ZERO, 8)
	MeshKit.box(link, Vector3(BELT_STEP, 0.003, 0.016), Vector3(0, lr, -0.041))
	_made["link"] = MeshKit.finish(link, dark)

## The gun has fired: the action starts round, and the case drops out of the
## bottom of the receiver.
func _cycled() -> void:
	_action = 1.0
	_draw_action()
	if not is_inside_tree() or not is_instance_valid(_gun):
		return
	var at: Vector3 = _gun.global_transform * Vector3(0.0, -0.06, -0.14)
	if not Effects.seen(at, 0.05):
		return
	var b: Basis = _gun.global_transform.basis.orthonormalized()
	Effects.casing(get_tree().current_scene, at,
		b * Vector3(randf_range(-0.35, 0.35), randf_range(-1.8, -1.1), randf_range(-0.9, -0.2)),
		b * Basis(Vector3.RIGHT, randf_range(-0.4, 0.4)), Firearm.case_size("fifty"), Color(0.80, 0.62, 0.30))

func _draw_action() -> void:
	if is_instance_valid(_barrel):
		_barrel.position.z = BARREL_BACK * _action
	# what is left on it: on a picture of somebody else's, by the shots seen
	var left: int = belt - net_shots if ghost else rounds
	for mm in _belt:
		mm.visible_instance_count = clampi(left, 0, BELT_SEEN)
		for i in mm.visible_instance_count:
			# the first is the one at the feed way; each comes up a place
			var at: Vector3 = _on_belt((float(i) + _action) * BELT_STEP)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, at.z), Vector3(at.x, at.y, 0.075)))

## The belt's line `s` back from the feed way: x and y, and the way it leans.
static func _on_belt(s: float) -> Vector3:
	for i in range(BELT_PATH.size() - 1, 0, -1):
		var a: Vector2 = BELT_PATH[i]
		var b: Vector2 = BELT_PATH[i - 1]
		var l: float = a.distance_to(b)
		if s <= l or i == 1:
			var p: Vector2 = a + (b - a) / l * s
			return Vector3(p.x, p.y, (a - b).angle())
		s -= l
	return Vector3.ZERO

## One sandbag, `l` long round the arc, `h` high and `d` deep, its ends
## rounded off.
static func _bag(st: SurfaceTool, at: Vector3, a: float, l: float, h: float, d: float) -> void:
	var u := Vector3(cos(a), 0.0, -sin(a))
	var ext := Vector3(-sin(a), 0.0, -cos(a))
	var c: float = h * 0.35
	var hl: float = l * 0.5
	var hh: float = h * 0.5
	var poly := PackedVector2Array([Vector2(-hl + c, -hh), Vector2(hl - c, -hh), Vector2(hl, -hh + c),
		Vector2(hl, hh - c), Vector2(hl - c, hh), Vector2(-hl + c, hh), Vector2(-hl, hh - c),
		Vector2(-hl, -hh + c)])
	var th := PackedFloat32Array()
	for i in poly.size():
		th.append(d * 0.5)
	MeshKit.prism(st, poly, u, Vector3.UP, ext, th, at)

## The horseshoe in the obstacle field: three boxes along it, so a round
## stops in it and a man goes round it. Done once it stands where it was put.
func _solid() -> void:
	if not is_inside_tree():
		return
	_box_gen = Obstacles.generation
	for a in [-POST_ARC * 0.8, 0.0, POST_ARC * 0.8]:
		var t: float = facing + float(a)
		var mid: Vector3 = global_position + Vector3(-sin(t), 0.0, -cos(t)) * BAG_R
		_boxes.append(Obstacles.add_box(mid, 0.55, BAG_H, 0.16, t))

func _exit_tree() -> void:
	if _box_gen == Obstacles.generation:
		for id in _boxes:
			Obstacles.remove(int(id))
	_boxes.clear()
	_all_off()

func _destroyed(by: Node) -> void:
	super(by)
	_all_off()

func _all_off() -> void:
	if is_instance_valid(gunner):
		gunner.leave_post()
	if man != null:
		man.leave_post()

func _physics_process(delta: float) -> void:
	if _action > 0.0:
		_action = maxf(_action - delta / ACTION, 0.0)
		_draw_action()
	if ghost or not alive:
		super(delta)
		return
	_cd = maxf(_cd - delta, 0.0)
	_since_shot += delta
	if _since_shot > REST:
		heat = maxf(heat - COOL * delta, 0.0)
	if overheated and heat <= COOLED:
		overheated = false
	if is_instance_valid(gunner) and (not gunner.is_alive() or gunner.post != self):
		gunner = null
	if gunner == null and man == null:
		# left alone it sags a little on its cradle where it was last laid
		_pitch = move_toward(_pitch, -0.06, delta * 0.5)
		_apply()

## Laid the way he is looking, and climbing with him when it kicks, so the
## sights stay on the line of his eye.
func lay(w: Walker) -> void:
	_yaw = clamp_yaw(w.yaw)
	_pitch = clampf(w.pitch + w._recoil, PITCH_MIN, PITCH_MAX + 0.1)
	_apply()

## Where his eye is when he is down on the sights: behind the peep, looking
## along it at the blade.
func sight_view() -> Transform3D:
	var xf: Transform3D = _gun.global_transform.orthonormalized()
	return xf * Transform3D(Basis.IDENTITY, Vector3(0.0, SIGHT_Y, SIGHT_EYE))

## Drawn where it is each tick while somebody has his eye to it, as his view
## is: smoothed from tick to tick, it lagged the eye and the sights swam.
func steady(on: bool) -> void:
	if is_instance_valid(_head):
		_head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if on \
			else Node.PHYSICS_INTERPOLATION_MODE_INHERIT

## Laid and fired by the man on it, every tick he is (`Walker._tick_post`).
## The round goes from the muzzle to where he is looking, so it lands under
## the crosshair whatever the gap between his eye and the bore.
func work(w: Walker, trigger: bool) -> void:
	lay(w)
	if not trigger or not ready_to_fire():
		return
	var from: Vector3 = _muzzle.global_position
	var dir: Vector3 = -_gun.global_transform.basis.z
	if is_instance_valid(w.cam):
		var eye: Vector3 = w.cam.global_position
		var look: Vector3 = -w.cam.global_transform.basis.z
		var d: float = Firearm.sight_range(eye, look, 900.0)
		if d > 4.0:
			dir = (eye + look * d - from).normalized()
	_one_round(w, dir, 1.0)
	w.post_kick()
	if overheated:
		Sim.report("the barrel's too hot — let it cool", Sim.Ev.BAD)
	if rounds <= 0:
		Sim.report("the gun's belt is spent", Sim.Ev.INFO)
		alive = false
		w.leave_post()

func ready_to_fire() -> bool:
	return alive and _cd <= 0.0 and rounds > 0 and not overheated and is_instance_valid(_muzzle)

func _one_round(by: Node, dir: Vector3, dmg_scale: float) -> void:
	var was: String = KillFeed.cause
	KillFeed.cause = "hmg"
	Firearm.fire(get_tree().current_scene, by, team, gun_spec(), _muzzle.global_position, dir,
		POST_SPREAD * (1.0 + heat * 2.5), dmg_scale, false, Vector3.ZERO, _muzzle)
	KillFeed.cause = was
	rounds -= 1
	_cycled()
	_cd = POST_CYCLE
	heat += HEAT_SHOT
	_since_shot = 0.0
	if heat >= 1.0:
		heat = 1.0
		overheated = true

## The way from its pivot to `at`, as its bearing and how high.
func _way_to(at: Vector3) -> Vector2:
	var to: Vector3 = at - (global_position + Vector3(0.0, PIVOT_Y + 0.05, 0.0))
	return Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

## Does it turn far enough to be laid on `at`?
func bears(at: Vector3) -> bool:
	var way: Vector2 = _way_to(at)
	return absf(wrapf(way.x - facing, -PI, PI)) < POST_ARC and way.y > PITCH_MIN and way.y < PITCH_MAX

## One of the men brings it round towards `at`: how far off it he still is.
func swing(at: Vector3, delta: float) -> float:
	var way: Vector2 = _way_to(at)
	# (round by the front: it does not go past the ends of its traverse)
	var now: float = wrapf(_yaw - facing, -PI, PI)
	var want: float = clampf(wrapf(way.x - facing, -PI, PI), -POST_ARC, POST_ARC)
	_yaw = facing + move_toward(now, want, SWING * delta)
	_pitch = move_toward(_pitch, clampf(way.y, PITCH_MIN, PITCH_MAX), SWING * 0.6 * delta)
	_apply()
	return Vector2(wrapf(way.x - _yaw, -PI, PI), way.y - _pitch).length()

## And lets go a round, out by `err`.
func shoot(who: Soldier, err: float, dmg_scale: float) -> void:
	var b := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	_one_round(who, (b * Vector3(randfn(0.0, err), randfn(0.0, err), -1.0)).normalized(), dmg_scale)
	if rounds <= 0:
		alive = false
		who.leave_post()
