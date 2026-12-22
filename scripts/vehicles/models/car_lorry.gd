extends RefCounted
## Box lorry: what `Tank` builds and runs it from (`VehicleSpec.KINDS`). The
## one parked in a town's street (`TownSet`, `StreetCars.lorry`), got into and
## driven away. Built by `TankModel._build_lorry`.

const SPEC := {"faction": "civil", "name": "Box lorry", "class": "lav", "civil": true,
			 "style": "lorry", "hull": Color(0.86, 0.86, 0.84),
			 "hp": 70.0, "power": 210_000.0, "top": 27.0, "gun": 0.0, "reach": 0.0,
			 "muzzle": 0.0, "reload": 0.0, "blast": 0.0, "mass": 7500.0,
			 "drive_rear": 0.68, "grip": 0.92,
			 "chassis": {"len": 7.60, "wide": 2.44, "tall": 3.50, "wb": 4.70,
					 "track": 1.00, "r": 0.48, "mount": "car"}}
