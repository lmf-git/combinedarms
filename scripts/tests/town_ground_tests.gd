class_name TownGroundTests
extends TestSuite
## The ground a man walks on in and between the towns: probes of the drawn
## surface against what he stands on, bridge decks and their ends, junctions
## and the deck physics bodies.
##
## Command-line tests, split out of `infantry_tests.gd`: see `TestHarness`.

## Claims the command-line flags this group owns; false if `a` is not one.
func parse_arg(a: String) -> bool:
	if a == "--groundprobe":
		_ground_probe = true
	elif a == "--bridgeprobe":
		_bridge_probe = true
	elif a == "--bridgedrive":
		_bridge_drive = true
	elif a == "--rampground":
		_ramp_ground = true
	elif a == "--roadride":
		_road_ride = true
	elif a == "--junctions":
		_junctions = true
	elif a.begins_with("--junctionshots="):
		_junctions = true
		_junction_shots = a.substr(16)
	elif a.begins_with("--rampshots="):
		_ramp_ground = true
		_ramp_shots = a.substr(12)
	elif a == "--spanbodies":
		_span_bodies = true
	elif a == "--mendtest":
		_mend_test = true
	elif a == "--farblast" or a.begins_with("--farblast="):
		_far_blast = true
		if a.contains("="):
			_far_from = a.get_slice("=", 1).to_float()
	elif a.begins_with("--fallshow"):
		_fallshow = a.get_slice("=", 1) if a.contains("=") else "-"
		world.street_fight.skip_deploy = true
	elif a.begins_with("--rubbletest"):
		_rubble = a.get_slice("=", 1) if a.contains("=") else "-"
		world.street_fight.skip_deploy = true
	elif a == "--supporttest":
		_support = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--farprops="):
		_far_props = a.get_slice("=", 1)
	elif a == "--navtest":
		_nav_test = true
	elif a.begins_with("--navdrive"):
		_nav_drive = true
		_nav_drive_modes = [true, false] if not a.contains("=") else [a.get_slice("=", 1) == "routed"]
	elif a == "--navfly":
		_nav_fly = true
	elif a == "--craneprobe":
		_crane_probe = true
	elif a == "--roadclear":
		_road_clear = true
	elif a == "--densetest":
		_dense_test = true
	elif a.begins_with("--denseshot="):
		_dense_test = true
		_dense_shot = a.substr(12)
	elif a == "--bridgefall":
		_bridge_fall = true
	elif a.begins_with("--bridgefallshot="):
		_bridge_fall = true
		_bridge_shot = a.substr(17)
	elif a == "--waytest":
		_way_test = true
	else:
		return false
	return true


#region --roadride
## What a car meets driving the roads near the field: how far the drawn ground
## stands over the field it rides on, beside the carriageway and on it, at each
## cell the mesh can be drawn at; how rough the field is along the centreline;
## and at every bridge end, town or country, how far the drawn ground comes up
## through the deck. --preset=free --roadride
var _road_ride := false

func tick_road_ride() -> void:
	if _road_ride and world.running:
		_road_ride = false
		_run_road_ride()

