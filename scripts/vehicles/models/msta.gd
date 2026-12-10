extends RefCounted
## 2S19 Msta-S: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "russia", "name": "2S19 Msta-S", "class": "spg", "hull": Color(0.25, 0.29, 0.21),
			 "mass": 42000.0, "hp": 185.0, "power": 626_000.0, "top": 13.0, "gun": 940.0,
			 "muzzle": 590.0, "reload": 10.0, "blast": 27.0}
