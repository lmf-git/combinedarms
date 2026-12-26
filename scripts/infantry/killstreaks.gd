class_name Killstreaks
extends RefCounted
## Killstreaks in a street fight: which ones a player has picked and earned,
## the points they cost, and every one of them called in -- the UAV, the mortar,
## the air strikes and gun runs, the gunship and the attack helicopter, the cruise
## missile and the nukes, and the rest -- with the map picks they wait on, and
## the pictures other machines draw of a strike called on one of them.
##
## Split out of `cqb.gd`, whose fight it works on through `fight`.

var fight: CqbMatch

## Everything a run of kills without dying can earn. Up to four are carried,
## chosen on the deploy screen; they are spent with 4 to 7, cheapest first.
const STREAK_POOL := [
	{"id": "uav", "name": "UAV", "at": 3,
		"note": "Every hostile on your map for thirty seconds."},
	{"id": "smoke", "name": "SMOKE BARRAGE", "at": 3,
		"note": "A thick line of smoke across a spot you pick on the map, for most of a minute. Nobody sees through it."},
	{"id": "cuav", "name": "COUNTER-UAV", "at": 4,
		"note": "Scrambles the other side's map and keeps anything of theirs out of the air for forty-five seconds."},
	{"id": "supply", "name": "SUPPLY DROP", "at": 4,
		"note": "A crate on a parachute at your mark: every magazine, both grenades and your health back, for you and your side."},
	{"id": "sentry", "name": "SENTRY TURRET", "at": 5,
		"note": "A machine gun on a tripod, set down where you stand facing the way you look. It holds that street until it is knocked out or out of ammunition."},
	{"id": "hmg", "name": "HMG EMPLACEMENT", "at": 6,
		"note": "A .50 calibre machine gun behind a horseshoe of sandbags, set down where you stand facing the way you look. Get on it with U and work it yourself: it hits through walls, and its barrel gets hot."},
	{"id": "vest", "name": "BALLISTIC VEST DROP", "at": 5,
		"note": "A crate of plate carriers at your mark: half of every hit is taken by the vest until it is spent."},
	{"id": "mortar", "name": "MORTAR BARRAGE", "at": 4,
		"note": "Ten rounds walked over a spot you pick on the map."},
	{"id": "strike", "name": "AIRSTRIKE", "at": 5,
		"note": "A stick of seven along the line to your mark."},
	{"id": "dogs", "name": "ATTACK DOGS", "at": 6,
		"note": "Three military working dogs run the streets and the buildings for the nearest of theirs: the way to get somebody out of a room the air cannot see into."},
	{"id": "swarm", "name": "SWITCHBLADE SWARM", "at": 6,
		"note": "Four small kamikaze drones climb out over you, each finds one of theirs it can see in the open, and dives on him."},
	{"id": "strafe", "name": "A-10 GUN RUN", "at": 6,
		"note": "Two points on the map set a line; a pair of A-10s come down it with their guns."},
	{"id": "heli", "name": "ATTACK HELICOPTER", "at": 7,
		"note": "A gunship patrols over the town on its own for most of a minute and hunts whoever of theirs it can see, while you keep fighting."},
	{"id": "gunship", "name": "AC-130 GUNNER", "at": 7,
		"note": "You on the guns of a gunship over the town."},
	{"id": "carpet", "name": "B-2 CARPET BOMB", "at": 8,
		"note": "Two points on the map set the line; a B-2 comes over and lays a carpet along it."},
	{"id": "missile", "name": "FIRE MISSION", "at": 9,
		"note": "A launcher out of town lays rounds on your mark."},
	{"id": "cruise", "name": "CRUISE MISSILE", "at": 10,
		"note": "Launched at a spot you pick on the map. It flies itself in, then you steer it down from above the target with every hostile marked."},
	{"id": "tacnuke", "name": "TACTICAL NUKE", "at": 20,
		"note": "A small warhead on a spot you pick. Nothing within eighty metres lives and nothing there is left standing — you included."},
	{"id": "emp", "name": "EMP STRIKE", "at": 11,
		"note": "Their electronics die: every sentry and drone of theirs is knocked out, their sights go dark and nothing of theirs gets into the air for a minute."},
	{"id": "chopper", "name": "CHOPPER GUNNER", "at": 12,
		"note": "You on the door gun of a helicopter circling low over the town: closer, faster and more exposed than the AC-130."},
	{"id": "armour", "name": "ARMOUR DROP", "at": 14,
		"note": "A tank comes down under parachutes on a spot you pick on the map. Walk up to it and press U: it is yours until it is knocked out."},
	{"id": "jugg", "name": "JUGGERNAUT", "at": 16,
		"note": "Into a suit of heavy armour with a minigun: it takes most of every hit, but you cannot sprint and you move slowly."},
	{"id": "wp", "name": "WHITE PHOSPHORUS", "at": 15,
		"note": "Two points on the map set a line; a hundred metres of it burns for twenty-five seconds and chokes with smoke. It burns anyone in it, yours included."},
	{"id": "stratnuke", "name": "STRATEGIC NUKE", "at": 30,
		"note": "The town, everything in it and the match. Twenty seconds' warning and nowhere to go."},
]
const MAX_STREAKS := 4

## What he carries into the next life, by id. The four the game always had,
## until he changes them.
static var streak_pick: Array = ["uav", "strike", "gunship", "missile"]
const UAV_TIME := 30.0
var streak := 0
var bank := {"uav": 0, "mortar": 0, "strike": 0, "strafe": 0, "gunship": 0, "carpet": 0,
	"missile": 0, "cruise": 0, "tacnuke": 0, "stratnuke": 0, "smoke": 0, "cuav": 0,
	"supply": 0, "vest": 0, "sentry": 0, "emp": 0, "wp": 0, "swarm": 0, "heli": 0, "armour": 0, "chopper": 0, "dogs": 0, "jugg": 0, "hmg": 0}

## Seconds each side's air is jammed for by the other's COUNTER-UAV: no map
## picture and nothing of theirs called into the air. By team.
static var jammed := {0: 0.0, 1: 0.0}

## Seconds each side's electronics are dead for under the other's EMP: their
## optics are dark (they shoot over iron sights, or none) and their air is
## jammed with it. By team.
static var emp_t := {0: 0.0, 1: 0.0}
const EMP_TIME := 60.0
## How far round the man who sets it off the EMP takes things out of the sky
## and off the road: aircraft, vehicles, and whatever is coming down inside it
## (`emp_burst`). Measured flat, so an aircraft overhead is inside it at any
## height.
const EMP_RADIUS := 700.0
const JAM_TIME := 45.0

## What a counter-UAV keeps on the ground.
const AIR_STREAKS := ["uav", "strike", "strafe", "gunship", "carpet", "cruise", "swarm", "heli", "armour", "chopper"]

## The cruise missile this machine's player has in the air, if there is one.
var cruise: CruiseMissile = null

## Warheads on their way: see `add_nuke`.
var nukes: Array = []
const TAC_LETHAL := 80.0
## So many times that is far enough from it.
const CLEAR_OF_IT := 1.15
const STRAT_LETHAL := 1500.0

## The drone each side's UAV puts up, while it is up, and how long it has left there. By side.
var uavs := {0: null, 1: null}
var uav_left := {0: 0.0, 1: 0.0}
## Ours: the map has what it sees for as long as it is there.
var uav: UavDrone:
	get:
		return uavs[0] if is_instance_valid(uavs[0]) else null
var uav_t: float:
	get:
		return uav_left[0]
## And the gunship that one of a side's men has sent for (`AIGunship`).
var gunships := {0: null, 1: null}
## What a drone sees is told to its side's men this often.
const UAV_LOOK := 3.0
var _look_t := {0: 0.0, 1: 0.0}

## The first end of a white phosphorus strip, between its two picks.
var wp_from := Vector3.INF
const WP_MAX := 100.0

## How long the attack helicopter stays over the town.
const HELI_TIME := 55.0

## How far out the ATTACK HELICOPTER is called up from.
const HELI_IN := 1800.0

## The first end of a smoke screen's line, between its two picks.
var _smoke_from := Vector3.INF

## The longest screen one barrage lays.
const SMOKE_MAX := 120.0

## The first end of a carpet's line, while the map waits for the second.
var carpet_from := Vector3.INF

## Where a gun run's line starts, between its two picks.
var strafe_from := Vector3.INF

## Cannon rounds that have landed, for the harness.
var cannon_hits := 0
var bombs: Array = []            # [seconds until it lands, where, how big]

## Mortar rounds called down and not yet landed, in the air or waiting their
## turn in the tube.
var rounds: Array = []

## Points to spend on the deploy screen, from kills: see `ride_cost`.
var points := 0

# ---------------------------------------------------------- strikes, shared
## The strikes that are drawn on every screen: called here, replayed as a
## picture everywhere else. The rest are either already shared some other
## way -- the attack helicopter is flown by the host, the gunships are the
## caller's own aircraft, the missile goes from a launcher, sentries and dogs are
## told of as they go (`NetSentries`) -- or are this machine's business: a suit of armour.
## A drone is his whole side's, and can be shot down from any screen; a crate feeds whoever
## of its side each machine has.
const PICTURED := ["strike_at", "strafe_at", "mortar_at", "carpet_at", "wp_at", "smoke_at",
	"swarm", "tacnuke_at", "stratnuke_at", "cruise_at", "uav", "supply_at", "vest_at", "spectre"]

## Whoever a strike is being called in for just now, when that is not the player of this
## machine: one of the men (`SideStreaks`), or a player on another, whose strike is only drawn
## here (`call_picture`).
class Call:
	var side := 0
	## Who is told off for whoever it kills.
	var by: StreakHand = null
	## Where he stands, and which way he is looking.
	var from := Vector3.ZERO
	var yaw := 0.0
	var picture := false
	## What came of it.
	var made: Node = null

## Null the rest of the time.
var _for: Call = null

func _side() -> int:
	return _for.side if _for != null else 0

func _by() -> StreakHand:
	return _for.by if _for != null else hand(0)

