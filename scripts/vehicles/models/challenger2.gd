extends RefCounted
## Challenger 2: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# ------------------------------------------------- more of what exists
# Filling the holes in the order of battle. Britain and France had no
# artillery of any kind, China had no gun or rocket artillery, and Iran had
# no tank — so three of the six factions could not put a fire mission on the
# map at all.

const SPEC := {"faction": "uk", "name": "Challenger 2", "class": "mbt",
			 "hull": Color(0.30, 0.32, 0.27),
			 "mass": 64000.0, "hp": 290.0, "power": 890_000.0, "top": 16.0, "gun": 540.0,
			 "muzzle": 1600.0, "reload": 7.0, "blast": 11.0}
