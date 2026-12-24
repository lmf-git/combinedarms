class_name MeshKit
## Low-poly procedural mesh helpers. Every face gets an explicit normal that is
## forced to point away from a supplied hull centre, so faceted airframes shade
## correctly no matter which order the section rings were authored in.

## Bounds of every mesh under `root`, in `root`'s own frame. Each mesh's offset
## is carried up through its parents rather than read off the global transform,
## so the answer is the same before `root` is in the tree as after: taking the
## mesh's own transform alone threw away every offset above it, and a turret a
## metre and a fifth up left a tank's roof below its own turret ring.
static func local_bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var m := c as MeshInstance3D
		var xf: Transform3D = m.transform
		var up: Node = m.get_parent()
		while up != null and up != root:
			if up is Node3D:
				xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var t: AABB = xf * m.get_aabb()
		out = t if first else out.merge(t)
		first = false
	return out

## Distance from a point to a box in the box's own frame: nought inside it.
static func box_distance(b: AABB, p: Vector3) -> float:
	var mn := b.position
	var mx := b.end
	return p.distance_to(Vector3(clampf(p.x, mn.x, mx.x), clampf(p.y, mn.y, mx.y),
		clampf(p.z, mn.z, mx.z)))

## A sphere of radius `r`, its rings at the polar angles in `rings` (nought at
## the north pole, PI at the south) and `segs` segments round, with smooth
## normals taken from the sphere itself rather than the faces. The fan round
## the north pole leaves out its degenerate triangle; `skip_south` leaves out
## the south pole's too.
##
## `outward` winds it clockwise seen from outside, which is Godot's front face,
## for a body drawn with back faces culled (the planet, the moon). The air and
## cloud shells draw both sides, and are wound the other way.
static func globe(rings: PackedFloat64Array, segs: int, r: float, outward: bool,
		skip_south := false) -> SurfaceTool:
	var st := begin()
	var last := rings.size() - 2
	for i in rings.size() - 1:
		var t0: float = rings[i]
		var t1: float = rings[i + 1]
		for j in segs:
			var p0: float = TAU * float(j) / float(segs)
			var p1: float = TAU * float(j + 1) / float(segs)
			var a := _on_globe(t0, p0, r)
			var b := _on_globe(t0, p1, r)
			var c := _on_globe(t1, p1, r)
			var d := _on_globe(t1, p0, r)
			var south: bool = not (skip_south and i == last)
			if outward:
				if i > 0:
					_globe_tri(st, a, c, b)
				if south:
					_globe_tri(st, a, d, c)
			else:
				if i > 0:
					_globe_tri(st, a, b, c)
				if south:
					_globe_tri(st, a, c, d)
	return st

## A plain unit ball for something in the sky when it is too small there for
## anybody to count its sides: a thousand triangles. The planets were a hundred
## and thirteen thousand between them, to draw a few dots, and the moon sixty-five.
static var _dot: ArrayMesh = null

static func dot() -> ArrayMesh:
	if _dot == null:
		_dot = globe(even_rings(16), 32, 1.0, true, true).commit()
	return _dot

## Whether a ball `rad` across from its middle, as an angle, is that small in
## the closest view there is: forty pixels, or a corner a fifth of a pixel out.
static func is_dot(rad: float, on: Viewport) -> bool:
	return rad * on.get_visible_rect().size.y / deg_to_rad(70.0) * Effects.magnified() < 40.0

