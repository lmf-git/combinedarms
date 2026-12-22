extends RefCounted
## Estate car: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "civil", "name": "Estate car", "class": "lav", "civil": true,
			 "style": "estate", "hull": Color(0.20, 0.27, 0.40),
			 "hp": 34.0, "power": 100_000.0, "top": 50.0, "gun": 0.0, "reach": 0.0,
			 "muzzle": 0.0, "reload": 0.0, "blast": 0.0, "mass": 1500.0,
			 "drive_rear": 0.32,
			 "chassis": {"len": 4.85, "wide": 1.82, "tall": 1.48, "wb": 2.82,
					 "track": 0.80, "r": 0.32, "mount": "car"}}
