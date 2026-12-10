class_name HandgunModel
## What the hand guns share: the slide-and-frame automatic each pistol's own
## file (`scripts/infantry/guns/`) builds on, and the grip, trigger guard and
## red dot the revolver uses too. `GunModel` owns the kit, the materials and
## the outline recording these are drawn with.
##
## The grip was one side outline given three centimetres of thickness: a flat
## plank with square edges, raked back four degrees when the hand on it is
## posed at sixteen (`Pilot._hands_on_weapon`), with the trigger guard a solid
## plate and the trigger lost inside it. Now the grip is rounded sections
## stacked down the hand's own rake -- narrower at the front strap than the
## back, a little swell under the palm, the magazine's base plate under it --
## and the guard is a loop you can see through with a trigger in it.
##
## Weapon space is `GunModel`'s: muzzle down -Z, profile in (z, y).

## The line the grip runs down, in (z, y): the rake the trigger hand is
## posed to, so the fingers close round the grip and not round air beside it.
const AXIS := Vector2(0.27, -0.96)

## Each gun's grip: [half depth fore and aft, half width, where it ends
## below the hand]. A Glock is a fat square handful, a Makarov a slim one.
const GRIPS := {
	"pistol": [0.0255, 0.0148, 0.050],
	"glock": [0.0275, 0.0155, 0.052],
	"m1911": [0.0240, 0.0140, 0.050],
	"deagle": [0.0290, 0.0165, 0.056],
	"makarov": [0.0225, 0.0140, 0.042],
	"fiveseven": [0.0270, 0.0145, 0.056],
	"qsz92": [0.0250, 0.0148, 0.048],
	"revolver": [0.0215, 0.0160, 0.046],
}

## Where the hand closes, in (z, y).
static func _hold() -> Vector2:
	return Vector2(Firearm.GRIP_R.z, Firearm.GRIP_R.y)

## A rounded grip from `s0` to `s1` along `AXIS` (metres from where the hand
## holds it, + down). `hd` half its depth, `hw` half its width; `swell` how
## much fuller it is under the palm, `flare` how much wider at the bottom
## (a magazine well), `fore` how much narrower the front strap is than the
## back. `hold` and `axis` put it somewhere other than under a hand gun's
## slide: a rifle's grip, behind its trigger.
static func grip(st: SurfaceTool, s0: float, s1: float, hd: float, hw: float,
		swell := 0.0012, flare := 0.0, fore := 0.14, stations := 7, seg := 16,
		hold := Vector2.INF, axis := AXIS) -> void:
	var a: Vector2 = axis.normalized()
	var d := Vector2(-a.y, a.x)          # rearward, square to the rake
	if d.x < 0.0:
		d = -d
	var h: Vector2 = _hold() if hold == Vector2.INF else hold
	var rings: Array = []
	var back := PackedVector2Array()
	var front := PackedVector2Array()
	for i in stations:
		var t: float = float(i) / float(stations - 1)
		var c: Vector2 = h + a * lerpf(s0, s1, t)
		var grow: float = swell * sin(PI * t) + flare * smoothstep(0.6, 1.0, t)
		var dd: float = hd + grow
		var ww: float = hw + grow * 0.6
		back.append(c + d * dd)
		front.append(c - d * dd)
		var ring := PackedVector3Array()
		for j in seg:
			var th: float = TAU * float(j) / float(seg)
			var cs: float = cos(th)
			var sn: float = sin(th)
			var x: float = signf(cs) * pow(absf(cs), 0.8) * ww
			var dz: float = signf(sn) * pow(absf(sn), 0.8) * dd
			x *= 1.0 + fore * dz / dd
			var p: Vector2 = c + d * dz
			ring.append(Vector3(x, p.y, p.x))
		rings.append(ring)
	if GunModel._rec_on:
		var out := PackedVector2Array()
		for q in back:
			out.append(Vector2(q.x, q.y))
		for i in range(front.size() - 1, -1, -1):
			out.append(front[i])
		GunModel._rec.append(out)
		return
	GunModel._touched[st] = true
	var mid: Vector2 = h + a * (s0 + s1) * 0.5
	MeshKit.loft(st, rings, Vector3(0, mid.y, mid.x), true, true, false, Callable(), true)