## `n` rings evenly spaced from pole to pole, for `globe`.
static func even_rings(n: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for i in n + 1:
		out.append(PI * float(i) / float(n))
	return out

static func _on_globe(theta: float, phi: float, r: float) -> Vector3:
	var s := sin(theta)
	return Vector3(s * cos(phi) * r, cos(theta) * r, s * sin(phi) * r)

static func _globe_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for v in [a, b, c]:
		st.set_normal((v as Vector3).normalized())
		st.add_vertex(v)

## `like` over again, to be moved about without moving `like`; its things in
## the places `at`, if it was asked for those already.
##
## One at a time, and not the lot as its `buffer`, which is also what
## `duplicate` does. Filled that way, or not filled at all, they are on the card
## and nowhere else, and as the batch goes into the tree the engine, which draws
## one part way between two ticks, wants the places here as well: it asks the
## card, which means waiting for everything the card has to do. Twelve
## milliseconds for ten cartridges, for every man who took up a weapon or let
## one fall. So: any batch that goes into the tree in the middle of a game has
## had one of its things put somewhere first, by `set_instance_transform`, or
## has its `physics_interpolation_mode` off.
static func own_batch(like: MultiMesh, at: Array[Transform3D] = []) -> MultiMesh:
	var own := MultiMesh.new()
	own.transform_format = like.transform_format
	own.mesh = like.mesh
	own.instance_count = like.instance_count
	for i in like.instance_count:
		own.set_instance_transform(i, at[i] if i < at.size() else like.get_instance_transform(i))
	own.visible_instance_count = like.visible_instance_count
	return own

## One mesh drawn at every transform in `xforms`, as a single batch.
static func multimesh(mesh: Mesh, xforms: Array, nm: String) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	mmi.multimesh = mm
	return mmi

## Every surface of `m` fading out with distance, each pixel by itself:
## whole from the eye to `from`, dithered away to nothing at `to`. Scatter
## drawn in batches faded batch by batch, and a batch is a tile of country --
## a whole wood came in at once.
## How many of a mesh drawn many times over there are now. Never down to none
## with `instance_count`: with physics interpolation on, the engine frees the
## buffer and then writes last tick's places into it ("Buffer argument is not
## a valid buffer"). None is all of them there and none shown.
static func set_count(mm: MultiMesh, n: int) -> void:
	if n == 0 and mm.instance_count > 0:
		mm.visible_instance_count = 0
		return
	mm.instance_count = n
	mm.visible_instance_count = -1

static func fade_out(m: ArrayMesh, from: float, to: float) -> ArrayMesh:
	for i in m.get_surface_count():
		var sm: Material = m.surface_get_material(i)
		if sm is BaseMaterial3D:
			var d: BaseMaterial3D = (sm as BaseMaterial3D).duplicate()
			d.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			# the wrong way round on purpose: fading out, not in
			d.distance_fade_min_distance = to
			d.distance_fade_max_distance = from
			m.surface_set_material(i, d)
	return m

static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func finish(st: SurfaceTool, surface: Material = null) -> ArrayMesh:
	if OS.get_thread_caller_id() != _noting:
		var m: ArrayMesh = st.commit()
		if surface and m.get_surface_count() > 0:
			m.surface_set_material(0, surface)
		return m
	return from_arrays(st.commit_to_arrays(), surface)

## A mesh of the arrays `a`, or one more surface of `m`: what it was made from
## is kept while that is wanted (`note`).
static func from_arrays(a: Array, surface: Material = null, m: ArrayMesh = null) -> ArrayMesh:
	if m == null:
		m = ArrayMesh.new()
	if not (a[Mesh.ARRAY_VERTEX] is PackedVector3Array) or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if surface:
		m.surface_set_material(m.get_surface_count() - 1, surface)
	if m.get_surface_count() == 1 and OS.get_thread_caller_id() == _noting:
		_noted[m] = a
	return m

## The arrays the meshes of a machine are made from, kept while it is being made
## (`note`) for its far self to be made from as well (`FarModel.make`). Asked for
## back they are read out of the card's memory, which stops the frame until the
## card has finished everything it was given. Only of the thread that is making
## it: whatever any other is at meanwhile is none of this.
static var _noting := -1
static var _noted := {}

static func note(yes: bool) -> void:
	_noting = OS.get_thread_caller_id() if yes else -1
	_noted.clear()

static func noting() -> bool:
	return OS.get_thread_caller_id() == _noting

## `finish`, and what it was made from kept with it for good: for something small
## that is made once and hung on many different things.
static func finish_kept(st: SurfaceTool, surface: Material = null) -> ArrayMesh:
	var a: Array = st.commit_to_arrays()
	return keep(from_arrays(a, surface), [a])

## `m`, with the arrays its surfaces were made of, one after another, kept with
## it for good. Whoever asks for them (`arrays_of`) is not to change them.
static func keep(m: ArrayMesh, surfaces: Array) -> ArrayMesh:
	m.set_meta(&"arrays", surfaces)
	return m

## Surface `s` of `m` as arrays, without asking the card for them if it can be
## helped.
static func arrays_of(m: Mesh, s := 0) -> Array:
	if m.has_meta(&"arrays"):
		return m.get_meta(&"arrays")[s]
	if s == 0:
		if _noted.has(m):
			return _noted[m]
		if m is BoxMesh or m is CylinderMesh or m is SphereMesh or m is CapsuleMesh:
			return _shape(m)
	asked += 1
	return m.surface_get_arrays(s)

## The same where they were kept with it, or it is one of the engine's own shapes;
## nothing otherwise. This may be asked off the main thread.
static func known_arrays(m: Mesh) -> Array:
	if m.has_meta(&"arrays"):
		return m.get_meta(&"arrays")[0]
	if m is BoxMesh or m is CylinderMesh or m is SphereMesh or m is CapsuleMesh:
		return _shape(m)
	return []

## How many times it could not be helped: for the tests.
static var asked := 0

## One of the engine's own shapes in triangles, roughly: for something seen from
## a long way off.
static func _shape(m: Mesh) -> Array:
	var st := begin()
	var turn := Basis.IDENTITY
	if m is BoxMesh:
		box(st, (m as BoxMesh).size, Vector3.ZERO)
	else:
		# drawn along z, and stood up on y
		turn = Basis(Vector3.RIGHT, PI * 0.5)
		if m is CylinderMesh:
			var c := m as CylinderMesh
			cone(st, c.top_radius, c.bottom_radius, -c.height * 0.5, c.height * 0.5, Vector3.ZERO,
				mini(c.radial_segments, 10))
		elif m is CapsuleMesh:
			var p := m as CapsuleMesh
			var ends: Array = []
			for k in 6:
				var a: float = [0.25, 0.9, PI * 0.5, PI * 0.5, PI - 0.9, PI - 0.25][k]
				var mid: float = (p.height * 0.5 - p.radius) * (-1.0 if k < 3 else 1.0)
				ends.append(ring(p.radius * sin(a), p.radius * sin(a), 0.0, mid - p.radius * cos(a), 2.0, 8))
			loft(st, ends, Vector3.ZERO)
		else:
			var b := m as SphereMesh
			var rings: Array = []
			for k in 5:
				var a: float = lerpf(0.12, PI * 0.5 if b.is_hemisphere else PI - 0.12, float(k) / 4.0)
				rings.append(ring(b.radius * sin(a), b.radius * sin(a), 0.0, -b.radius * cos(a), 2.0, 8))
			loft(st, rings, Vector3(0, 0, -b.radius * 0.5 if b.is_hemisphere else 0.0))
	var arr: Array = st.commit_to_arrays()
	var t := Transform3D(turn, Vector3.ZERO)
	for w in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		arr[w] = t * (arr[w] as PackedVector3Array)
	return arr

## Add one triangle, oriented so its normal points away from `centre`.
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> void:
	var raw := (b - a).cross(c - a)
	if raw.length_squared() < 1e-12:
		return
	var n := raw.normalized()
	var mid := (a + b + c) / 3.0
	if n.dot(mid - centre) < 0.0:
		n = -n
	else:
		# Godot front faces wind clockwise as seen from outside, which is the
		# reverse of the right-handed order implied by the outward normal.
		var t := b
		b = c
		c = t
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)

