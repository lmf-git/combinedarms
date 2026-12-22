class_name Firearm
## What a man on foot carries, and what happens when he pulls the trigger.
##
## The walker had a list of three "weapons" that were one carbine with the
## numbers changed: the same box in the hands, the same report, the same single
## round. Everything here is a weapon in its own right -- its own shape, its own
## sound, its own way of feeding -- and it is shared: the player and the AI
## rifleman fire through the same function, so a round does the same thing
## whoever sent it.
##
## Weapon space: the muzzle points down -Z and the origin sits on the bore line
## above the pistol grip, which is where the trigger hand closes.

const KIT := [
	{"id": "carbine", "name": "M4A1 CARBINE", "mag": 30, "spare": 5, "cd": 0.082,
		"auto": true, "dmg": 26.0, "muzzle": 880.0, "pellets": 1,
		"hip": 0.020, "ads": 0.0016, "fov": 46.0, "reload": 2.2, "kick": 0.011,
		"side": 0.006, "sound": "carbine", "db": -3.0, "work": "bolt",
		"len": 0.46, "stock": 0.24, "mag_len": 0.17, "sight": 0.085, "dot": true,
		"grip_l": Vector3(0.0, -0.045, -0.27), "move": 1.0, "reach": 38.0},
	{"id": "smg", "name": "MP7 SMG", "mag": 40, "spare": 4, "cd": 0.063,
		"auto": true, "dmg": 17.0, "muzzle": 620.0, "pellets": 1,
		"hip": 0.016, "ads": 0.0032, "fov": 54.0, "reload": 1.8, "kick": 0.007,
		"side": 0.006, "sound": "smg", "db": -5.0, "work": "bolt",
		"len": 0.26, "stock": 0.20, "mag_len": 0.20, "sight": 0.075, "dot": true,
		"grip_l": Vector3(0.0, -0.085, -0.15), "move": 1.08, "reach": 16.0},
	{"id": "shotgun", "name": "M870 SHOTGUN", "mag": 6, "spare": 18, "cd": 0.82,
		"auto": false, "dmg": 13.0, "muzzle": 400.0, "pellets": 9,
		"hip": 0.044, "ads": 0.034, "fov": 58.0, "reload": 0.52, "kick": 0.050,
		"side": 0.012, "sound": "shotgun", "db": 0.0, "work": "pump", "cycle": "pump",
		"len": 0.52, "stock": 0.26, "mag_len": 0.0, "sight": 0.0300, "dot": false,
		"shells": true, "ball_d": 0.0084,
		"grip_l": Vector3(0.0, -0.05, -0.30), "move": 0.97, "reach": 12.0},
	{"id": "dmr", "name": "M110 MARKSMAN", "mag": 10, "spare": 4, "cd": 0.30,
		"auto": false, "dmg": 64.0, "muzzle": 930.0, "pellets": 1,
		"hip": 0.034, "ads": 0.0004, "fov": 15.0, "reload": 2.9, "kick": 0.030,
		"side": 0.008, "sound": "dmr", "db": -1.0, "work": "bolt",
		"len": 0.62, "stock": 0.27, "mag_len": 0.12, "sight": 0.095, "scope": true, "zoom_max": 2.5,
		"grip_l": Vector3(0.0, -0.045, -0.30), "move": 0.92, "reach": 80.0},
	{"id": "pistol", "name": "M17 PISTOL", "mag": 17, "spare": 3, "cd": 0.13,
		"auto": false, "dmg": 21.0, "muzzle": 375.0, "pellets": 1,
		"hip": 0.018, "ads": 0.0050, "fov": 60.0, "reload": 1.4, "kick": 0.018,
		"side": 0.008, "sound": "pistol", "db": -5.0, "work": "bolt",
		"len": 0.14, "stock": 0.0, "mag_len": 0.0, "sight": 0.0400, "dot": false,
		"hand": true,
		"grip_l": Vector3(-0.035, -0.075, 0.035), "move": 1.1, "reach": 14.0},
	# What a man on foot has for the things a rifle does nothing to. A tube
	# on the shoulder: one round up the spout, slow to reload, and heavy.
	{"id": "law", "name": "AT4 ROCKET", "mag": 1, "spare": 3, "cd": 0.6,
		"auto": false, "dmg": 110.0, "muzzle": 150.0, "pellets": 1,
		"hip": 0.030, "ads": 0.004, "fov": 40.0, "reload": 3.6, "kick": 0.060,
		"side": 0.010, "sound": "launch", "db": -2.0, "work": "bolt",
		"len": 0.55, "stock": 0.0, "mag_len": 0.0, "sight": 0.085, "dot": false,
		"launcher": "rocket",
		"grip_l": Vector3(0.0, -0.075, -0.22), "move": 0.86, "reach": 150.0},
	{"id": "stinger", "name": "STINGER SAM", "mag": 1, "spare": 2, "cd": 0.6,
		"auto": false, "dmg": 150.0, "muzzle": 30.0, "pellets": 1,
		"hip": 0.030, "ads": 0.004, "fov": 30.0, "reload": 4.4, "kick": 0.050,
		"side": 0.010, "sound": "launch", "db": -2.0, "work": "bolt",
		"len": 0.75, "stock": 0.0, "mag_len": 0.0, "sight": 0.095, "dot": false,
		"launcher": "sam",
		"grip_l": Vector3(0.0, -0.075, -0.24), "move": 0.84, "reach": 4000.0},
	# Added to the end, never between: a man's slots and every round count he
	# carries are kept by where a weapon sits in this table.
	{"id": "ak", "name": "AK-74M RIFLE", "mag": 30, "spare": 5, "cd": 0.092,
		"auto": true, "dmg": 28.0, "muzzle": 900.0, "pellets": 1,
		"hip": 0.022, "ads": 0.0019, "fov": 46.0, "reload": 2.4, "kick": 0.014,
		"side": 0.008, "sound": "carbine", "db": -2.0, "work": "bolt",
		"len": 0.48, "stock": 0.25, "mag_len": 0.19, "sight": 0.085, "dot": true,
		"grip_l": Vector3(0.0, -0.045, -0.28), "move": 0.98, "reach": 40.0},
	{"id": "scar", "name": "SCAR-H BATTLE RIFLE", "mag": 20, "spare": 5, "cd": 0.10,
		"auto": true, "dmg": 38.0, "muzzle": 800.0, "pellets": 1,
		"hip": 0.024, "ads": 0.0015, "fov": 44.0, "reload": 2.5, "kick": 0.022,
		"side": 0.009, "sound": "dmr", "db": -2.0, "work": "bolt",
		"len": 0.50, "stock": 0.26, "mag_len": 0.13, "sight": 0.088, "dot": true,
		"grip_l": Vector3(0.0, -0.045, -0.29), "move": 0.96, "reach": 55.0},
	{"id": "vector", "name": "VECTOR SMG", "mag": 25, "spare": 5, "cd": 0.05,
		"auto": true, "dmg": 19.0, "muzzle": 400.0, "pellets": 1,
		"hip": 0.017, "ads": 0.0036, "fov": 54.0, "reload": 1.9, "kick": 0.006,
		"side": 0.006, "sound": "smg", "db": -5.0, "work": "bolt",
		"len": 0.24, "stock": 0.18, "mag_len": 0.18, "sight": 0.075, "dot": true,
		"grip_l": Vector3(0.0, -0.085, -0.14), "move": 1.08, "reach": 15.0},
	# a hundred rounds in the box under it, and slow on its feet
	{"id": "lmg", "name": "M249 SAW", "mag": 100, "spare": 2, "cd": 0.072,
		"auto": true, "dmg": 24.0, "muzzle": 915.0, "pellets": 1,
		"hip": 0.034, "ads": 0.0028, "fov": 48.0, "reload": 5.2, "kick": 0.012,
		"side": 0.010, "sound": "carbine", "db": -1.0, "work": "bolt",
		"len": 0.52, "stock": 0.24, "mag_len": 0.10, "sight": 0.088, "dot": true,
		"box": true,
		"grip_l": Vector3(0.0, -0.05, -0.30), "move": 0.86, "reach": 45.0},
	# a bolt between every shot, and one shot is usually all it takes
	{"id": "sniper", "name": "M2010 SNIPER", "mag": 5, "spare": 5, "cd": 1.25,
		"auto": false, "dmg": 140.0, "muzzle": 870.0, "pellets": 1,
		"hip": 0.05, "ads": 0.0002, "fov": 12.0, "reload": 3.4, "kick": 0.060,
		"side": 0.006, "sound": "dmr", "db": 2.0, "work": "bolt", "cycle": "bolt",
		"len": 0.70, "stock": 0.28, "mag_len": 0.08, "sight": 0.10, "scope": true, "zoom_max": 3.0,
		"grip_l": Vector3(0.0, -0.045, -0.33), "move": 0.88, "reach": 120.0},
	{"id": "glock", "name": "G18 MACHINE PISTOL", "mag": 33, "spare": 3, "cd": 0.05,
		"auto": true, "dmg": 17.0, "muzzle": 375.0, "pellets": 1,
		"hip": 0.024, "ads": 0.0080, "fov": 60.0, "reload": 1.5, "kick": 0.016,
		"side": 0.011, "sound": "pistol", "db": -5.0, "work": "bolt",
		"len": 0.14, "stock": 0.0, "mag_len": 0.0, "sight": 0.0390, "dot": false,
		"hand": true,
		"grip_l": Vector3(-0.035, -0.075, 0.035), "move": 1.1, "reach": 14.0},
	# Six 40 mm rounds in a drum, loaded one at a time. They arc, they arm
	# after ten metres, and they burst; a round that hits something closer
	# than that is a lump of metal and nothing more.
	# A 60 mm light mortar: set up on the ground and laid on a fire mission
	# plotted on the map, eighty to eight hundred metres off, the round in the
	# air for as long as a real one would be (`MortarTube`). Not for anything
	# in front of you.
	{"id": "mortar", "name": "M224 60 mm MORTAR", "mag": 1, "spare": 9, "cd": 0.8,
		"auto": false, "dmg": 0.0, "muzzle": 110.0, "pellets": 1,
		"hip": 0.030, "ads": 0.004, "fov": 44.0, "reload": 2.2, "kick": 0.040,
		"side": 0.010, "sound": "shotgun", "db": -4.0, "work": "bolt",
		"len": 0.80, "stock": 0.0, "mag_len": 0.0, "sight": 0.085, "dot": false,
		"launcher": "mortar",
		"grip_l": Vector3(0.0, -0.075, -0.30), "move": 0.82, "reach": 800.0},
	{"id": "gl", "name": "MGL GRENADE LAUNCHER", "mag": 6, "spare": 12, "cd": 0.55,
		"auto": false, "dmg": 60.0, "muzzle": 76.0, "pellets": 1,
		# (the reload is one round; the drum is swung out before and home after)
		"hip": 0.030, "ads": 0.005, "fov": 44.0, "reload": 0.62, "kick": 0.050,
		"side": 0.010, "sound": "shotgun", "db": -6.0, "work": "pump", "cycle": "",
		"len": 0.40, "stock": 0.16, "mag_len": 0.0, "sight": 0.085,
		# the reflex sight on its rail (`GunModel.sights`) has a dot in it
		"dot": true,
		"launcher": "gl", "shells": true, "swing_drum": true,
		"foregrip": Vector3(0.0, -0.024, -0.250),
		"grip_l": Vector3(0.0, -0.075, -0.250), "move": 0.92, "reach": 300.0},
	# Half an inch across and a kilometre of reach. Ten rounds, one at a time,
	# each of which goes through the wall, the car and the man behind them;
	# and nobody runs anywhere carrying it.
	{"id": "fifty", "name": "M107 .50 CAL", "mag": 10, "spare": 3, "cd": 0.55,
		"auto": false, "dmg": 240.0, "muzzle": 853.0, "pellets": 1,
		"hip": 0.075, "ads": 0.0002, "fov": 12.0, "reload": 4.2, "kick": 0.095,
		"side": 0.010, "sound": "dmr", "db": 5.0, "work": "bolt",
		"brake": true,
		"len": 0.86, "stock": 0.30, "mag_len": 0.13, "sight": 0.10, "scope": true, "zoom_max": 3.0,
		"grip_l": Vector3(0.0, -0.05, -0.33), "move": 0.76, "reach": 160.0},
	# A shotgun that does not stop: gas operated, fully automatic, fed from a
	# straight box of eight (or, with the bigger magazine, a twenty round
	# drum). Five shells a second of buckshot and a kick it keeps
	# down by sheer weight -- and nothing at all past a street's width.
	{"id": "aa20", "name": "AA-20 AUTO SHOTGUN", "mag": 8, "spare": 6, "cd": 0.2,
		"auto": true, "dmg": 11.0, "muzzle": 400.0, "pellets": 8,
		"hip": 0.046, "ads": 0.036, "fov": 56.0, "reload": 3.1, "kick": 0.030,
		"side": 0.012, "sound": "shotgun", "db": -1.0, "work": "bolt",
		"len": 0.46, "stock": 0.24, "mag_len": 0.10, "sight": 0.088, "dot": true,
		"ball_d": 0.0084,
		"grip_l": Vector3(0.0, -0.05, -0.27), "move": 0.93, "reach": 13.0},
	# The JUGGERNAUT's gun, from the kill streak and nowhere else: six barrels,
	# a motor and a belt from the pack on his back. Not a weapon to aim so
	# much as to point, and there is no reloading it.
	{"id": "minigun", "name": "M134 MINIGUN", "mag": 500, "spare": 0, "cd": 0.025,
		"auto": true, "dmg": 24.0, "muzzle": 853.0, "pellets": 1,
		"hip": 0.030, "ads": 0.012, "fov": 58.0, "reload": 9.0, "kick": 0.004,
		"side": 0.009, "sound": "carbine", "db": 3.0, "work": "bolt",
		"len": 0.70, "stock": 0.0, "mag_len": 0.0, "sight": 0.12, "dot": false,
		"box": true, "streak": true,
		"grip_l": Vector3(0.0, 0.10, -0.20), "move": 0.80, "reach": 40.0},
	# A flamethrower: a wand with a tank under it, fifteen metres of burning
	# fuel that rises as it goes and lights the ground where it comes down
	# (`Flame`). It goes round nothing and through nothing, and it is empty
	# in six seconds.
	{"id": "flamer", "name": "M2 FLAMETHROWER", "mag": 120, "spare": 2, "cd": 0.05,
		"auto": true, "dmg": 0.0, "muzzle": 17.0, "pellets": 1,
		"hip": 0.030, "ads": 0.020, "fov": 60.0, "reload": 3.6, "kick": 0.004,
		"side": 0.004, "sound": "shotgun", "db": -6.0, "work": "bolt",
		"len": 0.78, "stock": 0.20, "mag_len": 0.0, "sight": 0.07, "dot": false,
		"flame": true, "foregrip": Vector3(0.0, -0.016, -0.34),
		"grip_l": Vector3(0.0, -0.063, -0.34), "move": 0.86, "reach": 15.0},
	# The sidearms. Every class carries one in the third slot and picks which
	# on the deploy screen (`DeployMenu`); each can be given a red dot on the
	# slide, a suppressor and a longer magazine on the gunsmith.
	# Seven rounds of .45: slow, heavy, and it puts a man down.
	{"id": "m1911", "name": "M1911A1 .45", "mag": 7, "spare": 4, "cd": 0.16,
		"auto": false, "dmg": 30.0, "muzzle": 253.0, "pellets": 1,
		"hip": 0.020, "ads": 0.0055, "fov": 60.0, "reload": 1.5, "kick": 0.026,
		"side": 0.010, "sound": "pistol", "db": -4.0, "work": "bolt",
		"len": 0.15, "stock": 0.0, "mag_len": 0.0, "sight": 0.0375, "dot": false,
		"hand": true,
		"grip_l": Vector3(-0.035, -0.075, 0.035), "move": 1.1, "reach": 14.0},
	# Half an inch of magnum out of a hand gun: two hands, a long pause between
	# shots, and it goes through a door and the man behind it.
	{"id": "deagle", "name": "DESERT EAGLE .50", "mag": 7, "spare": 3, "cd": 0.30,
		"auto": false, "dmg": 52.0, "muzzle": 470.0, "pellets": 1,
		"hip": 0.026, "ads": 0.0050, "fov": 58.0, "reload": 1.8, "kick": 0.052,
		"side": 0.018, "sound": "pistol", "db": -1.0, "work": "bolt",
		"len": 0.20, "stock": 0.0, "mag_len": 0.0, "sight": 0.0600, "dot": false,
		"hand": true,
		"grip_l": Vector3(-0.035, -0.075, 0.035), "move": 1.06, "reach": 20.0},
	# Six in the cylinder, loaded six at a time from a speed loader. No can
	# goes on a revolver: the gap at the cylinder lets the noise out anyway.
	{"id": "revolver", "name": ".357 REVOLVER", "mag": 6, "spare": 4, "cd": 0.26,
		"auto": false, "dmg": 40.0, "muzzle": 440.0, "pellets": 1,
		"hip": 0.022, "ads": 0.0045, "fov": 60.0, "reload": 2.4, "kick": 0.036,
		"side": 0.012, "sound": "pistol", "db": -2.0, "work": "bolt",
		"revolver": true,
		"len": 0.17, "stock": 0.0, "mag_len": 0.0, "sight": 0.0390, "dot": false,
		"hand": true,
		"grip_l": Vector3(-0.035, -0.075, 0.035), "move": 1.1, "reach": 18.0},
	# Small, light, eight rounds of 9x18: what an officer on the other side
	# carries.
	{"id": "makarov", "name": "PM MAKAROV", "mag": 8, "spare": 4, "cd": 0.13,
		"auto": false, "dmg": 18.0, "muzzle": 315.0, "pellets": 1,
		"hip": 0.017, "ads": 0.0055, "fov": 60.0, "reload": 1.3, "kick": 0.015,
		"side": 0.008, "sound": "pistol", "db": -6.0, "work": "bolt",
		"len": 0.12, "stock": 0.0, "mag_len": 0.0, "sight": 0.0370, "dot": false,
		"hand": true,
		"grip_l": Vector3(-0.035, -0.075, 0.035), "move": 1.12, "reach": 12.0},
	# Twenty small fast rounds that go through soft armour and a car door.
	{"id": "fiveseven", "name": "FIVE-SEVEN", "mag": 20, "spare": 3, "cd": 0.11,
		"auto": false, "dmg": 19.0, "muzzle": 650.0, "pellets": 1,
		"hip": 0.017, "ads": 0.0045, "fov": 60.0, "reload": 1.5, "kick": 0.012,
		"side": 0.007, "sound": "pistol", "db": -5.0, "work": "bolt",
		"len": 0.15, "stock": 0.0, "mag_len": 0.0, "sight": 0.0430, "dot": false,
		"hand": true,
		"grip_l": Vector3(-0.035, -0.075, 0.035), "move": 1.1, "reach": 18.0},
	{"id": "qsz92", "name": "QSZ-92", "mag": 15, "spare": 3, "cd": 0.13,
		"auto": false, "dmg": 20.0, "muzzle": 350.0, "pellets": 1,
		"hip": 0.018, "ads": 0.0050, "fov": 60.0, "reload": 1.4, "kick": 0.017,
		"side": 0.008, "sound": "pistol", "db": -5.0, "work": "bolt",
		"len": 0.14, "stock": 0.0, "mag_len": 0.0, "sight": 0.0395, "dot": false,
		"hand": true,
		"grip_l": Vector3(-0.035, -0.075, 0.035), "move": 1.1, "reach": 14.0},
	# The RPG-7: the warhead rides out of the front of the tube until it is
	# fired ("warhead"), leaves at a walking pace for a rocket, and its own
	# motor lights a dozen metres out and takes it to three hundred a second.
	{"id": "rpg", "name": "RPG-7", "mag": 1, "spare": 3, "cd": 0.6,
		"auto": false, "dmg": 120.0, "muzzle": 117.0, "pellets": 1,
		"hip": 0.034, "ads": 0.005, "fov": 38.0, "reload": 4.0, "kick": 0.065,
		"side": 0.012, "sound": "launch", "db": -1.0, "work": "bolt",
		"len": 0.62, "stock": 0.0, "mag_len": 0.0, "sight": 0.085, "dot": false,
		"launcher": "rocket", "warhead": true,
		"grip_l": Vector3(0.0, -0.08, -0.20), "move": 0.87, "reach": 200.0},
	# --- the older ones (`guns/classic.gd`) ---
	# Bolt actions: a round, then the bolt up, back, forward and down.
	# The Mosin-Nagant: five rounds off a clip, a long heavy rifle, and a
	# 7.62x54R that drops a man at any range he can be seen at.
	{"id": "mosin", "name": "MOSIN-NAGANT M91/30", "mag": 5, "spare": 6, "cd": 1.35,
		"auto": false, "dmg": 92.0, "muzzle": 865.0, "pellets": 1,
		"hip": 0.05, "ads": 0.0004, "fov": 50.0, "reload": 3.2, "kick": 0.052,
		"side": 0.008, "sound": "dmr", "db": 1.0, "work": "bolt", "cycle": "bolt",
		"len": 0.80, "stock": 0.30, "mag_len": 0.0, "sight": 0.026, "dot": false,
		"clip": 5,
		"grip_l": Vector3(0.0, -0.045, -0.36), "move": 0.92, "reach": 100.0},
	# The Lee-Enfield: ten rounds and the quickest bolt there was.
	{"id": "enfield", "name": "LEE-ENFIELD No.4", "mag": 10, "spare": 5, "cd": 0.85,
		"auto": false, "dmg": 84.0, "muzzle": 745.0, "pellets": 1,
		"hip": 0.045, "ads": 0.0005, "fov": 50.0, "reload": 3.0, "kick": 0.045,
		"side": 0.008, "sound": "dmr", "db": 0.0, "work": "bolt", "cycle": "bolt",
		"len": 0.70, "stock": 0.30, "mag_len": 0.0, "sight": 0.026, "dot": false,
		"clip": 5,
		"grip_l": Vector3(0.0, -0.045, -0.33), "move": 0.93, "reach": 90.0},
	# Vietnam. The M16A1: twenty rounds, light, fast, and a carrying handle
	# the sights are in.
	{"id": "m16a1", "name": "M16A1 RIFLE", "mag": 20, "spare": 7, "cd": 0.075,
		"auto": true, "dmg": 25.0, "muzzle": 990.0, "pellets": 1,
		"hip": 0.021, "ads": 0.0017, "fov": 48.0, "reload": 2.2, "kick": 0.012,
		"side": 0.007, "sound": "carbine", "db": -2.0, "work": "bolt",
		"len": 0.58, "stock": 0.26, "mag_len": 0.12, "sight": 0.070, "dot": false,
		"grip_l": Vector3(0.0, -0.040, -0.30), "move": 0.99, "reach": 45.0},
	# The M14: wood, 7.62 and twenty rounds, and a handful on automatic.
	{"id": "m14", "name": "M14 RIFLE", "mag": 20, "spare": 5, "cd": 0.10,
		"auto": true, "dmg": 40.0, "muzzle": 850.0, "pellets": 1,
		"hip": 0.028, "ads": 0.0012, "fov": 46.0, "reload": 2.7, "kick": 0.026,
		"side": 0.011, "sound": "dmr", "db": -1.0, "work": "bolt",
		"len": 0.66, "stock": 0.28, "mag_len": 0.10, "sight": 0.044, "dot": false,
		"grip_l": Vector3(0.0, -0.040, -0.32), "move": 0.93, "reach": 60.0},
	# The AK-47: thirty of the heavier 7.62x39, wood, and it always fires.
	{"id": "ak47", "name": "AK-47 RIFLE", "mag": 30, "spare": 5, "cd": 0.10,
		"auto": true, "dmg": 33.0, "muzzle": 715.0, "pellets": 1,
		"hip": 0.024, "ads": 0.0022, "fov": 46.0, "reload": 2.5, "kick": 0.019,
		"side": 0.011, "sound": "carbine", "db": -1.0, "work": "bolt",
		"len": 0.48, "stock": 0.25, "mag_len": 0.19, "sight": 0.060, "dot": false,
		"grip_l": Vector3(0.0, -0.045, -0.28), "move": 0.97, "reach": 38.0},
	# The M60: a belt of 7.62 from the box on its side, and a bipod.
	{"id": "m60", "name": "M60 MACHINE GUN", "mag": 100, "spare": 2, "cd": 0.10,
		"auto": true, "dmg": 36.0, "muzzle": 853.0, "pellets": 1,
		"hip": 0.040, "ads": 0.0030, "fov": 48.0, "reload": 6.0, "kick": 0.016,
		"side": 0.012, "sound": "dmr", "db": 1.0, "work": "bolt",
		"len": 0.70, "stock": 0.26, "mag_len": 0.0, "sight": 0.074, "dot": false,
		"box": true,
		"grip_l": Vector3(0.0, -0.040, -0.30), "move": 0.82, "reach": 60.0},
	# The M79: one 40 mm grenade at a time, broken open and loaded by hand.
	{"id": "m79", "name": "M79 GRENADE LAUNCHER", "mag": 1, "spare": 14, "cd": 0.5,
		"auto": false, "dmg": 60.0, "muzzle": 76.0, "pellets": 1,
		"hip": 0.030, "ads": 0.005, "fov": 46.0, "reload": 1.6, "kick": 0.050,
		"side": 0.010, "sound": "shotgun", "db": -6.0, "work": "bolt", "cycle": "",
		"len": 0.42, "stock": 0.26, "mag_len": 0.0, "sight": 0.090, "dot": false,
		"launcher": "gl", "shells": true, "break": true,
		"grip_l": Vector3(0.0, -0.045, -0.13), "move": 0.96, "reach": 300.0},
	# The Cold War. The FAL and the G3: twenty rounds of 7.62 NATO apiece,
	# the right arm of half the armies there were.
	{"id": "fal", "name": "FN FAL", "mag": 20, "spare": 5, "cd": 0.09,
		"auto": true, "dmg": 39.0, "muzzle": 840.0, "pellets": 1,
		"hip": 0.026, "ads": 0.0014, "fov": 46.0, "reload": 2.6, "kick": 0.024,
		"side": 0.010, "sound": "dmr", "db": -1.0, "work": "bolt",
		"len": 0.58, "stock": 0.26, "mag_len": 0.10, "sight": 0.050, "dot": false,
		"grip_l": Vector3(0.0, -0.040, -0.30), "move": 0.94, "reach": 60.0},
	{"id": "g3", "name": "HK G3", "mag": 20, "spare": 5, "cd": 0.10,
		"auto": true, "dmg": 39.0, "muzzle": 800.0, "pellets": 1,
		"hip": 0.026, "ads": 0.0014, "fov": 46.0, "reload": 2.6, "kick": 0.025,
		"side": 0.010, "sound": "dmr", "db": -1.0, "work": "bolt",
		"len": 0.56, "stock": 0.26, "mag_len": 0.10, "sight": 0.050, "dot": false,
		"grip_l": Vector3(0.0, -0.040, -0.30), "move": 0.94, "reach": 60.0},
	# The Uzi: a box of 9 mm through the grip, small enough to go anywhere.
	{"id": "uzi", "name": "UZI SMG", "mag": 32, "spare": 4, "cd": 0.10,
		"auto": true, "dmg": 18.0, "muzzle": 400.0, "pellets": 1,
		"hip": 0.017, "ads": 0.0040, "fov": 54.0, "reload": 1.9, "kick": 0.008,
		"side": 0.008, "sound": "smg", "db": -4.0, "work": "bolt",
		"len": 0.26, "stock": 0.22, "mag_len": 0.14, "sight": 0.040, "dot": false,
		"grip_l": Vector3(0.0, -0.040, -0.17), "move": 1.07, "reach": 15.0},
	# The Dragunov: ten rounds of 7.62x54R as fast as the trigger is pulled,
	# and the PSO glass on its side mount.
	{"id": "svd", "name": "SVD DRAGUNOV", "mag": 10, "spare": 4, "cd": 0.28,
		"auto": false, "dmg": 78.0, "muzzle": 830.0, "pellets": 1,
		"hip": 0.036, "ads": 0.0004, "fov": 15.0, "reload": 2.9, "kick": 0.034,
		"side": 0.009, "sound": "dmr", "db": 0.0, "work": "bolt",
		"len": 0.74, "stock": 0.28, "mag_len": 0.11, "sight": 0.095, "scope": true, "zoom_max": 2.5,
		"grip_l": Vector3(0.0, -0.040, -0.32), "move": 0.92, "reach": 90.0},
	# The RPK: an AK with a long heavy barrel, a bipod and a forty.
	{"id": "rpk", "name": "RPK MACHINE GUN", "mag": 40, "spare": 5, "cd": 0.10,
		"auto": true, "dmg": 33.0, "muzzle": 745.0, "pellets": 1,
		"hip": 0.032, "ads": 0.0024, "fov": 48.0, "reload": 2.8, "kick": 0.015,
		"side": 0.010, "sound": "carbine", "db": -1.0, "work": "bolt",
		"len": 0.62, "stock": 0.25, "mag_len": 0.23, "sight": 0.060, "dot": false,
		"grip_l": Vector3(0.0, -0.045, -0.30), "move": 0.90, "reach": 45.0},
	# A recurve bow. An arrow on the string, loosed with no sound to speak of
	# and nothing to see but the arrow; slow enough to be seen going, and to
	# drop a long way over a hundred metres. It stays where it lands
	# (`Arrows`). Each one is nocked by hand.
	{"id": "bow", "name": "RECURVE BOW", "mag": 1, "spare": 24, "cd": 0.4,
		"auto": false, "dmg": 70.0, "muzzle": 68.0, "pellets": 1,
		"hip": 0.030, "ads": 0.0030, "fov": 54.0, "reload": 0.95, "kick": 0.010,
		"side": 0.006, "sound": "suppressed", "db": -14.0, "work": "bolt", "cycle": "",
		"len": 0.70, "stock": 0.0, "mag_len": 0.0, "sight": 0.012, "dot": false,
		"bow": true,
		"grip_l": Vector3(0.0, -0.04, -0.63), "move": 1.02, "reach": 60.0},
]


