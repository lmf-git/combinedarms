extends RefCounted
## Minuteman III ICBM: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "usa", "name": "Minuteman III ICBM", "class": "tel",
			 "hull": Color(0.31, 0.33, 0.27),
			 "hp": 170.0, "power": 600_000.0, "top": 11.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 240.0, "blast": 10.0,
			 "missile": "minuteman", "rounds": 1}
