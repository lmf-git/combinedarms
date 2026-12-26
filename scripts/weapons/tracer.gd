class_name Tracer
extends Node3D

## Moved out of `effects.gd` (`Effects.Tracer`).

var vel := Vector3.ZERO
var shooter: Node = null
## Thrown out by something he had put down, a claymore: he is as much in its way as anybody.
var loose := false
var dmg := 30.0
var team := 0
var life := 2.2
## Burst scale of an explosive shell; 0 is solid shot and puffs dust.
var he := 0.0
## Small arms: drawn thin, stopped by buildings, heard going past.
var small := false
## A vehicle's machine gun: flies and hits as a shell does, drawn slighter.
var light := false
## A picture of a round somebody else's machine fired: drawn, heard and
## bursting like the real one, hurting nothing. The real one, on the
## machine that owns the gun, deals the damage.
var harmless := false
## A copy of somebody else's round (it does no damage here): the calibre
## it was, for what it leaves on a body (`Wounds`), and whether it went on
## through. -1 for a real round, which uses its own.
var wound_power := -1.0
var wound_through := false
var glow := 1.0
var _whizzed := false
## How much it can still go through, as metres of wall. A round used to
## stop dead on the first thing it met -- a plank, a fence panel, a man --
## whatever had fired it. Now whatever it meets is measured along the line
## it is flying, and if there is less of it than the round has left it
## comes out the far side, slower and worth less, and carries on: through
## a partition and into the man behind it, or through one man and into
## the next. Soft things -- a car door, a kiosk -- cost a third as much as
## masonry, and a man costs `MAN_COST`.
var pen := 0.0
## How hard it bites into the wall of a building, per point of damage: a
## belt-fed gun's rounds and anything heavy take pieces out of it
## (`BuildingShell.chip`); a rifle's or a pistol's only mark it.
var chip := 0.0
## What a small-arms round does to a car, against what it does to a man.
const CAR_ROUND := 0.07
const MAN_COST := 0.3
## An anti-materiel round: marks more than the paint on a vehicle.
var heavy := false
## A ball of shot, its diameter (metres); 0 for a bullet (`Wounds`).
var ball_d := 0.0
var _struck: Array = []
var _resume := Vector3.ZERO
## Who this round has already gone close past. A round that misses a man
## by an arm's length used to be the same to him as one that missed by a
## street; now it tells him, once, how near it was and how big: see
## `Soldier.suppress` and `Walker.suppress`.
var _scared: Array = []
const NEAR_MISS := 2.4
## How much of its speed it loses to the air per metre: see `Ballistics`.
## A cannon shell keeps it better than a rifle round.
var drag := 0.0005
var _flown := 0.0
## Where it stopped, whatever stopped it. For the harness, and for anything
## that wants to know where a round went in.
var ended_at := Vector3.INF
## What it is, when somebody needs to know: an entry of `Firearm.CAL`.
## Set on the range, where the bullet camera rides it and draws it.
var cal: Dictionary = {}
## The weapon that fired it, by id (`Firearm.KIT`): not always the one in the
## shooter's hands -- he may be on a mounted gun.
var kit := ""
var _round: Node3D = null

## How close the bullet camera sits. A round is a couple of centimetres
## long: the boom built for a missile put it a pixel in the distance.
func ride_scale() -> float:
	if cal.is_empty():
		return 1.0
	return float(cal["len"]) * 0.30

## The bullet itself, to its own calibre, for the camera riding it: the
## glowing streak a round is drawn as stood in front of the lens instead.
func show_round(on: bool) -> void:
	if on and _round == null and not cal.is_empty():
		_round = Node3D.new()
		var d: float = float(cal["d"])
		var ln: float = float(cal["len"])
		var mat := StandardMaterial3D.new()
		mat.albedo_color = cal.get("col", Color(0.78, 0.52, 0.28))
		mat.metallic = 0.85
		mat.roughness = 0.28
		if cal.get("ball", false):
			var sm := SphereMesh.new()
			sm.radius = d * 0.5
			sm.height = d
			sm.material = mat
			var b := MeshInstance3D.new()
			b.mesh = sm
			_round.add_child(b)
		else:
			# a shank and an ogive, pointed down -Z the way it flies
			var body := CylinderMesh.new()
			body.top_radius = d * 0.5
			body.bottom_radius = d * 0.5
			body.height = ln * 0.55
			body.radial_segments = 16
			body.material = mat
			var bm := MeshInstance3D.new()
			bm.mesh = body
			bm.rotation_degrees = Vector3(90, 0, 0)
			bm.position = Vector3(0, 0, ln * 0.225)
			_round.add_child(bm)
			var nose := CylinderMesh.new()
			nose.top_radius = d * 0.06
			nose.bottom_radius = d * 0.5
			nose.height = ln * 0.45
			nose.radial_segments = 16
			nose.material = mat
			var nm := MeshInstance3D.new()
			nm.mesh = nose
			nm.rotation_degrees = Vector3(-90, 0, 0)
			nm.position = Vector3(0, 0, -ln * 0.275)
			_round.add_child(nm)
		add_child(_round)
	if _round != null:
		_round.visible = on
	for c in get_children():
		if c != _round and c is MeshInstance3D:
			(c as MeshInstance3D).visible = not on

