extends RefCounted
## Fuel tanker: what `Tank` builds and runs it from (`VehicleSpec.KINDS`). The
## box lorry's cab on a longer chassis: four axles, the front two steering and
## the back two on twin tyres, under a tank of petrol
## (`StreetCars.lorry`, `TankModel._build_lorry`); what is in the tank, and
## what comes of it when it is holed or lit, is `TankerLoad`'s.
##
## `mass` is with the tank full; `cargo_fuel` is what it carries, in litres.

const SPEC := {"faction": "civil", "name": "Fuel tanker", "class": "lav", "civil": true,
			 "style": "tanker", "hull": Color(0.72, 0.12, 0.10),
			 "hp": 110.0, "power": 330_000.0, "top": 25.0, "gun": 0.0, "reach": 0.0,
			 "muzzle": 0.0, "reload": 0.0, "blast": 0.0, "mass": 26000.0,
			 "cargo_fuel": 20000.0,
			 "drive_rear": 0.68, "grip": 0.88,
			 "chassis": {"len": 10.20, "wide": 2.44, "tall": 2.95, "wb": 6.70,
					 "track": 1.00, "r": 0.48, "mount": "car"}}
