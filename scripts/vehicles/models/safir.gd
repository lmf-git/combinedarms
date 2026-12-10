extends RefCounted
## Safir 4x4: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "iran", "name": "Safir 4x4", "class": "lav",
			 "hull": Color(0.38, 0.37, 0.26),
			 "hp": 48.0, "power": 78_000.0, "top": 30.0, "gun": 24.0, "reach": 1500.0,
			 "muzzle": 840.0, "reload": 0.0, "blast": 0.0,
			 "mass": 2400.0,
			 "mg_rate": 0.13, "mg_damage": 24.0,
			 "chassis": {"len": 3.80, "wide": 1.74, "tall": 1.24, "wb": 2.40,
					 "track": 0.78, "r": 0.42, "mount": "open"}}
