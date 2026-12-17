class_name StarshipDecks
extends RefCounted
## The inside of the starship: one space from the foot of the cargo ramp to the
## pilot's seat.
##
## Everything comes off one table of rooms. The walls are drawn from it, the
## floors a man walks are cut from it (`HoldSpace`), and a round or a grenade
## asks the same floors where the walls are. Nothing is joined to anything
## else: there is one frame for the whole ship, so a doorway, the stairs and
## the head of the ramp are places in it rather than seams between two of them,
## and a shot down the spine of the ship does not know it has passed one.
##
## In the ship's own frame: y up off the cargo deck, -z forward.

## How far back the hull ends and the ramp begins, and the ramp.
const STERN := 62.0
const RAMP_HALF := 6.0
const RAMP_LEN := 16.0
const WELL_TOP := 7.0
## How high the bridge deck is over the cargo deck.
const UPPER := 5.0

## Each room: its name, then x from and to, y from and to, z from and to.
const ROOMS := [
	["bay", -9.0, 9.0, 0.0, 8.5, 10.0, 58.0],
	["well", -6.0, 6.0, 0.0, 7.0, 58.0, 62.0],
	["spine", -1.5, 1.5, 0.0, 2.8, -26.0, 9.6],
	["armoury", 1.9, 8.0, 0.0, 2.8, -2.0, 8.0],
	["quarters", -8.0, -1.9, 0.0, 2.8, -2.0, 8.0],
	["galley", 1.9, 8.0, 0.0, 2.8, -16.0, -4.0],
	["reactor", -8.0, -1.9, 0.0, 3.6, -16.0, -4.0],
	["stair", -1.5, 1.5, 0.0, 8.2, -36.0, -26.0],
	["bridge", -7.0, 7.0, 5.0, 8.2, -52.0, -36.0],
	["ops", 1.9, 7.0, 5.0, 7.8, -35.6, -24.5],
	["cabin", -7.0, -1.9, 5.0, 7.8, -35.6, -24.5],
]
## The ways between them, the same numbers: as deep as the wall they go
## through, or of no depth at all where two rooms are open to each other.
const DOORS := [
	["bay", -1.2, 1.2, 0.0, 2.4, 9.6, 10.0],
	["well", -6.0, 6.0, 0.0, 7.0, 58.0, 58.0],
	["stair foot", -1.5, 1.5, 0.0, 2.8, -26.0, -26.0],
	["stair head", -1.5, 1.5, 5.0, 8.2, -36.0, -36.0],
	["armoury", 1.5, 1.9, 0.0, 2.2, 2.0, 3.8],
	["quarters", -1.9, -1.5, 0.0, 2.2, 2.0, 3.8],
	["galley", 1.5, 1.9, 0.0, 2.2, -11.0, -9.2],
	["reactor", -1.9, -1.5, 0.0, 2.2, -11.0, -9.2],
	["ops", 3.2, 5.0, 5.0, 7.2, -36.0, -35.6],
	["cabin", -5.0, -3.2, 5.0, 7.2, -36.0, -35.6],
]
## The bridge's windows, through its walls and the hull outside them.
const WINDOWS := [
	["", -6.5, -2.3, 5.75, 7.75, -52.6, -52.0],
	["", -2.0, 2.0, 5.75, 7.75, -52.6, -52.0],
	["", 2.3, 6.5, 5.75, 7.75, -52.6, -52.0],
	["", -7.6, -7.0, 5.9, 7.5, -50.6, -44.8],
	["", -7.6, -7.0, 5.9, 7.5, -44.0, -38.2],
	["", 7.0, 7.6, 5.9, 7.5, -50.6, -44.8],
	["", 7.0, 7.6, 5.9, 7.5, -44.0, -38.2],
]
## The pilot's eye in the seat, and where he stands to get into it.
const EYE := Vector3(0.0, 6.4, -48.6)
const HELM := Vector3(0.0, 5.0, -47.0)
## The ramp's switch, on the wall at the after end of the bay.
const SWITCH := Vector3(8.6, 1.3, 55.5)

static func _in(r: Array, p: Vector3) -> bool:
	return p.x > float(r[1]) and p.x < float(r[2]) and p.y > float(r[3]) and p.y < float(r[4]) \
		and p.z > float(r[5]) and p.z < float(r[6])

