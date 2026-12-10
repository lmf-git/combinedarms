extends RefCounted
## Aerline A320 Series: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return {
		"faction": "civil",
		"name": "Aerline A320 Series",
		"role": "Short haul airliner",
		"blurb": "A hundred and eighty people and a galley. Docile, heavy and completely\nunarmed - it is here to fill the sky and give you something to not hit.",
		"civil": true,
		"mass": 62000.0,
		"inertia": Vector3(558000.0, 620000.0, 186000.0),
		"wing_area": 122.6, "span": 34.1, "aspect": 9.5,
		"cl_alpha": 5.4, "cl_max_aoa": deg_to_rad(15.0), "cd0": 0.021, "oswald": 0.84, "flap_cl": 1.25,
		"thrust_mil": 220000.0, "thrust_ab": 220000.0, "spool": 3.0,
		"pitch_torque": 3720000.0, "roll_torque": 558000.0, "yaw_torque": 682000.0,
		"pitch_damp": 2852000.0, "roll_damp": 682000.0, "yaw_damp": 2108000.0,
		"pitch_stab": 1054000.0, "yaw_stab": 1612000.0,
		"max_pitch_rate": 0.22, "max_roll_rate": 0.75,
		"tvc": 0.0,
		"fuel": 16000.0, "sfc_mil": 0.42, "sfc_ab": 0.42,
		"vne": 320.0, "g_limit": 2.5,
		"stealth": 3.0,
		"gun": {"rounds": 0, "rpm": 600, "muzzle": 900.0, "damage": 1.0,
				"pos": Vector3(0, 0, 0)},
		# Nose leg forward into a well under the flight deck, mains inboard
		# into the belly, each behind doors cut out of the skin (`FlightDeck`).
		# `pivot_y` is where the leg is drawn hanging from; the wheel and the
		# physics are where they always were.
		"gear_time": 7.0,
		"gear": [
			{"pos": Vector3(0.0, -3.45, -14.0), "r": 0.52, "steer": true, "brake": false, "len": 1.3,
			 "fold": "fwd", "pivot_y": -1.45, "twin": true},
			{"pos": Vector3(-3.5, -3.35, 1.60), "r": 0.62, "steer": false, "brake": true, "len": 1.25,
			 "fold": "in", "pivot_y": -1.25, "twin": true, "well_band": Vector2(210.0, 255.0)},
			{"pos": Vector3(3.5, -3.35, 1.60), "r": 0.62, "steer": false, "brake": true, "len": 1.25,
			 "fold": "in", "pivot_y": -1.25, "twin": true, "well_band": Vector2(210.0, 255.0)},
		],
		"bays": [
			{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
			 "stations": [],},
		],
		"canopy_opens": false,
		"shape": {
			"paint": Color(0.86, 0.87, 0.89), "dark": Color(0.16, 0.17, 0.19),
			"glass": Color(0.24, 0.30, 0.36),
			# A radome low on the nose rising to a windscreen, rather than a
			# cone with the crew sat inside its tip.
			"sections": [
				[-19.2, 0.30, 0.34, -0.45, 2.2],
				[-18.6, 0.95, 0.98, -0.32, 2.3],
				[-17.8, 1.45, 1.50, -0.16, 2.4],
				[-16.8, 1.78, 1.86, -0.04, 2.55],
				[-15.2, 1.96, 2.06, 0.0, 2.8],
				[-13.0, 2.0, 2.1, 0.0, 2.9],
				[-6.0, 2.0, 2.1, 0.0, 3.0],
				[2.0, 2.0, 2.1, 0.0, 3.0],
				[8.0, 1.95, 2.05, 0.1, 2.9],
				[13.0, 1.4, 1.7, 0.7, 2.7],
				[17.0, 0.6, 1.0, 1.5, 2.4],
			],
			"wing": {"poly": [Vector2(1.9, -2.2), Vector2(17.0, 3.6), Vector2(17.0, 5.0), Vector2(1.9, 3.4)],
				 "y": -1.05, "t_root": 0.85, "t_tip": 0.22},
			"stab": {"elevator": true, "poly": [Vector2(1.3, 11.6), Vector2(6.2, 13.6), Vector2(6.2, 14.9), Vector2(1.3, 14.6)],
				 "y": 0.55, "t_root": 0.34, "t_tip": 0.12},
			"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(10.4, 1.8), Vector2(14.2, 7.4), Vector2(16.2, 7.4), Vector2(16.8, 2.0)], "t": 0.40}],
			"canopy": {"z0": -18.3, "z1": -15.6, "w": 0.85, "h": 0.55, "y": 1.35},
			# Windows as [z0, z1, from, to] degrees round the right side (0 out
			# along the side, 90 the crown): the windscreen, then two side
			# windows. The left side is their mirror.
			"flight_deck": {
				"windows": [[-18.3, -17.25, 45.0, 90.0], [-17.25, -16.65, 30.0, 60.0],
					[-16.65, -16.05, 30.0, 60.0]],
				"floor": -0.05, "bulkhead": -15.3, "panel_z": -17.3, "glareshield": 0.98,
				"seat_x": 0.55, "hips_y": 0.50, "hips_z": -16.37,
				"door": [-0.40, 0.40, 1.90],
			},
			# The cabin aft of it (`FlightDeck.build_cabin`): rows of three and
			# three, the forward left door (z from, to) and the stair truck at
			# it while it stands.
			"cabin": {"floor": -0.05, "z1": 12.0, "door": [-15.15, -14.25],
				"rows": [-12.6, 0.81, 29], "aisle": 0.27, "cockpit_door": 0.40},
			"intakes": [],
			"nozzles": [Vector3(-5.6, -1.9, -1.2), Vector3(5.6, -1.9, -1.2)],
			"nozzle_kind": "round",
			"pods": [{"pos": Vector3(5.6, -1.9, -2.6), "r": 1.05, "len": 3.6}],
		},
	}
