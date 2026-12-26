class_name Campaign
extends Node
## The campaign: a run of scripted missions, played in order.
##
## A mission is a script (`CampaignMission`) that reads like a screenplay:
## lines of radio, an objective, the wait for the player to get somewhere or
## for a room to be cleared, the next objective. Underneath it is the game's
## own fighting: a street fight with nobody put down but what the script puts
## down (`CqbMatch.scripted`), a tank, the gunship's guns, a jet.
##
## This node runs one mission. It owns the screens (`CampaignHud`), keeps the
## checkpoint the player comes back to, ticks the script, and decides when it
## is over. It is freed with the mission (`MatchSweep.clear_mission`).

signal tick(dt: float)

## In playing order. `kind` says what it is built on:
##   foot      on foot in a town, with a squad
##   armour    crewing a vehicle through a town
##   gunship   on the guns of an AC-130 over a town, covering a squad
##   air       a jet, over the valley
##   ship      on foot aboard a ship at sea (`CargoShip`), with a squad
##   plane     on foot in the cabin of an airliner in the cruise (`Airliner`)
##   site      on foot on a place the mission builds (`MissionSite`): `site`
##             says what kind of ground it wants and how big it is
const MISSIONS := [
	{"id": "trial_run", "title": "TRIAL RUN", "kind": "site", "vehicle": "foot",
		"town": -1, "weather": "clear", "hour": 15.3, "kit": ["carbine", "pistol"],
		"site": {"want": "plain", "r": 95.0, "name": "Camp Halvard", "place": "Camp Halvard, the training area"},
		"when": "Day −1 — 15:20", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/trial_run.gd",
		"blurb": "The last afternoon before the unit ships out. The rifle range, the assault course, and the shooting house against the clock — hostiles only."},
	{"id": "dark_water", "title": "DARK WATER", "kind": "ship", "vehicle": "foot",
		"town": -1, "weather": "storm", "hour": 1.6, "kit": ["smg", "carbine"],
		"when": "Day 0 — 01:36", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/dark_water.gd",
		"blurb": "A freighter is running the guidance sets for their SAM belt across the gulf in a storm. Fast-rope onto her stern, take the bridge and stop her engines, fight forward over the containers into the hold, and sink the cargo with her."},
	{"id": "high_pasture", "title": "HIGH PASTURE", "kind": "foot", "vehicle": "foot",
		"town": 5, "weather": "clear", "hour": 23.6, "kit": ["carbine", "smg"], "quiet": true,
		"when": "Day 0 — 23:40", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/high_pasture.gd",
		"blurb": "The man who told us about the freighter has been taken, and is held in a hill village until morning. In with the partisans in the dark, quietly while it lasts, and walk him out to the helicopter."},
	{"id": "first_light", "title": "FIRST LIGHT", "kind": "foot", "vehicle": "foot",
		"town": 0, "weather": "dusk", "kit": ["carbine", "law"],
		"when": "Day 1 — 05:12", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/first_light.gd",
		"blurb": "Into the town on foot before the sun is up. Take the market, silence the AA gun that is keeping our aircraft out, and hold for the counterattack."},
	{"id": "salt_line", "title": "SALT LINE", "kind": "site", "vehicle": "foot",
		"town": -1, "weather": "overcast", "hour": 9.2, "site": {"want": "coast", "r": 100.0, "name": "Saltcove", "place": "Saltcove, on the coast"}, "kit": ["carbine", "law"],
		"when": "Day 1 — 08:05", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/salt_line.gd",
		"blurb": "A landing below a coastal village. Up the sand under the pillboxes, through the wire and the village, and take the radio station on the ridge off the air."},
	{"id": "iron_road", "title": "IRON ROAD", "kind": "armour", "vehicle": "veh:m1a2",
		"town": 2, "weather": "overcast", "kit": ["carbine", "smg"],
		"when": "Day 1 — 11:40", "who": "Sgt. Okonkwo, Hammer 3 (M1A2)",
		"script": "res://scripts/game/missions/iron_road.gd",
		"blurb": "Lead the armour up the main road. Their tanks are dug in at the far end, and every alley has a man with a rocket in it."},
	{"id": "night_watch", "title": "NIGHT WATCH", "kind": "gunship", "vehicle": "foot",
		"town": 3, "weather": "dusk", "kit": ["carbine", "smg"],
		"when": "Day 1 — 19:55", "who": "TV operator, Wraith 2-1 (AC-130J)",
		"script": "res://scripts/game/missions/night_watch.gd",
		"blurb": "Overhead in the gunship. A recon team is on foot in the town below and has to get out of it. Keep them alive — and know which dots are ours."},
	{"id": "dead_weight", "title": "DEAD WEIGHT", "kind": "foot", "vehicle": "foot",
		"town": 6, "weather": "overcast", "hour": 23.2, "kit": ["carbine", "law"],
		"when": "Day 1 — 23:10", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/dead_weight.gd",
		"blurb": "Hammer 3 threw a track in the middle of a town and its crew are working on it in the dark. Hold round it until it can move, then clear the alleys ahead of it — every one of them has a rocket in it."},
	{"id": "hammerfall", "title": "HAMMERFALL", "kind": "air", "vehicle": "a10",
		"town": -1, "weather": "scattered", "kit": [],
		"when": "Day 2 — 06:30", "who": "Capt. Lindqvist, Hog 1 (A-10C)",
		"script": "res://scripts/game/missions/hammerfall.gd",
		"blurb": "The ground war needs the sky. Take down the SAM belt and the radar north of the field, break up the armour at the depot, and deal with whatever comes up to meet you."},
	{"id": "back_roads", "title": "BACK ROADS", "kind": "armour", "vehicle": "veh:car_suv",
		"town": 4, "weather": "scattered", "kit": ["carbine", "smg"],
		"when": "Day 2 — 15:10", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/back_roads.gd",
		"blurb": "Hog One's pilot is down in a town their patrols still hold, and all there is to fetch her in is a civilian SUV. Round their roadblock or through it, pick her up, and outrun their armoured cars."},
	{"id": "broken_wing", "title": "BROKEN WING", "kind": "foot", "vehicle": "foot",
		"town": 7, "weather": "scattered", "kit": ["carbine", "smg"],
		"when": "Day 2 — 17:45", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/broken_wing.gd",
		"blurb": "The helicopter carrying the platoon forward is shot down on the edge of a town. Whoever walked away has to cross it on foot to a landing zone, with two gunships overhead and half the garrison coming."},
	{"id": "rust_town", "title": "RUST TOWN", "kind": "site", "vehicle": "foot",
		"town": -1, "weather": "scattered", "hour": 7.3, "site": {"want": "plain", "r": 150.0, "name": "Kessel Works", "place": "The Kessel Works"}, "kit": ["sniper", "pistol"],
		"when": "Day 3 — 07:20", "who": "Cpl. Reyes, attached to Sgt. Brandt (sniper team)",
		"script": "res://scripts/game/missions/rust_town.gd",
		"blurb": "A dead industrial estate where the man who sells them their missiles is meeting his buyers. In on foot past the patrols, up the water tower, one shot — then out, with everybody looking."},
	{"id": "high_ground", "title": "HIGH GROUND", "kind": "site", "vehicle": "foot",
		"town": -1, "weather": "scattered", "site": {"want": "hill", "r": 70.0, "name": "Hill 412", "place": "Hill 412, above the valley road"}, "kit": ["lmg", "law"],
		"when": "Day 3 — 13:30", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/high_ground.gd",
		"blurb": "A bald hill over the valley road. Hold it against three attacks, each heavier than the last, until the relief column gets up the road — and spend the battery's two fire missions well."},
	{"id": "last_stand", "title": "LAST STAND", "kind": "foot", "vehicle": "foot",
		"town": 1, "weather": "overcast", "kit": ["carbine", "law"],
		"when": "Day 3 — 16:05", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/last_stand.gd",
		"blurb": "Everything they have left is coming for the city. Hold the square until the convoy is out, then fight your way to the extraction."},
	{"id": "cold_iron", "title": "COLD IRON", "kind": "site", "vehicle": "foot",
		"town": -1, "weather": "overcast", "hour": 4.8, "site": {"want": "mountain", "r": 130.0, "name": "Site Nine", "place": "Site Nine, in the mountains"}, "kit": ["carbine", "smg"],
		"when": "Day 4 — 04:50", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/cold_iron.gd",
		"blurb": "The launch site in the mountains. Through the wire before dawn; when they know we are there they start the count, and there are five minutes to get into the control bunker and stop it."},
	{"id": "long_road", "title": "LONG ROAD", "kind": "armour", "vehicle": "veh:car_pickup",
		"town": 8, "weather": "scattered", "kit": ["carbine", "smg"],
		"when": "Day 4 — 09:15", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/long_road.gd",
		"blurb": "With what was found at the launch site, in a pickup with the squad in the back: up through a town and out to the bridge where the column waits, with their armoured cars behind and their helicopters overhead."},
	{"id": "flight_level", "title": "FLIGHT LEVEL", "kind": "plane", "vehicle": "foot",
		"town": -1, "weather": "clear", "hour": 2.5, "kit": ["smg", "pistol"],
		"when": "Day 9 — 02:30", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/flight_level.gd",
		"blurb": "After it is over: an airliner taken in the cruise, with a minister aboard. Through the rear door and up the cabin, row by row, every seat full — and the man in the front galley with a pistol at the minister's head."},
]

