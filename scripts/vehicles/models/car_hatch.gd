extends RefCounted
## Hatchback: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "civil", "name": "Hatchback", "class": "lav", "civil": true,
			 "style": "hatch", "hull": Color(0.58, 0.12, 0.10),
			 "hp": 30.0, "power": 70_000.0, "top": 46.0, "gun": 0.0, "reach": 0.0,
			 "muzzle": 0.0, "reload": 0.0, "blast": 0.0, "mass": 1150.0,
			 "drive_rear": 0.32,
			 "chassis": {"len": 4.20, "wide": 1.74, "tall": 1.46, "wb": 2.65,
					 "track": 0.76, "r": 0.32, "mount": "car"}}
