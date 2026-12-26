class_name TowerCrane
extends SteelFrame
## The tower crane of a building site: a mast to climb, a jib to walk out along over the
## rooftops, and all of it real steelwork (`SteelFrame`): four legs and their lacing, a jib
## of three chords hung from the tower head, nine tonnes of concrete at the back of it.
##
## It was two solid bars with a lattice painted on, and came down cut into straight lengths
## where it stood; and nothing that fell on it did it any harm. A rocket cuts what it hits
## now and the rest carries on, for as long as there is enough of it. Both legs of one side
## gone, it folds there and goes over. The jib cut through, the end of it hangs. A tower come
## down on it goes through it.
##
## As it is built, `x` is out along the jib from the middle of the mast, `y` up, and `z` to
## the side the ladder is on.

## How high the deck of the jib is, and how far that goes, and behind.
const H := 30.0
const JIB := 40.0
const BACK := 12.0
## The mast: how many bays of it there are, and how high each is.
const LEVELS := 12
const STEP := 29.0 / LEVELS
## The jib: the same.
const BAYS := 20
const BAY := (JIB + BACK) / BAYS
## The chords are under the deck by this, and the third of them by that much more.
const UNDER := 0.08
const DEEP := 0.9
## What a man climbs, and walks on, is a box: half the mast's across, and the jib's.
const MAST := 1.1
const DECK := 0.75
## The ladder stands off the mast's box by this (`TownSet._ladder`, `Pilot.RUNG`).
const RAIL := 0.10
## A bay of the mast that has gone further than this stands no more, and nobody climbs it;
## and a bay of the jib than that, and nobody walks there.
const STOOD := 0.45
const WALKED := 0.5
## The jib as boxes: this many bays to each.
const A_BOX := 2

## The sorts of bar (`Steelwork.put_together`).
enum { LEG, LACE, CHORD, JIB_LACE, BACK_LACE, FAST, FAST_LACE, HEAD, TIE, CABLE, SPINE }
const YELLOW := Color(0.86, 0.66, 0.10)
const ROPE := Color(0.16, 0.16, 0.17)
const GALVANISED := Color(0.62, 0.63, 0.66)

var town: TownSet = null
var along := Vector3.RIGHT
## Its mast in the field, and its jib, box by box: -1 for what of that has gone.
var mast := -1
var jib := PackedInt32Array()
var _up := LEVELS
## How it goes up: [its foot, out from the mast, the mast, its top], as `TownSet.ladders`
## has it.
var ladder: Array = []

## One standing at `o`, its jib out along `way`.
static func put_up(ts: TownSet, o: Vector3, way: Vector3) -> TowerCrane:
	var c := TowerCrane.new()
	c.name = "Crane"
	c.town = ts
	c.along = way
	ts.add_child(c)
	c.global_position = o
	c._build(o)
	return c

## Is there room for one at `o` with its jib out along `way`: nothing standing in that as high
## as it is, nor in what is behind the mast?
static func fits(o: Vector3, way: Vector3) -> bool:
	var side: Vector3 = way.cross(Vector3.UP)
	for z: float in [-1.6, 0.0, 1.6]:
		for y: float in [H - 1.2, H + 1.0]:
			var p: Vector3 = o + side * z + Vector3(0, y, 0)
			if Obstacles.segment(p - way * (BACK + 1.0), p + way * (JIB + 1.0)) < 1.0:
				return false
	return true

func _own_boxes() -> PackedInt32Array:
	var out := _lies.duplicate()
	if mast >= 0:
		out.append(mast)
	for id in jib:
		if id >= 0:
			out.append(id)
	return out

## What `TownSet.crane` is to know of it.
func boxes() -> Array:
	var out: Array = [mast]
	for id in jib:
		out.append(id)
	return out

# ------------------------------------------------------------------ built
var _at := PackedVector3Array()
var _kg := PackedFloat32Array()
var _bars := PackedInt32Array()

func _joint(x: float, y: float, z: float, kg: float) -> int:
	_at.append(Vector3(x, y, z))
	_kg.append(kg)
	return _at.size() - 1

