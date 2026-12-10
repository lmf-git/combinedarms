extends RefCounted
## AS-90 Braveheart: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "uk", "name": "AS-90 Braveheart", "class": "spg",
			 "hull": Color(0.29, 0.31, 0.26),
			 "mass": 45000.0, "hp": 185.0, "power": 490_000.0, "top": 14.0, "gun": 890.0,
			 "muzzle": 570.0, "reload": 9.5, "blast": 26.0}
