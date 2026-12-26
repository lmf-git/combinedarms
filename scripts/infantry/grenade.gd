class_name Grenade
extends Node3D
## What a man throws (`kind`). A fragmentation grenade bounces off the road and the
## walls and goes off when the fuse says so, wherever it has got to by then. A stun
## grenade is a bang and a flash and nothing else. A smoke grenade lies where it
## stopped and pours out a bank of smoke nobody sees through (`SmokePall`). An
## incendiary breaks on whatever it meets, and the ground under it burns for a
## while (`NapalmStrike`). A flare goes straight up out of a tube in his hand, and lights the streets
## from there (`FlareLight`). And there is what a vehicle's dischargers throw ("screen",
## `TankSmoke`), which bursts in the air into a bank of smoke there and then.
##
## The player has two of the first kind (G) and two of one of the others (X): which,
## goes with his class (`of`). The AI throw all but the incendiary (`Soldier`).

## What can be carried besides the fragmentation grenades.
const LOBS := ["flash", "smoke", "fire", "flare"]
const NAMES := {"flash": "FLASHBANG", "smoke": "SMOKE", "fire": "INCENDIARY", "flare": "FLARE"}
const NOTES := {
	"flash": "Flashbang — whoever is looking at it cannot see for a few seconds, you included",
	"smoke": "Smoke — a bank of it, twenty seconds of cover: nobody sees through it, either way",
	"fire": "Incendiary — breaks where it lands, and the ground there burns for ten seconds",
	"flare": "Flare — for the night: goes up eighty metres and hangs there, and the streets under it are lit for forty seconds"}
## How many of them, from every deploy.
const CARRY := {"flash": 2, "smoke": 2, "fire": 2, "flare": 3}
## From the hand to when it goes off. (An incendiary goes when it lands.)
const FUSE := {"frag": 2.9, "flash": 1.7, "smoke": 1.6, "fire": 8.0, "flare": 2.4, "screen": 0.9}
## How fast a flare is sent up.
const FLARE_UP := 44.0
## How long after its fuse a smoke grenade still in the air waits to come to rest.
const SETTLE := 2.5

## Which of them a class carries (`Firearm.CLASSES`, the deploy menu). A class kept
## from before there was a choice has what its kind has now.
static func of(c: Dictionary) -> String:
	var k: String = String(c.get("lob", ""))
	if not LOBS.has(k):
		for d: Dictionary in Firearm.CLASSES:
			if d["id"] == c.get("id", ""):
				k = String(d.get("lob", "flash"))
	return k if LOBS.has(k) else "flash"

## One thrown by `by` out of the hand at `from`, here and on every other machine. It
## goes off in `lasts` seconds, or by its kind (`FUSE`).
static func throw(world: Node, by: Node, side: int, what: String, from: Vector3, speed: Vector3,
		into: Node3D = null, into_owner: Node = null, lasts := -1.0) -> Grenade:
	var g := Grenade.new()
	g.kind = what
	g.fuse = lasts if lasts > 0.0 else float(FUSE[what])
	g.team = side
	g.thrower = by
	g.vel = speed
	g.hold = into
	g.hold_owner = into_owner
	if into != null and what == "fire":
		g.fuse = 0.9                 # (nothing to run out over: see `_catch`)
	(into if into != null else world).add_child(g)
	g.global_position = from
	if Sim.net != null:
		Sim.net.launches.share_round(g)
	g.let_go()
	return g

## What is heard of it as it leaves, here and on the machines that have its picture.
func let_go() -> void:
	if kind == "screen":
		Sfx.play_at(get_tree().current_scene, "launch", global_position, -9.0, randf_range(2.1, 2.5), 350.0)
	elif kind == "flare":
		Sfx.play_at(get_tree().current_scene, "launch", global_position, -8.0, randf_range(1.7, 1.9), 350.0)
		var tail: Puffs = Effects.trail_particles(Color(0.86, 0.85, 0.82, 0.45), 0.35, 34)
		tail.lifetime = 1.4
		tail.emitting = true
		add_child(tail)
	elif not harmless:
		Sfx.play_at(get_tree().current_scene, "cloth", global_position, -8.0, 1.3, 30.0)

