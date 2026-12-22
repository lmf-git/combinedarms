extends RefCounted
## Northwind 8Q Commuter: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "civil",
		"name": "Northwind 8Q Commuter",
		"role": "Regional turboprop",
		"blurb": "Two big propellers and a high wing. Slow enough to look at the scenery and\nshort enough on the field to use the taxiways.",
		"civil": true,
		"mass": 16000.0,
		"inertia": Vector3(144000.0, 160000.0, 48000.0),
		"wing_area": 56.2, "span": 27.4, "aspect": 13.4,
		"cl_alpha": 5.6, "cl_max_aoa": deg_to_rad(16.0), "cd0": 0.027, "oswald": 0.84, "flap_cl": 1.10,
		"thrust_mil": 62000.0, "thrust_ab": 62000.0, "spool": 3.0,
		"pitch_torque": 960000.0, "roll_torque": 144000.0, "yaw_torque": 176000.0,
		"pitch_damp": 736000.0, "roll_damp": 176000.0, "yaw_damp": 544000.0,
		"pitch_stab": 272000.0, "yaw_stab": 416000.0,
		"max_pitch_rate": 0.22, "max_roll_rate": 0.75,
		"tvc": 0.0,
		"fuel": 3500.0, "sfc_mil": 0.42, "sfc_ab": 0.42,
		"vne": 190.0, "g_limit": 2.5,
		"stealth": 3.0,
		"gun": {"rounds": 0, "rpm": 600, "muzzle": 900.0, "damage": 1.0,
				"pos": Vector3(0, 0, 0)},
		"gear": [
			{"pos": Vector3(0.0, -2.50, -8.4), "r": 0.38, "steer": true, "brake": false, "len": 1.05},
			{"pos": Vector3(-2.0, -2.4, 0.95), "r": 0.48, "steer": false, "brake": true, "len": 1.0},
			{"pos": Vector3(2.0, -2.4, 0.95), "r": 0.48, "steer": false, "brake": true, "len": 1.0},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [],},
		],
		"canopy_opens": false,
		"shape": {
			"paint": Color(0.90, 0.90, 0.92), "dark": Color(0.16, 0.17, 0.19),
			"glass": Color(0.24, 0.30, 0.36),
			"sections": [
				[-11.0, 0.28, 0.30, -0.35, 2.2],
				[-10.3, 0.75, 0.78, -0.22, 2.3],
				[-9.5, 1.15, 1.20, -0.10, 2.4],
				[-8.6, 1.38, 1.50, 0.0, 2.6],
				[-7.0, 1.45, 1.6, 0.0, 2.8],
				[-2.0, 1.45, 1.6, 0.0, 2.9],
				[3.5, 1.4, 1.55, 0.05, 2.8],
				[7.5, 1.1, 1.3, 0.35, 2.6],
				[11.0, 0.5, 0.8, 0.9, 2.4],
			],
			"wing": {"poly": [Vector2(1.3, -2.4), Vector2(13.6, -1.2), Vector2(13.6, 0.4), Vector2(1.3, 1.6)],
				 "y": 1.35, "t_root": 0.55, "t_tip": 0.18},
			"stab": {"elevator": true, "poly": [Vector2(1.0, 8.4), Vector2(5.4, 8.8), Vector2(5.4, 9.9), Vector2(1.0, 10.2)],
				 "y": 3.9, "t_root": 0.24, "t_tip": 0.10},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(6.6, 1.4), Vector2(8.6, 4.6), Vector2(10.0, 4.6), Vector2(10.4, 1.5)], "t": 0.30}],
			"canopy": {"z0": -10.6, "z1": -8.0, "w": 0.70, "h": 0.45, "y": 1.05},
			"flight_deck": {
				"windows": {"hub": -8.4, "post": 0.035, "panes": [[0.0, 45.0, 0.64, 1.22],
					[45.0, 84.0, 0.64, 1.2], [84.0, 114.0, 0.7, 1.14]]},
				"floor": -0.6, "bulkhead": -7.4, "panel_z": -9.3, "glareshield": 0.62,
				"seat_x": 0.44, "hips_y": 0.14, "hips_z": -8.47,
				"door": [-0.40, 0.40, 1.25],
			},
			"cabin": {"floor": -0.6, "z1": 6.4, "door": [-7.25, -6.45], "cockpit_door": 0.36,
				"rows": [-5.3, 0.81, 13], "aisle": 0.24},
			"intakes": [],
			"nozzles": [],
			"nozzle_kind": "round",
			"props": [{"pos": Vector3(4.4, 1.35, -3.0), "r": 1.95}],
		},
	}