## Where whoever is calling stands.
func _where() -> Vector3:
	if _for != null:
		return _for.from
	var w := caller()
	return w.global_position if w != null else Vector3(fight.centre.x, 0.0, fight.centre.y)

func _who_yaw() -> float:
	if _for != null:
		return _for.yaw
	var w := caller()
	if w == null:
		return 0.0
	return fight.player.yaw if w == fight.player else w.global_rotation.y

## What is made for a call is let go in the world: whose it is, and who answers for it.
func _send(n: CalledIn) -> void:
	n.arena = fight
	n.team = _side()
	n.owner_node = _by()
	n.picture = _for != null and _for.picture
	fight.world.add_child(n)
	_made(n)

func _made(n: Node) -> void:
	if _for != null:
		_for.made = n
	else:
		_pick_node = n

# ------------------------------------------------------------- whose kill it is
## Those who answer for the strikes of this fight (`StreakHand`), by side and name.
var _hands := {}

## Whoever answers for a strike of `side`'s: `callsign` "" is the player of this machine, and
## `peer` who it is if it is the player of another.
func hand(side: int, callsign := "", peer := 0) -> StreakHand:
	var key := "%d %d %s" % [side, peer, callsign]
	if not is_instance_valid(_hands.get(key)):
		var h := StreakHand.new()
		h.team = side
		h.callsign = callsign
		h.peer = peer
		fight.add_child(h)
		_hands[key] = h
	return _hands[key]

## Who is told off for what `n` does: whoever put it there or sent for it, if it is a thing of
## somebody's -- a gun on its tripod, a dog, a helicopter -- and otherwise `n` itself.
static func whose(n: Node) -> Node:
	if not is_instance_valid(n):
		return null
	var by: Variant = null
	if "owner_node" in n:
		by = n.get("owner_node")
	elif n.has_meta(&"streak_by"):
		by = n.get_meta(&"streak_by")
	return by if is_instance_valid(by) else n

## Is it the player of this machine who is told off for what `n` does? He himself, whatever
## he is sat in, and whatever he has sent for.
func is_his(n: Node) -> bool:
	var by: Node = whose(n)
	if by == null:
		return false
	if by is StreakHand:
		return (by as StreakHand).callsign == ""
	if by == fight.player or by == caller():
		return true
	return fight.world != null and (by == fight.world.get("tank")
		or by == fight.world.get("called_gunship") or by == fight.world.get("cqb_tel"))

## What can only be done by a man standing in the street.
const FOOT_STREAKS := ["jugg", "dogs", "sentry", "vest", "hmg"]
var _picking := false
var pick_at := Vector3.ZERO

## Seconds from the call to the last of it landing, and one more to see it.
const MARK_SECONDS := {"tacnuke": 14.0, "stratnuke": 22.0, "strike": 30.0,
	"mortar": 20.0, "missile": 50.0}
var _pick_node: Node = null

## Bomblets of a carpet so far: some of them are drawn with a lamp, or heard.
var _carpet_n := 0

func _init(w: CqbMatch) -> void:
	fight = w

## A kill by this machine's player: the points, one more in the run, and
## whatever rung of the ladder he carries that reaches.
func earn(head: bool) -> void:
	points += 150 if head else 100
	streak += 1
	var carried: Array = chosen_streaks()
	var top := 1
	for k0 in carried:
		top = maxi(top, int(k0["at"]))
	for k in carried:
		# the ladder comes round again after the top rung of what he carries
		if (streak - 1) % top + 1 == int(k["at"]):
			bank[k["id"]] = int(bank[k["id"]]) + 1
			Sim.report("%d in a row — %s ready, press %d" % [streak, String(k["name"]),
				int(k["key"])], Sim.Ev.GOOD)
			Sfx.play_ui(fight.world, "killmark", -4.0, 0.7)

## Warheads still on their way down, freed with the match: they belong to the
## world, not to it.
func drop_warheads() -> void:
	for nk in nukes:
		if nk.size() > 6 and is_instance_valid(nk[6]):
			(nk[6] as Node).queue_free()

## The carried ones, cheapest first, each with the key that spends it.
static func chosen_streaks() -> Array:
	var out: Array = []
	for k in STREAK_POOL:
		if streak_pick.has(String(k["id"])):
			out.append((k as Dictionary).duplicate())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["at"]) < int(b["at"]))
	for i in out.size():
		out[i]["key"] = 4 + i
	return out

## Is it Western kit `side` flies? Ours is our own country's, theirs the other lot's.
static func _western(side: int) -> bool:
	return ["usa", "uk", "france"].has(Sim.home_faction) == (side == 0)

## What flies a strike for `side`, and a run of smoke or phosphorus.
static func _striker(side := 0) -> String:
	return "a10" if _western(side) else "su35"

## What comes down a line with its guns. (A player's A-10 GUN RUN is A-10s, whoever he is.)
static func gunner(side := 0) -> String:
	return "a10" if side == 0 else _striker(side)

static func bomber(side := 0) -> String:
	return "b2" if side == 0 or _western(side) else "h20"

static func attack_heli(side := 0) -> String:
	return "ah64" if _western(side) else "mi28"

static func lookout(side := 0) -> String:
	return "mq9" if side == 0 or _western(side) else "orion"

## What `id` would bring into the sky for `side`, as it would be put together for it
## (`JetFactory.bespeak`), or nothing.
static func airframe_of(id: String, side := 0) -> Dictionary:
	match id:
		"strike", "smoke", "wp":
			return CarpetRun.loaded(_striker(side), "gbu32")
		"carpet":
			return CarpetRun.loaded(bomber(side), "cbu97")
		"swarm":
			return CarpetRun.loaded("c130", "cbu97")
		"strafe":
			return JetSpec.get_spec(gunner(side))
		"heli":
			return JetSpec.get_spec(attack_heli(side))
		"gunship":
			return JetSpec.get_spec("ac130")
		"chopper":
			return JetSpec.get_spec("ah64g")
		"uav":
			return JetSpec.get_spec(lookout(side))
	return {}

## A low pass down a line letting canisters go every `step` metres: smoke or
## white phosphorus, instead of bombs. The run is a `CarpetRun`, so the map
## has the aircraft coming in and the canisters falling.
func _payload_run(what: String, a: Vector3, b: Vector3, label: String, step: float) -> CarpetRun:
	var r := CarpetRun.new()
	r.payload = what
	r.spec_id = _striker(_side())
	r.label = label
	r.speed = 140.0
	r.height = 90.0
	r.spacing = step
	r.longest = maxf(a.distance_to(b), 10.0)
	r.run_in = 2600.0
	r.cluster = false
	r.load_weapon = "gbu32"
	r.min_bombs = 2
	r.max_bombs = 24
	r.from = Vector3(a.x, fight._ground(a.x, a.z), a.z)
	r.to = Vector3(b.x, fight._ground(b.x, b.z), b.z)
	_send(r)
	return r

## What a ride costs on the deploy screen in a ground or combined fight. A
## vehicle or an aircraft was free for the asking, so a combined fight opened
## with everybody in the air; now it is earned, the lighter things first.
static func ride_cost(what: String) -> int:
	if what == "foot" or what == "":
		return 0
	if what.begins_with("veh:"):
		var kd: Dictionary = VehicleSpec.KINDS.get(what.substr(4), {})
		return {"lav": 200, "ifv": 400, "spaag": 400, "mbt": 600}.get(
			String(kd.get("class", "")), 500)
	return 900 if JetSpec.is_rotary(what) else 1200

## Where the player is looking, on the ground or a wall.
func _mark() -> Vector3:
	var eye_cam: Camera3D = fight.player.cam if is_instance_valid(fight.player) and is_instance_valid(fight.player.cam) \
		else fight.get_viewport().get_camera_3d()
	if eye_cam == null:
		return Vector3.INF
	var eye: Vector3 = eye_cam.global_position
	var look: Vector3 = -eye_cam.global_transform.basis.z
	var d: float = Firearm.sight_range(eye, look, 500.0)
	if d >= 499.0:
		return Vector3.INF
	var p: Vector3 = eye + look * d
	return Vector3(p.x, fight._ground(p.x, p.z), p.z)

func support(delta: float) -> void:
	# In a fight on foot what goes off is meant for the other side, and does nothing to the
	# men of whoever set it off: each burst says whose it is (`Effects.burst_by`). It was all
	# taken to have been called down by the player, and spared his side and no other.
	# With armour about that stops being true: a shell is a shell, whoever
	# fired it and whoever is standing where it lands.
	Effects.takes_sides = not fight.armour and not CqbMatch.scripted
	# (In a mission it is the story's, and none of it is meant for ours.)
	var told: bool = CqbMatch.scripted and not fight.armour
	Effects.credit = fight.player if told and is_instance_valid(fight.player) else null
	Effects.spare_team = 0 if told else -1
	for s: int in uavs:
		uav_left[s] = maxf(float(uav_left[s]) - delta, 0.0)
		if not is_instance_valid(uavs[s]):
			continue
		if float(uav_left[s]) <= 0.0:
			(uavs[s] as Node).queue_free()
			uavs[s] = null
		else:
			_look_down(s, delta)
	var still: Array = []
	for nk in nukes:
		nk[0] = float(nk[0]) - delta
		var rv: Node3D = nk[6] if nk.size() > 6 and is_instance_valid(nk[6]) else null
		if float(nk[0]) > 0.0:
			still.append(nk)
			if is_instance_valid(rv):
				var pos := _warhead_at(nk)
				var dir: Vector3 = (nk[1] as Vector3) - pos
				rv.global_position = pos
				if dir.length() > 1.0:
					rv.look_at(pos + dir, Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.FORWARD)
		else:
			if is_instance_valid(rv):
				rv.queue_free()
			_nuke(nk[1], float(nk[2]), bool(nk[3]), bool(nk[7]), int(nk[8]),
				nk[9] if is_instance_valid(nk[9]) else null)
	nukes = still
	for tm in jammed:
		jammed[tm] = maxf(float(jammed[tm]) - delta, 0.0)
	for tm in emp_t:
		emp_t[tm] = maxf(float(emp_t[tm]) - delta, 0.0)
	fight._plan_tick(delta)
	if _picking and fight.world.get("map") != null and is_instance_valid(fight.world.map) \
			and not fight.world.map.pick_cb.is_valid():
		_picking = false
	var on_duty: bool = (is_instance_valid(fight.player) and fight.player.is_alive() and not fight.away) \
		or (not is_instance_valid(fight.player) and caller() != null)
	if on_duty:
		for k in chosen_streaks():
			if int(bank[k["id"]]) > 0 and Sim.tapped(StringName("weapon_%d" % int(k["key"]))):
				if AIR_STREAKS.has(String(k["id"])) and float(jammed[0]) > 0.0:
					Sim.report("jammed — nothing goes up for another %d seconds" % int(float(jammed[0])),
						Sim.Ev.BAD)
					continue
				var told_x := _as_told()
				if call_in(String(k["id"])):
					bank[k["id"]] = int(bank[k["id"]]) - 1
					ServiceRecord.add("streaks")
					_share_streak(String(k["id"]), told_x)
	var keep: Array = []
	for b in bombs:
		b[0] = float(b[0]) - delta
		if float(b[0]) > 0.0:
			keep.append(b)
			continue
		bomb(b[1], float(b[2]) if b.size() > 2 else 1.0, false, "strike")
	bombs = keep