## How one is let go of at `from` for it to come down at `at` with nothing in the
## way: the flattest of a few lobs that gets there no faster than `fastest`; ZERO if
## none does.
static func arc(from: Vector3, at: Vector3, fastest: float) -> Vector3:
	var to: Vector3 = at - from
	var flat := Vector3(to.x, 0.0, to.z)
	# a little short: it bounces on
	var d: float = flat.length() * 0.88
	if d < 3.0:
		return Vector3.ZERO
	flat = flat.normalized()
	for up: float in [0.55, 0.80, 1.0]:
		var rise: float = d * tan(up) - to.y
		if rise < 0.1:
			continue
		var fast: float = sqrt(9.81 * d * d / (2.0 * cos(up) * cos(up) * rise))
		if fast > fastest:
			continue
		var way: Vector3 = (flat * cos(up) + Vector3(0.0, sin(up), 0.0)) * fast
		if _clear(from, way, d / (fast * cos(up))):
			return way
	return Vector3.ZERO

static func _clear(from: Vector3, way: Vector3, span: float) -> bool:
	const LEGS := 8
	var a: Vector3 = from
	for k in LEGS:
		var t: float = span * float(k + 1) / float(LEGS)
		var b: Vector3 = from + way * t - Vector3(0.0, 4.905 * t * t, 0.0)
		var met: float = Obstacles.segment(a, b)
		if met < 1.0:
			# (onto a floor, at the end of it, is where it was meant to come down; against a
			# wall it falls back on this side of it)
			return k == LEGS - 1 and Obstacles.normal_at(Obstacles.seg_id, a.lerp(b, met)).y > 0.5
		if b.y < Sim.height_at(b.x, b.z) - 0.5:
			return false
		a = b
	return true

## "frag", or one of `LOBS`.
var kind := "frag"
var vel := Vector3.ZERO
var fuse := 2.9
var team := 0
var thrower: Node = null
const RADIUS := 8.5
const DAMAGE := 150.0
## Against a vehicle: how far from the hull it reaches, and what it does
## to a car right against it.
const VEHICLE_R := 4.0
const VEHICLE_DMG := 40.0
## A stun grenade: whoever is looking at it with nothing in between cannot see for
## a few seconds, and whoever has his back to it for rather less. It does not care
## whose side he is on, the man who threw it included -- but the AI of the side that
## threw it know that it is coming, and have an arm up by then; and of the others one
## in so many has seen it come in, and has turned his back on it in time.
const FLASH_RADIUS := 16.0
const WARNED := 0.12
const TURNED := 0.25
## How far round it an incendiary burns, and for how long.
const FIRE_R := 3.2
const FIRE_SPAN := 10.0
## A vehicle's burst higher over the floor than this was sent up to be overhead.
const ALOFT := 6.5
## A picture of one thrown on another machine: it flies, bounces and goes
## off here, and the damage is the thrower's machine's to deal. A stun
## grenade's flash is not damage: it dazzles whoever here is looking at it.
var harmless := false
## Shot in the air, or lying there: a round through it sets it off where
## it is. Generous for something a few centimetres across -- it is a
## tumbling thing seen for a second -- but it has to be laid on it.
const SHOT_R := 0.25
## How many are out, so a round in flight asks nothing of them when there
## are none.
static var live := 0
## Which one this is across the wire: the thrower's machine says when it
## went off early, and every picture of it goes off with it.
var key := ""

func _enter_tree() -> void:
	add_to_group(&"grenades")
	live += 1

func _exit_tree() -> void:
	live -= 1

