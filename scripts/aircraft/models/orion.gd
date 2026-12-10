extends RefCounted
## Orion-E: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "russia",
		"name": "Orion-E",
		"role": "Reconnaissance / strike drone",
		"blurb": "Russia's answer to the same question. A long straight wing, a\npusher and four light stations; happiest a long way from anything that\ncan shoot back.",
		"mass": 1150.0,
		"inertia": Vector3(10800.0, 12500.0, 3700.0),
		"wing_area": 15.2, "span": 16.3, "aspect": 17.4,
		"cl_alpha": 5.7, "cl_max_aoa": deg_to_rad(15.0), "cd0": 0.029, "oswald": 0.88,
		"flap_cl": 0.70,
		"thrust_mil": 3800.0, "thrust_ab": 3800.0, "spool": 3.4,
		"pitch_torque": 240000.0, "roll_torque": 17000.0, "yaw_torque": 20000.0,
		"pitch_damp": 57000.0, "roll_damp": 20000.0, "yaw_damp": 48000.0,
		"pitch_stab": 26000.0, "yaw_stab": 40000.0,
		"max_pitch_rate": 0.28, "max_roll_rate": 1.00,
		"tvc": 0.0,
		"fuel": 950.0, "sfc_mil": 0.26, "sfc_ab": 0.26,
		"vne": 112.0, "g_limit": 3.0,
		"stealth": 2.4,
		"gear": [
			{"pos": Vector3(0.0, -1.04, -2.4), "r": 0.20, "steer": true, "brake": false, "len": 0.62},
			{"pos": Vector3(-0.88, -1.02, 0.15), "r": 0.23, "steer": false, "brake": true, "len": 0.60},
			{"pos": Vector3(0.88, -1.02, 0.15), "r": 0.23, "steer": false, "brake": true, "len": 0.60},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-2.7, -0.62, 0.4), "weapon": "agm65"},
				{"pos": Vector3(2.7, -0.62, 0.4), "weapon": "agm65"},
				{"pos": Vector3(-4.2, -0.58, 0.3), "weapon": "gbu32"},
				{"pos": Vector3(4.2, -0.58, 0.3), "weapon": "gbu32"},
			]},
		],
		"canopy_opens": false,
		"unmanned": true,
		"shape": {
			"paint": Color(0.76, 0.77, 0.75), "dark": Color(0.18, 0.19, 0.20),
			"glass": Color(0.22, 0.24, 0.26),
			"sections": [
				[-4.6, 0.38, 0.40, 0.10, 2.6],
				[-3.6, 0.54, 0.56, 0.02, 2.8],
				[-1.9, 0.56, 0.60, -0.02, 2.8],
				[0.5, 0.50, 0.54, -0.02, 2.8],
				[2.4, 0.38, 0.42, 0.02, 2.6],
				[4.0, 0.22, 0.26, 0.08, 2.4],
				[4.8, 0.15, 0.17, 0.10, 2.2],
			],
			"wing": {"poly": [Vector2(0.50, -0.95), Vector2(8.15, -0.25), Vector2(8.15, 0.65), Vector2(0.50, 1.35)],
					 "y": 0.40, "t_root": 0.18, "t_tip": 0.06},
			"fins": [{"x": 0.20, "cant": 42.0, "poly": [Vector2(3.5, 0.16), Vector2(4.35, 1.55), Vector2(4.7, 1.55), Vector2(4.8, 0.18)], "t": 0.09}],
			"canopy": {"z0": -4.2, "z1": -3.0, "w": 0.30, "h": 0.20, "y": 0.42},
			"sensor": {"pos": Vector3(0.0, -0.76, -3.6), "r": 0.26},
			"intakes": [],
			"nozzles": [],
			"nozzle_kind": "round",
			"props": [{"pos": Vector3(0.0, 0.10, 5.0), "r": 0.74, "pusher": true}],
		},
	}
