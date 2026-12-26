class_name LaunchBase
extends RefCounted
## What the launch base (`Wayside.base`) is made of: its streets and aprons, its
## buildings, its fence, and the big things that are seen from the air -- the
## pads and the tower, the building the rockets are put together in, the
## propellant farm, the masts and the dishes.
##
## All of it laid out in the base's own frame: x away from the field, its gate
## at -340 and its pads at the far side of it, z across. `Wayside.base_at` says
## where that is on the chart. What is here belongs to the country and is up
## from the start (`build`); what is small enough to be walked round -- the
## barrier at the gate, lorries, crates, drums -- is stood up when somebody
## comes near, as a town's is (`WaySet`).

## Where a rocket stands, on its table, and where the starship does.
const ROCKET := Vector2(190.0, -150.0)
const SHIP := Vector2(170.0, 150.0)
const TABLE := 3.0
## From the rocket to its tower, and how high the tower's arms are.
const TOWER := 22.0
const ARMS := [28.0, 58.0, 82.0, 96.0]
## Half the gap in the fence at the gate.
const GATE := 8.5

## Streets: from, to, half their width.
const STREETS := [
	[-340.0, 0.0, 180.0, 0.0, 5.0],
	[-210.0, -274.0, -210.0, 274.0, 4.0],
	[-110.0, -274.0, -110.0, 274.0, 4.0],
	[14.0, -274.0, 14.0, 0.0, 4.0],
	[180.0, -87.0, 180.0, 77.0, 5.0],
]
## The track the guard drives round, inside the wire.
const TRACK := [Vector2(324, 191), Vector2(241, 274), Vector2(-241, 274), Vector2(-324, 191),
	Vector2(-324, -191), Vector2(-241, -274), Vector2(241, -274), Vector2(324, -191)]
const TRACK_HALF := 3.0
## Hardstandings: corner to corner.
const YARDS := [
	[55.0, 75.0, 285.0, 225.0],          # the starship's
	[125.0, -215.0, 255.0, -85.0],       # the rocket's
	[-17.0, -92.0, 44.0, -28.0],         # before the assembly building
	[31.0, 88.0, 56.0, 212.0],           # and before the hangars
	[26.0, -256.0, 112.0, -168.0],       # the propellant farm
	[-292.0, -132.0, -220.0, -72.0],     # the car park, and the way into it
	[-221.0, -106.0, -213.0, -98.0],
	[-292.0, 150.0, -213.0, 216.0],      # the motor pool
	[-84.0, 214.0, -56.0, 242.0],        # somewhere for a helicopter
	[-107.0, 223.5, -83.0, 232.5],
]
## The way a rocket is brought out to its pad.
const CRAWLWAY := [Vector2(40.0, -64.0), Vector2(136.0, -140.0), 9.0]
const HELIPAD := Vector2(-70.0, 228.0)

## Buildings, which are a town's (`Scenery._town_build`) and can be gone into:
## middle, wide, deep, high, and what their floors are used for (`Furnish`).
const BLOCKS := [
	[-160.0, -46.0, 44.0, 22.0, 10.0, "office"],     # launch control
	[-160.0, -92.0, 40.0, 16.0, 6.9, "office"],      # the laboratories
	[-160.0, -138.0, 36.0, 20.0, 6.9, "shop"],       # stores
	[-160.0, 44.0, 36.0, 16.0, 10.0, "office"],      # offices
	[-160.0, 88.0, 40.0, 13.0, 6.9, "home"],         # quarters
	[-160.0, 118.0, 40.0, 13.0, 6.9, "home"],
	[-160.0, 158.0, 30.0, 18.0, 6.6, "shop"],        # the canteen
	[-262.0, -36.0, 20.0, 13.0, 6.6, "office"],      # the guard's
	[-258.0, 52.0, 30.0, 20.0, 6.9, "office"],       # workshops
	[-258.0, 112.0, 30.0, 18.0, 6.9, "home"],        # the fire station
	[-66.0, -160.0, 24.0, 16.0, 6.9, "office"],      # the power house
	[-54.0, 62.0, 40.0, 24.0, 10.0, "office"],       # where what they carry is made ready
]

## What the building at `p` (in the base's frame) is used for.
static func use_at(p: Vector2) -> String:
	for b: Array in BLOCKS:
		if absf(p.x - float(b[0])) < float(b[2]) * 0.5 + 1.0 and absf(p.y - float(b[1])) < float(b[3]) * 0.5 + 1.0:
			return String(b[5])
	return "office"

## The nearest point of its streets to `p`: what a building there faces.
static func nearest_street(p: Vector2) -> Vector2:
	var best := p + Vector2(-1.0, 0.0)
	var bd := INF
	for s: Array in STREETS:
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, Vector2(s[0], s[1]), Vector2(s[2], s[3]))
		if q.distance_squared_to(p) < bd:
			bd = q.distance_squared_to(p)
			best = q
	return best