const DIFFICULTIES := ["RECRUIT", "REGULAR", "HARDENED", "VETERAN"]
## What the other side's rounds do, how well they are aimed, and how many
## times you come back from the last checkpoint (-1: as often as it takes).
const DIFF_DMG := [0.32, 0.6, 0.9, 1.25]
const DIFF_SKILL := [0.75, 1.0, 1.15, 1.3]
const DIFF_LIVES := [-1, -1, 3, 0]

const SAVE := "user://campaign.cfg"
## Bumped when a mission is put in ahead of the others, so a save made before
## it still opens the missions it had opened (`unlocked` counts from the first).
const LAYOUT := 3
## The order the missions were in under each earlier layout, so a save made
## then opens the same missions now: the furthest one it had opened, and
## everything before it.
const LAYOUTS := {
	1: ["first_light", "iron_road", "night_watch", "hammerfall", "back_roads", "last_stand"],
	2: ["dark_water", "first_light", "iron_road", "night_watch", "hammerfall", "back_roads",
		"last_stand"],
}

## The mission LAUNCH starts, and the difficulty it is played at.
static var pick := 0
static var difficulty := 1

## m:ss
static func clock(secs: float) -> String:
	var t: int = maxi(ceili(secs), 0)
	return "%d:%02d" % [floori(t / 60.0), t % 60]

