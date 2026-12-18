class_name ServerConfig
extends RefCounted
## What a dedicated server is told in `server/server.cfg`.
##
## Read once at boot. Every key has a default, so a missing file or a missing
## line is a server that runs as it would with nothing said. Anything given on
## the command line after `--` wins over the file (`--netport=`, `--savedir=`,
## `--shard=`).

static var name := "Combined Arms Survival"
static var port := 27015
static var max_players := 64
## The mode the server runs. Survival is the one with a world worth keeping.
static var mode := "zombies"
## Where the saves go. Empty: `server/saves`, beside this file.
static var save_dir := ""
static var autosave_sec := 60.0
## Ask the router to forward the port (UPnP): for a server at home, not one
## with an address of its own.
static var upnp := true
## Players whose identity token is in here may use the admin chat commands
## (`/wipe`, `/save`, `/kick`). Comma separated.
static var admins: PackedStringArray = PackedStringArray()
## Minutes before a town's looted buildings are stocked again.
static var loot_respawn_min := 45.0
## Most pieces one player may have standing at once.
static var build_limit := 600
## How far (metres) men, cars, the dead, loot and builds are sent to each
## player. 0 sends everything to everyone, as a listen host does.
static var interest_radius := 900.0
## The same for aircraft, which are seen from much further.
static var air_interest_radius := 14000.0

## This server's piece of the world (`Shards`): its id, and the region of the
## chart it owns, x0,z0,x1,z1 in metres. Empty: the whole world.
static var shard_id := "main"
static var region := Rect2()
## The other shards: [{id, address, region}]. A player who walks out of this
## shard's region into one of theirs is handed over to it.
static var neighbours: Array = []

## Where the file was read from, for the log.
static var loaded_from := ""

static func default_path() -> String:
	return ProjectSettings.globalize_path("res://server/server.cfg") \
		if OS.has_feature("editor") or not OS.has_feature("template") \
		else OS.get_executable_path().get_base_dir().path_join("server.cfg")

static func load_file(path := "") -> void:
	if path == "":
		path = default_path()
	var cf := ConfigFile.new()
	if cf.load(path) == OK:
		loaded_from = path
		name = String(cf.get_value("server", "name", name))
		port = int(cf.get_value("server", "port", port))
		max_players = clampi(int(cf.get_value("server", "max_players", max_players)), 1, 4095)
		mode = String(cf.get_value("server", "mode", mode))
		save_dir = String(cf.get_value("server", "save_dir", save_dir))
		autosave_sec = maxf(float(cf.get_value("server", "autosave_sec", autosave_sec)), 5.0)
		upnp = bool(cf.get_value("server", "upnp", upnp))
		var adm := String(cf.get_value("server", "admins", ""))
		admins = PackedStringArray()
		for a in adm.split(",", false):
			admins.append(a.strip_edges())
		loot_respawn_min = float(cf.get_value("survival", "loot_respawn_min", loot_respawn_min))
		build_limit = int(cf.get_value("survival", "build_limit", build_limit))
		interest_radius = float(cf.get_value("network", "interest_radius", interest_radius))
		air_interest_radius = float(cf.get_value("network", "air_interest_radius", air_interest_radius))
		shard_id = String(cf.get_value("shard", "id", shard_id))
		region = _rect(String(cf.get_value("shard", "region", "")))
		neighbours = []
		for n in cf.get_value("shard", "neighbours", []):
			# "id@address@x0,z0,x1,z1"
			var bits := String(n).split("@")
			if bits.size() == 3:
				neighbours.append({"id": bits[0], "address": bits[1], "region": _rect(bits[2])})
	# the command line, over the file
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--netport="):
			port = int(a.substr(10))
		elif a.begins_with("--savedir="):
			save_dir = a.substr(10)
		elif a.begins_with("--shard="):
			shard_id = a.substr(8)
		elif a.begins_with("--maxplayers="):
			max_players = clampi(int(a.substr(13)), 1, 4095)

## Where this server keeps its saves, made absolute.
static func save_path() -> String:
	if save_dir == "":
		return default_path().get_base_dir().path_join("saves")
	if save_dir.is_absolute_path():
		return save_dir
	return default_path().get_base_dir().path_join(save_dir)

static func _rect(s: String) -> Rect2:
	var v := s.split(",", false)
	if v.size() != 4:
		return Rect2()
	var x0 := float(v[0])
	var z0 := float(v[1])
	var x1 := float(v[2])
	var z1 := float(v[3])
	return Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0))

## Whether a point on the chart is this shard's. A server with no region owns
## everywhere.
static func owns(p: Vector3) -> bool:
	return region.size == Vector2.ZERO or region.has_point(Vector2(p.x, p.z))

## The neighbour whose region `p` is in, or an empty dictionary.
static func neighbour_at(p: Vector3) -> Dictionary:
	for n in neighbours:
		if (n["region"] as Rect2).has_point(Vector2(p.x, p.z)):
			return n
	return {}
