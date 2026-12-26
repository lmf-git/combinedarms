class_name NetSurvival
extends Node
## Survival over the network: who each player is, what he is carrying and
## where he left off; the loot; what has been built; and, on a server that is
## one piece of a bigger world, handing players to the next.
##
## The host -- a dedicated server, or whoever pressed HOST -- keeps it all.
## A player says who he is when he joins (`hello`, his identity token), is
## told where he was (`net_surv_restore`), and reports how he is getting on
## every few seconds (`push`), which the host checks over and keeps. Loot is
## the host's: a client is told what lies near him, and asks for a thing
## before it is his (`ask_loot`), so two men cannot both pick up the one rifle.
## Builds the same: asked for, numbered by the host, and sent to whoever is
## near enough to see them.
##
## What each player is sent is what is near him (`interest`), which is what
## lets a server carry more than a handful.
##
## A child of `NetLink` (as "Survival"), so its RPCs have the same path on
## every peer.

var link: NetLink
# ---- the host
## Peer -> identity token.
var tokens: Dictionary = {}
## Token -> the player as last reported (`ZombieLand.record`).
var recs: Dictionary = {}
## Token -> [where, when (msec)], for how fast he has been moving.
var _last_at: Dictionary = {}
## Peer -> {loot id: true}, {piece id: true}: what each has been told of.
var known_loot: Dictionary = {}
var known_build: Dictionary = {}
## Peer -> true once handed to another shard.
var _handed: Dictionary = {}
var _tick_t := 0.0
var _save_t := 30.0
# ---- a client
## Loot id -> the picture of it here.
var loot_nodes: Dictionary = {}

## How far loot is sent, and how far off it is let go of again.
const LOOT_R := 260.0
const LOOT_FORGET := 420.0
## How far builds are sent when nothing smaller is set (`ServerConfig`).
const BUILD_R := 1500.0
## How far outside his shard a man goes before he is handed over: not on the
## line, or he would be passed back and forth walking along it.
const HAND_MARGIN := 40.0

func _init(l: NetLink) -> void:
	link = l
	name = "Survival"

func land() -> ZombieLand:
	if link.world == null:
		return null
	var zl: Variant = link.world.get("zombie_land")
	return zl as ZombieLand if is_instance_valid(zl) else null

func _build_r() -> float:
	return link.interest_r if link.interest_r > 0.0 else BUILD_R

## Where peer `id` is, as this host knows it: his picture, or what he last said.
func peer_pos(id: int) -> Vector3:
	var p: Vector3 = link.peer_pos(id)
	if p != Vector3.INF:
		return p
	var tok: String = tokens.get(id, "")
	if recs.has(tok) and (recs[tok] as Dictionary).has("pos"):
		return SurvivalSave.unvec(recs[tok]["pos"])
	return Vector3.INF

# ------------------------------------------------------------------ who
func hello() -> void:
	if link.active and not link.is_host:
		rpc_id(1, "net_surv_hello", SurvivalSave.my_token(), link.my_name)

@rpc("any_peer", "call_remote", "reliable")
func net_surv_hello(token: String, nm: String) -> void:
	if not link.is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	token = SurvivalSave.clean(token)
	if token.length() < 16:
		return
	# the same man twice: the older connection is let go
	for pid in tokens.keys():
		if tokens[pid] == token and int(pid) != sender:
			_drop_peer(int(pid))
	tokens[sender] = token
	var rec: Dictionary = recs.get(token, {})
	if rec.is_empty():
		rec = SurvivalSave.load_player(token)
	rec["name"] = nm.substr(0, 32)
	recs[token] = rec
	_last_at.erase(token)
	known_loot[sender] = {}
	known_build[sender] = {}
	_handed.erase(sender)
	_log("%s (%d) is %s" % [nm, sender, "back" if rec.has("pos") else "new"])
	rpc_id(sender, "net_surv_restore", rec)

@rpc("authority", "call_remote", "reliable")
func net_surv_restore(rec: Dictionary) -> void:
	var zl := land()
	if zl != null:
		zl.restore_from_server(rec)

## This man, as he is now: to the host every few seconds (`ZombieLand`).
func push(rec: Dictionary) -> void:
	if link.active and not link.is_host:
		rpc_id(1, "net_surv_state", rec)

@rpc("any_peer", "call_remote", "reliable")
func net_surv_state(rec: Dictionary) -> void:
	if not link.is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	var token: String = tokens.get(sender, "")
	if token == "":
		return
	recs[token] = _sane(token, rec, recs.get(token, {}))

