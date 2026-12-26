class_name ServiceRecord
extends RefCounted
## What the player of this machine has done, all his matches added up: kept in
## `user://record.json`, read on the RECORD page of the start screen (`RecordPage`), and cleared
## with everything else that is kept by CLEAR ALL SAVED DATA in the settings. And the match he is
## in by itself, for the report at the end of it (`HUD._draw_report`).
##
## Whom he has killed, and with what, comes off the kill feed, which calls the player of this
## machine YOU, or by his callsign where the host of a session wrote the line. What the feed does
## not tell -- the rounds he fires, which of them hit and from how far, his own deaths, which in
## some modes are in nobody's -- is put down as it happens (`shot`, `hit`, `died`).

const PATH := "user://record.json"
## What counts as a match. Nothing is put down in the others: not in free flight, not on the range.
const MODES := {"cqb": "CQB", "ground": "GROUND COMBAT", "arms": "COMBAT", "conquest": "CONQUEST",
	"rush": "RUSH", "warlords": "WARLORDS", "tdm": "TEAM DEATHMATCH", "ffa": "FREE FOR ALL",
	"strike": "STRIKE", "campaign": "CAMPAIGN", "zombies": "ZOMBIE SURVIVAL"}
## What is added up, match after match, and what the most of in one of them is kept.
const SUMS := ["kills", "heads", "deaths", "shots", "hits", "hulls", "planes", "streaks", "time"]
const MOST := ["kills", "heads", "run", "far"]
const GUN := {"kills": 0, "heads": 0, "shots": 0, "hits": 0, "far": 0.0}
const MODE := {"matches": 0, "won": 0, "kills": 0, "deaths": 0}
## How long after a round of his has hit a man a kill of that man's is put down to it: in a session
## the host's word for it comes later than the round.
const STILL_HIS := 2.0
## What the feed has for a weapon and no table has a name for.
const SAID := {"air": "FROM THE AIR", "tank": "FROM A VEHICLE", "explosion": "EXPLOSIVES", "roadkill": "RUN OVER"}

static var book: ServiceRecord = null
## What vehicles are called in the feed (`Tank.display_name`), to tell one of them from a man.
static var _hulls := {}

var path := PATH
var all := {}
## The match under way, or the one just over; nothing before there has been one.
var now := {}
## Whom he has hit last, from how far and when; and who has gone down in this tick.
var _hits := {}
var _fell := {}
var _hit_at := -1
var _died_at := -9.0

static func open() -> void:
	if book != null or DedicatedServer.wanted():
		return
	book = ServiceRecord.new()
	book.load_from(PATH)
	Sim.kill_event.connect(book._on_kill)

# ------------------------------------------------------------------ kept
static func _blank() -> Dictionary:
	var out := {"matches": 0, "won": 0, "lost": 0, "most": {}, "guns": {}, "modes": {}}
	for k: String in SUMS:
		out[k] = 0
	for k: String in MOST:
		out["most"][k] = 0
	return out

func load_from(where: String) -> void:
	path = where
	all = _blank()
	if not FileAccess.file_exists(path):
		return
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not got is Dictionary:
		return
	_read(all, got)
	_read(all["most"], got.get("most"))
	for what: String in ["guns", "modes"]:
		var rows: Variant = got.get(what)
		if rows is Dictionary:
			for id in rows:
				all[what][String(id)] = _read((GUN if what == "guns" else MODE).duplicate(), rows[id])

## The numbers in `row`, out of `from`, which may be from an older build and lack some of them, or
## have been written in by somebody and hold anything at all.
static func _read(row: Dictionary, from: Variant) -> Dictionary:
	if from is Dictionary:
		for k in row:
			var v: Variant = from.get(k)
			if (v is float or v is int) and not row[k] is Dictionary:
				row[k] = maxf(float(v), 0.0)
	return row

func save() -> void:
	# (the game's own tests fight whole matches, and are nobody's service)
	if Sim.hushed and path == PATH:
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(all, "\t"))

## All of it forgotten, here and on the disk: how many files that was.
func wipe() -> int:
	all = _blank()
	if not FileAccess.file_exists(path):
		return 0
	return 1 if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK else 0

