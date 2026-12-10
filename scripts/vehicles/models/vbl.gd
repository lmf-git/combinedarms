extends RefCounted
## Panhard VBL: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "france", "name": "Panhard VBL", "class": "lav",
			 "hull": Color(0.29, 0.32, 0.28),
			 "hp": 78.0, "power": 71_000.0, "top": 26.0, "gun": 28.0, "reach": 1600.0,
			 "muzzle": 860.0, "reload": 0.0, "blast": 0.0,
			 "mass": 4000.0,
			 "mg_rate": 0.12, "mg_damage": 28.0,
			 "chassis": {"len": 3.95, "wide": 2.02, "tall": 1.58, "wb": 2.50,
					 "track": 0.84, "r": 0.45, "mount": "ring"}}