func _bar(a: int, b: int, sort: int) -> void:
	_bars.append_array(PackedInt32Array([a, b, sort]))

## Steel across it in square metres, newtons to draw it out and to buckle it, how thick it
## is, whether it is a rope, and whether it is too thin to be seen from far off.
static func _sorts() -> PackedFloat32Array:
	var all_of: Array = [
		[0.006, 1.7e6, 1.1e6, 0.18, 0, 0, YELLOW],
		[0.0009, 3.2e5, 9.0e4, 0.08, 0, 1, YELLOW],
		[0.003, 9.0e5, 5.0e5, 0.14, 0, 0, YELLOW],
		[0.0009, 2.6e5, 1.2e5, 0.07, 0, 1, YELLOW],
		[0.0009, 6.0e5, 3.2e5, 0.09, 0, 1, YELLOW],
		[0.003, 5.0e5, 3.0e5, 0.12, 0, 0, YELLOW],
		[0.0009, 5.0e5, 3.0e5, 0.12, 0, 0, YELLOW],
		[0.006, 1.5e6, 9.0e5, 0.16, 0, 0, YELLOW],
		[0.0004, 9.0e5, 1.0, 0.06, 1, 0, ROPE],
		[0.0004, 3.0e5, 1.0, 0.04, 1, 0, ROPE],
		[0.001, 1.7e6, 4.0e5, 0.0, 0, 0, YELLOW]]
	var out := PackedFloat32Array()
	for s: Array in all_of:
		var c: Color = (s[6] as Color).srgb_to_linear()
		out.append_array(PackedFloat32Array([s[0], s[1], s[2], s[3], s[4], s[5], c.r, c.g, c.b]))
	return out

