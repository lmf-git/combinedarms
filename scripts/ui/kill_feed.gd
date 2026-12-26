class_name KillFeed
## Who killed whom, and with what -- the strip in the top corner.
##
## A kill went into the running log as a sentence, "Viper 3 dropped Hostile 2",
## with nothing to say what did it. Each kill is a line of its own here: the
## killer, a picture of the weapon, a mark for a headshot, and the man it
## killed, each name in its side's colour.
##
## What did it is `cause`: anything that hurts by some means other than a
## bullet -- a grenade, a rocket, a bomb -- says so here for the length of the
## call that deals the damage, and whoever is hit writes it down. A bullet sets
## nothing; it is put down to whatever the man who fired it had in his hands.
##
## The guns are drawn from their own models (`GunModel.silhouette`), so the
## picture in the feed is the weapon you saw him carrying. The rest -- a
## grenade, a burst, a bomb, a vehicle -- are drawn here.

## What is doing the damage right now, or "" for a bullet.
static var cause := ""
## The round doing the damage right now went through a wall, or the skin of
## something, on its way: the kill is a wallbang. It goes in the feed as the
## weapon with "|wall" on the end, so it travels wherever the weapon does.
static var wall := false

## Unit-height outlines of each gun, ready to scale: id -> [aspect, polys].
static var _norm := {}

const TEAM_COL := {0: Color(0.42, 0.76, 1.0), 1: Color(1.0, 0.42, 0.34), -1: Color(0.86, 0.86, 0.86)}

## What hurt him: what the damage says it was, or what the man who did it
## was holding.
##
## Something called in as a killstreak -- the attack helicopter, the gunship
## he is flying -- says so with a "streak" meta, and that is what it is put
## down to, whatever it fired.
static func weapon_of(from: Node) -> String:
	var w: String = _weapon_of(from)
	return w + "|wall" if wall else w

## Causes that are a blast rather than a weapon of their own. One of these
## put down to someone who can be named goes in the feed as what he had --
## the killstreak, the gun, the vehicle -- and a burst beside it: "heli|boom".
const BLAST := ["explosion", "missile"]

static func _weapon_of(from: Node) -> String:
	var known: bool = from != null and is_instance_valid(from)
	var boom: String = "|boom" if BLAST.has(cause) else ""
	if known and from.has_meta("streak"):
		return String(from.get_meta("streak")) + boom
	if boom != "" and known:
		var base: String = _carried(from)
		if base != "" and base != "explosion":
			return base + boom
	if cause != "":
		return cause
	return _carried(from)

## What `from` itself fights with, cause aside.
static func _carried(from: Node) -> String:
	if from == null or not is_instance_valid(from):
		return "explosion"
	if from is Soldier:
		return (from as Soldier).kit
	if from.has_method("gun_spec"):
		return String((from.call("gun_spec") as Dictionary).get("id", "carbine"))
	if from is Tank:
		return "tank"
	if from is Aircraft:
		return "air"
	return "explosion"

## A weapon as the feed carries it: [what did it, through a wall, by a blast].
static func split(weapon: String) -> Array:
	var walled := false
	var boom := false
	if weapon.ends_with("|wall"):
		walled = true
		weapon = weapon.substr(0, weapon.length() - 5)
	if weapon.ends_with("|boom"):
		boom = true
		weapon = weapon.substr(0, weapon.length() - 5)
	return [weapon, walled, boom]

## What he has done to himself, for the line that tells him so. A killstreak goes by its name.
const HIS_OWN := {"grenade": "grenade", "c4": "C4", "claymore": "claymore", "mine": "mine", "law": "rocket",
	"rpg": "rocket", "javelin": "missile", "stinger": "missile", "gl": "40 mm round", "m79": "40 mm round",
	"mortar": "mortar", "fire": "fire", "flamer": "fire", "aa20": "shells"}