static func _pct(a: Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	a.sort()
	return float(a[mini(int(q * float(a.size())), a.size() - 1)])

func _run_road_ride() -> void:
	for i in 30:
		await world.get_tree().physics_frame
	var reach := 4000.0
	var offs := [0.0, 3.0, -3.0, 6.0, -6.0, 9.0, -9.0, 13.0, -13.0]
	var pts := PackedVector2Array()
	var cl: Array = []          # centreline runs, 1 m apart
	for leg in Sim.roads.corr:
		var a: Vector2 = leg[0]
		var b: Vector2 = leg[1]
		if a.length() > reach and b.length() > reach:
			continue
		var run := a.distance_to(b)
		if run < 2.0:
			continue
		var dir := (b - a) / run
		var side := Vector2(-dir.y, dir.x)
		var line := PackedFloat32Array()
		for s in range(0, int(run), 1):
			var q: Vector2 = a + dir * float(s)
			# not on a deck: that is not the ground
			if Sim.roads.bridge_floor(q.x, q.y, 1e6) > -1e8:
				line = PackedFloat32Array()
				continue
			line.append(Sim.height_at(q.x, q.y))
			if s % 2 == 0:
				for o in offs:
					pts.append(q + side * float(o))
		if line.size() > 8:
			cl.append(line)
	var field := PackedFloat32Array()
	field.resize(pts.size())
	for i in pts.size():
		field[i] = Sim.height_at(pts[i].x, pts[i].y)
	for cell in [15.0, 7.5, 3.75]:
		var drawn: PackedFloat32Array = Sim.native.surfaces_at(pts, cell)
		var over: Array = []
		var on_road: Array = []
		var bad := 0
		for i in pts.size():
			var d: float = drawn[i] - field[i]
			over.append(absf(d))
			if i % offs.size() == 0:
				on_road.append(absf(d))
			if d > 0.3:
				bad += 1
		print("[roadride] cell %.2f m: |drawn - field| median %.3f, p95 %.3f, p99 %.3f, max %.2f; on the centreline p99 %.3f max %.2f; %d of %d points drawn > 0.3 m over" % [
			cell, _pct(over, 0.5), _pct(over, 0.95), _pct(over, 0.99), _pct(over, 1.0),
			_pct(on_road, 0.99), _pct(on_road, 1.0), bad, pts.size()])
	var curv: Array = []
	for line in cl:
		for i in range(1, line.size() - 1):
			curv.append(absf(line[i - 1] - 2.0 * line[i] + line[i + 1]))
	print("[roadride] centreline 2nd difference per metre: median %.4f, p95 %.4f, p99 %.4f, max %.3f over %d stations" % [
		_pct(curv, 0.5), _pct(curv, 0.95), _pct(curv, 0.99), _pct(curv, 1.0), curv.size()])
	# every bridge end: drawn ground against the deck and the field, under and
	# round where the deck meets its ramp
	var ends := 0
	for br in Sim.roads.road_bridges:
		var bp: PackedVector2Array = br.get("pts", PackedVector2Array())
		if bp.size() < 2:
			continue
		for e in 2:
			var a: Vector2 = bp[0] if e == 0 else bp[bp.size() - 1]
			var inner: Vector2 = bp[1] if e == 0 else bp[bp.size() - 2]
			var out: Vector2 = (a - inner).normalized()
			var side := Vector2(-out.y, out.x)
			var q2 := PackedVector2Array()
			for along in range(-25, 31, 1):
				for across in range(-9, 10, 1):
					q2.append(a + out * float(along) + side * float(across))
			var town: float = Sim.pad_weight(a.x, a.y)
			var line := "[roadride] end %s %s:" % [str(a.round()), "town" if town >= 0.3 else "country"]
			for cell in [15.0, 7.5]:
				var dr: PackedFloat32Array = Sim.native.surfaces_at(q2, cell)
				var up := 0.0
				var up_at := Vector2.ZERO
				for k in q2.size():
					var dk: float = Sim.roads.bridge_floor(q2[k].x, q2[k].y, 1e6)
					if dk < -1e8:
						continue
					if dr[k] - dk > up:
						up = dr[k] - dk
						up_at = Vector2(float(k) / 19.0 - 25.0, k % 19 - 9).floor()
				line += " cell %.1f: ground through deck by %.2f m at %s;" % [cell, up, str(up_at)]
			# and the field itself
			var fup := 0.0
			var fat := Vector2.ZERO
			for k in q2.size():
				var dk2: float = Sim.roads.bridge_floor(q2[k].x, q2[k].y, 1e6)
				if dk2 < -1e8:
					continue
				var f: float = Sim.height_at(q2[k].x, q2[k].y)
				if f - dk2 > fup:
					fup = f - dk2
					fat = Vector2(float(k) / 19.0 - 25.0, k % 19 - 9).floor()
			line += " field through deck by %.2f m at %s" % [fup, str(fat)]
			if fup > 0.2:
				var qq: Vector2 = a + out * fat.x + side * fat.y
				line += "\n    there: deck %.2f, ground %.2f, unroaded %.2f, road surface %s, deck ys %s" % [
					Sim.roads.bridge_floor(qq.x, qq.y, 1e6), Sim.height_at(qq.x, qq.y),
					Sim.native.ground(qq.x, qq.y, 2) - Sim.planet_drop(qq.x, qq.y),
					str(Sim.native.road_surface_at(qq.x, qq.y)),
					str(Array(br.get("ys", PackedFloat32Array())).slice(0, 3) if e == 0 else Array(br.get("ys", PackedFloat32Array())).slice(-3))]
				line += " pts %s" % str(Array(bp).slice(0, 3) if e == 0 else Array(bp).slice(-3))
			print(line)
			ends += 1
	print("[roadride] %d bridge ends" % ends)
	# what the finer level costs: leaves the tree wants with the eye 1.5 m
	# over the road, by depth, at a spread of points along it
	var by_depth := {}
	var looks := 0
	var total := 0
	var near_legs: Array = []
	for leg2 in Sim.roads.corr:
		if (leg2[0] as Vector2).length() <= reach:
			near_legs.append(leg2[0])
	for li in range(0, near_legs.size(), maxi(1, int(near_legs.size() * 0.025))):
		var a2: Vector2 = near_legs[li]
		var eye := Vector3(a2.x, Sim.height_at(a2.x, a2.y) + 1.5, a2.y)
		var flat: PackedInt32Array = Sim.native.terrain_tree(eye)
		looks += 1
		for i in range(0, flat.size(), 12):
			by_depth[flat[i]] = int(by_depth.get(flat[i], 0)) + 1
			total += 1
	var fine14: int = int(by_depth.get(14, 0))
	print("[roadride] leaves over %d eye points on the road: mean %.0f a look, of them depth 14: %.1f, depth 13: %.1f" % [
		looks, float(total) / maxf(looks, 1.0), float(fine14) / maxf(looks, 1.0),
		float(by_depth.get(13, 0)) / maxf(looks, 1.0)])
	world.get_tree().quit()
#endregion

#region --groundprobe
## How far the drawn ground -- terrain chunks and road ribbons -- stands above
## the ground a man actually stands on, around where he is. --preset=cqb:f16 --groundprobe
var _ground_probe := false

func tick_ground_probe() -> void:
	if _ground_probe and is_instance_valid(world.walker):
		_ground_probe = false
		_run_ground_probe()

## The highest drawn triangle over (x, z) among `meshes`, or -INF.
func _drawn_top(meshes: Array, x: float, z: float) -> float:
	var best := -INF
	for mi in meshes:
		var m := mi as MeshInstance3D
		var ab: AABB = m.global_transform * m.get_aabb()
		if x < ab.position.x or x > ab.end.x or z < ab.position.z or z > ab.end.z:
			continue
		for si in m.mesh.get_surface_count():
			var arr: Array = m.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var n: int = idx.size() if not idx.is_empty() else v.size()
			var xf: Transform3D = m.global_transform
			for t in range(0, n - 2, 3):
				var a: Vector3 = xf * v[idx[t] if not idx.is_empty() else t]
				var b: Vector3 = xf * v[idx[t + 1] if not idx.is_empty() else t + 1]
				var c: Vector3 = xf * v[idx[t + 2] if not idx.is_empty() else t + 2]
				var d := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
				if absf(d) < 1e-6:
					continue
				var l1 := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / d
				var l2 := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / d
				var l3 := 1.0 - l1 - l2
				if l1 < -1e-4 or l2 < -1e-4 or l3 < -1e-4:
					continue
				best = maxf(best, a.y * l1 + b.y * l2 + c.y * l3)
	return best

func _run_ground_probe() -> void:
	for i in 240:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	var c: Vector3 = w.global_position
	var terr: Array = []
	var roads: Array = []
	for n in world.get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.visible or mi.mesh == null:
			continue
		var nm := String(mi.name)
		if nm.begins_with("Roads") or nm.begins_with("Kerbs"):
			roads.append(mi)
		elif nm.begins_with("C") and mi.get_parent() is Terrain:
			terr.append(mi)
	print("[ground] %d terrain chunks, %d road meshes in the scene; man at %s, standing %.2f over height_at" % [
		terr.size(), roads.size(), str(c.round()), c.y - Sim.height_at(c.x, c.z)])
	var worst_t := -INF
	var worst_r := -INF
	var sum_t := 0.0
	var cnt := 0
	var over_t := 0
	var over_r := 0
	var on_road := 0
	for gx in range(-30, 31, 3):
		for gz in range(-30, 31, 3):
			var x: float = c.x + gx
			var z: float = c.z + gz
			var h: float = Sim.height_at(x, z)
			var ht: float = _drawn_top(terr, x, z)
			var hr: float = _drawn_top(roads, x, z)
			if ht > -INF:
				worst_t = maxf(worst_t, ht - h)
				sum_t += ht - h
				cnt += 1
				if ht - h > 0.15:
					over_t += 1
			if hr > -INF:
				on_road += 1
				worst_r = maxf(worst_r, hr - h)
				if hr - h > 0.15:
					over_r += 1
	print("[ground] terrain drawn over the ground: worst %+.2f m, mean %+.2f m, %d of %d points more than 15 cm up" % [
		worst_t, sum_t / maxf(cnt, 1), over_t, cnt])
	print("[ground] road drawn over the ground: worst %+.2f m, %d of %d road points more than 15 cm up" % [
		worst_r, over_r, on_road])
	# and every town's streets, not just this one
	var streets: Array = world.scenery.get("_streets") if is_instance_valid(world.scenery) else []
	var rw := -INF
	var rn := 0
	var rover := 0
	var tw := -INF
	var tover := 0
	for k in mini(streets.size(), 1500):
		var st: Array = streets[(k * 7919) % streets.size()]
		var a: Vector2 = st[0]
		var b: Vector2 = st[1]
		var q: Vector2 = a.lerp(b, randf())
		var h2: float = Sim.height_at(q.x, q.y)
		var hr2: float = _drawn_top(roads, q.x, q.y)
		if hr2 > -INF:
			rn += 1
			rw = maxf(rw, hr2 - h2)
			if hr2 - h2 > 0.15:
				rover += 1
		var ht2: float = _drawn_top(terr, q.x, q.y)
		if ht2 > -INF:
			tw = maxf(tw, ht2 - h2)
			if ht2 - h2 > 0.15:
				tover += 1
	print("[ground] across %d street points in every town: road worst %+.2f m (%d over 15 cm); terrain worst %+.2f m (%d over 15 cm)" % [
		rn, rw, rover, tw, tover])
	world.get_tree().quit()
#endregion


#region --bridgeprobe
## The ground at every bridge end, walked out along the road: how steep, how
## rough and how far below the deck. --preset=free:f16 --bridgeprobe
var _bridge_probe := false

func tick_bridge_probe() -> void:
	if _bridge_probe and world.running:
		_bridge_probe = false
		_run_bridge_probe()

func _run_bridge_probe() -> void:
	for i in 30:
		await world.get_tree().physics_frame
	var ends: Array = []
	for br in Sim.roads.road_bridges:
		var pts: PackedVector2Array = br.get("pts", PackedVector2Array())
		var ys: PackedFloat32Array = br.get("ys", PackedFloat32Array())
		if pts.size() < 2:
			continue
		for e in 2:
			var a: Vector2 = pts[0] if e == 0 else pts[pts.size() - 1]
			var inner: Vector2 = pts[1] if e == 0 else pts[pts.size() - 2]
			var ya: float = ys[0] if e == 0 else ys[ys.size() - 1]
			var out: Vector2 = (a - inner).normalized()
			var side := Vector2(-out.y, out.x)
			var hs: Array = []
			var worst_g := 0.0
			var worst_x := 0.0
			var rough := 0.0
			# along the road itself, not a straight line off the end of the deck:
			# the surveyed line through this end, walked away from the span
			var path := PackedVector2Array()
			var lines: Array = Sim.roads.road_lines()
			for ln in lines:
				var pl: PackedVector2Array = ln
				for si in pl.size():
					if pl[si].distance_to(a) < 0.5:
						var stepdir: int = -1 if (si + 1 < pl.size() and pl[si + 1].distance_to(inner) < 0.5) else 1
						var at_i: int = si
						path.append(pl[si])
						while path.size() < 40 and at_i + stepdir >= 0 and at_i + stepdir < pl.size():
							at_i += stepdir
							path.append(pl[at_i])
						break
				if path.size() > 0:
					break
			var walk: Array = []
			if path.size() >= 2:
				for pi2 in path.size() - 1:
					var p0: Vector2 = path[pi2]
					var p1: Vector2 = path[pi2 + 1]
					var seg: float = p0.distance_to(p1)
					var d2 := 0.0
					while d2 < seg and walk.size() < 151:
						walk.append([p0.lerp(p1, d2 / maxf(seg, 0.001)), (p1 - p0).normalized()])
						d2 += 2.0
			else:
				for k in 151:
					walk.append([a + out * float(k) * 2.0, out])
			for k in walk.size():
				var q: Vector2 = walk[k][0]
				side = Vector2(-(walk[k][1] as Vector2).y, (walk[k][1] as Vector2).x)
				hs.append(Sim.height_at(q.x, q.y))
				var l: Vector2 = q + side * 5.0
				var r: Vector2 = q - side * 5.0
				worst_x = maxf(worst_x, absf(Sim.height_at(l.x, l.y) - Sim.height_at(r.x, r.y)) / 10.0)
			for k in range(5, hs.size()):
				worst_g = maxf(worst_g, absf(float(hs[k]) - float(hs[k - 5])) / 10.0)
			for k in range(1, hs.size() - 1):
				rough = maxf(rough, absf(float(hs[k + 1]) - 2.0 * float(hs[k]) + float(hs[k - 1])))
			var town: float = sqrt(Sim.pad_weight(a.x, a.y))
			# the bank's sides: off the road either way, a little way out
			var side_worst := 0.0
			for along in [10.0, 40.0, 80.0]:
				var c0: Vector2 = a + out * along
				for sgn in [-1.0, 1.0]:
					var prev: float = Sim.height_at(c0.x, c0.y)
					for st in range(2, 46):
						var q1: Vector2 = c0 + side * sgn * float(st) * 2.0
						var hq: float = Sim.height_at(q1.x, q1.y)
						if st >= 5:
							side_worst = maxf(side_worst, absf(hq - prev) / 2.0)
						prev = hq
			ends.append({"at": a, "step": ya - float(hs[0]) - Sim.planet_drop(a.x, a.y), "grade": worst_g,
				"cross": worst_x, "rough": rough, "town": town, "side": side_worst})
	ends.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return float(x["grade"]) > float(y["grade"]))
	var steep := 0
	for e2 in ends:
		if float(e2["grade"]) > 0.15:
			steep += 1
	var walls := 0
	var wall_tris := 0
	if is_instance_valid(world.scenery):
		for n in world.scenery.get_children():
			if String(n.name).begins_with("Walls") and n is MeshInstance3D:
				walls += 1
				wall_tris += int(((n as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3.0)
	print("[bridge] %d retaining wall meshes, %d triangles" % [walls, wall_tris])
	print("[bridge] %d bridge ends; %d with ground steeper than 15%% within 300 m" % [ends.size(), steep])
	for i in mini(ends.size(), 10):
		var e3: Dictionary = ends[i]
		print("[bridge]   at %s: deck %+.1f m over the ground at the abutment, grade %.0f%%, cross fall %.0f%%, bank sides up to %.0f%%, roughness %.2f m, town weight %.2f" % [
			str((e3["at"] as Vector2).round()), float(e3["step"]), float(e3["grade"]) * 100.0,
			float(e3["cross"]) * 100.0, float(e3["side"]) * 100.0, float(e3["rough"]), float(e3["town"])])
	world.get_tree().quit()
#endregion


#region --rampground
## Round every bridge end in a town: is the ground a man stands on the ground
## that is drawn, is the road on it, and does the drawn ramp reach the deck --
## across the deck's width, where its end panel laps over the ramp? Drawn at
## the finest cell, too: nothing coarser can hold the seat under the deck.
## --preset=free:f16 --rampground
var _ramp_ground := false
## With --rampshots=DIR, a picture of each end from up the road and one from
## beside the deck end, low: not headless.
var _ramp_shots := ""

func tick_ramp_ground() -> void:
	if _ramp_ground and world.running:
		_ramp_ground = false
		_run_ramp_ground()

## The height of whatever triangle of `tris` lies over (x, z), or NAN.
static func _tri_y(tris: PackedVector3Array, x: float, z: float) -> float:
	var best := NAN
	for t in range(0, tris.size() - 2, 3):
		var a: Vector3 = tris[t]
		var b: Vector3 = tris[t + 1]
		var c: Vector3 = tris[t + 2]
		var den: float = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(den) < 1e-6:
			continue
		var l1: float = ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / den
		var l2: float = ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / den
		var l3: float = 1.0 - l1 - l2
		if l1 < -1e-4 or l2 < -1e-4 or l3 < -1e-4:
			continue
		var y: float = a.y * l1 + b.y * l2 + c.y * l3
		if is_nan(best) or y > best:
			best = y
	return best

## The meshes under `root` named with `prefix` whose box comes within `r` of
## `at`, each as [its box, its triangles in world space, its depth if a terrain
## chunk].
static func _tris_near(root: Node, prefix: String, at: Vector2, r: float) -> Array:
	var out: Array = []
	for n in root.get_children():
		if not (n is MeshInstance3D):
			continue
		# a retired terrain chunk stays drawn until its replacement stands
		if not String(n.name).begins_with(prefix) and not (prefix == "C" and String(n.name).begins_with("X")):
			continue
		var mi := n as MeshInstance3D
		if not mi.visible or mi.mesh == null:
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if at.x < ab.position.x - r or at.x > ab.end.x + r \
				or at.y < ab.position.z - r or at.y > ab.end.z + r:
			continue
		var arr: Array = mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var xf: Transform3D = mi.global_transform
		var tris := PackedVector3Array()
		if idx.is_empty():
			for q in v:
				tris.append(xf * q)
		else:
			for i in idx:
				tris.append(xf * v[i])
		var depth := -1
		if prefix == "C":
			depth = int(round(log(Terrain.ROOT_SPAN / maxf(ab.size.x, 1.0)) / log(2.0)))
		out.append([ab, tris, depth])
	return out

## The highest surface of `meshes` over (x, z); for terrain chunks only the
## finest one there, which is the one drawn.
static func _meshes_y(meshes: Array, x: float, z: float) -> float:
	var best := NAN
	var best_depth := -2
	for m in meshes:
		var ab: AABB = m[0]
		if x < ab.position.x or x > ab.end.x or z < ab.position.z or z > ab.end.z:
			continue
		var d: int = m[2]
		if d < best_depth:
			continue
		var y: float = _tri_y(m[1], x, z)
		if is_nan(y):
			continue
		if d > best_depth or is_nan(best) or y > best:
			best = y if d > best_depth else maxf(best, y)
			best_depth = d
	return best

## Two pictures of one bridge end, for --rampshots.
func _ramp_photos(a: Vector2, out: Vector2, side: Vector2, n: int) -> void:
	var top: float = Sim.roads.bridge_floor(a.x, a.y, 1e6)
	if top < -1e8:
		top = Sim.height_at(a.x, a.y)
	var at := Vector3(a.x, top, a.y)
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	if is_instance_valid(world.hud):
		world.hud.visible = false
	# `out` points from the deck down the ramp
	var views := [
		["road", out * 50.0 + side * 14.0, 6.0],
		["side", out * 12.0 + side * 60.0, 4.0],
	]
	for v in views:
		# a stray Escape pauses the match, and the picture is of the menu
		if world.get_tree().paused:
			world.controls.resume()
		var off: Vector2 = v[1]
		cam.global_position = at + Vector3(off.x, float(v[2]), off.y)
		cam.look_at(at + Vector3(0.0, -1.0, 0.0), Vector3.UP)
		cam.current = true
		world.terrain.paint_roads_now(cam.global_position)
		for i in 45:
			await world.get_tree().process_frame
		world.terrain.flush_pending()
		for i in 15:
			await world.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := world.get_viewport().get_texture().get_image()
		var path := "%s/end%02d_%s.png" % [_ramp_shots, n, v[0]]
		img.save_png(path)
		print("[rampground]   picture: ", path)
	cam.queue_free()

func _run_ramp_ground() -> void:
	for i in 30:
		await world.get_tree().physics_frame
	var worst_sink := 0.0
	var worst_meet := 0.0
	var coarse := 0
	var ends := 0
	for br in Sim.roads.road_bridges:
		var pts: PackedVector2Array = br.get("pts", PackedVector2Array())
		if pts.size() < 2:
			continue
		for e in 2:
			var a: Vector2 = pts[0] if e == 0 else pts[pts.size() - 1]
			var inner: Vector2 = pts[1] if e == 0 else pts[pts.size() - 2]
			if Sim.pad_weight(a.x, a.y) < 0.3:
				continue
			ends += 1
			var out: Vector2 = (a - inner).normalized()
			var side := Vector2(-out.y, out.x)
			var eye := Vector3(a.x, Sim.height_at(a.x, a.y) + 1.7, a.y)
			# Until the chunks the tree wants here are the ones drawn: the old
			# coarse ones stay up until their replacements are in, and measured
			# in the meantime they read as metres of gap that is not there. The
			# eye is put back every time -- the world points the tree at its
			# camera each frame, which is somewhere else.
			var want_depth: int = world.terrain.depth_at(a.x, a.y, eye)
			var ground: Array = []
			for tries in 12:
				world.terrain.recentre(eye, true)
				world.terrain.flush_pending()
				await world.get_tree().process_frame
				ground = _tris_near(world.terrain, "C", a, 80.0)
				var have := -1
				for m0 in ground:
					var ab0: AABB = m0[0]
					if a.x >= ab0.position.x and a.x <= ab0.end.x and a.y >= ab0.position.z and a.y <= ab0.end.z:
						have = maxi(have, int(m0[2]))
				if have >= want_depth:
					break
			var sink := 0.0
			var sink_at := Vector2.ZERO
			var bad_pts := 0
			for along in range(-30, 61, 3):
				for across in range(-40, 41, 3):
					var q: Vector2 = a + out * float(along) + side * float(across)
					var drawn: float = _meshes_y(ground, q.x, q.y)
					if is_nan(drawn):
						continue
					# the chunks are drawn flat and bent by their shader
					if not Sim.globe:
						drawn -= Sim.planet_drop(q.x, q.y)
					var stood: float = Terrain.drawn_ground(q.x, q.y, eye)
					# a man stands on the deck where there is one over him
					var deck: float = Sim.roads.bridge_floor(q.x, q.y, drawn + 1.0)
					var foot: float = maxf(stood, deck)
					if drawn - foot > sink:
						sink = drawn - foot
						sink_at = Vector2(along, across)
					if drawn - foot > 0.3:
						bad_pts += 1
			var drawn_depth := -1
			for m in ground:
				var ab3: AABB = m[0]
				if a.x >= ab3.position.x and a.x <= ab3.end.x and a.y >= ab3.position.z and a.y <= ab3.end.z:
					drawn_depth = maxi(drawn_depth, int(m[2]))
			# is this end one the corridor knows as an abutment -- what the
			# terrain tree is told to draw at the finest cell round?
			var flagged := 0
			for leg in Sim.roads.corr:
				var fl: int = int(leg[6]) if leg.size() > 6 else 0
				if (fl & 1 and (leg[0] as Vector2).distance_to(a) < 3.0) \
						or (fl & 2 and (leg[1] as Vector2).distance_to(a) < 3.0):
					flagged += 1
			print("[rampground] end %s: globe %s, drawn at depth %d, the quadtree wants %d; %d corridor legs flag it an abutment" % [
				str(a.round()), str(Sim.globe), drawn_depth, world.terrain.depth_at(a.x, a.y, eye), flagged])
			if is_nan(_meshes_y(ground, a.x, a.y)):
				var names: Array = []
				for n in world.terrain.get_children():
					if n is MeshInstance3D:
						var ab2: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
						if a.x >= ab2.position.x and a.x <= ab2.end.x and a.y >= ab2.position.z and a.y <= ab2.end.z:
							names.append("%s vis=%s" % [n.name, str((n as MeshInstance3D).visible)])
				print("[rampground] end %s: no terrain chunk drawn there; over it: %s; %d meshes near" % [str(a.round()), str(names), ground.size()])
			print("[rampground] end %s: drawn ground over where he stands by up to %.2f m (at %s along/across, %d points > 0.3 m)" % [
				str(a.round()), sink, str(sink_at), bad_pts])
			# Where the deck's end panel meets the road it laps onto, across the
			# width of the deck: what a man stands on there (the panel falls to
			# the road, see `Scenery._deck_lap`) against the ground drawn under
			# it. Above it, the panel stands proud of the road; below, the road
			# comes up through it.
			var meet := 0.0
			var meet_at := Vector2.ZERO
			# (out along `out`, which points from the deck onto the ramp: the
			# panel laps over the ramp, not back over the deck)
			for along2 in [2.4]:
				for across2 in range(-8, 9, 2):
					var q2: Vector2 = a + out * float(along2) + side * float(across2)
					var dk: float = Sim.roads.bridge_floor(q2.x, q2.y, 1e6)
					var dg: float = _meshes_y(ground, q2.x, q2.y)
					if dk < -1e8 or is_nan(dg):
						continue
					if not Sim.globe:
						dg -= Sim.planet_drop(q2.x, q2.y)
					if absf(dk - dg) > absf(meet):
						meet = dk - dg
						meet_at = Vector2(along2, across2)
			print("[rampground]   the deck's end panel %.2f m off the road where it meets it (at %s)" % [
				meet, str(meet_at)])
			# and the road it meets, painted: asphalt out along the approach,
			# and how many of the drawn network's legs come to this end at all
			var patch: PackedByteArray = Sim.native.road_paint(256, 32.0, a, false)
			var legs_here := 0
			var lines_up: Array = []
			for li in range(0, Sim.roads.road_draw.size() - 7, 8):
				var la := Vector2(Sim.roads.road_draw[li], Sim.roads.road_draw[li + 1])
				var lb := Vector2(Sim.roads.road_draw[li + 2], Sim.roads.road_draw[li + 3])
				if la.distance_to(a) < 3.0 or lb.distance_to(a) < 3.0:
					legs_here += 1
					# which way it runs into the deck, against the deck's own
					var far2: Vector2 = lb if la.distance_to(a) < 3.0 else la
					lines_up.append("%.2f" % (a - far2).normalized().dot(-out))
			var ys2: PackedFloat32Array = br.get("ys", PackedFloat32Array())
			var own_deck: float = (ys2[0] if e == 0 else ys2[ys2.size() - 1]) - Sim.planet_drop(a.x, a.y)
			print("[rampground]   this deck %.2f, the highest deck read here %.2f; legs arriving line up with it %s" % [
				own_deck, Sim.roads.bridge_floor(a.x, a.y, 1e6), str(lines_up)])
			print("[rampground]   asphalt painted %.2f at 10 m out, %.2f at 30 m; %d drawn legs end here" % [
				_paint_at(patch, 256, 32.0, a, a + out * 10.0, 0),
				_paint_at(patch, 256, 32.0, a, a + out * 30.0, 0), legs_here])
			if drawn_depth < 13:
				coarse += 1
			if _ramp_shots != "" and ends <= 4:
				await _ramp_photos(a, out, side, ends)
			worst_meet = maxf(worst_meet, absf(meet))
			worst_sink = maxf(worst_sink, sink)
	print("[rampground] RESULT: %s — %d town bridge ends, %d drawn coarser than the finest cell; drawn ground over his feet by up to %.2f m, the deck's end panel off the road it meets by up to %.2f m" % [
		"ok" if worst_sink < 0.35 and worst_meet < 0.1 and coarse == 0 else "FAILED",
		ends, coarse, worst_sink, worst_meet])
	world.get_tree().quit()
#endregion


#region --junctions
## Where the town streets meet the roads of the network: does a street that
## climbs to meet a road climb on drawn ground with its road on it, is there a
## kerb laid across any junction, and does a street that stops at a bank stop
## at its foot? --preset=free:f16 --junctions [--junctionshots=DIR, windowed]
var _junctions := false
var _junction_shots := ""

func tick_junctions() -> void:
	if _junctions and world.running:
		_junctions = false
		_run_junctions()

## Is any drawn street piece (`Scenery.street_draw`) within a metre of `q`?
## A street cut back from a bank or a low deck is not drawn there by design.
static func _street_drawn(sc: Node, q: Vector2) -> bool:
	for sd in sc.street_draw:
		if Geometry2D.get_closest_point_to_segment(q, sd[0], sd[1]).distance_to(q) < 1.0:
			return true
	return false

## One channel of a painted patch at a point: 0 to 1, or -1 off the patch.
static func _paint_at(buf: PackedByteArray, n: int, half: float, c: Vector2,
		q: Vector2, ch: int) -> float:
	var i := int(floor((q.x - c.x + half) * n / (half * 2.0)))
	var j := int(floor((q.y - c.y + half) * n / (half * 2.0)))
	if i < 0 or j < 0 or i >= n or j >= n:
		return -1.0
	return float(buf[(j * n + i) * 4 + ch]) / 255.0

func _run_junctions() -> void:
	for i in 30:
		await world.get_tree().physics_frame
	# painted as the eye goes, without being asked?
	for i in 240:
		await world.get_tree().process_frame
	var cam3: Camera3D = world.get_viewport().get_camera_3d()
	var lvs: Array = []
	for lv in world.terrain._road_lv:
		lvs.append("%s at %s, task %d" % [lv["u"], str(lv["centre"]), int(lv["task"])])
	print("[junctions] following the eye at %s: painted %d times; %s" % [
		str(cam3.global_position.round()) if cam3 != null else "none",
		world.terrain.roads_painted, ", ".join(lvs)])
	var sc: Node = world.scenery
	var all: Array = sc.junctions
	var kinds := {"level": 0, "join": 0, "stop": 0}
	for j in all:
		kinds[j["kind"]] = int(kinds[j["kind"]]) + 1
	print("[junctions] %d places a street meets a road: %d level, %d climbing to it, %d stopping at its bank; %d road pieces painted" % [
		all.size(), kinds["level"], kinds["join"], kinds["stop"], int(sc._stats.get("road_pieces", 0))])
	# what a full near square costs to paint, somewhere busy
	if not all.is_empty():
		var t0 := Time.get_ticks_usec()
		Sim.native.road_paint(2048, 256.0, all[0]["p"], true)
		print("[junctions] a near square, 2048 texels a side: %.1f ms" % [
			(Time.get_ticks_usec() - t0) / 1000.0])
	const PN := 512
	const PH := 64.0
	var worst_grade := 0.0
	var bare := 0
	var probed := 0
	var kerbs_across := 0
	var gaps := 0
	var crossings := 0
	var worst_stop := 0.0
	var stops := 0
	var shots := 0
	for j in all:
		var p: Vector2 = j["p"]
		var dir: Vector2 = j["dir"]
		var side := Vector2(-dir.y, dir.x)
		var kind: String = j["kind"]
		var buf: PackedByteArray = Sim.native.road_paint(PN, PH, p, false)
		var street: Array = sc._streets[int(j["street"])]
		var t: float = j["t"]
		var run: float = (street[0] as Vector2).distance_to(street[1])
		# (under a deck too low to go under, the street is cut on purpose)
		var decked: bool = Sim.roads.bridge_headroom(p.x, p.y, 20.0, NAN, false) < sc.STREET_HEADROOM
		if kind != "stop" and not decked:
			crossings += 1
			# a kerb across the junction: on the street's line, inside the
			# road it meets and its kerbs, on whichever side the street goes
			var across := false
			var drawn_side := {-1: _street_drawn(sc, p - dir * 14.0), 1: _street_drawn(sc, p + dir * 14.0)}
			for s2 in range(-11, 12):
				var room2: float = t * run if s2 < 0 else (1.0 - t) * run
				if room2 < 12.0 or not drawn_side[-1 if s2 < 0 else 1]:
					continue
				for o in [-3.0, 0.0, 3.0]:
					if _paint_at(buf, PN, PH, p, p + dir * float(s2) + side * o, 1) > 0.5:
						across = true
			if across:
				kerbs_across += 1
				if kerbs_across <= 3:
					print("[junctions]   a kerb across the junction at %s (%s), fill %.2f" % [
						str(p.round()), kind, float(j["fill"])])
				if kerbs_across <= 1:
					# what is painted along the street's line, and what the
					# ground is doing there against the town's own level
					var town0: float = Sim.height_at(p.x + dir.x * 60.0, p.y + dir.y * 60.0)
					for s5 in range(-11, 12):
						for o5 in [-3.0, 0.0, 3.0]:
							var q5: Vector2 = p + dir * float(s5) + side * o5
							if _paint_at(buf, PN, PH, p, q5, 1) <= 0.5:
								continue
							print("[junctions]     s=%+d o=%+.0f asphalt %.2f kerb %.2f; trunk %.1f m off; ground %+.2f on the town" % [
								s5, o5, _paint_at(buf, PN, PH, p, q5, 0), _paint_at(buf, PN, PH, p, q5, 1),
								Sim.native.trunk_distance(q5.x, q5.y), Sim.height_at(q5.x, q5.y) - town0])
			# and the asphalt unbroken from the road out along the street, on
			# whichever side it goes -- where it meets the road at all: one that
			# runs into it at a shallow angle merges along it, and has no mouth
			var shallow: bool = absf(dir.cross(j.get("along", side) as Vector2)) < 0.5
			for sgn in ([] if shallow else [-1.0, 1.0]):
				var room: float = t * run if sgn < 0.0 else (1.0 - t) * run
				if room < 25.0 or decked or not _street_drawn(sc, p + dir * sgn * 14.0):
					continue
				var broke := false
				for s3 in range(0, 24):
					if _paint_at(buf, PN, PH, p, p + dir * sgn * float(s3), 0) < 0.5:
						broke = true
				if broke:
					gaps += 1
					if gaps <= 3:
						print("[junctions]   the asphalt breaks between the road and the street at %s (%s), street %d at t %.3f of %.0f m" % [
							str(p.round()), kind, int(j["street"]), t, run])
						var row := ""
						for s6 in range(0, 24, 2):
							var q6: Vector2 = p + dir * sgn * float(s6)
							row += " %d:%.1f/%.0f/%s" % [s6, _paint_at(buf, PN, PH, p, q6, 0),
								Sim.native.trunk_distance(q6.x, q6.y), "d" if _street_drawn(sc, q6) else "-"]
						print("[junctions]     along it, asphalt / road distance / drawn:%s" % row)
		if kind == "join":
			var sides_drawn := 0
			for sgn2 in [-1.0, 1.0]:
				if _street_drawn(sc, p + dir * sgn2 * 20.0):
					sides_drawn += 1
			print("[junctions]   climb at %s: fill %.2f, crossing at %.0f deg, street drawn on %d sides" % [
				str(p.round()), float(j["fill"]), rad_to_deg(absf(asin(clampf(dir.cross(
					Vector2(cos(0.0), 0.0)), -1.0, 1.0)))), sides_drawn])
			for sgn in [-1.0, 1.0]:
				if not _street_drawn(sc, p + dir * sgn * 20.0):
					continue
				var prev := NAN
				for s3 in range(12, 50):
					var q: Vector2 = p + dir * sgn * float(s3)
					var g: float = Sim.native.surfaces_at(PackedVector2Array([q]), Terrain.BASE_CELL)[0]
					if not is_nan(prev):
						worst_grade = maxf(worst_grade, absf(g - prev))
					prev = g
					var a: float = _paint_at(buf, PN, PH, p, q, 0)
					if a < 0.0:
						continue
					probed += 1
					if a < 0.5:
						bare += 1
		elif kind == "stop":
			var town_y: float = Sim.height_at(p.x + dir.x * 80.0, p.y + dir.y * 80.0)
			for sgn in [-1.0, 1.0]:
				var toe := -1.0
				var end := -1.0
				for s4 in range(0, 64):
					var q: Vector2 = p + dir * sgn * float(s4)
					if toe < 0.0 and absf(Sim.height_at(q.x, q.y) - town_y) < 0.3:
						toe = float(s4)
					if end < 0.0 and Sim.native.trunk_distance(q.x, q.y) > 9.0 \
							and _paint_at(buf, PN, PH, p, q, 0) > 0.5:
						end = float(s4)
				if toe >= 0.0 and end >= 0.0:
					stops += 1
					worst_stop = maxf(worst_stop, absf(end - toe))
		if _junction_shots != "" and shots < 8 and (kind != "level" or shots < 4):
			shots += 1
			await _junction_photo(p, dir, shots, kind)
	print("[junctions] climbs: worst %.2f m a metre as drawn; %d of %d points along them without asphalt" % [
		worst_grade, bare, probed])
	print("[junctions] %d streets cut back to a junction from a bank or a low deck" % int(sc._stats.get("streets_cut", 0)))
	print("[junctions] %d of %d junctions with a kerb across them, %d sides where the asphalt breaks; streets stopping at a bank end within %.1f m of its foot (%d ends)" % [
		kerbs_across, crossings, gaps, worst_stop, stops])
	var ok: bool = kerbs_across == 0 and gaps == 0 and worst_grade < 0.2 \
		and (probed == 0 or bare * 10 < probed) and worst_stop <= 3.0
	print("[junctions] RESULT: %s" % ("ok" if ok else "FAILED"))
	world.get_tree().quit()

func _junction_photo(p: Vector2, dir: Vector2, n: int, kind: String) -> void:
	var side := Vector2(-dir.y, dir.x)
	var eye2: Vector2 = p + dir * 45.0 + side * 25.0
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	if is_instance_valid(world.hud):
		world.hud.visible = false
	cam.global_position = Vector3(eye2.x, Sim.height_at(eye2.x, eye2.y) + 14.0, eye2.y)
	cam.look_at(Vector3(p.x, Sim.height_at(p.x, p.y), p.y), Vector3.UP)
	cam.current = true
	world.terrain.paint_roads_now(cam.global_position)
	for i in 45:
		if world.get_tree().paused:
			world.controls.resume()
		await world.get_tree().process_frame
	world.terrain.flush_pending()
	for i in 15:
		await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := "%s/junction%02d_%s.png" % [_junction_shots, n, kind]
	world.get_viewport().get_texture().get_image().save_png(path)
	print("[junctions]   picture: ", path)
	cam.queue_free()
#endregion


#region --mendtest
## A restart puts the world back: a town block brought down, a crater dug in
## the street, a bridge dropped into its valley, and the town's own dressing
## shot up -- then RESTART, and is all of it standing again, the craters gone,
## the decks whole and the town's dressing built afresh?
## --preset=cqb:foot --cqbtown=1 --mendtest
var _mend_test := false

func tick_mend_test() -> void:
	if _mend_test and world.running and is_instance_valid(world.cqb) \
			and is_instance_valid(world.cqb.dressing) and not world.cqb.dressing.building:
		_mend_test = false
		_run_mend_test()

func _run_mend_test() -> void:
	for i in 30:
		await world.get_tree().process_frame
	var bad: Array = []
	var ts: TownSet = world.cqb.dressing
	var c2: Vector2 = ts.centre
	var c := Vector3(c2.x, Sim.height_at(c2.x, c2.y), c2.y)
	var reach := 140.0
	var lo := Vector2(c.x - reach, c.z - reach)
	var hi := Vector2(c.x + reach, c.z + reach)
	var standing0: int = world.scenery.count_standing(c, reach)
	var boxes0: int = Obstacles.ids_in(lo, hi).size()
	# the bridge nearest the town, by its first pier
	var pier_at := Vector3.INF
	var pier_d := INF
	for sup in world.scenery._bridge_supports:
		if sup["pier"] == null:
			continue
		var pts: PackedVector2Array = Sim.roads.road_bridges[int(sup["bi"])]["pts"]
		var q: Vector2 = pts[int(sup["k"])]
		if q.distance_to(c2) < pier_d:
			pier_d = q.distance_to(c2)
			pier_at = Vector3(q.x, Sim.height_at(q.x, q.y), q.y)
	print("[mendtest] before: %d blocks standing, %d boxes round the town; nearest pier %.0f m off" % [
		standing0, boxes0, pier_d])
	# --- the damage
	var hit: int = world.scenery.damage_area(c, 60.0)
	Craters.dig(c + Vector3(12.0, 0.0, 0.0), 9.0, 3.0)
	Effects.explosion(world, c + Vector3(0.0, 1.0, -20.0), 18.0)
	for k in 20:
		Effects.bullet_impact(world, c + Vector3(randf_range(-30, 30), 1.5, randf_range(-30, 30)), true)
	var dropped := 0
	if pier_at != Vector3.INF:
		Craters.dig(pier_at, 14.0, 6.0)
		dropped = Sim.roads.deck_cuts.size()
	for i in 20:
		await world.get_tree().process_frame
	var standing1: int = world.scenery.count_standing(c, reach)
	print("[mendtest] damaged: %d blocks down (%d standing), %d craters, %d deck segments cut, town scarred %s" % [
		hit, standing1, Craters.list.size(), dropped, str(ts.scarred)])
	if standing1 >= standing0 or Craters.list.is_empty() or not ts.scarred:
		bad.append("the damage did not take")
	# --- RESTART
	var old_ts: TownSet = ts
	# RESTART is the hangar's choice again; a harness run came in by its
	# command line, so the same mode is asked for by name
	world._start("foot", String(Sim.mission))
	for i in 240:
		await world.get_tree().process_frame
		if is_instance_valid(world.cqb) and is_instance_valid(world.cqb.dressing) \
				and not world.cqb.dressing.building:
			break
	for i in 30:
		await world.get_tree().process_frame
	var standing2: int = world.scenery.count_standing(c, reach)
	var boxes2: int = Obstacles.ids_in(lo, hi).size()
	var spans_hidden := 0
	for sp in world.scenery._bridge_spans:
		# (by its flag: a street fight hides the far country, spans and all)
		if bool(sp["down"]):
			spans_hidden += 1
	var piers_hidden := 0
	for sup in world.scenery._bridge_supports:
		if bool(sup["down"]):
			piers_hidden += 1
	print("[mendtest] after restart: %d blocks standing, %d boxes round the town, %d craters, %d deck cuts, %d spans and %d piers still down, %d heaps, %d broken left; old town set freed %s, new one scarred %s" % [
		standing2, boxes2, Craters.list.size(), Sim.roads.deck_cuts.size(), spans_hidden,
		piers_hidden, Obstacles._heap_ids.size(), Obstacles._broken.size(),
		str(not is_instance_valid(old_ts)),
		str(is_instance_valid(world.cqb) and world.cqb.dressing.scarred)])
	if is_instance_valid(world.cqb) and is_instance_valid(world.cqb.dressing):
		print("[mendtest]   the new match's town at %s (was %s), building %s, %d boxes of its own" % [
			str(world.cqb.dressing.centre.round()), str(c2.round()),
			str(world.cqb.dressing.building), world.cqb.dressing._boxes.size()])
	for cr in Craters.list:
		print("[mendtest]   crater at %s, r %.1f" % [str((cr[Craters.AT] as Vector3).round()), float(cr[Craters.R])])
	if standing2 != standing0:
		bad.append("blocks standing %d, were %d" % [standing2, standing0])
	if not Craters.list.is_empty():
		bad.append("craters left")
	if not Sim.roads.deck_cuts.is_empty() or spans_hidden > 0 or piers_hidden > 0:
		bad.append("bridge still down")
	if not Obstacles._heap_ids.is_empty() or not Obstacles._broken.is_empty():
		bad.append("rubble or broken boxes left in the field")
	if is_instance_valid(old_ts):
		bad.append("the shot-up town set was kept")
	if absi(boxes2 - boxes0) > maxi(int(boxes0 / 50.0), 3):
		bad.append("boxes round the town %d, were %d" % [boxes2, boxes0])
	print("[mendtest] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --spanbodies
## The bridge decks' physics bodies, which only the spans near the viewer get:
## over every bridge in turn, does a ray dropped on the deck land on its top,
## and far from all of them are there none? --preset=free:f16 --spanbodies
var _span_bodies := false

func tick_span_bodies() -> void:
	if _span_bodies and world.running:
		_span_bodies = false
		_run_span_bodies()

func _run_span_bodies() -> void:
	for i in 30:
		await world.get_tree().physics_frame
	var obs: Obstacles = world.obstacles
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var tried := 0
	var landed := 0
	var worst := 0.0
	var sight_bad := 0
	for br in Sim.roads.road_bridges:
		var pts: PackedVector2Array = br.get("pts", PackedVector2Array())
		var ys: PackedFloat32Array = br.get("ys", PackedFloat32Array())
		if pts.size() < 3:
			continue
		# the middle of a middle span, where the deck is over nothing
		var k: int = int(pts.size() / 2.0) - 1
		var q: Vector2 = (pts[k] + pts[k + 1]) * 0.5
		var deck: float = (ys[k] + ys[k + 1]) * 0.5 - Sim.planet_drop(q.x, q.y)
		obs.pin(Vector3(q.x, deck + 2.0, q.y))
		await world.get_tree().physics_frame
		await world.get_tree().physics_frame
		var rq := PhysicsRayQueryParameters3D.create(Vector3(q.x, deck + 10.0, q.y),
			Vector3(q.x, deck - 10.0, q.y), 4)
		var hit: Dictionary = space.intersect_ray(rq)
		tried += 1
		# and rounds and sight lines: through the deck is blocked, along the
		# top of it at a man's eye is not
		var dq: Vector2 = (pts[k + 1] - pts[k]).normalized()
		var along := Vector3(dq.x, 0.0, dq.y) * 6.0
		var on_top := Vector3(q.x, deck + 1.6, q.y)
		if Obstacles.segment(Vector3(q.x, deck + 8.0, q.y), Vector3(q.x, deck - 8.0, q.y)) >= 1.0:
			sight_bad += 1
			print("[spanbodies] deck at %s: a line straight through it was not stopped" % str(q.round()))
		elif Sim.roads.deck_segment(on_top - along, on_top + along) < 1.0:
			sight_bad += 1
			print("[spanbodies] deck at %s: a line along it at eye height was stopped" % str(q.round()))
		elif Sim.roads.deck_overlaps(Vector3(q.x, deck - Sim.roads.BRIDGE_STEP, q.y), 0.36, Sim.roads.BRIDGE_STEP + 0.1, 1.75):
			sight_bad += 1
			print("[spanbodies] deck at %s: a man standing on it counts as inside it" % str(q.round()))
		elif not Sim.roads.deck_overlaps(Vector3(q.x, deck - 1.2, q.y), 0.36, Sim.roads.BRIDGE_STEP + 0.1, 1.75):
			sight_bad += 1
			print("[spanbodies] deck at %s: a man in the girder does not count as inside it" % str(q.round()))
		elif Obstacles.segment(Vector3(q.x, deck - 0.9, q.y),
				Vector3(q.x, deck - 0.9, q.y) + Vector3(dq.y, 0.0, -dq.x) * 30.0) >= 1.0:
			sight_bad += 1
			print("[spanbodies] deck at %s: a line from inside the girder was not stopped" % str(q.round()))
		if hit.is_empty():
			print("[spanbodies] deck at %s: nothing under the ray (%d spans live)" % [
				str(q.round()), obs.live_spans()])
			continue
		var off: float = absf((hit["position"] as Vector3).y - deck)
		worst = maxf(worst, off)
		if off < 0.25:
			landed += 1
		else:
			print("[spanbodies] deck at %s: hit %.2f m off the deck top" % [str(q.round()), off])
		if tried >= 20:
			break
	var routes := _span_routes()
	# and somewhere no bridge is near
	obs.pin(Vector3(1e6, 0.0, 1e6))
	await world.get_tree().physics_frame
	var far: int = obs.live_spans()
	obs.unpin()
	print("[spanbodies] RESULT: %s — %d of %d decks caught the ray, worst %.2f m off the top; %d span bodies live far from any bridge; %d decks wrong to rounds and sight" % [
		"ok" if tried > 0 and landed == tried and far == 0 and sight_bad == 0 \
			and routes.x > 0 and routes.y == 0 else "FAILED",
		landed, tried, worst, far, sight_bad])
	print("[spanbodies] routes: %d asked, %d walk a man into a deck" % [routes.x, routes.y])
	world.get_tree().quit()
#endregion


## Map-wide foot routes round the bridges: along the top, across underneath
## and from underneath up onto it. Does any of them walk a man into a deck --
## the girder where it comes down to the bank? [asked, bad].
func _span_routes() -> Vector2i:
	var asked := 0
	var bad := 0
	for br in Sim.roads.road_bridges:
		var pts: PackedVector2Array = br.get("pts", PackedVector2Array())
		var ys: PackedFloat32Array = br.get("ys", PackedFloat32Array())
		if pts.size() < 3 or ys.size() != pts.size():
			continue
		var top := func(st: int) -> Vector3:
			return Vector3(pts[st].x, ys[st] - Sim.planet_drop(pts[st].x, pts[st].y), pts[st].y)
		var n: int = pts.size()
		var k: int = int(n / 2.0) - 1
		var mid2: Vector2 = (pts[k] + pts[k + 1]) * 0.5
		var dq: Vector2 = (pts[k + 1] - pts[k]).normalized()
		var side := Vector2(dq.y, -dq.x)
		var legs: Array = []
		# along the top, end to end
		legs.append([top.call(1), top.call(n - 2), "along"])
		# across underneath, where there is dry ground to cross
		var l2: Vector2 = mid2 - side * 30.0
		var r2: Vector2 = mid2 + side * 30.0
		var under_ok := true
		for q2 in [l2, mid2, r2]:
			var g: float = Sim.height_at(q2.x, q2.y)
			if g < Sim.sea_at(q2.x, q2.y) + 0.5:
				under_ok = false
		if under_ok:
			legs.append([Vector3(l2.x, Sim.height_at(l2.x, l2.y), l2.y),
				Vector3(r2.x, Sim.height_at(r2.x, r2.y), r2.y), "under"])
			legs.append([Vector3(mid2.x, Sim.height_at(mid2.x, mid2.y), mid2.y),
				top.call(1), "up onto"])
		for leg in legs:
			var a: Vector3 = leg[0]
			var b: Vector3 = leg[1]
			var route: PackedVector3Array = Sim.native.nav_ground_now(0, a, b)
			asked += 1
			var walk := PackedVector3Array([a])
			walk.append_array(route)
			var hit := Vector3.INF
			# his feet, carried along as he walks: onto a deck within a step
			# of them, off the edge of one down to the ground
			var feet: float = a.y
			for i in walk.size() - 1:
				var p0: Vector3 = walk[i]
				var p1: Vector3 = walk[i + 1]
				var steps: int = maxi(int(p0.distance_to(p1)), 1)
				for s in steps + 1:
					var t: float = float(s) / float(steps)
					var x: float = lerpf(p0.x, p1.x, t)
					var z: float = lerpf(p0.z, p1.z, t)
					var y: float = maxf(Sim.height_at(x, z), Sim.roads.bridge_floor(x, z, feet))
					feet = y
					if Sim.roads.deck_overlaps(Vector3(x, y, z), 0.36,
							Sim.roads.BRIDGE_STEP + 0.1, 1.75):
						hit = Vector3(x, y, z)
						break
				if hit != Vector3.INF:
					break
			# and he got there: to the goal, at its height -- on the deck,
			# for a route onto it, not on the ground under it
			var last_p: Vector3 = walk[walk.size() - 1]
			if hit == Vector3.INF and (Vector2(last_p.x - b.x, last_p.z - b.z).length() > 6.0
					or absf(feet - b.y) > 1.5):
				bad += 1
				print("[spanbodies] route %s the deck at %s: ends at %s, feet %.1f, for %s" % [
					leg[2], str(mid2.round()), str(last_p.round()), feet, str(b.round())])
			if hit != Vector3.INF:
				bad += 1
				print("[spanbodies] route %s the deck at %s: into the deck at %s" % [
					leg[2], str(mid2.round()), str(hit.round())])
				if OS.get_cmdline_user_args().has("--spanverbose"):
					var deck_y: float = Sim.roads.bridge_floor(hit.x, hit.z, 1e6)
					print("[spanbodies]   ground %.2f, deck top %.2f there; from %s to %s" % [
						Sim.height_at(hit.x, hit.z), deck_y, str(a.round()), str(b.round())])
					for w in walk:
						var wq: Vector3 = w
						print("[spanbodies]     %s  ground %.2f  deck %.2f" % [str(wq.round()),
							Sim.height_at(wq.x, wq.z), Sim.roads.bridge_floor(wq.x, wq.z, 1e6)])
	return Vector2i(asked, bad)

#region --bridgedrive
## An AI tank sent across every road bridge: does it ride the deck or fall
## through it? --preset=free:f16 --bridgedrive
var _bridge_drive := false

func tick_bridge_drive() -> void:
	if _bridge_drive and world.running:
		_bridge_drive = false
		_run_bridge_drive()

func _run_bridge_drive() -> void:
	for i in 30:
		await world.get_tree().physics_frame
	var ok := 0
	var tried := 0
	for br in Sim.roads.road_bridges:
		var pts: PackedVector2Array = br["pts"]
		var ys: PackedFloat32Array = br["ys"]
		if pts.size() < 2:
			continue
		var a: Vector2 = pts[0]
		var b: Vector2 = pts[pts.size() - 1]
		var out_a: Vector2 = (a - pts[1]).normalized()
		var out_b: Vector2 = (b - pts[pts.size() - 2]).normalized()
		var start2: Vector2 = a + out_a * 45.0
		var goal2: Vector2 = b + out_b * 300.0
		var start := Vector3(start2.x, Sim.height_at(start2.x, start2.y), start2.y)
		var head: float = atan2(out_a.x, out_a.y)          # facing back along -out
		var t := world._spawn_tank(start, head, 0, "humvee")
		t.ai = true
		t.ai_goal = Vector3(goal2.x, Sim.height_at(goal2.x, goal2.y), goal2.y)
		tried += 1
		var mid: Vector2 = pts[int(pts.size() / 2.0)]
		var mid_deck: float = ys[int(ys.size() / 2.0)] - Sim.planet_drop(mid.x, mid.y)
		var crossed := false
		var fell := false
		var worst := 0.0
		for f in 60 * 90:
			await world.get_tree().physics_frame
			if not is_instance_valid(t):
				break
			var p: Vector3 = t.global_position
			if f % 300 == 0:
				print("[bridgedrive]   t=%ds at %s, %.0f m to go; speed %.1f throttle %.2f steer %+.2f brake %s; building %d; floor %.1f deck %.1f" % [
					int(f / 60.0), str(p.round()), Vector2(p.x, p.z).distance_to(goal2),
					t.speed, t.in_throttle, t.in_steer, str(t.in_brake),
					Obstacles.hit(p, t.hull_radius()), Sim.height_at(p.x, p.z),
					Sim.roads.bridge_floor(p.x, p.z, p.y)])
			var deck: float = Sim.roads.bridge_floor(p.x, p.z, p.y)
			var on_span: bool = Sim.height_at(p.x, p.z) < mid_deck - 4.0 \
				and Vector2(p.x, p.z).distance_to(mid) < a.distance_to(b) * 0.5
			if on_span:
				if deck < -1e8 or p.y < deck - 1.5:
					fell = true
					break
				worst = maxf(worst, absf(p.y - deck - t.rest_height()))
			# across: at the far abutment, still up at the deck's level
			if Vector2(p.x, p.z).distance_to(b) < 25.0:
				crossed = true
				break
		print("[bridgedrive] bridge %s -> %s (%.0f m, ground under the middle %.0f m below the deck): %s, rode the deck within %.2f m" % [
			str(a.round()), str(b.round()), a.distance_to(b),
			mid_deck - Sim.height_at(mid.x, mid.y),
			"FELL THROUGH" if fell else ("crossed" if crossed else "did not get across"), worst])
		if crossed and not fell:
			ok += 1
		if is_instance_valid(t):
			t.queue_free()
	print("[bridgedrive] RESULT: %s — %d of %d crossed" % ["ok" if ok == tried else "FAILED", ok, tried])
	world.get_tree().quit()
#endregion


#region --bridgefall
## Craters under a bridge: a forty at a pier's foot leaves it standing, a 105
## brings down the spans either side of it -- gone from what is stood on, drawn
## falling, and whatever was parked under them crushed -- and one at an
## abutment drops the end span. --preset=free:f16 --bridgefall
## (--bridgefallshot=DIR, windowed, for pictures)
var _bridge_fall := false
var _bridge_shot := ""

func tick_bridge_fall() -> void:
	if _bridge_fall and world.running:
		_bridge_fall = false
		_run_bridge_fall()

func _bf_snap(cam: Camera3D, at: Vector3, from: Vector3, name: String) -> void:
	if _bridge_shot == "" or cam == null:
		return
	if is_instance_valid(world.terrain) and world.terrain.has_method("paint_roads_now"):
		world.terrain.paint_roads_now(from)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	for k in 8:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_bridge_shot)
	world.get_viewport().get_texture().get_image().save_png(_bridge_shot.path_join(name + ".png"))

func _run_bridge_fall() -> void:
	for i in 30:
		await world.get_tree().physics_frame
	var sc: Scenery = Scenery.current
	var bad: Array = []
	if sc == null:
		print("[bfall] RESULT: FAILED -- no scenery")
		return
	var piers := 0
	for s0 in sc._bridge_supports:
		if s0["pier"] != null:
			piers += 1
	print("[bfall] %d bridges, %d spans drawn, %d supports (%d piers)" % [
		Sim.roads.road_bridges.size(), sc._bridge_spans.size(), sc._bridge_supports.size(), piers])
	# the tallest pier with a span on each side
	var pick: Dictionary = {}
	var best := -1.0
	for s1 in sc._bridge_supports:
		if s1["pier"] == null:
			continue
		var pm: MeshInstance3D = s1["pier"]
		var tall: float = pm.get_aabb().size.y
		if tall > best and tall < 60.0:
			best = tall
			pick = s1
	if pick.is_empty():
		print("[bfall] RESULT: FAILED -- no pier")
		return
	var bi: int = pick["bi"]
	var k: int = pick["k"]
	var br: Dictionary = Sim.roads.road_bridges[bi]
	var pts: PackedVector2Array = br["pts"]
	var ys: PackedFloat32Array = br["ys"]
	var q: Vector2 = pts[k]
	var foot := Vector3(q.x, Sim.height_at(q.x, q.y), q.y)
	var deck_y: float = ys[k] - Sim.planet_drop(q.x, q.y)
	var mids: Array = []
	for nb in [k - 1, k]:
		if nb >= 0 and nb + 1 < pts.size():
			var m2: Vector2 = (pts[nb] + pts[nb + 1]) * 0.5
			mids.append(m2)
	var cam: Camera3D = null
	if _bridge_shot != "":
		cam = Camera3D.new()
		cam.far = 20000.0
		world.add_child(cam)
		cam.current = true
	var along: Vector2 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
	var side3 := Vector3(-along.y, 0.0, along.x)
	var view_at := Vector3(q.x, (foot.y + deck_y) * 0.5, q.y)
	var view_from: Vector3 = view_at + side3 * 140.0 + Vector3(0.0, 25.0, 0.0)
	view_from.y = maxf(view_from.y, Sim.height_at(view_from.x, view_from.z) + 10.0)
	var obs: Obstacles = world.obstacles
	obs.pin(view_at)
	await _bf_snap(cam, view_at, view_from, "bfall_before")
	var floors_before: Array = []
	for m3 in mids:
		floors_before.append(Sim.roads.bridge_floor((m3 as Vector2).x, (m3 as Vector2).y, deck_y + 1.0))
	print("[bfall] pier at station %d of bridge %d: %.0f m tall, deck %.1f m up; deck under the spans either side %s" % [
		k, bi, best, deck_y - foot.y, str(floors_before)])
	# 1. a forty at its foot: a hole, and the bridge stands
	Effects.explosion(world, foot + Vector3(0.6, 0.3, 0.0), 9.0, false, true, 2.25)
	await world.get_tree().process_frame
	print("[bfall] a forty at its foot: dip %.2f m, pier %s" % [Craters.dip(q.x, q.y),
		"DOWN" if bool(pick["down"]) else "standing"])
	if bool(pick["down"]):
		bad.append("a forty dropped a pier")
	# a vehicle parked under the span on one side
	var under: Vector2 = mids[0] if not mids.is_empty() else q
	var tank: Node = world._spawn_tank(Vector3(under.x, Sim.height_at(under.x, under.y), under.y), 0.0, 1, "humvee")
	var tank_dead := [false]
	if tank.has_signal("died"):
		tank.connect("died", func(_a = null, _b = null) -> void: tank_dead[0] = true)
	var tank_id: int = tank.get_instance_id()
	for i in 30:
		await world.get_tree().physics_frame
	# 2. a 105 at its foot
	Effects.explosion(world, foot + Vector3(0.0, 0.3, 0.0), 22.0, false, true, 5.5)
	await world.get_tree().process_frame
	var falls: int = world.get_tree().get_nodes_in_group("rubble").filter(
		func(n: Node) -> bool: return n is BridgeFall).size()
	var down_spans := 0
	for sp in sc._bridge_spans:
		if bool(sp["down"]) and int(sp["bi"]) == bi:
			down_spans += 1
	var floors_after: Array = []
	for m4 in mids:
		floors_after.append(Sim.roads.bridge_floor((m4 as Vector2).x, (m4 as Vector2).y, deck_y + 1.0))
	print("[bfall] a 105 at its foot: dip %.2f m, pier %s, %d spans down, %d falling; deck either side now %s" % [
		Craters.dip(q.x, q.y), "DOWN" if bool(pick["down"]) else "standing", down_spans, falls, str(floors_after)])
	if not bool(pick["down"]):
		bad.append("a 105 left the pier standing")
	if down_spans < mini(2, mids.size()):
		bad.append("spans either side still up")
	for f in floors_after:
		if float(f) > -1e8:
			bad.append("still a deck to stand on")
	if falls == 0:
		bad.append("nothing drawn falling")
	var blast_killed: bool = bool(tank_dead[0]) or not is_instance_valid(instance_from_id(tank_id)) \
		or (tank.has_method("is_alive") and not tank.is_alive())
	if blast_killed:
		print("[bfall] (the vehicle %.0f m off was killed by the blast itself)" % under.distance_to(q))
	await _bf_snap(cam, view_at, view_from, "bfall_falling")
	for i in Engine.physics_ticks_per_second * 8:
		await world.get_tree().physics_frame
	var landed := 0
	for n in world.get_tree().get_nodes_in_group("rubble"):
		if n is BridgeFall and (n as BridgeFall)._landed:
			landed += 1
	var crushed: bool = bool(tank_dead[0]) or not is_instance_valid(instance_from_id(tank_id)) \
		or (tank.has_method("is_alive") and not tank.is_alive())
	print("[bfall] 8 s on: %d of %d spans down on the ground; the vehicle under it %s" % [
		landed, falls, "CRUSHED" if crushed else "untouched"])
	if landed < falls:
		bad.append("spans still in the air")
	if not crushed:
		bad.append("vehicle under the span untouched")
	await _bf_snap(cam, view_at, view_from, "bfall_down")
	# 3. an abutment: the end span of another bridge
	var end_sup: Dictionary = {}
	for s2 in sc._bridge_supports:
		if s2["pier"] == null and int(s2["bi"]) != bi and not bool(s2["down"]):
			var p2: PackedVector2Array = Sim.roads.road_bridges[int(s2["bi"])]["pts"]
			if p2.size() >= 3:
				end_sup = s2
				break
	if not end_sup.is_empty():
		var p3: PackedVector2Array = Sim.roads.road_bridges[int(end_sup["bi"])]["pts"]
		var e: Vector2 = p3[int(end_sup["k"])]
		Effects.explosion(world, Vector3(e.x, Sim.height_at(e.x, e.y) + 0.3, e.y), 22.0, false, true, 5.5)
		await world.get_tree().process_frame
		var end_down := 0
		for sp2 in sc._bridge_spans:
			if bool(sp2["down"]) and int(sp2["bi"]) == int(end_sup["bi"]):
				end_down += 1
		print("[bfall] a 105 at an abutment of bridge %d: dip %.2f m, abutment %s, %d span(s) down" % [
			int(end_sup["bi"]), Craters.dip(e.x, e.y), "DOWN" if bool(end_sup["down"]) else "standing", end_down])
		if end_down != 1:
			bad.append("abutment dropped %d spans" % end_down)
	if cam != null:
		cam.queue_free()
	obs.unpin()
	print("[bfall] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --navtest
## The route planner (`Nav`) on its own: a vehicle between two towns, a man
## across a town, a bridge crossing before and after the bridge is down, and an
## aeroplane over the hills round a threat. --preset=free:f16 --navtest
var _nav_test := false

func tick_nav_test() -> void:
	if _nav_test and world.running:
		_nav_test = false
		_run_nav_test()

## Ask and wait: the points, whether it got there, and how long it took.
func _nav_wait(who: int, a: Vector3, b: Vector3) -> Array:
	var box := [null, false]
	var t0 := Time.get_ticks_msec()
	Nav.current.route(who, a, b, func(pts: PackedVector3Array, ok: bool) -> void:
		box[0] = pts
		box[1] = ok)
	while box[0] == null and Time.get_ticks_msec() - t0 < 30000:
		await world.get_tree().process_frame
	return [box[0] if box[0] != null else PackedVector3Array(), box[1], Time.get_ticks_msec() - t0]

static func _len(pts: PackedVector3Array, from: Vector3) -> float:
	var l := 0.0
	var prev := from
	for p in pts:
		l += Vector2(p.x - prev.x, p.z - prev.z).length()
		prev = p
	return l

## Wet or built on, anywhere along the legs: how many points of the walk.
func _nav_faults(pts: PackedVector3Array, from: Vector3, who: int) -> Array:
	var wet := 0
	var built := 0
	var prev := from
	for p in pts:
		var run := Vector2(p.x - prev.x, p.z - prev.z).length()
		var n: int = maxi(1, int(run / 3.0))
		for k in n:
			var q: Vector3 = prev.lerp(p, float(k) / float(n))
			var deck: float = Sim.roads.bridge_floor(q.x, q.z, 1e6)
			var g: float = Sim.height_at(q.x, q.z)
			if deck < -1e8 and g < Sim.sea_at(q.x, q.z) + 0.1:
				wet += 1
			if deck < -1e8 and Obstacles.blocks(Vector3(q.x, g + 0.2, q.z), 0.3 if who == Nav.FOOT else 1.2) >= 0:
				built += 1
		prev = p
	return [wet, built]

func _run_nav_test() -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var bad: Array = []
	var sc: Scenery = Scenery.current
	# 1. wheels, town to town: the two furthest apart within 25 km
	var best := [-1, -1, 0.0]
	for i in sc.sites.size():
		for j in range(i + 1, sc.sites.size()):
			var d: float = (sc.sites[i]["c"] as Vector2).distance_to(sc.sites[j]["c"])
			if d < 25000.0 and d > float(best[2]):
				best = [i, j, d]
	if int(best[0]) >= 0:
		var c0: Vector2 = sc.sites[int(best[0])]["c"]
		var c1: Vector2 = sc.sites[int(best[1])]["c"]
		var a := Vector3(c0.x, Sim.height_at(c0.x, c0.y), c0.y)
		var b := Vector3(c1.x, Sim.height_at(c1.x, c1.y), c1.y)
		var r: Array = await _nav_wait(Nav.WHEELS, a, b)
		var pts: PackedVector3Array = r[0]
		var f: Array = _nav_faults(pts, a, Nav.WHEELS)
		var on_road := 0
		for p in pts:
			if Sim.roads.road_distance(p.x, p.z) < 12.0:
				on_road += 1
		print("[nav] wheels, town to town %.1f km apart: %s, %d points, %.1f km driven (%.2f of straight), %d of them on a road; %d ms; %d wet, %d built on" % [
			float(best[2]) * 0.001, "REACHED" if bool(r[1]) else "short", pts.size(), _len(pts, a) * 0.001,
			_len(pts, a) / float(best[2]), on_road, int(r[2]), int(f[0]), int(f[1])])
		if not bool(r[1]):
			bad.append("wheels did not get between towns")
		if int(f[0]) + int(f[1]) > 0:
			bad.append("wheels through water or buildings")
		# the same again: tiles kept, so it should be quicker
		var r2: Array = await _nav_wait(Nav.WHEELS, a, b)
		print("[nav]   asked again: %d ms" % int(r2[2]))
	# 2. foot, across the biggest town, through the blocks
	var big := 0
	for i in sc.sites.size():
		if float(sc.sites[i].get("r", 0.0)) > float(sc.sites[big].get("r", 0.0)):
			big = i
	var tc: Vector2 = sc.sites[big]["c"]
	var town_r: float = maxf(float(sc.sites[big].get("r", 300.0)), 200.0)
	var fa := Vector3(tc.x - town_r * 0.8, 0, tc.y - town_r * 0.6)
	var fb := Vector3(tc.x + town_r * 0.8, 0, tc.y + town_r * 0.6)
	fa.y = Sim.height_at(fa.x, fa.z)
	fb.y = Sim.height_at(fb.x, fb.z)
	var rf: Array = await _nav_wait(Nav.FOOT, fa, fb)
	var fp: PackedVector3Array = rf[0]
	var ff: Array = _nav_faults(fp, fa, Nav.FOOT)
	var straight_hits := 0
	for k in 100:
		var q: Vector3 = fa.lerp(fb, k / 100.0)
		if Obstacles.blocks(Vector3(q.x, Sim.height_at(q.x, q.z) + 0.2, q.z), 0.3) >= 0:
			straight_hits += 1
	print("[nav] foot, across a town (%.0f m, the straight line through %d of 100 points of building): %s, %.0f m walked, %d ms; %d wet, %d built on" % [
		fa.distance_to(fb), straight_hits, "REACHED" if bool(rf[1]) else "short", _len(fp, fa), int(rf[2]), int(ff[0]), int(ff[1])])
	if not bool(rf[1]):
		bad.append("foot did not get across town")
	if int(ff[1]) > 2:
		bad.append("foot through buildings")
	# 3. a bridge: across, then with its middle span down
	var crossed_bi := -1
	for bi in Sim.roads.road_bridges.size():
		var bp: PackedVector2Array = Sim.roads.road_bridges[bi]["pts"]
		if bp.size() < 4:
			continue
		var e0: Vector2 = bp[0] + (bp[0] - bp[1]).normalized() * 150.0
		var e1: Vector2 = bp[bp.size() - 1] + (bp[bp.size() - 1] - bp[bp.size() - 2]).normalized() * 150.0
		var ba := Vector3(e0.x, Sim.height_at(e0.x, e0.y), e0.y)
		var bb := Vector3(e1.x, Sim.height_at(e1.x, e1.y), e1.y)
		var rb: Array = await _nav_wait(Nav.WHEELS, ba, bb)
		var on_deck := 0
		for p in (rb[0] as PackedVector3Array):
			if Sim.roads.bridge_floor(p.x, p.z, 1e6) > -1e8:
				on_deck += 1
		var direct: float = ba.distance_to(bb)
		print("[nav] bridge %d (%.0f m end to end): %s, %.0f m driven, %d points on the deck, %d ms" % [
			bi, direct, "REACHED" if bool(rb[1]) else "short", _len(rb[0], ba), on_deck, int(rb[2])])
		if on_deck == 0:
			continue
		crossed_bi = bi
		var mid: int = int(bp.size() / 2.0)
		Sim.roads.cut_deck(bi, mid - 1, mid)
		for k in 3:
			await world.get_tree().process_frame
		Nav.current._sync(true)
		await world.get_tree().create_timer(0.5).timeout
		var rc: Array = await _nav_wait(Nav.WHEELS, ba, bb)
		var crosses_gap := 0
		var gap_a: Vector2 = bp[mid - 1]
		var gap_b: Vector2 = bp[mid + 1]
		for p in (rc[0] as PackedVector3Array):
			if Sim.roads.seg_dist(Vector2(p.x, p.z), gap_a, gap_b) < 6.0:
				crosses_gap += 1
		var fc: Array = _nav_faults(rc[0], ba, Nav.WHEELS)
		print("[nav]   with its middle down: %s, %.0f m driven, %d points over the gap, %d wet, %d ms" % [
			"REACHED" if bool(rc[1]) else "short (no other way)", _len(rc[0], ba), crosses_gap, int(fc[0]), int(rc[2])])
		if crosses_gap > 0:
			bad.append("drove over a fallen span")
		Sim.roads.clear_cuts()
		break
	if crossed_bi < 0:
		bad.append("no bridge crossed")
	# 4. air, over the hills, round a threat on the straight line
	var aa := Vector3(-12000, 0, -9000)
	var ab := Vector3(14000, 0, 11000)
	aa.y = Sim.height_at(aa.x, aa.z) + 150.0
	ab.y = Sim.height_at(ab.x, ab.z) + 150.0
	var mid3: Vector3 = aa.lerp(ab, 0.5)
	var threats := PackedFloat32Array([mid3.x, mid3.z, 6000.0])
	var air_box := [null]
	var ta := Time.get_ticks_msec()
	Nav.current.air(aa, ab, 150.0, 0.12, threats, func(pts: PackedVector3Array, _ok: bool) -> void:
		air_box[0] = pts)
	while air_box[0] == null and Time.get_ticks_msec() - ta < 30000:
		await world.get_tree().process_frame
	var ap: PackedVector3Array = air_box[0] if air_box[0] != null else PackedVector3Array()
	var inside := 0
	var low := 0
	var lowest := INF
	var steep := 0.0
	for k in ap.size():
		var p: Vector3 = ap[k]
		if Vector2(p.x - mid3.x, p.z - mid3.z).length() < 6000.0:
			inside += 1
		if k > 0:
			var prev: Vector3 = ap[k - 1]
			var run: float = Vector2(p.x - prev.x, p.z - prev.z).length()
			steep = maxf(steep, absf(p.y - prev.y) / maxf(run, 1.0))
			for s in 5:
				var q: Vector3 = prev.lerp(p, s / 5.0)
				var clear: float = q.y - maxf(Sim.height_at(q.x, q.z), Sim.sea_at(q.x, q.z))
				lowest = minf(lowest, clear)
				if clear < 60.0:
					low += 1
	print("[nav] air, %.0f km with a 6 km threat on the straight line: %d points, %.1f km flown, %d inside the threat, lowest %.0f m over the ground, %d samples under 60 m, steepest %.2f; %d ms" % [
		aa.distance_to(ab) * 0.001, ap.size(), _len(ap, aa) * 0.001, inside, lowest, low, steep, Time.get_ticks_msec() - ta])
	if ap.is_empty() or inside > 0:
		bad.append("air route through the threat")
	if low > 0:
		bad.append("air route into the ground")
	print("[nav] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --navdrive
## AI vehicles sent town to town, three to nine kilometres, first on `Nav`
## routes and then the old way (straight at it, feeling round what is in
## front): how many get there, how long it takes, how long they spend stuck.
## --preset=free:f16 --navdrive  (run with --fixed-fps 60 to go faster than life)
var _nav_drive := false
var _nav_drive_modes: Array = [true, false]

func tick_nav_drive() -> void:
	if _nav_drive and world.running:
		_nav_drive = false
		_run_nav_drive()

func _run_nav_drive() -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var sc: Scenery = Scenery.current
	var pairs: Array = []
	for i in sc.sites.size():
		for j in sc.sites.size():
			if i == j:
				continue
			var d: float = (sc.sites[i]["c"] as Vector2).distance_to(sc.sites[j]["c"])
			if d > 2500.0 and d < 6000.0:
				pairs.append([i, j, d])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) < float(b[2]))
	var pick: Array = []
	for k in [0, int(pairs.size() / 3.0), int(pairs.size() * 2.0 / 3.0), pairs.size() - 1]:
		if k >= 0 and k < pairs.size():
			pick.append(pairs[k])
	var limit: float = 560.0
	var summary := {}
	for routed in _nav_drive_modes:
		var tanks: Array = []
		var starts: Array = []
		var goals: Array = []
		var k2 := 0
		for pr in pick:
			var a2: Vector2 = sc.sites[int(pr[0])]["c"]
			var b2: Vector2 = sc.sites[int(pr[1])]["c"]
			# out on the edge of the town, facing the other one, a little
			# apart so they do not drive into each other
			var dir: Vector2 = (b2 - a2).normalized()
			var s2: Vector2 = a2 + dir * 120.0 + Vector2(-dir.y, dir.x) * (float(k2) * 30.0)
			var start := Vector3(s2.x, Sim.height_at(s2.x, s2.y), s2.y)
			var goal := Vector3(b2.x, Sim.height_at(b2.x, b2.y), b2.y)
			var t: Tank = world._spawn_tank(start, atan2(-dir.x, -dir.y), 1, "humvee")
			t.ai = true
			t.nav_routes = routed
			t.ai_goal = goal
			tanks.append(t)
			starts.append(start)
			goals.append(goal)
			k2 += 1
		var arrived := []
		var stuck := []
		var best_left := []
		for t2 in tanks:
			arrived.append(-1.0)
			stuck.append(0.0)
			best_left.append(INF)
		var hz: float = float(Engine.physics_ticks_per_second)
		var steps: int = int(limit * hz)
		for f in steps:
			await world.get_tree().physics_frame
			if f % int(hz) != 0:
				continue
			for i2 in tanks.size():
				var tk: Tank = tanks[i2]
				if not is_instance_valid(tk) or float(arrived[i2]) >= 0.0:
					continue
				var left: float = Vector2(tk.global_position.x - goals[i2].x, tk.global_position.z - goals[i2].z).length()
				best_left[i2] = minf(best_left[i2], left)
				if left < 200.0:
					arrived[i2] = float(f) / hz
				if absf(tk.speed) < 0.8:
					stuck[i2] = float(stuck[i2]) + 1.0
			var all_in := true
			for v in arrived:
				if float(v) < 0.0:
					all_in = false
			if all_in:
				break
		var n_in := 0
		var tsum := 0.0
		var ssum := 0.0
		for i3 in tanks.size():
			var dist: float = Vector2(starts[i3].x - goals[i3].x, starts[i3].z - goals[i3].z).length()
			var tk3: Tank = tanks[i3]
			print("[navdrive] %s: %.1f km, %s, %.0f s still, closest %.0f m%s" % [
				"routed" if routed else "straight", dist * 0.001,
				("in after %.0f s" % float(arrived[i3])) if float(arrived[i3]) >= 0.0 else "NOT in",
				float(stuck[i3]), float(best_left[i3]),
				(", %d routes" % tk3.routes_got) if is_instance_valid(tk3) else ""])
			if float(arrived[i3]) >= 0.0:
				n_in += 1
				tsum += float(arrived[i3])
			ssum += float(stuck[i3])
		summary[routed] = [n_in, tanks.size(), tsum / maxf(n_in, 1), ssum]
		for t4 in tanks:
			if is_instance_valid(t4):
				t4.queue_free()
		for i in 10:
			await world.get_tree().physics_frame
	if summary.size() < 2:
		var only: Array = summary.values()[0]
		print("[navdrive] %d of %d in (mean %.0f s, %.0f s still)" % [only[0], only[1], only[2], only[3]])
		return
	var r: Array = summary[true]
	var s3: Array = summary[false]
	print("[navdrive] routed %d of %d in (mean %.0f s, %.0f s still); straight %d of %d in (mean %.0f s, %.0f s still)" % [
		r[0], r[1], r[2], r[3], s3[0], s3[1], s3[2], s3[3]])
	print("[navdrive] RESULT: %s" % ("ok" if int(r[0]) >= int(s3[0]) and int(r[0]) * 2 >= int(r[1]) else "FAILED"))
#endregion


#region --navfly
## A gunship sent in low eight kilometres, with a hostile shoulder-launcher
## post (3 km reach, held silent) sitting on the straight line: how long it
## spends inside that reach, how low it gets over the ground, and whether it
## gets there. --preset=free:f16 --navfly
var _nav_fly := false

func tick_nav_fly() -> void:
	if _nav_fly and world.running:
		_nav_fly = false
		_run_nav_fly()

func _run_nav_fly() -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var home := Vector3(4000, 0, 3000)
	home.y = Sim.height_at(home.x, home.z)
	var start := home + Vector3(-8000, 0, 0)
	var mp := GroundTarget.new()
	mp.team = 1
	mp.setup("manpads")
	world.add_child(mp)
	var mid := home.lerp(start, 0.5)
	mp.global_position = Vector3(mid.x, Sim.height_at(mid.x, mid.z), mid.z)
	mp.process_mode = Node.PROCESS_MODE_DISABLED
	# disabled nodes still count as present for the threat list
	var h := AIHeli.new()
	h.setup("ah64")
	h.team = 0
	h.home = home
	h.patrol_t = 60.0
	world.add_child(h)
	start.y = Sim.height_at(start.x, start.z) + AIHeli.NAP_AGL + 20.0
	h.global_transform = Transform3D(Basis.looking_at(Vector3(1, 0, 0), Vector3.UP), start)
	h.linear_velocity = Vector3(50, 0, 0)
	h.inbound = true
	var inside := 0.0
	var lowest := INF
	var t_in := -1.0
	var hz: float = float(Engine.physics_ticks_per_second)
	for f in int(300 * hz):
		await world.get_tree().physics_frame
		if not is_instance_valid(h):
			break
		var p := h.global_position
		if Vector2(p.x - mid.x, p.z - mid.z).length() < 3000.0:
			inside += 1.0 / hz
		if f > int(5 * hz):
			lowest = minf(lowest, p.y - Sim.height_at(p.x, p.z))
		if not h.inbound:
			t_in = float(f) / hz
			break
	var alive: bool = is_instance_valid(h) and h.is_alive()
	print("[navfly] gunship 8 km in, a 3 km threat on the line: %s, %.0f s inside its reach (straight in it is about %.0f s), lowest %.1f m over the ground, %d routes" % [
		("on station after %.0f s" % t_in) if t_in >= 0.0 else "NOT on station", inside, 6000.0 / 58.0,
		lowest, h.leg.got if is_instance_valid(h) else -1])
	var ok: bool = alive and t_in >= 0.0 and inside < 6000.0 / 58.0 * 0.8 and lowest > 8.0
	print("[navfly] RESULT: %s" % ("ok" if ok else "FAILED"))
#endregion


#region --craneprobe
## Which town the street fight is in, and whether its building site got the
## tower crane. --preset=cqb:foot --cqbtown=N --craneprobe
var _crane_probe := false

func tick_crane_probe() -> void:
	if not _crane_probe or not world.running or world.cqb == null:
		return
	if not world.cqb.get("ready_done") and world.cqb.crane_at == Vector3.INF and Engine.get_physics_frames() < 3000:
		return
	_crane_probe = false
	var sites: Array = Scenery.current.sites
	var t: Dictionary = sites[clampi(CqbMatch.town, 0, sites.size() - 1)]
	print("[crane] town %d of %d: %s (r %.0f m): crane %s" % [CqbMatch.town, sites.size(),
		String(t.get("name", "?")), float(t["r"]),
		"YES" if world.cqb.crane_at != Vector3.INF else "no"])
	world.get_tree().quit()
#endregion


#region --densetest
## The near country (`Undergrowth`): an eye taken low across open country,
## how much stands round it, what it costs to lay out, and whether anything
## stands where it should not. --preset=free:f16 --densetest
## (--denseshot=DIR, windowed: the same ground with and without it)
var _dense_test := false
var _dense_shot := ""

func tick_dense_test() -> void:
	if _dense_test and world.running:
		_dense_test = false
		_run_dense_test()

## Somewhere well out in the country: dry, off the roads, clear of every town.
func _dense_spot() -> Vector3:
	var sc: Scenery = Scenery.current
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 4000:
		var x := rng.randf_range(-15000, 15000)
		var z := rng.randf_range(-15000, 15000)
		var y: float = Sim.height_at(x, z)
		if y < Sim.sea_at(x, z) + 20.0 or Sim.roads.road_distance(x, z) < 300.0:
			continue
		var clear := true
		for s in sc.sites:
			if Vector2(x, z).distance_to(s["c"]) < float(s["r"]) + 2500.0:
				clear = false
		var fd: float = INF
		for f in Sim.fields:
			fd = minf(fd, Vector2(x, z).distance_to(f["at"]))
		if fd < 4000.0:
			clear = false
		var biome := Sim.biomes.kind(x, z, y, Sim.normal_at(x, z).y)
		if clear and (biome == "forest" or biome == "grass"):
			return Vector3(x, y, z)
	return Vector3(6000, Sim.height_at(6000, 6000), 6000)

func _run_dense_test() -> void:
	for i in 60:
		await world.get_tree().process_frame
	var ug: Undergrowth = Undergrowth.current
	if ug == null:
		print("[dense] RESULT: FAILED -- no Undergrowth")
		return
	ug.enabled = false
	var bad: Array = []
	var start := _dense_spot()
	var heading := Vector3(1, 0, 0.3).normalized()
	# the eye low over it, going along at 250 m/s for twelve seconds
	var worst := 0.0
	var t_last := Time.get_ticks_usec()
	for f in 720:
		var eye: Vector3 = start + heading * 250.0 * (f / 60.0)
		eye.y = Sim.height_at(eye.x, eye.z) + 60.0
		if f % 15 == 0 and not OS.get_cmdline_user_args().has("--densebase"):
			ug._scan(eye)
		await world.get_tree().process_frame
		var now := Time.get_ticks_usec()
		if f > 30:
			worst = maxf(worst, (now - t_last) * 0.001)
		t_last = now
	# and let it finish where it stopped
	var end_eye: Vector3 = start + heading * 3000.0
	end_eye.y = Sim.height_at(end_eye.x, end_eye.z) + 60.0
	ug._scan(end_eye)
	var t_wait := Time.get_ticks_msec()
	while ug.busy() and Time.get_ticks_msec() - t_wait < 20000:
		await world.get_tree().process_frame
	ug._scan(end_eye)
	while ug.busy() and Time.get_ticks_msec() - t_wait < 20000:
		await world.get_tree().process_frame
	var lay: Array = ug.lay_ms.duplicate()
	lay.sort()
	var place: Array = ug.place_us.duplicate()
	place.sort()
	# within 1 km and 3 km of the eye, against the world's own scatter there
	var near1 := 0
	var near3 := 0
	var on_road := 0
	var wet := 0
	var on_field := 0
	var in_town := 0
	for key in ug._tiles:
		for p in (ug._tiles[key]["pts"] as PackedVector2Array):
			var d: float = p.distance_to(Vector2(end_eye.x, end_eye.z))
			if d < 1000.0:
				near1 += 1
			if d < 3000.0:
				near3 += 1
			if Sim.roads.road_distance(p.x, p.y) < 4.0:
				on_road += 1
			if Sim.height_at(p.x, p.y) < Sim.sea_at(p.x, p.y) + 0.5:
				wet += 1
			if Sim.on_runway(p.x, p.y):
				on_field += 1
			for s in Scenery.current.sites:
				if p.distance_to(s["c"]) < float(s["r"]) * 0.8:
					in_town += 1
	var old3 := 0
	for ch in world.scenery.get_children():
		if world.scenery._nature_xf.has(ch):
			for t in (world.scenery._nature_xf[ch] as Array):
				var o: Vector3 = (t as Transform3D).origin
				if Vector2(o.x - end_eye.x, o.z - end_eye.z).length() < 3000.0 and (t as Transform3D).basis.get_scale().x > 0.01:
					old3 += 1
	print("[dense] eye 60 m up, 3 km across open country at 250 m/s: worst frame %.1f ms" % worst)
	print("[dense]   %d tiles, %d standing; within 1 km %d, within 3 km %d (the world's own scatter has %d within 3 km)" % [
		ug.tile_count(), ug.standing, near1, near3, old3])
	if lay.size() > 0:
		print("[dense]   a tile laid out on a worker in %.1f ms median, %.1f worst; handed over on the main thread in %.2f ms median, %.2f worst" % [
			float(lay[int(lay.size() * 0.5)]), float(lay[lay.size() - 1]),
			float(place[int(place.size() * 0.5)]) * 0.001, float(place[place.size() - 1]) * 0.001])
	print("[dense]   standing where it should not: %d on roads, %d in water, %d on runways, %d in towns" % [
		on_road, wet, on_field, in_town])
	if near3 < old3 * 5:
		bad.append("not much denser")
	if on_road + wet + on_field + in_town > 0:
		bad.append("standing where it should not")
	if place.size() > 0 and float(place[place.size() - 1]) > 8000.0:
		bad.append("main thread hand-over too slow")
	# a crater in the middle of it
	var hole := end_eye + heading * 120.0
	hole.y = Sim.height_at(hole.x, hole.z)
	var before := 0
	for key in ug._tiles:
		for p in (ug._tiles[key]["pts"] as PackedVector2Array):
			if p.distance_to(Vector2(hole.x, hole.z)) < 20.0:
				before += 1
	Craters.dig(hole, 20.0, 6.0)
	var t2 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t2 < 500 or (ug.busy() and Time.get_ticks_msec() - t2 < 10000):
		await world.get_tree().process_frame
	var after := 0
	for key in ug._tiles:
		for p in (ug._tiles[key]["pts"] as PackedVector2Array):
			if p.distance_to(Vector2(hole.x, hole.z)) < 20.0:
				after += 1
	# and dropped and laid out again: still not there
	ug.recharted()
	ug._scan(end_eye)
	var t3 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t3 < 300 or (ug.busy() and Time.get_ticks_msec() - t3 < 20000):
		await world.get_tree().process_frame
	var again := 0
	for key in ug._tiles:
		for p in (ug._tiles[key]["pts"] as PackedVector2Array):
			if p.distance_to(Vector2(hole.x, hole.z)) < 20.0:
				again += 1
	print("[dense]   a crater 20 m across the middle of it: %d standing in it before, %d after, %d laid out again" % [before, after, again])
	if after > 0 or again > 0:
		bad.append("standing in a crater")
	if _dense_shot != "":
		await _dense_photos(end_eye, heading)
	print("[dense] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))

func _dense_photos(eye: Vector3, heading: Vector3) -> void:
	DirAccess.make_dir_recursive_absolute(_dense_shot)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.far = 30000.0
	var at := eye - heading * 600.0
	at.y = Sim.height_at(at.x, at.z) + 90.0
	var look := at + heading * 1000.0
	look.y = Sim.height_at(look.x, look.z)
	cam.global_transform = Transform3D(Basis.looking_at(look - at, Vector3.UP), at)
	cam.make_current()
	for k in 2:
		Undergrowth.current.visible = k == 0
		for i in 20:
			await world.get_tree().process_frame
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/dense_%s.png" % [_dense_shot, "on" if k == 0 else "off"])
	Undergrowth.current.visible = true
	cam.queue_free()
#endregion


#region --roadclear
## Nothing standing on a road: every tree, rock and bush the world scattered,
## and every solid box out in the country, against the drawn network --
## carriageway, kerbs and the stretches up onto bridges and into tunnels.
## --preset=free:f16 --roadclear
var _road_clear := false

func tick_road_clear() -> void:
	if _road_clear and world.running:
		_road_clear = false
		_run_road_clear()

func _run_road_clear() -> void:
	for i in 30:
		await world.get_tree().process_frame
	var sc: Scenery = world.scenery
	var by_kind := {}
	var total := 0
	var pts := PackedVector2Array()
	var names: Array = []
	for ch in sc.get_children():
		if not sc._nature_xf.has(ch):
			continue
		var kind: String = String(ch.name).get_slice("_", 0)
		for t in (sc._nature_xf[ch] as Array):
			var xf: Transform3D = t
			if xf.basis.get_scale().x < 0.01:
				continue
			var w: Vector3 = Sim.boot_to_world(xf.origin)
			pts.append(Vector2(w.x, w.z))
			names.append([kind, xf.basis.get_scale().x])
	var d: PackedFloat32Array = Sim.roads.road_distances(pts)
	for k in pts.size():
		total += 1
		var crown: float = float(Scenery.SCAT_CROWN.get(names[k][0], 2.0)) * float(names[k][1])
		# the trunk on the carriageway, or the crown over it
		if d[k] < Sim.roads.ROAD_HALF + crown * 0.5:
			by_kind[names[k][0]] = int(by_kind.get(names[k][0], 0)) + 1
	# the near layer, round a few spots along the roads
	var ug: Undergrowth = Undergrowth.current
	var ug_bad := 0
	var ug_n := 0
	if ug != null:
		ug.enabled = false
		var r: Array = Sim.roads.ROADS
		for k2 in 6:
			var leg: Array = r[int(k2 * r.size() / 6.0)]
			var mid: Vector2 = ((leg[0] as Vector2) + (leg[1] as Vector2)) * 0.5
			ug._scan(Vector3(mid.x, Sim.height_at(mid.x, mid.y) + 40.0, mid.y))
			var t0 := Time.get_ticks_msec()
			while (ug.busy() or Time.get_ticks_msec() - t0 < 200) and Time.get_ticks_msec() - t0 < 20000:
				await world.get_tree().process_frame
			ug._scan(Vector3(mid.x, Sim.height_at(mid.x, mid.y) + 40.0, mid.y))
			while ug.busy() and Time.get_ticks_msec() - t0 < 20000:
				await world.get_tree().process_frame
		var up := PackedVector2Array()
		for key in ug._tiles:
			up.append_array(ug._tiles[key]["pts"] as PackedVector2Array)
		var ud: PackedFloat32Array = Sim.roads.road_distances(up)
		ug_n = up.size()
		for k3 in ud.size():
			if ud[k3] < Sim.roads.ROAD_HALF + 1.0:
				ug_bad += 1
	# solid boxes out of town, standing on a carriageway
	var box_bad := {}
	var boxes := 0
	for id in Obstacles._dead.size():
		if Obstacles._dead[id] != 0:
			continue
		var b: int = id * Obstacles.STRIDE
		var c := Vector2(Obstacles._ent[b], Obstacles._ent[b + 2])
		# (nor what stands on a paved yard of its own beside one: `--waytest`)
		var inside: bool = sc.wayside.taken(c, 2.0)
		for s in sc.sites:
			if c.distance_to(s["c"]) < float(s["r"]) * 1.2:
				inside = true
				break
		if inside:
			continue
		boxes += 1
		var half: float = minf(Obstacles._ent[b + 3], Obstacles._ent[b + 5])
		if Sim.roads.road_distance(c.x, c.y) < Sim.roads.ROAD_HALF + half * 0.5:
			var key2 := "%.0fx%.0fx%.0f" % [Obstacles._ent[b + 3] * 2.0, Obstacles._ent[b + 4], Obstacles._ent[b + 5] * 2.0]
			box_bad[key2] = int(box_bad.get(key2, 0)) + 1
			var fd := INF
			for f in Sim.fields:
				fd = minf(fd, c.distance_to(f["at"]))
			print("[roadclear]   box %d %s at %s: %.0f m off the centreline, %.0f m from an airfield, heap %s" % [
				id, key2, str(c.round()), Sim.roads.road_distance(c.x, c.y), fd, str(Obstacles.is_rubble(id))])
	var nb := 0
	for v in box_bad.values():
		nb += int(v)
	print("[roadclear] the world's scatter: %d of %d on a road %s" % [
		by_kind.values().reduce(func(a, x): return a + int(x), 0), total, str(by_kind)])
	print("[roadclear] the near layer round six roads: %d of %d on a road" % [ug_bad, ug_n])
	print("[roadclear] solid boxes out of town: %d of %d on a road %s" % [nb, boxes, str(box_bad)])
	var ok: bool = by_kind.is_empty() and ug_bad == 0 and nb == 0
	print("[roadclear] RESULT: %s" % ("ok" if ok else "FAILED"))
#endregion


#region --waytest
## What stands beside the roads (`Wayside`). That the launch base is level, has a
## road to it and nothing growing round it, and that the stops keep off the towns
## and one another. Then at a petrol station: that its shop can be gone into, that
## a round past a pump leaves it alone and a few into it do not, and that nothing
## unseen is left there when it is taken down. At a service area: what a roof
## does without its columns, and a sign with a blast beside it. At one nobody is
## near: that a blast there is not lost. At the base: that a tank shot through
## goes up and sets off the next, and that the tower goes over.
## --jet=foot --preset=ramp --waytest
var _way_test := false
var _way_bad: PackedStringArray = []

func tick_way_test() -> void:
	if _way_test and world.running:
		_way_test = false
		_run_way_test()

func _way_say(ok: bool, what: String) -> void:
	print("[way] %s %s" % ["ok  " if ok else "BAD ", what])
	if not ok:
		_way_bad.append(what)

## Every box standing within `r` of `at`.
func _way_boxes(at: Vector3, r: float) -> Dictionary:
	var out := {}
	for id in Obstacles.ids_by(at, r):
		if not Obstacles.gone(id):
			out[id] = true
	return out

func _way_nearest(ws: Wayside, big: bool, from: float) -> int:
	var best := -1
	var bd := INF
	for i in ws.stops.size():
		var d: float = (ws.stops[i]["at"] as Vector2).length()
		if bool(ws.stops[i]["big"]) == big and d >= from and d < bd:
			bd = d
			best = i
	return best

func _run_way_test() -> void:
	var tree := world.get_tree()
	await tree.create_timer(2.0).timeout
	var ws: Wayside = world.scenery.wayside
	_way_plan(ws)
	await _way_pumps(ws)
	await _way_roof(ws)
	await _way_far(ws)
	if not ws.base.is_empty():
		await _way_base(ws)
	await _way_again(ws)
	print("[way] RESULT: %s" % ("PASS" if _way_bad.is_empty() else "FAIL -- " + "; ".join(_way_bad)))
	tree.quit()

## The next match, with a petrol station left standing from this one: its pumps are part of it.
func _way_again(ws: Wayside) -> void:
	var tree := world.get_tree()
	var ts: TownSet = world.street_fight.town_set(world.scenery.sites.size() + _way_nearest(ws, false, 4000.0), false)
	var had: int = ts.barrels.size()
	world._start("foot", String(Sim.mission))
	for k in 12:
		await tree.physics_frame
	var left := 0
	for b: Variant in ts.barrels if is_instance_valid(ts) else []:
		left += int(is_instance_valid(b))
	_way_say(had > 0 and left == had, "a match later one left as it was has %d of its %d pumps" % [left, had])

func _way_plan(ws: Wayside) -> void:
	_way_say(not ws.base.is_empty(), "there is a launch base")
	if not ws.base.is_empty():
		var off := 0.0
		for x: float in [-300.0, -150.0, 0.0, 150.0, 300.0]:
			for z: float in [-250.0, -120.0, 0.0, 120.0, 250.0]:
				var p: Vector2 = ws.base_at(x, z)
				off = maxf(off, absf(Sim.survey_height_at(p.x, p.y) - float(ws.base["y"])))
		_way_say(off < 0.35, "it is level, to %.2f m" % off)
		var line: PackedVector2Array = ws.base["road"]
		var on: Dictionary = ws._on_trunk(line[line.size() - 1])
		var long := 0.0
		var steep := 0.0
		for i in line.size() - 1:
			var run: float = line[i].distance_to(line[i + 1])
			long += run
			var a := Sim.survey_height_at(line[i].x, line[i].y)
			steep = maxf(steep, absf(Sim.survey_height_at(line[i + 1].x, line[i + 1].y) - a) / maxf(run, 1.0))
		_way_say(not on.is_empty() and (on["p"] as Vector2).distance_to(line[line.size() - 1]) < 1.0 and steep < 0.09,
			"%.0f m of road from its gate to the trunk road, nowhere steeper than %.1f in a hundred" % [long, steep * 100.0])
		var about := 0
		for b in world.scenery._breakable:
			for t: Transform3D in b["xforms"]:
				var p := Vector2(t.origin.x, t.origin.z)
				if p.distance_to(ws.base["c"]) < Wayside.BASE_CLEAR - 135.0 and not ws.in_base(p, 4.0):
					about += 1
		_way_say(about == 0, "%d things standing about in the clearing round it" % about)
	var near := INF
	var towns := 0
	for i in ws.stops.size():
		var c: Vector2 = ws.places[i]["c"]
		for k in i:
			near = minf(near, c.distance_to(ws.places[k]["c"]))
		for t in world.scenery.sites:
			towns += int(c.distance_to(t["c"]) < float(t["r"]))
	# its buildings clear of its streets, and the stops' of the road they are on
	var in_way := 0
	for s: Array in LaunchBase.STREETS:
		var street := Rect2(Vector2(s[0], s[1]), Vector2.ZERO).expand(Vector2(s[2], s[3])).grow(float(s[4]) + 1.0)
		for b: Array in LaunchBase.BLOCKS:
			in_way += int(street.intersects(Rect2(float(b[0]) - float(b[2]) * 0.5, float(b[1]) - float(b[3]) * 0.5, b[2], b[3])))
	for s: Dictionary in ws.stops:
		for b: Array in (Wayside.layout(s)["shops"] as Array):
			var on: Vector2 = Wayside.stop_at(s, (b[0] as Vector2).x, (b[0] as Vector2).y)
			in_way += int(on.distance_to(Sim.roads.nearest_trunk_many(PackedVector2Array([on]))[0]) < 9.0 + float(b[2]) * 0.5)
	_way_say(in_way == 0, "%d buildings in the way of a road" % in_way)
	_way_say(ws.stops.size() > 60 and near > 400.0 and towns == 0,
		"%d stops, the nearest two %.0f m apart, %d of them in a town" % [ws.stops.size(), near, towns])

func _way_up(ws: Wayside, i: int) -> WaySet:
	var xf: Transform3D = Wayside.stop_xf(ws.stops[i])
	world.crew.spawn_walker(xf * Vector3(-float(Wayside.plot(ws.stops[i])["len"]) * 0.5 - 60.0, 1.2, -14.0))
	world.player.active = false
	return world.street_fight.town_set(world.scenery.sites.size() + i, false) as WaySet

func _way_fire(from: Vector3, to: Vector3) -> void:
	Effects.bullet(world, from, (to - from).normalized() * 800.0, null, 26.0, 0, false, 0.2, 0.0, 0.1, "carbine")

func _way_pumps(ws: Wayside) -> void:
	var tree := world.get_tree()
	var i: int = _way_nearest(ws, false, 0.0)
	# as it was before anything stood there (it may have been near enough to)
	world.street_fight.drop_town_sets()
	await tree.physics_frame
	var c: Vector2 = ws.places[i]["c"]
	var mid := Vector3(c.x, Sim.height_at(c.x, c.y), c.y)
	var was: Dictionary = _way_boxes(mid, 70.0)
	var ts: WaySet = _way_up(ws, i)
	var lay: Dictionary = Wayside.layout(ws.stops[i])
	var pumps: Array = lay["canopies"][0][3]
	_way_say(ts != null and ts.roofs.size() == 1 and ts.barrels.size() == pumps.size() + 1,
		"a petrol station: %d pumps and the gas, %d roof, %d boxes" % [ts.barrels.size() - 1, ts.roofs.size(), ts._boxes.size()])
	for k in 12:
		ts.open_near(mid)
		await tree.physics_frame
	_way_say(ts._hollowed.size() == (lay["shops"] as Array).size(), "%d of its %d buildings can be gone into" % [
		ts._hollowed.size(), (lay["shops"] as Array).size()])
	var p: FuelPump = ts.barrels[0]
	var bs: Basis = p.global_transform.basis
	var at: Vector3 = p.global_position
	# from whichever side of it nothing is parked on
	var away: Vector3 = bs.z if Obstacles.segment(at + bs.z * 5.0, at + bs.z * 0.5) >= 1.0 else -bs.z
	for k in 6:
		_way_fire(at + bs.x * (p.size().x * 0.5 + 0.12) + away * 5.0, at + bs.x * (p.size().x * 0.5 + 0.12))
		await tree.create_timer(0.1).timeout
	_way_say(is_instance_valid(p) and not p.gone and p.hp >= float(FuelPump.HP["pump"]), "six rounds a hand's breadth past a pump leave it alone")
	var n := 0
	while n < 12 and is_instance_valid(p) and not p.gone:
		_way_fire(at + away * 5.0, at)
		n += 1
		await tree.create_timer(0.12).timeout
	_way_say(n >= 2 and n <= 6, "%d rounds into it and it goes up" % n)
	await tree.create_timer(4.0).timeout
	var left := 0
	for b: Variant in ts.barrels:
		left += int(is_instance_valid(b) and not (b as ExplosiveBarrel).gone)
	_way_say(left < ts.barrels.size() - 1, "%d of the %d are left after it" % [left, ts.barrels.size()])
	world.street_fight.drop_town_sets()
	world.scenery.mend()
	# (asked at once: somebody is standing there, and it will soon be put up again)
	await tree.physics_frame
	var now: Dictionary = _way_boxes(mid, 70.0)
	var more: PackedStringArray = []
	var into: Transform3D = Wayside.stop_xf(ws.stops[i]).affine_inverse()
	var pt: Dictionary = Wayside.plot(ws.stops[i])
	for id: int in now:
		# (the country's own rocks round it are put there as somebody comes near)
		var q: Vector3 = into * Obstacles.centre_of(id)
		if not was.has(id) and absf(q.x) < float(pt["len"]) * 0.5 and q.z > 8.0 and q.z < float(pt["out"]) + float(pt["half"]):
			var hv: Vector2 = Obstacles.half_of(id)
			more.append("%.1f by %.1f, %.1f high%s" % [hv.x * 2.0, hv.y * 2.0, Obstacles.height_of(id), ", a heap" if Obstacles.is_rubble(id) else ""])
	_way_say(more.is_empty(), "taken down, %d boxes stand there that did not before (%d did) %s" % [more.size(), was.size(), "; ".join(more)])

func _way_roof(ws: Wayside) -> void:
	var tree := world.get_tree()
	var i: int = _way_nearest(ws, true, 0.0)
	var ts: WaySet = _way_up(ws, i)
	var rf: Dictionary = ts.roofs[0]
	var cols: PackedInt32Array = rf["cols"]
	# all of them at one end, and as many more as it takes
	var order: Array = range(cols.size())
	order.sort_custom(func(a: int, b: int) -> bool: return (rf["at"][a] as Vector2).x < (rf["at"][b] as Vector2).x)
	var n := 0
	for k: int in order:
		if bool(rf["down"]):
			break
		ts._prop_hit(cols[k], Obstacles.centre_of(cols[k]) + Vector3(0, 1.4, 0), Vector3.RIGHT, 1600.0)
		n += 1
		await tree.physics_frame
	_way_say(bool(rf["down"]) and n < cols.size() and n * 2 >= cols.size(), "%d of its %d columns gone and the roof lets go" % [n, cols.size()])
	var t := 0.0
	while t < 8.0 and ts.get_node_or_null("RoofFalling") != null:
		await tree.create_timer(0.1).timeout
		t += 0.1
	await tree.create_timer(3.0 + 0.35 * float((rf["pumps"] as Array).size())).timeout
	var left := 0
	for k: int in rf["pumps"]:
		var b: Variant = ts.barrels[k]
		left += int(is_instance_valid(b) and not (b as ExplosiveBarrel).gone)
	var roof: Vector3 = rf["mesh"].global_position - Vector3(0, (rf["mid"] as Vector3).y, 0) if is_instance_valid(rf["mesh"]) else Vector3.ZERO
	_way_say(t > 0.4 and t < 6.0 and left == 0 and roof.y < 2.5, "down in %.1f s, its middle %.1f m up, %d pumps left under it" % [t, roof.y, left])
	var sign_at := Vector3.INF
	for id: int in ts._box_mesh:
		if String((ts._box_mesh[id] as Array)[1]).begins_with("m_sign"):
			sign_at = Obstacles.centre_of(id)
	var before: int = _way_toppling()
	if sign_at.is_finite():
		Effects.explosion(world, sign_at + Vector3(2.0, 1.0, 0), 8.0, false)
	await tree.create_timer(0.5).timeout
	_way_say(_way_toppling() > before, "a blast at its foot and the sign goes over")

func _way_toppling() -> int:
	var n := 0
	for r in world.get_tree().get_nodes_in_group("rubble"):
		n += int(r is Topple)
	return n

func _way_far(ws: Wayside) -> void:
	var tree := world.get_tree()
	var i: int = _way_nearest(ws, false, 7000.0)
	var lay: Dictionary = Wayside.layout(ws.stops[i])
	var p: Vector2 = lay["canopies"][0][3][0]
	var at: Vector3 = Wayside.stop_xf(ws.stops[i]) * Vector3(p.x, 1.0, p.y + 1.2)
	Effects.explosion(world, at, 9.0)
	var ts: WaySet = null
	for k in 60:
		await tree.create_timer(0.1).timeout
		for t in TownSet.live:
			if t is WaySet and (t as WaySet).way == i and not (t as WaySet).building:
				ts = t
		if ts != null:
			break
	await tree.create_timer(1.5).timeout
	var left := 0
	if ts != null:
		for b: Variant in ts.barrels:
			left += int(is_instance_valid(b) and not (b as ExplosiveBarrel).gone)
	_way_say(ts != null and left < ts.barrels.size(), "a rocket at one %.1f km away: %s" % [at.length() / 1000.0,
		"it stands there with %d of its %d pumps left" % [left, ts.barrels.size()] if ts != null else "nothing came of it"])

func _way_base(ws: Wayside) -> void:
	var tree := world.get_tree()
	var sc: Scenery = world.scenery
	var by: Vector2 = ws.base_at(0.0, 0.0)
	world.crew.spawn_walker(Vector3(by.x, Sim.height_at(by.x, by.y) + 1.2, by.y))
	var ts: WaySet = world.street_fight.town_set(sc.sites.size() + ws.stops.size(), false) as WaySet
	_way_say(ts != null and ts._boxes.size() > 60, "the base: %d boxes of what is about there" % (ts._boxes.size() if ts != null else 0))
	# the propellant: into one of the tanks until it goes
	var ids: Array = sc._tanks.keys()
	_way_say(ids.size() >= 6, "%d tanks of propellant" % ids.size())
	if not ids.is_empty():
		var id: int = ids[0]
		var at: Vector3 = Obstacles.centre_of(id) + Vector3(0, 2.0, 0)
		var n := 0
		while n < 40 and not Obstacles.gone(id):
			sc.furniture_shot(id, at, Vector3.RIGHT, 24.0 * 3.0)
			n += 1
		await tree.create_timer(5.0).timeout
		var gone := 0
		for k: int in ids:
			gone += int(Obstacles.gone(k))
		_way_say(n > 6 and n < 40 and gone >= 3, "one shot through after %d hits; %d of them have gone up five seconds on" % [n, gone])
	# and the tower
	var foot: Vector2 = ws.base_at(LaunchBase.ROCKET.x + LaunchBase.TOWER, LaunchBase.ROCKET.y)
	var there := Vector3(foot.x, Sim.height_at(foot.x, foot.y), foot.y)
	var tall := func() -> int:
		var high := 0
		for k in Obstacles.ids_by(there, 6.0):
			high += int(not Obstacles.gone(k) and Obstacles.height_of(k) > 40.0)
		return high
	var stood: int = tall.call()
	var before: int = _way_toppling()
	Effects.explosion(world, there + Vector3(-9.0, 2.0, 0), 30.0)
	await tree.create_timer(1.0).timeout
	_way_say(stood > 0 and tall.call() == 0 and _way_toppling() > before, "a bomb at the foot of the tower, and it goes over")
	# what it comes down on may go over in its turn
	var falling := 1
	var t := 1.0
	while falling > 0 and t < 24.0:
		await tree.create_timer(0.5).timeout
		t += 0.5
		falling = 0
		for r in tree.get_nodes_in_group("rubble"):
			falling += int(r is Topple and not (r as Topple)._down)
	_way_say(falling == 0, "%d things still falling %.0f seconds after" % [falling, t])
#endregion

#region --farblast
## What a burst does to a building nobody is near: a town kilometres from the
## eye, a different block of it for each of a bomb, a rocket, a tank shell and
## a cannon burst, and a tower with a bomb at its foot. The town is the one with
## the tallest block at least 1400 m off, or as many metres as it is given
## (=5000: past where any town's set is standing).
## --preset=free:f16 --farblast[=METRES]
var _far_blast := false
var _far_from := 1400.0

## The nearest city's streets from 700 and 2000 m, through a long lens, a
## picture of each (windowed): what stands in them has to be there. Counts the
## props too, and what a frame costs. --preset=free:f16 --farprops=DIR
var _far_props := ""

func _run_far_props(dir: String) -> void:
	await world.get_tree().create_timer(2.0).timeout
	var eye: Vector3 = world.get_viewport().get_camera_3d().global_position
	var at := Vector2.ZERO
	var bd := INF
	for st in world.scenery.sites:
		var d: float = (st["c"] as Vector2).distance_to(Vector2(eye.x, eye.z))
		if d < bd:
			bd = d
			at = st["c"]
	var c := Vector3(at.x, Sim.height_at(at.x, at.y), at.y)
	var cam := Camera3D.new()
	cam.far = 40000.0
	world.add_child(cam)
	if is_instance_valid(world.hud):
		world.hud.visible = false
	world.get_tree().process_frame.connect(func() -> void:
		if is_instance_valid(cam) and not cam.current:
			cam.current = true)
	for off in [2000.0, 700.0]:
		cam.fov = rad_to_deg(2.0 * atan(110.0 / off))
		cam.look_at_from_position(c + Vector3(off * 0.35, off * 0.8, off * 0.48), c, Vector3.UP)
		cam.current = true
		await world.get_tree().create_timer(9.0).timeout
		var n := 0
		for t in TownSet.live:
			if is_instance_valid(t) and (t as TownSet).centre.distance_to(at) < 10.0:
				n = (t as TownSet)._box_mesh.size()
		var f0: int = Time.get_ticks_usec()
		for k in 60:
			await world.get_tree().process_frame
		var ms: float = float(Time.get_ticks_usec() - f0) / 60000.0
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/props_%d.png" % [dir, int(off)])
		print("[farprops] from %d m: %d props standing, %.1f ms a frame, %d sets" % [int(off), n, ms, TownSet.live.size()])
	print("[farprops] RESULT: PASS -- pictures in %s" % dir)
	world.get_tree().quit()

## What a skyscraper stands up to: a hundred grenades round its foot and
## another forty among its columns, a guided missile, then charges until it
## goes; and the scaffold up a tall building when that comes down.
## --preset=cqb:foot --cqbtown=1 --supporttest
var _support := false

func _grenade(at: Vector3) -> void:
	Effects.explosion(world, at, 4.6, false)
	Effects.he_impact(world, at, 4.6 * 0.56)

func _run_support() -> void:
	var ts: TownSet = world.cqb.dressing
	var ok := true
	var best := -1
	for id in Obstacles.ids_in(ts.centre - Vector2(450, 450), ts.centre + Vector2(450, 450)):
		if Obstacles._squash.has(id) and Obstacles.height_of(id) > 100.0 \
				and (best < 0 or Obstacles.height_of(id) < Obstacles.height_of(best)):
			best = id
	var sh: BuildingShell = ts._open_for_blast(best) if best >= 0 else null
	if sh == null:
		print("[support] RESULT: FAIL -- no tower opened")
		world.get_tree().quit()
		return
	sh.finish_opening()
	var least := 99
	for s in sh.storeys:
		var n := 0
		for p in (s as Dictionary)["parts"]:
			n += 1 if String(p[4]) == "column" else 0
		least = mini(least, n)
	print("[support] %d storeys, %d built, at least %d columns on each" % [sh._plan_n, sh.storeys.size(), least])
	ok = ok and least >= 4
	var gy: float = sh._gfy + 1.5
	for i in 100:
		var a: float = TAU * float(i) / 50.0
		var e := Vector2(cos(a), sin(a))
		var k: float = minf(sh.half.x / maxf(absf(e.x), 0.01), sh.half.y / maxf(absf(e.y), 0.01))
		_grenade(sh.frame * Vector3(e.x * k, gy, e.y * k))
		if i % 10 == 0:
			await world.get_tree().physics_frame
	print("[support] 100 grenades round it: walls %.2f, columns %.2f, toppling %s" % [sh._walls_left(0), sh._column_up(0), sh._toppling])
	var cols: Array = []
	for p in (sh.storeys[0] as Dictionary)["parts"]:
		if String(p[4]) == "column":
			cols.append(p)
	for i in 40:
		_grenade(sh.frame * ((cols[i % cols.size()][1] as Vector3) + Vector3(0.7, 0.0, 0.0)))
	print("[support] 40 more against its columns: columns %.2f, toppling %s" % [sh._column_up(0), sh._toppling])
	Effects.explosion(world, sh.frame * Vector3(sh.half.x, gy, 0.0), 9.0)
	await world.get_tree().create_timer(1.0).timeout
	print("[support] and a missile: columns %.2f, toppling %s" % [sh._column_up(0), sh._toppling])
	ok = ok and not sh._toppling and not Obstacles.gone(best)
	var c4 := 0
	for p in cols:
		while bool(p[3]) and not sh._toppling and c4 < 60:
			Effects.explosion(world, sh.frame * ((p[1] as Vector3) + Vector3(0.6, -0.8, 0.0)), 6.5, true, false, 3.2)
			c4 += 1
	print("[support] down to %d charges of C4: columns %.2f, toppling %s" % [c4, sh._column_up(0), sh._toppling])
	ok = ok and sh._toppling
	# the scaffolding
	var seen := false
	for sc in ts.scaffolds.duplicate():
		var s2: BuildingShell = ts._open_for_blast(int(sc[5]))
		if s2 == null or s2 == sh or s2.came_down() or not s2.tall():
			continue
		s2.finish_opening()
		seen = true
		s2._topple(0)
		for i in 6:
			await world.get_tree().physics_frame
			await world.get_tree().process_frame
		var up: bool = ts.scaffolds.has(sc)
		print("[support] a scaffolded building of %.0f m going over: its scaffold %s" % [s2._block_h, "STILL UP" if up else "coming down with it"])
		ok = ok and not up and s2._toppling
		break
	if not seen:
		print("[support] no tall building with a scaffold to try")
		ok = false
	print("[support] RESULT: %s" % ("PASS" if ok else "FAIL"))
	world.get_tree().quit()

## A holed tower brought down onto a building beside it: the holes go over with
## it, it breaks across that building, and it goes into its debris rather than
## being swapped for it.
## --preset=cqb:foot --cqbtown=1 --fallshow[=DIR] (windowed for pictures)
var _fallshow := ""

func _run_fallshow(dir: String) -> void:
	var ts: TownSet = world.cqb.dressing
	var best: Array = []
	for id in Obstacles.ids_in(ts.centre - Vector2(600, 600), ts.centre + Vector2(600, 600)):
		var h: float = Obstacles.height_of(id)
		if not Obstacles._squash.has(id) or h < 70.0 or minf(Obstacles.half_of(id).x, Obstacles.half_of(id).y) < 8.0:
			continue
		var b := Basis(Vector3.UP, Obstacles.yaw_of(id))
		var c: Vector3 = Obstacles.centre_of(id)
		var hv: Vector2 = Obstacles.half_of(id)
		for face in ["x+", "x-", "z+", "z-"]:
			var fd: Vector3 = BuildingShell._FACE_DIR[face]
			var out: float = hv.x if absf(fd.x) > 0.5 else hv.y
			var to_w: Vector3 = b * fd
			for near_id in Obstacles.ids_in(Vector2(c.x - 110, c.z - 110), Vector2(c.x + 110, c.z + 110)):
				if near_id == id or not Obstacles._squash.has(near_id) or Obstacles.height_of(near_id) < 12.0 or Obstacles.height_of(near_id) > h * 0.45:
					continue
				var q: Vector3 = Obstacles.centre_of(near_id) - c
				var along: float = q.dot(to_w) - out
				if along < 22.0 or along > h * 0.6 or absf(q.dot(Vector3(to_w.z, 0, -to_w.x))) > 8.0:
					continue
				var score: float = Obstacles.height_of(near_id) - absf(along - h * 0.35) * 0.3
				if best.is_empty() or score > float(best[0]):
					best = [score, id, face, to_w, along, Obstacles.height_of(near_id)]
	var sh: BuildingShell = ts._open_for_blast(best[1]) if not best.is_empty() else null
	if sh == null:
		print("[fall] RESULT: FAIL -- no tower with a building beside it")
		world.get_tree().quit()
		return
	sh.finish_opening()
	var wd: Vector3 = best[3]
	var sidew := Vector3(wd.z, 0.0, -wd.x)
	var o: Vector3 = sh.frame.origin
	print("[fall] a %.0f m tower onto a %.0f m building %.0f m off" % [Obstacles.height_of(best[1]), best[5], best[4]])
	# holed on the side the camera is on
	var side_out: float = sh.half.y if absf((BuildingShell._FACE_DIR[best[2]] as Vector3).x) > 0.5 else sh.half.x
	for u in [-0.5, 0.0, 0.5]:
		sh.blast(o + sidew * side_out + wd * side_out * float(u) + Vector3(0, 8.0 + 4.0 * float(u), 0), 3.0)
	var cam := Camera3D.new()
	cam.far = 8000.0
	world.add_child(cam)
	if is_instance_valid(world.hud):
		world.hud.visible = false
	var tall: float = Obstacles.height_of(best[1])
	cam.look_at_from_position(o + sidew * tall * 1.15 + wd * tall * 0.3 + Vector3(0, tall * 0.5, 0),
		o + wd * tall * 0.4 + Vector3(0, tall * 0.28, 0), Vector3.UP)
	var shot := func(nm: String) -> void:
		if dir == "-":
			return
		cam.current = true
		for d in world.get_children():
			if d is CollapseDust:
				(d as Node3D).visible = false
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])
	for i in 40:
		cam.current = true
		await world.get_tree().process_frame
	await shot.call("a_before")
	var meshes: Array = []
	for st in sh.storeys:
		if is_instance_valid(st["mesh"]):
			meshes.append((st["mesh"] as MeshInstance3D).mesh)
	for p in (sh.storeys[0] as Dictionary)["parts"]:
		var mid: Vector3 = p[1]
		if String(p[4]) == "column" or String(p[4]) == "wall" and mid.dot(BuildingShell._FACE_DIR[best[2]]) > 1.0 and absf(mid.dot(sh.frame.basis.inverse() * sidew)) < side_out - 1.0:
			sh._kill_part(p)
	var worst := 0
	var t0: int = Time.get_ticks_usec()
	sh._settle()
	worst = Time.get_ticks_usec() - t0
	if not sh._toppling:
		print("[fall] RESULT: FAIL -- it did not go over")
		world.get_tree().quit()
		return
	var piece: TowerFall = sh._tower
	# (the one that failed is broken up where it was)
	var carried := 1
	for mv: Variant in piece._floors:
		carried += 1 if is_instance_valid(mv) and (mv as MeshInstance3D).mesh != null else 0
	var fallen: FallenRubble = piece.fallen
	var most := 1
	var tick := 0
	var n := 0
	var landed := -1
	# Whatever goes down goes down once: the tower was drawn whole again on its own heap, and so
	# was the block it had come down on, to sink into the ground a second time.
	var twice := [0]
	var once_only := func() -> void:
		var there := {}
		for b in world.get_children():
			if not (b is TowerFall.BlockFall):
				continue
			var spot: Vector3 = (b as Node3D).global_position.snapped(Vector3(4.0, 1000.0, 4.0))
			there[spot] = int(there.get(spot, 0)) + 1
			var again: bool = Vector2((b as Node3D).global_position.x - o.x, (b as Node3D).global_position.z - o.z).length() < 6.0
			if again or int(there[spot]) > 1:
				twice[0] = int(twice[0]) + 1
	world.get_tree().physics_frame.connect(once_only)
	while tick < 120 * 34 and is_instance_valid(piece):
		await world.get_tree().physics_frame
		if not is_instance_valid(piece):
			break
		if piece._done < 0.0:
			most = maxi(most, piece.lens.size())
		elif landed < 0:
			landed = tick
		if tick % 90 == 0 or (landed >= 0 and (tick - landed) % 60 == 0):
			await shot.call("b_%02d%s" % [n, "_down" if landed >= 0 else ""])
			n += 1
		tick += 1
	await world.get_tree().create_timer(0.5).timeout
	await shot.call("c_after")
	await world.get_tree().create_timer(1.5).timeout
	world.get_tree().physics_frame.disconnect(once_only)
	var heap := false
	for h in Scenery.Rubble.live:
		heap = heap or Vector2(h.global_position.x - o.x, h.global_position.z - o.z).length() < 3.0
	if int(twice[0]) > 0:
		print("[fall] shown coming down a second time, in %d ticks" % int(twice[0]))
	print("[fall] %d floors of %d went over as they were; it broke into %d; down in %.1f s, gone into its debris %.1f s after; %d slabs, its heap there %s; %.0f ms to start" % [
		carried, meshes.size(), most, landed / 120.0, (tick - landed) / 120.0, fallen.pieces.size(), heap, worst / 1000.0])
	print("[fall] RESULT: %s" % ("PASS" if carried == meshes.size() and carried > 1 and most > 1 and landed > 0 and int(twice[0]) == 0
		and not is_instance_valid(piece) and heap and fallen.pieces.size() > 0 else "FAIL"))
	world.get_tree().quit()

## What is left of a skyscraper, shot at: grenades and then missiles on its
## heap until that is gone, and grenades on a slab of it. What is drawn, what
## is solid and what is left are to go down together.
## --preset=cqb:foot --cqbtown=1 --rubbletest[=DIR] (windowed for pictures)
var _rubble := ""

func _run_rubble(dir: String) -> void:
	var ts: TownSet = world.cqb.dressing
	var best := -1
	for id in Obstacles.ids_in(ts.centre - Vector2(450, 450), ts.centre + Vector2(450, 450)):
		if Obstacles._squash.has(id) and Obstacles.height_of(id) > 100.0 \
				and (best < 0 or Obstacles.height_of(id) < Obstacles.height_of(best)):
			best = id
	var sh: BuildingShell = ts._open_for_blast(best) if best >= 0 else null
	if sh == null:
		print("[rubble] RESULT: FAIL -- no tower opened")
		world.get_tree().quit()
		return
	sh.finish_opening()
	var o: Vector3 = sh.frame.origin
	var fr: FallenRubble = null
	sh._topple(0)
	fr = sh._tower.fallen
	var heap: Scenery.Rubble = null
	for i in 60:
		await world.get_tree().create_timer(0.5).timeout
		for h in Scenery.Rubble.live:
			if Vector2(h.global_position.x - o.x, h.global_position.z - o.z).length() < 3.0:
				heap = h
		if heap != null:
			break
	if heap == null:
		print("[rubble] RESULT: FAIL -- it left no heap")
		world.get_tree().quit()
		return
	await world.get_tree().create_timer(2.0).timeout
	var cam := Camera3D.new()
	cam.far = 8000.0
	world.add_child(cam)
	cam.look_at_from_position(o + Vector3(-50.0, 34.0, -44.0), o + Vector3(0, 4.0, 0), Vector3.UP)
	var shot := func(nm: String) -> void:
		if dir == "-":
			return
		for i in 20:
			cam.current = true
			await world.get_tree().process_frame
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])
	await shot.call("heap_0")
	var ok := true
	var spot: Vector3 = o + Vector3(-7.0, 0.0, -7.0)
	var tops: Array = [Obstacles.top_at(spot.x, spot.z)]
	var worst := 0
	for i in 12:
		var t0: int = Time.get_ticks_usec()
		_grenade(Vector3(spot.x, Obstacles.top_at(spot.x, spot.z) + 0.1, spot.z))
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		await world.get_tree().physics_frame
		tops.append(Obstacles.top_at(spot.x, spot.z))
	print("[rubble] a heap %.0f m high over %.0f x %.0f; 12 grenades in one place took it from %.1f to %.1f m there, worst %.1f ms" % [
		heap._peak, heap._half.x * 2.0, heap._half.y * 2.0, float(tops[0]) - o.y, float(tops[-1]) - o.y, worst / 1000.0])
	ok = ok and float(tops[-1]) < float(tops[0]) - 3.0
	await world.get_tree().create_timer(1.5).timeout
	await shot.call("heap_1")
	# how far what is solid of the slabs stands clear of what is drawn of them
	if is_instance_valid(fr):
		var over := 0.0
		var was := 0.0
		var most := 0.0
		var count := 0
		for q in fr.pieces:
			var sz: Vector3 = q[1]
			var ids: Array = [int(q[3])] + fr._more.get(int(q[3]), [])
			var tops2: PackedFloat32Array = FallenRubble._tops[fr._shape_of(q)]
			var bq := Basis(Vector3.UP, float(q[2]))
			for i in 10:
				for j in 10:
					var w: Vector3 = (q[0] as Vector3) + bq * Vector3((i / 9.0 - 0.5) * sz.x * 0.999, 0.0, (j / 9.0 - 0.5) * sz.z * 0.999)
					var drawn: float = tops2[i * 10 + j] * sz.y
					var solid := 0.0
					for bid in ids:
						var l: Vector3 = Basis(Vector3.UP, Obstacles.yaw_of(bid)).inverse() * (w - Obstacles.centre_of(bid))
						var hv: Vector2 = Obstacles.half_of(bid)
						if absf(l.x) <= hv.x and absf(l.z) <= hv.y:
							solid = maxf(solid, Obstacles.height_of(bid))
					over += maxf(solid - drawn, 0.0)
					was += sz.y - drawn
					most = maxf(most, solid - drawn)
					count += 1
		print("[rubble] %d slabs: solid over what is drawn %.2f m on average, %.1f at most (as one box each %.2f m)" % [
			fr.pieces.size(), over / maxi(count, 1), most, was / maxi(count, 1)])
		ok = ok and count > 0 and over < was * 0.2
	# a slab in the street
	if is_instance_valid(fr) and not fr.pieces.is_empty():
		var p: Array = fr.pieces[0]
		var vol := func() -> float:
			var v := 0.0
			for q in fr.pieces:
				v += (q[1] as Vector3).x * (q[1] as Vector3).y * (q[1] as Vector3).z
			return v
		var v0: float = vol.call()
		var at: Vector3 = p[0]
		for i in 10:
			_grenade(at + Vector3(0, 1.0, 0))
			await world.get_tree().physics_frame
		print("[rubble] 10 grenades on the slabs: %.0f m3 of them down to %.0f" % [v0, vol.call()])
		ok = ok and float(vol.call()) < v0 - 1.0
	var n := 0
	while is_instance_valid(heap) and not heap.is_queued_for_deletion() and n < 80:
		var high := o
		var hh := -1.0
		for c in heap._cells:
			if float(c[2]) > hh:
				hh = c[2]
				high = heap.global_transform * Vector3(c[0], c[2], c[1])
		Effects.explosion(world, high, 9.0, true, true, -1.0, false)
		n += 1
		await world.get_tree().physics_frame
	await world.get_tree().process_frame
	await world.get_tree().process_frame
	var left := 0
	for id in Obstacles.ids_in(Vector2(o.x - 14, o.z - 14), Vector2(o.x + 14, o.z + 14)):
		if Obstacles.is_rubble(id) and not Obstacles.gone(id) and Obstacles.rubble_of(best) >= 0:
			left += 1
	var gone: bool = not is_instance_valid(heap)
	print("[rubble] %d missiles more: heap gone %s, solid boxes of it left %d" % [n, gone, left])
	await world.get_tree().create_timer(2.5).timeout
	await shot.call("heap_2")
	print("[rubble] RESULT: %s" % ("PASS" if ok and gone and left == 0 else "FAIL"))
	world.get_tree().quit()

