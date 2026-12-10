extends RefCounted
## M109A7 Paladin: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "usa", "name": "M109A7 Paladin", "class": "spg", "hull": Color(0.30, 0.32, 0.26),
			 "mass": 28000.0, "hp": 190.0, "power": 520_000.0, "top": 13.5, "gun": 900.0,
			 "muzzle": 560.0, "reload": 9.0, "blast": 26.0}
