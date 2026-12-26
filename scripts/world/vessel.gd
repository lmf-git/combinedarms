class_name Vessel
extends Node3D
## A ship you can walk all over, the way the container ship is built
## (`CargoShip`): in her own frame, every wall, floor and flight of stairs a
## box or a ramp in an interior space of her own in the field
## (`Obstacles.make_frame`) that her frame carries about as she steams and
## heaves, and written down as she is built in a `DeckPlan` so men aboard can
## find their way. Whoever is aboard her goes with her. Her flight deck, if
## she has one, is decks in the ground (`Sim.register_deck`) that go with her
## too; and she is conned from her bridge.
##
## What every such ship has is here: being built, moving, carrying, the conn,
## and the kit of parts -- stairs, slabs, doors, rails -- she is built from.
## What she is is in the ship (`Carrier`, `AmphibShip`): `_make` builds her.
##
## Her frame: x across (port negative), y up from her waterline, z along her,
## the bow at -z.

## Her own numbers, set by the ship before she is built.
var vessel_name := "Ship"
var half_len := 120.0
var beam := 30.0
var deck_y := 20.0
var roof_y := 36.0
var top_speed := 12.0
## Her flight deck for the ground, as rectangles in her frame: x0, z0, x1, z1.
var deck_rects: Array = []
## Her outline on the water, for the map.
var deck_poly: Array = []
## Where something is aboard her, in her frame.
var bounds := AABB(Vector3(-40.0, -12.0, -130.0), Vector3(80.0, 80.0, 260.0))
## Where the conn's camera looks from, in her frame.
var conn_eye := Vector3(10.0, 40.0, 0.0)
## How far she has been lowered in the water by her ballast (`AmphibShip`).
var sink := 0.0
## How fast she answers the helm with way on her, radians a second.
var turn_rate := 0.055

## The group she is found by: the carrier is "carrier", which a good deal
## asks for by name.
var vessel_group := "carrier"

## Build her, in her frame (`kit`, `plan`, `spots`). The ship's own.
func _make() -> void:
	pass

## Once she is built and in the field: whatever she puts out of her.
func _built() -> void:
	pass

## Each frame, for whatever she animates: radars, lights.
func _tick_visuals(_delta: float) -> void:
	pass

## Each physics tick, before she moves: what she does besides steam.
func _tick_ship(_delta: float) -> void:
	pass

## Just the model, for the menu turntable: nothing put in the field, no deck
## registered, no groups joined -- nothing that would have gameplay code find
## this one and put the player on a carrier over the airfield.
func build_preview() -> void:
	_preview = true
	# built before it is put on the turntable: in its own frame, at nothing
	frame = Transform3D.IDENTITY
	_make()
	kit.free_all()

func build(at: Vector3, hdg: float) -> void:
	heading = hdg
	var sea: float = Sim.sea_at(at.x, at.z)
	_heave = Sim.sea_surface(at.x, at.z) - sea
	level = Transform3D(_stand(Vector3(at.x, sea, at.z), heading), Vector3(at.x, sea, at.z))
	frame = _heaved(level)
	global_transform = frame
	_was_inv = frame.affine_inverse()
	plan.set_frame(frame)
	_make()
	# The flights go in last: each is joined to the floors at its two ends
	# as it is put in (`DeckPlan.flight`), and only to floors already there.
	for f in _flights:
		plan.flight(f[0], f[1], f[2])
	plan.seal()
	# all of her solid into a space of her own, which her frame carries about
	_fid = Obstacles.make_frame(PackedInt32Array(kit.boxes), PackedInt32Array(kit.ramps),
		frame, half_len + 40.0)
	_register_decks()
	team = 0
	add_to_group(vessel_group)
	add_to_group("boardable")
	add_to_group("hittable")
	add_to_group("map_hulls")
	cam = Camera3D.new()
	cam.far = 48000.0
	cam.fov = 62.0
	add_child(cam)
	set_physics_process(true)
	_built()

func _ready() -> void:
	# before anyone aboard moves, as the container ship does
	process_physics_priority = -30
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

