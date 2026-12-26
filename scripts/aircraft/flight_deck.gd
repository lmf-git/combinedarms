class_name FlightDeck
extends RefCounted
## What a big aeroplane has that a fighter does not, and what any aeroplane
## with somebody in it has: windows let into the skin of the nose with a flight
## deck behind them, wheel wells with doors cut out of the belly, and the crew.
##
## The airliner's windows were five tinted quads laid over the nose, half of
## them buried in the skin, and behind them nothing at all: the skin is one
## sided, so from the seat you saw out through the whole aeroplane, and from
## outside the glass was a dark stripe with no-one behind it. Its gear rotated
## out of solid belly. Both are now cut out of the fuselage's own panels (see
## `zones`): the panes and the doors are the skin that was there, so they meet
## it with no seam.

## Panels round a ring on anything with cut-outs: fifteen degrees each, so a
## window or a door can be a sensible shape.
const RING := 24
## How far in from the skin the flight deck's lining sits.
const LINING := 0.06
## How far under the top of the glareshield the screens are: seen
## under its edge from the seats.
const SCREENS := 0.31
const LINING_GREY := Color(0.56, 0.59, 0.62)
## How high the airliner's door goes above the cabin floor.
const DOOR_HEAD := 1.95

# ---------------------------------------------------------------- geometry
## Where on its ring a point of the skin lies, in degrees: 0 out along the
## right side, 90 the crown, 180 the left side, 270 the keel.
static func panel_angle(c: Vector3, stations: Array, inset := 0.0) -> float:
	var sec: Array = JetFactory._section_at(stations, c.z)
	var hw: float = maxf(float(sec[1]) - inset, 0.05)
	var hh: float = maxf(float(sec[2]) - inset, 0.05)
	var p: float = float(sec[4])
	var u: float = clampf(c.x / hw, -1.0, 1.0)
	var v: float = clampf((c.y - float(sec[3])) / hh, -1.0, 1.0)
	# undo the superellipse (see `MeshKit.ring`) to get the angle it was made at
	var cu: float = signf(u) * pow(absf(u), p * 0.5)
	var sv: float = signf(v) * pow(absf(v), p * 0.5)
	return fposmod(rad_to_deg(atan2(sv, cu)), 360.0)

## The point of a section's ring at `deg`, `inset` in from the skin.
static func ring_point(sec: Array, deg: float, inset := 0.0) -> Vector3:
	var t := deg_to_rad(deg)
	var hw: float = float(sec[1]) - inset
	var hh: float = float(sec[2]) - inset
	var e: float = 2.0 / float(sec[4])
	var cs := cos(t)
	var sn := sin(t)
	return Vector3(signf(cs) * pow(absf(cs), e) * hw,
		signf(sn) * pow(absf(sn), e) * hh + float(sec[3]), float(sec[0]))

## Every piece cut out of the fuselage skin: window panes (`glass`) and gear
## doors (`door`), each a run of stations along the body and a band of angles
## round it. Panels whose middle falls inside one are taken out of the skin
## and handed to it instead.
static func zones(spec: Dictionary) -> Array:
	var out: Array = []
	var sh: Dictionary = spec["shape"]
	if sh.has("flight_deck") or sh.has("windows"):
		for p in panes(sh.get("flight_deck", sh)):
			# cut by its planes, not by panels: no band of stations or angles
			out.append({"kind": "glass", "id": "", "planes": p, "z0": INF, "z1": -INF, "a0": 0.0, "a1": 0.0})
	# Weapon bays that are cut from the skin: each door a band of the ring,
	# [from, to, hinge] degrees, over the bay's length.
	for bay in spec.get("bays", []):
		if not (bay as Dictionary).has("skin"):
			continue
		var pv: Vector3 = bay["pivot"]
		var half: float = float(bay["door_len"]) * 0.5
		var di := 0
		for d in bay["skin"]:
			out.append({"kind": "bay", "id": "b_%s_%d" % [String(bay["id"]), di], "bay": String(bay["id"]),
				"z0": pv.z - half, "z1": pv.z + half, "a0": float(d[0]), "a1": float(d[1]),
				"hinge": float(d[2]), "stay": true, "angle": float(bay["door_angle"]),
				"top": float(bay.get("well_top", pv.y + 0.6))})
			di += 1
	# The airliner's forward door, on the left: the skin panels from its sill
	# to its head, taken out of the skin and hung on a hinge as the door
	# itself (`build_cabin_door`). A flat board laid against an uncut skin
	# showed a gap round its curved edge when shut, and when open the skin
	# was still there behind it -- one sided, so from inside it was not and
	# you saw out, and from outside you saw a painted wall.
	# A light aeroplane's is beside its seat, with a window in it.
	var dr: Array = []
	if sh.has("cabin"):
		var fl: float = sh["cabin"]["floor"]
		dr = [sh["cabin"]["door"][0], sh["cabin"]["door"][1], fl - 0.2, fl + DOOR_HEAD]
	elif (sh.get("windows", {}) as Dictionary).has("door"):
		dr = sh["windows"]["door"]
	if not dr.is_empty():
		var dz0: float = dr[0]
		var dz1: float = dr[1]
		var sec: Array = JetFactory._section_at(sh["sections"], (dz0 + dz1) * 0.5)
		var band := []
		for y in [float(dr[3]), float(dr[2])]:
			var x: float = -JetFactory._half_width(sec, y, 0.0)
			var a: float = panel_angle(Vector3(x, y, sec[0]), sh["sections"])
			# on a ring panel's edge, so the cut runs along the skin's own lines
			var step := 360.0 / float(RING)
			band.append(roundf(a / step) * step)
		out.append({"kind": "cabin_door", "id": "cabin_door", "z0": dz0, "z1": dz1,
			"a0": float(band[0]), "a1": float(band[1])})
	# the STOVL aeroplane's lift fan and inlet doors (`JetFactory.stovl_zones`)
	if bool(spec.get("stovl", false)):
		out.append_array(JetFactory.stovl_zones(sh))
	var gear: Array = spec["gear"]
	for gi in gear.size():
		var g: Dictionary = gear[gi]
		# (what goes straight up has a bulge of its own: `JetFactory._add_sponsons`)
		if not g.has("fold") or String(g["fold"]) == "up":
			continue
		var p: Vector3 = g["pos"]
		var r: float = g["r"]
		var leg: float = float(g["pivot_y"]) - p.y
		if String(g["fold"]) == "fwd":
			# a nose leg folds forward into a well under the flight deck, two
			# doors along the keel that stay open while it is down
			var half: float = float(g.get("well_deg", 15.0))
			var z0: float = p.z - leg - r - 0.15
			var z1: float = p.z + 0.35
			out.append({"kind": "door", "id": "g%d_l" % gi, "gear": gi, "z0": z0, "z1": z1,
				"a0": 270.0 - half, "a1": 270.0, "hinge": 270.0 - half, "free": 270.0, "stay": true})
			out.append({"kind": "door", "id": "g%d_r" % gi, "gear": gi, "z0": z0, "z1": z1,
				"a0": 270.0, "a1": 270.0 + half, "hinge": 270.0 + half, "free": 270.0, "stay": true})
		else:
			# a main leg folds inboard and lays its wheels flat in the belly,
			# under a door hinged at the keel that shuts again once it is done
			var band: Vector2 = g.get("well_band", Vector2(210.0, 255.0))
			var a0 := band.x
			var a1 := band.y
			if p.x > 0.0:
				a0 = fposmod(180.0 - band.y, 360.0)
				a1 = fposmod(180.0 - band.x, 360.0)
			out.append({"kind": "door", "id": "g%d" % gi, "gear": gi,
				"z0": p.z - r - 0.22, "z1": p.z + r + 0.22, "a0": a0, "a1": a1,
				"hinge": a1 if p.x < 0.0 else a0, "free": a0 if p.x < 0.0 else a1, "stay": false})
	return out

## The flight deck's data, with its bulkhead where the hold begins when it
## sits in front of one: the gunship's hold is shorter than the freighter's,
## and a fixed bulkhead left a gap between them you saw out through.
static func deck_of(spec: Dictionary) -> Dictionary:
	var sh: Dictionary = spec["shape"]
	var fd: Dictionary = (sh["flight_deck"] as Dictionary).duplicate()
	if not fd.has("bulkhead") and sh.has("hold"):
		var hd: Dictionary = sh["hold"]
		fd["bulkhead"] = (hd["pos"] as Vector3).z - (hd["half"] as Vector3).z
	return fd

## The stations the skin needs so that every cut-out edge runs along one.
static func splits(spec: Dictionary, zs: Array) -> Array:
	var out: Array = []
	for z in zs:
		if String(z["kind"]) == "glass":
			continue
		out.append(float(z["z0"]))
		out.append(float(z["z1"]))
	var sh: Dictionary = spec["shape"]
	if sh.has("flight_deck"):
		out.append(float(deck_of(spec)["bulkhead"]))
	elif sh.has("windows"):
		out.append(float(sh["windows"]["bulkhead"]))
		if (sh["windows"] as Dictionary).has("door"):
			out.append(float(sh["windows"]["door"][0]))
			out.append(float(sh["windows"]["door"][1]))
	if sh.has("cabin"):
		var cab: Dictionary = sh["cabin"]
		out.append(float(cab["z1"]))
		out.append(float(cab["door"][0]))
		out.append(float(cab["door"][1]))
	return out

