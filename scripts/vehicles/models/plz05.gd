extends RefCounted
## PLZ-05: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "china", "name": "PLZ-05", "class": "spg",
			 "hull": Color(0.28, 0.30, 0.25),
			 "mass": 35000.0, "hp": 190.0, "power": 520_000.0, "top": 14.0, "gun": 900.0,
			 "muzzle": 580.0, "reload": 9.0, "blast": 26.5}
