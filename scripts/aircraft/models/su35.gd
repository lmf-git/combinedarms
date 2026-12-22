extends RefCounted
## Su-35S Flanker-E: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "russia",
		"name": "Su-35S Flanker-E",
		"role": "Heavy air superiority",
		"blurb": "Two vectoring nozzles on a very large wing. It will out-turn almost anything\nslow, and carries a wall of missiles, all of it outside.",
		"mass": 18400.0,
		"inertia": Vector3(250000.0, 282000.0, 42000.0),
		"wing_area": 62.0, "span": 15.3, "aspect": 3.78,
		"cl_alpha": 3.6, "cl_max_aoa": deg_to_rad(32.0), "cd0": 0.0184, "oswald": 0.8,
		"thrust_mil": 172000.0, "thrust_ab": 284000.0, "spool": 1.5,
		"pitch_torque": 1216800.0, "roll_torque": 273000.0, "yaw_torque": 320000.0,
		"pitch_damp": 952000.0, "roll_damp": 112000.0, "yaw_damp": 780000.0,
		"pitch_stab": 470000.0, "yaw_stab": 700000.0,
		"max_pitch_rate": 0.95, "max_roll_rate": 3.9,
		"tvc": 0.40, "tvc_pitch": 15.0, "tvc_yaw": 15.0,
		"fuel": 11500.0, "sfc_mil": 0.6, "sfc_ab": 2.3,
		"vne": 910.0, "g_limit": 9.0,
		"stealth": 1.35,
		"gun": {"rounds": 150, "rpm": 1500, "muzzle": 900, "damage": 12.0,
				"pos": Vector3(1.15, 0.3, -1.9)},
		"gear": [
			{"pos": Vector3(0.0, -1.94, -6.2), "r": 0.4, "steer": true, "brake": false, "len": 1.1},
			{"pos": Vector3(-2.2, -1.9, 0.85), "r": 0.56, "steer": false, "brake": true, "len": 1.02},
			{"pos": Vector3(2.2, -1.9, 0.85), "r": 0.56, "steer": false, "brake": true, "len": 1.02},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-6.4, -0.10, 0.6), "weapon": "aim9", "tip": true},
				{"pos": Vector3(6.4, -0.10, 0.6), "weapon": "aim9", "tip": true},
				{"pos": Vector3(-3.9, -0.60, 0.2), "weapon": "aim120"},
				{"pos": Vector3(3.9, -0.60, 0.2), "weapon": "aim120"},
				{"pos": Vector3(-2.4, -0.95, 1.0), "weapon": "gbu32"},
				{"pos": Vector3(2.4, -0.95, 1.0), "weapon": "gbu32"},
			]},
		],
		"shape": {
			"paint": Color(0.38, 0.44, 0.45), "dark": Color(0.16, 0.18, 0.18),
			"glass": Color(0.52, 0.44, 0.19),
			"sections": [
				[-10.8, 0.18, 0.16, 0.1, 2.0],
				[-9.2, 0.7, 0.44, 0.02, 2.0],
				[-7.2, 1.3, 0.8, -0.04, 2.1],
				[-4.8, 1.95, 1.05, -0.1, 2.2],
				[-2.0, 2.7, 1.15, -0.16, 2.4],
				[0.8, 2.85, 1.15, -0.16, 2.5],
				[3.6, 2.75, 1.05, -0.12, 2.5],
				[6.4, 2.5, 0.95, -0.06, 2.5],
				[8.6, 2.2, 0.8, 0.0, 2.4],
				[9.8, 1.9, 0.65, 0.0, 2.3],
			],
			"wing": {"poly": [Vector2(1.9, -3.8), Vector2(7.65, 2.2), Vector2(7.65, 3.6), Vector2(1.9, 5.4)],
				 "y": 0.10, "t_root": 0.38, "t_tip": 0.10},
			"stab": {"poly": [Vector2(2.1, 5.2), Vector2(6.2, 7.4), Vector2(6.2, 8.7), Vector2(2.1, 9.4)],
				 "y": 0.02, "t_root": 0.22, "t_tip": 0.07},
			"fins": [{"x": 1.90, "cant": 8.0, "poly": [Vector2(3.4, 0.9), Vector2(6.0, 4.2), Vector2(7.6, 4.2), Vector2(8.4, 1.0)], "t": 0.17}],
			"canopy": {"z0": -8.0, "z1": -3.6, "w": 0.70, "h": 0.52, "y": 0.92},
			"intakes": [],
			"inlets": {"z": -6.20, "end": 1.5, "top": -0.12, "bot": -1.40, "out": Vector2(2.35, 2.32), "in": 1.15, "rake": Vector2(0.95, 0.10), "round": 0.07, "gap": 0.09},
			"nozzles": [Vector3(-1.05, -0.05, 9.9), Vector3(1.05, -0.05, 9.9)],
			"nozzle_kind": "round",
			"canard": {"poly": [Vector2(1.7, -5.4), Vector2(3.9, -4.0), Vector2(3.9, -3.2), Vector2(1.7, -2.9)], "y": 0.22, "t_root": 0.14, "t_tip": 0.06},
		},
	}
