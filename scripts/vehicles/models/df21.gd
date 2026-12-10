extends RefCounted
## DF-21D TEL: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

const SPEC := {"faction": "china", "name": "DF-21D TEL", "class": "tel",
			 "hull": Color(0.27, 0.29, 0.25),
			 "hp": 145.0, "power": 450_000.0, "top": 14.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 85.0, "blast": 10.0,
			 "missile": "df21d", "rounds": 1}
