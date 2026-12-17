class_name CharacterScreen
extends Control
## Who you are: every trait of a `Look` on one screen, the figure turning
## beside it as you change them. RANDOMISE rolls somebody new; SAVE keeps
## them as yours (`Look.save`) for every figure the player is drawn as.
## Opened from the main menu.

signal closed()

var look: Dictionary = {}
var _fig: Pilot = null
var _pivot: Node3D
var _cam: Camera3D
var _vp: SubViewport
var _rows: VBoxContainer
var _dirty := true
var _spin := 0.0
var _face_view := false
var _as_soldier := false
var _drag := false
## Rebuilding the controls after a roll must not count as changing them.
var _filling := false

const ENUMS := [
	["Hair", "hair_style", Look.DEFAULT, Anatomy.HAIRSTYLES],
	["Facial hair", "beard", Look.DEFAULT, Anatomy.BEARDS],
	["Top", "top", Look.DEFAULT, Look.TOPS],
	["Bottom", "bottom", Look.DEFAULT, Look.BOTTOMS],
	["Shoes", "shoes", Look.DEFAULT, Look.SHOES],
	["Hat", "hat", Look.DEFAULT, Look.HATS],
	["Left arm", "arm_l", Look.DEFAULT, Look.ARMS],
	["Right arm", "arm_r", Look.DEFAULT, Look.ARMS],
	["Left leg", "leg_l", Look.DEFAULT, Look.LEGS],
	["Right leg", "leg_r", Look.DEFAULT, Look.LEGS],
]
const SLIDERS := [
	["Height", "height", 0.88, 1.10], ["Girth", "bulk", 0.88, 1.12], ["Fat", "fat", 0.0, 1.0],
	["Muscle", "mus", 0.0, 1.0], ["Hunched back", "hunch", 0.0, 1.0],
	["Nose", "nose", 0.6, 1.5], ["Jaw", "jaw", 0.8, 1.15], ["Brow ridge", "brow", 0.4, 1.6],
	["Cheekbones", "cheek", 0.5, 1.5], ["Lips", "lips", 0.6, 1.5], ["Chin", "chin", 0.5, 1.5],
	["Ears", "ears", 0.8, 1.3], ["Eyebrows", "brow_thick", 0.3, 2.0],
]
const COLOURS := [
	["Skin", "skin", Look.SKINS], ["Eyes", "eyes", Look.EYES], ["Hair colour", "hair_col", Look.HAIR],
	["Top colour", "top_col", Look.CLOTH], ["Jacket colour", "jacket_col", Look.CLOTH],
	["Bottom colour", "bottom_col", Look.CLOTH + Look.DENIM],
	["Shoe colour", "shoe_col", [Color(0.85, 0.85, 0.82), Color(0.10, 0.09, 0.08), Color(0.35, 0.24, 0.15),
		Color(0.55, 0.12, 0.10), Color(0.20, 0.30, 0.55)]],
	["Tie colour", "tie_col", Look.CLOTH], ["Hat colour", "hat_col", Look.CLOTH],
]
const TOGGLES := [
	["Woman", "female"], ["Tie", "tie"], ["Belt", "belt"], ["Holster", "holster"], ["Watch", "watch"],
	["Necklace", "necklace"], ["Earrings", "earrings"], ["Glasses", "glasses"], ["One of the dead", "dead"],
]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	look = Look.mine().duplicate()
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.09, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var split := HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_FULL_RECT)
	split.offset_left = 24
	split.offset_top = 20
	split.offset_right = -24
	split.offset_bottom = -20
	split.add_theme_constant_override("separation", 20)
	add_child(split)

	# the traits, down the left
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(460, 0)
	split.add_child(left)
	var title := Label.new()
	title.text = "CHARACTER"
	title.add_theme_font_size_override("font_size", 30)
	left.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	left.add_child(btns)
	_button(btns, "RANDOMISE", func() -> void: _roll(false))
	_button(btns, "RANDOM DEAD", func() -> void: _roll(true))
	_button(btns, "SAVE", func() -> void:
		Look.save(look)
		_close())
	_button(btns, "BACK", _close)

	# the figure, on the right
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.gui_input.connect(_view_input)
	# over the view, the keys are the camera's, not the list's
	view.mouse_entered.connect(func() -> void:
		var fo: Control = get_viewport().gui_get_focus_owner()
		if fo != null:
			fo.release_focus())
	right.add_child(view)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	view.add_child(_vp)
	_stage()
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 8)
	right.add_child(under)
	_button(under, "FACE / BODY", func() -> void:
		_face_view = not _face_view
		_frame())
	_button(under, "CIVVIES / UNIFORM", func() -> void:
		_as_soldier = not _as_soldier
		_dirty = true)
	var hint := Label.new()
	hint.text = "drag / arrows to look round · wheel, pinch or +/- to zoom · shift+arrows up and down"
	hint.add_theme_color_override("font_color", Color(0.55, 0.6, 0.66))
	under.add_child(hint)
	_fill()

