class_name CqbMatch
extends Node3D
## Close quarters, on foot, in the middle of a town.
##
## Two squads and a few blocks of streets. Nobody has a vehicle: the fight is
## alleys, corners and whatever is lying in the road to get behind. The town's
## buildings are solid blocks, so the match brings the clutter a street fight
## needs -- barricades, wrecks, containers, and a few roofless shells you can
## actually go inside -- and takes it away again when it ends.
##
## The buildings and the clutter all live in `Obstacles`, which is what stops a
## man and a bullet alike. Routes come from a grid laid over the same field, so
## the AI walks round exactly what the player has to walk round.

const HALF := 132.0               # the arena, either side of the crossroads
const CELL := 2.0                 # route grid
const SQUAD := 6                  # a side, the player included, unless chosen otherwise
## How many a side, chosen in the hangar: ours (the player is one of them) and
## theirs. They need not be the same.
static var size_us := SQUAD
static var size_them := SQUAD
const SIZES := [2, 3, 4, 6, 8, 10, 12, 16]

static func side_size(team: int) -> int:
	return clampi(size_us if team == 0 else size_them, 1, 24)
const RESPAWN := 4.5
const KILL_GOAL := 60
## What the match is played to, chosen on the mission screen. NO_LIMIT
## plays it until you leave.
const NO_LIMIT := 0
const GOALS := [20, 30, 40, 60, 80, 100, 150, 200, NO_LIMIT]
static var kill_goal := KILL_GOAL
## Played for the three points in the town (`_points`) and not for men put down; and
## to how many (`GameMode.PAYS`).
static var by_points := false
const POINT_GOALS := [50, 100, 150, 200, 300, 400, NO_LIMIT]
static var point_goal := 200
const KITS := ["carbine", "smg", "carbine", "shotgun", "dmr", "carbine", "smg"]

## Chosen in the hangar before the match: which town.
static var town := 0
static var loadout: Array = ["carbine", "smg"]
static var quiet := false
## The classes as the player has them set up, and the one he last deployed as.
## Copies of `Firearm.CLASSES`, so the gunsmith's changes last the session.
static var classes: Array = []
static var class_pick := 0
## Whether the men of both sides earn killstreaks and send for them (`SideStreaks`), or only
## the player does.
static var ai_streaks := true
## Set from the command line, to deploy with a plain loadout instead.
static var plain := false
## Offline, the side the player chose on arriving: 0 BLUE, the bloc of the
## aeroplane picked in the hangar, or 1 RED, the other one. In a session the
## side is `NetLink.abs_side` instead and this is not read.
static var offline_side := 0
## Set while a match restarts for a change of side, so that it does not ask
## again straight away.
static var side_settled := false

## A campaign mission runs the fight (see `Campaign`): nobody is put down but
## what its script puts down, nobody comes back, and where each side goes is
## the script's to say. `campaign_kit` is what the player carries in it.
static var scripted := false
static var campaign_kit: Array = []
## ...and whether it has cans on: a mission that sends him in quietly.
static var campaign_quiet := false
## What the other side's rounds do to us, and how well they shoot: the
## campaign's difficulty.
static var enemy_dmg := 0.62
static var enemy_skill := 1.0
## Where each side is being sent, in a scripted fight. INF leaves our side on
## the player's heels and theirs to the usual plan.
var push := {0: Vector3.INF, 1: Vector3.INF}
var _scripted_n := {0: 100, 1: 100}

## Whether the player's own side (side 0 on this machine) fights with NATO
## kit. The hangar's aeroplane says, unless he chose RED offline.
static func our_nato() -> bool:
	var nato: bool = JetSpec.bloc_of(Sim.selected_jet) == "nato"
	if Sim.net == null or not Sim.net.active:
		nato = nato != (offline_side == 1)
	return nato

static func kit_classes() -> Array:
	if classes.is_empty():
		for c in Firearm.CLASSES:
			classes.append((c as Dictionary).duplicate())
	return classes

## A fight with no town under it -- on a ship's decks. Where a man can stand,
## the way from one place to another and where there is cover are asked of
## this instead of the street grid, which is laid over the ground and the
## ground there is the seabed. See `DeckPlan`.
var decks: DeckPlan = null

## Aircraft over the town as well.
var air := false
## The firing range: the town, the deploy screen and the rules of a street
## fight, and nobody else in it.
var range_mode := false

## Vehicles in the fight as well as men.
var armour := false
## A side has been sent one in a fight that began without (`tank_came`).
var tanks_in := false
var world: Node = null
var streaks := Killstreaks.new(self)
var side_streaks := SideStreaks.new(self)
var mode: GameMode = null
var centre := Vector2.ZERO
## The player's man in it, while there is one: he is cleared away when he gets
## into a vehicle or an aircraft, and an air strike of his that landed while he
## was driving stopped at the first man it hit, credited to nobody there.
var player: Walker = null:
	get:
		return player if is_instance_valid(player) else null
var soldiers: Array = []
var over := false
var kills := 0
var deaths := 0
var headshots := 0

var _nav := AStarGrid2D.new()
## The streets, for anything on tracks: [`VCELL`] metre cells.
var _vnav := AStarGrid2D.new()
var _vn := 0
const VCELL := 6.0
## Which cells of each are open, 1 or 0, as they are marked: what the pieces of
## it and the map are made from (native/src/pieces.rs), and quicker to look at
## than to ask the grids. In the men's, 2 is open with something shut beside it.
var _open := PackedByteArray()
var _vopen := PackedByteArray()
var _drive_t := 0.0
var _n := 0
var _corner := Vector2.ZERO
var _teams := {0: [], 1: []}
var _contacts := {0: [], 1: []}
var _spots: Array = []
var _queue: Array = []            # [seconds left, team, slot]
var _rng := RandomNumberGenerator.new()


var map_tex: ImageTexture = null
## The player is somewhere else for a while -- at a gun station overhead --
## and the man standing in the street is not there to be shot.
var away := false
var stats := {"props": 0, "ruins": 0, "free_cells": 0}
## What was put down and where: [kind, position, yaw].
var props: Array = []

func setup(at: Vector2, game: GameMode, owner_world: Node, town_set: TownSet) -> void:
	dressing = town_set
	centre = town_set.centre if is_instance_valid(town_set) else Vector2(snappedf(at.x, CELL), snappedf(at.y, CELL))
	mode = game
	world = owner_world
	_rng.seed = 90210
	_n = int(HALF * 2.0 / CELL)
	_corner = centre - Vector2(HALF, HALF)
	if is_instance_valid(town_set):
		props = town_set.props
		ladders = town_set.ladders
		crane_at = town_set.crane_at
		faction = town_set.faction
		biome = town_set.biome
		for k in town_set.stats:
			stats[k] = town_set.stats[k]
	if not _adopt_presurvey(town_set):
		_survey()
	_spots = [Vector3(centre.x, 0, centre.y)]
	for o in [Vector2(-64, -64), Vector2(64, -64), Vector2(-64, 64), Vector2(64, 64),
			Vector2(0, -70), Vector2(0, 70), Vector2(-100, 0), Vector2(100, 0),
			Vector2(-36, 0), Vector2(36, 0)]:
		var p: Vector3 = _free_near(Vector3(centre.x + o.x, 0, centre.y + o.y))
		if p != Vector3.INF:
			_spots.append(p)
	Sfx.have_all()
	if range_mode:
		return
	# What a man has besides his rifle, put together now and not when the first of them
	# reaches for it: several milliseconds each, and in the middle of a fight.
	for id: String in ["pistol", "makarov", "law", "rpg", "stinger", "javelin"]:
		GunModel.build(Firearm.spec(id)).free()
	if mode != null and mode.by_points:
		mode.lay_points(_points())
	# In a session the host runs both squads; this end is sent pictures of
	# them (see `adopt_ghost`).
	if NetLink.mirroring():
		return
	if scripted:
		return
	for t in [0, 1]:
		for i in side_size(t):
			if t == 0 and i == 0:
				continue                    # that one is you
			_spawn(t, i)

## Where the three points are: one before each side's own end of the town and one
## between them, off to the sides of one another so that no street looks down all
## three. Each is moved to the most open ground there is about there -- the same on
## every machine, which is only ever told whose they are.
const POINTS_AT := [Vector2(-46.0, 60.0), Vector2(0.0, 0.0), Vector2(46.0, -60.0)]
const POINT_SEEK := 20.0
func _points() -> Array:
	var out: Array = []
	for o: Vector2 in POINTS_AT:
		var mid: Vector2 = centre + o
		var best := Vector3.INF
		var most := -INF
		for dj in range(-5, 6):
			for di in range(-5, 6):
				var off := Vector2(di, dj) * (POINT_SEEK / 5.0)
				var id: Vector2i = _cell(Vector3(mid.x + off.x, 0.0, mid.y + off.y))
				if _open[id.y * _n + id.x] == 0:
					continue
				var room: float = _room(id) - off.length() * 0.008
				if room > most:
					most = room
					best = _cell_pos(id)
		out.append(best if best != Vector3.INF else _free_near(Vector3(mid.x, 0.0, mid.y)))
	return out.filter(func(p: Vector3) -> bool: return p != Vector3.INF)

## How much of the ground within a point's reach of cell `id` can be walked on, and
## walked to from there.
func _room(id: Vector2i) -> float:
	var r: int = int(GameMode.POINT_SIZE / CELL)
	var piece: int = _comp[id.y * _n + id.x]
	var had := 0
	var all := 0
	for dj in range(-r, r + 1):
		for di in range(-r, r + 1):
			if di * di + dj * dj > r * r:
				continue
			all += 1
			var q := Vector2i(id.x + di, id.y + dj)
			if q.x >= 0 and q.y >= 0 and q.x < _n and q.y < _n and _comp[q.y * _n + q.x] == piece:
				had += 1
	return float(had) / float(all)

## The route survey of a town, made while the hangar sat over it: a tenth of
## a second of grid marking that was the biggest part of the frame LAUNCH
## froze on. Taken by the match if the town is the one it is in and nothing in
## it has gone up or come down since; surveyed afresh otherwise.
static var _pre: CqbMatch = null
static var _pre_key := ""

static func _survey_key(ts: TownSet) -> String:
	return "%s|%d" % [str(ts.centre), Obstacles.edit_count()]

