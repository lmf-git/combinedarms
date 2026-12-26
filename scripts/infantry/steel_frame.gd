class_name SteelFrame
extends Node3D
## Something built of steel bars, which comes down as the one thing it is: it folds where it
## has been hit, what is over that goes round with it, and it lies across the street or over
## a roof the way it fell, bent and all of a piece.
##
## The bars are the extension's (`Steelwork`, `native/src/truss.rs`): where every joint of
## them is, how much each can bear, which have torn. What is here is what the game has to do
## with them. It says what goes off near by (`blast`) and what is coming down on it (`under`),
## steps it for as long as it is on the move, which for as long as it stands is never, and
## sees to what that does in the street: what stops whoever walks there, what is crushed and
## who is under it, the dust and the noise.
##
## Every machine in a match works its own out, from the same blows in the same places, and
## nothing in it is left to chance.
##
## What it is that is built is for whoever extends this: `TowerCrane`.

## Every one there is.
static var all: Array[SteelFrame] = []

## The extension's.
var work: RefCounted = null
## It is on the move.
var awake := false
## It has moved, and is not standing as it was built.
var fallen := false
## Whoever set it going, for whoever it falls on.
var by: Node = null:
	get:
		return by if is_instance_valid(by) else null
## How far anything of it is from its foot.
var reach := 60.0

var _far: MultiMeshInstance3D = null
var _fine: MultiMeshInstance3D = null
var _ticks := 0
var _secs := 0.0
## The boxes it lies in the street as, while it lies there.
var _lies := PackedInt32Array()
## Whom it has struck, and when, by the clock below.
var _struck := {}
## The tanks that are going through it as it lies there.
var _drivers: Array = []
var _noise_t := -1.0
var _dust_t := -1.0
var _groan_t := -9.0
var _bites := 0
var _clouds := 0

## Too thin to be made out from further than this: what it is laced with, its rails and rungs.
const FINE_TO := 700.0
## A joint or a bar going slower than this hurts nobody.
const HURTS := 6.0
## How far a bay of it has to have gone for it to lie in the street as a thing of its own.
const LIES := 0.8
## A tank slower than this does not shift it, and one from faster than that goes through what
## of it was standing.
const PUSHED := 1.0
const RAMMED := 6.0
## The walls and roofs it breaks as it comes down: the most, and how hard it has to hit them.
const BITES := 6
const BITES_AT := 9.0
## And how many clouds of dust it throws up.
const CLOUDS := 12

func _init() -> void:
	name = "Steel"
	work = ClassDB.instantiate(&"Steelwork")

func _enter_tree() -> void:
	all.append(self)

func _exit_tree() -> void:
	all.erase(self)
	for id in _own_boxes():
		Obstacles.remove(id)

## Everything of it that is in the field.
func _own_boxes() -> PackedInt32Array:
	return _lies

# ------------------------------------------------------------------ built
## What it is painted with: each box of it has its own colour.
static func look() -> StandardMaterial3D:
	return MeshKit.once(&"steel", func() -> Resource:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.58
		m.metallic = 0.25
		return m)

## Its two batches, once `work` knows all there is to draw, and it standing in them.
func _draw_first() -> void:
	var n: PackedInt32Array = work.drawn()
	_far = _batch(n[0], "Steel")
	_fine = _batch(n[1], "Lacing")
	_fine.visibility_range_end = FINE_TO
	work.draw(_far.multimesh.get_rid(), _fine.multimesh.get_rid(), 1.0)
	set_process(false)
	set_physics_process(false)