static func own_doing(weapon: String) -> String:
	var id: String = split(weapon)[0]
	match id:
		"fall":
			return "you fell to your death"
		"crash":
			return "you hit it too fast to live through"
		"", "explosion":
			return "you were killed by an explosion"
	if HIS_OWN.has(id):
		return "you were killed by your own %s" % String(HIS_OWN[id])
	if streak_of(id) != "":
		return "you were killed by your own %s" % Killstreaks.name_of(id).to_lower()
	return "you were killed"

## A name to put in the feed for whoever this is.
static func name_of(n: Node, player: Node = null) -> String:
	if n == null or not is_instance_valid(n):
		return ""
	if player != null and n == player:
		return "YOU"
	if n is Soldier:
		return (n as Soldier).callsign
	if n.has_method("display_name"):
		return String(n.call("display_name"))
	return String(n.name)

## Who had the last of a vehicle or an aircraft, by name: whoever hit it here, or whoever hit it on
## another machine (`NetLink.net_hit`, which leaves his name on it); "" for nobody.
static func had_by(what: Node) -> String:
	var by: Variant = what.get("last_by") if is_instance_valid(what) else null
	if is_instance_valid(by):
		return name_of(Killstreaks.whose(by))
	return String((what.get_meta(&"net_by") as Array)[0]) if is_instance_valid(what) \
		and what.has_meta(&"net_by") else ""

static func team_of(n: Node) -> int:
	if n == null or not is_instance_valid(n):
		return -1
	if "team" in n:
		return int(n.get("team"))
	if "side" in n:
		return int(n.get("side"))
	return -1

static func colour(team: int) -> Color:
	return TEAM_COL.get(team, TEAM_COL[-1])

# ---------------------------------------------------------------------- icons
static func _gun(id: String) -> Array:
	if _norm.has(id):
		return _norm[id]
	var polys: Array = GunModel.silhouette(id)
	if polys.is_empty():
		_norm[id] = []
		return []
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in polys:
		for v in (p as PackedVector2Array):
			lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
			hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
	var h: float = maxf(hi.y - lo.y, 0.001)
	var out: Array = []
	for p in polys:
		var q := PackedVector2Array()
		# muzzle to the right, the way the feed reads: killer, gun, victim
		for v in (p as PackedVector2Array):
			q.append(Vector2((hi.x - v.x) / h, (hi.y - v.y) / h))
		if Geometry2D.triangulate_polygon(q).is_empty():
			continue
		out.append(q)
	var entry: Array = [(hi.x - lo.x) / h, out]
	_norm[id] = entry
	return entry

## The same outlines as something to draw, by id: cut into triangles once. Cut
## up again for each line of the feed every frame, and a point at a time, a gun
## was a fifth of a millisecond.
static var _drawn := {}

static func _gun_mesh(id: String) -> ArrayMesh:
	if _drawn.has(id):
		return _drawn[id]
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector2Array()
	var idx := PackedInt32Array()
	for p in (_gun(id)[1] as Array):
		for k in Geometry2D.triangulate_polygon(p):
			idx.append(v.size() + k)
		v.append_array(p)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	if not idx.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_drawn[id] = m
	return m

## The next gun's that has not been drawn yet, made: one of them, while there is time to. The
## first kill with each held its frame up for up to three thousandths of a second. False when
## there are none left.
static func get_ahead() -> bool:
	for g: Dictionary in Firearm.KIT:
		if not _drawn.has(String(g["id"])):
			_gun_mesh(String(g["id"]))
			return true
	return false

static func _gun_of(id: String) -> Array:
	return _gun(id) if Firearm.index_of(id) > 0 or id == "carbine" else []

## How wide the icon for `id` is drawn at height `h`. A gun goes by its
## length rather than its height -- a pistol the size of a rifle reads as a
## rifle -- so a fifty is long and a pistol is short.
static func icon_width(id: String, h: float) -> float:
	var gun: Array = _gun_of(id)
	if gun.is_empty():
		return h * (2.0 if streak_of(id) != "" else 1.6)
	return clampf(float(gun[0]) * h * 0.72, h * 1.4, h * 5.0)

