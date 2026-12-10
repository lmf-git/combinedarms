extends RefCounted
## Warrior FV510: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "uk", "name": "Warrior FV510", "class": "ifv",
			 "hull": Color(0.30, 0.32, 0.27),
			 "hp": 155.0, "power": 410_000.0, "top": 17.5, "gun": 90.0,
			 "muzzle": 1080.0, "reload": 0.44, "blast": 4.4}
