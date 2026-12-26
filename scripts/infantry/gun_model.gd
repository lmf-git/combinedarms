class_name GunModel
## What each weapon looks like.
##
## Every long gun was the same three boxes with the numbers changed: a carbine,
## a Kalashnikov and a fifty were one grey brick of different lengths. Each is
## built here from its own side profile -- an outline in the plane of the bore,
## given its thickness -- so the shape that tells one from another across a
## street is the shape it has: the AR's flat top and buffer tube, the AK's dust
## cover and gas tube and curved magazine, the shotgun's wooden wrist, the SCAR's
## long monolithic upper. And each is the colour it is: black, flat dark earth,
## wood, olive.
##
## Weapon space is `Firearm`'s: the muzzle points down -Z, the origin sits on the
## bore line above where the trigger hand closes, and a profile is drawn in
## (z, y). The "Mag" and "Muzzle" nodes are what the rest of the game reaches
## for, and they are where they always were.
##
## Every part's outline is also written down when asked for, which is what the
## kill feed draws its icon from: the picture beside a kill is this gun's own
## silhouette, and cannot drift from it.

const BLACK := Color(0.085, 0.085, 0.09)
const POLY := Color(0.11, 0.11, 0.105)
const PARK := Color(0.17, 0.17, 0.165)
const FDE := Color(0.56, 0.47, 0.33)
const COYOTE := Color(0.50, 0.42, 0.30)
const OD := Color(0.29, 0.31, 0.21)
const WOOD := Color(0.43, 0.24, 0.11)
const PLUM := Color(0.38, 0.17, 0.11)
const STAINLESS := Color(0.62, 0.63, 0.64)

## Recording: each part's outline goes here instead of into a mesh.
static var _rec_on := false
static var _rec: Array = []
static var _sil_cache := {}
## The surface tools something has been put into: an empty one is not made
## into a mesh.
static var _touched := {}

## The parts of one gun as it is built, by finish.
class Kit:
	var tools := {}
	var mats := {}
	## Where a moving part turns about, by key ("hammer", "trigger").
	var pivots := {}

	func add(key: String, m: Material) -> void:
		mats[key] = m
		tools[key] = MeshKit.begin()

	func at(key: String) -> SurfaceTool:
		return tools[key]

# --------------------------------------------------------------------- parts
## Bipods, folded forward under the barrel: [half the gap between the legs,
## height, hinge z, leg length, leg thickness]. Each leg is its own part on
## a hinge, so it can be swung down onto whatever the weapon is laid on
## (`Pilot._swing_bipod`).
const BIPODS := {
	"lmg": [0.013, -0.024, -0.36, 0.17, 0.006],
	"fifty": [0.022, -0.030, -0.32, 0.32, 0.009],
	"m60": [0.014, -0.010, -0.50, 0.20, 0.006],
	"rpk": [0.012, -0.004, -0.50, 0.17, 0.005],
}

static func _bipod(b: Array, mat: Material) -> Node3D:
	var node := Node3D.new()
	node.name = "Bipod"
	var ln: float = b[3]
	var w: float = b[4]
	for sx in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "Leg"
		hinge.position = Vector3(float(sx) * float(b[0]), float(b[1]), float(b[2]))
		hinge.set_meta("side", sx)
		hinge.set_meta("len", ln)
		var st := MeshKit.begin()
		MeshKit.box(st, Vector3(w, w, ln), Vector3(0, 0, -ln * 0.5))
		# a foot on the end
		MeshKit.box(st, Vector3(w * 2.2, w * 1.6, w * 2.2), Vector3(0, 0, -ln + w))
		var mi := MeshKit.mi(MeshKit.finish(st, mat), "M")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hinge.add_child(mi)
		node.add_child(hinge)
	return node

static func _p(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var i := 0
	while i + 1 < flat.size():
		out.append(Vector2(float(flat[i]), float(flat[i + 1])))
		i += 2
	return out

## An outline in (z, y), `hw` either side of the bore's plane (or of `x`).
static func slab(st: SurfaceTool, prof: PackedVector2Array, hw: float, x := 0.0) -> void:
	if _rec_on:
		_rec.append(prof)
		return
	_touched[st] = true
	var th := PackedFloat32Array()
	th.resize(prof.size())
	th.fill(hw)
	MeshKit.prism(st, prof, Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0), th,
		Vector3(x, 0, 0))

static func blk(st: SurfaceTool, size: Vector3, at: Vector3) -> void:
	if _rec_on:
		var h := size * 0.5
		_rec.append(_p([at.z - h.z, at.y - h.y, at.z + h.z, at.y - h.y,
			at.z + h.z, at.y + h.y, at.z - h.z, at.y + h.y]))
		return
	_touched[st] = true
	MeshKit.box(st, size, at)

## A round thing along the bore, from z0 to z1 (absolute), centred on `at`'s
## x and y.
static func tube(st: SurfaceTool, r0: float, r1: float, z0: float, z1: float, at: Vector3,
		seg := 10) -> void:
	if _rec_on:
		_rec.append(_p([z0, at.y - r0, z1, at.y - r1, z1, at.y + r1, z0, at.y + r0]))
		return
	_touched[st] = true
	MeshKit.cone(st, r0, r1, z0, z1, Vector3(at.x, at.y, 0.0), seg)

## The same, hollow, with a slot cut along it from `g0` to `g1` degrees round
## (0 out to the right, 90 the top): a receiver with its bolt seen in it.
static func slot_tube(st: SurfaceTool, r: float, z0: float, z1: float, at: Vector3, g0: float, g1: float,
		seg := 14) -> void:
	if _rec_on:
		_rec.append(_p([z0, at.y - r, z1, at.y - r, z1, at.y + r, z0, at.y + r]))
		return
	_touched[st] = true
	var ri: float = r - 0.0028
	var span: float = 360.0 - (g1 - g0)
	var za: float = minf(z0, z1)
	var zb: float = maxf(z0, z1)
	var c := Vector3(at.x, at.y, 0.0)
	var dir := func(k: int) -> Vector3:
		var a: float = deg_to_rad(g1 + span * float(k) / float(seg))
		return Vector3(cos(a), sin(a), 0.0)
	var fa := Vector3(0, 0, za)
	var fb := Vector3(0, 0, zb)
	for k in seg:
		var u: Vector3 = dir.call(k)
		var v: Vector3 = dir.call(k + 1)
		var n: Vector3 = (u + v).normalized()
		MeshKit.quad_n(st, c + u * r + fa, c + v * r + fa, c + v * r + fb, c + u * r + fb, n)
		MeshKit.quad_n(st, c + u * ri + fa, c + v * ri + fa, c + v * ri + fb, c + u * ri + fb, -n)
		for f: Vector3 in [fa, fb]:
			MeshKit.quad_n(st, c + u * ri + f, c + v * ri + f, c + v * r + f, c + u * r + f,
				Vector3(0, 0, -1.0 if f == fa else 1.0))
	# the two lips of the slot
	for k in [0, seg]:
		var u: Vector3 = dir.call(k)
		var n := Vector3(u.y, -u.x, 0.0) * (1.0 if k == 0 else -1.0)
		MeshKit.quad_n(st, c + u * ri + fa, c + u * r + fa, c + u * r + fb, c + u * ri + fb, n)