## Her basis: her heading, stood on the planet's vertical where she is. Out
## at the edge of the theatre the sea slopes a degree and a half against the
## world's level, and stood level herself she had her bow and stern four
## metres either side of it -- and a flight deck the ground could not follow,
## which is held at one height in the flat frame the ground is worked in
## (`_update_decks`) and comes out stood on the vertical just as she does.
static func _stand(at: Vector3, hdg: float) -> Basis:
	var up: Vector3 = Sim.up_at(at)
	return Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, hdg)

func _heaved(lv: Transform3D) -> Transform3D:
	return Transform3D(lv.basis, lv.origin + Vector3(0.0, _heave, 0.0))

## The flight deck as the ground has it: rectangles over her outline, each in
## the flat frame the ground works in (`Sim._deck_top`), turned with her.
func _register_decks() -> void:
	unregister()
	for r in deck_rects:
		# each a hair over its neighbours, or a point on the seam between two
		# is, after rounding, on neither
		var d: Dictionary = Sim.register_deck(Vector3.ZERO, 0.0,
			Vector2((r[2] - r[0]) * 0.5 + 0.05, (r[3] - r[1]) * 0.5 + 0.05), 0.0)
		d["local"] = Vector2((r[0] + r[2]) * 0.5, (r[1] + r[3]) * 0.5)
		decks.append(d)
	deck = decks[0]
	_update_decks()

## Where the decks are now. `deck_local` turns by the negative of the yaw it
## is given, the other way to a node's own turn, so each is handed her heading
## negated and its frame comes out as hers. And in the flat frame: the drop
## the ground takes off afterwards is put back on.
func _update_decks() -> void:
	for d in decks:
		var c: Vector2 = d["local"]
		var o: Vector3 = frame * Vector3(c.x, deck_y, c.y)
		var top: float = o.y
		d["origin"] = Vector3(o.x, 0.0, o.z)
		d["yaw"] = -heading
		d["cos"] = cos(heading)
		d["sin"] = sin(heading)
		# the drop at its own middle: far out, the sphere falls away across her
		d["y"] = top + Sim.planet_drop(o.x, o.z)

## Her decks out of the ground: she is going.
func unregister() -> void:
	for d in decks:
		Sim.decks.erase(d)
	decks.clear()

func _physics_process(delta: float) -> void:
	if _fid < 0:
		return
	resync()
	_tick_ship(delta)
	if occupied:
		_conn(delta)
	speed = move_toward(speed, telegraph * top_speed, delta * 0.35)
	# She answers the helm with way on her, and hardly at all without.
	# Starboard helm brings her bow round to starboard: clockwise from above.
	var rate: float = turn_rate * clampf(0.2 + absf(speed) / 5.0, 0.2, 1.0)
	heading = wrapf(heading - helm * delta * rate, -PI, PI)
	var o: Vector3 = level.origin + _stand(level.origin, heading) * Vector3(0.0, 0.0, -speed * delta)
	# she floats where she is, not where she was built: the sea falls away
	# as she goes, and lifts and drops her a metre on the swell
	o.y = Sim.sea_at(o.x, o.z) - sink
	_heave = Sim.sea_surface(o.x, o.z) - Sim.sea_at(o.x, o.z)
	_move_to(Transform3D(_stand(o, heading), o))

## Moved by something else -- the chart moved under the world, and her with
## it: that is where she is now. Run each tick, and by anything that has just
## moved the chart and wants her frame before her next tick (a deck start
## seats the aeroplane by it).
func resync() -> void:
	if global_transform.is_equal_approx(frame):
		return
	frame = global_transform
	level = Transform3D(frame.basis, frame.origin - Vector3(0.0, _heave, 0.0))
	# and turned with it, on the planet, where the chart moving under the
	# world turns the world: her heading is read back off her, or her
	# landing area is laid two degrees off her deck and the approach to
	# it comes in a hundred metres to one side
	var flat: Basis = Basis(Quaternion(Sim.up_at(frame.origin), Vector3.UP)) * frame.basis
	heading = atan2(-flat.x.z, flat.x.x)
	_sync()

