extends RefCounted
## SAMP/T Mamba: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "france", "name": "SAMP/T Mamba", "class": "sam",
			 "hull": Color(0.32, 0.33, 0.28),
			 "aerial": {"sort": "face", "wide": 1.35, "high": 1.55, "lean": 20.0, "rpm": 60.0, "at": Vector3(0.0, 3.40, -2.20)},
			 "radar": 70000.0, "hp": 125.0, "power": 390_000.0, "top": 15.5, "gun": 400.0,
			 "muzzle": 400.0, "reload": 6.0, "blast": 10.0,
			 "missile": "sam_med", "rounds": 4, "reach": 58000.0}
