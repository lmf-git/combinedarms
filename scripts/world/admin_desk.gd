class_name AdminDesk
extends RefCounted
## What the admin menu does: putting sets of things into the world (idempotently),
## calling air traffic into the circuit and following it.
##
## Split out of `world.gd`, whose state it works on through `world`.

var world: World
var traffic: Array[Aircraft] = []

func _init(w: World) -> void:
	world = w

## Air traffic: put an aeroplane in the circuit and let its own pilot fly it.
## Put a set of things into the world, in whatever mission is running, and do
## it idempotently: what is already there is counted first and only the
## shortfall is spawned. Asking twice tops the set up; it does not lay down a
## second one on top of the first.
func populate(what: String) -> void:
	match what:
		"garage":
			var want := ["m1a2", "t90", "type99", "m109", "msta", "m270", "bm30",
				"humvee", "jackal", "vbl", "bradley", "shilka", "patriot"]
			var have := {}
			for v in world.get_tree().get_nodes_in_group("vehicles"):
				if is_instance_valid(v) and v is Tank:
					have[(v as Tank).kind] = true
			var n := 0
			var b: Vector3 = world.base.global_position if is_instance_valid(world.base) \
				else Vector3.ZERO
			for k in want:
				if have.has(k):
					continue
				world._spawn_tank(Vector3(b.x + 196.0, 0.0, b.z - 424.0 - float(n) * 16.0),
					deg_to_rad(-90.0), 0, k)
				n += 1
			Sim.report("vehicle park: %d added, %d already there" % [n,
				want.size() - n], Sim.Ev.INFO)
		"parked":
			var rows := ["f22", "f35", "f16", "f15", "a10", "fa18", "mq9"]
			var here := {}
			for pjt in world.get_tree().get_nodes_in_group("parked"):
				if is_instance_valid(pjt) and "spec" in pjt:
					here[String(pjt.spec.get("name", ""))] = true
			var m := 0
			for i in rows.size():
				var sp := JetSpec.get_spec(rows[i])
				if here.has(String(sp.get("name", ""))):
					continue
				var j: Aircraft
				if JetSpec.is_rotary(rows[i]):
					j = PlayerHeli.new()
				else:
					j = PlayerJet.new()
				j.setup(rows[i])
				j.team = 0
				j.active = false
				j.name = "Parked %s" % rows[i]
				world.add_child(j)
				# Its own row, well west of the vehicle park. At x=150 running
				# from z=-520 this walked straight into the armour parked at
				# x=196 from z=-424 down, and left an aeroplane standing
				# between the launchers with no room to walk up to it.
				j.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)),
					Vector3(60.0,
						world._apron_y(60.0, -170.0 - float(i) * 46.0)
							+ world._stance(j.spec),
						-170.0 - float(i) * 46.0))
				j.gear_down = true
				j.gear_anim = 1.0
				j.set_canopy(true, true)
				j.add_to_group("boardable")
				j.add_to_group("hittable")
				j.add_to_group("parked")
				world._reset_interp.call_deferred(j)
				m += 1
			Sim.report("flight line: %d added, %d already there" % [m,
				rows.size() - m], Sim.Ev.INFO)
		"choppers":
			var want_h := 2
			var up_h := 0
			for h0 in world.get_tree().get_nodes_in_group("bandits"):
				if is_instance_valid(h0) and h0 is AIHeli:
					up_h += 1
			var rotary := ["mi28", "z10"]
			var me_h: Node3D = world.controlled()
			var org_h: Vector3 = me_h.global_position if me_h != null else Vector3.ZERO
			var add_h := 0
			for i in maxi(want_h - up_h, 0):
				var h := AIHeli.new()
				h.setup(rotary[i % rotary.size()])
				h.team = 1
				h.name = "Gunship %d" % (i + 1)
				h.home = org_h + Vector3(-1200.0 + float(i) * 2400.0, 0.0, -5200.0)
				world.add_child(h)
				var hx: float = h.home.x
				var hz: float = h.home.z + 400.0
				h.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(180.0)),
					Vector3(hx, Sim.height_at(hx, hz) + 260.0, hz))
				world._reset_interp.call_deferred(h)
				add_h += 1
			Sim.report("hostile helicopters: %d added, %d already up" % [add_h, up_h],
				Sim.Ev.INFO)
		"warships":
			var want_s := 3
			var up_s := 0
			for s0 in world.get_tree().get_nodes_in_group("ships"):
				if is_instance_valid(s0) and (s0 as Ship).team != 0:
					up_s += 1
			var hulls := ["corvette", "type052d", "moudge"]
			var add_s := 0
			for i in maxi(want_s - up_s, 0):
				var sv2 := Ship.new()
				sv2.setup(hulls[i % hulls.size()], 1)
				sv2.ai = true
				world.add_child(sv2)
				var sea2 := world.fleet_yard.deep_water(Vector3(30000.0 + float(i) * 2600.0, 0.0,
					-4000.0 + float(i) * 3000.0))
				sv2.global_position = Vector3(sea2.x, Sim.sea_surface(sea2.x, sea2.z), sea2.z)
				add_s += 1
			Sim.report("hostile shipping: %d added, %d already at sea" % [add_s, up_s],
				Sim.Ev.INFO)
		"bandits":
			var want_up := 4
			var up: int = Sim.census("bandits")
			var added := 0
			var pick := ["su57", "su35", "mig29", "j20"]
			var me_b: Node3D = world.controlled()
			var org: Vector3 = me_b.global_position if me_b != null else Vector3.ZERO
			for i in maxi(want_up - up, 0):
				var b2 := AIPlane.new()
				b2.setup(pick[i % pick.size()])
				b2.team = 1
				b2.role = "fighter"
				world.add_child(b2)
				var a4 := TAU * float(i) / float(want_up)
				b2.global_position = org + Vector3(cos(a4) * 12000.0, 1800.0,
					sin(a4) * 12000.0)
				b2.linear_velocity = -b2.global_transform.basis.z * 220.0
				world._reset_interp.call_deferred(b2)
				added += 1
			Sim.report("hostile aircraft: %d added, %d already up" % [added, up],
				Sim.Ev.INFO)
		"sats":
			if Sim.census("satellites") > 0:
				Sim.report("satellites: %d already in orbit" %
					Sim.census("satellites"), Sim.Ev.INFO)
			else:
				world.country_bases.launch_constellation()