static func _open(p: Vector3) -> bool:
	for set_v in [ROOMS, DOORS, WINDOWS]:
		for r in set_v:
			if _in(r, p):
				return true
	return false

## The floors, for `HoldSpace`: each room kept a body's width in from its
## walls, and each way through carried on into the rooms either side of it, so
## one floor is always underfoot before the last one ends.
static func floors() -> Array:
	var b: float = HoldSpace.BODY
	var out: Array = []
	for r in ROOMS:
		var z := {"x0": float(r[1]) + b, "x1": float(r[2]) - b, "z0": float(r[5]) + b, "z1": float(r[6]) - b,
			"y0": float(r[3]), "y1": float(r[3]), "top": float(r[4])}
		if String(r[0]) == "stair":
			# up as it goes forward, and open at both ends
			z["z0"] = float(r[5])
			z["z1"] = float(r[6])
			z["y0"] = UPPER
			z["pad"] = 0.0
		elif String(r[0]) == "well":
			z["z1"] = float(r[6])
			z["pad"] = 0.0
		out.append(z)
	for d in DOORS:
		var across: bool = float(d[2]) - float(d[1]) < 0.5      # a way through in x
		var on: float = b + 0.05
		var z := {"y0": float(d[3]), "y1": float(d[3]), "top": float(d[4])}
		z["x0"] = float(d[1]) + (-on if across else b)
		z["x1"] = float(d[2]) + (on if across else -b)
		z["z0"] = float(d[5]) + (b if across else -on)
		z["z1"] = float(d[6]) + (-b if across else on)
		if String(d[0]) == "stair head":
			z["z1"] = float(d[6])
		out.append(z)
	return out

## What stands on the floors: [middle, size].
static func solids() -> Array:
	return [
		# the bay's cargo, down its sides, a lane left clear between
		[Vector3(-6.9, 1.3, 19.0), Vector3(2.4, 2.6, 6.1)], [Vector3(-6.9, 1.3, 27.0), Vector3(2.4, 2.6, 6.1)],
		[Vector3(-6.9, 3.95, 23.0), Vector3(2.4, 2.6, 6.1)],
		[Vector3(6.9, 1.3, 21.0), Vector3(2.4, 2.6, 6.1)], [Vector3(6.6, 0.6, 30.0), Vector3(1.6, 1.2, 1.6)],
		[Vector3(7.2, 0.6, 32.4), Vector3(1.6, 1.2, 1.6)], [Vector3(-7.2, 0.6, 40.0), Vector3(1.6, 1.2, 1.6)],
		[Vector3(-7.0, 0.45, 43.0), Vector3(2.2, 0.9, 1.4)], [Vector3(7.0, 0.45, 44.0), Vector3(2.2, 0.9, 1.4)],
		# the bridge: the pilot's chair and desk, two more either side, the
		# chart table behind
		[Vector3(0.0, 5.55, -48.45), Vector3(0.7, 1.1, 0.75)], [Vector3(0.0, 5.4, -50.4), Vector3(3.2, 0.8, 0.9)],
		[Vector3(-4.6, 5.4, -50.4), Vector3(3.0, 0.8, 0.9)], [Vector3(4.6, 5.4, -50.4), Vector3(3.0, 0.8, 0.9)],
		[Vector3(-4.6, 5.5, -48.8), Vector3(0.65, 1.0, 0.65)], [Vector3(4.6, 5.5, -48.8), Vector3(0.65, 1.0, 0.65)],
		[Vector3(-4.2, 5.45, -42.0), Vector3(2.6, 0.9, 1.6)], [Vector3(4.2, 5.45, -42.0), Vector3(2.6, 0.9, 1.6)],
		# below decks
		[Vector3(7.55, 1.0, 3.0), Vector3(0.7, 2.0, 8.0)], [Vector3(4.6, 0.45, 5.6), Vector3(2.2, 0.9, 0.9)],
		[Vector3(-7.4, 1.0, 5.4), Vector3(1.0, 2.0, 2.1)], [Vector3(-7.4, 1.0, 0.4), Vector3(1.0, 2.0, 2.1)],
		[Vector3(-4.4, 1.0, 7.5), Vector3(2.1, 2.0, 0.9)],
		[Vector3(5.0, 0.4, -10.0), Vector3(1.2, 0.8, 4.0)], [Vector3(7.6, 0.5, -10.0), Vector3(0.7, 1.0, 9.0)],
		[Vector3(-5.2, 1.8, -10.0), Vector3(2.2, 3.6, 2.2)],
		[Vector3(6.5, 5.5, -30.0), Vector3(0.9, 1.0, 8.0)], [Vector3(-6.2, 5.3, -27.0), Vector3(1.4, 0.6, 2.1)],
		[Vector3(-6.5, 5.4, -32.0), Vector3(0.8, 0.8, 1.8)],
	]