## Every hand gun on the table, for the sidearm slot.
const SIDEARMS := ["pistol", "glock", "m1911", "deagle", "revolver", "makarov", "fiveseven", "qsz92"]

## A hand gun's sights: the slide's own, or a red dot sat on it.
const HAND_SIGHTS := ["irons", "dot"]

## The sidearm a class carries: the M17 unless it has been changed.
static func sidearm_of(c: Dictionary) -> String:
	var id := String(c.get("side", "pistol"))
	return id if SIDEARMS.has(id) else "pistol"

## The loadouts a man can deploy with. Each is a starting point: the gunsmith
## on the deploy screen changes any of it, and what it is changed to is what
## he carries for the rest of the session.
const CLASSES := [
	{"id": "assault", "equip": "claymore", "name": "ASSAULT", "primary": "carbine", "second": "smg",
		"sight": "dot", "quiet": false, "grip": true, "mag": false,
		"note": "Carbine and a submachine gun. The one that does everything."},
	{"id": "at", "equip": "mine", "name": "ANTI-ARMOUR", "primary": "carbine", "second": "law",
		"sight": "dot", "quiet": false, "grip": false, "mag": false,
		"note": "A carbine and three rockets. Two will stop a tank, one anything lighter."},
	{"id": "aa", "equip": "claymore", "name": "AIR DEFENCE", "primary": "smg", "second": "stinger",
		"sight": "dot", "quiet": false, "grip": false, "mag": false,
		"note": "A shoulder-launched missile. Hold the sights on an aircraft until it locks."},
	{"id": "marksman", "equip": "claymore", "name": "MARKSMAN", "primary": "dmr", "second": "smg",
		"sight": "scope", "quiet": true, "grip": false, "mag": false,
		"note": "The long rifle, suppressed, and something for the stairs."},
	{"id": "breacher", "equip": "c4", "name": "BREACHER", "primary": "shotgun", "second": "smg",
		"sight": "irons", "quiet": false, "grip": true, "mag": true,
		"note": "For going through doors. Useless across a square."},
	{"id": "mortarman", "equip": "mine", "name": "INDIRECT FIRE", "primary": "carbine", "second": "mortar",
		"sight": "2x", "quiet": false, "grip": false, "mag": false,
		"note": "A 60 mm mortar. Fire to set it up on the ground, RMB to plot a fire mission on the map (80–820 m), fire to drop rounds on it. Knocks buildings down."},
	{"id": "grenadier", "equip": "c4", "name": "GRENADIER", "primary": "carbine", "second": "gl",
		"sight": "2x", "quiet": false, "grip": false, "mag": false,
		"note": "Six rounds of 40 mm in a drum: over the wall, through the window, into the yard."},
	{"id": "support", "equip": "claymore", "name": "SUPPORT", "primary": "lmg", "second": "glock",
		"sight": "acog", "quiet": false, "grip": true, "mag": false,
		"note": "A hundred rounds before you change the box. Keeps their heads down."},
	{"id": "sniper", "equip": "claymore", "name": "SNIPER", "primary": "sniper", "second": "vector",
		"sight": "scope", "quiet": true, "grip": false, "mag": false,
		"note": "One round, one man, a bolt in between. Something quick for when they get close."},
	{"id": "pyro", "equip": "c4", "name": "FLAMETHROWER", "primary": "flamer", "second": "smg",
		"sight": "irons", "quiet": false, "grip": false, "mag": false,
		"note": "Fifteen metres of fire. Burns whoever is in front of it and the ground they stand on, round no corners."},
	# the older ones: a turn-bolt, Vietnam, the Cold War, and a bow
	{"id": "boltman", "equip": "claymore", "name": "BOLT ACTION", "primary": "mosin", "second": "uzi",
		"sight": "irons", "quiet": false, "grip": false, "mag": false,
		"note": "A Mosin-Nagant: five rounds, a bolt between each, and any one of them is enough."},
	{"id": "vietnam", "equip": "claymore", "name": "VIETNAM", "primary": "m16a1", "second": "m79",
		"sight": "irons", "quiet": false, "grip": false, "mag": false,
		"note": "An M16A1 and the M79 \"thumper\": one 40 mm grenade at a time, broken open and loaded by hand."},
	{"id": "coldwar", "equip": "mine", "name": "COLD WAR", "primary": "fal", "second": "uzi",
		"sight": "irons", "quiet": false, "grip": false, "mag": false,
		"note": "Twenty rounds of 7.62 NATO in an FN FAL, and an Uzi for inside."},
	{"id": "hunter", "equip": "claymore", "name": "HUNTER", "primary": "bow", "second": "uzi",
		"sight": "irons", "quiet": true, "grip": false, "mag": false,
		"note": "A recurve bow: silent, slow, and the arrow drops. Aim high past fifty metres."},
	{"id": "amr", "name": "ANTI-MATERIEL", "primary": "fifty", "second": "smg",
		"sight": "scope", "quiet": false, "grip": false, "mag": false,
		"note": "A .50 rifle. It goes through walls, cars and whoever is standing behind them."},
]
## Iron sights, a red dot, a 2x, a 4x prism and the long glass. The three
## magnified ones are looked through: the view closes down to the glass.
const SIGHTS := ["irons", "dot", "2x", "acog", "scope"]
const SIGHT_NAMES := {"irons": "Iron sights — widest view", "dot": "Red dot",
	"2x": "2x scope — a little closer, still quick", "acog": "ACOG 4x — prism, chevron",
	"scope": "Long scope — slow to bring up"}

