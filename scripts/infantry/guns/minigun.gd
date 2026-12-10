extends RefCounted
## The M134 minigun, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.
##
## Six barrels round a spindle, the motor and the feed behind them, a carry
## handle over the top and a spade grip under -- the juggernaut's gun.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	var m := k.at("metal")
	var d := k.at("dark")
	var ln: float = g["len"]
	for i in 6:
		var a: float = TAU * float(i) / 6.0
		GunModel.tube(m, 0.011, 0.011, -0.10, -ln, Vector3(cos(a) * 0.032, 0.004 + sin(a) * 0.032, 0), 6)
	GunModel.tube(d, 0.050, 0.050, -0.06, -0.14, Vector3(0, 0.004, 0), 10)        # the clamp
	GunModel.tube(d, 0.046, 0.046, -ln + 0.06, -ln + 0.02, Vector3(0, 0.004, 0), 10)
	GunModel.blk(d, Vector3(0.10, 0.11, 0.20), Vector3(0, 0.004, 0.04))            # housing
	GunModel.blk(m, Vector3(0.06, 0.07, 0.10), Vector3(0, -0.02, 0.17))            # motor
	GunModel.blk(d, Vector3(0.08, 0.10, 0.16), Vector3(-0.09, -0.02, 0.04))        # feed chute
	GunModel.blk(m, Vector3(0.02, 0.10, 0.02), Vector3(0, 0.08, -0.05))            # handle
	GunModel.blk(m, Vector3(0.02, 0.10, 0.02), Vector3(0, 0.08, 0.10))
	GunModel.blk(m, Vector3(0.02, 0.02, 0.17), Vector3(0, 0.13, 0.025))
