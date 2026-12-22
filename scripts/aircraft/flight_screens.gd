class_name FlightScreens
extends SubViewport
## The instruments of one aeroplane, drawn live: four pages side by side on one
## texture (`uv_of`), each a control of its own so that what it draws stays
## inside it. Drawn only while there is an eye near enough to read them
## (`FlightControls`), and at `RATE`, not every frame.

const PX := 340
const RATE := 24.0
const PAGES := ["pfd", "nav", "eng", "sys"]
const GREEN := Color(0.35, 1.0, 0.45)
const CYAN := Color(0.35, 0.85, 1.0)
const AMBER := Color(1.0, 0.70, 0.18)
const RED := Color(1.0, 0.28, 0.22)
const WHITE := Color(0.90, 0.93, 0.95)
const GREY := Color(0.42, 0.47, 0.50)

var jet: Aircraft
var _pages: Array = []
var _wait := 0.0
## What the map page shows, looked up twice a second.
var _near: Array = []
var _look := 0.0

static func make(j: Aircraft, dials: bool) -> FlightScreens:
	var v := FlightScreens.new()
	v.name = "Screens"
	v.jet = j
	v.size = Vector2i(PX * PAGES.size(), PX)
	v.disable_3d = true
	v.transparent_bg = false
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	v.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	for i in PAGES.size():
		var pg := Page.new()
		pg.of = v
		pg.kind = PAGES[i]
		if dials and pg.kind == "pfd":
			pg.kind = "dials"
		pg.position = Vector2(PX * i, 0)
		pg.size = Vector2(PX, PX)
		pg.clip_contents = true
		pg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(pg)
		v._pages.append(pg)
	return v

## The part of the texture page `kind` is on.
static func uv_of(kind: String) -> Rect2:
	var n: float = float(PAGES.size())
	return Rect2(float(PAGES.find(kind)) / n, 0.0, 1.0 / n, 1.0)

func tick(delta: float) -> void:
	_wait -= delta
	_look -= delta
	if _wait > 0.0:
		return
	_wait = 1.0 / RATE
	if _look <= 0.0:
		_look = 0.5
		_near = []
		for n in get_tree().get_nodes_in_group("hittable"):
			if n is Node3D and n != jet and "team" in n \
					and (not n.has_method("is_alive") or bool(n.call("is_alive"))) \
					and (n as Node3D).global_position.distance_to(jet.global_position) < Sim.radar_range():
				_near.append(n)
	for p in _pages:
		(p as Control).queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE

