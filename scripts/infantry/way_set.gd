class_name WaySet
extends TownSet
## What stands at one place beside the roads once somebody is near it: a petrol
## station or a service area (`Wayside.stops`), or what of the launch base is
## small enough to be walked round.
##
## A town's set, put to another use, as what players build is (`BuildSet`):
## everything here is a prop as a town's are, so that it is chipped, knocked
## over, run over and blown up, and kept the same on every machine
## (`DamageSync`), by exactly what does all of that to a town. What is new is
## where things are put, which is where the plan says (`Wayside.layout`,
## `LaunchBase`) and not where there is room; the roof over the pumps, which
## stands on its columns and comes down when they go; and the pumps themselves
## (`FuelPump`).

## Which of the wayside's places this is, and which stop: -1 for the base.
var place := -1
var way := -1
var stop: Dictionary = {}
## Its own frame, in the chart there is now, and how that is turned. A stop's
## leans with the road it is on (`Wayside.stop_xf`).
var frame := Transform3D.IDENTITY
var turned := 0.0

## The roofs over the pumps: {"mesh", "box", "size", "mid": on the ground under
## its middle, "cols": its columns' boxes, "at": where each stands from the
## middle, "pumps": which of `barrels` are under it, "lamps", "wear", "down"}.
var roofs: Array = []
## The lamps on posts and under the roofs, and which is on which post.
var lamps: StreetLamps = null
var _lamp_on: Dictionary = {}
## Putting a thing down where the plan has it: no looking for room.
var _forced := false

## What it takes to bring down what is here and in no town, as `PROP_HP`.
const HOLDS := {"m_column": 1500.0, "m_sign": 1600.0, "m_lamp": 500.0, "m_bin": 160.0, "m_air": 260.0,
	"m_seat": 200.0, "m_slab": 3600.0, "m_hut": 900.0, "m_gate": 420.0, "m_board": 420.0}
## What goes over rather than coming apart, and how tall it is.
const TALL := {"m_sign": 6.2, "m_sign_big": 14.8, "m_lamp": 5.4}
## What wears a roof down from over it: three rockets.
const ROOF_HP := 2600.0

func _exit_tree() -> void:
	_show_far(true)
	super._exit_tree()

## The one mesh a stop is from far off, put away while what stands here does.
func _show_far(on: bool) -> void:
	if way < 0 or not is_instance_valid(scenery):
		return
	var far: Array = (scenery as Scenery).wayside.far
	if way < far.size() and is_instance_valid(far[way]):
		(far[way] as Node3D).visible = on

# ------------------------------------------------------------------ setting out
func _snap(v: float) -> float:
	return v

## (the forecourt is paved, and goes for a road: everything here is where the plan has it)
func _in_road(_x: float, _z: float, _r := 0.5) -> bool:
	return false

func _room(x: float, z: float, r: float, over := ROOM_OVER, holes := true) -> bool:
	if _forced:
		# (still not across a race's course)
		return not (clear_of.is_valid() and clear_of.call(x, z, r))
	return super._room(x, z, r, over, holes)

## A point of it, on the ground.
func spot(p: Vector2) -> Vector3:
	if way >= 0:
		return frame * Vector3(p.x, 0.0, p.y)
	var w: Vector2 = (scenery as Scenery).wayside.base_at(p.x, p.y)
	return Vector3(w.x, _ground(w.x, w.y), w.y)

func _build(at_in: Vector2, of_site: Dictionary) -> void:
	centre = at_in
	site = of_site
	way = int(site["way"])
	place = int(site["place"])
	_key = "w_%d" % way if way >= 0 else "w_base"
	_rng.seed = hash(_key) + 101
	own_r = float(site["r"]) + 20.0
	opened_reach = float(site["r"]) + 40.0
	faction = String(site["faction"])
	var c3 := Vector3(centre.x, _ground(centre.x, centre.y), centre.y)
	biome = Sim.biomes.kind(centre.x, centre.y, c3.y, Sim.normal_at(centre.x, centre.y).y)
	tone = Sim.faction_colour(faction)
	stats["faction"] = faction
	stats["biome"] = biome
	var ws: Wayside = (scenery as Scenery).wayside
	if way >= 0:
		stop = ws.stops[way]
		frame = Wayside.stop_xf(stop)
		turned = Wayside.stop_yaw(stop)
		await _forecourt()
	else:
		turned = ws.base_yaw()
		await _grounds()
	if not is_inside_tree():
		return
	_swallow()
	_show_far(false)

