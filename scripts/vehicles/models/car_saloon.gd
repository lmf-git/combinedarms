extends RefCounted
## Saloon car: what `Tank` builds and runs it from (`VehicleSpec.KINDS`).
##
## What only this vehicle has -- the parts its class's shared hull and turret
## do not make -- goes in `static func details(tank: Tank, body: Material,
## dark: Material)`, which `TankModel.build` calls once the common model is up.

# ------------------------------------------------------- civilian cars
# The cars in a town's streets, to drive: no gun and no armour, a body the
# shape of `StreetCars` and its own wheels on coils. The chassis is that
# style's sizes (`StreetCars.dims`): the track is the wheel's distance out
# from the middle, the roof how tall it is. A parked one is got into in the
# street (`TownSet.take_car`), in the paint it was parked in.

const SPEC := {"faction": "civil", "name": "Saloon car", "class": "lav", "civil": true,
			 "style": "saloon", "hull": Color(0.42, 0.44, 0.47),
			 "hp": 34.0, "power": 95_000.0, "top": 50.0, "gun": 0.0, "reach": 0.0,
			 "muzzle": 0.0, "reload": 0.0, "blast": 0.0, "mass": 1400.0,
			 "drive_rear": 0.32,
			 "chassis": {"len": 4.75, "wide": 1.82, "tall": 1.44, "wb": 2.85,
					 "track": 0.80, "r": 0.32, "mount": "car"}}
