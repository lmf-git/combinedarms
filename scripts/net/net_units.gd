class_name NetUnits
extends Node
## The host's units over the network.
##
## What the host simulates on the ground and is not a sector's garrison: the
## men of a street fight, the armour that drives about in it, and a strike's
## columns and shipping. Keyed by a number the host hands out the first time it
## publishes each one; a client builds a picture of each from the roster and
## moves it from the state packets. Every hit a client lands on a picture goes
## back to the host, which decides, and the death comes back in the next packet.
##
## A child of `NetLink` (as "Units"), so its RPCs have the same path on every
## peer.

var link: NetLink
var by_key := {}                # key -> Node: the host's real ones, a client's pictures
var _seen := {}                 # host: keys every client has been told about
var _fate := {}                 # host: key -> 2 head shot, 1 killed
var _shots := {}                # client: key -> last shot count seen
var _seq := 0
## Host: the peer whose reported hit is being applied, so a kill it makes is
## credited to the man who made it.
var crediting := 0
## Main-gun and machine-gun rounds drawn for vehicle pictures, for the harness.
var vehicle_rounds_drawn := Vector2i.ZERO

func _init(l: NetLink) -> void:
	link = l
	name = "Units"

## Let go of everything: a client's pictures are freed, the host's units are
## only forgotten (they are the match's, and the sweep has them).
func clear(free_pictures: bool) -> void:
	if free_pictures:
		for k in by_key:
			if is_instance_valid(by_key[k]):
				(by_key[k] as Node).queue_free()
	by_key.clear()
	_seen.clear()
	_fate.clear()
	_shots.clear()

## Host: describe every unit again, to a client that has thrown its pictures away.
func resend() -> void:
	_seen.clear()
	_seen_by.clear()

## Host, with an interest radius (`NetLink.interest_r`): peer -> {key: true},
## the units each one has been told of.
var _seen_by := {}

func peer_left(id: int) -> void:
	_seen_by.erase(id)

func _key(n: Node) -> int:
	if not n.has_meta("net_unit"):
		_seq += 1
		n.set_meta("net_unit", _seq)
		if n is Soldier:
			var key := _seq
			(n as Soldier).died.connect(func(_w, _k, head) -> void:
				_fate[key] = 2 if head else 1)
	return int(n.get_meta("net_unit"))

func _kind(n: Node) -> String:
	if n is Zombie:
		return "zombie:%d:%d" % [int(n.get_meta("look_seed", 0)), 1 if (n as Zombie).runner else 0]
	if n is Soldier:
		return "man:%s:%s" % [(n as Soldier).kit, (n as Soldier).launcher]
	if n is Tank:
		return "tank:%s" % (n as Tank).kind
	if n is Ship:
		return "ship:%s" % (n as Ship).kind
	return ""

func _host_units() -> Array:
	var world := link.world
	var out: Array = []
	var fight = world.get("cqb")
	if fight != null and is_instance_valid(fight):
		for s in fight.soldiers:
			if is_instance_valid(s) and (s as Soldier).alive:
				out.append(s)
	# the dead, in survival: the host runs them round everyone
	var zl = world.get("zombie_land")
	if zl != null and is_instance_valid(zl):
		for z in zl.zombies:
			if is_instance_valid(z) and (z as Soldier).alive and not (z as Soldier).ghost:
				out.append(z)
	for v in world.get_tree().get_nodes_in_group("vehicles"):
		var t := v as Tank
		if t == null or not is_instance_valid(t) or t.is_in_group("remote") \
				or t.has_meta("net_id") or t.has_meta("zone_asset") \
				or t == world.get("tank"):
			continue
		# (one whose driver has been killed has no use for `ai` any more, and is still there: it went
		# from every other screen as he died)
		if t.ai or t.has_meta("strike") or (t.crew_dead and t.has_meta("net_unit")):
			out.append(t)
	for s2 in world.get_tree().get_nodes_in_group("ships"):
		if is_instance_valid(s2) and s2 is Ship and s2.has_meta("strike") \
				and (s2 as Ship).fleet_idx < 0:
			out.append(s2)
	return out