static func mission_of(i: int) -> Dictionary:
	return MISSIONS[clampi(i, 0, MISSIONS.size() - 1)]

static func vehicle_of(i: int) -> String:
	return String(mission_of(i)["vehicle"])

## How many missions are open: the first, and one past the last one finished.
static func unlocked() -> int:
	var cf := ConfigFile.new()
	if cf.load(SAVE) != OK:
		return 1
	var n: int = int(cf.get_value("progress", "unlocked", 1))
	var lay: int = int(cf.get_value("progress", "layout", 1))
	if lay < LAYOUT and LAYOUTS.has(lay) and n > 1:
		var was: Array = LAYOUTS[lay]
		var furthest: String = String(was[clampi(n - 1, 0, was.size() - 1)])
		for i in MISSIONS.size():
			if String(MISSIONS[i]["id"]) == furthest:
				n = i + 1
				break
	return clampi(n, 1, MISSIONS.size())

static func best_of(i: int) -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(SAVE) != OK:
		return {}
	return cf.get_value("best", String(mission_of(i)["id"]), {})

static func _record(i: int, secs: float, diff: int) -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE)
	var open: int = unlocked()
	cf.set_value("progress", "unlocked", clampi(maxi(open, i + 2), 1, MISSIONS.size()))
	cf.set_value("progress", "layout", LAYOUT)
	var key := String(mission_of(i)["id"])
	var was: Dictionary = cf.get_value("best", key, {})
	if was.is_empty() or diff > int(was.get("diff", -1)) \
			or (diff == int(was.get("diff", -1)) and secs < float(was.get("secs", 1e9))):
		cf.set_value("best", key, {"secs": secs, "diff": diff})
	cf.save(SAVE)

