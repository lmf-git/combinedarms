class_name BuildMode
extends Control
## Putting things up in survival (`Builds`), on foot.
##
## The build key puts the weapon down and an outline where the piece would go:
## green where it can, red where it cannot, and why. Walls go on the lines
## between the squares of a three-metre grid and turn with R; floors,
## foundations and stairs go in the squares; anything from the street goes on
## the town's own two-metre grid and turns an eighth at a time. Aim at the
## ground, at a floor, or at the top of a wall to build on it.
##
##   wheel        the next or last piece on the shelf
##   1 2 3        the shelf: STRUCTURE, STREET, FURNITURE
##   R            turn it
##   T            what it is made of -- or, for a street piece, whose style
##   G            its colour
##   left click   put it up
##   right click  take down one of your own
##   build key    put the weapon back up

const ACCENT := Color(0.62, 0.92, 1.0)
const DIM := Color(0.6, 0.7, 0.8)
const OK_COL := Color(0.35, 1.0, 0.45, 0.32)
const BAD_COL := Color(1.0, 0.3, 0.25, 0.32)

var land: ZombieLand = null
var on := false
var shelf := 0
var pick := 0
var turn := 0
var mat := 0
var colour := 0
var style := 0
var _ghost: Node3D = null
var _ghost_of := ""
var _ghost_mat: StandardMaterial3D = null
## Where the piece would go: [origin, yaw], or empty when aimed at nothing.
var _target: Array = []
var _aim_at := Vector3.INF
var _why := ""
var _cool := 0.0
var _panel: PanelContainer
var _title: Label
var _line: Label
var _keys: Label
var _swatch: ColorRect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.08, 0.82)
	sb.border_color = Color(ACCENT, 0.4)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(12.0)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.position.y -= 120.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	_swatch = ColorRect.new()
	_swatch.custom_minimum_size = Vector2(18, 18)
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_swatch)
	_title = _label(20, ACCENT)
	top.add_child(_title)
	_line = _label(14, Color(0.9, 0.95, 1.0))
	v.add_child(_line)
	_keys = _label(12, DIM)
	v.add_child(_keys)
	_panel.visible = false
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost_mat.no_depth_test = false
	_ghost_mat.albedo_color = OK_COL

