extends RefCounted
## Khorramshahr TEL: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "iran", "name": "Khorramshahr TEL", "class": "tel",
			 "hull": Color(0.30, 0.32, 0.26),
			 "hp": 150.0, "power": 470_000.0, "top": 13.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 95.0, "blast": 10.0,
			 "missile": "khorram", "rounds": 1}