## A bolt action's receiver: the ring round the breech, the port the case
## comes out of and the rounds go in at (`port`: from, to in degrees), the
## bridge behind it, and the slot the bolt handle turns up out of and is drawn
## back along. It was a plain closed tube: the bolt was worked inside it where
## nobody could see, and the handle moved with nothing for it to move in.
const PORT_Z := Vector2(-0.092, -0.004)
## `well`: loaded down through the top off a clip -- open underneath as well,
## into the magazine, with the guides the clip stands in at the back of it.
static func bolt_receiver(st: SurfaceTool, r: float, port: Vector2, well := false) -> void:
	var at := Vector3(0, 0.004, 0)
	tube(st, r, r, PORT_Z.x, -0.13, at, 14)
	if well:
		# the two sides of it, between the port above and the well below
		slot_tube(st, r, PORT_Z.x, PORT_Z.y, at, -127.0, port.y, 7)
		slot_tube(st, r, PORT_Z.x, PORT_Z.y, at, port.x, 307.0, 5)
		var mz: float = (PORT_Z.x + PORT_Z.y) * 0.5
		var ml: float = PORT_Z.y - PORT_Z.x
		for sx in [-1.0, 1.0]:
			blk(st, Vector3(0.002, 0.036, ml), Vector3(sx * 0.0085, -0.027, mz))
			blk(st, Vector3(0.0030, 0.0085, 0.010), Vector3(sx * 0.0086, 0.0195, PORT_Z.y + 0.001))
		for z in [PORT_Z.x, PORT_Z.y]:
			blk(st, Vector3(0.018, 0.034, 0.002), Vector3(0, -0.028, z))
		blk(st, Vector3(0.017, 0.002, ml), Vector3(0, -0.043, mz))
	else:
		slot_tube(st, r, PORT_Z.x, PORT_Z.y, at, port.x, port.y)
	slot_tube(st, r, PORT_Z.y, 0.080, at, 52.0, 80.0)
	# turned down in the notch; lifted, clear to come back
	slot_tube(st, r, 0.080, 0.103, at, -24.0, 80.0)
	slot_tube(st, r, 0.103, 0.114, at, 48.0, 84.0)
	if well:
		return
	# the follower, up under the bolt
	blk(st, Vector3(0.013, 0.002, 0.070), Vector3(0, -0.0085, (PORT_Z.x + PORT_Z.y) * 0.5))

## A magazine seen from the side: its top at `y_top` between `zf` (front) and
## `zr` (rear), `depth` long, and swept forward by `curve` at the bottom.
static func mag_prof(zf: float, zr: float, y_top: float, depth: float, curve: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(Vector2(zr, y_top))
	out.append(Vector2(zf, y_top))
	for k in [0.35, 0.7, 1.0]:
		var t: float = k
		out.append(Vector2(zf - curve * t * t - (0.004 if t == 1.0 else 0.0), y_top - depth * t))
	for k in [1.0, 0.7, 0.35]:
		var t: float = k
		out.append(Vector2(zr - curve * t * t + (0.003 if t == 1.0 else 0.0), y_top - depth * t))
	return out

## A rifle's box magazine as long fore and aft as the cartridge in it, its
## front wall at `zf`: open at the lips, with a slot down each side to count
## the rounds by (`_rounds_in`), and a base plate. A solid block shorter than
## its cartridges had their points and heads standing out of both ends of it.
## `y_well` is the underside of the receiver: the slot starts below it.
static func box_mag(st: SurfaceTool, id: String, zf: float, y_top: float, y_well: float,
		depth: float, hw: float) -> void:
	var zr: float = mag_back(id, zf)
	var bot: float = y_top - depth
	var mid: float = (y_top + bot) * 0.5
	var zc: float = (zf + zr) * 0.5
	var ln: float = zr - zf
	for z in [zf + 0.0015, zr - 0.0015]:
		blk(st, Vector3(hw * 2.0, depth, 0.003), Vector3(0, mid, z))
	# the sides: solid fore and aft of the slot, and over and under it
	var slot: float = ln * 0.36
	var y1: float = y_well - 0.010
	# no further down than the rounds of a full one go
	var full: float = float(Firearm.spec(id).get("mag", 10)) * float(Firearm.CAL[id]["d"]) * BOX_STEP
	var y0: float = clampf(y_top - full, bot + 0.016, y1 - 0.010)
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hw - 0.001)
		var post: float = (ln - slot) * 0.5
		blk(st, Vector3(0.002, depth, post), Vector3(x, mid, zf + post * 0.5))
		blk(st, Vector3(0.002, depth, post), Vector3(x, mid, zr - post * 0.5))
		blk(st, Vector3(0.002, y_top - y1, slot), Vector3(x, (y_top + y1) * 0.5, zc))
		blk(st, Vector3(0.002, y0 - bot, slot), Vector3(x, (y0 + bot) * 0.5, zc))
	blk(st, Vector3(hw * 2.0 + 0.004, 0.006, ln + 0.006), Vector3(0, bot - 0.003, zc))

## The back of a `box_mag` for `id` with its front at `zf`.
static func mag_back(id: String, zf: float) -> float:
	return zf + cartridge_len(id) + 0.010

## A Picatinny rail from z0 to z1 along y, seen from the side: square teeth.
static func rail(st: SurfaceTool, z0: float, z1: float, y: float, hw := 0.011) -> void:
	var a: float = maxf(z0, z1)
	var b: float = minf(z0, z1)
	var pts: Array = [a, y, a, y + 0.006]
	var z: float = a
	var up := true
	while z - 0.0052 > b:
		z -= 0.0052
		if up:
			pts.append_array([z, y + 0.006, z, y + 0.010])
		else:
			pts.append_array([z, y + 0.010, z, y + 0.006])
		up = not up
	pts.append_array([b, y + (0.010 if not up else 0.006), b, y])
	slab(st, _p(pts), hw)

