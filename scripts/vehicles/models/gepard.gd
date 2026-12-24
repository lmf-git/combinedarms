extends RefCounted
## Gepard 1A2: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "france", "name": "Gepard 1A2", "class": "spaag",
			 "hull": Color(0.32, 0.33, 0.28),
			 "aerial": {"sort": "bar", "wide": 2.1, "high": 0.52, "rpm": 45.0},
			 "radar": 18000.0, "sam_rounds": 6, "sam_reach": 4800.0, "sam_missile": "manpads", "hp": 135.0, "power": 610_000.0, "top": 18.0, "gun": 90.0,
			 "muzzle": 1200.0, "reload": 0.11, "blast": 3.4, "reach": 5500.0}