# ------------------------------------------------------------- on the ground
## Its streets, its hardstandings and the paint on them, each handed to `put`:
## from, to, half its width, what it is (`Wayside.paint`).
static func paint(put: Callable) -> void:
	const STREET := 4.0
	for s: Array in STREETS:
		put.call(Vector2(s[0], s[1]), Vector2(s[2], s[3]), float(s[4]), STREET)
	for i in TRACK.size():
		put.call(TRACK[i], TRACK[(i + 1) % TRACK.size()], TRACK_HALF, STREET)
	for y: Array in YARDS:
		var z: float = (float(y[1]) + float(y[3])) * 0.5
		put.call(Vector2(y[0], z), Vector2(y[2], z), (float(y[3]) - float(y[1])) * 0.5, Wayside.YARD)
	put.call(CRAWLWAY[0], CRAWLWAY[1], float(CRAWLWAY[2]), Wayside.YARD)
	# round both pads, and the middle of the starship's
	_frame(put, SHIP, Vector2(108.0, 68.0), 0.35)
	_frame(put, ROCKET, Vector2(58.0, 58.0), 0.35)
	_frame(put, SHIP, Vector2(46.0, 26.0), 0.22)
	for e: float in [-1.0, 1.0]:
		put.call(SHIP + Vector2(e * 62.0, 0.0), SHIP + Vector2(e * 100.0, 0.0), 0.3, Wayside.MARK)
		put.call(SHIP + Vector2(0.0, e * 34.0), SHIP + Vector2(0.0, e * 60.0), 0.3, Wayside.MARK)
		# the edges of the crawler's way
		var along: Vector2 = ((CRAWLWAY[1] as Vector2) - (CRAWLWAY[0] as Vector2)).normalized()
		var off: Vector2 = Vector2(-along.y, along.x) * e * 7.6
		put.call((CRAWLWAY[0] as Vector2) + off + along * 6.0, (CRAWLWAY[1] as Vector2) + off - along * 4.0, 0.15, Wayside.MARK)
		# and an H to come down on
		put.call(HELIPAD + Vector2(e * 3.2, -5.0), HELIPAD + Vector2(e * 3.2, 5.0), 0.45, Wayside.MARK)
	put.call(HELIPAD + Vector2(-3.2, 0.0), HELIPAD + Vector2(3.2, 0.0), 0.45, Wayside.MARK)
	_frame(put, HELIPAD, Vector2(11.5, 11.5), 0.2)
	# places to park: cars in four rows, lorries in one
	for z: float in [-128.8, -107.4, -101.8, -76.2]:
		for i in 23:
			put.call(Vector2(-289.0 + 3.0 * float(i), z - 2.5), Vector2(-289.0 + 3.0 * float(i), z + 2.5), Wayside.LINE, Wayside.MARK)
	for i in 13:
		put.call(Vector2(-290.0 + 6.0 * float(i), 152.0), Vector2(-290.0 + 6.0 * float(i), 170.0), Wayside.LINE, Wayside.MARK)
	# stop, at the gate, both ways
	put.call(Vector2(-334.0, 0.6), Vector2(-334.0, 4.7), 0.25, Wayside.MARK)
	put.call(Vector2(-322.0, -4.7), Vector2(-322.0, -0.6), 0.25, Wayside.MARK)

static func _frame(put: Callable, c: Vector2, half: Vector2, w: float) -> void:
	for e: float in [-1.0, 1.0]:
		put.call(c + Vector2(-half.x, e * half.y), c + Vector2(half.x, e * half.y), w, Wayside.MARK)
		put.call(c + Vector2(e * half.x, -half.y), c + Vector2(e * half.x, half.y), w, Wayside.MARK)

## The straights its fence runs in, on the chart, with a gap at the gate.
static func fence(w: Wayside) -> Array:
	var out: Array = []
	if w.base.is_empty():
		return out
	var f: Vector2 = Wayside.FENCE
	var c: float = Wayside.FENCE_CUT
	var pts := [Vector2(-f.x, GATE), Vector2(-f.x, f.y - c), Vector2(c - f.x, f.y), Vector2(f.x - c, f.y),
		Vector2(f.x, f.y - c), Vector2(f.x, c - f.y), Vector2(f.x - c, -f.y), Vector2(c - f.x, -f.y),
		Vector2(-f.x, c - f.y), Vector2(-f.x, -GATE)]
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		out.append([w.base_at(a.x, a.y), w.base_at(b.x, b.y)])
	return out

# ------------------------------------------------------------ the big things
## What each of them is called in the scenery, for whoever has to do with one.
const ARMS_NAME := "LaunchArms"