## What a client says about himself, checked: a kit this game can carry,
## no more health than a man has, no more rounds than he could be carrying,
## and no further moved than anything here goes in the time.
func _sane(token: String, rec: Dictionary, was: Dictionary) -> Dictionary:
	var zl := land()
	var out: Dictionary = rec.duplicate(true)
	out["name"] = String(was.get("name", rec.get("name", "")))
	if zl == null or not zl._kit_ok(out.get("kit")):
		out["kit"] = was.get("kit", {})
	else:
		var k: Dictionary = out["kit"]
		k["health"] = clampf(float(k.get("health", 100.0)), 0.0, 100.0)
		for i in Firearm.KIT.size():
			var g: Dictionary = Firearm.KIT[i]
			var cap: int = int(g.get("mag", 30)) * 14 + int(g.get("spare", 0)) * 4
			k["rounds"][i] = clampi(int(k["rounds"][i]), 0, int(g.get("mag", 30)) + 1)
			k["spare"][i] = clampi(int(k["spare"][i]), 0, cap)
		if (k["slots"] as Array).size() > 3:
			k["slots"] = (k["slots"] as Array).slice(0, 3)
		k["slot"] = clampi(int(k["slot"]), 0, (k["slots"] as Array).size() - 1)
	for key in ["kills", "deaths", "lives"]:
		out[key] = maxi(int(rec.get(key, 0)), 0)
	if rec.has("pos"):
		var at: Vector3 = SurvivalSave.unvec(rec["pos"])
		var now := Time.get_ticks_msec()
		var last: Array = _last_at.get(token, [])
		if not last.is_empty():
			var dt: float = maxf(float(now - int(last[1])) * 0.001, 0.05)
			# a car flat out, with room for a packet late
			if (at - (last[0] as Vector3)).length() > 90.0 * dt + 40.0:
				_log("%s moved %.0f m in %.1f s: kept where he was" % [
					out["name"], (at - (last[0] as Vector3)).length(), dt])
				out["pos"] = SurvivalSave.vec(last[0])
				return out
		_last_at[token] = [at, now]
	return out

## Peer `peer` killed one of the dead here: his machine counts it.
func credit_kill(peer: int, victim: String, head: bool) -> void:
	if link.active and link.is_host and multiplayer.get_peers().has(peer):
		rpc_id(peer, "net_surv_kill", victim, head)

@rpc("authority", "call_remote", "reliable")
func net_surv_kill(victim: String, head: bool) -> void:
	var zl := land()
	if zl != null:
		zl.kills += 1
		Sim.kill("YOU", 0, victim, 1, "", head)

func peer_left(id: int) -> void:
	var token: String = tokens.get(id, "")
	if token != "" and recs.has(token):
		SurvivalSave.save_player(token, recs[token])
		recs.erase(token)
	tokens.erase(id)
	known_loot.erase(id)
	known_build.erase(id)
	_handed.erase(id)

func _drop_peer(id: int) -> void:
	peer_left(id)
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp != null:
		mp.disconnect_peer(id)

## Everybody the host has, written down; and the world.
func save_all() -> void:
	if not link.is_host:
		return
	for pid in tokens:
		var t: String = tokens[pid]
		if recs.has(t):
			SurvivalSave.save_player(t, recs[t])
	var zl := land()
	if zl != null:
		zl.save_now()

## The game is closing: what there is to keep is kept.
func on_shutdown() -> void:
	var zl := land()
	if zl == null:
		return
	if link.active and link.is_host:
		save_all()
	else:
		zl.save_now()

## Let go of what came from a host this client has left.
func clear_client() -> void:
	for id in loot_nodes:
		if is_instance_valid(loot_nodes[id]):
			(loot_nodes[id] as Node).queue_free()
	loot_nodes.clear()

# ------------------------------------------------------------------ loot
func ask_loot(id: int) -> void:
	rpc_id(1, "net_loot_ask", id)

@rpc("any_peer", "call_remote", "reliable")
func net_loot_ask(id: int) -> void:
	if not link.is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	var zl := land()
	if zl == null:
		return
	var it: Variant = zl.loot.items.get(id)
	var at := peer_pos(sender)
	if it == null or (at != Vector3.INF and at.distance_to((it as Dictionary)["at"]) > 7.0):
		rpc_id(sender, "net_loot_gone", PackedInt32Array([id]))
		(known_loot.get(sender, {}) as Dictionary).erase(id)
		return
	(known_loot.get(sender, {}) as Dictionary).erase(id)
	_taking = sender
	zl.loot.taken(id)
	_taking = 0
	rpc_id(sender, "net_loot_grant", id)

