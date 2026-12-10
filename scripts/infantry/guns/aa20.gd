extends RefCounted
## The AA-12, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.
##
## The automatic shotgun: a long square receiver with the rail along its whole
## top, a short barrel out of the front of it, and the drum hung underneath.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	var m := k.at("metal")
	var d := k.at("dark")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	GunModel.slab(d, GunModel._p([0.100, -0.022, 0.100, 0.036, -0.330, 0.036, -0.345, 0.020, -0.345, -0.030,
		-0.120, -0.030, -0.110, -0.022]), 0.026)
	GunModel.rail(m, 0.095, -0.335, 0.036, 0.012)
	# vents down the side of the fore end, and the charging handle
	for i in 5:
		GunModel.blk(m, Vector3(0.054, 0.010, 0.022), Vector3(0, 0.004, -0.17 - i * 0.034))
	GunModel.blk(m, Vector3(0.012, 0.012, 0.02), Vector3(-0.03, 0.020, -0.24))
	GunModel.slab(f, GunModel._p([0.085, -0.022, -0.112, -0.022, -0.112, -0.064, -0.050, -0.064, -0.040, -0.052,
		0.060, -0.052, 0.085, -0.034]), 0.024)
	GunModel.pistol_grip(f, 1.0, 0.017)
	GunModel.trigger_guard(m)
	GunModel.tube(m, 0.0135, 0.0135, -0.345, -ln - 0.02, Vector3(0, 0.004, 0), 10)
	GunModel.blk(m, Vector3(0.016, 0.030, 0.016), Vector3(0, 0.024, -ln + 0.01))
	var b: float = 0.10 + sk
	GunModel.slab(f, GunModel._p([0.100, 0.030, b, 0.030, b, -0.105, b - 0.030, -0.105, b - 0.07, -0.05,
		0.120, -0.040, 0.100, -0.022]), 0.022)
	GunModel.blk(m, Vector3(0.046, 0.137, 0.012), Vector3(0, -0.037, b - 0.006))
	# the drum: a neck into the well, and the round magazine under it
	var mz := -0.076
	var rr: float = 0.032 + float(g["mag_len"]) * 0.33
	GunModel.slab(k.at("mag"), GunModel._p([mz + 0.026, -0.03, mz - 0.026, -0.03, mz - 0.026, -0.072,
		mz + 0.026, -0.072]), 0.014)
	var circ := PackedVector2Array()
	for i in 18:
		var a: float = TAU * float(i) / 18.0
		circ.append(Vector2(mz + cos(a) * rr, -0.066 - rr + sin(a) * rr))
	GunModel.slab(k.at("mag"), circ, 0.034)
	GunModel.sights(k, g, -0.32, 0.046)
