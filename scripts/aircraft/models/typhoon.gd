extends RefCounted
## Eurofighter Typhoon: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "uk",
		"name": "Eurofighter Typhoon",
		"role": "Air defence",
		"blurb": "Delta and canards, no bays and no apologies. Enormous instantaneous turn and\na climb rate that embarrasses heavier jets.",
		"mass": 11000.0,
		"inertia": Vector3(102000.0, 114000.0, 17000.0),
		"wing_area": 51.2, "span": 10.95, "aspect": 2.34,
		"cl_alpha": 3.9, "cl_max_aoa": deg_to_rad(30.0), "cd0": 0.0168, "oswald": 0.8,
		"thrust_mil": 120000.0, "thrust_ab": 180000.0, "spool": 1.4,
		"pitch_torque": 686400.0, "roll_torque": 195000.0, "yaw_torque": 150000.0,
		"pitch_damp": 450500.0, "roll_damp": 55000.0, "yaw_damp": 320000.0,
		"pitch_stab": 235000.0, "yaw_stab": 330000.0,
		"max_pitch_rate": 1.0, "max_roll_rate": 5.2,
		"tvc": 0.00, "tvc_pitch": 0.0, "tvc_yaw": 0.0,
		"fuel": 4000.0, "sfc_mil": 0.62, "sfc_ab": 2.2,
		"vne": 884.0, "g_limit": 9.0,
		"stealth": 1.1,
		"gun": {"rounds": 150, "rpm": 1700, "muzzle": 1030, "damage": 10.0,
				"pos": Vector3(0.85, 0.30, -1.6)},
		"gear": [
			{"pos": Vector3(0.0, -1.66, -4.0), "r": 0.34, "steer": true, "brake": false, "len": 0.88, "aft": true},
			{"pos": Vector3(-1.45, -1.58, 0.55), "r": 0.44, "steer": false, "brake": true, "len": 0.8},
			{"pos": Vector3(1.45, -1.58, 0.55), "r": 0.44, "steer": false, "brake": true, "len": 0.8},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-4.9, -0.10, 0.5), "weapon": "aim9", "tip": true},
				{"pos": Vector3(4.9, -0.10, 0.5), "weapon": "aim9", "tip": true},
				{"pos": Vector3(-2.9, -0.60, 0.6), "weapon": "aim120"},
				{"pos": Vector3(2.9, -0.60, 0.6), "weapon": "aim120"},
				{"pos": Vector3(-1.7, -0.85, 1.1), "weapon": "gbu32"},
				{"pos": Vector3(1.7, -0.85, 1.1), "weapon": "gbu32"},
			]},
		],
		"shape": {
			"paint": Color(0.36, 0.39, 0.43), "dark": Color(0.15, 0.16, 0.18),
			"glass": Color(0.53, 0.44, 0.19),
			"sections": [
				[-8.0, 0.16, 0.14, 0.08, 2.0],
				[-6.8, 0.58, 0.4, 0.02, 2.1],
				[-5.2, 1.0, 0.66, -0.04, 2.2],
				[-3.0, 1.45, 0.86, -0.1, 2.3],
				[-0.8, 1.75, 0.94, -0.14, 2.4],
				[1.6, 1.8, 0.92, -0.12, 2.4],
				[3.8, 1.65, 0.84, -0.08, 2.3],
				[5.6, 1.4, 0.72, -0.02, 2.2],
				[6.9, 1.15, 0.58, 0.0, 2.1],
			],
			"wing": {"poly": [Vector2(1.2, -3.4), Vector2(5.45, 2.2), Vector2(5.45, 3.2), Vector2(1.2, 3.8)],
				 "y": -0.10, "t_root": 0.30, "t_tip": 0.08},
			"stab": {"poly": [Vector2(1.3, 3.6), Vector2(2.3, 4.2), Vector2(2.3, 4.8), Vector2(1.3, 5.0)],
				 "y": -0.06, "t_root": 0.10, "t_tip": 0.05},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(2.8, 0.75), Vector2(5.0, 3.5), Vector2(6.1, 3.5), Vector2(6.7, 0.85)], "t": 0.17}],
			"canopy": {"z0": -6.0, "z1": -2.6, "w": 0.60, "h": 0.52, "y": 0.74},
			"intakes": [],
			"scoop": {"z": -4.82, "w": 0.98, "d": 0.58, "end": 4.2, "split": true},
			"nozzles": [Vector3(-0.72, -0.05, 7.0), Vector3(0.72, -0.05, 7.0)],
			"nozzle_kind": "round",
			"canard": {"poly": [Vector2(1.0, -4.9), Vector2(2.9, -4.0), Vector2(2.9, -3.3), Vector2(1.0, -3.0)], "y": 0.24, "t_root": 0.14, "t_tip": 0.06},
		},
	}
