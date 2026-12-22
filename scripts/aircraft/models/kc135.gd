extends RefCounted
## KC-135R Stratotanker: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

# ------------------------------------------------------- support aircraft
# The two types every air force has and this hangar did not: something to
# refuel from and something to see with. Neither fights.

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "KC-135R Stratotanker",
		"role": "Aerial refuelling",
		# Kilograms a second down the boom, and what it is passed through: the
		# boom's gimbal under the tail, and a hose pod under each wing for
		# what has a probe (`AirRefuel`).
		"tanker": 42.0,
		"aar_stations": [
			{"kind": "boom", "at": Vector3(0.0, -1.20, 13.6)},
			{"kind": "drogue", "at": Vector3(15.4, -1.55, 4.6), "hose": 15.0, "pylon": 0.45},
			{"kind": "drogue", "at": Vector3(-15.4, -1.55, 4.6), "hose": 15.0, "pylon": 0.45},
		],
		"blurb": "Four engines and a very large amount of fuel. It is not armed,\nit is not quick, and everything else in the sky is glad it is there.",
		"mass": 44700.0,
		"inertia": Vector3(1_950_000.0, 2_300_000.0, 620_000.0),
		"wing_area": 226.0, "span": 39.9, "aspect": 7.0,
		"cl_alpha": 5.0, "cl_max_aoa": deg_to_rad(15.0), "cd0": 0.0185, "oswald": 0.82,
		"flap_cl": 0.85,
		"thrust_mil": 390000.0, "thrust_ab": 390000.0, "spool": 4.2,
		"pitch_torque": 2_400_000.0, "roll_torque": 620_000.0, "yaw_torque": 900_000.0,
		"pitch_damp": 2_300_000.0, "roll_damp": 700_000.0, "yaw_damp": 1_800_000.0,
		"pitch_stab": 900_000.0, "yaw_stab": 1_500_000.0,
		"max_pitch_rate": 0.16, "max_roll_rate": 0.55,
		"tvc": 0.0,
		"fuel": 42000.0, "sfc_mil": 0.33, "sfc_ab": 0.33,
		"vne": 260.0, "g_limit": 2.5,
		"stealth": 4.0,
		"gear": [
			{"pos": Vector3(0.0, -3.10, -14.0), "r": 0.55, "steer": true, "brake": false, "len": 1.7},
			{"pos": Vector3(-2.6, -3.05, 2.0), "r": 0.62, "steer": false, "brake": true, "len": 1.6},
			{"pos": Vector3(2.6, -3.05, 2.0), "r": 0.62, "steer": false, "brake": true, "len": 1.6},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": []},
		],
		"canopy_opens": false,
		"shape": {
			"paint": Color(0.72, 0.74, 0.77), "dark": Color(0.20, 0.21, 0.23),
			"glass": Color(0.30, 0.36, 0.42),
			"sections": [
				[-19.5, 0.35, 0.38, -0.35, 2.2],
				[-18.7, 1.00, 1.02, -0.22, 2.3],
				[-17.8, 1.45, 1.50, -0.10, 2.4],
				[-16.6, 1.80, 1.93, 0.0, 2.6],
				[-14.5, 2.05, 2.15, 0.0, 2.8],
				[-13.0, 2.1, 2.2, 0.0, 2.8],
				[-5.0, 2.2, 2.3, 0.0, 2.8],
				[4.0, 2.2, 2.3, 0.0, 2.8],
				[11.0, 1.9, 2.0, 0.2, 2.7],
				[16.5, 1.1, 1.2, 0.9, 2.5],
				[19.0, 0.5, 0.6, 1.3, 2.4],
			],
			"wing": {"poly": [Vector2(2.2, -4.6), Vector2(19.95, 2.2), Vector2(19.95, 3.6), Vector2(2.2, 3.4)],
					 "y": -0.85, "t_root": 0.70, "t_tip": 0.16},
			"stab": {"elevator": true, "poly": [Vector2(1.6, 12.6), Vector2(8.2, 15.4), Vector2(8.2, 16.6), Vector2(1.6, 16.4)],
					 "y": 0.30, "t_root": 0.32, "t_tip": 0.10},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(11.0, 2.1), Vector2(15.4, 8.4), Vector2(17.6, 8.4), Vector2(17.8, 2.2)], "t": 0.42}],
			"canopy": {"z0": -18.0, "z1": -14.5, "w": 0.95, "h": 0.55, "y": 1.55},
			"flight_deck": {
				"windows": {"hub": -16.3, "post": 0.035, "panes": [[0.0, 45.0, 0.97, 1.64],
					[45.0, 84.0, 0.97, 1.6], [84.0, 114.0, 1.04, 1.54]]},
				"floor": -0.05, "bulkhead": -15.0, "panel_z": -17.3, "glareshield": 0.98,
				"seat_x": 0.55, "hips_y": 0.52, "hips_z": -16.37,
				"door": [-0.40, 0.40, 1.90],
			},
			# Hollow behind the flight deck: the crew's door on the left with its
			# stairs, canvas seats down the walls, the rest of it bare.
			"cabin": {"floor": -0.05, "z1": 11.0, "door": [-14.85, -13.95], "cockpit_door": 0.40,
				"benches": [[-12.6, -8.0], [-6.8, -2.2]]},
			"intakes": [],
			"pods": [{"pos": Vector3(6.6, -1.95, -2.6), "r": 0.98, "len": 4.4},
				{"pos": Vector3(12.4, -1.75, 0.4), "r": 0.94, "len": 4.2}],
			"nozzles": [],
			"nozzle_kind": "round",
		},
	}
