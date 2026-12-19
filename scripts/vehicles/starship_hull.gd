class_name StarshipHull
extends RefCounted
## The outside of the starship, and the same shape again as a question: is this
## point inside the hull? A round from outside is stopped by the skin that is
## drawn, not by a box or a ball round it.
##
## Round the decks in `StarshipDecks`, and cut away where they show: no skin
## over the bridge, which has its own house on top of the hull, and none under
## the tail where the cargo ramp shuts.

## The body: z, half width, half height, the height of its middle, and how
## square it is.
const BODY := [
	[-88.0, 0.8, 0.5, 0.6, 2.0], [-80.0, 4.8, 1.6, 0.8, 2.2], [-68.0, 9.5, 2.9, 1.0, 2.4],
	[-52.6, 13.5, 3.8, 1.2, 2.6], [-36.0, 17.0, 4.4, 1.5, 2.8], [-23.9, 19.2, 5.7, 2.7, 2.8],
	[-10.0, 21.0, 6.4, 3.4, 2.8], [8.0, 22.0, 6.8, 3.7, 2.8], [50.0, 22.0, 6.8, 3.7, 2.8], [62.0, 19.0, 6.2, 3.5, 2.8],
]
const TAIL_END := 78.0
## The house the bridge is in: half its width, where it starts and ends, how
## far down into the hull it goes and how high it stands.
const HOUSE_X := 7.6
const HOUSE_Z0 := -52.6
const HOUSE_Z1 := -23.9
const HOUSE_Y0 := 3.0
const HOUSE_TOP := 8.9
const NACELLE_X := 44.0
const NACELLE_Y := 4.0

static func _cr(a: float, b: float, c: float, d: float, t: float) -> float:
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t
		+ (3.0 * b - a - 3.0 * c + d) * t * t * t)

## The body's section at `z`: [half width, half height, middle, power].
static func section(z: float) -> Array:
	if z > StarshipDecks.STERN:
		var t: float = clampf((z - StarshipDecks.STERN) / (TAIL_END - StarshipDecks.STERN), 0.0, 1.0)
		return [lerpf(8.6, 7.4, t), lerpf(5.6, 4.4, t), lerpf(3.8, 4.8, t), 5.0]
	var n: int = BODY.size()
	for i in n - 1:
		if z <= float(BODY[i + 1][0]) or i == n - 2:
			var a: Array = BODY[maxi(i - 1, 0)]
			var b: Array = BODY[i]
			var c: Array = BODY[i + 1]
			var d: Array = BODY[mini(i + 2, n - 1)]
			var t: float = clampf((z - float(b[0])) / (float(c[0]) - float(b[0])), 0.0, 1.0)
			var out: Array = []
			for k in range(1, 5):
				out.append(clampf(_cr(a[k], b[k], c[k], d[k], t), minf(b[k], c[k]), maxf(b[k], c[k])))
			return out
	return [1.0, 1.0, 0.0, 2.0]

## How high the underside of the tail is at `z`: the line the shut ramp lies on.
static func tail_floor(z: float) -> float:
	return (z - StarshipDecks.STERN) * tan(StarshipDecks.shut_angle())

## Inside the ship's outer shape (its own frame): the body, the bridge house,
## the wings and the nacelles. Not whether there is a room there.
static func inside(p: Vector3) -> bool:
	if absf(p.x) > 50.0 or p.y < -4.0 or p.y > 20.0 or p.z < -88.0 or p.z > TAIL_END:
		return false
	if absf(p.x) < HOUSE_X and p.y > HOUSE_Y0 and p.y < HOUSE_TOP and p.z > HOUSE_Z0 and p.z < HOUSE_Z1:
		return true
	var s: Array = section(p.z)
	var u: float = absf(p.x) / float(s[0])
	var v: float = absf(p.y - float(s[2])) / float(s[1])
	if u < 1.0 and v < 1.0 and pow(u, float(s[3])) + pow(v, float(s[3])) < 1.0 \
			and (p.z <= StarshipDecks.STERN or p.y > tail_floor(p.z)):
		return true
	var ax: float = absf(p.x)
	if p.z > -12.0 and p.z < 60.0:
		var rad: float = lerpf(2.0, 5.0, clampf((p.z + 12.0) / 12.0, 0.0, 1.0))
		if Vector2(ax - NACELLE_X, p.y - NACELLE_Y).length() < rad:
			return true
	if ax > 16.0 and ax < NACELLE_X and absf(p.y - NACELLE_Y) < 0.8:
		var t: float = (ax - 16.0) / (NACELLE_X - 16.0)
		return p.z > lerpf(-18.0, 12.0, t) and p.z < lerpf(50.0, 46.0, t)
	return false

