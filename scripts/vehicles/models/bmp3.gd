extends RefCounted
## BMP-3: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "russia", "name": "BMP-3", "class": "ifv",
			 "hull": Color(0.26, 0.30, 0.22),
			 "hp": 145.0, "power": 373_000.0, "top": 19.0, "gun": 105.0,
			 "muzzle": 1050.0, "reload": 0.46, "blast": 5.0}
