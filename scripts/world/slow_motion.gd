class_name SlowMotion
extends RefCounted
## Slow motion, for a single player: the `time_slow` key (') puts the whole
## world at a quarter speed and takes it back, at any time; and with it on, a
## round ridden on the weapon camera (Y) is slowed further, by how fast it is
## going. A bullet from his own firearm ridden on the weapon camera is always
## slowed, to the firing range's speed (`BULLET`), and drawn as the bullet.
##
## Not with anybody else in the match. Every machine runs its own clock in
## step with the others, and one of them going at a quarter speed is simply
## somewhere else from then on: there is no slowing a shared world down for
## one player.
##
## The firing range keeps its own bullet camera and its own speeds; while it
## is slowing a ride this leaves the clock to it.
##
## The world is heard slowed with it, down to `SOUND_MIN` (`Sfx.slow`); the
## interface is not.

var world: World

## The key's switch: everything at `SLOW`.
var on := false
## The whole world, slowed.
const SLOW := 0.25
## A round being ridden, slowed further: to about this many metres a second on
## the screen, and no slower than `RIDE_MIN`.
const RIDE_SPEED := 120.0
const RIDE_MIN := 0.04
## How quickly the clock eases between speeds: per second of the screen, not
## of the game, or it would take four times as long to come back as to go.
const EASE := 5.0
## Sound follows the clock down only this far: a twentieth of its pitch is a
## rumble below hearing, and a third is still plainly a gunshot, slowed.
const SOUND_MIN := 0.3
## A bullet of his own, ridden: the firing range's speed, key or no key -- at
## a quarter, or at anything a missile could be watched at, a rifle round is
## across the town before the camera has settled on it.
const BULLET := 0.05
## That is for something as fast as a pistol's round. What goes slower, an arrow, is slowed
## by as much less, and is no slower on the screen than one: at a hundredth, which a rifle
## bullet can be watched at, it was two minutes on its way to a wall seventy metres off.
const BULLET_FAST := 320.0
## The ride on now is a bullet of his. Kept through the moment the camera
## holds on the strike after the round itself is gone, as the range does, or
## the impact plays at full speed.
var _bullet := false

func _init(w: World) -> void:
	world = w

## Multiplayer, or about to be: no slow motion.
func shared() -> bool:
	return world.net != null and world.net.active

## The key was pressed.
func toggle() -> void:
	if shared():
		Sim.report("no slow motion in multiplayer: everybody shares one clock", Sim.Ev.BAD)
		return
	on = not on
	Sim.report("slow motion %s" % ("on — x%s, and slower still on the weapon camera (Y)" % str(Sim.slow_world)
		if on else "off"), Sim.Ev.INFO)

## What the clock should run at now.
func wanted() -> float:
	if shared() or not world.running:
		_bullet = false
		return 1.0
	var cam: ChaseCamera = world.cam if is_instance_valid(world.cam) else null
	var riding: bool = cam != null and cam.riding()
	if not riding:
		_bullet = false
	elif is_instance_valid(cam.weapon_cam):
		# (or the ride on through a man it went into: `WoundView`)
		# a good shot (`GoodShot`) is slowed whatever it came out of
		_bullet = (cam.weapon_cam is Tracer and (cam.weapon_cam as Tracer).small) \
			or cam.weapon_cam.has_meta(&"bullet_ride") or cam.weapon_cam.has_meta(&"good_shot")
	if _bullet:
		var fast: float = BULLET_FAST
		if riding and is_instance_valid(cam.weapon_cam) and cam.weapon_cam is Tracer:
			fast = clampf((cam.weapon_cam as Tracer).vel.length(), 20.0, BULLET_FAST)
		return minf(Sim.slow_bullet * BULLET_FAST / fast, 1.0)
	if not on:
		return 1.0
	if not riding or not is_instance_valid(cam.weapon_cam):
		return Sim.slow_world
	var r: Node3D = cam.weapon_cam
	var v := Vector3.ZERO
	if "vel" in r:
		v = r.get("vel")
	elif "linear_velocity" in r:
		v = r.get("linear_velocity")
	var spd: float = v.length()
	if spd <= RIDE_SPEED / Sim.slow_world:
		return Sim.slow_world
	return clampf(RIDE_SPEED / spd, minf(RIDE_MIN, Sim.slow_world), Sim.slow_world)

## Once a frame: ease the clock toward what it should be.
func tick(delta: float) -> void:
	if Sim.tapped(&"time_slow"):
		toggle()
	if shared() and on:
		on = false
		Sim.report("slow motion off: this is a shared match now", Sim.Ev.INFO)
	_ease(delta)
	# heard as slowly as it runs, whichever clock slowed it -- the range's
	# bullet camera too -- but not into silence
	Sfx.set_slow(clampf(Engine.time_scale, SOUND_MIN, 1.0), world.get_tree())

