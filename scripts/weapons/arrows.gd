class_name Arrows
## Arrows: one in flight is a `Tracer` dressed as an arrow, its streak put
## out and a shaft and fletching put on, pointing the way it goes. Where it
## stops, it stays: stood in the ground or the wall at the angle it came in,
## the newest `CAP` of them, in one batch.

const CAP := 120
static var _stuck: Array = []
static var _mm: MultiMeshInstance3D = null
static var _mesh: ArrayMesh = null

## The arrow's own shape along -Z, its point at the origin's front: a shaft,
## a head and three vanes.
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var shaft := MeshKit.begin()
	MeshKit.cone(shaft, 0.0040, 0.0040, 0.0, 0.72, Vector3.ZERO, 6)
	var head := MeshKit.begin()
	MeshKit.cone(head, 0.0004, 0.0075, -0.055, 0.0, Vector3.ZERO, 4)
	var vane := MeshKit.begin()
	for k in 3:
		var a: float = TAU * float(k) / 3.0
		var o := Vector3(cos(a), sin(a), 0.0)
		MeshKit.quad_n(vane, o * 0.004 + Vector3(0, 0, 0.60), o * 0.016 + Vector3(0, 0, 0.66),
			o * 0.016 + Vector3(0, 0, 0.70), o * 0.004 + Vector3(0, 0, 0.71), Vector3(-o.y, o.x, 0))
	var m := ArrayMesh.new()
	shaft.set_material(MeshKit.mat(Color(0.12, 0.12, 0.12), 0.4, 0.2))
	shaft.commit(m)
	head.set_material(MeshKit.mat(Color(0.55, 0.56, 0.58), 0.3, 0.8))
	head.commit(m)
	var vm := MeshKit.mat(Color(0.85, 0.25, 0.10), 0.7, 0.0)
	vm.cull_mode = BaseMaterial3D.CULL_DISABLED
	vane.set_material(vm)
	vane.commit(m)
	_mesh = m
	return m

## A round loosed from a bow: drawn as the arrow it is, and left where it
## stops.
static func dress(t: Tracer) -> void:
	for c in t.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visible = false
	# (but for the first few metres, if it did not set out from the bow)
	t.set_process(t._aside != Vector3.ZERO)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the point a little ahead of where the round is reckoned to be
	mi.position = Tracer.ARROW_AT
	t.add_child(mi)
	t.arrow = mi
	t.tree_exiting.connect(func() -> void:
		if t.ended_at != Vector3.INF and t.vel.length_squared() > 0.01:
			stick(t.get_tree().current_scene, t.ended_at, t.vel.normalized()))

## An arrow stood in whatever it hit at `at`, come in along `dir`: a third
## of it buried.
static func stick(world: Node, at: Vector3, dir: Vector3) -> void:
	if world == null:
		return
	var up_ref := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	var b := Basis.looking_at(dir, up_ref)
	_stuck.append(Transform3D(b, at + dir * 0.20))
	if _stuck.size() > CAP:
		_stuck.pop_front()
	if _mm == null or not is_instance_valid(_mm) or not _mm.is_inside_tree():
		_mm = MultiMeshInstance3D.new()
		_mm.name = "Arrows"
		_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mmesh := MultiMesh.new()
		mmesh.transform_format = MultiMesh.TRANSFORM_3D
		mmesh.mesh = mesh()
		_mm.multimesh = mmesh
		world.add_child(_mm)
	var mm: MultiMesh = _mm.multimesh
	mm.instance_count = _stuck.size()
	for i in _stuck.size():
		mm.set_instance_transform(i, _stuck[i])