## A long gun's pistol grip: rounded sections down its rake, as a hand gun's
## is (`HandgunModel.grip`), rather than an outline cut from a plank.
## `steep` < 1 stands it more upright.
static func pistol_grip(st: SurfaceTool, steep := 1.0, hw := 0.016) -> void:
	HandgunModel.grip(st, -0.040, 0.070, 0.0225, hw * 0.92, 0.0015, 0.0, 0.16, 7, 16,
		Vector2(0.056, -0.075), Vector2(0.285 * steep, -0.96))

static func trigger_guard(st: SurfaceTool, y := -0.055) -> void:
	blk(st, Vector3(0.010, 0.005, 0.058), Vector3(0, y - 0.023, -0.004))
	blk(st, Vector3(0.010, 0.026, 0.006), Vector3(0, y - 0.012, -0.033))
	blk(st, Vector3(0.004, 0.018, 0.006), Vector3(0, y - 0.010, 0.026))
	# the trigger, curved, on its pin in the lower receiver
	var t: SurfaceTool = cur.at("trigger") if cur != null else st
	if cur != null:
		cur.pivots["trigger"] = Vector3(0, y + 0.002, -0.004)
	slab(t, _p([-0.010, y + 0.004, -0.003, y + 0.004, -0.004, y - 0.006, -0.002, y - 0.016,
		-0.006, y - 0.017, -0.010, y - 0.007]), 0.003)

## Where a glass sight's eyepiece is, in the weapon's own frame: `z` the back
## face of the glass the eye looks into, `r` its radius, `front` and `obj_r`
## the objective's. The tube sizes are `sights`' own; keep the two together.
static func eyepiece(g: Dictionary) -> Dictionary:
	match String(g.get("reticle", "cross")):
		"chevron":
			return {"z": 0.03, "r": 0.020, "front": -0.18, "obj_r": 0.025}
		"ring":
			return {"z": 0.01, "r": 0.018, "front": -0.13, "obj_r": 0.022}
	return {"z": 0.10, "r": 0.0205, "front": -0.27, "obj_r": 0.0235}

## The sight the man has fitted, on top of whatever this gun has to sit it on.
## `front_z` is where an iron front post goes, `base` the top of what it stands on.
static func sights(k: Kit, g: Dictionary, front_z: float, base: float) -> void:
	var st := k.at("metal")
	var sy: float = g["sight"]
	if g.get("scope", false):
		# the glass at each end, set just proud of the caps: dark when the eye
		# is off it, and the window `ScopeView` puts the magnified picture in
		var ep: Dictionary = eyepiece(g)
		var gl := k.at("glass")
		tube(gl, ep["r"], ep["r"], ep["z"], ep["z"] + 0.0012, Vector3(0, sy, 0), 16)
		tube(gl, ep["obj_r"], ep["obj_r"], ep["front"] - 0.0012, ep["front"], Vector3(0, sy, 0), 16)
	if g.get("scope", false) and String(g.get("reticle", "cross")) == "chevron":
		# the prism: short, squat, and square-shouldered on its mount
		# (round enough to be a circle with the eye an inch off the back of it)
		tube(st, 0.024, 0.024, -0.15, 0.03, Vector3(0, sy, 0), 20)
		tube(st, 0.029, 0.029, -0.18, -0.15, Vector3(0, sy, 0), 20)
		blk(st, Vector3(0.040, 0.030, 0.11), Vector3(0, sy - 0.012, -0.06))
		blk(st, Vector3(0.022, sy - base, 0.10), Vector3(0, (sy + base) * 0.5 - 0.01, -0.06))
	elif g.get("scope", false) and String(g.get("reticle", "cross")) == "ring":
		tube(st, 0.022, 0.022, -0.11, 0.01, Vector3(0, sy, 0), 20)
		tube(st, 0.026, 0.026, -0.13, -0.11, Vector3(0, sy, 0), 20)
		blk(st, Vector3(0.020, sy - base, 0.08), Vector3(0, (sy + base) * 0.5 - 0.01, -0.05))
	elif g.get("scope", false):
		# a long tube with a bell at each end and two rings holding it
		tube(st, 0.016, 0.016, -0.19, 0.05, Vector3(0, sy, 0), 16)
		tube(st, 0.027, 0.020, -0.27, -0.19, Vector3(0, sy, 0), 20)
		tube(st, 0.020, 0.024, 0.05, 0.10, Vector3(0, sy, 0), 24)
		blk(st, Vector3(0.008, 0.026, 0.020), Vector3(0.022, sy, -0.06))
		for rz in [-0.13, 0.0]:
			blk(st, Vector3(0.036, sy - base + 0.004, 0.018), Vector3(0, (sy + base) * 0.5, rz))
	elif g.get("dot", false):
		# a window to look through: two posts and a hood, open in the middle
		for sx in [-1.0, 1.0]:
			blk(st, Vector3(0.005, 0.040, 0.045), Vector3(sx * 0.019, sy - 0.006, -0.05))
		blk(st, Vector3(0.043, 0.005, 0.045), Vector3(0, sy + 0.016, -0.05))
		blk(st, Vector3(0.043, maxf(sy - 0.026 - base, 0.006), 0.06),
			Vector3(0, (sy - 0.026 + base) * 0.5, -0.05))
	else:
		# its own irons (`iron_sights.gd`)
		IronSights.rifle(k, g, front_z, base)

const IronSights := preload("res://scripts/infantry/guns/iron_sights.gd")
const Chambers := preload("res://scripts/infantry/guns/chambers.gd")
const DrumAction := preload("res://scripts/infantry/guns/drum_action.gd")