## What each side's drone sees it tells its men, every few seconds: where those of the others
## are who have no roof over them.
func _look_down(side: int, delta: float) -> void:
	_look_t[side] = float(_look_t[side]) - delta
	if float(_look_t[side]) > 0.0 or NetLink.mirroring():
		return
	_look_t[side] = UAV_LOOK
	for n in fight.enemies_of(side):
		if is_instance_valid(n) and n.is_alive() and not fight.indoors((n as Node3D).global_position):
			fight.contact(side, (n as Node3D).global_position)

## What is on its way in, for the map: everything this side has called down
## that has not arrived yet, as dictionaries the map knows how to draw.
## (Nothing of theirs but what is burning and a warhead, which concern everybody.)
##   kind   "bombs", "nuke", "plane", "missile", "drone", "mark"
##   at     where it is coming down, or where it is now if it flies
##   eta    seconds until it lands, where that is known
##   r      how far its blast reaches, in metres
##   from / to   a line it is flying along
##   head   which way it is pointing, flat
##   label  what to call it
func inbound() -> Array:
	var out: Array = []
	# Bombs and shells that have been called and not landed: grouped by where
	# they fall, so an airstrike is one mark with a countdown and not seven.
	var groups: Array = []
	for b in bombs:
		var at: Vector3 = b[1]
		var big: float = float(b[2]) if b.size() > 2 else 1.0
		var put := false
		for g in groups:
			if Vector2(at.x - (g["at"] as Vector3).x, at.z - (g["at"] as Vector3).z).length() < 70.0:
				(g["pts"] as Array).append(at)
				g["eta"] = minf(float(g["eta"]), float(b[0]))
				g["last"] = maxf(float(g["last"]), float(b[0]))
				g["r"] = maxf(float(g["r"]), 9.0 * big)
				put = true
				break
		if not put:
			groups.append({"kind": "bombs", "at": at, "pts": [at], "eta": float(b[0]),
				"last": float(b[0]), "r": 9.0 * big})
	# The mortar rounds' marks, the same way, and the rounds themselves in the
	# air.
	var live: Array = []
	var battery := Vector3.INF
	for mr in rounds:
		if not is_instance_valid(mr):
			continue
		live.append(mr)
		var m2: MortarRound = mr
		if m2.team != 0:
			continue
		battery = m2.from
		var put2 := false
		for g in groups:
			if Vector2(m2.to.x - (g["at"] as Vector3).x, m2.to.z - (g["at"] as Vector3).z).length() < 70.0:
				(g["pts"] as Array).append(m2.to)
				g["eta"] = minf(float(g["eta"]), m2.eta())
				put2 = true
				break
		if not put2:
			groups.append({"kind": "bombs", "at": m2.to, "pts": [m2.to], "eta": m2.eta(),
				"last": m2.eta(), "r": 9.0 * 0.65})
		if m2.in_air():
			out.append({"kind": "shell", "at": m2.global_position, "head": m2.vel})
	rounds = live
	if battery != Vector3.INF:
		out.append({"kind": "gun", "at": battery, "label": "MORTARS"})
	for g in groups:
		var n: int = (g["pts"] as Array).size()
		g["label"] = "BOMB" if n == 1 else ("%d ROUNDS" % n)
		out.append(g)
	for nk in nukes:
		out.append({"kind": "nuke", "at": nk[1], "eta": float(nk[0]), "r": float(nk[2]),
			"label": ("THEIR " if int(nk[8]) != 0 else "")
				+ ("STRATEGIC NUKE" if bool(nk[3]) else "TACTICAL NUKE")})
		# and the warhead itself, on its way down the track to the mark
		out.append({"kind": "missile", "at": _warhead_at(nk),
			"head": (nk[1] as Vector3) - (nk[4] as Vector3),
			"from": nk[4], "to": nk[1], "label": "WARHEAD", "eta": float(nk[0])})
	# armour he had dropped, where it is now
	for v in fight.get_tree().get_nodes_in_group("vehicles"):
		var tv := v as Tank
		if tv != null and tv.alive and tv.team == 0 and tv.has_meta("dropped"):
			out.append({"kind": "mark", "at": tv.global_position, "r": 6.0,
				"label": "YOUR %s" % tv.display_name().to_upper()})
	for n2 in fight.world.get_children():
		if n2 is CalledIn and (n2 as CalledIn).team != 0 and not (n2 is NapalmStrike):
			continue
		if n2 is CarpetRun and is_instance_valid(n2):
			var cr := n2 as CarpetRun
			out.append({"kind": "plane", "at": cr.global_position, "head": cr._dir,
				"from": cr.from, "to": cr.to, "label": cr.label,
				"eta": cr.until_first(), "gone": cr.until_gone()})
		elif n2 is GunRun and is_instance_valid(n2):
			var gr2 := n2 as GunRun
			out.append({"kind": "plane", "at": gr2.lead_at(), "head": gr2._dir,
				"from": gr2.from, "to": gr2.to, "label": "A-10 GUN RUN",
				"eta": gr2.until_fire()})
		elif n2 is CarpetBomb and is_instance_valid(n2):
			out.append({"kind": "falling", "at": (n2 as Node3D).global_position})
		# what this side has put on the ground and in the air besides
		elif n2 is SmokeScreen and is_instance_valid(n2):
			var ss := n2 as SmokeScreen
			out.append({"kind": "area", "at": ss.from.lerp(ss.to, 0.5), "from": ss.from,
				"to": ss.to, "label": "SMOKE", "tint": Color(0.75, 0.78, 0.8)})
		elif n2 is NapalmStrike and is_instance_valid(n2):
			var ns2 := n2 as NapalmStrike
			out.append({"kind": "area", "at": ns2.from.lerp(ns2.to, 0.5), "from": ns2.from,
				"to": ns2.to, "label": "BURNING", "tint": Color(1.0, 0.45, 0.15)})
		elif n2 is SupplyCrate and is_instance_valid(n2) and (n2 as SupplyCrate).team == 0:
			var sc2 := n2 as SupplyCrate
			var falling: bool = not sc2.is_in_group("pickups")
			out.append({"kind": "mark", "at": sc2.target, "r": 4.0,
				"label": ("SUPPLY" if sc2.kind == "supply" else "VESTS") + (
					"  %ds" % int(ceil((sc2.global_position.y - sc2.target.y) / SupplyCrate.FALL_SPEED))
					if falling else "")})
		elif n2 is VehicleDrop and is_instance_valid(n2) and is_instance_valid((n2 as VehicleDrop).vehicle) \
				and (n2 as VehicleDrop).vehicle.team == 0:
			var vt: Tank = (n2 as VehicleDrop).vehicle
			out.append({"kind": "mark", "at": vt.global_position, "r": 6.0,
				"label": "%s  %ds" % [vt.display_name().to_upper(),
					int(ceil((vt.global_position.y - (n2 as VehicleDrop)._ground) / VehicleDrop.SINK))]})
		elif n2 is GunPost and is_instance_valid(n2) and (n2 as GunPost).team == 0 \
				and (n2 as GunPost).alive and not (n2 as GunPost).ghost:
			out.append({"kind": "gun", "at": (n2 as Node3D).global_position,
				"label": "HMG %d" % (n2 as GunPost).rounds})
		elif n2 is SentryTurret and is_instance_valid(n2) and (n2 as SentryTurret).team == 0 \
				and (n2 as SentryTurret).alive:
			out.append({"kind": "gun", "at": (n2 as Node3D).global_position,
				"label": "SENTRY %d" % (n2 as SentryTurret).rounds})
		elif n2 is Switchblade and is_instance_valid(n2):
			var swd := n2 as Switchblade
			var st_d: Dictionary = {"kind": "drone", "at": swd.global_position, "head": swd.vel,
				"label": "SWITCHBLADE"}
			if is_instance_valid(swd._target):
				st_d["to"] = swd._target.global_position
			out.append(st_d)
		elif n2 is AttackDog and is_instance_valid(n2) and (n2 as AttackDog).alive \
				and (n2 as AttackDog).team == 0:
			out.append({"kind": "unit", "at": (n2 as Node3D).global_position, "label": "K9"})
		elif n2 is AIHeli and is_instance_valid(n2) and (n2 as AIHeli).arena == fight \
				and (n2 as AIHeli).team == 0:
			out.append({"kind": "plane", "at": (n2 as Node3D).global_position,
				"head": (n2 as AIHeli).linear_velocity, "label": "GUNSHIP",
				"eta": maxf((n2 as AIHeli).patrol_t, 0.0)})
		elif n2 is AIGunship and is_instance_valid(n2) and (n2 as AIGunship).team == 0 and (n2 as AIGunship).alive:
			out.append({"kind": "plane", "at": (n2 as Node3D).global_position,
				"head": (n2 as AIGunship).linear_velocity, "label": "AC-130"})
		elif n2 is FireMission and is_instance_valid(n2):
			out.append({"kind": "mark", "at": (n2 as FireMission).mark, "r": 25.0,
				"label": "FIRE MISSION", "eta": -1.0})
		elif n2 is CruiseMissile:
			var cm2 := n2 as CruiseMissile
			out.append({"kind": "missile", "at": cm2.global_position, "head": cm2.vel,
				"to": cm2.target, "label": "CRUISE MISSILE",
				"eta": cm2.global_position.distance_to(cm2.target) / maxf(cm2.vel.length(), 1.0)})
	if uav != null:
		out.append({"kind": "drone", "at": uav.global_position, "head": uav.linear_velocity,
			"r": UavDrone.RADIUS, "mid": uav._mid, "label": "UAV %ds" % int(uav_t)})
	var ship: Variant = fight.world.get("called_gunship")
	if ship != null and is_instance_valid(ship):
		var sh := ship as Node3D
		out.append({"kind": "plane", "at": sh.global_position,
			"head": (sh as Aircraft).linear_velocity, "label": "GUNSHIP"})
	var tel: Variant = fight.world.get("cqb_tel")
	if tel != null and is_instance_valid(tel) and float(fight.world.get("cqb_tel_t")) > 0.0:
		var t := tel as Tank
		if t.map_target != Vector3.INF:
			out.append({"kind": "mark", "at": t.map_target, "r": 25.0,
				"label": "FIRE MISSION", "eta": -1.0})
		# where it is firing from, so the rounds are seen coming from somewhere
		out.append({"kind": "gun", "at": t.global_position, "label": t.display_name().to_upper()})
		for m in fight.get_tree().get_nodes_in_group("missiles"):
			if is_instance_valid(m) and (m as Node).get("shooter") == t:
				out.append({"kind": "missile", "at": (m as Node3D).global_position,
					"head": (m as Node).get("vel"), "to": t.map_target, "label": ""})
		# A rocket launcher's rounds are shells, not missiles: the M270 lays a
		# ripple of them, and none of it was on the map until it had landed.
		for sh2 in fight.get_tree().get_nodes_in_group("shells"):
			if is_instance_valid(sh2) and (sh2 as Node).get("shooter") == t:
				out.append({"kind": "shell", "at": (sh2 as Node3D).global_position,
					"head": (sh2 as Node).get("vel")})
	return out

