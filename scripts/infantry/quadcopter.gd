class_name Quadcopter
extends Node3D
## A small helicopter with four rotors and a camera under it, out of a man's pack (`Charge.KINDS`,
## "quad"). Whoever of the other side it can see from where it is, its own side knows of: with
## a sign over his head for the players (`Marks.seen`), and for the men as they hear of
## him from one another (`CqbMatch.contact`).
##
## A player's he flies himself. Its camera is his eyes while he does (`Walker.flying`), and he is
## down on a knee where he sent it up from, for anybody to come upon. One of the AI's goes by
## itself: up, over to where the last of theirs was heard of, round that, and back to him.
##
## It is a hand's breadth or two across and it makes a noise. Any round brings it down, and
## those who are near enough to hear it, or happen to look up, shoot at it (`noticed`). So low
## it sees most and lasts least.
##
## The machine it was sent up on flies it, and it is a picture on all the others
## (`NetSentries`). What it sees nobody is sent: every machine works that out for itself, from
## where it is and which way it is looking.

## How long it stays up, in seconds.
const BATTERY := 90.0
## How far off he can fly it, and from where on the picture begins to go.
const REACH := 350.0
const FADES := 240.0
const PACE := 15.0
const CLIMB := 7.0
## Metres a second, gained or lost in a second.
const PUSH := 22.0
## Never higher than this over the ground, nor nearer than this to whatever is under it; and how
## much room it needs on every side.
const HIGH := 120.0
const LOW := 0.35
const ROOM := 0.28
const HEALTH := 12.0

## How far off it makes out a man: with somebody looking through it, and by itself. And how far
## out from the middle of what it is looking at, a cosine: ahead of it for the one, and
## everything underneath for the other.
const SEES := 160.0
const SEES_ALONE := 75.0
const AHEAD := 0.76
const BELOW := 0.2
## How long somebody it has seen stays marked after it has lost him, and how often the men of
## the side hear of the same one.
const HOLDS := 2.5
const TELL_EVERY := 1.5
## Who is as near to it as this hears it; and as near as that one in three looks up.
const HEARD := 32.0
const NOTICED := 75.0

## By itself: how fast, how far over the ground, round how wide a circle and for how long.
const CRUISE := 11.0
const UP_THERE := 26.0
const RING := 17.0
const STAYS := 34.0
## As near to him as this he has it back in his hands.
const HAND := 2.2
const HOME_BY := 8.0

## What its camera takes in, and what of it with the picture drawn close.
const FOV := 74.0
const FOV_NEAR := 24.0

enum { OUT, ROUND, BACK }

var team := 0
var arena: Node = null
## Who sent it up, and whether that is the player of this machine.
var owner_node: Node = null
var mine := false
var health := HEALTH
var alive := true
var battery := BATTERY
## Which way its camera looks, and how fast it is going.
var yaw := 0.0
var pitch := -0.3
var vel := Vector3.ZERO
## He is looking through it; and what of the picture he has drawn close, 0 to 1.
var looking := false
var close := 0.0
## Where one of the AI's was sent to look.
var over := Vector3.INF

## A picture of one that another machine flies: whose, what it is called there, where it was
## last heard to be, and whether it goes by itself.
var ghost := false
var net_owner := 0
var net_key := 0
var net_alone := false
var _net_at := Vector3.INF
var _net_yaw := 0.0

var _from := Vector3.ZERO
var _doing := OUT
var _t := 0.0
var _by_him := 0.0
var _called := false
var _left := 5.0
var _held := -1.0
var _next := 0
var _told := {}
var _credited := false
var _tilt := Vector2.ZERO
var _spin := 0.0
var _body: Node3D
var _rotors: Array[Node3D] = []
var _sound: AudioStreamPlayer3D
var _cam: Camera3D = null

func _init() -> void:
	top_level = true

