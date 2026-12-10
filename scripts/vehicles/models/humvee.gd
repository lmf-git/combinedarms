extends RefCounted
## M1151 HMMWV: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# ------------------------------------------------------- light 4x4s
# Protected patrol vehicles. Not armour: a chassis, a crew cab, four coil
# sprung wheels that steer, and whatever is bolted to the roof. They are
# here to move about quickly and to get somewhere a tank cannot, and they
# lose any argument with something that has a gun on it.

const SPEC := {"faction": "usa", "name": "M1151 HMMWV", "class": "lav",
			 "hull": Color(0.33, 0.35, 0.29),
			 "hp": 70.0, "power": 142_000.0, "top": 31.0, "gun": 34.0, "reach": 1800.0,
			 "muzzle": 890.0, "reload": 0.0, "blast": 0.0,
			 "mass": 5400.0,
			 "mg_rate": 0.11, "mg_damage": 34.0,
			 "chassis": {"len": 4.90, "wide": 2.20, "tall": 1.42, "wb": 3.30,
					 "track": 0.92, "r": 0.47, "mount": "ring"}}
