class_name StreetCars
extends RefCounted
## The vehicles standing in a town's streets.
##
## A car is a side profile drawn as an outline and given its width: a lower
## body with the wheel arches cut out of it, a glasshouse on top that leans in
## towards the roof, the pillars and roof over the glass, and the wheels,
## lamps, bumpers and plates. One mesh, coloured per vertex, one material for
## all of them, and the same mesh for every car of one style and paint, so a
## street of them costs what the boxes did.
##
## The army's own light vehicles and infantry carriers stand among them too,
## left where they stopped: those are the game's models (`TankModel`), built
## once per kind off the tree and baked into one mesh.

const STYLES := ["saloon", "hatch", "estate", "suv", "pickup", "van", "taxi"]

## How often each style turns up in a faction's towns.
const MIX := {
	"usa": {"pickup": 3, "suv": 3, "saloon": 2, "van": 1, "taxi": 1},
	"uk": {"hatch": 3, "estate": 2, "saloon": 2, "van": 1, "taxi": 1},
	"france": {"hatch": 3, "van": 2, "estate": 2, "saloon": 1},
	"russia": {"saloon": 3, "hatch": 1, "suv": 1, "van": 1, "estate": 1},
	"china": {"saloon": 2, "suv": 2, "hatch": 2, "van": 1, "taxi": 1},
	"iran": {"saloon": 3, "pickup": 2, "hatch": 2, "taxi": 1},
}

const TAXI := {"usa": Color(0.93, 0.72, 0.08), "uk": Color(0.05, 0.05, 0.06),
	"russia": Color(0.92, 0.78, 0.12), "china": Color(0.80, 0.52, 0.10),
	"iran": Color(0.92, 0.76, 0.14), "france": Color(0.86, 0.86, 0.84)}

const TYRE := Color(0.06, 0.06, 0.065)
const TRIM := Color(0.10, 0.10, 0.11)
const GLASS := Color(0.07, 0.09, 0.11)
const HUB := Color(0.62, 0.63, 0.64)
const HEAD := Color(0.92, 0.92, 0.86)
const TAIL := Color(0.62, 0.04, 0.04)
const PLATE := Color(0.90, 0.90, 0.86)

static var _cache := {}
static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		# paint with the wear and the dirt of a street on it; the colours
		# are the mesh's own
		_mat = PropSkin.mat(PropSkin.PAINT, Color.WHITE, 0.34, 0.3, 1.0, true)
	return _mat

## What the pieces of a prop's `m` are drawn with: its own material, or for
## a vehicle coloured per vertex, the colour of its paint.
static func debris_material(m: Mesh) -> Material:
	if m == null or m.get_surface_count() == 0:
		return null
	var mt: Material = m.surface_get_material(0)
	# (its colours are in its corners, where a bit off it has none of its own:
	# `WaysideMeshes` says what colour the bits of a thing are)
	if (mt != _mat or _mat == null) and not m.has_meta(&"paint"):
		return mt
	# asked for by every round that goes into one, and reading it out of the
	# mesh waits for the card: once each
	if not m.has_meta(&"paint"):
		var cols: Variant = m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		m.set_meta(&"paint", (cols as PackedColorArray)[0] if cols is PackedColorArray
			and (cols as PackedColorArray).size() > 0 else Color(0.3, 0.3, 0.32))
	return MeshKit.shared(m.get_meta(&"paint"), 0.5, 0.3)

static func style_for(faction: String, rng: RandomNumberGenerator) -> String:
	var mix: Dictionary = MIX.get(faction, MIX["usa"])
	var total := 0
	for k in mix:
		total += int(mix[k])
	var pick: int = rng.randi() % total
	for k in mix:
		pick -= int(mix[k])
		if pick < 0:
			return String(k)
	return "saloon"

## The sizes of a style, for its solid boxes as much as its mesh: length,
## width, where the wheels are, the waist the glass starts at, the roof, and
## where along it the glass and roof run.
static func dims(style: String) -> Dictionary:
	var d := {"len": 4.5, "w": 1.82, "r": 0.32, "wb": 2.70, "clear": 0.17, "belt": 0.92,
		"roof": 1.44, "ws0": -0.75, "ws1": -0.05, "rs1": 1.35, "rs0": 1.65, "tail": 1.98,
		"lean": 0.20, "cargo": false}
	match style:
		"hatch":
			d.merge({"len": 3.95, "w": 1.74, "wb": 2.50, "belt": 0.90, "roof": 1.46,
				"ws0": -0.55, "ws1": 0.15, "rs1": 1.55, "rs0": 1.86, "tail": 1.90}, true)
		"estate":
			d.merge({"len": 4.65, "belt": 0.93, "roof": 1.48, "ws0": -0.80, "ws1": -0.10,
				"rs1": 2.05, "rs0": 2.22, "tail": 2.25}, true)
		"suv":
			d.merge({"len": 4.75, "w": 1.92, "r": 0.38, "wb": 2.85, "clear": 0.24, "belt": 1.12,
				"roof": 1.78, "ws0": -0.78, "ws1": -0.15, "rs1": 2.10, "rs0": 2.24, "tail": 2.30,
				"lean": 0.12}, true)
		"pickup":
			d.merge({"len": 5.3, "w": 1.92, "r": 0.38, "wb": 3.20, "clear": 0.26, "belt": 1.12,
				"roof": 1.80, "ws0": -0.95, "ws1": -0.35, "rs1": 0.70, "rs0": 0.72, "tail": 2.60,
				"lean": 0.12}, true)
		"van":
			d.merge({"len": 4.9, "w": 1.90, "r": 0.33, "wb": 3.00, "belt": 1.02, "roof": 1.98,
				"ws0": -1.75, "ws1": -1.10, "rs1": -0.25, "rs0": -0.25, "tail": 2.42,
				"lean": 0.06, "cargo": true}, true)
		"taxi":
			d.merge({"roof": 1.48}, true)
		"lorry":
			# a cab-over box lorry (`lorry`): the cab is short, its screen
			# nearly upright, and everything behind the cab is the box
			d.merge({"len": LORRY_L, "w": LORRY_HW * 2.0, "r": 0.48, "wb": 4.7, "clear": 0.55,
				"belt": LORRY_BELT, "roof": LORRY_ROOF, "ws0": -LORRY_L * 0.5 + 0.02,
				"ws1": -LORRY_L * 0.5 + 0.16, "rs1": LORRY_CAB_B, "rs0": LORRY_CAB_B,
				"tail": LORRY_L * 0.5, "lean": 0.10, "cargo": true, "lamp_y": 0.92}, true)
		"tanker":
			d = dims("lorry")
			d.merge({"len": TANKER_L, "wb": 6.7, "tail": TANKER_L * 0.5}, true)
			for k in ["ws0", "ws1", "rs0", "rs1"]:
				d[k] = float(d[k]) + TANKER_SHIFT
	# Stretched from the numbers above, which were a size short of the cars
	# they are: the bonnet a little longer, the wheels further apart, the
	# tail and the glass over it carried back with the back of the car.
	var s: float = float(STRETCH.get(style, 0.0))
	if s > 0.0:
		d["len"] = float(d["len"]) + s
		d["wb"] = float(d["wb"]) + s * 0.6
		for k in ["ws0", "ws1"]:
			d[k] = float(d[k]) - s * 0.15
		for k in ["rs0", "rs1", "tail"]:
			d[k] = float(d[k]) + s * 0.5
	return d

## How much longer each style is than its base numbers (`dims`).
const STRETCH := {"saloon": 0.25, "police": 0.25, "taxi": 0.25, "hatch": 0.25, "estate": 0.2, "suv": 0.2}

## Hatch, estate and SUV: the whole back opens, the rear window with it.
static func hatchback(style: String) -> bool:
	return style in ["hatch", "estate", "suv"]

## The solid boxes of a car of `style`, in its own frame: [size, centre].
static func solids(style: String) -> Array:
	var d := dims(style)
	var out: Array = [[Vector3(float(d["w"]), float(d["belt"]), float(d["len"])), Vector3.ZERO]]
	var z0: float = float(d["ws0"])
	var z1: float = float(d["len"]) * 0.5 - 0.1 if bool(d["cargo"]) else float(d["rs0"])
	out.append([Vector3(float(d["w"]) - 0.16, float(d["roof"]), z1 - z0), Vector3(0, 0, (z0 + z1) * 0.5)])
	return out

## `wheels` false leaves them off, for a car that is driven and has its own.
## Where each style's steering wheel is, and which way it faces, and how far
## back the front seats are: [centre, normal, seat z], by "style|faction".
static var steering := {}