## This machine's player, as he calls something in: the man on foot, or whatever he is
## crewing -- a tank in a ground fight, an aeroplane over a combined one. Streaks were only ever
## called by the man on foot, so in either of those, where you spend most of
## the match, the keys did nothing and the kills earned nothing.
func caller() -> Node3D:
	if is_instance_valid(fight.player):
		return fight.player
	if fight.world != null:
		var t: Variant = fight.world.get("tank")
		if t != null and is_instance_valid(t) and bool(t.get("alive")):
			return t
		var p: Variant = fight.world.get("player")
		if p != null and is_instance_valid(p) and not bool(fight.world.get("on_foot")) \
				and bool(p.get("active")) and p.is_alive():
			return p
	return null

## The ATTACK HELICOPTER, for `team` (this machine's frame), in from `back`
## of the town. Called here for the player, by one of the men, or by the host for a player on
## another machine; `by` answers for whoever it kills. `low`: one of the men's CHOPPER GUNNER,
## the same machine flown closer in.
func spawn_streak_heli(team: int, back: Vector3, by: StreakHand = null, low := false) -> AIHeli:
	var h := AIHeli.new()
	h.setup(attack_heli(team))
	h.team = team
	h.name = "Gunship"
	h.close_in = low
	h.set_meta("streak", "chopper" if low else "heli")
	if by != null:
		h.set_meta(&"streak_by", by)
	h.arena = fight
	h.patrol_t = HELI_TIME
	var c3 := Vector3(fight.centre.x, fight._ground(fight.centre.x, fight.centre.y), fight.centre.y)
	h.home = c3
	# Two or three called up together all came in down the same line, from
	# the same point, to the same height on the same circle, and flew into
	# each other. Each now comes in on a bearing of its own, works a step
	# higher than the last, and takes its own place round the orbit.
	var up: Array = streak_helis()
	back = spread_in(c3, back, up)
	var slot: int = up.size()
	h.station_alt = 140.0 + HELI_STACK * float(slot % 3)
	h.stack = HELI_STACK * float(slot % 3)
	h.lane = back
	fight.world.add_child(h)
	if not up.is_empty():
		h.set("_phase", float((up[0] as AIHeli).get("_phase")) + TAU * float(slot % 3) / 3.0 + 0.4 * floorf(slot / 3.0))
	# In from behind him, from far enough out to be seen and heard coming. Put
	# down six hundred metres off it was simply there; it now flies in at a
	# transit speed and its time on station starts when it arrives, so the trip
	# costs none of it.
	var at: Vector3 = c3 + back * HELI_IN
	at.y = fight._ground(at.x, at.z) + AIHeli.NAP_AGL
	h.global_transform = Transform3D(Basis.looking_at(-back, Vector3.UP), at)
	h.linear_velocity = -back * 50.0
	h.inbound = true
	return h

## Height between one called helicopter's working station and the next.
const HELI_STACK := 45.0
## How far apart, as a bearing from the town, two run in.
const LANE_GAP := 0.5

## The attack helicopters called up over this fight and still flying, either
## side's, and the chopper gunner if one is up.
func streak_helis() -> Array:
	var out: Array = []
	for n in fight.get_tree().get_nodes_in_group("bandits"):
		if n is AIHeli and is_instance_valid(n) and not (n as Node).is_queued_for_deletion() \
				and (n as AIHeli).arena == fight and (n as AIHeli).alive:
			out.append(n)
	return out

## `back` (the way out from `centre` it is to come in from), turned off until
## the line in is clear of everything else already called up over the fight
## (`others`): the first of the bearings either side of it, by turns further
## out, with nothing on it or near it; the most open one if every one has.
static func spread_in(centre: Vector3, back: Vector3, others: Array) -> Vector3:
	var bearings: Array = []
	for o in others:
		if not is_instance_valid(o):
			continue
		var r: Vector3 = (o as Node3D).global_position - centre
		r.y = 0.0
		if r.length() > 60.0:
			bearings.append(atan2(r.x, r.z))
	if bearings.is_empty():
		return back
	var b0: float = atan2(back.x, back.z)
	var best: Vector3 = back
	var best_gap := -1.0
	for i in 9:
		var turn: float = LANE_GAP * ceilf(i / 2.0) * (1.0 if i % 2 == 1 else -1.0)
		var b: float = b0 + turn
		var gap := PI
		for ob in bearings:
			gap = minf(gap, absf(wrapf(b - float(ob), -PI, PI)))
		if gap >= LANE_GAP * 0.9:
			return Vector3(sin(b), 0.0, cos(b))
		if gap > best_gap:
			best_gap = gap
			best = Vector3(sin(b), 0.0, cos(b))
	return best

## All that another machine needs to be told of a call to draw it there. Asked for before the
## call is made: what takes two picks forgets the first as it goes, and a gun run or a carpet
## that was told of afterwards had no beginning, and was never seen by anybody else.
func _as_told() -> Dictionary:
	return {"cpos": _where(), "cyaw": _who_yaw(), "strafe": strafe_from, "carpet": carpet_from,
		"wp": wp_from, "smoke": _smoke_from}

func _share_streak(which: String, x: Dictionary) -> void:
	if PICTURED.has(which) and Sim.net != null and Sim.net.active:
		Sim.net.launches.share_streak(which, pick_at, x, _side(), _by().callsign)

## What a streak is called, by its id or by a call's ("strike_at").
static func name_of(which: String) -> String:
	var id: String = which.trim_suffix("_at") if which != "spectre" else "gunship"
	for k in STREAK_POOL:
		if String(k["id"]) == id:
			return String(k["name"])
	return id.to_upper()

## `which` called in at `at` for `c`, with `x` as `_as_told` gives it (all but where he stands).
## What the player of this machine has half picked on his own map is left as it was.
func call_for(c: Call, which: String, at: Vector3, x := {}) -> bool:
	var was := [pick_at, strafe_from, carpet_from, wp_from, _smoke_from]
	var was_mute: bool = Sim.mute_reports
	pick_at = at
	strafe_from = x.get("strafe", Vector3.INF)
	carpet_from = x.get("carpet", Vector3.INF)
	wp_from = x.get("wp", Vector3.INF)
	_smoke_from = x.get("smoke", Vector3.INF)
	_for = c
	Sim.mute_reports = true
	var told := _as_told()
	var done: bool = call_in(which)
	if done and not c.picture:
		_share_streak(which, told)
	Sim.mute_reports = was_mute
	_for = null
	pick_at = was[0]
	strafe_from = was[1]
	carpet_from = was[2]
	wp_from = was[3]
	_smoke_from = was[4]
	return done

## Somebody on another machine called a strike: the same strike, run here as
## a picture -- the aircraft, the bombs, the cloud -- with nothing in it that
## hurts anybody. The damage is dealt on the caller's machine, and reaches
## everyone through the hits it reports, the same as his rifle's.
func call_picture(which: String, at: Vector3, x: Dictionary, who: String, friendly: bool) -> void:
	if not PICTURED.has(which):
		return
	var c := Call.new()
	c.side = 0 if friendly else 1
	c.from = x.get("cpos", at)
	c.yaw = float(x.get("cyaw", 0.0))
	c.picture = true
	call_for(c, which, at, x)
	tell_of(c.side, who, which)

## Everybody here is told that something of `side`'s is on its way, and whose it is.
static func tell_of(side: int, who: String, which: String) -> void:
	Sim.report("%s called in: %s" % [who, name_of(which)], Sim.Ev.GOOD if side == 0 else Sim.Ev.BAD)

