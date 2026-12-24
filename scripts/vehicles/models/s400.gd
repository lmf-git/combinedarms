extends RefCounted
## S-400 Triumf: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "russia", "name": "S-400 Triumf", "class": "sam",
			 "hull": Color(0.26, 0.29, 0.23),
			 "aerial": {"sort": "face", "wide": 2.3, "high": 1.55, "lean": 6.0, "rpm": 12.0, "at": Vector3(0.0, 3.40, -2.20)},
			 "radar": 84000.0, "hp": 135.0, "power": 420_000.0, "top": 15.5, "gun": 400.0,
			 "muzzle": 400.0, "reload": 6.0, "blast": 10.0,
			 "missile": "sam_med", "rounds": 4, "reach": 65000.0}
