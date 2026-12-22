extends RefCounted
## F-15E Strike Eagle: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

# ------------------------------------------------------------------ F-15

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "F-15E Strike Eagle",
		"role": "Heavy multirole",
		"blurb": "Two enormous engines and a wing the size of a barn door. It bleeds\nenergy slowly and climbs like a rocket, but it turns like the heavy\njet it is and carries everything on the outside.",
		"mass": 14400.0,
		"inertia": Vector3(240000.0, 270000.0, 36000.0),
		"wing_area": 56.5, "span": 13.05, "aspect": 3.0,
		"cl_alpha": 3.5, "cl_max_aoa": deg_to_rad(24.0), "cd0": 0.0176, "oswald": 0.79,
		"thrust_mil": 158000.0, "thrust_ab": 258000.0, "spool": 1.6,
		"pitch_torque": 1170000.0, "roll_torque": 227500.0, "yaw_torque": 300000.0,
		"pitch_damp": 986000.0, "roll_damp": 110000.0, "yaw_damp": 760000.0,
		"pitch_stab": 500000.0, "yaw_stab": 700000.0,
		"max_pitch_rate": 0.72, "max_roll_rate": 3.5,
		"tvc": 0.00, "tvc_pitch": 0.0, "tvc_yaw": 0.0,
		"fuel": 5950.0, "sfc_mil": 0.62, "sfc_ab": 2.4,
		"vne": 910.0, "g_limit": 9.0,
		"stealth": 1.25,
		"gun": {"rounds": 510, "rpm": 6000, "muzzle": 1030.0, "damage": 9.0,
				"pos": Vector3(2.4, 0.25, -0.6)},
		"gear": [
			{"pos": Vector3(0.0, -1.92, -4.6), "r": 0.38, "steer": true, "brake": false, "len": 1.05},
			{"pos": Vector3(-1.6, -1.86, 0.65), "r": 0.52, "steer": false, "brake": true, "len": 1.00},
			{"pos": Vector3(1.6, -1.86, 0.65), "r": 0.52, "steer": false, "brake": true, "len": 1.00},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-3.6, -0.45, 0.6), "weapon": "aim9"},
				{"pos": Vector3(3.6, -0.45, 0.6), "weapon": "aim9"},
				{"pos": Vector3(-1.95, -0.95, -0.4), "weapon": "aim120"},
				{"pos": Vector3(1.95, -0.95, -0.4), "weapon": "aim120"},
				{"pos": Vector3(-2.55, -0.8, 1.4), "weapon": "b61"},
				{"pos": Vector3(2.55, -0.8, 1.4), "weapon": "gbu32"},
			]},
		],
		"shape": {
			"paint": Color(0.34, 0.36, 0.40), "dark": Color(0.14, 0.15, 0.17),
			"glass": Color(0.57, 0.46, 0.19),
			"sections": [
				[-9.6, 0.18, 0.16, 0.08, 2.0],
				[-8.4, 0.70, 0.55, 0.02, 2.2],
				[-6.8, 1.10, 0.85, -0.02, 2.3],
				[-4.6, 1.55, 1.05, -0.08, 2.4],
				[-2.0, 2.25, 1.10, -0.14, 2.6],
				[0.6, 2.45, 1.08, -0.14, 2.8],
				[3.2, 2.45, 1.02, -0.10, 2.9],
				[6.0, 2.40, 0.95, -0.05, 2.9],
				[7.8, 2.30, 0.85, 0.0, 2.9],
			],
			"wing": {"poly": [Vector2(1.9, -2.6), Vector2(6.5, 2.2), Vector2(6.5, 3.4), Vector2(1.9, 4.0)],
					 "y": 0.30, "t_root": 0.34, "t_tip": 0.09},
			"stab": {"poly": [Vector2(2.2, 4.6), Vector2(6.3, 7.0), Vector2(6.3, 8.2), Vector2(2.2, 8.0)],
					 "y": 0.02, "t_root": 0.20, "t_tip": 0.07},
			"fins": [{"x": 1.35, "cant": 4.0, "poly": [Vector2(3.2, 0.9), Vector2(5.9, 4.3), Vector2(7.4, 4.3), Vector2(7.6, 1.0)],
					  "t": 0.16}],
			"canopy": {"z0": -7.5, "z1": -2.8, "w": 0.66, "h": 0.50, "y": 0.86},
			"intakes": [],
			"inlets": {"z": -5.85, "end": -1.4, "top": 0.50, "bot": -0.95, "out": Vector2(2.12, 2.12), "in": 1.10, "rake": Vector2(0.95, 0.0), "round": 0.04, "gap": 0.10},
			"nozzles": [Vector3(-1.25, -0.05, 8.0), Vector3(1.25, -0.05, 8.0)],
			"nozzle_kind": "round",
		},
	}