func call_in(id: String) -> bool:
	if _for == null:
		if caller() == null:
			return false
		if not is_instance_valid(fight.player) and FOOT_STREAKS.has(id):
			Sim.report("%s — only on foot" % id.to_upper(), Sim.Ev.BAD)
			return false
	match id:
		"armour":
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				fight.world.map.pick("ARMOUR DROP", func(p: Vector3): picked("armour", p))
			return false
		"armour_at":
			if not fight.world.has_method("_spawn_tank"):
				return false
			var kind: String = "m1a2" if _side() == 0 or _western(_side()) else "t90"
			for k in VehicleSpec.KINDS if _side() == 0 else {}:
				var kd: Dictionary = VehicleSpec.KINDS[k]
				if String(kd.get("class", "")) == "mbt" and String(kd.get("faction", "")) == Sim.home_faction:
					kind = k
					break
			var at: Vector3 = Vector3(pick_at.x, fight._ground(pick_at.x, pick_at.z), pick_at.z)
			var tk: Tank = fight.world._spawn_tank(at, _who_yaw(), _side(), kind)
			if not is_instance_valid(tk):
				return false
			var vd := VehicleDrop.new()
			vd.vehicle = tk
			vd.crewed = _for != null
			fight.world.add_child(vd)
			_made(vd)
			Sim.report("armour inbound — a %s under canopies, about %d seconds" % [
				tk.display_name(), int(VehicleDrop.FROM / VehicleDrop.SINK)], Sim.Ev.GOOD)
			return true
		"heli":
			var back := Vector3(sin(_who_yaw()), 0.0, cos(_who_yaw()))
			if NetLink.mirroring():
				# The host flies it, on our side, so everyone sees the same
				# helicopter: one flown here would be on this screen only.
				Sim.net.launches.request_heli(back)
			else:
				_made(spawn_streak_heli(_side(), back, _by()))
			Sim.report("gunship inbound from behind you — over the town in about %d seconds" % int(
				(HELI_IN - AIHeli.ON_STATION) / 55.0 + 2.0), Sim.Ev.GOOD)
			return true
		"jugg":
			if not is_instance_valid(fight.player) or fight.player.juggernaut:
				return false
			fight.player.suit_up()
			Sim.report("juggernaut — %d of armour and a minigun; no sprinting" % int(Walker.JUGG_ARMOUR),
				Sim.Ev.GOOD)
			return true
		"dogs":
			var dc: Vector3 = _where()
			for i in 3:
				var dg := AttackDog.new()
				dg.team = _side()
				dg.arena = fight
				dg.owner_node = _by()
				dg.slot = i
				fight.world.add_child(dg)
				var off := Vector3(cos(TAU * i / 3.0) * 1.2, 0.0, sin(TAU * i / 3.0) * 1.2)
				dg.global_position = Vector3(dc.x + off.x, fight._ground(dc.x + off.x, dc.z + off.z), dc.z + off.z)
			Sim.report("dogs loose — three of them, after the nearest of theirs", Sim.Ev.GOOD)
			return true
		"swarm":
			# A transport over him, and four off its ramp as it passes.
			var c: Vector3 = _where()
			var fwd_s := Vector3(-sin(_who_yaw()), 0.0, -cos(_who_yaw()))
			var run := CarpetRun.new()
			run.payload = "drones"
			run.drone_centre = c
			run.spec_id = "c130"
			run.label = "SWITCHBLADES"
			run.speed = 120.0
			run.height = 320.0
			run.spacing = 25.0
			run.longest = 75.0
			run.run_in = 3000.0
			run.cluster = false
			run.min_bombs = 4
			run.max_bombs = 4
			var sa: Vector3 = c - fwd_s * 40.0
			var sb2: Vector3 = c + fwd_s * 35.0
			run.from = Vector3(sa.x, fight._ground(sa.x, sa.z), sa.z)
			run.to = Vector3(sb2.x, fight._ground(sb2.x, sb2.z), sb2.z)
			_send(run)
			Sim.report("switchblades inbound — a transport over you in about %d seconds, four off the ramp" % int(run.eta),
				Sim.Ev.GOOD)
			return true
		"wp":
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				wp_from = Vector3.INF
				fight.world.map.pick("WHITE PHOSPHORUS — click where the strip STARTS", func(p: Vector3):
					wp_from = p
					fight.world.map.pick("WHITE PHOSPHORUS — click where it ENDS",
						func(q: Vector3): picked("wp", q)))
			return false
		"wp_at":
			var a: Vector3 = wp_from if wp_from != Vector3.INF else pick_at
			var run: Vector3 = pick_at - a
			run.y = 0.0
			if run.length() < 3.0:
				# one click: across his line to it, sixty metres
				var look2 := Vector3(pick_at.x - _where().x, 0.0, pick_at.z - _where().z).normalized()
				var across2: Vector3 = look2.cross(Vector3.UP).normalized()
				a = pick_at - across2 * 30.0
				run = across2 * 60.0
			var bw: Vector3 = a + run.normalized() * minf(run.length(), WP_MAX)
			var wr := _payload_run("wp", a, bw, "WHITE PHOSPHORUS", NapalmStrike.STEP)
			wp_from = Vector3.INF
			Sim.report("white phosphorus run inbound — about %d seconds, keep out of the line" % int(wr.eta),
				Sim.Ev.GOOD)
			return true
		"emp":
			var e_at: Vector3 = _where()
			var killed: int = emp_burst(e_at, _side(), _by())
			# and on every other machine, which each take out what they run
			if Sim.net != null and Sim.net.active:
				Sim.net.launches.share_emp(e_at, _side(), _by().callsign)
			Sim.report("EMP — their sights and electronics are dead for a minute%s" % (
				"; %d of their systems knocked out" % killed if killed > 0 else ""), Sim.Ev.GOOD)
			return true
		"sentry":
			if not _set_down(SentryTurret.new(), 1.4, 0.4, "no room to set it down here"):
				return false
			Sim.report("sentry up — it watches %d degrees either side of where you faced" % int(rad_to_deg(SentryTurret.ARC)),
				Sim.Ev.GOOD)
			return true
		"hmg":
			# the pivot ahead of him, so he is already stood behind the grips
			var gp := GunPost.new()
			if not _set_down(gp, GunPost.SEAT, GunPost.BAG_R + 0.2, "no room for the sandbags here"):
				return false
			if _for == null:
				fight.player.man_post(gp)
			Sim.report("HMG up — %d degrees either side; U to get off it and back on" % int(
				rad_to_deg(GunPost.POST_ARC)), Sim.Ev.GOOD)
			return true
		"cuav":
			jam(1 - _side())
			if Sim.net != null and Sim.net.active:
				Sim.net.launches.share_jam(_side(), _by().callsign)
			Sim.report("counter-UAV up — their map is noise and their air is grounded for %d seconds"
				% int(JAM_TIME), Sim.Ev.GOOD)
			return true
		"smoke":
			# two picks, like the carpet: where the screen starts and ends
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				_smoke_from = Vector3.INF
				fight.world.map.pick("SMOKE — click where the screen STARTS", func(p: Vector3):
					_smoke_from = p
					fight.world.map.pick("SMOKE — click where it ENDS",
						func(q: Vector3): picked("smoke", q)))
			return false
		"supply", "vest":
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				var title: String = {"supply": "SUPPLY DROP", "vest": "BALLISTIC VEST DROP"}[id]
				fight.world.map.pick(title, func(p: Vector3): picked(id, p))
			return false
		"smoke_at":
			# Laid by an aircraft down the line he drew: a canister every few
			# metres, each a bank of smoke where it lands. A single click lays
			# it across his line to the mark, sixty metres wide.
			var sa: Vector3 = _smoke_from
			var sb: Vector3 = pick_at
			if sa == Vector3.INF or sa.distance_to(sb) < 3.0:
				var look := Vector3(pick_at.x - _where().x, 0.0, pick_at.z - _where().z)
				look = look.normalized() if look.length() > 2.0 else Vector3(-sin(_who_yaw()), 0.0, -cos(_who_yaw()))
				var across: Vector3 = look.cross(Vector3.UP).normalized()
				sa = pick_at - across * 30.0
				sb = pick_at + across * 30.0
			var run_s: Vector3 = sb - sa
			run_s.y = 0.0
			sb = sa + run_s.normalized() * minf(run_s.length(), SMOKE_MAX)
			var sr := _payload_run("smoke", sa, sb, "SMOKE", SmokeScreen.SPACING)
			_smoke_from = Vector3.INF
			Sim.report("smoke run inbound — canisters down your line in about %d seconds" % int(sr.eta),
				Sim.Ev.GOOD)
			return true
		"supply_at", "vest_at":
			var cr := SupplyCrate.new()
			cr.kind = "supply" if id == "supply_at" else "vest"
			cr.team = _side()
			cr.target = Vector3(pick_at.x, fight._ground(pick_at.x, pick_at.z), pick_at.z)
			fight.world.add_child(cr)
			_made(cr)
			Sim.report("%s inbound — under a parachute, about %d seconds" % [
				"supply drop" if cr.kind == "supply" else "vest drop",
				int(SupplyCrate.FALL_FROM / SupplyCrate.FALL_SPEED)], Sim.Ev.GOOD)
			return true
		"uav":
			var up: int = _side()
			uav_left[up] = UAV_TIME
			# A drone, in the sky, where it can be seen and shot at: the map
			# shows what it sees for as long as it is still flying.
			if not is_instance_valid(uavs[up]):
				var dr := UavDrone.new()
				dr.arena = fight
				dr.team = up
				dr.name = "UAV"
				uavs[up] = dr
				fight.world.add_child(dr)
				dr.station(_middle(), _bearing())
			_made(uavs[up])
			Sim.report("UAV overhead — hostiles on the map for %d seconds, unless they shoot it down" % int(UAV_TIME), Sim.Ev.GOOD)
			return true
		"tacnuke", "stratnuke":
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				fight.world.map.pick("TACTICAL NUKE" if id == "tacnuke" else "STRATEGIC NUKE",
					func(p: Vector3): picked(id, p))
			return false
		"tacnuke_at":
			var at3: Vector3 = pick_at
			add_nuke(12.0, Vector3(at3.x, fight._ground(at3.x, at3.z), at3.z), TAC_LETHAL, false)
			Sim.report("TACTICAL NUKE inbound — twelve seconds, get eighty metres clear of the mark", Sim.Ev.BAD)
			# No warm-up copy of the cloud. One was put four metres in front of
			# the camera here to have its shaders built early, and the raymarch
			# filling the screen was itself a 2.7 second frame; the engine
			# builds them without stopping now (`--stalltest=tacnuke`).
			Sfx.play_at(fight.world, "roar", at3 + Vector3(0, 900, 0), 9.0, 0.7, 9000.0)
			return true
		"stratnuke_at":
			var at4: Vector3 = pick_at
			add_nuke(20.0, Vector3(at4.x, fight._ground(at4.x, at4.z), at4.z), STRAT_LETHAL, true)
			Sim.report("STRATEGIC NUKE inbound — twenty seconds. It has been an honour.", Sim.Ev.BAD)
			Sfx.play_at(fight.world, "roar", at4 + Vector3(0, 2000, 0), 10.0, 0.55, 12000.0)
			return true
		"strike":
			# On the map, not down the sights: what you want hit is usually
			# round a corner, which is why you are calling for it.
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				fight.world.map.pick("AIRSTRIKE", func(p: Vector3): picked("strike", p))
				return false
			return false
		"strike_at":
			var at: Vector3 = pick_at
			# A pair of strike jets down the line from him to the mark, low and
			# fast, with a stick of bombs walked through it. It was seven bombs
			# on a timer and the sound of a jet: nothing came over, and nothing
			# was on the map until the bombs were.
			var run := Vector3(at.x - _where().x, 0.0, at.z - _where().z)
			run = run.normalized() if run.length() > 1.0 else Vector3(-sin(_who_yaw()), 0.0, -cos(_who_yaw()))
			var by: String = _striker(_side())
			var sr := CarpetRun.new()
			sr.spec_id = by
			sr.label = "AIRSTRIKE"
			sr.speed = 210.0
			sr.height = 320.0
			sr.spacing = 13.0
			sr.longest = 100.0
			sr.run_in = 2600.0
			sr.cluster = false
			sr.load_weapon = "gbu32"
			sr.min_bombs = 8
			sr.max_bombs = 8
			sr.wing = Vector3(38.0, 6.0, 34.0)
			var a0: Vector3 = at - run * 45.0
			var a1: Vector3 = at + run * 55.0
			sr.from = Vector3(a0.x, fight._ground(a0.x, a0.z), a0.z)
			sr.to = Vector3(a1.x, fight._ground(a1.x, a1.z), a1.z)
			_send(sr)
			Sim.report("airstrike inbound — a pair of %s down your line, bombs in about %d seconds, get down" % [
				"A-10s" if by == "a10" else "Su-35s", int(sr.eta)], Sim.Ev.GOOD)
			return true
		"mortar":
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				fight.world.map.pick("MORTAR BARRAGE", func(p: Vector3): picked(id, p))
			return false
		"strafe":
			# two picks, like the carpet: where the guns open, then where they stop
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				strafe_from = Vector3.INF
				fight.world.map.pick("A-10 GUN RUN — click where the strafe STARTS", func(p: Vector3):
					strafe_from = p
					fight.world.map.pick("A-10 GUN RUN — click where it ENDS",
						func(q: Vector3): picked("strafe", q)))
			return false
		"strafe_at":
			if strafe_from == Vector3.INF:
				return false
			var gr := GunRun.new()
			gr.spec_id = gunner(_side())
			gr.from = Vector3(strafe_from.x, fight._ground(strafe_from.x, strafe_from.z), strafe_from.z)
			gr.to = Vector3(pick_at.x, fight._ground(pick_at.x, pick_at.z), pick_at.z)
			_send(gr)
			strafe_from = Vector3.INF
			Sim.report("A-10s inbound — a gun run down your line in about %d seconds" % int(gr.eta),
				Sim.Ev.GOOD)
			return true
		"mortar_at":
			# Ten rounds walked over the spot from a battery a kilometre and a
			# bit back on his side of it, each in the air on its own arc.
			var back := Vector3(_where().x - pick_at.x, 0.0, _where().z - pick_at.z)
			back = back.normalized() if back.length() > 5.0 else Vector3(sin(_who_yaw()), 0.0, cos(_who_yaw()))
			var bat: Vector3 = pick_at + back * 1300.0 + back.cross(Vector3.UP) * fight._rng.randf_range(-250.0, 250.0)
			bat.y = fight._ground(bat.x, bat.z) + 1.0
			rounds = rounds.filter(func(r: Variant) -> bool: return is_instance_valid(r))
			for i in 10:
				var off := Vector3(fight._rng.randf_range(-20, 20), 0, fight._rng.randf_range(-20, 20))
				var p: Vector3 = pick_at + off
				var mr := MortarRound.new()
				mr.from = bat + Vector3(fight._rng.randf_range(-6, 6), 0.0, fight._rng.randf_range(-6, 6))
				mr.to = MortarRound.lands_at(p.x, p.z)
				# the battery's are 120 mm: heavier on a building than a 60
				mr.blow = 1.6
				mr.blow_r = 8.0
				mr.flight = 12.0 + fight._rng.randf_range(-0.4, 0.4)
				mr.delay = i * 0.7 + fight._rng.randf_range(0.0, 0.3)
				_send(mr)
				rounds.append(mr)
			Sim.report("mortars firing — ten rounds, the first lands in twelve seconds", Sim.Ev.GOOD)
			return true
		"carpet":
			# two picks: where the carpet starts, then where it ends
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				carpet_from = Vector3.INF
				fight.world.map.pick("B-2 — click where the carpet STARTS", func(p: Vector3):
					carpet_from = p
					fight.world.map.pick("B-2 — click where the carpet ENDS",
						func(q: Vector3): picked("carpet", q)))
			return false
		"carpet_at":
			if carpet_from == Vector3.INF:
				return false
			var run := CarpetRun.new()
			run.spec_id = bomber(_side())
			run.from = carpet_from
			run.to = pick_at
			_send(run)
			carpet_from = Vector3.INF
			Sim.report("B-2 inbound — a carpet of %d along your line in about %d seconds" % [
				run.bombs, int(run.eta)], Sim.Ev.GOOD)
			return true
		"gunship":
			if fight.world.has_method("cqb_gunship") and fight.world.cqb_gunship(Vector3(fight.centre.x,
					fight._ground(fight.centre.x, fight.centre.y), fight.centre.y)):
				return true
			return false
		"spectre":
			# The gunship with a crew of its own, for one of the men.
			if is_instance_valid(gunships[_side()]):
				return false
			var gs := AIGunship.new()
			gs.arena = fight
			gs.team = _side()
			gs.owner_node = _by()
			gs.picture = _for != null and _for.picture
			gs.name = "AC-130"
			gunships[_side()] = gs
			fight.world.add_child(gs)
			gs.station(_middle(), _bearing())
			_made(gs)
			return true
		"chopper":
			if _for != null:
				# and a helicopter with one
				_made(spawn_streak_heli(_side(), Vector3(sin(_who_yaw()), 0.0, cos(_who_yaw())), _by(), true))
				return true
			if fight.world.has_method("cqb_gunship") and fight.world.cqb_gunship(Vector3(fight.centre.x,
					fight._ground(fight.centre.x, fight.centre.y), fight.centre.y), "chopper"):
				return true
			return false
		"missile":
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				fight.world.map.pick("FIRE MISSION", func(p: Vector3): picked("missile", p))
			return false
		"missile_at":
			if _for != null:
				var fm := FireMission.new()
				fm.mark = Vector3(pick_at.x, fight._ground(pick_at.x, pick_at.z), pick_at.z)
				_send(fm)
				return true
			return fight.world.has_method("cqb_fire_mission") and fight.world.cqb_fire_mission(pick_at)
		"cruise":
			if is_instance_valid(cruise):
				Sim.report("one cruise missile at a time", Sim.Ev.BAD)
				return false
			if fight.world.get("map") != null and is_instance_valid(fight.world.map) and not _picking:
				_picking = true
				fight.world.map.pick("CRUISE MISSILE", func(p: Vector3): picked("cruise", p))
			return false
		"cruise_at":
			if _for == null and is_instance_valid(cruise):
				return false
			var cm := CruiseMissile.new()
			cm.target = Vector3(pick_at.x, fight._ground(pick_at.x, pick_at.z), pick_at.z)
			# in over his own shoulder, so it arrives going the way he is facing
			var back := Vector3(_where().x - pick_at.x, 0.0, _where().z - pick_at.z)
			cm.from_dir = back.normalized() if back.length() > 5.0 \
				else Vector3(sin(_who_yaw()), 0.0, cos(_who_yaw()))
			if _for == null:
				cruise = cm
			_send(cm)
			Sim.report("cruise missile launched — it is yours in about %d seconds" % int(cm.eta),
				Sim.Ev.GOOD)
			return true
	return false

