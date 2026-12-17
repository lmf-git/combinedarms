extends RefCounted
## A flying wing's skin: one surface from tip to tip, with no fuselage in it.
##
## The B-2 was a lens-shaped body with a wing stuck in either side of it, a
## bubble on its nose, two boxes on its back and two more behind them: it had
## a nose that stood out ahead of its own leading edge. This draws the whole
## aeroplane as a single grid of points over its outline -- along the chord and
## out along the span -- whose height is the wing's section, plus the swell of
## the crew's compartment and of the engines, faded into it, over a belly that
## is flat where the bays are. The windscreen, the mouths of the intakes and
## the troughs of the exhausts are panels of that same skin, in other stuff.
##
## It is cut into three pieces only so that a wing can still be shot off
## (`Aircraft`): the cut is inside, and the shading runs across it.
##
## `shape["blended"]`, all in metres in the aeroplane's frame:
##   le, te      the outline of the right half, as [x, z], from the middle out
##   elevon      [x0, x1, chord]: cut out of the trailing edge for the hinged ones
##   split       where a wing comes off
##   t           [half depth in the middle, at the tip]
##   belly       [depth, how far out it is flat, where it has become the wing's]
##   hump        [height, x it is level to, x it has gone by, z0, z1, z2, z3]
##   engine      [x, half width, height, z0, z1, z2, z3]
##   intake, exhaust   [z0, z1, half width] about the engine's x
##   glass       [x, z0, z1, z2]: the windscreen z0 to z1, the hood back to z2

