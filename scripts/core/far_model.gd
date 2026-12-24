class_name FarModel
extends RefCounted
## A machine as it is drawn from a long way off: a mesh or two in one paint, in
## place of the many it is built of.
##
## A Raptor is sixty-nine meshes in forty-one materials, and it was sixty-nine
## draws -- and as many again in every split of the sun's shadow it was in --
## with its seat, the linings of its bays and the hubs of its wheels, at five
## kilometres, where all of it together is three pixels. So below a size on the
## screen it is drawn as its far self: what shows of it from outside, merged
## into one mesh, coarsened to what can be told apart at that size, and coarser
## again the further off it goes, which the renderer picks for itself. Its
## colours are its corners' own and the material is the same one for every
## machine there is, so a line of parked aeroplanes or a column of tanks goes to
## the card as a handful of draws.
##
## The size is as it looks and not as far as it is (`Effects.px`): through a
## scope, or on a sensor pod's screen, something five kilometres off is near.
##
## What is hidden is taken off the layers the cameras and the sun look at. It is
## not made invisible: what of a machine shows -- a store that has gone, a leg
## that is up, a man in the seat -- is its own business all the while, and is
## as it should be on the frame it is drawn again.
##
## All of it is only a picture, and each machine's own: nothing about it goes
## over the network, and nothing that is shot at, heard or flown asks it.

## In pixels across: smaller than this, its far self (what it is given may say
## otherwise), and itself again at so many times that.
const BELOW := 75.0
## ...a vehicle, which is smaller, stands against the ground and is looked at
## from the ground: a tank past a hundred and thirty metres, a car past eighty.
const BELOW_VEHICLE := 48.0
const AGAIN := 1.22
## Each is looked at one frame in so many.
const SLICE := 8
## The grid its far self is laid on (`_on_grid`), in pixels at the size it is first
## drawn, how much coarser each level after that is and how many there are; how far
## off a level is taken to be, of its grid; and how thin a part may be and still be
## in it.
const GRID := 1.2
const STEP := 2.4
const STEPS := 4
const OUT_BY := 0.45
const THIN := 0.38

static var all: Array = []
static var _turn := 0
## How strong a glass the views were through when last looked (`tick`), and how
## many of the screen's own pixels go to one of the window's (`Effects.px` counts
## those, and the window is laid out nine hundred high however big it is).
static var _glass := 0.0
static var _fine := 1.0
## By kind: the mesh of each of its pieces, or null while they are being made.
static var _meshes := {}
static var _paint: ShaderMaterial = null

## What is measured, and what is hidden under it.
var root: Node3D = null
var kind := ""
var size := 10.0
var below := BELOW
## Drawn as its far self now.
var on := false
## Never to be: it has lost a piece, and its far self has not.
var held := false
## What each piece hangs on -- the hull, the turret, the gun -- and the nodes
## each goes by: it shows while half of them do (the legs that are down, the
## stores still on). A piece with none always does.
var frames: Array = []
var marks: Array = []
## Left alone: what goes on being worked and drawn at any distance.
var keep := {}
## The colour this one of them is painted, where the kind comes in several.
var coat := Color.WHITE
## Called as it is drawn whole again, to put its parts where they should be.
var woke := Callable()
## Burnt out: black all over.
var burnt := false:
	set(v):
		burnt = v
		for p in pieces:
			if is_instance_valid(p):
				(p as MeshInstance3D).set_instance_shader_parameter(&"burnt", 1.0 if v else 0.0)
var pieces: Array = []
var _hid: Array = []             # [what was taken off its layers, which they were]
var _own := {}                   # the parts of it that run scripts of their own
var _was: Mesh = null            # what it was drawn with, if it is the one mesh

# ------------------------------------------------------------------ made once
static func known(k: String) -> bool:
	return _meshes.has(k)

## Everything drawn under `n` as it stands, for `make`: [mesh, where it is in
## `n`'s frame, what it is painted with]. Not what is in `skip` -- nodes, or
## names -- nor anything under it.
static func gather(n: Node3D, skip := {}, xf := Transform3D.IDENTITY, into: Array = []) -> Array:
	for c in n.get_children():
		if not (c is Node3D) or not (c as Node3D).visible or skip.has(c) or skip.has(String(c.name)):
			continue
		var at: Transform3D = xf * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			into.append([(c as MeshInstance3D).mesh, at, (c as MeshInstance3D).material_override])
		gather(c, skip, at, into)
	return into

