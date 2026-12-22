extends RefCounted
## C-130J Super Hercules: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "C-130J Super Hercules",
		"role": "Tactical transport",
		"blurb": "The freighter the gunship is built from. Drop the ramp, let people walk\ninto the hold and fly them somewhere. The interior rides in the aircraft\nframe, so nothing slides about.",
		"mass": 62000.0,
		"inertia": Vector3(1400000.0, 1650000.0, 780000.0),
		"wing_area": 162.1, "span": 40.4, "aspect": 10.1,
		"cl_alpha": 5.2, "cl_max_aoa": deg_to_rad(17.0), "cd0": 0.0216, "oswald": 0.82, "flap_cl": 1.10,
		"thrust_mil": 296875.0, "thrust_ab": 296875.0, "spool": 2.4,
		"pitch_torque": 9200000.0, "roll_torque": 1250000.0, "yaw_torque": 1500000.0,
		"pitch_damp": 4600000.0, "roll_damp": 1050000.0, "yaw_damp": 3200000.0,
		"pitch_stab": 2600000.0, "yaw_stab": 3400000.0,
		"max_pitch_rate": 0.22, "max_roll_rate": 0.95,
		"tvc": 0.0,
		"fuel": 20800.0, "sfc_mil": 0.34, "sfc_ab": 0.34,
		"vne": 240.0, "g_limit": 3.0,
		"stealth": 2.4,
		"gunship": false,
		"gun": {"rounds": 0, "rpm": 600, "muzzle": 1000.0, "damage": 10.0,
				"pos": Vector3(-2.0, -0.6, -2.0)},
		"gear": [
			# the nose leg forward into the belly; the mains straight up into the
			# bulge on each side of it, two wheels one behind the other
			{"pos": Vector3(0.0, -3.22, -12.6), "r": 0.50, "steer": true, "brake": false, "len": 1.30,
			 "fold": "fwd", "pivot_y": -1.0, "twin": true},
			{"pos": Vector3(-2.65, -3.06, 1.40), "r": 0.66, "steer": false, "brake": true, "len": 1.20,
			 "fold": "up", "pivot_y": -2.40, "lift": 1.30, "tandem": 0.74},
			{"pos": Vector3(2.65, -3.06, 1.40), "r": 0.66, "steer": false, "brake": true, "len": 1.20,
			 "fold": "up", "pivot_y": -2.40, "lift": 1.30, "tandem": 0.74},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [],},
		],
		"canopy_opens": false,
		"shape": {
			"paint": Color(0.31, 0.33, 0.31), "dark": Color(0.12, 0.13, 0.12),
			"glass": Color(0.45, 0.48, 0.52),
			"sections": [
				# the radome droops, so there is a view over it
				[-17.0, 0.45, 0.50, -0.35, 2.2],
				[-15.8, 1.05, 1.05, -0.25, 2.25],
				[-14.9, 1.45, 1.50, -0.10, 2.3],
				[-13.9, 1.80, 1.93, 0.0, 2.4],
				[-12.5, 2.05, 2.10, 0.0, 2.5],
				[-8.0, 2.35, 2.35, 0.0, 2.8],
				[-2.0, 2.40, 2.40, 0.0, 3.0],
				[4.0, 2.40, 2.40, 0.0, 3.0],
				[8.5, 2.25, 2.30, 0.10, 2.9],
				[12.5, 1.60, 1.90, 0.55, 2.6],
				[16.0, 0.75, 1.20, 1.10, 2.4],
			],
			"wing": {"poly": [Vector2(2.2, -5.6), Vector2(20.2, -3.2), Vector2(20.2, -0.6), Vector2(2.2, 0.9)],
					 "y": 2.05, "t_root": 0.95, "t_tip": 0.30},
			"stab": {"elevator": true, "poly": [Vector2(1.5, 12.4), Vector2(8.6, 13.6), Vector2(8.6, 15.4), Vector2(1.5, 16.0)],
					 "y": 1.35, "t_root": 0.42, "t_tip": 0.16},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(9.6, 2.0), Vector2(13.4, 9.6), Vector2(15.6, 9.6), Vector2(16.4, 2.2)],
					  "t": 0.45}],
			"canopy": {"z0": -15.4, "z1": -12.6, "w": 1.15, "h": 0.80, "y": 1.65},
			# A flight deck over the front of the hold, up a stair on its
			# left through a doorway in the forward bulkhead (`FlightDeck`);
			# its bulkhead is wherever the hold begins.
			"flight_deck": {
				"windows": {"hub": -13.1, "post": 0.035, "panes": [[0.0, 42.0, 0.98, 1.62],
					[42.0, 80.0, 0.92, 1.62], [80.0, 112.0, 0.92, 1.55]]},
				"floor": -0.10, "panel_z": -14.6, "glareshield": 0.95,
				"seat_x": 0.60, "hips_y": 0.55, "hips_z": -13.2,
				"door": [-1.60, -0.70, 1.85],
			},
			# the bulges the main wheels go up into (`JetFactory._add_sponsons`)
			"sponsons": {"z0": -2.9, "z1": 6.0, "taper": 2.4, "door": Vector2(2.33, 2.97), "round": 0.50,
				"top": -1.05, "bot": -2.50, "tuck": Vector2(1.10, -2.28)},
			"intakes": [],
			"nozzles": [],
			"nozzle_kind": "round",
			"props": [
				{"pos": Vector3(6.2, 2.25, -5.4), "r": 2.35},
				{"pos": Vector3(11.4, 2.25, -4.6), "r": 2.35},
			],
			"hold": {"pos": Vector3(0, -1.55, 1.5), "half": Vector3(2.05, 2.30, 8.2), "stair_len": 2.6,
				"crates": [
					[Vector3(1.15, 0.55, -3.4), Vector3(1.1, 1.1, 1.6)],
					[Vector3(1.15, 0.55, -1.6), Vector3(1.1, 1.1, 1.6)],
					[Vector3(-1.25, 0.35, 4.2), Vector3(0.9, 0.7, 1.4)],
				]},
		},
	}