# ------------------------------------------------------------------ a match
static func begin(mode: String) -> void:
	if book == null:
		return
	leave()
	book.now = {}
	book._hits.clear()
	book._fell.clear()
	book._died_at = -9.0
	if not MODES.has(mode):
		return
	book.now = {"mode": mode, "from": Sim.sea_time, "over": false, "won": false, "played_out": false,
		"guns": {}, "by": {}, "life": 0, "run": 0, "far": 0.0, "better": []}
	for k: String in SUMS:
		book.now[k] = 0

static func finish(won: bool) -> void:
	if book != null:
		book._close(won, true)

## Left before it was over: what he did in it counts, and nobody has won it.
static func leave() -> void:
	if book != null:
		book._close(false, false)

func on() -> bool:
	return not now.is_empty() and not now["over"]

func _close(won: bool, played_out: bool) -> void:
	if not on():
		return
	now["over"] = true
	now["won"] = won
	now["played_out"] = played_out
	now["time"] = maxf(Sim.sea_time - float(now["from"]), 0.0)
	# somebody who has looked in and gone again has not been in a match
	if not played_out and now["kills"] == 0 and now["deaths"] == 0 and now["shots"] == 0:
		now = {}
		return
	all["matches"] += 1
	if played_out:
		all["won" if won else "lost"] += 1
	for k: String in SUMS:
		all[k] += now[k]
	for k: String in MOST:
		if now[k] > all["most"][k]:
			# (nothing is a record in the first match of all)
			if all["most"][k] > 0:
				now["better"].append(k)
			all["most"][k] = now[k]
	for id: String in now["guns"]:
		var one: Dictionary = now["guns"][id]
		var sum: Dictionary = all["guns"].get_or_add(id, GUN.duplicate())
		for k: String in ["kills", "heads", "shots", "hits"]:
			sum[k] += one[k]
		sum["far"] = maxf(sum["far"], one["far"])
	var row: Dictionary = all["modes"].get_or_add(now["mode"], MODE.duplicate())
	row["matches"] += 1
	row["won"] += 1 if won else 0
	row["kills"] += now["kills"]
	row["deaths"] += now["deaths"]
	save()

func _gun(id: String) -> Dictionary:
	return now["guns"].get_or_add(id, GUN.duplicate())

## Is `who`, as the feed has him, the player of this machine?
func _me(who: String) -> bool:
	return who == "YOU" or Sim.net != null and Sim.net.active and not Sim.net.is_host \
		and who == Sim.net.name_of(Sim.net.my_id)

func _on_kill(e: Dictionary) -> void:
	if not on():
		return
	var victim := String(e["v"])
	if not _me(String(e["k"])) or _me(victim) or int(e["vt"]) == 0:
		return
	var last: Array = _hits.get(victim, [])
	var fresh: bool = not last.is_empty() and Sim.sea_time - float(last[1]) < STILL_HIS
	var id := String(KillFeed.split(String(e["w"]))[0])
	# (the host of a survival world says whom, and not with what)
	if id == "" and fresh:
		id = last[2]
	_scored(victim, id, bool(e["h"]))
	if fresh and last[2] == id:
		_from(id, last[0])
	else:
		_fell[victim] = Engine.get_physics_frames()

## One more of theirs is down: `what` is a man's name, or what the feed calls a vehicle, or
## "aircraft", and `id` what did it, or "" if nobody has said.
func _scored(what: String, id: String, head: bool) -> void:
	now["kills"] += 1
	now["life"] += 1
	now["run"] = maxi(now["run"], now["life"])
	if head:
		now["heads"] += 1
	if what == "aircraft":
		now["planes"] += 1
	elif _is_hull(what):
		now["hulls"] += 1
	if id == "":
		return
	var gun: Dictionary = _gun(id)
	gun["kills"] += 1
	if head:
		gun["heads"] += 1

static func _is_hull(what: String) -> bool:
	if _hulls.is_empty():
		for kind: String in VehicleSpec.KINDS:
			_hulls[String(VehicleSpec.KINDS[kind]["name"])] = true
	return _hulls.has(what)

func _from(id: String, far: float) -> void:
	now["far"] = maxf(now["far"], far)
	var gun: Dictionary = _gun(id)
	gun["far"] = maxf(gun["far"], far)

