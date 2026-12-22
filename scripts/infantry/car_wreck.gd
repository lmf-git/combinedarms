class_name CarWreck
extends RefCounted
## What is left of a parked car (`StreetCars`) after something has happened to
## it: its own body, bent and burnt, rather than the car pressed into its own
## footprint. It was scaled -- to two fifths of its height under a tank, a
## tenth under a big bomb -- and read as a toy car sat on, with its paint and
## its chrome and its round wheels all still there, a few centimetres tall.
##
## How:
## - "crushed": driven over by something heavy. The roof and pillars folded
##   down onto the waistline, the tyres burst, the panels dented; the paint is
##   still paint.
## - "burnt": blown up. A shell on its rims, down at one corner where a wheel
##   has gone, the roof sagged with the heat, the paint burnt off to soot and
##   rust, the tyres gone to wire. It burns for a while and smokes for longer.
## - "pressed": a very large blast: both, and harder.

const TYRE := StreetCars.TYRE
const SOOT := Color(0.06, 0.055, 0.05)
const RUST := Color(0.30, 0.14, 0.07)
const ASH := Color(0.33, 0.32, 0.30)

static func make(mi: MeshInstance3D, how: String, push := Vector3.ZERO) -> void:
	if not is_instance_valid(mi) or mi.mesh == null:
		return
	# every stage from the car as it was built, not the last stage bent again
	if not mi.has_meta("pristine"):
		mi.set_meta("pristine", mi.mesh)
	var src: Mesh = mi.get_meta("pristine")
	var light: bool = how == "dented" or how == "crippled"
	var aabb: AABB = src.get_aabb()
	var y0: float = aabb.position.y
	var h: float = maxf(aabb.size.y, 0.5)
	# the waistline: the bottom of the windows, about half way up
	var belt: float = y0 + h * 0.52
	var burnt: bool = how != "crushed" and not light
	var roof_k: float = 0.42 if how == "crushed" else (0.78 if how == "burnt" else 0.22)
	if how == "dented":
		roof_k = 0.97
	elif how == "crippled":
		roof_k = 0.88
	var low_k: float = 0.7 if how == "pressed" else 1.0
	var seed_v: float = float(mi.get_instance_id() % 997)
	# down on its rims, and down further at the corner that lost its wheel
	var drop: float = 0.13 if how == "crushed" else 0.2
	if how == "dented":
		drop = 0.0
	elif how == "crippled":
		drop = 0.08
	# its bonnet and boot lid (`CarLids`): buckled, or blown off
	var lids: Node = mi.get_node_or_null("Lids")
	if lids is CarLids and how != "dented":
		(lids as CarLids).wreck("crushed" if how == "crippled" and randf() < 0.5 else how, push, drop)
	var corner := Vector2(1.0 if fmod(seed_v, 2.0) < 1.0 else -1.0,
		1.0 if fmod(seed_v, 4.0) < 2.0 else -1.0)
	var lean: float = 0.0 if how == "crushed" else 0.16
	if light:
		lean = 0.0 if how == "dented" else 0.08
	var half := Vector2(maxf(aabb.size.x * 0.5, 0.5), maxf(aabb.size.z * 0.5, 1.0))
	var mid := aabb.get_center()
	# the side it was pushed from, in the car's own frame: the roof folds away from it
	var lpush: Vector3 = mi.global_transform.basis.inverse() * push
	var shove := Vector2(lpush.x, lpush.z).normalized() * 0.18 if Vector2(lpush.x, lpush.z).length() > 0.5 \
		else Vector2.ZERO
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cols: Variant = arr[Mesh.ARRAY_COLOR]
		var has_col: bool = cols is PackedColorArray and (cols as PackedColorArray).size() == verts.size()
		var col: PackedColorArray = cols if has_col else PackedColorArray()
		for i in verts.size():
			var v: Vector3 = verts[i]
			var n1: float = _hash(v, seed_v)
			var n2: float = _hash(v * 1.7 + Vector3(3.1, 0.0, 7.7), seed_v)
			var tyre: bool = has_col and (_near(col[i], TYRE) or _near(col[i], StreetCars.HUB))
			# the top folded down onto the waist, most in the middle of the roof
			if v.y > belt:
				var mid_z: float = 1.0 - absf(v.z - mid.z) / half.y
				var k: float = roof_k - 0.12 * mid_z * (1.0 if how != "burnt" else 0.5)
				var up: float = (v.y - belt) * clampf(k, 0.08, 1.0)
				var t: float = (v.y - belt) / maxf(y0 + h - belt, 0.01)
				v.x += shove.x * t
				v.z += shove.y * t
				v.y = belt + up
			else:
				v.y = y0 + (v.y - y0) * low_k
			# dents: the same at the same place, so the panels stay joined
			if not tyre:
				var dent: float = 0.09 if how == "crushed" else 0.04
				if how == "dented":
					dent = 0.035
				elif how == "crippled":
					dent = 0.06
				# the roof crumpled more than the doors
				if v.y > belt:
					dent *= 1.6
				v.x += (n1 - 0.5) * dent
				v.y += (n2 - 0.5) * dent * 0.8
			# sat down, and lower at one corner
			var cx: float = clampf((v.x - mid.x) / half.x * corner.x, -1.0, 1.0)
			var cz: float = clampf((v.z - mid.z) / half.y * corner.y, -1.0, 1.0)
			v.y -= drop + lean * maxf(cx + cz, 0.0) * 0.5
			verts[i] = v
			if has_col and burnt:
				var c: Color = col[i]
				var scorch: Color
				if tyre:
					scorch = Color(0.16, 0.15, 0.14)       # the rim, the rubber gone
				elif n1 < 0.45:
					scorch = SOOT
				elif n1 < 0.8:
					scorch = RUST.lerp(SOOT, n2 * 0.6)
				else:
					scorch = ASH.lerp(c, 0.12)
				col[i] = scorch
		arr[Mesh.ARRAY_VERTEX] = verts
		if has_col:
			arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_NORMAL] = _normals(arr)
		# tangents, if it had any, no longer match: let the renderer do without
		arr[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(s, src.surface_get_material(s))
	mi.mesh = out
	if how == "crippled":
		# scorched round where it was hit, and the engine smoking
		_smoke(mi)
	if burnt:
		# burnt paint has no shine left: the street's car material is all
		# gloss and chrome, and a burnt-out shell in it glared white
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		# the street's colours are written as they look, not as light
		m.vertex_color_is_srgb = true
		m.roughness = 0.97
		m.metallic = 0.0
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mi.material_override = m
		_burn(mi)

## Smoke out from under the bonnet of a car knocked about but not yet alight.
static func _smoke(mi: MeshInstance3D) -> void:
	if mi.has_node("Smoking"):
		return
	var top: Vector3 = mi.mesh.get_aabb().get_center()
	var smoke := Effects.trail_particles(Color(0.2, 0.2, 0.21), 1.8, 14)
	smoke.name = "Smoking"
	smoke.emitting = true
	smoke.position = top + Vector3(0, 0.4, 0)
	mi.add_child(smoke)

# ------------------------------------------------------------------ damage
## A parked car's health, the same on every machine (each replays every blast
## the same): a blast wears it down by how near it went off and how big it
## was, and it shows each stage -- dented and the glass gone, then crippled
## and smoking, then burnt out -- instead of shrugging off a grenade beside
## it and going up whole at the next. [mesh, box id, health, stage]
static var cars: Array = []
const DENTED_AT := 80.0
const CRIPPLED_AT := 45.0

static func track(mi: MeshInstance3D, box_id: int) -> void:
	cars.append([mi, box_id, 100.0, 0])
	Obstacles.set_tough(box_id)
	if not (told.is_empty() and shots.is_empty() and CarSync.LOOSE.all.is_empty()):
		# a town built, or built again, after it happened
		_catch_up_soon()

# ---------------------------------------------------- the same on every machine
## What has become of the parked cars in this match, by town and where each
## stands in it: {[town, place]: stage}, 1 dented, 2 crippled, 3 burnt out,
## 4 run over, 5 flattened by something very large.
##
## Each machine works out its own blasts, and a car at the edge of one, or in
## a town the other machine had not built yet, burnt on one screen and stood
## there whole on the next. So the machine a car gets worse on says so
## (`DamageSync`, "v"), and it is never better anywhere than it is at its worst.
static var told := {}

## A parked car's name on every machine: its town, and where it is from the
## middle of that, to half a metre. Empty if it is not a town's.
static func _name_of(mi: MeshInstance3D) -> Array:
	var ts := mi.get_parent() as TownSet
	if ts == null:
		return []
	return [ts.key(), Vector2i(roundi((mi.global_position.x - ts.centre.x) * 2.0),
		roundi((mi.global_position.z - ts.centre.y) * 2.0))]

static func _tell(mi: MeshInstance3D, stage: int) -> void:
	if Sim.net == null or not Sim.net.active:
		return
	var k: Array = _name_of(mi)
	if k.is_empty():
		return
	_whose[k] = mi
	if int(told.get(k, 0)) >= stage:
		return
	told[k] = stage
	DamageSync.push(["v", k[0], k[1], stage])

## All of it, for a machine that has just joined or started again.
static func events() -> Array:
	var out: Array = []
	for k in told:
		out.append(["v", k[0], k[1], told[k]])
	for k in shots:
		for s in shots[k]:
			out.append(["h", k[0], k[1], s[0], s[1]])
	return out

## What has been shot out of each, the same way: {[town, place]: [[uid,
## what]]}, `what` [where in its own frame, how hard] for a round into its
## panels, or [which pane].
static var shots := {}
static var _n := 0
const SHOTS_MAX := 60

## A round into the panels of parked car `mi`: into the front or the back, it
## springs its bonnet or its boot lid in the end (`CarLids`).
static func shot(mi: MeshInstance3D, at: Vector3, dmg: float) -> void:
	_say_shot(mi, [mi.to_local(at), dmg])
	var lids: Node = mi.get_node_or_null("Lids")
	if lids is CarLids:
		(lids as CarLids).kick(at, dmg)

static func pane_shot(g: Variant) -> void:
	if is_instance_valid(g) and (g as Node).has_meta("pane"):
		var mi := (g as Node).get_parent() as MeshInstance3D
		if mi != null and mi.has_meta("street_car"):
			_say_shot(mi, [int((g as Node).get_meta("pane"))])

static func _say_shot(mi: MeshInstance3D, what: Array) -> void:
	if not DamageSync.live():
		return
	var k: Array = _name_of(mi)
	if k.is_empty():
		return
	_n += 1
	var uid: int = int(Sim.net.my_id) * 1000000 + _n
	_keep_shot(k, uid, what)
	_shots_on(mi)[uid] = true
	DamageSync.push(["h", k[0], k[1], uid, what])

static func _keep_shot(k: Array, uid: int, what: Array) -> void:
	if not shots.has(k):
		shots[k] = []
	var l: Array = shots[k]
	for s in l:
		if s[0] == uid:
			return
	l.append([uid, what])
	if l.size() > SHOTS_MAX:
		l.pop_front()

## Those already done to `mi`.
static func _shots_on(mi: MeshInstance3D) -> Dictionary:
	if not mi.has_meta("shots"):
		mi.set_meta("shots", {})
	return mi.get_meta("shots")

static func shot_remote(town: String, place: Vector2i, uid: int, what: Array) -> void:
	_keep_shot([town, place], uid, what)
	_catch_up_soon()

static func _play_shots(mi: MeshInstance3D, l: Array) -> void:
	var seen: Dictionary = _shots_on(mi)
	for s in l:
		if seen.has(s[0]):
			continue
		seen[s[0]] = true
		if mi.has_meta("flat"):
			continue
		var what: Array = s[1]
		if what.size() == 1:
			for g in mi.get_children():
				if int(g.get_meta("pane", -1)) == int(what[0]) and not g.is_queued_for_deletion():
					TownSet.pane_gone(g)
					break
			continue
		var lids: Node = mi.get_node_or_null("Lids")
		if lids is CarLids:
			(lids as CarLids).kick(mi.to_global(what[0]), float(what[1]))

## Told by another machine.
static func remote(town: String, place: Vector2i, stage: int) -> void:
	var key: Array = [town, place]
	if int(told.get(key, 0)) >= stage:
		return
	told[key] = stage
	_catch_up_soon()

## Which car here each of those is, once it has been found.
static var _whose := {}
static var _due := false
## A town built late puts a car a pace or two over from where it stood on the
## machine that built it first, or leaves it out, for a crater or a wreck in
## its place: the nearest within this (half metres) is the one meant.
const PLACE_OFF := 6.0

## Everything told of, done to the cars here it has not been done to: once for
## however much has come in, and not to a town still being put up, where the
## nearest car may not be the one.
static func _catch_up_soon() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if _due or tree == null:
		return
	_due = true
	tree.create_timer(0.3, false).timeout.connect(_catch_all)

static func _catch_all() -> void:
	_due = false
	# those that have come off the street, first
	CarSync.LOOSE.settle()
	var again := false
	var here := {}                  # every car there is: mesh -> its name
	for c in cars:
		if is_instance_valid(c[0]) and not here.has(c[0]):
			here[c[0]] = _name_of(c[0])
	for k in _whose:
		if is_instance_valid(_whose[k]) and not here.has(_whose[k]):
			here[_whose[k]] = _name_of(_whose[k])
	var towns := {}
	for m in here:
		if (here[m] as Array).is_empty():
			continue
		if ((m as Node).get_parent() as TownSet).building:
			again = true
			continue
		if not towns.has(here[m][0]):
			towns[here[m][0]] = []
		(towns[here[m][0]] as Array).append([m, here[m][1]])
	var known: Array = told.keys()
	for k in shots:
		if not told.has(k):
			known.append(k)
	for k in known:
		var mi: Variant = _whose.get(k)
		if not is_instance_valid(mi):
			# (no two are parked this close: the one a pace off is the one)
			var off: float = PLACE_OFF
			for e in towns.get(k[0], []):
				var d: float = Vector2((e[1] as Vector2i) - (k[1] as Vector2i)).length()
				if d <= off:
					off = d
					mi = e[0]
			if not is_instance_valid(mi):
				continue
			_whose[k] = mi
		if (mi as Node).is_queued_for_deletion():
			continue
		_play_shots(mi, shots.get(k, []))
		if told.has(k):
			_catch_up(mi, int(told[k]))
	if again:
		_catch_up_soon()

## A new match: nothing has happened to any of them.
static func forget() -> void:
	told.clear()
	shots.clear()
	_whose.clear()

static func _catch_up(mi: MeshInstance3D, stage: int) -> void:
	var ts := mi.get_parent() as TownSet
	if ts != null:
		ts.scarred = true
	if stage > 3:
		if ts == null or mi.has_meta("flat"):
			return
		for id in ts._breaks:
			if is_same((ts._breaks[id] as Array)[0], mi):
				ts._smash(id, Vector3.ZERO)
				break
		if stage == 5:
			make(mi, "pressed")
		return
	var heap := true
	var worse := false
	for i in range(cars.size() - 1, -1, -1):
		var c: Array = cars[i]
		if not is_instance_valid(c[0]) or c[0] != mi or int(c[3]) >= stage:
			continue
		worse = true
		c[3] = stage
		c[2] = minf(float(c[2]), CRIPPLED_AT - 1.0 if stage == 2 else DENTED_AT - 1.0)
		if stage < 3:
			continue
		# the town takes it from there (`TownSet._fall_props`)
		cars.remove_at(i)
		Obstacles.untough(int(c[1]))
		Obstacles.break_box(int(c[1]))
		if heap:
			heap = false
			Obstacles._leave_rubble(int(c[1]), 0.35)
	if worse and stage < 3:
		TownSet.shatter_on(mi, false)
		make(mi, "crippled" if stage == 2 else "dented", Vector3.ZERO)

## A blast at `at` of reach `r` (as `Scenery.damage_area` is given it).
static func blast(at: Vector3, r: float) -> void:
	if cars.is_empty():
		return
	var big: float = pow(maxf(r, 1.0) / 7.0, 1.5)
	var reach: float = r + 3.0
	for i in range(cars.size() - 1, -1, -1):
		var c: Array = cars[i]
		if not is_instance_valid(c[0]) or Obstacles.gone(int(c[1])):
			cars.remove_at(i)
			continue
		var id: int = c[1]
		var d: float = _box_dist(id, at)
		if d > reach:
			continue
		var hp: float = float(c[2]) - 48.0 * big * (1.0 - d / reach)
		c[2] = hp
		var mi: MeshInstance3D = c[0]
		var push: Vector3 = mi.global_position - at
		if hp <= 0.0:
			# its box out of the field: the town takes it from there, burnt
			# out on its rims (`TownSet._fall_props`)
			if TankerLoad.parked.has(id):
				cars.remove_at(i)
				TankerLoad.parked_caught(mi.get_tree().current_scene, id, at)
				continue
			_tell(mi, 3)
			cars.remove_at(i)
			Obstacles.untough(id)
			Obstacles.break_box(id)
			Obstacles._leave_rubble(id, 0.35)
			continue
		var stage: int = 2 if hp < CRIPPLED_AT else (1 if hp < DENTED_AT else 0)
		if stage > int(c[3]):
			c[3] = stage
			_tell(mi, stage)
			TownSet.shatter_on(mi, false)
			make(mi, "crippled" if stage == 2 else "dented", push)

## How far `p` is from box `id`, flat and up.
static func _box_dist(id: int, p: Vector3) -> float:
	var c: Vector3 = Obstacles.centre_of(id)
	var hv: Vector2 = Obstacles.half_of(id)
	var h: float = Obstacles.height_of(id)
	var lp: Vector3 = Basis(Vector3.UP, Obstacles.yaw_of(id)).inverse() * (p - c)
	var q := Vector3(clampf(lp.x, -hv.x, hv.x), clampf(lp.y, 0.0, h), clampf(lp.z, -hv.y, hv.y))
	return lp.distance_to(q)

## Fire for a minute, smoke for three: a car burns out quicker than a tank.
static func _burn(mi: MeshInstance3D) -> void:
	var top: Vector3 = mi.mesh.get_aabb().get_center()
	var fire := Effects.ember_particles(Color(1.0, 0.5, 0.12), 1.1, 18)
	fire.emitting = true
	fire.position = top
	mi.add_child(fire)
	var tree := mi.get_tree()
	if tree == null:
		return
	Effects.SMOKE.rise(tree.current_scene, top, clampf(mi.mesh.get_aabb().size.z / 4.6, 0.8, 1.6), 180.0, mi)
	# held weakly: a restarted fight frees the wreck long before these go off,
	# and a lambda holding a freed node errors on being called at all
	var fire_w: WeakRef = weakref(fire)
	tree.create_timer(60.0, false).timeout.connect(func() -> void:
		var f: Object = fire_w.get_ref()
		if f != null:
			f.emitting = false)
	tree.create_timer(180.0, false).timeout.connect(func() -> void:
		var f: Object = fire_w.get_ref()
		if f != null:
			f.queue_free())

static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.04

static func _hash(p: Vector3, s: float) -> float:
	var q: float = sin(p.x * 12.9898 + p.y * 78.233 + p.z * 37.719 + s * 0.731) * 43758.5453
	return q - floorf(q)

## Flat normals, a face at a time, for an array of triangles indexed or not.
static func _normals(arr: Array) -> PackedVector3Array:
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: Variant = arr[Mesh.ARRAY_INDEX]
	# facing as the car was built: a face bent is still the same side out
	var was: Variant = arr[Mesh.ARRAY_NORMAL]
	var orig: PackedVector3Array = was if was is PackedVector3Array \
		and (was as PackedVector3Array).size() == verts.size() else PackedVector3Array()
	var nrm := PackedVector3Array()
	nrm.resize(verts.size())
	if idx is PackedInt32Array and (idx as PackedInt32Array).size() >= 3:
		var ix: PackedInt32Array = idx
		for t in range(0, ix.size() - 2, 3):
			var fn: Vector3 = _face(verts[ix[t]], verts[ix[t + 1]], verts[ix[t + 2]])
			if not orig.is_empty() and fn.dot(orig[ix[t]] + orig[ix[t + 1]] + orig[ix[t + 2]]) < 0.0:
				fn = -fn
			for k in 3:
				nrm[ix[t + k]] += fn
		for i in nrm.size():
			nrm[i] = nrm[i].normalized() if nrm[i].length_squared() > 1e-12 else Vector3.UP
		return nrm
	for t in range(0, verts.size() - 2, 3):
		var fn2: Vector3 = _face(verts[t], verts[t + 1], verts[t + 2]).normalized()
		if fn2 == Vector3.ZERO:
			fn2 = orig[t] if not orig.is_empty() else Vector3.UP
		elif not orig.is_empty() and fn2.dot(orig[t] + orig[t + 1] + orig[t + 2]) < 0.0:
			fn2 = -fn2
		nrm[t] = fn2
		nrm[t + 1] = fn2
		nrm[t + 2] = fn2
	return nrm

## Godot winds a front face clockwise: its normal is (c - a) x (b - a).
static func _face(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	return (c - a).cross(b - a)