## How one weapon of a class is set up: its own sight, can, grip and magazine.
##
## A class had one of each, and both its weapons wore them: a scope on the
## rifle was a scope on the submachine gun, and a suppressor on one was a
## suppressor on everything. Each weapon keeps its own now, under the class's
## `fit` by the weapon's name -- so the bench remembers how a rifle was left
## when it is swapped out and back. A weapon nobody has touched starts from
## what the class came with. `make` writes that start down so it can be edited.
static func setup_for(c: Dictionary, id: String, make := false) -> Dictionary:
	var fit: Dictionary = c.get("fit", {})
	if fit.has(id):
		return fit[id]
	var hand: bool = bool(spec(id).get("hand", false))
	var s := {"sight": "irons" if hand else String(c.get("sight", "dot")),
		"quiet": false if hand else bool(c.get("quiet", false)),
		"grip": false if hand else bool(c.get("grip", false)),
		"mag": false if hand else bool(c.get("mag", false)),
		"choke": "none", "slug": false, "load": "buck"}
	if make:
		fit[id] = s
		c["fit"] = fit
	return s

## What a salvo of small arms fire can go through, as metres of wall: see
## `Tracer.pen`. A pistol round stops in a plank; a rifle round goes
## through a partition or one man; the long rifles through a house wall; and
## the .50 through most of what a street is made of.
const PEN := {"pistol": 0.10, "glock": 0.10, "m1911": 0.12, "deagle": 0.30, "revolver": 0.20,
	"makarov": 0.08, "fiveseven": 0.24, "qsz92": 0.10, "smg": 0.14, "vector": 0.12, "shotgun": 0.05,
	"carbine": 0.34, "ak": 0.36, "lmg": 0.34, "scar": 0.50, "dmr": 0.55, "sniper": 0.85,
	"fifty": 1.7, "aa20": 0.05,
	"mosin": 0.70, "enfield": 0.62, "m16a1": 0.32, "m14": 0.50, "ak47": 0.40, "m60": 0.50,
	"fal": 0.50, "g3": 0.50, "uzi": 0.10, "svd": 0.62, "rpk": 0.40, "bow": 0.04}

static func pen_of(g: Dictionary) -> float:
	if g.get("slug", false):
		return 0.30
	if g.has("load_pen"):
		return float(g["load_pen"])
	return float(PEN.get(String(g.get("id", "")), 0.0))

## What goes on the end of a shotgun, and what it does to the pattern.
const CHOKES := ["none", "choke", "duckbill"]
const CHOKE_NAMES := {"none": "Cylinder — the pattern it comes with",
	"choke": "Full choke — a tighter cone, reaches further",
	"duckbill": "Duckbill — a wide flat fan across a doorway"}

## A shotgun is anything that fires more than one ball at a time.
static func is_shotgun(g: Dictionary) -> bool:
	return int(g.get("pellets", 1)) > 1

