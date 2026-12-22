extends RefCounted
## Pickup truck: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "civil", "name": "Pickup truck", "class": "lav", "civil": true,
			 "style": "pickup", "hull": Color(0.74, 0.74, 0.72),
			 "hp": 42.0, "power": 160_000.0, "top": 46.0, "gun": 0.0, "reach": 0.0,
			 "muzzle": 0.0, "reload": 0.0, "blast": 0.0, "mass": 2300.0,
			 "drive_rear": 0.68, "grip": 1.2,
			 "chassis": {"len": 5.30, "wide": 1.92, "tall": 1.80, "wb": 3.20,
					 "track": 0.85, "r": 0.38, "mount": "car"}}