## Put her level frame at `to` and the swell under it, and move everything
## that is hers and everyone aboard with her.
func _move_to(to: Transform3D) -> void:
	var was: Transform3D = frame
	var nxt: Transform3D = _heaved(to)
	var xf: Transform3D = Obstacles.between(was, nxt)
	var still: bool = xf.origin.length_squared() < 1e-8 and xf.basis.is_equal_approx(Basis())
	# who is aboard is asked before she moves, against where they are with her
	var riders: Array = [] if still else _riders()
	level = to
	frame = nxt
	_was_inv = was.affine_inverse()
	global_transform = frame
	_sync()
	if still:
		return
	for n in riders:
		if n.has_method("frame_shift"):
			n.frame_shift(xf)
		else:
			(n as Node3D).global_transform = xf * (n as Node3D).global_transform
	moved.emit(xf)

func _sync() -> void:
	plan.set_frame(frame)
	Obstacles.set_frame(_fid, frame)
	_update_decks()

func _riders() -> Array:
	var out: Array = []
	var inv: Transform3D = frame.affine_inverse()
	for g in RIDERS:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D and is_instance_valid(n) and not out.has(n) \
					and _inside(inv * (n as Node3D).global_position):
				out.append(n)
	return out

func _exit_tree() -> void:
	unregister()
	if _fid >= 0:
		Obstacles.drop_frame(_fid)
		_fid = -1
		if kit != null:
			kit.free_all()

## Her way through the water, in the world.
func velocity() -> Vector3:
	return frame.basis * Vector3(0.0, 0.0, -speed)

## A named place, in the world, where it is now.
func spot(k: String) -> Vector3:
	return frame * (spots[k] as Vector3)

func has_spot(k: String) -> bool:
	return spots.has(k)

## `p` in her frame.
func local(p: Vector3) -> Vector3:
	return frame.affine_inverse() * p

## Whether `p` is aboard her: over her deck or inside her hull, from her keel
## to over her mast.
func aboard(p: Vector3) -> bool:
	return p != Vector3.INF and _inside(frame.affine_inverse() * p)

func _inside(l: Vector3) -> bool:
	return bounds.has_point(l)

## `p`, where it was before she last moved, moved with her if it was aboard.
func carried(p: Vector3, xf: Transform3D) -> Vector3:
	return xf * p if p != Vector3.INF and _inside(_was_inv * p) else p

## Her outline on the water, for the map.
func map_outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in deck_poly:
		var p: Vector3 = level * Vector3((v as Vector2).x, 0.0, (v as Vector2).y)
		out.append(Vector2(p.x, p.z))
	return out

func mount(on: bool) -> void:
	occupied = on
	if on:
		cam.current = true
		aim_yaw = heading
		telegraph = clampf(speed / top_speed, 0.0, 1.0)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## How far a man is from taking her conn: from her helm, on her bridge. She is
## boardable for that and nothing else -- anywhere else aboard he is a long
## way from it, however near her middle he stands.
func hull_distance(p: Vector3) -> float:
	if not spots.has("helm") or occupied:
		return INF
	return (frame * (spots["helm"] as Vector3)).distance_to(p) + HELM_REACH

## What `hull_distance` adds, so a man has to be at the helm itself (within a
## metre and a half) to be offered it: the walk-up reach is four and a half.
const HELM_REACH := 3.0

func display_name() -> String:
	return vessel_name

func is_alive() -> bool:
	return alive

func hit_radius() -> float:
	return beam * 0.6

func has_gun() -> bool:
	return false

func mast_height() -> float:
	return roof_y + 24.0

func take_hit(amount: float, _from: Node = null) -> void:
	health = maxf(health - amount, 0.0)

func _unhandled_input(e: InputEvent) -> void:
	if not occupied:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := Sim.mouse_rel(e as InputEventMouseMotion)
		aim_yaw -= mm.x * 0.0026
		aim_pitch = clampf(aim_pitch - mm.y * 0.0020,
			deg_to_rad(-20.0), deg_to_rad(50.0))