# ------------------------------------------------------------------ the run
var world: World
var index := 0
var spec: Dictionary = {}
var script_obj: CampaignMission = null
var hud: CampaignHud = null
var over := false
var won := false
var elapsed := 0.0
var deaths := 0
var lives := -1
var kills := 0
## Where the player comes back after he is killed, and which way he faces.
var checkpoint := Vector3.ZERO
var checkpoint_yaw := 0.0
## Things that end the mission the moment they are true: [Callable, reason].
var _fail_when: Array = []
var _prev_weather := ""
var _prev_hour := -1.0
## The ship the mission is fought on, for a "ship" mission.
var ship: CargoShip = null
## The place it is fought, for a "site" mission.
var site: MissionSite = null
## The aircraft it is fought in, for a "plane" mission.
var plane: Airliner = null
## The script has slowed the clock: put back when the mission is.
var slowed := false
var _cleanup: Array = []

func begin(w: World, i: int) -> void:
	world = w
	index = clampi(i, 0, MISSIONS.size() - 1)
	spec = mission_of(index)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# Always BLUE, always the western side's kit: this is somebody's story.
	CqbMatch.offline_side = 0
	CqbMatch.side_settled = true
	CqbMatch.enemy_dmg = float(DIFF_DMG[difficulty])
	CqbMatch.enemy_skill = float(DIFF_SKILL[difficulty])
	CqbMatch.campaign_kit = (spec["kit"] as Array).duplicate()
	CqbMatch.campaign_quiet = bool(spec.get("quiet", false))
	lives = int(DIFF_LIVES[difficulty])
	var sites: Array = world.scenery.sites if is_instance_valid(world.scenery) else []
	if int(spec["town"]) >= 0 and not sites.is_empty():
		CqbMatch.town = int(spec["town"]) % sites.size()
	_prev_weather = String(Sim.weather)
	world.set_weather(String(spec["weather"]))
	if spec.has("hour") and is_instance_valid(world.weather):
		_prev_hour = world.weather.time_of_day
		world.weather.time_of_day = float(spec["hour"])
	var sc: Script = load(String(spec["script"]))
	script_obj = sc.new()
	script_obj.c = self
	script_obj.world = world
	match String(spec["kind"]):
		"site":
			_setup_site()
		"plane":
			_setup_plane()
		"foot", "gunship":
			world.street_fight.setup_cqb("cqb", true)
			# its vehicles are driven where the script sends them
			world.cqb.armour = true
		"armour":
			world.street_fight.setup_cqb("ground", true)
		"air":
			_setup_air()
		"ship":
			_setup_ship()
	hud = CampaignHud.new()
	hud.name = "CampaignHud"
	hud.campaign = self
	world.hud.get_parent().add_child(hud)
	hud.title_card(String(spec["title"]), [String(spec["when"]), town_name(), String(spec["who"])])
	mark_checkpoint()
	script_obj.fight = world.cqb
	# not awaited: it runs alongside, a tick at a time
	script_obj.run()

func town_name() -> String:
	if String(spec["kind"]) == "air":
		return "The northern valley"
	if is_instance_valid(site):
		return String(spec["site"].get("place", site.name))
	if is_instance_valid(plane):
		return "Flight level three-five-zero"
	if is_instance_valid(ship):
		return "%s, in the gulf" % ship.name
	if is_instance_valid(world.cqb) and not world.cqb.site.is_empty():
		return String(world.cqb.site.get("name", "Unknown"))
	return "Unknown"

## Airborne south of the field heading north, the way a strike starts.
func _setup_air() -> void:
	var p := world.player
	p.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-4.0)), Vector3(-500.0, 3200.0, 6500.0))
	p.linear_velocity = -p.global_transform.basis.z * world._entry_speed(230.0)
	p.gear_down = false
	p.gear_anim = 0.0
	p.throttle = 0.8
	p.power = 0.8
	world._reset_interp.call_deferred(p)
	world.mode = GameMode.new()
	world.mode.name = "GameMode"
	world.add_child(world.mode)
	world.mode.start("campaign")
	world.hud.mode = world.mode

