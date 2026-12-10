extends RefCounted
## M1A2 Abrams: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "usa", "name": "M1A2 Abrams", "class": "mbt", "hull": Color(0.31, 0.33, 0.27),
			 "mass": 62000.0, "hp": 300.0, "power": 1_100_000.0, "top": 18.0, "gun": 520.0,
			 "muzzle": 1580.0, "reload": 6.5, "blast": 11.0}