## Draw the icon for `id` with its left edge at `at.x`, centred on `at.y`,
## `h` tall. Returns how wide it was.
static func draw_icon(ci: CanvasItem, id: String, at: Vector2, h: float, col: Color) -> float:
	var shade := Color(0, 0, 0, col.a * 0.7)
	var gun: Array = _gun_of(id)
	if not gun.is_empty() and not (gun[1] as Array).is_empty():
		var aspect: float = gun[0]
		var w: float = icon_width(id, h)
		var s: float = w / aspect
		var top := Vector2(at.x, at.y - s * 0.5)
		var m := _gun_mesh(id)
		ci.draw_mesh(m, null, Transform2D(0.0, Vector2(s, s), 0.0, top + Vector2(1.2, 1.2)), shade)
		ci.draw_mesh(m, null, Transform2D(0.0, Vector2(s, s), 0.0, top), col)
		return w
	var w2: float = icon_width(id, h)
	var c0 := at + Vector2(w2 * 0.5, 0)
	var st: String = streak_of(id)
	if st != "":
		for pass_i in 2:
			var cs: Color = shade if pass_i == 0 else col
			var os := c0 + (Vector2(1.2, 1.2) if pass_i == 0 else Vector2.ZERO)
			draw_streak(ci, st, os, h * 0.72, cs, shade)
		return w2
	for pass_i in 2:
		var c: Color = shade if pass_i == 0 else col
		var o := c0 + (Vector2(1.2, 1.2) if pass_i == 0 else Vector2.ZERO)
		_shape(ci, id, o, h, c)
	return w2

static func _poly(ci: CanvasItem, o: Vector2, s: float, flat: Array, c: Color) -> void:
	var q := PackedVector2Array()
	var i := 0
	while i + 1 < flat.size():
		q.append(o + Vector2(float(flat[i]), float(flat[i + 1])) * s)
		i += 2
	ci.draw_colored_polygon(q, c)