## Host side, ten times a second: units that have gone, units that are new,
## and the state of all of them.
func publish() -> void:
	if link.interest_r > 0.0:
		_publish_near()
		return
	var now := {}
	for n in _host_units():
		now[_key(n)] = n
	var gone := PackedInt32Array()
	var how := PackedByteArray()
	for key in _seen.keys():
		if not now.has(key):
			gone.append(key)
			how.append(int(_fate.get(key, 0)))
			_seen.erase(key)
			_fate.erase(key)
			by_key.erase(key)
	if gone.size() > 0:
		rpc("net_units_gone", gone, how)
	var nk := PackedInt32Array()
	var nkind := PackedStringArray()
	var nteam := PackedInt32Array()
	var nname := PackedStringArray()
	var keys := PackedInt32Array()
	var pos := PackedVector3Array()
	var ang := PackedFloat32Array()
	var flags := PackedByteArray()
	var fire := PackedInt32Array()
	for key in now:
		var n: Node3D = now[key]
		by_key[key] = n
		link.launches.watch(n)
		if not _seen.has(key):
			_seen[key] = true
			nk.append(key)
			nkind.append(_kind(n))
			nteam.append(int(n.get("team")))
			nname.append(String(n.get("callsign")) if n is Soldier else String(n.name))
		keys.append(key)
		pos.append(n.global_position)
		var st: Array = _state_of(n)
		ang.append_array([float(st[0]), float(st[1]), float(st[2])])
		flags.append(int(st[3]))
		fire.append(int(st[4]))
	if nk.size() > 0:
		rpc("net_units_roster", nk, nkind, nteam, nname)
	if keys.size() > 0:
		rpc("net_units", keys, pos, ang, flags, fire)

@rpc("authority", "call_remote", "reliable")
func net_units_roster(keys: PackedInt32Array, kinds: PackedStringArray,
		teams: PackedInt32Array, names: PackedStringArray) -> void:
	var world := link.world
	if link.is_host or world == null:
		return
	for i in keys.size():
		var key := keys[i]
		if by_key.has(key) and is_instance_valid(by_key[key]):
			continue
		var bits := kinds[i].split(":")
		var n: Node3D = null
		match bits[0]:
			"zombie":
				var zl = world.get("zombie_land")
				if zl == null or not is_instance_valid(zl):
					continue
				var z := Zombie.new()
				z.dress(Zombie.roll(int(bits[1]) if bits.size() > 1 else 0))
				z.runner = bits.size() > 2 and bits[2] == "1"
				z.team = 1
				z.callsign = names[i]
				z.name = "%s %d" % [names[i], key]
				z.ghost = true
				(zl as ZombieLand).adopt_ghost(z)
				n = z
			"man":
				var s := Soldier.new()
				s.team = link.lt(teams[i])
				s.kit = bits[1] if bits.size() > 1 else "carbine"
				s.launcher = bits[2] if bits.size() > 2 else ""
				s.callsign = names[i]
				s.name = names[i]
				s.ghost = true
				var fight = world.get("cqb")
				if fight != null and is_instance_valid(fight):
					s.arena = fight
					fight.add_child(s)
					fight.adopt_ghost(s)
				else:
					world.add_child(s)
				n = s
			"tank":
				var t := Tank.new()
				t.setup(link.lt(teams[i]), bits[1] if bits.size() > 1 else "m1a2")
				t.name = names[i]
				t.make_picture()
				world.add_child(t)
				n = t
			"ship":
				var sh := Ship.new()
				sh.setup(bits[1] if bits.size() > 1 else "cargo", link.lt(teams[i]))
				sh.name = names[i]
				sh.ghost = true
				sh.set_meta("strike", true)
				world.add_child(sh)
				n = sh
		if n == null:
			continue
		n.set_meta("net_unit", key)
		n.set_meta("t_rx", 0)
		n.visible = false
		by_key[key] = n

@rpc("authority", "call_remote", "unreliable_ordered")
func net_units(keys: PackedInt32Array, pos: PackedVector3Array, ang: PackedFloat32Array,
		flags: PackedByteArray, fire := PackedInt32Array()) -> void:
	if link.is_host or link.world == null:
		return
	for i in keys.size():
		var u := NetLink.live(by_key, keys[i]) as Node3D
		if u == null:
			continue
		var first: bool = int(u.get_meta("t_rx", 0)) == 0
		u.set_meta("t_rx", Time.get_ticks_msec())
		u.set_meta("target_pos", pos[i])
		if first:
			u.global_position = pos[i]
			u.visible = true
		var a0: float = ang[i * 3]
		var a1: float = ang[i * 3 + 1]
		var a2: float = ang[i * 3 + 2]
		var f: int = flags[i]
		if u is Soldier:
			var s := u as Soldier
			s.set_meta("net_yaw", a0)
			s.pitch = a1
			s.ghost_flags(f)
			var shots := int(a2)
			var was: int = int(_shots.get(keys[i], shots))
			_shots[keys[i]] = shots
			if i < fire.size() and fire[i] > 0:
				s.ghost_hands(fire[i] - 1)
			if shots != was and not first:
				s.ghost_shot()
		elif u is Tank:
			var t := u as Tank
			t.set_meta("target_rot", Quaternion(Vector3.UP, a0))
			t.turret_yaw = a1
			t.turret_pitch = a2
			if (f & 1) == 0 and t.alive:
				t.apply_damage(1.0e6)
			else:
				t.net_state(float(f >> 2) / 63.0, (f & 2) != 0)
				if i < fire.size():
					_vehicle_shots(keys[i], t, fire[i], first)
		elif u is Ship:
			var sh := u as Ship
			sh.net_apply(pos[i], a0, a1, 0.0, 0.0, 0.0,
				(f & 1) | ((f & 2)) | (int(clampf(a2, 0.0, 1.0) * 255.0) << 8))