## `doors` false leaves the doors out of it, for a car that has them hung
## on their hinges as pieces of their own (`CarPanels`, `doors_of`).
static func car(style: String, paint: Color, faction := "", wheels := true, doors := true,
		loose := false) -> ArrayMesh:
	var key := "%s|%s|%s%s%s%s" % [style, paint.to_html(false), faction, "" if wheels else "|bare",
		"" if doors else "|nodoor", "|loose" if loose else ""]
	if _cache.has(key):
		return _cache[key]
	# a police car is a saloon in livery, with the lights on the roof
	var police: bool = style == "police"
	if police:
		style = "saloon"
	var d := dims(style)
	var st := MeshKit.begin()
	var L: float = d["len"]
	var hw: float = float(d["w"]) * 0.5
	var r: float = d["r"]
	var wb: float = d["wb"]
	var cl: float = d["clear"]
	var belt: float = d["belt"]
	var roof: float = d["roof"]
	var front: float = -L * 0.5
	var back: float = L * 0.5
	var wz: Array = [-wb * 0.5 - 0.05, wb * 0.5 - 0.05]
	# ---- the lower body, its outline round from the front bumper ----
	var p := PackedVector2Array()
	var bonnet_z: float = float(d["ws0"])
	var rs0: float = d["rs0"]
	var tail_z: float = float(d["tail"]) - 0.05 if style == "saloon" or style == "taxi" else back - 0.10
	# The cabin is open down to its floor between the screen and the back of
	# it: through the glass there are seats in it, and a dashboard and a wheel,
	# where there was a dark lump. Its floor is raised over the wheels, where
	# an arch comes up under it.
	var cab_f: float = bonnet_z + 0.04
	var cab_b: float = minf(rs0, tail_z - 0.02) - 0.04
	var lo: float = minf(cl + 0.30, belt - 0.25)
	var steps: Array = _cabin_floor(wz, r, cab_f, cab_b, lo, belt)
	p.append(Vector2(front + 0.06, cl + 0.10))
	# Between the wheels the body has no arches and is open deep under the
	# bonnet, for the engine; the two bands outside it carry the arches and
	# stand solid either side of the engine, as the inner wings do. `pm` is
	# the middle's outline, `p` the sides'.
	var pm := PackedVector2Array([Vector2(front + 0.06, cl + 0.10), Vector2(front + 0.20, cl)])
	# under it, with the arches cut out of the sill
	for zc in wz:
		var ra: float = r + 0.07
		p.append(Vector2(float(zc) - ra, cl))
		for k in 9:
			var a: float = PI - PI * float(k) / 8.0
			p.append(Vector2(float(zc) + ra * cos(a), maxf(r + ra * sin(a) * 0.92, cl)))
		p.append(Vector2(float(zc) + ra, cl))
	pm.append(Vector2(back - 0.20, cl))
	var arch_end: int = p.size()
	p.append(Vector2(back - 0.06, cl + 0.10))
	p.append(Vector2(back, cl + 0.42))
	# the tail: a boot, a hatch, or the back of a van or a pickup's bed --
	# where a lid shuts over it (`lid_geom`), let in under the lid
	var geo: Array = lid_geom(style, d)
	var tail_lid: Dictionary = {}
	for g in geo:
		if String(g["kind"]) == "boot":
			tail_lid = g
	if tail_lid.is_empty():
		p.append(Vector2(back - 0.05, belt - 0.02))
	else:
		var o: Vector2 = tail_lid["o"]
		for q in (tail_lid["chain"] as Array):
			if String(tail_lid["face"]) == "back" and q == (tail_lid["chain"] as Array)[0]:
				p.append(q)
			p.append((q as Vector2) + o * LID_IN)
	p.append(Vector2(tail_z, belt + 0.02))
	# down into the cabin at the back of it, along its floor, up at the front
	p.append(Vector2(cab_b, belt))
	for i in range(steps.size() - 1, -1, -1):
		var sg: Array = steps[i]
		p.append(Vector2(float(sg[1]), float(sg[2])))
		p.append(Vector2(float(sg[0]), float(sg[2])))
	p.append(Vector2(cab_f, belt))
	# the middle's outline: the sides' from the back of the arches on
	for i in range(arch_end, p.size()):
		pm.append(p[i])
	# the bonnet, falling away to the nose: let in under its lid
	for q in (geo[0]["chain"] as Array):
		p.append((q as Vector2) + (geo[0]["o"] as Vector2) * LID_IN)
	p.append(Vector2(front, cl + 0.40))
	# and in the middle, under the bonnet, the engine bay: down from the
	# bulkhead to its floor, forward to the radiator, up to the nose
	var bay: Dictionary = engine_bay(d)
	var chain0: Array = geo[0]["chain"]
	var o0: Vector2 = geo[0]["o"]
	pm.append((chain0[0] as Vector2) + o0 * LID_IN)
	pm.append(Vector2(float(bay["z1"]), float(bay["floor"])))
	pm.append(Vector2(float(bay["z0"]), float(bay["floor"])))
	pm.append(Vector2(float(bay["z0"]), float((chain0[-1] as Vector2).y) - LID_IN))
	pm.append((chain0[-1] as Vector2) + o0 * LID_IN)
	pm.append(Vector2(front, cl + 0.40))
	var cw: float = float(bay["half"])
	st.set_color(paint)
	_extrude(st, pm, cw, cw)
	for sx in [-1.0, 1.0]:
		var th: float = (hw - cw) * 0.5
		var tk := PackedFloat32Array()
		tk.resize(p.size())
		tk.fill(th)
		MeshKit.prism(st, p, Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0), tk,
			Vector3(sx * (cw + th), 0, 0))
	_engine(st, bay)
	# and under each lid, dark: the shut line, and what is under it opened
	# (not the bonnet's: under that is the engine)
	st.set_color(TRIM)
	for g in geo:
		if g.has("chain") and String(g["kind"]) != "bonnet":
			_extrude(st, _lid_poly(g, LID_T, LID_IN), hw - 0.006, hw - 0.006)
	# the doors, standing up either side of the cabin's well -- a piece a
	# step of its floor, so they fill the well's side and no more: one box
	# down to the lowest step stood over the wheel arches, its face in the
	# body side's own plane, and the two fought over every pixel
	# (hung apart, `door_geom`: only the quarter panel behind the back door,
	# from where it ends over the back wheel)
	# (in its paint: left in the dark of the lids' shut lines, every car at the
	# kerb had black doors, and got its own back when somebody drove it off)
	st.set_color(paint)
	var qz: float = -INF if doors else quarter_z(style)
	for sx in [-1.0, 1.0]:
		for sg in steps:
			var z0: float = maxf(float(sg[0]), qz)
			var z1: float = float(sg[1])
			var y0: float = float(sg[2])
			if z1 - z0 < 0.005 or belt - y0 < 0.005:
				continue
			MeshKit.box(st, Vector3(0.06, belt - y0, z1 - z0), Vector3(sx * (hw - 0.03), (belt + y0) * 0.5,
				(z0 + z1) * 0.5))
	# ---- the pillars and the roof round the glass (the glass is its own:
	# `glazing`, a pane at a time, put in by `TownSet`) ----
	var gb: float = hw - 0.05
	var gr: float = hw - float(d["lean"])
	var ws0: float = d["ws0"]
	var ws1: float = d["ws1"]
	var rs1: float = d["rs1"]
	st.set_color(paint)
	var lift := 0.012
	var bz: float = lerpf(ws1, rs1, 0.42)
	for sx in [-1.0, 1.0]:
		# A pillars, along the edge of the screen
		_pillar(st, Vector2(ws0, belt), Vector2(ws1, roof), 0.10, 1.0, gb, gr, belt, roof, lift, sx)
		# B pillar between the doors, and a C pillar at the back of the glass
		_pillar(st, Vector2(bz, belt), Vector2(bz, roof), 0.11, 0.0, gb, gr, belt, roof, lift, sx)
		if style == "saloon" or style == "taxi" or style == "estate" or style == "suv":
			var cz: float = lerpf(ws1, rs1, 0.80)
			_pillar(st, Vector2(cz, belt), Vector2(cz, roof), 0.09, 0.0, gb, gr, belt, roof, lift, sx)
		_pillar(st, Vector2(rs0, belt), Vector2(rs1, roof), 0.24 if style in ["saloon", "taxi"] else 0.14, -1.0,
			gb, gr, belt, roof, lift, sx)
	# the roof, a skin over the top of the glass
	MeshKit.box(st, Vector3(gr * 2.0 + 0.03, 0.05, rs1 - ws1 + 0.06), Vector3(0, roof + 0.01, (ws1 + rs1) * 0.5))
	# ---- inside ----
	var inn := MeshKit.begin()
	_cabin(inn, style, d, paint, faction, steps, cab_f, cab_b, gb, gr, wheels)
	if bool(d["cargo"]):
		# a van's box behind the cab, as tall as the cab
		var cb := PackedVector2Array([Vector2(rs0, belt), Vector2(rs0, roof), Vector2(back - 0.08, roof),
			Vector2(back - 0.03, belt)])
		_extrude(st, cb, gb + 0.02, gr + 0.02, belt, roof)
		st.set_color(TRIM)
		MeshKit.box(st, Vector3(0.02, roof - belt - 0.15, 0.02), Vector3(gb + 0.03, (belt + roof) * 0.5, lerpf(rs0, back, 0.55)))
		MeshKit.box(st, Vector3(0.02, roof - belt - 0.15, 0.02), Vector3(-gb - 0.03, (belt + roof) * 0.5, lerpf(rs0, back, 0.55)))
		MeshKit.box(st, Vector3(0.02, roof - cl - 0.25, 0.02), Vector3(0, (roof + cl) * 0.5, back + 0.005))
	if style == "pickup":
		# the bed: its sides and tailgate standing over the deck, the deck dark
		st.set_color(paint)
		for sx in [-1.0, 1.0]:
			MeshKit.box(st, Vector3(0.08, 0.30, back - rs0 - 0.05), Vector3(sx * (hw - 0.04), belt + 0.15,
				(rs0 + back) * 0.5))
		# (the tailgate is a lid of its own: `lids`)
		st.set_color(TRIM)
		MeshKit.box(st, Vector3(hw * 2.0 - 0.18, 0.02, back - rs0 - 0.14), Vector3(0, belt + 0.03, (rs0 + back) * 0.5))
	# ---- the trim ----
	st.set_color(TRIM)
	# bumpers, front and back, the mirrors and the exhaust: part of the body
	# on a parked car, and parts of their own on one that is driven, to be
	# knocked loose and off (`CarParts`)
	if not loose:
		for part in loose_parts(style, faction):
			_part_into(st, part, d, paint, faction, Vector3.ZERO)
		st.set_color(TRIM)
	# the sills between the wheels
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.04, 0.10, wz[1] - wz[0] - (r + 0.07) * 2.0), Vector3(sx * (hw + 0.005),
			cl + 0.08, (float(wz[0]) + float(wz[1])) * 0.5))
		# a strip along the bottom of the windows, door handles, a mirror
		# (the first two on the doors themselves, when they hang apart)
		if doors:
			MeshKit.box(st, Vector3(0.03, 0.03, rs0 - ws0),
				Vector3(sx * (gb + 0.01), belt + 0.01, (ws0 + rs0) * 0.5))
			for hz in [lerpf(ws1, rs1, 0.30), lerpf(ws1, rs1, 0.72)]:
				MeshKit.box(st, Vector3(0.03, 0.04, 0.16), Vector3(sx * (hw + 0.01), belt - 0.12, hz))
	# the grille
	MeshKit.box(st, Vector3(hw * 0.95, 0.16, 0.04), Vector3(0, belt - 0.32, front + 0.03))
	# lamps: white at the front, red at the back
	st.set_color(HEAD)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.36, 0.11, 0.06), Vector3(sx * (hw - 0.26), belt - 0.27, front + 0.04))
	st.set_color(TAIL)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.30, 0.13, 0.05), Vector3(sx * (hw - 0.20), belt - 0.15, back - 0.01))
	# the back number plate (the front one is on the bumper): yellow in Britain
	st.set_color(Color(0.92, 0.78, 0.10) if faction == "uk" else PLATE)
	MeshKit.box(st, Vector3(0.52, 0.11, 0.02), Vector3(0, cl + 0.47, back + 0.01))
	if police:
		# a band down each side, and the bar of lights across the roof
		st.set_color(Color(0.08, 0.16, 0.45))
		for sx in [-1.0, 1.0]:
			MeshKit.box(st, Vector3(0.03, 0.16, L * 0.86), Vector3(sx * (hw + 0.005), belt - 0.22, 0.0))
		var bar_z: float = (float(d["ws1"]) + float(d["rs1"])) * 0.5
		st.set_color(TRIM)
		MeshKit.box(st, Vector3(1.10, 0.06, 0.26), Vector3(0, roof + 0.03, bar_z))
		st.set_color(Color(0.95, 0.12, 0.10))
		MeshKit.box(st, Vector3(0.50, 0.11, 0.24), Vector3(-0.28, roof + 0.11, bar_z))
		st.set_color(Color(0.10, 0.25, 0.98))
		MeshKit.box(st, Vector3(0.50, 0.11, 0.24), Vector3(0.28, roof + 0.11, bar_z))
	if style == "taxi":
		# the light on the roof
		st.set_color(Color(0.95, 0.90, 0.60))
		MeshKit.box(st, Vector3(0.62, 0.16, 0.22), Vector3(0, roof + 0.11, (ws1 + rs1) * 0.5))
	# ---- the wheels ----
	if wheels:
		for zc in wz:
			for sx in [-1.0, 1.0]:
				_wheel(st, Vector3(sx * (hw - 0.11), r, float(zc)), r, 0.22, sx)
	_cache[key] = _whole(st, inn, paint)
	return _cache[key]

## The body `st` and what is in it as the one mesh, moved by `o`. What it is made
## of is kept with it -- a town's fifty kinds of car come to seventeen megabytes
## -- because it is what its wreck is made from (`CarWreck`, `CarDamage`): a blast
## in a street of parked cars asked the card for each of them back.
static func _whole(st: SurfaceTool, inn: SurfaceTool, paint: Color, o := Vector3.ZERO) -> ArrayMesh:
	var m := ArrayMesh.new()
	var made_of: Array = []
	for e: Array in [[st, material()], [inn, cabin_material()]]:
		var a: Array = (e[0] as SurfaceTool).commit_to_arrays()
		if o != Vector3.ZERO:
			a[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, o) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		MeshKit.from_arrays(a, e[1], m)
		if m.get_surface_count() > made_of.size():
			made_of.append(a)
	m.set_meta(&"paint", paint)
	return MeshKit.keep(m, made_of)

# -------------------------------------------------------------- from far off
## A paint no car is in. The far self of a kind is made of one painted in it, and
## each car's own goes where that is (`FarModel.coat`): matched by its colour, the
## bumpers of a black car were its paint too, and every other was given them.
const ANY := Color(1.0, 0.0, 1.0)

## The far self of a car of `style`, `paint` and `faction`, stood in the street
## or driven down it: as it is parked, everything on it shut.
static func far_kind(style: String, faction: String, paint: Color) -> String:
	var k := "car|%s|%s" % [style, faction]
	var big: bool = cab_over(style)
	var box: Color = lorry_box(paint)
	if big:
		k += "|" + box.to_html(false)
	if FarModel.known(k):
		return k
	# (of those, one whose box is this one's)
	var any := ANY
	while big and lorry_box(any) != box:
		any.b -= 1.0 / 255.0
	MeshKit.note(true)
	var mi := MeshInstance3D.new()
	mi.mesh = lorry(any, box, faction, true, true, false, style == "tanker") if big else car(style, any, faction)
	CarLids.attach(mi, style, any)
	var glass := MeshKit.begin()
	for q: Array in prop_glazing(style):
		var a: Vector3 = q[0]
		MeshKit.quad_n(glass, a, q[1], q[2], q[3], ((q[1] as Vector3) - a).cross((q[3] as Vector3) - a).normalized())
	FarModel.make(k, [FarModel.gather(mi, {}, Transform3D.IDENTITY, [[mi.mesh, Transform3D.IDENTITY, null],
		[MeshKit.finish(glass, glass_material()), Transform3D.IDENTITY, null]])], any, FarModel.BELOW_VEHICLE)
	MeshKit.note(false)
	mi.free()
	# nobody is going to ask for one that colour
	for kept: Dictionary in [_cache, _lid_cache]:
		for n in kept.keys():
			if String(n).contains(any.to_html(false)):
				kept.erase(n)
	return k

## `mi`, a car standing in the street, watched: drawn as that when it is small.
static func far_off(mi: MeshInstance3D, style: String, paint: Color, faction: String) -> void:
	if mi == null:
		return
	var f := FarModel.watch(mi, far_kind(style, faction, paint), [mi], float(dims(style)["len"]), FarModel.BELOW_VEHICLE)
	f.coat = paint

## And one of the army's: the driven one's, its turret and its gun as they were
## left (`army`).
static func army_far_off(mi: MeshInstance3D, kind: String) -> void:
	if mi == null:
		return
	var a: Array = army(kind)
	var on: Array = []
	for x: Transform3D in a[2]:
		var n := Node3D.new()
		n.transform = x
		mi.add_child(n)
		on.append(n)
	FarModel.watch(mi, TankModel.far_name(kind), on, (a[1] as AABB).get_longest_axis_size(), FarModel.BELOW_VEHICLE)