## One sent up by `by`, whose feet are at `feet` and who is looking along `way`, with so much
## left in it.
static func send(world: Node, by: Node, side: int, feet: Vector3, way: float, charge := BATTERY) -> Quadcopter:
	var q := Quadcopter.new()
	q.team = side
	q.owner_node = by
	q.mine = by is Walker
	q.yaw = way
	q.battery = charge
	q._from = feet
	var cq: Variant = world.get("cqb")
	q.arena = cq if is_instance_valid(cq) else null
	world.add_child(q)
	# off the palm of his hand; over his head, with a wall in front of him
	var at: Vector3 = feet + Vector3(-sin(way) * 0.8, 1.5, -cos(way) * 0.8)
	if Obstacles.hit(at, ROOM) >= 0 or Obstacles.segment(feet + Vector3(0.0, 1.5, 0.0), at) < 1.0:
		at = feet + Vector3(0.0, 2.2, 0.0)
	q.global_position = at
	q._pose(0.0)
	q.reset_physics_interpolation()
	return q

func _ready() -> void:
	add_to_group("sentries")       # there to be shot at: see `CqbMatch.targets_of`
	_build()

# ------------------------------------------------------------------ what it looks like
func _build() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var shell := MeshKit.mi(_shell(), "Shell")
	_body.add_child(shell)
	# a lamp fore and aft, by which one tells whose it is
	var lamp := MeshKit.mi(_lamp(team == 0), "Lamps")
	_body.add_child(lamp)
	for at: Vector3 in MOTORS:
		var r := MeshKit.mi(rotor(), "Rotor")
		r.position = at + Vector3(0.0, 0.035, 0.0)
		_body.add_child(r)
		_rotors.append(r)
	for n in _body.get_children():
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = Sfx.get_clip("rotor")
	# (blades a hand long, going round a good deal faster than a helicopter's)
	_sound.pitch_scale = 4.2
	_sound.unit_size = 2.5
	_sound.max_distance = 70.0
	_sound.volume_db = -9.0
	_sound.bus = &"Effects"
	add_child(_sound)
	_sound.play()

const MOTORS := [Vector3(0.17, 0.03, -0.15), Vector3(-0.17, 0.03, -0.15),
	Vector3(0.17, 0.03, 0.15), Vector3(-0.17, 0.03, 0.15)]

static func _shell() -> Mesh:
	return MeshKit.once(&"quadcopter", func() -> Mesh:
		var st := MeshKit.begin()
		MeshKit.box(st, Vector3(0.10, 0.055, 0.22), Vector3.ZERO)
		MeshKit.box(st, Vector3(0.075, 0.03, 0.15), Vector3(0.0, 0.04, 0.02))
		for at: Vector3 in MOTORS:
			MeshKit.rod(st, Vector3(at.x * 0.25, 0.01, at.z * 0.5), at - Vector3(0.0, 0.01, 0.0), 0.012, 0.009, 6)
			MeshKit.rod(st, at - Vector3(0.0, 0.03, 0.0), at + Vector3(0.0, 0.025, 0.0), 0.017, 0.017, 8)
			# and a leg under each
			MeshKit.rod(st, at - Vector3(0.0, 0.02, 0.0), at - Vector3(0.0, 0.09, 0.0), 0.006, 0.004, 5)
		# the camera, under the nose in its cradle
		MeshKit.box(st, Vector3(0.045, 0.045, 0.05), Vector3(0.0, -0.045, -0.09))
		MeshKit.rod(st, Vector3(0.0, -0.047, -0.115), Vector3(0.0, -0.047, -0.135), 0.016, 0.018, 8)
		return MeshKit.finish(st, MeshKit.shared(Color(0.13, 0.14, 0.15), 0.6, 0.15)))

static func _lamp(ours: bool) -> Mesh:
	return MeshKit.once(&"quadcopter lamp, ours" if ours else &"quadcopter lamp, theirs", func() -> Mesh:
		var st := MeshKit.begin()
		for z: float in [-0.115, 0.115]:
			MeshKit.box(st, Vector3(0.05, 0.012, 0.012), Vector3(0.0, 0.0, z))
		var glow := Color(0.25, 0.65, 1.0) if ours else Color(1.0, 0.22, 0.12)
		return MeshKit.finish(st, MeshKit.shared(glow, 0.4, 0.0, glow * 2.5)))

