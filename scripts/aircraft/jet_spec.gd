class_name JetSpec
## Airframe database. Flight numbers are in SI (kg, m, N, N*m) and roughly
## track the real aircraft; geometry is a compact recipe read by JetFactory.


const FACTIONS := {
	"usa": {"name": "UNITED STATES", "bloc": "nato"},
	"uk": {"name": "UNITED KINGDOM", "bloc": "nato"},
	"france": {"name": "FRANCE", "bloc": "nato"},
	"russia": {"name": "RUSSIA", "bloc": "opfor"},
	"china": {"name": "CHINA", "bloc": "opfor"},
	"iran": {"name": "IRAN", "bloc": "opfor"},
	"civil": {"name": "CIVIL", "bloc": "neutral"},
}

## True when this airframe actually has reheat. Equal military and maximum
## thrust means there is nothing to light — a high-bypass turbofan or a
## turboprop — and neither the plume nor the throttle gate should pretend
## otherwise.
static func has_reheat(id: String) -> bool:
	var sp := get_spec(id)
	return float(sp.get("thrust_ab", 0.0)) > float(sp.get("thrust_mil", 1.0)) * 1.04

static func ids() -> PackedStringArray:
	return PackedStringArray(["f22", "f35", "f16", "f15", "a10", "su57", "su35", "mig29",
		"j20", "typhoon", "rafale", "b2", "h20", "ac130", "c130",
		"fa18", "kc135", "il78", "e3",
		"mq9", "wingloong", "shahed129", "orion",
		"ah64", "mi28", "z10", "tiger", "a320", "dash8", "c172", "bell206", "c17"])

static func ids_for(faction: String) -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids():
		if faction == "" or String(get_spec(id).get("faction", "usa")) == faction:
			out.append(id)
	return out

static func is_rotary(id: String) -> bool:
	return bool(get_spec(id).get("rotary", false))

## What will go off the carrier's catapult in FREE FLIGHT: an aeroplane that
## fits her deck and her elevators and that the stroke can throw. The
## catapult itself takes anything with wheels (`Aircraft._catapult` sizes the
## stroke to each aeroplane's own flying speed); this is the deck's limit --
## about an E-2's span, and the heaviest a C-13 is rated to launch.
const DECK_SPAN := 25.0
const DECK_MASS := 30000.0

static func deck_launch(id: String) -> bool:
	var sp: Dictionary = get_spec(id)
	if not _table.has(id):
		return false
	return not bool(sp.get("rotary", false)) and float(sp.get("span", 99.0)) <= DECK_SPAN \
		and float(sp.get("mass", 1e9)) <= DECK_MASS

static func bloc_of(id: String) -> String:
	var f := String(get_spec(id).get("faction", "usa"))
	return String(FACTIONS.get(f, {}).get("bloc", "nato"))

## The table, built once.
##
## `_db` is a dictionary literal several hundred lines long, and it was
## evaluated afresh on every lookup -- every nested dictionary, every colour,
## every string, allocated and thrown away to read one field out of one entry.
## The radar lock asks for a airframe spec at a hundred and twenty hertz per
## aircraft and asks twice each time, so a fight rebuilt the whole table fifty
## times a frame: measured, 1.59 ms of a 13 ms frame. Nothing writes to a spec
## -- they are read-only tables -- so one copy serves everybody.
static var _table: Dictionary = {}

static func get_spec(id: String) -> Dictionary:
	if _table.is_empty():
		_table = _db()
		_table["ac130"] = _ac130(_table["c130"])
		_table["il78"] = _il78(_table["c17"])
		_table["ah64g"] = _door_gunship(_table["ah64"])
		for k in _table:
			# which model file it came from, for `JetFactory` to ask for its details
			(_table[k] as Dictionary)["id"] = k
			(_table[k] as Dictionary)["hook"] = HOOKED.has(k)
			(_table[k] as Dictionary)["carrier"] = String(CARRIER.get(k, ""))
			(_table[k] as Dictionary)["aar"] = AAR.get(k, {})
	return _table.get(id, _table["f22"])