## Somewhere the mission builds for itself (`MissionSite`): found, levelled
## and cleared, built on by the script (`CampaignMission.build`), and the
## fight laid over it.
func _setup_site() -> void:
	var want: Dictionary = spec["site"]
	site = MissionSite.new()
	site.name = String(want.get("name", "Site"))
	site.want = String(want.get("want", "plain"))
	site.radius = float(want.get("r", 90.0))
	site.world = world
	world.add_child(site)
	own(site)
	var sites: Array = world.scenery.sites if is_instance_valid(world.scenery) else []
	var near := Vector3(float(want.get("x", 0.0)), 0.0, float(want.get("z", 0.0)))
	if site.want == "coast":
		near = _coast()
	elif site.want == "mountain":
		near = _high_ground()
	var found: Dictionary = MissionSite.find(site.want, site.radius, near, sites)
	if found.is_empty():
		push_warning("campaign: nowhere that suits a %s site; put down on open ground" % site.want)
		found = MissionSite.find("plain", site.radius, near, sites)
	if found.is_empty():
		found = {"at": Vector3(near.x + 3000.0, 0.0, near.z), "yaw": 0.0}
	site.place(found["at"], float(found["yaw"]))
	script_obj.build(site)
	site.finish()
	world.street_fight.setup_site(site, float(want.get("bounds", 900.0)))

## Somewhere on the coast: from the open sea the fleet uses, back towards
## the land until it is reached, and the chart moved there as it is for the
## ship (`_open_sea`).
func _coast() -> Vector3:
	var sea: Vector3 = world.fleet_yard.deep_water(Vector3(26000.0, 0.0, 2400.0))
	var home := Vector2(-sea.x, -sea.z).normalized()
	var p := Vector2(sea.x, sea.z)
	for i in 600:
		if Sim.height_at(p.x, p.y) > Sim.sea_at(p.x, p.y) + 8.0:
			break
		p += home * 400.0
	var at := Vector3(p.x, 0.0, p.y)
	if Sim.globe and p.length() > 5000.0:
		world.chart_follow.rechart(Sim.chart_to_dir(at.x, at.z))
		at = Vector3.ZERO
	print("[campaign] the coast is at %s" % str(at.round()))
	return at

## The high country: a survey of the land for two hundred and forty
## kilometres round, every eight, for the highest of it that is not a needle,
## and the chart moved there. The site is then found on the best shelf near
## it (`MissionSite.find`).
func _high_ground() -> Vector3:
	var best := Vector2.ZERO
	var best_h := -INF
	const STEP := 8000.0
	const N := 30
	for j in range(-N, N + 1):
		for i in range(-N, N + 1):
			var p := Vector2(float(i) * STEP, float(j) * STEP)
			var h: float = Sim.height_at(p.x, p.y) - Sim.sea_at(p.x, p.y)
			if h <= best_h:
				continue
			# not a needle: high ground a kilometre round it as well
			var shoulders := 0.0
			for k in 6:
				var a: float = TAU * float(k) / 6.0
				var q: Vector2 = p + Vector2(cos(a), sin(a)) * 1000.0
				shoulders += Sim.height_at(q.x, q.y) - Sim.sea_at(q.x, q.y)
			h = minf(h, shoulders / 6.0 + 60.0)
			if h > best_h:
				best_h = h
				best = p
	var at := Vector3(best.x, 0.0, best.y)
	if Sim.globe and best.length() > 5000.0:
		world.chart_follow.rechart(Sim.chart_to_dir(at.x, at.z))
		at = Vector3.ZERO
	print("[campaign] the high ground is %.0f m above the sea" % best_h)
	return at

## In the cabin of an airliner at cruising height over the middle of the
## chart, the fight laid on its floor (`StreetFight.setup_plane`).
func _setup_plane() -> void:
	plane = Airliner.new()
	plane.name = "Flight 418"
	world.add_child(plane)
	own(plane)
	plane.build(Vector3(0.0, maxf(Sim.height_at(0.0, 0.0), 0.0) + 2400.0, 0.0), 0.4)
	plane.moved.connect(func(xf: Transform3D) -> void:
		if is_instance_valid(hud) and hud.marker.is_finite():
			hud.marker = xf * hud.marker)
	world.street_fight.setup_plane(plane)

