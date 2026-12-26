class_name Rehearsal
extends Node3D
## One of everything that is first drawn in the middle of a fight, hung up out
## of sight while the world is being made.
##
## The card needs a program for every kind of thing it draws, and the engine
## has it made the first time one is drawn, on the frame that draws it. Until
## the machine has kept a copy that can be a long time: the first tower to come
## down stopped the picture for a second and a half, the first ground cut round
## a crater for a sixth of one, and every first shell, first flash and first
## drop of blood for its few hundredths. But what is only *there*, hidden, has
## its programs made for it in the background, in case it is shown. So: one of
## each is there for a few seconds, and none of them is ever shown.
##
## A new material belongs in here if what wears it turns up in play and not at
## the start of it. It has to be on the same kind of mesh as the real thing --
## the program is for the pair of them: how the points are laid out, whether
## there are many drawn at once -- and if the real thing makes itself a new
## material each time, one has to be kept (`_keep`; or it is made with
## `MeshKit.once`), because the engine throws a program away with the last
## material that used it.

## How long they hang, once there is a picture being drawn at all: it is the
## drawing that has the programs made.
const SECS := 10.0

static var _keep: Array[Resource] = []

var _t := 0.0
var _stage: Node3D

static func hang(world: Node, ground: Terrain) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var r := Rehearsal.new()
	r.name = "Rehearsal"
	r.visible = false
	r.process_mode = Node.PROCESS_MODE_ALWAYS
	world.add_child(r)
	r._stage = Node3D.new()
	# nothing on it moves, grows, runs out or goes off
	r._stage.process_mode = Node.PROCESS_MODE_DISABLED
	r.add_child(r._stage)
	r._ground(ground)
	r._buildings()
	r._bursts()
	r._rounds()
	r._smoke()
	r._men()

func _process(delta: float) -> void:
	if get_viewport().disable_3d:
		return
	_t += delta
	if _t >= SECS:
		queue_free()

## `mesh` in `mat`, and whether it throws a shadow: that is another program.
func _put(mesh: Mesh, mat: Material, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(mi)
	return mi

## A triangle laid out with what is named: normals always.
static func _scrap(also: Array) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.FORWARD])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	for what: int in also:
		match what:
			Mesh.ARRAY_TANGENT:
				arr[what] = PackedFloat32Array([0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1])
			Mesh.ARRAY_COLOR:
				arr[what] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
			Mesh.ARRAY_INDEX:
				arr[what] = PackedInt32Array([0, 1, 2])
			_:
				arr[what] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Ground with a hole cut in it, the crater in the hole, and both of them while
## they are thinning out from under somebody on the way up to orbit.
func _ground(t: Terrain) -> void:
	for n: Variant in t._live.values():
		if is_instance_valid(n):
			_put((n as MeshInstance3D).mesh, t._holed, true)
			break
	var patch := _scrap([Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX])
	_put(patch, t._mat, true)
	_put(patch, t._holed, true)

## A tower on its way down and what it goes to, a wall with a crack in it, a pane, a cloud of dust.
func _buildings() -> void:
	var block: MultiMeshInstance3D = BuildingShell.block_drawn(Vector3.ONE, Color())
	block.material_override = Facade.falling_material()
	_stage.add_child(block)
	_put(_scrap([Mesh.ARRAY_TEX_UV]), BuildingShell._cracks())
	for office in [false, true]:
		_put(Glass._window_mesh(true, 1.0, 1.0), Glass.material(office))
	# and what stands along the roads
	for what: String in ["paint", "concrete", "lit"]:
		_put(_scrap([Mesh.ARRAY_COLOR]), WaysideMeshes.look(what), true)
	CollapseDust._setup()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = CollapseDust._mesh
	mm.instance_count = 1
	var puffs := MultiMeshInstance3D.new()
	puffs.multimesh = mm
	puffs.material_override = CollapseDust._mat
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(puffs)
	var bits: MultiMesh = mm.duplicate()
	bits.mesh = Breakage._plate_mesh()
	var broken := MultiMeshInstance3D.new()
	broken.multimesh = bits
	broken.material_override = Breakage.look()
	_stage.add_child(broken)

## Guns, shells, bombs, and the biggest of them.
func _bursts() -> void:
	var f: Dictionary = Effects.flash_res()
	_put(f["core"], f["core_m"])
	_put(f["flame"], f["flame_m"])
	_put(f["ring"], f["ring_m"])
	var t: Dictionary = Effects.tracer_res()
	_put(t["head"], t["head_m"])
	for dusty in [false, true]:
		var b := Effects.Boom.new()
		b.lit = false
		b.dusty = dusty
		_stage.add_child(b)
		_keep.append(b._mat)
	_stage.add_child(Shockwave.new())
	_stage.add_child(Flame.new())
	_stage.add_child(NukeBall.new())
	Effects._hole_texture(true)
	Effects._hole_texture(false)

## What is fired and dropped, and what a tanker of petrol comes to.
func _rounds() -> void:
	for m: Mesh in [GunShell.ball(), GunShell.motor(), GunShell.throat(), Firearm.Rocket.burn(),
			Decoys.Flare.look(), CruiseMissile.burn(), Effects.emp_shell()]:
		_put(m, null)
	for kind: String in ["law", "rpg", "gl"]:
		for p: Array in Firearm.Rocket.look_of(kind):
			_put(p[0], null, true)
	for kind: String in ["frag"] + Grenade.LOBS:
		_put(Grenade.look(kind), null, true)
	_put(Killstreaks.warhead(false), null, true)
	for m: Mesh in [Quadcopter.rotor(), Quadcopter._shell(), Quadcopter._lamp(true), Quadcopter._lamp(false)]:
		_put(m, null)
	_put(Walker.canopy(), null, true)
	_put(_scrap([Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]), CarWreck.burnt_paint(), true)
	# these are moved by a program of their own, thrown away the same way
	for p: GPUParticles3D in [TankerLoad._stream(1.0), TankerLoad.Fireball._puffs(20.0, 4, 1.0, 1.0,
			Vector2.ONE, 30.0, 0.0, 0.5, true)]:
		_keep.append(p.process_material)
		_stage.add_child(p)

## What burns, and what it leaves in the air.
func _smoke() -> void:
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.mesh = Puffs.quad()
	one.instance_count = 1
	for look: StringName in Puffs.LOOKS:
		var some := MultiMeshInstance3D.new()
		some.multimesh = one
		some.material_override = Puffs.paint(look)
		some.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(some)
	_stage.add_child(SmokeScreen.new())
	_put(SmokeScreen._mesh, SmokeScreen._mat, true)

## What a man hit by any of it comes to.
func _men() -> void:
	# whoever is a street away, and every machine that is (`FarMan`, `FarModel`)
	_put(_scrap([Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]), FarModel.paint(), true)
	var spray := Effects.Spray.new()
	spray.setup(Vector3.UP, 1, 1.0)
	_stage.add_child(spray)
	_stage.add_child(Effects.Pool.new())
	Insides.shapes()
	var red := Effects.bit_mat(Color(0.42, 0.03, 0.04))
	for m: Mesh in [Effects.unit_lump(), Effects.unit_box(), Effects.unit_case()]:
		_put(m, red, true)
	for kind: String in ["entry", "exit", "pepper", "blast"]:
		for v in 3:
			Wounds.texture(kind, v)