## Everything that can be put down from the admin page: every aircraft, every
## ground vehicle ("veh:") and every warship ("sea:"), in the hangar's order.
static func spawn_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for a in JetSpec.ids():
		out.append(a)
	for v in VehicleSpec.KINDS.keys():
		out.append("veh:" + str(v))
	for s in Ship.KINDS.keys():
		out.append("sea:" + str(s))
	return out

static func spawn_name(id: String) -> String:
	if id.begins_with("veh:"):
		return str(VehicleSpec.KINDS.get(id.substr(4), {}).get("name", id))
	if id.begins_with("sea:"):
		return str(Ship.KINDS.get(id.substr(4), {}).get("name", id))
	return str(JetSpec.get_spec(id).get("name", id))

## Put one down in front of the man on foot, facing the way he is facing, far
## enough out to clear him whatever its size, and ready to climb into: an
## aircraft parked with its gear down and the canopy open, a vehicle on its
## tracks, a ship in the nearest deep water ahead -- there is no other place
## for one.
## How far something already standing reaches out from its middle.
static func _reach_of(n: Node3D) -> float:
	if n.has_method("body_reach"):
		return float(n.call("body_reach"))
	if n is Ship:
		return float(Ship.KINDS.get((n as Ship).kind, {}).get("len", 120.0)) * 0.5
	return 8.0

## The first place along `fwd`, from `start` metres out, where something
## reaching `r` from its middle stands clear of what is already there -- the
## last thing put down, the parked aircraft, the armour, the buildings. Put in
## one spot each time, the second sat on the first, and a vehicle was pushed
## round behind the man asking for it.
func _clear_ahead(me: Vector3, fwd: Vector3, start: float, r: float) -> Vector3:
	var d := start
	for _k in 24:
		var q: Vector3 = me + fwd * d
		var clear := Obstacles.hit(Vector3(q.x, Sim.height_at(q.x, q.z) + 1.0, q.z), r * 0.6) < 0
		if clear:
			for grp in ["boardable", "vehicles", "parked", "ships"]:
				for n in world.get_tree().get_nodes_in_group(grp):
					if not is_instance_valid(n) or not (n is Node3D) or n == world.walker:
						continue
					var np: Vector3 = (n as Node3D).global_position
					if Vector2(np.x - q.x, np.z - q.z).length() < r + _reach_of(n as Node3D):
						clear = false
						break
				if not clear:
					break
		if clear:
			return q
		d += maxf(r, 6.0)
	return me + fwd * start