## The middle of the town, on the ground; and whoever is calling, as a bearing from it.
func _middle() -> Vector3:
	return Vector3(fight.centre.x, fight._ground(fight.centre.x, fight.centre.y), fight.centre.y)

func _bearing() -> float:
	var at: Vector3 = _where()
	return atan2(at.z - fight.centre.y, at.x - fight.centre.x)

## A gun on its tripod, put down `out` metres in front of whoever is calling if there is `room`
## metres round it to stand in; `cramped` is what he is told if there is not.
func _set_down(g: SentryTurret, out: float, room: float, cramped: String) -> bool:
	var at: Vector3 = _where() + Vector3(-sin(_who_yaw()), 0.0, -cos(_who_yaw())) * out
	at.y = fight._ground(at.x, at.z)
	var why := ""
	if _for == null and not (is_instance_valid(fight.player) and fight.player.on_floor):
		why = "set it down on solid ground"
	elif Obstacles.blocks(at + Vector3(0, 0.5, 0), room) >= 0:
		why = cramped
	if why != "":
		Sim.report(why, Sim.Ev.BAD)
		g.free()
		return false
	g.team = _side()
	g.arena = fight
	g.owner_node = _by()
	g.facing = _who_yaw()
	fight.world.add_child(g)
	g.global_position = at
	_made(g)
	return true