## Two blades going round too fast to see: a disc of not much, and two sectors of it that are
## a little more.
static func rotor() -> Mesh:
	return MeshKit.once(&"quadcopter rotor", func() -> Mesh:
		var st := MeshKit.begin()
		const SEGS := 16
		for i in SEGS:
			var a0: float = TAU * float(i) / float(SEGS)
			var a1: float = TAU * float(i + 1) / float(SEGS)
			st.set_color(Color(0.10, 0.10, 0.11, 0.55 if i % 8 == 0 else 0.13))
			st.set_normal(Vector3.UP)
			for p: Vector3 in [Vector3.ZERO, Vector3(cos(a1), 0.0, sin(a1)), Vector3(cos(a0), 0.0, sin(a0))]:
				st.add_vertex(p * 0.115)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.render_priority = Puffs.OVER
		m.roughness = 0.5
		return MeshKit.finish(st, m))

# ------------------------------------------------------------------ what it is to the others
func is_alive() -> bool:
	return alive

func display_name() -> String:
	return "recon drone"

func hit_radius() -> float:
	return 0.4

func middle() -> Vector3:
	return global_position

func bullet_hit(from: Vector3, to: Vector3) -> Vector2:
	var side: Vector3 = global_basis.x * 0.17
	return Firearm.post_hit(global_position - side, global_position + side, 0.13, from, to)

func melee_hit(_push: Vector3, amount: float, from: Node) -> void:
	take_hit(amount, from)

## Does somebody who is standing there know that it is about? Those that it is nearly over the
## heads of hear it; of the others one in three has looked up, and goes on knowing.
func noticed(by: Node3D) -> bool:
	var d: float = by.global_position.distance_to(global_position)
	return d < HEARD or (d < NOTICED and posmod(by.get_instance_id() + get_instance_id(), 3) == 0)

func take_hit(amount: float, from: Node = null) -> void:
	if not alive:
		return
	health -= amount
	if ghost:
		if Sim.net != null and Sim.net.active:
			Sim.net.sentries.report_hit(self, amount)
		if health <= 0.0:
			_credit(from)
		return
	if health > 0.0:
		return
	_credit(from)
	if mine:
		Sim.report("your drone has been shot down", Sim.Ev.BAD)
	_go_down()

## Theirs, brought down by the player of this machine: something for it.
func _credit(from: Node) -> void:
	if _credited or team == 0 or not is_instance_valid(from):
		return
	var cq := arena as CqbMatch if is_instance_valid(arena) else null
	var his: bool = cq.streaks.is_his(from) if cq != null else from is Walker
	if not his:
		return
	_credited = true
	Sim.score += 50
	if cq != null and not cq.scripted:
		cq.streaks.points += 50
	Sim.report("their recon drone is down  +50", Sim.Ev.GOOD)

func _go_down() -> void:
	alive = false
	give_back()
	_sound.stop()
	vel.y = minf(vel.y, 0.0)

# ------------------------------------------------------------------ his eyes
## Its camera is his eyes, from now until `give_back`.
func look_through() -> void:
	var w := owner_node as Walker if is_instance_valid(owner_node) else null
	if not alive or looking or w == null or not w.is_alive() or not w.cam.current:
		return
	if _cam == null:
		_cam = Camera3D.new()
		_cam.top_level = true
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_cam.near = 0.05
		_cam.far = w.cam.far
		_cam.cull_mask = w.cam.cull_mask
		_cam.attributes = w.cam.attributes
		add_child(_cam)
	# what he hears is what there is to be heard where he is himself: somebody walking up to him
	_ears = AudioListener3D.new()
	w.add_child(_ears)
	_ears.position = Vector3(0.0, 1.2, 0.0)
	_ears.make_current()
	_called = false
	looking = true
	close = 0.0
	_held = -1.0
	_put_cam(0.0)
	_cam.current = true
	w.body.visible = true
	w.body.set_head_visible(true)

## His ears, while his eyes are up there.
static var _ears: AudioListener3D = null
## Where whoever sees through `eye` hears from.
static func heard_from(eye: Camera3D) -> Vector3:
	return _ears.global_position if is_instance_valid(_ears) and _ears.is_inside_tree() else eye.global_position

func give_back() -> void:
	if not looking:
		return
	looking = false
	if is_instance_valid(_ears):
		_ears.clear_current()
		_ears.queue_free()
	_ears = null
	var w := owner_node as Walker if is_instance_valid(owner_node) else null
	if w != null and is_instance_valid(w.cam) and is_instance_valid(_cam) and _cam.current:
		w.cam.current = true