## Which cut-out a panel centred on `c` belongs to, or -1.
static func zone_at(zs: Array, c: Vector3, stations: Array, inset := 0.0) -> int:
	var ang := -1.0
	for i in zs.size():
		var z: Dictionary = zs[i]
		if c.z <= float(z["z0"]) or c.z >= float(z["z1"]):
			continue
		if ang < 0.0:
			ang = panel_angle(c, stations, inset)
		if ang > float(z["a0"]) and ang < float(z["a1"]):
			return i
	return -1

static func _ekey(a: Vector3, b: Vector3) -> String:
	var ka := "%d,%d,%d" % [roundi(a.x * 1000.0), roundi(a.y * 1000.0), roundi(a.z * 1000.0)]
	var kb := "%d,%d,%d" % [roundi(b.x * 1000.0), roundi(b.y * 1000.0), roundi(b.z * 1000.0)]
	return ka + "|" + kb if ka < kb else kb + "|" + ka

# ----------------------------------------------------------------- windows
## The windows of a flight deck, each as the planes that bound it (outward
## normals). Cut along the skin's own panels they came out as whatever shape
## the panels were: posts that zigzagged, corners that stuck out into the view.
## Cut by planes they have level sills and straight posts, however the nose
## curves behind them.
##
## `fd["windows"]` is {"hub": z, "post": half the width of a post, "panes":
## [[from, to, sill, head], ...]}: from and to in degrees off the nose about
## the hub on the centre line, sill and head as heights. Right side; the left
## is its mirror.
static func panes(fd: Dictionary) -> Array:
	var w: Dictionary = fd["windows"]
	var hub := Vector3(0.0, 0.0, float(w["hub"]))
	var post: float = w["post"]
	var out: Array = []
	for side: float in [1.0, -1.0]:
		for p in w["panes"]:
			var a0: float = deg_to_rad(float(p[0]))
			var a1: float = deg_to_rad(float(p[1]))
			var n0 := Vector3(-cos(a0) * side, 0.0, -sin(a0))
			var n1 := Vector3(cos(a1) * side, 0.0, sin(a1))
			out.append([Plane(Vector3.DOWN, -float(p[2])), Plane(Vector3.UP, float(p[3])),
				Plane(n0, n0.dot(hub) - post), Plane(n1, n1.dot(hub) - post)])
	return out

## The part of a convex polygon on one side of a plane: under it, or over it.
static func _clip(poly: PackedVector3Array, pl: Plane, under: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n: int = poly.size()
	var sg: float = 1.0 if under else -1.0
	for i in n:
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[(i + 1) % n]
		var da: float = pl.distance_to(a) * sg
		var db: float = pl.distance_to(b) * sg
		if da <= 0.0:
			out.append(a)
		if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out if out.size() >= 3 else PackedVector3Array()

## A polygon cut by a window: what is inside it (or nothing), and the pieces
## left outside added to `rest`.
static func _cut(poly: PackedVector3Array, planes: Array, rest: Array, by := 0.0) -> PackedVector3Array:
	var left: PackedVector3Array = poly
	var off: Array = []
	for p: Plane in planes:
		var pl := Plane(p.normal, p.d - by)
		var o: PackedVector3Array = _clip(left, pl, false)
		if not o.is_empty():
			off.append(o)
		left = _clip(left, pl, true)
		if left.is_empty():
			rest.append(poly)
			return left
	rest.append_array(off)
	return left

## Does any window take a piece of this panel?
static func glazed(zs: Array, q: Array) -> bool:
	for z in zs:
		if String(z["kind"]) != "glass":
			continue
		for t in [[0, 1, 2], [0, 2, 3]]:
			var tri := PackedVector3Array([q[t[0]], q[t[1]], q[t[2]]])
			for p: Plane in z["planes"]:
				tri = _clip(tri, p, true)
				if tri.is_empty():
					break
			if not tri.is_empty():
				return true
	return false

## The skin's outward normal at a point of it, from the section there, so
## what is left round a window is shaded as the panels beside it are.
static func skin_normal(p: Vector3, stations: Array) -> Vector3:
	var f := func(q: Vector3) -> float:
		var sec: Array = JetFactory._section_at(stations, q.z)
		var e: float = sec[4]
		return pow(absf(q.x) / maxf(float(sec[1]), 0.05), e) \
			+ pow(absf(q.y - float(sec[3])) / maxf(float(sec[2]), 0.05), e)
	var d := 0.02
	var dz := 0.25
	var g := Vector3((f.call(p + Vector3(d, 0, 0)) - f.call(p - Vector3(d, 0, 0))) / (2.0 * d),
		(f.call(p + Vector3(0, d, 0)) - f.call(p - Vector3(0, d, 0))) / (2.0 * d),
		(f.call(p + Vector3(0, 0, dz)) - f.call(p - Vector3(0, 0, dz))) / (2.0 * dz))
	return g.normalized() if g.length_squared() > 1e-10 else Vector3.UP

static func _fan(st: SurfaceTool, poly: PackedVector3Array, n: Vector3) -> void:
	for i in range(1, poly.size() - 1):
		MeshKit.tri_n(st, poly[0], poly[i], poly[i + 1], n)

## A panel cut by every window: the pieces of it left are drawn by `keep`,
## and what falls in a window goes to `pane` with its planes.
static func _glaze(zs: Array, q: Array, keep: Callable, pane: Callable) -> void:
	for t in [[0, 1, 2], [0, 2, 3]]:
		var pieces: Array = [PackedVector3Array([q[t[0]], q[t[1]], q[t[2]]])]
		for z in zs:
			if String(z["kind"]) != "glass":
				continue
			var next: Array = []
			for pc in pieces:
				var got: PackedVector3Array = _cut(pc, z["planes"], next)
				if not got.is_empty():
					pane.call(got, z["planes"])
			pieces = next
		for pc in pieces:
			keep.call(pc)

const FRAME_W := 0.025
## The windows: the panels they fall across cut to them, what is left put
## back into the skin (`st`), the glass set a little in, a thin dark frame
## round it and a jamb back to the lining.
static func build_glass(root: Node3D, st: SurfaceTool, zs: Array, quads: Array, stations: Array,
		mat_glass: Material, mat_frame: Material) -> void:
	if quads.is_empty():
		return
	var gst := MeshKit.begin()
	var fst := MeshKit.begin()
	var jst := MeshKit.begin()
	for q in quads:
		var n: Vector3 = q[4]
		var keep := func(poly: PackedVector3Array) -> void:
			var ns: Array = []
			for p in poly:
				ns.append(skin_normal(p, stations))
			for i in range(1, poly.size() - 1):
				MeshKit.tri_smooth(st, poly[0], poly[i], poly[i + 1], ns[0], ns[i], ns[i + 1])
		var pane := func(poly: PackedVector3Array, planes: Array) -> void:
			var frame: Array = []
			var g: PackedVector3Array = _cut(poly, planes, frame, FRAME_W)
			for fr in frame:
				_fan(fst, fr, n)
				var inner := PackedVector3Array()
				for p in fr:
					inner.append(p)
				_fan(fst, inner, -n)
			if not g.is_empty():
				var set_in := PackedVector3Array()
				for p in g:
					set_in.append(p - n * 0.02)
				_fan(gst, set_in, n)
			# the jamb: along each edge on one of the planes, in that plane,
			# from the skin to the lining
			for i in poly.size():
				var a: Vector3 = poly[i]
				var b: Vector3 = poly[(i + 1) % poly.size()]
				for p: Plane in planes:
					if absf(p.distance_to(a)) > 1e-3 or absf(p.distance_to(b)) > 1e-3:
						continue
					var nm: float = n.dot(p.normal)
					var d: Vector3 = (p.normal * nm - n) * (LINING / maxf(1.0 - nm * nm, 0.2))
					# a little long each way, so no light shows at the corners or
					# along the edge of the lining
					var t: Vector3 = (b - a).normalized() * 0.055
					MeshKit.quad_n(jst, a - t, b + t, b + t + d * 1.2, a - t + d * 1.2, -p.normal)
					break
		_glaze(zs, q, keep, pane)
	var gmi := MeshKit.mi(MeshKit.finish(gst, mat_glass), "Windscreen")
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gmi)
	root.add_child(MeshKit.mi(MeshKit.finish(fst, mat_frame), "WindowFrames"))
	root.add_child(MeshKit.mi(MeshKit.finish(jst, MeshKit.mat(LINING_GREY.darkened(0.25), 0.8, 0.05)), "WindowJambs"))

