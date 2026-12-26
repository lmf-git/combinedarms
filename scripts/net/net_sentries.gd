class_name NetSentries
extends Node
## Sentry turrets, the heavy machine guns men get on (`GunPost`), the dogs that are let
## loose (`AttackDog`) and the small drones (`Quadcopter`), on every machine.
##
## A sentry is put down by a player, and the machine he is on runs it: it
## picks its targets and fires the real rounds. It existed nowhere else -- on
## every other screen there was nothing on the street, and men fell to a gun
## that was not there. Each machine now sends its own sentries round a few
## times a second: where each stands, where it faces, how its gun is laid and
## how many rounds it has fired. Everyone else builds a picture of it that
## turns the same way and draws the same bursts, harmlessly (`SentryTurret.ghost`).
## A hit on a picture goes back to the machine whose sentry it is.
##
## A child of `NetLink` (as "Sentries"), so its RPCs have the same path on
## every peer. A client sends to the host, which passes it on.

var link: NetLink
## Pictures of other machines' sentries: "peer:key" -> SentryTurret, AttackDog or Quadcopter.
var pictures := {}
var _next_key := 1
var _acc := 0.0
const EVERY := 0.1
## A picture not heard of for this long is gone (its sentry was freed, or its
## owner left).
const LOST_MS := 2500

func _init(l: NetLink) -> void:
	link = l
	name = "Sentries"

## Our own sentries out to everyone, `EVERY` seconds apart.
func publish(delta: float) -> void:
	_acc += delta
	if _acc < EVERY:
		return
	_acc = 0.0
	var world := link.world
	if world == null:
		return
	var keys := PackedInt32Array()
	var pos := PackedVector3Array()
	var ang := PackedFloat32Array()
	var info := PackedInt32Array()
	for n in world.get_tree().get_nodes_in_group("sentries"):
		if not (n is SentryTurret or n is AttackDog or n is Quadcopter) or n.ghost or n.is_queued_for_deletion():
			continue
		if not n.has_meta("net_sentry"):
			n.set_meta("net_sentry", _next_key)
			_next_key += 1
		keys.append(int(n.get_meta("net_sentry")))
		pos.append((n as Node3D).global_position)
		var dg := n as AttackDog
		if dg != null:
			# (a dog: which way it is going, and how often it has bitten; bit 20 says that it is one)
			ang.append_array([dg.rotation.y, 0.0, 0.0])
			info.append(dg.bites | ((link.lt(dg.team) & 3) << 16) | ((1 if dg.alive else 0) << 18) | (1 << 20))
			continue
		var qc := n as Quadcopter
		if qc != null:
			# (a drone, bit 21: which way its camera looks and what is left in it; bit 22, that
			# nobody is looking through it)
			ang.append_array([qc.yaw, qc.pitch, qc.battery])
			info.append(((link.lt(qc.team) & 3) << 16) | ((1 if qc.alive else 0) << 18) | (1 << 21)
				| ((0 if qc.mine else 1) << 22))
			continue
		var st := n as SentryTurret
		ang.append(st.facing)
		ang.append(st._yaw)
		ang.append(st._pitch)
		# rounds fired in the low half, the side in bits 16-17, alive in 18,
		# and in 19 whether it is a manned gun (`GunPost`) rather than a sentry
		info.append(((st.belt - st.rounds) & 0xFFFF) | ((link.lt(st.team) & 3) << 16)
			| ((1 if st.alive else 0) << 18) | ((1 if st is GunPost else 0) << 19))
	_out(link.my_id, keys, pos, ang, info)
	_prune()