## Back to him, by itself.
func call_home() -> void:
	if looking and is_instance_valid(owner_node) and owner_node is Walker:
		# (the key is still down: letting go of it is not a tap of his)
		(owner_node as Walker).arms._equip_held = WalkerArms.DETONATE_HOLD
	give_back()
	if not _called:
		_called = true
		_doing = BACK
		_crumb_d = INF
		_by_him = 0.0
		Sim.report("drone on its way back to you", Sim.Ev.INFO)

func _exit_tree() -> void:
	give_back()

func _unhandled_input(e: InputEvent) -> void:
	if not looking or Sim.menu_open or not (e is InputEventMouseMotion) \
			or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var m: Vector2 = Sim.mouse_rel(e as InputEventMouseMotion)
	var k: float = 0.0032 * _cam.fov / FOV
	yaw -= m.x * k
	pitch = clampf(pitch - m.y * k, -1.5, 0.5)

func _put_cam(delta: float) -> void:
	close = move_toward(close, 1.0 if Sim.held(&"ads") and not Sim.menu_open else 0.0, delta * 4.0)
	_cam.fov = lerpf(FOV, FOV_NEAR, close * close * (3.0 - 2.0 * close))
	_cam.set_meta(&"look_fov", _cam.fov)
	var at: Vector3 = get_global_transform_interpolated().origin
	# (its cradle takes out nearly all of the way it leans)
	_cam.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		* Basis(Vector3.BACK, _tilt.y * 0.2), at + Vector3(0.0, -0.05, 0.0))

## How much of the picture gets through, 1 to 0: all of it near him, and none with their jammers on.
func link() -> float:
	if float(Killstreaks.jammed[team]) > 0.0:
		return 0.25
	return 1.0 - 0.75 * smoothstep(FADES, REACH, _flat(global_position - _home()).length())

# ------------------------------------------------------------------ in the air
func _physics_process(delta: float) -> void:
	if not alive:
		_fall(delta)
		return
	if ghost:
		_picture_goes(delta)
		_look()
		return
	battery -= delta
	if battery <= 0.0:
		if mine:
			Sim.report("the drone's battery is flat", Sim.Ev.BAD)
		_go_down()
		return
	var want := Vector3.ZERO
	if looking:
		_keys(delta)
		want = _sticks()
		if _trail.is_empty() or global_position.distance_to(_trail[-1]) > CRUMB:
			_trail.append(global_position)
	elif not mine or _called:
		want = _by_itself(delta)
	elif battery < 10.0 + _flat(global_position - _home()).length() / CRUISE:
		# left hanging there for long enough: it comes back while it can
		call_home()
	if alive:
		_fly(want, delta)
		_look()

## The equipment key, while he is looking through it: a tap and he has his own eyes back, and it
## stays where it is; held, it comes home as well. And J, which points at what he sees.
func _keys(delta: float) -> void:
	var w := owner_node as Walker if is_instance_valid(owner_node) else null
	if w == null or not w.is_alive():
		give_back()
		return
	Marks.key(_cam, _cam.global_position - Vector3(0.0, 1.5, 0.0), delta)
	if Sim.held(&"equipment"):
		# (it is still down from sending it up)
		if _held < 0.0:
			return
		_held += delta
		if _held >= WalkerArms.DETONATE_HOLD:
			call_home()
		return
	if _held > 0.0:
		give_back()
		return
	_held = 0.0

func _sticks() -> Vector3:
	if Sim.menu_open or Sim.typing:
		return Vector3.ZERO
	var ahead: float = Sim.strength(&"pitch_down") - Sim.strength(&"pitch_up")
	var aside: float = Sim.strength(&"roll_right") - Sim.strength(&"roll_left")
	var up: float = float(Sim.held(&"jump")) - float(Sim.held(&"crouch"))
	var go: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw)) * ahead + Vector3(cos(yaw), 0.0, -sin(yaw)) * aside
	# (finer, with the picture drawn close)
	return (go.limit_length(1.0) * PACE + Vector3.UP * up * CLIMB) * lerpf(1.0, 0.35, close)

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

## Where whoever sent it up is, or where he did that from if there is no longer anybody.
func _home() -> Vector3:
	if is_instance_valid(owner_node) and owner_node is Node3D and bool(owner_node.call("is_alive")):
		return (owner_node as Node3D).global_position
	return _from