## A prop of a town's, `kind`, at `p` of this place's own frame, turned `yaw` in it.
func _stand(kind: String, p: Vector2, yaw := 0.0) -> bool:
	var w: Vector3 = spot(p)
	_forced = true
	var stood: bool = _prop(kind, w.x, w.z, turned + yaw)
	_forced = false
	return stood

## Something no town has: `mesh` with its foot at `p`, `size` of it solid, as `kind`.
## The box it is stopped by, or -1 where the ground it stood on has gone.
func _thing(kind: String, mesh: Mesh, p: Vector2, size: Vector3, yaw := 0.0, seen := 900.0) -> int:
	var at: Vector3 = spot(p)
	if Craters.took(at.x, at.z) or clear_of.is_valid() and clear_of.call(at.x, at.z, size.x):
		_last_mesh = null
		return -1
	_place_mesh(at, turned + yaw, mesh)
	_last_mesh.visibility_range_end = seen
	_solid(at, size, turned + yaw, "m_" + kind)
	return _boxes[_boxes.size() - 1]

## Words on `on`, at `at` in its frame, read from the side `yaw` looks to, their
## capitals `high`.
func _words(on: Node3D, text: String, at: Vector3, yaw: float, high: float, ink := Color(1, 1, 1)) -> void:
	if not is_instance_valid(on):
		return
	var l := Label3D.new()
	l.name = "Words"
	l.text = text
	l.font_size = 96
	l.pixel_size = high / (96.0 * 0.72)
	l.outline_size = 0
	l.modulate = ink
	l.double_sided = false
	l.visibility_range_end = 60.0 + high * 1000.0
	l.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	on.add_child(l)

# --------------------------------------------------------------- a forecourt
func _forecourt() -> void:
	var plan: Dictionary = Wayside.layout(stop)
	var who: String = stop["who"]
	var big: bool = stop["big"]
	var flip: float = plan["flip"]
	# what the columns and the pumps stand on, which is in nobody's way
	var kerbs := MeshKit.mi(WaysideMeshes.kerbs(stop), "Kerbs")
	kerbs.visibility_range_end = 800.0
	add_child(kerbs)
	kerbs.global_transform = frame
	for c: Array in plan["canopies"]:
		_canopy(c, who)
		if not await _pause():
			return
	_gas_cage(plan["gas"], who)
	_sign(plan["sign"], who, big)
	var posts: Array = []
	for p: Vector2 in plan["lamps"]:
		# its arm in over the forecourt
		var out: Vector2 = (Vector2(0.0, float(Wayside.plot(stop)["out"])) - p).normalized()
		var yaw: float = atan2(-out.x, -out.y)
		if _thing("lamp", SceneryMeshes.lamp_mesh(tone), p, Vector3(0.30, 5.4, 0.30), yaw) >= 0:
			_lamp_on[_last_mesh] = posts.size()
			posts.append(_last_mesh.global_transform)
	_light_up(posts)
	for p: Vector2 in plan["bins"]:
		_thing("bin", WaysideMeshes.piece("bin", who), p, Vector3(0.56, 1.05, 0.56), 0.0, 300.0)
	_thing("air", WaysideMeshes.piece("air", who), plan["air"], Vector3(0.66, 1.6, 0.46), 0.0, 400.0)
	for p: Vector2 in plan["seats"]:
		_thing("seat", SceneryMeshes.seat_mesh(tone, biome), p, Vector3(1.9, 0.9, 0.6), PI if p.y > 80.0 else 0.0, 300.0)
	if not await _pause():
		return
	# who has stopped here: in the bays, and at the pumps
	for b: Array in plan["bays"]:
		var lorries: bool = float(b[2]) > 4.0
		for i in int(b[1]):
			var here: bool = _rng.randf() < (0.45 if lorries else 0.36)
			var back: bool = _rng.randf() < 0.3
			if here:
				_stand("truck" if lorries else "car",
					Vector2((float(b[0]) + float(b[2]) * (float(i) + 0.5)) * flip, float(b[4])), PI if back else 0.0)
				if not await _pause():
					return
	for k in (plan["canopies"] as Array).size():
		var c: Array = plan["canopies"][k]
		var lorries: bool = k > 0
		for p: Vector2 in c[3]:
			for side: float in [-1.0, 1.0]:
				var here: bool = _rng.randf() < 0.27
				var back: bool = _rng.randf() < 0.5
				# (two lorries will not go side by side between the rows)
				if not here or lorries and side * (p.y - (c[0] as Vector2).y) < 0.0:
					continue
				_stand("truck" if lorries else "car", p + Vector2(0.0, side * (2.1 if lorries else 1.72)),
					PI * (0.5 if back else -0.5))
				if not await _pause():
					return