## A section as a loop of points, the same number and the same order all the
## way down the ship: across the top from port to starboard and back along the
## bottom. Two lines of them run straight fore and aft -- at the sides of the
## bridge house on top, and of the ramp underneath -- for the holes to be cut
## along.
const OUT_N := 6
const IN_N := 4
static func _loop(z: float, s: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var hw: float = s[0]
	for side in 2:
		var f: float = HOUSE_X if side == 0 else StarshipDecks.RAMP_HALF
		if hw < f * 1.12:
			f = hw * 0.6
		var xs := PackedFloat32Array()
		for i in OUT_N:
			var t: float = float(i) / float(OUT_N)
			xs.append(-lerpf(f, hw, cos(t * PI * 0.5)))
		for i in IN_N:
			xs.append(lerpf(-f, f, float(i) / float(IN_N)))
		for i in OUT_N:
			xs.append(lerpf(f, hw, 1.0 - cos(float(i) / float(OUT_N) * PI * 0.5)))
		var up: float = 1.0 if side == 0 else -1.0
		for x in xs:
			var xx: float = x * up
			var h: float = pow(maxf(1.0 - pow(clampf(absf(x) / hw, 0.0, 1.0), float(s[3])), 0.0), 1.0 / float(s[3]))
			var y: float = float(s[2]) + up * float(s[1]) * h
			if z > StarshipDecks.STERN:
				y = maxf(y, tail_floor(z))
			out.append(Vector3(xx, y, z))
	return out

static func _normal(p: Vector3, s: Array) -> Vector3:
	var u: float = p.x / float(s[0])
	var v: float = (p.y - float(s[2])) / float(s[1])
	var k: float = float(s[3]) - 1.0
	var n := Vector3(signf(u) * pow(absf(u), k) / float(s[0]), signf(v) * pow(absf(v), k) / float(s[1]), 0.0)
	return n.normalized() if n.length_squared() > 1e-12 else Vector3.UP

## Builds it. Returns {"root", "engine" (the glowing material), "legs" (the
## gear: {"struts": [pivot nodes], "doors": [[hinge, closed angle, side], ...]})}.
static func build(hull: Material) -> Dictionary:
	var dark := MeshKit.panelled(Color(0.17, 0.18, 0.21), 0.5, 0.4, 2.4)
	var trim := MeshKit.mat(Color(0.62, 0.20, 0.12), 0.5, 0.2)
	var glow := MeshKit.mat(Color(0.35, 0.75, 1.0), 0.2, 0.0, Color(0.6, 1.6, 3.2))
	var root := Node3D.new()
	root.name = "Hull"
	var st := MeshKit.begin()
	_skin(st)
	_house(st)
	_tail_inside(st)
	root.add_child(MeshKit.mi(MeshKit.finish(st, hull), "Body"))
	# the wings, out to the nacelles, and the fins over the stern
	var wg := MeshKit.begin()
	for sx in [-1.0, 1.0]:
		MeshKit.prism(wg, PackedVector2Array([Vector2(sx * 16.0, -18.0), Vector2(sx * NACELLE_X, 12.0),
			Vector2(sx * NACELLE_X, 46.0), Vector2(sx * 16.0, 50.0)]), Vector3(1, 0, 0), Vector3(0, 0, 1),
			Vector3(0, 1, 0), PackedFloat32Array([1.1, 0.6, 0.6, 1.1]), Vector3(0, NACELLE_Y, 0))
		MeshKit.prism(wg, PackedVector2Array([Vector2(30.0, 7.0), Vector2(60.0, 7.0), Vector2(64.0, 19.0),
			Vector2(52.0, 19.0)]), Vector3(0, 0, 1), Vector3(sx * 0.26, 1, 0).normalized(),
			Vector3(1, sx * -0.26, 0).normalized(), PackedFloat32Array([0.5, 0.5, 0.2, 0.2]), Vector3(sx * 11.5, 0, 0))
	root.add_child(MeshKit.mi(MeshKit.finish(wg, hull), "Wings"))
	var nc := MeshKit.begin()
	var gl := MeshKit.begin()
	var band := MeshKit.begin()
	for sx in [-1.0, 1.0]:
		var c := Vector3(sx * NACELLE_X, NACELLE_Y, 0)
		MeshKit.cone(nc, 2.0, 5.0, -12.0, 0.0, c, 20)
		MeshKit.cone(nc, 5.0, 5.0, 0.0, 50.0, c, 20, false)
		MeshKit.cone(nc, 5.0, 4.0, 50.0, 60.0, c, 20)
		MeshKit.cone(gl, 3.4, 3.4, 60.0, 60.15, c, 20)
		MeshKit.cone(gl, 1.5, 1.5, -12.2, -12.0, c, 16)
		for e in [-1.0, 1.0]:
			MeshKit.box(gl, Vector3(0.3, 0.8, 40.0), c + Vector3(e * 5.0, 0, 26.0))
		MeshKit.cone(band, 5.06, 5.06, 3.0, 5.0, c, 20, false)
		# the main engines, one each side of the ramp
		var m := Vector3(sx * 14.0, 3.4, 0)
		MeshKit.cone(nc, 2.6, 3.4, 61.6, 67.0, m, 20, false)
		MeshKit.cone_in(nc, 2.4, 3.3, 62.4, 67.0, m, 20)
		MeshKit.cone(gl, 2.4, 2.4, 62.3, 62.5, m, 20)
		# a red band either side of the bridge house
		MeshKit.box(band, Vector3(0.06, 0.35, 26.0), Vector3(sx * (HOUSE_X + 0.03), 8.35, -38.0))
	root.add_child(MeshKit.mi(MeshKit.finish(nc, dark), "Nacelles"))
	root.add_child(MeshKit.mi(MeshKit.finish(gl, glow), "Glow"))
	root.add_child(MeshKit.mi(MeshKit.finish(band, trim), "Trim"))
	var gs := MeshKit.begin()
	for w in StarshipDecks.WINDOWS:
		var a := Vector3(w[1], w[3], w[5])
		var b := Vector3(w[2], w[4], w[6])
		var sz: Vector3 = b - a
		var at: Vector3 = (a + b) * 0.5
		if sz.z < 1.0:
			sz.z = 0.03
			at.z = a.z + 0.12
		else:
			sz.x = 0.03
			at.x = signf(at.x) * (HOUSE_X - 0.12)
		MeshKit.box(gs, sz, at)
	var pane: MeshInstance3D = MeshKit.mi(MeshKit.finish(gs, _glass()), "Glass")
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pane)
	var legs := _gear(root, dark)
	return {"root": root, "engine": glow, "legs": legs}