func _ready() -> void:
	var mi := MeshInstance3D.new()
	# A cross of two quads along the flight axis. Billboarding fought the
	# look_at that keeps the round pointed along its travel, which is what
	# made the bolts sit at the wrong angle.
	# Hotter than the old orange, and over-bright so it blooms: a tracer is
	# a burning pellet, and what the eye picks out at two kilometres is the
	# glare rather than the colour.
	var colour := Color(2.4, 1.35, 0.55, 0.95)
	# Stretched along the way it is going, by how fast it is going.
	#
	# The round was a fixed nine metres of quad. A cannon shell leaves the
	# muzzle at a kilometre a second and covers sixteen metres in a frame,
	# so nine metres is shorter than the gap between one drawn position and
	# the next: it reads as a dot flickering across the sky, which is why
	# neither the gun nor the anti-aircraft cannon looked like it was firing
	# tracer. A streak longer than the step joins up into a line, which is
	# what tracer actually looks like.
	var speed: float = vel.length()
	var half: float = clampf(speed * 0.013, 4.5, 30.0)
	var wide: float = clampf(speed * 0.0009, 0.55, 1.5)
	if small:
		# A cannon streak is nine metres by one, which across a street is
		# a searchlight. A rifle round is a line you half see.
		half = clampf(speed * 0.0032, 0.7, 2.8)
		# as wide as what it is: a .50 is twice the line a carbine's is
		wide = 0.035 * Firearm.heft(kit)
		colour = Color(2.2, 1.5, 0.7, 0.9 * glow)
	elif light:
		# Between the two: a third of a shell's streak and a fifth of its
		# width, and red where the shell is yellow-white.
		half = clampf(speed * 0.0045, 2.0, 6.0)
		wide = 0.18
		colour = Color(2.6, 0.42, 0.22, 0.9)
	# A handful of shapes rather than one per round: the length to a
	# quarter metre on a rifle round and a metre on a shell, which is
	# less than the streak moves in a frame.
	half = snappedf(half, 0.25 if small else 1.0)
	wide = snappedf(wide, 0.005 if small else 0.05)
	var ckey: int = colour.to_rgba64()
	var mat: Variant = Effects.streak_mats.get(ckey)
	if mat == null:
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_color = colour
		sm.albedo_texture = Effects.glow_texture()
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.render_priority = 6
		Effects.streak_mats[ckey] = sm
		mat = sm
	var mkey := Vector2(half, wide)
	var cached: Variant = Effects.streaks.get(mkey)
	if cached != null:
		mi.mesh = cached
		mi.material_override = mat
		_finish_ready(mi, half)
		return
	# Built by hand, with texture coordinates. It was two MeshKit quads,
	# and MeshKit writes none: every vertex sampled the glow at (0, 0),
	# which is the transparent corner of a radial gradient, so the streak
	# was added to the screen as black -- every gun in the game fired
	# invisible rounds. Across the streak the glow falls off to the edges;
	# along it the core is hottest in the middle and the ends taper.
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for roll in [0.0, PI * 0.5]:
		var up := Vector3(cos(roll), sin(roll), 0.0) * wide
		var b := verts.size()
		# All of it behind the round, none of it ahead. Centred on the
		# round, half the streak stuck out backwards from the muzzle the
		# moment it was fired -- thirteen metres of it for a cannon shell
		# -- which from a chase camera, a turret camera or over a man's
		# shoulder is a line of fire that starts at the lens.
		verts.append_array(PackedVector3Array([
			up, -up,
			-up + Vector3(0, 0, half * 2.0), up + Vector3(0, 0, half * 2.0)]))
		uvs.append_array(PackedVector2Array([
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	Effects.streaks[mkey] = m
	mi.mesh = m
	mi.material_override = mat
	_finish_ready(mi, half)

func _finish_ready(mi: MeshInstance3D, half: float) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_mi = mi
	_len = half * 2.0
	if not small:
		# A shell's tracer is a pellet of burning compound in its base: a
		# white-hot point at the head of the line, and the line itself hot
		# in the middle and coloured at its edges -- not one flat smear.
		var res: Dictionary = Effects.tracer_res()
		var core := MeshInstance3D.new()
		core.mesh = _mi.mesh
		core.material_override = res["core_m"]
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# narrower, and only the front of the line
		core.scale = Vector3(0.32, 0.32, 0.55)
		mi.add_child(core)
		_head = MeshInstance3D.new()
		_head.mesh = res["head"]
		_head.material_override = res["head_m"] if not light else res["head_red_m"]
		_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_head_w = 0.9 if not light else 0.35
		add_child(_head)
	# nothing to draw until it has gone somewhere
	mi.scale = Vector3(1.0, 1.0, 0.001)
	top_level = true
	reset_physics_interpolation.call_deferred()

var _mi: MeshInstance3D = null
var _len := 1.0
## The burning point at the head of a shell's line, and how wide it is drawn
## up close (metres).
var _head: MeshInstance3D = null
var _head_w := 0.9
## Where it left the barrel. The streak is never longer than the distance
## the round has actually covered, so it grows out of the muzzle instead of
## appearing full length across it.
var _born := Vector3.INF

## Where the barrel is, from where the round set out.
##
## They are not always one place. With something low in front of the barrel and
## not of his eyes, a man's round is sent from his line of sight (`WalkerArms`),
## and with the view over his shoulder that is the middle of the screen, a pace
## from the weapon. It is still drawn coming out of the barrel, and is on its
## own line by the time it has gone `_ease` metres.
var _aside := Vector3.ZERO
var _ease := EASE
const EASE := 12.0
## An arrow, drawn instead of the line (`Arrows.dress`).
var arrow: Node3D = null
const ARROW_AT := Vector3(0.0, 0.0, -0.05)

## Drawn as if it came out of a barrel ending at `mouth`. Said once, as it is
## fired.
func out_of(mouth: Vector3) -> void:
	_aside = mouth - global_position
	# and on its line before it is at the first thing it could meet
	_ease = clampf(Firearm.sight_range(global_position, vel.normalized(), EASE) * 0.9, 0.5, EASE)

## How far off its line it is drawn `gone` metres on, in its own frame.
func _off_line(gone: float) -> Vector3:
	return _aside * global_basis * clampf(1.0 - gone / _ease, 0.0, 1.0)

## Kept a few pixels wide however far off it is. A metre and a half of
## streak is a sliver at a kilometre and nothing at two, and a tracer is
## a thing you see from a long way: the eye picks out the glare, not the
## size of the pellet. Widened, never lengthened -- the length is how far
## it travels in a frame, and that is what makes it read as a line.
func _process(_dt: float) -> void:
	if _mi == null:
		return
	var gone: float = 0.0 if _born == Vector3.INF else _born.distance_to(global_position)
	if arrow != null:
		arrow.position = ARROW_AT + _off_line(gone)
		set_process(gone < _ease)
		return
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var far: float = eye.global_position.distance_to(global_position)
	var s: float = clampf(far / 420.0, 1.0, 7.0)
	if light:
		s = clampf(far / 160.0, 1.0, 9.0)
	if small:
		s = clampf(far / 22.0, 1.0, 24.0)
	var long: float = clampf(gone / _len, 0.001, 1.0)
	_mi.scale = Vector3(s, s, long)
	if _aside != Vector3.ZERO:
		# its head as far off the line as it is by now, and its tail as far as
		# it was back there
		var head: Vector3 = _off_line(gone)
		var tail: Vector3 = _off_line(gone - long * _len)
		_mi.transform = Transform3D(Basis(Vector3(s, 0.0, 0.0), Vector3(0.0, s, 0.0),
			Vector3(0.0, 0.0, long) + (tail - head) / _len), head)
		if gone - long * _len > _ease:
			_aside = Vector3.ZERO
	if _head != null:
		# it flickers as it burns
		_head.scale = Vector3.ONE * _head_w * s * randf_range(0.8, 1.15)

## What the kill feed puts a kill by this round down to, if not the gun in
## the shooter's hands: whatever was being fired when it was made.
var cause := ""
## Through a wall, or the skin of something, on its way: a kill it makes from
## here on is a wallbang.
var walled := false

func _physics_process(delta: float) -> void:
	var _pb := Sim.prof_at()
	if not _through_air(delta):
		var was_cause: String = KillFeed.cause
		var was_wall: bool = KillFeed.wall
		if cause != "":
			KillFeed.cause = cause
		KillFeed.wall = walled
		_fly(delta)
		KillFeed.cause = was_cause
		KillFeed.wall = was_wall
	Sim.prof_end(&"fx.bullet", _pb)

# --------------------------------------------------------- nothing but air
#
# Nearly every tick of nearly every round is through empty air, and the long way
# round (`_fly`) asked a dozen things in turn to find that out: seventy rounds
# in a street were the most the game's own code did. The extension keeps where
# everything is that a round could have anything to do with, and answers for
# all of it at once (`air_fly`, in `flight.rs`). It never says a round is clear
# when it is not; it may say it is not when it is, and then `_fly` decides.

## The tick `_look_about` last looked for.
static var _looked := -1
## Something is about that is not a matter of how near it is, and every round
## goes the long way: a starship, with its own frame to fly in.
static var _long_way := false

## A tick with nothing in the way of the round, flown: false if there may be
## something, and nothing has been done.
func _through_air(delta: float) -> bool:
	# not one fired in a hold, or by somebody who is in one
	if _hold() != null or _riding != null or _aboard() != null:
		return false
	if Engine.get_physics_frames() != _looked:
		_look_about()
	if _long_way:
		return false
	if not Obstacles._fresh.is_empty():
		Obstacles.tell()
	if not StreetLamps._laid_out:
		StreetLamps._lay_out()
	var from: Vector3 = global_position
	if _born == Vector3.INF:
		_born = from
	var on: Vector4 = Sim.native.air_fly(from, vel, drag, delta, _flown, team, Sim.G_ALL)
	if on.w < 1.0:
		return false
	life -= delta
	vel = Vector3(on.x, on.y, on.z)
	_flown += vel.length() * delta
	var to: Vector3 = from + vel * delta
	if vel.length_squared() > 1.0:
		global_transform = Transform3D(Basis.looking_at(vel), to)
	else:
		global_position = to
	if life <= 0.0:
		if small:
			ended_at = to
		queue_free()
	return true

static func _ball(at: Vector3, r: float) -> Vector4:
	return Vector4(at.x, at.y, at.z, r)

## Where everything is that comes and goes, for this tick's rounds: a place and
## how near it a round has to be looked at the long way.
static func _look_about() -> void:
	_looked = Engine.get_physics_frames()
	var tree := Engine.get_main_loop() as SceneTree
	_long_way = tree == null or not Sim.globe or Sim.space_frame or Starship.live != null
	if _long_way:
		return
	Sim.hit_scan()
	Sim.roads.index_bridges()
	var rest := PackedVector4Array()
	# whoever is listening for it going by; and he may have moved a bit since
	var eye: Camera3D = tree.root.get_camera_3d()
	if eye != null:
		rest.append(_ball(eye.global_position, 12.0))
	for n in tree.get_nodes_in_group(&"holds"):
		var ac := n as Aircraft
		if ac != null and ac.alive:
			rest.append(_ball(ac.global_position, ac.bounds.size.length() * 0.5 + 10.0))
	for p in Ragdoll.cores():
		rest.append(_ball(p, 2.5))
	if Grenade.live > 0:
		for g in tree.get_nodes_in_group(&"grenades"):
			rest.append(_ball((g as Node3D).global_position, 2.0))
	if Charge.live > 0:
		for g in tree.get_nodes_in_group(&"charges"):
			rest.append(_ball((g as Node3D).global_position, 1.0))
	var pools := PackedVector4Array()
	if not Effects.TANKER_LOAD.Spill.all.is_empty():
		for s in Effects.TANKER_LOAD.Spill.all:
			if is_instance_valid(s) and not s.lit:
				# (it spreads while it is being shot at)
				pools.append(_ball((s as Node3D).global_position, float(s.radius()) + 0.4))
		for l in Effects.TANKER_LOAD.leaking:
			if is_instance_valid(l) and not l.burning and l.litres > 0.0:
				for h: Array in l.holes:
					if (h[2] as GPUParticles3D).emitting:
						rest.append(_ball((l.tank as Node3D).to_global(h[0]), 5.0))
	for d: Dictionary in Sim.decks:
		var o: Vector3 = d["origin"]
		rest.append(_ball(Vector3(o.x, float(d["y"]) - Sim.planet_drop(o.x, o.z), o.z), (d["half"] as Vector2).length() + 20.0))
	for f: Array in Obstacles._frames:
		if bool(f[5]):
			rest.append(_ball((f[0] as Transform3D).origin, float(f[3]) + 10.0))
	Sim.native.air_about(Ballistics.spin(), Sim.man_pos, Sim.man_team, Effects.REACH_MAN,
		Sim.hit_pos, Sim.hit_team, Sim.hit_reach, rest, pools)

func _through() -> void:
	walled = true
	KillFeed.wall = true

## In at one side of a piece of furniture and out at the other (`Furnish.met`),
## on its way from `from` to `to`.
func _splinter(m: Array, from: Vector3, to: Vector3) -> void:
	var world := get_tree().current_scene
	var dir: Vector3 = vel.normalized()
	Effects.bullet_impact(world, from.lerp(to, m[0]) - dir * 0.01, true, dir, m[3], null, Firearm.heft(kit), m[5])
	Effects.bullet_impact(world, from.lerp(to, m[1]) + dir * 0.03, true, dir, m[4], null, Firearm.heft(kit), m[5])

## A round fired aboard a starship goes with the ship. It is flown in the
## ship's own frame -- moved and turned each tick by however the ship has been
## -- rather than given the ship's speed and left to keep up with it: at
## orbital speed the two are a hundred metres apart by the next tick. Out of
## the ship it has the ship's speed, and is the world's.
var _ride_xf := Transform3D()
var _riding: Starship = null

func _ride() -> void:
	var h: Node3D = _hold()
	if h != null and _hold_owner is Starship:
		var now: Transform3D = h.global_transform
		if _riding == null:
			# fired on the last tick, from where the ship was then
			_riding = _hold_owner
			_ride_xf = _riding.xf_was
		var by: Transform3D = now * _ride_xf.affine_inverse()
		global_position = by * global_position
		vel = by.basis * vel
		_ride_xf = now
	elif _riding != null:
		if is_instance_valid(_riding):
			vel += _riding.linear_velocity
		_riding = null

func _fly(delta: float) -> void:
	_ride()
	life -= delta
	var from := global_position
	if _born == Vector3.INF:
		_born = from
	vel = Ballistics.step(from, vel, drag, delta, _flown)
	var to := from + vel * delta
	_flown += vel.length() * delta
	# through a window on the way: the pane goes, the round carries on
	if not harmless:
		Glass.hit(from, to)
		StreetLamps.shot(from, to)
	if small:
		if _small_step(from, to):
			return
		global_position = to
		if vel.length_squared() > 1.0:
			look_at(to + vel, Vector3.UP)
		if life <= 0.0:
			ended_at = to
			queue_free()
		return
	# Buildings and what stands in the street, the same as a rifle round.
	# Shells and machine-gun rounds were tested against the ground and
	# against targets and nothing else: a coaxial, an aeroplane's cannon,
	# the chin gun and the anti-aircraft guns all fired straight through
	# houses, and the man behind the wall was hit through it.
	#
	# (What bursts, bursts on a wardrobe. What does not goes through the
	# contents of a room as though they were not there.)
	var wall_t: float = Furnish.segment(from, to, he > 0.0)
	var wall_id: int = Obstacles.seg_id
	for m: Array in Furnish.through:
		_splinter(m, from, to)
	var dirt_t: float = Sim.ground_line(from, to)
	var end: Vector3 = to if minf(wall_t, dirt_t) >= 1.0 else from.lerp(to, minf(wall_t, dirt_t))
	if not harmless:
		Effects.TANKER_LOAD.fuel_shot(from, end, shooter if is_instance_valid(shooter) else null)
	Grenade.struck(get_tree(), from, end)
	if not harmless:
		Charge.struck(get_tree(), from, end)
	global_position = end
	if vel.length_squared() > 1.0:
		look_at(end + vel, Vector3.UP)
	# men on foot as well as everything on the radar picture: a coaxial
	# machine gun that could not hit a rifleman was no use in a street
	#
	# Read from the picture `Sim` keeps for the tick: where everything is,
	# how big and whose, as plain arrays. This used to join the two groups
	# into a fresh array for every round on every tick and then ask each
	# thing in it five questions; now what the step cannot reach, and what
	# is on the round's own side, costs a subtraction and a compare.
	Sim.hit_scan()
	var mid: Vector3 = (from + end) * 0.5
	var half_step: float = from.distance_to(end) * 0.5
	for pass_i in 2:
		var men: bool = pass_i == 1
		var pos: PackedVector3Array = Sim.man_pos if men else Sim.hit_pos
		var whose: PackedInt32Array = Sim.man_team if men else Sim.hit_team
		var nodes: Array = Sim.man_nodes if men else Sim.hit_nodes
		var rads: PackedFloat32Array = Sim.hit_rad
		var aboard: Node = _aboard()
		for i in pos.size():
			if whose[i] == team and (men or nodes[i] != aboard):
				continue
			var r: float = Effects.REACH_MAN if men else rads[i]
			# through the windows of anything it passes: the crew sit well out
			# from the middle the rest of this measures from
			if not men and not harmless:
				var cr: float = half_step + Effects.REACH_HIT
				if pos[i].distance_squared_to(mid) < cr * cr:
					var cn: Variant = nodes[i]
					if is_instance_valid(cn) and cn != shooter and cn.has_method("crew_cross") \
							and cn.is_alive():
						var cc: Vector2 = cn.crew_cross(from, end)
						if cc.x >= 0.0:
							cn.hit_crew(int(cc.y), from.lerp(end, cc.x),
								shooter if is_instance_valid(shooter) else null)
			if aboard != null and nodes[i] == aboard:
				continue
			var car: Tank = nodes[i] as Tank if not men and is_instance_valid(nodes[i]) and nodes[i] is Tank else null
			if car != null and not car.is_civil():
				car = null
			var reach: float = half_step + (8.0 if car != null else r)
			if pos[i].distance_squared_to(mid) > reach * reach:
				continue
			var n: Variant = nodes[i]
			if not is_instance_valid(n) or n == shooter:
				continue
			if not Sim.still_there(n):
				continue
			if men:
				r = n.hit_radius() if n.has_method("hit_radius") else 6.0
			var np: Vector3 = n.global_position
			var cp: Vector3 = Geometry3D.get_closest_point_to_segment(np, from, end)
			# still closing on an aircraft: it is hit at its nearest, next step,
			# not short of it -- or a round never reached the cockpit
			if n is Aircraft and cp.distance_squared_to(end) < 1e-6 and end == to:
				continue
			var hc: Array = car.hull_cross(from, end) if car != null else []
			if not hc.is_empty() or (car == null and cp.distance_to(np) < r):
				if car != null:
					end = from.lerp(end, hc[0])
				if n.has_method("take_hit") and not harmless:
					n.take_hit(dmg, shooter if is_instance_valid(shooter) else null)
					if car != null:
						car.round_at(end, dmg, shooter if is_instance_valid(shooter) else null)
				ended_at = end
				if he > 0.0:
					_he(end, he, 0.0)
				else:
					Effects.dust(get_tree().current_scene, end, 0.4 if light else 1.2)
				queue_free()
				return
	# the dead in its way are thrown by it; a heavy round goes on through
	if not Ragdoll.live.is_empty():
		var rh: Array = Ragdoll.ray(from, end)
		if not rh.is_empty() and not _struck.has(rh[1]):
			_struck.append(rh[1])
			var rat: Vector3 = from.lerp(end, float(rh[0]))
			(rh[1] as Ragdoll).struck(String(rh[2]), rat, end - from, _weight() * 2.0)
			Effects.blood(get_tree().current_scene, rat, vel.normalized())
			_rag_wound(rh[1] as Ragdoll, String(rh[2]), rat, end - from, dmg)
	if wall_t < 1.0 and wall_t <= dirt_t:
		ended_at = end
		if not harmless:
			Effects.TANKER_LOAD.parked_shot(get_tree().current_scene, wall_id, end, vel.normalized(),
				shooter if is_instance_valid(shooter) else null)
		# just short of the face, so the burst is on this side of it
		var face: Vector3 = end - vel.normalized() * 0.08
		if he > 0.0:
			_he(face, he * 0.85, dmg)
			if not harmless:
				TownSet.car_gunned(wall_id, end, dmg)
		else:
			Effects.bullet_impact(get_tree().current_scene, face, true, Vector3.ZERO, Vector3.ZERO,
				null, Firearm.heft(kit))
			if not harmless:
				_chew(wall_id, end, vel.normalized())
		queue_free()
		return
	if dirt_t < 1.0 or end.y < Sim.height_at(end.x, end.z):
		ended_at = end
		if he > 0.0:
			_he(end, he * 0.85, dmg)
		else:
			Effects.dust(get_tree().current_scene, end, 0.5 if light else 1.6)
		queue_free()
	elif life <= 0.0:
		queue_free()

## One tick of a rifle round. Walls first, because whatever is behind one
## is safe from it; then anyone standing in what is left of the path; and
## last, whether it went close enough past the listener to be heard.
## The aircraft whose hold or cabin the shooter is on foot in, if any: its
## crew are not out of reach of him for being on his side.
func _aboard() -> Node:
	if is_instance_valid(shooter) and shooter is Walker and (shooter as Walker).frame != null:
		var o: Node = (shooter as Walker).frame_owner
		return o if is_instance_valid(o) else null
	return null

## What a round's calibre (`pen`) pays to go through an aircraft's skin and
## the lining inside it: a pistol, a PDW or a shotgun's pellets stop in it; a
## rifle round goes in, and has enough left to come out the far side; a
## sniper's round goes through a man in there as well, and a fifty through
## nearly everything.
const SKIN_COST := 0.12
## The aircraft a round has come out of the far side of: not hit again by its
## own skin on the way out.
var _out_of: Node = null

## Where a round going `dir` through the skin of `ac` at `at` comes out into
## its hold's open space, or INF if there is none within reach -- it went into
## the structure, the wing root, an engine: it stops there.
func _through_skin(ac: Aircraft, at: Vector3, dir: Vector3) -> Vector3:
	var hold: Node3D = ac.hold_node()
	var inv: Transform3D = hold.global_transform.affine_inverse()
	for k in range(1, 31):
		var q: Vector3 = at + dir * (0.05 * float(k))
		if HoldSpace.at(hold, ac, inv * q) == HoldSpace.OPEN:
			return q + dir * 0.02
	return Vector3.INF

## Past a wall met inside a hold, going `dir` from `at`: [where, out of the
## aircraft] -- open hold again past something thin, or out in the air past
## the skin -- or empty if it is too much to go through.
func _past_wall(ac: Aircraft, hold: Node3D, at: Vector3, dir: Vector3) -> Array:
	var inv: Transform3D = hold.global_transform.affine_inverse()
	var ainv: Transform3D = ac.global_transform.affine_inverse()
	for k in range(1, 31):
		var q: Vector3 = at + dir * (0.05 * float(k))
		var lq: Vector3 = inv * q
		var st: int = HoldSpace.at(hold, ac, lq)
		if st == HoldSpace.OPEN and k <= 12:
			return [q + dir * 0.02, false]
		if not ac.in_fuselage(ainv * q) and not Effects._in_hold_skin(ac, q):
			return [q + dir * 0.02, true]
	return []

## The hold or cabin the round was fired in, while it is still in it.
var _hold_done := false
var _hold_node: Node3D = null
var _hold_owner: Node = null

## A picture of a round somebody on another machine fired aboard `o`: there is
## no shooter here to ask which hold he was in.
func carried_in(h: Node3D, o: Node) -> void:
	_hold_node = h
	_hold_owner = o

func _hold() -> Node3D:
	if _hold_done:
		return null
	if _hold_node == null:
		if not (is_instance_valid(shooter) and shooter is Walker and (shooter as Walker).frame != null):
			_hold_done = true
			return null
		_hold_node = (shooter as Walker).frame
		_hold_owner = (shooter as Walker).frame_owner
	if not is_instance_valid(_hold_node):
		_hold_done = true
		return null
	return _hold_node

func _small_step(from: Vector3, to_in: Vector3) -> bool:
	var a := from
	for layer in 6:
		if a.distance_squared_to(to_in) < 1e-4:
			return false
		var r: int = _small_leg(a, to_in)
		if r == 0:
			return false
		if r != 2:
			return true
		a = _resume
	# six things in one step is a round that has found a seam to run along
	ended_at = a
	queue_free()
	return true

## One stretch of that tick, as far as the first thing in the way: 0 if
## nothing was, 1 if the round ended there, 2 if it went through and goes
## on from `_resume`, and 3 if it went through and is where it comes out.
func _small_leg(from: Vector3, to_in: Vector3) -> int:
	var world := get_tree().current_scene
	var stop := to_in
	var wall: float = Furnish.segment(from, stop)
	var wall_exit: float = Obstacles.seg_exit
	var wall_soft: bool = Obstacles.seg_soft
	var wall_id: int = Obstacles.seg_id
	# a piece of furniture: what of it is in the way, and how much (`Furnish.met`)
	var piece: Array = Furnish.struck
	# and the ground, on the same footing: whatever is behind a fold in
	# the road is as safe from the round as whatever is behind a wall
	var dirt: float = Sim.ground_line(from, to_in)
	var cut: float = minf(wall, dirt)
	# Fired inside an aircraft: its floor, sides, roof and cargo, as the men
	# walking in it have them (`HoldSpace`). They were not in the field at
	# all, and a round fired down the hold went out through the side.
	var hold_n := Vector3.ZERO
	var hold_node: Node3D = _hold()
	if hold_node != null:
		var inv: Transform3D = hold_node.global_transform.affine_inverse()
		var hs: Dictionary = HoldSpace.segment(hold_node, _hold_owner, inv * from, inv * to_in)
		if bool(hs["out"]) or float(hs["t"]) >= 1.0 and HoldSpace.at(hold_node, _hold_owner,
				inv * from) != HoldSpace.OPEN:
			# out of the door or off the ramp: the world's from here on
			_hold_done = true
		elif float(hs["t"]) < cut:
			cut = float(hs["t"])
			hold_n = (hold_node.global_transform.basis * (hs["n"] as Vector3)).normalized()
	if cut < 1.0:
		stop = from.lerp(to_in, cut)
	if not harmless:
		Effects.TANKER_LOAD.fuel_shot(from, stop, shooter if is_instance_valid(shooter) else null)
	# a grenade in the air, or on the ground, in the round's way
	Grenade.struck(get_tree(), from, stop)
	if not harmless:
		Charge.struck(get_tree(), from, stop)
	var best: Node = null
	var best_t := 2.0
	var best_k := 0.0
	var best_rotor := -1
	# a round through a cockpit window, and whom it found there
	var crew_node: Node = null
	var crew_t := 2.0
	var crew_i := -1
	Sim.hit_scan()
	var step_mid: Vector3 = (from + stop) * 0.5
	var half_len: float = from.distance_to(stop) * 0.5
	var aboard: Node = _aboard()
	for pass_i in 2:
		var men: bool = pass_i == 0
		var pos: PackedVector3Array = Sim.man_pos if men else Sim.hit_pos
		var whose: PackedInt32Array = Sim.man_team if men else Sim.hit_team
		var nodes: Array = Sim.man_nodes if men else Sim.hit_nodes
		# not its own side, nor anything the step cannot reach, before anything
		# is asked of it -- but the crew of the aircraft he is standing in, who
		# are right there in front of him, can be shot
		for i in Sim.native.within(pos, whose, team, step_mid,
				half_len + (Effects.REACH_MAN if men else Effects.REACH_HIT),
				nodes.find(shooter) if loose and is_instance_valid(shooter)
				else (-1 if men or aboard == null else nodes.find(aboard))):
			var n: Variant = nodes[i]
			if not men and not harmless and is_instance_valid(n) and n != shooter \
					and n.has_method("crew_cross") and n.is_alive():
				var cc: Vector2 = n.crew_cross(from, stop)
				if cc.x >= 0.0 and cc.x < best_t:
					best = n
					best_t = cc.x
					best_k = 1.0
					best_rotor = -1
					crew_node = n
					crew_t = cc.x
					crew_i = int(cc.y)
					continue
			# the rest of the one he is in is not his to shoot
			if aboard != null and n == aboard:
				continue
			if not is_instance_valid(n) or (n == shooter and not loose) or _struck.has(n) \
					or (n is Aircraft and (n as Node).is_in_group("holds")):
				# an aircraft with a hold is hollow: it is asked below, by
				# its shape, rather than as a ball round its middle
				continue
			if not Sim.still_there(n):
				continue
			var k := 0.0
			var at := 0.0
			if n.has_method("bullet_hit"):
				var r: Vector2 = n.bullet_hit(from, stop)
				k = r.x
				at = r.y
			elif n is Tank and (n as Tank).is_civil():
				var hc: Array = (n as Tank).hull_cross(from, stop)
				if not hc.is_empty():
					k = 1.0
					at = hc[0]
			elif n is ExplosiveBarrel:
				var ec: float = (n as ExplosiveBarrel).crossed(from, stop)
				if ec >= 0.0:
					k = 1.0
					at = ec
			elif not men:
				var rad: float = Sim.hit_rad[i]
				var c: Vector3 = Geometry3D.get_closest_point_to_segment(
					n.global_position, from, stop)
				# Not yet, while it is still closing on an aircraft: the ball
				# round the middle of one reaches metres past its cockpit, and
				# taken at the end of the step the round stopped short of the
				# canopy every time, so nobody in one could be hit.
				var closing: bool = n is Aircraft and c.distance_squared_to(stop) < 1e-6 \
					and cut >= 1.0
				if c.distance_to(n.global_position) < rad and not closing:
					k = 1.0
					at = from.distance_to(c) / maxf(from.distance_to(stop), 0.001)
			# a helicopter's rotors reach well past the ball round its
			# middle, and a blade is not armour: asked of on their own
			if n is Helicopter and not harmless:
				var rc: Vector2 = (n as Helicopter).rotor_cross(from, stop)
				if rc.x >= 0.0 and rc.x < best_t and (k <= 0.0 or rc.x < at):
					best = n
					best_t = rc.x
					best_k = 1.0
					best_rotor = int(rc.y)
					continue
			if k > 0.0 and at < best_t:
				best = n
				best_t = at
				best_k = k
				best_rotor = -1
			elif k <= 0.0 and n.has_method("suppress") and not _scared.has(n):
				# past his chest, or into the wall he is behind
				var chest: Vector3 = n.global_position + Vector3(0, 0.9, 0)
				var miss: float = Geometry3D.get_closest_point_to_segment(
					chest, from, stop).distance_to(chest)
				if miss < NEAR_MISS:
					_scared.append(n)
					n.suppress(clampf(dmg / 110.0, 0.10, 0.6)
						* (1.0 - 0.6 * miss / NEAR_MISS),
						from if _born == Vector3.INF else _born)
	# The airframes with someone inside them, by their shape: into the
	# skin anywhere but through the open ramp is a hit on the aircraft --
	# from outside, or from a man in its own hold.
	var hh: Array = Effects.hull_hit(from, stop)
	# (not the skin in front of a crewman the round has already found: a
	# rifle round goes through a fuselage, or the glass, into the man)
	# Fired inside it, its inside is what it meets (`HoldSpace`, above), not
	# the outside of the skin: up on a flight deck in the nose, where the
	# fuselage narrows, the skin's shape had the man outside it and every
	# round stopped half a metre from the muzzle.
	if hh[1] != null and ((hold_node != null and hh[1] == _hold_owner) or hh[1] == _out_of):
		hh = [2.0, null]
	if hh[1] != null and float(hh[0]) < best_t and hh[1] != crew_node:
		best = hh[1]
		best_t = float(hh[0])
		best_k = 1.0
		best_rotor = -1
	# The dead in the way: moved by it, and the round goes on through.
	# (Everybody has his own of them. Another machine's round moves mine as mine does.)
	if not Ragdoll.live.is_empty():
		var rag_to: Vector3 = from.lerp(stop, clampf(best_t, 0.0, 1.0)) if best != null else stop
		var rh: Array = Ragdoll.ray(from, rag_to)
		if not rh.is_empty() and not _struck.has(rh[1]):
			_struck.append(rh[1])
			var rat: Vector3 = from.lerp(rag_to, float(rh[0]))
			(rh[1] as Ragdoll).struck(String(rh[2]), rat, stop - from, _weight())
			Effects.blood(world, rat, vel.normalized())
			if _rag_wound(rh[1] as Ragdoll, String(rh[2]), rat, stop - from, dmg):
				# ridden: it waits here while the camera goes through him,
				# instead of flying the rest of the tick without it
				global_position = rat
				return 3
	# into the inside of the aircraft he is in, and nobody in the way: the
	# aircraft takes it, where the round met it -- the wall he can see, not
	# the outside of the skin a metre beyond it
	# Through what it met in there, with the calibre for it: a seat, a
	# partition, or the skin on the far side and out into the air again.
	if best == null and hold_n != Vector3.ZERO and pen >= SKIN_COST and is_instance_valid(_hold_owner) \
			and _hold_owner is Aircraft:
		var dir_n: Vector3 = vel.normalized()
		var past: Array = _past_wall(_hold_owner as Aircraft, hold_node, stop, dir_n)
		if not past.is_empty():
			var frac2: float = 0.012 if _hold_owner is Helicopter else 0.006
			_hold_owner.take_hit(dmg * frac2, shooter if is_instance_valid(shooter) else null)
			Effects.bullet_impact(world, stop - dir_n * 0.01, true, dir_n, hold_n, hold_node,
				Firearm.heft(kit))
			pen -= SKIN_COST
			dmg *= 0.85
			_through()
			if bool(past[1]):
				# out of the aircraft: the world's from here, and a hole in
				# the outside where it came out
				_hold_done = true
				_out_of = _hold_owner
				Effects.bullet_impact(world, past[0], true, dir_n, dir_n, _hold_owner as Node3D,
					Firearm.heft(kit))
			_resume = past[0]
			return 2
	if best == null and hold_n != Vector3.ZERO and is_instance_valid(_hold_owner) \
			and _hold_owner is Aircraft:
		best = _hold_owner
		best_t = 1.0
		best_k = 1.0
		best_rotor = -1
	elif hold_n != Vector3.ZERO and best != null and best_t >= 1.0:
		best = null
	if best != null:
		var where := from.lerp(stop, clampf(best_t, 0.0, 1.0))
		ended_at = where
		var was_alive: bool = not best.has_method("is_alive") or best.is_alive()
		var fig_hit: Pilot = null
		# where it went in, and out, and what it took with it (`Wounds`) --
		# before the damage: a round that kills him puts him down as a
		# ragdoll there and then, and the holes go with the body he falls as
		if best.has_method("bullet_hit") and not best.is_in_group("range_target"):
			var fig_w: Pilot = best.get("body") as Pilot if "body" in best else (best as Pilot if best is Pilot else null)
			if fig_w != null and is_instance_valid(fig_w):
				fig_hit = fig_w
				var near_w: float = 999.0 if _born == Vector3.INF else _born.distance_to(where)
				var wp: float = dmg if wound_power < 0.0 else wound_power
				Wounds.shot(fig_w, where, vel.normalized(), wp * (2.5 if heavy else 1.0), ball_d > 0.0 or wp < 15.0,
					pen >= MAN_COST or wound_through, near_w, ball_d)
				# and inside him: the bones it broke, the organs it tore
				Insides.damage(fig_w, fig_w.last_path, wp * (2.5 if heavy else 1.0))
		# a rifle round does nothing to armour plate but mark the paint
		var plate: bool = (best is Tank and not (best as Tank).is_civil()) or best is Ship
		if best == crew_node and best_t == crew_t and crew_i >= 0:
			# through the glass: not a hole in it, the man behind it
			best.hit_crew(crew_i, where, shooter if is_instance_valid(shooter) else null)
		elif best is Aircraft:
			# A rifle round into an aeroplane is a hole, not a kill. It took
			# the full damage it does to a man, and an airframe has the
			# health of one: three rounds brought a jet down, and the bigger
			# hits blew parts off it as a rocket does. A helicopter, low and
			# slow and full of things that matter, takes more of it; half an
			# inch of steel core three times as much again.
			#
			# Still too much: a magazine took two fifths of a fighter and
			# three brought it down; a helicopter went in one. Fractions of
			# a point a round now -- a man with a rifle marks the paint.
			var frac: float = 0.012 if best is Helicopter else 0.006
			if heavy:
				frac *= 1.5
			# a blade is not armour: through the disc it is the rotor hit
			if best_rotor >= 0 and best is Helicopter:
				(best as Helicopter).rotor_damage(best_rotor, dmg * (1.5 if heavy else 1.0))
			else:
				best.take_hit(dmg * best_k * frac, shooter if is_instance_valid(shooter) else null)
		elif best is Tank:
			# a car is sheet steel: a round goes in, and enough of them stop
			# it -- the engine, the radiator, the fuel -- a magazine or two,
			# not one. The tyre it went into, if it went into one.
			best.take_hit(dmg * best_k * CAR_ROUND, shooter if is_instance_valid(shooter) else null)
			(best as Tank).round_at(where, dmg * best_k, shooter if is_instance_valid(shooter) else null)
		elif best.has_method("take_hit") and not plate:
			best.take_hit(dmg * best_k, shooter if is_instance_valid(shooter) else null)
		elif heavy and best is Tank:
			# half an inch of steel core does not stop on a scout car
			best.take_hit(dmg * 0.3, shooter if is_instance_valid(shooter) else null)
		# a range board is paper on a post, not a man; and a gun on its legs or a drone is not either
		var flesh: bool = best.has_method("bullet_hit") and not best.is_in_group("range_target") \
			and not (best is SentryTurret or best is Quadcopter)
		if flesh:
			Effects.blood(world, where, vel.normalized())
			# ridden on the bullet camera: what it went through in him
			_xray(best)
		else:
			# paper on a board takes a round with a thwack, not a ricochet;
			# and the hole goes with whatever it is in
			Effects.bullet_impact(world, where, not best.is_in_group("range_target"),
				vel.normalized(), Vector3.ZERO, best as Node3D, Firearm.heft(kit))
			# armour plate met at a slant: the round goes off it, not into it
			if plate and best is Node3D:
				var hf: Array = _hull_face(best as Node3D, from, stop)
				if not hf.is_empty():
					var po: Vector3 = _glance(vel.normalized(), hf[1], GLANCE_PLATE, hf[0])
					if po != Vector3.ZERO:
						_ricochet(hf[0], po, hf[1])
						return 3
		if is_instance_valid(shooter) and best != shooter and shooter.has_method("hit_confirm"):
			var dead_now: bool = was_alive and best.has_method("is_alive") \
				and not best.is_alive()
			shooter.hit_confirm(best_k > 1.5, dead_now)
			if shooter is Walker:
				ServiceRecord.hit(best, kit.get_slice("/", 0), (shooter as Node3D).global_position.distance_to(where))
		# Into an aircraft with an inside to it, from outside: the skin is a
		# couple of millimetres of aluminium and a lining, and a round with
		# the calibre for it goes on through into the hold -- and whoever is
		# in there -- as anything fired in there does (`_hold`, `HoldSpace`).
		if best is Aircraft and best != _hold_owner and pen >= SKIN_COST \
				and (best as Aircraft).hold_node() != null:
			var inside: Vector3 = _through_skin(best as Aircraft, where, vel.normalized())
			if inside != Vector3.INF:
				pen -= SKIN_COST
				_through()
				dmg *= 0.85
				_hold_node = (best as Aircraft).hold_node()
				_hold_owner = best
				_hold_done = false
				_resume = inside
				return 2
		# through him and on, if it has it left to give
		if flesh and pen >= MAN_COST:
			pen -= MAN_COST
			dmg *= 0.7
			_struck.append(best)
			# Killed by it, he is a body now, standing where he stood: the same
			# man, and it has been through him. It was a new one to the round,
			# which went into it on its way out -- wounded twice by one bullet,
			# and the camera riding it started over from in front of him.
			if fig_hit != null and is_instance_valid(fig_hit) and fig_hit.has_meta(&"ragdoll"):
				_struck.append(fig_hit.get_meta(&"ragdoll"))
			# turned by the bones it met in him, or stopped in one
			var bent: Array = _through_body(fig_hit, vel.normalized(), where)
			if not bent.is_empty():
				if bool(bent[2]):
					queue_free()
					return 1
				vel = (bent[0] as Vector3) * vel.length()
				global_position = bent[1]
				return 3
			_resume = where
			return 2
		queue_free()
		return 1
	if hold_n != Vector3.ZERO:
		# into the inside of the aircraft: a hole in it, which goes with it
		Effects.bullet_impact(world, stop - vel.normalized() * 0.01, true, vel.normalized(),
			hold_n, hold_node, Firearm.heft(kit))
		ended_at = stop
		queue_free()
		return 1
	if cut < 1.0:
		var dir: Vector3 = vel.normalized()
		if wall > dirt:
			piece = []
		var stuff: Color = piece[5] if not piece.is_empty() else Color.TRANSPARENT
		var face_n: Vector3 = piece[3] if not piece.is_empty() else \
			(Obstacles.normal_at(wall_id, stop) if wall <= dirt else _ground_n(stop))
		var faced := face_n != Vector3.ZERO
		if not faced:
			face_n = -dir          # a bridge deck: not an entry in the field
		Effects.bullet_impact(world, stop - dir * 0.01, wall <= dirt, dir, face_n,
			null, Firearm.heft(kit), stuff)
		if wall <= dirt and wall_id >= 0 and not harmless:
			Effects.TANKER_LOAD.parked_shot(world, wall_id, stop, dir, shooter if is_instance_valid(shooter) else null)
		if wall <= dirt:
			_chew(wall_id, stop, dir)
		var span: float = from.distance_to(to_in)
		# Met at a slant, it skips off rather than biting. Not off the very
		# corner of something: with a few centimetres of it in the way there
		# is no face to skip along, and it clips through (below) instead.
		if faced:
			var on_wall: bool = wall <= dirt
			var chord: float = (wall_exit - wall) * span if on_wall else 1.0
			if not is_finite(chord) or chord > 0.06:
				var crit: float = (GLANCE_SOFT if wall_soft else GLANCE_HARD) if on_wall else GLANCE_DIRT
				var o: Vector3 = _glance(dir, face_n, crit, stop)
				if o != Vector3.ZERO:
					_ricochet(stop, o, face_n)
					return 3
		if wall <= dirt and pen > 0.0:
			var thick: float = (wall_exit - wall) * span * (0.3 if wall_soft else 1.0)
			if not piece.is_empty():
				thick = piece[2]
			if is_finite(thick) and thick <= pen:
				pen -= thick
				_through()
				dmg *= 0.8
				vel *= 0.92
				var out: Vector3 = from.lerp(to_in, wall_exit) + dir * 0.03
				var n_out: Vector3 = Obstacles.normal_at(wall_id, from.lerp(to_in, wall_exit)) \
					if wall_id >= 0 else Vector3.ZERO
				if not piece.is_empty():
					n_out = piece[4]
				if n_out == Vector3.ZERO:
					n_out = -face_n
				# and a hole on the far side, where it came out
				Effects.bullet_impact(world, out, true, dir, n_out, null, Firearm.heft(kit), stuff)
				# bent on its way out: by a slant, or by the corner it clipped
				var turned: Vector3 = _clip_turn(dir, face_n, n_out, out)
				if turned != dir:
					vel = turned * vel.length()
					global_position = out
					look_at(out + vel, Vector3.UP if absf(turned.y) < 0.98 else Vector3.RIGHT)
					return 3
				if wall_exit >= 1.0:
					# it comes out past where this tick would have left it
					global_position = out
					return 3
				_resume = out
				return 2
		ended_at = stop
		queue_free()
		return 1
	if not _whizzed:
		var eye := get_viewport().get_camera_3d()
		# His own rounds never crack past him. Asked of the camera alone,
		# the bullet camera -- which is nobody's -- had every follow-up
		# round snap past the lens, and it was shooting from nowhere.
		if eye != null and is_instance_valid(shooter) and not (shooter is Walker) \
				and not shooter.is_ancestor_of(eye):
			var c2: Vector3 = Geometry3D.get_closest_point_to_segment(
				eye.global_position, from, stop)
			var miss: float = c2.distance_to(eye.global_position)
			if miss < 3.2 and from.distance_to(eye.global_position) > 4.0:
				_whizzed = true
				Sfx.play_at(world, "whiz" if miss > 1.2 else "snap", c2,
					-3.0, randf_range(0.85, 1.3), 40.0)
	return 0

# ----------------------------------------------------------------- glances
## How many times this round has skipped off something. Twice, and it is a
## tumbling lump of lead with little left in it: the next thing it meets has it.
var _ricos := 0
const RICO_MAX := 2
## How shallow a round must meet each kind of surface to skip off it rather
## than bite: degrees between its path and the face. Masonry throws it back at
## steeper angles than sheet metal or a plank; earth takes all but the
## flattest; armour plate turns a rifle round at anything but square on.
const GLANCE_HARD := 18.0
const GLANCE_SOFT := 11.0
const GLANCE_DIRT := 8.0
const GLANCE_PLATE := 40.0
## How much of its speed the last skip left it (`_glance`).
var _keep := 1.0

## A number in [0, 1) for this round here: the same on every machine that
## flies the same round to the same place, so a copy of somebody else's round
## (`harmless`) skips where his did.
func _roll(at: Vector3, salt: int) -> float:
	var h: int = hash([roundi(at.x * 64.0), roundi(at.y * 64.0), roundi(at.z * 64.0), salt, _ricos])
	return float(h & 0xFFFFFF) / 16777216.0

## Turned from `d` toward `u` (square to it) by `ang` radians.
static func _bend(d: Vector3, u: Vector3, ang: float) -> Vector3:
	return (d * cos(ang) + u * sin(ang)).normalized()

## A direction square to `d`, picked by `r` in [0, 1).
static func _side_of(d: Vector3, r: float) -> Vector3:
	var a: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	var b: Vector3 = d.cross(a)
	return a * cos(r * TAU) + b * sin(r * TAU)

## Whether a round going `dir` into a face whose outward normal is `n` skips
## off it -- and which way, Vector3.ZERO if it bites. `crit` is the surface's
## angle (`GLANCE_*`); a fast, hard round bites where a pistol bullet skips.
## It leaves flatter than it came in, scattered a little by the dent it made,
## and the steeper it came in the more the skip cost it (`_keep`).
func _glance(dir: Vector3, n: Vector3, crit: float, at: Vector3) -> Vector3:
	if _ricos >= RICO_MAX or n == Vector3.ZERO:
		return Vector3.ZERO
	var into: float = -dir.dot(n)
	if into <= 0.0:
		return Vector3.ZERO
	var graze: float = rad_to_deg(asin(clampf(into, 0.0, 1.0)))
	var c: float = crit * lerpf(1.25, 0.7, clampf(pen, 0.0, 1.0))
	var chance: float = 1.0 - smoothstep(c * 0.55, c, graze)
	if chance <= 0.0 or _roll(at, 1) >= chance:
		return Vector3.ZERO
	var along: Vector3 = dir + n * into
	if along.length_squared() < 1e-6:
		return Vector3.ZERO
	along = along.normalized()
	var out_ang: float = deg_to_rad(graze * lerpf(0.25, 0.6, _roll(at, 2)))
	var o: Vector3 = along * cos(out_ang) + n * sin(out_ang)
	var sc: float = deg_to_rad((2.0 + graze * 0.4) * (_roll(at, 3) * 2.0 - 1.0))
	o = _bend(o, n.cross(along).normalized(), sc)
	if o.dot(n) < 0.02:
		o = (o + n * 0.05).normalized()
	_keep = lerpf(0.8, 0.45, clampf(graze / c, 0.0, 1.0))
	return o

## Off it from `at` along `o`: slower, deformed and tumbling, so worth less
## and through less, and heard going.
func _ricochet(at: Vector3, o: Vector3, n: Vector3) -> void:
	_ricos += 1
	vel = o * vel.length() * _keep
	dmg *= _keep * _keep
	pen *= 0.35
	chip *= 0.5
	_through()
	global_position = at + n * 0.02
	if vel.length_squared() > 1.0:
		look_at(global_position + vel, Vector3.UP if absf(o.y) < 0.98 else Vector3.RIGHT)
	Sfx.play_at(get_tree().current_scene, "ricochet", at, -5.0, randf_range(0.85, 1.2), 90.0)

## The ground's slope at `p`, as its normal.
static func _ground_n(p: Vector3) -> Vector3:
	var e := 0.5
	var hx: float = Sim.height_at(p.x + e, p.z) - Sim.height_at(p.x - e, p.z)
	var hz: float = Sim.height_at(p.x, p.z + e) - Sim.height_at(p.x, p.z - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()

## Which way a round comes out of something it went through, into `n_in`'s
## face and out of `n_out`'s. Square through a slab it goes on as it went; at
## a slant it yaws a little coming out; through a corner -- in one face, out
## of the one beside it -- the side with the material holds it back and it
## comes out bent away from it. Less of all of that the more it has left.
func _clip_turn(dir: Vector3, n_in: Vector3, n_out: Vector3, at: Vector3) -> Vector3:
	var stiff: float = 1.0 + 2.0 * maxf(pen, 0.0)
	var into: float = clampf(-dir.dot(n_in), 0.0, 1.0)
	var d: Vector3 = dir
	var away: Vector3 = n_in + n_out
	away -= dir * dir.dot(away)
	if n_in.dot(n_out) > -0.8 and away.length_squared() > 0.04:
		d = _bend(d, away.normalized(), deg_to_rad(10.0 * minf(away.length(), 1.0) / stiff))
	var yaw: float = deg_to_rad(3.0 * (1.0 - into) * _roll(at, 4) / stiff)
	if yaw > 0.002:
		d = _bend(d, _side_of(d, _roll(at, 5)), yaw)
	return dir if d.dot(dir) > 0.99999 else d

## What the bones in a man do to a round going through him (`fig.last_path`,
## `Organs`): met square, gone through; met off its middle, it is turned away
## from the middle of the bone, the more the nearer the edge and the slower
## the round; and every bone costs it. Through only meat it still yaws a
## degree or two. Returns [the way it goes on, where from, whether it
## stopped in a bone], or [] for straight on from where it went in.
func _through_body(fig: Pilot, dir: Vector3, entry: Vector3) -> Array:
	if fig == null or not is_instance_valid(fig):
		return []
	var d: Vector3 = dir
	var at: Vector3 = entry
	var bones := 0
	for p in fig.last_path:
		if bones >= 3:
			break
		if (p as Array).size() < 17 or not bool(p[13]):
			continue
		bones += 1
		var a_in: Vector3 = p[3]
		var a_out: Vector3 = p[4]
		var mid: Vector3 = (a_in + a_out) * 0.5
		var xf: Transform3D = p[7]
		var c0: Vector3 = xf * (p[8] as Vector3)
		var centre: Vector3 = c0
		if int(p[11]) == Organs.CAP:
			centre = Geometry3D.get_closest_point_to_segment(mid, c0, xf * (p[9] as Vector3))
		var off: Vector3 = mid - centre
		off -= d * d.dot(off)
		var half: float = a_in.distance_to(a_out) * 0.5
		# how far off its middle: 0 dead centre, 1 its very edge
		var e: float = off.length() / maxf(sqrt(off.length_squared() + half * half), 1e-4)
		pen -= 0.04 + half
		if pen < 0.0:
			return [d, a_in, true]
		if off.length_squared() > 1e-8:
			d = _bend(d, off.normalized(), deg_to_rad(28.0 * e * e / (1.0 + 1.5 * pen)))
		at = a_out
	var yaw: float = deg_to_rad(2.0 * _roll(entry, 6) / (1.0 + pen))
	d = _bend(d, _side_of(d, _roll(entry, 7)), yaw)
	return [d, at, false]

## Where the line `a`-`b` goes into the box `node` collides with, and that
## face's outward normal: [point, normal], or [] if it misses it.
static func _hull_face(node: Node3D, a: Vector3, b: Vector3) -> Array:
	for c in node.get_children():
		if not (c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D):
			continue
		var cs := c as CollisionShape3D
		var xf: Transform3D = cs.global_transform
		var inv: Transform3D = xf.affine_inverse()
		var la: Vector3 = inv * a
		var ld: Vector3 = inv * b - la
		var h: Vector3 = (cs.shape as BoxShape3D).size * 0.5
		var t0 := -INF
		var t1 := INF
		var ax := -1
		for i in 3:
			if absf(ld[i]) < 1e-9:
				if absf(la[i]) > h[i]:
					return []
				continue
			var ta: float = (-h[i] - la[i]) / ld[i]
			var tb: float = (h[i] - la[i]) / ld[i]
			if ta > tb:
				var sw := ta
				ta = tb
				tb = sw
			if ta > t0:
				t0 = ta
				ax = i
			t1 = minf(t1, tb)
		if t0 > t1 or t1 < 0.0 or ax < 0:
			return []
		var ln := Vector3.ZERO
		ln[ax] = -signf(ld[ax])
		return [xf * (la + ld * maxf(t0, 0.0)), (xf.basis * ln).normalized()]
	return []

## An explosive round's burst: the real thing, or only the look of it.
func _he(at: Vector3, size: float, d: float) -> void:
	var was: bool = Effects.mute_blast
	var was_by: Array = Effects.burst_by(shooter, team)
	if harmless:
		Effects.mute_blast = true
	Effects.he_impact(get_tree().current_scene, at, size, 0.0 if harmless else d,
		shooter if is_instance_valid(shooter) else null, team)
	Effects.mute_blast = was
	Effects.burst_over(was_by)

## What a round does to box `id` besides the mark it leaves on it: a wall is worn away by
## it, and a door, a crate, a stall or a bench comes apart in the end.
##
## A rifle's did, and a vehicle's machine gun, which is no weaker, and an aircraft's cannon
## left their marks on whatever they hit and nothing else: a tank could stand and fire on
## a stack of crates all day, and had to drive over it.
func _chew(id: int, at: Vector3, dir: Vector3) -> void:
	if id < 0 or chip <= 0.0:
		return
	BuildingShell.chip(id, at + dir * 0.05, dir, dmg * chip)
	# and the street's clutter: a crate, a stall, a bench
	var hard: float = dmg * (0.5 + chip)
	if not Door.shot(id, at, dir, hard) and not TownSet.prop_shot(id, at, dir, hard) \
			and Scenery.current != null and is_instance_valid(Scenery.current):
		Scenery.current.furniture_shot(id, at, dir, hard)

## What it would do to somebody, though it is only the picture of one (`harmless`).
func _weight() -> float:
	return dmg if wound_power < 0.0 else maxf(dmg, wound_power)

## Into one of the dead, lying: wounded as a live man is (`Ragdoll.wound`),
## and if this is the round being ridden, the camera on through him. True if it
## is: the round is held for it.
func _rag_wound(rd: Ragdoll, k: String, at: Vector3, dir: Vector3, power: float) -> bool:
	if not is_instance_valid(rd) or dir.length() < 1e-6:
		return false
	var wp: float = power if wound_power < 0.0 else wound_power
	var near_w: float = 999.0 if _born == Vector3.INF else _born.distance_to(at)
	var path: Array = rd.wound(k, at, dir, wp * (2.5 if heavy else 1.0), ball_d > 0.0 or wp < 15.0, true, near_w, ball_d)
	var world: Node = get_tree().current_scene if is_inside_tree() else null
	if world == null or not ("cam" in world):
		return false
	var cam: ChaseCamera = world.get("cam") as ChaseCamera
	if cam == null or cam.weapon_cam != self:
		return false
	var v: WoundView = WoundView.show_path(world, path, at, dir.normalized(), rd.frames(),
		Organs.harm(Ragdoll.part_of(k), path), rd)
	if v == null:
		return false
	v.ride_on(cam, self)
	return true

## Held where it is, not flying and not drawn, while the camera rides its way
## through a man (`WoundView`); and let go again, on as it was.
func hold_still(on: bool) -> void:
	set_physics_process(not on)
	visible = not on

## The round being ridden has gone into a man: his insides, and its way
## through them, for the camera to hold on (`WoundView`).
func _xray(who: Node) -> void:
	var world: Node = get_tree().current_scene if is_inside_tree() else null
	if world == null or not ("cam" in world):
		return
	var cam: ChaseCamera = world.get("cam") as ChaseCamera
	if cam == null or cam.weapon_cam != self:
		return
	var fig: Pilot = who.get("body") as Pilot if "body" in who else (who as Pilot if who is Pilot else null)
	if fig == null or not is_instance_valid(fig) or fig.last_part == "":
		return
	# and the camera rides on through him with it, slowed right down
	var v: WoundView = WoundView.show_hit(world, fig, Organs.harm(fig.last_part, fig.last_path))
	if v != null:
		v.ride_on(cam, self)
