class_name JetFactory
## Turns a JetSpec entry into a faceted low-poly airframe plus every moving part
## the flight model needs to drive: stabilators, gear legs, bay doors, stores
## and afterburner cones.

const BlendedWing := preload("res://scripts/aircraft/blended_wing.gd")

# --------------------------------------------------------------- one of each
## The aircraft there have been, each as it was first put together, by what was
## asked for: the airframe and what hangs from it. The last wanted is last.
static var _kept := {}
## No more of them than this: every load in the hangar is another.
const KEEP := 40

## `spec` as an aircraft: {"root", and by name everything on it that moves}.
##
## Put together triangle by triangle it is ten to a hundred and thirty
## milliseconds' work, and it was done over again for every one there was: the
## ten Hornets parked on a carrier, each side's next wave in a conquest, the
## fighter anybody got back into. The first of a kind is kept as it was made and
## what is handed out is a copy, a millisecond or two -- of its nodes, that is.
## The meshes and the paint are the same ones, so a line of them is held once
## and drawn together, and nothing may change either on one aircraft alone.
static func build(spec: Dictionary) -> Dictionary:
	var key: int = spec.hash()
	var out: Dictionary = _copy(_one_of(spec, key))
	out["far"] = _watched(out, "jet%d" % key, maxf(float(spec.get("span", 10.0)), float(spec.get("length", 14.0))))
	return out

## `spec`'s own, `key` being its hash: the one there is, or the first of them.
static func _one_of(spec: Dictionary, key: int) -> Array:
	var k: Array = _kept.get(key, [])
	if k.is_empty():
		MeshKit.note(true)
		var made: Dictionary = _assemble(spec)
		FarModel.make("jet%d" % key, _far_pieces(made))
		for part: Node3D in (made["parts"] as Dictionary).values():
			AirframeDebris.learn(part)
		MeshKit.note(false)
		var nodes: Array = (made["root"] as Node).find_children("*", "", true, false)
		var telling: Array = []
		for n: Node in nodes:
			for m in n.get_meta_list():
				if _names_a_node(n.get_meta(m)):
					telling.append([n, m])
		k = [made, nodes, telling]
		while _kept.size() >= KEEP:
			var old: int = _kept.keys()[0]
			(_kept[old][0]["root"] as Node).free()
			_kept.erase(old)
	else:
		_kept.erase(key)
	_kept[key] = k
	return k

## What is likely to be in the air before this is over: see `bespeak`.
static var _bespoke: Array[Dictionary] = []

## One of these will be wanted. The first of a kind is a long frame wherever
## it falls, and it fell where it was called for: the first strike of a match
## stopped the picture for a tenth of a second as it came in. It is put
## together ahead of that instead, by whoever has a moment to (`get_ahead`).
static func bespeak(spec: Dictionary) -> void:
	if not _kept.has(spec.hash()):
		_bespoke.append(spec)

## Nothing bespoken before is wanted after all.
static func bespeak_none() -> void:
	_bespoke.clear()

## The next of what is bespoken, put together: one of them, so that nobody waits
## long. False when there was nothing left to do.
static func get_ahead() -> bool:
	while not _bespoke.is_empty():
		var spec: Dictionary = _bespoke.pop_front()
		var key: int = spec.hash()
		if not _kept.has(key):
			_one_of(spec, key)
			return true
	return false

## Nothing kept: the game is closing.
static func forget() -> void:
	_bespoke.clear()
	for k: Array in _kept.values():
		(k[0]["root"] as Node).free()
	_kept.clear()

## Another of one that is kept: [it, its nodes, which of them name others in
## their notes].
static func _copy(k: Array) -> Dictionary:
	var made: Dictionary = k[0]
	var was: Array = k[1]
	var root: Node3D = (made["root"] as Node3D).duplicate()
	var now: Array = root.find_children("*", "", true, false)
	var twin := {made["root"]: root}
	for i in was.size():
		twin[was[i]] = now[i]
		if now[i] is MultiMeshInstance3D:
			# a refuelling hose: where its links are is its own
			var links := now[i] as MultiMeshInstance3D
			links.multimesh = MeshKit.own_batch(links.multimesh)
	for t: Array in k[2]:
		(twin[t[0]] as Node).set_meta(t[1], _across((t[0] as Node).get_meta(t[1]), twin))
	return _across(made, twin)

## `v` with each node of the first in it the copy's own.
static func _across(v: Variant, twin: Dictionary) -> Variant:
	if v is Node:
		return twin.get(v, v)
	if v is Array:
		var a: Array = []
		for x in v:
			a.append(_across(x, twin))
		return a
	if v is Dictionary:
		var d := {}
		for x in v:
			d[x] = _across(v[x], twin)
		return d
	return v

static func _names_a_node(v: Variant) -> bool:
	if v is Dictionary:
		v = (v as Dictionary).values()
	return v is Node or (v is Array and (v as Array).any(_names_a_node))

## What goes on being drawn as itself however far off it is: what turns, what
## burns and what is lit.
static func _always(m: Dictionary) -> Array:
	var out: Array = (m["props"] + m["ab"] + m["burners"] + m["lights"]) as Array
	for r: Dictionary in m["rotors"]:
		out.append(r["node"])
	return out

## What of an aircraft shows from a long way off, for `FarModel.make`: the
## airframe, the legs under it, and what hangs outside it. Not what is in it.
static func _far_pieces(m: Dictionary) -> Array:
	var skip := {}
	for n in _always(m) + m["gear"] + m["stores"].values() + m["crew"] + m["cockpit_parts"] + m.get("stovl_wells", []):
		skip[n] = true
	for id in ["cabin", "airstairs", "ladder", "lift_well"]:
		if m.has(id):
			skip[m[id]] = true
	# the hold is a room, but its ramp and the door over that are the tail
	for id in ["Shell", "Lamps", "Lining", "Cargo", "Stairs", "RampDeck", "RampLining", "DoorLining"]:
		skip[id] = true
	var root: Node3D = m["root"]
	var legs: Array = []
	for g: Node3D in m["gear"]:
		FarModel.gather(g, {}, g.transform, legs)
	var hung: Array = []
	for h: Node3D in _outside(m):
		var on := h.get_parent() as Node3D
		FarModel.gather(h, {}, h.transform if on == root else on.transform * h.transform, hung)
	return [FarModel.gather(root, skip), legs, hung]

## The stores that hang where they can be seen: under the body, and the wings.
static func _outside(m: Dictionary) -> Array:
	return (m["stores"] as Dictionary).values().filter(func(h: Node3D) -> bool:
		var on: Node = h.get_parent()
		return h.visible and (on == m["root"]
			or (on.get_parent() == m["root"] and String(on.name).begins_with("Wing"))))

static func _watched(m: Dictionary, kind: String, across: float) -> FarModel:
	var root: Node3D = m["root"]
	var f := FarModel.watch(root, kind, [root, root, root], across)
	f.marks = [[], m["gear"], _outside(m)]
	for n in _always(m):
		f.keep[n] = true
	return f