func _batch(n: int, nm: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Effects.unit_box()
	mm.instance_count = n
	# (it is written whole for as long as it moves: nobody is to go through it each time to
	# see how far it reaches)
	mm.custom_aabb = AABB(Vector3(-reach, -reach * 0.5, -reach), Vector3(reach, reach, reach) * 2.0)
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = look()
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	return mi

# ------------------------------------------------------------- done to it
## Something has gone off at `at`, and reaches `r`.
static func blast(at: Vector3, r: float) -> void:
	for f in all:
		if is_instance_valid(f) and f.global_position.distance_squared_to(at) < (f.reach + r) * (f.reach + r):
			f.hit(at, r)

## To a quarter of a metre, so that a round that went off a hand's breadth from where it did
## on another machine cuts the same bars on both.
func hit(at: Vector3, r: float) -> bool:
	var p: Vector3 = (at - global_position).snappedf(0.25) + global_position
	if work.burst(p, r, r * 0.35, clampf(r * 0.8, 1.0, 14.0)) < 0:
		return false
	_set_going(Effects.credit)
	return true

func _set_going(who: Node) -> void:
	if who != null:
		by = who
	if awake:
		return
	awake = true
	_bites = 0
	_clouds = 0
	# what lies in the street is on the move again
	for id in _lies:
		Obstacles.remove(id)
	_lies = PackedInt32Array()
	work.but_for(_own_boxes())
	set_process(true)
	set_physics_process(true)

## The lengths of a tower going over, each of them where it is this tick: `TowerFall`.
static func under(t: TowerFall, delta: float) -> void:
	for f in all:
		if not is_instance_valid(f):
			continue
		var most: float = t.how_tall() + f.reach + 10.0
		if f.global_position.distance_squared_to(t.stood_at()) > most * most:
			continue
		for l in t.lens:
			if l.gone or not is_instance_valid(l.node):
				continue
			var box: AABB = t.box_of(l)
			if f.work.coming(l.get_instance_id(), l.node.global_transform, box.get_center(), box.size * 0.5, delta):
				f._set_going(t.brought_by())

## A tank has run into box `id` at `vel`. If that is one of these, and it was fast enough,
## it goes through it: whether it does.
static func rammed(id: int, vel: Vector3, who: Node) -> bool:
	if vel.length_squared() < RAMMED * RAMMED:
		return false
	for f in all:
		if is_instance_valid(f) and f._run_into(id, vel, who):
			return true
	return false

func _run_into(_id: int, _vel: Vector3, _who: Node) -> bool:
	return false

## A tank going through the wreck of it takes what it meets along.
func _driven_over(delta: float) -> void:
	if _ticks % 6 == 0:
		_drivers.clear()
		var about: AABB = (work.bounds() as AABB).grow(5.0)
		for n: Variant in get_tree().get_nodes_in_group("vehicles"):
			if n is Tank and not (n as Tank).is_civil() and about.has_point((n as Tank).global_position):
				_drivers.append(n)
	for n: Variant in _drivers:
		if not is_instance_valid(n) or (n as Tank).linear_velocity.length_squared() < PUSHED * PUSHED:
			continue
		var t: Tank = n
		if work.coming(t.get_instance_id(), t.global_transform, Vector3(0, 0.75, 0), Vector3(t.hull_radius(), 1.0, t.hull_radius() * 1.9), delta):
			_set_going(t)

## The ground has gone from under it, or it has been let go of: it is looked at again.
func disturbed() -> void:
	work.wake()
	_set_going(Effects.credit)

# --------------------------------------------------------------- as it goes
func _physics_process(delta: float) -> void:
	_ticks += 1
	_secs += delta
	if fallen:
		_driven_over(delta)
	if not awake:
		# lying on something: is that still there?
		if _ticks % 60 == 0 and not work.is_held():
			disturbed()
		return
	var _pf := Sim.prof_at()
	var on: bool = work.step(delta)
	var told: Array = work.blows()
	if not (told[1] as PackedFloat32Array).is_empty():
		_comes_down(told)
	if _ticks % 3 == 0:
		_strike()
	if _ticks % 6 == 0 or not on:
		_moved(work.moved())
	if not on:
		_come_to_rest()
	Sim.prof_end(&"town.steel", _pf)

func _process(_delta: float) -> void:
	work.draw(_far.multimesh.get_rid(), _fine.multimesh.get_rid(), Engine.get_physics_interpolation_fraction())
	if not awake:
		set_process(false)

## How far each bay of it has gone from where it was put: what still stands of it is in the
## field as that, and no more.
func _moved(_far_gone: PackedFloat32Array) -> void:
	pass

func _come_to_rest() -> void:
	awake = false
	by = null
	_struck.clear()
	var at: PackedFloat32Array = work.lying(LIES)
	for k in range(0, at.size(), 8):
		var id: int = Obstacles.add_box(Vector3(at[k + 1], at[k + 2], at[k + 3]), at[k + 4], at[k + 5], at[k + 6], at[k + 7])
		# (a man does not go through it, nor a car, and a tank does; a round goes between
		# the bars)
		Obstacles.set_open(id)
		Obstacles.set_light(id)
		_lies.append(id)
	fallen = fallen or not _lies.is_empty()
	work.but_for(_own_boxes())
	set_physics_process(fallen)

# ------------------------------------------------------------ what that does
## What of it has come down on something this tick, the hardest first: [where, and which way
## that sent it back, two for each; how fast; on which box, -1 for the ground].
func _comes_down(told: Array) -> void:
	var world := get_tree().current_scene
	var at: PackedVector3Array = told[0]
	var fast: PackedFloat32Array = told[1]
	var on: PackedInt32Array = told[2]
	for i in fast.size():
		var p: Vector3 = at[i * 2]
		var out: Vector3 = at[i * 2 + 1]
		var hard: float = fast[i]
		if on[i] >= 0 and hard > BITES_AT and _bites < BITES and not TownSet._unopened(on[i]):
			# through the roof, or into the wall, a little way (not of one that nobody has
			# been near: taking that apart is thirty milliseconds)
			_bites += 1
			TownSet.facade_blast(p - out * 0.3, 1.3)
		if out.y > 0.5:
			TownSet.crush(p, 0.9, -out * hard * 0.3)
			if i < 3 and Scenery.current != null and is_instance_valid(Scenery.current):
				Scenery.current.knock(p, 0.9, -out * hard * 0.3)
		if hard > 6.0 and _clouds < CLOUDS and _secs - _dust_t > 0.09:
			_dust_t = _secs
			_clouds += 1
			_cloud(world, p, out, hard)
	var most: float = fast[0]
	if _secs - _noise_t > 0.11:
		_noise_t = _secs
		var loud: float = clampf(-16.0 + most * 1.1, -14.0, 5.0)
		Sfx.play_at(world, "steel_crash", at[0], loud, clampf(1.25 - most * 0.03, 0.6, 1.2), 1500.0)
		if most > 9.0:
			Sfx.play_at(world, "thump", at[0], loud, 0.55, 1500.0)
	if most > 8.0:
		_shake(at[0], most)

## Dust off the street where some of it has landed, and what it strikes from that.
func _cloud(world: Node, at: Vector3, out: Vector3, hard: float) -> void:
	if Effects.seen(at, 5.0):
		CollapseDust.burst(world, Transform3D(Basis(), at - Vector3(0, 0.2, 0)), Vector2(1.4, 1.4), 0.0, 0.8, clampf(hard * 0.014, 0.0, 0.4))
	if Effects.seen(at, 0.6):
		var bits: Puffs = Effects.ember_particles(Color(1.0, 0.74, 0.36), 0.05, 16)
		bits.lifetime = 0.55
		bits.direction = out
		bits.spread = 80.0
		bits.speed = Vector2(2.0, clampf(hard * 0.8, 5.0, 14.0))
		bits.one_shot = true
		bits.explosiveness = 0.9
		Effects._one_shot(world, bits, 0.4)
		bits.global_position = at + out * 0.1
		bits.emitting = true

## The ground jumps under whoever stands near.
func _shake(at: Vector3, hard: float) -> void:
	var man: Variant = get_tree().current_scene.get("walker")
	if is_instance_valid(man) and man is Walker:
		var near: float = 1.0 - (man as Walker).global_position.distance_to(at) / 70.0
		(man as Walker).shaken(clampf(hard * 0.012, 0.0, 0.25) * maxf(near, 0.0))

## It groans as it bends.
func _groan(at: Vector3) -> void:
	if _secs - _groan_t < 1.6:
		return
	_groan_t = _secs
	Sfx.play_at(get_tree().current_scene, "steel_groan", at, 2.0, 0.8 + 0.3 * fposmod(float(_ticks) * 0.37, 1.0), 1200.0)

## Whoever is where it is going.
func _strike() -> void:
	if work.fastest() < HURTS:
		return
	var about: AABB = (work.bounds() as AABB).grow(2.5)
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "explosion"
	for n: Variant in Effects.on_foot(get_tree()) + get_tree().get_nodes_in_group("vehicles"):
		if not is_instance_valid(n) or not (n is Node3D) or not (n as Node).has_method("take_hit"):
			continue
		if (n as Node).has_method("is_alive") and not n.is_alive():
			continue
		var p: Vector3 = (n as Node3D).global_position
		if not about.has_point(p) or _secs - float(_struck.get((n as Node).get_instance_id(), -9.0)) < 0.8:
			continue
		var t := n as Tank
		var going: Variant = t.linear_velocity if t != null else (n as Node).get("vel")
		var r: float = t.hull_radius() + 0.3 if t != null else 0.6
		var hard: float = work.met(p + Vector3(0, 0.5, 0), p + Vector3(0, 1.6, 0), r, going if going is Vector3 else Vector3.ZERO)
		if hard < HURTS:
			continue
		_struck[(n as Node).get_instance_id()] = _secs
		if t == null:
			n.take_hit(1000.0, by)
		else:
			# a car is flattened, and thirty tonnes of armour is knocked about
			t.take_hit(1.0e5 if t.is_civil() and hard > 9.0 else hard * 9.0, by)
	KillFeed.cause = was_cause
