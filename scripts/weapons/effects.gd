class_name Effects
## Self-managing throwaway visuals: tracers, explosions, dust and trails.

static var _glow: GradientTexture2D
static var _puff: GradientTexture2D

## Soft round sprite. Without a texture every billboard is a hard-edged square,
## which is what made the flares look like flying paper.
const SMOKE := preload("res://scripts/weapons/smoke_column.gd")
const TANKER_LOAD := preload("res://scripts/vehicles/tanker_load.gd")

static func glow_texture() -> GradientTexture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.25, Color(1, 1, 1, 0.82))
		g.add_point(0.6, Color(1, 1, 1, 0.18))
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 96
		_glow.height = 96
	return _glow

## Fatter, flatter falloff for smoke puffs.
static func puff_texture() -> GradientTexture2D:
	if _puff == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.55, Color(1, 1, 1, 0.72))
		g.add_point(0.82, Color(1, 1, 1, 0.16))
		_puff = GradientTexture2D.new()
		_puff.gradient = g
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(1.0, 0.5)
		_puff.width = 96
		_puff.height = 96
	return _puff

## A soft line rather than a disc: solid across the middle of the narrow axis,
## fading to nothing at both edges, so a stretched quad reads as a filament.
static var _streak: GradientTexture2D = null

static func streak_texture() -> GradientTexture2D:
	if _streak == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.5, Color(1, 1, 1, 1))
		g.add_point(0.28, Color(1, 1, 1, 0.55))
		g.add_point(0.72, Color(1, 1, 1, 0.55))
		_streak = GradientTexture2D.new()
		_streak.gradient = g
		_streak.fill = GradientTexture2D.FILL_LINEAR
		_streak.fill_from = Vector2(0.0, 0.5)
		_streak.fill_to = Vector2(1.0, 0.5)
		_streak.width = 32
		_streak.height = 4
	return _streak

## Wingtip vortices. These were drawn with the rocket smoke builder: a square
## quad wearing a round puff texture, spun to a random angle and grown to two
## and a half times size — which is a ball, and a wingtip vortex is a line.
## This emits thin filaments laid along the flight path instead.
static func vortex_particles(colour: Color, length := 3.0, amount := 48) -> Puffs:
	var p := Puffs.new()
	p.look = &"thread"
	p.tint = colour
	p.size = length
	p.sizes = Vector2(0.85, 1.15)
	p.amount = amount
	p.lifetime = 1.1
	# a little way aft, so the streak has a direction to lie along and holds it
	p.spread = 1.5
	p.speed = Vector2(5.0, 9.0)
	p.damping = Vector2(0.0, 0.3)
	return p

## `he` is the burst scale of an explosive shell, 0 for solid shot.
## The weapon camera's hook. Every round it might ride -- a gun's, a rocket, a
## shoulder-launched missile -- is offered here with whoever fired it, and the
## world decides. Stores off a pylon, a hull or a launcher already went to it;
## nothing fired from a gun or from a man's shoulder ever did.
static var round_watch := Callable()

static func watch(shot: Node3D, shooter: Node) -> void:
	# the range sees every round first, so it can mark it with what it is
	# before the camera decides whether to ride it
	if round_log.is_valid() and is_instance_valid(shot):
		round_log.call(shot, shooter)
	if round_watch.is_valid() and is_instance_valid(shot):
		round_watch.call(shot, shooter)

## The firing range's ear on every round fired: see `FiringRange`.
static var round_log: Callable = Callable()

static func tracer(world: Node, pos: Vector3, vel: Vector3, owner: Node, dmg: float,
		team: int, he := 0.0) -> Tracer:
	var t := Tracer.new()
	t.vel = vel
	t.shooter = owner
	t.dmg = dmg
	t.team = team
	t.he = he
	# (what does not burst bites as a machine gun's does)
	t.chip = 0.8 if he <= 0.0 else 0.0
	world.add_child(t)
	t.global_position = pos
	# A cannon round draws the line it flew, while there are ribbons to spare:
	# the streak is where it is this frame, and this is where it has been.
	var rb := ribbon(Color(1.0, 0.72, 0.36, 0.5), 0.2, 0.12, 4.0, true, 1)
	if rb != null:
		t.add_child(rb)
		rb.call(&"clear")
	watch(t, owner)
	return t

## A machine-gun round from a vehicle: a coaxial, a roof gun.
##
## It was fired as `tracer`, which is the cannon shell -- the same thick yellow
## streak with a ribbon behind it and the same ball of dust where it landed --
## so a fighting vehicle's coaxial and its autocannon could not be told apart
## from the gunner's seat or from the receiving end. The same flight and the
## same hits, drawn as what it is: a thin red line, nothing left hanging in
## the air behind it, and a flick of dirt where it goes in.
static func mg_round(world: Node, pos: Vector3, vel: Vector3, owner: Node, dmg: float,
		team: int) -> Tracer:
	var t := Tracer.new()
	t.vel = vel
	t.shooter = owner
	t.dmg = dmg
	t.team = team
	t.light = true
	t.chip = 0.8              # a coaxial or a roof gun chews at walls as an LMG does
	world.add_child(t)
	t.global_position = pos
	watch(t, owner)
	return t

## A rifle round rather than a cannon shell. The same projectile -- travel time,
## drop, a streak you can see -- but drawn at the size of the thing, stopped by
## walls, and able to tell a head from a chest. `glow` is how much of it burns:
## not every round in a magazine is tracer.
## Where along a segment a round first meets the skin of an aircraft that has
## a hold, and which aircraft: [t from 0 to 1, aircraft], or [2.0, null].
##
## An aircraft with a hold is hollow. The hold is air, and so is the column
## behind it while the ramp is down -- the way in and out. Everything else
## inside the airframe's box is aircraft: the walls of the hold seen from
## inside, the fuselage, the wings and the tail seen from out. So a round
## fired in the hold leaves over the ramp or hits the aeroplane it is in, and
## one fired from outside reaches the men in the hold only through the back.
static func hull_hit(a: Vector3, b: Vector3) -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return [2.0, null]
	var best_t := 2.0
	var best: Node = null
	var mid: Vector3 = (a + b) * 0.5
	var half_len: float = a.distance_to(b) * 0.5
	for n in tree.get_nodes_in_group("holds"):
		var ac := n as Aircraft
		if ac == null or not is_instance_valid(ac) or not ac.alive:
			continue
		var bb: AABB = ac.bounds
		var reach: float = bb.size.length() * 0.5 + half_len
		if ac.global_position.distance_squared_to(mid) > reach * reach:
			continue
		var inv: Transform3D = ac.global_transform.affine_inverse()
		var la: Vector3 = inv * a
		var lb: Vector3 = inv * b
		# walk it a quarter of a metre at a time for the first point that is
		# aircraft: inside the airframe's box, or in the skin of the hold --
		# which on some airframes runs past the box the model makes -- and
		# not the air of the hold or of the open ramp behind it
		var span: float = la.distance_to(lb)
		var steps: int = maxi(int(ceil(span / 0.25)), 1)
		for k in steps + 1:
			var t: float = float(k) / float(steps)
			if t >= best_t:
				break
			var lp: Vector3 = la.lerp(lb, t)
			var wp: Vector3 = ac.global_transform * lp
			# Inside the fuselage, by its own cross-section there, not its box:
			# a transport's box is forty metres across with its wings, and a
			# round from the side "hit the hull" in the open air beside it,
			# metres short of the windows and whoever was behind them.
			if not ac.in_fuselage(lp) and not _in_hold_skin(ac, wp):
				continue
			if _hold_air(ac, wp):
				continue
			best_t = t
			best = ac
			break
	# and a starship, by the shape of its hull less the rooms in it
	if Starship.live != null and is_instance_valid(Starship.live) and Starship.live.alive:
		var st: float = Starship.live.skin_hit(a, b)
		if st < best_t:
			return [st, Starship.live]
	# whoever fired it: a man can put a round into the aircraft he is riding in
	return [best_t, best]

## Within the skin of the hold: its box, a little thicker than the air in it.
const HOLD_SKIN := 0.35
static func _in_hold_skin(ac: Aircraft, p: Vector3) -> bool:
	var hold: Node3D = ac.hold_node()
	if hold == null:
		return false
	var h: Vector3 = hold.get_meta("half", Vector3(2.0, 2.2, 6.0))
	var lp: Vector3 = hold.global_transform.affine_inverse() * p
	return absf(lp.x) <= h.x + HOLD_SKIN and lp.y >= -HOLD_SKIN and lp.y <= h.y + HOLD_SKIN \
		and absf(lp.z) <= h.z + HOLD_SKIN

## Is this point inside the hold of `ac`, or in the open column behind its
## ramp while the ramp is down?
static func _hold_air(ac: Aircraft, p: Vector3) -> bool:
	var hold: Node3D = ac.hold_node()
	if hold == null:
		return false
	var h: Vector3 = hold.get_meta("half", Vector3(2.0, 2.2, 6.0))
	var lp: Vector3 = hold.global_transform.affine_inverse() * p
	# the flight deck and the stair up to it first: the deck is raised, and a
	# man's head on it is over the top of the hold's box -- which made the
	# cockpit solid skin to a round fired in it, and the crew in their seats
	# out of reach of anyone behind them
	if _in_walk(hold, lp):
		return true
	if absf(lp.x) > h.x or lp.y < 0.0 or lp.y > h.y:
		return false
	if lp.z >= -h.z and lp.z <= h.z:
		return true
	return lp.z > h.z and bool(ac.get("ramp_open"))

## Within head height of any floor a man can walk on in `frame`.
static func _in_walk(frame: Node3D, lp: Vector3) -> bool:
	for zd in frame.get_meta("walk", []):
		var z: Dictionary = zd
		var lo: float = minf(float(z["y0"]), float(z["y1"]))
		var hi: float = maxf(float(z["y0"]), float(z["y1"])) + 2.3
		if lp.x >= float(z["x0"]) and lp.x <= float(z["x1"]) and lp.z >= float(z["z0"]) \
				and lp.z <= float(z["z1"]) and lp.y >= lo - 0.1 and lp.y <= hi:
			return true
	return false

static func emp_shell() -> Mesh:
	return MeshKit.once(&"emp", func() -> Mesh:
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 32
		sm.rings = 16
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(0.55, 0.75, 1.0, 0.85)
		mat.render_priority = Puffs.OVER
		sm.material = mat
		return sm)

## An EMP going off: a shell of blue-white light racing out across the town
## from overhead, the sky lit with it for a moment, the screen going to static
## and a crackle.
static func emp_flash(world: Node, at: Vector3) -> void:
	if world == null or not world.is_inside_tree():
		return
	var burst: Vector3 = at + Vector3(0, 120, 0)
	# the shell: an unshaded sphere, added light, swelling and thinning out
	var shell := MeshInstance3D.new()
	shell.mesh = emp_shell()
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(shell)
	shell.global_position = burst
	shell.scale = Vector3.ONE * 5.0
	var tw := shell.create_tween().set_parallel(true)
	tw.tween_property(shell, "scale", Vector3.ONE * 900.0, 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(shell, "transparency", 1.0, 1.6)
	tw.chain().tween_callback(shell.queue_free)
	# the sky lit with it
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 0.85, 1.0)
	light.light_energy = 16.0
	light.omni_range = 3000.0
	world.add_child(light)
	light.global_position = burst
	var tl := light.create_tween()
	tl.tween_property(light, "light_energy", 0.0, 1.2)
	tl.tween_callback(light.queue_free)
	# and the screen: a flash and then static, thinning out
	var layer := CanvasLayer.new()
	layer.layer = 90
	var flash := ColorRect.new()
	flash.color = Color(0.75, 0.88, 1.0, 0.75)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)
	var noise := _EmpStatic.new()
	noise.set_anchors_preset(Control.PRESET_FULL_RECT)
	noise.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(noise)
	world.add_child(layer)
	var tf := flash.create_tween()
	tf.tween_property(flash, "color:a", 0.0, 0.5)
	var tn := noise.create_tween()
	tn.tween_property(noise, "strength", 0.0, 2.2)
	tn.tween_callback(layer.queue_free)
	Sfx.play_at(world, "thump", at, 0.0, 0.45, 4000.0)
	Sfx.play_at(world, "ricochet", at, -6.0, 0.6, 4000.0)

## The static over the screen after an EMP: specks that thin out.
class _EmpStatic extends Control:
	var strength := 1.0
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var n: int = int(500.0 * strength)
		for i in n:
			var q := Vector2(randf() * size.x, randf() * size.y)
			draw_rect(Rect2(q, Vector2(randf_range(2.0, 6.0), 2.0)),
				Color(0.85, 0.92, 1.0, randf_range(0.2, 0.7) * strength))
		if strength > 0.3 and randf() < 0.5:
			var y: float = randf() * size.y
			draw_rect(Rect2(0.0, y, size.x, randf_range(1.0, 4.0)),
				Color(0.8, 0.9, 1.0, 0.35 * strength))