## A roof over the pumps, on its columns: `c` as `Wayside.layout` has it.
func _canopy(c: Array, who: String) -> void:
	var size: Vector2 = c[1]
	var mid: Vector3 = spot(c[0])
	var b: Array = WaysideMeshes.brand(who)
	var mi := MeshKit.mi(WaysideMeshes.piece("roof", who, size), "Roof")
	add_child(mi)
	mi.global_transform = Transform3D(frame.basis,
		mid + Vector3(0, WaysideMeshes.ROOF_LO + WaysideMeshes.ROOF_H * 0.5, 0))
	var rf := {"mesh": mi, "size": size, "mid": mid, "cols": PackedInt32Array(), "at": [], "pumps": [],
		"wear": 0.0, "down": false, "under": c[3], "lamps": []}
	rf["box"] = Obstacles.add_box(mid + Vector3(0, WaysideMeshes.ROOF_LO, 0), size.x * 0.5,
		WaysideMeshes.ROOF_H, size.y * 0.5, turned)
	_boxes.append(rf["box"])
	_looked[rf["box"]] = true            # (no building, for all that it is as wide as one)
	for side: float in [-1.0, 1.0]:
		_words(mi, String(b[0]), Vector3(0, 0.07, side * (size.y * 0.5 + 0.10)), 0.0 if side > 0.0 else PI, 0.30)
	var cols := PackedInt32Array()
	for p: Vector2 in c[2]:
		cols.append(_thing("column", WaysideMeshes.piece("column", who), p,
			Vector3(0.42, WaysideMeshes.ROOF_LO, 0.42), 0.0, 1800.0))
		(rf["at"] as Array).append(p - (c[0] as Vector2))
	rf["cols"] = cols
	for p: Vector2 in c[3]:
		(rf["pumps"] as Array).append(barrels.size())
		_pump("pump", p, who, 0.16)
	roofs.append(rf)

func _gas_cage(p: Vector2, who: String) -> void:
	_pump("gas", p, who, 0.0)

## Something that goes up: `up` over the ground on what it stands on.
func _pump(what: String, p: Vector2, who: String, up: float) -> void:
	var at: Vector3 = spot(p)
	if Craters.took(at.x, at.z):
		# gone with the ground; the numbers of the rest stay theirs
		barrels.append(null)
		return
	var b := FuelPump.new()
	b.what = what
	b.who = who
	b.name = "Pump%d" % barrels.size()
	b.set_key = key()
	b.idx = barrels.size()
	barrels.append(b)
	add_child(b)
	var size: Vector3 = b.size()
	b.global_transform = Transform3D(Basis(Vector3.UP, turned), at + Vector3(0, up + size.y * 0.5, 0))
	b.box = Obstacles.add_box(at, size.x * 0.5, up + size.y, size.z * 0.5, turned)
	Obstacles.set_light(b.box)

func _sign(p: Vector2, who: String, big: bool) -> void:
	var k: float = 1.7 if big else 1.0
	var lo: float = 8.2 if big else 2.3
	var wide: float = 2.7 * k
	var at: Vector3 = spot(p)
	if Craters.took(at.x, at.z):
		return
	var kind: String = "m_sign_big" if big else "m_sign"
	_place_mesh(at, turned, WaysideMeshes.piece("sign_big" if big else "sign", who))
	_last_mesh.visibility_range_end = 2600.0 if big else 1500.0
	# its two legs, and the boards over them
	var bs := Basis(Vector3.UP, turned)
	for z: float in [-0.36, 0.36]:
		_solid(at + bs * Vector3(0, 0, z * wide), Vector3(0.17 * k, lo, 0.17 * k), turned, kind)
	_solid(at + Vector3(0, lo, 0), Vector3(0.30 * k, 3.98 * k, wide), turned, kind)
	for side: float in [-1.0, 1.0]:
		_words(_last_mesh, String(WaysideMeshes.brand(who)[0]), Vector3(side * 0.17 * k, lo + 3.30 * k, 0),
			side * PI * 0.5, 0.29 * k)