static func build(skin: Material) -> Node3D:
	var hold := Node3D.new()
	hold.name = "Decks"
	var wall := MeshKit.panelled(Color(0.66, 0.69, 0.72), 0.6, 0.1, 1.2)
	var deck := MeshKit.panelled(Color(0.27, 0.29, 0.32), 0.8, 0.2, 1.5)
	var dark := MeshKit.mat(Color(0.15, 0.16, 0.19), 0.6, 0.4)
	var lit := MeshKit.mat(Color(0.9, 0.95, 1.0), 0.5, 0.0, Color(0.85, 0.93, 1.0))
	var screen := MeshKit.mat(Color(0.05, 0.12, 0.16), 0.3, 0.0, Color(0.10, 0.45, 0.62))
	var mark := MeshKit.mat(Color(0.85, 0.65, 0.12), 0.7, 0.1)
	var crate := MeshKit.panelled(Color(0.36, 0.42, 0.34), 0.7, 0.15, 1.0)
	var w_st := MeshKit.begin()
	var d_st := MeshKit.begin()
	for set_v in [ROOMS, DOORS, WINDOWS]:
		for r in set_v:
			_room(r, w_st, d_st)
	hold.add_child(MeshKit.mi(MeshKit.finish(w_st, wall), "Walls"))
	FlightDeck.stairs(d_st, Vector3(0, 0, -26), Vector3(0, UPPER, -36), 3.0)
	hold.add_child(MeshKit.mi(MeshKit.finish(d_st, deck), "Floors"))
	_fit(hold, dark, lit, screen, mark, crate)
	_lights(hold)
	hold.add_child(_ramp(skin, deck, mark))
	hold.set_meta("half", Vector3(RAMP_HALF, WELL_TOP, STERN))
	hold.set_meta("walk", floors())
	hold.set_meta("solid", solids())
	hold.set_meta("crates", solids().slice(0, 9))
	hold.set_meta("treads", [[Vector3(0, 0, -26), Vector3(0, UPPER, -36), 3.0, 0.2]])
	hold.set_meta("ramp_len", RAMP_LEN)
	hold.set_meta("helm", HELM)
	hold.set_meta("ramp_switch", SWITCH)
	# as far forward as anything is driven: the bay's front wall
	hold.set_meta("drive_z0", 10.0)
	return hold

## A room's six faces, each left out wherever another room, a way through or
## a window is on the other side of it. The holes are cut by the same table as
## the floors, so there is no door to see that cannot be walked through and no
## wall to walk through that can be seen.
static func _room(r: Array, w_st: SurfaceTool, d_st: SurfaceTool) -> void:
	var lo := Vector3(float(r[1]), float(r[3]), float(r[5]))
	var hi := Vector3(float(r[2]), float(r[4]), float(r[6]))
	for ax in 3:
		if hi[ax] - lo[ax] < 0.01:
			return
	for ax in 3:
		var u: int = (ax + 1) % 3
		var v: int = (ax + 2) % 3
		var us: PackedFloat32Array = _cuts(u, lo[u], hi[u])
		var vs: PackedFloat32Array = _cuts(v, lo[v], hi[v])
		for end in 2:
			var at: float = lo[ax] if end == 0 else hi[ax]
			var n := Vector3.ZERO
			n[ax] = 1.0 if end == 0 else -1.0
			# the stairs are their own floor
			if ax == 1 and end == 0 and String(r[0]) == "stair":
				continue
			for i in us.size() - 1:
				for j in vs.size() - 1:
					var mid := Vector3.ZERO
					mid[ax] = at - n[ax] * 0.02
					mid[u] = (us[i] + us[i + 1]) * 0.5
					mid[v] = (vs[j] + vs[j + 1]) * 0.5
					if _open(mid):
						continue
					# and the sky outside a window, whose pane is the hull's
					if String(r[0]) == "" and (mid.z < -52.6 or absf(mid.x) > 7.6):
						continue
					# and open air at the head of the ramp
					if String(r[0]) == "well" and ax == 2 and end == 1:
						continue
					var q: Array = []
					for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var p := Vector3.ZERO
						p[ax] = at
						p[u] = us[c[0]]
						p[v] = vs[c[1]]
						q.append(p)
					MeshKit.quad_n(d_st if ax == 1 and end == 0 else w_st, q[0], q[1], q[2], q[3], n)