func spawn_ahead(id: String) -> void:
	var w: Walker = world.walker
	if not world.on_foot or not is_instance_valid(w):
		Sim.report("get out first: things are put down in front of you on foot", Sim.Ev.INFO)
		return
	var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
	var me: Vector3 = w.global_position
	if id.begins_with("veh:"):
		var at: Vector3 = _clear_ahead(me, fwd, 12.0, 8.0)
		at.y = Sim.height_at(at.x, at.z)
		var t: Tank = world._spawn_tank(at, w.yaw, 0, id.substr(4))
		t.apply_loadout()
		Sim.report("%s put down ahead" % t.display_name(), Sim.Ev.INFO)
		return
	if id.begins_with("sea:"):
		var want: Vector3 = me + fwd * 400.0
		# Water enough for her own keel, and some under it: forty metres for
		# everything, as the fleet's anchorage asks, was four kilometres out
		# off an ordinary shelving shore, and no ship could be put in front of
		# anybody standing on a beach.
		var kd: Dictionary = Ship.KINDS.get(id.substr(4), {})
		var need: float = maxf(float(kd.get("draught", 10.0)) * 2.0 + 4.0, 12.0)
		var sea: Vector3 = world.fleet_yard.deep_water_near(want, 6, need)
		if Sim.height_at(sea.x, sea.z) > Sim.sea_at(sea.x, sea.z) - need:
			# no sea within a few kilometres: a ship two hundred kilometres off
			# is not in front of anybody
			Sim.report("no deep water near enough for a ship — stand on a shore or a quay",
				Sim.Ev.INFO)
			return
		var sh := Ship.new()
		sh.setup(id.substr(4), 0)
		world.add_child(sh)
		sh.global_transform = Transform3D(Basis(Vector3.UP, w.yaw),
			Vector3(sea.x, Sim.sea_surface(sea.x, sea.z), sea.z))
		world._reset_interp.call_deferred(sh)
		var off: float = Vector2(sea.x - me.x, sea.z - me.z).length()
		Sim.report("%s afloat %s" % [spawn_name(id), "ahead" if off < 1500.0
			else "in the nearest deep water, %.1f km off" % (off * 0.001)], Sim.Ev.INFO)
		return
	var j: Aircraft
	if JetSpec.is_rotary(id):
		j = PlayerHeli.new()
	else:
		j = PlayerJet.new()
	j.setup(id)
	j.team = 0
	j.active = false
	j.name = "Parked %s" % id
	world.add_child(j)
	# far enough that neither the nose nor a wingtip is on top of him
	var sp: Dictionary = j.spec
	var reach: float = maxf(float(sp.get("span", 12.0)), float(sp.get("rotor_radius", 0.0)) * 2.0) * 0.5
	if j.bounds.size != Vector3.ZERO:
		reach = maxf(reach, maxf(j.bounds.size.x, j.bounds.size.z) * 0.5)
	var at2: Vector3 = _clear_ahead(me, fwd, reach + 6.0, reach + 2.0)
	j.global_transform = Transform3D(Basis(Vector3.UP, w.yaw),
		Vector3(at2.x, Sim.height_at(at2.x, at2.z) + world._stance(sp), at2.z))
	j.gear_down = true
	j.gear_anim = 1.0
	j.set_canopy(true, true)
	j.add_to_group("boardable")
	j.add_to_group("hittable")
	j.add_to_group("parked")
	world.parked.append(j)
	world._reset_interp.call_deferred(j)
	Sim.report("%s parked ahead" % spawn_name(id), Sim.Ev.INFO)

func do_admin(id: String) -> void:
	if id.begins_with("spawn:"):
		spawn_ahead(id.substr(6))
		return
	match id:
		"type":
			return
		"land":
			call_traffic(world.admin.jet_id, "land", 0)
		"flight":
			for i in 3:
				call_traffic(world.admin.jet_id, "land", i)
		"takeoff":
			call_traffic(world.admin.jet_id, "takeoff", 0)
		"follow":
			world.admin.following = not world.admin.following
			follow_traffic(world.admin.following)
		"add_garage":
			populate("garage")
		"add_parked":
			populate("parked")
		"add_bandits":
			populate("bandits")
		"add_choppers":
			populate("choppers")
		"add_ships":
			populate("warships")
		"add_sats":
			populate("sats")
		"clear":
			for t in traffic:
				if is_instance_valid(t):
					t.queue_free()
			traffic.clear()
			if is_instance_valid(world.cam) and is_instance_valid(world.player):
				world.cam.subject = world.player
	traffic = traffic.filter(func(t): return is_instance_valid(t))
	world.admin.traffic = traffic.size()