## Each weapon is drawn by its own file under `scripts/infantry/guns/`,
## by id: its finish and its outline, in the parts kit and the helpers here.
const MODELS := {
	"carbine": preload("res://scripts/infantry/guns/carbine.gd"),
	"dmr": preload("res://scripts/infantry/guns/dmr.gd"),
	"scar": preload("res://scripts/infantry/guns/scar.gd"),
	"ak": preload("res://scripts/infantry/guns/ak.gd"),
	"smg": preload("res://scripts/infantry/guns/smg.gd"),
	"vector": preload("res://scripts/infantry/guns/vector.gd"),
	"shotgun": preload("res://scripts/infantry/guns/shotgun.gd"),
	"aa20": preload("res://scripts/infantry/guns/aa20.gd"),
	"lmg": preload("res://scripts/infantry/guns/lmg.gd"),
	"minigun": preload("res://scripts/infantry/guns/minigun.gd"),
	"sniper": preload("res://scripts/infantry/guns/sniper.gd"),
	"fifty": preload("res://scripts/infantry/guns/fifty.gd"),
	"pistol": preload("res://scripts/infantry/guns/pistol.gd"),
	"glock": preload("res://scripts/infantry/guns/glock.gd"),
	"m1911": preload("res://scripts/infantry/guns/m1911.gd"),
	"deagle": preload("res://scripts/infantry/guns/deagle.gd"),
	"revolver": preload("res://scripts/infantry/guns/revolver.gd"),
	"makarov": preload("res://scripts/infantry/guns/makarov.gd"),
	"fiveseven": preload("res://scripts/infantry/guns/fiveseven.gd"),
	"qsz92": preload("res://scripts/infantry/guns/qsz92.gd"),
	"law": preload("res://scripts/infantry/guns/law.gd"),
	"rpg": preload("res://scripts/infantry/guns/rpg.gd"),
	"stinger": preload("res://scripts/infantry/guns/stinger.gd"),
	"javelin": preload("res://scripts/infantry/guns/javelin.gd"),
	"gl": preload("res://scripts/infantry/guns/gl.gd"),
	"mortar": preload("res://scripts/infantry/guns/mortar.gd"),
	"flamer": preload("res://scripts/infantry/guns/flamer.gd"),
	"mosin": preload("res://scripts/infantry/guns/classic.gd"),
	"enfield": preload("res://scripts/infantry/guns/classic.gd"),
	"m16a1": preload("res://scripts/infantry/guns/classic.gd"),
	"m14": preload("res://scripts/infantry/guns/classic.gd"),
	"ak47": preload("res://scripts/infantry/guns/classic.gd"),
	"m60": preload("res://scripts/infantry/guns/classic.gd"),
	"m79": preload("res://scripts/infantry/guns/classic.gd"),
	"fal": preload("res://scripts/infantry/guns/classic.gd"),
	"g3": preload("res://scripts/infantry/guns/classic.gd"),
	"uzi": preload("res://scripts/infantry/guns/classic.gd"),
	"svd": preload("res://scripts/infantry/guns/classic.gd"),
	"rpk": preload("res://scripts/infantry/guns/classic.gd"),
	"bow": preload("res://scripts/infantry/guns/classic.gd"),
}

# ------------------------------------------------------------------- the guns
## A weapon as `g` has it, `quiet` with a suppressor on it. Each is put together
## once, and every one after that is another of the same meshes: a man coming
## back into the fight had his made for him from nothing, a dozen meshes sent to
## the card and then asked for back, and sixty-four men with a rifle were sixty-four
## different rifles to draw.
static func build(g: Dictionary, quiet := false) -> Node3D:
	if _rec_on:
		return _put_together(g, quiet)
	var key: String = key_of(g, quiet)
	if not _made.has(key):
		var outer: bool = MeshKit.noting()
		if not outer:
			MeshKit.note(true)
		var root: Node3D = _put_together(g, quiet)
		root.set_meta(&"rear", _rear_at_eye(root, float(g.get("sight", 0.08))))
		FarMan.keep_gun(key, root)
		if not outer:
			MeshKit.note(false)
		var loose: Array = []
		for c in root.find_children("*", "", true, false):
			c.owner = root
			if c is MultiMeshInstance3D:
				var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
				var at: Array[Transform3D] = []
				for i in mm.instance_count:
					at.append(mm.get_instance_transform(i))
				loose.append([root.get_path_to(c), mm, at])
		var kept := PackedScene.new()
		kept.pack(root)
		root.free()
		_made[key] = [kept, loose]
	var gun: Node3D = (_made[key][0] as PackedScene).instantiate()
	# how many rounds are left in it, and where they are, is each man's own
	for l: Array in _made[key][1]:
		(gun.get_node(l[0]) as MultiMeshInstance3D).multimesh = MeshKit.own_batch(l[1], l[2])
	return gun

## What `g` is kept as, with all that is on it.
static func key_of(g: Dictionary, quiet := false) -> String:
	return "%s|%s|%d" % [g["id"], quiet, g.hash()]

## Those put together so far: [the weapon, its loose rounds] for each.
static var _made := {}