func _button(parent: Control, t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(f)
	parent.add_child(b)
	return b

## A lit stage with a floor, a camera, and a turntable for him to stand on.
func _stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.20, 0.22, 0.26)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.58, 0.65)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.6, -0.5, 0)
	key.light_energy = 1.3
	key.shadow_enabled = true
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-0.3, 2.6, 0)
	rim.light_energy = 0.6
	rim.light_color = Color(0.8, 0.85, 1.0)
	_vp.add_child(rim)
	var floor_mi := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.9
	disc.bottom_radius = 0.9
	disc.height = 0.04
	floor_mi.mesh = disc
	floor_mi.position.y = -0.02
	floor_mi.material_override = MeshKit.mat(Color(0.30, 0.31, 0.33), 0.9, 0.0)
	_vp.add_child(floor_mi)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 32.0
	_cam.near = 0.05
	_vp.add_child(_cam)
	_cam.current = true
	_frame()

## The camera: about a point on him (`_focus`), `_dist` off, turned by
## `_orbit` and tilted by `_tilt`. FACE / BODY jumps it to his face or the
## whole of him; drag, the arrow keys, the wheel, a trackpad's pinch or
## two-finger scroll, and + / - move it from there.
var _orbit := 0.0
var _tilt := 0.05
var _dist := 4.4
var _focus_y := 0.95
## Off his middle, across and fore and aft (a hand, say).
var _focus_xz := Vector2.ZERO
## He turns on his own until whoever is looking takes the camera.
var _held := false

func _frame() -> void:
	if _cam == null:
		return
	var h: float = 1.7 * float(look.get("height", 1.0)) * Pilot.STATURE / 0.94
	if _face_view:
		_focus_y = h * 0.93
		if is_instance_valid(_fig) and is_instance_valid(_fig.head):
			_focus_y = _fig.head.global_position.y + 0.10
		_dist = 0.62
		_focus_xz = Vector2.ZERO
	else:
		_focus_xz = Vector2.ZERO
		_focus_y = h * 0.55
		_dist = 4.4
	_place()

func _place() -> void:
	if _cam == null:
		return
	_tilt = clampf(_tilt, -1.2, 1.3)
	_dist = clampf(_dist, 0.25, 9.0)
	var at := Vector3(_focus_xz.x, _focus_y, _focus_xz.y)
	var off := Vector3(sin(_orbit) * cos(_tilt), sin(_tilt), -cos(_orbit) * cos(_tilt)) * _dist
	_cam.global_transform = Transform3D(Basis.looking_at(-off, Vector3.UP), at + off)

func _take() -> void:
	_held = true

func _view_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			_take()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist *= 0.9
			_take()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist /= 0.9
			_take()
	elif ev is InputEventMouseMotion and _drag:
		var mm := ev as InputEventMouseMotion
		_orbit -= mm.relative.x * 0.008
		_tilt += mm.relative.y * 0.006
	elif ev is InputEventMagnifyGesture:
		# a trackpad's pinch
		_dist /= maxf((ev as InputEventMagnifyGesture).factor, 0.01)
		_take()
	elif ev is InputEventPanGesture:
		# a trackpad's two-finger scroll: in and out
		_dist *= 1.0 + (ev as InputEventPanGesture).delta.y * 0.04
		_take()
	_place()

func _process(delta: float) -> void:
	if not _held and not _drag:
		_spin += delta * 0.35
	if _pivot != null:
		_pivot.rotation.y = _spin
	# the arrow keys look round him (with shift, up and down him); + and - in
	# and out -- while nothing else on the screen has the keys
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if focus_owner == null:
		var moved := false
		var k: float = delta * 1.6
		var shift: bool = Input.is_key_pressed(KEY_SHIFT)
		if Input.is_key_pressed(KEY_LEFT):
			_orbit += k
			moved = true
		if Input.is_key_pressed(KEY_RIGHT):
			_orbit -= k
			moved = true
		if Input.is_key_pressed(KEY_UP):
			if shift:
				_focus_y += delta * 0.6
			else:
				_tilt += k * 0.6
			moved = true
		if Input.is_key_pressed(KEY_DOWN):
			if shift:
				_focus_y -= delta * 0.6
			else:
				_tilt -= k * 0.6
			moved = true
		if Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_KP_ADD):
			_dist *= 1.0 - delta * 1.2
			moved = true
		if Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT):
			_dist *= 1.0 + delta * 1.2
			moved = true
		if moved:
			_take()
			_place()
	if _dirty:
		_dirty = false
		_rebuild()