## Who carries an arresting hook: the fighters, for a runway's cable in an
## emergency, and the Hornet for the wires on a carrier every time it lands.
## The F-35B has none -- it comes back to a ship on its lift fan.
const HOOKED := ["f22", "f16", "f15", "su57", "su35", "mig29", "j20", "typhoon", "rafale", "fa18"]
## Who can land on the carrier, and how: on the wires, or straight down.
const CARRIER := {"fa18": "hook", "f35": "vertical"}

## Who can take fuel in the air, and through what: a receptacle the tanker's
## boom is flown into, or a probe flown into a basket. `at` is where on the
## airframe, across and along it; how high the skin is there is measured. What
## is not here -- the drones, the helicopters, the airliners, a stock C-130 --
## has no plumbing for it.
const AAR := {
	"f22": {"kind": "boom", "at": Vector2(0.0, -1.3)},
	"f16": {"kind": "boom", "at": Vector2(0.0, 0.2)},
	"f15": {"kind": "boom", "at": Vector2(-1.45, -1.6)},
	"a10": {"kind": "boom", "at": Vector2(0.0, -7.1)},
	"b2": {"kind": "boom", "at": Vector2(0.0, -3.2)},
	"c17": {"kind": "boom", "at": Vector2(0.0, -20.0)},
	"e3": {"kind": "boom", "at": Vector2(0.0, -13.5)},
	"ac130": {"kind": "boom", "at": Vector2(0.0, -10.5)},
	"f35": {"kind": "probe", "at": Vector2(0.62, -5.5)},
	"fa18": {"kind": "probe", "at": Vector2(0.42, -6.9)},
	"typhoon": {"kind": "probe", "at": Vector2(0.42, -6.1)},
	"rafale": {"kind": "probe", "at": Vector2(0.34, -6.1), "fixed": true},
	"su35": {"kind": "probe", "at": Vector2(-0.50, -8.3)},
	"su57": {"kind": "probe", "at": Vector2(-0.48, -7.8)},
	"mig29": {"kind": "probe", "at": Vector2(-0.45, -6.6)},
	"j20": {"kind": "probe", "at": Vector2(0.45, -8.0)},
	"h20": {"kind": "probe", "at": Vector2(0.50, -7.6)},
}

## The other side's tanker: the Midas, a big four-jet with a T-tail and a hose
## under each wing and one off the tail. Drawn on the Globemaster's airframe,
## which is the same layout, with the hold faired over -- it is full of tanks.
static func _il78(base: Dictionary) -> Dictionary:
	var s: Dictionary = base.duplicate(true)
	s["faction"] = "russia"
	s["name"] = "Il-78M Midas"
	s["role"] = "Aerial refuelling"
	s["blurb"] = "Three hoses and a great deal of kerosene. It fills anything with a\nprobe, three at a time, and has no boom for anything without one."
	s["tanker"] = 44.0
	s["aar_stations"] = [
		{"kind": "drogue", "at": Vector3(17.0, 1.35, 7.4), "hose": 15.0, "pylon": 0.55},
		{"kind": "drogue", "at": Vector3(-17.0, 1.35, 7.4), "hose": 15.0, "pylon": 0.55},
		{"kind": "drogue", "at": Vector3(-3.1, -0.6, 14.6), "hose": 17.0, "pylon": 0.0},
	]
	var shape: Dictionary = s["shape"]
	shape["paint"] = Color(0.66, 0.69, 0.71)
	# no hold to walk about in, but the flight deck still ends where it began
	if shape.has("hold") and shape.has("flight_deck"):
		shape["flight_deck"] = FlightDeck.deck_of(s)
	shape.erase("hold")
	return s