## `side`'s map is noise for a while and nothing of theirs goes up: the others' COUNTER-UAV.
## What they have up already comes down.
func jam(side: int) -> void:
	jammed[side] = maxf(float(jammed[side]), JAM_TIME)
	uav_left[side] = 0.0
	if is_instance_valid(uavs[side]):
		(uavs[side] as Node).queue_free()
	uavs[side] = null

## An EMP going off at `at`, set off by `team` (this machine's frame), `by`
## whoever did it here if anyone. Run on every machine in a session
## (`NetLaunches.share_emp`): each takes out what it runs itself, and the rest
## goes on the machine that runs it and comes over as it always does.
##
## Everywhere, for a minute: the other side's sights and electronics, and
## nothing of theirs gets into the air. Their sentries and drones, wherever
## they are. And inside `EMP_RADIUS`: their aircraft lose everything and come
## down, their vehicles are knocked out, and whatever of theirs is coming down
## there -- shells, rockets, missiles, mortar rounds, a strike or a gun run on
## its way in, a cruise missile, a nuclear warhead -- is dead in the air and
## goes off as nothing. Returns how many things it took out.
func emp_burst(at: Vector3, team: int, by: Node = null) -> int:
	var foe: int = 1 - team
	emp_t[foe] = EMP_TIME
	jammed[foe] = maxf(float(jammed[foe]), EMP_TIME)
	Effects.emp_flash(fight.world, at)
	var net_on: bool = Sim.net != null and Sim.net.active
	var tree := fight.get_tree()
	var killed := 0
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "emp"
	# sentries and drones, wherever they are; a picture of another machine's
	# sentry is taken out there
	for grp in ["sentries", "drones"]:
		for n in tree.get_nodes_in_group(grp):
			if not is_instance_valid(n) or _side_of(n) == team:
				continue
			if (n is SentryTurret or n is Quadcopter) and n.ghost:
				continue
			# a gun a man works has no electronics to kill, nor has a dog
			if n is GunPost or n is AttackDog:
				continue
			if n.has_method("take_hit"):
				n.take_hit(100000.0, by)
			else:
				(n as Node).queue_free()
			killed += 1
	# aircraft: everything in them dead, and down they come
	var air: Array = tree.get_nodes_in_group("hittable")
	for k in ["player", "called_gunship"]:
		var a: Variant = fight.world.get(k)
		if a != null and is_instance_valid(a):
			air.append(a)
	var seen := {}
	for n in air:
		if not is_instance_valid(n) or not (n is Aircraft) or seen.has(n):
			continue
		seen[n] = true
		var ac := n as Aircraft
		if ac.ghost or not ac.alive or ac.emp_dead or ac.team == team or not _in_emp(ac.global_position, at):
			continue
		ac.emp_kill(by)
		killed += 1
	# vehicles, each by the machine that runs it
	for v in tree.get_nodes_in_group("vehicles"):
		var t := v as Tank
		if t == null or not t.alive or t.team == team or not _in_emp(t.global_position, at):
			continue
		if net_on and (t.has_meta("net_id") or (not Sim.net.is_host
				and (t.has_meta("net_unit") or t.has_meta("zone_asset")))):
			continue
		t.take_hit(1.0e6, by)
		killed += 1
	# what is coming down: rounds and missiles in the air
	for m in tree.get_nodes_in_group("missiles"):
		var ms := m as Missile
		if ms == null or ms.dead or _side_of(ms) == team:
			continue
		var going: Vector3 = ms.target.global_position if is_instance_valid(ms.target) else ms._last_aim
		if _in_emp(ms.global_position, at) or (going != Vector3.INF and _in_emp(going, at)):
			ms.take_hit(0.0, by)
			killed += 1
	for s in tree.get_nodes_in_group("shells"):
		var sh := s as GunShell
		if sh == null or _side_of(sh) == team:
			continue
		var aim: Vector3 = sh.get_meta("aim", sh.global_position)
		if _in_emp(sh.global_position, at) or _in_emp(aim, at):
			_fizzle(sh.global_position, 2.0)
			sh.queue_free()
			killed += 1
	for i in tree.get_nodes_in_group("icbm"):
		var ib := i as Icbm
		if ib == null or ib.dead or _side_of(ib) == team:
			continue
		if _in_emp(ib.global_position, at) or _in_emp(ib._mark_point(), at):
			ib._end(false)
			killed += 1
	for n2 in fight.world.get_children():
		if not is_instance_valid(n2) or (n2 as Node).is_queued_for_deletion() or _side_of(n2) == team:
			continue
		var hit := false
		if n2 is MortarRound:
			hit = _in_emp((n2 as MortarRound).to, at) or _in_emp((n2 as MortarRound).global_position, at)
		elif n2 is CarpetRun:
			hit = _in_emp((n2 as CarpetRun).to, at) or _in_emp((n2 as CarpetRun).from, at) \
				or _in_emp((n2 as CarpetRun).global_position, at)
		elif n2 is GunRun:
			hit = _in_emp((n2 as GunRun).to, at) or _in_emp((n2 as GunRun).from, at) \
				or _in_emp((n2 as GunRun).global_position, at)
		elif n2 is CarpetBomb:
			hit = _in_emp((n2 as CarpetBomb).global_position, at)
		elif n2 is CruiseMissile:
			hit = _in_emp((n2 as CruiseMissile).target, at) \
				or _in_emp((n2 as CruiseMissile).global_position, at)
		if hit:
			# dead in the air: a puff where it was, and nothing where it was going
			_fizzle((n2 as Node3D).global_position, 3.0)
			(n2 as Node).queue_free()
			killed += 1
	# nuclear warheads on their way to somewhere inside it
	var still: Array = []
	for nk in nukes:
		var side: int = int(nk[8]) if nk.size() > 8 else 0
		var body: Variant = nk[6] if nk.size() > 6 else null
		var now_at: Vector3 = _warhead_at(nk) if nk.size() > 5 else (nk[1] as Vector3)
		if side != team and (_in_emp(nk[1], at) or _in_emp(now_at, at)):
			if body != null and is_instance_valid(body):
				_fizzle((body as Node3D).global_position, 6.0)
				(body as Node).queue_free()
			Sim.report("a nuclear warhead was killed in the air by the EMP",
				Sim.Ev.GOOD if team == 0 else Sim.Ev.BAD)
			killed += 1
			continue
		still.append(nk)
	nukes = still
	KillFeed.cause = was_cause
	return killed

## What was coming down goes out, and hurts nobody.
func _fizzle(at: Vector3, size: float) -> void:
	var was: bool = Effects.mute_blast
	Effects.mute_blast = true
	Effects.explosion(fight.world, at, size, false, false)
	Effects.mute_blast = was

func _in_emp(p: Vector3, at: Vector3) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() < EMP_RADIUS

## Whose something is, in this machine's frame: its own side, or the side of whoever fired it;
## ours if nothing says (what this machine fires itself).
static func _side_of(n: Node) -> int:
	if "team" in n:
		return int(n.get("team"))
	var sh: Variant = n.get("shooter") if "shooter" in n else null
	if sh != null and is_instance_valid(sh) and "team" in sh:
		return int((sh as Node).get("team"))
	return 0

## The map came back with a place. Spend the streak on it, if it is still
## there to spend.
func picked(id: String, at: Vector3) -> void:
	_picking = false
	if int(bank.get(id, 0)) <= 0 or caller() == null:
		return
	pick_at = at
	_pick_node = null
	var told := _as_told()
	if call_in(id + "_at"):
		bank[id] = int(bank[id]) - 1
		ServiceRecord.add("streaks")
		_share_streak(id + "_at", told)
		# tell the map how long its mark is worth keeping: until the thing
		# itself has gone, or for as long as the last of it takes to land
		if fight.world.get("map") != null and is_instance_valid(fight.world.map):
			if is_instance_valid(_pick_node):
				fight.world.map.pick_life = _pick_node
			elif MARK_SECONDS.has(id):
				fight.world.map.pick_life = float(MARK_SECONDS[id])

## `side`'s drone ("uav": the picture goes with it) or gunship was shot down. `told`: on another
## machine, by which this one has been told.
func came_down(what: String, side: int, told := false) -> void:
	var of: Dictionary = uavs if what == "uav" else gunships
	var it: Variant = of[side]
	of[side] = null
	if what == "uav":
		uav_left[side] = 0.0
	if told:
		if not is_instance_valid(it):
			return
		(it as UavDrone).go_down()
	elif Sim.net != null and Sim.net.active:
		Sim.net.launches.share_down(what, side)
	var said: String = ("%s UAV is down" if what == "uav" else "%s gunship is coming down") % ("our" if side == 0 else "their")
	Sim.report(said, Sim.Ev.BAD if side == 0 else Sim.Ev.GOOD)

## The mark of a warhead on its way that whoever is stood at `p` would have to run from, or INF.
## (Nobody runs from the strategic one.)
func falls_on(p: Vector3) -> Vector3:
	var nk: Array = warhead_over(p)
	return nk[1] if not nk.is_empty() else Vector3.INF

## And the whole of what there is to know about that one (`add_nuke`), or nothing.
func warhead_over(p: Vector3) -> Array:
	for nk: Array in nukes:
		var at: Vector3 = nk[1]
		if not bool(nk[3]) and Vector2(p.x - at.x, p.z - at.z).length() < float(nk[2]) * CLEAR_OF_IT:
			return nk
	return []

## A nuclear call is not just a countdown: there is a warhead, and it comes in
## from somewhere. It used to be a timer and a ring on the map -- nothing on the
## chart and nothing in the sky until the flash. Each one now has a track, from
## well out over the caller's shoulder down to the mark, flown so it arrives on
## the timer: a short range ballistic round for the tactical, a re-entry vehicle
## from much further for the strategic.
##   [eta, at, lethal, strategic, from (with its height), total, the visible body,
##    whether that is all there is to it (a picture), whose side's, who answers for it]
func add_nuke(eta: float, at: Vector3, lethal: float, strategic: bool) -> void:
	var reach: float = 120000.0 if strategic else 24000.0
	var top: float = 70000.0 if strategic else 20000.0
	var back: Vector3 = _where() - at
	back.y = 0.0
	if back.length() < 50.0:
		var a := randf() * TAU
		back = Vector3(cos(a), 0.0, sin(a))
	var from: Vector3 = at + back.normalized() * reach + Vector3(0, top, 0)
	var rv := _warhead_body(strategic)
	fight.world.add_child(rv)
	rv.global_position = from
	nukes.append([eta, at, lethal, strategic, from, eta, rv, _for != null and _for.picture,
		_side(), _by()])