## Where it goes with nobody's hands on it: up over the houses, across to where it was sent, round
## that and back; or, a player's that he has called, only back. Over what is in front of it, or
## round it.
func _by_itself(delta: float) -> Vector3:
	_t += delta
	var at: Vector3 = global_position
	var home: Vector3 = _home()
	var away: float = _flat(at - home).length()
	if _doing != BACK and (over == Vector3.INF or battery < 12.0 + away / CRUISE
			or (_doing == ROUND and _t > STAYS)):
		_doing = BACK
	pitch = -1.2
	if not _trail.is_empty():
		var next: Vector3 = _along_the_trail(at, delta)
		if next != Vector3.INF:
			_turn_to(next - at, delta)
			return ((next - at) * 5.0).limit_length(5.0)
	var to: Vector3 = home
	if _doing != BACK:
		var off: Vector3 = _flat(at - over)
		if _doing == OUT and off.length() < RING + 3.0:
			_doing = ROUND
			_t = 0.0
		# a little further on round the circle than it is
		var a: float = atan2(off.z, off.x) + (0.7 if _doing == ROUND else 0.0)
		to = over + Vector3(cos(a), 0.0, sin(a)) * RING
	var way: Vector3 = _flat(to - at)
	var far: float = way.length()
	way = way.normalized()
	var want: Vector3 = way * minf(CRUISE, far * 1.2)
	var ground: float = Sim.height_at(at.x, at.z)
	var high: float = maxf(ground + UP_THERE, Firearm.floor_for(at) + 7.0)
	if _doing == BACK and far < 1.6:
		high = home.y + 1.3
	elif at.y < high - 5.0:
		# up first, and then across
		want *= 0.15
	elif far > 1.0 and not _open(at, way, minf(far, LOOKS)):
		if at.y + LOOKS < ground + HIGH and _open(at, (way * 1.2 + Vector3.UP).normalized(), LOOKS * 1.5):
			high = at.y + LOOKS
			want *= 0.2
		else:
			high = at.y
			want = _round(at, way) * CRUISE * 0.7
	want.y = clampf((high - at.y) * 1.4, -CLIMB * 0.7, CLIMB)
	_nowhere = _nowhere + delta if want.length() > 1.5 and vel.length() < 0.8 else 0.0
	if _nowhere > 0.6:
		_nowhere = 0.0
		_find_a_way_out(at)
	if want.length() > 1.0 and far > 1.0:
		_turn_to(way, delta)
	if _doing == BACK:
		_come_in(at.distance_to(home + Vector3(0.0, 1.2, 0.0)), far, delta)
	return want

func _turn_to(way: Vector3, delta: float) -> void:
	if absf(way.x) + absf(way.z) > 0.05:
		yaw = lerp_angle(yaw, atan2(-way.x, -way.z), clampf(delta * 2.5, 0.0, 1.0))

## How far ahead it looks for something in its way.
const LOOKS := 9.0

## Is there nothing for so far along `way`, and the sky over it on the way there? (An open window
## is no way home.)
static func _open(at: Vector3, way: Vector3, far: float) -> bool:
	if Obstacles.segment(at, at + way * far) < 1.0:
		return false
	var there: Vector3 = at + way * minf(far, 3.0)
	return Obstacles.segment(there, there + Vector3(0.0, 40.0, 0.0)) >= 1.0

