extends RefCounted
## Zircon TEL: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "russia", "name": "Zircon TEL", "class": "tel", "hull": Color(0.24, 0.26, 0.28),
			 "hp": 130.0, "power": 400_000.0, "top": 16.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 40.0, "blast": 10.0,
			 "missile": "zircon", "rounds": 2}
