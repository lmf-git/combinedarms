extends RefCounted
## AMX-56 Leclerc: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "france", "name": "AMX-56 Leclerc", "class": "mbt",
			 "hull": Color(0.32, 0.34, 0.28),
			 "mass": 56000.0, "hp": 255.0, "power": 1_100_000.0, "top": 19.0, "gun": 530.0,
			 "muzzle": 1620.0, "reload": 5.5, "blast": 11.0}