## One triangle with a normal at each corner, for a curved surface shaded
## smooth: wound by the corners' normals together.
static func tri_smooth(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var raw := (b - a).cross(c - a)
	if raw.length_squared() < 1e-14:
		return
	if raw.dot(na + nb + nc) > 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	st.set_normal(na)
	st.add_vertex(a)
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_normal(nc)
	st.add_vertex(c)

## Add one triangle whose outward normal you already know. Deciding the facing
## by distance from a reference point is only ever as good as that point: on a
## concave planform -- a wing with a root extension, a cranked fin -- the
## centroid can sit outside the outline and panels come out inside out, which
## is a hole you look straight through.
static func tri_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var raw := (b - a).cross(c - a)
	if raw.length_squared() < 1e-12:
		return
	var nn := n.normalized()
	if raw.dot(nn) > 0.0:
		# Godot front faces wind clockwise seen from outside, the reverse of the
		# right-handed order implied by the outward normal
		var t := b
		b = c
		c = t
	st.set_normal(nn)
	st.add_vertex(a)
	st.set_normal(nn)
	st.add_vertex(b)
	st.set_normal(nn)
	st.add_vertex(c)

static func quad_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	tri_n(st, a, b, c, n)
	tri_n(st, a, c, d, n)

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, centre: Vector3) -> void:
	tri(st, a, b, c, centre)
	tri(st, a, c, d, centre)