static func _glass() -> StandardMaterial3D:
	var m: StandardMaterial3D = FlightDeck.clear_glass(Color(0.55, 0.75, 0.9))
	m.albedo_color.a = 0.10
	m.rim_enabled = false
	# no lamp hanging in the middle of the view: it was the ceiling's own,
	# mirrored in the pane
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m

static func _skin(st: SurfaceTool) -> void:
	var zs: Array = [-88.0, -84.0, -80.0, -74.0, -68.0, -60.0, HOUSE_Z0, -44.0, -36.0, -30.0, HOUSE_Z1, -16.0, -8.0,
		2.0, 14.0, 32.0, 50.0, 56.0, StarshipDecks.STERN, StarshipDecks.STERN + 0.001, 66.0, 71.0,
		StarshipDecks.STERN + StarshipDecks.RAMP_LEN * cos(StarshipDecks.shut_angle()), TAIL_END]
	var loops: Array = []
	var secs: Array = []
	for z in zs:
		secs.append(section(z))
		loops.append(_loop(z, secs[-1]))
	var n: int = (loops[0] as PackedVector3Array).size()
	@warning_ignore("integer_division")
	var top_n: int = n / 2
	for i in zs.size() - 1:
		var a: PackedVector3Array = loops[i]
		var b: PackedVector3Array = loops[i + 1]
		var mid: float = (float(zs[i]) + float(zs[i + 1])) * 0.5
		for j in n:
			var k: int = (j + 1) % n
			var inner_top: bool = j >= OUT_N and j < OUT_N + IN_N
			var inner_bot: bool = j >= top_n + OUT_N and j < top_n + OUT_N + IN_N
			if inner_top and mid > HOUSE_Z0 and mid < HOUSE_Z1:
				continue
			if inner_bot and mid > StarshipDecks.STERN + 0.01 and i < zs.size() - 2:
				continue
			var f: Vector3 = (b[k] - a[j]).cross(b[j] - a[k])
			if f.length_squared() < 1e-9:
				continue
			f = f.normalized()
			# the stern, square across between the hull and the tail
			if absf(float(zs[i + 1]) - float(zs[i])) < 0.01:
				MeshKit.quad_n(st, a[j], a[k], b[k], b[j], Vector3.BACK)
				continue
			var mp: Vector3 = (a[j] + a[k] + b[j] + b[k]) * 0.25
			var s: Array = section(mp.z)
			# out from the middle -- but the underside of the tail slopes up
			# past the middle of it, and looks down all the way
			var under: bool = mp.z > StarshipDecks.STERN and j >= top_n and absf(f.y) > 0.3
			if f.y > 0.0 if under else f.dot(mp - Vector3(0, float(s[2]), mp.z)) < 0.0:
				f = -f
			var flat: float = sqrt(maxf(1.0 - f.z * f.z, 0.0))
			var ns: Array = []
			for e in [[a[j], secs[i]], [a[k], secs[i]], [b[k], secs[i + 1]], [b[j], secs[i + 1]]]:
				var vn: Vector3 = _normal(e[0], e[1]) * flat + Vector3(0, 0, f.z)
				ns.append(vn.normalized() if vn.dot(f) > 0.6 and not under else f)
			if j >= top_n and _near_well(a[j], a[k], b[k], b[j]):
				_holed_quad(st, [a[j], a[k], b[k], b[j]], ns)
				continue
			MeshKit.tri_smooth(st, a[j], a[k], b[k], ns[0], ns[1], ns[2])
			MeshKit.tri_smooth(st, a[j], b[k], b[j], ns[0], ns[2], ns[3])
	# the tail's blunt end
	var last: PackedVector3Array = loops[-1]
	var c := Vector3.ZERO
	for p in last:
		c += p / float(n)
	for j in n:
		MeshKit.tri_n(st, last[j], last[(j + 1) % n], c, Vector3.BACK)

