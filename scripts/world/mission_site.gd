class_name MissionSite
extends Node3D
## A place a mission is fought that the world did not build -- a training
## base, a radio station on a beach, a hilltop, a missile site -- put down in
## the world that was generated, and the world made to fit round it.
##
## A mission asks for a kind of place (`want`) and how much room it needs
## (`radius`), and the site:
##   finds it: open ground of that kind, clear of every town, road and
##     airfield, near enough to the middle of the chart to be built there
##     (`find`);
##   levels it: a platform in the height field under the footprint, blended
##     out round it the way a town's is (`RoadNet.town_pads` -> the extension),
##     and the terrain built again over it;
##   clears it: the trees, rocks, bushes and undergrowth standing on it go
##     (`Scenery.bury`), so the buildings are not full of forest;
##   and builds on it with a `BoxKit`, in its own frame: x across, z along,
##     +z towards our end of it (where we come in), as a town's `pt` is.
##
## The fight on it is the street fight's grid laid over it (`CqbMatch` with no
## town, see `StreetFight.setup_site`): the walls the site puts up are boxes in
## the field like any other, and the grid routes round them.

## What kind of place: "plain", "hill", "mountain", "coast".
var want := "plain"
var radius := 90.0
var world: World
var kit: BoxKit
## Named places on it, in its frame (`spot`).
var spots: Dictionary = {}
## The levelled platform's height, as the world has it, at the middle.
var floor_y := 0.0
## Which way the sea is, for a coast (in the site's frame, +z is towards it).
var _pad: Dictionary = {}

## Where a site of `r` metres that wants to be `kind` goes, searched for in
## rings out from `near`: {"at": Vector3, "yaw": float}. The yaw turns the
## site so its +z faces the way it should -- the sea for a coast, the
## field for the rest.
static func find(kind: String, r: float, near: Vector3, sites: Array) -> Dictionary:
	var best := {}
	var best_score := -INF
	# a coast is a line, and the search starts on it: closer rings, from the
	# middle out; anything else starts clear of the field
	var step: float = 220.0 if kind == "coast" else 650.0
	for ring in range(0 if kind == "coast" else 2, 16 if kind != "coast" else 30):
		var d: float = float(ring) * step
		var n: int = 1 if ring == 0 else 10 + ring * 3
		for k in n:
			var a: float = TAU * (float(k) + 0.37 * float(ring)) / float(n)
			var p := Vector3(near.x + cos(a) * d, 0.0, near.z + sin(a) * d)
			var s: Dictionary = _judge(kind, r, p, sites)
			if s.is_empty():
				continue
			# nearer is better, all else equal: it is built and drawn sooner
			var score: float = float(s["score"]) - d * 0.002
			if score > best_score:
				best_score = score
				best = s
		# good enough not to look further out
		# (high ground is worth looking further for: the best of it is
		# seldom the nearest)
		if not best.is_empty() and ring >= {"coast": 10, "mountain": 15, "hill": 9}.get(kind, 5):
			break
	return best