static func bullet(world: Node, pos: Vector3, vel: Vector3, owner: Node, dmg: float,
		team: int, glow := 1.0, life := 1.4, drag := 0.0011, pen := 0.0, kit := "") -> Tracer:
	var t := Tracer.new()
	# which weapon it is out of: how big it is drawn, and what it leaves
	t.kit = kit
	# what the kill feed is to put it down to, if not the gun (a sentry's)
	t.cause = KillFeed.cause
	t.pen = pen
	t.heavy = pen >= 1.0
	t.vel = vel
	t.shooter = owner
	t.dmg = dmg
	t.team = team
	t.drag = drag
	t.small = true
	t.glow = glow
	t.life = life
	world.add_child(t)
	t.global_position = pos
	watch(t, owner)
	return t

## Where a round went in: a chip of dust, a spark, and the sound of it.
## A round landing: a spray of grit and a little dust off the surface, the
## sound of it, and a hole left in what it hit. `dir` is the way the round was
## going, `normal` the face it hit (zero when nobody knows: the hole then faces
## back along the round), `on` whatever it hit that moves, to carry the hole.
## It was a glowing ball that swelled -- drawn the way a burst is, only small --
## so every round that landed read as a little explosive going off.
## How many pixels tall something `size` metres across at `pos` stands on
## the screen, through whatever eye is current -- a sight or a sensor pod
## zoomed in sees small things far off, the man on the street does not. What
## is only for looking at (chips, grit, sparks) is not made where it would
## come to a pixel or two.
static var _eye: Camera3D = null
static var _eye_frame := -1
static var _eye_k := 1.0
static func px(pos: Vector3, size: float) -> float:
	var f := Engine.get_process_frames()
	if f != _eye_frame:
		_eye_frame = f
		if not zoom_views.is_empty():
			zoom_views = zoom_views.filter(func(v: Variant) -> bool: return is_instance_valid(v))
		var tree := Engine.get_main_loop() as SceneTree
		_eye = tree.root.get_viewport().get_camera_3d() if tree != null else null
		if _eye != null:
			var h: float = float(tree.root.get_viewport().get_visible_rect().size.y)
			_eye_k = h * 0.5 / tan(deg_to_rad(maxf(_eye.fov, 0.5)) * 0.5)
	var best := 0.0
	if _eye != null:
		best = size / maxf(_eye.global_position.distance_to(pos), 0.01) * _eye_k
	else:
		best = 1e6
	# and the scopes and sensor pods, which draw their own views
	for vp in zoom_views:
		if not is_instance_valid(vp) or (vp as SubViewport).render_target_update_mode == SubViewport.UPDATE_DISABLED:
			continue
		var c: Camera3D = (vp as SubViewport).get_camera_3d()
		if c == null:
			continue
		var k: float = float((vp as SubViewport).size.y) * 0.5 / tan(deg_to_rad(maxf(c.fov, 0.05)) * 0.5)
		best = maxf(best, size / maxf(c.global_position.distance_to(pos), 0.01) * k)
	return best

## How strong a glass the strongest of the views up is through, against a plain
## one of seventy degrees: 1 for the bare eye, 10 through a sniper's sight.
static func magnified() -> float:
	var best := 0.0
	var tree := Engine.get_main_loop() as SceneTree
	var eye: Camera3D = tree.root.get_viewport().get_camera_3d() if tree != null else null
	if eye != null:
		best = 70.0 / maxf(eye.fov, 0.05)
	for vp in zoom_views:
		if is_instance_valid(vp) and (vp as SubViewport).render_target_update_mode != SubViewport.UPDATE_DISABLED:
			var c: Camera3D = (vp as SubViewport).get_camera_3d()
			if c != null:
				best = maxf(best, 70.0 / maxf(c.fov, 0.05))
	return best

## How far off `pos` looks in the closest of those views that is up, in metres
## at a plain view of seventy degrees; INF with none up.
static func zoomed_off(pos: Vector3) -> float:
	var best := INF
	for vp in zoom_views:
		if not is_instance_valid(vp) or (vp as SubViewport).render_target_update_mode == SubViewport.UPDATE_DISABLED:
			continue
		var c: Camera3D = (vp as SubViewport).get_camera_3d()
		# not for what is behind it, nor well off to the side of the picture
		if c == null:
			continue
		var l: Vector3 = c.global_transform.affine_inverse() * pos
		if l.z > 2.0 or Vector2(l.x, l.y).length() > -l.z * tan(deg_to_rad(minf(c.fov, 120.0) * 0.5)) * 1.6 + 2.0:
			continue
		best = minf(best, l.length() * maxf(c.fov / 70.0, 0.02))
	return best

## The views drawn through their own camera -- a scope, a sensor pod's
## screen -- that small things far off are seen in (`px`).
static var zoom_views: Array = []

## Whether something `size` across at `pos` is worth making to be seen.
static func seen(pos: Vector3, size: float) -> bool:
	return px(pos, size) >= 2.0

## Something drawn that is over and done with: out of the picture now, and freed
## in the clock's next step (`clear_up`) rather than at the end of this frame.
##
## To free anything that is drawn, the renderer first brings everything that has
## moved up to date, there and then. At the end of a frame that is every part of
## every man in the street, and it does the same again a moment later to draw
## them; in a step of the clock nothing has moved, and it is nothing. A flash, a
## chip of a wall or a spray of blood ends in nearly every frame of a fight, and
## each such frame was a millisecond longer for it. The timers that take drawn
## things away run with the clock for the same reason (`create_timer`'s third).
static var _over: Array = []
static func over(n: Node3D) -> void:
	n.visible = false
	n.set_process(false)
	_over.append(n)

static func clear_up() -> void:
	for n: Variant in _over:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_over.clear()

##
## `stuff`: the colour of what it hit, where that is nothing a wall or the ground
## is made of -- the boards and the books of a room's furniture.
static func bullet_impact(world: Node, pos: Vector3, hard: bool, dir := Vector3.ZERO,
		normal := Vector3.ZERO, on: Node3D = null, heft := 1.0, stuff := Color.TRANSPARENT) -> void:
	if world == null or not world.is_inside_tree():
		return
	TownSet.scar_at(pos)
	if not seen(pos, 0.6 * heft):
		return
	var n: Vector3 = normal
	if n == Vector3.ZERO:
		n = -dir if dir != Vector3.ZERO else Vector3.UP
	n = n.normalized()
	var g := Grit.new()
	g.normal = n
	g.dir = dir.normalized() if dir != Vector3.ZERO else -n
	g.hard = hard and stuff.a == 0.0
	g.heft = heft
	g.stuff = stuff
	world.add_child(g)
	g.global_position = pos + n * 0.01
	if dir != Vector3.ZERO or normal != Vector3.ZERO:
		bullet_hole(world, pos, n, hard, on, heft)
	if stuff.a > 0.0:
		Sfx.play_at(world, "impact_soft", pos, -8.0, randf_range(1.2, 1.5) / sqrt(heft), 60.0)
	elif randf() < 0.6:
		Sfx.play_at(world, "ricochet" if (hard and randf() < 0.3) else
			("impact_hard" if hard else "impact_soft"), pos,
			-9.0 + 4.0 * (heft - 1.0), randf_range(0.85, 1.25) / sqrt(heft), 90.0)

## The holes rounds have left, oldest first; never more than `HOLES`.
const HOLES := 300
static var _holes: Array = []
static var _hole_tex: ImageTexture = null
static var _dirt_tex: ImageTexture = null

## A hole in a surface at `pos`, facing out along `n`, `heft` times the size a
## 5.56 makes (`Firearm.heft`).
static func bullet_hole(world: Node, pos: Vector3, n: Vector3, hard: bool, on: Node3D = null,
		heft := 1.0) -> void:
	while _holes.size() >= HOLES:
		var old: Variant = _holes.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()
	var d := Decal.new()
	d.texture_albedo = _hole_texture(hard)
	var s: float = randf_range(0.045, 0.06) if hard else randf_range(0.07, 0.1)
	s *= heft
	d.size = Vector3(s, 0.24, s)
	d.upper_fade = 0.25
	d.lower_fade = 0.25
	d.normal_fade = 0.35
	d.distance_fade_enabled = true
	d.distance_fade_begin = 40.0
	d.distance_fade_length = 15.0
	d.add_to_group("bullet_hole")
	var parent: Node = on if is_instance_valid(on) else world
	parent.add_child(d)
	# a decal throws its picture down its own -Y: down onto the face
	var up: Vector3 = n.normalized()
	var side: Vector3 = up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	var b := Basis(side, up, side.cross(up)).rotated(up, randf() * TAU)
	d.global_transform = Transform3D(b, pos)
	_holes.append(d)

