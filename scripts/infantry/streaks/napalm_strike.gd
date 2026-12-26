class_name NapalmStrike
extends CalledIn
## The WHITE PHOSPHORUS / NAPALM streak: canisters along a line on the map,
## and then a strip of ground on fire for most of half a minute -- burning
## anyone in it, whichever side, and choking the street with smoke.

var from := Vector3.ZERO
var to := Vector3.ZERO
## What the kill feed puts a death in it down to ("wp" for the strike), or ""
## for whatever the man who lit it is holding.
var why := ""
## Seconds from the call to the canisters coming down.
var delay := 5.0

const BURN := 25.0
const FADE := 5.0
## How long this one burns, and whether it is a strike at all: a flamethrower
## lights one small fire with it (`Flame`) -- no canisters going off, no
## smoke screen, no announcement, one fire a few metres across.
var burn := BURN
var quiet := false
var cell_r := CELL_R
## An incendiary's (`Grenade`): `quiet`, but wider, with a light to it, and on
## whatever floor it broke on rather than the ground.
var pool := false
## How far apart the fires are along the line, how far either side of it the
## second row stands, and how big a fire is.
const STEP := 8.0
const SIDE := 6.0
const CELL_R := 6.5
## What a fire does to someone standing in it, a second.
const DPS := 18.0

var _t := 0.0
var _lit := false
var _cells: Array = []          # [centre, particles, light, phase]
## How many strikes are lighting the ground. Each cell had its own light, and a
## run put fifty dynamic lights up at once; now a strike has one, and only so
## many strikes at a time do.
static var _lights_up := 0
const LIGHTS_MAX := 6
var _has_light := false

## Every one of them that has caught.
static var lit: Array[NapalmStrike] = []

## The middle of the fire that `p` is in, or within `pad` of, and the nearest if there are
## several; INF if there is none: for whoever wants to get out of it (`Soldier`).
static func near(p: Vector3, pad := 0.0) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for f in lit:
		if f._t - f.delay >= f.burn:
			continue
		for c: Array in f._cells:
			var at: Vector3 = c[0]
			var d: float = Vector2(p.x - at.x, p.z - at.z).length()
			if d < minf(bd, f.cell_r + pad) and absf(p.y - at.y) < 3.0:
				bd = d
				best = at
	return best

func _exit_tree() -> void:
	lit.erase(self)
	if _has_light:
		_has_light = false
		_lights_up -= 1

## A fire.
static func _fire() -> Puffs:
	var f: Puffs = Effects.ember_particles(Color(1.0, 0.55, 0.15), 2.6, 40)
	f.look = &"fire"
	f.lifetime = 1.6
	f.direction = Vector3.UP
	f.spread = 35.0
	f.box = Vector3(CELL_R * 0.6, 0.3, CELL_R * 0.6)
	return f

var _tick := 0.0
var _smoke: SmokeScreen = null

func _ready() -> void:
	if quiet:
		if not pool:
			cell_r = 2.2
		return
	Sfx.play_at(get_tree().current_scene, "shot_far", from.lerp(to, 0.5), 6.0, 0.4, 6000.0)

func _process(delta: float) -> void:
	_t += delta
	if not _lit and _t >= delay:
		_lit = true
		_ignite()
	if not _lit:
		return
	var age: float = _t - delay
	var fade: float = clampf((age - burn) / (FADE if not quiet else 1.5), 0.0, 1.0)
	for c in _cells:
		var p: Puffs = c[1]
		if is_instance_valid(p):
			p.amount_ratio = 1.0 - fade
			if fade >= 1.0:
				p.emitting = false
		var l: Variant = c[2]
		if l != null and is_instance_valid(l):
			l.light_energy = (1.0 - fade) * (2.2 + sin(_t * 9.0 + float(c[3])) * 0.6)
	if age < burn:
		_tick -= delta
		if _tick <= 0.0:
			_tick = 0.5
			_burn(0.5)
	if age > burn + FADE + 1.0:
		queue_free()