## The four attack helicopters are one airframe as far as the flight model and
## the drawing go: the same fuselage sections, stub wings, gear and pylons,
## with the control power, damping and inertia all in proportion to the mass
## (an Apache's pitch authority is seven newton-metres a kilogram, and so is a
## Tiger's). They were four copies of the same sixty-seven lines with a dozen
## numbers changed. `o` is what makes each one itself.
static func _attack_heli(o: Dictionary) -> Dictionary:
	var m: float = o["mass"]
	return {
	"faction": o["faction"],
	"name": o["name"],
	"role": "Attack helicopter",
	"blurb": o["blurb"],
	"rotary": true,
	"mass": m,
	"inertia": Vector3(m * 32.0 / 10.0, m * 36.0 / 10.0, m * 15.0 / 10.0),
	"wing_area": 22.0, "span": o["span"], "aspect": 3.0,
	"rotor_radius": o["rotor_radius"],
	"cl_alpha": 3.0, "cl_max_aoa": deg_to_rad(20.0), "cd0": 0.075, "oswald": 0.7,
	"thrust_mil": 1.0, "thrust_ab": 1.0, "spool": 2.2,
	"pitch_torque": 7.0 * m, "roll_torque": 6.0 * m, "yaw_torque": m * 42.0 / 10.0,
	"pitch_damp": m * 65.0 / 10.0, "roll_damp": m * 32.0 / 10.0, "yaw_damp": 5.0 * m,
	"pitch_stab": m * 22.0 / 10.0, "yaw_stab": m * 34.0 / 10.0,
	"max_pitch_rate": 0.85, "max_roll_rate": 1.9,
	"tvc": 0.0,
	"fuel": 1400.0, "sfc_mil": 0.9, "sfc_ab": 0.9,
	"vne": 95.0, "g_limit": 3.5,
	"stealth": 1.6,
	"gun": {"rounds": 1200, "rpm": 625, "muzzle": 800.0, "damage": 34.0, "he": 1.5,
			"pos": o["gun_pos"]},
	"gear": [
		{"pos": Vector3(0.0, -1.55, -3.4), "r": 0.26, "steer": true, "brake": false, "len": 0.75},
		{"pos": Vector3(-1.55, -1.62, 1.10), "r": 0.34, "steer": false, "brake": true, "len": 0.80},
		{"pos": Vector3(1.55, -1.62, 1.10), "r": 0.34, "steer": false, "brake": true, "len": 0.80},
	],
	"bays": [
		{"id": "pylons", "kind": "external", "drag": 0.0, "open_time": 0.0,
		 "stations": [
			{"pos": Vector3(-2.60, -0.35, 0.4), "weapon": "agm114"},
			{"pos": Vector3(2.60, -0.35, 0.4), "weapon": "agm114"},
			{"pos": Vector3(-1.95, -0.42, 0.6), "weapon": "hydra"},
			{"pos": Vector3(1.95, -0.42, 0.6), "weapon": "hydra"},
		]},
	],
	"shape": {
		"paint": o["paint"], "dark": o["dark"],
		"glass": o["glass"],
		# the gun under the chin, on a turret, drawn (`JetFactory._add_chin_gun`)
		# and laid where the sight looks (`Aircraft._aim_chin`)
		"chin_gun": {"pos": o["gun_pos"], "length": float(o.get("gun_len", 1.7)),
			"r": float(o.get("gun_r", 0.05))},
		"sections": [
			[-5.4, 0.35, 0.45, 0.10, 2.2],
			[-4.2, 0.72, 0.80, 0.05, 2.4],
			[-2.6, 0.95, 1.05, 0.0, 2.6],
			[-0.4, 1.00, 1.10, 0.0, 2.8],
			[1.8, 0.90, 1.00, 0.05, 2.6],
			[3.4, 0.55, 0.62, 0.20, 2.4],
			[5.6, 0.30, 0.38, 0.35, 2.2],
			[7.8, 0.22, 0.30, 0.45, 2.2],
		],
		"wing": {"poly": [Vector2(0.95, -0.6), Vector2(3.10, -0.3), Vector2(3.10, 0.9), Vector2(0.95, 1.2)],
				 "y": -0.10, "t_root": 0.24, "t_tip": 0.12},
		"stab": {"poly": [Vector2(0.35, 6.3), Vector2(2.20, 6.5), Vector2(2.20, 7.3), Vector2(0.35, 7.5)],
				 "y": 0.30, "t_root": 0.14, "t_tip": 0.07},
		"fins": [{"x": 0.0, "cant": 0.0, "poly": [Vector2(6.4, 0.45), Vector2(7.5, 2.6), Vector2(8.3, 2.6), Vector2(8.5, 0.5)],
				  "t": 0.16}],
		"canopy": {"z0": -4.6, "z1": -1.6, "w": 0.62, "h": 0.70, "y": 0.72},
		"intakes": [{"pos": Vector3(0.78, 0.95, 0.6), "size": Vector3(0.55, 0.55, 2.2), "yaw": 0.0}],
		"nozzles": [],
		"nozzle_kind": "round",
		"rotors": [
			{"pos": Vector3(0, 1.85, -0.2), "radius": o["rotor_radius"], "blades": 4, "axis": "y",
			 "tilt": 4.0, "rate": 26.0, "chord": 0.34},
			{"pos": o["tail_rotor"][0], "radius": o["tail_rotor"][1], "blades": 4,
			 "axis": "x", "rate": 90.0, "chord": 0.16},
		],
	},
	}