## Everything of it that is seen from the air, put up with the rest of the
## country. Each can be brought down (`Scenery.damage_area`): what is tall goes
## over (`Topple`), what holds propellant goes up.
static func build(sc: Scenery) -> void:
	var w: Wayside = sc.wayside
	if w.base.is_empty():
		return
	var c: Vector2 = w.base["c"]
	var tone: Color = Sim.faction_colour(Wayside.whose(c))
	_up(sc, _hall(tone), "LaunchHall", [[-45.0, -60.0]], Vector2(56, 44))
	_up(sc, SceneryMeshes.hangar_mesh(), "LaunchHangars", [[12.0, 108.0, PI * 0.5], [12.0, 150.0, PI * 0.5],
		[12.0, 192.0, PI * 0.5]], Vector2(32, 36))
	# the pad: its tower, the table under the rocket, three masts to take the
	# lightning, and lights on both pads
	_up(sc, _tower(), "LaunchTower", [[ROCKET.x + TOWER, ROCKET.y]], Vector2(9, 9), {"tall": 118.0})
	_up(sc, _table(), "LaunchTable", [[ROCKET.x, ROCKET.y]], Vector2(16, 16))
	_up(sc, _mast(), "LaunchMasts", [[ROCKET.x - 50.0, ROCKET.y - 50.0], [ROCKET.x - 50.0, ROCKET.y + 50.0],
		[ROCKET.x + 60.0, ROCKET.y]], Vector2(2.4, 2.4), {"tall": 124.0})
	var floods: Array = []
	for at: Array in [[ROCKET, Vector2(61, 61)], [SHIP, Vector2(119, 79)]]:
		var mid: Vector2 = at[0]
		var out: Vector2 = at[1]
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var p: Vector2 = mid + Vector2(x, z) * out
				# (its lamps along its own z)
				floods.append([p.x, p.y, atan2(mid.x - p.x, mid.y - p.y)])
	_up(sc, _flood(), "LaunchFloods", floods, Vector2(1.2, 1.2), {"tall": 28.0})
	# what they are filled with
	_up(sc, _sphere(), "LaunchSpheres", [[46.0, -236.0], [46.0, -212.0], [46.0, -188.0]], Vector2(13, 13), {"blows": 26.0})
	_up(sc, _tank(), "LaunchTanks", [[84.0, -242.0], [84.0, -232.0], [84.0, -222.0]], Vector2(24, 5.6), {"blows": 22.0})
	_up(sc, _upright(), "LaunchStills", [[76.0, -204.0], [90.0, -204.0], [104.0, -204.0]], Vector2(7.6, 7.6), {"blows": 20.0})
	_up(sc, _pipes(), "LaunchPipes", [[92.0, -178.0]], Vector2(60, 3.0))
	_up(sc, _water_tower(), "LaunchWater", [[236.0, -52.0]], Vector2(12, 12), {"tall": 44.0})
	# who is listening
	_up(sc, _dish(), "LaunchDish", [[-262.0, -188.0, -0.9]], Vector2(8, 8))
	_up(sc, _radome(), "LaunchRadome", [[-256.0, -238.0]], Vector2(14, 14))
	_up(sc, _sentry(), "LaunchSentries", [[-327.0, 26.0], [-327.0, -26.0], [288.0, 238.0], [288.0, -238.0],
		[-288.0, 238.0], [-288.0, -238.0]], Vector2(3, 3), {"tall": 9.5})
	# the arms, folded back along the tower's side but for when there is a rocket
	# to reach for (`Arms`)
	var folded: Array = []
	for y: float in ARMS:
		folded.append(arm_at(w, y, 0.0))
	sc._scatter(_arm(), folded, ARMS_NAME)
	_lamps(sc, w, tone)

## `spots` of a thing: [x, z] in the base's frame, and how it is turned.
static func _up(sc: Scenery, mesh: Mesh, nm: String, spots: Array, foot: Vector2, more := {}) -> void:
	var xf: Array = []
	for s: Array in spots:
		var p: Vector2 = sc.wayside.base_at(float(s[0]), float(s[1]))
		var yaw: float = sc.wayside.base_yaw() + (float(s[2]) if s.size() > 2 else 0.0)
		xf.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, Sim.height_at(p.x, p.y), p.y)))
	sc._scatter(mesh, xf, nm, true, AABB(Vector3(-foot.x * 0.5, 0.0, -foot.y * 0.5), Vector3(foot.x, 1.0, foot.y)))
	(sc._breakable[sc._breakable.size() - 1] as Dictionary).merge(more)
	if more.has("blows"):
		sc.hold_propellant(sc._breakable.size() - 1)

