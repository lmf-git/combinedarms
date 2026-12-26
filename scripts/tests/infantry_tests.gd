class_name InfantryTests
extends TestSuite
## On foot: the street fight, small arms, the firing range and walking.
##
## Command-line tests, split out of `world.gd`: see `TestHarness`.

## Claims the command-line flags this group owns; false if `a` is not one.
func parse_arg(a: String) -> bool:
	if a.begins_with("--fparms="):
		_fpa = a.substr(9)
		world.street_fight.skip_deploy = true
		return true
	if a.begins_with("--pronescope="):
		_psc = a.substr(13)
		world.street_fight.skip_deploy = true
		return true
	if a == "--rideend":
		_ren = true
		world.street_fight.skip_deploy = true
		return true
	if a.begins_with("--ridestart="):
		_rst = a.substr(12)
		world.street_fight.skip_deploy = true
		return true
	if a == "--scopesharp":
		_ssh = true
		world.street_fight.skip_deploy = true
		return true
	if a.begins_with("--farbody="):
		_fbd = a.substr(10)
		world.street_fight.skip_deploy = true
		return true
	if a.begins_with("--mgltest="):
		_mgl = a.substr(10)
		world.street_fight.skip_deploy = true
		return true
	if a == "--obstest":
		_obs_test = true
	elif a == "--gibtest":
		_gib_test = true
	elif a == "--roundtest":
		_round_test = true
	elif a == "--pronetest":
		_prone_test = true
	elif a == "--yawtest":
		_yaw_test = true
	elif a == "--zoomtest":
		_zoom_test = true
	elif a == "--armstest":
		_arms_test = true
	elif a.begins_with("--armstest="):
		_arms_test = true
		_arms_only = a.substr(11).split(",")
	elif a == "--steadytest":
		_steady_test = true
	elif a == "--copilottest":
		_nade_test = true
		_copilot_test = true
	elif a == "--nadetest":
		_nade_test = true
	elif a == "--holdfire":
		_holdfire = true
	elif a == "--holdnade":
		_holdnade = true
	elif a == "--holdcar":
		_holdcar = true
	elif a == "--holdscan":
		_holdscan = true
	elif a == "--seatwalk":
		_seatwalk = true
	elif a == "--zerotest":
		_zero_test = true
	elif a == "--ladderfall":
		_ladder_fall = true
	elif a == "--ruintest":
		_wreck_test = true
	elif a == "--hangtest":
		_hang_test = true
	elif a == "--mortartest":
		_mortar_test = true
	elif a == "--rigtest":
		_rig_test = true
	elif a == "--facadetest":
		_facade_test = true
	elif a == "--cratertest":
		_cr_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--cratershot="):
		_cr_test = true
		_rig_shot = a.substr(13)
		world.street_fight.skip_deploy = true
	elif a == "--nointeriors":
		TownSet.interiors_on = false
	elif a == "--nofurniture":
		Furnish.on = false
	elif a == "--floorsbench":
		_fl_test = true
		_fl_bench_only = true
		world.street_fight.skip_deploy = true
	elif a == "--floorstest":
		_fl_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--floorshot="):
		_fl_test = true
		_fl_shot = a.substr(12)
		world.street_fight.skip_deploy = true
	elif a == "--lobtest":
		_lb_test = true
		world.street_fight.skip_deploy = true
	elif a == "--javelintest":
		_jv_test = true
	elif a == "--pointstest":
		_pt_test = true
		world.street_fight.skip_deploy = true
	elif a == "--aitest":
		_ai_test = true
		world.street_fight.skip_deploy = true
	elif a == "--flaretest":
		_flare_test = true
		world.street_fight.skip_deploy = true
	elif a == "--recordtest":
		_record_test = true
		world.street_fight.skip_deploy = true
	elif a == "--kittest":
		_kit_test = true
		world.street_fight.skip_deploy = true
	elif a == "--quadtest":
		_quad_test = true
		world.street_fight.skip_deploy = true
	elif a == "--harmtest":
		_harm_test = true
		world.street_fight.skip_deploy = true
	elif a == "--equiptest":
		_eq_test = true
		world.street_fight.skip_deploy = true
	elif a == "--marktest":
		_mk_test = true
		world.street_fight.skip_deploy = true
	elif a == "--flinchtest":
		_fh_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--flinchshot="):
		_fh_test = true
		_fl_shot = a.substr(13)
		world.street_fight.skip_deploy = true
	elif a == "--knifetest":
		_kn_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--knifeshot="):
		_kn_test = true
		_fl_shot = a.substr(12)
		world.street_fight.skip_deploy = true
	elif a == "--gundeath":
		_gd_test = true
		world.street_fight.skip_deploy = true
	elif a == "--ragshot":
		_rs_test = true
		world.street_fight.skip_deploy = true
	elif a == "--ragstress":
		_rag_stress = true
	elif a == "--ragpop":
		_rag_pop = true
	elif a == "--binotest":
		_bino_test = true
		world.street_fight.skip_deploy = true
	elif a == "--deployhold":
		_dh_test = true
		world.street_fight.skip_deploy = true
	elif a == "--ridedeath":
		_ride_death = true
		world.street_fight.skip_deploy = true
	elif a == "--furntest":
		_furn_test = true
	elif a == "--glasstest":
		_glass_test = true
		world.street_fight.skip_deploy = true
	elif a == "--racetest":
		_race_test = true
	elif a == "--railtest":
		_race_test = true
		_rail_test = true
	elif a == "--cargunstest":
		_race_test = true
		_car_guns_test = true
	elif a == "--policetest":
		_race_test = true
		_police_test = true
	elif a.begins_with("--carpose"):
		_race_test = true
		_car_pose = a.substr(10) if a.begins_with("--carpose=") else ""
		_car_pose_test = true
	elif a == "--busttest":
		_race_test = true
		_bust_test = true
	elif a == "--wheeltest":
		_wheel_test = true
	elif a == "--benchtest":
		_bench_test = true
	elif a == "--covertest":
		_cover_test = true
	elif a.begins_with("--covertest="):
		_cover_test = true
		_cover_shot = a.substr(12)
		world.street_fight.skip_deploy = true
	elif a == "--doortest":
		_door_test = true
	elif a == "--crashtest":
		_race_test = true
		_crash_test = true
	elif a == "--raceself":
		_race_test = true
		_race_self = true
	elif a == "--runovertest":
		_drive_test = true
		_runover = true
	elif a.begins_with("--tankertest"):
		_drive_test = true
		_tanker_test = true
		_tanker_dir = a.trim_prefix("--tankertest").trim_prefix("=")
	elif a.begins_with("--smoketest"):
		_drive_test = true
		_smoke_test = true
		_tanker_dir = a.trim_prefix("--smoketest").trim_prefix("=")
	elif a == "--slidetest":
		_drive_test = true
		_slide_test = true
	elif a == "--turntest":
		_turn_test = true
	elif a == "--drivetest":
		_drive_test = true
		world.street_fight.skip_deploy = true
	elif a == "--carstest":
		_car_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--propshot="):
		_car_test = true
		_prop_all = true
		_fl_shot = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--wreckshot="):
		# the same pictures of the street's cars, each wrecked a different way
		_car_test = true
		_wreck_shot = true
		_fl_shot = a.substr(12)
		world.street_fight.skip_deploy = true
	elif a == "--feedtest":
		_feed_test = true
	elif a.begins_with("--feedshot="):
		_feed_test = true
		_feed_shot = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--fenceshot="):
		_fence_shot = a.substr(12)
	elif a.begins_with("--carshot="):
		_car_test = true
		_fl_shot = a.substr(10)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--furnishshot="):
		_fu_shot = a.substr(14)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--nightshot="):
		_night_shot = a.substr(12)
		world.street_fight.skip_deploy = true
	elif a == "--lidtest":
		_lid_test = true
	elif a.begins_with("--lidshot="):
		_lid_test = true
		_fl_shot = a.substr(10)
		world.street_fight.skip_deploy = true
	elif a == "--chiptest":
		_chip_test = true
	elif a == "--shelltest":
		_st_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--gunlineup="):
		_lineup = a.substr(12)
	elif a.begins_with("--handshot="):
		_handshot = a.substr(11)
	elif a.begins_with("--boltshot="):
		_boltshot = a.substr(11)
	elif a.begins_with("--cockpitshots="):
		_cockpitshots = a.substr(15)
	elif a == "--sunland":
		_sun_land = 1
	elif a == "--soundtest":
		_sound_test = true
	elif a == "--gathertest":
		_gather_test = true
	elif a == "--cragtest":
		_crag_test = true
	elif a.begins_with("--cragshot="):
		_crag_test = true
		_crag_shot = a.substr(11)
	elif a == "--carstagetest":
		_cs_test = true
		world.street_fight.skip_deploy = true
	elif a == "--crushtest" or a == "--fuelkill" or a.begins_with("--floortest") \
				or a == "--refall" or a.begins_with("--openbench") or a.begins_with("--loadshots="):
		_kt_test = a.substr(2)
		world.street_fight.skip_deploy = true
		return true
	elif a == "--towertest":
		_tw_test = true
		world.street_fight.skip_deploy = true
	elif a == "--towershow" or a.begins_with("--towershow="):
		_tw_show = true
		_tw_shots = a.get_slice("=", 1) if a.contains("=") else ""
		world.street_fight.skip_deploy = true
	elif a == "--collapseprof":
		_cp_test = true
		world.street_fight.skip_deploy = true
	elif a == "--holetest":
		_hole_test = true
	elif a == "--dolltest":
		_doll_test = true
	elif a == "--hitboxtest":
		_hitbox_test = true
	elif a.begins_with("--dollshot="):
		_doll_test = true
		_rig_shot = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--holeshot="):
		_hole_test = true
		_rig_shot = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--facadeshot="):
		_facade_test = true
		_rig_shot = a.substr(13)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--rigshot="):
		# windowed: also photograph the scaffold and the crane before and after
		_rig_test = true
		_rig_shot = a.substr(10)
		world.street_fight.skip_deploy = true
	elif a == "--resttest":
		_rest_test = true
	elif a == "--slowtest":
		_slow_test = true
	elif a == "--grenadeshot":
		_gshot_test = true
	elif a.begins_with("--restshot="):
		# windowed: also photograph him from the side at each box, into DIR
		_rest_test = true
		_rest_shot = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--stalltest="):
		_stall_id = a.substr(12)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--gunshots="):
		# windowed, --preset=cqb:foot: call the AC-130 and photograph the
		# gunner's screen at set times after it, into DIR
		_gunshot_dir = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a == "--balltest":
		_ball_test = true
	elif a == "--boundstest":
		_bounds_test = true
	elif a == "--steertest":
		# with --preset=ground:veh:KIND --cqbtest: which way does right turn it
		_steer_test = true
		world.street_fight._cqb_test = true
	elif a == "--cqbtest":
		# with --preset=cqb: watch a street fight run and say what happened
		world.street_fight._cqb_test = true
	elif a.begins_with("--cqbfix="):
		_cqb_fix = a.substr(9)
	elif a == "--aimtest":
		_aim_test = true
	elif a.begins_with("--dotshot="):
		_dot_shot = a.substr(10)
		world.street_fight.skip_deploy = true
	elif a == "--sighttest":
		_sight_test = true
	else:
		return false
	return true


#region --obstest
## The obstacle grid against every box, one by one, round a real town.
var _obs_test := false

func tick_obs() -> void:
	if _obs_test and is_instance_valid(world.cqb):
		_obs_test = false
		_run_obs_test()

## The obstacle grid answers from the cells a query touches; this asks the same
## questions of every box in the field, one at a time, and compares. Points,
## padded points, feet, floors, roofs, rifle-round steps and sight lines across
## the town, plus a few long lines out of it.
func _run_obs_test() -> void:
	var c := Vector3(world.cqb.centre.x, 0.0, world.cqb.centre.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad: Array = []
	var n_ent: int = Obstacles._dead.size()
	var inside := func(id: int, p: Vector3, r: float, feet: bool) -> bool:
		var b: int = id * Obstacles.STRIDE
		var e: PackedFloat32Array = Obstacles._ent
		var dy: float = p.y - e[b + 1]
		if feet:
			if dy < -1.85 or dy >= e[b + 4] - 0.02:
				return false
		elif dy < -r or dy > e[b + 4] + r:
			return false
		var dx: float = p.x - e[b]
		var dz: float = p.z - e[b + 2]
		var lx: float = dx * e[b + 6] + dz * e[b + 7]
		var lz: float = -dx * e[b + 7] + dz * e[b + 6]
		return absf(lx) <= e[b + 3] + r and absf(lz) <= e[b + 5] + r
	var seg_ref := func(a: Vector3, z: Vector3) -> float:
		var best := 1.0
		var d: Vector3 = z - a
		var e: PackedFloat32Array = Obstacles._ent
		for id in n_ent:
			# rounds and sight stop on soft entries too
			if Obstacles._dead[id] == Obstacles.GONE:
				continue
			var b: int = id * Obstacles.STRIDE
			var cs: float = e[b + 6]
			var sn: float = e[b + 7]
			var ox: float = a.x - e[b]
			var oz: float = a.z - e[b + 2]
			var p3 := Vector3(ox * cs + oz * sn, a.y - e[b + 1], -ox * sn + oz * cs)
			var v3 := Vector3(d.x * cs + d.z * sn, d.y, -d.x * sn + d.z * cs)
			var lo := Vector3(-e[b + 3], 0.0, -e[b + 5])
			var hi := Vector3(e[b + 3], e[b + 4], e[b + 5])
			var t0 := 0.0
			var t1 := best
			var miss := false
			for ax in 3:
				if absf(v3[ax]) < 1e-7:
					if p3[ax] < lo[ax] or p3[ax] > hi[ax]:
						miss = true
						break
				else:
					var ta: float = (lo[ax] - p3[ax]) / v3[ax]
					var tb: float = (hi[ax] - p3[ax]) / v3[ax]
					t0 = maxf(t0, minf(ta, tb))
					t1 = minf(t1, maxf(ta, tb))
					if t0 > t1:
						miss = true
						break
			if not miss:
				best = t0
		return best
	var counts := {"hit": 0, "blocks": 0, "floor": 0, "top": 0, "step": 0, "sight": 0, "long": 0}
	var t_new := 0
	for i in 3000:
		var p := Vector3(c.x + rng.randf_range(-150, 150), 0.0, c.z + rng.randf_range(-150, 150))
		p.y = Sim.height_at(p.x, p.z) + rng.randf_range(-0.5, 14.0)
		var r: float = [0.0, 0.36, 1.0, 4.2, 9.0][i % 5]
		var want_hit := false
		var want_feet := false
		var want_top := -1e9
		var want_floor := -1e9
		for id in n_ent:
			if Obstacles._dead[id] != 0:
				continue
			if not want_hit and inside.call(id, p, r, false):
				want_hit = true
			if not want_feet and inside.call(id, p, r, true):
				want_feet = true
			var b: int = id * Obstacles.STRIDE
			var e: PackedFloat32Array = Obstacles._ent
			if inside.call(id, Vector3(p.x, e[b + 1] + 0.01, p.z), 0.0, false):
				var top: float = e[b + 1] + e[b + 4]
				want_top = maxf(want_top, top)
				if top <= p.y + 0.55:
					want_floor = maxf(want_floor, top)
		var t0 := Time.get_ticks_usec()
		var got_hit: bool = Obstacles.hit(p, r) >= 0
		var got_feet: bool = Obstacles.blocks(p, r) >= 0
		var got_top: float = Obstacles.top_at(p.x, p.z)
		var got_floor: float = Obstacles.floor_under(p.x, p.z, p.y)
		t_new += Time.get_ticks_usec() - t0
		counts["hit"] += int(got_hit)
		counts["blocks"] += int(got_feet)
		counts["top"] += int(got_top > -1e8)
		counts["floor"] += int(got_floor > -1e8)
		if got_hit != want_hit:
			bad.append("hit(%s, %.2f): grid %s, every box %s" % [str(p), r, got_hit, want_hit])
		if got_feet != want_feet:
			bad.append("blocks(%s, %.2f): grid %s, every box %s" % [str(p), r, got_feet, want_feet])
		if absf(got_top - want_top) > 1e-3:
			bad.append("top_at(%s): grid %.3f, every box %.3f" % [str(p), got_top, want_top])
		if absf(got_floor - want_floor) > 1e-3:
			bad.append("floor_under(%s): grid %.3f, every box %.3f" % [str(p), got_floor, want_floor])
		# a rifle round's step, a sight line across town, and a long line out
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized()
		var q: Vector3 = Vector3(c.x + rng.randf_range(-150, 150), 0.0, c.z + rng.randf_range(-150, 150))
		q.y = Sim.height_at(q.x, q.z) + rng.randf_range(0.5, 10.0)
		var lines: Array = [["step", p, p + dir * 7.5], ["sight", p, q],
			["long", p, p + dir * 2500.0]]
		for ln in lines:
			var a: Vector3 = ln[1]
			var z: Vector3 = ln[2]
			var t1 := Time.get_ticks_usec()
			var got: float = Obstacles.segment(a, z)
			t_new += Time.get_ticks_usec() - t1
			var want: float = seg_ref.call(a, z)
			if want < 1.0:
				counts[ln[0]] += 1
			if absf(got - want) > 1e-4:
				bad.append("segment %s %s -> %s: grid %.5f, every box %.5f" % [ln[0], str(a), str(z), got, want])
	var n_soft := 0
	for id in n_ent:
		if Obstacles._dead[id] == Obstacles.SOFT:
			n_soft += 1
	print("[obs] %d boxes in the field, %d of them soft; 3000 points and 9000 lines round %s" % [
		n_ent, n_soft, str(c.round())])
	print("[obs] found: %s" % str(counts))
	print("[obs] the grid took %.1f ms for all of it" % (float(t_new) * 0.001))
	for b in bad.slice(0, 12):
		print("[obs] MISMATCH %s" % b)
	print("[obs] %d mismatches" % bad.size())
	print("[obs] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --gibtest
## Forty men down at once, every way there is to go down.
var _gib_test := false

func tick_gib() -> void:
	if _gib_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_gib_test = false
		_run_gib_test()

## What dying costs. Forty men killed in one frame in front of the player --
## shells, heads, limbs and plain falls, ten of each -- and then what is lying
## about: how long the frame took, how many separate meshes and materials the
## pieces brought with them, and what the physics step cost while it settled.
func _run_gib_test() -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
	for i in 30:
		await world.get_tree().physics_frame
	var front: Vector3 = world.walker.global_position + Vector3(0, 0, -14)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var t0 := Time.get_ticks_usec()
	for i in 40:
		var kind: int = i % 4
		var amount: float = [300.0, 30.0, 55.0, 20.0][kind]
		var at := front + Vector3(float(i % 8) * 1.6 - 5.6, 0.0, float(i / 8.0) * 1.6)
		at.y = Sim.height_at(at.x, at.z)
		Ragdoll.fall(world, Transform3D(Basis(), at), Vector3.ZERO,
			Color(0.27, 0.31, 0.22), Color(0.24, 0.27, 0.20), amount, kind == 1, false,
			Vector3(0, 0, -1))
	var spent: float = float(Time.get_ticks_usec() - t0) * 0.001
	var made: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - before
	var meshes := {}
	var mats := {}
	var pieces := 0
	for n in world.get_children():
		if n is Ragdoll or n is Effects.Debris:
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				pieces += 1
				if m.mesh != null:
					meshes[m.mesh.get_rid()] = true
					var sm: Material = m.material_override if m.material_override != null \
						else m.mesh.surface_get_material(0)
					if sm != null:
						mats[sm.get_rid()] = true
	var nf := 0
	var wall := 0.0
	var worst := 0.0
	var pairs := 0
	var last := Time.get_ticks_usec()
	for i in 240:
		await world.get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ft: float = float(now - last) * 0.001
		last = now
		wall += ft
		worst = maxf(worst, ft)
		pairs = maxi(pairs, int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
		nf += 1
	var still := 0
	var moving := 0
	var bodies := 0
	var sunk := 0
	for n in world.get_children():
		if n is Ragdoll:
			for limb in (n as Ragdoll).bodies.values():
				if not is_instance_valid(limb):
					continue
				bodies += 1
				var lp: Vector3 = (limb as Node3D).global_position
				# (its joint, that is, which has flesh all round it)
				if lp.y < Sim.height_at(lp.x, lp.z) - 0.1:
					sunk += 1
					if sunk <= 6:
						var o: Vector3 = (n as Ragdoll).global_position
						print("[gib]   sunk %s: y %.2f, ground there %.2f, ground under the body %.2f, %.1f m from it" % [
							String((limb as Node).name), lp.y, Sim.height_at(lp.x, lp.z),
							Sim.height_at(o.x, o.z), Vector2(lp.x - o.x, lp.z - o.z).length()])
		if n is Effects.Debris:
			if (n as Node).is_physics_processing():
				moving += 1
			else:
				still += 1
	print("[gib] 40 deaths in one frame: %.1f ms, %d nodes made" % [spent, made])
	print("[gib] %d drawn pieces using %d distinct meshes and %d distinct materials" % [
		pieces, meshes.size(), mats.size()])
	print("[gib] the next %d frames: %.2f ms a frame on average, worst %.1f ms; up to %d collision pairs" % [
		nf, wall / float(nf), worst, pairs])
	print("[gib] debris after 2 s: %d still being ticked, %d asleep" % [moving, still])
	print("[gib] %d limbs lying about, %d of them under the ground" % [bodies, sunk])
	print("[gib] RESULT: %s" % ("ok" if sunk == 0 and bodies > 0 else "FAILED"))
	world.get_tree().quit()
#endregion


#region --roundtest
## Rounds against a wall and a parked car, and the weapon camera on his own.
var _round_test := false

func tick_round() -> void:
	if _round_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker) and is_instance_valid(world.cam):
		_round_test = false
		_run_round_test()

## Two things that were wrong together. A shell or a machine-gun round went
## straight through a house, and every round went through a car; and the
## weapon camera rode stores but never a round from a gun or from a man's
## shoulder. A building and a soft prop near the town are each shot at, end
## on, with a rifle round and a cannon round, and where each stops is checked
## against the face; then the player fires his rifle and a rocket with the
## camera armed, and each is checked for being ridden and for handing the
## screen back.
func _run_round_test() -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
	for i in 20:
		await world.get_tree().physics_frame
	var bad: Array = []
	var c := Vector3(world.cqb.centre.x, 0.0, world.cqb.centre.y)
	var e: PackedFloat32Array = Obstacles._ent
	var picks := {}
	for id in Obstacles._dead.size():
		var b: int = id * Obstacles.STRIDE
		if Vector2(e[b] - c.x, e[b + 2] - c.z).length() > 400.0:
			continue
		var st: int = Obstacles._dead[id]
		if st == Obstacles.LIVE and e[b + 4] > 4.0 and minf(e[b + 3], e[b + 5]) > 2.0 \
				and not picks.has("building"):
			picks["building"] = id
		if st == Obstacles.SOFT and e[b + 4] > 0.8 and minf(e[b + 3], e[b + 5]) > 0.25 \
				and not picks.has("prop"):
			picks["prop"] = id
	for what in ["building", "prop"]:
		if not picks.has(what):
			bad.append("no %s near the town to shoot at" % what)
			continue
		var id: int = picks[what]
		var b: int = id * Obstacles.STRIDE
		var mid := Vector3(e[b], e[b + 1] + minf(e[b + 4] * 0.5, 1.2), e[b + 2])
		var dir := Vector3(e[b + 6], 0.0, e[b + 7])        # the box's own x axis
		# from open ground: back out from the face until nothing is standing there
		var back_off := 12.0
		while back_off < 60.0 and Obstacles.hit(mid - dir * (e[b + 3] + back_off), 0.3) >= 0:
			back_off += 1.0
		var from: Vector3 = mid - dir * (e[b + 3] + back_off)
		var far: Vector3 = mid + dir * (e[b + 3] + 30.0)
		var t_wall: float = Obstacles.segment(from, far)
		var face: Vector3 = from.lerp(far, t_wall)
		for kind in ["rifle", "cannon"]:
			var r: Node3D = Effects.bullet(world, from, dir * 880.0, null, 10.0, 7) \
				if kind == "rifle" else Effects.tracer(world, from, dir * 1000.0, null, 10.0, 7)
			var last: Vector3 = from
			for f in 90:
				if not is_instance_valid(r):
					break
				last = r.global_position
				await world.get_tree().physics_frame
			var went: float = from.distance_to(last)
			var to_face: float = from.distance_to(face)
			var stopped: bool = not is_instance_valid(r)
			print("[round] %s round at a %s (%.1f m tall): wall %.1f m out, the round got %.1f m%s" % [
				kind, what, e[b + 4], to_face, went, "" if stopped else " and was still going"])
			if t_wall >= 1.0:
				bad.append("the line at the %s does not meet it" % what)
			elif not stopped or went > to_face + 0.5:
				bad.append("a %s round went through the %s" % [kind, what])
	# The weapon camera, on foot.
	world.weapon_cam_on = true
	var eye: Vector3 = world.walker.cam.global_position
	var look: Vector3 = -world.walker.cam.global_transform.basis.z
	# somebody else's round is not his to ride
	if not world.cqb.soldiers.is_empty() and is_instance_valid(world.cqb.soldiers[0]):
		Effects.bullet(world, eye + Vector3(0, 0, 3), look * 880.0, world.cqb.soldiers[0], 1.0, 1)
		if world.cam.riding():
			bad.append("the camera rode a round somebody else fired")
	for kind in ["rifle", "rocket"]:
		if kind == "rifle":
			Firearm.fire(world, world.walker, world.walker.side, Firearm.spec("carbine"), eye, look, 0.0)
		else:
			Firearm.rocket(world, world.walker, world.walker.side, Firearm.spec("law"), eye, look)
		var on: Variant = world.cam.weapon_cam
		var took: bool = on != null and is_instance_valid(on) and world.cam.current \
			and not world.walker.cam.current
		# a second round straight after is not taken off the first
		Firearm.fire(world, world.walker, world.walker.side, Firearm.spec("carbine"), eye, look, 0.0)
		var kept: bool = world.cam.weapon_cam == on
		var waited := 0
		while world.cam.riding() and waited < 900:
			await world.get_tree().physics_frame
			waited += 1
		await world.get_tree().process_frame
		await world.get_tree().process_frame
		var back: bool = world.walker.cam.current
		print("[round] %s with the weapon camera armed: ridden %s, kept over the next round %s, screen back to his eyes %s after %.1f s" % [
			kind, str(took), str(kept), str(back), float(waited) / 120.0])
		if not took:
			bad.append("his %s was not ridden" % kind)
		if not kept:
			bad.append("the ride on his %s was cut by the next round" % kind)
		if not back:
			bad.append("the screen did not come back to him after the %s" % kind)
	world.weapon_cam_on = false
	for b2 in bad:
		print("[round] %s" % b2)
	print("[round] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --pronetest
## Lying down and shooting: where the rounds start and where they go.
var _prone_test := false

func tick_prone() -> void:
	if _prone_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_prone_test = false
		_run_prone_test()

## Lying in the road and shooting. For each of a few lines of sight, from the
## hip and down the sights, the round is followed from the muzzle to wherever
## it stops, and compared with where the line of sight meets the world: how
## far along, how far off it, and how close to the road it ran on the way.
func _run_prone_test() -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
			(sd as Node3D).global_position += Vector3(0, -500, 0)
	var w: Walker = world.walker
	w.stance = 2
	for i in 120:
		await world.get_tree().physics_frame
	# down the longest open line from where he lies
	var best_yaw := 0.0
	var best_reach := 0.0
	for k in 24:
		var yv: float = TAU * float(k) / 24.0
		var dirv := Vector3(-sin(yv), 0.0, -cos(yv))
		var e0: Vector3 = w.global_position + Vector3(0, 0.46, 0)
		var r0: float = Firearm.sight_range(e0, dirv, 300.0)
		if r0 > best_reach:
			best_reach = r0
			best_yaw = yv
	w.yaw = best_yaw
	print("[prone] lying facing %.0f deg, %.0f m of open line" % [rad_to_deg(best_yaw), best_reach])
	# every round as it leaves, where it leaves from
	var spawned: Array = []
	var was_watch: Callable = Effects.round_watch
	Effects.round_watch = func(shot: Node3D, shooter: Node) -> void:
		if shooter == w:
			spawned.append([shot, shot.global_position])
	var bad: Array = []
	for view in ["first", "third"]:
		w.third = view == "third"
		for ads in [false, true]:
			w.hold_ads = ads
			for p in [-0.10, -0.04, 0.0, 0.04]:
				w.pitch = p
				w._recoil = 0.0
				w._bloom = 0.0
				for i in 90:
					await world.get_tree().physics_frame
				var eye: Vector3 = w.cam.global_position
				var look: Vector3 = -w.cam.global_transform.basis.z
				var muzzle: Vector3 = w.body.muzzle_pos()
				var gm: float = Sim.height_at(muzzle.x, muzzle.z)
				# where the crosshair is: the first thing the line of sight meets
				var reach: float = Firearm.sight_range(eye, look, 600.0)
				var mark: Vector3 = eye + look * reach
				spawned.clear()
				Input.action_press(&"foot_fire")
				await world.get_tree().physics_frame
				Input.action_release(&"foot_fire")
				var tag := "%s %s pitch %+.2f" % [view, "ADS" if ads else "hip", p]
				if spawned.is_empty():
					for i in 4:
						await world.get_tree().physics_frame
				if spawned.is_empty():
					bad.append("%s: no round came out" % tag)
					continue
				var shot: Variant = spawned[0][0]
				var start: Vector3 = spawned[0][1]
				# read as it leaves: it says where it stopped on the tick it frees itself
				var ends: Array = []
				if is_instance_valid(shot):
					var rnd := shot as Tracer
					rnd.tree_exiting.connect(func() -> void: ends.append(rnd.ended_at))
				for f in 300:
					if not is_instance_valid(shot) or not ends.is_empty():
						break
					await world.get_tree().physics_frame
				var end: Vector3 = ends[0] if not ends.is_empty() else Vector3.INF
				if end == Vector3.INF:
					bad.append("%s: round never said where it stopped" % tag)
					continue
				var miss: float = end.distance_to(mark) if reach < 599.0 else -1.0
				# how far off the line from the eye to the mark the round ended
				var along: float = (end - eye).dot(look)
				var off: float = ((end - eye) - look * along).length()
				print("[prone] %s: muzzle %.2f m off the road, round from %.2f m off the muzzle; crosshair on the world at %.1f m, round ended %.1f m along, %.2f m off the line%s" % [
					tag, muzzle.y - gm, start.distance_to(muzzle), reach, along, off,
					(", %.2f m from the mark" % miss) if miss >= 0.0 else ""])
				# from the muzzle, or -- when the muzzle could not see the mark --
				# from the line of sight itself
				var on_line: float = ((start - eye) - look * (start - eye).dot(look)).length()
				if start.distance_to(muzzle) > 0.3 and on_line > 0.05:
					bad.append("%s: the round started %.2f m from the muzzle and %.2f m off the line of sight" % [
						tag, start.distance_to(muzzle), on_line])
				# From the hip it scatters by design, and along a line skimming the
				# road a fraction of a degree is a long way: only an aimed round
				# is held to landing on the mark.
				if not ads:
					pass
				elif reach < 599.0 and absf(along - reach) > maxf(1.5, reach * 0.06):
					bad.append("%s: crosshair on the world at %.1f m, the round stopped at %.1f m" % [tag, reach, along])
				elif reach >= 599.0 and along < 300.0:
					bad.append("%s: nothing under the crosshair, the round stopped at %.1f m" % [tag, along])
				if ads and reach < 599.0 and off > 0.25 + along * 0.004:
					bad.append("%s: down the sights, the round ended %.2f m off the line" % [tag, off])
	# A sill in front of him: 0.62 m of wall four metres out, over the muzzle
	# lying down and under the view over his shoulder. Aimed over it, the
	# round has to go over it too.
	w.third = true
	w.hold_ads = true
	w.pitch = -0.02
	var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
	var sill_at: Vector3 = w.global_position + fwd * 4.0
	var sill: int = Obstacles.add_box(Vector3(sill_at.x, Sim.height_at(sill_at.x, sill_at.z), sill_at.z),
		3.0, 0.62, 0.15, w.yaw)
	for i in 90:
		await world.get_tree().physics_frame
	var eye2: Vector3 = w.cam.global_position
	var look2: Vector3 = -w.cam.global_transform.basis.z
	var reach2: float = Firearm.sight_range(eye2, look2, 600.0)
	var muz2: Vector3 = w.body.muzzle_pos()
	spawned.clear()
	var ends2: Array = []
	Input.action_press(&"foot_fire")
	await world.get_tree().physics_frame
	Input.action_release(&"foot_fire")
	for i in 4:
		if not spawned.is_empty():
			break
		await world.get_tree().physics_frame
	if spawned.is_empty():
		bad.append("over the sill: no round came out")
	else:
		var r2 := spawned[0][0] as Tracer
		var from2: Vector3 = spawned[0][1]
		if is_instance_valid(r2):
			r2.tree_exiting.connect(func() -> void: ends2.append(r2.ended_at))
		for f in 300:
			if not ends2.is_empty() or not is_instance_valid(r2):
				break
			await world.get_tree().physics_frame
		var end2: Vector3 = ends2[0] if not ends2.is_empty() else Vector3.INF
		var along2: float = (end2 - eye2).dot(look2)
		print("[prone] over a 0.62 m sill 4 m out, third person: muzzle %.2f m up, round left %.2f m from the muzzle; crosshair on the world at %.1f m, round ended %.1f m along" % [
			muz2.y - Sim.height_at(muz2.x, muz2.z), from2.distance_to(muz2), reach2, along2])
		if along2 < 6.0:
			bad.append("over the sill: the round went into it at %.1f m" % along2)
		elif reach2 < 599.0 and absf(along2 - reach2) > maxf(1.5, reach2 * 0.06):
			bad.append("over the sill: crosshair at %.1f m, round stopped at %.1f m" % [reach2, along2])
	Obstacles.remove(sill)
	Effects.round_watch = was_watch
	w.third = false
	for b in bad:
		print("[prone] %s" % b)
	print("[prone] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --yawtest
## Whether a turned building's obstacle box is turned the way its mesh is.
var _yaw_test := false

func tick_yaw() -> void:
	if _yaw_test and is_instance_valid(world.cqb) and is_instance_valid(world.cqb.dressing):
		_yaw_test = false
		_run_yaw_test()

## Every prop the town put down at an angle, against the box it filed for
## itself: points well inside the drawn mesh, near its corners, should be
## inside the obstacle box. A box turned the other way from its mesh puts the
## corners outside, and the wall is somewhere it is not drawn.
func _run_yaw_test() -> void:
	var ts: Node = world.cqb.dressing
	var tried := 0
	var inside := 0
	var props := 0
	for mi in ts.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var yaw: float = m.global_rotation.y
		var turn: float = absf(fmod(absf(yaw), PI * 0.5))
		if turn < 0.15 or turn > PI * 0.5 - 0.15:
			continue
		var ab: AABB = m.mesh.get_aabb()
		if ab.size.x < 1.2 or ab.size.z < 1.2 or ab.size.y < 0.6:
			continue
		props += 1
		# the corners of the footprint, pulled in a fifth, half way up
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				var lp := ab.get_center() + Vector3(cx * ab.size.x * 0.4, 0.0, cz * ab.size.z * 0.4)
				var wp: Vector3 = m.global_transform * lp
				tried += 1
				if Obstacles.hit(wp, 0.0) >= 0:
					inside += 1
		if props >= 60:
			break
	print("[yaw] %d props set at an angle; %d of %d points well inside their meshes are inside an obstacle box" % [
		props, inside, tried])
	print("[yaw] RESULT: %s" % ("ok" if tried > 0 and inside >= int(tried * 0.9) else "FAILED"))
	world.get_tree().quit()
#endregion


#region --zoomtest
## The map from the street out to the planet and back, and the corner map.
var _zoom_test := false

func tick_zoom() -> void:
	if _zoom_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker) and is_instance_valid(world.map):
		_zoom_test = false
		_run_zoom_test()

## In a street fight the map opens on the street; the wheel takes it out to the
## whole planet and back in again, keeping the same place in the middle of the
## screen across each handover; and the corner map has the buildings round him.
func _run_zoom_test() -> void:
	for i in 30:
		await world.get_tree().process_frame
	var bad: Array = []
	world.map.toggle()
	await world.get_tree().process_frame
	var vp: Vector2 = world.map.get_viewport_rect().size
	var me := Vector2(world.walker.global_position.x, world.walker.global_position.z)
	print("[map] opened: globe %s, zoom %.0f, %.0f m from him" % [str(world.map.globe), world.map.zoom,
		world.map.centre.distance_to(me)])
	if world.map.globe or world.map.zoom < 1000.0 or world.map.centre.distance_to(me) > 30.0:
		bad.append("a street fight's map did not open on the street on him")
	var wheel := func(up: bool) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = true
		e.position = vp * 0.5
		world.map._gui_input(e)
	# out to the planet
	var before: Vector2 = world.map.centre
	var n := 0
	while not world.map.globe and n < 200:
		wheel.call(false)
		n += 1
	if not world.map.globe:
		bad.append("zooming out never reached the planet (zoom %.2f)" % world.map.zoom)
	else:
		var mid: Vector2 = world.map._globe_point(vp * 0.5)
		print("[map] out to the planet after %d notches; the middle of the globe is %.1f km from where the chart was" % [
			n, mid.distance_to(before) * 0.001])
		if mid.distance_to(before) > 2000.0:
			bad.append("the globe opened %.0f km away from where the chart was" % (mid.distance_to(before) * 0.001))
	var m2 := 0
	while world.map.globe_zoom > 0.7 and m2 < 200:
		wheel.call(false)
		m2 += 1
	print("[map] all the way out: globe zoom %.2f, the planet %s on screen" % [world.map.globe_zoom,
		"wholly" if world.map.globe_zoom <= 1.0 else "partly"])
	if world.map.globe_zoom > 1.0:
		bad.append("could not zoom out to see the whole planet")
	# and back in to the street
	var g_mid: Vector2 = world.map._globe_point(vp * 0.5)
	var k := 0
	while world.map.globe and k < 400:
		wheel.call(true)
		k += 1
	if world.map.globe:
		bad.append("zooming back in never reached the street map")
	else:
		print("[map] back to the chart after %d notches, %.1f km from the globe's middle" % [
			k, world.map.centre.distance_to(g_mid) * 0.001])
		if world.map.centre.distance_to(g_mid) > 2000.0:
			bad.append("the chart came back %.0f km from where the globe was looking" % (
				world.map.centre.distance_to(g_mid) * 0.001))
		var j := 0
		while world.map.zoom < 2400.0 and j < 200:
			wheel.call(true)
			j += 1
		print("[map] street level again (zoom %.0f) after %d more" % [world.map.zoom, j])
	world.map.toggle()
	# the corner map
	for i in 10:
		world.hud.queue_redraw()
		await world.get_tree().process_frame
	var cm: Variant = world.hud.get("_cqb_map")
	if cm == null or not is_instance_valid(cm):
		bad.append("no corner map")
	else:
		var tris: int = 0
		var mesh: Variant = cm.get("_mesh")
		if mesh != null:
			tris = int((mesh as ArrayMesh).surface_get_array_len(0) / 3.0)
		print("[map] corner map: %d footprint triangles round him, %.0f m across" % [tris,
			float(cm.get("SPAN"))])
		if tris == 0:
			bad.append("the corner map has no buildings on it")
	for b in bad:
		print("[map] %s" % b)
	print("[map] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --armstest
## Every class, every weapon in it fired at a mark, and every sight.
var _arms_test := false
## --armstest=ids: only these, each fired on its own (no class runs).
var _arms_only: PackedStringArray = PackedStringArray()

func tick_arms() -> void:
	if _arms_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_arms_test = false
		_run_arms_test()

## Every class deployed, and both its weapons taken up and fired at a mark on
## the road down the longest open line: where each round comes down against
## where it was laid. Then each sight's magnification, and the deploy screen
## with every class on it.
func _run_arms_test() -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
			(sd as Node3D).global_position += Vector3(0, -500, 0)
	var w: Walker = world.walker
	w.stance = 0
	w.hold_ads = true
	for i in 30:
		await world.get_tree().physics_frame
	# A heading down which the road itself is the mark, 45 and 90 m out: the
	# line from the eye to each meets nothing on the way, so what is under the
	# crosshair is the road and not the top edge of something in front of it.
	var best_yaw := 0.0
	var found := false
	var e0: Vector3 = w.global_position + Vector3(0, 1.6, 0)
	for k in 72:
		var yv: float = TAU * float(k) / 72.0
		var fl := Vector3(-sin(yv), 0.0, -cos(yv))
		var ok := true
		for dd in [45.0, 90.0]:
			var sp: Vector3 = e0 + fl * dd
			sp.y = Sim.height_at(sp.x, sp.z)
			var dl: Vector3 = (sp - e0).normalized()
			if absf(Firearm.sight_range(e0, dl, 200.0) - e0.distance_to(sp)) > 0.6:
				ok = false
		if ok:
			best_yaw = yv
			found = true
			break
	w.yaw = best_yaw
	print("[arms] facing %.0f deg, %s" % [rad_to_deg(best_yaw),
		"road clear to 90 m" if found else "NO clear heading found"])
	var spawned: Array = []
	var was_watch: Callable = Effects.round_watch
	Effects.round_watch = func(shot: Node3D, shooter: Node) -> void:
		if shooter == w:
			spawned.append(shot)
	var bad: Array = []
	var tried := {}
	# every class, and then what no class carries but the gunsmith offers
	var loose: Array = ["rpg"]
	var classes: Array = Firearm.CLASSES
	if not _arms_only.is_empty():
		loose = Array(_arms_only)
		classes = []
	for ci in classes.size() + loose.size():
		var c: Dictionary = (Firearm.CLASSES[mini(ci, Firearm.CLASSES.size() - 1)] as Dictionary).duplicate()
		if ci >= classes.size():
			c["name"] = "loose"
			c["second"] = loose[ci - classes.size()]
			if not _arms_only.is_empty():
				c["primary"] = loose[ci - classes.size()]
		w.apply_class(c)
		for si in 2:
			var idx: int = int(w.slots[si])
			var id := String(Firearm.KIT[idx]["id"])
			if tried.has(id):
				continue
			tried[id] = true
			w._take_up(idx, false)
			w.ammo = int(w.gun_spec()["mag"])
			var g: Dictionary = w.gun_spec()
			var launcher := String(g.get("launcher", ""))
			if launcher == "sam" or launcher == "atgm":
				continue                # needs something to lock; flown elsewhere
			# a mark on the road: 45 m out, or 90 for the launcher
			var want: float = 90.0 if launcher == "gl" else 45.0
			var eye: Vector3 = w.cam.global_position
			var flat := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
			var spot: Vector3 = eye + flat * want
			spot.y = Sim.height_at(spot.x, spot.z)
			w.pitch = atan2(spot.y - eye.y, want)
			w._recoil = 0.0
			w._bloom = 0.0
			w._shot_cd = 0.0
			for i in 90:
				await world.get_tree().physics_frame
			eye = w.cam.global_position
			var look: Vector3 = -w.cam.global_transform.basis.z
			var mark: Vector3 = eye + look * Firearm.sight_range(eye, look, 600.0)
			# sighted in at the mark's range, as a shooter would dial it
			w.zero_override = eye.distance_to(mark)
			spawned.clear()
			Input.action_press(&"foot_fire")
			await world.get_tree().physics_frame
			await world.get_tree().physics_frame
			Input.action_release(&"foot_fire")
			for i in 4:
				if not spawned.is_empty():
					break
				await world.get_tree().physics_frame
			if spawned.is_empty():
				bad.append("%s (%s): nothing came out" % [id, String(c["name"])])
				continue
			# every pellet of a shotgun's load, and where the load centred
			var ends: Array = []
			for sh in spawned:
				var shot: Node = sh
				shot.tree_exiting.connect(func() -> void: ends.append(shot.get("ended_at")))
			for f in 900:
				if ends.size() >= spawned.size():
					break
				await world.get_tree().physics_frame
			var end: Variant = null
			var n_end := 0
			var sum := Vector3.ZERO
			for e in ends:
				if e != null and e != Vector3.INF:
					sum += e as Vector3
					n_end += 1
			if n_end > 0:
				end = sum / float(n_end)
			if end == null:
				bad.append("%s: never said where it came down" % id)
				continue
			var miss: float = (end as Vector3).distance_to(mark)
			var rel: Vector3 = (end as Vector3) - eye
			var along: float = rel.dot(look)
			print("[arms] %-22s %s: laid on %.1f m, came down %.2f m from the mark (%.1f m along the line, %.2f m off it; ads %.2f, spread %.4f)" % [
				String(g["name"]), String(c["name"]), eye.distance_to(mark), miss, along,
				(rel - look * along).length(), w._ads, w.spread_now])
			# a 40 mm round is a lob; a rifle round from the shoulder is not
			# Judged off the line of sight, not along it: onto a flat road
			# forty-five metres out the line meets the ground at two degrees,
			# and there the ordinary spread of a burst is metres along it. A
			# lob is judged on the mark itself.
			var off: float = (rel - look * along).length()
			var allow: float = 0.15 + along * w.spread_now * 2.5
			if launcher == "gl":
				if miss > 2.5:
					bad.append("%s: %.1f m off the mark" % [id, miss])
			elif off > allow:
				bad.append("%s: %.2f m off the line of sight at %.0f m (allowed %.2f)" % [id, off, along, allow])
	Effects.round_watch = was_watch
	# the sights, on the carbine
	for sg in Firearm.SIGHTS:
		var fg: Dictionary = Firearm.fitted("carbine", {"sight": sg})
		print("[arms] carbine with %-6s %.1fx  (%s)" % [sg, 74.0 / float(fg["fov"]),
			String(fg.get("reticle", "dot" if fg.get("dot", false) else "irons"))])
	var f2x: Dictionary = Firearm.fitted("carbine", {"sight": "2x"})
	var facog: Dictionary = Firearm.fitted("carbine", {"sight": "acog"})
	if not (f2x.get("scope", false) and facog.get("scope", false) \
			and absf(74.0 / float(f2x["fov"]) - 2.0) < 0.3 and absf(74.0 / float(facog["fov"]) - 4.0) < 0.4):
		bad.append("the 2x and the ACOG are not 2x and 4x")
	# the deploy screen, with every class
	var dm := DeployMenu.new()
	world.add_child(dm)
	dm.open("any", true, "usa")
	for ci2 in CqbMatch.kit_classes().size():
		dm._pick(ci2)
	if dm._sight.item_count != Firearm.SIGHTS.size():
		bad.append("the deploy screen offers %d sights of %d" % [dm._sight.item_count, Firearm.SIGHTS.size()])
	dm.queue_free()
	for b in bad:
		print("[arms] %s" % b)
	print("[arms] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --steadytest
## How far the sights wander: a sniper rifle on its scope standing, holding a
## breath, lying down (rested) -- and fire select: a burst is three rounds a
## pull. --preset=range:f16 --steadytest
var _steady_test := false

func tick_steady() -> void:
	if _steady_test and is_instance_valid(world.walker):
		_steady_test = false
		_run_steady_test()

func _wander(w: Walker, secs: float) -> float:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in int(Engine.physics_ticks_per_second * secs):
		await world.get_tree().physics_frame
		lo = Vector2(minf(lo.x, w.sway.x), minf(lo.y, w.sway.y))
		hi = Vector2(maxf(hi.x, w.sway.x), maxf(hi.y, w.sway.y))
	return (hi - lo).length() * 1000.0     # mils, peak to peak

func _run_steady_test() -> void:
	for i in 120:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	var bad: Array = []
	var sn: int = Firearm.index_of("sniper")
	w.slots[0] = sn
	w._rounds[sn] = 5
	w._take_up(sn)
	w.hold_ads = true
	for i in 90:
		await world.get_tree().physics_frame
	var stand: float = await _wander(w, 4.0)
	Input.action_press(&"throttle_up")
	for i in 20:
		await world.get_tree().physics_frame
	var held: float = await _wander(w, 2.5)
	Input.action_release(&"throttle_up")
	for i in Engine.physics_ticks_per_second * 6:
		await world.get_tree().physics_frame
	w.stance = 2                  # lying down, the way the Z key puts him
	for i in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	var lying: float = await _wander(w, 4.0)
	print("[steady] sniper on the scope, wander peak to peak: standing %.1f mil, holding breath %.1f, prone and rested (%s) %.1f" % [
		stand, held, "rested" if w.mounted else "NOT rested", lying])
	if not (held < stand * 0.4 and lying < stand * 0.4 and w.mounted):
		bad.append("steadying or resting does not steady it")
	w.stance = 0
	w.hold_ads = false
	# fire select on the carbine
	var cb: int = Firearm.index_of("carbine")
	w.slots[0] = cb
	w._rounds[cb] = 30
	w._spare[cb] = 90
	w._take_up(cb)
	for i in 60:
		await world.get_tree().physics_frame
	w.fire_mode[cb] = "burst"
	var a0: int = w.ammo
	Input.action_press(&"foot_fire")
	await world.get_tree().physics_frame
	await world.get_tree().physics_frame
	Input.action_release(&"foot_fire")
	for i in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var burst: int = a0 - w.ammo
	w.fire_mode[cb] = "semi"
	a0 = w.ammo
	Input.action_press(&"foot_fire")
	for i in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	Input.action_release(&"foot_fire")
	var semi: int = a0 - w.ammo
	print("[steady] carbine: modes %s; a pull on BURST fired %d, a held trigger on SEMI fired %d" % [
		str(Walker.modes_of(w.gun_spec())), burst, semi])
	if burst != 3 or semi != 1:
		bad.append("fire select is wrong")
	print("[steady] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --seatwalk
## Up out of the seat of a transport in flight, as a player does it: he can
## walk off the flight deck and down into the hold, get into the vehicle
## carried there, and what he fires in there stops at what is there.
## --preset=free:c17 --seatwalk
var _seatwalk := false

func tick_seatwalk() -> void:
	if _seatwalk and world.running and is_instance_valid(world.player) and not world.boarding:
		_seatwalk = false
		_run_seatwalk()

func _run_seatwalk() -> void:
	for i in 120:
		await world.get_tree().physics_frame
	var p: Aircraft = world.player
	var hold: Node3D = p.hold_node()
	var bad: Array = []
	var t: Tank = world._spawn_tank(hold.global_transform * Vector3(0, 0, 4.0), 0.0, 0, "humvee")
	for i in 5:
		await world.get_tree().physics_frame
	t._enter_hold(hold, p, Vector3(0, 0, 4.0), Vector3.ZERO)
	world.crew.try_dismount()
	for i in 20:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	if not is_instance_valid(w) or w.frame == null:
		print("[seat] RESULT: FAILED -- not up and in the aircraft")
		world.get_tree().quit()
		return
	print("[seat] up at %s in %s; floor there %.2f" % [str(w.position.snapped(Vector3.ONE * 0.01)),
		w.frame.name, w._frame_floor(w.position, w.position.y)])
	await _seat_rounds(p, hold, w, "flight deck")
	print("[seat] up on the deck the hint reads: %s" % w.prompt())
	var shown: Array = []
	for c in p.crew:
		shown.append((c["node"] as Node3D).visible)
	print("[seat] crew figures shown: %s" % str(shown))
	# walk aft, down the stairs, to the vehicle
	var start: Vector3 = w.position
	# by the stairs, as the walk zones have them: their foot and top
	var stairs: Dictionary = {}
	for zd in hold.get_meta("walk"):
		if float(zd["y0"]) != float(zd["y1"]):
			stairs = zd
	var sx: float = (float(stairs["x0"]) + float(stairs["x1"])) * 0.5 if not stairs.is_empty() else 0.0
	var pts: Array = [Vector3(sx, 0, float(stairs.get("z0", -13.7)) + 0.3),
		Vector3(sx, 0, float(stairs.get("z1", -9.4)) + 0.3), Vector3(0.0, 0.0, 2.0)]
	for target in pts:
		for i in 900:
			var d := Vector2(target.x - w.position.x, target.z - w.position.z)
			if d.length() < 0.4:
				break
			w.yaw = atan2(-d.x, -d.y)
			Input.action_press(&"pitch_down")
			await world.get_tree().physics_frame
		Input.action_release(&"pitch_down")
		print("[seat]   at %s heading for %s" % [str(w.position.snapped(Vector3.ONE * 0.01)), str(target)])
	print("[seat] walked from %s to %s" % [str(start.snapped(Vector3.ONE * 0.01)),
		str(w.position.snapped(Vector3.ONE * 0.01))])
	if w.position.distance_to(start) < 2.0:
		bad.append("could not walk from the seat")
	for i in 10:
		await world.get_tree().physics_frame
	print("[seat] offered: %s; car boardable %s, hull distance %.2f, car hold %s, target %s" % [w.prompt(),
		t.is_in_group("boardable"), t.hull_distance(w.global_position) if t.has_method("hull_distance") else -1.0,
		str(t.hold), str(w.target_jet)])
	if w.target_jet != t:
		bad.append("not offered the vehicle in the hold")
	await _seat_rounds(p, hold, w, "hold floor")
	world.crew.board(t)
	for i in 20:
		await world.get_tree().physics_frame
	if world.tank != t:
		bad.append("could not get into the vehicle")
	print("[seat] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


## Four rounds from where he stands in `hold`, and where each was last seen.
func _seat_rounds(p: Aircraft, hold: Node3D, w: Walker, where: String) -> void:
	var g: Dictionary = Firearm.spec("carbine")
	for k in 4:
		var d3 := Vector3(sin(TAU * k / 4.0 + 0.3), -0.03, cos(TAU * k / 4.0 + 0.3)).normalized()
		var muzzle: Vector3 = hold.global_transform * (w.position + Vector3(0, 1.45, 0) + d3 * 0.5)
		var before: Array = _tracers()
		Firearm.fire(world, w, w.side, g, muzzle, hold.global_transform.basis * d3, 0.0, 1.0, false,
			p.linear_velocity)
		var mine: Tracer = null
		for trc in _tracers():
			if not before.has(trc):
				mine = trc
		var end_l := Vector3.INF
		for i in 30:
			if not is_instance_valid(mine):
				break
			var at_l: Vector3 = hold.global_transform.affine_inverse() * mine.global_position
			await world.get_tree().physics_frame
			if not is_instance_valid(mine):
				end_l = at_l
				break
			if mine.ended_at != Vector3.ZERO and mine.ended_at != Vector3.INF:
				end_l = hold.global_transform.affine_inverse() * mine.ended_at
		var from_l: Vector3 = w.position + Vector3(0, 1.45, 0)
		print("[seat] " + where + " round %d dir %s: from %s, last seen alive at %s (%.1f m)" % [k,
			str(d3.snapped(Vector3.ONE * 0.01)), str(from_l.snapped(Vector3.ONE * 0.01)),
			str(end_l.snapped(Vector3.ONE * 0.01)), end_l.distance_to(from_l) if end_l != Vector3.INF else -1.0])


#region --holdscan
## Where rounds fired at chest height across a hold stop, from points over
## its floor, against what is there. --preset=free:c17 --holdscan
var _holdscan := false

func tick_holdscan() -> void:
	if _holdscan and world.running and is_instance_valid(world.player):
		_holdscan = false
		_run_holdscan()

func _run_holdscan() -> void:
	for i in 30:
		await world.get_tree().physics_frame
	var p: Aircraft = world.player
	var hold: Node3D = p.hold_node()
	var half: Vector3 = hold.get_meta("half")
	print("[scan] half %s, walk %s" % [str(half), str(hold.get_meta("walk"))])
	print("[scan] solids %s" % str(hold.get_meta("solid", [])))
	for pz in [-half.z * 0.7, 0.0, half.z * 0.7]:
		for px in [-half.x * 0.5, 0.0, half.x * 0.5]:
			var a := Vector3(px, 1.4, pz)
			var line := "[scan] from %s (%s, roof %.2f):" % [str(a), ["CLOSED", "OPEN", "OUT"][HoldSpace.at(hold, p, a)],
				FlightDeck.roof_at(hold, a)]
			for k in 8:
				var d := Vector3(sin(TAU * k / 8.0), 0.0, cos(TAU * k / 8.0))
				var r: Dictionary = HoldSpace.segment(hold, p, a, a + d * 60.0)
				line += " %.1f%s" % [float(r["t"]) * 60.0, "o" if bool(r["out"]) else ""]
			print(line)
	# and real rounds, from a man standing in it
	world.crew.spawn_walker(hold.global_position)
	var w: Walker = world.walker
	w.enter_frame(hold, p)
	w.activate()
	w.position = Vector3(0.0, 0.0, 2.0)
	for i in 20:
		await world.get_tree().physics_frame
	var g: Dictionary = Firearm.spec("carbine")
	for k in 8:
		var d := Vector3(sin(TAU * k / 8.0), -0.02, cos(TAU * k / 8.0)).normalized()
		var muzzle: Vector3 = hold.global_transform * Vector3(0.0, 1.45, 2.0) + hold.global_transform.basis * d * 0.6
		var before: Array = _tracers()
		Firearm.fire(world, w, w.side, g, muzzle, hold.global_transform.basis * d, 0.0, 1.0, false,
			p.linear_velocity)
		var mine: Tracer = null
		for t in _tracers():
			if not before.has(t):
				mine = t
		var last := Vector3.ZERO
		for i in 30:
			await world.get_tree().physics_frame
			if is_instance_valid(mine):
				last = mine.global_position
		var lp: Vector3 = hold.global_transform.affine_inverse() * last
		print("[scan] round %d local dir %s: last seen %s local %s" % [k, str(d.snapped(Vector3.ONE * 0.01)),
			"alive" if is_instance_valid(mine) else "ended", str(lp.snapped(Vector3.ONE * 0.01))])
	world.get_tree().quit()
#endregion


#region --holdcar
## A vehicle in a transport's hold, got out of there: the man beside it in
## the hold has to be able to get back in. The scan for what is in reach was
## never made in a hold.
## --preset=free:c130 --holdcar
var _holdcar := false

func tick_holdcar() -> void:
	if _holdcar and world.running and is_instance_valid(world.player):
		_holdcar = false
		_run_holdcar()

func _run_holdcar() -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var p: Aircraft = world.player
	var hold: Node3D = p.hold_node()
	var t: Tank = world._spawn_tank(hold.global_transform * Vector3(0, 0, 2.0), 0.0, 0, "humvee")
	for i in 10:
		await world.get_tree().physics_frame
	t._enter_hold(hold, p, Vector3(0, 0, 2.0), Vector3.ZERO)
	world.crew.board(t)
	for i in 30:
		await world.get_tree().physics_frame
	var bad: Array = []
	if world.tank != t:
		bad.append("did not get into it in the hold")
	world.crew.leave_tank()
	for i in 30:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	if not is_instance_valid(w) or w.frame != hold:
		bad.append("not left standing in the hold")
	elif w.target_jet != t:
		bad.append("not offered the vehicle (offered %s)" % str(w.target_jet))
	else:
		print("[holdcar] offered: %s" % w.prompt())
		world.crew.board(t)
		for i in 30:
			await world.get_tree().physics_frame
		if world.tank != t or world.on_foot:
			bad.append("did not get back in")
	print("[holdcar] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --holdnade
## A grenade thrown aft from the flight deck of a transport in flight, down
## the stairs into the hold: it has to get there, and lie on the hold floor.
## It used to stick in the doorway at the top of the stairs.
## --preset=free:c130 --holdnade
var _holdnade := false

func tick_holdnade() -> void:
	if _holdnade and world.running and is_instance_valid(world.player):
		_holdnade = false
		_run_holdnade()

func _run_holdnade() -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var p: Aircraft = world.player
	p.global_transform = Transform3D(Basis.IDENTITY,
		Vector3(0.0, Sim.height_at(0.0, -6000.0) + 1500.0, -6000.0))
	p.linear_velocity = Vector3(0, 0, -105.0)
	p.gear_down = false
	p.throttle = 0.7
	p.power = 0.7
	p.active = true
	p.set_autopilot("hold")
	for i in 60:
		await world.get_tree().physics_frame
	var hold: Node3D = p.hold_node()
	if not hold.has_meta("helm"):
		print("[holdnade] RESULT: FAILED -- no flight deck in this hold")
		world.get_tree().quit()
		return
	var helm: Vector3 = hold.get_meta("helm")
	var half: Vector3 = hold.get_meta("half")
	var bad: Array = []
	for k in 3:
		var f := Grenade.new()
		f.fuse = 8.0
		f.harmless = true
		f.hold = hold
		f.hold_owner = p
		f.vel = [Vector3(0.0, 2.0, 9.0), Vector3(0.3, 1.0, 7.0), Vector3(-0.4, 3.0, 11.0)][k]
		hold.add_child(f)
		f.position = helm + Vector3(0.0, 1.4, 1.0)
		var start: Vector3 = f.position
		for i in 420:
			await world.get_tree().physics_frame
		if not is_instance_valid(f) or f.hold == null:
			bad.append("throw %d left the hold" % k)
			continue
		var lp: Vector3 = f.position
		print("[holdnade] throw %d: from z %.1f y %.1f to z %.1f y %.2f (hold z %.1f..%.1f), still: %s" % [
			k, start.z, start.y, lp.z, lp.y, -half.z, half.z, f.vel.length() < 0.5])
		if lp.z < -half.z + 1.0 or absf(lp.y) > 0.3:
			bad.append("throw %d stopped at z %.1f y %.2f, not on the hold floor" % [k, lp.z, lp.y])
		f.queue_free()
	print("[holdnade] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --holdfire
## Shooting in and out of an aircraft's hold, in flight. From inside: at the
## side wall and the shut ramp the round hits the aircraft; out over the open
## ramp it goes, carrying the aircraft's speed; up at the tail from the ramp
## it hits the aircraft. From outside: at the side of the fuselage it hits the
## aircraft and not the man behind it; up the open ramp it hits him.
## --preset=free:c130 --holdfire
var _holdfire := false

func tick_holdfire() -> void:
	if _holdfire and world.running and is_instance_valid(world.player):
		_holdfire = false
		_run_holdfire()

func _tracers() -> Array:
	var out: Array = []
	for n in world.get_children():
		if n is Tracer:
			out.append(n)
	return out

## One round from `from` along `dir` (world space), with the aircraft's speed;
## what it hit after a second: [aircraft health lost, man health lost, metres
## the round got from where it started before it ended].
func _hf_round(p: Aircraft, w: Walker, from: Vector3, dir: Vector3, carried: bool,
		gun := "carbine") -> Array:
	# fired by him from inside, so it does not start in his own head; from
	# outside, by nobody in particular on the other side
	var hp_a: float = p.health
	var hp_m: float = w.health
	var g: Dictionary = Firearm.spec(gun)
	var before: Array = _tracers()
	# from inside the hold itself, not merely from the open air behind it
	var lf: Vector3 = p.hold_node().global_transform.affine_inverse() * from
	var hh: Vector3 = p.hold_node().get_meta("half")
	var inside: bool = carried and absf(lf.z) <= hh.z and absf(lf.x) <= hh.x
	Firearm.fire(world, w if inside else null, 1, g, from, dir, 0.0, 1.0, false,
		p.linear_velocity if carried else Vector3.ZERO)
	var mine: Tracer = null
	for t in _tracers():
		if not before.has(t):
			mine = t
	var far := 0.0
	for i in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
		if is_instance_valid(mine):
			# against the aircraft: how far from it the round has got
			far = maxf(far, mine.global_position.distance_to(p.global_position))
	var lost_a: float = hp_a - p.health
	var lost_m: float = hp_m - w.health
	p.health = hp_a
	w.health = 100.0
	return [lost_a, lost_m, far]

func _run_holdfire() -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var p: Aircraft = world.player
	var at := Vector3(0.0, Sim.height_at(0.0, -6000.0) + 1500.0, -6000.0)
	p.global_transform = Transform3D(Basis.IDENTITY, at)
	p.linear_velocity = Vector3(0, 0, -105.0)
	p.gear_down = false
	p.throttle = 0.7
	p.power = 0.7
	p.active = true
	p.set_autopilot("hold")
	for i in 120:
		await world.get_tree().physics_frame
	var hold: Node3D = p.hold_node()
	world.crew.spawn_walker(hold.global_position)
	var w: Walker = world.walker
	w.global_transform = hold.global_transform
	w.enter_frame(hold, p)
	w.activate()
	w.position = Vector3(0.0, 0.0, 0.0)
	w.side = 0
	for i in 10:
		await world.get_tree().physics_frame
	var bad: Array = []
	var hb: Basis = hold.global_transform.basis.orthonormalized()
	var eye: Vector3 = hold.global_transform * Vector3(0.0, 1.5, 0.0)
	var half: Vector3 = hold.get_meta("half")
	# from inside, at the side wall
	p.ramp_open = false
	hb = hold.global_transform.basis.orthonormalized()
	eye = hold.global_transform * Vector3(0.0, 1.5, 0.0)
	var r1: Array = await _hf_round(p, w, eye, hb * Vector3(1, 0, 0), true, "pistol")
	print("[holdfire] inside, at the side wall: aircraft -%.0f, the round got %.0f m from it" % [r1[0], r1[2]])
	if float(r1[0]) <= 0.0 or float(r1[2]) > 30.0:
		bad.append("the side wall did not stop a pistol round and take the hit")
	# from inside, aft at the shut ramp
	eye = hold.global_transform * Vector3(0.0, 1.5, 0.0)
	hb = hold.global_transform.basis.orthonormalized()
	var r2: Array = await _hf_round(p, w, eye, hb * Vector3(0, -0.05, 1).normalized(), true, "pistol")
	print("[holdfire] inside, aft at the shut ramp: aircraft -%.0f, %.0f m" % [r2[0], r2[2]])
	if float(r2[0]) <= 0.0 or float(r2[2]) > 30.0:
		bad.append("the shut ramp did not stop a pistol round and take the hit")
	# out over the open ramp
	p.ramp_open = true
	# all the way down: it takes three seconds, and half open it is in the way
	for i in 200:
		await world.get_tree().physics_frame
	eye = hold.global_transform * Vector3(0.0, 1.5, 0.0)
	hb = hold.global_transform.basis.orthonormalized()
	var r3: Array = await _hf_round(p, w, eye, hb * Vector3(0, -0.04, 1).normalized(), true)
	print("[holdfire] inside, out over the open ramp: aircraft -%.0f, %.0f m clear of it" % [r3[0], r3[2]])
	if float(r3[0]) > 0.0 or float(r3[2]) < 100.0:
		bad.append("it did not get out over the open ramp")
	# from the ramp, up at the tail
	eye = hold.global_transform * Vector3(0.0, 1.5, 0.0)
	hb = hold.global_transform.basis.orthonormalized()
	var on_ramp: Vector3 = hold.global_transform * Vector3(0.0, 1.0, half.z + 1.0)
	var tail: Vector3 = p.global_transform * Vector3(0.0, p.bounds.end.y - 1.0, p.bounds.end.z - 2.0)
	var r4: Array = await _hf_round(p, w, on_ramp, (tail - on_ramp).normalized(), true)
	print("[holdfire] from the ramp up at the tail: aircraft -%.0f" % r4[0])
	if float(r4[0]) <= 0.0:
		bad.append("a round into its own tail did not hit it")
	# from outside, at the side of the fuselage, the man behind it
	# (where he is now: the aeroplane has flown on a hundred metres since)
	# (held still for these: what is being asked is the skin and the
	# calibre, not the lead on a target doing a hundred metres a second)
	var vel_was: Vector3 = p.linear_velocity
	p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	p.freeze = true
	p.linear_velocity = Vector3.ZERO
	var at0: Vector3 = p.global_position
	for i in 4:
		await world.get_tree().physics_frame
	print("[holdfire]   held still: moved %.2f m in 4 ticks; man at %s in the hold" % [
		p.global_position.distance_to(at0), str(w.position.snapped(Vector3.ONE * 0.01))])
	var side_out: Vector3 = hold.global_transform * Vector3(half.x + 1.5, 1.2, 0.0)
	# where he stands in the hold, through it: his own global position read
	# a third of a metre off along it, and the round went where it was aimed
	var man: Vector3 = hold.global_transform * (w.position + Vector3(0, 1.1, 0))
	# (from someone keeping station alongside, as up the ramp below)
	var r5: Array = await _hf_round(p, w, side_out, (man - side_out).normalized(), true)
	print("[holdfire] outside, a rifle round through the side at the man: aircraft -%.1f, man -%.0f" % [
		r5[0], r5[1]])
	if float(r5[0]) <= 0.0 or float(r5[1]) <= 0.0:
		bad.append("a rifle round from outside did not go through the skin into him")
	w.health = 100.0
	# a pistol round has not the calibre for it: it stops in the skin
	side_out = hold.global_transform * Vector3(half.x + 1.5, 1.2, 0.0)
	man = hold.global_transform * (w.position + Vector3(0, 1.1, 0))
	var r5p: Array = await _hf_round(p, w, side_out, (man - side_out).normalized(), true, "pistol")
	print("[holdfire] outside, a pistol round at him: aircraft -%.1f, man -%.0f" % [r5p[0], r5p[1]])
	if float(r5p[0]) <= 0.0 or float(r5p[1]) > 0.0:
		bad.append("a pistol round went through the skin into him")
	# a sniper's round across the empty hold, ahead of him: in one side and
	# out of the other
	side_out = hold.global_transform * Vector3(half.x + 25.0, 1.2, -half.z * 0.6)
	var across: Vector3 = hold.global_transform * Vector3(-half.x - 25.0, 1.2, -half.z * 0.6)
	var r5s: Array = await _hf_round(p, w, side_out, (across - side_out).normalized(), true, "sniper")
	print("[holdfire] outside, a sniper round across the hold: aircraft -%.1f, %.0f m from it at the end" % [
		r5s[0], r5s[2]])
	if float(r5s[2]) < 60.0:
		bad.append("a sniper round did not come out of the far side")
	p.freeze = false
	p.linear_velocity = vel_was
	# from behind, up the open ramp at him
	var behind: Vector3 = hold.global_transform * Vector3(0.0, 1.1, half.z + 25.0)
	man = w.global_position + Vector3(0, 1.1, 0)
	print("[holdfire]   (he is %s)" % ("alive" if w.is_alive() else "dead"))
	# from someone keeping station behind it -- a shooter standing still on
	# the ground has to lead an aeroplane doing a hundred metres a second, and
	# this is not a test of that
	var r6: Array = await _hf_round(p, w, behind, (man - behind).normalized(), true)
	print("[holdfire] outside, up the open ramp at the man: aircraft -%.0f, man -%.0f" % [r6[0], r6[1]])
	if float(r6[1]) <= 0.0:
		bad.append("a round up the open ramp did not reach him")
	print("[holdfire] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --zerotest
## Sighted in, not ranged: a carbine zeroed at 100 m fired along its sight line
## at each board, from a muzzle under the eye. Where each round strikes against
## the point of aim -- on it at the zero, a little high short of it, low past
## it -- and then the same at 300 m with elevation dialled on.
## --preset=range:f16 --zerotest
var _zero_test := false

func tick_zero() -> void:
	if _zero_test and is_instance_valid(world.walker) and is_instance_valid(world.firing_range):
		_zero_test = false
		_run_zero_test()

func _fire_and_read(w: Walker, g: Dictionary, from: Vector3, d: Vector3, aim_at: Vector3) -> float:
	var n0: int = world.firing_range.rounds.size()
	Firearm.fire(world, w, 0, g, from, d, 0.0)
	for f in 1200:
		await world.get_tree().physics_frame
		if world.firing_range.rounds.size() > n0 \
				and not bool((world.firing_range.rounds[world.firing_range.rounds.size() - 1] as Dictionary)["live"]):
			break
	var lr: Dictionary = world.firing_range.rounds[world.firing_range.rounds.size() - 1]
	var lp: Vector3 = lr["pos"]
	# its height against the point of aim, where it struck the board
	return (lp - aim_at).dot(Vector3.UP)

func _run_zero_test() -> void:
	for i in 120:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	var g: Dictionary = Firearm.spec("carbine")
	var ki: int = Firearm.index_of("carbine")
	w.zero_override = -1.0
	w.elev_mil[ki] = 0.0
	w.wind_mil[ki] = 0.0
	var eye: Vector3 = w.global_position + Vector3(0, 1.5, 0)
	# the muzzle a sight height under the eye and a little ahead
	var bad: Array = []
	var at_zero := INF
	var at_300 := INF
	for t in world.firing_range.targets:
		var rt: FiringRange.RangeTarget = t
		if rt.distance > 310.0:
			continue
		var aim_at: Vector3 = rt.global_position + Vector3(0, rt.cy, 0)
		var look: Vector3 = (aim_at - eye).normalized()
		var from: Vector3 = eye + look * 0.6 + Vector3(0, -float(g["sight"]), 0)
		var d: Vector3 = w.zeroed_aim(g, ki, from, eye + look * 0.6, look)
		var off: float = await _fire_and_read(w, g, from, d, aim_at)
		print("[zero] carbine zeroed at %d m, board at %3d m: struck %+.3f m off the point of aim" % [
			int(w.zero_of(g)), int(rt.distance), off])
		if absf(rt.distance - 100.0) < 5.0:
			at_zero = off
		if absf(rt.distance - 300.0) < 10.0:
			at_300 = off
	if absf(at_zero) > 0.05:
		bad.append("not on at the zero (%+.3f)" % at_zero)
	if at_300 > -0.2:
		bad.append("no drop at 300 m (%+.3f)" % at_300)
	# dial the drop out at 300 m: the mils it fell, rounded to clicks
	for t2 in world.firing_range.targets:
		var rt2: FiringRange.RangeTarget = t2
		if absf(rt2.distance - 300.0) > 10.0:
			continue
		var clicks: float = roundf(-at_300 / rt2.distance * 1000.0 / w.click_of(g))
		w.elev_mil[ki] = clicks * w.click_of(g)
		var aim2: Vector3 = rt2.global_position + Vector3(0, rt2.cy, 0)
		var look2: Vector3 = (aim2 - eye).normalized()
		var from2: Vector3 = eye + look2 * 0.6 + Vector3(0, -float(g["sight"]), 0)
		var off2: float = await _fire_and_read(w, g, from2,
			w.zeroed_aim(g, ki, from2, eye + look2 * 0.6, look2), aim2)
		print("[zero] at 300 m with %+.1f mil dialled: struck %+.3f m" % [w.elev_mil[ki], off2])
		var right0: Vector3 = look2.cross(Vector3.UP).normalized()
		var lp2: Vector3 = (world.firing_range.rounds[world.firing_range.rounds.size() - 1] as Dictionary)["pos"]
		# as an angle, in mils: a round moved off the board flies on past it
		var side0: float = (lp2 - from2).dot(right0) / maxf((lp2 - from2).dot(look2), 1.0) * 1000.0
		if absf(off2) > 0.06:
			bad.append("elevation did not bring it on (%+.3f)" % off2)
		# and windage: two mils right is sixty centimetres at three hundred
		w.wind_mil[ki] = 2.0
		var n0: int = world.firing_range.rounds.size()
		Firearm.fire(world, w, 0, g, from2, w.zeroed_aim(g, ki, from2, eye + look2 * 0.6, look2), 0.0)
		for f in 1200:
			await world.get_tree().physics_frame
			if world.firing_range.rounds.size() > n0 \
					and not bool((world.firing_range.rounds[world.firing_range.rounds.size() - 1] as Dictionary)["live"]):
				break
		var lp3: Vector3 = (world.firing_range.rounds[world.firing_range.rounds.size() - 1] as Dictionary)["pos"]
		var right: Vector3 = look2.cross(Vector3.UP).normalized()
		var side: float = (lp3 - from2).dot(right) / maxf((lp3 - from2).dot(look2), 1.0) * 1000.0 - side0
		print("[zero] at 300 m: drift with nothing dialled %+.2f mil (the wind); 2.0 mil right moves it %+.2f mil more" % [side0, side])
		if absf(side - 2.0) > 0.15:
			bad.append("windage off (%+.3f)" % side)
		w.elev_mil[ki] = 0.0
		w.wind_mil[ki] = 0.0
		break
	print("[zero] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --ruintest
## What is drawn and what is solid after things are blown up, in a street
## fight: a bomb into a block, onto the props in a street, and a tank knocked
## out. Each should be a heap you can see and that stops a round, with nothing
## left standing whole that rounds go through. --preset=ground:foot --ruintest
var _wreck_test := false

func tick_wreck_test() -> void:
	if not _wreck_test or not is_instance_valid(world.cqb):
		return
	_wreck_test = false
	_run_wreck_test()

func _run_wreck_test() -> void:
	var ts: TownSet = world.cqb.dressing
	var c := Vector3(world.cqb.centre.x, 0.0, world.cqb.centre.y)
	var bad: Array = []
	# the nearest proper block to the middle of town
	var block := -1
	var bd := 1e9
	for id in Obstacles.ids_in(Vector2(c.x - 120, c.z - 120), Vector2(c.x + 120, c.z + 120)):
		if Obstacles.gone(id) or not Obstacles._squash.has(id):
			continue
		var h: Vector2 = Obstacles.half_of(id)
		if minf(h.x, h.y) < 6.0:
			continue
		var d: float = Vector2(Obstacles.centre_of(id).x - c.x, Obstacles.centre_of(id).z - c.z).length()
		if d < bd:
			bd = d
			block = id
	# and the props standing near it, before
	var bc: Vector3 = Obstacles.centre_of(block)
	var props_near := 0
	for id2 in ts._box_mesh.keys():
		if Obstacles.centre_of(int(id2)).distance_to(bc) < 30.0:
			props_near += 1
	var top_before: float = Obstacles.top_of(block)
	world.scenery.damage_area(Vector3(bc.x, Sim.height_at(bc.x, bc.z) + 2.0, bc.z), 30.0)
	for i in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var heap: int = Obstacles.rubble_of(block)
	var g: float = Sim.height_at(bc.x, bc.z)
	var heap_top: float = Obstacles.top_of(heap) - g if heap >= 0 else -1.0
	var h2: Vector2 = Obstacles.half_of(block)
	var low_a: Vector3 = bc + Vector3(-h2.x - 20.0, 0.0, 0.0)
	var low_b: Vector3 = bc + Vector3(h2.x + 20.0, 0.0, 0.0)
	var low_y: float = g + minf(heap_top * 0.5, 0.6)
	var stops_low: bool = Obstacles.segment(Vector3(low_a.x, low_y, low_a.z), Vector3(low_b.x, low_y, low_b.z)) < 1.0
	print("[ruin] block %.0f m tall: gone %s, heap %.1f m (drawn at %.1f), stops a round at %.1f m: %s" % [
		top_before - g, str(Obstacles.gone(block)), heap_top, (top_before - g) * Scenery.BLOCK_HEAP - 0.4,
		low_y - g, str(stops_low)])
	if not Obstacles.gone(block) or heap < 0 or not stops_low:
		bad.append("the block left no solid heap")
	# props: every one whose box came out is drawn down, and has a heap
	var standing_ghosts := 0
	var downed := 0
	# a prop whose box went and whose mesh did not is the bug
	for mi in ts.get_children():
		if mi is MeshInstance3D and String(mi.name).begins_with("Prop") and not mi.has_meta("flat") \
				and (mi as Node3D).global_position.distance_to(bc) < 30.0 - 2.0:
			if Obstacles.blocks((mi as Node3D).global_position + Vector3(0, 0.3, 0), 0.3) < 0 \
					and Obstacles.hit((mi as Node3D).global_position + Vector3(0, 0.8, 0), 0.3) < 0:
				standing_ghosts += 1
		if mi is MeshInstance3D and mi.has_meta("flat"):
			downed += 1
	print("[ruin] %d props near it before; %d drawn down after, %d still drawn standing with nothing solid there" % [
		props_near, downed, standing_ghosts])
	if standing_ghosts > 0:
		bad.append("props left standing with no collider")
	# a tank knocked out: its hull stops a round and a man
	var t: Tank = null
	for v in world.get_tree().get_nodes_in_group("vehicles"):
		if v is Tank and (v as Tank).alive:
			t = v
			break
	if t != null:
		t.apply_damage(1.0e6)
		for i2 in 10:
			await world.get_tree().physics_frame
		var tp: Vector3 = t.global_position
		var side: Vector3 = t.global_transform.basis.x
		var through: float = Obstacles.segment(tp + side * 8.0, tp - side * 8.0)
		var man: int = Obstacles.blocks(Vector3(tp.x, Sim.height_at(tp.x, tp.z), tp.z), 0.3)
		print("[ruin] %s knocked out: a round across the hull stops %s, a man in it is blocked %s" % [
			t.display_name(), str(through < 1.0), str(man >= 0)])
		if through >= 1.0 or man < 0:
			bad.append("the wreck is not solid")
	print("[ruin] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --grenadeshot
## Grenades hung in the air in front of him and shot at: a round through one
## sets it off there and then, long before its fuse; a round a metre wide of it
## does not; a stun grenade goes the same way; and a picture of somebody else's
## waits to be told. --preset=cqb:foot --grenadeshot
var _gshot_test := false

func tick_grenade_shot() -> void:
	if not _gshot_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_gshot_test = false
	_run_grenade_shot()

func _run_grenade_shot() -> void:
	var bad: Array = []
	for i in 30:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var muzzle: Vector3 = w.global_position + Vector3(0, 1.5, 0)
	# [what, how far off the line the round goes, a picture of someone else's]
	for case in [["frag", 0.0, false], ["frag", 1.0, false], ["flash", 0.05, false],
			["frag", 0.0, true]]:
		var f := Grenade.new()
		f.kind = "flash" if case[0] == "flash" else "frag"
		f.fuse = 6.0
		f.team = 1
		f.harmless = bool(case[2])
		world.add_child(f)
		var at: Vector3 = muzzle + fwd * 12.0 + Vector3(0, 0.5, 0)
		f.global_position = at
		# (a lambda copies a local, so the moment goes in a dictionary)
		var gone := {"at": -1}
		var fired_f: int = Engine.get_physics_frames()
		f.tree_exiting.connect(func() -> void: gone["at"] = Engine.get_physics_frames() - fired_f)
		var aim: Vector3 = (at + side * float(case[1]) - muzzle).normalized()
		Effects.bullet(world, muzzle, aim * 900.0, w, 30.0, 0, 1.0, 1.4, 0.0011)
		for k in int(Engine.physics_ticks_per_second * 0.5):
			await world.get_tree().physics_frame
		var went: bool = not is_instance_valid(f)
		print("[gshot] %-5s round %.2f m off it%s: %s" % [case[0], float(case[1]),
			" (a picture)" if case[2] else "", ("went off %.3f s after the shot, its fuse not near" % (float(gone["at"]) / Engine.physics_ticks_per_second)) if went else "still flying"])
		var should: bool = float(case[1]) < Grenade.SHOT_R and not bool(case[2])
		if should and not went:
			bad.append("%s shot through did not go off" % case[0])
		if not should and went:
			bad.append("%s %.2f m off went off%s" % [case[0], float(case[1]), " (a picture)" if case[2] else ""])
		if is_instance_valid(f):
			f.queue_free()
		for k in 10:
			await world.get_tree().physics_frame
	print("[gshot] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --slowtest
## Slow motion: the key's switch takes the clock to a quarter and back, a
## ridden round slows it further, and a shared match turns it off.
## --preset=cqb:foot --slowtest
var _slow_test := false

func tick_slow_test() -> void:
	if not _slow_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_slow_test = false
	_run_slow_test()

func _settle(secs: float) -> void:
	var until: int = Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		await world.get_tree().process_frame

func _run_slow_test() -> void:
	var bad: Array = []
	await _settle(1.0)
	var sm: SlowMotion = world.slowmo
	print("[slow] start x%.3f" % Engine.time_scale)
	# a long sound already playing when it slows, and a tone that must not
	Sfx.play_at(world, "roar", world.walker.global_position, -30.0, 0.9)
	var held: AudioStreamPlayer3D = null
	for n in world.get_tree().get_nodes_in_group(Sfx.SLOWED):
		if n is AudioStreamPlayer3D:
			held = n
	Sfx.play_ui(world, "pip", -40.0)
	sm.toggle()
	await _settle(1.5)
	print("[slow] on: x%.3f, sound x%.2f" % [Engine.time_scale, Sfx.slow])
	if absf(Engine.time_scale - SlowMotion.SLOW) > 0.01:
		bad.append("on, the clock is x%.3f not x%s" % [Engine.time_scale, str(SlowMotion.SLOW)])
	if absf(Sfx.slow - SlowMotion.SOUND_MIN) > 0.01:
		bad.append("on, sound x%.2f not x%s" % [Sfx.slow, str(SlowMotion.SOUND_MIN)])
	if is_instance_valid(held):
		print("[slow] a sound already playing: pitch %.2f (was 0.90)" % held.pitch_scale)
		if absf(held.pitch_scale - 0.9 * SlowMotion.SOUND_MIN) > 0.01:
			bad.append("a sound already playing was not slowed (pitch %.2f)" % held.pitch_scale)
	for n in world.get_children():
		if n is AudioStreamPlayer and (n as AudioStreamPlayer).bus == &"Interface" \
				and absf((n as AudioStreamPlayer).pitch_scale - 1.0) > 0.001:
			bad.append("an interface sound was slowed")
	# a rifle round in flight, ridden
	var rb := RigidBody3D.new()
	rb.gravity_scale = 0.0
	world.add_child(rb)
	rb.global_position = world.walker.global_position + Vector3(0, 30, 0)
	rb.linear_velocity = Vector3(900.0, 0.0, 0.0)
	world.cam.weapon_cam = rb
	await _settle(1.5)
	var want: float = SlowMotion.RIDE_SPEED / 900.0
	print("[slow] riding a round at 900 m/s: x%.3f (want x%.3f)" % [Engine.time_scale, want])
	if absf(Engine.time_scale - want) > 0.01:
		bad.append("riding, x%.3f not x%.3f" % [Engine.time_scale, want])
	world.cam.weapon_cam = null
	rb.queue_free()
	await _settle(3.0)
	print("[slow] ride over: x%.3f" % Engine.time_scale)
	if absf(Engine.time_scale - SlowMotion.SLOW) > 0.01:
		bad.append("after the ride, x%.3f" % Engine.time_scale)
	sm.toggle()
	await _settle(1.5)
	print("[slow] off: x%.3f, sound x%.2f" % [Engine.time_scale, Sfx.slow])
	if absf(Engine.time_scale - 1.0) > 0.01:
		bad.append("off, x%.3f" % Engine.time_scale)
	if absf(Sfx.slow - 1.0) > 0.01:
		bad.append("off, sound x%.2f" % Sfx.slow)
	# His own rifle on the weapon camera, slow-motion key off: ridden as the
	# range rides one -- the bullet drawn, the clock at the range's speed.
	world.street_fight._on_cqb_deploy("foot")
	if is_instance_valid(world.deploy_ui):
		world.deploy_ui.visible = false
	await _settle(1.0)
	world.weapon_cam_on = true
	world.walker.pitch = 0.02
	Input.action_press(&"foot_fire")
	var rode: Node3D = null
	var until: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until and rode == null:
		await world.get_tree().process_frame
		if is_instance_valid(world.cam.weapon_cam):
			rode = world.cam.weapon_cam
	Input.action_release(&"foot_fire")
	if rode == null:
		bad.append("firing the rifle with the weapon camera armed rode nothing")
	else:
		await world.get_tree().process_frame
		var rt: Tracer = rode as Tracer if rode is Tracer else null
		var drawn: bool = rt != null and rt._round != null and rt._round.visible
		print("[slow] rifle round ridden: %s, calibre %s, drawn as a bullet %s, clock x%.3f" % [
			rode.get_class() if rt == null else "Tracer", str(rt != null and not rt.cal.is_empty()),
			str(drawn), Engine.time_scale])
		if rt == null or rt.cal.is_empty():
			bad.append("the ridden round has no calibre")
		if not drawn:
			bad.append("the ridden round is not drawn as a bullet")
		if absf(Engine.time_scale - SlowMotion.BULLET) > 0.005:
			bad.append("riding a bullet the clock is x%.3f, not x%s" % [Engine.time_scale, str(SlowMotion.BULLET)])
	world.weapon_cam_on = false
	world.cam.weapon_cam = null
	await _settle(4.0)
	print("[slow] after the bullet: x%.3f" % Engine.time_scale)
	if absf(Engine.time_scale - 1.0) > 0.01:
		bad.append("after the bullet ride, x%.3f" % Engine.time_scale)
	# a shared match: refused, and switched off if it was on
	sm.toggle()
	await _settle(0.5)
	if world.net != null:
		var was: bool = world.net.active
		world.net.active = true
		await _settle(1.5)
		print("[slow] shared match: x%.3f, on %s" % [Engine.time_scale, str(sm.on)])
		if sm.on or absf(Engine.time_scale - 1.0) > 0.01:
			bad.append("a shared match left it slowed")
		sm.toggle()
		if sm.on:
			bad.append("switched on in a shared match")
		world.net.active = was
	else:
		print("[slow] (no NetLink here: shared-match check skipped)")
		sm.reset()
	print("[slow] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --resttest
## Kneeling on the sights behind a box of each height in turn: how far he came
## up or down for it, where the fore-end ended up against its top, whether he
## counts as rested, and whether the muzzle was lifted off it. --preset=cqb:foot --resttest
var _rest_test := false
var _rest_shot := ""

func tick_rest_test() -> void:
	if not _rest_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_rest_test = false
	_run_rest_test()

func _run_rest_test() -> void:
	var w: Walker = world.walker
	for i in 20:
		await world.get_tree().physics_frame
	world.street_fight._on_cqb_deploy("foot")
	if is_instance_valid(world.deploy_ui):
		world.deploy_ui.visible = false
	for i in 30:
		await world.get_tree().physics_frame
	var bad: Array = []
	var foot: Vector3 = w.global_position
	var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
	for h in [0.80, 0.98, 1.05, 1.15, 1.30, 1.45, 1.60, 1.75]:
		var c: Vector3 = foot + fwd * 0.75
		var id: int = Obstacles.add_box(Vector3(c.x, foot.y, c.z), 0.6, h, 0.25, w.yaw)
		w.stance = 1
		w.hold_ads = true
		w.pitch = 0.0
		for k in Engine.physics_ticks_per_second * 3:
			w.global_position = foot
			w.vel = Vector3.ZERO
			await world.get_tree().physics_frame
		if _rest_shot != "":
			# from his left, square on to the box, at his height
			var side := Vector3(-fwd.z, 0.0, fwd.x)
			var cam3 := Camera3D.new()
			world.add_child(cam3)
			var mid: Vector3 = foot + fwd * 0.35 + Vector3(0.0, 0.9, 0.0)
			cam3.global_position = mid - side * 2.6
			cam3.look_at(mid, Vector3.UP)
			cam3.current = true
			for k in 4:
				await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(_rest_shot)
			world.get_viewport().get_texture().get_image().save_png(
				"%s/rest_%03d.png" % [_rest_shot, int(h * 100.0)])
			cam3.queue_free()
		var eye: Vector3 = w.body.eye_pos()
		var fore: float = eye.y - 0.16 - (foot.y + h)
		var bore: float = eye.y - float(w.gun_spec().get("sight", 0.08)) - (foot.y + h)
		print("[rest] box %.2f m: came %+.2f m, eye %.2f over floor, fore-end %+.2f / bore %+.2f over its top, rested %s, muzzle lifted %s" % [
			h, w._rest_h, eye.y - foot.y, fore, bore, str(w.mounted), str(w._block > 0.5)])
		var reachable: bool = h + Walker.REST_OVER - Walker.CROUCH_EYE <= Walker.REST_UP + 0.001 \
			and h + Walker.REST_OVER - Walker.CROUCH_EYE >= -Walker.REST_DOWN
		if reachable and absf(fore - 0.01) > 0.04:
			bad.append("box %.2f: fore-end %+.2f off its top" % [h, fore])
		if reachable and not w.mounted:
			bad.append("box %.2f: not rested" % h)
		if bore < 0.0 and w._block < 0.5:
			bad.append("box %.2f: the bore is behind it and the muzzle was not lifted" % h)
		Obstacles.remove(id)
		w.hold_ads = false
		for k in Engine.physics_ticks_per_second:
			await world.get_tree().physics_frame
	print("[rest] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --rigtest
## Scaffolding brought down by a rocket at a pole, into pieces that lie flat. The crane
## (`TowerCrane`) by rockets at its mast until it goes (it should take three, not one), and
## it folds and lies still somewhere, all of a piece. And one with a tower come down on it.
## --preset=cqb:foot --cqbtown=1 --rigtest
var _rig_test := false
var _rig_shot := ""

## A photograph of `at` from `eye`, into the --rigshot directory.
func _rig_photo(eye: Vector3, at: Vector3, name: String) -> void:
	if _rig_shot == "":
		return
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_transform = Transform3D(Basis(), eye).looking_at(at, Vector3.UP)
	cam.fov = 60.0
	cam.current = true
	for k in 6:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_rig_shot)
	world.get_viewport().get_texture().get_image().save_png(_rig_shot.path_join(name + ".png"))
	cam.queue_free()

func tick_rig_test() -> void:
	if not _rig_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_rig_test = false
	_run_rig_test()

func _rocket_at(at: Vector3) -> void:
	Effects.explosion(world, at, 4.6, false)
	Effects.he_impact(world, at, 4.6 * 0.56)

## Until the crane has come to rest, or half a minute: how long that was.
func _rig_still(cr: TowerCrane) -> float:
	var secs := 0.0
	while is_instance_valid(cr) and cr.awake and secs < 30.0:
		await world.get_tree().physics_frame
		secs += 1.0 / float(Engine.physics_ticks_per_second)
	return secs

## Another crane, put up in the way of a tower, and that brought down on it.
func _rig_tower(t: TownSet, bad: Array) -> void:
	var found: Array = _rig_place(t)
	if found.is_empty():
		print("[rig] nowhere for a crane beside a tower: that not tried")
		return
	var way: Vector3 = found[1]
	var cr: TowerCrane = TowerCrane.put_up(t, found[2], found[3])
	t._hollow(int(found[0]))
	var sh: BuildingShell = null
	for h in t._hollowed:
		if int(h[0]) == int(found[0]) and (h as Array).size() > 6 and is_instance_valid(h[6]):
			sh = h[6]
	if sh == null:
		bad.append("the tower beside the crane would not be opened")
		return
	sh.finish_opening()
	# its feet cut from under it on the side it is to go over to
	var lw: Vector3 = sh.frame.basis.inverse() * way
	var on_x: bool = absf(lw.x) > 0.5
	var half: float = sh.half.y if on_x else sh.half.x
	var z: float = -half + 1.5
	while is_instance_valid(sh) and not sh._toppling and z < half:
		sh.blast(sh.frame * (Vector3(sh.half.x * signf(lw.x), sh._gfy + 1.6, z) if on_x
			else Vector3(z, sh._gfy + 1.6, sh.half.y * signf(lw.z))), 2.6)
		z += 3.0
		await world.get_tree().physics_frame
	for p: Array in (sh.storeys[0]["parts"] as Array).duplicate():
		var there: Vector3 = p[1]
		if String(p[4]) == "column" and bool(p[3]) and not sh._toppling and there.dot(Vector3(lw.x, 0, lw.z)) > -2.0:
			sh.blast(sh.frame * (there + Vector3(0.6, 0, 0)), 1.0, 9.0)
	if not sh._toppling:
		bad.append("the tower beside the crane did not go")
		return
	var secs := 0.0
	while cr.mast >= 0 and Obstacles.height_of(cr.mast) > 12.0 and secs < 15.0:
		await world.get_tree().physics_frame
		secs += 1.0 / float(Engine.physics_ticks_per_second)
	var left: float = Obstacles.height_of(cr.mast) if cr.mast >= 0 else 0.0
	print("[rig] a tower of %.0f m come down on a crane %.0f m from it: %.1f m of the mast standing after %.1f s, still after %.1f" % [
		sh._block_h if is_instance_valid(sh) else 0.0, Vector2(cr.global_position.x - (found[4] as Vector3).x, cr.global_position.z - (found[4] as Vector3).z).length(),
		left, secs, secs + await _rig_still(cr)])
	if left > 12.0:
		bad.append("a tower came down on a crane and the crane stands")
	if cr.awake:
		bad.append("the crane under the tower was still moving half a minute later")

## A tower with room for a crane beside it: [its block, which way that is, where, which way the
## jib, the block's middle]; or nothing.
func _rig_place(t: TownSet) -> Array:
	for id in Obstacles.ids_in(t.centre - Vector2(350, 350), t.centre + Vector2(350, 350)):
		var hv: Vector2 = Obstacles.half_of(id)
		var tall: float = Obstacles.height_of(id)
		if minf(hv.x, hv.y) < 8.0 or tall < 35.0 or tall > 90.0 or not Obstacles._squash.has(id) or Obstacles.gone(id):
			continue
		var c: Vector3 = Obstacles.centre_of(id)
		for q in 4:
			var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, Obstacles.yaw_of(id) + float(q) * PI * 0.5)
			var at: Vector3 = c + way * ((hv.x if q % 2 == 0 else hv.y) + 18.0)
			at.y = Sim.height_at(at.x, at.z)
			if Obstacles.hit(at + Vector3(0, 1.5, 0), 3.0, false) >= 0:
				continue
			for jib: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				if TowerCrane.fits(at, jib):
					return [id, way, at, jib, c]
	return []

func _run_rig_test() -> void:
	var bad: Array = []
	var t: TownSet = null
	for tt in TownSet.live:
		if is_instance_valid(tt) and not (tt as TownSet).scaffolds.is_empty() \
				and not (tt as TownSet).crane.is_empty():
			t = tt
			break
	if t == null:
		print("[rig] RESULT: SKIPPED -- no town here with both a scaffold and a crane")
		world.get_tree().quit()
		return
	var sc: Array = t.scaffolds[0]
	var sc_n: int = t.scaffolds.size()
	var pole: Vector3 = Obstacles.centre_of(t._boxes[int(sc[8])])
	var sc_eye: Vector3 = (sc[0] as Vector3) + (sc[3] as Vector3) * 16.0 + Vector3(0, 6.0, 0) \
		+ (sc[1] as Vector3) * 6.0
	await _rig_photo(sc_eye, (sc[0] as Vector3) + Vector3(0, 4.0, 0), "scaffold_before")
	_rocket_at(Vector3(pole.x, (sc[0] as Vector3).y + 3.0, pole.z))
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	print("[rig] scaffold after one rocket: %s" % ("DOWN" if t.scaffolds.size() < sc_n else "standing"))
	if t.scaffolds.size() >= sc_n:
		bad.append("a rocket at a scaffold pole left it standing")
	var mast_id: int = int((t.crane["boxes"] as Array)[0])
	var mc: Vector3 = Obstacles.centre_of(mast_id)
	var foot: float = Sim.height_at(mc.x, mc.z)
	var along: Vector3 = t.crane["along"]
	var side := Vector3(-along.z, 0.0, along.x)
	var cr_eye: Vector3 = Vector3(mc.x, foot, mc.z) - side * 45.0 + along * 10.0 + Vector3(0, 22.0, 0)
	var cr_at: Vector3 = Vector3(mc.x, foot + 8.0, mc.z) + along * 14.0
	await _rig_photo(cr_eye, cr_at + Vector3(0, 6.0, 0), "crane_before")
	var cr: TowerCrane = t.steel
	var rockets := 0
	while rockets < 8 and cr.mast >= 0 and Obstacles.height_of(cr.mast) > TowerCrane.H - 1.0:
		_rocket_at(Vector3(mc.x + 1.3, foot + 8.0, mc.z))
		rockets += 1
		for k in Engine.physics_ticks_per_second * 2:
			await world.get_tree().physics_frame
	var still: float = await _rig_still(cr)
	var stump: float = Obstacles.height_of(mast_id) if not Obstacles.gone(mast_id) else 0.0
	print("[rig] crane: %s after %d rockets, lying still %.1f s later: %d boxes in the street, a stump of %.1f m" % [
		"DOWN" if t.crane.is_empty() else "standing", rockets, still, cr._lies.size(), stump])
	if not t.crane.is_empty():
		bad.append("eight rockets at the mast and the crane stands")
	elif rockets < 2:
		bad.append("one rocket brought the crane down")
	if cr.awake:
		bad.append("the crane was still moving half a minute later")
	if stump > 10.0:
		bad.append("the mast is in the field higher than it was cut")
	if cr._lies.size() < 15:
		bad.append("most of the crane is nowhere to be walked into")
	var air := 0
	for id in cr._lies:
		var c: Vector3 = Obstacles.centre_of(id)
		if c.y - maxf(Sim.height_at(c.x, c.z), Obstacles.floor_under(c.x, c.z, c.y - 0.6)) > 3.0:
			air += 1
	if air > cr._lies.size() * 0.35:
		bad.append("%d of %d lengths of it lie in the air" % [air, cr._lies.size()])
	await _rig_photo(cr_eye, cr_at, "crane_after")
	await _rig_photo(sc_eye, (sc[0] as Vector3) + Vector3(0, 1.0, 0), "scaffold_after")
	var pieces := 0
	var resting := 0
	var upright := 0
	var high := 0
	for c in world.get_children():
		if not (c is Effects.Debris) or (c as Effects.Debris).lie == Vector3.ZERO:
			continue
		var d: Effects.Debris = c
		pieces += 1
		if not d.at_rest():
			continue
		resting += 1
		var b: Basis = d.global_transform.basis.orthonormalized()
		var li := 0
		for i in 3:
			if d.lie[i] > d.lie[li]:
				li = i
		if d.lie[li] > 0.8 and absf(b[li].y) > 0.2:
			upright += 1
		var p: Vector3 = d.global_position
		var fl: float = maxf(Sim.height_at(p.x, p.z), Obstacles.floor_under(p.x, p.z, p.y + 0.3))
		if p.y - fl > 1.0:
			high += 1
	print("[rig] %d pieces, %d at rest, %d long ones not lying flat, %d resting in the air" % [
		pieces, resting, upright, high])
	await _rig_tower(t, bad)
	if pieces < 30:
		bad.append("only %d pieces came off" % pieces)
	if upright > 0:
		bad.append("%d long pieces standing up" % upright)
	if resting < pieces * 0.8:
		bad.append("most pieces still moving after eight seconds")
	print("[rig] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --facadetest
## A town block knocked about by rockets: a hole in its front, a storey
## brought down, then the rest, and what is left solid matching its heap.
## --preset=cqb:foot --cqbtown=1 --facadetest (or --facadeshot=DIR, windowed)
var _facade_test := false

func tick_facade_test() -> void:
	if not _facade_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_facade_test = false
	_run_facade_test()

## How many of a building's parts are standing.
func _fc_standing(sh: BuildingShell) -> int:
	var n := 0
	for st in sh.storeys:
		for part in (st as Dictionary)["parts"]:
			if bool(part[3]):
				n += 1
	return n

func _run_facade_test() -> void:
	var bad: Array = []
	var shell: BuildingShell = null
	var w: Vector3 = world.walker.global_position
	var best := INF
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var sh: BuildingShell = h[6]
			var tall: float = Obstacles.top_of(sh.block_id) - sh.frame.origin.y
			var d: float = (h[3] as Vector3).distance_to(w)
			# (one that its walls hold up: a tower stands on its columns, and no number of
			# rockets into its front brings it down -- see `--supporttest`)
			if tall > 13.0 and not sh.tall() and d < best:
				best = d
				shell = sh
	if shell == null:
		print("[facade] RESULT: SKIPPED -- no opened building four storeys tall")
		world.get_tree().quit()
		return
	var fr: Transform3D = shell.frame
	var hv: Vector2 = shell.half
	var all_boxes: Array = []
	var top0: float = Obstacles.top_of(shell.block_id)
	var tall0: float = top0 - fr.origin.y
	print("[facade] block %d: %.0f m tall, %.0f x %.0f" % [shell.block_id, tall0, shell.half.x * 2.0,
		shell.half.y * 2.0])
	var out_n: Vector3 = fr.basis * Vector3(0, 0, 1)
	var face_y: float = TownSet.STOREY * 2.5
	var at: Vector3 = fr * Vector3(0, face_y, shell.half.y + 0.3)
	var eye: Vector3 = fr * Vector3(0, face_y + 2.0, shell.half.y + 26.0)
	await _rig_photo(eye, at, "facade_before")
	var from: Vector3 = at + out_n * 10.0
	var into: Vector3 = fr * Vector3(0, face_y, 0)
	var before: float = Obstacles.segment(from, into)
	var standing0: int = _fc_standing(shell)
	_rocket_at(at)
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var after: float = Obstacles.segment(from, into)
	var standing1: int = _fc_standing(shell)
	print("[facade] one rocket at the front, storey 3: storeys %d, a round in stops at %.2f of the way, was %.2f; %d parts of the building standing, was %d" % [
		shell.storeys.size(), after, before, standing1, standing0])
	# built ahead of any blast in a building with stairs, by the blast in one
	# without
	if not shell.upper and not shell.interior:
		bad.append("the storeys over the ground floor were never built")
	# a round in may go through a window either way: what went is the wall
	if standing1 >= standing0 and after <= before + 0.05:
		bad.append("no hole in the front where the rocket went in")
	await _rig_photo(eye, at, "facade_hole")
	# round the second storey until it comes down: every storey over it built
	# first, as the first rocket into the top of a tower would build them
	shell.ensure_upper()
	var n0: int = shell.storeys.size()
	var rockets := 0
	var y2: float = TownSet.STOREY * 1.5
	var ring: Array = []
	for f in [[Vector3(0, 0, 1), shell.half.x, shell.half.y], [Vector3(0, 0, -1), shell.half.x, shell.half.y],
			[Vector3(1, 0, 0), shell.half.y, shell.half.x], [Vector3(-1, 0, 0), shell.half.y, shell.half.x]]:
		var nrm: Vector3 = f[0]
		var along := Vector3(nrm.z, 0, nrm.x)
		var u: float = -float(f[1]) + 2.0
		while u < float(f[1]) - 1.0:
			ring.append(nrm * (float(f[2]) + 0.3) + along * u + Vector3(0, y2, 0))
			u += 5.0
	for p in ring:
		if shell.storeys.size() < n0 or Obstacles.gone(shell.block_id):
			break
		_rocket_at(fr * (p as Vector3))
		rockets += 1
		for k in 10:
			await world.get_tree().physics_frame
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var top1: float = Obstacles.top_of(shell.block_id) if Obstacles.gone(shell.block_id) else _shell_top(shell)
	print("[facade] %d rockets round storey 2: storeys %d -> %d, roof %.1f m -> %.1f m" % [rockets, n0,
		shell.storeys.size(), tall0, top1 - fr.origin.y])
	if shell.storeys.size() >= n0:
		bad.append("storey 2 stood with its walls shot away")
	elif (tall0 - (top1 - fr.origin.y)) < TownSet.STOREY - 1.0:
		# a storey at least: what lands on the one under it may take that too
		bad.append("the roof did not come down by a storey")
	await _rig_photo(eye + out_n * 10.0, fr * Vector3(0, tall0 * 0.4, 0), "facade_storey")
	# and the ground floor, until it is all down
	var id: int = shell.block_id
	all_boxes = shell.boxes()
	var guard := 0
	while not Obstacles.gone(id) and guard < 90:
		var p2: Vector3 = ring[guard % ring.size()]
		_rocket_at(fr * Vector3(p2.x, 1.4, p2.z))
		guard += 1
		for k in 10:
			await world.get_tree().physics_frame
		# a collapse on its way down is not shot at: it is counted as the
		# rockets it took to start it
		var wait := 0
		while is_instance_valid(shell) and shell._settling and wait < 1200:
			await world.get_tree().physics_frame
			wait += 1
	for k in Engine.physics_ticks_per_second * 4:
		await world.get_tree().physics_frame
	print("[facade] %d rockets at the ground floor: block %s, heap %d" % [guard,
		"DOWN" if Obstacles.gone(id) else "standing", Obstacles.rubble_of(id)])
	if not Obstacles.gone(id):
		bad.append("ninety rockets and it still stands")
	# what is solid of the heap is under what is drawn: a round across its
	# edge at chest height goes over the low part
	var g: float = Sim.height_at(fr.origin.x, fr.origin.z)
	var edge_a: Vector3 = fr * Vector3(-hv.x - 5.0, 0, hv.y * 0.85)
	var edge_b: Vector3 = fr * Vector3(hv.x + 5.0, 0, hv.y * 0.85)
	edge_a.y = g + 1.4
	edge_b.y = g + 1.4
	var edge_hit: float = Obstacles.segment(edge_a, edge_b)
	if edge_hit < 1.0:
		var sid: int = Obstacles.seg_id
		print("[facade] stopped by box %d: rubble %s, top %.1f m over the ground, centre %s" % [sid,
			str(Obstacles.is_rubble(sid)), Obstacles.top_of(sid) - g, str(Obstacles.centre_of(sid))])
	var left := 0
	for bid in all_boxes:
		if not Obstacles.gone(int(bid)):
			left += 1
	print("[facade] a round across the edge of the heap at 1.4 m: %s; shell boxes left standing %d" % [
		"stopped" if edge_hit < 1.0 else "goes over", left])
	if edge_hit < 1.0:
		bad.append("the heap's edge stops a round over the top of the rubble")
	# nothing left lying in the air where a floor was
	var floating := 0
	var lying := 0
	for n in world.get_tree().get_nodes_in_group("wreckage"):
		if not (n is Effects.Debris) or not (n as Effects.Debris).at_rest():
			continue
		var q: Vector3 = (n as Node3D).global_position
		if (fr.affine_inverse() * q).abs().x > hv.x + 3.0 or (fr.affine_inverse() * q).abs().z > hv.y + 3.0:
			continue
		lying += 1
		var under: float = maxf(Sim.height_at(q.x, q.z), Obstacles.floor_under(q.x, q.z, q.y + 0.3))
		if q.y - under > 1.0:
			floating += 1
			if floating <= 4:
				print("[facade]   in the air: %s in the frame, %.1f over the ground, floor under %.1f, %s" % [
					str((fr.affine_inverse() * q).snapped(Vector3.ONE * 0.1)), q.y - Sim.height_at(q.x, q.z),
					Obstacles.floor_under(q.x, q.z, q.y + 0.3) - fr.origin.y,
					"rest y %.1f" % ((n as Effects.Debris).get("_floor_y") - fr.origin.y) if (n as Object).get("_floor_y") != null else ""])
	print("[facade] %d pieces lying on the site, %d of them more than a metre over what is under them" % [lying, floating])
	if floating > 0:
		bad.append("debris left in the air")
	if left > 0:
		bad.append("%d boxes of the shell left standing with nothing drawn" % left)
	await _rig_photo(eye + out_n * 6.0, fr * Vector3(0, 1.0, 0), "facade_heap")
	print("[facade] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

#region --cratertest
## Holes in the ground and what they take with them: a 105 in the street
## leaves a crater you stand in, drawn, with no road painted in it; one under
## the side of a block brings its walls down; the clutter and the trees in one
## go and do not come back; a building with no walls of its own to lose comes
## down whole. --preset=cqb:foot --cqbtown=1 --cratertest (--cratershot=DIR)
var _cr_test := false

func tick_crater_test() -> void:
	if not _cr_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_cr_test = false
	_run_crater_test()

func _run_crater_test() -> void:
	var bad: Array = []
	var ts: TownSet = world.cqb.dressing
	var c := Vector3(world.cqb.centre.x, 0.0, world.cqb.centre.y)
	# 1. a 105 in the open street near the middle
	var spot := Vector3.INF
	for k in 200:
		var p := c + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))
		p.y = Sim.height_at(p.x, p.z)
		if Obstacles.blocks(p + Vector3(0, 0.5, 0), 8.0) < 0 and not Craters.in_any(p.x, p.z, 10.0) \
				and Sim.roads.bridge_floor(p.x, p.z, p.y + 3.0) < p.y:
			spot = p
			break
	if spot == Vector3.INF:
		print("[crater] RESULT: SKIPPED -- no open ground in the town")
		world.get_tree().quit()
		return
	var g0: float = Sim.height_at(spot.x, spot.z)
	var d0: float = Terrain.drawn_ground(spot.x, spot.z, spot + Vector3(0, 30, 0))
	var n0: int = Craters.dug
	await _rig_photo(spot + Vector3(14, 9, 14), spot, "crater_before")
	Effects.explosion(world, spot + Vector3(0, 0.6, 0), 22.0)
	for k in 30:
		await world.get_tree().process_frame
	var g1: float = Sim.height_at(spot.x, spot.z)
	var d1: float = Terrain.drawn_ground(spot.x, spot.z, spot + Vector3(0, 30, 0))
	var patch: bool = false
	for cr in Craters.list:
		if is_instance_valid(cr[Craters.MI]) and (cr[Craters.MI] as MeshInstance3D).visible:
			patch = true
	var cut: int = int(world.terrain._mat.get_shader_parameter("crater_n"))
	print("[crater] 105 in the street: %d dug, ground %.2f -> %.2f m, drawn %.2f -> %.2f m, patch %s, terrain holes %d" % [
		Craters.dug - n0, g0, g1, d0, d1, str(patch), cut])
	if Craters.dug == n0:
		bad.append("no crater dug")
	if g0 - g1 < 0.8:
		bad.append("the ground went down only %.2f m" % (g0 - g1))
	if d0 - d1 < 0.8:
		bad.append("the drawn ground went down only %.2f m" % (d0 - d1))
	if not patch or cut < 1:
		bad.append("the crater is not drawn")
	await _rig_photo(spot + Vector3(14, 9, 14), spot, "crater_105")
	await _rig_photo(spot + Vector3(0.5, 40, 0.5), spot, "crater_105_top")
	# 2. under the side of a block
	var shell: BuildingShell = null
	for h in ts._hollowed:
		# (not one on columns: their footings go down past any crater)
		if (h as Array).size() > 6 and is_instance_valid(h[6]) and not (h[6] as BuildingShell).tall() \
				and Obstacles.top_of((h[6] as BuildingShell).block_id) - (h[6] as BuildingShell).frame.origin.y > 9.0:
			shell = h[6]
			break
	if shell != null:
		var fr: Transform3D = shell.frame
		var side: Vector3 = fr * Vector3(0, 0, shell.half.y + 1.0)
		side.y = Sim.height_at(side.x, side.z)
		shell.ensure_upper()
		var n_st: int = shell.storeys.size()
		var id: int = shell.block_id
		Craters.dig(side, maxf(shell.half.x * 0.9, 6.0), 3.0)
		for k in Engine.physics_ticks_per_second * 14:
			await world.get_tree().physics_frame
		var after: String = "DOWN" if Obstacles.gone(id) else "%d storeys" % (shell.storeys.size() if is_instance_valid(shell) else 0)
		print("[crater] a crater under the front of a %d storey block: %s" % [n_st, after])
		if not Obstacles.gone(id) and is_instance_valid(shell) and shell.storeys.size() >= n_st:
			bad.append("a block with the ground gone from under its front stood")
		await _rig_photo(side + fr.basis.z * 30.0 + Vector3(0, 12, 0), side + Vector3(0, 4, 0), "crater_block")
	else:
		print("[crater] no block without columns is opened here: none dug under")
	# 3. the clutter: a prop, dug under, gone, and not set out again
	var prop: MeshInstance3D = null
	for id2 in ts._box_mesh.keys():
		var m: Variant = (ts._box_mesh[id2] as Array)[0]
		if is_instance_valid(m) and not Craters.in_any((m as Node3D).global_position.x, (m as Node3D).global_position.z, 4.0):
			prop = m
			break
	if prop != null:
		var pp: Vector3 = prop.global_position
		var ids: Array = []
		for id3 in ts._box_mesh.keys():
			if (ts._box_mesh[id3] as Array)[0] == prop:
				ids.append(id3)
		Craters.dig(Vector3(pp.x, Sim.height_at(pp.x, pp.z), pp.z), 3.0, 1.0)
		await world.get_tree().process_frame
		var boxes_left := 0
		for id4 in ids:
			if not Obstacles.gone(int(id4)):
				boxes_left += 1
		var again: bool = ts._room(pp.x, pp.z, 1.5)
		print("[crater] a prop dug under: drawn %s, boxes left %d, room for another there %s" % [
			str(is_instance_valid(prop) and not prop.is_queued_for_deletion()), boxes_left, str(again)])
		if is_instance_valid(prop) and not prop.is_queued_for_deletion():
			bad.append("the prop in a crater is still drawn")
		if boxes_left > 0:
			bad.append("the prop in a crater is still solid")
		if again:
			bad.append("a town set up again would put something in the crater")
	# 4. the trees: the nearest standing one to the town, dug under
	var tree_at := Vector3.INF
	var tree_mmi: MultiMeshInstance3D = null
	var tree_i := -1
	var bt: Vector3 = Sim.world_to_boot(c)
	var tbest := INF
	for ch in world.scenery.get_children():
		if not world.scenery._nature_xf.has(ch) or not (String(ch.name).begins_with("tree_") or String(ch.name).begins_with("pine_")):
			continue
		var xs0: Array = world.scenery._nature_xf[ch]
		for i in xs0.size():
			var o: Vector3 = (xs0[i] as Transform3D).origin
			var dd: float = Vector2(o.x - bt.x, o.z - bt.z).length()
			if dd < tbest and (xs0[i] as Transform3D).basis.get_scale().x > 0.01:
				tbest = dd
				tree_mmi = ch
				tree_i = i
				tree_at = o
	if tree_mmi != null:
		var w: Vector3 = Sim.boot_to_world(tree_at)
		Craters.dig(Vector3(w.x, Sim.height_at(w.x, w.z), w.z), 2.5, 0.8)
		var sc: float = ((world.scenery._nature_xf[tree_mmi] as Array)[tree_i] as Transform3D).basis.get_scale().x
		print("[crater] a tree %.0f m from town dug under: scale now %.3f" % [tbest, sc])
		if sc > 0.01:
			bad.append("the tree in a crater still stands")
	# 5. a building with no walls of its own: dug under its middle
	var whole := -1
	for id5 in Obstacles.ids_in(Vector2(c.x - 1500, c.z - 1500), Vector2(c.x + 1500, c.z + 1500)):
		if Obstacles._squash.has(id5) and not Obstacles._shelled.has(id5) and not Obstacles.is_rubble(id5) \
				and minf(Obstacles.half_of(id5).x, Obstacles.half_of(id5).y) > 3.0 \
				and Obstacles.centre_of(id5).y < Sim.height_at(Obstacles.centre_of(id5).x, Obstacles.centre_of(id5).z) + 1.0:
			whole = id5
			break
	if whole >= 0:
		var wc: Vector3 = Obstacles.centre_of(whole)
		Craters.dig(Vector3(wc.x, Sim.height_at(wc.x, wc.z), wc.z), maxf(Obstacles.half_of(whole).x, 4.0), 2.0)
		print("[crater] a building (%.0f x %.0f) dug under: %s, heap %d" % [Obstacles.half_of(whole).x * 2.0,
			Obstacles.half_of(whole).y * 2.0, "DOWN" if Obstacles.gone(whole) else "standing", Obstacles.rubble_of(whole)])
		if not Obstacles.gone(whole):
			bad.append("a building over a crater still stands")
	else:
		print("[crater] no building without walls of its own near the town")
	# 6. a barrage: what a gunship's forty does to the frame, a crater a round
	Sim.profiling = true
	var t_dig := 0
	var worst_dig := 0
	var frames: Array = []
	var last: int = Time.get_ticks_usec()
	for k in 100:
		var p2 := c + Vector3(randf_range(-110, 110), 0, randf_range(-110, 110))
		p2.y = Sim.height_at(p2.x, p2.z) + 0.3
		var t0: int = Time.get_ticks_usec()
		Effects.explosion(world, p2, 9.0, false, true, 2.25)
		var dt: int = Time.get_ticks_usec() - t0
		t_dig += dt
		worst_dig = maxi(worst_dig, dt)
		Sim.prof_reset()
		await world.get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		frames.append(now - last)
		if now - last > 40000:
			var parts := PackedStringArray()
			for r in Sim.prof_report().slice(0, 5):
				parts.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
			print("[crater]   slow frame %.1f ms (explosion %.1f ms): %s" % [(now - last) / 1000.0, dt / 1000.0, ", ".join(parts)])
		last = now
	for k in 60:
		Sim.prof_reset()
		await world.get_tree().process_frame
		var now2: int = Time.get_ticks_usec()
		if now2 - last > 40000:
			var parts2 := PackedStringArray()
			for r in Sim.prof_report().slice(0, 5):
				parts2.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
			print("[crater]   slow frame after %.1f ms: %s" % [(now2 - last) / 1000.0, ", ".join(parts2)])
		frames.append(now2 - last)
		last = now2
	frames.sort()
	print("[crater] 100 forty-mm bursts: %d craters now, explosion %.2f ms mean, %.1f ms worst; frames median %.1f ms, worst %.1f ms" % [
		Craters.list.size(), t_dig / 100000.0, worst_dig / 1000.0, frames[frames.size() >> 1] / 1000.0, frames[-1] / 1000.0])
	var t1: int = Time.get_ticks_usec()
	for k in 20000:
		Sim.height_at(c.x + randf_range(-100, 100), c.z + randf_range(-100, 100))
	print("[crater] height_at with craters about: %.2f us a call" % ((Time.get_ticks_usec() - t1) / 20000.0))
	# 7. a tactical nuke on the ground, then a strategic one well away
	for nk in [[Killstreaks.TAC_LETHAL, Vector3(260, 0, 140)], [Killstreaks.STRAT_LETHAL, Vector3(-2600, 0, -1800)]]:
		var lethal: float = nk[0]
		var np: Vector3 = c + (nk[1] as Vector3)
		if lethal < 300.0:
			# on the biggest block standing near there, so there is a town to
			# flatten under it
			var big := 0.0
			for id in Obstacles._ids_in(Vector2(np.x - 150, np.z - 150), Vector2(np.x + 150, np.z + 150)):
				if Obstacles._dead[id] != Obstacles.LIVE:
					continue
				var bb: int = id * Obstacles.STRIDE
				var area: float = Obstacles._ent[bb + 3] * Obstacles._ent[bb + 5]
				if area > big and Obstacles._ent[bb + 4] > 8.0:
					big = area
					np = Obstacles.centre_of(id)
		np.y = Sim.height_at(np.x, np.z)
		var ng0: float = np.y
		var tn: int = Time.get_ticks_usec()
		if lethal < 300.0:
			# blood on the road there first, to see where it ends up
			for k in 6:
				Effects.blood_pool(world, np + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)), 1.0)
			# the way a player calls it: the killstreak, which goes off a
			# moment later
			world.cqb.streaks.add_nuke(0.05, np, lethal, false)
			for k in 20:
				await world.get_tree().process_frame
				if Craters.dug > 0 and Craters.in_any(np.x, np.z):
					break
		else:
			Effects.nuke(world, np, lethal)
		# weapons let go by men standing over it as it went off, at their hands
		for gx in range(-3, 4):
			for gz in range(-3, 4):
				var dp := np + Vector3(gx * 12.0, 0.0, gz * 12.0)
				dp.y = Sim.height_at(dp.x, dp.z) + 1.2
				Firearm.drop(world, "carbine", 30, dp)
		var nms: float = (Time.get_ticks_usec() - tn) / 1000.0
		var worst_f := 0
		var lastn: int = Time.get_ticks_usec()
		for k in 30:
			await world.get_tree().process_frame
			var nowk: int = Time.get_ticks_usec()
			worst_f = maxi(worst_f, nowk - lastn)
			lastn = nowk
		var held := 0
		for cc in Craters.list:
			if (cc[Craters.AT] as Vector3).distance_to(np) < 50.0:
				held = maxi(held, int(float(cc[Craters.R])))
		# how long before it is drawn, up to five seconds
		var t_draw: int = Time.get_ticks_msec()
		var drawn_ms := -1
		while Time.get_ticks_msec() - t_draw < 5000:
			for cc4 in Craters.list:
				if (cc4[Craters.AT] as Vector3).distance_to(np) < 50.0 and is_instance_valid(cc4[Craters.MI]) \
						and (cc4[Craters.MI] as MeshInstance3D).visible:
					drawn_ms = Time.get_ticks_msec() - t_draw
			if drawn_ms >= 0:
				break
			await world.get_tree().process_frame
		print("[crater]   drawn %s" % ("after %d ms more" % drawn_ms if drawn_ms >= 0 else "NOT within 5 s"))
		if drawn_ms < 0:
			var cur2: Craters = Craters.current
			var cam2 := world.get_viewport().get_camera_3d()
			for ci2 in Craters.list.size():
				var e2: Array = Craters.list[ci2]
				if (e2[Craters.AT] as Vector3).distance_to(np) < 50.0:
					print("[crater]   debug: #%d of %d, r %.0f lod %d mi %s vis %s cut %s (%d cut); eye %s cam %s; process %s" % [
						ci2, Craters.list.size(), float(e2[Craters.R]), int(e2[Craters.LOD]), str(is_instance_valid(e2[Craters.MI])),
						str((e2[Craters.MI] as MeshInstance3D).visible) if is_instance_valid(e2[Craters.MI]) else "-",
						str(cur2._cut.has(ci2)), cur2._cut.size(), str(cur2._last_eye.round()),
						str(cam2.global_position.round()) if cam2 != null else "none", str(cur2.is_processing())])
		var verts := 0
		var shown := false
		for cc2 in Craters.list:
			if (cc2[Craters.AT] as Vector3).distance_to(np) < 50.0 and is_instance_valid(cc2[Craters.MI]):
				verts = ((cc2[Craters.MI] as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0)
				shown = (cc2[Craters.MI] as MeshInstance3D).visible
		if not shown:
			bad.append("nuke crater (lethal %.0f) not drawn" % lethal)
		# 8 s on, the heaps all laid: nothing left hanging over the hole, and
		# no heap laid down inside it
		for k in Engine.physics_ticks_per_second * 8:
			await world.get_tree().physics_frame
		var reach_n: float = float(held) * 1.35
		var air_boxes := 0
		for id in Obstacles._ids_in(Vector2(np.x - reach_n, np.z - reach_n), Vector2(np.x + reach_n, np.z + reach_n)):
			if Obstacles._dead[id] != Obstacles.LIVE:
				continue
			var cb: Vector3 = Obstacles.centre_of(id)
			var base: float = Obstacles._ent[id * Obstacles.STRIDE + 1]
			var gy: float = Sim.height_at(cb.x, cb.z)
			if Vector2(cb.x - np.x, cb.z - np.z).length() < reach_n and base > gy + 1.0 \
					and base < gy - Craters.dip(cb.x, cb.z) + 1.5:
				air_boxes += 1
		var air_heaps := 0
		for n in world.get_tree().get_nodes_in_group("rubble"):
			if n is Scenery.Rubble:
				var rp: Vector3 = (n as Node3D).global_position
				if Vector2(rp.x - np.x, rp.z - np.z).length() < reach_n and (rp.y > Sim.height_at(rp.x, rp.z) + 1.0
						or Craters.dip(rp.x, rp.z) < -Craters.GONE_WITH_IT):
					air_heaps += 1
		var air_flat := 0
		for t in TownSet.live:
			if is_instance_valid(t):
				for ch in (t as Node).get_children():
					if ch is MeshInstance3D and ch.has_meta("flat"):
						var fp: Vector3 = (ch as Node3D).global_position
						if Vector2(fp.x - np.x, fp.z - np.z).length() < reach_n and fp.y > Sim.height_at(fp.x, fp.z) + 1.0:
							air_flat += 1
		var air_pools := 0
		for n2 in world.get_tree().get_nodes_in_group("pools"):
			var pp: Vector3 = (n2 as Node3D).global_position
			if Vector2(pp.x - np.x, pp.z - np.z).length() < reach_n and pp.y > Sim.height_at(pp.x, pp.z) + 0.3:
				air_pools += 1
		var air_drops := 0
		var drops_n := 0
		for n3 in world.get_tree().get_nodes_in_group("pickups"):
			if n3 is Firearm.Drop and (n3 as Node3D).global_position.distance_to(np) < 60.0:
				drops_n += 1
				var dq: Vector3 = (n3 as Node3D).global_position
				if dq.y - Firearm.floor_for(dq) > 0.3:
					air_drops += 1
		# a solid heap in the bowl with no heap drawn on it: a wall you cannot see
		var unseen := 0
		var drawn_heaps: Array = world.get_tree().get_nodes_in_group("rubble")
		for id2 in Obstacles._ids_in(Vector2(np.x - reach_n, np.z - reach_n), Vector2(np.x + reach_n, np.z + reach_n)):
			if Obstacles._dead[id2] != 0 or not Obstacles.is_rubble(id2):
				continue
			var hc: Vector3 = Obstacles.centre_of(id2)
			var seen := false
			for hn in drawn_heaps:
				if is_instance_valid(hn) and hn is Node3D and Vector2((hn as Node3D).global_position.x - hc.x,
						(hn as Node3D).global_position.z - hc.z).length() < 4.0:
					seen = true
					break
			if not seen and Craters.dip(hc.x, hc.z) < -Craters.GONE_WITH_IT:
				unseen += 1
		print("[crater]   left in the air over it: %d boxes, %d heaps, %d squashed blocks, %d pools, %d of %d dropped weapons; %d solid heaps with nothing drawn" % [
			air_boxes, air_heaps, air_flat, air_pools, air_drops, drops_n, unseen])
		if unseen > 0:
			bad.append("invisible heaps in a nuke crater")
		if air_boxes + air_heaps + air_flat + air_pools + air_drops > 0:
			bad.append("things left floating over a nuke crater")
			var cur: Craters = Craters.current
			for ci in Craters.list.size():
				var cc3: Array = Craters.list[ci]
				if (cc3[Craters.AT] as Vector3).distance_to(np) < 400.0 and float(cc3[Craters.R]) > 20.0:
					print("[crater]   debug: #%d at %s r %.0f lod %d mi %s cut %s; eye %s; current %s" % [ci,
						str((cc3[Craters.AT] as Vector3).round()), float(cc3[Craters.R]), int(cc3[Craters.LOD]),
						str(is_instance_valid(cc3[Craters.MI])), str(cur._cut.has(ci)) if cur != null else "-",
						str(world.get_viewport().get_camera_3d().global_position.round()) if world.get_viewport().get_camera_3d() != null else "none",
						str(cur != null)])
		print("[crater] nuke (lethal %.0f m): crater %d m across the bowl, ground %.1f -> %.1f m; %.1f ms to dig, worst frame after %.1f ms, patch %d vertices" % [
			lethal, held, ng0, Sim.height_at(np.x, np.z), nms, worst_f / 1000.0, verts])
		if held < lethal * 0.15 or ng0 - Sim.height_at(np.x, np.z) < 8.0:
			bad.append("nuke crater too small")
		if lethal < 300.0:
			await _rig_photo(np + Vector3(90, 45, 90), np, "crater_nuke_tac")
		else:
			await _rig_photo(np + Vector3(600, 300, 600), np, "crater_nuke_strat")
	print("[crater] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --towertest
## A downtown tower: opened, built up floor by floor as if climbed, then its
## ground floor blown out along one side -- does it come down whole, leaning
## that way, onto what is beside it, and leave a heap? And what did the worst
## frame cost? --preset=cqb:foot --cqbtown=1 --towertest
var _tw_test := false

## --sunland (with --preset=sundock): H autoland, into each kind of slot in
## turn: SOVEREIGN's deck, then lift and into the carrier docked in her.
var _sun_land := 0
var _sun_land_t := 0.0
var _sun_land_into := ""
func _tick_sun_land() -> void:
	var ship: Starship = world.rocket as Starship
	if not is_instance_valid(ship) or Time.get_ticks_msec() < 6000:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if _sun_land_t == 0.0:
		_sun_land_t = now
		var picks: Array = CapitalShip.landing_choices(ship._s, ship.away, CapitalShip.PARKED_BOX)
		var names: Array = []
		for pk in picks:
			names.append("%s %.0f" % [(pk[0] as CapitalShip).title, float(pk[2])])
		print("SUNLAND choices: ", names)
		# the carrier inside her, if it is offered
		var want := -1
		for i in picks.size():
			if _sun_land == 2 and is_instance_valid((picks[i][0] as CapitalShip).host):
				want = i
				break
			if _sun_land == 1 and not is_instance_valid((picks[i][0] as CapitalShip).host):
				want = i
				break
		if want < 0:
			print("SUNLAND FAIL: no slot of that kind offered")
			_sun_land = 0
			return
		ship._land_pick = want - 1
		ship._land_let_go = now
		ship.engage()
		_sun_land_into = (picks[want][0] as CapitalShip).title
		print("SUNLAND into ", _sun_land_into, " legs ", ship._land_legs.size())
	var el: float = now - _sun_land_t
	if int(el * 10.0) % 50 == 0 and is_instance_valid(ship._land_cap):
		var lc: CapitalShip = ship._land_cap
		print("SUNLAND t=%.1f docked=%s legs=%d at %s v %s att %s" % [el, ship.docked, ship._land_legs.size(),
			lc.local_of(ship._s), Orbit.vel_of(ship._s).length(), ship._att.z])
	if ship.docked:
		print("SUNLAND PASS %d: down in the %s after %.0f s, alive %s" % [_sun_land, ship._dock_cap.title, el, ship.alive])
		if _sun_land == 1:
			# lift off and go again, for the carrier inside
			ship.docked = false
			ship._dock_cap = null
			ship.start_near(Starship.sovereign(), 4000.0)
			_sun_land = 2
			_sun_land_t = 0.0
		else:
			_sun_land = 0
			world.get_tree().quit()
	elif not ship.alive or el > 400.0:
		print("SUNLAND FAIL: alive %s after %.0f s, legs %d" % [ship.alive, el, ship._land_legs.size()])
		_sun_land = 0
		world.get_tree().quit()

func tick_tower_test() -> void:
	if _sun_land > 0:
		_tick_sun_land()
	if _handshot != "" and is_instance_valid(world.walker) and Time.get_ticks_msec() > 12000:
		var hp := _handshot
		_handshot = ""
		_run_handshot(hp)
	if _boltshot != "" and is_instance_valid(world.walker) and Time.get_ticks_msec() > 12000:
		var bp := _boltshot
		_boltshot = ""
		_run_boltshot(bp)
	if _cockpitshots != "" and Time.get_ticks_msec() > 5000:
		var cd := _cockpitshots
		_cockpitshots = ""
		_run_cockpitshots(cd)
	if _lineup != "" and Time.get_ticks_msec() > 9000:
		var lp := _lineup
		_lineup = ""
		_run_lineup(lp)
	if _sound_test and is_instance_valid(world.walker) and Time.get_ticks_msec() > 12000:
		_sound_test = false
		_run_sound_test()
	if _gather_test and is_instance_valid(world.walker) and Time.get_ticks_msec() > 14000:
		_gather_test = false
		_run_gather_test()
	if _crag_test and is_instance_valid(world.walker):
		_crag_test = false
		_run_crag_test()
	if _cs_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_cs_test = false
		_run_car_stage_test()
	if _tw_show and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_tw_show = false
		_run_tower_show()
	if _kt_test != "" and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		if _kt_test == "crushtest":
			_run_crush_test()
		elif _kt_test.begins_with("openbench"):
			TownSet.staged = not _kt_test.ends_with("=whole")
			_run_open_bench()
		elif _kt_test == "refall":
			_run_refall()
		elif _kt_test.begins_with("loadshots"):
			_run_load_shots(_kt_test.get_slice("=", 1))
		elif _kt_test.begins_with("floortest"):
			_run_floor_test(_kt_test.get_slice("=", 1) if _kt_test.contains("=") else "")
		else:
			_run_fuel_kill()
		_kt_test = ""
	if not _tw_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_tw_test = false
	_run_tower_test()

var _cs_test := false
var _crag_test := false
var _crag_shot := ""

func _crag_picture(cam: Camera3D, path: String) -> void:
	for i in 240:
		cam.make_current()
		await world.get_tree().process_frame
	var img: Image = world.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[crag] picture %s" % path)

## Rock out of the ground: how many masses round him, what a tile costs to lay
## out, and a stacked cliff mass blown: it breaks to rubble and the one on it
## comes down too. --preset=ground:foot --cragtest
func _run_crag_test() -> void:
	for i in 120:
		await world.get_tree().physics_frame
	var me: Vector3 = world.walker.global_position
	var b: Vector3 = Sim.world_to_boot(me)
	var t0: int = Time.get_ticks_usec()
	var n := 0
	var cliffs := 0
	var stacked: Array = []
	var tiles := 0
	var r := 12
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var tx: int = floori(b.x / Crags.TILE) + i
			var tz: int = floori(b.z / Crags.TILE) + j
			Crags._plans.erase(Vector2i(tx, tz))
			var pl: Array = Crags.plan(tx, tz)
			tiles += 1
			n += pl.size()
			for m in pl:
				if (m[2] as Vector3).x >= 10.0:
					cliffs += 1
				if String(m[6]) != "" and stacked.is_empty():
					stacked = m
	var per: float = float(Time.get_ticks_usec() - t0) / float(tiles)
	var sls: Array = []
	var prs: Array = []
	var rng := RandomNumberGenerator.new()
	for i in 4000:
		var q := me + Vector3(rng.randf_range(-6000, 6000), 0, rng.randf_range(-6000, 6000))
		sls.append(1.0 - Sim.normal_at(q.x, q.z).y)
		prs.append(Crags.prominence(q))
	sls.sort()
	prs.sort()
	var pick := func(a: Array) -> String:
		return "50%% %.4f  90%% %.4f  97%% %.4f  99%% %.4f  max %.4f" % [a[2000], a[3600], a[3880], a[3960], a[3999]]
	print("[crag] slope: %s" % pick.call(sls))
	print("[crag] prominence m: %s" % pick.call(prs))
	print("[crag] %d tiles round him: %d masses, %d cliff-sized, %.0f us a tile to lay out" % [tiles, n, cliffs, per])
	if stacked.is_empty():
		print("[crag] no stacked cliff within 2 km\n[crag] RESULT: FAIL")
		world.get_tree().quit()
		return
	var below: Array = []
	for m in Crags.plan(Crags._key_of(stacked[0]).x, Crags._key_of(stacked[0]).y):
		if String(m[0]) == String(stacked[6]):
			below = m
	var foot: Vector3 = Sim.boot_to_world(below[1])
	print("[crag] blowing %s (%.0f m across, %.0f up) with %s on it" % [below[0], (below[2] as Vector3).x,
		(below[2] as Vector3).y, stacked[0]])
	var cam: Camera3D = null
	if _crag_shot != "":
		if is_instance_valid(world.hud):
			world.hud.visible = false
		for c in world.find_children("*", "Control", true, false):
			if (c as Control).is_visible_in_tree() and String(c.name).to_lower().contains("deploy"):
				(c as Control).visible = false
		cam = Camera3D.new()
		world.add_child(cam)
		var sz0: Vector3 = below[2]
		var eye: Vector3 = foot + Vector3(sz0.x * 2.2, sz0.y * 1.6 + 6.0, sz0.x * 2.6)
		eye.y = maxf(eye.y, Sim.height_at(eye.x, eye.z) + 3.0)
		cam.far = 4000.0
		cam.look_at_from_position(eye, foot + Vector3(0, sz0.y * 0.8, 0), Vector3.UP)
		await _crag_picture(cam, _crag_shot + "_before.png")
		var cgd: Crags = Crags.current
		var inst := 0
		var vis := 0
		for k2 in cgd._tiles:
			for mmi in cgd._tiles[k2]["mms"].values():
				inst += (mmi as MultiMeshInstance3D).multimesh.instance_count
				if (mmi as MultiMeshInstance3D).is_visible_in_tree():
					vis += 1
		print("[crag] drawn: %d tiles, %d instances, %d visible mmis; crags node in tree %s; cam %s current %s" % [
			cgd._tiles.size(), inst, vis, str(cgd.is_inside_tree()), str(cam.global_position),
			str(world.get_viewport().get_camera_3d() == cam)])
	var cg: Crags = Crags.current
	var k := 0
	while float(Crags._hp.get(below[0], float(below[5]))) > 0.0 and k < 40:
		Effects.explosion(world, foot + Vector3(0, 1.0, 0), 8.0)
		k += 1
		await world.get_tree().physics_frame
	if cam != null:
		for shot in 4:
			for i in 45:
				cam.make_current()
				await world.get_tree().physics_frame
			await RenderingServer.frame_post_draw
			world.get_viewport().get_texture().get_image().save_png("%s_fall%d.png" % [_crag_shot, shot])
	var waited := 0
	while is_instance_valid(cg._rubble) and not cg._rubble.flying.is_empty() and waited < 2000:
		waited += 1
		await world.get_tree().physics_frame
	# none of them on top of a stack: how high each lies off the ground
	var highest := 0.0
	var hung := 0
	var spots := {}
	var apart := 0.0
	if is_instance_valid(cg._rubble):
		for p in cg._rubble.pieces:
			var pf: Vector3 = p[0]
			highest = maxf(highest, pf.y - Sim.height_at(pf.x, pf.z))
			apart = maxf(apart, Vector2(pf.x - foot.x, pf.z - foot.z).length())
			spots[Vector2i(roundi(pf.x), roundi(pf.z))] = true
			if cg._rubble._rest_y(pf, p[1], float(p[2]), int(p[3])) < pf.y - 0.6:
				hung += 1
			Obstacles.move_box(int(p[3]), pf, (p[1] as Vector3).x * 0.42, (p[1] as Vector3).y * 0.9, (p[1] as Vector3).z * 0.42, float(p[2]))
	print("[crag] at rest %.1f s after; the highest lies %.1f m up, %d hang in the air, %d different spots, the furthest %.0f m off" % [
		waited / 120.0, highest, hung, spots.size(), apart])
	if cam != null:
		await _crag_picture(cam, _crag_shot + "_after.png")
	var top_gone: bool = float(Crags._hp.get(stacked[0], 1.0)) <= 0.0
	var lumps: int = cg._rubble.pieces.size() if is_instance_valid(cg._rubble) else 0
	print("[crag] down after %d charges; the one on it down %s; %d lumps lying" % [k, str(top_gone), lumps])
	print("[crag] RESULT: %s" % ("PASS" if top_gone and lumps > 0 and hung == 0 and spots.size() > lumps * 0.8 and apart < 90.0 else "FAIL"))
	world.get_tree().quit()

## What a collapse left that it should not have: debris resting on nothing,
## and boxes standing with nothing drawn for them. Every box within 220 m of
## `o` over 3 m off the ground is put down to what owns it; what nothing owns
## is listed.
func _collapse_leftovers(o: Vector3) -> void:
	var owned := {}
	for tv in TownSet.live:
		if not is_instance_valid(tv):
			continue
		for h in (tv as TownSet)._hollowed:
			if h.size() > 6 and is_instance_valid(h[6]):
				for b in (h[6] as BuildingShell).boxes():
					owned[int(b)] = "shell"
				var sh0: BuildingShell = h[6]
				var bid0: int = sh0.block_id
				if bid0 >= 0:
					# held up, or not: the walls of the storeys under it
					var alive := 0
					var all_w := 0
					for st0 in sh0.storeys:
						for pp in (st0 as Dictionary)["parts"]:
							if String(pp[4]) == "wall" and int(pp[2]) != bid0:
								all_w += 1
								if bool(pp[3]):
									alive += 1
					owned[bid0] = "shell-block %d/%d walls%s" % [alive, all_w, " (toppling)" if sh0._toppling else ""]
		for rs in (tv as TownSet).ruin_shells:
			if is_instance_valid(rs):
				for b in (rs as BuildingShell).boxes():
					owned[int(b)] = "ruin"
	for fr in FallenRubble.live:
		for pc in (fr as FallenRubble).pieces:
			owned[int(pc[3])] = "slab"
			for more in fr._more.get(int(pc[3]), []):
				owned[int(more)] = "slab"
	for b in Door.by_box:
		owned[int(b)] = "door"
	for l in Lift.all:
		if is_instance_valid(l):
			for d in (l as Lift)._doors:
				owned[int(d[0])] = "lift-dead" if (l as Lift)._broken else "lift"
	var by := {}
	var odd: Array = []
	for id in Obstacles.ids_in(Vector2(o.x - 220, o.z - 220), Vector2(o.x + 220, o.z + 220)):
		if Obstacles.gone(id):
			continue
		var c: Vector3 = Obstacles.centre_of(id)
		var g: float = Sim.height_at(c.x, c.z)
		var top: float = Obstacles.top_of(id)
		if top < g + 3.0:
			continue
		var k: String = str(owned.get(id, "heap" if Obstacles.is_rubble(id) else ("block" if Obstacles._squash.has(id) else "?")))
		by[k.split(" ")[0]] = int(by.get(k.split(" ")[0], 0)) + 1
		if k == "?" or k.begins_with("shell-block"):
			odd.append([id, k, snappedf(c.y - g, 0.1), snappedf(top - g, 0.1), Obstacles.half_of(id)])
	print("[tower] boxes over 3 m within 220 m, by owner: %s" % str(by))
	for e in odd.slice(0, 12):
		print("[tower]   %s" % str(e))
	# debris lying on nothing
	var floating := 0
	var lying := 0
	for n in world.get_tree().get_nodes_in_group("wreckage"):
		if not (n is Effects.Debris) or not (n as Effects.Debris).at_rest():
			continue
		lying += 1
		var p: Vector3 = (n as Node3D).global_position
		var under: float = maxf(Sim.height_at(p.x, p.z), Obstacles.floor_under(p.x, p.z, p.y + 0.3))
		if p.y - (n as Effects.Debris).rest_offset > under + 0.6:
			floating += 1
	var sl_float := 0
	for fr in FallenRubble.live:
		var f: FallenRubble = fr
		for pc in f.pieces:
			var y: float = f._rest_y(pc[0], pc[1], float(pc[2]), int(pc[3]))
			Obstacles.move_box(int(pc[3]), pc[0], (pc[1] as Vector3).x * 0.5, (pc[1] as Vector3).y,
				(pc[1] as Vector3).z * 0.5, float(pc[2]))
			if (pc[0] as Vector3).y > y + 0.6:
				sl_float += 1
	print("[tower] debris at rest %d, in the air %d; slabs in the air %d" % [lying, floating, sl_float])

## A parked car and grenades: one beside it dents it and takes the glass, a
## second cripples it, a third burns it out -- not nothing and then nothing
## left. --preset=cqb:foot --cqbtown=1 --carstagetest
func _run_car_stage_test() -> void:
	for i in 90:
		await world.get_tree().physics_frame
	var me: Vector3 = world.walker.global_position
	var best: Array = []
	var bd := INF
	for c in CarWreck.cars:
		if is_instance_valid(c[0]):
			var d: float = (c[0] as Node3D).global_position.distance_to(me)
			if d < bd:
				bd = d
				best = c
	if best.is_empty():
		print("[carstage] no car found\n[carstage] RESULT: FAIL")
		world.get_tree().quit()
		return
	var mi: MeshInstance3D = best[0]
	var id: int = best[1]
	var at: Vector3 = Obstacles.centre_of(id) + Vector3(2.6, 0.4, 0.0)
	var seen: Array = []
	for k in 3:
		Effects.explosion(world, at, 4.0)
		for i in 20:
			await world.get_tree().physics_frame
		seen.append("hp %.0f stage %d gone %s" % [float(best[2]), int(best[3]), str(Obstacles.gone(id))])
		print("[carstage] blast %d: %s" % [k + 1, seen[k]])
	var ok: bool = int(best[3]) >= 1 and Obstacles.gone(id) == false or Obstacles.gone(id)
	print("[carstage] car %s, %d tracked" % [mi.name, CarWreck.cars.size()])
	print("[carstage] RESULT: %s" % ("PASS" if ok else "FAIL"))
	world.get_tree().quit()

## To watch, not to measure: the tallest tower near the arena, a camera off
## its side, and after a few seconds its ground floor blown out along the far
## side -- it leans away to the right, falls across the street and onto what
## is there. Runs on until closed. --preset=cqb:foot --cqbtown=1 --towershow
## With =DIR (windowed), pictures of it going over, from behind and low down,
## where the underside of it shows; then it quits.
var _tw_show := false
var _tw_shots := ""

func _run_tower_show() -> void:
	var ts: TownSet = world.cqb.dressing
	var best := -1
	var best_h := 0.0
	for id in Obstacles.ids_in(ts.centre - Vector2(450, 450), ts.centre + Vector2(450, 450)):
		var hh: float = Obstacles.height_of(id)
		if hh > best_h and minf(Obstacles.half_of(id).x, Obstacles.half_of(id).y) >= 12.0:
			best_h = hh
			best = id
	if best < 0 or best_h < 100.0:
		print("[towershow] no tower near this town -- try --cqbtown=1")
		return
	ts._hollow(best)
	var sh: BuildingShell = null
	for h in ts._hollowed:
		if int(h[0]) == best and (h as Array).size() > 6 and is_instance_valid(h[6]):
			sh = h[6]
	if sh == null:
		print("[towershow] the tower could not be opened")
		return
	var c: Vector3 = sh.frame.origin
	print("[towershow] a %d m tower at %s: down in 5 s" % [int(best_h), str(c.round())])
	# the man out of the way, and the camera off the tower's -z side, back far
	# enough to see all of it fall to +x
	world.walker.global_position = c + Vector3(-60.0, 0.0, -260.0)
	world.walker.set_physics_process(false)
	var cam := Camera3D.new()
	cam.name = "TowerShowCam"
	cam.fov = 60.0
	cam.far = 20000.0
	world.add_child(cam)
	# high and well back, over the roofs, looking at where it will land
	var eye: Vector3 = c + Vector3(90.0, best_h * 0.75, -best_h * 2.1)
	cam.look_at_from_position(eye, c + Vector3(best_h * 0.45, best_h * 0.25, 0.0), Vector3.UP)
	if is_instance_valid(world.hud):
		world.hud.visible = false
	cam.current = true
	var hold := func() -> void:
		if is_instance_valid(cam) and not cam.current:
			cam.current = true
	world.get_tree().process_frame.connect(hold)
	await world.get_tree().create_timer(5.0).timeout
	# the charges along the far face, one after another
	var gy: float = sh._gfy
	var z := -sh.half.y + 1.5
	while is_instance_valid(sh) and not sh._toppling and z < sh.half.y:
		var at: Vector3 = sh.frame * Vector3(sh.half.x, gy + 1.6, z)
		Effects.explosion(world, at, 3.0, true, false, -1.0, false)
		if is_instance_valid(sh) and not sh._toppling:
			sh.blast(at, 2.6)
		z += 3.0
		await world.get_tree().create_timer(0.08).timeout
	if _tw_shots != "":
		# what it is standing on, with that side of it open
		cam.look_at_from_position(sh.frame * Vector3(sh.half.x + 14.0, gy + 4.0, 5.0), sh.frame * Vector3(0.0, gy + 1.5, 0.0), Vector3.UP)
		await world.get_tree().create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/columns.png" % _tw_shots)
	cut_columns(sh)
	print("[towershow] the charges are off; it is coming down")
	if _tw_shots == "":
		return
	# held up from going down into itself, as one with a whole side out is:
	# the underside swings up into sight
	if is_instance_valid(sh) and is_instance_valid(sh._tower):
		sh._tower.lens[0].eat = 0
	cam.look_at_from_position(c + Vector3(-62.0, 9.0, -14.0), c + Vector3(5.0, 14.0, 0.0), Vector3.UP)
	for i in 8:
		await world.get_tree().create_timer(1.0).timeout
		# every other one without the dust, which is thickest just there
		for d in world.get_children():
			if d is CollapseDust:
				(d as Node3D).visible = i % 2 == 0
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/fall_%d.png" % [_tw_shots, i])
	print("[towershow] RESULT: PASS -- pictures in %s" % _tw_shots)
	world.get_tree().quit()


## Charges on the ground floor's columns, one after another till it goes.
## Returns how many columns it took.
static func cut_columns(sh: BuildingShell) -> int:
	var n := 0
	for p in ((sh.storeys[0] as Dictionary)["parts"] as Array).duplicate():
		if String(p[4]) == "column" and bool(p[3]) and not sh._toppling:
			n += 1
			sh.blast(sh.frame * ((p[1] as Vector3) + Vector3(0.6, 0.0, 0.0)), 1.0, 9.0)
	return n

func _run_tower_test() -> void:
	var ts: TownSet = world.cqb.dressing
	var best := -1
	var best_d := INF
	for site in world.scenery.sites:
		var c: Vector2 = site["c"]
		for id in Obstacles.ids_in(c - Vector2(700, 700), c + Vector2(700, 700)):
			if Obstacles.height_of(id) < 100.0 or minf(Obstacles.half_of(id).x, Obstacles.half_of(id).y) < 12.0:
				continue
			var cc: Vector3 = Obstacles.centre_of(id)
			var d: float = Vector2(cc.x - ts.centre.x, cc.z - ts.centre.y).length()
			if d < best_d:
				best_d = d
				best = id
	if best < 0:
		print("[tower] RESULT: FAIL -- no tower over 100 m anywhere")
		world.get_tree().quit()
		return
	print("[tower] tower %d m tall, %.0f m from the arena" % [int(Obstacles.height_of(best)), best_d])
	ts._hollow(best)
	var sh: BuildingShell = null
	for h in ts._hollowed:
		if int(h[0]) == best and (h as Array).size() > 6 and is_instance_valid(h[6]):
			sh = h[6]
	if sh == null:
		print("[tower] RESULT: FAIL -- it was not opened: %s" % str(ts.stats))
		world.get_tree().quit()
		return
	var t0: int = Time.get_ticks_usec()
	print("[tower] opened: %d storeys planned, %d gone into, interior %s, lift %s (%d us)" % [
		sh._plan_n, sh._inside_n, str(sh.interior), str(is_instance_valid(sh.lift)), Time.get_ticks_usec() - t0])
	var worst := 0
	for i in 4:
		var e0: int = Time.get_ticks_usec()
		sh.extend_to(sh._inside_n + BuildingShell.EXTEND_STEP)
		worst = maxi(worst, Time.get_ticks_usec() - e0)
	print("[tower] climbed: %d floors gone into, %d storeys, lift stops %d, worst step %d us" % [
		sh._inside_n, sh.storeys.size(), sh.lift.tops.size() if is_instance_valid(sh.lift) else 0, worst])
	var o: Vector3 = sh.frame.origin
	var bid: int = sh.block_id
	var foot_inv: Transform3D = sh.frame.affine_inverse()
	var foot_half: Vector2 = sh.half
	var doors_in := func() -> int:
		var n := 0
		for d in Door.all:
			if is_instance_valid(d) and (d as Door).state != Door.GONE:
				var lp: Vector3 = foot_inv * (d as Node3D).global_position
				if absf(lp.x) < foot_half.x + 0.6 and absf(lp.z) < foot_half.y + 0.6:
					n += 1
		return n
	var doors_before: int = doors_in.call()
	# the x+ face of the ground floor, blown out a bay at a time
	var gy: float = sh._gfy
	var b0: int = Time.get_ticks_usec()
	var z := -sh.half.y + 1.5
	while z < sh.half.y and not sh._toppling:
		sh.blast(sh.frame * Vector3(sh.half.x, gy + 1.6, z), 2.6)
		z += 3.0
	cut_columns(sh)
	print("[tower] blown out in %d us: toppling %s" % [Time.get_ticks_usec() - b0, str(sh._toppling)])
	var standing_near := 0
	for id in Obstacles.ids_in(Vector2(o.x - 200, o.z - 200), Vector2(o.x + 200, o.z + 200)):
		if Obstacles.height_of(id) > 6.0:
			standing_near += 1
	var slow := 0.0
	var t_end: int = Time.get_ticks_msec() + 40000
	var last: int = Time.get_ticks_usec()
	var t_down := -1
	var t_fall: int = Time.get_ticks_msec()
	var slabs := 0
	while Time.get_ticks_msec() < t_end:
		if t_down < 0 and (Obstacles.gone(bid) or Obstacles.is_rubble(bid)):
			t_down = Time.get_ticks_msec()
			t_end = t_down + 3000
			print("[tower] down %.1f s after toppling began" % [float(t_down - t_fall) / 1000.0])
		await world.get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		slow = maxf(slow, float(now - last) / 1000.0)
		last = now
	var after := 0
	for id in Obstacles.ids_in(Vector2(o.x - 200, o.z - 200), Vector2(o.x + 200, o.z + 200)):
		if Obstacles.height_of(id) > 6.0:
			after += 1
	var down: bool = Obstacles.gone(bid) or Obstacles.is_rubble(bid)
	for fr in FallenRubble.live:
		slabs += (fr as FallenRubble).pieces.size()
	print("[tower] slabs lying: %d" % slabs)
	print("[tower] after: down %s; structures over 6 m within 200 m %d -> %d; worst frame %.0f ms" % [
		str(down), standing_near, after, slow])
	_collapse_leftovers(o)
	var doors_after: int = doors_in.call()
	print("[tower] doors hung in it: %d before, %d left after" % [doors_before, doors_after])
	print("[tower] RESULT: %s" % ("PASS" if down and doors_after == 0 else "FAIL"))
	world.get_tree().quit()
#endregion

#region --crushtest, --fuelkill
## --crushtest: a tower blown out at its foot falls across the street onto
## buildings that have been opened up. The player on the roof of the first of
## them, and stand-ins in the street, inside and on the upper floors along the
## line: all killed as it lands. And of every building it brought down nothing
## is left drawn: no floor, no furniture.
## --fuelkill: a tanker goes up 18 m from the player, in the open: he dies.
## --floortest[=DIR]: buildings brought down every way there is, and nothing of
## them left drawn where they stood (with a DIR, windowed, a picture of each).
## --preset=cqb:foot --cqbtown=1 --crushtest (or --fuelkill, --floortest)
var _kt_test := ""

class StandIn extends Node3D:
	var hurt := 0.0
	var at_t := 0.0
	func _init() -> void:
		add_to_group("infantry")
	func take_hit(a: float, _by: Node = null) -> void:
		if hurt < 100.0 and hurt + a >= 100.0:
			at_t = Time.get_ticks_msec() / 1000.0
		hurt += a
	func is_alive() -> bool:
		return hurt < 100.0

func _kt_still(w: Walker, at: Vector3) -> void:
	w.sheltered = false
	w.shelter(false)
	w.set_physics_process(false)
	w.set_process(false)
	w.health = 100.0
	w.global_position = at

func _kt_alone() -> void:
	world.cqb.set_process(false)
	world.cqb.set_physics_process(false)
	for s in world.cqb.soldiers.duplicate():
		if is_instance_valid(s):
			(s as Node).queue_free()
	world.cqb.soldiers.clear()
	await world.get_tree().physics_frame

func _run_crush_test() -> void:
	await _kt_alone()
	var ts: TownSet = world.cqb.dressing
	var best := -1
	var best_d := INF
	for id in Obstacles.ids_in(ts.centre - Vector2(700, 700), ts.centre + Vector2(700, 700)):
		if Obstacles.height_of(id) < 100.0 or minf(Obstacles.half_of(id).x, Obstacles.half_of(id).y) < 12.0:
			continue
		var cc: Vector3 = Obstacles.centre_of(id)
		var d: float = Vector2(cc.x - ts.centre.x, cc.z - ts.centre.y).length()
		if d < best_d:
			best_d = d
			best = id
	ts._hollow(best)
	var sh: BuildingShell = null
	for h in ts._hollowed:
		if int(h[0]) == best and h.size() > 6:
			sh = h[6]
	var dir: Vector3 = sh.frame.basis.x.normalized()
	var side := Vector3(dir.z, 0.0, -dir.x)
	var foot: Vector3 = sh.frame * Vector3(sh.half.x, 0.0, 0.0)
	var long: float = Obstacles.height_of(best) * 0.9
	# everything along the line opened, and who stands where
	var hit: Array = []
	for id in Obstacles.ids_in(Vector2(foot.x - 200, foot.z - 200), Vector2(foot.x + 200, foot.z + 200)):
		var hv: Vector2 = Obstacles.half_of(id)
		var q: Vector3 = Obstacles.centre_of(id) - foot
		if id == best or Obstacles.gone(id) or not Obstacles._squash.has(id) or hv.x < 4.0 or hv.y < 4.0 \
				or q.dot(dir) < 5.0 or q.dot(dir) > long or absf(q.dot(side)) > sh.half.y + minf(hv.x, hv.y) * 0.5:
			continue
		var n0: int = ts._hollowed.size()
		if not ts._opened.has(id):
			ts._hollow(id)
		for h in ts._hollowed:
			if int(h[0]) == id and h.size() > 6:
				hit.append([id, h[6], q.dot(dir), h[2]])
		if ts._hollowed.size() == n0 and hit.is_empty():
			print("[crush] block %d would not open" % id)
	hit.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	var men: Array = []
	var put := func(what: String, at: Vector3) -> void:
		var m := StandIn.new()
		world.add_child(m)
		m.global_position = at
		men.append([what, m])
	for h in hit:
		var o: BuildingShell = h[1]
		var tag: String = "%.0f m along, %.0f m tall" % [h[2], o._plan_base + o._block_h - o.frame.origin.y]
		put.call("ground floor (%s)" % tag, o.frame * Vector3(0.5, 0.1, 0.5))
		put.call("roof (%s)" % tag, o.frame * Vector3(0.5, o._plan_base + o._block_h - o.frame.origin.y + 0.05, 0.5))
	var d2 := 8.0
	while d2 < long:
		for u in [-0.6, 0.0, 0.6]:
			var p: Vector3 = foot + dir * d2 + side * sh.half.y * float(u)
			p.y = Sim.height_at(p.x, p.z)
			if Obstacles.blocks(p + Vector3.UP, 0.4) < 0:
				put.call("street %.0f m along, %.1f across" % [d2, u], p)
		d2 += 12.0
	var me := Vector3.INF
	if not hit.is_empty():
		var o1: BuildingShell = hit[0][1]
		me = o1.frame * Vector3(-0.5, o1._plan_base + o1._block_h - o1.frame.origin.y + 0.05, -0.5)
	else:
		me = foot + dir * 30.0
		me.y = Sim.height_at(me.x, me.z)
	_kt_still(world.walker, me)
	print("[crush] a %.0f m tower, %d buildings under its line, %d stand-ins" % [long / 0.9, hit.size(), men.size()])
	for i in 60:
		await world.get_tree().physics_frame
	var gy: float = sh._gfy
	var z := -sh.half.y + 1.5
	# part of that side only: with all of it gone it goes over further out, and
	# is turned off the line they are stood on by what it meets there
	while z < sh.half.y and not sh._toppling and sh._walls_left(0) >= 0.85:
		sh.blast(sh.frame * Vector3(sh.half.x, gy + 1.6, z), 2.6)
		z += 3.0
	cut_columns(sh)
	var piece: TowerFall = sh._tower
	var under := {}
	var kill := {}
	men.append(["the player", world.walker])
	var is_dead := func(m: Variant) -> bool:
		return not is_instance_valid(m) or (m.dead if m is Walker else not m.is_alive())
	for i in 120 * 34:
		await world.get_tree().physics_frame
		if not is_instance_valid(piece) or piece._done >= 0.0:
			break
		# who the tower, as it is drawn, is on
		for m in men:
			if is_dead.call(m[1]):
				if not kill.has(m[0]):
					kill[m[0]] = i
				if not is_instance_valid(m[1]):
					continue
			if piece.holds((m[1] as Node3D).global_position + Vector3(0, 0.9, 0)):
				if not under.has(m[0]):
					under[m[0]] = i
	if is_instance_valid(piece):
		print("[crush] down in %.1f s, in %d lengths, turned %.2f, %d of its %d storeys gone" % [
			piece._t, piece.lens.size(), piece._psi, piece._eaten, piece._up.size() - 1])
	for i in 120 * 9:
		await world.get_tree().physics_frame
	var bad: Array = []
	for m in men:
		var dead: bool = is_dead.call(m[1])
		if under.has(m[0]) and not dead:
			bad.append("lived under it: %s" % m[0])
		elif under.has(m[0]) and kill.has(m[0]) and absi(int(kill[m[0]]) - int(under[m[0]])) > 60:
			print("[crush]   %s: dead %.1f s from it reaching them" % [m[0], (int(kill[m[0]]) - int(under[m[0]])) / 120.0])
	print("[crush] it came down on %d of %d; %d dead; the player %s" % [under.size(), men.size(),
		men.filter(func(m: Array) -> bool: return is_dead.call(m[1])).size(),
		"dead" if kill.has("the player") else "ALIVE"])
	if not kill.has("the player"):
		bad.append("the player lived")
	for h in hit:
		var gone: bool = Obstacles.gone(h[0])
		var left := -1.0
		if is_instance_valid(h[1]) and not (h[1] as BuildingShell).storeys.is_empty():
			left = (h[1] as BuildingShell)._left(0)
		var drawn: bool = is_instance_valid(h[3]) and (h[3] as Node3D).is_visible_in_tree()
		print("[crush] building %.0f m along: gone %s, walls left on the ground floor %.2f, still drawn %s" % [h[2], str(gone), left, str(drawn)])
		if drawn and (gone or left < 0.05):
			bad.append("the building %.0f m along is down and its floor is left" % h[2])
	for b in bad:
		print("[crush]   %s" % b)
	print("[crush] RESULT: %s" % ("PASS" if bad.is_empty() else "FAIL"))
	world.get_tree().quit()

## What a building costs the frame it is opened in, and those after it, as
## someone walks up to it: every step of it timed, each a tick of its own.
func _run_open_bench() -> void:
	await _kt_alone()
	world.street_fight._open_tick = 1.0e9
	var steps: Array = []
	var opened := 0
	for tv in TownSet.live:
		var ts: TownSet = tv
		while ts.furnish_next():
			pass
		var at: Array = []
		for i in 7:
			for k in 7:
				at.append(Vector3(ts.centre.x + (i - 3) * 110.0, 0.0, ts.centre.y + (k - 3) * 110.0))
		for p in at:
			for n in 4:
				if opened >= 45:
					break
				var t0: int = Time.get_ticks_usec()
				var did: bool = ts.open_near(p)
				var us: int = Time.get_ticks_usec() - t0
				if not did:
					break
				opened += 1
				var sh: BuildingShell = ts._hollowed[-1][6]
				steps.append([us, "opened, %d floors in, style %d, %.0f x %.0f" % [sh._inside_n, Facade.style_index(sh.style), sh.half.x * 2, sh.half.y * 2]])
				for more in 40:
					await world.get_tree().process_frame
					var t1: int = Time.get_ticks_usec()
					if not ts.furnish_next():
						break
					steps.append([Time.get_ticks_usec() - t1, "furnished"])
	steps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("[open] %d buildings opened in %d steps" % [opened, steps.size()])
	for kind in ["opened", "drawn", "furnished"]:
		var of: Array = steps.filter(func(x: Array) -> bool: return String(x[1]).begins_with(kind))
		if of.is_empty():
			continue
		print("[open] %s: %d, worst %.1f ms, middle one %.1f ms" % [kind, of.size(), of[0][0] / 1000.0, of[of.size() >> 1][0] / 1000.0])
	for st in steps.slice(0, 8):
		print("[open]   %.1f ms: %s" % [st[0] / 1000.0, st[1]])
	# what they came out as: the same, staged or whole (`--openbench=whole`)
	for tv in TownSet.live:
		for h in (tv as TownSet)._hollowed:
			if h.size() < 7 or not is_instance_valid(h[6]):
				continue
			var sh2: BuildingShell = h[6]
			if not sh2.furnished:
				continue
			var parts := 0
			var kinds := {}
			var sum: int = hash([sh2._inside_n, sh2.upper, sh2.storeys.size(), snappedf(sh2._built_top, 0.01),
				sh2.lift.tops.size() if is_instance_valid(sh2.lift) else 0,
				Obstacles.centre_of(sh2.block_id).snapped(Vector3.ONE * 0.01), snappedf(Obstacles.height_of(sh2.block_id), 0.01)])
			for st2 in sh2.storeys:
				for pt in (st2 as Dictionary)["parts"]:
					parts += 1
					var kd: String = pt[4]
					kinds[kd] = hash([kinds.get(kd, 0), (pt[0] as Vector3).snapped(Vector3.ONE * 0.01), (pt[1] as Vector3).snapped(Vector3.ONE * 0.01)]) % 10000
					sum = hash([sum, pt[4], (pt[0] as Vector3).snapped(Vector3.ONE * 0.01), (pt[1] as Vector3).snapped(Vector3.ONE * 0.01),
						int(pt[2]) == sh2.block_id, Obstacles.gone(int(pt[2]))])
			print("[openb] %.1f %.1f: %d floors, %d parts, sum %d %s" % [sh2.block_at.x, sh2.block_at.z, sh2._inside_n, parts, sum, str(kinds)])
	# one hit while it is still being opened
	for tv in TownSet.live:
		var ts3: TownSet = tv
		var n0: int = ts3._hollowed.size()
		for i in 60:
			if ts3._hollowed.size() > n0:
				break
			ts3.open_near(Vector3(ts3.centre.x + cos(i * 2.4) * (150.0 + i * 12.0), 0.0, ts3.centre.y + sin(i * 2.4) * (150.0 + i * 12.0)))
		if ts3._hollowed.size() == n0:
			continue
		var sh3: BuildingShell = ts3._hollowed[-1][6]
		var was: int = sh3._inside_n
		TownSet.facade_blast(sh3.frame * Vector3(sh3.half.x, 1.5, 0.0), 4.0)
		var up0: float = sh3._left(0)
		var ticks := 0
		while ticks < 60 and not sh3._waiting.is_empty():
			await world.get_tree().physics_frame
			ticks += 1
		var up1: float = sh3._left(0)
		print("[open] hit with %d of %d floors in: %d ticks later %d in, walls %.2f -> %.2f, %s" % [was, sh3._open_to, ticks,
			sh3._inside_n, up0, up1, "ok" if sh3._inside_n >= sh3._open_to and ticks > 0 and up1 < up0 else "FAILED"])
		break
	world.get_tree().quit()

func _run_refall() -> void:
	await _kt_alone()
	var ts: TownSet = world.cqb.dressing
	var tall: Array = []
	for id in Obstacles.ids_in(ts.centre - Vector2(500, 500), ts.centre + Vector2(500, 500)):
		if not Obstacles.gone(id) and Obstacles._squash.has(id) and Obstacles.height_of(id) > 40.0 \
				and minf(Obstacles.half_of(id).x, Obstacles.half_of(id).y) > 6.0:
			tall.append(id)
	var used: Array = []
	var shells: Array = []
	for id in tall:
		var c: Vector3 = Obstacles.centre_of(id)
		if shells.size() >= 5 or used.any(func(q: Vector3) -> bool: return q.distance_to(c) < 170.0):
			continue
		if not ts._opened.has(id):
			ts._hollow(id)
		for h in ts._hollowed:
			if int(h[0]) == id and h.size() > 6:
				used.append(c)
				shells.append([h[6], id, Obstacles.height_of(id)])
	for i in 120:
		await world.get_tree().physics_frame
	for j in shells:
		var sh: BuildingShell = j[0]
		for p in (sh.storeys[0] as Dictionary)["parts"]:
			if String(p[4]) == "column" or String(p[4]) == "wall" and (p[1] as Vector3).x > -sh.half.x * 0.5:
				sh._kill_part(p)
		sh._draw(0)
		sh._settle()
	var falls := {}
	var was := {}
	var moved := 0
	var landed := -1
	for i in 120 * 35:
		await world.get_tree().physics_frame
		for n in world.get_children():
			var nm: String = String(n.name)
			if (nm.contains("FallingTower") or nm.contains("BlockFalling")) and not falls.has(n.get_instance_id()):
				falls[n.get_instance_id()] = true
				print("[refall] %.1f s: %s starts at %s" % [i / 120.0, nm, str((n as Node3D).global_position.round())])
		if i % 30 != 0:
			continue
		var up: int = shells.filter(func(j: Array) -> bool: return is_instance_valid(j[0]) and j[0]._toppling).size()
		if up == 0 and landed < 0:
			landed = i
			print("[refall] %.1f s: all of them down" % (i / 120.0))
		for fr in FallenRubble.live:
			for p in (fr as FallenRubble).pieces:
				var id: int = int(p[3])
				var y: float = (p[0] as Vector3).y
				if was.has(id) and absf(float(was[id]) - y) > 1.0:
					moved += 1
					print("[refall] %.1f s: a slab %s of fall %d goes from %.1f to %.1f (ground %.1f)" % [i / 120.0,
						str((p[1] as Vector3).round()), fr.get_instance_id() % 1000, was[id], y, Sim.height_at(p[0].x, p[0].z)])
				elif not was.has(id):
					was[id] = y
					if landed >= 0 and i > landed + 60:
						print("[refall] %.1f s: a new slab %s at %.1f" % [i / 120.0, str((p[1] as Vector3).round()), y])
				was[id] = y
	# and a charge laid against them still cuts them up and stirs them
	var cut := 0
	for fr in FallenRubble.live.duplicate():
		if (fr as FallenRubble).pieces.is_empty():
			continue
		var n0: int = fr.pieces.size()
		var at: Vector3 = fr.pieces[0][0]
		fr.blast(at, 6.0)
		cut += 1 if fr.pieces.size() != n0 and fr._stirred > 0 else 0
	for i in 120 * 8:
		await world.get_tree().physics_frame
	print("[refall] blasted: %d of %d falls cut up; still in the air %d" % [cut, FallenRubble.live.size(),
		FallenRubble.live.filter(func(f: Variant) -> bool: return not f._air.is_empty()).size()])
	print("[refall] %d towers, %d falls started, %d slab drops" % [shells.size(), falls.size(), moved])
	world.get_tree().quit()

## The same building from the same place, before and after it is opened up.
func _run_load_shots(dir: String) -> void:
	await _kt_alone()
	world.hud.visible = false
	var ts: TownSet = world.cqb.dressing
	var cam := Camera3D.new()
	cam.far = 4000.0
	world.add_child(cam)
	var used: Array = []
	var styles := {}
	var n := 0
	for id in Obstacles.ids_in(ts.centre - Vector2(600, 600), ts.centre + Vector2(600, 600)):
		if n >= (3 if OS.get_cmdline_user_args().has("--office") else 6) or Obstacles.gone(id) or not Obstacles._squash.has(id) or ts._opened.has(id) or Obstacles.height_of(id) < 6.0:
			continue
		var hv: Vector2 = Obstacles.half_of(id)
		var c: Vector3 = Obstacles.centre_of(id)
		if minf(hv.x, hv.y) < 6.0 or used.any(func(q: Vector3) -> bool: return q.distance_to(c) < 60.0):
			continue
		var sty: Color = ts.scenery.block_style(c)
		if (OS.get_cmdline_user_args().has("--office") and Facade.style_index(sty) != Facade.GLASS) \
				or (styles.has(Facade.style_index(sty)) and not OS.get_cmdline_user_args().has("--office")):
			continue
		used.append(c)
		styles[Facade.style_index(sty)] = true
		var h: float = minf(Obstacles.height_of(id), 25.0)
		var view := func(nm: String) -> void:
			cam.look_at_from_position(c + Vector3(hv.x + h * 0.9 + 6.0, h * 0.7 + 3.0, hv.y + h * 0.9 + 6.0), c + Vector3(0, h * 0.4, 0), Vector3.UP)
			for i in 12:
				cam.current = true
				await world.get_tree().process_frame
			RenderingServer.force_draw()
			world.get_viewport().get_texture().get_image().save_png("%s/load_%d_%s.png" % [dir, n, nm])
		await view.call("a_far")
		ts._hollow(id)
		await view.call("b_open")
		for hh in ts._hollowed:
			if int(hh[0]) == id and hh.size() > 6:
				(hh[6] as BuildingShell).ensure_upper()
		await view.call("c_built")
		print("[load] %d: style %d, tint %.2f, %.0f m tall" % [n, Facade.style_index(sty), sty.b, Obstacles.height_of(id)])
		n += 1
	world.get_tree().quit()

func _run_floor_test(dir: String) -> void:
	await _kt_alone()
	var ts: TownSet = world.cqb.dressing
	for id in Obstacles.ids_in(ts.centre - Vector2(170, 170), ts.centre + Vector2(170, 170)):
		if not Obstacles.gone(id) and Obstacles._squash.has(id) and Obstacles.height_of(id) < 60.0:
			ts._hollow(id)
	for i in 240:
		await world.get_tree().physics_frame
	var ways := ["crushed", "blasted", "bombed", "flattened", "shelled", "half crushed"]
	var used: Array = []
	var jobs: Array = []
	for h in ts._hollowed:
		if h.size() < 7 or not is_instance_valid(h[6]) or jobs.size() >= ways.size() * 2:
			continue
		var sh: BuildingShell = h[6]
		var o: Vector3 = sh.frame.origin
		if used.any(func(q: Vector3) -> bool: return q.distance_to(o) < 40.0):
			continue
		used.append(o)
		jobs.append([ways[jobs.size() % ways.size()], sh, int(h[0]), sh.frame, sh.half, sh._plan_base + sh._block_h - o.y])
	for j in jobs:
		var sh: BuildingShell = j[1]
		var fr: Transform3D = j[3]
		var top: float = j[5]
		var way: String = j[0]
		var all := func(_p: Vector3, _pad: float) -> bool: return true
		var some := func(p: Vector3, _pad: float) -> bool: return (fr.affine_inverse() * p).x > -2.0
		if not is_instance_valid(sh):
			continue
		match way:
			"crushed", "half crushed":
				var u: Callable = all if way == "crushed" else some
				var t := 0.0
				while t < 1.0 and is_instance_valid(sh):
					sh.crushed_under(u, 5.0, fr.origin.y + top * (1.0 - t * t))
					t += 0.1 / TowerFall._sink_time(top)
					for i in 12:
						await world.get_tree().physics_frame
				if is_instance_valid(sh):
					sh.crushed_under(u, 5.0)
			"blasted":
				sh.blast(fr * Vector3(0, 1.5, 0), 14.0)
			"bombed":
				Effects.explosion(world, fr * Vector3(0, 1.0, 0), 20.0)
			"flattened":
				ts.flatten(fr.origin, 12.0)
			"shelled":
				var n := 0
				while is_instance_valid(sh) and not Obstacles.gone(j[2]) and n < 40:
					var a: float = float(n) * 2.4
					sh.blast(fr * Vector3(cos(a) * sh.half.x, 1.5, sin(a) * sh.half.y), 3.5)
					n += 1
					for i in 30:
						await world.get_tree().physics_frame
	for i in 120 * 9:
		await world.get_tree().physics_frame
	var bad := 0
	for j in jobs:
		var sv: Variant = j[1]
		var gone: bool = Obstacles.gone(j[2])
		var fr: Transform3D = j[3]
		var left := {}
		var stack: Array = [world]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null or not mi.is_visible_in_tree() or mi.is_queued_for_deletion():
				continue
			var nm: String = String(mi.name).rstrip("0123456789")
			if not (nm in ["Floor", "Furniture", "GroundFloor", "Storey", "Pane"]):
				continue
			var lp: Vector3 = fr.affine_inverse() * mi.to_global(mi.mesh.get_aabb().get_center())
			if absf(lp.x) < (j[4] as Vector2).x and absf(lp.z) < (j[4] as Vector2).y:
				left[nm] = int(left.get(nm, 0)) + 1
		var walls := -1.0
		if is_instance_valid(sv) and not sv.storeys.is_empty():
			walls = sv._left(0)
		var fault: bool = (gone or walls < 0.05) and not left.is_empty()
		bad += 1 if fault else 0
		print("[floor] %s, %.0f m tall: %s, ground floor walls %.2f, drawn there: %s%s" % [j[0], j[5],
			"down" if gone else "standing", walls, str(left), "  <-- LEFT" if fault else ""])
		if dir != "":
			var cam := Camera3D.new()
			world.add_child(cam)
			cam.look_at_from_position(fr.origin + Vector3(16, 20, 22), fr.origin, Vector3.UP)
			cam.current = true
			for i in 8:
				cam.current = true
				await world.get_tree().process_frame
			world.get_viewport().get_texture().get_image().save_png("%s/floor_%d_%s.png" % [dir, jobs.find(j), String(j[0]).replace(" ", "_")])
			cam.queue_free()
	print("[floor] RESULT: %s" % ("PASS" if bad == 0 and not jobs.is_empty() else "FAIL"))
	world.get_tree().quit()

func _run_fuel_kill() -> void:
	await _kt_alone()
	var w: Walker = world.walker
	var at: Vector3 = w.global_position
	_kt_still(w, at)
	var out: Array = []
	for d in [60.0, 32.0, 18.0]:
		var p: Vector3 = at + Vector3(0, 0, d)
		p.y = Sim.height_at(p.x, p.z)
		var t: Tank = world.crew.stand_car("car_tanker", Color.WHITE, "usa", Transform3D(Basis(), p))
		for i in 30:
			await world.get_tree().physics_frame
		w.health = 100.0
		w.armour = 0.0
		t.cargo.light(null, Vector2(0.1, 0.1))
		for i in 20:
			await world.get_tree().physics_frame
		out.append("%.0f m: %.0f left%s" % [d, w.health, ", dead" if w.dead else ""])
		for s in TankerLoad.Spill.all.duplicate():
			if is_instance_valid(s):
				(s as Node).queue_free()
		t.queue_free()
	print("[fuel] tanker %s" % ", ".join(PackedStringArray(out)))
	print("[fuel] RESULT: %s" % ("PASS" if w.dead else "FAIL"))
	world.get_tree().quit()
#endregion

#region --shelltest
## The gunship's guns against a town block, from above as it fires: each
## round bursts on the roof, not in the street under it; a 40 mm holes the
## roof and leaves the building standing; it takes a few 105s, not one, to
## bring a block down. --preset=cqb:foot --cqbtown=1 --shelltest
var _st_test := false

func tick_shell_test() -> void:
	if not _st_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_st_test = false
	_run_shell_test()

func _st_shells(sh: BuildingShell, gun: Dictionary, lp: Vector3) -> Vector3:
	var aim: Vector3 = sh.frame * lp
	var from: Vector3 = aim + Vector3(600.0, 900.0, 300.0)
	var s := GunShell.new()
	s.vel = (aim - from).normalized() * float(gun["muzzle"])
	s.drag = 0.0
	s.damage = float(gun["damage"])
	s.blast = float(gun["blast"])
	s.frag = float(gun["frag"])
	s.life = 10.0
	world.add_child(s)
	s.global_position = aim - s.vel.normalized() * 60.0
	Sim.last_burst = Vector3.INF
	# this round's burst, not the last of anybody's: shells go off all over
	# the map, and one a hundred kilometres away in the next frames was read
	# as this one's
	var mine := Vector3.INF
	while is_instance_valid(s):
		await world.get_tree().physics_frame
		if Sim.last_burst != Vector3.INF and Sim.last_burst.distance_to(aim) < 400.0:
			mine = Sim.last_burst
	if Sim.last_burst != Vector3.INF and Sim.last_burst.distance_to(aim) < 400.0:
		mine = Sim.last_burst
	for k in 10:
		await world.get_tree().physics_frame
	return mine

func _st_roof(sh: BuildingShell) -> Array:
	var n := 0
	var up := 0
	for s in sh.storeys:
		for p in (s as Dictionary)["parts"]:
			if String(p[4]) == "roof":
				n += 1
				if bool(p[3]):
					up += 1
	return [up, n]

func _run_shell_test() -> void:
	var bad: Array = []
	var guns: Dictionary = {}
	for g in (JetSpec.get_spec("ac130")["guns"] as Array):
		guns[String(g["id"])] = g
	var tall: Array = []
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var sh: BuildingShell = h[6]
			if Obstacles.top_of(sh.block_id) - sh.frame.origin.y > 13.0:
				tall.append(sh)
	if tall.size() < 2:
		print("[shell] RESULT: SKIPPED -- not two opened buildings four storeys tall")
		world.get_tree().quit()
		return
	# the 40 mm, ten rounds onto one roof
	var a: BuildingShell = tall[0]
	var roof_y: float = Obstacles.top_of(a.block_id) - a.frame.origin.y
	var first: Vector3 = await _st_shells(a, guns["g40"], Vector3(1.0, roof_y, -1.0))
	var burst_y: float = (a.frame.affine_inverse() * first).y if first != Vector3.INF else -999.0
	print("[shell] 40 mm onto a roof %.1f m up: burst at %.1f m (building frame)" % [roof_y, burst_y])
	if absf(burst_y - roof_y) > 1.5:
		bad.append("a 40 mm round burst %.1f m from the roof it hit" % (burst_y - roof_y))
	for i in 9:
		await _st_shells(a, guns["g40"], Vector3(randf_range(-0.5, 0.5) * a.half.x, roof_y,
			randf_range(-0.5, 0.5) * a.half.y))
	var rf: Array = _st_roof(a)
	print("[shell] ten 40 mm rounds: block %s, roof tiles %d of %d left, storeys %d" % [
		"DOWN" if Obstacles.gone(a.block_id) else "standing", rf[0], rf[1], a.storeys.size()])
	if Obstacles.gone(a.block_id):
		bad.append("ten 40 mm rounds on the roof brought the whole block down")
	if rf[1] > 0 and int(rf[0]) >= int(rf[1]):
		bad.append("ten 40 mm rounds left the roof whole")
	# the 105, until the block is down
	var b: BuildingShell = tall[1]
	var id: int = b.block_id
	var hits := 0
	while not Obstacles.gone(id) and hits < 30 and is_instance_valid(b):
		# at the foot of the wall that faces the gunship
		var top: float = 1.5
		var toward: Vector3 = b.frame.basis.inverse() * Vector3(600.0, 0.0, 300.0)
		var face: Vector3 = Vector3(signf(toward.x) * (b.half.x + 0.3), top, randf_range(-0.7, 0.7) * b.half.y) \
			if absf(toward.x) / b.half.y > absf(toward.z) / b.half.x \
			else Vector3(randf_range(-0.7, 0.7) * b.half.x, top, signf(toward.z) * (b.half.y + 0.3))
		var bp: Vector3 = await _st_shells(b, guns["g105"], face)
		var gone_n := 0
		for st in b.storeys:
			for p in (st as Dictionary)["parts"]:
				if not bool(p[3]):
					gone_n += 1
		print("[shell]   105 #%d aimed at %s, burst at %s m; parts gone %d" % [hits + 1, str(face.round()),
			str((b.frame.affine_inverse() * bp).round()) if bp != Vector3.INF else "nowhere", gone_n])
		hits += 1
		for k in Engine.physics_ticks_per_second:
			await world.get_tree().physics_frame
		while is_instance_valid(b) and b._settling:
			await world.get_tree().physics_frame
		if hits <= 6 or hits % 5 == 0:
			print("[shell] %d 105: block %s, storeys %d" % [hits, "DOWN" if Obstacles.gone(id) else "standing",
				b.storeys.size() if is_instance_valid(b) else 0])
	print("[shell] 105s to bring a %.0f m block down: %s" % [Obstacles.top_of(id) - b.frame.origin.y if is_instance_valid(b) else 0.0,
		str(hits) if Obstacles.gone(id) else "more than %d" % hits])
	if Obstacles.gone(id) and hits <= 1:
		bad.append("one 105 brought the whole block down")
	print("[shell] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --furntest
## --furntest: a round goes through a room's furniture by what there is of it,
## and not through a wall as thick as it stands. Pieces stood up in the open over
## the town and shot at square on. --preset=cqb:foot --cqbtown=1 --furntest
var _furn_test := false

func tick_furn_test() -> void:
	if not _furn_test or not is_instance_valid(world.cqb) or TownSet.live.is_empty():
		return
	_furn_test = false
	_run_furn_test()

func _run_furn_test() -> void:
	for i in 60:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var sh: BuildingShell = null
	for t in TownSet.live:
		for s in (t as TownSet).interiors():
			sh = s
	if sh == null:
		print("[furn] RESULT: FAILED -- no opened building")
		world.get_tree().quit()
		return
	var bad: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var parts: Array = []
	var x := 0.0
	# [the piece, how high up it is shot at, by what, whether it comes out]
	for c: Array in [["bookcase", 1.1, "pistol", true], ["bookcase", 1.1, "carbine", true],
			["wardrobe", 1.2, "carbine", true], ["filing", 0.7, "pistol", false], ["filing", 0.7, "carbine", true],
			["dining", 0.3, "shotgun", true], ["sofa", 0.3, "makarov", false]]:
		var pc: Dictionary = Furnish.piece(c[0], rng)
		pc["full"] = float(Furnish.FULL[c[0]])
		var foot := Vector3(x, 60.0, 0.0)
		x += 6.0
		Furnish._put(sh, parts, pc, foot, Vector3(0, 0, -1))
		await world.get_tree().physics_frame
		var at: Vector3 = sh.frame * (foot + Vector3(0.01, float(c[1]), 0.0))
		var out: Vector3 = sh.frame.basis * Vector3(0, 0, 1)
		var t: Tracer = Effects.bullet(world, at + out * 2.0, -out * 400.0, null, 30.0, 0, 1.0, 1.0, 0.0,
			float(Firearm.PEN[c[2]]), c[2])
		for k in 4:
			await world.get_tree().physics_frame
		var got: bool = is_instance_valid(t) and not t.is_queued_for_deletion() \
			and t.global_position.distance_to(at) > 3.0
		if is_instance_valid(t):
			t.queue_free()
		# and he still cannot walk through it
		var stands: bool = Obstacles.hit(at, 0.0) >= 0
		var ok: bool = got == bool(c[3]) and stands
		print("[furn] a %s round into a %s, %.1f m up: %s, and it %s a man   %s" % [c[2], c[0], c[1],
			"out of the far side" if got else "stops in it", "stops" if stands else "DOES NOT STOP", "ok" if ok else "WRONG"])
		if not ok:
			bad.append("%s into a %s" % [c[2], c[0]])
	print("[furn] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --furnishshot
## Pictures of furnished rooms: inside the ground floor and an upper floor of
## a building with floors to go up to, and one from over it with its storeys
## above taken off. --preset=cqb:foot --cqbtown=1 --furnishshot=DIR (windowed)
var _fu_shot := ""

func tick_furnish_shot() -> void:
	if _fu_shot == "" or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	var dir: String = _fu_shot
	_fu_shot = ""
	_run_furnish_shot(dir)

func _run_furnish_shot(dir: String) -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var shells: Array = []
	for t in TownSet.live:
		shells.append_array((t as TownSet).interiors())
	shells.sort_custom(func(a: BuildingShell, b: BuildingShell) -> bool:
		return a.storeys.size() > b.storeys.size())
	if shells.is_empty():
		print("[furnish] RESULT: FAILED -- no building with floors")
		world.get_tree().quit()
		return
	_fl_shot = dir
	var n := 0
	for sh in shells.slice(0, 3):
		var bs: BuildingShell = sh
		var fr: Transform3D = bs.frame
		var count := 0
		for k in bs.storeys.size():
			for p in (bs.storeys[k] as Dictionary)["parts"]:
				if String(p[4]) == "furn" and bool(p[3]):
					count += 1
		print("[furnish] building %d: %d storeys, %d pieces, ground floor a %s, upper a %s" % [n,
			bs.storeys.size(), count, Furnish.use_of(bs, 0), Furnish.use_of(bs, 1)])
		for k in [0, mini(2, bs.storeys.size() - 1)]:
			var fy: float = bs.floor_y(k)
			var hx: float = bs.half.x - 0.8
			var hz: float = bs.half.y - 0.8
			for c in [[Vector2(-hx, -hz), Vector2(hx, hz)], [Vector2(hx, hz), Vector2(-hx, -hz)]]:
				var e: Vector2 = c[0]
				var l: Vector2 = c[1]
				var eye: Vector3 = fr * Vector3(e.x, fy + 1.7, e.y)
				var look: Vector3 = fr * Vector3(l.x * 0.3, fy + 0.6, l.y * 0.3)
				await _fl_photo("furn_b%d_f%d_%s" % [n, k, "a" if e.x < 0 else "b"], eye, look)
		# from over it, the floors over the first hidden
		for k in range(2, bs.storeys.size()):
			var mv: Variant = (bs.storeys[k] as Dictionary)["mesh"]
			if is_instance_valid(mv):
				(mv as Node3D).visible = false
		if is_instance_valid(world.scenery) and world.scenery.has_method("hide_block"):
			world.scenery.hide_block(bs.block_at)
		var top: Vector3 = fr * Vector3(0, bs.floor_y(1) + 9.0, bs.half.y * 0.6)
		await _fl_photo("furn_b%d_over" % n, top, fr * Vector3(0, bs.floor_y(1), 0))
		n += 1
	print("[furnish] RESULT: ok")
	world.get_tree().quit()
#endregion

#region --nightshot
## The town after dark (with --hour=22.5): a street under its lamps, the town
## from over it with its windows lit, a lit room; then a street lamp and a
## lamp in a room shot out. --preset=cqb:foot --cqbtown=1 --hour=22.5
## --nightshot=DIR (windowed)
var _night_shot := ""

func tick_night_shot() -> void:
	if _night_shot == "" or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	var dir: String = _night_shot
	_night_shot = ""
	_run_night_shot(dir)

func _run_night_shot(dir: String) -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
			(sd as Node3D).global_position += Vector3(0, -500, 0)
	if is_instance_valid(world.weather):
		world.weather.time_rate = 0.0
	for i in 90:
		await world.get_tree().physics_frame
	_fl_shot = dir
	var bad: Array = []
	print("[night] daylight %.2f, StreetLamps.night %.2f, %d batches of street lamps" % [
		world.weather.daylight(), StreetLamps.night, StreetLamps.all.size()])
	# the lantern nearest the man
	var w: Vector3 = world.walker.global_position
	var best: StreetLamps = null
	var bi := -1
	var bd := INF
	for s in StreetLamps.all:
		var sl: StreetLamps = s
		for i in sl._pos.size():
			var p: Vector3 = sl.global_transform * sl._pos[i]
			var d: float = p.distance_to(w)
			if d < bd:
				bd = d
				best = sl
				bi = i
	if best == null:
		print("[night] RESULT: FAILED -- no street lamps")
		world.get_tree().quit()
		return
	var lamp: Vector3 = best.global_transform * best._pos[bi]
	var lit := 0
	for l in best._lights:
		if (l as Light3D).visible:
			lit += 1
	print("[night] nearest lantern %.0f m off, %d lights lit in its batch" % [bd, lit])
	if StreetLamps.night > 0.5 and lit == 0:
		bad.append("no street lamp lit at night")
	var foot: Vector3 = Vector3(lamp.x, Sim.height_at(lamp.x, lamp.z), lamp.z)
	var side: Vector3 = (best.global_transform.basis * (best._xf[bi] as Transform3D).basis.x).normalized()
	var eye: Vector3 = foot + side * 9.0 + Vector3(0, 1.7, 0) + (best.global_transform.basis * (best._xf[bi] as Transform3D).basis.z) * 6.0
	await _fl_photo("night_street", eye, foot + Vector3(0, 1.0, 0))
	var c: Vector3 = Vector3(world.cqb.centre.x, 0, world.cqb.centre.y)
	c.y = Sim.height_at(c.x, c.z)
	await _fl_photo("night_town", c + Vector3(-90, 70, -90), c)
	var shells: Array = world.cqb.dressing.interiors()
	if not shells.is_empty():
		var sh: BuildingShell = shells[0]
		var fy: float = sh.floor_y(1)
		await _fl_photo("night_room", sh.frame * Vector3(-sh.half.x + 1.0, fy + 1.7, -sh.half.y + 1.0),
			sh.frame * Vector3(0, fy + 0.8, 0))
	# shoot the lantern out
	var from: Vector3 = foot + side * 6.0 + Vector3(0, 1.6, 0)
	for k in 6:
		if best._broken.has(bi):
			break
		Firearm.fire(world, null, 0, Firearm.spec("carbine"), from, (lamp - from).normalized(), 0.0)
		for t in 6:
			await world.get_tree().physics_frame
	print("[night] a lantern shot at: %s" % ("out" if best._broken.has(bi) else "still lit"))
	if not best._broken.has(bi):
		bad.append("the lantern could not be shot out")
	for t in 30:
		await world.get_tree().physics_frame
	await _fl_photo("night_street_out", eye, foot + Vector3(0, 1.0, 0))
	# and a lamp in a room
	var fit: Node3D = null
	for k in Furnish.lamp_cells:
		for f in (Furnish.lamp_cells[k] as Array):
			if is_instance_valid(f):
				fit = f
				break
		if fit != null:
			break
	if fit == null:
		bad.append("no lamps in the buildings")
	else:
		var fp: Vector3 = fit.global_position
		Firearm.fire(world, null, 0, Firearm.spec("pistol"), fp + Vector3(1.5, -1.2, 0.5), (fp - (fp + Vector3(1.5, -1.2, 0.5))).normalized(), 0.0)
		for t in 10:
			await world.get_tree().physics_frame
		print("[night] a lamp in a room shot at: %s" % ("out" if fit.has_meta("out") else "still lit"))
		if not fit.has_meta("out"):
			bad.append("a lamp in a room could not be shot out")
	print("[night] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --lidtest
## Parked cars' bonnets and boot lids (`CarLids`): shut flush to begin with,
## sprung by a magazine into the front of a car, knocked open by a blast near
## another, and thrown off one blown up. --preset=cqb:foot --cqbtown=1
## --lidtest (or --lidshot=DIR, windowed, for pictures)
var _lid_test := false

func tick_lid_test() -> void:
	if not _lid_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_lid_test = false
	_run_lid_test()

func _lid_state(cl: CarLids) -> String:
	var out: Array = []
	for l in cl.lids:
		out.append("%s %s %.2f" % [String(l[7]), "shut" if bool(l[4]) else "loose", float(l[2])])
	return ", ".join(out)

func _run_lid_test() -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
			(sd as Node3D).global_position += Vector3(0, -500, 0)
	for i in 30:
		await world.get_tree().physics_frame
	var bad: Array = []
	var cars: Array = []
	for c in CarLids.all:
		if is_instance_valid(c) and (c as CarLids).lids.size() >= 2:
			cars.append(c)
	print("[lids] %d parked cars with a bonnet and a boot lid or tailgate" % cars.size())
	if cars.size() < 3:
		print("[lids] RESULT: FAILED -- not three cars to try")
		world.get_tree().quit()
		return
	var a: CarLids = cars[0]
	var car_a: Node3D = a.get_parent()
	var xf: Transform3D = car_a.global_transform
	var nose: Vector3 = xf * Vector3(0, 0.75, -2.0)
	var eye: Vector3 = xf * Vector3(2.6, 1.9, -5.0)
	if _fl_shot != "":
		await _fl_photo("lids_shut", eye, xf * Vector3(0, 0.6, 0))
	await _chip_fire(Firearm.spec("carbine"), xf * Vector3(0.4, 1.1, -9.0), nose, 30, 0.09)
	print("[lids] a magazine into the front of a car: %s" % _lid_state(a))
	if bool(a.lids[0][4]):
		bad.append("a magazine into a car's front left its bonnet shut")
	if _fl_shot != "":
		await _fl_photo("lids_shot", eye, xf * Vector3(0, 0.6, 0))
	var b: CarLids = cars[1]
	var xb: Transform3D = (b.get_parent() as Node3D).global_transform
	Effects.explosion(world, xb * Vector3(3.5, 0.3, 0.0), 3.0, true, false)
	for k in int(Engine.physics_ticks_per_second * 0.25):
		await world.get_tree().physics_frame
	var swung := 0.0
	for l in b.lids:
		swung = maxf(swung, absf(float(l[2])))
	print("[lids] a blast 3.5 m from a car: %s (most open %.2f rad)" % [_lid_state(b), swung])
	if swung < 0.15:
		bad.append("a blast beside a car left its lids shut")
	if _fl_shot != "":
		await _fl_photo("lids_blast", xb * Vector3(4.0, 2.2, -5.0), xb * Vector3(0, 0.6, 0))
	for k in Engine.physics_ticks_per_second * 3:
		await world.get_tree().physics_frame
	print("[lids] three seconds later: %s; still swinging %s" % [_lid_state(b), b.is_physics_processing()])
	var c: CarLids = cars[2]
	var car_c: MeshInstance3D = c.get_parent()
	var n0: int = c.lids.size()
	CarWreck.make(car_c, "burnt", Vector3(4, 0, 0))
	print("[lids] a car burnt out: %d of %d lids still on it" % [c.lids.size(), n0])
	print("[lids] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --chiptest
## Walls bitten away a piece at a time: a .50 and an LMG fired into the outside
## walls of a ground floor break them up and knock pieces out, and crack them;
## a carbine only marks one; the edge of a small blast holes a wall rather
## than taking all of it. --preset=cqb:foot --cqbtown=1 --chiptest
var _chip_test := false

func tick_chip_test() -> void:
	if not _chip_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_chip_test = false
	_run_chip_test()

## Outside walls of ground floors that a round fired from twelve metres out
## reaches first: [shell, part, from, to], as many as `n`.
func _chip_targets(n: int) -> Array:
	var out: Array = []
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var sh: BuildingShell = h[6]
			for p in (sh.storeys[0] as Dictionary)["parts"]:
				if String(p[4]) != "wall" or not bool(p[3]) or int(p[2]) < 0:
					continue
				var size: Vector3 = p[0]
				var mid: Vector3 = p[1]
				if maxf(size.x, size.z) < 2.0 or size.y < 2.0:
					continue
				var outward: Vector3 = Vector3(signf(mid.x), 0, 0) if size.x < size.z else Vector3(0, 0, signf(mid.z))
				var to: Vector3 = sh.frame * (mid + Vector3(0, -size.y * 0.15, 0))
				var from: Vector3 = sh.frame * (mid + Vector3(0, -size.y * 0.15, 0) + outward * 12.0)
				if Obstacles.segment(from, to + (to - from).normalized() * 0.5) >= 1.0 \
						or Obstacles.seg_id != int(p[2]):
					continue
				out.append([sh, p, from, to])
				break
			if out.size() >= n:
				return out
	return out

func _chip_fire(g: Dictionary, from: Vector3, to: Vector3, rounds: int, every: float) -> void:
	# nobody's: a shooter twelve metres from the muzzle would have the
	# buildings between him and it, and every round would foul on them
	for i in rounds:
		Firearm.fire(world, null, 0, g, from, (to - from).normalized(), 0.004)
		for k in maxi(1, int(every * Engine.physics_ticks_per_second)):
			await world.get_tree().physics_frame
	for k in int(Engine.physics_ticks_per_second * 0.5):
		await world.get_tree().physics_frame

func _chip_state(p: Array) -> Array:
	var f: Dictionary = BuildingShell._frac_of(p)
	if f.is_empty():
		return [0, 0, 0]
	var gone := 0
	var cracked := 0
	for c in f["ch"]:
		if not bool(c[0]):
			gone += 1
		elif float(c[2]) > 0.12:
			cracked += 1
	return [(f["ch"] as Array).size(), gone, cracked]

func _run_chip_test() -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
			(sd as Node3D).global_position += Vector3(0, -500, 0)
	world.walker.sheltered = true
	for i in 30:
		await world.get_tree().physics_frame
	var bad: Array = []
	var tg: Array = _chip_targets(4)
	if tg.size() < 4:
		print("[chip] RESULT: SKIPPED -- %d clear walls found, not four" % tg.size())
		world.get_tree().quit()
		return
	var hmg: Dictionary = GunPost.new().gun_spec()
	await _chip_fire(hmg, tg[0][2], tg[0][3], 40, 0.11)
	var a: Array = _chip_state(tg[0][1])
	var cracks: bool = is_instance_valid((tg[0][0] as BuildingShell).storeys[0]["mesh"]) and \
		((tg[0][0] as BuildingShell).storeys[0]["mesh"] as Node).has_node("Cracks")
	print("[chip] 40 rounds of .50: %d pieces, %d knocked out, %d cracked; cracks drawn %s; standing %.0f%%" % [
		a[0], a[1], a[2], cracks, BuildingShell._frac_up(tg[0][1]) * 100.0])
	if int(a[0]) == 0:
		bad.append(".50 did not break the wall up")
	elif int(a[1]) == 0:
		bad.append(".50 knocked nothing out")
	if int(a[0]) > 0 and int(a[1]) >= int(a[0]):
		bad.append("40 rounds of .50 took the whole bay")
	if not cracks:
		bad.append("no cracks drawn")
	await _chip_fire(Firearm.spec("lmg"), tg[1][2], tg[1][3], 60, 0.072)
	var b: Array = _chip_state(tg[1][1])
	print("[chip] 60 rounds of 5.56 from the LMG: %d pieces, %d knocked out, %d cracked" % [b[0], b[1], b[2]])
	if int(b[1]) == 0:
		bad.append("the LMG knocked nothing out")
	await _chip_fire(Firearm.spec("carbine"), tg[2][2], tg[2][3], 30, 0.09)
	var c: Array = _chip_state(tg[2][1])
	print("[chip] a magazine of 5.56 from the M4: %d pieces, %d out, %d cracked" % [c[0], c[1], c[2]])
	if int(c[2]) + int(c[1]) == 0:
		bad.append("a magazine of 5.56 left no mark on the wall")
	if int(c[0]) > 0 and int(c[1]) > 3:
		bad.append("a magazine of 5.56 knocked %d pieces out" % int(c[1]))
	# a crate in the street, and a bench
	var crate_id := -1
	var ts0: TownSet = world.cqb.dressing
	for bid in ts0._breaks:
		if String((ts0._breaks[bid] as Array)[1]) == "crates":
			crate_id = int(bid)
			break
	if crate_id < 0:
		print("[chip] no crate in the street to shoot")
	else:
		var cc: Vector3 = Obstacles.centre_of(crate_id) + Vector3(0, 0.6, 0)
		var from_c: Vector3 = cc + Vector3(6.0, 0.3, 0.5)
		await _chip_fire(Firearm.spec("carbine"), from_c, cc, 30, 0.09)
		var crate_gone: bool = not ts0._breaks.has(crate_id)
		print("[chip] a magazine of 5.56 into a crate: %s" % ("in pieces" if crate_gone else "still standing"))
		if not crate_gone:
			bad.append("a magazine of 5.56 left a crate standing")
	var sc: Scenery = Scenery.current
	var bench := -1
	if sc != null:
		for code in sc._furn_obs:
			var nm: String = String((sc._furniture[int(code) >> 16] as Array)[2])
			var oid: int = int(sc._furn_obs[code])
			if nm.begins_with("Seats") and not Obstacles.gone(oid) \
					and Vector2(Obstacles.centre_of(oid).x - ts0.centre.x, Obstacles.centre_of(oid).z - ts0.centre.y).length() < 400.0:
				bench = int(code)
				break
	if bench < 0:
		print("[chip] no bench near the town to shoot")
	else:
		var oid2: int = int(sc._furn_obs[bench])
		var bc: Vector3 = Obstacles.centre_of(oid2) + Vector3(0, 0.25, 0)
		var dir2: Vector3 = Vector3(5.0, 0.6, 1.0)
		await _chip_fire(Firearm.spec("carbine"), bc + dir2, bc, 15, 0.09)
		print("[chip] half a magazine into a bench: %s (damage %.0f)" % [
			"broken" if sc._furn_down.has(bench) else "whole", float(sc._furn_dmg.get(bench, 0.0))])
		if not sc._furn_down.has(bench):
			bad.append("half a magazine left a bench whole")
	# a door: a magazine through it, straight on
	var door: Door = null
	for dd in Door.all:
		if is_instance_valid(dd) and (dd as Door).is_shut() \
				and (dd as Door).look.kind in [DoorLook.PANELLED, DoorLook.FLUSH]:
			door = dd
			break
	if door == null:
		print("[chip] no shut door to shoot")
	else:
		var dm: Vector3 = door.global_transform * Vector3(0, 1.1, 0)
		var df: Vector3 = door.global_transform.basis.z.normalized()
		await _chip_fire(Firearm.spec("carbine"), dm + df * 3.0, dm, 30, 0.12)
		var out := 0
		var n := 0
		for l in door._leaves:
			if (l as Array).size() >= 5:
				for brd in (l[4] as Array):
					n += 1
					if not bool(brd[1]):
						out += 1
		print("[chip] a magazine through a door: %d of %d boards out, door %s" % [out, n,
			"gone" if door.state == Door.GONE else "still shut"])
		if out == 0:
			bad.append("a magazine knocked nothing out of a door")
	# the edge of a small blast: at one end of the bay
	var sh: BuildingShell = tg[3][0]
	var p: Array = tg[3][1]
	var size: Vector3 = p[0]
	var mid: Vector3 = p[1]
	var along := Vector3(1, 0, 0) if size.x >= size.z else Vector3(0, 0, 1)
	var end_at: Vector3 = sh.frame * (mid + along * maxf(size.x, size.z) * 0.5)
	sh.blast(end_at, 1.4)
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var d: Array = _chip_state(p)
	print("[chip] a 1.4 m blast at the end of a bay: %d pieces, %d out, %d cracked, part %s" % [d[0], d[1], d[2],
		"standing" if bool(p[3]) else "GONE"])
	if not bool(p[3]):
		bad.append("the edge of a small blast took the whole bay")
	elif int(d[1]) == 0:
		bad.append("the blast holed nothing")
	print("[chip] wreckage pieces lying about: %d" % world.get_tree().get_node_count_in_group("wreckage"))
	print("[chip] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --collapseprof
## What a building coming down costs the frame: a tall block shot round its
## second storey and then its ground floor until it is down, every frame timed
## and the slowest named by `Sim.prof_*`. A man stands inside storey 2 and one
## inside the ground floor: each should die as what is over him lands.
## --preset=cqb:foot --cqbtown=1 --collapseprof
var _cp_test := false
var _cp_on := false
var _cp_last := 0
var _cp_frames: Array = []
var _cp_shots: Array = []
var _cp_dead: Dictionary = {}

func tick_collapse_prof() -> void:
	if _cp_on:
		var now: int = Time.get_ticks_usec()
		var tags: Array = Sim.prof_report().slice(0, 8)
		_cp_frames.append([now - _cp_last, tags])
		_cp_last = now
		Sim.prof_reset()
	if not _cp_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_cp_test = false
	_run_collapse_prof()

func _cp_rocket(at: Vector3) -> void:
	var t0: int = Time.get_ticks_usec()
	_rocket_at(at)
	_cp_shots.append(Time.get_ticks_usec() - t0)

func _cp_man(sh: BuildingShell, lp: Vector3) -> Soldier:
	world.cqb._spawn(1, 20 + _cp_dead.size() + _cp_shots.size())
	for s in [world.cqb.soldiers[-1]]:
		if is_instance_valid(s):
			var m: Soldier = s
			m.set_meta("cp", true)
			m.died.connect(func(_w, _k, _h) -> void: _cp_dead[m.get_instance_id()] = true)
			m.global_position = sh.frame * lp
			m.set_process(false)
			m.set_physics_process(false)
			return m
	return null

func _run_collapse_prof() -> void:
	var bad: Array = []
	var shell: BuildingShell = null
	var w: Vector3 = world.walker.global_position
	var best := INF
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var sh: BuildingShell = h[6]
			var tall: float = Obstacles.top_of(sh.block_id) - sh.frame.origin.y
			var d: float = (h[3] as Vector3).distance_to(w)
			if tall > 13.0 and d < best:
				best = d
				shell = sh
	if shell == null:
		print("[cprof] RESULT: SKIPPED -- no opened building four storeys tall")
		world.get_tree().quit()
		return
	var fr: Transform3D = shell.frame
	print("[cprof] block %d: %.0f m tall, %d storeys over the ground floor once built" % [shell.block_id,
		Obstacles.top_of(shell.block_id) - fr.origin.y, roundi((Obstacles.top_of(shell.block_id) - Obstacles.centre_of(shell.block_id).y) / TownSet.STOREY)])
	Sim.profiling = true
	Sim.prof_reset()
	for k in 30:
		await world.get_tree().process_frame
	_cp_on = true
	_cp_last = Time.get_ticks_usec()
	var y2: float = TownSet.STOREY * 1.5
	var ring: Array = []
	for f in [[Vector3(0, 0, 1), shell.half.x, shell.half.y], [Vector3(0, 0, -1), shell.half.x, shell.half.y],
			[Vector3(1, 0, 0), shell.half.y, shell.half.x], [Vector3(-1, 0, 0), shell.half.y, shell.half.x]]:
		var nrm: Vector3 = f[0]
		var along := Vector3(nrm.z, 0, nrm.x)
		var u: float = -float(f[1]) + 2.0
		while u < float(f[1]) - 1.0:
			ring.append(nrm * (float(f[2]) + 0.3) + along * u + Vector3(0, y2, 0))
			u += 5.0
	# the first rocket builds the storeys; then the men go in
	_cp_rocket(fr * (ring[0] as Vector3))
	for k in 10:
		await world.get_tree().physics_frame
	var low_man: Soldier = _cp_man(shell, Vector3(-1.0, 0.05, -0.5))
	var low_id: int = low_man.get_instance_id() if low_man != null else 0
	var n0: int = shell.storeys.size()
	for p in ring:
		if shell.storeys.size() < n0 or Obstacles.gone(shell.block_id):
			break
		_cp_rocket(fr * (p as Vector3))
		for k in 10:
			await world.get_tree().physics_frame
	for k in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	print("[cprof] a storey down (%d -> %d storeys); the man on the ground floor %s" % [n0,
		shell.storeys.size(), "none placed" if low_id == 0 else ("DEAD" if _cp_dead.has(low_id) else "alive")])
	if low_id == 0:
		bad.append("nobody to stand in it")
	elif not _cp_dead.has(low_id):
		bad.append("the man on the ground floor lived when it came down")
	# and one on what is the ground floor now, for the last of it
	var last_man: Soldier = _cp_man(shell, Vector3(1.0, shell._floor_y(0) + 0.05, 0.5)) \
		if not Obstacles.gone(shell.block_id) else null
	var last_id: int = last_man.get_instance_id() if last_man != null else 0
	var id: int = shell.block_id
	var guard := 0
	while not Obstacles.gone(id) and guard < 90:
		var p2: Vector3 = ring[guard % ring.size()]
		_cp_rocket(fr * Vector3(p2.x, 1.4, p2.z))
		guard += 1
		for k in 10:
			await world.get_tree().physics_frame
		var wait := 0
		while is_instance_valid(shell) and shell._settling and wait < 1200:
			await world.get_tree().physics_frame
			wait += 1
	for k in Engine.physics_ticks_per_second * 4:
		await world.get_tree().physics_frame
	_cp_on = false
	print("[cprof] block %s after %d rockets at the ground floor; the man in it %s; %d pieces about" % [
		"DOWN" if Obstacles.gone(id) else "standing", guard,
		"none placed" if last_id == 0 else ("DEAD" if _cp_dead.has(last_id) else "alive"),
		world.get_tree().get_node_count_in_group("wreckage")])
	if last_id != 0 and not _cp_dead.has(last_id):
		bad.append("the man on the last ground floor lived")
	var times: Array = []
	for f in _cp_frames:
		times.append(int(f[0]))
	times.sort()
	var shots: Array = _cp_shots.duplicate()
	shots.sort()
	print("[cprof] %d frames, median %.1f ms, 99th %.1f ms, worst %.1f ms; %d rockets, median %.1f ms, worst %.1f ms each" % [
		times.size(), times[times.size() >> 1] / 1000.0, times[int(times.size() * 0.99)] / 1000.0,
		times[-1] / 1000.0, shots.size(), shots[shots.size() >> 1] / 1000.0, shots[-1] / 1000.0])
	var idx: Array = range(_cp_frames.size())
	idx.sort_custom(func(a, b): return int(_cp_frames[a][0]) > int(_cp_frames[b][0]))
	for k in idx.slice(0, 10):
		var parts := PackedStringArray()
		for r in _cp_frames[k][1]:
			parts.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
		print("[cprof]   %.1f ms: %s" % [int(_cp_frames[k][0]) / 1000.0, ", ".join(parts)])
	print("[cprof] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

func _shell_top(sh: BuildingShell) -> float:
	var top := -INF
	for s in sh.storeys:
		for p in (s as Dictionary)["parts"]:
			if bool(p[3]):
				top = maxf(top, (sh.frame * (p[1] as Vector3)).y + (p[0] as Vector3).y * 0.5)
	return top
#endregion

#region --holetest
## Rounds into a wall and into the ground: a hole where each one landed, lying
## on the surface, and nothing drawn that swells and glows like a burst.
## --preset=cqb:foot --holetest (or --holeshot=DIR, windowed)
var _hole_test := false

func tick_hole_test() -> void:
	if not _hole_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_hole_test = false
	_run_hole_test()

func _run_hole_test() -> void:
	var bad: Array = []
	var w: Walker = world.walker
	var at: Vector3 = w.global_position
	# the nearest wall a man could stand and shoot at
	var wall := -1
	var best := INF
	for id in Obstacles.ids_in(Vector2(at.x - 80, at.z - 80), Vector2(at.x + 80, at.z + 80)):
		if Obstacles.gone(id) or Obstacles.top_of(id) - Obstacles.centre_of(id).y < 3.0:
			continue
		var h: Vector2 = Obstacles.half_of(id)
		if minf(h.x, h.y) < 4.0:
			continue
		var c: Vector3 = Obstacles.centre_of(id)
		var d: float = Vector2(c.x - at.x, c.z - at.z).length()
		if d < best:
			best = d
			wall = id
	if wall < 0:
		print("[holes] RESULT: SKIPPED -- no wall near")
		world.get_tree().quit()
		return
	var c2: Vector3 = Obstacles.centre_of(wall)
	var eye0 := Vector3(at.x, at.y + 1.6, at.z)
	var tgt0 := Vector3(c2.x, at.y + 1.6, c2.z)
	var t0: float = Obstacles.segment(eye0, tgt0)
	var face: Vector3 = eye0.lerp(tgt0, t0)
	var n: Vector3 = Obstacles.normal_at(Obstacles.seg_id, face)
	var g: float = Sim.height_at(face.x, face.z)
	var aim_at := Vector3(face.x, g + 1.6, face.z)
	var from: Vector3 = aim_at + n * 12.0
	var booms_before: int = _count_booms(aim_at)
	var g_kit: Dictionary = Firearm.spec("carbine")
	for i in 10:
		var tgt: Vector3 = aim_at + Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.4), 0)
		Firearm.fire(world, null, 1 - w.side, g_kit, from, (tgt - from).normalized(), 0.0)
		await world.get_tree().physics_frame
	# and into the ground in front of it
	for i in 5:
		var tgt2: Vector3 = from - n * 4.0 + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		tgt2.y = Sim.height_at(tgt2.x, tgt2.z)
		Firearm.fire(world, null, 1 - w.side, g_kit, from + Vector3(0, 1.5, 0),
			(tgt2 - from - Vector3(0, 1.5, 0)).normalized(), 0.0)
		await world.get_tree().physics_frame
	var booms_mid: int = _count_booms(aim_at)
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var holes: Array = world.get_tree().get_nodes_in_group("bullet_hole")
	var on_wall := 0
	var on_ground := 0
	for hn in holes:
		var d: Decal = hn
		var p: Vector3 = d.global_position
		if absf(p.y - Sim.height_at(p.x, p.z)) < 0.1:
			on_ground += 1
		elif absf((p - face).dot(n)) < 0.1:
			on_wall += 1
	print("[holes] %d holes: %d on the wall, %d on the ground; bursts drawn while firing %d" % [
		holes.size(), on_wall, on_ground, booms_mid - booms_before])
	if on_wall < 8:
		bad.append("only %d holes on the wall from 10 rounds" % on_wall)
	if on_ground < 4:
		bad.append("only %d holes in the ground from 5 rounds" % on_ground)
	if booms_mid - booms_before > 0:
		bad.append("rounds landing drew %d bursts" % (booms_mid - booms_before))
	await _rig_photo(aim_at + n * 3.0 + Vector3(0, 0.4, 0), aim_at, "holes_wall")
	await _rig_photo(from - n * 2.0 + Vector3(0, 1.6, 0), from - n * 4.0, "holes_ground")
	print("[holes] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

## Bursts drawn within a few metres of `near` (the AI squads fight on through
## the test, and their grenades are not the rounds being looked at).
func _count_booms(near: Vector3) -> int:
	var k := 0
	for c in world.get_children():
		if c is Effects.Boom and (c as Node3D).global_position.distance_to(near) < 5.0:
			k += 1
	return k
#endregion

#region --mortartest
## The mortar worked as it is meant to be: set up on the ground, laid on a
## block a few hundred metres off, and rounds put onto it until it comes down.
## --preset=cqb:foot --mortartest
var _mortar_test := false

func tick_mortar_test() -> void:
	if not _mortar_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_mortar_test = false
	_run_mortar_test()

func _run_mortar_test() -> void:
	var w: Walker = world.walker
	var bad: Array = []
	# a block a fair way from him, big enough to want several rounds
	var at: Vector3 = w.global_position
	var block := -1
	for id in Obstacles.ids_in(Vector2(at.x - 400, at.z - 400), Vector2(at.x + 400, at.z + 400)):
		if Obstacles.gone(id) or not Obstacles._squash.has(id):
			continue
		var h: Vector2 = Obstacles.half_of(id)
		var c: Vector3 = Obstacles.centre_of(id)
		var flat: float = Vector2(c.x - at.x, c.z - at.z).length()
		if minf(h.x, h.y) >= 6.0 and flat > 120.0 and flat < 380.0:
			block = id
			break
	if block < 0:
		print("[mortar] RESULT: FAILED -- no block in range to shell")
		world.get_tree().quit()
		return
	var tube := MortarTube.new()
	tube.spec = Firearm.spec("mortar")
	world.add_child(tube)
	tube.global_position = at
	while not tube.work(0.1):
		pass
	var bc: Vector3 = Obstacles.centre_of(block)
	var why: String = tube.cannot_reach(bc)
	if why != "":
		bad.append("could not lay on a block in range: " + why)
	tube.lay_on(bc)
	print("[mortar] block %d, %.0f m off, takes %.1f hits" % [block,
		Vector2(bc.x - at.x, bc.z - at.z).length(), Obstacles.toughness(block)])
	# too close is refused
	if tube.cannot_reach(at + Vector3(20, 0, 0)) == "":
		bad.append("a mission twenty metres off was accepted")
	var fired := 0
	for i in 12:
		var mr: MortarRound = tube.fire(w, world.cqb)
		# dead on, so the count says what the wear does, not the spread
		mr.to = MortarRound.lands_at(bc.x, bc.z)
		mr.flight = 1.0
		world.add_child(mr)
		fired += 1
		for k in Engine.physics_ticks_per_second * 2:
			await world.get_tree().physics_frame
		if Obstacles.gone(block):
			break
		print("[mortar] round %d: block worn %.0f%%" % [fired, Obstacles.wear_of(block) * 100.0])
	var down: bool = Obstacles.gone(block)
	print("[mortar] %d rounds: block %s, heap %d" % [fired, "DOWN" if down else "standing",
		Obstacles.rubble_of(block)])
	if not down:
		bad.append("twelve rounds on it and the block still stands")
	elif fired < 2:
		bad.append("one 60 mm round flattened a whole block")
	tube.queue_free()
	print("[mortar] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --stalltest=
## Call a strike onto a spot down the street and time every frame after it:
## the worst frames, and what the profiler saw in them. Windowed, because a
## stall from lights or shaders is the renderer's. --preset=cqb:foot
## --stalltest=wp|tacnuke|stratnuke|carpet|strike
var _stall_id := ""
var _stall_t := -1.0
var _stall_last := 0
var _stall_frames: Array = []        # [usec, time since the call]
var _stall_tags: Array = []

func tick_stall_test() -> void:
	if _stall_id == "" or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	var now: int = Time.get_ticks_usec()
	if _stall_t < 0.0:
		_stall_t = 0.0
		var w: Walker = world.walker
		var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
		var far: float = 450.0 if _stall_id.ends_with("nuke") else 120.0
		var spot: Vector3 = w.global_position + fwd * far
		var ks = world.cqb.streaks
		ks.bank[_stall_id] = 1
		if _stall_id == "wp":
			# a full-length strip, as the streak lays it at its longest
			ks.wp_from = spot - fwd.cross(Vector3.UP) * 50.0
			ks.picked("wp", spot + fwd.cross(Vector3.UP) * 50.0)
		else:
			ks.picked(_stall_id, spot)
		Sim.profiling = true
		Sim.prof_reset()
		_stall_last = now
		print("[stall] %s called %d m out" % [_stall_id, int(far)])
		return
	var dt: int = now - _stall_last
	_stall_last = now
	_stall_t += float(dt) / 1e6
	_stall_frames.append([dt, _stall_t])
	_stall_tags.append(Sim.prof_report().slice(0, 3))
	Sim.prof_reset()
	var span: float = 45.0 if _stall_id.ends_with("nuke") else 30.0
	if _stall_t < span:
		return
	var idx: Array = range(_stall_frames.size())
	idx.sort_custom(func(a, b): return int(_stall_frames[a][0]) > int(_stall_frames[b][0]))
	var times: Array = []
	for f in _stall_frames:
		times.append(int(f[0]))
	times.sort()
	print("[stall] %d frames, median %.1f ms, 99th %.1f ms" % [times.size(),
		times[times.size() >> 1] / 1000.0, times[int(times.size() * 0.99)] / 1000.0])
	for k in idx.slice(0, 6):
		var parts := PackedStringArray()
		for r in _stall_tags[k]:
			parts.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
		print("[stall]   %.0f ms at %.1f s: %s" % [int(_stall_frames[k][0]) / 1000.0,
			float(_stall_frames[k][1]), ", ".join(parts)])
	_stall_id = ""
	world.get_tree().quit()
#endregion


#region --gunshots=
## Photographs of the gunner's screen the moment the AC-130 is called and on:
## --preset=cqb:foot --gunshots=DIR (windowed).
var _gunshot_dir := ""
## counts up to the call from six seconds out, so the fight is settled first
var _gunshot_t := -7.0
var _gunshot_i := 0
var _gunshot_us := 0
const GUNSHOT_AT := [0.0, 0.05, 0.15, 0.3, 0.6, 1.0, 2.0, 4.0, 8.0]

func tick_gun_shots() -> void:
	if _gunshot_dir == "" or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	if _gunshot_t < -1.0:
		_gunshot_t += world.get_process_delta_time()
		return
	if _gunshot_t < 0.0:
		_gunshot_t = 0.0
		DirAccess.make_dir_recursive_absolute(_gunshot_dir)
		world.cqb.streaks.bank["gunship"] = 1
		# at the end of the frame, after every _process -- the worst of the
		# orders a key press can land in
		world.cqb.streaks.call_in.call_deferred("gunship")
		Sim.profiling = true
		Sim.prof_reset()
		_gunshot_us = Time.get_ticks_usec()
		# what each of the first frames actually drew from
		var nframes := [0]
		var cb := func() -> void:
			nframes[0] += 1
			if nframes[0] > 6:
				return
			var pc: Camera3D = world.pod._cam
			var p: Vector3 = pc.global_position
			print("[gunshots] drawn frame %d: pod cam %s, %.0f m over the ground, its up %.2f, looking %s; ship drawn at %s" % [
				nframes[0], str(p.round()), p.y - Sim.height_at(p.x, p.z), pc.global_basis.y.y,
				str((-pc.global_basis.z).snapped(Vector3.ONE * 0.01)),
				str(world.called_gunship.get_global_transform_interpolated().origin.round()) if is_instance_valid(world.called_gunship) else "-"])
		RenderingServer.frame_post_draw.connect(cb)
		print("[gunshots] called (deferred)")
		return
	_gunshot_t += world.get_process_delta_time()
	var now: int = Time.get_ticks_usec()
	var parts := PackedStringArray()
	for r in Sim.prof_report().slice(0, 3):
		parts.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
	Sim.prof_reset()
	if now - _gunshot_us > 30000:
		print("[gunshots]   %.0f ms frame at %.2f s: %s" % [(now - _gunshot_us) / 1000.0, _gunshot_t, ", ".join(parts)])
	_gunshot_us = now
	if _gunshot_i >= GUNSHOT_AT.size():
		_gunshot_dir = ""
		world.get_tree().quit()
		return
	if _gunshot_t < float(GUNSHOT_AT[_gunshot_i]):
		return
	var img: Image = world.get_viewport().get_texture().get_image()
	var path := "%s/gun_%02d_%.2fs.png" % [_gunshot_dir, _gunshot_i, _gunshot_t]
	img.save_png(path)
	var pod: SensorPod = world.pod
	print("[gunshots] %.2f s: pod active=%s full=%s mode=%d zoom=%d cam at %s looking at %s, ship at %s" % [
		_gunshot_t, str(pod.active), str(pod.fullscreen), pod.mode, pod.zoom_step,
		str(pod._cam.global_position.round()), str(pod.aim_point().round()),
		str(world.called_gunship.global_position.round()) if is_instance_valid(world.called_gunship) else "none"])
	_gunshot_i += 1
#endregion


#region --ladderfall
## Shell the buildings that have scaffolding and ladders on them, and see what
## is left standing against nothing: --preset=cqb:foot --ladderfall
var _ladder_fall := false

func tick_ladder_fall() -> void:
	if not _ladder_fall or not is_instance_valid(world.cqb):
		return
	_ladder_fall = false
	_run_ladder_fall()

func _run_ladder_fall() -> void:
	var ts: TownSet = world.cqb.dressing
	if not is_instance_valid(ts):
		print("[ladderfall] RESULT: FAILED -- no town set")
		world.get_tree().quit()
		return
	var sc_before: int = ts.scaffolds.size()
	var ld_before: int = ts.ladders.size()
	# every building with something on it, from the scaffolds and the ladders
	var targets: Array = []
	for sc in ts.scaffolds:
		targets.append(Obstacles.centre_of(int(sc[5])))
	for l in ts.ladders:
		if not Obstacles.gone(int(l[2])) and Obstacles.top_of(int(l[2])) - (l[0] as Vector3).y > 6.0:
			targets.append(Obstacles.centre_of(int(l[2])))
	var climbable_before := 0
	for l2 in ts.ladders:
		if not TownSet.ladder_at((l2[0] as Vector3) + (l2[1] as Vector3) * 0.5 + Vector3(0, 0.5, 0)).is_empty():
			climbable_before += 1
	for c in targets:
		world.scenery.damage_area(c, 14.0)
	for i in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	var standing_meshes := 0
	for l3 in ts.ladders:
		if l3.size() > 4 and is_instance_valid(l3[4]) and not (l3[4] as Node).has_meta("flat"):
			standing_meshes += 1
	var climbable_after := 0
	for l4 in ts.ladders:
		if not TownSet.ladder_at((l4[0] as Vector3) + (l4[1] as Vector3) * 0.5 + Vector3(0, 0.5, 0)).is_empty():
			climbable_after += 1
	print("[ladderfall] %d buildings shelled: scaffolds %d -> %d, ladders %d -> %d (climbable %d -> %d, %d upright meshes left)" % [
		targets.size(), sc_before, ts.scaffolds.size(), ld_before, ts.ladders.size(),
		climbable_before, climbable_after, standing_meshes])
	var bad := ts.scaffolds.size() > 0 and sc_before > 0
	for l5 in ts.ladders:
		if Obstacles.gone(int(l5[2])):
			bad = true
	print("[ladderfall] RESULT: %s" % ("FAILED -- dressing left against nothing" if bad else "ok"))
	world.get_tree().quit()
#endregion


#region --balltest
## The flight model itself: what the air takes, what the turn does, and
## whether the solver puts a round on its mark.
var _ball_test := false

func tick_ball() -> void:
	if _ball_test and world.running:
		_ball_test = false
		_run_ball_test()

## The flight model on its own, away from any weapon: speed kept against
## range, the solver against marks out to six hundred metres, the turn of the
## planet over an artillery shot, gravity with height, and the plain-gravity
## stretch at the muzzle.
func _run_ball_test() -> void:
	var bad: Array = []
	var o: Vector3 = Vector3(0.0, Sim.height_at(0.0, 0.0) + 2.0, 0.0)
	# speed kept: a carbine round and a sniper's, flown flat at 120 Hz
	for pair in [["carbine", 880.0, 0.0011], ["sniper", 870.0, 0.0005]]:
		var p: Vector3 = o
		var v := Vector3(0, 0, -float(pair[1]))
		var flown := 0.0
		var at300 := 0.0
		var at600 := 0.0
		while flown < 600.0:
			v = Ballistics.step(p, v, float(pair[2]), 1.0 / 120.0, flown)
			p += v / 120.0
			flown += v.length() / 120.0
			if at300 == 0.0 and flown >= 300.0:
				at300 = v.length()
		at600 = v.length()
		print("[ball] %-8s %.0f m/s at the muzzle, %.0f at 300 m (%.0f%%), %.0f at 600 m" % [
			pair[0], float(pair[1]), at300, at300 / float(pair[1]) * 100.0, at600])
	# the solver: lay on marks and fly the answer at 120 Hz, as a round flies
	for case in [[100.0, 880.0, 0.0011], [300.0, 880.0, 0.0011], [600.0, 870.0, 0.0005],
			[150.0, 76.0, 0.0006], [300.0, 76.0, 0.0006]]:
		var rng: float = case[0]
		var spd: float = case[1]
		var kk: float = case[2]
		var mark := Vector3(rng * 0.6, o.y - 3.0, -rng * 0.8)
		var guess: Vector3 = Firearm.lob(o, mark, spd, 9.81)
		var sol: Dictionary = Ballistics.solve(o, mark, spd, kk, guess)
		if sol.is_empty():
			bad.append("no solution at %.0f m for %.0f m/s" % [rng, spd])
			continue
		var p2: Vector3 = o
		var v2: Vector3 = (sol["dir"] as Vector3) * spd
		var flown2 := 0.0
		var best := INF
		for t in 120 * 30:
			v2 = Ballistics.step(p2, v2, kk, 1.0 / 120.0, flown2)
			var p3: Vector3 = p2 + v2 / 120.0
			flown2 += v2.length() / 120.0
			best = minf(best, Geometry3D.get_closest_point_to_segment(mark, p2, p3).distance_to(mark))
			p2 = p3
			if p2.y < mark.y - 50.0:
				break
		var vac: float = asin(clampf(guess.y, -1.0, 1.0))
		var real: float = asin(clampf((sol["dir"] as Vector3).y, -1.0, 1.0))
		print("[ball] %4.0f m at %3.0f m/s: laid %.3f deg (vacuum %.3f), passes %.2f m from the mark" % [
			rng, spd, rad_to_deg(real), rad_to_deg(vac), best])
		# a 40 mm round bursts over three metres; a rifle round has to be on it
		if best > (0.6 if spd < 200.0 else 0.2):
			bad.append("the solution at %.0f m for %.0f m/s misses by %.2f m" % [rng, spd, best])
	# the planet's turn over a long artillery arc
	var mk2 := Vector3(0.0, o.y, -18000.0)
	var v0 := Vector3(0.0, sin(deg_to_rad(40.0)), -cos(deg_to_rad(40.0))) * 560.0
	var spun: Array = Ballistics.fly(o, v0, 0.00001, mk2, 200.0)
	print("[ball] the planet's turn: %s rad/s, %.1f%% of it about the local vertical" % [
		str(Ballistics.spin().length()), Ballistics.spin().normalized().y * 100.0])
	if not spun.is_empty():
		var at: Vector3 = spun[0]
		print("[ball] a 40 degree shell at 560 m/s, crossing 18 km down range after %.1f s, is %.0f m to one side and %.0f m off the height" % [
			float(spun[1]), at.x - o.x, at.y - o.y])
	# gravity with height
	var g0: float = Ballistics.accel(Vector3(0, 0, 0), Vector3.ZERO, 0.0, Vector3.ZERO).length()
	var g10k: float = Ballistics.accel(Vector3(0, 10000, 0), Vector3.ZERO, 0.0, Vector3.ZERO).length()
	print("[ball] gravity at the surface %.3f, ten kilometres up %.3f" % [g0, g10k])
	if absf(g0 - 9.81) > 0.01 or g10k >= g0:
		bad.append("gravity is not 9.81 at the surface and less above it")
	# the muzzle stretch is plain gravity
	var vn: Vector3 = Ballistics.step(o, Vector3(0, 0, -880), 0.0011, 1.0 / 120.0, 10.0)
	if absf(vn.z + 880.0) > 1e-3 or absf(vn.y + 9.81 / 120.0) > 1e-4:
		bad.append("the first thirty metres are not plain gravity")
	for b in bad:
		print("[ball] %s" % b)
	print("[ball] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --boundstest
## The edges of a street fight, and the country hidden beyond them.
var _bounds_test := false

func tick_bounds() -> void:
	if _bounds_test and world.running and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_bounds_test = false
		_run_bounds_test()

# ---------------------------------------------------------------- shell
## What a street fight hides of the country, what it does to a man who walks
## out of it, and that the country comes back for the next mission.
func _run_bounds_test() -> void:
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
	for i in 30:
		await world.get_tree().physics_frame
	var bad: Array = []
	var hidden: int = world.street_fight._hidden_far.size()
	var insts := 0
	for gi in world.street_fight._hidden_far:
		if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
			insts += (gi as MultiMeshInstance3D).multimesh.instance_count
	var shown := 0
	for n in world.scenery.find_children("*", "GeometryInstance3D", true, false):
		if (n as GeometryInstance3D).visible:
			shown += 1
	print("[bounds] street fight: %d scenery batches hidden (%d instances), %d still drawn" % [
		hidden, insts, shown])
	if hidden == 0:
		bad.append("nothing beyond the fight was hidden")
	# out, and back in before the time is up
	var home: Vector3 = world.walker.global_position
	var out := Vector3(world._bounds_c.x + StreetFight.BOUNDS_CQB + 60.0, 0.0, world._bounds_c.z)
	out.y = Sim.height_at(out.x, out.z)
	world.walker.global_position = out
	for i in 120 * 3:
		await world.get_tree().physics_frame
	var warned: float = world.hud.oob_left
	world.walker.global_position = home
	for i in 30:
		await world.get_tree().physics_frame
	var cleared: bool = world.hud.oob_left < 0.0
	print("[bounds] three seconds out: %.1f s left on the warning; back in, warning gone %s" % [
		warned, str(cleared)])
	if warned < 0.0 or warned > 8.0 or not cleared:
		bad.append("the warning did not count down and clear")
	# out, and staying out
	world.walker.global_position = out
	var dead := false
	for i in 120 * 12:
		await world.get_tree().physics_frame
		if not is_instance_valid(world.walker) or world.walker.dead:
			dead = true
			break
		world.walker.global_position = out
	print("[bounds] staying out: %s" % ("killed" if dead else "still standing after twelve seconds"))
	if not dead:
		bad.append("staying out of bounds did not end him")
	# the next mission has its country back: everything the fight hid
	var was_hidden: Array = world.street_fight._hidden_far.duplicate()
	world._start("f16", "free")
	await world.get_tree().physics_frame
	var back := 0
	for n in was_hidden:
		if is_instance_valid(n) and not (n as GeometryInstance3D).visible:
			back += 1
	print("[bounds] next mission: %d scenery batches still hidden" % back)
	if back > 0 or world._bounds_c != Vector3.INF:
		bad.append("the country did not come back")
	for b in bad:
		print("[bounds] %s" % b)
	print("[bounds] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --steertest --cqbtest
var _cqb_sup := 0
var _cqb_los_said := false
var _steer_test := false
var _steer_t0 := -1.0
var _steer_h0 := 0.0
var _cqb_moved_said := false
var _cqb_dummy: Tank = null
var _cqb_dummy_hp := 0.0
var _cqb_t := 0.0
var _cqb_said := 0

func tick_cqb(delta: float) -> void:
	if world.street_fight._cqb_test and is_instance_valid(world.cqb):
		_tick_cqb_test(delta)

## Does the street fight actually happen? Run with --preset=cqb --cqbtest.
##
## Nothing here drives the player: it stands him where he spawned and watches
## the two squads. What it wants to know is whether the set was built, whether
## the men can find their way through it, whether they find each other, and
## whether the rig is holding the weapon and standing on the ground while they
## do. Each of those has a way of failing silently -- a squad that cannot route
## stands at its start line for ever and the match simply never begins.
func _tick_cqb_test(delta: float) -> void:
	_cqb_t += delta
	if _steer_test and is_instance_valid(world.tank):
		# Which way does "right" turn it? Hold the key and watch the nose.
		if _steer_t0 < 0.0 and _cqb_t > 4.0:
			_steer_t0 = _cqb_t
			var f0: Vector3 = -world.tank.global_transform.basis.z
			_steer_h0 = atan2(f0.x, -f0.z)
			Input.action_press(&"roll_right")
			Input.action_press(&"pitch_down")
		elif _steer_t0 >= 0.0 and _cqb_t > _steer_t0 + 1.5:
			var f1: Vector3 = -world.tank.global_transform.basis.z
			var turned: float = rad_to_deg(wrapf(atan2(f1.x, -f1.z) - _steer_h0, -PI, PI))
			Input.action_release(&"roll_right")
			Input.action_release(&"pitch_down")
			print("[steer] %s, forward and RIGHT held for 4 s: nose went %+.0f degrees (%s), %.1f m/s" % [
				world.tank.display_name(), turned, "to the right" if turned > 0.0 else "TO THE LEFT",
				world.tank.linear_velocity.length()])
			world.get_tree().quit()
		return
	if not is_instance_valid(world.walker):
		# in a vehicle or an aeroplane: nothing of his to measure, so just
		# watch the fight
		if _cqb_t > 38.0 and not _cqb_moved_said:
			_cqb_moved_said = true
			for n in world.get_tree().get_nodes_in_group("hittable"):
				if n is Tank and (n as Tank).ai and n.has_meta("cqb_from"):
					var tk := n as Tank
					print("[cqb] %s: %.0f m from where it started, %.1f m/s, alive=%s, in a building=%s" % [
						tk.name, tk.global_position.distance_to(tk.get_meta("cqb_from")),
						tk.linear_velocity.length(), str(tk.alive),
						str(Obstacles.hit(tk.global_position, 1.0) >= 0)])
		if not _cqb_los_said and _cqb_t > 0.3:
			_cqb_los_said = true
			for n in world.get_tree().get_nodes_in_group("hittable"):
				if n is Tank:
					n.set_meta("cqb_from", (n as Tank).global_position)
			var sees := 0
			var pairs := 0
			for a in world.get_tree().get_nodes_in_group("hittable"):
				for b in world.get_tree().get_nodes_in_group("hittable"):
					if a is Tank and b is Tank and (a as Tank).team == 0 and (b as Tank).team == 1:
						pairs += 1
						if Obstacles.segment((a as Tank).global_position + Vector3(0, 2.2, 0),
								(b as Tank).global_position + Vector3(0, 2.2, 0)) >= 1.0:
							sees += 1
			print("[cqb] vehicles at the start: %d of %d opposing pairs can see each other" % [sees, pairs])
		if _cqb_t > float(_cqb_said + 1) * 20.0:
			_cqb_said += 1
			var sv: Dictionary = world.mode.hud_state()
			var tanks := 0
			var planes := 0
			for n in world.get_tree().get_nodes_in_group("hittable"):
				if n is Tank and (n as Tank).alive:
					tanks += 1
				elif n is Aircraft and (n as Aircraft).alive and n != world.player:
					planes += 1
			print("[cqb] t=%3.0f  kills us %d them %d   %d men, %d vehicles and %d aircraft up; in a %s" % [
				_cqb_t, int((sv["kills"] as Dictionary).get(0, 0)), int((sv["kills"] as Dictionary).get(1, 0)),
				world.cqb.soldiers.size(), tanks, planes,
				world.tank.display_name() if is_instance_valid(world.tank) else (String(world.player.spec["name"])
				if is_instance_valid(world.player) else "nothing: shot down")])
		if _cqb_t > 62.0:
			world.get_tree().quit()
		return
	if _cqb_said == 0 and _cqb_t > 0.5:
		_cqb_said = 1
		print("[cqb] %s, %s: %d cranes (top at %s), %d scaffolds" % [String(world.cqb.stats.get("faction", "?")),
			String(world.cqb.stats.get("biome", "?")), int(world.cqb.stats.get("cranes", 0)),
			str(world.cqb.crane_at.round()), int(world.cqb.stats.get("scaffolds", 0))])
		print("[cqb] arena at %s: %d props, %d ruins, %d of %d grid points walkable, %d obstacle boxes of our own" % [
			str(world.cqb.centre), int(world.cqb.stats["props"]), int(world.cqb.stats["ruins"]),
			int(world.cqb.stats["free_cells"]), world.cqb._n * world.cqb._n, world.cqb.dressing._boxes.size()])
		var a: Vector3 = world.cqb.spawn_point(0)
		var b: Vector3 = world.cqb.spawn_point(1)
		# The buildings that were opened up: can a man on the start line walk
		# into each of them?
		var ts_in: TownSet = world.cqb.dressing
		var walk_in := 0
		var a_piece: int = world.cqb._comp[world.cqb._cell(a).y * world.cqb._n + world.cqb._cell(a).x]
		for hb in ts_in._hollowed:
			var mid_c: Vector2i = world.cqb._cell(hb[3] + Vector3(1.6, 0, 1.6))
			if not world.cqb._nav.is_point_solid(mid_c) \
					and world.cqb._comp[mid_c.y * world.cqb._n + mid_c.x] == a_piece:
				walk_in += 1
		print("[cqb] buildings: %d of %d with a ground floor to go into (%d on too much of a slope), %d doors cut, %d of them reachable on foot from the start line" % [
			int(ts_in.stats.get("interiors", 0)), int(ts_in.stats.get("blocks", 0)),
			int(ts_in.stats.get("too_steep", 0)), int(ts_in.stats.get("doors", 0)), walk_in])
		print("[cqb] blocks left shut: %d the scenery would not lift; %d with floors above to go up to; %d pieces of furniture" % [
			int(ts_in.stats.get("not_raised", 0)),
			int(ts_in.stats.get("stairs", 0)), int(ts_in.stats.get("furniture", 0))])
		var route: PackedVector2Array = world.cqb.path(a, b)
		var walked := 0.0
		for i in range(1, route.size()):
			walked += route[i].distance_to(route[i - 1])
		print("[cqb] start line to start line: %.0f m apart, route of %d points and %.0f m" % [
			a.distance_to(b), route.size(), walked])
		print("[cqb] %d soldiers up; player at %s with %s, %d rounds" % [
			world.cqb.soldiers.size(), str(world.walker.global_position.round()),
			String(world.walker.gun_spec()["name"]), world.walker.ammo])
		# the rig, swept through the whole of its travel with every weapon
		var body: Pilot = world.walker.body
		for g in Firearm.KIT:
			body.equip(g)
			var worst_r := 0.0
			var worst_l := 0.0
			var worst_f := 0.0
			for step in 60:
				body.in_pitch = deg_to_rad(lerpf(-75.0, 75.0, float(step % 20) / 19.0))
				body.in_ads = 1.0 if step >= 20 else 0.0
				body.in_crouch = step >= 40
				body.in_lean = 0.0 if step < 50 else 1.0
				body.in_move = Vector2.ZERO
				body.in_air = 0
				body.in_ready = 1.0
				body.in_reload = -1.0
				for settle in 30:
					body.animate(0.05)
				var e: Dictionary = body.rig_error()
				worst_r = maxf(worst_r, float(e["hand_r"]))
				worst_l = maxf(worst_l, float(e["hand_l"]))
				worst_f = maxf(worst_f, maxf(absf(float(e["foot_l"])), absf(float(e["foot_r"]))))
			print("[cqb] rig %-14s worst hand off grip: right %.3f m, left %.3f m; worst foot off floor %.3f m" % [
				String(g["name"]), worst_r, worst_l, worst_f])
		body.equip(world.walker.gun_spec())
		world.walker.take_hit(0.0)
		# Getting over and onto things. Stand him square in front of one of
		# each and ask; then run the move to its end and see where he is.
		for want in [["barrier", "vault"], ["sandbags", "vault"], ["container", "climb"],
				["crates", "climb"], ["car", "climb"]]:
			var found := false
			for pr in world.cqb.props:
				if String(pr[0]) != String(want[0]) or found:
					continue
				var at: Vector3 = pr[1]
				var across := Basis(Vector3.UP, float(pr[2])) * Vector3(0, 0, 1)
				if String(want[0]) in ["container", "car"]:
					across = Basis(Vector3.UP, float(pr[2])) * Vector3(1, 0, 0)
				var thick: float = {"barrier": 0.31, "sandbags": 0.40, "crates": 0.65,
					"car": 0.93, "container": 1.22}[String(want[0])]
				var stand: Vector3 = at + across * (thick + 0.75)
				stand.y = Sim.height_at(stand.x, stand.z)
				if Obstacles.blocks(stand, Walker.BODY_R) >= 0:
					continue
				found = true
				world.walker.global_position = stand
				world.walker.on_floor = true
				var began: bool = world.walker.climb._begin_traverse(-across, false)
				var kind: String = world.walker._trav
				var span: float = world.walker.climb._trav_span
				var steps := 0
				while world.walker._trav != "" and steps < 600:
					world.walker.climb._traverse(1.0 / 120.0)
					steps += 1
				print("[cqb] %-9s (top %.2f m): %s%s, %.2f s, ends %.2f m above where he started and %.2f m on" % [
					String(want[0]), Obstacles.top_at(at.x, at.z) - stand.y,
					kind if began else "REFUSED", "" if kind == String(want[1]) or not began
					else " (expected %s)" % String(want[1]), span,
					world.walker.global_position.y - stand.y,
					Vector2(world.walker.global_position.x - stand.x, world.walker.global_position.z - stand.z).length()])
			if not found:
				print("[cqb] no %s to try" % String(want[0]))
		# Up the crane, the way anybody would: jump at the mast where its ladder
		# is, climb, and walk out along the jib.
		if world.cqb.crane_at != Vector3.INF:
			var mast := Vector3(world.cqb.crane_at.x, 0.0, world.cqb.crane_at.z)
			var up_by: Vector3 = world.cqb.dressing.steel.ladder[1]
			var out_by: Vector3 = world.cqb.dressing.crane["along"]
			var from_side := mast + up_by * 1.9
			from_side.y = Sim.height_at(from_side.x, from_side.z)
			world.walker.global_position = from_side
			world.walker.on_floor = true
			var took: bool = world.walker.climb._begin_traverse(-up_by, false)
			var ticks := 0
			world.walker.test_climb = 1.0
			while (world.walker._wall >= 0 or world.walker._trav != "") and ticks < 6000:
				if world.walker._wall >= 0:
					world.walker.climb._on_wall(1.0 / 120.0)
				else:
					world.walker.climb._traverse(1.0 / 120.0)
				ticks += 1
			world.walker.test_climb = 0.0
			var up_y: float = world.walker.global_position.y
			# along the jib, a pace at a time, the way the ground code would
			var jib_ok := 0
			for stepn in range(2, 40):
				var q: Vector3 = mast + out_by * float(stepn)
				if absf(Obstacles.floor_under(q.x, q.z, up_y) - up_y) < 0.2:
					jib_ok += 1
			print("[cqb] crane: took hold=%s, %.1f s to the top, now %.1f m up (mast is %.1f); jib underfoot for %d m; and standing under the jib the floor is %.1f m up" % [
				str(took), ticks / 120.0, up_y - from_side.y, world.cqb.crane_at.y - from_side.y,
				jib_ok, Obstacles.floor_under(mast.x + 8.0, mast.z, from_side.y) - from_side.y
				if Obstacles.floor_under(mast.x + 8.0, mast.z, from_side.y) > -1e8 else 0.0])
			world.walker.third = false
			world.walker._wall = -1
		# A ladder: step onto it, go up it, and check the hands and feet are
		# on the face the whole way.
		print("[cqb] %d ladders" % world.cqb.ladders.size())
		if not world.cqb.ladders.is_empty():
			var lad: Array = world.cqb.ladders[world.cqb.ladders.size() - 1]
			var lfoot: Vector3 = lad[0]
			var ln2: Vector3 = lad[1]
			world.walker.global_position = lfoot + ln2 * 0.7
			world.walker.global_position.y = Sim.height_at(world.walker.global_position.x, world.walker.global_position.z)
			world.walker.on_floor = true
			var seen_l: Array = TownSet.ladder_at(world.walker.global_position)
			var y0: float = world.walker.global_position.y
			if not seen_l.is_empty():
				world.walker.climb._take_ladder(seen_l)
			var on_it: bool = world.walker.climb._ladder
			world.walker.test_climb = 1.0
			var worst_h := 0.0
			var worst_f := 0.0
			var lt := 0
			while (world.walker._wall >= 0 or world.walker._trav != "") and lt < 6000:
				if world.walker._wall >= 0:
					world.walker.climb._on_wall(1.0 / 120.0)
					if lt > 60 and world.walker._wall >= 0:
						var le: Dictionary = world.walker.body.rig_error()
						worst_h = maxf(worst_h, maxf(float(le["hand_l"]), float(le["hand_r"])))
						worst_f = maxf(worst_f, maxf(float(le["foot_l"]), float(le["foot_r"])))
				else:
					world.walker.climb._traverse(1.0 / 120.0)
				lt += 1
			world.walker.test_climb = 0.0
			print("[cqb] ladder: found=%s, on it=%s, %.1f s, ends %.1f m up of %.1f; worst hand %.0f mm and worst foot %.0f mm off the face" % [
				str(not seen_l.is_empty()), str(on_it), lt / 120.0, world.walker.global_position.y - y0,
				float(lad[3]) - y0, worst_h * 1000.0, worst_f * 1000.0])
			world.walker.third = false
			world.walker._wall = -1
			world.walker.body.in_action = ""
		# How steady the sights are on the move: walk with them up and measure
		# how far the eye and the weapon wander from each other and in space.
		body.equip(world.walker.gun_spec())
		for case in [["standing, walking", false, false], ["crouched, walking", true, false],
				["prone, crawling", false, true]]:
			body.in_crouch = case[1]
			body.in_prone = case[2]
			body.in_ads = 1.0
			body.in_pitch = 0.0
			body.in_lean = 0.0
			body.in_action = ""
			body.in_move = Vector2(0.6, 2.2) if not case[2] else Vector2(0.0, 0.9)
			for settle in 480:
				body.animate(1.0 / 120.0)
			var e0: Vector3 = world.walker.to_local(body.eye_pos())
			var w0: Vector3 = body.weapon_mount.position - e0
			var eye_w := 0.0
			var gun_w := 0.0
			var hand_w := 0.0
			for tick in 360:
				body.animate(1.0 / 120.0)
				var e1: Vector3 = world.walker.to_local(body.eye_pos())
				eye_w = maxf(eye_w, e1.distance_to(e0))
				gun_w = maxf(gun_w, (body.weapon_mount.position - e1).distance_to(w0))
				var re: Dictionary = body.rig_error()
				hand_w = maxf(hand_w, maxf(float(re["hand_r"]), float(re["hand_l"])))
			print("[cqb] sights up, %-18s eye moves %.1f mm, weapon moves %.1f mm against the eye, worst hand off grip %.1f mm; eye height %.2f m" % [
				String(case[0]) + ":", eye_w * 1000.0, gun_w * 1000.0, hand_w * 1000.0, e0.y])
		body.in_crouch = false
		body.in_prone = false
		body.in_move = Vector2.ZERO
		# The tube and the missile. A tank put down in front of him for the
		# rocket; for the missile, whatever of theirs is flying.
		world.walker.global_position = world.cqb.spawn_point(0, 0)
		var here: Vector3 = world.walker.global_position
		var dummy := world._spawn_tank(here + Vector3(0, 0, -45.0), 0.0, 1, "bmp3")
		dummy.ai = false
		var hp0: float = dummy.health
		var fwd0 := (dummy.global_position + Vector3(0, 1.2, 0) - (here + Vector3(0, 1.6, 0))).normalized()
		Firearm.rocket(world, world.walker, 0, Firearm.spec("law"), here + Vector3(0, 1.6, 0), fwd0)
		_cqb_dummy = dummy
		_cqb_dummy_hp = hp0
		world.walker.apply_class(CqbMatch.kit_classes()[1])
		print("[cqb] anti-armour class: slots %s, holding %s (%d + %d), second %s" % [str(world.walker.slots),
			String(world.walker.gun_spec()["name"]), world.walker.ammo, world.walker.spare,
			String(world.walker.spec_of(int(world.walker.slots[1]))["name"])])
		var mk4: Dictionary = Firearm.fitted("carbine", {"sight": "scope", "grip": true, "mag": true})
		# Each weapon of a class fitted on its own: a scope and a can on the
		# rifle, and neither on the submachine gun beside it.
		var own: Dictionary = (CqbMatch.kit_classes()[0] as Dictionary).duplicate(true)
		own["primary"] = "carbine"
		own["second"] = "smg"
		own["fit"] = {"carbine": {"sight": "scope", "quiet": true, "grip": false, "mag": false},
			"smg": {"sight": "dot", "quiet": false, "grip": true, "mag": true}}
		world.walker.apply_class(own)
		var own_a: Dictionary = world.walker.spec_of(Firearm.index_of("carbine"))
		var own_b: Dictionary = world.walker.spec_of(Firearm.index_of("smg"))
		print("[cqb] gunsmith, each on its own: carbine fov %.0f quiet=%s magazine %d; smg fov %.0f quiet=%s magazine %d -> %s" % [
			float(own_a["fov"]), str(own_a["quiet"]), int(own_a["mag"]),
			float(own_b["fov"]), str(own_b["quiet"]), int(own_b["mag"]),
			"ok" if (bool(own_a["quiet"]) and not bool(own_b["quiet"]) and int(own_a["mag"]) == 30
				and int(own_b["mag"]) == 60 and float(own_a["fov"]) < 25.0 and float(own_b["fov"]) > 40.0)
			else "FAILED"])
		# ...and the bench itself, worked the way a hand works it: fit the
		# second weapon, look at the first, swap the first for another.
		var bench_ui := DeployMenu.new()
		world.add_child(bench_ui)
		var pick_was: int = CqbMatch.class_pick
		bench_ui.open("none", true, "usa")
		bench_ui._pick(3)
		var bc: Dictionary = CqbMatch.kit_classes()[3]
		var bc_was: Dictionary = bc.duplicate(true)
		bench_ui._to_bench(1)
		bench_ui._sight.select(1)
		bench_ui._sight.item_selected.emit(1)
		bench_ui._grip.button_pressed = true
		bench_ui._to_bench(0)
		var fit_1: Dictionary = Firearm.setup_for(bc, String(bc["primary"]))
		var fit_2: Dictionary = Firearm.setup_for(bc, String(bc["second"]))
		bench_ui._primary.select(DeployMenu.LONG.find("fifty"))
		bench_ui._primary.item_selected.emit(DeployMenu.LONG.find("fifty"))
		print("[cqb] bench: %s keeps sight %s grip=%s; %s now sight %s grip=%s; swapped the first for %s, and the bench shows weapon %d -> %s" % [
			String(bc_was["primary"]), String(fit_1["sight"]), str(fit_1["grip"]),
			String(bc["second"]), String(fit_2["sight"]), str(fit_2["grip"]),
			String(bc["primary"]), bench_ui._bench,
			"ok" if (String(fit_1["sight"]) == String(bc_was["sight"]) and not bool(fit_1["grip"])
				and String(fit_2["sight"]) == "dot" and bool(fit_2["grip"])
				and String(bc["primary"]) == "fifty" and bench_ui._bench == 0) else "FAILED"])
		print("[cqb] bench reads:\n%s" % bench_ui._stats.text)
		# the equipment, picked on the menu, written into the class
		var ei: int = Charge.KINDS.find("c4")
		bench_ui._equip.select(ei)
		bench_ui._equip.item_selected.emit(ei)
		print("[cqb] equipment: the class now %s, the second's sight left %s -> %s" % [
			Charge.of(bc), String(Firearm.setup_for(bc, String(bc["second"]))["sight"]),
			"ok" if (Charge.of(bc) == "c4"
				and String(Firearm.setup_for(bc, String(bc["second"]))["sight"]) == "dot") else "FAILED"])
		bc.clear()
		bc.merge(bc_was)
		CqbMatch.class_pick = pick_was
		bench_ui.queue_free()
		# What goes through what: a wall of each thickness put up in clear air,
		# and a round of each kind fired square at it.
		var pen_bad := PackedStringArray()
		var sky: Vector3 = world.walker.global_position + Vector3(0, 400.0, 0)
		for pcase in [["pistol", 0.30, false], ["carbine", 0.14, true], ["carbine", 0.40, false],
				["dmr", 0.40, true], ["sniper", 1.0, false], ["fifty", 1.0, true], ["fifty", 3.0, false]]:
			var slab: int = Obstacles.add_box(sky + Vector3(0, -2.0, -20.0), 3.0, 4.0, float(pcase[1]) * 0.5)
			var pg: Dictionary = Firearm.spec(String(pcase[0]))
			var rd: Tracer = Effects.bullet(world, sky, Vector3(0, 0, -float(pg["muzzle"])), null,
				float(pg["dmg"]), 0, 1.0, 1.4, Firearm.drag_of(pg), Firearm.pen_of(pg))
			var went := false
			for tick in 40:
				if rd.is_queued_for_deletion():
					break
				rd._fly(1.0 / 240.0)
				if rd.global_position.z < sky.z - 24.0:
					went = true
					break
			if not rd.is_queued_for_deletion():
				rd.queue_free()
			Obstacles.remove(slab)
			if went != bool(pcase[2]):
				pen_bad.append("%s against %.2f m: through=%s" % [String(pcase[0]), float(pcase[1]), str(went)])
		print("[cqb] penetration, seven cases of round against wall: %s" % (
			"ok" if pen_bad.is_empty() else "FAILED " + "; ".join(pen_bad)))
		# And through men: two of theirs stood one behind the other, and a
		# round sent down the line of them.
		var line_up: Array = []
		for sd in world.cqb.soldiers:
			if is_instance_valid(sd) and sd.alive and sd.team == 1 and line_up.size() < 2:
				line_up.append(sd)
		if line_up.size() == 2:
			var was_at: Array = [line_up[0].global_position, line_up[1].global_position]
			var was_hp: Array = [line_up[0].health, line_up[1].health]
			var men_out := PackedStringArray()
			for mcase in [["pistol", 1], ["carbine", 2], ["fifty", 2]]:
				for mi2 in 2:
					line_up[mi2].global_position = sky + Vector3(0, -1.2, -10.0 - 4.0 * mi2)
					line_up[mi2].health = 100.0
				Sim._hit_tick = -1
				var mg: Dictionary = Firearm.spec(String(mcase[0]))
				var mr: Tracer = Effects.bullet(world, sky, Vector3(0, 0, -300.0), null, 1.0, 0,
					1.0, 1.4, 0.0, Firearm.pen_of(mg))
				for tick2 in 30:
					if mr.is_queued_for_deletion():
						break
					mr._fly(1.0 / 240.0)
				if not mr.is_queued_for_deletion():
					mr.queue_free()
				var struck_n := 0
				for mi3 in 2:
					if line_up[mi3].health < 100.0:
						struck_n += 1
				men_out.append("%s %d%s" % [String(mcase[0]), struck_n,
					"" if struck_n == int(mcase[1]) else " (FAILED, wanted %d)" % int(mcase[1])])
			for mi4 in 2:
				line_up[mi4].global_position = was_at[mi4]
				line_up[mi4].health = was_hp[mi4]
			Sim._hit_tick = -1
			print("[cqb] one round down a line of two men, how many it hit: %s" % ", ".join(men_out))
		# Being shot at and missed: a burst a metre past one of theirs, and
		# one past him.
		if line_up.size() == 2:
			var pin_at: Vector3 = line_up[0].global_position
			line_up[0].global_position = sky + Vector3(1.0, -0.9, -12.0)
			line_up[0]._pinned = 0.0
			var me_at: Vector3 = world.walker.global_position
			world.walker.suppression = 0.0
			for side_n in 2:
				if side_n == 1:
					line_up[0].global_position = pin_at
					world.walker.global_position = sky + Vector3(1.0, -0.9, -12.0)
				Sim._hit_tick = -1
				for shot in 6:
					var sr: Tracer = Effects.bullet(world, sky, Vector3(0, 0, -600.0), null, 26.0,
						side_n, 1.0, 1.4, 0.0, 0.3)
					for tick3 in 12:
						if sr.is_queued_for_deletion():
							break
						sr._fly(1.0 / 240.0)
					if not sr.is_queued_for_deletion():
						sr.queue_free()
			print("[cqb] six rifle rounds a metre wide: their man pinned %.2f (takes cover past %.2f), ours suppressed %.2f, nobody hit=%s" % [
				line_up[0]._pinned, Soldier.PINNED, world.walker.suppression,
				str(line_up[0].health >= 100.0)])
			world.walker.global_position = me_at
			world.walker.suppression = 0.0
			line_up[0].global_position = pin_at
			line_up[0]._pinned = 0.0
			Sim._hit_tick = -1
		# A stun grenade at his feet.
		var bang := Grenade.new()
		bang.kind = "flash"
		world.add_child(bang)
		bang.global_position = world.walker.global_position + Vector3(0, 0.2, -1.5)
		bang._dazzle()
		print("[cqb] flashbang at his feet: blind for %.1f s, %d to throw" % [world.walker.flash_left(), world.walker.lobs])
		world.walker._flash_until = 0.0
		print("[cqb] gunsmith: carbine with scope, grip and long magazine: fov %.0f, magazine %d, kick %.4f (stock %.4f)" % [
			float(mk4["fov"]), int(mk4["mag"]), float(mk4["kick"]), float(Firearm.spec("carbine")["kick"])])
		world.walker.apply_class(CqbMatch.kit_classes()[0])
		# Lying down and shooting level: how high the muzzle is, and whether a
		# round fired along the sight line clears the ground for 80 metres.
		world.walker.global_position = world.cqb.spawn_point(0, 0)
		body.equip(world.walker.gun_spec())
		body.in_prone = true
		body.in_crouch = true
		body.in_air = 0
		body.in_ads = 1.0
		body.in_pitch = 0.0
		body.in_move = Vector2.ZERO
		body.in_action = ""
		for settle2 in 240:
			body.animate(1.0 / 120.0)
		var mz: Vector3 = body.muzzle_pos()
		var ey: Vector3 = body.eye_pos()
		var fwdp := Vector3(-sin(world.walker.yaw), 0, -cos(world.walker.yaw))
		var clear_m := 0.0
		for stepp in 80:
			var q3: Vector3 = mz + fwdp * float(stepp)
			if q3.y < Sim.height_at(q3.x, q3.z):
				break
			clear_m = float(stepp)
		print("[cqb] prone: eye %.2f m and muzzle %.2f m above the ground; a level round clears the ground for %.0f m" % [
			ey.y - Sim.height_at(ey.x, ey.z), mz.y - Sim.height_at(mz.x, mz.z), clear_m])
		body.in_prone = false
		body.in_crouch = false
		# What is left of a man, each way of killing him.
		var before_nodes: int = world.get_child_count()
		for case in [["blast", 300.0, false, false], ["head shot", 60.0, true, false],
				["heavy round, low", 64.0, false, true], ["heavy round, high", 64.0, false, false],
				["rifle round", 26.0, false, false]]:
			var n0: int = world.get_child_count()
			Ragdoll.fall(world, Transform3D(Basis(Vector3.UP, 1.1), world.walker.global_position + Vector3(6, 0, 0)),
				Vector3.ZERO, Pilot.SUIT, Pilot.HELMET, float(case[1]), bool(case[2]), bool(case[3]),
				Vector3(0, 0, -1))
			var doll: Ragdoll = null
			for ch in world.get_children():
				if ch is Ragdoll and ch.get_index() >= n0:
					doll = ch
			print("[cqb] killed by %-18s -> %s, %d pieces thrown" % [String(case[0]) + ":",
				("a body missing %s" % str(doll.lost) if not doll.lost.is_empty() else "a whole body")
				if doll != null else "nothing left to fall", world.get_child_count() - n0 - (1 if doll != null else 0)])
		print("[cqb] %d things on the ground after five deaths" % (world.get_child_count() - before_nodes))
		# and a weapon off the road
		var home: Vector3 = world.cqb.spawn_point(0, 0)
		world.walker.global_position = home
		Firearm.drop(world, "shotgun", 4, home + Vector3(0.8, 0, -0.8))
		var before: String = String(world.walker.gun_spec()["id"])
		world.walker._near_drop = null
		for n in world.get_tree().get_nodes_in_group("pickups"):
			world.walker._grab_item = n
		world.walker._grab_t = 0.0
		for i in 120:
			world.walker._reach_for(1.0 / 120.0)
		print("[cqb] pick-up: was holding %s, now %s with %d + %d; slots %s; %d weapon(s) left on the road" % [
			before, String(world.walker.gun_spec()["id"]), world.walker.ammo, world.walker.spare,
			str(world.walker.slots), world.get_tree().get_nodes_in_group("pickups").size()])
	if _cqb_t > float(_cqb_said) * 10.0 and _cqb_said >= 1:
		_cqb_said += 1
		var st: Dictionary = world.mode.hud_state()
		var moved := 0
		var fighting := 0
		var far := 0.0
		for s in world.cqb.soldiers:
			if not is_instance_valid(s):
				continue
			var sd := s as Soldier
			if sd.vel.length() > 0.5:
				moved += 1
			if sd.state == Soldier.FIGHT:
				fighting += 1
			far = maxf(far, absf(sd.global_position.z - world.cqb.centre.y))
		print("[cqb] t=%3.0f  kills us %d them %d   %d up, %d moving, %d in contact; player health %.0f, deaths %d" % [
			_cqb_t, int((st["kills"] as Dictionary).get(0, 0)),
			int((st["kills"] as Dictionary).get(1, 0)), world.cqb.soldiers.size(), moved,
			fighting, world.walker.health if is_instance_valid(world.walker) else -1.0, world.cqb.deaths])
	if _cqb_dummy != null and _cqb_t > 3.0:
		print("[cqb] rocket at a BMP-3 at 45 m: health %.0f -> %.0f, alive=%s" % [_cqb_dummy_hp,
			_cqb_dummy.health if is_instance_valid(_cqb_dummy) else -1.0,
			str(_cqb_dummy.alive) if is_instance_valid(_cqb_dummy) else "gone"])
		if is_instance_valid(_cqb_dummy):
			_cqb_dummy.queue_free()
		_cqb_dummy = null
	# the support, called the way a streak calls it
	if _cqb_said >= 2 and _cqb_sup == 0 and _cqb_t > 12.0:
		_cqb_sup = 1
		var mk := Vector3(world.cqb.centre.x, Sim.height_at(world.cqb.centre.x, world.cqb.centre.y - 60.0), world.cqb.centre.y - 60.0)
		var reds: int = world.cqb.enemies_of(0).size()
		for i in 7:
			world.cqb.streaks.bombs.append([0.1 + i * 0.1, mk + Vector3(0, 0, -20.0 + i * 12.0)])
		print("[cqb] airstrike laid on %s with %d hostiles up" % [str(mk.round()), reds])
		print("[cqb] fire mission accepted: %s" % str(world.street_fight.cqb_fire_mission(mk + Vector3(40, 0, -30))))
	if _cqb_sup == 1 and _cqb_t > 14.0:
		_cqb_sup = 2
		print("[cqb] after the stick: player kills %d, streak %d, banked %s" % [world.cqb.kills,
			world.cqb.streaks.streak, str(world.cqb.streaks.bank)])
		print("[cqb] gunship called: %s" % str(world.street_fight.cqb_gunship(Vector3(world.cqb.centre.x, world.walker.global_position.y, world.cqb.centre.y))))
	if _cqb_sup == 2 and _cqb_t > 24.0:
		_cqb_sup = 3
		if is_instance_valid(world.called_gunship):
			var g3 := world.called_gunship
			print("[cqb] gunship after 10 s: %.0f m up, %.0f m/s, %.0f m from the town, gunning=%s, pod %s on %s, walker hidden=%s" % [
				g3.global_position.y - world.walker.global_position.y, g3.linear_velocity.length(),
				Vector2(g3.global_position.x - world.cqb.centre.x, g3.global_position.z - world.cqb.centre.y).length(),
				str(world.gunning), str(world.pod.active), str(world.pod.aim_point().round()),
				str(not world.crew.station_walker.visible if is_instance_valid(world.crew.station_walker) else false)])
			world.cqb_gun_t = 0.5
		else:
			print("[cqb] gunship is not there")
	if _cqb_sup == 3 and _cqb_t > 26.0:
		_cqb_sup = 4
		print("[cqb] gunship gone=%s, back on foot=%s, walker camera live=%s, player is the parked jet=%s" % [
			str(not is_instance_valid(world.called_gunship)), str(world.on_foot),
			str(is_instance_valid(world.walker) and world.walker.cam.current), str(world.player == world.cqb_parked)])
	if _cqb_sup >= 1 and is_instance_valid(world.cqb_tel) and world.street_fight._cqb_tel_fired and _cqb_sup < 9 \
			and _cqb_t > 30.0:
		_cqb_sup = 9
		print("[cqb] fire support %s fired from %.0f m; last burst %.0f m from the mark" % [
			world.cqb_tel.display_name(), world.cqb_tel.global_position.distance_to(world.walker.global_position),
			Sim.last_burst.distance_to(Vector3(world.cqb.centre.x + 40, Sim.last_burst.y, world.cqb.centre.y - 90))])
	if _cqb_t > 62.0:
		if world.street_fight._cqb_tel_fired:
			print("[cqb] the last thing to go off was %.0f m from the fire mission's mark" % 
				Vector2(Sim.last_burst.x - (world.cqb.centre.x + 40.0), Sim.last_burst.z - (world.cqb.centre.y - 90.0)).length())
		if not world.street_fight._cqb_tel_fired:
			print("[cqb] fire support never fired: lay error %.2f, timer %.1f" % [
				world.cqb_tel.lay_error() if is_instance_valid(world.cqb_tel) else -1.0, world.cqb_tel_t])
		var st2: Dictionary = world.mode.hud_state()
		var total: int = int((st2["kills"] as Dictionary).get(0, 0)) \
			+ int((st2["kills"] as Dictionary).get(1, 0))
		print("[cqb] RESULT: %s — %d kills in a minute" % [
			"the fight happens" if total > 0 else "FAILED, nobody found anybody", total])
		world.get_tree().quit()
#endregion


#region --cqbfix=
## The things a street fight kept getting wrong, each checked against the real
## code paths: a grenade through a window and a doorway, a vault through a
## window, a walk along inside a scaffold, a block's footprint against its
## walls, the cruise missile's fins and steering, and what is coming in drawn
## on the map. --cqbfix=DIR, with --preset=cqb; pictures go in DIR.
var _cqb_fix := ""

func tick_cqb_fix() -> void:
	if _cqb_fix != "" and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		var cf := _cqb_fix
		_cqb_fix = ""
		_run_cqb_fix(cf)

func _run_cqb_fix(dir: String) -> void:
	world.shot_frames = 1 << 30
	for i in 60:
		await world.get_tree().physics_frame
	var bad := PackedStringArray()
	var w: Walker = world.walker
	# A wall with a window and a doorway in it, built the way a ground floor
	# is, out in the open well clear of the town.
	# somewhere level, with nothing standing on it
	var wall0 := Vector3.INF
	for k in 400:
		var a: float = float(k) * 2.399
		var rr: float = 30.0 + float(k) * 1.5
		var c := Vector3(w.global_position.x + cos(a) * rr, 0.0, w.global_position.z + sin(a) * rr)
		var h0: float = Sim.height_at(c.x, c.z)
		var flat := true
		for dx in [0.0, 6.0, 12.0]:
			for dz in [-5.0, 0.0, 5.0]:
				if absf(Sim.height_at(c.x + dx, c.z + dz) - h0) > 0.12 \
						or Obstacles.hit(Vector3(c.x + dx, h0 + 1.0, c.z + dz), 1.5) >= 0:
					flat = false
		if flat:
			wall0 = Vector3(c.x, h0, c.z)
			break
	if wall0 == Vector3.INF:
		print("[cqbfix] RESULT: FAILED — nowhere level to build the test wall")
		world.get_tree().quit()
		return
	var made: Array = []
	# along x, 0.4 thick; window from 2 to 3.6 along it, door from 6 to 8.4
	for seg in [[0.0, 2.0, 0.0, 2.25], [2.0, 3.6, 0.0, 1.0], [3.6, 6.0, 0.0, 2.25],
			[8.4, 12.0, 0.0, 2.25], [0.0, 12.0, 2.25, 3.4]]:
		var mid := wall0 + Vector3((float(seg[0]) + float(seg[1])) * 0.5, float(seg[2]), 0.0)
		made.append(Obstacles.add_box(mid, (float(seg[1]) - float(seg[0])) * 0.5,
			float(seg[3]) - float(seg[2]), 0.2, 0.0))
	# grenades: thrown at the window from four metres out, and at the doorway
	# thrown from four metres out so as to cross the wall at the middle of
	# the opening: 1.6 m up for the window, 1.1 for the door
	for case in [["window", 2.8, 1.6], ["doorway", 7.2, 1.1]]:
		var f := Grenade.new()
		f.fuse = 3.0
		f.thrower = w
		world.add_child(f)
		f.global_position = wall0 + Vector3(float(case[1]), float(case[2]) + 0.6, 4.0)
		# 0.4 s to the wall at 10 m/s, falling 7 * 0.16 = 1.12 against a 1.6 m/s rise
		f.vel = Vector3(0.0, 1.3, -10.0)
		var went := false
		for i in 150:
			await world.get_tree().physics_frame
			if not is_instance_valid(f):
				break
			if f.global_position.z < wall0.z - 0.5:
				went = true
		var end_at: Vector3 = f.global_position - wall0 if is_instance_valid(f) else Vector3.INF
		if not went and is_instance_valid(f):
			var gp: Vector3 = f.global_position
			var tt: float = Obstacles.segment(gp + Vector3(0, 0, 0.6), gp - Vector3(0, 0, 0.6))
			var sid: int = Obstacles.seg_id
			if sid >= 0:
				print("[cqbfix]   in the way at %.2f: box %d centre %s half %s base %.2f top %.2f (ours: %s); vel %s" % [
					tt, sid, str((Obstacles.centre_of(sid) - wall0).snapped(Vector3.ONE * 0.01)),
					str(Obstacles.half_of(sid)), Obstacles.centre_of(sid).y - wall0.y,
					Obstacles.top_of(sid) - wall0.y, str(made.has(sid)), str(f.vel.snapped(Vector3.ONE * 0.01))])
			else:
				print("[cqbfix]   nothing in the way along z; vel %s" % str(f.vel.snapped(Vector3.ONE * 0.01)))
		if is_instance_valid(f):
			f.queue_free()
		print("[cqbfix] grenade through the %s: %s (ended at %s from the wall)" % [case[0],
			"went through" if went else "BOUNCED", str(end_at.snapped(Vector3.ONE * 0.01))])
		if not went:
			bad.append("grenade bounced off the %s" % case[0])
	# and one at the solid wall beside the window still comes back
	var f2 := Grenade.new()
	f2.fuse = 3.0
	world.add_child(f2)
	f2.global_position = wall0 + Vector3(1.0, 1.5, 3.0)
	f2.vel = Vector3(0.0, 0.5, -9.0)
	var through_wall := false
	for i in 150:
		await world.get_tree().physics_frame
		if is_instance_valid(f2) and f2.global_position.z < wall0.z - 0.5:
			through_wall = true
	if is_instance_valid(f2):
		f2.queue_free()
	print("[cqbfix] grenade at the wall: %s" % ("WENT THROUGH" if through_wall else "bounced"))
	if through_wall:
		bad.append("grenade went through a solid wall")
	# a vault through the window, from in front of it
	var keep: Vector3 = w.global_position
	w.global_position = wall0 + Vector3(2.8, 0.0, 0.2 + 0.42 + 0.15)
	w.global_position.y = Sim.height_at(w.global_position.x, w.global_position.z)
	var vaulted: bool = w.climb._begin_traverse(Vector3(0, 0, -1), false)
	print("[cqbfix] at the window: %s" % (w._trav if vaulted else "nothing"))
	if not vaulted or w._trav != "vault":
		bad.append("could not vault through the window (%s)" % (w._trav if vaulted else "nothing"))
	w._trav = ""
	w.global_position = keep
	for id in made:
		Obstacles.remove(int(id))
	# walking along inside a scaffold
	var walked := 0
	var tried := 0
	for t in TownSet.live:
		if not is_instance_valid(t):
			continue
		for sc in (t as TownSet).scaffolds:
			var mid: Vector3 = sc[0]
			var axis: Vector3 = sc[1]
			var run: float = sc[2]
			var ok := true
			var u := -run * 0.5 + 0.6
			while u < run * 0.5 - 0.6:
				var p: Vector3 = mid + axis * u
				p.y = Sim.height_at(p.x, p.z)
				if Obstacles.blocks(p, Walker.BODY_R) >= 0:
					ok = false
				u += 0.3
			tried += 1
			if ok:
				walked += 1
	print("[cqbfix] scaffolds walked along inside: %d of %d" % [walked, tried])
	if tried > 0 and walked < tried:
		bad.append("%d of %d scaffolds cannot be walked through" % [tried - walked, tried])
	# town blocks: does the obstacle stop at the wall?
	var worst := 0.0
	var n_blocks := 0
	for b in world.scenery._breakable:
		if not (b as Dictionary).has("town_kind"):
			continue
		for xf in (b["xforms"] as Array):
			var x: Transform3D = xf
			if Vector2(x.origin.x - world.cqb.centre.x, x.origin.z - world.cqb.centre.y).length() > 200.0:
				continue
			var id: int = Obstacles.hit(x.origin + Vector3(0, 6.0, 0), 0.0)
			if id < 0:
				continue
			var half: Vector2 = Obstacles.half_of(id)
			worst = maxf(worst, absf(half.x - x.basis.x.length() * 0.5))
			worst = maxf(worst, absf(half.y - x.basis.z.length() * 0.5))
			n_blocks += 1
	print("[cqbfix] %d town blocks: the obstacle stands at most %.2f m off the wall" % [n_blocks, worst])
	if worst > 0.05:
		bad.append("block obstacles stand %.2f m off their walls" % worst)
	# the pictures want the street, not the deploy screen that is up over it
	if is_instance_valid(world.deploy_ui):
		world.deploy_ui.visible = false
	if is_instance_valid(world.hud):
		world.hud.show_help = false
	# the cruise missile, flown: handed over, then aimed hard right and down
	world.cqb.streaks.pick_at = w.global_position + Vector3(260.0, 0.0, -180.0)
	world.cqb.streaks.pick_at.y = Sim.height_at(world.cqb.streaks.pick_at.x, world.cqb.streaks.pick_at.z)
	world.cqb.streaks.call_in("cruise_at")
	var cm: CruiseMissile = world.cqb.streaks.cruise
	Engine.time_scale = 3.0
	while is_instance_valid(cm) and not cm._held:
		await world.get_tree().physics_frame
	Engine.time_scale = 1.0
	if not is_instance_valid(cm):
		bad.append("the cruise missile never reached the handover")
	else:
		for i in 20:
			await world.get_tree().process_frame
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/cruise_level.png" % dir)
		var most_fin := 0.0
		var most_bank := 0.0
		for i in 50:
			cm._turn_aim(-0.012, -0.006)
			await world.get_tree().physics_frame
			if not is_instance_valid(cm):
				break
			for d in cm._defl:
				most_fin = maxf(most_fin, absf(float(d)))
			most_bank = maxf(most_bank, absf(cm._bank))
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/cruise_turning.png" % dir)
		print("[cqbfix] cruise missile aimed right and down: fins up to %.0f deg, bank up to %.0f deg, aim %.0f deg off the flight" % [
			rad_to_deg(most_fin), rad_to_deg(most_bank),
			rad_to_deg(cm.vel.angle_to(cm._aim)) if is_instance_valid(cm) else -1.0])
		if most_fin < deg_to_rad(8.0):
			bad.append("the fins hardly moved")
	# what is coming in, on the map: mortars, a gun run and a nuke
	world.cqb.streaks.pick_at = w.global_position + Vector3(120.0, 0.0, -60.0)
	world.cqb.streaks.call_in("mortar_at")
	world.cqb.streaks.strafe_from = w.global_position + Vector3(-80.0, 0.0, 90.0)
	world.cqb.streaks.pick_at = w.global_position + Vector3(-80.0, 0.0, 260.0)
	world.cqb.streaks.call_in("strafe_at")
	world.cqb.streaks.pick_at = w.global_position + Vector3(400.0, 0.0, 300.0)
	world.cqb.streaks.call_in("tacnuke_at")
	var inbound: Array = world.cqb.streaks.inbound()
	print("[cqbfix] inbound for the map: %s" % ", ".join(PackedStringArray(
		inbound.map(func(d: Dictionary) -> String: return "%s %s" % [d["kind"], d.get("label", "")]))))
	if inbound.size() < 3:
		bad.append("the map was given only %d inbound" % inbound.size())
	world.map.toggle()
	world.map.globe = false
	world.map.zoom = 2200.0
	world.map.centre = Vector2(w.global_position.x + 120.0, w.global_position.z + 60.0)
	world.map.follow = false
	for i in 10:
		await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png("%s/map_inbound.png" % dir)
	# the nuke is not something to leave going off in the test
	world.cqb.streaks.nukes.clear()
	print("[cqbfix] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED — " + "; ".join(bad)))
	world.get_tree().quit()
#endregion


#region --aimtest
var _aim_test := false
var _aim_t := 0.0

func tick_aim(delta: float) -> void:
	if _aim_test and is_instance_valid(world.walker) and is_instance_valid(world.walker.body):
		_aim_t += delta
		if _aim_t > 2.0:
			_aim_test = false
			var body: Pilot = world.walker.body
			var worst := Vector2.ZERO
			var worst_at := 0.0
			for i in 37:
				var pitch := deg_to_rad(lerpf(-80.0, 80.0, float(i) / 36.0))
				body.pose_aim(pitch)
				body.force_update_transform()
				for c in body.find_children("*", "Node3D", true, false):
					(c as Node3D).force_update_transform()
				var e: Vector2 = body.grip_error()
				if e.x + e.y > worst.x + worst.y:
					worst = e
					worst_at = rad_to_deg(pitch)
			print("[aim] worst hand-to-grip error: right %.3f m, left %.3f m at %.0f deg pitch" % [
				worst.x, worst.y, worst_at])
			var zr := -9.0
			var zl := -9.0
			var yr := 9.0
			var yl := 9.0
			for i2 in 37:
				var pit := deg_to_rad(lerpf(-80.0, 80.0, float(i2) / 36.0))
				body.pose_aim(pit)
				body.force_update_transform()
				for c in body.find_children("*", "Node3D", true, false):
					(c as Node3D).force_update_transform()
				var eb: Array = body.elbow_pos()
				zr = maxf(zr, (eb[0] as Vector3).z)
				zl = maxf(zl, (eb[1] as Vector3).z)
				yr = minf(yr, (eb[0] as Vector3).y)
				yl = minf(yl, (eb[1] as Vector3).y)
			# torso half-depth is 0.12, so anything past that is outside the body
			print("[aim] elbow worst aft: right %+.2f, left %+.2f (torso back at +0.12); lowest y right %.2f left %.2f" % [
				zr, zl, yr, yl])
			world.get_tree().quit()
#endregion


#region --dotshot
## --dotshot=DIR: the carbine with a red dot, brought up to the eye, and a
## picture through it (windowed).
var _dot_shot := ""

func tick_dot_shot() -> void:
	if _dot_shot == "" or not is_instance_valid(world.walker) or not is_instance_valid(world.walker.body):
		return
	var dir := _dot_shot
	_dot_shot = ""
	_run_dot_shot(dir)

func _run_dot_shot(dir: String) -> void:
	for i in 90:
		await world.get_tree().physics_frame
	DirAccess.make_dir_recursive_absolute(dir)
	var w: Walker = world.walker
	w.apply_class({"primary": "carbine", "second": "smg", "sight": "dot"})
	w.hold_ads = true
	for i in 120:
		await world.get_tree().physics_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png(dir.path_join("dot_ads.png"))
	print("[dotshot] saved")
	world.get_tree().quit()
#endregion

#region --sighttest
## Every weapon brought up to the eye: how far its sight line is off the line
## the rounds are sent down. --preset=cqb:f16 --sighttest
var _sight_test := false

func tick_sight() -> void:
	if _sight_test and is_instance_valid(world.walker) and is_instance_valid(world.walker.body):
		_sight_test = false
		_run_sight_test()

func _run_sight_test() -> void:
	for i in 90:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	w.hold_ads = true
	var worst := 0.0
	var pitch_worst := 0.0
	var near_worst := INF
	for i in Firearm.KIT.size():
		var g: Dictionary = Firearm.KIT[i]
		w._take_up(i, false)
		for f in 70:
			await world.get_tree().physics_frame
		var res: Array = []
		for phase in ["still", "recoil"]:
			if phase == "recoil":
				w.body.kick(1.0)
				var k: float = float(g["kick"])
				w.pitch += k * 0.45
				w._recoil = minf(w._recoil + k * 0.9, 0.12)
				await world.get_tree().physics_frame
				await world.get_tree().physics_frame
			await world.get_tree().process_frame
			var cam_xf: Transform3D = w.cam.global_transform
			var gx: Transform3D = w.body.gun_node.global_transform
			var look: Vector3 = -cam_xf.basis.z
			var bore: Vector3 = -gx.basis.z
			var ang: float = rad_to_deg(look.angle_to(bore)) * 60.0   # minutes of angle
			# the sight line: `sight` above the bore, along it
			var sp: Vector3 = gx * Vector3(0, float(g["sight"]), -0.05)
			var rel: Vector3 = cam_xf.affine_inverse() * sp
			res.append("%s %.0f MOA, sight %+.1f/%+.1f cm off the eye" % [phase, ang,
				rel.x * 100.0, rel.y * 100.0])
			if phase == "still":
				worst = maxf(worst, ang)
		print("[sight] %-10s %s" % [String(g["id"]), "; ".join(PackedStringArray(res))])
		w._recoil = 0.0
		# and with the view up and down: the arms are only so long, and the
		# weapon must stay on the line of sight and clear of the lens
		var pres: Array = []
		for pv in [0.9, 0.5, -0.5, -0.9]:
			w.pitch = pv
			for f in 50:
				await world.get_tree().physics_frame
			await world.get_tree().process_frame
			var cx: Transform3D = w.cam.global_transform
			var gx2: Transform3D = w.body.gun_node.global_transform
			var sp2: Vector3 = cx.affine_inverse() * (gx2 * Vector3(0, float(g["sight"]), -0.05))
			var near := INF
			for mi in w.body.gun_node.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				var ab: AABB = m.get_aabb()
				for c in 8:
					var q: Vector3 = cx.affine_inverse() * (m.global_transform * ab.get_endpoint(c))
					near = minf(near, -q.z)
			pres.append("%+.1f: off %+.1f/%+.1f cm, nearest %.0f cm" % [pv, sp2.x * 100.0, sp2.y * 100.0, near * 100.0])
			pitch_worst = maxf(pitch_worst, Vector2(sp2.x, sp2.y).length())
			near_worst = minf(near_worst, near)
		w.pitch = 0.0
		print("[sight]            pitched %s" % "; ".join(PackedStringArray(pres)))
	print("[sight] worst at rest: %.0f MOA; worst off the eye pitched %.1f cm; nearest to the lens %.0f cm" % [worst, pitch_worst * 100.0, near_worst * 100.0])
	world.get_tree().quit()
#endregion


#region --dolltest
## A man who is killed falls as himself: his own uniform, helmet, face and kit,
## not a stack of boxes in his colours. One enemy is put in front of the
## player and shot; every limb of what falls has to be drawn with his parts.
##   --preset=cqb:foot --dolltest     (--dollshot=DIR to photograph it)
var _doll_test := false

func tick_doll_test() -> void:
	if not _doll_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_doll_test = false
	_run_doll_test()

func _run_doll_test() -> void:
	for i in 120:
		await world.get_tree().physics_frame
	if is_instance_valid(world.deploy_ui):
		world.deploy_ui.visible = false
	var man: Soldier = null
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).alive and (sd as Soldier).team == 1:
			man = sd
			break
	if man == null:
		print("[doll] RESULT: SKIPPED -- no enemy")
		world.get_tree().quit()
		return
	var me: Vector3 = world.walker.global_position
	var at := me + Vector3(0, 0, -4.0)
	at.y = Sim.height_at(at.x, at.z)
	man.set_physics_process(false)
	man.set_process(false)
	man.global_position = at
	for i in 4:
		await world.get_tree().process_frame
	var eye := at + Vector3(2.2, 1.5, 2.6)
	await _rig_photo(eye, at + Vector3(0, 0.9, 0), "doll_alive")
	var had: Array = world.find_children("*", "Ragdoll", true, false)
	# where his limbs are, posed, the moment before
	var was := {}
	for k in ["fore_r", "fore_l", "shin_l", "head"]:
		was[k] = (man.body.get(k) as Node3D).global_position
	man._last_head = false
	man._last_low = false
	man.vel = Vector3.ZERO      # standing still: what moves him is the shot
	# rifle rounds until he drops: a big enough hit leaves nothing to fall
	for i in 20:
		if not man.alive:
			break
		man.take_hit(26.0, world.walker)
	var doll: Ragdoll = null
	for ch in world.find_children("*", "Ragdoll", true, false):
		if not had.has(ch):
			doll = ch
	if doll == null:
		print("[doll] RESULT: FAILED -- nothing fell (alive %s)" % str(man.alive if is_instance_valid(man) else false))
		world.get_tree().quit()
		return
	var worst := 0.0
	for k in was:
		if doll.bodies.has(k):
			worst = maxf(worst, (doll.bodies[k] as Node3D).global_position.distance_to(was[k]))
	print("[doll] limbs start %.3f m at most from where the figure had them" % worst)
	var y0 := {}
	for k in doll.bodies:
		y0[k] = (doll.bodies[k] as Node3D).global_position.y
	var p0: Vector3 = (doll.bodies["pelvis"] as Node3D).global_position
	var rise := 0.0
	var fastest := 0.0
	var gap := 0.0
	var shot_dir: Vector3 = (at - world.walker.global_position)
	shot_dir.y = 0.0
	await _rig_photo(eye, at + Vector3(0, 0.9, 0), "doll_falling")
	for i in 150:
		await world.get_tree().physics_frame
		for k in doll.bodies:
			if is_instance_valid(doll.bodies[k]):
				var sp: float = (doll.bodies[k] as Ragdoll.Limb).linear_velocity.length()
				if sp > fastest + 1.0 and OS.has_environment("DOLL_DEBUG"):
					print("[doll] frame %d: %s at %.1f m/s, %.2f m up" % [i, k, sp,
						(doll.bodies[k] as Node3D).global_position.y - at.y])
				fastest = maxf(fastest, sp)
				if k in ["pelvis", "torso"]:
					rise = maxf(rise, (doll.bodies[k] as Node3D).global_position.y - float(y0[k]))
		gap = maxf(gap, doll.him.amiss().x)
	var moved: Vector3 = (doll.bodies["torso"] as Node3D).global_position - p0
	moved.y = 0.0
	print("[doll] body rose %.2f m; fastest limb %.1f m/s; widest a joint opened %.3f m; chest went %.2f m, %.0f deg off the line of the shot" % [
		rise, fastest, gap, moved.length(), rad_to_deg(moved.angle_to(shot_dir))])
	var lie: Vector3 = (doll.bodies["pelvis"] as Node3D).global_position if doll.bodies.has("pelvis") else at
	await _rig_photo(lie + Vector3(1.8, 3.2, 1.8), lie, "doll_down")
	var dressed := 0
	var boxes := 0
	for k in doll.bodies:
		var b: Node = doll.bodies[k]
		if b.get_node_or_null("M") != null:
			boxes += 1
		elif b.find_children("*", "MeshInstance3D", true, false).size() > 0:
			dressed += 1
	if doll._sk != null:
		dressed = doll.bodies.size()     # (one skin over all of them)
	if doll._far != null:
		# looked at from further off than that he is one mesh, on all of them at once
		var on: Node3D = doll._far._mi
		if on.is_visible_in_tree() and on.global_position.distance_to((doll.bodies["pelvis"] as Node3D).global_position) < 0.05:
			dressed = doll.bodies.size()
	print("[doll] %d limbs drawn as him%s, %d as plain boxes; missing %s" % [dressed,
		" (as one, from far off)" if doll._far != null else "", boxes, str(doll.lost)])
	print("[doll] RESULT: %s" % ("ok" if boxes == 0 and dressed == doll.bodies.size()
		and worst < 0.02 and rise < 0.1 and fastest < 7.0 and gap < 0.04 else "FAILED"))
	world.get_tree().quit()
#endregion


#region --hitboxtest
## Rounds hit a man where he is drawn. Lines are aimed at the middle of every
## part of every soldier's figure, from several sides, while the fight goes
## on; each is asked of the old upright column and of the drawn limbs. And
## lines aimed a hand's width clear of him have to miss.
##   --preset=cqb:foot --hitboxtest
var _hitbox_test := false

func tick_hitbox_test() -> void:
	if not _hitbox_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_hitbox_test = false
	_run_hitbox_test()

func _run_hitbox_test() -> void:
	for i in 900:
		await world.get_tree().physics_frame
	var old_hit := 0
	var new_hit := 0
	var lines := 0
	var clear_hit := 0
	var clear_lines := 0
	var by_part := {}
	for sd in world.cqb.soldiers:
		if not is_instance_valid(sd) or not (sd as Soldier).alive:
			continue
		var man: Soldier = sd
		var fig: Pilot = man.body
		for mi in fig.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			if not m.is_visible_in_tree() or fig.weapon_mount.is_ancestor_of(m):
				continue
			var part: String = String(m.get_parent().name)
			var c: Vector3 = m.global_transform * m.get_aabb().get_center()
			for a in 4:
				var dir := Vector3(cos(a * TAU / 4.0 + 0.3), 0.05, sin(a * TAU / 4.0 + 0.3)).normalized()
				var from: Vector3 = c - dir * 30.0
				var to: Vector3 = c + dir * 2.0
				lines += 1
				var o: Vector2 = Firearm.body_hit(man.global_position, man.crouching, from, to)
				var n: Vector2 = fig.bullet_hit(from, to)
				if o.x > 0.0:
					old_hit += 1
				if n.x > 0.0:
					new_hit += 1
				var e: Array = by_part.get(part, [0, 0, 0])
				e[0] += 1
				e[1] += 1 if o.x > 0.0 else 0
				e[2] += 1 if n.x > 0.0 else 0
				by_part[part] = e
		# clear of him: a line past his chest 45 cm to the side
		var chest: Vector3 = fig.torso.to_global(Vector3(0, 0.25, 0))
		for a in 4:
			var dir2 := Vector3(cos(a * TAU / 4.0), 0.0, sin(a * TAU / 4.0))
			var side := dir2.cross(Vector3.UP).normalized() * 0.45
			clear_lines += 1
			if fig.bullet_hit(chest + side - dir2 * 30.0, chest + side + dir2 * 2.0).x > 0.0:
				clear_hit += 1
	for part in by_part:
		var e: Array = by_part[part]
		print("[hitbox] %-9s %4d lines: column %3d%%, drawn limbs %3d%%" % [part, e[0],
			int(100.0 * e[1] / maxf(e[0], 1.0)), int(100.0 * e[2] / maxf(e[0], 1.0))])
	print("[hitbox] %d lines at drawn parts: column %d%%, drawn limbs %d%%; %d of %d lines 45 cm clear of the chest hit" % [
		lines, int(100.0 * old_hit / maxf(lines, 1.0)), int(100.0 * new_hit / maxf(lines, 1.0)), clear_hit, clear_lines])
	print("[hitbox] RESULT: %s" % ("ok" if lines > 0 and new_hit >= lines * 0.9 and clear_hit == 0 else "FAILED"))
	world.get_tree().quit()
#endregion


#region --floorstest
## The floors above the street: every opened building with stairs has them
## built; a man on foot walks up them to the top floor and down again; the
## lift carries him up and he walks out of it; a soldier sent to a window on
## an upper floor gets there by the stairs. --preset=cqb:foot --cqbtown=1
## --floorstest (--floorshot=DIR, windowed: pictures of the streets and from
## a window)
var _fl_test := false
var _fl_shot := ""
var _fl_sh: BuildingShell = null
var _fl_bench_only := false

## What a man walking and a round flying cost against the town's obstacle
## field: `Obstacles.blocks` at the feet of men in the streets and the
## buildings, and `segment` along lines of sight at chest height.
func _fl_bench() -> void:
	var ts: TownSet = null
	for t in TownSet.live:
		ts = t
	if ts == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pts: Array = []
	for i in 3000:
		var x: float = ts.centre.x + rng.randf_range(-110.0, 110.0)
		var z: float = ts.centre.y + rng.randf_range(-110.0, 110.0)
		var y: float = Sim.height_at(x, z) + (rng.randf_range(0.0, 14.0) if i % 3 == 0 else 0.1)
		pts.append(Vector3(x, y, z))
	var t0: int = Time.get_ticks_usec()
	var hits := 0
	for p in pts:
		if Obstacles.blocks(p, 0.36) >= 0:
			hits += 1
	var t1: int = Time.get_ticks_usec()
	var segs := 0
	for i in 600:
		var a: Vector3 = pts[i]
		var dir := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		var b: Vector3 = a + dir * rng.randf_range(20.0, 120.0)
		if Obstacles.segment(a + Vector3(0, 1.4, 0), b + Vector3(0, 1.4, 0)) < 1.0:
			segs += 1
	var t2: int = Time.get_ticks_usec()
	var filed: Vector3i = Obstacles.filed()
	print("[floors] bench: blocks %.2f us each (%d of 3000 blocked), segment %.1f us each (%d of 600 stopped); %d squares, %.0f boxes in one on average, %d at most" % [
		float(t1 - t0) / 3000.0, hits, float(t2 - t1) / 600.0, segs, filed.x,
		float(filed.y) / maxf(1.0, float(filed.x)), filed.z])

#region --lobtest
## Smoke, fire, and the AI's own grenades (`Grenade`, `Soldier`): smoke hides what is
## behind it and clears again; an incendiary burns who stands in it; a man who knows
## where somebody is and cannot see him puts one over the wall; and a man with one at
## his feet runs from it.
## --preset=cqb:foot --cqbtown=1 --lobtest
var _lb_test := false

func tick_lob_test() -> void:
	if not _lb_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_lb_test = false
	_run_lob_test()

func _lb_wait(secs: float) -> void:
	await world.get_tree().create_timer(secs, true, true).timeout

func _run_lob_test() -> void:
	var bad: Array = []
	var cq: CqbMatch = world.cqb
	var w: Walker = world.walker
	w.health = 1.0e6
	var foe: Soldier = null
	for sd in cq.soldiers.duplicate():
		if foe == null and (sd as Soldier).team == 1:
			foe = sd
		else:
			cq.forget_ghost(sd)
			(sd as Soldier).queue_free()
	foe.set_process(false)
	await _lb_wait(0.5)
	# a clear stretch of street: from here to there
	var here := Vector3.INF
	var there := Vector3.INF
	for k in 72:
		var a: float = TAU * float(k) / 72.0
		var p: Vector3 = cq.free_near(w.global_position + Vector3(sin(a), 0.0, cos(a)) * 24.0)
		if p != Vector3.INF and p.distance_to(w.global_position) > 20.0 \
				and Firearm.can_see(w.global_position + Vector3(0, 0.5, 0), p + Vector3(0, 0.5, 0)) \
				and Firearm.can_see(w.global_position + Vector3(0, 1.6, 0), p + Vector3(0, 1.6, 0)):
			here = w.global_position
			there = p
			break
	if here == Vector3.INF:
		print("[lob] RESULT: SKIPPED -- no clear stretch of street here")
		world.get_tree().quit()
		return
	# ---- smoke half way
	var eye: Vector3 = here + Vector3(0, 1.6, 0)
	var chest: Vector3 = there + Vector3(0, 1.1, 0)
	var way: Vector3 = Grenade.arc(eye, here.lerp(there, 0.5), 19.0)
	Grenade.throw(world, w, 0, "smoke", eye, way)
	await _lb_wait(7.0)
	var hid: bool = not Firearm.can_see(eye, chest)
	var thick: float = SmokeScreen.thick_at(here.lerp(there, 0.5) + Vector3(0, 1.4, 0))
	await _lb_wait(SmokePall.SPAN)
	var clear: bool = Firearm.can_see(eye, chest)
	print("[lob] smoke at %.0f m: hides what is behind it %s, in the middle of it the view is %.0f %% smoke, clear again after %.0f s %s" % [
		here.distance_to(there) * 0.5, str(hid), thick * 100.0, SmokePall.SPAN, str(clear)])
	if not hid or not clear or thick < 0.8:
		bad.append("smoke")
	# ---- fire under him
	foe.global_position = there
	foe.health = 100.0
	Sim._hit_tick = -1
	Grenade.throw(world, w, 0, "fire", eye, Grenade.arc(eye, there, 19.0))
	var burnt := 0.0
	for k in 80:
		await _lb_wait(0.1)
		if not is_instance_valid(foe) or not foe.alive:
			break
		burnt = 100.0 - foe.health
	print("[lob] an incendiary at his feet: %s" % ("he is dead" if not is_instance_valid(foe) or not foe.alive
		else "%.0f of his health gone" % burnt))
	if is_instance_valid(foe) and foe.alive and burnt < 20.0:
		bad.append("fire")
	# ---- one over the wall: he knows where the player is, and there is something between
	var men: Array = []
	for t in 2:
		cq._spawn(1, t)
	await _lb_wait(0.2)
	for sd in cq.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).team == 1 and (sd as Soldier).alive:
			men.append(sd)
	var thrower: Soldier = men[0]
	var threw := false
	var lay := INF
	var tried := 0
	var places: Array = _lb_places(cq, here)
	# (and somewhere else again if he sees him after all and shoots instead)
	for place: Array in places.slice(0, 5):
		if not is_instance_valid(thrower) or not thrower.alive:
			break
		here = place[0]
		tried += 1
		w.global_position = here
		w.vel = Vector3.ZERO
		# the other one out of the way: nobody throws at where one of his own is
		(men[1] as Soldier).global_position = cq.free_near(here + (here - (place[1] as Vector3)).normalized() * 40.0)
		thrower.global_position = place[1]
		thrower.state = Soldier.HUNT
		thrower.target = null
		thrower._seen_at = here
		thrower._seen_t = 0.6
		cq._next_throw[1] = {"frag": 0.0}
		for k in 90:
			await _lb_wait(0.05)
			for g in world.get_tree().get_nodes_in_group(&"grenades"):
				threw = true
				lay = (g as Grenade).global_position.distance_to(here)
		if threw:
			break
	print("[lob] a man he knows of and cannot see: %s" % (
		"threw one at him from the place %d of %d, which went off %.1f m from him" % [tried, places.size(), lay] if threw
		else "threw NOTHING from %d places" % tried))
	if tried == 0:
		bad.append("nowhere to throw from")
	elif not threw or lay > Grenade.RADIUS:
		bad.append("he did not throw")
	# ---- one at his feet
	var runner: Soldier = men[1]
	runner.global_position = there
	runner.skill = 3.0
	runner.target = null
	await _lb_wait(0.3)
	var g2 := Grenade.new()
	g2.team = 0
	world.add_child(g2)
	g2.global_position = runner.global_position + Vector3(1.0, 0.1, 0.0)
	var at: Vector3 = g2.global_position
	var off := 0.0
	for k in 27:
		await _lb_wait(0.1)
		if is_instance_valid(runner):
			off = runner.global_position.distance_to(at)
	print("[lob] one at his feet: %.1f m from it as it goes off" % off)
	if off < 4.0:
		bad.append("he did not run")
	print("[lob] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

## Where a man could throw one over something at another he cannot see any of: pairs of
## [where the one it is thrown at stands, where he does], looked for round `from` and then
## further and further off, for the middle of a crossroads has nothing to hide behind.
func _lb_places(cq: CqbMatch, from: Vector3) -> Array:
	var out: Array = []
	for step in 60:
		var turn: float = float(step) * 2.4
		var at: Vector3 = from if step == 0 else cq.free_near(
			from + Vector3(sin(turn), 0.0, cos(turn)) * 7.0 * sqrt(float(step)))
		if at == Vector3.INF:
			continue
		for k in 48:
			var a: float = TAU * float(k) / 48.0
			var p: Vector3 = cq.free_near(at + Vector3(sin(a), 0.0, cos(a)) * (15.0 + 4.0 * float(k % 4)))
			var gap: float = p.distance_to(at) if p != Vector3.INF else 0.0
			if gap < Soldier.FRAG_NEAR + 2.0 or gap > Soldier.FRAG_FAR - 4.0:
				continue
			var eye: Vector3 = p + Vector3(0, 1.6, 0)
			if Firearm.can_see(eye, at + Vector3(0, 1.1, 0)) or Firearm.can_see(eye, at + Vector3(0, 1.7, 0)) \
					or Grenade.arc(p + Vector3(0, 1.75, 0), at, Soldier.THROW_FAST) == Vector3.ZERO:
				continue
			out.append([at, p])
			break
		if out.size() >= 5:
			break
	return out
#endregion

#region --javelintest
## A man's missile for armour, and what armour has against it (`TankKiller`, `TankSmoke`):
## it locks, goes down through the roof or straight into the side as it is set, and misses
## a tank that has put its smoke up; the two corner panels of a vehicle, each with its own
## key (`DriverPanels`); the radar of one that shoots at aircraft (`TankRadar`); and a kit
## kept before there was a Javelin.
## --preset=free:f16 --javelintest
var _jv_test := false

func tick_javelin_test() -> void:
	if not _jv_test or world.booting or not is_instance_valid(world.player):
		return
	_jv_test = false
	_run_javelin_test()

func _jv_put(kind: String, at: Vector3, yaw: float, side: int) -> Tank:
	var t := Tank.new()
	t.setup(side, kind)
	world.add_child(t)
	t.global_transform = Tank.ground_pose(at, yaw, t.rest_height())
	t.dismount_requested.connect(world.crew.leave_tank)
	t.reset_physics_interpolation()
	return t

## Somewhere `r` from `from` that can be seen from there, and not where the last was: what
## is left of one tank is in the way of the next.
var _jv_way := 0

func _jv_open(from: Vector3, r: float) -> Vector3:
	for k in 72:
		_jv_way += 1
		var a: float = TAU * float(_jv_way) / 72.0
		var p: Vector3 = from + Vector3(sin(a), 0.0, cos(a)) * r
		p.y = Sim.height_at(p.x, p.z)
		if Firearm.can_see(from, p + Vector3(0, 1.6, 0)) and Sim.line_of_sight(from, p + Vector3(0, 1.6, 0)):
			_jv_way += 3
			return p
	return Vector3.INF

## The sights held on it until it is locked, for so long at most: how long that took.
func _jv_lock(t: Tank, most: float) -> float:
	var w: Walker = world.walker
	w.hold_ads = true
	for k in roundi(most * Engine.physics_ticks_per_second):
		var to: Vector3 = t.global_position + Vector3(0, 1.4, 0) - w.cam.global_position
		w.yaw = atan2(-to.x, -to.z)
		w.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		await world.get_tree().physics_frame
		if w.lock_target == t and w.lock_t >= w.lock_time():
			return float(k) / Engine.physics_ticks_per_second
	return INF

## Pulled, with one in the tube. What it took off the tank.
func _jv_fire(t: Tank, smoke_after := -1.0) -> float:
	var had: float = t.health
	Input.action_press(&"foot_fire")
	for k in 4:
		await world.get_tree().physics_frame
	Input.action_release(&"foot_fire")
	if smoke_after >= 0.0:
		await _lb_wait(smoke_after)
		t.smoke.pop()
	await _lb_wait(7.5)
	world.walker.ammo = 1
	world.walker.reloading = 0.0
	return had - t.health

func _jv_key(k: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	world.controls.shell_input(e)

func _run_javelin_test() -> void:
	var bad: Array = []
	if world.boarding:
		world.crew.end_boarding()
	var home: Vector3 = world.player.global_position + Vector3(0, 0, -160.0)
	home.y = Sim.height_at(home.x, home.z)
	world.crew.spawn_walker(home)
	# (out of the seat: the aeroplane he left would have taken the T key)
	world.player.active = false
	await _lb_wait(1.0)
	var w: Walker = world.walker
	w.health = 1.0e6
	w.apply_class(Firearm.CLASSES[-1])
	w._take_up(Firearm.index_of("javelin"), false)
	await _lb_wait(0.5)
	var at: Vector3 = _jv_open(w.cam.global_position, 520.0)
	if at == Vector3.INF:
		print("[javelin] RESULT: SKIPPED -- nowhere open to put a tank")
		world.get_tree().quit()
		return
	# over the top, at one with nothing to throw
	var t: Tank = _jv_put("m1a2", at, 0.6, 1)
	t.smoke.fitted = false
	await _lb_wait(0.4)
	var took: float = await _jv_lock(t, 6.0)
	var hurt: float = await _jv_fire(t)
	print("[javelin] top attack: locked after %.1f s, took %.0f of 300" % [took, hurt])
	if took > w.lock_time() + 0.6 or hurt < 300.0:
		bad.append("top attack")
	t.queue_free()
	# straight in
	t = _jv_put("m1a2", _jv_open(w.cam.global_position, 520.0), 0.6, 1)
	t.smoke.fitted = false
	Sim._taps[&"fire_mode"] = Time.get_ticks_msec()
	await _lb_wait(0.4)
	took = await _jv_lock(t, 6.0)
	hurt = await _jv_fire(t)
	print("[javelin] direct (%s): locked after %.1f s, took %.0f" % [w.mode_now(), took, hurt])
	if w.mode_now() != "direct" or hurt < 150.0 or hurt >= 300.0:
		bad.append("direct")
	# the same tank, with its smoke; both ways
	for way: String in ["direct", "top"]:
		t.health = 300.0
		t.smoke.fitted = true
		t.smoke.loaded = 2
		if w.mode_now() != way:
			Sim._taps[&"fire_mode"] = Time.get_ticks_msec()
		await _jv_lock(t, 40.0)
		hurt = await _jv_fire(t, 0.8)
		print("[javelin] %s, into its smoke: took %.0f, %d salvo left" % [w.mode_now(), hurt, t.smoke.loaded])
		if hurt > 60.0 or t.smoke.loaded != 1:
			bad.append("smoke against " + way)
		if way == "direct":
			var blind: float = await _jv_lock(t, 2.6)
			print("[javelin] looked at through that: %s" % ("no lock" if blind == INF else "locked"))
			if blind != INF:
				bad.append("locked through smoke")
	t.queue_free()
	# the panels: each key its own corner, in a car, a tank and one with a radar
	var kept: Dictionary = Sim.driver_panels.duplicate(true)
	var car := ""
	for id: String in VehicleSpec.KINDS:
		if car == "" and VehicleSpec.KINDS[id].get("civil", false):
			car = id
	for id: String in [car, "m1a2", "gepard"]:
		Sim.driver_panels.clear()
		var v: Tank = _jv_put(id, home + Vector3(12, 0, 0), 0.0, 0)
		await _lb_wait(0.2)
		world.crew.board(v)
		await _lb_wait(0.4)
		var was: Array = [DriverPanels.shown(v, 0), DriverPanels.shown(v, 1)]
		_jv_key(KEY_BRACKETRIGHT)
		var right: Array = [DriverPanels.shown(v, 0), DriverPanels.shown(v, 1)]
		_jv_key(KEY_BRACKETLEFT)
		var left: Array = [DriverPanels.shown(v, 0), DriverPanels.shown(v, 1)]
		print("[javelin] panels of the %s: %s, ] %s, [ %s" % [id, was, right, left])
		if right[0] != was[0] or right[1] == was[1] or left[0] == right[0] or left[1] != right[1]:
			bad.append("the panels of the %s" % id)
		if id == "gepard":
			await _jv_radar(v, bad)
		world.crew.leave_tank()
		await _lb_wait(0.3)
		v.queue_free()
	Sim.driver_panels = kept
	# what somebody carried in the zombies before there was one of these
	var kit := {"slots": [0], "slot": 0, "rounds": [], "spare": [], "health": 90.0}
	for i in Firearm.KIT.size() - 1:
		kit["rounds"].append(i)
		kit["spare"].append(i)
	var land := ZombieLand.new()
	if not land._kit_ok(kit) or kit["rounds"].size() != Firearm.KIT.size() or kit["rounds"][3] != 3 \
			or kit["spare"][-1] != 0:
		bad.append("an older kit")
	land.free()
	print("[javelin] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

## Two of theirs up: it follows one, and T the other.
func _jv_radar(v: Tank, bad: Array) -> void:
	for p: Vector3 in [Vector3(-900, 650, -2600), Vector3(2200, 900, -2500)]:
		var foe := AIPlane.new()
		foe.setup("f16" if p.x < 0.0 else "c130")
		foe.team = 1
		foe.role = "transport"
		var way := Vector3(1.0 if p.x < 0.0 else -1.0, 0.0, 0.0)
		foe.route = PackedVector3Array([v.global_position + p + way * 30000.0])
		world.add_child(foe)
		foe.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), v.global_position + p)
		foe.linear_velocity = way * 150.0
		foe.reset_physics_interpolation()
	await _lb_wait(1.5)
	var one: Node3D = v.radar.mark
	Sim._taps[&"cycle_target"] = Time.get_ticks_msec()
	await _lb_wait(0.4)
	var two: Node3D = v.radar.mark
	print("[javelin] radar: following %s, T: %s, of %d" % [Sim.label_of(one) if one != null else "nothing",
		Sim.label_of(two) if two != null else "nothing", v.radar.contacts().size()])
	if one == null or two == null or one == two:
		bad.append("the radar")
#endregion

#region --aitest
## How a man of the AI fights: somebody he knows of behind a wall he comes round to and
## shoots, and puts nothing into the wall; with three in plain view he stays on one; with
## an empty rifle he uses his pistol, and with nothing left for the rifle fetches another
## off the ground; and a sentry gun and a dog of the other side's he can shoot like
## anything else.
## --preset=cqb:foot --cqbtown=1 --aitest
var _ai_test := false
## His rounds: [all of them, those with something between his barrel and his mark, those
## from a hand gun].
var _ai_shots := [0, 0, 0]

func tick_ai_test() -> void:
	if not _ai_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_ai_test = false
	_run_ai_test()

func _ai_watch(who: Soldier) -> void:
	_ai_shots = [0, 0, 0]
	Effects.round_watch = func(shot: Node3D, by: Node) -> void:
		if by != who or not is_instance_valid(who):
			return
		_ai_shots[0] += 1
		if who.state == Soldier.FIGHT and Furnish.segment(shot.global_position, who._mark()) < 1.0:
			_ai_shots[1] += 1
		if who.gun.get("hand", false):
			_ai_shots[2] += 1

## A man of the other side who stands there and takes it.
func _ai_dummy(cq: CqbMatch, at: Vector3, side := 1) -> Soldier:
	cq._spawn(side, 0)
	var d: Soldier = cq.soldiers.back()
	d.global_position = at
	d.health = 1.0e6
	d.set_process(false)
	return d

func _ai_gone(cq: CqbMatch, who: Node) -> void:
	if who is Soldier:
		cq.forget_ghost(who)
	who.queue_free()

## Places in plain view of a man at `from`, one in each of eight ways round him at most.
func _ai_open(cq: CqbMatch, from: Vector3, near: float, far: float) -> Array:
	var out: Array = []
	for w8 in 8:
		for k in 12:
			var a: float = TAU * (float(w8) + float(k % 4) * 0.25) / 8.0
			var p: Vector3 = cq.free_near(from + Vector3(sin(a), 0.0, cos(a)) * lerpf(near, far, float(k) / 11.0))
			if p == Vector3.INF or p.distance_to(from) < near * 0.8 or p.distance_to(from) > far * 1.2:
				continue
			if Firearm.can_see(from + Vector3(0, 1.6, 0), p + Vector3(0, 0.4, 0)) \
					and Firearm.can_see(from + Vector3(0, 1.1, 0), p + Vector3(0, 1.1, 0)):
				out.append(p)
				break
	return out

## The rifle in his hands and everything full, stood at `at` with his eyes open and nobody
## in mind.
func _ai_fresh(man: Soldier, at: Vector3) -> void:
	if man.side_out:
		man._swap()
	man.rearm()
	man.global_position = at
	man.health = 100.0
	man._let_him_go()
	man.state = Soldier.ROAM
	man._goal = Vector3.INF
	man._seen_t = 99.0
	man._alert = 8.0

func _run_ai_test() -> void:
	var bad: Array = []
	var cq: CqbMatch = world.cqb
	(world.walker as Walker).health = 1.0e6
	cq.set_away(true)
	cq.set_physics_process(false)
	for sd in cq.soldiers.duplicate():
		_ai_gone(cq, sd)
	await _lb_wait(0.3)
	cq._spawn(0, 1)
	var man: Soldier = cq.soldiers.back()
	man.skill = 1.2
	# ---- behind something
	var came := 0
	var fired := 0
	var blocked := 0
	var places: Array = _lb_places(cq, Vector3(cq.centre.x, 0.0, cq.centre.y))
	for place: Array in places.slice(0, 3):
		var foe: Soldier = _ai_dummy(cq, place[0])
		man.global_position = place[1]
		man.health = 100.0
		man.rearm()
		man.frags = 0
		man.target = null
		man.state = Soldier.HUNT
		man._goal = Vector3.INF
		man._hunt_at = Vector3.INF
		man._seen_at = place[0]
		man._seen_t = 0.3
		_ai_watch(man)
		var t := 0.0
		while t < 25.0 and foe.health > 1.0e6 - 60.0:
			await _lb_wait(0.1)
			t += 0.1
		print("[ai] somebody behind something %.0f m off: %s after %.1f s; %d rounds, %d of them with something in the way" % [
			(place[0] as Vector3).distance_to(place[1]), "hit" if t < 25.0 else "NOT hit", t, _ai_shots[0], _ai_shots[1]])
		came += 1 if t < 25.0 else 0
		fired += int(_ai_shots[0])
		blocked += int(_ai_shots[1])
		_ai_gone(cq, foe)
		await _lb_wait(0.2)
	if places.is_empty() or came < mini(places.size(), 3) - 1:
		bad.append("he does not come round to where he can shoot")
	if blocked * 20 > fired:
		bad.append("%d of %d rounds at something in the way" % [blocked, fired])
	# ---- three of them, and he stays on one
	var here: Vector3 = Vector3.INF
	var open: Array = []
	for step in 80:
		var p: Vector3 = cq.free_near(Vector3(cq.centre.x, 0.0, cq.centre.y)
			+ Vector3(sin(step * 2.4), 0.0, cos(step * 2.4)) * 8.0 * sqrt(float(step)))
		if p == Vector3.INF:
			continue
		var o: Array = _ai_open(cq, p, 14.0, 24.0)
		if o.size() > open.size():
			open = o
			here = p
		if open.size() >= 3:
			break
	if open.size() < 3:
		print("[ai] RESULT: SKIPPED -- nowhere open enough")
		world.get_tree().quit()
		return
	var three: Array = []
	for k in 3:
		three.append(_ai_dummy(cq, open[k]))
	_ai_fresh(man, here)
	_ai_watch(man)
	var on: Node3D = null
	var turned := 0
	var with_one := 0.0
	for k in 80:
		await _lb_wait(0.1)
		if man.target != null:
			with_one += 0.1
			turned += 1 if on != null and man.target != on else 0
			on = man.target
	print("[ai] three in plain view for 8 s: on one of them for %.1f s, turned to another %d times, %d rounds" % [
		with_one, turned, _ai_shots[0]])
	if turned > 3 or with_one < 5.0 or _ai_shots[0] < 5:
		bad.append("he does not stay on one")
	for sd in three.slice(1):
		_ai_gone(cq, sd)
	# ---- nothing in the rifle, and somebody there
	var one: Soldier = three[0]
	_ai_fresh(man, here)
	man._rounds = 0
	man._spare = 0
	_ai_watch(man)
	await _lb_wait(6.0)
	print("[ai] rifle empty, somebody %.0f m off: %s, %d rounds from it" % [here.distance_to(open[0]),
		"his pistol out" if man.side_out else "STILL holding the rifle", _ai_shots[2]])
	if not man.side_out or _ai_shots[2] < 3:
		bad.append("he does not use his pistol")
	# ---- that empty too, and rounds for the rifle after all
	_ai_fresh(man, here)
	man._swap()
	man._rounds = 0
	man._spare = 0
	_ai_watch(man)
	await _lb_wait(6.0)
	print("[ai] pistol empty, somebody %.0f m off: %s, %d rounds from the rifle" % [here.distance_to(open[0]),
		"STILL holding the pistol" if man.side_out else "his rifle up again", _ai_shots[0] - _ai_shots[2]])
	if man.side_out or _ai_shots[0] - _ai_shots[2] < 3:
		bad.append("he does not go back to his rifle")
	# ---- and a rifle on the ground
	_ai_gone(cq, one)
	await _lb_wait(0.2)
	_ai_fresh(man, here)
	man._rounds = 0
	man._spare = 0
	Firearm.drop(world, "dmr", 10, open[1])
	var got := 0.0
	while got < 20.0 and man.kit != "dmr":
		await _lb_wait(0.1)
		got += 0.1
	print("[ai] a rifle on the ground %.0f m off: %s after %.1f s, with %d rounds for it" % [here.distance_to(open[1]),
		"his" if man.kit == "dmr" else "NOT taken", got, man._rounds + man._spare])
	await _lb_wait(0.5)
	if man.kit != "dmr" or man.side_out or String(man.body.gun["id"]) != "dmr":
		bad.append("he does not pick up a rifle")
	# ---- a sentry gun, and a dog
	for which in ["sentry", "dog"]:
		var it: Node3D = SentryTurret.new()
		if which == "dog":
			it.free()
			it = AttackDog.new()
		it.set("team", 1)
		it.set("arena", cq)
		world.add_child(it)
		it.global_position = open[2]
		it.set_physics_process(false)
		_ai_fresh(man, here)
		var t2 := 0.0
		while t2 < 20.0 and bool(it.call("is_alive")):
			await _lb_wait(0.1)
			t2 += 0.1
		print("[ai] a %s of theirs %.0f m off: %s after %.1f s" % [which, here.distance_to(open[2]),
			"done for" if not is_instance_valid(it) or not bool(it.call("is_alive")) else "STILL THERE", t2])
		if is_instance_valid(it) and bool(it.call("is_alive")):
			bad.append("a %s cannot be shot" % which)
		if is_instance_valid(it):
			it.queue_free()
	print("[ai] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --flaretest
## A flare: up out of his hand, eighty metres or so, hanging there and sinking; never more than two of
## them alight; one of the AI sending one up at night and not by day; and all of them out in the end.
## --preset=cqb:foot --cqbtown=1 --flaretest
var _flare_test := false

func tick_flare_test() -> void:
	if _flare_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_flare_test = false
		_run_flare_test()

func _run_flare_test() -> void:
	var bad: Array = []
	var cq: CqbMatch = world.cqb
	var w: Walker = world.walker
	cq.set_away(true)
	cq.set_physics_process(false)
	cq._plan_t = {0: 1.0e9, 1: 1.0e9}
	cq.plan = {0: "hold", 1: "hold"}
	for sd in cq.soldiers.duplicate():
		_ai_gone(cq, sd)
	world.weather.time_of_day = 23.5
	w.lob = "flare"
	w.lobs = 3
	# (once the match has settled: a tap is good for a quarter of a second, and its first frames are longer)
	await _lb_wait(1.0)
	Sim._taps[&"flashbang"] = Time.get_ticks_msec()
	var took: float = await _eq_until(6.0, func() -> bool: return FlareLight.burning.size() == 1)
	if took < 0.0:
		bad.append("his flare never lit")
	else:
		var one: FlareLight = FlareLight.burning[0]
		var up: float = one.global_position.y - w.global_position.y
		await _lb_wait(5.0)
		var sunk: float = up - (one.global_position.y - w.global_position.y)
		print("[flare] alight %.1f s after the key, %.0f m up, %.0f m to the side; %.1f m lower five seconds later; %d left" % [
			took, up, Vector2(one.global_position.x - w.global_position.x, one.global_position.z - w.global_position.z).length(),
			sunk, w.lobs])
		if up < 55.0 or up > 95.0 or sunk < 5.0 or sunk > 12.0 or w.lobs != 2:
			bad.append("%.0f m up, %.1f m sunk, %d left" % [up, sunk, w.lobs])
	# three more at once: the two that have burnt longest go out for them
	for i in 3:
		FlareLight.hang(world, w.global_position + Vector3(20.0 * float(i), 60.0, 0.0))
	await _lb_wait(2.0)
	if FlareLight.burning.size() != 2:
		bad.append("%d alight at once" % FlareLight.burning.size())
	# one of theirs, who has just lost sight of him
	var spots: Array = _ai_open(cq, w.global_position, 14.0, 30.0)
	var man: Soldier = _ai_dummy(cq, spots[0], 1)
	man.set_process(true)
	for night: float in [0.0, 1.0]:
		StreetLamps.night = night
		man._seen_t = 1.0
		man._seen_at = w.global_position
		cq._next_throw[1].erase("flare")
		cq._clock = maxf(cq._clock, 10.0)
		var sent: bool = man._send_one_up()
		if sent != (night > 0.5):
			bad.append("one of the AI %s a flare with the night at %.0f" % ["sent up" if sent else "did not send up", night])
	var ids: Array = FlareLight.burning.map(func(f: FlareLight) -> int: return f.get_instance_id())
	took = await _eq_until(6.0, func() -> bool:
		return FlareLight.burning.any(func(f: FlareLight) -> bool: return not ids.has(f.get_instance_id())))
	print("[flare] one of theirs had his alight after %.1f s" % took)
	if took < 0.0:
		bad.append("the man's own never lit")
	_ai_gone(cq, man)
	took = await _eq_until(FlareLight.LASTS + 6.0, func() -> bool: return FlareLight.burning.is_empty())
	print("[flare] all of them out after another %.0f s" % took)
	if took < 0.0:
		bad.append("%d still alight" % FlareLight.burning.size())
	print("[flare] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion


#region --recordtest
## The service record: his rounds and which of them hit, a kill and from how far, a death and by whom,
## the end of a match, what is kept and read again, a match that was left, a file with rubbish in it,
## and the wiping of it all. (Into a file of its own.)
## --preset=cqb:foot --cqbtown=1 --recordtest
var _record_test := false

func tick_record_test() -> void:
	if _record_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_record_test = false
		_run_record_test()

func _run_record_test() -> void:
	const KEPT := "user://record_test.json"
	var bad: Array = []
	var cq: CqbMatch = world.cqb
	var w: Walker = world.walker
	var b: ServiceRecord = ServiceRecord.book
	b.load_from(KEPT)
	b.wipe()
	cq.set_away(true)
	cq.set_physics_process(false)
	cq._plan_t = {0: 1.0e9, 1: 1.0e9}
	for sd in cq.soldiers.duplicate():
		_ai_gone(cq, sd)
	ServiceRecord.begin("cqb")

	# --- his own trigger, at one of theirs who stands still for it
	var spots: Array = _ai_open(cq, w.global_position, 9.0, 16.0)
	var foe: Soldier = _ai_dummy(cq, spots[0], 1)
	foe.health = 100.0
	await _lb_wait(0.4)
	var gun: String = String(w.gun_spec()["id"])
	var far: float = w.global_position.distance_to(foe.global_position)
	w.hold_ads = true
	for i in 60:
		if not is_instance_valid(foe) or not foe.is_alive():
			break
		var to: Vector3 = (Soldier.chest_of(foe) - w._aim_xf.origin).normalized()
		w.yaw = atan2(-to.x, -to.z)
		w.pitch = asin(to.y)
		if i == 5:
			Input.action_press(&"foot_fire")
		await _lb_wait(0.05)
	Input.action_release(&"foot_fire")
	w.hold_ads = false
	await _lb_wait(0.3)
	var now: Dictionary = b.now
	print("[record] %s at %.1f m: %d rounds, %d hit, %d killed, from %.1f m" % [
		gun, far, now["shots"], now["hits"], now["kills"], now["far"]])
	if now["kills"] != 1 or now["shots"] < 1 or now["hits"] < 1 or now["hits"] > now["shots"]:
		bad.append("what he fired: %d rounds, %d hit, %d killed" % [now["shots"], now["hits"], now["kills"]])
	if absf(float(now["far"]) - far) > 1.5:
		bad.append("a kill at %.1f m is down as %.1f" % [far, now["far"]])
	if not now["guns"].has(gun) or now["guns"][gun]["kills"] != 1:
		bad.append("the kill is not down to the %s: %s" % [gun, now["guns"]])

	# --- killed, and by whom
	var other: Soldier = _ai_dummy(cq, spots[1], 1)
	var whom: String = other.callsign
	w.take_hit(900.0, other)
	await _lb_wait(0.4)
	if now["deaths"] != 1 or int(now["by"].get(whom, 0)) != 1:
		bad.append("his death: %d, by %s" % [now["deaths"], now["by"]])

	# --- lines as they come from another machine: nobody says with what, a vehicle, an aircraft
	Sim.kill("YOU", 0, "Runner", 1, "", false)
	Sim.kill("YOU", 0, String(VehicleSpec.KINDS["t90"]["name"]), 1, "law|boom", false)
	Sim.kill("YOU", 0, "aircraft", 1, "stinger|boom", false)
	if now["kills"] != 4 or now["hulls"] != 1 or now["planes"] != 1 or now["guns"].has("") \
			or now["guns"].get("stinger", {}).get("kills", 0) != 1:
		bad.append("told from elsewhere: %d killed, %d vehicles, %d aircraft, by %s" % [
			now["kills"], now["hulls"], now["planes"], now["guns"].keys()])

	# --- the end of it
	cq.mode._end(true, "THE TEST SAYS SO")
	await _lb_wait(0.3)
	print("[record] the report: ", b.report())
	if b.all["matches"] != 1 or b.all["won"] != 1 or b.all["kills"] != 4 or b.all["deaths"] != 1:
		bad.append("added up: %s" % b.all)
	ServiceRecord.begin("cqb")
	ServiceRecord.shot("carbine")
	ServiceRecord.leave()
	if b.all["matches"] != 2 or b.all["won"] != 1 or b.all["lost"] != 0:
		bad.append("a match that was left: %s" % b.all)
	ServiceRecord.begin("free")
	ServiceRecord.shot("carbine")
	ServiceRecord.begin("cqb")
	ServiceRecord.leave()
	if b.all["matches"] != 2:
		bad.append("one that he only looked in on counts as a match")

	# --- kept, and read again
	var again := ServiceRecord.new()
	again.load_from(KEPT)
	for k: String in b.all:
		if not b.all[k] is Dictionary and absf(float(b.all[k]) - float(again.all[k])) > 0.01:
			bad.append("%s was %s, and is %s when read again" % [k, b.all[k], again.all[k]])
	if again.all["guns"].get(gun, {}).get("kills", 0) != 1 or again.all["modes"].get("cqb", {}).get("matches", 0) != 2:
		bad.append("read again: %s, %s" % [again.all["guns"], again.all["modes"]])
	var f := FileAccess.open(KEPT, FileAccess.WRITE)
	f.store_string('{"matches": "many", "kills": -4, "guns": 5, "most": {"far": []}, "modes": {"cqb": 3}}')
	f.close()
	again.load_from(KEPT)
	if again.all["matches"] != 0 or again.all["kills"] != 0 or again.all["modes"]["cqb"]["won"] != 0:
		bad.append("rubbish in the file came through: %s" % again.all)
	if b.wipe() != 1 or FileAccess.file_exists(KEPT) or b.all["matches"] != 0:
		bad.append("it was not wiped")
	print("[record] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion


#region --kittest
## What is put down for one's own side: a medic's bag and a box of ammunition see to the player and to a man
## of his and not to one of theirs, a hurt man goes to the bag, a man who carries one puts it
## down, a beacon is come in by, and a round is the end of any of them; and a repair tool
## mends a tank of ours and burns one of theirs.
## --preset=cqb:foot --cqbtown=1 --kittest
var _kit_test := false

func tick_kit_test() -> void:
	if _kit_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_kit_test = false
		_run_kit_test()

func _run_kit_test() -> void:
	var bad: Array = []
	var cq: CqbMatch = world.cqb
	var w: Walker = world.walker
	cq.set_away(true)
	cq.set_physics_process(false)
	cq._plan_t = {0: 1.0e9, 1: 1.0e9}
	cq.plan = {0: "hold", 1: "hold"}
	for sd in cq.soldiers.duplicate():
		_ai_gone(cq, sd)
	var here: Vector3 = Vector3.INF
	for at in _ai_open(cq, w.global_position, 2.0, 30.0) + [w.global_position]:
		if _ai_open(cq, at, 8.0, 16.0).size() >= 2:
			here = at
			break
	w.global_position = here
	await _lb_wait(0.5)

	# --- a bag: him, one of his and one of theirs, all as badly hurt
	var ours: Soldier = _ai_dummy(cq, here + Vector3(1.6, 0.0, 0.0), 0)
	var theirs: Soldier = _ai_dummy(cq, here + Vector3(-1.6, 0.0, 0.0), 1)
	for n in [w, ours, theirs]:
		n.health = 40.0
	var bag: Charge = Charge.lay(world, w, 0, "medic", here, Vector3.FORWARD)
	for i in 20:
		w._since_hit = 0.0
		await _lb_wait(0.1)
	print("[kit] two seconds by a bag, all three from 40: he has %.0f, his man %.0f, theirs %.0f; %.0f left in it" % [
		w.health, ours.health, theirs.health, bag.stock])
	if w.health < 60.0 or ours.health < 60.0 or theirs.health > 40.5:
		bad.append("the bag: %.0f, %.0f and theirs %.0f" % [w.health, ours.health, theirs.health])
	bag.take_away()

	# --- a box
	w._spare[w.kit_idx] = 0
	w.spare = 0
	ours._spare = 0
	var box: Charge = Charge.lay(world, w, 0, "ammo", here, Vector3.FORWARD)
	await _lb_wait(5.2)
	print("[kit] five seconds by a box: he has %d rounds by him, his man %d" % [w.spare, ours._spare])
	if w.spare < int(w.gun_spec()["mag"]) * 2 or ours._spare < int(ours.gun["mag"]) * 2:
		bad.append("the box: %d and %d rounds" % [w.spare, ours._spare])
	# a round through it
	var side_on: Vector3 = box.middle() + Vector3(0.0, 0.5, 3.0)
	var shot: Tracer = Effects.bullet(world, side_on, (box.middle() - side_on).normalized() * 700.0, theirs, 1.0, 1)
	shot.chip = 0.0
	await _lb_wait(0.2)
	if is_instance_valid(box) and box.is_alive():
		bad.append("a round through the box did nothing to it")
	_ai_gone(cq, theirs)

	# --- a hurt man, some way off, goes to one; and one who has one puts it down
	var spots: Array = _ai_open(cq, here, 9.0, 16.0)
	bag = Charge.lay(world, w, 0, "medic", here, Vector3.FORWARD)
	ours.set_process(true)
	_ai_fresh(ours, spots[0])
	ours.health = 30.0
	var took: float = await _eq_until(25.0, func() -> bool: return ours.health > 88.0)
	print("[kit] a man with 30 left, %.0f m from a bag: well again after %.1f s" % [here.distance_to(spots[0]), took])
	if took < 0.0:
		bad.append("a hurt man did not go to the bag (%.0f)" % ours.health)
	bag.take_away()
	await _lb_wait(0.2)
	_eq_send(ours, spots[0], spots[1], "medic")
	ours._seen_t = 99.0
	ours.health = 50.0
	took = await _eq_until(8.0, func() -> bool:
		return Charge.kit_near(world.get_tree(), 0, "medic", ours.global_position, 6.0) != null)
	print("[kit] a medic with 50 left: his bag was down after %.1f s" % took)
	if took < 0.0:
		bad.append("the medic never put his bag down")
	_ai_gone(cq, ours)

	# --- a beacon
	var b: Charge = Charge.lay(world, w, 0, "beacon", here, Vector3.FORWARD)
	var at_b: Vector3 = cq.by_beacon()
	print("[kit] in by the beacon: %.1f m from it, good for %d more" % [at_b.distance_to(b.global_position), int(b.stock)])
	if at_b == Vector3.INF or at_b.distance_to(b.global_position) > 2.5 or int(b.stock) != 2:
		bad.append("the beacon did not bring him in")
	theirs = _ai_dummy(cq, here + Vector3(2.0, 0.0, 0.0), 1)
	if cq.by_beacon() != Vector3.INF:
		bad.append("he came in by a beacon with one of theirs stood over it")
	_ai_gone(cq, theirs)
	b.take_away()

	# --- the repair tool
	w.equip = "repair"
	for side in 2:
		var t: Tank = world._spawn_tank(here + Vector3(0.0, 0.0, 14.0), 0.0, side, "m1a2")
		t.driven = side == 1
		await _lb_wait(0.6)
		t.health = 150.0
		w.global_position = t.global_transform * Vector3(t.bounds.position.x - 1.0, 0.0, 0.0)
		w.global_position.y = Firearm.floor_for(w.global_position + Vector3(0.0, 1.0, 0.0))
		var to: Vector3 = t.global_position - w.global_position
		w.yaw = atan2(-to.x, -to.z)
		w.pitch = -0.1
		w.equip_n = 100
		await _lb_wait(0.3)
		Input.action_press(&"equipment")
		await _lb_wait(3.0)
		Input.action_release(&"equipment")
		print("[kit] three seconds with the tool on a tank of %s: 150 is %.0f, %d of the gas left" % [
			["ours", "theirs"][side], t.health, w.equip_n])
		if side == 0 and t.health < 180.0 or side == 1 and t.health > 110.0:
			bad.append("the tool on a tank of side %d: 150 is %.0f" % [side, t.health])
		t.queue_free()
		await _lb_wait(0.3)
	# --- the key is the equipment's as long as he has any, and the camera's after that
	w.equip = "medic"
	for left: int in [1, 0]:
		w.equip_n = left
		var cam_was: int = Sim.shot_cam
		var y := InputEventKey.new()
		y.physical_keycode = KEY_Y
		y.keycode = KEY_Y
		y.pressed = true
		world.controls.shell_input(y)
		if (Sim.shot_cam != cam_was) != (left == 0):
			bad.append("Y with %d in hand: the camera went from %d to %d" % [left, cam_was, Sim.shot_cam])
		Sim.shot_cam = cam_was
	print("[kit] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion


#region --quadtest
## The drone: Y puts it up and gives him its eyes, the keys fly it, up against a wall it stays on this side of
## it; one of theirs that it can see is marked and told of, and one it cannot is not; Y gives him his
## own eyes back, and so does being hit; held, Y brings it back to him. One of the AI's goes up,
## finds him, and is shot down; and a man of theirs who has noticed his shoots at it.
## --preset=cqb:foot --cqbtown=1 --quadtest
var _quad_test := false

func tick_quad_test() -> void:
	if _quad_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_quad_test = false
		_run_quad_test()

func _qd_press(action: StringName, secs: float) -> void:
	Input.action_press(action)
	await _lb_wait(secs)
	Input.action_release(action)
	await _lb_wait(0.1)

func _qd_marked(n: Node3D) -> bool:
	return Marks.all.any(func(m: Marks.Mark) -> bool: return m.kind == Marks.FOE and m.on == n)

func _run_quad_test() -> void:
	var bad: Array = []
	var cq: CqbMatch = world.cqb
	var w: Walker = world.walker
	cq.set_away(true)
	cq.set_physics_process(false)
	cq._plan_t = {0: 1.0e9, 1: 1.0e9}
	cq.plan = {0: "hold", 1: "hold"}
	for sd in cq.soldiers.duplicate():
		_ai_gone(cq, sd)
	# --- somewhere with open sky, one place in view of it and one that is not
	var here := Vector3.INF
	var seen := Vector3.INF
	for at: Vector3 in _ai_open(cq, w.global_position, 2.0, 40.0) + [w.global_position]:
		var open: Array = _ai_open(cq, at, 14.0, 30.0)
		if not open.is_empty() and Obstacles.segment(at + Vector3(0, 1.5, 0), at + Vector3(0, 60, 0)) >= 1.0:
			here = at
			seen = open[0]
			break
	if here == Vector3.INF:
		here = w.global_position
		bad.append("nowhere open to stand")
	w.global_position = here
	w.health = 1.0e6
	w.equip = "quad"
	w.equip_n = 100
	await _lb_wait(0.5)

	# --- up, and his eyes with it
	await _qd_press(&"equipment", 0.1)
	var q: Quadcopter = w.quad
	if q == null or not w.flying() or w.cam.current:
		print("[quad] RESULT: FAILED -- Y did not put it up")
		world.get_tree().quit()
		return
	var y0: float = q.global_position.y
	await _qd_press(&"jump", 2.2)
	var up: float = q.global_position.y - y0
	var from: Vector3 = q.global_position
	await _qd_press(&"pitch_down", 1.6)
	var went: float = Vector2(q.global_position.x - from.x, q.global_position.z - from.z).length()
	print("[quad] SPACE for 2.2 s: %.1f m up; W for 1.6 s: %.1f m; he is %s with his weapon %s" % [up, went,
		"down on a knee" if w.crouching else "standing", "low" if w.body.in_ready < 0.5 else "up"])
	if up < 9.0 or went < 12.0 or not w.crouching:
		bad.append("it flew %.1f m up and %.1f along" % [up, went])

	# --- who it sees
	var man: Soldier = _ai_dummy(cq, seen, 1)
	q.global_position = here + Vector3(0.0, 16.0, 0.0)
	q.vel = Vector3.ZERO
	var to: Vector3 = seen + Vector3(0, 1, 0) - q.global_position
	q.yaw = atan2(-to.x, -to.z)
	q.pitch = asin(to.normalized().y)
	Marks.all.clear()
	cq._contacts = {0: [], 1: []}
	await _lb_wait(1.2)
	var told: bool = (cq._contacts[0] as Array).any(func(c: Array) -> bool:
		return (c[0] as Vector3).distance_to(seen) < 10.0)
	print("[quad] a man in plain view: %s, %s" % [
		"marked" if _qd_marked(man) else "not marked", "and his side told" if told else "and nobody told"])
	if not _qd_marked(man) or not told:
		bad.append("what it saw")
	_ai_gone(cq, man)

	# --- up against a wall, and one of theirs on the other side of it
	var wall := 0.0
	from = Vector3.INF
	var behind := Vector3.INF
	for k in 900:
		var p: Vector3 = cq.free_near(here + Vector3(randf_range(-90, 90), 0, randf_range(-90, 90)))
		if p == Vector3.INF:
			continue
		p.y += 2.2
		var out := Vector3.BACK.rotated(Vector3.UP, randf() * TAU)
		wall = Obstacles.segment(p, p + out * 40.0) * 40.0
		if wall < 8.0 or wall > 25.0 or Firearm.can_see(p, p + out * (wall + 3.0)):
			continue
		# (and nothing beside the way there: it is wider than a line)
		var clear := true
		for off: Vector3 in [Vector3(0, 0.4, 0), Vector3(0, -0.4, 0), out.cross(Vector3.UP) * 0.45, out.cross(Vector3.UP) * -0.45]:
			clear = clear and absf(Obstacles.segment(p + off, p + off + out * 40.0) * 40.0 - wall) < 0.6
		if not clear:
			continue
		var b: Vector3 = cq.free_near(p + out * (wall + 16.0))
		if b == Vector3.INF or (b + Vector3(0, 1.15, 0) - p).normalized().dot(out) < 0.95 \
				or b.distance_to(p) < wall + 6.0 or Firearm.can_see(p, b + Vector3(0, 1.15, 0)) \
				or Firearm.can_see(p, b + Vector3(0, 1.7, 0)):
			continue
		from = p
		behind = b
		q.global_position = p
		q.yaw = atan2(-out.x, -out.z)
		break
	if from == Vector3.INF:
		bad.append("no wall anywhere to fly it at")
	else:
		q.pitch = 0.0
		q.vel = Vector3.ZERO
		Marks.all.clear()
		man = _ai_dummy(cq, behind, 1)
		await _lb_wait(1.2)
		if _qd_marked(man):
			bad.append("it saw through a wall")
		await _qd_press(&"pitch_down", 0.6 + wall / 12.0)
		went = Vector2(q.global_position.x - from.x, q.global_position.z - from.z).length()
		# (it may have gone along the wall when it was up against it: what it may not have done is to
		# be on the other side)
		var through: bool = Obstacles.segment(from, q.global_position) < 1.0
		print("[quad] a wall %.1f m off and a man behind it: he was %s, and it went %.1f m%s" % [wall,
			"marked" if bad.has("it saw through a wall") else "not marked", went, " and through it" if through else ""])
		if through or went < wall - 3.0:
			bad.append("a wall %.1f m off, and it went %.1f" % [wall, went])
		_ai_gone(cq, man)

	# --- his own eyes again: with Y, and when he is hit
	await _qd_press(&"equipment", 0.1)
	if w.flying() or not w.cam.current or w.quad == null:
		bad.append("Y did not give him his eyes back")
	await _qd_press(&"equipment", 0.1)
	if not w.flying():
		bad.append("Y did not take him back to it")
	w.take_hit(5.0, null)
	await _lb_wait(0.1)
	if w.flying() or not w.cam.current:
		bad.append("he was hit and went on flying it")
	# --- and home
	var full: float = q.battery
	await _qd_press(&"equipment", 0.6)
	var took: float = await _eq_until(25.0, func() -> bool: return w.quad == null)
	print("[quad] called home: back in his hands after %.1f s with %d of a hundred, of %.0f s it had %.0f" % [
		took, w.equip_n, Quadcopter.BATTERY, full])
	if took < 0.0 or w.equip_n < 10:
		bad.append("it did not come home (%d)" % w.equip_n)

	# --- one of theirs: up, finds him, and a round for it
	man = _ai_dummy(cq, seen, 1)
	man.health = 100.0
	man.set_process(true)
	_eq_send(man, seen, here, "quad")
	man.charges = 1
	man._seen_t = 99.0
	cq._next_throw = [{}, {}]
	cq._clock = 60.0
	cq._contacts = {0: [], 1: [[here, 0.0]]}
	took = await _eq_until(10.0, func() -> bool: return Quadcopter.up_for(world.get_tree(), 1))
	_ai_gone(cq, man)
	w.watched = 0.0
	var found: float = await _eq_until(15.0, func() -> bool: return w.watched > 0.0)
	print("[quad] one of theirs sent up after %.1f s; it had him in its picture %.1f s later" % [took, found])
	if took < 0.0 or found < 0.0:
		bad.append("theirs: up %.1f, found him %.1f" % [took, found])
	for n in world.get_tree().get_nodes_in_group("sentries"):
		if n is Quadcopter and (n as Quadcopter).alive:
			var mid: Vector3 = (n as Quadcopter).middle()
			var shot_at: Vector3 = mid + Vector3(4.0, 1.0, 0.0)
			var score: int = Sim.score
			var shot: Tracer = Effects.bullet(world, shot_at, (mid - shot_at).normalized() * 800.0, w, 30.0, 0)
			shot.chip = 0.0
			await _lb_wait(0.2)
			print("[quad] a round at it: %s, and %d for it" % [
				"still up" if is_instance_valid(n) and (n as Quadcopter).alive else "down", Sim.score - score])
			if is_instance_valid(n) and (n as Quadcopter).alive or Sim.score - score != 50:
				bad.append("a round did not bring it down")

	# --- his own, low over one of theirs
	man = _ai_dummy(cq, seen, 1)
	man.set_process(true)
	_ai_fresh(man, seen)
	q = Quadcopter.send(world, w, 0, here, 0.0)
	q.global_position = seen.lerp(here, 0.4) + Vector3(0.0, 9.0, 0.0)
	took = await _eq_until(25.0, func() -> bool: return not is_instance_valid(q) or not q.alive)
	print("[quad] his own, nine metres over the street in front of one of theirs: down after %.1f s" % took)
	if took < 0.0:
		bad.append("nobody shot at it")
	print("[quad] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion


#region --harmtest
## What he does to himself. Falls: one storey nothing, two about half, three the end, whatever he has on, and the same
## for one of the AI's. Under a canopy, into a wall: braked nothing, let fly about half, run on dead; and down on the
## street without a scratch. His own C4, claymore, rocket and the drum he shoots: him as well, but none of his
## side, nor him with a wall between.
## --preset=cqb:foot --cqbtown=1 --harmtest
var _harm_test := false

func tick_harm_test() -> void:
	if _harm_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_harm_test = false
		_run_harm_test()

## So much, and nobody who can be killed by it.
const _HM_FULL := 5000.0

## What it takes off him, from here until `most` seconds are up or `what` says that it is over.
func _hm_cost(who: Node, most: float, what: Callable) -> float:
	await _eq_until(most, what)
	return _HM_FULL - float(who.get("health"))

func _run_harm_test() -> void:
	var bad: Array = []
	var cq: CqbMatch = world.cqb
	var w: Walker = world.walker
	cq.set_away(true)
	cq.set_physics_process(false)
	cq._plan_t = {0: 1.0e9, 1: 1.0e9}
	cq.plan = {0: "hold", 1: "hold"}
	for sd in cq.soldiers.duplicate():
		_ai_gone(cq, sd)
	w.regen = false
	# somewhere with nothing overhead, and room to walk away from it
	var here := Vector3.INF
	for at: Vector3 in _ai_open(cq, w.global_position, 2.0, 60.0) + [w.global_position]:
		if Obstacles.segment(at + Vector3(0, 1.5, 0), at + Vector3(0, 60, 0)) >= 1.0 \
				and Obstacles.blocks(at + Vector3(0, 12, 0), 9.0) < 0 and _ai_open(cq, at, 9.0, 14.0).size() >= 2:
			here = at
			break
	if here == Vector3.INF:
		print("[harm] RESULT: FAILED -- nowhere open to stand")
		world.get_tree().quit()
		return

	# --- falls
	for row: Array in [[3.0, 0.0, 3.0], [5.0, 20.0, 40.0], [6.5, 45.0, 68.0], [9.5, 100.0, 125.0]]:
		w.health = _HM_FULL
		w.armour = 100.0
		w.vel = Vector3.ZERO
		w.global_position = here + Vector3(0, float(row[0]), 0)
		w.on_floor = false
		w._fall_peak = 0.0
		var took: float = await _hm_cost(w, 4.0, func() -> bool: return w.on_floor)
		print("[harm] a fall of %.1f m: %.0f points, %.0f of his vest left" % [row[0], took, w.armour])
		if took < float(row[1]) or took > float(row[2]) or w.armour < 100.0:
			bad.append("a fall of %.1f m cost %.0f" % [row[0], took])
	w.armour = 0.0
	cq._spawn(0, 0)
	var man: Soldier = cq.soldiers.back()
	_ai_fresh(man, here + Vector3(0, 6.5, 0))
	man.health = _HM_FULL
	man._vy = 0.0
	w.global_position = here + Vector3(6.0, 0.0, 0.0)
	var his: float = await _hm_cost(man, 3.0, func() -> bool: return man.health < _HM_FULL)
	print("[harm] one of the AI's, 6.5 m: %.0f points" % his)
	if his < 45.0 or his > 68.0:
		bad.append("one of the AI's fell 6.5 m for %.0f" % his)

	# --- under a canopy, at a wall
	man.set_process(false)
	man.global_position = here + Vector3(0.0, 0.0, 30.0)
	var wall: int = Obstacles.add_box(here + Vector3(0, 0, -14.0), 12.0, 140.0, 1.0)
	for row: Array in [["braked", &"pitch_up", 0.0, 2.0], ["let fly", &"", 35.0, 75.0], ["run on", &"pitch_down", 95.0, 140.0]]:
		w.health = _HM_FULL
		w.vel = Vector3.ZERO
		w.yaw = 0.0
		w.on_floor = false
		w.global_position = here + Vector3(0, 110.0, 0)
		w.set_chute(true)
		if String(row[1]) != "":
			Input.action_press(row[1])
		# (as far as the wall, and a moment more against it)
		var near: float = await _eq_until(9.0, func() -> bool: return w.global_position.z < here.z - 12.2 or w.on_floor)
		var up: float = w.global_position.y - here.y
		await _lb_wait(0.4)
		if String(row[1]) != "":
			Input.action_release(row[1])
		var cost: float = _HM_FULL - w.health
		print("[harm] %s under his canopy, at the wall after %.1f s and %.0f m up: %.0f points" % [row[0], near, up, cost])
		if near < 0.0 or up < 1.0 or cost < float(row[2]) or cost > float(row[3]):
			bad.append("%s into a wall cost %.0f" % [row[0], cost])
	Obstacles.remove(wall)
	# and down on the street: flying by itself, and run on
	for keen: bool in [false, true]:
		w.health = _HM_FULL
		w.vel = Vector3(0.0, -16.0, 0.0)
		w.on_floor = false
		w.global_position = here + Vector3(0, 45.0, 0)
		w.yaw += PI * 0.5
		w.set_chute(true)
		if keen:
			Input.action_press(&"pitch_down")
		# (whatever there is in the way along the street is no part of this)
		while not w.on_floor and w.chute:
			w.global_position = Vector3(here.x, w.global_position.y, here.z)
			await world.get_tree().physics_frame
		Input.action_release(&"pitch_down")
		var soft: float = _HM_FULL - w.health
		print("[harm] down on the street%s: %.0f points, canopy still up: %s" % [", run on" if keen else "", soft, str(w.chute)])
		if w.chute or soft < (10.0 if keen else 0.0) or soft > (50.0 if keen else 0.5):
			bad.append("landing%s cost %.0f" % [", run on," if keen else "", soft])

	# --- his own C4: at his feet, further off, out of its reach, and one of his side beside it
	w.equip = "c4"
	for row: Array in [[2.0, 150.0, 700.0], [5.5, 20.0, 120.0], [9.0, 0.0, 0.5]]:
		w.health = _HM_FULL
		w.vel = Vector3.ZERO
		w.global_position = here
		var by: Vector3 = here + Vector3(0.0, 0.0, float(row[0]))
		man.global_position = by + Vector3(0.0, 0.0, 1.5)
		man.health = _HM_FULL
		var c: Charge = Charge.lay(world, w, 0, "c4", by, Vector3.BACK)
		c.global_position = Vector3(by.x, c.global_position.y, by.z)
		await _lb_wait(0.2)
		Charge.detonate(world.get_tree(), w)
		await _lb_wait(0.2)
		var self_cost: float = _HM_FULL - w.health
		print("[harm] his own C4 at %.1f m: %.0f points; one of his side at 1.5 m from it: %.0f" % [
			row[0], self_cost, _HM_FULL - man.health])
		if self_cost < float(row[1]) or self_cost > float(row[2]) or man.health < _HM_FULL:
			bad.append("his own C4 at %.1f m cost him %.0f and his mate %.0f" % [row[0], self_cost, _HM_FULL - man.health])
	# (with a wall between that is still there afterwards)
	var cover: int = Obstacles.add_box(here + Vector3(0, 0, 1.6), 3.0, 3.0, 0.2)
	w.health = _HM_FULL
	w.global_position = here
	var hid: Charge = Charge.lay(world, w, 0, "c4", here + Vector3(0, 0, 3.2), Vector3.BACK)
	hid.global_position = here + Vector3(0, 0.05, 3.2)
	await _lb_wait(0.2)
	Charge.detonate(world.get_tree(), w)
	await _lb_wait(0.2)
	print("[harm] with a wall between: %.0f points" % (_HM_FULL - w.health))
	if w.health < _HM_FULL - 0.5:
		bad.append("through a wall, %.0f" % (_HM_FULL - w.health))
	Obstacles.remove(cover)

	# --- his own claymore, with him in front of it, as far off as it goes off for others (to one side: the C4 has
	# dug holes behind him, and down one of those it throws its balls into the edge of it)
	w.health = _HM_FULL
	w.global_position = here
	var clay: Charge = Charge.lay(world, w, 0, "claymore", here + Vector3(2.6, 0, 0), Vector3.LEFT)
	await _lb_wait(0.3)
	clay.go()
	await _lb_wait(0.5)
	var balls: float = _HM_FULL - w.health
	print("[harm] his own claymore, from 2.6 m in front: %.0f points" % balls)
	if balls < 90.0:
		bad.append("his own claymore cost him %.0f" % balls)

	# --- a rocket into something three metres in front of him
	var near_wall: int = Obstacles.add_box(here + Vector3(0, 0, -3.6), 4.0, 4.0, 0.3)
	w.health = _HM_FULL
	Firearm.rocket(world, w, 0, Firearm.spec("law"), here + Vector3(0, 1.5, 0), Vector3.FORWARD)
	await _lb_wait(0.5)
	var tube: float = _HM_FULL - w.health
	print("[harm] his own rocket into a wall 3 m off: %.0f points" % tube)
	if tube < 60.0:
		bad.append("his own rocket cost him %.0f" % tube)
	Obstacles.remove(near_wall)

	# --- a drum that he shoots
	var drum := ExplosiveBarrel.new()
	world.add_child(drum)
	drum.global_position = here + Vector3(0, 0, -3.0)
	await _lb_wait(0.2)
	w.health = _HM_FULL
	drum.take_hit(999.0, w)
	await _lb_wait(0.3)
	var oil: float = _HM_FULL - w.health
	print("[harm] a drum he shot from 3 m: %.0f points" % oil)
	if oil < 40.0:
		bad.append("the drum he shot cost him %.0f" % oil)

	# --- one of the AI's, and his own C4
	man.set_process(false)
	man.global_position = here + Vector3(0, 0, -2.5)
	man.health = _HM_FULL
	w.global_position = here + Vector3(0, 0, 20.0)
	var hers: Charge = Charge.lay(world, man, 0, "c4", here, Vector3.BACK)
	hers.global_position = here + Vector3(0, 0.05, 0)
	await _lb_wait(0.2)
	hers.go()
	await _lb_wait(0.2)
	print("[harm] one of the AI's and his own C4 at 2.5 m: %.0f points" % (_HM_FULL - man.health))
	if man.health > _HM_FULL - 100.0:
		bad.append("his own C4 cost one of the AI's %.0f" % (_HM_FULL - man.health))

	# --- and the end of him: what he is told, and what becomes of the canopy
	var last_wall: int = Obstacles.add_box(here + Vector3(0, 0, -14.0), 12.0, 60.0, 1.0)
	w.health = 100.0
	w.vel = Vector3.ZERO
	w.yaw = 0.0
	w.on_floor = false
	w.global_position = here + Vector3(0, 30.0, 0)
	w.set_chute(true)
	Input.action_press(&"pitch_down")
	var over: float = await _eq_until(6.0, func() -> bool: return w.dead)
	Input.action_release(&"pitch_down")
	print("[harm] run on into a wall with 100: dead %s after %.1f s, by \"%s\"; canopy up: %s" % [
		str(w.dead), over, w.last_cause, str(w.chute)])
	if over < 0.0 or w.last_cause != "crash" or w.chute:
		bad.append("he lived through it")
	Obstacles.remove(last_wall)
	# (back on his feet, as he is after any death, and off something three storeys up)
	await _eq_until(12.0, func() -> bool: return is_instance_valid(world.walker) and not world.walker.dead)
	await _lb_wait(1.0)
	w = world.walker
	w.regen = false
	w.armour = 100.0
	w.vel = Vector3.ZERO
	w.on_floor = false
	w._fall_peak = 0.0
	w.global_position = here + Vector3(0, 9.5, 0)
	over = await _eq_until(4.0, func() -> bool: return w.dead)
	print("[harm] 9.5 m down with 100 and a vest: dead %s after %.1f s, by \"%s\"" % [str(w.dead), over, w.last_cause])
	if over < 0.0 or w.last_cause != "fall":
		bad.append("he lived through a fall of 9.5 m")
	print("[harm] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --equiptest
## What the AI carry besides a rifle. One of them blinds somebody he knows of round a corner
## and goes in after him; men who have been blinded let go of everything and reel about,
## and come round; one leaves a claymore by a wall on his way past it, one a mine in the
## road, one puts C4 on armour, and each does what it is for; and one shoots a claymore that
## he has seen. And a car whose driver has been shot is still there for a round to hit.
## --preset=cqb:foot --cqbtown=1 --equiptest
var _eq_test := false

func tick_equip_test() -> void:
	if not _eq_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_eq_test = false
	_run_equip_test()

func _eq_out(side: int) -> Array:
	return world.get_tree().get_nodes_in_group(&"charges").filter(
		func(c: Node) -> bool: return c.team == side and c.is_alive())

## Waits for `what` to be so, `most` seconds at most: how long that took, or -1.
func _eq_until(most: float, what: Callable) -> float:
	var t := 0.0
	while t < most:
		if what.call():
			return t
		await _lb_wait(0.05)
		t += 0.05
	return -1.0

## On his way from `at` to `to`, and nobody about.
func _eq_send(man: Soldier, at: Vector3, to: Vector3, kind: String) -> void:
	_ai_fresh(man, at)
	man.charge = kind
	man.charges = 2
	man._set_goal(to)
	man._hold = 9.0
	(world.cqb as CqbMatch)._next_lay = PackedFloat32Array([0.0, 0.0])

func _run_equip_test() -> void:
	var bad: Array = []
	var cq: CqbMatch = world.cqb
	(world.walker as Walker).health = 1.0e6
	cq.set_away(true)
	cq.set_physics_process(false)
	# (nor is anybody given new orders)
	cq._plan_t = {0: 1.0e9, 1: 1.0e9}
	cq.plan = {0: "hold", 1: "hold"}
	for sd in cq.soldiers.duplicate():
		_ai_gone(cq, sd)
	await _lb_wait(0.3)
	# ---- one that blinds, and in after it
	cq._spawn(0, 0)
	var man: Soldier = cq.soldiers.back()
	man.skill = 1.2
	var blinded := 0
	var places: Array = _lb_places(cq, Vector3(cq.centre.x, 0.0, cq.centre.y)).filter(func(p: Array) -> bool:
		return (p[0] as Vector3).distance_to(p[1]) < Soldier.FLASH_FAR - 0.5)
	places = places.slice(0, 5)
	# (whether he throws one is up to him, and where it lands is a matter of luck as well: a second go at
	# those that came to nothing)
	var todo: Array = places.duplicate()
	while not todo.is_empty():
		var place: Array = todo.pop_front()
		var foe: Soldier = _ai_dummy(cq, place[0])
		_ai_fresh(man, place[1])
		man.charge = ""
		man.frags = 0
		man.flashes = 1
		cq._next_throw = [{"flash": 0.0}, {}]
		man.state = Soldier.HUNT
		man._hunt_at = Vector3.INF
		man._seen_at = place[0]
		man._seen_t = 0.5
		var thrown: float = await _eq_until(3.0, func() -> bool: return man.flashes == 0)
		var caught: float = await _eq_until(3.0, func() -> bool: return foe.state == Soldier.DAZED)
		var hit: float = await _eq_until(20.0, func() -> bool: return foe.health < 1.0e6 - 20.0)
		print("[equip] a flash at somebody %.0f m off behind something: %s; %s; %s" % [
			(place[0] as Vector3).distance_to(place[1]), "thrown" if thrown >= 0.0 else "NOT thrown",
			"blinded for %.1f s" % foe._blind if caught >= 0.0 else "he was not blinded",
			"shot %.1f s after it" % hit if hit >= 0.0 else "never got to him"])
		if caught >= 0.0:
			blinded += 1
		elif not (place.back() is String):
			todo.append(place + ["again"])
		_ai_gone(cq, foe)
		await _lb_wait(0.2)
	if places.is_empty() or blinded * 2 < places.size():
		bad.append("%d of %d were blinded" % [blinded, places.size()])
	# ---- what that does to a man
	_ai_gone(cq, man)
	var here: Vector3 = Vector3.INF
	var open: Array = []
	for step in 80:
		var p: Vector3 = cq.free_near(Vector3(cq.centre.x, 0.0, cq.centre.y)
			+ Vector3(sin(step * 2.4), 0.0, cos(step * 2.4)) * 8.0 * sqrt(float(step)))
		if p == Vector3.INF:
			continue
		var o: Array = _ai_open(cq, p, 8.0, 12.0)
		if o.size() > open.size():
			open = o
			here = p
		if open.size() >= 6:
			break
	if open.size() < 3:
		print("[equip] RESULT: SKIPPED -- nowhere open enough")
		world.get_tree().quit()
		return
	var men: Array = []
	var from := {}
	for k in 12:
		cq._spawn(0, 0)
		var s: Soldier = cq.soldiers.back()
		# (far enough apart: one who gropes his way into another pushes him along)
		_ai_fresh(s, open[k % open.size()] + Vector3(-1.4 if k < open.size() else 1.4, 0.0, randf_range(-0.6, 0.6)))
		s.charge = ""
		s._seen_at = here
		s._seen_t = 1.0
		men.append(s)
		from[s] = s.global_position
	for s: Soldier in men:
		s.dazzle(2.6)
	var kinds := [0, 0, 0]
	for s: Soldier in men:
		kinds[s._reels] += 1
	await _lb_wait(2.2)
	var wrong := PackedStringArray()
	for s: Soldier in men:
		var went: float = s.global_position.distance_to(from[s])
		if s.state != Soldier.DAZED or s.target != null:
			wrong.append("one is not blinded after all")
		elif s._reels == Soldier.DOWN and (not s.crouching or went > 1.6):
			wrong.append("one who was down went %.1f m" % went)
		elif s._reels == Soldier.WILD and s.shots == 0:
			wrong.append("one who was to shoot did not")
	var round_t: float = await _eq_until(3.0, func() -> bool:
		return men.all(func(s: Soldier) -> bool: return s.state != Soldier.DAZED))
	print("[equip] twelve men blinded: %d down on a knee, %d groping about, %d shooting wild; all round again %.1f s after it%s" % [
		kinds[0], kinds[1], kinds[2], 2.2 + round_t, "" if wrong.is_empty() else " -- " + "; ".join(wrong)])
	if not wrong.is_empty() or round_t < 0.0:
		bad.append("blinded men")
	for s: Soldier in men:
		_ai_gone(cq, s)
	# ---- one in the middle of a strip that catches, and where he was going is across it
	cq._spawn(0, 0)
	var hot: Soldier = cq.soldiers.back()
	_ai_fresh(hot, here)
	hot.charge = ""
	var strip := NapalmStrike.new()
	strip.from = here - Vector3(8.0, 0.0, 0.0)
	strip.to = here + Vector3(8.0, 0.0, 0.0)
	strip.delay = 0.0
	world.add_child(strip)
	await _lb_wait(0.2)
	var out_t: float = await _eq_until(8.0, func() -> bool:
		return NapalmStrike.near(hot.global_position) == Vector3.INF)
	var in_again := 0.0
	for i in 40:
		if hot.state == Soldier.ROAM:
			hot._set_goal(cq.free_near(here + Vector3(0.0, 0.0, 16.0 * signf(here.z - hot.global_position.z))))
			hot._hold = 9.0
		await _lb_wait(0.2)
		if NapalmStrike.near(hot.global_position) != Vector3.INF:
			in_again += 0.2
	print("[equip] in the middle of burning phosphorus: %s; in it again for %.1f of the next 8 s; he has %.0f of 100 left" % [
		"out of it after %.1f s" % out_t if out_t >= 0.0 else "he STAYED in it", in_again, hot.health])
	if out_t < 0.0 or in_again > 1.0 or not hot.is_alive():
		bad.append("the fire")
	if is_instance_valid(strip._smoke):
		strip._smoke.queue_free()
	strip.queue_free()
	_ai_gone(cq, hot)
	await _lb_wait(0.2)
	# ---- a claymore, on his way across town
	for c: Charge in _eq_out(0) + _eq_out(1):
		c.take_away()
	await _lb_wait(0.1)
	cq._spawn(0, 0)
	man = cq.soldiers.back()
	man.skill = 1.2
	_eq_send(man, cq.their_end(1), cq.their_end(0), "claymore")
	var laid: float = await _eq_until(30.0, func() -> bool: return not _eq_out(0).is_empty())
	if laid < 0.0:
		bad.append("no claymore")
		print("[equip] a claymore: NOT set down")
	else:
		var c: Charge = _eq_out(0)[0]
		var at: Vector3 = c.global_position
		var on: float = await _eq_until(3.0, func() -> bool: return man.vel.length() > 2.5)
		# (he is as much in its way as anybody, and may have walked off in front of it: behind it with him)
		man.set_process(false)
		man.global_position = at + c.global_basis.z * 4.0
		# (one of his own first: nothing)
		var pal: Soldier = _ai_dummy(cq, at - c.global_basis.z * 1.8, 0)
		await _lb_wait(1.6)
		var still: bool = c.is_alive()
		_ai_gone(cq, pal)
		var foe: Soldier = _ai_dummy(cq, at - c.global_basis.z * 1.8)
		var gone: float = await _eq_until(4.0, func() -> bool: return _eq_out(0).is_empty())
		# (its balls are on their way)
		await _lb_wait(0.15)
		print("[equip] a claymore set down after %.1f s of walking, and on %s; one of his own in front of it: %s; one of theirs: %s" % [
			laid, "%.1f s later" % on if on >= 0.0 else "NEVER", "nothing" if still else "it WENT OFF",
			"%.0f taken" % (1.0e6 - foe.health) if gone >= 0.0 else "it did NOT go off"])
		if gone < 0.0 or foe.health > 1.0e6 - 100.0 or not still or on < 0.0:
			bad.append("the claymore")
		_ai_gone(cq, foe)
		man.set_process(true)
	# ---- a mine in the road
	var cell: Vector2i = cq._vcell(here + Vector3(9.0, 0.0, 0.0))
	var road: Vector3 = cq._vcell_pos(cell)
	cq._rutted = {cell: true}
	_eq_send(man, here, road, "mine")
	# (the BMP is stood on it by hand, and he may be right beside it: what is his own hurts him)
	man.health = 1.0e6
	laid = await _eq_until(14.0, func() -> bool: return not _eq_out(0).is_empty())
	var hull: Tank = world._spawn_tank(road + Vector3(0.0, 0.0, 30.0), 0.0, 1, "bmp3")
	hull.driven = true
	if laid < 0.0:
		bad.append("no mine")
		print("[equip] a mine: NOT laid")
	else:
		var m: Charge = _eq_out(0)[0]
		var off: float = Vector2(m.global_position.x - road.x, m.global_position.z - road.z).length()
		await _lb_wait(1.4)
		var was: float = hull.health
		hull.global_transform = Tank.ground_pose(m.global_position, 0.0, hull.rest_height())
		var gone: float = await _eq_until(3.0, func() -> bool: return _eq_out(0).is_empty())
		print("[equip] a mine laid %.1f m from the middle of the road after %.1f s; a BMP-3 on to it: %s" % [off, laid,
			"%.0f of %.0f left" % [maxf(hull.health, 0.0), was] if gone >= 0.0 else "it did NOT go off"])
		if gone < 0.0 or hull.health > was - 50.0:
			bad.append("the mine")
	hull.queue_free()
	await _lb_wait(0.3)
	# ---- C4 on armour
	var tk: Tank = world._spawn_tank(open[0], 0.0, 1, "bmp3")
	tk.driven = true
	cq._hulls = [tk]
	_eq_send(man, here, here, "c4")
	man.health = 1.0e6
	cq._next_throw = [{"c4": 0.0}, {}]
	var full: float = tk.health
	var stuck: float = await _eq_until(12.0, func() -> bool: return man.charges < 2)
	var blew: float = await _eq_until(6.0, func() -> bool: return tk.health < full - 50.0)
	print("[equip] C4 on a BMP-3 %.0f m off: %s; %s" % [here.distance_to(open[0]),
		"thrown after %.1f s" % stuck if stuck >= 0.0 else "NOT thrown",
		"%.0f of %.0f left %.1f s later" % [maxf(tk.health, 0.0), full, blew] if blew >= 0.0 else "it did nothing to it"])
	if stuck < 0.0 or blew < 0.0:
		bad.append("the C4")
	cq._hulls = []
	tk.queue_free()
	for c in _eq_out(0):
		c.take_away()
	await _lb_wait(0.3)
	# ---- one of theirs in his way, and he has seen it
	var way: Vector3 = (open[1] - here).normalized()
	_ai_fresh(man, here)
	man.charge = ""
	man.yaw = atan2(-way.x, -way.z)
	var theirs: Charge = Charge.lay(world, null, 1, "claymore", here + way * 6.5, -way)
	man._knows[theirs.get_instance_id()] = true
	var shot: float = await _eq_until(8.0, func() -> bool: return _eq_out(1).is_empty())
	var left: float = man.health if is_instance_valid(man) else 0.0
	print("[equip] a claymore of theirs %.0f m in front of him, which he has seen: %s; he has %.0f of 100 left" % [
		6.5, "shot after %.1f s" % shot if shot >= 0.0 else "STILL there", left])
	if shot < 0.0 or left < 60.0:
		bad.append("a claymore he has seen")
	# ---- a car with a dead man at the wheel
	var car: Tank = world._spawn_tank(open[2], 0.0, 1, "car_saloon")
	car.driven = true
	var said := [0]
	car.died.connect(func(_w: Node) -> void: said[0] += 1)
	await _lb_wait(0.5)
	car.hit_crew(0, car.global_position + Vector3.UP)
	await _lb_wait(0.2)
	var had: float = car.health
	var side: Vector3 = car.global_basis.x
	for k in 4:
		var r: Tracer = Effects.bullet(world, car.global_position + side * 12.0 + Vector3.UP * (0.45 + 0.1 * float(k)),
			-side * 800.0, world.walker, 20.0, 0, 0.0, 1.0, 0.0, 0.2, "carbine")
		r.chip = 0.3
		await _lb_wait(0.1)
	var took: float = had - car.health
	car.take_hit(1.0e4, world.walker)
	await _lb_wait(0.1)
	print("[equip] a car with its driver dead: four rounds into its side take %.0f of its %.0f; blown up: %s, said to have died %d time(s)" % [
		took, had, not car.alive, said[0]])
	if took <= 0.0 or car.alive or said[0] != 1:
		bad.append("the car with a dead driver")
	print("[equip] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --pointstest
## The three points of a street fight: where they are, how one changes hands, that both
## sides' men go and take them, that they pay, and that the match ends on them.
## --preset=cqb:foot --cqbtown=1 --points=6 --pointstest
var _pt_test := false

func tick_points_test() -> void:
	if not _pt_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_pt_test = false
	_run_points_test()

## `z` with `ours` and `theirs` standing in it for `secs`.
func _pt_stand(z: CaptureZone, ours: int, theirs: int, secs: float) -> void:
	var who: Array = []
	for i in ours + theirs:
		who.append([z.global_position + Vector3(float(i), 0.0, 0.0), 0 if i < ours else 1])
	for i in roundi(secs * 5.0):
		z.tick(0.2, who)

func _run_points_test() -> void:
	var bad: Array = []
	var cq: CqbMatch = world.cqb
	var md: GameMode = world.mode
	(world.walker as Walker).health = 1.0e6
	if md.zones.size() != 3:
		bad.append("%d points in the town, not three" % md.zones.size())
	for z in md.zones:
		var at: Vector3 = z.global_position
		print("[points] %s at %.0f, %.0f from the middle of town: %d%% of the ground round it open, height %.2f" % [z.label,
			at.x - cq.centre.x, at.z - cq.centre.y, int(cq._room(cq._cell(at)) * 100.0),
			at.y - Sim.height_at(at.x, at.z)])
		if cq._room(cq._cell(at)) < 0.5:
			bad.append("point %s has no room round it" % z.label)
	# one of them by itself, and who holds it when
	var one := CaptureZone.new()
	one.street = true
	world.add_child(one)
	one.build("T", Vector3(cq.centre.x, 0.0, cq.centre.y), GameMode.POINT_SIZE, CaptureZone.NEUTRAL, false)
	var said := PackedStringArray()
	var step := func(what: String, ours: int, theirs: int, secs: float, want: int) -> void:
		_pt_stand(one, ours, theirs, secs)
		said.append("%s: %s %.2f" % [what, ["nobody's", "ours", "theirs"][one.owner_team + 1], one.progress])
		if one.owner_team != want:
			bad.append("%s and it is %s" % [what, ["nobody's", "ours", "theirs"][one.owner_team + 1]])
	step.call("one of us 10 s", 1, 0, 10.0, 0)
	step.call("one of them 5 s", 0, 1, 5.0, 0)
	step.call("both 10 s", 1, 1, 10.0, 0)
	step.call("left alone 20 s", 0, 0, 20.0, 0)
	if one.progress < 0.99:
		bad.append("left alone it did not go back up for us")
	step.call("three of them 4 s", 0, 3, 4.0, CaptureZone.NEUTRAL)
	step.call("three of them 4 s more", 0, 3, 4.0, 1)
	print("[points] %s" % "; ".join(said))
	one.queue_free()
	# and the match, as it is fought
	var held := {0: false, 1: false}
	var t := 0.0
	while t < 150.0 and md.running:
		await world.get_tree().create_timer(0.5).timeout
		t += 0.5
		for z in md.zones:
			if z.owner_team in [0, 1]:
				held[z.owner_team] = true
	print("[points] %.0f s of it: we have held one %s, they have %s; %d to %d (to %d), %s" % [t, held[0], held[1],
		int(md.tickets[0]), int(md.tickets[1]), md.point_goal, md.result])
	if not held[0] or not held[1]:
		bad.append("a side took none of them")
	if md.running or not md.result.contains("POINTS"):
		bad.append("the match did not end on points")
	print("[points] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --marktest
## Pointing things out (`Marks`): a tap of the key on a place marks the place, on
## one of theirs him, and his side hears of it; held, the fire team goes there and
## says so, and shown the ground at the player's feet it comes back. And a man
## dropped by somebody else while he is marked counts for whoever marked him.
## --preset=cqb:foot --cqbtown=1 --marktest
var _mk_test := false

func tick_mark_test() -> void:
	if not _mk_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_mk_test = false
	_run_mark_test()

## Look at `at`, and the key down for `secs`.
func _mk_key(at: Vector3, secs: float) -> void:
	var w: Walker = world.walker
	var to: Vector3 = at - w.cam.global_position
	w.yaw = atan2(-to.x, -to.z)
	w.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	for k in 4:
		await world.get_tree().physics_frame
	Input.action_press(&"mark")
	for k in maxi(roundi(secs * Engine.physics_ticks_per_second), 1):
		await world.get_tree().physics_frame
	Input.action_release(&"mark")
	for k in 3:
		await world.get_tree().physics_frame

func _mk_of(kind: int) -> Marks.Mark:
	for m in Marks.all:
		if m.kind == kind:
			return m
	return null

## The furthest any of the player's fire team is from `at`, once they are all
## within `near` of it or `secs` have gone by.
func _mk_wait(at: Vector3, near: float, secs: float) -> float:
	var far := INF
	for k in roundi(secs * 10.0):
		far = 0.0
		for sd in world.cqb.friends_of(0):
			if sd is Soldier and (sd as Soldier).is_alive() and world.cqb.fireteam_of(sd) == 0:
				far = maxf(far, (sd as Soldier).global_position.distance_to(at))
		if far < near:
			break
		await world.get_tree().create_timer(0.1).timeout
	return far

func _run_mark_test() -> void:
	var bad: Array = []
	var cq: CqbMatch = world.cqb
	var w: Walker = world.walker
	w.health = 1.0e6
	# one of theirs, standing in the open, and nobody else to interrupt
	var foe: Soldier = null
	for sd in cq.soldiers.duplicate():
		if (sd as Soldier).team == 1:
			if foe == null:
				foe = sd
			else:
				cq.forget_ghost(sd)
				(sd as Soldier).queue_free()
	foe.set_process(false)
	for k in 60:
		await world.get_tree().physics_frame
	# somewhere down the street with a clear view of it
	var eye: Vector3 = w.cam.global_position
	var spots: Array = []
	for k in 72:
		for r: float in [45.0, 35.0, 25.0]:
			var a: float = TAU * float(k) / 72.0
			var p: Vector3 = cq.free_near(w.global_position + Vector3(sin(a) * r, 0.0, cos(a) * r))
			if p != Vector3.INF and p.distance_to(w.global_position) > 20.0 \
					and Firearm.can_see(eye, p + Vector3(0.0, 0.1, 0.0)) and Firearm.can_see(eye, p + Vector3(0.0, 1.6, 0.0)):
				spots.append(p)
	if spots.size() < 2:
		print("[mark] RESULT: SKIPPED -- nowhere to be seen from here")
		world.get_tree().quit()
		return
	var here: Vector3 = spots[0]
	var there: Vector3 = spots[floori(spots.size() * 0.5)]
	foe.global_position = there
	# a place
	await _mk_key(here, 0.05)
	var m: Marks.Mark = _mk_of(Marks.PLACE)
	print("[mark] a place %.0f m off: %s" % [here.distance_to(eye),
		"marked %.2f m from it" % m.at.distance_to(here) if m != null else "NOT marked"])
	if m == null or m.at.distance_to(here) > 1.5:
		bad.append("the place is not where he looked")
	# one of theirs, and not quite in the middle of the view
	cq._contacts[0] = []
	await _mk_key(there + Vector3(0.0, 1.1, 0.0) + Vector3(0.5, 0.2, 0.5), 0.05)
	m = _mk_of(Marks.FOE)
	print("[mark] one of theirs %.0f m off: %s; his side has heard of %d" % [there.distance_to(eye),
		"marked" if m != null and m.on == foe else "NOT marked", (cq._contacts[0] as Array).size()])
	if m == null or m.on != foe:
		bad.append("the man was not marked")
	elif (cq._contacts[0] as Array).is_empty():
		bad.append("his side did not hear of him")
	# an order, with nobody about to be shot at on the way
	foe.global_position = there - Vector3(0.0, 400.0, 0.0)
	Marks.all.clear()
	await _mk_key(here, 0.6)
	m = _mk_of(Marks.ORDER)
	var far: float = await _mk_wait(here, 9.0, 45.0)
	var said := false
	for k in 150:
		said = bool((cq.sent[0] as Dictionary).get(0, [0, 0, false])[2])
		if said:
			break
		await world.get_tree().create_timer(0.1).timeout
	print("[mark] the fire team sent there: %s; the furthest of them %.1f m from it; said so: %s" % [
		"yes" if m != null else "NO", far, str(said)])
	if m == null or far > 9.0 or not said:
		bad.append("the fire team did not go")
	# and back
	await _mk_key(w.global_position - w.global_transform.basis.z * 1.5, 0.6)
	far = await _mk_wait(w.global_position, 16.0, 45.0)
	print("[mark] called back: %s; the furthest of them %.1f m off" % [
		"yes" if _mk_of(Marks.ORDER) == null and (cq.sent[0] as Dictionary).is_empty() else "NO", far])
	if far > 16.0 or _mk_of(Marks.ORDER) != null:
		bad.append("the fire team did not come back")
	# somebody else's shot at a man he has marked
	foe.global_position = there
	for sd in cq.friends_of(0):
		if sd is Soldier:
			(sd as Soldier).set_process(false)
	await _mk_key(there + Vector3(0.0, 1.1, 0.0), 0.05)
	var was: int = Sim.score
	var other: Node = null
	for sd in cq.friends_of(0):
		if sd is Soldier:
			other = sd
	foe.take_hit(1.0e5, other)
	print("[mark] he is dropped by somebody else: %+d; marks of him left %s" % [Sim.score - was,
		"some" if _mk_of(Marks.FOE) != null and _mk_of(Marks.FOE).on != null and _mk_of(Marks.FOE).on.is_alive() else "none"])
	if Sim.score - was != 25:
		bad.append("the mark did not count")
	print("[mark] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region flinch
## --flinchtest (--flinchshot=DIR, windowed): a man hit by a round is thrown
## by it the way it was going and comes back; a blast close by shoves him;
## the player's view is knocked off by a hit and comes back to where it was.
var _fh_test := false

func tick_flinch_test() -> void:
	if not _fh_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_fh_test = false
	_run_flinch_test()

func _run_flinch_test() -> void:
	var bad: Array = []
	for k in 180:
		await world.get_tree().physics_frame
	var man: Soldier = null
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).is_alive() and is_instance_valid((sd as Soldier).body):
			man = sd
			break
	if man == null:
		print("[flinch] RESULT: SKIPPED -- no soldier")
		world.get_tree().quit()
		return
	man.health = 10000.0
	CqbMatch.scripted = true
	# a round into his chest from in front of him
	var fwd: Vector3 = -man.global_transform.basis.z
	var chest: Vector3 = man.global_position + Vector3(0, 1.25, 0)
	var from: Vector3 = chest + fwd * 30.0
	var hit: Vector2 = man.bullet_hit(from, chest - fwd * 2.0)
	var tor0: Basis = man.body.torso.transform.basis
	var gun0: Vector3 = man.body.weapon_mount.position if is_instance_valid(man.body.weapon_mount) else Vector3.ZERO
	if hit.x > 0.0:
		man.take_hit(30.0, world.walker)
	var peak := 0.0
	var gun_peak := 0.0
	var back_by := -1.0

	for k in 90:
		await world.get_tree().physics_frame
		if not is_instance_valid(man):
			break
		var dev: float = man.body._fl.length()
		peak = maxf(peak, dev)
		if is_instance_valid(man.body.weapon_mount):
			gun_peak = maxf(gun_peak, man.body.weapon_mount.position.distance_to(gun0))
		if k == 6 and _fl_shot != "":
			await _fl_photo("flinch_hit", man.global_position + man.global_transform.basis.x * 3.5
				+ Vector3(0, 1.4, 0), man.global_position + Vector3(0, 1.0, 0))

		if dev < 0.01 and peak > 0.05 and back_by < 0.0:
			back_by = float(k) / float(Engine.physics_ticks_per_second)
	print("[flinch] a round in the chest (hit %s): chest thrown %.2f rad at most, the weapon %.2f m, settled after %.2f s; the chest pitched %s" % [
		str(hit), peak, gun_peak, back_by, "back" if man.body._fl_v.x >= -100.0 and tor0 != null else "?"])
	if hit.x <= 0.0:
		bad.append("the round missed him")
	elif peak < 0.08:
		bad.append("no flinch from a round in the chest")
	elif back_by < 0.0:
		bad.append("the flinch never settled")
	# a blast four metres off
	var p0: Vector3 = man.global_position
	var at: Vector3 = p0 + man.global_transform.basis.x * 4.0 + Vector3(0, 0.3, 0)
	Effects._blast_infantry(world, at, 5.0)
	var moved := 0.0
	var peak2 := 0.0
	for k in 40:
		await world.get_tree().physics_frame
		if not is_instance_valid(man):
			break
		peak2 = maxf(peak2, man.body._fl.length())
		moved = maxf(moved, Vector2(man.global_position.x - p0.x, man.global_position.z - p0.z).length())
		if k == 5 and _fl_shot != "":
			await _fl_photo("flinch_blast", man.global_position - man.global_transform.basis.z * 4.0
				+ Vector3(0, 1.4, 0), man.global_position + Vector3(0, 1.0, 0))
	print("[flinch] a blast 4 m off: thrown %.2f rad, shoved %.2f m" % [peak2, moved])
	if peak2 < 0.08:
		bad.append("no flinch from a blast beside him")
	if moved < 0.2:
		bad.append("a blast beside him did not move him")
	# the player, hit from in front
	var w: Walker = world.walker
	w.health = 10000.0
	var wc: Vector3 = w.global_position + Vector3(0, 1.25, 0)
	var wf: Vector3 = -w.global_transform.basis.z
	var wh: Vector2 = w.bullet_hit(wc + wf * 30.0, wc - wf * 2.0)
	if wh.x > 0.0:
		w.take_hit(30.0, man)
	var jp := 0.0
	var jb := -1.0
	for k in 90:
		await world.get_tree().physics_frame
		jp = maxf(jp, w._jolt.length())
		if jp > 0.01 and w._jolt.length() < 0.002 and jb < 0.0:
			jb = float(k) / float(Engine.physics_ticks_per_second)
	print("[flinch] the player hit (%s): view knocked %.3f rad, back after %.2f s" % [str(wh), jp, jb])
	if wh.x > 0.0 and jp < 0.02:
		bad.append("the player's view did not move when he was hit")
	print("[flinch] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region knife
## --knifetest (--knifeshot=DIR): the player's knife kills a man from behind and
## wounds one from in front; a soldier with the player in reach uses his.
var _kn_test := false

func tick_knife_test() -> void:
	if not _kn_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_kn_test = false
	_run_knife_test()

## Stand `man` in front of the player, `gap` metres off, facing away or not.
func _kn_place(man: Soldier, gap: float, away: bool) -> void:
	var w: Walker = world.walker
	var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
	var p: Vector3 = w.global_position + fwd * gap
	man.global_position = Vector3(p.x, w.global_position.y, p.z)
	man.yaw = w.yaw if away else w.yaw + PI
	man.health = 100.0
	man.armour = 0.0
	man.vel = Vector3.ZERO

func _run_knife_test() -> void:
	var bad: Array = []
	for k in 180:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var w: Walker = world.walker
	w.health = 10000.0
	var foes: Array = []
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).is_alive() and (sd as Soldier).team != w.side:
			foes.append(sd)
	if foes.size() < 3:
		print("[knife] RESULT: SKIPPED -- %d of the other side" % foes.size())
		world.get_tree().quit()
		return
	# 1: from behind, in first person: the knife has to be on the screen
	# while it goes in, and the head out of the view but in the shadow
	w.third = false
	var a: Soldier = foes[0]
	_kn_place(a, 1.3, true)
	a.set_process(false)
	await world.get_tree().physics_frame
	w._melee_t = 0.0
	w.melee_landed = false
	var knife_seen := 0
	var knife_out := 0
	var knife_low := 1.0
	for k in 40:
		await world.get_tree().physics_frame
		var kn: MeshInstance3D = w.body._knife
		# from the thrust to the pull back (drawn from the hip below the frame)
		if w._melee_t >= 0.38 and w._melee_t <= 0.60 and kn != null and kn.visible:
			knife_out += 1
			# the blade's point, and the grip: both in the frame
			var tip: Vector3 = kn.global_transform * Vector3(0, -0.25, 0)
			var vs: Vector2 = w.cam.get_viewport().get_visible_rect().size
			if w.cam.is_position_in_frustum(tip) and w.cam.is_position_in_frustum(kn.global_position):
				var sp: Vector2 = w.cam.unproject_position(tip)
				knife_low = minf(knife_low, 1.0 - sp.y / vs.y)
				knife_seen += 1
		if k == 12 and _fl_shot != "":
			await _fl_photo("knife_back", w.global_position + Vector3(0, 1.6, 0)
				+ Basis(Vector3.UP, w.yaw) * Vector3(2.6, 0.2, -0.8), w.global_position + Vector3(0, 1.1, 0)
				+ Basis(Vector3.UP, w.yaw) * Vector3(0, 0, -0.8))
	print("[knife] first person: the knife on the screen %d of %d frames it was out, at least %.0f%% up from the bottom" % [
		knife_seen, knife_out, knife_low * 100.0])
	if knife_out == 0 or knife_seen < knife_out:
		bad.append("the knife was not on the screen in first person")
	elif knife_low < 0.3:
		bad.append("the knife went in down at the bottom edge of the screen")
	var head_ok := true
	for m in w.body._head_meshes:
		var g := m as GeometryInstance3D
		if g != null and (not g.visible or g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY):
			head_ok = false
	print("[knife] first person: the head drawn into the shadow only: %s" % head_ok)
	if not head_ok:
		bad.append("in first person the head casts no shadow, or is drawn")
	var a_dead: bool = not is_instance_valid(a) or not a.is_alive()
	print("[knife] the player, from behind at 1.3 m: %s" % ("killed him" if a_dead else "he has %.0f left" % a.health))
	if not a_dead:
		bad.append("a stab in the back did not kill")
	# 2: from in front
	var b: Soldier = foes[1]
	_kn_place(b, 1.3, false)
	b.set_process(false)
	await world.get_tree().physics_frame
	w._melee_t = 0.0
	w.melee_landed = false
	var peak := 0.0
	for k in 40:
		await world.get_tree().physics_frame
		if is_instance_valid(b):
			peak = maxf(peak, b.body._fl.length())
	var b_left: float = b.health if is_instance_valid(b) and b.is_alive() else 0.0
	print("[knife] the player, from in front: %.0f of 100 left, thrown %.2f rad" % [b_left, peak])
	if b_left > 60.0 and is_instance_valid(b) and b.is_alive():
		bad.append("a stab from the front hardly hurt")
	if is_instance_valid(b):
		b.set_process(true)
	# 3: a soldier with the player in reach
	var c: Soldier = foes[2]
	_kn_place(c, 1.2, false)
	c.target = w
	c.state = Soldier.FIGHT
	var h0: float = w.health
	var stabbed := false
	for k in 120:
		await world.get_tree().physics_frame
		if not is_instance_valid(c):
			break
		if c._melee_t >= 0.0:
			stabbed = true
		if k == 20 and _fl_shot != "" and stabbed:
			await _fl_photo("knife_ai", w.global_position + Vector3(0, 1.7, 0)
				+ Basis(Vector3.UP, w.yaw) * Vector3(2.4, 0.2, -0.6), w.global_position + Vector3(0, 1.1, 0)
				+ Basis(Vector3.UP, w.yaw) * Vector3(0, 0, -0.6))
	print("[knife] a soldier with the player in reach: %s; the player lost %.0f" % [
		"stabbed" if stabbed else "did not use his knife", h0 - w.health])
	if not stabbed:
		bad.append("a soldier in arm's reach did not use his knife")
	elif h0 - w.health < 15.0:
		# what reaches the player is scaled by his armour (`_through_armour`)
		bad.append("the soldier's stab did not hurt the player")
	print("[knife] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region gundeath
## --gundeath: the man left standing in the street while the player is on a
## gunship's guns is killed (and then, a second time, simply goes): either
## way the player comes back on foot in the town, not in the aircraft parked
## at the start of the match.
var _gd_test := false

func tick_gundeath_test() -> void:
	if not _gd_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_gd_test = false
	_run_gundeath_test()

func _gd_check(tag: String, bad: Array) -> void:
	var w: Walker = world.walker
	# up and well, and the deploy screen up over him as after any death
	var ok: bool = world.on_foot and is_instance_valid(w) and not w.dead \
		and not is_instance_valid(world.crew.station_walker)
	if is_instance_valid(w):
		print("[gundeath]   dead %s visible %s processing %s deploy screen %s, the parked aircraft is %s" % [
			w.dead, w.visible, w.is_processing(),
			is_instance_valid(world.deploy_ui) and world.deploy_ui.visible,
			"the player" if world.player == world.cqb_parked and not world.on_foot else "not in use"])
	var near: float = -1.0
	if is_instance_valid(w):
		near = Vector2(w.global_position.x - world.cqb.centre.x, w.global_position.z - world.cqb.centre.y).length()
	print("[gundeath] %s: on foot %s, man %s, %.0f m from the middle of town, gunship %s, view %s" % [
		tag, world.on_foot, "alive" if ok else "NOT BACK", near,
		"up" if is_instance_valid(world.called_gunship) else "gone",
		"his" if is_instance_valid(w) and is_instance_valid(w.cam) and w.cam.current else "NOT his"])
	if not ok or near > 400.0:
		bad.append("%s: not back on foot in the town" % tag)

func _gd_board() -> bool:
	var c3 := Vector3(world.cqb.centre.x, 0.0, world.cqb.centre.y)
	c3.y = Sim.height_at(c3.x, c3.z)
	if not world.street_fight.cqb_gunship(c3, "ac130"):
		return false
	var t0 := Time.get_ticks_msec()
	while not is_instance_valid(world.crew.station_walker) and Time.get_ticks_msec() - t0 < 90000:
		await world.get_tree().physics_frame
	return is_instance_valid(world.crew.station_walker)

func _run_gundeath_test() -> void:
	var bad: Array = []
	for k in 180:
		await world.get_tree().physics_frame
	# 1: killed at the guns' foot
	if not await _gd_board():
		print("[gundeath] RESULT: SKIPPED -- never got on the guns")
		world.get_tree().quit()
		return
	(world.crew.station_walker as Walker).take_hit(100000.0, null)
	for k in Engine.physics_ticks_per_second * 6:
		await world.get_tree().physics_frame
	_gd_check("killed while on the guns", bad)
	# 2: gone, without a death
	for k in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	if await _gd_board():
		var sw: Node = world.crew.station_walker
		sw.queue_free()
		for k in Engine.physics_ticks_per_second * 3:
			await world.get_tree().physics_frame
		_gd_check("gone while on the guns", bad)
	else:
		bad.append("could not get on the guns a second time")
	print("[gundeath] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region ragshot
## --ragshot: a body already down is moved by a round through it and thrown
## by a blast beside it.
var _rs_test := false

func tick_ragshot_test() -> void:
	if not _rs_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_rs_test = false
	_run_ragshot_test()

func _rs_core(rd: Ragdoll) -> Ragdoll.Limb:
	return rd.bodies.get("torso", rd.bodies.get("pelvis", null))

func _run_ragshot_test() -> void:
	var bad: Array = []
	for k in 180:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var man: Soldier = null
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).is_alive():
			man = sd
			break
	if man == null:
		print("[ragshot] RESULT: SKIPPED -- no soldier")
		world.get_tree().quit()
		return
	var n0: int = Ragdoll.live.size()
	var other_side: int = 1 - man.team
	# a round, so he falls whole
	var chest: Vector3 = man.global_position + Vector3(0, 1.2, 0)
	var fwd: Vector3 = -man.global_transform.basis.z
	man.armour = 0.0
	man.health = 50.0
	man.bullet_hit(chest + fwd * 20.0, chest - fwd * 2.0)
	man.take_hit(60.0, world.walker)
	for k in Engine.physics_ticks_per_second * 3:
		await world.get_tree().physics_frame
	if Ragdoll.live.size() <= n0:
		print("[ragshot] RESULT: SKIPPED -- no body left")
		world.get_tree().quit()
		return
	var rd: Ragdoll = Ragdoll.live[Ragdoll.live.size() - 1]
	var core: Ragdoll.Limb = _rs_core(rd)
	var p0: Vector3 = core.global_position
	# a round through the middle of him, from up and to the side
	var t := Tracer.new()
	t.small = true
	t.team = other_side
	t.dmg = 35.0
	var src: Vector3 = p0 + Vector3(-6.0, 4.0, 0.0)
	t.vel = (p0 - src).normalized() * 900.0
	world.add_child(t)
	t.global_position = src
	var peak := 0.0
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
		if is_instance_valid(core):
			peak = maxf(peak, core.linear_velocity.length())
	var moved: float = core.global_position.distance_to(p0) if is_instance_valid(core) else 0.0
	print("[ragshot] a round through the body: chest up to %.2f m/s, moved %.2f m" % [peak, moved])
	if peak < 0.3:
		bad.append("a round through a body did not move it")
	# a blast three metres off
	for k in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	var p1: Vector3 = core.global_position
	Effects._blast_infantry(world, p1 + Vector3(3.0, 0.3, 0.0), 6.0)
	var peak2 := 0.0
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
		if is_instance_valid(core):
			peak2 = maxf(peak2, core.linear_velocity.length())
	var moved2: float = core.global_position.distance_to(p1) if is_instance_valid(core) else 0.0
	print("[ragshot] a blast 3 m off: chest up to %.2f m/s, thrown %.2f m" % [peak2, moved2])
	if moved2 < 0.5:
		bad.append("a blast beside a body did not throw it")
	# a burst into him as he lies: fifteen rounds in half a second, on every
	# limb, and he must neither whirl nor be flung, and must come to rest
	for i in 150:
		await world.get_tree().physics_frame
	var rb: Ragdoll = null
	for x in Ragdoll.live:
		if is_instance_valid(x):
			rb = x
	var spin := 0.0
	# spin held, not a hand's knock against the ground: the fastest any limb
	# turns on average over a quarter of a second
	var spin_win: Dictionary = {}
	var fast := 0.0
	var still_at := -1.0
	if rb != null:
		var limbs: Array = rb.bodies.keys()
		for f in 300:
			if f < 30 and f % 2 == 0 :
				var k: String = String(limbs[(f >> 1) % limbs.size()])
				var lb: Ragdoll.Limb = rb.bodies[k]
				if is_instance_valid(lb):
					rb.struck(k, lb.global_position + Vector3(0.03, 0.05, 0.0), Vector3(1, -0.2, 0.3), 35.0)
			await world.get_tree().physics_frame
			var top := 0.0
			for k2 in rb.bodies:
				var o: Ragdoll.Limb = rb.bodies[k2]
				if is_instance_valid(o):
					var win: Array = spin_win.get(k2, [])
					win.append(o.angular_velocity.length())
					if win.size() > 30:
						win.pop_front()
					spin_win[k2] = win
					if win.size() == 30:
						var sum := 0.0
						for v in win:
							sum += float(v)
						spin = maxf(spin, sum / 30.0)
					fast = maxf(fast, o.linear_velocity.length())
					top = maxf(top, o.linear_velocity.length())
			if f > 30 and still_at < 0.0 and top < 0.4:
				still_at = (f - 30) / 60.0
	print("[ragshot] a burst of 15: fastest limb %.2f m/s, held spin up to %.1f rad/s, at rest %s" % [fast, spin,
		"%.1f s after" % still_at if still_at >= 0.0 else "NEVER"])
	if fast > 9.5 or spin > 10.0:
		bad.append("a burst flung or spun the body")
	if still_at < 0.0:
		bad.append("the body did not come to rest after a burst")
	print("[ragshot] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region ragpop
## --ragpop: bodies thrown into the air with nothing gone off. Men killed
## with an arm inside a parked car's box, a man killed standing on a body,
## and a body already lying where a car's box is put down as the player comes
## near. None of them may go up.
var _rag_pop := false

func tick_rag_pop() -> void:
	if not _rag_pop or not is_instance_valid(world.cqb):
		return
	_rag_pop = false
	_run_rag_pop()

func _rp_kill(man: Soldier, at: Vector3, fwd: Vector3) -> Ragdoll:
	man.global_position = at
	await world.get_tree().physics_frame
	man.global_position = at
	var n0: int = Ragdoll.live.size()
	var chest: Vector3 = at + Vector3(0, 1.2, 0)
	man.armour = 0.0
	man.health = 30.0
	man.bullet_hit(chest - fwd * 20.0, chest + fwd * 2.0)
	man.take_hit(35.0, world.walker)
	await world.get_tree().physics_frame
	for j in range(n0, Ragdoll.live.size()):
		if is_instance_valid(Ragdoll.live[j]):
			return Ragdoll.live[j]
	return null

## How far up `rd` goes over `secs`, his trunk that is (a leg swings up as he goes over
## backwards), and how fast any limb of him climbs.
func _rp_watch(rd: Ragdoll, secs: float) -> Vector2:
	var start: float = rd.him.middle().y
	var rise := 0.0
	var climb := 0.0
	for f in int(secs * Engine.physics_ticks_per_second):
		await world.get_tree().physics_frame
		if not is_instance_valid(rd):
			break
		rise = maxf(rise, rd.him.middle().y - start)
		for k in rd.bodies:
			climb = maxf(climb, (rd.bodies[k] as Ragdoll.Limb).linear_velocity.y)
	return Vector2(rise, climb)

func _run_rag_pop() -> void:
	for k in 180:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var men: Array = []
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).is_alive():
			men.append(sd)
	var cars: Array = []
	for ts in TownSet.live:
		for pr in (ts as TownSet).props:
			if String(pr[0]) == "car":
				cars.append(pr)
	print("[ragpop] %d men, %d cars" % [men.size(), cars.size()])
	var bad: Array = []
	var worst := Vector2.ZERO
	var mi := 0
	# 1: killed against a car, his arm in its box, falling away from it and into it
	for ci in mini(3, cars.size()):
		var pr: Array = cars[ci]
		var at: Vector3 = pr[1]
		var side := Basis(Vector3.UP, float(pr[2])).x
		world.obstacles.pin(at)
		var foot := at + side * 0.95
		foot.y = Sim.height_at(foot.x, foot.z)
		var rd: Ragdoll = await _rp_kill(men[mi], foot, -side if ci % 2 else side)
		mi += 1
		if rd == null:
			continue
		var w: Vector2 = await _rp_watch(rd, 3.0)
		print("[ragpop] against car %d: up %.2f m, climbing at most %.1f m/s" % [ci, w.x, w.y])
		worst = Vector2(maxf(worst.x, w.x), maxf(worst.y, w.y))
	# 2: killed standing on a body
	var under: Ragdoll = await _rp_kill(men[mi], _rp_open(), Vector3.FORWARD)
	mi += 1
	for f in 180:
		await world.get_tree().physics_frame
	if under != null:
		var core: Node3D = under.bodies.get("pelvis", under.bodies.get("torso"))
		var p: Vector3 = core.global_position
		var on: Ragdoll = await _rp_kill(men[mi], Vector3(p.x, Sim.height_at(p.x, p.z), p.z), Vector3.RIGHT)
		mi += 1
		if on != null:
			var w2: Vector2 = await _rp_watch(on, 3.0)
			var w3: Vector2 = await _rp_watch(under, 0.1)
			print("[ragpop] on another body: up %.2f m, climbing at most %.1f m/s" % [w2.x, w2.y])
			worst = Vector2(maxf(worst.x, w2.x), maxf(worst.y, maxf(w2.y, w3.y)))
	# 3: a body lying where a car's box comes down as the viewer comes near
	for ci in range(3, mini(6, cars.size())):
		var pr2: Array = cars[ci]
		var at2: Vector3 = pr2[1]
		world.obstacles.pin(at2 + Vector3(3000, 0, 3000))
		await world.get_tree().physics_frame
		var foot2 := at2 + Basis(Vector3.UP, float(pr2[2])).x * 0.6
		foot2.y = Sim.height_at(foot2.x, foot2.z)
		var rd3: Ragdoll = await _rp_kill(men[mi], foot2, Vector3.FORWARD)
		mi += 1
		if rd3 == null:
			continue
		for f in 150:
			await world.get_tree().physics_frame
		world.obstacles.pin(at2)
		var w4: Vector2 = await _rp_watch(rd3, 3.0)
		print("[ragpop] car's box put down round a body: up %.2f m, climbing at most %.1f m/s" % [w4.x, w4.y])
		worst = Vector2(maxf(worst.x, w4.x), maxf(worst.y, w4.y))
	world.obstacles.unpin()
	if worst.x > 0.25:
		bad.append("a body went %.2f m up" % worst.x)
	if worst.y > 4.0:
		bad.append("a limb climbed at %.1f m/s" % worst.y)
	print("[ragpop] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

## Open ground in town, nothing standing on it.
func _rp_open() -> Vector3:
	var c: Vector2 = world.cqb.centre
	for i in 400:
		var x: float = c.x + randf_range(-80, 80)
		var z: float = c.y + randf_range(-80, 80)
		var g: float = Sim.height_at(x, z)
		if Obstacles.blocks(Vector3(x, g + 0.5, z), 2.5) < 0 and Obstacles.floor_under(x, z, g + 3.0) <= g + 0.05:
			return Vector3(x, g, z)
	return Vector3(c.x, Sim.height_at(c.x, c.y), c.y)
#endregion

#region ragstress
## --ragstress: a dozen men killed every way a man is killed in the street --
## light rounds and heavy, from every side, some on the storeys of buildings --
## then shot again as they lie, in bursts, and blasts let off beside some.
## No limb may whirl, none be flung, and none go into the floor or the ground.
var _rag_stress := false

func tick_rag_stress() -> void:
	if not _rag_stress or not is_instance_valid(world.cqb):
		return
	_rag_stress = false
	_run_rag_stress()

## A storey's floor somewhere in town: where a floor is well over the ground.
func _rs_storeys(n: int) -> Array:
	var out: Array = []
	var c: Vector2 = world.cqb.centre
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 4000:
		if out.size() >= n:
			break
		var x: float = c.x + rng.randf_range(-260, 260)
		var z: float = c.y + rng.randf_range(-260, 260)
		var g: float = Sim.height_at(x, z)
		var fl: float = Obstacles.floor_under(x, z, g + 7.5)
		if fl > g + 2.5 and fl < g + 7.5:
			# and the floor goes on a metre and a half every way
			var whole := true
			for d in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
				if absf(Obstacles.floor_under(x + d.x, z + d.y, fl + 0.5) - fl) > 0.05:
					whole = false
			if whole:
				out.append(Vector3(x, fl, z))
	return out

func _run_rag_stress() -> void:
	var bad: Array = []
	for k in 180:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var men: Array = []
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).is_alive():
			men.append(sd)
		if men.size() >= 12:
			break
	var up: Array = _rs_storeys(4)
	print("[ragstress] %d men, %d of them put on a storey" % [men.size(), up.size()])
	var amounts := [35.0, 60.0, 120.0, 240.0]
	var n0: int = Ragdoll.live.size()
	for i in men.size():
		var man: Soldier = men[i]
		if i < up.size():
			man.global_position = up[i]
			for f in 3:
				await world.get_tree().physics_frame
		var ang: float = TAU * float(i) / men.size()
		var fwd := Vector3(sin(ang), 0.0, cos(ang))
		var chest: Vector3 = man.global_position + Vector3(0, 1.2 if i % 3 else 0.5, 0)
		man.armour = 0.0
		man.health = 30.0
		man.bullet_hit(chest - fwd * 20.0, chest + fwd * 2.0)
		man.take_hit(float(amounts[i % amounts.size()]), world.walker)
	await world.get_tree().physics_frame
	var rags: Array = []
	for j in range(n0, Ragdoll.live.size()):
		var r: Ragdoll = Ragdoll.live[j]
		if is_instance_valid(r):
			rags.append(r)
	print("[ragstress] %d bodies" % rags.size())
	var spin := 0.0
	var spin_where := ""
	# after he is down: what shots and blasts into the body do
	var spin_late := 0.0
	# thrown by a blast: a fall again
	var spin_blast := 0.0
	var spin_log: Dictionary = {}
	var fast := 0.0
	var sunk := 0.0
	var sunk_where := ""
	var wins: Dictionary = {}
	var frames: int = Engine.physics_ticks_per_second * 9
	for f in frames:
		# at three seconds a burst into each, at five a blast by every third
		# at seven, real rounds: a rifle burst into each from wherever, and a
		# shotgun's eight pellets at once into every other one
		if f >= 420 and f < 450 and f % 3 == 0:
			for ri in rags.size():
				var r5: Ragdoll = rags[ri]
				if is_instance_valid(r5):
					var c5: Ragdoll.Limb = _rs_core(r5)
					if c5 != null:
						var n_r: int = 8 if (ri % 2 == 0 and f == 420) else 1
						for pi in n_r:
							var src5: Vector3 = c5.global_position + Vector3(randf_range(-8, 8), randf_range(1.0, 5.0), randf_range(-8, 8))
							var t5 := Tracer.new()
							t5.small = true
							t5.team = 0 if f % 6 == 0 else 1
							t5.dmg = 35.0
							t5.vel = (c5.global_position + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)) - src5).normalized() * 900.0
							world.add_child(t5)
							t5.global_position = src5
		if f >= 180 and f < 210 and f % 2 == 0:
			for r in rags:
				if is_instance_valid(r):
					var ks: Array = (r as Ragdoll).bodies.keys()
					var k: String = String(ks[(f >> 1) % ks.size()])
					var lb: Ragdoll.Limb = r.bodies[k]
					if is_instance_valid(lb):
						r.struck(k, lb.global_position + Vector3(0.04, 0.06, 0.0), Vector3(randf_range(-1, 1), -0.3, randf_range(-1, 1)), 60.0)
		if f == 300:
			for ri in rags.size():
				var r2: Ragdoll = rags[ri]
				if ri % 3 == 0 and is_instance_valid(r2):
					var c2: Ragdoll.Limb = _rs_core(r2)
					if c2 != null:
						Ragdoll.blast(c2.global_position + Vector3(2.0, 0.3, 1.0), 8.0)
		await world.get_tree().physics_frame
		for ri in rags.size():
			var r3: Ragdoll = rags[ri]
			if not is_instance_valid(r3):
				continue
			for k3 in r3.bodies:
				var o: Ragdoll.Limb = r3.bodies[k3]
				# (an arm that has come off turns over and over in the air: nothing holds it)
				if not is_instance_valid(o) or not r3.only.is_empty():
					continue
				var key: String = "%d:%s" % [ri, k3]
				var w3: Array = wins.get(key, [])
				w3.append(o.angular_velocity.length())
				if w3.size() > 30:
					w3.pop_front()
				wins[key] = w3
				if w3.size() == 30:
					var sum := 0.0
					for v in w3:
						sum += float(v)
					var held: float = sum / 30.0
					if f >= 150 and (f < 300 or f >= 420):
						spin_late = maxf(spin_late, held)
					elif f >= 300 and f < 420:
						spin_blast = maxf(spin_blast, held)
					if held > spin:
						spin = held
						spin_where = "body %d %s at %.2f s (amount %.0f%s)" % [ri, k3, float(f) / 120.0,
							float(amounts[ri % amounts.size()]), ", storey" if ri < up.size() else ""]
					if held > 10.0:
						var band: int = f >> 5
						if not spin_log.has("%d:%d" % [ri, band]):
							spin_log["%d:%d" % [ri, band]] = true
							print("[ragstress]   whirl: body %d %s %.1f at %.2f s" % [ri, k3, held, float(f) / 120.0])
				fast = maxf(fast, o.linear_velocity.length())
				var q: Vector3 = o.global_position
				var under: float = maxf(Sim.height_at(q.x, q.z), Obstacles.floor_under(q.x, q.z, q.y))
				# its middle under the floor by more than half a limb is in it
				if under - q.y > sunk and f > 20:
					sunk = under - q.y
					sunk_where = "body %d %s%s, %.2f m under at %.1f s" % [ri, k3,
						" (on a storey)" if ri < up.size() else "", sunk, float(f) / 120.0]
	print("[ragstress] fastest limb %.2f m/s, held spin up to %.1f rad/s: %s" % [fast, spin, spin_where])
	print("[ragstress] once down: shot into, held spin up to %.1f rad/s; thrown by a blast, %.1f" % [spin_late, spin_blast])
	print("[ragstress] deepest any limb went into what is under it: %s" % (sunk_where if sunk > 0.0 else "never"))
	var still := 0
	for r4 in rags:
		if not is_instance_valid(r4):
			continue
		var rest := true
		for k4 in r4.bodies:
			var o4: Ragdoll.Limb = r4.bodies[k4]
			if is_instance_valid(o4) and o4.linear_velocity.length() > 0.4:
				rest = false
		if rest:
			still += 1
	print("[ragstress] %d of %d at rest at the end" % [still, rags.size()])
	if fast > 12.0:
		bad.append("a limb was flung at %.1f m/s" % fast)
	# Going down an arm slaps the ground and the hips roll over at ten or so;
	# out of control was twenty-four to forty. Lying there, shot or thrown,
	# less.
	if spin > 14.0:
		bad.append("a limb whirled at %.1f rad/s as he fell" % spin)
	if spin_late > 10.0:
		bad.append("a limb whirled at %.1f rad/s under shots" % spin_late)
	if spin_blast > 14.0:
		bad.append("a limb whirled at %.1f rad/s thrown by a blast" % spin_blast)
	if sunk > 0.35:
		bad.append("a body went into the floor: " + sunk_where)
	if still < rags.size() - 1:
		bad.append("only %d of %d bodies came to rest" % [still, rags.size()])
	print("[ragstress] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region binotest
## --binotest: B on foot puts the binoculars up and they stay up, and no key
## a man on foot uses does two things on foot.
var _bino_test := false

func tick_bino_test() -> void:
	if not _bino_test or not is_instance_valid(world.walker) or not is_instance_valid(world.walker.body):
		return
	_bino_test = false
	_run_bino_test()

func _press(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		await world.get_tree().physics_frame

func _run_bino_test() -> void:
	var bad: Array = []
	for i in 90:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	await _press(KEY_B)
	for i in 40:
		await world.get_tree().physics_frame
	print("[bino] after B: binos %s, glass %.2f, knife %s" % [w.binos, w._bino, "swinging" if w._melee_t >= 0.0 else "still"])
	if not w.binos or w._bino < 0.9:
		bad.append("B did not put the binoculars up")
	await _press(KEY_B)
	for i in 40:
		await world.get_tree().physics_frame
	if w.binos:
		bad.append("B again did not put them down")
	# the knife on its own key, and the binoculars left alone by it
	await _press(KEY_T)
	for i in 3:
		await world.get_tree().physics_frame
	print("[bino] after T: knife %s, binos %s" % ["swinging" if w._melee_t >= 0.0 or w.melee_landed else "still", w.binos])
	if w.binos:
		bad.append("the knife key put the binoculars up")
	# no two of the things done on foot on one key
	var foot := [&"bay", &"melee", &"grenade", &"flashbang", &"pickup", &"prone", &"crouch",
		&"reload", &"fire_mode", &"camera", &"interact", &"cover"]
	var seen := {}
	for act in foot:
		if not InputMap.has_action(act):
			continue
		for ev in InputMap.action_get_events(act):
			if ev is InputEventKey:
				var kc: int = (ev as InputEventKey).keycode
				if kc == 0:
					kc = (ev as InputEventKey).physical_keycode
				if seen.has(kc):
					bad.append("%s and %s are both on %s" % [seen[kc], act, OS.get_keycode_string(kc)])
				seen[kc] = act
	print("[bino] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region deployhold
## --deployhold: pausing and resuming in the fight never puts the deploy
## (loadout) screen up over a man who is already in it.
var _dh_test := false

func tick_deployhold_test() -> void:
	if not _dh_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_dh_test = false
	_run_deployhold_test()

func _run_deployhold_test() -> void:
	var bad: Array = []
	for k in 120:
		await world.get_tree().physics_frame
	if not is_instance_valid(world.deploy_ui):
		world.deploy_ui = DeployMenu.new()
		world.menu.get_parent().add_child(world.deploy_ui)
	world.deploy_ui.visible = false
	var ctl = world.controls
	# 1: left set from a deploy screen that was up at some earlier pause
	ctl._deploy_held = true
	ctl.deploy_yield(true)
	ctl.deploy_yield(false)
	print("[deployhold] in the fight, held left over: screen %s" % ("UP" if world.deploy_ui.visible else "shut"))
	if world.deploy_ui.visible:
		bad.append("the loadout screen came back up over a man in the fight")
	# 2: up when paused, and the man went in before the resume
	world.deploy_ui.visible = true
	ctl.deploy_yield(true)
	world.walker.shelter(false)
	world.walker.set_physics_process(true)
	ctl.deploy_yield(false)
	print("[deployhold] gone in under the pause: screen %s" % ("UP" if world.deploy_ui.visible else "shut"))
	if world.deploy_ui.visible:
		bad.append("the loadout screen came back up after he had gone in")
	# 3: still waiting to go in: it comes back
	world.walker.shelter(true)
	world.walker.set_physics_process(false)
	world.deploy_ui.visible = true
	ctl.deploy_yield(true)
	ctl.deploy_yield(false)
	print("[deployhold] still waiting: screen %s" % ("UP" if world.deploy_ui.visible else "shut"))
	if not world.deploy_ui.visible:
		bad.append("the deploy screen did not come back for a man still waiting")
	world.deploy_ui.visible = false
	print("[deployhold] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region ridedeath
## --ridedeath: killed in a street fight while the view rides one of his own
## rounds, the view comes back to him going down -- not to the chase camera,
## sitting on whatever aeroplane is parked at the field.
var _ride_death := false

func tick_ride_death() -> void:
	if not _ride_death or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_ride_death = false
	_run_ride_death()

func _run_ride_death() -> void:
	for k in 180:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	var t := Tracer.new()
	t.small = true
	t.team = 0
	t.dmg = 35.0
	t.vel = Vector3(0, 0.2, -1).normalized() * 300.0
	t.life = 3.0
	world.add_child(t)
	t.global_position = w.global_position + Vector3(0, 30.0, 0)
	world._ride(t)
	for k in 10:
		await world.get_tree().physics_frame
	var riding: bool = world.get_viewport().get_camera_3d() == world.cam
	w.take_hit(500.0, null)
	var cams: Dictionary = {}
	for k in 400:
		await world.get_tree().physics_frame
		var c: Camera3D = world.get_viewport().get_camera_3d()
		var who: String = "his own" if c == w.cam else ("the chase camera" if c == world.cam else str(c))
		cams[who] = true
	var last: Camera3D = world.get_viewport().get_camera_3d()
	var subj: Variant = world.cam.get("target")
	print("[ridedeath] riding the round: %s; killed; cameras since: %s; at the end: %s (chase camera on %s)" % [
		riding, ", ".join(cams.keys()), "his own" if last == w.cam else str(last), str(subj)])
	var ok: bool = riding and last == w.cam
	print("[ridedeath] RESULT: %s" % ("ok" if ok else "FAILED -- the view did not come back to him"))
	world.get_tree().quit()
#endregion

#region glass
## --glasstest: windows are shot out -- a car's screen and its side windows,
## a lorry's, and the windows of the floors over the ground floor -- and no
## window upstairs has a wall inside standing across it. And a window goes with
## the wall it is set in, when that is what is shot away.
var _glass_test := false

func tick_glass_test() -> void:
	if not _glass_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_glass_test = false
	_run_glass_test()

## Fire a round square through pane `p`, from outside it; did it break?
func _gt_shoot(p: Array) -> bool:
	var node: Node = p[0]
	var c: Vector3 = p[1]
	var n: Vector3 = _gt_out(p)
	var src: Vector3 = c + n * 12.0
	world.obstacles.pin(c)
	# from the street, not from inside the house over the road
	var clear: float = Obstacles.segment(c + n * 0.3, src)
	if clear < 1.0:
		print("[glass]   (something stands %.1f m out from it: fired from nearer)" % (0.3 + 11.7 * clear))
		src = c + n * maxf(0.3 + 11.7 * clear - 0.3, 0.5)
	var t := Tracer.new()
	t.small = true
	t.team = 1
	t.dmg = 35.0
	t.vel = (c - src).normalized() * 900.0
	world.add_child(t)
	t.global_position = src
	for k in 30:
		await world.get_tree().physics_frame
	return not is_instance_valid(node) or (node as Node).is_queued_for_deletion()

## Shoot the wall beside window `p` away and leave the glass alone; did it go too?
func _gt_wall(p: Array) -> bool:
	var node: Node = p[Glass.NODE]
	var beside: Vector3 = (p[Glass.MID] as Vector3) + (p[Glass.ALONG] as Vector3) * (float(p[Glass.HALF_W]) + 0.12)
	for k in 30:
		var id: int = Obstacles.hit(beside)
		if id < 0:
			break
		BuildingShell.chip(id, beside, -_gt_out(p), 60.0)
	if Obstacles.hit(beside) >= 0:
		return false
	await world.get_tree().physics_frame
	await world.get_tree().physics_frame
	return not is_instance_valid(node) or node.is_queued_for_deletion()

## Pane `p`'s normal, turned out of what it is in: away from the middle of
## the vehicle, or of the building.
func _gt_out(p: Array) -> Vector3:
	var n: Vector3 = p[2]
	var c: Vector3 = p[1]
	var par: Node3D = (p[0] as Node).get_parent() as Node3D
	var mid: Vector3 = par.global_position
	var sh := par.get_parent() as BuildingShell
	if sh != null:
		mid = sh.frame.origin
	var flat := Vector3(c.x - mid.x, 0.0, c.z - mid.z)
	return n if n.dot(flat) >= 0.0 else -n

func _run_glass_test() -> void:
	var bad: Array = []
	for k in 240:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var cars: Array = []
	var lorries: Array = []
	var upstairs: Array = []
	var ground: Array = []
	for p in Glass.all():
		if not is_instance_valid(p[0]):
			continue
		var par: Node = (p[0] as Node).get_parent()
		if (p[Glass.NODE] as Node).has_meta("pane"):
			# a car's has six or so; its first is the screen
			var m: Mesh = (par as MeshInstance3D).mesh
			if m != null and m.get_surface_count() > 1:
				cars.append(p)
			else:
				lorries.append(p)
		elif par.name == "Storey":
			upstairs.append(p)
		else:
			ground.append(p)
	print("[glass] panes: %d in cars, %d in lorries and buses, %d on the ground floors, %d upstairs" % [
		cars.size(), lorries.size(), ground.size(), upstairs.size()])
	if cars.is_empty():
		bad.append("no glass in any car")
	if upstairs.is_empty():
		bad.append("no glass upstairs")
	# a wall inside across a window upstairs: anything solid along the inside
	# of the wall, the width of the window, at its middle's height. From the
	# places a man stands to look out (`windows`), which the old code had too.
	var across := 0
	var n_win := 0
	for ts in TownSet.live:
		for h in (ts as TownSet)._hollowed:
			if h.size() <= 6 or not is_instance_valid(h[6]):
				continue
			var sh: BuildingShell = h[6]
			for k in range(1, sh.windows.size()):
				for sp in sh.windows[k]:
					var out_l: Vector3 = sp[1]
					var al_l := Vector3(-out_l.z, 0, out_l.x)
					# the spot is three quarters of a metre in from the window
					var q_l: Vector3 = (sp[0] as Vector3) + out_l * (0.75 - TownSet.WALL_T * 0.5 - 0.2) \
						+ Vector3(0, (BuildingShell.SILL + BuildingShell.HEAD) * 0.5, 0)
					var a: Vector3 = sh.frame * (q_l - al_l * 0.55)
					var b: Vector3 = sh.frame * (q_l + al_l * 0.55)
					n_win += 1
					if Obstacles.segment(a, b) < 1.0:
						across += 1
						if across <= 8:
							var hid: int = Obstacles.seg_id
							var what := "?"
							for st2 in sh.storeys:
								for pt in (st2 as Dictionary)["parts"]:
									if int(pt[2]) == hid:
										what = "%s size %s mid %s" % [pt[4], pt[0], pt[1]]
							var hc: Vector3 = Obstacles.centre_of(hid)
							print("[glass]   floor %d window at %s out %s: %s; box %d at %s (%s from this one), half %s, %.1f high, block %d at %s" % [
								k, sp[0], out_l, what, hid, hc, sh.frame.affine_inverse() * hc, Obstacles.half_of(hid),
								Obstacles.height_of(hid), sh.block_id, sh.frame.origin])
	print("[glass] windows upstairs with a wall inside across them: %d of %d" % [across, n_win])
	for ts in TownSet.live:
		print("[glass] pieces of furniture: %d in %d buildings" % [int((ts as TownSet).stats.get("furniture", 0)), (ts as TownSet)._hollowed.size()])
	if across > 0:
		bad.append("%d windows upstairs with a wall across them" % across)
	var tries: Array = []
	for i in mini(3, cars.size()):
		tries.append(["car pane %d" % i, cars[i * 7 % cars.size()]])
	if not lorries.is_empty():
		tries.append(["lorry or bus pane", lorries[0]])
	for i in mini(3, upstairs.size()):
		tries.append(["window upstairs %d" % i, upstairs[(i * 13) % upstairs.size()]])
	for shot in tries:
		var ok: bool = await _gt_shoot(shot[1])
		print("[glass] %s, %.1f m up: %s" % [shot[0], (shot[1][1] as Vector3).y - Sim.height_at((shot[1][1] as Vector3).x,
			(shot[1][1] as Vector3).z), "broke" if ok else "STILL THERE"])
		if not ok:
			bad.append("%s not broken" % shot[0])
	for shot in [["on the ground floor", ground], ["upstairs", upstairs]]:
		var some: Array = (shot[1] as Array).filter(func(p: Array) -> bool: return is_instance_valid(p[Glass.NODE]))
		var went: bool = not some.is_empty() and await _gt_wall(some[some.size() >> 1])
		print("[glass] the wall beside a window %s shot away: the window %s" % [shot[0], "went with it" if went else "IS STILL THERE"])
		if not went:
			bad.append("a window %s stayed without its wall" % shot[0])
	world.obstacles.unpin()
	print("[glass] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad.slice(0, 6))))
	world.get_tree().quit()
#endregion

#region race
## --racetest (with --preset=race): the course is laid, the others drive it
## ring to ring, and somebody gets to the finish.
var _race_test := false
## --raceself: your car driven round by the race's own driver, measuring how
## it holds the road -- slip, wheels off the ground, and the body in the ground.
var _race_self := false
## --railtest (--preset=race): a car driven at the side of a bridge stays on it.
var _rail_test := false
## --crashtest (--preset=race): your car driven into a house front, and then
## glanced off a bridge rail: does the car show it, does the house, and does
## the rail send it on along the deck rather than holding it.
var _crash_test := false

func tick_race_test() -> void:
	if not _race_test or not is_instance_valid(world.race) or world.race.racers.is_empty():
		return
	_race_test = false
	_run_race_test()

func _crash_drive(rc: Race) -> void:
	var tk: Tank = rc.me
	var bad: Array = []
	while rc.t < 0.2:
		await world.get_tree().physics_frame
	# into the nearest town, so its houses are opened up (`TownSet`)
	var sites: Array = world.scenery.sites
	var near_c := Vector2.INF
	for st in sites:
		var sc: Vector2 = st["c"]
		if near_c == Vector2.INF or sc.distance_to(Vector2(tk.global_position.x, tk.global_position.z)) \
				< near_c.distance_to(Vector2(tk.global_position.x, tk.global_position.z)):
			near_c = sc
	var into_town := Vector3(near_c.x, 0.0, near_c.y)
	into_town.y = Sim.height_at(into_town.x, into_town.z)
	for k in Engine.physics_ticks_per_second * 25:
		tk.global_position = into_town + Vector3(0, tk.rest_height() + 0.05, 0)
		tk.linear_velocity = Vector3.ZERO
		await world.get_tree().physics_frame
		var any := false
		for t in TownSet.live:
			if is_instance_valid(t) and t._hollowed.size() > 3:
				any = true
		if any and k > Engine.physics_ticks_per_second * 3:
			break
	# the nearest house with rooms in it
	var best: Array = []
	var best_d := INF
	for t in TownSet.live:
		if not is_instance_valid(t):
			continue
		for h in t._hollowed:
			if (h as Array).size() > 6 and is_instance_valid(h[6]):
				var c: Vector3 = h[3]
				var dd: float = c.distance_to(tk.global_position)
				if dd < best_d:
					best_d = dd
					best = h
	if best.is_empty():
		print("[crash] RESULT: FAILED -- no house to drive into")
		world.get_tree().quit()
		return
	var shell: BuildingShell = best[6]
	var c0: Vector3 = best[3]
	# square on to a long face, from fourteen metres out: clear of what is
	# across the street, for a lorry too
	var fr: Transform3D = shell.frame
	var face_n: Vector3 = fr.basis.z.normalized()
	var start: Vector3 = c0 + face_n * (shell.half.y + 14.0)
	start.y = Sim.height_at(start.x, start.z)
	var aim: Vector3 = -face_n
	aim.y = 0.0
	aim = aim.normalized()
	var glass0 := 0
	for g in tk.get_children():
		if String(g.name).begins_with("Glass") and (g as Node3D).visible:
			glass0 += 1
	var walls0: int = _walls_up(shell)
	var blocks0: int = _blocks_up(c0, 60.0)
	var hp0: float = tk.health
	var verts0: PackedVector3Array = (tk.get_node("Chassis") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	tk.global_transform = Transform3D(Basis(Vector3.UP, atan2(-aim.x, -aim.z)), start + Vector3(0, tk.rest_height() + 0.05, 0))
	tk.linear_velocity = aim * 20.0
	tk.angular_velocity = Vector3.ZERO
	tk.reset_physics_interpolation()
	Input.action_press(&"pitch_down")
	var deepest := INF
	for k in Engine.physics_ticks_per_second * 4:
		await world.get_tree().physics_frame
		deepest = minf(deepest, tk.global_position.dot(face_n))
	Input.action_release(&"pitch_down")
	var glass1 := 0
	for g in tk.get_children():
		if String(g.name).begins_with("Glass") and (g as Node3D).visible:
			glass1 += 1
	var verts1: PackedVector3Array = (tk.get_node("Chassis") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bent := 0
	var most := 0.0
	for i in mini(verts0.size(), verts1.size()):
		var dv: float = verts0[i].distance_to(verts1[i])
		if dv > 0.01:
			bent += 1
		most = maxf(most, dv)
	var fx := 0
	for ch in tk.get_children():
		if ch is Puffs and (ch as Puffs).emitting:
			fx += 1
	print("[crash] house at %s, %.0f m off: knocks %s" % [str(c0.round()), best_d, str(tk.crash_log)])
	print("[crash] %.0f kg: %d bays broken in, %.1f m past the wall's line" % [tk.mass,
		tk.crash_log.reduce(func(a, b): return a + int(b[2]), 0), c0.dot(face_n) + shell.half.y - deepest])
	print("[crash] car: health %.0f -> %.0f, %d of %d vertices bent (most %.2f m), glass %d -> %d, %d smoke/fire emitters" % [
		hp0, tk.health, bent, verts0.size(), most, glass0, glass1, fx])
	if tk.crash_log.is_empty():
		bad.append("never touched the house")
	elif int(tk.crash_log.reduce(func(a, b): return a + int(b[2]), 0)) == 0:
		bad.append("the house took nothing")
	if bent == 0:
		bad.append("no dent")
	if tk.health >= hp0:
		bad.append("the car took nothing")
	# and burning out against it: a car's fuel, not a bomb. The wall it is up
	# against may be holed; the house stands, and so does the street.
	var walls1: int = _walls_up(shell)
	# (put back nose to it: it bounces off, and rolls)
	var up_to: Vector3 = c0 + face_n * (shell.half.y + 2.5)
	up_to.y = Sim.height_at(up_to.x, up_to.z)
	tk.global_transform = Transform3D(Basis(Vector3.UP, atan2(-aim.x, -aim.z)), up_to + Vector3(0, tk.rest_height(), 0))
	tk.linear_velocity = Vector3.ZERO
	tk.angular_velocity = Vector3.ZERO
	tk.reset_physics_interpolation()
	await world.get_tree().physics_frame
	tk.apply_damage(9999.0)
	for k in Engine.physics_ticks_per_second * 5:
		await world.get_tree().physics_frame
	var walls2: int = _walls_up(shell)
	var blocks2: int = _blocks_up(c0, 60.0)
	print("[crash] blown up %.1f m from the house's middle: its walls %d -> %d rammed -> %d after, buildings standing within 60 m %d -> %d" % [
		Vector2(tk.global_position.x - c0.x, tk.global_position.z - c0.z).length(), walls0, walls1, walls2, blocks0, blocks2])
	if walls2 < walls0 * 0.75:
		bad.append("the house came down")
	if blocks2 < blocks0:
		bad.append("%d buildings flattened" % (blocks0 - blocks2))
	print("[crash] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()

## Bays of wall still up in `sh`; none if the block has gone.
func _walls_up(sh: Variant) -> int:
	if not is_instance_valid(sh) or Obstacles.gone(sh.block_id):
		return 0
	var n := 0
	for st in sh.storeys:
		for p in st["parts"]:
			if bool(p[3]) and String(p[4]) == "wall":
				n += 1
	return n

## Opened-up buildings still standing within `r` of `c`.
func _blocks_up(c: Vector3, r: float) -> int:
	var n := 0
	for t in TownSet.live:
		if not is_instance_valid(t):
			continue
		for h in t._hollowed:
			if (h as Array).size() > 6 and (h[3] as Vector3).distance_to(c) < r and _walls_up(h[6]) > 0:
				n += 1
	return n

func _rail_drive(rc: Race) -> void:
	var tk: Tank = rc.me
	var bad: Array = []
	# the middle of the highest stretch of deck on the course
	var best_i := -1
	var best_h := 0.0
	for i in rc.course.size():
		var p: Vector3 = rc.course[i]
		var h: float = p.y - Sim.height_at(p.x, p.z)
		if h > best_h and Sim.roads.deck_side(p.x, p.z, p.y) != Vector3.INF:
			best_h = h
			best_i = i
	if best_i < 0:
		print("[rail] RESULT: FAILED -- no deck on the course")
		world.get_tree().quit()
		return
	while rc.t < 0.2:
		await world.get_tree().physics_frame
	for side in [1.0, -1.0]:
		var p: Vector3 = rc.course[best_i]
		var dir: Vector3 = rc._dir_at(best_i)
		var rt := Vector3(-dir.z, 0.0, dir.x)
		# aimed fifty degrees off the line at the side, at speed
		var aim: Vector3 = (dir + rt * side * 1.2).normalized()
		# on the deck: `ground_pose` puts it on the field, in the valley under it
		tk.global_transform = Transform3D(Basis(Vector3.UP, atan2(-aim.x, -aim.z)),
			p - rt * side * 3.0 + Vector3(0, tk.rest_height() + 0.05, 0))
		tk.linear_velocity = aim * 25.0
		tk.angular_velocity = Vector3.ZERO
		tk.reset_physics_interpolation()
		print("[rail] put at %s, course point %s" % [str(tk.global_position), str(p)])
		Input.action_press(&"pitch_down")
		var worst := 0.0
		for k in Engine.physics_ticks_per_second * 3:
			await world.get_tree().physics_frame
			var q: Vector3 = tk.global_position
			var ds: Vector3 = Sim.roads.deck_side(q.x, q.z, q.y)
			if k < 6 or ds == Vector3.INF:
				print("[rail]   tick %d at %s, deck side %s, floor %.2f, ground %.1f" % [k, str(q), str(ds),
					Sim.roads.bridge_floor(q.x, q.z, q.y + 1.0), Sim.height_at(q.x, q.z)])
			if ds == Vector3.INF:
				worst = 99.0
				break
			worst = maxf(worst, ds.z)
			if k % 30 == 0:
				var hd: Vector3 = -tk.global_transform.basis.z
				print("[rail]   t %.2f: %.0f km/h, %.1f m out, heading %.0f deg off the deck, yaw rate %.0f deg/s, slip %.0f" % [
					float(k) / Engine.physics_ticks_per_second, tk.speed * 3.6, ds.z,
					rad_to_deg(Vector2(hd.x, hd.z).angle_to(Vector2(dir.x, dir.z))),
					rad_to_deg(tk.angular_velocity.y), _slip_deg(tk)])
		Input.action_release(&"pitch_down")
		var q2: Vector3 = tk.global_position
		print("[rail] health %.0f, alive %s" % [tk.health, str(tk.alive)])
		print("[rail] at the %s parapet, %.0f m up: furthest out %.1f m from the middle, %.0f km/h after, %.1f m over the deck" % [
			"right" if side > 0.0 else "left", best_h, worst, tk.speed * 3.6,
			q2.y - Sim.roads.bridge_floor(q2.x, q2.z, q2.y + 1.0)])
		if worst > 8.5:
			bad.append("went off the %s side" % ("right" if side > 0.0 else "left"))
	print("[rail] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()

func _race_self_drive(rc: Race) -> void:
	var tk: Tank = rc.me
	tk.scripted = true
	rc.autopilot = true
	for r in rc.racers:
		if r["tank"] == tk:
			r["at"] = 2
			r["skill"] = 1.0
			r["stuck"] = 0.0
	var slip_max := 0.0
	var slip_sum := 0.0
	var n := 0
	var dug_max := 0.0
	var dug_n := 0
	var air_n := 0
	var yaw_max := 0.0
	var t0 := Time.get_ticks_msec()
	var last := -100.0
	var b: AABB = tk.bounds
	var low: float = tk._wheel_r * 0.6
	var seen_max := 0.0
	var seen_n := 0
	var jolt: Array = []
	var jolt_deck: Array = []
	var jolt_log := 0
	var deck_ticks := 0
	var pr_rate: Array = []
	var last_vy := 0.0
	var have_vy := false
	var probes: Array = [Vector3(b.position.x, low, b.position.z), Vector3(b.end.x, low, b.position.z),
		Vector3(b.position.x, low, b.end.z), Vector3(b.end.x, low, b.end.z),
		Vector3(0, low, b.position.z), Vector3(0, low, b.end.z), Vector3(0, low * 0.8, 0)]
	while Time.get_ticks_msec() - t0 < 240000 and is_instance_valid(rc):
		await world.get_tree().physics_frame
		if rc.t < 0.5:
			continue
		var me_r: Dictionary = {}
		for r in rc.racers:
			if r["tank"] == tk:
				me_r = r
		if float(me_r.get("done", INF)) != INF:
			break
		if tk.linear_velocity.length() > 8.0:
			var sl: float = _slip_deg(tk)
			slip_max = maxf(slip_max, sl)
			slip_sum += sl
			n += 1
			yaw_max = maxf(yaw_max, absf(rad_to_deg(tk.angular_velocity.y)))
		var any_down := false
		for i in tk._w_comp.size():
			if tk._w_comp[i] > 0.0:
				any_down = true
		if not any_down:
			air_n += 1
			if air_n % 120 == 1:
				var gp: Vector3 = tk.global_position
				print("[race]   airborne at %s, %.0f km/h, %.2f m over the ground, vy %.1f, deck %s" % [str(gp.round()),
					tk.speed * 3.6, gp.y - Sim.height_at(gp.x, gp.z), tk.linear_velocity.y,
					str(Sim.roads.bridge_floor(gp.x, gp.z, gp.y + 0.5))])
				print("[race]     comp %s, wheels y %s" % [str(tk._w_comp), str(tk._w_wp)])
		var worst := 0.0
		for pr in probes:
			var wp: Vector3 = tk.global_transform * (pr as Vector3)
			var gy: float = Sim.height_at(wp.x, wp.z)
			gy = maxf(gy, Sim.roads.bridge_floor(wp.x, wp.z, wp.y + 0.5))
			worst = maxf(worst, gy - wp.y)
		if worst > 0.05:
			dug_n += 1
			if dug_n % 20 == 1:
				print("[race]   body %.2f m into the ground at %s, %.0f km/h, pitch %.1f deg" % [worst,
					str(tk.global_position.round()), tk.speed * 3.6, rad_to_deg(tk.rotation.x)])
		if tk.linear_velocity.length() > 8.0 and _slip_deg(tk) > 20.0 and int(Time.get_ticks_msec() / 250.0) % 8 == 0 and Engine.get_physics_frames() % 30 == 0:
			var near_v := ""
			for v in world.get_tree().get_nodes_in_group("vehicles"):
				if v != tk and is_instance_valid(v) and (v as Node3D).global_position.distance_to(tk.global_position) < 12.0:
					near_v += "%s %s %.1f m; " % [v.name, String(v.get("kind")), (v as Node3D).global_position.distance_to(tk.global_position)]
			var oid: int = Obstacles.hit(tk.global_position + Vector3(0, 0.8, 0), 2.0)
			print("[race]   sliding %.0f deg at %s, %.0f km/h, steer %.2f, yaw %.0f; near: %s obstacle %d %s; ground %.2f" % [
				_slip_deg(tk), str(tk.global_position.round()), tk.speed * 3.6, tk.in_steer,
				rad_to_deg(tk.angular_velocity.y), near_v, oid,
				str(Obstacles._ent[oid]) if oid >= 0 and oid < Obstacles._ent.size() else "",
				tk.global_position.y - Sim.height_at(tk.global_position.x, tk.global_position.z)])
			print("[race]     grip %.2f, %.1f m off the road's centreline, gear %d, throttle %.2f, brake %s" % [
				Sim.surface_grip(tk.global_position.x, tk.global_position.z),
				Sim.roads.road_distance(tk.global_position.x, tk.global_position.z), tk.gear + 1,
				tk.in_throttle, str(tk.in_brake)])
		dug_max = maxf(dug_max, worst)
		# and against the ground as it is drawn: what is seen of the body sunk
		# in the grass, which the field says it is clear of
		var eye: Vector3 = tk.global_position + Vector3(0, 3.0, 0)
		var seen := 0.0
		for pr in probes:
			var wp2: Vector3 = tk.global_transform * (pr as Vector3)
			var dg: float = Terrain.drawn_ground(wp2.x, wp2.z, eye)
			if Sim.roads.bridge_floor(wp2.x, wp2.z, wp2.y + 0.5) > -1e8:
				continue
			seen = maxf(seen, dg - wp2.y)
		seen_max = maxf(seen_max, seen)
		if seen > 0.1:
			seen_n += 1
		# the ride: vertical acceleration of the body, tick to tick
		var vy: float = tk.linear_velocity.y
		if have_vy and tk.linear_velocity.length() > 8.0:
			var ay: float = (vy - last_vy) * float(Engine.physics_ticks_per_second)
			var gq: Vector3 = tk.global_position
			var on_deck: bool = Sim.roads.bridge_floor(gq.x, gq.z, gq.y + 0.5) > -1e8
			if on_deck:
				jolt_deck.append(absf(ay))
				deck_ticks += 1
				if deck_ticks > 600 and deck_ticks <= 640:
					var wd := PackedFloat32Array()
					for wi in tk._w_wp.size():
						var wq: Vector3 = tk._w_wp[wi]
						wd.append(wq.y - tk._w_r[wi] - Sim.roads.bridge_floor(wq.x, wq.z, wq.y))
					var dk: float = Sim.roads.bridge_floor(gq.x, gq.z, gq.y + 0.5)
					print("[race]   deck tick %d: ay %.1f vy %.2f, origin over deck %.3f, tyre bottoms over deck %s, comp %s, pitch %.2f roll %.2f" % [
						deck_ticks, ay, vy, gq.y - dk, str(wd), str(tk._w_comp),
						rad_to_deg(tk.rotation.x), rad_to_deg(tk.rotation.z)])
			else:
				jolt.append(absf(ay))
			if absf(ay) > 15.0 and jolt_log < 25:
				jolt_log += 1
				var d2: float = Sim.roads.road_distance(gq.x, gq.z)
				print("[race]   jolt %.1f m/s2 at %s, %.0f km/h, %s, %.1f m off the road line, comp %s" % [
					ay, str(gq.round()), tk.speed * 3.6, "deck" if on_deck else "ground", d2, str(tk._w_comp)])
			pr_rate.append(absf(tk.angular_velocity.dot(tk.global_transform.basis.x)))
		last_vy = vy
		have_vy = true
		if rc.t - last >= 10.0:
			last = rc.t
			print("[race] self t %.0f: cp %d, %.0f km/h, slip %.1f, body under ground %.2f m" % [rc.t,
				int(me_r.get("cp", 0)), tk.speed * 3.6, _slip_deg(tk), worst])
	print("[race] self: slip most %.1f deg, mean %.2f deg; yaw rate most %.0f deg/s; all four off the ground %d ticks; body in the ground %d ticks, deepest %.2f m; time %s" % [
		slip_max, slip_sum / maxf(float(n), 1.0), yaw_max, air_n, dug_n, dug_max, Race._clock(rc.t)])
	jolt.sort()
	jolt_deck.sort()
	if jolt_deck.size() > 0:
		var dn: int = jolt_deck.size()
		print("[race] self: on decks, vertical accel median %.2f p95 %.2f p99 %.2f max %.1f m/s2 over %d ticks" % [
			jolt_deck[int(dn * 0.5)], jolt_deck[int(dn * 0.95)], jolt_deck[int(dn * 0.99)], jolt_deck[dn - 1], dn])
	pr_rate.sort()
	var jn: int = jolt.size()
	if jn > 0:
		print("[race] self: body under the drawn ground %d ticks over 0.1 m, deepest %.2f m; vertical accel median %.2f p95 %.2f p99 %.2f max %.1f m/s2; pitch rate p95 %.1f max %.1f deg/s" % [
			seen_n, seen_max, jolt[int(jn * 0.5)], jolt[int(jn * 0.95)], jolt[int(jn * 0.99)], jolt[jn - 1],
			rad_to_deg(pr_rate[int(jn * 0.95)]), rad_to_deg(pr_rate[jn - 1])])
	print("[race] RESULT: %s" % ("ok" if dug_max < 0.15 and slip_max < 15.0 else "FAILED"))
	world.get_tree().quit()

func _run_race_test() -> void:
	var rc: Race = world.race
	var bad: Array = []
	print("[race] course %.0f m, %d stations, %d rings, %d racers, start at %s" % [rc._course_len(),
		rc.course.size(), rc.checkpoints.size(), rc.racers.size(), str(rc.course[0].round())])
	if rc.checkpoints.size() < 3:
		bad.append("a course of %d rings" % rc.checkpoints.size())
	for ci in rc.checkpoints.size():
		var cpp: Vector3 = rc.course[rc.checkpoints[ci]]
		print("[race]   ring %d at %s, ground %.1f" % [ci, str(cpp.round()), Sim.height_at(cpp.x, cpp.z)])
	# what else is about: a race has no threats in it
	for k in 120:
		await world.get_tree().physics_frame
	var census := {}
	for n in world.get_tree().get_nodes_in_group("hittable"):
		var nd := n as Node3D
		if nd == null or not nd.is_inside_tree():
			continue
		var tm: int = int(nd.get("team")) if nd.get("team") != null else -9
		var key := "%s team %d" % [nd.get_class() if nd.get_script() == null else String(nd.get_script().get_global_name()), tm]
		if nd.global_position.distance_to(rc.me.global_position) < 6000.0:
			census[key] = int(census.get(key, 0)) + 1
	census["satellites"] = world.get_tree().get_nodes_in_group("satellites").size()
	var shown := 0
	for n in rc._props:
		if is_instance_valid(n) and n is Tank and not (n as Node).is_in_group("no_lock"):
			shown += 1
	census["roadside armour marked as contacts"] = shown
	print("[race] about: %s" % str(census))
	if _race_self:
		await _race_self_drive(rc)
		return
	if _crash_test:
		await _crash_drive(rc)
		return
	if _car_guns_test:
		await _car_guns_drive()
		return
	if _police_test:
		await _police_drive(rc as PoliceEscape)
		return
	if _bust_test:
		await _bust_drive(rc as PoliceEscape)
		return
	if _car_pose_test:
		await _car_pose_drive(rc)
		return
	if _rail_test:
		await _rail_drive(rc)
		return
	var t0 := Time.get_ticks_msec()
	var last_print := -100.0
	# a course through the towns is a dozen kilometres: room for the field
	# to get round it
	while Time.get_ticks_msec() - t0 < 300000 + int(rc._course_len() * 40.0):
		await world.get_tree().physics_frame
		if not is_instance_valid(rc):
			break
		if rc.t - last_print >= 15.0:
			last_print = rc.t
			var row: Array = []
			for r in rc.racers:
				var tk: Tank = r["tank"]
				row.append("%s cp %d %.0f m/s%s" % [String(r["name"]), int(r["cp"]),
					tk.linear_velocity.length() if is_instance_valid(tk) else -1.0,
					" DONE %s" % Race._clock(float(r["done"])) if float(r["done"]) != INF else ""])
			print("[race] t %.0f  %s" % [rc.t, ", ".join(row)])
		var all_done := true
		for r in rc.racers:
			if r["tank"] != rc.me and float(r["done"]) == INF:
				all_done = false
		if all_done:
			break
	var done := 0
	for r in rc.racers:
		if r["tank"] != rc.me and float(r["done"]) != INF:
			done += 1
	print("[race] %d of %d others finished" % [done, rc.racers.size() - 1])
	if done == 0:
		bad.append("none of the others finished")
	print("[race] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region drive
## --drivetest: a car parked in the street is got into with U, driven, and got
## out of with U: he is put down beside it, and it no longer answers the keys.
var _drive_test := false

func tick_drive_test() -> void:
	if not _drive_test:
		return
	# picked off the menu, out of town: already in it
	if is_instance_valid(world.tank) and not is_instance_valid(world.cqb):
		_drive_test = false
		if _turn_test:
			_run_turn(world.tank)
		elif _slide_test:
			_run_slide(world.tank)
		elif _smoke_test:
			_run_smoke(world.tank)
		elif _tanker_test:
			_run_tanker(world.tank)
		elif _runover:
			_run_runover(world.tank)
		else:
			_run_drive_out(world.tank, [])
		return
	if not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_drive_test = false
	if _tanker_test:
		_run_tanker_parked()
		return
	_run_drive_test()

var _runover := false
## --turntest (with --drivetest): the turning circle on full lock at steady
## speeds, out on the apron.
var _turn_test := false

func _run_turn(tk: Tank) -> void:
	for k in 120:
		await world.get_tree().physics_frame
	tk.scripted = true
	var grass: Vector3 = tk.global_position
	var bad: Array = []
	for surf in ["tarmac", "grass"]:
		# the apron, clear of the flight line, or the field beside it
		var spot: Vector3 = Vector3(30.0, 0.0, -700.0) if surf == "tarmac" else grass
		spot.y = Sim.height_at(spot.x, spot.z)
		print("[turn] on %s (grip %.2f)" % [surf, Sim.surface_grip(spot.x, spot.z)])
		for want in [3.0, 6.0, 10.0, 15.0, 20.0, 28.0]:
			var row: Array = await _turn_at(tk, spot, want)
			print("[turn]   %.0f km/h: radius %.1f m, %.2f g, wheel %.1f deg, slip %.1f deg" % row)
			# at walking pace on full lock the middle of the car runs at an
			# angle to where it points -- the back wheels cut inside the front
			# -- which is the geometry, not a slide
			if float(row[0]) > 25.0 and float(row[4]) > 12.0:
				bad.append("%.0f deg of slip at %.0f km/h on %s" % [row[4], row[0], surf])
	print("[turn] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()

## Up to `want` m/s from a standstill at `spot`, then full lock held at that
## speed: [km/h, radius, g, road wheel angle, most slip].
func _turn_at(tk: Tank, spot: Vector3, want: float) -> Array:
	tk.global_transform = Tank.ground_pose(spot, 0.0, tk.rest_height())
	tk.linear_velocity = Vector3.ZERO
	tk.angular_velocity = Vector3.ZERO
	tk.reset_physics_interpolation()
	tk.in_steer = 0.0
	tk.in_throttle = 0.0
	for k in 30:
		await world.get_tree().physics_frame
	var t0 := 0
	while absf(tk.speed - want) > 0.5 and t0 < 1200:
		tk.in_throttle = clampf((want - tk.speed) * 0.5, -1.0, 1.0)
		tk.in_brake = tk.speed > want + 2.0
		await world.get_tree().physics_frame
		t0 += 1
	tk.in_brake = false
	var yaw_sum := 0.0
	var v_sum := 0.0
	var slip_max := 0.0
	var n := 0
	for k in Engine.physics_ticks_per_second * 4:
		tk.in_steer = 1.0
		tk.in_throttle = clampf((want - tk.speed) * 0.6 + 0.15, 0.0, 1.0)
		await world.get_tree().physics_frame
		if k > Engine.physics_ticks_per_second * 2:
			yaw_sum += absf(tk.angular_velocity.y)
			v_sum += tk.linear_velocity.length()
			slip_max = maxf(slip_max, _slip_deg(tk))
			n += 1
	var w: float = yaw_sum / maxf(float(n), 1.0)
	var v: float = v_sum / maxf(float(n), 1.0)
	return [v * 3.6, v / maxf(w, 0.001), v * w / 9.81, rad_to_deg(absf(tk._steer)), slip_max]

## --smoketest[=DIR] (--jet=veh:car_saloon --preset=free; with a DIR, windowed,
## pictures): a car, a tank and an aeroplane come to grief, and each sends up a
## column of smoke; more than there may be at once stay at the most; and those
## off a wreck stop when it goes.
var _smoke_test := false

func _run_smoke(tk: Tank) -> void:
	var bad: Array = []
	var hz: int = Engine.physics_ticks_per_second
	Effects.SMOKE.testing = true
	var cam := Camera3D.new()
	cam.far = 6000.0
	world.add_child(cam)
	await _slide_from(tk, 0.0)
	var at: Vector3 = tk.global_position + tk.global_transform.basis.x * 14.0
	var car := Tank.new()
	car.setup(0, "car_saloon")
	world.add_child(car)
	car.global_transform = Tank.ground_pose(at, 0.3, car.rest_height())
	world.hud.visible = false
	var t2 := Tank.new()
	t2.setup(1, "m1a2")
	world.add_child(t2)
	t2.global_transform = Tank.ground_pose(at + Vector3(45.0, 0.0, 0.0), 0.6, t2.rest_height())
	for k in hz:
		await world.get_tree().physics_frame
	car.apply_damage(1e6)
	t2.apply_damage(1e6)
	Effects.SMOKE.crash(world, at + Vector3(110.0, 0.0, 0.0), 2.2, 200.0)
	var mid: Vector3 = at + Vector3(50.0, 22.0, 0.0)
	print("[smoke] %d columns off a car, a tank with its turret off, and an aeroplane" % Effects.SMOKE.all.size())
	if Effects.SMOKE.all.size() != 4:
		bad.append("%d columns, not 4" % Effects.SMOKE.all.size())
	for s in [2, 9, 9]:
		for k in hz * int(s):
			await world.get_tree().physics_frame
		await _tanker_shot("smoke_%s_%d" % ["up", int(Engine.get_physics_frames() / 100.0)], mid, Vector3(10.0, -12.0, 105.0), cam)
	await _tanker_shot("smoke_car", at + Vector3(0, 4, 0), Vector3(-8.0, 1.0, 16.0), cam)
	await _tanker_shot("smoke_far", mid, Vector3(200.0, 60.0, 900.0), cam)
	# a real aeroplane coming down, and a ship going
	var n0: int = Effects.SMOKE.all.size()
	if is_instance_valid(world.player):
		world.player.explode(false)
		for k in hz * 3:
			await world.get_tree().physics_frame
		print("[smoke] aeroplane blown up on the field: %d more" % (Effects.SMOKE.all.size() - n0))
		if Effects.SMOKE.all.size() <= n0:
			bad.append("none off the aeroplane")
	var sh := world.get_tree().get_first_node_in_group("ships") as Ship
	if sh != null:
		n0 = Effects.SMOKE.all.size()
		sh._break_up()
		print("[smoke] ship %s: %d more" % [sh.kind, Effects.SMOKE.all.size() - n0])
		if Effects.SMOKE.all.size() <= n0:
			bad.append("none off the ship")
	else:
		print("[smoke] no ship about: not tried")
	print("[smoke] %.1f fps" % Engine.get_frames_per_second())
	for k in 40:
		Effects.SMOKE.rise(world, at + Vector3(float(k) * 5.0, 0.0, 60.0), 1.0, 300.0)
	var going := 0
	for c in Effects.SMOKE.all:
		going += 0 if c._out else 1
	if going > Effects.SMOKE.MOST:
		bad.append("%d at once" % going)
	t2.queue_free()
	for k in 30:
		await world.get_tree().physics_frame
	for c in Effects.SMOKE.all:
		if is_instance_valid(c) and not c._out and c._on != null and c._on.get_ref() == null:
			bad.append("one off a wreck that has gone")
	print("[smoke] %d going with 40 more asked for" % going)
	print("[smoke] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()

## --tankertest[=DIR] (--jet=veh:car_tanker --preset=free; with a DIR,
## windowed, pictures): a round holes it and it leaks, driven off it leaves a
## trail, the far end of that lit burns back to it and it goes up -- and one
## nearly empty goes up smaller.
var _tanker_test := false
var _tanker_dir := ""

func _tanker_shot(nm: String, at: Vector3, from: Vector3, cam: Camera3D) -> void:
	if _tanker_dir == "":
		return
	cam.global_position = at + from
	cam.look_at(at, Vector3.UP)
	cam.make_current()
	for k in 4:
		await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png(_tanker_dir.path_join(nm + ".png"))

func _run_tanker(tk: Tank) -> void:
	var bad: Array = []
	var hz: int = Engine.physics_ticks_per_second
	var tl: TankerLoad = tk.cargo as TankerLoad
	if tl == null:
		print("[tanker] RESULT: FAILED -- no load in it")
		world.get_tree().quit()
		return
	var cam := Camera3D.new()
	cam.far = 4000.0
	world.add_child(cam)
	await _slide_from(tk, 0.0)
	await _tanker_shot("1_whole", tk.global_position + Vector3(0, 1.6, 0), Vector3(8.0, 2.5, -7.0), cam)
	await _tanker_shot("2_back", tk.global_position + Vector3(0, 1.6, 0), Vector3(-6.0, 2.5, 8.5), cam)
	# a round high up, over nothing but air once it has run down a bit, and one low
	var side: Vector3 = tk.global_transform * Vector3(1.14, 1.75, 1.0)
	tk.round_at(side, 30.0, null)
	var full: float = tl.litres
	var m0: float = tk.mass
	for k in hz * 4:
		await world.get_tree().physics_frame
	await _tanker_shot("3_leak", side - Vector3(0, 0.7, 0), Vector3(4.5, 1.2, -1.5), cam)
	print("[tanker] one hole, 4 s: %.0f of %.0f litres gone, %d pools" % [full - tl.litres, full, TankerLoad.Spill.all.size()])
	if tl.litres >= full or TankerLoad.Spill.all.is_empty():
		bad.append("it does not leak")
	# and split: driven off, it leaves a trail
	tl.hole(Vector3(1.0, 1.4, 1.5), TankerLoad.LEAK_SPLIT)
	Input.action_press(&"pitch_down")
	for k in hz * 7:
		await world.get_tree().physics_frame
	Input.action_release(&"pitch_down")
	print("[tanker] driven 7 s: %.0f litres left, %.0f -> %.0f kg, %d pools behind it, %.0f m of trail" % [tl.litres, m0, tk.mass,
		TankerLoad.Spill.all.size(), (TankerLoad.Spill.all[0] as Node3D).global_position.distance_to(tk.global_position)])
	if TankerLoad.Spill.all.size() < 6 or tk.mass >= m0:
		bad.append("no trail, or no lighter")
	Input.action_press(&"pitch_up")
	for k in hz * 2:
		await world.get_tree().physics_frame
		if tk.speed < 0.5:
			break
	Input.action_release(&"pitch_up")
	# the far end of it lit
	(TankerLoad.Spill.all[0] as TankerLoad.Spill).light(null, false)
	var t_lit := -1.0
	var t_up := -1.0
	var big := 0.0
	for k in hz * 45:
		await world.get_tree().physics_frame
		if t_lit < 0.0 and tl.burning:
			t_lit = float(k) / hz
			await _tanker_shot("4_alight", tk.global_position + Vector3(0, 1.5, 0), Vector3(16.0, 6.0, 14.0), cam)
		if not tk.alive:
			t_up = float(k) / hz
			big = Sim.last_burst_r
			break
	for k in int(hz * 0.35):
		await world.get_tree().physics_frame
	await _tanker_shot("5_up", tk.global_position + Vector3(0, 3.0, 0), Vector3(45.0, 14.0, 40.0), cam)
	for k in hz * 2:
		await world.get_tree().physics_frame
	var burning := 0
	for s in TankerLoad.Spill.all:
		if (s as TankerLoad.Spill).lit:
			burning += 1
	await _tanker_shot("6_after", tk.global_position + Vector3(0, 2.0, 0), Vector3(26.0, 9.0, 24.0), cam)
	print("[tanker] lit at the far end: fire at the tanker after %.1f s, up after %.1f s, fireball %.0f m, %d pools burning" % [
		t_lit, t_up, big, burning])
	if t_lit < 2.0 or t_up < t_lit + 3.0:
		bad.append("the fire did not run back to it and cook it")
	# and one with a fiftieth of a load
	var t2 := Tank.new()
	t2.setup(0, "car_tanker")
	world.add_child(t2)
	t2.global_transform = Tank.ground_pose(tk.global_position + Vector3(0, 0, 90.0), 0.0, t2.rest_height())
	await world.get_tree().physics_frame
	(t2.cargo as TankerLoad).litres = full * 0.02
	t2.apply_damage(1.0e6)
	await world.get_tree().physics_frame
	print("[tanker] nearly empty: fireball %.0f m" % Sim.last_burst_r)
	if Sim.last_burst_r > big * 0.6:
		bad.append("empty is as bad as full")
	print("[tanker] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()

## Tanker `tl`, on its wheels: rounds along its side leak where they went in, a
## grenade thrown at it comes back off it and hurts it, and a round into the
## pool, then one through the stream, lights it.
func _tanker_rounds(tl: TankerLoad, bad: Array) -> void:
	var t: Tank = tl.tank
	var side: Vector3 = t.global_transform.basis.x.normalized()
	for z in [-2.4, 0.5, 4.2]:
		var n0: int = tl.holes.size()
		var aim: Vector3 = t.to_global(Vector3(0.0, 1.8, z))
		var from: Vector3 = aim + side * 4.0
		var hc: Array = t.hull_cross(from, aim)
		Effects.bullet(world, from, -side * 700.0, world.walker, 40.0, int(world.walker.side))
		for k in 12:
			await world.get_tree().physics_frame
		if tl.holes.size() <= n0 or hc.is_empty():
			bad.append("no hole at z %.1f" % z)
			continue
		var off: float = t.to_global(tl.holes[-1][0]).distance_to(from.lerp(aim, hc[0]))
		print("[tanker] round at z %.1f: leak %.2f m from where it hit, alight %s" % [z, off, tl.burning])
		if off > 0.15:
			bad.append("leak %.2f m off" % off)
	# a grenade
	var hp0: float = t.health
	var g := Grenade.new()
	g.thrower = world.walker
	g.team = int(world.walker.side)
	g.fuse = 0.8
	world.add_child(g)
	g.global_position = t.to_global(Vector3(3.5, 2.2, 0.5))
	g.vel = -side * 10.0
	var through := false
	for k in 150:
		await world.get_tree().physics_frame
		if is_instance_valid(g):
			through = through or t.to_local(g.global_position).x < 0.6
	print("[tanker] grenade: went through it %s, hull %.0f -> %.0f, alight %s" % [through, hp0, t.health, tl.burning])
	if through or t.health >= hp0:
		bad.append("grenade went through or did nothing")
	# the pool, then the stream, each on a tanker that is not alight
	for what in ["pool", "stream"]:
		for s in TankerLoad.Spill.all.duplicate():
			if is_instance_valid(s):
				s.queue_free()
		var c := Tank.new()
		c.setup(0, "car_tanker")
		world.add_child(c)
		c.global_position = Vector3(t.global_position.x + (400.0 if what == "pool" else 460.0), 0.0, t.global_position.z)
		c.global_position.y = Sim.height_at(c.global_position.x, c.global_position.z) + 0.4
		for k in 60:
			await world.get_tree().physics_frame
		var l: TankerLoad = TankerLoad.of(c)
		if l == null:
			bad.append("no load on a new tanker")
			return
		c.round_at(c.to_global(Vector3(1.2, 1.8, 0.5)), 5.0, null)
		for k in 180:
			await world.get_tree().physics_frame
		if l.burning or l.holes.is_empty():
			bad.append("could not set up the %s" % what)
			continue
		var at: Vector3 = c.to_global(l.holes[0][0]) + c.global_transform.basis.x * 0.3 + Vector3(0, -0.12, 0)
		var a: Vector3 = at + c.global_transform.basis.z * 5.0
		if what == "pool":
			at = (TankerLoad.Spill.all[-1] as Node3D).global_position
			a = at + c.global_transform.basis.x * 5.0 + Vector3(0, 1.5, 0)
		Effects.bullet(world, a, (at - a).normalized() * 700.0, world.walker, 40.0, int(world.walker.side))
		for k in 30:
			await world.get_tree().physics_frame
		var lit: bool = l.burning
		for s in TankerLoad.Spill.all:
			lit = lit or (is_instance_valid(s) and s.lit)
		print("[tanker] shot the %s: lit %s" % [what, lit])
		if not lit:
			bad.append("shooting the %s did not light it" % what)

## The same flag in a town (--preset=cqb:foot --cqbtown=N): a parked tanker
## shot with a real round comes off the street leaking, and one with a grenade
## beside it is lit.
func _run_tanker_parked() -> void:
	var bad: Array = []
	for k in 240:
		await world.get_tree().physics_frame
	var mis: Array = []
	for id in TankerLoad.parked:
		var m: Variant = TankerLoad.parked[id]
		if is_instance_valid(m) and TownSet._drivable(m) and not mis.has(m):
			mis.append(m)
	print("[tanker] %d parked in town" % mis.size())
	for i in mini(mis.size(), 2):
		var mi: MeshInstance3D = mis[i]
		var at: Vector3 = mi.global_transform * Vector3(0.0, 1.9, 1.0)
		var before: Array = world.get_tree().get_nodes_in_group("vehicles")
		if i == 0:
			var from: Vector3 = at + mi.global_transform.basis.x.normalized() * 4.0
			Effects.bullet(world, from, (at - from).normalized() * 700.0, world.walker, 40.0, 0)
		else:
			Effects.explosion(world, at + mi.global_transform.basis.x.normalized() * 2.5, 6.0, true, false)
		for k in 90:
			await world.get_tree().physics_frame
		var got: TankerLoad = null
		for v in world.get_tree().get_nodes_in_group("vehicles"):
			if not before.has(v) and TankerLoad.of(v) != null:
				got = TankerLoad.of(v)
		if got == null:
			bad.append("%s one stayed scenery" % ("the shot" if i == 0 else "the blown"))
			continue
		print("[tanker] %s: %d holes, %.0f litres gone, alight %s" % ["shot" if i == 0 else "blown", got.holes.size(),
			got.full - got.litres, got.burning])
		if got.holes.is_empty() or got.litres >= got.full or (i == 1 and not got.burning):
			bad.append("no leak or no fire from %s one" % ("the shot" if i == 0 else "the blown"))
		if i == 0 and not got.holes.is_empty():
			await _tanker_rounds(got, bad)
	if mis.is_empty():
		bad.append("none parked")
	print("[tanker] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()

## --slidetest: on the apron with the player's own keys -- which way it leans
## in a corner, the foot brake straight and in a corner, and a handbrake turn:
## the back has to come round, and the car be caught again when it is let go.
var _slide_test := false

func _slide_from(tk: Tank, v: float) -> void:
	for a in [&"pitch_down", &"pitch_up", &"roll_left", &"roll_right", &"brakes"]:
		Input.action_release(a)
	var spot := Vector3(30.0, 0.0, -700.0)
	spot.y = Sim.height_at(spot.x, spot.z)
	tk.global_transform = Tank.ground_pose(spot, 0.0, tk.rest_height())
	tk.linear_velocity = Vector3.ZERO
	tk.angular_velocity = Vector3.ZERO
	tk.reset_physics_interpolation()
	for k in 60:
		await world.get_tree().physics_frame
	tk.linear_velocity = -tk.global_transform.basis.z * v
	for k in 10:
		await world.get_tree().physics_frame

func _run_slide(tk: Tank) -> void:
	var bad: Array = []
	var hz: int = Engine.physics_ticks_per_second
	for k in 60:
		await world.get_tree().physics_frame
	await _slide_from(tk, 18.0)
	Input.action_press(&"roll_right")
	for k in hz:
		await world.get_tree().physics_frame
	# + is the right side down: into a right-hander
	var lean: float = -rad_to_deg(asin(clampf(tk.global_transform.basis.x.y, -1.0, 1.0)))
	print("[slide] right-hand corner at 65 km/h: leans %.1f deg %s" % [absf(lean), "in" if lean > 0.0 else "out"])
	if lean > 0.0:
		bad.append("leans into its corners")
	for turning in [false, true]:
		await _slide_from(tk, 28.0)
		var p0: Vector3 = tk.global_position
		var slip := 0.0
		Input.action_press(&"pitch_up")
		if turning:
			Input.action_press(&"roll_right")
		for k in hz * 8:
			await world.get_tree().physics_frame
			if tk.speed < 1.5:
				break
			if tk.speed > 5.0:
				slip = maxf(slip, _slip_deg(tk))
		var d: float = tk.global_position.distance_to(p0)
		print("[slide] foot brake from 100 km/h%s: %.0f m, most slip %.1f deg" % [
			" in a corner" if turning else "", d, slip])
		if d > 60.0 or slip > 15.0:
			bad.append("brakes badly: %.0f m, %.0f deg" % [d, slip])
	for v in [12.0, 20.0]:
		await _slide_from(tk, v)
		var y0: float = tk.global_rotation.y
		Input.action_press(&"roll_right")
		for k in int(hz * 0.2):
			await world.get_tree().physics_frame
		Input.action_press(&"brakes")
		var slip := 0.0
		for k in int(hz * 0.8):
			await world.get_tree().physics_frame
			slip = maxf(slip, _slip_deg(tk))
		var turned: float = absf(rad_to_deg(wrapf(tk.global_rotation.y - y0, -PI, PI)))
		Input.action_release(&"brakes")
		Input.action_release(&"roll_right")
		Input.action_press(&"pitch_down")
		var caught := -1.0
		for k in hz * 3:
			await world.get_tree().physics_frame
			slip = maxf(slip, _slip_deg(tk))
			if caught < 0.0 and _slip_deg(tk) < 4.0:
				caught = float(k) / hz
		print("[slide] handbrake turn at %.0f km/h: round %.0f deg in a second, most slip %.0f deg, caught after %.2f s, up %.2f" % [
			v * 3.6, turned, slip, caught, tk.global_transform.basis.y.y])
		if slip < 12.0:
			bad.append("the handbrake does not let the back go")
		if slip > 100.0 or caught < 0.0 or tk.global_transform.basis.y.y < 0.9:
			bad.append("it could not be caught from %.0f km/h" % (v * 3.6))
	print("[slide] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()

## --runovertest: a man standing on the apron, a car at 20 m/s into him. He
## is killed, falls as a whole body (not in pieces), and is thrown the way
## the car was going at about its speed.
func _run_runover(tk: Tank) -> void:
	var bad: Array = []
	for k in 120:
		await world.get_tree().physics_frame
	var fwd: Vector3 = -tk.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var s := Soldier.new()
	s.team = 1
	s.kit = "ak"
	s.callsign = "Target"
	s.name = "Target"
	world.add_child(s)
	var at: Vector3 = tk.global_position + fwd * 45.0
	at.y = Sim.height_at(at.x, at.z)
	s.global_position = at
	await world.get_tree().physics_frame
	# stood still where he is put: nothing of his own moves him
	s.set_physics_process(false)
	s.set_process(false)
	var rag_before: int = Ragdoll.live.size()
	tk.linear_velocity = fwd * 20.0
	Input.action_press(&"pitch_down")
	var hit_v := Vector3.ZERO
	for k in Engine.physics_ticks_per_second * 4:
		await world.get_tree().physics_frame
		if not s.alive:
			hit_v = tk.linear_velocity
			break
	Input.action_release(&"pitch_down")
	print("[runover] car at %.1f m/s, man %s" % [hit_v.length() if hit_v != Vector3.ZERO
		else tk.linear_velocity.length(), "dead" if not s.alive else "STILL STANDING"])
	if s.alive:
		bad.append("he was not killed")
	for k in 6:
		await world.get_tree().physics_frame
	var rd: Ragdoll = null
	for r in Ragdoll.live:
		if is_instance_valid(r) and (r as Node3D).global_position.distance_to(at) < 30.0:
			rd = r
	if Ragdoll.live.size() <= rag_before or rd == null:
		bad.append("no body fell (in pieces, or nothing)")
	else:
		var v := Vector3.ZERO
		var n := 0
		for b in rd.bodies.values():
			if b is Ragdoll.Limb:
				v += (b as Ragdoll.Limb).linear_velocity
				n += 1
		v /= maxf(float(n), 1.0)
		var along: float = v.dot(hit_v.normalized()) if hit_v != Vector3.ZERO else 0.0
		print("[runover] body: %d parts, moving %.1f m/s, %.1f m/s of it the car's way, %.1f m/s up" % [
			n, v.length(), along, v.y])
		if along < 0.5 * hit_v.length():
			bad.append("thrown at %.1f m/s, not the car's %.1f" % [along, hit_v.length()])
		var p0: Vector3 = _rag_mid(rd)
		for k in Engine.physics_ticks_per_second:
			await world.get_tree().physics_frame
		if is_instance_valid(rd):
			print("[runover] a second later the body is %.1f m on" % p0.distance_to(_rag_mid(rd)))
	print("[runover] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

func _rag_mid(rd: Ragdoll) -> Vector3:
	var p := Vector3.ZERO
	var n := 0
	for b in rd.bodies.values():
		if b is Node3D:
			p += (b as Node3D).global_position
			n += 1
	return p / maxf(float(n), 1.0)

## How far off its heading `tk` is travelling, in degrees.
func _slip_deg(tk: Tank) -> float:
	var v := Vector3(tk.linear_velocity.x, 0.0, tk.linear_velocity.z)
	if v.length() < 1.0:
		return 0.0
	var f: Vector3 = -tk.global_transform.basis.z
	f.y = 0.0
	return rad_to_deg(f.normalized().angle_to(v.normalized()))

func _tap(a: StringName) -> void:
	Sim._taps[a] = Time.get_ticks_msec()

func _run_drive_test() -> void:
	var bad: Array = []
	for k in 240:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var car: MeshInstance3D = null
	for t in TownSet.live:
		for mi in t._cars:
			if TownSet._drivable(mi):
				car = mi
				break
	if car == null:
		print("[drive] RESULT: FAILED -- no parked car")
		world.get_tree().quit()
		return
	var w: Walker = world.walker
	var side: Vector3 = car.global_transform.basis.x.normalized()
	w.global_position = car.global_position + side * 1.5
	w.reset_physics_interpolation()
	for k in 10:
		await world.get_tree().physics_frame
	print("[drive] walker beside a car: target %s" % str(w.target_jet))
	if w.target_jet != car:
		bad.append("the parked car is not what U gets into")
	_tap(&"interact")
	for k in 30:
		await world.get_tree().physics_frame
	var tk: Tank = world.tank
	if not is_instance_valid(tk) or not tk.is_civil():
		print("[drive] RESULT: FAILED -- not in a car (on foot %s)" % world.on_foot)
		world.get_tree().quit()
		return
	print("[drive] in the %s, glass panes left on the street car: %s" % [tk.display_name(),
		str(is_instance_valid(car))])
	_run_drive_out(tk, bad)

## Drive `tk` off, get out with U, and see where he is and whether it still drives.
func _run_drive_out(tk: Tank, bad: Array) -> void:
	for k in 60:
		await world.get_tree().physics_frame
	# drive off down the street for two seconds
	var a0: Vector3 = tk.global_position
	Input.action_press(&"pitch_down")
	for k in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	Input.action_release(&"pitch_down")
	print("[drive] drove %.1f m, %.1f m/s" % [tk.global_position.distance_to(a0), tk.linear_velocity.length()])
	if tk.global_position.distance_to(a0) < 3.0:
		bad.append("it did not drive")
	if not is_instance_valid(world.cqb):
		# out in the open: how it corners -- the angle between where it points
		# and where it is going, through a hard turn and out of it
		Input.action_press(&"pitch_down")
		# through the gears: 0-100 km/h and each change on the way
		var gear_was: int = tk.gear
		var t100 := -1.0
		for k in Engine.physics_ticks_per_second * 3:
			await world.get_tree().physics_frame
			var tt: float = float(k) / Engine.physics_ticks_per_second
			if tk.gear != gear_was:
				print("[drive]   %.2f s: gear %d -> %d at %.0f km/h" % [tt, gear_was + 1, tk.gear + 1, tk.speed * 3.6])
				gear_was = tk.gear
			if t100 < 0.0 and tk.speed * 3.6 >= 100.0:
				t100 = tt
			if k % 30 == 0:
				print("[drive]   %.2f s: %3.0f km/h, gear %d, %4.0f rpm" % [tt, tk.speed * 3.6, tk.gear + 1, tk.rpm])
		print("[drive] 0-100 km/h: %s" % ("%.1f s" % t100 if t100 >= 0.0 else "not in 3 s"))
		var slip_max := 0.0
		Input.action_press(&"roll_right")
		for k in Engine.physics_ticks_per_second * 3:
			await world.get_tree().physics_frame
			slip_max = maxf(slip_max, _slip_deg(tk))
			if k % 40 == 0:
				print("[drive]   turning: %.1f m/s, slip %.1f deg, yaw rate %.0f deg/s, steer %.1f deg" % [
					tk.linear_velocity.length(), _slip_deg(tk), rad_to_deg(tk.angular_velocity.y),
					rad_to_deg(tk._steer)])
		Input.action_release(&"roll_right")
		for k in Engine.physics_ticks_per_second * 2:
			await world.get_tree().physics_frame
			if k % 30 == 0:
				print("[drive]   wheel straight: %.1f m/s, slip %.1f deg, yaw rate %.0f deg/s" % [
					tk.linear_velocity.length(), _slip_deg(tk), rad_to_deg(tk.angular_velocity.y)])
		print("[drive] most slip in the turn %.1f deg" % slip_max)
		# a slalom at speed, then braking hard in a turn: where a car that is
		# too eager to spin lets go
		var sl_max := 0.0
		var yaw_max := 0.0
		for leg in 6:
			var key: StringName = &"roll_right" if leg % 2 == 0 else &"roll_left"
			Input.action_press(key)
			for k in int(Engine.physics_ticks_per_second * 0.8):
				await world.get_tree().physics_frame
				sl_max = maxf(sl_max, _slip_deg(tk))
				yaw_max = maxf(yaw_max, absf(rad_to_deg(tk.angular_velocity.y)))
			Input.action_release(key)
		print("[drive] slalom at %.0f km/h: most slip %.1f deg, most yaw rate %.0f deg/s" % [
			tk.speed * 3.6, sl_max, yaw_max])
		Input.action_release(&"pitch_down")
		Input.action_press(&"roll_right")
		Input.action_press(&"pitch_up")
		var br_max := 0.0
		for k in Engine.physics_ticks_per_second * 2:
			await world.get_tree().physics_frame
			br_max = maxf(br_max, _slip_deg(tk))
		Input.action_release(&"pitch_up")
		Input.action_release(&"roll_right")
		print("[drive] braking in a turn: most slip %.1f deg, %.0f km/h at the end" % [br_max, tk.speed * 3.6])
		if sl_max > 12.0 or br_max > 15.0:
			bad.append("it slides: %.0f deg in the slalom, %.0f braking in a turn" % [sl_max, br_max])
	# U at speed is refused; braked to a stop it is not
	_tap(&"interact")
	for k in 10:
		await world.get_tree().physics_frame
	if world.on_foot:
		bad.append("got out at %.0f m/s" % tk.linear_velocity.length())
	Input.action_press(&"brakes")
	for k in Engine.physics_ticks_per_second * 8:
		await world.get_tree().physics_frame
		if tk.linear_velocity.length() < 1.0:
			break
	Input.action_release(&"brakes")
	_tap(&"interact")
	for k in 30:
		await world.get_tree().physics_frame
	var w2: Walker = world.walker
	if not world.on_foot or not is_instance_valid(w2):
		bad.append("not on foot after U")
	else:
		var off: float = w2.global_position.distance_to(tk.global_position)
		print("[drive] out: %.1f m from the car, occupied %s, world.tank %s, his view %s, car's view %s" % [
			off, tk.occupied, str(world.tank), w2.cam.current, tk.cam.current])
		if off > 5.0:
			bad.append("put down %.0f m from the car" % off)
	var a1: Vector3 = tk.global_position
	Input.action_press(&"pitch_down")
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	Input.action_release(&"pitch_down")
	var moved: float = tk.global_position.distance_to(a1)
	print("[drive] with him out and W held, the car moved %.1f m" % moved)
	if moved > 0.5:
		bad.append("the car still drives with him on foot")
	print("[drive] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region fenceshot
## --fenceshot=DIR (windowed, --jet=foot --preset=ramp): the airfield fence
## close to, the wire seen through, and a panel driven over beside it.
var _fence_shot := ""

func tick_fence_shot() -> void:
	if _fence_shot == "" or not world.running or not world.on_foot:
		return
	_fl_shot = _fence_shot
	_fence_shot = ""
	_run_fence_shot()

func _run_fence_shot() -> void:
	for k in 120:
		await world.get_tree().physics_frame
	var y: float = Sim.height_at(300.0, 0.0)
	var n: int = Scenery.current.knock(Vector3(300.0, y + 0.6, 9.0), 1.5, Vector3(8, 0, 0))
	print("[fence] knocked %d panel(s)" % n)
	var hit: int = Obstacles.blocks(Vector3(300.0, y + 1.0, 9.0), 0.3)
	print("[fence] where it was knocked: %s" % ("still solid (id %d)" % hit if hit >= 0 else "open"))
	await _fl_photo("fence_near", Vector3(292.0, y + 1.7, -6.0), Vector3(300.0, y + 1.0, 6.0))
	await _fl_photo("fence_along", Vector3(296.0, y + 1.8, -30.0), Vector3(300.0, y + 0.8, 20.0))
	print("[fence] RESULT: %s" % ("ok" if n > 0 and hit < 0 else "FAILED"))
	world.get_tree().quit()
#endregion

#region kill feed
## --feedtest (--preset=cqb): a kill through a wall goes in the feed as one
## (the weapon with "|wall" on it), one in the open does not, and a sentry's
## round and an attack helicopter's are put down to the streak. With
## --feedshot=DIR (windowed) a picture of the feed with every streak's mark.
var _feed_test := false
var _feed_shot := ""
var _feed_seen: Array = []

func tick_feed_test() -> void:
	if not _feed_test or not world.running or not is_instance_valid(world.cqb) \
			or not is_instance_valid(world.walker):
		return
	_feed_test = false
	_run_feed_test()

func _feed_kill(fr: Soldier, foe: Soldier, at: Vector3, cause: String) -> String:
	foe.global_position = at
	foe.health = 5.0
	var who: String = foe.callsign
	_feed_seen.clear()
	var muzzle: Vector3 = fr.global_position + Vector3(0, 1.35, 0)
	var chest: Vector3 = at + Vector3(0, 1.15, 0)
	var was: String = KillFeed.cause
	KillFeed.cause = cause
	Firearm.fire(world, fr, 0, Firearm.spec("carbine"), muzzle, (chest - muzzle).normalized(), 0.0)
	KillFeed.cause = was
	for i in 60:
		await world.get_tree().physics_frame
		if not _feed_seen.is_empty():
			break
	for e in _feed_seen:
		if String(e["v"]) == who:
			return String(e["w"])
	return "(no kill)"

func _run_feed_test() -> void:
	for k in 120:
		await world.get_tree().physics_frame
	var bad: Array = []
	Sim.kill_event.connect(func(e: Dictionary) -> void: _feed_seen.append(e))
	var fr: Soldier = null
	var foes: Array = []
	for n in world.cqb.soldiers:
		var so := n as Soldier
		if so == null or not so.alive:
			continue
		if so.team == 0 and fr == null:
			fr = so
		elif so.team == 1 and foes.size() < 3:
			foes.append(so)
	if fr == null or foes.size() < 3:
		print("[feed] RESULT: inconclusive -- not enough men (%s, %d)" % [str(fr), foes.size()])
		world.get_tree().quit()
		return
	# up in the air over the street, out of everything's way, and held there
	var base: Vector3 = world.walker.global_position + Vector3(0, 60, 0)
	for so in [fr] + foes:
		(so as Soldier).set_physics_process(false)
		(so as Soldier).set_process(false)
	fr.global_position = base
	var wall: int = Obstacles.add_box(base + Vector3(0, 0, 4.0), 2.0, 3.0, 0.05)
	await world.get_tree().physics_frame
	var w1: String = await _feed_kill(fr, foes[0], base + Vector3(0, 0, 8.0), "")
	print("[feed] through a 10 cm wall: %s" % w1)
	if not w1.ends_with("|wall"):
		bad.append("a kill through a wall was not a wallbang")
	Obstacles.remove(wall)
	var w2: String = await _feed_kill(fr, foes[1], base + Vector3(0, 0, 8.0), "")
	print("[feed] in the open: %s" % w2)
	if w2.ends_with("|wall") or w2.begins_with("(no kill"):
		bad.append("a kill in the open was not a plain one")
	var w3: String = await _feed_kill(fr, foes[2], base + Vector3(3, 0, 8.0), "sentry")
	print("[feed] a sentry's round: %s" % w3)
	if w3 != "sentry":
		bad.append("a sentry's kill was not put down to it")
	var heli := Node3D.new()
	heli.set_meta("streak", "heli")
	KillFeed.cause = "missile"
	var w4: String = KillFeed.weapon_of(heli)
	KillFeed.cause = ""
	heli.free()
	print("[feed] a missile from the attack helicopter: %s" % w4)
	if w4 != "heli|boom":
		bad.append("the attack helicopter's rocket kill was not put down to it with a blast")
	for id in ["switchblade", "nuke", "wp", "dogs", "strike", "carpet", "strafe", "gunship",
			"chopper", "cruise", "barrage", "missile"]:
		if KillFeed.streak_of(id) == "":
			bad.append("%s has no mark of its own" % id)
	if _feed_shot != "":
		var ids: Array = ["carbine|wall", "sniper|wall", "dogs", "sentry", "swarm", "heli",
			"chopper", "gunship", "strafe", "strike", "carpet", "wp", "cruise", "missile",
			"barrage", "mortar", "nuke", "knife"]
		DirAccess.make_dir_recursive_absolute(_feed_shot)
		var k := 0
		while k < ids.size():
			for j in 5:
				if k >= ids.size():
					break
				Sim.kill("Viper %d" % (k + 1), 0, "Hostile %d" % (k + 1), 1, String(ids[k]), k == 1)
				k += 1
			for i in 20:
				await world.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img: Image = world.get_viewport().get_texture().get_image()
			var wd: int = img.get_width()
			img.get_region(Rect2i(wd - 420, 0, 420, mini(img.get_height(), 320))).save_png(
				"%s/feed_%d.png" % [_feed_shot, k])
	print("[feed] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region cars
## --carstest (--carshot=DIR, windowed, for pictures): the vehicles standing in
## a town's streets are cars of the place, lorries and the army's own, each
## with its solid boxes where it is drawn.
var _car_test := false
## --propshot: one picture of each kind of prop, not only the vehicles
var _prop_all := false
## --wreckshot: wreck each car before its picture (`CarWreck`)
var _wreck_shot := false

func tick_cars_test() -> void:
	if not _car_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_car_test = false
	_run_cars_test()

func _run_cars_test() -> void:
	var bad: Array = []
	for k in 240:
		await world.get_tree().physics_frame
	var counts := {}
	var seen := {}
	for t in TownSet.live:
		for pr in (t as TownSet).props:
			var k: String = pr[0]
			if not (k in ["car", "truck", "army", "bus"]):
				continue
			counts[k] = int(counts.get(k, 0)) + 1
			var at: Vector3 = pr[1]
			if not seen.has(k):
				seen[k] = pr
			# solid where it is drawn: a round across it at waist height stops
			var across := Basis(Vector3.UP, float(pr[2])) * Vector3(1, 0, 0)
			var f0: Vector3 = at + Vector3(0, 0.7, 0) - across * 4.0
			var f1: Vector3 = at + Vector3(0, 0.7, 0) + across * 4.0
			if Obstacles.segment(f0, f1) >= 1.0:
				bad.append("a %s with nothing solid where it stands" % k)
	print("[cars] %s; meshes built %d" % [str(counts), StreetCars._cache.size()])
	for k in ["car", "truck", "army"]:
		if int(counts.get(k, 0)) == 0:
			bad.append("no %s in the streets" % k)
	if _fl_shot != "":
		var n := 0
		var order: Array = []
		var kinds_seen := {}
		for t in TownSet.live:
			for pr in (t as TownSet).props:
				if _prop_all:
					if not kinds_seen.has(String(pr[0])):
						kinds_seen[String(pr[0])] = true
						order.append(pr)
					continue
				if String(pr[0]) == "army":
					if not _wreck_shot:
						order.push_front(pr)
				elif String(pr[0]) in ["car", "truck"]:
					order.append(pr)
		for pr in order:
			if n >= (20 if _prop_all else 12):
				break
			var at: Vector3 = pr[1]
			var yaw: float = float(pr[2]) + 0.8
			var eye: Vector3 = at + Basis(Vector3.UP, yaw) * Vector3(0, 0, 6.5 if pr[0] == "car" else 10.0) \
				+ Vector3(0, 1.9, 0)
			var how := ""
			if _wreck_shot:
				how = ["crushed", "burnt", "pressed", "burnt"][n % 4]
				var best: MeshInstance3D = null
				var bd := 3.0
				for t2 in TownSet.live:
					for ch in (t2 as Node).get_children():
						if ch is MeshInstance3D and (ch as Node3D).global_position.distance_to(at) < bd:
							bd = (ch as Node3D).global_position.distance_to(at)
							best = ch
				if best != null:
					Glass.shatter_on(best, false)
					CarWreck.make(best, how, Basis(Vector3.UP, float(pr[2])) * Vector3(4, 0, 0))
				for k in 30:
					await world.get_tree().physics_frame
			await _fl_photo("car%02d_%s%s" % [n, pr[0], "_" + how if how != "" else ""], eye,
				at + Vector3(0, 0.8, 0))
			n += 1
	print("[cars] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad.slice(0, 6))))
	world.get_tree().quit()
#endregion

func tick_floors_test() -> void:
	if not _fl_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_fl_test = false
	_run_floors_test()

## Walk the player along `pts` (world points; y matters on stairs), a key
## held, facing each in turn. Returns whether he got to the last.
func _fl_walk(pts: PackedVector3Array, limit: float) -> bool:
	var w: Walker = world.walker
	var i := 0
	var t := 0.0
	var stuck_t := 0.0
	var last := w.global_position
	while i < pts.size() and t < limit:
		var q: Vector3 = pts[i]
		var d := Vector2(q.x - w.global_position.x, q.z - w.global_position.z)
		var dy_ok: bool = q.y < -1e8 or absf(q.y - w.global_position.y) < 1.4
		if d.length() < (0.5 if i == pts.size() - 1 else 0.35) and dy_ok:
			i += 1
			continue
		w.yaw = atan2(-d.x, -d.y)
		Input.action_press(&"pitch_down", 0.6)
		await world.get_tree().physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
		stuck_t += 1.0 / float(Engine.physics_ticks_per_second)
		if stuck_t > 3.0:
			if w.global_position.distance_to(last) < 0.3:
				print("[floors]   stuck at %s heading for point %d of %d %s" % [
					str(w.global_position), i, pts.size(), str(q)])
				var ahead: Vector3 = w.global_position + Vector3(d.x, 0, d.y).normalized() * 0.3
				_fl_blame(ahead)
				if is_instance_valid(_fl_sh):
					var inv: Transform3D = _fl_sh.frame.affine_inverse()
					print("[floors]     in the building's frame: at %s, heading for %s; core %s" % [
						str((inv * w.global_position).snapped(Vector3.ONE * 0.01)),
						str((inv * Vector3(q.x, w.global_position.y, q.z)).snapped(Vector3.ONE * 0.01)),
						str(_fl_sh.core)])
				break
			last = w.global_position
			stuck_t = 0.0
	Input.action_release(&"pitch_down")
	for k in 10:
		await world.get_tree().physics_frame
	return i >= pts.size()

func _run_floors_test() -> void:
	var bad: Array = []
	for k in 120:
		await world.get_tree().physics_frame
	# every town's buildings have been opened up over a few frames
	var t_wait := Time.get_ticks_msec()
	var shells: Array = []
	while Time.get_ticks_msec() - t_wait < 20000:
		shells.clear()
		for t in TownSet.live:
			shells.append_array((t as TownSet).interiors())
		if not shells.is_empty() and Time.get_ticks_msec() - t_wait > 3000:
			break
		await world.get_tree().process_frame
	var opened := 0
	var lifts := 0
	var us := 0
	var worst := 0
	for t in TownSet.live:
		opened += int((t as TownSet).stats.get("interiors", 0))
		lifts += int((t as TownSet).stats.get("lifts", 0))
		us += int((t as TownSet).stats.get("interior_us", 0))
		worst = maxi(worst, int((t as TownSet).stats.get("interior_worst_us", 0)))
	print("[floors] %d buildings opened, %d with floors to go up to, %d lifts; building them %.1f ms in all, worst %.1f ms; %d boxes in the field" % [
		opened, shells.size(), lifts, us / 1000.0, worst / 1000.0, int(Obstacles.stats.get("count", 0))])
	var why := {}
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var hs: BuildingShell = h[6]
			var key := "stairs" if hs.interior else ("no plan, %d floors over" % roundi(
				(Obstacles.top_of(hs.block_id) - Obstacles.centre_of(hs.block_id).y) / TownSet.STOREY))
			why[key] = int(why.get(key, 0)) + 1
	print("[floors]   %s" % str(why))
	var f_us := 0
	var f_worst := 0
	var f_n := 0
	for t in TownSet.live:
		f_us += int((t as TownSet).stats.get("furnish_us", 0))
		f_worst = maxi(f_worst, int((t as TownSet).stats.get("furnish_worst_us", 0)))
		f_n += int((t as TownSet).stats.get("furniture", 0))
	print("[floors] furnishing them: %d pieces, %.1f ms in all, worst %.1f ms" % [f_n, f_us / 1000.0, f_worst / 1000.0])
	_fl_bench()
	if _fl_bench_only:
		print("[floors] RESULT: bench only")
		world.get_tree().quit()
		return
	if shells.is_empty():
		print("[floors] RESULT: FAILED -- no building with stairs")
		world.get_tree().quit()
		return
	if worst > 40000:
		bad.append("one building's floors took %.0f ms to build" % (worst / 1000.0))
	# the tallest, for the climb
	shells.sort_custom(func(a: BuildingShell, b: BuildingShell) -> bool:
		return a.storeys.size() > b.storeys.size())
	var sh: BuildingShell = shells[0]
	_fl_sh = sh
	var top: int = sh.storeys.size() - 1
	print("[floors] climbing a building of %d floors (%.0f x %.0f m)" % [top + 1, sh.half.x * 2.0, sh.half.y * 2.0])
	var w: Walker = world.walker
	var start: Vector3 = sh.flight_points(0)[0]
	start.y = Sim.height_at(start.x, start.z) + 0.1
	w.global_position = start
	w.vel = Vector3.ZERO
	for k in 20:
		await world.get_tree().physics_frame
	var direct := func(_a: Vector3, b: Vector3) -> PackedVector3Array:
		return PackedVector3Array([Vector3(b.x, -1e9, b.z)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var spot: Array = []
	for k in 20:
		spot = sh.window_spot(rng)
		if not spot.is_empty() and sh.level_at(spot[0]) == top:
			break
	var goal: Vector3 = (spot[0] as Vector3) if not spot.is_empty() else sh.flight_points(top - 1)[3]
	var up: PackedVector3Array = sh.route(0, w.global_position, sh.level_at(goal), goal, direct)
	var got_up: bool = await _fl_walk(up, 90.0)
	var lvl: int = sh.level_at(w.global_position)
	print("[floors] up the stairs: %s, on floor %d of %d, %.1f m up" % [
		"there" if got_up else "NOT there", lvl, top, w.global_position.y - start.y])
	if not got_up or lvl != sh.level_at(goal):
		bad.append("the player did not get up the stairs (floor %d, wanted %d)" % [lvl, sh.level_at(goal)])
	if _fl_shot != "" and got_up:
		await _fl_photo("window", w.global_position + Vector3(0, 1.6, 0),
			w.global_position + (sh.frame.basis * (spot[1] as Vector3) if not spot.is_empty() else Vector3.FORWARD) * 30.0)
	# and back down
	var down_to: Vector3 = sh.flight_points(0)[0]
	var down: PackedVector3Array = sh.route(sh.level_at(w.global_position), w.global_position, 0, down_to, direct)
	var got_down: bool = await _fl_walk(down, 90.0)
	print("[floors] down again: %s, floor %d, %.1f m off the street" % [
		"there" if got_down else "NOT there", sh.level_at(w.global_position),
		w.global_position.y - Sim.height_at(w.global_position.x, w.global_position.z)])
	if not got_down or sh.level_at(w.global_position) != 0:
		bad.append("the player did not get back down the stairs")
	# the lift
	var lf: Lift = null
	for s2 in shells:
		if is_instance_valid((s2 as BuildingShell).lift):
			lf = (s2 as BuildingShell).lift
			break
	if lf == null:
		print("[floors] no lift in this town")
	else:
		var lsh: BuildingShell = lf.shell
		var in_car: Vector3 = lf._centre(lf.at_y)
		w.global_position = in_car + Vector3(0, 0.05, 0)
		w.vel = Vector3.ZERO
		for k in 20:
			await world.get_tree().physics_frame
		var rides: bool = lf.carries(w.global_position)
		var top_k: int = lf.tops.size() - 1
		lf.call_to(top_k)
		var tt := 0.0
		while (lf.moving() or lf.floor_i != top_k) and tt < 40.0:
			await world.get_tree().physics_frame
			tt += 1.0 / float(Engine.physics_ticks_per_second)
		for k in 30:
			await world.get_tree().physics_frame
		var want_y: float = lsh.frame.origin.y + float(lf.tops[top_k])
		print("[floors] the lift: in the car %s; up to floor %d in %.1f s, the man %.2f m off its floor" % [
			"yes" if rides else "NO", top_k, tt, w.global_position.y - want_y])
		if not rides or absf(w.global_position.y - want_y) > 0.3:
			bad.append("the lift did not carry the man up (%.2f m off)" % (w.global_position.y - want_y))
		# out of the doors
		var mid: float = (float(lf.shaft["s0"]) + float(lf.shaft["s1"])) * 0.5
		var out_pt: Vector3 = lsh.frame * lsh.core_point(mid, BuildingShell.SHAFT + 1.5,
			float(lf.tops[top_k]), true)
		var left_it: bool = await _fl_walk(PackedVector3Array([out_pt]), 8.0)
		print("[floors] out of the lift: %s, floor %d" % ["yes" if left_it else "NO", lsh.level_at(w.global_position)])
		if not left_it or lsh.level_at(w.global_position) != top_k:
			bad.append("could not walk out of the lift at the top")
		print("[floors]   lift broken %s, carries %s, moving %s, floor %d, doors %s" % [
			str(lf._broken), str(lf.carries(w.global_position)), str(lf.moving()), lf.floor_i,
			str(lf._doors[lf.floor_i])])
		var near_l: Array = Lift.near(w.global_position + Vector3.ZERO)
		print("[floors]   at the doors: prompt '%s'" % ("" if near_l.is_empty() else String(near_l[2])))
	# a soldier sent to a window on an upper floor: with nobody left to fight on the way, or
	# to come back into the match, and everything he had of his own still on him
	var man: Soldier = null
	world.cqb._queue.clear()
	for s3 in world.cqb.soldiers.duplicate():
		if s3 is Soldier and is_instance_valid(s3) and (s3 as Soldier).is_alive():
			if man == null and (s3 as Soldier).team == 0:
				man = s3
				man.health = 100.0
				man.rearm()
				man._let_him_go()
				man._seen_t = 99.0
				man._alert = 0.0
				man._pinned = 0.0
				man.state = Soldier.ROAM
			else:
				world.cqb.forget_ghost(s3)
				(s3 as Node).queue_free()
	if man == null:
		bad.append("no soldier to send upstairs")
	else:
		var tgt: BuildingShell = shells[mini(1, shells.size() - 1)]
		var perch: Array = []
		for k in 30:
			perch = tgt.window_spot(rng)
			if not perch.is_empty() and tgt.level_at(perch[0]) >= 2:
				break
		if perch.is_empty():
			bad.append("no window to send him to")
		else:
			var p0: Vector3 = world.cqb.free_near(tgt.frame * Vector3(0, 0, tgt.half.y + 8.0))
			if p0 == Vector3.INF:
				p0 = world.cqb.free_near(tgt.frame.origin + Vector3(20, 0, 0))
			man.global_position = Vector3(p0.x, Sim.height_at(p0.x, p0.z), p0.z)
			CqbMatch.scripted = true
			man.set_meta("post", perch[0])
			man.new_orders()
			var t2 := 0.0
			var best := 99.0
			var next_log := 0.0
			while t2 < 120.0 and is_instance_valid(man) and man.is_alive():
				await world.get_tree().physics_frame
				t2 += 1.0 / float(Engine.physics_ticks_per_second)
				# shot on the way, and gone in the frame
				if not is_instance_valid(man):
					break
				if t2 >= next_log:
					next_log += 10.0
					if t2 > 15.0 and t2 < 25.0:
						var inv2: Transform3D = tgt.frame.affine_inverse()
						print("[floors]   his route, in the building's frame (half %s, core %s):" % [str(tgt.half), str(tgt.core)])
						for pi in man._path.size():
							var wpt: Vector2 = man._path[pi]
							var py: float = man._path_y[pi] if pi < man._path_y.size() else -1e9
							var lp3: Vector3 = inv2 * Vector3(wpt.x, py if py > -1e8 else tgt.frame.origin.y, wpt.y)
							print("[floors]     %d %s%s" % [pi, str(lp3.snapped(Vector3.ONE * 0.01)), " <" if pi == man._path_i else ""])
					if t2 > 25.0 and man._path_i < man._path.size():
						var wp: Vector2 = man._path[man._path_i]
						var to_wp := Vector3(wp.x - man.global_position.x, 0, wp.y - man.global_position.z)
						print("[floors]   next point %s (y %.1f), %.1f m off" % [str(wp),
							man._path_y[man._path_i] if man._path_i < man._path_y.size() else 0.0, to_wp.length()])
						_fl_blame(man.global_position + to_wp.normalized() * 0.3)
					print("[floors]   t=%.0f state %d at %s floor %d, goal %s up %s, path %d/%d (y %d)" % [
						t2, man.state, str(man.global_position.snapped(Vector3.ONE * 0.1)),
						tgt.level_at(man.global_position), str(man._goal.snapped(Vector3.ONE * 0.1)),
						str(man._goal_up), man._path_i, man._path.size(), man._path_y.size()])
				best = minf(best, man.global_position.distance_to(perch[0]))
				if man.global_position.distance_to(perch[0]) < 1.5:
					break
			if not is_instance_valid(man):
				print("[floors] the soldier sent upstairs died on the way")
				bad.append("the soldier died on the way up")
				man = null
			var mk: int = tgt.level_at(man.global_position) if man != null else -1
			var off_by: float = man.global_position.distance_to(perch[0]) if man != null else 99.0
			print("[floors] a soldier sent to a window on floor %d: on floor %d after %.0f s, %.1f m from it (nearest %.1f)" % [
				tgt.level_at(perch[0]), mk, t2, off_by, best])
			if man != null and (mk != tgt.level_at(perch[0]) or off_by > 2.5):
				bad.append("the soldier did not get up to the window")
			CqbMatch.scripted = false
	if _fl_shot != "":
		var o: Vector3 = sh.frame.origin
		var eye := o + sh.frame.basis * Vector3(0, 0, sh.half.y + 22.0)
		eye.y = Sim.height_at(eye.x, eye.z) + 1.7
		await _fl_photo("street", eye, o + Vector3(0, 8, 0))
		var eye2 := o + Vector3(60, 45, 70)
		await _fl_photo("above", eye2, o)
	print("[floors] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

## What is in the way at `p`: the box, and what part of which building it is.
func _fl_blame(p: Vector3) -> void:
	var id: int = Obstacles.blocks(p, Walker.BODY_R)
	if id < 0:
		print("[floors]     nothing in the way at %s (floor under %.2f)" % [str(p),
			Obstacles.floor_under(p.x, p.z, p.y)])
		return
	var what := "not a building's"
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var hs: BuildingShell = h[6]
			if id == hs.block_id:
				what = "the block (first floor slab)"
			for k in hs.storeys.size():
				for part in (hs.storeys[k] as Dictionary)["parts"]:
					if int(part[2]) == id:
						what = "storey %d %s, size %s mid %s (frame)" % [k, String(part[4]),
							str(part[0]), str(part[1])]
			if is_instance_valid(hs.lift):
				for dd in hs.lift._doors:
					if int(dd[0]) == id:
						what = "a lift door, open %s" % str(dd[1])
	var c: Vector3 = Obstacles.centre_of(id)
	print("[floors]     in the way: box %d base %.2f top %.2f (feet %.2f), half %s: %s" % [
		id, c.y, Obstacles.top_of(id), p.y, str(Obstacles.half_of(id)), what])

func _fl_photo(nm: String, eye: Vector3, look: Vector3) -> void:
	DirAccess.make_dir_recursive_absolute(_fl_shot)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.near = 0.05
	cam.far = 20000.0
	cam.fov = 70.0
	cam.global_transform = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
	cam.make_current()
	for i in 20:
		await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png("%s/floors_%s.png" % [_fl_shot, nm])
	cam.queue_free()
	if is_instance_valid(world.walker) and is_instance_valid(world.walker.cam):
		world.walker.cam.make_current()
#endregion


# ------------------------------------------------------------------- doors
## --doortest (--preset=cqb): the doors in the town's buildings. How many hang
## once the interiors near the player are built; one walked into, one run into,
## one kicked; and how many the men the game moves get through on their own in
## a minute of fighting.
var _door_test := false

func tick_door() -> void:
	if _door_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_door_test = false
		_run_door_test()

func _door_near(w: Walker, skip: Array) -> Door:
	var best: Door = null
	var bd := 1e9
	for d in Door.all:
		var door: Door = d
		if not is_instance_valid(door) or not door.is_shut() or skip.has(door):
			continue
		# a ground floor one, with room in front of it to stand
		if absf(door.global_position.y - Sim.height_at(door.global_position.x,
				door.global_position.z)) > 1.6:
			continue
		var dd: float = door.global_position.distance_to(w.global_position)
		if dd < bd:
			bd = dd
			best = door
	return best

## Stand him `back` in front of `door`, facing it, on whichever side is open.
func _face_door(w: Walker, door: Door, back: float) -> bool:
	var xf: Transform3D = door.global_transform
	for sgn in [1.0, -1.0]:
		var p: Vector3 = xf * Vector3(0, 0, sgn * back)
		p.y = Sim.height_at(p.x, p.z) + 0.05
		var inside: float = door.global_position.y + 0.05
		p.y = maxf(p.y, inside)
		if Obstacles.blocks(p, Walker.BODY_R) >= 0:
			continue
		w.global_position = p
		var to: Vector3 = door.global_position - p
		w.yaw = atan2(-to.x, -to.z)
		w.vel = Vector3.ZERO
		return true
	return false

func _run_door_test() -> void:
	var w: Walker = world.walker
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and sd != w:
			(sd as Node).set_process(false)
			(sd as Node).set_physics_process(false)
	for i in 240:
		await world.get_tree().physics_frame
	print("[door] %d doors hung" % Door.all.size())
	var used: Array = []
	var results: Array = []
	for how in ["walk", "run", "kick"]:
		var door: Door = _door_near(w, used)
		if door == null:
			print("[door] FAIL no shut door left for %s" % how)
			results.append(false)
			continue
		used.append(door)
		if not _face_door(w, door, 2.6 if how == "kick" else 3.5):
			print("[door] FAIL nowhere to stand before door for %s" % how)
			results.append(false)
			continue
		# stopped against it, shut: it is a wall
		var blocked: bool = Obstacles.blocks(door.global_position + Vector3(0, 0.1, 0), 0.3) >= 0
		var ok := false
		if how == "kick":
			var ft: Vector3 = door.global_position - w.global_position
			ft.y = 0.0
			w.global_position += ft.normalized() * (ft.length() - 1.0)
			for i in 10:
				await world.get_tree().physics_frame
			Sim._taps[&"melee"] = Time.get_ticks_msec()
			for i in 60:
				await world.get_tree().physics_frame
			ok = not is_instance_valid(door) or door.state == Door.GONE
		else:
			if how == "run":
				Input.action_press(&"throttle_up")
			Input.action_press(&"pitch_down")
			var t0: Vector3 = w.global_position
			for i in 150:
				await world.get_tree().physics_frame
			Input.action_release(&"pitch_down")
			Input.action_release(&"throttle_up")
			var opened: bool = not is_instance_valid(door) or door.state != Door.SHUT
			var through: float = w.global_position.distance_to(t0)
			ok = opened and through > 4.0
			print("[door] %s: opened=%s moved %.1f m, rate %.1f" % [how, opened, through,
				door._rate if is_instance_valid(door) else -1.0])
		print("[door] %s: was solid=%s -> %s" % [how, blocked, "PASS" if ok else "FAIL"])
		results.append(ok and blocked)
	# the men, let loose
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and sd != w:
			(sd as Node).set_process(true)
			(sd as Node).set_physics_process(true)
	var shut0 := 0
	for d in Door.all:
		if is_instance_valid(d) and (d as Door).is_shut():
			shut0 += 1
	var start: Dictionary = {}
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and sd != w:
			start[sd] = (sd as Node3D).global_position
	var near_door := 0
	for i in 60 * 60:
		await world.get_tree().physics_frame
		if i % 30 == 0:
			for sd in start:
				if not is_instance_valid(sd):
					continue
				for d in Door.all:
					if is_instance_valid(d) and (d as Door).is_shut() \
							and (d as Node3D).global_position.distance_to((sd as Node3D).global_position) < 1.2:
						near_door += 1
	var moved := 0.0
	var n_alive := 0
	for sd in start:
		if is_instance_valid(sd):
			moved += (sd as Node3D).global_position.distance_to(start[sd])
			n_alive += 1
	print("[door] %d men, mean moved %.0f m, %d samples within 1.2 m of a shut door" % [
		n_alive, moved / maxf(n_alive, 1), near_door])
	var shut1 := 0
	for d in Door.all:
		if is_instance_valid(d) and (d as Door).is_shut():
			shut1 += 1
	print("[door] AI opened %d doors in 60 s (%d -> %d shut)" % [shut0 - shut1, shut0, shut1])
	# one of ours told to stand on the far side of a shut door
	var gd: Door = _door_near(w, used)
	var ai_ok := false
	if gd != null:
		var xf: Transform3D = gd.global_transform
		var a: Vector3 = xf * Vector3(0, 0, 4.0)
		var b: Vector3 = xf * Vector3(0, 0, -4.0)
		if Obstacles.blocks(Vector3(a.x, Sim.height_at(a.x, a.z) + 0.1, a.z), 0.4) >= 0:
			var t: Vector3 = a
			a = b
			b = t
		# nobody else about to distract him, and his post an order
		for sd in world.cqb.soldiers:
			if is_instance_valid(sd) and sd != w:
				(sd as Node).set_process(false)
				(sd as Node).set_physics_process(false)
				(sd as Node3D).global_position += Vector3(0, -500, 0)
		CqbMatch.scripted = true
		if OS.get_environment("DOOR_BASE") == "1":
			gd._clear_box()
			for i in 30:
				await world.get_tree().physics_frame
		var man: Soldier = world.cqb.spawn_man(0, a, "", "Doorman", b)
		b = man.get_meta("post", b)
		print("[door] doorman from %s to %s, door at %s" % [a, b, gd.global_position])
		var min_d := 1e9
		var path_len := 0.0
		var last: Vector3 = man.global_position
		for i in 60 * 25:
			await world.get_tree().physics_frame
			if not is_instance_valid(man):
				break
			min_d = minf(min_d, man.global_position.distance_to(gd.global_position) if is_instance_valid(gd) else 0.0)
			path_len += man.global_position.distance_to(last)
			last = man.global_position
			if Vector2(man.global_position.x - b.x, man.global_position.z - b.z).length() < 1.5:
				break
		var opened: bool = not is_instance_valid(gd) or not gd.is_shut()
		var at_b: float = Vector2(man.global_position.x - b.x, man.global_position.z - b.z).length() \
			if is_instance_valid(man) else -1.0
		ai_ok = opened and at_b >= 0.0 and at_b < 2.0
		print("[door] doorman closest to the door %.2f m, walked %.1f m" % [min_d, path_len])
		print("[door] AI through a door to his post: opened=%s, %.1f m off it -> %s" % [opened, at_b,
			"PASS" if ai_ok else "FAIL"])
	results.append(ai_ok)
	var all_ok: bool = not results.has(false)
	print("[door] %s" % ("ALL PASS" if all_ok else "SOME FAIL"))
	world.get_tree().quit()


# --------------------------------------------------------------- car guns
## --cargunstest (--preset=race): shooting from a car. A man beside you, and a
## car of theirs alongside with a man in it: he leans out and shoots at it.
## Then the driver's pistol out of his own window at it, and across the car,
## which he cannot.
var _car_guns_test := false

func _car_guns_drive() -> void:
	var car: Tank = world.tank
	var g: CarGuns = car.car_guns
	if g == null:
		print("[carguns] RESULT: FAILED -- no CarGuns on %s" % car.kind)
		world.get_tree().quit()
		return
	car.passengers = 1
	# off the grid: held there for the countdown, nobody leans out
	car.freeze = false
	var xf: Transform3D = car.global_transform
	var right: Vector3 = xf.basis.x
	var side: float = g._side(1)
	# theirs, 14 m off the passenger's side, crewed and sitting still
	var at: Vector3 = xf.origin + right * side * 14.0
	at.y = Sim.height_at(at.x, at.z) + 1.0
	var foe: Tank = world._spawn_tank(at, 0.0, 1, "car_saloon")
	foe.ai = true
	foe.set_physics_process(false)
	var hp0: float = foe.health
	for i in 240:
		await world.get_tree().physics_frame
		if i % 40 == 0:
			print("[carguns]   t%d lean %.2f target %s cd %.2f burst %d ammo %d reload %.2f shots %d freeze %s" % [i, g._rider_lean, str(g._rider_target), g._rider_cd, g._rider_burst, g._rider_ammo, g._rider_reload, g.rider_shots, car.freeze])
	# his upper body out over his hips
	var leaned: Vector3 = ((car.crew[1]["node"] as Node3D).get_meta("upper", Transform3D.IDENTITY) as Transform3D).origin
	print("[carguns] passenger: %d rounds, leaned out %.2f m, their car %.0f -> %.0f hp" % [
		g.rider_shots, leaned.length(), hp0, foe.health if is_instance_valid(foe) else -1.0])
	var rider_ok: bool = g.rider_shots > 0 and leaned.length() > 0.3 \
		and (not is_instance_valid(foe) or foe.health < hp0)
	# the driver: point the view at it on the passenger's side -- across the car
	car.passengers = 0
	for i in 30:
		await world.get_tree().physics_frame
	var foe2_at: Vector3 = xf.origin + right * g._side(0) * 14.0
	foe2_at.y = Sim.height_at(foe2_at.x, foe2_at.z) + 1.0
	var foe2: Tank = world._spawn_tank(foe2_at, 0.0, 1, "car_hatch")
	foe2.ai = true
	foe2.set_physics_process(false)
	var h2: float = foe2.health
	var cam: Camera3D = car.cam
	var shots0: int = g.shots
	# across himself first
	cam.global_transform = Transform3D(Basis.looking_at(at - cam.global_position), cam.global_position)
	g.player_fire(true, true, 0.016)
	var across: int = g.shots - shots0
	for k in 8:
		for i in 12:
			await world.get_tree().physics_frame
		car.gunner = false
		var c0: Vector3 = car.global_position + Vector3(0, 1.4, 0)
		cam.global_transform = Transform3D(Basis.looking_at(foe2.global_position + Vector3(0, 0.8, 0) - c0), c0)
		g.player_fire(true, true, 0.2)
	for i in 60:
		await world.get_tree().physics_frame
	var own: int = g.shots - shots0 - across
	# (the first round through the glass may be the end of its driver, and the car has not a scratch)
	var shot2: bool = is_instance_valid(foe2) and foe2.crew_dead
	print("[carguns] driver: %d across the car (want 0), %d out of his window, their car %.0f -> %.1f hp%s, own car %.0f hp" % [
		across, own, h2, foe2.health if is_instance_valid(foe2) else -1.0,
		" and its driver shot" if shot2 else "", car.health])
	var drv_ok: bool = across == 0 and own >= 6 \
		and (not is_instance_valid(foe2) or shot2 or foe2.health < h2)
	# over into the other seat: somebody drives, and his rifle out of the window
	var rc: Race = world.race
	rc.t = maxf(rc.t, 0.5)
	for r in rc.racers:
		(r["tank"] as Tank).freeze = false
	Sim._taps[&"gunner_station"] = Time.get_ticks_msec()
	for i in 10:
		await world.get_tree().physics_frame
	var seat_ok: bool = g.player_seat == 1 and rc.autopilot
	var p0: Vector3 = car.global_position
	for i in 60 * 6:
		await world.get_tree().physics_frame
	var raced: float = car.global_position.distance_to(p0)
	# and off the course, the driver who keeps to the road
	rc.me = null
	var p1: Vector3 = car.global_position
	var off_max := 0.0
	for i in 60 * 8:
		await world.get_tree().physics_frame
		if i > 120:
			off_max = maxf(off_max, Sim.roads.road_distance(car.global_position.x, car.global_position.z))
	var cruised: float = car.global_position.distance_to(p1)
	rc.me = car
	print("[carguns] passenger seat: %s, the race's driver took it %.0f m, the road driver %.0f m (at most %.1f m off the road)" % [
		seat_ok, raced, cruised, off_max])
	# a target on the passenger's side, and the trigger held
	var px: Transform3D = car.global_transform
	var f3_at: Vector3 = px.origin + px.basis.x * g._side(1) * 16.0
	f3_at.y = Sim.height_at(f3_at.x, f3_at.z) + 1.0
	var foe3: Tank = world._spawn_tank(f3_at, 0.0, 1, "car_estate")
	foe3.driven = true
	foe3.set_physics_process(false)
	var h3: float = foe3.health
	car.gunner = true
	var ps0: int = g.p_shots
	Input.action_press(&"fire")
	for i in 90:
		var d3: Vector3 = foe3.global_position + Vector3(0, 0.8, 0) - (car.global_transform * g.passenger_eye())
		var l3: Vector3 = car.global_transform.basis.inverse() * d3
		var a3: float = atan2(-l3.x, -l3.z)
		car.aim_yaw = -(a3 + car.global_rotation.y)
		car.aim_pitch = 0.0
		await world.get_tree().physics_frame
	Input.action_release(&"fire")
	for i in 30:
		await world.get_tree().physics_frame
	var lean_p: float = g._p_lean
	print("[carguns] from the passenger seat with %s: %d rounds, their car %.0f -> %.0f hp" % [
		String(g._player_kit().get("id", "?")), g.p_shots - ps0, h3,
		foe3.health if is_instance_valid(foe3) else -1.0])
	var pass_ok: bool = seat_ok and raced > 10.0 and cruised > 30.0 and off_max < 8.0 \
		and g.p_shots - ps0 >= 3 and (not is_instance_valid(foe3) or foe3.health < h3)
	Sim._taps[&"gunner_station"] = Time.get_ticks_msec()
	for i in 10:
		await world.get_tree().physics_frame
	print("[carguns] back at the wheel: %s (lean was %.2f)" % [g.player_seat == 0 and not rc.autopilot, lean_p])
	print("[carguns] RESULT: %s" % ("ok" if rider_ok and drv_ok and pass_ok else "FAILED"))
	world.get_tree().quit()


# ------------------------------------------------------------ police escape
## --policetest (--preset=police): yours driven on the line at a racer's pace
## for two minutes with the police after it. How close they stay, how much
## the man leaning out of their window fires and hits, what the stingers and
## roadblocks did -- and then one stinger driven over on purpose, to see the
## tyres go, flat, off the rim, with sparks.
var _police_test := false

func _police_drive(pe: PoliceEscape) -> void:
	if pe == null:
		print("[police] RESULT: FAILED -- not a police escape")
		world.get_tree().quit()
		return
	var tk: Tank = pe.me
	tk.scripted = true
	pe.autopilot = true
	for r in pe.racers:
		if r["tank"] == tk:
			r["at"] = 4
			r["skill"] = 0.85
			r["stuck"] = 0.0
	while pe.t < 0.2:
		await world.get_tree().physics_frame
	var hp0: float = tk.health
	var gaps: Array = []
	var rider_shots := 0
	var t0: float = pe.t
	var last := -100.0
	while pe.t - t0 < 120.0 and not pe.finished:
		await world.get_tree().physics_frame
		if pe.t - last >= 5.0:
			last = pe.t
			var near := INF
			var rs := 0
			var pv := ""
			for r in pe.racers:
				if r.has("police") and is_instance_valid(r["tank"]):
					var pt: Tank = r["tank"]
					pv += "%.0f/%.1f/g%d/%s " % [pt.linear_velocity.length(), pt.in_throttle, pt.gear,
						"B" if pt.in_brake else "-"]
					near = minf(near, pt.global_position.distance_to(tk.global_position))
					if pt.car_guns != null:
						rs += pt.car_guns.rider_shots
			rider_shots = maxi(rider_shots, rs)
			gaps.append(near)
			var es: EngineSound = tk.get_node_or_null("EngineSound") as EngineSound
			if es != null:
				print("[police] your engine: gear %d, %.0f rpm, pitch %.2f, %.1f dB, playing %s" % [
					tk.gear, tk.rpm, es.pitch_scale, es.volume_db, es.playing])
			print("[police] t %3.0f  cp %d  you %.0f m/s  police %s m (%s) their rounds %d  your hp %.0f  tyres out %d  seat %.0f%s%s%s" % [
				pe.t, int(pe.racers[0]["cp"]), tk.linear_velocity.length(),
				str(int(near)) if near < INF else "-", pv, rs, tk.health, pe.tyres_out, tk.seat_hp,
				"  DRIVER DEAD" if tk.crew_dead else "", "  FROZEN" if tk.freeze else "",
				"  occupied" if tk.occupied else ""])
	print("[police] after the chase: busted=%s escaped=%s, hp %.0f -> %.0f, units lost %d, cause '%s', last knocks %s" % [
		pe.busted, pe.escaped, hp0, tk.health, pe.units_lost, tk.last_cause,
		str(tk.crash_log.slice(maxi(tk.crash_log.size() - 3, 0)))])
	var chase_ok: bool = rider_shots > 0 and not gaps.is_empty()
	# a stinger, on purpose: the car put in front of one and driven across
	var sp: Array = pe._strips[0] if not pe._strips.is_empty() else []
	var tyre_ok := false
	if not sp.is_empty():
		pe.autopilot = false
		# a fresh car for it: yours may be in pieces by now
		var fresh: Tank = world._spawn_tank(tk.global_position + Vector3(0, 0, 0), 0.0, 0, "car_saloon")
		fresh.driven = true
		fresh.scripted = true
		tk = fresh
		var a: Vector3 = sp[0]
		var b: Vector3 = sp[1]
		var mid: Vector3 = (a + b) * 0.5
		var across: Vector3 = (b - a).normalized()
		var along := Vector3(-across.z, 0, across.x)
		for r in pe.racers:
			if r.has("police") and is_instance_valid(r["tank"]):
				(r["tank"] as Tank).freeze = true
		pe._put(tk, mid - along * 14.0, atan2(-along.x, -along.z))
		tk.health = 200.0
		for i in 60 * 12:
			tk.in_throttle = 0.6
			tk.in_steer = 0.0
			tk.in_brake = false
			await world.get_tree().physics_frame
			if (tk.global_position - mid).dot(along) > 6.0:
				break
		var miss: float = Geometry3D.get_closest_point_to_segment(tk.global_position, a, b) \
			.distance_to(tk.global_position)
		print("[police] past the stinger by %.1f m (%.1f m off it now)" % [
			(tk.global_position - mid).dot(along), miss])
		for i in 120:
			tk.in_throttle = 0.4
			await world.get_tree().physics_frame
		var st: PackedInt32Array = tk.tyres.state
		print("[police] over the stinger: tyre states %s (0 ok 1 leaking 2 flat 3 rim), air %s" % [
			str(st), str(tk.tyres.air)])
		var down: int = 0
		for x in st:
			if x != Tyres.OK:
				down += 1
		# on the flat, far enough to come off the rim
		for i in 60 * 30:
			tk.in_throttle = 0.9
			tk.in_steer = 0.0
			await world.get_tree().physics_frame
		var rims := 0
		var sparking := 0
		for i in tk.tyres.state.size():
			if tk.tyres.state[i] == Tyres.RIM:
				rims += 1
			var p: Puffs = tk.tyres._sparks[i]
			if p != null and p.emitting:
				sparking += 1
		print("[police] shred %s touching %s speed %.1f" % [str(tk.tyres._shred), str(tk.tyres.touching), tk.speed])
		print("[police] driven on: %d on the rim, %d sparking, %.0f m/s, body %.2f m off the road" % [
			rims, sparking, tk.linear_velocity.length(),
			tk.global_position.y - Sim.height_at(tk.global_position.x, tk.global_position.z)])
		tyre_ok = down >= 1 and rims >= 1
	# blown up: wheels off it, and down into its own hole
	tk.in_throttle = 0.0
	tk.in_brake = true
	for i in 60 * 8:
		await world.get_tree().physics_frame
		if tk.linear_velocity.length() < 0.3:
			break
	tk.linear_velocity = Vector3.ZERO
	for i in 60:
		await world.get_tree().physics_frame
	var y0: float = tk.global_position.y
	var g0: float = Sim.height_at(tk.global_position.x, tk.global_position.z) - Craters.dip(tk.global_position.x, tk.global_position.z)
	var nc0: int = Craters.list.size()
	var bp: Vector3 = tk.global_position + Vector3(0, 1.5, 0)
	var bg: float = Sim.height_at(bp.x, bp.z)
	print("[police] blast at %.2f over the ground, floor under %.2f, deck %.2f, sea %.2f" % [bp.y - bg,
		Obstacles.floor_under(bp.x, bp.z, bp.y + 0.3) - bg, Sim.roads.bridge_floor(bp.x, bp.z, bp.y + 0.3) - bg,
		Sim.sea_at(bp.x, bp.z) - bg])
	tk.take_hit(tk.health + 500.0, null)
	for i in 30:
		await world.get_tree().physics_frame
	print("[police] craters %d -> %d" % [nc0, Craters.list.size()])
	# (one standing still with little left in its tank digs none)
	var cc: Vector3 = (Craters.list[-1] as Array)[0] if Craters.list.size() > nc0 else tk.global_position
	var trace: Array = []
	for i in 8:
		for j in 30:
			await world.get_tree().physics_frame
		trace.append("%.1fm/%.2f/up%.2f" % [Vector2(tk.global_position.x - cc.x, tk.global_position.z - cc.z).length(),
			Craters.dip(tk.global_position.x, tk.global_position.z), tk.global_transform.basis.y.y])
	var hole: float = Craters.dip(tk.global_position.x, tk.global_position.z)
	for i in 60 * 4:
		await world.get_tree().physics_frame
	print("[police] wreck trace (from crater middle / dip / up): %s" % " ".join(trace))
	print("[police] wreck: crater %.2f m under it, wreck went down %.2f m (stood %.2f over the old ground, now %.2f over the new)" % [
		-hole, y0 - tk.global_position.y, y0 - g0,
		tk.global_position.y - Sim.height_at(tk.global_position.x, tk.global_position.z)])
	var off := 0
	for i in tk.tyres.state.size():
		if tk.tyres.gone(i):
			off += 1
	print("[police] wrecked: %d wheels thrown" % off)
	print("[police] RESULT: %s" % ("ok" if chase_ok and tyre_ok and off >= 1 else "FAILED"))
	world.get_tree().quit()


# ------------------------------------------------------------------ cover
## --covertest (--preset=cqb): taking cover. Behind something waist high:
## into it, along it to its end, a burst blind over the top, and up on the
## sights. Against a building wall at its corner: blind round it, and leaned
## out on the sights. And one of theirs pinned in cover, firing blind back.
var _cover_test := false

func tick_cover() -> void:
	if _cover_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_cover_test = false
		_run_cover_test()

## The nearest box standing on the ground, between `lo` and `hi` tall, at
## least `long` metres along its longer side, with room in front of it.
func _cover_box(w: Walker, lo: float, hi: float, long: float, skip: Array) -> int:
	var best := -1
	var bd := 120.0
	var here: Vector3 = w.global_position
	for id in Obstacles._dead.size():
		if Obstacles._dead[id] != 0 or skip.has(id) or Door.by_box.has(id):
			continue
		var c: Vector3 = Obstacles.centre_of(id)
		var d: float = Vector2(c.x - here.x, c.z - here.z).length()
		if d > bd:
			continue
		var b: int = id * Obstacles.STRIDE
		var base: float = Obstacles._ent[b + 1]
		var tall: float = Obstacles._ent[b + 4]
		var g: float = Sim.height_at(c.x, c.z)
		if absf(base - g) > 0.5 or base + tall - g < lo or base + tall - g > hi:
			continue
		var h: Vector2 = Obstacles.half_of(id)
		if maxf(h.x, h.y) * 2.0 < long:
			continue
		bd = d
		best = id
	return best

## Stand him in front of the long face of box `id`, `t` of the way along it
## (-1..1), facing out from it.
func _before(w: Walker, id: int, t: float) -> bool:
	var c: Vector3 = Obstacles.centre_of(id)
	var h: Vector2 = Obstacles.half_of(id)
	var yaw: float = Obstacles.yaw_of(id)
	var bs := Basis(Vector3.UP, yaw)
	var long_x: bool = h.x >= h.y
	var ax: Vector3 = bs * (Vector3(1, 0, 0) if long_x else Vector3(0, 0, 1))
	var nx: Vector3 = bs * (Vector3(0, 0, 1) if long_x else Vector3(1, 0, 0))
	var run: float = h.x if long_x else h.y
	var off: float = (h.y if long_x else h.x) + 0.9
	for sg in [1.0, -1.0]:
		var p: Vector3 = c + ax * run * t + nx * sg * off
		p.y = Sim.height_at(p.x, p.z) + 0.02
		if Obstacles.blocks(p, Walker.BODY_R) >= 0:
			continue
		w.global_position = p
		w.vel = Vector3.ZERO
		var out: Vector3 = nx * sg
		w.yaw = atan2(-out.x, -out.z)
		return true
	return false

func _run_cover_test() -> void:
	var w: Walker = world.walker
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and sd != w:
			(sd as Node).set_process(false)
			(sd as Node).set_physics_process(false)
			(sd as Node3D).global_position += Vector3(0, -500, 0)
	for i in 180:
		await world.get_tree().physics_frame
	var bad: Array = []
	# ---- low cover
	var low_id: int = _cover_box(w, 0.8, 1.35, 2.0, [])
	if low_id < 0:
		print("[cover] FAIL -- no low cover in reach")
		bad.append("no low cover")
	else:
		_before(w, low_id, 0.0)
		for i in 10:
			await world.get_tree().physics_frame
		var fp: Vector3 = w.global_position
		var ln := ""
		for hh in [0.3, 0.6, 1.0, 1.55]:
			for dd in [0.5, 0.9, 1.2]:
				var q: Vector3 = fp + Vector3(-sin(w.yaw), 0, -cos(w.yaw)) * -float(dd) + Vector3(0, hh, 0)
				ln += "%s@%.1f/%.1f " % [Obstacles.hit(q, 0.04), hh, dd]
		print("[cover] before: on_floor %s prone %s trav '%s' wall %d, feet %.2f over ground, box base %.2f top %.2f; probes behind: %s" % [
			w.on_floor, w.prone, w._trav, w._wall, fp.y - Sim.height_at(fp.x, fp.z),
			Obstacles._ent[low_id * Obstacles.STRIDE + 1] - fp.y, Obstacles.top_of(low_id) - fp.y, ln])
		print("[cover] enter() -> %s, active %s" % [w.cover.enter(), w.cover.active])
		w.cover.leave()
		Sim._taps[&"cover"] = Time.get_ticks_msec()
		for i in 20:
			await world.get_tree().physics_frame
		var cv: WalkerCover = w.cover
		# back to it: his body faces out of it whichever way the view goes
		w.yaw += 2.6
		for i in 30:
			await world.get_tree().physics_frame
		var body_out: float = (-w.global_transform.basis.z).dot(cv.n)
		print("[cover] low: in cover %s, low %s, crouched %s, edge %d, body facing out %.2f with the view turned %.1f rad off it" % [
			cv.active, cv.low, w.crouching, cv.edge, body_out, absf(w.body.in_aim_yaw)])
		if body_out < 0.9:
			bad.append("his back is not to the wall")
		if not (cv.active and cv.low and w.crouching):
			bad.append("not down in low cover")
		# along it, right, until it ends
		var p0: Vector3 = w.global_position
		var wall_d0: float = (p0 - Obstacles.centre_of(low_id)).dot(cv.n)
		# facing out from it, so right is along +along... or whichever way
		var key: StringName = &"roll_right"
		Input.action_press(key)
		for i in 60 * 6:
			await world.get_tree().physics_frame
			if cv.edge != 0 and i > 30:
				break
		for i in 30:
			await world.get_tree().physics_frame
		Input.action_release(key)
		var moved: float = (w.global_position - p0).dot(cv.along)
		var wall_d1: float = (w.global_position - Obstacles.centre_of(low_id)).dot(cv.n)
		print("[cover] along it %.2f m, off its face %.2f -> %.2f m, at an end %d, still in %s" % [
			moved, wall_d0, wall_d1, cv.edge, cv.active])
		if absf(moved) < 0.5 or absf(wall_d1 - wall_d0) > 0.35 or not cv.active:
			bad.append("did not keep along the cover")
		# blind at the end of it: round the corner, not over the top
		var over: Vector3 = -cv.n
		w.yaw = atan2(-over.x, -over.z)
		w.pitch = 0.05
		var top: float = Obstacles.top_of(low_id)
		var end_x: float = (w.global_position - p0).dot(cv.along)
		var out_most := -INF
		var pose_x := 0.0
		var aim_off := 0.0
		Input.action_press(&"foot_fire")
		for i in 60:
			await world.get_tree().physics_frame
			out_most = maxf(out_most, (w.body.muzzle_pos() - w.global_position).dot(cv.along * float(cv.edge)))
			pose_x = maxf(pose_x, absf(cv.pose.x))
			if i > 30:
				aim_off = maxf(aim_off, absf(w.body.in_aim_yaw))
			if i == 40:
				await _cover_pic("blind_low_end")
		Input.action_release(&"foot_fire")
		for i in 30:
			await world.get_tree().physics_frame
		print("[cover] blind at the low end: round the corner %.2f, muzzle %.2f m out past him, aim %.2f rad off his body" % [
			pose_x, out_most, aim_off])
		if pose_x < 0.5 or out_most < 0.4:
			bad.append("over the top at the end, not round it")
		if aim_off > WalkerCover.BLIND_TURN + 0.3:
			bad.append("aimed round the back of his head blind")
		# back along it off the end, and blind over the top: turned to face
		# over it, trigger without the sights
		var view_right := Vector3(cos(w.yaw), 0.0, -sin(w.yaw))
		var back_key: StringName = &"roll_right" if view_right.dot(-cv.along * float(cv.edge)) > 0.0 else &"roll_left"
		Input.action_press(back_key)
		for i in 60 * 3:
			await world.get_tree().physics_frame
			if cv.edge == 0 and absf((w.global_position - p0).dot(cv.along) - end_x) > 0.8:
				break
		Input.action_release(back_key)
		for i in 20:
			await world.get_tree().physics_frame
		w.yaw = atan2(-over.x, -over.z)
		print("[cover] back from the end: edge %d" % cv.edge)
		var a0: int = w.ammo
		var b0: int = cv.blind_shots
		var muzzle_hi := -INF
		Input.action_press(&"foot_fire")
		for i in 60:
			await world.get_tree().physics_frame
			muzzle_hi = maxf(muzzle_hi, w.body.muzzle_pos().y - top)
			if i == 50:
				aim_off = absf(w.body.in_aim_yaw)
				await _cover_pic("blind_over")
		Input.action_release(&"foot_fire")
		for i in 30:
			await world.get_tree().physics_frame
		print("[cover] blind over: %d rounds (%d blind), muzzle got %.2f m over the top, eye %.2f m under it, aim %.2f rad off his body" % [
			a0 - w.ammo, cv.blind_shots - b0, muzzle_hi, top - w.body.eye_pos().y, aim_off])
		if aim_off > WalkerCover.BLIND_TURN + 0.3:
			bad.append("held the weapon behind his head over the top")
		if cv.blind_shots - b0 < 1 or muzzle_hi < 0.05:
			bad.append("no blind fire over the top")
		# up on the sights
		Input.action_press(&"ads")
		for i in 40:
			await world.get_tree().physics_frame
		var eye_up: float = w.body.eye_pos().y - top
		var stood: bool = not w.crouching
		Input.action_release(&"ads")
		for i in 40:
			await world.get_tree().physics_frame
		print("[cover] popped up: stood %s, eye %.2f m over the top; down again %s" % [stood, eye_up, w.crouching])
		if not stood or eye_up < 0.1 or not w.crouching:
			bad.append("did not pop up over it")
		Sim._taps[&"cover"] = Time.get_ticks_msec()
		for i in 10:
			await world.get_tree().physics_frame
		if cv.active:
			bad.append("H did not take him out of cover")
	# ---- a high wall, at its end
	var hi_id: int = _cover_box(w, 2.6, 60.0, 6.0, [])
	if hi_id < 0:
		bad.append("no wall")
	else:
		_before(w, hi_id, 0.85)
		for i in 10:
			await world.get_tree().physics_frame
		Sim._taps[&"cover"] = Time.get_ticks_msec()
		for i in 20:
			await world.get_tree().physics_frame
		var cv2: WalkerCover = w.cover
		# along it to an end, whichever way that is nearer
		var key2: StringName = &"roll_right"
		var go_t := 0
		var p_s: Vector3 = w.global_position
		Input.action_press(key2)
		while go_t < 60 * 5 and cv2.edge == 0:
			await world.get_tree().physics_frame
			go_t += 1
		Input.action_release(key2)
		if cv2.edge == 0:
			key2 = &"roll_left"
			Input.action_press(key2)
			go_t = 0
			while go_t < 60 * 10 and cv2.edge == 0:
				await world.get_tree().physics_frame
				go_t += 1
			Input.action_release(key2)
		print("[cover] high: in %s, low %s, at an end %d after %.1f m" % [cv2.active, cv2.low, cv2.edge,
			w.global_position.distance_to(p_s)])
		if not cv2.active or cv2.low or cv2.edge == 0:
			bad.append("did not get to the end of the wall")
		else:
			# blind round it, looking out past the corner
			var round_dir: Vector3 = (cv2.along * float(cv2.edge) - cv2.n * 0.6).normalized()
			w.yaw = atan2(-round_dir.x, -round_dir.z)
			var b1: int = cv2.blind_shots
			var side_out := -INF
			var face_pt: Vector3 = w.global_position
			Input.action_press(&"foot_fire")
			for i in 60:
				await world.get_tree().physics_frame
				side_out = maxf(side_out, (w.body.muzzle_pos() - face_pt).dot(cv2.along * float(cv2.edge)))
			Input.action_release(&"foot_fire")
			for i in 30:
				await world.get_tree().physics_frame
			print("[cover] blind round the corner: %d rounds, muzzle %.2f m out along the wall past him" % [
				cv2.blind_shots - b1, side_out])
			if cv2.blind_shots - b1 < 1:
				bad.append("no blind fire round the corner")
			Input.action_press(&"ads")
			for i in 40:
				await world.get_tree().physics_frame
			var lean: float = w._lean
			Input.action_release(&"ads")
			print("[cover] leaned out on the sights: %.2f" % lean)
			if absf(lean) < 0.5 or signf(lean) != float(cv2.edge) * signf(w.global_transform.basis.x.dot(cv2.along) + 1e-4):
				bad.append("did not lean out round the corner")
		cv2.leave()
	# ---- a car in one piece
	var spot: Vector3 = w.global_position
	var car_at := Vector3.INF
	for k in 24:
		var a: float = TAU * float(k) / 24.0
		var q: Vector3 = spot + Vector3(cos(a), 0, sin(a)) * 8.0
		q.y = Sim.height_at(q.x, q.z)
		if Obstacles.blocks(q + Vector3(0, 0.3, 0), 3.2) < 0:
			car_at = q
			break
	if car_at == Vector3.INF:
		bad.append("no room for a car")
	else:
		var car: Tank = world._spawn_tank(car_at, 0.0, 0, "car_saloon")
		for i in 90:
			await world.get_tree().physics_frame
		var cx: Transform3D = car.global_transform
		# beside its driver's door, 1 m off, facing away from it
		var side: Vector3 = cx.basis.x
		side.y = 0.0
		side = side.normalized()
		var stand: Vector3 = cx.origin + side * (car.bounds.end.x + 0.9) + (-cx.basis.z) * 0.3
		stand.y = Sim.height_at(stand.x, stand.z) + 0.02
		w.global_position = stand
		w.vel = Vector3.ZERO
		w.yaw = atan2(-side.x, -side.z)
		for i in 10:
			await world.get_tree().physics_frame
		var cv3: WalkerCover = w.cover
		Sim._taps[&"cover"] = Time.get_ticks_msec()
		for i in 20:
			await world.get_tree().physics_frame
		var gap_c: float = car.hull_distance(w.global_position + Vector3(0, 0.6, 0))
		print("[cover] car: in cover %s, low %s, crouched %s, %.2f m off its side, facing out along %.2f" % [
			cv3.active, cv3.low, w.crouching, gap_c, cv3.n.dot(side)])
		if not (cv3.active and cv3.low and w.crouching) or cv3.n.dot(side) < 0.9:
			bad.append("no cover against the car")
		# along it to the end
		Input.action_press(&"roll_left")
		var tt := 0
		while tt < 60 * 6 and cv3.edge == 0:
			await world.get_tree().physics_frame
			tt += 1
		Input.action_release(&"roll_left")
		print("[cover] car: along its side to an end %d (%.1f s), still in %s" % [cv3.edge, float(tt) / 60.0, cv3.active])
		if cv3.edge == 0 or not cv3.active:
			bad.append("did not stop at the end of the car")
		# blind over the bonnet
		var over2: Vector3 = -cv3.n
		w.yaw = atan2(-over2.x, -over2.z)
		var bc: int = cv3.blind_shots
		Input.action_press(&"foot_fire")
		for i in 50:
			await world.get_tree().physics_frame
		Input.action_release(&"foot_fire")
		for i in 20:
			await world.get_tree().physics_frame
		print("[cover] car: %d blind over it" % (cv3.blind_shots - bc))
		if cv3.blind_shots - bc < 1:
			bad.append("no blind fire over the car")
		# and it drives off
		var away_xf: Transform3D = car.global_transform
		away_xf.origin += -away_xf.basis.z * 14.0
		car.global_transform = away_xf
		car.linear_velocity = Vector3.ZERO
		for i in 60:
			await world.get_tree().physics_frame
		print("[cover] car driven off %.1f m: still in cover %s" % [car.global_position.distance_to(cx.origin), cv3.active])
		if cv3.active:
			bad.append("still in cover with the car gone")
		cv3.leave()
		car.queue_free()
	# ---- theirs, pinned behind low cover, shooting back blind
	if low_id >= 0:
		_before(w, low_id, 0.0)
		var out: Vector3 = Vector3(-sin(w.yaw), 0, -cos(w.yaw))
		var them_at: Vector3 = w.global_position
		# him on this side of it, you on the far side
		w.global_position -= out * 18.0
		w.global_position.y = Sim.height_at(w.global_position.x, w.global_position.z) + 0.02
		var sd: Soldier = world.cqb.spawn_man(1, them_at, "ak", "Blind")
		sd.global_position = them_at
		for i in 5:
			await world.get_tree().physics_frame
		var t0 := 0
		while t0 < 60 * 8:
			sd.state = Soldier.COVER
			sd._goal = sd.global_position
			sd._cover_from = w.global_position
			sd._seen_at = w.global_position
			sd._seen_t = 0.0
			sd._pinned = 1.0
			sd.target = null
			await world.get_tree().physics_frame
			t0 += 1
			if t0 % 60 == 0:
				print("[cover] them t%d: state %d arrived %s pose %s way %s rounds %d reload %.1f cd %.2f burst %d pause %.2f" % [
					t0, sd.state, sd._arrived(Soldier.COVER_AT), str(sd.body.in_blind), str(sd._blind_side),
					sd._rounds, sd._reload, sd._cd, sd._burst, sd._pause])
		print("[cover] theirs, pinned: %d rounds blind (pose %s)" % [sd.blind_shots, str(sd.body.in_blind)])
		if sd.blind_shots < 2:
			bad.append("they did not fire blind from cover")
	print("[cover] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()


# ------------------------------------------------------------------ grenades
## --preset=free:c130 --nadetest: a grenade and a stun grenade thrown down the
## hold of an aircraft in flight stay in it, on its floor; then grenades by a
## car and by a tank, on the ground, and what each does.
var _nade_test := false

func tick_nade() -> void:
	if _nade_test and world.running and is_instance_valid(world.player):
		_nade_test = false
		_run_nade_test()

func _run_nade_test() -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var bad: Array = []
	var p: Aircraft = world.player
	var at := Vector3(0.0, Sim.height_at(0.0, -6000.0) + 1500.0, -6000.0)
	p.global_transform = Transform3D(Basis.IDENTITY, at)
	p.linear_velocity = Vector3(0, 0, -105.0)
	p.gear_down = false
	p.throttle = 0.7
	p.power = 0.7
	p.active = true
	p.set_autopilot("hold")
	for i in 120:
		await world.get_tree().physics_frame
	var hold: Node3D = p.hold_node()
	world.crew.spawn_walker(hold.global_position)
	var w: Walker = world.walker
	w.global_transform = hold.global_transform
	w.enter_frame(hold, p)
	w.activate()
	w.position = Vector3(0.0, 0.0, 0.0)
	w.yaw = PI          # down the hold, towards the shut ramp
	w.pitch = -0.2
	w.grenades = 3
	w.lobs = 2
	w.side = 0
	for i in 90:
		await world.get_tree().physics_frame
	if _copilot_test:
		await _shoot_copilot(p, hold, w)
		return
	for kind in ["grenade", "flashbang"]:
		var lowest := INF
		var held_in := true
		var frag: Grenade = null
		Sim._taps[StringName(kind)] = Time.get_ticks_msec()
		for i in 200:
			await world.get_tree().physics_frame
			if frag == null:
				for c in hold.get_children():
					if c is Grenade:
						frag = c
			if frag != null and is_instance_valid(frag):
				if frag.get_parent() != hold:
					held_in = false
				lowest = minf(lowest, frag.position.y)
			elif frag != null:
				break
		print("[nade] %s in the hold: thrown into it %s, stayed in it %s, lowest %.2f m over its floor" % [
			kind, frag != null, held_in, lowest])
		if frag == null or not held_in or lowest < -0.05:
			bad.append("%s fell through the hold" % kind)
	w.exit_frame(world)
	# ---- on the ground, by vehicles
	var g0 := Vector3(-3200.0, 0.0, -3200.0)
	g0.y = Sim.height_at(g0.x, g0.z)
	for kind2 in ["car_saloon", "m1a2"]:
		if not VehicleSpec.KINDS.has(kind2):
			continue
		var v: Tank = world._spawn_tank(g0, 0.0, 0, kind2)
		for i in 60:
			await world.get_tree().physics_frame
		var hp0: float = v.health
		for d in [3.0, 1.2]:
			var f := Grenade.new()
			f.team = 0
			f.fuse = 0.05
			world.add_child(f)
			f.global_position = v.global_transform * Vector3(v.bounds.end.x + d, 0.0, 0.0)
			f.global_position.y = Sim.height_at(f.global_position.x, f.global_position.z) + 0.05
			for i in 10:
				await world.get_tree().physics_frame
		var tyres_down := 0
		if v.tyres != null:
			for i in v.tyres.count():
				if v.tyres.state[i] != Tyres.OK:
					tyres_down += 1
		print("[nade] %s: %.0f -> %.0f hp (%s), tyres down %d" % [kind2, hp0, v.health,
			"wrecked" if not v.alive else "running", tyres_down])
		if v.health >= hp0:
			bad.append("no harm to %s" % kind2)
		if kind2 == "car_saloon" and v.alive and v.health > hp0 * 0.5:
			bad.append("a car beside two grenades barely scratched")
		v.queue_free()
		g0.x += 30.0
	print("[nade] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()


# ------------------------------------------------------------------ busted
## --busttest (--preset=police): stopped with them behind you. They pull up
## rather than ram you, get out, and one at your door drags you out -- and
## a car that drives off from under his hand leaves them going back to theirs.
## And a round through your seat is a wound, not the end of you.
var _bust_test := false

func _bust_drive(pe: PoliceEscape) -> void:
	var bad: Array = []
	var me: Tank = pe.me
	while pe.t < 0.2:
		await world.get_tree().physics_frame
	# a round through your seat
	me.occupied = true
	var hp_s: float = me.seat_hp
	me.hit_crew(0, me.global_position + Vector3(0, 1, 0), null)
	print("[bust] shot in your seat: %.0f -> %.0f, driver dead %s" % [hp_s, me.seat_hp, me.crew_dead])
	if me.crew_dead or me.seat_hp >= hp_s:
		bad.append("one round in the seat ended the car")
	me.seat_hp = 100.0
	for pass_n in [0, 1]:
		# stopped on the road, them 30 m back and coming
		me.scripted = true
		pe.autopilot = false
		var dir: Vector3 = -me.global_transform.basis.z
		var police: Array = []
		var k := 0
		for r in pe.racers:
			if r.has("police") and is_instance_valid(r["tank"]):
				var pt: Tank = r["tank"]
				police.append(pt)
				pe._put(pt, me.global_position - dir * (30.0 + 12.0 * k) + me.global_transform.basis.x * (2.5 * k),
					atan2(-dir.x, -dir.z))
				pt.freeze = false
				pt.linear_velocity = dir * 12.0
				pt.remove_meta("officers_out")
				k += 1
		var hp0: float = me.health
		var out_at := -1.0
		var door_at := -1.0
		var drove_off := false
		var gone_back := false
		var max_v := 0.0
		for i in 60 * 25:
			if drove_off:
				me.in_throttle = 0.7
				me.in_brake = false
			else:
				me.in_throttle = 0.0
				me.in_brake = true
			await world.get_tree().physics_frame
			max_v = maxf(max_v, me.linear_velocity.length())
			if out_at < 0.0 and not pe.officers.is_empty():
				out_at = float(i) / 60.0
			if door_at < 0.0 and pe._bust > 0.0:
				door_at = float(i) / 60.0
				if pass_n == 1:
					drove_off = true
			if pe.busted:
				break
			if pass_n == 1 and drove_off and i > 60 * 2 + int(door_at * 60.0):
				var back := 0
				for o in pe.officers:
					if is_instance_valid(o) and (o as PoliceOfficer).state == PoliceOfficer.BACK:
						back += 1
				if back > 0 or pe.officers.is_empty():
					gone_back = true
					break
		print("[bust] pass %d: out of their cars at %.1f s, at your door %.1f s, busted %s, you knocked %.0f -> %.0f hp, pushed to %.1f m/s, drove off %s, they went back %s" % [
			pass_n, out_at, door_at, pe.busted, hp0, me.health, max_v, drove_off, gone_back])
		if out_at < 0.0:
			bad.append("nobody got out")
		if door_at < 0.0:
			bad.append("nobody got to the door")
		if pass_n == 0:
			if not pe.busted:
				bad.append("not dragged out")
			if me.health < hp0 - 3.0:
				bad.append("they rammed a stopped car")
			# again, from the start
			pe.busted = false
			pe.finished = false
			pe._bust = 0.0
			for o in pe.officers:
				if is_instance_valid(o):
					(o as Node).queue_free()
			pe.officers.clear()
			for pt in police:
				pt.remove_meta("officers_out")
				pt.driven = true
				pt.passengers = 1
			me.linear_velocity = Vector3.ZERO
			for i in 30:
				await world.get_tree().physics_frame
		else:
			if pe.busted:
				bad.append("busted though you drove off")
			if not gone_back:
				bad.append("they did not go back to their car")
	print("[bust] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()


## --preset=free:c130 --copilottest: up out of the seat and back in the hold,
## the copilot can be shot -- he is on your side, and right there.
var _copilot_test := false

func _shoot_copilot(p: Aircraft, hold: Node3D, w: Walker) -> void:
	var bad: Array = []
	print("[copilot] crew %d, shown %s/%s" % [p.crew.size(), p._crew_shown, p._second_shown])
	if p.crew.size() < 2:
		print("[copilot] RESULT: FAILED -- no copilot")
		world.get_tree().quit()
		return
	var cp: Node3D = p.crew[1]["node"]
	var head: Vector3 = cp.global_transform * FlightDeck.HEAD_AT
	# behind him, in the hold's frame
	var lh: Vector3 = hold.global_transform.affine_inverse() * head
	w.position = Vector3(lh.x - 0.3, 1.45, lh.z + 2.8)
	w.yaw = 0.0
	for i in 20:
		await world.get_tree().physics_frame
	var e0: Vector3 = w.body.eye_pos()
	var hd: Vector3 = cp.global_transform * FlightDeck.HEAD_AT
	print("[copilot] walker at %s (asked %s), %.2f m from his head; crew_cross on the line %s; in hit list %s; ammo %d; obstacle %.2f" % [
		str(w.position), str(Vector3(lh.x, maxf(lh.y - 2.2, 0.0), lh.z + 1.6)), e0.distance_to(hd),
		str(p.crew_cross(e0, hd + (hd - e0).normalized())), Sim.hit_nodes.has(p), w.ammo, Obstacles.segment(e0, hd)])
	var mz: Vector3 = w.body.muzzle_pos()
	var hinv: Transform3D = hold.global_transform.affine_inverse()
	print("[copilot] muzzle in hold %s, air %s, walk %s; head in hold %s air %s; walk zones %s" % [
		str(hinv * mz), Effects._hold_air(p, mz), Effects._in_walk(hold, hinv * mz),
		str(hinv * hd), Effects._hold_air(p, hd), str(hold.get_meta("walk", []))])
	var shots := 0
	for i in 30:
		# laid on his head, and let settle, before each round
		for j in 12:
			head = cp.global_transform * FlightDeck.HEAD_AT
			var eye: Vector3 = w.body.muzzle_pos()
			var hb: Basis = hold.global_transform.basis.orthonormalized()
			var ld: Vector3 = hb.inverse() * (head - eye).normalized()
			w.yaw = atan2(-ld.x, -ld.z)
			w.pitch = asin(clampf(ld.y, -1.0, 1.0))
			await world.get_tree().physics_frame
		if i < 2:
			var hbi: Basis = hold.global_transform.basis.orthonormalized().inverse()
			print("[copilot] aim yaw %.2f pitch %.2f; want %s; view %s; muzzle %s head %s; third %s" % [w.yaw, w.pitch,
				str(hbi * (head - w.body.muzzle_pos()).normalized()), str(hbi * -w._aim_xf.basis.z),
				str(hold.global_transform.affine_inverse() * w.body.muzzle_pos()), str(hold.global_transform.affine_inverse() * head), w.third])
		Input.action_press(&"foot_fire")
		await world.get_tree().physics_frame
		Input.action_release(&"foot_fire")
		for j in 6:
			await world.get_tree().physics_frame
		shots += 1
		if not bool(p.crew[1]["alive"]):
			break
	print("[copilot] ammo now %d, block %.2f, shot_cd %.2f" % [w.ammo, w._block, w._shot_cd])
	print("[copilot] after %d shots: copilot alive %s, aircraft %.0f hp, crew dead %s" % [
		shots, p.crew[1]["alive"], p.health, p.crew_dead])
	if bool(p.crew[1]["alive"]):
		bad.append("the copilot could not be shot")
	print("[copilot] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()


# ------------------------------------------------------------- arms in a car
## --carpose[=DIR] (--preset=police): one rig of arms a seat, posed to the
## wheel at rest and to the weapon when it is up. How far each hand is from
## where it is meant to be, and -- with a directory, in a window -- pictures:
## at the wheel, on the sights out of the window, from the other seat, and a
## policeman leaning out of his, from outside.
var _car_pose_test := false
var _car_pose := ""

func _pose_shot(name: String) -> void:
	if _car_pose == "":
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png(_car_pose.path_join(name + ".png"))
	print("[carpose] picture %s" % name)

## How far each of seat `i`'s hands is from its target, and the weapon shown.
func _pose_gaps(tk: Tank, i: int, label: String, bad: Array, want_gun: bool) -> void:
	var r: CarArms = tk.car_guns._rigs.get(i, null)
	if r == null or not is_instance_valid(r):
		print("[carpose] %s: no arms" % label)
		bad.append("%s: no arms" % label)
		return
	var hands: Array = []
	for k in 2:
		hands.append((r._bones[k][2] as Node3D).position)
	var gun_up: bool = r.weapon != null and r.weapon.visible
	var to_grip := -1.0
	if gun_up:
		var g: Vector3 = r.grip_at(r.weapon.transform, true, 1.0)
		to_grip = minf((hands[0] as Vector3).distance_to(g), (hands[1] as Vector3).distance_to(g))
	var wheel := -1.0
	if i == 0 and tk.cockpit != null:
		var t: Array = tk.cockpit.hand_targets()
		wheel = minf((hands[0] as Vector3).distance_to(t[0]), (hands[1] as Vector3).distance_to(t[1]))
	print("[carpose] %s: arms shown %s, weapon %s, a hand %.3f m from its grip, %.3f m from the wheel" % [
		label, r.visible, gun_up, to_grip, wheel])
	if not r.visible:
		bad.append("%s: arms not drawn" % label)
	if want_gun and (not gun_up or to_grip > 0.06):
		bad.append("%s: weapon not in hand" % label)
	if not want_gun and gun_up:
		bad.append("%s: weapon out at rest" % label)

func _car_pose_drive(rc: Race) -> void:
	var bad: Array = []
	var tk: Tank = rc.me
	while rc.t < 0.2:
		await world.get_tree().physics_frame
	tk.freeze = false
	tk.scripted = true
	tk.in_throttle = 0.25
	for i in 120:
		await world.get_tree().physics_frame
	tk.in_throttle = 0.0
	tk.in_brake = true
	for i in 60:
		await world.get_tree().physics_frame
	# your hands from here on: nothing pressed is nothing driven; and from
	# your own seat
	tk.scripted = false
	tk.gunner = true
	var fig0: Node3D = tk.crew[0]["node"]
	var fx0: Transform3D = fig0.transform
	if tk.cockpit != null:
		var t0: Array = tk.cockpit.hand_targets()
		print("[carpose] figure scale %.2f at %s; shoulders %s %s; wheel hands %s %s; reach %.2f" % [
			fx0.basis.get_scale().x, str(fx0.origin), str(fx0 * Vector3(-0.2, 0.47, 0.06)), str(fx0 * Vector3(0.2, 0.47, 0.06)),
			str(t0[0]), str(t0[1]), (CarArms.UPPER + CarArms.FORE) * fx0.basis.get_scale().x])
	# at the wheel, looking ahead and a little down at it (the view is
	# turned by -aim_yaw from the car's heading)
	tk.aim_yaw = -tk.global_rotation.y
	tk.aim_pitch = -0.25
	for i in 30:
		await world.get_tree().physics_frame
	_pose_gaps(tk, 0, "at the wheel", bad, false)
	var r0: CarArms = tk.car_guns._rigs.get(0, null)
	if r0 != null and tk.cockpit != null:
		var t: Array = tk.cockpit.hand_targets()
		var on_wheel: float = maxf((r0._bones[0][2] as Node3D).position.distance_to(t[0]),
			(r0._bones[1][2] as Node3D).position.distance_to(t[1]))
		if on_wheel > 0.08:
			bad.append("hands off the wheel at rest (%.2f m)" % on_wheel)
	await _pose_shot("1_wheel")
	# on the sights out of the window: hold ADS, look left out of it
	Input.action_press(&"ads")
	# out of his own window: left of the car is +look for a driver on the left
	tk.aim_yaw = -tk.global_rotation.y - deg_to_rad(75.0) * -float(tk.car_guns._side(0))
	tk.aim_pitch = -0.05
	for i in 60:
		await world.get_tree().physics_frame
	_pose_gaps(tk, 0, "driver on the sights", bad, true)
	await _pose_shot("2_driver_sights")
	Input.action_release(&"ads")
	var pf0: int = Engine.get_physics_frames()
	var ms0: int = Time.get_ticks_msec()
	for i in 260:
		await world.get_tree().physics_frame
	print("[carpose] after letting go: up %.2f ads %.2f drv_up %.2f held %s; %d physics frames, %d ms, time scale %.2f, cg physics %s" % [tk.car_guns._up[0], tk.car_guns.ads_k, tk.car_guns._drv_up, Sim.held(&"ads"),
		Engine.get_physics_frames() - pf0, Time.get_ticks_msec() - ms0, Engine.time_scale, tk.car_guns.is_physics_processing()])
	_pose_gaps(tk, 0, "driver back on the wheel", bad, false)
	# the other seat
	tk.car_guns.swap_seat()
	tk.aim_yaw = -tk.global_rotation.y - deg_to_rad(75.0) * -float(tk.car_guns._side(1))
	Input.action_press(&"ads")
	for i in 60:
		await world.get_tree().physics_frame
	_pose_gaps(tk, 1, "passenger on the sights", bad, true)
	await _pose_shot("3_passenger_sights")
	Input.action_release(&"ads")
	tk.car_guns.swap_seat()
	for i in 30:
		await world.get_tree().physics_frame
	# a policeman leaning out at you, from outside
	var pol: Tank = null
	for r in rc.racers:
		if r.has("police") and is_instance_valid(r["tank"]):
			pol = r["tank"]
	if pol == null:
		bad.append("no police car")
	else:
		tk.freeze = true
		pol.scripted = true
		pol.in_throttle = 0.0
		pol.in_brake = true
		var side: Vector3 = pol.global_transform.basis.x * pol.car_guns._side(1)
		# you off to his side, where he can shoot from his window
		tk.global_position = pol.global_position + side * 14.0 + Vector3(0, 0.5, 0)
		pol.car_guns._rider_look = 0.0
		var leaned := 0.0
		for i in 120:
			await world.get_tree().physics_frame
			leaned = maxf(leaned, pol.car_guns._rider_lean)
		print("[carpose] policeman leaned %.2f, %d rounds" % [leaned, pol.car_guns.rider_shots])
		_pose_gaps(pol, 1, "policeman leaning out", bad, true)
		_pose_gaps(pol, 0, "police driver", bad, false)
		if _car_pose != "":
			var cam := Camera3D.new()
			world.add_child(cam)
			var eye: Vector3 = pol.global_position + side * 4.5 + pol.global_transform.basis.z * 3.0 + Vector3(0, 1.6, 0)
			cam.look_at_from_position(eye, pol.global_transform * pol.car_guns._window_point(1), Vector3.UP)
			cam.current = true
			await _pose_shot("4_policeman")
	print("[carpose] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()


# ------------------------------------------------------------------ benches
## --benchtest (--preset=cqb): a bench in the street is something you walk
## into, not through; a car at speed knocks it over and goes on.
var _bench_test := false

func tick_bench() -> void:
	if _bench_test and is_instance_valid(world.walker) and Scenery.current != null:
		_bench_test = false
		_run_bench_test()

func _run_bench_test() -> void:
	for i in 120:
		await world.get_tree().physics_frame
	var bad: Array = []
	var w: Walker = world.walker
	var sc: Scenery = Scenery.current
	# the nearest bench-sized piece of street furniture
	var best := -1
	var bd := INF
	for code in sc._furn_obs:
		var id: int = sc._furn_obs[code]
		if Obstacles._dead[id] != 0:
			continue
		var cc: Vector3 = Obstacles.centre_of(id)
		var tall: float = Obstacles.top_of(id) - Obstacles._ent[id * Obstacles.STRIDE + 1]
		if tall > 1.3:
			continue
		var d: float = cc.distance_to(w.global_position)
		# a clear run up to it, on the side its face is on, for the car
		var nn: Vector3 = Basis(Vector3.UP, Obstacles.yaw_of(id)) * Vector3(0, 0, 1)
		var ok_run := true
		for sg in [1.0]:
			var a0: Vector3 = cc + nn * 15.0 * sg
			var a1: Vector3 = cc + nn * 1.0 * sg
			a0.y = Sim.height_at(a0.x, a0.z) + 0.7
			a1.y = Sim.height_at(a1.x, a1.z) + 0.7
			for side_off in [-1.0, 0.0, 1.0]:
				var off: Vector3 = Vector3(nn.z, 0, -nn.x) * side_off
				if Obstacles.segment(a0 + off, a1 + off) < 1.0:
					ok_run = false
		if not ok_run:
			continue
		if d < bd:
			bd = d
			best = id
	if best < 0:
		print("[bench] RESULT: FAILED -- no bench in town")
		world.get_tree().quit()
		return
	var c: Vector3 = Obstacles.centre_of(best)
	var yaw: float = Obstacles.yaw_of(best)
	var n: Vector3 = Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
	var start: Vector3 = c + n * 2.5
	start.y = Sim.height_at(start.x, start.z) + 0.02
	w.global_position = start
	w.vel = Vector3.ZERO
	w.yaw = atan2(n.x, n.z)          # facing it
	for i in 10:
		await world.get_tree().physics_frame
	Input.action_press(&"pitch_down")
	for i in 120:
		await world.get_tree().physics_frame
	Input.action_release(&"pitch_down")
	var past: float = (w.global_position - c).dot(-n)
	print("[bench] walked into it: %.2f m past its middle (half depth %.2f), blocked %s" % [
		past, Obstacles.half_of(best).y, past < 0.0])
	if past > -0.05:
		bad.append("walked through the bench")
	# a car through it
	var car_at: Vector3 = c + n * 14.0
	car_at.y = Sim.height_at(car_at.x, car_at.z) + 0.3
	var car: Tank = world._spawn_tank(car_at, atan2(n.x, n.z), 0, "car_saloon")
	car.scripted = true
	car.driven = true
	w.global_position = c + Basis(Vector3.UP, yaw) * Vector3(6, 0, 0)
	for i in 60 * 6:
		car.in_throttle = 0.7
		car.in_steer = 0.0
		await world.get_tree().physics_frame
		if (car.global_position - c).dot(-n) > 4.0:
			break
	var front: Vector3 = car.global_position - car.global_transform.basis.z * 2.4 + Vector3(0, 0.6, 0)
	var hid: int = Obstacles.hit(front, 1.2)
	print("[bench] car speed %.1f, freeze %s, in front: obstacle %d (bench %d) top %.2f, hull r %.2f, start %.1f m" % [car.linear_velocity.length(), car.freeze, hid, best,
		Obstacles.top_of(hid) - Sim.height_at(front.x, front.z) if hid >= 0 else -1.0, car.hull_radius(), (car_at - c).dot(-n)])
	print("[bench] car: %.1f m past it, bench %s" % [(car.global_position - c).dot(-n),
		"knocked over" if Obstacles._dead[best] != 0 else "standing"])
	if Obstacles._dead[best] == 0:
		bad.append("the car did not knock it over")
	print("[bench] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()


# ------------------------------------------------------------------ wheels
## --wheeltest (--preset=cqb): cars blown up, some on slopes, one shoved after
## it burns: every wheel thrown off ends on something, not in the air.
var _wheel_test := false
## --covertest=DIR: pictures of the blind poses into DIR, in a window.
var _cover_shot := ""

func _cover_pic(nm: String) -> void:
	if _cover_shot == "" or DisplayServer.get_name() == "headless":
		return
	var w: Walker = world.walker
	for v in [false, true]:
		w.third = v
		for i in 3:
			await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png(_cover_shot.path_join(nm + ("_3p" if v else "") + ".png"))
	w.third = false

func tick_wheels() -> void:
	if _wheel_test and is_instance_valid(world.walker):
		_wheel_test = false
		_run_wheel_test()

func _run_wheel_test() -> void:
	for i in 120:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	var cars: Array = []
	for k in 8:
		var a: float = float(k) * TAU / 8.0
		var at: Vector3 = w.global_position + Vector3(cos(a), 0, sin(a)) * (14.0 + float(k) * 2.0)
		at.y = Sim.height_at(at.x, at.z) + 0.6
		var car: Tank = world._spawn_tank(at, a, 1, "car_saloon")
		car.linear_velocity = Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		cars.append(car)
	for i in 30:
		await world.get_tree().physics_frame
	for c in cars:
		(c as Tank).take_hit(9999.0, null)
	for i in 60 * 6:
		await world.get_tree().physics_frame
	# one shoved along after it has burnt: what lay on it comes down
	if is_instance_valid(cars[0]):
		(cars[0] as Tank).global_position += Vector3(3.0, 0, 0)
	for i in 60 * 3:
		await world.get_tree().physics_frame
	var n := 0
	var bad := 0
	for d in world.get_tree().get_nodes_in_group("wreckage"):
		if not (d is Effects.Debris) or not String((d as Node).name).ends_with("wheel"):
			continue
		n += 1
		var p: Vector3 = (d as Node3D).global_position
		var fl: float = maxf(Sim.height_at(p.x, p.z), Obstacles.floor_under(p.x, p.z, p.y + 0.3))
		var gap: float = p.y - fl - (d as Effects.Debris).rest_offset
		if gap > 0.15 or not (d as Effects.Debris).at_rest():
			bad += 1
			print("[wheels]   %s %.2f m above what is under it, at rest %s" % [d.name, gap, (d as Effects.Debris).at_rest()])
	print("[wheels] %d wheels off, %d in the air" % [n, bad])
	print("[wheels] RESULT: %s" % ("ok" if n > 0 and bad == 0 else "FAILED"))
	world.get_tree().quit()

#region --fparms
## His own arms in first person, from beside them as well as from his eye:
## sleeve, wrist, glove and fingers, on a rifle and on a pistol. The revolver
## loaded, all of it and part of it: out come the fired ones and no others. And
## what is in him, once he has been hit, not before his own eyes.
## --preset=cqb:foot --fparms=DIR (pictures too, windowed).
var _fpa := ""

## Drawn and saved, here and now: a window out of sight draws nothing by itself.
func _fp_shot(dir: String, nm: String) -> void:
	await world.get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw(false)
	world.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])

## The cases of the sort `m` that there have been since `seen` was begun.
func _cases_new(m: Mesh, seen: Dictionary) -> int:
	for c in world.get_tree().get_nodes_in_group(&"cases"):
		var mi := c.get_node_or_null(^"Case") as MeshInstance3D
		if mi != null and mi.mesh == m:
			seen[c.get_instance_id()] = true
	return seen.size()

## A reload of what is in his hands gone through: the cases of the sort `m` that
## came out of it. `on_way` is told how far it is, each frame.
func _load_through(m: Mesh, on_way := Callable()) -> int:
	var w: Walker = world.walker
	var seen := {}
	var had: int = _cases_new(m, seen)
	w.arms._begin_reload(w.gun_spec())
	while w.reloading > 0.0:
		await world.get_tree().process_frame
		_cases_new(m, seen)
		if on_way.is_valid():
			on_way.call(w.body.in_reload)
	for i in 10:
		await world.get_tree().process_frame
	return _cases_new(m, seen) - had

## What of the insides of his head and his trunk is to be seen.
func _own_insides(b: Pilot) -> Vector2i:
	var n := Vector2i.ZERO
	for j: Node3D in [b.head, b.torso, b.hips]:
		for c in j.get_children():
			if c.has_meta(&"inside_key"):
				n += Vector2i(1, 1 if (c as Node3D).visible else 0)
	return n

func tick_fp_arms() -> void:
	if _fpa == "" or not is_instance_valid(world.walker) or not world.walker.is_inside_tree():
		return
	var dir: String = _fpa
	_fpa = ""
	_fp_arms_run(dir)

func _fp_arms_run(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
			(sd as Node3D).global_position += Vector3(0, -500, 0)
	var w: Walker = world.walker
	for id in ["carbine", "pistol"]:
		var gi: int = Firearm.index_of(id)
		w.slots[0] = gi
		w._rounds[gi] = 10
		w._take_up(gi)
		for i in 150:
			await world.get_tree().physics_frame
		await _fp_shot(dir, "%s_eye" % id)
		var b: Pilot = w.body
		for side in ["r", "l"]:
			var fo: Node3D = b.fore_r if side == "r" else b.fore_l
			var wr: Vector3 = fo.to_global(Vector3(0, -0.275, 0))
			var bas: Basis = w.cam.global_transform.basis
			var eye: Vector3 = wr + bas.x * (0.75 if side == "r" else -0.75) + bas.y * 0.15 + bas.z * 0.10
			var cam := Camera3D.new()
			cam.near = 0.01
			cam.fov = 50.0
			world.add_child(cam)
			cam.global_transform = Transform3D(Basis.looking_at(wr - eye, Vector3.UP), eye)
			cam.make_current()
			for i in 6:
				await world.get_tree().process_frame
			await _fp_shot(dir, "%s_side_%s" % [id, side])
			cam.queue_free()
			w.cam.make_current()
			var hd: Dictionary = b._hand_r if side == "r" else b._hand_l
			var off: float = ((hd["palm"] as Node3D).position - Vector3(0, -0.05, 0)).length()
			print("[fparms] %s %s: the palm %.3f m off the end of the wrist" % [id, side, off])
			print("[fparms] %s %s: skinned %s, hands sculpted %s, live %s" % [id, side, str(b._skinned),
				str(b._hands_sculpted), str((b._hand_r if side == "r" else b._hand_l).get("live"))])
	# the revolver: three shots turn the cylinder half round; the reload
	# opens it, throws those three out, puts three in and shuts it. Then all six.
	var ri: int = Firearm.index_of("revolver")
	w.slots[0] = ri
	w._rounds[ri] = 6
	w._spare[ri] = 24
	w._take_up(ri)
	for i in 120:
		await world.get_tree().physics_frame
	var rb: Pilot = w.body
	var cyl := rb.gun_node.get_node_or_null("Crane/Cylinder") as Node3D
	var crane := rb.gun_node.get_node_or_null("Crane") as Node3D
	var rbad := ""
	if cyl == null:
		rbad = "no cylinder"
	else:
		for k in 3:
			w.ammo -= 1
			rb.kick(0.3)
			for i in 40:
				await world.get_tree().physics_frame
		print("[fparms] revolver: three shots, the cylinder turned %.0f deg" % rad_to_deg(cyl.rotation.z))
		if absf(cyl.rotation.z - PI) > 0.05:
			rbad = "the cylinder did not turn a chamber a shot"
		var brass: Mesh = GunModel.spent_brass("revolver")
		var live: MultiMesh = (cyl.get_node("Rounds") as MultiMeshInstance3D).multimesh
		var cases: MultiMesh = (cyl.get_node("Cases") as MultiMeshInstance3D).multimesh
		for fired: int in [3, 6]:
			if fired == 6:
				for k in 6:
					w.ammo -= 1
					rb.kick(0.3)
				for i in 8:
					await world.get_tree().process_frame
				await _fp_shot(dir, "revolver_empty")
			if live.visible_instance_count != 6 - fired or cases.visible_instance_count != fired:
				rbad = "%d fired, and there are %d rounds and %d cases in it" % [fired, live.visible_instance_count,
					cases.visible_instance_count]
			var saw := {"open": 0.0, "least": 9}
			var out: int = await _load_through(brass, func(_p: float) -> void:
				saw["open"] = maxf(saw["open"], crane.rotation.z)
				saw["least"] = mini(saw["least"], live.visible_instance_count))
			print("[fparms] revolver, %d fired: crane out to %.0f deg, %d cases thrown, never under %d rounds in it, %d after, shut %s" % [
				fired, rad_to_deg(float(saw["open"])), out, int(saw["least"]), live.visible_instance_count,
				str(absf(crane.rotation.z) < 0.01)])
			if float(saw["open"]) < 1.2 or absf(crane.rotation.z) > 0.01:
				rbad = "the reload did not open it and shut it"
			elif out != fired:
				rbad = "%d cases out of it, and %d had been fired" % [out, fired]
			elif int(saw["least"]) != 6 - fired or live.visible_instance_count != 6:
				rbad = "what had not been fired did not stay in it"
	print("[fparms] revolver: %s" % ("ok" if rbad == "" else rbad))
	# hit, and looking out of himself: not at his own ribs
	var ibad := ""
	rb.open_up()
	for third: bool in [false, true, false]:
		w.third = third
		for i in 40:
			await world.get_tree().process_frame
		var n: Vector2i = _own_insides(rb)
		if n.x == 0 or n.y != (n.x if third else 0):
			ibad = "%d of his %d insides are drawn, seen from %s" % [n.y, n.x, "behind him" if third else "his own eyes"]
	print("[fparms] what is in him: %s" % ("ok" if ibad == "" else ibad))
	print("[fparms] RESULT: %s" % ("ok" if rbad == "" and ibad == "" else "FAILED"))
	world.get_tree().quit()
#endregion

#region --mgltest
## The grenade launcher: the drum turns a tube a shot and the fired tubes are
## left with cases in them; the reload swings it out, drops those, fills the
## tubes one by one and shuts it; and the trigger breaks off the loading.
## --preset=cqb:foot --mgltest=DIR (pictures too, windowed).
var _mgl := ""

func tick_mgl() -> void:
	if _mgl == "" or not is_instance_valid(world.walker) or not world.walker.is_inside_tree():
		return
	var dir: String = _mgl
	_mgl = ""
	_mgl_run(dir)

func _mgl_shot(dir: String, nm: String) -> void:
	await _fp_shot(dir, nm)

func _mgl_run(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
			(sd as Node3D).global_position += Vector3(0, -500, 0)
	var w: Walker = world.walker
	var bad: Array = []
	var gi: int = Firearm.index_of("gl")
	w.slots[0] = gi
	w._rounds[gi] = 6
	w._spare[gi] = 12
	w._take_up(gi)
	for i in 150:
		await world.get_tree().physics_frame
	var b: Pilot = w.body
	var crane := b.gun_node.get_node("Crane") as Node3D
	var cyl := b.gun_node.get_node("Crane/Cylinder") as Node3D
	var live: MultiMesh = (cyl.get_node("Rounds") as MultiMeshInstance3D).multimesh
	var cases: MultiMesh = (cyl.get_node("Cases") as MultiMeshInstance3D).multimesh
	await _mgl_shot(dir, "hip")
	# the weapon by itself, from round about
	if DisplayServer.get_name() != "headless":
		var gn: Node3D = Firearm.build(b.gun)
		world.add_child(gn)
		gn.global_position = w.global_position + Vector3(0, 40, 0)
		var look: Vector3 = gn.global_position + Vector3(0, -0.02, -0.08)
		var cam := Camera3D.new()
		cam.near = 0.01
		cam.fov = 45.0
		world.add_child(cam)
		cam.make_current()
		for v in [["right", Vector3(0.75, 0.05, 0)], ["left", Vector3(-0.75, 0.05, 0)],
				["front", Vector3(-0.42, 0.14, -0.62)], ["rear", Vector3(-0.40, 0.22, 0.55)], ["open", Vector3(-0.40, 0.22, 0.55)]]:
			if v[0] == "open":
				(gn.get_node("Crane") as Node3D).rotation.z = GunModel.DrumAction.SWING
			cam.look_at_from_position(look + (v[1] as Vector3), look, Vector3.UP)
			for i in 10:
				await world.get_tree().process_frame
			await _mgl_shot(dir, "gun_%s" % v[0])
		cam.queue_free()
		gn.queue_free()
		w.cam.make_current()
	# four shots
	for k in 4:
		w.ammo -= 1
		b.kick(1.0)
		for i in 60:
			await world.get_tree().physics_frame
	print("[mgl] four shots: drum at %.0f deg, %d live, %d cases" % [rad_to_deg(cyl.rotation.z),
		live.visible_instance_count, cases.visible_instance_count])
	if absf(angle_difference(cyl.rotation.z, 4.0 * TAU / 6.0)) > 0.03:
		bad.append("the drum did not turn a tube a shot")
	if live.visible_instance_count != 2 or cases.visible_instance_count != 4:
		bad.append("what is in the tubes is not what was fired")
	# what is under the barrel is live: the next to go
	var top: Vector3 = cyl.transform.basis * b._chambers.at(GunModel.Chambers.at_place(0, b._cyl_turns))
	if top.y < GunModel.DrumAction.Model.CH_R - 0.001:
		bad.append("the next to go is not in line with the barrel")
	# (what has been handed to the card is not to be had back without one)
	if DisplayServer.get_name() != "headless":
		top = cyl.transform.basis * live.get_instance_transform(0).origin
		var top2: Vector3 = cyl.transform.basis * live.get_instance_transform(1).origin
		if maxf(top.y, top2.y) < GunModel.DrumAction.Model.CH_R - 0.001:
			bad.append("no live round in line with the barrel")
	for part in 2:
		# the first filled right up, the second broken off by the trigger
		var full: bool = part == 0
		if not full:
			w.ammo = 0
			for i in 6:
				b.kick(0.5)
			# the last lot of cases gone from the ground, to count these
			var gone: int = Engine.get_physics_frames()
			while Effects._cases_live > 0 and Engine.get_physics_frames() - gone < 1200:
				await world.get_tree().physics_frame
		var had: int = w.ammo + w.spare
		var thrown := 0
		var out := {}
		var cases0: int = _cases_new(cases.mesh, out)
		var opened := 0.0
		var seen := {}
		var wrong := 0
		w.arms._begin_reload(w.gun_spec())
		var t0: int = Engine.get_physics_frames()
		while w.reloading > 0.0 and Engine.get_physics_frames() - t0 < 2400:
			await world.get_tree().physics_frame
			await world.get_tree().process_frame
			opened = maxf(opened, crane.rotation.z)
			thrown = _cases_new(cases.mesh, out) - cases0
			if b.in_drum == "load" and live.visible_instance_count != b.in_rounds:
				wrong += 1
			var tag: String = "%s_%d_%s" % [b.in_drum, b.in_rounds, "b" if b.in_reload > 0.6 else "a"]
			if full and not seen.has(tag) and (b.in_reload > 0.6 or (b.in_reload > 0.3 and b.in_reload < 0.6)):
				seen[tag] = true
				await _mgl_shot(dir, "reload_%02d_%s" % [seen.size(), tag])
			if not full and w.ammo == 2:
				w.arms._drum_stop = true
		var took: float = float(Engine.get_physics_frames() - t0) / float(Engine.physics_ticks_per_second)
		for i in 10:
			await world.get_tree().physics_frame
		var loaded: int = w.ammo
		var held: int = w.ammo + w.spare
		print("[mgl] reload %d: %.1f s, out to %.0f deg, %d cases dropped, %d in it, %d drawn, %d mismatched, shut %s" % [
			part, took, rad_to_deg(opened), thrown, w.ammo, live.visible_instance_count, wrong, str(absf(crane.rotation.z) < 0.01)])
		if opened < 1.2 or absf(crane.rotation.z) > 0.01:
			bad.append("the drum did not swing out and back")
		# (broken off, he fires with the pull that broke it off: one gone)
		if loaded != (6 if full else 1) or held != had - (0 if full else 1) or live.visible_instance_count != w.ammo or wrong > 2:
			bad.append("the tubes were not filled as the rounds went in")
		if thrown != (4 if full else 6):
			bad.append("%d cases dropped, and %d had been fired" % [thrown, 4 if full else 6])
		await _mgl_shot(dir, "after_%d" % part)
	# Put away half loaded and taken up again: one round in it, one fired case, and
	# four tubes with nothing in them. (It threw five.)
	w._take_up(Firearm.index_of("carbine"))
	for i in 60:
		await world.get_tree().physics_frame
	w._rounds[gi] = 1
	w._spare[gi] = 12
	w._take_up(gi)
	for i in 90:
		await world.get_tree().physics_frame
	var again: int = await _load_through(GunModel.DrumAction.Model.spent_case())
	print("[mgl] put away, taken up and loaded: %d case dropped, %d in it" % [again, w.ammo])
	if again != 1 or w.ammo != 6:
		bad.append("taken up again it dropped %d cases, and one had been fired" % again)
	print("[mgl] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --farbody
## A man whose sculpted body was made again while he was near (a wound does
## it) is still all there once he is far off: every part it stands in for
## drawn again. And on a glass sight he is drawn as close as he looks.
## --preset=cqb:foot --farbody=DIR (windowed).
var _fbd := ""

func tick_far_body() -> void:
	if _fbd == "" or not is_instance_valid(world.walker) or not world.walker.is_inside_tree() \
			or world.cqb.soldiers.is_empty():
		return
	var dir: String = _fbd
	_fbd = ""
	_far_body_run(dir)

func _body_parts(b: Pilot) -> int:
	var n := 0
	for j in [b.hips, b.torso, b.leg_l, b.leg_r, b.shin_l, b.shin_r, b.foot_l, b.foot_r]:
		for c in (j as Node3D).get_children():
			if c is MeshInstance3D and c.has_meta("body") and (c as Node3D).visible:
				n += 1
	return n

func _far_body_run(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var w: Walker = world.walker
	var bad: Array = []
	world.cqb.set_process(false)
	var sd: Node3D = null
	for s in world.cqb.soldiers:
		if not is_instance_valid(s):
			continue
		(s as Node).set_process(false)
		(s as Node).set_physics_process(false)
		if sd == null:
			sd = s
		else:
			(s as Node3D).global_position += Vector3(0, -500, 0)
	var sn: int = Firearm.index_of("sniper")
	w.slots[0] = sn
	w._rounds[sn] = 5
	w._take_up(sn)
	# the longest open line there is
	var eye: Vector3 = w.global_position + Vector3(0, 1.6, 0)
	var yaw := 0.0
	var reach := 0.0
	for k in 72:
		var a: float = TAU * float(k) / 72.0
		var r: float = Firearm.sight_range(eye, Vector3(-sin(a), 0.0, -cos(a)), 400.0)
		if r > reach:
			reach = r
			yaw = a
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var b: Pilot = sd.get("body")
	var put := func(d: float) -> void:
		var at: Vector3 = w.global_position + fwd * d
		at.y = Sim.height_at(at.x, at.z)
		sd.global_position = at
	w.yaw = yaw
	var far: float = clampf(reach - 15.0, 45.0, 180.0)
	put.call(far)
	for i in 60:
		await world.get_tree().process_frame
	var whole: int = _body_parts(b)
	for again in 2:
		put.call(4.0)
		if again == 1:
			b.resculpt()
		var t0: int = Engine.get_process_frames()
		while Engine.get_process_frames() - t0 < 1500 and (not b._skinned or b._resculpt or b.sculpting() \
				or not b._hands_sculpted):
			await world.get_tree().process_frame
		print("[farbody] near: skinned %s, hands %s, resculpt pending %s" % [str(b._skinned), str(b._hands_sculpted), str(b._resculpt)])
		put.call(far)
		for i in 60:
			await world.get_tree().process_frame
		var now: int = _body_parts(b)
		print("[farbody] %.0f m off, after %s: %d of %d parts drawn, skinned %s" % [far,
			"one sculpt" if again == 0 else "another", now, whole, str(b._skinned)])
		if not b._skinned and now < whole:
			bad.append("parts of him not drawn far off (%d of %d)" % [now, whole])
	w.hold_ads = true
	for i in 240:
		w.pitch = asin(clampf((b.hips.global_position - w.cam.global_position).normalized().y, -1.0, 1.0))
		await world.get_tree().process_frame
	await _mgl_shot(dir, "scope")
	print("[farbody] on the scope: skinned %s, %d parts" % [str(b._skinned), _body_parts(b)])
	if not b._skinned:
		bad.append("on the scope he is drawn as if far off")
	w.hold_ads = false
	for i in 90:
		await world.get_tree().process_frame
	if b._skinned:
		bad.append("off the scope he is still drawn as if near")
	print("[farbody] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --scopesharp
## The scope brought up a dozen ways -- standing, turning, looking up and
## down, out of a run, with the weapon kicked -- and how much of the picture
## the glass shows each time: the picture is drawn for a glass it is 1.3
## times the size of, and any bigger it is fuzzy for as long as it stays so.
## --preset=cqb:foot --scopesharp (windowed).
var _ssh := false

func tick_scope_sharp() -> void:
	if not _ssh or not is_instance_valid(world.walker) or not world.walker.is_inside_tree():
		return
	_ssh = false
	_scope_sharp_run()

## How much fine detail there is in the middle of the screen.
func _fine(im: Image) -> float:
	var sum := 0.0
	var c := Vector2i(im.get_width() >> 1, im.get_height() >> 1)
	var last := 0.0
	for y in range(c.y - 150, c.y + 150, 3):
		for x in range(c.x - 150, c.x + 150):
			var l: float = im.get_pixel(x, y).get_luminance()
			if x > c.x - 150:
				sum += absf(l - last)
			last = l
	return snappedf(sum, 0.1)

func _scope_sharp_run() -> void:
	world.cqb.set_process(false)
	for s in world.cqb.soldiers:
		if is_instance_valid(s):
			(s as Node).set_process(false)
			(s as Node3D).global_position += Vector3(0, -500, 0)
	var w: Walker = world.walker
	var bad: Array = []
	for id in ["fifty"]:
		var gi: int = Firearm.index_of(id)
		w.slots[0] = gi
		w._rounds[gi] = 5
		w._take_up(gi)
		for i in 150:
			await world.get_tree().physics_frame
		var sv: ScopeView = null
		for n in world.find_children("*", "", true, false):
			if n is ScopeView:
				sv = n
		for way in ["still", "turning", "turning fast", "looking up", "looking down", "flicked", "kicked", "crouched", "just drawn"]:
			w.hold_ads = false
			w.pitch = {"looking up": 1.1, "looking down": -1.1}.get(way, 0.0)
			w.crouching = way == "crouched"
			for i in 60:
				await world.get_tree().process_frame
			if way == "just drawn":
				w._take_up(gi)
			w.hold_ads = true
			var ms0: int = Time.get_ticks_msec()
			var worst := 0.0
			var fuzzy := 0
			var up_ms := -1
			while Time.get_ticks_msec() - ms0 < 2200:
				await world.get_tree().process_frame
				var t: int = Time.get_ticks_msec() - ms0
				var dt: float = world.get_process_delta_time()
				if t < 900:
					match way:
						"turning":
							w.yaw += 2.0 * dt
						"turning fast":
							w.yaw += 7.0 * dt
						"flicked":
							w.yaw += 9.0 * sin(float(t) * 0.02) * dt
							w.pitch += 5.0 * cos(float(t) * 0.02) * dt
						"kicked":
							if t < 250:
								w.body.kick(0.6)
				if w._ads < 0.999 or not sv.showing():
					continue
				if up_ms < 0:
					up_ms = t
				var r: float = sv._half / maxf(sv._lens_r, 1.0)
				worst = maxf(worst, r)
				if r > 2.0:
					fuzzy = t - up_ms
			print("[sharp] %s %s: picture at worst %.1f times the glass once up, fuzzy for %d ms; ends %.2f" % [id, way,
				worst, fuzzy, sv._half / maxf(sv._lens_r, 1.0)])
			if fuzzy > 250 or up_ms < 0:
				bad.append("%s %s: %d ms" % [id, way, fuzzy])
	# Changed to from something else, the sights held through it or pulled at
	# once: the picture as it is on the screen then, against the same one after
	# lowering it and aiming again.
	var view: ScopeView = null
	for n in world.find_children("*", "", true, false):
		if n is ScopeView:
			view = n
	for other in ["carbine", "sniper", "pistol", "gl"]:
		for held in [true, false]:
			var oi: int = Firearm.index_of(other)
			var fi: int = Firearm.index_of("fifty")
			w.crouching = false
			w.pitch = 0.0
			w._rounds[oi] = 5
			w._rounds[fi] = 5
			w._take_up(oi)
			w.hold_ads = held
			for i in 120:
				await world.get_tree().process_frame
			w._take_up(fi)
			w.hold_ads = true
			var got: Array = []
			for again in 2:
				if again == 1:
					w.hold_ads = false
					for i in 60:
						await world.get_tree().process_frame
					w.hold_ads = true
				var m0: int = Time.get_ticks_msec()
				while Time.get_ticks_msec() - m0 < 2000:
					await world.get_tree().process_frame
				await RenderingServer.frame_post_draw
				got.append([_fine(world.get_viewport().get_texture().get_image()), view.showing(), view._vp.size.x,
					view._cam.fov, view._half / maxf(view._lens_r, 1.0), view._locked.size()])
			print("[sharp] %s to fifty, sights %s: first %s, again %s" % [other, "held" if held else "pulled", str(got[0]), str(got[1])])
			if not got[0][1] or float(got[0][0]) < float(got[1][0]) * 0.85:
				bad.append("%s to fifty is not as sharp as aiming again" % other)
	print("[sharp] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --ridestart
## The weapon camera taking the screen: not until the round is a man's length
## off the muzzle, and from its first frame with the planes it rides on and
## the air sized to them. And a round stopped at once does not take it at all.
## --preset=cqb:foot --ridestart=DIR (windowed).
var _rst := ""

func tick_ride_start() -> void:
	if _rst == "" or not is_instance_valid(world.walker) or not world.walker.is_inside_tree():
		return
	var dir: String = _rst
	_rst = ""
	_ride_start_run(dir)

func _ride_start_run(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	world.cqb.set_process(false)
	for s in world.cqb.soldiers:
		if is_instance_valid(s):
			(s as Node).set_process(false)
			(s as Node3D).global_position += Vector3(0, -500, 0)
	var w: Walker = world.walker
	var bad: Array = []
	world.weapon_cam_on = true
	for tag in ["carbine", "sniper", "sniper scoped", "fifty scoped", "gl"]:
		var id: String = String(tag).get_slice(" ", 0)
		for wall in [false, true]:
			var gi: int = Firearm.index_of(id)
			w.slots[0] = gi
			w._rounds[gi] = 5
			w._take_up(gi)
			w.pitch = -1.2 if wall else 0.75
			w.hold_ads = String(tag).ends_with("scoped")
			for i in 150:
				await world.get_tree().physics_frame
			var g: Dictionary = w.gun_spec()
			var from: Vector3 = w.body.muzzle_pos()
			var aim: Vector3 = -w.cam.global_transform.basis.z
			if id == "gl":
				Firearm.grenade40(world, w, w.side, g, from, aim)
			else:
				Firearm.fire(world, w, w.side, g, from, aim, 0.0)
			var drawn := 0
			var waited := 0
			var first := -1.0
			var skies: Array = []
			var t0: int = Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < 2500 and drawn < 8:
				await RenderingServer.frame_post_draw
				if not world.cam.current:
					waited += 1
					if waited > 60:
						break
					continue
				var shot: Image = world.get_viewport().get_texture().get_image()
				# the sky as it is drawn: the top of the picture, left of the words
				var strip: Image = shot.get_region(Rect2i(40, 10, 500, 60))
				strip.resize(1, 1, Image.INTERPOLATE_LANCZOS)
				skies.append(strip.get_pixel(0, 0))
				if drawn < 2:
					shot.save_png("%s/%s_%s_%d.png" % [dir, String(tag).replace(" ", "_"), "down" if wall else "out", drawn])
				var r: Node3D = world.cam.weapon_cam
				if drawn == 0 and is_instance_valid(r):
					first = r.global_position.distance_to(from)
					if first < World.RIDE_CLEAR - 0.3 and not r.has_meta(&"bullet_ride"):
						bad.append("%s: the screen taken %.2f m off the muzzle" % [id, first])
				var air: float = world.atmo._mi.scale.x if is_instance_valid(world.atmo) else 0.0
				if air > 0.0 and (air > world.cam.far * 0.9 or air < world.cam.near * 2.0):
					bad.append("%s frame %d: the air sized %.0f in a view of %.2f to %.0f" % [tag, drawn, air,
						world.cam.near, world.cam.far])
				drawn += 1
			print("[ridestart] %s %s: %d frames from his eyes, then the round %.2f m off; %d frames ridden" % [tag,
				"at the ground" if wall else "away", waited, first, drawn])
			for k in (skies.size() if not wall else 0):
				var c: Color = skies[k]
				var settled: Color = skies[-1]
				if absf(c.b - settled.b) > 0.12:
					bad.append("%s frame %d: another sky, %s where it settles to %s" % [tag, k, str(c), str(settled)])
			if not wall and drawn == 0:
				bad.append("%s: never ridden" % id)
			world.cam.drop_ride()
			for i in 60:
				await world.get_tree().process_frame
			if not w.cam.current:
				bad.append("%s: the view not given back" % id)
	w.hold_ads = false
	print("[ridestart] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --pronescope
## Lying down behind each scoped rifle: the eyepiece has to come to the eye,
## the eye has to be where his head is drawn, and the scope has to be up
## whichever way he looks. --preset=cqb:foot --pronescope=DIR (windowed).
var _psc := ""

func tick_prone_scope() -> void:
	if _psc == "" or not is_instance_valid(world.walker) or not world.walker.is_inside_tree():
		return
	var dir: String = _psc
	_psc = ""
	_prone_scope_run(dir)

func _prone_scope_run(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	world.cqb.set_process(false)
	for s in world.cqb.soldiers:
		if is_instance_valid(s):
			(s as Node).set_process(false)
			(s as Node3D).global_position += Vector3(0, -500, 0)
	var w: Walker = world.walker
	var side := Camera3D.new()
	side.near = 0.02
	side.far = 3000.0
	side.fov = 45.0
	side.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(side)
	var bad: Array = []
	for gi in Firearm.KIT.size():
		if not (Firearm.KIT[gi] as Dictionary).get("scope", false):
			continue
		var id: String = String(Firearm.KIT[gi]["id"])
		w.slots[0] = gi
		w._rounds[gi] = 5
		w._take_up(gi)
		w.hold_ads = true
		for st in [0, 2]:
			w.stance = st
			for p in ([0.0] if st == 0 else [-0.15, 0.0, 0.2, 0.45]):
				w.pitch = p
				for i in 180:
					await world.get_tree().physics_frame
				await world.get_tree().process_frame
				var b: Pilot = w.body
				var g: Dictionary = w.gun_spec()
				var rel: Transform3D = w.view_local.affine_inverse() * b.transform \
					* b.weapon_mount.transform * b.gun_node.transform
				var gl: Vector3 = rel * Vector3(0.0, float(g["sight"]), float(GunModel.eyepiece(g)["z"]))
				var he: Vector3 = b.global_transform.affine_inverse() * (b.head.global_transform * Pilot.EYE_AT)
				var up: float = w.scope_view._alpha
				var tag := "%s %s pitch %+.2f" % [id, "prone" if st == 2 else "standing", p]
				print("[pronescope] %s: ads %.2f block %.2f scope %.2f; eyepiece (%.3f %.3f %.3f) from the eye; eye %s, head's own %s; grip err %s" % [
					tag, w._ads, w._block, up, gl.x, gl.y, gl.z, str(b._eye_s.snapped(Vector3.ONE * 0.01)),
					str(he.snapped(Vector3.ONE * 0.01)), str(b.grip_error())])
				if up < 0.9 or not w.scope_view._lens.visible:
					bad.append("%s: no scope picture" % tag)
				if absf(gl.x) > 0.01 or absf(gl.y) > 0.01 or absf(-gl.z - ScopeView.EYE_RELIEF) > 0.02:
					bad.append("%s: eyepiece off the eye" % tag)
				if st == 2 and he.distance_to(b._eye_s) > 0.07:
					bad.append("%s: the eye is %.2f m from his head" % [tag, he.distance_to(b._eye_s)])
				await RenderingServer.frame_post_draw
				world.get_viewport().get_texture().get_image().save_png("%s/%s_%d_%+.2f_eye.png" % [dir, id, st, p])
				if p != 0.0 and p != 0.45:
					continue
				var rt := Vector3(cos(w.yaw), 0.0, -sin(w.yaw))
				var mid: Vector3 = w.global_position + Vector3(0.0, 0.35 if st == 2 else 1.2, 0.0)
				b.set_head_visible(true)
				b.visible = true
				side.global_position = mid + rt * 2.4 + Vector3(0.0, 0.25, 0.0)
				side.look_at(mid)
				side.current = true
				w.set_physics_process(false)
				for i in 4:
					await world.get_tree().process_frame
				await RenderingServer.frame_post_draw
				world.get_viewport().get_texture().get_image().save_png("%s/%s_%d_%+.2f_side.png" % [dir, id, st, p])
				w.cam.current = true
				w.set_physics_process(true)
	for b2 in bad:
		print("[pronescope] %s" % b2)
	print("[pronescope] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion

#region --rideend
## The weapon camera giving the screen back, on foot: every frame from the shot
## until he has his own eyes again is drawn from the round, from where it went
## off, or from him -- never from the aeroplane. --preset=cqb:foot --rideend.
var _ren := false

func tick_ride_end() -> void:
	if not _ren or not is_instance_valid(world.walker) or not world.walker.is_inside_tree():
		return
	_ren = false
	_ride_end_run()

func _ride_end_run() -> void:
	world.cqb.set_process(false)
	for s in world.cqb.soldiers:
		if is_instance_valid(s):
			(s as Node).set_process(false)
			(s as Node3D).global_position += Vector3(0, -500, 0)
	var w: Walker = world.walker
	var bad: Array = []
	world.weapon_cam_on = true
	for id in ["carbine", "sniper", "gl"]:
		var gi: int = Firearm.index_of(id)
		w.slots[0] = gi
		w._rounds[gi] = 5
		w._take_up(gi)
		w.pitch = 0.05
		for i in 150:
			await world.get_tree().physics_frame
		var g: Dictionary = w.gun_spec()
		var aim: Vector3 = -w.cam.global_transform.basis.z
		if id == "gl":
			Firearm.grenade40(world, w, w.side, g, w.body.muzzle_pos(), aim)
		else:
			Firearm.fire(world, w, w.side, g, w.body.muzzle_pos(), aim, 0.0)
		var last: Vector3 = w.cam.global_position
		var rode := 0
		var held := 0
		var lost := 0
		var off := 0.0
		var t0: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 20000:
			await RenderingServer.frame_post_draw
			var vc: Camera3D = world.get_viewport().get_camera_3d()
			if vc == w.cam:
				if rode > 0:
					break
				continue
			var r: Node3D = world.cam.weapon_cam
			if is_instance_valid(r):
				rode += 1
				last = vc.global_position
			else:
				held += 1
				var d: float = vc.global_position.distance_to(last)
				off = maxf(off, d)
				if d > 60.0:
					lost += 1
		print("[rideend] %s: %d frames on the round, %d held where it ended (moved %.1f m), %d somewhere else; back in his eyes %s" % [
			id, rode, held, off, lost, str(world.get_viewport().get_camera_3d() == w.cam)])
		if rode == 0:
			bad.append("%s: never ridden" % id)
		if lost > 0:
			bad.append("%s: %d frames from %.0f m away" % [id, lost, off])
		if world.get_viewport().get_camera_3d() != w.cam:
			bad.append("%s: never given back" % id)
	print("[rideend] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()
#endregion

#region --hangtest
## A hole blown in the foot of a ruin's wall: what was over it comes down,
## with nothing above a ruin's walls to hang from. --preset=ground:foot --hangtest
var _hang_test := false

func tick_hang_test() -> void:
	if not _hang_test or not is_instance_valid(world.cqb):
		return
	_hang_test = false
	var ts: TownSet = world.cqb.dressing
	if ts.ruin_shells.is_empty():
		print("[hang] RESULT: FAILED -- no ruin in town")
		world.get_tree().quit()
		return
	var sh: BuildingShell = ts.ruin_shells[0]
	# its longest full-height wall
	var wall: Array = []
	for p in (sh.storeys[0] as Dictionary)["parts"]:
		var ps: Vector3 = p[0]
		if ps.y > 3.0 and (wall.is_empty() or maxf(ps.x, ps.z) > maxf((wall[0] as Vector3).x, (wall[0] as Vector3).z)):
			wall = p
	var mid: Vector3 = wall[1]
	var sz: Vector3 = wall[0]
	var along := Vector3(1, 0, 0) if sz.x >= sz.z else Vector3(0, 0, 1)
	var L: float = maxf(sz.x, sz.z)
	# its foot cut through, end to end, a small charge at a time
	var u: float = -L * 0.5 + 0.3
	while u < L * 0.5:
		sh.blast(sh.frame * (Vector3(mid.x, 0.35, mid.z) + along * u), 0.6)
		u += 0.8
	await world.get_tree().physics_frame
	var f: Dictionary = BuildingShell._frac_of(wall)
	var up := 0
	if not f.is_empty():
		for c in f["ch"]:
			if bool(c[0]):
				up += 1
	print("[hang] ruin wall %.1f m cut through at the foot: broken up %s, %d pieces still up" % [
		L, str(not f.is_empty()), up])
	print("[hang] RESULT: %s" % ("ok" if not f.is_empty() and up == 0 else "FAILED"))
	world.get_tree().quit()
#endregion

var _gather_test := false

## --gathertest: up to the nearest tree and the axe into it till it is down,
## then up to the nearest crag and the pick into it.
func _run_gather_test() -> void:
	var w: Node3D = world.walker
	var me: Vector3 = w.global_position
	# to the nearest tree the world laid out, and a moment for the scatter
	# near him to be made solid
	var sc: Scenery = Scenery.current
	var near_t := Vector3.INF
	for mmi in sc._nature_xf:
		if not String((mmi as Node).name).begins_with("tree"):
			continue
		for t in (sc._nature_xf[mmi] as Array):
			var o: Vector3 = Sim.boot_to_world((t as Transform3D).origin)
			if (t as Transform3D).basis.x.length() > 0.01 and o.distance_to(me) < near_t.distance_to(me):
				near_t = o
	if near_t != Vector3.INF:
		w.global_position = near_t + Vector3(-3, 0, 0)
		me = w.global_position
		await world.get_tree().create_timer(1.5).timeout
	var tid := -1
	var bd := INF
	for id in NearScatter._kinds:
		var e: Array = NearScatter._kinds[id]
		if String(e[0]) != "rock" and (e[1] as Vector3).distance_to(me) < bd:
			bd = (e[1] as Vector3).distance_to(me)
			tid = id
	if tid < 0:
		print("[gather] no tree near him  RESULT: FAIL")
		return
	var e2: Array = NearScatter._kinds[tid]
	var at: Vector3 = e2[1]
	var face := Vector3(1, 0, 0)
	w.global_position = at - face * 1.3
	w.set("yaw", atan2(-face.x, -face.z))
	var swings := 0
	while NearScatter._kinds.has(tid) and swings < 12:
		Gathering.strike(w, face)
		swings += 1
	var ug_gone := true
	await world.get_tree().create_timer(2.0).timeout
	for id2 in NearScatter._kinds:
		if ((NearScatter._kinds[id2] as Array)[1] as Vector3).distance_to(at) < 0.3:
			ug_gone = false
	print("[gather] %s down after %d swings; wood %d; gone from the scatter %s" % [
		String(e2[0]), swings, int(Gathering.pouch["wood"]), str(ug_gone)])
	# the crag
	var cg: Crags = Crags.current
	var best: Array = []
	bd = INF
	for key in cg._tiles:
		for m in Crags.plan(key.x, key.y):
			if float(Crags._hp.get(m[0], float(m[5]))) <= 0.0 or (m[2] as Vector3).x < 4.0:
				continue
			var f: Vector3 = Sim.boot_to_world(m[1])
			if f.distance_to(me) < bd:
				bd = f.distance_to(me)
				best = m
	var stone0: int = int(Gathering.pouch["stone"])
	var hp0 := 0.0
	var hits := 0
	if not best.is_empty():
		var foot: Vector3 = Sim.boot_to_world(best[1])
		var sz: Vector3 = best[2]
		var stand: Vector3 = foot + face * -(maxf(sz.x, sz.z) * 0.5 + 1.4)
		stand.y = Sim.height_at(stand.x, stand.z)
		w.global_position = stand
		hp0 = float(Crags._hp.get(best[0], float(best[5])))
		for i in 6:
			# toward the middle of it, whichever way that is
			var to := Vector3(foot.x - stand.x, 0, foot.z - stand.z).normalized()
			if Gathering.strike(w, to):
				hits += 1
	var hp1 := float(Crags._hp.get(best[0], float(best[5]))) if not best.is_empty() else 0.0
	print("[gather] crag %s %.0f m off: %d of 6 swings struck, hp %.0f -> %.0f, stone %d -> %d, ore %d" % [
		"none" if best.is_empty() else String(best[0]), bd, hits, hp0, hp1, stone0,
		int(Gathering.pouch["stone"]), int(Gathering.pouch["ore"])])
	var ok: bool = ug_gone and int(Gathering.pouch["wood"]) > 0 and hits > 0 and hp1 < hp0 \
		and int(Gathering.pouch["stone"]) > stone0
	print("[gather] line: %s" % Gathering.line())
	print("[gather] RESULT: %s" % ("PASS" if ok else "FAIL"))

var _boltshot := ""
var _cockpitshots := ""

## An empty lit place high up, for pictures of one thing.
func _photo_stage() -> Array:
	if is_instance_valid(world.hud):
		world.hud.visible = false
	for c in world.find_children("*", "Control", true, false):
		(c as Control).visible = false
	var stage := Node3D.new()
	world.add_child(stage)
	stage.global_position = Vector3(0, 4000, 0)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.68, 0.82)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.6, 0.62)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.2
	stage.add_child(sun)
	sun.look_at_from_position(Vector3(4001, 1, -0.5) - Vector3(4000, 0, 0), Vector3.ZERO)
	var cam := Camera3D.new()
	cam.environment = e
	cam.near = 0.03
	stage.add_child(cam)
	return [stage, cam]

func _photo(cam: Camera3D, path: String) -> void:
	for i in 4:
		cam.make_current()
		await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png(path)

## --cockpitshots=DIR[,ID...] (windowed): every aeroplane's view from the seat
## and its nose from outside, and how far down over the nose he can see.
func _run_cockpitshots(arg: String) -> void:
	var gear_only: bool = arg.begins_with("gear:")
	var a := arg.trim_prefix("gear:").split(",")
	var ids: PackedStringArray = a.slice(1) if a.size() > 1 else JetSpec.ids()
	var set_up := _photo_stage()
	var stage: Node3D = set_up[0]
	var cam: Camera3D = set_up[1]
	for id in ids:
		if id == "cabin":
			# the airliner fought in, its engine from outside and from a window
			var plane := Airliner.new()
			stage.add_child(plane)
			plane.build(stage.global_position)
			for v in [["out", Vector3(11.5, 0.5, -8.5)], ["window", Vector3(1.4, 1.2, -5.5)]]:
				plane.set_physics_process(false)
				cam.fov = 60.0
				cam.global_position = plane.global_transform * (v[1] as Vector3)
				cam.look_at(plane.global_transform * Vector3(6.7, -1.5, -2.0))
				await _photo(cam, "%s/cabin_%s.png" % [a[0], v[0]])
			plane.queue_free()
			continue
		var spec: Dictionary = JetSpec.get_spec(id)
		if bool(spec.get("unmanned", false)):
			continue
		var m: Dictionary = JetFactory.build(spec)
		stage.add_child(m["root"])
		if gear_only:
			await _gear_shots(stage, cam, a[0], id, spec, m)
			(m["root"] as Node).queue_free()
			continue
		var eye: Vector3 = m["cockpit"]
		var steep := -90.0
		for s in MeshKit.smooth_sections(spec["shape"]["sections"]):
			if float(s[0]) < eye.z - 0.9:
				steep = maxf(steep, rad_to_deg(atan2(float(s[2]) + float(s[3]) - eye.y, eye.z - float(s[0]))))
		print("[cockpit] %s: eye %s, over the nose %.1f deg" % [id, str(eye), steep])
		if m.has("bow"):
			(m["bow"] as Node3D).visible = true
		cam.position = eye
		cam.rotation = Vector3.ZERO
		cam.fov = 78.0
		await _photo(cam, "%s/%s_eye.png" % [a[0], id])
		if m.has("bow"):
			(m["bow"] as Node3D).visible = false
		for f in m["crew"]:
			(f as Node3D).visible = true
		cam.fov = 50.0
		cam.position = eye + Vector3(4.2, 1.6, -4.6)
		cam.look_at(stage.global_position + eye + Vector3(0, -0.3, -0.4))
		await _photo(cam, "%s/%s_out.png" % [a[0], id])
		# all of it: from ahead, from behind, and square on from the left
		var long: float = float(spec["shape"]["sections"][-1][0]) - float(spec["shape"]["sections"][0][0])
		for v in [["front", Vector3(0.55, 0.22, -0.75)], ["back", Vector3(-0.55, 0.25, 0.80)], ["left", Vector3(-1.05, 0.02, 0.0)]]:
			var mid := Vector3(0, 0, float(spec["shape"]["sections"][0][0]) + long * 0.5)
			cam.position = mid + (v[1] as Vector3) * long
			cam.look_at(stage.global_position + mid)
			await _photo(cam, "%s/%s_%s.png" % [a[0], id, v[0]])
		# the hole he sits in: over his shoulder, and straight down, no glass
		for hood in (m["root"] as Node).find_children("CanopyHinge", "", true, false):
			(hood as Node3D).visible = false
		cam.position = eye + Vector3(1.5, 1.3, -1.6)
		cam.look_at(stage.global_position + eye + Vector3(0, -0.45, 0.1))
		await _photo(cam, "%s/%s_well.png" % [a[0], id])
		for lad in (m["root"] as Node).find_children("Ladder", "", true, false):
			(lad as Node3D).visible = true
			cam.position = eye + Vector3(-3.2, 1.2, -2.6)
			cam.look_at(stage.global_position + eye + Vector3(-0.5, -0.8, 0.1))
			await _photo(cam, "%s/%s_ladder.png" % [a[0], id])
			(lad as Node3D).visible = false
		cam.position = eye + Vector3(0.0, 3.0, 0.3)
		cam.look_at(stage.global_position + eye + Vector3(0, -0.5, 0.0), Vector3.FORWARD)
		await _photo(cam, "%s/%s_top.png" % [a[0], id])
		cam.position = eye + Vector3(3.2, 0.3, 0.2)
		cam.look_at(stage.global_position + eye + Vector3(0, -0.4, 0.2))
		await _photo(cam, "%s/%s_beside.png" % [a[0], id])
		for hood in (m["root"] as Node).find_children("CanopyHinge", "", true, false):
			(hood as Node3D).visible = true
		cam.position = eye + Vector3(2.6, -2.5, -4.6)
		cam.look_at(stage.global_position + eye + Vector3(0, -1.5, 1.2))
		await _photo(cam, "%s/%s_under.png" % [a[0], id])
		cam.position = eye + Vector3(-7.5, -1.6, 0.5)
		cam.look_at(stage.global_position + eye + Vector3(0, -1.0, 2.4))
		await _photo(cam, "%s/%s_side.png" % [a[0], id])
		# the legs half way up, from in front of the intakes
		for g: Node3D in m["gear"]:
			if String(g.get_meta("fold", "")) == "":
				g.rotation.x = deg_to_rad(-44.0 if g.has_meta("aft") else 44.0)
		cam.position = eye + Vector3(1.6, -1.9, -4.2)
		cam.look_at(stage.global_position + eye + Vector3(0.4, -1.6, 1.2))
		await _photo(cam, "%s/%s_legs.png" % [a[0], id])
		for pod: Dictionary in spec["shape"].get("pods", []).slice(0, 1):
			var pp: Vector3 = pod["pos"]
			for w in [["fan", -1.0], ["core", 1.0]]:
				cam.position = pp + Vector3(2.6, 1.1, float(w[1]) * 5.0)
				cam.look_at(stage.global_position + pp)
				await _photo(cam, "%s/%s_%s.png" % [a[0], id, w[0]])
		(m["root"] as Node).queue_free()
		await world.get_tree().process_frame
	print("[cockpit] done")
	world.get_tree().quit()

## --cockpitshots=gear:DIR,ID...: the legs down, half way and up from below on
## the left, the nose leg close to, and a vectoring nozzle hard over each way.
func _gear_shots(stage: Node3D, cam: Camera3D, dir: String, id: String, spec: Dictionary, m: Dictionary) -> void:
	var nose: Vector3 = spec["gear"][0]["pos"]
	var main: Vector3 = spec["gear"][1]["pos"]
	cam.fov = 50.0
	for t: float in [1.0, 0.5, 0.0]:
		JetFactory.pose_gear(m, t)
		cam.position = main + Vector3(-6.5, -1.6, -7.0)
		cam.look_at(stage.global_position + main + Vector3(0.6, 0.9, 0.6))
		await _photo(cam, "%s/%s_main%d.png" % [dir, id, int(t * 10.0)])
		cam.position = nose + Vector3(-3.6, -1.0, -4.4)
		cam.look_at(stage.global_position + nose + Vector3(0, 0.9, -0.3))
		await _photo(cam, "%s/%s_nose%d.png" % [dir, id, int(t * 10.0)])
	for pv: Node3D in m["nozzles"]:
		if not pv.has_meta("flaps"):
			return
	if (m["nozzles"] as Array).is_empty():
		return
	for v: float in [0.0, 1.0, -1.0]:
		for pv: Node3D in m["nozzles"]:
			for fl: Node3D in pv.get_meta("flaps"):
				fl.rotation.x = deg_to_rad(float(spec["tvc_pitch"])) * v
		var tail: Vector3 = (m["nozzles"][0] as Node3D).position * Vector3(0, 1, 1)
		for w: Array in [["a", Vector3(-3.4, 1.7, 5.2)], ["b", Vector3(-6.0, 0.15, 1.2)]]:
			cam.position = tail + (w[1] as Vector3)
			cam.look_at(stage.global_position + tail)
			await _photo(cam, "%s/%s_noz%s%d.png" % [dir, id, w[0], int(v)])

var _handshot := ""
## --handshot=DIR[,GUN...] (windowed): his hands on each weapon as he sees them
## and close by from the right: from the hip, aimed, with the trigger held, and
## let go; and how far the trigger was back in each.
func _run_handshot(arg: String) -> void:
	var a := arg.split(",")
	var w: Walker = world.walker
	if is_instance_valid(world.deploy_ui) and not w.is_physics_processing():
		world.deploy_ui.deploy.emit("foot")
		world.deploy_ui.visible = false
	var own: Camera3D = w.cam
	var side := Camera3D.new()
	side.near = 0.03
	side.fov = 34.0
	world.add_child(side)
	for gid in (a.slice(1) if a.size() > 1 else PackedStringArray(["carbine", "ak", "pistol"])):
		w._take_up(Firearm.index_of(gid), false)
		w.ammo = 30
		w.health = 100000.0
		for step: Array in [["hip", false, false], ["aim", true, false], ["fire", true, true], ["after", true, false]]:
			w.hold_ads = step[1]
			if not step[2]:
				Input.action_release(&"foot_fire")
			var until: int = Time.get_ticks_msec() + (350 if step[2] else 900)
			while Time.get_ticks_msec() < until:
				own.make_current()
				if step[2]:
					Input.action_press(&"foot_fire")
				await world.get_tree().process_frame
			await RenderingServer.frame_post_draw
			world.get_viewport().get_texture().get_image().save_png("%s/%s_%s_eye.png" % [a[0], gid, step[0]])
			print("[hands] %s %s: trigger back %.2f, rounds %d" % [gid, step[0], w.body.trig_back, w.ammo])
			Engine.time_scale = 0.001
			var gn: Transform3D = w.body.gun_node.global_transform.orthonormalized()
			side.global_transform = Transform3D(gn.basis, gn * Vector3(0.42, 0.06, -0.12)).looking_at(gn * Vector3(0, -0.03, 0.0), gn.basis.y)
			side.make_current()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			world.get_viewport().get_texture().get_image().save_png("%s/%s_%s_side.png" % [a[0], gid, step[0]])
			own.make_current()
			Engine.time_scale = 1.0
			if step[2]:
				Input.action_release(&"foot_fire")
	print("[hands] done")
	world.get_tree().quit()

## --boltshot=DIR (windowed): the bolt rifles reloaded from empty in his own
## hands, photographed as he sees it and close by from the right.
func _run_boltshot(dir: String) -> void:
	var w: Walker = world.walker
	if is_instance_valid(world.deploy_ui) and not w.is_physics_processing():
		world.deploy_ui.deploy.emit("foot")
		world.deploy_ui.visible = false
	for gid in ["mosin", "enfield", "sniper"]:
		var kit: String = "sniper" if gid == "sniper" else "boltman"
		for cl in Firearm.CLASSES:
			if String(cl["id"]) == kit:
				var c: Dictionary = (cl as Dictionary).duplicate()
				c["primary"] = gid
				w.apply_class(c)
		w._take_up(Firearm.index_of(gid), false)
		w.ammo = 0
		w.spare = 20
		w.health = 100000.0
		for i in 40:
			await world.get_tree().physics_frame
		var own: Camera3D = w.cam     # his hands only work while it is current
		own.make_current()
		var side := Camera3D.new()
		side.near = 0.03
		side.fov = 40.0
		world.add_child(side)
		w.arms._begin_reload(w.gun_spec())
		var span: float = w._reload_span
		print("[bolt] %s: reloading over %.1f s, dead=%s on_foot=%s" % [gid, span, str(w.dead), str(world.on_foot)])
		for p: float in ([0.20, 0.45, 0.56, 0.64, 0.70, 0.76, 0.85] if gid != "sniper" else [0.10, 0.50, 0.80, 0.86, 0.93]):
			var t0 := Time.get_ticks_msec()
			while w.reloading > 0.0 and w.reloading > span * (1.0 - p):
				own.make_current()
				await world.get_tree().process_frame
				if Time.get_ticks_msec() - t0 > 6000:
					print("[bolt] %s: STUCK at %.2f, cam=%s ticks=%s process=%s paused=%s ride=%s post=%s frame=%s building=%s trav=%s scale=%.3f" % [gid,
						1.0 - w.reloading / span, w.cam.current, w.is_physics_processing(), w.can_process(), world.get_tree().paused,
						w.ride, w.post, w.frame, w.building, w._trav, Engine.time_scale])
					world.get_tree().quit()
					return
			Engine.time_scale = 0.001
			own.make_current()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			world.get_viewport().get_texture().get_image().save_png("%s/%s_%02d_eye.png" % [dir, gid, int(p * 100.0)])
			var gn: Transform3D = w.body.gun_node.global_transform.orthonormalized()
			side.global_transform = Transform3D(gn.basis, gn * (Vector3(0.42, 0.30, 0.10) if gid == "sniper" else Vector3(0.16, 0.24, 0.10))).looking_at(gn * Vector3(0, 0, 0), gn.basis.y)
			side.make_current()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			world.get_viewport().get_texture().get_image().save_png("%s/%s_%02d_side.png" % [dir, gid, int(p * 100.0)])
			own.make_current()
			Engine.time_scale = 1.0
		side.queue_free()
		while w.reloading > 0.0:
			await world.get_tree().physics_frame
		print("[bolt] %s: %d in it" % [gid, w.ammo])
	world.get_tree().quit()

var _lineup := ""

## --gunlineup=PATH (windowed): the older weapons side by side, from the
## right, lit, and photographed to PATH.
func _run_lineup(path: String) -> void:
	var ids := ["mosin", "enfield", "m16a1", "m14", "ak47", "m60", "m79", "fal", "g3", "uzi", "svd", "rpk", "bow"]
	if is_instance_valid(world.hud):
		world.hud.visible = false
	for c in world.find_children("*", "Control", true, false):
		(c as Control).visible = false
	var stage := Node3D.new()
	world.add_child(stage)
	stage.global_position = Vector3(0, 4000, 0)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.66, 0.70)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.55, 0.58)
	env.environment = e
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.4
	stage.add_child(sun)
	sun.look_at_from_position(Vector3(1, 1, 0.5), Vector3.ZERO)
	for i in ids.size():
		var g: Dictionary = Firearm.spec(ids[i])
		var gun: Node3D = GunModel.build(g, false)
		stage.add_child(gun)
		var col: int = i % 2
		var row: int = floori(float(i) / 2.0)
		# side on, muzzle to the left
		gun.position = Vector3(0, -float(row) * 0.30, -0.6 + float(col) * 1.25)
		var lb := Label3D.new()
		lb.text = String(g["name"])
		lb.font_size = 18
		lb.pixel_size = 0.0006
		lb.modulate = Color(0.05, 0.05, 0.05)
		lb.outline_size = 0
		stage.add_child(lb)
		lb.position = gun.position + Vector3(0.05, 0.10, 0)
		lb.rotation = Vector3(0, PI * 0.5, 0)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.position = Vector3(2.6, -0.95, 0.03)
	cam.rotation = Vector3(0, PI * 0.5, 0)
	cam.fov = 48.0
	cam.near = 0.05
	cam.environment = e
	for i in 30:
		cam.make_current()
		await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png(path)
	print("[lineup] picture %s" % path)

var _sound_test := false

## --soundtest: the new voices and the incoming sounds are not silent; a
## rocket coming down near him is heard, and loud; a Mosin, a bow and an M79
## are reloaded, each stage heard in turn, and come out loaded.
func _run_sound_test() -> void:
	var ok := true
	var quiet: Array = []
	var ids: Array = ["incoming_shell", "incoming_rocket", "incoming_warhead"]
	for gid in ["mosin", "enfield", "m16a1", "m14", "ak47", "m60", "m79", "fal", "g3", "uzi", "svd", "rpk", "bow"]:
		ids.append("gun:%s#0" % gid)
	for id in ids:
		var wav: AudioStreamWAV = Sfx.get_clip(id)
		var peak := 0
		var data: PackedByteArray = wav.data
		for i in range(0, data.size() - 1, 2):
			peak = maxi(peak, absi(data.decode_s16(i)))
		if peak < 3000:
			quiet.append(id)
	print("[sound] %d clips baked, silent: %s" % [ids.size(), str(quiet)])
	ok = ok and quiet.is_empty()
	# a rocket coming down 400 m off, toward him
	var cam: Camera3D = world.get_viewport().get_camera_3d()
	var shell := GunShell.new()
	shell.rocket = true
	shell.harmless = true
	shell.vel = Vector3(60.0, -260.0, 0.0)
	world.add_child(shell)
	shell.global_position = cam.global_position + Vector3(-120.0, 380.0, 0.0)
	var heard := -INF
	var playing := false
	for i in 60:
		await world.get_tree().physics_frame
		if not is_instance_valid(shell):
			break
		for c in shell.get_children():
			if c is Incoming and (c as Incoming).playing:
				playing = true
				heard = maxf(heard, (c as Incoming).volume_db)
	print("[sound] rocket coming down: heard %s, loudest %.1f dB" % [str(playing), heard])
	ok = ok and playing and heard > -6.0
	if is_instance_valid(shell):
		shell.queue_free()
	# the reloads
	var w: Walker = world.walker
	var heard_ids: Array = []
	Sfx.listen = func(id: String, _at: Vector3) -> void: heard_ids.append(id)
	for gid in ["mosin", "bow", "m79"]:
		var c: Dictionary = (Firearm.CLASSES[0] as Dictionary).duplicate()
		c["primary"] = gid
		c["second"] = "smg"
		w.apply_class(c)
		w._take_up(Firearm.index_of(gid), false)
		w.ammo = 0
		w.spare = 20
		heard_ids.clear()
		w.arms._begin_reload(w.gun_spec())
		var t0 := Time.get_ticks_msec()
		while w.reloading > 0.0 and Time.get_ticks_msec() - t0 < 12000:
			await world.get_tree().physics_frame
		var g: Dictionary = w.gun_spec()
		var want: int = mini(int(g["mag"]), int(g.get("clip", g["mag"])))
		print("[sound] %s reload: %d rounds in (want %d), heard %s" % [gid, w.ammo, want, str(heard_ids)])
		ok = ok and w.ammo >= want and heard_ids.size() >= 2
	Sfx.listen = Callable()
	print("[sound] RESULT: %s" % ("PASS" if ok else "FAIL"))