# ---------------------------------------------------------------- the first of it
static func _assemble(spec: Dictionary) -> Dictionary:
	var sh: Dictionary = spec["shape"]
	var paint: Color = sh["paint"]
	var dark: Color = sh["dark"]
	var mat_paint := MeshKit.panelled(paint, 0.42, 0.06, 1.9)
	var mat_dark := MeshKit.mat(dark, 0.62, 0.10)
	var dull := MeshKit.mat(sh["glass"], 0.12, 0.65)
	dull.emission_enabled = true
	dull.emission = Color(0.16, 0.13, 0.05)
	dull.rim_enabled = true
	dull.rim = 0.8
	var mat_glass: Material = dull
	# A hood that opens is a bubble over a tub with a man in it, and he can be
	# seen in it -- and shot in it. A flight deck's windows are their own
	# panes (see `FlightDeck`); the old glazing laid over a transport's nose
	# stays opaque, since there is skin, not a cockpit, behind it.
	var deck: bool = sh.has("flight_deck")
	if bool(spec.get("canopy_opens", true)):
		mat_glass = FlightDeck.hood_glass(sh["glass"], float(sh.get("glass_dark", 0.0)))

	var root := Node3D.new()
	root.name = "Model"
	var out := {"root": root, "doors": {}, "stores": {}, "gear": [], "ab": [], "nozzles": [],
				"stabs": [], "lights": [], "flaps": [], "ailerons": [], "rudders": [],
				"wheels": [], "cockpit_parts": [], "parts": {}, "canards": [], "props": [], "fans": [], "burners": [], "rotors": []}

	# ---------------------------------------------------------------- body
	var st := MeshKit.begin()
	var rings := []
	# the body between its stations along a curve, not in straight cones
	var sections: Array = MeshKit.smooth_sections(sh["sections"])
	var cp0: Dictionary = sh["canopy"]
	var cz_a: float = minf(float(cp0["z0"]), float(cp0["z1"])) - 0.5
	var cz_b: float = maxf(float(cp0["z0"]), float(cp0["z1"])) + 0.3
	# Extra stations through the cockpit so the trough below has something to be
	# cut into: two rings over four metres makes a slot, not a cockpit.
	var stations: Array = []
	for i in sections.size():
		stations.append(sections[i])
		if i + 1 < sections.size():
			var z0: float = sections[i][0]
			var z1: float = sections[i + 1][0]
			if maxf(z0, z1) > cz_a and minf(z0, z1) < cz_b:
				var nsteps := int(absf(z1 - z0) / 0.3)
				for k in range(1, nsteps):
					var f := float(k) / float(nsteps)
					var mid: Array = []
					for c in 5:
						mid.append(lerpf(float(sections[i][c]), float(sections[i + 1][c]), f))
					stations.append(mid)
	# A cargo ramp is the underside of the tail, hinged at the back of the
	# hold, with the upper cargo door over it. The fuselage was one closed
	# shell, so lowering the ramp swung a deck down inside the skin and the
	# hold could not be seen into from behind. Stations at the front of the
	# hold, the hinge and the ramp's end, so the skin can be cut along exactly
	# those lines (see `_tail_piece`) and the inside lined from the front.
	var ramp_z := Vector2(INF, -INF)
	var hold_top := -INF
	var hold_front := INF
	if sh.has("hold"):
		var hp: Vector3 = sh["hold"]["pos"]
		var hh: Vector3 = sh["hold"]["half"]
		ramp_z = Vector2(hp.z + hh.z, hp.z + hh.z + float(sh["hold"].get("ramp_len", hh.z * 0.62)))
		hold_top = hp.y + hh.y
		hold_front = hp.z - hh.z
		for zc in [hold_front, ramp_z.x, ramp_z.y]:
			for i in stations.size() - 1:
				var za: float = stations[i][0]
				var zb: float = stations[i + 1][0]
				if za < zc - 0.05 and zb > zc + 0.05:
					var f: float = (zc - za) / (zb - za)
					var mid: Array = []
					for c in 5:
						mid.append(lerpf(float(stations[i][c]), float(stations[i + 1][c]), f))
					stations.insert(i + 1, mid)
					break
	# Windows and gear doors cut out of the skin (see `FlightDeck.zones`): a
	# station along each of their edges, and rings fine enough round to give
	# them a shape.
	var zones: Array = FlightDeck.zones(spec)
	var zone_quads := {}
	var glass_quads: Array = []
	var door_glass: Array = []
	for zc in FlightDeck.splits(spec, zones):
		for i in stations.size() - 1:
			var za: float = stations[i][0]
			var zb: float = stations[i + 1][0]
			if absf(za - zc) < 0.03 or absf(zb - zc) < 0.03:
				break
			if za < zc and zb > zc:
				var f: float = (zc - za) / (zb - za)
				var mid: Array = []
				for c in 5:
					mid.append(lerpf(float(stations[i][c]), float(stations[i + 1][c]), f))
				stations.insert(i + 1, mid)
				break
	# a station where the cockpit's well starts, is full, starts up and is shut,
	# so that it does so there and not half a metre either side
	var has_well: bool = bool(spec.get("canopy_opens", true)) and not bool(spec.get("unmanned", false))
	if has_well:
		for wu: float in WELL:
			var wz: float = lerpf(float(cp0["z0"]), float(cp0["z1"]), wu)
			for i in stations.size() - 1:
				if float(stations[i][0]) < wz - 0.004 and float(stations[i + 1][0]) > wz + 0.004:
					var wf: float = (wz - float(stations[i][0])) / (float(stations[i + 1][0]) - float(stations[i][0]))
					var wm: Array = []
					for c in 5:
						wm.append(lerpf(float(stations[i][c]), float(stations[i + 1][c]), wf))
					stations.insert(i + 1, wm)
					break
	var ring_n: int = FlightDeck.RING if not zones.is_empty() else 20
	if bool(spec.get("canopy_opens", true)) and not bool(spec.get("unmanned", false)):
		ring_n = maxi(ring_n, 36)     # the edge of the cockpit is cut in it
	for s in stations:
		rings.append(MeshKit.ring(s[1], s[2], s[3], s[0], s[4], ring_n))
	var unmanned: bool = bool(spec.get("unmanned", false))
	# Only a fighter's hood sits in a trough cut in the spine. An airliner or
	# a tanker has a flight deck inside the nose behind windows, and cut like a
	# fighter its pilot sat on top of the fuselage with the whole nose in front
	# of him, from the windscreen to the horizon.
	if not unmanned and bool(spec.get("canopy_opens", true)):
		_cut_cockpit(rings, cp0, stations)
	# The tail between the hinge and the end of the ramp is not airframe: the
	# belly is the ramp, the rest of it below the hold's ceiling the upper
	# cargo door. Each keeps its own panels, outside and in.
	var tail_cut := {"ramp": [], "door": []}
	var cut_out := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> bool:
		if (deck or sh.has("windows")) and FlightDeck.glazed(zones, [a, b, c, d]):
			# (a window in a door goes with the door)
			var zg: int = FlightDeck.zone_at(zones, (a + b + c + d) * 0.25, stations)
			if zg >= 0 and String(zones[zg]["kind"]) == "cabin_door":
				if not zone_quads.has("cabin_door"):
					zone_quads["cabin_door"] = []
				door_glass.append([a, b, c, d, n])
				return true
			glass_quads.append([a, b, c, d, n])
			return true
		if not zones.is_empty():
			var zi: int = FlightDeck.zone_at(zones, (a + b + c + d) * 0.25, stations)
			if zi >= 0:
				var zid: String = zones[zi]["id"]
				if not zone_quads.has(zid):
					zone_quads[zid] = []
				(zone_quads[zid] as Array).append([a, b, c, d, n])
				return true
		var k: String = _tail_piece((a + b + c + d) * 0.25, n, ramp_z, hold_top)
		if k == "":
			return false
		(tail_cut[k] as Array).append([a, b, c, d, n])
		return true
	# a flying wing has no body: it is all one skin (`blended_wing.gd`)
	var blend: Dictionary = {}
	if sh.has("blended"):
		blend = BlendedWing.build(st, sh)
		root.add_child(MeshKit.mi(MeshKit.finish(blend["dark"], mat_dark), "Recesses"))
	else:
		MeshKit.loft(st, rings, Vector3(0, 0, sections[int(sections.size() * 0.5)][0]),
			true, true, false, cut_out, true)
	var deck_parts: Array = []
	if sh.has("windows"):
		# a light aeroplane's or a helicopter's cabin: windows and a lining
		FlightDeck.build_glass(root, st, zones, glass_quads, stations, FlightDeck.clear_glass(sh["glass"]),
			MeshKit.mat(Color(0.10, 0.10, 0.11), 0.7, 0.1))
		FlightDeck.build_lining(root, stations, zones, float(sh["windows"]["bulkhead"]), [])
	if deck:
		FlightDeck.build_glass(root, st, zones, glass_quads, stations, FlightDeck.clear_glass(sh["glass"]),
			MeshKit.mat(Color(0.10, 0.10, 0.11), 0.7, 0.1))
		deck_parts = FlightDeck.build_deck(root, spec, stations, zones)
		if sh.has("cabin"):
			# the cabin behind it, and the stair truck at its forward door
			var cabin: Node3D = FlightDeck.build_cabin(root, spec, stations)
			out["cabin"] = cabin
			var ex: Dictionary = cabin.get_meta("exit")
			var ground := INF
			for g in spec["gear"]:
				ground = minf(ground, (g["pos"] as Vector3).y - float(g["r"]))
			var top := Vector3(float(ex["x"]), float(sh["cabin"]["floor"]),
				(float(ex["z0"]) + float(ex["z1"])) * 0.5)
			var run: float = (top.y - ground) / tan(deg_to_rad(36.0))
			var stairs_n: Node3D = FlightDeck.build_airstairs(root, top,
				Vector3(top.x - run, ground, top.z))
			stairs_n.visible = false
			out["airstairs"] = stairs_n
	# The hold's lining: the fuselage's own sections a little in from the
	# skin, from the bulkhead at the front of the hold to the tail. A box of
	# flat walls and a low flat ceiling inside a round fuselage was what the
	# hold was, and from inside -- or in through the open tail -- it was a
	# shed parked in an aeroplane. Lined to the end, too: the outer skin is
	# one sided, and from in the tail you looked out through it.
	var lining_st: SurfaceTool = null
	var lining_rings: Array = []
	if sh.has("hold"):
		for sx in stations:
			if float(sx[0]) >= hold_front - 0.01:
				lining_rings.append(MeshKit.ring(maxf(float(sx[1]) - LINING, 0.05),
					maxf(float(sx[2]) - LINING, 0.05), sx[3], sx[0], sx[4], 12))
		if lining_rings.size() > 1:
			lining_st = MeshKit.begin()
			var cut_in := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> bool:
				# the same pieces, by where the panel is and which way the
				# skin outside it faces
				var k: String = _tail_piece((a + b + c + d) * 0.25, -n, ramp_z, hold_top)
				if k == "":
					return false
				(tail_cut[k + "_in"] as Array).append([a, b, c, d, n])
				return true
			tail_cut["ramp_in"] = []
			tail_cut["door_in"] = []
			# the bulkhead faces aft, into the hold -- with the doorway up to
			# the flight deck through it, where there is one
			MeshKit.loft(lining_st, lining_rings, Vector3(0, 0, hold_front - 10.0),
				not deck, false, true, cut_in)
			if deck:
				FlightDeck.bulkhead(lining_st, lining_rings[0], Vector3(0, 0, 1),
					FlightDeck.deck_of(spec).get("door", []))
			# frames round it every metre and a half, standing off the lining
			var fz := hold_front + 0.8
			while fz < ramp_z.x - 0.3:
				var fs: Array = _section_at(stations, fz)
				var fr: Array = []
				for dz in [-0.05, 0.05]:
					fr.append(MeshKit.ring(float(fs[1]) - LINING - 0.09, float(fs[2]) - LINING - 0.09,
						fs[3], fz + dz, fs[4], 12))
				MeshKit.loft(lining_st, fr, Vector3(0, 0, fz), false, false, true)
				fz += 1.5

	# wings: the trailing edge is carved off and rebuilt as hinged flaperons
	var wing: Dictionary = sh["wing"].duplicate(true)
	var wspan: float = spec["span"]
	var c_root: float = 0.048 * wspan
	var c_tip: float = 0.030 * wspan
	var raw_poly: Array = wing["poly"]
	var te_tip: Vector2 = raw_poly[raw_poly.size() - 2]
	var te_root: Vector2 = raw_poly[raw_poly.size() - 1]
	# a flying wing's are out on the outer panels, not next to the body
	var flap_t := Vector2(0.10, 0.06)
	if not blend.is_empty():
		var bl: Dictionary = sh["blended"]
		var ev: Array = bl["elevon"]
		te_root = Vector2(float(ev[0]) + 0.03, BlendedWing._edge(bl["te"], float(ev[0]) + 0.03))
		te_tip = Vector2(float(ev[1]) - 0.03, BlendedWing._edge(bl["te"], float(ev[1]) - 0.03))
		c_root = float(ev[2])
		c_tip = c_root
		# as deep at the hinge as the wing is there
		var dep: Array = []
		for q: Vector2 in [te_root, te_tip]:
			var ch: float = q.y - BlendedWing._edge(bl["le"], q.x)
			var hh: Vector2 = BlendedWing.height(sh, q.x, q.y - c_root, 1.0 - c_root / ch, ch)
			dep.append(hh.x - hh.y)
		flap_t = Vector2(dep[0], dep[1])
	var cut: Array = raw_poly.duplicate()
	cut[cut.size() - 2] = te_tip - Vector2(0.0, c_tip)
	cut[cut.size() - 1] = te_root - Vector2(0.0, c_root)
	wing["poly"] = cut
	# ventral strakes stay part of the shell
	for f in sh.get("vents", []):
		_add_fin(st, f, 1.0)
		_add_fin(st, f, -1.0)
	# vertical tails
	for f in sh.get("fins", []):
		var fin: Dictionary = f.duplicate(true)
		var fp: Array = fin["poly"]
		# poly is (z, height) ordered root-fwd, tip-fwd, tip-aft, root-aft
		var hinge_root: float = lerpf(fp[0].x, fp[3].x, 0.66)
		var hinge_tip: float = lerpf(fp[1].x, fp[2].x, 0.66)
		fin["poly"] = [fp[0], fp[1], Vector2(hinge_tip, fp[2].y), Vector2(hinge_root, fp[3].y)]
		var fin_sides: Array = [1.0, -1.0] if f["x"] > 0.001 else [1.0]
		for fs in fin_sides:
			var fst := MeshKit.begin()
			_add_fin(fst, fin, fs)
			var fnode := MeshKit.mi(MeshKit.finish(fst, mat_paint),
				"Fin" + ("R" if fs > 0 else "L"))
			root.add_child(fnode)
			out["parts"]["fin_" + ("r" if fs > 0 else "l")] = fnode
	# intakes: a lofted duct with a raked lip and a boundary layer splitter,
	# rather than a box stuck on the side
	for it in (sh.get("intakes", []) if blend.is_empty() else []):
		var ipos: Vector3 = it["pos"]
		var isz: Vector3 = it["size"]
		var iyaw: float = deg_to_rad(float(it.get("yaw", 0.0)))
		if ipos.x > 0.01:
			_add_intake(st, ipos, isz, iyaw, 1.0, String(it.get("style", "caret")))
			_add_intake(st, Vector3(-ipos.x, ipos.y, ipos.z), isz, -iyaw, -1.0,
				String(it.get("style", "caret")))
		else:
			_add_intake(st, ipos, isz, iyaw, 1.0, String(it.get("style", "chin")))
	if sh.has("inlets"):
		_add_inlets(root, st, stations, sh["inlets"], mat_paint)
	if sh.has("scoop"):
		_add_scoop(root, st, stations, sh["scoop"], mat_paint)
	root.add_child(MeshKit.mi(MeshKit.finish(st, mat_paint), "Airframe"))

	for wside in [1.0, -1.0]:
		var wst: SurfaceTool
		if blend.is_empty():
			wst = MeshKit.begin()
			_add_planform(wst, wing, wside)
		else:
			wst = blend["wing_r" if wside > 0.0 else "wing_l"]
		var wnode := MeshKit.mi(MeshKit.finish(wst, mat_paint),
			"Wing" + ("R" if wside > 0 else "L"))
		root.add_child(wnode)
		out["parts"]["wing_" + ("r" if wside > 0 else "l")] = wnode

	# ---------------------------------------------------- flaps and ailerons
	for side in [1.0, -1.0]:
		var wy: float = wing["y"]
		var hr := Vector3(te_root.x * side, wy, te_root.y - c_root)
		var ht := Vector3(te_tip.x * side, wy, te_tip.y - c_tip)
		var rr := Vector3(te_root.x * side, wy, te_root.y)
		var rt := Vector3(te_tip.x * side, wy, te_tip.y)
		for part in [[0.0, 0.52, "Flap"], [0.52, 1.0, "Aileron"]]:
			var t0: float = part[0]
			var t1: float = part[1]
			var quad := PackedVector3Array([
				hr.lerp(ht, t0), hr.lerp(ht, t1), rr.lerp(rt, t1), rr.lerp(rt, t0)])
			# The hinge line runs outboard, so the two wings' axes point in
			# opposite world directions. That is exactly what an aileron wants
			# and exactly what a flap does not: both flaps must go down
			# together, so the left one's axis is flipped to match the right.
			var axis := (ht - hr).normalized()
			if String(part[2]) == "Flap" and side < 0.0:
				axis = -axis
			var node := _hinged(quad, hr.lerp(ht, t0), axis, Vector3.UP,
				lerpf(flap_t.x, flap_t.y, t0), mat_paint, str(part[2]), 0.02 if not blend.is_empty() else -1.0)
			root.add_child(node)
			if part[2] == "Flap":
				out["flaps"].append(node)
			else:
				out["ailerons"].append({"node": node, "side": side})

	# ---------------------------------------------------------------- rudders
	for f in sh.get("fins", []):
		var sides: Array = [1.0, -1.0] if f["x"] > 0.001 else [1.0]
		for side in sides:
			var fp: Array = f["poly"]
			var cant: float = deg_to_rad(float(f["cant"])) * float(side)
			var up_f := Vector3(sin(cant), cos(cant), 0.0)
			var fwd_f := Vector3(0, 0, 1)
			var org := Vector3(f["x"] * side, 0, 0)
			var conv := func(pt: Vector2) -> Vector3:
				return org + fwd_f * pt.x + up_f * pt.y
			var h_root: float = lerpf(fp[0].x, fp[3].x, 0.66)
			var h_tip: float = lerpf(fp[1].x, fp[2].x, 0.66)
			var p_root: Vector3 = conv.call(Vector2(h_root, fp[3].y))
			var p_tip: Vector3 = conv.call(Vector2(h_tip, fp[2].y))
			var quad := PackedVector3Array([p_root, p_tip,
				conv.call(fp[2]), conv.call(fp[3])])
			var nrm := fwd_f.cross(up_f).normalized()
			var node := _hinged(quad, p_root, (p_tip - p_root).normalized(), nrm,
				f["t"] * 0.42, mat_paint, "Rudder")
			node.set_meta("side", side)
			root.add_child(node)
			out["rudders"].append(node)

	# ---------------------------------------------------------------- canopy
	var cp: Dictionary = sh["canopy"]
	var opens: bool = bool(spec.get("canopy_opens", true))
	var hinge_pt := Vector3(0.0, cp["y"], cp["z1"] + 0.15)
	var canopy_hinge := Node3D.new()
	canopy_hinge.name = "CanopyHinge"
	canopy_hinge.position = hinge_pt
	root.add_child(canopy_hinge)
	if opens:
		out["canopy"] = canopy_hinge
		out["parts"]["canopy"] = canopy_hinge
	var cst := MeshKit.begin()
	# A transport or a gunship has a flight deck with windows let into the nose,
	# not a blown bubble sitting proud of the spine. Anything that does not open
	# its hood gets glazing that follows the fuselage instead.
	if not opens and not deck and not sh.has("windows"):
		var gz0: float = cp["z0"]
		var gz1: float = cp["z1"]
		var gy: float = cp["y"]
		var gw: float = cp["w"]
		var panes := 5
		for i in panes:
			var f0 := float(i) / float(panes)
			var f1 := float(i + 1) / float(panes)
			var a0: float = lerpf(-1.05, 1.05, f0)
			var a1: float = lerpf(-1.05, 1.05, f1)
			var p0 := Vector3(sin(a0) * gw, gy + cos(a0) * 0.30, gz0)
			var p1 := Vector3(sin(a1) * gw, gy + cos(a1) * 0.30, gz0)
			var q0 := Vector3(sin(a0) * gw * 0.92, gy + cos(a0) * 0.26, gz1)
			var q1 := Vector3(sin(a1) * gw * 0.92, gy + cos(a1) * 0.26, gz1)
			MeshKit.quad(cst, p0, p1, q1, q0, Vector3(0, gy, (gz0 + gz1) * 0.5))
	elif opens and not blend.is_empty():
		# the hood is the skin over the crew, its windscreen let into it
		cst = blend["glass"]
		var roof_mi := MeshKit.mi(MeshKit.finish(blend["roof"], mat_paint), "Hood")
		roof_mi.position = -hinge_pt
		canopy_hinge.add_child(roof_mi)
	elif opens and cp.has("plates"):
		# hinged down its right-hand edge: over the back it went up through
		# the rotor
		var edge_r: Vector2 = _lip(stations, cp, lerpf(float(cp["z0"]), float(cp["z1"]), 0.5))
		hinge_pt = Vector3(edge_r.x, edge_r.y, lerpf(float(cp["z0"]), float(cp["z1"]), 0.5))
		canopy_hinge.position = hinge_pt
		canopy_hinge.set_meta("sideways", true)
		var bars := MeshKit.begin()
		_plated_hood(cst, bars, stations, cp, hinge_pt)
		canopy_hinge.add_child(MeshKit.mi(MeshKit.finish(bars, mat_paint), "HoodFrame"))
	elif opens:
		# Blown glass standing on the edge of the hole in the skin, all the
		# way round and wherever that edge goes. It was an oval at one height
		# on a painted collar, and the cockpit looked set on top of the body.
		var rows: Array = []
		for i in 25:
			var row: Array = []
			for n in 15:
				row.append(_hood_at(stations, cp, float(i) / 24.0, PI * float(n) / 14.0))
			rows.append(row)
		_sheet(cst, rows, false)
		# The hood's own frame, which goes up with it: a rail down each edge,
		# and a hoop over the seat back, behind him and out of his view.
		var rim := MeshKit.begin()
		var hoop_t: float = clampf(inverse_lerp(float(cp["z0"]), float(cp["z1"]), eye_of(sh).z + 0.62), 0.1, 0.9)
		var at_rim := func(t: float, ang: float) -> Vector3:
			return _hood_at(stations, cp, t, ang) - hinge_pt
		for i in 18:
			for ang in [0.0, PI]:
				MeshKit.rod(rim, at_rim.call(float(i) / 18.0, ang), at_rim.call(float(i + 1) / 18.0, ang), 0.022, 0.022, 6)
		for i in 14:
			MeshKit.rod(rim, at_rim.call(hoop_t, PI * float(i) / 14.0), at_rim.call(hoop_t, PI * float(i + 1) / 14.0),
				0.020, 0.020, 6)
		canopy_hinge.add_child(MeshKit.mi(MeshKit.finish(rim, mat_dark), "HoodFrame"))
	var canopy_mi := MeshKit.mi(MeshKit.finish(cst, mat_glass), "Canopy")
	canopy_mi.position = -hinge_pt
	# A drone has no glazing: there is nobody in it to see out.
	if not unmanned:
		canopy_hinge.add_child(canopy_mi)

	# boarding ladder, shown while the canopy is up
	if opens:
		var ll: Dictionary = _ladder_line(spec, sh, eye_of(sh).z + 0.12, stations)
		var l_top: Vector3 = ll["top"]
		var l_foot: Vector3 = ll["foot"]
		var lad := MeshKit.begin()
		var ly: float = l_top.y - 0.66
		while ly > l_foot.y + 0.12:
			var lt: float = inverse_lerp(l_foot.y, l_top.y, ly)
			MeshKit.rod(lad, l_foot.lerp(l_top, lt) + Vector3(0, -0.02, -0.21),
				l_foot.lerp(l_top, lt) + Vector3(0, -0.02, 0.21), 0.018, 0.018, 6)
			ly -= Boarding.RUNG
		for lsz in [-0.21, 0.21]:
			var lo := Vector3(0.0, 0.0, lsz)
			MeshKit.rod(lad, l_foot + lo, l_top + lo, 0.024, 0.024, 6)
			# hooked over what it leans on
			var l_in: float = (ll["sill"] as Vector3).x if (ll["sill"] as Vector3).x - l_top.x < 0.95 else l_top.x + 0.12
			MeshKit.rod(lad, l_top + lo, Vector3(l_in, l_top.y + 0.02, l_top.z + lsz), 0.024, 0.018, 6)
		var lad_mi := MeshKit.mi(MeshKit.finish(lad, MeshKit.mat(Color(0.72, 0.70, 0.20), 0.7, 0.2)), "Ladder")
		lad_mi.visible = false
		root.add_child(lad_mi)
		out["ladder"] = lad_mi
		out["ladder_line"] = ll
		out["ladder_pos"] = Vector3(l_foot.x - 0.40, 0.0, l_foot.z)
	elif not unmanned:
		# airliners and transports board through a door on the forward left
		var door := MeshKit.begin()
		var dz: float = lerpf(cp["z0"], cp["z1"], 0.75) + 1.2
		# an airliner's is the cabin's forward door, where its stairs go
		if sh.has("cabin"):
			dz = (float(sh["cabin"]["door"][0]) + float(sh["cabin"]["door"][1])) * 0.5
		var dw: float = 0.0
		for sec in sections:
			if absf(sec[0] - dz) < 3.0:
				dw = maxf(dw, sec[1])
		if zone_quads.has("cabin_door"):
			# on a hinge at its forward edge: shut in the skin in the air,
			# swung out while the stairs are at it (`Aircraft._animate`)
			# cut from the skin (`FlightDeck.zones`), so it is the shape of
			# the hole it shuts, and the hole is really there when it is open
			var dq: Array = zone_quads.get("cabin_door", [])
			if not dq.is_empty():
				var jamb := MeshKit.begin()
				var hinge_n: Node3D = FlightDeck.build_cabin_door(dq, mat_paint,
					MeshKit.mat(Color(0.80, 0.80, 0.78), 0.85, 0.0), jamb, door_glass, zones, stations,
					FlightDeck.clear_glass(sh["glass"]), MeshKit.mat(Color(0.10, 0.10, 0.11), 0.7, 0.1))
				root.add_child(hinge_n)
				root.add_child(MeshKit.mi(MeshKit.finish(jamb,
					MeshKit.mat(Color(0.55, 0.56, 0.58), 0.6, 0.2)), "DoorFrame"))
				out["cabin_door"] = hinge_n
		else:
			# laid in the skin and curved with it, a seam round it: it was a flat
			# slab as far out as the body is at its widest, clear of the side
			var d_top: float = float(cp["y"]) - 0.43
			for pane: Array in (sh.get("flight_deck", {}) as Dictionary).get("windows", {}).get("panes", []):
				d_top = minf(d_top, float(pane[2]) - 0.14)
			var on_skin := func(y: float, z: float, proud: float) -> Vector3:
				var ds: Array = _section_at(stations, z)
				return Vector3(-_half_width(ds, y, 0.0) - proud, y, z)
			var leaf := MeshKit.begin()
			var patch := func(to: SurfaceTool, y0: float, y1: float, z0: float, z1: float, proud: float) -> void:
				var d_rows: Array = []
				for i in 13:
					var d_row: Array = []
					for k in 7:
						d_row.append(on_skin.call(lerpf(y0, y1, float(i) / 12.0), lerpf(z0, z1, float(k) / 6.0), proud))
					d_rows.append(d_row)
				_sheet(to, d_rows, false)
			patch.call(door, d_top - 1.85, d_top, dz - 0.43, dz + 0.43, 0.006)
			patch.call(leaf, d_top - 1.825, d_top - 0.025, dz - 0.405, dz + 0.405, 0.012)
			patch.call(door, d_top - 1.02, d_top - 0.96, dz + 0.20, dz + 0.34, 0.018)
			root.add_child(MeshKit.mi(MeshKit.finish(leaf, mat_paint), "DoorLeaf"))
		var dmi := MeshKit.mi(MeshKit.finish(door,
			MeshKit.mat(Color(0.20, 0.21, 0.23), 0.7, 0.1)), "Door")
		root.add_child(dmi)
		out["ladder_pos"] = Vector3(-dw - 1.1, 0.0, dz)

	# ---------------------------------------------------------------- nozzles
	# A vectoring aircraft gets each nozzle on its own pivot so it can actually
	# swivel; everything else keeps them baked into the one mesh.
	var vector_nozzles: bool = float(spec.get("tvc_pitch", 0.0)) > 0.0 \
		or float(spec.get("tvc_yaw", 0.0)) > 0.0
	var nst := MeshKit.begin()
	var nozzles: Array = sh["nozzles"]
	var round_nozzle: bool = sh["nozzle_kind"] == "round"
	var nr := 0.62 if round_nozzle else 0.55
	# The STOVL aeroplane's one nozzle is on the end of a duct in three
	# bearing sections (`_stovl_swivel`): drawn round its own last section.
	var stovl: bool = bool(spec.get("stovl", false)) and nozzles.size() == 1 and round_nozzle
	# (a flying wing's exhausts are troughs in its skin: nothing stands on it)
	var flat_nozzles: bool = sh["nozzle_kind"] == "rect" and vector_nozzles
	if flat_nozzles:
		for at: Vector3 in nozzles:
			_flat_nozzle(root, out, at, mat_paint, mat_dark)
	for n_i in (nozzles.size() if blend.is_empty() and not flat_nozzles else 0):
		var n: Vector3 = nozzles[n_i] if not vector_nozzles else Vector3.ZERO
		var nst_local := MeshKit.begin() if vector_nozzles else nst
		# the petals' length either side of `n`, and how far the throat runs on
		var p_in := -0.55
		var p_out := 0.62
		var p_end := 1.05
		if stovl:
			# a short can on the end of the duct: the duct is the length
			n = _swivel_tip(nr)
			nst_local = MeshKit.begin()
			p_in = -0.30
			p_out = 0.18
			p_end = 0.46
		if round_nozzle:
			# convergent-divergent can: shroud, feathered petals, then the throat
			# capped: the shroud was a tube open at both ends, so between the
			# petals and the burner cone there was a ring you saw straight
			# through the aeroplane by. Both caps are hidden, one in the
			# fuselage and one behind the burner.
			if not stovl:
				MeshKit.cone(nst_local, nr * 1.16, nr * 1.10, -1.7, -0.55, n, 14, true)
			var petals := 12
			for i in petals:
				var a0 := TAU * float(i) / float(petals)
				var a1 := TAU * float(i + 0.82) / float(petals)
				var r_in := nr * 1.10
				var r_out := nr * 0.80
				var quad := PackedVector3Array([
					n + Vector3(cos(a0) * r_in, sin(a0) * r_in, p_in),
					n + Vector3(cos(a1) * r_in, sin(a1) * r_in, p_in),
					n + Vector3(cos(a1) * r_out, sin(a1) * r_out, p_out),
					n + Vector3(cos(a0) * r_out, sin(a0) * r_out, p_out)])
				MeshKit.quad(nst_local, quad[0], quad[1], quad[2], quad[3], n)
				# and its inner face, seen down the nozzle
				var pn: Vector3 = (quad[1] - quad[0]).cross(quad[3] - quad[0]).normalized()
				if pn.dot((quad[0] + quad[2]) * 0.5 - n) > 0.0:
					pn = -pn
				MeshKit.quad_n(nst_local, quad[0], quad[1], quad[2], quad[3], pn)
			MeshKit.cone(nst_local, nr * 0.78, nr * 0.66, p_out, p_end, n, 12, false)
			MeshKit.cone_in(nst_local, nr * 0.76, nr * 0.64, p_out, p_end, n, 12)
		else:
			# two dimensional vectoring nozzle: flat upper and lower ramps
			var hw := nr * 0.92
			for sy in [-1.0, 1.0]:
				var ramp := PackedVector2Array([Vector2(-hw, -1.5), Vector2(hw, -1.5),
					Vector2(hw * 0.86, 0.75), Vector2(-hw * 0.86, 0.75)])
				MeshKit.prism(nst_local, ramp, Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0),
					PackedFloat32Array([0.07, 0.07, 0.05, 0.05]),
					n + Vector3(0, sy * nr * 0.72, 0))
			for sx in [-1.0, 1.0]:
				var side := PackedVector2Array([Vector2(-nr * 0.80, -1.5), Vector2(nr * 0.80, -1.5),
					Vector2(nr * 0.66, 0.75), Vector2(-nr * 0.66, 0.75)])
				MeshKit.prism(nst_local, side, Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0),
					PackedFloat32Array([0.06, 0.06, 0.05, 0.05]), n + Vector3(sx * hw, 0, 0))
		if stovl:
			_stovl_swivel(root, out, nozzles[n_i], nst_local, nr, mat_dark)
		elif vector_nozzles:
			var pivot := Node3D.new()
			pivot.name = "Nozzle%d" % n_i
			pivot.position = nozzles[n_i]
			pivot.add_child(MeshKit.mi(MeshKit.finish(nst_local, mat_dark), "Can"))
			root.add_child(pivot)
			out["nozzles"].append(pivot)
	# nose probe
	if blend.is_empty():
		if not bool(spec.get("rotary", false)):
			MeshKit.cone(nst, 0.05, 0.005, 0.0, -1.1, Vector3(0, sections[0][3], sections[0][0]), 6)
		root.add_child(MeshKit.mi(MeshKit.finish(nst, mat_dark), "Nozzles"))

	# A high-bypass turbofan has no reheat, so nothing in its exhaust glows. The
	# afterburner *plume* was already suppressed for these, but the cone inside
	# the nozzle was lit regardless and `_animate` drives it to seven times
	# emission at full throttle — so the A-10 still had two orange afterburners
	# out of engines that physically cannot light one.
	var has_reheat: bool = float(spec.get("thrust_ab", 0.0)) \
		> float(spec.get("thrust_mil", 1.0)) * 1.04
	var glow_mat: Material = MeshKit.shared(Color(0.045, 0.045, 0.05), 0.75, 0.05)
	if has_reheat:
		glow_mat = _glowing()
	for n in nozzles:
		var gst := MeshKit.begin()
		MeshKit.cone(gst, nr * 0.72, nr * 0.30, -0.5, 0.5, Vector3.ZERO, 12, true)
		var gmi := MeshKit.mi(MeshKit.finish(gst, glow_mat), "Burner")
		gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var host: Node3D = root
		if vector_nozzles:
			for pv in out["nozzles"]:
				if (pv as Node3D).position.is_equal_approx(n):
					host = pv
					break
		gmi.position = Vector3.ZERO if host != root else n
		if flat_nozzles:
			# well up the duct, not a cone in the mouth of it
			gmi.position = Vector3(0, 0, -0.75)
			gmi.scale = Vector3(1.0, 0.85, 0.5)
		host.add_child(gmi)
		# only a reheated engine is handed to the animation to be lit
		if has_reheat:
			out["burners"].append(gmi)

	# no reheat, no plume either
	for n_i in (nozzles.size() if has_reheat else 0):
		var fmi := MeshKit.mi(_plume(nr, flat_nozzles), "AB")
		fmi.scale = Vector3(0.001, 0.001, 0.001)
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# out of the throat, and on whatever turns it: it stayed pointing aft out of the
		# side of a nozzle that had swung away from it
		var on: Node3D = root
		fmi.position = Vector3(0, 0, PLUME_IN)
		if flat_nozzles:
			on = (out["nozzles"][n_i] as Node3D).get_meta("jet")
			fmi.position = Vector3(0, 0, FLAT_IN)
		elif vector_nozzles and not stovl:
			on = out["nozzles"][n_i]
		else:
			fmi.position += nozzles[n_i] as Vector3
		on.add_child(fmi)
		out["ab"].append(fmi)
	# what glows in the nozzle and what comes out of it go where it goes
	if stovl:
		var tip: Node3D = out["swivel"][out["swivel"].size() - 1]
		var at_n: Vector3 = _swivel_tip(nr)
		for c in root.get_children():
			if (c.name == "Burner" or c.name == "AB") and c is Node3D:
				root.remove_child(c)
				tip.add_child(c)
				# the glow just inside the throat, the plume from its mouth
				(c as Node3D).position = at_n + Vector3(0, 0, -0.1 if c.name == "Burner" else 0.46)
	if bool(spec.get("stovl", false)):
		_lift_fan(root, out, stations, sh, zone_quads, mat_paint)

	# ------------------------------------------------------------- cargo hold
	# A walkable interior carried as a child of the airframe. Occupants are
	# parented into it, so they inherit the aircraft motion exactly and never
	# fight the flight physics.
	if sh.has("hold"):
		var hd: Dictionary = sh["hold"]
		var hold := Node3D.new()
		hold.name = "Hold"
		hold.position = hd["pos"]
		hold.set_meta("half", hd["half"])          # Vector3: x, headroom, z
		var hw: Vector3 = hd["half"]
		# Lighter, and never quite black: it was dark grey with nothing to
		# light it but what came in at the ramp, and from the front of a
		# C-17's hold you could not see the far end of it.
		var mat_hold := MeshKit.mat(Color(0.46, 0.48, 0.47), 0.9, 0.05, Color(0.035, 0.036, 0.035))
		var hold_st := MeshKit.begin()
		# the floor, as wide as the fuselage is at that height
		var fw: float = hw.x
		var mid: Array = _section_at(stations, hd["pos"].z)
		var w_floor: float = _half_width(mid, hd["pos"].y, LINING)
		if w_floor > 0.5:
			fw = w_floor
		MeshKit.box(hold_st, Vector3(fw * 2.0, 0.14, hw.z * 2.0), Vector3(0, -0.07, 0))
		hold.add_child(MeshKit.mi(MeshKit.finish(hold_st, mat_hold), "Shell"))
		# strip lights down the ceiling, either side
		var lamps := MeshKit.begin()
		var top_y: float = float(mid[3]) + float(mid[2]) - LINING - 0.12 - hd["pos"].y
		for sx in [-0.45, 0.45]:
			var lamp_z: float = -hw.z + 1.0
			while lamp_z < hw.z - 0.8:
				MeshKit.box(lamps, Vector3(0.12, 0.04, 1.1), Vector3(sx * fw * 0.6, top_y - absf(sx) * 0.15, lamp_z))
				lamp_z += 2.4
		var lamp_mi := MeshKit.mi(MeshKit.finish(lamps,
			MeshKit.mat(Color(0.9, 0.9, 0.85), 0.5, 0.0, Color(0.9, 0.88, 0.78))), "Lamps")
		lamp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hold.add_child(lamp_mi)
		if lining_st != null:
			var lmi := MeshKit.mi(MeshKit.finish(lining_st, mat_hold), "Lining")
			lmi.position = -hold.position
			hold.add_child(lmi)
		# crates bolted to the floor: part of the hold, so they never drift
		var crate_st := MeshKit.begin()
		# and solid, to anything driven about in the hold (`Tank._hits_cargo`)
		hold.set_meta("crates", hd.get("crates", []))
		for c in hd.get("crates", []):
			MeshKit.box(crate_st, c[1], c[0])
		hold.add_child(MeshKit.mi(MeshKit.finish(crate_st,
			MeshKit.mat(Color(0.34, 0.32, 0.24), 0.95, 0.0)), "Cargo"))
		# Where a man can walk in it (`Walker._step_in_frame`): the floor,
		# round the crates, and -- with a flight deck ahead of it -- up the
		# stairs at the front and through the doorway to it.
		var solids: Array = []
		for c in hd.get("crates", []):
			solids.append([c[0], c[1]])
		var walk: Array = [{"x0": -(fw - 0.35), "x1": fw - 0.35, "z0": -hw.z + 0.35, "z1": hw.z + 0.05,
			"y0": 0.0, "y1": 0.0}]
		hold.set_meta("ramp_len", float(hd.get("ramp_len", hw.z * 0.62)))
		if deck:
			var fdk: Dictionary = FlightDeck.deck_of(spec)
			var hp: Vector3 = hd["pos"]
			var deck_door: Array = fdk["door"]
			var dfl: float = float(fdk["floor"]) - hp.y
			var front: float = -hw.z
			var slen: float = float(hd.get("stair_len", 2.6))
			var sx0: float = float(deck_door[0]) + 0.1
			var sx1: float = float(deck_door[1]) - 0.1
			walk.append({"x0": sx0, "x1": sx1, "z0": front - 0.35, "z1": front + slen,
				"y0": dfl, "y1": 0.0})
			var dw: float = _half_width(_section_at(stations, float(fdk["hips_z"])),
				float(fdk["floor"]) + 0.3, LINING) - 0.35
			walk.append({"x0": -dw, "x1": dw, "z0": float(fdk["panel_z"]) + 0.75 - hp.z,
				"z1": front - 0.15, "y0": dfl, "y1": dfl})
			for sd in FlightDeck.deck_solids(fdk, hp.y):
				solids.append([(sd[0] as Vector3) - Vector3(0, 0, hp.z), sd[1]])
			hold.set_meta("helm", FlightDeck.helm_of(fdk, hp.y) - Vector3(0, 0, hp.z))
			var stair_st := MeshKit.begin()
			var s_bot := Vector3((sx0 + sx1) * 0.5, 0.0, front + slen)
			var s_top := Vector3((sx0 + sx1) * 0.5, dfl, front - 0.30)
			FlightDeck.stairs(stair_st, s_bot, s_top, sx1 - sx0 + 0.2)
			hold.set_meta("treads", [[s_bot, s_top, sx1 - sx0 + 0.2, 0.2]])
			hold.add_child(MeshKit.mi(MeshKit.finish(stair_st,
				MeshKit.mat(Color(0.36, 0.37, 0.36), 0.85, 0.3)), "Stairs"))
		hold.set_meta("walk", walk)
		hold.set_meta("solid", solids)
		# and what is over his head, to duck under (`FlightDeck.roof_at`)
		hold.set_meta("stations", stations)
		hold.set_meta("origin", hd["pos"])
		if deck:
			hold.set_meta("overhead", [FlightDeck.overhead_of(FlightDeck.deck_of(spec), stations)])
		# The rear ramp: one piece, the belly outside and the deck on top of
		# it. Shut, it lies along the underside of the tail, rising with it;
		# lowered, it is the flat deck tipped down that men walk up (see
		# `Walker._ramp_floor`).
		var ramp := Node3D.new()
		ramp.name = "Ramp"
		ramp.position = Vector3(0, 0, hw.z)
		var hinge: Vector3 = hold.position + ramp.position
		var run: float = ramp_z.y - ramp_z.x
		var s0: Array = _section_at(stations, ramp_z.x)
		var s1: Array = _section_at(stations, ramp_z.y)
		# shut, at the angle the belly rises at between the hinge and the end
		var rise: float = atan2((float(s1[3]) - float(s1[2])) - (float(s0[3]) - float(s0[2])), run)
		rise = clampf(rise, 0.0, deg_to_rad(40.0))
		ramp.set_meta("shut_angle", rise)
		var to_ramp := Basis(Vector3.RIGHT, rise)      # the shut ramp's frame
		var rst := MeshKit.begin()
		var steps := 6
		var prev: Array = []
		var deck_w := PackedFloat32Array()
		for k in steps + 1:
			var t: float = float(k) / float(steps)
			var z: float = ramp_z.x + run * t
			var y: float = hinge.y + run * t * tan(rise)
			var w: float = _half_width(_section_at(stations, z), y, LINING + 0.04)
			w = clampf(w, 0.3, hw.x)
			deck_w.append(w)
			var row: Array = [Vector3(-w, y, z), Vector3(w, y, z), Vector3(w, y - 0.14, z),
				Vector3(-w, y - 0.14, z)]
			for i in 4:
				row[i] = to_ramp * ((row[i] as Vector3) - hinge)
			if not prev.is_empty():
				var up: Vector3 = Vector3.UP
				MeshKit.quad_n(rst, prev[0], prev[1], row[1], row[0], up)
				MeshKit.quad_n(rst, prev[3], prev[2], row[2], row[3], -up)
				MeshKit.quad_n(rst, prev[1], prev[2], row[2], row[1], Vector3.RIGHT)
				MeshKit.quad_n(rst, prev[0], prev[3], row[3], row[0], Vector3.LEFT)
			prev = row
		MeshKit.quad_n(rst, prev[0], prev[1], prev[2], prev[3], Vector3.BACK)
		# what can be stood on, from the hinge to the end (`Walker._ramp_half`)
		ramp.set_meta("deck_w", deck_w)
		ramp.add_child(MeshKit.mi(MeshKit.finish(rst,
			MeshKit.mat(Color(0.27, 0.28, 0.27), 0.9, 0.1)), "RampDeck"))
		var skin_st := MeshKit.begin()
		var lin_st := MeshKit.begin()
		for q in tail_cut["ramp"]:
			MeshKit.quad_n(skin_st, to_ramp * (q[0] - hinge), to_ramp * (q[1] - hinge),
				to_ramp * (q[2] - hinge), to_ramp * (q[3] - hinge), to_ramp * (q[4] as Vector3))
		for q in tail_cut.get("ramp_in", []):
			MeshKit.quad_n(lin_st, to_ramp * (q[0] - hinge), to_ramp * (q[1] - hinge),
				to_ramp * (q[2] - hinge), to_ramp * (q[3] - hinge), to_ramp * (q[4] as Vector3))
		ramp.add_child(MeshKit.mi(MeshKit.finish(skin_st, mat_paint), "RampSkin"))
		ramp.add_child(MeshKit.mi(MeshKit.finish(lin_st, mat_hold), "RampLining"))
		ramp.rotation.x = -rise
		hold.add_child(ramp)
		# The upper cargo door: the rest of the tail over the ramp, which goes
		# up into the tail as the ramp goes down -- not down with it.
		var door := Node3D.new()
		door.name = "CargoDoor"
		var pivot := Vector3(0, hold_top, ramp_z.x)
		door.position = pivot - hold.position
		var dst := MeshKit.begin()
		var dlin := MeshKit.begin()
		var low := 0.0
		for q in tail_cut["door"]:
			for c in 4:
				low = minf(low, (q[c] as Vector3).y - pivot.y)
			MeshKit.quad_n(dst, q[0] - pivot, q[1] - pivot, q[2] - pivot, q[3] - pivot, q[4])
		for q in tail_cut.get("door_in", []):
			MeshKit.quad_n(dlin, q[0] - pivot, q[1] - pivot, q[2] - pivot, q[3] - pivot, q[4])
		door.add_child(MeshKit.mi(MeshKit.finish(dst, mat_paint), "DoorSkin"))
		door.add_child(MeshKit.mi(MeshKit.finish(dlin, mat_hold), "DoorLining"))
		# how far it has to go up to be clear of the opening
		door.set_meta("lift", -low)
		hold.add_child(door)
		out["cargo_door"] = door
		root.add_child(hold)
		out["hold"] = hold
		out["ramp"] = ramp

	# ---------------------------------------------------------------- podded fans
	for pod in sh.get("pods", []):
		for pside in [1.0, -1.0]:
			var pp: Vector3 = pod["pos"]
			pp = Vector3(pp.x * pside, pp.y, pp.z)
			var pr: float = pod["r"]
			var pl: float = pod["len"]
			out["fans"].append(_add_fan(root, pp, pr, pl, String(pod.get("pylon", "up")), mat_paint, mat_dark))

	# ------------------------------------------------------- side firing battery
	# Barrels run out through the port side of the belly, the way a gunship
	# actually carries them, rather than hanging off pylons.
	# The barrels are on trunnions, so they are built as their own nodes and
	# aimed. Merged into the airframe mesh they could not move at all: the
	# battery sat at a fixed depression while the rounds flew off to wherever
	# the sensor was pointing, so the guns visibly had nothing to do with the
	# fire coming out of them.
	var sg: Array = sh.get("side_guns", [])
	if not sg.is_empty():
		var fixed := MeshKit.begin()
		var mounts := Node3D.new()
		mounts.name = "SideGuns"
		for gi in sg.size():
			var g: Dictionary = sg[gi]
			var at: Vector3 = g["pos"]
			var barrel: float = g["length"]
			var rad: float = g["radius"]
			# sponson blister and recoil housing stay on the fuselage
			MeshKit.box(fixed, Vector3(0.55, rad * 4.0, rad * 7.0),
				at + Vector3(0.10, 0, 0))
			MeshKit.box(fixed, Vector3(rad * 8.0, rad * 4.0, rad * 4.0),
				at + Vector3(rad * 5.0, 0, 0))
			# trunnion and barrel, in the mount's own frame: built straight out
			# to port along -X, and the rest depression is the mount's own
			# rotation, so aiming it is a matter of setting that rotation.
			var gst := MeshKit.begin()
			var out_dir := Vector3(-1.0, 0.0, 0.0)
			var seg := 9
			for i in seg:
				var t0 := float(i) / float(seg)
				var t1 := float(i + 1) / float(seg)
				var r0: float = lerpf(rad * 1.55, rad, t0)
				var r1: float = lerpf(rad * 1.55, rad, t1)
				var a := out_dir * (barrel * t0)
				var b := out_dir * (barrel * t1)
				var ring_a := MeshKit.ring(r0, r0, 0.0, 0.0, 2.0, 8)
				var ring_b := MeshKit.ring(r1, r1, 0.0, 0.0, 2.0, 8)
				var fa := PackedVector3Array()
				var fb := PackedVector3Array()
				for k in ring_a.size():
					fa.append(a + Vector3(0, ring_a[k].y, ring_a[k].x))
					fb.append(b + Vector3(0, ring_b[k].y, ring_b[k].x))
				MeshKit.loft(gst, [fa, fb], (a + b) * 0.5, false, false)
			if rad > 0.09:
				MeshKit.box(gst, Vector3(0.34, rad * 3.0, rad * 3.0),
					out_dir * barrel)
			var mount := MeshKit.mi(MeshKit.finish(gst, mat_dark), "Gun%d" % gi)
			mount.position = at
			mount.rotation = Vector3(0.0, 0.0,
				deg_to_rad(float(g.get("depress", 10.0))))
			mounts.add_child(mount)
		root.add_child(MeshKit.mi(MeshKit.finish(fixed, mat_dark), "GunSponsons"))
		root.add_child(mounts)

	# ------------------------------------------------------------------ rotors
	for ro in sh.get("rotors", []):
		var hub := Node3D.new()
		hub.name = "Rotor"
		hub.position = ro["pos"]
		if ro.get("axis", "y") == "x":
			hub.rotation = Vector3(0, 0, deg_to_rad(90.0))     # tail rotor
		else:
			hub.rotation = Vector3(deg_to_rad(-float(ro.get("tilt", 0.0))), 0, 0)
		var rr: float = ro["radius"]
		var blades: int = int(ro.get("blades", 4))
		var bst := MeshKit.begin()
		MeshKit.cone(bst, 0.30, 0.22, -0.30, 0.30, Vector3.ZERO, 8)
		for bnum in blades:
			var ang := TAU * float(bnum) / float(blades)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var blade := PackedVector2Array([Vector2(0.30, -0.02), Vector2(rr, -0.02),
				Vector2(rr, 0.02), Vector2(0.30, 0.02)])
			MeshKit.prism(bst, blade, dir, Vector3(0, 1, 0), dir.cross(Vector3(0, 1, 0)).normalized(),
				PackedFloat32Array([float(ro.get("chord", 0.36)), float(ro.get("chord", 0.36)) * 0.8,
					float(ro.get("chord", 0.36)) * 0.8, float(ro.get("chord", 0.36))]))
		hub.add_child(MeshKit.mi(MeshKit.finish(bst, mat_dark), "Blades"))
		# translucent disc so it reads as a spinning rotor at speed
		var dst := MeshKit.begin()
		var ring := MeshKit.ring(rr, rr, 0.0, 0.0, 2.0, 24)
		var flat := PackedVector3Array()
		for pt in ring:
			flat.append(Vector3(pt.x, 0.0, pt.y))
		MeshKit.face(dst, flat, Vector3(0, -1.0, 0))
		var dmat := MeshKit.mat(Color(0.10, 0.10, 0.11, 0.18), 0.9, 0.0)
		dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		dmat.render_priority = Puffs.OVER
		var disc := MeshKit.mi(MeshKit.finish(dst, dmat), "Disc")
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hub.add_child(disc)
		root.add_child(hub)
		out["rotors"].append({"node": hub, "rate": float(ro.get("rate", 28.0)), "disc": disc})

	# ---------------------------------------------------------------- propellers
	for pr in sh.get("props", []):
		var sides: Array = [1.0, -1.0] if absf((pr["pos"] as Vector3).x) > 0.01 else [1.0]
		for pside in sides:
			var ppos: Vector3 = pr["pos"]
			ppos = Vector3(ppos.x * pside, ppos.y, ppos.z)
			# A pusher's disc is where it is asked for, at the end of the
			# fuselage, with nothing but a spinner behind it. Built as a wing
			# nacelle it got a metre-wide pod hung past the tail and its blades
			# turning inside the fuselage three metres further forward.
			var pusher: bool = bool(pr.get("pusher", false))
			if not pusher and bool(pr.get("nacelle", true)):
				var nac := MeshKit.begin()
				MeshKit.cone(nac, 0.95, 0.55, -2.6, 2.4, ppos, 10)
				root.add_child(_mounted(MeshKit.mi(MeshKit.finish(nac, mat_paint), "Nacelle")))
			var hub := Node3D.new()
			hub.name = "Prop"
			hub.position = ppos if pusher else ppos + Vector3(0, 0, -2.8)
			var bst := MeshKit.begin()
			var pr_r: float = pr["r"]
			for bnum in 4:
				var ang := TAU * float(bnum) / 4.0
				var dir := Vector3(cos(ang), sin(ang), 0.0)
				var blade := PackedVector2Array([Vector2(0.30, -0.28), Vector2(pr_r, -0.14),
					Vector2(pr_r, 0.14), Vector2(0.30, 0.30)])
				MeshKit.prism(bst, blade, dir, Vector3(0, 0, 1),
					dir.cross(Vector3(0, 0, 1)).normalized(),
					PackedFloat32Array([0.07, 0.03, 0.03, 0.07]))
			if pusher:
				MeshKit.cone(bst, 0.16, 0.02, 0.0, 0.45, Vector3.ZERO, 8)
			else:
				MeshKit.cone(bst, 0.34, 0.16, -0.5, 0.3, Vector3.ZERO, 8)
			hub.add_child(MeshKit.mi(MeshKit.finish(bst, mat_dark), "Blades"))
			root.add_child(_mounted(hub))
			out["props"].append(hub)

	# ------------------------------------------------------------------ canards
	if sh.has("canard"):
		var cn: Dictionary = sh["canard"]
		var cpoly: Array = cn["poly"]
		var c_xr := 1e9
		var c_zmin := 1e9
		var c_zmax := -1e9
		for pt in cpoly:
			c_xr = minf(c_xr, pt.x)
			c_zmin = minf(c_zmin, pt.y)
			c_zmax = maxf(c_zmax, pt.y)
		var c_hinge := lerpf(c_zmin, c_zmax, 0.40)
		for cside in [1.0, -1.0]:
			var pivot := Node3D.new()
			pivot.name = "Canard" + ("R" if cside > 0 else "L")
			pivot.position = Vector3(c_xr * cside, cn["y"], c_hinge)
			var cnst := MeshKit.begin()
			_add_planform(cnst, cn, cside, Vector3(-c_xr * cside, -cn["y"], -c_hinge))
			pivot.add_child(MeshKit.mi(MeshKit.finish(cnst, mat_paint), "Mesh"))
			root.add_child(pivot)
			out["canards"].append(pivot)
			out["parts"]["canard_" + ("r" if cside > 0 else "l")] = pivot

	# ---------------------------------------------------------------- stabilators
	# Optional. A flying wing has no tailplane at all: it trims and controls on
	# elevons along its own trailing edge, and asking for a stabilator it does
	# not have would only put one there.
	var stb: Dictionary = sh.get("stab", {})
	var poly: Array = stb.get("poly", [])
	var zmin := 1e9
	var zmax := -1e9
	var xr := 1e9
	for p in poly:
		zmin = minf(zmin, p.y)
		zmax = maxf(zmax, p.y)
		xr = minf(xr, p.x)
	if not poly.is_empty() and bool(stb.get("elevator", false)) and poly.size() == 4:
		# A fixed tailplane with an elevator hinged on the back of it, the way
		# a transport, an A-10 or a light aircraft is built. Everything had a
		# fighter's all-moving slab, swinging seventeen degrees each way and
		# scissoring for roll, which nothing of theirs does.
		# poly is (span, chord): root leading, tip leading, tip trailing, root trailing
		var e_root: float = lerpf(float(poly[0].y), float(poly[3].y), 0.70)
		var e_tip: float = lerpf(float(poly[1].y), float(poly[2].y), 0.70)
		var fixed_d: Dictionary = stb.duplicate()
		fixed_d["poly"] = [poly[0], poly[1], Vector2(poly[2].x, e_tip), Vector2(poly[3].x, e_root)]
		var elev_d: Dictionary = stb.duplicate()
		elev_d["poly"] = [Vector2(poly[3].x, e_root), Vector2(poly[2].x, e_tip), poly[2], poly[3]]
		elev_d["t_root"] = float(stb["t_root"]) * 0.7
		elev_d["t_tip"] = float(stb["t_tip"]) * 0.7
		for side in [1.0, -1.0]:
			var fixed_n := Node3D.new()
			fixed_n.name = "Stab" + ("R" if side > 0 else "L")
			var fst := MeshKit.begin()
			_add_planform(fst, fixed_d, side)
			fixed_n.add_child(MeshKit.mi(MeshKit.finish(fst, mat_paint), "Mesh"))
			# the elevator turns about its hinge line, root to tip
			var h0 := Vector3(float(poly[3].x) * side, float(stb["y"]), e_root)
			var h1 := Vector3(float(poly[2].x) * side, float(stb["y"]), e_tip)
			var elev := Node3D.new()
			elev.name = "Elevator"
			elev.position = h0
			elev.set_meta("hinge", (h1 - h0).normalized() * side)
			var est := MeshKit.begin()
			_add_planform(est, elev_d, side, -h0)
			elev.add_child(MeshKit.mi(MeshKit.finish(est, mat_paint), "Mesh"))
			fixed_n.add_child(elev)
			root.add_child(fixed_n)
			out["stabs"].append(elev)
			out["parts"]["stab_" + ("r" if side > 0 else "l")] = fixed_n
	elif not poly.is_empty():
		var hinge_z := lerpf(zmin, zmax, 0.42)
		for side in [1.0, -1.0]:
			var pivot := Node3D.new()
			pivot.name = "Stab" + ("R" if side > 0 else "L")
			pivot.position = Vector3(xr * side, stb["y"], hinge_z)
			var sst := MeshKit.begin()
			_add_planform(sst, stb, side, Vector3(-xr * side, -stb["y"], -hinge_z))
			pivot.add_child(MeshKit.mi(MeshKit.finish(sst, mat_paint), "Mesh"))
			root.add_child(pivot)
			out["stabs"].append(pivot)
			out["parts"]["stab_" + ("r" if side > 0 else "l")] = pivot

	# ---------------------------------------------------------------- gear
	var mat_strut := MeshKit.mat(Color(0.62, 0.64, 0.66), 0.35, 0.85)
	var mat_tyre := MeshKit.mat(Color(0.08, 0.08, 0.09), 0.85, 0.0)
	var gear_doors: Array = []
	var well_st: SurfaceTool = null
	for gi in (spec["gear"] as Array).size():
		var g: Dictionary = spec["gear"][gi]
		var p: Vector3 = g["pos"]
		var glen: float = g["len"]
		var pivot := Node3D.new()
		pivot.name = "Gear"
		var fold: String = String(g.get("fold", ""))
		if fold != "":
			# A leg that stows in a well hangs from up inside the wing or the
			# well, not from the skin: drawn from the belly it folded half its
			# wheel out through the bottom of the aeroplane.
			var leg: float = float(g["pivot_y"]) - p.y
			pivot.position = Vector3(p.x, float(g["pivot_y"]), p.z)
			pivot.set_meta("leg", leg)
			pivot.set_meta("fold", fold)
			pivot.set_meta("fold_sign", -signf(p.x))
			_build_leg(pivot, g, leg, mat_strut, mat_tyre, mat_paint, out)
		else:
			# the leg hangs from the wheel well in the belly down to the axle
			pivot.position = Vector3(p.x, p.y + glen, p.z)
			if bool(g.get("aft", false)):
				pivot.set_meta("aft", true)
			var strut := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.085
			cyl.bottom_radius = 0.065
			cyl.height = glen
			cyl.radial_segments = 8
			strut.mesh = cyl
			strut.material_override = mat_strut
			strut.position = Vector3(0, -glen * 0.5, 0)
			pivot.add_child(strut)
			var wm := MeshInstance3D.new()
			var wc := CylinderMesh.new()
			wc.top_radius = g["r"]
			wc.bottom_radius = g["r"]
			wc.height = g["r"] * 0.66
			wc.radial_segments = 12
			wm.mesh = wc
			wm.material_override = mat_tyre
			wm.rotation_degrees = Vector3(0, 0, 90)
			wm.position = Vector3(0, -glen, 0)
			pivot.add_child(wm)
			out["wheels"].append({"node": wm, "r": g["r"]})
		root.add_child(pivot)
		out["gear"].append(pivot)
	# the doors and wells of the legs that have them, cut from the skin
	var mat_well := MeshKit.mat(Color(0.33, 0.35, 0.37), 0.85, 0.2)
	for z in zones:
		if String(z["kind"]) != "door":
			continue
		var qs: Array = zone_quads.get(z["id"], [])
		if qs.is_empty():
			continue
		var door := FlightDeck.build_door(z, qs, stations, mat_paint, mat_well)
		root.add_child(door)
		gear_doors.append(door)
		if well_st == null:
			well_st = MeshKit.begin()
		var gz: Dictionary = spec["gear"][int(z["gear"])]
		FlightDeck.build_cavity(well_st, z, stations, float(gz["pivot_y"]) + float(gz["r"]) + 0.25)
	if well_st != null:
		root.add_child(MeshKit.mi(MeshKit.finish(well_st, mat_well), "GearWells"))
	out["gear_doors"] = gear_doors
	_add_sponsons(root, out, spec, mat_paint, mat_well)

	# ---------------------------------------------------------------- bays
	var mat_bay := MeshKit.mat(Color(0.09, 0.10, 0.11), 0.8, 0.1)
	# a bay cut from the skin is lined in the light grey bays are painted
	var mat_bay_in := MeshKit.mat(Color(0.52, 0.54, 0.56), 0.7, 0.15)
	for bay in spec["bays"]:
		var doors: Array[Node3D] = []
		if bay.has("skin"):
			# doors cut from the skin over a lined bay (see `FlightDeck.zones`)
			var bst := MeshKit.begin()
			for z in zones:
				if String(z["kind"]) != "bay" or String(z["bay"]) != String(bay["id"]):
					continue
				var qs: Array = zone_quads.get(z["id"], [])
				if qs.is_empty():
					continue
				var door := FlightDeck.build_door(z, qs, stations, mat_paint, mat_bay_in)
				root.add_child(door)
				doors.append(door)
				FlightDeck.build_cavity(bst, z, stations, float(z["top"]))
			root.add_child(MeshKit.mi(MeshKit.finish(bst, mat_bay_in), "BayLining"))
		elif bay["kind"] == "internal":
			var pv: Vector3 = bay["pivot"]
			var span: float = bay["door_span"]
			var dlen: float = bay["door_len"]
			var sides: Array = [-1.0, 1.0]
			if bay.has("side"):
				sides = [float(bay["side"])]
			# recess so the open bay reads as a cavity
			var cheek: bool = bay.get("door_kind", "belly") == "cheek"
			var cav := MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cav.material_override = mat_bay
			if cheek:
				cbox.size = Vector3(span * 0.5, span * 0.9, dlen * 0.92)
				cav.position = pv + Vector3(sides[0] * span * 0.18, -span * 0.42, 0)
			else:
				cbox.size = Vector3(span * (2.0 if sides.size() > 1 else 1.0) * 0.94, 0.62, dlen * 0.94)
				cav.position = pv + Vector3(0.0 if sides.size() > 1 else sides[0] * span * 0.5, 0.30, 0)
			cav.mesh = cbox
			root.add_child(cav)
			for sd in sides:
				var hinge := Node3D.new()
				hinge.name = "Door"
				hinge.position = pv + Vector3(0, 0, 0) if cheek else pv + Vector3(sd * span, 0, 0)
				var plate := MeshInstance3D.new()
				var b := BoxMesh.new()
				if cheek:
					b.size = Vector3(0.06, span, dlen)
					plate.position = Vector3(0, -span * 0.5, 0)
				else:
					b.size = Vector3(span, 0.06, dlen)
					plate.position = Vector3(-sd * span * 0.5, 0, 0)
				plate.mesh = b
				plate.material_override = MeshKit.panelled(paint.darkened(0.06), 0.45, 0.06, 0.9)
				hinge.add_child(plate)
				hinge.set_meta("side", sd)
				root.add_child(hinge)
				doors.append(hinge)
		out["doors"][bay["id"]] = doors
		# stores
		var idx := 0
		for stn in bay["stations"]:
			var holder := Node3D.new()
			holder.name = "Store"
			_mounted(holder)
			# Hung off the wing the model actually has. The pylon positions are
			# authored by eye, and on a cropped-delta planform they missed: an
			# F-16's wingtip rails sat thirty centimetres outboard of the tip
			# and nearly two metres ahead of the tip chord, so the Sidewinders
			# floated in clear air beside the aeroplane. Anything on the wing is
			# now put back on it, with the authored position only saying WHICH
			# station it is.
			var pos: Vector3 = stn["pos"]
			if bay["kind"] == "external":
				pos = _on_wing(raw_poly, float(wing["y"]), pos,
					bool(stn.get("tip", false)),
					float(WeaponSpec.get_spec(String(stn["weapon"])).get("length", 3.0)))
			holder.position = pos
			if bay["kind"] == "external" and not stn.get("tip", false) and not stn.get("rack", false):
				var pyl := MeshInstance3D.new()
				var pb := BoxMesh.new()
				# tall enough to actually reach the wing it hangs from, rather
				# than stopping short and leaving the store floating
				pb.size = Vector3(0.16, maxf(float(wing["y"]) - pos.y, 0.42) + 0.16, 1.1)
				pyl.mesh = pb
				pyl.material_override = mat_paint
				pyl.position = Vector3(0, pb.size.y * 0.5 + 0.10, 0)
				holder.add_child(pyl)
			holder.visible = bay["kind"] == "external"
			var mi := MeshKit.mi(WeaponSpec.build_mesh(stn["weapon"]), "Round")
			mi.rotation_degrees = Vector3(0, 0, 0)
			holder.add_child(mi)
			root.add_child(holder)
			out["stores"][str(bay["id"], "#", idx)] = holder
			idx += 1

	# ---------------------------------------------------------------- lights
	# On the wingtip the aeroplane actually has. Placed from the span in the
	# data and the leading-edge z, a navigation light on a swept wing ended up
	# outboard of the tip and a metre or two ahead of it -- a red lamp hanging
	# in the air off the F-16's wing with nothing under it.
	var tip_x: float = _tip_x(raw_poly)
	var tip_c: Vector2 = _chord_at(raw_poly, tip_x)
	for l in [[-1.0, Color(1.0, 0.15, 0.15)], [1.0, Color(0.2, 1.0, 0.35)]]:
		var lm := bulb(l[1])
		lm.position = Vector3(float(l[0]) * tip_x, float(wing["y"]) + 0.05,
			lerpf(tip_c.x, tip_c.y, 0.62))
		root.add_child(_mounted(lm))
		out["lights"].append(lm)

	# ------------------------------------------------- cockpit furniture
	# Everything is placed relative to the eye point, because a glare shield a
	# few centimetres out of place fills the whole first-person view.
	var eye: Vector3 = eye_of(sh)
	var coam := MeshKit.begin()
	# The glareshield, the rails down both sides and the walls and floor under
	# them, each as wide as the hood (or the cabin) is there all the way
	# along. As boxes of one width they stood out through the glass and skin.
	var glare_z: float = maxf(eye.z - 1.12, minf(cp["z0"], cp["z1"]) + 0.12)
	var floor_y: float = eye.y - 0.96
	var tz1: float = maxf(cp["z0"], cp["z1"]) - 0.22
	if opens and blend.is_empty():
		tz1 = lerpf(float(cp["z0"]), float(cp["z1"]), WELL[2]) + 0.01
	var rail_y: float = eye.y - 0.36
	var tub := MeshKit.begin()
	var side_w := func(z: float) -> float:
		if not blend.is_empty():
			return 0.62
		if not opens:
			return clampf(_half_width(_section_at(stations, z), rail_y - 0.1, 0.07), 0.10, 0.66)
		var t: float = clampf(inverse_lerp(float(cp["z0"]), float(cp["z1"]), z), 0.0, 1.0)
		return clampf(_hood_w(cp, t) * 0.90, 0.10, 0.66)
	# The edge of the hole in the skin (x out, y up), which is what the rails
	# lie on: level with the eye's own height instead they stood ten
	# centimetres proud of it with daylight all round, and he and his seat
	# looked to be sitting on top of the aeroplane.
	var lip_at := func(z: float) -> Vector2:
		if not opens or not blend.is_empty():
			return Vector2(side_w.call(z), rail_y)
		return _lip(stations, cp, z) + Vector2(0.006, 0.006)
	var up3 := Vector3.UP
	var glare_y: float = eye.y - 0.31
	# the instruments hang under its edge, far enough ahead of him to be
	# read without looking down into his lap
	var glare_end: float = maxf(eye.z - 0.66, glare_z + 0.12)
	var sill_low: float = eye.y - 0.60       # the panel stops over his knees
	var cuts: Array = [glare_z]
	while float(cuts[cuts.size() - 1]) < tz1 - 0.01:
		var zc: float = float(cuts[cuts.size() - 1])
		cuts.append(glare_end if zc < glare_end - 0.01 and zc + 0.17 > glare_end else minf(zc + 0.16, tz1))
	for ci in cuts.size() - 1:
		var za: float = cuts[ci]
		var zb: float = cuts[ci + 1]
		var wa: float = side_w.call(za)
		var wb: float = side_w.call(zb)
		if zb <= glare_end + 0.001:
			MeshKit.quad_n(coam, Vector3(-wa, glare_y, za), Vector3(wa, glare_y, za),
				Vector3(wb, glare_y, zb), Vector3(-wb, glare_y, zb), up3)
		MeshKit.quad_n(tub, Vector3(-wa, floor_y, za), Vector3(wa, floor_y, za),
			Vector3(wb, floor_y, zb), Vector3(-wb, floor_y, zb), up3)
		for sx: float in [-1.0, 1.0]:
			var ia: float = maxf(wa - 0.09, 0.04)
			var ib: float = maxf(wb - 0.09, 0.04)
			var ra: Vector2 = lip_at.call(za)
			var rb: Vector2 = lip_at.call(zb)
			MeshKit.quad_n(coam, Vector3(sx * ra.x, ra.y, za), Vector3(sx * ia, ra.y, za),
				Vector3(sx * ib, rb.y, zb), Vector3(sx * rb.x, rb.y, zb), up3)
			MeshKit.quad_n(coam, Vector3(sx * ia, ra.y, za), Vector3(sx * ia, floor_y, za),
				Vector3(sx * ib, floor_y, zb), Vector3(sx * ib, rb.y, zb), Vector3(-sx, 0, 0))
			if zb <= glare_end + 0.001:
				MeshKit.quad_n(coam, Vector3(sx * ra.x, ra.y, za), Vector3(sx * wa, glare_y, za),
					Vector3(sx * wb, glare_y, zb), Vector3(sx * rb.x, rb.y, zb), Vector3(sx, 0, 0))
	# the panel under the edge of the glareshield, and its front edge
	var ge: float = side_w.call(glare_end)
	MeshKit.quad_n(coam, Vector3(-ge, glare_y, glare_end), Vector3(ge, glare_y, glare_end),
		Vector3(ge, glare_y - 0.05, glare_end), Vector3(-ge, glare_y - 0.05, glare_end), Vector3(0, 0, 1))
	MeshKit.quad_n(coam, Vector3(-ge, glare_y - 0.05, glare_end - 0.06), Vector3(ge, glare_y - 0.05, glare_end - 0.06),
		Vector3(ge, sill_low, glare_end - 0.06), Vector3(-ge, sill_low, glare_end - 0.06), Vector3(0, 0, 1))
	var gw0: float = side_w.call(glare_z)
	# and past it the well his feet go into, as far as where the skin has
	# come down to the floor (`_cut_cockpit`)
	var well_z: float = glare_z
	if opens:
		for st0: Array in stations:
			if (float(st0[0]) - float(cp["z0"])) / maxf(float(cp["z1"]) - float(cp["z0"]), 0.001) >= CUT_FULL:
				well_z = maxf(float(st0[0]) + 0.01, glare_z)
				break
	MeshKit.quad_n(coam, Vector3(-ge, sill_low, glare_end - 0.06), Vector3(ge, sill_low, glare_end - 0.06),
		Vector3(ge, floor_y, well_z), Vector3(-ge, floor_y, well_z), Vector3(0, 0, 1))
	MeshKit.quad_n(coam, Vector3(-gw0, glare_y, glare_z), Vector3(gw0, glare_y, glare_z),
		Vector3(lip_at.call(glare_z).x, lip_at.call(glare_z).y - 0.03, glare_z), Vector3(-lip_at.call(glare_z).x, lip_at.call(glare_z).y - 0.03, glare_z), Vector3(0, 0, -1))
	# The head-up display: its projector on the glareshield, and the glass
	# over it in a thin frame, as wide as the symbols drawn on it
	# (`HUD.HUD_HALF_ANGLE`) and no wider. It was a pair of posts a metre
	# apart standing in the air. Only drawn with the camera in the seat
	# (`Aircraft._refresh_crew`).
	var bow := MeshKit.begin()
	var hd_d: float = minf(0.85, eye.z - glare_z - 0.06)
	var hd_z: float = eye.z - hd_d
	var hd_w: float = tan(HUD.HUD_HALF_ANGLE) * hd_d + 0.012
	var hd_lo: float = eye.y - hd_w - 0.012
	var hd_hi: float = eye.y + hd_w
	var bev: float = hd_w * 0.42
	var outline: Array = [Vector2(-hd_w * 0.82, hd_lo - 0.05), Vector2(-hd_w, hd_lo + bev), Vector2(-hd_w, hd_hi - bev),
		Vector2(-hd_w + bev, hd_hi), Vector2(hd_w - bev, hd_hi), Vector2(hd_w, hd_hi - bev),
		Vector2(hd_w, hd_lo + bev), Vector2(hd_w * 0.82, hd_lo - 0.05)]
	for k in outline.size() - 1:
		var o0: Vector2 = outline[k]
		var o1: Vector2 = outline[k + 1]
		MeshKit.rod(bow, Vector3(o0.x, o0.y, hd_z), Vector3(o1.x, o1.y, hd_z), 0.0045, 0.0045, 6)
	MeshKit.box(bow, Vector3(hd_w * 1.7, maxf(hd_lo - glare_y, 0.02), 0.20),
		Vector3(0.0, (hd_lo + glare_y) * 0.5, hd_z + 0.04))
	var bow_mi := MeshKit.mi(MeshKit.finish(bow, MeshKit.mat(Color(0.085, 0.09, 0.095), 0.92, 0.0)), "Bow")
	bow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bow_mi.visible = false
	if sh.has("windows"):
		bow_mi.free()      # its windows have posts of their own
	else:
		root.add_child(bow_mi)
		out["cockpit_parts"].append(bow_mi)
		out["bow"] = bow_mi
	var coam_mi := MeshKit.mi(MeshKit.finish(coam, MeshKit.mat(Color(0.085, 0.09, 0.095), 0.92, 0.0)), "Coaming")
	coam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(coam_mi)
	out["cockpit_parts"].append(coam_mi)

	# ---- cockpit tub and seat -------------------------------------------
	# (floor and walls above, with the coaming) the bulkhead behind
	var bw: float = side_w.call(tz1)
	var back_y: float = lip_at.call(tz1).y
	MeshKit.quad_n(tub, Vector3(-bw, floor_y, tz1), Vector3(bw, floor_y, tz1),
		Vector3(bw, back_y, tz1), Vector3(-bw, back_y, tz1), Vector3(0, 0, -1))
	# under the eye: it was a metre and more behind it, so the man in the
	# aeroplane sat well aft of where his own view was from
	var seat_z: float = eye.z + 0.12
	# what is behind him under a long hood: a deck over the avionics
	if tz1 - seat_z > 0.75:
		var bz: float = seat_z + 0.45
		var b0: float = side_w.call(bz) - 0.09
		var b1: float = maxf(bw - 0.09, 0.04)
		var by: float = minf(lip_at.call(bz).y, back_y) - 0.02
		MeshKit.quad_n(tub, Vector3(-b0, by, bz), Vector3(b0, by, bz), Vector3(b1, by, tz1), Vector3(-b1, by, tz1), up3)
		MeshKit.quad_n(tub, Vector3(-b0, by, bz), Vector3(b0, by, bz), Vector3(b0, floor_y, bz), Vector3(-b0, floor_y, bz),
			Vector3(0, 0, -1))
	var tub_mi := MeshKit.mi(MeshKit.finish(tub,
		MeshKit.mat(Color(0.055, 0.06, 0.065), 0.95, 0.0)), "CockpitTub")
	tub_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tub_mi)
	out["cockpit_parts"].append(tub_mi)

	# ejection seat: pan, back, headbox
	var seat := MeshKit.begin()
	MeshKit.box(seat, Vector3(0.52, 0.09, 0.52), Vector3(0, floor_y + 0.20, seat_z))
	MeshKit.box(seat, Vector3(0.52, 0.72, 0.10), Vector3(0, floor_y + 0.56, seat_z + 0.28))
	MeshKit.box(seat, Vector3(0.40, 0.24, 0.14), Vector3(0, floor_y + 0.98, seat_z + 0.26))
	for sx in [-1.0, 1.0]:
		MeshKit.box(seat, Vector3(0.07, 0.50, 0.30), Vector3(sx * 0.26, floor_y + 0.50, seat_z + 0.10))
	var seat_mi := MeshKit.mi(MeshKit.finish(seat,
		MeshKit.mat(Color(0.10, 0.11, 0.12), 0.85, 0.0)), "Seat")
	seat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(seat_mi)
	out["cockpit_parts"].append(seat_mi)
	# where a seated figure's backside goes, which is not where the eye goes
	out["seat"] = Vector3(0, floor_y + 0.25, seat_z - 0.04)

	# where the controls and the instruments go, for whoever comes near enough
	# to see them (`FlightControls`)
	out["controls_at"] = {"deck": false, "floor": floor_y, "seats": [out["seat"]], "half": side_w.call(eye.z - 0.2),
		"panel": Rect2(-ge + 0.09, sill_low, ge * 2.0 - 0.18, glare_y - 0.05 - sill_low), "panel_z": glare_end - 0.055,
		"well_z": well_z}

	# A flight deck has its own furniture (see `FlightDeck.build_deck`): a
	# fighter's tub, ejection seat and coaming in the middle of an airliner's
	# nose were what its captain used to sit in.
	if deck:
		for part in out["cockpit_parts"]:
			root.remove_child(part)
			(part as Node).free()
		out["cockpit_parts"] = deck_parts
		out.erase("bow")
	# A drone has no cockpit to furnish. The seat and the eye point are kept --
	# the first-person view is the nose camera -- but nothing is built there.
	if unmanned:
		for part in out["cockpit_parts"]:
			root.remove_child(part)
			(part as Node).free()
		out["cockpit_parts"] = []
		out.erase("bow")
		out.erase("controls_at")
		_add_sensor_ball(root, sh, mat_dark, mat_glass)

	# The tailhook: under the tail, stowed up flat along the underside with its
	# striped shank and hook point showing, and swung down on its pivot to
	# trail behind for a wire (`Aircraft.hook_tip`). It hung from the middle
	# of the fuselage's depth, inside the skin, and was swung *up* when it was
	# lowered: nobody ever saw one.
	if bool(spec.get("hook", false)) and not unmanned:
		var tail_z: float = sections[sections.size() - 1][0]
		var body_l: float = tail_z - float(sections[0][0])
		var hl: float = clampf(body_l * 0.15, 1.8, 3.1)
		var pz: float = tail_z - hl - 0.7
		var sec: Array = _section_at(stations, pz)
		var hook := Node3D.new()
		hook.name = "HookPivot"
		hook.position = Vector3(0, float(sec[3]) - float(sec[2]) * 0.97 - 0.07, pz)
		var mat_steel := MeshKit.mat(Color(0.22, 0.22, 0.23), 0.45, 0.7)
		var mat_w := MeshKit.mat(Color(0.88, 0.88, 0.86), 0.6, 0.1)
		var mat_k := MeshKit.mat(Color(0.06, 0.06, 0.07), 0.6, 0.1)
		var sw := MeshKit.begin()
		var sk := MeshKit.begin()
		# the shank in bands, black and white, tapering toward the point
		var bands := 7
		for k in bands:
			var z0: float = hl * 0.86 * float(k) / float(bands)
			var z1: float = hl * 0.86 * float(k + 1) / float(bands)
			var wd: float = lerpf(0.16, 0.10, float(k) / float(bands))
			MeshKit.box(sw if k % 2 == 0 else sk, Vector3(wd, wd * 0.8, z1 - z0), Vector3(0, 0, (z0 + z1) * 0.5))
		# the pivot fitting, and the hook point: a heavy shoe turned down
		var hst := MeshKit.begin()
		MeshKit.box(hst, Vector3(0.34, 0.16, 0.28), Vector3(0, 0.02, 0.0))
		MeshKit.box(hst, Vector3(0.22, 0.14, hl * 0.16), Vector3(0, -0.02, hl * 0.92))
		MeshKit.box(hst, Vector3(0.20, 0.14, 0.12), Vector3(0, -0.10, hl - 0.05))
		hook.add_child(MeshKit.mi(MeshKit.finish(sw, mat_w), "HookShankW"))
		hook.add_child(MeshKit.mi(MeshKit.finish(sk, mat_k), "HookShankK"))
		hook.add_child(MeshKit.mi(MeshKit.finish(hst, mat_steel), "Hook"))
		root.add_child(hook)
		out["hook"] = hook
		out["hook_len"] = hl

	# The tip vortex leaves the trailing edge of the tip, not a point abeam it.
	out["tips"] = [Vector3(tip_x, float(wing["y"]), lerpf(tip_c.x, tip_c.y, 0.92)),
		Vector3(-tip_x, float(wing["y"]), lerpf(tip_c.x, tip_c.y, 0.92))]
	# Where the navigation lamps go, so the aeroplane hangs them off the wing
	# rather than off half the span in the data table.
	out["nav_tips"] = [Vector3(-tip_x, float(wing["y"]) + 0.05, lerpf(tip_c.x, tip_c.y, 0.62)),
		Vector3(tip_x, float(wing["y"]) + 0.05, lerpf(tip_c.x, tip_c.y, 0.62))]
	out["cockpit"] = eye if not unmanned else Vector3(0.0, cp["y"] - 0.10, lerpf(cp["z0"], cp["z1"], 0.34))
	# The crew, hidden until an aircraft has somebody in it: a model built
	# for a parked line or a hangar is empty. The first is whoever sits at
	# the eye point. A captain sits on the left, his first officer on the
	# right; the eye goes in the captain's seat.
	var crew: Array = []
	if deck:
		var fd: Dictionary = FlightDeck.deck_of(spec)
		var hips := Vector3(-float(fd["seat_x"]), float(fd["hips_y"]), float(fd["hips_z"]))
		out["seat"] = hips
		out["cockpit"] = hips + Vector3(0, 0.75, -0.08)
		out["controls_at"] = {"deck": true, "floor": float(fd["floor"]), "seats": [hips, Vector3(-hips.x, hips.y, hips.z)],
			"half": _half_width(_section_at(stations, hips.z - 0.75), float(fd["floor"]) + 0.08, FlightDeck.LINING),
			"glare": float(fd["glareshield"]), "panel_z": float(fd["panel_z"])}
		for side in [-1.0, 1.0]:
			var fig: Node3D = FlightDeck.crew_figure("airline", side, hash(str(spec.get("name", "")) + str(side)))
			fig.position = Vector3(side * float(fd["seat_x"]), hips.y, hips.z)
			crew.append(fig)
	elif not unmanned:
		var fig1: Node3D = FlightDeck.crew_figure("aircrew", 1.0, hash(str(spec.get("name", ""))))
		fig1.position = out["seat"]
		crew.append(fig1)
	for f in crew:
		(f as Node3D).visible = false
		root.add_child(f)
	out["crew"] = crew
	RefuelGear.build(root, out, spec, {"paint": mat_paint, "dark": mat_dark, "glass": mat_glass})
	_hang_on_wings(root, out, sh)
	_add_chin_gun(root, sh, mat_dark, out)
	# what only this airframe has, drawn by its own model file
	# (`scripts/aircraft/models/`, `JetSpec.details_of`)
	var dt: GDScript = JetSpec.details_of(String(spec.get("id", "")))
	if dt != null:
		dt.call("details", root, out, {"paint": mat_paint, "dark": mat_dark, "glass": mat_glass})
	return out