func _out(who: int, keys: PackedInt32Array, pos: PackedVector3Array, ang: PackedFloat32Array,
		info: PackedInt32Array, except := 0) -> void:
	if keys.is_empty():
		return
	if link.is_host:
		for pid in multiplayer.get_peers():
			if pid != except and pid != who:
				rpc_id(pid, "net_sentries", who, keys, pos, ang, info)
	else:
		rpc_id(1, "net_sentries", who, keys, pos, ang, info)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func net_sentries(who: int, keys: PackedInt32Array, pos: PackedVector3Array,
		ang: PackedFloat32Array, info: PackedInt32Array) -> void:
	if link.is_host:
		_out(who, keys, pos, ang, info, multiplayer.get_remote_sender_id())
	if who == link.my_id or link.world == null:
		return
	var now := Time.get_ticks_msec()
	for i in keys.size():
		var id := "%d:%d" % [who, keys[i]]
		var bits: int = info[i]
		if (bits >> 20) & 1 == 1:
			_dog(id, who, keys[i], pos[i], ang[i * 3], bits)
			continue
		if (bits >> 21) & 1 == 1:
			_quad(id, who, keys[i], pos[i], ang.slice(i * 3, i * 3 + 3), bits)
			continue
		var st := NetLink.live(pictures, id) as SentryTurret
		if st == null:
			if (bits >> 18) & 1 == 0:
				continue                    # dead before we ever saw it
			st = GunPost.new() if (bits >> 19) & 1 == 1 else SentryTurret.new()
			st.ghost = true
			st.team = link.lt((bits >> 16) & 3)
			st.facing = ang[i * 3]
			st.net_owner = who
			st.net_key = keys[i]
			st.net_shots = bits & 0xFFFF
			var fight = link.world.get("cqb")
			st.arena = fight if fight != null and is_instance_valid(fight) else null
			st.owner_node = NetLink.live(link.foot_ghosts, who)
			link.world.add_child(st)
			st.global_position = pos[i]
			pictures[id] = st
		st.set_meta("t_rx", now)
		st.global_position = pos[i]
		st.net_picture(ang[i * 3 + 1], ang[i * 3 + 2], bits & 0xFFFF, (bits >> 18) & 1 == 1)

func _dog(id: String, who: int, key: int, at: Vector3, yaw: float, bits: int) -> void:
	var up: bool = (bits >> 18) & 1 == 1
	var dg := NetLink.live(pictures, id) as AttackDog
	if dg == null:
		if not up:
			return
		dg = AttackDog.new()
		dg.ghost = true
		dg.team = link.lt((bits >> 16) & 3)
		dg.net_owner = who
		dg.net_key = key
		dg.bites = bits & 0xFFFF
		link.world.add_child(dg)
		dg.global_position = at
		pictures[id] = dg
	dg.set_meta("t_rx", Time.get_ticks_msec())
	dg.net_picture(at, yaw, bits & 0xFFFF, up)

func _quad(id: String, who: int, key: int, at: Vector3, ang: PackedFloat32Array, bits: int) -> void:
	var up: bool = (bits >> 18) & 1 == 1
	var qc := NetLink.live(pictures, id) as Quadcopter
	if qc == null:
		if not up:
			return
		qc = Quadcopter.new()
		qc.ghost = true
		qc.team = link.lt((bits >> 16) & 3)
		qc.net_owner = who
		qc.net_key = key
		qc.net_alone = (bits >> 22) & 1 == 1
		qc.owner_node = null if qc.net_alone else NetLink.live(link.foot_ghosts, who)
		var fight: Variant = link.world.get("cqb")
		qc.arena = fight if is_instance_valid(fight) else null
		link.world.add_child(qc)
		pictures[id] = qc
	qc.set_meta("t_rx", Time.get_ticks_msec())
	qc.net_picture(at, ang[0], ang[1], ang[2], up)

## A picture here (`st`: a sentry, a gun, a dog, a drone) was hit: the damage goes to the machine whose
## it is.
func report_hit(st: Node3D, amount: float) -> void:
	if not link.active:
		return
	if link.is_host:
		_hit_to(int(st.get("net_owner")), int(st.get("net_key")), amount)
	else:
		rpc_id(1, "net_sentry_hit", int(st.get("net_owner")), int(st.get("net_key")), amount)

func _hit_to(who: int, key: int, amount: float) -> void:
	if who == link.my_id:
		_take(key, amount)
	else:
		rpc_id(who, "net_sentry_hit", who, key, amount)

@rpc("any_peer", "call_remote", "reliable")
func net_sentry_hit(who: int, key: int, amount: float) -> void:
	if who != link.my_id:
		if link.is_host:
			_hit_to(who, key, amount)
		return
	_take(key, amount)

func _take(key: int, amount: float) -> void:
	if link.world == null:
		return
	for n in link.world.get_tree().get_nodes_in_group("sentries"):
		if int(n.get_meta("net_sentry", -1)) == key and not bool(n.get("ghost")):
			n.call("take_hit", amount, null)
			return

## Pictures whose sentry has not been heard of for a while: gone.
func _prune() -> void:
	var now := Time.get_ticks_msec()
	for id in pictures.keys():
		var st := NetLink.live(pictures, id) as Node3D
		if st == null:
			pictures.erase(id)
		elif now - int(st.get_meta("t_rx", now)) > LOST_MS:
			st.queue_free()
			pictures.erase(id)

## Everything drawn for other machines, gone: the session is over.
func clear() -> void:
	for id in pictures:
		var st := NetLink.live(pictures, id)
		if st != null:
			st.queue_free()
	pictures.clear()