## Make the far self of `k` out of what was gathered for each of its pieces.
## Off the main thread; until it is ready everything of the kind is drawn whole.
## `paint_of`: the colour that is this one's alone, where they come in several --
## it is left out, and each puts in its own (`coat`). `smaller`: as for `watch`.
static func make(k: String, gathered: Array, paint_of := Color(0, 0, 0, 0), smaller := BELOW) -> void:
	if _meshes.has(k):
		return
	_meshes[k] = null
	var todo: Array = []
	for piece: Array in gathered:
		var parts: Array = []
		for p: Array in piece:
			var m: Mesh = p[0]
			for s in m.get_surface_count():
				var l: Array = _look_of(p[2] if p[2] != null else m.surface_get_material(s))
				if not l.is_empty():
					parts.append([MeshKit.arrays_of(m, s), p[1], l])
		todo.append(parts)
	WorkerThreadPool.add_task(_make.bind(k, todo, paint_of, GRID / smaller), false, "far model")

static func _make(k: String, todo: Array, paint_of: Color, grid: float) -> void:
	var pieces_of: Array = []
	var across := 1.0
	for parts: Array in todo:
		var a: Array = _merged(parts, paint_of)
		pieces_of.append(a)
		if not a.is_empty():
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var b := AABB(vs[0], Vector3.ZERO)
			for v in vs:
				b = b.expand(v)
			across = maxf(across, b.get_longest_axis_size())
	var out: Array = []
	for a: Array in pieces_of:
		out.append(_coarse(a, across * grid) if not a.is_empty() else [])
	_made.bind(k, out).call_deferred()

static func _made(k: String, out: Array) -> void:
	_meshes[k] = out.map(func(e: Array) -> Mesh:
		if e.is_empty() or (e[0] as Array).is_empty():
			return null
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0], [], e[1])
		return m)

## What a material comes to from far off: [its colour, how rough, how metal,
## whether the mesh has colours of its own]. Nothing at all for a flame, a glow
## or a disc of moving air, which are not surfaces.
static func _look_of(m: Material) -> Array:
	if m != null and m == StreetCars.cabin_material():
		return []                    # the inside of a car, behind dark glass
	if m is StandardMaterial3D:
		var s := m as StandardMaterial3D
		if s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED \
				or (s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and s.albedo_color.a < 0.3):
			return []
		var c: Color = s.albedo_color
		if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			# glass, with the dark of a cabin behind it and the sky on it
			c = c.darkened(0.4).lerp(Color(0.30, 0.34, 0.40), 0.35)
		return [c, s.roughness, s.metallic, s.vertex_color_use_as_albedo]
	if m is ShaderMaterial:
		var h := m as ShaderMaterial
		var base: Variant = h.get_shader_parameter("base_col")
		if base is Color:
			# (the shade its panel lines and its grain come to: `MeshKit.panelled`)
			return [(base as Color).srgb_to_linear() * MeshKit.PANELLED_MEAN, h.get_shader_parameter("rough_v"),
				h.get_shader_parameter("metal_v"), false, true]
		var tint: Variant = h.get_shader_parameter("tint")
		if tint is Vector3:
			var t: Vector3 = tint
			return [Color(t.x, t.y, t.z) * 0.18, 0.12, 0.3, false, true]
		var own: Variant = h.get_shader_parameter("vcol")
		if own is bool:
			return [h.get_shader_parameter("base"), h.get_shader_parameter("rough"),
				h.get_shader_parameter("metal"), own]
		if h.get_shader_parameter("plume_len") != null:
			return []
	return [Color(0.4, 0.4, 0.42), 0.8, 0.0, false]

