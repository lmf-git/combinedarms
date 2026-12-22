extends RefCounted
## F/A-18E Super Hornet: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "F/A-18E Super Hornet",
		"role": "Carrier multirole",
		"blurb": "The aeroplane the carrier has been missing. Twin tails, a big\nwing and a hook that means it: it goes to sea and it does everything\nonce it is there.",
		"mass": 14550.0,
		"inertia": Vector3(142000.0, 168000.0, 26000.0),
		"wing_area": 46.5, "span": 13.62, "aspect": 4.0,
		"cl_alpha": 4.1, "cl_max_aoa": deg_to_rad(26.0), "cd0": 0.0195, "oswald": 0.82,
		"flap_cl": 0.85,
		"thrust_mil": 124000.0, "thrust_ab": 196000.0, "spool": 1.7,
		"pitch_torque": 620000.0, "roll_torque": 178000.0, "yaw_torque": 152000.0,
		"pitch_damp": 430000.0, "roll_damp": 58000.0, "yaw_damp": 320000.0,
		"pitch_stab": 205000.0, "yaw_stab": 300000.0,
		"max_pitch_rate": 0.88, "max_roll_rate": 4.2,
		"tvc": 0.0,
		"fuel": 6780.0, "sfc_mil": 0.70, "sfc_ab": 2.1,
		"vne": 600.0, "g_limit": 7.5,
		"stealth": 1.3,
		# On top of the nose, ahead of the windscreen: the Hornet's M61 fires
		# from there. It was five metres back, under the canopy.
		"gun": {"rounds": 412, "rpm": 6000, "muzzle": 1030.0, "damage": 9.0,
				"pos": Vector3(0.0, 0.60, -7.0)},
		"gear": [
			{"pos": Vector3(0.0, -1.72, -4.3), "r": 0.34, "steer": true, "brake": false, "len": 0.95},
			{"pos": Vector3(-1.55, -1.66, 0.7), "r": 0.44, "steer": false, "brake": true, "len": 0.88},
			{"pos": Vector3(1.55, -1.66, 0.7), "r": 0.44, "steer": false, "brake": true, "len": 0.88},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-6.6, -0.10, 0.5), "weapon": "aim9", "tip": true},
				{"pos": Vector3(6.6, -0.10, 0.5), "weapon": "aim9", "tip": true},
				{"pos": Vector3(-4.3, -0.58, 0.7), "weapon": "aim120"},
				{"pos": Vector3(4.3, -0.58, 0.7), "weapon": "aim120"},
				{"pos": Vector3(-2.7, -0.78, 1.0), "weapon": "agm84"},
				{"pos": Vector3(2.7, -0.78, 1.0), "weapon": "gbu32"},
			]},
		],
		"shape": {
			"paint": Color(0.48, 0.52, 0.57), "dark": Color(0.20, 0.22, 0.25),
			"glass": Color(0.58, 0.48, 0.20),
			"sections": [
				[-8.6, 0.16, 0.14, 0.10, 2.0],
				[-7.4, 0.62, 0.50, 0.04, 2.2],
				[-5.8, 1.00, 0.78, -0.02, 2.4],
				[-3.6, 1.30, 0.98, -0.10, 2.5],
				[-1.0, 1.55, 1.05, -0.14, 2.6],
				[1.6, 1.58, 1.05, -0.14, 2.6],
				[4.2, 1.45, 0.98, -0.10, 2.5],
				[6.6, 1.25, 0.86, -0.04, 2.4],
				[8.2, 1.05, 0.72, 0.0, 2.3],
			],
			"wing": {"poly": [Vector2(1.35, -3.4), Vector2(6.81, 0.9), Vector2(6.81, 2.4), Vector2(1.35, 4.0)],
					 "y": -0.12, "t_root": 0.32, "t_tip": 0.08},
			"stab": {"poly": [Vector2(1.2, 4.6), Vector2(4.3, 6.6), Vector2(4.3, 7.7), Vector2(1.2, 7.9)],
					 "y": -0.18, "t_root": 0.18, "t_tip": 0.06},
			"fins": [{"x": 1.35, "cant": 20.0, "poly": [Vector2(3.2, 0.85), Vector2(5.2, 3.3), Vector2(6.4, 3.3), Vector2(6.9, 0.9)], "t": 0.16}],
			"canopy": {"z0": -6.6, "z1": -3.2, "w": 0.66, "h": 0.50, "y": 0.86},
			"intakes": [],
			"inlets": {"z": -5.10, "end": -0.6, "top": -0.04, "bot": -1.00, "out": Vector2(1.82, 1.66), "in": 0.88, "rake": Vector2(0.55, 0.30), "round": 0.06, "gap": 0.09},
			"nozzles": [Vector3(-0.72, -0.05, 8.4), Vector3(0.72, -0.05, 8.4)],
			"nozzle_kind": "round",
		},
	}