@rpc("authority", "call_remote", "reliable")
func net_units_gone(keys: PackedInt32Array, how: PackedByteArray) -> void:
	if link.is_host or link.world == null:
		return
	for i in keys.size():
		var n := NetLink.live(by_key, keys[i])
		by_key.erase(keys[i])
		_shots.erase(keys[i])
		if n == null:
			continue
		if n is Soldier and how[i] > 0:
			(n as Soldier).ghost_die(how[i] == 2)
		else:
			n.queue_free()

## What a vehicle picture has fired since the last packet, drawn. A packet
## comes ten times a second and a machine gun fires about as often, so a few
## rounds can be owed at once; more than that is a packet lost, and is not
## made up all at once.
func _vehicle_shots(key: int, t: Tank, packed: int, first: bool) -> void:
	var main := packed & 0xFFFF
	var coax := (packed >> 16) & 0x7FFF
	var was: Variant = _shots.get(key)
	_shots[key] = Vector2i(main, coax)
	if first or was == null or not (was is Vector2i):
		return
	var dm: int = (main - (was as Vector2i).x) & 0xFFFF
	var dc: int = (coax - (was as Vector2i).y) & 0x7FFF
	for i in mini(dm, 2):
		t.ghost_fire(link.world, true)
		vehicle_rounds_drawn.x += 1
	for i in mini(dc, 3):
		t.ghost_fire(link.world, false)
		vehicle_rounds_drawn.y += 1

## Client side, every physics tick: each picture eased onto where it was said
## to be.
func tick(delta: float) -> void:
	if link.is_host:
		return
	var k: float = clampf(delta * 10.0, 0.0, 1.0)
	for key in by_key:
		var u := NetLink.live(by_key, key) as Node3D
		if u == null or not u.has_meta("target_pos") or u is Ship:
			continue
		var want: Vector3 = u.get_meta("target_pos")
		if u is Tank:
			var rot: Quaternion = u.get_meta("target_rot", Quaternion.IDENTITY)
			u.global_transform = Transform3D(Basis(
				u.global_transform.basis.get_rotation_quaternion().slerp(rot, k)),
				u.global_position.lerp(want, k))
		# a man is moved by his own `_process`, so his legs see the step

## A client hit one of the host's units.
## (`seat`: one of a vehicle's crew, through the glass; less than nothing of `amount` is a repair tool)
func report_hit(n: Node, amount: float, cause: String, head := false, seat := -1) -> void:
	if not link.active or not n.has_meta("net_unit"):
		return
	rpc_id(1, "net_unit_hit", int(n.get_meta("net_unit")), amount, cause, head, seat)

@rpc("any_peer", "call_remote", "reliable")
func net_unit_hit(key: int, amount: float, cause: String, head: bool, seat := -1) -> void:
	if not link.is_host or link.world == null:
		return
	var n := NetLink.live(by_key, key)
	if n == null:
		return
	var sender := multiplayer.get_remote_sender_id()
	var from: Node = null
	for m in link.world.get_tree().get_nodes_in_group("net_men"):
		if is_instance_valid(m) and int(m.peer) == sender:
			from = m
	if from == null:
		from = NetLink.live(link.veh_ghosts, sender)
	var was_cause := KillFeed.cause
	KillFeed.cause = cause
	crediting = sender
	if n is Soldier:
		(n as Soldier)._last_head = head
		(n as Soldier).take_hit(amount, from)
	elif n is Tank:
		var t := n as Tank
		if amount < 0.0:
			t.mend(-amount)
		elif seat >= 0:
			t.hit_crew(seat, t.global_position + Vector3(0.0, 1.2, 0.0), from)
		else:
			t.take_hit(amount, from)
	elif n is Ship:
		(n as Ship).take_hit(amount, null)
	crediting = 0
	KillFeed.cause = was_cause

## Host: a kill made by somebody on another machine, for his streaks and score.
## `worth`: what a vehicle brings him over and above a man.
func credit_kill(peer: int, victim: String, head: bool, worth := 0) -> void:
	if link.active and link.is_host and multiplayer.get_peers().has(peer):
		rpc_id(peer, "net_credit", victim, head, worth)

@rpc("authority", "call_remote", "reliable")
func net_credit(victim: String, head: bool, worth := 0) -> void:
	credited(victim, head, worth)

