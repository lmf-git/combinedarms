extends RefCounted
## Bavar-373: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "iran", "name": "Bavar-373", "class": "sam",
			 "hull": Color(0.34, 0.35, 0.27),
			 "aerial": {"sort": "face", "wide": 2.0, "high": 1.35, "lean": 10.0, "rpm": 20.0, "at": Vector3(0.0, 3.40, -2.20)},
			 "radar": 62000.0, "hp": 120.0, "power": 380_000.0, "top": 14.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 8.0, "blast": 10.0,
			 "missile": "sam_med", "rounds": 3, "reach": 52000.0}
