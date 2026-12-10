extends RefCounted
## DF-41 ICBM: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "china", "name": "DF-41 ICBM", "class": "tel",
			 "hull": Color(0.27, 0.30, 0.24),
			 "hp": 170.0, "power": 600_000.0, "top": 11.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 240.0, "blast": 10.0,
			 "missile": "df41", "rounds": 1}
