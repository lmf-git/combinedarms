extends RefCounted
## M-SHORAD Stryker: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# ------------------------------------------- self propelled anti-aircraft
# Short range air defence with a gun rather than a round. Nothing else on
# the field can touch a helicopter at two kilometres.

const SPEC := {"faction": "usa", "name": "M-SHORAD Stryker", "class": "spaag",
			 "hull": Color(0.31, 0.33, 0.28),
			 "aerial": {"sort": "plates"},
			 "radar": 16000.0, "sam_rounds": 8, "sam_reach": 4800.0, "sam_missile": "manpads", "hp": 120.0, "power": 260_000.0, "top": 26.0, "gun": 70.0,
			 "muzzle": 1100.0, "reload": 0.10, "blast": 3.0, "reach": 4000.0}