# ------------------------------------------------------------ loose parts
## The parts of a car that can be knocked loose and off: [{kind, side, at
## (where it is fixed, the car's frame), ends (the points it hangs from)}].
## `at` is the frame its mesh is drawn in (`part_mesh`).
static func loose_parts(style: String, _faction := "") -> Array:
	var d := dims("saloon" if style == "police" else style)
	var L: float = d["len"]
	var hw: float = float(d["w"]) * 0.5
	var cl: float = d["clear"]
	var belt: float = d["belt"]
	var gb: float = hw - 0.05
	var front: float = -L * 0.5
	var back: float = L * 0.5
	var out: Array = []
	out.append({"kind": "bumper", "side": -1.0, "at": Vector3(0, cl + 0.22, front + 0.03),
		"ends": [Vector3(-hw + 0.06, cl + 0.22, front + 0.12), Vector3(hw - 0.06, cl + 0.22, front + 0.12)]})
	out.append({"kind": "bumper", "side": 1.0, "at": Vector3(0, cl + 0.22, back - 0.03),
		"ends": [Vector3(-hw + 0.06, cl + 0.22, back - 0.12), Vector3(hw - 0.06, cl + 0.22, back - 0.12)]})
	for sx in [-1.0, 1.0]:
		var m := Vector3(sx * (gb + 0.03), belt + 0.08, float(d["ws0"]) + 0.12)
		out.append({"kind": "mirror", "side": sx, "at": m, "ends": [m]})
	# the exhaust: hung under the floor down the left, out under the back
	var ex: float = -hw * 0.52
	var hang := Vector3(ex, cl + 0.06, back - 2.1)
	out.append({"kind": "exhaust", "side": -1.0, "at": hang,
		"ends": [hang, Vector3(ex, cl + 0.06, back - 0.45)]})
	return out

## One part on its own, in its own frame: what `loose_parts` says, drawn
## about its `at`.
static func part_mesh(style: String, part: Dictionary, paint: Color, faction := "") -> ArrayMesh:
	var key := "part|%s|%s|%s|%s|%s" % [style, part["kind"], str(part["side"]), paint.to_html(false), faction]
	if _cache.has(key):
		return _cache[key]
	var st := MeshKit.begin()
	_part_into(st, part, dims("saloon" if style == "police" else style), paint, faction, -(part["at"] as Vector3))
	var m: ArrayMesh = MeshKit.finish(st, material())
	_cache[key] = m
	return m

static func _part_into(st: SurfaceTool, part: Dictionary, d: Dictionary, paint: Color, _faction: String,
		o: Vector3) -> void:
	var hw: float = float(d["w"]) * 0.5
	var at: Vector3 = (part["at"] as Vector3) + o
	var side: float = part["side"]
	match String(part["kind"]):
		"bumper":
			# the bar across, and round each corner towards the wheels
			st.set_color(TRIM)
			MeshKit.box(st, Vector3(hw * 2.0 + 0.02, 0.20, 0.14), at)
			for sx in [-1.0, 1.0]:
				MeshKit.box(st, Vector3(0.05, 0.18, 0.30), at + Vector3(sx * (hw - 0.015), -0.01, -side * 0.20))
			# the rubbing strip, and the plate on the front one
			st.set_color(Color(0.16, 0.16, 0.17))
			MeshKit.box(st, Vector3(hw * 2.0 + 0.03, 0.04, 0.15), at + Vector3(0, 0.03, 0))
			if side < 0.0:
				st.set_color(PLATE)
				MeshKit.box(st, Vector3(0.52, 0.11, 0.02), at + Vector3(0, 0, -0.075))
		"mirror":
			# a stalk out of the door's corner, the housing in the paint, the
			# glass facing back
			st.set_color(TRIM)
			MeshKit.box(st, Vector3(0.08, 0.03, 0.04), at + Vector3(side * 0.03, -0.02, 0.0))
			st.set_color(paint)
			MeshKit.box(st, Vector3(0.15, 0.10, 0.07), at + Vector3(side * 0.12, 0.02, 0.0))
			st.set_color(Color(0.55, 0.62, 0.68))
			MeshKit.box(st, Vector3(0.12, 0.075, 0.01), at + Vector3(side * 0.12, 0.02, 0.037))
		"exhaust":
			# from the hanger under the floor back to the silencer, then the
			# tailpipe out under the bumper
			var steel := Color(0.36, 0.34, 0.32)
			var back: float = float(d["len"]) * 0.5
			var y: float = at.y
			var z_sil: float = back - 0.75 + o.z
			st.set_color(steel)
			MeshKit.cone(st, 0.024, 0.024, at.z - 0.25, z_sil - 0.25, Vector3(at.x, y, 0), 8)
			st.set_color(Color(0.24, 0.23, 0.22))
			MeshKit.box(st, Vector3(0.24, 0.12, 0.50), Vector3(at.x, y + 0.01, z_sil))
			st.set_color(steel)
			MeshKit.cone(st, 0.03, 0.03, z_sil + 0.25, back + 0.05 + o.z, Vector3(at.x, y, 0), 8)
			# the tailpipe's soot-black mouth
			st.set_color(Color(0.04, 0.04, 0.04))
			MeshKit.box(st, Vector3(0.045, 0.045, 0.004), Vector3(at.x, y, back + 0.053 + o.z))

## How thick a lid is, and how far in under it the body is let in: the
## difference is the dark of the shut line.
const LID_T := 0.03
const LID_IN := 0.05

## The lids of a car of `style` -- the bonnet, and a boot lid or a tailgate --
## in its own frame: [{kind, chain (the outside of it along the profile, z
## and y), o (which way is in from it), hinge (z, y), open (how far it
## swings, signed about x), face}] or a box for a pickup's tailgate.
static func lid_geom(style: String, d: Dictionary) -> Array:
	if style == "police":
		style = "saloon"
	var L: float = d["len"]
	var front: float = -L * 0.5
	var back: float = L * 0.5
	var belt: float = d["belt"]
	var cl: float = d["clear"]
	var bonnet_z: float = d["ws0"]
	var tail_z: float = float(d["tail"]) - 0.05 if style == "saloon" or style == "taxi" else back - 0.10
	var out: Array = [{"kind": "bonnet", "face": "top",
		"chain": [Vector2(bonnet_z, belt), Vector2(front + 0.30, belt - 0.12), Vector2(front + 0.04, belt - 0.22)],
		"o": Vector2(0, -1), "hinge": Vector2(bonnet_z, belt), "open": 1.15}]
	if style == "saloon" or style == "taxi":
		out.append({"kind": "boot", "face": "top",
			"chain": [Vector2(back - 0.05, belt - 0.02), Vector2(tail_z, belt + 0.02)],
			"o": Vector2(0, -1), "hinge": Vector2(tail_z, belt + 0.02), "open": -1.2})
	elif style in ["hatch", "estate", "suv"]:
		var top := Vector2(back - 0.05, belt - 0.02)
		var base := Vector2(back, cl + 0.42)
		var bot: Vector2 = base.lerp(top, 0.14 / maxf(top.y - base.y, 0.2))
		# the whole back of the car, the rear window in it, hung from the
		# back of the roof: `chain` is the panel under the glass, the part the
		# body is let in under; `upper` the frame round the glass
		var rs0: float = d["rs0"]
		var rs1: float = d["rs1"]
		var roof: float = d["roof"]
		out.append({"kind": "boot", "face": "back", "chain": [bot, top],
			"upper": [top, Vector2(rs0, belt), Vector2(rs1, roof)],
			"o": Vector2(-1, 0), "hinge": Vector2(rs1, roof), "open": -1.35})
	elif style == "pickup":
		out.append({"kind": "tailgate", "box": [Vector3(float(d["w"]), 0.30, 0.08), Vector3(0, 0.15, -0.04)],
			"hinge": Vector2(back, belt), "open": 1.5})
	return out

## The outline of the band `a` to `b` in from lid `g`'s outside.
static func _lid_poly(g: Dictionary, a: float, b: float) -> PackedVector2Array:
	var poly := PackedVector2Array()
	var o: Vector2 = g["o"]
	var ch: Array = g["chain"]
	for q in ch:
		poly.append((q as Vector2) + o * a)
	for i in range(ch.size() - 1, -1, -1):
		poly.append((ch[i] as Vector2) + o * b)
	return poly

static var _lid_cache := {}

## A car's engine bay, in its frame: from the radiator (`z0`) to the bulkhead
## (`z1`), its floor, its top under the bonnet, and the half-width of the
## middle of the body it is let into, between the wheels.
static func engine_bay(d: Dictionary) -> Dictionary:
	var L: float = d["len"]
	var front: float = -L * 0.5
	var belt: float = d["belt"]
	var cl: float = d["clear"]
	var hw: float = float(d["w"]) * 0.5
	var z1: float = float(d["ws0"]) - 0.02
	var z0: float = front + 0.24
	return {"z0": z0, "z1": z1, "floor": cl + 0.20, "top": belt - 0.22 - LID_IN - 0.02,
		"half": hw - 0.27, "belt": belt}

const ENGINE := Color(0.20, 0.20, 0.21)
const ENGINE_TOP := Color(0.42, 0.10, 0.08)
const ALLOY := Color(0.55, 0.56, 0.57)

## The engine in its bay: the block across it with the head and its cover on
## top, the air box, the battery and the coolant bottle either side, the
## radiator behind the grille, pipes between them.
static func _engine(st: SurfaceTool, bay: Dictionary) -> void:
	var z0: float = bay["z0"]
	var z1: float = bay["z1"]
	var fl: float = bay["floor"]
	var top: float = bay["top"]
	var half: float = bay["half"]
	var h: float = maxf(top - fl, 0.12)
	var zc: float = lerpf(z0, z1, 0.55)
	var deep: float = minf((z1 - z0) * 0.42, 0.55)
	# the block, across the car
	st.set_color(ENGINE)
	MeshKit.box(st, Vector3(half * 1.15, h * 0.62, deep), Vector3(-half * 0.08, fl + h * 0.31, zc))
	# the sump under it, and the gearbox off its end
	MeshKit.box(st, Vector3(half * 0.95, h * 0.12, deep * 0.8), Vector3(-half * 0.08, fl + h * 0.06, zc))
	MeshKit.box(st, Vector3(half * 0.42, h * 0.48, deep * 0.62), Vector3(half * 0.66, fl + h * 0.26, zc + deep * 0.08))
	# the head, and the cover over the cams with its ribs
	st.set_color(ALLOY)
	MeshKit.box(st, Vector3(half * 1.05, h * 0.14, deep * 0.72), Vector3(-half * 0.08, fl + h * 0.69, zc))
	st.set_color(ENGINE_TOP)
	MeshKit.box(st, Vector3(half * 0.98, h * 0.14, deep * 0.55), Vector3(-half * 0.08, fl + h * 0.83, zc))
	st.set_color(ENGINE)
	for k in 4:
		var x: float = -half * 0.08 + (float(k) - 1.5) * half * 0.24
		MeshKit.box(st, Vector3(0.05, h * 0.05, deep * 0.5), Vector3(x, fl + h * 0.92, zc))
	# the intake along the front of the head, the exhaust manifold behind
	st.set_color(ALLOY)
	MeshKit.box(st, Vector3(half * 0.9, h * 0.10, 0.07), Vector3(-half * 0.08, fl + h * 0.62, zc - deep * 0.55))
	st.set_color(Color(0.30, 0.22, 0.16))
	MeshKit.box(st, Vector3(half * 0.8, h * 0.12, 0.06), Vector3(-half * 0.08, fl + h * 0.45, zc + deep * 0.55))
	# the air box, black, on the left, and its hose to the intake
	st.set_color(Color(0.08, 0.08, 0.09))
	MeshKit.box(st, Vector3(half * 0.42, h * 0.32, deep * 0.62), Vector3(-half * 0.68, top - h * 0.22, lerpf(z0, z1, 0.25)))
	MeshKit.box(st, Vector3(0.07, 0.07, deep * 0.5), Vector3(-half * 0.55, top - h * 0.30, lerpf(z0, z1, 0.42)))
	# the battery on the right: its case and its terminals
	MeshKit.box(st, Vector3(half * 0.32, h * 0.42, 0.18), Vector3(half * 0.68, fl + h * 0.75, z1 - 0.16))
	st.set_color(Color(0.75, 0.12, 0.10))
	MeshKit.box(st, Vector3(0.03, 0.03, 0.03), Vector3(half * 0.6, fl + h * 0.98, z1 - 0.12))
	st.set_color(Color(0.10, 0.10, 0.10))
	MeshKit.box(st, Vector3(0.03, 0.03, 0.03), Vector3(half * 0.76, fl + h * 0.98, z1 - 0.12))
	# the coolant bottle, and the washer bottle's blue cap
	st.set_color(Color(0.82, 0.80, 0.70))
	MeshKit.box(st, Vector3(0.12, h * 0.35, 0.12), Vector3(-half * 0.72, fl + h * 0.7, z1 - 0.14))
	st.set_color(Color(0.15, 0.35, 0.75))
	MeshKit.box(st, Vector3(0.05, 0.03, 0.05), Vector3(-half * 0.72, fl + h * 0.89, z1 - 0.14))
	# the radiator across the front, behind the grille, and its top hose
	st.set_color(Color(0.13, 0.13, 0.14))
	MeshKit.box(st, Vector3(half * 1.8, h * 0.9, 0.05), Vector3(0, fl + h * 0.47, z0 + 0.05))
	st.set_color(Color(0.10, 0.10, 0.10))
	MeshKit.box(st, Vector3(0.06, 0.06, zc - deep * 0.5 - z0 - 0.06), Vector3(-half * 0.3, fl + h * 0.75,
		(z0 + 0.08 + zc - deep * 0.5) * 0.5))