static func _merged(parts: Array, paint_of: Color) -> Array:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for p: Array in parts:
		var a: Array = p[0]
		if a.is_empty() or not (a[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var xf: Transform3D = p[1]
		var l: Array = p[2]
		var at: int = vs.size()
		var v: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		vs.append_array(v)
		ns.append_array(Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO)
			* (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		var c: Color = l[0]
		if l.size() > 4:
			c = c.linear_to_srgb()       # worked out in light, kept as colours are
		var col := PackedColorArray()
		if bool(l[3]) and a[Mesh.ARRAY_COLOR] is PackedColorArray:
			col = (a[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
			for i in (col.size() if paint_of.a > 0.0 else 0):
				var q: Color = col[i]
				if absf(q.r - paint_of.r) + absf(q.g - paint_of.g) + absf(q.b - paint_of.b) < 0.02:
					col[i] = Color(1.0, 1.0, 1.0, 0.0)
		else:
			col.resize(v.size())
			col.fill(Color(c.r, c.g, c.b))
		cs.append_array(col)
		var how := PackedVector2Array()
		how.resize(v.size())
		how.fill(Vector2(float(l[1]), float(l[2])))
		uv.append_array(how)
		var ii: PackedInt32Array
		if a[Mesh.ARRAY_INDEX] is PackedInt32Array and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			ii = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
			for i in ii.size():
				ii[i] += at
		else:
			ii = PackedInt32Array(range(at, at + v.size()))
		if xf.basis.determinant() < 0.0:
			# mirrored: wound the other way
			for i in range(0, ii.size() - 2, 3):
				var t: int = ii[i]
				ii[i] = ii[i + 1]
				ii[i + 1] = t
		ix.append_array(ii)
	if vs.is_empty():
		return []
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vs
	out[Mesh.ARRAY_NORMAL] = ns
	out[Mesh.ARRAY_COLOR] = cs
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_INDEX] = ix
	return out

## Those triangles on a grid of `cell` metres, and on coarser ones for further off:
## [the mesh's arrays, its levels]. The renderer draws the coarsest that is out by
## no more than a pixel.
static func _coarse(a: Array, cell: float) -> Array:
	var st := SurfaceTool.new()
	st.create_from_arrays(a, Mesh.PRIMITIVE_TRIANGLES)
	st.deindex()
	st.index()
	a = st.commit_to_arrays()
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var whose: PackedInt32Array = _parts(a)
	var lo := vs.duplicate()
	var hi := vs.duplicate()
	for i in vs.size():
		var p: int = whose[i]
		lo[p] = lo[p].min(vs[i])
		hi[p] = hi[p].max(vs[i])
	# how far out each corner is, of the whole of it
	var b := AABB(vs[0], Vector3.ZERO)
	for v in vs:
		b = b.expand(v)
	var mid: Vector3 = b.get_center()
	var half: Vector3 = (b.size * 0.5).max(Vector3.ONE * 0.05)
	var out := PackedFloat32Array()
	out.resize(vs.size())
	for i in vs.size():
		out[i] = ((vs[i] - mid) / half).length_squared()
	var whole: Array = []
	var levels := {}
	var had := 0
	for k in STEPS:
		var c: float = cell * pow(STEP, k)
		var l: Array = _on_grid(a, whose, lo, hi, out, c)
		if l.is_empty():
			break
		var ix: PackedInt32Array = l[Mesh.ARRAY_INDEX]
		if whole.is_empty():
			whole = l
		elif ix.size() < had * 0.8:
			var on_from: int = (whole[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for i in ix.size():
				ix[i] += on_from
			for w in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
				var both: Variant = whole[w]
				both.append_array(l[w])
				whole[w] = both
			levels[c * OUT_BY] = ix
		else:
			continue
		had = ix.size()
	return [whole, levels]

## Which part each corner is of -- a box, a wheel, a wing: whatever is joined up by
## its triangles and all one colour -- by the first corner that is in it.
static func _parts(a: Array) -> PackedInt32Array:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var cs: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var up := PackedInt32Array()
	up.resize(vs.size())
	var first := {}
	for i in vs.size():
		var q := Vector3i((vs[i] * 500.0).round())
		up[i] = first.get_or_add(Vector4i(q.x, q.y, q.z, cs[i].to_rgba32()), i)
	for k in range(0, ix.size() - 2, 3):
		var t := Vector3i(ix[k], ix[k + 1], ix[k + 2])
		for w in 3:
			var i: int = t[w]
			while up[i] != i:
				up[i] = up[up[i]]
				i = up[i]
			t[w] = i
		var m: int = mini(t.x, mini(t.y, t.z))
		up[t.x] = m
		up[t.y] = m
		up[t.z] = m
	for i in up.size():
		var r: int = up[i]
		while up[r] != r:
			r = up[r]
		up[i] = r
	return up

## The corners that fall in the same square of a grid brought together, and what
## that leaves of the triangles between them.
##
## Each part has a grid of its own, from one side of it to the other, and is as
## long, as wide and as high afterwards as it was. On one grid for the whole of a
## machine a strip of trim on a door was drawn in the same plane as the door, and
## the two flickered; and the barrel of a gun, thinner than the grid, went
## altogether. They come together at the one of them that is furthest out, not at
## the middle of the square, where a wing's thin tip was as thick as its root; nor
## at the middle of them all, which drew a car's doors in behind the dark there is
## under them. What is too thin or too small to show goes.
static func _on_grid(a: Array, whose: PackedInt32Array, lo: PackedVector3Array, hi: PackedVector3Array,
		out: PackedFloat32Array, cell: float) -> Array:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var many: int = vs.size()
	var to := PackedInt32Array()     # the first of those each is brought together with
	to.resize(many)
	var best := PackedInt32Array()   # and, by that one, the furthest out of them
	best.resize(many)
	var step := PackedVector3Array()
	step.resize(many)
	var shows := PackedByteArray()
	shows.resize(many)
	var places := {}
	for i in many:
		var p: int = whose[i]
		if p == i:
			# (the first of its part, which comes before the rest of it)
			var e: Vector3 = hi[i] - lo[i]
			var big: float = maxf(e.x, maxf(e.y, e.z))
			var small: float = minf(e.x, minf(e.y, e.z))
			var mid: float = e.x + e.y + e.z - big - small
			shows[i] = 1 if mid > cell * THIN and big * mid > cell * cell * 0.5 else 0
			step[i] = Vector3(e.x / maxf(roundf(e.x / cell), 1.0), e.y / maxf(roundf(e.y / cell), 1.0),
				e.z / maxf(roundf(e.z / cell), 1.0)).max(Vector3.ONE * 1e-5)
		if shows[p] == 0:
			to[i] = -1
			continue
		var g: Vector3 = ((vs[i] - lo[p]) / step[p]).round()
		var f: int = places.get_or_add(Vector4i(int(g.x), int(g.y), int(g.z), p), i)
		to[i] = f
		if f == i or out[i] > out[best[f]] + 1e-6:
			best[f] = i
	# how far each part has drawn in at its sides, to be let out again
	var lo2 := PackedVector3Array()
	lo2.resize(many)
	lo2.fill(Vector3.INF)
	var hi2 := PackedVector3Array()
	hi2.resize(many)
	hi2.fill(-Vector3.INF)
	for i in many:
		if to[i] == i:
			var p: int = whose[i]
			lo2[p] = lo2[p].min(vs[best[i]])
			hi2[p] = hi2[p].max(vs[best[i]])
	var at := PackedVector3Array()
	at.resize(many)
	var facing := PackedVector3Array()
	facing.resize(many)
	for i in many:
		if to[i] < 0:
			continue
		var p: int = whose[i]
		at[i] = lo[p] + (vs[best[to[i]]] - lo2[p]) * (hi[p] - lo[p]) / (hi2[p] - lo2[p]).max(Vector3.ONE * 1e-5)
		var d: Vector3 = ns[i].snappedf(0.2)
		facing[i] = d.normalized() if d != Vector3.ZERO else ns[i]
	var left := PackedInt32Array()
	for k in range(0, ix.size() - 2, 3):
		var x: int = to[ix[k]]
		var y: int = to[ix[k + 1]]
		var z: int = to[ix[k + 2]]
		if x >= 0 and x != y and y != z and z != x:
			left.append(ix[k])
			left.append(ix[k + 1])
			left.append(ix[k + 2])
	if left.is_empty():
		return []
	var fewer: Array = a.duplicate()
	fewer[Mesh.ARRAY_VERTEX] = at
	fewer[Mesh.ARRAY_NORMAL] = facing
	fewer[Mesh.ARRAY_INDEX] = left
	var st := SurfaceTool.new()
	st.create_from_arrays(fewer, Mesh.PRIMITIVE_TRIANGLES)
	st.deindex()
	st.index()
	return st.commit_to_arrays()

## The one paint of everything far off: its corners' colours, and how rough and
## how metal in place of where on a picture. Where a corner's colour is clear
## through, the colour is that machine's own (`coat`).
static func paint() -> ShaderMaterial:
	if _paint == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
instance uniform float burnt = 0.0;
instance uniform vec4 coat : source_color = vec4(1.0);
void fragment() {
	vec3 c = COLOR.rgb;
	c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
	c = mix(coat.rgb, c, COLOR.a);
	ALBEDO = c * mix(1.0, 0.1, burnt);
	ROUGHNESS = mix(UV.x, 0.95, burnt);
	// over one it is no metal: it shines of itself, by so much (`FarMan`)
	METALLIC = UV.y * step(UV.y, 1.0) * (1.0 - burnt);
	EMISSION = c * max(UV.y - 1.0, 0.0);
}
"""
		_paint = ShaderMaterial.new()
		_paint.shader = sh
	return _paint

# ------------------------------------------------------------- one of the kind
## Watch `r`, one of `k`, `across` metres, whose pieces hang on `on_what`.
static func watch(r: Node3D, k: String, on_what: Array, across: float, smaller := BELOW) -> FarModel:
	var f := FarModel.new()
	f.root = r
	f.kind = k
	f.frames = on_what
	f.size = across
	f.below = smaller
	r.set_meta(&"far", f)
	for n in r.find_children("*", "", true, false):
		if n.get_script() != null:
			f._own[n] = true
	if r is MeshInstance3D:
		f._was = (r as MeshInstance3D).mesh
	all.append(f)
	return f

## A few of them, every frame -- and every one of them on the frame a sight goes
## up or a lens is racked in, or what it was put on would be seen to change.
## Whether what is looked through has just been racked up, on this frame or the
## last one: all at once, what was far off is not.
static func racked_up() -> bool:
	return _racked >= Engine.get_process_frames() - 1

static var _racked := -2

static func tick() -> void:
	var glass: float = Effects.magnified()
	var some: int = ceili(float(all.size()) / SLICE)
	if glass > _glass * 1.15:
		some = all.size()
		_racked = Engine.get_process_frames()
	_glass = glass
	var win: Window = (Engine.get_main_loop() as SceneTree).root
	_fine = maxf(float(win.size.y) / maxf(win.get_visible_rect().size.y, 1.0), 0.1)
	for _k in some:
		if all.is_empty():
			return
		_turn = (_turn + 1) % all.size()
		var f: FarModel = all[_turn]
		if not is_instance_valid(f.root) or f.root.is_queued_for_deletion():
			all[_turn] = all.back()
			all.pop_back()
		elif f.root.is_inside_tree():
			f.look()

func look() -> void:
	if _was != null and (root as MeshInstance3D).mesh != _was:
		# crumpled, or burnt out: it is not what it was made from
		hold()
	var px: float = Effects.px(root.global_position, size) * _fine
	if on:
		if held or px > below * AGAIN:
			near()
		else:
			_shown()
	elif not held and px < below and root.is_visible_in_tree():
		far()

func far() -> void:
	var made: Variant = _meshes.get(kind)
	if on or held or made == null:
		return
	if root.get_viewport() != root.get_tree().root:
		held = true                  # stood on a turntable, under a lens of its own
		return
	if pieces.is_empty():
		for i in (made as Array).size():
			var m: Mesh = made[i]
			if m == null or i >= frames.size() or not is_instance_valid(frames[i]):
				continue
			var mi := MeshKit.mi(m, "Far")
			mi.material_override = paint()
			mi.set_instance_shader_parameter(&"coat", coat)
			mi.set_meta(&"piece", i)
			(frames[i] as Node3D).add_child(mi)
			pieces.append(mi)
		burnt = burnt
	on = true
	_hide(root)
	_shown()

## Drawn whole again.
func near() -> void:
	if not on:
		return
	on = false
	for h: Array in _hid:
		if is_instance_valid(h[0]):
			(h[0] as VisualInstance3D).layers = h[1]
	_hid.clear()
	for p in pieces:
		if is_instance_valid(p):
			(p as Node3D).visible = false
	if woke.is_valid():
		woke.call()

## Whole from now on.
func hold() -> void:
	held = true
	near()

## `n` is about to come off whatever it is on, if that is watched: to be drawn
## as itself again, first, wherever it goes.
static func part(n: Node) -> void:
	var at: Node = n
	while at != null:
		if at.has_meta(&"far"):
			(at.get_meta(&"far") as FarModel).shed(n)
			return
		at = at.get_parent()

## `n` is about to come off it: what hangs on that goes with it no longer.
func shed(n: Node) -> void:
	near()
	for p in pieces.duplicate():
		if not is_instance_valid(p) or n == p or n.is_ancestor_of(p):
			pieces.erase(p)
			if is_instance_valid(p):
				(p as Node).queue_free()
	for i in frames.size():
		if is_instance_valid(frames[i]) and (frames[i] == n or n.is_ancestor_of(frames[i])):
			frames[i] = null

func _shown() -> void:
	for p in pieces:
		if not is_instance_valid(p):
			continue
		var i: int = (p as Node).get_meta(&"piece")
		var by: Array = marks[i] if i < marks.size() else []
		var n := 0
		for m in by:
			if is_instance_valid(m) and (m as Node3D).visible:
				n += 1
		(p as Node3D).visible = by.is_empty() or n * 2 >= by.size()

## Not what is only aboard it: a man in the hold, a car lashed down in it, a
## charge stuck on its side run scripts, and are looked after by those.
func _hide(n: Node) -> void:
	if n == root and n is MeshInstance3D:
		_hid.append([n, (n as MeshInstance3D).layers])
		(n as MeshInstance3D).layers = 0
	for c in n.get_children():
		if keep.has(c) or pieces.has(c) or (c.get_script() != null and not _own.has(c)):
			continue
		if c is MeshInstance3D and (c as MeshInstance3D).layers != 0:
			_hid.append([c, (c as MeshInstance3D).layers])
			(c as MeshInstance3D).layers = 0
		_hide(c)