## The gunship is the freighter with a battery down the left side: the same
## airframe with the guns and their ports, a smaller walkable hold, darker
## paint and its own thrust figure. It was a whole second copy of the C-130
## with these changed.
static func _ac130(base: Dictionary) -> Dictionary:
	var s: Dictionary = base.duplicate(true)
	s["name"] = "AC-130J Ghostrider"
	s["role"] = "Gunship"
	s["blurb"] = "Four turboprops, no missiles and a battery pointing out of the left side.\nFly a left hand orbit, put the pod on something and let the gunners\nwork. Crew can walk the hold while it is airborne."
	s["thrust_mil"] = 190000.0
	s["thrust_ab"] = 190000.0
	s["gunship"] = true
	s["guns"] = [
		{"id": "g105", "name": "105 mm M102", "rpm": 10.0, "damage": 620.0, "blast": 22.0, "frag": 45.0,
		 "muzzle": 494.0, "spread": 0.004},
		# One and a half milliradians, not eight: a Bofors on a fixed mount
		# is a precise gun, and at eight a burst at two and a half kilometres
		# spread forty metres along the ground round the mark.
		{"id": "g40", "name": "40 mm Bofors", "rpm": 100.0, "damage": 150.0, "blast": 9.0, "frag": 16.0,
		 "muzzle": 881.0, "spread": 0.0015},
		# Five milliradians, not sixteen: about twelve metres either way at
		# two and a half kilometres. At sixteen the burst covered a football
		# pitch and hit what it was aimed at by chance.
		{"id": "g25", "name": "25 mm GAU-12", "rpm": 1800.0, "damage": 34.0, "blast": 3.5, "frag": 7.0,
		 "muzzle": 1040.0, "spread": 0.005},
	]
	var shape: Dictionary = s["shape"]
	shape["paint"] = Color(0.23, 0.24, 0.23)
	shape["side_guns"] = [
		# (over the bulge the wheels go up into)
		{"pos": Vector3(-2.30, -0.58, 2.60), "length": 3.6, "radius": 0.135,
		 "depress": 12.0},
		{"pos": Vector3(-2.30, -0.55, 0.40), "length": 2.9, "radius": 0.085,
		 "depress": 11.0},
		{"pos": Vector3(-2.30, -0.40, -1.60), "length": 2.3, "radius": 0.060,
		 "depress": 10.0},
	]
	shape["gun_ports"] = [Vector3(-5.82, -1.33, 2.60), Vector3(-5.15, -1.10, 0.40),
		Vector3(-4.56, -0.80, -1.60)]
	(shape["hold"] as Dictionary)["half"] = Vector3(1.85, 2.25, 6.4)
	return s

