extends RefCounted
## PGZ-09: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "china", "name": "PGZ-09", "class": "spaag",
			 "hull": Color(0.28, 0.30, 0.25),
			 "aerial": {"sort": "bar", "wide": 1.8, "high": 0.62, "rpm": 40.0},
			 "radar": 17000.0, "sam_rounds": 6, "sam_reach": 4800.0, "sam_missile": "manpads", "hp": 130.0, "power": 520_000.0, "top": 16.0, "gun": 85.0,
			 "muzzle": 1150.0, "reload": 0.11, "blast": 3.2, "reach": 5000.0}
