extends RefCounted
## Panel van: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "civil", "name": "Panel van", "class": "lav", "civil": true,
			 "style": "van", "hull": Color(0.86, 0.86, 0.84),
			 "hp": 38.0, "power": 100_000.0, "top": 40.0, "gun": 0.0, "reach": 0.0,
			 "muzzle": 0.0, "reload": 0.0, "blast": 0.0, "mass": 2000.0,
			 "drive_rear": 0.68, "grip": 1.12,
			 "chassis": {"len": 4.90, "wide": 1.90, "tall": 1.98, "wb": 3.00,
					 "track": 0.84, "r": 0.33, "mount": "car"}}