func _conn(delta: float) -> void:
	var wh := Sim.strength(&"roll_right") - Sim.strength(&"roll_left")
	helm = move_toward(helm, wh, delta * 1.1)
	var t := Sim.strength(&"pitch_down") - Sim.strength(&"pitch_up")
	telegraph = clampf(telegraph + t * delta * 0.28, -0.2, 1.0)
	if Sim.tapped(&"interact"):
		dismount_requested.emit()
	# from over the island, looking down the deck
	var eye: Vector3 = frame * conn_eye
	var back := Vector3(sin(aim_yaw), 0, cos(aim_yaw))
	cam.global_position = eye + back * 44.0 + Vector3(0, 10.0, 0)
	cam.look_at(eye + Vector3(-sin(aim_yaw) * cos(aim_pitch), sin(aim_pitch),
		-cos(aim_yaw) * cos(aim_pitch)) * 500.0, Vector3.UP)

## A flat painted shape on a deck, `y` up: the four corners in her frame.
func _paint(mat: String, a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float) -> void:
	if not kit._st.has(mat):
		kit._st[mat] = MeshKit.begin()
	MeshKit.quad_n(kit._st[mat], Vector3(a.x, y, a.y), Vector3(b.x, y, b.y),
		Vector3(c.x, y, c.y), Vector3(d.x, y, d.y), Vector3.UP)

## A painted rectangle square to her.
func _paint_rect(mat: String, x0: float, z0: float, x1: float, z1: float, y := -INF) -> void:
	if y == -INF:
		y = deck_y + 0.02
	_paint(mat, Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1), y)