## Fan-triangulate a convex ring.
static func face(st: SurfaceTool, loop: PackedVector3Array, centre: Vector3) -> void:
	for i in range(1, loop.size() - 1):
		tri(st, loop[0], loop[i], loop[i + 1], centre)

## A superellipse cross-section in the XY plane at depth `z`.
## `power` 2 = ellipse, <2 = diamond (stealth chine), >2 = boxy.
static func ring(hw: float, hh: float, cy: float, z: float, power: float, count: int = 12) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in count:
		var t := TAU * float(i) / float(count)
		var cs := cos(t)
		var sn := sin(t)
		var x := signf(cs) * pow(absf(cs), 2.0 / power) * hw
		var y := signf(sn) * pow(absf(sn), 2.0 / power) * hh
		pts.append(Vector3(x, y + cy, z))
	return pts

static func centroid(loop: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in loop:
		c += p
	return c / maxf(float(loop.size()), 1.0)

## Skin a stack of equal-sized rings into a hull.
## `inward` skins a tube you are meant to look *into* -- the well behind an
## intake lip -- where the visible side is the one facing the axis.
## `held_back`, when given, is asked about each side panel (its four corners
## and its normal) and a panel it says true to is left out: the caller has
## other plans for it -- a cargo ramp's skin, which goes with the ramp.
static func loft(st: SurfaceTool, rings: Array, centre: Vector3, cap_front := true,
		cap_back := true, inward := false, held_back := Callable(), smooth := false) -> void:
	if smooth and not inward and rings.size() > 1:
		_loft_smooth(st, rings, held_back)
		if cap_front:
			face(st, rings[0], centre)
		if cap_back:
			face(st, rings[rings.size() - 1], centre)
		return
	for s in range(rings.size() - 1):
		var a: PackedVector3Array = rings[s]
		var b: PackedVector3Array = rings[s + 1]
		# Which way a face points is decided by comparing its normal with the
		# line out from a reference point. One centre for the whole hull leaves
		# a face on anything long and thin -- a nacelle, an intake duct, a
		# nozzle -- almost perpendicular to that line, so the sign came down to
		# rounding and the odd panel ended up wound inside out: from some angles
		# you looked straight through the skin. The local section axis puts
		# every side face cleanly outward instead.
		var axis: Vector3 = (centroid(a) + centroid(b)) * 0.5
		var n := a.size()
		for i in n:
			var j := (i + 1) % n
			var qn := (a[j] - a[i]).cross(b[i] - a[i])
			if qn.length_squared() < 1e-12:
				continue
			qn = qn.normalized()
			var out_dir: Vector3 = (a[i] + a[j] + b[i] + b[j]) * 0.25 - axis
			if qn.dot(out_dir) < 0.0:
				qn = -qn
			if inward:
				qn = -qn
			if held_back.is_valid() and held_back.call(a[i], a[j], b[j], b[i], qn):
				continue
			quad_n(st, a[i], a[j], b[j], b[i], qn)
	if cap_front and rings.size() > 0:
		face(st, rings[0], centre)
	if cap_back and rings.size() > 1:
		face(st, rings[rings.size() - 1], centre)

## The same skin shaded smooth: each corner's normal the mean of the panels
## round it, except across a crease -- a chine, a canopy sill -- sharper than
## `CREASE`, where a panel keeps its own. A fuselage of a dozen stations shaded
## flat is a dozen bands of facets, however round its sections are.
const CREASE := 0.80

static func _loft_smooth(st: SurfaceTool, rings: Array, held_back: Callable) -> void:
	var ns: int = rings.size()
	var n: int = (rings[0] as PackedVector3Array).size()
	# each panel's outward normal, by the local section axis (see `loft`)
	var fn: Array = []
	for s in ns - 1:
		var a: PackedVector3Array = rings[s]
		var b: PackedVector3Array = rings[s + 1]
		var axis: Vector3 = (centroid(a) + centroid(b)) * 0.5
		var row := PackedVector3Array()
		for i in n:
			var j := (i + 1) % n
			var qn := (a[j] - a[i]).cross(b[i] - a[i])
			if qn.length_squared() < 1e-12:
				qn = (b[j] - b[i]).cross(b[i] - a[i]) if (b[j] - b[i]).length_squared() > 1e-12 \
					else Vector3.ZERO
			if qn.length_squared() > 1e-12:
				qn = qn.normalized()
				if qn.dot((a[i] + a[j] + b[i] + b[j]) * 0.25 - axis) < 0.0:
					qn = -qn
			row.append(qn)
		fn.append(row)
	# each corner's: the panels on the stations either side, either side of it
	var vn: Array = []
	for s in ns:
		var row := PackedVector3Array()
		for i in n:
			var sum := Vector3.ZERO
			for ds in [s - 1, s]:
				if ds < 0 or ds >= ns - 1:
					continue
				var fr: PackedVector3Array = fn[ds]
				sum += fr[(i - 1 + n) % n] + fr[i]
			row.append(sum.normalized() if sum.length_squared() > 1e-12 else Vector3.UP)
		vn.append(row)
	for s in ns - 1:
		var a: PackedVector3Array = rings[s]
		var b: PackedVector3Array = rings[s + 1]
		var fr: PackedVector3Array = fn[s]
		var va: PackedVector3Array = vn[s]
		var vb: PackedVector3Array = vn[s + 1]
		for i in n:
			var j := (i + 1) % n
			var f: Vector3 = fr[i]
			if f == Vector3.ZERO:
				continue
			if held_back.is_valid() and held_back.call(a[i], a[j], b[j], b[i], f):
				continue
			var c0: Vector3 = va[i] if va[i].dot(f) > CREASE else f
			var c1: Vector3 = va[j] if va[j].dot(f) > CREASE else f
			var c2: Vector3 = vb[j] if vb[j].dot(f) > CREASE else f
			var c3: Vector3 = vb[i] if vb[i].dot(f) > CREASE else f
			tri_smooth(st, a[i], a[j], b[j], c0, c1, c2)
			tri_smooth(st, a[i], b[j], b[i], c0, c2, c3)

## A fuselage's stations [z, half width, half height, centre height, power]
## with stations put between them along a smooth curve through them
## (Catmull-Rom), about every `step` metres: lofted straight from station to
## station a body is a run of cones, its outline kinked at every one.
static func smooth_sections(sections: Array, step := 0.8) -> Array:
	var n: int = sections.size()
	if n < 3:
		return sections
	var out: Array = []
	for i in n - 1:
		var p0: Array = sections[maxi(i - 1, 0)]
		var p1: Array = sections[i]
		var p2: Array = sections[i + 1]
		var p3: Array = sections[mini(i + 2, n - 1)]
		out.append(p1.duplicate())
		var dz: float = absf(float(p2[0]) - float(p1[0]))
		var k: int = clampi(ceili(dz / step), 1, 6)
		for m in range(1, k):
			var t: float = float(m) / float(k)
			var row: Array = []
			for c in 5:
				var v: float = _catmull(float(p0[c]), float(p1[c]), float(p2[c]), float(p3[c]), t)
				if c == 0:
					# along the body it is linear: stations stay in order
					v = lerpf(float(p1[0]), float(p2[0]), t)
				elif c == 1 or c == 2:
					# never thinner than the thinner of the two it is between
					v = maxf(v, minf(float(p1[c]), float(p2[c])) * 0.9)
				elif c == 4:
					v = clampf(v, minf(float(p1[c]), float(p2[c])), maxf(float(p1[c]), float(p2[c])))
				row.append(v)
			out.append(row)
	out.append((sections[n - 1] as Array).duplicate())
	return out

static func _catmull(p0: float, p1: float, p2: float, p3: float, t: float) -> float:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)