## A gun that fires shotgun shells, whatever it is loaded with (a slug is
## one pellet, and `is_shotgun` says no to it).
static func shell_gun(g: Dictionary) -> bool:
	return g.has("load") or String(g.get("id", "")) in ["shotgun", "aa20"]

## The colour of a shell's hull, by its load, as makers tell them apart: the
## heavy buck red, the #4 green, birdshot yellow, a slug blue.
const SHELL_COLS := {"buck": Color(0.62, 0.08, 0.07), "buck4": Color(0.10, 0.40, 0.16),
	"bird": Color(0.85, 0.70, 0.12), "slug": Color(0.10, 0.22, 0.58)}

static func shell_col(g: Dictionary) -> Color:
	return SHELL_COLS.get(String(g.get("load", "buck")), SHELL_COLS["buck"])

## How far a vertical fore grip hangs below the fore-end.
const FOREGRIP_LEN := 0.085

## The support hand, and a fore grip, put onto the underside of the fore-end
## the model actually has there. The table's heights were guesses a couple of
## centimetres under it: the grip hung below the handguard on its own, and the
## palm under a bare one held air. Measured from the weapon's side outline
## (see `GunModel.fore_bottom`); left alone where there is nothing to measure.
## Returns `g`, changed in place, so it can be done twice.
static func seat_hand(g: Dictionary) -> Dictionary:
	if g.get("hand", false) or g.has("launcher") or not g.has("grip_l") or not g.has("id") \
			or g.is_read_only():
		return g
	var gl: Vector3 = g["grip_l"]
	if g.has("foregrip"):
		var fg: Vector3 = g["foregrip"]
		var fb: float = GunModel.fore_bottom(String(g["id"]), fg.z)
		if not is_nan(fb) and absf(fb - fg.y) < 0.06:
			# the clamp's top a little up into the handguard
			fg.y = fb - 0.006
			g["foregrip"] = fg
			g["grip_l"] = Vector3(gl.x, fg.y - FOREGRIP_LEN * 0.55, gl.z)
		return g
	var b: float = GunModel.fore_bottom(String(g["id"]), gl.z)
	if not is_nan(b) and absf(b + PALM_UNDER - gl.y) < 0.06:
		g["grip_l"] = Vector3(gl.x, b + PALM_UNDER, gl.z)
	return g

## Where the hand's grip point sits over the surface its palm is under:
## `Pilot._grip_fingers` puts the palm this far below it.
const PALM_UNDER := 0.012

## One weapon as a particular man has it set up: the table entry with his
## sight, grip and magazine worked into the numbers.
## Whether it fires a hand gun's cartridge, short and straight sided: the hand
## guns, and the submachine gun in .45.
static func short_case(id: String) -> bool:
	return id == "vector" or bool(spec(id).get("hand", false))

## Where the line over each weapon's own iron sights is, above the bore's
## datum (`iron_sights.gd` draws them to it, and the eye is put on it). A
## pistol's is a few millimetres over its slide; a rifle's stands clear of its
## rail.
const IRON_Y := {
	"carbine": 0.070, "dmr": 0.072, "scar": 0.074, "ak": 0.060, "smg": 0.068, "vector": 0.068,
	"shotgun": 0.030, "aa20": 0.076, "lmg": 0.086, "fifty": 0.106, "sniper": 0.066,
	"pistol": 0.0400, "glock": 0.0390, "m1911": 0.0375, "makarov": 0.0370, "fiveseven": 0.0430,
	"qsz92": 0.0395, "deagle": 0.0600, "revolver": 0.0390,
	"mosin": 0.026, "enfield": 0.026, "m16a1": 0.070, "m14": 0.044, "ak47": 0.060, "m60": 0.074,
	"fal": 0.050, "g3": 0.050, "uzi": 0.040, "svd": 0.060, "rpk": 0.060,
}

static func fitted(id: String, c: Dictionary) -> Dictionary:
	var g: Dictionary = spec(id).duplicate()
	g["quiet"] = bool(c.get("quiet", false)) and can_suppress(g)
	if g.has("launcher") or g.get("bow", false):
		return g
	if g.get("hand", false):
		_fit_hand(g, c)
		return g
	# only the long scope is variable; the table's is for the rifle as issued
	g.erase("zoom_max")
	match String(c.get("sight", "dot")):
		"irons":
			g["dot"] = false
			g["scope"] = false
			g["fov"] = maxf(float(g["fov"]), 52.0)
			g["sight"] = float(IRON_Y.get(id, minf(float(g["sight"]), 0.05)))
		"scope":
			g["dot"] = false
			g["scope"] = true
			g["reticle"] = "cross"
			g["sight"] = 0.095 if not id in ["sniper", "fifty"] else 0.10
			# a marksman's glass on the marksman's rifle, a 4x on anything else
			g["fov"] = 15.0 if id == "dmr" else (12.0 if id in ["sniper", "fifty"] else 21.0)
			# A variable-power glass: the wheel takes it from the field above to
			# this many times closer (`Walker.scope_fov`).
			g["zoom_max"] = 3.0 if id in ["sniper", "fifty"] else (2.5 if id == "dmr" else 2.0)
		"2x":
			g["dot"] = false
			g["scope"] = true
			g["reticle"] = "ring"
			g["sight"] = 0.088
			g["fov"] = 36.0
		"acog":
			g["dot"] = false
			g["scope"] = true
			g["reticle"] = "chevron"
			g["sight"] = 0.092
			g["fov"] = 19.0
		_:
			g["dot"] = true
			g["scope"] = false
			g["sight"] = maxf(float(g["sight"]), 0.075)
			g["fov"] = clampf(float(g["fov"]), 44.0, 54.0) if id != "dmr" else 40.0
	if c.get("grip", false):
		g["kick"] = float(g["kick"]) * 0.78
		g["side"] = float(g["side"]) * 0.65
		g["move"] = float(g["move"]) * 0.98
		# And there is one on the gun, with the support hand round it. It was
		# the numbers alone: nothing drawn, and the hand left flat under the
		# fore-end where it had been. Hung from the fore-end a little behind
		# where the hand was, so it is no further to reach.
		var gl: Vector3 = g.get("grip_l", Vector3(0.0, -0.05, -0.22))
		if gl.z < -0.12 and id != "minigun":
			var top: float = gl.y - 0.008
			# under the middle of a pump, which it is clamped to
			var fz: float = gl.z + (-0.03 if is_shotgun(g) else 0.06)
			g["foregrip"] = Vector3(0.0, top, fz)
			g["grip_l"] = Vector3(0.0, top - FOREGRIP_LEN * 0.55, fz)
	seat_hand(g)
	if c.get("mag", false) and id == "aa20":
		# the straight box of eight for the twenty-round drum
		g["mag"] = 20
		g["drum"] = true
		g["reload"] = float(g["reload"]) * 1.25
		g["move"] = float(g["move"]) * 0.96
	elif c.get("mag", false):
		g["mag"] = int(g["mag"]) + 2 if g.get("shells", false) else int(float(g["mag"]) * 1.5)
		g["reload"] = float(g["reload"]) * (1.0 if g.get("shells", false) else 1.14)
		g["mag_len"] = float(g["mag_len"]) * 1.4
		g["move"] = float(g["move"]) * 0.98
	if is_shotgun(g):
		_fit_shotgun(g, String(c.get("choke", "none")), load_of(c))
	return g

## A hand gun on the bench: a red dot on the slide, a longer magazine
## standing out of the grip. A grip and a magnified glass are not for it.
static func _fit_hand(g: Dictionary, c: Dictionary) -> void:
	if String(c.get("sight", "irons")) == "dot":
		g["dot"] = true
		# over the slide on its plate, and a little closer to the eye
		g["sight"] = 0.066
		g["fov"] = minf(float(g["fov"]), 56.0)
		g["ads"] = float(g["ads"]) * 0.8
	if c.get("mag", false) and not g.get("revolver", false):
		g["mag"] = int(ceil(float(g["mag"]) * 1.5))
		g["reload"] = float(g["reload"]) * 1.1
		g["move"] = float(g["move"]) * 0.99
		g["ext_mag"] = true

## The muzzle device and the load. A choke squeezes the cone; a duckbill
## flattens it into a fan, wide across and thin up and down, so one shot
## sweeps a doorway or a corridor; a slug is one heavy lead round instead of
## a handful of balls -- no pattern at all, a long reach, and it hits like a
## rifle round the size of a thumb.
## What a shotgun is loaded with: 00 buckshot, nine balls of eight and a
## half millimetres; #4 buckshot, twenty of six; birdshot, a cloud of little
## ones of two and a half that a pattern of them peppers a man with at any
## range and is one ragged hole close up; or a slug.
const LOADS := ["buck", "buck4", "bird", "slug"]
const LOAD_NAMES := {"buck": "00 buckshot — nine heavy balls", "buck4": "#4 buckshot — twenty smaller balls, a fuller pattern",
	"bird": "Birdshot — a cloud of tiny shot, cruel close, little past a room",
	"slug": "Slug — one heavy round, no spread, hits very hard"}

## The load in a loadout's fit (`fit_of`): its "load", or a slug as it used to
## be ticked.
static func load_of(c: Dictionary) -> String:
	var ld: String = String(c.get("load", ""))
	if LOADS.has(ld):
		return ld
	return "slug" if bool(c.get("slug", false)) else "buck"

static func _fit_shotgun(g: Dictionary, choke: String, load_id: String) -> void:
	_fit_choke(g, choke)
	fit_load(g, load_id)

## A shotgun's spec loaded with `load_id` (`LOADS`): here, and a shot from
## another machine drawn as he loaded it.
static func _fit_choke(g: Dictionary, choke: String) -> void:
	g["choke"] = choke
	match choke:
		"choke":
			g["hip"] = float(g["hip"]) * 0.62
			g["ads"] = float(g["ads"]) * 0.5
			g["reach"] = float(g["reach"]) * 1.5
		"duckbill":
			g["pattern"] = Vector2(2.3, 0.32)
			g["hip"] = float(g["hip"]) * 0.95
			g["ads"] = float(g["ads"]) * 0.95

static func fit_load(g: Dictionary, load_id: String) -> void:
	if not LOADS.has(load_id):
		return
	var slug: bool = load_id == "slug"
	g["load"] = load_id
	match load_id:
		"buck4":
			var b9: int = int(g["pellets"])
			g["pellets"] = int(round(float(b9) * 20.0 / 9.0))
			g["dmg"] = float(g["dmg"]) * float(b9) / float(g["pellets"]) * 1.05
			g["ball_d"] = 0.0061
			g["load_pen"] = 0.04
			g["hip"] = float(g["hip"]) * 1.05
		"bird":
			# far more of them, far lighter: the whole charge lighter than
			# buck's, and slowed by the air within a street
			var b0: int = int(g["pellets"])
			g["pellets"] = 30
			g["dmg"] = float(g["dmg"]) * float(b0) / 30.0 * 0.45
			g["ball_d"] = 0.0024
			g["load_pen"] = 0.01
			g["muzzle"] = 380.0
			g["reach"] = float(g["reach"]) * 0.55
			g["hip"] = float(g["hip"]) * 1.15
			g["ads"] = float(g["ads"]) * 1.15
			g["drag"] = 0.006
	if slug:
		var balls: int = int(g["pellets"])
		g["slug"] = true
		g["pellets"] = 1
		g["dmg"] = float(g["dmg"]) * float(balls) * 1.05
		g["muzzle"] = 460.0
		g["hip"] = 0.024
		g["ads"] = 0.0032
		g["kick"] = float(g["kick"]) * 1.3
		g["reach"] = 55.0
		g.erase("pattern")
		g.erase("ball_d")


## What the air takes off each round, per metre at sea level: see
## `Ballistics`. Light, fast pistol and submachine-gun rounds shed speed
## quickly; a heavy rifle bullet and a long sniper's round keep theirs; a
## shotgun pellet is a ball and stops in a couple of hundred metres.
const DRAG := {"carbine": 0.0011, "ak": 0.0012, "scar": 0.0008, "smg": 0.0018,
	"vector": 0.0022, "shotgun": 0.006, "dmr": 0.0008, "sniper": 0.0005,
	"pistol": 0.0022, "glock": 0.0022, "m1911": 0.0026, "deagle": 0.0016, "revolver": 0.0018,
	"makarov": 0.0026, "fiveseven": 0.0014, "qsz92": 0.0022, "lmg": 0.0011, "gl": 0.0006, "fifty": 0.0004,
	"aa20": 0.006,
	"mosin": 0.0007, "enfield": 0.0008, "m16a1": 0.0012, "m14": 0.0008, "ak47": 0.0014, "m60": 0.0008,
	"fal": 0.0008, "g3": 0.0008, "uzi": 0.0024, "svd": 0.0007, "rpk": 0.0014, "bow": 0.0011}

