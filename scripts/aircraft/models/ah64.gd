extends RefCounted
## AH-64E Apache Guardian: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.
##
## Slab sided and stepped: the gunner low in the nose, the pilot up behind and
## over him, flat glass in frames round both; the engines out on the shoulders
## either side of the mast; the electronics in long cheeks down the sides; two
## wheels under the front and one under the tail.

static func spec() -> Dictionary:
	var s: Dictionary = JetSpec._attack_heli({
		"faction": "usa", "name": "AH-64E Apache Guardian",
		"blurb": "Tandem cockpit, chin gun and a mast full of trouble. Heavy for a helicopter\nbut it hauls a full rack and holds a hover in the weeds.",
		"mass": 8000.0, "span": 5.2, "rotor_radius": 7.32, "tail_rotor": [Vector3(-0.42, 1.30, 8.55), 1.40],
		"gun_pos": Vector3(0.0, -1.24, -3.0),
		"paint": Color(0.24, 0.26, 0.24), "dark": Color(0.11, 0.12, 0.11), "glass": Color(0.30, 0.35, 0.34)})
	s["gear"] = [
		{"pos": Vector3(-1.02, -1.62, -1.45), "r": 0.34, "steer": false, "brake": true, "len": 0.50},
		{"pos": Vector3(1.02, -1.62, -1.45), "r": 0.34, "steer": false, "brake": true, "len": 0.50},
		{"pos": Vector3(0.0, -1.74, 7.95), "r": 0.22, "steer": true, "brake": false, "len": 1.32, "aft": true},
	]
	# four Hellfires to a launcher on each outer pylon, a rocket pod inboard
	var stations: Array = []
	for row in 2:
		for col in 2:
			for side in [-1.0, 1.0]:
				stations.append({"pos": Vector3(side * (2.11 + 0.34 * col), -0.62 - 0.32 * row, 0.2), "weapon": "agm114", "rack": true})
	for side in [-1.0, 1.0]:
		stations.append({"pos": Vector3(side * 1.52, -0.72, 0.2), "weapon": "hydra"})
	(s["bays"] as Array)[0]["stations"] = stations
	var sh: Dictionary = s["shape"]
	sh.merge({
		"sections": [
			[-5.05, 0.34, 0.34, -0.55, 3.0],
			[-4.60, 0.50, 0.50, -0.50, 3.6],
			[-3.80, 0.58, 0.62, -0.42, 4.2],
			[-2.90, 0.62, 0.76, -0.32, 4.4],
			[-1.90, 0.64, 0.86, -0.22, 4.4],
			[-0.90, 0.66, 0.98, -0.10, 4.2],
			[1.20, 0.66, 0.96, -0.12, 4.0],
			[2.60, 0.54, 0.76, -0.04, 3.4],
			[3.80, 0.38, 0.50, -0.06, 3.0],
			[5.60, 0.29, 0.38, -0.16, 2.8],
			[7.60, 0.20, 0.30, -0.24, 2.6],
			[8.70, 0.11, 0.22, -0.22, 2.4],
		],
		"wing": {"poly": [Vector2(0.60, -0.45), Vector2(2.75, -0.20), Vector2(2.75, 0.62), Vector2(0.60, 0.85)],
			"y": -0.12, "t_root": 0.22, "t_tip": 0.14},
		# the slab stabilator, low down at the foot of the fin
		"stab": {"poly": [Vector2(0.10, 8.15), Vector2(1.70, 8.30), Vector2(1.70, 9.05), Vector2(0.10, 9.10)],
			"y": -0.36, "t_root": 0.12, "t_tip": 0.07},
		"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(7.05, -0.10), Vector2(8.35, 2.00), Vector2(9.15, 2.00), Vector2(8.75, -0.40)],
			"t": 0.17}],
		# flat panes in frames: [along, half width of the roof there, its height]
		"canopy": {"z0": -4.55, "z1": -0.70, "w": 0.57, "h": 0.9, "y": 0.10, "eye": Vector3(0.0, 0.93, -1.85),
			"plates": [[-3.90, 0.37, 0.70], [-3.08, 0.40, 0.76], [-2.68, 0.40, 1.19], [-1.90, 0.41, 1.21], [-1.14, 0.41, 1.17]]},
		"intakes": [],
	}, true)
	return s

