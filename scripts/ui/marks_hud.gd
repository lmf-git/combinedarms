class_name MarksHud
extends RefCounted
## What has been pointed out (`Marks`), drawn: on the glass where it is, on the
## compass over it which way it is, and the same signs on every map. And the
## compass itself, for a man on foot: nothing told him which way he was facing but
## the map in the corner.

## A place, one of theirs, an order.
const COLOURS := [Color(1.0, 0.82, 0.25), Color(1.0, 0.24, 0.18), Color(0.45, 1.0, 0.55)]
## How many degrees of the horizon are on the strip.
const SPAN := 130.0
const LETTERS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
## The zones of a conquest are on it out to here, the nearest first.
const ZONES := 5

var h: HUD

func _init(hud: HUD) -> void:
	h = hud

## Where a place in the world is on the screen: through the scope if that is where
## it is seen, and INF when it is nowhere on it.
static func on_glass(ci: Control, eye: Camera3D, sv: ScopeView, at: Vector3) -> Vector2:
	if eye.is_position_behind(at):
		return Vector2.INF
	var sp: Vector2 = eye.unproject_position(at)
	# Behind the scope's glass a thing is not where the wide view has it but
	# where the magnified picture does (`ScopeView.through`).
	if sv != null and sv.showing():
		var tp: Vector2 = sv.through(at)
		if tp.is_finite():
			sp = tp
		elif sv.covers(sp):
			return Vector2.INF
	# Right at the camera plane it projects to infinity, and off the screen there
	# is nothing to mark: far out to the side a small triangle is too thin against
	# its own coordinates to be filled.
	if not sp.is_finite() or eye.global_position.distance_to(at) < 0.3 \
			or not ci.get_viewport_rect().grow(40.0).has_point(sp):
		return Vector2.INF
	return sp

## The sign of a kind of mark, its point at `p`. (Lines and three-cornered
## primitives: nothing for the triangulator.)
static func sign_at(ci: CanvasItem, p: Vector2, kind: int, col: Color, k := 1.0) -> void:
	match kind:
		Marks.FOE:
			ci.draw_primitive(PackedVector2Array([p + Vector2(-7, -11) * k, p + Vector2(7, -11) * k, p]),
				PackedColorArray([col, col, col]), PackedVector2Array())
		Marks.ORDER:
			# a flag planted there
			ci.draw_line(p, p + Vector2(0, -20) * k, col, 2.0)
			ci.draw_primitive(PackedVector2Array([p + Vector2(0, -20) * k, p + Vector2(13, -15.5) * k,
				p + Vector2(0, -11) * k]), PackedColorArray([col, col, col]), PackedVector2Array())
		_:
			ci.draw_polyline(PackedVector2Array([p + Vector2(0, -8) * k, p + Vector2(7, 0) * k,
				p + Vector2(0, 8) * k, p + Vector2(-7, 0) * k, p + Vector2(0, -8) * k]), col, 2.0)
			ci.draw_rect(Rect2(p - Vector2(1.5, 1.5) * k, Vector2(3, 3) * k), col)

static func colour(m: Marks.Mark) -> Color:
	var c: Color = COLOURS[m.kind]
	c.a = clampf(m.left / 1.5, 0.0, 1.0) * 0.95
	return c

static func _far(d: float) -> String:
	return "%d m" % int(round(d)) if d < 1000.0 else "%.1f km" % (d * 0.001)

## Everything marked, on the glass of whatever he is looking through.
func draw() -> void:
	var points: bool = is_instance_valid(h.mode) and h.mode.by_points
	if Marks.all.is_empty() and not points:
		return
	var eye: Camera3D = h._live_camera()
	if not is_instance_valid(eye):
		return
	var w: Walker = h.walker as Walker if is_instance_valid(h.walker) else null
	if points:
		_points(eye, w)
	for m in Marks.all:
		var at: Vector3 = m.where()
		var sp: Vector2 = on_glass(h, eye, w.scope_view if w != null else null, at)
		if sp == Vector2.INF:
			continue
		var col: Color = colour(m)
		sign_at(h, sp, m.kind, col)
		# (over one of theirs: under it is the man)
		var under: float = 24.0 if m.kind == Marks.PLACE else (-15.0 if m.kind == Marks.FOE else 15.0)
		h._txt(sp + Vector2(-60.0, under), _far(eye.global_position.distance_to(at)), 12, col,
			HORIZONTAL_ALIGNMENT_CENTER, 120.0)
		if m.who != "" and m.kind != Marks.FOE:
			h._txt(sp + Vector2(-80.0, under + 14.0), m.who, 11, col, HORIZONTAL_ALIGNMENT_CENTER, 160.0)