## Street lamps, down both sides of the avenue and one of every street.
static func _lamps(sc: Scenery, w: Wayside, tone: Color) -> void:
	var xf: Array = []
	var put := func(x: float, z: float, yaw: float) -> void:
		for y: Array in YARDS:
			if x > float(y[0]) + 1.0 and x < float(y[2]) - 1.0 and z > float(y[1]) + 1.0 and z < float(y[3]) - 1.0:
				return
		var p: Vector2 = w.base_at(x, z)
		xf.append(Transform3D(Basis(Vector3.UP, w.base_yaw() + yaw), Vector3(p.x, Sim.height_at(p.x, p.y), p.y)))
	for i in 14:
		# (a lamp's arm is along its own -z)
		var x: float = -326.0 + 36.0 * float(i)
		put.call(x, 6.9 if i % 2 == 0 else -6.9, 0.0 if i % 2 == 0 else PI)
	for x: float in [-210.0, -110.0, 14.0]:
		for i in 14:
			var z: float = -252.0 + 38.0 * float(i)
			if absf(z) > 12.0 and (x < 0.0 or z < 0.0):
				put.call(x + 5.8, z, PI * 0.5)
	sc._detail_site = -1
	sc._detail_batch(SceneryMeshes.lamp_mesh(tone), xf, "Lamps_launch")

# ---------------------------------------------------------------- their shapes
const STEEL := Color(0.56, 0.57, 0.58)
const OXIDE := Color(0.50, 0.17, 0.10)
const HULL := Color(0.88, 0.88, 0.86)

## Where they are put together: sixty metres high, with a door to match.
static func _hall(tone: Color) -> ArrayMesh:
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(56, 63, 44), Vector3(0, 30.5, 0))
	# ribs up its sides, and a parapet
	for x: float in [-28.0, -18.7, -9.3, 0.0, 9.3, 18.7, 28.0]:
		for z: float in [-22.2, 22.2]:
			MeshKit.box(st, Vector3(0.9, 62, 0.6), Vector3(x, 31, z))
	for z: float in [-22.0, -14.6, 14.6, 22.0]:
		for x: float in [-28.2, 28.2]:
			MeshKit.box(st, Vector3(0.6, 62, 0.9), Vector3(x, 31, z))
	for e: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(57, 1.4, 0.5), Vector3(0, 62.6, e * 22.2))
		MeshKit.box(st, Vector3(0.5, 1.4, 45), Vector3(e * 28.2, 62.6, 0))
	for p: Array in [[-14.0, -8.0, 9.0, 4.0, 7.0], [6.0, 9.0, 6.0, 3.0, 6.0], [14.0, -10.0, 5.0, 5.5, 5.0]]:
		MeshKit.box(st, Vector3(p[2], p[3], p[4]), Vector3(p[0], 62.0 + float(p[3]) * 0.5, p[1]))
	var m: ArrayMesh = MeshKit.finish(st, MeshKit.panelled(Color(0.80, 0.81, 0.80), 0.8, 0.02, 4.4))
	# the door, in leaves that go up one behind the other, and a smaller one
	var dk := MeshKit.begin()
	for i in 7:
		MeshKit.box(dk, Vector3(0.5, 7.0, 13.6), Vector3(28.2 + 0.08 * float(i % 2), 3.6 + 7.3 * float(i), 0))
	MeshKit.box(dk, Vector3(0.5, 7.0, 7.0), Vector3(-28.2, 3.5, 12.0))
	MeshKit.box(dk, Vector3(9.0, 6.0, 0.5), Vector3(-15.0, 3.0, 22.4))
	MeshKit.from_arrays(dk.commit_to_arrays(), MeshKit.panelled(Color(0.27, 0.30, 0.33), 0.7, 0.2, 3.6), m)
	# whose it is, in a band round the top of it and down one side
	var bd := MeshKit.begin()
	MeshKit.box(bd, Vector3(57.3, 4.2, 45.3), Vector3(0, 56.4, 0))
	for e: float in [-1.0, 1.0]:
		MeshKit.box(bd, Vector3(6.6, 24, 0.3), Vector3(14.0, 40.0, e * 22.5))
	MeshKit.from_arrays(bd.commit_to_arrays(), MeshKit.panelled(tone.darkened(0.35), 0.75, 0.05, 4.4), m)
	return m