## What each weapon fires, for the range's ballistics page and the round the
## bullet camera rides: the cartridge, the bullet's diameter and length in
## metres, its weight in grains, and the colour of its jacket.
const CAL := {
	"carbine": {"name": "5.56x45 mm M855", "d": 0.0057, "len": 0.023, "gr": 62.0, "col": Color(0.78, 0.52, 0.28)},
	"lmg": {"name": "5.56x45 mm M855", "d": 0.0057, "len": 0.023, "gr": 62.0, "col": Color(0.78, 0.52, 0.28)},
	"smg": {"name": "4.6x30 mm", "d": 0.0046, "len": 0.018, "gr": 31.0, "col": Color(0.70, 0.70, 0.66)},
	"ak": {"name": "5.45x39 mm 7N6", "d": 0.0056, "len": 0.025, "gr": 53.0, "col": Color(0.55, 0.62, 0.40)},
	"scar": {"name": "7.62x51 mm M80", "d": 0.0078, "len": 0.029, "gr": 147.0, "col": Color(0.78, 0.52, 0.28)},
	"dmr": {"name": "7.62x51 mm M118LR", "d": 0.0078, "len": 0.031, "gr": 175.0, "col": Color(0.78, 0.52, 0.28)},
	"sniper": {"name": ".300 Win Mag 220 gr", "d": 0.0078, "len": 0.038, "gr": 220.0, "col": Color(0.80, 0.55, 0.30)},
	"fifty": {"name": ".50 BMG M33", "d": 0.0130, "len": 0.058, "gr": 661.0, "col": Color(0.78, 0.52, 0.28)},
	"pistol": {"name": "9x19 mm", "d": 0.0090, "len": 0.016, "gr": 124.0, "col": Color(0.78, 0.52, 0.28)},
	"glock": {"name": "9x19 mm", "d": 0.0090, "len": 0.016, "gr": 124.0, "col": Color(0.78, 0.52, 0.28)},
	"m1911": {"name": ".45 ACP", "d": 0.0115, "len": 0.017, "gr": 230.0, "col": Color(0.78, 0.52, 0.28)},
	"deagle": {"name": ".50 Action Express", "d": 0.0127, "len": 0.020, "gr": 300.0, "col": Color(0.80, 0.55, 0.30)},
	"revolver": {"name": ".357 Magnum", "d": 0.0091, "len": 0.018, "gr": 158.0, "col": Color(0.72, 0.62, 0.40)},
	"makarov": {"name": "9x18 mm Makarov", "d": 0.0092, "len": 0.014, "gr": 95.0, "col": Color(0.55, 0.62, 0.40)},
	"fiveseven": {"name": "5.7x28 mm", "d": 0.0057, "len": 0.021, "gr": 31.0, "col": Color(0.70, 0.70, 0.66)},
	"qsz92": {"name": "9x19 mm DAP92", "d": 0.0090, "len": 0.016, "gr": 124.0, "col": Color(0.55, 0.62, 0.40)},
	"vector": {"name": ".45 ACP", "d": 0.0115, "len": 0.017, "gr": 230.0, "col": Color(0.78, 0.52, 0.28)},
	"shotgun": {"name": "12 ga 00 buck pellet", "d": 0.0084, "len": 0.0084, "gr": 53.8, "col": Color(0.42, 0.42, 0.44), "ball": true},
	"aa20": {"name": "12 ga 00 buck pellet", "d": 0.0084, "len": 0.0084, "gr": 53.8, "col": Color(0.42, 0.42, 0.44), "ball": true},
	"mosin": {"name": "7.62x54R LPS", "d": 0.0079, "len": 0.032, "gr": 148.0, "col": Color(0.55, 0.62, 0.40)},
	"svd": {"name": "7.62x54R 7N1", "d": 0.0079, "len": 0.032, "gr": 151.0, "col": Color(0.55, 0.62, 0.40)},
	"enfield": {"name": ".303 British Mk VII", "d": 0.0079, "len": 0.031, "gr": 174.0, "col": Color(0.80, 0.55, 0.30)},
	"m16a1": {"name": "5.56x45 mm M193", "d": 0.0057, "len": 0.019, "gr": 55.0, "col": Color(0.78, 0.52, 0.28)},
	"m14": {"name": "7.62x51 mm M80", "d": 0.0078, "len": 0.029, "gr": 147.0, "col": Color(0.78, 0.52, 0.28)},
	"m60": {"name": "7.62x51 mm M80", "d": 0.0078, "len": 0.029, "gr": 147.0, "col": Color(0.78, 0.52, 0.28)},
	"fal": {"name": "7.62x51 mm NATO", "d": 0.0078, "len": 0.029, "gr": 147.0, "col": Color(0.78, 0.52, 0.28)},
	"g3": {"name": "7.62x51 mm NATO", "d": 0.0078, "len": 0.029, "gr": 147.0, "col": Color(0.78, 0.52, 0.28)},
	"ak47": {"name": "7.62x39 mm M43", "d": 0.0079, "len": 0.026, "gr": 123.0, "col": Color(0.55, 0.62, 0.40)},
	"rpk": {"name": "7.62x39 mm M43", "d": 0.0079, "len": 0.026, "gr": 123.0, "col": Color(0.55, 0.62, 0.40)},
	"uzi": {"name": "9x19 mm", "d": 0.0090, "len": 0.016, "gr": 124.0, "col": Color(0.78, 0.52, 0.28)},
	# an arrow: a 400 grain shaft three quarters of a metre long
	"bow": {"name": "Carbon arrow, 400 gr broadhead", "d": 0.0080, "len": 0.75, "gr": 400.0,
		"col": Color(0.15, 0.15, 0.15)},
}

## The bullet's mass in kilograms.
static func mass_of(id: String) -> float:
	return float((CAL.get(id, CAL["carbine"]) as Dictionary)["gr"]) * 6.479891e-5

## How big a round `id` fires is to look at, against a carbine's 5.56: from how
## wide its bullet is and how hard it leaves the barrel. An MP7's comes to
## about 0.7, a 7.62's 1.3, a .50's 2.2. The flash, the streak in the air, the
## dust and the hole are all drawn by it: they were one size for every gun
## there is, and a .50 landed like a pistol.
static var _hefts := {}
static func heft(id: String) -> float:
	if _hefts.has(id):
		return _hefts[id]
	var k := 1.0
	if CAL.has(id):
		var c: Dictionary = CAL[id]
		# (a ball of shot is one of nine: each is a small thing by itself)
		k = 0.8 if c.get("ball", false) else clampf(sqrt(_punch(id) * float(c["d"]) / 0.0057), 0.6, 2.4)
	_hefts[id] = k
	return k

## The cube root of its muzzle energy, against a carbine's.
static func _punch(id: String) -> float:
	var v: float = float(spec(id).get("muzzle", 880.0))
	var v0: float = float(spec("carbine").get("muzzle", 880.0))
	return pow(mass_of(id) * v * v / (mass_of("carbine") * v0 * v0), 1.0 / 3.0)

## The size of the flash at the muzzle (`Effects.muzzle_flash`): the powder
## behind the round, and next to nothing through a suppressor.
static func flash_of(g: Dictionary, quiet := false) -> float:
	var id := String(g.get("id", ""))
	var k: float = clampf(_punch(id), 0.6, 2.4) if CAL.has(id) else 1.0
	if quiet:
		return 0.045 * k
	return 0.24 if int(g.get("pellets", 1)) > 1 else 0.16 * k

## The spent case of `id`, across and along: a little wider than the bullet
## and, on a rifle, twice as long.
static func case_size(id: String) -> Vector3:
	var c: Dictionary = CAL.get(id, CAL["carbine"])
	var d: float = float(c["d"]) * 1.3
	return Vector3(d, d, float(c["len"]) * (1.0 if short_case(id) else 1.9))

static func drag_of(g: Dictionary) -> float:
	if g.has("drag"):
		return float(g["drag"])
	return float(DRAG.get(String(g.get("id", "")), 0.0011))

## Where the trigger hand closes, in weapon space. The same for all of them:
## that is what the origin means.
const GRIP_R := Vector3(0.0, -0.075, 0.04)

const SOUNDS := ["carbine", "smg", "shotgun", "dmr", "pistol", "shot_far", "dry",
	"mag_out", "mag_in", "bolt", "pump", "shell", "cloth", "step_a", "step_b",
	"step_c", "land", "suppressed", "impact_hard", "impact_soft", "ricochet", "snap", "whiz",
	"hit_body", "hitmark", "killmark", "hurt", "pin", "clink", "frag"]

static func spec(id: String) -> Dictionary:
	for k in KIT:
		if String(k["id"]) == id:
			return k
	return KIT[0]

static func index_of(id: String) -> int:
	for i in KIT.size():
		if String(KIT[i]["id"]) == id:
			return i
	return 0

const CAN_LEN := 0.16
## Everything but the shotguns takes a suppressor.
static func can_suppress(g: Dictionary) -> bool:
	return not g.get("shells", false) and not g.has("launcher") and int(g["pellets"]) == 1 \
		and not g.get("revolver", false) and not g.get("bow", false)

## How far forward of the origin the muzzle is.
static func muzzle_z(g: Dictionary) -> float:
	return -(float(g["len"]) + 0.02)

# ------------------------------------------------------------------- the model
## Build one. The magazine is its own node so a reload can take it out, and the
## muzzle is a marker so nobody has to know how long the barrel is.
static func build(g: Dictionary, quiet := false) -> Node3D:
	return GunModel.build(g, quiet)

# ---------------------------------------------------------------------- firing
## One pull of the trigger: the rounds, the flash, the report. `dir` is where
## the weapon is pointed; `spread` is how far it is allowed to wander from that.
static func fire(world: Node, shooter: Node, team: int, g: Dictionary,
		muzzle: Vector3, dir: Vector3, spread: float, dmg_scale := 1.0,
		quiet := false, carrier_vel := Vector3.ZERO) -> void:
	if world == null or not world.is_inside_tree():
		return
	if g.get("flame", false):
		# not rounds: a puff of burning fuel (`Flame`)
		Flame.spray(world, shooter, team, muzzle, dir, float(g["cd"]), true)
		return
	var n: int = int(g["pellets"])
	var basis := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	# a duckbill's fan: the disc pulled out sideways and squashed flat
	var fan: Vector2 = g.get("pattern", Vector2.ONE)
	# A rifle is longer than a wall is thick. A man pressed up against one has
	# his muzzle inside it or out the far side, and a round that starts there
	# has no wall left to meet: every shot went through. So the stretch from
	# the man to his own muzzle is looked at first, and if something is
	# standing in it the round goes into that, a hand's breadth from the
	# barrel, and no further.
	var foul := 1.0
	var chest := muzzle
	if shooter is Node3D:
		var sp: Vector3 = (shooter as Node3D).global_position
		chest = Vector3(sp.x, muzzle.y, sp.z)
		if chest.distance_squared_to(muzzle) > 0.01:
			foul = Obstacles.segment(chest, muzzle)
	if foul < 1.0:
		Effects.bullet_impact(world, chest.lerp(muzzle, foul) - dir * 0.05, true, Vector3.ZERO,
			Vector3.ZERO, null, heft(String(g.get("id", ""))))
		n = 0
	# what it does to a building's walls, and to what stands in the street:
	# belt-fed guns and heavy rounds chew pieces out of them
	# (`BuildingShell.chip`, `TownSet.prop_shot`)
	var p_of: float = pen_of(g)
	# and anything else marks it: a magazine of 5.56 into one place cracks
	# it, and may take a piece out
	var chip_k: float = (0.5 + p_of) if (g.get("box", false) or p_of >= 0.5) else 0.12 + p_of * 0.7
	for i in n:
		# a disc, not a box: the corners of a square spread are 40% further
		# out than its sides, and a shotgun pattern does not have corners
		var a := randf() * TAU
		var r: float = sqrt(randf()) * spread
		var d: Vector3 = (basis * Vector3(cos(a) * r * fan.x, sin(a) * r * fan.y, -1.0)).normalized()
		# fired from something moving -- an aircraft he is riding in -- the
		# round has its speed as well as its own
		var rnd: Tracer = Effects.bullet(world, muzzle, d * float(g["muzzle"]) * randf_range(0.97, 1.03)
			* (0.93 if quiet else 1.0) + carrier_vel,
			shooter, float(g["dmg"]) * dmg_scale, team,
			# Three and a half seconds of flight for a bullet: at 1.4 every rifle
			# round in the game fell out of the sky at nine hundred metres
			# whatever it was fired from, and the thousand metre board on the
			# range could not be hit with a sniper rifle. A pellet keeps its
			# short life -- it is a ball, and slow long before then.
			0.55 if n > 1 else 1.0, 0.45 if n > 1 else 3.5, drag_of(g), p_of,
			String(g.get("id", "")))
		if rnd != null:
			rnd.chip = chip_k
			# a ball of shot, its size, for the wound it makes (`Wounds`)
			rnd.ball_d = float(g.get("ball_d", 0.0))
			if g.get("bow", false):
				Arrows.dress(rnd)
	if g.get("bow", false):
		# the string, and nothing else: no flash, no crack, nothing carries
		Sfx.play_at(world, GunVoices.clip_for("bow"), muzzle, -4.0, randf_range(0.95, 1.05), 40.0)
		return
	if quiet:
		# no flash to speak of, no crack, and nothing that carries
		Effects.muzzle_flash(world, muzzle + dir * 0.05, dir, flash_of(g, true))
		Sfx.play_at(world, "suppressed", muzzle, float(g["db"]) - 4.0,
			randf_range(0.92, 1.08) * (1.25 if g.get("hand", false) else 1.0), 70.0)
		return
	Effects.muzzle_flash(world, muzzle + dir * 0.12, dir, flash_of(g))
	if g.get("brake", false):
		Effects.brake_vent(world, muzzle - dir * 0.04, dir)
	report(world, g, muzzle, shooter is Walker)