## Any grenade a round's step from `a` to `b` passes through goes off.
## On the thrower's own machine only: a picture of somebody else's waits to
## be told, or it went off here and flew on there.
static func struck(tree: SceneTree, a: Vector3, b: Vector3) -> void:
	if live <= 0 or tree == null:
		return
	for g in tree.get_nodes_in_group(&"grenades"):
		var f := g as Grenade
		if f == null or f.harmless or f.fuse <= 0.0:
			continue
		var p: Vector3 = f.global_position
		if Geometry3D.get_closest_point_to_segment(p, a, b).distance_squared_to(p) < SHOT_R * SHOT_R:
			f.shot_off()

## Set off where it is, now: by a round, or by word from the thrower's
## machine.
func shot_off() -> void:
	if fuse <= 0.0:
		return
	fuse = 0.0
	if not harmless and key != "" and Sim.net != null:
		Sim.net.launches.share_pop(self)

## The nearest of the ones that kill within `within` of `at`, or null: what the HUD
## warns of and the AI run from.
static func near(tree: SceneTree, at: Vector3, within: float) -> Grenade:
	if live <= 0 or tree == null:
		return null
	var best: Grenade = null
	var best_d: float = within * within
	for g in tree.get_nodes_in_group(&"grenades"):
		var f := g as Grenade
		if f == null or f.kind != "frag":
			continue
		var d: float = f.global_position.distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = f
	return best

func _ready() -> void:
	add_child(MeshKit.mi(look(kind), "M"))
	reset_physics_interpolation.call_deferred()

## Each kind's outline: how far out it is, how far along. A steel egg, and a can.
const EGG := [[0.012, -0.042], [0.029, -0.026], [0.034, 0.0], [0.028, 0.024], [0.014, 0.040]]
const CAN := [[0.024, -0.064], [0.030, -0.060], [0.030, 0.050], [0.012, 0.058]]

## What each kind looks like, the same one for every one of them there is.
static func look(what: String) -> Mesh:
	return MeshKit.once(StringName("grenade " + what), func() -> Resource:
		var egg: bool = what == "frag"
		var rings: Array = []
		for r: Array in (EGG if egg else CAN):
			rings.append(MeshKit.ring(r[0], r[0], 0.0, r[1], 2.0, 10))
		var st := MeshKit.begin()
		MeshKit.loft(st, rings, Vector3.ZERO)
		# the paint says what is in it
		var paint: Color = {"frag": Color(0.20, 0.25, 0.16), "flash": Color(0.62, 0.64, 0.66),
			"smoke": Color(0.42, 0.47, 0.42), "fire": Color(0.46, 0.13, 0.10), "flare": Color(0.78, 0.77, 0.72),
			"screen": Color(0.30, 0.34, 0.27)}[what]
		var m: ArrayMesh = MeshKit.finish(st, MeshKit.mat(paint, 0.6, 0.6 if what == "flash" else 0.1))
		# the fuse on the end of it, and the lever down its side
		var up: float = 0.040 if egg else 0.058
		var top := MeshKit.begin()
		MeshKit.cone(top, 0.011, 0.009, up, up + 0.022, Vector3.ZERO, 8)
		MeshKit.box(top, Vector3(0.012, 0.040, 0.005), Vector3(0.0, 0.018, up + 0.022))
		MeshKit.box(top, Vector3(0.012, 0.005, 0.078), Vector3(0.0, 0.038, up - 0.016))
		return MeshKit.from_arrays(top.commit_to_arrays(), MeshKit.mat(Color(0.34, 0.34, 0.33), 0.5, 0.7), m))

## Thrown inside a hold (an aircraft's, a cabin's): it flies in the hold's
## own space, off its floor, stairs, sides and roof, as the man who threw
## it walks there (`Walker._step_in_frame`). It knew only the ground and
## the buildings, and went down through the floor of anything moving.
var hold: Node3D = null
var hold_owner: Node = null