## How far back, in the weapon's own frame, the rearmost part of it reaches
## that is up at the height of the sight line and close to it side to side --
## what would be in the eye if the weapon came back far enough. A rifle's stock
## runs back under the cheek, well below the line, and does not count; an SMG's
## receiver is up level with its sight, and when the butt went into the
## shoulder that receiver went past the eye: the camera was inside it, its sides
## faced away and were not drawn, and what was left was a sight on a mount with
## nothing under it. -INF for a weapon with nothing up there. Kept with it, as
## "rear".
static func _rear_at_eye(root: Node3D, sight: float) -> float:
	var rear := -INF
	var stack: Array = [[root, Transform3D()]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		var xf: Transform3D = it[1]
		for c in n.get_children():
			if not (c is Node3D):
				continue
			var cx: Transform3D = xf * (c as Node3D).transform
			stack.append([c, cx])
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				var m: Mesh = (c as MeshInstance3D).mesh
				for si in m.get_surface_count():
					var vs: PackedVector3Array = MeshKit.arrays_of(m, si)[Mesh.ARRAY_VERTEX]
					for v in vs:
						var q: Vector3 = cx * v
						if q.y > sight - 0.045 and absf(q.x) < 0.05:
							rear = maxf(rear, q.z)
	return rear

## What goes with a moving part in another finish: [which, what it is called].
const GOES_WITH := {"slide": [["sdot", "Dots"]], "cylinder": [["bores", "Bores"]],
	"crane": [["breech", "Breech"], ["fore", "ForeEnd"]]}

static func _put_together(g: Dictionary, quiet: bool) -> Node3D:
	var root := Node3D.new()
	root.name = String(g["id"])
	var k := Kit.new()
	k.add("metal", MeshKit.mat(BLACK, 0.48, 0.45))
	k.add("dark", MeshKit.mat(PARK, 0.6, 0.3))
	k.add("furn", MeshKit.mat(POLY, 0.82, 0.04))
	k.add("mag", MeshKit.mat(BLACK, 0.6, 0.3))
	k.add("pump", MeshKit.mat(WOOD, 0.62, 0.02))
	k.add("glass", MeshKit.mat(Color(0.035, 0.06, 0.085), 0.06, 0.7))
	# the parts that move: a pistol's slide and hammer, the trigger, a
	# rifle's bolt seen in its port; and a pistol's grip panels
	k.add("slide", MeshKit.mat(BLACK, 0.45, 0.5))
	k.add("trigger", MeshKit.mat(BLACK, 0.4, 0.6))
	k.add("hammer", MeshKit.mat(BLACK, 0.4, 0.6))
	k.add("bolt", MeshKit.mat(Color(0.20, 0.20, 0.21), 0.35, 0.8))
	k.add("panel", MeshKit.mat(POLY, 0.8, 0.02))
	k.add("white", MeshKit.mat(Color(0.92, 0.92, 0.88), 0.5, 0.0, Color(0.25, 0.25, 0.22)))
	# the dots on a pistol's sights, which go back with its slide
	k.add("sdot", MeshKit.mat(Color(0.92, 0.92, 0.88), 0.5, 0.0, Color(0.25, 0.25, 0.22)))
	k.add("barrel", MeshKit.mat(Color(0.30, 0.30, 0.31), 0.3, 0.85))
	# a revolver's: the crane that swings out, and the cylinder on it
	k.add("crane", MeshKit.mat(BLACK, 0.4, 0.6))
	k.add("cylinder", MeshKit.mat(BLACK, 0.4, 0.6))
	# ...and the dark inside of its chambers, and of a barrel that tips open
	k.add("bores", MeshKit.mat(Color(0.030, 0.030, 0.032), 0.8, 0.2))
	k.add("breech", MeshKit.mat(Color(0.030, 0.030, 0.032), 0.8, 0.2))
	# (and the wood on it)
	k.add("fore", MeshKit.mat(WOOD, 0.6, 0.02))
	# a barrel that comes back in its receiver, and the brake on the end of it
	k.add("recoil", MeshKit.mat(BLACK, 0.45, 0.5))
	cur = k
	var id := String(g["id"])
	# each weapon's own file (`scripts/infantry/guns/`); anything unknown is
	# drawn as the carbine, as it always was
	(MODELS.get(id, MODELS["carbine"]) as GDScript).call("build", k, g)
	# a long gun drawn with no trigger of its own: one where a hand closes
	if not _rec_on and not _touched.has(k.at("trigger")) and not g.get("hand", false) \
			and not (id in ["minigun", "mortar", "law", "rpg", "stinger", "javelin", "bow"]):
		var ty := -0.050
		k.pivots["trigger"] = Vector3(0, ty + 0.002, -0.004)
		slab(k.at("trigger"), _p([-0.010, ty + 0.004, -0.003, ty + 0.004, -0.004, ty - 0.006, -0.002, ty - 0.016,
			-0.006, ty - 0.017, -0.010, ty - 0.007]), 0.003)
	cur = null
	if _rec_on:
		return null
	if g.has("foregrip"):
		# a vertical fore grip: a clamp on the fore-end and the post under it
		var fg: Vector3 = g["foregrip"]
		var fl: float = Firearm.FOREGRIP_LEN
		# on a pump gun it is clamped to the pump, and goes back and forward
		# with it (`Pilot._hold_weapon`); bolted to the gun it stayed where
		# it was while the pump and the hand on the grip went back without it
		var on_pump: bool = _touched.has(k.at("pump"))
		var clamp_st: SurfaceTool = k.at("pump") if on_pump else k.at("metal")
		var post_st: SurfaceTool = k.at("pump") if on_pump else k.at("furn")
		blk(clamp_st, Vector3(0.030, 0.012, 0.040), fg + Vector3(0, 0.004, 0))
		blk(post_st, Vector3(0.026, fl, 0.030), fg + Vector3(0, -fl * 0.5, 0.002))
		blk(post_st, Vector3(0.030, 0.010, 0.034), fg + Vector3(0, -fl, 0.002))
	if BIPODS.has(id):
		root.add_child(_bipod(BIPODS[id], k.mats["metal"]))
	var can: bool = quiet and Firearm.can_suppress(g)
	var bore_y: float = 0.014 if g.get("hand", false) else 0.004
	# on a barrel that moves, what is on the end of it moves with it
	if can:
		tube(k.at("recoil") if _touched.has(k.at("recoil")) else k.at("metal"), 0.021, 0.021, Firearm.muzzle_z(g) + 0.01 - Firearm.CAN_LEN,
			Firearm.muzzle_z(g) + 0.01, Vector3(0, bore_y, 0), 10)
	# a shotgun's muzzle device, past the end of the barrel
	var dev_len := 0.0
	var mzz: float = Firearm.muzzle_z(g)
	match String(g.get("choke", "none")):
		"choke":
			dev_len = 0.045
			tube(k.at("metal"), 0.0145, 0.0145, mzz + 0.005, mzz - dev_len, Vector3(0, bore_y, 0), 10)
			tube(k.at("metal"), 0.0160, 0.0160, mzz - dev_len + 0.012, mzz - dev_len,
				Vector3(0, bore_y, 0), 10)
		"duckbill":
			# flat and wide: the bore squeezed into a slot across
			dev_len = 0.075
			blk(k.at("metal"), Vector3(0.026, 0.024, 0.02), Vector3(0, bore_y, mzz - 0.005))
			slab(k.at("metal"), _p([mzz - 0.01, bore_y - 0.011, mzz - dev_len, bore_y - 0.006,
				mzz - dev_len, bore_y + 0.006, mzz - 0.01, bore_y + 0.011]), 0.026)
	for key in ["metal", "dark", "furn", "glass", "panel", "white", "barrel"]:
		if not _touched.has(k.at(key)):
			continue
		root.add_child(MeshKit.mi(MeshKit.finish(k.at(key), k.mats[key]),
			{"metal": "Metal", "dark": "Receiver", "furn": "Furniture", "glass": "Glass", "panel": "Panels",
				"white": "Dots", "barrel": "Barrel"}[key]))
	# each moving part a node of its own, about where it turns
	# (`Pilot._work_action`)
	for key in ["slide", "trigger", "hammer", "bolt", "crane", "cylinder", "recoil"]:
		if not _touched.has(k.at(key)):
			continue
		var pn := Node3D.new()
		pn.name = String(key).capitalize()
		var pv: Vector3 = k.pivots.get(key, Vector3.ZERO)
		pn.position = pv
		var pm := MeshKit.mi(MeshKit.finish(k.at(key),
			k.mats["metal"] if key == "slide" else k.mats[key]), "M")
		pm.position = -pv
		pn.add_child(pm)
		# what goes with it, in a finish of its own
		for also: Array in GOES_WITH.get(key, []):
			if not _touched.has(k.at(also[0])):
				continue
			var am := MeshKit.mi(MeshKit.finish(k.at(also[0]), k.mats[also[0]]), also[1])
			am.position = -pv
			pn.add_child(am)
		root.add_child(pn)
	# the cylinder turns on the crane, and swings out with it
	var cyl_n := root.get_node_or_null("Cylinder") as Node3D
	var crane_n := root.get_node_or_null("Crane") as Node3D
	if cyl_n != null:
		if crane_n != null:
			root.remove_child(cyl_n)
			crane_n.add_child(cyl_n)
			cyl_n.position -= crane_n.position
		if k.pivots.has("chambers"):
			var ch: Array = k.pivots["chambers"]
			var drum: bool = g.get("swing_drum", false)
			Chambers.fill(cyl_n, ch[0], ch[1], DrumAction.Model.grenade() if drum else cartridge(id),
				DrumAction.Model.spent_case() if drum else spent_brass(id))
	_port_and_bolt(root, g, k)
	if g.get("dot", false):
		# the dot itself: small, bright, and the only lit thing on the weapon
		# A disc, a little over a millimetre across. It was a box three and a
		# half millimetres square, which at the quarter of a metre the eye is
		# from the window is a square twenty pixels across over the target --
		# where a real dot is a couple of minutes of angle, a point.
		var dm := MeshKit.begin()
		var dc := Vector3(0, float(g["sight"]), -0.05)
		var dr := 0.00075
		var segs := 20
		for i in segs:
			var a0: float = TAU * float(i) / segs
			var a1: float = TAU * float(i + 1) / segs
			dm.set_normal(Vector3(0, 0, 1))
			dm.add_vertex(dc)
			dm.set_normal(Vector3(0, 0, 1))
			dm.add_vertex(dc + Vector3(cos(a1), sin(a1), 0) * dr)
			dm.set_normal(Vector3(0, 0, 1))
			dm.add_vertex(dc + Vector3(cos(a0), sin(a0), 0) * dr)
			# and the other way round, for whatever material it is drawn with
			# through the sights (`ScopeView` puts its own on, culling backs)
			dm.set_normal(Vector3(0, 0, 1))
			dm.add_vertex(dc)
			dm.set_normal(Vector3(0, 0, 1))
			dm.add_vertex(dc + Vector3(cos(a0), sin(a0), 0) * dr)
			dm.set_normal(Vector3(0, 0, 1))
			dm.add_vertex(dc + Vector3(cos(a1), sin(a1), 0) * dr)
		var lit := MeshKit.mat(Color(1.0, 0.1, 0.05), 0.4, 0.0, Color(1.0, 0.12, 0.05))
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		# seen from either side: the fan's winding is not the eye's business
		lit.cull_mode = BaseMaterial3D.CULL_DISABLED
		root.add_child(MeshKit.mi(MeshKit.finish(dm, lit), "Dot"))
	if _touched.has(k.at("pump")):
		var pn := Node3D.new()
		pn.name = "Pump"
		pn.add_child(MeshKit.mi(MeshKit.finish(k.at("pump"), k.mats["pump"]), "M"))
		root.add_child(pn)
	var mag := Node3D.new()
	mag.name = "Mag"
	root.add_child(mag)
	if _touched.has(k.at("mag")):
		var mm := MeshKit.mi(MeshKit.finish(k.at("mag"), k.mats["mag"]), "M")
		mag.add_child(mm)
		_rounds_in(mag, mm, g)
	_touched.clear()
	for c in root.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if c is MultiMeshInstance3D:
			(c as MultiMeshInstance3D).visibility_range_end = 60.0      # the rounds in it
	MeshKit.thin(root)
	var mz := Node3D.new()
	mz.name = "Muzzle"
	mz.position = Vector3(0.0, bore_y, Firearm.muzzle_z(g) - (Firearm.CAN_LEN if can else 0.0)
		- dev_len) + (g.get("bore", Vector3.ZERO) as Vector3)
	root.add_child(mz)
	return root

## The ports that are not the usual size, and what runs in them: where the
## middle of it is, how long and how high, and how far the bolt comes back.
const PORTS := {
	"fifty": {"at": Vector3(0.031, 0.014, -0.085), "size": Vector2(0.135, 0.026), "travel": 0.085},
}

static func _big_port(root: Node3D, p: Dictionary, k: Kit) -> void:
	var at: Vector3 = p["at"]
	var sz: Vector2 = p["size"]
	var pst := MeshKit.begin()
	MeshKit.box(pst, Vector3(0.0014, sz.y, sz.x), at)
	root.add_child(MeshKit.mi(MeshKit.finish(pst, MeshKit.mat(Color(0.02, 0.02, 0.02), 0.9, 0.0)), "Port"))
	var travel: float = p["travel"]
	# the carrier filling the port, its lugs at the front, and the charging
	# handle standing out of the side of it: all of it goes back together
	var st := MeshKit.begin()
	var zc: float = at.z + sz.x * 0.5 - travel * 0.5 - 0.004
	var ln: float = sz.x - 0.008
	MeshKit.box(st, Vector3(0.0030, sz.y * 0.74, ln), Vector3(at.x, at.y, at.z))
	for i in 3:
		MeshKit.box(st, Vector3(0.0042, sz.y * 0.80, 0.004), Vector3(at.x, at.y, at.z - ln * 0.5 + 0.006 + float(i) * 0.010))
	MeshKit.box(st, Vector3(0.026, 0.010, 0.012), Vector3(at.x + 0.013, at.y, zc - 0.02))
	MeshKit.box(st, Vector3(0.010, 0.020, 0.016), Vector3(at.x + 0.028, at.y, zc - 0.02))
	var bn := Node3D.new()
	bn.name = "Bolt"
	bn.set_meta("travel", travel)
	bn.set_meta("handle", Vector3(at.x + 0.028, at.y, zc - 0.02))
	bn.add_child(MeshKit.mi(MeshKit.finish(st, k.mats["bolt"]), "M"))
	root.add_child(bn)

## A self-loader's ejection port on the right of its receiver, dark, and the
## bolt in it, which runs back and forward with every round (`Pilot`).
static func _port_and_bolt(root: Node3D, g: Dictionary, k: Kit) -> void:
	if PORTS.has(String(g["id"])):
		_big_port(root, PORTS[String(g["id"])], k)
		return
	if g.get("hand", false) or Firearm.is_shotgun(g) or g.has("launcher") or g.get("flame", false) \
			or String(g.get("cycle", "")) in ["bolt", "pump"] or String(g["id"]) == "minigun":
		return
	var rn := root.get_node_or_null("Receiver") as MeshInstance3D
	if rn == null:
		rn = root.get_node_or_null("Metal") as MeshInstance3D
	if rn == null or rn.mesh == null:
		return
	var xr: float = clampf(rn.mesh.get_aabb().end.x, 0.008, 0.026)
	var at := Vector3(xr, 0.010, -0.035)
	var pst := MeshKit.begin()
	MeshKit.box(pst, Vector3(0.0012, 0.013, 0.048), at + Vector3(0.0006, 0, 0))
	var port := MeshKit.mi(MeshKit.finish(pst, MeshKit.mat(Color(0.02, 0.02, 0.02), 0.9, 0.0)), "Port")
	port.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(port)
	var bst := MeshKit.begin()
	MeshKit.box(bst, Vector3(0.0012, 0.009, 0.034), at + Vector3(0.0012, 0, 0.004))
	# the bolt face's lugs, catching the light
	MeshKit.box(bst, Vector3(0.0015, 0.004, 0.004), at + Vector3(0.0014, 0.0, -0.014))
	var bn := Node3D.new()
	bn.name = "Bolt"
	var bm := MeshKit.mi(MeshKit.finish(bst, k.mats["bolt"]), "M")
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bn.add_child(bm)
	root.add_child(bn)

## The kit of the gun being built, for the helpers that draw a moving part
## into a tool of its own (`trigger_guard`, `HandgunModel`).
static var cur: Kit = null

## A cartridge of `id`'s calibre, along z with the bullet forward (-z), its
## base at z 0: the case, and the bullet standing out of its mouth. One for
## each calibre, kept.
static var _rounds_cache := {}
static func cartridge(id: String) -> ArrayMesh:
	var c: Dictionary = Firearm.CAL.get(id, Firearm.CAL["carbine"])
	var key: String = String(c["name"])
	if _rounds_cache.has(key):
		return _rounds_cache[key]
	var d: float = c["d"]
	var bl: float = c["len"]
	var hand: bool = Firearm.short_case(id)
	var case_l: float = bl * (1.15 if hand else 1.9)
	var cr: float = d * 0.62
	var st := MeshKit.begin()
	# the case: the rim, the body, a rifle's shoulder and neck
	MeshKit.cone(st, cr * 1.04, cr * 1.04, 0.0, -0.0012, Vector3.ZERO, 10)
	MeshKit.cone(st, cr * 0.86, cr * 0.86, -0.0012, -0.0024, Vector3.ZERO, 10)
	if hand:
		MeshKit.cone(st, cr, cr * 0.97, -0.0024, -case_l, Vector3.ZERO, 10)
	else:
		MeshKit.cone(st, cr, cr * 0.95, -0.0024, -case_l * 0.80, Vector3.ZERO, 10)
		MeshKit.cone(st, cr * 0.95, d * 0.55, -case_l * 0.80, -case_l * 0.88, Vector3.ZERO, 10)
		MeshKit.cone(st, d * 0.55, d * 0.55, -case_l * 0.88, -case_l, Vector3.ZERO, 10)
	var m: ArrayMesh = MeshKit.finish(st, _brass(Color(c["col"])))
	# the bullet: its shank, then the ogive to the point (a round nose on a
	# hand gun's)
	var bt := MeshKit.begin()
	var out: float = bl * (0.55 if hand else 0.70)
	MeshKit.cone(bt, d * 0.5, d * 0.5, -case_l, -case_l - out * 0.35, Vector3.ZERO, 10)
	MeshKit.cone(bt, d * 0.5, d * (0.32 if hand else 0.22), -case_l - out * 0.35, -case_l - out * 0.80, Vector3.ZERO, 10)
	MeshKit.cone(bt, d * (0.32 if hand else 0.22), d * (0.12 if hand else 0.03), -case_l - out * 0.80, -case_l - out,
		Vector3.ZERO, 10)
	# and the primer in the middle of its base, of the same copper
	MeshKit.cone(bt, d * 0.27, d * 0.27, 0.0002, -0.001, Vector3.ZERO, 10)
	bt.commit(m)
	m.surface_set_material(m.get_surface_count() - 1, _brass(Color(0.70, 0.40, 0.24)))
	_rounds_cache[key] = m
	return m

## The same case fired: its mouth open and black inside, its primer struck.
static var _spent := {}
static func spent_brass(id: String) -> ArrayMesh:
	var c: Dictionary = Firearm.CAL.get(id, Firearm.CAL["carbine"])
	var key: String = String(c["name"])
	if _spent.has(key):
		return _spent[key]
	var d: float = c["d"]
	var cr: float = d * 0.62
	var case_l: float = float(c["len"]) * (1.15 if Firearm.short_case(id) else 1.9)
	var st := MeshKit.begin()
	MeshKit.cone(st, cr * 1.04, cr * 1.04, 0.0, -0.0012, Vector3.ZERO, 10)
	MeshKit.cone(st, cr * 0.86, cr * 0.86, -0.0012, -0.0024, Vector3.ZERO, 10)
	MeshKit.cone(st, cr, cr * 0.97, -0.0024, -case_l, Vector3.ZERO, 10, false)
	var m: ArrayMesh = MeshKit.finish(st, _brass(Color(c["col"]).darkened(0.12)))
	var black := MeshKit.begin()
	MeshKit.cone_in(black, cr * 0.9, cr * 0.9, -0.003, -case_l, Vector3.ZERO, 10)
	MeshKit.cone(black, cr * 0.9, cr * 0.9, -0.002, -0.003, Vector3.ZERO, 10)
	MeshKit.cone(black, d * 0.27, d * 0.27, 0.0002, -0.001, Vector3.ZERO, 10)
	black.commit(m)
	m.surface_set_material(m.get_surface_count() - 1, MeshKit.shared(Color(0.05, 0.045, 0.04), 0.9, 0.1))
	_spent[key] = m
	return m

static var _brass_mats := {}
static func _brass(col: Color) -> StandardMaterial3D:
	if not _brass_mats.has(col):
		_brass_mats[col] = MeshKit.mat(col, 0.32, 0.85)
	return _brass_mats[col]

## A 12 gauge shell, base at z 0 and the crimp forward (-z): the brass head
## with its rim, and the hull in `col` (`Firearm.SHELL_COLS`), the crimp's
## star darker in its end. One for each colour, kept.
const SHELL_LEN := 0.070
const SHELL_R := 0.0102
static var _shells := {}
static func shotshell(col: Color) -> ArrayMesh:
	if _shells.has(col):
		return _shells[col]
	var st := MeshKit.begin()
	MeshKit.cone(st, SHELL_R * 1.08, SHELL_R * 1.08, 0.0, -0.0015, Vector3.ZERO, 12)
	MeshKit.cone(st, SHELL_R * 1.01, SHELL_R * 1.01, -0.0015, -0.016, Vector3.ZERO, 12)
	var m: ArrayMesh = MeshKit.finish(st, _brass(Color(0.80, 0.62, 0.30)))
	var ht := MeshKit.begin()
	MeshKit.cone(ht, SHELL_R, SHELL_R, -0.016, -SHELL_LEN + 0.004, Vector3.ZERO, 12)
	MeshKit.cone(ht, SHELL_R, SHELL_R * 0.55, -SHELL_LEN + 0.004, -SHELL_LEN, Vector3.ZERO, 12)
	ht.commit(m)
	var hm := MeshKit.mat(col, 0.55, 0.0)
	m.surface_set_material(m.get_surface_count() - 1, hm)
	_shells[col] = m
	return m

## How long a cartridge of `id` is, base to point.
static func cartridge_len(id: String) -> float:
	return cartridge(id).get_aabb().size.z

## The rounds in a magazine `mag` (its mesh `mm`): stacked from the feed lips
## down, two columns side by side (one in a single-stack hand gun's), as many
## drawn as are left in it (`Pilot.in_rounds` sets how many). The top one sits
## at the lips; the rest go down inside it.
const ROUNDS_SHOWN := 10
## Rifles whose magazine is a `box_mag`.
const BOXED := ["sniper", "fifty", "dmr", "scar", "vector"]
## Down the stack from one round to the next in one of those, in bullet
## diameters: two columns, each case lying in between the two beside it.
const BOX_STEP := 1.08
static func _rounds_in(mag: Node3D, mm: MeshInstance3D, g: Dictionary) -> void:
	var id := String(g["id"])
	if id == "aa20" and not g.get("drum", false):
		_shells_in(mag, g)
		return
	if not Firearm.CAL.has(id) or Firearm.shell_gun(g) or g.has("launcher") or g.get("belt", false) \
			or id in ["minigun", "lmg", "revolver", "m60", "bow"]:
		return
	var hand: bool = g.get("hand", false)
	var cm: ArrayMesh = cartridge(id)
	var d: float = float(Firearm.CAL[id]["d"])
	var clen: float = cm.get_aabb().size.z
	var single: bool = id in ["m1911", "makarov"]
	var n: int = mini(int(g.get("mag", ROUNDS_SHOWN)), ROUNDS_SHOWN)
	if id in BOXED:
		# seen down the slot in its side: all of them, as far as it is deep
		n = mini(int(g.get("mag", ROUNDS_SHOWN)),
			maxi(int((mm.mesh.get_aabb().size.y - 0.012) / (d * BOX_STEP)), 1))
	var mmesh := MultiMesh.new()
	mmesh.transform_format = MultiMesh.TRANSFORM_3D
	mmesh.mesh = cm
	mmesh.instance_count = n
	var top: Vector3
	var down: Vector3
	if hand:
		# up the grip's rake to the top of the magazine, under the slide
		var hold: Vector2 = HandgunModel._hold()
		var ax: Vector2 = HandgunModel.AXIS
		var t0: Vector2 = hold - ax * 0.030
		top = Vector3(0, t0.y, t0.x)
		down = Vector3(0, ax.y, ax.x)
	else:
		var bb: AABB = mm.mesh.get_aabb()
		top = Vector3(0, bb.end.y - d * 0.45, bb.get_center().z)
		# straight down a straight box; the others lean
		down = Vector3.DOWN if id in BOXED else Vector3(0, -1, 0.12).normalized()
	var step: float = 0.98 if single else (BOX_STEP if id in BOXED else 0.86)
	for i in n:
		var x: float = 0.0 if single else (d * 0.42 * (1.0 if i % 2 == 0 else -1.0))
		var at: Vector3 = top + down * (float(i) * d * step) + Vector3(x, 0, 0)
		# base to the back, bullet forward, the middle of it under the lips
		mmesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + Vector3(0, 0, clen * 0.5
			+ (d * 0.8 if hand else 0.0))))
	mmesh.visible_instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.name = "Rounds"
	mi.multimesh = mmesh
	# how they come up as the top one is taken (`Pilot._feed_rounds`): one
	# place along, the two rows changing sides; and whether what is drawn
	# stands for the whole magazine or only the top of it
	mi.set_meta("step", down * d * step)
	mi.set_meta("rows", not single)
	mi.set_meta("whole", id in BOXED)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mag.add_child(mi)

