class_name CargoShip
extends Node3D
## A container ship you can walk all over, under way: steaming through a sea
## at night, for a boarding party to come down onto out of a helicopter.
##
## She is one interior, the way an aircraft's hold is: all of her lives in her
## own frame, and the frame is where she is in the sea now -- her course, and
## her roll, pitch and heave, simulated, not drawn. Her walls and decks and
## stairs are laid once in an interior space of their own in the obstacle
## field, and every question asked near her is carried into it through her
## frame (`Obstacles.make_frame`): so her deck really tilts under a man's
## feet, a round really meets her superstructure where it leans to, and a
## container top really slopes under a man climbing onto it. Her walking
## plan is in the same frame (`DeckPlan.frame`). Whoever and whatever is
## aboard -- the man, the men, grenades, the dead, what was dropped, the
## holes shot in her -- goes with her each tick as her frame moves: a man
## lifted and swung as she rolls, still standing upright on her the way a
## man does. What keeps a place on her of its own (a route, a post, a marker)
## is moved along by `moved`, or asks `spot` each time.
##
## The rain falls straight down through it all, because it is the world's;
## her wake lies on the sea, not on her.
##
## `Ship` is a hull that steams about and fights; nothing stands on it. This is
## the other thing: decks, a hold and a superstructure, every wall and floor of
## it a box in `Obstacles` (which is what stops a man and a round alike, see
## there), every flight of stairs a ramp, and every room written down as it
## is built in a `DeckPlan` so the men aboard can find their way about it.
##
## Laid out in its own frame with no turn, so the frame is the world's moved:
## x across (port negative), z along it (the bow at -z), y up from the sea.
##
##   bow (-85) | forecastle | four bays of containers on the hatch covers,
##   walkways between | open deck | superstructure (36..60): mess, galley,
##   quarters, cabins, and the bridge on top | stern deck (60..82)
##
## Under the containers is the hold (-42..22), seven metres deep, reached by a
## companionway at either end of it. Everything it put into the field it takes
## away again when it goes.

## The main deck's height above the sea, and the superstructure's floors.
const DECK := 10.0
const STOREY := 3.2
const L1 := DECK + STOREY
const L2 := DECK + STOREY * 2.0
const ROOF := DECK + STOREY * 3.0
## The hold's floor.
const HOLD := 3.0
const HOLD_Z := Vector2(-42.0, 22.0)
const HALF_BEAM := 13.0
const BOW_Z := -85.0
const BOW_FULL := -62.0
const STERN_Z := 82.0
## Where the superstructure stands.
const SUP_Z := Vector2(36.0, 60.0)
const SUP_X := 10.5
## The container bays, along z, and the blocks of containers in each across x.
const BAYS := [[-56.0, -42.0], [-36.0, -22.0], [-16.0, -2.0], [4.0, 18.0]]
const BLOCK_X := [[-10.3, -2.8], [2.8, 10.3]]
const CONT_W := 2.44
const CONT_H := 2.6
## The companionways down to the hold: the hole in the deck, and the flight's
## top and foot, at either end.
## The hold's companionway on the deck: a stair down from the port side to
## the hold floor amidships, long enough to walk (about 30 degrees) and open
## over its top half so a man going down it has his head clear of the deck.
const HATCH_X := Vector2(-8.2, -2.8)
const HATCH_HZ := 1.2
## The level step at the head of every flight, out onto the floor: walked up a
## slope straight into a slab's edge, a man met the edge as a wall while his
## feet were still a hand under the floor.
const PLAT := 0.6
const FORE_HATCH_Z := -39.0
const AFT_HATCH_Z := 20.0

var plan := DeckPlan.new()
## Named places, in her own frame: where things happen in the mission. In the
## world, now, from `spot`.
var spots := {}

## Under way: metres a second ahead (her bow, -z in her frame), and what the
## engines are set to. A laden ship gathers and loses way slowly: from twelve
## knots she takes a couple of minutes to come to a stop with the engines off.
var speed := 0.0
var want_speed := 0.0
const ACCEL := 0.05
## Her course: where her bow points (radians about the vertical; 0 is -z in
## the world), and where she is being steered. She comes round slowly, and
## not at all without way on her; and the sea yaws her a little either side
## of it, under way or not.
var heading := 0.0
var want_heading := 0.0
const TURN_RATE := 0.012
## How rough the sea is for her, 0 (flat) to 1 (a storm): her roll, pitch,
## heave and yaw.
var sea_state := 0.5
## Her frame in the world: where she is, which way she faces, and how she lies
## in the sea -- rolled, pitched and lifted by it. Everything of her is in this.
var frame := Transform3D.IDENTITY
## The same without the sea: where she is and her course, level. What holds
## station on her (a helicopter) and what lies on the water (her wake) go by
## this.
var level := Transform3D.IDENTITY
## How she lies in the sea, in her level frame: heave, pitch and roll.
var _sea_xf := Transform3D.IDENTITY
var _was_inv := Transform3D.IDENTITY
## Her own space in the obstacle field.
var _fid := -1
## Every tick she has moved, by what: `xf` takes a place where it was on her to
## where it is now. For whatever keeps a place aboard her in the world -- a
## route, a post, an objective marker -- to move it as well (`carried`).
signal moved(xf: Transform3D)
## What is carried with her when it is aboard: see `_move_to`.
const RIDERS := ["walkers", "infantry", "grenades", "ragdolls", "pickups", "bullet_hole",
	"pools", "shells", "cases"]
var _wake: Array = []
## Thick walls: everything solid here, for the mission to take away (`gone`).
var _boxes: PackedInt32Array = PackedInt32Array()
var _ramps: PackedInt32Array = PackedInt32Array()
var _st := {}
var _mats := {}
var _rng := RandomNumberGenerator.new()
var _lights: Array = []

## Build it with its middle on the sea at `at` (x, z; y is ignored).
func build(at: Vector3) -> void:
	_rng.seed = 41177
	var sea: float = Sim.sea_at(at.x, at.z)
	frame = Transform3D(Basis(), Vector3(at.x, sea, at.z))
	level = frame
	global_transform = frame
	_was_inv = frame.affine_inverse()
	plan.set_frame(frame)
	_materials()
	_hull()
	_bow()
	_main_deck()
	_containers()
	_hold()
	_superstructure()
	_stern()
	_lighting()
	_commit()
	_wake_fx()
	plan.seal()
	# the named places, kept in her own frame from here on
	for k in spots:
		spots[k] = frame.affine_inverse() * (spots[k] as Vector3)
	# all of her solid into a space of her own, which her frame carries about
	_fid = Obstacles.make_frame(_boxes, _ramps, frame, -BOW_Z + 30.0)
	# put about onto her course, if she was given one before she was built
	if absf(want_heading) > 1e-4:
		heading = want_heading
		_move_to(Transform3D(Basis(Vector3.UP, heading), frame.origin), true)

func _ready() -> void:
	# Before everyone aboard moves (the walker, the men, at 0), and before the
	# helicopter flying station on her (-20): they all move against where she
	# is this tick. Not interpolated, like the man on her deck, or the two
	# would be drawn a different fraction of a tick apart and he would swim
	# about on it.
	process_physics_priority = -30
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# drawn on the map, wherever she has got to (`map_outline`)
	add_to_group("map_hulls")

## Her outline on the water, in the world (x, z): for the map.
func map_outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	for l in [Vector3(0.0, 0.0, BOW_Z), Vector3(HALF_BEAM, 0.0, BOW_Z + 22.0),
			Vector3(HALF_BEAM, 0.0, STERN_Z), Vector3(-HALF_BEAM, 0.0, STERN_Z),
			Vector3(-HALF_BEAM, 0.0, BOW_Z + 22.0)]:
		var p: Vector3 = level * l
		out.append(Vector2(p.x, p.z))
	return out

## A named place, in the world, where it is now.
func spot(k: String) -> Vector3:
	return frame * (spots[k] as Vector3)