func _in_hold(delta: float) -> void:
	vel.y -= 9.81 * delta
	var h0: Vector3 = position
	var h1: Vector3 = h0 + vel * delta
	# Off whatever is in the way, as everything else in the aircraft
	# sees it (`HoldSpace`): it had a copy of the floors of its own that
	# had no way past the top of the flight deck's stairs, and a grenade
	# thrown from the cockpit into the hold stopped dead in the doorway.
	var hit: Dictionary = HoldSpace.segment(hold, hold_owner, h0, h1)
	if bool(hit["out"]):
		position = h1
		_out_of_hold()
		return
	if float(hit["t"]) < 1.0:
		var nv: Vector3 = hit["n"]
		var stop: Vector3 = h0.lerp(h1, float(hit["t"]))
		var into: float = vel.dot(nv)
		if into < 0.0:
			if nv.y > 0.5:
				# onto a floor: it settles
				if vel.y < -1.5:
					_clink()
				vel.y = -vel.y * 0.32
				vel.x *= 0.62
				vel.z *= 0.62
				if absf(vel.y) < 0.6:
					vel.y = 0.0
			else:
				vel -= nv * into * 1.4
				vel *= 0.7
				_clink()
		h1 = stop + nv * 0.01
		if HoldSpace.at(hold, hold_owner, h1) != HoldSpace.OPEN:
			h1 = h0
	elif HoldSpace.at(hold, hold_owner, h0) != HoldSpace.OPEN:
		# somewhere it cannot be -- the hold changed under it (the ramp
		# shut on it): onto the floor where it is
		var f: float = HoldSpace.floor_at(hold, hold_owner, h1, h1.y + 2.0, 0.0, 3.0)
		if f > -INF:
			h1.y = f + 0.05
		vel = Vector3.ZERO
	# lying still on a floor stays lying there
	if vel.y == 0.0:
		var fl: float = HoldSpace.floor_at(hold, hold_owner, h1, h1.y + 0.1, 0.0, 0.2)
		if fl > -INF and h1.y - fl < 0.12:
			h1.y = fl + 0.05
			# rolling along the floor, and stopping
			var keep: float = maxf(1.0 - 4.0 * delta, 0.0)
			vel.x *= keep
			vel.z *= keep
		else:
			vel.y = -0.01
	position = h1
	rotation += Vector3(7.0, 3.0, 5.0) * delta * clampf(vel.length() * 0.2, 0.0, 1.0)

func _ramp_open() -> bool:
	return is_instance_valid(hold_owner) and bool(hold_owner.get("ramp_open"))

func _past_ramp(p: Vector3, half: Vector3) -> bool:
	return p.z > half.z and _ramp_open()

func _out_of_hold() -> void:
	var xf: Transform3D = global_transform
	var carry := Vector3.ZERO
	if is_instance_valid(hold_owner) and "linear_velocity" in hold_owner:
		carry = hold_owner.linear_velocity
	vel = hold.global_transform.basis * vel + carry
	var scene_root := get_tree().current_scene
	get_parent().remove_child(self)
	scene_root.add_child(self)
	global_transform = xf
	hold = null
	hold_owner = null

