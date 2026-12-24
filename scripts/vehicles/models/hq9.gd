extends RefCounted
## HQ-9B: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "china", "name": "HQ-9B", "class": "sam",
			 "hull": Color(0.28, 0.30, 0.26),
			 "aerial": {"sort": "face", "wide": 2.2, "high": 1.6, "lean": 12.0, "at": Vector3(0.0, 3.40, -2.20)},
			 "radar": 74000.0, "hp": 130.0, "power": 410_000.0, "top": 15.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 6.5, "blast": 10.0,
			 "missile": "sam_med", "rounds": 4, "reach": 62000.0}