## The icons that are not guns, each in a box `h` tall centred on `o`. Drawn
## in units of half the height, so (-1, -1) is the top left.
static func _shape(ci: CanvasItem, id: String, o: Vector2, h: float, c: Color) -> void:
	var s: float = h * 0.5
	match id:
		"grenade":
			ci.draw_circle(o + Vector2(0, 0.18) * s, 0.62 * s, c)
			_poly(ci, o, s, [-0.22, -0.55, 0.22, -0.55, 0.22, -0.30, -0.22, -0.30], c)
			_poly(ci, o, s, [0.22, -0.55, 0.62, -0.30, 0.70, 0.30, 0.58, 0.30, 0.50, -0.22, 0.18, -0.42], c)
			ci.draw_arc(o + Vector2(-0.42, -0.62) * s, 0.20 * s, 0.0, TAU, 12, c, maxf(1.0, s * 0.12))
		"fire":
			# a flame, and the lighter one inside it
			_poly(ci, o, s, [0.05, -1.0, 0.45, -0.35, 0.62, 0.15, 0.40, 0.75, 0.0, 0.92,
				-0.42, 0.72, -0.60, 0.20, -0.35, -0.15, -0.22, 0.10, -0.12, -0.45], c)
		"fall", "crash":
			# head first, and the ground
			ci.draw_circle(o + Vector2(0.0, 0.42) * s, 0.21 * s, c)
			var lf: float = maxf(1.4, s * 0.17)
			ci.draw_line(o + Vector2(0.0, 0.25) * s, o + Vector2(0.0, -0.35) * s, c, lf * 1.3)
			ci.draw_line(o + Vector2(0.0, -0.35) * s, o + Vector2(-0.34, -0.95) * s, c, lf)
			ci.draw_line(o + Vector2(0.0, -0.35) * s, o + Vector2(0.34, -0.95) * s, c, lf)
			ci.draw_line(o + Vector2(0.0, 0.05) * s, o + Vector2(-0.52, 0.40) * s, c, lf)
			ci.draw_line(o + Vector2(0.0, 0.05) * s, o + Vector2(0.52, 0.40) * s, c, lf)
			ci.draw_line(o + Vector2(-0.95, 0.92) * s, o + Vector2(0.95, 0.92) * s, c, lf)
		"claymore":
			# the curved box on its legs, and the fan it throws
			_poly(ci, o, s, [-0.9, -0.55, 0.0, -0.75, 0.9, -0.55, 0.9, 0.15, 0.0, -0.05, -0.9, 0.15], c)
			var lw2: float = maxf(1.2, s * 0.12)
			ci.draw_line(o + Vector2(-0.6, 0.1) * s, o + Vector2(-0.8, 0.8) * s, c, lw2)
			ci.draw_line(o + Vector2(0.6, 0.1) * s, o + Vector2(0.8, 0.8) * s, c, lw2)
		"mine":
			# a buried disc, the ground over it, the plate on top
			_poly(ci, o, s, [-1.0, 0.15, 1.0, 0.15, 0.85, 0.55, -0.85, 0.55], c)
			_poly(ci, o, s, [-0.35, -0.15, 0.35, -0.15, 0.35, 0.15, -0.35, 0.15], c)
			ci.draw_line(o + Vector2(-1.4, 0.15) * s, o + Vector2(1.4, 0.15) * s, c, maxf(1.0, s * 0.1))
		"c4":
			# the block, and its detonator's wire
			_poly(ci, o, s, [-1.0, -0.35, 1.0, -0.35, 1.0, 0.45, -1.0, 0.45], c)
			ci.draw_arc(o + Vector2(0.5, -0.55) * s, 0.25 * s, PI, TAU, 8, c, maxf(1.0, s * 0.12))
		"tank", "roadkill":
			_poly(ci, o, s, [-1.5, 0.15, 1.5, 0.15, 1.25, 0.70, -1.25, 0.70], c)
			_poly(ci, o, s, [-0.85, 0.15, -0.65, -0.35, 0.45, -0.35, 0.70, 0.15], c)
			_poly(ci, o, s, [0.45, -0.20, 1.75, -0.24, 1.75, -0.12, 0.45, -0.08], c)
		"air", "strafe":
			_poly(ci, o, s, [1.6, 0.0, 1.1, -0.12, -1.2, -0.12, -1.5, -0.05, -1.5, 0.05,
				-1.2, 0.12, 1.1, 0.12], c)
			_poly(ci, o, s, [0.35, -0.10, -0.40, -0.95, -0.70, -0.95, -0.35, -0.10], c)
			_poly(ci, o, s, [0.35, 0.10, -0.40, 0.95, -0.70, 0.95, -0.35, 0.10], c)
			_poly(ci, o, s, [-1.05, -0.10, -1.45, -0.50, -1.60, -0.50, -1.40, -0.05], c)
			_poly(ci, o, s, [-1.05, 0.10, -1.45, 0.50, -1.60, 0.50, -1.40, 0.05], c)
		"wall":
			# a brick wall, and the round going in one side and out the other
			for br in [[-0.85, -0.05, -0.95], [0.05, 0.85, -0.95], [-0.85, -0.45, -0.3],
					[-0.35, 0.35, -0.3], [0.45, 0.85, -0.3], [-0.85, -0.05, 0.35], [0.05, 0.85, 0.35]]:
				_poly(ci, o, s, [br[0], br[2], br[1], br[2], br[1], br[2] + 0.55, br[0], br[2] + 0.55], c)
			var lw: float = maxf(1.5, s * 0.2)
			ci.draw_line(o + Vector2(-1.6, 0.5) * s, o + Vector2(-0.95, 0.25) * s, c, lw)
			ci.draw_line(o + Vector2(0.95, -0.25) * s, o + Vector2(1.3, -0.38) * s, c, lw)
			_poly(ci, o, s, [1.62, -0.5, 1.2, -0.62, 1.32, -0.18], c)
		"head":
			ci.draw_arc(o, 0.62 * s, 0.0, TAU, 20, c, maxf(1.2, s * 0.16))
			ci.draw_line(o + Vector2(-0.95, 0) * s, o + Vector2(-0.35, 0) * s, c, maxf(1.2, s * 0.14))
			ci.draw_line(o + Vector2(0.35, 0) * s, o + Vector2(0.95, 0) * s, c, maxf(1.2, s * 0.14))
			ci.draw_line(o + Vector2(0, -0.95) * s, o + Vector2(0, -0.35) * s, c, maxf(1.2, s * 0.14))
			ci.draw_line(o + Vector2(0, 0.35) * s, o + Vector2(0, 0.95) * s, c, maxf(1.2, s * 0.14))
			ci.draw_circle(o, 0.14 * s, c)
		_:
			# a burst: whatever went off, it went off here
			var q2 := PackedVector2Array()
			for i in 16:
				var a2: float = TAU * float(i) / 16.0
				var r: float = (0.95 if i % 2 == 0 else 0.42) * s
				q2.append(o + Vector2(cos(a2), sin(a2)) * r)
			ci.draw_colored_polygon(q2, c)

