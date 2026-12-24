class_name DriverPanels
extends RefCounted
## The two lower corners of the screen in a driver's seat. `[` turns over what stands in
## the left one and `]` what stands in the right, as they do in a cockpit
## (`HUD._draw_panels`), out of what this vehicle has to show: its radar, if it has one
## (`TankRadar`), what its gunner sees, what is behind it, and the map. Either key turned
## the one map on and off, and a radar's picture was always there.
##
## What is up is kept for each sort of vehicle: a radar's screen put away in one Gepard is
## away in the next, and the map a car had on the right is not in a tank's way.

const NAMES := {"off": "off", "radar": "radar", "gun": "gunner's sight", "rear": "rear view", "map": "map"}
## What each sort begins with, left and right.
const FIRST := {"car": ["map", "off"], "armour": ["map", "off"], "air": ["map", "radar"]}
## How far it is from the middle of the map to its edge.
const AROUND := 1500.0

var h: HUD
var _views: Array = [null, null]
var _what: Array = ["", ""]
var _of: Array = [0, 0]

func _init(hud: HUD) -> void:
	h = hud

static func sort_of(t: Tank) -> String:
	if t.radar.reach > 0.0:
		return "air"
	return "car" if t.is_civil() else "armour"

## What this one has, in the order the key goes through it.
static func pages(t: Tank) -> PackedStringArray:
	var out := PackedStringArray()
	if t.radar.reach > 0.0:
		out.append("radar")
	if t.vclass() in ["mbt", "ifv", "spaag"] or (t.vclass() == "lav" and not t.is_civil()):
		out.append("gun")
	out.append_array(["rear", "map", "off"])
	return out

static func shown(t: Tank, side: int) -> String:
	return Sim.driver_panels.get(sort_of(t), FIRST[sort_of(t)])[side]

## The next one on that side: 0 is the left. Its name.
static func turn_over(t: Tank, side: int) -> String:
	var all: PackedStringArray = pages(t)
	var now: Array = [shown(t, 0), shown(t, 1)]
	now[side] = all[(all.find(now[side]) + 1) % all.size()]
	Sim.driver_panels[sort_of(t)] = now
	return NAMES[now[side]]

func draw(vp: Vector2) -> void:
	var t: Tank = h.tank
	for side in 2:
		var what: String = shown(t, side)
		var left: bool = side == 0
		match what:
			"map":
				h._draw_minimap_at(Vector2(118.0, vp.y - 260.0) if left else vp - Vector2(118.0, 118.0),
					92.0, t, AROUND, Vector3.ZERO, false)
			"radar":
				h._draw_radar_at(Vector2(118.0, vp.y - 282.0) if left else vp - Vector2(140.0, 150.0),
					88.0 if left else 104.0)
			"gun", "rear":
				_draw_view(side, what, t, Rect2(26.0, vp.y - 291.0, 184.0, 123.0) if left
					else Rect2(vp.x - 266.0, vp.y - 186.0, 240.0, 160.0))

func _draw_view(side: int, what: String, t: Tank, box: Rect2) -> void:
	var v: SecondView = _views[side] if is_instance_valid(_views[side]) else null
	if v == null or _what[side] != what or _of[side] != t.get_instance_id():
		if v != null:
			v.queue_free()
		# (a gun that shoots at aircraft looks at more of the sky at once)
		v = SecondView.new((_from_gun if what == "gun" else _from_tail).bind(t),
			64.0 if what == "rear" else (24.0 if t.current_weapon() == "aa" else 9.0))
		h.add_child(v)
		_views[side] = v
		_what[side] = what
		_of[side] = t.get_instance_id()
	var tex: Texture2D = v.picture()
	if what == "rear":
		# (as it is in a mirror)
		h.draw_texture_rect(tex, Rect2(box.position, Vector2(-box.size.x, box.size.y)), false)
	else:
		h.draw_texture_rect(tex, box, false)
		var c: Vector2 = box.get_center()
		var g := Color(0.55, 1.0, 0.62, 0.9)
		for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			h.draw_line(c + way * 5.0, c + way * 16.0, g, 1.2)
	h._box(box, h.DIM, 1.2)
	h._txt(box.position + Vector2(5, 14), "GUN" if what == "gun" else "REAR", 12, h.DIM)

## From the gunner's sight (as `Tank._drive_input` has it), along the barrel.
static func _from_gun(t: Tank) -> Transform3D:
	if not is_instance_valid(t._mantlet):
		return t.global_transform
	return t._mantlet.get_global_transform_interpolated().orthonormalized() \
		* Transform3D(Basis.IDENTITY, t.sight_at)

## From over its tail, looking back and down a little.
static func _from_tail(t: Tank) -> Transform3D:
	var b: AABB = t.bounds
	var high: float = clampf(b.position.y + b.size.y * 0.85, 0.8, 2.6)
	return t.get_global_transform_interpolated().orthonormalized() \
		* Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(-9.0)),
			Vector3(0.0, high, b.end.z + 0.12))