func tick_far_blast() -> void:
	if _fallshow != "" and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_run_fallshow(_fallshow)
		_fallshow = ""
	if _rubble != "" and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_run_rubble(_rubble)
		_rubble = ""
	if _support and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_support = false
		_run_support()
	if _far_props != "" and world.running:
		_run_far_props(_far_props)
		_far_props = ""
	if _far_blast and world.running:
		_far_blast = false
		_run_far_blast()

func _run_far_blast() -> void:
	await world.get_tree().create_timer(3.0).timeout
	var eye: Vector3 = world.get_viewport().get_camera_3d().global_position
	# the city with the tallest block in it, past where a set is stood up
	var site := -1
	var bd := 0.0
	var best_h := 0.0
	for i in world.scenery.sites.size():
		var c: Vector2 = world.scenery.sites[i]["c"]
		var d: float = c.distance_to(Vector2(eye.x, eye.z))
		if d < _far_from:
			continue
		var h := 0.0
		for id in Obstacles.ids_in(c - Vector2(500, 500), c + Vector2(500, 500)):
			if Obstacles._squash.has(id):
				h = maxf(h, Obstacles.height_of(id))
		if h > best_h:
			best_h = h
			bd = d
			site = i
	print("[farblast] tallest block %.0f m" % best_h)
	if site < 0:
		print("[farblast] RESULT: FAIL -- no city far enough off")
		world.get_tree().quit()
		return
	var cc: Vector2 = world.scenery.sites[site]["c"]
	print("[farblast] %s, %.0f m from the eye" % [world.scenery.sites[site].get("name", "?"), bd])
	var low: Array = []
	var high: Array = []
	for id in Obstacles.ids_in(cc - Vector2(500, 500), cc + Vector2(500, 500)):
		var hv: Vector2 = Obstacles.half_of(id)
		if not Obstacles._squash.has(id) or Obstacles.gone(id) or minf(hv.x, hv.y) < 7.0:
			continue
		(high if Obstacles.height_of(id) > maxf(best_h * 0.6, 40.0) else low).append(id)
	var used: Array = []
	var watch: Array = []
	var ok := true
	for kind in ["bomb", "rocket", "shell", "cannon", "tower"]:
		var id := -1
		for cand in (high if kind == "tower" else low):
			var clear := true
			for u in used:
				clear = clear and Obstacles.centre_of(cand).distance_to(Obstacles.centre_of(u)) > 120.0
			if clear:
				id = cand
				break
		if id < 0:
			print("[farblast] %s: no block for it" % kind)
			continue
		used.append(id)
		var c: Vector3 = Obstacles.centre_of(id)
		var hv2: Vector2 = Obstacles.half_of(id)
		var face: Vector3 = c + Basis(Vector3.UP, Obstacles.yaw_of(id)) * Vector3(hv2.x + 0.3, 5.0, 0.0)
		var h0: float = Obstacles.height_of(id)
		match kind:
			"bomb":
				Effects.explosion(world, c + Vector3(0, h0 + 0.5, 0), 30.0)
			"rocket":
				Effects.explosion(world, face, 9.0)
			"shell":
				Effects.explosion(world, face, 10.0, true, true, 2.5)
			"cannon":
				for k in 6:
					Effects.he_impact(world, face + Vector3(0, float(k) - 2.0, 0), 1.6)
			"tower":
				Effects.explosion(world, face, 30.0)
		watch.append([id, "%s on a %.0f m block (half %.0f x %.0f)" % [kind, h0, hv2.x, hv2.y]])
	# all of them watched together
	for k in 40:
		await world.get_tree().create_timer(0.5).timeout
		for w in watch.duplicate():
			var line: String = _far_state(int(w[0]))
			if line != "untouched":
				print("[farblast] %s: %s after %.1f s" % [w[1], line, (k + 1) * 0.5])
				watch.erase(w)
				if String(w[1]).begins_with("tower") and not line.begins_with("toppling"):
					ok = false
		if watch.is_empty():
			break
	for w in watch:
		ok = false
		print("[farblast] %s: untouched" % w[1])
	print("[farblast] RESULT: %s" % ("PASS" if ok else "FAIL"))
	world.get_tree().quit()

func _far_state(id: int) -> String:
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if int(h[0]) != id or not is_instance_valid(h[6]):
				continue
			var sh: BuildingShell = h[6]
			if sh._toppling:
				return "toppling"
			var lost := 0
			for s in sh.storeys:
				for p in (s as Dictionary)["parts"]:
					if not bool(p[3]) or (String(p[4]) == "wall" and BuildingShell._frac_up(p) < 0.99):
						lost += 1
			if lost > 0:
				return "%d pieces of it holed or gone" % lost
	return "down to its heap" if Obstacles.gone(id) else "untouched"
#endregion