# -------------------------------------------------------------- killstreaks
## The killstreaks that have a mark of their own: the same one the deploy
## menu shows, so a kill by one is put down to the thing you called in.
const STREAKS := ["uav", "cuav", "smoke", "supply", "vest", "mortar", "missile", "sentry", "hmg",
	"strike", "carpet", "wp", "strafe", "dogs", "swarm", "heli", "chopper", "gunship", "cruise",
	"armour", "jugg", "emp", "tacnuke", "stratnuke"]
## Other names the damage goes by for one of them.
const STREAK_ALIAS := {"switchblade": "swarm", "nuke": "tacnuke", "napalm": "wp",
	"barrage": "mortar"}

static func streak_of(id: String) -> String:
	var s: String = STREAK_ALIAS.get(id, id)
	return s if STREAKS.has(s) else ""

## A killstreak's mark centred on `c`, `u` a third of its size. `bg` is what
## it is drawn on, for the holes in it.
static func draw_streak(ci: CanvasItem, id: String, c: Vector2, u: float, col: Color,
		bg := Color(0, 0, 0, 0)) -> void:
	match id:
		"uav":
			_streak_plane(ci, c, u, col, 0.0, true)
			ci.draw_arc(c + Vector2(0, u * 0.9), u * 0.5, PI * 1.15, PI * 1.85, 10, col, 1.5)
		"cuav":
			_streak_plane(ci, c, u * 0.8, col, 0.0, true)
			ci.draw_line(c + Vector2(-u, -u), c + Vector2(u, u), Color(1.0, 0.4, 0.3), 2.5)
		"smoke":
			for k in 4:
				ci.draw_circle(c + Vector2((float(k) - 1.5) * u * 0.55, u * 0.15 - sin(float(k)) * u * 0.25),
					u * 0.42, col)
		"supply", "vest":
			ci.draw_rect(Rect2(c - Vector2(u * 0.75, u * 0.25), Vector2(u * 1.5, u)), col, false, 2.0)
			ci.draw_line(c + Vector2(-u * 0.75, u * 0.25), c + Vector2(u * 0.75, u * 0.25), col, 2.0)
			ci.draw_arc(c - Vector2(0, u * 0.55), u * 0.6, PI, TAU, 14, col, 1.5)
			if id == "vest":
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.3, u * 0.35), c + Vector2(u * 0.3, u * 0.35),
					c + Vector2(u * 0.22, u * 0.7), c + Vector2(-u * 0.22, u * 0.7)]), col)
		"mortar", "missile":
			for k in 3:
				var p: Vector2 = c + Vector2((float(k) - 1.0) * u * 0.6, -u * 0.2)
				ci.draw_line(p + Vector2(0, -u * 0.5), p + Vector2(0, u * 0.6), col, 2.5)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-u * 0.12, -u * 0.5),
					p + Vector2(u * 0.12, -u * 0.5), p + Vector2(0, -u * 0.8)]), col)
		"sentry":
			ci.draw_line(c + Vector2(0, -u * 0.2), c + Vector2(-u * 0.6, u * 0.8), col, 2.0)
			ci.draw_line(c + Vector2(0, -u * 0.2), c + Vector2(u * 0.6, u * 0.8), col, 2.0)
			ci.draw_line(c + Vector2(0, -u * 0.2), c + Vector2(0, u * 0.8), col, 2.0)
			ci.draw_rect(Rect2(c + Vector2(-u * 0.4, -u * 0.55), Vector2(u * 0.6, u * 0.4)), col)
			ci.draw_line(c + Vector2(u * 0.2, -u * 0.38), c + Vector2(u * 1.0, -u * 0.38), col, 3.0)
		"hmg":
			# the gun on its post, over a row of sandbags
			ci.draw_line(c + Vector2(-u * 0.8, -u * 0.35), c + Vector2(u * 1.0, -u * 0.35), col, 3.0)
			ci.draw_rect(Rect2(c + Vector2(-u * 0.75, -u * 0.55), Vector2(u * 0.6, u * 0.4)), col)
			ci.draw_line(c + Vector2(-u * 0.45, -u * 0.2), c + Vector2(-u * 0.45, u * 0.3), col, 2.0)
			for k in 3:
				ci.draw_rect(Rect2(c + Vector2(-u + float(k) * u * 0.68, u * 0.35), Vector2(u * 0.6, u * 0.4)), col)
		"strike", "carpet", "wp":
			_streak_plane(ci, c - Vector2(0, u * 0.3), u * 0.9, col, 0.0, false)
			for k in 3:
				ci.draw_circle(c + Vector2((float(k) - 1.0) * u * 0.45, u * 0.55 + float(k) * u * 0.1), u * 0.12,
					Color(1.0, 0.55, 0.2) if id == "wp" else col)
		"strafe":
			_streak_plane(ci, c - Vector2(u * 0.2, u * 0.3), u * 0.9, col, 0.0, false)
			for k in 4:
				var q: Vector2 = c + Vector2(-u * 0.6 + float(k) * u * 0.4, u * 0.7)
				ci.draw_line(q, q + Vector2(u * 0.1, -u * 0.2), col, 2.0)
		"dogs":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-u, 0), c + Vector2(u * 0.4, -u * 0.1),
				c + Vector2(u * 0.6, -u * 0.6), c + Vector2(u, -u * 0.4), c + Vector2(u * 0.7, u * 0.1),
				c + Vector2(u * 0.5, u * 0.7), c + Vector2(u * 0.3, u * 0.7), c + Vector2(u * 0.2, u * 0.2),
				c + Vector2(-u * 0.5, u * 0.2), c + Vector2(-u * 0.6, u * 0.7), c + Vector2(-u * 0.8, u * 0.7),
				c + Vector2(-u * 0.8, u * 0.1)]), col)
		"swarm":
			for k in 4:
				var a: float = TAU * float(k) / 4.0 + 0.4
				_streak_plane(ci, c + Vector2(cos(a), sin(a)) * u * 0.55, u * 0.35, col, a, true)
		"heli", "chopper":
			ci.draw_line(c + Vector2(-u * 1.1, -u * 0.55), c + Vector2(u * 1.1, -u * 0.55), col, 2.0)
			ci.draw_line(c + Vector2(0, -u * 0.55), c + Vector2(0, -u * 0.25), col, 2.0)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.6, -u * 0.25), c + Vector2(u * 0.3, -u * 0.25),
				c + Vector2(u * 0.55, u * 0.15), c + Vector2(u * 0.2, u * 0.35), c + Vector2(-u * 0.6, u * 0.3)]), col)
			ci.draw_line(c + Vector2(-u * 0.6, 0), c + Vector2(-u * 1.1, -u * 0.1), col, 2.5)
			if id == "chopper":
				ci.draw_line(c + Vector2(u * 0.4, u * 0.25), c + Vector2(u * 0.9, u * 0.75), Color(1.0, 0.86, 0.4), 2.0)
		"gunship":
			_streak_plane(ci, c, u, col, 0.0, false)
			ci.draw_line(c + Vector2(-u * 0.2, u * 0.1), c + Vector2(-u * 0.9, u * 0.9), Color(1.0, 0.86, 0.4), 2.0)
		"cruise":
			ci.draw_line(c + Vector2(-u, u * 0.5), c + Vector2(u, -u * 0.5), col, 4.0)
			ci.draw_line(c + Vector2(-u * 0.2, u * 0.1), c + Vector2(-u * 0.5, -u * 0.35), col, 2.0)
		"armour":
			ci.draw_rect(Rect2(c + Vector2(-u * 0.9, 0), Vector2(u * 1.8, u * 0.55)), col)
			ci.draw_rect(Rect2(c + Vector2(-u * 0.4, -u * 0.35), Vector2(u * 0.8, u * 0.4)), col)
			ci.draw_line(c + Vector2(u * 0.3, -u * 0.18), c + Vector2(u * 1.1, -u * 0.3), col, 3.0)
			ci.draw_arc(c - Vector2(0, u * 0.9), u * 0.6, PI, TAU, 14, col, 1.5)
		"jugg":
			ci.draw_circle(c - Vector2(0, u * 0.45), u * 0.38, col)
			ci.draw_rect(Rect2(c + Vector2(-u * 0.6, -u * 0.05), Vector2(u * 1.2, u * 0.95)), col)
			ci.draw_rect(Rect2(c + Vector2(-u * 0.25, -u * 0.6), Vector2(u * 0.5, u * 0.12)), bg)
		"emp":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(u * 0.15, -u), c + Vector2(-u * 0.5, u * 0.1),
				c + Vector2(0, u * 0.1), c + Vector2(-u * 0.15, u), c + Vector2(u * 0.5, -u * 0.1),
				c + Vector2(0, -u * 0.1)]), Color(0.6, 0.85, 1.0))
		"tacnuke", "stratnuke":
			ci.draw_circle(c, u * 0.25, col)
			for k in 3:
				var a2: float = TAU * float(k) / 3.0 - PI * 0.5
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(cos(a2 - 0.5), sin(a2 - 0.5)) * u * 0.4,
					c + Vector2(cos(a2 - 0.5), sin(a2 - 0.5)) * u, c + Vector2(cos(a2 + 0.5), sin(a2 + 0.5)) * u,
					c + Vector2(cos(a2 + 0.5), sin(a2 + 0.5)) * u * 0.4]),
					Color(1.0, 0.35, 0.25) if id == "stratnuke" else Color(1.0, 0.75, 0.25))
		_:
			ci.draw_circle(c, u * 0.4, col)

## A small aeroplane from above, nose up the icon: delta for a drone.
static func _streak_plane(ci: CanvasItem, c: Vector2, u: float, col: Color, turn: float, drone: bool) -> void:
	var pts := PackedVector2Array()
	if drone:
		pts = PackedVector2Array([Vector2(0, -u), Vector2(u, u * 0.5), Vector2(0, u * 0.2), Vector2(-u, u * 0.5)])
	else:
		pts = PackedVector2Array([Vector2(0, -u), Vector2(u * 0.12, -u * 0.3), Vector2(u, 0),
			Vector2(u * 0.12, u * 0.1), Vector2(u * 0.08, u * 0.6), Vector2(u * 0.4, u * 0.85),
			Vector2(-u * 0.4, u * 0.85), Vector2(-u * 0.08, u * 0.6), Vector2(-u * 0.12, u * 0.1),
			Vector2(-u, 0), Vector2(-u * 0.12, -u * 0.3)])
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + p.rotated(turn))
	ci.draw_colored_polygon(out, col)