## A tow tractor, low and yellow, `yaw` round from facing the bow.
func _tractor(at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var c: Vector3 = at
	# one box in the field, the size of it
	var hx: float = maxf(absf(cos(yaw)) * 1.1 + absf(sin(yaw)) * 1.8, 1.1)
	var hz: float = maxf(absf(sin(yaw)) * 1.1 + absf(cos(yaw)) * 1.8, 1.1)
	kit.hit(c.x - hx, c.y, c.z - hz, c.x + hx, c.y + 1.1, c.z + hz)
	if not kit._st.has("tractor"):
		kit._st["tractor"] = MeshKit.begin()
	if not kit._st.has("tyre"):
		kit._st["tyre"] = MeshKit.begin()
	var body := [[Vector3(2.2, 0.7, 3.6), Vector3(0, 0.55, 0)], [Vector3(1.6, 0.5, 1.0), Vector3(0, 1.1, 1.0)]]
	for p in body:
		_turned_box("tractor", b, c, p[0], p[1])
	for wx in [-1.05, 1.05]:
		for wz in [-1.2, 1.2]:
			_turned_box("tyre", b, c, Vector3(0.3, 0.6, 0.6), Vector3(wx, 0.3, wz))

func _turned_box(mat: String, b: Basis, c: Vector3, size: Vector3, off: Vector3) -> void:
	if not kit._st.has(mat):
		kit._st[mat] = MeshKit.begin()
	var st: SurfaceTool = kit._st[mat]
	var h: Vector3 = size * 0.5
	var v: Array = []
	for i in 8:
		var q := Vector3(h.x * (1.0 if (i & 1) else -1.0), h.y * (1.0 if (i & 2) else -1.0),
			h.z * (1.0 if (i & 4) else -1.0))
		v.append(c + b * (off + q))
	var mid: Vector3 = c + b * off
	for q in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		MeshKit.quad(st, v[q[0]], v[q[1]], v[q[2]], v[q[3]], mid)

## A flight of stairs from `lo` up to `hi`, along x or z, `half_w` either side
## of its line: a slope that reaches `hi`'s height a step short of it, a level
## step out onto the floor, the steps drawn, and solid under the flight in
## pieces each a little under the slope over it (`CargoShip._stair`).
func _stair(lo: Vector3, hi: Vector3, half_w: float) -> void:
	var dir := Vector3(hi.x - lo.x, 0.0, hi.z - lo.z).normalized()
	var head := Vector3(hi.x, hi.y, hi.z) - dir * 0.6
	kit.stair(lo, head, half_w, "steel")
	kit.ramp(head, hi + dir * 0.3, half_w)
	# the landing at its head, drawn: walked and never seen, the last metre
	# of the flight was a black pit between the top step and the floor
	var end: Vector3 = hi + dir * 0.3
	if absf(dir.x) > absf(dir.z):
		kit.vis("steel", head.x, hi.y - 0.3, hi.z - half_w, end.x, hi.y, hi.z + half_w)
	else:
		kit.vis("steel", hi.x - half_w, hi.y - 0.3, head.z, hi.x + half_w, hi.y, end.z)
	var along_x: bool = absf(dir.x) > absf(dir.z)
	const PIECES := 8
	for k in PIECES:
		var p0: Vector3 = lo.lerp(head, float(k) / PIECES)
		var p1: Vector3 = lo.lerp(head, float(k + 1) / PIECES)
		var top: float = p0.y - 0.4
		if top - lo.y < 0.15:
			continue
		if along_x:
			kit.hit(p0.x, lo.y, lo.z - half_w + 0.02, p1.x, top, lo.z + half_w - 0.02)
		else:
			kit.hit(lo.x - half_w + 0.02, lo.y, p0.z, lo.x + half_w - 0.02, top, p1.z)
	_flights.append([lo, hi, half_w])

## A rail, waist high, solid.
func _rail_z(x: float, z0: float, z1: float, y: float) -> void:
	kit.solid("rail", x - 0.05, y, z0, x + 0.05, y + 1.1, z1)

func _rail_x(z: float, x0: float, x1: float, y: float) -> void:
	kit.solid("rail", x0, y, z - 0.05, x1, y + 1.1, z + 0.05)

## A floor over a rectangle with holes cut out of it (`CargoShip._slab`).
func _slab(mat: String, x0: float, z0: float, x1: float, z1: float, top: float, thick: float,
		holes: Array = []) -> void:
	var xs: Array = [x0, x1]
	var zs: Array = [z0, z1]
	for h in holes:
		for v in [h[0], h[2]]:
			if v > x0 and v < x1 and not xs.has(v):
				xs.append(v)
		for v in [h[1], h[3]]:
			if v > z0 and v < z1 and not zs.has(v):
				zs.append(v)
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var cx: float = (float(xs[i]) + float(xs[i + 1])) * 0.5
			var cz: float = (float(zs[j]) + float(zs[j + 1])) * 0.5
			var holed := false
			for h in holes:
				if cx > float(h[0]) and cx < float(h[2]) and cz > float(h[1]) and cz < float(h[3]):
					holed = true
					break
			if not holed:
				kit.solid(mat, xs[i], top - thick, zs[j], xs[i + 1], top, zs[j + 1])

static func _door(c: float) -> Array:
	return [c, DOOR_W, 0.0, DOOR_H]

static func _win(c: float, wd := 1.3) -> Array:
	return [c, wd, 1.05, 2.25]

## Doorways as floors the width of their walls, for the plan.
func _doors(y: float, along: Array, across: Array) -> void:
	var dw: float = DOOR_W
	for d in along:
		plan.floor_rect(float(d[0]) - 0.2, float(d[1]) - dw * 0.5, float(d[0]) + 0.2,
			float(d[1]) + dw * 0.5, y)
	for d in across:
		plan.floor_rect(float(d[1]) - dw * 0.5, float(d[0]) - 0.2, float(d[1]) + dw * 0.5,
			float(d[0]) + 0.2, y)

## Digits painted flat on the deck, each `px` metres a pixel, reading from
## astern (their tops toward the bow).
func _digits(txt: String, x0: float, z0: float, px: float, y: float) -> void:
	for i in txt.length():
		var g: Array = FONT[int(txt[i])]
		for r in 5:
			for c in 3:
				if String(g[r])[c] == "1":
					var x: float = x0 + (i * 4 + c) * px
					var z: float = z0 + r * px
					_paint_rect("paint_w", x, z, x + px * 0.94, z + px * 0.94, y)

## The same up the side of something, standing out from it: `face` is +1 for
## a face looking to starboard, -1 to port; reading from outside it.
func _digits_on(txt: String, x: float, face: float, z_mid: float, y_top: float, px: float) -> void:
	var w: float = (txt.length() * 4 - 1) * px
	for i in txt.length():
		var g: Array = FONT[int(txt[i])]
		for r in 5:
			for c in 3:
				if String(g[r])[c] != "1":
					continue
				# read from starboard, left is aft (+z); from port, forward
				var u: float = -w * 0.5 + (i * 4 + c) * px
				var z: float = z_mid - u * face
				var yy: float = y_top - r * px
				kit.vis("paint_w", x, yy - px * 0.94, minf(z, z - px * 0.94 * face),
					x + face * 0.06, yy, maxf(z, z - px * 0.94 * face))

func _dome(at: Vector3, r: float) -> void:
	var st: SurfaceTool = kit._st["radome"]
	var rings: Array = []
	for k in 6:
		var a: float = PI * 0.5 * float(k) / 5.0
		rings.append(MeshKit.ring(r * cos(a), r * cos(a), 0.0, 0.0, 2.0, 12))
		var rr: PackedVector3Array = rings[k]
		for i in rr.size():
			rr[i] = at + Vector3(rr[i].x, r * sin(a) + 0.4, rr[i].y)
		rings[k] = rr
	MeshKit.loft(st, rings, at + Vector3(0, r * 0.4, 0), false, true)
	kit.vis("haze", at.x - 0.5, at.y, at.z - 0.5, at.x + 0.5, at.y + 0.42, at.z + 0.5)

## A radar antenna on its pedestal, turning `rate` radians a second.
func _radar(at: Vector3, size: Vector3, rate: float, kind: String) -> void:
	var n := Node3D.new()
	n.name = "Radar"
	n.position = at
	add_child(n)
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(0.5, 0.8, 0.5), Vector3(0, 0.4, 0))
	MeshKit.box(st, Vector3(size.x, size.y, size.z), Vector3(0, 0.8 + size.y * 0.5, 0))
	if kind == "mesh":
		# the big air search: a curved mesh reflector and its feed horn on arms
		for k in 5:
			MeshKit.box(st, Vector3(size.x, 0.06, 0.06), Vector3(0, 0.8 + size.y * float(k) / 4.0, -0.25))
		MeshKit.box(st, Vector3(0.1, 0.1, 2.2), Vector3(0, 0.8 + size.y * 0.5, 1.1))
		MeshKit.box(st, Vector3(0.6, 0.4, 0.4), Vector3(0, 0.8 + size.y * 0.5, 2.2))
	n.add_child(MeshKit.mi(MeshKit.finish(st, kit.mats["haze_dark"] if kind == "mesh"
		else kit.mats["haze"]), "Antenna"))
	_radars.append([n, rate])

