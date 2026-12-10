extends RefCounted
## Kalibr TEL: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# Transporter erector launchers. These do not shoot: they raise a canister
# and send a missile, and the missile does the rest. Everything that makes
# them worth having is in the round, so the vehicle is a chassis and a
# reload time.

const SPEC := {"faction": "russia", "name": "Kalibr TEL", "class": "tel", "hull": Color(0.26, 0.29, 0.24),
			 "hp": 130.0, "power": 400_000.0, "top": 16.0, "gun": 400.0,
			 "muzzle": 400.0, "reload": 34.0, "blast": 10.0,
			 "missile": "kalibr", "rounds": 4}