## The trigger guard as an open loop ahead of the grip, and the trigger in
## it. `top` is the underside of the frame the guard hangs from, `front`
## where its forward bow is.
static func guard_and_trigger(m: SurfaceTool, top := -0.022, front := -0.036,
		square := false) -> void:
	var dy: float = top + 0.022
	var nose: Array = [front, top - 0.014, front, top - 0.026] if square \
		else [front, top - 0.012, front + 0.006, top - 0.027]
	var pts: Array = [front, top + 0.002]
	pts.append_array(nose)
	pts.append_array([front + 0.015, -0.054 + dy, 0.014, -0.054 + dy, 0.014, -0.047 + dy,
		front + 0.017, -0.048 + dy, front + 0.010, -0.044 + dy, front + 0.006, top - 0.010,
		front + 0.006, top + 0.002])
	GunModel.slab(m, GunModel._p(pts), 0.0055)
	# the trigger: a curved blade, face forward
	GunModel.slab(m, GunModel._p([-0.011, top, -0.004, top, -0.005, top - 0.010,
		-0.003, top - 0.019, -0.007, top - 0.020, -0.011, top - 0.011]), 0.003)

static func build_pistol(k: GunModel.Kit, g: Dictionary, glock: bool, panels := false) -> void:
	var m := k.at("metal")
	var f := k.at("furn")
	var id := String(g["id"])
	var ln: float = g["len"]
	var gd: Array = GRIPS.get(id, GRIPS["pistol"])
	var hd: float = gd[0]
	var hw: float = gd[1]
	var s1: float = gd[2]
	# the slide: cocking serrations at the back, the front bevelled down
	var sf: float = -ln - 0.012
	GunModel.slab(m, GunModel._p([0.055, -0.001, 0.055, 0.031, 0.040, 0.033, sf + 0.008, 0.033,
		sf, 0.024, sf, -0.001]), 0.013 if not glock else 0.0135)
	for i in 4:
		GunModel.blk(m, Vector3(0.028, 0.026, 0.0025), Vector3(0, 0.016, 0.046 - i * 0.006))
	GunModel.tube(m, 0.0065, 0.0065, sf, -ln - 0.02, Vector3(0, 0.014, 0), 8)
	if glock:
		# the compensator cuts in the top of the slide
		GunModel.blk(m, Vector3(0.020, 0.006, 0.008), Vector3(0, 0.034, sf + 0.016))
	GunModel.blk(m, Vector3(0.004, 0.008, 0.006), Vector3(0, 0.037, sf + 0.008))
	GunModel.blk(m, Vector3(0.018, 0.008, 0.006), Vector3(0, 0.037, 0.045))
	# the frame above the grip: the dust cover, the bridge over the trigger,
	# and the tang that sits in the web of the hand
	GunModel.slab(f, GunModel._p([0.066, -0.002, -ln + 0.004, -0.002, -ln + 0.004, -0.020,
		-0.032, -0.020, -0.030, -0.024, 0.000, -0.024, 0.004, -0.032, 0.052, -0.032,
		0.058, -0.022, 0.070, -0.014, 0.077, -0.008]), 0.0125)
	guard_and_trigger(f, -0.022, -0.036, glock)
	grip(f, -0.060, s1, hd, hw, 0.0014, 0.0008)
	# what is under the grip: the magazine's base plate, or the magazine
	# itself standing out of it
	var mag_s: float = 0.0
	if glock:
		mag_s = 0.064
	elif g.get("ext_mag", false):
		mag_s = 0.030
	if mag_s > 0.0:
		grip(k.at("mag"), s1 - 0.004, s1 + mag_s, hd - 0.004, hw - 0.003, 0.0, 0.0, 0.10, 4)
		grip(k.at("dark"), s1 + mag_s, s1 + mag_s + 0.006, hd - 0.002, hw - 0.0015, 0.0, 0.0, 0.10, 2)
	else:
		grip(k.at("dark"), s1 - 0.001, s1 + 0.005, hd + 0.0008, hw + 0.0006, 0.0, 0.0, 0.12, 2)
	if panels and not g.get("ext_mag", false):
		# grip panels either side in the magazine's material (wood, bakelite),
		# short of the front and back straps so the frame shows round them
		grip(k.at("mag"), -0.040, s1 - 0.008, hd - 0.0055, hw + 0.0016, 0.0014, 0.0, 0.10, 6)
	hand_dot(k, g)

## A red dot on a hand gun: a small open window on a plate on the slide,
## round the dot `GunModel.build` hangs at the sight height.
static func hand_dot(k: GunModel.Kit, g: Dictionary) -> void:
	if not g.get("dot", false):
		return
	var m := k.at("metal")
	var sy: float = g["sight"]
	var top := 0.040
	GunModel.blk(m, Vector3(0.026, sy - 0.012 - top, 0.034), Vector3(0, (sy - 0.012 + top) * 0.5, -0.05))
	for sx in [-1.0, 1.0]:
		GunModel.blk(m, Vector3(0.004, 0.024, 0.030), Vector3(sx * 0.012, sy, -0.05))
	GunModel.blk(m, Vector3(0.028, 0.004, 0.030), Vector3(0, sy + 0.013, -0.05))
