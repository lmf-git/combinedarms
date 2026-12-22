class_name BuildSet
extends TownSet
## What has been built in one square of the country (`Builds.CHUNK` across).
##
## A town's set, put to another use. Everything a town stands in its streets
## is made here the way the town makes it -- a wall's bays as a building's
## walls are (`BuildingShell.ruin`), a crate or a car as the town's own props
## are (`TownSet._prop`) -- so it is chipped, cracked, knocked over, run over,
## blown up and kept the same on every machine (`DamageSync`) by exactly what
## does all of that to a town. Only what is new to building is here: where
## each piece is put, stairs, the street furniture, and knowing when a piece
## has been destroyed.

var chunk := Vector2i.ZERO
## Piece id -> {"rec": what it is (`Builds`), "how", "shell", "mesh", "boxes",
## "ramps", "barrel"}.
var made: Dictionary = {}
## Putting a piece down where it was asked for, not where the town's layout
## would have it: no looking for room (it was checked), no settling onto the
## ground (it may be on a floor).
var _forced := false
var _y := NAN

func setup_chunk(c: Vector2i) -> void:
	chunk = c
	centre = Vector2((float(c.x) + 0.5) * Builds.CHUNK, (float(c.y) + 0.5) * Builds.CHUNK)
	_key = "b_%d_%d" % [c.x, c.y]
	name = "Built_%d_%d" % [c.x, c.y]
	site = {"r": Builds.CHUNK * 0.5}

func _room(x: float, z: float, r: float, over := ROOM_OVER, _holes := true) -> bool:
	if _forced:
		return true
	return super._room(x, z, r, over)

func _seat(x: float, z: float, r: float) -> float:
	if not is_nan(_y):
		return _y
	return super._seat(x, z, r)

func _exit_tree() -> void:
	for id in made:
		for rid in (made[id] as Dictionary).get("ramps", []):
			Obstacles.remove_ramp(int(rid))
	super._exit_tree()

# ------------------------------------------------------------------ putting up
## Put up piece `rec` (`Builds`). Whether it stood.
func add_piece(rec: Dictionary) -> bool:
	var id: int = int(rec["id"])
	var k: String = String(rec["k"])
	var p: Vector3 = rec["p"]
	var yaw: float = float(rec.get("yaw", 0.0))
	var m: int = int(rec.get("m", 0))
	var c: int = int(rec.get("c", 0))
	var v: int = int(rec.get("v", 0))
	var e := {"rec": rec, "how": BuildCatalog.how(k), "boxes": PackedInt32Array(), "ramps": []}
	match String(e["how"]):
		"shell":
			e["shell"] = _shell(id, k, p, yaw, m, c)
			if e["shell"] == null:
				return false
		"stairs":
			_stairs(e, p, yaw, m, c)
		"prop":
			var pk: Array = BuildCatalog.piece(k)
			faction = BuildCatalog.STYLES[posmod(v, BuildCatalog.STYLES.size())]
			tone = BuildCatalog.COLOURS[posmod(c, BuildCatalog.COLOURS.size())]
			biome = "grass"
			_rng.seed = hash(id) + 17
			_forced = true
			_y = p.y
			_last_mesh = null
			var nb: int = _boxes.size()
			var ok: bool = _prop(String(pk[4]), p.x, p.z, yaw)
			_forced = false
			_y = NAN
			if not ok:
				return false
			e["mesh"] = _last_mesh
			e["boxes"] = _boxes.slice(nb)
		"mesh":
			var pk2: Array = BuildCatalog.piece(k)
			_furniture(e, String(pk2[4]), p, yaw, c, v)
		"barrel":
			var b := ExplosiveBarrel.new()
			b.name = "Barrel%d" % barrels.size()
			b.set_key = key()
			b.idx = barrels.size()
			add_child(b)
			b.global_position = p + Vector3(0, ExplosiveBarrel.HEIGHT * 0.5, 0)
			b.box = Obstacles.add_box(p, ExplosiveBarrel.RADIUS, ExplosiveBarrel.HEIGHT,
				ExplosiveBarrel.RADIUS, 0.0)
			Obstacles.set_light(b.box)
			barrels.append(b)
			e["barrel"] = b
			e["boxes"] = PackedInt32Array([b.box])
		_:
			return false
	made[id] = e
	return true

