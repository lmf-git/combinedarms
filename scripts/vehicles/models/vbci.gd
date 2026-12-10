extends RefCounted
## VBCI: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "france", "name": "VBCI", "class": "ifv",
			 "hull": Color(0.32, 0.34, 0.28),
			 "hp": 140.0, "power": 405_000.0, "top": 20.0, "gun": 88.0,
			 "muzzle": 1090.0, "reload": 0.44, "blast": 4.3}