static func _judge(kind: String, r: float, p: Vector3, sites: Array) -> Dictionary:
	var h0: float = Sim.height_at(p.x, p.z)
	var sea: float = Sim.sea_at(p.x, p.z)
	if h0 < sea + 6.0:
		return {}
	# nothing of the towns, the roads or the fields on it, nor near it
	for t in sites:
		var tc: Vector2 = t["c"]
		if tc.distance_to(Vector2(p.x, p.z)) < float(t["r"]) + r + 220.0:
			return {}
	for fd in Sim.fields:
		var fa: Vector3 = Sim.boot_to_world(Vector3((fd["at"] as Vector2).x, 0.0, (fd["at"] as Vector2).y))
		if Vector2(fa.x, fa.z).distance_to(Vector2(p.x, p.z)) < 2200.0 + r:
			return {}
	# nor under the power lines
	var pb: Vector3 = Sim.world_to_boot(p)
	var p2 := Vector2(pb.x, pb.z)
	for route in Scenery.PYLON_ROUTES:
		for i in (route as Array).size() - 1:
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p2, route[i], route[i + 1])
			if q.distance_to(p2) < r + 90.0:
				return {}
	var lo := h0
	var hi := h0
	var total := 0.0
	var n := 0
	for ring in [0.5, 1.0, 1.35]:
		for k in 12:
			var a: float = TAU * float(k) / 12.0
			var q := Vector3(p.x + sin(a) * r * ring, 0.0, p.z + cos(a) * r * ring)
			var h: float = Sim.height_at(q.x, q.z)
			if h < Sim.sea_at(q.x, q.z) + 2.5:
				return {}
			if Sim.roads.road_surface(q.x, q.z).y > 0.001:
				return {}
			lo = minf(lo, h)
			hi = maxf(hi, h)
			total += h
			n += 1
	var spread: float = hi - lo
	var mean: float = total / float(n)
	var out := {"at": Vector3(p.x, h0, p.z), "yaw": 0.0, "score": 0.0}
	match kind:
		"plain":
			if spread > r * 0.25:
				return {}
			out["score"] = -spread
		"hill":
			# standing up out of what is round it
			var round_total := 0.0
			for k in 16:
				var a: float = TAU * float(k) / 16.0
				round_total += Sim.height_at(p.x + sin(a) * r * 3.2, p.z + cos(a) * r * 3.2)
			var prom: float = h0 - round_total / 16.0
			if prom < 12.0 or spread > r * 0.45:
				return {}
			out["score"] = prom - spread * 0.6
		"mountain":
			# (steep is expected up here: the platform is cut into it)
			if spread > r * 0.7:
				return {}
			out["score"] = (mean - sea) * 0.25 - spread
		"coast":
			# the sea within a few hundred metres, on one side
			var sea_dir := -1.0
			for k in 16:
				var a: float = TAU * float(k) / 16.0
				for dd in [r + 90.0, r + 180.0, r + 260.0]:
					var q := Vector2(p.x + sin(a) * dd, p.z + cos(a) * dd)
					if Sim.sea_at(q.x, q.y) - Sim.height_at(q.x, q.y) > 3.0:
						sea_dir = a
						break
				if sea_dir >= 0.0:
					break
			if sea_dir < 0.0:
				return {}
			# a beach, not a cliff top: low ground, falling gently to the water
			if h0 - sea > 45.0:
				return {}
			out["yaw"] = sea_dir
			out["score"] = -spread - (h0 - sea) * 0.6
		_:
			out["score"] = -spread
	return out