## Walls and floors: a building's, out of `BuildingShell`.
func _shell(id: int, k: String, p: Vector3, yaw: float, m: int, c: int) -> BuildingShell:
	var b := Basis(Vector3.UP, yaw)
	var turned: bool = absf(sin(yaw)) > 0.5
	var walls: Array = []
	for e in BuildCatalog.shell_parts(k):
		var size: Vector3 = e[0]
		if turned:
			size = Vector3(size.z, size.y, size.x)
		walls.append([size, p + b * (e[1] as Vector3)])
	# Its frame at its foot. Off the ground its walls start a metre over the
	# frame, so they are not run down into the floor under them the way a
	# wall on the ground is run down into the earth (`BuildingShell._draw`).
	var on_ground: bool = p.y - Sim.height_at(p.x, p.z) < 0.5
	var o: Vector3 = p if on_ground else p - Vector3(0, 1.0, 0)
	var sh := BuildingShell.ruin(self, o, walls, BuildCatalog.material(m, c))
	if sh == null:
		return null
	sh.name = "Piece%d" % id
	# named for `DamageSync` by its number, not by where it stands: two
	# storeys of the same wall stand in the same place
	sh.set_meta("build_key", Vector2i(id, 1 << 20))
	if BuildCatalog.weak(m):
		for part in (sh.storeys[0] as Dictionary)["parts"]:
			part[4] = "inner"
	ruin_shells.append(sh)
	return sh