## The lamps: on their posts, in the street's colour, and white under the roofs.
func _light_up(posts: Array) -> void:
	var xf: Array = posts.duplicate()
	for rf: Dictionary in roofs:
		for p: Vector2 in rf["under"]:
			var out: float = signf((frame.affine_inverse() * (rf["mid"] as Vector3)).z - p.y)
			# just inside the roof, over the car and not over the pump
			var q: Vector3 = spot(p - Vector2(0.0, out * 1.9)) + Vector3(0, WaysideMeshes.ROOF_LO + 0.12, 0)
			(rf["lamps"] as Array).append(xf.size())
			xf.append(Transform3D(Basis.IDENTITY, q - StreetLamps.LANTERN))
	if xf.is_empty():
		return
	var under := Node3D.new()
	# (named: a lamp put out is told by the name of what it hangs under)
	under.name = "Lamps_%s" % key()
	add_child(under)
	lamps = StreetLamps.new()
	lamps.setup(xf, posts.size())
	under.add_child(lamps)

func _out(i: int) -> void:
	if is_instance_valid(lamps):
		lamps.break_remote(i)

# ----------------------------------------------------------- the launch base
## What is about at the launch base: the guard at the gate, what is parked and
## what is waiting to be put away.
func _grounds() -> void:
	_thing("hut", WaysideMeshes.piece("hut"), Vector2(-331.0, 8.6), Vector3(2.8, 2.8, 2.4))
	for z: float in [-1.0, 1.0]:
		_thing("gate", WaysideMeshes.piece("arm"), Vector2(-336.5, z * 6.3), Vector3(0.5, 1.2, 0.5),
			0.0 if z < 0.0 else PI)
		_stand("sandbags", Vector2(-344.5, z * 11.0), PI * 0.5)
		_stand("barrier", Vector2(-351.0, z * 7.0))
		_stand("barrier", Vector2(-357.0, z * 7.0))
	# what it is called, to whoever comes up the road
	if _thing("board", WaysideMeshes.piece("board"), Vector2(-353.0, 13.0), Vector3(0.24, 2.9, 5.0)) >= 0:
		var who: String = String({"usa": "U.S.", "uk": "UK", "france": "FRENCH", "russia": "RUSSIAN",
			"china": "CHINESE", "iran": "IRANIAN"}.get(faction, ""))
		_words(_last_mesh, "SPACE LAUNCH BASE", Vector3(-0.13, 1.72, 0), -PI * 0.5, 0.26)
		_words(_last_mesh, ("%s MILITARY AREA" % who).strip_edges(), Vector3(-0.13, 2.28, 0), -PI * 0.5, 0.26)
		_words(_last_mesh, "NO ENTRY WITHOUT A PASS", Vector3(-0.13, 1.24, 0), -PI * 0.5, 0.15, Color(1.0, 0.86, 0.3))
	if not await _pause():
		return
	# the motor pool: nose out, side by side
	for i in 12:
		var roll: float = _rng.randf()
		var yaw: float = PI if _rng.randf() < 0.5 else 0.0
		if roll < 0.72:
			_stand("army" if roll < 0.46 else "truck", Vector2(-287.0 + 6.0 * float(i), 161.0), yaw)
			if not await _pause():
				return
	for i in 4:
		_stand("container", Vector2(-286.0 + 3.4 * float(i), 206.0))
	_stand("crates", Vector2(-268.0, 208.0))
	_stand("crates", Vector2(-266.0, 205.0), 0.4)
	_drums(Vector2(-224.0, 207.0), 5)
	_drums(Vector2(-226.5, 154.0), 3)
	# the car park
	for z: float in [-128.8, -107.4, -101.8, -76.2]:
		for i in 21:
			var here: bool = _rng.randf() < 0.22
			var back: bool = _rng.randf() < 0.3
			if here:
				_stand("car", Vector2(-287.5 + 3.0 * float(i), z), PI if back else 0.0)
				if not await _pause():
					return
	# the stores
	for p: Vector2 in [Vector2(-131.0, -147.0), Vector2(-131.0, -139.5), Vector2(-127.5, -147.0)]:
		_stand("container", p)
	_stand("crates", Vector2(-135.0, -130.0))
	_stand("crates", Vector2(-132.0, -129.0), 0.3)
	_stand("truck", Vector2(-124.0, -133.0))
	_drums(Vector2(-138.0, -126.0), 4)
	# before the building they are put together in, and the hangars
	_stand("truck", Vector2(33.0, -38.0), PI * 0.5)
	_stand("container", Vector2(4.0, -84.0), PI * 0.5)
	_stand("crates", Vector2(-10.0, -36.0))
	_stand("crates", Vector2(-7.5, -34.5), 0.5)
	_stand("army", Vector2(44.0, 130.0))
	_stand("truck", Vector2(46.0, 171.0), PI)
	if not await _pause():
		return
	# a round to be stood behind, by each pad
	for p: Array in [[Vector2(116.0, -150.0), 0.5], [Vector2(262.0, -150.0), 0.5], [Vector2(46.0, 150.0), 0.5],
			[Vector2(170.0, 68.0), 0.0], [Vector2(-24.0, 12.0), 0.0], [Vector2(24.0, -12.0), 0.0]]:
		_stand("sandbags", p[0], PI * float(p[1]))
	for p: Vector2 in [Vector2(-136.0, 73.0), Vector2(-136.0, 103.0), Vector2(-136.0, 135.0), Vector2(-138.0, -22.0)]:
		_thing("seat", SceneryMeshes.seat_mesh(tone, biome), p, Vector3(1.9, 0.9, 0.6), PI * 0.5, 300.0)