## Put it down at `at`, turned `yaw` (its +z along that bearing), the ground
## levelled under it and cleared, at a height that suits `want`.
func place(where: Vector3, yaw: float) -> void:
	var c := Vector2(where.x, where.z)
	var total := 0.0
	var n := 0
	for ring in [0.0, 0.45, 0.9]:
		for k in (1 if ring == 0.0 else 10):
			var a: float = TAU * float(k) / 10.0
			var q: Vector2 = c + Vector2(sin(a), cos(a)) * radius * ring
			total += Sim.survey_height_at(q.x, q.y)
			n += 1
	var flat_y: float = total / float(n)
	# a hilltop keeps its top: it is levelled at the summit's height, a
	# little under it, not dug down to the mean of its slopes
	if want == "hill":
		flat_y = lerpf(flat_y, Sim.survey_height_at(c.x, c.y), 0.6)
	# (in the chart there is now: the extension carves at the coordinates it
	# is asked about, and the height in the flat frame, as a town's)
	_pad = {"c": c, "r": radius, "y": flat_y, "site": true}
	Sim.roads.town_pads.append(_pad)
	Sim.roads.push_world()
	if is_instance_valid(world) and is_instance_valid(world.terrain):
		world.terrain.forget()
		world.terrain.recentre(where, true)
	floor_y = Sim.height_at(c.x, c.y)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, floor_y, c.y))
	if is_instance_valid(world) and is_instance_valid(world.scenery):
		world.scenery.bury(Vector3(c.x, floor_y, c.y), radius * 1.25)
	kit = BoxKit.new()
	kit.xf = global_transform
	access_road()
	var lo := INF
	var hi := -INF
	for k in 24:
		var a: float = TAU * float(k) / 24.0
		var q: Vector2 = c + Vector2(sin(a), cos(a)) * radius * (0.3 + 0.65 * float(k % 3) / 2.0)
		var h: float = Sim.height_at(q.x, q.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	print("[site] %s at %s, %.0f m up, %.0f m across, level to %.2f m" % [want,
		str(global_position.round()), floor_y, radius * 2.0, hi - lo])

## A track out to the nearest road, if there is one within a few
## kilometres: a place like this was got to somehow. Searched for along every
## bearing out from the edge, the shortest that stays on dry land and off
## anything too steep for a lorry; laid on the ground as a strip of gravel,
## and the trees along it taken out of its way.
func access_road() -> void:
	var c: Vector3 = global_position
	var best_d := INF
	var best_a := 0.0
	for k in 48:
		var a: float = TAU * float(k) / 48.0
		var dir := Vector2(sin(a), cos(a))
		var d: float = radius * 1.05
		var prev_h: float = Sim.height_at(c.x + dir.x * d, c.z + dir.y * d)
		while d < minf(best_d, 3500.0):
			d += 20.0
			var q: Vector2 = Vector2(c.x, c.z) + dir * d
			var h: float = Sim.height_at(q.x, q.y)
			if h < Sim.sea_at(q.x, q.y) + 1.0 or absf(h - prev_h) > 20.0 * 0.22:
				d = INF
				break
			prev_h = h
			if Sim.roads.road_surface(q.x, q.y).y > 0.05:
				break
		if d < best_d and d < 3500.0:
			best_d = d
			best_a = a
	if best_d == INF:
		print("[site] no road within reach of %s: no track to it" % name)
		return
	var dir2 := Vector2(sin(best_a), cos(best_a))
	var from: Vector2 = Vector2(c.x, c.z) + dir2 * radius * 0.75
	var to: Vector2 = Vector2(c.x, c.z) + dir2 * (best_d + 4.0)
	var side := Vector2(-dir2.y, dir2.x) * 2.4
	var st := MeshKit.begin()
	var n: int = maxi(2, int(from.distance_to(to) / 6.0))
	var last: Array = []
	for i in n + 1:
		var m: Vector2 = from.lerp(to, float(i) / float(n))
		var l: Vector2 = m - side
		var r: Vector2 = m + side
		var pl := Vector3(l.x, Sim.height_at(l.x, l.y) + 0.18, l.y)
		var pr := Vector3(r.x, Sim.height_at(r.x, r.y) + 0.18, r.y)
		if not last.is_empty():
			var mid: Vector3 = (pl + pr + (last[0] as Vector3) + (last[1] as Vector3)) * 0.25 + Vector3.DOWN
			MeshKit.quad(st, last[0], last[1], pr, pl, mid)
		last = [pl, pr]
		if i % 2 == 0 and is_instance_valid(world) and is_instance_valid(world.scenery):
			world.scenery.bury(Vector3(m.x, 0.0, m.y), 6.0)
	var mat := MeshKit.mat(Color(0.36, 0.33, 0.27), 0.95, 0.0)
	mat.render_priority = 1
	var track := MeshKit.mi(MeshKit.finish(st, mat), "AccessRoad")
	track.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.top_level = true
	add_child(track)
	track.global_transform = Transform3D.IDENTITY
	print("[site] a %.0f m track out to the road" % (best_d - radius * 0.75))

## Everything the mission built on it, made solid and drawn.
func finish() -> void:
	kit.commit(self, "Site")

## A point on it, in its frame: x across, z along (+z our end), y up off
## its floor.
func at(x: float, z: float, y := 0.0) -> Vector3:
	var q: Vector3 = global_transform * Vector3(x, 0.0, z)
	var g: float = Sim.height_at(q.x, q.z)
	return Vector3(q.x, g + y, q.z)

func spot(k: String) -> Vector3:
	var l: Vector3 = spots[k]
	return at(l.x, l.z, l.y)

## A lamp over somewhere, for a site at night.
func lamp(spot_at: Vector3, reach := 18.0, energy := 1.6, col := Color(1.0, 0.86, 0.62)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.omni_range = reach
	l.light_energy = energy
	l.light_color = col
	l.shadow_enabled = false
	add_child(l)
	l.position = spot_at
	kit.vis("lamp", spot_at.x - 0.2, spot_at.y + 0.1, spot_at.z - 0.2, spot_at.x + 0.2,
		spot_at.y + 0.25, spot_at.z + 0.2)
	return l

func _exit_tree() -> void:
	if is_instance_valid(kit):
		kit.free_all()
	if not _pad.is_empty():
		Sim.roads.town_pads.erase(_pad)
		Sim.roads.push_world()
		_pad = {}
		if is_instance_valid(world) and is_instance_valid(world.terrain):
			world.terrain.forget()