## A stack of soft-cornered boxes, one after another: [z, middle x, middle y,
## half width, half height, squareness].
static func _run(st: SurfaceTool, secs: Array, cap := true) -> void:
	var rings: Array = []
	for q: Array in secs:
		var r: PackedVector3Array = MeshKit.ring(q[3], q[4], q[2], q[0], q[5], 20)
		for i in r.size():
			r[i].x += float(q[1])
		rings.append(r)
	MeshKit.loft(st, rings, MeshKit.centroid(rings[int(rings.size() * 0.5)]), cap, cap, false, Callable(), true)

## An upright drum.
static func _drum(st: SurfaceTool, at: Vector3, r0: float, r1: float, h: float) -> void:
	FlightDeck._tube(st, at, at + Vector3(0, h, 0), r0, r1, 14)
	var top := PackedVector3Array()
	var low := PackedVector3Array()
	for i in 14:
		var a: float = TAU * float(i) / 14.0
		top.append(at + Vector3(cos(a) * r1, h, sin(a) * r1))
		low.append(at + Vector3(cos(a) * r0, 0, sin(a) * r0))
	MeshKit.face(st, top, at + Vector3(0, h * 0.5, 0))
	MeshKit.face(st, low, at + Vector3(0, h * 0.5, 0))

static func details(root: Node3D, out: Dictionary, mats: Dictionary) -> void:
	var skin := MeshKit.begin()
	var dark := MeshKit.begin()
	var black := MeshKit.begin()
	# the housing over the gearbox, from the back of the hood down to the boom
	_run(skin, [[-1.16, 0.0, 0.70, 0.43, 0.48, 4.0], [-0.60, 0.0, 0.80, 0.48, 0.50, 3.6], [0.50, 0.0, 0.80, 0.46, 0.50, 3.4],
		[1.70, 0.0, 0.66, 0.36, 0.42, 3.0], [3.00, 0.0, 0.42, 0.20, 0.26, 2.6]])
	for s: float in [-1.0, 1.0]:
		# the cheeks: the long boxes of electronics down each side
		_run(skin, [[-4.10, s * 0.56, -0.66, 0.10, 0.16, 3.0], [-3.70, s * 0.66, -0.64, 0.24, 0.31, 4.0], [-1.0, s * 0.70, -0.62, 0.28, 0.34, 4.4],
			[0.90, s * 0.68, -0.60, 0.26, 0.32, 4.0], [1.70, s * 0.54, -0.52, 0.12, 0.20, 3.0]])
		# an engine on each shoulder
		_run(skin, [[-0.62, s * 0.90, 0.60, 0.29, 0.32, 2.8], [-0.35, s * 0.92, 0.60, 0.35, 0.38, 3.0], [0.90, s * 0.92, 0.60, 0.36, 0.39, 3.2],
			[1.50, s * 0.90, 0.58, 0.33, 0.35, 3.4]])
		# its mouth, and the cone in it
		_run(black, [[-0.635, s * 0.90, 0.60, 0.235, 0.265, 2.6], [-0.60, s * 0.90, 0.60, 0.235, 0.265, 2.6]])
		MeshKit.cone(dark, 0.02, 0.13, -0.86, -0.63, Vector3(s * 0.90, 0.60, 0), 12)
		# the exhaust: three cooled ducts side by side, turned up and out
		_run(dark, [[1.48, s * 0.92, 0.60, 0.35, 0.31, 4.6], [2.05, s * 1.04, 0.66, 0.42, 0.28, 5.0], [2.45, s * 1.14, 0.74, 0.43, 0.25, 5.0]])
		for k in 3:
			_run(black, [[2.44, s * 1.14 + (float(k) - 1.0) * 0.275, 0.74, 0.115, 0.20, 4.0], [2.462, s * 1.14 + (float(k) - 1.0) * 0.275, 0.74, 0.115, 0.20, 4.0]])
		# the launcher on the outer pylon, and its rails
		var lx: float = s * 2.28
		MeshKit.box(skin, Vector3(0.12, 0.34, 0.80), Vector3(lx, -0.34, 0.20))
		MeshKit.box(dark, Vector3(0.09, 0.42, 1.05), Vector3(lx, -0.70, 0.22))
		for row in 2:
			MeshKit.box(dark, Vector3(0.46, 0.045, 1.25), Vector3(lx, -0.50 - 0.32 * row, 0.22))
		# the rocket pod: a drum with nineteen tubes in its face
		var px := Vector3(s * 1.52, -0.72, 0.0)
		MeshKit.cone(skin, 0.205, 0.205, -0.72, 0.86, px, 20)
		MeshKit.cone(skin, 0.205, 0.13, 0.86, 1.04, px, 20)
		for ring_i in 3:
			var n: int = [1, 6, 12][ring_i]
			for k in n:
				var a: float = TAU * float(k) / float(n)
				MeshKit.cone(black, 0.030, 0.030, -0.726, -0.70, px + Vector3(cos(a), sin(a), 0) * 0.078 * float(ring_i), 8)
		# a grab rail and step under the hood, the aerials
		FlightDeck._tube(dark, Vector3(s * 0.64, -0.12, -3.3), Vector3(s * 0.68, -0.05, -2.3), 0.016, 0.016, 6)
		# the leg: a trailing arm from the cheek down to the axle, and its damper
		var leg: Node3D = out["gear"][0 if s < 0.0 else 1]
		var arm := MeshKit.begin()
		FlightDeck._tube(arm, Vector3(-s * 0.36, 0.28, -0.62), Vector3(-s * 0.10, -0.50, 0.0), 0.085, 0.065, 8)
		FlightDeck._tube(arm, Vector3(-s * 0.22, 0.50, 0.10), Vector3(-s * 0.06, -0.42, 0.0), 0.075, 0.045, 8)
		leg.add_child(MeshKit.mi(MeshKit.finish(arm, mats["paint"]), "Arm"))
	# the sight on the nose: a turning drum, the day window one side of it and
	# the night one the other, and the pilot's own night eye on top
	_drum(dark, Vector3(0, -0.86, -5.22), 0.20, 0.22, 0.52)
	for s: float in [-1.0, 1.0]:
		MeshKit.box(skin, Vector3(0.24, 0.40, 0.42), Vector3(s * 0.30, -0.60, -5.24))
		MeshKit.box(black, Vector3(0.16, 0.24, 0.012), Vector3(s * 0.30, -0.58, -5.452))
	_drum(skin, Vector3(0, -0.32, -5.02), 0.15, 0.13, 0.14)
	MeshKit.box(skin, Vector3(0.20, 0.17, 0.24), Vector3(0, -0.11, -5.06))
	MeshKit.box(black, Vector3(0.13, 0.10, 0.012), Vector3(0, -0.11, -5.182))
	# the mast, the swashplate on it, and the radar's dome over the rotor
	_drum(dark, Vector3(0, 1.20, -0.2), 0.20, 0.15, 0.62)
	_drum(dark, Vector3(0, 1.42, -0.2), 0.34, 0.34, 0.07)
	_drum(dark, Vector3(0, 2.05, -0.2), 0.10, 0.10, 0.22)
	var dome := MeshKit.begin()
	var prof: Array = [Vector2(0.30, 2.22), Vector2(0.54, 2.27), Vector2(0.62, 2.36), Vector2(0.62, 2.50), Vector2(0.55, 2.60), Vector2(0.32, 2.67), Vector2(0.01, 2.69)]
	var rows: Array = []
	for q: Vector2 in prof:
		var line: Array = []
		for i in 25:
			var a: float = TAU * float(i) / 24.0
			line.append(Vector3(cos(a) * q.x, q.y, -0.2 + sin(a) * q.x))
		rows.append(line)
	JetFactory._sheet(dome, rows, false)
	root.add_child(MeshKit.mi(MeshKit.finish(dome, MeshKit.mat(Color(0.20, 0.22, 0.20), 0.7, 0.05)), "RadarDome"))
	# blade aerials, over the boom and under it, and the wire cutter
	for q: Array in [[4.6, 0.34, 0.30], [6.2, 0.18, 0.26], [3.4, -0.62, -0.26]]:
		MeshKit.prism(dark, PackedVector2Array([Vector2(q[0], q[1]), Vector2(float(q[0]) + 0.10, float(q[1]) + float(q[2])),
			Vector2(float(q[0]) + 0.24, float(q[1]) + float(q[2])), Vector2(float(q[0]) + 0.30, q[1])]), Vector3(0, 0, 1), Vector3(0, 1, 0),
			Vector3(1, 0, 0), PackedFloat32Array([0.014, 0.010, 0.010, 0.014]))
	root.add_child(MeshKit.mi(MeshKit.finish(skin, mats["paint"]), "Fairings"))
	root.add_child(MeshKit.mi(MeshKit.finish(dark, mats["dark"]), "Fittings"))
	root.add_child(MeshKit.mi(MeshKit.finish(black, MeshKit.mat(Color(0.02, 0.02, 0.025), 0.35, 0.1)), "Openings"))
	_gunner(root, out)