## Fuel, in drums, standing together.
func _drums(p: Vector2, n: int) -> void:
	for k in n:
		var at: Vector3 = spot(p + Vector2(float(k % 3) * 0.68, floorf(float(k) / 3.0) * 0.68))
		if Craters.took(at.x, at.z):
			barrels.append(null)
			continue
		var b := ExplosiveBarrel.new()
		b.name = "Barrel%d" % barrels.size()
		b.set_key = key()
		b.idx = barrels.size()
		barrels.append(b)
		add_child(b)
		b.global_position = at + Vector3(0, ExplosiveBarrel.HEIGHT * 0.5, 0)
		b.box = Obstacles.add_box(at, ExplosiveBarrel.RADIUS, ExplosiveBarrel.HEIGHT, ExplosiveBarrel.RADIUS, 0.0)
		Obstacles.set_light(b.box)

## Which way a building here looks: over the forecourt at the road, or at the
## nearest of the base's streets.
func _front(c: Vector3, bs: Basis, half: Vector2) -> Vector3:
	if way >= 0:
		return (Basis(Vector3.UP, turned) * Vector3(0, 0, -1)).normalized()
	var ws: Wayside = (scenery as Scenery).wayside
	if ws.base.is_empty():
		return super._front(c, bs, half)
	var p: Vector2 = ws.to_base(Vector2(c.x, c.z))
	var to: Vector2 = LaunchBase.nearest_street(p) - p
	return Basis(Vector3.UP, turned) * Vector3(to.x, 0.0, to.y).normalized()

## What there is to be found in the building at `at`, to whoever goes through a
## country with nobody left in it (`ZombieLoot`): a shop's goods, or what the
## guard and the army kept.
func stocked_as(at: Vector3) -> String:
	if way >= 0:
		return "shop"
	var use: String = (scenery as Scenery).wayside.use_at(at, 0)
	return "shop" if use == "shop" else ("house" if use == "home" else "police")

# ------------------------------------------------------------------- damage
## Until when what is under the last roof to come down may still be going up (`Sim.sea_time`).
var _settled := 0.0

func _prop_hit(id: int, at: Vector3, dir: Vector3, dmg: float) -> bool:
	var kind: String = String((_breaks.get(id, ["", ""]) as Array)[1])
	if not kind.begins_with("m_"):
		return super._prop_hit(id, at, dir, dmg)
	# (the pumps it came down on lift it and do not break it: when they go is not the
	# same moment on every machine, and it lay there on one and was gone on the next)
	if kind == "m_slab" and Sim.sea_time < _settled:
		return true
	return _worn(id, at, dir, dmg, float(HOLDS.get(kind, HOLDS["m_sign"])))

func _props_blast(near: PackedInt32Array, at: Vector3, r: float, power: float) -> void:
	hurt_at = at
	super._props_blast(near, at, r, power)
	for rf: Dictionary in roofs:
		if not bool(rf["down"]) and near.has(int(rf["box"])):
			rf["wear"] = float(rf["wear"]) + power * maxf(0.0, 1.0 - CarWreck._box_dist(int(rf["box"]), at) / r)
	_look_up()