## `p` in her frame: x across, y up from her waterline, z along her (bow -z).
func local(p: Vector3) -> Vector3:
	return frame.affine_inverse() * p

## Whether `p` is aboard her: over her deck plan or inside her hull, from her
## keel to well over her mast (a man on a rope coming down onto her).
func aboard(p: Vector3) -> bool:
	return p != Vector3.INF and _inside(frame.affine_inverse() * p)

func _inside(l: Vector3) -> bool:
	return absf(l.x) < HALF_BEAM + 1.0 and l.z > BOW_Z - 4.0 and l.z < STERN_Z + 2.0 \
		and l.y > -8.0 and l.y < ROOF + 24.0

## `p`, where it was before she last moved, moved with her if it was aboard
## her; as it was if not. For a `moved` handler.
func carried(p: Vector3, xf: Transform3D) -> Vector3:
	return xf * p if p != Vector3.INF and _inside(_was_inv * p) else p

## Ring the engines: ahead at `mps` metres a second, or stop (0).
func engines(mps: float) -> void:
	want_speed = maxf(mps, 0.0)

## Put her under way at once, at `mps`: as she is found.
func under_way(mps: float) -> void:
	speed = maxf(mps, 0.0)
	want_speed = speed

## Steer for `h` (radians about the vertical, 0 is -z): she comes round to it
## at her own pace.
func steer(h: float) -> void:
	want_heading = h

var _t := 0.0

## How the sea has her at `t`, in her level frame: rolling about her length,
## pitching about her beam, and lifted and dropped -- each two swells, so it
## never quite repeats.
func _sea_at(t: float) -> Transform3D:
	var k: float = sea_state
	var roll: float = deg_to_rad(5.0 * sin(TAU * t / 12.0) + 1.6 * sin(TAU * t / 7.7 + 1.3)) * k
	var pitch: float = deg_to_rad(1.3 * sin(TAU * t / 9.0 + 0.6) + 0.4 * sin(TAU * t / 5.9)) * k
	var heave: float = (0.7 * sin(TAU * t / 10.0 + 2.1) + 0.25 * sin(TAU * t / 6.3)) * k
	return Transform3D(Basis.from_euler(Vector3(pitch, 0.0, roll)), Vector3(0.0, heave, 0.0))