## What a shot sounds like from where the listener is. Near, it is the weapon;
## from a few streets off the crack has gone and the thump is all that is left.
## `own` is his own shot: heard from where he is, not from the camera. With the
## bullet camera three hundred metres down the range every shot he fired was
## heard from there, as somebody else's rifle a long way off.
static func report(world: Node, g: Dictionary, at: Vector3, own := false) -> void:
	var ear := world.get_viewport().get_camera_3d()
	var far: float = 0.0 if (ear == null or own) else ear.global_position.distance_to(at)
	var db: float = g["db"]
	# One report a shot: the crack up close, the thump and the walls' answer
	# further off. Between sixty and a hundred and ten metres it played both,
	# and the far one has its own slap off the buildings in it, so a single
	# round from across the street came as two and three bangs: an echo on
	# every shot.
	# each weapon its own voice (`GunVoices`), where it has one
	var id := String(g.get("id", ""))
	var voiced: bool = GunVoices.has(id)
	if far < 85.0:
		Sfx.play_at(world, GunVoices.clip_for(id) if voiced else String(g["sound"]), at, db,
			randf_range(0.97, 1.03), 320.0)
	else:
		Sfx.play_at(world, "shot_far", at, db + 5.0 + clampf((far - 60.0) / 50.0, 0.0, 1.0) * 3.0 - 3.0,
			randf_range(0.92, 1.08) * GunVoices.far_pitch(id), 900.0)

# -------------------------------------------------------------------- grenade
## A fragmentation grenade. Thrown, it bounces off the road and the walls and
## goes off when the fuse says so, wherever it has got to by then.
class Frag extends Node3D:
	var vel := Vector3.ZERO
	var fuse := 2.9
	var team := 0
	var thrower: Node = null
	const RADIUS := 8.5
	const DAMAGE := 150.0
	## Against a vehicle: how far from the hull it reaches, and what it does
	## to a car right against it.
	const VEHICLE_R := 4.0
	const VEHICLE_DMG := 40.0
	## A stun grenade instead: a bang and a flash and nothing else. Whoever is
	## looking at it with nothing in between cannot see for a few seconds, and
	## whoever has his back to it for rather less. It does not care whose side
	## he is on, the man who threw it included.
	var flash := false
	const FLASH_RADIUS := 16.0
	## A picture of one thrown on another machine: it flies, bounces and goes
	## off here, and the damage is the thrower's machine's to deal. A stun
	## grenade's flash is not damage: it dazzles whoever here is looking at it.
	var harmless := false
	## Shot in the air, or lying there: a round through it sets it off where
	## it is. Generous for something a few centimetres across -- it is a
	## tumbling thing seen for a second -- but it has to be laid on it.
	const SHOT_R := 0.25
	## How many are out, so a round in flight asks nothing of them when there
	## are none.
	static var live := 0
	## Which one this is across the wire: the thrower's machine says when it
	## went off early, and every picture of it goes off with it.
	var key := ""

	func _enter_tree() -> void:
		add_to_group(&"grenades")
		live += 1

	func _exit_tree() -> void:
		live -= 1

	## Any grenade a round's step from `a` to `b` passes through goes off.
	## On the thrower's own machine only: a picture of somebody else's waits to
	## be told, or it went off here and flew on there.
	static func struck(tree: SceneTree, a: Vector3, b: Vector3) -> void:
		if live <= 0 or tree == null:
			return
		for g in tree.get_nodes_in_group(&"grenades"):
			var f := g as Frag
			if f == null or f.harmless or f.fuse <= 0.0:
				continue
			var p: Vector3 = f.global_position
			if Geometry3D.get_closest_point_to_segment(p, a, b).distance_squared_to(p) < SHOT_R * SHOT_R:
				f.shot_off()

	## Set off where it is, now: by a round, or by word from the thrower's
	## machine.
	func shot_off() -> void:
		if fuse <= 0.0:
			return
		fuse = 0.0
		if not harmless and key != "" and Sim.net != null:
			Sim.net.launches.share_pop(self)

	func _ready() -> void:
		var st := MeshKit.begin()
		MeshKit.box(st, Vector3(0.07, 0.09, 0.07), Vector3.ZERO)
		MeshKit.box(st, Vector3(0.03, 0.03, 0.03), Vector3(0, 0.06, 0))
		add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(
			Color(0.62, 0.64, 0.66) if flash else Color(0.20, 0.25, 0.16), 0.7,
			0.6 if flash else 0.1)), "M"))
		reset_physics_interpolation.call_deferred()

	## Thrown inside a hold (an aircraft's, a cabin's): it flies in the hold's
	## own space, off its floor, stairs, sides and roof, as the man who threw
	## it walks there (`Walker._step_in_frame`). It knew only the ground and
	## the buildings, and went down through the floor of anything moving.
	var hold: Node3D = null
	var hold_owner: Node = null

	func _in_hold(delta: float) -> void:
		vel.y -= 9.81 * delta
		var h0: Vector3 = position
		var h1: Vector3 = h0 + vel * delta
		# Off whatever is in the way, as everything else in the aircraft
		# sees it (`HoldSpace`): it had a copy of the floors of its own that
		# had no way past the top of the flight deck's stairs, and a grenade
		# thrown from the cockpit into the hold stopped dead in the doorway.
		var hit: Dictionary = HoldSpace.segment(hold, hold_owner, h0, h1)
		if bool(hit["out"]):
			position = h1
			_out_of_hold()
			return
		if float(hit["t"]) < 1.0:
			var nv: Vector3 = hit["n"]
			var stop: Vector3 = h0.lerp(h1, float(hit["t"]))
			var into: float = vel.dot(nv)
			if into < 0.0:
				if nv.y > 0.5:
					# onto a floor: it settles
					if vel.y < -1.5:
						_clink()
					vel.y = -vel.y * 0.32
					vel.x *= 0.62
					vel.z *= 0.62
					if absf(vel.y) < 0.6:
						vel.y = 0.0
				else:
					vel -= nv * into * 1.4
					vel *= 0.7
					_clink()
			h1 = stop + nv * 0.01
			if HoldSpace.at(hold, hold_owner, h1) != HoldSpace.OPEN:
				h1 = h0
		elif HoldSpace.at(hold, hold_owner, h0) != HoldSpace.OPEN:
			# somewhere it cannot be -- the hold changed under it (the ramp
			# shut on it): onto the floor where it is
			var f: float = HoldSpace.floor_at(hold, hold_owner, h1, h1.y + 2.0, 0.0, 3.0)
			if f > -INF:
				h1.y = f + 0.05
			vel = Vector3.ZERO
		# lying still on a floor stays lying there
		if vel.y == 0.0:
			var fl: float = HoldSpace.floor_at(hold, hold_owner, h1, h1.y + 0.1, 0.0, 0.2)
			if fl > -INF and h1.y - fl < 0.12:
				h1.y = fl + 0.05
				# rolling along the floor, and stopping
				var keep: float = maxf(1.0 - 4.0 * delta, 0.0)
				vel.x *= keep
				vel.z *= keep
			else:
				vel.y = -0.01
		position = h1
		rotation += Vector3(7.0, 3.0, 5.0) * delta * clampf(vel.length() * 0.2, 0.0, 1.0)

	func _ramp_open() -> bool:
		return is_instance_valid(hold_owner) and bool(hold_owner.get("ramp_open"))

	func _past_ramp(p: Vector3, half: Vector3) -> bool:
		return p.z > half.z and _ramp_open()

	func _out_of_hold() -> void:
		var xf: Transform3D = global_transform
		var carry := Vector3.ZERO
		if is_instance_valid(hold_owner) and "linear_velocity" in hold_owner:
			carry = hold_owner.linear_velocity
		vel = hold.global_transform.basis * vel + carry
		var scene_root := get_tree().current_scene
		get_parent().remove_child(self)
		scene_root.add_child(self)
		global_transform = xf
		hold = null
		hold_owner = null

	func _physics_process(delta: float) -> void:
		fuse -= delta
		if fuse <= 0.0:
			_burst()
			return
		if hold != null:
			if is_instance_valid(hold):
				_in_hold(delta)
				return
			hold = null
		# what anything falls at; it was fourteen, which with the throw below
		# put a grenade sixteen metres out at best
		vel.y -= 9.81 * delta
		var was := global_position
		var to := was + vel * delta
		# A wall turns it back off whichever face it met.
		#
		# This asked `blocks`, which is the question for a man: is there
		# anything here between his feet and the top of his head. A grenade is
		# not a man. Every lintel is less than a man's height over a window,
		# and over a doorway, so a grenade lobbed through either met the wall
		# above the opening a metre and more over its head and came back off
		# empty air -- nothing could be thrown into a building at all. It is
		# the line it flew this tick, against the walls as they are, which also
		# stops a fast throw stepping clean through a partition between ticks.
		var t_wall: float = Obstacles.segment(was, to)
		if t_wall < 1.0 and Obstacles.seg_id >= 0:
			var at: Vector3 = was.lerp(to, t_wall)
			var f: Dictionary = Obstacles.face_of(Obstacles.seg_id, at)
			# coming down onto the top of a sill or a wall is a floor, and the
			# floor below sees to that
			if at.y < float(f["top"]) - 0.1 or vel.y >= 0.0:
				var n: Vector3 = f["n"]
				var into: float = vel.dot(n)
				if into < 0.0:
					vel -= n * into * 1.4
					vel.x *= 0.7
					vel.z *= 0.7
				to = was.lerp(to, maxf(t_wall - 0.05, 0.0)) + n * 0.02
				_clink()
		# and off a car or a lorry, or onto its bonnet: they are not in that
		# field, and it flew through them
		Sim.hit_scan()
		for i in Sim.hit_nodes.size():
			if Sim.hit_pos[i].distance_squared_to(was) > 81.0:
				continue
			var hv: Variant = Sim.hit_nodes[i]
			if not is_instance_valid(hv) or not (hv is Tank) or not (hv as Tank).is_civil():
				continue
			var hc: Array = (hv as Tank).hull_cross(was, to)
			if hc.is_empty():
				continue
			var hn: Vector3 = hc[1]
			var on: Vector3 = (hv as Tank).linear_velocity
			var closing: float = (vel - on).dot(hn)
			if closing < 0.0:
				if closing < -1.5:
					_clink()
				vel -= hn * closing * 1.35
				vel = on + (vel - on) * 0.75
			to = was.lerp(to, float(hc[0])) + hn * 0.03
			break
		var floor_y: float = maxf(Sim.height_under(to.x, to.y, to.z), Obstacles.floor_under(to.x, to.z, to.y + 0.3)) + 0.05
		if to.y <= floor_y:
			to.y = floor_y
			if vel.y < -1.5:
				_clink()
			vel.y = -vel.y * 0.32
			vel.x *= 0.62
			vel.z *= 0.62
			if absf(vel.y) < 0.6:
				vel.y = 0.0
		global_position = to
		rotation += Vector3(7.0, 3.0, 5.0) * delta * clampf(vel.length() * 0.2, 0.0, 1.0)

	func _clink() -> void:
		if vel.length() > 1.5:
			Sfx.play_at(get_tree().current_scene, "clink", global_position, -8.0,
				randf_range(0.9, 1.2), 60.0)

	func _dazzle() -> void:
		var stage := get_tree().current_scene
		var pop := global_position + Vector3(0, 0.3, 0)
		Sfx.play_at(stage, "frag", pop, 2.0, randf_range(1.7, 1.9), 600.0)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.98, 0.92)
		lamp.light_energy = 40.0
		lamp.omni_range = FLASH_RADIUS * 1.5
		lamp.shadow_enabled = false
		stage.add_child(lamp)
		lamp.global_position = pop
		var fade := lamp.create_tween()
		fade.tween_property(lamp, "light_energy", 0.0, 0.35)
		fade.tween_callback(lamp.queue_free)
		Effects.dust(stage, pop, 0.8)
		var done := {}
		var all: Array = get_tree().get_nodes_in_group("infantry")
		all.append_array(get_tree().get_nodes_in_group("hittable"))
		for n in all:
			if not is_instance_valid(n) or done.has(n) or not n.has_method("blind"):
				continue
			done[n] = true
			if n.has_method("is_alive") and not n.is_alive():
				continue
			var eyes: Vector3 = (n as Node3D).global_position + Vector3(0, 1.5, 0)
			if n.has_method("eye"):
				eyes = n.eye()
			var d: float = eyes.distance_to(pop)
			if d > FLASH_RADIUS or Obstacles.segment(pop, eyes) < 1.0:
				continue
			# looking pop it, or looking away
			var facing := Vector3.FORWARD
			if "yaw" in n:
				facing = Vector3(-sin(float(n.yaw)), 0.0, -cos(float(n.yaw)))
			var toward: float = facing.dot((pop - eyes).normalized())
			var secs: float = lerpf(5.0, 1.6, d / FLASH_RADIUS) * (1.0 if toward > 0.1 else 0.4)
			n.blind(secs)
		queue_free()

	func _burst() -> void:
		if flash:
			_dazzle()
			return
		var world := get_tree().current_scene
		var at := global_position + Vector3(0, 0.25, 0)
		Sfx.play_at(world, "frag", at, 4.0, randf_range(0.92, 1.05), 900.0)
		var was_cause: String = KillFeed.cause
		KillFeed.cause = "grenade"
		Effects.mute_blast = true          # the walls are checked below
		Effects.he_impact(world, at, 2.4)
		Effects.mute_blast = false
		# petrol near it, and a tanker's tank
		if not harmless:
			var was_who: Node = Effects.credit
			Effects.credit = thrower if is_instance_valid(thrower) else null
			Effects.TANKER_LOAD.blast(world, at, 3.0)
			Effects.credit = was_who
		if harmless:
			KillFeed.cause = was_cause
			queue_free()
			return
		# Vehicles: by how near it went off to the hull, not to the middle of
		# it -- that was five metres from the centre of a tank, which is
		# against its side, and nothing at all by a lorry's cab -- and to any
		# of them but a crewed one of your own side. A car is tin and glass:
		# it takes it in full, dented, the windows in and the tyres down. Armour
		# shrugs it off, unless it went off underneath.
		for v in get_tree().get_nodes_in_group("hittable"):
			if not (is_instance_valid(v) and v is Tank and (v as Tank).alive):
				continue
			var t: Tank = v
			if t.team == team and (t.ai or t.occupied or t.driven):
				continue
			var hd: float = t.hull_distance(at)
			if hd > VEHICLE_R:
				continue
			var k: float = pow(1.0 - hd / VEHICLE_R, 1.2)
			var lp: Vector3 = t.global_transform.affine_inverse() * at
			var under: bool = lp.y < t.bounds.position.y + t.bounds.size.y * 0.3 \
				and absf(lp.x) < t.bounds.size.x * 0.5 and absf(lp.z) < t.bounds.size.z * 0.5
			var dmg: float = VEHICLE_DMG * k
			if not t.is_civil():
				dmg *= 0.9 if under else 0.25
			t.take_hit(dmg, thrower if is_instance_valid(thrower) else null)
			var push: Vector3 = (t.global_position - at)
			push.y = maxf(push.y, 0.5)
			t.apply_central_impulse(push.normalized() * t.mass * 1.6 * k)
			if t.damage_fx != null:
				var near_pt: Vector3 = t.global_transform * lp.clamp(t.bounds.position, t.bounds.end)
				t.damage_fx.dent(near_pt, (t.global_position - at).normalized(), 9.0 * k + 3.0)
				if t.damage_fx.has_method("_break_glass"):
					t.damage_fx._break_glass(lp, 1 + int(k * 3.0))
			if t.tyres != null:
				for i in t.tyres.count():
					if t.tyres.wheel_world(i).distance_to(at) < 2.2:
						t.tyres.puncture(i, true)
		var seen := {}
		for grp in ["infantry", "hittable"]:
			for n in get_tree().get_nodes_in_group(grp):
				if not is_instance_valid(n) or seen.has(n) or not n.has_method("bullet_hit"):
					continue
				seen[n] = true
				if n.has_method("is_alive") and not n.is_alive():
					continue
				var chest: Vector3 = (n as Node3D).global_position + Vector3(0, 1.0, 0)
				var d: float = chest.distance_to(at)
				if d > RADIUS:
					continue
				# anything solid between the grenade and the man saves him
				if Obstacles.segment(at, chest) < 1.0:
					continue
				# your own grenade is as dangerous to you as to anyone
				var friendly: bool = n != thrower and (("team" in n and n.team == team)
					or ("side" in n and n.side == team))
				if friendly:
					continue
				var was_alive: bool = n.is_alive() if n.has_method("is_alive") else true
				n.take_hit(DAMAGE * pow(1.0 - d / RADIUS, 1.4),
					thrower if is_instance_valid(thrower) else null)
				if n != thrower and is_instance_valid(thrower) \
						and thrower.has_method("hit_confirm"):
					thrower.hit_confirm(false, was_alive and n.has_method("is_alive")
						and not n.is_alive())
		KillFeed.cause = was_cause
		queue_free()

