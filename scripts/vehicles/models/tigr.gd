extends RefCounted
## GAZ-2330 Tigr: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "russia", "name": "GAZ-2330 Tigr", "class": "lav",
			 "hull": Color(0.27, 0.30, 0.23),
			 "hp": 76.0, "power": 153_000.0, "top": 35.0, "gun": 34.0, "reach": 1800.0,
			 "muzzle": 890.0, "reload": 0.0, "blast": 0.0,
			 "mass": 7800.0,
			 "mg_rate": 0.11, "mg_damage": 34.0,
			 "chassis": {"len": 5.70, "wide": 2.30, "tall": 1.55, "wb": 3.30,
					 "track": 0.96, "r": 0.50, "mount": "ring"}}