## Nothing over it, nor over anywhere within a metre of it.
static func _sky(at: Vector3) -> bool:
	for off: Vector3 in [Vector3.ZERO, Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		if Obstacles.segment(at + off, at + off + Vector3(0.0, 40.0, 0.0)) < 1.0:
			return false
	return true

## Round something too high to go over, on the side it has begun on: -1 or 1, and 0 not yet.
var _side := 0
var _side_t := 0.0
func _round(at: Vector3, way: Vector3) -> Vector3:
	if Sim.sea_time - _side_t > 2.0:
		_side = 0
	_side_t = Sim.sea_time
	for turn: float in [0.6, 1.1, 1.57, 2.1, 2.7]:
		for s: int in ([-1, 1] if _side == 0 else [_side]):
			var out: Vector3 = way.rotated(Vector3.UP, turn * float(s))
			if _open(at, out, LOOKS):
				_side = s
				return out
	_side = 0
	return Vector3.ZERO

## Where he has flown it, a step apart, or the way it has found out from under something. Called
## home from inside a house it goes back out the way it was taken in, until it has the sky over
## it: up is no use to it before that.
const CRUMB := 0.8
var _trail := PackedVector3Array()
## How near it has got to the next of them, and how long ago that was.
var _crumb_d := INF
var _crumb_t := 0.0
func _along_the_trail(at: Vector3, delta: float) -> Vector3:
	var passed: bool = _crumb_d == INF
	while not _trail.is_empty() and at.distance_to(_trail[-1]) < 0.35:
		_trail.resize(_trail.size() - 1)
		passed = true
	if passed and _sky(at):
		_trail.clear()
	if _trail.is_empty():
		_crumb_d = INF
		return Vector3.INF
	var d: float = at.distance_to(_trail[-1])
	if passed or d < _crumb_d - 0.1:
		_crumb_d = d
		_crumb_t = 0.0
	_crumb_t += delta
	if _crumb_t > 2.5:
		# (something is in the way that was not there before)
		_trail.clear()
		_crumb_d = INF
		return Vector3.INF
	return _trail[-1]

## It is getting nowhere: under an awning, a bridge or somebody's ceiling, with its way up shut. The
## nearest place that it can see with the sky over it, from where it is or from a little lower
## down, where the windows are.
var _nowhere := 0.0
func _find_a_way_out(at: Vector3) -> void:
	var near := INF
	_crumb_d = INF
	for drop: float in [0.0, 0.8, 1.5]:
		var from: Vector3 = at - Vector3(0.0, drop, 0.0)
		if drop > 0.0 and Obstacles.segment(at, from) < 1.0:
			break
		for k in 12:
			var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (float(k) + randf()) / 12.0)
			for d: float in [2.0, 4.0, 8.0, 14.0, 22.0]:
				if d >= near or Obstacles.segment(from, from + out * (d + 0.4)) < 1.0:
					break
				if _sky(from + out * d):
					near = d
					_trail = PackedVector3Array([from + out * d, from])
					break
	if near == INF:
		# (nothing in sight: anywhere else, and another look from there)
		_trail = PackedVector3Array([at + Vector3(randf_range(-5.0, 5.0), randf_range(-1.5, 0.3), randf_range(-5.0, 5.0))])

## Back in his hands, if there is anybody to take it: when he can reach it, or when it has been
## as near to him as it can get for long enough. (He may be in a house.)
func _come_in(gap: float, far: float, delta: float) -> void:
	_by_him = _by_him + delta if far < HOME_BY else 0.0
	if gap > HAND and _by_him < 7.0:
		return
	if is_instance_valid(owner_node) and bool(owner_node.call("is_alive")) and owner_node.has_method("drone_back"):
		owner_node.call("drone_back", battery / BATTERY)
	Sfx.play_at(get_tree().current_scene, "cloth", global_position, -10.0, 1.2, 20.0)
	alive = false
	queue_free()

func _fly(want: Vector3, delta: float) -> void:
	var was: Vector3 = vel
	var here: Vector3 = global_position
	# no further off than he can reach it from
	var off: Vector3 = _flat(here - _home())
	if mine and off.length() > REACH and off.dot(want) > 0.0:
		want -= off.normalized() * want.dot(off.normalized())
	vel = vel.move_toward(want, PUSH * delta)
	var at: Vector3 = _past_things(here, delta)
	if not alive:
		return
	# (what is under it: not the top of what it is up against)
	var under: float = maxf(Firearm.floor_for(at - Vector3(0.0, 0.3, 0.0)), Sim.sea_at(at.x, at.z)) + LOW
	var top: float = Sim.height_at(at.x, at.z) + HIGH
	if at.y < under:
		var up := Vector3(at.x, minf(under, at.y + CLIMB * delta), at.z)
		if Obstacles.hit(up, ROOM * 0.8) < 0:
			at = up
		vel.y = maxf(vel.y, 0.0)
	elif at.y > top:
		at.y = maxf(top, at.y - CLIMB * delta)
		vel.y = minf(vel.y, 0.0)
	Glass.hit(here, at)
	global_position = at
	# how it leans: into the way it goes, and further while it is getting there
	var push: Vector3 = (vel - was) / maxf(delta, 0.0001) * 0.02 + vel * 0.022
	_lean(push, delta)
	_pose(delta)

