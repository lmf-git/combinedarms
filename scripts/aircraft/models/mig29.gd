extends RefCounted
## MiG-29 Fulcrum: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "iran",
		"name": "MiG-29 Fulcrum",
		"role": "Frontline fighter",
		"blurb": "Short legged and simple, but light on the controls and quick to point.\nFlown here in Iranian markings.",
		"mass": 11000.0,
		"inertia": Vector3(96000.0, 108000.0, 16500.0),
		"wing_area": 38.0, "span": 11.4, "aspect": 3.42,
		"cl_alpha": 3.6, "cl_max_aoa": deg_to_rad(28.0), "cd0": 0.0192, "oswald": 0.78,
		"thrust_mil": 100000.0, "thrust_ab": 163000.0, "spool": 1.5,
		"pitch_torque": 592800.0, "roll_torque": 172250.0, "yaw_torque": 140000.0,
		"pitch_damp": 408000.0, "roll_damp": 52000.0, "yaw_damp": 300000.0,
		"pitch_stab": 205000.0, "yaw_stab": 300000.0,
		"max_pitch_rate": 0.9, "max_roll_rate": 4.8,
		"tvc": 0.00, "tvc_pitch": 0.0, "tvc_yaw": 0.0,
		"fuel": 3500.0, "sfc_mil": 0.7, "sfc_ab": 2.4,
		"vne": 845.0, "g_limit": 9.0,
		"stealth": 1.3,
		"gun": {"rounds": 150, "rpm": 1500, "muzzle": 900, "damage": 12.0,
				"pos": Vector3(-0.9, 0.45, -2.1)},
		"gear": [
			{"pos": Vector3(0.0, -1.7, -4.2), "r": 0.34, "steer": true, "brake": false, "len": 0.9},
			{"pos": Vector3(-1.55, -1.62, 0.6), "r": 0.46, "steer": false, "brake": true, "len": 0.82},
			{"pos": Vector3(1.55, -1.62, 0.6), "r": 0.46, "steer": false, "brake": true, "len": 0.82},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-5.1, -0.10, 0.5), "weapon": "aim9", "tip": true},
				{"pos": Vector3(5.1, -0.10, 0.5), "weapon": "aim9", "tip": true},
				{"pos": Vector3(-3.1, -0.55, 0.4), "weapon": "aim120"},
				{"pos": Vector3(3.1, -0.55, 0.4), "weapon": "aim120"},
				{"pos": Vector3(-2.0, -0.80, 1.0), "weapon": "gbu32"},
				{"pos": Vector3(2.0, -0.80, 1.0), "weapon": "gbu32"},
			]},
		],
		"shape": {
			"paint": Color(0.44, 0.47, 0.44), "dark": Color(0.17, 0.18, 0.17),
			"glass": Color(0.54, 0.45, 0.19),
			"sections": [
				[-8.6, 0.16, 0.14, 0.1, 2.0],
				[-7.4, 0.62, 0.4, 0.02, 2.0],
				[-5.8, 1.05, 0.68, -0.04, 2.1],
				[-3.6, 1.55, 0.88, -0.1, 2.2],
				[-1.2, 2.05, 0.96, -0.14, 2.4],
				[1.2, 2.1, 0.94, -0.12, 2.4],
				[3.6, 1.95, 0.86, -0.08, 2.4],
				[5.8, 1.7, 0.76, -0.02, 2.3],
				[7.2, 1.45, 0.62, 0.0, 2.2],
			],
			"wing": {"poly": [Vector2(1.5, -2.8), Vector2(5.7, 1.6), Vector2(5.7, 2.8), Vector2(1.5, 4.0)],
				 "y": 0.06, "t_root": 0.28, "t_tip": 0.08},
			"stab": {"poly": [Vector2(1.6, 3.8), Vector2(4.4, 5.6), Vector2(4.4, 6.6), Vector2(1.6, 7.0)],
				 "y": -0.02, "t_root": 0.17, "t_tip": 0.06},
			"fins": [{"x": 1.45, "cant": 8.0, "poly": [Vector2(2.6, 0.8), Vector2(4.8, 3.3), Vector2(6.1, 3.3), Vector2(6.8, 0.9)], "t": 0.15}],
			"canopy": {"z0": -6.2, "z1": -2.8, "w": 0.62, "h": 0.48, "y": 0.80},
			"intakes": [],
			"inlets": {"z": -5.00, "end": 1.0, "top": -0.14, "bot": -1.18, "out": Vector2(1.98, 1.94), "in": 0.95, "rake": Vector2(0.80, 0.10), "round": 0.07, "gap": 0.08},
			"nozzles": [Vector3(-0.90, -0.05, 7.3), Vector3(0.90, -0.05, 7.3)],
			"nozzle_kind": "round",
		},
	}