## The AA-20's box: its shells one above another, lying fore and aft in it,
## the top one at the lips, seen through the window in its side.
const AA_MAG_Z := -0.076
static func _shells_in(mag: Node3D, g: Dictionary) -> void:
	var n: int = int(g.get("mag", 8))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shotshell(Firearm.shell_col(g))
	mm.instance_count = n
	for i in n:
		var y: float = -0.040 - float(i) * (SHELL_R * 2.0 + 0.0006)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, y, AA_MAG_Z + SHELL_LEN * 0.5)))
	mm.visible_instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.name = "Rounds"
	mi.multimesh = mm
	mi.set_meta("step", Vector3(0, -(SHELL_R * 2.0 + 0.0006), 0))
	mi.set_meta("whole", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mag.add_child(mi)

## The side view of a weapon, for an icon: every part's outline in (z, y),
## built once for each and kept. Uses the table's own sight, not anybody's
## fitting of it.
static func silhouette(id: String) -> Array:
	if _sil_cache.has(id):
		return _sil_cache[id]
	_rec_on = true
	_rec = []
	var g: Dictionary = Firearm.spec(id)
	if Firearm.index_of(id) == 0 and id != "carbine":
		_rec_on = false
		return []
	build(g, false)
	_rec_on = false
	var out: Array = _rec
	_rec = []
	_sil_cache[id] = out
	return out

## The underside of whatever is round the bore at `z` along weapon `id`:
## the lowest point of the parts there that reach up to the barrel's line, so
## a bipod folded under it or a magazine does not count. NAN if nothing is.
static func fore_bottom(id: String, z: float) -> float:
	var low := INF
	for poly in silhouette(id):
		var pts: PackedVector2Array = poly
		var z0 := INF
		var z1 := -INF
		var top := -INF
		for q in pts:
			z0 = minf(z0, q.x)
			z1 = maxf(z1, q.x)
			top = maxf(top, q.y)
		if z < z0 + 0.004 or z > z1 - 0.004 or top < -0.008:
			continue
		# the outline's lowest point across this station
		var under := INF
		for i in pts.size():
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			if (a.x - z) * (b.x - z) <= 0.0 and absf(b.x - a.x) > 1e-6:
				under = minf(under, lerpf(a.y, b.y, (z - a.x) / (b.x - a.x)))
			elif absf(a.x - z) < 1e-6:
				under = minf(under, a.y)
		if under < INF and under < 0.0:
			low = minf(low, under)
	return NAN if low == INF else low
