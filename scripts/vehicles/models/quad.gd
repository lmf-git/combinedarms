extends RefCounted
## M1161 QUAD ATV: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# A quad bike: one man astride it, a light machine gun on the front rack,
# quick across anything and narrow enough to drive up a transport's ramp
# into its hold (`Tank._try_hold`).

const SPEC := {"faction": "usa", "name": "M1161 QUAD ATV", "class": "lav",
			 "hull": Color(0.36, 0.38, 0.30),
			 "hp": 28.0, "power": 26_000.0, "top": 20.0, "gun": 22.0, "reach": 1200.0,
			 "muzzle": 850.0, "reload": 0.0, "blast": 0.0,
			 "mass": 420.0,
			 "mg_rate": 0.09, "mg_damage": 22.0,
			 "chassis": {"len": 2.10, "wide": 1.20, "tall": 1.10, "wb": 1.30,
					 "track": 0.47, "r": 0.29, "mount": "quad"}}