func _process(delta: float) -> void:
	for r in _radars:
		var n: Node3D = r[0]
		if is_instance_valid(n):
			n.rotation.y += float(r[1]) * delta
	_tick_visuals(delta)

func _omni(at: Vector3, reach: float, energy: float, col: Color) -> void:
	var l := OmniLight3D.new()
	l.omni_range = reach
	l.light_energy = energy
	l.light_color = col
	l.shadow_enabled = false
	add_child(l)
	l.position = at

func _spot(at: Vector3, look: Vector3, reach: float, angle: float, energy: float) -> void:
	var l := SpotLight3D.new()
	l.spot_range = reach
	l.spot_angle = angle
	l.light_energy = energy
	l.light_color = Color(1.0, 0.95, 0.85)
	l.shadow_enabled = false
	add_child(l)
	l.position = at
	l.look_at(to_global(look), Vector3.UP)

func _materials() -> void:
	var m: Dictionary = kit.mats
	m["haze"] = MeshKit.panelled(Color(0.43, 0.46, 0.49), 0.7, 0.2, 3.0)
	m["haze_dark"] = MeshKit.panelled(Color(0.32, 0.34, 0.37), 0.75, 0.2, 2.0)
	m["hull"] = MeshKit.panelled(Color(0.36, 0.38, 0.41), 0.72, 0.18, 4.0)
	m["boot"] = MeshKit.mat(Color(0.08, 0.08, 0.09), 0.8, 0.0)
	m["anti"] = MeshKit.panelled(Color(0.36, 0.10, 0.08), 0.85, 0.05, 4.0)
	m["flight"] = MeshKit.panelled(Color(0.19, 0.19, 0.20), 0.96, 0.0, 6.0)
	m["stain"] = MeshKit.mat(Color(0.11, 0.11, 0.11), 1.0, 0.0)
	m["hangar_floor"] = MeshKit.panelled(Color(0.30, 0.31, 0.31), 0.9, 0.05, 3.0)
	m["inside"] = MeshKit.panelled(Color(0.70, 0.72, 0.70), 0.7, 0.05, 1.2)
	m["deckhead"] = MeshKit.panelled(Color(0.52, 0.54, 0.54), 0.8, 0.2, 2.4)
	m["tile"] = MeshKit.panelled(Color(0.40, 0.44, 0.46), 0.8, 0.0, 0.6)
	m["paint_w"] = MeshKit.mat(Color(0.86, 0.86, 0.84), 0.9, 0.0)
	m["paint_y"] = MeshKit.mat(Color(0.86, 0.68, 0.10), 0.9, 0.0)
	m["paint_r"] = MeshKit.mat(Color(0.72, 0.10, 0.08), 0.9, 0.0)
	m["paint_g"] = MeshKit.mat(Color(0.12, 0.45, 0.18), 0.9, 0.0)
	m["cable"] = MeshKit.mat(Color(0.12, 0.12, 0.12), 0.4, 0.8)
	m["rail"] = MeshKit.mat(Color(0.55, 0.57, 0.58), 0.6, 0.4)
	m["net"] = MeshKit.mat(Color(0.15, 0.16, 0.15), 0.9, 0.0)
	m["radome"] = MeshKit.mat(Color(0.88, 0.88, 0.86), 0.7, 0.0)
	m["tractor"] = MeshKit.panelled(Color(0.85, 0.66, 0.12), 0.6, 0.2, 0.8)
	m["fire"] = MeshKit.panelled(Color(0.72, 0.12, 0.10), 0.6, 0.2, 0.8)
	m["tyre"] = MeshKit.mat(Color(0.06, 0.06, 0.06), 0.9, 0.0)
	m["bomb"] = MeshKit.panelled(Color(0.30, 0.33, 0.24), 0.7, 0.2, 0.5)
	m["green_lamp"] = MeshKit.mat(Color(0.02, 0.3, 0.02), 0.3, 0.0, Color(0.1, 1.0, 0.2))
	m["amber_lamp"] = MeshKit.mat(Color(0.3, 0.2, 0.02), 0.3, 0.0, Color(1.0, 0.62, 0.08))
	m["blue_lamp"] = MeshKit.mat(Color(0.02, 0.1, 0.3), 0.3, 0.0, Color(0.3, 0.6, 1.0))
	m["red_lamp"] = MeshKit.mat(Color(0.3, 0.02, 0.02), 0.3, 0.0, Color(1.0, 0.08, 0.05))

