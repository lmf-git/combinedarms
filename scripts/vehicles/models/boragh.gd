extends RefCounted
## Boragh: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "iran", "name": "Boragh", "class": "ifv",
			 "hull": Color(0.34, 0.35, 0.26),
			 "hp": 120.0, "power": 330_000.0, "top": 17.0, "gun": 78.0,
			 "muzzle": 1000.0, "reload": 0.50, "blast": 4.0}