## The peer a thing is being given to, who is not told it has gone.
var _taking := 0

## Loot `id` is gone: everybody who was told of it is told.
func loot_gone(id: int) -> void:
	for pid in known_loot:
		if int(pid) == _taking:
			continue
		var kl: Dictionary = known_loot[pid]
		if kl.has(id):
			kl.erase(id)
			rpc_id(int(pid), "net_loot_gone", PackedInt32Array([id]))

@rpc("authority", "call_remote", "reliable")
func net_loot_add(ids: PackedInt32Array, whats: PackedStringArray, pos: PackedVector3Array,
		rounds: PackedInt32Array) -> void:
	if link.world == null or land() == null:
		return
	for i in ids.size():
		if is_instance_valid(loot_nodes.get(ids[i])):
			continue
		loot_nodes[ids[i]] = ZombieLoot.make(link.world, ids[i], whats[i], pos[i], rounds[i])

@rpc("authority", "call_remote", "reliable")
func net_loot_gone(ids: PackedInt32Array) -> void:
	for id in ids:
		var n: Variant = loot_nodes.get(id)
		loot_nodes.erase(id)
		if is_instance_valid(n) and not (n as Node).has_meta("granted"):
			(n as Node).queue_free()

@rpc("authority", "call_remote", "reliable")
func net_loot_grant(id: int) -> void:
	var n: Variant = loot_nodes.get(id)
	loot_nodes.erase(id)
	var w: Variant = link.world.get("walker") if link.world != null else null
	if not is_instance_valid(n) or not is_instance_valid(w) or (w as Walker).dead:
		return
	(n as Node).set_meta("granted", true)
	(w as Walker)._take(n as Node3D)

# ------------------------------------------------------------------ builds
func ask_build(k: String, p: Vector3, yaw: float, m: int, c: int, v: int) -> void:
	rpc_id(1, "net_build_ask", k, p, yaw, m, c, v)

@rpc("any_peer", "call_remote", "reliable")
func net_build_ask(k: String, p: Vector3, yaw: float, m: int, c: int, v: int) -> void:
	if not link.is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	var zl := land()
	var token: String = tokens.get(sender, "")
	if zl == null or token == "":
		return
	var why := ""
	var at := peer_pos(sender)
	var tag := Builds.owner_tag(token)
	if at != Vector3.INF and Vector2(at.x - p.x, at.z - p.z).length() > Builds.REACH + 4.0:
		why = "too far away"
	elif m < 0 or m >= BuildCatalog.MATERIALS.size():
		why = "no such material"
	elif ServerConfig.build_limit > 0 and zl.builds.count_of(tag) >= ServerConfig.build_limit:
		why = "you have built as much as you may"
	else:
		why = zl.builds.why_not(k, p, yaw)
	if why != "":
		rpc_id(sender, "net_surv_say", "can't build: " + why)
		return
	var r := {"id": zl.builds.next_id, "k": k, "p": p, "yaw": yaw, "m": m, "c": c, "v": v, "o": tag}
	zl.builds.next_id += 1
	if not zl.builds.place(r):
		rpc_id(sender, "net_surv_say", "can't build: it would not stand there")
		return
	builds_added([int(r["id"])])

func ask_unbuild(id: int) -> void:
	rpc_id(1, "net_unbuild_ask", id)

@rpc("any_peer", "call_remote", "reliable")
func net_unbuild_ask(id: int) -> void:
	if not link.is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	var zl := land()
	var token: String = tokens.get(sender, "")
	if zl == null or token == "" or not zl.builds.recs.has(id):
		return
	if String(zl.builds.recs[id].get("o", "")) != Builds.owner_tag(token) and not _admin(sender):
		rpc_id(sender, "net_surv_say", "that is not yours to take down")
		return
	zl.builds.remove(id, true)
	builds_gone(PackedInt32Array([id]))

## New pieces: to everybody near enough, now (the builder above all).
func builds_added(ids: Array) -> void:
	var zl := land()
	if zl == null:
		return
	for pid in multiplayer.get_peers():
		var at := peer_pos(pid)
		var kb: Dictionary = known_build.get(pid, {})
		known_build[pid] = kb
		var out: Array = []
		for id in ids:
			var r: Variant = zl.builds.recs.get(id)
			if r == null:
				continue
			var p: Vector3 = (r as Dictionary)["p"]
			if at == Vector3.INF or Vector2(at.x - p.x, at.z - p.z).length() <= _build_r():
				kb[id] = true
				out.append(Builds.pack(r))
		if not out.is_empty():
			rpc_id(pid, "net_build_add", out)