## Extrude a 2D planform into a slab. `poly` is in the (u, v) plane; `thick`
## holds one half-thickness per polygon vertex so wings can taper to the tip.
static func prism(st: SurfaceTool, poly: PackedVector2Array, u: Vector3, v: Vector3,
		ext: Vector3, thick: PackedFloat32Array, origin := Vector3.ZERO) -> void:
	var n := poly.size()
	var top := PackedVector3Array()
	var bot := PackedVector3Array()
	for i in n:
		var p := origin + u * poly[i].x + v * poly[i].y
		top.append(p + ext * thick[i])
		bot.append(p - ext * thick[i])
	# Which way the outline is wound, so an edge normal can be turned out of the
	# shape rather than away from a centroid that may not even be inside it.
	var area := 0.0
	for i in n:
		var j := (i + 1) % n
		area += poly[i].x * poly[j].y - poly[j].x * poly[i].y
	var turn := 1.0 if area >= 0.0 else -1.0
	for i in n:
		var j := (i + 1) % n
		var d := poly[j] - poly[i]
		var e := Vector2(d.y, -d.x) * turn
		if e.length_squared() < 1e-12:
			continue
		e = e.normalized()
		quad_n(st, top[i], top[j], bot[j], bot[i], (u * e.x + v * e.y).normalized())
	# and the two flat sides face along the thickness, by construction
	var up := ext.normalized()
	var idx := Geometry2D.triangulate_polygon(poly)
	if idx.is_empty():
		for i in range(1, n - 1):
			tri_n(st, top[0], top[i], top[i + 1], up)
			tri_n(st, bot[0], bot[i], bot[i + 1], -up)
	else:
		var k := 0
		while k < idx.size():
			tri_n(st, top[idx[k]], top[idx[k + 1]], top[idx[k + 2]], up)
			tri_n(st, bot[idx[k]], bot[idx[k + 1]], bot[idx[k + 2]], -up)
			k += 3