## The house the bridge is in, with the windows cut through it, and a brow
## over the ones in front.
static func _house(st: SurfaceTool) -> void:
	for sx in [-1.0, 1.0]:
		_cut_wall(st, 0, sx * HOUSE_X, sx, HOUSE_Y0, HOUSE_TOP, HOUSE_Z0, HOUSE_Z1)
	_cut_wall(st, 2, HOUSE_Z0, -1.0, -HOUSE_X, HOUSE_X, HOUSE_Y0, HOUSE_TOP)
	MeshKit.quad_n(st, Vector3(-HOUSE_X, HOUSE_Y0, HOUSE_Z1), Vector3(HOUSE_X, HOUSE_Y0, HOUSE_Z1),
		Vector3(HOUSE_X, HOUSE_TOP, HOUSE_Z1), Vector3(-HOUSE_X, HOUSE_TOP, HOUSE_Z1), Vector3.BACK)
	MeshKit.quad_n(st, Vector3(-HOUSE_X, HOUSE_TOP, HOUSE_Z0), Vector3(HOUSE_X, HOUSE_TOP, HOUSE_Z0),
		Vector3(HOUSE_X, HOUSE_TOP, HOUSE_Z1), Vector3(-HOUSE_X, HOUSE_TOP, HOUSE_Z1), Vector3.UP)
	MeshKit.prism(st, PackedVector2Array([Vector2(-HOUSE_X, HOUSE_Z0 - 1.1), Vector2(HOUSE_X, HOUSE_Z0 - 1.1),
		Vector2(HOUSE_X - 1.6, HOUSE_Z1 - 1.0), Vector2(-HOUSE_X + 1.6, HOUSE_Z1 - 1.0)]), Vector3.RIGHT, Vector3.BACK,
		Vector3.UP, PackedFloat32Array([0.16, 0.16, 0.55, 0.55]), Vector3(0, HOUSE_TOP + 0.05, 0))

