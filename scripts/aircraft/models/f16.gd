extends RefCounted
## F-16C Viper: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

# ------------------------------------------------------------------ F-16

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "F-16C Viper",
		"role": "Lightweight multirole",
		"blurb": "Light, twitchy and fast to roll. No bays — everything hangs off\nthe pylons, so it is draggier and lights up on radar, but it will\nout-roll anything else on the ramp.",
		"mass": 8570.0,
		"inertia": Vector3(78000.0, 88000.0, 13500.0),
		"wing_area": 27.9, "span": 9.96, "aspect": 3.2,
		"cl_alpha": 3.85, "cl_max_aoa": deg_to_rad(25.0), "cd0": 0.0168, "oswald": 0.80,
		"thrust_mil": 76000.0, "thrust_ab": 129000.0, "spool": 1.5,
		"pitch_torque": 483600.0, "roll_torque": 156000.0, "yaw_torque": 110000.0,
		"pitch_damp": 331500.0, "roll_damp": 45000.0, "yaw_damp": 260000.0,
		"pitch_stab": 165000.0, "yaw_stab": 250000.0,
		"max_pitch_rate": 0.95, "max_roll_rate": 5.6,
		"tvc": 0.00, "tvc_pitch": 0.0, "tvc_yaw": 0.0,
		"fuel": 3200.0, "sfc_mil": 0.68, "sfc_ab": 2.3,
		"vne": 832.0, "g_limit": 9.0,
		"stealth": 1.0,
		"gun": {"rounds": 511, "rpm": 6000, "muzzle": 1030.0, "damage": 9.0,
				"pos": Vector3(-0.55, 0.55, -1.9)},
		"gear": [
			{"pos": Vector3(0.0, -1.62, -3.4), "r": 0.34, "steer": true, "brake": false, "len": 0.85},
			{"pos": Vector3(-1.35, -1.56, 0.55), "r": 0.44, "steer": false, "brake": true, "len": 0.80},
			{"pos": Vector3(1.35, -1.56, 0.55), "r": 0.44, "steer": false, "brake": true, "len": 0.80},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-4.85, -0.05, 0.4), "weapon": "aim9", "tip": true},
				{"pos": Vector3(4.85, -0.05, 0.4), "weapon": "aim9", "tip": true},
				{"pos": Vector3(-3.15, -0.55, 1.0), "weapon": "aim120"},
				{"pos": Vector3(3.15, -0.55, 1.0), "weapon": "aim120"},
				{"pos": Vector3(-2.05, -0.72, 1.3), "weapon": "agm88"},
				{"pos": Vector3(2.05, -0.72, 1.3), "weapon": "agm84"},
			]},
		],
		"shape": {
			"paint": Color(0.52, 0.55, 0.59), "dark": Color(0.22, 0.24, 0.27),
			"glass": Color(0.60, 0.49, 0.21),
			"sections": [
				[-7.6, 0.14, 0.12, 0.10, 2.0],
				[-6.6, 0.55, 0.42, 0.05, 2.2],
				[-5.2, 0.86, 0.66, 0.0, 2.4],
				[-3.4, 1.02, 0.86, -0.10, 2.6],
				[-1.2, 1.10, 0.92, -0.14, 2.6],
				[1.2, 1.08, 0.90, -0.12, 2.5],
				[3.4, 1.00, 0.84, -0.08, 2.4],
				[5.4, 0.86, 0.74, -0.02, 2.3],
				[6.9, 0.72, 0.62, 0.0, 2.2],
			],
			"wing": {"poly": [Vector2(0.9, -5.0), Vector2(1.55, -1.4), Vector2(4.55, 2.2), Vector2(4.55, 3.3), Vector2(0.9, 3.5)],
					 "y": -0.28, "t_root": 0.26, "t_tip": 0.07},
			"stab": {"poly": [Vector2(0.9, 3.9), Vector2(3.35, 5.9), Vector2(3.35, 6.8), Vector2(0.9, 6.9)],
					 "y": -0.22, "t_root": 0.16, "t_tip": 0.06},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(2.5, 0.7), Vector2(4.9, 3.15), Vector2(6.0, 3.15), Vector2(6.7, 0.8)],
					  "t": 0.18}],
			"vents": [{"x": 1.0, "cant": 60.0, "poly": [Vector2(4.6, -0.9), Vector2(6.4, -2.0), Vector2(6.7, -0.85)], "t": 0.10}],
			"canopy": {"z0": -5.7, "z1": -1.9, "w": 0.60, "h": 0.48, "y": 0.70},
			"intakes": [{"pos": Vector3(0.0, -1.05, -3.3), "size": Vector3(1.5, 0.95, 3.2), "yaw": 0.0}],
			"nozzles": [Vector3(0.0, -0.05, 7.0)],
			"nozzle_kind": "round",
		},
	}