## A flight a storey high: drawn step by step, walked as a ramp
## (`Obstacles.add_ramp`), and with a box under its upper half that a round
## or a blast takes it down by.
func _stairs(e: Dictionary, p: Vector3, yaw: float, m: int, c: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	var half_l: float = BuildCatalog.STAIR_L * 0.5
	var run: float = BuildCatalog.STAIR_RUN
	var rise: float = BuildCatalog.STOREY
	var w: float = BuildCatalog.STAIR_W
	var st := MeshKit.begin()
	var n := 18
	for i in n:
		var z0: float = -half_l + run * float(i) / float(n)
		var z1: float = -half_l + run * float(i + 1) / float(n)
		var top: float = rise * float(i + 1) / float(n)
		MeshKit.box(st, Vector3(w, top, z1 - z0), Vector3(0, top * 0.5, (z0 + z1) * 0.5))
	MeshKit.box(st, Vector3(w, 0.3, half_l * 2.0 - run), Vector3(0, rise - 0.15, half_l - (half_l * 2.0 - run) * 0.5))
	var mat: Material = BuildCatalog.material(m, c)
	var mi := MeshKit.mi(MeshKit.finish(st, mat), "Stairs")
	add_child(mi)
	mi.global_transform = Transform3D(b, p)
	_last_mesh = mi
	e["mesh"] = mi
	var r1: int = Obstacles.add_ramp(p + b * Vector3(0, 0, -half_l + run * 0.5), yaw, w * 0.5,
		run * 0.5, p.y, p.y + rise)
	var r2: int = Obstacles.add_ramp(p + b * Vector3(0, 0, half_l - (half_l * 2.0 - run) * 0.5), yaw,
		w * 0.5, (half_l * 2.0 - run) * 0.5 + 0.05, p.y + rise, p.y + rise)
	e["ramps"] = [r1, r2]
	# under the upper end, where it is well over a man's head from below
	var from: float = -half_l + run * (2.3 / rise)
	var span: float = half_l - from
	var bid: int = Obstacles.add_box(p + b * Vector3(0, 0, from + span * 0.5), w * 0.45, 1.7, span * 0.5, yaw)
	_boxes.append(bid)
	_breaks[bid] = [mi, "m_stairs"]
	_box_mesh[bid] = [mi, "m_stairs"]
	Obstacles.set_breakable(bid, PROP_HEAP)
	e["boxes"] = PackedInt32Array([bid])

## Street furniture and the country's own: a lamp, a bench, a kiosk, a
## planter, chain-link, a bush, a rock, a pine.
func _furniture(e: Dictionary, kind: String, p: Vector3, yaw: float, c: int, v: int) -> void:
	var col: Color = BuildCatalog.COLOURS[posmod(c, BuildCatalog.COLOURS.size())]
	var style: String = BuildCatalog.STYLES[posmod(v, BuildCatalog.STYLES.size())]
	var size: Vector3 = BuildCatalog.PROP_SIZE.get(kind, Vector3.ONE)
	var mesh: Mesh = null
	var xf := Transform3D(Basis(Vector3.UP, yaw), p)
	match kind:
		"lamp":
			mesh = SceneryMeshes.lamp_mesh(col)
		"seat":
			mesh = SceneryMeshes.seat_mesh(col, "desert" if v % 2 == 1 else "grass")
		"kiosk":
			mesh = SceneryMeshes.kiosk_mesh(col, style)
		"planter":
			mesh = SceneryMeshes.planter_mesh(col, ["grass", "desert", "snow"][posmod(v, 3)])
		"chain":
			# a panel a metre long, along its own z, stretched to a bay
			mesh = SceneryMeshes.fence_panel_mesh()
			xf = Transform3D(Basis(Vector3.UP, yaw + PI * 0.5).scaled(Vector3(1.0, 1.0, 3.0)),
				p + Basis(Vector3.UP, yaw) * Vector3(1.5, 0, 0))
		"bush":
			mesh = SceneryMeshes.bush_mesh()
		"rock":
			mesh = SceneryMeshes.rock_mesh()
			xf = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(0.6, 0.6, 0.6)), p)
		"pine":
			mesh = SceneryMeshes.pine_mesh()
	if mesh == null:
		return
	var mi := MeshKit.mi(mesh, "Furniture")
	add_child(mi)
	mi.global_transform = xf
	_last_mesh = mi
	e["mesh"] = mi
	var nb: int = _boxes.size()
	# the trunk of a tree, not its crown
	var solid: Vector3 = Vector3(0.5, 3.0, 0.5) if kind == "pine" else size
	_solid(p, solid, yaw, "m_" + kind)
	e["boxes"] = _boxes.slice(nb)

# ------------------------------------------------------------------ damage
## What `TownSet` does to its props, with the furniture's own strengths.
func _prop_hit(id: int, at: Vector3, dir: Vector3, dmg: float) -> bool:
	var entry: Array = _breaks.get(id, [])
	if entry.is_empty():
		return false
	var kind: String = String(entry[1])
	if not kind.begins_with("m_"):
		return super._prop_hit(id, at, dir, dmg)
	var hp: float = float(BuildCatalog.MESH_HP.get(kind.substr(2), 400.0))
	if not is_instance_valid(entry[0]):
		return false
	var mi: MeshInstance3D = entry[0]
	var now: float = float(_prop_dmg.get(mi, 0.0)) + dmg
	_prop_dmg[mi] = now
	var world := get_tree().current_scene
	var mat: Material = StreetCars.debris_material(mi.mesh)
	if randf() < 0.45:
		chips(world, at - dir * 0.05, -dir, mat, 1, 0.05, 0.14)
	if now >= hp:
		_smash(id, dir * 4.0)
	return true

# ------------------------------------------------------------------ down
## Whether piece `id` has been destroyed: its walls mostly gone, its prop
## smashed or flattened, its drum gone up.
func is_down(id: int) -> bool:
	if not made.has(id):
		return true
	var e: Dictionary = made[id]
	match String(e["how"]):
		"shell":
			var sh: Variant = e.get("shell")
			if not is_instance_valid(sh):
				return true
			var parts: Array = ((sh as BuildingShell).storeys[0] as Dictionary)["parts"]
			var up := 0.0
			for part in parts:
				up += BuildingShell._frac_up(part)
			return up / float(maxi(parts.size(), 1)) < 0.35
		"barrel":
			var b: Variant = e.get("barrel")
			return not is_instance_valid(b) or (b as ExplosiveBarrel).gone
	var mv: Variant = e.get("mesh")
	if not is_instance_valid(mv) or (mv as Node).has_meta("flat"):
		return true
	var boxes: PackedInt32Array = e.get("boxes", PackedInt32Array())
	if boxes.is_empty():
		return false
	for bid in boxes:
		if not Obstacles.gone(bid):
			return false
	return true