## The CHOPPER GUNNER's aircraft: an Apache in a gunship's orbit, the gunner on
## its own weapons -- the 30 mm chin gun and the Hydra pods -- laid from the
## sight, low and close.
static func _door_gunship(base: Dictionary) -> Dictionary:
	var s: Dictionary = base.duplicate(true)
	s["name"] = "AH-64 gunship"
	s["gunship"] = true
	s["orbit_agl"] = 230.0
	s["orbit_speed"] = 22.0
	s["nose_in"] = true
	var chin: Vector3 = (base["gun"] as Dictionary).get("pos", Vector3(0.0, -1.05, -3.6))
	s["guns"] = [
		{"id": "m230", "name": "30 mm M230 chin gun", "rpm": 625.0, "damage": 70.0,
		 "blast": 3.5, "frag": 6.0, "muzzle": 805.0, "spread": 0.004, "ports": [chin]},
		{"id": "hydra", "name": "70 mm Hydra rockets", "rpm": 150.0, "damage": 220.0,
		 "blast": 8.0, "frag": 14.0, "muzzle": 300.0, "spread": 0.004, "missile": "hydra",
		 "ports": [Vector3(-1.52, -0.72, -0.7), Vector3(1.52, -0.72, -0.7)]},
		# The Hellfires off the outer rails. They were on the aircraft and on
		# the gunner's selector, but not in this list -- and a gunner's weapon
		# not found here is the first one, so picking HELLFIRE fired the chin
		# gun.
		{"id": "agm114", "name": "AGM-114 Hellfire", "rpm": 24.0, "damage": 340.0,
		 "blast": 12.0, "frag": 16.0, "muzzle": 120.0, "spread": 0.0, "missile": "agm114",
		 "ports": [Vector3(-2.28, -0.78, -0.4), Vector3(2.28, -0.78, -0.4)]},
	]
	return s

## Each airframe is its own file under `scripts/aircraft/models/`, its whole
## entry there: the numbers the flight model runs on and the shape it is drawn
## from, with room beside them for what makes that aeroplane itself
## (`JetFactory`, `details`). This is the table they are found by, in the
## order the hangar lists them.
const MODELS := {
	"f22": preload("res://scripts/aircraft/models/f22.gd"),
	"f35": preload("res://scripts/aircraft/models/f35.gd"),
	"f16": preload("res://scripts/aircraft/models/f16.gd"),
	"a10": preload("res://scripts/aircraft/models/a10.gd"),
	"b2": preload("res://scripts/aircraft/models/b2.gd"),
	"h20": preload("res://scripts/aircraft/models/h20.gd"),
	"f15": preload("res://scripts/aircraft/models/f15.gd"),
	"su57": preload("res://scripts/aircraft/models/su57.gd"),
	"su35": preload("res://scripts/aircraft/models/su35.gd"),
	"mig29": preload("res://scripts/aircraft/models/mig29.gd"),
	"j20": preload("res://scripts/aircraft/models/j20.gd"),
	"typhoon": preload("res://scripts/aircraft/models/typhoon.gd"),
	"rafale": preload("res://scripts/aircraft/models/rafale.gd"),
	"c130": preload("res://scripts/aircraft/models/c130.gd"),
	"c17": preload("res://scripts/aircraft/models/c17.gd"),
	"ah64": preload("res://scripts/aircraft/models/ah64.gd"),
	"mi28": preload("res://scripts/aircraft/models/mi28.gd"),
	"z10": preload("res://scripts/aircraft/models/z10.gd"),
	"tiger": preload("res://scripts/aircraft/models/tiger.gd"),
	"a320": preload("res://scripts/aircraft/models/a320.gd"),
	"dash8": preload("res://scripts/aircraft/models/dash8.gd"),
	"c172": preload("res://scripts/aircraft/models/c172.gd"),
	"kc135": preload("res://scripts/aircraft/models/kc135.gd"),
	"e3": preload("res://scripts/aircraft/models/e3.gd"),
	"fa18": preload("res://scripts/aircraft/models/fa18.gd"),
	"mq9": preload("res://scripts/aircraft/models/mq9.gd"),
	"wingloong": preload("res://scripts/aircraft/models/wingloong.gd"),
	"shahed129": preload("res://scripts/aircraft/models/shahed129.gd"),
	"orion": preload("res://scripts/aircraft/models/orion.gd"),
	"bell206": preload("res://scripts/aircraft/models/bell206.gd"),
}

static func _db() -> Dictionary:
	var out := {}
	for id in MODELS:
		out[id] = (MODELS[id] as GDScript).call("spec")
	return out

## The model file's own drawing for airframe `id`, if it has one: called by
## `JetFactory.build` after the shared airframe is built.
static var _details := {}

static func details_of(id: String) -> GDScript:
	if not _details.has(id):
		var sc: GDScript = MODELS.get(id, null)
		var has := false
		if sc != null:
			for md in sc.get_script_method_list():
				if String(md["name"]) == "details":
					has = true
		_details[id] = sc if has else null
	return _details[id]