## The tower beside a rocket, its foot at nought, the rocket on its -x side.
static func _tower() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	var h := 108.0
	for x: float in [-4.0, 4.0]:
		for z: float in [-4.0, 4.0]:
			s.box("paint", OXIDE, Vector3(0.8, h + 2.0, 0.8), Vector3(x, h * 0.5 - 1.0, z))
	var n := 12
	var step: float = h / float(n)
	for i in n:
		var y: float = step * float(i + 1)
		s.box("paint", OXIDE.darkened(0.15), Vector3(9.0, 0.28, 9.0), Vector3(0, y, 0))
		# braced on every side, one way and then the other
		var a: float = 1.0 if i % 2 == 0 else -1.0
		for e: float in [-1.0, 1.0]:
			s.rod("paint", OXIDE, Vector3(-4.0 * a, y - step, e * 4.0), Vector3(4.0 * a, y, e * 4.0), 0.17, 0.17, 4)
			s.rod("paint", OXIDE, Vector3(e * 4.0, y - step, -4.0 * a), Vector3(e * 4.0, y, 4.0 * a), 0.17, 0.17, 4)
			# a rail to every landing
			s.box("paint", WaysideMeshes.HAZARD, Vector3(8.6, 0.07, 0.07), Vector3(0, y + 1.1, e * 4.45))
	# the lift, and what the rocket is filled through
	s.box("paint", STEEL, Vector3(2.8, h, 2.8), Vector3(2.0, h * 0.5, 1.6))
	for z: float in [-2.8, -2.2, -1.6]:
		s.rod("paint", HULL, Vector3(-3.4, 0, z), Vector3(-3.4, h - 10.0, z), 0.2, 0.2, 6)
	# the crane on the top of it
	s.box("paint", WaysideMeshes.HAZARD, Vector3(1.5, 9.0, 1.5), Vector3(0, h + 4.5, 0))
	s.box("paint", WaysideMeshes.HAZARD, Vector3(27.0, 1.1, 1.2), Vector3(-6.5, h + 8.4, 0))
	s.box("paint", STEEL, Vector3(3.0, 1.9, 2.0), Vector3(6.0, h + 7.6, 0))
	for x: float in [-19.0, 6.0]:
		s.rod("paint", STEEL, Vector3(0, h + 12.0, 0), Vector3(x, h + 8.9, 0), 0.07, 0.07, 4)
	s.box("paint", STEEL, Vector3(0.5, 4.0, 0.5), Vector3(0, h + 10.4, 0))
	s.box("lit", Color(1.0, 0.10, 0.07), Vector3(0.7, 0.7, 0.7), Vector3(0, h + 12.7, 0))
	return s.mesh()

## An arm of it, from its hinge at nought out along -x: a way across, roofed
## over, with a room at the end.
static func _arm() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	s.box("paint", STEEL, Vector3(12.6, 0.25, 2.0), Vector3(-6.3, 0.0, 0))
	s.box("paint", STEEL, Vector3(12.6, 0.18, 2.0), Vector3(-6.3, 2.5, 0))
	for i in 6:
		for z: float in [-0.95, 0.95]:
			s.box("paint", OXIDE, Vector3(0.14, 2.5, 0.14), Vector3(-0.3 - 2.4 * float(i), 1.25, z))
	for i in 5:
		for z: float in [-0.95, 0.95]:
			s.rod("paint", OXIDE, Vector3(-0.3 - 2.4 * float(i), 0.1, z), Vector3(-2.7 - 2.4 * float(i), 2.4, z), 0.06, 0.06, 4)
	s.box("paint", HULL, Vector3(1.9, 2.9, 2.6), Vector3(-13.0, 1.3, 0))
	return s.mesh()

## Where the arm at height `y` is: `out` 0 folded back along the tower's side, 1
## reaching for the rocket.
static func arm_at(w: Wayside, y: float, out: float) -> Transform3D:
	var p: Vector2 = w.base_at(ROCKET.x + TOWER - 4.4, ROCKET.y - 3.6 * (1.0 - out))
	return Transform3D(Basis(Vector3.UP, w.base_yaw() - deg_to_rad(94.0) * (1.0 - out)),
		Vector3(p.x, Sim.height_at(p.x, p.y) + y, p.y))

## What a rocket stands on: a steel table on four legs, and under it the wedge
## that turns its fire out to either side.
static func _table() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	s.box("paint", STEEL.darkened(0.25), Vector3(16.0, 1.2, 16.0), Vector3(0, TABLE - 0.6, 0))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			s.box("concrete", WaysideMeshes.CEMENT, Vector3(2.4, 2.8, 2.4), Vector3(x * 6.6, 0.4, z * 6.6))
			s.box("paint", OXIDE, Vector3(1.0, 1.0, 1.0), Vector3(x * 5.6, TABLE + 0.5, z * 5.6))
		s.box("paint", WaysideMeshes.HAZARD, Vector3(0.07, 0.07, 16.0), Vector3(x * 7.9, TABLE + 1.05, 0))
		s.box("paint", WaysideMeshes.HAZARD, Vector3(16.0, 0.07, 0.07), Vector3(0, TABLE + 1.05, x * 7.9))
	var st: SurfaceTool = s.on("concrete", Color(0.24, 0.23, 0.22))
	MeshKit.prism(st, PackedVector2Array([Vector2(-7.0, -0.3), Vector2(7.0, -0.3), Vector2(0.0, 1.7)]),
		Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0), PackedFloat32Array([4.4, 4.4, 4.4]), Vector3.ZERO)
	return s.mesh()

