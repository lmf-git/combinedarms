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

## Who is on it, if anybody.
var gunner: Walker = null
var heat := 0.0
var overheated := false
var _since_shot := 9.0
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
				or is_instance_valid(gp.gunner) or gp.is_queued_for_deletion():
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
	var dark := MeshKit.mat(Color(0.15, 0.16, 0.15), 0.55, 0.45)
	var olive := MeshKit.mat(Color(0.29, 0.31, 0.22), 0.85, 0.1)
	var sand := MeshKit.mat(Color(0.55, 0.49, 0.36), 0.97, 0.0)
	var brass := MeshKit.mat(Color(0.72, 0.56, 0.25), 0.4, 0.8)
	# the sandbags, three courses round the front, each course staggered
	var bags := MeshKit.begin()
	for row in 3:
		var n: int = 7 - row % 2
		for k in n:
			var a: float = lerpf(-POST_ARC - 0.15, POST_ARC + 0.15,
				(float(k) + (0.5 if row % 2 == 1 else 0.0)) / 6.0)
			var at := Vector3(-sin(a) * BAG_R, 0.12 + float(row) * 0.22, -cos(a) * BAG_R)
			_bag(bags, at, a, 0.50, 0.21, 0.32)
	add_child(MeshKit.mi(MeshKit.finish(bags, sand), "Sandbags"))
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
	add_child(MeshKit.mi(MeshKit.finish(stand, dark), "Pedestal"))
	# the cradle, which turns
	_head = Node3D.new()
	_head.position = Vector3(0, PIVOT_Y, 0)
	add_child(_head)
	var cradle := MeshKit.begin()
	MeshKit.box(cradle, Vector3(0.10, 0.10, 0.20), Vector3(0, -0.02, 0))
	_head.add_child(MeshKit.mi(MeshKit.finish(cradle, dark), "Cradle"))
	# the gun, which elevates
	_gun = Node3D.new()
	_gun.position = Vector3(0, 0.05, 0)
	_head.add_child(_gun)
	var g := MeshKit.begin()
	MeshKit.box(g, Vector3(0.15, 0.16, 0.62), Vector3(0, 0.05, 0.05))        # receiver
	MeshKit.box(g, Vector3(0.16, 0.03, 0.30), Vector3(0, 0.145, 0.0))        # feed cover
	MeshKit.box(g, Vector3(0.16, 0.13, 0.04), Vector3(0, 0.05, 0.38))        # back plate
	for sx in [-0.065, 0.065]:
		MeshKit.box(g, Vector3(0.035, 0.12, 0.035), Vector3(sx, 0.04, 0.43))  # spade grips
	MeshKit.cone(g, 0.045, 0.045, -0.26, -0.50, Vector3(0, 0.05, 0), 10)   # barrel support
	MeshKit.cone(g, 0.022, 0.022, -0.50, -1.30, Vector3(0, 0.05, 0), 8)    # barrel
	MeshKit.cone(g, 0.032, 0.028, -1.30, -1.40, Vector3(0, 0.05, 0), 8)    # flash hider
	MeshKit.box(g, Vector3(0.012, 0.06, 0.012), Vector3(0, 0.11, -0.30))     # front sight
	MeshKit.box(g, Vector3(0.05, 0.05, 0.012), Vector3(0, 0.18, 0.22))      # rear leaf
	_gun.add_child(MeshKit.mi(MeshKit.finish(g, dark), "Gun"))
	var can := MeshKit.begin()
	MeshKit.box(can, Vector3(0.11, 0.18, 0.28), Vector3(-0.15, -0.03, 0.02))
	_gun.add_child(MeshKit.mi(MeshKit.finish(can, olive), "AmmoCan"))
	var belt_m := MeshKit.begin()
	MeshKit.box(belt_m, Vector3(0.07, 0.025, 0.09), Vector3(-0.085, 0.085, 0.0))
	_gun.add_child(MeshKit.mi(MeshKit.finish(belt_m, brass), "Belt"))
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, 0.05, -1.42)
	_gun.add_child(_muzzle)
	_apply()
	_solid.call_deferred()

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
	if is_instance_valid(gunner):
		gunner.leave_post()

func _destroyed(by: Node) -> void:
	super(by)
	if is_instance_valid(gunner):
		gunner.leave_post()

func _physics_process(delta: float) -> void:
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
	if gunner == null:
		# left alone it sags a little on its cradle where it was last laid
		_pitch = move_toward(_pitch, -0.06, delta * 0.5)
		_apply()

## Laid and fired by the man on it, every tick he is (`Walker._tick_post`).
## The round goes from the muzzle to where he is looking, so it lands under
## the crosshair whatever the gap between his eye and the bore.
func work(w: Walker, trigger: bool) -> void:
	_yaw = clamp_yaw(w.yaw)
	_pitch = clampf(w.pitch, PITCH_MIN, PITCH_MAX)
	_apply()
	if not trigger or _cd > 0.0 or rounds <= 0 or overheated or not is_instance_valid(_muzzle):
		return
	var world := get_tree().current_scene
	var from: Vector3 = _muzzle.global_position
	var dir: Vector3 = -_gun.global_transform.basis.z
	if is_instance_valid(w.cam):
		var eye: Vector3 = w.cam.global_position
		var look: Vector3 = -w.cam.global_transform.basis.z
		var d: float = Firearm.sight_range(eye, look, 900.0)
		if d > 4.0:
			dir = (eye + look * d - from).normalized()
	var was: String = KillFeed.cause
	KillFeed.cause = "hmg"
	Firearm.fire(world, w, team, gun_spec(), from, dir, POST_SPREAD * (1.0 + heat * 2.5))
	KillFeed.cause = was
	rounds -= 1
	_cd = POST_CYCLE
	heat += HEAT_SHOT
	_since_shot = 0.0
	w.post_kick()
	if heat >= 1.0:
		heat = 1.0
		overheated = true
		Sim.report("the barrel's too hot — let it cool", Sim.Ev.BAD)
	if rounds <= 0:
		Sim.report("the gun's belt is spent", Sim.Ev.INFO)
		alive = false
		w.leave_post()