## Where it gets to in a tick: on, along the side of what it has met, or, over or under something, along
## whichever way is free.
func _past_things(here: Vector3, delta: float) -> Vector3:
	var to: Vector3 = here + vel * delta
	var met: int = Obstacles.hit(to, ROOM)
	if met < 0:
		return to
	var at: Vector3 = here
	var room: float = ROOM
	if Obstacles.hit(here, ROOM) >= 0:
		# (up against two things at once it may squeeze by. And if something has been moved onto it, or
		# has come down round it: out by the nearest side, and that is the end of it if it is well in)
		room = ROOM * 0.6
		var inside: int = Obstacles.hit(here, room)
		if inside >= 0:
			var out: Vector3 = Obstacles.push_out(inside, here, ROOM + 0.01)
			var lift: float = Obstacles.top_of(inside) + ROOM + 0.01 - here.y
			if lift > 0.0 and lift < out.length():
				out = Vector3(0.0, lift, 0.0)
			if out.length() > 1.5:
				take_hit(HEALTH)
				return here
			at += out
		to = at + vel * delta
		met = Obstacles.hit(to, room)
		if met < 0:
			return to
	var off: Vector3 = Obstacles.push_out(met, to, room + 0.005)
	if off.length() < vel.length() * delta + 0.03 and Obstacles.hit(to + off, room) < 0:
		var into: float = -vel.dot(off.normalized())
		if into > 0.0:
			_knock(into, here)
			vel += off.normalized() * into * 1.25
		return to + off
	for i in 3:
		to = at
		to[i] += vel[i] * delta
		if Obstacles.hit(to, room) < 0:
			at = to
			continue
		_knock(absf(vel[i]), here)
		vel[i] *= -0.25
	return at

func _knock(speed: float, at: Vector3) -> void:
	if speed > 3.0:
		Sfx.play_at(get_tree().current_scene, "clink", at, -12.0, 1.7, 30.0)

## `push` in the world, as a lean in its own frame: nose down to go ahead, and the right side
## down to go right.
func _lean(push: Vector3, delta: float) -> void:
	var p: Vector3 = push.rotated(Vector3.UP, -yaw)
	_tilt = _tilt.lerp(Vector2(clampf(p.z, -0.5, 0.5), clampf(-p.x, -0.5, 0.5)), 1.0 - exp(-8.0 * delta))

func _pose(_delta: float) -> void:
	global_basis = Basis(Vector3.UP, yaw)
	if _body != null:
		_body.rotation = Vector3(_tilt.x, 0.0, _tilt.y)

## Shot out of the air, or with nothing left in it: over and over to the ground, and lying there
## for a little.
func _fall(delta: float) -> void:
	if _left <= 0.0:
		return
	var here: Vector3 = global_position
	var under: float = maxf(Firearm.floor_for(here), Sim.sea_at(here.x, here.z)) + 0.05
	if here.y <= under + 0.01:
		_left -= delta
		if _left <= 0.0:
			queue_free()
		return
	vel.y -= 9.81 * delta
	vel.x *= 1.0 - 0.6 * delta
	vel.z *= 1.0 - 0.6 * delta
	var to: Vector3 = here + vel * delta
	if Obstacles.hit(Vector3(to.x, here.y, to.z), 0.1) >= 0:
		vel.x = 0.0
		vel.z = 0.0
		to = here + vel * delta
	_body.rotation += Vector3(7.0, 3.0, 9.0) * delta
	if to.y <= under:
		to.y = under
		_body.rotation = Vector3(0.15, 0.6, 2.9)
		Effects.dust(get_tree().current_scene, to, 0.5)
		Sfx.play_at(get_tree().current_scene, "clink", to, -6.0, 0.8, 35.0)
	global_position = to

# ------------------------------------------------------------------ on another machine
## What its own machine says of it.
func net_picture(at: Vector3, way: float, look: float, left: float, up: bool) -> void:
	if _net_at == Vector3.INF:
		global_position = at
		yaw = way
	_net_at = at
	_net_yaw = way
	pitch = look
	battery = left
	if not up and alive:
		_go_down()

