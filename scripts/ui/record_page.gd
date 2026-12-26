class_name RecordPage
extends Control
## The RECORD page of the start screen: all that `ServiceRecord` has kept, on one sheet. What he has
## done altogether and at his best on the left, by weapon and by mode on the right.

signal closed()

const INK := Color(0.88, 0.92, 0.96)
const DIM := Color(0.55, 0.62, 0.70)
const GOOD := Color(0.55, 1.0, 0.75)
## How many weapons there is room for.
const GUNS := 14

static func over(tree: SceneTree) -> RecordPage:
	# a layer of its own over everything, as the character's screen has
	var layer := CanvasLayer.new()
	layer.layer = 60
	tree.root.add_child(layer)
	var page := RecordPage.new()
	layer.add_child(page)
	page.closed.connect(layer.queue_free)
	return page

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.09, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var sheet := VBoxContainer.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.offset_left = 40
	sheet.offset_top = 28
	sheet.offset_right = -40
	sheet.offset_bottom = -24
	sheet.add_theme_constant_override("separation", 14)
	add_child(sheet)
	sheet.add_child(_text("SERVICE RECORD", 30, INK))
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 56)
	sheet.add_child(split)
	var kept: Dictionary = ServiceRecord.book.all if ServiceRecord.book != null else ServiceRecord._blank()
	if kept["matches"] <= 0:
		split.add_child(_text("Nothing yet. Every match you fight is added up here: CQB, GROUND COMBAT, COMBAT,\n"
			+ "CONQUEST and the others, the campaign and ZOMBIE SURVIVAL. Not free flight, and not the range.", 16, DIM))
	else:
		_altogether(split, kept)
		_by_name(split, kept)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	sheet.add_child(foot)
	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size = Vector2(150, 44)
	back.pressed.connect(_close)
	foot.add_child(back)
	foot.add_child(_text("Kept on this computer. CLEAR ALL SAVED DATA in the settings clears it.", 13, DIM))
	back.grab_focus()

func _altogether(into: Control, kept: Dictionary) -> void:
	var most: Dictionary = kept["most"]
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	into.add_child(col)
	_table(col, "ALTOGETHER", [], [
		["MATCHES", str(int(kept["matches"]))],
		["WON", "%d   %s" % [int(kept["won"]), ServiceRecord.per_cent(kept["won"], kept["won"] + kept["lost"])]],
		["TIME", ServiceRecord.clock(kept["time"])],
		["KILLS", str(int(kept["kills"]))],
		["DEATHS", str(int(kept["deaths"]))],
		["KILLS A DEATH", ServiceRecord.ratio(kept["kills"], kept["deaths"])],
		["HEADSHOTS", str(int(kept["heads"]))],
		["ACCURACY", ServiceRecord.per_cent(kept["hits"], kept["shots"])],
		["VEHICLES", str(int(kept["hulls"]))],
		["AIRCRAFT", str(int(kept["planes"]))],
		["KILLSTREAKS USED", str(int(kept["streaks"]))],
	], [190, 150])
	_table(col, "AT YOUR BEST", [], [
		["KILLS IN A MATCH", str(int(most["kills"]))],
		["HEADSHOTS IN A MATCH", str(int(most["heads"]))],
		["KILLS IN ONE LIFE", str(int(most["run"]))],
		["LONGEST KILL", "%d m" % roundi(most["far"]) if most["far"] > 0.0 else "—"],
	], [190, 150])

func _by_name(into: Control, kept: Dictionary) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	into.add_child(col)
	var guns: Dictionary = kept["guns"]
	var ids: Array = guns.keys().filter(func(id: String) -> bool: return guns[id]["kills"] > 0)
	ids.sort_custom(func(a: String, b: String) -> bool: return guns[a]["kills"] > guns[b]["kills"])
	var rows: Array = []
	for id: String in ids.slice(0, GUNS):
		var g: Dictionary = guns[id]
		rows.append([ServiceRecord.called(id), str(int(g["kills"])), str(int(g["heads"])),
			ServiceRecord.per_cent(g["hits"], g["shots"]), "%d m" % roundi(g["far"]) if g["far"] > 0.0 else "—"])
	if not rows.is_empty():
		_table(col, "BY WEAPON", ["", "KILLS", "HEADSHOTS", "ACCURACY", "LONGEST"], rows, [230, 80, 110, 100, 90])
	var modes: Dictionary = kept["modes"]
	rows = []
	for id: String in ServiceRecord.MODES:
		if modes.has(id):
			var m: Dictionary = modes[id]
			rows.append([String(ServiceRecord.MODES[id]), str(int(m["matches"])), str(int(m["won"])),
				str(int(m["kills"])), str(int(m["deaths"]))])
	_table(col, "BY MODE", ["", "MATCHES", "WON", "KILLS", "DEATHS"], rows, [230, 80, 110, 100, 90])

## A heading, what is over each column if anything, and the rows: the first thing in one is what
## it is about, the rest are figures, to the right.
func _table(into: Control, title: String, heads: Array, rows: Array, widths: Array) -> void:
	into.add_child(_text(title, 15, GOOD))
	var grid := GridContainer.new()
	grid.columns = widths.size()
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 3)
	into.add_child(grid)
	for i in heads.size():
		_cell(grid, String(heads[i]), 12, DIM, widths[i], i > 0)
	for row: Array in rows:
		for i in row.size():
			_cell(grid, String(row[i]), 15, DIM if i == 0 else INK, widths[i], i > 0)

func _cell(into: Control, t: String, pt: int, col: Color, wide: float, right: bool) -> void:
	var l := _text(t, pt, col)
	l.custom_minimum_size = Vector2(wide, 0)
	l.clip_text = true
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	into.add_child(l)

func _text(t: String, pt: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", pt)
	l.add_theme_color_override("font_color", col)
	return l

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and (ev as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	closed.emit()
	queue_free()
