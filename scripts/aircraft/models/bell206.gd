extends RefCounted
## Ranger 206 JetRanger: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "civil",
		"name": "Ranger 206 JetRanger",
		"role": "Light civil helicopter",
		"blurb": "Five seats, one turbine and skids. The traffic-report helicopter of\nthe valley: slow, honest and pleasant to hover.",
		"civil": true,
		"rotary": true,
		"mass": 1450.0,
		"inertia": Vector3(4600.0, 5200.0, 2100.0),
		"wing_area": 9.0, "span": 3.0, "aspect": 2.0,
		"rotor_radius": 5.08,
		"cl_alpha": 3.0, "cl_max_aoa": deg_to_rad(20.0), "cd0": 0.085, "oswald": 0.7,
		"thrust_mil": 1.0, "thrust_ab": 1.0, "spool": 2.6,
		"pitch_torque": 10150.0, "roll_torque": 8700.0, "yaw_torque": 6090.0,
		"pitch_damp": 9425.0, "roll_damp": 4640.0, "yaw_damp": 7250.0,
		"pitch_stab": 3190.0, "yaw_stab": 4930.0,
		"max_pitch_rate": 0.75, "max_roll_rate": 1.6,
		"tvc": 0.0,
		"fuel": 260.0, "sfc_mil": 0.9, "sfc_ab": 0.9,
		"vne": 62.0, "g_limit": 2.5,
		"stealth": 2.6,
		"gun": {"rounds": 0, "rpm": 600, "muzzle": 800.0, "damage": 1.0,
				"pos": Vector3(0, 0, 0)},
		"gear": [
			{"pos": Vector3(0.0, -1.25, -1.6), "r": 0.16, "steer": true, "brake": false, "len": 0.55},
			{"pos": Vector3(-1.05, -1.30, 0.7), "r": 0.18, "steer": false, "brake": true, "len": 0.60},
			{"pos": Vector3(1.05, -1.30, 0.7), "r": 0.18, "steer": false, "brake": true, "len": 0.60},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [],},
		],
		"canopy_opens": false,
		"shape": {
			"paint": Color(0.88, 0.86, 0.30), "dark": Color(0.16, 0.16, 0.17),
			"glass": Color(0.30, 0.36, 0.40),
			"sections": [
				[-3.2, 0.28, 0.28, -0.32, 2.2],
				[-2.75, 0.58, 0.60, -0.14, 2.4],
				[-2.05, 0.77, 0.84, -0.02, 2.6],
				[-0.6, 0.85, 0.92, 0.0, 2.8],
				[0.9, 0.78, 0.85, 0.05, 2.6],
				[2.2, 0.40, 0.48, 0.25, 2.4],
				[4.4, 0.20, 0.26, 0.40, 2.2],
				[6.2, 0.16, 0.22, 0.48, 2.2],
			],
			"wing": {"poly": [Vector2(0.42, 0.2), Vector2(0.90, 0.3), Vector2(0.90, 0.9), Vector2(0.42, 1.0)],
					 "y": -0.30, "t_root": 0.10, "t_tip": 0.06},
			"stab": {"poly": [Vector2(0.30, 4.6), Vector2(1.45, 4.7), Vector2(1.45, 5.2), Vector2(0.30, 5.3)],
					 "y": 0.25, "t_root": 0.08, "t_tip": 0.05},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(5.0, 0.35), Vector2(5.6, 1.5), Vector2(6.1, 1.5), Vector2(6.4, 0.4)],
					  "t": 0.10}],
			"canopy": {"z0": -2.9, "z1": -0.6, "w": 0.62, "h": 0.55, "y": 0.42, "eye": Vector3(0.0, 0.50, -1.80)},
			"windows": {"hub": -1.6, "post": 0.025, "bulkhead": -0.7, "door": [-2.15, -1.15, -0.50, 0.74],
				"panes": [[0.0, 55.0, 0.08, 0.66], [55.0, 98.0, -0.12, 0.64], [98.0, 135.0, -0.08, 0.60]]},
			"intakes": [],
			"nozzles": [],
			"nozzle_kind": "round",
			"rotors": [
				{"pos": Vector3(0, 1.25, -0.3), "radius": 5.08, "blades": 2, "axis": "y",
				 "tilt": 3.0, "rate": 22.0, "chord": 0.20},
				{"pos": Vector3(-0.35, 1.05, 6.2), "radius": 0.80, "blades": 2,
				 "axis": "x", "rate": 95.0, "chord": 0.10},
			],
		},
	}
