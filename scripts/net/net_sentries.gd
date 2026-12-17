class_name NetSentries
extends Node
## Sentry turrets, and the heavy machine guns men get on (`GunPost`), on every
## machine.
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
## Pictures of other machines' sentries: "peer:key" -> SentryTurret.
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
		var st := n as SentryTurret
		if st == null or not is_instance_valid(st) or st.ghost or st.is_queued_for_deletion():
			continue
		if not st.has_meta("net_sentry"):
			st.set_meta("net_sentry", _next_key)
			_next_key += 1
		keys.append(int(st.get_meta("net_sentry")))
		pos.append(st.global_position)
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
		var st := NetLink.live(pictures, id) as SentryTurret
		var bits: int = info[i]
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

## A picture here was hit: the damage goes to the machine whose sentry it is.
func report_hit(st: SentryTurret, amount: float) -> void:
	if not link.active:
		return
	if link.is_host:
		_hit_to(st.net_owner, st.net_key, amount)
	else:
		rpc_id(1, "net_sentry_hit", st.net_owner, st.net_key, amount)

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
		var st := n as SentryTurret
		if st != null and not st.ghost and int(st.get_meta("net_sentry", -1)) == key:
			st.take_hit(amount, null)
			return

## Pictures whose sentry has not been heard of for a while: gone.
func _prune() -> void:
	var now := Time.get_ticks_msec()
	for id in pictures.keys():
		var st := NetLink.live(pictures, id) as SentryTurret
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
