extends RefCounted
## RS-24 Yars ICBM: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# Strategic. Three stages and a bus of warheads, off a road-mobile
# launcher: one round, and a very long time to put another on the erector.

const SPEC := {"faction": "russia", "name": "RS-24 Yars ICBM", "class": "tel",
			 "hull": Color(0.25, 0.28, 0.22),
			 "hp": 170.0, "power": 600_000.0, "top": 11.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 240.0, "blast": 10.0,
			 "missile": "yars", "rounds": 1}