static func presurvey(ts: TownSet) -> void:
	if not is_instance_valid(ts) or ts.building:
		return
	var key := _survey_key(ts)
	if key == _pre_key and is_instance_valid(_pre):
		return
	if is_instance_valid(_pre):
		_pre.free()
	var m := CqbMatch.new()
	m.dressing = ts
	m.centre = ts.centre
	m._n = int(HALF * 2.0 / CELL)
	m._corner = m.centre - Vector2(HALF, HALF)
	m._survey()
	_pre = m
	_pre_key = key

func _adopt_presurvey(ts: TownSet) -> bool:
	if not is_instance_valid(_pre) or not is_instance_valid(ts) or _survey_key(ts) != _pre_key:
		return false
	_nav = _pre._nav
	_vnav = _pre._vnav
	_vn = _pre._vn
	_open = _pre._open
	_vopen = _pre._vopen
	_comp = _pre._comp
	_vcomp = _pre._vcomp
	_edit_seen = _pre._edit_seen
	map_tex = _pre.map_tex
	stats["free_cells"] = _pre.stats.get("free_cells", 0)
	stats["vehicle_cells"] = _pre.stats.get("vehicle_cells", 0)
	_pre.free()
	_pre = null
	_pre_key = ""
	return true

func _exit_tree() -> void:
	Marks.all.clear()
	Effects.credit = null
	Effects.own = null
	Effects.spare_team = -1
	Effects.takes_sides = false
	streaks.drop_warheads()

func _ground(x: float, z: float) -> float:
	return Sim.height_at(x, z)

# ------------------------------------------------------------- the ground
## The town itself -- what is standing in its streets -- is not the match's.
## It is the same `TownSet` the world puts down there in every other mode; the
## match borrows it, surveys routes through it, and leaves it where it was.
var dressing: TownSet = null
var faction := "usa"
var biome := "grass"
var crane_at := Vector3.INF
var ladders: Array = []
var site: Dictionary = {}

# -------------------------------------------------------------------- routes
func _survey() -> void:
	_nav.region = Rect2i(0, 0, _n, _n)
	_nav.cell_size = Vector2(CELL, CELL)
	_nav.offset = _corner + Vector2(CELL, CELL) * 0.5
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.update()
	# And the same again for things too wide for an alley: a coarser grid
	# that only the streets and the squares are open on. Anything a tank
	# would simply drive through does not count as in its way.
	_vn = int(HALF * 2.0 / VCELL)
	_vnav.region = Rect2i(0, 0, _vn, _vn)
	_vnav.cell_size = Vector2(VCELL, VCELL)
	_vnav.offset = _corner + Vector2(VCELL, VCELL) * 0.5
	_vnav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_vnav.update()
	_edit_seen = Obstacles.edit_count()
	# all of it shut to begin with, and what is not marked so
	_nav.fill_solid_region(_nav.region, true)
	_open.resize(_n * _n)
	_open.fill(0)
	_vopen.resize(_vn * _vn)
	_mark_men(Vector2i.ZERO, Vector2i(_n - 1, _n - 1))
	_mark_vehicles(Vector2i.ZERO, Vector2i(_vn - 1, _vn - 1))
	_marked()

## The grids marked: what is open, in what pieces, and the map of it.
func _marked() -> void:
	stats["free_cells"] = _open.size() - _open.count(0)
	stats["vehicle_cells"] = _vopen.count(1)
	_comp = Sim.native.grid_pieces(_open, _n)
	_vcomp = Sim.native.grid_pieces(_vopen, _vn)
	_paint_map()

## How far through `Obstacles.edits` the grids have been brought up to date.
var _edit_seen := 0
var _edit_t := 0.0

## Bring the route grids up to date with whatever has gone up or come down
## since they were surveyed: the rest of a town still being built as the match
## began, the heap a block leaves, a wreck. Twice a second at most; only the
## cells under what changed are looked at again.
func _refresh_routes(delta: float) -> void:
	_edit_t -= delta
	if _edit_t <= 0.0 and Obstacles.edit_count() != _edit_seen:
		_edit_t = 0.5
		_queue_routes()
	if _route_q.is_empty():
		return
	# Worked through a few milliseconds a frame. A gunship walking its forty
	# across the town is a crater and a wall or two a round, all over the
	# map, and marked in one go that was most of the arena surveyed afresh in
	# one frame -- a seventh of a second.
	var _pr := Sim.prof_at()
	var t0: int = Time.get_ticks_usec()
	while not _route_q.is_empty() and Time.get_ticks_usec() - t0 < ROUTE_BUDGET_USEC:
		var job: Array = _route_q.pop_front()
		if bool(job[0]):
			_mark_men((job[1] as Rect2i).position, (job[1] as Rect2i).end)
		else:
			_mark_vehicles((job[1] as Rect2i).position, (job[1] as Rect2i).end)
	if _route_q.is_empty():
		_marked()
	Sim.prof_end(&"cqb.routes", _pr)

## The patches of the route grids still to be marked again: [men?, cells].
var _route_q: Array = []
const ROUTE_BUDGET_USEC := 2000
## The most cells either way that are marked at a time, of the men's grid and of the
## vehicles': half a millisecond or so of either, so one big patch is not one long
## frame.
const MEN_TILE := 48
const VEHICLE_TILE := 12

func _queue_routes() -> void:
	var arena := Rect2(_corner, Vector2(HALF, HALF) * 2.0)
	var dirty: Array = []
	if _edit_seen < Obstacles.edit_base:
		dirty.append(arena)              # fallen behind: all of it
	else:
		for k in range(_edit_seen - Obstacles.edit_base, Obstacles.edits.size()):
			var r: Rect2 = Obstacles.edits[k]
			if r.intersects(arena):
				dirty.append(r.intersection(arena))
	_edit_seen = Obstacles.edit_count()
	if dirty.is_empty():
		return
	# A building coming down is a hundred edits, a bay of wall each, nearly
	# all on top of one another: each was marked afresh, the same cells over
	# and over -- two and a half seconds in one frame for one block. Marked
	# once, as the few patches they come to, with whatever is still waiting.
	var men: Array = []
	var cars: Array = []
	for job in _route_q:
		(men if bool(job[0]) else cars).append(job[1])
	for r in dirty:
		var rr: Rect2 = (r as Rect2).grow(BODY_PAD + CELL)
		men.append(Rect2i(_cell_of(rr.position, CELL, _n), Vector2i.ZERO).expand(_cell_of(rr.end, CELL, _n)))
		var rv: Rect2 = (r as Rect2).grow(VCELL)
		cars.append(Rect2i(_cell_of(rv.position, VCELL, _vn), Vector2i.ZERO).expand(_cell_of(rv.end, VCELL, _vn)))
	_route_q = []
	for c: Rect2i in _merged(men):
		_queue_patch(true, c, MEN_TILE)
	for c: Rect2i in _merged(cars):
		_queue_patch(false, c, VEHICLE_TILE)

## Cells `patch` (inclusive corners) to be marked again, `tile` of them a side at a time.
func _queue_patch(men: bool, patch: Rect2i, tile: int) -> void:
	for y in range(patch.position.y, patch.end.y + 1, tile):
		for x in range(patch.position.x, patch.end.x + 1, tile):
			_route_q.append([men, Rect2i(x, y, 0, 0).expand(Vector2i(mini(x + tile - 1, patch.end.x),
				mini(y + tile - 1, patch.end.y)))])

## Cell rectangles (inclusive corners, as `_mark_men` takes them) run together
## wherever they overlap or touch, until none do.
static func _merged(rects: Array) -> Array:
	var out: Array = []
	for r in rects:
		var cur: Rect2i = r
		var grew := true
		while grew:
			grew = false
			for i in range(out.size() - 1, -1, -1):
				var o: Rect2i = out[i]
				# inclusive corners: grown by one, touching counts
				if cur.grow(1).intersects(o):
					cur = cur.merge(o)
					out.remove_at(i)
					grew = true
		out.append(cur)
	return out

func _cell_of(p: Vector2, size: float, n: int) -> Vector2i:
	return Vector2i(clampi(int(floor((p.x - _corner.x) / size)), 0, n - 1),
		clampi(int(floor((p.y - _corner.y) / size)), 0, n - 1))

## How wide a man is, as far as the routes are concerned: `Soldier.BODY_R`.
const BODY_PAD := 0.36
## The men's grid over cells `lo` to `hi`, from the footprints of what stands
## there: worked out by the extension (native/src/pieces.rs), and what is not as
## it was put on the grid.
func _mark_men(lo: Vector2i, hi: Vector2i) -> void:
	Obstacles.tell()
	var now: PackedInt32Array = Sim.native.grid_men(_corner, CELL, _n, lo, hi, _open,
		PackedInt32Array(Door.by_box.keys()))
	for k in range(0, now.size(), 2):
		var c: int = now[k]
		var at := Vector2i(c % _n, floori(float(c) / float(_n)))
		_open[c] = now[k + 1]
		_nav.set_point_solid(at, now[k + 1] == 0)
		_nav.set_point_weight_scale(at, 1.6 if now[k + 1] == 2 else 1.0)

## The vehicles' grid over cells `lo` to `hi`. Its cells are wider than the
## pad it asks with is short of, so a wall between two middles is caught.
func _mark_vehicles(lo: Vector2i, hi: Vector2i) -> void:
	for j in range(lo.y, hi.y + 1):
		for i in range(lo.x, hi.x + 1):
			var vx: float = _corner.x + (i + 0.5) * VCELL
			var vz: float = _corner.y + (j + 0.5) * VCELL
			var here := Vector3(vx, _ground(vx, vz), vz)
			var hit_id: int = Obstacles.hit(here + Vector3(0, 1.5, 0), 4.2, false)
			var soft: bool = hit_id >= 0 and is_instance_valid(dressing) \
				and dressing._breaks.has(hit_id)
			var vid := Vector2i(i, j)
			# and a deck too low to drive under (see `_mark_men`)
			var low: bool = Sim.roads.deck_overlaps(here, 2.0, Sim.roads.BRIDGE_STEP + 0.1, 3.8)
			var shut: bool = (hit_id >= 0 and not soft) or low
			_vnav.set_point_solid(vid, shut)
			_vopen[j * _vn + i] = 0 if shut else 1
			# passable, but the open road is preferred to somebody's wall
			_vnav.set_point_weight_scale(vid, 2.5 if soft else 1.0)