## Where the back door ends, along z: over the back wheel, a little behind
## its centre. Behind that the side is the body's (the quarter panel), with
## its own window.
static func quarter_z(style: String) -> float:
	var st: String = "saloon" if style == "police" else style
	var d := dims(st)
	var back: float = float(d["len"]) * 0.5
	var tail_z: float = float(d["tail"]) - 0.05 if st == "saloon" or st == "taxi" else back - 0.10
	var cab_b: float = minf(float(d["rs0"]), tail_z - 0.02) - 0.04
	return minf(cab_b, float(d["wb"]) * 0.5 - 0.05 + 0.12)

## The panes that stay in the body of a car whose doors hang apart: the
## screen, the back window (unless the hatch carries it), and the quarter
## lights behind the back doors.
static func fixed_glazing(style: String) -> Array:
	if cab_over(style):
		# the screen; the side windows are in the doors
		return [_cab_glass(style)[0]]
	var d := dims("saloon" if style == "police" else style)
	var all: Array = glazing(style)
	var out: Array = [all[0]]
	if not bool(d["cargo"]) and not hatchback(style):
		out.append(all[1])
	var qz: float = quarter_z(style)
	var first_side: int = 1 if bool(d["cargo"]) else 2
	for si in 2:
		var q: Array = all[first_side + si * 2 + 1]
		var zb: float = minf(qz, (q[1] as Vector3).z)
		var zt: float = minf(qz, (q[2] as Vector3).z)
		if (q[1] as Vector3).z - zb > 0.06:
			out.append([Vector3((q[0] as Vector3).x, (q[0] as Vector3).y, zb), q[1], q[2],
				Vector3((q[3] as Vector3).x, (q[3] as Vector3).y, zt)])
	return out

## A parked car's panes: all of them, but for a hatch's back window, which is
## in the hatch (`lids`).
static func prop_glazing(style: String) -> Array:
	if cab_over(style):
		return _cab_glass(style)
	var all: Array = glazing(style)
	if hatchback(style):
		all = all.duplicate()
		all.remove_at(1)
	return all

## Where a car's doors are, in its own frame, the same for every car of a
## style: [{side, rear, z0, z1, hinge, boxes [[size, centre]...], strip, handle,
## pane (the window in it, as `glazing` has it)}]. The front door hangs on
## its front edge from the A pillar, the back one from the B pillar; between
## them, where the two meet, is `bz`.
static func door_geom(style: String) -> Array:
	if cab_over(style):
		return _cab_doors(style)
	if style == "police":
		style = "saloon"
	var d := dims(style)
	var L: float = d["len"]
	var hw: float = float(d["w"]) * 0.5
	var r: float = d["r"]
	var wb: float = d["wb"]
	var cl: float = d["clear"]
	var belt: float = d["belt"]
	var back: float = L * 0.5
	var wz: Array = [-wb * 0.5 - 0.05, wb * 0.5 - 0.05]
	var rs0: float = d["rs0"]
	var ws1: float = d["ws1"]
	var rs1: float = d["rs1"]
	var tail_z: float = float(d["tail"]) - 0.05 if style == "saloon" or style == "taxi" else back - 0.10
	var cab_f: float = float(d["ws0"]) + 0.04
	var cab_b: float = minf(rs0, tail_z - 0.02) - 0.04
	var lo: float = minf(cl + 0.30, belt - 0.25)
	var steps: Array = _cabin_floor(wz, r, cab_f, cab_b, lo, belt)
	var bz: float = lerpf(ws1, rs1, 0.42)
	var gb: float = hw - 0.05
	var panes: Array = glazing(style)
	var first_side: int = 1 if bool(d["cargo"]) else 2
	var out: Array = []
	for si in 2:
		var sx: float = -1.0 if si == 0 else 1.0
		for rear in [false, true]:
			var z0: float = cab_f if not rear else bz
			var z1: float = bz if not rear else minf(cab_b, quarter_z(style))
			if z1 - z0 < 0.2:
				continue
			var boxes: Array = []
			for sg in steps:
				var a: float = maxf(float(sg[0]), z0)
				var b: float = minf(float(sg[1]), z1)
				var y0: float = float(sg[2])
				if b - a < 0.005 or belt - y0 < 0.005:
					continue
				boxes.append([Vector3(0.06, belt - y0, b - a), Vector3(sx * (hw - 0.03), (belt + y0) * 0.5, (a + b) * 0.5)])
			var pi: int = first_side + si * 2 + (1 if rear else 0)
			var pane: Array = panes[pi] if pi < panes.size() else []
			if rear and pane.size() == 4:
				# only as far back as the door goes
				var zb: float = minf(z1, (pane[1] as Vector3).z)
				var zt: float = minf(z1, (pane[2] as Vector3).z)
				pane = [pane[0], Vector3((pane[1] as Vector3).x, (pane[1] as Vector3).y, zb),
					Vector3((pane[2] as Vector3).x, (pane[2] as Vector3).y, zt), pane[3]]
			out.append({"side": sx, "rear": rear, "z0": z0, "z1": z1,
				"hinge": Vector3(sx * hw, (lo + belt) * 0.5, z0),
				"boxes": boxes,
				"strip": [Vector3(0.03, 0.03, z1 - z0), Vector3(sx * (gb + 0.01), belt + 0.01, (z0 + z1) * 0.5)],
				"handle": [Vector3(0.03, 0.04, 0.16), Vector3(sx * (hw + 0.01), belt - 0.12,
					lerpf(z0, z1, 0.72))],
				"pane": pane})
	return out

## A door's own mesh, about its hinge.
static func door_mesh(style: String, paint: Color, g: Dictionary) -> ArrayMesh:
	var key := "door|%s|%s|%s|%s" % [style, paint.to_html(false), str(g["side"]), str(g["rear"])]
	if _cache.has(key):
		return _cache[key]
	var h: Vector3 = g["hinge"]
	var st := MeshKit.begin()
	st.set_color(paint)
	for b in (g["boxes"] as Array):
		MeshKit.box(st, b[0], (b[1] as Vector3) - h)
	st.set_color(TRIM)
	MeshKit.box(st, g["strip"][0], (g["strip"][1] as Vector3) - h)
	MeshKit.box(st, g["handle"][0], (g["handle"][1] as Vector3) - h)
	var m: ArrayMesh = MeshKit.finish(st, material())
	_cache[key] = m
	return m

## The lids of a car, as meshes about their hinges: [{kind, mesh, pivot,
## open}] each, the same for every car of one style and paint.
static func lids(style: String, paint: Color) -> Array:
	var key := "%s|%s" % [style, paint.to_html(false)]
	if _lid_cache.has(key):
		return _lid_cache[key]
	if cab_over(style):
		_lid_cache[key] = _lorry_lids(paint)
		if style == "tanker":
			(_lid_cache[key] as Array).pop_back()     # no box, no shutter
			for l in _lid_cache[key]:
				l["pivot"] = (l["pivot"] as Vector3) + cab_shift(style)
		return _lid_cache[key]
	var d := dims("saloon" if style == "police" else style)
	var hw: float = float(d["w"]) * 0.5
	var out: Array = []
	for g in lid_geom(style, d):
		var h: Vector2 = g["hinge"]
		var st := MeshKit.begin()
		st.set_color(paint)
		if g.has("box"):
			MeshKit.box(st, g["box"][0], g["box"][1])
		else:
			var poly: PackedVector2Array = _lid_poly(g, 0.0, LID_T)
			for i in poly.size():
				poly[i] = poly[i] - h
			_extrude(st, poly, hw, hw)
		var pane: Array = []
		if g.has("upper"):
			# the frame round the rear window: the sill under it, a rail up
			# each side, and the top rail under the roof's edge
			var up: Array = g["upper"]
			var gb: float = hw - 0.05
			var gr: float = hw - float(d["lean"])
			var t0: Vector2 = up[0]
			var t1: Vector2 = up[1]
			var t2: Vector2 = up[2]
			MeshKit.box(st, Vector3(gb * 2.0, 0.05, absf(t0.x - t1.x) + 0.05),
				Vector3(0, t1.y - 0.01 - h.y, (t0.x + t1.x) * 0.5 - h.x))
			MeshKit.box(st, Vector3(gr * 2.0 + 0.02, 0.05, 0.07), Vector3(0, t2.y - 0.03 - h.y, t2.x - h.x + 0.02))
			for sx in [-1.0, 1.0]:
				var a := Vector3(sx * gb, t1.y, t1.x) - Vector3(0, h.y, h.x)
				var b := Vector3(sx * gr, t2.y, t2.x) - Vector3(0, h.y, h.x)
				var inw := Vector3(-sx * 0.07, 0, 0)
				var n := Vector3(sx, 0, 0)
				MeshKit.quad_n(st, a, b, b + inw, a + inw, (b - a).cross(Vector3.RIGHT).normalized() * -1.0)
				MeshKit.quad_n(st, a, b, b + Vector3(0, 0, 0.04), a + Vector3(0, 0, 0.04), n)
			# and the glass in it, the rear window `glazing` has
			var q: Array = glazing(style)[1]
			for v in q:
				pane.append((v as Vector3) - Vector3(0, h.y, h.x))
		out.append({"kind": g["kind"], "mesh": MeshKit.finish(st, material()),
			"pivot": Vector3(0, h.y, h.x), "open": g["open"], "pane": pane})
	_lid_cache[key] = out
	return out

# ------------------------------------------------------------------ lorry
## A box lorry: a cab over the front wheels, a box body behind it, six wheels.
##
## Built as the cars are, not as a block: the cab is hollow -- a dashboard, a
## wheel and two seats behind the glass, a door each side on its hinges
## (`door_geom`) -- and the engine sits under the cab's floor behind a hatch
## in the front of it, hinged along its top (the "bonnet" of `lids`). The box
## is hollow too, floored and lined, with a shutter across its back (the
## "boot"): open, there is room in it to climb up into and stand. Every panel
## of the shell is cut small (`_slab`), so a knock crumples it (`CarDamage`)
## rather than moving a corner of a box.
##
## `wheels` false leaves its wheels off, `doors` false its doors, and
## `loose` its bumpers and mirrors: a lorry that is driven has its own
## (`TankModel._build_lorry`, `CarPanels`, `CarParts`).
const LORRY_L := 7.6
const LORRY_HW := 1.22
const LORRY_BELT := 1.90
const LORRY_ROOF := 2.92
## The back of the cab, and the front of the box just behind it.
const LORRY_CAB_B := -1.90
const LORRY_BOX_F := -1.80
## The box: its floor and its roof.
const LORRY_BED := 1.0
const LORRY_TOP := 3.5
## The door's bottom edge: over the front wheel, which sits under the cab.
const LORRY_SILL := 1.05
## The front wheel's centre, and the two at the back.
const LORRY_AXLES := [-2.85, 1.85, 2.85]
## The hatch over the engine, in the front of the cab: its half width, and
## its bottom and top (the hinge).
const LORRY_HATCH := Vector3(0.80, 0.66, 1.42)
## The firms' colours a box is painted in, chosen by the cab's paint so the
## same lorry is the same colours on every machine and once it is driven off.
const LORRY_BOXES := [Color(0.86, 0.86, 0.84), Color(0.80, 0.78, 0.70), Color(0.30, 0.42, 0.62),
	Color(0.62, 0.20, 0.14)]
const LORRY_LINING := Color(0.60, 0.50, 0.36)

## The tank of a fuel tanker, where the box would be: its middle, its half
## width and half height, and where along the lorry it starts and ends.
## (An eight-wheel rigid: ten metres of it on four axles, the front two
## steering and the back two on twin tyres, with twenty thousand litres.)
const TANK_AT := Vector3(0.0, 2.02, 0.92)
const TANK_R := Vector2(1.20, 0.84)
const TANK_Z := Vector2(-3.02, 4.86)
const TANKER_L := 10.2
## The box lorry's cab is drawn about a lorry's middle; the tanker's middle is
## this much further back from it.
const TANKER_SHIFT := -(TANKER_L - LORRY_L) * 0.5
const TANKER_AXLES := [-4.15, -2.45, 2.75, 4.05]
const TANK_PAINT := Color(0.80, 0.81, 0.82)

## Built as `lorry` is: the box lorry, and the tanker on the same chassis.
static func cab_over(style: String) -> bool:
	return style == "lorry" or style == "tanker"

static func cab_shift(style: String) -> Vector3:
	return Vector3(0.0, 0.0, TANKER_SHIFT) if style == "tanker" else Vector3.ZERO

static func _cab_glass(style: String) -> Array:
	var o: Vector3 = cab_shift(style)
	return lorry_glazing().map(func(q: Array) -> Array: return q.map(func(v: Vector3) -> Vector3: return v + o))

static func _cab_doors(style: String) -> Array:
	var o: Vector3 = cab_shift(style)
	var out: Array = _lorry_doors()
	for g in out:
		g["z0"] = float(g["z0"]) + o.z
		g["z1"] = float(g["z1"]) + o.z
		g["hinge"] = (g["hinge"] as Vector3) + o
		for bx in (g["boxes"] as Array) + [g["strip"], g["handle"]]:
			bx[1] = (bx[1] as Vector3) + o
		g["pane"] = (g["pane"] as Array).map(func(v: Vector3) -> Vector3: return v + o)
	return out

