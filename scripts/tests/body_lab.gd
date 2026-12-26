extends Node3D
## One man, a floor, and things at the height of his head and his shoulders.
##
## Nothing of the game is here but the figure (`Pilot`) and its physics
## (`BodyRig`, `BodyWeight`): no world, no terrain, no match. For seeing how he
## carries his weight and what happens when he meets something.
##
## Open `scenes/body_lab.tscn` and press F6 (Run Current Scene), or
##   godot --path . res://scenes/body_lab.tscn
## and use the keys on the screen. With `-- --bodylab=DIR` it goes through the
## whole of it by itself, measures it, saves pictures to DIR and quits.

const GUNS := ["carbine", "sniper", "fifty", ""]

var man: Pilot
var cam: Camera3D
var bag: RigidBody3D
var beam: StaticBody3D
var low_bar: StaticBody3D
var _label: Label
var _orbit := Vector2(1.15, 0.12)
var _dist := 3.4
var _yaw := 0.0
var _vel := Vector3.ZERO
var _pitch := 0.0
var _ads := 0.0
var _crouch := false
var _prone := false
var _gun := 0
var _auto := ""
## What the script wants of him, when it is driving: (x right, y ahead) m/s.
var _wish := Vector2.ZERO
var _want_ads := false
var _slow := false
## Without the weight or the physics, to see what they do.
var _stiff := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bodylab="):
			_auto = a.substr(10)
	_stage()
	man = Pilot.new()
	man.build()
	add_child(man)
	man.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	man.floor_fn = func(_at: Vector3) -> float: return 0.0
	man.in_foot_ik = true
	_arm(0)
	if _auto != "":
		_run.call_deferred(_auto)

func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.68, 0.74)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var tiles := StandardMaterial3D.new()
	tiles.albedo_texture = _checks()
	tiles.uv1_scale = Vector3(20.0, 20.0, 1.0)
	tiles.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var pm := PlaneMesh.new()
	pm.size = Vector2(40.0, 40.0)
	pm.material = tiles
	var fl := MeshInstance3D.new()
	fl.mesh = pm
	add_child(fl)
	# a beam across the way at the height of his forehead, one at his head when
	# he lies down, and a bag on a rope at his shoulder
	beam = _bar(Vector3(0.0, 1.58, -4.0), Vector3(2.4, 0.14, 0.14), Color(0.75, 0.35, 0.15))
	low_bar = _bar(Vector3(4.0, 0.42, -2.2), Vector3(1.6, 0.12, 0.12), Color(0.75, 0.35, 0.15))
	for x in [-1.25, 1.25]:
		_bar(Vector3(x, 0.8, -4.0), Vector3(0.1, 1.6, 0.1), Color(0.4, 0.4, 0.42))
	bag = RigidBody3D.new()
	bag.mass = 18.0
	bag.position = Vector3(-4.0, 1.35, 0.0)
	bag.collision_layer = 4
	bag.collision_mask = 4 | Pilot.BodyRig.LAYER
	bag.angular_damp = 0.6
	bag.can_sleep = false
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.16
	cap.height = 0.7
	cs.shape = cap
	bag.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.16
	cm.height = 0.7
	cm.material = _paint(Color(0.55, 0.12, 0.10))
	mi.mesh = cm
	bag.add_child(mi)
	add_child(bag)
	var hook := StaticBody3D.new()
	hook.position = Vector3(-4.0, 3.2, 0.0)
	add_child(hook)
	var pin := PinJoint3D.new()
	add_child(pin)
	pin.global_position = hook.position
	pin.node_a = pin.get_path_to(hook)
	pin.node_b = pin.get_path_to(bag)
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.02
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(16.0, 12.0)
	layer.add_child(_label)