func call_traffic(id: String, what: String, slot: int) -> void:
	var craft: Aircraft
	if JetSpec.is_rotary(id):
		craft = PlayerHeli.new()
	else:
		craft = PlayerJet.new()
	craft.setup(id)
	craft.team = 0
	craft.name = "Traffic %d" % (traffic.size() + 1)
	craft.assist = true
	world.add_child(craft)
	var stance := world._stance(craft.spec)
	if what == "takeoff":
		craft.global_transform = Transform3D(Basis(), Vector3(0.0,
			world._apron_y(0.0, 1340.0 - float(slot) * 90.0) + stance + 0.02,
			1340.0 - float(slot) * 90.0))
		craft.gear_down = true
		craft.gear_anim = 1.0
		craft.flaps = 1.0
		craft.flap_anim = 1.0
	else:
		var entry := 70.0
		if craft.has_method("ref_speed_kt"):
			entry = float(craft.call("ref_speed_kt")) / 1.94384 * 1.35
		# Far enough out for this type to slow down in, never closer than
		# the twelve kilometres a fighter has always had, and spaced down the
		# approach so a flight arrives in trail.
		var out := 12000.0
		if craft.has_method("final_length"):
			out = clampf(float(craft.call("final_length", entry)), 12000.0, 40000.0)
		var z: float = Airbase.AIM_Z + out + float(slot) * maxf(2600.0, entry * 30.0)
		var dz := z - Airbase.AIM_Z
		var up := (dz + Airbase.THRESH_BIAS) * tan(deg_to_rad(Airbase.GLIDE))
		# In the field's own frame: it is not at sea level, nor at the origin.
		var frame := world.base.global_transform if is_instance_valid(world.base) \
			else Transform3D.IDENTITY
		var at := Vector3(140.0, up + slot * 60.0, z)
		var lean := Basis.from_euler(Vector3(deg_to_rad(-3.0), deg_to_rad(-1.2), 0.0))
		craft.global_transform = frame * Transform3D(lean, at)
		# never under the ground on the way in, whatever the slope says
		var floor_y := Sim.height_at(craft.global_position.x, craft.global_position.z) + 150.0
		if craft.global_position.y < floor_y:
			craft.global_position.y = floor_y
		craft.set("approach_base", world.base)
		craft.linear_velocity = -craft.global_transform.basis.z * entry
		craft.gear_down = true
		craft.gear_anim = 1.0
		craft.flaps = 1.0
	craft.auto = what
	craft.add_to_group("hittable")
	world._reset_interp.call_deferred(craft)
	traffic.append(craft)
	if world.admin.following:
		follow_traffic(true)
	Sim.report("%s called in: %s" % [String(craft.spec["name"]), what], Sim.Ev.INFO)

## Watch the traffic, from whatever the player happens to be crewing.
##
## Setting the chase camera's subject is not enough on its own. A player on a
## ship or in a tank is looking through *that* vehicle's camera, so the aircraft
## camera can be pointed at a landing aeroplane all it likes and the view never
## moves — which reads as the traffic not flying at all, rather than as the
## camera being somewhere else.
func follow_traffic(on: bool) -> void:
	if not is_instance_valid(world.cam):
		return
	if on:
		var subject: Node3D = null
		for t in traffic:
			if is_instance_valid(t):
				subject = t
				break
		if subject == null:
			world.admin.following = false
			Sim.report("nothing in the circuit to follow", Sim.Ev.BAD)
			return
		world.cam.subject = subject as Aircraft
		world.cam.mode = ChaseCamera.Mode.CHASE
		world.cam.current = true          # take the view off the ship or the tank
		Sim.report("following %s" % subject.name, Sim.Ev.INFO)
		return
	world.cam.subject = world.player if is_instance_valid(world.player) else null
	# and give it back to whatever the player is actually riding
	if is_instance_valid(world.ship) and world.ship.occupied:
		world.ship.cam.current = true
	elif is_instance_valid(world.tank) and is_instance_valid(world.tank.cam):
		world.tank.cam.current = true
	else:
		world.cam.current = true
