extends RefCounted
## J-20 Mighty Dragon: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "china",
		"name": "J-20 Mighty Dragon",
		"role": "Long range stealth",
		"blurb": "Canards up front, bays underneath and a lot of fuselage in between. Built to\nreach a long way out rather than knife fight.",
		"mass": 17000.0,
		"inertia": Vector3(280000.0, 315000.0, 44000.0),
		"wing_area": 73.0, "span": 13.0, "aspect": 2.32,
		"cl_alpha": 3.3, "cl_max_aoa": deg_to_rad(28.0), "cd0": 0.0168, "oswald": 0.77,
		"thrust_mil": 196000.0, "thrust_ab": 294000.0, "spool": 1.6,
		"pitch_torque": 1326000.0, "roll_torque": 260000.0, "yaw_torque": 320000.0,
		"pitch_damp": 1054000.0, "roll_damp": 116000.0, "yaw_damp": 800000.0,
		"pitch_stab": 530000.0, "yaw_stab": 750000.0,
		"max_pitch_rate": 0.82, "max_roll_rate": 3.7,
		"tvc": 0.10, "tvc_pitch": 10.0, "tvc_yaw": 0.0,
		"fuel": 11000.0, "sfc_mil": 0.56, "sfc_ab": 2.1,
		"vne": 910.0, "g_limit": 8.5,
		"stealth": 0.2,
		"gun": {"rounds": 0, "rpm": 1500, "muzzle": 900, "damage": 12.0,
				"pos": Vector3(0.0, 0.0, 0.0)},
		"gear": [
			{"pos": Vector3(0.0, -1.96, -6.4), "r": 0.4, "steer": true, "brake": false, "len": 1.08},
			{"pos": Vector3(-2.3, -1.88, 0.75), "r": 0.52, "steer": false, "brake": true, "len": 1.0},
			{"pos": Vector3(2.3, -1.88, 0.75), "r": 0.52, "steer": false, "brake": true, "len": 1.0},
		],
		"bays": [
			{"id": "main", "kind": "internal", "pivot": Vector3(0.0, -1.12, 0.6),
			 "door_span": 1.4, "door_len": 5.4, "door_angle": 62.0, "open_time": 1.2,
			 "drag": 0.03,
			 "stations": [
				{"pos": Vector3(-0.66, -0.92, -1.2), "weapon": "aim120"},
				{"pos": Vector3(0.66, -0.92, -1.2), "weapon": "aim120"},
				{"pos": Vector3(-0.66, -0.92, 1.4), "weapon": "aim120"},
				{"pos": Vector3(0.66, -0.92, 1.4), "weapon": "aim120"},
			]},
			{"id": "left_side", "kind": "internal", "pivot": Vector3(-1.65, -0.35, -2.0),
			 "door_span": 0.78, "door_len": 3.2, "door_angle": 78.0, "open_time": 0.7,
			 "drag": 0.012, "side": -1, "door_kind": "cheek",
			 "stations": [
				{"pos": Vector3(-1.95, -0.45, -2.0), "weapon": "aim9"},
			]},
			{"id": "right_side", "kind": "internal", "pivot": Vector3(1.65, -0.35, -2.0),
			 "door_span": 0.78, "door_len": 3.2, "door_angle": 78.0, "open_time": 0.7,
			 "drag": 0.012, "side": 1, "door_kind": "cheek",
			 "stations": [
				{"pos": Vector3(1.95, -0.45, -2.0), "weapon": "aim9"},
			]},
		],
		"shape": {
			"paint": Color(0.26, 0.29, 0.32), "dark": Color(0.13, 0.14, 0.16),
			"glass": Color(0.50, 0.42, 0.18),
			"sections": [
				[-10.2, 0.17, 0.15, 0.1, 2.0],
				[-8.8, 0.62, 0.36, 0.02, 1.7],
				[-7.0, 1.15, 0.64, -0.02, 1.5],
				[-4.8, 1.75, 0.88, -0.06, 1.4],
				[-2.4, 2.35, 1.02, -0.12, 1.5],
				[0.2, 2.55, 1.06, -0.14, 1.6],
				[2.8, 2.45, 1.0, -0.1, 1.7],
				[5.6, 2.2, 0.88, -0.04, 1.9],
				[7.8, 1.95, 0.72, 0.0, 2.0],
				[9.2, 1.7, 0.58, 0.0, 2.1],
			],
			"wing": {"poly": [Vector2(1.6, -2.6), Vector2(6.5, 3.0), Vector2(6.5, 4.3), Vector2(1.6, 5.8)],
				 "y": -0.14, "t_root": 0.34, "t_tip": 0.09},
			"stab": {"poly": [Vector2(1.8, 5.0), Vector2(4.9, 7.2), Vector2(4.9, 8.4), Vector2(1.8, 9.0)],
				 "y": -0.08, "t_root": 0.20, "t_tip": 0.07},
			"fins": [{"x": 1.50, "cant": 22.0, "poly": [Vector2(4.4, 0.7), Vector2(6.4, 2.6), Vector2(7.6, 2.6), Vector2(8.4, 0.8)], "t": 0.15}],
			"canopy": {"z0": -7.6, "z1": -3.6, "w": 0.62, "h": 0.52, "y": 0.74},
			"intakes": [],
			"inlets": {"z": -6.35, "end": -2.6, "top": 0.05, "bot": -0.80, "out": Vector2(2.22, 1.92), "in": 0.90, "rake": Vector2(0.60, 0.40), "round": 0.05, "bump": 0.16},
			"nozzles": [Vector3(-1.05, -0.05, 9.3), Vector3(1.05, -0.05, 9.3)],
			"nozzle_kind": "round",
			"canard": {"poly": [Vector2(1.5, -5.6), Vector2(4.2, -3.9), Vector2(4.2, -3.0), Vector2(1.5, -2.6)], "y": 0.16, "t_root": 0.16, "t_tip": 0.06},
		},
	}