func _smash(id: int, push: Vector3) -> void:
	var e: Array = _breaks.get(id, [])
	var kind: String = "" if e.is_empty() else String(e[1])
	if TALL.has(kind) and is_instance_valid(e[0]):
		scarred = true
		hurt_at = (e[0] as Node3D).global_position - push
		_over(e[0], kind)
		return
	if kind == "m_slab" and is_instance_valid(e[0]):
		# (its own middle is up where it lies, and it is as wide as a house)
		var mi: MeshInstance3D = e[0]
		for k in 5:
			Effects.dust(get_tree().current_scene, mi.global_transform * Vector3((float(k) - 2.0) * 4.0, 0, 0), 3.0)
	super._smash(id, push)
	if kind == "m_column":
		_look_up()

## What the field has lost (`Obstacles.kill_near`, a crater) and is still drawn.
func _fall_props() -> void:
	for id in _box_mesh.keys():
		var e: Array = _box_mesh.get(id, [])
		if e.is_empty() or not TALL.has(e[1]) or not Obstacles.gone(int(id)):
			continue
		if is_instance_valid(e[0]) and not (e[0] as Node).has_meta("flat"):
			_over(e[0], e[1])
	super._fall_props()
	_look_up()

## Something tall, over it goes.
func _over(mi: MeshInstance3D, kind: String) -> void:
	for id in _box_mesh.keys():
		if is_same((_box_mesh[id] as Array)[0], mi):
			Obstacles.remove(int(id))
			Obstacles.clear_rubble(int(id))
			_box_mesh.erase(id)
			_breaks.erase(id)
	mi.set_meta("flat", true)
	if _lamp_on.has(mi):
		_out(int(_lamp_on[mi]))
	var from: Vector3 = hurt_at if hurt_at.is_finite() else mi.global_position - mi.global_transform.basis.x
	Topple.over(scenery as Scenery, mi.mesh, mi.global_transform, float(TALL[kind]), 0.5, from)
	mi.queue_free()

## Whether each roof still has enough under it.
func _look_up() -> void:
	for rf: Dictionary in roofs:
		if bool(rf["down"]):
			continue
		var up := 0
		var held := Vector2.ZERO
		var cols: PackedInt32Array = rf["cols"]
		for i in cols.size():
			if cols[i] >= 0 and not Obstacles.gone(cols[i]):
				up += 1
				held += rf["at"][i]
		if up * 2 > cols.size() and float(rf["wear"]) < ROOF_HP:
			continue
		_come_down(rf, held / float(maxi(up, 1)))

## A roof lets go. `held`: where what is still under it stands, from its middle.
func _come_down(rf: Dictionary, held: Vector2) -> void:
	rf["down"] = true
	scarred = true
	Obstacles.remove(int(rf["box"]))
	if not is_instance_valid(rf["mesh"]):
		return
	# Every machine brings its own down; but what is under it is set off by the
	# one whose doing it was, which tells the rest (`ExplosiveBarrel.blow`).
	rf["mine"] = not Effects.mute_blast and not DamageSync.applying
	rf["by"] = Effects.credit
	for i: int in rf["lamps"]:
		_out(i)
	var f := Falling.new()
	f.yard = self
	f.roof = rf
	# it goes where there is nothing left to hold it: towards its end, or its side
	var way_out: Vector2 = -held if held.length() > 0.5 else Vector2(1.0, 0.0)
	var size: Vector2 = rf["size"]
	var long: bool = absf(way_out.x) * size.y >= absf(way_out.y) * size.x
	f.low = Vector3(signf(way_out.x), 0, 0) if long else Vector3(0, 0, signf(way_out.y))
	f.long = (size.x if long else size.y) * 0.5
	f.held = held.length() > 0.5
	add_child(f)