## The survey as a picture: what is solid and what is street. This is the
## map in the corner of the screen.
func _paint_map() -> void:
	var img := Image.create_from_data(_n, _n, false, Image.FORMAT_RGBA8, Sim.native.grid_picture(_open,
		Color(0.62, 0.68, 0.74, 0.78), Color(0.03, 0.06, 0.09, 0.62)))
	if map_tex == null:
		map_tex = ImageTexture.create_from_image(img)
	else:
		map_tex.update(img)

## A point in the world as a place on the map, 0 to 1 each way, north at the top.
func map_uv(p: Vector3) -> Vector2:
	return Vector2((p.x - _corner.x) / (HALF * 2.0), (p.z - _corner.y) / (HALF * 2.0))

## Whether `p` is on the street fight's own route grid, `margin` metres in
## from its edge. Past it a man's route comes from `Nav`, map-wide.
func covers(p: Vector3, margin := 6.0) -> bool:
	if decks != null:
		return decks.covers(p)
	if _n <= 0:
		return false
	var span: float = _n * CELL
	return p.x > _corner.x + margin and p.z > _corner.y + margin \
		and p.x < _corner.x + span - margin and p.z < _corner.y + span - margin

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor((p.x - _corner.x) / CELL)), 0, _n - 1),
		clampi(int(floor((p.z - _corner.y) / CELL)), 0, _n - 1))

func _cell_pos(id: Vector2i) -> Vector3:
	var x: float = _corner.x + (id.x + 0.5) * CELL
	var z: float = _corner.y + (id.y + 0.5) * CELL
	return Vector3(x, _ground(x, z), z)

## The nearest grid point a man can stand on.
func _free_cell(id: Vector2i) -> Vector2i:
	if not _nav.is_point_solid(id):
		return id
	for r in range(1, 9):
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				if maxi(absi(di), absi(dj)) != r:
					continue
				var q := Vector2i(id.x + di, id.y + dj)
				if _nav.is_in_boundsv(q) and not _nav.is_point_solid(q):
					return q
	return Vector2i(-1, -1)

func _free_near(p: Vector3) -> Vector3:
	if decks != null:
		return decks.free_near(p)
	var id := _free_cell(_cell(p))
	return Vector3.INF if id.x < 0 else _cell_pos(id)

## The same, for the men: the nearest place a man can stand.
func free_near(p: Vector3) -> Vector3:
	return _free_near(p)

## Which connected piece of open ground each cell is in, -1 for solid. A route
## is asked for with a partial path allowed, so that a man sent somewhere he
## cannot get to walks as near as he can -- and A* finds that out by visiting
## every cell he *can* reach first. A courtyard with no way in, the gap behind
## a row of houses: a goal in one cost a search of the whole town, ten
## milliseconds and more in a single frame. Labelled once here, the goal is
## moved to the nearest place he can reach before anything is searched.
##
## Four neighbours are enough: the grids only cut a corner when both cells
## beside it are open, so a diagonal never joins two pieces that a pair of
## straight steps would not.
var _comp := PackedInt32Array()
var _vcomp := PackedInt32Array()

## The nearest cell to `id` in piece `want`, a ring at a time, or (-1, -1).
static func _in_piece(comp: PackedInt32Array, n: int, id: Vector2i, want: int,
		rings: int) -> Vector2i:
	for r in range(0, rings + 1):
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				if maxi(absi(di), absi(dj)) != r:
					continue
				var qi: int = id.x + di
				var qj: int = id.y + dj
				if qi >= 0 and qj >= 0 and qi < n and qj < n and comp[qj * n + qi] == want:
					return Vector2i(qi, qj)
	return Vector2i(-1, -1)

## A way from one place to another round everything solid, as points to walk.
func path(from: Vector3, to: Vector3) -> PackedVector2Array:
	if decks != null:
		var flat := PackedVector2Array()
		for q in decks.route(from, to):
			flat.append(Vector2(q.x, q.z))
		return flat
	var a := _free_cell(_cell(from))
	var b := _free_cell(_cell(to))
	if a.x < 0 or b.x < 0:
		return PackedVector2Array()
	if _comp.size() == _n * _n:
		var mine: int = _comp[a.y * _n + a.x]
		if _comp[b.y * _n + b.x] != mine:
			# Somewhere he cannot get to from here: the nearest place he can,
			# forty metres round it. Further than that and the old partial
			# search is the answer, as it always was.
			var near := _in_piece(_comp, _n, b, mine, 20)
			if near.x >= 0:
				b = near
	var pts: PackedVector2Array = _nav.get_point_path(a, b, true)
	# the first point is the cell he is already standing in
	if pts.size() > 1:
		pts.remove_at(0)
	return pts

## The way to `to`, which is inside building `sh`: on the grid to the free
## cell inside the building nearest it with a clear walk to it, and then to
## it. `path` takes a point to the nearest free cell, and from a point inside
## against a wall that was as often the street the other side of it.
func path_inside(from: Vector3, to: Vector3, sh: BuildingShell) -> PackedVector2Array:
	var c := _cell(to)
	var inv: Transform3D = sh.frame.affine_inverse()
	var best := Vector2i(-1, -1)
	var bd := 1e9
	for dj in range(-3, 4):
		for di in range(-3, 4):
			var q := c + Vector2i(di, dj)
			if not _nav.is_in_boundsv(q) or _nav.is_point_solid(q):
				continue
			var w: Vector3 = _cell_pos(q)
			var lp: Vector3 = inv * Vector3(w.x, sh.frame.origin.y, w.z)
			if absf(lp.x) > sh.half.x - 0.6 or absf(lp.z) > sh.half.y - 0.6:
				continue
			var dd: float = Vector2(w.x - to.x, w.z - to.z).length()
			if dd >= bd or not _walk_clear(Vector3(w.x, to.y, w.z), to):
				continue
			bd = dd
			best = q
	if best.x < 0:
		return path(from, to)
	var pts: PackedVector2Array = path(from, _cell_pos(best))
	pts.append(Vector2(to.x, to.z))
	return pts

## Can a man walk straight from `a` to `b` on the one floor?
static func _walk_clear(a: Vector3, b: Vector3) -> bool:
	var n: int = maxi(1, ceili(Vector2(b.x - a.x, b.z - a.z).length() / 0.3))
	for i in range(1, n + 1):
		var p: Vector3 = a.lerp(b, float(i) / float(n))
		if Obstacles.blocks(Vector3(p.x, b.y + 0.05, p.z), 0.34) >= 0:
			return false
	return true

## Somewhere close that the threat -- and each of `others`, eye positions of
## the other men who have a line on him -- cannot put a round into, even
## kneeling. See `covered_from`.
##
## It was a cell whose middle the one threat could not see. A man counts as
## there anywhere within a step or so of that middle, and on a corner a step
## is back in view; the others already shooting at him were not asked; and a
## hedge, a car's panels or a smoke cloud hid the middle as well as a wall.
## Measured, nine places in ten that men went to ground were in plain view of
## an enemy as they got there.
func find_cover(from: Vector3, threat: Vector3, others: Array = []) -> Vector3:
	if decks != null:
		return decks.find_cover(from, threat, others)
	for p in _places(from, Vector2i(1, 7), from, threat, true, PackedVector3Array(others),
			Vector2(7.0, 1.0e9), 8):
		if covered_from(p, threat) and not Firearm.can_see(p + Vector3(0, 1.1, 0), threat):
			return p
	return Vector3.INF

