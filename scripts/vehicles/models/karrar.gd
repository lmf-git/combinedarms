extends RefCounted
## Karrar: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "iran", "name": "Karrar", "class": "mbt",
			 "hull": Color(0.34, 0.34, 0.26),
			 "mass": 51000.0, "hp": 220.0, "power": 810_000.0, "top": 17.0, "gun": 500.0,
			 "muzzle": 1580.0, "reload": 8.0, "blast": 10.5}