static var _flame_mat: ShaderMaterial = null
static var _glow_mat: ShaderMaterial = null

## How far behind the middle of a round nozzle, and behind the hinges of a flat one's
## flaps, its plume begins: inside it, where the lip hides the start.
const PLUME_IN := 0.70
const FLAT_IN := 0.50

## What a reheated engine throws out behind it, in the shape of what it comes out of:
## round out of a round nozzle of radius `nr`, a flat sheet from between two flaps that
## goes to an oval as it leaves them. No wider than the throat until it is clear of the
## lip; only then does it swell, and burn away to nothing. It was one round cone for
## every engine, wider than any of them: on the F-22 it stood out through both flaps.
static func _plume(nr: float, flat: bool) -> ArrayMesh:
	var rings: Array = []
	# [how far back, half width, half height, how square (2 is round)]
	var shape: Array = [[0.0, 0.60, 0.60, 2.0], [0.40, 0.60, 0.60, 2.0], [1.0, 0.72, 0.72, 2.0],
		[1.9, 0.66, 0.66, 2.0], [3.2, 0.38, 0.38, 2.0], [4.2, 0.05, 0.05, 2.0]]
	var k: float = nr
	if flat:
		k = 1.0
		shape = [[0.0, 0.50, 0.12, 9.0], [0.62, 0.50, 0.12, 9.0], [1.2, 0.53, 0.18, 5.0],
			[2.1, 0.45, 0.17, 3.0], [3.2, 0.27, 0.10, 2.4], [4.2, 0.05, 0.02, 2.0]]
	for q: Array in shape:
		rings.append(MeshKit.ring(float(q[1]) * k, float(q[2]) * k, 0.0, q[0], q[3], 20))
	var st := MeshKit.begin()
	MeshKit.loft(st, rings, Vector3(0, 0, 2.1), false, false)
	return MeshKit.finish(st, _burning())