## This machine's player has made a kill that was counted somewhere else.
func credited(victim: String, head: bool, worth := 0) -> void:
	var fight = link.world.get("cqb") if link.world != null else null
	if fight != null and is_instance_valid(fight):
		fight.credit_kill(victim, head)
		fight.streaks.points += worth
	else:
		Sim.score += maxi(worth, 100)
		Sim.report("you got the %s" % victim, Sim.Ev.GOOD)

## One unit's state for the wire: [yaw-ish, pitch-ish, third, flags, fire] -- the last
## for a vehicle the rounds it has fired, main gun in the low half and machine gun in the
## high; for a man what is in his hands, one more than its place in `Firearm.KIT`.
func _state_of(n: Node3D) -> Array:
	if n is Soldier:
		var s := n as Soldier
		var hands: int = Firearm.index_of(String(s.body.gun["id"])) + 1 if s.body.has_gun() else 0
		return [s.yaw, s.pitch, float(s.shots % 256), s.net_flags(), hands]
	if n is Tank:
		var t := n as Tank
		# (whether it is in one piece, whether anybody is left to drive it, and its strength in 63rds)
		return [t.rotation.y, t.turret_yaw, t.turret_pitch,
			(1 if t.alive else 0) | (2 if t.crew_dead else 0)
				| (clampi(ceili(t.health / t.full_health() * 63.0), 0, 63) << 2),
			(t.shots_main & 0xFFFF) | ((t.shots_coax & 0x7FFF) << 16)]
	var sh := n as Ship
	return [sh.heading, sh.health, sh.sink_fraction() if sh.is_sinking() else 0.0,
		(1 if sh.alive else 0) | (2 if sh.is_sinking() else 0), 0]

## `publish`, peer by peer: each is told of the units near him, and told
## they have gone when they are dead or out of his reach. The dead round a
## man in one town are nothing to a man in the next.
func _publish_near() -> void:
	var now := {}
	for n in _host_units():
		var key := _key(n)
		now[key] = n
		by_key[key] = n
		link.launches.watch(n)
	# gone from the world: dead, or taken away
	var fate := {}
	for key in _seen.keys():
		if not now.has(key):
			fate[key] = int(_fate.get(key, 0))
			_seen.erase(key)
			_fate.erase(key)
			by_key.erase(key)
	var r: float = link.interest_r
	for pid in multiplayer.get_peers():
		var at: Vector3 = link.peer_pos(pid)
		if at == Vector3.INF and link.survival.recs.size() > 0:
			at = link.survival.peer_pos(pid)
		var seen: Dictionary = _seen_by.get(pid, {})
		_seen_by[pid] = seen
		var gone := PackedInt32Array()
		var how := PackedByteArray()
		for key in seen.keys():
			if fate.has(key):
				gone.append(int(key))
				how.append(int(fate[key]))
				seen.erase(key)
			elif not now.has(key) or (at != Vector3.INF
					and (now[key] as Node3D).global_position.distance_to(at) > r + 80.0):
				gone.append(int(key))
				how.append(0)
				seen.erase(key)
		if gone.size() > 0:
			rpc_id(pid, "net_units_gone", gone, how)
		var nk := PackedInt32Array()
		var nkind := PackedStringArray()
		var nteam := PackedInt32Array()
		var nname := PackedStringArray()
		var keys := PackedInt32Array()
		var pos := PackedVector3Array()
		var ang := PackedFloat32Array()
		var flags := PackedByteArray()
		var fire := PackedInt32Array()
		for key in now:
			var n: Node3D = now[key]
			if at != Vector3.INF and n.global_position.distance_to(at) > r:
				continue
			if not seen.has(key):
				seen[key] = true
				_seen[key] = true
				nk.append(key)
				nkind.append(_kind(n))
				nteam.append(int(n.get("team")))
				nname.append(String(n.get("callsign")) if n is Soldier else String(n.name))
			var st: Array = _state_of(n)
			keys.append(key)
			pos.append(n.global_position)
			ang.append_array([float(st[0]), float(st[1]), float(st[2])])
			flags.append(int(st[3]))
			fire.append(int(st[4]))
		if nk.size() > 0:
			rpc_id(pid, "net_units_roster", nk, nkind, nteam, nname)
		# a horde in one packet is more than one datagram, and an unreliable
		# packet in pieces is lost if any piece is: in handfuls
		var per := UNITS_PER_PACKET
		for i0 in range(0, keys.size(), per):
			var i1: int = mini(i0 + per, keys.size())
			rpc_id(pid, "net_units", keys.slice(i0, i1), pos.slice(i0, i1), ang.slice(i0 * 3, i1 * 3),
				flags.slice(i0, i1), fire.slice(i0, i1))

## Units' state in one packet at most: 33 bytes each, under the MTU.
const UNITS_PER_PACKET := 32
