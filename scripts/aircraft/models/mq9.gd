extends RefCounted
## MQ-9A Reaper: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

# ---------------------------------------------------------------- drones
# Unmanned, and built round endurance rather than performance: a big wing, a
# small engine and hours of fuel. They cannot fight and they do not try —
# what they do is arrive somewhere and stay there, which is what the
# autopilot's loiter is for.

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "MQ-9A Reaper",
		"role": "Armed reconnaissance drone",
		"blurb": "Twenty metres of wing round a turboprop and a sensor ball. Slow,\nblind to nothing and able to sit over a sector for hours. TAB gives you\nthe autopilot: hold the height, then orbit and watch.",
		"mass": 2220.0,
		"inertia": Vector3(21000.0, 24000.0, 7000.0),
		"wing_area": 21.4, "span": 20.1, "aspect": 19.0,
		"cl_alpha": 5.9, "cl_max_aoa": deg_to_rad(15.0), "cd0": 0.026, "oswald": 0.90,
		"flap_cl": 0.70,
		"thrust_mil": 6400.0, "thrust_ab": 6400.0, "spool": 3.2,
		"pitch_torque": 384000.0, "roll_torque": 26000.0, "yaw_torque": 30000.0,
		"pitch_damp": 92000.0, "roll_damp": 30000.0, "yaw_damp": 74000.0,
		"pitch_stab": 40000.0, "yaw_stab": 62000.0,
		"max_pitch_rate": 0.30, "max_roll_rate": 1.05,
		"tvc": 0.0,
		"fuel": 1800.0, "sfc_mil": 0.24, "sfc_ab": 0.24,
		"vne": 130.0, "g_limit": 3.0,
		"stealth": 2.2,
		"gear": [
			{"pos": Vector3(0.0, -1.20, -2.9), "r": 0.22, "steer": true, "brake": false, "len": 0.70},
			{"pos": Vector3(-1.05, -1.16, 0.2), "r": 0.26, "steer": false, "brake": true, "len": 0.66},
			{"pos": Vector3(1.05, -1.16, 0.2), "r": 0.26, "steer": false, "brake": true, "len": 0.66},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-3.1, -0.70, 0.5), "weapon": "agm65"},
				{"pos": Vector3(3.1, -0.70, 0.5), "weapon": "agm65"},
				{"pos": Vector3(-5.0, -0.62, 0.4), "weapon": "gbu32"},
				{"pos": Vector3(5.0, -0.62, 0.4), "weapon": "gbu32"},
			]},
		],
		"canopy_opens": false,
		"unmanned": true,
		"shape": {
			"paint": Color(0.86, 0.86, 0.84), "dark": Color(0.20, 0.21, 0.22),
			"glass": Color(0.22, 0.24, 0.26),
			"sections": [
				[-5.6, 0.42, 0.44, 0.10, 2.6],
				[-4.4, 0.60, 0.62, 0.02, 2.8],
				[-2.4, 0.62, 0.66, -0.02, 2.8],
				[0.4, 0.56, 0.60, -0.02, 2.8],
				[2.8, 0.42, 0.46, 0.02, 2.6],
				[5.0, 0.26, 0.30, 0.08, 2.4],
				[5.9, 0.18, 0.20, 0.10, 2.2],
			],
			"wing": {"poly": [Vector2(0.55, -1.1), Vector2(10.05, -0.2), Vector2(10.05, 0.7), Vector2(0.55, 1.5)],
					 "y": 0.42, "t_root": 0.20, "t_tip": 0.07},
			# Y tail: two ruddervators canted up in a V and a ventral fin under
			# the propeller to keep it off the runway. No flat tailplane -- the
			# one that was here sat inside the V and made it read as a T.
			"fins": [{"x": 0.22, "cant": 48.0, "poly": [Vector2(4.3, 0.18), Vector2(5.35, 1.85), Vector2(5.8, 1.85), Vector2(5.95, 0.20)], "t": 0.10}],
			"vents": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(4.7, -0.12), Vector2(5.5, -1.05), Vector2(5.85, -1.05), Vector2(5.95, -0.12)], "t": 0.09}],
			"canopy": {"z0": -5.0, "z1": -3.4, "w": 0.34, "h": 0.24, "y": 0.46},
			"sensor": {"pos": Vector3(0.0, -0.86, -4.5), "r": 0.30},
			"intakes": [],
			"nozzles": [],
			"nozzle_kind": "round",
			# pusher: the propeller is behind everything
			"props": [{"pos": Vector3(0.0, 0.10, 6.25), "r": 0.86, "pusher": true}],
		},
	}