## One page of it.
class Page extends Control:
	var of: FlightScreens
	var kind := "pfd"
	var _font: Font = ThemeDB.fallback_font

	func _t(at: Vector2, s: String, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
		draw_string(_font, at, s, align, w, px, col)

	func _mid(at: Vector2, s: String, px: int, col: Color) -> void:
		_t(at + Vector2(-80, px * 0.36), s, px, col, HORIZONTAL_ALIGNMENT_CENTER, 160.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.016, 0.02))
		if not is_instance_valid(of.jet):
			return
		match kind:
			"pfd": _pfd()
			"dials": _dials()
			"nav": _nav()
			"eng": _eng()
			"sys": _sys()

	func _hdg() -> float:
		var f: Vector3 = -of.jet.global_transform.basis.z
		return fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0)

	func _pitch() -> float:
		return rad_to_deg(asin(clampf(-of.jet.global_transform.basis.z.y, -1.0, 1.0)))

	func _roll() -> float:
		var b: Basis = of.jet.global_transform.basis
		return atan2(-b.x.y, b.y.y)

	## Sky over ground, turned and slid, in a disc or over the whole page.
	func _horizon(c: Vector2, per_deg: float, reach: float) -> void:
		var p: float = _pitch()
		draw_set_transform(c, -_roll())
		var y: float = p * per_deg
		draw_rect(Rect2(-reach, y - reach * 4.0, reach * 2.0, reach * 4.0), Color(0.10, 0.36, 0.72))
		draw_rect(Rect2(-reach, y, reach * 2.0, reach * 4.0), Color(0.36, 0.22, 0.10))
		draw_line(Vector2(-reach, y), Vector2(reach, y), WHITE, 2.0)

	func _pfd() -> void:
		var j: Aircraft = of.jet
		var c := Vector2(170, 160)
		_horizon(c, 5.0, 330.0)
		var p: float = _pitch()
		for d in range(-90, 91, 5):
			var y: float = (p - float(d)) * 5.0
			if d == 0 or absf(y) > 92.0:
				continue
			var half: float = 34.0 if d % 10 == 0 else 16.0
			draw_line(Vector2(-half, y), Vector2(half, y), WHITE, 1.6)
			if d % 10 == 0:
				_t(Vector2(half + 4, y + 5), str(absi(d)), 13, WHITE)
		# the bank pointer, against a fixed scale
		draw_colored_polygon(PackedVector2Array([Vector2(0, -112), Vector2(-7, -99), Vector2(7, -99)]), WHITE)
		draw_set_transform(c, 0.0)
		for a in [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60]:
			var dir := Vector2.from_angle(deg_to_rad(float(a) - 90.0))
			draw_line(dir * 114.0, dir * (128.0 if a % 30 == 0 else 121.0), WHITE, 1.6)
		# himself
		draw_line(Vector2(-62, 0), Vector2(-24, 0), Color.BLACK, 7.0)
		draw_line(Vector2(24, 0), Vector2(62, 0), Color.BLACK, 7.0)
		draw_line(Vector2(-61, 0), Vector2(-25, 0), AMBER, 4.0)
		draw_line(Vector2(25, 0), Vector2(61, 0), AMBER, 4.0)
		draw_rect(Rect2(-3, -3, 6, 6), AMBER)
		draw_set_transform(Vector2.ZERO, 0.0)
		# speed and height on tapes, the reading in a box on each
		var kt: float = j.ias * 1.94384
		var ft: float = j.global_position.y * 3.28084
		_tape(Rect2(0, 24, 58, 272), kt, 10.0, 2.6, 20, false)
		_tape(Rect2(276, 24, 64, 272), ft, 100.0, 0.26, 500, true)
		# climb, beside the height
		var vs: float = clampf(j.linear_velocity.y / 30.0, -1.0, 1.0)
		draw_line(Vector2(270, 160), Vector2(270, 160 - vs * 120.0), GREEN, 5.0)
		# heading along the foot
		draw_rect(Rect2(0, 298, 340, 42), Color(0.03, 0.04, 0.05))
		var h: float = _hdg()
		for k in range(-5, 6):
			var d2: float = snappedf(h, 10.0) + float(k) * 10.0
			var x: float = 170.0 + (d2 - h) * 4.2
			draw_line(Vector2(x, 298), Vector2(x, 306), WHITE, 1.4)
			if posmod(int(d2), 30) == 0:
				_mid(Vector2(x, 317), "%02d" % (posmod(int(d2), 360) / 10.0), 14, WHITE)
		draw_rect(Rect2(146, 310, 48, 26), Color.BLACK)
		draw_rect(Rect2(146, 310, 48, 26), GREEN, false, 1.4)
		_mid(Vector2(170, 323), "%03d" % (roundi(h) % 360), 19, GREEN)
		# what is flying it
		draw_rect(Rect2(0, 0, 340, 24), Color(0.03, 0.04, 0.05))
		_t(Vector2(8, 18), "M %.2f" % j.mach, 15, WHITE)
		_mid(Vector2(170, 12), {"": "MANUAL", "hold": "ALT HOLD", "loiter": "ORBIT", "goto": "NAV",
			"land": "AUTOLAND", "fuel": "REFUEL"}.get(j.ap_mode, "AP"), 15, GREY if j.ap_mode == "" else GREEN)
		_t(Vector2(262, 18), "%+.1f G" % j.g_load, 15, RED if j.g_load > float(j.spec["g_limit"]) else WHITE)
		if j.stalling and not j.on_ground:
			_mid(Vector2(170, 92), "STALL", 30, RED)
		elif not j.on_ground and j.agl < 150.0 and j.linear_velocity.y < -12.0:
			_mid(Vector2(170, 92), "PULL UP", 28, RED)
		if j.agl < 760.0:
			_mid(Vector2(170, 262), "%d" % int(j.agl * 3.28084), 20, AMBER if j.agl < 60.0 else GREEN)

	func _tape(r: Rect2, v: float, step: float, px: float, every: int, right: bool) -> void:
		draw_rect(r, Color(0.05, 0.06, 0.07, 0.82))
		var cy: float = r.position.y + r.size.y * 0.5
		var n: int = int(r.size.y * 0.5 / (step * px)) + 1
		for k in range(-n, n + 1):
			var m: float = snappedf(v, step) + float(k) * step
			var y: float = cy - (m - v) * px
			if m < 0.0 or y < r.position.y + 6.0 or y > r.end.y - 6.0:
				continue
			var x0: float = r.position.x if right else r.end.x
			var big: bool = posmod(int(m), every) == 0
			draw_line(Vector2(x0, y), Vector2(x0 + (1.0 if right else -1.0) * (10.0 if big else 6.0), y), WHITE, 1.4)
			if big:
				_t(Vector2(r.position.x + (12.0 if right else 2.0), y + 5.0), str(int(m)), 14, WHITE,
					HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14.0)
		var box := Rect2(r.position.x, cy - 15.0, r.size.x, 30.0)
		draw_rect(box, Color.BLACK)
		draw_rect(box, GREEN, false, 1.6)
		_t(Vector2(box.position.x, cy + 7.0), str(int(maxf(v, 0.0))), 20, GREEN, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)

	## The round-dial panel of a light aeroplane: speed, attitude, height; turn,
	## heading, climb.
	func _dials() -> void:
		var j: Aircraft = of.jet
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.10, 0.11))
		var at := func(i: int) -> Vector2:
			return Vector2(57.0 + 113.0 * float(i % 3), 88.0 if i < 3 else 238.0)
		var c: Vector2 = at.call(1)
		_horizon_disc(c, 47.0)
		_dial(at.call(0), 47.0, "KT", j.ias * 1.94384, 0.0, 200.0, 40.0, 300.0)
		var ft: float = j.global_position.y * 3.28084
		var a: Vector2 = at.call(2)
		_dial(a, 47.0, "ALT", fposmod(ft, 1000.0) / 100.0, 0.0, 10.0, 1.0, 360.0)
		var th: float = TAU * fposmod(ft, 10000.0) / 10000.0 - PI * 0.5
		draw_line(a, a + Vector2.from_angle(th) * 24.0, WHITE, 4.0)
		_mid(a + Vector2(0, 62), "%d" % int(ft), 14, WHITE)
		# turn coordinator: the wings lean as it turns, and the ball
		var t: Vector2 = at.call(3)
		draw_circle(t, 47.0, Color(0.02, 0.02, 0.025))
		draw_arc(t, 47.0, 0.0, TAU, 40, GREY, 2.0)
		var turn: float = clampf(-j.angular_velocity.y * 4.0, -0.9, 0.9)
		var w := Vector2.from_angle(turn) * 32.0
		draw_line(t - w, t + w, WHITE, 3.0)
		draw_line(t, t + Vector2(w.y, -w.x) * 0.35, WHITE, 3.0)
		draw_rect(Rect2(t.x - 22, t.y + 20, 44, 11), Color(0.75, 0.78, 0.72))
		draw_circle(t + Vector2(clampf(-j.beta * 90.0, -16.0, 16.0), 25.5), 5.0, Color.BLACK)
		# heading, the card turning under the lubber line
		var hc: Vector2 = at.call(4)
		draw_circle(hc, 47.0, Color(0.02, 0.02, 0.025))
		draw_arc(hc, 47.0, 0.0, TAU, 40, GREY, 2.0)
		_rose(hc, 45.0, _hdg(), 13)
		draw_line(hc + Vector2(0, 14), hc + Vector2(0, -16), AMBER, 3.0)
		draw_line(hc + Vector2(-12, 2), hc + Vector2(12, 2), AMBER, 3.0)
		_dial(at.call(5), 47.0, "FPM x100", j.linear_velocity.y * 1.9685, -20.0, 20.0, 10.0, 300.0)

	func _horizon_disc(c: Vector2, r: float) -> void:
		draw_circle(c, r, Color(0.36, 0.22, 0.10))
		# the sky: the part of the disc above the horizon's chord
		var roll: float = -_roll()
		var off: float = clampf(_pitch() * r / 30.0, -r * 0.95, r * 0.95)
		var half: float = acos(clampf(-off / r, -1.0, 1.0))
		var pts := PackedVector2Array()
		for i in 25:
			pts.append(c + (Vector2.UP.rotated(lerpf(-half, half, float(i) / 24.0)) * r).rotated(roll))
		draw_colored_polygon(pts, Color(0.10, 0.36, 0.72))
		draw_line(pts[0], pts[24], WHITE, 2.0)
		draw_line(c + Vector2(-26, 0), c + Vector2(-8, 0), AMBER, 3.0)
		draw_line(c + Vector2(8, 0), c + Vector2(26, 0), AMBER, 3.0)
		draw_circle(c, 2.5, AMBER)
		draw_arc(c, r, 0.0, TAU, 40, GREY, 2.0)

	## A dial from `lo` to `hi` over `sweep` degrees, a mark each `step`.
	func _dial(c: Vector2, r: float, what: String, v: float, lo: float, hi: float, step: float, sweep: float) -> void:
		draw_circle(c, r, Color(0.02, 0.02, 0.025))
		draw_arc(c, r, 0.0, TAU, 40, GREY, 2.0)
		var from: float = -PI * 0.5 if sweep > 350.0 else (PI if lo < 0.0 else -PI * 0.5) - (deg_to_rad(sweep * 0.5) if lo < 0.0 else 0.0)
		var m: float = lo
		while m <= hi + 0.001:
			var a: float = from + deg_to_rad(sweep) * (m - lo) / (hi - lo)
			var d := Vector2.from_angle(a)
			draw_line(c + d * r, c + d * (r - 8.0), WHITE, 2.0)
			if not (sweep > 350.0 and m >= hi):
				_mid(c + d * (r - 17.0), str(absi(int(m))), 12, WHITE)
			m += step
		_mid(c + Vector2(0, 15), what, 9, GREY)
		var n: float = from + deg_to_rad(sweep) * (clampf(v, lo, hi) - lo) / (hi - lo)
		draw_line(c - Vector2.from_angle(n) * 8.0, c + Vector2.from_angle(n) * (r - 7.0), WHITE, 2.6)
		draw_circle(c, 4.0, GREY)

	func _rose(c: Vector2, r: float, h: float, px: int) -> void:
		for d in range(0, 360, 10):
			var v := Vector2.from_angle(deg_to_rad(float(d) - h - 90.0))
			draw_line(c + v * r, c + v * (r - (r * 0.12 if d % 30 == 0 else r * 0.06)), WHITE, 1.4)
			if d % (30 if r > 80.0 else 90) == 0:
				var s: String = {0: "N", 90: "E", 180: "S", 270: "W"}.get(d, str(roundi(d * 0.1)))
				_mid(c + v * (r - r * 0.12 - float(px) * 0.75), s, px, WHITE)

	## The map: heading up, runways, the marked objective, and who is about.
	func _nav() -> void:
		var j: Aircraft = of.jet
		var c := Vector2(170, 188)
		var r := 142.0
		var h: float = _hdg()
		var reach: float = Sim.radar_range() * 0.35
		draw_arc(c, r * 0.5, 0.0, TAU, 40, GREY, 1.0)
		var put := func(w: Vector3) -> Vector2:
			var d := Vector2(w.x - j.global_position.x, w.z - j.global_position.z) / reach * r
			return c + d.rotated(-deg_to_rad(h))
		for f in Sim.fields:
			var mid: Vector2 = f["at"]
			var yaw: float = float(f["yaw"])
			var along := Vector2(sin(-yaw), cos(-yaw)) * Sim.RUNWAY_LEN * 0.5
			var a: Vector2 = put.call(Vector3(mid.x - along.x, 0, mid.y - along.y))
			var b: Vector2 = put.call(Vector3(mid.x + along.x, 0, mid.y + along.y))
			if a.distance_to(c) < r and b.distance_to(c) < r:
				draw_line(a, b, WHITE, 4.0)
		for n in of._near:
			if not is_instance_valid(n):
				continue
			var p: Vector2 = put.call((n as Node3D).global_position)
			if p.distance_to(c) > r - 4.0:
				continue
			if int(n.team) != int(j.team):
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6), p + Vector2(6, 5), p + Vector2(-6, 5)]), RED)
			else:
				draw_arc(p, 4.5, 0.0, TAU, 12, CYAN, 2.0)
		_rose(c, r, h, 15)
		if Sim.objective != Vector3.INF:
			var o: Vector2 = put.call(Sim.objective)
			if o.distance_to(c) > r - 8.0:
				o = c + (o - c).normalized() * (r - 8.0)
			draw_line(c, o, Color(0.95, 0.35, 0.90), 2.0)
			draw_circle(o, 5.0, Color(0.95, 0.35, 0.90))
			_t(Vector2(230, 20), "%.1f KM" % (Vector2(Sim.objective.x - j.global_position.x,
				Sim.objective.z - j.global_position.z).length() * 0.001), 16, Color(0.95, 0.35, 0.90), HORIZONTAL_ALIGNMENT_RIGHT, 102)
		draw_line(c + Vector2(0, -11), c + Vector2(0, 11), AMBER, 3.0)
		draw_line(c + Vector2(-11, -1), c + Vector2(11, -1), AMBER, 3.0)
		draw_line(c + Vector2(-5, 9), c + Vector2(5, 9), AMBER, 3.0)
		_t(Vector2(8, 20), "GS %d" % int(Vector2(j.linear_velocity.x, j.linear_velocity.z).length() * 1.94384), 16, WHITE)
		_mid(Vector2(170, 15), "%03d" % (roundi(h) % 360), 20, GREEN)
		_t(Vector2(8, 38), "%d KM" % int(reach * 0.001), 13, GREY)

	func _eng() -> void:
		var j: Aircraft = of.jet
		var rot: bool = bool(j.spec.get("rotary", false))
		_arc_gauge(Vector2(88, 88), 62.0, "TRQ %" if rot else "THRUST %", j.power * 100.0, 78.0 if not rot else 92.0)
		_arc_gauge(Vector2(252, 88), 62.0, "LEVER %", j.throttle * 100.0, 200.0)
		# fuel
		var full: float = maxf(float(j.spec["fuel"]), 1.0)
		var k: float = clampf(j.fuel / full, 0.0, 1.0)
		var fc: Color = RED if k < 0.12 else (AMBER if k < 0.25 else GREEN)
		_t(Vector2(16, 190), "FUEL", 15, GREY)
		draw_rect(Rect2(72, 176, 170, 16), GREY, false, 1.4)
		draw_rect(Rect2(74, 178, 166.0 * k, 12), fc)
		_t(Vector2(250, 190), "%d KG" % int(j.fuel), 15, fc)
		# the legs, a light each
		_t(Vector2(16, 232), "GEAR", 15, GREY)
		for i in 3:
			var g := Rect2(72 + i * 44, 214, 36, 24)
			var down: bool = j.gear_anim > 0.99
			var moving: bool = j.gear_anim > 0.01 and not down
			draw_rect(g, GREEN if down else (RED if moving else Color(0.08, 0.10, 0.10)))
			draw_rect(g, GREY, false, 1.2)
			_mid(g.get_center(), ["L", "N", "R"][i], 14, Color.BLACK if down or moving else GREY)
		if not rot:
			_t(Vector2(16, 276), "FLAP", 15, GREY)
			draw_rect(Rect2(72, 263, 124, 14), GREY, false, 1.2)
			draw_rect(Rect2(74, 265, 120.0 * j.flap_anim, 10), CYAN)
			_t(Vector2(212, 276), "BRAKE" if j.airbrake or j.wheel_brake else "", 15, AMBER)
		_t(Vector2(16, 318), "HULL", 15, GREY)
		draw_rect(Rect2(72, 305, 124, 14), GREY, false, 1.2)
		draw_rect(Rect2(74, 307, 1.2 * clampf(j.health, 0.0, 100.0), 10), GREEN if j.health > 60.0 else (AMBER if j.health > 30.0 else RED))
		if j.health < 35.0:
			_t(Vector2(212, 318), "MASTER CAUTION", 13, AMBER)

	func _arc_gauge(c: Vector2, r: float, what: String, v: float, hot: float) -> void:
		var a0 := deg_to_rad(135.0)
		var span := deg_to_rad(270.0)
		draw_arc(c, r, a0, a0 + span, 40, GREY, 3.0)
		if hot < 100.0:
			draw_arc(c, r, a0 + span * hot * 0.01, a0 + span, 14, AMBER, 5.0)
		for i in 11:
			var d := Vector2.from_angle(a0 + span * float(i) * 0.1)
			draw_line(c + d * r, c + d * (r - 8.0), WHITE, 1.6)
		var n := Vector2.from_angle(a0 + span * clampf(v, 0.0, 100.0) * 0.01)
		draw_line(c, c + n * (r - 4.0), GREEN if v < hot else AMBER, 4.0)
		draw_circle(c, 5.0, GREY)
		_mid(c + Vector2(0, 34), str(roundi(v)), 24, GREEN if v < hot else AMBER)
		_mid(c + Vector2(0, 58), what, 12, GREY)

	## The stores, for what carries any; the doors and lamps for what does not.
	func _sys() -> void:
		var j: Aircraft = of.jet
		var armed: bool = not j.stores.is_empty()
		for w0: String in j.weapon_types:
			armed = armed or j.weapon_count(w0) != 0
		if not armed:
			_mid(Vector2(170, 20), "SYSTEMS", 17, WHITE)
			var rows: Array = [["AUTOPILOT", j.ap_mode != ""], ["FLY-BY-WIRE", j.assist or j.ap_mode != ""],
				["LANDING LAMP", j.lights_on], ["NAV LIGHTS", j.nav_on], ["CABIN DOOR", j.cabin_door_open], ["CARGO RAMP", j.ramp_open]]
			for i in rows.size():
				var y: float = 62.0 + 44.0 * float(i)
				_t(Vector2(24, y), rows[i][0], 18, WHITE)
				var on: bool = rows[i][1]
				_t(Vector2(220, y), ("OPEN" if on else "SHUT") if i > 3 else ("ON" if on else "OFF"), 18,
					(AMBER if i > 3 else GREEN) if on else GREY, HORIZONTAL_ALIGNMENT_RIGHT, 96)
			return
		_mid(Vector2(170, 20), "STORES", 17, WHITE)
		for i in mini(j.weapon_types.size(), 6):
			var w: String = j.weapon_types[i]
			var n: int = j.weapon_count(w)
			var y: float = 38.0 + 38.0 * float(i)
			var sel: bool = i == j.selected
			if sel:
				draw_rect(Rect2(12, y, 316, 32), Color(0.10, 0.30, 0.13))
				draw_rect(Rect2(12, y, 316, 32), GREEN, false, 1.6)
			var col: Color = GREY if n == 0 else (GREEN if sel else WHITE)
			_t(Vector2(22, y + 22), j.weapon_label(w), 18, col, HORIZONTAL_ALIGNMENT_LEFT, 220)
			_t(Vector2(244, y + 22), "BELT" if n < 0 else str(n), 18, col, HORIZONTAL_ALIGNMENT_RIGHT, 74)
		_t(Vector2(16, 298), "FLARE %d" % j.flares, 16, GREEN if j.flares > 24 else AMBER)
		_t(Vector2(180, 298), "CHAFF %d" % j.chaff, 16, GREEN if j.chaff > 24 else AMBER)
		var open: bool = j.any_bay_open()
		_t(Vector2(16, 324), "BAY OPEN" if open else "BAY SHUT", 16, AMBER if open else GREY)