func _label(px: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _exit_tree() -> void:
	_switch(false)

# ------------------------------------------------------------------ state
func _shelf_list() -> Array:
	var out: Array = []
	for p in BuildCatalog.PIECES:
		if int(p[2]) == shelf:
			out.append(p)
	return out

func current() -> String:
	var l := _shelf_list()
	if l.is_empty():
		return ""
	pick = posmod(pick, l.size())
	return String(l[pick][0])

func _walker() -> Walker:
	if land == null or land.world == null:
		return null
	var w: Variant = land.world.walker
	return w as Walker if is_instance_valid(w) else null

func _can() -> bool:
	var w := _walker()
	return w != null and land.world.on_foot and not w.dead and not Sim.menu_open \
		and land._awaiting < 0.0 and not land.server_only

func _switch(want: bool) -> void:
	on = want
	_panel.visible = on
	var w := _walker()
	if w != null:
		w.building = on
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.visible = on and not _target.is_empty()
	if on:
		Sim.report("BUILD — wheel picks, R turns, T material, G colour, click to put up, right click to take down", Sim.Ev.INFO)

func _process(delta: float) -> void:
	if land == null:
		return
	_cool = maxf(_cool - delta, 0.0)
	var can := _can()
	if can and Sim.tapped(&"build"):
		_switch(not on)
	elif on and not can:
		_switch(false)
	if not on:
		return
	_aim()
	_draw_ghost()
	_text()

# ------------------------------------------------------------------ aiming
## Down the line of sight to the first thing it meets within reach -- the
## ground, a floor, a wall -- and what stands there, snapped to the grid.
func _aim() -> void:
	_target = []
	_aim_at = Vector3.INF
	var cam := get_viewport().get_camera_3d()
	var w := _walker()
	if cam == null or w == null:
		return
	var from: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_transform.basis.z
	var hit := Vector3.INF
	var step := 0.12
	var n: int = int(Builds.REACH / step)
	for i in n:
		var p: Vector3 = from + dir * (step * float(i + 1))
		if p.y <= Sim.height_at(p.x, p.z):
			hit = p
			break
		if Obstacles.hit(p, 0.0) >= 0:
			hit = p - dir * step
			break
	if hit == Vector3.INF:
		var far: Vector3 = from + dir * Builds.REACH
		hit = Vector3(far.x, Sim.height_at(far.x, far.z), far.z)
	_aim_at = hit
	var y: float = maxf(Sim.height_at(hit.x, hit.z), Obstacles.floor_under(hit.x, hit.z, hit.y + 0.1))
	var k := current()
	var sn: Array = BuildCatalog.snap(k, Vector3(hit.x, y, hit.z), turn)
	_target = sn
	var o: Vector3 = sn[0]
	if Vector2(o.x - w.global_position.x, o.z - w.global_position.z).length() > Builds.REACH:
		_why = "too far away"
	else:
		_why = land.builds.why_not(k, o, float(sn[1]))

func _draw_ghost() -> void:
	var k := current()
	if _ghost == null or not is_instance_valid(_ghost) or _ghost_of != k:
		if _ghost != null and is_instance_valid(_ghost):
			_ghost.queue_free()
		_ghost = Node3D.new()
		_ghost.name = "BuildGhost"
		land.world.add_child(_ghost)
		for e in BuildCatalog.outline(k):
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = (e[0] as Vector3) + Vector3(0.02, 0.02, 0.02)
			bm.material = _ghost_mat
			mi.mesh = bm
			mi.position = e[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_ghost.add_child(mi)
		_ghost_of = k
	_ghost.visible = not _target.is_empty()
	if _target.is_empty():
		return
	_ghost.global_transform = Transform3D(Basis(Vector3.UP, float(_target[1])), _target[0])
	_ghost_mat.albedo_color = OK_COL if _why == "" else BAD_COL

func _text() -> void:
	var k := current()
	var pc: Array = BuildCatalog.piece(k)
	var l := _shelf_list()
	var nxt: String = String(l[posmod(pick + 1, l.size())][1]) if l.size() > 1 else ""
	var prv: String = String(l[posmod(pick - 1, l.size())][1]) if l.size() > 1 else ""
	_title.text = "BUILD — %s   ‹ %s  |  %s ›" % [String(pc[1]) if not pc.is_empty() else "",
		prv, nxt]
	var made_of := ""
	if BuildCatalog.is_structure(k):
		made_of = String(BuildCatalog.MATERIALS[posmod(mat, BuildCatalog.MATERIALS.size())][0])
	else:
		made_of = "%s style" % String(BuildCatalog.STYLES[posmod(style, BuildCatalog.STYLES.size())]).to_upper()
	_swatch.color = BuildCatalog.COLOURS[posmod(colour, BuildCatalog.COLOURS.size())]
	var mine := land.builds.count_of(Builds.my_tag())
	var cap := "" if ServerConfig.build_limit <= 0 else " of %d" % ServerConfig.build_limit
	_line.text = "%s  ·  %s  ·  %s   —   %d built%s" % [BuildCatalog.SHELVES[shelf], made_of,
		"ready" if _why == "" else "can't: " + _why, mine, cap]
	_keys.text = "WHEEL piece   1/2/3 shelf   R turn   T %s   G colour   LMB build   RMB take down yours   %s done" % [
		"material" if BuildCatalog.is_structure(k) else "style", Sim.keys.label(&"build", "I")]

# ------------------------------------------------------------------ input
func _unhandled_input(e: InputEvent) -> void:
	if not on or Sim.menu_open:
		return
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		var mb := e as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_place()
			MOUSE_BUTTON_RIGHT:
				_take_down()
			MOUSE_BUTTON_WHEEL_UP:
				pick -= 1
			MOUSE_BUTTON_WHEEL_DOWN:
				pick += 1
			_:
				return
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		match (e as InputEventKey).physical_keycode:
			KEY_R:
				turn += 1
			KEY_T:
				if BuildCatalog.is_structure(current()):
					mat = posmod(mat + 1, BuildCatalog.MATERIALS.size())
				else:
					style = posmod(style + 1, BuildCatalog.STYLES.size())
			KEY_G:
				colour = posmod(colour + 1, BuildCatalog.COLOURS.size())
			KEY_1:
				shelf = 0
				pick = 0
			KEY_2:
				shelf = 1
				pick = 0
			KEY_3:
				shelf = 2
				pick = 0
			_:
				return
		get_viewport().set_input_as_handled()

func _place() -> void:
	if _cool > 0.0 or _target.is_empty():
		return
	if _why != "":
		Sim.report("can't build: " + _why, Sim.Ev.INFO)
		return
	_cool = 0.2
	var why: String = land.builds.request(current(), _target[0], float(_target[1]), mat, colour, style)
	if why != "":
		Sim.report("can't build: " + why, Sim.Ev.INFO)
		return
	Sfx.play_ui(get_tree().current_scene, "clink", -10.0, 0.8)

func _take_down() -> void:
	if _cool > 0.0 or _aim_at == Vector3.INF:
		return
	_cool = 0.2
	var id: int = land.builds.piece_at(_aim_at, 2.2)
	if id < 0:
		Sim.report("nothing built there", Sim.Ev.INFO)
		return
	var why: String = land.builds.request_remove(id)
	if why != "":
		Sim.report(why, Sim.Ev.INFO)