## Where a warhead is on its track now: straight down the line, so it is where
## the map says and arrives when the countdown says.
func _warhead_at(nk: Array) -> Vector3:
	var total: float = maxf(float(nk[5]), 0.01)
	var f: float = clampf(1.0 - float(nk[0]) / total, 0.0, 1.0)
	return (nk[4] as Vector3).lerp(nk[1] as Vector3, f)

static func warhead(strategic: bool) -> Mesh:
	return MeshKit.once(&"strategic warhead" if strategic else &"warhead", func() -> Mesh:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.5 if strategic else 0.4
		cone.height = 2.2 if strategic else 1.8
		cone.radial_segments = 10
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.15, 0.12)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.55, 0.25)
		m.emission_energy_multiplier = 6.0
		cone.material = m
		return cone)

## A hot re-entry body with a trail: seen as a streak coming down, and the
## glow is what you would actually see of one.
func _warhead_body(strategic: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "Warhead"
	var mi := MeshInstance3D.new()
	mi.mesh = warhead(strategic)
	mi.rotation_degrees = Vector3(-90, 0, 0)
	n.add_child(mi)
	var trail := Effects.trail_particles(Color(1.0, 0.75, 0.45), 6.0 if strategic else 4.0, 60)
	trail.emitting = true
	n.add_child(trail)
	return n

## A warhead going off at `at`. Everything that can be hurt inside `lethal`
## is, whoever's side it is on and the man who called it included; every
## building and everything standing in the street inside it comes down. The
## strategic one ends the match as well: there is nobody left to play it.
func _nuke(at: Vector3, lethal: float, strategic: bool, picture: bool, side: int, by: Node) -> void:
	var scn: Variant = fight.world.get("scenery")
	var flat := lethal * 1.2
	var _p0 := Sim.prof_at()
	if scn != null and is_instance_valid(scn) and scn.has_method("damage_area"):
		scn.damage_area(at, flat)
	else:
		Obstacles.kill_near(at, flat)
	Sim.prof_end(&"nuke.flatten", _p0)
	var _p1 := Sim.prof_at()
	for t in TownSet.live:
		if is_instance_valid(t):
			(t as TownSet).flatten(at, flat)
	Sim.prof_end(&"nuke.town", _p1)
	var _p2 := Sim.prof_at()
	Effects.mute_blast = true
	Effects.nuke(fight.world, at, lethal)
	Effects.mute_blast = false
	Sim.prof_end(&"nuke.fx", _p2)
	if picture:
		return
	var _p3 := Sim.prof_at()
	var seen := {}
	var hurt: Array = Effects.on_foot(fight.get_tree())
	hurt.append_array(fight.get_tree().get_nodes_in_group("hittable"))
	KillFeed.cause = "nuke"
	for n in hurt:
		if not is_instance_valid(n) or not (n is Node3D) or seen.has(n) \
				or not n.has_method("take_hit") or (n == fight.player and fight.away):
			continue
		seen[n] = true
		var d: float = (n as Node3D).global_position.distance_to(at)
		if d < lethal:
			n.take_hit(4000.0 * clampf(1.0 - d / lethal, 0.3, 1.0), by)
		elif d < lethal * 1.6:
			# outside it, the blast: hurt, not killed
			n.take_hit(70.0 * (1.0 - (d - lethal) / (lethal * 0.6)), by)
	KillFeed.cause = ""
	Sim.prof_end(&"nuke.hurt", _p3)
	if strategic and is_instance_valid(fight.mode) and fight.mode.running:
		var _p4 := Sim.prof_at()
		fight.mode._finish(side == 0, "STRATEGIC STRIKE")
		Sim.prof_end(&"nuke.finish", _p4)

## Whoever and whatever of the others a strike's burst at `at` has caught. `man`, `player` and
## `thing` say what somebody that many metres off takes of it: a player gets away with more than
## a man does, or he would be killed by half of what is called. Height counts for `lift` of what
## distance along the street does: a bomblet that goes off on a roof is still over the man
## under the eaves. `side_on`: a thing is as near as its nearest side, not as its middle.
## (The man who called it is hurt by it as the others are: it does not care who he is.)
func _caught(at: Vector3, of: CalledIn, lift: float, man: Callable, player: Callable,
		thing: Callable, side_on: bool) -> void:
	var side: int = of.team if of != null else 0
	var by: Node = _answers(of)
	for n in Effects.on_foot(fight.get_tree()):
		if not is_instance_valid(n) or not n.is_alive():
			continue
		var off: Vector3 = (n as Node3D).global_position - at
		var amount := 0.0
		if n is Walker:
			if not fight.away and ((n as Walker).side != side or is_his(by)):
				amount = player.call(off.length())
		elif int(n.team) == side:
			continue
		elif n is NetMan:
			amount = player.call(off.length())
		else:
			amount = man.call(Vector3(off.x, off.y * lift, off.z).length())
		if amount > 0.0:
			n.take_hit(amount, by)
	# and whatever of theirs is standing in it
	for v in fight.get_tree().get_nodes_in_group("hittable"):
		if not is_instance_valid(v) or not (v is Node3D) or v is Soldier or v is Walker or v is NetMan \
				or not v.has_method("take_hit") or not ("team" in v) or int(v.team) == side:
			continue
		var d: float = (v as Node3D).global_position.distance_to(at)
		if side_on and v.has_method("surface_gap"):
			d = maxf(float(v.call("surface_gap", at)), 0.0)
		elif side_on and v.has_method("hit_radius"):
			d = maxf(d - float(v.call("hit_radius")), 0.0)
		var takes: float = thing.call(d)
		if takes > 0.0:
			v.take_hit(takes, by)

## Who answers for what comes of `of`: null for a strike that is only the picture of one, and
## the player of this machine for what comes of nothing.
func _answers(of: CalledIn) -> Node:
	if of == null:
		return hand(0)
	return of.owner_node if is_instance_valid(of.owner_node) and not of.picture else null

## A round of thirty millimetre landing: small, many, and hard on anything with
## armour. Not `bomb` -- a cannon shell is not a bomblet, and sixty of those
## booms in two seconds is a firework display rather than a gun.
## `of` is what it came off; the player's own if nothing.
func cannon(at: Vector3, of: CalledIn = null) -> void:
	KillFeed.cause = "strafe"
	_cannon_hit(at, of)
	KillFeed.cause = ""

func _cannon_hit(at: Vector3, of: CalledIn) -> void:
	cannon_hits += 1
	var fb := Effects.Boom.new()
	fb.radius = 3.4
	fb.smoke = false
	fb.life_max = 0.35
	fb.lit = cannon_hits % 8 == 0
	fight.world.add_child(fb)
	fb.global_position = at + Vector3(0, 0.6, 0)
	if cannon_hits % 2 == 0:
		Effects.dust(fight.world, at + Vector3(0, 0.3, 0), 1.6)
	if of != null and of.picture:
		return
	_caught(at, of, 0.5,
		func(d: float) -> float: return 300.0 * clampf(1.15 - d / 6.5, 0.0, 1.0) if d < 6.5 else 0.0,
		func(d: float) -> float: return 160.0 * (1.0 - d / 5.0),
		func(d: float) -> float: return 130.0 * clampf(1.1 - d / 7.0, 0.0, 1.0) if d < 7.0 else 0.0,
		true)

## One bomb of the stick, one mortar round, or the one big bomb: `big` is
## how much bigger or smaller than a stick bomb it is, `why` what the kill feed puts it
## down to, and `of` what it was (the player's own, if nothing).
## `many` is one burst of a carpet: there are a hundred of them inside a few
## seconds, and each drawn as a bomb is -- three fireballs, two of them lamps
## reaching ninety metres, and a sound -- stopped the game while they went off
## and did less than it looked. They are drawn cheaply and hit as hard.
func bomb(at: Vector3, big := 1.0, many := false, why := "strike", of: CalledIn = null) -> void:
	KillFeed.cause = why
	_bomb_hit(at, big, many, of)
	KillFeed.cause = ""

func _bomb_hit(at: Vector3, big: float, many: bool, of: CalledIn) -> void:
	if many:
		_carpet_n += 1
		var fb := Effects.Boom.new()
		fb.radius = 6.0
		fb.smoke = false
		fb.life_max = 0.45
		fb.lit = _carpet_n % 6 == 0
		fight.world.add_child(fb)
		fb.global_position = at + Vector3(0, 1.0, 0)
		var sm := Effects.Boom.new()
		sm.radius = 7.0
		sm.tint = Color(0.20, 0.19, 0.18)
		sm.smoke = false
		sm.lit = false
		sm.life_max = 1.4
		fight.world.add_child(sm)
		sm.global_position = at + Vector3(0, 2.5, 0)
		if _carpet_n % 3 == 0:
			Sfx.play_at(fight.world, "boom", at, -4.0, randf_range(0.8, 1.1), 4500.0)
	else:
		# (the men are `_caught`; what it sets off besides, a drum or a tanker, is his as well)
		var was: Array = Effects.burst_by(_answers(of), of.team if of != null else 0)
		Effects.mute_blast = true
		Effects.explosion(fight.world, at + Vector3(0, 1.0, 0), 5.0 * big)
		Effects.he_impact(fight.world, at + Vector3(0, 0.6, 0), 4.5 * big)
		Effects.mute_blast = false
		Effects.burst_over(was)
	if of != null and of.picture:
		return                         # the look of it; the damage was dealt where it was called
	var kill_r: float = 14.0 * big
	_caught(at, of, 0.35,
		func(d: float) -> float: return 320.0 * pow(maxf(1.0 - d / kill_r, 0.0), 1.1),
		func(d: float) -> float: return 160.0 * (1.0 - d / (9.0 * big)),
		func(d: float) -> float: return 140.0 * big * (1.0 - d / (kill_r * 0.7)),
		false)