## A mast to take the lightning, in bands of red and white.
static func _mast() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	s.box("concrete", WaysideMeshes.CEMENT, Vector3(4.4, 2.4, 4.4), Vector3(0, 0.2, 0))
	var y := 1.0
	for i in 10:
		var up: float = 9.0 if i < 8 else 13.0
		var r: float = lerpf(1.05, 0.34, float(i) / 9.0)
		s.rod("paint", Color(0.72, 0.09, 0.07) if i % 2 == 0 else HULL, Vector3(0, y, 0), Vector3(0, y + up, 0),
			r, lerpf(1.05, 0.34, float(i + 1) / 9.0) if i < 9 else 0.08, 9)
		y += up
	s.rod("paint", STEEL, Vector3(0, y, 0), Vector3(0, y + 25.0, 0), 0.07, 0.03, 5)
	s.box("lit", Color(1.0, 0.10, 0.07), Vector3(0.6, 0.6, 0.6), Vector3(0, y + 0.3, 0))
	return s.mesh()

## Lights on a pole, their faces along z.
static func _flood() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	s.rod("paint", STEEL, Vector3(0, -0.8, 0), Vector3(0, 27.0, 0), 0.34, 0.19, 8)
	s.box("paint", STEEL, Vector3(5.2, 0.16, 0.5), Vector3(0, 26.2, 0.1))
	s.box("paint", STEEL, Vector3(5.2, 0.16, 0.5), Vector3(0, 27.7, 0.1))
	for i in 5:
		for y: float in [26.2, 27.7]:
			var at := Vector3(-2.0 + float(i), y + 0.55, 0.28)
			s.box("paint", WaysideMeshes.DARK, Vector3(0.78, 0.78, 0.36), at)
			s.box("lit", WaysideMeshes.LAMP, Vector3(0.66, 0.66, 0.04), at + Vector3(0, 0, 0.19))
	return s.mesh()

## A ball of liquid oxygen on legs.
static func _sphere() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	s.ball("paint", HULL, Vector3(0, 9.6, 0), 7.0, 20)
	for i in 8:
		var a: float = TAU * (float(i) + 0.5) / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		s.rod("paint", STEEL, out * 6.6 + Vector3(0, -0.8, 0), out * 6.6 + Vector3(0, 9.0, 0), 0.24, 0.24, 7)
		var b: float = TAU * (float(i) + 1.5) / 8.0
		s.rod("paint", STEEL, out * 6.6 + Vector3(0, 0.6, 0), Vector3(cos(b), 0, sin(b)) * 6.6 + Vector3(0, 7.2, 0), 0.05, 0.05, 4)
	s.rod("paint", STEEL, Vector3(0, 0, 0), Vector3(0, 3.0, 0), 0.5, 0.5, 8)
	s.rod("paint", STEEL, Vector3(0, 16.4, 0), Vector3(0, 17.6, 0), 0.7, 0.7, 8)
	s.box("paint", WaysideMeshes.HAZARD, Vector3(3.4, 0.08, 3.4), Vector3(0, 16.7, 0))
	return s.mesh()

## Hydrogen, lying down.
static func _tank() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	var y := 3.7
	s.rod("paint", HULL, Vector3(-10.5, y, 0), Vector3(10.5, y, 0), 2.6, 2.6, 18)
	for e: float in [-1.0, 1.0]:
		s.rod("paint", HULL, Vector3(e * 10.5, y, 0), Vector3(e * 11.6, y, 0), 2.6, 1.7, 18)
		s.rod("paint", HULL, Vector3(e * 11.6, y, 0), Vector3(e * 12.0, y, 0), 1.7, 0.5, 18)
		s.box("concrete", WaysideMeshes.CEMENT, Vector3(1.2, 3.0, 4.6), Vector3(e * 7.0, 0.7, 0))
	s.rod("paint", Color(0.72, 0.09, 0.07), Vector3(-1.0, y, 0), Vector3(1.0, y, 0), 2.64, 2.64, 18)
	s.box("paint", WaysideMeshes.HAZARD, Vector3(6.0, 0.08, 1.2), Vector3(0, y + 2.75, 0))
	s.rod("paint", STEEL, Vector3(4.0, y + 2.4, 0), Vector3(4.0, y + 3.8, 0), 0.22, 0.22, 7)
	return s.mesh()

