extends RefCounted
## Jackal 2 MWMIK: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "uk", "name": "Jackal 2 MWMIK", "class": "lav",
			 "hull": Color(0.42, 0.38, 0.27),
			 "hp": 62.0, "power": 138_000.0, "top": 36.0, "gun": 32.0, "reach": 1800.0,
			 "muzzle": 890.0, "reload": 0.0, "blast": 0.0,
			 "mass": 7100.0,
			 "mg_rate": 0.10, "mg_damage": 32.0,
			 "chassis": {"len": 5.40, "wide": 2.10, "tall": 1.28, "wb": 3.05,
					 "track": 0.90, "r": 0.52, "mount": "open"}}