## A hole: a dark middle, a ragged grey ring round it. In earth it is a
## scuff of darker ground rather than a hole.
static func _hole_texture(hard: bool) -> ImageTexture:
	if hard and _hole_tex != null:
		return _hole_tex
	if not hard and _dirt_tex != null:
		return _dirt_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17 if hard else 23
	var jag: Array = []
	for k in 16:
		jag.append(rng.randf_range(0.85, 1.15))
	for y in sz:
		for x in sz:
			var u: float = (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var v: float = (float(y) + 0.5) / float(sz) * 2.0 - 1.0
			var r: float = sqrt(u * u + v * v)
			var a: float = atan2(v, u)
			var j: float = float(jag[int((a + PI) / TAU * 16.0) % 16])
			var rr: float = r / j
			var c: Color
			if hard:
				if rr < 0.32:
					c = Color(0.03, 0.03, 0.03, 1.0)
				elif rr < 0.62:
					var t: float = (rr - 0.32) / 0.30
					c = Color(0.28, 0.27, 0.25, lerpf(0.95, 0.0, t))
				else:
					c = Color(0, 0, 0, 0)
			else:
				c = Color(0.10, 0.08, 0.06, clampf(1.0 - rr * 1.3, 0.0, 0.85))
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	if hard:
		_hole_tex = tex
	else:
		_dirt_tex = tex
	return tex

## The chart has moved: the holes stay where they were drawn, so they go.
static func clear_holes() -> void:
	for h in _holes:
		if is_instance_valid(h):
			(h as Node).queue_free()
	_holes.clear()

## One cube a metre a side, scaled to whatever piece is wanted, and one
## material per colour. Every piece of a man used to be a mesh and a material
## of its own, built while he fell: twenty of each for a man caught by a shell,
## none of which the renderer could draw together.
static var _unit_box: ArrayMesh = null
static var _bit_mats := {}

## A lump of flesh a metre across, rounded and uneven, to be scaled.
static var _unit_lump: ArrayMesh = null
static func unit_lump() -> ArrayMesh:
	if _unit_lump == null:
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 7
		sm.rings = 4
		var arr: Array = sm.get_mesh_arrays()
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var bumps := {}
		for i in vs.size():
			var key: Vector3i = Vector3i((vs[i] * 1000.0).round())
			if not bumps.has(key):
				bumps[key] = rng.randf_range(0.8, 1.15)
			vs[i] *= float(bumps[key])
		arr[Mesh.ARRAY_VERTEX] = vs
		_unit_lump = ArrayMesh.new()
		_unit_lump.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _unit_lump

## A spent case a metre long and a metre across, along z, to be scaled to
## the calibre: the body, the rim a little proud of it at the base, and the
## mouth open and dark.
static var _unit_case: ArrayMesh = null
static func unit_case() -> ArrayMesh:
	if _unit_case == null:
		var st := MeshKit.begin()
		MeshKit.cone(st, 0.5, 0.47, 0.5, -0.5, Vector3.ZERO, 10)
		MeshKit.cone(st, 0.52, 0.52, 0.5, 0.44, Vector3.ZERO, 10)
		_unit_case = MeshKit.finish(st)
	return _unit_case

static func unit_box() -> ArrayMesh:
	if _unit_box == null:
		var st := MeshKit.begin()
		MeshKit.box(st, Vector3.ONE, Vector3.ZERO)
		_unit_box = MeshKit.finish(st)
	return _unit_box

static func bit_mat(col: Color) -> StandardMaterial3D:
	var k: int = col.to_rgba32()
	var m: Variant = _bit_mats.get(k)
	if m == null:
		m = MeshKit.mat(col, 0.7, 0.0)
		_bit_mats[k] = m
	return m

## The gore bits a burst may still throw. Bodies, heads and limbs always come
## off; the spray is the part that piles up, fourteen seconds a piece, and in a
## street fight it piled up faster than it went away.
const GORE_BUDGET := 120
static var _gore_live := 0

## One piece of something, thrown: a box that flies, bounces and stays.
static func chunk(world: Node, at: Vector3, vel: Vector3, size: Vector3, col: Color,
		life := 30.0, lump := false) -> Debris:
	if world == null or not world.is_inside_tree():
		return null
	var d := Debris.new()
	var bit := MeshKit.mi(unit_lump() if lump else unit_box(), "Bit")
	bit.material_override = bit_mat(col)
	bit.scale = size
	# a few centimetres of red is not going to throw a shadow anyone sees
	if size.x < 0.1:
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_child(bit)
	d.vel = vel
	d.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	d.rest_offset = maxf(size.y * 0.5, 0.04)
	d.bounce = 0.2
	d.life = life
	world.add_child(d)
	d.global_position = at
	return d

## A spent case thrown out of a weapon's ejection port: a little brass (or a
## shotgun's red hull) that tumbles away to the right, bounces and lies a few
## seconds. Thrown only near the camera and never more than `CASE_BUDGET` at
## once: an AI squad on full auto is a lot of brass. `frame` is the interior
## he is standing in (a hold, a cabin), if any: the case is thrown in its
## frame and lands on its floors. `floor_fn` is anything else he stands on the
## ground does not know about (a stair truck): world point -> floor y or NAN.
const CASE_BUDGET := 64
static var _cases_live := 0
static var _case_mats := {}

static func casing(world: Node, at: Vector3, vel: Vector3, basis: Basis, size: Vector3,
		col: Color, frame: Node3D = null, floor_fn := Callable(), mesh: Mesh = null) -> void:
	if world == null or not world.is_inside_tree() or _cases_live >= CASE_BUDGET:
		return
	var d := Case.new()
	# a mesh of its own (a shotgun's hull, brass head and coloured body), or
	# the plain case scaled to the calibre
	var bit := MeshKit.mi(mesh if mesh != null else unit_case(), "Case")
	if mesh == null:
		if not _case_mats.has(col):
			var m := bit_mat(col)
			m.metallic = 0.8
			m.roughness = 0.35
			_case_mats[col] = m
		bit.material_override = _case_mats[col]
		bit.scale = size
	else:
		var bb: AABB = mesh.get_aabb()
		size = bb.size
		bit.position = -bb.get_center()
	bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_child(bit)
	d.spin = Vector3(randf_range(-30, 30), randf_range(-14, 14), randf_range(-30, 30))
	d.rest = maxf(size.x, size.y) * 0.5
	d.life = randf_range(3.5, 5.0)
	d.floor_fn = floor_fn
	_cases_live += 1
	d.tree_exited.connect(func() -> void: _cases_live -= 1)
	if is_instance_valid(frame) and frame.has_meta("walk"):
		# in the interior's own frame, so it stays in the hold whatever the
		# aircraft does, and lands on its floor rather than the ground below
		var inv := frame.global_transform.affine_inverse()
		d.frame = frame
		d.vel = inv.basis * vel
		frame.add_child(d)
		d.transform = Transform3D(inv.basis * basis.orthonormalized(), inv * at)
		d.floor_low = d.position.y - 2.0
		d.orthonormal()
	else:
		d.vel = vel
		world.add_child(d)
		d.global_transform = Transform3D(basis.orthonormalized(), at)

## The nearest point over any of an interior's floors to `lp` (same height),
## in its frame; `lp` itself where there are none.
static func onto_frame_floor(frame: Node3D, lp: Vector3) -> Vector3:
	var best := lp
	var bd := INF
	for zd in frame.get_meta("walk", []):
		var z: Dictionary = zd
		var q := Vector3(clampf(lp.x, float(z["x0"]) + 0.02, float(z["x1"]) - 0.02), lp.y,
			clampf(lp.z, float(z["z0"]) + 0.02, float(z["z1"]) - 0.02))
		var d: float = q.distance_squared_to(lp)
		if d < bd:
			bd = d
			best = q
	return best

## The floor of an interior (`frame` meta "walk": boxes in x and z, height
## running y0 at z0 to y1 at z1) under a point in its frame, at or below `y`:
## -INF where there is none.
static func frame_floor(frame: Node3D, lp: Vector3, y: float) -> float:
	var best := -INF
	for zd in frame.get_meta("walk", []):
		var z: Dictionary = zd
		if lp.x < float(z["x0"]) or lp.x > float(z["x1"]) or lp.z < float(z["z0"]) or lp.z > float(z["z1"]):
			continue
		var span: float = maxf(float(z["z1"]) - float(z["z0"]), 0.001)
		var f: float = lerpf(float(z["y0"]), float(z["y1"]), (lp.z - float(z["z0"])) / span)
		if f <= y + 0.02:
			best = maxf(best, f)
	# and the tops of whatever stands on the floor (crates, consoles)
	for sd in frame.get_meta("solid", []):
		var c: Vector3 = sd[0]
		var sz: Vector3 = sd[1]
		if absf(lp.x - c.x) < sz.x * 0.5 and absf(lp.z - c.z) < sz.z * 0.5:
			var top: float = c.y + sz.y * 0.5
			if top <= y + 0.02:
				best = maxf(best, top)
	return best

static var _pools := 0
const POOL_BUDGET := 48

## What is left on the road. It spreads for a couple of seconds and stays.
static func blood_pool(world: Node, at: Vector3, size := 1.0) -> void:
	if world == null or not world.is_inside_tree() or _pools >= POOL_BUDGET:
		return
	var p := Pool.new()
	p.size = size
	world.add_child(p)
	# (on the floor he is lying on. It was on the ground, four storeys under him)
	p.global_position = Vector3(at.x, maxf(Sim.height_under(at.x, at.y, at.z), Obstacles.floor_under(at.x, at.z, at.y)) + 0.03,
		at.z)

static var pool_mesh: CylinderMesh = null

class Pool extends MeshInstance3D:
	var size := 1.0
	var age := 0.0
	const LIFE := 50.0
	const SPREAD := 2.5

	func _ready() -> void:
		Effects._pools += 1
		add_to_group("pools")
		# One disc for all of them: they were a mesh and a material each,
		# identical down to the colour.
		if Effects.pool_mesh == null:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.5
			cm.bottom_radius = 0.5
			cm.height = 0.01
			cm.radial_segments = 9
			cm.rings = 1
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.30, 0.02, 0.02, 0.92)
			m.roughness = 0.25
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cm.material = m
			Effects.pool_mesh = cm
		mesh = Effects.pool_mesh
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rotation.y = randf() * TAU
		scale = Vector3(0.05, 1.0, 0.05)
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		# Spreads for a couple of seconds and then only waits: the wait is a
		# timer, not fifty seconds of frames doing nothing.
		get_tree().create_timer(LIFE, false, true).timeout.connect(queue_free)

	func _exit_tree() -> void:
		Effects._pools -= 1

	func _process(delta: float) -> void:
		age += delta
		var k: float = clampf(age / SPREAD, 0.0, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k)
		scale = Vector3(size * (0.2 + 1.3 * k), 1.0, size * (0.2 + 1.0 * k))
		if age >= SPREAD:
			set_process(false)

## A spray of it: where a round came out, or where a limb was.
static func gore_burst(world: Node, at: Vector3, dir: Vector3, bits := 5, speed := 4.0) -> void:
	if world == null or not world.is_inside_tree():
		return
	for i in mini(bits, GORE_BUDGET - _gore_live):
		var v: Vector3 = dir * randf_range(0.4, 1.0) * speed + Vector3(randf_range(-1.5, 1.5),
			randf_range(0.5, 3.0), randf_range(-1.5, 1.5))
		var s: float = randf_range(0.015, 0.045)
		var bit := chunk(world, at, v, Vector3(s * randf_range(0.8, 1.3), s * randf_range(0.6, 1.0),
			s * randf_range(0.8, 1.4)), Color(0.42, 0.03, 0.03), 14.0, true)
		if bit != null:
			_gore_live += 1
			# counted down when it goes, whichever way it goes
			bit.tree_exited.connect(func() -> void: Effects._gore_live -= 1)
	spray(world, at, dir, 10 + bits * 2, 1.2)

## Nothing left to fall down: what a shell, a grenade or a tank track leaves. Without
## `parts` only the blood of it: what is left of him himself flies (`Ragdoll._in_pieces`).
static func gib(world: Node, at: Vector3, vel: Vector3, suit: Color, parts_too := true) -> void:
	if world == null or not world.is_inside_tree():
		return
	var mid := at + Vector3(0, 1.0, 0)
	var meat := Color(0.42, 0.03, 0.03)
	var parts := [[Vector3(0.17, 0.12, 0.15), meat], [Vector3(0.13, 0.10, 0.12), meat], [Vector3(0.10, 0.08, 0.10), meat]]
	if parts_too:
		parts.append_array([[Vector3(0.26, 0.28, 0.27), suit.darkened(0.3)], [Vector3(0.12, 0.50, 0.12), suit],
			[Vector3(0.12, 0.50, 0.12), suit], [Vector3(0.16, 0.42, 0.16), suit], [Vector3(0.16, 0.42, 0.16), suit],
			[Vector3(0.36, 0.30, 0.22), meat], [Vector3(0.14, 0.09, 0.28), Color(0.12, 0.12, 0.13)]])
	for p in parts:
		var v: Vector3 = vel * 0.5 + Vector3(randf_range(-5, 5), randf_range(2.5, 8.0), randf_range(-5, 5))
		chunk(world, mid + Vector3(randf_range(-0.3, 0.3), randf_range(-0.5, 0.5), randf_range(-0.3, 0.3)),
			v, p[0], p[1], 40.0, p[1] == meat)
	gore_burst(world, mid, Vector3.UP, 10, 6.0)
	for k in 3:
		blood_pool(world, at + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)),
			randf_range(0.6, 1.4))
	Sfx.play_at(world, "hit_body", mid, 2.0, 0.6, 120.0)

## A round going into a man.
## A round into a man: a spray of blood thrown on along its line (`dir`) and
## a little back out of the hole, and a mist that hangs a moment. It used to
## be a red fireball the size of a football -- drawn from inside too, so a
## bullet camera riding through tinted the whole screen -- and cubes of meat.
static func blood(world: Node, pos: Vector3, dir := Vector3.ZERO) -> void:
	if world == null or not world.is_inside_tree():
		return
	spray(world, pos, dir, 22, 1.0)
	Sfx.play_at(world, "hit_body", pos, -7.0, randf_range(0.9, 1.15), 60.0)
	if randf() < 0.5:
		gore_burst(world, pos, dir, 2, 2.0)

## Droplets: `n` of them, `k` how hard. One node and one draw for the lot.
const SPRAY_MAX := 24
static var _sprays_live := 0
static func spray(world: Node, at: Vector3, dir: Vector3, n: int, k: float) -> void:
	if _sprays_live >= SPRAY_MAX:
		return
	var sp := Spray.new()
	sp.setup(dir, n, k)
	world.add_child(sp)
	sp.global_position = at

