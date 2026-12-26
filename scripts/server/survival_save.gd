class_name SurvivalSave
extends RefCounted
## Survival, kept between sessions: each player, and the world they changed.
##
## A player is a file of his own under `players/`, named by his identity token
## (`my_token`): what he carries, where he is, how long he has lived. Kept one
## to a file so a server only ever writes the players it has, and two servers
## sharing one save folder (`ServerConfig` shards) hand a player between them
## by reading what the other wrote.
##
## The world is one file per shard, `world_<shard>.json`: the dead each square
## of the country has lost, each town's loot as it was stocked and what of it
## has been taken, and everything anybody has built.
##
## Played alone or hosted from the hangar, the saves are in the user folder
## (`user://survival`); a dedicated server keeps its own (`ServerConfig`).
## CLEAR ALL SAVED DATA in the settings takes both away (`wipe_all`).

const LOCAL := "user://survival"
static var dir := LOCAL
## Whether anything is kept at all. A test's survivor starts from nothing and leaves
## nothing behind (`TestHarness`): the player's own life is his.
static var kept := true

static func use_dir(d: String) -> void:
	dir = d
	DirAccess.make_dir_recursive_absolute(_abs(dir).path_join("players"))
	# inside the project (server/saves) the editor is not to import the saves
	var ignore := _abs(dir).path_join(".gdignore")
	if not FileAccess.file_exists(ignore):
		var f := FileAccess.open(ignore, FileAccess.WRITE)
		if f != null:
			f.close()

static func _abs(d: String) -> String:
	return ProjectSettings.globalize_path(d) if d.begins_with("user://") or d.begins_with("res://") else d

# ------------------------------------------------------------------ identity
## Who this copy of the game is, to a server: made once, kept in the user
## folder. Not a password -- anyone who has the file is him -- but nobody
## else has it.
static var _token := ""

static func my_token() -> String:
	if _token != "":
		return _token
	var path := "user://identity.cfg"
	var cf := ConfigFile.new()
	if cf.load(path) == OK:
		_token = String(cf.get_value("identity", "token", ""))
	if _token.length() < 16:
		var c := Crypto.new()
		_token = c.generate_random_bytes(16).hex_encode()
		cf.set_value("identity", "token", _token)
		cf.save(path)
	return _token

## A token as it is allowed to be a file name: hex and nothing else.
static func clean(token: String) -> String:
	var out := ""
	for ch in token.to_lower():
		if "0123456789abcdef".contains(ch):
			out += ch
	return out.substr(0, 64)

# ------------------------------------------------------------------ files
static func player_file(token: String) -> String:
	return _abs(dir).path_join("players").path_join(clean(token) + ".json")

static func world_file(shard: String) -> String:
	return _abs(dir).path_join("world_%s.json" % shard.validate_filename())

static func load_player(token: String) -> Dictionary:
	if clean(token) == "":
		return {}
	return _read(player_file(token))

static func save_player(token: String, d: Dictionary) -> void:
	if clean(token) == "":
		return
	d["saved_at"] = Time.get_unix_time_from_system()
	_write(player_file(token), d)

static func load_world(shard: String) -> Dictionary:
	return _read(world_file(shard))

static func save_world(shard: String, d: Dictionary) -> void:
	d["saved_at"] = Time.get_unix_time_from_system()
	d["chart"] = chart_tag()
	_write(world_file(shard), d)

## The chart the positions in a save are on, at full precision.
static func chart_tag() -> Array:
	var c: Vector3 = Sim.chart_origin
	return [c.x, c.y, c.z]

static func _read(path: String) -> Dictionary:
	if not kept or not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var v: Variant = JSON.parse_string(txt)
	return v if v is Dictionary else {}

## Written beside and moved into place, so a server killed in the middle of
## a save leaves the last whole one, not half of a new one.
static func _write(path: String, d: Dictionary) -> void:
	if not kept:
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("could not write %s (%d)" % [tmp, FileAccess.get_open_error()])
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(tmp, path)

# ------------------------------------------------------------------ wiping
## Every survival save there is: the user folder's, and a dedicated server's
## beside the game if it is there. How many files went.
static func wipe_all() -> int:
	var n := wipe_dir(_abs(LOCAL))
	var srv := ServerConfig.save_path()
	if DirAccess.dir_exists_absolute(srv):
		n += wipe_dir(srv)
	if dir != LOCAL and dir != srv:
		n += wipe_dir(_abs(dir))
	return n

## Everything under `path`, and `path` itself. Only ever handed a save folder.
static func wipe_dir(path: String) -> int:
	if not DirAccess.dir_exists_absolute(path):
		return 0
	var n := 0
	var d := DirAccess.open(path)
	if d == null:
		return 0
	d.include_hidden = true
	for f in d.get_files():
		if DirAccess.remove_absolute(path.path_join(f)) == OK:
			n += 1
	for sub in d.get_directories():
		n += wipe_dir(path.path_join(sub))
	DirAccess.remove_absolute(path)
	return n

# ------------------------------------------------------------------ packing
## JSON has no vectors: [x, y, z], rounded to the centimetre.
static func vec(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

static func unvec(a: Variant, fallback := Vector3.INF) -> Vector3:
	if a is Array and (a as Array).size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback

## Whether what was saved was saved on the chart the world is on now. Saved
## positions are chart metres, and a chart moved under them (`ChartFollow`)
## would put them all somewhere else.
static func same_chart(d: Dictionary) -> bool:
	var c: Vector3 = unvec(d.get("chart"), Vector3.INF)
	return c == Vector3.INF or c.distance_to(Sim.chart_origin) < 1.0e-4
