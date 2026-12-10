extends RefCounted
## AUF1 155: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# The obvious French gun is the CAESAR, and the CAESAR is a lorry with a
# howitzer on the back — 79 km/h on road wheels. Built on the tracked hull
# this class actually models it could only make 9.4 m/s of its own 22, so it
# is the AUF1 instead, which is tracked and belongs on this chassis.

const SPEC := {"faction": "france", "name": "AUF1 155", "class": "spg",
			 "hull": Color(0.33, 0.34, 0.27),
			 "mass": 42000.0, "hp": 180.0, "power": 500_000.0, "top": 13.5, "gun": 880.0,
			 "muzzle": 600.0, "reload": 8.5, "blast": 26.0}