static func lorry_box(paint: Color) -> Color:
	return LORRY_BOXES[absi(hash(paint.to_html(false))) % LORRY_BOXES.size()]

## A box `size` across at `at`, every face of it cut into squares no wider
## than `step`: what a dent can bend (`CarDamage`).
static func _slab(st: SurfaceTool, size: Vector3, at: Vector3, step := 0.3) -> void:
	var h: Vector3 = size * 0.5
	for ax in 3:
		var ua: int = (ax + 1) % 3
		var va: int = (ax + 2) % 3
		var nu: int = maxi(1, ceili(size[ua] / step))
		var nv: int = maxi(1, ceili(size[va] / step))
		for sgn in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sgn
			for i in nu:
				for j in nv:
					var q: Array = []
					for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var v: Vector3 = at
						v[ax] += h[ax] * sgn
						v[ua] += -h[ua] + size[ua] * float(c[0]) / float(nu)
						v[va] += -h[va] + size[va] * float(c[1]) / float(nv)
						q.append(v)
					MeshKit.quad_n(st, q[0], q[1], q[2], q[3], n)

static func lorry(paint: Color, box: Color, faction := "", wheels := true, doors := true,
		loose := false, tanker := false) -> ArrayMesh:
	var key := ("tanker" if tanker else "lorry") + "|%s|%s|%s%s%s%s" % [paint.to_html(false), box.to_html(false), faction,
		"" if wheels else "|bare", "" if doors else "|nodoor", "|loose" if loose else ""]
	if _cache.has(key):
		return _cache[key]
	var d := dims("tanker" if tanker else "lorry")
	var st := MeshKit.begin()
	var inn := MeshKit.begin()
	var L := LORRY_L
	var hw := LORRY_HW
	var r: float = d["r"]
	var front: float = -L * 0.5
	var back: float = L * 0.5
	if tanker:
		back = TANKER_L * 0.5 - TANKER_SHIFT
	var cab_b := LORRY_CAB_B
	var belt := LORRY_BELT
	var roof := LORRY_ROOF
	var t := 0.05
	var hx: float = LORRY_HATCH.x
	var h_lo: float = LORRY_HATCH.y
	var h_hi: float = LORRY_HATCH.z
	# ---- the chassis: two rails the length of it, and the cross members
	st.set_color(TRIM)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.16, 0.26, L - 0.5), Vector3(sx * 0.45, 0.78, 0.15))
	for zc in [-3.3, -1.85, 0.0, 1.4, 3.3]:
		MeshKit.box(st, Vector3(0.9, 0.14, 0.10), Vector3(0, 0.78, float(zc)))
	# ---- the cab's shell ----
	st.set_color(paint)
	# the front: either side of the engine hatch, and over it up to the screen
	for sx in [-1.0, 1.0]:
		var w0: float = hw - hx
		_slab(st, Vector3(w0, belt - 0.62, t), Vector3(sx * (hx + w0 * 0.5), (belt + 0.62) * 0.5, front + t * 0.5))
	_slab(st, Vector3(hx * 2.0, belt - h_hi, t), Vector3(0, (belt + h_hi) * 0.5, front + t * 0.5))
	_slab(st, Vector3(hx * 2.0, h_lo - 0.62, t), Vector3(0, (h_lo + 0.62) * 0.5, front + t * 0.5))
	# the pillars up the sides of the screen, the rail over it, the roof
	var ws0: float = float(d["ws0"]) - (TANKER_SHIFT if tanker else 0.0)
	var ws1: float = float(d["ws1"]) - (TANKER_SHIFT if tanker else 0.0)
	for sx in [-1.0, 1.0]:
		var pa := Vector3(sx * (hw - 0.05), belt, ws0 + 0.02)
		var pb := Vector3(sx * (hw - 0.05), roof - 0.04, ws1 + 0.02)
		MeshKit.box(st, Vector3(0.10, pa.distance_to(pb), 0.10), (pa + pb) * 0.5)
	_slab(st, Vector3(hw * 2.0, 0.08, 0.10), Vector3(0, roof - 0.06, ws1 + 0.03))
	_slab(st, Vector3(hw * 2.0, t, cab_b - ws1), Vector3(0, roof - t * 0.5, (ws1 + cab_b) * 0.5))
	# the back of the cab
	_slab(st, Vector3(hw * 2.0, roof - 0.62, t), Vector3(0, (roof + 0.62) * 0.5, cab_b - t * 0.5))
	# the sides round the doors: the corner ahead of the door, the post
	# behind it, and under it, either side of the front wheel's arch
	var dz0: float = front + 0.22
	var dz1: float = cab_b - 0.12
	var arch: float = r + 0.08
	var wf: float = LORRY_AXLES[0]
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hw - t * 0.5)
		_slab(st, Vector3(t, roof - LORRY_SILL, dz0 - front), Vector3(x, (roof + LORRY_SILL) * 0.5, (front + dz0) * 0.5))
		_slab(st, Vector3(t, roof - LORRY_SILL, cab_b - dz1), Vector3(x, (roof + LORRY_SILL) * 0.5, (dz1 + cab_b) * 0.5))
		_slab(st, Vector3(t, LORRY_SILL - 0.62, wf - arch - front), Vector3(x, (LORRY_SILL + 0.62) * 0.5,
			(front + wf - arch) * 0.5))
		_slab(st, Vector3(t, LORRY_SILL - 0.62, cab_b - wf - arch), Vector3(x, (LORRY_SILL + 0.62) * 0.5,
			(wf + arch + cab_b) * 0.5))
		# the doors themselves, shut, on a lorry that stands in the street
		if doors:
			for g in _lorry_doors():
				if float(g["side"]) != sx:
					continue
				for bx in (g["boxes"] as Array):
					_slab(st, bx[0], bx[1], 0.3)
				st.set_color(TRIM)
				MeshKit.box(st, g["strip"][0], g["strip"][1])
				MeshKit.box(st, g["handle"][0], g["handle"][1])
				st.set_color(paint)
	# ---- under the cab: the engine, and the bay it sits in ----
	var bay := {"z0": front + 0.14, "z1": cab_b - 0.16, "floor": 0.66, "top": 1.20, "half": 0.80}
	_engine(st, bay)
	inn.set_color(Color(0.08, 0.08, 0.09))
	for sx in [-1.0, 1.0]:
		MeshKit.box(inn, Vector3(0.03, 1.24 - 0.62, cab_b - front - 0.2), Vector3(sx * 0.88, 0.93,
			(front + cab_b) * 0.5))
	# the arch over the front wheel, and the steps up behind it
	st.set_color(TRIM)
	for sx in [-1.0, 1.0]:
		for k in 7:
			var a0: float = PI * float(k) / 7.0
			var a1: float = PI * float(k + 1) / 7.0
			var p0 := Vector3(sx * (hw - 0.12), r + arch * sin(a0), wf + arch * cos(a0))
			var p1 := Vector3(sx * (hw - 0.12), r + arch * sin(a1), wf + arch * cos(a1))
			MeshKit.box(st, Vector3(0.26, 0.04, p0.distance_to(p1) + 0.02), (p0 + p1) * 0.5)
		for y in [0.48, 0.80]:
			MeshKit.box(st, Vector3(0.30, 0.04, 0.36), Vector3(sx * (hw - 0.14), float(y), wf + arch + 0.24))
	# ---- inside the cab ----
	var fl := 1.28
	inn.set_color(Color(0.09, 0.09, 0.09))
	MeshKit.box(inn, Vector3(hw * 2.0 - 0.1, 0.04, cab_b - front - 0.2), Vector3(0, fl - 0.02, (front + cab_b) * 0.5 + 0.05))
	# the dashboard, the length of the screen
	inn.set_color(Color(0.06, 0.06, 0.07))
	MeshKit.box(inn, Vector3(hw * 2.0 - 0.14, belt + 0.06 - (fl + 0.3), 0.40), Vector3(0, (belt + 0.06 + fl + 0.3) * 0.5,
		front + 0.30))
	var trims: Array = [Color(0.13, 0.13, 0.14), Color(0.42, 0.37, 0.30), Color(0.24, 0.17, 0.12)]
	var seat_c: Color = trims[absi(hash(paint.to_html(false) + "lorry")) % trims.size()]
	var zf: float = cab_b - 0.62
	var sxw := 0.55
	_seat(inn, Vector3(-sxw, fl, zf), 0.56, belt, roof, seat_c, true)
	_seat(inn, Vector3(sxw, fl, zf), 0.56, belt, roof, seat_c, true)
	_seat(inn, Vector3(0, fl, zf + 0.05), 0.40, belt, roof, seat_c, true)
	var drv: float = 1.0 if faction == "uk" else -1.0
	# the wheel: big, and lying flatter than a car's
	var wc := Vector3(drv * sxw, belt + 0.10, front + 0.72)
	var wn := Vector3(0, 0.75, 0.66).normalized()
	var sh: Vector3 = cab_shift("tanker" if tanker else "lorry")
	steering["%s|%s" % ["tanker" if tanker else "lorry", faction]] = [wc + sh, wn, zf + sh.z,
		Vector3(0, fl + 0.24, zf - 0.22) + sh]
	inn.set_color(Color(0.05, 0.05, 0.05))
	if not loose:
		_ring(inn, wc, 0.22, wn)
	inn.set_color(Color(0.55, 0.53, 0.50))
	MeshKit.box(inn, Vector3(hw * 2.0 - 0.12, 0.02, cab_b - ws1 - 0.1), Vector3(0, roof - t - 0.01, (ws1 + cab_b) * 0.5))
	# ---- the box, or the tank ----
	if tanker:
		_fuel_tank(st)
	else:
		_lorry_body(st, inn, box)
	# the under-run bar, the mudguards over the back wheels
	st.set_color(TRIM)
	MeshKit.box(st, Vector3(hw * 2.0 - 0.2, 0.10, 0.08), Vector3(0, 0.55, back - 0.05))
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.62 if tanker else 0.36, 0.03, 2.45 if tanker else 2.2), Vector3(sx * (hw - (0.34 if tanker else 0.22)),
			r * 2.0 + 0.08, back - 1.7 if tanker else 2.35))
	# ---- lamps, plates, the hatch's surround ----
	st.set_color(HEAD)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.30, 0.16, 0.05), Vector3(sx * (hw - 0.26), float(d["lamp_y"]), front - 0.01))
	st.set_color(TAIL)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.24, 0.12, 0.05), Vector3(sx * (hw - 0.18), 0.66, back + 0.0))
	st.set_color(Color(0.92, 0.78, 0.10) if faction == "uk" else PLATE)
	MeshKit.box(st, Vector3(0.52, 0.11, 0.02), Vector3(0, 0.44, back - 0.01))
	if not loose:
		for part in loose_parts("tanker" if tanker else "lorry", faction):
			_part_into(st, part, d, paint, faction, -sh)
	# ---- the wheels: one axle under the cab, two under the box ----
	if wheels:
		for zc in (TANKER_AXLES if tanker else LORRY_AXLES):
			for sx in [-1.0, 1.0]:
				var at := Vector3(sx * (hw - 0.22), r, float(zc) - sh.z)
				_wheel(st, at, r, 0.34 if not tanker else 0.30, sx)
				if tanker and float(zc) > 0.0:
					_wheel(st, at - Vector3(sx * 0.34, 0.0, 0.0), r, 0.30, sx)
	_cache[key] = _whole(st, inn, paint, sh)
	return _cache[key]

## The box on the back of a box lorry: its walls, roof and floor (`st`), and
## its ply lining (`inn`).
static func _lorry_body(st: SurfaceTool, inn: SurfaceTool, box: Color) -> void:
	var hw := LORRY_HW
	var back: float = LORRY_L * 0.5
	var t := 0.05
	var bz0 := LORRY_BOX_F
	var bed := LORRY_BED
	var top := LORRY_TOP
	var blen: float = back - bz0
	var bmid: float = (bz0 + back) * 0.5
	st.set_color(TRIM)
	MeshKit.box(st, Vector3(hw * 2.0 + 0.04, 0.10, blen), Vector3(0, bed - 0.05, bmid))
	st.set_color(box)
	for sx in [-1.0, 1.0]:
		_slab(st, Vector3(t, top - bed, blen - 0.06), Vector3(sx * (hw - t * 0.5 + 0.02), (top + bed) * 0.5, bmid - 0.03), 0.7)
	_slab(st, Vector3(hw * 2.0 + 0.04, top - bed, t), Vector3(0, (top + bed) * 0.5, bz0 + t * 0.5), 0.7)
	_slab(st, Vector3(hw * 2.0 + 0.04, t, blen - 0.06), Vector3(0, top - t * 0.5, bmid - 0.03), 0.7)
	# its lining, ply, and the floor boards
	inn.set_color(LORRY_LINING)
	var li: float = hw - t - 0.01
	for sx in [-1.0, 1.0]:
		MeshKit.quad_n(inn, Vector3(sx * li, bed, bz0 + t), Vector3(sx * li, bed, back - 0.07),
			Vector3(sx * li, top - t, back - 0.07), Vector3(sx * li, top - t, bz0 + t), Vector3(-sx, 0, 0))
	MeshKit.quad_n(inn, Vector3(-li, bed, bz0 + t + 0.01), Vector3(li, bed, bz0 + t + 0.01),
		Vector3(li, top - t, bz0 + t + 0.01), Vector3(-li, top - t, bz0 + t + 0.01), Vector3.BACK)
	MeshKit.quad_n(inn, Vector3(-li, top - t - 0.01, bz0 + t), Vector3(li, top - t - 0.01, bz0 + t),
		Vector3(li, top - t - 0.01, back - 0.07), Vector3(-li, top - t - 0.01, back - 0.07), Vector3.DOWN)
	inn.set_color(LORRY_LINING.darkened(0.25))
	MeshKit.quad_n(inn, Vector3(-li, bed + 0.005, bz0 + t), Vector3(li, bed + 0.005, bz0 + t),
		Vector3(li, bed + 0.005, back - 0.07), Vector3(-li, bed + 0.005, back - 0.07), Vector3.UP)
	# the frame round its back, which the shutter closes in
	st.set_color(TRIM)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.08, top - bed, 0.08), Vector3(sx * (hw - 0.02), (top + bed) * 0.5, back - 0.04))
	MeshKit.box(st, Vector3(hw * 2.0, 0.10, 0.08), Vector3(0, top - 0.05, back - 0.04))