## It is down: what was under it is flat, and it lies on that.
func _roof_down(rf: Dictionary, top: float) -> void:
	var mi: MeshInstance3D = rf["mesh"]
	var size: Vector2 = rf["size"]
	var mid: Vector3 = rf["mid"]
	var world := get_tree().current_scene
	var bs := Basis(Vector3.UP, turned)
	for k in 5:
		for z: float in [-0.5, 0.5]:
			Effects.dust(world, mid + bs * Vector3(size.x * (float(k) / 4.0 - 0.5), 0.6, size.y * z), 2.6)
	Sfx.play_at(world, "thump", mid, 5.0, 0.55, 1100.0)
	Effects.wake_near(mid, size.x * 0.6)
	var under := func(p: Vector3) -> bool:
		var l: Vector3 = bs.inverse() * (p - mid)
		return absf(l.x) < size.x * 0.5 and absf(l.z) < size.y * 0.5 and l.y > -2.0 and l.y < WaysideMeshes.ROOF_LO
	# what is left of its columns, and the cars at the pumps
	for id in _breaks.keys():
		if not _breaks.has(id) or not under.call(Obstacles.centre_of(int(id))):
			continue
		var kind: String = String(_breaks[id][1])
		if kind == "m_column" and is_instance_valid(_breaks[id][0]):
			var cm: MeshInstance3D = _breaks[id][0]
			Obstacles.remove(int(id))
			_breaks.erase(id)
			_box_mesh.erase(id)
			cm.queue_free()
		elif not TALL.has(kind):
			_smash(int(id), Vector3(0, -1, 0))
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "explosion"
	for n: Variant in Effects.on_foot(get_tree()) + get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(n) and n is Node3D and (n as Node).has_method("take_hit") \
				and not ((n as Node).has_method("is_alive") and not n.is_alive()) \
				and under.call((n as Node3D).global_position + Vector3(0, 0.9, 0)):
			n.take_hit((1.0e5 if (n as Tank).is_civil() else 120.0) if n is Tank else 1000.0,
				rf["by"] if is_instance_valid(rf["by"]) else null)
	KillFeed.cause = was_cause
	# (what is left of them once it is on them, if they have not gone up)
	var due := 0.15
	for i: int in rf["pumps"]:
		var b: Variant = barrels[i] if i < barrels.size() else null
		if not is_instance_valid(b) or (b as ExplosiveBarrel).gone:
			continue
		due += 0.35
		var w: WeakRef = weakref(b)
		var who: WeakRef = weakref(rf["by"]) if is_instance_valid(rf["by"]) else null
		var mine: bool = rf["mine"]
		# (the others wait to be told, and do without if nobody is left to)
		get_tree().create_timer(due if mine else due + 3.0, false, true).timeout.connect(func() -> void:
			var p: Object = w.get_ref()
			if p == null:
				return
			if mine:
				(p as ExplosiveBarrel).blow(who.get_ref() if who != null else null)
			else:
				(p as ExplosiveBarrel).blow_remote())
	if not is_instance_valid(mi):
		return
	# and it is a slab to climb over, until something breaks it up
	_settled = Sim.sea_time + 8.0
	_last_mesh = mi
	_solid(mid, Vector3(size.x, top, size.y), turned, "m_slab")

## Something so big has gone off that nothing here is left standing.
func flatten(at: Vector3, r: float) -> int:
	for rf: Dictionary in roofs:
		var mid: Vector3 = rf["mid"]
		if not bool(rf["down"]) and Vector2(mid.x - at.x, mid.z - at.z).length() <= r:
			rf["down"] = true
			Obstacles.remove(int(rf["box"]))
			if is_instance_valid(rf["mesh"]):
				(rf["mesh"] as Node).queue_free()
	return super.flatten(at, r)

# ------------------------------------------------- blasts nobody is near
## Blasts at a stop nobody is near enough to for anything to be standing there:
## [which place, where (where the world was built), how far each reaches, whose it
## was, whether it is only the picture of one] each. What stands there is stood up
## for them, however far off it is, and takes what hit it, as a town's blocks do
## (`TownSet.serve_blasts`).
static var _struck: Array = []
static var _struck_gen := -1

static func blast_far(at: Vector3, r: float) -> void:
	var sc: Scenery = Scenery.current
	if r < 1.0 or sc == null or not is_instance_valid(sc):
		return
	var b: Vector3 = Sim.world_to_boot(at)
	var i: int = sc.wayside.stop_on(Vector2(b.x, b.z), r)
	if i < 0:
		return
	if _struck_gen != Obstacles.generation:
		_struck_gen = Obstacles.generation
		_struck.clear()
	for t: Variant in live:
		if is_instance_valid(t) and t is WaySet and (t as WaySet).way == i and not (t as WaySet).building:
			return                       # (it has had it already)
	if _struck.size() < 40:
		_struck.append([i, b, r, Effects.credit, Effects.mute_blast])

static func serve(fight: StreetFight) -> void:
	if _struck.is_empty():
		return
	var sc: Scenery = Scenery.current
	if sc == null or not is_instance_valid(sc) or _struck_gen != Obstacles.generation:
		_struck.clear()
		return
	var e: Array = _struck[0]
	var ws: WaySet = fight.town_set(sc.sites.size() + int(e[0]), true) as WaySet
	if ws == null:
		_struck.pop_front()
		return
	# kept, however far off it is: it is not as it was built
	ws.scarred = true
	if ws.building:
		return
	_struck.pop_front()
	ws.hit_by(Sim.boot_to_world(e[1]), float(e[2]), e[3] if is_instance_valid(e[3]) else null, bool(e[4]))

