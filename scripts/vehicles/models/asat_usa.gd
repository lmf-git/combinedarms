extends RefCounted
## GMD-A ASAT launcher: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# ------------------------------------------------ anti-satellite
# A direct-ascent launcher. It shoots at nothing in the atmosphere: the only
# thing it can engage is in orbit, and the round is most of a space launch
# vehicle. One tube, one round, and a very long reload.

const SPEC := {"faction": "usa", "name": "GMD-A ASAT launcher", "class": "asat",
			 "hull": Color(0.30, 0.32, 0.28),
			 "hp": 140.0, "power": 430_000.0, "top": 13.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 150.0, "blast": 10.0,
			 "missile": "asat", "rounds": 1, "reach": 700000.0}