## Her doors: wide enough that a man coming at one a little off its line
## goes through it (`BoxKit.DOOR_W` is a hut's, with a hand's breadth spare).
const DOOR_W := 1.4

const DOOR_H := 2.15

const FONT := [
	["111", "101", "101", "101", "111"], ["010", "110", "010", "010", "111"],
	["111", "001", "111", "100", "111"], ["111", "001", "111", "001", "111"],
	["101", "101", "111", "001", "001"], ["111", "100", "111", "001", "111"],
	["111", "100", "111", "101", "111"], ["111", "001", "001", "001", "001"],
	["111", "101", "111", "101", "111"], ["111", "101", "111", "001", "111"],
]

var _flights: Array = []

signal dismount_requested()

## Every tick she has moved, by what (`CargoShip.moved`).
signal moved(xf: Transform3D)

var team := 0

var deck: Dictionary = {}

var decks: Array = []

var occupied := false

var alive := true

var health := 9000.0

var cam: Camera3D

var helm := 0.0

var telegraph := 0.0

var speed := 0.0

var aim_yaw := 0.0

var aim_pitch := 0.0

## Her course: where her bow points (radians about the vertical, 0 is -z).
var heading := deg_to_rad(-20.0)

## Her frame in the world, and the same without the sea's heave.
var frame := Transform3D.IDENTITY

var level := Transform3D.IDENTITY

var _heave := 0.0

var _was_inv := Transform3D.IDENTITY

var _fid := -1

var kit: BoxKit

var plan := DeckPlan.new()

## Named places, in her own frame (`spot`).
var spots := {}

const RIDERS := ["walkers", "infantry", "grenades", "ragdolls", "pickups", "bullet_hole",
	"pools", "shells", "cases"]

var _radars: Array = []

var _preview := false