## ...and what is made on the spot, standing up.
static func _upright() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	s.rod("paint", HULL, Vector3(0, -0.8, 0), Vector3(0, 13.0, 0), 3.7, 3.7, 18)
	s.rod("paint", HULL, Vector3(0, 13.0, 0), Vector3(0, 14.4, 0), 3.7, 0.6, 18)
	s.rod("paint", Color(0.16, 0.34, 0.60), Vector3(0, 9.6, 0), Vector3(0, 11.0, 0), 3.73, 3.73, 18)
	for i in 9:
		s.box("paint", STEEL, Vector3(0.5, 0.05, 0.05), Vector3(0, 1.0 + 1.4 * float(i), -3.85))
	for x: float in [-0.26, 0.26]:
		s.box("paint", STEEL, Vector3(0.05, 13.4, 0.05), Vector3(x, 6.7, -3.85))
	return s.mesh()

## The lines from the farm to the pad, along x, and the house they go under at
## the edge of it.
static func _pipes() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	for k in 3:
		var z: float = -0.9 + 0.9 * float(k)
		s.rod("paint", [HULL, Color(0.72, 0.09, 0.07), Color(0.16, 0.34, 0.60)][k], Vector3(-30, 1.5, z), Vector3(27, 1.5, z), 0.27, 0.27, 8)
	for i in 8:
		s.box("concrete", WaysideMeshes.CEMENT, Vector3(0.5, 2.0, 2.6), Vector3(-28.0 + 7.6 * float(i), 0.2, 0))
	s.box("concrete", WaysideMeshes.CEMENT, Vector3(4.4, 3.8, 3.8), Vector3(28.6, 1.3, 0))
	s.box("paint", WaysideMeshes.DARK, Vector3(1.1, 2.1, 0.08), Vector3(28.6, 1.1, 1.92))
	return s.mesh()

## The water that is let go over the pad as a rocket leaves it.
static func _water_tower() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	for i in 6:
		var a: float = TAU * float(i) / 6.0
		var b: float = TAU * float(i + 1) / 6.0
		var foot := Vector3(cos(a) * 6.4, -0.8, sin(a) * 6.4)
		s.rod("paint", STEEL, foot, Vector3(cos(a) * 5.0, 33.0, sin(a) * 5.0), 0.36, 0.36, 7)
		for k in 3:
			var lo: float = 11.0 * float(k)
			var r0: float = lerpf(6.4, 5.0, lo / 33.0)
			var r1: float = lerpf(6.4, 5.0, (lo + 11.0) / 33.0)
			s.rod("paint", STEEL, Vector3(cos(a) * r0, lo, sin(a) * r0), Vector3(cos(b) * r1, lo + 11.0, sin(b) * r1), 0.09, 0.09, 4)
	s.rod("paint", STEEL, Vector3(0, -0.8, 0), Vector3(0, 33.0, 0), 0.9, 0.9, 9)
	s.rod("paint", HULL, Vector3(0, 30.6, 0), Vector3(0, 33.0, 0), 2.0, 6.4, 20)
	s.rod("paint", HULL, Vector3(0, 33.0, 0), Vector3(0, 41.0, 0), 6.4, 6.4, 20)
	s.rod("paint", HULL, Vector3(0, 41.0, 0), Vector3(0, 43.6, 0), 6.4, 0.6, 20)
	s.rod("paint", Color(0.16, 0.34, 0.60), Vector3(0, 36.0, 0), Vector3(0, 38.0, 0), 6.44, 6.44, 20)
	s.box("lit", Color(1.0, 0.10, 0.07), Vector3(0.5, 0.5, 0.5), Vector3(0, 44.0, 0))
	return s.mesh()

## A dish eighteen metres across, looking up.
static func _dish() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	s.rod("concrete", WaysideMeshes.CEMENT, Vector3(0, -0.8, 0), Vector3(0, 6.0, 0), 3.6, 2.8, 12)
	s.box("paint", HULL, Vector3(4.2, 4.6, 3.4), Vector3(0, 8.0, 0))
	var up := Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(48.0)), Vector3(0, 11.5, 0))
	var bowl: SurfaceTool = s.on("paint", HULL)
	var rings := 6
	var seg := 22
	var at := func(i: int, j: int) -> Vector3:
		var r: float = 9.0 * float(i) / float(rings)
		var a: float = TAU * float(j) / float(seg)
		return Vector3(cos(a) * r, sin(a) * r, 0.0) + Vector3(0, 0, -(r * r) / 26.0 + 1.0)
	for i in rings:
		for j in seg:
			var q := [at.call(i, j), at.call(i, j + 1), at.call(i + 1, j + 1), at.call(i + 1, j)]
			var n: Vector3 = Vector3(((q[2] as Vector3).x + (q[0] as Vector3).x) * 0.5 / 13.0,
				((q[2] as Vector3).y + (q[0] as Vector3).y) * 0.5 / 13.0, 1.0).normalized()
			# (the bowl opens along -z of its own: its face, and its back)
			for side: float in [-1.0, 1.0]:
				MeshKit.quad_n(bowl, up * (q[0] as Vector3), up * (q[1] as Vector3), up * (q[2] as Vector3),
					up * (q[3] as Vector3), up.basis * (n * side))
	for a: float in [0.5, 2.6, 4.7]:
		s.rod("paint", STEEL, up * Vector3(cos(a) * 6.6, sin(a) * 6.6, -0.7), up * Vector3(0, 0, -7.6), 0.10, 0.10, 5)
	s.rod("paint", STEEL, up * Vector3(0, 0, -7.2), up * Vector3(0, 0, -8.6), 0.6, 0.6, 8)
	s.rod("paint", STEEL, up * Vector3(0, 0, 0.6), up * Vector3(0, 0, 3.4), 2.0, 1.2, 10)
	return s.mesh()