func _build(o: Vector3) -> void:
	var side: Vector3 = along.cross(Vector3.UP)
	var bays: Array[PackedInt32Array] = []
	# the mast: four legs, laced across each side, and across the middle at each level
	var lev: Array[PackedInt32Array] = []
	for k in LEVELS + 1:
		var kg: float = 0.0 if k == 0 else 190.0
		var y: float = float(k) * STEP
		lev.append(PackedInt32Array([_joint(-1, y, -1, kg), _joint(1, y, -1, kg), _joint(1, y, 1, kg), _joint(-1, y, 1, kg)]))
	for k in LEVELS + 1:
		var q: PackedInt32Array = lev[k]
		if k > 0:
			for i in 4:
				_bar(q[i], q[(i + 1) % 4], LACE)
			_bar(q[0], q[2], LACE)
		if k == LEVELS:
			break
		var u: PackedInt32Array = lev[k + 1]
		for i in 4:
			_bar(q[i], u[i], LEG)
			if (k + i) % 2 == 0:
				_bar(q[i], u[(i + 1) % 4], LACE)
			else:
				_bar(q[(i + 1) % 4], u[i], LACE)
		bays.append(q + u)
	# (a leg is one length of steel and no string of them hinged at every level: something
	# goes on through each two bays of it. Without that one rocket, which takes the lacing off
	# two of them, was the end of it)
	for k in LEVELS - 1:
		for i in 4:
			_bar(lev[k][i], lev[k + 2][i], SPINE)
	# the jib and what is behind the mast: two chords under the deck and one below them
	var bay_at: Array[PackedInt32Array] = []
	for k in BAYS + 1:
		var x: float = -BACK + float(k) * BAY
		# the concrete at the back hangs from two of these
		var kg: float = 60.0 + (1500.0 if absf(x + 11.0) < BAY * 0.5 or absf(x + 9.0) < BAY * 0.5 else 0.0)
		bay_at.append(PackedInt32Array([_joint(x, H - UNDER, -0.72, kg), _joint(x, H - UNDER, 0.72, kg),
			_joint(x, H - DEEP, 0.0, kg)]))
	for k in BAYS + 1:
		var a: PackedInt32Array = bay_at[k]
		var lace: int = JIB_LACE if -BACK + float(k) * BAY > 0.5 else BACK_LACE
		_bar(a[0], a[1], lace)
		_bar(a[0], a[2], lace)
		_bar(a[1], a[2], lace)
		if k == BAYS:
			break
		var b: PackedInt32Array = bay_at[k + 1]
		for i in 3:
			_bar(a[i], b[i], CHORD)
		if k % 2 == 0:
			_bar(a[0], b[2], lace)
			_bar(a[1], b[2], lace)
			_bar(a[0], b[1], lace)
		else:
			_bar(a[2], b[0], lace)
			_bar(a[2], b[1], lace)
			_bar(a[1], b[0], lace)
		bays.append(a + b)
	# made fast to the top of the mast, either side of it
	var mid: int = _nearest(0.0)
	for k in [mid - 1, mid, mid + 1]:
		for a in bay_at[k]:
			for b in lev[LEVELS]:
				var d: float = _at[a].distance_to(_at[b])
				if d < 3.2:
					_bar(a, b, FAST if d < 1.7 else FAST_LACE)
	# the tower head, and the ties the jib hangs by
	var head: int = _joint(0, H + 6.0, 0, 400.0)
	for k in [mid - 1, mid + 1]:
		for i in 2:
			_bar(head, bay_at[k][i], HEAD)
	for x: float in [14.0, 29.0, -10.4]:
		for i in 2:
			_bar(head, bay_at[_nearest(x)][i], TIE)
	# the hook, fourteen metres of cable down
	var out_at: int = _nearest(24.0)
	var hook: int = _joint(_at[bay_at[out_at][2]].x, H - 15.0, 0, 350.0)
	_bar(bay_at[out_at][2], hook, CABLE)

	var stem := PackedInt32Array()
	for q in lev:
		stem.append_array(q)
	var way := Basis(along, Vector3.UP, side)
	var there := PackedVector3Array()
	for p in _at:
		there.append(o + way * p)
	work.put_together(o, there, _kg, _bars, _sorts(), bays, stem, 1.15, 200)
	_bolt_on(way, o, lev, bay_at, out_at, hook)
	_draw_first()
	_foot()

	# In the field: the mast as the one box it always was, to climb, and the jib to walk on.
	mast = Obstacles.add_box(o, MAST, H, MAST)
	var is_x: bool = absf(along.x) > 0.5
	for j in range(0, BAYS, A_BOX):
		var x: float = -BACK + (float(j) + float(A_BOX) * 0.5) * BAY
		var half: float = float(A_BOX) * BAY * 0.5
		jib.append(Obstacles.add_box(o + along * x + Vector3(0, H - DEEP, 0), half if is_x else DECK, DEEP, DECK if is_x else half))
	work.but_for(_own_boxes())
	var foot: Vector3 = o + side * MAST
	foot.y = o.y
	ladder = [foot, side, mast, o.y + H]
	_at.clear()
	_kg.clear()
	_bars.clear()

func _nearest(x: float) -> int:
	return clampi(roundi((x + BACK) / BAY), 0, BAYS)