func _physics_process(delta: float) -> void:
	fuse -= delta
	# (smoke is no use pouring out of the air: not till it has come to rest)
	if fuse <= 0.0 and not (kind == "smoke" and fuse > -SETTLE and vel.length() > 1.0):
		_burst()
		return
	if hold != null:
		if is_instance_valid(hold):
			_in_hold(delta)
			return
		hold = null
	var met := false
	# what anything falls at; it was fourteen, which with the throw below
	# put a grenade sixteen metres out at best
	vel.y -= 9.81 * delta
	var was := global_position
	var to := was + vel * delta
	# A wall turns it back off whichever face it met.
	#
	# This asked `blocks`, which is the question for a man: is there
	# anything here between his feet and the top of his head. A grenade is
	# not a man. Every lintel is less than a man's height over a window,
	# and over a doorway, so a grenade lobbed through either met the wall
	# above the opening a metre and more over its head and came back off
	# empty air -- nothing could be thrown into a building at all. It is
	# the line it flew this tick, against the walls as they are, which also
	# stops a fast throw stepping clean through a partition between ticks.
	var t_wall: float = Obstacles.segment(was, to)
	if t_wall < 1.0 and Obstacles.seg_id >= 0:
		var at: Vector3 = was.lerp(to, t_wall)
		var f: Dictionary = Obstacles.face_of(Obstacles.seg_id, at)
		# coming down onto the top of a sill or a wall is a floor, and the
		# floor below sees to that
		if at.y < float(f["top"]) - 0.1 or vel.y >= 0.0:
			var n: Vector3 = f["n"]
			var into: float = vel.dot(n)
			if into < 0.0:
				vel -= n * into * 1.4
				vel.x *= 0.7
				vel.z *= 0.7
			to = was.lerp(to, maxf(t_wall - 0.05, 0.0)) + n * 0.02
			met = true
			_clink()
	# and off a car or a lorry, or onto its bonnet: they are not in that
	# field, and it flew through them
	Sim.hit_scan()
	for i in Sim.hit_nodes.size():
		if Sim.hit_pos[i].distance_squared_to(was) > 81.0:
			continue
		var hv: Variant = Sim.hit_nodes[i]
		if not is_instance_valid(hv) or not (hv is Tank):
			continue
		var hc: Array = (hv as Tank).hull_cross(was, to)
		if hc.is_empty():
			continue
		var hn: Vector3 = hc[1]
		var on: Vector3 = (hv as Tank).linear_velocity
		var closing: float = (vel - on).dot(hn)
		if closing < 0.0:
			if closing < -1.5:
				_clink()
			vel -= hn * closing * 1.35
			vel = on + (vel - on) * 0.75
		to = was.lerp(to, float(hc[0])) + hn * 0.03
		met = true
		break
	var floor_y: float = maxf(Sim.height_under(to.x, to.y, to.z), Obstacles.floor_under(to.x, to.z, to.y + 0.3)) + 0.05
	if to.y <= floor_y:
		to.y = floor_y
		met = true
		if vel.y < -1.5:
			_clink()
		vel.y = -vel.y * 0.32
		vel.x *= 0.62
		vel.z *= 0.62
		if absf(vel.y) < 0.6:
			vel.y = 0.0
	global_position = to
	rotation += Vector3(7.0, 3.0, 5.0) * delta * clampf(vel.length() * 0.2, 0.0, 1.0)
	if met and kind == "fire":
		_burst()

func _clink() -> void:
	if vel.length() > 1.5:
		Sfx.play_at(get_tree().current_scene, "clink", global_position, -8.0,
			randf_range(0.9, 1.2), 60.0)

func _dazzle() -> void:
	var stage := get_tree().current_scene
	var pop := global_position + Vector3(0, 0.3, 0)
	Sfx.play_at(stage, "frag", pop, 2.0, randf_range(1.7, 1.9), 600.0)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.98, 0.92)
	lamp.light_energy = 40.0
	lamp.omni_range = FLASH_RADIUS * 1.5
	lamp.shadow_enabled = false
	stage.add_child(lamp)
	lamp.global_position = pop
	var fade := lamp.create_tween()
	fade.tween_property(lamp, "light_energy", 0.0, 0.35)
	fade.tween_callback(lamp.queue_free)
	Effects.dust(stage, pop, 0.8)
	var done := {}
	var caught := 0
	var all: Array = get_tree().get_nodes_in_group("infantry")
	all.append_array(get_tree().get_nodes_in_group("hittable"))
	for n in all:
		# (a player of another machine is dazzled there, by its own picture of this)
		if not is_instance_valid(n) or done.has(n) or not (n.has_method("blind") or n is NetMan):
			continue
		done[n] = true
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var eyes: Vector3 = (n as Node3D).global_position + Vector3(0, 1.5, 0)
		if n.has_method("eye"):
			eyes = n.eye()
		var d: float = eyes.distance_to(pop)
		if d > FLASH_RADIUS or Obstacles.segment(pop, eyes) < 1.0:
			continue
		# looking at it, or looking away
		var facing := Vector3.FORWARD
		if "yaw" in n:
			facing = Vector3(-sin(float(n.yaw)), 0.0, -cos(float(n.yaw)))
		var toward: float = facing.dot((pop - eyes).normalized())
		var ours: bool = int(n.get("team") if "team" in n else n.get("side")) == team
		var away: bool = toward <= 0.1 or (n is Soldier and randf() < TURNED)
		var secs: float = lerpf(5.0, 1.6, d / FLASH_RADIUS) * (0.4 if away else 1.0)
		if n is Soldier and ours:
			secs *= WARNED
		if not ours:
			caught += 1
		if n is Soldier:
			(n as Soldier).dazzle(secs)
		elif n.has_method("blind"):
			n.blind(secs)
	# whoever threw it hears of it: there is nothing else to show him whether it was any use
	if caught > 0 and not harmless and is_instance_valid(thrower) and thrower is Walker:
		(thrower as Walker).hit_confirm(false, false)
		Sim.report("%s blinded" % ("one of theirs" if caught == 1 else "%d of theirs" % caught), Sim.Ev.GOOD)
	queue_free()