## Afterburner plume. A flat additive cone just reads as a grey paper cone, so
## this shades along the axis: white hot at the throat, through the blue
## stoichiometric core, out to orange, with shock diamonds and an edge falloff
## so it looks like a volume of burning gas.
##
## One for every engine there is: how hot each burns is its own mesh's
## (`Aircraft._burn`). Each aircraft had a shader of its own for it, and that
## was put through the compiler every time one was built.
static func _burning() -> ShaderMaterial:
	if _flame_mat != null:
		return _flame_mat
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float plume_len = 4.2;
instance uniform float heat : hint_range(0.0, 1.0) = 1.0;
instance uniform float flicker = 0.0;
varying float axial;
varying float radial;
void vertex() {
	axial = clamp(VERTEX.z / plume_len, 0.0, 1.0);
	radial = clamp(length(VERTEX.xy) / max(plume_len * 0.16, 0.001), 0.0, 1.0);
}
void fragment() {
	float t = axial;
	vec3 core = vec3(1.00, 0.96, 0.90);
	vec3 blue = vec3(0.42, 0.62, 1.00);
	vec3 warm = vec3(1.00, 0.46, 0.12);
	vec3 col = mix(core, blue, smoothstep(0.02, 0.22, t));
	col = mix(col, warm, smoothstep(0.45, 0.95, t));
	// shock diamonds down the first half of the plume
	float diamonds = 0.55 + 0.45 * sin(t * 34.0) * exp(-t * 5.0);
	float edge = 1.0 - smoothstep(0.35, 1.0, radial);
	float fade = (1.0 - smoothstep(0.55, 1.0, t)) * (0.35 + 0.65 * heat);
	ALBEDO = col * diamonds;
	ALPHA = edge * fade * (0.85 + flicker);
}
"""
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = sh
	_flame_mat.set_shader_parameter("plume_len", 4.2)
	# over the cloud deck and the air shells, as the smoke trails are
	_flame_mat.render_priority = 6
	return _flame_mat

## What a reheated engine shows up its tailpipe, as bright as it is running.
static func _glowing() -> ShaderMaterial:
	if _glow_mat != null:
		return _glow_mat
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform vec3 albedo : source_color = vec3(0.05, 0.03, 0.02);
uniform vec3 glow : source_color = vec3(0.55, 0.16, 0.05);
instance uniform float lit = 2.0;
void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = 0.4;
	EMISSION = glow * lit;
}
"""
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = sh
	return _glow_mat