## The points of a street fight over where they are, through whatever is in the way,
## with how far it is to each. Thin where he is aiming, and not over the one he is
## standing in (`stood_in`).
func _points(eye: Camera3D, w: Walker) -> void:
	var me: Node3D = _me()
	var mid: Vector2 = h.get_viewport_rect().size * 0.5
	for z in h.mode.zones:
		if not is_instance_valid(z) or _in(z, me):
			continue
		var at: Vector3 = z.global_position + Vector3(0.0, 3.4, 0.0)
		var sp: Vector2 = on_glass(h, eye, w.scope_view if w != null else null, at)
		if sp == Vector2.INF:
			continue
		var col: Color = HUD.zone_colour(z.owner_team, z.contested)
		col.a = lerpf(0.28, 0.92, smoothstep(50.0, 130.0, sp.distance_to(mid)))
		# (dark behind it: a pale letter was lost against a white building)
		h.draw_rect(Rect2(sp - Vector2(11.0, 11.0), Vector2(22.0, 22.0)), Color(0.02, 0.04, 0.07, col.a * 0.55))
		h._box(Rect2(sp - Vector2(11.0, 11.0), Vector2(22.0, 22.0)), col, 1.6)
		h._txt(sp + Vector2(-11.0, 6.0), z.label, 15, col, HORIZONTAL_ALIGNMENT_CENTER, 22.0)
		if absf(z.progress) < 0.99:
			var go: Color = HUD.zone_colour(0 if z.progress > 0.0 else 1)
			go.a = col.a
			h.draw_rect(Rect2(sp + Vector2(-11.0, 13.0), Vector2(22.0 * absf(z.progress), 3.0)), go)
		h._txt(sp + Vector2(-40.0, 29.0), _far(eye.global_position.distance_to(at)), 11, col,
			HORIZONTAL_ALIGNMENT_CENTER, 80.0)

func _me() -> Node3D:
	if is_instance_valid(h.walker):
		return h.walker as Node3D
	return h.tank as Node3D if is_instance_valid(h.tank) else null

static func _in(z: CaptureZone, who: Node3D) -> bool:
	return who != null and Vector2(who.global_position.x - z.global_position.x,
		who.global_position.z - z.global_position.z).length() < z.radius

## The point he is standing in, and how it goes: a bar under the score at `y`, blue as
## far as it is ours and red as far as it is theirs. Where the next line goes.
func stood_in(y: float) -> float:
	var me: Node3D = _me()
	for z in h.mode.zones:
		if not is_instance_valid(z) or not _in(z, me):
			continue
		if _bar_of != z:
			_bar_of = z
			_bar = z.progress
		# (it is counted five times a second, and drawn as if it were not)
		_bar = move_toward(_bar, z.progress, h.get_process_delta_time() * 0.6)
		var what := "HOLDING %s"
		if z.contested:
			what = "%s — CONTESTED"
		elif z.taking > 0 and z.progress < 0.99:
			what = "TAKING %s"
		var col: Color = HUD.zone_colour(0 if _bar > 0.0 else 1)
		var mid: float = h.get_viewport_rect().size.x * 0.5
		h._txt(Vector2(mid - 120.0, y + 8.0), what % z.label, 14, HUD.zone_colour(z.owner_team, z.contested),
			HORIZONTAL_ALIGNMENT_CENTER, 240.0)
		h._box(Rect2(mid - 100.0, y + 14.0, 200.0, 9.0), col, 1.2)
		h.draw_rect(Rect2(mid - 99.0, y + 15.0, 198.0 * absf(_bar), 7.0), col)
		return y + 40.0
	_bar_of = null
	return y

var _bar := 0.0
var _bar_of: CaptureZone = null

## Everything marked, on a map: `at` answers where a place is on it, INF for off it.
static func on_map(ci: CanvasItem, at: Callable, k := 0.8) -> void:
	for m in Marks.all:
		var p: Vector2 = at.call(m.where())
		if p != Vector2.INF:
			sign_at(ci, p, m.kind, colour(m), k)