## Places a man at `from` could walk to, `rings` of cells round `about`: where what
## stands about stops anything from `mark` and `others` (`hidden`), or where there is a
## clear way to `mark`. As near the mark and as far from it as `apart` says, the nearest
## of them first, `most` at the most.
##
## Looked for in the extension (`places`, native/src/pieces.rs). A search that finds
## nothing asks after a couple of hundred cells, five lines to each of them for cover:
## in script that was up to three milliseconds, and in a fight there was one most frames.
func _places(about: Vector3, rings: Vector2i, from: Vector3, mark: Vector3, hidden: bool,
		others: PackedVector3Array, apart: Vector2, most: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var mine := _free_cell(_cell(from))
	if mine.x < 0 or _comp.size() != _n * _n:
		return out
	Obstacles.tell()
	for c in Sim.native.grid_places(_corner, CELL, _n, _comp, _cell(about), rings, from, mark, hidden,
			others, apart, _comp[mine.y * _n + mine.x], most):
		out.append(_cell_pos(Vector2i(c % _n, floori(float(c) / float(_n)))))
	return out

## Somewhere close that a man standing there has a clear way to `mark` from, no further
## from it than `reach`: a step out from the corner, the other side of the street, the
## next window along. Not where another of his side is, or is on his way to.
func find_shot(who: Soldier, mark: Vector3, reach: float) -> Vector3:
	var from: Vector3 = who.global_position
	var found := PackedVector3Array()
	if decks != null:
		found = decks.shots_at(from, mark, reach)
	elif from.y - _ground(from.x, from.z) > 1.8:
		# upstairs: from one of that floor's windows, not down in the street
		var sh: BuildingShell = TownSet.shell_at(from)
		if sh != null and sh.level_at(from) > 0:
			found = sh.windows_onto(sh.level_at(from), from, mark)
	else:
		found = _places(from, Vector2i(1, 7), from, mark, false, PackedVector3Array(), Vector2(3.0, reach), 6)
	for p in found:
		var free := true
		for o in friends_of(who.team):
			if o == who or not is_instance_valid(o):
				continue
			if (o as Node3D).global_position.distance_to(p) < 1.4 or (o is Soldier and (o as Soldier).going_to(p)):
				free = false
				break
		if free and Firearm.can_see(p + Vector3(0, 1.5, 0), mark):
			return p
	return Vector3.INF

## Where to come at `at` from the side of it, for a man at `from` who knows that there is
## somebody there and cannot see him: `side` 1 for the right as he looks at it, -1 for the
## left. A place it can be seen from, off to that side and not round behind it.
func find_round(from: Vector3, at: Vector3, side: float) -> Vector3:
	var ahead := Vector3(at.x - from.x, 0.0, at.z - from.z)
	if decks != null or ahead.length() < 10.0:
		return Vector3.INF
	ahead = ahead.normalized()
	var best := Vector3.INF
	var best_s := INF
	for p in _places(at, Vector2i(3, 9), from, at + Vector3(0, 1.3, 0), false, PackedVector3Array(),
			Vector2(6.0, 22.0), 160):
		var off := Vector3(p.x - at.x, 0.0, p.z - at.z)
		var way: Vector3 = off.normalized()
		var beside: float = way.dot(Vector3(-ahead.z, 0.0, ahead.x)) * side
		if beside < 0.35 or way.dot(ahead) > 0.5:
			continue
		var s: float = p.distance_to(from) * 0.6 + absf(off.length() - 13.0) - beside * 8.0
		if s < best_s:
			best_s = s
			best = p
	return best

## Whether anybody may look for a place this frame: two a frame, all told. A fight has a
## few such questions a second, and a man who is not let ask now asks at his next look.
var _asked_on := -1
var _asked := 0

func may_search() -> bool:
	if Engine.get_process_frames() != _asked_on:
		_asked_on = Engine.get_process_frames()
		_asked = 0
	_asked += 1
	return _asked <= 2

## Would a round from `from` stop before it reached a man kneeling at `p`:
## stopped by something hard -- a wall, a block, rubble, not a hedge or a
## car's panels and not smoke -- everywhere he might be standing round `p`.
static func covered_from(p: Vector3, from: Vector3) -> bool:
	for o in [Vector3.ZERO, Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]:
		var a: Vector3 = p + o + Vector3(0, 1.1, 0)
		if Obstacles.segment(a, from) >= 1.0 or Obstacles.seg_soft:
			return false
	return true

# -------------------------------------------------------------------- the men
## How long before anybody on a side throws another of a kind: they take turns, or a
## street would be nothing but grenades.
const THROW_EVERY := {"frag": Vector2(8.0, 15.0), "smoke": Vector2(16.0, 28.0),
	"flash": Vector2(12.0, 22.0), "c4": Vector2(3.0, 6.0), "flare": Vector2(110.0, 200.0),
	"quad": Vector2(55.0, 95.0)}
var _next_throw: Array[Dictionary] = [{}, {}]
var _clock := 0.0

func may_throw(team: int, what: String) -> bool:
	return not scripted and not range_mode and _clock >= float(_next_throw[team].get(what, 6.0))

func threw(team: int, what: String) -> void:
	var span: Vector2 = THROW_EVERY[what]
	_next_throw[team][what] = _clock + _rng.randf_range(span.x, span.y)

## And how long before another man of a side goes and puts one of his charges down, how many
## of them it has lying about at most, and how far apart they are.
const LAY_EVERY := Vector2(10.0, 22.0)
const LAID_MAX := 7
const LAID_APART := 10.0
var _next_lay := PackedFloat32Array([14.0, 14.0])
## Nor nearer than this to either end of town, where a side comes in (`spawn_point`).
const LAID_OFF := 30.0

## Is it a man of `team`'s turn to put one down, and is there none of theirs by `at`?
func may_lay(team: int, at: Vector3) -> bool:
	if scripted or range_mode or _clock < _next_lay[team] or absf(at.z - centre.y) > 118.0 - LAID_OFF:
		return false
	var out := 0
	for n in get_tree().get_nodes_in_group(&"charges"):
		var c := n as Charge
		if c == null or c.team != team or c.is_kit():
			continue
		out += 1
		if c.global_position.distance_to(at) < LAID_APART:
			return false
	return out < LAID_MAX

func laying(team: int) -> void:
	_next_lay[team] = _clock + _rng.randf_range(LAY_EVERY.x, LAY_EVERY.y)

## What is on the road, theirs and ours, as `_drive_armour` last found it; and where any of
## it has been: {cell of the streets: true}.
var _hulls: Array = []
var _rutted := {}

## One of the sides has been sent a tank (the ARMOUR DROP). Its crew drive it as they do those that a
## fight with armour begins with; and two of the others are given something to use on it.
func tank_came(t: Tank) -> void:
	tanks_in = true
	t.name = "%s %s" % ["Blue" if t.team == 0 else "Red", t.kind]
	t.died.connect(world.street_fight._on_cqb_vehicle_down)
	var tubes := 2
	for m in _teams[1 - t.team]:
		if tubes > 0 and is_instance_valid(m) and m is Soldier and (m as Soldier).has_a_hand() \
				and (m as Soldier).launcher == "" and not (m as Soldier).suited:
			(m as Soldier).launcher = "law" if (m as Soldier).team == 0 else "rpg"
			(m as Soldier).rounds_heavy = 2
			tubes -= 1

## What `team` has on the road with a crew in it.
func armour_of(team: int) -> Array[Tank]:
	var out: Array[Tank] = []
	for n in _hulls:
		if is_instance_valid(n) and (n as Tank).team == team and (n as Tank).is_alive() and (n as Tank).manned():
			out.append(n)
	return out

## Where a man with C4 goes: up to the nearest of their armour within `far`. INF: there is
## none, or he has been sent somewhere, or has aircraft over him.
func armour_for(s: Soldier, far: float) -> Vector3:
	var best := Vector3.INF
	var bd: float = far
	for hull in armour_of(1 - s.team):
		var d: float = hull.global_position.distance_to(s.global_position)
		if d < bd:
			bd = d
			best = hull.global_position
	if best == Vector3.INF or scripted or under_air(s.team) or _told(s) != Vector3.INF:
		return Vector3.INF
	return _free_near(best)

## Is this in the road, about where something has been along it? (They all go by the same
## streets, theirs and ours, and from middle to middle of these cells.)
const RUT := 2.2

func in_the_tracks(at: Vector3) -> bool:
	var c: Vector2i = _vcell(at)
	var mid: Vector3 = _vcell_pos(c)
	return _rutted.has(c) and Vector2(mid.x - at.x, mid.z - at.z).length() < RUT

## Where the last of the others was that `team` has heard of; or, of none, where they come in.
func last_heard(team: int) -> Vector3:
	var best := Vector3.INF
	var age := INF
	for c: Array in _contacts[team]:
		if float(c[1]) < age:
			age = c[1]
			best = c[0]
	return best if best != Vector3.INF else their_end(team)

## The end of town that the other side of `team` comes in from (`spawn_point`).
func their_end(team: int) -> Vector3:
	var at := Vector3(centre.x, 0.0, centre.y + (-118.0 if NetLink.local_team(team) == 0 else 118.0))
	var p: Vector3 = _free_near(at)
	return p if p != Vector3.INF else at

## Beside the beacon the player left (`Charge`), if he did and it can be come in by: INF if not. It is
## one of the times that it is good for.
func by_beacon() -> Vector3:
	var b: Charge = Charge.beacon(get_tree())
	if b == null:
		return Vector3.INF
	for e in enemies_of(0):
		if is_instance_valid(e) and e.is_alive() \
				and (e as Node3D).global_position.distance_to(b.global_position) < Charge.STOOD_OVER:
			Sim.report("they are standing over your beacon — in from your own end", Sim.Ev.BAD)
			return Vector3.INF
	var up := Vector3(0.0, 0.6, 0.0)
	for k in 16:
		var a: float = TAU * float(k) / 8.0
		var p: Vector3 = b.global_position + Vector3(sin(a), 0.0, cos(a)) * (1.0 if k < 8 else 1.7)
		p.y = Firearm.floor_for(p + up)
		if absf(p.y - b.global_position.y) > 0.5 or Obstacles.blocks(p + up * 1.5, 0.35) >= 0 \
				or Obstacles.segment(b.global_position + up, p + up) < 1.0:
			continue
		b.stock -= 1.0
		Sim.report("in by your beacon — %s" % ("%d more times" % int(b.stock) if b.stock > 1.0
			else "once more" if b.stock > 0.0 else "that was the last of it"), Sim.Ev.GOOD)
		if b.stock <= 0.0:
			b.take_away()
		return p
	return Vector3.INF

## What a man in this place on his side has with him: two in ten claymores, as many C4 and mines if
## there is anything to use them on, a medic's bag, a box of ammunition.
func _charge_for(slot: int) -> String:
	match slot % 5:
		0:
			return "claymore"
		1:
			# (one of them goes on looking over the houses while the others see to the road)
			return "mine" if armour and slot != 6 else "quad"
		3:
			return "c4" if armour else "claymore"
		2:
			return "medic"
		4:
			return "ammo"
	return ""

func enemies_of(team: int) -> Array:
	return _teams[1 - team]

## What a man of `team` can see and shoot at: the other side's men, and
## anything of theirs put down that fights -- a sentry gun. Kept apart from
## the men's own list, which is what is counted and scored.
func targets_of(team: int) -> Array:
	var out: Array = (_teams[1 - team] as Array).duplicate()
	for n in get_tree().get_nodes_in_group("sentries"):
		# (a machine gun is nothing without the man on it, and he is on the list himself)
		if is_instance_valid(n) and int(n.get("team")) != team and n.is_alive() and not (n is GunPost):
			out.append(n)
	return out

func friends_of(team: int) -> Array:
	return _teams[team]

func set_player(w: Walker) -> void:
	for t in _teams:
		var keep: Array = []
		for n in _teams[t]:
			if is_instance_valid(n) and not (n is Walker):
				keep.append(n)
		_teams[t] = keep
	player = w
	if is_instance_valid(w):
		w.side = 0
		w.arena = self
		w.regen = true
		if scripted and campaign_kit.size() >= 2:
			w.set_loadout(String(campaign_kit[0]), String(campaign_kit[1]), campaign_quiet)
		elif plain:
			w.set_loadout(String(loadout[0]), String(loadout[1]), quiet)
		else:
			var all: Array = kit_classes()
			w.apply_class(all[clampi(class_pick, 0, all.size() - 1)])
		(_teams[0] as Array).append(w)

## Where a side comes back in. Along its own street, at whichever point the
## other side is furthest from and cannot see.
func spawn_point(team: int, slot := -1) -> Vector3:
	# on the range, back on the firing line
	if range_mode and world != null:
		var fr: Variant = world.get("firing_range")
		if fr != null and is_instance_valid(fr):
			return (fr as FiringRange).origin - (fr as FiringRange).dir * 1.5
	# which end of town is the absolute side's, not this machine's "us": a
	# RED player's side 0 comes in from RED's end
	var z: float = centre.y + (118.0 if NetLink.local_team(team) == 0 else -118.0)
	# with aircraft killing them in the open, in from a building at their end
	if under_air(team):
		var inside: Vector3 = indoor_spot(Vector3(centre.x + _rng.randf_range(-40.0, 40.0), 0.0, z))
		if inside != Vector3.INF:
			return inside
	var best := Vector3.INF
	var best_score := -1e9
	for k in 9:
		var x: float = centre.x + (k - 4) * 13.0
		var p: Vector3 = _free_near(Vector3(x, 0, z + _rng.randf_range(-6.0, 6.0)))
		if p == Vector3.INF:
			continue
		var score: float = _rng.randf_range(0.0, 12.0)
		if slot >= 0:
			score -= absf(float(k - 4) - (float(slot) - float(side_size(team)) * 0.5) * 1.5) * 3.0
		for e in enemies_of(team):
			if not is_instance_valid(e) or not e.is_alive():
				continue
			var d: float = p.distance_to((e as Node3D).global_position)
			score += minf(d, 80.0) * 0.4
			if d < 70.0 and Firearm.can_see(p + Vector3(0, 1.6, 0),
					(e as Node3D).global_position + Vector3(0, 1.5, 0)):
				score -= 80.0
		for f in friends_of(team):
			if is_instance_valid(f) and p.distance_to((f as Node3D).global_position) < 2.0:
				score -= 30.0
		if score > best_score:
			best_score = score
			best = p
	return best if best != Vector3.INF else Vector3(centre.x, _ground(centre.x, z), z)

func _spawn(team: int, slot: int) -> void:
	var s := Soldier.new()
	s.team = team
	s.kit = KITS[(slot + team * 2) % KITS.size()]
	# the other side carries the other side's rifle
	if team == 1 and s.kit == "carbine":
		s.kit = "ak"
	s.callsign = ("Viper %d" if team == 0 else "Hostile %d") % (slot + 1)
	s.name = s.callsign
	s.set_meta("slot", slot)
	s.arena = self
	s.skill = _rng.randf_range(0.8, 1.2)
	# what kills the player is a little weaker than what the player kills with:
	# he is one man being shot at by six
	s.dmg_scale = 0.62 if team == 1 else 1.0
	# One man in each squad carries the rockets when there is armour about,
	# and one the missile when there is anything overhead.
	if (armour or tanks_in) and slot == 2:
		s.launcher = "law" if team == 0 else "rpg"
		s.callsign += " (AT)"
	elif armour and slot == 7:
		# and in a big enough side one with a missile, that does it from the other end of
		# the town: one round, and he is not given another
		s.launcher = "javelin"
		s.rounds_heavy = 1
		s.callsign += " (ATGM)"
	elif slot == 4 or (slot == 1 and side_size(team) < 5):
		# always one, air or no air: the other side can put a drone up, and a
		# drone is a thing a man with a missile can do something about
		s.launcher = "stinger"
		s.rounds_heavy = 2
		s.callsign += " (AA)"
	if s.launcher == "" and not scripted and not range_mode:
		s.charge = _charge_for(slot)
		s.charges = 1 if s.charge == "quad" else int(Charge.CARRY.get(s.charge, 0))
	s.yaw = 0.0 if team == 0 else PI
	add_child(s)
	s.global_position = spawn_point(team, slot)
	s.died.connect(_on_died)
	(_teams[team] as Array).append(s)
	soldiers.append(s)

func _on_died(who: Soldier, killer: Node, head: bool) -> void:
	(_teams[who.team] as Array).erase(who)
	soldiers.erase(who)
	_feed(killer, who.callsign, who.team, who.last_cause, head)
	if (killer != null and is_instance_valid(killer) and killer is Aircraft) \
			or String(KillFeed.split(who.last_cause)[0]) in ["air", "strafe", "strike", "nuke"]:
		_note_air_kill(who.team)
	# A hit a player on another machine landed, or something he sent for: his kill, for his streaks.
	var by: Node = Killstreaks.whose(killer)
	var peer: int = _peer_of(by)
	if peer <= 1:
		side_streaks.put_down(by, who.team)
	if peer > 1:
		Sim.net.units.credit_kill(peer, who.callsign, head)
	elif streaks.is_his(by):
		credit_kill(who.callsign, head)
	elif who.team == 1 and Marks.mine_on(who):
		# somebody else's shot, at a man this player had pointed out
		Sim.score += 25
		Sim.report("%s down on your mark" % who.callsign, Sim.Ev.GOOD)
	# the rest is the kill feed's: see `_feed`
	if is_instance_valid(mode) and mode.running:
		mode.register_kill(who.team)
	if not scripted:
		_queue.append([RESPAWN, who.team, int(who.get_meta("slot", 0))])

## The player of another machine whose doing it is: the one whose hit is just now being put to one of the
## host's (`NetUnits.crediting`), or who sent for what did it. 0 if it is nobody's there.
func _peer_of(by: Node) -> int:
	var peer: int = int(Sim.net.units.crediting) if Sim.net != null and Sim.net.active and Sim.net.is_host else 0
	return (by as StreakHand).peer if peer <= 1 and by is StreakHand else peer

## A man dropped by the player on this machine: the count, the streak and what
## the streak has earned. Called for a kill made here, and in a session for one
## the host says this machine's player made.
func credit_kill(victim: String, head: bool) -> void:
	kills += 1
	if head:
		headshots += 1
	# no streaks and no running commentary in a campaign mission
	if scripted:
		return
	streaks.earn(head)
	Sim.score += 150 if head else 100
	Sim.report("you dropped %s%s" % [victim, " — headshot" if head else ""], Sim.Ev.GOOD)


## A picture of one of the host's men, in a session: counted on his side so
## everything here that looks for the other side's men finds him.
func adopt_ghost(s: Soldier) -> void:
	(_teams[s.team] as Array).append(s)
	soldiers.append(s)

func forget_ghost(s: Soldier) -> void:
	(_teams[s.team] as Array).erase(s)
	soldiers.erase(s)

## Host: a player on another machine was killed in the fight.
func remote_down(vside := 0) -> void:
	if is_instance_valid(mode) and mode.running:
		mode.register_kill(vside)

## Host: the other players on foot are men of the side for the AI to fight
## beside and against. See `NetMan`.
func _sync_net_men() -> void:
	for n in get_tree().get_nodes_in_group("net_men"):
		var t: int = int(n.team)
		# changed sides: out of the other list
		(_teams[1 - t] as Array).erase(n)
		if not (_teams[t] as Array).has(n):
			(_teams[t] as Array).append(n)
			n.tree_exiting.connect(func() -> void: (_teams[t] as Array).erase(n),
				CONNECT_ONE_SHOT)

## One line of the kill feed. A man in a vehicle is credited as the vehicle's
## driver, and the player as YOU.
## `there` is his name if he did it from another machine and nothing of him is here to be asked.
func _feed(killer: Node, victim: String, victim_team: int, weapon: String,
		head := false, there := "") -> void:
	# Either of them may be gone by now -- the man who fired the round dead
	# before it landed, the player's walker freed when he climbed into
	# something -- and a freed object handed to a typed parameter is an error
	# before the function can look at it.
	var by: Node = Killstreaks.whose(killer if is_instance_valid(killer) else null)
	var mine: bool = streaks.is_his(by)
	var kname: String = "YOU" if mine else KillFeed.name_of(by)
	var kteam: int = 0 if mine else KillFeed.team_of(by)
	if by == null and there != "":
		kname = there
		kteam = 1 - victim_team
	if kname == victim:
		kname = ""
	Sim.kill(kname, kteam, victim, victim_team, weapon, head)
	# (himself he tells of by his name: `NetLink.report_down`. The others read "YOU" here, and it
	# was not they)
	if Sim.net != null and Sim.net.active and Sim.net.is_host and victim != "YOU":
		Sim.net.broadcast_feed(kname if kname != "YOU" else Sim.net.name_of(1), kteam,
			victim, victim_team, weapon, head)

## The player went down.
func feed_player(by: Node, weapon: String, there := "") -> void:
	_feed(by, "YOU", 0, weapon, false, there)
	side_streaks.put_down(Killstreaks.whose(by), 0)

## A vehicle was knocked out. It counts the same as a man.
func vehicle_down(team: int, what: String, who: Node = null) -> void:
	# (whoever fired may have gone since: `_feed`)
	var last: Variant = who.get("last_by") if is_instance_valid(who) and "last_by" in who else null
	var by: Node = last if is_instance_valid(last) else null
	var cause: String = String(who.get("last_cause")) \
		if is_instance_valid(who) and "last_cause" in who else "explosion"
	_feed(by, what, team, cause if cause != "" else "explosion", false,
		KillFeed.had_by(who) if by == null and is_instance_valid(who) else "")
	# a player's on another machine, who hit it last: his, and nobody's here
	var peer: int = _peer_of(Killstreaks.whose(by))
	if peer > 1:
		Sim.net.units.credit_kill(peer, what, false, 300)
	else:
		side_streaks.put_down(Killstreaks.whose(by), team)
	if peer <= 1 and team == 1 and streaks.is_his(by):
		streaks.points += 300
		credit_kill(what, false)
	Sim.report("%s %s knocked out" % ["our" if team == 0 else "their", what],
		Sim.Ev.BAD if team == 0 else Sim.Ev.GOOD)
	if is_instance_valid(mode) and mode.running:
		mode.register_kill(team)

## Anything on tracks or wheels, moving, kills whoever it drives over: the
## other side's men, and you if you are standing in front of it. Not its own
## side -- the AI does not look where it is going well enough for that to be
## anything but a way of losing your own squad.
func _under_wheels() -> void:
	if not (armour or tanks_in):
		return
	for v in get_tree().get_nodes_in_group("vehicles"):
		var t := v as Tank
		if t == null or not t.alive or t.linear_velocity.length() < 2.2:
			continue
		var reach: float = t.hull_radius() + 0.3
		var driver: Node = player if (is_instance_valid(world) and world.get("tank") == t) else null
		for s in enemies_of(t.team).duplicate():
			if not is_instance_valid(s) or not s.is_alive():
				continue
			var rel: Vector3 = (s as Node3D).global_position - t.global_position
			if absf(rel.y) > 2.5 or Vector2(rel.x, rel.z).length() > reach:
				continue
			# in front of the way it is going, not merely beside it
			if rel.dot(t.linear_velocity) < 0.0:
				continue
			KillFeed.cause = "roadkill"
			if s is Soldier and (s as Soldier).ghost:
				# the host decides, and credits the kill back
				s.take_hit(600.0, driver)
			elif s is Soldier:
				s.take_hit(600.0, driver)
				if world.get("tank") == t:
					# the man who would be credited is inside the vehicle
					run_over += 1
					kills += 1
					streaks.streak += 1
					Sim.report("you ran over %s" % (s as Soldier).callsign, Sim.Ev.GOOD)
					Sim.score += 100
			else:
				s.take_hit(600.0, t)
			KillFeed.cause = ""

var run_over := 0

func _vcell(p: Vector3) -> Vector2i:
	var id := Vector2i(clampi(int(floor((p.x - _corner.x) / VCELL)), 0, _vn - 1),
		clampi(int(floor((p.z - _corner.y) / VCELL)), 0, _vn - 1))
	if not _vnav.is_point_solid(id):
		return id
	for r in range(1, 6):
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var q := Vector2i(id.x + di, id.y + dj)
				if _vnav.is_in_boundsv(q) and not _vnav.is_point_solid(q):
					return q
	return id

## Take the AI's vehicles round by the streets. Left to itself a tank points
## at where it was told to go and drives, which in a town is into the first
## building in the way, where it stays. So it is given the next corner
## instead, a route at a time, and somewhere new to go when it arrives.
func _drive_armour(delta: float) -> void:
	if not (armour or tanks_in):
		return
	_drive_t -= delta
	if _drive_t > 0.0:
		return
	_drive_t = 0.35
	# The vehicles, gathered once. This walked everything on the radar picture
	# to find the tanks, and then walked it again inside the loop for every
	# tank it found to see whether another one was in the way.
	var hulls: Array[Tank] = []
	for v in get_tree().get_nodes_in_group("vehicles"):
		var hv := v as Tank
		if hv != null and is_instance_valid(hv) and hv.alive:
			hulls.append(hv)
			if hv.manned():
				_rutted[_vcell(hv.global_position)] = true
	_hulls = hulls
	var live := {}
	for t in hulls:
		if not t.ai or t.occupied:
			continue
		var key: int = t.get_instance_id()
		live[key] = true
		var goal: Vector3 = t.get_meta("cqb_goal", Vector3.INF)
		var here: Vector3 = t.global_position
		if goal == Vector3.INF or Vector2(here.x - goal.x, here.z - goal.z).length() < 14.0:
			# A story's vehicles go where the script sends them, and stop
			# there: a tank escorted up a street does not wander off down
			# another one the moment it arrives.
			if scripted:
				t.ai_goal = here
				continue
			# arrived, or never sent: another street corner, anywhere in town
			var pick: Vector3 = _spots[_rng.randi() % _spots.size()]
			var point: CaptureZone = _point_for(t.team, -1, here) if mode.by_points and _rng.randf() < 0.7 else null
			if point != null:
				pick = point.global_position
			elif _rng.randf() < 0.5:
				pick = Vector3(centre.x + [-128.0, 0.0, 128.0][_rng.randi() % 3], 0.0,
					centre.y + _rng.randf_range(-118.0, 118.0))
			goal = _vcell_pos(_vcell(pick))
			t.set_meta("cqb_goal", goal)
		# Somebody else's hull in the way, whoever's it is. Nothing in a
		# driver's head says another vehicle is there, so two of them sent
		# down the same street drove into each other and stayed. The one
		# that finds the other in front of it stops and lets it by; if it is
		# still there after a few seconds, it goes somewhere else.
		var ahead: Vector3 = -t.global_transform.basis.z
		var blocked := false
		for ot in hulls:
			if ot == t:
				continue
			var gap: Vector3 = ot.global_position - here
			gap.y = 0.0
			var dist: float = gap.length()
			if dist < 15.0 and gap.dot(ahead) > dist * 0.45:
				# two nose to nose: the one that was made later gives way
				if (-ot.global_transform.basis.z).dot(ahead) < -0.3 \
						and ot.ai and not ot.occupied \
						and t.get_instance_id() < ot.get_instance_id():
					continue
				blocked = true
		if blocked:
			var waited: float = float(t.get_meta("cqb_wait", 0.0)) + 0.35
			t.set_meta("cqb_wait", waited)
			t.ai_goal = here                     # which is "stop"
			if waited > 4.0:
				t.set_meta("cqb_wait", 0.0)
				t.set_meta("cqb_goal", Vector3.INF)
				_routes.erase(key)
			continue
		t.set_meta("cqb_wait", 0.0)
		# Not getting anywhere -- nosed into a wreck, a wall the grid did not
		# know about, a corner too tight to turn in: somewhere else.
		var prog: Array = t.get_meta("cqb_prog", [here, 0.0])
		# Stopped to shoot is not stuck: the crew halts while it has a
		# target on the ground (see `Tank._ai_drive`), and the route it was
		# on was thrown away after every fight that lasted eight seconds.
		var engaged: Variant = t.get("_ai_target")
		if not (is_instance_valid(engaged) and not (engaged is Aircraft)):
			prog[1] = float(prog[1]) + 0.35
		if (prog[0] as Vector3).distance_to(here) > 5.0:
			prog = [here, 0.0]
		t.set_meta("cqb_prog", prog)
		if float(prog[1]) > 8.0:
			t.set_meta("cqb_prog", [here, 0.0])
			t.set_meta("cqb_goal", Vector3.INF)
			_routes.erase(key)
			continue
		var route: PackedVector2Array = _route_for(t, key, here, goal)
		if route.size() < 2:
			t.set_meta("cqb_goal", Vector3.INF)
			_routes.erase(key)
			continue
		# aim a couple of cells along it, so corners are cut no finer than
		# the street allows
		var at: int = int((_routes[key] as Array)[2])
		if at >= route.size() - 2:
			# The end of the route and not the goal: a route that stops
			# short is as near as it gets. It sat there pointing at the
			# goal for good.
			t.set_meta("cqb_goal", Vector3.INF)
			_routes.erase(key)
			continue
		var wp: Vector2 = route[mini(at + 2, route.size() - 1)]
		var dir := Vector3(wp.x - here.x, 0.0, wp.y - here.z)
		if dir.length() < 0.5:
			continue
		# The driver stops short of wherever he is told to go by a long way --
		# that is right for a sector and no use for a street corner -- so the
		# point he is given is well beyond the one that is meant.
		t.ai_goal = here + dir.normalized() * 400.0
	# routes of what has been knocked out or taken over since
	if _routes.size() > live.size():
		for k in _routes.keys():
			if not live.has(k):
				_routes.erase(k)

## Each driver's route, kept: [the cell it leads to, the route, how far along it
## he has got, how long he has had it].
##
## A route through the town was searched for afresh for every vehicle every
## third of a second -- from wherever it had got to, to the same corner as last
## time, giving the same streets less the one cell it had covered. The town
## does not change under it. So the route is planned once, the driver's place
## on it is found by looking a few cells on from where he last was, and it is
## planned again only when he is sent somewhere else, has been pushed off it,
## or has had it long enough that it is worth a second look.
var _routes := {}
const ROUTE_KEEP := 6.0

func _route_for(t: Tank, key: int, here: Vector3, goal: Vector3) -> PackedVector2Array:
	var va := _vcell(here)
	var vb := _vcell(goal)
	var flat := Vector2(here.x, here.z)
	var kept: Array = _routes.get(key, [])
	if not kept.is_empty() and kept[0] == vb:
		var route: PackedVector2Array = kept[1]
		var at: int = kept[2]
		# where he is on it now: the nearest of the next few points
		var best: int = at
		var bd: float = flat.distance_squared_to(route[at])
		for k in range(at + 1, mini(at + 5, route.size())):
			var dk: float = flat.distance_squared_to(route[k])
			if dk < bd:
				bd = dk
				best = k
		kept[2] = best
		kept[3] = float(kept[3]) + 0.35
		if bd < (VCELL * 2.5) * (VCELL * 2.5) and float(kept[3]) < ROUTE_KEEP:
			return route
	if _vcomp.size() == _vn * _vn and _vcomp[vb.y * _vn + vb.x] != _vcomp[va.y * _vn + va.x]:
		# a street it cannot reach from this one: the nearest it can, and
		# that is where it is going now
		var vnear := _in_piece(_vcomp, _vn, vb, _vcomp[va.y * _vn + va.x], 12)
		if vnear.x >= 0:
			vb = vnear
			t.set_meta("cqb_goal", _vcell_pos(vb))
	var fresh: PackedVector2Array = _vnav.get_point_path(va, vb, true)
	_routes[key] = [vb, fresh, 0, 0.0]
	return fresh

func _vcell_pos(id: Vector2i) -> Vector3:
	var x: float = _corner.x + (id.x + 0.5) * VCELL
	var z: float = _corner.y + (id.y + 0.5) * VCELL
	return Vector3(x, _ground(x, z), z)

## The player went down. The world brings him back; this keeps the score.
func player_down() -> void:
	deaths += 1
	streaks.streak = 0
	(_teams[0] as Array).erase(player)
	if is_instance_valid(mode) and mode.running:
		mode.register_kill(0)

func _process(delta: float) -> void:
	if is_instance_valid(mode) and not mode.running and not over:
		over = true
		for s in soldiers:
			if is_instance_valid(s):
				(s as Soldier).state = Soldier.ROAM
				(s as Soldier).set_process(false)
	if over:
		return
	_clock += delta
	var _pc := Sim.prof_at()
	_refresh_routes(delta)
	streaks.support(delta)
	side_streaks.tick(delta)
	_under_wheels()
	_drive_armour(delta)
	Sim.prof_end(&"cqb.match", _pc)
	if Sim.net != null and Sim.net.active and Sim.net.is_host:
		_sync_net_men()
	for q in _queue:
		q[0] = float(q[0]) - delta
	while not _queue.is_empty() and float(_queue[0][0]) <= 0.0:
		var q2: Array = _queue.pop_front()
		_spawn(int(q2[1]), int(q2[2]))
	for t in _contacts:
		var keep: Array = []
		for c in _contacts[t]:
			c[1] = float(c[1]) + delta
			if float(c[1]) < 12.0:
				keep.append(c)
		_contacts[t] = keep

# ------------------------------------------------------------ shared knowledge
## Somebody on `team` can see an enemy there. The rest of the side hears of it.
func contact(team: int, at: Vector3) -> void:
	var list: Array = _contacts[team]
	for c in list:
		if (c[0] as Vector3).distance_to(at) < 10.0:
			c[0] = at
			c[1] = 0.0
			return
	list.append([at, 0.0])
	if list.size() > 6:
		list.pop_front()
	# Something new. The men near it turn to it, and a side that was sweeping
	# for want of anything better stops and works out what to do about it.
	for m in _teams[team]:
		if is_instance_valid(m) and m is Soldier \
				and (m as Soldier).global_position.distance_to(at) < 55.0:
			(m as Soldier).hear(at)
	if String(plan[team]) == "sweep":
		_plan_t[team] = minf(float(_plan_t[team]), 0.6)

## A shot, or a man running: everyone on the other side within earshot turns.
func heard(at: Vector3, by_team: int, radius := 75.0) -> void:
	for s in _teams[1 - by_team]:
		if is_instance_valid(s) and s is Soldier \
				and (s as Soldier).global_position.distance_to(at) < radius:
			(s as Soldier).hear(at)

## Where a man with nothing to shoot at should go: wherever his fire team has
## been sent, and near the others in it rather than on top of them.
## The share of the time a man sent somewhere goes up to a window over it.
const PERCH_SHARE := 0.3

func objective_for(s: Soldier) -> Vector3:
	if scripted:
		var sp: Vector3 = _scripted_goal(s)
		if sp != Vector3.INF:
			return sp
	# where whoever leads him has sent him
	var told: Vector3 = _told(s)
	if told != Vector3.INF:
		return told
	# with the sky against them, indoors before anything else
	if under_air(s.team):
		var inside: Vector3 = indoor_spot(s.global_position)
		if inside != Vector3.INF:
			return inside
	var ft: int = fireteam_of(s)
	# the fire team you are in stays with you, which is what makes it yours
	if s.team == 0 and ft == 0 and is_instance_valid(player) and player.is_alive() \
			and not away and String(plan[0]) != "hold":
		var back := Vector3(_rng.randf_range(-7, 7), 0, _rng.randf_range(-7, 7))
		var near: Vector3 = _free_near(player.global_position + back)
		if near != Vector3.INF:
			return near
	var goal: Vector3 = _team_goal(s.team, ft)
	# some of a side up at the windows over where it is fighting (fewer when it is
	# to be stood on)
	if _rng.randf() < (PERCH_SHARE * 0.4 if mode.by_points else PERCH_SHARE):
		var perch: Vector3 = perch_near(goal)
		if perch != Vector3.INF:
			return perch
	var spot: Vector3 = _free_near(goal
		+ Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6)))
	return spot if spot != Vector3.INF else goal