static var _bulb_mesh: SphereMesh = null
static var _bulb_mats := {}

## A lamp on the skin, of `colour`: the one bulb, whatever it is on.
static func bulb(colour: Color) -> MeshInstance3D:
	if _bulb_mesh == null:
		_bulb_mesh = SphereMesh.new()
		_bulb_mesh.radius = 0.09
		_bulb_mesh.height = 0.18
		_bulb_mesh.radial_segments = 6
		_bulb_mesh.rings = 4
	if not _bulb_mats.has(colour):
		_bulb_mats[colour] = MeshKit.mat(Color.BLACK, 0.4, 0.0, colour)
	var mi := MeshInstance3D.new()
	mi.mesh = _bulb_mesh
	mi.material_override = _bulb_mats[colour]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## A leg that stows in a well: oleo, a bogie of one or two wheels (child 1, so
## `Aircraft._draw_oleo` can slide it), a drag brace and, for a main leg, the
## door on its outer face that closes the slot it folds into.
static func _build_leg(pivot: Node3D, g: Dictionary, leg: float, mat_strut: Material,
		mat_tyre: Material, mat_paint: Material, out: Dictionary) -> void:
	var r: float = g["r"]
	if String(g["fold"]) == "up":
		_build_lift_leg(pivot, g, leg, mat_strut, mat_tyre, out)
		return
	var sr: float = clampf(r * 0.2, 0.08, 0.15)
	var strut := MeshInstance3D.new()
	strut.name = "Strut"
	var cyl := CylinderMesh.new()
	cyl.top_radius = sr
	cyl.bottom_radius = sr * 0.85
	cyl.height = leg
	cyl.radial_segments = 10
	strut.mesh = cyl
	strut.material_override = mat_strut
	strut.position = Vector3(0, -leg * 0.5, 0)
	pivot.add_child(strut)
	var bogie := Node3D.new()
	bogie.name = "Bogie"
	bogie.position = Vector3(0, -leg, 0)
	pivot.add_child(bogie)
	var parts := MeshKit.begin()
	var twin: bool = bool(g.get("twin", false))
	var wx: float = r * 0.36 + 0.07 if twin else 0.0
	# chrome slider out of the oleo, the axle and a torque link
	MeshKit.box(parts, Vector3(sr * 1.3, 0.55, sr * 1.3), Vector3(0, 0.28, 0))
	MeshKit.box(parts, Vector3(wx * 2.0 + 0.1, 0.11, 0.11), Vector3.ZERO)
	MeshKit.box(parts, Vector3(0.05, 0.32, 0.05), Vector3(0, 0.22, -sr - 0.06))
	bogie.add_child(MeshKit.mi(MeshKit.finish(parts, mat_strut), "Axle"))
	var mat_hub := MeshKit.mat(Color(0.70, 0.71, 0.73), 0.4, 0.7)
	for side in ([-1.0, 1.0] if twin else [0.0]):
		var wm := MeshInstance3D.new()
		var wc := CylinderMesh.new()
		wc.top_radius = r
		wc.bottom_radius = r
		wc.height = r * 0.62
		wc.radial_segments = 16
		wm.mesh = wc
		wm.material_override = mat_tyre
		wm.rotation_degrees = Vector3(0, 0, 90)
		wm.position = Vector3(float(side) * wx, 0, 0)
		var hub := MeshInstance3D.new()
		var hc := CylinderMesh.new()
		hc.top_radius = r * 0.55
		hc.bottom_radius = r * 0.55
		hc.height = r * 0.64
		hc.radial_segments = 12
		hub.mesh = hc
		hub.material_override = mat_hub
		wm.add_child(hub)
		bogie.add_child(wm)
		out["wheels"].append({"node": wm, "r": r})
	# a drag brace from the leg back up to the structure
	var fold: String = g["fold"]
	var brace := MeshKit.begin()
	var b0 := Vector3(0, -leg * 0.55, 0)
	var b1 := Vector3(0, -0.05, 0.3) if fold == "fwd" else Vector3(0, -0.05, -leg * 0.35)
	MeshKit.rod(brace, b0, b1, 0.045, 0.045, 6)
	pivot.add_child(MeshKit.mi(MeshKit.finish(brace, mat_strut), "Brace"))
	if fold == "in":
		# outer face of the leg: flush under the wing once it is folded
		var s: float = signf(float((g["pos"] as Vector3).x))
		var ld := MeshKit.begin()
		MeshKit.box(ld, Vector3(0.04, leg * 0.82, 0.62), Vector3(s * (sr + 0.06), -leg * 0.45, 0))
		pivot.add_child(MeshKit.mi(MeshKit.finish(ld, mat_paint), "LegDoor"))

## A transport's main leg, which goes straight up and down: a short stout oleo
## with its wheels one behind the other (`tandem`, half the distance between
## them) or side by side (`abreast`, how many).
static func _build_lift_leg(pivot: Node3D, g: Dictionary, leg: float, mat_strut: Material, mat_tyre: Material, out: Dictionary) -> void:
	var r: float = g["r"]
	pivot.set_meta("down_y", pivot.position.y)
	pivot.set_meta("lift", float(g["lift"]))
	var strut := MeshInstance3D.new()
	strut.name = "Strut"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.15
	cyl.bottom_radius = 0.12
	cyl.height = leg
	cyl.radial_segments = 12
	strut.mesh = cyl
	strut.material_override = mat_strut
	strut.position = Vector3(0, -leg * 0.5, 0)
	pivot.add_child(strut)
	var bogie := Node3D.new()
	bogie.name = "Bogie"
	bogie.position = Vector3(0, -leg, 0)
	pivot.add_child(bogie)
	var spots: Array = []
	var wide: float = r * 0.62
	var beam := MeshKit.begin()
	if g.has("tandem"):
		var tz: float = g["tandem"]
		spots = [Vector3(0, 0, -tz), Vector3(0, 0, tz)]
		MeshKit.box(beam, Vector3(0.20, 0.18, tz * 2.0), Vector3.ZERO)
	else:
		var many: int = int(g.get("abreast", 2))
		wide = r * 0.54
		for k in many:
			spots.append(Vector3((float(k) - float(many - 1) * 0.5) * (wide + 0.08), 0, 0))
		MeshKit.box(beam, Vector3(float(many) * (wide + 0.08), 0.13, 0.13), Vector3.ZERO)
		MeshKit.box(beam, Vector3(0.18, 0.20, 0.62), Vector3(0, r * 0.2, -0.2))
	bogie.add_child(MeshKit.mi(MeshKit.finish(beam, mat_strut), "Axle"))
	var mat_hub := MeshKit.mat(Color(0.70, 0.71, 0.73), 0.4, 0.7)
	for at: Vector3 in spots:
		var wm := MeshInstance3D.new()
		var wc := CylinderMesh.new()
		wc.top_radius = r
		wc.bottom_radius = r
		wc.height = wide
		wc.radial_segments = 18
		wm.mesh = wc
		wm.material_override = mat_tyre
		wm.rotation_degrees = Vector3(0, 0, 90)
		wm.position = at
		var hub := MeshInstance3D.new()
		var hc := CylinderMesh.new()
		hc.top_radius = r * 0.55
		hc.bottom_radius = r * 0.55
		hc.height = wide + 0.02
		hc.radial_segments = 12
		hub.mesh = hc
		hub.material_override = mat_hub
		wm.add_child(hub)
		bogie.add_child(wm)
		out["wheels"].append({"node": wm, "r": r})

## The bulge along each side of a transport's belly that its main wheels go up
## into: faired into the body at both ends, open underneath where the wheels
## are, with a well up inside and two doors along each opening.
static func _add_sponsons(root: Node3D, out: Dictionary, spec: Dictionary, mat_paint: Material, mat_well: Material) -> void:
	var sp: Dictionary = (spec["shape"] as Dictionary).get("sponsons", {})
	if sp.is_empty():
		return
	var z0: float = sp["z0"]
	var z1: float = sp["z1"]
	var taper: float = sp["taper"]
	var dr: Vector2 = sp["door"]
	var rd: float = sp["round"]
	var top: float = sp["top"]
	var bot: float = sp["bot"]
	var tuck: Vector2 = sp["tuck"]
	var skin := MeshKit.begin()
	var well := MeshKit.begin()
	for s: float in [-1.0, 1.0]:
		var holes: Array = []
		for g: Dictionary in spec["gear"]:
			var gp: Vector3 = g["pos"]
			if String(g.get("fold", "")) == "up" and gp.x * s > 0.0:
				var half: float = float(g["r"]) + float(g.get("tandem", 0.0)) + 0.10
				holes.append(Vector2(gp.z - half, gp.z + half))
		var zs: Array = []
		for k in 11:
			zs.append(z0 + taper * float(k) / 10.0)
			zs.append(z1 - taper * float(k) / 10.0)
		for h: Vector2 in holes:
			zs.append(h.x)
			zs.append(h.y)
		zs.sort()
		var over: Array = []
		var band: Array = []
		var under: Array = []
		for z: float in zs:
			# how much of its full size it is there
			var e: float = clampf(minf(z - z0, z1 - z) / taper, 0.0, 1.0)
			var k: float = sqrt(maxf(1.0 - (1.0 - e) * (1.0 - e), 0.0))
			var xi: float = dr.x - 0.55
			var xe: float = lerpf(xi, dr.y, k)
			var mid: float = (top + bot) * 0.5
			var hh: float = (top - bot) * 0.5 * k
			var line: Array = [Vector3(s * (xi - 0.15), mid + hh + 0.12 * k, z)]
			for q in 13:
				var a: float = PI * 0.5 - PI * float(q) / 12.0
				line.append(Vector3(s * (xe + rd * k * pow(maxf(cos(a), 0.0), 0.8)),
					mid + hh * signf(sin(a)) * pow(absf(sin(a)), 0.8), z))
			over.append(line)
			band.append([line[13], Vector3(s * lerpf(xi, dr.x, k), mid - hh, z)])
			under.append([band[band.size() - 1][1], Vector3(s * lerpf(xi - 0.2, tuck.x, k), lerpf(mid, tuck.y, k), z)])
		_sheet(skin, over, s > 0.0)
		_sheet(skin, under, s > 0.0)
		for i in zs.size() - 1:
			var zm: float = (float(zs[i]) + float(zs[i + 1])) * 0.5
			if float(zs[i + 1]) - float(zs[i]) < 0.001 or holes.any(func(h: Vector2) -> bool: return zm > h.x and zm < h.y):
				continue
			MeshKit.quad_n(skin, band[i][0], band[i][1], band[i + 1][1], band[i + 1][0], Vector3.DOWN)
		for h: Vector2 in holes:
			var roof: float = top - 0.05
			var xo: float = dr.y + 0.03
			# the well: roof, both ends, and the two sides
			MeshKit.quad_n(well, Vector3(s * dr.x, roof, h.x), Vector3(s * xo, roof, h.x), Vector3(s * xo, roof, h.y), Vector3(s * dr.x, roof, h.y), Vector3.DOWN)
			for zz: Array in [[h.x, 1.0], [h.y, -1.0]]:
				MeshKit.quad_n(well, Vector3(s * dr.x, roof, zz[0]), Vector3(s * xo, roof, zz[0]), Vector3(s * xo, bot, zz[0]),
					Vector3(s * dr.x, bot, zz[0]), Vector3(0, 0, zz[1]))
			for xx: Array in [[xo, -s], [dr.x, s]]:
				MeshKit.quad_n(well, Vector3(s * float(xx[0]), roof, h.x), Vector3(s * float(xx[0]), roof, h.y), Vector3(s * float(xx[0]), bot, h.y),
					Vector3(s * float(xx[0]), bot, h.x), Vector3(xx[1], 0, 0))
			# a door down each edge of it, meeting in the middle
			var meet: float = (dr.x + dr.y) * 0.5
			for d: Array in [[dr.y, 1.0], [dr.x, -1.0]]:
				var hinge := Node3D.new()
				hinge.name = "GearDoor"
				hinge.position = Vector3(s * float(d[0]), bot, h.x)
				var w: float = s * (meet - float(d[0]) + float(d[1]) * 0.006)
				var l: float = h.y - h.x
				var ost := MeshKit.begin()
				var ist := MeshKit.begin()
				MeshKit.quad_n(ost, Vector3.ZERO, Vector3(w, 0, 0), Vector3(w, 0, l), Vector3(0, 0, l), Vector3.DOWN)
				MeshKit.quad_n(ist, Vector3(0, 0.035, 0), Vector3(w, 0.035, 0), Vector3(w, 0.035, l), Vector3(0, 0.035, l), Vector3.UP)
				MeshKit.quad_n(ist, Vector3(w, 0, 0), Vector3(w, 0.035, 0), Vector3(w, 0.035, l), Vector3(w, 0, l), Vector3(signf(w), 0, 0))
				hinge.add_child(MeshKit.mi(MeshKit.finish(ost, mat_paint), "Skin"))
				hinge.add_child(MeshKit.mi(MeshKit.finish(ist, mat_well), "Inner"))
				hinge.set_meta("axis", Vector3(0, 0, 1))
				hinge.set_meta("ang", deg_to_rad(86.0) * s * float(d[1]))
				hinge.set_meta("stay", true)
				root.add_child(hinge)
				out["gear_doors"].append(hinge)
	root.add_child(MeshKit.mi(MeshKit.finish(skin, mat_paint), "Sponsons"))
	root.add_child(MeshKit.mi(MeshKit.finish(well, mat_well), "SponsonWells"))

## The legs and their doors at `t`: 0 up and shut, 1 down. With doors, the
## doors open first, then the legs travel, then the doors that do not stay open
## close behind them -- the same running backwards on the way up.
static func pose_gear(model: Dictionary, t: float) -> void:
	var gdoors: Array = model.get("gear_doors", [])
	var legs_t: float = t if gdoors.is_empty() else smoothstep(0.2, 0.8, t)
	for g: Node3D in model["gear"]:
		var fold: String = String(g.get_meta("fold", ""))
		if fold == "in":
			g.rotation.z = float(g.get_meta("fold_sign")) * deg_to_rad(90.0) * (1.0 - legs_t)
		elif fold == "up":
			g.position.y = float(g.get_meta("down_y")) + float(g.get_meta("lift")) * (1.0 - legs_t)
		elif fold == "fwd":
			g.rotation.x = deg_to_rad(90.0) * (1.0 - legs_t)
		else:
			# (aft where the intake is ahead of it)
			g.rotation.x = deg_to_rad(-88.0 if g.has_meta("aft") else 88.0) * (1.0 - legs_t)
		g.visible = t > 0.01
	for dn in gdoors:
		if not is_instance_valid(dn):
			continue
		var o: float = t if bool(dn.get_meta("stay")) else minf(t, 1.0 - t)
		o = smoothstep(0.0, 1.0, clampf(o / 0.2, 0.0, 1.0))
		(dn as Node3D).transform.basis = Basis(dn.get_meta("axis") as Vector3, float(dn.get_meta("ang")) * o)

## A model stood on its wheels with nobody to work it: the doors that stay open
## while the legs are down, open. Shut, the legs came out through them.
static func stand(model: Dictionary) -> void:
	for d: Node3D in model.get("gear_doors", []):
		if bool(d.get_meta("stay", false)):
			d.transform.basis = Basis(d.get_meta("axis") as Vector3, float(d.get_meta("ang")))

## A flat vectoring nozzle: a box faired out of the back of the body, which
## stays put, and an upper and a lower flap hinged on its lips, closing toward
## each other to a pointed edge. The whole of it was a square tube turned about
## its middle, so its front half swung up and down through the fuselage.
static func _flat_nozzle(root: Node3D, out: Dictionary, at: Vector3, mat_paint: Material, mat_dark: Material) -> void:
	const HW := 0.60
	const HH := 0.43
	var pivot := Node3D.new()
	pivot.name = "Nozzle"
	pivot.position = at
	root.add_child(pivot)
	out["nozzles"].append(pivot)
	# the box, out of the body behind the engine
	var shroud := MeshKit.begin()
	var rings: Array = []
	for q: Array in [[-1.9, 0.62, 0.40, 3.0], [-1.0, 0.68, 0.48, 4.0], [-0.35, 0.68, 0.48, 6.0], [0.0, HW + 0.05, HH + 0.035, 9.0]]:
		rings.append(MeshKit.ring(q[1], q[2], 0.0, q[0], q[3], 32))
	MeshKit.loft(shroud, rings, Vector3(0, 0, -0.9), true, false, false, Callable(), true)
	pivot.add_child(MeshKit.mi(MeshKit.finish(shroud, mat_paint), "Shroud"))
	# its cheeks, standing out behind it either side of the flaps
	var burnt := MeshKit.mat(Color(0.23, 0.225, 0.22), 0.5, 0.6)
	var cheeks := MeshKit.begin()
	for s: float in [-1.0, 1.0]:
		MeshKit.prism(cheeks, PackedVector2Array([Vector2(-0.10, -HH - 0.02), Vector2(0.70, -0.24), Vector2(0.86, 0.0), Vector2(0.70, 0.24), Vector2(-0.10, HH + 0.02)]),
			Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0), PackedFloat32Array([0.035, 0.02, 0.012, 0.02, 0.035]), Vector3(s * (HW + 0.01), 0, 0))
	# the duct seen up it
	var duct := MeshKit.begin()
	var bore: Array = [MeshKit.ring(HW - 0.02, HH - 0.03, 0.0, 0.02, 9.0, 24), MeshKit.ring(0.42, 0.40, 0.0, -1.1, 2.4, 24)]
	MeshKit.loft(duct, bore, Vector3(0, 0, -0.5), false, false, true)
	MeshKit.face(duct, bore[1], Vector3(0, 0, -3.0))
	pivot.add_child(MeshKit.mi(MeshKit.finish(cheeks, burnt), "Cheeks"))
	pivot.add_child(MeshKit.mi(MeshKit.finish(duct, mat_dark), "Duct"))
	var flaps: Array = []
	for s: float in [1.0, -1.0]:
		var flap := Node3D.new()
		flap.name = "Flap"
		flap.position = Vector3(0, s * HH, -0.02)
		var ost := MeshKit.begin()
		var ist := MeshKit.begin()
		# corners in the flap's own frame, hinge at its origin: outside, then in
		var w0: float = HW - 0.03
		var w1: float = HW - 0.05
		var oa := Vector3(-w0, s * 0.03, 0)
		var ob := Vector3(w0, s * 0.03, 0)
		var oc := Vector3(w1, -s * 0.21, 0.86)
		var od := Vector3(-w1, -s * 0.21, 0.86)
		var ot := Vector3(0, -s * 0.27, 1.16)
		var drop := Vector3(0, -s * 0.075, 0)
		var thin := Vector3(0, -s * 0.02, 0)
		var on := Vector3(0, s * 0.96, 0.27).normalized()
		MeshKit.quad_n(ost, oa, ob, oc, od, on)
		MeshKit.tri_n(ost, od, oc, ot, on)
		MeshKit.quad_n(ist, oa + drop, ob + drop, oc + thin, od + thin, -on)
		MeshKit.tri_n(ist, od + thin, oc + thin, ot + thin, -on)
		for e: Array in [[ob, oc, drop, thin, Vector3.RIGHT], [oa, od, drop, thin, Vector3.LEFT], [oc, ot, thin, thin, Vector3(0.45, 0, 0.9)], [od, ot, thin, thin, Vector3(-0.45, 0, 0.9)]]:
			MeshKit.quad_n(ost, e[0], e[1], (e[1] as Vector3) + (e[3] as Vector3), (e[0] as Vector3) + (e[2] as Vector3), (e[4] as Vector3).normalized())
		# the round of its hinge, so turning it opens no gap at the lip
		MeshKit.rod(ost, Vector3(-w0, -s * 0.01, 0), Vector3(w0, -s * 0.01, 0), 0.042, 0.042, 10)
		flap.add_child(MeshKit.mi(MeshKit.finish(ost, burnt), "Outer"))
		flap.add_child(MeshKit.mi(MeshKit.finish(ist, mat_dark), "Inner"))
		pivot.add_child(flap)
		flaps.append(flap)
	# and between them, turning as they do, what the plume is on
	var jet := Node3D.new()
	jet.name = "Jet"
	jet.position = Vector3(0, 0, -0.02)
	pivot.add_child(jet)
	flaps.append(jet)
	pivot.set_meta("flaps", flaps)
	pivot.set_meta("jet", jet)

## Everything mounted out on a wing -- the engines and their propellers, the
## stores under it, the lamp on its tip -- goes on the wing, so that it goes
## with it. They were all on the airframe: a wing torn off left its engines
## and pylons hanging in the air where it had been, propellers turning.
## Something that hangs off a wing if it is out on one: see `_hang_on_wings`.
static func _mounted(n: Node3D) -> Node3D:
	n.set_meta("mountable", true)
	return n

static func _hang_on_wings(root: Node3D, out: Dictionary, sh: Dictionary) -> void:
	var parts: Dictionary = out["parts"]
	if not parts.has("wing_r") or not parts.has("wing_l"):
		return
	var body := 0.5
	for sec in sh.get("sections", []):
		body = maxf(body, float(sec[1]))
	var lamps: Array = out.get("lights", [])
	for n in root.get_children():
		var nd := n as Node3D
		if nd == null:
			continue
		# by what it is, not its name: a second of anything is "@Node3D@12"
		if not nd.has_meta("mountable") and not lamps.has(nd):
			continue
		var x: float = nd.position.x
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
			x = (nd.transform * (nd as MeshInstance3D).get_aabb().get_center()).x
		if absf(x) < body + 0.3:
			continue
		var wing: Node3D = parts["wing_r" if x > 0.0 else "wing_l"]
		var keep := nd.transform
		root.remove_child(nd)
		wing.add_child(nd)
		nd.transform = wing.transform.affine_inverse() * keep

## An attack helicopter's gun under its chin. A mount down from the belly,
## a turret on it that turns (yaw), a cradle in the turret that elevates
## (pitch), and in the cradle the gun, which slides back when it fires. The
## rounds come out of the end of it (`Aircraft.gun_muzzle`). Before this the
## tracer came out of the air under the nose, from no gun at all.
static func _add_chin_gun(root: Node3D, sh: Dictionary, mat_dark: Material, out: Dictionary) -> void:
	if not sh.has("chin_gun"):
		return
	var cg: Dictionary = sh["chin_gun"]
	var at: Vector3 = cg["pos"]
	var length: float = float(cg.get("length", 1.7))
	var br: float = float(cg.get("r", 0.05))
	var mat_gun := MeshKit.mat(Color(0.09, 0.09, 0.09), 0.5, 0.55)
	# the post down from the belly to the turret
	var mount := MeshInstance3D.new()
	mount.name = "ChinMount"
	var mc := CylinderMesh.new()
	mc.top_radius = 0.16
	mc.bottom_radius = 0.20
	mc.height = 0.34
	mc.radial_segments = 10
	mount.mesh = mc
	mount.material_override = mat_dark
	mount.position = at + Vector3(0, 0.22, 0)
	root.add_child(mount)
	var yaw := Node3D.new()
	yaw.name = "ChinTurret"
	yaw.position = at
	root.add_child(yaw)
	var ring := MeshInstance3D.new()
	var rc := CylinderMesh.new()
	rc.top_radius = 0.24
	rc.bottom_radius = 0.22
	rc.height = 0.14
	rc.radial_segments = 12
	ring.mesh = rc
	ring.material_override = mat_dark
	ring.position = Vector3(0, 0.06, 0)
	yaw.add_child(ring)
	var pitch := Node3D.new()
	pitch.name = "ChinCradle"
	yaw.add_child(pitch)
	# the cradle either side of the breech
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.30, 0.22, 0.62)
	box.mesh = bm
	box.material_override = mat_dark
	box.position = Vector3(0, -0.06, 0.02)
	pitch.add_child(box)
	var gun := Node3D.new()
	gun.name = "ChinGun"
	pitch.add_child(gun)
	var barrel := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = br
	cm.bottom_radius = br * 1.25
	cm.height = length
	cm.radial_segments = 8
	barrel.mesh = cm
	barrel.material_override = mat_gun
	barrel.rotation_degrees = Vector3(-90, 0, 0)
	barrel.position = Vector3(0, -0.05, -length * 0.5)
	gun.add_child(barrel)
	# the jacket over the back half of it, and the muzzle on the end
	var jacket := MeshInstance3D.new()
	var jm := CylinderMesh.new()
	jm.top_radius = br * 1.9
	jm.bottom_radius = br * 2.1
	jm.height = length * 0.45
	jm.radial_segments = 8
	jacket.mesh = jm
	jacket.material_override = mat_gun
	jacket.rotation_degrees = Vector3(-90, 0, 0)
	jacket.position = Vector3(0, -0.05, -length * 0.25)
	gun.add_child(jacket)
	var brake := MeshInstance3D.new()
	var km := CylinderMesh.new()
	km.top_radius = br * 1.6
	km.bottom_radius = br * 1.6
	km.height = 0.12
	km.radial_segments = 8
	brake.mesh = km
	brake.material_override = mat_gun
	brake.rotation_degrees = Vector3(-90, 0, 0)
	brake.position = Vector3(0, -0.05, -length + 0.06)
	gun.add_child(brake)
	var tip := Node3D.new()
	tip.name = "ChinMuzzle"
	tip.position = Vector3(0, -0.05, -length - 0.05)
	gun.add_child(tip)
	out["chin_gun"] = {"yaw": yaw, "pitch": pitch, "gun": gun, "tip": tip}

