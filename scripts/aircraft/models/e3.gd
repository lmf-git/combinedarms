extends RefCounted
## E-3G Sentry: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "E-3G Sentry",
		"role": "Airborne early warning",
		# What the rotodome is for. An aeroplane carrying this extends its whole
		# side's contact picture while it is airborne — see Sim.coverage.
		"awacs": true,
		"blurb": "A radar the size of a room on top of an airliner. It sees\neverything, tells everybody, and has nothing whatever to defend itself\nwith.",
		"mass": 47000.0,
		"inertia": Vector3(2_050_000.0, 2_420_000.0, 650_000.0),
		"wing_area": 226.0, "span": 44.4, "aspect": 7.2,
		"cl_alpha": 5.0, "cl_max_aoa": deg_to_rad(15.0), "cd0": 0.0215, "oswald": 0.80,
		"flap_cl": 0.85,
		"thrust_mil": 380000.0, "thrust_ab": 380000.0, "spool": 4.2,
		"pitch_torque": 2_400_000.0, "roll_torque": 610_000.0, "yaw_torque": 880_000.0,
		"pitch_damp": 2_350_000.0, "roll_damp": 720_000.0, "yaw_damp": 1_850_000.0,
		"pitch_stab": 920_000.0, "yaw_stab": 1_520_000.0,
		"max_pitch_rate": 0.15, "max_roll_rate": 0.50,
		"tvc": 0.0,
		"fuel": 34000.0, "sfc_mil": 0.34, "sfc_ab": 0.34,
		"vne": 250.0, "g_limit": 2.5,
		"stealth": 5.0,
		"gear": [
			{"pos": Vector3(0.0, -3.15, -14.5), "r": 0.55, "steer": true, "brake": false, "len": 1.7},
			{"pos": Vector3(-2.7, -3.10, 2.2), "r": 0.62, "steer": false, "brake": true, "len": 1.6},
			{"pos": Vector3(2.7, -3.10, 2.2), "r": 0.62, "steer": false, "brake": true, "len": 1.6},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": []},
		],
		"canopy_opens": false,
		"shape": {
			"paint": Color(0.68, 0.70, 0.74), "dark": Color(0.19, 0.20, 0.22),
			"glass": Color(0.30, 0.36, 0.42),
			"sections": [
				[-20.5, 0.35, 0.38, -0.35, 2.2],
				[-19.7, 1.00, 1.02, -0.22, 2.3],
				[-18.8, 1.45, 1.50, -0.10, 2.4],
				[-17.6, 1.80, 1.93, 0.0, 2.6],
				[-15.5, 2.12, 2.22, 0.0, 2.8],
				[-14.0, 2.2, 2.3, 0.0, 2.8],
				[-5.0, 2.3, 2.4, 0.0, 2.8],
				[4.0, 2.3, 2.4, 0.0, 2.8],
				[11.5, 2.0, 2.1, 0.2, 2.7],
				[17.0, 1.1, 1.2, 0.9, 2.5],
				[19.6, 0.5, 0.6, 1.3, 2.4],
			],
			"wing": {"poly": [Vector2(2.3, -4.8), Vector2(22.2, 2.4), Vector2(22.2, 3.9), Vector2(2.3, 3.6)],
					 "y": -0.90, "t_root": 0.72, "t_tip": 0.16},
			"stab": {"elevator": true, "poly": [Vector2(1.6, 13.0), Vector2(8.6, 15.9), Vector2(8.6, 17.1), Vector2(1.6, 16.9)],
					 "y": 0.30, "t_root": 0.32, "t_tip": 0.10},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(11.4, 2.2), Vector2(15.8, 8.8), Vector2(18.0, 8.8), Vector2(18.3, 2.3)], "t": 0.42}],
			"canopy": {"z0": -19.0, "z1": -15.5, "w": 0.95, "h": 0.55, "y": 1.60},
			"flight_deck": {
				"windows": {"hub": -17.3, "post": 0.035, "panes": [[0.0, 45.0, 0.97, 1.64],
					[45.0, 84.0, 0.97, 1.6], [84.0, 114.0, 1.04, 1.54]]},
				"floor": -0.05, "bulkhead": -16.0, "panel_z": -18.3, "glareshield": 0.98,
				"seat_x": 0.55, "hips_y": 0.52, "hips_z": -17.37,
				"door": [-0.40, 0.40, 1.90],
			},
			# The mission cabin: the door on the left with its stairs, and the
			# operators' consoles either side of the aisle.
			"cabin": {"floor": -0.05, "z1": 11.0, "door": [-15.85, -14.95], "cockpit_door": 0.40,
				"consoles": [[-12.6, 1.0], [-11.0, 1.0], [-9.4, 1.0], [-7.8, 1.0], [-4.6, -1.0], [-3.0, -1.0],
					[-1.4, -1.0], [2.0, 1.0], [3.6, 1.0]], "benches": [[6.0, 9.0]]},
			"intakes": [],
			"pods": [{"pos": Vector3(6.8, -2.00, -2.6), "r": 0.98, "len": 4.4},
				{"pos": Vector3(13.0, -1.80, 0.4), "r": 0.94, "len": 4.2}],
			"nozzles": [],
			"nozzle_kind": "round",
			# the rotodome, on its two pylons above the spine
			"vents": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(4.0, 3.2), Vector2(4.6, 5.0), Vector2(9.6, 5.0), Vector2(10.2, 3.2)], "t": 1.60}],
		},
	}
