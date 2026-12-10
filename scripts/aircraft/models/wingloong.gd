extends RefCounted
## Wing Loong II: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "china",
		"name": "Wing Loong II",
		"role": "Armed reconnaissance drone",
		"blurb": "The same idea in Chinese markings, and a little faster for it.\nFour pylons, a sensor turret and enough fuel to make being patient a\ntactic.",
		"mass": 2100.0,
		"inertia": Vector3(19500.0, 22500.0, 6600.0),
		"wing_area": 19.8, "span": 20.5, "aspect": 19.5,
		"cl_alpha": 5.8, "cl_max_aoa": deg_to_rad(15.0), "cd0": 0.027, "oswald": 0.89,
		"flap_cl": 0.70,
		"thrust_mil": 6100.0, "thrust_ab": 6100.0, "spool": 3.2,
		"pitch_torque": 368000.0, "roll_torque": 25000.0, "yaw_torque": 29000.0,
		"pitch_damp": 88000.0, "roll_damp": 29000.0, "yaw_damp": 71000.0,
		"pitch_stab": 38000.0, "yaw_stab": 60000.0,
		"max_pitch_rate": 0.30, "max_roll_rate": 1.05,
		"tvc": 0.0,
		"fuel": 1700.0, "sfc_mil": 0.25, "sfc_ab": 0.25,
		"vne": 125.0, "g_limit": 3.0,
		"stealth": 2.2,
		"gear": [
			{"pos": Vector3(0.0, -1.18, -2.8), "r": 0.22, "steer": true, "brake": false, "len": 0.70},
			{"pos": Vector3(-1.0, -1.14, 0.2), "r": 0.26, "steer": false, "brake": true, "len": 0.66},
			{"pos": Vector3(1.0, -1.14, 0.2), "r": 0.26, "steer": false, "brake": true, "len": 0.66},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-3.0, -0.70, 0.5), "weapon": "agm65"},
				{"pos": Vector3(3.0, -0.70, 0.5), "weapon": "agm65"},
				{"pos": Vector3(-4.8, -0.62, 0.4), "weapon": "gbu32"},
				{"pos": Vector3(4.8, -0.62, 0.4), "weapon": "gbu32"},
			]},
		],
		"canopy_opens": false,
		"unmanned": true,
		"shape": {
			"paint": Color(0.80, 0.81, 0.80), "dark": Color(0.19, 0.20, 0.21),
			"glass": Color(0.22, 0.24, 0.26),
			"sections": [
				[-5.4, 0.44, 0.46, 0.10, 2.6],
				[-4.2, 0.62, 0.64, 0.02, 2.8],
				[-2.2, 0.64, 0.68, -0.02, 2.8],
				[0.6, 0.56, 0.60, -0.02, 2.8],
				[2.9, 0.42, 0.46, 0.02, 2.6],
				[5.0, 0.26, 0.30, 0.08, 2.4],
				[5.8, 0.18, 0.20, 0.10, 2.2],
			],
			"wing": {"poly": [Vector2(0.55, -1.1), Vector2(10.25, -0.3), Vector2(10.25, 0.6), Vector2(0.55, 1.5)],
					 "y": 0.44, "t_root": 0.20, "t_tip": 0.07},
			"fins": [{"x": 0.22, "cant": 45.0, "poly": [Vector2(4.2, 0.18), Vector2(5.25, 1.8), Vector2(5.7, 1.8), Vector2(5.85, 0.20)], "t": 0.10}],
			"vents": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(4.6, -0.12), Vector2(5.4, -1.0), Vector2(5.75, -1.0), Vector2(5.85, -0.12)], "t": 0.09}],
			"canopy": {"z0": -4.9, "z1": -3.3, "w": 0.34, "h": 0.24, "y": 0.48},
			"sensor": {"pos": Vector3(0.0, -0.88, -4.3), "r": 0.30},
			"intakes": [],
			"nozzles": [],
			"nozzle_kind": "round",
			"props": [{"pos": Vector3(0.0, 0.10, 6.15), "r": 0.84, "pusher": true}],
		},
	}