## The sensor turret under a drone's chin: a gimballed ball with a window in
## it, which is the drone's whole reason for being up there. Optional -- a
## one-way attack drone has no use for one.
static func _add_sensor_ball(root: Node3D, sh: Dictionary, mat_dark: Material, mat_glass: Material) -> void:
	if not sh.has("sensor"):
		return
	var sn: Dictionary = sh["sensor"]
	var at: Vector3 = sn["pos"]
	var r: float = float(sn.get("r", 0.3))
	var bst := MeshKit.begin()
	MeshKit.box(bst, Vector3(r * 0.7, r * 0.6, r * 0.7), at + Vector3(0, r * 0.75, 0))
	root.add_child(MeshKit.mi(MeshKit.finish(bst, mat_dark), "SensorMount"))
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	ball.mesh = sm
	ball.material_override = MeshKit.mat(Color(0.30, 0.31, 0.32), 0.6, 0.2)
	ball.position = at
	ball.name = "SensorBall"
	root.add_child(ball)
	var win := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = r * 0.42
	wm.bottom_radius = r * 0.42
	wm.height = 0.04
	wm.radial_segments = 10
	win.mesh = wm
	win.material_override = mat_glass
	win.rotation_degrees = Vector3(90, 0, 0)
	win.position = at + Vector3(0, -r * 0.2, -r * 0.96)
	root.add_child(win)

## How far in from the skin the hold's lining is.
const LINING := 0.12

## Which piece of the tail a fuselage panel belongs to, by its middle `c` and
## its outward normal `n`: "ramp" for the belly between the hinge and the end
## of the ramp, "door" for the rest of the tail there below the hold's
## ceiling, "" for the airframe.
static func _tail_piece(c: Vector3, n: Vector3, ramp_z: Vector2, top: float) -> String:
	if c.z <= ramp_z.x or c.z >= ramp_z.y:
		return ""
	if n.y < -0.3:
		return "ramp"
	if c.y < top:
		return "door"
	return ""

## The fuselage's section [z, half width, half height, centre height, power]
## at `z`, between the stations either side.
## How long each of the three bearing sections of a swivel nozzle is.
const SWIVEL_SEG := 0.34

## The radius of swivel section `k`, for a nozzle of radius `nr`: each a
## little inside the one before, the way the bearings step down.
static func _swivel_r(nr: float, k: int) -> float:
	return nr * (1.16 - 0.03 * k)

## Where the nozzle's centre sits in the last section's frame.
static func _swivel_tip(_nr: float) -> Vector3:
	return Vector3(0, 0, SWIVEL_SEG + 0.30)

## The F-35B's three bearing swivel duct: the engine's exhaust in three
## sections behind the fuselage, each turned against the next, so the nozzle
## on the end of them comes round from straight aft to pointing at the
## ground -- ninety-five degrees, the duct bending as it goes. Here each
## section is on a pivot on the end of the last and turns a third of the way
## (`Aircraft._animate`, `out["swivel"]`); the nozzle, its glow and its
## plume are on the last.
##
## Each joint turns about the duct's own axis, and at each is a ball the
## duct's own radius: straight, it is inside the sections and unseen; bent,
## it fills the outside of the elbow, where the two sections' ends part, so
## the duct bends round smoothly instead of opening a wedge of sky. The
## first joint is just inside the fuselage's round tail, so the duct
## bends out of the body the same way.
static func _stovl_swivel(root: Node3D, out: Dictionary, at: Vector3, nozzle: SurfaceTool,
		nr: float, mat_dark: Material) -> void:
	var mat_duct := MeshKit.mat(Color(0.30, 0.29, 0.28), 0.45, 0.65)
	var mat_ring := MeshKit.mat(Color(0.20, 0.19, 0.19), 0.5, 0.7)
	var host: Node3D = root
	out["swivel"] = []
	for k in 3:
		var r0: float = _swivel_r(nr, k)
		var pv := Node3D.new()
		pv.name = "Swivel%d" % k
		pv.position = at + Vector3(0, 0, -0.45) if k == 0 else Vector3(0, 0, SWIVEL_SEG)
		var st := MeshKit.begin()
		var rst := MeshKit.begin()
		MeshKit.cone(st, r0, r0, 0.0, SWIVEL_SEG, Vector3.ZERO, 18, false)
		MeshKit.cone_in(st, r0 - 0.02, r0 - 0.02, 0.0, SWIVEL_SEG, Vector3.ZERO, 18)
		# the elbow's ball, a hair inside the section before so straight it
		# never shows through
		var rb: float = (_swivel_r(nr, k - 1) if k > 0 else r0 * 1.02) - 0.006
		var balls: Array = []
		for li in 13:
			var phi: float = PI * float(li) / 12.0
			balls.append(MeshKit.ring(maxf(rb * sin(phi), 0.001), maxf(rb * sin(phi), 0.001),
				0.0, -rb * cos(phi), 2.0, 18))
		MeshKit.loft(st, balls, Vector3.ZERO, false, false, false, Callable(), true)
		# the bearing at its back end, a raised ring, and a thin seam ahead
		MeshKit.cone(rst, r0 * 1.035, r0 * 1.035, SWIVEL_SEG - 0.06, SWIVEL_SEG, Vector3.ZERO, 18, false)
		MeshKit.cone(rst, r0 * 1.012, r0 * 1.012, SWIVEL_SEG * 0.45, SWIVEL_SEG * 0.45 + 0.02, Vector3.ZERO, 18, false)
		pv.add_child(MeshKit.mi(MeshKit.finish(st, mat_duct), "Duct"))
		pv.add_child(MeshKit.mi(MeshKit.finish(rst, mat_ring), "Bearing"))
		host.add_child(pv)
		host = pv
		out["swivel"].append(pv)
	host.add_child(MeshKit.mi(MeshKit.finish(nozzle, mat_dark), "Can"))

## The STOVL doors' pieces of the skin (`FlightDeck.zones`): the lift fan's
## big door on the spine behind the cockpit, the auxiliary inlet's pair behind
## it, and the fan's two lower doors along the keel under it. Bands round the
## ring on its own panel edges (every 15 degrees), so each door is the skin
## that was there and shuts flush with it.
static func stovl_zones(sh: Dictionary) -> Array:
	var cp: Dictionary = sh["canopy"]
	# clear of the trough the cockpit sits in (`_cut_cockpit`)
	var z0: float = maxf(float(cp["z0"]), float(cp["z1"])) + 0.45
	var z1: float = z0 + 2.0
	var az0: float = z1 + 0.15
	var az1: float = az0 + 0.8
	return [
		{"kind": "stovl", "id": "lf_top", "z0": z0, "z1": z1, "a0": 60.0, "a1": 120.0},
		{"kind": "stovl", "id": "lf_aux_r", "z0": az0, "z1": az1, "a0": 75.0, "a1": 90.0, "hinge": 75.0},
		{"kind": "stovl", "id": "lf_aux_l", "z0": az0, "z1": az1, "a0": 90.0, "a1": 105.0, "hinge": 105.0},
		{"kind": "stovl", "id": "lf_low_l", "z0": z0, "z1": z1, "a0": 255.0, "a1": 270.0, "hinge": 255.0},
		{"kind": "stovl", "id": "lf_low_r", "z0": z0, "z1": z1, "a0": 270.0, "a1": 285.0, "hinge": 285.0},
	]

## The lift fan behind the cockpit, sunk in a well in the spine under its big
## door hinged at the back -- it stands up almost on end to feed the fan --
## with the auxiliary inlet's pair of doors behind it, the fan's lower doors
## under the belly over the vanes it blows down through, and the roll posts'
## doors under each wing root. The doors are the skin cut out for them, so
## shut they are the fuselage; open for the hover (`Aircraft._animate`,
## `out["stovl_doors"]`).
static func _lift_fan(root: Node3D, out: Dictionary, stations: Array, sh: Dictionary,
		zone_quads: Dictionary, mat_paint: Material) -> void:
	var zs: Array = stovl_zones(sh)
	var top_z: Dictionary = zs[0]
	var z0: float = top_z["z0"]
	var z1: float = top_z["z1"]
	var zm: float = (z0 + z1) * 0.5
	var sec: Array = _section_at(stations, zm)
	var top: float = float(sec[3]) + _top_at(sec, 0.0)
	var mat_fan := MeshKit.mat(Color(0.24, 0.24, 0.25), 0.35, 0.75)
	var mat_well := MeshKit.mat(Color(0.16, 0.17, 0.18), 0.85, 0.1)
	var mat_in := MeshKit.mat(Color(0.52, 0.54, 0.56), 0.7, 0.15)
	var doors: Array = []
	out["stovl_wells"] = []
	# The fan's well, sunk in the spine, and the fan at the bottom of it in
	# its round shroud, blades round a hub
	var well := Node3D.new()
	well.name = "LiftFanWell"
	var floor_y: float = top - 0.72
	var wst := MeshKit.begin()
	_skin_well(wst, stations, z0, z1, 60.0, 120.0, floor_y)
	well.add_child(MeshKit.mi(MeshKit.finish(wst, mat_well), "Well"))
	var x_side: float = absf(FlightDeck.ring_point(sec, 60.0).x)
	var fr: float = minf(x_side, (z1 - z0) * 0.5) - 0.1
	var sst := MeshKit.begin()
	var shroud := Node3D.new()
	shroud.position = Vector3(0, floor_y, zm)
	shroud.rotation.x = -PI * 0.5            # the cone's axis, z, stood up
	MeshKit.cone_in(sst, fr + 0.04, fr + 0.04, 0.0, 0.30, Vector3.ZERO, 28)
	MeshKit.cone(sst, 0.22, 0.16, 0.02, 0.24, Vector3.ZERO, 14, true)
	shroud.add_child(MeshKit.mi(MeshKit.finish(sst, mat_well), "Shroud"))
	well.add_child(shroud)
	var fst := MeshKit.begin()
	for b in 24:
		var a: float = TAU * float(b) / 24.0
		var d := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-d.z, 0.0, d.x)
		var p0: Vector3 = d * 0.20
		var p1: Vector3 = d * fr
		# pitched: the leading edge up, the trailing edge down
		MeshKit.quad_n(fst, p0 - side * 0.05 + Vector3(0, 0.03, 0), p1 - side * 0.08 + Vector3(0, 0.04, 0),
			p1 + side * 0.08 - Vector3(0, 0.02, 0), p0 + side * 0.05 - Vector3(0, 0.01, 0), Vector3.UP)
	var fan := MeshKit.mi(MeshKit.finish(fst, mat_fan), "LiftFan")
	fan.position = Vector3(0, floor_y + 0.16, zm)
	well.add_child(fan)
	well.visible = false
	root.add_child(well)
	out["lift_fan"] = fan
	out["lift_well"] = well
	out["stovl_wells"].append(well)
	# The auxiliary inlet's well, shallow, louvred across
	var aux: Dictionary = zs[1]
	var aw := Node3D.new()
	aw.name = "AuxWell"
	var ast := MeshKit.begin()
	var asec: Array = _section_at(stations, (float(aux["z0"]) + float(aux["z1"])) * 0.5)
	var a_floor: float = float(asec[3]) + _top_at(asec, 0.0) - 0.4
	_skin_well(ast, stations, aux["z0"], aux["z1"], 75.0, 105.0, a_floor)
	var ax: float = absf(FlightDeck.ring_point(asec, 75.0).x)
	for k in 4:
		var lz: float = lerpf(float(aux["z0"]), float(aux["z1"]), (float(k) + 0.5) / 4.0)
		MeshKit.box(ast, Vector3(ax * 2.0 - 0.04, 0.16, 0.025), Vector3(0, a_floor + 0.12, lz))
	aw.add_child(MeshKit.mi(MeshKit.finish(ast, mat_well), "Well"))
	aw.visible = false
	root.add_child(aw)
	out["stovl_wells"].append(aw)
	# Under the fan the well goes on through the belly to the vanes it
	# blows down through, behind the two lower doors
	var lw := Node3D.new()
	lw.name = "LiftFanVanes"
	var lst := MeshKit.begin()
	var bot: float = float(sec[3]) - float(sec[2])
	var ceil_y: float = bot + 0.5
	_skin_well(lst, stations, z0, z1, 255.0, 285.0, ceil_y)
	var lx: float = absf(FlightDeck.ring_point(sec, 255.0).x)
	for k in 7:
		var vz: float = lerpf(z0, z1, (float(k) + 0.5) / 7.0)
		var vb := Node3D.new()
		vb.position = Vector3(0, ceil_y - 0.18, vz)
		vb.rotation.x = deg_to_rad(-25.0)
		var vst := MeshKit.begin()
		MeshKit.box(vst, Vector3(lx * 2.0 - 0.04, 0.26, 0.02), Vector3.ZERO)
		vb.add_child(MeshKit.mi(MeshKit.finish(vst, mat_fan), "Vane"))
		lw.add_child(vb)
	lw.add_child(MeshKit.mi(MeshKit.finish(lst, mat_well), "Well"))
	lw.visible = false
	root.add_child(lw)
	out["stovl_wells"].append(lw)
	# The doors themselves: the skin cut from each band, on a hinge along one
	# of its edges -- the big door's across its back, the others' along
	for z in zs:
		var qs: Array = zone_quads.get(z["id"], [])
		if qs.is_empty():
			continue
		var a: Vector3
		var b: Vector3
		var ang: float
		if z.has("hinge"):
			a = FlightDeck.ring_point(_section_at(stations, z["z0"]), z["hinge"])
			b = FlightDeck.ring_point(_section_at(stations, z["z1"]), z["hinge"])
			ang = deg_to_rad(60.0 if String(z["id"]).begins_with("lf_aux") else 82.0)
		else:
			var s1: Array = _section_at(stations, z["z1"])
			a = FlightDeck.ring_point(s1, 120.0)
			b = FlightDeck.ring_point(s1, 60.0)
			ang = deg_to_rad(68.0)
		var d: Node3D = _skin_door(root, qs, a, b, ang, float(sec[3]), mat_paint, mat_in)
		doors.append([d, Vector3(0, 0, d.get_meta("ang"))])
	# the roll posts' doors, under each wing root
	var wing: Dictionary = sh.get("wing", {})
	if not wing.is_empty():
		var wy: float = float(wing.get("y", 0.0))
		for sx in [-1.0, 1.0]:
			var rp := Node3D.new()
			rp.name = "RollPostDoor"
			rp.position = Vector3(sx * 2.9, wy - float(wing.get("t_root", 0.3)) * 0.5 - 0.02, 2.2)
			var rst := MeshKit.begin()
			MeshKit.box(rst, Vector3(0.36, 0.03, 0.5), Vector3(0, 0, 0.25))
			rp.add_child(MeshKit.mi(MeshKit.finish(rst, mat_paint), "Door"))
			root.add_child(rp)
			doors.append([rp, Vector3(deg_to_rad(-70.0), 0, 0)])
	out["stovl_doors"] = doors

## A door made of the skin panels `qs` cut out for it, hinged on the line
## `a`-`b`: the panels themselves outside, a lining 35 mm in, and the edge
## between them all round. Returns the node to turn, about its own z (the
## hinge line), and the angle that opens it -- signed so its free edge swings
## out, away from the fuselage's axis at height `mid_y`.
static func _skin_door(root: Node3D, qs: Array, a: Vector3, b: Vector3, ang: float,
		mid_y: float, mat_paint: Material, mat_in: Material) -> Node3D:
	var frame := Node3D.new()
	frame.name = "StovlDoor"
	frame.position = a
	var axis: Vector3 = (b - a).normalized()
	var up: Vector3 = Vector3.UP if absf(axis.y) < 0.9 else Vector3.FORWARD
	var bx: Vector3 = up.cross(axis).normalized()
	frame.basis = Basis(bx, axis.cross(bx), axis)
	var inv: Transform3D = Transform3D(frame.basis, a).affine_inverse()
	var hinge := Node3D.new()
	hinge.name = "Door"
	frame.add_child(hinge)
	var ost := MeshKit.begin()
	var ist := MeshKit.begin()
	var t := 0.035
	var edge_n := {}
	var cen := Vector3.ZERO
	for q in qs:
		var n: Vector3 = q[4]
		var o: Vector3 = n * t
		MeshKit.quad_n(ost, inv * q[0], inv * q[1], inv * q[2], inv * q[3], frame.basis.inverse() * n)
		MeshKit.quad_n(ist, inv * (q[0] - o), inv * (q[1] - o), inv * (q[2] - o), inv * (q[3] - o),
			-(frame.basis.inverse() * n))
		cen += (q[0] + q[1] + q[2] + q[3]) * 0.25
		for e in 4:
			var k: String = FlightDeck._ekey(q[e], q[(e + 1) % 4])
			edge_n[k] = 0 if edge_n.has(k) else 1
	cen /= float(qs.size())
	# the edges no two panels share are the door's rim: a strip from the
	# skin in to the lining, facing out of the door
	for q in qs:
		var n: Vector3 = q[4]
		var o: Vector3 = n * t
		for e in 4:
			var p0: Vector3 = q[e]
			var p1: Vector3 = q[(e + 1) % 4]
			if edge_n[FlightDeck._ekey(p0, p1)] != 1:
				continue
			var mid: Vector3 = (p0 + p1) * 0.5
			var en: Vector3 = (mid - cen).slide(n).normalized()
			MeshKit.quad_n(ist, inv * p0, inv * p1, inv * (p1 - o), inv * (p0 - o), frame.basis.inverse() * en)
	hinge.add_child(MeshKit.mi(MeshKit.finish(ost, mat_paint), "Skin"))
	hinge.add_child(MeshKit.mi(MeshKit.finish(ist, mat_in), "Inner"))
	# which way about the hinge takes the free edge out from the body
	var rest: Vector3 = cen
	var test: Vector3 = a + Basis(axis, 0.2) * (cen - a)
	var sgn: float = 1.0 if Vector2(test.x, test.y - mid_y).length() \
		> Vector2(rest.x, rest.y - mid_y).length() else -1.0
	hinge.set_meta("ang", ang * sgn)
	root.add_child(frame)
	return hinge

## A well under a band of the skin cut away (`a0`-`a1` degrees round the
## ring, `z0`-`z1` along): its walls straight from the edge of the hole to
## `to_y` -- down into the spine, or up into the belly -- and its floor
## there. Faces inward, and open where the skin was.
static func _skin_well(st: SurfaceTool, stations: Array, z0: float, z1: float,
		a0: float, a1: float, to_y: float) -> void:
	var steps: int = maxi(roundi((a1 - a0) / 7.5), 1)
	var ends: Array = []
	for zz in [z0, z1]:
		var sec: Array = _section_at(stations, zz)
		var edge := PackedVector3Array()
		for k in steps + 1:
			# a hair inside the skin so the edge never shows through it
			edge.append(FlightDeck.ring_point(sec, lerpf(a0, a1, float(k) / float(steps)), 0.01))
		ends.append(edge)
	# the end walls: the band's edge, then across at `to_y`
	for which in 2:
		var e: PackedVector3Array = ends[which]
		var poly := PackedVector3Array(e)
		poly.append(Vector3(e[e.size() - 1].x, to_y, e[0].z))
		poly.append(Vector3(e[0].x, to_y, e[0].z))
		var c := MeshKit.centroid(poly)
		var n := Vector3(0, 0, 1) if which == 0 else Vector3(0, 0, -1)
		for i in poly.size():
			MeshKit.tri_n(st, c, poly[i], poly[(i + 1) % poly.size()], n)
	# the side walls, along the skin's own stations between the ends
	var zs: Array = [z0]
	for s in stations:
		if float(s[0]) > z0 + 0.01 and float(s[0]) < z1 - 0.01:
			zs.append(float(s[0]))
	zs.append(z1)
	for side_a in [a0, a1]:
		for i in zs.size() - 1:
			var p0: Vector3 = FlightDeck.ring_point(_section_at(stations, zs[i]), side_a, 0.01)
			var p1: Vector3 = FlightDeck.ring_point(_section_at(stations, zs[i + 1]), side_a, 0.01)
			var mid_x: float = (FlightDeck.ring_point(_section_at(stations, zs[i]), a0).x
				+ FlightDeck.ring_point(_section_at(stations, zs[i]), a1).x) * 0.5
			MeshKit.quad_n(st, p0, p1, Vector3(p1.x, to_y, p1.z), Vector3(p0.x, to_y, p0.z),
				Vector3(signf(mid_x - p0.x), 0, 0))
	var e0: PackedVector3Array = ends[0]
	var e1: PackedVector3Array = ends[1]
	var fl := [Vector3(e0[0].x, to_y, z0), Vector3(e0[e0.size() - 1].x, to_y, z0),
		Vector3(e1[e1.size() - 1].x, to_y, z1), Vector3(e1[0].x, to_y, z1)]
	var up: bool = to_y < e0[0].y
	MeshKit.quad_n(st, fl[0], fl[1], fl[2], fl[3], Vector3.UP if up else Vector3.DOWN)

## Half the height of a section at its middle: how far over its centre line
## the top of the fuselage is.
static func _top_at(sec: Array, _x: float) -> float:
	return float(sec[2])

