extends RefCounted
## F-22A Raptor: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

# ------------------------------------------------------------------ F-22

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "F-22A Raptor",
		"role": "Air dominance / stealth",
		"blurb": "Thrust-vectored, supercruising, everything carried internally.\nBest turn rate in the hangar; the ventral bay opens for AMRAAMs and\nthe cheek bays flick open for Sidewinders.",
		"mass": 19700.0,
		"inertia": Vector3(255000.0, 290000.0, 42000.0),   # pitch, yaw, roll
		"wing_area": 78.0, "span": 13.6, "aspect": 2.36,
		"cl_alpha": 3.4, "cl_max_aoa": deg_to_rad(31.0), "cd0": 0.0160, "oswald": 0.78,
		"thrust_mil": 232000.0, "thrust_ab": 312000.0, "spool": 1.4,
		"pitch_torque": 1326000.0, "roll_torque": 273000.0, "yaw_torque": 320000.0,
		"pitch_damp": 1054000.0, "roll_damp": 115000.0, "yaw_damp": 800000.0,
		"pitch_stab": 520000.0, "yaw_stab": 750000.0,
		"max_pitch_rate": 0.92, "max_roll_rate": 4.1,
		"tvc": 0.45, "tvc_pitch": 20.0, "tvc_yaw": 0.0,                       # authority retained at zero airspeed
		"fuel": 8200.0, "sfc_mil": 0.55, "sfc_ab": 2.1,
		"vne": 897.0, "g_limit": 9.0,
		"stealth": 0.12,
		"gun": {"rounds": 480, "rpm": 6000, "muzzle": 1050.0, "damage": 9.0,
				"pos": Vector3(0.9, 0.55, -1.6)},
		"gear": [
			{"pos": Vector3(0.0, -1.86, -5.3), "r": 0.38, "steer": true,  "brake": false, "len": 1.05},
			{"pos": Vector3(-2.35, -1.80, 0.62), "r": 0.50, "steer": false, "brake": true, "len": 0.95},
			{"pos": Vector3(2.35, -1.80, 0.62), "r": 0.50, "steer": false, "brake": true, "len": 0.95},
		],
		"bays": [
			# Bays cut from the skin, as [from, to, hinge] degrees round the
			# fuselage (`FlightDeck.zones`): two belly doors hinged outboard,
			# and each side bay's door hinged along its top.
			{"id": "main", "kind": "internal", "pivot": Vector3(0.0, -1.05, 0.6),
			 "door_span": 1.35, "door_len": 4.6, "door_angle": 95.0, "open_time": 1.1,
			 "skin": [[240.0, 270.0, 240.0], [270.0, 300.0, 300.0]], "well_top": -0.35,
			 "drag": 0.030,
			 "stations": [
				{"pos": Vector3(-0.62, -0.85, -0.9), "weapon": "aim120"},
				{"pos": Vector3(0.62, -0.85, -0.9), "weapon": "aim120"},
				{"pos": Vector3(-0.62, -0.85, 1.1), "weapon": "aim120"},
				{"pos": Vector3(0.62, -0.85, 1.1), "weapon": "aim120"},
			]},
			{"id": "left_side", "kind": "internal", "pivot": Vector3(-1.55, -0.35, -1.4),
			 "door_span": 0.75, "door_len": 3.2, "door_angle": 100.0, "open_time": 0.7, "door_kind": "cheek",
			 "skin": [[195.0, 225.0, 195.0]], "well_top": 0.05,
			 "drag": 0.012, "side": -1,
			 "stations": [{"pos": Vector3(-1.85, -0.45, -1.4), "weapon": "aim9"}]},
			{"id": "right_side", "kind": "internal", "pivot": Vector3(1.55, -0.35, -1.4),
			 "door_span": 0.75, "door_len": 3.2, "door_angle": 100.0, "open_time": 0.7, "door_kind": "cheek",
			 "skin": [[315.0, 345.0, 345.0]], "well_top": 0.05,
			 "drag": 0.012, "side": 1,
			 "stations": [{"pos": Vector3(1.85, -0.45, -1.4), "weapon": "aim9"}]},
		],
		"shape": {
			# radar-absorbent grey: darker than a painted fighter
			"paint": Color(0.30, 0.32, 0.35), "dark": Color(0.13, 0.14, 0.16),
			"glass": Color(0.58, 0.47, 0.20),
			# its coating is far heavier than the others': dark smoke and gold
			"glass_dark": 1.0,
			"sections": [
				[-9.4, 0.16, 0.14, 0.10, 2.0],
				[-8.2, 0.60, 0.34, 0.02, 1.7],
				[-6.6, 1.15, 0.62, -0.02, 1.5],
				[-4.6, 1.75, 0.86, -0.05, 1.4],
				[-2.4, 2.35, 1.02, -0.10, 1.5],
				[0.0, 2.55, 1.05, -0.12, 1.6],
				[2.6, 2.45, 1.00, -0.10, 1.7],
				[5.2, 2.20, 0.88, -0.05, 1.9],
				[7.0, 1.90, 0.72, 0.0, 2.0],
				[8.2, 1.70, 0.60, 0.0, 2.2],
			],
			"wing": {"poly": [Vector2(1.55, -3.7), Vector2(6.8, 2.35), Vector2(6.8, 3.95), Vector2(1.55, 5.25)],
					 "y": -0.18, "t_root": 0.34, "t_tip": 0.09},
			"stab": {"poly": [Vector2(1.85, 4.25), Vector2(5.7, 6.95), Vector2(5.7, 8.30), Vector2(1.85, 8.85)],
					 "y": -0.10, "t_root": 0.22, "t_tip": 0.07},
			"fins": [{"x": 1.52, "cant": 27.0, "poly": [Vector2(2.30, 0.70), Vector2(5.00, 3.45), Vector2(7.00, 3.45), Vector2(7.80, 0.80)],
					  "t": 0.16}],
			"canopy": {"z0": -6.9, "z1": -3.0, "w": 0.62, "h": 0.52, "y": 0.72},
			"intakes": [],
			"inlets": {"z": -5.25, "end": -1.7, "top": 0.28, "bot": -0.72, "out": Vector2(2.28, 1.96), "in": 0.95, "rake": Vector2(0.70, 0.45), "round": 0.04, "gap": 0.09},
			"nozzles": [Vector3(-0.98, 0.0, 8.05), Vector3(0.98, 0.0, 8.05)],
			"nozzle_kind": "rect",
		},
	}

## The flat tail between the two nozzles, to an edge behind them.
static func details(root: Node3D, _out: Dictionary, mats: Dictionary) -> void:
	var st := MeshKit.begin()
	MeshKit.loft(st, [MeshKit.ring(0.40, 0.44, 0.0, 7.4, 3.0, 20), MeshKit.ring(0.36, 0.36, 0.0, 8.1, 3.0, 20),
		MeshKit.ring(0.27, 0.16, 0.0, 8.8, 2.6, 20), MeshKit.ring(0.12, 0.03, 0.0, 9.25, 2.2, 20)], Vector3(0, 0, 8.2), false, true, false, Callable(), true)
	root.add_child(MeshKit.mi(MeshKit.finish(st, mats["paint"]), "TailBeam"))