static func build(st: SurfaceTool, sh: Dictionary) -> Dictionary:
	var b: Dictionary = sh["blended"]
	var out := {"wing_r": MeshKit.begin(), "wing_l": MeshKit.begin(), "glass": MeshKit.begin(),
		"roof": MeshKit.begin(), "dark": MeshKit.begin()}
	var tip: float = (b["le"][b["le"].size() - 1] as Vector2).x
	var split: float = b["split"]
	var gl: Array = b["glass"]
	var el: Array = b["elevon"]
	# ---- where the points are. Across: close together over the crew and the
	# engines, and at every corner of the outline.
	var xs: Array = []
	var x := 0.0
	while x < tip - 0.05:
		xs.append(x)
		x += 0.25 if x < 2.0 else (0.42 if x < split - 0.2 else 1.7)
	xs.append(tip)
	for q in b["te"]:
		_add_x(xs, (q as Vector2).x)
	for q in [split, float(gl[0]), float(el[0]) - 0.02, float(el[0]), float(el[1]), float(el[1]) + 0.02]:
		_add_x(xs, q)
	xs.sort()
	# along the chord: fine at the nose, and at the edges of the glass
	var z0: float = _edge(b["le"], 0.0)
	var c0: float = _edge(b["te"], 0.0) - z0
	var ug: Array = [(float(gl[1]) - z0) / c0, (float(gl[2]) - z0) / c0, (float(gl[3]) - z0) / c0]
	var us: Array = [0.0, 0.004, 0.016, 0.038, 0.068, ug[0], lerpf(ug[0], ug[1], 0.33), lerpf(ug[0], ug[1], 0.67),
		ug[1], lerpf(ug[1], ug[2], 0.33), lerpf(ug[1], ug[2], 0.67), ug[2]]
	for k in range(1, 13):
		us.append(lerpf(ug[2], 1.0, float(k) / 12.0))
	var up: Array = []
	var lo: Array = []
	for xx in xs:
		var ru := PackedVector3Array()
		var rl := PackedVector3Array()
		var za: float = _edge(b["le"], xx)
		var zb: float = _edge(b["te"], xx)
		var full: float = maxf(zb - za, 0.001)
		if float(xx) >= float(el[0]) and float(xx) <= float(el[1]):
			zb -= float(el[2])
		for u in us:
			var z: float = lerpf(za, zb, u)
			var h: Vector2 = height(sh, xx, z, (z - za) / full, full)
			ru.append(Vector3(xx, h.x, z))
			rl.append(Vector3(xx, h.y, z))
		up.append(ru)
		lo.append(rl)
	var nu: Array = _normals(up, 1.0)
	var nl: Array = _normals(lo, -1.0)
	# ---- and the skin over them, each panel in what it is made of
	var eng: Array = b["engine"]
	var floor_y: float = float(sh["canopy"]["y"]) - 0.66
	for sd: float in [1.0, -1.0]:
		for j in xs.size() - 1:
			var xm: float = (float(xs[j]) + float(xs[j + 1])) * 0.5
			var part: SurfaceTool = st if xm < split else (out["wing_r"] if sd > 0.0 else out["wing_l"])
			for k in us.size() - 1:
				var zm: float = ((up[j] as PackedVector3Array)[k].z + (up[j + 1] as PackedVector3Array)[k + 1].z) * 0.5
				var to: SurfaceTool = part
				var um: float = (float(us[k]) + float(us[k + 1])) * 0.5
				if xm < float(gl[0]) and um > float(ug[0]) and um < float(ug[2]):
					to = out["glass"] if um < float(ug[1]) else out["roof"]
					# a dark well under the hood, walled to the skin round it
					_well(out["dark"], up, j, k, sd, floor_y, um < lerpf(ug[0], ug[1], 0.33),
						um > lerpf(ug[1], ug[2], 0.67), float(xs[j + 1]) >= float(gl[0]) - 0.001)
				else:
					for m: Array in [b["intake"], b["exhaust"]]:
						if absf(xm - float(eng[0])) < float(m[2]) and zm > float(m[0]) and zm < float(m[1]):
							to = out["dark"]
				_cell(to, up, nu, j, k, sd)
				_cell(part, lo, nl, j, k, sd)
			# the trailing edge, where it has any depth
			var e: int = us.size() - 1
			var p: Array = []
			for q: Vector3 in [(up[j] as PackedVector3Array)[e], (up[j + 1] as PackedVector3Array)[e],
					(lo[j + 1] as PackedVector3Array)[e], (lo[j] as PackedVector3Array)[e]]:
				p.append(Vector3(q.x * sd, q.y, q.z))
			var tn := Vector3((p[1] - p[0]).z, 0.0, -(p[1] - p[0]).x)
			tn = tn if tn.z > 0.0 else -tn
			if tn.length_squared() > 1e-8:
				MeshKit.quad_n(part, p[0], p[1], p[2], p[3], tn.normalized())
		# the cut between the middle and the wing, closed on both: seen only
		# when the wing has gone
		var c: int = xs.find(split)
		for k in us.size() - 1:
			var q0 := _at(up, c, k, sd)
			var q1 := _at(up, c, k + 1, sd)
			var q2 := _at(lo, c, k + 1, sd)
			var q3 := _at(lo, c, k, sd)
			MeshKit.quad_n(st, q0, q1, q2, q3, Vector3(sd, 0, 0))
			MeshKit.quad_n(out["wing_r"] if sd > 0.0 else out["wing_l"], q0, q1, q2, q3, Vector3(-sd, 0, 0))
	return out

static func _add_x(xs: Array, x: float) -> void:
	for i in xs.size():
		if absf(float(xs[i]) - x) < 0.012:
			xs[i] = x
			return
		# one close by is moved on to it, unless it is a corner already
		if absf(float(xs[i]) - x) < 0.09 and i > 0 and i < xs.size() - 1 and x > 2.0:
			if absf(x - snappedf(x, 0.1)) < 0.001:
				xs[i] = x
				return
	xs.append(x)

## The outline's z at `x`, along one of its edges.
static func _edge(line: Array, x: float) -> float:
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var c: Vector2 = line[i + 1]
		if x <= c.x + 1e-5:
			return lerpf(a.y, c.y, clampf((x - a.x) / maxf(c.x - a.x, 1e-5), 0.0, 1.0))
	return (line[line.size() - 1] as Vector2).y

