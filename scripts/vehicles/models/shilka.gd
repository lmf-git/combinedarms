extends RefCounted
## ZSU-23-4 Shilka: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "russia", "name": "ZSU-23-4 Shilka", "class": "spaag",
			 "hull": Color(0.26, 0.29, 0.23),
			 "aerial": {"sort": "dish", "wide": 1.05, "rpm": 24.0, "at": Vector3(0.0, 0.72, 0.52)},
			 "radar": 11000.0, "sam_rounds": 4, "sam_reach": 4500.0, "sam_missile": "manpads", "hp": 110.0, "power": 205_000.0, "top": 14.0, "gun": 55.0,
			 "muzzle": 970.0, "reload": 0.06, "blast": 2.4, "reach": 2600.0}