static func box(st: SurfaceTool, size: Vector3, at: Vector3) -> void:
	var h := size * 0.5
	var v := []
	for i in 8:
		v.append(at + Vector3(
			h.x * (1.0 if (i & 1) else -1.0),
			h.y * (1.0 if (i & 2) else -1.0),
			h.z * (1.0 if (i & 4) else -1.0)))
	var f := [[0,1,3,2],[4,5,7,6],[0,1,5,4],[2,3,7,6],[0,2,6,4],[1,3,7,5]]
	for q in f:
		quad(st, v[q[0]], v[q[1]], v[q[2]], v[q[3]], at)

## A tapered tube from `a` to `b`, capped: a mast, a tank on its end, an axle, a strut.
## (`cone`, below, only ever runs along z: what was meant to stand up lay on its side.)
static func rod(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, seg := 10) -> void:
	var ax: Vector3 = (b - a).normalized()
	var u: Vector3 = ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = ax.cross(u)
	var ra := PackedVector3Array()
	var rb := PackedVector3Array()
	for i in seg:
		var t: float = TAU * float(i) / float(seg)
		var d: Vector3 = u * cos(t) + v * sin(t)
		ra.append(a + d * r0)
		rb.append(b + d * r1)
	for i in seg:
		var j: int = (i + 1) % seg
		var t: float = TAU * (float(i) + 0.5) / float(seg)
		quad_n(st, ra[i], ra[j], rb[j], rb[i], u * cos(t) + v * sin(t))
	for i in range(1, seg - 1):
		tri_n(st, ra[0], ra[i], ra[i + 1], -ax)
		tri_n(st, rb[0], rb[i], rb[i + 1], ax)

## Tapered tube along -Z (nozzles, missile bodies, gear struts).
static func cone(st: SurfaceTool, r0: float, r1: float, z0: float, z1: float,
		at: Vector3, seg := 10, caps := true) -> void:
	var rings := [ring(r0, r0, 0.0, z0, 2.0, seg), ring(r1, r1, 0.0, z1, 2.0, seg)]
	for i in rings.size():
		var r: PackedVector3Array = rings[i]
		for k in r.size():
			r[k] = r[k] + at
		rings[i] = r
	loft(st, rings, at + Vector3(0, 0, (z0 + z1) * 0.5), caps, caps)