## The compass along the top: a hundred and thirty degrees of the horizon, the
## bearing he is on under the middle of it, and what he has reason to walk towards.
func compass(eye: Camera3D) -> void:
	var f: Vector3 = -eye.global_transform.basis.z
	if absf(f.y) > 0.98:
		# straight up or down, the top of his head says which way he is facing
		f = eye.global_transform.basis.y * -signf(f.y)
	var brg: float = rad_to_deg(atan2(f.x, -f.z))
	var vp: Vector2 = h.get_viewport_rect().size
	var wide: float = minf(vp.x * 0.36, 620.0)
	var per: float = wide / SPAN
	var c := Vector2(vp.x * 0.5, 30.0)
	h.draw_rect(Rect2(c.x - wide * 0.5, c.y - 3.0, wide, 26.0), Color(0.02, 0.04, 0.06, 0.36))
	var ink := Color(0.88, 0.94, 1.0)
	var ticks := PackedVector2Array()
	var inks := PackedColorArray()
	var first: int = ceili((brg - SPAN * 0.5) / 5.0) * 5
	for b in range(first, first + int(SPAN) + 1, 5):
		var off: float = float(b) - brg
		if absf(off) > SPAN * 0.5:
			break
		var x: float = c.x + off * per
		# gone at the ends, where the horizon goes on without it
		var a := Color(ink, 0.9 * clampf((SPAN * 0.5 - absf(off)) / 12.0, 0.0, 1.0))
		ticks.append(Vector2(x, c.y))
		ticks.append(Vector2(x, c.y + (8.0 if b % 15 == 0 else 4.0)))
		inks.append(a)
		if b % 45 == 0:
			h._txt(Vector2(x - 20.0, c.y + 21.0), LETTERS[posmod(floori(b / 45.0), 8)], 14, a,
				HORIZONTAL_ALIGNMENT_CENTER, 40.0)
		elif b % 15 == 0:
			h._txt(Vector2(x - 20.0, c.y + 20.0), str(posmod(b, 360)), 10, Color(a, a.a * 0.7),
				HORIZONTAL_ALIGNMENT_CENTER, 40.0)
	h.draw_multiline_colors(ticks, inks, 1.3)
	h.draw_primitive(PackedVector2Array([c + Vector2(-5, -9), c + Vector2(5, -9), c + Vector2(0, -2)]),
		PackedColorArray([ink, ink, ink]), PackedVector2Array())
	h._txt(c + Vector2(-20.0, 38.0), "%03d" % posmod(roundi(brg), 360), 12, ink,
		HORIZONTAL_ALIGNMENT_CENTER, 40.0)
	var here: Vector3 = eye.global_position
	for z: Array in _zones(here):
		var x2: float = _along(z[0], here, brg, c.x, per, wide)
		h._txt(Vector2(x2 - 12.0, c.y - 11.0), String(z[1]), 13, z[2], HORIZONTAL_ALIGNMENT_CENTER, 24.0)
	if Sim.objective != Vector3.INF:
		var x3: float = _along(Sim.objective, here, brg, c.x, per, wide)
		h.draw_arc(Vector2(x3, c.y - 15.0), 4.0, 0.0, TAU, 12, COLOURS[Marks.PLACE], 1.6)
	for m in Marks.all:
		var x4: float = _along(m.where(), here, brg, c.x, per, wide)
		sign_at(h, Vector2(x4, c.y - (15.0 if m.kind == Marks.PLACE else 9.0)), m.kind, colour(m), 0.6)

## Where on the strip the way from `here` to `at` is: at the end of it when that is
## further round than it goes.
static func _along(at: Vector3, here: Vector3, brg: float, mid: float, per: float, wide: float) -> float:
	var off: float = wrapf(rad_to_deg(atan2(at.x - here.x, here.z - at.z)) - brg, -180.0, 180.0)
	return mid + clampf(off * per, -wide * 0.5, wide * 0.5)

## The nearest of the zones there are to fight over: [where, its letter, its colour].
func _zones(here: Vector3) -> Array:
	var out: Array = []
	if h.mode == null or not is_instance_valid(h.mode) or h._story():
		return out
	if h._mode_state.is_empty():
		h._mode_state = h.mode.hud_state()
	for z: Dictionary in h._mode_state.get("zones", []):
		out.append([z["pos"], z["label"], h._sector_colour(z), here.distance_squared_to(z["pos"])])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[3]) < float(b[3]))
	return out.slice(0, ZONES)
