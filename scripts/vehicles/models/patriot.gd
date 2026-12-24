extends RefCounted
## MIM-104 Patriot: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# ------------------------------------------------------ air defence
# There have always been surface-to-air batteries shooting at you and no way
# to be the one doing the shooting. A battery is a lorry with a radar and
# four rounds on it: it does not lay a gun, it acquires an aircraft and
# sends a missile, and everything that makes it dangerous is in the round.

const SPEC := {"faction": "usa", "name": "MIM-104 Patriot", "class": "sam",
			 "hull": Color(0.31, 0.33, 0.28),
			 "aerial": {"sort": "face", "wide": 2.3, "high": 1.75, "lean": 16.0, "at": Vector3(0.0, 3.40, -2.20)},
			 "radar": 78000.0, "hp": 130.0, "power": 400_000.0, "top": 15.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 6.0, "blast": 10.0,
			 "missile": "sam_med", "rounds": 4, "reach": 65000.0}