class Spray extends Node3D:
	static var _drop_mesh: SphereMesh = null
	static var _drop_mat: StandardMaterial3D = null
	static var _mist_mat: StandardMaterial3D = null
	var _mm: MultiMesh
	var _p: PackedVector3Array = PackedVector3Array()
	var _v: PackedVector3Array = PackedVector3Array()
	var _s: PackedFloat32Array = PackedFloat32Array()
	var _t := 0.0
	var _life := 0.8
	var _mist: MeshInstance3D
	var _mist_col := Color(0.45, 0.03, 0.03, 0.35)

	func setup(dir: Vector3, n: int, k: float) -> void:
		var d: Vector3 = dir.normalized() if dir.length() > 1e-3 else Vector3.UP
		for i in n:
			# most on through with the round, a few back out of the hole
			var back: bool = randf() < 0.25
			var c: Vector3 = (d * (-1.0 if back else 1.0) + Vector3(randf_range(-1, 1), randf_range(-0.6, 1),
				randf_range(-1, 1)) * (0.55 if not back else 0.8)).normalized()
			_p.append(Vector3.ZERO)
			_v.append(c * randf_range(1.2, 4.5) * k)
			_s.append(randf_range(0.0025, 0.008))

	func _ready() -> void:
		top_level = true
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		Effects._sprays_live += 1
		if _drop_mesh == null:
			var sm := SphereMesh.new()
			sm.radius = 0.5
			sm.height = 1.0
			sm.radial_segments = 10
			sm.rings = 5
			_drop_mesh = sm
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.36, 0.015, 0.02)
			m.roughness = 0.18
			m.metallic_specular = 0.7
			_drop_mat = m
			var mm := StandardMaterial3D.new()
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			# from outside only: a camera inside it sees nothing of it
			mm.cull_mode = BaseMaterial3D.CULL_BACK
			mm.albedo_color = _mist_col
			mm.render_priority = Puffs.OVER
			_mist_mat = mm
		_mm = MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_3D
		_mm.mesh = _drop_mesh
		_mm.instance_count = _p.size()
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _mm
		mi.material_override = _drop_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_mist = MeshInstance3D.new()
		_mist.mesh = _drop_mesh
		_mist.material_override = _mist_mat.duplicate()
		_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mist)
		_place()

	func _exit_tree() -> void:
		Effects._sprays_live -= 1

	func _process(delta: float) -> void:
		_t += delta
		if _t >= _life:
			Effects.over(self)
			return
		var drag: float = 1.0 - minf(delta * 2.5, 0.9)
		for i in _p.size():
			_v[i] = _v[i] * drag + Vector3(0, -9.8 * delta, 0)
			_p[i] += _v[i] * delta
		_place()

	func _place() -> void:
		var u: float = _t / _life
		for i in _p.size():
			var v: Vector3 = _v[i]
			var sp: float = v.length()
			# drawn out along the way it is going, as a drop in flight is seen
			var y: Vector3 = v / sp if sp > 1e-3 else Vector3.UP
			var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
			var z: Vector3 = x.cross(y)
			var r: float = _s[i] * (1.0 - u * 0.5)
			_mm.set_instance_transform(i, Transform3D(Basis(x * r, y * r * (1.0 + minf(sp * 0.6, 3.0)), z * r), _p[i]))
		var mr: float = 0.05 + 0.16 * sqrt(u)
		_mist.scale = Vector3.ONE * mr * 2.0
		(_mist.material_override as StandardMaterial3D).albedo_color.a = _mist_col.a * (1.0 - u) * (1.0 - u)

## A nuclear detonation: white flash, a fireball that expands and rises, and a
## column with a cap on it. Scaled off the lethal radius so a bigger weapon
## genuinely looks bigger.
static func nuke(world: Node, pos: Vector3, lethal: float) -> void:
	# The hole it leaves -- whichever way it came: a killstreak, a missile's
	# warhead, an ICBM's. Each called this and none dug anything.
	Craters.nuke(pos, lethal)
	if world == null or not is_instance_valid(world):
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.96, 0.86)
	flash.light_energy = 240.0
	flash.omni_range = lethal * 3.0
	flash.position = pos + Vector3(0, lethal * 0.10, 0)
	world.add_child(flash)
	# and the screen goes white for anybody who can see it
	if world.has_method("nuke_flash"):
		world.call("nuke_flash", pos, lethal)
	var fb := NukeBall.new()
	fb.lethal = lethal
	fb.flash = flash
	# so the cap can have a lit top and a dark underside
	if "_sun" in world:
		fb.sun_node = world.get("_sun")
	fb.position = pos
	world.add_child(fb)
	# the ground wave: a ring of dust at the burst, and the wave itself
	# running out past everything it knocks down (`Shockwave`)
	for i in 10:
		var a := TAU * float(i) / 10.0
		dust(world, pos + Vector3(cos(a), 0.0, sin(a)) * lethal * 0.35, lethal * 0.12)
	var sw := Shockwave.new()
	sw.reach = lethal * 1.8
	sw.speed = Scenery.SHOCK_SPEED
	world.add_child(sw)
	sw.global_position = pos
	# No smoke particles. The column used to be fed by a hundred and twenty
	# billboards climbing out of the fireball, which is what a mushroom cloud
	# was made of before it became a volume -- and against a raymarched column
	# they are just a swarm of dark quads crawling up through it, each one
	# turning to face the camera. The volume is the smoke now.

## Value noise for the fire and smoke shaders, shared by both.
const NOISE_GLSL := """
float h31(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x),
			mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x),
			mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
"""

## A round entering the sea: a column of spray rather than a fireball.
static func splash(world: Node, pos: Vector3, size: float) -> void:
	if world == null or not is_instance_valid(world):
		return
	var col := Color(0.86, 0.92, 0.96)
	var p := trail_particles(col, maxf(size * 0.5, 1.5), 46)
	p.look = &"spray"
	p.lifetime = 2.2
	p.one_shot = true
	p.emitting = true
	p.position = pos
	p.direction = Vector3.UP
	p.spread = 26.0
	p.speed = Vector2(size * 1.8, size * 4.2)
	_one_shot(world, p)
	# and a ring of spray running outward from the entry point
	for i in 8:
		var a := TAU * float(i) / 8.0
		dust(world, pos + Vector3(cos(a), 0.0, sin(a)) * size * 0.7, size * 0.45)

## Men on foot are not in "hittable", so nothing that works by blast ever
## touched them: a 105 mm shell landing in a squad was a light show. Every burst
## comes through one of two functions, so this is asked from both. `credit` is
## who called the fire in, `spare_team` the side it is not meant for, and
## `mute_blast` is for a caller that has already done its own sums.
## (Nobody, once whoever it was has gone: a match leaves its man's name here
## when it is over, and the next blast handed him on to whatever it lit.)
static var credit: Node = null:
	get:
		return credit if is_instance_valid(credit) else null
static var spare_team := -1
## Whose own it is that is going off, where somebody has put his name to it (`burst_by`): the rest of his side may be
## spared it, he is not. (Not `credit`: in a mission that is the player for whatever is nobody's.)
static var own: Node = null:
	get:
		return own if is_instance_valid(own) else null
## In a fight on foot what goes off does nothing to the men of whoever set it off; with armour
## about a shell is a shell, whoever's it is. The match says which (`Killstreaks.support`).
static var takes_sides := false
static var mute_blast := false
## A weapon that has its own sums for the player on foot, or a set piece he is
## only to watch: the blast itself leaves him alone.
static var spare_player := false

## For as long as something of `who`'s, or of nobody's, is going off: he answers for whoever it
## kills, and where it matters his side (`side`) is spared -- `always`, for what one man carries. What
## this gives back is handed to `burst_over` when it has.
static func burst_by(who: Variant, side: int, always := false) -> Array:
	var was := [credit, spare_team, own]
	credit = who if is_instance_valid(who) else null
	own = credit
	if takes_sides or always:
		spare_team = side
	return was

static func burst_over(was: Array) -> void:
	credit = was[0] if is_instance_valid(was[0]) else null
	spare_team = was[1]
	own = was[2] if is_instance_valid(was[2]) else null

## Everyone on foot: the men, and the player, who is on the radar's list and
## not on theirs. A blast that asked only for "infantry" -- a tanker going up,
## a tank, an aeroplane coming down -- went off round him and did nothing.
static func on_foot(tree: SceneTree) -> Array:
	var who: Array = tree.get_nodes_in_group("infantry")
	who.append_array(tree.get_nodes_in_group("sentries"))
	for n in tree.get_nodes_in_group("walkers"):
		if is_instance_valid(n) and n.is_in_group("hittable") and not who.has(n):
			who.append(n)
	return who

## How big the ball of a burst is drawn against how big it is.
static var boom_k := 1.0

static func _blast_infantry(world: Node, pos: Vector3, r: float) -> void:
	if world == null or not world.is_inside_tree():
		return
	# The dead are thrown as well as the living: first, so that whoever is about to be
	# killed by it finds what threw him. Every machine has its own of them, and throws
	# them whoever's blast it is.
	Ragdoll.blast(pos, r * 1.7)
	if mute_blast:
		return
	# a blast nobody has named is a blast
	var was_cause: String = KillFeed.cause
	if was_cause == "":
		KillFeed.cause = "explosion"
	for n in on_foot(world.get_tree()):
		if not is_instance_valid(n) or not n.has_method("take_hit") or (spare_player and n.is_in_group("walkers")):
			continue
		var d: float = ((n as Node3D).global_position + Vector3(0, 0.9, 0)).distance_to(pos)
		# knocked about further out than it hurts, and whichever side it was
		# meant for: a blast spared to a side still shoves its men
		if d < r * 1.7 and n.has_method("blast_push"):
			n.blast_push(pos, 1.0 - d / (r * 1.7))
		if n == own:
			# his own does not know him from anybody else. (He may stand behind what is left of a wall while
			# it goes: a door is not blown in from across the street.)
			var chest: Vector3 = (n as Node3D).global_position + Vector3(0, 1.0, 0)
			if d < r and Obstacles.segment(pos.move_toward(chest, 0.5), chest) < 1.0:
				continue
		elif spare_team >= 0 and (("team" in n and n.team == spare_team) \
				or (n.is_in_group("walkers") and int(n.get("side")) == spare_team)):
			continue
		if d < r:
			# scorched and torn on the side toward it (`Wounds`)
			var fig_b: Variant = n.get("body")
			if is_instance_valid(fig_b) and fig_b is Pilot:
				Wounds.blast(fig_b as Pilot, pos, 1.0 - d / r)
			n.take_hit(280.0 * pow(1.0 - d / r, 1.2), credit)
	KillFeed.cause = was_cause

## `flatten` false: the blast hurts and is seen, but leaves buildings to
## whoever set it off -- a mortar bomb wears them down (`Scenery.batter`)
## rather than levelling whatever its middle is near.
## `breach` at or over nought: a shell, which holes the buildings it bursts
## against that far round (walls, roof) rather than levelling them -- only a
## building with no walls of its own to lose comes down, and only close to.
## `dig` false leaves the ground to the caller: a vehicle going up digs by
## what it was (`Craters.wreck`), not by how big its fireball is.
static func explosion(world: Node, pos: Vector3, radius: float, smoke := true,
		flatten := true, breach := -1.0, dig := true) -> void:
	var shell: bool = breach >= 0.0
	# petrol, first: a tanker parked in it is a tanker, not a box to flatten
	TANKER_LOAD.blast(world, pos, radius)
	TownSet.scar_at(pos)
	Glass.blast(pos, radius * 3.0)
	TownSet.rig_blast(pos, maxf((breach if shell else radius) * 0.8, 2.0))
	TownSet.facade_blast(pos, breach if shell else radius * 0.75, radius * 0.9 if shell else -1.0)
	# and what is already down: the heaps, and the slabs lying in the street
	# (a burst that levels things sees to those itself, `Scenery.damage_area`)
	Scenery.heaps_blast(pos, radius * (0.6 if shell else 0.75))
	if not flatten or radius <= 5.0:
		FallenRubble.blast_all(pos, radius * 0.75, true)
		TownSet.props_blast(pos, radius * 0.6, 25.0 * radius * radius)
	CarLids.blast(pos, radius)
	CarWreck.blast(pos, radius * 1.6)
	Crags.blast_all(pos, radius * 1.6)
	CarPanels.blast(pos, radius)
	CarParts.blast(pos, radius)
	_blast_infantry(world, pos, maxf(radius * 0.8, 5.0))
	# a tower a bomb levels falls as one; what is lower goes to its heap, below.
	# Before the ground is dug: with its footing gone it was a heap already.
	if flatten and not shell and radius > 5.0:
		TownSet.fell_towers(pos, radius * 1.6, radius >= TownSet.BOMB_R)
	# and the ground it went off on, and whatever stood on that
	if dig:
		Craters.blast(pos, radius)
	wake_near(pos, radius * 2.0 + 2.0)
	# anything standing inside the blast comes down
	if flatten and Scenery.current != null and is_instance_valid(Scenery.current) and radius > 5.0:
		var flattened := Scenery.current.damage_area(pos, breach * 2.0, true, true) if shell \
			else Scenery.current.damage_area(pos, radius * 1.6, false, true)
		if flattened > 0:
			for i in mini(flattened, 3):
				dust(world, pos + Vector3(randf_range(-radius, radius), 1.0,
					randf_range(-radius, radius)), radius * 0.5)
	Sfx.play_at(world, "boom", pos, clampf(-14.0 + radius * 0.6, -14.0, 4.0),
		clampf(1.5 - radius * 0.03, 0.55, 1.5), 4500.0)
	var e := Boom.new()
	e.radius = radius * boom_k
	e.smoke = smoke
	world.add_child(e)
	e.global_position = pos
	# where the last fireball was actually drawn, so the harness can check that
	# it was somewhere a player could see it
	Sim.last_burst = pos
	Sim.last_burst_r = radius

