extends RefCounted
## CSK-131 Mengshi: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "china", "name": "CSK-131 Mengshi", "class": "lav",
			 "hull": Color(0.28, 0.31, 0.26),
			 "hp": 74.0, "power": 160_000.0, "top": 37.0, "gun": 32.0, "reach": 1800.0,
			 "muzzle": 890.0, "reload": 0.0, "blast": 0.0,
			 "mass": 7500.0,
			 "mg_rate": 0.11, "mg_damage": 32.0,
			 "chassis": {"len": 5.05, "wide": 2.12, "tall": 1.60, "wb": 3.20,
					 "track": 0.92, "r": 0.48, "mount": "ring"}}
