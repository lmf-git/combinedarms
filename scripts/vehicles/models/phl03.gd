extends RefCounted
## PHL-03: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "china", "name": "PHL-03", "class": "mlrs",
			 "hull": Color(0.26, 0.29, 0.24),
			 "mass": 43000.0, "hp": 155.0, "power": 460_000.0, "top": 14.5, "gun": 460.0,
			 "muzzle": 760.0, "reload": 28.0, "blast": 20.0, "salvo": 12, "ripple": 0.58}