## A high explosive shell going off where it lands.
##
## Every cannon round in the game hit with a puff of dust, which is right for a
## solid shot and wrong for the one gun the A-10 was built around: a GAU-8 fires
## 30 mm high explosive incendiary, and a burst of it walking across a target
## is a string of small detonations. The flash, a fireball, and the dirty smoke
## that hangs afterwards -- built from the same cheap pieces a bomb burst uses,
## because a hundred rounds a second of these have to stay affordable.
## `dmg` and `shooter`, when given, are the shell's own: a burst also catches
## anything with a hull that it lands beside. Without that a cannon shell did
## nothing at all to a vehicle unless it struck it squarely -- a GAU-8 burst
## walked across a column a metre short of every tank left them all untouched.
static func he_impact(world: Node, pos: Vector3, scale := 1.0, dmg := 0.0,
		shooter: Node = null, team := -1) -> void:
	if world == null or not is_instance_valid(world):
		return
	if not mute_blast:
		TANKER_LOAD.blast(world, pos, 1.3 * scale)
	Glass.blast(pos, 6.0 * scale)
	TownSet.rig_blast(pos, 1.2 * scale)
	TownSet.facade_blast(pos, 1.1 * scale)
	Scenery.heaps_blast(pos, 1.3 * scale)
	TownSet.props_blast(pos, 1.3 * scale, 130.0 * scale * scale)
	CarLids.blast(pos, 1.5 * scale)
	CarPanels.blast(pos, 1.0 * scale)
	CarParts.blast(pos, 1.0 * scale)
	# (with `dmg`, the player is in the list below)
	var was_sp: bool = spare_player
	spare_player = was_sp or dmg > 0.0
	_blast_infantry(world, pos, 3.2 * scale)
	spare_player = was_sp
	if dmg > 0.0 and world.is_inside_tree():
		var rv: float = 2.4 * scale
		for n in world.get_tree().get_nodes_in_group("hittable"):
			# (what he fired it from is left alone; he himself, on his feet, is not)
			if not is_instance_valid(n) or (n == shooter and not n is Walker) or not (n is Node3D) \
					or n.is_in_group("infantry") or not n.has_method("take_hit"):
				continue
			if team >= 0 and ("team" in n) and int(n.team) == team:
				continue
			if n.has_method("is_alive") and not n.is_alive():
				continue
			var d: float = (n as Node3D).global_position.distance_to(pos)
			if n.has_method("surface_gap"):
				d = maxf(float(n.call("surface_gap", pos)), 0.0)
			elif n.has_method("hit_radius"):
				d = maxf(d - float(n.call("hit_radius")), 0.0)
			if d < rv:
				n.take_hit(dmg * 0.55 * (1.0 - d / rv), shooter if is_instance_valid(shooter) else null)
	var f := Flash.new()
	f.size = 0.85 * scale
	f.dir = Vector3.UP
	world.add_child(f)
	f.global_position = pos
	var e := Boom.new()
	e.radius = 1.35 * scale
	e.tint = Color(1.0, 0.70, 0.30)
	e.life_max = 0.30
	world.add_child(e)
	e.global_position = pos
	# what is left standing in the air after it
	var sm := Boom.new()
	sm.radius = 2.1 * scale
	sm.tint = Color(0.20, 0.19, 0.18)
	sm.lit = false
	sm.life_max = 1.05
	world.add_child(sm)
	sm.global_position = pos + Vector3(0.0, 0.55 * scale, 0.0)

## Is the eye close enough to be inside a ball of `r` about there?
static func swallows(at: Vector3, r: float) -> bool:
	var tree: SceneTree = Engine.get_main_loop()
	var eye: Camera3D = tree.root.get_camera_3d() if tree != null else null
	return eye != null and eye.global_position.distance_to(at) < r

static func dust(world: Node, pos: Vector3, scale := 3.0) -> void:
	if not seen(pos, scale):
		return
	var e := Boom.new()
	e.radius = scale
	e.tint = Color(0.75, 0.68, 0.55)
	e.smoke = false
	e.life_max = 0.5
	world.add_child(e)
	e.global_position = pos

## How many smoke plumes are allowed to exist at once. Nothing was leaking —
## every piece of wreckage does expire — but a warhead that flattens a town
## spawns one plume per piece, all in the same instant. Measured after a single
## launcher round: 254 live emitters and 182 ms a frame on foot afterwards.
## Past this many, a new piece burns without a plume of its own; the fires you
## can already see are doing the work.
const SMOKE_BUDGET := 40
static var _smoking := 0

## A ribbon laid along wherever a thing has been: the engine's `Trail3D`,
## which arrived in 4.8.
##
## Puffs of smoke are the right picture of a fire and the wrong one of a
## rocket. Forty-eight of them over two seconds behind a round doing eight
## hundred metres a second are thirty metres apart -- a dotted line -- where
## what a motor actually leaves is one unbroken thread, curved the way the
## round turned. A ribbon is that thread, and the puffs go on doing the first
## few metres behind the nozzle where there is something to billow.
##
## Not free, and measured rather than assumed: about twenty microseconds of
## the frame for each one alive, whatever its length, because the strip is
## rebuilt as it moves. So they are counted, like the plumes above, in two
## pools -- one for what flies for seconds and is worth watching, a smaller
## one for cannon rounds, of which there can be a great many -- and past the
## count a round simply flies without one. Sections are kept long: at the
## default a fifth of a metre a missile's trail is ten thousand of them.
##
## One colour and one width along its length. The node takes a gradient and
## a width curve as well, but at beta 3 neither is documented and neither did
## what its name says when it was tried, so nothing here leans on them.
const RIBBON_BUDGET := [56, 16]
static var ribbons := [0, 0]

static func ribbon(colour: Color, width: float, life: float, section := 6.0,
		additive := false, pool := 0) -> GeometryInstance3D:
	if int(ribbons[pool]) >= int(RIBBON_BUDGET[pool]) or not ClassDB.class_exists(&"Trail3D"):
		return null
	var r := ClassDB.instantiate(&"Trail3D") as GeometryInstance3D
	if r == null:
		return null
	r.set(&"limit_mode", 0)                     # by time
	r.set(&"lifetime", life)
	r.set(&"width", width)
	r.set(&"min_section_length", section)
	r.set(&"mesh_alignment", 1)                 # facing the camera
	r.set(&"material_mode", 1 if additive else 0)
	r.set(&"color", colour)
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbons[pool] = int(ribbons[pool]) + 1
	r.tree_exited.connect(func() -> void:
		ribbons[pool] = maxi(int(ribbons[pool]) - 1, 0), CONNECT_ONE_SHOT)
	return r

## What a round was trailing stays in the air where it was when the round
## ends: put into the world as it is, no longer drawn out, and taken away
## once the last of it has had `life` seconds to fade. As children of the
## round they went with it, and a missile's smoke vanished down its whole
## length the moment the warhead went off.
static func leave_smoke(n: Node, life: float) -> void:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree():
		return
	var world: Node = n.get_tree().current_scene
	if world == null or n.get_parent() == world:
		return
	n.reparent(world, true)
	n.set(&"emitting", false)
	world.get_tree().create_timer(life + 0.5, false, true).timeout.connect(n.queue_free)

static func smoke_slot() -> bool:
	if _smoking >= SMOKE_BUDGET:
		return false
	_smoking += 1
	return true

static func release_smoke_slot() -> void:
	_smoking = maxi(_smoking - 1, 0)

## Put a one-shot emitter into the world and take it out again when it is spent.
## Nothing did the second half: every splash and every column of smoke stayed in
## the tree for the rest of the session with its process material live. Measured
## after one launcher round, 250 of them were parented straight to the world and
## walking around afterwards cost 182 ms a frame.
static func _one_shot(world: Node, p: Puffs, extra := 2.0) -> void:
	world.add_child(p)
	var tree := world.get_tree()
	if tree == null:
		return
	var t := tree.create_timer(p.lifetime + extra, false, true)
	# Bound to the emitter itself, not a lambda holding it: a match sweep frees
	# it first as often as not, and a freed capture is an engine error each
	# time; a connection to a freed object is simply dropped.
	t.timeout.connect(p.queue_free)

# ----------------------------------------------------------------- re-entry
## How hot the air is being made by something going `speed` through it at
## `alt`, from 0 to 1: the stagnation heating, half rho v cubed, on a log
## scale. A capsule coming in from orbit is barely warm at a hundred
## kilometres, white at sixty-five and out by thirty; a warhead, which keeps
## its speed, is white from fifty to the ground. A rocket climbing out is not
## going fast enough low enough to light up at all, which is right.
static func reentry_heat(alt: float, speed: float) -> float:
	if alt > 125000.0 or speed < 900.0:
		return 0.0
	var rho: float = 1.225 * exp(-maxf(alt, 0.0) / 8500.0)
	var q: float = 0.5 * rho * speed * speed * speed
	if q <= 1.0:
		return 0.0
	return smoothstep(6.8, 8.6, log(q) / log(10.0))

## The glow round something coming in hot, for `reentry_heat`: a sheath of
## plasma bunched on the face meeting the air, a trail of it streaming off
## behind, and the light it throws. Hung on whatever is coming in and told
## each frame how fast, which way and how hot; it points itself.
##
## Given `hull` (the nodes it is built of), the sheath is the shape of the
## thing itself: each of its meshes drawn again a little outside itself, the
## faces meeting the air pushed out into a bow wave and brightest, the faces
## away from it drawn back along the flight into a wake -- a warhead's cone,
## a ship's flank, a rocket's fins each with their own glow, not one ball.
static func plasma(on: Node3D, size: float, hull: Array = []) -> Plasma:
	var p := Plasma.new()
	p.size = size
	p.hull = hull
	on.add_child(p)
	return p

class Plasma extends Node3D:
	const SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float heat = 0.0;
