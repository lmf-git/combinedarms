extends RefCounted
## Fattah TEL: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "iran", "name": "Fattah TEL", "class": "tel", "hull": Color(0.34, 0.36, 0.28),
			 "hp": 130.0, "power": 380_000.0, "top": 15.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 46.0, "blast": 10.0,
			 "missile": "fattah", "rounds": 2}