func _burst() -> void:
	match kind:
		"flash":
			_dazzle()
		"smoke":
			_pour()
		"screen":
			_bloom()
		"fire":
			_catch()
		"flare":
			# (in a hold there is nowhere for it to hang)
			if hold != null:
				Effects.dust(get_tree().current_scene, global_position, 0.8)
			else:
				FlareLight.hang(get_tree().current_scene, global_position)
			queue_free()
		_:
			_blast()

## The can lies where it stopped for as long as its smoke hangs there. (Not in a
## hold: a cloud belongs to the world, and the hold would fly out of it.)
func _pour() -> void:
	set_physics_process(false)
	remove_from_group(&"grenades")
	if hold != null:
		Effects.dust(get_tree().current_scene, global_position, 0.8)
		queue_free()
		return
	Sfx.play_at(get_tree().current_scene, "hiss", global_position, -10.0, randf_range(0.92, 1.08), 90.0)
	var pall: SmokePall = SmokePall.pour(get_tree().current_scene, global_position)
	pall.tree_exited.connect(queue_free)

## In the air, all at once: down to the floor under it, or staying up there if that is
## where it was sent.
func _bloom() -> void:
	var world := get_tree().current_scene
	var at := global_position
	var under: float = maxf(Sim.height_under(at.x, at.y, at.z), Obstacles.floor_under(at.x, at.z, at.y))
	var aloft: bool = at.y - under > ALOFT
	Sfx.play_at(world, "thump", at, -6.0, randf_range(1.5, 1.8), 400.0)
	SmokePall.pour(world, at if aloft else Vector3(at.x, under, at.z), SmokePall.SCREEN, aloft)
	queue_free()

## Broken open: what was in it runs out over whatever is under it, and burns.
func _catch() -> void:
	var world := get_tree().current_scene
	var at := global_position
	Sfx.play_at(world, "glass", at, -4.0, 0.8, 300.0)
	Sfx.play_at(world, "thump", at, -2.0, 1.5, 500.0)
	if hold == null:
		var under: float = maxf(Sim.height_under(at.x, at.y, at.z), Obstacles.floor_under(at.x, at.z, at.y + 0.3))
		var fire := NapalmStrike.new()
		fire.from = Vector3(at.x, under if at.y - under < 12.0 else at.y, at.z)
		fire.to = fire.from
		fire.delay = 0.0
		fire.burn = FIRE_SPAN
		fire.cell_r = FIRE_R
		fire.quiet = true
		fire.pool = true
		fire.picture = harmless
		fire.owner_node = thrower if is_instance_valid(thrower) else null
		fire.why = "fire"
		world.add_child(fire)
	queue_free()