## At sea: the ship, out in deep water off the coast, the storm round her,
## and the fight laid on her decks. See `StreetFight.setup_ship`.
func _setup_ship() -> void:
	ship = CargoShip.new()
	ship.name = "MV Corvina Star"
	world.add_child(ship)
	ship.build(_open_sea())
	own(ship)
	# making for the coast at twelve knots until somebody stops her, rolling
	# in whatever sea the weather has raised
	ship.under_way(6.0)
	if is_instance_valid(world.weather) and is_instance_valid(world.weather.precip):
		ship.sea_state = 0.3 + 0.7 * world.weather.precip.rain
	# the objective's marker, where it is on her, goes with her
	ship.moved.connect(func(xf: Transform3D) -> void:
		if is_instance_valid(hud):
			hud.marker = ship.carried(hud.marker, xf))
	world.street_fight.setup_ship(ship)

## How far ahead of her the sea has to stay open: she steams along -z until
## she is stopped, which is some minutes into the mission.
const SEA_AHEAD := 4500.0
## The most she is put about by in a mission: to port, radians.
const SHEER := 0.45

## Somewhere with the sea deep under it and nothing of the land near, nor on
## her course for the next few kilometres (`SEA_AHEAD`). The
## sea can be a couple of hundred kilometres from the field, so it is found
## the way the fleet finds it (`FleetYard.deep_water`), and the chart is moved
## under it before anything is built there, as it is for a ship's captain
## (`MissionSetup`): the ship, her decks in the field and the fight on them
## are all laid down in the chart they will be played in.
func _open_sea() -> Vector3:
	var far: Vector3 = world.fleet_yard.deep_water(Vector3(26000.0, 0.0, 2400.0))
	if Sim.globe and Vector2(far.x, far.z).length() > 5000.0:
		world.chart_follow.rechart(Sim.chart_to_dir(far.x, far.z))
		far = Vector3.ZERO
	# Deep there, but maybe just off a cliff: out from it in rings to water
	# that is deep all round her, a kilometre each way.
	var best := Vector3.INF
	var best_depth := 0.0
	for ring in range(0, 16):
		var r: float = float(ring) * 600.0
		for k in (1 if ring == 0 else 12):
			var a: float = TAU * (float(k) / 12.0 + float(ring) * 0.13)
			var p := Vector3(far.x + cos(a) * r, 0.0, far.z + sin(a) * r)
			var depth: float = Sim.sea_at(p.x, p.z) - Sim.height_at(p.x, p.z)
			if depth < 40.0:
				continue
			var open := true
			for j in 8:
				var b: float = TAU * float(j) / 8.0
				var q: Vector3 = p + Vector3(cos(b), 0.0, sin(b)) * 1000.0
				if Sim.sea_at(q.x, q.z) - Sim.height_at(q.x, q.z) < 20.0:
					open = false
					break
			# and nothing ahead of her on her course
			# (straight on, and on the turn to port she may make: `SHEER`)
			for turn in [0.0, SHEER]:
				var ahead := 500.0
				while open and ahead <= SEA_AHEAD:
					var q2 := Vector3(p.x - sin(turn) * ahead, 0.0, p.z - cos(turn) * ahead)
					if Sim.sea_at(q2.x, q2.z) - Sim.height_at(q2.x, q2.z) < 25.0:
						open = false
					ahead += 500.0
			if open and depth > best_depth:
				best_depth = depth
				best = p
		if best != Vector3.INF:
			break
	if best == Vector3.INF:
		push_warning("campaign: no open sea round %s; the ship is put on the deepest water found" % str(far.round()))
		best = far
	print("[campaign] the ship is at %s, %.0f m of water under her" % [str(best.round()),
		Sim.sea_at(best.x, best.z) - Sim.height_at(best.x, best.z)])
	return best

## Put away whatever this mission set that outlives a node: the weather.
func shut() -> void:
	over = true
	if slowed:
		Engine.time_scale = 1.0
		slowed = false
	if _prev_weather != "" and is_instance_valid(world):
		world.set_weather(_prev_weather)
	if _prev_hour >= 0.0 and is_instance_valid(world) and is_instance_valid(world.weather):
		world.weather.time_of_day = _prev_hour
	for n in _cleanup:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_cleanup.clear()
	if is_instance_valid(hud):
		hud.queue_free()

