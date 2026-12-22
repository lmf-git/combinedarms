extends RefCounted
## SUV: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "civil", "name": "SUV", "class": "lav", "civil": true,
			 "style": "suv", "hull": Color(0.12, 0.12, 0.13),
			 "hp": 40.0, "power": 150_000.0, "top": 48.0, "gun": 0.0, "reach": 0.0,
			 "muzzle": 0.0, "reload": 0.0, "blast": 0.0, "mass": 2100.0,
			 "drive_rear": 0.5, "grip": 1.2,
			 "chassis": {"len": 4.95, "wide": 1.92, "tall": 1.78, "wb": 2.97,
					 "track": 0.85, "r": 0.38, "mount": "car"}}