func _picture_goes(delta: float) -> void:
	if _net_at == Vector3.INF:
		return
	var was: Vector3 = global_position
	var off: float = was.distance_to(_net_at)
	# (as a dog's goes: a little behind, and quicker the further)
	global_position = _net_at if off > 15.0 else was.move_toward(_net_at, maxf(off * 8.0, 0.3) * delta)
	yaw = lerp_angle(yaw, _net_yaw, 1.0 - exp(-12.0 * delta))
	vel = vel.lerp((global_position - was) / maxf(delta, 0.0001), 1.0 - exp(-10.0 * delta))
	_lean(vel * 0.022, delta)
	_pose(delta)

# ------------------------------------------------------------------ what it sees
## Nobody has his hands on it: it looks down, at everything under it.
func alone() -> bool:
	return net_alone if ghost else not mine

## Which way its camera is pointing.
func facing() -> Vector3:
	return Basis(Vector3.UP, yaw) * (Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD)

## One of theirs looked for a tick, each in his turn: on every machine for the player there, and
## where the men are run for them.
func _look() -> void:
	var men: bool = is_instance_valid(arena) and arena.has_method("contact") and not NetLink.mirroring()
	if float(Killstreaks.jammed[team]) > 0.0:
		return
	Sim.hit_scan()
	var on_foot: int = Sim.man_nodes.size()
	var all: int = on_foot + Sim.hit_nodes.size()
	if all == 0:
		return
	_next = (_next + 1) % all
	var foot: bool = _next < on_foot
	var i: int = _next if foot else _next - on_foot
	if (Sim.man_team[i] if foot else Sim.hit_team[i]) != 1 - team:
		return
	var n: Variant = Sim.man_nodes[i] if foot else Sim.hit_nodes[i]
	# (the player of a machine is not one of the men there: `Sim.hit_scan`)
	if not is_instance_valid(n) or n is Quadcopter or (not foot and not (n is Tank or n is Walker)):
		return
	var who: Node3D = n
	var from: Vector3 = global_position + Vector3(0.0, -0.08, 0.0)
	var at: Vector3 = who.global_position + Vector3(0.0, 1.4, 0.0) if who is Tank else Soldier.chest_of(who)
	var d: float = from.distance_to(at)
	var by_itself: bool = alone()
	if d > (SEES_ALONE if by_itself else SEES) * (1.8 if who is Tank else 1.0):
		return
	if (at - from).dot(Vector3.DOWN if by_itself else facing()) < d * (BELOW if by_itself else AHEAD):
		return
	if not Firearm.can_see(from, at):
		return
	if team == 0:
		# (his who is flying it: he gets what there is for having pointed somebody out)
		Marks.seen(who, HOLDS, Marks.me() if mine and looking else 0)
	elif who is Walker:
		(who as Walker).watched = 1.5
	if men and Sim.sea_time - float(_told.get(who.get_instance_id(), -99.0)) > TELL_EVERY:
		_told[who.get_instance_id()] = Sim.sea_time
		arena.call("contact", team, who.global_position)

## The one that the player of this machine has up, whoever he was when he sent it.
static func of_mine(tree: SceneTree) -> Quadcopter:
	for n in tree.get_nodes_in_group("sentries"):
		if n is Quadcopter and (n as Quadcopter).mine and (n as Quadcopter).alive:
			return n
	return null

## Is there one of `side` up already?
static func up_for(tree: SceneTree, side: int) -> bool:
	for n in tree.get_nodes_in_group("sentries"):
		if n is Quadcopter and (n as Quadcopter).team == side and (n as Quadcopter).alive:
			return true
	return false

func _process(delta: float) -> void:
	if looking and is_instance_valid(_cam):
		_put_cam(delta)
	var drawn: bool = not looking and Effects.px(global_position, 0.5) > 1.2
	if _body.visible != drawn:
		_body.visible = drawn
	if not drawn or not alive:
		return
	# (each the other way from the ones beside it)
	_spin = fmod(_spin + delta * 71.0, TAU)
	for k in _rotors.size():
		_rotors[k].rotation.y = _spin if k == 0 or k == 3 else -_spin
	_sound.pitch_scale = 4.0 + vel.length() * 0.05