## A radar under a dome, on a house.
static func _radome() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	s.box("concrete", WaysideMeshes.CEMENT, Vector3(14.0, 5.4, 14.0), Vector3(0, 1.9, 0))
	s.box("paint", WaysideMeshes.DARK, Vector3(1.2, 2.2, 0.1), Vector3(-3.0, 1.1, 7.02))
	s.ball("paint", HULL, Vector3(0, 9.0, 0), 6.4, 20, -0.72)
	return s.mesh()

## A box on legs, to look over the wire from.
static func _sentry() -> ArrayMesh:
	var s := WaysideMeshes.Shape.new()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			s.box("paint", STEEL, Vector3(0.24, 7.2, 0.24), Vector3(x * 1.3, 2.8, z * 1.3))
			s.box("paint", Color(0.30, 0.34, 0.26), Vector3(0.16, 1.4, 0.16), Vector3(x * 1.42, 8.0, z * 1.42))
		for k in 2:
			var y: float = 3.0 * float(k)
			s.rod("paint", STEEL, Vector3(-1.3, y, x * 1.3), Vector3(1.3, y + 3.0, x * 1.3), 0.05, 0.05, 4)
			s.rod("paint", STEEL, Vector3(x * 1.3, y, -1.3), Vector3(x * 1.3, y + 3.0, 1.3), 0.05, 0.05, 4)
	s.box("paint", Color(0.30, 0.34, 0.26), Vector3(3.1, 0.2, 3.1), Vector3(0, 6.3, 0))
	for e: float in [-1.0, 1.0]:
		s.box("paint", Color(0.30, 0.34, 0.26), Vector3(3.0, 1.1, 0.10), Vector3(0, 6.9, e * 1.45))
		s.box("paint", Color(0.30, 0.34, 0.26), Vector3(0.10, 1.1, 3.0), Vector3(e * 1.45, 6.9, 0))
	s.box("paint", Color(0.24, 0.27, 0.21), Vector3(3.8, 0.16, 3.8), Vector3(0, 8.75, 0))
	s.box("paint", STEEL, Vector3(0.6, 0.05, 0.05), Vector3(0, 3.0, 1.5))
	return s.mesh()

# ------------------------------------------------------------- at a launch
## The tower's arms, reaching for the rocket on the pad until it leaves, and
## then swung back out of its way.
class Arms extends Node:
	var sc: Scenery = null
	var rocket: Node3D = null
	## How high the rocket comes: an arm over the top of it has nothing to hold.
	var _top := 0.0
	var _mmi: MultiMeshInstance3D = null
	var _out := -1.0

	func _ready() -> void:
		name = "Arms"
		_mmi = sc.get_node_or_null(NodePath(LaunchBase.ARMS_NAME)) as MultiMeshInstance3D
		var foot: Vector2 = sc.wayside.base_at(LaunchBase.ROCKET.x, LaunchBase.ROCKET.y)
		_top = rocket.global_position.y - Sim.height_at(foot.x, foot.y) + 2.0
		_swing(1.0)

	func _process(delta: float) -> void:
		var there: bool = is_instance_valid(rocket) and bool(rocket.get("landed"))
		if there and _out >= 1.0 or not there and _out <= 0.0:
			return
		# (as soon as it moves: they have four seconds to be clear of it)
		_swing(clampf(_out + (delta if there else -delta) * 0.42, 0.0, 1.0))

	func _swing(to: float) -> void:
		_out = to
		if not is_instance_valid(_mmi) or not is_instance_valid(sc) or sc.wayside.base.is_empty():
			return
		var k: float = smoothstep(0.0, 1.0, to)
		for i in LaunchBase.ARMS.size():
			var y: float = LaunchBase.ARMS[i]
			_mmi.multimesh.set_instance_transform(i, _mmi.global_transform.affine_inverse()
				* LaunchBase.arm_at(sc.wayside, y, k if y < _top else 0.0))

	func _exit_tree() -> void:
		_swing(0.0)
