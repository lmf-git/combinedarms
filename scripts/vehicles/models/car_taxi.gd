extends RefCounted
## Taxi: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "civil", "name": "Taxi", "class": "lav", "civil": true,
			 "style": "taxi", "hull": Color(0.93, 0.72, 0.08),
			 "hp": 34.0, "power": 95_000.0, "top": 50.0, "gun": 0.0, "reach": 0.0,
			 "muzzle": 0.0, "reload": 0.0, "blast": 0.0, "mass": 1450.0,
			 "drive_rear": 0.68,
			 "chassis": {"len": 4.75, "wide": 1.82, "tall": 1.48, "wb": 2.85,
					 "track": 0.80, "r": 0.32, "mount": "car"}}