## He has been killed, on foot or in whatever he was in, by `by` if that is known. (An aircraft of
## his going down is told of more than once.)
static func died(by := "") -> void:
	if book == null or not book.on() or Sim.sea_time - book._died_at < 1.0:
		return
	book._died_at = Sim.sea_time
	book.now["deaths"] += 1
	book.now["life"] = 0
	if by != "" and not book._me(by):
		book.now["by"][by] = int(book.now["by"].get(by, 0)) + 1

## A round of his has left `id`.
static func shot(id: String) -> void:
	if book != null and book.on():
		book.now["shots"] += 1
		book._gun(id)["shots"] += 1

## One has hit `who`. (A shotgun's pellets come one after another, and are one shot.)
static func hit(who: Node, id: String, far: float) -> void:
	if book == null or not book.on():
		return
	var tick: int = Engine.get_physics_frames()
	if tick != book._hit_at:
		book._hit_at = tick
		book.now["hits"] += 1
		book._gun(id)["hits"] += 1
	var whom: String = KillFeed.name_of(who)
	# the feed hears of it before the round does
	if int(book._fell.get(whom, -9)) >= tick - 1:
		book._from(id, far)
	book._hits[whom] = [far, Sim.sea_time, id]

## One more of `what` (`SUMS`): a killstreak sent for.
static func add(what: String) -> void:
	if book != null and book.on():
		book.now[what] += 1

## One of theirs that the feed has no line for: an aircraft over the country, a mission's vehicle.
static func downed(what: String, cause := "") -> void:
	if book != null and book.on():
		book._scored(what, String(KillFeed.split(cause)[0]), false)

# ------------------------------------------------------------------ told
static func called(id: String) -> String:
	if SAID.has(id):
		return String(SAID[id])
	for g: Dictionary in Firearm.KIT:
		if String(g["id"]) == id:
			return String(g["name"]).to_upper()
	return Killstreaks.name_of(id).replace("_", " ").to_upper()

static func per_cent(part: float, of: float) -> String:
	return "%d %%" % roundi(100.0 * minf(part / of, 1.0)) if of > 0.0 else "—"

static func ratio(kills: float, deaths: float) -> String:
	return "%.2f" % (kills / maxf(deaths, 1.0))

static func clock(secs: float) -> String:
	var s: int = int(secs)
	if s >= 3600:
		return "%d h %02d min" % [floori(s / 3600.0), floori((s % 3600) / 60.0)]
	return "%d:%02d" % [floori(s / 60.0), s % 60]

## The one that most of `rows` were with, by `what`: its name in there, or "".
static func most_of(rows: Dictionary, what: String) -> String:
	var best := ""
	var n := 0.0
	for id: String in rows:
		var v: float = float(rows[id][what]) if rows[id] is Dictionary else float(rows[id])
		if v > n:
			n = v
			best = id
	return best

## The match just over, a line at a time: [what, how much, whether he has never done better].
func report() -> Array:
	var better: Array = now["better"]
	var out: Array = [
		["KILLS", str(int(now["kills"])), better.has("kills")],
		["DEATHS", str(int(now["deaths"])), false],
		["HEADSHOTS", str(int(now["heads"])), better.has("heads")],
		["ACCURACY", per_cent(now["hits"], now["shots"]), false],
		["MOST IN ONE LIFE", str(int(now["run"])), better.has("run")],
		["LONGEST KILL", "%d m" % roundi(now["far"]) if now["far"] > 0.0 else "—", better.has("far")],
	]
	for one: Array in [["hulls", "VEHICLES"], ["planes", "AIRCRAFT"], ["streaks", "KILLSTREAKS USED"]]:
		if now[one[0]] > 0:
			out.append([one[1], str(int(now[one[0]])), false])
	var gun: String = most_of(now["guns"], "kills")
	if gun != "":
		out.append(["BEST WITH", "%s  %d" % [called(gun), int(now["guns"][gun]["kills"])], false])
	var foe: String = most_of(now["by"], "")
	if foe != "":
		out.append(["MOST KILLED BY", "%s  %d" % [foe.to_upper(), int(now["by"][foe])], false])
	out.append(["TIME", clock(now["time"]), false])
	return out