## The inside of the same tube, facing in: a cowling or a tailpipe open at
## an end is seen into, and an outer skin alone is one sided -- from the
## mouth you looked straight through its far wall.
static func cone_in(st: SurfaceTool, r0: float, r1: float, z0: float, z1: float,
		at: Vector3, seg := 10) -> void:
	var rings := [ring(r0, r0, 0.0, z0, 2.0, seg), ring(r1, r1, 0.0, z1, 2.0, seg)]
	for i in rings.size():
		var r: PackedVector3Array = rings[i]
		for k in r.size():
			r[k] = r[k] + at
		rings[i] = r
	loft(st, rings, at + Vector3(0, 0, (z0 + z1) * 0.5), false, false, true)

static var _shared := {}

## `mat`, but the same one every time it is asked for: for paint that nobody
## means to change afterwards. Things alike in the same one are drawn together.
static func shared(albedo: Color, rough := 0.55, metal := 0.25, emis := Color.BLACK) -> StandardMaterial3D:
	var key := [albedo, rough, metal, emis]
	if not _shared.has(key):
		_shared[key] = mat(albedo, rough, metal, emis)
	return _shared[key]

static var _once := {}

## What `make` makes, made the first time it is asked for and kept for good: the
## look of something that turns up in a fight and is gone again a moment later.
##
## The engine has one program between all the materials that are set up alike, and
## lets go of it with the last of them. A shell, a flare or a leak of petrol made
## itself a mesh and a material each time, and whichever was the only one of its
## kind just then had its program built all over again in the frame that made it:
## a millisecond or two of it at the best of times, and eighty at the worst.
static func once(what: StringName, make: Callable) -> Resource:
	var r: Resource = _once.get(what)
	if r == null:
		r = make.call()
		_once[what] = r
	return r

static var _tyres := {}

## A wheel, or anything else as plain: a cylinder about y, one mesh for all of
## its size there are.
static func tyre(r: float, wide: float, seg: int, paint: Material) -> MeshInstance3D:
	var key := Vector3(r, wide, seg)
	if not _tyres.has(key):
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = wide
		c.radial_segments = seg
		_tyres[key] = c
	var n := MeshInstance3D.new()
	n.mesh = _tyres[key]
	n.material_override = paint
	return n

static var _worn := {}

## `m` as it is after it has been through something: `dark` of its colour gone,
## `rough` rougher, and `bright` of what metal there was in it left. One for
## everything painted alike, and `m` itself if it is no paint.
static func worn(m: Material, dark: float, rough: float, bright := 1.0) -> Material:
	var key := [m, dark, rough, bright]
	if m == null or _worn.has(key):
		return _worn.get(key, m)
	var w: Material = m
	if m is StandardMaterial3D:
		var s := m.duplicate() as StandardMaterial3D
		s.albedo_color = s.albedo_color.darkened(dark)
		s.metallic *= bright
		s.roughness = minf(s.roughness + rough, 0.95)
		w = s
	elif m is ShaderMaterial:
		# the panelled paint, and a street thing's (`PropSkin`)
		for names: Array in [["base_col", "rough_v", "metal_v"], ["base", "rough", "metal"]]:
			var c: Variant = (m as ShaderMaterial).get_shader_parameter(names[0])
			if c is Color:
				var p := m.duplicate() as ShaderMaterial
				p.set_shader_parameter(names[0], (c as Color).darkened(dark))
				p.set_shader_parameter(names[1], minf(float(p.get_shader_parameter(names[1])) + rough, 0.95))
				p.set_shader_parameter(names[2], float(p.get_shader_parameter(names[2])) * bright)
				w = p
				break
	_worn[key] = w
	return w

## `m` with the paint burnt off it: what a wreck is left in.
static func burnt(m: Material) -> Material:
	return worn(m, 0.72, 1.0, 0.0)

