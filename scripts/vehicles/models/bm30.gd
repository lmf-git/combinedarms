extends RefCounted
## BM-30 Smerch: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "russia", "name": "BM-30 Smerch", "class": "mlrs", "hull": Color(0.24, 0.28, 0.20),
			 "mass": 43700.0, "hp": 150.0, "power": 440_000.0, "top": 14.0, "gun": 470.0,
			 "muzzle": 780.0, "reload": 30.0, "blast": 21.0, "salvo": 12, "ripple": 0.6}
