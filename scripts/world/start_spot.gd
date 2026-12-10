class_name StartSpot
extends RefCounted
## Where FREE FLIGHT begins, as picked in the hangar: in the air short of the
## home field, on a runway (any country's field, either end), or -- in
## something that drives -- on a street in a town.
##
## RUNWAY START used to be a mode of its own beside FREE FLIGHT, with one
## runway it could start on. It is the same empty sky either way, so it is a
## choice inside FREE FLIGHT now; the match underneath is still "takeoff"
## (`World._start` turns a runway pick into it), so everything that asks
## whether this is a runway start still gets its answer.

## "air", "runway", "carrier" or "town"
static var where := "air"
## Which of the carrier's bow catapults, into `Carrier.CATS`.
static var cat := 0
## Into `Sim.fields`.
static var field := 0
## 36: the take-off rolled toward the field's local -z; 18 the other way.
static var end := 36
## Into the scenery's sites.
static var town := 0
## Set by the hangar's LAUNCH for a vehicle with a town or a runway picked,
## and taken by the next `World._start`. Anything that starts a "free" match
## without coming through the hangar gets the field's vehicle park.
static var pending := false

## The way the runway is named from the end it is rolled from: the field's
## heading, in tens of degrees, as painted on the piano keys.
static func runway_number(fd: Dictionary, e: int) -> int:
	var hdg: float = fposmod(-rad_to_deg(float(fd.get("yaw", 0.0))) + (0.0 if e == 36 else 180.0), 360.0)
	var n: int = int(round(hdg / 10.0)) % 36
	return 36 if n == 0 else n

## What the hangar offers as runways: [label, field, end] for both ends of
## every field on the map, yours first.
static func runway_choices() -> Array:
	var out: Array = []
	for i in Sim.fields.size():
		var fd: Dictionary = Sim.fields[i]
		var who := String(fd.get("who", ""))
		var home: bool = i == 0 or who == Sim.home_faction
		var nm := "HOME FIELD" if home \
			else String(JetSpec.FACTIONS.get(who, {}).get("name", who.to_upper()))
		for e in [36, 18]:
			out.append(["%s — runway %02d" % [nm, runway_number(fd, e)], i, e])
	return out

## What the hangar offers on the carrier: [label, catapult].
static func carrier_choices() -> Array:
	var out: Array = []
	for i in Carrier.CATS.size():
		out.append(["FLEET CARRIER — catapult %d" % (i + 1), i])
	return out

## The aerodrome standing on field `i`: the nearest one to its pavement.
static func base_of(world: World, i: int) -> Airbase:
	if Sim.fields.is_empty():
		return world.base
	var at: Vector2 = (Sim.fields[clampi(i, 0, Sim.fields.size() - 1)] as Dictionary)["at"]
	var best: Airbase = world.base
	var best_d := INF
	for ab in world.bases:
		if not is_instance_valid(ab):
			continue
		var p: Vector3 = (ab as Node3D).global_position
		var d: float = Vector2(p.x - at.x, p.z - at.y).length()
		if d < best_d:
			best_d = d
			best = ab
	return best

## Where on the chart a pick lies, for the hangar's backdrop to hold over.
static func target() -> Vector3:
	if where == "runway" and not Sim.fields.is_empty():
		var at: Vector2 = (Sim.fields[clampi(field, 0, Sim.fields.size() - 1)] as Dictionary)["at"]
		return Vector3(at.x, 0.0, at.y)
	if where == "town" and Scenery.current != null and not Scenery.current.sites.is_empty():
		var c: Vector2 = Scenery.current.sites[clampi(town, 0, Scenery.current.sites.size() - 1)]["c"]
		return Vector3(c.x, 0.0, c.y)
	return Vector3.INF

## The chart moved under somewhere far, before anything is put there: as it
## is for a ship's captain (`MissionSetup.setup_ramp`).
static func _chart_to(world: World, x: float, z: float) -> void:
	if Sim.globe and Vector2(x, z).length() > 5000.0:
		world.chart_follow.rechart(Sim.chart_to_dir(x, z))

