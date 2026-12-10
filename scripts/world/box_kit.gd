class_name BoxKit
extends RefCounted
## Building out of boxes, the way the ship is built (`CargoShip`), for
## anything else a mission puts down whole: a site's huts and walls and
## bunkers (`MissionSite`). Each box is drawn in a material, batched into one
## mesh a material, and -- if it is solid -- put in the field (`Obstacles`) for
## men, rounds and wheels.
##
## Coordinates are in `xf`'s frame: the site's middle on the levelled ground,
## y up from its floor, turned with it.

var xf := Transform3D.IDENTITY
var mats: Dictionary = {}
var boxes: Array = []
var ramps: Array = []
var _st: Dictionary = {}

const DOOR_W := 1.1
const DOOR_H := 2.15

func _init() -> void:
	mats["concrete"] = MeshKit.panelled(Color(0.52, 0.51, 0.48), 0.9, 0.0, 2.0)
	mats["block"] = MeshKit.panelled(Color(0.62, 0.58, 0.50), 0.9, 0.0, 0.8)
	mats["plaster"] = MeshKit.panelled(Color(0.74, 0.70, 0.60), 0.9, 0.0, 1.5)
	mats["brick"] = MeshKit.panelled(Color(0.45, 0.26, 0.20), 0.9, 0.0, 0.5)
	mats["rust"] = MeshKit.panelled(Color(0.40, 0.24, 0.15), 0.7, 0.4, 1.2)
	mats["steel"] = MeshKit.panelled(Color(0.30, 0.32, 0.33), 0.55, 0.5, 1.5)
	mats["dark"] = MeshKit.mat(Color(0.08, 0.09, 0.10), 0.5, 0.4)
	mats["wood"] = MeshKit.panelled(Color(0.42, 0.31, 0.19), 0.9, 0.0, 0.4)
	mats["plywood"] = MeshKit.panelled(Color(0.66, 0.55, 0.38), 0.9, 0.0, 1.2)
	mats["sand"] = MeshKit.panelled(Color(0.58, 0.52, 0.38), 1.0, 0.0, 0.35)
	mats["olive"] = MeshKit.panelled(Color(0.26, 0.30, 0.20), 0.65, 0.2, 0.8)
	mats["tin"] = MeshKit.panelled(Color(0.48, 0.50, 0.50), 0.5, 0.6, 0.6)
	mats["white"] = MeshKit.panelled(Color(0.82, 0.82, 0.79), 0.6, 0.1, 1.2)
	mats["red"] = MeshKit.panelled(Color(0.62, 0.12, 0.10), 0.6, 0.2, 1.0)
	mats["yellow"] = MeshKit.mat(Color(0.85, 0.66, 0.10), 0.6, 0.2)
	mats["seat"] = MeshKit.panelled(Color(0.16, 0.20, 0.32), 0.9, 0.0, 0.5)
	mats["carpet"] = MeshKit.panelled(Color(0.22, 0.22, 0.26), 1.0, 0.0, 0.5)
	mats["screen"] = MeshKit.mat(Color(0.05, 0.15, 0.10), 0.3, 0.0, Color(0.15, 0.85, 0.45))
	mats["red_lamp"] = MeshKit.mat(Color(0.3, 0.02, 0.02), 0.3, 0.0, Color(1.0, 0.08, 0.05))
	mats["lamp"] = MeshKit.mat(Color(0.5, 0.5, 0.45), 0.3, 0.0, Color(1.0, 0.95, 0.8))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.25, 0.35, 0.42, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.6
	mats["glass"] = glass

func w(x: float, y: float, z: float) -> Vector3:
	return xf * Vector3(x, y, z)

