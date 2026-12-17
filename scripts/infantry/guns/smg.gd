extends RefCounted
## The H&K MP7, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	# the whole receiver is polymer: tall at the back, sloped off at the front
	GunModel.slab(f, GunModel._p([0.105, -0.026, 0.105, 0.032, -0.098, 0.032, -0.140, 0.012, -0.140, -0.034,
		-0.070, -0.048, 0.030, -0.048, 0.090, -0.040]), 0.022)
	GunModel.rail(m, 0.098, -0.10, 0.032, 0.010)
	GunModel.blk(m, Vector3(0.030, 0.010, 0.014), Vector3(0, 0.040, 0.098))
	# the grip the magazine goes up through
	GunModel.slab(f, GunModel._p([0.026, -0.044, 0.078, -0.044, 0.098, -0.145, 0.046, -0.152]), 0.018)
	GunModel.blk(m, Vector3(0.010, 0.005, 0.054), Vector3(0, -0.080, -0.006))
	GunModel.blk(m, Vector3(0.010, 0.030, 0.006), Vector3(0, -0.064, -0.033))
	# folding fore grip
	GunModel.slab(f, GunModel._p([-0.128, -0.036, -0.160, -0.036, -0.172, -0.112, -0.142, -0.112]), 0.013)
	GunModel.tube(m, 0.008, 0.008, -0.140, -ln - 0.005, Vector3(0, 0.004, 0), 8)
	GunModel.tube(m, 0.0105, 0.0105, -ln + 0.012, -ln - 0.02, Vector3(0, 0.004, 0), 8)
	# the telescoping stock: two rods and a plate
	var b: float = 0.09 + sk
	for sx in [-1.0, 1.0]:
		GunModel.blk(m, Vector3(0.006, 0.006, b - 0.10), Vector3(sx * 0.016, -0.006, (b + 0.10) * 0.5))
	GunModel.slab(f, GunModel._p([b - 0.024, 0.022, b, 0.022, b, -0.078, b - 0.024, -0.078]), 0.022)
	# the long magazine, standing out of the bottom of the grip
	var ml: float = float(g["mag_len"])
	GunModel.slab(k.at("mag"), GunModel._p([0.034, -0.08, 0.068, -0.08, 0.072 + ml * 0.20, -0.07 - ml,
		0.040 + ml * 0.20, -0.07 - ml]), 0.012)
	GunModel.sights(k, g, -0.088, 0.042)