## A blast that went off before any of this stood here.
func hit_by(at: Vector3, r: float, by: Node, muted: bool) -> void:
	var was: Node = Effects.credit
	var was_mute: bool = Effects.mute_blast
	Effects.credit = by
	Effects.mute_blast = muted
	# (a wall is asked with three quarters of what a blast is: `Effects.explosion`)
	var full: float = r / 0.75
	_props_blast(Obstacles.ids_by(at, full * 0.8), at, full * 0.8, 25.0 * full * full)
	if full > 5.0:
		Obstacles.kill_near(at, full * 1.6, true, true)
		_fall_props()
	CarWreck.blast(at, full * 1.6)
	for b: Variant in barrels.duplicate():
		if is_instance_valid(b) and not (b as ExplosiveBarrel).gone \
				and (b as ExplosiveBarrel).global_position.distance_to(at) < full * 1.1:
			if muted:
				(b as ExplosiveBarrel).blow_remote()
			else:
				(b as ExplosiveBarrel).blow(by)
	Effects.mute_blast = was_mute
	Effects.credit = was

# ------------------------------------------------------------- a roof falling
## A roof on its way down. What still stands under one end of it holds that end a
## moment while the other goes; then it goes too. The low edge is down first, and
## the rest of it comes over on top of the pumps.
class Falling extends Node3D:
	var yard: WaySet
	var roof: Dictionary
	## Which way it goes, in the forecourt's frame; how far it is from its middle
	## to that edge; and whether anything still holds the other.
	var low := Vector3.RIGHT
	var long := 8.0
	var held := false

	## What is left under it is this high.
	const WRECKS := 1.0
	var _tilt := 0.015
	var _turn := 0.0
	var _drop := 0.0
	var _v := 0.0
	var _was := Transform3D.IDENTITY
	var _landed := false

	func _ready() -> void:
		name = "RoofFalling"
		_was = (roof["mesh"] as Node3D).global_transform
		if not held:
			_turn = 0.10
		Sfx.play_at(get_tree().current_scene, "impact_hard", roof["mid"] + Vector3(0, 4.0, 0), 6.0, 0.45, 700.0)

	func _physics_process(delta: float) -> void:
		var mi: Variant = roof["mesh"]
		if not is_instance_valid(mi):
			queue_free()
			return
		var full: float = WaysideMeshes.ROOF_LO
		if held:
			# hinged on what still stands, near the far end of it
			_turn += 1.5 * 9.8 / (2.0 * long) * cos(_tilt) * delta
			_tilt += _turn * delta
			_v = _turn * long * 0.8 * cos(_tilt)
			_drop += _v * delta
			if _tilt > 0.17:
				held = false
		elif not _landed:
			_v += 9.8 * delta
			_drop += _v * delta
			_tilt = minf(_tilt + _turn * delta, 0.7)
		else:
			_turn += 1.5 * 9.8 / (2.0 * long) * cos(_tilt) * delta
			_tilt -= _turn * delta
		# its low edge is on the ground
		var under: float = full - _drop - long * sin(_tilt)
		if under <= 0.1 and not _landed:
			_landed = true
			held = false
			_turn = 0.0
			var at: Vector3 = roof["mid"] + Basis(Vector3.UP, yard.turned) * (low * long)
			Effects.dust(get_tree().current_scene, at + Vector3(0, 0.5, 0), 3.2)
			Sfx.play_at(get_tree().current_scene, "impact_hard", at, 5.0, 0.6, 700.0)
		var rest: float = asin(clampf(WRECKS / (2.0 * long), 0.0, 0.5))
		if _landed:
			_drop = full - 0.1 - long * sin(maxf(_tilt, rest))
		var done: bool = _landed and _tilt <= rest
		if done:
			_tilt = rest
		var axis: Vector3 = (Basis(Vector3.UP, yard.turned) * Vector3.UP.cross(low)).normalized()
		(mi as Node3D).global_transform = Transform3D(Basis(axis, _tilt) * _was.basis, _was.origin - Vector3(0, _drop, 0))
		if done:
			set_physics_process(false)
			yard._roof_down(roof, full - _drop + WaysideMeshes.ROOF_H)
			queue_free()