uniform float plume = 0.0;
varying float along;
varying vec3 lpos;
void vertex() {
	along = VERTEX.z;
	lpos = VERTEX;
}
vec3 ramp(float h) {
	vec3 c = mix(vec3(0.5, 0.05, 0.01), vec3(1.0, 0.36, 0.05), smoothstep(0.0, 0.4, h));
	return mix(c, vec3(1.0, 0.7, 0.32), smoothstep(0.45, 1.0, h));
}
float n3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}
void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float flick = 0.8 + 0.2 * sin(TIME * 47.0 + along * 9.0)
		+ 0.15 * (n3(floor(lpos * 6.0 + TIME * 20.0)) - 0.5);
	float a;
	if (plume > 0.5) {
		// bright at the body, gone at the tail, hottest down the middle
		float t = clamp(along, 0.0, 1.0);
		float k = 1.0 - t;
		a = k * k * k * (1.0 - edge) * 0.9;
		ALBEDO = ramp(heat * (1.0 - t * 0.5)) * heat * a * flick;
	} else {
		// A cap on the face meeting the air, not a bubble round the whole of
		// it: hottest at the front (-z), gone by the back, where the trail
		// takes over. Brightest at the rim, where you look through most of it.
		float front = smoothstep(0.7, -0.9, lpos.z);
		a = (pow(edge, 1.6) * 0.9 + 0.3) * front;
		ALBEDO = mix(ramp(heat), vec3(1.0, 0.9, 0.75), smoothstep(0.85, 1.0, heat) * 0.5)
			* heat * a * flick;
	}
}
"""
	## The shell over the hull's own meshes, in world space so the flow can
	## be given as it is.
	const SHELL := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled, world_vertex_coords;
uniform vec3 flow = vec3(0.0, 0.0, -1.0);
uniform float heat = 0.0;
uniform float thick = 0.1;
uniform float wake = 1.0;
varying float facing;
varying vec3 wp;
void vertex() {
	vec3 n = normalize(NORMAL);
	facing = dot(n, flow);
	float wind = max(facing, 0.0);
	float lee = max(-facing, 0.0);
	// the bow wave stands off the face meeting the air; the wake is drawn
	// back off the faces away from it, longer the hotter
	VERTEX += n * thick * (0.25 + 0.75 * wind) + flow * thick * 1.6 * wind * wind
		- flow * wake * lee * lee;
	wp = VERTEX;
}
vec3 ramp(float h) {
	vec3 c = mix(vec3(0.5, 0.05, 0.01), vec3(1.0, 0.36, 0.05), smoothstep(0.0, 0.4, h));
	return mix(c, vec3(1.0, 0.7, 0.32), smoothstep(0.45, 1.0, h));
}
float n3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}
void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float wind = max(facing, 0.0);
	float lee = max(-facing, 0.0);
	float flick = 0.82 + 0.18 * sin(TIME * 41.0 + dot(wp, flow) * 3.0)
		+ 0.18 * (n3(floor(wp * 4.0 + TIME * 18.0)) - 0.5);
	// hottest square on to the air, a rim along the sides, thin in the wake
	float a = pow(wind, 1.4) * 1.1 + pow(edge, 2.0) * (0.35 + 0.5 * wind) + lee * 0.12;
	float h = heat * (0.55 + 0.45 * wind);
	ALBEDO = mix(ramp(h), vec3(1.0, 0.9, 0.78), smoothstep(0.8, 1.0, h * wind) * 0.6)
		* heat * a * flick * 1.8;
}
"""
	var size := 1.0
	var heat := 0.0
	## The nodes of what is coming in: their meshes are what the sheath is
	## the shape of. Empty: the old cap and trail, sized `size`.
	var hull: Array = []
	var _shells: Array = []
	var _shell_mat: ShaderMaterial
	var _shelled: Dictionary = {}
	var _scan_t := 0.0
	var _sheath: MeshInstance3D
	var _plume: MeshInstance3D
	var _light: OmniLight3D
	var _ms: ShaderMaterial
	var _mp: ShaderMaterial

	func _ready() -> void:
		top_level = true
		var sh := Shader.new()
		sh.code = SHADER
		_ms = ShaderMaterial.new()
		_ms.shader = sh
		_ms.render_priority = 6
		_mp = ShaderMaterial.new()
		_mp.shader = sh
		_mp.set_shader_parameter("plume", 1.0)
		_mp.render_priority = 6
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 20
		sm.rings = 10
		_sheath = MeshInstance3D.new()
		_sheath.mesh = sm
		_sheath.material_override = _ms
		_sheath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_sheath)
		# a unit cone, base at the body and point one unit back; scaled to length
		var st := MeshKit.begin()
		MeshKit.cone(st, 1.0, 0.04, 0.0, 1.0, Vector3.ZERO, 14, false)
		_plume = MeshInstance3D.new()
		_plume.mesh = MeshKit.finish(st)
		_plume.material_override = _mp
		_plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_plume)
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.6, 0.3)
		_light.shadow_enabled = false
		add_child(_light)
		if not hull.is_empty():
			var ssh := Shader.new()
			ssh.code = SHELL
			_shell_mat = ShaderMaterial.new()
			_shell_mat.shader = ssh
			_shell_mat.render_priority = 6
		visible = false

	func _exit_tree() -> void:
		for sh in _shells:
			if is_instance_valid(sh):
				(sh as Node).queue_free()
		_shells.clear()
		_shelled.clear()

	## How wide the hull is across the flight `fwd`, from `at`, and how far
	## back it reaches along it: the corners of each shelled mesh's box.
	func _across(at: Vector3, fwd: Vector3) -> Vector2:
		var wide := 0.0
		var back := 0.0
		for sh in _shells:
			if not is_instance_valid(sh):
				continue
			var mi := sh as MeshInstance3D
			var bb: AABB = mi.get_aabb()
			var xf: Transform3D = mi.global_transform
			for k in 8:
				var c: Vector3 = xf * bb.get_endpoint(k) - at
				var along: float = c.dot(fwd)
				wide = maxf(wide, (c - fwd * along).length())
				back = maxf(back, -along)
		return Vector2(wide, back)

	## The hull's meshes, each given a shell, the biggest first and no more
	## than `MAX_SHELLS` of them: the small fittings glow with what they are
	## on. Looked over again now and then: a stage let go takes its shells
	## with it, being their parent.
	const MAX_SHELLS := 28
	func _scan() -> void:
		var found: Array = []
		for root in hull:
			if not is_instance_valid(root):
				continue
			var stack: Array = [root]
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				if n is MeshInstance3D and not (n as Node).has_meta("plasma_shell"):
					var mi := n as MeshInstance3D
					if mi.mesh != null and mi.is_visible_in_tree():
						var sz: Vector3 = mi.get_aabb().size * mi.global_basis.get_scale()
						found.append([sz.x * sz.y + sz.y * sz.z + sz.z * sz.x, mi])
				for c in n.get_children():
					stack.append(c)
		found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		for e in found.slice(0, MAX_SHELLS):
			var mi2: MeshInstance3D = e[1]
			if _shelled.has(mi2.get_instance_id()):
				continue
			var sh := MeshInstance3D.new()
			sh.set_meta("plasma_shell", true)
			sh.mesh = mi2.mesh
			sh.material_override = _shell_mat
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			# no bigger than it, or the cull drops the wake drawn back off it
			sh.extra_cull_margin = size * 40.0
			mi2.add_child(sh)
			_shells.append(sh)
			_shelled[mi2.get_instance_id()] = true

	## Where the body is, which way the air is coming from, and how hot.
	func feed(at: Vector3, vel: Vector3, h: float) -> void:
		heat = lerpf(heat, h, 0.25)
		visible = heat > 0.01 and vel.length() > 1.0
		var shaped: bool = _shell_mat != null
		if shaped:
			var on: bool = visible
			for sh in _shells:
				if is_instance_valid(sh):
					(sh as Node3D).visible = on
		if not visible:
			return
		var fwd: Vector3 = vel.normalized()
		var up_ref := Vector3.UP if absf(fwd.y) < 0.99 else Vector3.RIGHT
		# -Z along the flight, so +Z, where the plume runs, is behind it
		global_transform = Transform3D(Basis.looking_at(fwd, up_ref), at)
		var r: float = size
		_sheath.position = Vector3(0.0, 0.0, -r * 0.2)
		_sheath.scale = Vector3(r * 1.1, r * 1.1, r * (1.1 + heat * 0.6))
		_plume.position = Vector3(0.0, 0.0, -r * 0.2)
		var long: float = r * (4.0 + heat * 30.0) * (0.92 + 0.16 * randf())
		_plume.scale = Vector3(r * 0.85, r * 0.85, long)
		_ms.set_shader_parameter("heat", heat)
		_mp.set_shader_parameter("heat", heat)
		if shaped:
			_scan_t -= get_physics_process_delta_time() if is_inside_tree() else 0.0
			if _scan_t <= 0.0:
				_scan_t = 1.0
				_scan()
			# how far off he is, in the thing's own size: close, it is the
			# shape of the thing; far, a point of light, and the ball is that
			var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
			var far := 0.0
			if cam != null:
				far = cam.global_position.distance_to(at) / maxf(r, 0.1)
			var near_k: float = 1.0 - smoothstep(250.0, 900.0, far)
			for sh in _shells:
				if is_instance_valid(sh):
					(sh as Node3D).visible = near_k > 0.01
			_shell_mat.set_shader_parameter("flow", fwd)
			_shell_mat.set_shader_parameter("heat", heat * near_k)
			_shell_mat.set_shader_parameter("thick", r * (0.06 + heat * 0.12))
			_shell_mat.set_shader_parameter("wake", r * (0.5 + heat * 4.0))
			# the old cap only from afar, where it is all that shows
			_sheath.visible = near_k < 0.99
			_ms.set_shader_parameter("heat", heat * (1.0 - near_k))
			# the trail as wide as the thing is across the flight, from its
			# back, not a tube the width of a ball
			var span: Vector2 = _across(at, fwd)
			if span.x > 0.0:
				_plume.position = Vector3(0.0, 0.0, span.y)
				_plume.scale = Vector3(span.x, span.x, long * (span.x / maxf(r, 0.01)) + span.x * 6.0)
		_light.light_color = Color(1.0, 0.45 + heat * 0.4, 0.25 + heat * 0.55)
		_light.light_energy = heat * 18.0
		_light.omni_range = r * 40.0 + 60.0

## Rocket smoke: puffs that swell and fade, seen against the light and not adding
## to it. Smoke that adds reads as a laser beam against a bright sky.
static func trail_particles(colour: Color, size := 0.6, amount := 48) -> Puffs:
	var p := Puffs.new()
	p.tint = colour
	p.size = size
	p.amount = amount
	return p

## Bright, short-lived embers — used for flare pyrotechnics and gun impacts.
static func ember_particles(colour: Color, size := 0.5, amount := 24) -> Puffs:
	var p := Puffs.new()
	p.look = &"ember"
	p.tint = colour
	p.size = size
	p.sizes = Vector2.ONE
	p.amount = amount
	p.lifetime = 0.9
	p.direction = Vector3.ZERO
	p.spread = 180.0
	p.speed = Vector2(1.0, 7.0)
	p.damping = Vector2(1.0, 4.0)
	return p

## Short bright flash at a gun muzzle, with a matching stab of light: `size`
## about the flash's reach in metres -- a rifle's 0.05, a helicopter's chain
## gun 1, a tank's cannon 1.7, the gunship's howitzer 2.6.
##
## `on` is what the barrel belongs to -- the end of the weapon in his hands, the
## tank, the aeroplane -- and the flash goes with it for as long as it lasts.
## Left hanging where it was made, it came away from the barrel: twenty metres
## behind a jet firing its cannon, off to one side of a man turning, and in slow
## motion a pace behind anybody walking.
static func muzzle_flash(world: Node, pos: Vector3, dir: Vector3, size := 1.0,
		on: Node3D = null) -> void:
	if world == null or not world.is_inside_tree():
		return
	var f := Flash.new()
	f.size = size
	f.dir = dir if dir.length_squared() > 1e-6 else Vector3.FORWARD
	# how much of it is worth building: a flash that is a pixel or two
	# across is its core and its light
	f.detail = px(pos, size * 2.0)
	world.add_child(f)
	f.global_position = pos
	f.hold(on)

## A heavy rifle's muzzle brake venting: the gas turned out of its sides,
## two jets to left and right swept back off the line, and the grey of it
## blown out after them and left hanging.
static func brake_vent(world: Node, pos: Vector3, dir: Vector3, on: Node3D = null) -> void:
	if world == null or not world.is_inside_tree() or dir.length_squared() < 1e-6:
		return
	var seen_px: float = px(pos, 0.8)
	if seen_px < 3.0:
		return
	var d: Vector3 = dir.normalized()
	var side: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	for s in [-1.0, 1.0]:
		var out: Vector3 = (side * float(s) - d * 0.45).normalized()
		var f := Flash.new()
		f.size = 0.11
		f.dir = out
		f.vent = true
		f.detail = seen_px
		world.add_child(f)
		f.global_position = pos + side * float(s) * 0.035
		f.hold(on)
		if seen_px < 12.0:
			continue
		for k in 2:
			var sm := Boom.new()
			sm.radius = 0.10 + 0.09 * float(k)
			sm.tint = Color(0.60, 0.58, 0.55, 0.45)
			sm.dusty = true
			sm.lit = false
			sm.smoke = false
			sm.life_max = 0.35 + 0.18 * float(k)
			world.add_child(sm)
			sm.global_position = pos + out * (0.16 + 0.20 * float(k))

## Flash lights alight at once: a gunship's 25 mm at eighteen hundred rounds
## a minute, a minigun, a row of machine guns -- each its own light was a
## dozen shadowless lamps flickering at once. Past this the flashes are
## drawn and do not light.
const FLASH_LIGHTS := 10
static var flash_lights := 0

## The flash's shared shapes and colours (`Flash`): one each for every flash
## of every gun.
static var _flash_res: Dictionary = {}