## The fire teams that whoever leads them has sent somewhere (`Marks`): by side,
## {fire team -> [where, who by, whether they have said that they are there]}. INF
## is "to me". And whose each fire team is: {fire team -> who}.
var sent := {0: {}, 1: {}}
var _leads := {0: {}, 1: {}}
const THERE := 9.0

## Player `by` of the session sends the men he leads to `at`, or back to himself.
## How many of them are up to go; -1 if he has none. The player on this machine
## leads the fire team he is in, and in a session whoever asks first the next.
func order(team: int, at: Vector3, by: int) -> int:
	if scripted or range_mode:
		return -1
	var ft: int = _led_by(team, by)
	if ft < 0:
		return -1
	if at == Vector3.INF and team == 0 and ft == 0:
		# which is what it does unless it is told otherwise
		(sent[0] as Dictionary).erase(0)
	else:
		sent[team][ft] = [at, by, false]
	var going := 0
	for m in _teams[team]:
		if is_instance_valid(m) and m is Soldier and fireteam_of(m) == ft and (m as Soldier).is_alive():
			(m as Soldier).new_orders()
			going += 1
	return going

func _led_by(team: int, by: int) -> int:
	var lead: Dictionary = _leads[team]
	for ft in ceili(float(side_size(team)) / float(FIRETEAM)):
		if team == 0 and ft == 0:
			if by == Marks.me():
				return 0
			continue
		# (one whose leader has left the session is anybody's)
		if int(lead.get(ft, by)) == by or not Sim.net.roster.has(int(lead[ft])):
			lead[ft] = by
			return ft
	return -1