func builds_gone(ids: PackedInt32Array) -> void:
	for pid in known_build:
		var kb: Dictionary = known_build[pid]
		var out := PackedInt32Array()
		for id in ids:
			if kb.has(id):
				kb.erase(id)
				out.append(id)
		if not out.is_empty():
			rpc_id(int(pid), "net_build_gone", out, true)

@rpc("authority", "call_remote", "reliable")
func net_build_add(list: Array) -> void:
	var zl := land()
	if zl == null:
		return
	for d in list:
		if d is Dictionary:
			zl.builds.place(Builds.unpack(d))

@rpc("authority", "call_remote", "reliable")
func net_build_gone(ids: PackedInt32Array, dust: bool) -> void:
	var zl := land()
	if zl == null:
		return
	for id in ids:
		zl.builds.remove(id, dust)

@rpc("authority", "call_remote", "reliable")
func net_surv_say(text: String) -> void:
	Sim.report(text, Sim.Ev.INFO)

# ------------------------------------------------------------------ the host's round
func _process(delta: float) -> void:
	if not link.active or not link.is_host or land() == null:
		return
	_tick_t -= delta
	if _tick_t <= 0.0:
		_tick_t = 1.0
		for pid in multiplayer.get_peers():
			if not tokens.has(pid):
				continue
			var at := peer_pos(pid)
			if at == Vector3.INF:
				continue
			_interest_loot(pid, at)
			_interest_builds(pid, at)
			_shard_check(pid, at)
	_save_t -= delta
	if _save_t <= 0.0:
		_save_t = ServerConfig.autosave_sec if DedicatedServer.on else 30.0
		for pid in tokens:
			var t: String = tokens[pid]
			if recs.has(t):
				SurvivalSave.save_player(t, recs[t])

func _interest_loot(pid: int, at: Vector3) -> void:
	var loot: ZombieLoot = land().loot
	var kl: Dictionary = known_loot.get(pid, {})
	known_loot[pid] = kl
	var ids := PackedInt32Array()
	var whats := PackedStringArray()
	var pos := PackedVector3Array()
	var rounds := PackedInt32Array()
	for k in loot.towns:
		var trec: Dictionary = loot.towns[k]
		var c: Vector2 = trec["c"]
		if Vector2(at.x - c.x, at.z - c.y).length() > LOOT_R + float(trec.get("r", TownSet.HALF)) + 40.0:
			continue
		for id in trec["ids"]:
			if kl.has(id) or not loot.items.has(id):
				continue
			var it: Dictionary = loot.items[id]
			if (it["at"] as Vector3).distance_to(at) > LOOT_R:
				continue
			kl[id] = true
			ids.append(int(id))
			whats.append(String(it["what"]))
			pos.append(it["at"])
			rounds.append(int(it["rounds"]))
			if ids.size() >= 200:
				break
	if not ids.is_empty():
		rpc_id(pid, "net_loot_add", ids, whats, pos, rounds)
	var gone := PackedInt32Array()
	for id in kl.keys():
		var it2: Variant = loot.items.get(id)
		if it2 == null or ((it2 as Dictionary)["at"] as Vector3).distance_to(at) > LOOT_FORGET:
			kl.erase(id)
			gone.append(int(id))
	if not gone.is_empty():
		rpc_id(pid, "net_loot_gone", gone)

func _interest_builds(pid: int, at: Vector3) -> void:
	var builds: Builds = land().builds
	var kb: Dictionary = known_build.get(pid, {})
	known_build[pid] = kb
	var out: Array = []
	for id in builds.ids_near(at, _build_r()):
		if kb.has(id):
			continue
		kb[id] = true
		out.append(Builds.pack(builds.recs[id]))
		if out.size() >= 300:
			break
	if not out.is_empty():
		rpc_id(pid, "net_build_add", out)
	var far := PackedInt32Array()
	for id in kb.keys():
		var r: Variant = builds.recs.get(id)
		if r == null:
			kb.erase(id)
			continue
		var p: Vector3 = (r as Dictionary)["p"]
		if Vector2(at.x - p.x, at.z - p.z).length() > _build_r() + 300.0:
			kb.erase(id)
			far.append(int(id))
	if not far.is_empty():
		rpc_id(pid, "net_build_gone", far, false)