func _ignite() -> void:
	lit.append(self)
	var world := get_tree().current_scene
	if pool:
		_light(from + Vector3(0.0, 1.2, 0.0), 9.0)
		for k in 3:
			var a: float = TAU * float(k) / 3.0 + from.x
			var fp := _fire()
			fp.amount = 16
			fp.emitting = true
			add_child(fp)
			fp.global_position = from + Vector3(cos(a), 0.0, sin(a)) * cell_r * 0.45 + Vector3(0, 0.25, 0)
			fp.scale = Vector3.ONE * 0.45
			_cells.append([from, fp, _lamp if k == 0 else null, float(k)])
		return
	if quiet:
		var spot: Vector3 = from
		spot.y = Sim.height_at(spot.x, spot.z)
		var f := _fire()
		f.amount = 14
		f.emitting = true
		add_child(f)
		f.global_position = spot + Vector3(0, 0.3, 0)
		f.scale = Vector3.ONE * 0.4
		_cells.append([spot, f, null, 0.0])
		return
	var run: float = from.distance_to(to)
	var dir: Vector3 = (to - from).normalized() if run > 0.5 else Vector3.FORWARD
	var across: Vector3 = dir.cross(Vector3.UP).normalized()
	# One spot for a canister (`from` and `to` the same) -- it was the same
	# spot twice over, four fires where two were meant -- and a spot every
	# `STEP` along a line.
	var n: int = int(ceil(run / STEP)) if run > 0.5 else 0
	var k := 0
	var mid: Vector3 = from.lerp(to, 0.5)
	mid.y = Sim.height_at(mid.x, mid.z)
	# the burst as it catches: once for the strike, not once a fire
	var was_m: bool = Effects.mute_blast
	var was_by: Array = Effects.burst_by(owner_node, team)
	Effects.mute_blast = was_m or picture
	Effects.explosion(world, mid + Vector3(0, 0.5, 0), 3.0, false)
	Effects.mute_blast = was_m
	Effects.burst_over(was_by)
	_light(mid + Vector3(0, 2.0, 0), 18.0 + run * 0.5)
	for i in n + 1:
		var on: Vector3 = from.lerp(to, float(i) / float(maxi(n, 1)))
		for s in [-1.0, 1.0]:
			var p: Vector3 = on + across * SIDE * s * 0.5
			p.y = Sim.height_at(p.x, p.z)
			var fire := _fire()
			fire.emitting = true
			add_child(fire)
			fire.global_position = p + Vector3(0, 0.4, 0)
			_cells.append([p, fire, _lamp if k == 0 else null, float(k)])
			k += 1
	# and it smokes: a screen laid along the same line
	_smoke = SmokeScreen.new()
	_smoke.from = from
	_smoke.to = to
	_smoke.delay = 0.5
	world.add_child(_smoke)
	if team == 0 and not picture:
		Sim.report("the strip is burning", Sim.Ev.GOOD)

var _lamp: OmniLight3D = null

func _light(at: Vector3, reach: float) -> void:
	if _lights_up >= LIGHTS_MAX:
		return
	_lights_up += 1
	_has_light = true
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.55, 0.2)
	_lamp.omni_range = reach
	add_child(_lamp)
	_lamp.global_position = at

## Everyone standing in a fire takes it, and can barely see for it.
func _burn(dt: float) -> void:
	if picture:
		return
	var by: Node = owner_node if is_instance_valid(owner_node) else null
	var was: String = KillFeed.cause
	if why != "":
		KillFeed.cause = why
	_burn_all(dt, by)
	KillFeed.cause = was

func _burn_all(dt: float, by: Node) -> void:
	var hurt: Dictionary = {}
	for grp in ["infantry", "sentries", "hittable"]:
		for n in get_tree().get_nodes_in_group(grp):
			if hurt.has(n) or not is_instance_valid(n) or not (n is Node3D):
				continue
			if not (n is Soldier or n is Walker or n is NetMan or grp == "sentries"):
				continue
			if n.has_method("is_alive") and not n.is_alive():
				continue
			var at: Vector3 = (n as Node3D).global_position
			for c in _cells:
				var cp: Vector3 = c[0]
				if Vector2(at.x - cp.x, at.z - cp.z).length() < cell_r and absf(at.y - cp.y) < 3.0:
					hurt[n] = true
					n.take_hit(DPS * dt, by)
					if n.has_method("blind"):
						n.blind(0.6)
					break
