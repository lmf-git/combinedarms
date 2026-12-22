extends RefCounted
## Dassault Rafale C: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "france",
		"name": "Dassault Rafale C",
		"role": "Omnirole",
		"blurb": "Small, tidy and carries far more than it looks like it should. Close coupled\ncanards give it very sharp nose authority when slow.",
		"mass": 10300.0,
		"inertia": Vector3(94000.0, 106000.0, 15800.0),
		"wing_area": 45.7, "span": 10.9, "aspect": 2.6,
		"cl_alpha": 3.8, "cl_max_aoa": deg_to_rad(29.0), "cd0": 0.0176, "oswald": 0.79,
		"thrust_mil": 100000.0, "thrust_ab": 150000.0, "spool": 1.4,
		"pitch_torque": 624000.0, "roll_torque": 185250.0, "yaw_torque": 145000.0,
		"pitch_damp": 425000.0, "roll_damp": 52000.0, "yaw_damp": 305000.0,
		"pitch_stab": 215000.0, "yaw_stab": 315000.0,
		"max_pitch_rate": 0.98, "max_roll_rate": 5.0,
		"tvc": 0.00, "tvc_pitch": 0.0, "tvc_yaw": 0.0,
		"fuel": 4700.0, "sfc_mil": 0.64, "sfc_ab": 2.2,
		"vne": 858.0, "g_limit": 9.0,
		"stealth": 1.05,
		"gun": {"rounds": 125, "rpm": 2500, "muzzle": 1025, "damage": 10.0,
				"pos": Vector3(0.80, 0.25, -1.5)},
		"gear": [
			{"pos": Vector3(0.0, -1.62, -3.9), "r": 0.32, "steer": true, "brake": false, "len": 0.86},
			{"pos": Vector3(-1.4, -1.56, 0.52), "r": 0.44, "steer": false, "brake": true, "len": 0.8},
			{"pos": Vector3(1.4, -1.56, 0.52), "r": 0.44, "steer": false, "brake": true, "len": 0.8},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-4.85, -0.10, 0.5), "weapon": "aim9", "tip": true},
				{"pos": Vector3(4.85, -0.10, 0.5), "weapon": "aim9", "tip": true},
				{"pos": Vector3(-2.8, -0.58, 0.6), "weapon": "aim120"},
				{"pos": Vector3(2.8, -0.58, 0.6), "weapon": "aim120"},
				{"pos": Vector3(-1.6, -0.82, 1.1), "weapon": "gbu32"},
				{"pos": Vector3(1.6, -0.82, 1.1), "weapon": "gbu32"},
			]},
		],
		"shape": {
			"paint": Color(0.40, 0.43, 0.46), "dark": Color(0.16, 0.17, 0.18),
			"glass": Color(0.52, 0.44, 0.19),
			"sections": [
				[-7.8, 0.16, 0.14, 0.08, 2.0],
				[-6.6, 0.56, 0.38, 0.02, 2.1],
				[-5.0, 0.98, 0.64, -0.04, 2.2],
				[-2.8, 1.42, 0.84, -0.1, 2.3],
				[-0.6, 1.72, 0.92, -0.14, 2.4],
				[1.6, 1.76, 0.9, -0.12, 2.4],
				[3.6, 1.6, 0.82, -0.08, 2.3],
				[5.2, 1.35, 0.7, -0.02, 2.2],
				[6.6, 1.1, 0.56, 0.0, 2.1],
			],
			"wing": {"poly": [Vector2(1.2, -3.2), Vector2(5.4, 2.0), Vector2(5.4, 3.0), Vector2(1.2, 3.6)],
				 "y": -0.10, "t_root": 0.30, "t_tip": 0.08},
			"stab": {"poly": [Vector2(1.25, 3.4), Vector2(2.1, 3.9), Vector2(2.1, 4.4), Vector2(1.25, 4.6)],
				 "y": -0.06, "t_root": 0.10, "t_tip": 0.05},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(2.6, 0.75), Vector2(4.6, 3.2), Vector2(5.7, 3.2), Vector2(6.3, 0.85)], "t": 0.16}],
			"canopy": {"z0": -5.8, "z1": -2.4, "w": 0.58, "h": 0.52, "y": 0.72},
			"intakes": [],
			"inlets": {"z": -4.45, "end": -0.7, "top": -0.02, "bot": -0.92, "out": Vector2(1.62, 1.42), "in": 0.55, "rake": Vector2(0.30, 0.15), "round": 0.26, "gap": 0.07},
			"nozzles": [Vector3(-0.62, -0.05, 6.7), Vector3(0.62, -0.05, 6.7)],
			"nozzle_kind": "round",
			"canard": {"poly": [Vector2(1.0, -4.6), Vector2(2.7, -3.9), Vector2(2.7, -3.2), Vector2(1.0, -2.9)], "y": 0.22, "t_root": 0.13, "t_tip": 0.06},
		},
	}
