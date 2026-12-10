extends RefCounted
## T-90M Proryv: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "russia", "name": "T-90M Proryv", "class": "mbt", "hull": Color(0.26, 0.30, 0.22),
			"mass": 46000.0, "hp": 250.0, "power": 840_000.0, "top": 16.5, "gun": 560.0,
			"muzzle": 1660.0, "reload": 7.5, "blast": 11.5}
