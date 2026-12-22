extends RefCounted
## C-17A Globemaster III: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "C-17A Globemaster III",
		"role": "Strategic airlifter",
		"blurb": "Four jets and a hold you can drive a column of trucks into. Fifty three\nmetres of it, a ramp at the back and a flight deck up the stairs at the front.",
		"mass": 180000.0,
		"inertia": Vector3(10400000.0, 10500000.0, 3700000.0),
		"wing_area": 353.0, "span": 51.75, "aspect": 7.6,
		"cl_alpha": 5.0, "cl_max_aoa": deg_to_rad(16.0), "cd0": 0.022, "oswald": 0.80, "flap_cl": 1.30,
		"thrust_mil": 720000.0, "thrust_ab": 720000.0, "spool": 3.0,
		"pitch_torque": 68000000.0, "roll_torque": 5900000.0, "yaw_torque": 9600000.0,
		"pitch_damp": 34000000.0, "roll_damp": 4900000.0, "yaw_damp": 20500000.0,
		"pitch_stab": 19200000.0, "yaw_stab": 22000000.0,
		"max_pitch_rate": 0.20, "max_roll_rate": 0.70,
		"tvc": 0.0,
		"fuel": 80000.0, "sfc_mil": 0.33, "sfc_ab": 0.33,
		"vne": 260.0, "g_limit": 2.5,
		"stealth": 2.6,
		"gunship": false,
		"gun": {"rounds": 0, "rpm": 600, "muzzle": 1000.0, "damage": 10.0,
				"pos": Vector3(-2.0, -0.6, -2.0)},
		"gear": [
			{"pos": Vector3(0.0, -4.00, -21.0), "r": 0.60, "steer": true, "brake": false, "len": 1.30,
			 "fold": "fwd", "pivot_y": -2.30, "twin": true},
			# (straight up into the bulge down each side, three wheels abreast)
			{"pos": Vector3(-3.65, -3.98, -1.5), "r": 0.62, "steer": false, "brake": true, "len": 1.20,
			 "fold": "up", "pivot_y": -3.0, "lift": 1.15, "abreast": 3},
			{"pos": Vector3(3.65, -3.98, -1.5), "r": 0.62, "steer": false, "brake": true, "len": 1.20,
			 "fold": "up", "pivot_y": -3.0, "lift": 1.15, "abreast": 3},
			{"pos": Vector3(-3.65, -3.98, 2.0), "r": 0.62, "steer": false, "brake": true, "len": 1.20,
			 "fold": "up", "pivot_y": -3.0, "lift": 1.15, "abreast": 3},
			{"pos": Vector3(3.65, -3.98, 2.0), "r": 0.62, "steer": false, "brake": true, "len": 1.20,
			 "fold": "up", "pivot_y": -3.0, "lift": 1.15, "abreast": 3},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [],},
		],
		"canopy_opens": false,
		"shape": {
			"paint": Color(0.36, 0.38, 0.40), "dark": Color(0.13, 0.14, 0.15),
			"glass": Color(0.40, 0.45, 0.50),
			"sections": [
				# the nose droops, so there is a view over it
				[-26.5, 0.60, 0.60, -0.35, 2.2],
				[-25.5, 1.60, 1.55, -0.20, 2.25],
				[-24.4, 2.45, 2.40, 0.0, 2.35],
				[-23.0, 3.05, 3.10, 0.10, 2.5],
				[-20.5, 3.42, 3.42, 0.0, 2.7],
				[-8.0, 3.45, 3.45, 0.0, 2.9],
				[6.0, 3.45, 3.45, 0.0, 2.9],
				[12.0, 3.20, 3.25, 0.35, 2.8],
				[18.0, 2.30, 2.60, 1.30, 2.5],
				[22.5, 1.30, 1.60, 2.30, 2.3],
				[26.5, 0.60, 0.90, 2.90, 2.2],
			],
			"wing": {"poly": [Vector2(3.3, -5.5), Vector2(25.9, 6.0), Vector2(25.9, 8.4), Vector2(3.3, 4.0)],
					 "y": 2.60, "t_root": 1.10, "t_tip": 0.35},
			# a T-tail: the tailplane on top of the fin
			"stab": {"elevator": true, "poly": [Vector2(0.5, 21.2), Vector2(9.9, 24.4), Vector2(9.9, 25.8), Vector2(0.5, 25.6)],
					 "y": 11.4, "t_root": 0.45, "t_tip": 0.18},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(17.0, 2.2), Vector2(22.0, 11.5), Vector2(24.8, 11.5), Vector2(26.2, 2.8)],
					  "t": 0.70}],
			"canopy": {"z0": -25.6, "z1": -22.8, "w": 1.30, "h": 0.90, "y": 1.90},
			"flight_deck": {
				"windows": {"hub": -23.2, "post": 0.035, "panes": [[0.0, 42.0, 1.40, 2.20],
					[42.0, 80.0, 1.36, 2.20], [80.0, 110.0, 1.40, 2.10]]},
				"floor": 0.40, "panel_z": -24.6, "glareshield": 1.45,
				"seat_x": 0.70, "hips_y": 0.95, "hips_z": -23.3,
				"door": [-1.90, -0.90, 2.35],
			},
			"sponsons": {"z0": -6.0, "z1": 7.2, "taper": 3.0, "door": Vector2(2.98, 4.32), "round": 0.60,
				"top": -1.65, "bot": -3.56, "tuck": Vector2(1.50, -3.28)},
			"intakes": [],
			"nozzles": [],
			"nozzle_kind": "round",
			"pods": [{"pos": Vector3(7.8, 1.0, -4.9), "r": 1.15, "len": 5.2},
				{"pos": Vector3(14.5, 1.05, -1.6), "r": 1.15, "len": 5.2}],
			# 26.8 m of floor, 5.5 m across, with its ramp and a 3 m stair at
			# the front up to the flight deck
			"hold": {"pos": Vector3(0, -2.6, -3.1), "half": Vector3(2.75, 2.0, 13.4), "ramp_len": 5.2,
				"stair_len": 4.0,
				"crates": [
					[Vector3(1.6, 0.6, -6.0), Vector3(1.6, 1.2, 2.4)],
					[Vector3(-1.6, 0.6, 4.0), Vector3(1.6, 1.2, 2.4)],
					[Vector3(1.6, 0.5, 6.0), Vector3(1.6, 1.0, 2.0)],
				]},
		},
	}