static func _cut_wall(st: SurfaceTool, ax: int, at: float, out: float, u0: float, u1: float, v0: float, v1: float) -> void:
	var u: int = (ax + 1) % 3
	var v: int = (ax + 2) % 3
	var lims: Array = [[u, u0, u1], [v, v0, v1]]
	var cuts: Array = []
	for l in lims:
		var c := PackedFloat32Array([l[1], l[2]])
		for w in StarshipDecks.WINDOWS:
			for e in 2:
				var x: float = float(w[1 + int(l[0]) * 2 + e])
				if x > float(l[1]) + 0.001 and x < float(l[2]) - 0.001 and not c.has(x):
					c.append(x)
		c.sort()
		cuts.append(c)
	var n := Vector3.ZERO
	n[ax] = out
	var us: PackedFloat32Array = cuts[0]
	var vs: PackedFloat32Array = cuts[1]
	for i in us.size() - 1:
		for j in vs.size() - 1:
			var m := Vector3.ZERO
			m[ax] = at - out * 0.05
			m[u] = (us[i] + us[i + 1]) * 0.5
			m[v] = (vs[j] + vs[j + 1]) * 0.5
			var hole := false
			for w in StarshipDecks.WINDOWS:
				hole = hole or StarshipDecks._in(w, m)
			if hole:
				continue
			var q: Array = []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var p := Vector3.ZERO
				p[ax] = at
				p[u] = us[c[0]]
				p[v] = vs[c[1]]
				q.append(p)
			MeshKit.quad_n(st, q[0], q[1], q[2], q[3], n)

## Up inside the tail, over the ramp: its sides and its roof.
static func _tail_inside(st: SurfaceTool) -> void:
	var x: float = StarshipDecks.RAMP_HALF
	var y: float = StarshipDecks.WELL_TOP
	var z0: float = StarshipDecks.STERN
	var z1: float = z0 + StarshipDecks.RAMP_LEN * cos(StarshipDecks.shut_angle())
	for sx in [-1.0, 1.0]:
		MeshKit.tri_n(st, Vector3(sx * x, 0, z0), Vector3(sx * x, y, z1), Vector3(sx * x, y, z0), Vector3(-sx, 0, 0))
	MeshKit.quad_n(st, Vector3(-x, y, z0), Vector3(x, y, z0), Vector3(x, y, z1), Vector3(-x, y, z1), Vector3.DOWN)

# ---------------------------------------------------------------------- gear
## The four legs: where each strut hinges (x, z) in the ship's frame. Each
## folds forward, wheels first, into a well cut in the belly, and two doors
## shut over it.
const GEAR := [Vector2(-13.0, 46.0), Vector2(13.0, 46.0), Vector2(-10.0, -24.0), Vector2(10.0, -24.0)]
## The hinge's height, the strut from it to the axle, and the wheels.
const GEAR_PIVOT_Y := -1.2
const WHEEL_R := 0.8
const STRUT := 6.25 - 1.2 - WHEEL_R
## A well, about its leg's hinge: half its width, and how far it runs fore and
## aft of the hinge. The strut lies forward, so most of it is ahead.
const WELL_HALF := 1.35
const WELL_FORE := 5.5
const WELL_AFT := 0.7
## How high the roof of a well is: under the cargo deck.
const WELL_ROOF := -0.35

