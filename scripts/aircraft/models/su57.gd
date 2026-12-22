extends RefCounted
## Su-57 Felon: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "russia",
		"name": "Su-57 Felon",
		"role": "Air superiority / stealth",
		"blurb": "Big, vectored and hard to point at. Internal bays like the Raptor but with\nmore wing, trading some stealth for raw turn.",
		"mass": 18500.0,
		"inertia": Vector3(268000.0, 300000.0, 46000.0),
		"wing_area": 78.8, "span": 14.1, "aspect": 2.52,
		"cl_alpha": 3.5, "cl_max_aoa": deg_to_rad(30.0), "cd0": 0.0176, "oswald": 0.79,
		"thrust_mil": 196000.0, "thrust_ab": 294000.0, "spool": 1.5,
		"pitch_torque": 1388400.0, "roll_torque": 286000.0, "yaw_torque": 330000.0,
		"pitch_damp": 1088000.0, "roll_damp": 120000.0, "yaw_damp": 820000.0,
		"pitch_stab": 540000.0, "yaw_stab": 760000.0,
		"max_pitch_rate": 0.9, "max_roll_rate": 4.0,
		"tvc": 0.42, "tvc_pitch": 16.0, "tvc_yaw": 16.0,
		"fuel": 10300.0, "sfc_mil": 0.58, "sfc_ab": 2.2,
		"vne": 910.0, "g_limit": 9.0,
		"stealth": 0.22,
		"gun": {"rounds": 150, "rpm": 1800, "muzzle": 900, "damage": 12.0,
				"pos": Vector3(0.95, 0.4, -1.4)},
		"gear": [
			{"pos": Vector3(0.0, -1.96, -5.8), "r": 0.4, "steer": true, "brake": false, "len": 1.1},
			{"pos": Vector3(-2.55, -1.88, 0.7), "r": 0.54, "steer": false, "brake": true, "len": 1.0},
			{"pos": Vector3(2.55, -1.88, 0.7), "r": 0.54, "steer": false, "brake": true, "len": 1.0},
		],
		"bays": [
			{"id": "main", "kind": "internal", "pivot": Vector3(0.0, -1.10, 0.4),
			 "door_span": 1.45, "door_len": 5.0, "door_angle": 62.0, "open_time": 1.1,
			 "drag": 0.03,
			 "stations": [
				{"pos": Vector3(-0.68, -0.9, -1.1), "weapon": "aim120"},
				{"pos": Vector3(0.68, -0.9, -1.1), "weapon": "aim120"},
				{"pos": Vector3(-0.68, -0.9, 1.2), "weapon": "aim120"},
				{"pos": Vector3(0.68, -0.9, 1.2), "weapon": "gbu32"},
			]},
			{"id": "left_side", "kind": "internal", "pivot": Vector3(-1.70, -0.35, -1.6),
			 "door_span": 0.8, "door_len": 3.4, "door_angle": 78.0, "open_time": 0.7,
			 "drag": 0.012, "side": -1, "door_kind": "cheek",
			 "stations": [
				{"pos": Vector3(-2.00, -0.45, -1.6), "weapon": "aim9"},
			]},
			{"id": "right_side", "kind": "internal", "pivot": Vector3(1.70, -0.35, -1.6),
			 "door_span": 0.8, "door_len": 3.4, "door_angle": 78.0, "open_time": 0.7,
			 "drag": 0.012, "side": 1, "door_kind": "cheek",
			 "stations": [
				{"pos": Vector3(2.00, -0.45, -1.6), "weapon": "aim9"},
			]},
		],
		"shape": {
			"paint": Color(0.34, 0.39, 0.37), "dark": Color(0.15, 0.17, 0.16),
			"glass": Color(0.55, 0.46, 0.20),
			"sections": [
				[-10.0, 0.18, 0.15, 0.1, 2.0],
				[-8.6, 0.66, 0.38, 0.02, 1.8],
				[-6.8, 1.25, 0.68, -0.02, 1.6],
				[-4.6, 1.9, 0.92, -0.06, 1.5],
				[-2.2, 2.6, 1.08, -0.12, 1.6],
				[0.4, 2.75, 1.1, -0.14, 1.7],
				[3.0, 2.65, 1.02, -0.1, 1.8],
				[5.8, 2.35, 0.9, -0.04, 2.0],
				[7.8, 2.05, 0.75, 0.0, 2.1],
				[9.0, 1.85, 0.62, 0.0, 2.2],
			],
			"wing": {"poly": [Vector2(1.7, -3.4), Vector2(7.05, 2.6), Vector2(7.05, 4.2), Vector2(1.7, 5.6)],
				 "y": -0.16, "t_root": 0.36, "t_tip": 0.10},
			"stab": {"poly": [Vector2(1.9, 4.6), Vector2(5.9, 7.2), Vector2(5.9, 8.6), Vector2(1.9, 9.2)],
				 "y": -0.10, "t_root": 0.22, "t_tip": 0.07},
			"fins": [{"x": 1.62, "cant": 26.0, "poly": [Vector2(2.6, 0.7), Vector2(5.2, 3.2), Vector2(7.0, 3.2), Vector2(7.9, 0.8)], "t": 0.16}],
			"canopy": {"z0": -7.4, "z1": -3.2, "w": 0.64, "h": 0.52, "y": 0.76},
			"intakes": [],
			"inlets": {"z": -5.95, "end": -2.0, "top": 0.18, "bot": -0.82, "out": Vector2(2.28, 2.10), "in": 1.10, "rake": Vector2(0.90, 0.35), "round": 0.05, "gap": 0.09},
			"nozzles": [Vector3(-1.15, -0.05, 9.1), Vector3(1.15, -0.05, 9.1)],
			"nozzle_kind": "round",
			"canard": {"poly": [Vector2(1.5, -4.6), Vector2(3.6, -3.1), Vector2(3.6, -2.4), Vector2(1.5, -2.2)], "y": 0.10, "t_root": 0.14, "t_tip": 0.06},
		},
	}