## Where a man goes who has been told where to go; INF for the usual plan.
func _told(s: Soldier) -> Vector3:
	var o: Array = (sent[s.team] as Dictionary).get(fireteam_of(s), [])
	if o.is_empty():
		return Vector3.INF
	var to: Vector3 = o[0]
	var loose := 3.5
	if to == Vector3.INF:
		to = Sim.net.peer_pos(int(o[1])) if Sim.net != null and Sim.net.active else Vector3.INF
		loose = 7.0
		if to == Vector3.INF:
			return Vector3.INF
	else:
		# up on a floor over the street, that floor: the way is by the stairs
		var sh: BuildingShell = TownSet.shell_at(to)
		if sh != null and sh.level_at(to) > 0:
			return to
	var spot: Vector3 = _free_near(to
		+ Vector3(_rng.randf_range(-loose, loose), 0.0, _rng.randf_range(-loose, loose)))
	return spot if spot != Vector3.INF else to

## The men of this player's fire team are where he sent them: said once.
func _say_there() -> void:
	var o: Array = (sent[0] as Dictionary).get(0, [])
	if o.is_empty() or bool(o[2]):
		return
	var up := 0
	for m in _teams[0]:
		if not is_instance_valid(m) or not (m is Soldier) or fireteam_of(m) != 0:
			continue
		var off: Vector3 = (m as Soldier).global_position - (o[0] as Vector3)
		if Vector2(off.x, off.z).length() > THERE or absf(off.y) > 2.5:
			return
		up += 1
	if up > 0:
		o[2] = true
		Sim.report("fire team in position", Sim.Ev.GOOD)