## The belly's height under (x, z).
static func belly_y(x: float, z: float) -> float:
	var s: Array = section(z)
	var h: float = pow(maxf(1.0 - pow(clampf(absf(x) / float(s[0]), 0.0, 1.0), float(s[3])), 0.0),
		1.0 / float(s[3]))
	return float(s[2]) - float(s[1]) * h

## A well's opening, in the belly's plan (x, z).
static func well_rect(g: Vector2) -> Rect2:
	return Rect2(g.x - WELL_HALF, g.y - WELL_FORE, WELL_HALF * 2.0, WELL_FORE + WELL_AFT)

static func _in_well(x: float, z: float) -> bool:
	for g in GEAR:
		if well_rect(g).has_point(Vector2(x, z)):
			return true
	return false

static func _near_well(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> bool:
	var r := Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z)).expand(
		Vector2(c.x, c.z)).expand(Vector2(d.x, d.z))
	for g in GEAR:
		if r.intersects(well_rect(g).grow(0.1)):
			return true
	return false

## A quad of the belly with the wells left out of it: cut into cells a few
## hand's breadths across, and the cells over a well not drawn. The doors are
## a little bigger than the wells and cover what is ragged at the edge.
static func _holed_quad(st: SurfaceTool, q: Array, ns: Array) -> void:
	var a: Vector3 = q[0]
	var b: Vector3 = q[1]
	var c: Vector3 = q[2]
	var d: Vector3 = q[3]
	var nu: int = clampi(ceili(maxf(a.distance_to(b), d.distance_to(c)) / 0.3), 1, 80)
	var nv: int = clampi(ceili(maxf(a.distance_to(d), b.distance_to(c)) / 0.3), 1, 120)
	var at := func(u: float, v: float) -> Vector3:
		return a.lerp(b, u).lerp(d.lerp(c, u), v)
	var nat := func(u: float, v: float) -> Vector3:
		return ((ns[0] as Vector3).lerp(ns[1], u).lerp((ns[3] as Vector3).lerp(ns[2], u), v)).normalized()
	for i in nu:
		for k in nv:
			var u0: float = float(i) / float(nu)
			var u1: float = float(i + 1) / float(nu)
			var v0: float = float(k) / float(nv)
			var v1: float = float(k + 1) / float(nv)
			var m: Vector3 = at.call((u0 + u1) * 0.5, (v0 + v1) * 0.5)
			if _in_well(m.x, m.z):
				continue
			var p00: Vector3 = at.call(u0, v0)
			var p10: Vector3 = at.call(u1, v0)
			var p11: Vector3 = at.call(u1, v1)
			var p01: Vector3 = at.call(u0, v1)
			MeshKit.tri_smooth(st, p00, p10, p11, nat.call(u0, v0), nat.call(u1, v0), nat.call(u1, v1))
			MeshKit.tri_smooth(st, p00, p11, p01, nat.call(u0, v0), nat.call(u1, v1), nat.call(u0, v1))