## The top and the bottom of it at (`x`, `z`), `u` of the way along a chord of
## `chord` there.
static func height(sh: Dictionary, x: float, z: float, u: float, chord: float) -> Vector2:
	var b: Dictionary = sh["blended"]
	var y: float = sh["wing"]["y"]
	var tip: float = (b["le"][b["le"].size() - 1] as Vector2).x
	var t: float = lerpf(float(b["t"][1]), float(b["t"][0]), pow(clampf(1.0 - x / tip, 0.0, 1.0), 1.6))
	t = minf(t, chord * 0.10)
	var sec: float = JetFactory._thickness(u)
	var hp: Array = b["hump"]
	var hump: float = float(hp[0]) * (1.0 - smoothstep(float(hp[1]), float(hp[2]), x)) \
		* smoothstep(float(hp[3]), float(hp[4]), z) * (1.0 - smoothstep(float(hp[5]), float(hp[6]), z))
	var en: Array = b["engine"]
	var ex: float = (x - float(en[0])) / float(en[1])
	hump = maxf(hump, 0.0) + float(en[2]) * exp(-ex * ex) \
		* smoothstep(float(en[3]), float(en[4]), z) * (1.0 - smoothstep(float(en[5]), float(en[6]), z))
	var be: Array = b["belly"]
	var flat: float = 1.0 - smoothstep(float(be[1]), float(be[2]), x)
	var f: float = 1.0 - minf(u / 0.25, 1.0)
	var keel: float = float(be[0]) * sqrt(maxf(1.0 - f * f, 0.0)) * (1.0 - smoothstep(0.80, 1.0, u))
	# the swells die away before the trailing edge, whatever they are set to
	return Vector2(y + t * sec + hump * (1.0 - smoothstep(0.88, 1.0, u)), y - lerpf(t * 0.75 * sec, keel, flat))

static func _at(g: Array, j: int, k: int, sd: float) -> Vector3:
	var p: Vector3 = (g[j] as PackedVector3Array)[k]
	return Vector3(p.x * sd, p.y, p.z)

static func _cell(st: SurfaceTool, g: Array, n: Array, j: int, k: int, sd: float) -> void:
	var a := _at(g, j, k, sd)
	var b := _at(g, j, k + 1, sd)
	var c := _at(g, j + 1, k + 1, sd)
	var d := _at(g, j + 1, k, sd)
	var na := _at(n, j, k, sd)
	var nb := _at(n, j, k + 1, sd)
	var nc := _at(n, j + 1, k + 1, sd)
	var nd := _at(n, j + 1, k, sd)
	MeshKit.tri_smooth(st, a, b, c, na, nb, nc)
	MeshKit.tri_smooth(st, a, c, d, na, nc, nd)

## The normal at every point, from its neighbours -- the one across the middle
## being its own reflection, so there is no crease down the spine.
static func _normals(g: Array, side: float) -> Array:
	var out: Array = []
	for j in g.size():
		var row := PackedVector3Array()
		var nk: int = (g[j] as PackedVector3Array).size()
		for k in nk:
			var a: Vector3 = _at(g, 1, k, -1.0) if j == 0 else (g[j - 1] as PackedVector3Array)[k]
			var b: Vector3 = (g[mini(j + 1, g.size() - 1)] as PackedVector3Array)[k]
			var along: Vector3 = (g[j] as PackedVector3Array)[mini(k + 1, nk - 1)] \
				- (g[j] as PackedVector3Array)[maxi(k - 1, 0)]
			var n: Vector3 = along.cross(b - a)
			n = n.normalized() if n.length_squared() > 1e-12 else Vector3(0, side, 0)
			row.append(n if n.y * side >= 0.0 else -n)
		out.append(row)
	return out

## Under one panel of the hood: the floor of the well, and the wall of it where
## the panel is on the edge.
static func _well(st: SurfaceTool, up: Array, j: int, k: int, sd: float, y: float, front: bool, back: bool,
		outer: bool) -> void:
	var a := _at(up, j, k, sd)
	var b := _at(up, j, k + 1, sd)
	var c := _at(up, j + 1, k + 1, sd)
	var d := _at(up, j + 1, k, sd)
	var f := func(p: Vector3) -> Vector3: return Vector3(p.x, minf(y, p.y - 0.05), p.z)
	MeshKit.quad_n(st, f.call(a), f.call(b), f.call(c), f.call(d), Vector3.UP)
	if front:
		MeshKit.quad_n(st, a, d, f.call(d), f.call(a), Vector3(0, 0, 1))
	if back:
		MeshKit.quad_n(st, b, c, f.call(c), f.call(b), Vector3(0, 0, -1))
	if outer:
		MeshKit.quad_n(st, c, d, f.call(d), f.call(c), Vector3(-sd, 0, 0))
