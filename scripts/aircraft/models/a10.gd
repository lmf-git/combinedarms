extends RefCounted
## A-10C Thunderbolt II: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

# ------------------------------------------------------------------ A-10

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "A-10C Thunderbolt II",
		"role": "Close air support",
		"blurb": "Slow, ugly and very hard to kill. Straight wing, twin tails and\nthe engines slung high out of the debris. Everything hangs off eleven\npylons and the nose gun is the reason the aeroplane exists.",
		"mass": 11320.0,
		"inertia": Vector3(148000.0, 172000.0, 34000.0),
		"wing_area": 47.0, "span": 17.53, "aspect": 6.5,
		"cl_alpha": 4.9, "cl_max_aoa": deg_to_rad(19.0), "cd0": 0.0320, "oswald": 0.86,
		"flap_cl": 0.75,
		"thrust_mil": 80000.0, "thrust_ab": 80000.0, "spool": 2.2,
		"pitch_torque": 546000.0, "roll_torque": 159250.0, "yaw_torque": 200000.0,
		"pitch_damp": 510000.0, "roll_damp": 90000.0, "yaw_damp": 380000.0,
		"pitch_stab": 240000.0, "yaw_stab": 400000.0,
		"max_pitch_rate": 0.45, "max_roll_rate": 2.4,
		"tvc": 0.00, "tvc_pitch": 0.0, "tvc_yaw": 0.0,
		"fuel": 4990.0, "sfc_mil": 0.37, "sfc_ab": 0.37,
		"vne": 381.0, "g_limit": 7.3,
		"stealth": 1.0,
		# The GAU-8 fires 30 mm high explosive incendiary, and it is the reason
		# this aeroplane exists: its rounds burst where they land rather than
		# raising the puff of dust every other cannon in the game does.
		"gun": {"rounds": 1174, "rpm": 3900, "muzzle": 1010.0, "damage": 34.0,
				# Under the tip of the nose and a little left of centre, which is
				# where a GAU-8 comes out: the gun is carried offset so that the
				# barrel firing is the one on the centreline. It was 2.7 m back
				# inside the forward fuselage, and the flash and the tracer both
				# started from inside the cockpit section.
				"he": 1.8, "pos": Vector3(-0.10, -0.42, -8.3)},
		"gear": [
			{"pos": Vector3(0.45, -1.92, -4.6), "r": 0.36, "steer": true, "brake": false, "len": 1.20},
			{"pos": Vector3(-2.30, -1.82, 1.15), "r": 0.46, "steer": false, "brake": true, "len": 1.15},
			{"pos": Vector3(2.30, -1.82, 1.15), "r": 0.46, "steer": false, "brake": true, "len": 1.15},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [
				{"pos": Vector3(-7.30, -0.55, 0.6), "weapon": "aim9", "tip": true},
				{"pos": Vector3(7.30, -0.55, 0.6), "weapon": "aim9", "tip": true},
				{"pos": Vector3(-5.10, -0.85, 0.9), "weapon": "gbu32"},
				{"pos": Vector3(5.10, -0.85, 0.9), "weapon": "gbu32"},
				{"pos": Vector3(-3.30, -0.95, 1.1), "weapon": "agm65"},
				{"pos": Vector3(3.30, -0.95, 1.1), "weapon": "agm65"},
				{"pos": Vector3(-1.60, -1.05, 1.2), "weapon": "hydra"},
				{"pos": Vector3(1.60, -1.05, 1.2), "weapon": "hydra"},
			]},
		],
		"shape": {
			"paint": Color(0.36, 0.38, 0.36), "dark": Color(0.18, 0.19, 0.18),
			"glass": Color(0.42, 0.47, 0.40),
			"sections": [
				[-8.1, 0.30, 0.28, -0.20, 2.4],
				[-7.0, 0.70, 0.62, -0.15, 2.6],
				[-5.6, 0.95, 0.86, -0.05, 2.8],
				[-3.8, 1.05, 0.98, 0.0, 3.0],
				[-1.6, 1.10, 1.02, 0.0, 3.0],
				[0.8, 1.08, 1.00, 0.0, 2.9],
				[3.0, 0.98, 0.92, 0.0, 2.8],
				[5.0, 0.80, 0.76, 0.0, 2.6],
				[6.6, 0.60, 0.58, 0.0, 2.4],
			],
			# Every other aeroplane here writes a wing as (span, chord); this one
			# was written (chord, span), which built a metre-and-a-half stub with
			# ten metres of chord on it. Span 17.53 m, straight leading edge,
			# taper on the trailing edge — which is what an A-10 wing is.
			"wing": {"poly": [Vector2(1.0, 0.30), Vector2(8.76, 0.50), Vector2(8.76, 2.40), Vector2(1.0, 3.90)],
					 "y": -0.62, "t_root": 0.44, "t_tip": 0.20},
			# Tailplane span 5.9 m, and the fins stand on its tips rather than
			# floating inboard of it: they were at 2.55 while the stab did not
			# begin until 4.6, so they were not attached to anything.
			"stab": {"elevator": true, "poly": [Vector2(0.45, 5.00), Vector2(2.95, 5.30), Vector2(2.95, 6.90), Vector2(0.45, 7.05)],
					 "y": 0.22, "t_root": 0.22, "t_tip": 0.13},
			"fins": [
				{"x": 2.86, "cant": 0.0, "poly": [Vector2(5.00, 0.30), Vector2(5.65, 2.85), Vector2(6.95, 2.85), Vector2(7.05, 0.40)], "t": 0.17},
				{"x": -2.86, "cant": 0.0, "poly": [Vector2(5.00, 0.30), Vector2(5.65, 2.85), Vector2(6.95, 2.85), Vector2(7.05, 0.40)], "t": 0.17},
			],
			"vents": [],
			"canopy": {"z0": -6.4, "z1": -4.0, "w": 0.58, "h": 0.50, "y": 0.90},
			"intakes": [
				{"pos": Vector3(1.70, 0.95, 1.3), "size": Vector3(1.30, 1.30, 3.0), "yaw": 0.0},
				{"pos": Vector3(-1.70, 0.95, 1.3), "size": Vector3(1.30, 1.30, 3.0), "yaw": 0.0},
			],
			"nozzles": [Vector3(1.70, 0.95, 4.3), Vector3(-1.70, 0.95, 4.3)],
			"nozzle_kind": "round",
		},
	}
