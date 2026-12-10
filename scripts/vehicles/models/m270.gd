extends RefCounted
## M270 MLRS: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# `muzzle` is the launch speed the ballistic solution is worked out from, and
# for a rocket it has to stand in for the whole boost -- a rocket is not a
# shell that leaves at its top speed and coasts. At 420 m/s the arc closes
# at v^2/g, which is eighteen kilometres, so an M270 could not reach twenty:
# these are set from the reach the launcher is supposed to have.

const SPEC := {"faction": "usa", "name": "M270 MLRS", "class": "mlrs", "hull": Color(0.28, 0.31, 0.25),
			 "mass": 25000.0, "hp": 160.0, "power": 480_000.0, "top": 15.0, "gun": 420.0,
			 "muzzle": 630.0, "reload": 26.0, "blast": 19.0, "salvo": 12, "ripple": 0.55}