## The tank on the back of a tanker: an oval drum along the chassis with
## dished ends, bands round it, the walkway and its hatches along the top, the
## valves at the back and the flammable-load plates.
static func _fuel_tank(st: SurfaceTool) -> void:
	var seg := 22
	# drawn in the box lorry's frame, as the cab is, and moved with it
	var z0: float = TANK_Z.x - TANKER_SHIFT
	var z1: float = TANK_Z.y - TANKER_SHIFT
	var zm: float = TANK_AT.z - TANKER_SHIFT
	var back: float = TANKER_L * 0.5 - TANKER_SHIFT
	# the chassis carried on back under it
	st.set_color(TRIM)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.16, 0.26, back - 3.4), Vector3(sx * 0.45, 0.78, (back + 3.2) * 0.5))
		# side guards between the axles, and a locker each side
		MeshKit.box(st, Vector3(0.05, 0.12, 3.3), Vector3(sx * (LORRY_HW - 0.06), 0.62, 1.45))
		MeshKit.box(st, Vector3(0.05, 0.12, 3.3), Vector3(sx * (LORRY_HW - 0.06), 0.92, 1.45))
		MeshKit.box(st, Vector3(0.45, 0.50, 0.90), Vector3(sx * (LORRY_HW - 0.34), 0.80, 0.55))
		# the guard over the second steering axle
		MeshKit.box(st, Vector3(0.36, 0.03, 1.15), Vector3(sx * (LORRY_HW - 0.20), 1.06, TANKER_AXLES[1] - TANKER_SHIFT))
	var long: float = z1 - z0
	# along it: how far in from each end, and how much of its full girth there
	var prof: Array = [[0.0, 0.0], [0.03, 0.45], [0.10, 0.78], [0.22, 0.95], [0.36, 1.0]]
	var rows: Array = []
	for p in prof:
		rows.append([z0 + float(p[0]), float(p[1])])
	for k in range(1, 9):
		rows.append([lerpf(z0 + 0.36, z1 - 0.36, float(k) / 9.0), 1.0])
	for k in range(prof.size() - 1, -1, -1):
		rows.append([z1 - float(prof[k][0]), float(prof[k][1])])
	st.set_color(TANK_PAINT)
	for i in rows.size() - 1:
		for a in seg:
			var q: Array = []
			var nrm := Vector3.ZERO
			for c in [[i, a], [i + 1, a], [i + 1, a + 1], [i, a + 1]]:
				var ang: float = TAU * float(c[1]) / float(seg)
				var g: float = rows[c[0]][1]
				q.append(Vector3(cos(ang) * TANK_R.x * g, TANK_AT.y + sin(ang) * TANK_R.y * g, float(rows[c[0]][0])))
			var am: float = TAU * (float(a) + 0.5) / float(seg)
			nrm = Vector3(cos(am) / TANK_R.x, sin(am) / TANK_R.y, 0.0).normalized()
			var dz: float = float(rows[i + 1][0]) - float(rows[i][0])
			var dg: float = (float(rows[i + 1][1]) - float(rows[i][1])) * TANK_R.x
			nrm = (nrm * dz + Vector3(0, 0, -1) * dg).normalized()
			MeshKit.quad_n(st, q[0], q[1], q[2], q[3], nrm)
	# the bands round it, and the red stripe along each side
	st.set_color(Color(0.50, 0.51, 0.53))
	for f in [0.08, 0.25, 0.42, 0.58, 0.75, 0.92]:
		var z: float = z0 + long * float(f)
		for a in seg:
			var a0: float = TAU * float(a) / float(seg)
			var a1: float = TAU * float(a + 1) / float(seg)
			var k := 1.012
			var p0 := Vector3(cos(a0) * TANK_R.x * k, TANK_AT.y + sin(a0) * TANK_R.y * k, z)
			var p1 := Vector3(cos(a1) * TANK_R.x * k, TANK_AT.y + sin(a1) * TANK_R.y * k, z)
			var w := Vector3(0, 0, 0.035)
			MeshKit.quad_n(st, p0 - w, p0 + w, p1 + w, p1 - w, ((p0 + p1) * 0.5 - Vector3(0, TANK_AT.y, z)).normalized())
	st.set_color(Color(0.72, 0.10, 0.08))
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.03, 0.20, long - 0.9), Vector3(sx * (TANK_R.x + 0.005), TANK_AT.y, zm))
	# the walkway along the top, its hatches, and the cradles under it
	st.set_color(TRIM)
	var top: float = TANK_AT.y + TANK_R.y
	MeshKit.box(st, Vector3(0.56, 0.04, long - 0.9), Vector3(0, top + 0.02, zm))
	for f in [0.14, 0.32, 0.5, 0.68, 0.86]:
		MeshKit.box(st, Vector3(0.42, 0.11, 0.42), Vector3(0, top + 0.07, z0 + long * float(f)))
	for f in [0.06, 0.28, 0.50, 0.72, 0.94]:
		MeshKit.box(st, Vector3(1.5, 0.44, 0.12), Vector3(0, 1.10, z0 + long * float(f)))
	# a ladder up the back, and the valves in their box under it
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.04, 1.7, 0.04), Vector3(0.55 + sx * 0.18, TANK_AT.y - 0.05, z1 + 0.04))
	for k in 6:
		MeshKit.box(st, Vector3(0.36, 0.03, 0.03), Vector3(0.55, 1.25 + float(k) * 0.27, z1 + 0.04))
	MeshKit.box(st, Vector3(1.0, 0.34, 0.24), Vector3(-0.35, 0.92, back - 0.16))
	st.set_color(Color(0.62, 0.52, 0.24))
	for x in [-0.65, -0.35, -0.05]:
		MeshKit.box(st, Vector3(0.12, 0.12, 0.08), Vector3(float(x), 0.92, back - 0.01))
	# what is in it: the orange plate, and the red diamond
	st.set_color(Color(0.95, 0.45, 0.05))
	MeshKit.box(st, Vector3(0.42, 0.30, 0.02), Vector3(-0.45, TANK_AT.y - 0.15, z1 + 0.03))
	for sx in [-1.0, 1.0]:
		st.set_color(Color(0.80, 0.08, 0.06))
		var c := Vector3(sx * (TANK_R.x + 0.03), TANK_AT.y, zm)
		MeshKit.quad_n(st, c + Vector3(0, 0.28, 0), c + Vector3(0, 0, 0.28), c - Vector3(0, 0.28, 0), c - Vector3(0, 0, 0.28), Vector3(sx, 0, 0))

## The lorry's doors, as `door_geom` has a car's: one a side, the length of
## the cab, hung on its front edge, its window in it.
static func _lorry_doors() -> Array:
	var hw := LORRY_HW
	var belt := LORRY_BELT
	var roof := LORRY_ROOF
	var z0: float = -LORRY_L * 0.5 + 0.22
	var z1: float = LORRY_CAB_B - 0.12
	var mid: float = (z0 + z1) * 0.5
	var out: Array = []
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hw - 0.03)
		var top: float = roof - 0.04
		out.append({"side": sx, "rear": false, "z0": z0, "z1": z1,
			"hinge": Vector3(sx * hw, (LORRY_SILL + belt) * 0.5, z0),
			"boxes": [[Vector3(0.06, belt - LORRY_SILL, z1 - z0), Vector3(x, (belt + LORRY_SILL) * 0.5, mid)],
				[Vector3(0.06, top - belt, 0.08), Vector3(x, (top + belt) * 0.5, z0 + 0.04)],
				[Vector3(0.06, top - belt, 0.08), Vector3(x, (top + belt) * 0.5, z1 - 0.04)],
				[Vector3(0.06, 0.08, z1 - z0), Vector3(x, top - 0.04, mid)]],
			"strip": [Vector3(0.03, 0.03, z1 - z0), Vector3(sx * (hw + 0.005), belt + 0.01, mid)],
			"handle": [Vector3(0.03, 0.04, 0.16), Vector3(sx * (hw + 0.01), belt - 0.14, lerpf(z0, z1, 0.78))],
			"pane": lorry_glazing()[1 if sx < 0.0 else 2]})
	return out

## The hatch over the engine ("bonnet": hinged along its top, it lifts out
## from the front) and the shutter across the back of the box ("boot":
## hinged along the top of the opening, it swings up and out), as `lids`.
static func _lorry_lids(paint: Color) -> Array:
	var front: float = -LORRY_L * 0.5
	var back: float = LORRY_L * 0.5
	var out: Array = []
	var hx: float = LORRY_HATCH.x
	var hh: float = LORRY_HATCH.z - LORRY_HATCH.y
	var st := MeshKit.begin()
	st.set_color(paint)
	_slab(st, Vector3(hx * 2.0 - 0.02, hh - 0.01, 0.04), Vector3(0, -hh * 0.5, -0.02), 0.3)
	st.set_color(TRIM)
	for k in 5:
		MeshKit.box(st, Vector3(hx * 1.7, 0.05, 0.02), Vector3(0, -0.12 - float(k) * 0.12, -0.045))
	out.append({"kind": "bonnet", "mesh": MeshKit.finish(st, material()),
		"pivot": Vector3(0, LORRY_HATCH.z, front), "open": 1.25, "pane": []})
	var bc: Color = lorry_box(paint)
	var hgt: float = LORRY_TOP - 0.10 - LORRY_BED
	var slats := 8
	var sh: float = hgt / float(slats)
	var ss := MeshKit.begin()
	for k in slats:
		ss.set_color(bc if k % 2 == 0 else bc.darkened(0.06))
		_slab(ss, Vector3(LORRY_HW * 2.0 - 0.16, sh - 0.01, 0.035), Vector3(0, -sh * (float(k) + 0.5), 0.0), 0.4)
	ss.set_color(TRIM)
	MeshKit.box(ss, Vector3(0.30, 0.05, 0.05), Vector3(0, -hgt + 0.10, 0.04))
	out.append({"kind": "boot", "mesh": MeshKit.finish(ss, material()),
		"pivot": Vector3(0, LORRY_TOP - 0.10, back - 0.04), "open": -1.45, "pane": []})
	return out

## A lorry's panes: its screen and the cab's two side windows (in the doors).
static func lorry_glazing() -> Array:
	var hw := LORRY_HW
	var d := dims("lorry")
	var gb: float = hw - 0.10
	var ws0: float = d["ws0"]
	var ws1: float = d["ws1"]
	var z0: float = -LORRY_L * 0.5 + 0.22 + 0.08
	var z1: float = LORRY_CAB_B - 0.12 - 0.08
	var lo: float = LORRY_BELT + 0.03
	var hi: float = LORRY_ROOF - 0.12
	var out: Array = [[Vector3(-gb, LORRY_BELT, ws0 + 0.04), Vector3(gb, LORRY_BELT, ws0 + 0.04),
		Vector3(gb, LORRY_ROOF - 0.10, ws1 + 0.04), Vector3(-gb, LORRY_ROOF - 0.10, ws1 + 0.04)]]
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hw - 0.03)
		out.append([Vector3(x, lo, z0), Vector3(x, lo, z1), Vector3(x, hi, z1), Vector3(x, hi, z0)])
	return out