func _checks() -> ImageTexture:
	var im := Image.create(2, 2, false, Image.FORMAT_RGB8)
	im.fill(Color(0.46, 0.48, 0.50))
	im.set_pixel(0, 0, Color(0.40, 0.42, 0.44))
	im.set_pixel(1, 1, Color(0.40, 0.42, 0.44))
	return ImageTexture.create_from_image(im)

func _paint(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m

func _bar(at: Vector3, size: Vector3, c: Color) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 4
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _paint(c)
	mi.mesh = bm
	sb.add_child(mi)
	add_child(sb)
	sb.position = at
	return sb

func _arm(i: int) -> void:
	_gun = i
	if GUNS[i] == "":
		if is_instance_valid(man.gun_node):
			man.gun_node.queue_free()
			man.gun_node = null
	else:
		man.equip(Firearm.spec(GUNS[i]), true)

func _unhandled_input(e: InputEvent) -> void:
	if _auto != "":
		return
	if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_orbit += (e as InputEventMouseMotion).relative * 0.006
		_orbit.y = clampf(_orbit.y, -0.1, 1.4)
	elif e is InputEventMouseButton and e.is_pressed():
		if (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(_dist * 0.9, 0.8)
		elif (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(_dist * 1.1, 12.0)
	elif e is InputEventKey and e.is_pressed() and not e.is_echo():
		match (e as InputEventKey).physical_keycode:
			KEY_C:
				_crouch = not _crouch
				_prone = false
			KEY_Z:
				_prone = not _prone
				_crouch = false
			KEY_G:
				_arm((_gun + 1) % GUNS.size())
			KEY_B:
				_throw(man.head.global_transform * Vector3(0, 0.13, 0))
			KEY_N:
				_throw(man.torso.global_transform * Vector3(0.22, 0.44, 0.0))
			KEY_V:
				bag.apply_central_impulse((man.global_position + Vector3(0, 1.3, 0) - bag.global_position) * 22.0)
			KEY_T:
				_slow = not _slow
				Engine.time_scale = 0.2 if _slow else 1.0
			KEY_H:
				_stiff = not _stiff
			KEY_R:
				man.global_position = Vector3.ZERO

## A two kilo ball at a point on him, from off to one side.
func _throw(at: Vector3, from := Vector3(2.2, 0.3, -1.4), speed := 9.0) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = 2.0
	b.collision_layer = 4
	b.collision_mask = 4 | Pilot.BodyRig.LAYER
	b.continuous_cd = true
	b.gravity_scale = 0.0
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.09
	cs.shape = sp
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	sm.material = _paint(Color(0.9, 0.8, 0.2))
	mi.mesh = sm
	b.add_child(mi)
	add_child(b)
	b.global_position = at + from
	b.linear_velocity = -from.normalized() * speed
	get_tree().create_timer(3.0).timeout.connect(b.queue_free)
	return b

func _physics_process(delta: float) -> void:
	if _auto == "":
		var k := func(c: Key) -> float: return 1.0 if Input.is_physical_key_pressed(c) else 0.0
		var top: float = 0.95 if _prone else (1.7 if _crouch else (6.6 if k.call(KEY_SHIFT) > 0.0 else 2.2))
		_wish = Vector2(k.call(KEY_D) - k.call(KEY_A), k.call(KEY_W) - k.call(KEY_S)).limit_length(1.0) * top
		_yaw += (k.call(KEY_Q) - k.call(KEY_E)) * delta * 1.8
		_pitch = clampf(_pitch + (k.call(KEY_UP) - k.call(KEY_DOWN)) * delta, -0.6, 0.9)
		_want_ads = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or k.call(KEY_F) > 0.0
	var bas := Basis(Vector3.UP, _yaw)
	_vel = _vel.move_toward(bas * Vector3(_wish.x, 0.0, -_wish.y), delta * 22.0)
	man.global_position += _vel * delta
	man.rotation.y = _yaw
	_ads = move_toward(_ads, 1.0 if _want_ads else 0.0, delta * 6.0)
	var l: Vector3 = bas.inverse() * _vel
	man.in_move = Vector2(l.x, -l.z)
	man.in_crouch = _crouch or _prone
	man.in_prone = _prone
	man.in_pitch = _pitch
	man.in_ads = _ads
	man.in_ready = 0.0 if l.length() > 5.0 else 1.0
	man.in_mount = _prone and _want_ads
	man.in_physical = not _stiff
	if _stiff:
		man.weight.still()
	man.animate(delta)

func _process(_delta: float) -> void:
	var mid: Vector3 = man.global_position + Vector3(0.0, 0.3 if _prone else 1.05, 0.0)
	if not _pinned:
		cam.global_position = mid + Vector3(cos(_orbit.x) * cos(_orbit.y), sin(_orbit.y),
			sin(_orbit.x) * cos(_orbit.y)) * _dist
		cam.look_at(mid)
	if _auto == "":
		_label.text = "WASD move   SHIFT run   Q/E turn   UP/DOWN look   C crouch   Z prone   F or right mouse aim   G weapon (%s)\nB ball at his head   N ball at his shoulder   V swing the bag   T slow motion   H weight and physics off/on   R back to the middle   left mouse orbit, wheel zoom\npelvis %s   chest %s   rig: chest %.1f deg, head %.1f deg" % [
			GUNS[_gun] if GUNS[_gun] != "" else "none", str(man.weight.pelvis.snapped(Vector3.ONE * 0.001)),
			str(man.weight.chest.snapped(Vector3.ONE * 0.01)), _off(true), _off(false)]

# ------------------------------------------------------------- by itself

var _pinned := false
var _bad: Array = []

func _off(of_chest: bool) -> float:
	if not is_instance_valid(man.rig):
		return 0.0
	return rad_to_deg(Pilot.BodyRig._angle(man.rig.chest_off if of_chest else man.rig.head_off))

func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## (Drawn here and now: a window that is out of sight, or none at all, draws
## nothing by itself, and this waited for it for ever.)
func _shot(dir: String, nm: String) -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad.append(what)

## Stood at `at`, still, whatever he was doing.
func _set_down(at: Vector3, prone := false, crouch := false) -> void:
	_wish = Vector2.ZERO
	_vel = Vector3.ZERO
	_want_ads = false
	_pitch = 0.0
	_yaw = 0.0
	_prone = prone
	_crouch = crouch
	man.global_position = at
	await _ticks(170)

func _run(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _gaits(dir)
	await _sway(dir)
	await _knocks(dir)
	await _lying(dir)
	for b in _bad:
		print("[bodylab] %s" % b)
	print("[bodylab] RESULT: %s" % ("ok" if _bad.is_empty() else "FAILED"))
	get_tree().quit()

## Under way: what the pelvis, the chest and the head each do, in his own
## frame, and whether a planted foot stays planted.
func _gaits(dir: String) -> void:
	var stiff_slide := 0.0
	for c in [["run, stiff", 6.4, false, false, false], ["walk", 1.8, false, false, false], ["walk, sights up", 1.6, false, false, true],
			["run", 6.4, false, false, false], ["crouched", 1.6, false, true, false],
			["crawl", 0.95, true, false, false], ["crawl, sights up", 0.6, true, false, true]]:
		var nm: String = c[0]
		_stiff = nm.ends_with("stiff")
		await _set_down(Vector3(8.0, 0.0, 8.0), c[2], c[3])
		_want_ads = c[4]
		_wish = Vector2(0.0, c[1])
		await _ticks(150)
		var lo: Array = [Vector3.ONE * 99.0, Vector3.ONE * 99.0, Vector3.ONE * 99.0]
		var hi: Array = [Vector3.ONE * -99.0, Vector3.ONE * -99.0, Vector3.ONE * -99.0]
		var roll := [Vector2(9, -9), Vector2(9, -9), Vector2(9, -9)]
		var slip := 0.0
		var planted := 0
		var d_was := [false, false]
		var f_was: Array = [man.foot_l.global_position, man.foot_r.global_position]
		for i in 240:
			await get_tree().physics_frame
			if man.global_position.z < -14.0:
				man.global_position.z += 16.0
				f_was = [man.foot_l.global_position, man.foot_r.global_position]
				continue
			var inv: Transform3D = man.global_transform.affine_inverse()
			var xs: Array = [inv * man.hips.global_transform, inv * man.torso.global_transform * Transform3D(Basis(), Vector3(0, 0.4, 0)),
				inv * man.head.global_transform]
			for j in 3:
				var x: Transform3D = xs[j]
				lo[j] = (lo[j] as Vector3).min(x.origin)
				hi[j] = (hi[j] as Vector3).max(x.origin)
				var rl: float = x.basis.orthonormalized().x.y
				roll[j] = Vector2(minf(roll[j].x, rl), maxf(roll[j].y, rl))
			var feet: Array = [man.foot_l.global_position, man.foot_r.global_position]
			var down_l: bool = bool(man._was_down[0]) if not _prone else man._crawl_ph < Pilot.CRAWL_PUSH - 0.03 and man._crawl_ph > 0.03
			var down_r: bool = bool(man._was_down[1]) if not _prone else fposmod(man._crawl_ph + 0.5, 1.0) < Pilot.CRAWL_PUSH - 0.03 and fposmod(man._crawl_ph + 0.5, 1.0) > 0.03
			for j in 2:
				# (down now and the tick before: the tick it lands on is mostly swing)
				if [down_l, down_r][j] and d_was[j]:
					var m: Vector3 = (feet[j] as Vector3) - (f_was[j] as Vector3)
					slip += Vector2(m.x, m.z).length()
					planted += 1
			f_was = feet
			d_was = [down_l, down_r]
			if i == 60 or i == 90:
				await _shot(dir, "gait_%s_%d" % [nm.replace(", ", "_").replace(" ", "_"), i])
				# (ticks went by while it was being saved)
				f_was = [man.foot_l.global_position, man.foot_r.global_position]
		var sz: Array = []
		for j in 3:
			sz.append(((hi[j] as Vector3) - (lo[j] as Vector3)) * 100.0)
		var rolls: Array = []
		for j in 3:
			rolls.append(rad_to_deg(roll[j].y - roll[j].x))
		var slide: float = slip / maxf(float(planted), 1.0) * 120.0
		print("[bodylab] %s: pelvis side %.1f up %.1f cm roll %.1f deg; chest side %.1f up %.1f roll %.1f; head side %.1f up %.1f roll %.1f; planted foot slides %.2f m/s" % [
			nm, sz[0].x, sz[0].y, rolls[0], sz[1].x, sz[1].y, rolls[1], sz[2].x, sz[2].y, rolls[2], slide])
		if _stiff:
			stiff_slide = slide
			continue
		_check(sz[0].x > 1.5, "%s: the pelvis does not go over his feet (%.1f cm)" % [nm, sz[0].x])
		_check(sz[0].y > 1.0, "%s: the pelvis does not rise and fall (%.1f cm)" % [nm, sz[0].y])
		_check(rolls[1] > (0.3 if c[4] else 0.5), "%s: nothing gets to the chest (%.1f deg)" % [nm, rolls[1]])
		_check(rolls[1] < rolls[0] + 1.0, "%s: the chest rolls more than the hips" % nm)
		# (a runner's foot is down for a dozen ticks and gives a little: no worse
		# than it was without any of this)
		_check(slide < (stiff_slide + 0.1 if nm == "run" else 0.25), "%s: a planted foot slides %.2f m/s" % [nm, slide])
		if c[4]:
			_check(rolls[2] < 4.0, "%s: his head rolls %.1f deg on the sights" % [nm, rolls[2]])

## Off to one side, stopped, and from side to side as somebody dodging goes: his
## legs do it and his trunk stays over them. (It swung like a mast.)
func _sway(dir: String) -> void:
	for low: bool in [false, true]:
		var nm: String = "sideways, crouched" if low else "sideways"
		await _set_down(Vector3(8.0, 0.0, 8.0), false, low)
		var rest: Vector2 = _aside()
		var most: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		var past := 0.0
		for part in 3:
			for i in [90, 130, 270][part]:
				# (off, then stopped, then a and d by turns)
				_wish.x = [2.0 if low else 3.9, 0.0, (2.0 if low else 3.9) * (1.0 if floori(float(i) / 54.0) % 2 == 0 else -1.0)][part]
				await get_tree().physics_frame
				var now: Vector2 = _aside() - rest
				most[part] = (most[part] as Vector2).max(now.abs())
				if part == 1 and i > 36:
					past = maxf(past, absf(now.x))
			if part == 2:
				await _shot(dir, "sway_%s" % ("low" if low else "up"))
		print("[bodylab] %s: head off by %.1f cm setting out, %.1f stopping (%.1f after the first of it), %.1f dodging; chest over by %.1f, %.1f, %.1f deg" % [
			nm, most[0].x, most[1].x, past, most[2].x, most[0].y, most[1].y, most[2].y])
		_check(most[0].x < 8.0 and most[1].x < 8.0, "%s: his head goes %.1f / %.1f cm" % [nm, most[0].x, most[1].x])
		_check(past < 4.0, "%s: his head is still swinging, by %.1f cm" % [nm, past])
		_check(most[2].x < 14.0, "%s: dodging, his head goes %.1f cm" % [nm, most[2].x])
		_check(maxf(most[0].y, most[1].y) < 6.0 and most[2].y < 9.0, "%s: his chest goes over by %.1f / %.1f / %.1f deg" % [
			nm, most[0].y, most[1].y, most[2].y])
	_wish = Vector2.ZERO

## How far to one side of him the top of his head is, in centimetres, and how far
## over his chest, in degrees.
func _aside() -> Vector2:
	var inv: Transform3D = man.global_transform.affine_inverse()
	var hd: Vector3 = inv * (man.head.global_transform * Vector3(0.0, 0.12, 0.0))
	var up: Vector3 = (inv * man.torso.global_transform).basis.y
	return Vector2(hd.x * 100.0, rad_to_deg(atan2(-up.x, up.y)))

## Things meeting his head and his shoulder. Each has to move him, the part it
## met first and what that is fixed to after it, and he has to come back.
func _knocks(dir: String) -> void:
	# walked into: a beam at his forehead
	await _set_down(Vector3(0.0, 0.0, -2.2))
	print("[bodylab] standing still: chest %.2f deg off the pose, head %.2f" % [_off(true), _off(false)])
	_check(_off(true) < 1.0 and _off(false) < 1.0, "standing still he is not where he is posed")
	_wish = Vector2(0.0, 1.4)
	var r: Vector2 = await _peak(150, dir, "beam")
	_check(r.y > 4.0, "a beam in the face moved his head %.1f deg" % r.y)
	_check(r.x > 0.4, "a beam in the face did not get to his chest (%.1f deg)" % r.x)
	await _settled("the beam")
	# a ball at his head, and one at his shoulder
	for c in [["ball_head", false, false], ["ball_shoulder", true, false], ["ball_head_crouched", false, true]]:
		await _set_down(Vector3(8.0, 0.0, 8.0), false, c[2])
		var at: Vector3 = man.torso.global_transform * Vector3(0.22, 0.44, 0.0) if c[1] \
			else man.head.global_transform * Vector3(0, 0.13, 0)
		_throw(at)
		var p: Vector2 = await _peak(90, dir, c[0])
		_check(maxf(p.x, p.y) > 1.2, "%s: moved him %.1f / %.1f deg" % [c[0], p.x, p.y])
		await _settled(c[0])
	# the bag, swung into his shoulder: it has to feel him too
	await _set_down(Vector3(-3.45, 0.0, 0.0))
	bag.linear_velocity = Vector3.ZERO
	bag.apply_central_impulse(Vector3(-60.0, 0.0, 0.0))
	var b: Vector2 = await _peak(260, dir, "bag")
	_check(b.x > 2.0, "the bag turned his chest %.1f deg" % b.x)

func _peak(n: int, dir: String, nm: String) -> Vector2:
	var top := Vector2.ZERO
	var shot := false
	var was := 0.0
	for i in n:
		await get_tree().physics_frame
		var now := Vector2(_off(true), _off(false))
		top = top.max(now)
		# a picture as it is at its worst
		if not shot and now.length() > 4.0 and now.length() < was:
			shot = true
			await _shot(dir, "knock_" + nm)
		was = now.length()
	print("[bodylab] %s: chest %.1f deg, head %.1f deg at the most" % [nm, top.x, top.y])
	_check(top.is_finite() and top.x < 70.0 and top.y < 90.0, "%s: thrown about" % nm)
	return top

func _settled(nm: String) -> void:
	_wish = Vector2.ZERO
	# back out of the way of it, and be still
	await _set_down(Vector3(8.0, 0.0, 8.0), _prone, _crouch)
	_check(_off(true) < 1.5 and _off(false) < 1.5, "after %s he has not settled: %.1f / %.1f deg" % [nm, _off(true), _off(false)])

## Lying behind each long weapon: the eyepiece at the eye, the drawn head
## there too, through a crawl and a knock on the head.
func _lying(dir: String) -> void:
	for gi in 3:
		_arm(gi)
		await _set_down(Vector3(8.0, 0.0, 8.0), true)
		_want_ads = true
		for p in [-0.1, 0.0, 0.3]:
			_pitch = p
			await _ticks(120)
			_line("%s lying, looking %+.1f" % [GUNS[gi], p])
			await _shot(dir, "lie_%s_%+.1f" % [GUNS[gi], p])
		_pitch = 0.0
		_wish = Vector2(0.0, 0.5)
		for i in 5:
			await _ticks(25)
			_line("%s crawling on the sights" % GUNS[gi])
		_wish = Vector2.ZERO
		await _ticks(100)
		_throw(man.head.global_transform * Vector3(0, 0.12, 0), Vector3(1.4, 0.9, -0.8), 7.0)
		var pk: Vector2 = await _peak(80, dir, "lie_%s" % GUNS[gi])
		_check(pk.y > 1.0, "lying: a ball at his head moved it %.1f deg" % pk.y)
		_line("%s after a knock on the head" % GUNS[gi])
	# under a bar that is lower than his head
	_arm(0)
	await _set_down(Vector3(4.0, 0.0, -1.4), true)
	_wish = Vector2(0.0, 0.8)
	var lp: Vector2 = await _peak(170, dir, "lie_bar")
	_check(lp.y > 2.0, "crawling into a bar moved his head %.1f deg" % lp.y)
	_arm(0)

func _line(what: String) -> void:
	var g: Dictionary = man.gun
	var gx: Transform3D = man.weapon_mount.transform * man.gun_node.transform
	var look := Basis(Vector3.RIGHT, _pitch)
	var sight: Vector3 = look.inverse() * (gx * Vector3(0.0, float(g["sight"]), 0.0) - man._eye_s)
	var off: float = Vector2(sight.x, sight.y).length()
	var he: float = man._lie_seen.distance_to(man._eye_s)
	print("[bodylab] %s: sights %.1f mm off the line of sight, drawn eye %.1f cm from the eye, eye %.2f m up" % [
		what, off * 1000.0, he * 100.0, man._eye_s.y * man.scale.y])
	_check(off < 0.006, "%s: sights %.1f mm off" % [what, off * 1000.0])
	_check(he < 0.06, "%s: his head is %.1f cm from his eye" % [what, he * 100.0])
