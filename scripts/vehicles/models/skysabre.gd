extends RefCounted
## Sky Sabre: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "uk", "name": "Sky Sabre", "class": "sam",
			 "hull": Color(0.30, 0.32, 0.27),
			 "aerial": {"sort": "face", "wide": 1.9, "high": 0.85, "lean": 4.0, "rpm": 60.0, "at": Vector3(0.0, 3.40, -2.20)},
			 "radar": 54000.0, "hp": 115.0, "power": 380_000.0, "top": 16.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 5.5, "blast": 10.0,
			 "missile": "sam_med", "rounds": 4, "reach": 45000.0}
