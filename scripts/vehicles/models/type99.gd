extends RefCounted
## ZTZ-99A: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "china", "name": "ZTZ-99A", "class": "mbt", "hull": Color(0.29, 0.31, 0.26),
			   "mass": 58000.0, "hp": 260.0, "power": 1_000_000.0, "top": 17.5, "gun": 540.0,
			   "muzzle": 1600.0, "reload": 7.0, "blast": 11.0}
