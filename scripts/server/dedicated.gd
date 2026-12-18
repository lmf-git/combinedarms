class_name DedicatedServer
extends Node
## The game as a server and nothing else: `server/run.sh`, or
##
##     godot --headless --path . -- --server
##
## The world is built as it always is -- the server needs the same ground,
## roads, towns and buildings as everybody playing on it, or its dead would
## walk through walls the players cannot -- but nobody plays on this machine.
## It hosts the session (`NetLink.host`), runs the mode in `server.cfg`
## (survival unless told otherwise) with no player of its own, keeps the
## survival world and everybody's progress in its save folder
## (`SurvivalSave`), and sends each player only what is near him
## (`NetLink.interest_r`).
##
## Typed into the terminal it runs in: `status`, `players`, `save`, `wipe`,
## `quit`. A `quit` saves first; the autosave (`ServerConfig.autosave_sec`)
## covers a server that is simply killed.

static var on := false

var world: World = null
var _status_t := 10.0
var _console: Thread = null
var _console_open := true

static func wanted() -> bool:
	return OS.get_cmdline_user_args().has("--server")

static func start(w: World) -> void:
	on = true
	var ds := DedicatedServer.new()
	ds.name = "DedicatedServer"
	ds.world = w
	w.add_child(ds)
	ds._begin()

func _begin() -> void:
	ServerConfig.load_file()
	print("[server] %s — config %s" % [ServerConfig.name,
		ServerConfig.loaded_from if ServerConfig.loaded_from != "" else "(none: defaults)"])
	SurvivalSave.use_dir(ServerConfig.save_path())
	if OS.get_cmdline_user_args().has("--wipe"):
		var n := SurvivalSave.wipe_dir(ServerConfig.save_path())
		SurvivalSave.use_dir(ServerConfig.save_path())
		print("[server] --wipe: %d saved files cleared" % n)
	print("[server] saves in %s (shard %s)" % [ServerConfig.save_path(), ServerConfig.shard_id])
	# Rendering nothing, a headless main loop spins as fast as the processor
	# will let it. The world does not need more than its physics rate.
	Engine.max_fps = Engine.physics_ticks_per_second
	Sim.mute_reports = false
	var net: NetLink = world.net
	NetLink.port_override = ServerConfig.port
	net.max_clients = ServerConfig.max_players
	net.interest_r = ServerConfig.interest_radius
	net.air_r = ServerConfig.air_interest_radius
	net.my_name = ServerConfig.name
	net.use_upnp = ServerConfig.upnp
	if not net.host("f16"):
		push_error("[server] could not listen on port %d" % ServerConfig.port)
		get_tree().quit(1)
		return
	net.roster[1]["server"] = true
	net.roster[1]["name"] = "SERVER"
	world._start("foot", ServerConfig.mode)
	print("[server] running %s on port %d for up to %d players (interest %.0f m)" % [
		ServerConfig.mode, net.port, ServerConfig.max_players, ServerConfig.interest_radius])
	print("[server] players join with  --join=<this machine's address>:%d  or JOIN in the hangar" % net.port)
	if not OS.get_cmdline_user_args().has("--noconsole"):
		_console = Thread.new()
		_console.start(_read_console)

func _process(delta: float) -> void:
	_status_t -= delta
	if _status_t <= 0.0:
		_status_t = 60.0
		print("[server] %s" % status())

func status() -> String:
	var net: NetLink = world.net
	var zl: ZombieLand = world.zombie_land
	var wire: Vector2 = net.wire_rate()
	return "%d players, %d of the dead, %d built, %d loot, %d towns standing, %.0f fps, %.1f kB/s out" % [
		maxi(net.roster.size() - 1, 0), zl.zombies.size() if zl != null else 0,
		zl.builds.recs.size() if zl != null else 0, zl.loot.items.size() if zl != null else 0,
		TownSet.live.size(), Engine.get_frames_per_second(), wire.x / 1024.0]

# ------------------------------------------------------------------ console
## Lines typed into the terminal, read on their own thread (reading blocks)
## and acted on in the main one.
func _read_console() -> void:
	while _console_open:
		var line := OS.read_string_from_stdin(1024)
		if line.is_empty():
			# no terminal, or it was closed: nothing more is coming
			return
		_command.call_deferred(line.strip_edges())
		if line.strip_edges().to_lower() in ["quit", "stop", "exit"]:
			return

func _command(line: String) -> void:
	if line == "":
		return
	var s: NetSurvival = world.net.survival
	match line.split(" ")[0].to_lower():
		"status":
			print("[server] %s" % status())
		"players":
			s._run(1, "/players")
		"save":
			s.save_all()
			print("[server] saved")
		"wipe":
			s.wipe_everything()
			print("[server] every saved player and the whole world cleared")
		"kick":
			s._run(1, "/" + line)
		"quit", "stop", "exit":
			print("[server] saving and stopping")
			world.net.shutdown()
			get_tree().quit()
		_:
			print("[server] commands: status, players, save, wipe, kick NAME, quit")

func _exit_tree() -> void:
	_console_open = false
	# Stopped from the terminal, the reader has finished and is let go of.
	# Otherwise it is blocked waiting for a line and cannot be joined; the
	# process is going anyway.
	if _console != null and not _console.is_alive():
		_console.wait_to_finish()
