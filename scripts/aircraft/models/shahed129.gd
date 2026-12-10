extends RefCounted
## Shahed-129: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "iran",
		"name": "Shahed-129",
		"role": "Reconnaissance / strike drone",
		"blurb": "Smaller, slower and cheaper than the others, with a twin boom tail\nand two light rails. It gets where it is going eventually and it does not\nmind waiting.",
		"mass": 1180.0,
		"inertia": Vector3(11000.0, 12800.0, 3800.0),
		"wing_area": 14.6, "span": 16.0, "aspect": 17.5,
		"cl_alpha": 5.7, "cl_max_aoa": deg_to_rad(15.0), "cd0": 0.030, "oswald": 0.87,
		"flap_cl": 0.70,
		"thrust_mil": 3600.0, "thrust_ab": 3600.0, "spool": 3.4,
		"pitch_torque": 232000.0, "roll_torque": 16000.0, "yaw_torque": 19000.0,
		"pitch_damp": 55000.0, "roll_damp": 19000.0, "yaw_damp": 46000.0,
		"pitch_stab": 25000.0, "yaw_stab": 39000.0,
		"max_pitch_rate": 0.28, "max_roll_rate": 1.00,
		"tvc": 0.0,
		"fuel": 900.0, "sfc_mil": 0.26, "sfc_ab": 0.26,
		"vne": 110.0, "g_limit": 3.0,
		"stealth": 2.4,
		"gear": [
			{"pos": Vector3(0.0, -1.02, -2.3), "r": 0.20, "steer": true, "brake": false, "len": 0.60},
			{"pos": Vector3(-0.86, -1.00, 0.15), "r": 0.23, "steer": false, "brake": true, "len": 0.58},
			{"pos": Vector3(0.86, -1.00, 0.15), "r": 0.23, "steer": false, "brake": true, "len": 0.58},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-2.6, -0.62, 0.4), "weapon": "agm65"},
				{"pos": Vector3(2.6, -0.62, 0.4), "weapon": "agm65"},
			]},
		],
		"canopy_opens": false,
		"unmanned": true,
		"shape": {
			"paint": Color(0.72, 0.72, 0.68), "dark": Color(0.18, 0.19, 0.19),
			"glass": Color(0.22, 0.24, 0.26),
			"sections": [
				[-4.4, 0.36, 0.38, 0.10, 2.6],
				[-3.4, 0.52, 0.54, 0.02, 2.8],
				[-1.8, 0.54, 0.58, -0.02, 2.8],
				[0.4, 0.48, 0.52, -0.02, 2.8],
				[2.2, 0.36, 0.40, 0.02, 2.6],
				[3.8, 0.22, 0.26, 0.08, 2.4],
				[4.5, 0.15, 0.17, 0.10, 2.2],
			],
			"wing": {"poly": [Vector2(0.48, -0.9), Vector2(8.0, -0.2), Vector2(8.0, 0.7), Vector2(0.48, 1.3)],
					 "y": 0.38, "t_root": 0.18, "t_tip": 0.06},
			"stab": {"elevator": true, "poly": [Vector2(0.4, 3.6), Vector2(2.0, 3.7), Vector2(2.0, 4.3), Vector2(0.4, 4.4)],
					 "y": 0.30, "t_root": 0.10, "t_tip": 0.05},
			# twin booms, so a fin each side well outboard
			"fins": [{"x": 1.95, "cant": 0.0, "poly": [Vector2(3.2, 0.32), Vector2(3.9, 1.5), Vector2(4.5, 1.5), Vector2(4.5, 0.36)], "t": 0.10}],
			"canopy": {"z0": -4.0, "z1": -2.8, "w": 0.30, "h": 0.20, "y": 0.40},
			"sensor": {"pos": Vector3(0.0, -0.74, -3.4), "r": 0.26},
			"intakes": [],
			"nozzles": [],
			"nozzle_kind": "round",
			"props": [{"pos": Vector3(0.0, 0.10, 4.85), "r": 0.72, "pusher": true}],
		},
	}
