extends RefCounted
## B-2A Spirit: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

# ------------------------------------------------------------------ B-2

static func spec() -> Dictionary:
	return {
		"faction": "usa",
		"name": "B-2A Spirit",
		"role": "Stealth heavy bomber",
		"blurb": "A flying wing with no tail to speak of and nothing hanging\noutside it. Fifty-two metres of span, four buried turbofans and\ntwo bays that take the heavy weapons — including the B83.\nSlow, enormous, and very hard to see.",
		# Operating empty, not loaded. At 126 t plus 75 t of fuel she was rolling
		# at 201 t against a real maximum take-off weight of 170 -- eighteen per
		# cent over, and a wing loading of 421 kg/m2 -- so she needed 159 knots
		# to rotate and could not reach it inside three kilometres of runway.
		# She went off the far end every time.
		"mass": 92000.0,
		"inertia": Vector3(4500000.0, 8600000.0, 2300000.0),
		"wing_area": 478.0, "span": 52.4, "aspect": 5.75,
		"cl_alpha": 4.6, "cl_max_aoa": deg_to_rad(16.0), "cd0": 0.0132, "oswald": 0.86,
		"flap_cl": 0.55,
		# four F118s and no reheat on any of them, and she needs all of it: at a
		# quarter of her weight in thrust the roll is long enough as it is.
		#
		# The roll was not the problem, though. Control power scales with
		# dynamic pressure, and at a rotation speed of 82 m/s that is eleven per
		# cent of the reference -- so the elevons had 0.15 rad/s^2 to lift the
		# nose against the 0.29 it takes to get the nosewheel off the ground.
		# She rolled the full three kilometres at 159 knots with the pitch rate
		# reading exactly zero and went off the far end, and so did the H-20:
		# the two flying wings were the only aeroplanes in the game with less
		# than a quarter of their peers' pitch authority. `max_pitch_rate` still
		# holds her to 0.30 rad/s in the air, which is what a tailless aeroplane
		# should feel like -- this is about being able to reach that figure.
		"thrust_mil": 340000.0, "thrust_ab": 340000.0, "spool": 2.6,
		"pitch_torque": 26000000.0, "roll_torque": 3600000.0, "yaw_torque": 1900000.0,
		"pitch_damp": 7400000.0, "roll_damp": 2900000.0, "yaw_damp": 5200000.0,
		# a flying wing is weak in yaw by construction: it has no fin
		"pitch_stab": 3100000.0, "yaw_stab": 900000.0,
		"max_pitch_rate": 0.30, "max_roll_rate": 1.05,
		"fuel": 75000.0, "sfc_mil": 0.31, "sfc_ab": 0.31,
		"vne": 300.0, "g_limit": 2.6,
		# the whole point of the aeroplane
		"stealth": 0.04,
		"gear": [
			{"pos": Vector3(0.0, -2.35, -6.6), "r": 0.60, "steer": true, "brake": false, "len": 1.70},
			{"pos": Vector3(-3.70, -2.25, 1.40), "r": 0.80, "steer": false, "brake": true, "len": 1.55},
			{"pos": Vector3(3.70, -2.25, 1.40), "r": 0.80, "steer": false, "brake": true, "len": 1.55},
		],
		"bays": [
			{"id": "left_main", "kind": "internal", "pivot": Vector3(-1.05, -1.30, 0.6),
			 "door_span": 2.10, "door_len": 7.4, "door_angle": 74.0, "open_time": 1.9,
			 "drag": 0.030, "side": -1,
			 "stations": [
				{"pos": Vector3(-1.45, -1.20, -2.2), "weapon": "gbu32"},
				{"pos": Vector3(-2.35, -1.15, 0.9), "weapon": "gbu32"},
				{"pos": Vector3(-1.45, -1.20, 3.6), "weapon": "b83"},
			]},
			{"id": "right_main", "kind": "internal", "pivot": Vector3(1.05, -1.30, 0.6),
			 "door_span": 2.10, "door_len": 7.4, "door_angle": 74.0, "open_time": 1.9,
			 "drag": 0.030, "side": 1,
			 "stations": [
				{"pos": Vector3(1.45, -1.20, -2.2), "weapon": "gbu32"},
				{"pos": Vector3(2.35, -1.15, 0.9), "weapon": "gbu32"},
				{"pos": Vector3(1.45, -1.20, 3.6), "weapon": "b61"},
			]},
		],
		"shape": {
			"paint": Color(0.19, 0.20, 0.22), "dark": Color(0.09, 0.09, 0.10),
			"glass": Color(0.32, 0.30, 0.20),
			# A broad shallow centre body rather than a fuselage: a lens in
			# section, its edges running out thin into the wing, the crew's
			# hump forward and the engines' behind it on top, the underside
			# all but flat. Its sections were boxes (powers of three) and it
			# read as a crate with planks either side.
			"sections": [
				[-10.4, 0.40, 0.22, 0.02, 1.9],
				[-9.4, 1.30, 0.52, 0.08, 1.9],
				[-8.0, 2.20, 0.86, 0.14, 1.9],
				[-6.0, 2.95, 1.14, 0.18, 1.9],
				[-3.0, 3.40, 1.32, 0.14, 2.0],
				[0.2, 3.55, 1.36, 0.10, 2.0],
				[3.6, 3.30, 1.16, 0.04, 2.0],
				[7.0, 2.60, 0.80, -0.02, 1.9],
				[10.4, 1.40, 0.38, -0.06, 1.8],
			],
			# Thirty-three degrees of sweep, one straight leading edge from the
			# nose to each tip, and the double-W sawtooth trailing edge, every
			# one of its edges parallel to one of the leading ones.
			"wing": {"poly": [Vector2(0.0, -10.9), Vector2(26.2, 6.10), Vector2(23.4, 9.80), Vector2(15.0, 4.35),
					 Vector2(7.2, 9.40), Vector2(3.6, 7.10), Vector2(0.0, 9.40)],
					 "y": -0.10, "t_root": 1.05, "t_tip": 0.16, "camber": 0.30},
			# and all of it one surface (`blended_wing.gd`): the crew's hump and
			# the engines' rising out of the wing, nothing stuck on it. The
			# sections above are only what else needs to know how deep she is.
			"blended": {
				"le": [Vector2(0.0, -10.9), Vector2(26.2, 6.10)],
				"te": [Vector2(0.0, 9.40), Vector2(3.6, 7.10), Vector2(7.2, 9.40), Vector2(15.0, 4.35),
					Vector2(23.4, 9.80), Vector2(26.2, 6.10)],
				"elevon": [15.3, 23.1, 1.30], "split": 7.2,
				"t": [1.02, 0.14], "belly": [1.18, 3.2, 7.2],
				"hump": [0.90, 0.50, 2.50, -9.5, -6.9, -5.6, 4.5],
				"engine": [3.35, 1.35, 0.58, -5.0, -3.2, 0.5, 6.4],
				"intake": [-4.7, -3.7, 0.95], "exhaust": [3.9, 5.6, 0.90],
				"glass": [1.25, -8.75, -7.45, -5.5],
			},
			"canopy": {"z0": -8.1, "z1": -5.6, "w": 1.05, "h": 0.52, "y": 1.14},
			# the engines' centres, which is where they are heard and seen hot
			"nozzles": [Vector3(3.35, 0.10, 4.6), Vector3(-3.35, 0.10, 4.6)],
			"nozzle_kind": "flat",
		},
	}