static func mat(albedo: Color, rough := 0.55, metal := 0.25, emis := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	if emis != Color.BLACK:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = 2.0
	return m

static var _paint_shader: Shader = null
## What the panel lines and the mottling come to on average, as a shade of the
## colour under them: what is left of them from further off than they show.
const PANELLED_MEAN := 0.972

## Painted surface with procedural panel lines and mottling. Everything in this
## project is untextured geometry, so this is what stops large flat areas like a
## wing or a hull reading as a single dead colour.
static func panelled(base: Color, rough := 0.42, metal := 0.06, panel := 1.7) -> ShaderMaterial:
	if _paint_shader == null:
		_paint_shader = Shader.new()
		_paint_shader.code = """
shader_type spatial;
uniform vec4 base_col : source_color = vec4(0.5, 0.5, 0.55, 1.0);
uniform float rough_v = 0.42;
uniform float metal_v = 0.06;
uniform float panel_size = 1.7;
varying vec3 mpos;
varying vec3 mnorm;
float hash13(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}
void vertex() {
	mpos = VERTEX;
	mnorm = NORMAL;
}
void fragment() {
	// How much of a panel one pixel covers. Past a third of one its lines are
	// not lines but a crawl of dots, and past a hand's breadth neither is its
	// grain: from there on, the shade they come to and none of the working out.
	float px = max(length(dFdx(mpos)), length(dFdy(mpos)));
	float lined = 1.0 - smoothstep(0.08, 0.30, px / panel_size);
	float grained = 1.0 - smoothstep(0.05, 0.16, px);
	float line = 0.149;
	float m = 0.5;
	float f = 0.5;
	if (lined > 0.0) {
		// panel seams on a model space grid, weighted away from the face normal
		// so lines run along the surface instead of crawling over it
		vec3 g = abs(fract(mpos / panel_size) - 0.5);
		vec3 w = 1.0 - abs(normalize(mnorm));
		float seam = max(max(g.x * w.x, g.y * w.y), g.z * w.z);
		line = mix(line, smoothstep(0.42, 0.499, seam), lined);
		// coarse mottling and a fine grain so big surfaces are not dead flat
		m = mix(m, hash13(floor(mpos * 1.4)), lined);
	}
	if (grained > 0.0) {
		f = mix(f, hash13(floor(mpos * 9.0)), grained);
	}
	vec3 c = base_col.rgb * (1.0 - line * 0.17) * (0.93 + m * 0.10 + f * 0.035);
	ALBEDO = c;
	ROUGHNESS = clamp(rough_v + line * 0.18 + m * 0.06, 0.0, 1.0);
	METALLIC = metal_v;
}
"""
	var m := ShaderMaterial.new()
	m.shader = _paint_shader
	m.set_shader_parameter("base_col", base)
	m.set_shader_parameter("rough_v", rough)
	m.set_shader_parameter("metal_v", metal)
	m.set_shader_parameter("panel_size", panel)
	return m

## Under this across, a part of something is left out where nobody could make it
## out: an eyelid, a trigger, a door's handle.
const SMALL := 0.06

## The small parts of what is under `root` thinned out, once, when it has been
## made. Those under `SMALL` are not drawn from further off than they are a pixel
## through a six-power sight, and nothing under `shade` across throws a shadow of
## its own: it stands in, or on, something that throws a bigger one. A man across
## the street was fifty-four things to draw, and forty-five of them again into the
## sun's shadows, his eyelids among them.
static func thin(root: Node, shade := SMALL) -> void:
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var m := c as MeshInstance3D
		if m.mesh == null:
			continue
		var across: float = (m.transform * m.get_aabb()).get_longest_axis_size()
		if across < SMALL:
			m.visibility_range_end = across * 4000.0
		if across < shade:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func mi(mesh: Mesh, name := "Mesh") -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = name
	n.mesh = mesh
	return n

## Filling a multimesh from a packed buffer was tried and is much worse.
##
## `set_instance_transform` is a call across the Variant boundary per instance,
## and `MultiMesh.buffer` takes the whole lot in one -- twelve floats an
## instance, the same data. It reads like the obvious batching win and it is a
## large regression: measured, the nature scatter went from 22 ms to 333 and the
## street props from 225 to 287. Assembling the packed array element by element
## in script costs more than the calls it saves. Left written down so it is not
## tried again.
##
## Where the buffer comes from the native side ready made it does pay
## (`Undergrowth._batch`), but such a batch must have its physics interpolation
## off before it goes into the tree, and must not have one of its instances
## changed by itself afterwards: either has the engine read the whole of it
## back from the card, which is a wait of ten milliseconds and more.
