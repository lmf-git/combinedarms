extends RefCounted
## Skylane 172: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "civil",
		"name": "Skylane 172",
		"role": "Light single",
		"blurb": "Four seats, fixed gear and a fuel burn you can measure in cups. Lands\nanywhere flat and is the friendliest thing in the hangar.",
		"civil": true,
		"mass": 1150.0,
		"inertia": Vector3(10350.0, 11500.0, 3450.0),
		"wing_area": 16.2, "span": 11.0, "aspect": 7.5,
		"cl_alpha": 5.5, "cl_max_aoa": deg_to_rad(16.0), "cd0": 0.033, "oswald": 0.84, "flap_cl": 0.90,
		"thrust_mil": 3000.0, "thrust_ab": 3000.0, "spool": 3.0,
		"pitch_torque": 69000.0, "roll_torque": 10350.0, "yaw_torque": 12650.0,
		"pitch_damp": 52900.0, "roll_damp": 12650.0, "yaw_damp": 39100.0,
		"pitch_stab": 19550.0, "yaw_stab": 29900.0,
		"max_pitch_rate": 0.22, "max_roll_rate": 0.75,
		"tvc": 0.0,
		"fuel": 180.0, "sfc_mil": 0.42, "sfc_ab": 0.42,
		"vne": 90.0, "g_limit": 2.5,
		"stealth": 3.0,
		"gun": {"rounds": 0, "rpm": 600, "muzzle": 900.0, "damage": 1.0,
				"pos": Vector3(0, 0, 0)},
		"gear": [
			{"pos": Vector3(0.0, -1.05, -2.6), "r": 0.2, "steer": true, "brake": false, "len": 0.55},
			{"pos": Vector3(-0.9, -1.05, 0.22), "r": 0.26, "steer": false, "brake": true, "len": 0.55},
			{"pos": Vector3(0.9, -1.05, 0.22), "r": 0.26, "steer": false, "brake": true, "len": 0.55},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [],},
		],
		"canopy_opens": false,
		"shape": {
			"paint": Color(0.93, 0.93, 0.95), "dark": Color(0.16, 0.17, 0.19),
			"glass": Color(0.24, 0.30, 0.36),
			"sections": [
				# the cowling low, and the cabin stood up behind it
				[-4.0, 0.28, 0.30, -0.05, 2.2],
				[-3.3, 0.48, 0.45, -0.05, 2.5],
				[-2.5, 0.56, 0.56, -0.08, 2.6],
				[-1.75, 0.62, 0.92, 0.02, 2.8],
				[-0.9, 0.62, 0.96, 0.02, 2.8],
				[0.8, 0.6, 0.88, 0.04, 2.8],
				[2.8, 0.45, 0.6, 0.15, 2.6],
				[4.6, 0.22, 0.35, 0.45, 2.4],
			],
			"wing": {"poly": [Vector2(0.55, -1.5), Vector2(5.5, -1.35), Vector2(5.5, -0.05), Vector2(0.55, 0.1)],
				 "y": 0.90, "t_root": 0.22, "t_tip": 0.12},
			"stab": {"elevator": true, "poly": [Vector2(0.4, 3.4), Vector2(2.1, 3.5), Vector2(2.1, 4.1), Vector2(0.4, 4.3)],
				 "y": 0.30, "t_root": 0.10, "t_tip": 0.06},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(2.6, 0.55), Vector2(3.6, 1.9), Vector2(4.3, 1.9), Vector2(4.5, 0.6)], "t": 0.14}],
			"canopy": {"z0": -2.60, "z1": -0.6, "w": 0.52, "h": 0.34, "y": 0.60, "eye": Vector3(0.0, 0.66, -1.50)},
			"windows": {"hub": -1.35, "post": 0.022, "bulkhead": -0.3, "door": [-1.95, -0.98, -0.34, 0.80],
				"panes": [[0.0, 48.0, 0.42, 0.79], [48.0, 92.0, 0.26, 0.76], [92.0, 145.0, 0.28, 0.74]]},
			"intakes": [],
			"nozzles": [],
			"nozzle_kind": "round",
			"props": [{"pos": Vector3(0.0, 0.05, -1.15), "r": 0.95, "nacelle": false}],
		},
	}