func _physics_process(delta: float) -> void:
	if _fid < 0:
		return
	# moved by something else -- the chart moved under the world, and her
	# with it: that is where she is now
	if not global_transform.is_equal_approx(frame):
		frame = global_transform
		level = frame * _sea_xf.affine_inverse()
		plan.set_frame(frame)
		Obstacles.set_frame(_fid, frame)
	_t += delta
	speed = move_toward(speed, want_speed, ACCEL * delta)
	var k: float = clampf(speed / 6.0, 0.0, 1.0)
	for m in _wake:
		if is_instance_valid(m):
			((m as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("way", k)
	# her course, and the sea yawing her off it and back
	var yaw_sea: float = deg_to_rad(1.4) * sea_state * sin(TAU * _t / 23.0)
	var want: float = want_heading + yaw_sea
	var rate: float = TURN_RATE * clampf(0.25 + speed / 4.0, 0.25, 1.0)
	heading += clampf(wrapf(want - heading, -PI, PI), -rate * delta, rate * delta)
	var b := Basis(Vector3.UP, heading)
	_sea_xf = _sea_at(_t)
	_move_to(Transform3D(b, level.origin + b * Vector3(0.0, 0.0, -speed * delta)))

## Put her level frame at `to`, the sea's hold on her on top of it, and move
## everything that is hers and everyone aboard with her.
func _move_to(to: Transform3D, building := false) -> void:
	# who is aboard is asked before she moves, against where they are with her
	var riders: Array = [] if building else _riders()
	var was: Transform3D = frame
	level = to
	frame = level * _sea_xf
	frame.basis = frame.basis.orthonormalized()
	_was_inv = was.affine_inverse()
	var xf: Transform3D = Obstacles.between(was, frame)
	global_transform = frame
	plan.set_frame(frame)
	Obstacles.set_frame(_fid, frame)
	# her wake on the water, level whatever she is doing
	for m in _wake:
		if is_instance_valid(m):
			(m as Node3D).global_transform = level
	for n in riders:
		# one that knows what else of it has a place in the world moves it all
		if n.has_method("frame_shift"):
			n.frame_shift(xf)
		else:
			(n as Node3D).global_transform = xf * (n as Node3D).global_transform
	moved.emit(xf)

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
	Obstacles.drop_frame(_fid)
	_fid = -1
	for id in _boxes:
		Obstacles.remove(id)
	for id in _ramps:
		Obstacles.remove_ramp(id)
	_boxes = PackedInt32Array()
	_ramps = PackedInt32Array()

## A point in the ship's frame, out in the world.
func w(x: float, y: float, z: float) -> Vector3:
	return frame * Vector3(x, y, z)

# --------------------------------------------------------------- materials
func _materials() -> void:
	_mats["hull"] = MeshKit.panelled(Color(0.10, 0.12, 0.15), 0.55, 0.30, 2.4)
	_mats["boot"] = MeshKit.panelled(Color(0.38, 0.09, 0.07), 0.6, 0.2, 2.4)
	_mats["deck"] = MeshKit.panelled(Color(0.21, 0.27, 0.22), 0.8, 0.15, 1.8)
	_mats["white"] = MeshKit.panelled(Color(0.80, 0.80, 0.76), 0.6, 0.1, 1.2)
	_mats["inside"] = MeshKit.panelled(Color(0.66, 0.68, 0.64), 0.7, 0.05, 1.0)
	_mats["floor"] = MeshKit.panelled(Color(0.30, 0.33, 0.30), 0.75, 0.05, 0.6)
	_mats["rail"] = MeshKit.mat(Color(0.75, 0.62, 0.12), 0.6, 0.3)
	_mats["steel"] = MeshKit.panelled(Color(0.22, 0.24, 0.26), 0.55, 0.5, 1.5)
	_mats["dark"] = MeshKit.mat(Color(0.08, 0.09, 0.10), 0.5, 0.4)
	_mats["crate"] = MeshKit.panelled(Color(0.42, 0.33, 0.20), 0.85, 0.0, 0.5)
	_mats["olive"] = MeshKit.panelled(Color(0.26, 0.30, 0.20), 0.65, 0.2, 0.8)
	_mats["orange"] = MeshKit.panelled(Color(0.85, 0.36, 0.08), 0.5, 0.1, 1.0)
	_mats["screen"] = MeshKit.mat(Color(0.05, 0.15, 0.10), 0.3, 0.0, Color(0.15, 0.85, 0.45))
	_mats["red_lamp"] = MeshKit.mat(Color(0.3, 0.02, 0.02), 0.3, 0.0, Color(1.0, 0.08, 0.05))
	_mats["green_lamp"] = MeshKit.mat(Color(0.02, 0.3, 0.02), 0.3, 0.0, Color(0.1, 1.0, 0.2))
	_mats["white_lamp"] = MeshKit.mat(Color(0.5, 0.5, 0.45), 0.3, 0.0, Color(1.0, 0.95, 0.8))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.25, 0.35, 0.42, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.6
	_mats["glass"] = glass
	var palette := [Color(0.55, 0.12, 0.10), Color(0.12, 0.25, 0.48), Color(0.16, 0.36, 0.22),
		Color(0.72, 0.42, 0.10), Color(0.45, 0.46, 0.47), Color(0.30, 0.18, 0.34)]
	for i in palette.size():
		_mats["cont%d" % i] = MeshKit.panelled(palette[i], 0.6, 0.25, 0.32)

## A box drawn in `mat`, in the ship's frame, from corner to corner.
func _vis(mat: String, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> void:
	if not _st.has(mat):
		_st[mat] = MeshKit.begin()
	var lo := Vector3(minf(x0, x1), minf(y0, y1), minf(z0, z1))
	var hi := Vector3(maxf(x0, x1), maxf(y0, y1), maxf(z0, z1))
	MeshKit.box(_st[mat], hi - lo, (lo + hi) * 0.5)

## The same, and solid: in the field, for men, rounds and everything else.
func _solid(mat: String, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> void:
	if mat != "":
		_vis(mat, x0, y0, z0, x1, y1, z1)
	_hit(x0, y0, z0, x1, y1, z1)

func _hit(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> void:
	var lo := Vector3(minf(x0, x1), minf(y0, y1), minf(z0, z1))
	var hi := Vector3(maxf(x0, x1), maxf(y0, y1), maxf(z0, z1))
	var mid := (lo + hi) * 0.5
	var id: int = Obstacles.add_box(w(mid.x, lo.y, mid.z), (hi.x - lo.x) * 0.5,
		hi.y - lo.y, (hi.z - lo.z) * 0.5)
	_boxes.append(id)

## A turned box, solid, for what is not square to the ship: the bow's rails.
func _solid_turned(mat: String, a: Vector2, b: Vector2, y0: float, y1: float, thick: float) -> void:
	var mid := (a + b) * 0.5
	var span: float = a.distance_to(b)
	var yaw: float = atan2(b.x - a.x, b.y - a.y) - PI * 0.5
	var id: int = Obstacles.add_box(w(mid.x, y0, mid.y), span * 0.5, y1 - y0, thick * 0.5, yaw)
	_boxes.append(id)
	if mat == "":
		return
	if not _st.has(mat):
		_st[mat] = MeshKit.begin()
	var st: SurfaceTool = _st[mat]
	var dir := Vector3(b.x - a.x, 0.0, b.y - a.y).normalized()
	var side := Vector3(-dir.z, 0.0, dir.x) * thick * 0.5
	var p0 := Vector3(a.x, 0.0, a.y)
	var p1 := Vector3(b.x, 0.0, b.y)
	var c := Vector3(mid.x, (y0 + y1) * 0.5, mid.y)
	var v := [p0 - side + Vector3(0, y0, 0), p1 - side + Vector3(0, y0, 0),
		p1 + side + Vector3(0, y0, 0), p0 + side + Vector3(0, y0, 0),
		p0 - side + Vector3(0, y1, 0), p1 - side + Vector3(0, y1, 0),
		p1 + side + Vector3(0, y1, 0), p0 + side + Vector3(0, y1, 0)]
	for q in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		MeshKit.quad(st, v[q[0]], v[q[1]], v[q[2]], v[q[3]], c)

## A floor (a slab, solid) over a rectangle, with holes cut out of it.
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
				_solid(mat, xs[i], top - thick, zs[j], xs[i + 1], top, zs[j + 1])

## A wall along z at `x`, from `z0` to `z1`, `y0` to `y1`, with openings:
## [middle, width, bottom, top] each, bottom and top up from `y0`. A door is
## [middle, 1.0, 0, 2.1]; a window [middle, width, sill, head], glazed.
func _wall_z(mat: String, x: float, z0: float, z1: float, y0: float, y1: float,
		gaps: Array = [], t := 0.2) -> void:
	_wall(mat, true, x, z0, z1, y0, y1, gaps, t)

func _wall_x(mat: String, z: float, x0: float, x1: float, y0: float, y1: float,
		gaps: Array = [], t := 0.2) -> void:
	_wall(mat, false, z, x0, x1, y0, y1, gaps, t)

func _wall(mat: String, along_z: bool, at: float, u0: float, u1: float, y0: float, y1: float,
		gaps: Array, t: float) -> void:
	var sorted: Array = gaps.duplicate()
	sorted.sort_custom(func(a, b) -> bool: return float(a[0]) < float(b[0]))
	var u: float = u0
	for g in sorted:
		var g0: float = float(g[0]) - float(g[1]) * 0.5
		var g1: float = float(g[0]) + float(g[1]) * 0.5
		if g0 > u:
			_wall_piece(mat, along_z, at, u, g0, y0, y1, t)
		# under it and over it
		if float(g[2]) > 0.01:
			_wall_piece(mat, along_z, at, g0, g1, y0, y0 + float(g[2]), t)
		if y0 + float(g[3]) < y1 - 0.01:
			_wall_piece(mat, along_z, at, g0, g1, y0 + float(g[3]), y1, t)
		if float(g[2]) > 0.01:
			# glass in a window: drawn, and nothing to a round
			if along_z:
				_vis("glass", at - 0.02, y0 + float(g[2]), g0, at + 0.02, y0 + float(g[3]), g1)
			else:
				_vis("glass", g0, y0 + float(g[2]), at - 0.02, g1, y0 + float(g[3]), at + 0.02)
		u = g1
	if u < u1:
		_wall_piece(mat, along_z, at, u, u1, y0, y1, t)

func _wall_piece(mat: String, along_z: bool, at: float, u0: float, u1: float, y0: float,
		y1: float, t: float) -> void:
	if u1 - u0 < 0.02 or y1 - y0 < 0.02:
		return
	if along_z:
		_solid(mat, at - t * 0.5, y0, u0, at + t * 0.5, y1, u1)
	else:
		_solid(mat, u0, y0, at - t * 0.5, u1, y1, at + t * 0.5)

## A rail: a top bar and stanchions, waist high, solid (it can be vaulted).
func _rail_z(x: float, z0: float, z1: float, y: float) -> void:
	_solid("rail", x - 0.05, y, z0, x + 0.05, y + 1.1, z1)

func _rail_x(z: float, x0: float, x1: float, y: float) -> void:
	_solid("rail", x0, y, z - 0.05, x1, y + 1.1, z + 0.05)

func _commit() -> void:
	for k in _st:
		var mi := MeshKit.mi(MeshKit.finish(_st[k], _mats[k]), "Ship_%s" % k)
		if k == "glass":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_st.clear()

# -------------------------------------------------------------------- hull
func _hull() -> void:
	var hb: float = HALF_BEAM
	# below the waterline in red, above it the hull's own colour
	_vis("boot", -hb, -7.0, BOW_FULL, hb, 0.6, STERN_Z)
	# up to the underside of the plating: the two tops in one plane flickered
	_vis("hull", -hb - 0.02, 0.6, BOW_FULL, hb + 0.02, DECK - 0.3, STERN_Z)
	# solid all through, except the hold
	_hit(-hb, -7.0, BOW_FULL, hb, DECK, HOLD_Z.x)
	_hit(-hb, -7.0, HOLD_Z.y, hb, DECK, STERN_Z)
	# the hold: its floor, its sides, the deck over it (`_main_deck`)
	_solid("steel", -hb + 2.0, -7.0, HOLD_Z.x, hb - 2.0, HOLD, HOLD_Z.y)
	_hit(-hb, -7.0, HOLD_Z.x, -hb + 2.0, DECK - 0.3, HOLD_Z.y)
	_hit(hb - 2.0, -7.0, HOLD_Z.x, hb, DECK - 0.3, HOLD_Z.y)
	# what the hold's sides look like from inside it
	_vis("steel", -hb + 1.9, HOLD, HOLD_Z.x, -hb + 2.0, DECK - 0.3, HOLD_Z.y)
	_vis("steel", hb - 2.0, HOLD, HOLD_Z.x, hb - 1.9, DECK - 0.3, HOLD_Z.y)
	_vis("steel", -hb, HOLD, HOLD_Z.x - 0.1, hb, DECK - 0.3, HOLD_Z.x)
	_vis("steel", -hb, HOLD, HOLD_Z.y, hb, DECK - 0.3, HOLD_Z.y + 0.1)
	# rails down both sides and across the stern
	_rail_z(-hb + 0.15, BOW_FULL, STERN_Z - 0.2, DECK)
	_rail_z(hb - 0.15, BOW_FULL, STERN_Z - 0.2, DECK)
	_rail_x(STERN_Z - 0.2, -hb + 0.15, hb - 0.15, DECK)

## Half the beam at `z` forward of the full-width part: tapering to the stem.
static func bow_half(z: float) -> float:
	return lerpf(3.0, HALF_BEAM, clampf((z - BOW_Z) / (BOW_FULL - BOW_Z), 0.0, 1.0))

func _bow() -> void:
	if not _st.has("hull"):
		_st["hull"] = MeshKit.begin()
	if not _st.has("deck"):
		_st["deck"] = MeshKit.begin()
	# the flare of the bow: a prism from the waterline up, the stem raked
	var poly := PackedVector2Array([Vector2(-HALF_BEAM, BOW_FULL), Vector2(-3.0, BOW_Z),
		Vector2(0.0, BOW_Z - 3.0), Vector2(3.0, BOW_Z), Vector2(HALF_BEAM, BOW_FULL)])
	var st: SurfaceTool = _st["hull"]
	var c := Vector3(0.0, (DECK - 7.0) * 0.5, (BOW_Z + BOW_FULL) * 0.5)
	for i in poly.size() - 1:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[i + 1]
		MeshKit.quad(st, Vector3(a.x, -7.0, a.y), Vector3(b.x, -7.0, b.y),
			Vector3(b.x, DECK, b.y), Vector3(a.x, DECK, a.y), c)
	# the forecastle deck over it
	var dst: SurfaceTool = _st["deck"]
	for i in range(1, poly.size() - 2):
		MeshKit.tri(dst, Vector3(poly[0].x, DECK, poly[0].y), Vector3(poly[i].x, DECK, poly[i].y),
			Vector3(poly[i + 1].x, DECK, poly[i + 1].y), Vector3(0.0, DECK - 5.0, -70.0))
	MeshKit.tri(dst, Vector3(poly[0].x, DECK, poly[0].y), Vector3(poly[3].x, DECK, poly[3].y),
		Vector3(poly[4].x, DECK, poly[4].y), Vector3(0.0, DECK - 5.0, -70.0))
	# solid in slices, each as wide as the bow is there
	var z: float = BOW_FULL
	while z > BOW_Z + 0.5:
		var z0: float = maxf(z - 3.0, BOW_Z)
		var hw: float = bow_half(z0)
		_hit(-hw, -7.0, z0, hw, DECK, z)
		z = z0
	# rails along the flare and round the stem
	_solid_turned("rail", Vector2(-HALF_BEAM + 0.2, BOW_FULL), Vector2(-2.9, BOW_Z + 0.4), DECK, DECK + 1.1, 0.1)
	_solid_turned("rail", Vector2(HALF_BEAM - 0.2, BOW_FULL), Vector2(2.9, BOW_Z + 0.4), DECK, DECK + 1.1, 0.1)
	_rail_x(BOW_Z + 0.4, -2.9, 2.9, DECK)
	# the windlasses and the bitts
	for sx in [-1.0, 1.0]:
		_solid("dark", sx * 2.0, DECK, -72.0, sx * 5.0, DECK + 1.3, -69.0)
		_solid("steel", sx * 6.0, DECK, -64.5, sx * 6.8, DECK + 0.8, -63.7)
	# the foremast, with its light
	_solid("steel", -0.25, DECK, -77.25, 0.25, DECK + 9.0, -76.75)
	_vis("white_lamp", -0.2, DECK + 9.0, -77.2, 0.2, DECK + 9.4, -76.8)
	spots["lz_bow"] = w(0.0, DECK, -66.0)
	plan.floor_rect(-9.5, -68.0, 9.5, BOW_FULL, DECK)
	plan.floor_rect(-6.5, -76.0, 6.5, -68.0, DECK)

# ---------------------------------------------------------------- main deck
func _main_deck() -> void:
	var hb: float = HALF_BEAM - 0.4
	# the deck plating, over the solid hull and the hold alike
	# The aft companionway is dogged shut from below: the way into the hold
	# is the forward one, the length of the container deck away.
	var holes: Array = [[HATCH_X.x, FORE_HATCH_Z - HATCH_HZ, HATCH_X.y, FORE_HATCH_Z + HATCH_HZ]]
	_slab("deck", -HALF_BEAM, HOLD_Z.x, HALF_BEAM, HOLD_Z.y, DECK, 0.3, holes)
	_solid("steel", HATCH_X.x, DECK, AFT_HATCH_Z - HATCH_HZ, HATCH_X.y, DECK + 0.35, AFT_HATCH_Z + HATCH_HZ)
	for k in 4:
		_vis("dark", HATCH_X.x + 0.4 + k * 1.3, DECK + 0.35, AFT_HATCH_Z - 0.15,
			HATCH_X.x + 1.2 + k * 1.3, DECK + 0.42, AFT_HATCH_Z + 0.15)
	_vis("deck", -HALF_BEAM, DECK - 0.3, BOW_FULL, HALF_BEAM, DECK, HOLD_Z.x)
	_vis("deck", -HALF_BEAM, DECK - 0.3, HOLD_Z.y, HALF_BEAM, DECK, STERN_Z)
	# rails round the companionway, open at the head of the stair (port)
	_rail_x(FORE_HATCH_Z - HATCH_HZ - 0.05, HATCH_X.x, HATCH_X.y + 0.1, DECK)
	_rail_x(FORE_HATCH_Z + HATCH_HZ + 0.05, HATCH_X.x, HATCH_X.y + 0.1, DECK)
	_rail_z(HATCH_X.y + 0.05, FORE_HATCH_Z - HATCH_HZ - 0.05, FORE_HATCH_Z + HATCH_HZ + 0.05, DECK)
	# forward of the first bay, the full width
	plan.floor_rect(-hb, BOW_FULL, hb, float(BAYS[0][0]), DECK)
	# each bay: the aisle up the middle and the walkways down the sides
	for b in BAYS:
		plan.floor_rect(-2.6, b[0], 2.6, b[1], DECK)
		plan.floor_rect(-hb, b[0], -10.5, b[1], DECK)
		plan.floor_rect(10.5, b[0], hb, b[1], DECK)
	# the walkways across between the bays, round the companionways
	for k in BAYS.size() - 1:
		var z0: float = BAYS[k][1]
		var z1: float = BAYS[k + 1][0]
		if FORE_HATCH_Z > z0 and FORE_HATCH_Z < z1:
			_round_hatch(z0, z1, FORE_HATCH_Z, hb)
		else:
			plan.floor_rect(-hb, z0, hb, z1, DECK)
	# open deck aft of the containers, in front of the superstructure
	_round_hatch(float(BAYS[BAYS.size() - 1][1]), SUP_Z.x - 0.1, AFT_HATCH_Z, hb)
	# down each side of the superstructure, outside it
	plan.floor_rect(-hb, SUP_Z.x - 0.1, -SUP_X - 0.1, SUP_Z.y + 0.1, DECK)
	plan.floor_rect(SUP_X + 0.1, SUP_Z.x - 0.1, hb, SUP_Z.y + 0.1, DECK)
	# a little cover on the open deck: drums, a hose reel, a deck box
	for p in [[-8.0, 24.0], [-4.5, 31.0], [8.5, 27.5], [-11.0, -18.5], [11.0, 0.5], [1.0, -41.2]]:
		_solid("orange", p[0] - 0.6, DECK, p[1] - 0.6, p[0] + 0.6, DECK + 1.0, p[1] + 0.6)
	spots["fore_hatch"] = w(HATCH_X.x - 1.2, DECK, FORE_HATCH_Z)
	spots["aft_hatch"] = w((HATCH_X.x + HATCH_X.y) * 0.5, DECK, AFT_HATCH_Z)
	spots["fore_deck"] = w(0.0, DECK, -45.0)
	spots["mid_deck"] = w(0.0, DECK, -19.0)
	spots["aft_deck"] = w(0.0, DECK, 26.0)

## A walkway across with a companionway's hole in it: four rectangles round.
func _round_hatch(z0: float, z1: float, hz: float, hb: float) -> void:
	plan.floor_rect(-hb, z0, HATCH_X.x, z1, DECK)
	plan.floor_rect(HATCH_X.x, z0, HATCH_X.y + 0.3, hz - HATCH_HZ - 0.15, DECK)
	plan.floor_rect(HATCH_X.x, hz + HATCH_HZ + 0.15, HATCH_X.y + 0.3, z1, DECK)
	plan.floor_rect(HATCH_X.y + 0.3, z0, hb, z1, DECK)

# --------------------------------------------------------------- containers
func _containers() -> void:
	for bi in BAYS.size():
		var b: Array = BAYS[bi]
		var z0: float = float(b[0]) + 0.9
		var z1: float = float(b[1]) - 0.9
		for blk in BLOCK_X:
			var x: float = float(blk[0])
			var cols: int = int(round((float(blk[1]) - float(blk[0])) / CONT_W))
			for c in cols:
				var cx0: float = x + float(c) * CONT_W
				var cx1: float = cx0 + CONT_W - 0.06
				# lower next to the aisle, so there is something to see over
				var inner: bool = (blk[0] < 0.0 and c == cols - 1) or (blk[0] > 0.0 and c == 0)
				var n: int = _rng.randi_range(1, 2) if inner else _rng.randi_range(2, 3)
				# the second bay's inner rows one high: a man posted up there
				if inner and bi == 1:
					n = 1
				for k in n:
					var m: String = "cont%d" % _rng.randi_range(0, 5)
					_vis(m, cx0, DECK + k * CONT_H, z0, cx1, DECK + (k + 1) * CONT_H - 0.04, z1)
					# the doors at the aft end, a shade darker
					_vis("dark", cx0 + 0.1, DECK + k * CONT_H + 0.15, z1, cx1 - 0.1,
						DECK + (k + 1) * CONT_H - 0.2, z1 + 0.06)
				_hit(cx0, DECK, z0, cx1, DECK + n * CONT_H, z1)
				# one on its own on top of the inner row, for a man up there
				if inner and n == 1 and bi == 1:
					var up: float = DECK + CONT_H
					plan.floor_rect(cx0 + 0.2, z0 + 0.3, cx1 - 0.2, z1 - 0.3, up)
					spots["perch_%d" % (1 if blk[0] < 0.0 else 2)] = w((cx0 + cx1) * 0.5, up, (z0 + z1) * 0.5)
	# lashing bridges: a catwalk on frames across the ends of each bay, high
	for b in BAYS:
		for zz in [float(b[0]) + 0.3, float(b[1]) - 0.3]:
			_vis("steel", -12.6, DECK + 2.4, zz - 0.25, 12.6, DECK + 2.55, zz + 0.25)

# --------------------------------------------------------------------- hold
func _hold() -> void:
	var y: float = HOLD
	var x0: float = -HALF_BEAM + 2.4
	var x1: float = HALF_BEAM - 2.4
	# the cargo: what this is all about, under a tarpaulin on its cradles in
	# the middle of the hold. Long olive cases, stencilled, on frames.
	var cz: Vector2 = Vector2(-6.0, 2.0)
	_solid("steel", -2.5, y, cz.x, 2.5, y + 0.4, cz.y)
	for k in 3:
		var cx: float = -1.6 + k * 1.6
		_solid("olive", cx - 0.7, y + 0.4, cz.x + 0.3, cx + 0.7, y + 1.6, cz.y - 0.3)
		_vis("white", cx - 0.72, y + 1.0, cz.x + 1.0, cx + 0.72, y + 1.2, cz.x + 1.6)
	_solid("olive", -1.0, y + 1.6, cz.x + 1.0, 1.0, y + 2.6, cz.y - 1.0)
	spots["cargo"] = w(0.0, y, cz.y + 0.9)
	spots["cargo_look"] = w(0.0, y + 1.2, (cz.x + cz.y) * 0.5)
	# crates and containers stowed down both sides, with gaps between to hide in
	var stows: Array = [[-35.0, -29.0], [-25.0, -19.0], [-15.0, -9.0], [-5.0, 1.0], [5.0, 11.0]]
	for s in stows:
		for sx in [-1.0, 1.0]:
			var h: float = _rng.randf_range(1.6, 3.2)
			var a: float = 7.6 * sx
			var b: float = (HALF_BEAM - 2.1) * sx
			_solid("crate" if _rng.randf() < 0.5 else "cont%d" % _rng.randi_range(0, 5),
				a, y, s[0], b, y + h, s[1])
	# a few low crates out in the lanes to get down behind
	for p in [[-5.5, -32.0], [5.8, -22.0], [-6.0, -13.5], [6.0, 8.0], [-5.8, 14.0]]:
		_solid("crate", p[0] - 0.7, y, p[1] - 0.7, p[0] + 0.7, y + 1.0, p[1] + 0.7)
	# lamps in the deckhead
	for lz in [-34.0, -18.0, -2.0, 14.0]:
		_vis("white_lamp", -0.4, DECK - 0.5, lz - 0.2, 0.4, DECK - 0.35, lz + 0.2)
	# where a man can walk: the lanes, split round the cargo, and the gaps
	# between the stowed cargo down the sides
	plan.floor_rect(-7.4, -37.8, 7.4, cz.x - 0.2, y)
	plan.floor_rect(-7.4, cz.y + 0.2, 7.4, 17.8, y)
	plan.floor_rect(-7.4, cz.x - 0.2, -2.7, cz.y + 0.2, y)
	plan.floor_rect(2.7, cz.x - 0.2, 7.4, cz.y + 0.2, y)
	# round the stair at the forward end: ahead of it, beside its foot, and
	# behind its head under the deck
	plan.floor_rect(x0, -41.6, x1, FORE_HATCH_Z - 1.0, y)
	plan.floor_rect(4.2, FORE_HATCH_Z - 1.0, x1, -37.8, y)
	plan.floor_rect(x0, FORE_HATCH_Z - 1.0, HATCH_X.x - 0.5, -37.8, y)
	plan.floor_rect(x0, 17.8, x1, 21.6, y)
	# and the ends of the side lanes beyond the first and last stows
	plan.floor_rect(x0, -37.8, -7.4, -35.0, y)
	plan.floor_rect(7.4, -37.8, x1, -35.0, y)
	plan.floor_rect(x0, 11.0, -7.4, 17.8, y)
	plan.floor_rect(7.4, 11.0, x1, 17.8, y)
	for k in stows.size() - 1:
		plan.floor_rect(x0, stows[k][1], -7.4, stows[k + 1][0], y)
		plan.floor_rect(7.4, stows[k][1], x1, stows[k + 1][0], y)
	# the way down, last, so its ends find the floors either side of them:
	# from the head of the companionway on the port side down to the hold
	# floor amidships (the aft hatch is shut)
	_stair(Vector3(4.0, y, FORE_HATCH_Z), Vector3(HATCH_X.x, DECK, FORE_HATCH_Z), 0.85)
	spots["hold_fore"] = w(0.0, y, -30.0)
	spots["hold_mid"] = w(0.0, y, -12.0)
	spots["hold_aft"] = w(0.0, y, 12.0)

## A flight of stairs from `lo` up to `hi`, along x or z, `half_w` either
## side of the line: a slope that reaches `hi`'s height a step short of it, a
## level step from there onto the floor (it runs on under the floor's edge,
## so there is no lip to meet), the steps drawn solid down to `lo`'s floor,
## and solid under it -- in pieces, each a little under the slope over it, so
## it stops a man walking in under the flight and never one walking up it.
## Added to the plan as one flight.
func _stair(lo: Vector3, hi: Vector3, half_w: float) -> void:
	var dir := Vector3(hi.x - lo.x, 0.0, hi.z - lo.z).normalized()
	var head := Vector3(hi.x, hi.y, hi.z) - dir * PLAT
	_ramp_between(lo, head, half_w)
	_ramp_between(head, hi + dir * 0.3, half_w)
	_steps(lo, head, half_w)
	var along_x: bool = absf(dir.x) > absf(dir.z)
	var e: Vector3 = hi + dir * 0.3
	# (drawn to the floor's edge, not under it: two tops in one plane flicker)
	if along_x:
		_vis("steel", head.x, lo.y, lo.z - half_w, hi.x, hi.y, lo.z + half_w)
	else:
		_vis("steel", lo.x - half_w, lo.y, head.z, lo.x + half_w, hi.y, hi.z)
	const PIECES := 8
	for k in PIECES + 1:
		var p0: Vector3 = lo.lerp(head, float(k) / PIECES) if k < PIECES else head
		var p1: Vector3 = lo.lerp(head, float(k + 1) / PIECES) if k < PIECES else e
		var top: float = p0.y - 0.4
		if top - lo.y < 0.15:
			continue
		if along_x:
			_hit(p0.x, lo.y, lo.z - half_w + 0.02, p1.x, top, lo.z + half_w - 0.02)
		else:
			_hit(lo.x - half_w + 0.02, lo.y, p0.z, lo.x + half_w - 0.02, top, p1.z)
	plan.flight(lo, hi, half_w)

## A sloping floor between `a` and `b`, along x or z (`Obstacles.add_ramp`).
func _ramp_between(a: Vector3, b: Vector3, half_w: float) -> void:
	var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
	var mid: Vector3 = (a + b) * 0.5
	var half_l: float = (absf(b.x - a.x) if along_x else absf(b.z - a.z)) * 0.5
	# a ramp's first height is at its near end: low x for one turned a
	# quarter (its z is the world's x), low z for one not turned
	var a_near: bool = a.x < b.x if along_x else a.z < b.z
	var y_near: float = (a.y if a_near else b.y) + global_position.y
	var y_far: float = (b.y if a_near else a.y) + global_position.y
	_ramps.append(Obstacles.add_ramp(w(mid.x, 0.0, mid.z), PI * 0.5 if along_x else 0.0,
		half_w, half_l, y_near, y_far))

## Steps up a flight from `a` to `b` (one of them lower), drawn only -- the
## ramp under them is what is walked on -- and drawn solid, each from the
## foot's floor up to its tread.
func _steps(a: Vector3, b: Vector3, half_w: float) -> void:
	var lo: Vector3 = a if a.y < b.y else b
	var hi: Vector3 = b if a.y < b.y else a
	var n: int = maxi(2, int(round((hi.y - lo.y) / 0.2)))
	var along_x: bool = absf(hi.x - lo.x) > absf(hi.z - lo.z)
	for i in n:
		var p0: Vector3 = lo.lerp(hi, float(i) / float(n))
		var p1: Vector3 = lo.lerp(hi, float(i + 1) / float(n))
		var ty: float = p1.y
		if along_x:
			_vis("steel", p0.x, lo.y, p0.z - half_w, p1.x, ty, p0.z + half_w)
		else:
			_vis("steel", p0.x - half_w, lo.y, p0.z, p0.x + half_w, ty, p1.z)

# ----------------------------------------------------------- superstructure
func _superstructure() -> void:
	var z0: float = SUP_Z.x
	var z1: float = SUP_Z.y
	var x: float = SUP_X
	var t := 0.2
	# floors: the first and the bridge deck with the stairwells cut out, roof
	_slab("floor", -x, z0, x, z1, L1, 0.3, [[2.9, 53.1, 8.6, 54.9]])
	_slab("floor", -x, z0, x, z1, L2, 0.3, [[2.4, 57.7, 8.6, 59.5]])
	_slab("white", -x - 0.3, z0 - 0.3, x + 0.3, z1 + 0.3, ROOF, 0.35)
	_vis("floor", -x, DECK, z0, x, DECK + 0.05, z1)
	for lv in 3:
		var fy: float = DECK + STOREY * lv
		var top: float = fy + STOREY - (0.3 if lv < 2 else 0.35)
		# outside walls
		var front: Array = []
		var back: Array = []
		var sides: Array = []
		if lv == 0:
			front = [_door(0.0), _win(-6.0), _win(6.0)]
			back = [_door(0.0), _win(-6.0)]
			sides = [_win(42.0), _win(52.0)]
		elif lv == 1:
			front = [_win(-6.0), _win(-3.0), _win(3.0), _win(6.0)]
			back = [_win(-6.0), _win(6.0)]
			sides = [_win(40.0), _win(46.0), _win(52.0)]
		else:
			# the bridge: glass right across the front and round the sides
			for k in 8:
				front.append([-8.4 + k * 2.4, 2.1, 1.1, 2.7])
			back = [_win(-6.0)]
			sides = [[40.0, 6.0, 1.1, 2.7], _win(56.0)]
		_wall_x("white", z0, -x - t * 0.5, x + t * 0.5, fy, top, front)
		_wall_x("white", z1, -x - t * 0.5, x + t * 0.5, fy, top, back)
		_wall_z("white", -x, z0 + t * 0.5, z1 - t * 0.5, fy, top, sides)
		_wall_z("white", x, z0 + t * 0.5, z1 - t * 0.5, fy, top, sides)
	# ---- main deck level: corridor fore and aft, mess and galley to port,
	# quarters, a store and the stairs to starboard
	var y0: float = DECK
	var h0: float = L1 - 0.3
	_wall_z("inside", -1.2, z0 + 0.1, z1 - 0.1, y0, h0, [_door(42.0), _door(54.0)])
	_wall_z("inside", 1.2, z0 + 0.1, z1 - 0.1, y0, h0, [_door(42.0), _door(50.3), _door(56.0)])
	_wall_x("inside", 48.0, -x + 0.1, -1.3, y0, h0, [_door(-6.0)])
	_wall_x("inside", 48.0, 1.3, x - 0.1, y0, h0)
	_wall_x("inside", 52.75, 1.3, x - 0.1, y0, h0)
	# the mess: tables and benches
	for tz in [39.0, 43.5]:
		for tx in [-7.5, -4.0]:
			_solid("steel", tx - 0.9, y0, tz - 0.6, tx + 0.9, y0 + 0.78, tz + 0.6)
	# the galley: ranges and benches down its walls
	_solid("steel", -10.3, y0, 49.0, -8.8, y0 + 0.95, 59.0)
	_solid("steel", -5.0, y0, 51.0, -3.6, y0 + 0.95, 57.0)
	# quarters: bunks along the side
	for bz in [37.5, 41.0, 44.5]:
		_solid("olive", 8.4, y0, bz - 1.0, 10.3, y0 + 1.6, bz + 1.0)
	# the store: shelving
	_solid("crate", 5.0, y0, 48.3, 10.3, y0 + 2.0, 49.4)
	spots["mess"] = w(-6.0, y0, 45.5)
	spots["galley"] = w(-6.0, y0, 55.0)
	spots["quarters"] = w(5.0, y0, 40.0)
	spots["corridor0"] = w(0.0, y0, 48.0)
	spots["aft_door"] = w(0.0, y0, 61.5)
	spots["front_door"] = w(0.0, y0, 34.5)
	plan.floor_rect(-1.1, z0 + 0.1, 1.1, z1 - 0.1, y0)
	plan.floor_rect(-x + 0.1, z0 + 0.1, -1.3, 47.9, y0)
	plan.floor_rect(-x + 0.1, 48.1, -1.3, z1 - 0.1, y0)
	plan.floor_rect(1.3, z0 + 0.1, x - 0.1, 47.9, y0)
	plan.floor_rect(1.3, 48.1, x - 0.1, 52.65, y0)
	plan.floor_rect(1.3, 52.85, 2.4, 55.0, y0)
	plan.floor_rect(1.3, 55.0, 2.9, z1 - 0.1, y0)
	plan.floor_rect(2.9, 55.0, x - 0.1, z1 - 0.1, y0)
	_doors(y0, [[-1.2, 42.0], [-1.2, 54.0], [1.2, 42.0], [1.2, 50.3], [1.2, 56.0]], [[48.0, -6.0]])
	# out onto the deck, fore and aft
	plan.floor_rect(-DOOR_W * 0.5, z0 - 0.1, DOOR_W * 0.5, z0 + 0.1, y0)
	plan.floor_rect(-DOOR_W * 0.5, z1 - 0.1, DOOR_W * 0.5, z1 + 0.1, y0)
	# ---- the first deck: cabins either side of the corridor
	var y1: float = L1
	var h1: float = L2 - 0.3
	_wall_z("inside", -1.2, z0 + 0.1, z1 - 0.1, y1, h1, [_door(42.0), _door(54.0)])
	_wall_z("inside", 1.2, z0 + 0.1, z1 - 0.1, y1, h1, [_door(42.0), _door(50.3), _door(56.0)])
	_wall_x("inside", 48.0, -x + 0.1, -1.3, y1, h1)
	_wall_x("inside", 48.0, 1.3, x - 0.1, y1, h1)
	_wall_x("inside", 52.75, 1.3, x - 0.1, y1, h1)
	for cab in [[-10.3, 37.0], [-10.3, 49.0], [8.4, 37.0]]:
		_solid("olive", cab[0], y1, cab[1], cab[0] + 1.9, y1 + 0.9, cab[1] + 2.2)
		_solid("crate", cab[0] + (0.0 if cab[0] < 0.0 else 0.4), y1, cab[1] + 6.0,
			cab[0] + 1.5, y1 + 1.4, cab[1] + 7.0)
	spots["cabin_port"] = w(-5.5, y1, 43.0)
	spots["cabin_stbd"] = w(5.5, y1, 43.0)
	spots["corridor1"] = w(0.0, y1, 46.0)
	plan.floor_rect(-1.1, z0 + 0.1, 1.1, z1 - 0.1, y1)
	plan.floor_rect(-x + 0.1, z0 + 0.1, -1.3, 47.9, y1)
	plan.floor_rect(-x + 0.1, 48.1, -1.3, z1 - 0.1, y1)
	plan.floor_rect(1.3, z0 + 0.1, x - 0.1, 47.9, y1)
	plan.floor_rect(1.3, 48.1, x - 0.1, 52.65, y1)
	plan.floor_rect(8.6, 52.85, x - 0.1, z1 - 0.1, y1)
	plan.floor_rect(1.3, 55.0, 8.6, 57.6, y1)
	_doors(y1, [[-1.2, 42.0], [-1.2, 54.0], [1.2, 42.0], [1.2, 50.3], [1.2, 56.0]], [])
	# ---- the bridge deck: the wheelhouse right across the front, the chart
	# room behind it to port, the stairs to starboard
	var y2: float = L2
	var h2: float = ROOF - 0.35
	_wall_x("inside", 52.75, -x + 0.1, x - 0.1, y2, h2, [_door(-6.0), _door(2.2)])
	_wall_z("inside", 1.2, 52.85, z1 - 0.1, y2, h2)
	# the consoles under the windows, and the engine controls in the middle
	_solid("steel", -8.5, y2, 37.0, 8.5, y2 + 1.05, 38.2)
	_vis("screen", -8.0, y2 + 1.05, 37.2, -2.0, y2 + 1.1, 37.9)
	_vis("screen", 2.0, y2 + 1.05, 37.2, 8.0, y2 + 1.1, 37.9)
	_solid("dark", -0.9, y2, 39.6, 0.9, y2 + 1.15, 40.4)
	_vis("red_lamp", -0.5, y2 + 1.15, 39.8, 0.5, y2 + 1.22, 40.2)
	# the chart table
	_solid("steel", -7.5, y2, 55.0, -4.5, y2 + 0.95, 57.0)
	spots["bridge"] = w(0.0, y2, 45.0)
	spots["helm"] = w(0.0, y2, 41.2)
	spots["helm_look"] = w(0.0, y2 + 1.1, 40.0)
	spots["chart_room"] = w(-6.0, y2, 54.0)
	spots["bridge_port"] = w(-8.0, y2, 41.0)
	spots["bridge_stbd"] = w(8.0, y2, 41.0)
	plan.floor_rect(-x + 0.1, 38.3, x - 0.1, 52.65, y2)
	plan.floor_rect(-x + 0.1, z0 + 0.1, -8.6, 38.3, y2)
	plan.floor_rect(8.6, z0 + 0.1, x - 0.1, 38.3, y2)
	plan.floor_rect(-x + 0.1, 52.85, 1.1, z1 - 0.1, y2)
	plan.floor_rect(1.3, 52.85, 2.9, 57.6, y2)
	plan.floor_rect(1.3, 57.6, 2.4, z1 - 0.1, y2)
	plan.floor_rect(2.9, 52.85, x - 0.1, 57.6, y2)
	_doors(y2, [], [[52.75, -6.0], [52.75, 2.2]])
	# ---- the stairs: main deck up to the first, the first up to the bridge
	_stair(Vector3(2.4, y0, 54.0), Vector3(8.6, y1, 54.0), 0.8)
	_stair(Vector3(8.6, y1, 58.6), Vector3(2.4, y2, 58.6), 0.8)
	# rails round the stairwells where a man could step off into them
	_rail_x(53.0, 2.9, 8.6, y1)
	_rail_x(55.0, 2.9, 8.6, y1)
	_rail_z(2.85, 53.0, 55.0, y1)
	_rail_x(57.6, 2.4, 8.6, y2)
	_rail_z(8.65, 57.6, 59.6, y2)
	# ---- on top: the funnel, the mast, the radars, the lights
	_solid("white", -2.2, ROOF, 53.0, 2.2, ROOF + 7.5, 58.5)
	_vis("dark", -2.3, ROOF + 6.6, 52.9, 2.3, ROOF + 7.6, 58.6)
	_vis("steel", -0.2, ROOF, 44.0, 0.2, ROOF + 6.0, 44.4)
	_vis("steel", -2.5, ROOF + 4.5, 44.0, 2.5, ROOF + 4.7, 44.4)
	_vis("dark", -1.6, ROOF + 6.0, 43.9, 1.6, ROOF + 6.2, 44.5)
	_vis("white_lamp", -0.15, ROOF + 6.2, 44.05, 0.15, ROOF + 6.5, 44.35)
	# port red, starboard green, on the bridge wings
	_vis("red_lamp", -x - 0.4, L2 + 2.3, 37.0, -x - 0.1, L2 + 2.6, 37.4)
	_vis("green_lamp", x + 0.1, L2 + 2.3, 37.0, x + 0.4, L2 + 2.6, 37.4)
	# a lifeboat each side, hung on its davits over the side passage
	for sx in [-1.0, 1.0]:
		_solid("orange", sx * (x + 0.4), L1 + 0.6, 44.0, sx * (x + 2.4), L1 + 2.4, 53.0)
		_vis("white", sx * (x + 0.5), L1 + 2.4, 44.5, sx * (x + 2.3), L1 + 2.6, 52.5)
	spots["lights_fore"] = w(0.0, ROOF - 0.5, z0 - 0.3)

# -------------------------------------------------------------------- wake
## The water she disturbs: a bow wave curling off either side of her stem and
## a wake of broken water spreading astern, both drawn as foam that streams
## past at her speed and fades out as she loses way (`way`).
const FOAM_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float way = 1.0;
uniform float rate = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 q = vec2(UV.x * 6.0, UV.y * 18.0 - TIME * rate * way * 3.0);
	float f = n2(q) * 0.6 + n2(q * 2.3) * 0.4;
	// thickest along the middle of the strip and at its start, gone at its end
	float edge = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float fade = pow(1.0 - UV.y, 1.6);
	float a = smoothstep(0.42, 0.75, f) * edge * fade * way;
	// lit like the sea it is on: white water in her lights, grey in the dark
	ALBEDO = vec3(0.85, 0.9, 0.92);
	ROUGHNESS = 0.85;
	ALPHA = a * 0.7;
}
"""

func _wake_fx() -> void:
	var sh := Shader.new()
	sh.code = FOAM_SHADER
	# astern: a strip widening from her beam to three times it
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	for i in n:
		var t0: float = float(i) / n
		var t1: float = float(i + 1) / n
		var z0: float = STERN_Z - 2.0 + t0 * 260.0
		var z1: float = STERN_Z - 2.0 + t1 * 260.0
		var w0: float = lerpf(HALF_BEAM * 0.8, HALF_BEAM * 3.0, t0)
		var w1: float = lerpf(HALF_BEAM * 0.8, HALF_BEAM * 3.0, t1)
		var a := Vector3(-w0, 0.35, z0)
		var b := Vector3(w0, 0.35, z0)
		var c := Vector3(w1, 0.35, z1)
		var e := Vector3(-w1, 0.35, z1)
		for v in [[a, Vector2(0, t0)], [b, Vector2(1, t0)], [c, Vector2(1, t1)],
				[a, Vector2(0, t0)], [c, Vector2(1, t1)], [e, Vector2(0, t1)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	_wake.append(_foam(st.commit(), sh, 0.7))
	# the bow wave: along each side from the stem aft, flaring out
	for sx in [-1.0, 1.0]:
		var sb := SurfaceTool.new()
		sb.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in n:
			var t0: float = float(i) / n
			var t1: float = float(i + 1) / n
			var z0: float = BOW_Z + 1.0 + t0 * 120.0
			var z1: float = BOW_Z + 1.0 + t1 * 120.0
			var x0: float = bow_half(z0) + 0.2
			var x1: float = bow_half(z1) + 0.2
			var o0: float = x0 + 1.5 + t0 * 9.0
			var o1: float = x1 + 1.5 + t1 * 9.0
			var a := Vector3(sx * x0, 0.4, z0)
			var b := Vector3(sx * o0, 0.4, z0)
			var c := Vector3(sx * o1, 0.4, z1)
			var e := Vector3(sx * x1, 0.4, z1)
			for v in [[a, Vector2(0.2, t0)], [b, Vector2(1, t0)], [c, Vector2(1, t1)],
					[a, Vector2(0.2, t0)], [c, Vector2(1, t1)], [e, Vector2(0.2, t1)]]:
				sb.set_uv(v[1])
				sb.add_vertex(v[0])
		_wake.append(_foam(sb.commit(), sh, 2.0))

func _foam(mesh: Mesh, sh: Shader, rate: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("rate", rate)
	m.set_shader_parameter("way", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# on the sea, not on her: kept to her level frame as she rolls (`_move_to`)
	mi.top_level = true
	add_child(mi)
	mi.global_transform = level
	return mi

## A doorway in a wall, and a window: see `_wall`.
const DOOR_W := 1.3

static func _door(c: float) -> Array:
	return [c, DOOR_W, 0.0, 2.1]

static func _win(c: float, wd := 1.4) -> Array:
	return [c, wd, 1.0, 2.2]

## The doorways, as floors the width of their walls: `along` doors in walls
## along z ([x, z]), `across` doors in walls across x ([z, x]).
func _doors(y: float, along: Array, across: Array) -> void:
	for d in along:
		plan.floor_rect(float(d[0]) - 0.1, float(d[1]) - DOOR_W * 0.5, float(d[0]) + 0.1,
			float(d[1]) + DOOR_W * 0.5, y)
	for d in across:
		plan.floor_rect(float(d[1]) - DOOR_W * 0.5, float(d[0]) - 0.1, float(d[1]) + DOOR_W * 0.5,
			float(d[0]) + 0.1, y)

# -------------------------------------------------------------------- stern
func _stern() -> void:
	var hb: float = HALF_BEAM - 0.4
	# the mooring deck: winches, bitts and the fairleads
	for sx in [-1.0, 1.0]:
		_solid("dark", sx * 3.0, DECK, 70.0, sx * 6.5, DECK + 1.4, 73.0)
		_solid("steel", sx * 9.5, DECK, 77.0, sx * 10.4, DECK + 0.8, 77.9)
		_solid("steel", sx * 9.5, DECK, 64.0, sx * 10.4, DECK + 0.8, 64.9)
	# the stern light
	_vis("white_lamp", -0.2, DECK + 1.2, STERN_Z - 0.4, 0.2, DECK + 1.5, STERN_Z - 0.1)
	plan.floor_rect(-hb, SUP_Z.y + 0.1, hb, STERN_Z - 0.5, DECK)
	spots["stern"] = w(0.0, DECK, 68.0)
	spots["rope_l"] = w(-1.6, DECK, 66.0)
	spots["rope_r"] = w(1.6, DECK, 66.0)

# ----------------------------------------------------------------- lighting
func _lighting() -> void:
	# floodlights off the front of the bridge down onto the containers, and
	# one off the back over the stern deck
	for sx in [-6.0, 6.0]:
		_spot(Vector3(sx, ROOF - 0.4, SUP_Z.x - 0.4), Vector3(sx * 0.4, DECK, 0.0), 95.0, 34.0, 2.6)
	_spot(Vector3(0.0, ROOF - 0.4, SUP_Z.y + 0.4), Vector3(0.0, DECK, 76.0), 40.0, 50.0, 1.6)
	# inside: corridors, the rooms that matter, the hold
	_omni(Vector3(0.0, L1 - 0.6, 42.0), 9.0, 1.4, Color(1.0, 0.92, 0.75))
	_omni(Vector3(0.0, L1 - 0.6, 55.0), 9.0, 1.4, Color(1.0, 0.92, 0.75))
	_omni(Vector3(-6.0, L1 - 0.6, 42.0), 8.0, 1.0, Color(1.0, 0.92, 0.75))
	_omni(Vector3(0.0, L2 - 0.6, 46.0), 11.0, 1.2, Color(1.0, 0.9, 0.7))
	_omni(Vector3(5.5, L2 - 0.6, 56.0), 8.0, 1.0, Color(1.0, 0.9, 0.7))
	_omni(Vector3(0.0, ROOF - 0.7, 44.0), 12.0, 0.7, Color(0.55, 0.75, 1.0))
	for lz in [-34.0, -18.0, -2.0, 14.0]:
		_omni(Vector3(0.0, DECK - 0.9, lz), 13.0, 1.6, Color(1.0, 0.85, 0.6))
	_omni(Vector3(0.0, HOLD + 2.5, -2.0), 6.0, 1.2, Color(1.0, 0.25, 0.15))

func _spot(at: Vector3, look: Vector3, reach: float, angle: float, energy: float) -> void:
	var l := SpotLight3D.new()
	l.spot_range = reach
	l.spot_angle = angle
	l.light_energy = energy
	l.light_color = Color(1.0, 0.93, 0.8)
	l.shadow_enabled = false
	add_child(l)
	l.position = at
	l.look_at(global_position + look, Vector3.UP)
	_lights.append(l)
	_vis("white_lamp", at.x - 0.3, at.y - 0.2, at.z - 0.15, at.x + 0.3, at.y + 0.2, at.z + 0.15)

func _omni(at: Vector3, reach: float, energy: float, col: Color) -> void:
	var l := OmniLight3D.new()
	l.omni_range = reach
	l.light_energy = energy
	l.light_color = col
	l.shadow_enabled = false
	add_child(l)
	l.position = at
	_lights.append(l)

## Every light aboard out, or back on: the power cut when the charges go.
func lights(on: bool) -> void:
	for l in _lights:
		if is_instance_valid(l):
			(l as Light3D).visible = on