## In a scripted fight: a man given a post holds it, a side given somewhere
## to go goes there, and our side with nowhere to go stays with the player.
func _scripted_goal(s: Soldier) -> Vector3:
	var post: Vector3 = s.get_meta("post", Vector3.INF)
	if post != Vector3.INF:
		return post
	var to: Vector3 = push[s.team]
	if to == Vector3.INF and s.team == 0 and is_instance_valid(player) \
			and player.is_alive() and not away:
		to = player.global_position
	if to == Vector3.INF:
		return Vector3.INF
	var spot: Vector3 = _free_near(to + Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-8, 8)))
	return spot if spot != Vector3.INF else to

## One man, put down where the script says: a sentry on `post` if it gives
## one, otherwise one of the side going wherever the side is sent.
func spawn_man(team: int, at: Vector3, kit := "", callsign := "",
		post := Vector3.INF) -> Soldier:
	var p: Vector3 = _free_near(at)
	if p == Vector3.INF:
		p = Vector3(at.x, _ground(at.x, at.z), at.z)
	var slot: int = int(_scripted_n[team])
	_scripted_n[team] = slot + 1
	var s := Soldier.new()
	s.team = team
	s.kit = kit if kit != "" else ("ak" if team == 1 else "carbine")
	s.callsign = callsign if callsign != "" else ("Viper %d" if team == 0 else "Hostile %d") % (slot - 99)
	s.name = s.callsign
	s.set_meta("slot", slot)
	if post != Vector3.INF:
		var pp: Vector3 = _free_near(post)
		s.set_meta("post", pp if pp != Vector3.INF else p)
	s.arena = self
	s.skill = _rng.randf_range(0.8, 1.2) * (enemy_skill if team == 1 else 1.0)
	s.dmg_scale = enemy_dmg if team == 1 else 1.0
	if s.kit == "law":
		s.kit = "ak" if team == 1 else "carbine"
		s.launcher = "rpg" if team == 1 else "law"
	s.yaw = 0.0 if team == 0 else PI
	add_child(s)
	s.global_position = p
	s.died.connect(_on_died)
	(_teams[team] as Array).append(s)
	soldiers.append(s)
	return s

# ------------------------------------------------------------------ support
## Take the player out of the fight, or put him back. He is still the one the
## kills belong to; he is just not standing in the street to be shot.
func set_away(on: bool) -> void:
	away = on
	(_teams[0] as Array).erase(player)
	if not on and is_instance_valid(player):
		(_teams[0] as Array).append(player)


# ------------------------------------------------------------- under the air
## A side losing men to aircraft gets off the street: what it does as a side
## stops mattering next to not being out in the open. Three of its men killed
## from the air inside half a minute and it goes indoors -- into buildings
## still standing, not the shells of ones brought down -- and comes back into
## the fight from inside them, until the sky has been quiet for a while.
const AIR_KILLS := 3
const AIR_WINDOW := 30.0
const AIR_HOLD := 45.0
var _air_kills := {0: [], 1: []}
var _air_until := {0: -1.0, 1: -1.0}

## (the game's clock, not the Mac's: in slow motion the window closed before the raid did)
func _now() -> float:
	return Sim.sea_time

func _note_air_kill(team: int) -> void:
	var now: float = _now()
	var ks: Array = _air_kills[team]
	ks.append(now)
	while not ks.is_empty() and now - float(ks[0]) > AIR_WINDOW:
		ks.pop_front()
	if ks.size() >= AIR_KILLS:
		var fresh: bool = not under_air(team)
		_air_until[team] = now + AIR_HOLD
		if fresh:
			# everybody walking somewhere is told again, and the answer is in
			for s in _teams[team]:
				if is_instance_valid(s) and s is Soldier:
					(s as Soldier).new_orders()
			if team == 0:
				Sim.report("losing men to the air — into the buildings", Sim.Ev.BAD)

func under_air(team: int) -> bool:
	return _now() < float(_air_until.get(team, -1.0))

## Is `p` inside a building still standing?
func indoors(p: Vector3) -> bool:
	if not is_instance_valid(dressing):
		return false
	for h in dressing._hollowed:
		var id: int = int(h[0])
		if Obstacles.gone(id):
			continue
		var c: Vector3 = h[3]
		var half: Vector2 = _hall_half(h)
		if Vector2(p.x - c.x, p.z - c.z).length() > half.length():
			continue
		var l: Vector3 = Basis(Vector3.UP, Obstacles.yaw_of(id)).inverse() * (p - c)
		if absf(l.x) < half.x and absf(l.z) < half.y:
			return true
	return false

## How big a building opened up is: its shell's, since the block's own box
## may have been cut down to the first tile of its first floor.
static func _hall_half(h: Array) -> Vector2:
	if h.size() > 6 and is_instance_valid(h[6]):
		return (h[6] as BuildingShell).half
	return Obstacles.half_of(int(h[0]))

## A window on an upper floor of a building near `near`, to fight from: one
## of the nearest few with floors to be gone into. INF if none.
func perch_near(near: Vector3, within := 70.0) -> Vector3:
	if not is_instance_valid(dressing):
		return Vector3.INF
	var halls: Array = []
	for sh in dressing.interiors():
		var o: Vector3 = (sh as BuildingShell).frame.origin
		var d: float = Vector2(o.x - near.x, o.z - near.z).length()
		if d < within:
			halls.append([d, sh])
	if halls.is_empty():
		return Vector3.INF
	halls.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var pick: Array = halls[_rng.randi() % mini(3, halls.size())]
	var w: Array = (pick[1] as BuildingShell).window_spot(_rng)
	return Vector3.INF if w.is_empty() else (w[0] as Vector3)