## The concrete it stands on. It stays.
func _foot() -> void:
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(5.0, 0.5 + TownSet.DEEP, 5.0), Vector3(0, 0.25 - TownSet.DEEP * 0.5, 0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			MeshKit.box(st, Vector3(0.5, 0.14, 0.5), Vector3(sx, 0.55, sz))
	add_child(MeshKit.mi(MeshKit.finish(st, PropSkin.mat(PropSkin.CONCRETE, Color(0.58, 0.58, 0.56), 0.95)), "Foot"))

## Everything on it that is not a bar, each with the three joints it goes with.
func _bolt_on(way: Basis, o: Vector3, lev: Array[PackedInt32Array], bay_at: Array[PackedInt32Array], out_at: int, hook: int) -> void:
	var on := PackedInt32Array()
	var at := PackedVector3Array()
	var hues := PackedColorArray()
	var fine := PackedByteArray()
	var put := func(j: PackedInt32Array, mid: Vector3, size: Vector3, hue: Color, thin: bool) -> void:
		on.append_array(j)
		at.append(o + way * mid)
		at.append(size)
		hues.append(hue.srgb_to_linear())
		fine.append(1 if thin else 0)
	# the deck of the jib, and a rail along either side of it, so that it reads as somewhere
	# to walk
	for k in BAYS:
		var a: PackedInt32Array = bay_at[k]
		var b: PackedInt32Array = bay_at[k + 1]
		var x: float = -BACK + (float(k) + 0.5) * BAY
		put.call(PackedInt32Array([a[0], b[0], a[1]]), Vector3(x, H - 0.02, 0), Vector3(BAY - 0.03, 0.04, 1.42), Color(0.27, 0.28, 0.30), false)
		for i in 2:
			var z: float = -0.72 if i == 0 else 0.72
			var j := PackedInt32Array([a[i], b[i], a[2]])
			for y: float in [0.55, 1.05]:
				put.call(j, Vector3(x, H + y, z), Vector3(BAY + 0.02, 0.045, 0.045), YELLOW, true)
			put.call(j, Vector3(x - BAY * 0.5, H + 0.52, z), Vector3(0.05, 1.06, 0.05), YELLOW, true)
			if k == BAYS - 1:
				put.call(j, Vector3(x + BAY * 0.5, H + 0.52, z), Vector3(0.05, 1.06, 0.05), YELLOW, true)
	# what the jib turns on, and the cab hung beside it, on the other side from the ladder
	var top: PackedInt32Array = lev[LEVELS]
	var low: PackedInt32Array = lev[LEVELS - 1]
	var hung := PackedInt32Array([top[0], top[1], low[0]])
	put.call(hung, Vector3(0, 28.95, 0), Vector3(2.35, 0.34, 2.35), Color(0.30, 0.31, 0.33), false)
	put.call(hung, Vector3(0.5, 27.05, -2.0), Vector3(1.9, 0.12, 1.8), Color(0.30, 0.31, 0.33), false)
	put.call(hung, Vector3(0.5, 28.05, -2.1), Vector3(1.7, 1.9, 1.5), Color(0.88, 0.88, 0.85), false)
	put.call(hung, Vector3(1.36, 28.2, -2.1), Vector3(0.03, 1.35, 1.3), Color(0.05, 0.08, 0.10), false)
	for z: float in [-2.86, -1.34]:
		put.call(hung, Vector3(0.72, 28.3, z), Vector3(1.05, 1.0, 0.03), Color(0.05, 0.08, 0.10), false)
	# the weights
	for x: float in [-11.4, -10.4, -9.4]:
		var k: int = clampi(floori((x + BACK) / BAY), 0, BAYS - 1)
		put.call(PackedInt32Array([bay_at[k][0], bay_at[k + 1][0], bay_at[k][1]]), Vector3(x, H - 1.75, 0), Vector3(0.86, 2.4, 1.36), Color(0.58, 0.58, 0.56), false)
	# the trolley, and the hook on the end of its cable
	var t: PackedInt32Array = bay_at[out_at]
	put.call(PackedInt32Array([t[2], bay_at[out_at + 1][2], t[0]]), _at[t[2]] + Vector3(0, -0.16, 0), Vector3(1.0, 0.24, 1.0), ROPE, false)
	var hk := PackedInt32Array([hook, t[2], t[0]])
	put.call(hk, _at[hook], Vector3(0.45, 0.7, 0.45), YELLOW, false)
	put.call(hk, _at[hook] + Vector3(0, -0.55, 0), Vector3(0.12, 0.45, 0.22), ROPE, true)
	# The ladder up the mast. The rungs are where his hands and feet will be: at even heights
	# of the world, not of the crane (`Pilot`).
	var first: float = snappedf(o.y, Pilot.RUNG) - o.y + Pilot.RUNG
	for k in LEVELS:
		var j := PackedInt32Array([lev[k][3], lev[k][2], lev[k + 1][3]])
		var lo: float = float(k) * STEP
		var hi: float = lo + STEP if k < LEVELS - 1 else H + 0.9
		for x: float in [-0.24, 0.24]:
			put.call(j, Vector3(x, (lo + hi) * 0.5, MAST + RAIL), Vector3(0.05, hi - lo, 0.05), GALVANISED, true)
		while first < minf(hi, H + 0.4):
			put.call(j, Vector3(0, first, MAST + RAIL), Vector3(0.48, 0.035, 0.035), GALVANISED, true)
			first += Pilot.RUNG
	work.fit(way, on, at, hues, fine)

# -------------------------------------------------------------------- goes
## A crater has been dug at `at`, `r` across the bowl: if its foot stood in that, it goes in.
func undermined(at: Vector3, r: float) -> void:
	var o: Vector3 = global_position
	var off := Vector3(at.x - o.x, 0.0, at.z - o.z)
	if off.length() > Craters.takes(r) + 2.0:
		if fallen and off.length() < reach + r:
			disturbed()
		return
	work.let_go(o.y + 1.0, 400.0)
	work.shove(o.y, o.y + H, (off.normalized() if off.length() > 0.5 else along) * 2.5)
	_set_going(Effects.credit)

## Run into by a tank: thirty tonnes at a run goes through the legs of it, all four, and what
## was on them comes down behind it.
func _run_into(id: int, vel: Vector3, who: Node) -> bool:
	if id != mast or mast < 0:
		return false
	DamageSync.push(["k", town.key(), vel])
	_cut_off(vel, who)
	return true

## Another player's, on his machine.
static func rammed_remote(set_key: String, vel: Vector3) -> void:
	for f in all:
		var c := f as TowerCrane
		if c != null and is_instance_valid(c) and is_instance_valid(c.town) and c.town.key() == set_key:
			c._cut_off(vel, null)

func _cut_off(vel: Vector3, who: Node) -> void:
	var o: Vector3 = global_position
	var way := Vector3(vel.x, 0.0, vel.z).normalized()
	# (out of its way at once, or it is run into again every tick)
	Obstacles.remove(mast)
	mast = -1
	_up = 0
	town.scarred = true
	work.burst(o + Vector3(0, 1.1, 0), 2.6, 2.5, 0.0)
	work.shove(o.y + 1.5, o.y + H, way * 2.0)
	_set_going(who)

## Something that leaves nothing standing: it goes over away from that, the nearer the faster.
func flattened(at: Vector3, r: float) -> void:
	var o: Vector3 = global_position
	var off := Vector3(o.x - at.x, 0.0, o.z - at.z)
	if off.length() > r + 4.0:
		hit(at, r)
		return
	work.let_go(o.y + 1.0, 400.0)
	work.shove(o.y, o.y + H, (off.normalized() if off.length() > 0.5 else along) * lerpf(24.0, 9.0, clampf(off.length() / maxf(r, 1.0), 0.0, 1.0)))
	_set_going(Effects.credit)

func _moved(far_gone: PackedFloat32Array) -> void:
	var o: Vector3 = global_position
	var up := 0
	while up < _up and far_gone[up] < STOOD:
		up += 1
	if up < _up:
		_up = up
		town.scarred = true
		_groan(o + Vector3(0, float(up) * STEP, 0))
		if up < 2:
			Obstacles.remove(mast)
			mast = -1
		else:
			Obstacles.reshape(mast, o, MAST, float(up) * STEP, MAST)
			ladder[3] = o.y + float(up) * STEP
	for j in jib.size():
		if jib[j] < 0:
			continue
		var most := 0.0
		for k in A_BOX:
			most = maxf(most, far_gone[LEVELS + j * A_BOX + k])
		if most > WALKED:
			town.scarred = true
			Obstacles.remove(jib[j])
			jib[j] = -1
			_groan(o + along * (-BACK + (float(j) + 0.5) * BAY * A_BOX) + Vector3(0, H, 0))
	# down, as far as the town is concerned, once its head is no longer over its foot
	if not town.crane.is_empty() and far_gone[LEVELS - 1] > 3.0:
		town.crane = {}