static func _section_at(stations: Array, z: float) -> Array:
	for i in stations.size() - 1:
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		if float(a[0]) <= z and float(b[0]) >= z:
			var f: float = (z - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			var mid: Array = []
			for c in 5:
				mid.append(lerpf(float(a[c]), float(b[c]), f))
			return mid
	return stations[0] if z < float(stations[0][0]) else stations[stations.size() - 1]

## How full a bubble hood is `t` of the way along it.
static func _hood_k(t: float) -> float:
	return pow(sin(PI * clampf(t * 0.94 + 0.06, 0.0, 1.0)), 0.55)

## How wide the hood is there: a blown one comes to a point at each end, one
## of flat panes (`plates`) runs straight back from its windscreen.
static func _hood_w(cp: Dictionary, t: float) -> float:
	if cp.has("plates"):
		return float(cp["w"]) * lerpf(0.80, 1.0, smoothstep(0.0, 0.25, t))
	return float(cp["w"]) * _hood_k(t)

## A hood of flat panes in frames, standing on the edge of the hole in the
## skin: a windscreen up to the first of `plates` ([along, half width of the
## roof, its height]), and from each to the next a roof and two sides.
static func _plated_hood(glass: SurfaceTool, bars: SurfaceTool, stations: Array, cp: Dictionary, off: Vector3) -> void:
	var foot0: Vector2 = _lip(stations, cp, float(cp["z0"]))
	var rows: Array = [[Vector3(foot0.x, foot0.y, cp["z0"]), Vector3(foot0.x * 0.8, foot0.y + 0.02, cp["z0"])]]
	for p: Array in cp["plates"]:
		var f: Vector2 = _lip(stations, cp, p[0])
		rows.append([Vector3(f.x, f.y, p[0]), Vector3(p[1], p[2], p[0])])
	var other := func(v: Vector3) -> Vector3:
		return Vector3(-v.x, v.y, v.z)
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var n: Vector3 = ((b[1] as Vector3) - (a[1] as Vector3)).cross(Vector3.LEFT).normalized()
		n = n if n.y > 0.0 else -n
		MeshKit.quad_n(glass, a[1], other.call(a[1]), other.call(b[1]), b[1], n)
		MeshKit.rod(bars, (b[1] as Vector3) - off, (other.call(b[1]) as Vector3) - off, 0.020, 0.020, 6)
		for s: float in [1.0, -1.0]:
			var q: Array = [a[0], a[1], b[1], b[0]]
			for k in 4:
				q[k] = (q[k] as Vector3) * Vector3(s, 1, 1)
			var m: Vector3 = ((q[2] as Vector3) - (q[0] as Vector3)).cross((q[3] as Vector3) - (q[1] as Vector3)).normalized()
			MeshKit.quad_n(glass, q[0], q[1], q[2], q[3], m if m.x * s > 0.0 else -m)
			for e: Array in [[1, 2], [0, 3], [2, 3]]:
				MeshKit.rod(bars, (q[e[0]] as Vector3) - off, (q[e[1]] as Vector3) - off, 0.022, 0.022, 6)
	MeshKit.rod(bars, (rows[0][0] as Vector3) - off, (other.call(rows[0][0]) as Vector3) - off, 0.022, 0.022, 6)

## The top and the underside of the skin at `x` out and `z` along, as (top,
## under); the same height twice where there is none.
static func skin_at(sh: Dictionary, x: float, z: float) -> Vector2:
	if sh.has("blended"):
		var b: Dictionary = sh["blended"]
		var za: float = BlendedWing._edge(b["le"], absf(x))
		var full: float = maxf(BlendedWing._edge(b["te"], absf(x)) - za, 0.001)
		return BlendedWing.height(sh, absf(x), z, clampf((z - za) / full, 0.0, 1.0), full)
	var sec: Array = _section_at(MeshKit.smooth_sections(sh["sections"]), z)
	var p: float = sec[4]
	var k: float = pow(maxf(1.0 - pow(clampf(absf(x) / float(sec[1]), 0.0, 1.0), p), 0.0), 1.0 / p)
	return Vector2(float(sec[3]) + float(sec[2]) * k, float(sec[3]) - float(sec[2]) * k)

## Where the boarding ladder stands at station `z`: from the ground, clear of
## the fuselage's side, to the sill -- or, where the body is too much wider
## than the cockpit for that, to its shoulder.
static func _ladder_line(spec: Dictionary, sh: Dictionary, z: float, stations: Array) -> Dictionary:
	var cp: Dictionary = sh["canopy"]
	var ground := INF
	for g in spec["gear"]:
		ground = minf(ground, (g["pos"] as Vector3).y - float(g["r"]))
	# the edge of the hole he climbs in over
	var lip: Vector2 = _lip(stations, cp, z)
	var sill := Vector3(-lip.x - 0.02, lip.y, z)
	if not sh.has("blended"):
		var sec: Array = _section_at(MeshKit.smooth_sections(sh["sections"]), z)
		var out_x: float = absf(sill.x)
		for i in 24:
			var y: float = lerpf(ground, sill.y, float(i) / 23.0)
			if absf(y - float(sec[3])) < float(sec[2]):
				out_x = maxf(out_x, _half_width(sec, y, 0.0))
		# upright beside the widest of it, and hooked in over to the sill
		if out_x + sill.x < 0.80:
			var top := Vector3(-out_x - 0.10, sill.y, z)
			return {"top": top, "foot": Vector3(top.x - 0.10 * (top.y - ground), ground, z), "sill": sill}
	# the shoulder: as far out as there is skin under it
	var x: float = sill.x
	while x > -7.0:
		var s: Vector2 = skin_at(sh, x - 0.05, z)
		if s.x - s.y < 0.06:
			break
		x -= 0.05
	var edge := Vector3(x - 0.05, skin_at(sh, x, z).x + 0.02, z)
	return {"top": edge, "foot": Vector3(edge.x - 0.18 * (edge.y - ground), ground, z), "sill": sill}


## Where the pilot's eye is under a hood: up in it, with the glass a hand's
## breadth over his helmet, and close behind the windscreen, so he looks down
## over the nose. It was at the level of the sill, looking along the top of
## the nose from behind it. A shape can say where for itself (`eye`).
static func eye_of(sh: Dictionary) -> Vector3:
	var cp: Dictionary = sh["canopy"]
	if cp.has("eye"):
		return cp["eye"]
	var z0: float = cp["z0"]
	return Vector3(0.0, float(cp["y"]) + 0.28, z0 + clampf((float(cp["z1"]) - z0) * 0.27, 1.0, 1.2))

## Half the width of a section at height `y`, `inset` in from the skin.
static func _half_width(sec: Array, y: float, inset: float) -> float:
	var hw: float = float(sec[1]) - inset
	var hh: float = float(sec[2]) - inset
	var p: float = float(sec[4])
	var v: float = clampf(absf(y - float(sec[3])) / maxf(hh, 0.01), 0.0, 1.0)
	# the ring is |x / hw|^p + |y / hh|^p = 1 (see `MeshKit.ring`)
	return hw * pow(maxf(1.0 - pow(v, p), 0.0), 1.0 / p)

## The same anywhere along it: straight between stations, as the skin is.
static func _lip(stations: Array, cp: Dictionary, z: float) -> Vector2:
	for i in stations.size() - 1:
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		if float(a[0]) <= z and float(b[0]) >= z:
			var f: float = (z - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			return _well_edge(a, cp).lerp(_well_edge(b, cp), f)
	return _well_edge(stations[stations.size() - 1], cp)

## A point on the hood: `t` along it, `ang` round it from the right-hand edge
## over the top to the left. It comes down to the skin at both ends.
static func _hood_at(stations: Array, cp: Dictionary, t: float, ang: float) -> Vector3:
	var z: float = lerpf(float(cp["z0"]), float(cp["z1"]), t)
	var foot: Vector2 = _lip(stations, cp, z)
	var top: float = float(cp["y"]) + float(cp["h"]) * _hood_k(t)
	var rise: float = maxf(top - foot.y, 0.0) * smoothstep(-0.01, 0.05, t) * (1.0 - smoothstep(0.93, 1.0, t))
	var c: float = cos(ang)
	return Vector3(foot.x * signf(c) * pow(absf(c), 2.0 / 2.4),
		foot.y + rise * pow(absf(sin(ang)), 2.0 / 2.4), z)

## How far along the hood the well under it is at its full depth.
const CUT_FULL := 0.08
## Where along the hood it starts down, is at its depth, starts up, and is shut.
const WELL := [0.03, CUT_FULL, 0.885, 0.90]

## The edge of the well in the skin at station `sec`: how far out, how high.
static func _well_edge(sec: Array, cp: Dictionary) -> Vector2:
	var u: float = maxf((float(sec[0]) - float(cp["z0"])) / maxf(float(cp["z1"]) - float(cp["z0"]), 0.001), 0.0)
	var x: float = minf(_hood_w(cp, u) * 1.02, float(sec[1]) * 0.98)
	var up: float = pow(maxf(1.0 - pow(x / float(sec[1]), float(sec[4])), 0.0), 1.0 / float(sec[4]))
	return Vector2(x, float(sec[3]) + float(sec[2]) * up)

## Sink a well into the top of the fuselage so the crew sit IN the aeroplane
## instead of on top of the skin: every point of it under the hood is pulled
## down to the floor, and nothing outside the hood is touched, so the glass
## stands on the skin all the way round.
static func _cut_cockpit(rings: Array, cp: Dictionary, stations: Array) -> void:
	var z0: float = cp["z0"]
	var z1: float = cp["z1"]
	var sill: float = float(cp["y"]) - 0.70
	for r in rings.size():
		var ring: PackedVector3Array = rings[r]
		if ring.is_empty() or ring[0].z < z0 - 0.65 or ring[0].z > lerpf(z0, z1, 1.35):
			continue
		# (from a ring or two ahead of the hood, still whole skin there: laid
		# out differently from the next one the skin was notched between them)
		var u: float = maxf((ring[0].z - z0) / maxf(z1 - z0, 0.001), 0.0)
		# (down from a ring inside the windscreen: from the nose you saw through
		# the back of the slope, and up again before the hood closes at its tail, where it narrows faster
		# than the rings can follow)
		var depth: float = smoothstep(WELL[0], WELL[1], u) * (1.0 - smoothstep(WELL[2], WELL[3], u))
		# past where it is shut, as wide as it was there: the hood's own tail
		# comes to a point, and all the points of the ring with it
		var hw: float = _hood_w(cp, minf(u, WELL[3]))
		# and back to the way the skin is laid out elsewhere by degrees, before
		# it and behind: all at once left a crack across the spine
		var plain: float = maxf(smoothstep(1.0, 1.35, u), smoothstep(0.1, 0.65, z0 - ring[0].z))
		# The points of the top half are laid out afresh, so that the same one
		# runs along the hood's edge in every ring: half of those on each side
		# are the skin outside it, the rest the well. With whichever point came
		# nearest, the edge jumped from one to the next and left holes and
		# spikes beside the sill.
		var sec: Array = stations[r]
		var q: int = int(ring.size() * 0.25)
		var k: int = int(q * 0.5)
		var pw: float = 2.0 / float(sec[4])
		var edge: float = minf(hw * 1.02, float(sec[1]) * 0.98)
		var a_edge: float = acos(pow(edge / float(sec[1]), 1.0 / pw))
		for i in range(1, q * 2):
			var from_side: int = i if i <= q else q * 2 - i
			var sx: float = 1.0 if i <= q else -1.0
			var x: float
			var up: float
			if from_side <= k:
				var a: float = a_edge * float(from_side) / float(k)
				x = float(sec[1]) * pow(cos(a), pw)
				up = pow(sin(a), pw)
			else:
				x = hw * 0.86 * float(q - from_side) / float(q - k - 1)
				up = pow(maxf(1.0 - pow(x / float(sec[1]), float(sec[4])), 0.0), 1.0 / float(sec[4]))
			var y: float = float(sec[3]) + float(sec[2]) * up
			if from_side > k:
				y = lerpf(y, minf(y, sill), depth)
			ring[i] = Vector3(sx * x, y, ring[i].z).lerp(ring[i], plain)
		rings[r] = ring

## A turbofan in its pod, turned about its own axis: a rounded lip, the fan
## with its blades and spinner a little way in, the cowling narrowing to the
## fan's nozzle, and the core's own pipe and plug out of the back of that.
## `pylon`: "up" to a wing over it, "in" to the fuselage beside it.
static func _add_fan(root: Node3D, at: Vector3, r: float, length: float, pylon: String,
		mat_paint: Material, mat_dark: Material) -> Node3D:
	const SEG := 28
	# a surface of revolution through (z, radius), each a share of the length
	# and of the radius; `flip`, seen from inside
	var turn := func(st: SurfaceTool, prof: Array, flip: bool) -> void:
		var rows: Array = []
		for q: Vector2 in prof:
			var row: Array = []
			for i in SEG + 1:
				var a: float = TAU * float(i) / float(SEG)
				row.append(at + Vector3(cos(a) * q.y * r, sin(a) * q.y * r, q.x * length))
			rows.append(row)
		_sheet(st, rows, flip)
	var skin := MeshKit.begin()
	turn.call(skin, [Vector2(-0.488, 0.845), Vector2(-0.497, 0.865), Vector2(-0.499, 0.885), Vector2(-0.490, 0.910), Vector2(-0.460, 0.945),
		Vector2(-0.38, 0.985), Vector2(-0.25, 1.0), Vector2(-0.05, 0.995), Vector2(0.12, 0.955), Vector2(0.26, 0.88), Vector2(0.38, 0.79)], false)
	# the throat of it, in to the fan
	turn.call(skin, [Vector2(-0.488, 0.845), Vector2(-0.46, 0.822), Vector2(-0.40, 0.815), Vector2(-0.30, 0.83)], true)
	if pylon == "in":
		# a stub wing in to the body, thick in the middle
		var sx: float = signf(at.x)
		var stub: Array = []
		for k in 13:
			var a: float = TAU * float(k) / 12.0
			stub.append(Vector2(cos(a) * length * 0.30, sin(a) * r * 0.20))
		var near: Array = []
		var far: Array = []
		for q: Vector2 in stub:
			near.append(at + Vector3(-sx * r * 0.85, -r * 0.12 + q.y, q.x + length * 0.02))
			far.append(at + Vector3(-sx * (absf(at.x) - 0.35), -r * 0.30 + q.y * 1.3, q.x * 1.15 + length * 0.02))
		_sheet(skin, [near, far], sx < 0.0)
	else:
		# swept back and up to the wing's leading edge
		var h: float = 1.05
		MeshKit.prism(skin, PackedVector2Array([Vector2(-length * 0.30, r * 0.90), Vector2(length * 0.30, r * 0.70),
			Vector2(length * 0.46, r * 0.8 + h * 0.5), Vector2(-length * 0.04, r * 0.8 + h * 0.5)]),
			Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0), PackedFloat32Array([0.07, 0.07, 0.10, 0.10]), at)
	root.add_child(_mounted(MeshKit.mi(MeshKit.finish(skin, mat_paint), "Nacelle")))
	var dark := MeshKit.begin()
	turn.call(dark, [Vector2(-0.285, 0.84), Vector2(-0.285, 0.02)], true)
	# the fan's nozzle: dark from its edge in to the core
	turn.call(dark, [Vector2(0.38, 0.79), Vector2(0.37, 0.765), Vector2(0.22, 0.74)], true)
	turn.call(dark, [Vector2(0.23, 0.76), Vector2(0.23, 0.30)], false)
	turn.call(dark, [Vector2(0.51, 0.45), Vector2(0.50, 0.42), Vector2(0.44, 0.40), Vector2(0.44, 0.10)], false)
	root.add_child(_mounted(MeshKit.mi(MeshKit.finish(dark, mat_dark), "FanFace")))
	# blades, spinner, the core's pipe and its plug, in bare metal
	var metal := MeshKit.begin()
	# (what stands still: the vanes behind the fan)
	for k in 16:
		var va: float = TAU * float(k) / 16.0
		var vb: float = va + 0.05
		MeshKit.quad_n(metal, at + Vector3(cos(va) * 0.26 * r, sin(va) * 0.26 * r, -0.283 * length), at + Vector3(cos(va) * 0.83 * r, sin(va) * 0.83 * r, -0.283 * length),
			at + Vector3(cos(vb) * 0.83 * r, sin(vb) * 0.83 * r, -0.283 * length), at + Vector3(cos(vb) * 0.26 * r, sin(vb) * 0.26 * r, -0.283 * length), Vector3(0, 0, -1))
	turn.call(metal, [Vector2(0.20, 0.56), Vector2(0.36, 0.53), Vector2(0.51, 0.45)], false)
	turn.call(metal, [Vector2(0.42, 0.27), Vector2(0.52, 0.22), Vector2(0.62, 0.10), Vector2(0.66, 0.01)], false)
	root.add_child(_mounted(MeshKit.mi(MeshKit.finish(metal, MeshKit.mat(Color(0.46, 0.47, 0.49), 0.38, 0.75)), "Core")))
	# What turns: twisted blades, laid flatter toward the tip, swept back on
	# themselves, and the spinner with the white swirl painted on it that
	# tells a man on the ramp that it is going round.
	var rotor := Node3D.new()
	rotor.name = "Fan"
	rotor.position = at
	var bl := MeshKit.begin()
	const BLADES := 20
	for k in BLADES:
		var a0: float = TAU * float(k) / float(BLADES)
		var edge: Array = []
		for q in 5:
			var f: float = float(q) / 4.0
			var rr: float = lerpf(0.22, 0.836, f) * r
			var lead: float = a0 + 0.10 * sin(PI * f) - 0.10 * f
			var wide: float = TAU / float(BLADES) * lerpf(0.95, 0.80, f)
			var deep: float = lerpf(0.050, 0.018, f) * length
			edge.append([Vector3(cos(lead) * rr, sin(lead) * rr, -0.330 * length),
				Vector3(cos(lead + wide) * rr, sin(lead + wide) * rr, -0.330 * length + deep)])
		for q in 4:
			var p0: Vector3 = edge[q][0]
			var p1: Vector3 = edge[q + 1][0]
			var p2: Vector3 = edge[q + 1][1]
			var p3: Vector3 = edge[q][1]
			var bn: Vector3 = (p1 - p0).cross(p3 - p0).normalized()
			MeshKit.quad_n(bl, p0, p1, p2, p3, bn if bn.z < 0.0 else -bn)
	rotor.add_child(MeshKit.mi(MeshKit.finish(bl, MeshKit.mat(Color(0.40, 0.42, 0.45), 0.34, 0.65)), "Blades"))
	var cone := MeshKit.begin()
	var nose: Array = [Vector2(-0.42, 0.004), Vector2(-0.41, 0.07), Vector2(-0.38, 0.15), Vector2(-0.34, 0.22), Vector2(-0.29, 0.26)]
	var nose_rows: Array = []
	for q: Vector2 in nose:
		var row: Array = []
		for i in SEG + 1:
			var a: float = TAU * float(i) / float(SEG)
			row.append(Vector3(cos(a) * q.y * r, sin(a) * q.y * r, q.x * length))
		nose_rows.append(row)
	_sheet(cone, nose_rows, false)
	rotor.add_child(MeshKit.mi(MeshKit.finish(cone, MeshKit.mat(Color(0.10, 0.10, 0.11), 0.5, 0.2)), "Spinner"))
	var swirl := MeshKit.begin()
	for q in 12:
		var f0: float = float(q) / 12.0
		var f1: float = float(q + 1) / 12.0
		var pts: Array = []
		for e: Vector2 in [Vector2(f0, 0.0), Vector2(f0, 1.0), Vector2(f1, 1.0), Vector2(f1, 0.0)]:
			# along the nose, and a little proud of it
			var along: float = 0.6 + e.x * 2.9
			var n0: Vector2 = nose[int(along)]
			var prof: Vector2 = n0.lerp(nose[mini(int(along) + 1, 4)], along - floorf(along))
			var wa: float = e.x * 4.2 + e.y * 0.55 * (0.4 + 0.6 * sin(PI * clampf(e.x, 0.05, 0.95)))
			pts.append(Vector3(cos(wa) * (prof.y * r + 0.006), sin(wa) * (prof.y * r + 0.006), prof.x * length - 0.008))
		MeshKit.quad_n(swirl, pts[0], pts[1], pts[2], pts[3], ((pts[0] as Vector3) * Vector3(1, 1, 0)).normalized() + Vector3(0, 0, -0.8))
	rotor.add_child(MeshKit.mi(MeshKit.finish(swirl, MeshKit.mat(Color(0.92, 0.92, 0.90), 0.6, 0.0)), "Swirl"))
	root.add_child(_mounted(rotor))
	return rotor

## The skin between rows of points, shaded smooth. It faces along (the next
## point on) x (the next row); `flip`, the other way.
static func _sheet(out: SurfaceTool, rows: Array, flip: bool) -> void:
	var last: int = (rows[0] as Array).size() - 1
	var norms: Array = []
	for r in rows.size():
		var line: Array = []
		for i in last + 1:
			var a: Vector3 = (rows[r][mini(i + 1, last)] as Vector3) - (rows[r][maxi(i - 1, 0)] as Vector3)
			var b: Vector3 = (rows[mini(r + 1, rows.size() - 1)][i] as Vector3) - (rows[maxi(r - 1, 0)][i] as Vector3)
			var n: Vector3 = a.cross(b).normalized()
			line.append(-n if flip else n)
		norms.append(line)
	for r in rows.size() - 1:
		for i in last:
			MeshKit.tri_smooth(out, rows[r][i], rows[r][i + 1], rows[r + 1][i + 1],
				norms[r][i], norms[r][i + 1], norms[r + 1][i + 1])
			MeshKit.tri_smooth(out, rows[r][i], rows[r + 1][i + 1], rows[r + 1][i],
				norms[r][i], norms[r + 1][i + 1], norms[r + 1][i])

## The pair of intakes on a fighter's cheeks. Each is a four-sided mouth whose
## inner wall follows the body, standing off it by the diverter's gap; the top
## inner corner leads and the lip is raked back from it. Behind the lip the
## trunk runs aft and sinks into the body. `d`: {"z": the leading corner,
## "end": where it is gone, "top"/"bot": heights, "out": (top, bottom) how far
## out, "in": no nearer the middle than this, "rake": (down it, across it) how
## far the lip falls back, "round": the corners' radius, "gap": the diverter's,
## "bump": in place of a gap, how far the body swells ahead of the mouth}.
static func _add_inlets(root: Node3D, st: SurfaceTool, stations: Array, d: Dictionary, mat_paint: Material) -> void:
	const THROAT := 0.30
	const DEEP := 0.62
	const LIP := 0.028
	var top: float = d["top"]
	var bot: float = d["bot"]
	var outer: Vector2 = d["out"]
	var rake: Vector2 = d["rake"]
	var bump: float = float(d.get("bump", 0.0))
	var gap0: float = -0.03 if bump > 0.0 else float(d.get("gap", 0.08))
	var z0: float = d["z"]
	var z1: float = d["end"]
	var tall: float = top - bot
	var wide: float = maxf((outer.x + outer.y) * 0.5 - float(d["in"]), 0.3)
	# round the mouth as (across, down), 0 to 1 each: straight sides with
	# points enough to follow the body, and round corners
	var rim: Array = []
	var rad := Vector2(float(d["round"]) / wide, float(d["round"]) / tall)
	var corners: Array = [Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]
	for c in 4:
		var at: Vector2 = corners[c]
		var mid := Vector2(lerpf(rad.x, 1.0 - rad.x, at.x), lerpf(rad.y, 1.0 - rad.y, at.y))
		for q in 5:
			var ang: float = -PI * 0.5 + PI * 0.5 * (float(c) + float(q) / 4.0)
			rim.append(mid + Vector2(cos(ang), sin(ang)) * rad)
		var from: Vector2 = rim[rim.size() - 1]
		var nxt: Vector2 = corners[(c + 1) % 4]
		var ahead: Vector2 = Vector2(lerpf(rad.x, 1.0 - rad.x, nxt.x), lerpf(rad.y, 1.0 - rad.y, nxt.y)) \
			+ Vector2(cos(PI * 0.5 * float(c)), sin(PI * 0.5 * float(c))) * rad
		for q in range(1, 6):
			rim.append(from.lerp(ahead, float(q) / 6.0))
	for sx: float in [1.0, -1.0]:
		# a ring of it: `t` of the way back along the trunk, or `into` metres
		# down the duct, drawn in by `inset`
		var ring_at := func(t: float, into: float, inset: float) -> PackedVector3Array:
			var ring := PackedVector3Array()
			# (the duct keeps its inner wall off the body all the way in)
			var gap: float = lerpf(gap0, -0.16, smoothstep(0.12, 0.6, t)) if into < 0.05 else maxf(gap0, 0.02)
			for uv: Vector2 in rim:
				var u: float = 0.5 + (uv.x - 0.5) * (1.0 - 2.0 * inset / wide)
				var v: float = 0.5 + (uv.y - 0.5) * (1.0 - 2.0 * inset / tall)
				var lip_z: float = z0 + rake.x * uv.y + rake.y * uv.x
				var z: float = lerpf(lip_z, z1, t) + into
				# and narrows as the trunk round it does, or it came out of its side
				var fade: float = smoothstep(0.35, 1.0, (z - lip_z) / (z1 - lip_z))
				var sec: Array = _section_at(stations, z)
				var y: float = lerpf(lerpf(top, bot, v), float(sec[3]), fade * 0.8)
				var near: float = maxf(_half_width(sec, y, 0.0), lerpf(float(d["in"]), 0.0, fade)) + gap
				var far: float = lerpf(outer.x, outer.y, v)
				if into < 0.05:
					far = maxf(lerpf(far, near, fade), near)
				else:
					# inside the trunk, or inside the body where that is wider
					far = lerpf(far, near - gap - 0.16, fade)
					near = minf(near, far)
				ring.append(Vector3(sx * lerpf(near, far, u), y, z))
			return ring
		var trunk: Array = []
		for i in 15:
			trunk.append(ring_at.call(float(i) / 14.0, 0.0, 0.0))
		# (which way is out goes by the winding, not by a middle: the mouth is
		# hollow on the body's side, and faces there came out inside out)
		var rows_out: Array = []
		for r: PackedVector3Array in trunk:
			var closed: Array = Array(r)
			closed.append(r[0])
			rows_out.append(closed)
		_sheet(st, rows_out, sx > 0.0)
		var tube := func(into_st: SurfaceTool, a: PackedVector3Array, b: PackedVector3Array) -> void:
			for i in a.size():
				var k: int = (i + 1) % a.size()
				var n: Vector3 = (a[k] - a[i]).cross(b[i] - a[i])
				if n.length_squared() < 1e-14:
					n = (b[k] - a[k]).cross(b[i] - a[k])
				if n.length_squared() > 1e-14:
					MeshKit.quad_n(into_st, a[i], a[k], b[k], b[i], n.normalized() * sx)
		# the lip, turned in over a round edge, and the painted throat
		var pst := MeshKit.begin()
		var edge: Array = [trunk[0], ring_at.call(0.0, -0.016, LIP * 0.25), ring_at.call(0.0, -0.020, LIP * 0.5),
			ring_at.call(0.0, -0.010, LIP * 0.85), ring_at.call(0.0, 0.03, LIP)]
		for r in edge.size() - 1:
			var a: PackedVector3Array = edge[r]
			var b: PackedVector3Array = edge[r + 1]
			var ca: Vector3 = MeshKit.centroid(a)
			for i in a.size():
				var k: int = (i + 1) % a.size()
				var n: Vector3 = (a[k] - a[i]).cross(b[i] - a[i])
				# out of the lip: forward, and away from the middle or to it
				var want: Vector3 = Vector3(0, 0, -1) + ((a[i] - ca).normalized() * (0.6 if r < 2 else -0.6))
				if n.length_squared() > 1e-14:
					MeshKit.quad_n(pst, a[i], a[k], b[k], b[i], n.normalized() * (1.0 if n.dot(want) >= 0.0 else -1.0))
		var throat: PackedVector3Array = ring_at.call(0.0, THROAT, LIP)
		tube.call(pst, edge[4], throat)
		root.add_child(MeshKit.mi(MeshKit.finish(pst, mat_paint), "InletLip"))
		var dst := MeshKit.begin()
		var back: PackedVector3Array = ring_at.call(0.0, DEEP, LIP + 0.03)
		tube.call(dst, throat, back)
		# (from its middle: a fan from a corner skips the points along that
		# side, and the sky showed through the join)
		var hub: Vector3 = MeshKit.centroid(back)
		for i in back.size():
			MeshKit.tri(dst, hub, back[i], back[(i + 1) % back.size()], hub + Vector3(0, 0, 2.0))
		root.add_child(MeshKit.mi(MeshKit.finish(dst, MeshKit.mat(Color(0.03, 0.03, 0.035), 0.95, 0.0)), "InletDuct"))
		if bump > 0.0:
			var rows: Array = []
			for i in 17:
				var a: float = float(i) / 8.0 - 1.0
				var row: Array = []
				for k in 13:
					var b: float = float(k) / 6.0 - 1.0
					var z: float = z0 + 0.25 + a * 0.95 + rake.x * 0.4 * (b * 0.5 + 0.5)
					var y: float = lerpf(top, bot, 0.5 + b * 0.5)
					var swell: float = bump * pow(1.0 - a * a, 1.5) * pow(1.0 - b * b, 1.2)
					row.append(Vector3(sx * (_half_width(_section_at(stations, z), y, 0.0) - 0.012 + swell), y, z))
				rows.append(row)
			# (a row runs down it and the next is behind: that crosses inward
			# on the right)
			_sheet(st, rows, ((rows[8][7] as Vector3) - (rows[8][6] as Vector3)).cross((rows[9][6] as Vector3) - (rows[8][6] as Vector3)).x * sx < 0.0)

## An intake slung under the belly: a wide mouth in the shape of a smile, its
## top edge the belly's own curve held off it by the splitter's gap, a rounded
## lip, the duct dark inside, and the fairing behind it running back into the
## belly. `scoop`: {"z": the lip, "w": half its width, "d": how deep, "end":
## where it has faded into the belly, "split": a wall down the middle}.
static func _add_scoop(root: Node3D, st: SurfaceTool, stations: Array, sc: Dictionary, mat_paint: Material) -> void:
	const N := 28
	const GAP := 0.07
	const LIP := 0.030
	const DUCT := 0.40     # how far in it ends: short of the nose wheel behind it
	var z0: float = sc["z"]
	var z1: float = sc["end"]
	var hw: float = sc["w"]
	var deep: float = sc["d"]
	# across the mouth at `z`: the point `u` of the way from the middle to the
	# corner, `k` of the way down from its top edge, drawn in by `inset`
	var at := func(u: float, z: float, k: float, inset: float) -> Vector3:
		var sec: Array = _section_at(stations, z)
		var t: float = clampf((z - z0) / (z1 - z0), 0.0, 1.0)
		var w: float = lerpf(hw, hw * 0.80, t) - inset
		var d: float = deep * (1.0 - smoothstep(0.25, 1.0, t)) - inset * 2.0
		var gap: float = lerpf(GAP, -0.04, smoothstep(0.0, 1.0, clampf((z - z0) / 1.2, 0.0, 1.0))) + inset
		var x: float = u * w
		var p: float = sec[4]
		var belly: float = float(sec[3]) - float(sec[2]) \
			* pow(maxf(1.0 - pow(minf(absf(x) / float(sec[1]), 1.0), p), 0.0), 1.0 / p)
		return Vector3(x, belly - gap - k * maxf(d, 0.0) * pow(maxf(1.0 - pow(absf(u), 3.0), 0.0), 1.0 / 3.0), z)
	var us: Array = []
	for i in N + 1:
		us.append(-cos(PI * float(i) / float(N)))
	var row_of := func(z: float, k: float, inset: float) -> Array:
		var row: Array = []
		for u in us:
			row.append(at.call(u, z, k, inset))
		return row
	# outside: under it from the lip to where it is gone, and the plate on top
	# (a row runs left to right and the next is behind it: the cross of those
	# points down)
	var under: Array = []
	for i in 21:
		var f: float = float(i) / 20.0
		under.append(row_of.call(lerpf(z0, z1, f * f * 0.5 + f * 0.5), 1.0, 0.0))
	_sheet(st, under, false)
	var over: Array = []
	for i in 6:
		over.append(row_of.call(z0 + 1.25 * float(i) / 5.0, 0.0, 0.0))
	_sheet(st, over, true)
	# the lip, turned in over a round edge
	for k: float in [0.0, 1.0]:
		var lip: Array = [row_of.call(z0, k, 0.0)]
		for q in [[-0.018, 0.25], [-0.022, 0.5], [-0.012, 0.85], [0.03, 1.0]]:
			var lr: Array = row_of.call(z0, k, LIP * float(q[1]))
			for i in lr.size():
				lr[i] = (lr[i] as Vector3) + Vector3(0.0, 0.0, float(q[0]))
			lip.append(lr)
		_sheet(st, lip, k > 0.5)
	# the duct: its walls going back into the dark, and an end to it
	var dst := MeshKit.begin()
	var pst := MeshKit.begin()
	for k: float in [0.0, 1.0]:
		var near: Array = [row_of.call(z0 + 0.025, k, LIP), row_of.call(z0 + 0.16, k, LIP)]
		_sheet(pst, near, k > 0.5)
		var far: Array = [near[1], row_of.call(z0 + DUCT, k, LIP + 0.01)]
		_sheet(dst, far, k > 0.5)
	var e0: Array = row_of.call(z0 + DUCT, 0.0, LIP + 0.01)
	var e1: Array = row_of.call(z0 + DUCT, 1.0, LIP + 0.01)
	for i in N:
		MeshKit.quad_n(dst, e0[i], e0[i + 1], e1[i + 1], e1[i], Vector3.FORWARD)
	if bool(sc.get("split", false)):
		var a0: Vector3 = at.call(0.0, z0 + 0.02, 0.0, 0.0)
		var a1: Vector3 = at.call(0.0, z0 + 0.02, 1.0, 0.0)
		MeshKit.box(st, Vector3(0.05, a0.y - a1.y, DUCT - 0.04), Vector3(0.0, (a0.y + a1.y) * 0.5, z0 + DUCT * 0.5))
	root.add_child(MeshKit.mi(MeshKit.finish(pst, mat_paint), "ScoopThroat"))
	root.add_child(MeshKit.mi(MeshKit.finish(dst, MeshKit.mat(Color(0.03, 0.03, 0.035), 0.95, 0.0)), "ScoopDuct"))

## One engine inlet. The duct is lofted from a raked lip back into the fuselage
## so it reads as an opening with depth, with a splitter plate holding it off the
## skin the way a real supersonic inlet does.
static func _add_intake(st: SurfaceTool, at: Vector3, size: Vector3, yaw: float,
		side: float, style: String) -> void:
	var hw: float = size.x * 0.5
	var hh: float = size.y * 0.5
	var length: float = size.z
	# lip is raked back at the top on a caret inlet, straight on a chin inlet
	var rake: float = 0.55 if style == "caret" else 0.18
	var rings: Array = []
	var steps := 5
	for i in steps + 1:
		var t := float(i) / float(steps)
		# lip -> throat -> merge into the skin
		var w: float = lerpf(hw, hw * 0.62, t)
		var h: float = lerpf(hh, hh * 0.72, t)
		var power: float = lerpf(1.45 if style == "caret" else 2.6, 3.2, t)
		var z: float = -length * 0.5 + length * t
		var ring := MeshKit.ring(w, h, 0.0, 0.0, power, 10)
		var out := PackedVector3Array()
		for pt in ring:
			# rake the lip: the outboard top corner leads
			var lead: float = rake * (1.0 - t) * (pt.y / maxf(h, 0.01)) * hh
			var lx: float = pt.x
			var ly: float = pt.y
			var lz: float = z + lead
			# yaw the whole duct outboard
			var rx: float = lx * cos(yaw) - lz * sin(yaw)
			var rz: float = lx * sin(yaw) + lz * cos(yaw)
			out.append(at + Vector3(rx, ly, rz))
		rings.append(out)
	# Close the aft end. The duct was lofted open at both ends, so where it runs
	# into the fuselage there was a hole straight into the airframe: a ray that
	# found it came out the far side and you looked through the aeroplane. The
	# cap is buried in the fuselage and never seen.
	MeshKit.loft(st, rings, at, false, true)
	# inlet face: a dark recessed cap just inside the lip
	var cap: PackedVector3Array = rings[0]
	var sunk := PackedVector3Array()
	for pt in cap:
		sunk.append(pt + Vector3(sin(yaw), 0, cos(yaw)) * (length * 0.30))
	MeshKit.loft(st, [cap, sunk], at, false, true)
	# and a liner just inside it. The well was a single skin facing outward, so
	# looking into the intake from an angle you saw nothing at all where its far
	# wall should be and the sky came through the side of the aeroplane.
	var lin_a := PackedVector3Array()
	var lin_b := PackedVector3Array()
	for k in cap.size():
		lin_a.append(at + (cap[k] - at) * 0.985)
		lin_b.append(at + (sunk[k] - at) * 0.985)
	MeshKit.loft(st, [lin_a, lin_b], at, false, false, true)
	# boundary layer splitter between the duct and the fuselage
	var sp := PackedVector2Array([
		Vector2(-length * 0.48, -hh * 0.9), Vector2(length * 0.35, -hh * 0.75),
		Vector2(length * 0.35, hh * 0.85), Vector2(-length * 0.42, hh * 0.95)])
	MeshKit.prism(st, sp, Vector3(sin(yaw), 0, cos(yaw)), Vector3(0, 1, 0),
		Vector3(cos(yaw), 0, -sin(yaw)),
		PackedFloat32Array([0.05, 0.05, 0.05, 0.05]),
		at - Vector3(side * hw * 0.98, 0, 0))

# ---------------------------------------------------------------------------
## Build a control surface as its own node hinged about `axis`. `poly` are the
## surface corners in aircraft space; `n` is the surface normal (thickness
## direction). Deflection is a rotation about the node's local Y.
static func _hinged(poly: PackedVector3Array, p0: Vector3, axis: Vector3, n: Vector3,
		thick: float, mat: Material, nm: String, thick_te := -1.0) -> Node3D:
	var node := Node3D.new()
	node.name = nm
	var zdir := axis.cross(n).normalized()
	var xdir := axis.cross(zdir).normalized()
	node.transform = Transform3D(Basis(xdir, axis, zdir), p0)
	# Remember the rest orientation: assigning `rotation.y` later would replace the
	# whole basis with a plain Euler rotation and throw the hinge frame away.
	node.set_meta("rest", node.transform.basis)
	var flat := PackedVector2Array()
	var th := PackedFloat32Array()
	for w in poly:
		var d := w - p0
		flat.append(Vector2(d.dot(axis), d.dot(zdir)))
		# (the last two corners are its trailing edge, finer where asked for)
		th.append((thick if thick_te < 0.0 or th.size() < 2 else thick_te) * 0.5)
	var st := MeshKit.begin()
	MeshKit.prism(st, flat, Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), th)
	node.add_child(MeshKit.mi(MeshKit.finish(st, mat), "Mesh"))
	return node