func _blast() -> void:
	var world := get_tree().current_scene
	var at := global_position + Vector3(0, 0.25, 0)
	Sfx.play_at(world, "frag", at, 4.0, randf_range(0.92, 1.05), 900.0)
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "grenade"
	Effects.mute_blast = true          # the walls are checked below
	Effects.he_impact(world, at, 2.4)
	Effects.mute_blast = false
	# petrol near it, and a tanker's tank
	if not harmless:
		var was_who: Node = Effects.credit
		Effects.credit = thrower if is_instance_valid(thrower) else null
		Effects.TANKER_LOAD.blast(world, at, 3.0)
		Effects.credit = was_who
	if harmless:
		KillFeed.cause = was_cause
		queue_free()
		return
	# Vehicles: by how near it went off to the hull, not to the middle of
	# it -- that was five metres from the centre of a tank, which is
	# against its side, and nothing at all by a lorry's cab -- and to any
	# of them but a crewed one of your own side. A car is tin and glass:
	# it takes it in full, dented, the windows in and the tyres down. Armour
	# shrugs it off, unless it went off underneath.
	for v in get_tree().get_nodes_in_group("hittable"):
		if not (is_instance_valid(v) and v is Tank and (v as Tank).alive):
			continue
		var t: Tank = v
		if t.team == team and (t.ai or t.occupied or t.driven):
			continue
		var hd: float = t.hull_distance(at)
		if hd > VEHICLE_R:
			continue
		var k: float = pow(1.0 - hd / VEHICLE_R, 1.2)
		var lp: Vector3 = t.global_transform.affine_inverse() * at
		var under: bool = lp.y < t.bounds.position.y + t.bounds.size.y * 0.3 \
			and absf(lp.x) < t.bounds.size.x * 0.5 and absf(lp.z) < t.bounds.size.z * 0.5
		var dmg: float = VEHICLE_DMG * k
		if not t.is_civil():
			dmg *= 0.9 if under else 0.25
		t.take_hit(dmg, thrower if is_instance_valid(thrower) else null)
		var push: Vector3 = (t.global_position - at)
		push.y = maxf(push.y, 0.5)
		t.apply_central_impulse(push.normalized() * t.mass * 1.6 * k)
		if t.damage_fx != null:
			var near_pt: Vector3 = t.global_transform * lp.clamp(t.bounds.position, t.bounds.end)
			t.damage_fx.dent(near_pt, (t.global_position - at).normalized(), 9.0 * k + 3.0)
			if t.damage_fx.has_method("_break_glass"):
				t.damage_fx._break_glass(lp, 1 + int(k * 3.0))
		if t.tyres != null:
			for i in t.tyres.count():
				if t.tyres.wheel_world(i).distance_to(at) < 2.2:
					t.tyres.puncture(i, true)
	var seen := {}
	for grp in ["infantry", "sentries", "hittable"]:
		for n in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(n) or seen.has(n) or not n.has_method("bullet_hit"):
				continue
			seen[n] = true
			if n.has_method("is_alive") and not n.is_alive():
				continue
			var chest: Vector3 = (n as Node3D).global_position + Vector3(0, 1.0, 0)
			var d: float = chest.distance_to(at)
			if d > RADIUS:
				continue
			# anything solid between the grenade and the man saves him
			if Obstacles.segment(at, chest) < 1.0:
				continue
			# your own grenade is as dangerous to you as to anyone
			var friendly: bool = n != thrower and (("team" in n and n.team == team)
				or ("side" in n and n.side == team))
			if friendly:
				continue
			var was_alive: bool = n.is_alive() if n.has_method("is_alive") else true
			var dmg: float = DAMAGE * pow(1.0 - d / RADIUS, 1.4)
			# the allowance made for the player, as with their rounds
			# (`Soldier._shoot`)
			if n is Walker and is_instance_valid(thrower) and thrower is Soldier:
				dmg *= (thrower as Soldier).dmg_scale
			n.take_hit(dmg, thrower if is_instance_valid(thrower) else null)
			if n != thrower and is_instance_valid(thrower) \
					and thrower.has_method("hit_confirm"):
				thrower.hit_confirm(false, was_alive and n.has_method("is_alive")
					and not n.is_alive())
	KillFeed.cause = was_cause
	queue_free()