## What a lorry standing in the street is to rounds, sight and men: [size,
## where its foot is (its own frame), what it is] each -- "" solid, "open" the
## cab over the doors (glass, `Obstacles.set_open`), "gate" the shutter, which
## lifts out of the way when it is opened (`CarLids.gate`). The cab below
## its windows; the box as a floor, two walls, a front and a roof, so a man
## can climb up into it and stand inside.
static func lorry_solids() -> Array:
	var w: float = LORRY_HW * 2.0
	var cab_z: float = (-LORRY_L * 0.5 + LORRY_CAB_B) * 0.5
	var cab_l: float = LORRY_CAB_B + LORRY_L * 0.5
	var blen: float = LORRY_L * 0.5 - LORRY_BOX_F
	var bmid: float = (LORRY_BOX_F + LORRY_L * 0.5) * 0.5
	var wall_h: float = LORRY_TOP - LORRY_BED
	return [[Vector3(w, LORRY_BELT, cab_l), Vector3(0, 0, cab_z), ""],
		[Vector3(w - 0.14, LORRY_ROOF - LORRY_BELT, cab_l), Vector3(0, LORRY_BELT, cab_z), "open"],
		[Vector3(w, LORRY_BED, blen), Vector3(0, 0, bmid), ""],
		[Vector3(0.06, wall_h, blen), Vector3(-LORRY_HW + 0.03, LORRY_BED, bmid), ""],
		[Vector3(0.06, wall_h, blen), Vector3(LORRY_HW - 0.03, LORRY_BED, bmid), ""],
		[Vector3(w, wall_h, 0.06), Vector3(0, LORRY_BED, LORRY_BOX_F + 0.03), ""],
		[Vector3(w, 0.06, blen), Vector3(0, LORRY_TOP - 0.06, bmid), ""],
		[Vector3(w - 0.16, wall_h - 0.1, 0.06), Vector3(0, LORRY_BED, LORRY_L * 0.5 - 0.04), "gate"]]

## A tanker's, the same way: the cab, and the tank down to its chassis.
static func tanker_solids() -> Array:
	var cab: Array = lorry_solids().slice(0, 2)
	for c in cab:
		c[1] = (c[1] as Vector3) + cab_shift("tanker")
	var long: float = TANK_Z.y - TANK_Z.x
	var mid: float = (TANK_Z.x + TANK_Z.y) * 0.5
	cab.append([Vector3(LORRY_HW * 2.0 - 0.1, TANK_AT.y + TANK_R.y, long), Vector3(0, 0, mid), ""])
	return cab

## The places on a lorry things are meant to go, as markers under `parent`
## (its body, in its frame): "EngineSlot" where the engine sits under the
## cab, "CargoSlot" on the floor of the box. Each carries `slot` (its name)
## and `size` (the room there is) as meta, for whatever comes to put an
## engine in one or load the other.
static func lorry_slots(parent: Node3D, shift := Vector3.ZERO, tanker := false) -> void:
	var front: float = -LORRY_L * 0.5
	var spots: Array = [["EngineSlot", "engine", Vector3(0, 0.66, (front + LORRY_CAB_B) * 0.5),
			Vector3(1.6, 0.58, LORRY_CAB_B - front - 0.3)],
		["CargoSlot", "cargo", Vector3(0, LORRY_BED, (LORRY_BOX_F + LORRY_L * 0.5) * 0.5),
			Vector3(LORRY_HW * 2.0 - 0.14, LORRY_TOP - LORRY_BED - 0.12, LORRY_L * 0.5 - LORRY_BOX_F - 0.14)]]
	if tanker:
		spots.pop_back()               # nowhere to put a load but the tank
	for sp in spots:
		var mk := Marker3D.new()
		mk.name = String(sp[0])
		mk.position = (sp[2] as Vector3) + shift
		mk.set_meta("slot", String(sp[1]))
		mk.set_meta("size", sp[3])
		parent.add_child(mk)

## An army vehicle of `kind` (`VehicleSpec.KINDS`) as one mesh, standing on
## the ground at its origin: [mesh, its bounds, where its hull, its turret and
## its gun are in it].
static func army(kind: String) -> Array:
	var key := "army|" + kind
	if _cache.has(key):
		return _cache[key]
	var tk := Tank.new()
	tk.kind = kind
	tk._cls = String(VehicleSpec.KINDS[kind].get("class", "mbt"))
	tk._model.build()
	# no one is left sitting in it
	var skip := {}
	for c in tk.crew:
		skip[(c as Dictionary)["node"]] = true
	var groups := {}
	_gather(tk, Transform3D.IDENTITY, skip, groups)
	var raw := ArrayMesh.new()
	for g in groups.values():
		(g[0] as SurfaceTool).commit(raw)
		raw.surface_set_material(raw.get_surface_count() - 1, g[1])
	var box: AABB = raw.get_aabb()
	# stood on its wheels or its tracks: the bottom of it at the origin
	var shift := Transform3D(Basis.IDENTITY, Vector3(0, -box.position.y, 0))
	var out := ArrayMesh.new()
	for s in raw.get_surface_count():
		var t := SurfaceTool.new()
		t.append_from(raw, s, shift)
		t.commit(out)
		out.surface_set_material(s, raw.surface_get_material(s))
	var ring: Transform3D = shift * tk._turret.transform
	var res: Array = [out, out.get_aabb(), [shift, ring, ring * tk._mantlet.transform]]
	tk.free()
	_cache[key] = res
	return res

## Which army vehicles a town of `faction` has standing in it: its own
## side's light vehicles and carriers.
static func army_kinds(faction: String) -> Array:
	var out: Array = []
	for k in VehicleSpec.KINDS:
		var kd: Dictionary = VehicleSpec.KINDS[k]
		var cls: String = String(kd.get("class", ""))
		if not (cls == "lav" or cls == "ifv") or String(kd.get("faction", "")) != faction:
			continue
		if String((kd.get("chassis", {}) as Dictionary).get("mount", "")) == "quad":
			continue
		out.append(k)
	return out

static func _gather(n: Node, xf: Transform3D, skip: Dictionary, groups: Dictionary) -> void:
	for c in n.get_children():
		if skip.has(c) or not (c is Node3D):
			continue
		var cx: Transform3D = xf * (c as Node3D).transform
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh != null and mi.visible:
			var src: ArrayMesh = mi.mesh as ArrayMesh
			if src == null:
				# a cylinder or a sphere, made as triangles all the same
				src = ArrayMesh.new()
				for s in mi.mesh.get_surface_count():
					src.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(s))
					src.surface_set_material(s, mi.mesh.surface_get_material(s))
			for s in src.get_surface_count():
				if src.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
					continue
				var m: Material = mi.get_surface_override_material(s)
				if m == null:
					m = mi.material_override
				if m == null:
					m = src.surface_get_material(s)
				var fmt: int = src.surface_get_format(s) & (Mesh.ARRAY_FORMAT_NORMAL
					| Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TANGENT
					| Mesh.ARRAY_FORMAT_INDEX)
				var gk := "%d|%d" % [m.get_instance_id() if m != null else 0, fmt]
				if not groups.has(gk):
					groups[gk] = [SurfaceTool.new(), m]
				((groups[gk] as Array)[0] as SurfaceTool).append_from(src, s, cx)
		_gather(c, cx, skip, groups)

## An outline in (z, y), given its width across x: `w0` either side at `y0`
## and `w1` at `y1`, and in between as the height goes.
static func _extrude(st: SurfaceTool, poly: PackedVector2Array, w0: float, w1: float,
		y0 := 0.0, y1 := 1.0) -> void:
	var thick := PackedFloat32Array()
	for q in poly:
		var t: float = clampf((q.y - y0) / maxf(y1 - y0, 0.001), 0.0, 1.0) if w0 != w1 else 0.0
		thick.append(lerpf(w0, w1, t))
	MeshKit.prism(st, poly, Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0), thick)

## A driven car's wheel about its own middle, `twin` with another inside it: one
## of each size and side there is. Two thousand triangles a car, and every car
## there was had its own.
static func wheel_mesh(r: float, w: float, side: float, twin := false) -> ArrayMesh:
	var key := "wheel|%.3f|%.3f|%d|%s" % [r, w, int(side), twin]
	if not _cache.has(key):
		var st := MeshKit.begin()
		_wheel(st, Vector3.ZERO, r, w, side)
		if twin:
			_wheel(st, Vector3(-side * 0.34, 0.0, 0.0), r, 0.30, side)
		_cache[key] = MeshKit.finish(st, material())
	return _cache[key]

## A wheel on the axle across x, its face to the side `side` faces: a tyre
## with its shoulders and sidewalls, the rim's lip and its barrel, five
## spokes from the hub, the brake disc and its caliper behind them, the
## centre cap and the nuts.
static func _wheel(st: SurfaceTool, c: Vector3, r: float, w: float, side: float) -> void:
	var seg := 16
	var hx: float = w * 0.5
	var rim: float = r * 0.68
	# the tyre, in (across, out from the axle) from the inner rim round the
	# tread to the outer: inside the wheel on the left
	_lathe(st, c, side, seg, TYRE, [Vector2(-hx * 0.80, rim), Vector2(-hx, r * 0.80), Vector2(-hx * 0.90, r * 0.95),
		Vector2(-hx * 0.70, r), Vector2(hx * 0.70, r), Vector2(hx * 0.90, r * 0.95), Vector2(hx, r * 0.80),
		Vector2(hx * 0.84, rim)])
	# the rim: its lip, and the barrel going in behind the spokes
	_lathe(st, c, side, seg, HUB, [Vector2(hx * 0.84, rim), Vector2(hx * 0.88, rim * 0.95),
		Vector2(hx * 0.80, rim * 0.90)])
	_lathe(st, c, side, seg, RIM_IN, [Vector2(hx * 0.80, rim * 0.90), Vector2(-hx * 0.50, rim * 0.90)])
	# the back of the wheel, dark, behind everything
	_lathe(st, c, side, seg, TYRE, [Vector2(-hx * 0.50, rim * 0.90), Vector2(-hx * 0.50, 0.0)])
	# the brake disc and the caliper over its top
	_lathe(st, c, side, seg, DISC, [Vector2(-hx * 0.15, rim * 0.80), Vector2(-hx * 0.15, rim * 0.25)])
	var cal := Vector3(side * -hx * 0.05, rim * 0.62, -rim * 0.20)
	_box_x(st, c, side, cal, Vector3(hx * 0.45, rim * 0.28, rim * 0.40), CALIPER)
	# five spokes, from the hub to the rim
	var face: float = hx * 0.62
	for k in 5:
		var a: float = TAU * float(k) / 5.0
		var dr := Vector3(0, sin(a), cos(a))
		var tg := Vector3(0, cos(a), -sin(a))
		var p0: Vector3 = dr * rim * 0.22
		var p1: Vector3 = dr * rim * 0.88
		var w0: float = rim * 0.13
		var w1: float = rim * 0.08
		var front := Vector3(face, 0, 0)
		var back := Vector3(face - hx * 0.35, 0, 0)
		var q: Array = [p0 - tg * w0, p1 - tg * w1, p1 + tg * w1, p0 + tg * w0]
		_quad_x(st, c, side, [q[0] + front, q[1] + front, q[2] + front, q[3] + front], Vector3(1, 0, 0), HUB)
		_quad_x(st, c, side, [q[0] + front, q[1] + front, q[1] + back, q[0] + back], -tg, RIM_IN)
		_quad_x(st, c, side, [q[3] + front, q[2] + front, q[2] + back, q[3] + back], tg, RIM_IN)
	# the hub, the cap in it and the nuts round it
	_lathe(st, c, side, seg, HUB, [Vector2(face, rim * 0.26), Vector2(face + hx * 0.06, rim * 0.18),
		Vector2(face + hx * 0.06, 0.0)])
	for k in 5:
		var a2: float = TAU * (float(k) + 0.5) / 5.0
		var at := Vector3(face + hx * 0.07, sin(a2) * rim * 0.21, cos(a2) * rim * 0.21)
		_box_x(st, c, side, at, Vector3(hx * 0.06, rim * 0.05, rim * 0.05), RIM_IN)

const RIM_IN := Color(0.32, 0.33, 0.34)
const DISC := Color(0.45, 0.43, 0.41)
const CALIPER := Color(0.55, 0.12, 0.10)

## Turned about the axle (x) at `c`: `prof` in (across, out from the axle),
## the outside of the solid on its left; `side` turns it to face -x.
static func _lathe(st: SurfaceTool, c: Vector3, side: float, seg: int, col: Color, prof: Array) -> void:
	st.set_color(col)
	for i in prof.size() - 1:
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		var d: Vector2 = p1 - p0
		var n2 := Vector2(-d.y, d.x).normalized()
		for k in seg:
			var a0: float = TAU * float(k) / float(seg)
			var a1: float = TAU * float(k + 1) / float(seg)
			var r0 := Vector3(0, sin(a0), cos(a0))
			var r1 := Vector3(0, sin(a1), cos(a1))
			var rm: Vector3 = (r0 + r1).normalized()
			var n := Vector3(n2.x * side, 0, 0) + rm * n2.y
			var xa := Vector3(p0.x * side, 0, 0)
			var xb := Vector3(p1.x * side, 0, 0)
			MeshKit.quad_n(st, c + xa + r0 * p0.y, c + xa + r1 * p0.y, c + xb + r1 * p1.y, c + xb + r0 * p1.y,
				n.normalized() if n.length() > 0.001 else Vector3(side, 0, 0))

## A quad in the wheel's own frame (x out of its face), turned to `side`.
static func _quad_x(st: SurfaceTool, c: Vector3, side: float, q: Array, n: Vector3, col: Color) -> void:
	st.set_color(col)
	var m := Vector3(side, 1, 1)
	MeshKit.quad_n(st, c + (q[0] as Vector3) * m, c + (q[1] as Vector3) * m, c + (q[2] as Vector3) * m,
		c + (q[3] as Vector3) * m, n * m)

## A box in the wheel's own frame, turned to `side`.
static func _box_x(st: SurfaceTool, c: Vector3, side: float, at: Vector3, size: Vector3, col: Color) -> void:
	st.set_color(col)
	MeshKit.box(st, size, c + at * Vector3(side, 1, 1))