func _rebuild() -> void:
	if is_instance_valid(_fig):
		_fig.queue_free()
	_fig = Pilot.new()
	# looked at as close as anyone likes: nothing thinned at the lens
	_fig.near_fade = false
	if _as_soldier:
		_fig.build(Pilot.SUIT, Pilot.HELMET, Color(0, 0, 0, 0), look)
	else:
		_fig.build_civilian(look)
	_pivot.add_child(_fig)
	# facing the camera at rest (he faces -Z; the camera is on -Z)
	_fig.rotation.y = 0.0
	_fig.pose_idle()
	# stood on the disc, as the game stands him on the ground
	_fig.position.y = -_fig.lowest_foot() * _fig.scale.y
	_frame.call_deferred()

func _roll(dead: bool) -> void:
	look = Look.random(randi(), dead)
	_fill()
	_dirty = true

func _close() -> void:
	closed.emit()
	queue_free()

func _changed(key: String, v: Variant) -> void:
	if _filling:
		return
	look[key] = v
	_dirty = true

func _section(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color(0.95, 0.78, 0.35))
	_rows.add_child(l)

func _row(t: String) -> HBoxContainer:
	var hb := HBoxContainer.new()
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(130, 0)
	hb.add_child(l)
	_rows.add_child(hb)
	return hb

## Every control again, from `look`.
func _fill() -> void:
	_filling = true
	for c in _rows.get_children():
		c.queue_free()
	look = Look.full(look)
	_section("BODY")
	for t in TOGGLES:
		if t[1] == "female" or t[1] == "dead":
			_toggle(t)
	for sl in SLIDERS.slice(0, 5):
		_slider(sl)
	_section("FACE")
	for sl in SLIDERS.slice(5):
		_slider(sl)
	for c in COLOURS.slice(0, 3):
		_swatches(c)
	_enum(ENUMS[0])
	_enum(ENUMS[1])
	_section("CLOTHES")
	for e in ENUMS.slice(2, 6):
		_enum(e)
	for c in COLOURS.slice(3):
		_swatches(c)
	_section("WORN AND CARRIED")
	for t in TOGGLES:
		if t[1] != "female" and t[1] != "dead":
			_toggle(t)
	var rr := _row("Rings")
	var sp := SpinBox.new()
	sp.min_value = 0
	sp.max_value = 4
	sp.value = int(look["rings"])
	sp.value_changed.connect(func(v: float) -> void: _changed("rings", int(v)))
	rr.add_child(sp)
	_section("LIMBS")
	for e in ENUMS.slice(6):
		_enum(e)
	_filling = false
	_frame()

func _toggle(t: Array) -> void:
	var cb := CheckBox.new()
	cb.text = t[0]
	cb.button_pressed = bool(look[t[1]])
	var k: String = t[1]
	cb.toggled.connect(func(on: bool) -> void: _changed(k, on))
	_rows.add_child(cb)

func _slider(sl: Array) -> void:
	var hb := _row(sl[0])
	var s := HSlider.new()
	s.min_value = float(sl[2])
	s.max_value = float(sl[3])
	s.step = 0.01
	s.value = float(look[sl[1]])
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(260, 24)
	var k: String = sl[1]
	s.value_changed.connect(func(v: float) -> void: _changed(k, v))
	hb.add_child(s)

func _enum(e: Array) -> void:
	var hb := _row(e[0])
	var ob := OptionButton.new()
	var items: Array = e[3]
	for it in items:
		ob.add_item(String(it).replace("_", " "))
	var k: String = e[1]
	ob.selected = maxi(items.find(look[k]), 0)
	ob.item_selected.connect(func(i: int) -> void: _changed(k, items[i]))
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(ob)

func _swatches(c: Array) -> void:
	var hb := _row(c[0])
	var k: String = c[1]
	for col in c[2]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 26)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(4)
		var cur: Color = look[k]
		if cur.is_equal_approx(col):
			sb.border_color = Color.WHITE
			sb.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		var cc: Color = col
		b.pressed.connect(func() -> void:
			_changed(k, cc)
			_fill.call_deferred())
		hb.add_child(b)