# ------------------------------------------------------------- hits and sight
## Does a round travelling `from` -> `to` go through a man standing at `feet`?
## Returns (damage multiplier, how far along the segment), multiplier 0 for a
## miss. A capsule for the body and a sphere for the head, because one sphere
## at the ankles -- which is what `hit_radius` gives a walker -- is hit by
## rounds into the road and missed by rounds into the face.
static func body_hit(feet: Vector3, crouched: bool, from: Vector3, to: Vector3) -> Vector2:
	var top: float = 0.98 if crouched else 1.46
	var span: float = from.distance_to(to)
	if span < 1e-4:
		return Vector2.ZERO
	var head := feet + Vector3(0.0, top + 0.17, 0.0)
	var ch: Vector3 = Geometry3D.get_closest_point_to_segment(head, from, to)
	if ch.distance_to(head) < 0.15:
		return Vector2(2.4, from.distance_to(ch) / span)
	var pts: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
		from, to, feet + Vector3(0.0, 0.28, 0.0), feet + Vector3(0.0, top - 0.2, 0.0))
	if pts.size() == 2 and pts[0].distance_to(pts[1]) < 0.29:
		# legs take less than the chest
		var low: bool = pts[1].y - feet.y < (0.45 if crouched else 0.75)
		return Vector2(0.75 if low else 1.0, from.distance_to(pts[0]) / span)
	return Vector2.ZERO

## How far a line of sight runs before it meets a wall or the ground.
##
## Fine near and coarser further out, and then pinned down. It took 2.5 m
## strides growing to 12 m and answered with the middle of whichever stride
## went under -- six metres out either way at range, and blind to a hump in
## the first few metres, which lying in the road is exactly where the ground is.
static func sight_range(from: Vector3, dir: Vector3, limit: float) -> float:
	var d: float = Obstacles.segment(from, from + dir * limit) * limit
	var step := 0.5
	var lo := 0.0
	var s := step
	while s < d:
		var p: Vector3 = from + dir * s
		if p.y < Sim.height_under(p.x, p.y, p.z):
			var hi: float = s
			for k in 8:
				var m: float = (lo + hi) * 0.5
				var q: Vector3 = from + dir * m
				if q.y < Sim.height_under(q.x, q.y, q.z):
					hi = m
				else:
					lo = m
			return hi
		lo = s
		s += step
		step = minf(step * 1.15, 12.0)
	return d

## Can one point see another: nothing built in the way, and no smoke.
static func can_see(a: Vector3, b: Vector3) -> bool:
	return Obstacles.segment(a, b) >= 1.0 and not SmokeScreen.blocks(a, b)

# ------------------------------------------------------------------ on the road
## A weapon somebody is no longer holding. It lies where it fell until someone
## picks it up or it has been there long enough not to matter.
class Drop extends Node3D:
	var kit := "carbine"
	var rounds := 0
	var life := 60.0

	func _ready() -> void:
		add_to_group("pickups")
		var g: Dictionary = Firearm.spec(kit)
		var m := Firearm.build(g)
		# on its side, the way a dropped rifle ends up
		m.rotation = Vector3(0.0, randf() * TAU, PI * 0.5)
		m.position = Vector3(0.0, 0.03, 0.0)
		add_child(m)
		# a mark to find it by: a dropped carbine on a grey road is four
		# centimetres of dark grey
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.30
		tm.outer_radius = 0.34
		tm.rings = 20
		tm.ring_segments = 4
		var lit := StandardMaterial3D.new()
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_color = Color(1.0, 0.8, 0.3, 0.55)
		lit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.material = lit
		ring.mesh = tm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(0.0, 0.02, 0.0)
		add_child(ring)

	func label() -> String:
		return String(Firearm.spec(kit)["name"])

	## Falling, metres a second: what it lies on can go from under it -- a
	## crater dug, a floor come down -- and it went on lying in the air.
	var _fall := 0.0
	var _look_t := 0.0

	func _process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		_look_t -= delta
		if _fall == 0.0 and _look_t > 0.0:
			return
		_look_t = 0.4
		var p := global_position
		var floor_y: float = Firearm.floor_for(p)
		if p.y <= floor_y + 0.02:
			_fall = 0.0
			if p.y < floor_y - 0.02:
				global_position.y = floor_y
			return
		_fall = minf(_fall + 9.8 * delta, 40.0)
		global_position.y = maxf(p.y - _fall * delta, floor_y)

## What something lying at `p` comes to rest on: the ground, as dug, or a
## floor, a heap or a deck under it -- never the height it was let go at.
static func floor_for(p: Vector3) -> float:
	return maxf(Sim.height_under(p.x, p.y, p.z), Obstacles.floor_under(p.x, p.z, p.y + 0.3))

static func drop(world: Node, kit_id: String, rounds: int, at: Vector3) -> void:
	if world == null or not world.is_inside_tree():
		return
	var d := Drop.new()
	d.kit = kit_id
	d.rounds = rounds
	world.add_child(d)
	# where it comes to rest, not where the man was: killed in a blast he is
	# still standing on the ground or the floor it has just taken away
	d.global_position = Vector3(at.x, Firearm.floor_for(at), at.z)

## The same question for a man lying down: a low capsule along the way he is
## facing, with the head at the front of it.
static func prone_hit(at: Vector3, yaw: float, from: Vector3, to: Vector3) -> Vector2:
	var span: float = from.distance_to(to)
	if span < 1e-4:
		return Vector2.ZERO
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var head := at + fwd * 0.08 + Vector3(0.0, 0.34, 0.0)
	var ch: Vector3 = Geometry3D.get_closest_point_to_segment(head, from, to)
	if ch.distance_to(head) < 0.15:
		return Vector2(2.4, from.distance_to(ch) / span)
	var pts: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
		from, to, at - fwd * 1.45 + Vector3(0.0, 0.14, 0.0), at - fwd * 0.12 + Vector3(0.0, 0.2, 0.0))
	if pts.size() == 2 and pts[0].distance_to(pts[1]) < 0.24:
		return Vector2(1.0, from.distance_to(pts[0]) / span)
	return Vector2.ZERO

