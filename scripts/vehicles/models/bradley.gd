extends RefCounted
## M2A3 Bradley: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# ------------------------------------------------ infantry fighting vehicles
# The gap between a 4x4 and sixty-two tonnes of tank. An autocannon rather
# than a main gun: it fires fast, it will not trouble frontal armour, and it
# ruins anything softer.

const SPEC := {"faction": "usa", "name": "M2A3 Bradley", "class": "ifv",
			 "hull": Color(0.31, 0.33, 0.27),
			 "hp": 160.0, "power": 447_000.0, "top": 18.0, "gun": 95.0,
			 "muzzle": 1100.0, "reload": 0.42, "blast": 4.5}