## The wells, their legs and their doors, hung on `root`.
static func _gear(root: Node3D, dark: Material) -> Dictionary:
	var lining := StandardMaterial3D.new()
	lining.albedo_color = Color(0.11, 0.12, 0.13)
	lining.roughness = 0.8
	lining.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wl := MeshKit.begin()
	for g in GEAR:
		var r: Rect2 = well_rect(g)
		var x0: float = r.position.x
		var x1: float = r.end.x
		var z0: float = r.position.y
		var z1: float = r.end.y
		var y := WELL_ROOF
		# the roof, and the walls down to the skin, which slopes under them
		MeshKit.quad_n(wl, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.DOWN)
		var lo := func(x: float, z: float) -> float:
			return belly_y(x, z) - 0.05
		for z in [z0, z1]:
			MeshKit.quad_n(wl, Vector3(x0, lo.call(x0, z), z), Vector3(x1, lo.call(x1, z), z),
				Vector3(x1, y, z), Vector3(x0, y, z), Vector3(0, 0, 1.0 if z == z0 else -1.0))
		for x in [x0, x1]:
			MeshKit.quad_n(wl, Vector3(x, lo.call(x, z0), z0), Vector3(x, lo.call(x, z1), z1),
				Vector3(x, y, z1), Vector3(x, y, z0), Vector3(1.0 if x == x0 else -1.0, 0, 0))
	root.add_child(MeshKit.mi(MeshKit.finish(wl, lining), "Wells"))
	var legs := Node3D.new()
	legs.name = "Legs"
	root.add_child(legs)
	var struts: Array = []
	var doors: Array = []
	var tyre := MeshKit.mat(Color(0.06, 0.06, 0.06), 0.9, 0.0)
	var hub := MeshKit.mat(Color(0.55, 0.56, 0.58), 0.4, 0.7)
	for g in GEAR:
		var pv := Node3D.new()
		pv.name = "Strut"
		pv.position = Vector3(g.x, GEAR_PIVOT_Y, g.y)
		legs.add_child(pv)
		var sm := MeshKit.begin()
		# the oleo, the torque link and the axle
		MeshKit.box(sm, Vector3(0.45, STRUT * 0.55, 0.45), Vector3(0, -STRUT * 0.275, 0))
		MeshKit.box(sm, Vector3(0.3, STRUT * 0.5, 0.3), Vector3(0, -STRUT * 0.72, 0))
		MeshKit.box(sm, Vector3(0.12, STRUT * 0.35, 0.5), Vector3(0, -STRUT * 0.6, 0.25))
		MeshKit.box(sm, Vector3(1.9, 0.2, 0.2), Vector3(0, -STRUT, 0))
		pv.add_child(MeshKit.mi(MeshKit.finish(sm, dark), "Oleo"))
		# two wheels on the axle, turned to roll fore and aft
		var wm := MeshKit.begin()
		var hb := MeshKit.begin()
		for sx in [-0.62, 0.62]:
			MeshKit.cone(wm, WHEEL_R, WHEEL_R, -0.22, 0.22, Vector3(0, 0, 0), 18)
			MeshKit.cone(hb, WHEEL_R * 0.5, WHEEL_R * 0.5, -0.24, 0.24, Vector3.ZERO, 12)
			var w := Node3D.new()
			w.position = Vector3(sx, -STRUT, 0)
			w.rotation.y = PI * 0.5
			pv.add_child(w)
			w.add_child(MeshKit.mi(MeshKit.finish(wm, tyre), "Tyre"))
			w.add_child(MeshKit.mi(MeshKit.finish(hb, hub), "Hub"))
			wm = MeshKit.begin()
			hb = MeshKit.begin()
		struts.append(pv)
		# the doors, hinged along the well's long sides, a little bigger than it
		var r: Rect2 = well_rect(g)
		var zc: float = r.get_center().y
		var dl: float = r.size.y + 0.5
		var dw: float = WELL_HALF + 0.2
		for side in [-1.0, 1.0]:
			var hx: float = g.x + side * (WELL_HALF + 0.2)
			var hy: float = belly_y(hx, zc) - 0.04
			var cy: float = belly_y(g.x, zc) - 0.04
			var hn := Node3D.new()
			hn.name = "Door"
			hn.position = Vector3(hx, hy, zc)
			legs.add_child(hn)
			var dm := MeshKit.begin()
			MeshKit.box(dm, Vector3(dw, 0.1, dl), Vector3(-side * dw * 0.5, -0.05, 0))
			hn.add_child(MeshKit.mi(MeshKit.finish(dm, dark), "Panel"))
			# shut, the panel lies along the belly from the hinge to the middle
			var shut: float = atan2(cy - hy, dw) * -side
			hn.rotation.z = shut
			doors.append([hn, shut, side])
	return {"node": legs, "struts": struts, "doors": doors}