## Something the script made that the sweep would not find: freed with it.
func own(n: Node) -> void:
	_cleanup.append(n)

func _process(dt: float) -> void:
	if _end_in > 0.0:
		_end_in -= dt
		if _end_in <= 0.0:
			_end_screen()
	if over:
		return
	elapsed += dt
	for f in _fail_when:
		if (f[0] as Callable).call():
			fail(String(f[1]))
			return
	tick.emit(dt)

# ---------------------------------------------------------------- the player
## Where the player is, in whatever he is in.
func me() -> Node3D:
	if is_instance_valid(world.tank):
		return world.tank
	if world.on_foot and is_instance_valid(world.walker):
		return world.walker
	if is_instance_valid(world.player):
		return world.player
	return null

func mark_checkpoint() -> void:
	var m := me()
	if m == null:
		return
	checkpoint = m.global_position
	if is_instance_valid(world.walker) and m == world.walker:
		checkpoint_yaw = world.walker.yaw
	if is_instance_valid(hud) and elapsed > 1.0:
		hud.flash("CHECKPOINT")

## The player has been killed on foot. Back to the checkpoint, unless that
## was the last life the difficulty allows.
func player_died() -> void:
	deaths += 1
	if over:
		return
	if lives == 0 or (lives > 0 and deaths > lives):
		fail("You were killed in action.")
		return
	if is_instance_valid(hud):
		var left := "" if lives < 0 else "  —  %d left" % (lives - deaths + 1)
		hud.flash("KIA — BACK TO THE LAST CHECKPOINT" + left)

## Asked by the crew as he is put back on his feet.
func respawns() -> bool:
	return not over

func fail_when(cond: Callable, reason: String) -> void:
	_fail_when.append([cond, reason])

func clear_fail_conditions() -> void:
	_fail_when.clear()

# ------------------------------------------------------------------- the end
func win() -> void:
	if over:
		return
	over = true
	won = true
	ServiceRecord.finish(true)
	_record(index, elapsed, difficulty)
	if is_instance_valid(world.cqb):
		kills = maxi(kills, world.cqb.kills)
	Sim.report("MISSION COMPLETE — %s" % String(spec["title"]), Sim.Ev.GOOD)
	if is_instance_valid(hud):
		hud.flash("MISSION COMPLETE")
	_end_in = 3.0

func fail(reason: String) -> void:
	if over:
		return
	over = true
	won = false
	ServiceRecord.finish(false)
	_reason = reason
	Sim.report("MISSION FAILED — %s" % reason, Sim.Ev.BAD)
	if is_instance_valid(hud):
		hud.flash("MISSION FAILED")
	_end_in = 2.0

var _end_in := -1.0
var _reason := ""

func _end_screen() -> void:
	var ok := won
	var reason := _reason
	if not is_instance_valid(hud):
		return
	if is_instance_valid(world.cqb):
		kills = maxi(kills, world.cqb.kills)
	var lines: Array = [
		"Time  %s" % Campaign.clock(elapsed),
		"Kills  %d" % kills,
		"Deaths  %d" % deaths,
		"Difficulty  %s" % String(DIFFICULTIES[difficulty]),
	]
	var next_ok: bool = ok and index + 1 < MISSIONS.size()
	Sim.menu_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.end_screen(ok, String(spec["title"]), reason, lines, next_ok,
		index + 1 >= MISSIONS.size() and ok)

## From the end screen.
func play(i: int) -> void:
	Campaign.pick = clampi(i, 0, MISSIONS.size() - 1)
	Sim.menu_open = false
	if is_instance_valid(world.menu):
		world.menu.sync_campaign()
	world._start.call_deferred(Campaign.vehicle_of(Campaign.pick), "campaign")

func to_hangar() -> void:
	Sim.menu_open = false
	if is_instance_valid(hud):
		hud.close_end()
	if is_instance_valid(world.menu):
		world.menu.sync_campaign()
	world.controls.pause()
	world.controls.pause_to_hangar()


