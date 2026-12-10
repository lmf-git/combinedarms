extends RefCounted
## ZBD-04A: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "china", "name": "ZBD-04A", "class": "ifv",
			 "hull": Color(0.28, 0.31, 0.25),
			 "hp": 150.0, "power": 440_000.0, "top": 18.5, "gun": 100.0,
			 "muzzle": 1070.0, "reload": 0.45, "blast": 4.8}