## A box drawn in `mat`, from corner to corner.
func vis(mat: String, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> void:
	if not _st.has(mat):
		_st[mat] = MeshKit.begin()
	var lo := Vector3(minf(x0, x1), minf(y0, y1), minf(z0, z1))
	var hi := Vector3(maxf(x0, x1), maxf(y0, y1), maxf(z0, z1))
	MeshKit.box(_st[mat], hi - lo, (lo + hi) * 0.5)

## The same, and solid. `soft` is cover a round goes through (sheet, ply).
func solid(mat: String, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> int:
	if mat != "":
		vis(mat, x0, y0, z0, x1, y1, z1)
	return hit(x0, y0, z0, x1, y1, z1)

func hit(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> int:
	var lo := Vector3(minf(x0, x1), minf(y0, y1), minf(z0, z1))
	var hi := Vector3(maxf(x0, x1), maxf(y0, y1), maxf(z0, z1))
	var mid := (lo + hi) * 0.5
	var id: int = Obstacles.add_box(w(mid.x, lo.y, mid.z), (hi.x - lo.x) * 0.5,
		hi.y - lo.y, (hi.z - lo.z) * 0.5, xf.basis.get_euler().y)
	boxes.append(id)
	return id

## A wall along z at `x` (or along x at `z`), with openings [middle, width,
## sill, head]: a door is [middle, DOOR_W, 0, DOOR_H]; a window glazed.
func wall_z(mat: String, x: float, z0: float, z1: float, y0: float, y1: float,
		gaps: Array = [], t := 0.25) -> void:
	_wall(mat, true, x, z0, z1, y0, y1, gaps, t)

func wall_x(mat: String, z: float, x0: float, x1: float, y0: float, y1: float,
		gaps: Array = [], t := 0.25) -> void:
	_wall(mat, false, z, x0, x1, y0, y1, gaps, t)

func _wall(mat: String, along_z: bool, at: float, u0: float, u1: float, y0: float, y1: float,
		gaps: Array, t: float) -> void:
	var sorted: Array = gaps.duplicate()
	sorted.sort_custom(func(a, b) -> bool: return float(a[0]) < float(b[0]))
	var u: float = u0
	for g in sorted:
		var g0: float = float(g[0]) - float(g[1]) * 0.5
		var g1: float = float(g[0]) + float(g[1]) * 0.5
		if g0 > u:
			_piece(mat, along_z, at, u, g0, y0, y1, t)
		if float(g[2]) > 0.01:
			_piece(mat, along_z, at, g0, g1, y0, y0 + float(g[2]), t)
		if y0 + float(g[3]) < y1 - 0.01:
			_piece(mat, along_z, at, g0, g1, y0 + float(g[3]), y1, t)
		if float(g[2]) > 0.01 and g.size() < 5:
			if along_z:
				vis("glass", at - 0.02, y0 + float(g[2]), g0, at + 0.02, y0 + float(g[3]), g1)
			else:
				vis("glass", g0, y0 + float(g[2]), at - 0.02, g1, y0 + float(g[3]), at + 0.02)
		u = g1
	if u < u1:
		_piece(mat, along_z, at, u, u1, y0, y1, t)

func _piece(mat: String, along_z: bool, at: float, u0: float, u1: float, y0: float,
		y1: float, t: float) -> void:
	if u1 - u0 < 0.02 or y1 - y0 < 0.02:
		return
	if along_z:
		solid(mat, at - t * 0.5, y0, u0, at + t * 0.5, y1, u1)
	else:
		solid(mat, u0, y0, at - t * 0.5, u1, y1, at + t * 0.5)

## A one-room building, `x0..x1` by `z0..z1`, walls `h` high and a flat roof,
## with doors and windows on each side: `doors` / `windows` are
## {"n": [u...], "s": [...], "e": [...], "w": [...]} (u along that side).
## A roof is not walked on: it is drawn, and stops rounds from above.
func hut(mat: String, x0: float, z0: float, x1: float, z1: float, h: float,
		doors: Dictionary = {}, windows: Dictionary = {}, roof := "concrete") -> void:
	for side in ["n", "s", "e", "w"]:
		var gaps: Array = []
		for u in doors.get(side, []):
			gaps.append([u, DOOR_W, 0.0, DOOR_H])
		for u in windows.get(side, []):
			gaps.append([u, 1.2, 1.0, 1.9, "open"])
		match side:
			"n":
				wall_x(mat, z0, x0, x1, 0.0, h, gaps)
			"s":
				wall_x(mat, z1, x0, x1, 0.0, h, gaps)
			"w":
				wall_z(mat, x0, z0 + 0.12, z1 - 0.12, 0.0, h, gaps)
			"e":
				wall_z(mat, x1, z0 + 0.12, z1 - 0.12, 0.0, h, gaps)
	vis(roof, x0 - 0.3, h, z0 - 0.3, x1 + 0.3, h + 0.25, z1 + 0.3)
	# not a box in the field: a man standing on top of a wall is not the job
	vis("concrete", x0 + 0.15, -0.05, z0 + 0.15, x1 - 0.15, 0.02, z1 - 0.15)

## Waist-high cover: sandbags, a low wall, a crate stack.
func low(mat: String, x0: float, z0: float, x1: float, z1: float, h := 1.05) -> int:
	return solid(mat, x0, 0.0, z0, x1, h, z1)

## A ring of sandbags round (cx, cz), open on the side facing `gap_dir`.
func sangar(cx: float, cz: float, r: float, gap_yaw: float) -> void:
	var n := 10
	for k in n:
		var a: float = TAU * (float(k) + 0.5) / float(n)
		if absf(wrapf(a - gap_yaw, -PI, PI)) < 0.45:
			continue
		var p := Vector2(cx + sin(a) * r, cz + cos(a) * r)
		var half: float = r * PI / float(n) * 0.95
		var along := Vector2(cos(a), -sin(a))
		var q0: Vector2 = p - along * half
		var q1: Vector2 = p + along * half
		turned("sand", q0, q1, 0.0, 1.1, 0.7)

## A box from `a` to `b` on the plan, `thick` wide, not square to the site.
func turned(mat: String, a: Vector2, b: Vector2, y0: float, y1: float, thick: float) -> int:
	var mid := (a + b) * 0.5
	var span: float = a.distance_to(b)
	var yaw: float = atan2(b.x - a.x, b.y - a.y) - PI * 0.5
	var id: int = Obstacles.add_box(w(mid.x, y0, mid.y), span * 0.5, y1 - y0, thick * 0.5,
		yaw + xf.basis.get_euler().y)
	boxes.append(id)
	if mat == "":
		return id
	if not _st.has(mat):
		_st[mat] = MeshKit.begin()
	var st: SurfaceTool = _st[mat]
	var dir := Vector3(b.x - a.x, 0.0, b.y - a.y).normalized()
	var side := Vector3(-dir.z, 0.0, dir.x) * thick * 0.5
	var p0 := Vector3(a.x, 0.0, a.y)
	var p1 := Vector3(b.x, 0.0, b.y)
	var c := Vector3(mid.x, (y0 + y1) * 0.5, mid.y)
	var v := [p0 - side + Vector3(0, y0, 0), p1 - side + Vector3(0, y0, 0),
		p1 + side + Vector3(0, y0, 0), p0 + side + Vector3(0, y0, 0),
		p0 - side + Vector3(0, y1, 0), p1 - side + Vector3(0, y1, 0),
		p1 + side + Vector3(0, y1, 0), p0 + side + Vector3(0, y1, 0)]
	for q in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		MeshKit.quad(st, v[q[0]], v[q[1]], v[q[2]], v[q[3]], c)
	return id

## A fence of posts and wire along a line: drawn, and solid to men (not to
## rounds: the field asks it as a box, and a round stopping on chain-link is
## the lesser wrong of the two).
func fence(a: Vector2, b: Vector2, h := 2.4, gaps: Array = []) -> void:
	var span: float = a.distance_to(b)
	var dir: Vector2 = (b - a) / maxf(span, 0.01)
	var u := 0.0
	var cuts: Array = gaps.duplicate()
	cuts.sort()
	cuts.append(span + 100.0)
	for g in cuts:
		var g0: float = minf(float(g) - 2.5, span)
		if g0 > u + 0.2:
			turned("", a + dir * u, a + dir * g0, 0.0, h, 0.12)
			var n: int = maxi(1, int((g0 - u) / 3.0))
			for k in n + 1:
				var p: Vector2 = a + dir * lerpf(u, g0, float(k) / float(n))
				vis("steel", p.x - 0.05, 0.0, p.y - 0.05, p.x + 0.05, h + 0.2, p.y + 0.05)
			var q0: Vector2 = a + dir * u
			var q1: Vector2 = a + dir * g0
			for y in [0.1, h * 0.5, h]:
				_bar(q0, q1, y)
			_mesh_panel(q0, q1, h)
		u = float(g) + 2.5
		if u >= span:
			break

func _bar(a: Vector2, b: Vector2, y: float) -> void:
	if not _st.has("steel"):
		_st["steel"] = MeshKit.begin()
	var mid := (a + b) * 0.5
	var d := Vector3(b.x - a.x, 0, b.y - a.y)
	var side := Vector3(-d.z, 0, d.x).normalized() * 0.02
	var p0 := Vector3(a.x, y, a.y)
	var p1 := Vector3(b.x, y, b.y)
	var up := Vector3(0, 0.04, 0)
	MeshKit.quad(_st["steel"], p0 - side, p1 - side, p1 - side + up, p0 - side + up, Vector3(mid.x, y, mid.y))
	MeshKit.quad(_st["steel"], p0 + side, p1 + side, p1 + side + up, p0 + side + up, Vector3(mid.x, y, mid.y))

func _mesh_panel(a: Vector2, b: Vector2, h: float) -> void:
	if not mats.has("wire"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.5, 0.52, 0.52, 0.32)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.metallic = 0.5
		mats["wire"] = m
	if not _st.has("wire"):
		_st["wire"] = MeshKit.begin()
	var mid := (a + b) * 0.5
	MeshKit.quad(_st["wire"], Vector3(a.x, 0.05, a.y), Vector3(b.x, 0.05, b.y),
		Vector3(b.x, h, b.y), Vector3(a.x, h, a.y), Vector3(mid.x, h * 0.5, mid.y) + Vector3(0.001, 0, 0))

## A stair up to a platform: a ramp to walk, steps to see.
func stair(a: Vector3, b: Vector3, half_w: float, mat := "concrete") -> void:
	var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
	var lo: Vector3 = a if a.y < b.y else b
	var hi: Vector3 = b if a.y < b.y else a
	ramp(a, b, half_w)
	var n: int = maxi(2, int(round((hi.y - lo.y) / 0.2)))
	for i in n:
		var p0: Vector3 = lo.lerp(hi, float(i) / float(n))
		var p1: Vector3 = lo.lerp(hi, float(i + 1) / float(n))
		if along_x:
			vis(mat, p0.x, lo.y, p0.z - half_w, p1.x, p1.y, p0.z + half_w)
		else:
			vis(mat, p0.x - half_w, lo.y, p0.z, p0.x + half_w, p1.y, p1.z)

## A sloping (or level) floor between `a` and `b`, along x or z, walked and
## not drawn (`Obstacles.add_ramp`).
func ramp(a: Vector3, b: Vector3, half_w: float) -> void:
	var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
	var a_near: bool = a.x < b.x if along_x else a.z < b.z
	# laid between its two ends where they are in the world: in a frame
	# tilted, as a ship stood on the planet's vertical is, a point up off
	# the floor is moved sideways as well as up, and the slope is laid
	# where its ends really are, along the line between them
	var near_w: Vector3 = w(a.x, a.y, a.z) if a_near else w(b.x, b.y, b.z)
	var far_w: Vector3 = w(b.x, b.y, b.z) if a_near else w(a.x, a.y, a.z)
	var d := Vector2(far_w.x - near_w.x, far_w.z - near_w.z)
	var mid: Vector3 = (near_w + far_w) * 0.5
	ramps.append(Obstacles.add_ramp(Vector3(mid.x, xf.origin.y, mid.z), atan2(d.x, d.y), half_w,
		d.length() * 0.5, near_w.y, far_w.y))

## Everything drawn so far, as meshes under `parent` (which stands at `xf`).
func commit(parent: Node3D, prefix: String) -> void:
	for k in _st:
		var mi := MeshKit.mi(MeshKit.finish(_st[k], mats[k]), "%s_%s" % [prefix, k])
		if k == "glass" or k == "wire":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
	_st.clear()

func free_all() -> void:
	for id in boxes:
		Obstacles.remove(int(id))
	for id in ramps:
		Obstacles.remove_ramp(int(id))
	boxes.clear()
	ramps.clear()
