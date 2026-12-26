class_name ZombieTests
extends TestSuite
## ZOMBIE SURVIVAL, headless: how the dead look and move, where they are,
## what they notice, the loot, and a life ending and the next beginning.
##
## godot --headless --path . -- --preset=zombies:foot --zombietest
## Command-line tests: see `TestHarness`.

func parse_arg(a: String) -> bool:
	if a == "--zombietest":
		_zt = true
		return true
	if a == "--survivalcheck":
		_sc = true
		return true
	if a.begins_with("--goreshot="):
		_gs = a.substr(11)
		return true
	if a.begins_with("--bodyshot="):
		_bs = a.substr(11)
		return true
	if a.begins_with("--organshot="):
		_os = a.substr(12)
		return true
	if a.begins_with("--driveshot="):
		_ds = a.substr(12)
		return true
	if a.begins_with("--skinshot="):
		_ss = a.substr(11)
		return true
	if a.begins_with("--skinperf="):
		_sp = int(a.substr(11))
		return true
	if a == "--noskin":
		Pilot.skinning = false
		return true
	if a.begins_with("--faceshot="):
		_fs = a.substr(11)
		return true
	if a.begins_with("--woundshot="):
		_ws = a.substr(12)
		return true
	if a.begins_with("--siteshot="):
		_sts = a.substr(11)
		world.street_fight.skip_deploy = true
		return true
	if a.begins_with("--rangebodies="):
		_rb = a.substr(14)
		return true
	if a == "--rangepop":
		_rp = true
		return true
	if a == "--cqbdie":
		_cd = true
		return true
	if a.begins_with("--scopehit="):
		_sch = a.substr(11)
		return true
	if a.begins_with("--pistolshot="):
		_pss = a.substr(13)
		return true
	if a == "--leavecar":
		_lvc = true
		return true
	if a.begins_with("--carsync="):
		_csy = a.substr(10)
		return true
	if a.begins_with("--carwreck="):
		_cwr = a.substr(11)
		return true
	if a.begins_with("--carparts="):
		_crs = a.substr(11)
		return true
	if a.begins_with("--chargetest="):
		_cht = a.substr(13)
		return true
	if a.begins_with("--clothshot="):
		_cls = a.substr(12)
		return true
	if a.begins_with("--flashshot="):
		_fls = a.substr(12)
		return true
	if a.begins_with("--shotshot="):
		_shs = a.substr(11)
		return true
	if a.begins_with("--charshot="):
		_cs = a.substr(11)
		return true
	if a.begins_with("--zombienet="):
		_zn = a.substr(12)
		return true
	return false

#region --goreshot
## The dead up close, and shot apart: --preset=zombies:foot --goreshot=DIR
## (windowed). Five of them stood in a row in front of the camera,
## photographed; then an arm shot off one, a head off another, rounds into
## the rest, and photographed again.
var _gs := ""

func tick_gore_shot() -> void:
	if _gs == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _gs
	_gs = ""
	_gore_run(dir)

func _photo(dir: String, nm: String, eye: Vector3, look: Vector3) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.near = 0.05
	cam.fov = 60.0
	cam.global_transform = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
	cam.make_current()
	for i in 20:
		await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])
	cam.queue_free()

## A camera at `eye` until every one of `figs` is drawn as his sculpted
## body (or 300 frames).
func _sculpted(figs: Array, eye: Vector3, at: Vector3) -> void:
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_transform = Transform3D(Basis.looking_at(at - eye, Vector3.UP), eye)
	cam.make_current()
	for i in 300:
		await world.get_tree().process_frame
		var all_on := true
		for f in figs:
			if is_instance_valid(f) and not (f as Pilot)._skinned:
				all_on = false
		if all_on:
			print("[body] sculpted after %d frames" % i)
			break
	for f in figs:
		var p: Pilot = f
		if is_instance_valid(p) and not p._skinned:
			print("[body] not sculpted: task %d, skel %s, look %d keys, near %s, sculpting now %d" % [int(p.sculpting()),
				str(p._skel), p.civilian_look.size(), str(p._skin_near()), Errand.under_way(&"body")])
	cam.queue_free()