func _ease(delta: float) -> void:
	# the range's own ride: its clock, not this one
	if is_instance_valid(world.firing_range) and bool(world.firing_range.get("_slowed")):
		return
	var want: float = wanted()
	var now: float = Engine.time_scale
	if is_equal_approx(now, want):
		return
	# into a bullet ride at once: eased, the round is most of the way to
	# whatever it hits before the clock has come down
	if now <= 0.0 or (_bullet and want < now):
		Engine.time_scale = want
		return
	# eased in log space, in real time: a step from x1 to x0.05 and back
	# takes the same moment either way
	var real: float = delta / now
	var k: float = 1.0 - exp(-real * EASE)
	var l: float = lerpf(log(now), log(want), k)
	var nt: float = exp(l)
	if absf(nt - want) < 0.002 * want:
		nt = want
	Engine.time_scale = nt

# ------------------------------------------------------------ the TAB menu
## The speeds the camera page steps through: the world's with slow motion on,
## and a ridden bullet's (the firing range's Page Up and Page Down as well).
const WORLD_STEPS := [0.1, 0.25, 0.5]
const BULLET_STEPS := [0.01, 0.02, 0.05, 0.1, 0.25]
## How far out a hit has to be to count as a long shot.
const RANGE_STEPS := [25.0, 50.0, 100.0, 150.0, 200.0, 300.0, 500.0, 800.0]

## The camera page's entries (`ActionMenu`), on every page of the menu.
func menu_items() -> Array:
	var out: Array = []
	out.append({"id": "cam_slow", "label": "Slow motion  (')",
		"note": "MULTIPLAYER: OFF" if shared() else ("ON" if on else "OFF")})
	out.append({"id": "cam_world", "label": "Slow-motion speed", "lr": true,
		"note": "x%s" % str(Sim.slow_world)})
	out.append({"id": "cam_bullet", "label": "Bullet-camera speed", "lr": true,
		"note": "x%s" % str(Sim.slow_bullet)})
	out.append({"id": "cam_mode", "label": "Bullet camera  (Y)", "lr": true,
		"note": String(Sim.SHOT_CAM_MODES[Sim.shot_cam])})
	if Sim.shot_cam >= 2:
		out.append({"id": "cam_range", "label": "Long shot from", "lr": true,
			"note": "%d m" % int(Sim.shot_cam_range)})
	return out

## Something chosen there: "cam_world:+1" from A/D, "cam_world" from ENTER,
## which steps on and wraps round.
func menu(id: String) -> void:
	var parts := id.split(":")
	var d := 0
	if parts.size() > 1:
		d = int(parts[1])
	match parts[0]:
		"cam_slow":
			toggle()
			return
		"cam_world":
			Sim.slow_world = _step(WORLD_STEPS, Sim.slow_world, d)
			Sim.report("slow motion x%s" % str(Sim.slow_world), Sim.Ev.INFO)
		"cam_bullet":
			step_bullet(d, true)
			return
		"cam_mode":
			var n: int = Sim.SHOT_CAM_MODES.size()
			Sim.shot_cam = (Sim.shot_cam + (d if d != 0 else 1) + n) % n
			if Sim.shot_cam == 0 and is_instance_valid(world.cam):
				world.cam.weapon_cam = null
			Sim.report("bullet camera: %s" % String(Sim.SHOT_CAM_MODES[Sim.shot_cam]).to_lower(),
				Sim.Ev.INFO)
		"cam_range":
			Sim.shot_cam_range = _step(RANGE_STEPS, Sim.shot_cam_range, d)
			Sim.report("long shots from %d m" % int(Sim.shot_cam_range), Sim.Ev.INFO)
		_:
			return
	Sim.save_settings()

## A ridden bullet a step faster (or slower), now if one is being ridden.
func step_bullet(d: int, wraps := false) -> void:
	Sim.slow_bullet = _step(BULLET_STEPS, Sim.slow_bullet, d, wraps)
	if _bullet or (is_instance_valid(world.firing_range) and bool(world.firing_range.get("_slowed"))):
		Engine.time_scale = Sim.slow_bullet
	Sim.report("bullet camera x%s" % str(Sim.slow_bullet), Sim.Ev.INFO)
	Sim.save_settings()

## The next value along `steps` from `now`; 0 means the next one up, wrapping.
static func _step(steps: Array, now: float, d: int, wraps := true) -> float:
	var i := 0
	for k in steps.size():
		if absf(float(steps[k]) - now) < absf(float(steps[i]) - now):
			i = k
	if d == 0:
		i = (i + 1) % steps.size() if wraps else mini(i + 1, steps.size() - 1)
	else:
		i = clampi(i + d, 0, steps.size() - 1)
	return float(steps[i])

## Back to the real clock, for the next match.
func reset() -> void:
	on = false
	Engine.time_scale = 1.0
	Sfx.set_slow(1.0, world.get_tree())