# ------------------------------------------------------------------ shards
## Out of this server's piece of the world and into a neighbour's: his record
## goes into the shared save, and he is told to go there (`net_transfer`).
func _shard_check(pid: int, at: Vector3) -> void:
	if not DedicatedServer.on or ServerConfig.region.size == Vector2.ZERO or _handed.has(pid):
		return
	if ServerConfig.region.grow(HAND_MARGIN).has_point(Vector2(at.x, at.z)):
		return
	var n: Dictionary = ServerConfig.neighbour_at(at)
	if n.is_empty():
		return
	var token: String = tokens.get(pid, "")
	if recs.has(token):
		SurvivalSave.save_player(token, recs[token])
	_handed[pid] = true
	_log("handing %s to shard %s at %s" % [link.name_of(pid), n["id"], n["address"]])
	rpc_id(pid, "net_transfer", String(n["address"]), String(n["id"]))

@rpc("authority", "call_remote", "reliable")
func net_transfer(address: String, shard: String) -> void:
	if link.world == null:
		return
	Sim.report("crossing into %s — reconnecting" % shard, Sim.Ev.INFO)
	_go.call_deferred(address)

func _go(address: String) -> void:
	var jet := String(Sim.selected_jet)
	link.leave()
	link.world.session.join_game(jet, address)

# ------------------------------------------------------------------ admin
## A chat line starting with "/": a command for the host, not a message.
## Returns whether it was taken as one.
func command(text: String) -> bool:
	if not text.begins_with("/"):
		return false
	if link.is_host:
		_run(1, text)
	else:
		rpc_id(1, "net_surv_cmd", text)
	return true

@rpc("any_peer", "call_remote", "reliable")
func net_surv_cmd(text: String) -> void:
	if link.is_host:
		_run(multiplayer.get_remote_sender_id(), text)

func _admin(pid: int) -> bool:
	if pid == 1 or pid == 0:
		return true
	return ServerConfig.admins.has(String(tokens.get(pid, "")))

func _reply(pid: int, text: String) -> void:
	if pid <= 1:
		Sim.report(text, Sim.Ev.INFO)
		_log(text)
	else:
		rpc_id(pid, "net_surv_say", text)

func _run(pid: int, text: String) -> void:
	var bits := text.strip_edges().split(" ", false)
	var cmd := String(bits[0]).to_lower() if bits.size() > 0 else ""
	match cmd:
		"/players":
			var names: PackedStringArray = []
			for p in tokens:
				names.append(link.name_of(int(p)))
			_reply(pid, "%d on: %s" % [names.size(), ", ".join(names)])
			return
		"/help":
			_reply(pid, "/players, /mytag — admins: /save, /wipe, /kick NAME")
			return
		"/mytag":
			_reply(pid, "your builder tag: %s" % Builds.owner_tag(String(tokens.get(pid, SurvivalSave.my_token()))))
			return
	if not _admin(pid):
		_reply(pid, "%s is for the server's admins" % cmd)
		return
	match cmd:
		"/save":
			save_all()
			_reply(pid, "saved")
		"/wipe":
			wipe_everything()
			_reply(pid, "every saved player and the whole world cleared")
		"/kick":
			var who := " ".join(bits.slice(1)).to_upper()
			for p in tokens.keys():
				if link.name_of(int(p)).to_upper() == who:
					_drop_peer(int(p))
					_reply(pid, "kicked %s" % who)
					return
			_reply(pid, "nobody called %s" % who)
		_:
			_reply(pid, "no command %s (/help)" % cmd)

## Every save this host has, gone, and the world with them: the builds come
## down, the loot and the dead start over, and every player starts again on
## the road.
func wipe_everything() -> void:
	var dir := SurvivalSave.dir
	SurvivalSave.wipe_dir(SurvivalSave._abs(dir))
	SurvivalSave.use_dir(dir)
	recs.clear()
	_last_at.clear()
	for pid in known_loot:
		known_loot[pid] = {}
	for pid in known_build:
		known_build[pid] = {}
	var zl := land()
	if zl != null:
		zl.wipe_world()
		zl.save_now()
	if link.active and link.is_host:
		rpc("net_surv_wiped")

@rpc("authority", "call_remote", "reliable")
func net_surv_wiped() -> void:
	clear_client()
	var zl := land()
	if zl != null:
		zl.wipe_world()
	Sim.report("the server's world was cleared — starting again", Sim.Ev.BAD)

static func _log(text: String) -> void:
	if DedicatedServer.on:
		print("[server %s] %s" % [Time.get_time_string_from_system(), text])