func _gore_run(dir: String) -> void:
	var land: ZombieLand = world.zombie_land
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	for i in 30:
		await world.get_tree().physics_frame
	land.set_process(false)
	for z in land.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	land.zombies.clear()
	var w: Vector3 = world.walker.global_position
	var fwd := Vector3(0, 0, -1)
	var side := Vector3(1, 0, 0)
	var row: Array = []
	for i in 5:
		var at: Vector3 = w + fwd * 4.0 + side * (float(i) - 2.0) * 1.1
		at.y = Sim.height_at(at.x, at.z)
		var z: Zombie = land._spawn(land.cell_of(at), at, Zombie.roll(1000 + i * 7919))
		z.yaw = 0.0
		z.set_process(false)
		z.health = 400.0
		row.append(z)
	for i in 30:
		await world.get_tree().physics_frame
	var eye: Vector3 = w + Vector3(0, 1.6, 0) + fwd * 0.5
	await _photo(dir, "gore_row", eye, w + fwd * 4.0 + Vector3(0, 1.1, 0))
	var bad: Array = []
	# the worst of them up close, sculpted: the ribs through his side, the
	# gut, the jaw -- holes in him, and what is in him there
	var rl: Dictionary = Zombie.roll(424242)
	rl["ribs"] = true
	rl["guts"] = true
	rl["torn_jaw"] = true
	var zat: Vector3 = w + fwd * 2.2 + side * 3.5
	zat.y = Sim.height_at(zat.x, zat.z)
	var zr: Zombie = land._spawn(land.cell_of(zat), zat, rl)
	zr.yaw = 0.0
	zr.set_process(false)
	zr.set_physics_process(false)
	zr.health = 400.0
	zr.body.pose_idle()
	var zc: Vector3 = zr.body.torso.to_global(Vector3(0, 0.25, 0))
	await _sculpted([zr.body], zc + Vector3(0, 0.1, -1.4), zc)
	for i in 10:
		await world.get_tree().process_frame
	print("[gore] the worst one: %d holes, insides %s, damage at %s" % [zr.body.holes.size(), str(zr.body.insides.keys()),
		str(zr.body.inner_damage.keys())])
	if zr.body.insides.is_empty():
		bad.append("the ribs and the gut through holes in him, but his insides not in him")
	# from in front of him, whichever way he faces (his front is his -Z)
	var fz: Vector3 = -zr.body.torso.global_basis.z.normalized()
	var rz: Vector3 = zr.body.torso.global_basis.x.normalized()
	await _photo(dir, "gore_ribs", zc + fz * 0.8 + rz * 0.6 + Vector3(0, 0.05, 0), zc)
	await _photo(dir, "gore_ribs_other", zc + fz * 0.8 - rz * 0.6 + Vector3(0, 0.05, 0), zc)
	var hz: Vector3 = zr.body.head.to_global(Vector3(0, 0.07, 0))
	await _photo(dir, "gore_jaw", hz + fz * 0.75 + rz * 0.15, hz)
	zr.queue_free()
	# an arm off the first; the head off the second; the rest shot through
	var z0: Zombie = row[0]
	var arm: Vector3 = z0.body.fore_r.global_position + Vector3(0, -0.12, 0)
	var out_x: Vector3 = z0.body.global_basis.x.normalized()
	for k in 3:
		z0.bullet_hit(arm + out_x * 2.0, arm - out_x * 0.02)
		z0.take_hit(30.0, world.walker)
	if not z0.body.lost.has("fore_r"):
		bad.append("an arm shot three times stayed on (" + z0.body.last_part + ")")
	var z1: Zombie = row[1]
	z1.health = 50.0
	var hd: Vector3 = z1.body.head.global_position + Vector3(0, 0.12, 0)
	z1.bullet_hit(hd + Vector3(0, 0, 2.0), hd - Vector3(0, 0, 2.0))
	var had_head: bool = not z1.body.lost.has("head")
	z1.take_hit(90.0, world.walker)
	print("[gore] head shot: %s" % ("off" if had_head and not is_instance_valid(z1) or (is_instance_valid(z1) and z1.body.lost.has("head")) else "on"))
	for i in range(2, 5):
		var zz: Zombie = row[i]
		var c: Vector3 = zz.body.torso.global_position + Vector3(0, 0.25, 0)
		for k in 3:
			zz.bullet_hit(c + Vector3(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1), 2.0), c - Vector3(0, 0, 2.0))
			zz.take_hit(25.0, world.walker)
	for i in 12:
		await world.get_tree().process_frame
	await _photo(dir, "gore_hit", eye, w + fwd * 4.0 + Vector3(0, 1.1, 0))
	for i in 90:
		await world.get_tree().physics_frame
	await _photo(dir, "gore_after", eye, w + fwd * 4.0 + Vector3(0, 0.6, 0))
	print("[gore] an arm off: %s" % ("yes" if z0.body.lost.has("fore_r") else "no"))
	print("[gore] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --bodyshot
## The figures close to: a soldier, a man and a woman of the dead, front on,
## three-quarters and the face. --preset=zombies:foot --bodyshot=DIR (windowed)
var _bs := ""

func tick_body_shot() -> void:
	if _bs == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _bs
	_bs = ""
	_body_run(dir)

func _body_run(dir: String) -> void:
	var land: ZombieLand = world.zombie_land
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	for i in 20:
		await world.get_tree().physics_frame
	land.set_process(false)
	for z in land.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	land.zombies.clear()
	var w: Vector3 = world.walker.global_position + Vector3(0, 0, -30)
	w.y = Sim.height_at(w.x, w.z)
	var figs: Array = []
	var sol := Pilot.new()
	world.add_child(sol)
	sol.build()
	sol.global_position = w + Vector3(-1.2, 0, 0)
	sol.pose_idle()
	figs.append(sol)
	# lean, heavy, strong, and a woman
	var builds: Array = [[0.0, 0.2, false, 1.02], [1.0, 0.3, false, 0.97], [0.15, 1.0, false, 1.04], [0.35, 0.3, true, 0.95]]
	for i in builds.size():
		var look: Dictionary = Zombie.roll(31 + i * 17)
		look["fat"] = builds[i][0]
		look["mus"] = builds[i][1]
		look["female"] = builds[i][2]
		look["height"] = builds[i][3]
		look["bulk"] = 1.0
		look["lost"] = []
		look["ribs"] = false
		look["guts"] = false
		look["torn_jaw"] = false
		look["wounds"] = 1
		var f := Pilot.new()
		world.add_child(f)
		f.build_civilian(look)
		f.global_position = w + Vector3(float(i) * 1.0, 0, 0)
		f.pose_idle()
		figs.append(f)
	var mid: Vector3 = w + Vector3(0.9, 1.0, 0)
	await _sculpted(figs, mid + Vector3(0, 0.2, -4.6), mid)
	await _photo(dir, "body_front", mid + Vector3(0, 0.2, -4.6), mid)
	await _photo(dir, "body_three_q", mid + Vector3(2.4, 0.4, -2.6), mid)
	await _photo(dir, "body_back", mid + Vector3(-0.5, 0.4, 3.4), mid)
	for i in figs.size():
		var hd: Vector3 = (figs[i] as Pilot).head.global_position + Vector3(0, 0.11, 0)
		await _photo(dir, "face_%d" % i, hd + Vector3(0.18, 0.03, -0.5), hd)
	# and the living, in all their kinds: every trait somewhere in the row
	for fg in figs:
		(fg as Node).queue_free()
	var people: Array = [
		{"top": "suit", "tie": true, "hunch": 0.9, "beard": "full", "hair_style": "balding", "glasses": true,
			"watch": true, "rings": 2, "shoes": "dress", "fat": 0.8},
		{"female": true, "top": "dress", "hair_style": "long", "necklace": true, "earrings": true,
			"leg_r": "metal", "shoes": "dress", "fat": 0.1},
		{"top": "hoodie", "bottom": "jeans", "hat": "cap", "beard": "goatee", "arm_l": "mech",
			"leg_l": "peg", "mus": 0.9},
		{"top": "tank", "bottom": "shorts", "hair_style": "mohawk", "beard": "handlebar", "arm_r": "hook",
			"holster": true, "mus": 1.0, "fat": 0.0},
		{"female": true, "top": "jacket", "bottom": "skirt", "hair_style": "ponytail", "hat": "beanie",
			"shoes": "boots", "fat": 0.6},
		{"top": "tee", "hair_style": "afro", "beard": "stubble", "arm_l": "no_hand", "shoes": "trainers",
			"skin": Look.SKINS[5]},
	]
	var row: Array = []
	for i in people.size():
		var lk: Dictionary = Look.random(900 + i * 7)
		lk.merge(people[i], true)
		var p := Pilot.new()
		world.add_child(p)
		p.build_civilian(lk)
		p.global_position = w + Vector3(float(i) * 1.0 - 1.6, 0, 0)
		p.pose_idle()
		row.append(p)
	await _sculpted(row, mid + Vector3(0, 0.2, -5.4), mid)
	await _photo(dir, "people_front", mid + Vector3(0, 0.2, -5.4), mid)
	await _photo(dir, "people_three_q", mid + Vector3(3.0, 0.5, -3.6), mid)
	for i in row.size():
		var hd2: Vector3 = (row[i] as Pilot).head.global_position + Vector3(0, 0.11, 0)
		await _photo(dir, "pface_%d" % i, hd2 + Vector3(0.2, 0.03, -0.55), hd2)
	print("[body] RESULT: ok")
	world.get_tree().quit()
#endregion

#region --organshot
## Rounds through a man, by what is inside him (`Organs`): through the head
## into the brain, the chest into the heart and lungs, the belly into the
## gut, the thigh into the bone -- each named, each as hard as it should be
## against the others -- and the bullet camera's picture of one
## (`WoundView`): --preset=zombies:foot --organshot=DIR (windowed).
var _os := ""

func tick_organ_shot() -> void:
	if _os == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _os
	_os = ""
	_organ_run(dir)

func _organ_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	for i in 20:
		await world.get_tree().physics_frame
	world.zombie_land.set_process(false)
	var w: Vector3 = world.walker.global_position + Vector3(0, 0, -30)
	w.y = Sim.height_at(w.x, w.z)
	var fig := Pilot.new()
	world.add_child(fig)
	fig.build_civilian(Look.random(77))
	fig.global_position = w
	fig.pose_idle()
	await world.get_tree().process_frame
	var bad: Array = []
	# he faces -Z: shots come from in front of him, along +Z
	var shots: Array = [
		["head", fig.head.to_global(Vector3(0, 0.15, 0)), ["brain"]],
		["chest", fig.torso.to_global(Vector3(-0.03, 0.32, 0)), ["heart"]],
		["right chest", fig.torso.to_global(Vector3(0.08, 0.36, 0)), ["right lung"]],
		["belly", fig.hips.to_global(Vector3(0.0, 0.09, 0)), ["small intestine"]],
		["thigh", fig.leg_r.to_global(Vector3(0, -0.22, 0)), ["right femur"]],
		["neck", fig.torso.to_global(Vector3(0, 0.52, 0)), ["trachea", "spinal cord (neck)"]],
		["eye", fig.head.to_global(Vector3(0.031, 0.107, 0)), ["right eye", "brain"]],
		["shin", fig.shin_l.to_global(Vector3(0, -0.2, 0)), ["left tibia"]],
	]
	var ks: Dictionary = {}
	for sh in shots:
		var at: Vector3 = sh[1]
		var r: Vector2 = fig.bullet_hit(at + Vector3(0, 0, -3.0), at + Vector3(0, 0, 1.0))
		var names: Array = []
		for p in fig.last_path:
			names.append(String(p[0]))
		ks[sh[0]] = r.x
		print("[organ] %-12s k %.2f  part %-8s through %s" % [sh[0], r.x, fig.last_part, ", ".join(names)])
		for want in sh[2]:
			var found := false
			for nm in names:
				if String(nm).begins_with(want):
					found = true
			if not found:
				bad.append("%s did not go through the %s" % [sh[0], want])
	if not (ks["head"] > ks["chest"] and ks["chest"] > ks["right chest"] and ks["right chest"] > ks["thigh"]):
		bad.append("not brain > heart > lung > thigh")
	# the same chest round from the side: both lungs, or one and the heart
	var c2: Vector3 = fig.torso.to_global(Vector3(0, 0.33, -0.02))
	fig.bullet_hit(c2 + Vector3(-3, 0, 0), c2 + Vector3(1, 0, 0))
	var through: int = fig.last_path.size()
	var side_names: Array = []
	for p in Organs.merged(fig.last_path):
		side_names.append(String(p[0]))
	print("[organ] side chest: %d things in its way: %s" % [through, ", ".join(side_names)])
	# from behind, low on the back beside the spine: the kidney; and in the
	# middle of the back, the spine
	var kb: Vector3 = fig.torso.to_global(Vector3(0.062, 0.088, 0))
	fig.bullet_hit(kb + Vector3(0, 0, 3.0), kb + Vector3(0, 0, -1.0))
	var kn: Array = []
	for p in Organs.merged(fig.last_path):
		kn.append(String(p[0]))
	print("[organ] back       through %s" % ", ".join(kn))
	if not ", ".join(kn).contains("kidney"):
		bad.append("a round into the small of his back beside the spine missed the kidney")
	var sb: Vector3 = fig.torso.to_global(Vector3(0, 0.30, 0))
	fig.bullet_hit(sb + Vector3(0, 0, 3.0), sb + Vector3(0, 0, -1.0))
	var sn: Array = []
	for p in Organs.merged(fig.last_path):
		sn.append(String(p[0]))
	print("[organ] spine      through %s" % ", ".join(sn))
	if not (", ".join(sn).contains(" vertebra") and ", ".join(sn).contains("spinal cord")):
		bad.append("a round into the middle of his back missed the spine")
	# the ribs: a chest round from the side mostly meets one
	var ribs := 0
	for i in 10:
		var rp: Vector3 = fig.torso.to_global(Vector3(0, 0.18 + 0.02 * float(i), -0.02))
		fig.bullet_hit(rp + Vector3(-3, 0, 0), rp + Vector3(1, 0, 0))
		for p in fig.last_path:
			if String(p[0]).contains(" rib "):
				ribs += 1
				break
	print("[organ] ribs met by %d of 10 rounds through the side of the chest" % ribs)
	if ribs < 3:
		bad.append("the ribs are hardly there")
	if through < 3:
		bad.append("a round through his chest from the side meets fewer than three things")
	# the picture: the heart shot, from beside the line it took
	fig.bullet_hit(shots[1][1] + Vector3(0, 0, -3.0), shots[1][1] + Vector3(0, 0, 1.0))
	var v := WoundView.show_hit(world, fig, ks["chest"])
	if v == null:
		bad.append("no X-ray of the wound")
	else:
		v.reveal()
	var mid: Vector3 = fig.torso.to_global(Vector3(0, 0.3, 0))
	await _photo(dir, "xray_heart", mid + Vector3(0.9, 0.25, -0.9), mid)
	if is_instance_valid(v):
		v.queue_free()
	fig.bullet_hit(shots[0][1] + Vector3(0, 0, -3.0), shots[0][1] + Vector3(0, 0, 1.0))
	v = WoundView.show_hit(world, fig, ks["head"])
	v.reveal()
	var hd: Vector3 = fig.head.to_global(Vector3(0, 0.12, 0))
	await _photo(dir, "xray_head", hd + Vector3(0.55, 0.1, -0.5), hd)
	if is_instance_valid(v):
		v.queue_free()
	# what he is built of, drawn: his skin off -- with every round above
	# through him, heavy, and what each broke and tore
	for sh in shots:
		var at2: Vector3 = sh[1]
		fig.bullet_hit(at2 + Vector3(0, 0, -3.0), at2 + Vector3(0, 0, 1.0))
		Insides.damage(fig, fig.last_path, 260.0)
	var sx2: Vector3 = fig.torso.to_global(Vector3(0, 0.27, -0.02))
	fig.bullet_hit(sx2 + Vector3(-3, 0, 0), sx2 + Vector3(1, 0, 0))
	Insides.damage(fig, fig.last_path, 300.0)
	var dn := 0
	for k2 in fig.inner_damage:
		dn += (fig.inner_damage[k2] as Array).size()
	print("[organ] damage inside him: %d things, at %s" % [dn, str(fig.inner_damage.keys())])
	if dn < 8:
		bad.append("the rounds through him left little inside him")
	Insides.give(fig, true)
	fig.visible = true
	for mi in fig.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) != "Inside":
			(mi as MeshInstance3D).visible = false
	for d2 in fig.find_children("*", "Decal", true, false):
		(d2 as Decal).visible = false
	var ch: Vector3 = fig.torso.to_global(Vector3(0, 0.25, 0))
	await _photo(dir, "insides_front", ch + Vector3(0.0, 0.1, -1.5), ch)
	await _photo(dir, "insides_side", ch + Vector3(1.3, 0.2, -0.5), ch)
	await _photo(dir, "insides_back", ch + Vector3(0.3, 0.1, 1.5), ch)
	var th: Vector3 = fig.leg_r.to_global(Vector3(0, -0.22, 0))
	await _photo(dir, "insides_femur", th + Vector3(0.25, 0.05, -0.45), th)
	var hd2: Vector3 = fig.head.to_global(Vector3(0, 0.13, 0))
	await _photo(dir, "insides_skull", hd2 + Vector3(0.15, 0.05, -0.4), hd2)
	# the bullet camera riding a round on through him, slowed right down: the
	# chase camera itself, a few frames along the way
	for mi in fig.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visible = String(mi.name) != "Inside"
	fig.bullet_hit(shots[1][1] + Vector3(0, 0, -3.0), shots[1][1] + Vector3(0, 0, 1.0))
	var rv := WoundView.show_hit(world, fig, ks["chest"])
	world.cam.make_current()
	rv.ride_on(world.cam)
	var t0: int = Time.get_ticks_msec()
	var shots_n := 0
	var rode := false
	while Time.get_ticks_msec() - t0 < 9000:
		await world.get_tree().process_frame
		var el: int = Time.get_ticks_msec() - t0
		if world.cam.weapon_cam != null:
			rode = true
		if shots_n < 4 and el > 500 + shots_n * 900:
			await RenderingServer.frame_post_draw
			world.get_viewport().get_texture().get_image().save_png("%s/ride_%d.png" % [dir, shots_n])
			shots_n += 1
		if not is_instance_valid(rv):
			break
	var took: float = float(Time.get_ticks_msec() - t0) * 0.001
	print("[organ] ride through him: rode %s, over in %.1f s" % [str(rode), took])
	if not rode:
		bad.append("the camera did not ride the round through him")
	if took < 1.5:
		bad.append("the ride through him was over too fast to see")
	print("[organ] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --driveshot
## The player at the wheel, seen from outside: his own figure (`Look.mine`)
## in the seat, his hands round the wheel and over to the lever when he
## changes gear -- --preset=zombies:foot --driveshot=DIR (windowed).
var _ds := ""

func tick_drive_shot() -> void:
	if _ds == "" or not is_instance_valid(world.tank) or not world.running:
		return
	var dir: String = _ds
	_ds = ""
	_drive_run(dir)

func _drive_run(dir: String) -> void:
	for i in 90:
		await world.get_tree().physics_frame
	var t: Tank = world.tank
	world.zombie_land.set_process(false)
	t.gunner = false
	var bad: Array = []
	t.in_steer = 0.7
	for i in 30:
		await world.get_tree().physics_frame
	var me: Pilot = t.car_guns._me
	if me == null or not is_instance_valid(me) or not me.visible:
		bad.append("not himself at the wheel")
	else:
		var tg: Array = (t.cockpit as CarCockpit).hand_targets()
		for h in 2:
			var hd: Dictionary = me._hand_l if h == 0 else me._hand_r
			var palm: Vector3 = (hd["palm"] as Node3D).global_position
			var g: Vector3 = t.global_transform * (tg[h] as Vector3)
			print("[drive] %s hand %.3f m from its grip" % ["left" if h == 0 else "right", palm.distance_to(g)])
			if palm.distance_to(g) > 0.08:
				bad.append("a hand off the wheel")
	var eye: Vector3 = t.global_transform * Vector3(-1.6, 1.3, -0.6)
	var at: Vector3 = t.global_transform * Vector3(-0.3, 0.9, -0.3)
	await _photo(dir, "drive_side", eye, at)
	await _photo(dir, "drive_front", t.global_transform * Vector3(-0.5, 1.3, -2.4), at)
	t.in_steer = 0.0
	t.gear = 2 if t.gear != 2 else 3
	for i in 6:
		await world.get_tree().physics_frame
	await _photo(dir, "drive_shift", t.global_transform * Vector3(0.2, 1.5, -1.6), t.global_transform * Vector3(-0.1, 0.8, 0.0))
	# from his own eyes, in the seat
	t.gunner = true
	t.cam.make_current()
	for i in 30:
		await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png("%s/drive_first.png" % dir)
	if me != null and is_instance_valid(me):
		var eye_d: float = me.head.global_position.distance_to(t.cam.global_position)
		print("[drive] first person: his head %.2f m from the camera, figure shown %s" % [eye_d, str(me.visible)])
	print("[drive] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --skinshot
## Men in bent poses -- walking, crouched, sitting, an arm up -- to see the
## joints: --preset=zombies:foot --skinshot=DIR (windowed); with --noskin,
## the same as separate parts.
var _ss := ""

func tick_skin_shot() -> void:
	if _ss == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _ss
	_ss = ""
	_skin_run(dir)

func _skin_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	for i in 20:
		await world.get_tree().physics_frame
	world.zombie_land.set_process(false)
	for z in world.zombie_land.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	var w: Vector3 = world.walker.global_position + Vector3(0, 0, -30)
	w.y = Sim.height_at(w.x, w.z)
	var figs: Array = []
	for i in 4:
		var lk: Dictionary = Look.random(500 + i * 11)
		lk.merge({"top": ["tee", "tank", "hoodie", "shirt"][i], "bottom": ["jeans", "shorts", "trousers", "jeans"][i],
			"hat": "none", "dead": false}, true)
		var f := Pilot.new()
		world.add_child(f)
		f.build_civilian(lk)
		f.global_position = w + Vector3(float(i) * 1.1 - 1.6, 0, 0)
		figs.append(f)
	var bad: Array = []
	for i in 4:
		(figs[0] as Pilot).pose_walk(0.3)
		(figs[1] as Pilot).pose_crouch(0.0, false)
		(figs[2] as Pilot).pose_seated()
		var p3: Pilot = figs[3]
		p3.pose_idle()
		p3._rot(p3.arm_r, 0.4, 0.0, -2.4)
		p3._rot(p3.fore_r, 1.4, 0.0, 0.0)
		p3._rot(p3.arm_l, 1.2, 0.0, 0.3)
		p3._rot(p3.fore_l, 1.6, 0.0, 0.0)
		await world.get_tree().process_frame
	var mid: Vector3 = w + Vector3(0, 0.9, 0)
	# up close, and the time it takes to work out their parts (one a frame)
	var near_cam := Camera3D.new()
	world.add_child(near_cam)
	near_cam.global_position = mid + Vector3(2.2, 0.5, -3.4)
	near_cam.look_at(mid)
	near_cam.make_current()
	var frames := 0
	while frames < 240:
		frames += 1
		await world.get_tree().process_frame
		var n_on := 0
		for f in figs:
			if (f as Pilot)._skinned:
				n_on += 1
		if n_on == figs.size():
			break
	print("[skin] all skinned after %d frames" % frames)
	near_cam.queue_free()
	await _photo(dir, "skin_three_q", mid + Vector3(2.2, 0.5, -3.4), mid)
	var skinned := 0
	for f in figs:
		if (f as Pilot)._skinned:
			skinned += 1
	print("[skin] %d of %d drawn skinned up close (skinning %s)" % [skinned, figs.size(), str(Pilot.skinning)])
	if Pilot.skinning and skinned < figs.size():
		bad.append("not all of them skinned up close")
	await _photo(dir, "skin_side", mid + Vector3(4.2, 0.2, 0.0), mid)
	var sh: Vector3 = (figs[3] as Pilot).torso.global_position + Vector3(0, 0.45, 0)
	await _photo(dir, "skin_shoulder", sh + Vector3(0.5, 0.1, -0.9), sh)
	# what it costs: building one, and keeping one posed
	var f0: Pilot = figs[1]
	f0._set_skinned(false)
	BodySkin._parts.clear()
	var tc: int = Time.get_ticks_usec()
	var pl: Array = BodySkin.plan(f0)
	var slow := 0
	for pp in BodySkin.missing(pl):
		var ta: int = Time.get_ticks_usec()
		BodySkin.prepare(pp)
		slow = maxi(slow, Time.get_ticks_usec() - ta)
	var cold: Array = BodySkin.build(f0, pl)
	print("[skin] the slowest part to work out: %.1f ms" % (float(slow) / 1000.0))
	print("[skin] building one, nothing kept: %.1f ms" % (float(Time.get_ticks_usec() - tc) / 1000.0))
	if not cold.is_empty():
		(cold[0] as Node).free()
	var t0: int = Time.get_ticks_usec()
	var made: Array = BodySkin.build(f0)
	var t1: int = Time.get_ticks_usec()
	for i in 100:
		BodySkin.pose(f0, f0._skel, f0._skin_joints)
	var t2: int = Time.get_ticks_usec()
	var nv: int = (made[1] as MeshInstance3D).mesh.surface_get_array_len(0) if not made.is_empty() else 0
	print("[skin] %d vertices in the first surface" % nv)
	print("[skin] building one from kept parts: %.1f ms; posing one: %.0f us a frame" % [float(t1 - t0) / 1000.0, float(t2 - t1) / 100.0])
	if not made.is_empty():
		(made[0] as Node).free()
	# and far off, back to the parts
	var far_cam := Camera3D.new()
	world.add_child(far_cam)
	far_cam.global_position = mid + Vector3(0, 5, -60)
	far_cam.look_at(mid)
	far_cam.make_current()
	for i in 40:
		await world.get_tree().process_frame
	var still := 0
	for f in figs:
		if (f as Pilot)._skinned:
			still += 1
	print("[skin] from 60 m: %d still skinned" % still)
	if still > 0:
		bad.append("still skinned from 60 m")
	print("[skin] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --skinperf
## What a crowd up close costs drawn skinned (`BodySkin`) against drawn as
## parts: N people walking in front of the camera, all within reach of the
## skin, timed over some seconds -- --preset=zombies:foot --skinperf=N
## (windowed), then again with --noskin.
var _sp := 0

func tick_skin_perf() -> void:
	if _sp <= 0 or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var n: int = _sp
	_sp = 0
	_skin_perf_run(n)

func _skin_perf_run(n: int) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	for i in 20:
		await world.get_tree().physics_frame
	world.zombie_land.set_process(false)
	for z in world.zombie_land.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	var w: Vector3 = world.walker.global_position + Vector3(0, 0, -40)
	w.y = Sim.height_at(w.x, w.z)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = w + Vector3(0, 1.7, 14)
	cam.look_at(w + Vector3(0, 1.0, 0))
	cam.make_current()
	var figs: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in n:
		var f := Pilot.new()
		world.add_child(f)
		f.build_civilian(Look.random(1000 + i))
		var a: float = rng.randf_range(-0.7, 0.7)
		var r: float = rng.randf_range(4.0, 22.0)
		f.global_position = Vector3(w.x + sin(a) * r, w.y, w.z + 14.0 - cos(a) * r)
		f.global_position.y = Sim.height_at(f.global_position.x, f.global_position.z)
		f.rotation.y = rng.randf() * TAU
		figs.append(f)
	# walking, every frame, while the skins are worked out
	var t := 0.0
	var settle := 0
	while settle < 600:
		settle += 1
		t += 0.016
		for f in figs:
			(f as Pilot).pose_walk(t + float(f.get_instance_id() % 97) * 0.1)
		await world.get_tree().process_frame
		var on := 0
		for f in figs:
			if (f as Pilot)._skinned:
				on += 1
		if not Pilot.skinning or on == figs.size():
			break
	var skinned := 0
	var tasks := 0
	for f in figs:
		if (f as Pilot)._skinned:
			skinned += 1
		if (f as Pilot).sculpting():
			tasks += 1
	print("[skinperf] sculpting now %d in all, %d of these" % [Errand.under_way(&"body"), tasks])
	var done0: int = Pilot.sculpts_done
	# then timed
	var frames := 0
	var t0: int = Time.get_ticks_usec()
	var proc := 0.0
	var draws := 0.0
	while frames < 400:
		frames += 1
		t += 0.016
		for f in figs:
			(f as Pilot).pose_walk(t + float(f.get_instance_id() % 97) * 0.1)
		await world.get_tree().process_frame
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / float(frames)
	print("[skinperf] %d people, %d skinned (skinning %s), after %d frames: %.2f ms a frame, process %.2f ms, %.0f draw calls" % [
		n, skinned, str(Pilot.skinning), settle, ms, proc / float(frames), draws / float(frames)])
	print("[skinperf] %d sculpts while timed" % (Pilot.sculpts_done - done0))
	print("[skinperf] RESULT: ok")
	world.get_tree().quit()
#endregion

#region --faceshot
## Faces up close on the character screen's stage, front, three-quarter and
## side, for several people: --faceshot=DIR (windowed).
var _fs := ""

func tick_face_shot() -> void:
	if _fs == "" or world.menu == null or not world.menu.is_inside_tree():
		return
	var dir: String = _fs
	_fs = ""
	_face_run(dir)

func _face_run(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 30:
		await world.get_tree().process_frame
	var cs: CharacterScreen = world.menu.open_character()
	cs._drag = true
	cs._face_view = true
	var seeds: Array = [4242, 11, 23, 77, 31]
	for n in seeds.size():
		# the last of them one of the dead
		cs.look = Look.random(int(seeds[n]), n == 4)
		cs.look["hat"] = "none"
		cs.look["glasses"] = false
		cs._dirty = true
		var was: Node = cs._fig
		for i in 240:
			await world.get_tree().process_frame
			if is_instance_valid(cs._fig) and cs._fig != was and cs._fig._skinned:
				break
		if is_instance_valid(cs._fig):
			print("[face] %d: skinned %s, sculpted head parts %d, style %s beard %s" % [n, str(cs._fig._skinned),
				cs._fig._head_sculpt.size(), cs.look["hair_style"], cs.look["beard"]])
			var shown: Array = []
			for c in cs._fig.head.get_children():
				if c is VisualInstance3D and (c as VisualInstance3D).is_visible_in_tree():
					shown.append(String(c.name) + ("*" if c.has_meta("headpart") else ""))
			var ez: Array = []
			for c in cs._fig.head.get_children():
				if c.has_meta("eye_z"):
					ez.append("%.4f" % (c as Node3D).position.z)
			print("[face]    eyes at z %s" % ", ".join(ez))
		for v in 3:
			cs._spin = [0.0, 0.6, PI * 0.5][v]
			cs._frame()
			for i in 6:
				await world.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img: Image = cs._vp.get_texture().get_image()
			img.save_png("%s/face_%d_%d.png" % [dir, n, v])
		# the clothes: the chest and the sleeves, the trousers and the shoes
		if is_instance_valid(cs._fig):
			var hy: float = cs._fig.head.global_position.y
			for v2 in 2:
				cs._spin = 0.0
				cs._focus_xz = Vector2.ZERO
				cs._focus_y = hy - 0.42 if v2 == 0 else 0.25
				cs._dist = 1.0 if v2 == 0 else 1.1
				cs._orbit = 0.45
				cs._tilt = 0.08
				cs._place()
				for i in 6:
					await world.get_tree().process_frame
				await RenderingServer.frame_post_draw
				cs._vp.get_texture().get_image().save_png("%s/%s_%d.png" % [dir, ["torso", "feet"][v2], n])
		# the hands and the wrists, up close
		if is_instance_valid(cs._fig) and not cs._fig._hand_r.is_empty():
			var hp: Vector3 = (cs._fig._hand_r["palm"] as Node3D).global_position
			cs._spin = 0.0
			cs._focus_y = hp.y
			cs._focus_xz = Vector2(hp.x, hp.z)
			cs._dist = 0.45
			cs._orbit = 0.5
			cs._tilt = 0.1
			cs._place()
			for i in 6:
				await world.get_tree().process_frame
			await RenderingServer.frame_post_draw
			cs._vp.get_texture().get_image().save_png("%s/hand_%d.png" % [dir, n])
			cs._face_view = true
		if n == 0:
			cs._spin = 0.0
			cs._frame()
			var hide: Array = ["SculptHair", "SculptFace"]
			for hn in hide:
				var nd: Node = cs._fig.head.get_node_or_null(hn)
				if nd != null:
					(nd as Node3D).visible = false
				for i in 4:
					await world.get_tree().process_frame
				await RenderingServer.frame_post_draw
				cs._vp.get_texture().get_image().save_png("%s/face_0_no_%s.png" % [dir, hn])
	print("[face] RESULT: ok")
	world.get_tree().quit()
#endregion

#region --woundshot
## What rounds and blasts leave on a body (`Wounds`): rifle rounds through
## one man, a .50 through another, a shotgun up close, a blast; photographed
## front and back once the holes are carved, and the .50's man then fallen,
## his body going with him into the ragdoll -- --preset=zombies:foot
## --woundshot=DIR (windowed).
var _ws := ""

func tick_wound_shot() -> void:
	if _ws == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _ws
	_ws = ""
	_wound_run(dir)

func _wound_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	for i in 20:
		await world.get_tree().physics_frame
	world.zombie_land.set_process(false)
	for z in world.zombie_land.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	var w: Vector3 = world.walker.global_position + Vector3(0, 0, -30)
	w.y = Sim.height_at(w.x, w.z)
	var figs: Array = []
	for i in 4:
		var lk: Dictionary = Look.random(700 + i * 3)
		lk.merge({"top": "tee", "hat": "none", "dead": false, "hunch": 0.0}, true)
		var f := Pilot.new()
		world.add_child(f)
		f.build_civilian(lk)
		f.global_position = w + Vector3(float(i) * 1.1 - 1.65, 0, 0)
		f.pose_idle()
		figs.append(f)
	var mid: Vector3 = w + Vector3(0, 1.1, 0)
	await _sculpted(figs, mid + Vector3(0, 0.2, -4.4), mid)
	var bad: Array = []
	# from in front of them, along +Z (they face -Z)
	var a: Pilot = figs[0]
	for k in 5:
		var c: Vector3 = a.torso.to_global(Vector3(randf_range(-0.1, 0.1), randf_range(0.1, 0.4), 0))
		a.bullet_hit(c + Vector3(0, 0, -5), c + Vector3(0, 0, 1))
		Wounds.shot(a, a.last_entry, Vector3(0, 0, 1), 26.0, false, true, 40.0)
	# and one through his head, from the side
	var hp: Vector3 = a.head.to_global(Vector3(0, 0.14, 0))
	a.bullet_hit(hp + Vector3(-5, 0, 0), hp + Vector3(1, 0, 0))
	Wounds.shot(a, a.last_entry, Vector3(1, 0, 0), 140.0 * 2.5, false, true, 300.0)
	var b: Pilot = figs[1]
	var cb: Vector3 = b.torso.to_global(Vector3(0.05, 0.3, 0))
	b.bullet_hit(cb + Vector3(0, 0, -5), cb + Vector3(0, 0, 1))
	Wounds.shot(b, b.last_entry, Vector3(0, 0, 1), 140.0 * 2.5, false, true, 300.0)
	var c2: Pilot = figs[2]
	for k in 9:
		var cc: Vector3 = c2.torso.to_global(Vector3(randf_range(-0.06, 0.06), 0.25 + randf_range(-0.06, 0.06), 0))
		c2.bullet_hit(cc + Vector3(0, 0, -5), cc + Vector3(0, 0, 1))
		Wounds.shot(c2, c2.last_entry, Vector3(0, 0, 1), 13.0, true, false, 2.0)
	var d: Pilot = figs[3]
	Wounds.blast(d, d.global_position + Vector3(0.3, 1.0, -1.0), 0.85)
	var marks := 0
	var holes := 0
	for f in figs:
		marks += (f as Pilot).marks.size()
		holes += (f as Pilot).holes.size()
	print("[wound] %d marks, %d holes" % [marks, holes])
	if marks < 10 or holes < 3:
		bad.append("too few marks or holes")
	# the holes carved: wait for every one of them to be sculpted again, a
	# camera on them (nobody is sculpted again out of sight)
	var wcam := Camera3D.new()
	world.add_child(wcam)
	wcam.global_transform = Transform3D(Basis.looking_at(Vector3(0, 0, 1)), mid + Vector3(0, 0.1, -3.2))
	wcam.make_current()
	for i in 300:
		await world.get_tree().process_frame
		var pending := false
		for f in figs:
			if (f as Pilot)._resculpt or (f as Pilot).sculpting():
				pending = true
		if not pending:
			print("[wound] carved after %d frames" % i)
			break
	for f in figs:
		var p: Pilot = f
		print("[wound]   resculpt %s task %d skinned %s near %s sculpting %d" % [str(p._resculpt), int(p.sculpting()),
			str(p._skinned), str(p._skin_near()), Errand.under_way(&"body")])
	wcam.queue_free()
	# a decal on the ground beside them, big: are decals drawn at all
	var td := Decal.new()
	td.texture_albedo = Wounds.texture("exit", 0)
	td.size = Vector3(1.5, 1.0, 1.5)
	world.add_child(td)
	td.global_position = w + Vector3(-2.8, 0.0, 0.0)
	var m0: Decal = (figs[0] as Pilot).marks[0]
	print("[wound] a mark: at %s, %s from his chest, size %s, visible %s" % [str(m0.global_position),
		str(m0.global_position - (figs[0] as Pilot).torso.global_position), str(m0.size), str(m0.is_visible_in_tree())])
	await _photo(dir, "wounds_front", mid + Vector3(0, 0.1, -3.2), mid)
	await _photo(dir, "wounds_back", mid + Vector3(0, 0.1, 3.2), mid)
	var bc: Vector3 = b.torso.to_global(Vector3(0, 0.3, 0))
	await _photo(dir, "wound_50_back", bc + Vector3(0.3, 0.1, 0.9), bc)
	await _photo(dir, "wound_shotgun", c2.torso.to_global(Vector3(0, 0.25, 0)) + Vector3(0.2, 0.1, -0.8),
		c2.torso.to_global(Vector3(0, 0.25, 0)))
	var ah: Vector3 = a.head.to_global(Vector3(0, 0.13, 0))
	await _photo(dir, "wound_head", ah + Vector3(0.6, 0.05, -0.3), ah)
	await _photo(dir, "wound_blast", d.torso.to_global(Vector3(0, 0.25, 0)) + Vector3(0.6, 0.2, -0.9),
		d.torso.to_global(Vector3(0, 0.25, 0)))
	# and down: the .50's man into a ragdoll, his body with him
	var rd := Ragdoll.new()
	rd.dress_as(b)
	var took: bool = rd._sk != null
	rd._going = Vector3(0, 0, 1.5)
	world.add_child(rd)
	b.queue_free()
	print("[wound] the ragdoll took his sculpted body: %s" % str(took))
	if not took:
		bad.append("the ragdoll did not take his body")
	for i in 90:
		await world.get_tree().physics_frame
	var rp: Vector3 = (rd.bodies["torso"] as Node3D).global_position if rd.bodies.has("torso") else w
	await _photo(dir, "wound_ragdoll", rp + Vector3(1.0, 1.0, -1.2), rp)
	print("[wound] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --siteshot
## The building site in a street-fight town: the crane, the scaffolding and
## what stands round them, photographed -- --preset=cqb:foot --siteshot=DIR.
var _sts := ""
var _sts_t := 0

func tick_site_shot() -> void:
	if _sts == "" or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_sts_t += 1
	if _sts_t < 200:
		return
	var dir: String = _sts
	_sts = ""
	_site_run(dir)

func _site_run(dir: String) -> void:
	var ts: TownSet = null
	for n in world.get_tree().get_nodes_in_group("town_sets"):
		ts = n
	if ts == null:
		for n in world.find_children("*", "TownSet", true, false):
			ts = n
	var spots: Array = []
	if ts != null:
		if not ts.crane.is_empty() and is_instance_valid(ts.crane["mesh"]):
			spots.append((ts.crane["mesh"] as Node3D).global_position)
		for sc in ts.scaffolds:
			spots.append(sc[0])
	print("[site] %d spots" % spots.size())
	if ts != null:
		for sc in ts.scaffolds:
			var id: int = int(sc[5])
			var hv: Vector2 = Obstacles.half_of(id)
			print("[site] scaffold on block %d: half %s, top %.1f, opened %s, looked %s" % [id, str(hv),
				Obstacles.top_of(id), str(ts._opened.has(id)), str(ts._looked.has(id))])
		print("[site] stats %s" % str(ts.stats))
	for i in mini(spots.size(), 4):
		var p: Vector3 = spots[i]
		await _photo(dir, "site_%d" % i, p + Vector3(9, 5, 9), p + Vector3(0, 2, 0))
	# a ruin: shot up, and a blast against it
	if ts != null and not ts.ruin_shells.is_empty():
		var rs: BuildingShell = ts.ruin_shells[0]
		print("[site] ruin at %s" % str(rs.block_at))
		# the longest wall running across x, at its middle
		var best_p: Array = []
		for pp in rs.storeys[0]["parts"]:
			var sz: Vector3 = pp[0]
			if sz.x > sz.z and (best_p.is_empty() or sz.x > (best_p[0] as Vector3).x):
				best_p = pp
		var p0: Vector3 = rs.frame * (best_p[1] as Vector3)
		await _photo(dir, "ruin_before", p0 + Vector3(0, 0.6, -7), p0)
		for k in 30:
			var aim: Vector3 = p0 + Vector3(randf_range(-1.2, 1.2) - 1.8, randf_range(-0.8, 0.8), 0)
			var tb := Effects.bullet(world, aim + Vector3(0, 0, -8), Vector3(0, 0, 900), world.walker, 26.0, 0, 1.0, 1.0, 0.0011, 0.0)
			tb.chip = 1.0
			await world.get_tree().physics_frame
		for k in 4:
			var aim2: Vector3 = p0 + Vector3(1.8 + randf_range(-0.4, 0.4), randf_range(-0.5, 0.5), 0)
			var th := Effects.bullet(world, aim2 + Vector3(0, 0, -8), Vector3(0, 0, 900), world.walker, 110.0, 0, 1.0, 1.0, 0.0011, 1.0)
			th.chip = 3.0
			await world.get_tree().physics_frame
		var bat: Vector3 = p0 + Vector3(0, -0.4, -0.6)
		var bl: int = TownSet.facade_blast(bat, 2.6)
		Effects.explosion(world, bat, 2.6)
		for i in 60:
			await world.get_tree().physics_frame
		var parts: Array = rs.storeys[0]["parts"]
		var broken := 0
		var out := 0
		for pp in parts:
			var f: Dictionary = BuildingShell._frac_of(pp)
			if not f.is_empty():
				broken += 1
				for c in f["ch"]:
					if not bool(c[0]):
						out += 1
		print("[site] ruin: %d walls, %d broken up, %d pieces out, %d bays to the blast" % [parts.size(), broken, out, bl])
		await _photo(dir, "ruin_after", p0 + Vector3(0, 0.6, -7), p0)
		await _photo(dir, "ruin_blast", p0 + Vector3(4, 2, -6), p0)
	print("[site] RESULT: ok")
	world.get_tree().quit()
#endregion

#region --shotshot
## Shotgun loads into men, by the pattern: 00 buck and birdshot, from a
## metre and from eight -- one torn crater close up, a spread of wounds
## further off; birdshot a peppering past a room:
## --preset=zombies:foot --shotshot=DIR (windowed).
var _shs := ""

func tick_shot_shot() -> void:
	if _shs == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _shs
	_shs = ""
	_shot_shot_run(dir)

func _shot_shot_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	world.zombie_land.set_process(false)
	for z in world.zombie_land.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	world.zombie_land.zombies.clear()
	var w: Vector3 = world.walker.global_position + Vector3(0, 0, -6)
	var cases: Array = [["buck", 0.0084, 13.0, 9, 1.0], ["buck", 0.0084, 13.0, 9, 8.0],
		["bird", 0.0024, 1.75, 30, 1.0], ["bird", 0.0024, 1.75, 30, 8.0]]
	var figs: Array = []
	for i in cases.size():
		var fig := Pilot.new()
		world.add_child(fig)
		var lk: Dictionary = Look.random(500 + i)
		lk["top"] = "tee"
		fig.build_civilian(lk)
		var at: Vector3 = w + Vector3((float(i) - 1.5) * 1.6, 0, 0)
		at.y = Sim.height_at(at.x, at.z)
		fig.global_position = at
		fig.rotation.y = PI
		fig.pose_idle()
		figs.append(fig)
	var mid: Vector3 = w + Vector3(0, 1.2, 0)
	await _sculpted(figs, mid + Vector3(0, 0.3, 4.0), mid)
	var bad: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# the loads, as the bench fits them: balls, their size, their reach
	for ld in Firearm.LOADS:
		var fg: Dictionary = Firearm.fitted("shotgun", {"sight": "irons", "choke": "none", "load": ld})
		print("[shot] %s: %d balls of %.1f mm, %.1f damage each, reach %.0f m, pen %.2f" % [ld, int(fg["pellets"]),
			float(fg.get("ball_d", 0.0)) * 1000.0, float(fg["dmg"]), float(fg["reach"]), Firearm.pen_of(fg)])
	var fb: Dictionary = Firearm.fitted("shotgun", {"load": "bird"})
	var f0: Dictionary = Firearm.fitted("shotgun", {"load": "buck"})
	var fs: Dictionary = Firearm.fitted("shotgun", {"slug": true})
	if int(fb["pellets"]) <= int(f0["pellets"]) or float(fb["ball_d"]) >= float(f0["ball_d"]):
		bad.append("birdshot is not more, smaller balls")
	if int(fs["pellets"]) != 1 or String(fs["load"]) != "slug":
		bad.append("an old loadout ticked for slugs does not load slugs")
	for i in cases.size():
		var c: Array = cases[i]
		var fig: Pilot = figs[i]
		var aim: Vector3 = fig.torso.to_global(Vector3(0, 0.27, 0))
		var face: Vector3 = (aim - fig.global_position)
		face.y = 0.0
		var muzzle: Vector3 = aim + (-fig.global_basis.z).normalized() * float(c[4])
		var fwd: Vector3 = (aim - muzzle).normalized()
		var bs := Basis.looking_at(fwd, Vector3.UP)
		var hits := 0
		for k in int(c[3]):
			var a: float = rng.randf() * TAU
			var r: float = sqrt(rng.randf()) * 0.044 * (1.15 if c[0] == "bird" else 1.0)
			var d: Vector3 = (bs * Vector3(cos(a) * r, sin(a) * r, -1.0)).normalized()
			# as `Tracer` does when one meets a man: where on him, then the wound
			var far_end: Vector3 = muzzle + d * (float(c[4]) + 2.0)
			var hv: Vector2 = fig.bullet_hit(muzzle, far_end)
			if hv.x > 0.0:
				hits += 1
				var where: Vector3 = muzzle.lerp(far_end, hv.y)
				Wounds.shot(fig, where, d, float(c[2]), true, false, float(c[4]), float(c[1]))
				Insides.damage(fig, fig.last_path, float(c[2]))
		for f in 30:
			await world.get_tree().physics_frame
		var biggest := 0.0
		for h in fig.holes:
			biggest = maxf(biggest, float(h[3]))
		print("[shot] %s from %.0f m: %d of %d balls into him, %d holes, the biggest %.1f cm across, %d marks" % [c[0],
			c[4], hits, c[3], fig.holes.size(), biggest * 200.0, fig.marks.size()])
		for h in fig.holes:
			print("[shot]   hole %s at %s r %.3f depth %.3f" % [h[0], str(h[1]), h[3], h[4]])
		if c[0] == "buck" and float(c[4]) < 2.0 and biggest < 0.025:
			bad.append("buckshot from a metre made no crater")
		if c[0] == "buck" and float(c[4]) > 5.0 and fig.holes.size() < 3:
			bad.append("buckshot from eight metres made no spread of holes")
		if c[0] == "bird" and float(c[4]) > 5.0 and fig.holes.size() > 0:
			bad.append("birdshot from eight metres carved holes")
		if c[0] == "bird" and float(c[4]) > 5.0 and fig.marks.size() * 3 > hits:
			bad.append("birdshot from eight metres left a mark a ball")
	for i in 120:
		await world.get_tree().process_frame
	for i in figs.size():
		var fg: Pilot = figs[i]
		var ch: Vector3 = fg.torso.to_global(Vector3(0, 0.27, 0))
		await _photo(dir, "shot_%s_%dm" % [cases[i][0], int(cases[i][4])], ch + (-fg.global_basis.z).normalized() * 0.9
			+ Vector3(0, 0.05, 0), ch)
	print("[shot] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --scopehit
## On a sniper's scope, a man far off shot: with the weapon camera off and
## then on, what he is drawn as and whether anything X-rayed is left about
## him -- the screen as the player sees it, photographed after each.
## --preset=zombies:foot --scopehit=DIR (windowed).
var _sch := ""

func tick_scope_hit() -> void:
	if _sch == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _sch
	_sch = ""
	_scope_run(dir)

func _grab(dir: String, nm: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])

func _scope_state(z: Variant, tag: String) -> String:
	var wv: int = 0
	for c in world.get_children():
		if c is WoundView:
			wv += 1
	if not is_instance_valid(z):
		return "[scope] %s: gone, %d x-ray views" % [tag, wv]
	var f: Pilot = (z as Zombie).body
	var ins: int = 0
	var shown: int = 0
	for n in f.find_children("Inside", "MeshInstance3D", true, false):
		ins += 1
		if (n as Node3D).is_visible_in_tree():
			shown += 1
	return "[scope] %s: alive %s, skinned %s, insides %d (%d shown), %d holes, %d x-ray views, riding %s" % [tag,
		str((z as Zombie).alive), str(f._skinned), ins, shown, f.holes.size(), wv,
		str(is_instance_valid(world.cam.weapon_cam))]

func _scope_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	for i in 30:
		await world.get_tree().physics_frame
	var zl = world.zombie_land
	zl.set_process(false)
	for z in zl.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	var w: Walker = world.walker
	var sn: int = Firearm.index_of("sniper")
	w.slots[0] = sn
	w._rounds[sn] = 5
	w._take_up(sn)
	var g: Dictionary = Firearm.KIT[sn]
	var best_yaw := 0.0
	var reach := 0.0
	for k in 36:
		var yv: float = TAU * float(k) / 36.0
		var e0: Vector3 = w.global_position + Vector3(0, 1.6, 0)
		var r0: float = Firearm.sight_range(e0, Vector3(-sin(yv), 0.0, -cos(yv)), 400.0)
		if r0 > reach:
			reach = r0
			best_yaw = yv
	var dist: float = clampf(reach - 20.0, 60.0, 160.0)
	print("[scope] %.0f m of open line, the man at %.0f m" % [reach, dist])
	var fwd := Vector3(-sin(best_yaw), 0.0, -cos(best_yaw))
	w.yaw = best_yaw
	w.hold_ads = true
	for i in 120:
		await world.get_tree().physics_frame
	var bad: Array = []
	for cam_on in [false, true]:
		world.weapon_cam_on = cam_on
		var zat: Vector3 = w.global_position + fwd * (dist + (0.0 if not cam_on else 4.0))
		var z: Zombie = _held_zombie(zat)
		var clear: float = Firearm.sight_range(w.global_position + Vector3(0, 1.6, 0),
			((zat + Vector3(0, 1.3, 0)) - (w.global_position + Vector3(0, 1.6, 0))).normalized(), dist + 10.0)
		print("[scope] clear line %.0f m of %.0f" % [clear, dist])
		z.health = 400.0
		z.set_process(false)
		for i in 60:
			await world.get_tree().physics_frame
		var aim: Vector3 = z.body.torso.global_position + Vector3(0, 0.25, 0)
		var eye: Vector3 = w.cam.global_position
		w.pitch = asin(clampf((aim - eye).normalized().y, -1.0, 1.0))
		for i in 40:
			await world.get_tree().process_frame
		var tag := "cam %s" % ("on" if cam_on else "off")
		await _grab(dir, "%s_before" % tag.replace(" ", "_"))
		print(_scope_state(z, tag + " before"))
		eye = w.cam.global_position
		var hp0: float = _hp(z)
		var shots: Array = []
		var was_watch: Callable = Effects.round_watch
		Effects.round_watch = func(shot: Node3D, shooter: Node) -> void:
			shots.append(shot)
			if was_watch.is_valid():
				was_watch.call(shot, shooter)
		Firearm.fire(world, w, w.team if "team" in w else 0, g, eye + (aim - eye).normalized() * 0.5,
			(aim - eye).normalized(), 0.0)
		Effects.round_watch = was_watch
		var last := Vector3.INF
		var saw_xray := false
		var back_on := false
		for i in 900:
			await world.get_tree().process_frame
			for sh in shots:
				if is_instance_valid(sh):
					last = (sh as Node3D).global_position
			for c in world.get_children():
				if c is WoundView:
					saw_xray = true
			if saw_xray and not shots.is_empty() and is_instance_valid(shots[0]) \
					and world.cam.weapon_cam == shots[0]:
				if not back_on:
					await _grab(dir, "%s_back_on_round" % tag.replace(" ", "_"))
				back_on = true
			if i == 40 or i == 120:
				await _grab(dir, "%s_%d" % [tag.replace(" ", "_"), i])
				print(_scope_state(z, "%s +%d" % [tag, i]))
		# and once everything has had time to go
		for i in 300:
			await world.get_tree().process_frame
			if not is_instance_valid(world.cam.weapon_cam) and i > 120:
				break
		await _grab(dir, "%s_after" % tag.replace(" ", "_"))
		var ztc: Vector3 = z.body.torso.global_position if is_instance_valid(z) else Vector3.ZERO
		print("[scope] %s: %d rounds; last seen %s, %.2f m from his chest line (aim %s, torso %s)" % [tag, shots.size(),
			str(last), Geometry3D.get_closest_point_to_segment(aim, eye, last).distance_to(aim) if last != Vector3.INF else -1.0,
			str(aim), str(ztc)])
		print("[scope] %s: x-ray %s, then back on the round %s" % [tag, str(saw_xray), str(back_on)])
		if cam_on and not (saw_xray and back_on):
			bad.append("the camera did not go back onto the round out of him")
		if not cam_on and saw_xray:
			bad.append("an x-ray with the weapon camera off")
		var st: String = _scope_state(z, tag + " after")
		print(st)
		if _hp(z) >= hp0:
			bad.append("%s: the round did not hit him" % tag)
		if not st.contains(" 0 x-ray"):
			bad.append("%s: an x-ray view left" % tag)
		if is_instance_valid(z):
			z.queue_free()
		for i in 30:
			await world.get_tree().physics_frame
	world.weapon_cam_on = false
	print("[scope] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --pistolshot
## The hand guns and two rifles close up, from the right: as they rest, and
## worked -- the slide (or the bolt) back, the trigger pulled, the hammer
## down, the magazine out of it with its rounds in it:
## --preset=zombies:foot --pistolshot=DIR (windowed).
var _pss := ""

func tick_pistol_shot() -> void:
	if _pss == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _pss
	_pss = ""
	_pistol_run(dir)

func _pistol_run(dir: String) -> void:
	for i in 30:
		await world.get_tree().physics_frame
	world.zombie_land.set_process(false)
	var bad: Array = []
	var anchor: Node3D = world.tank
	if is_instance_valid(world.walker):
		anchor = world.walker
	var base: Vector3 = anchor.global_position + Vector3(0, 40, 0)
	for vid in ["pistol", "glock", "m1911", "deagle", "makarov", "fiveseven", "qsz92", "revolver", "carbine", "ak",
			"aa20", "aa20:buck4", "aa20:bird", "aa20:slug", "aa20:drum:slug", "shotgun:bird"]:
		var bits: PackedStringArray = String(vid).split(":")
		var id: String = bits[0]
		var g: Dictionary = Firearm.seat_hand(Firearm.spec(id).duplicate())
		if bits.has("drum"):
			g["drum"] = true
			g["mag"] = 20
		for ld in Firearm.LOADS:
			if bits.has(ld):
				Firearm.fit_load(g, ld)
		id = String(vid).replace(":", "_")
		var gn: Node3D = Firearm.build(g)
		world.add_child(gn)
		gn.global_position = base
		var hand: bool = g.get("hand", false)
		var far: float = 0.30 if hand else 0.75
		var mid := Vector3(0, -0.01, -0.03 if hand else -0.12)
		var parts: Array = []
		for nm in ["Slide", "Trigger", "Hammer", "Bolt", "Mag/Rounds"]:
			if gn.get_node_or_null(nm) != null:
				parts.append(nm)
		var rm := gn.get_node_or_null("Mag/Rounds") as MultiMeshInstance3D
		print("[guns] %s: moving %s, %d rounds drawn" % [id, str(parts),
			rm.multimesh.instance_count if rm != null else 0])
		if id == "revolver" and (gn.get_node_or_null("Crane/Cylinder/Rounds") == null):
			bad.append("the revolver's cylinder has no rounds in it")
		if id.begins_with("aa20") and not id.contains("drum") and rm == null:
			bad.append("no shells in the AA-20's box")
		if hand and id != "revolver" and (gn.get_node_or_null("Slide") == null or rm == null):
			bad.append("%s has no slide or no rounds" % id)
		if gn.get_node_or_null("Trigger") == null:
			bad.append("%s has no trigger of its own" % id)
		await _photo(dir, "%s_rest" % id, base + mid + Vector3(far, 0.03, 0), base + mid)
		if id in ["revolver", "deagle"]:
			await _photo(dir, "%s_left" % id, base + mid + Vector3(-far, 0.03, 0), base + mid)
			await _photo(dir, "%s_quarter" % id, base + mid + Vector3(far * 1.1, 0.10, -far * 1.1), base + mid)
		var sl := gn.get_node_or_null("Slide") as Node3D
		if sl != null:
			sl.position.z = Pilot.SLIDE_TRAVEL
		var bo := gn.get_node_or_null("Bolt") as Node3D
		if bo != null:
			bo.position.z = Pilot.BOLT_TRAVEL
		var trg := gn.get_node_or_null("Trigger") as Node3D
		if trg != null:
			trg.rotation.x = -0.30
		var hm := gn.get_node_or_null("Hammer") as Node3D
		if hm != null:
			hm.rotation.x = -0.85
		var mg := gn.get_node_or_null("Mag") as Node3D
		if mg != null:
			mg.position = Vector3(0, -0.07, 0.02) if hand else Vector3(0, -0.10, 0)
		var crn := gn.get_node_or_null("Crane") as Node3D
		if crn != null:
			crn.rotation.z = Pilot.CRANE_OPEN
			(gn.get_node("Crane/Cylinder/Rounds") as Node3D).position.z = 0.024
		await _photo(dir, "%s_worked" % id, base + mid + Vector3(far, 0.03, 0), base + mid)
		if crn != null:
			await _photo(dir, "%s_open_left" % id, base + mid + Vector3(-far, 0.06, -0.05), base + mid)
		gn.queue_free()
	print("[guns] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --leavecar
## FREE FLIGHT in a car: out of it with U, beside it -- not across the field
## by an aeroplane: --mission=free --jet=veh:car_saloon --leavecar (windowed).
var _lvc := false
var _lvc_t := 0.0

func tick_leave_car(delta: float) -> void:
	if not _lvc:
		return
	_lvc_t += delta
	if _lvc_t < 8.0:
		return
	_lvc = false
	_leave_run()

func _leave_run() -> void:
	var car = world.tank
	var pl: Node3D = world.player if is_instance_valid(world.player) else null
	if car != null:
		print("[leave] in %s at %s; aircraft %s at %s; on foot %s" % [car.kind, str(car.global_position),
			str(pl.name) if pl != null else "-", str(pl.global_position) if pl != null else "-", str(world.on_foot)])
	if car == null:
		print("[leave] RESULT: FAILED -- not in a car")
		world.get_tree().quit()
		return
	var at: Vector3 = car.global_position
	# U, as the keyboard does it
	harness._press(KEY_U)
	for i in 120:
		await world.get_tree().physics_frame
	var w: Node3D = world.walker
	var d: float = w.global_position.distance_to(at) if is_instance_valid(w) else INF
	print("[leave] walker at %s, %.1f m from where the car was; car now at %s" % [
		str(w.global_position if is_instance_valid(w) else Vector3.ZERO), d, str(car.global_position)])
	print("[leave] RESULT: %s" % ("ok" if d < 5.0 else "FAILED -- out %.0f m away" % d))
	world.get_tree().quit()
#endregion

#region --carsync
## A car's damage as another machine in a match sees it, in one process: this
## machine's car is the driver's, a second of the same kind and paint stands
## for his car as a ghost on someone else's screen (`CarSync`), and every
## event the first sends is played on the second. Hard knocks front and side
## (the frame kinked and bowed), a bumper torn off by dragging, a door shot
## off, a lamp out: the two must come out the same, and a third built late
## and caught up from the log alone, played twice, the same again:
## --preset=zombies:foot --carsync=DIR (windowed).
var _csy := ""

class NetStub extends Node:
	var active := true
	var my_id := 1
	var world: Node = null
	var veh_ghosts := {}

func tick_car_sync() -> void:
	if _csy == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _csy
	_csy = ""
	_sync_run(dir)

func _ghost_of(a: Tank, at: Vector3) -> Tank:
	var b := Tank.new()
	b.paint = a.paint
	b.faction_look = a.faction_look
	b.setup(a.team, a.kind)
	b.set_meta("net_id", 2)
	world.add_child(b)
	b.global_transform = Transform3D(a.global_basis, at)
	b.freeze = true
	return b

## The events `ev` as the machine with ghost id 2 gets them.
func _as_remote(ev: Array) -> Array:
	var o: Array = []
	for e in ev:
		var c: Array = (e as Array).duplicate()
		if int(c[1]) == 1:
			c[1] = 2
		o.append(c)
	return o

## How far apart the two cars' damage is: [worst vertex in metres, what
## differs besides].
func _car_diff(a: Tank, b: Tank) -> Array:
	var worst := 0.0
	var ma: ArrayMesh = a.damage_fx._mesh
	var mb: ArrayMesh = b.damage_fx._mesh
	var other: Array = []
	if (ma == null) != (mb == null):
		return [INF, ["one body bent, the other not"]]
	if ma != null:
		for sfc in ma.get_surface_count():
			var va: PackedVector3Array = ma.surface_get_arrays(sfc)[Mesh.ARRAY_VERTEX]
			var vb: PackedVector3Array = mb.surface_get_arrays(sfc)[Mesh.ARRAY_VERTEX]
			if va.size() != vb.size():
				other.append("surface %d sizes" % sfc)
				continue
			for i in va.size():
				worst = maxf(worst, va[i].distance_to(vb[i]))
	if str(a.damage_fx._kink) != str(b.damage_fx._kink) or absf(a.damage_fx._bow - b.damage_fx._bow) > 1e-5:
		other.append("frame %s %.3f vs %s %.3f" % [str(a.damage_fx._kink), a.damage_fx._bow,
			str(b.damage_fx._kink), b.damage_fx._bow])
	if str(a.wheel_tilt.keys()) != str(b.wheel_tilt.keys()) or absf(a.steer_pull - b.steer_pull) > 1e-5:
		other.append("wheels")
	var pa := CarParts.of(a)
	var pb := CarParts.of(b)
	for i in pa.parts.size():
		if int(pa.parts[i]["state"]) != int(pb.parts[i]["state"]):
			other.append("%s%+d %d vs %d" % [pa.parts[i]["kind"], int(pa.parts[i]["side"]),
				int(pa.parts[i]["state"]), int(pb.parts[i]["state"])])
	var da := CarPanels.of(a)
	var db := CarPanels.of(b)
	for i in da.doors.size():
		if is_instance_valid(da.doors[i]["piv"]) != is_instance_valid(db.doors[i]["piv"]):
			other.append("door %d" % i)
	for i in da.lamps.size():
		if bool(da.lamps[i]["broken"]) != bool(db.lamps[i]["broken"]):
			other.append("lamp %d" % i)
	return [worst, other]

func _sync_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var zl = world.zombie_land
	zl.set_process(false)
	for z in zl.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	zl.zombies.clear()
	var a: Tank = world.tank
	a.health = 1.0e5
	a.damage_fx.max_hp = 1.0e5
	var bx: Vector3 = a.global_basis.x
	var bz: Vector3 = a.global_basis.z
	var b := _ghost_of(a, a.global_position + bx * 8.0)
	b.health = 1.0e5
	for i in 30:
		await world.get_tree().physics_frame
	b.damage_fx.max_hp = 1.0e5
	var stub := NetStub.new()
	stub.world = world
	stub.veh_ghosts = {2: b}
	CarSync.stand_in = stub
	CarSync.out.clear()
	var bad: Array = []
	var cp := CarParts.of(a)
	var pn := CarPanels.of(a)
	# -- the knocks: head on, then the side, then the back corner
	a.damage_fx.dent(cp.to_global(Vector3(0.1, 0.5, -2.4)), bz, 18.0, true)
	a.damage_fx.dent(cp.to_global(Vector3(-1.0, 0.7, 0.3)), bx, 14.0, true)
	a.damage_fx.dent(cp.to_global((cp.find("bumper", 1.0)["ends"][1] as Vector3) + Vector3(0, 0, 0.1)),
		-bz - bx * 0.3, 12.0, true)
	# -- a door shot off, a lamp shot out
	pn._door_off(0, bx)
	pn._break_lamp(pn.lamps[1])
	# -- the back bumper dragged till it goes
	var rb: Dictionary = cp.find("bumper", 1.0)
	print("[sync] rear bumper state %d after its knock" % int(rb["state"]))
	for i in 1200:
		a.linear_velocity = -a.global_basis.z * 12.0 + Vector3(0, a.linear_velocity.y, 0)
		await world.get_tree().physics_frame
		if int(rb["state"]) == 2:
			break
	a.linear_velocity = Vector3.ZERO
	# held still from here: a car that drives off and hits something more is
	# a different car from the one being compared
	a.freeze = true
	var ev: Array = CarSync.take()
	print("[sync] events sent: %s" % str(ev.map(func(e: Array) -> String:
		return String(e[0]) + ("%.1f@%s" % [float(e[5]), str(e[3])] if String(e[0]) == "k" else ""))))
	CarSync.apply(_as_remote(ev))
	for i in 30:
		await world.get_tree().physics_frame
	var d1: Array = _car_diff(a, b)
	print("[sync] ghost after the events: worst vertex %.4f m, else %s" % [float(d1[0]), str(d1[1])])
	if float(d1[0]) > 0.002 or not (d1[1] as Array).is_empty():
		bad.append("the ghost does not come out the same")
	# -- one built late, caught up from the driver's log; then the log again
	var c := _ghost_of(a, a.global_position - bx * 8.0)
	c.health = 1.0e5
	for i in 30:
		await world.get_tree().physics_frame
	c.damage_fx.max_hp = 1.0e5
	stub.veh_ghosts = {2: c}
	var late: Array = CarSync.take()
	print("[sync] after the compare: %s" % str(late.map(func(e: Array) -> String:
		return String(e[0]) + ("%.1f@%s" % [float(e[5]), str(e[3])] if String(e[0]) == "k" else ""))))
	var hist: Array = _as_remote(CarSync.log_of(a))
	CarSync.apply(hist)
	for i in 10:
		await world.get_tree().physics_frame
	CarSync.apply(hist)
	for i in 30:
		await world.get_tree().physics_frame
	var d2: Array = _car_diff(a, c)
	print("[sync] late ghost from the log (%d events, played twice): worst vertex %.4f m, else %s" % [
		hist.size(), float(d2[0]), str(d2[1])])
	if float(d2[0]) > 0.002 or not (d2[1] as Array).is_empty():
		bad.append("a late ghost is not caught up the same")
	CarSync.stand_in = null
	CarSync.out.clear()
	# the frame, from the front and the side
	# (the late copy, standing still: it carries the same damage)
	var ctr: Vector3 = c.global_position + Vector3(0, 0.7, 0)
	bx = c.global_basis.x
	bz = c.global_basis.z
	await _photo(dir, "kinked_front", ctr - bz * 5.5 - bx * 1.2 + Vector3(0, 0.2, 0), ctr - bz * 1.5)
	await _photo(dir, "front_quarter", ctr - bz * 4.5 - bx * 3.5 + Vector3(0, 0.8, 0), ctr - bz * 1.0)
	await _photo(dir, "bowed_side", ctr - bx * 6.0 + Vector3(0, 0.3, 0), ctr)
	await _photo(dir, "top", ctr + Vector3(0, 7.0, 0) + bz * 0.01, ctr)
	print("[sync] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --carwreck
## A driven car knocked about: the exhaust smoking with the engine on, a front
## corner hit so the bumper hangs, dragged until it tears off, a wheel bent
## and pulling, a mirror folded then snapped, the exhaust knocked down:
## --preset=zombies:foot --carwreck=DIR (windowed).
var _cwr := ""

func tick_car_wreck() -> void:
	if _cwr == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _cwr
	_cwr = ""
	_wreck_run(dir)

func _wreck_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var zl = world.zombie_land
	zl.set_process(false)
	for z in zl.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	zl.zombies.clear()
	var car: Tank = world.tank
	var bad: Array = []
	var cp := CarParts.of(car)
	if cp == null:
		print("[wreck] RESULT: FAILED -- the car has no loose parts")
		world.get_tree().quit()
		return
	car.health = 1.0e5
	if car.damage_fx != null:
		car.damage_fx.max_hp = 1.0e5
	print("[wreck] %s: parts %s" % [car.kind, str(cp.parts.map(func(p: Dictionary) -> String:
		return "%s%+d" % [p["kind"], int(p["side"])]))])
	# engine running (he is in it): the exhaust smokes
	for i in 60:
		await world.get_tree().process_frame
	print("[wreck] fumes with him in it: %s" % str(cp._fume_on))
	if not cp._fume_on:
		bad.append("no exhaust fumes with the engine running")
	var ctr: Vector3 = car.global_position + Vector3(0, 0.6, 0)
	var bx: Vector3 = car.global_basis.x
	var bz: Vector3 = car.global_basis.z
	await _photo(dir, "rear", ctr + bz * 5.0 + bx * 2.0 + Vector3(0, 0.6, 0), ctr + bz * 2.0)
	await _photo(dir, "front", ctr - bz * 5.5 - bx * 2.5 + Vector3(0, 0.8, 0), ctr)
	world.crew.leave_tank()
	for i in 30:
		await world.get_tree().physics_frame
	if is_instance_valid(world.walker):
		(world.walker as Node3D).global_position = car.global_position + bx * 30.0
	# -- a front corner into a post at 12 m/s
	var fb: Dictionary = cp.find("bumper", -1.0)
	var corner: Vector3 = cp.to_global((fb["ends"][0] as Vector3) + Vector3(0, 0, -0.1))
	car.damage_fx.dent(corner, bz + bx * 0.4, 12.0)
	for i in 30:
		await world.get_tree().physics_frame
	print("[wreck] front corner hit: bumper state %d clips %s; wheels bent %s, pull %.3f rad" % [
		int(fb["state"]), str(fb["hp"]), str(car.wheel_tilt.keys()), car.steer_pull])
	if int(fb["state"]) != 1:
		bad.append("the bumper does not hang after a corner hit")
	if car.wheel_tilt.is_empty() or absf(car.steer_pull) < 0.001:
		bad.append("no wheel bent by the corner hit")
	for i in 90:
		await world.get_tree().physics_frame
	await _photo(dir, "bumper_hanging", ctr - bz * 4.5 - bx * 2.6 + Vector3(0, 0.3, 0), ctr - bz * 1.8)
	# -- dragged along: sparks, and it tears off
	var sparked := false
	var off_at := -1.0
	for i in 900:
		car.linear_velocity = -car.global_basis.z * 12.0 + Vector3(0, car.linear_velocity.y, 0)
		await world.get_tree().physics_frame
		if cp._sparks != null and cp._sparks.emitting:
			sparked = true
		if int(fb["state"]) == 2:
			off_at = i / 60.0
			break
	car.linear_velocity = Vector3.ZERO
	print("[wreck] dragged: sparks %s, torn off after %.1f s" % [str(sparked), off_at])
	if not sparked or off_at < 0.0:
		bad.append("the hanging bumper does not drag and tear off")
	for i in 60:
		await world.get_tree().physics_frame
	ctr = car.global_position + Vector3(0, 0.6, 0)
	bx = car.global_basis.x
	bz = car.global_basis.z
	await _photo(dir, "bumper_gone", ctr - bz * 5.0 - bx * 2.5 + Vector3(0, 0.6, 0), ctr)
	# -- a mirror: folded by a light knock, off with a hard one
	var mr: Dictionary = cp.find("mirror", 1.0)
	var mat: Vector3 = cp.to_global(mr["at"])
	car.damage_fx.dent(mat, -bx, 4.5)
	for i in 20:
		await world.get_tree().physics_frame
	var folded: int = mr["state"]
	await _photo(dir, "mirror_folded", mat + bx * 1.4 - bz * 0.8 + Vector3(0, 0.3, 0), mat)
	# (the car may have rolled on since: where the mirror is now)
	car.damage_fx.dent(cp.to_global(mr["at"]), -bx, 9.0)
	for i in 20:
		await world.get_tree().physics_frame
	print("[wreck] mirror: folded %s, then off %s" % [str(folded == 1), str(int(mr["state"]) == 2)])
	if folded != 1 or int(mr["state"]) != 2:
		bad.append("the mirror does not fold and then snap off")
	# -- the exhaust: a hit low at the back
	var ex: Dictionary = cp.find("exhaust")
	var tail: Vector3 = cp.to_global(ex["ends"][1])
	car.damage_fx.dent(tail + bz * 0.4, -bz, 11.0)
	for i in 120:
		await world.get_tree().physics_frame
	print("[wreck] exhaust after a rear hit: state %d clips %s" % [int(ex["state"]), str(ex["hp"])])
	if int(ex["state"]) == 0:
		bad.append("the exhaust is not knocked loose by a hit at the back")
	await _photo(dir, "exhaust_down", ctr + bz * 4.5 - bx * 2.5 + Vector3(0, 0.1, 0), tail)
	print("[wreck] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --carparts
## A car's parts, worked as a man works them: a door opened before he gets
## in, the bonnet up and down, the lamps lit and shot out, a door shot off its
## hinges, a bonnet torn off, a zombie at the front and at the side, a parked
## street car's door opened, and the craters vehicles leave:
## --preset=zombies:foot --carparts=DIR (windowed).
var _crs := ""

func tick_car_shot() -> void:
	if _crs == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _crs
	_crs = ""
	_car_run(dir)

func _car_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	for i in 30:
		await world.get_tree().physics_frame
	var zl = world.zombie_land
	zl.set_process(false)
	for z in zl.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	zl.zombies.clear()
	var w: Walker = world.walker
	w.health = 1.0e6
	var bad: Array = []
	var car: Tank = null
	for v in world.get_tree().get_nodes_in_group("hittable"):
		if v is Tank and (v as Tank).alive and CarPanels.of(v) != null and (car == null
				or (v as Tank).global_position.distance_to(w.global_position)
				< car.global_position.distance_to(w.global_position)):
			car = v
	if car == null:
		print("[car] RESULT: FAILED -- no car with doors")
		world.get_tree().quit()
		return
	var cp := CarPanels.of(car)
	var lids: CarLids = cp._lids()
	print("[car] %s: %d doors, %d lamps, lids %s" % [car.kind, cp.doors.size(), cp.lamps.size(),
		str(lids.lids.map(func(l: Array) -> String: return String(l[7])))])
	# -- the door he gets in by: it is opened first (shut them all: he has
	# just got out of it, and left his open)
	w.set_physics_process(false)
	for i in cp.doors.size():
		cp.open_door(i, false)
	for i in 60:
		await world.get_tree().physics_frame
	var side_at: Vector3 = cp.to_global(Vector3(cp._hw + 0.6, 0.0, (float(cp.doors[0]["z0"]) + float(cp.doors[0]["z1"])) * 0.5) * Vector3(-1, 1, 1))
	side_at.y = Sim.height_at(side_at.x, side_at.z)
	w.global_position = side_at
	var p0: String = CarPanels.prompt_for(w, car)
	var used: bool = CarPanels.use_by(w, car)
	for i in 60:
		await world.get_tree().physics_frame
	var p1: String = CarPanels.prompt_for(w, car)
	print("[car] at the driver's door: \"%s\", U -> opened %s, then \"%s\"" % [p0, str(used), p1])
	if p0 != "U   open the door" or not used or p1 != "U   get in":
		bad.append("a shut door is not opened before getting in")
	var ctr: Vector3 = car.global_position + Vector3(0, 0.9, 0)
	await _photo(dir, "car_door", ctr + car.global_basis.x * -4.0 + car.global_basis.z * -2.5 + Vector3(0, 1.0, 0), ctr)
	# -- in, and the door comes to; out, and the driver's is left open
	world.crew.board(car)
	for i in 90:
		await world.get_tree().physics_frame
	var shut_in: bool = not cp.door_open(0)
	world.crew.leave_tank()
	for i in 60:
		await world.get_tree().physics_frame
	var open_out := false
	for i2 in cp.doors.size():
		if cp.door_open(i2):
			open_out = true
	print("[car] in: the door shut behind him %s; out: a front door left open %s" % [str(shut_in), str(open_out)])
	if not shut_in or not open_out:
		bad.append("the doors do not shut after him or open when he gets out")
	w = world.walker
	w.set_physics_process(false)
	w.health = 1.0e6
	# -- the bonnet up by hand and down again
	var front_at: Vector3 = cp.to_global(Vector3(0.3, 0.0, cp._bonnet_z - 1.4))
	front_at.y = Sim.height_at(front_at.x, front_at.z)
	w.global_position = front_at
	var pb: String = CarPanels.prompt_for(w, car)
	CarPanels.use_by(w, car)
	for i in 90:
		await world.get_tree().physics_frame
	var up: bool = lids.is_open("bonnet")
	await _photo(dir, "car_bonnet", ctr + car.global_basis.z * -5.0 + car.global_basis.x * 1.5 + Vector3(0, 1.2, 0), ctr)
	CarPanels.use_by(w, car)
	for i in 120:
		await world.get_tree().physics_frame
	var bl: Array = lids.lid("bonnet")
	print("[car] at the front: \"%s\"; up %s; let down: latched %s at %.2f" % [pb, str(up), str(bl[4]), float(bl[2])])
	if pb != "U   open the bonnet" or not up or not bool(bl[4]):
		bad.append("the bonnet does not go up and down with U")
	# -- the engine under it, from above with the bonnet up; the hatch up from
	# behind; the side, doors open, for the doors against the wheels; a wheel
	CarPanels.use_by(w, car)
	var back_at: Vector3 = cp.to_global(Vector3(0.3, 0.0, cp._tail_z + 1.6))
	back_at.y = Sim.height_at(back_at.x, back_at.z)
	w.global_position = back_at
	var pk: String = CarPanels.prompt_for(w, car)
	CarPanels.use_by(w, car)
	for i in cp.doors.size():
		cp.open_door(i, true)
	w.global_position = car.global_position + car.global_basis.x * 12.0
	for i in 120:
		await world.get_tree().physics_frame
	print("[car] at the back: \"%s\", the hatch up %s" % [pk, str(lids.is_open("boot"))])
	if not lids.is_open("boot"):
		bad.append("the hatch does not open")
	var bonnet_c: Vector3 = cp.to_global(Vector3(0, 0.6, cp._bonnet_z - 0.7))
	await _photo(dir, "car_engine", bonnet_c + car.global_basis.z * -1.3 + Vector3(0, 1.3, 0), bonnet_c)
	var tail_c: Vector3 = cp.to_global(Vector3(0, 0.8, cp._tail_z))
	await _photo(dir, "car_hatch", tail_c + car.global_basis.z * 3.2 + car.global_basis.x * 1.2 + Vector3(0, 0.9, 0), tail_c)
	await _photo(dir, "car_side", ctr + car.global_basis.x * -5.5 + Vector3(0, 0.6, 0), ctr)
	var wh: Vector3 = cp.to_global(Vector3(-cp._hw, 0.35, -1.45))
	await _photo(dir, "car_wheel", wh + car.global_basis.x * -1.1 + Vector3(0, 0.15, 0), wh)
	for i in cp.doors.size():
		cp.open_door(i, false)
	CarPanels.use_by(w, car)
	w.global_position = front_at
	CarPanels.use_by(w, car)
	for i in 120:
		await world.get_tree().physics_frame
	# -- the lamps, lit, and one shot out
	cp.toggle_lights()
	var lit: int = CarPanels.spots
	var lamp_w: Vector3 = cp.to_global(cp.lamps[0]["at"])
	car.round_at(lamp_w + car.global_basis.z * -0.02, 30.0)
	print("[car] lamps lit: %d lights; one shot: broken %s, the other %s, lights now %d" % [lit,
		str(cp.lamps[0]["broken"]), str(cp.lamps[1]["broken"]), CarPanels.spots])
	if lit < 2 or not bool(cp.lamps[0]["broken"]) or bool(cp.lamps[1]["broken"]) or CarPanels.spots != lit - 1:
		bad.append("a headlamp is not shot out on its own")
	await _photo(dir, "car_lamps", ctr + car.global_basis.z * -4.5 + Vector3(0, 0.2, 0), ctr - Vector3(0, 0.4, 0))
	# -- a door shot off its hinges, round by round
	var di: int = cp.doors.size() - 1
	var dr: Dictionary = cp.doors[di]
	var dp: Vector3 = cp.to_global(Vector3(float(dr["side"]) * cp._hw, 0.5, (float(dr["z0"]) + float(dr["z1"])) * 0.5))
	var n_off := 0
	while is_instance_valid(dr["piv"]) and not (dr["piv"] as Node).is_queued_for_deletion() and n_off < 100:
		car.round_at(dp, 35.0)
		n_off += 1
	print("[car] a door off its hinges after %d rifle rounds" % n_off)
	if n_off >= 100 or n_off < 4:
		bad.append("a door does not come off, or comes off too soon")
	# -- the bonnet torn off by blows
	var n_lid := 0
	var bon: Vector3 = cp.to_global(Vector3(0, 0.8, cp._bonnet_z - 0.5))
	while not lids.lid("bonnet").is_empty() and n_lid < 100:
		lids.kick(bon, 35.0)
		n_lid += 1
		await world.get_tree().physics_frame
	print("[car] the bonnet off after %d rounds into it" % n_lid)
	if n_lid >= 100:
		bad.append("the bonnet never comes off")
	await _photo(dir, "car_torn", ctr + car.global_basis.x * float(dr["side"]) * 4.5 + car.global_basis.z * -2.5
		+ Vector3(0, 1.4, 0), ctr)
	# -- a zombie at the front, and one at the side: what each does to it
	var hp0: float = car.health
	var zf: Zombie = _held_zombie(cp.to_global(Vector3(0, 0, cp._bonnet_z - 1.6)))
	for k in 3:
		zf._bite(car)
	var by_front: float = hp0 - car.health
	var hp1: float = car.health
	var zs: Zombie = _held_zombie(cp.to_global(Vector3(-(cp._hw + 0.7), 0, (float(cp.doors[0]["z0"]) + float(cp.doors[0]["z1"])) * 0.5)))
	for k in 3:
		zs._bite(car)
	var by_side: float = hp1 - car.health
	print("[car] three bites at the front: %.1f off the car; three at the door: %.1f, the door now %.0f of %.0f" % [
		by_front, by_side, float(cp.doors[0]["hp"]), CarPanels.DOOR_HP])
	if by_front <= by_side or by_side <= 0.0 or float(cp.doors[0]["hp"]) >= CarPanels.DOOR_HP:
		bad.append("a zombie's bites do not hurt the car by where they land")
	# -- a parked car in the street: its door opened makes it a car of its own
	var street: MeshInstance3D = null
	for t in TownSet.live:
		if not is_instance_valid(t):
			continue
		for id in (t as TownSet)._breaks:
			var e: Array = (t as TownSet)._breaks[id]
			if String(e[1]) == "car" and is_instance_valid(e[0]) and (e[0] as Node).has_meta("street_car") \
					and TownSet._drivable(e[0]):
				street = e[0]
				break
		if street != null:
			break
	if street == null:
		print("[car] no parked car in the streets here to try")
	else:
		var sp: Vector3 = street.to_global(Vector3(1.6, 0, 0))
		sp.y = Sim.height_at(sp.x, sp.z)
		w.global_position = sp
		var ps: String = CarPanels.prompt_for(w, street)
		var ok_s: bool = CarPanels.use_by(w, street)
		for i in 60:
			await world.get_tree().physics_frame
		var got: Tank = null
		for v in world.get_tree().get_nodes_in_group("boardable"):
			if v is Tank and (v as Tank).global_position.distance_to(sp) < 4.0:
				got = v
		var cpg := CarPanels.of(got)
		var any_open := false
		if cpg != null:
			for i in cpg.doors.size():
				any_open = any_open or cpg.door_open(i)
		print("[car] a parked car: \"%s\", U -> %s, a car of its own %s with a door open %s" % [ps, str(ok_s),
			str(got != null), str(any_open)])
		if not ok_s or got == null or not any_open:
			bad.append("a parked car's door does not open")
	# -- the holes they leave
	var rc: float = Craters.wreck_r(1300.0, 0.0, 0.0, 32.0)
	var rt: float = Craters.wreck_r(62000.0, 0.0, 62000.0 * 0.0004, 62000.0 * 0.015)
	var rf: float = Craters.wreck_r(16000.0, 180.0, 1200.0, 3000.0)
	var ra: float = Craters.wreck_r(65000.0, 90.0, 0.0, 12000.0)
	var ra2: float = Craters.wreck_r(65000.0, 230.0, 0.0, 20000.0)
	print("[car] craters, across: a car burnt out %.1f m, a tank's rounds going up %.1f m, a fighter with its bombs %.1f m, an airliner landing short %.1f m, flown in %.1f m" % [
		rc * 2.0, rt * 2.0, rf * 2.0, ra * 2.0, ra2 * 2.0])
	if rc > 0.0 or rt * 2.0 < 3.0 or rt * 2.0 > 8.0 or ra < rt or ra2 * 2.0 < 12.0 or ra2 < ra:
		bad.append("craters are not by what the vehicle was")
	print("[car] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --chargetest
## The equipment, each set off the way a man would: a claymore set down with
## his key facing two of them, a mine under one, C4 thrown onto the ground
## beside the car and set off by holding the key:
## --preset=zombies:foot --chargetest=DIR (windowed). Photos of each set down.
var _cht := ""

func tick_charge_test() -> void:
	if _cht == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _cht
	_cht = ""
	_charge_run(dir)

func _held_zombie(at: Vector3) -> Zombie:
	var zl = world.zombie_land
	at.y = Sim.height_at(at.x, at.z)
	var z: Zombie = zl._spawn(zl.cell_of(at), at)
	z.health = 100.0
	z.set_physics_process(false)
	z.global_position = at
	return z

static func _down(z: Variant) -> bool:
	return not is_instance_valid(z) or not (z as Zombie).alive

static func _hp(z: Variant) -> float:
	return (z as Zombie).health if is_instance_valid(z) else 0.0

func _charge_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	for i in 30:
		await world.get_tree().physics_frame
	var zl = world.zombie_land
	zl.set_process(false)
	for z in zl.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	zl.zombies.clear()
	var w: Walker = world.walker
	var bad: Array = []
	w.set_physics_process(false)
	w.health = 1.0e6
	var fwd: Vector3 = -w.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side: Vector3 = fwd.cross(Vector3.UP)
	# -- the claymore, by his own key, facing the way he looks
	w.equip = "claymore"
	w.equip_n = 2
	w._aim_xf = Transform3D(Basis.looking_at(fwd, Vector3.UP), w.global_position + Vector3(0, 1.6, 0))
	w.arms._set_down()
	var cl: Array = Charge.out_of(world.get_tree(), w)
	if cl.size() != 1 or w.equip_n != 1:
		bad.append("the key did not set a claymore down")
		print("[charge] RESULT: FAILED -- " + "; ".join(bad))
		world.get_tree().quit()
		return
	var clay: Charge = cl[0]
	await _photo(dir, "claymore", clay.global_position + fwd * 0.9 + side * 0.5 + Vector3(0, 0.35, 0),
		clay.global_position + Vector3(0, 0.1, 0))
	# one in front of it, one of ours in front of it, one beside it out of its eye
	var z_front: Variant = _held_zombie(clay.global_position + fwd * 2.2 + side * 0.4)
	var z_behind: Variant = _held_zombie(clay.global_position - fwd * 4.0 + side * 3.0)
	var hp_f: float = _hp(z_front)
	var zf: Vector3 = (z_front as Zombie).global_position + Vector3(0, 0.4, 0)
	var cme: Vector3 = clay.global_position + Vector3(0, 0.1, 0)
	print("[charge] claymore at %s facing %s; theirs at %s, %.2f m, in its eye %.2f, wall %.2f, foe %s, in infantry %s" % [
		str(clay.global_position), str(-clay.global_basis.z), str(zf), Vector2(zf.x - cme.x, zf.z - cme.z).length(),
		Vector3(zf.x - cme.x, 0, zf.z - cme.z).normalized().dot(-clay.global_basis.z), Obstacles.segment(cme, zf),
		str(clay._foe(z_front)), str((z_front as Node).is_in_group("infantry"))])
	for i in 150:
		await world.get_tree().physics_frame
		if not is_instance_valid(clay):
			break
	for i in 30:
		await world.get_tree().physics_frame
	print("[charge] claymore: %s; the one in front %s (%.0f of %.0f), the one behind it %s" % [
		"went off" if not is_instance_valid(clay) else "still there",
		"dead" if _down(z_front) else "alive", _hp(z_front), hp_f,
		"dead" if _down(z_behind) else "untouched" if _hp(z_behind) >= 100.0 else "hurt"])
	if is_instance_valid(clay):
		bad.append("the claymore did not go off with one of theirs in front of it")
	elif not _down(z_front):
		bad.append("the claymore did not kill the one in front of it")
	if _down(z_behind):
		bad.append("the claymore killed the one well behind it")
	# -- the mine, at his feet; one of theirs walked onto it
	var at_m: Vector3 = w.global_position + side * 6.0
	w.global_position = at_m
	w.equip = "mine"
	w.equip_n = 1
	w.arms._set_down()
	var ml: Array = Charge.out_of(world.get_tree(), w).filter(func(c: Charge) -> bool: return c.kind == "mine")
	var mine: Charge = ml[0] if ml.size() == 1 else null
	if mine == null:
		bad.append("the key did not set a mine down")
	else:
		w.global_position = at_m - fwd * 8.0
		await _photo(dir, "mine", mine.global_position + fwd * 0.6 + Vector3(0, 0.5, 0), mine.global_position)
		var z_m: Variant = _held_zombie(mine.global_position + fwd * 3.0)
		for i in 90:
			await world.get_tree().physics_frame
		# (armed first, however few ticks the picture took)
		for i in 600:
			if not is_instance_valid(mine) or mine.arm_t <= 0.0:
				break
			await world.get_tree().physics_frame
		if not is_instance_valid(mine):
			bad.append("the mine went off with nobody on it")
		if is_instance_valid(mine) and is_instance_valid(z_m):
			(z_m as Zombie).global_position = mine.global_position
		for i in 60:
			await world.get_tree().physics_frame
		print("[charge] mine: %s; the one on it %s" % ["went off" if not is_instance_valid(mine) else "still there",
			"dead" if _down(z_m) else "alive (%.0f)" % _hp(z_m)])
		if is_instance_valid(mine):
			bad.append("the mine did not go off under one of theirs")
		elif not _down(z_m):
			bad.append("the mine did not kill the one on it")
	# -- C4, thrown down beside the car, set off by holding the key
	var car: Tank = null
	for v in world.get_tree().get_nodes_in_group("hittable"):
		if v is Tank and (v as Tank).alive and (car == null
				or (v as Tank).global_position.distance_to(w.global_position)
				< car.global_position.distance_to(w.global_position)):
			car = v
	if car == null:
		bad.append("no car to put C4 by")
	else:
		var hp_car: float = car.health
		var by: Vector3 = car.global_position + (car.global_basis.x) * (car.bounds.size.x * 0.5 + 3.5)
		by.y = Sim.height_at(by.x, by.z)
		w.global_position = by
		w.equip = "c4"
		w.equip_n = 2
		var down: Vector3 = (car.global_position - by)
		down.y = 0.0
		var look: Vector3 = (down.normalized() * 0.35 + Vector3(0, -0.6, 0)).normalized()
		w._aim_xf = Transform3D(Basis.looking_at(look, Vector3.UP), by + Vector3(0, 1.6, 0))
		w.arms._set_down()
		var cs: Array = Charge.out_of(world.get_tree(), w).filter(func(c: Charge) -> bool: return c.kind == "c4")
		var c4: Charge = cs[0] if cs.size() == 1 else null
		if c4 == null:
			bad.append("the key did not throw C4")
		else:
			for i in 120:
				await world.get_tree().physics_frame
				if not c4.flying:
					break
			print("[charge] C4 %s, %.1f m from the car" % ["stuck" if not c4.flying else "still flying",
				car.hull_distance(c4.global_position)])
			if c4.flying:
				bad.append("C4 did not stick to anything")
			await _photo(dir, "c4", c4.global_position + Vector3(0.35, 0.4, 0.35), c4.global_position)
			w.global_position = by - down.normalized() * 14.0
			var z_c: Variant = _held_zombie(c4.global_position + side * 2.0)
			for i in 30:
				await world.get_tree().physics_frame
			if not is_instance_valid(c4):
				bad.append("C4 went off by itself")
			# held, as the key is: a moment, then it goes
			w.arms._equip_held = 0.0
			var gone: int = Charge.detonate(world.get_tree(), w)
			for i in 30:
				await world.get_tree().physics_frame
			print("[charge] C4 set off: %d; the car %.0f -> %.0f, the one by it %s" % [gone, hp_car, car.health,
				"dead" if _down(z_c) else "alive (%.0f)" % _hp(z_c)])
			if gone != 1:
				bad.append("holding the key did not set the C4 off")
			if car.health >= hp_car:
				bad.append("C4 beside the car did not hurt it")
			if not _down(z_c):
				bad.append("C4 did not kill the one two metres from it")
	print("[charge] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --clothshot
## Clothes as layers over the body: a skirt, a dress, trousers with a belt,
## front and side: --preset=zombies:foot --clothshot=DIR (windowed).
var _cls := ""

func tick_cloth_shot() -> void:
	if _cls == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _cls
	_cls = ""
	_cloth_run(dir)

func _cloth_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	world.zombie_land.set_process(false)
	for z in world.zombie_land.zombies:
		if is_instance_valid(z):
			(z as Node).queue_free()
	world.zombie_land.zombies.clear()
	var w: Vector3 = world.walker.global_position + Vector3(0, 0, -6)
	var dress: Array = [["skirt", true], ["dress", true], ["trousers", false]]
	var figs: Array = []
	for i in dress.size():
		var fig := Pilot.new()
		world.add_child(fig)
		var lk: Dictionary = Look.random(700 + i * 13)
		lk["female"] = dress[i][1]
		if dress[i][0] == "dress":
			lk["top"] = "dress"
			lk["bottom"] = "skirt"
		else:
			lk["top"] = "tee"
			lk["bottom"] = dress[i][0]
		lk["belt"] = dress[i][0] == "trousers"
		lk["tie"] = false
		# one build for all three: what differs is the sex
		lk["bulk"] = 1.0
		lk["fat"] = 0.3
		lk["mus"] = 0.35
		lk["height"] = 1.0
		lk["hunch"] = 0.0
		fig.build_civilian(lk)
		var at: Vector3 = w + Vector3((float(i) - 1.0) * 1.2, 0, 0)
		at.y = Sim.height_at(at.x, at.z)
		fig.global_position = at
		fig.rotation.y = PI
		fig.pose_idle()
		figs.append(fig)
	var mid: Vector3 = w + Vector3(0, 0.8, 0)
	await _sculpted(figs, mid + Vector3(0, 0.2, 4.0), mid)
	var front: Vector3 = -(figs[0] as Pilot).global_basis.z.normalized()
	await _photo(dir, "cloth_front", mid + front * 3.2 + Vector3(0, 0.1, 0), mid)
	var side: Vector3 = front.cross(Vector3.UP).normalized()
	await _photo(dir, "cloth_side", mid + side * 4.5 + front * 0.6, mid)
	var low: Vector3 = (figs[0] as Pilot).global_position + Vector3(0, 0.55, 0)
	await _photo(dir, "cloth_skirt_close", low + front * 1.2 + Vector3(0, 0.1, 0), low)
	# swung: as if she had stopped short from a run
	var sk: Pilot = figs[0]
	var ok_mi: bool = is_instance_valid(sk._body_mi)
	print("[cloth] her sculpted body for the swing: %s" % str(ok_mi))
	if ok_mi:
		sk.set_process(false)
		sk._body_mi.set_instance_shader_parameter("lag", sk._body_mi.global_basis.inverse() * (front * 0.10))
		await _photo(dir, "cloth_swing", mid + side * 4.5 + front * 0.6, mid)
		sk.set_process(true)
	print("[cloth] RESULT: ok")
	world.get_tree().quit()
#endregion

#region --flashshot
## Muzzle flashes, rifle to howitzer, side on and from behind the gun, and a
## cannon tracer in flight: --preset=zombies:foot --flashshot=DIR (windowed).
var _fls := ""

func tick_flash_shot() -> void:
	if _fls == "" or not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	var dir: String = _fls
	_fls = ""
	_flash_run(dir)

func _flash_run(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
	world.zombie_land.set_process(false)
	var base: Vector3 = world.walker.global_position + Vector3(0, 0, -30)
	base.y = Sim.height_at(base.x, base.z) + 2.5
	var sizes := [0.045, 0.6, 1.1, 1.7, 2.6]
	var fwd := Vector3(1, 0, 0)
	# spaced across z, firing along x, and each frozen in the middle of its
	# life: seen from over them, and from behind the guns
	for view in [["side", Vector3(3.0, 16.0, 0.5)], ["behind", Vector3(-9.0, 1.5, 0.0)]]:
		for i in sizes.size():
			var at: Vector3 = base + Vector3(0, 0, (float(i) - 2.0) * 3.0)
			Effects.muzzle_flash(world, at, fwd, float(sizes[i]))
		for i in 2:
			await world.get_tree().process_frame
		for n in world.get_children():
			if n is Effects.Flash or n is Effects.Boom:
				n.set_process(false)
		await _photo(dir, "flash_" + String(view[0]), base + (view[1] as Vector3), base + Vector3(3.0, 0, 0))
		for n in world.get_children():
			if n is Effects.Flash or n is Effects.Boom:
				n.set_process(true)
		for i in 90:
			await world.get_tree().process_frame
	# a cannon shell and a machine gun round, across the view, held still
	var sky: Vector3 = base + Vector3(0, 30, 0)
	var t1 := Effects.tracer(world, sky + Vector3(-60, 0, -3), Vector3(1000, 0, 0), world.walker, 1.0, 1)
	var t2 := Effects.mg_round(world, sky + Vector3(-60, 0, 3), Vector3(850, 0, 0), world.walker, 1.0, 1)
	for i in 4:
		await world.get_tree().physics_frame
	for tt in [t1, t2]:
		if is_instance_valid(tt):
			(tt as Node).set_physics_process(false)
	var mid: Vector3 = (t1.global_position + t2.global_position) * 0.5 if is_instance_valid(t1) and is_instance_valid(t2) else sky
	print("[flash] tracers alive %s %s" % [str(is_instance_valid(t1)), str(is_instance_valid(t2))])
	await _photo(dir, "tracers", mid + Vector3(0, 1.0, 22.0), mid)
	print("[flash] RESULT: ok")
	world.get_tree().quit()
#endregion

#region --rangepop
## --preset=range:f16 --rangepop: every range body killed by a burst of rifle
## rounds, as a player shoots them; none of them may go up into the air.
var _rp := false
var _rp_t := 0
var _rp_i := 0
## How far into the ground any of them went.
var _rp_in := 0.0

func tick_range_pop() -> void:
	if not _rp or not is_instance_valid(world.firing_range) or not is_instance_valid(world.walker):
		return
	_rp_t += 1
	if _rp_t < 120:
		return
	_rp = false
	_range_pop_run()

func _range_pop_run() -> void:
	var fr: FiringRange = world.firing_range
	var eye: Vector3 = world.walker.global_position + Vector3(0, 1.6, 0)
	var worst := Vector2.ZERO
	var gibs := 0
	for b in fr.bodies.duplicate():
		var s: Soldier = b
		if not is_instance_valid(s) or not s.alive:
			continue
		var before: Array = Ragdoll.live.duplicate()
		var idx: int = _rp_i
		_rp_i += 1
		var part: String = ["head", "torso", "leg"][idx % 3]
		var dmg: float = [34.0, 64.0, 100.0][int(idx / 3.0) % 3]
		var aim: Vector3 = s.body.head.to_global(Vector3(0, 0.1, 0)) if part == "head" else (
			s.body.torso.to_global(Vector3(0, 0.3, 0)) if part == "torso" else s.body.leg_r.to_global(Vector3(0, -0.2, 0)))
		print("[rpop] %s %s, %.0f a round" % [s.callsign, part, dmg])
		var floor_y: float = Sim.height_at(aim.x, aim.z)
		var fresh: Ragdoll = null
		var top := 0.0
		var climb := 0.0
		var who := ""
		for f in 240:
			if f < 60 and f % 5 == 0:
				var t := Effects.bullet(world, eye, (aim + Vector3(randf_range(-0.08, 0.08), randf_range(-0.1, 0.1), 0) - eye).normalized() * 900.0,
					world.walker, dmg, 0, 1.0, 1.0, 0.0011, 0.6)
				t.chip = 1.0
			await world.get_tree().physics_frame
			if fresh == null:
				for r in Ragdoll.live:
					if not before.has(r) and is_instance_valid(r):
						fresh = r
				if fresh != null:
					print("[rpop]   down at frame %d" % f)
				continue
			if not is_instance_valid(fresh):
				break
			for k in fresh.bodies:
				var rb: Ragdoll.Limb = fresh.bodies[k]
				if not is_instance_valid(rb):
					continue
				if rb.global_position.y - floor_y > top:
					top = rb.global_position.y - floor_y
					who = "%s@f%d" % [k, f]
				if rb.linear_velocity.y > climb:
					climb = rb.linear_velocity.y
					who += " v:%s@f%d" % [k, f]
			# (once he is on his way down: a man on his feet may have them in the turf)
			if fresh.him.stands().y - floor_y < 1.2:
				_rp_in = maxf(_rp_in, fresh.him.amiss().y)
		if fresh == null:
			gibs += 1
			print("[rpop] no ragdoll (alive=%s)" % str(is_instance_valid(s) and s.alive))
			continue
		print("[rpop] body: highest limb %.2f m over the ground (%s), fastest climb %.1f m/s" % [top, who, climb])
		worst = Vector2(maxf(worst.x, top), maxf(worst.y, climb))
	print("[rpop] into the ground at most %.2f m" % _rp_in)
	print("[rpop] RESULT worst %.2f m, %.1f m/s, %d without a ragdoll" % [worst.x, worst.y, gibs])
	world.get_tree().quit()
#endregion

#region --rangebodies
## The firing range's lane of bodies: there, shot, down, and up again --
## --preset=range:f16 --rangebodies=DIR (windowed).
var _rb := ""
var _rb_t := 0

func tick_range_bodies() -> void:
	if _rb == "" or not is_instance_valid(world.firing_range) or not is_instance_valid(world.walker):
		return
	_rb_t += 1
	if _rb_t < 120:
		return
	var dir: String = _rb
	_rb = ""
	_range_bodies_run(dir)

func _range_bodies_run(dir: String) -> void:
	var fr: FiringRange = world.firing_range
	var bad: Array = []
	# the class picker up over the range when it opens: out of the pictures
	if is_instance_valid(world.deploy_ui):
		world.deploy_ui.visible = false
	print("[rbody] %d bodies standing" % fr.bodies.size())
	if fr.bodies.size() != 9:
		bad.append("not nine bodies")
	var first: Node3D = fr.bodies[0]
	var mid: Vector3 = first.global_position + Vector3(0, 1.1, 0)
	var eye: Vector3 = world.walker.global_position + Vector3(0, 1.6, 0)
	await _sculpted(fr.bodies.slice(0, 3).map(func(b: Node) -> Node: return (b as Soldier).body), eye + (mid - eye) * 0.6, mid)
	await _photo(dir, "range_bodies", eye + (mid - eye) * 0.55, mid)
	# a round into the chest of each of the nearest three
	var down0: int = 0
	for i in 3:
		var b: Soldier = fr.bodies[i]
		var c: Vector3 = b.body.torso.to_global(Vector3(0, 0.3, 0))
		var t := Effects.bullet(world, eye, (c - eye).normalized() * 900.0, world.walker, 64.0, 0, 1.0, 1.0, 0.0011, 0.6)
		t.chip = 1.0
	for i in 40:
		await world.get_tree().physics_frame
	var standing := 0
	for b in fr.bodies:
		if is_instance_valid(b) and (b as Soldier).alive:
			standing += 1
	print("[rbody] after three rounds: %d of them standing, %d down" % [standing, 9 - standing])
	down0 = 9 - standing
	if down0 < 1:
		bad.append("nobody went down")
	await _photo(dir, "range_hit", eye + (mid - eye) * 0.75, mid + Vector3(0, -0.8, 0))
	# a .50 into the thigh of one still standing and the chest of another:
	# the leg off the one, holes through the other, in the bodies they fall as
	var tall: Array = []
	for b in fr.bodies:
		if is_instance_valid(b) and (b as Soldier).alive and (b as Soldier).body._skinned:
			tall.append(b)
	var aims: Array = []
	if tall.size() >= 2:
		aims = [(tall[0] as Soldier).body.leg_r.to_global(Vector3(0, -0.2, 0)),
			(tall[1] as Soldier).body.torso.to_global(Vector3(0, 0.3, 0))]
	var before: Array = Ragdoll.live.duplicate()
	for at in aims:
		var t2 := Effects.bullet(world, eye, ((at as Vector3) - eye).normalized() * 853.0, world.walker, 240.0, 0, 1.0, 3.5,
			0.0011, 1.7)
		t2.chip = 1.0
	for i in 60:
		await world.get_tree().physics_frame
	var fresh: Array = []
	for r in Ragdoll.live:
		if not before.has(r) and is_instance_valid(r):
			fresh.append(r)
	var legs_off := 0
	var holed := 0
	for r in fresh:
		var rd: Ragdoll = r
		if not rd.lost.is_empty():
			legs_off += 1
		if not rd.holes.is_empty():
			holed += 1
		print("[rbody] .50 ragdoll: lost %s, %d holes, sculpting again %s" % [str(rd.lost), rd.holes.size(),
			str(rd.sculpting())])
	if aims.size() == 2 and legs_off < 1:
		bad.append("a .50 into the thigh did not take the leg off")
	if aims.size() == 2 and holed < 1:
		bad.append("the bodies they fell as have no holes from the .50")
	# and the dead, lying, shot again with a rifle: wounded, opened up, and
	# sculpted again
	for i in 90:
		await world.get_tree().physics_frame
	var lying: Ragdoll = null
	for r in Ragdoll.live:
		if is_instance_valid(r) and (r as Ragdoll)._sitting != null and (r as Ragdoll).bodies.has("torso"):
			lying = r
			break
	if lying == null:
		bad.append("no sculpted body lying to shoot")
	else:
		var h0: int = lying.holes.size()
		var m0: int = lying.marks.size()
		var tc: Vector3 = (lying.bodies["torso"] as Node3D).global_position
		var from2: Vector3 = tc + Vector3(0.0, 2.5, 0.6)
		for i in 3:
			var t3 := Effects.bullet(world, from2, (tc + Vector3(0.03 * i, 0, 0) - from2).normalized() * 900.0,
				world.walker, 64.0, 0, 1.0, 1.0, 0.0011, 0.6)
			t3.chip = 1.0
			for f in 4:
				await world.get_tree().physics_frame
		for i in 120:
			await world.get_tree().process_frame
		print("[rbody] lying body shot: holes %d -> %d, marks %d -> %d, opened %s" % [h0, lying.holes.size(), m0,
			lying.marks.size(), str(lying.insides.keys())])
		if lying.holes.size() <= h0:
			bad.append("rounds into a body lying did not hole it")
		var path: Array = Organs.trace_in(lying.frames(), from2, tc + (tc - from2) * 0.3)
		var nm: Array = []
		for p in Organs.merged(path):
			nm.append(String(p[0]))
		print("[rbody] through the body lying: %s" % ", ".join(nm))
		if path.is_empty():
			bad.append("nothing inside the body lying for a round to go through")
		await _photo(dir, "range_lying", tc + Vector3(0.9, 1.1, 0.9), tc)
	# and up again
	print("[rbody] waiting to stand: %d, physics %d Hz, range processing %s" % [fr._stand_again.size(),
		Engine.physics_ticks_per_second, str(fr.is_processing())])
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(FiringRange.BODY_BACK * 1000.0) + 1500:
		await world.get_tree().process_frame
	print("[rbody] later: %d bodies standing" % fr.bodies.size())
	if fr.bodies.size() < 9:
		bad.append("they did not stand up again")
	print("[rbody] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --cqbdie
## In a street fight, the player shot dead, near enough the camera that he
## is sculpted; and a soldier of theirs shot through with a rifle and with a
## heavy round: --preset=cqb:foot --cqbdie (windowed). Errors are the test.
var _cd := false
var _cd_t := 0

func tick_cqb_die() -> void:
	if not _cd or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_cd_t += 1
	if _cd_t < 240:
		return
	_cd = false
	_cqb_die_run()

func _cqb_die_run() -> void:
	# on his own feet: nobody near is near while the ground is being chosen from above
	world.street_fight._on_cqb_deploy("foot")
	for i in 60:
		await world.get_tree().process_frame
	var w: Walker = world.walker
	# one of theirs, put in front of him, shot through the chest
	var foe: Soldier = null
	for n in world.get_tree().get_nodes_in_group("infantry"):
		if n is Soldier and (n as Soldier).team != 0 and (n as Soldier).alive:
			foe = n
			break
	if foe != null:
		foe.global_position = w.global_position + Vector3(0, 0, -4)
		foe.set_physics_process(false)
		for i in 400:
			await world.get_tree().process_frame
			if not is_instance_valid(foe) or not foe.alive:
				# shot by somebody else meanwhile: another of them
				foe = null
				for n in world.get_tree().get_nodes_in_group("infantry"):
					if n is Soldier and (n as Soldier).team != 0 and (n as Soldier).alive:
						foe = n
						break
				if foe == null:
					break
				foe.global_position = w.global_position + Vector3(0, 0, -4)
				foe.set_physics_process(false)
			elif foe.body._skinned:
				break
		if foe == null:
			print("[cqbdie] RESULT: none of them left")
			world.get_tree().quit()
			return
		print("[cqbdie] he is sculpted: %s" % str(foe.body._skinned))
		var bp: Pilot = foe.body
		print("[cqbdie]   look %d, skinning %s, near %s, visible %s, processing %s, skel %s, task %d, sculpting %d, cam %s" % [
			bp.civilian_look.size(), str(Pilot.skinning), str(bp._skin_near()), str(bp.is_visible_in_tree()),
			str(bp.can_process()), str(bp._skel), int(bp.sculpting()), Errand.under_way(&"body"),
			str(bp.get_viewport().get_camera_3d())])
		var c: Vector3 = foe.body.torso.to_global(Vector3(0, 0.3, 0))
		var t := Effects.bullet(world, c + Vector3(0, 0, 3), Vector3(0, 0, -900), w, 26.0, 0, 1.0, 1.0, 0.0011, 0.6)
		print("[cqbdie] rifle round at him: %s" % str(t != null))
		for i in 30:
			await world.get_tree().process_frame
		if is_instance_valid(foe):
			print("[cqbdie] his holes %d marks %d alive %s" % [foe.body.holes.size(), foe.body.marks.size(), str(foe.alive)])
		else:
			print("[cqbdie] he is down")
		for i in 90:
			await world.get_tree().process_frame
		var shown := 0
		var carved := 0
		for r in Ragdoll.live:
			if is_instance_valid(r) and (r as Ragdoll)._sk != null:
				shown += 1
				if not (r as Ragdoll).sculpting():
					carved += 1
		print("[cqbdie] ragdolls with a sculpted body: %d, carved again: %d" % [shown, carved])
	if not is_instance_valid(foe):
		foe = null
	# and him: shot dead by one of theirs, through the chest, the way it
	# happens in a fight
	var killer: Node3D = null
	for n in world.get_tree().get_nodes_in_group("infantry"):
		if n is Soldier and (n as Soldier).team != 0 and (n as Soldier).alive:
			killer = n
			break
	var wc: Vector3 = w.global_position + Vector3(0, 1.3, 0)
	print("[cqbdie] killing him (killer %s, sculpted %s)" % [str(killer != null), str(w.body._skinned)])
	for k in 4:
		Effects.bullet(world, wc + Vector3(0, 0, -3), Vector3(0, 0, 900), killer, 60.0, 1, 1.0, 1.0, 0.0011, 0.6)
		for i in 4:
			await world.get_tree().physics_frame
	print("[cqbdie] he is dead: %s" % str(w.dead))
	for i in 240:
		await world.get_tree().process_frame
	print("[cqbdie] RESULT: done")
	world.get_tree().quit()
#endregion

#region --charshot
## The character screen from the main menu, photographed, then rolled a few
## times and photographed again: --charshot=DIR (windowed).
var _cs := ""

func tick_char_shot() -> void:
	if _cs == "" or world.menu == null or not world.menu.is_inside_tree():
		return
	var dir: String = _cs
	_cs = ""
	_char_run(dir)

func _char_run(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 30:
		await world.get_tree().process_frame
	var cs: CharacterScreen = world.menu.open_character()
	world.menu.visible = true
	for k in 3:
		for i in 40:
			await world.get_tree().process_frame
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/char_%d.png" % [dir, k])
		if k == 0:
			cs._face_view = true
			cs._frame()
		else:
			cs._face_view = false
			cs._roll(k == 2)
	print("[char] RESULT: ok")
	world.get_tree().quit()
#endregion

#region --zombienet
## Survival over the network: two copies, one --host, one --join=127.0.0.1,
## each with --zombienet=host or =join. The host runs the dead; the client
## is shown them, and kills one.
##   godot --headless --path . -- --preset=zombies:foot --zombienet=host
##   godot --headless --path . -- --preset=zombies:foot --zombienet=join
var _zn := ""
var _zn_t := 0.0

var _zn_step := 0

func tick_zombie_net() -> void:
	if _zn == "" or world.net == null or not world.running:
		return
	if _zn_step == 0:
		_zn_step = 1
		if _zn == "host":
			world.net.host("f16")
			world.net.running_mission = String(Sim.mission)
			print("[znet] host: hosting %s" % Sim.mission)
		else:
			world.net.join("127.0.0.1", "f16")
			print("[znet] join: joining")
		return
	if not is_instance_valid(world.zombie_land) or world.zombie_land.lives == 0:
		return
	# both out of their cars and on foot, so each is a man to the other
	if is_instance_valid(world.tank) and _zn_step == 1:
		_zn_step = 2
		world.crew.leave_tank()
	# from when the other one is here
	if world.net.roster.size() < 2:
		return
	_zn_t += 1.0 / float(Engine.physics_ticks_per_second)
	if _zn_t < 40.0:
		return
	# the host waits on the client getting out of his car, up to as long again
	if _zn == "host" and _zn_t < 80.0 and world.get_tree().get_nodes_in_group("net_men").is_empty():
		return
	var role := _zn
	_zn = ""
	_zn_net(role)

func _zn_net(role: String) -> void:
	var land: ZombieLand = world.zombie_land
	var bad: Array = []
	var net_on: bool = Sim.net != null and Sim.net.active
	print("[znet] %s: net %s, %d of the dead here, %d other players" % [role, "on" if net_on else "OFF",
		land.zombies.size(), world.get_tree().get_nodes_in_group("net_men").size()])
	if not net_on:
		bad.append("no session")
	if role == "host":
		var others: int = world.get_tree().get_nodes_in_group("net_men").size()
		print("[znet] host: %d on foot, %d looks, %d in vehicles" % [Sim.net.foot_ghosts.size(), Sim.net.looks.size(),
			Sim.net.veh_ghosts.size()])
		# on foot or still in his car: either way he is in the session
		if others == 0 and Sim.net.veh_ghosts.is_empty():
			bad.append("the client is not here")
		var kills0: int = 0
		for z in land.zombies:
			if (z as Soldier).ghost:
				bad.append("the host has ghosts of its own dead")
				break
		# wait for the client's shot to land
		for k in Engine.physics_ticks_per_second * 20:
			await world.get_tree().physics_frame
		print("[znet] host: %d of the dead put down by others" % (land.spawned - land.zombies.size() - land.despawned - kills0))
	else:
		var ghosts: Array = []
		for z in land.zombies:
			if is_instance_valid(z) and (z as Soldier).ghost and (z as Node3D).visible:
				ghosts.append(z)
		print("[znet] join: %d pictures of the host's dead, shown" % ghosts.size())
		if ghosts.is_empty():
			bad.append("the client sees none of the host's dead")
		else:
			var g: Zombie = ghosts[0]
			var gk: int = int(g.get_meta("net_unit", -1))
			g.take_hit(500.0, world.walker)
			for k in Engine.physics_ticks_per_second * 6:
				await world.get_tree().physics_frame
			var gone: bool = not is_instance_valid(g) or not g.alive
			print("[znet] join: one shot dead here (key %d): %s on the host" % [gk, "dead" if gone else "STILL UP"])
			if not gone:
				bad.append("a kill on the client did not land on the host")
		for k in Engine.physics_ticks_per_second * 8:
			await world.get_tree().physics_frame
	print("[znet] %s RESULT: %s" % [role, "ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)])
	# the client stays a while: the host may be a few seconds behind him in
	# checking that he is there
	if role == "join":
		await world.get_tree().create_timer(45.0).timeout
	world.get_tree().quit()
#endregion


#region --zombietest
var _zt := false
var _bad: Array = []

func tick_zombie() -> void:
	if _zt and is_instance_valid(world.zombie_land) and world.zombie_land.lives > 0:
		_zt = false
		_run()

func _check(ok: bool, what: String) -> void:
	print("[zombie] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_bad.append(what)

func _frames(n: int) -> void:
	for i in n:
		await world.get_tree().physics_frame

func _secs(s: float) -> void:
	await _frames(int(s * Engine.physics_ticks_per_second))

## Somewhere dry and open, `r` metres from `from` along `ang` or near it.
func _open_spot(from: Vector3, r: float, ang: float) -> Vector3:
	for k in 24:
		var a: float = ang + float(k) * 0.4
		var p := Vector3(from.x + cos(a) * r, 0.0, from.z + sin(a) * r)
		p.y = Sim.height_at(p.x, p.z)
		if Sim.sea_surface(p.x, p.z) > p.y:
			continue
		if Obstacles.blocks(p + Vector3(0, 0.9, 0), 1.0) >= 0:
			continue
		return p
	return Vector3.INF

## Somewhere free in the middle of town `i`, where it is on the chart now.
func _town_point(land: ZombieLand, i: int) -> Vector3:
	var c: Vector2 = Scenery.current.sites[i]["c"]
	var at: Vector3 = land.free_near(Vector3(c.x, Sim.height_at(c.x, c.y), c.y))
	return at if at != Vector3.INF else Vector3(c.x, Sim.height_at(c.x, c.y), c.y)

## Stand him there, facing `face`.
func _put(w: Walker, at: Vector3, face := 0.0) -> void:
	w.global_position = Vector3(at.x, Firearm.floor_for(at + Vector3(0, 1.0, 0)), at.z)
	w.vel = Vector3.ZERO
	w.yaw = face

func _clear_dead(land: ZombieLand) -> void:
	for z in land.zombies.duplicate():
		if is_instance_valid(z):
			(z as Node).queue_free()
	land.zombies.clear()
	await _frames(2)

## Somewhere well out of any town, off the roads, on dry land, no horde near.
func _countryside(land: ZombieLand) -> Vector3:
	for k in 400:
		var p := Vector3(randf_range(-20000.0, 20000.0), 0.0, randf_range(-20000.0, 20000.0))
		p.y = Sim.height_at(p.x, p.z)
		if land._wet(p) or land.town_weight(p) > 0.0:
			continue
		if Sim.roads != null and Sim.roads.road_distance(p.x, p.z) < 600.0:
			continue
		var ok := true
		var c0: Vector2i = land.cell_of(p)
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				if bool(land.cell_info(Vector2i(c0.x + dx, c0.y + dz))["horde"]):
					ok = false
		if ok:
			return p
	return Vector3.INF

func _run() -> void:
	await _secs(1.0)
	var land: ZombieLand = world.zombie_land
	var t0 := Time.get_ticks_msec()

	# ---------------------------------------------------- how it starts
	_check(is_instance_valid(world.tank) and world.tank.is_civil() and not world.on_foot,
		"starts in the driver's seat of a car (%s)" % (world.tank.kind if is_instance_valid(world.tank) else "none"))
	var pistol: int = Firearm.index_of("pistol")
	# he is in the car: what he has is what he will have when he gets out
	world.crew.leave_tank()
	await _frames(5)
	var w: Walker = world.walker
	_check(is_instance_valid(w) and w.slots.size() == 1 and int(w.slots[0]) == pistol, "out of the car, carrying a pistol and nothing else (%s)" % str(w.slots))
	_check(w.ammo + w.spare == 2 * int(Firearm.KIT[pistol]["mag"]), "and two magazines for it (%d + %d)" % [w.ammo, w.spare])
	_check(not w.regen and w.arena == land, "his wounds do not heal by themselves; the dead hear him")
	w.ammo -= 5
	w.health = 64.0
	world.crew.enter_tank(land.car)
	await _frames(5)
	world.crew.leave_tank()
	await _frames(5)
	w = world.walker
	_check(w.ammo + w.spare == 2 * int(Firearm.KIT[pistol]["mag"]) - 5 and absf(w.health - 64.0) < 0.1,
		"in and out of the car he is the same man: same rounds, same wounds (%d, %.0f)" % [w.ammo + w.spare, w.health])
	world.crew.enter_tank(land.car)
	await _frames(5)
	var cp: Vector3 = world.tank.global_position
	var rd: float = Sim.roads.road_distance(cp.x, cp.z) if Sim.roads != null else -1.0
	_check(rd >= 0.0 and rd < 12.0, "the car is on a road (%.1f m off it) %s" % [rd, str(land.start_why)])
	_check(land.town_weight(cp) < 0.5, "outside a town, not in the middle of one (%.2f)" % land.town_weight(cp))
	_check(world.mode != null and world.mode.mode == "zombies" and world.mode.running, "the mode is running")
	_check(not ResourceLoader.exists("res://scripts/game/zombie_horde.gd"), "no waves: the wave director is gone")

	# ---------------------------------------------------- where they are
	var town_caps: Array = []
	var road_caps: Array = []
	var land_caps: Array = []
	var hordes := 0
	var wet := 0
	var n_cells := 0
	for gx in range(-60, 60, 3):
		for gz in range(-60, 60, 3):
			var info: Dictionary = land.cell_info(Vector2i(gx, gz))
			n_cells += 1
			if String(info["kind"]) == "water":
				wet += int(info["cap"])
				continue
			if bool(info["horde"]):
				hordes += 1
				continue
			match String(info["kind"]):
				"town": town_caps.append(int(info["cap"]))
				"road": road_caps.append(int(info["cap"]))
				"country": land_caps.append(int(info["cap"]))
	var mean := func(a: Array) -> float:
		var t := 0.0
		for v in a:
			t += float(v)
		return t / maxf(float(a.size()), 1.0)
	var mt: float = mean.call(town_caps)
	var mr: float = mean.call(road_caps)
	var mc: float = mean.call(land_caps)
	print("[zombie]      %d cells: town %.1f each (%d), road %.1f (%d), country %.1f (%d), %d hordes" % [
		n_cells, mt, town_caps.size(), mr, road_caps.size(), mc, land_caps.size(), hordes])
	_check(town_caps.size() > 0 and mt > 2.5 * mr and mr > mc, "thick in the towns, fewer on the roads, fewest in the fields")
	_check(hordes > 0 and float(hordes) / float(n_cells) < 0.1, "hordes here and there, not everywhere (%d of %d)" % [hordes, n_cells])
	_check(wet == 0, "none in the water")

	# ---------------------------------------------------- what they look like
	var shirts := {}
	var lost := 0
	var armless := 0
	var styles := {}
	var limps := 0
	for i in 400:
		var lk: Dictionary = Zombie.roll(i * 7919 + 13)
		shirts[(lk["shirt"] as Color).to_html()] = true
		if not (lk["lost"] as Array).is_empty():
			lost += 1
		for part in lk["lost"]:
			if String(part).begins_with("fore"):
				armless += 1
		styles[int(lk["arms"])] = true
		if float(lk["limp"]) != 0.0:
			limps += 1
	_check(shirts.size() >= 8, "dressed differently: %d shirts among 400" % shirts.size())
	_check(lost > 50 and lost < 160, "%d of 400 missing a hand or an arm (%d forearms)" % [lost, armless])
	_check(styles.size() == 4, "four ways of holding their arms (%d)" % styles.size())
	_check(limps > 100 and limps < 300, "%d of 400 dragging a leg" % limps)

	# the bodies themselves, as built
	world.crew.leave_tank()
	await _frames(10)
	w = world.walker
	w.health = 1e6
	land.set_process(false)
	await _clear_dead(land)
	var here: Vector3 = _open_spot(w.global_position, 25.0, 0.0)
	_put(w, here)
	var c_here: Vector2i = land.cell_of(here)
	var lk_reach: Dictionary = Zombie.roll(5)
	lk_reach["arms"] = 0
	lk_reach["lost"] = []
	lk_reach["limp"] = 1.0
	var lk_hang: Dictionary = Zombie.roll(6)
	lk_hang["arms"] = 2
	lk_hang["lost"] = ["fore_l", "hand_r"]
	var far1: Vector3 = _open_spot(here, 150.0, 1.0)
	var far2: Vector3 = _open_spot(here, 150.0, 2.2)
	var zr: Zombie = land._spawn(c_here, far1, lk_reach)
	var zh: Zombie = land._spawn(c_here, far2, lk_hang)
	await _frames(3)
	var ok_body: bool = true
	for z in [zr, zh]:
		var zz: Zombie = z
		if not zz.body.civilian or zz.body.has_gun() or zz.body.wound_count < 1:
			ok_body = false
	_check(ok_body, "civilian bodies, wounded, with nothing in their hands")
	_check(zh.body.lost.has("fore_l") and zh.body.lost.has("hand_r")
		and zh.body.fore_l.get_child_count() <= 2, "the one-armed one has a stump where his left forearm was")
	var hit_l: Vector2 = zh.body.bullet_hit(zh.body.fore_l.to_global(Vector3(0, -0.15, -1.0)),
		zh.body.fore_l.to_global(Vector3(0, -0.15, 1.0)))
	_check(hit_l.x == 0.0 or hit_l.x > 0.75, "a round through where his forearm was does not hit a forearm (%.2f)" % hit_l.x)

	# arms: reaching out in front, or hanging -- never round a rifle
	await _secs(2.0)
	var reach_ok := true
	var hang_ok := true
	var worst := ""
	for k in 20:
		await _frames(6)
		var to_r: Transform3D = zr.global_transform.affine_inverse()
		for wr in [zr.body.fore_l, zr.body.fore_r]:
			var p: Vector3 = to_r * (wr as Node3D).to_global(Vector3(0, -0.28, 0))
			# out in front of him and well up off his thighs (hunched, so not shoulder high)
			if p.z > -0.25 or p.y < 0.85:
				reach_ok = false
				worst = "hand at %s, arm %s, state %d, moving %.1f" % [str(p), str(zr.body.arm_l.rotation),
					zr.state, zr.vel.length()]
		var to_h: Transform3D = zh.global_transform.affine_inverse()
		var hand_r: Vector3 = to_h * zh.body.fore_r.to_global(Vector3(0, -0.28, 0))
		if hand_r.y > 1.0 or hand_r.z < -0.35:
			hang_ok = false
	_check(reach_ok, "the reaching one has both hands out in front at chest height %s" % worst)
	_check(hang_ok, "the other's arm hangs at his side")
	var tilt: float = (zr.body.torso.global_basis.y.normalized()).dot(-zr.global_basis.z.normalized())
	_check(tilt > 0.12, "hunched forward over his feet (%.2f)" % tilt)

	# the walk: slower steps, feet barely lifted, compared with a man's
	var gait := func(dead: bool) -> Array:
		var p := Pilot.new()
		if dead:
			p.build_civilian(Zombie.roll(3))
			p.shamble = 1.0
			p.limp = 1.0
		else:
			p.build()
		world.add_child(p)
		p.global_position = here + Vector3(0, 0, 400)
		p.in_move = Vector2(0.0, 2.2)
		p.in_ready = 0.0
		var hi := -INF
		var lo := INF
		var steps0: int = p.steps
		for f in 240:
			p.animate(1.0 / 60.0)
			var fr: Vector3 = p.to_local(p.foot_r.global_position)
			if f > 30:
				hi = maxf(hi, fr.y)
				lo = minf(lo, fr.y)
		var out: Array = [p.steps - steps0, hi - lo]
		p.queue_free()
		return out
	var g_man: Array = gait.call(false)
	var g_dead: Array = gait.call(true)
	print("[zombie]      4 s at 2.2 m/s: a man %d steps, feet up %.2f; the dead %d steps, feet up %.2f" % [
		g_man[0], g_man[1], g_dead[0], g_dead[1]])
	_check(int(g_dead[0]) < int(g_man[0]) * 0.85, "the dead take slower, longer steps")
	_check(float(g_dead[1]) < float(g_man[1]) * 0.85, "and hardly lift the bad foot")

	# ---------------------------------------------------- what they notice
	await _clear_dead(land)
	var face := 0.0
	_put(w, here, face)
	var fwd := Vector3(-sin(face), 0.0, -cos(face))
	# one in front of him, facing him; one behind him, facing away
	var ahead: Vector3 = here + fwd * 38.0
	var behind: Vector3 = here - fwd * 38.0
	ahead.y = Firearm.floor_for(ahead + Vector3(0, 1.0, 0))
	behind.y = Firearm.floor_for(behind + Vector3(0, 1.0, 0))
	var za: Zombie = land._spawn(c_here, ahead)
	var zb: Zombie = land._spawn(c_here, behind)
	za.yaw = face + PI
	zb.yaw = face + PI
	za.home = ahead
	zb.home = behind
	var seen_ok: bool = Firearm.can_see(ahead + Vector3(0, 1.6, 0), here + Vector3(0, 1.6, 0))
	# held where they are and as they face: what each notices from there
	za.set_process(false)
	zb.set_process(false)
	await _frames(2)
	za._sense()
	zb._sense()
	if seen_ok:
		_check(za.target == w, "the one in front of him at 38 m sees him")
	else:
		print("[zombie]      (no clear line to the one in front: sight not tested)")
	_check(zb.target == null, "the one behind him, facing away, does not")
	w.crouching = true
	za.target = null
	za._sense()
	_check(za.target == null, "crouched, the one in front does not pick him out at 38 m")
	w.crouching = false
	za.set_process(true)
	zb.set_process(true)
	land.heard(w.global_position, 0, 75.0)
	await _secs(1.0)
	_check(zb.state == Soldier.HUNT or zb.target == w, "a shot brings the one behind him (state %d)" % zb.state)
	# they come, and they bite
	var hp0: float = w.health
	var bitten := -1.0
	for i in 120 * 60:
		await world.get_tree().physics_frame
		if w.health < hp0 - 1.0:
			bitten = float(i) / 120.0
			break
	_check(bitten >= 0.0, "they reach him and bite (%.1f s)" % bitten)

	# he gets away: out of sight and far off, they forget him
	var gone_to: Vector3 = _open_spot(here, 260.0, 0.7)
	_put(w, gone_to)
	await _secs(Zombie.FORGET + 4.0)
	var still := 0
	for z in [za, zb]:
		if is_instance_valid(z) and (z as Zombie).target == w:
			still += 1
	_check(still == 0, "two hundred and sixty metres off, they lose him (%d still after him)" % still)

	# one that finds him calls the others near it
	await _clear_dead(land)
	_put(w, here, face)
	var zc: Zombie = land._spawn(c_here, ahead)
	zc.yaw = face + PI
	zc.home = ahead
	var side_p: Vector3 = ahead + Vector3(fwd.z, 0, -fwd.x) * 14.0
	side_p.y = Firearm.floor_for(side_p + Vector3(0, 1.0, 0))
	var zd: Zombie = land._spawn(c_here, side_p)
	zd.yaw = face           # looking away from him
	zd.home = side_p
	await _secs(2.5)
	if zc.target == w:
		_check(zd.target == w or zd.state == Soldier.HUNT, "the one beside it comes too when it moans (state %d)" % zd.state)

	# ---------------------------------------------------- run over
	await _clear_dead(land)
	land.set_process(true)
	world.crew.enter_tank(land.car)
	await _frames(5)
	var car: Tank = land.car
	var road_at: Vector3 = car.global_position
	var cfwd: Vector3 = -car.global_basis.z
	var zv: Zombie = land._spawn(land.cell_of(road_at), road_at + cfwd * 9.0 + Vector3(0, 0.2, 0))
	zv.set_process(false)
	var k0: int = land.kills
	for i in 90:
		car.linear_velocity = cfwd * 14.0
		await world.get_tree().physics_frame
		if not is_instance_valid(zv) or not zv.alive:
			break
	_check(not is_instance_valid(zv) or not zv.alive, "driven into, it goes down")
	_check(land.kills == k0 + 1, "and it is counted to you (%d)" % (land.kills - k0))
	car.linear_velocity = Vector3.ZERO
	await _secs(1.0)

	# ---------------------------------------------------- the dead as you go
	world.crew.leave_tank()
	await _frames(5)
	w = world.walker
	w.health = 1e6
	w.regen = false
	var sites: Array = Scenery.current.sites
	var ti := 0
	for k in sites.size():
		if float(sites[k].get("r", 0.0)) > float(sites[ti].get("r", 0.0)):
			ti = k
	var town: Dictionary = sites[ti]
	# Read again every time it is wanted: the biggest town can be a couple of
	# hundred kilometres from where the car started, and going there moves the
	# chart, which renumbers the world but not a position kept in here.
	var in_town: Vector3 = _town_point(land, ti)
	await _clear_dead(land)
	_put(w, in_town)
	var near_spawn := 0
	var seen := {}
	for i in 120 * 12:
		await world.get_tree().physics_frame
		for z in land.zombies:
			if not seen.has(z):
				seen[z] = true
				var dz: float = (z as Zombie).global_position.distance_to(w.global_position)
				# put down nearer than allowed (they have had a tick to walk)
				if dz < ZombieLand.SPAWN_MIN - 3.0:
					near_spawn += 1
		# this is a count, not a fight
		w.health = 1e6
	var town_n: int = land.zombies.size()
	_check(near_spawn == 0, "none put down within %d m of him (%d were)" % [int(ZombieLand.SPAWN_MIN), near_spawn])
	var field: Vector3 = _countryside(land)
	await _clear_dead(land)
	_put(w, field)
	for i in 120 * 12:
		await world.get_tree().physics_frame
		w.health = 1e6
	var field_n: int = land.zombies.size()
	print("[zombie]      round him after 12 s: %d in %s, %d out in the country" % [town_n, String(town.get("name", "town")), field_n])
	_check(town_n > field_n * 2 and town_n >= 12, "a town has far more of them about than the fields")
	_check(land.zombies.size() <= ZombieLand.MAX_ALIVE, "never more than %d at once" % ZombieLand.MAX_ALIVE)
	# back to town, then away: the ones left behind are taken away
	in_town = _town_point(land, ti)
	_put(w, in_town)
	await _secs(8.0)
	var before: int = land.despawned
	in_town = _town_point(land, ti)
	var far_away: Vector3 = _open_spot(in_town, 1500.0, 0.3)
	_put(w, far_away)
	await _secs(3.0)
	var left_far := 0
	for z in land.zombies:
		if (z as Zombie).global_position.distance_to(w.global_position) > ZombieLand.DESPAWN_R + 10.0 \
				and not is_instance_valid((z as Zombie).target):
			left_far += 1
	_check(land.despawned > before and left_far == 0, "a kilometre and a half on, the ones behind are gone (%d taken away)" % [
		land.despawned - before])
	# the dead you killed stay dead there
	in_town = _town_point(land, ti)
	var tinfo: Dictionary = land.cell_info(land.cell_of(in_town))
	tinfo["dead"] = int(tinfo["cap"])
	var refill := 0
	_put(w, in_town)
	await _clear_dead(land)
	await _secs(3.0)
	for z in land.zombies:
		if (z as Zombie).cell == land.cell_of(in_town):
			refill += 1
	_check(refill == 0, "a cleared part of town stays clear (%d came back)" % refill)
	tinfo["dead"] = 0

	# ---------------------------------------------------- loot
	in_town = _town_point(land, ti)
	var stocked := false
	var stock_why := ""
	for i in 120 * 90:
		await world.get_tree().physics_frame
		w.health = 1e6
		if i % 120 == 0:
			var n_live := 0
			for e in land.loot.placed:
				if is_instance_valid(e[3]):
					n_live += 1
			# every town set standing near him stocked, and something lying in them
			var pending := false
			var mine: TownSet = null
			for t in TownSet.live:
				if is_instance_valid(t) and Vector2(in_town.x - (t as TownSet).centre.x,
						in_town.z - (t as TownSet).centre.y).length() < TownSet.HALF:
					mine = t
			if mine == null or mine.building or not land.loot._stocked.has(mine):
				pending = true
			stock_why = "%d live sets, his %s, %d lying" % [TownSet.live.size(),
				"none" if mine == null else ("building" if mine.building else
				("stocked" if land.loot._stocked.has(mine) else "waiting")), n_live]
			if n_live > 0 and not pending:
				stocked = true
				break
	_check(stocked, "the town's buildings are stocked once it is standing (%s)" % stock_why)
	if stocked:
		var kinds := {}
		var weapons := 0
		var inside := 0
		var on_ground_floor := 0
		var lying: Array = []
		for e in land.loot.placed:
			if is_instance_valid(e[3]):
				lying.append(e)
		for e in lying:
			kinds[String(e[0])] = int(kinds.get(String(e[0]), 0)) + 1
			if not String(e[2]) in ["ammo", "medkit"]:
				weapons += 1
			var at: Vector3 = e[1]
			if absf(at.y - Sim.height_at(at.x, at.z)) < 1.0:
				on_ground_floor += 1
			var in_one := false
			for ts in TownSet.live:
				for room in ZombieLoot.rooms_of(ts):
					var rc: Vector3 = room[0]
					var hv: Vector2 = room[1]
					var lp: Vector3 = Basis(Vector3.UP, float(room[2])).inverse() * (at - rc)
					if absf(lp.x) < hv.x and absf(lp.z) < hv.y:
						in_one = true
			if in_one:
				inside += 1
			else:
				var near_s := ""
				var nd := INF
				for ts2 in TownSet.live:
					for room2 in ZombieLoot.rooms_of(ts2):
						var d2: float = Vector2(at.x - (room2[0] as Vector3).x, at.z - (room2[0] as Vector3).z).length()
						if d2 < nd:
							nd = d2
							var lp2: Vector3 = Basis(Vector3.UP, float(room2[2])).inverse() * (at - (room2[0] as Vector3))
							near_s = "room %s half %s yaw %.2f, at %s in it; shell %s" % [str(room2[0]), str(room2[1]), float(room2[2]), str(lp2),
								("half %s" % str((room2[3] as BuildingShell).half)) if room2[3] != null else "none"]
				print("[zombie]      outside: %s %s at %s, %.1f m over the ground; nearest %s" % [e[0], e[2], str(at), at.y - Sim.height_at(at.x, at.z), near_s])
		print("[zombie]      stocked: %s; %d weapons" % [str(kinds), weapons])
		_check(kinds.has("house") and kinds.has("police"), "houses and the police station have things in them")
		_check(weapons > 0, "weapons among it")
		_check(inside >= lying.size() - int(kinds.get("military", 0)),
			"all of it inside buildings, but what is round the army trucks (%d of %d)" % [inside, lying.size()])
		# on every floor, not the ground floor only
		_check(on_ground_floor > 0 and on_ground_floor < lying.size(),
			"on the ground floor and upstairs (%d of %d on the ground floor)" % [on_ground_floor, lying.size()])
		var lasting := true
		for n in world.get_tree().get_nodes_in_group("pickups"):
			if n is Firearm.Drop and (n as Firearm.Drop).life < 1e6:
				lasting = false
		_check(lasting, "what is found does not vanish after a minute")
	# picked up: a long gun goes beside the pistol, a box is rounds, a kit is health
	var d := Firearm.Drop.new()
	d.kit = "shotgun"
	d.rounds = 4
	d.life = INF
	world.add_child(d)
	d.global_position = w.global_position
	w._take(d)
	_check(w.slots.size() == 2 and w.slots.has(pistol) and w.slots.has(Firearm.index_of("shotgun")),
		"a shotgun goes beside the pistol, not in place of it (%s)" % str(w.slots))
	# (a file of JSON gives every number back as 4.0)
	land.stow(w)
	var read_back: Dictionary = JSON.parse_string(JSON.stringify(land.kit))
	_check(land._kit_ok(read_back) and (read_back["slots"] as Array).has(pistol),
		"kept in a file and read back, the guns are still his (%s)" % str(read_back["slots"]))
	var spare0: int = w.spare
	var box := ZombieLoot.Supply.new()
	box.what = "ammo"
	world.add_child(box)
	box.global_position = w.global_position
	w._take(box)
	_check(w.spare > spare0, "an ammunition box is rounds (%d -> %d)" % [spare0, w.spare])
	w.health = 30.0
	var kit := ZombieLoot.Supply.new()
	kit.what = "medkit"
	world.add_child(kit)
	kit.global_position = w.global_position
	w._take(kit)
	_check(w.health > 70.0, "a first aid kit is health (%.0f)" % w.health)

	# ---------------------------------------------------- the cost of them
	var cost := func(secs: float) -> float:
		var work := 0.0
		var n := 0
		for i in int(secs * 120.0):
			await world.get_tree().physics_frame
			w.health = 1e6
			work += (Performance.get_monitor(Performance.TIME_PROCESS)
				+ Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
			n += 1
		return work / maxf(float(n), 1.0)
	await _secs(4.0)
	var n_about: int = land.zombies.size()
	Sim.profiling = true
	Sim.prof_reset()
	var with_ms: float = await cost.call(4.0)
	var top: Array = Sim.prof_report().slice(0, 8)
	Sim.profiling = false
	land.set_process(false)
	await _clear_dead(land)
	await _secs(1.0)
	var without_ms: float = await cost.call(3.0)
	land.set_process(true)
	print("[zombie]      %d about: %.2f ms of process + physics a frame; %.2f ms with none (headless)" % [
		n_about, with_ms, without_ms])
	for e in top:
		print("[zombie]        %s %.0f us a frame (%d)" % [e[0], float(e[1]), int(e[2])])

	# ---------------------------------------------------- dying, and again
	var lives0: int = land.lives
	# the next life near here, so this town and what is in it stays standing
	in_town = _town_point(land, ti)
	land.start_at = _open_spot(in_town, 420.0, 2.0)
	var loot_n: int = world.get_tree().get_nodes_in_group("pickups").size()
	w.health = 10.0
	w.take_hit(500.0, null)
	await _frames(10)
	_check(String(world.mode.result).begins_with("YOU DIED"), "killed: '%s'" % world.mode.result)
	await _secs(ZombieLand.RESPAWN + 1.5)
	_check(land.lives == lives0 + 1, "back again (life %d)" % land.lives)
	_check(is_instance_valid(world.tank) and world.tank.is_civil() and not world.on_foot,
		"in a car again")
	world.crew.leave_tank()
	await _frames(5)
	_check(is_instance_valid(world.walker) and world.walker.slots == [pistol] and world.walker.health >= 99.0,
		"as somebody new: a pistol and nothing else, unhurt (%s)" % (str(world.walker.slots) if is_instance_valid(world.walker) else "-"))
	_check(String(world.mode.result) == "" and world.mode.running, "and the game goes on")
	_check(world.get_tree().get_nodes_in_group("pickups").size() >= loot_n - 1,
		"what was lying about is still lying about")

	print("[zombie] %.0f s" % (float(Time.get_ticks_msec() - t0) * 0.001))
	print("[zombie] RESULT: %s" % ("ok" if _bad.is_empty() else "FAILED — " + "; ".join(_bad)))
	world.get_tree().quit()
#endregion


#region --survivalcheck
## A dedicated server's survival, from a player's side: what the server kept
## of him, building (each kind of piece asked for, put up by the server, one
## taken down again), the loot it sends, and his state reported back.
##   server/run.sh --netport=27215 --savedir=/tmp/saves
##   godot --headless --path . -- --join=127.0.0.1:27215 --survivalcheck
## Run it twice against the same saves: the second time he is back where he
## was, and what he built is still standing.
var _sc := false

func tick_survival_check() -> void:
	if not _sc or not is_instance_valid(world.zombie_land):
		return
	var zl: ZombieLand = world.zombie_land
	if not zl.remote or zl._awaiting >= 0.0 or zl.lives == 0:
		return
	if not is_instance_valid(world.walker) and not is_instance_valid(world.tank):
		return
	_sc = false
	_sc_run()

func _sc_run() -> void:
	var zl: ZombieLand = world.zombie_land
	var bad: Array = []
	print("[survival] restored: life %d, %d killed, %.0f s alive, %s" % [zl.lives, zl.kills, zl.life_t,
		"in a car" if is_instance_valid(world.tank) else "on foot"])
	await _secs(4.0)
	var standing: int = zl.builds.recs.size()
	print("[survival] %d pieces already standing near him" % standing)
	if is_instance_valid(world.tank):
		world.crew.leave_tank()
		await _secs(2.0)
	var w: Walker = world.walker
	var at: Vector3 = w.global_position
	var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
	var side := Vector3(fwd.z, 0.0, -fwd.x)
	var kinds := ["wall", "wall_window", "floor", "stairs", "p_crates", "p_car", "m_lamp", "barrel"]
	var asked := 0
	for i in kinds.size():
		var k: String = kinds[i]
		var done := false
		for tries in 6:
			var spot: Vector3 = at + fwd * (6.0 + float(tries) * 2.0) + side * (float(i) * 3.5 - 12.0)
			spot.y = Sim.height_at(spot.x, spot.z)
			var sn: Array = BuildCatalog.snap(k, spot, 1 if k == "stairs" else 0)
			if zl.builds.why_not(k, sn[0], float(sn[1])) != "":
				continue
			var why: String = zl.builds.request(k, sn[0], float(sn[1]), i % BuildCatalog.MATERIALS.size(), i, i)
			print("[survival] build %s at %s: %s" % [k, str((sn[0] as Vector3).round()), "asked" if why == "" else why])
			if why == "":
				asked += 1
				done = true
			break
		if not done:
			print("[survival] no clear spot for %s" % k)
	await _secs(3.0)
	var got: int = zl.builds.count_of(Builds.my_tag())
	print("[survival] %d asked, %d of his standing now" % [asked, got])
	if asked == 0 or got < asked:
		bad.append("the server did not put up what was asked for")
	# one taken down again
	var mine := -1
	for id in zl.builds.recs:
		if String(zl.builds.recs[id].get("o", "")) == Builds.my_tag():
			mine = int(id)
	if mine >= 0:
		zl.builds.request_remove(mine)
		await _secs(2.0)
		print("[survival] took down %d: %s" % [mine, "gone" if not zl.builds.recs.has(mine) else "STILL THERE"])
		if zl.builds.recs.has(mine):
			bad.append("a piece of his did not come down")
	print("[survival] %d loot items sent to him" % Sim.net.survival.loot_nodes.size())
	Sim.net.survival.push(zl.record())
	await _secs(2.0)
	print("[survival] RESULT: %s" % ("ok" if bad.is_empty() else "BAD " + ", ".join(PackedStringArray(bad))))
	world.get_tree().quit()
#endregion