## A fighter's hood: all but clear looked straight through, with only a
## breath of its coating's colour, and the sky in it where it curves away.
## One flat colour at one strength all over, it was a brown bag.
const HOOD_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
uniform vec3 tint;
uniform float body = 0.10;
uniform vec3 edge = vec3(0.74, 0.82, 0.90);
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(tint, edge, f);
	ALPHA = mix(body, max(body, 0.62), f);
	METALLIC = 0.0;
	ROUGHNESS = 0.05;
	SPECULAR = mix(0.9, 0.5, body);
}
"""
static var _hood_shader: Shader = null
## `dark`, 0 to 1: how heavily it is coated (`shape["glass_dark"]`).
static func hood_glass(tint: Color, dark := 0.0) -> ShaderMaterial:
	if _hood_shader == null:
		_hood_shader = Shader.new()
		_hood_shader.code = HOOD_SHADER
	var m := ShaderMaterial.new()
	m.shader = _hood_shader
	var c: Color = tint.lerp(Color(0.56, 0.63, 0.68), 0.55)
	# a heavy coating is a deep smoke of its own colour, not a paler one
	# (in linear light, as the shader takes it)
	c = c.lerp(tint.darkened(0.80).srgb_to_linear(), smoothstep(0.0, 0.8, dark))
	m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("body", lerpf(0.10, 0.955, dark))
	var e: Color = Color(0.74, 0.82, 0.90).lerp(tint.darkened(0.45).srgb_to_linear(), smoothstep(0.0, 0.8, dark))
	m.set_shader_parameter("edge", Vector3(e.r, e.g, e.b))
	return m

## Glass that can be seen through. The canopies were opaque mirrors: nobody
## could be seen in an aeroplane, so there was nobody in one to shoot.
static func clear_glass(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(tint.r, tint.g, tint.b, 0.42)
	m.roughness = 0.04
	m.metallic = 0.55
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.6
	m.emission_enabled = true
	m.emission = Color(0.05, 0.045, 0.02)
	return m

# --------------------------------------------------------------- the inside
## The inside of the nose as far back as `bulk`, and the bulkhead there.
static func build_lining(root: Node3D, stations: Array, zs: Array, bulk: float, door: Array) -> Node3D:
	# lining: the fuselage's own sections a little in, from the nose back to
	# the bulkhead, with the windows left open in it
	var rings: Array = []
	for s in stations:
		if float(s[0]) <= bulk + 0.001:
			rings.append(MeshKit.ring(maxf(float(s[1]) - LINING, 0.04), maxf(float(s[2]) - LINING, 0.04),
				s[3], s[0], s[4], RING))
	var lst := MeshKit.begin()
	var door_zone: Array = zs.filter(func(zz): return String(zz["kind"]) == "cabin_door")
	var held := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> bool:
		var q: Array = [a, b, c, d]
		if zone_at(door_zone, (a + b + c + d) * 0.25, stations, LINING) >= 0:
			return true            # the door's own inside, on the door
		if not glazed(zs, q):
			return false
		# `n` is the way the skin outside it faces; the lining faces in
		var axis := Vector3(0.0, float(JetFactory._section_at(stations, a.z)[3]), (a.z + c.z) * 0.5)
		var to_in: Vector3 = n if n.dot(axis - (a + b + c + d) * 0.25) > 0.0 else -n
		_glaze(zs, q, func(poly: PackedVector3Array) -> void: _fan(lst, poly, to_in),
			func(_poly: PackedVector3Array, _planes: Array) -> void: pass)
		return true
	MeshKit.loft(lst, rings, Vector3.ZERO, false, false, true, held)
	# the bulkhead, facing forward into the flight deck, with the doorway
	# aft through it when there is somewhere to go
	var back: PackedVector3Array = rings[rings.size() - 1]
	bulkhead(lst, back, Vector3(0, 0, -1), door)
	var lining := MeshKit.mi(MeshKit.finish(lst, MeshKit.mat(LINING_GREY, 0.8, 0.05)), "DeckLining")
	lining.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lining)
	return lining

## The flight deck's lining, floor, panels, seats and the bulkhead behind
## them. Returns the parts, for the cockpit list.
static func build_deck(root: Node3D, spec: Dictionary, stations: Array, zs: Array) -> Array:
	var fd: Dictionary = deck_of(spec)
	var bulk: float = fd["bulkhead"]
	var floor_y: float = fd["floor"]
	var panel_z: float = fd["panel_z"]
	var parts: Array = []

	parts.append(build_lining(root, stations, zs, bulk, fd.get("door", [])))

	var bins := {}
	var mats := {
		"floor": MeshKit.mat(Color(0.17, 0.19, 0.23), 0.95, 0.0),
		"panel": MeshKit.mat(Color(0.33, 0.36, 0.40), 0.75, 0.15),
		"black": MeshKit.mat(Color(0.05, 0.05, 0.055), 0.9, 0.0),
		"seat": MeshKit.mat(Color(0.20, 0.22, 0.27), 0.9, 0.0),
		"metal": MeshKit.mat(Color(0.55, 0.57, 0.6), 0.35, 0.8),
		"sky": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.10, 0.32, 0.75)),
		"ground": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.42, 0.24, 0.10)),
		"green": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.10, 0.75, 0.25)),
		"amber": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.95, 0.55, 0.08)),
		"white": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.75, 0.78, 0.8)),
		"magenta": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.8, 0.15, 0.7)),
	}
	var box := func(kind: String, size: Vector3, at: Vector3) -> void:
		if not bins.has(kind):
			bins[kind] = MeshKit.begin()
		MeshKit.box(bins[kind], size, at)

	# floor, from the foot of the panel to the bulkhead
	var fz: float = panel_z - 0.1
	var fst := MeshKit.begin()
	while fz < bulk - 0.01:
		var z2: float = minf(fz + 0.3, bulk)
		var w0: float = JetFactory._half_width(JetFactory._section_at(stations, fz), floor_y, LINING)
		var w1: float = JetFactory._half_width(JetFactory._section_at(stations, z2), floor_y, LINING)
		MeshKit.quad_n(fst, Vector3(-w0, floor_y, fz), Vector3(w0, floor_y, fz),
			Vector3(w1, floor_y, z2), Vector3(-w1, floor_y, z2), Vector3.UP)
		fz = z2
	var floor_mi := MeshKit.mi(MeshKit.finish(fst, mats["floor"]), "DeckFloor")
	root.add_child(floor_mi)
	parts.append(floor_mi)

	# The main panel: a wall across the nose from the floor up to the
	# glareshield, shaped to the section, so nothing ahead of it shows.
	var gs_y: float = fd["glareshield"]
	var pst := MeshKit.begin()
	var psec: Array = JetFactory._section_at(stations, panel_z)
	var bands := 6
	for i in bands:
		var y0: float = lerpf(floor_y, gs_y, float(i) / float(bands))
		var y1: float = lerpf(floor_y, gs_y, float(i + 1) / float(bands))
		var w0: float = JetFactory._half_width(psec, y0, LINING) - 0.01
		var w1: float = JetFactory._half_width(psec, y1, LINING) - 0.01
		MeshKit.quad_n(pst, Vector3(-w0, y0, panel_z), Vector3(w0, y0, panel_z),
			Vector3(w1, y1, panel_z), Vector3(-w1, y1, panel_z), Vector3(0, 0, 1))
	var panel_mi := MeshKit.mi(MeshKit.finish(pst, mats["panel"]), "MainPanel")
	root.add_child(panel_mi)
	parts.append(panel_mi)
	# glareshield over it, with the autopilot panel along its face
	var gw: float = JetFactory._half_width(psec, gs_y, LINING) - 0.04
	box.call("black", Vector3(gw * 2.0, 0.07, 0.36), Vector3(0, gs_y + 0.035, panel_z + 0.16))
	box.call("panel", Vector3(1.10, 0.06, 0.05), Vector3(0, gs_y + 0.034, panel_z + 0.325))
	for dx in [-0.40, -0.16, 0.08, 0.32]:
		box.call("amber", Vector3(0.09, 0.025, 0.01), Vector3(dx, gs_y + 0.036, panel_z + 0.351))
	# The six screens' bezels: each pilot's attitude and navigation display, the
	# engine and system pages in the middle. The pictures on them, and the
	# levers, wheels and pedals, are `FlightControls`'.
	var sy: float = gs_y - SCREENS
	for cx in [-0.86, -0.56, -0.135, 0.135, 0.56, 0.86]:
		box.call("black", Vector3(0.26, 0.26, 0.02), Vector3(cx, sy, panel_z + 0.012))
	# a standby clock and gauges either side of the middle
	for dx in [-0.345, 0.345]:
		box.call("black", Vector3(0.08, 0.08, 0.02), Vector3(dx, sy - 0.03, panel_z + 0.012))
		box.call("white", Vector3(0.05, 0.05, 0.01), Vector3(dx, sy - 0.03, panel_z + 0.023))

	# centre pedestal: thrust levers, radio and flight management boxes
	# (as far back as the seats, which in some are well back from the panel)
	var ped_len: float = maxf(1.05, float(fd["hips_z"]) - panel_z - 0.10)
	var ped_z: float = panel_z + ped_len * 0.5 + 0.05
	box.call("panel", Vector3(0.46, 0.58, ped_len), Vector3(0, floor_y + 0.29, ped_z))
	box.call("black", Vector3(0.40, 0.02, ped_len - 0.1), Vector3(0, floor_y + 0.585, ped_z))
	for mx in [-0.11, 0.11]:
		box.call("black", Vector3(0.15, 0.02, 0.2), Vector3(mx, floor_y + 0.60, panel_z + 0.18))
		box.call("green", Vector3(0.11, 0.004, 0.06), Vector3(mx, floor_y + 0.612, panel_z + 0.12))
	for rz in [0.68, 0.84]:
		box.call("amber", Vector3(0.10, 0.004, 0.02), Vector3(-0.08, floor_y + 0.597, panel_z + rz))
		box.call("amber", Vector3(0.10, 0.004, 0.02), Vector3(0.08, floor_y + 0.597, panel_z + rz))

	# the two seats, side consoles and side sticks
	var sx: float = fd["seat_x"]
	var hz: float = fd["hips_z"]
	var hy: float = fd["hips_y"]
	for side in [-1.0, 1.0]:
		var x: float = side * sx
		box.call("seat", Vector3(0.52, 0.11, 0.52), Vector3(x, hy - 0.17, hz + 0.02))
		box.call("seat", Vector3(0.52, 0.82, 0.13), Vector3(x, hy + 0.26, hz + 0.31))
		box.call("seat", Vector3(0.34, 0.22, 0.12), Vector3(x, hy + 0.80, hz + 0.33))
		box.call("metal", Vector3(0.26, hy - 0.22 - floor_y, 0.36),
			Vector3(x, floor_y + (hy - 0.22 - floor_y) * 0.5, hz + 0.02))
		for ax in [-0.29, 0.29]:
			box.call("seat", Vector3(0.06, 0.06, 0.40), Vector3(x + ax, hy + 0.10, hz - 0.02))
		# outboard console and the stick on it
		# (inside the lining at its front corner, in a narrow nose)
		var cw: float = 0.34
		var room: float = JetFactory._half_width(JetFactory._section_at(stations, hz - 0.75), floor_y + 0.08, LINING)
		var cx: float = side * minf(sx + 0.58, room - cw * 0.5)
		box.call("panel", Vector3(cw, 0.62, 1.25), Vector3(cx, floor_y + 0.31, hz - 0.12))
		box.call("black", Vector3(cw - 0.04, 0.02, 1.1), Vector3(cx, floor_y + 0.62, hz - 0.12))
	# the overhead panel, under the crown between and above the pilots
	var ov: Array = overhead_of(fd, stations)
	var oz0: float = ov[2]
	var oz1: float = ov[3]
	var ocen: float = (oz0 + oz1) * 0.5
	var oy: float = float(ov[4]) + 0.035
	box.call("panel", Vector3(0.86, 0.07, oz1 - oz0), Vector3(0, oy, ocen))
	for k in 6:
		var zz: float = lerpf(oz0 + 0.1, oz1 - 0.1, float(k) / 5.0)
		box.call("black", Vector3(0.7, 0.01, 0.10), Vector3(0, oy - 0.04, zz))
		box.call("white" if k % 2 == 0 else "amber", Vector3(0.025, 0.006, 0.025),
			Vector3(-0.2 + 0.08 * k, oy - 0.047, zz))
	var door: Array = fd.get("door", [])
	if door.is_empty():
		# the door in the bulkhead, shut
		box.call("seat", Vector3(0.72, 1.85, 0.04), Vector3(0.0, floor_y + 0.93, bulk - 0.03))
		box.call("metal", Vector3(0.05, 0.05, 0.05), Vector3(0.28, floor_y + 1.0, bulk - 0.06))
	else:
		# the doorway aft, framed on both faces of the bulkhead
		var dx0: float = door[0]
		var dx1: float = door[1]
		var dtop: float = door[2]
		var dbot: float = floor_y
		for x in [dx0, dx1]:
			box.call("seat", Vector3(0.06, dtop - dbot, 0.16), Vector3(x, (dtop + dbot) * 0.5, bulk))
		box.call("seat", Vector3(dx1 - dx0 + 0.06, 0.06, 0.16), Vector3((dx0 + dx1) * 0.5, dtop, bulk))

	for kind in bins:
		var mi := MeshKit.mi(MeshKit.finish(bins[kind], mats[kind]), "Deck_" + String(kind))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		parts.append(mi)
	return parts

## A bulkhead across the fuselage at a ring, facing `n`, with a doorway cut
## up through it from the floor: `door` is [x from, x to, top], or empty.
static func bulkhead(st: SurfaceTool, ring: PackedVector3Array, n: Vector3, door: Array) -> void:
	if ring.is_empty():
		return
	var z: float = ring[0].z
	var poly := PackedVector2Array()
	for p in ring:
		poly.append(Vector2(p.x, p.y))
	var pieces: Array = [poly]
	if not door.is_empty():
		# from below the fuselage up to the top of the door, so what is left
		# is one piece with no hole in it, which is what triangulates
		var rect := PackedVector2Array([Vector2(float(door[0]), -100.0), Vector2(float(door[1]), -100.0),
			Vector2(float(door[1]), float(door[2])), Vector2(float(door[0]), float(door[2]))])
		pieces = Geometry2D.clip_polygons(poly, rect)
	for pc in pieces:
		var pp: PackedVector2Array = pc
		var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pp)
		for i in range(0, idx.size() - 2, 3):
			MeshKit.tri_n(st, Vector3(pp[idx[i]].x, pp[idx[i]].y, z),
				Vector3(pp[idx[i + 1]].x, pp[idx[i + 1]].y, z),
				Vector3(pp[idx[i + 2]].x, pp[idx[i + 2]].y, z), n)

## Solid steps from `bot` up to `top` (each Vector3 is the middle of that
## end, on the tread), `w` wide, risers every `rise` or so.
static func stairs(st: SurfaceTool, bot: Vector3, top: Vector3, w: float, rise := 0.2) -> void:
	var n: int = maxi(int(ceil((top.y - bot.y) / rise)), 1)
	for i in n:
		var f0: float = float(i) / float(n)
		var f1: float = float(i + 1) / float(n)
		var a: Vector3 = bot.lerp(top, f0)
		var b: Vector3 = bot.lerp(top, f1)
		var h: float = b.y - bot.y
		var c := Vector3((a.x + b.x) * 0.5, bot.y + h * 0.5 - 0.02, (a.z + b.z) * 0.5)
		var lx: float = absf(b.x - a.x)
		var lz: float = absf(b.z - a.z)
		# one tread deep along the run and `w` across it. These were as deep
		# as the stairs were wide, so each step reached back over the ones
		# below it and the treads stood well above the line walked up them.
		MeshKit.box(st, Vector3(lx if lx > lz else w, h + 0.04, lz if lz >= lx else w), c)

## The top of the tread at `p` on stairs built by `stairs` with the same
## `bot`, `top`, `w` and `rise` (all in one frame): -INF off them to the
## side or below the bottom, the top's height for `beyond` past the top.
static func tread_y(bot: Vector3, top: Vector3, w: float, p: Vector3, rise := 0.2, beyond := 1.0) -> float:
	var run := Vector2(top.x - bot.x, top.z - bot.z)
	var len2: float = run.length_squared()
	if len2 < 1e-4:
		return -INF
	var rel := Vector2(p.x - bot.x, p.z - bot.z)
	var t: float = rel.dot(run) / len2
	if absf(rel.cross(run.normalized())) > w * 0.5 or t < 0.0:
		return -INF
	if t >= 1.0:
		return top.y if (t - 1.0) * sqrt(len2) <= beyond else -INF
	var n: int = maxi(int(ceil((top.y - bot.y) / rise)), 1)
	var i: int = clampi(int(floor(t * float(n))), 0, n - 1)
	return bot.y + (top.y - bot.y) * float(i + 1) / float(n)

# ------------------------------------------------------------------- cabin
## An airliner's cabin: lining with the door cut in it, a floor, rows of
## seats either side of the aisle, the bins over them and a light at each
## window, and a bulkhead each end -- the forward one with the cockpit door.
## Its node is the frame a man walks in (`Walker._step_in_frame`): its
## origin is on the floor, z as the aircraft's. Returns it.
static func build_cabin(root: Node3D, spec: Dictionary, stations: Array) -> Node3D:
	var cab: Dictionary = spec["shape"]["cabin"]
	var fd: Dictionary = deck_of(spec)
	var floor_y: float = cab["floor"]
	var z0: float = fd["bulkhead"]
	var z1: float = cab["z1"]
	var dz0: float = cab["door"][0]
	var dz1: float = cab["door"][1]
	var node := Node3D.new()
	node.name = "Cabin"
	node.position = Vector3(0.0, floor_y, 0.0)
	root.add_child(node)
	var to_l := Vector3(0.0, -floor_y, 0.0)
	var mats := {
		"lining": MeshKit.mat(Color(0.80, 0.80, 0.78), 0.85, 0.0),
		"floor": MeshKit.mat(Color(0.20, 0.24, 0.34), 0.95, 0.0),
		"seat": MeshKit.mat(Color(0.14, 0.20, 0.38), 0.9, 0.0),
		"trim": MeshKit.mat(Color(0.55, 0.56, 0.58), 0.6, 0.2),
		"window": MeshKit.mat(Color.BLACK, 0.4, 0.0, Color(0.55, 0.70, 0.90)),
	}
	# lining, open at the door
	var rings: Array = []
	for st0 in stations:
		var zz: float = st0[0]
		if zz >= z0 - 0.001 and zz <= z1 + 0.001:
			var r: PackedVector3Array = MeshKit.ring(maxf(float(st0[1]) - LINING, 0.04),
				maxf(float(st0[2]) - LINING, 0.04), st0[3], zz, st0[4], RING)
			for k in r.size():
				r[k] = r[k] + to_l
			rings.append(r)
	var lst := MeshKit.begin()
	# open where the skin is: the same panels the door was cut from, a lining's
	# depth in, so the doorway is one hole through both and not two that
	# nearly line up
	var door_zone: Array = zones(spec).filter(func(zz): return String(zz["kind"]) == "cabin_door")
	var held := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, _n: Vector3) -> bool:
		var m: Vector3 = (a + b + c + d) * 0.25 - to_l
		return zone_at(door_zone, m, stations, LINING) >= 0
	MeshKit.loft(lst, rings, Vector3.ZERO, false, false, true, held)
	var door_w: float = float(cab.get("cockpit_door", 0.40))
	bulkhead(lst, rings[0], Vector3(0, 0, 1), [-door_w, door_w, 1.95])
	bulkhead(lst, rings[rings.size() - 1], Vector3(0, 0, -1), [])
	var lmi := MeshKit.mi(MeshKit.finish(lst, mats["lining"]), "CabinLining")
	lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(lmi)
	var bins := {}
	var box := func(kind: String, size: Vector3, at: Vector3) -> void:
		if not bins.has(kind):
			bins[kind] = MeshKit.begin()
		MeshKit.box(bins[kind], size, at)
	# The floor, as wide as the cabin is at each station. One width for the
	# whole length, from the middle, stood out through the skin where the
	# fuselage narrows to the nose and the tail.
	var mid: Array = JetFactory._section_at(stations, (z0 + z1) * 0.5)
	var fw: float = JetFactory._half_width(mid, floor_y, LINING)
	var zs: Array = [z0]
	for st1 in stations:
		if float(st1[0]) > z0 + 0.05 and float(st1[0]) < z1 - 0.05:
			zs.append(float(st1[0]))
	zs.append(z1)
	var walk_floor: Array = []
	if not bins.has("floor"):
		bins["floor"] = MeshKit.begin()
	for k in zs.size() - 1:
		var za: float = zs[k]
		var zb: float = zs[k + 1]
		var wa: float = JetFactory._half_width(JetFactory._section_at(stations, za), floor_y, LINING)
		var wb: float = JetFactory._half_width(JetFactory._section_at(stations, zb), floor_y, LINING)
		MeshKit.quad_n(bins["floor"], Vector3(-wa, 0.0, za), Vector3(wa, 0.0, za),
			Vector3(wb, 0.0, zb), Vector3(-wb, 0.0, zb), Vector3.UP)
		# where he can stand along it: clear of the wall at hip height
		var ha: float = JetFactory._half_width(JetFactory._section_at(stations, za), floor_y + 0.9, LINING)
		var hb: float = JetFactory._half_width(JetFactory._section_at(stations, zb), floor_y + 0.9, LINING)
		var hx: float = minf(minf(wa, wb), minf(ha, hb)) - 0.3
		walk_floor.append({"x0": -hx, "x1": hx, "z0": maxf(za, z0 + 0.25), "z1": minf(zb, z1 - 0.3),
			"y0": 0.0, "y1": 0.0})
	# rows: three and three, the aisle down the middle
	var solids: Array = []
	var rows: Array = cab.get("rows", [0.0, 1.0, 0])
	var first: float = rows[0]
	var pitch: float = rows[1]
	var count: int = int(rows[2])
	var aisle: float = float(cab.get("aisle", 0.27))
	var sw: float = 0.45
	for r in count:
		var rz: float = first + float(r) * pitch
		# as many seats a side as there is room for at this row
		var rw: float = JetFactory._half_width(JetFactory._section_at(stations, rz), floor_y + 0.55,
			LINING + 0.03)
		var per: int = clampi(int((rw - aisle) / sw), 0, 3)
		if per == 0:
			continue
		for side in [-1.0, 1.0]:
			for k in per:
				var x: float = side * (aisle + sw * 0.5 + float(k) * sw)
				box.call("seat", Vector3(sw - 0.04, 0.12, 0.46), Vector3(x, 0.44, rz))
				box.call("seat", Vector3(sw - 0.04, 0.70, 0.10), Vector3(x, 0.80, rz + 0.24))
				box.call("seat", Vector3(sw - 0.12, 0.16, 0.12), Vector3(x, 1.20, rz + 0.25))
				box.call("trim", Vector3(0.05, 0.38, 0.36), Vector3(x - side * sw * 0.5, 0.19, rz))
			box.call("trim", Vector3(0.05, 0.06, 0.44), Vector3(side * aisle, 0.62, rz))
			solids.append([Vector3(side * (aisle + sw * float(per) * 0.5), 0.65, rz + 0.05),
				Vector3(sw * float(per), 1.3, 0.62)])
	# An aeroplane that carries no passengers: `consoles` [[z, side], ...], a
	# desk of screens against the wall with its operator's seat, and
	# `benches` [[from, to], ...], canvas seats down both walls.
	for cn in cab.get("consoles", []):
		var cz: float = cn[0]
		var cs: float = cn[1]
		var wall: float = JetFactory._half_width(JetFactory._section_at(stations, cz), floor_y + 1.2, LINING + 0.03)
		box.call("trim", Vector3(0.55, 1.35, 1.10), Vector3(cs * (wall - 0.275), 0.68, cz))
		for sz in [-0.26, 0.26]:
			box.call("window", Vector3(0.015, 0.30, 0.42), Vector3(cs * (wall - 0.557), 1.08, cz + sz))
		box.call("trim", Vector3(0.24, 0.04, 1.05), Vector3(cs * (wall - 0.66), 0.74, cz))
		var ox: float = cs * (wall - 1.08)
		box.call("seat", Vector3(0.46, 0.10, 0.46), Vector3(ox, 0.46, cz))
		box.call("seat", Vector3(0.10, 0.66, 0.44), Vector3(ox - cs * 0.24, 0.80, cz))
		box.call("trim", Vector3(0.12, 0.42, 0.12), Vector3(ox, 0.21, cz))
		solids.append([Vector3(cs * (wall - 0.66), 0.68, cz), Vector3(1.32, 1.36, 1.10)])
	for bn in cab.get("benches", []):
		var bm0: float = (float(bn[0]) + float(bn[1])) * 0.5
		var bl: float = float(bn[1]) - float(bn[0])
		var bw: float = JetFactory._half_width(JetFactory._section_at(stations, bm0), floor_y + 0.45, LINING + 0.05)
		for side in [-1.0, 1.0]:
			box.call("seat", Vector3(0.44, 0.06, bl), Vector3(side * (bw - 0.22), 0.44, bm0))
			box.call("seat", Vector3(0.05, 0.55, bl), Vector3(side * (bw - 0.04), 0.78, bm0))
			box.call("trim", Vector3(0.04, 0.42, bl), Vector3(side * (bw - 0.42), 0.21, bm0))
			solids.append([Vector3(side * (bw - 0.22), 0.45, bm0), Vector3(0.44, 0.9, bl)])
	# the bins along both sides, and a window at each row
	for side in [-1.0, 1.0]:
		# the bins a row at a time, each against the wall where it is
		for r in count:
			var bzr: float = first + float(r) * pitch
			# against the wall at the bin's top edge, where the fuselage has
			# already curved in: measured at its middle, the outer top corner
			# came out through the skin the length of the cabin
			var bx: float = JetFactory._half_width(JetFactory._section_at(stations, bzr), floor_y + 1.98,
				LINING + 0.04)
			if bx > 0.8:
				box.call("trim", Vector3(0.62, 0.36, pitch), Vector3(side * (bx - 0.31), 1.78, bzr))
		for r in count:
			var rz: float = first + float(r) * pitch
			var wx: float = JetFactory._half_width(JetFactory._section_at(stations, rz), floor_y + 1.05,
				LINING + 0.01)
			box.call("window", Vector3(0.02, 0.32, 0.22), Vector3(side * wx, 1.05, rz))
	for kind in bins:
		var mi := MeshKit.mi(MeshKit.finish(bins[kind], mats[kind]), "Cabin_" + String(kind))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	# where a man can walk: the cabin, the cockpit through its door, and out
	# of the forward door onto the stairs
	var cw: float = fw - 0.3
	var deck_w: float = JetFactory._half_width(JetFactory._section_at(stations, float(fd["hips_z"])),
		floor_y + 0.3, LINING) - 0.35
	var walk: Array = walk_floor.duplicate()
	walk.append_array([
		{"x0": -door_w + 0.1, "x1": door_w - 0.1, "z0": z0 - 0.4, "z1": z0 + 0.4, "y0": 0.0, "y1": 0.0},
		{"x0": -deck_w, "x1": deck_w, "z0": float(fd["panel_z"]) + 0.75, "z1": z0 - 0.15,
			"y0": 0.0, "y1": 0.0},
		{"x0": -fw - 0.9, "x1": -cw + 0.2, "z0": dz0 + 0.15, "z1": dz1 - 0.15, "y0": 0.0, "y1": 0.0},
	])
	node.set_meta("walk", walk)
	solids.append_array(deck_solids(fd, floor_y))
	node.set_meta("solid", solids)
	node.set_meta("half", Vector3(fw, 2.0, (z1 - z0) * 0.5))
	node.set_meta("exit", {"x": -fw - 0.45, "z0": dz0, "z1": dz1})
	node.set_meta("helm", helm_of(fd, floor_y))
	node.set_meta("stations", stations)
	node.set_meta("origin", Vector3(0.0, floor_y, 0.0))
	node.set_meta("overhead", [overhead_of(fd, stations)])
	return node

## The overhead panel's underside as [x from, x to, z from, z to, y], in the
## aircraft's frame: what a man ducks under on the flight deck.
static func overhead_of(fd: Dictionary, stations: Array) -> Array:
	var hz: float = fd["hips_z"]
	var oz0: float = hz - 0.55
	var oz1: float = minf(hz + 0.75, float(fd["bulkhead"]) - 0.05)
	var sec: Array = JetFactory._section_at(stations, oz0)
	# tucked up close under the crown: hung lower, a man had to duck it
	var oy: float = float(sec[2]) + float(sec[3]) - LINING - 0.07
	return [-0.43, 0.43, oz0, oz1, oy - 0.035]

## Where the ceiling is over `lp` in `frame` (its own frame): the inside of
## the fuselage at that station and that far out from the middle, or the
## underside of an overhead panel. INF where the frame says nothing.
static func roof_at(frame: Node3D, lp: Vector3) -> float:
	var st: Array = frame.get_meta("stations", [])
	if st.is_empty():
		# a ship of rooms (`StarshipDecks`) says how high each of them is
		var best := -INF
		for zd in frame.get_meta("walk", []):
			var z: Dictionary = zd
			if z.has("top") and lp.x >= float(z["x0"]) - HoldSpace.BODY and lp.x <= float(z["x1"]) + HoldSpace.BODY \
					and lp.z >= float(z["z0"]) - HoldSpace.BODY and lp.z <= float(z["z1"]) + HoldSpace.BODY \
					and minf(float(z["y0"]), float(z["y1"])) <= lp.y + 0.6 and float(z["top"]) > lp.y - 0.6:
				best = maxf(best, float(z["top"]))
		return best if best > -INF else INF
	var o: Vector3 = frame.get_meta("origin", Vector3.ZERO)
	var a: Vector3 = lp + o
	var sec: Array = JetFactory._section_at(st, a.z)
	var hw: float = maxf(float(sec[1]) - LINING, 0.1)
	var hh: float = maxf(float(sec[2]) - LINING, 0.1)
	var pw: float = float(sec[4])
	var u: float = clampf(absf(a.x) / hw, 0.0, 1.0)
	var top: float = float(sec[3]) + hh * pow(maxf(1.0 - pow(u, pw), 0.0), 1.0 / pw)
	for ob in frame.get_meta("overhead", []):
		if a.x >= float(ob[0]) and a.x <= float(ob[1]) and a.z >= float(ob[2]) and a.z <= float(ob[3]):
			top = minf(top, float(ob[4]))
	return top - o.y

## How far a man standing at `lp` on `floor_y` has to bend to keep his head
## under the ceiling there, 0 to 1.
const HEAD_ROOM := 1.86
static func stoop_at(frame: Node3D, lp: Vector3, floor_y: float) -> float:
	var roof: float = roof_at(frame, lp)
	if roof == INF:
		return 0.0
	return clampf((HEAD_ROOM - (roof - floor_y)) / 0.32, 0.0, 1.0)

## What is in the way on a flight deck, in a frame whose floor is at
## `floor_y` (aircraft) -- the seats, the pedestal, the consoles.
static func deck_solids(fd: Dictionary, floor_y: float) -> Array:
	var dy: float = float(fd["floor"]) - floor_y
	var sx: float = fd["seat_x"]
	var hz: float = fd["hips_z"]
	var pz: float = fd["panel_z"]
	var out: Array = []
	for side in [-1.0, 1.0]:
		out.append([Vector3(side * sx, dy + 0.6, hz + 0.1), Vector3(0.56, 1.2, 0.66)])
		out.append([Vector3(side * (sx + 0.58), dy + 0.31, hz - 0.12), Vector3(0.34, 0.62, 1.25)])
	out.append([Vector3(0.0, dy + 0.29, pz + 0.575), Vector3(0.46, 0.58, 1.05)])
	return out

## Where to stand to take the captain's seat: just aft of it.
static func helm_of(fd: Dictionary, floor_y: float) -> Vector3:
	return Vector3(-float(fd["seat_x"]), float(fd["floor"]) - floor_y, float(fd["hips_z"]) + 0.75)

## The stair truck at an airliner's forward door, from the sill down to the
## ground outboard of it. Returns its node; its metadata says where it is.
static func build_airstairs(root: Node3D, top: Vector3, foot: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = "Airstairs"
	root.add_child(node)
	var st := MeshKit.begin()
	stairs(st, foot + Vector3(0, 0.0, 0), top - Vector3(0.3, 0.0, 0.0), 1.1)
	# the platform at the door, the rails, and the truck under it all
	MeshKit.box(st, Vector3(1.0, 0.08, 1.3), top + Vector3(-0.45, -0.04, 0.0))
	for sz in [-0.6, 0.6]:
		MeshKit.rod(st, foot + Vector3(0, 0.95, sz), top + Vector3(0, 0.95, sz), 0.03, 0.03, 6)
		MeshKit.rod(st, top + Vector3(-0.95, 0.95, sz), top + Vector3(0.05, 0.95, sz), 0.03, 0.03, 6)
	var mid: Vector3 = (top + foot) * 0.5
	# The truck under the upper flight only, so the bottom steps come right
	# down to the ground in front of it. Run the whole length, it hid the
	# lowest steps and the stairs seemed to start a metre up its bed.
	var rise_all: float = maxf(top.y - foot.y, 0.1)
	var bed_x0: float = lerpf(foot.x, top.x - 0.3, clampf(0.80 / rise_all, 0.0, 0.9))
	var bed_x1: float = top.x + 0.3
	MeshKit.box(st, Vector3(bed_x1 - bed_x0, 0.5, 2.0), Vector3((bed_x0 + bed_x1) * 0.5, foot.y + 0.45, mid.z))
	node.add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.82, 0.80, 0.70), 0.7, 0.2)), "Truck"))
	var tyre := MeshKit.mat(Color(0.08, 0.08, 0.09), 0.95, 0.0)
	for wx in [bed_x0 + 0.45, top.x - 0.9]:
		for wz in [-0.9, 0.9]:
			var w := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.3
			cyl.bottom_radius = 0.3
			cyl.height = 0.22
			w.mesh = cyl
			w.material_override = tyre
			w.rotation_degrees = Vector3(0, 0, 90)
			w.position = Vector3(wx, foot.y + 0.3, mid.z + wz)
			node.add_child(w)
	node.set_meta("top", top)
	node.set_meta("foot", foot)
	# what feet stand on, in the aircraft's frame: the steps, then the
	# platform at the door
	node.set_meta("treads", [[foot, top - Vector3(0.3, 0.0, 0.0), 1.1, 0.2]])
	return node

## The tread under world point `p` on any of `treads` ([bot, top, w, rise]
## in `xf`'s frame), as a world height; NAN if it is over none of them.
static func treads_at(xf: Transform3D, treads: Array, p: Vector3) -> float:
	var lp: Vector3 = xf.affine_inverse() * p
	var best := -INF
	for flight in treads:
		var y: float = tread_y(flight[0], flight[1], float(flight[2]), lp, float(flight[3]))
		best = maxf(best, y)
	if best == -INF:
		return NAN
	return (xf * Vector3(lp.x, best, lp.z)).y

# ------------------------------------------------------------------- crew
## A seated crewman, hung together out of a handful of meshes rather than being the
## walking rig: there is one or two in every aeroplane in the sky, and two in every car
## on the road, seen or not. The origin is his hips; he faces -Z. `kind` "airline" is
## shirt sleeves and a headset, "aircrew" a flying suit and a helmet. `outboard` is the
## side his stick is on (-1 left), for where the hands go.
## `ik_arms`: no arms of his own -- they are drawn by whatever puts his hands
## where they go (`CarArms`), which finds where they rest at meta "hand_rest"
## and what they are in at "sleeve" and "glove".
static func crew_figure(kind: String, outboard: float, seed_v: int, ik_arms := false) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	# a policeman sits in a car the way an airline pilot sits at the controls,
	# in a dark blue shirt and a peaked cap
	var police: bool = kind == "police"
	var airline: bool = kind == "airline" or police
	var top: Color = Color(0.88, 0.89, 0.91) if airline else Pilot.SUIT
	var legs: Color = Color(0.10, 0.12, 0.19) if airline else Pilot.SUIT.darkened(0.08)
	if police:
		top = Color(0.10, 0.14, 0.28)
		legs = Color(0.07, 0.08, 0.12)
	var skin: Color = [Color(0.86, 0.68, 0.56), Color(0.70, 0.52, 0.40),
		Color(0.48, 0.33, 0.24), Color(0.80, 0.62, 0.50)][rng.randi() % 4]
	var cut: Dictionary = _crew_cut(airline, outboard)
	var sleeve := MeshKit.shared(top, 0.85, 0.0)
	var glove := MeshKit.shared(skin if airline else Pilot.GLOVE, 0.8, 0.0)
	var fig := Node3D.new()
	fig.name = "Crew"
	_wear(fig, cut, "Body", sleeve)
	_wear(fig, cut, "Legs", MeshKit.shared(legs, 0.85, 0.0))
	if ik_arms:
		fig.set_meta("hand_rest", cut["hand_rest"])
		fig.set_meta("sleeve", sleeve)
		fig.set_meta("glove", glove)
	else:
		_wear(fig, cut, "Hands", glove)
		_wear(fig, cut, "Arms", sleeve)
	# the head on a pivot of its own, so it can drop when he is hit
	var hp := Node3D.new()
	hp.name = "HeadPivot"
	hp.position = Vector3(0, 0.56, 0.06)
	fig.add_child(hp)
	_wear(hp, cut, "Neck", MeshKit.shared(skin, 0.8, 0.0))
	_wear(hp, cut, "Head", MeshKit.shared(skin, 0.75, 0.0))
	if airline:
		_wear(hp, cut, "Hair", MeshKit.shared(
			[Color(0.08, 0.06, 0.05), Color(0.30, 0.22, 0.12), Color(0.55, 0.55, 0.55)][rng.randi() % 3], 0.9, 0.0))
	if police:
		_wear(hp, cut, "Cap", MeshKit.shared(Color(0.06, 0.07, 0.10), 0.7, 0.0))
		_wear(hp, cut, "Badge", MeshKit.shared(Color(0.85, 0.75, 0.35), 0.3, 0.8))
	elif airline:
		_wear(hp, cut, "Headset", MeshKit.shared(Color(0.08, 0.08, 0.09), 0.6, 0.2))
	else:
		_wear(hp, cut, "Helmet", MeshKit.shared(Pilot.HELMET, 0.5, 0.1))
		_wear(hp, cut, "Visor", MeshKit.shared(Pilot.VISOR, 0.15, 0.6))
	fig.set_meta("head", hp)
	return fig

## One of the shapes in `cut`, in `paint`, on a crewman or on his head.
static func _wear(on: Node3D, cut: Dictionary, what: String, paint: Material) -> void:
	var p: Array = cut[what]
	var m := MeshKit.mi(p[0], what)
	m.material_override = paint
	m.position = p[1]
	m.scale = p[2]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(m)

## The shapes a crewman is hung together from, by how he sits, as [mesh, place, scale]:
## made for the first who sits like that, and everybody's after that.
static var _cuts := {}

static func _crew_cut(airline: bool, outboard: float) -> Dictionary:
	var key := [airline, outboard]
	if _cuts.has(key):
		return _cuts[key]
	var body := MeshKit.begin()
	var lower := MeshKit.begin()
	var hands := MeshKit.begin()
	var arms := MeshKit.begin()
	var hand_rest: Array = []
	# trunk: pelvis to shoulders, wider than deep
	var levels := [[-0.06, 0.17, 0.12, 0.0], [0.18, 0.15, 0.11, 0.03], [0.36, 0.185, 0.115, 0.05],
		[0.48, 0.20, 0.11, 0.06], [0.55, 0.12, 0.08, 0.06]]
	var rings: Array = []
	for lv in levels:
		var r := PackedVector3Array()
		for i in 10:
			var t := TAU * float(i) / 10.0
			r.append(Vector3(cos(t) * float(lv[1]), float(lv[0]), float(lv[3]) + sin(t) * float(lv[2])))
		rings.append(r)
	MeshKit.loft(body, rings, Vector3(0, 0.25, 0.04))
	if not airline:
		# harness straps
		MeshKit.box(body, Vector3(0.05, 0.42, 0.24), Vector3(-0.09, 0.30, 0.05))
		MeshKit.box(body, Vector3(0.05, 0.42, 0.24), Vector3(0.09, 0.30, 0.05))
	var knee_y: float = 0.02 if airline else 0.12
	var ankle := Vector3(0, -0.45, -0.52) if airline else Vector3(0, -0.22, -0.80)
	for s in [-1.0, 1.0]:
		var hip := Vector3(s * 0.10, -0.02, 0.0)
		var knee := Vector3(s * 0.12, knee_y, -0.45)
		var ank := Vector3(s * 0.12, ankle.y, ankle.z)
		MeshKit.rod(lower, hip, knee, 0.085, 0.065, 7)
		MeshKit.rod(lower, knee, ank, 0.06, 0.045, 7)
		MeshKit.box(lower, Vector3(0.10, 0.08, 0.25), ank + Vector3(0, -0.03, -0.08))
		# arms: the outboard hand on the stick or throttle, the other on his knee
		var sh := Vector3(s * 0.20, 0.47, 0.06)
		var hand: Vector3
		if airline:
			hand = Vector3(s * 0.52, 0.24, -0.15) if s == outboard else Vector3(s * 0.13, 0.08, -0.30)
		else:
			hand = Vector3(0.02, 0.08, -0.38) if s > 0.0 else Vector3(-0.28, 0.20, -0.22)
		var elbow: Vector3 = (sh + hand) * 0.5 + Vector3(s * 0.07, -0.12, 0.06)
		hand_rest.append(hand)
		MeshKit.rod(arms, sh, elbow, 0.055, 0.048, 7)
		MeshKit.rod(arms, elbow, hand, 0.046, 0.038, 7)
		MeshKit.box(hands, Vector3(0.075, 0.05, 0.10), hand + Vector3(0, 0, -0.03))
	var neck := MeshKit.begin()
	MeshKit.rod(neck, Vector3(0, -0.02, 0), Vector3(0, 0.10, -0.01), 0.05, 0.048, 7)
	var cap := MeshKit.begin()
	MeshKit.box(cap, Vector3(0.24, 0.09, 0.25), Vector3(0, 0.29, 0.0))
	MeshKit.box(cap, Vector3(0.20, 0.015, 0.09), Vector3(0, 0.25, -0.15))
	var badge := MeshKit.begin()
	MeshKit.box(badge, Vector3(0.05, 0.04, 0.01), Vector3(0, 0.29, -0.128))
	var set_st := MeshKit.begin()
	MeshKit.box(set_st, Vector3(0.025, 0.06, 0.08), Vector3(-0.11, 0.16, -0.01))
	MeshKit.box(set_st, Vector3(0.025, 0.06, 0.08), Vector3(0.11, 0.16, -0.01))
	MeshKit.box(set_st, Vector3(0.24, 0.02, 0.03), Vector3(0, 0.285, 0.0))
	MeshKit.box(set_st, Vector3(0.012, 0.012, 0.09), Vector3(-0.09, 0.12, -0.08))
	var vis := MeshKit.begin()
	MeshKit.box(vis, Vector3(0.20, 0.07, 0.04), Vector3(0, 0.17, -0.13))
	MeshKit.box(vis, Vector3(0.09, 0.07, 0.07), Vector3(0, 0.08, -0.11))
	var cut := {"hand_rest": hand_rest,
		"Head": [_ball(0.105), Vector3(0, 0.17, -0.02), Vector3(0.92, 1.08, 1.0)],
		"Hair": [_ball(0.112, true), Vector3(0, 0.19, 0.0), Vector3(0.95, 0.9, 1.0)],
		"Helmet": [_ball(0.138), Vector3(0, 0.19, -0.005), Vector3(1.0, 0.95, 1.06)]}
	var made := {"Body": body, "Legs": lower, "Hands": hands, "Arms": arms, "Neck": neck, "Cap": cap,
		"Badge": badge, "Headset": set_st, "Visor": vis}
	for what: String in made:
		# (kept with its corners: an aeroplane's far self has its crew in it)
		cut[what] = [MeshKit.finish_kept(made[what]), Vector3.ZERO, Vector3.ONE]
	_cuts[key] = cut
	return cut

## Where a crewman can be hit, in his own frame: a ball round the head and
## a capsule up the trunk.
const HEAD_AT := Vector3(0, 0.73, 0.04)
const HEAD_R := 0.13
const TRUNK_A := Vector3(0, 0.02, 0.03)
const TRUNK_B := Vector3(0, 0.50, 0.06)
const TRUNK_R := 0.19

## Where along `from`-`to` it first passes through one of `crew` still
## alive ({node, alive}, figures under `owner`), as (fraction, index); x is
## -1 if it misses them all. Shared by aircraft and vehicles.
static func crew_cross(owner: Node3D, crew: Array, from: Vector3, to: Vector3, empty: Array = []) -> Vector2:
	var inv := owner.global_transform.affine_inverse()
	var la: Vector3 = inv * from
	var lb: Vector3 = inv * to
	var span: float = maxf(la.distance_to(lb), 0.001)
	var best := Vector2(-1.0, -1.0)
	for i in crew.size():
		if not bool(crew[i]["alive"]):
			continue
		var n: Node3D = crew[i]["node"] as Node3D
		# an empty seat: nobody there to hit
		if not is_instance_valid(n) or empty.has(i):
			continue
		# its frame relative to the owner, through any parents in between
		var xf: Transform3D = inv * n.global_transform
		var mid: Vector3 = xf * Vector3(0, 0.35, -0.1)
		if Geometry3D.get_closest_point_to_segment(mid, la, lb).distance_to(mid) > 0.9:
			continue
		var head: Vector3 = xf * HEAD_AT
		var hc: Vector3 = Geometry3D.get_closest_point_to_segment(head, la, lb)
		var t := -1.0
		if hc.distance_to(head) < HEAD_R:
			t = la.distance_to(hc) / span
		var pts: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
			la, lb, xf * TRUNK_A, xf * TRUNK_B)
		if pts[0].distance_to(pts[1]) < TRUNK_R:
			var tt: float = la.distance_to(pts[0]) / span
			t = tt if t < 0.0 else minf(t, tt)
		if t >= 0.0 and (best.x < 0.0 or t < best.x):
			best = Vector2(t, float(i))
	return best

## A crewman hit: slumped forward and to one side, head down. `held` is what he has the
## controls at (`LastFlight`: pitch, roll): off the stick he hangs back in his straps, and
## over to the side it is held to.
static func slump(n: Node3D, held := Vector3(-0.5, 0.0, 0.0)) -> void:
	if not is_instance_valid(n):
		return
	var on: float = clampf(-held.x * 2.0, -0.4, 1.0)
	var side: float = clampf(-held.y * 0.45 + randf_range(-0.2, 0.2), -0.45, 0.45)
	n.rotation = Vector3(-0.42 * on, 0.0, side)
	var hp: Variant = n.get_meta("head") if n.has_meta("head") else null
	if is_instance_valid(hp) and hp is Node3D:
		(hp as Node3D).rotation = Vector3(-0.7 if on > 0.0 else 0.45, 0.0, side + randf_range(-0.3, 0.3))

static func _ball(r: float, dome := false) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * (1.0 if dome else 2.0)
	sm.is_hemisphere = dome
	sm.radial_segments = 12
	sm.rings = 6
	return sm

static func _sphere(r: float, at: Vector3, m: Material, scl := Vector3.ONE, dome := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _ball(r, dome)
	mi.material_override = m
	mi.position = at
	mi.scale = scl
	return mi

# ------------------------------------------------------------ cabin door
## The airliner's door: the skin panels cut out for it (`zones`), painted
## outside and lined inside, on a hinge just outboard of its forward edge.
## Its jamb, the skin's edge back to the lining all round the opening, goes in
## `jamb`. Returns the hinge node, which `Aircraft._animate` swings by its y.
static func build_cabin_door(qs: Array, mat_paint: Material, mat_in: Material,
		jamb: SurfaceTool, glazed_qs: Array = [], zs: Array = [], stations: Array = [],
		mat_glass: Material = null, mat_frame: Material = null) -> Node3D:
	var uses := {}
	var plain: int = qs.size()
	qs = qs + glazed_qs
	for q in qs:
		for e in 4:
			var k := _ekey(q[e], q[(e + 1) % 4])
			uses[k] = int(uses.get(k, 0)) + 1
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for q in qs:
		for e in 4:
			lo = lo.min(q[e])
			hi = hi.max(q[e])
	var hinge := Node3D.new()
	hinge.name = "CabinDoor"
	# outboard of the skin at the forward edge, so the leaf swings clear of
	# the frame rather than through it
	hinge.position = Vector3(lo.x - 0.03, (lo.y + hi.y) * 0.5, lo.z)
	var h: Vector3 = hinge.position
	var ost := MeshKit.begin()
	var ist := MeshKit.begin()
	var depth := LINING
	for qi in qs.size():
		var q: Array = qs[qi]
		var n: Vector3 = q[4]
		var o: Vector3 = n * depth
		if qi < plain:
			MeshKit.quad_n(ost, q[0] - h, q[1] - h, q[2] - h, q[3] - h, n)
			MeshKit.quad_n(ist, q[0] - h - o, q[1] - h - o, q[2] - h - o, q[3] - h - o, -n)
		for e in 4:
			var a: Vector3 = q[e]
			var b: Vector3 = q[(e + 1) % 4]
			if int(uses[_ekey(a, b)]) > 1:
				continue
			var cen: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
			var out_n: Vector3 = (a + b) * 0.5 - cen
			out_n = (out_n - n * out_n.dot(n)).normalized()
			# the leaf's own edge, and the frame round the hole facing into it
			MeshKit.quad_n(ist, a - h, b - h, b - h - o, a - h - o, out_n)
			MeshKit.quad_n(jamb, b, a, a - o, b - o, -out_n)
	if plain > 0:
		hinge.add_child(MeshKit.mi(MeshKit.finish(ost, mat_paint), "Leaf"))
	if not glazed_qs.is_empty():
		# its window, and the skin left round that: seen from both sides
		var pane_n := Node3D.new()
		pane_n.name = "DoorWindow"
		pane_n.position = -h
		hinge.add_child(pane_n)
		var gst := MeshKit.begin()
		build_glass(pane_n, gst, zs, glazed_qs, stations, mat_glass, mat_frame)
		var gm: ArrayMesh = MeshKit.finish(gst, mat_paint)
		pane_n.add_child(MeshKit.mi(gm, "LeafRound"))
		var back := MeshInstance3D.new()
		back.name = "LeafRoundInner"
		back.mesh = gm
		var bm: StandardMaterial3D = (MeshKit.mat(LINING_GREY, 0.85, 0.0) as StandardMaterial3D).duplicate()
		bm.cull_mode = BaseMaterial3D.CULL_FRONT
		back.material_override = bm
		pane_n.add_child(back)
	var imi := MeshKit.mi(MeshKit.finish(ist, mat_in), "LeafInner")
	imi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hinge.add_child(imi)
	return hinge

# -------------------------------------------------------------- gear wells
## A gear door: the skin panels of its zone, hinged along the zone's keel or
## outer edge, painted outside and grey inside. Returns its hinge node.
static func build_door(z: Dictionary, qs: Array, stations: Array, mat_paint: Material,
		mat_in: Material) -> Node3D:
	var s0: Array = JetFactory._section_at(stations, float(z["z0"]))
	var s1: Array = JetFactory._section_at(stations, float(z["z1"]))
	var ha: Vector3 = ring_point(s0, float(z["hinge"]))
	var hb: Vector3 = ring_point(s1, float(z["hinge"]))
	var axis := (hb - ha).normalized()
	var hinge := Node3D.new()
	hinge.name = "GearDoor"
	hinge.position = ha
	var ost := MeshKit.begin()
	var ist := MeshKit.begin()
	var cen := Vector3.ZERO
	for q in qs:
		var n: Vector3 = q[4]
		MeshKit.quad_n(ost, q[0] - ha, q[1] - ha, q[2] - ha, q[3] - ha, n)
		var o := n * 0.035
		MeshKit.quad_n(ist, q[0] - ha - o, q[1] - ha - o, q[2] - ha - o, q[3] - ha - o, -n)
		cen += (q[0] + q[1] + q[2] + q[3]) * 0.25 - ha
	if not qs.is_empty():
		cen /= float(qs.size())
	hinge.add_child(MeshKit.mi(MeshKit.finish(ost, mat_paint), "Skin"))
	hinge.add_child(MeshKit.mi(MeshKit.finish(ist, mat_in), "Inner"))
	# which way round the hinge swings the free edge out, away from the
	# middle of the fuselage
	var mid_y: float = float(s0[3])
	var test: Vector3 = Basis(axis, 0.2) * cen + ha
	var rest: Vector3 = cen + ha
	var sgn: float = 1.0 if Vector2(test.x, test.y - mid_y).length() > Vector2(rest.x, rest.y - mid_y).length() else -1.0
	var ang: float = deg_to_rad(float(z.get("angle", 82.0 if bool(z["stay"]) else 96.0)))
	hinge.set_meta("axis", axis)
	hinge.set_meta("ang", ang * sgn)
	hinge.set_meta("stay", bool(z["stay"]))
	return hinge

## The well behind a door: its edge is the skin's own ring across the band
## at either end, walls straight up from the band's two edges, a ceiling at
## `top`. Faces inward, and open where the skin was.
static func build_cavity(st: SurfaceTool, z: Dictionary, stations: Array, top: float) -> void:
	var a0: float = z["a0"]
	var a1: float = z["a1"]
	var steps: int = maxi(roundi((a1 - a0) / 15.0), 1)
	var ends: Array = []
	for zz in [float(z["z0"]), float(z["z1"])]:
		var sec: Array = JetFactory._section_at(stations, zz)
		var edge := PackedVector3Array()
		for k in steps + 1:
			# a hair inside the skin so the edge never shows through it
			edge.append(ring_point(sec, lerpf(a0, a1, float(k) / float(steps)), 0.01))
		ends.append(edge)
	var e0: PackedVector3Array = ends[0]
	var e1: PackedVector3Array = ends[1]
	var first0 := e0[0]
	var last0 := e0[e0.size() - 1]
	var first1 := e1[0]
	var last1 := e1[e1.size() - 1]
	var up0f := Vector3(first0.x, top, first0.z)
	var up0l := Vector3(last0.x, top, last0.z)
	var up1f := Vector3(first1.x, top, first1.z)
	var up1l := Vector3(last1.x, top, last1.z)
	# the two end walls: the band's edge, then up and across the ceiling
	for which in 2:
		var e: PackedVector3Array = ends[which]
		var poly := PackedVector3Array(e)
		poly.append(up1l if which == 1 else up0l)
		poly.append(up1f if which == 1 else up0f)
		var c := MeshKit.centroid(poly)
		var n := Vector3(0, 0, 1) if which == 0 else Vector3(0, 0, -1)
		for i in poly.size():
			MeshKit.tri_n(st, c, poly[i], poly[(i + 1) % poly.size()], n)
	var mid_x: float = (first0.x + last0.x) * 0.5
	# (not down the keel, where two doors meet over the one well)
	if absf(first0.x) > 0.02:
		MeshKit.quad_n(st, first0, first1, up1f, up0f, Vector3(signf(mid_x - first0.x), 0, 0))
	if absf(last0.x) > 0.02:
		MeshKit.quad_n(st, last0, last1, up1l, up0l, Vector3(signf(mid_x - last0.x), 0, 0))
	MeshKit.quad_n(st, up0f, up0l, up1l, up1f, Vector3.DOWN)