## Somewhere a man can stand inside a building still standing, the nearest to
## `near` there is: on the floor, in the open part of a room. INF if none.
func indoor_spot(near: Vector3) -> Vector3:
	if not is_instance_valid(dressing):
		return Vector3.INF
	var halls: Array = []
	for h in dressing._hollowed:
		var id: int = int(h[0])
		# not out on the outskirts, off the grid the men walk on
		if Obstacles.gone(id) or TownSet.outskirt(h):
			continue
		var c: Vector3 = h[3]
		halls.append([Vector2(c.x - near.x, c.z - near.z).length(), id, c, _hall_half(h)])
	halls.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for h in halls.slice(0, 4):
		var id: int = h[1]
		var c: Vector3 = h[2]
		var half: Vector2 = h[3]
		var bs := Basis(Vector3.UP, Obstacles.yaw_of(id))
		for k in 8:
			var lp := Vector3(_rng.randf_range(-half.x + 1.4, half.x - 1.4), 0.0,
				_rng.randf_range(-half.y + 1.4, half.y - 1.4))
			var p: Vector3 = c + bs * lp
			var cell := _cell(p)
			if _nav.is_point_solid(cell):
				continue
			return _cell_pos(cell)
	return Vector3.INF

# ----------------------------------------------------------------- team plans
## What each side is doing as a side. Every man used to choose for himself: a
## place somebody had seen the enemy, or a street picked at random. Twelve men
## doing that are twelve men, not a team -- they arrive one at a time and are
## shot one at a time. A side now has a plan, looked at again every quarter of
## a minute, and is split into fire teams of three that move together:
##
##   assault  there is a contact. One fire team goes straight at it and fixes
##            it; the others go round, one each side, and arrive on its flanks.
##   sweep    nobody has seen anything. The fire teams go forward in line
##            abreast, a street apart, so nothing is walked past.
##   hold     outnumbered three to two or worse. Back to their own end, each
##            fire team on a corner of it, until the numbers come back.
const FIRETEAM := 3
const PLAN_EVERY := 14.0
var plan := {0: "sweep", 1: "sweep"}
var _plan_t := {0: 1.0, 1: 2.5}
var _plan_at := {0: Vector3.INF, 1: Vector3.INF}
## Where each fire team is going: team -> {fire team -> [where, seconds left]}.
var _ft_goal := {0: {}, 1: {}}
const PLAN_SAY := {
	"assault": "squad: contact — one team fixing it, the others going round",
	"sweep": "squad: nothing seen — sweeping forward in line",
	"hold": "squad: outnumbered — holding our end until they are back up",
}

func fireteam_of(s: Soldier) -> int:
	return floori(float(int(s.get_meta("slot", 0))) / float(FIRETEAM))

func _alive_on(team: int) -> int:
	var n := 0
	for m in _teams[team]:
		if is_instance_valid(m) and m.is_alive():
			n += 1
	return n

func _plan_tick(delta: float) -> void:
	_say_there()
	for t in [0, 1]:
		for ft in (_ft_goal[t] as Dictionary):
			_ft_goal[t][ft][1] = float(_ft_goal[t][ft][1]) - delta
		_plan_t[t] = float(_plan_t[t]) - delta
		if float(_plan_t[t]) <= 0.0:
			_plan_t[t] = PLAN_EVERY + _rng.randf_range(-3.0, 3.0)
			_replan(t)

func _replan(t: int) -> void:
	var mine: int = _alive_on(t)
	var theirs: int = _alive_on(1 - t)
	# the freshest thing anyone on the side has seen
	var focus := Vector3.INF
	var age := 1e9
	for c in _contacts[t]:
		if float(c[1]) < age:
			age = float(c[1])
			focus = c[0]
	var was: String = plan[t]
	var now := "sweep"
	if mine * 3 <= theirs * 2 and theirs >= 3:
		now = "hold"
	elif focus != Vector3.INF:
		now = "assault"
	if mode.by_points:
		# the points are the plan (`_point_for`)
		now = "sweep"
	plan[t] = now
	_plan_at[t] = focus
	_ft_goal[t] = {}
	if t == 0 and now != was and not scripted:
		Sim.report(String(PLAN_SAY[now]), Sim.Ev.INFO)
	# Whoever is standing about with nothing to do takes the new orders now
	# rather than when he next gets round to asking.
	for m in _teams[t]:
		if is_instance_valid(m) and m is Soldier and (m as Soldier).state == Soldier.ROAM:
			(m as Soldier).new_orders()

## Where a fire team is going under the side's plan. Worked out once and kept
## for a few seconds, so the three of them are given the same place.
func _team_goal(t: int, ft: int) -> Vector3:
	var have: Dictionary = _ft_goal[t]
	if have.has(ft) and float(have[ft][1]) > 0.0:
		return have[ft][0]
	if mode.by_points:
		var z: CaptureZone = _point_for(t, ft, _middle_of(t, ft))
		if z != null:
			_point_of[t][ft] = z
			have[ft] = [z.global_position, _rng.randf_range(5.0, 9.0)]
			return z.global_position
	# towards the other side's end is -z for us and +z for them
	var fwd: float = -1.0 if t == 0 else 1.0
	var teams_n: int = maxi(ceili(float(side_size(t)) / float(FIRETEAM)), 1)
	var lane: float = (float(ft) - float(teams_n - 1) * 0.5) * minf(52.0, 180.0 / float(teams_n))
	var at := Vector3.INF
	match String(plan[t]):
		"assault":
			var focus: Vector3 = _plan_at[t]
			if focus != Vector3.INF:
				# the line from our end to the contact, and the two sides of it
				var from := Vector3(centre.x, 0.0, centre.y - fwd * 110.0)
				var axis := Vector3(focus.x - from.x, 0.0, focus.z - from.z)
				axis = axis.normalized() if axis.length() > 1.0 else Vector3(0, 0, fwd)
				var side := Vector3(-axis.z, 0.0, axis.x)
				match ft % 3:
					0:
						at = focus - axis * 22.0          # short of it: the base of fire
					1:
						at = focus + side * 30.0 + axis * 6.0
					_:
						at = focus - side * 30.0 + axis * 6.0
		"hold":
			at = Vector3(centre.x + lane, 0.0,
				centre.y - fwd * _rng.randf_range(45.0, 85.0))
	if at == Vector3.INF:
		# the sweep, and whatever could not be placed: forward in its own lane
		at = Vector3(centre.x + lane, 0.0, centre.y + fwd * _rng.randf_range(10.0, 100.0))
	at.x = clampf(at.x, centre.x - HALF + 8.0, centre.x + HALF - 8.0)
	at.z = clampf(at.z, centre.y - HALF + 8.0, centre.y + HALF - 8.0)
	var p: Vector3 = _free_near(at)
	if p == Vector3.INF:
		p = _spots[_rng.randi() % _spots.size()]
	have[ft] = [p, _rng.randf_range(7.0, 11.0)]
	return p


## The point each fire team of a side is after, when the match is for them.
var _point_of := {0: {}, 1: {}}

## Which of the points fire team `ft` of side `t`, now about `from`, should go to: the
## nearest that is not theirs, with the teams spread over them; one of their own that
## is being taken off them before that; and with nothing to take, one of theirs to
## stand on. (-1: whoever drives something, and goes by himself.)
func _point_for(t: int, ft: int, from: Vector3) -> CaptureZone:
	var best: CaptureZone = null
	var least := INF
	var ours: float = 1.0 if t == 0 else -1.0
	for z in mode.zones:
		if not is_instance_valid(z):
			continue
		var cost: float = Vector2(z.global_position.x - from.x, z.global_position.z - from.z).length()
		if z.owner_team == t:
			cost += -40.0 if z.contested or z.taking * ours < 0.0 else 90.0
		for other in (_point_of[t] as Dictionary):
			if int(other) != ft and _point_of[t][other] == z:
				cost += 45.0
		if ft >= 0 and (_point_of[t] as Dictionary).get(ft) == z:
			cost -= 25.0
		if cost < least:
			least = cost
			best = z
	return best

## Where the men of a fire team are, or where they will come in.
func _middle_of(t: int, ft: int) -> Vector3:
	var at := Vector3.ZERO
	var n := 0
	for m in _teams[t]:
		if is_instance_valid(m) and m is Soldier and fireteam_of(m) == ft and (m as Soldier).is_alive():
			at += (m as Soldier).global_position
			n += 1
	if n > 0:
		return at / float(n)
	return Vector3(centre.x, 0.0, centre.y + (110.0 if NetLink.local_team(t) == 0 else -110.0))

func hud_state() -> Dictionary:
	# who shows on the map: your own side always, theirs when a UAV is up or
	# when they have just given themselves away by firing
	var dots: Array = []
	# and the same in metres, for a map that follows him rather than one fixed
	# to the arena
	var dots_w: Array = []
	for s in soldiers:
		if not is_instance_valid(s):
			continue
		var sd := s as Soldier
		var at := Vector2(sd.global_position.x, sd.global_position.z)
		if sd.team == 0:
			dots.append([map_uv(sd.global_position), 0])
			dots_w.append([at, 0])
		elif streaks.uav_t > 0.0 or sd.loud > 0.0:
			dots.append([map_uv(sd.global_position), 1])
			dots_w.append([at, 1])
	return {"kills": kills, "deaths": deaths, "headshots": headshots,
		"blue": (_teams[0] as Array).size(), "red": (_teams[1] as Array).size(),
		"streak": streaks.streak, "bank": streaks.bank, "streaks": Killstreaks.chosen_streaks(), "uav": streaks.uav_t,
		"jammed": float(Killstreaks.jammed[0]),
		"emp": float(Killstreaks.emp_t[0]),
		"map": map_tex, "dots": dots, "dots_w": dots_w,
		"points": mode.zones if mode != null and mode.by_points else [],
		"area": Rect2(_corner, Vector2(HALF * 2.0, HALF * 2.0)),
		"me_w": Vector2(player.global_position.x, player.global_position.z)
			if is_instance_valid(player) else centre,
		"me": map_uv(player.global_position) if is_instance_valid(player) else Vector2(0.5, 0.5),
		"yaw": player.yaw if is_instance_valid(player) else 0.0}