static func _add_planform(st: SurfaceTool, w: Dictionary, side: float, off := Vector3.ZERO) -> void:
	_foil(st, w["poly"], float(w["t_root"]), float(w["t_tip"]), Vector3(side, 0, 0),
		Vector3(0, 0, 1), Vector3(0, 1, 0), off + Vector3(0, w["y"], 0),
		float(w.get("blunt", 0.012)), float(w.get("camber", 0.10)))

static func _add_fin(st: SurfaceTool, f: Dictionary, side: float) -> void:
	var raw: Array = f["poly"]
	var cant := deg_to_rad(f["cant"]) * side
	# poly is (z, height): up axis is tilted outboard by the cant angle
	var up := Vector3(sin(cant), cos(cant), 0.0)
	var fwd := Vector3(0, 0, 1)
	# as a planform: (height out from the root, z); a ventral fin hangs down,
	# so it is measured the other way
	var down := true
	for p in raw:
		if float((p as Vector2).y) > 0.001:
			down = false
	var plan: Array = []
	for p in raw:
		plan.append(Vector2(absf(float((p as Vector2).y)), float((p as Vector2).x)))
	_foil(st, plan, float(f["t"]), float(f["t"]) * 0.42, -up if down else up, fwd,
		up.cross(fwd).normalized(), Vector3(f["x"] * side, 0, 0), 0.01, 0.0)

## Something with an aerofoil section, lofted over its planform: a wing, a
## tailplane, a fin. `plan` is its outline as (span, chord) -- out from the
## root along the leading edge to the tip and back along the trailing edge --
## laid out in 3D along `span_ax` and `chord_ax` from `origin`, its thickness
## along `up_ax`: `t_root` and `t_tip` half the depth at the thickest, root to
## tip, `blunt` the half depth left at a trailing edge (where a flap hangs off
## it), `camber` how much more of the depth is above the chord line than below.
##
## It was a flat slab -- the outline extruded, its top and bottom flat, its
## edges square -- which is what made the B-2 a sheet of plywood and every
## other wing a plank. This is a section that is round at the nose, thickest
## a third of the way back and fine at the tail, shaded smooth.
static func _foil(st: SurfaceTool, plan: Array, t_root: float, t_tip: float, span_ax: Vector3,
		chord_ax: Vector3, up_ax: Vector3, origin: Vector3, blunt := 0.012, camber := 0.10) -> void:
	if plan.size() < 3:
		return
	var xmin := INF
	var xmax := -INF
	for p in plan:
		xmin = minf(xmin, float((p as Vector2).x))
		xmax = maxf(xmax, float((p as Vector2).x))
	if xmax - xmin < 0.01:
		return
	# spanwise stations: at every corner of the outline, and between
	var xs: Array = []
	for p in plan:
		xs.append(float((p as Vector2).x))
	xs.sort()
	var stations: Array = [xs[0]]
	var gap: float = (xmax - xmin) / 7.0
	for i in range(1, xs.size()):
		var a: float = stations[stations.size() - 1]
		var b: float = xs[i]
		if b - a < 0.002:
			continue
		var n: int = maxi(1, ceili((b - a) / gap))
		for k in range(1, n + 1):
			stations.append(lerpf(a, b, float(k) / float(n)))
	const NC := 14
	var grid_u: Array = []    # upper surface, station by station, root to tip
	var grid_l: Array = []
	for x in stations:
		var ch: Vector2 = _chord_at(plan, x)
		var tf: float = clampf(inverse_lerp(xmin, xmax, x), 0.0, 1.0)
		var t: float = lerpf(t_root, t_tip, tf)
		var cl: float = absf(ch.y - ch.x)
		# no deeper than a fifth of the chord there, so the tip's sliver is not
		# a knob
		t = minf(t, cl * 0.2 + blunt)
		var up_row := PackedVector3Array()
		var lo_row := PackedVector3Array()
		for k in NC + 1:
			var u: float = 0.5 - 0.5 * cos(PI * float(k) / float(NC))
			var h: float = t * _thickness(u) + blunt * u
			var c: float = lerpf(ch.x, ch.y, u)
			var base: Vector3 = origin + span_ax * float(x) + chord_ax * c
			up_row.append(base + up_ax * h * (1.0 + camber))
			lo_row.append(base - up_ax * h * (1.0 - camber))
		grid_u.append(up_row)
		grid_l.append(lo_row)
	_foil_skin(st, grid_u, up_ax)
	_foil_skin(st, grid_l, -up_ax)
	# the tip, closed: its upper and lower curves
	var last: int = stations.size() - 1
	var tu: PackedVector3Array = grid_u[last]
	var tl: PackedVector3Array = grid_l[last]
	var tip_n: Vector3 = span_ax.normalized()
	for k in NC:
		MeshKit.tri_n(st, tu[k], tu[k + 1], tl[k + 1], tip_n)
		MeshKit.tri_n(st, tu[k], tl[k + 1], tl[k], tip_n)
	# and the root, in the fuselage mostly, closed so it is not a hole
	var ru: PackedVector3Array = grid_u[0]
	var rl: PackedVector3Array = grid_l[0]
	for k in NC:
		MeshKit.tri_n(st, ru[k], ru[k + 1], rl[k + 1], -tip_n)
		MeshKit.tri_n(st, ru[k], rl[k + 1], rl[k], -tip_n)
	# the blunt trailing edge
	for j in last:
		var a0: Vector3 = (grid_u[j] as PackedVector3Array)[NC]
		var a1: Vector3 = (grid_u[j + 1] as PackedVector3Array)[NC]
		var b0: Vector3 = (grid_l[j] as PackedVector3Array)[NC]
		var b1: Vector3 = (grid_l[j + 1] as PackedVector3Array)[NC]
		MeshKit.quad_n(st, a0, a1, b1, b0, chord_ax.normalized())

## The aerofoil's half depth along its chord (0 the nose, 1 the tail) as a
## fraction of the thickest: NACA's four-digit thickness, scaled to one.
static func _thickness(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return maxf(10.0 * (0.2969 * sqrt(u) - 0.126 * u - 0.3516 * u * u + 0.2843 * u * u * u
		- 0.1036 * u * u * u * u), 0.0)

## One surface of a foil from its grid of points, each corner with the normal
## the grid has there, turned to face `out`.
static func _foil_skin(st: SurfaceTool, grid: Array, out: Vector3) -> void:
	var ns: int = grid.size()
	var nc: int = (grid[0] as PackedVector3Array).size()
	var norms: Array = []
	for j in ns:
		var row := PackedVector3Array()
		var g: PackedVector3Array = grid[j]
		var ga: PackedVector3Array = grid[maxi(j - 1, 0)]
		var gb: PackedVector3Array = grid[mini(j + 1, ns - 1)]
		for k in nc:
			var along: Vector3 = g[mini(k + 1, nc - 1)] - g[maxi(k - 1, 0)]
			var across: Vector3 = gb[k] - ga[k]
			var n: Vector3 = along.cross(across)
			if n.length_squared() < 1e-14:
				n = out
			n = n.normalized()
			# at the nose the surface faces forward; it is still this side's
			if n.dot(out) < 0.0:
				n = -n
			row.append(n)
		norms.append(row)
	for j in ns - 1:
		var a: PackedVector3Array = grid[j]
		var b: PackedVector3Array = grid[j + 1]
		var na: PackedVector3Array = norms[j]
		var nb: PackedVector3Array = norms[j + 1]
		for k in nc - 1:
			MeshKit.tri_smooth(st, a[k], a[k + 1], b[k + 1], na[k], na[k + 1], nb[k + 1])
			MeshKit.tri_smooth(st, a[k], b[k + 1], b[k], na[k], nb[k + 1], nb[k])

# --------------------------------------------------------------------------
# Wing planform queries. `poly` is the wing outline in (half-span, z): it runs
# from the root leading edge outboard along the leading edge to the tip, then
# back along the trailing edge to the root. Everything that has to sit ON the
# wing -- pylons, wingtip rails, navigation lamps, the vortex source -- asks
# these rather than guessing from the span and a single leading-edge corner,
# which is how stores and lamps ended up floating clear of the aeroplane.

## Outboard-most station of the planform.
static func _tip_x(poly: Array) -> float:
	var x := 0.0
	for p in poly:
		x = maxf(x, float((p as Vector2).x))
	return x

## Index of the tip, which is where the leading edge chain ends and the
## trailing edge chain begins.
static func _tip_index(poly: Array) -> int:
	var best := 0
	for i in poly.size():
		if float((poly[i] as Vector2).x) > float((poly[best] as Vector2).x):
			best = i
	return best

## Leading and trailing edge z at a half-span station, as (fore, aft).
static func _chord_at(poly: Array, x: float) -> Vector2:
	var tip := _tip_index(poly)
	var le: Array = []
	for i in range(0, tip + 1):
		le.append(poly[i])
	var te: Array = []
	for i in range(poly.size() - 1, tip - 1, -1):
		te.append(poly[i])
	return Vector2(_edge_z(le, x), _edge_z(te, x))

## Walk one edge chain, which runs inboard to outboard, and read off its z.
static func _edge_z(chain: Array, x: float) -> float:
	if chain.is_empty():
		return 0.0
	if chain.size() == 1 or x <= float((chain[0] as Vector2).x):
		return float((chain[0] as Vector2).y)
	for i in range(1, chain.size()):
		var a: Vector2 = chain[i - 1]
		var b: Vector2 = chain[i]
		if x <= b.x:
			var t: float = 0.0 if absf(b.x - a.x) < 0.0001 else (x - a.x) / (b.x - a.x)
			return lerpf(a.y, b.y, t)
	return float((chain[chain.size() - 1] as Vector2).y)

## Put a station back on the wing. `pos` only says which station it is -- how
## far out, and whether it hangs under the wing or sits on the tip rail; where
## it actually goes comes from the planform. A station inboard of the wing root
## is a fuselage or centreline station and is left exactly where it was put.
static func _on_wing(poly: Array, wing_y: float, pos: Vector3, tip: bool,
		length: float) -> Vector3:
	if poly.size() < 3:
		return pos
	var root_x: float = float((poly[0] as Vector2).x)
	var tip_x := _tip_x(poly)
	var ax := absf(pos.x)
	if ax + 0.05 < root_x or tip_x - root_x < 0.4:
		return pos
	var sx: float = 1.0 if pos.x >= 0.0 else -1.0
	# A tip rail is ON the tip; anything else keeps clear of both ends of the
	# wing so the pylon has skin to bolt to.
	ax = tip_x if tip else clampf(ax, root_x + 0.25, tip_x - 0.30)
	var c := _chord_at(poly, ax)
	var z: float
	if tip:
		# tail level with the trailing edge, so the round overhangs forward the
		# way a wingtip missile does instead of sitting in front of the wing
		z = c.y - length * 0.5 + 0.10
	else:
		# centred on the chord: a long round then overhangs at both ends, which
		# is what a pylon load looks like
		z = lerpf(c.x, c.y, 0.46)
	# Under the skin, keeping the authored clearance when it was deeper than the
	# pylon needs. A tip rail sits in the plane of the wing instead.
	var y: float = (wing_y + 0.04) if tip else (wing_y - maxf(wing_y - pos.y, 0.36))
	return Vector3(sx * ax, y, z)