# ------------------------------------------------------------------- rockets
## An unguided anti-armour rocket. It goes where the tube was pointed, drops
## a little on the way, and whatever it meets first gets all of it.
class Rocket extends Node3D:
	var vel := Vector3.ZERO
	var team := 0
	var shooter: Node = null
	var dmg := 110.0
	var life := 3.5
	## How hard it falls: a rocket's motor holds most of it up, a 40 mm
	## round has nothing to.
	var fall := 3.0
	## The burst, and how far it must fly before it will burst at all.
	var blast := 4.6
	var arm := 0.0
	## A 40 mm grenade rather than a rocket: smaller, and nothing burning.
	var small := false
	## Which round it is, for the look of it: "law" (the AT4's), "rpg", or
	## "gl" for a 40 mm grenade.
	var kind := ""
	## A motor that lights once it is clear of the firer (the RPG's
	## sustainer): the speed it takes the round to, from `IGNITE` out.
	var boost_to := 0.0
	const IGNITE := 11.0
	const BURN := 420.0
	var _lit := false
	var _model: Node3D = null
	var _glow: MeshInstance3D = null
	var _trail: GPUParticles3D = null
	## Only the look of it: see `Frag.harmless`.
	var harmless := false
	var _flown := 0.0
	## Where it went off or struck, for the harness.
	var ended_at := Vector3.INF

	func _ready() -> void:
		if kind == "":
			kind = "gl" if small else "law"
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_model = Node3D.new()
		add_child(_model)
		var st := MeshKit.begin()
		var dark := MeshKit.begin()
		if kind == "gl":
			# a 40 mm round: an olive body, a gold ogive and a copper band
			var nose := MeshKit.begin()
			MeshKit.cone(st, 0.020, 0.020, 0.030, -0.004, Vector3.ZERO, 12)
			MeshKit.cone(nose, 0.020, 0.007, -0.004, -0.036, Vector3.ZERO, 12)
			MeshKit.cone(dark, 0.0206, 0.0206, 0.018, 0.010, Vector3.ZERO, 12)
			_model.add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.30, 0.32, 0.20), 0.6, 0.2)), "Body"))
			_model.add_child(MeshKit.mi(MeshKit.finish(nose, MeshKit.mat(Color(0.80, 0.64, 0.25), 0.35, 0.85)), "Nose"))
			_model.add_child(MeshKit.mi(MeshKit.finish(dark, MeshKit.mat(Color(0.72, 0.40, 0.22), 0.35, 0.9)), "Band"))
			return
		if kind == "rpg":
			Rocket.rpg_head(st, 0.0)
			# the motor, its nozzle and the fins that spring out of it
			MeshKit.cone(dark, 0.022, 0.022, -0.06, 0.30, Vector3.ZERO, 10)
			MeshKit.cone(dark, 0.016, 0.022, 0.30, 0.37, Vector3.ZERO, 10)
			MeshKit.box(dark, Vector3(0.16, 0.004, 0.07), Vector3(0, 0, 0.32))
			MeshKit.box(dark, Vector3(0.004, 0.16, 0.07), Vector3(0, 0, 0.32))
		else:
			# the AT4's: an ogive with its stand-off probe, the body, a boom
			# and the fins
			MeshKit.cone(st, 0.009, 0.009, -0.27, -0.20, Vector3.ZERO, 8)
			MeshKit.cone(st, 0.012, 0.042, -0.20, -0.02, Vector3.ZERO, 14)
			MeshKit.cone(st, 0.042, 0.040, -0.02, 0.10, Vector3.ZERO, 14)
			MeshKit.cone(dark, 0.040, 0.020, 0.10, 0.16, Vector3.ZERO, 10)
			MeshKit.cone(dark, 0.018, 0.018, 0.16, 0.27, Vector3.ZERO, 8)
			MeshKit.box(dark, Vector3(0.12, 0.004, 0.07), Vector3(0, 0, 0.24))
			MeshKit.box(dark, Vector3(0.004, 0.12, 0.07), Vector3(0, 0, 0.24))
		_model.add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.28, 0.31, 0.22), 0.6, 0.2)), "Body"))
		_model.add_child(MeshKit.mi(MeshKit.finish(dark, MeshKit.mat(Color(0.12, 0.12, 0.12), 0.5, 0.5)), "Motor"))
		var tail: float = 0.38 if kind == "rpg" else 0.29
		_glow = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.55, 0.55)
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		gm.albedo_texture = Effects.glow_texture()
		gm.albedo_color = Color(1.6, 1.0, 0.5, 0.9)
		qm.material = gm
		_glow.mesh = qm
		_glow.position = Vector3(0, 0, tail + 0.05)
		_glow.visible = kind != "rpg"
		add_child(_glow)
		# the smoke it leaves: thin off the AT4, which burns out in the
		# tube, and thick off the RPG once its motor is going
		_trail = Effects.trail_particles(Color(0.85, 0.85, 0.85), 0.35 if kind == "rpg" else 0.22,
			64 if kind == "rpg" else 32)
		_trail.position = Vector3(0, 0, tail)
		_trail.emitting = kind != "rpg"
		add_child(_trail)

	## The PG-7's warhead, its nose at `z0`: the probe, the cone and the fat
	## body, then the neck down to the motor. Drawn the same in flight and
	## sat in the end of the tube (`guns/rpg.gd`).
	static func rpg_head(st: SurfaceTool, z0: float, at := Vector3.ZERO) -> void:
		MeshKit.cone(st, 0.008, 0.010, z0 - 0.48, z0 - 0.40, at, 8)
		MeshKit.cone(st, 0.012, 0.042, z0 - 0.40, z0 - 0.23, at, 14)
		MeshKit.cone(st, 0.042, 0.042, z0 - 0.23, z0 - 0.15, at, 14)
		MeshKit.cone(st, 0.042, 0.022, z0 - 0.15, z0 - 0.06, at, 14)

	## How close the weapon camera sits. A rocket is half a metre to a metre
	## long and a grenade a few centimetres: on a missile's twenty metre
	## boom either was a speck. A grenade is ridden as a bullet is, from
	## just behind it.
	func ride_scale() -> float:
		if kind == "gl":
			return 0.03
		return 0.10 if kind == "rpg" else 0.08



	func _physics_process(delta: float) -> void:
		life -= delta
		var from := global_position
		if small:
			# a 40 mm round has nothing holding it up: the whole model
			vel = Ballistics.step(from, vel, Firearm.DRAG["gl"], delta, _flown)
			# and it spins off the rifling
			if is_instance_valid(_model):
				_model.rotate_object_local(Vector3.BACK, delta * 60.0)
		else:
			vel.y -= fall * delta
			if boost_to > 0.0 and _flown >= IGNITE:
				if not _lit:
					_lit = true
					if is_instance_valid(_glow):
						_glow.visible = true
					if is_instance_valid(_trail):
						_trail.emitting = true
					Sfx.play_at(get_tree().current_scene, "launch", from, -4.0, 1.9, 600.0)
				var sp: float = vel.length()
				if sp < boost_to:
					vel = vel / maxf(sp, 0.01) * minf(sp + BURN * delta, boost_to)
		var to := from + vel * delta
		_flown += from.distance_to(to)
		var wall: float = Obstacles.segment(from, to)
		if wall < 1.0:
			to = from.lerp(to, wall)
		var struck: Node = null
		var span: float = maxf(from.distance_to(to), 0.001)
		var best := 2.0
		# from the picture `Sim` keeps for the tick, and nothing further off
		# than the step and the widest thing it can strike is asked anything
		Sim.hit_scan()
		var seg_mid: Vector3 = (from + to) * 0.5
		var near_by: float = span * 0.5 + 8.0
		near_by *= near_by
		for pass_i in 2:
			var pos: PackedVector3Array = Sim.hit_pos if pass_i == 0 else Sim.man_pos
			var whose: PackedInt32Array = Sim.hit_team if pass_i == 0 else Sim.man_team
			var nodes: Array = Sim.hit_nodes if pass_i == 0 else Sim.man_nodes
			for i in pos.size():
				if whose[i] == team or pos[i].distance_squared_to(seg_mid) > near_by:
					continue
				var n: Variant = nodes[i]
				if n == shooter or not is_instance_valid(n):
					continue
				if n.has_method("is_alive") and not n.is_alive():
					continue
				var r: float = 0.6 if n.has_method("bullet_hit") else \
					(n.hit_radius() if n.has_method("hit_radius") else 4.0)
				var mid: Vector3 = (n as Node3D).global_position + Vector3(0, 1.0, 0)
				if n is Tank and (n as Tank).is_civil():
					# on its body, wherever along it that is
					var hc: Array = (n as Tank).hull_cross(from, to)
					if not hc.is_empty() and float(hc[0]) < best:
						best = hc[0]
						struck = n
					continue
				var c: Vector3 = Geometry3D.get_closest_point_to_segment(mid, from, to)
				if c.distance_to(mid) < minf(r, 4.5) and from.distance_to(c) / span < best:
					best = from.distance_to(c) / span
					struck = n
		if struck != null:
			_burst(from.lerp(to, clampf(best, 0.0, 1.0)), struck)
			return
		if wall < 1.0 or to.y < Sim.height_under(to.x, to.y, to.z) or life <= 0.0:
			_burst(to, null)
			return
		global_position = to
		look_at(to + vel, Vector3.UP)

	func _burst(at: Vector3, struck: Node) -> void:
		ended_at = at
		# its smoke stays in the air where it was
		if is_instance_valid(_trail):
			Effects.leave_smoke(_trail, 2.4)
			_trail = null
		var world := get_tree().current_scene
		var was_cause: String = KillFeed.cause
		KillFeed.cause = "gl" if small else ("rpg" if kind == "rpg" else "law")
		if harmless:
			var was_m: bool = Effects.mute_blast
			Effects.mute_blast = true
			if _flown < arm:
				Effects.bullet_impact(world, at, true)
			else:
				Effects.explosion(world, at, blast, false)
				Effects.he_impact(world, at, blast * 0.56)
			Effects.mute_blast = was_m
			KillFeed.cause = was_cause
			queue_free()
			return
		if struck != null and struck.has_method("take_hit"):
			struck.take_hit(dmg, shooter if is_instance_valid(shooter) else null)
		if _flown < arm:
			# not armed yet: a lump of metal and nothing more
			KillFeed.cause = was_cause
			Effects.bullet_impact(world, at, true)
			if is_instance_valid(shooter) and shooter.has_method("hit_confirm") and struck != null:
				shooter.hit_confirm(false, struck.has_method("is_alive") and not struck.is_alive())
			queue_free()
			return
		# the blast belongs to whoever fired it, for as long as it takes
		var was_credit: Node = Effects.credit
		var was_spare: int = Effects.spare_team
		Effects.credit = shooter if is_instance_valid(shooter) else null
		Effects.spare_team = team
		Effects.explosion(world, at, blast, false)
		Effects.he_impact(world, at, blast * 0.56)
		if small:
			# A 40 mm round kills inside five metres and hurts out to nine.
			# Left to the two above it was lethal at three, and a round put
			# through a window did nothing to the man beside it.
			Effects._blast_infantry(world, at, 9.0)
		Effects.credit = was_credit
		Effects.spare_team = was_spare
		KillFeed.cause = was_cause
		if is_instance_valid(shooter) and shooter.has_method("hit_confirm") and struck != null:
			shooter.hit_confirm(false, struck.has_method("is_alive") and not struck.is_alive())
		queue_free()

## Send one. Used by the player and by the AI alike.
static func rocket(world: Node, shooter: Node, team: int, g: Dictionary, from: Vector3,
		dir: Vector3) -> void:
	var r := Rocket.new()
	r.team = team
	r.shooter = shooter
	r.dmg = float(g["dmg"])
	r.vel = dir * float(g["muzzle"])
	r.kind = String(g.get("id", "law"))
	if r.kind == "rpg":
		# out of the tube slow, then the sustainer; and it goes off on its own
		# at the end of its burn, about nine hundred metres out
		r.boost_to = 295.0
		r.fall = 1.6
		r.life = 4.4
		r.blast = 4.2
	world.add_child(r)
	r.global_position = from + dir * 0.4
	Effects.watch(r, shooter)
	Sfx.play_at(world, "launch", from, 2.0, 1.5, 900.0)
	if Sim.net != null:
		Sim.net.launches.share_round(r)
	Effects.dust(world, from - dir * 1.4, 1.6)        # the backblast

## A 40 mm grenade out of the drum: a round that arcs, arms after ten metres
## and bursts where it lands.
static func grenade40(world: Node, shooter: Node, team: int, g: Dictionary, from: Vector3,
		dir: Vector3) -> void:
	var r := Rocket.new()
	r.team = team
	r.shooter = shooter
	r.dmg = float(g["dmg"])
	r.vel = dir * float(g["muzzle"])
	r.fall = 9.81
	r.blast = 4.8
	r.arm = 10.0
	r.small = true
	r.kind = "gl"
	r.life = 9.0
	world.add_child(r)
	r.global_position = from + dir * 0.3
	Effects.watch(r, shooter)
	Sfx.play_at(world, "launch", from, -4.0, 2.3, 300.0)
	if Sim.net != null:
		Sim.net.launches.share_round(r)

## Which way to send something at `speed` so it falls onto `to` under `fall`:
## the low arc, or zero if it cannot get there at all. A rifle round at a
## hundred metres is a hair above the line; a 40 mm round at three hundred is
## up at twenty degrees, and the straight-line guess that does for the one is
## metres short for the other.
static func lob(from: Vector3, to: Vector3, speed: float, fall: float) -> Vector3:
	var d: Vector3 = to - from
	var flat := Vector2(d.x, d.z)
	var x: float = flat.length()
	if x < 0.5 or fall <= 0.0:
		return d.normalized()
	var v2: float = speed * speed
	var disc: float = v2 * v2 - fall * (fall * x * x + 2.0 * d.y * v2)
	if disc < 0.0:
		return Vector3.ZERO
	var ang: float = atan((v2 - sqrt(disc)) / (fall * x))
	var h: Vector2 = flat / x
	return Vector3(h.x * cos(ang), sin(ang), h.y * cos(ang))

## A shoulder-launched missile onto an aircraft: the same round the manpads
## teams on the ground fire.
static func sam(world: Node, shooter: Node, team: int, from: Vector3, dir: Vector3,
		target: Node3D) -> void:
	var m := Missile.new()
	m.launch("manpads", Transform3D(Basis.looking_at(dir, Vector3.UP), from + dir * 0.6),
		dir * 30.0, shooter, target)
	m.team = team
	world.add_child(m)
	Effects.watch(m, shooter)
	Sfx.play_at(world, "launch", from, 2.0, 1.1, 1400.0)
	if Sim.net != null:
		Sim.net.launches.share(shooter, m)
	Effects.dust(world, from - dir * 1.4, 1.8)