## A pillar on side `sx` (-1 or 1) of the glass: a strip `wide` along the line
## from `a` to `b`, behind it (`align` 1), in front (-1) or across it (0),
## from a little inside the glass to `lift` proud of it. They were slabs the
## width of the car, which did not matter while the glass was a dark lump and
## was a wall across the windscreen once it could be seen through.
static func _pillar(st: SurfaceTool, a: Vector2, b: Vector2, wide: float, align: float, gb: float,
		gr: float, y0: float, y1: float, lift: float, sx: float) -> void:
	var dz := Vector2(wide * 0.5, 0.0)
	var mid := Vector2((wide * 0.5 + 0.01) * align, 0.0)
	var poly: Array = [a + mid - dz, b + mid - dz, b + mid + dz, a + mid + dz]
	var outer: Array = []
	var inner: Array = []
	var c := Vector3.ZERO
	for q in poly:
		var t: float = clampf(((q as Vector2).y - y0) / maxf(y1 - y0, 0.001), 0.0, 1.0)
		var w: float = lerpf(gb, gr, t)
		outer.append(Vector3(sx * (w + lift), (q as Vector2).y, (q as Vector2).x))
		inner.append(Vector3(sx * (w - 0.05), (q as Vector2).y, (q as Vector2).x))
		c += outer[-1] + inner[-1]
	c /= 8.0
	MeshKit.quad(st, outer[0], outer[1], outer[2], outer[3], c)
	MeshKit.quad(st, inner[0], inner[1], inner[2], inner[3], c)
	for i in 4:
		var j: int = (i + 1) % 4
		MeshKit.quad(st, outer[i], outer[j], inner[j], inner[i], c)

## The cabin's floor from `z0` to `z1`: [from, to, height] along it, at `lo`
## and raised where a wheel arch comes up under it.
static func _cabin_floor(wz: Array, r: float, z0: float, z1: float, lo: float, belt: float) -> Array:
	var ra: float = r + 0.07
	var hi: float = minf(r + ra * 0.92 + 0.05, belt - 0.08)
	var cuts: Array = [z0, z1]
	var raised: Array = []
	for zc in wz:
		var a: float = float(zc) - ra - 0.04
		var b: float = float(zc) + ra + 0.04
		if b > z0 and a < z1 and hi > lo:
			raised.append([a, b])
			cuts.append(clampf(a, z0, z1))
			cuts.append(clampf(b, z0, z1))
	cuts.sort()
	var out: Array = []
	for i in cuts.size() - 1:
		var a2: float = cuts[i]
		var b2: float = cuts[i + 1]
		if b2 - a2 < 0.01:
			continue
		var m: float = (a2 + b2) * 0.5
		var h: float = lo
		for rr in raised:
			if m > float(rr[0]) and m < float(rr[1]):
				h = hi
		if not out.is_empty() and absf(float(out[-1][2]) - h) < 1e-4:
			out[-1][1] = b2
		else:
			out.append([a2, b2, h])
	return out

static var _cabin_mat: ShaderMaterial = null

## What the inside of a car is covered in: cloth and vinyl, the colours the
## mesh's own.
static func cabin_material() -> ShaderMaterial:
	if _cabin_mat == null:
		_cabin_mat = PropSkin.mat(PropSkin.CLOTH, Color.WHITE, 0.95, 0.0, 1.0, true)
	return _cabin_mat

## Inside a car: carpet, the door cards, the dashboard and the wheel -- on
## the right in Britain -- the front seats, a bench behind them where there
## is the room, and the headlining.
static func _cabin(inn: SurfaceTool, style: String, d: Dictionary, paint: Color, faction: String,
		steps: Array, cab_f: float, cab_b: float, gb: float, gr: float, wheel := true) -> void:
	var hw: float = float(d["w"]) * 0.5
	var belt: float = d["belt"]
	var roof: float = d["roof"]
	var ws1: float = d["ws1"]
	var rs1: float = d["rs1"]
	var lo: float = INF
	for sg in steps:
		lo = minf(lo, float(sg[2]))
	var trims: Array = [Color(0.13, 0.13, 0.14), Color(0.42, 0.37, 0.30), Color(0.24, 0.17, 0.12)]
	var seat_c: Color = trims[absi(hash(paint.to_html(false) + style)) % trims.size()]
	inn.set_color(Color(0.09, 0.09, 0.09))
	for sg in steps:
		MeshKit.box(inn, Vector3(gb * 2.0 - 0.10, 0.02, float(sg[1]) - float(sg[0])),
			Vector3(0, float(sg[2]) + 0.01, (float(sg[0]) + float(sg[1])) * 0.5))
	inn.set_color(seat_c.darkened(0.35))
	for sx in [-1.0, 1.0]:
		for sg in steps:
			if float(sg[1]) - float(sg[0]) < 0.005 or belt - float(sg[2]) < 0.005:
				continue
			MeshKit.box(inn, Vector3(0.02, belt - float(sg[2]), float(sg[1]) - float(sg[0])),
				Vector3(sx * (hw - 0.07), (belt + float(sg[2])) * 0.5, (float(sg[0]) + float(sg[1])) * 0.5))
	# the dashboard, across under the screen
	var dash_d := 0.42
	inn.set_color(Color(0.06, 0.06, 0.07))
	MeshKit.box(inn, Vector3(gb * 2.0 - 0.12, belt + 0.07 - (lo + 0.25), dash_d),
		Vector3(0, (belt + 0.07 + lo + 0.25) * 0.5, cab_f + dash_d * 0.5))
	# the front seats, and the wheel in front of the driver's
	var zf: float = clampf(ws1 + 0.45, cab_f + dash_d + 0.45, cab_b - 0.30)
	var sxw: float = hw * 0.48
	for sx in [-1.0, 1.0]:
		_seat(inn, Vector3(sx * sxw, lo, zf), 0.50, belt, roof, seat_c, true)
	var drv: float = 1.0 if faction == "uk" else -1.0
	var wc := Vector3(drv * sxw, belt + 0.04, lerpf(cab_f + dash_d, zf, 0.25))
	var wn := Vector3(0, 0.5, 1).normalized()
	# a car that is driven turns its own (see `TankModel._build_car`)
	steering["%s|%s" % [style, faction]] = [wc, wn, zf, Vector3(0, lo + 0.24, zf - 0.22)]
	inn.set_color(Color(0.05, 0.05, 0.05))
	if wheel:
		_ring(inn, wc, 0.18, wn)
	# the console between them
	inn.set_color(Color(0.07, 0.07, 0.08))
	MeshKit.box(inn, Vector3(0.20, 0.24, 0.55), Vector3(0, lo + 0.12, zf - 0.10))
	# a bench behind, if the cabin goes back that far -- and inside the
	# back window: it rakes forward as it rises, and a bench whose back and
	# headrests stood straight up came out through the glass
	var zr: float = minf(cab_b - 0.32, zf + 1.0)
	if not bool(d["cargo"]):
		var rs0g: float = d["rs0"]
		var head_top: float = minf(minf(belt + 0.30, roof - 0.30) + 0.12, roof - 0.14) + 0.08
		var zg: float = rs0g + (rs1 - rs0g) * clampf((head_top - belt) / maxf(roof - belt, 0.01), 0.0, 1.0)
		zr = minf(zr, zg - 0.36)
	if zr - zf > 0.60:
		_seat(inn, Vector3(0, lo, zr), gb * 2.0 - 0.24, belt, roof, seat_c, false)
	inn.set_color(Color(0.55, 0.53, 0.50))
	MeshKit.box(inn, Vector3(gr * 2.0 - 0.04, 0.02, rs1 - ws1), Vector3(0, roof - 0.03, (ws1 + rs1) * 0.5))

## A seat `wide` across with its front edge's middle over `at` (on the
## floor): its frame, cushion, back, and a headrest -- one, or two on a bench.
static func _seat(inn: SurfaceTool, at: Vector3, wide: float, belt: float, roof: float, col: Color,
		single: bool) -> void:
	var fl: float = at.y
	inn.set_color(col.darkened(0.5))
	MeshKit.box(inn, Vector3(wide * 0.7, 0.14, 0.36), Vector3(at.x, fl + 0.07, at.z))
	inn.set_color(col)
	MeshKit.box(inn, Vector3(wide, 0.11, 0.48), Vector3(at.x, fl + 0.195, at.z))
	var top: float = minf(belt + 0.30, roof - 0.30)
	MeshKit.box(inn, Vector3(wide, top - (fl + 0.25), 0.12), Vector3(at.x, (top + fl + 0.25) * 0.5, at.z + 0.26))
	var heads: Array = [0.0] if single else [-wide * 0.3, wide * 0.3]
	for hx in heads:
		MeshKit.box(inn, Vector3(0.24, 0.16, 0.10), Vector3(at.x + float(hx), minf(top + 0.12, roof - 0.14),
			at.z + 0.28))

## A steering wheel: a flat ring `r` across at `c`, facing `n`, seen from
## either side.
static func _ring(inn: SurfaceTool, c: Vector3, r: float, n: Vector3) -> void:
	var u := Vector3.RIGHT
	var v: Vector3 = n.cross(u).normalized()
	var seg := 14
	for k in seg:
		var a0: float = TAU * float(k) / float(seg)
		var a1: float = TAU * float(k + 1) / float(seg)
		var d0: Vector3 = u * cos(a0) + v * sin(a0)
		var d1: Vector3 = u * cos(a1) + v * sin(a1)
		var p0: Vector3 = c + d0 * r
		var p1: Vector3 = c + d1 * r
		var q0: Vector3 = c + d0 * (r - 0.035)
		var q1: Vector3 = c + d1 * (r - 0.035)
		MeshKit.quad_n(inn, p0, p1, q1, q0, n)
		MeshKit.quad_n(inn, p0, p1, q1, q0, -n)
	# the spoke across, and the column down into the dash
	MeshKit.box(inn, Vector3(r * 2.0 - 0.04, 0.03, 0.02), c)
	MeshKit.box(inn, Vector3(0.05, 0.05, 0.25), c - n * 0.13)

# --------------------------------------------------------------------- glass
## The panes of a car of `style`, in its own frame: [a, b, c, d] each, a to b
## along its bottom edge and d over a. `TownSet` hangs each on the car on its
## own, so a round through one breaks that one.
static func glazing(style: String) -> Array:
	var d := dims(style)
	var hw: float = float(d["w"]) * 0.5
	var gb: float = hw - 0.05
	var gr: float = hw - float(d["lean"])
	var belt: float = d["belt"]
	var roof: float = d["roof"]
	var ws0: float = d["ws0"]
	var ws1: float = d["ws1"]
	var rs0: float = d["rs0"]
	var rs1: float = d["rs1"]
	var bz: float = lerpf(ws1, rs1, 0.42)
	var out: Array = []
	out.append([Vector3(-gb, belt, ws0), Vector3(gb, belt, ws0), Vector3(gr, roof, ws1), Vector3(-gr, roof, ws1)])
	if not bool(d["cargo"]):
		out.append([Vector3(-gb, belt, rs0), Vector3(gb, belt, rs0), Vector3(gr, roof, rs1),
			Vector3(-gr, roof, rs1)])
	for sx in [-1.0, 1.0]:
		out.append([Vector3(sx * gb, belt, ws0 + 0.06), Vector3(sx * gb, belt, bz), Vector3(sx * gr, roof, bz),
			Vector3(sx * gr, roof, ws1 + 0.06)])
		out.append([Vector3(sx * gb, belt, bz), Vector3(sx * gb, belt, rs0 - 0.04),
			Vector3(sx * gr, roof, rs1 - 0.04), Vector3(sx * gr, roof, bz)])
	return out

## A bus's: four down each side on each deck, over the band of dark glass.
static func bus_glazing(decks: int) -> Array:
	var out: Array = []
	for lvl in decks:
		var yc: float = 1.75 + float(lvl) * 1.85
		for sx in [-1.0, 1.0]:
			var x: float = sx * 1.285
			for k in 4:
				var zc: float = -3.525 + float(k) * 2.35
				out.append([Vector3(x, yc - 0.37, zc - 1.12), Vector3(x, yc - 0.37, zc + 1.12),
					Vector3(x, yc + 0.37, zc + 1.12), Vector3(x, yc + 0.37, zc - 1.12)])
	return out

static var _glass: StandardMaterial3D = null

## Glass with the inside of the car to be seen through it.
static func glass_material() -> StandardMaterial3D:
	if _glass == null:
		_glass = MeshKit.mat(Color(0.16, 0.21, 0.24, 0.55), 0.04, 0.7)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass

## Pane `q` as a mesh, kept by `key` (a style and which pane).
static func pane_mesh(key: String, q: Array) -> ArrayMesh:
	var k := "pane|" + key
	if _cache.has(k):
		return _cache[k]
	var st := MeshKit.begin()
	var a: Vector3 = q[0]
	var n: Vector3 = ((q[1] as Vector3) - a).cross((q[3] as Vector3) - a).normalized()
	MeshKit.quad_n(st, q[0], q[1], q[2], q[3], n)
	var m: ArrayMesh = MeshKit.finish(st, glass_material())
	_cache[k] = m
	return m