static func _flash_mat(col: Color, bill: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = glow_texture()
	m.albedo_color = col
	m.render_priority = 6
	if bill:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
	return m

## A tongue of flame a metre long and a metre wide, from the origin out along
## -z: two quads crossed along it, the glow stretched over each.
static func _flame_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for roll in [0.0, PI * 0.5]:
		var up := Vector3(cos(roll), sin(roll), 0.0) * 0.5
		var b := verts.size()
		# the glow's middle a third of the way out: it bursts from the
		# muzzle, then tapers
		verts.append_array(PackedVector3Array([up + Vector3(0, 0, 0.35), -up + Vector3(0, 0, 0.35),
			-up + Vector3(0, 0, -1.0), up + Vector3(0, 0, -1.0)]))
		uvs.append_array(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func flash_res() -> Dictionary:
	if not _flash_res.is_empty():
		return _flash_res
	var core := QuadMesh.new()
	core.size = Vector2(1, 1)
	var ring := QuadMesh.new()
	ring.size = Vector2(1, 1)
	var rt := GradientTexture2D.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	rt.gradient = g
	rt.fill = GradientTexture2D.FILL_RADIAL
	rt.fill_from = Vector2(0.5, 0.5)
	rt.fill_to = Vector2(1.0, 0.5)
	rt.width = 64
	rt.height = 64
	var ring_m := _flash_mat(Color(1.0, 0.9, 0.75, 0.16), false)
	ring_m.albedo_texture = rt
	_flash_res = {
		"core": core, "flame": _flame_mesh(), "ring": ring,
		# white-hot in the middle, yellow, then the orange of the gas burning
		# as it meets the air
		"core_m": _flash_mat(Color(1.9, 1.6, 1.1, 0.9), true),
		"flame_m": _flash_mat(Color(1.9, 1.05, 0.38, 0.9), false),
		"outer_m": _flash_mat(Color(1.2, 0.42, 0.10, 0.7), false),
		"ring_m": ring_m,
	}
	return _flash_res

## A shell tracer's shared pieces (`Tracer`): the white core of its line and
## the burning point at its head, yellow-white, and red for a machine gun's.
static var _tracer_res: Dictionary = {}

static func tracer_res() -> Dictionary:
	if not _tracer_res.is_empty():
		return _tracer_res
	var head := QuadMesh.new()
	head.size = Vector2(1, 1)
	_tracer_res = {"head": head,
		"core_m": _flash_mat(Color(2.6, 2.4, 2.0, 0.85), false),
		"head_m": _flash_mat(Color(3.0, 2.5, 1.6, 1.0), true),
		"head_red_m": _flash_mat(Color(3.0, 0.9, 0.5, 1.0), true)}
	return _tracer_res

# ---------------------------------------------------------------------------
## A gun going off at its muzzle. Not a ball of light: a white-hot core, the
## flame of the powder gas thrown forward as a star of petals, and from a big
## gun the jets out of the sides of its muzzle brake, the ring of the blast
## leaving the barrel, and the smoke left hanging. Shapes and colours are
## shared (`flash_res`); a flash only scales its own nodes, shrinking out.
class Flash extends Node3D:
	var size := 1.0
	var dir := Vector3.FORWARD
	## how big it is on screen, in pixels (`Effects.px`): small, and only its
	## core and its light are built
	var detail := 100.0
	## One jet out of the side of a muzzle brake: a tongue and no star, and
	## the flash at the muzzle beside it lights for it.
	var vent := false
	## What it goes with (`muzzle_flash`), and where it is on it.
	var _on: Node3D = null
	var _held := Transform3D.IDENTITY
	var life := 0.06
	var _life0 := 0.06
	## [node, its full scale]
	var _parts: Array = []
	var _ring: MeshInstance3D = null
	var _light: OmniLight3D = null
	var _energy := 0.0

	func _ready() -> void:
		top_level = true
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var big: bool = size >= 0.9
		# a big gun's flash hangs a little longer: more powder, burning on
		_life0 = 0.05 + 0.035 * clampf(size, 0.0, 3.0)
		life = _life0
		var res: Dictionary = Effects.flash_res()
		var up: Vector3 = Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT
		global_basis = Basis.looking_at(dir.normalized(), up)
		var core := _mesh(res["core"], res["core_m"])
		_parts.append([core, Vector3.ONE * size * randf_range(0.6, 0.8)])
		if detail >= 3.0:
			# the main tongue, then a star of petals round it a little off the
			# line, each its own length: never the same flash twice
			var flame := _mesh(res["flame"], res["flame_m"])
			flame.rotation.z = randf() * TAU
			_parts.append([flame, Vector3(size * 0.75, size * 0.75, size * randf_range(1.8, 2.6))])
			var petals: int = 0 if vent else (4 if detail < 30.0 else randi_range(5, 7))
			var tilt: float = 0.30 if big else 0.42
			for i in petals:
				var pt := _mesh(res["flame"], res["outer_m"])
				var a: float = TAU * (float(i) + randf_range(-0.25, 0.25)) / float(petals)
				pt.basis = Basis(Vector3(cos(a), sin(a), 0.0).cross(Vector3.FORWARD).normalized(), tilt * randf_range(0.7, 1.2))
				_parts.append([pt, Vector3(size * 0.32, size * 0.32, size * randf_range(0.9, 1.6))])
		if big and detail >= 8.0:
			# out of the sides of the muzzle brake, two jets across the barrel
			var roll: float = randf_range(-0.2, 0.2)
			for sd in [-1.0, 1.0]:
				var jet := _mesh(res["flame"], res["outer_m"])
				jet.basis = Basis(Vector3.UP.rotated(Vector3.FORWARD, roll), sd * PI * 0.5 * 0.92)
				jet.position = Vector3(0, 0, -size * 0.15)
				_parts.append([jet, Vector3(size * 0.45, size * 0.45, size * randf_range(0.9, 1.25))])
			# the blast leaving the barrel: a ring, flat across the line,
			# thrown out and fading
			_ring = _mesh(res["ring"], res["ring_m"])
			_ring.position = Vector3(0, 0, -size * 0.4)
			_ring.scale = Vector3.ONE * size
			# and the smoke, after: dirty grey, slow, hanging where it was -- unless it
			# would hang round the lens. A gunner looks out five metres behind the end of
			# his own barrel, and had a grey film over the sight for three seconds after
			# every shot, with the edge of it crossing the glass.
			if detail >= 12.0 and not Effects.swallows(global_position + dir.normalized() * size * 1.2, size * 1.6):
				var sm := Boom.new()
				sm.radius = size * 0.9
				sm.tint = Color(0.52, 0.50, 0.47)
				sm.dusty = true
				sm.lit = false
				sm.smoke = false
				sm.life_max = 1.1 + size * 0.5
				get_parent().add_child.call_deferred(sm)
				var at: Vector3 = global_position + dir.normalized() * size * 1.2
				sm.ready.connect(func() -> void: sm.global_position = at, CONNECT_ONE_SHOT)
		for pp in _parts:
			(pp[0] as Node3D).scale = pp[1]
		if not vent and Effects.flash_lights < Effects.FLASH_LIGHTS:
			Effects.flash_lights += 1
			_light = OmniLight3D.new()
			_light.light_color = Color(1.0, 0.74, 0.42)
			_energy = 5.0 + 3.0 * minf(size, 3.0)
			_light.light_energy = _energy
			_light.omni_range = maxf(14.0 * size, 2.5)
			_light.shadow_enabled = false
			_light.position = Vector3(0, 0, -size * 0.6)
			add_child(_light)
			tree_exiting.connect(func() -> void: Effects.flash_lights -= 1, CONNECT_ONE_SHOT)

	func _mesh(m: Mesh, mat: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		return mi

	## From here on it goes with `on`. Said in the tick it is put in its place:
	## a tick later a jet is two metres further on.
	func hold(on: Node3D) -> void:
		if on != null and on.is_inside_tree():
			_on = on
			_held = on.global_transform.affine_inverse() * global_transform

	func _process(delta: float) -> void:
		# where the barrel is drawn, which on a vehicle is somewhere between its
		# last two ticks; if it has gone -- dropped, or blown up -- it dies here
		if is_instance_valid(_on) and _on.is_inside_tree():
			global_transform = _on.get_global_transform_interpolated() * _held
		life -= delta
		var t: float = clampf(life / _life0, 0.0, 1.0)
		# out fast, then dying back: the flame in, the core last
		for pp in _parts:
			var n: Node3D = pp[0]
			var full: Vector3 = pp[1]
			n.scale = Vector3(full.x * (0.5 + 0.5 * t), full.y * (0.5 + 0.5 * t), full.z * (0.35 + 0.65 * sqrt(t)))
		if _ring != null:
			_ring.scale = Vector3.ONE * size * (0.6 + 2.4 * (1.0 - t))
			_ring.transparency = 1.0 - t
		if _light != null:
			_light.light_energy = _energy * t
		if life <= 0.0:
			Effects.over(self)

# ---------------------------------------------------------------------------
## Streaks, one per shape, and their materials, one per colour. Every round
## built a mesh and a material of its own as it left the barrel: a dozen new
## GPU resources a second for each man firing, none of which could be drawn
## alongside another.
static var streaks := {}
static var streak_mats := {}

## Further than this from a round's step and nothing can be touched by it: the
## widest thing that can be hit is a carrier, about 27 m either side.
const REACH_HIT := 40.0
## and a man, from the feet the distance is measured from to the top of his head
const REACH_MAN := 2.5

static var boom_sphere: SphereMesh = null

class Boom extends Node3D:
	var radius := 12.0
	var life := 0.0
	var life_max := 0.85
	var tint := Color(1.0, 0.62, 0.22)
	var smoke := true
	## Whether the burst lights what is around it. A fireball does; the dirty
	## smoke left hanging behind one does not, and a grey lamp under a shell
	## burst reads as fog rather than as soot.
	var lit := true
	## Dust rather than fire: laid over the picture, not added to it as light.
	var dusty := false
	var _mi: MeshInstance3D
	var _light: OmniLight3D
	var _mat: StandardMaterial3D

	func _ready() -> void:
		top_level = true
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_mi = MeshInstance3D.new()
		# One sphere for every burst: each made its own, and a new mesh is
		# built the first time it is drawn -- a blood puff for every round
		# that hit anybody. The material stays its own, because it fades.
		if Effects.boom_sphere == null:
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = 10
			sm.rings = 6
			Effects.boom_sphere = sm
		_mi.mesh = Effects.boom_sphere
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX if dusty \
			else BaseMaterial3D.BLEND_MODE_ADD
		_mat.albedo_color = tint
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Transparent surfaces do not write depth; they are sorted, and the sort
		# key is the object's origin. The sea is one mesh sixty kilometres wide
		# whose origin is the middle of the world, so from anywhere out over the
		# water it sorted in front of a fireball at the surface and composited
		# 86% opaque sea over the top of it. A bomb into the water looked like a
		# dud. Explosions are drawn last, over everything transparent.
		_mat.render_priority = 8
		_mi.material_override = _mat
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mi)
		# Every burst lights the ground, not just the ones that also make smoke.
		# Rocket artillery and missile warheads asked for no smoke and therefore
		# got no light either, so at night a salvo arriving was a few grey
		# puffs: the one time of day an explosion should be the brightest thing
		# for miles.
		if lit:
			_light = OmniLight3D.new()
			_light.light_color = tint
			_light.light_energy = 14.0 + radius * 2.6
			_light.omni_range = maxf(radius * 11.0, 90.0)
			add_child(_light)

	func _process(delta: float) -> void:
		life += delta
		var t := life / life_max
		if t >= 1.0:
			Effects.over(self)
			return
		# and it fades with the fireball rather than switching off with it
		if is_instance_valid(_light):
			_light.light_energy = (14.0 + radius * 2.6) * maxf(1.0 - t * t, 0.0)
		_mi.scale = Vector3.ONE * radius * (0.25 + 1.4 * t)
		if dusty:
			_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.4 * (1.0 - t))
		else:
			_mat.albedo_color = tint * (1.0 - t) + Color(0, 0, 0, 0)
			_mat.albedo_color.a = 1.0 - t
		if _light:
			_light.light_energy = 12.0 * (1.0 - t) * (1.0 - t)

# ---------------------------------------------------------------------------
## A piece of something that has come apart. There is no physics terrain in this
## project — the ground is a height field and every vehicle does its own contact
## against it — so a RigidBody3D thrown off a wreck has nothing to land on and
## falls for ever. Measured: 640 m below the airfield and still accelerating.
## This does the same job the honest way: ballistic, bounces once or twice, and
## comes to rest on the surface it was thrown onto.
## Every piece of debris at rest inside the box `half` (x, z) about `xf`, at or
## above `above` there (in its frame), falls again: whatever floor it was lying
## on -- a storey that has come down, a slab that has gone -- is not there.
## Left asleep, the pieces stayed where the floor had been, in the air.
## Every piece lying within `r` of `at`: what it was lying on may have gone
## (a crater opened under it, a heap or slab blown away), and it is asked
## again what is under it and falls if there is nothing. Left, it hung in the
## air over the hole where the ground had been.
static func wake_near(at: Vector3, r: float) -> void:
	var flat := Vector2(at.x, at.z)
	var r2: float = r * r
	var woken: Array = []
	for d: Debris in Debris.lying:
		var p: Vector3 = Debris.lying[d]
		if flat.distance_squared_to(Vector2(p.x, p.z)) <= r2:
			woken.append(d)
	for d: Debris in woken:
		d.wake()

static func wake_debris(xf: Transform3D, half: Vector2, above: float) -> void:
	# (the ball round it first: most of what lies about lies nowhere near)
	var far2: float = (half + Vector2(1.5, 1.5)).length_squared()
	var mid := Vector2(xf.origin.x, xf.origin.z)
	var inv: Transform3D = xf.affine_inverse()
	var woken: Array = []
	for d: Debris in Debris.lying:
		var p: Vector3 = Debris.lying[d]
		if mid.distance_squared_to(Vector2(p.x, p.z)) > far2:
			continue
		var lp: Vector3 = inv * p
		if absf(lp.x) <= half.x + 1.5 and absf(lp.z) <= half.y + 1.5 and lp.y >= above:
			woken.append(d)
	for d: Debris in woken:
		d.wake()

class Debris extends Node3D:
	## Those lying still, and where each of them lies: all that has to be gone
	## through to find the ones that have lost what they lay on.
	static var lying := {}
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var bounce := 0.28
	var rest_offset := 0.3        # how far the centre sits above the ground
	var life := 90.0
	var floats := false           # settles on the sea instead of the seabed
	## how far above itself a top still counts as what it lands on: a piece
	## thrown onto a heap climbs onto it. Below zero, only what is under it.
	var reach_up := 0.3
	## A long piece -- a pole, a plank, a length of girder -- of this size in
	## its own frame: when it comes down it lies along the ground on its broad
	## side, not at whatever angle it was turning through. A scaffold pole left
	## standing on its end in the rubble read as the scaffold still being up.
	var lie := Vector3.ZERO
	## Masonry (of the size `lie`): coming down hard it goes to pieces where it lands
	## (`Breakage.shatter`). It bounced: a lump of a tower's wall hopped a man's height back up
	## off the street, as a ball would.
	var breaks := false
	var _still := 0.0
	## what is under it, where that was asked and ticks till it is asked again
	var _floor_y := -INF
	var _floor_at := Vector2.INF
	var _floor_q := -INF
	var _floor_n := 0

	func _ready() -> void:
		top_level = true
		add_to_group("wreckage")
		reset_physics_interpolation()

	func at_rest() -> bool:
		return _still > 0.4

	func _exit_tree() -> void:
		lying.erase(self)

	## What it was lying on has gone: it falls again from where it lay.
	func wake() -> void:
		if not at_rest():
			return
		lying.erase(self)
		_still = 0.0
		_floor_n = 0
		vel = Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
		set_physics_process(true)

	## Along the ground: its longest side kept pointing the way it was
	## (flattened onto the level), its thinnest side up, sitting on `ground`.
	func _lie_down(ground: float) -> void:
		var b: Basis = transform.basis.orthonormalized()
		var sz: Array = [lie.x, lie.y, lie.z]
		var long_i := 0
		for i in 3:
			if float(sz[i]) > float(sz[long_i]):
				long_i = i
		var a: int = (long_i + 1) % 3
		var c: int = (long_i + 2) % 3
		var up_i: int = a if float(sz[a]) <= float(sz[c]) else c
		var flat: Vector3 = b[long_i]
		flat.y = 0.0
		if flat.length() < 1e-3:
			flat = Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1))
		flat = flat.normalized()
		var cols: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		cols[long_i] = flat
		cols[up_i] = Vector3.UP
		var other: int = 3 - long_i - up_i
		# a right-handed frame whichever two of the axes those are
		cols[other] = (cols[(other + 1) % 3] as Vector3).cross(cols[(other + 2) % 3])
		var lb := Basis(cols[0], cols[1], cols[2])
		transform = Transform3D(lb, Vector3(position.x,
			ground + float(sz[up_i]) * 0.5, position.z))

	## How many pieces fly a physics tick, the whole world over. A building
	## coming down throws more than that: the rest are set down where they
	## would have landed, inside the dust, and nobody sees them not fall.
	const FLY_CAP := 220
	static var _fly_tick := -1
	static var _fly_n := 0

	func _physics_process(delta: float) -> void:
		var _pd := Sim.prof_at()
		var t := Engine.get_physics_frames()
		if t != _fly_tick:
			_fly_tick = t
			_fly_n = 0
		_fly_n += 1
		if _fly_n > FLY_CAP and not at_rest() and not floats and life > 0.0:
			var g: float = maxf(Sim.height_at(position.x, position.z),
				Obstacles.floor_under(position.x, position.z, position.y + reach_up))
			position = Vector3(position.x + vel.x * 0.3, g + rest_offset, position.z + vel.z * 0.3)
			_rest_now(g + rest_offset)
		else:
			_settle(delta)
		Sim.prof_end(&"fx.debris", _pd)

	## Whether anyone can see it fly: checked now and then. A piece too small
	## or too far off to be a pixel through any eye -- the street, a scope, a
	## sensor pod -- is not flown: it is set down where it would have come to
	## rest under it, so the rubble is there when somebody comes to look.
	var _seen_n := 0

	func _settle(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		if at_rest():
			return
		_seen_n -= 1
		if _seen_n <= 0:
			_seen_n = 20
			var sz: float = maxf(lie.x, maxf(lie.y, lie.z)) if lie != Vector3.ZERO else rest_offset * 2.0 + 0.2
			if not Effects.seen(position, sz) and not floats:
				var g: float = maxf(Sim.height_at(position.x, position.z),
					Obstacles.floor_under(position.x, position.z, position.y + reach_up))
				position = Vector3(position.x + vel.x * 0.4, g + rest_offset, position.z + vel.z * 0.4)
				_rest_now(g + rest_offset)
				return
		vel += Vector3.DOWN * 9.81 * delta
		position += vel * delta
		rotation += spin * delta
		# whatever is under it: a roof, a heap of rubble, a wall top -- not
		# only the ground, which a piece landing on a heap sank through.
		# What is under a point is the highest top below it, so it changes
		# only as the piece goes sideways off where it was asked, or up past
		# something -- or as a floor is blown away under it, which a few
		# ticks late is soon enough. Asked then, not every tick: a building
		# coming down throws hundreds, and every one asking every tick was
		# most of the frame.
		var gp: Vector3 = position
		_floor_n -= 1
		if _floor_n <= 0 or gp.y > _floor_q + 0.5 or absf(gp.x - _floor_at.x) > 0.5 \
				or absf(gp.z - _floor_at.y) > 0.5:
			_floor_y = maxf(Sim.height_at(gp.x, gp.z), Obstacles.floor_under(gp.x, gp.z, gp.y + reach_up))
			_floor_at = Vector2(gp.x, gp.z)
			_floor_q = gp.y
			_floor_n = 12
		var floor_y: float = _floor_y
		if floats:
			floor_y = maxf(floor_y, Sim.sea_surface(position.x,
				position.z))
		floor_y += rest_offset
		if position.y <= floor_y and _floor_n < 12 and _floor_y > -INF:
			# Landing: on what is under it now, not what was under it a few
			# ticks ago. Off the edge of a wreck's roof between two asks it
			# came down on the roof's height a stride past the roof -- a
			# wheel asleep in the air beside the car it came off.
			var fresh: float = maxf(Sim.height_at(gp.x, gp.z),
				Obstacles.floor_under(gp.x, gp.z, gp.y + reach_up))
			if fresh < _floor_y - 0.02:
				_floor_y = fresh
				_floor_at = Vector2(gp.x, gp.z)
				_floor_q = gp.y
				_floor_n = 12
				floor_y = fresh + rest_offset
				if floats:
					floor_y = maxf(floor_y, Sim.sea_surface(gp.x, gp.z) + rest_offset)
		if position.y <= floor_y:
			position.y = floor_y
			if breaks and vel.y < -4.0:
				Breakage.shatter(get_parent(), position, lie, vel)
				queue_free()
				return
			if vel.y < -1.2:
				vel.y = -vel.y * bounce
				vel.x *= 0.55
				vel.z *= 0.55
				spin *= 0.5
			else:
				_rest_now(floor_y)

	func _rest_now(floor_y: float) -> void:
		vel = Vector3.ZERO
		spin = Vector3.ZERO
		_still = 1.0
		if lie != Vector3.ZERO:
			_lie_down(floor_y - rest_offset)
		lying[self] = position
		# Nothing moves it again once it is down, so stop asking. It
		# was a call a tick for every piece on the ground for as long
		# as it lay there -- forty seconds for what a shell leaves.
		set_physics_process(false)
		get_tree().create_timer(maxf(life, 0.05), false, true).timeout.connect(queue_free)

# ---------------------------------------------------------------------------
## A spent case (`Effects.casing`): thrown, a bounce or two, then lies until
## it goes. In the world it lands on the ground, a roof or what `floor_fn`
## says; inside an interior (`frame`) it is worked in that frame and lands on
## its floors, kept off its sides.
class Case extends Node3D:
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var rest := 0.005
	var life := 4.0
	var frame: Node3D = null
	var floor_fn := Callable()
	## inside a frame with no floor under it: no lower than this
	var floor_low := -INF

	func orthonormal() -> void:
		transform.basis = transform.basis.orthonormalized()

	func _ready() -> void:
		if frame == null:
			top_level = true
			# loose in the world: a ship it lands on carries it (her
			# `RIDERS`), or it hangs where her deck was as she rolls and turns
			add_to_group("cases")
		reset_physics_interpolation()

	func _physics_process(delta: float) -> void:
		life -= delta
		if life <= 0.0 or (frame != null and not is_instance_valid(frame)):
			queue_free()
			return
		vel += Vector3.DOWN * 9.81 * delta
		var p: Vector3 = position + vel * delta
		var fl: float
		if frame != null:
			# the sides of the hold: off the edge of every floor is up the
			# curve of the fuselage, and it comes back off that
			if Effects.frame_floor(frame, p, position.y) == -INF:
				var q: Vector3 = Effects.onto_frame_floor(frame, p)
				if q != p:
					for ax in [0, 2]:
						if absf(q[ax] - p[ax]) > 1e-4:
							vel[ax] = -vel[ax] * 0.3
					p = q
			fl = Effects.frame_floor(frame, p, position.y)
			if fl == -INF:
				fl = floor_low
		else:
			fl = maxf(Sim.height_at(p.x, p.z), Obstacles.floor_under(p.x, p.z, p.y + 0.3))
			if floor_fn.is_valid():
				var f2: float = floor_fn.call(p)
				if not is_nan(f2) and f2 <= position.y + 0.05:
					fl = maxf(fl, f2)
		fl += rest
		if p.y <= fl:
			p.y = fl
			if vel.y < -0.8:
				vel.y = -vel.y * 0.35
				vel.x *= 0.5
				vel.z *= 0.5
				spin *= 0.5
			else:
				# down: lying on its side, and nothing moves it again
				vel = Vector3.ZERO
				position = p
				var b: Basis = transform.basis.orthonormalized()
				var along: Vector3 = Vector3(b.z.x, 0.0, b.z.z)
				if along.length() < 1e-3:
					along = Vector3.FORWARD
				transform.basis = Basis.looking_at(along.normalized(), Vector3.UP)
				set_physics_process(false)
				get_tree().create_timer(maxf(life, 0.05), false, true).timeout.connect(queue_free)
				return
		position = p
		rotation += spin * delta

# ---------------------------------------------------------------------------
## What comes off a surface a round has hit: a few chips of it thrown back off
## the face, and a little dust that hangs and thins. Nothing glows.
class Grit extends Node3D:
	var normal := Vector3.UP
	var dir := Vector3.FORWARD
	var hard := true
	## How big a round it was, against a 5.56 (`Firearm.heft`).
	var heft := 1.0
	## See `Effects.bullet_impact`.
	var stuff := Color.TRANSPARENT
	var _t := 0.0
	var _chips: Array = []
	var _vel: Array = []
	var _puff: Sprite3D
	const LIFE := 0.45

	func _ready() -> void:
		top_level = true
		var col: Color = Color(0.62, 0.60, 0.56) if hard else Color(0.36, 0.30, 0.22)
		if stuff.a > 0.0:
			# (near enough: books are every colour there is, and each is a paint)
			col = Color(snappedf(stuff.r, 0.125), snappedf(stuff.g, 0.125), snappedf(stuff.b, 0.125))
		var paint: Material = Effects.bit_mat(col)
		# off the face the way the round glanced, spread about it
		var out: Vector3 = (dir - 2.0 * dir.dot(normal) * normal).normalized()
		out = (out + normal * 0.8).normalized()
		for i in mini(roundi((4.0 if hard else 5.0) * heft), 11):
			var mi := MeshInstance3D.new()
			mi.mesh = Effects.unit_box()
			mi.material_override = paint
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sz: float = randf_range(0.008, 0.02) if hard else randf_range(0.012, 0.03)
			sz *= sqrt(heft)
			mi.scale = Vector3(sz, sz, sz)
			add_child(mi)
			_chips.append(mi)
			var spread := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.6
			_vel.append((out + spread).normalized() * randf_range(2.0, 5.0) * sqrt(heft)
				+ (Vector3.UP * randf_range(0.5, 2.0) if not hard else Vector3.ZERO))
		_puff = Sprite3D.new()
		_puff.texture = Effects.puff_texture()
		_puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_puff.shaded = false
		_puff.transparent = true
		_puff.no_depth_test = false
		_puff.pixel_size = (0.0025 if hard else 0.0035) * heft
		_puff.modulate = Color(col.r * 1.1, col.g * 1.1, col.b * 1.1, 0.55)
		_puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_puff)
		_puff.position = normal * 0.06

	func _process(delta: float) -> void:
		_t += delta
		if _t >= LIFE:
			Effects.over(self)
			return
		var k: float = _t / LIFE
		for i in _chips.size():
			var v: Vector3 = _vel[i]
			v += Vector3.DOWN * 9.81 * delta
			_vel[i] = v
			(_chips[i] as Node3D).position += v * delta
		_puff.position += normal * delta * 0.4
		_puff.scale = Vector3.ONE * (0.6 + k * 1.4)
		_puff.modulate.a = 0.55 * (1.0 - k)
