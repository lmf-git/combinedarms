extends RefCounted
## H-20: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

# ------------------------------------------------------------------ H-20

static func spec() -> Dictionary:
	return {
		"faction": "china",
		"name": "H-20",
		"role": "Stealth heavy bomber",
		"blurb": "The other side's flying wing. Shorter ranged than the Spirit and\na little quicker with it, carrying its load in one long bay down\nthe spine of the centre body.",
		"mass": 80000.0,
		"inertia": Vector3(3900000.0, 7300000.0, 1900000.0),
		"wing_area": 402.0, "span": 45.0, "aspect": 5.04,
		"cl_alpha": 4.5, "cl_max_aoa": deg_to_rad(16.0), "cd0": 0.0139, "oswald": 0.84,
		"flap_cl": 0.55,
		"thrust_mil": 280000.0, "thrust_ab": 280000.0, "spool": 2.5,
		"pitch_torque": 21500000.0, "roll_torque": 3100000.0, "yaw_torque": 1700000.0,
		"pitch_damp": 6300000.0, "roll_damp": 2500000.0, "yaw_damp": 4500000.0,
		"pitch_stab": 2700000.0, "yaw_stab": 820000.0,
		"max_pitch_rate": 0.33, "max_roll_rate": 1.15,
		"fuel": 62000.0, "sfc_mil": 0.33, "sfc_ab": 0.33,
		"vne": 315.0, "g_limit": 2.7,
		"stealth": 0.05,
		"gear": [
			{"pos": Vector3(0.0, -2.20, -6.0), "r": 0.56, "steer": true, "brake": false, "len": 1.60},
			{"pos": Vector3(-3.35, -2.10, 1.20), "r": 0.74, "steer": false, "brake": true, "len": 1.45},
			{"pos": Vector3(3.35, -2.10, 1.20), "r": 0.74, "steer": false, "brake": true, "len": 1.45},
		],
		"bays": [
			{"id": "left_main", "kind": "internal", "pivot": Vector3(-0.95, -1.20, 0.4),
			 "door_span": 1.90, "door_len": 6.8, "door_angle": 72.0, "open_time": 1.8,
			 "drag": 0.028, "side": -1,
			 "stations": [
				{"pos": Vector3(-1.30, -1.10, -1.9), "weapon": "gbu32"},
				{"pos": Vector3(-2.10, -1.05, 1.1), "weapon": "gbu32"},
				{"pos": Vector3(-1.30, -1.10, 3.4), "weapon": "agm84"},
			]},
			{"id": "right_main", "kind": "internal", "pivot": Vector3(0.95, -1.20, 0.4),
			 "door_span": 1.90, "door_len": 6.8, "door_angle": 72.0, "open_time": 1.8,
			 "drag": 0.028, "side": 1,
			 "stations": [
				{"pos": Vector3(1.30, -1.10, -1.9), "weapon": "gbu32"},
				{"pos": Vector3(2.10, -1.05, 1.1), "weapon": "gbu32"},
				{"pos": Vector3(1.30, -1.10, 3.4), "weapon": "b61"},
			]},
		],
		"shape": {
			"paint": Color(0.17, 0.18, 0.20), "dark": Color(0.08, 0.08, 0.09),
			"glass": Color(0.28, 0.32, 0.26),
			"sections": [
				[-9.4, 0.50, 0.28, 0.00, 2.4],
				[-7.7, 1.55, 0.66, 0.06, 2.6],
				[-5.4, 2.50, 1.02, 0.09, 2.8],
				[-2.7, 3.05, 1.24, 0.05, 3.0],
				[0.2, 3.20, 1.30, 0.00, 3.1],
				[3.2, 2.90, 1.08, -0.06, 3.0],
				[6.3, 2.15, 0.74, -0.09, 2.8],
				[9.4, 1.20, 0.40, -0.11, 2.6],
			],
			"wing": {"poly": [Vector2(0.0, -9.80), Vector2(22.5, 4.80), Vector2(20.0, 8.10), Vector2(12.6, 3.35),
					 Vector2(6.2, 7.50), Vector2(0.0, 9.00)],
					 "y": -0.09, "t_root": 0.96, "t_tip": 0.15},
			# one skin, as the B-2 is: see `blended_wing.gd`. A single W behind.
			"blended": {
				"le": [Vector2(0.0, -9.80), Vector2(22.5, 4.80)],
				"te": [Vector2(0.0, 9.00), Vector2(6.2, 7.50), Vector2(12.6, 3.35), Vector2(20.0, 8.10),
					Vector2(22.5, 4.80)],
				"elevon": [12.9, 19.7, 1.15], "split": 6.2,
				"t": [0.94, 0.13], "belly": [1.10, 2.9, 6.2],
				"hump": [0.88, 0.50, 2.30, -8.6, -6.2, -5.0, 4.0],
				"engine": [2.95, 1.20, 0.52, -4.5, -2.9, 0.4, 5.8],
				"intake": [-4.2, -3.3, 0.85], "exhaust": [3.5, 5.0, 0.80],
				"glass": [1.20, -7.85, -6.65, -4.9],
			},
			"canopy": {"z0": -7.3, "z1": -5.0, "w": 0.98, "h": 0.50, "y": 1.06},
			"nozzles": [Vector3(2.95, 0.10, 4.1), Vector3(-2.95, 0.10, 4.1)],
			"nozzle_kind": "flat",
		},
	}
