extends RefCounted
## Nudol ASAT launcher: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "russia", "name": "Nudol ASAT launcher", "class": "asat",
			 "hull": Color(0.25, 0.28, 0.23),
			 "hp": 140.0, "power": 430_000.0, "top": 13.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 150.0, "blast": 10.0,
			 "missile": "asat", "rounds": 1, "reach": 700000.0}