## The front seat: a lined well of its own ahead of the pilot's panel, a
## seat, his own panel, and the man in it.
static func _gunner(root: Node3D, out: Dictionary) -> void:
	var st := MeshKit.begin()
	var floor_y := -0.50
	for s: float in [-1.0, 1.0]:
		MeshKit.quad_n(st, Vector3(s * 0.45, 0.12, -4.10), Vector3(s * 0.47, 0.40, -2.99), Vector3(s * 0.47, floor_y, -2.99),
			Vector3(s * 0.45, floor_y, -4.10), Vector3(-s, 0, 0))
	MeshKit.quad_n(st, Vector3(-0.46, floor_y, -4.10), Vector3(0.46, floor_y, -4.10), Vector3(0.47, floor_y, -2.99),
		Vector3(-0.47, floor_y, -2.99), Vector3.UP)
	MeshKit.quad_n(st, Vector3(-0.47, 0.58, -2.985), Vector3(0.47, 0.58, -2.985), Vector3(0.47, floor_y, -2.985),
		Vector3(-0.47, floor_y, -2.985), Vector3(0, 0, -1))
	MeshKit.box(st, Vector3(0.84, 0.36, 0.10), Vector3(0, 0.02, -3.98))
	MeshKit.box(st, Vector3(0.88, 0.04, 0.34), Vector3(0, 0.20, -4.08))
	MeshKit.box(st, Vector3(0.50, 0.10, 0.48), Vector3(0, -0.30, -3.34))
	MeshKit.box(st, Vector3(0.50, 0.74, 0.09), Vector3(0, 0.06, -3.07))
	MeshKit.box(st, Vector3(0.34, 0.18, 0.10), Vector3(0, 0.46, -3.08))
	root.add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.075, 0.08, 0.085), 0.92, 0.0)), "FrontSeat"))
	var man: Node3D = FlightDeck.crew_figure("aircrew", 1.0, 6401)
	man.position = Vector3(0, -0.25, -3.38)
	man.visible = false
	root.add_child(man)
	(out["crew"] as Array).append(man)
