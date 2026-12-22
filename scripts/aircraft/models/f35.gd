extends RefCounted
## F-35B Lightning II: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

# ------------------------------------------------------------------ F-35

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "F-35B Lightning II",
		"role": "Multirole / stealth strike",
		"blurb": "One big engine, two big bays. Slower in a knife fight than the\nRaptor but it hauls a pair of JDAMs internally alongside the\nAMRAAMs — the strike jet of the set.",
		"mass": 13300.0,
		"inertia": Vector3(210000.0, 235000.0, 38000.0),
		"wing_area": 42.7, "span": 10.7, "aspect": 2.68,
		"cl_alpha": 3.2, "cl_max_aoa": deg_to_rad(26.0), "cd0": 0.0184, "oswald": 0.74,
		"thrust_mil": 125000.0, "thrust_ab": 191000.0, "spool": 1.7,
		"pitch_torque": 1053000.0, "roll_torque": 214500.0, "yaw_torque": 280000.0,
		"pitch_damp": 918000.0, "roll_damp": 105000.0, "yaw_damp": 700000.0,
		"pitch_stab": 470000.0, "yaw_stab": 660000.0,
		"max_pitch_rate": 0.78, "max_roll_rate": 3.6,
		"tvc": 0.00, "tvc_pitch": 0.0, "tvc_yaw": 0.0,
		"stovl": true,                     # lift fan and a swivelling nozzle
		"fuel": 8278.0, "sfc_mil": 0.52, "sfc_ab": 2.0,
		"vne": 806.0, "g_limit": 9.0,
		"stealth": 0.14,
		"gun": {"rounds": 220, "rpm": 3300, "muzzle": 1010.0, "damage": 11.0,
				"pos": Vector3(-0.7, 0.75, -1.2)},
		"gear": [
			{"pos": Vector3(0.0, -1.80, -4.3), "r": 0.38, "steer": true, "brake": false, "len": 1.00},
			{"pos": Vector3(-2.05, -1.74, 0.58), "r": 0.50, "steer": false, "brake": true, "len": 0.90},
			{"pos": Vector3(2.05, -1.74, 0.58), "r": 0.50, "steer": false, "brake": true, "len": 0.90},
		],
		"bays": [
			{"id": "left_main", "kind": "internal", "pivot": Vector3(-0.45, -1.0, 0.2),
			 "door_span": 1.15, "door_len": 4.2, "door_angle": 68.0, "open_time": 1.2,
			 "drag": 0.024, "side": -1,
			 "stations": [
				{"pos": Vector3(-0.62, -0.9, -1.1), "weapon": "aim120"},
				{"pos": Vector3(-1.15, -0.85, 0.6), "weapon": "gbu32"},
			]},
			{"id": "right_main", "kind": "internal", "pivot": Vector3(0.45, -1.0, 0.2),
			 "door_span": 1.15, "door_len": 4.2, "door_angle": 68.0, "open_time": 1.2,
			 "drag": 0.024, "side": 1,
			 "stations": [
				{"pos": Vector3(0.62, -0.9, -1.1), "weapon": "aim120"},
				{"pos": Vector3(1.15, -0.85, 0.6), "weapon": "gbu32"},
			]},
		],
		"shape": {
			"paint": Color(0.40, 0.42, 0.45), "dark": Color(0.15, 0.16, 0.18),
			"glass": Color(0.55, 0.44, 0.18),
			"sections": [
				[-7.8, 0.18, 0.16, 0.05, 2.0],
				[-6.8, 0.72, 0.48, 0.0, 1.8],
				[-5.2, 1.25, 0.80, -0.02, 1.7],
				[-3.2, 1.80, 1.00, -0.06, 1.7],
				[-1.0, 2.05, 1.12, -0.10, 1.8],
				[1.4, 2.00, 1.10, -0.08, 1.9],
				[3.8, 1.80, 0.98, -0.04, 2.0],
				[5.8, 1.40, 0.82, 0.0, 2.2],
				# the tail closes round onto the swivel duct, which comes out of
				# it a little inside its edge
				[6.7, 0.98, 0.80, 0.0, 2.05],
				[7.05, 0.80, 0.79, 0.0, 2.0],
			],
			"wing": {"poly": [Vector2(1.4, -2.6), Vector2(5.35, 1.9), Vector2(5.35, 2.9), Vector2(1.4, 4.2)],
					 "y": -0.16, "t_root": 0.32, "t_tip": 0.09},
			"stab": {"poly": [Vector2(1.5, 3.6), Vector2(4.5, 5.9), Vector2(4.5, 6.9), Vector2(1.5, 6.6)],
					 "y": -0.08, "t_root": 0.20, "t_tip": 0.07},
			"fins": [{"x": 1.25, "cant": 25.0, "poly": [Vector2(2.2, 0.8), Vector2(4.4, 3.3), Vector2(5.6, 3.3), Vector2(5.7, 0.9)],
					  "t": 0.15}],
			"canopy": {"z0": -5.9, "z1": -2.4, "w": 0.64, "h": 0.52, "y": 0.82},
			"intakes": [],
			"inlets": {"z": -4.75, "end": -1.3, "top": 0.36, "bot": -0.62, "out": Vector2(2.08, 1.84), "in": 0.95, "rake": Vector2(0.45, 0.35), "round": 0.06, "bump": 0.17},
			"nozzles": [Vector3(0.0, 0.0, 7.4)],
			"nozzle_kind": "round",
		},
	}