static func _cuts(ax: int, a: float, b: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([a, b])
	var k: int = [1, 3, 5][ax]
	for set_v in [ROOMS, DOORS, WINDOWS]:
		for r in set_v:
			for e in 2:
				var x: float = float(r[k + e])
				if x > a + 0.001 and x < b - 0.001 and not out.has(x):
					out.append(x)
	out.sort()
	return out

## The fittings: what `solids` says is there, drawn, and what is only to look at.
static func _fit(hold: Node3D, dark: Material, lit: Material, screen: Material, mark: Material,
		crate: Material) -> void:
	var sol: Array = solids()
	var ds := MeshKit.begin()
	var ls := MeshKit.begin()
	var ss := MeshKit.begin()
	var ms := MeshKit.begin()
	var cs := MeshKit.begin()
	for i in sol.size():
		var c: Vector3 = sol[i][0]
		var s: Vector3 = sol[i][1]
		if i < 9:
			MeshKit.box(cs, s, c)
			for e in [-1.0, 1.0]:
				MeshKit.box(ds, Vector3(s.x + 0.06, 0.12, 0.12), c + Vector3(0, s.y * 0.5 - 0.06, e * (s.z * 0.5 - 0.06)))
		elif absf(s.x - 2.2) < 0.01 and absf(s.y - 3.6) < 0.01:
			# the reactor: a lit column in a cage, floor to ceiling
			MeshKit.box(ls, Vector3(0.9, s.y, 0.9), c)
			for y in [0.2, 1.2, 2.4, 3.4]:
				MeshKit.box(ds, Vector3(s.x, 0.3, s.z), Vector3(c.x, y, c.z))
		elif s.y >= 1.0 and s.x < 0.8 and s.z < 0.8:
			# a chair: the pan, the back, the post it is on
			MeshKit.box(ds, Vector3(s.x * 0.8, 0.12, s.z * 0.8), Vector3(c.x, c.y - 0.05, c.z))
			MeshKit.box(ds, Vector3(s.x * 0.8, 0.75, 0.12), Vector3(c.x, c.y + 0.35, c.z + s.z * 0.42))
			MeshKit.box(ds, Vector3(0.16, s.y * 0.5, 0.16), c - Vector3(0, s.y * 0.25, 0))
		else:
			MeshKit.box(ds, s, c)
	# the desks' screens, tipped up at whoever sits at them
	for x in [-5.3, -3.9, -1.0, 0.0, 1.0, 3.9, 5.3]:
		MeshKit.box(ss, Vector3(0.85, 0.02, 0.5), Vector3(x, 5.815, -50.35))
	for x in [-4.2, 4.2]:
		MeshKit.box(ss, Vector3(2.2, 0.02, 1.2), Vector3(x, 5.915, -42.0))
	for z in [-33.0, -31.0, -29.0, -27.0]:
		MeshKit.box(ss, Vector3(0.04, 0.7, 1.4), Vector3(6.97, 6.6, z))
	MeshKit.box(ss, Vector3(0.05, 0.5, 0.4), SWITCH + Vector3(0.36, 0.0, 0.0))
	# ribs up the bay's sides, across its ceiling, and the lane down its floor
	for k in 8:
		var z: float = 13.0 + float(k) * 6.0
		for sx in [-1.0, 1.0]:
			MeshKit.box(ds, Vector3(0.22, 8.5, 0.35), Vector3(sx * 8.89, 4.25, z))
		MeshKit.box(ds, Vector3(18.0, 0.25, 0.35), Vector3(0, 8.37, z))
	for sx in [-1.0, 1.0]:
		MeshKit.box(ms, Vector3(0.16, 0.012, 50.0), Vector3(sx * 4.6, 0.006, 36.0))
		MeshKit.box(ms, Vector3(0.12, 7.0, 0.03), Vector3(sx * 6.1, 3.5, 57.98))
		MeshKit.box(ls, Vector3(0.35, 0.06, 44.0), Vector3(sx * 4.5, 8.22, 34.0))
	# strip lights down the passage, over the stairs and in every room
	for z in [-22.0, -14.0, -6.0, 2.0, 8.0]:
		MeshKit.box(ls, Vector3(0.5, 0.05, 1.8), Vector3(0, 2.775, z))
	MeshKit.box(ls, Vector3(0.5, 0.05, 5.0), Vector3(0, 8.175, -31.0))
	for x in [-4.6, 4.6]:
		MeshKit.box(ls, Vector3(0.4, 0.05, 11.0), Vector3(x, 8.175, -43.5))
	for at in [Vector3(4.9, 2.775, 3), Vector3(-4.9, 2.775, 3), Vector3(4.9, 2.775, -10), Vector3(4.4, 7.775, -30),
			Vector3(-4.4, 7.775, -30)]:
		MeshKit.box(ls, Vector3(0.5, 0.05, 2.4), at)
	for it in [[cs, crate, "Cargo"], [ds, dark, "Fittings"], [ls, lit, "Strips"], [ss, screen, "Screens"],
			[ms, mark, "Marks"]]:
		var m: MeshInstance3D = MeshKit.mi(MeshKit.finish(it[0], it[1]), it[2])
		if it[2] != "Cargo" and it[2] != "Fittings":
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hold.add_child(m)

## Lamps with no shadows, and nothing spent on any of them from a distance.
static func _lights(hold: Node3D) -> void:
	for l in [[Vector3(0, 7.2, 18), 15.0, 2.2], [Vector3(0, 7.2, 34), 15.0, 2.2], [Vector3(0, 6.5, 50), 15.0, 2.2],
			[Vector3(0, 2.4, 2), 8.0, 1.0], [Vector3(0, 2.4, -14), 9.0, 1.0], [Vector3(0, 7.0, -30), 9.0, 1.1],
			[Vector3(0, 7.6, -44), 11.0, 1.2], [Vector3(5, 2.4, 3), 6.0, 0.9], [Vector3(-5, 2.4, 3), 6.0, 0.9],
			[Vector3(5, 2.4, -10), 7.0, 0.9], [Vector3(-3.6, 2.4, -10), 7.0, 1.4], [Vector3(4.4, 7.2, -30), 7.0, 0.8],
			[Vector3(-4.4, 7.2, -30), 7.0, 0.8]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.omni_range = l[1]
		o.light_energy = l[2]
		o.light_color = Color(0.93, 0.96, 1.0) if (l[0] as Vector3).x > -3.0 else Color(0.6, 0.85, 1.0)
		o.shadow_enabled = false
		o.distance_fade_enabled = true
		o.distance_fade_begin = 120.0
		o.distance_fade_length = 40.0
		hold.add_child(o)

## How far up from level the shut ramp lies: from the cargo deck to the top of
## the opening.
static func shut_angle() -> float:
	return asin(WELL_TOP / RAMP_LEN)

static func _ramp(skin: Material, deck: Material, mark: Material) -> Node3D:
	var r := Node3D.new()
	r.name = "Ramp"
	r.position = Vector3(0, 0, STERN)
	r.set_meta("shut_angle", shut_angle())
	r.set_meta("deck_w", PackedFloat32Array([RAMP_HALF, RAMP_HALF]))
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(RAMP_HALF * 2.0 - 0.1, 0.3, RAMP_LEN), Vector3(0, -0.21, RAMP_LEN * 0.5))
	r.add_child(MeshKit.mi(MeshKit.finish(st, skin), "RampSkin"))
	var dk := MeshKit.begin()
	MeshKit.box(dk, Vector3(RAMP_HALF * 2.0 - 0.3, 0.06, RAMP_LEN - 0.1), Vector3(0, -0.03, RAMP_LEN * 0.5))
	r.add_child(MeshKit.mi(MeshKit.finish(dk, deck), "RampDeck"))
	var mk := MeshKit.begin()
	for k in 10:
		MeshKit.box(mk, Vector3(RAMP_HALF * 1.6, 0.02, 0.12), Vector3(0, 0.005, 1.0 + float(k) * 1.5))
	r.add_child(MeshKit.mi(MeshKit.finish(mk, mark), "RampTreads"))
	return r
