class_name Gathering
extends RefCounted
## Cutting wood and breaking stone, with the knife's swing (`WalkerArms`) when
## there is nobody to put it into: a tree in front of him takes a blow, and
## after enough of them comes down, a felled of it on the ground and wood in his
## pouch; a crag or a lump of rock or rubble takes a blow and gives up stone,
## now and then ore.
##
## Every blow is a blow on every machine (`DamageSync`, "t" and "c"): the tree
## is felled and the rock worn down for everybody, the same way, and what it
## yields is counted where the blow was struck.

## What he is carrying: wood, stone, ore. Kept with him in survival
## (`ZombieLand.record`).
static var pouch := {"wood": 0, "stone": 0, "ore": 0}

## Blows a tree takes before it comes down, by kind.
const BLOWS := {"tree": 5, "pine": 7}
## Tree (by where it stands, a tenth of a metre) -> blows taken.
static var _chopped: Dictionary = {}

const REACH := 2.4

static func line() -> String:
	if int(pouch["wood"]) + int(pouch["stone"]) + int(pouch["ore"]) == 0:
		return ""
	return "WOOD %d   STONE %d   ORE %d" % [int(pouch["wood"]), int(pouch["stone"]), int(pouch["ore"])]

static func save() -> Dictionary:
	return pouch.duplicate()

static func load_from(d: Variant) -> void:
	pouch = {"wood": 0, "stone": 0, "ore": 0}
	if d is Dictionary:
		for k in pouch:
			pouch[k] = int((d as Dictionary).get(k, 0))

## The swing landed with nobody in front of him: a tree or a rock there, if
## there is one. Returns whether it struck anything.
static func strike(w: Node3D, face: Vector3) -> bool:
	var eye: Vector3 = w.global_position + Vector3(0, 1.3, 0)
	var world: Node = w.get_tree().current_scene
	# a tree: the trunk he is facing
	var best_id := -1
	var bd := INF
	for id in NearScatter._kinds:
		var e: Array = NearScatter._kinds[id]
		if String(e[0]) == "rock":
			continue
		var p: Vector3 = e[1]
		var to := Vector3(p.x - eye.x, 0.0, p.z - eye.z)
		var d: float = to.length()
		if d > REACH + 0.6 or (d > 0.4 and to.normalized().dot(face) < 0.5):
			continue
		if d < bd:
			bd = d
			best_id = id
	if best_id >= 0:
		var e2: Array = NearScatter._kinds[best_id]
		chop(String(e2[0]), e2[1], face, world, true)
		return true
	# rock: a crag's face, a lump of what came down, a slab
	for step in [0.6, 1.2, 1.8, REACH]:
		var q: Vector3 = eye + face * float(step) + Vector3(0, -0.4, 0)
		if Crags.current != null and is_instance_valid(Crags.current):
			var m: Array = Crags.current.mass_at(q, 0.5)
			if not m.is_empty():
				mine(String(m[0]), q, world, true)
				return true
		for fr in FallenRubble.live:
			var f: FallenRubble = fr
			for pc in f.pieces:
				if f._dist(pc, q) < 0.45:
					f.blast(q, 1.1)
					_got("stone", 1, q, world)
					if f.rock and _roll(q, 5):
						_got("ore", 1, q, world)
					DamageSync.push(["c", "", q])
					return true
	return false

## A blow at the tree of `kind` standing at `at`. `mine`: struck here (and
## told to the others), not played from somebody else's.
static func chop(kind: String, at: Vector3, face: Vector3, world: Node, mine_here: bool) -> void:
	var key := Vector2i(roundi(at.x * 10.0), roundi(at.z * 10.0))
	var n: int = int(_chopped.get(key, 0)) + 1
	_chopped[key] = n
	if mine_here:
		DamageSync.push(["t", kind, at, face])
	Sfx.play_at(world, "impact_hard", at + Vector3(0, 1.0, 0), -4.0, randf_range(0.7, 0.85), 60.0)
	Effects.dust(world, at + Vector3(0, 1.0, 0), 0.4)
	if n < int(BLOWS.get(kind, 5)):
		return
	_chopped.erase(key)
	_fell(kind, at, face, world)
	if mine_here:
		_got("wood", 4 if kind == "tree" else 5, at, world)

## Down it comes, away from him, and lies there as a felled a while.
static func _fell(kind: String, at: Vector3, face: Vector3, world: Node) -> void:
	if Undergrowth.current != null and is_instance_valid(Undergrowth.current):
		Undergrowth.current.bury(at, 0.9)
	if Scenery.current != null and is_instance_valid(Scenery.current):
		Scenery.current.bury(at, 0.9)
	# its trunk out of the way, under the ground, till the scatter lets go
	# of it (it is not laid out there any more)
	for id in NearScatter._kinds.keys():
		var e: Array = NearScatter._kinds[id]
		if (e[1] as Vector3).distance_to(at) < 0.5:
			Obstacles.move_box(int(id), at - Vector3(0, 500, 0), 0.05, 0.05, 0.05)
			NearScatter._kinds.erase(id)
	var mesh: ArrayMesh = NatureMeshes.tree() if kind == "tree" else NatureMeshes.pine()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var felled := Node3D.new()
	felled.name = "Felled"
	felled.add_child(mi)
	world.add_child(felled)
	felled.global_position = at
	var away := Vector3(face.x, 0.0, face.z).normalized()
	var axis: Vector3 = Vector3.UP.cross(away).normalized()
	var tw := felled.create_tween()
	tw.tween_method(func(f: float) -> void:
		if is_instance_valid(felled):
			felled.global_basis = Basis(axis, PI * 0.5 * f * f),
		0.0, 1.0, 1.6)
	tw.tween_callback(func() -> void:
		Sfx.play_at(world, "thump", at + away * 4.0, 2.0, 0.6, 300.0)
		Effects.dust(world, at + away * 4.0, 1.2))
	tw.tween_interval(90.0)
	tw.tween_callback(felled.queue_free)

## A blow at crag mass `name` at `at`.
static func mine(mname: String, at: Vector3, world: Node, mine_here: bool) -> void:
	if Crags.current == null or not is_instance_valid(Crags.current):
		return
	var cg: Crags = Crags.current
	var key: Vector2i = Crags._key_of(mname)
	for m in Crags.plan(key.x, key.y):
		if String(m[0]) == mname:
			cg.hurt(m, 6.0, at)
			break
	if mine_here:
		DamageSync.push(["c", mname, at])
		_got("stone", 1, at, world)
		if _roll(at, 6):
			_got("ore", 1, at, world)
	Sfx.play_at(world, "impact_hard", at, -3.0, randf_range(1.1, 1.3), 60.0)
	Effects.dust(world, at, 0.5)

## A blow struck on another machine, played here.
static func remote(ev: Array) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world: Node = tree.current_scene if tree != null else null
	if world == null:
		return
	if String(ev[0]) == "t":
		chop(String(ev[1]), ev[2], ev[3], world, false)
	elif String(ev[1]) == "":
		for fr in FallenRubble.live:
			(fr as FallenRubble).blast(ev[2], 1.1)
	else:
		mine(String(ev[1]), ev[2], world, false)

static func _roll(at: Vector3, one_in: int) -> bool:
	return absi(hash(Vector3i(roundi(at.x * 3.0), roundi(at.y * 3.0), roundi(at.z * 3.0)))) % one_in == 0

static func _got(what: String, n: int, _at: Vector3, world: Node) -> void:
	pouch[what] = int(pouch[what]) + n
	Sfx.play_ui(world, "clink", -10.0)