## The take-off point of the picked runway, on the centreline at the end it
## is rolled from, -z down the runway. Moves the chart there if it is far.
static func runway_frame(world: World) -> Transform3D:
	if not Sim.fields.is_empty():
		var at: Vector2 = (Sim.fields[clampi(field, 0, Sim.fields.size() - 1)] as Dictionary)["at"]
		_chart_to(world, at.x, at.y)
	var ab: Airbase = base_of(world, field)
	if not is_instance_valid(ab):
		return Transform3D(Basis(), Vector3(0.0, world._apron_y(0.0, 1380.0), 1380.0))
	var xf: Transform3D = ab.global_transform
	if end == 18:
		xf = xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	xf = xf * Transform3D(Basis(), Vector3(0.0, 0.0, 1380.0))
	# A foreign field keeps a patrol pair on its apron. This is the empty sky:
	# nobody on it is to start shooting at a visitor.
	if ab != world.base:
		for v in world.get_tree().get_nodes_in_group("vehicles"):
			var tk := v as Tank
			if tk != null and is_instance_valid(tk) and tk.team != 0 \
					and tk.global_position.distance_to(ab.global_position) < 4000.0:
				tk.ai = false
	return xf

## Heading, as `Basis(Vector3.UP, yaw)`, of something pointing along `fwd`.
static func yaw_of(fwd: Vector3) -> float:
	return atan2(-fwd.x, -fwd.z)

## Where something that drives starts: [position, yaw], or empty for the
## field's own vehicle park.
static func drive_spot(world: World) -> Array:
	if where == "runway":
		var xf := runway_frame(world)
		return [xf.origin, yaw_of(-xf.basis.z)]
	if where == "town":
		return _street(world)
	return []

## A street in the picked town: the point on a road nearest its middle with
## room round it for a vehicle -- nothing built over it, not in the water,
## and nothing already parked there.
static func _street(world: World) -> Array:
	var sc: Scenery = world.scenery
	if not is_instance_valid(sc) or sc.sites.is_empty():
		return []
	var i: int = clampi(town, 0, sc.sites.size() - 1)
	var c0: Vector2 = sc.sites[i]["c"]
	_chart_to(world, c0.x, c0.y)
	# read again: the chart move carries the towns
	var st: Dictionary = sc.sites[i]
	var c: Vector2 = st["c"]
	var reach: float = maxf(float(st.get("r", 400.0)), 300.0)
	var cands: Array = []
	var lines: Array = Sim.roads.road_lines() if Sim.roads != null else []
	for l in lines:
		var pl: PackedVector2Array = l
		for k in range(pl.size() - 1):
			var a: Vector2 = pl[k]
			var b: Vector2 = pl[k + 1]
			if minf(a.distance_to(c), b.distance_to(c)) > reach + a.distance_to(b):
				continue
			var n: int = maxi(int(a.distance_to(b) / 12.0), 1)
			for j in n + 1:
				var q: Vector2 = a.lerp(b, float(j) / float(n))
				var d: float = q.distance_to(c)
				if d < reach:
					cands.append([d, q, b - a])
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var parked: Array = []
	for v in world.get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(v):
			parked.append((v as Node3D).global_position)
	for cd in cands:
		var q: Vector2 = cd[1]
		var at := Vector3(q.x, Sim.height_at(q.x, q.y), q.y)
		if at.y < Sim.sea_at(q.x, q.y) + 0.5:
			continue
		if Obstacles.blocks(at + Vector3(0.0, 1.0, 0.0), 4.0) >= 0:
			continue
		var crowded := false
		for p in parked:
			if Vector2((p as Vector3).x - q.x, (p as Vector3).z - q.y).length() < 16.0:
				crowded = true
				break
		if crowded:
			continue
		var dir: Vector2 = cd[2]
		return [at, atan2(-dir.x, -dir.y)]
	return [Vector3(c.x, Sim.height_at(c.x, c.y), c.y), 0.0]