## Take piece `id` away: destroyed (`dust`, with a thump) or simply out of
## sight (`Builds` forgetting what is far off).
func remove_piece(id: int, dust := true) -> void:
	if not made.has(id):
		return
	var e: Dictionary = made[id]
	made.erase(id)
	var world := get_tree().current_scene if is_inside_tree() else null
	var at: Vector3 = (e["rec"] as Dictionary)["p"]
	for bid in e.get("boxes", PackedInt32Array()):
		Obstacles.remove(int(bid))
		_breaks.erase(int(bid))
		_box_mesh.erase(int(bid))
	for rid in e.get("ramps", []):
		Obstacles.remove_ramp(int(rid))
	var sh: Variant = e.get("shell")
	if is_instance_valid(sh):
		var s: BuildingShell = sh
		for part in (s.storeys[0] as Dictionary)["parts"]:
			s._kill_part(part)
		ruin_shells.erase(s)
		s.queue_free()
	var b: Variant = e.get("barrel")
	if is_instance_valid(b):
		(b as Node).queue_free()
	var mv: Variant = e.get("mesh")
	# a car that was run over or burnt out is left lying as the wreck it is
	if is_instance_valid(mv) and not ((mv as Node).has_meta("flat") and String(e["how"]) == "prop"):
		(mv as Node).queue_free()
	if dust and world != null:
		Effects.dust(world, at + Vector3(0, 1.0, 0), 2.4)
		Sfx.play_at(world, "thump", at, -6.0, randf_range(0.8, 1.1), 300.0)

## Whether piece `id` still has something under it. A piece on the ground
## always has; one up on a floor or a wall falls when that has gone.
func supported(id: int) -> bool:
	if not made.has(id):
		return true
	var rec: Dictionary = made[id]["rec"]
	var p: Vector3 = rec["p"]
	if p.y - Sim.height_at(p.x, p.z) < 0.6:
		return true
	var yaw: float = float(rec.get("yaw", 0.0))
	var b := Basis(Vector3.UP, yaw)
	var k: String = String(rec["k"])
	# where it bears on what is under it, in its own frame
	var pts: Array = [Vector3.ZERO]
	if BuildCatalog.how(k) == "shell" and BuildCatalog.on_line(k):
		pts = [Vector3(-1.2, 0, 0), Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0.3), Vector3(1.2, 0, -0.3),
			Vector3(-1.2, 0, -0.3), Vector3(1.2, 0, 0.3)]
	elif k in ["floor", "foundation"]:
		pts = [Vector3(-1.4, 0, -1.4), Vector3(1.4, 0, -1.4), Vector3(-1.4, 0, 1.4), Vector3(1.4, 0, 1.4),
			Vector3(0, 0, -1.6), Vector3(0, 0, 1.6), Vector3(-1.6, 0, 0), Vector3(1.6, 0, 0)]
	elif k == "stairs":
		pts = [Vector3(0, 0, -BuildCatalog.STAIR_L * 0.5 + 0.3), Vector3(0, 0, -BuildCatalog.STAIR_L * 0.5 + 1.0)]
	for q in pts:
		var w: Vector3 = p + b * (q as Vector3)
		# under it, not itself: anything whose top is within a little of its foot
		if Sim.height_at(w.x, w.z) >= p.y - 0.8:
			return true
		# (a top up to its foot counts: what it stands on, not its own top)
		if Obstacles.floor_under(w.x, w.z, p.y - 0.5) >= p.y - 0.45:
			return true
	return false
