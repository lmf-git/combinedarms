extends RefCounted
## The KRISS Vector, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	GunModel.slab(f, GunModel._p([0.100, -0.010, 0.100, 0.030, -0.135, 0.030, -0.135, -0.010]), 0.021)
	GunModel.rail(m, 0.095, -0.135, 0.030)
	# the lower: the big angled block under the barrel the recoil goes down into
	GunModel.slab(f, GunModel._p([0.100, -0.010, -0.135, -0.010, -0.160, -0.022, -0.160, -0.052, -0.098, -0.104,
		-0.050, -0.080, -0.030, -0.046, 0.100, -0.040]), 0.025)
	GunModel.slab(f, GunModel._p([0.034, -0.038, 0.068, -0.038, 0.094, -0.134, 0.060, -0.140]), 0.016)
	GunModel.blk(m, Vector3(0.010, 0.005, 0.05), Vector3(0, -0.078, 0.002))
	# barrel shroud, the barrel out of it
	GunModel.tube(m, 0.015, 0.015, -0.135, -ln + 0.005, Vector3(0, 0.004, 0), 8)
	GunModel.tube(m, 0.008, 0.008, -ln + 0.005, -ln - 0.02, Vector3(0, 0.004, 0), 8)
	var b: float = 0.09 + sk
	GunModel.slab(f, GunModel._p([0.100, 0.024, b, 0.028, b, -0.078, b - 0.022, -0.078, b - 0.05, -0.014,
		0.100, -0.008]), 0.017)
	var ml: float = float(g["mag_len"])
	GunModel.slab(k.at("mag"), GunModel.mag_prof(-0.074, -0.040, -0.06, ml + 0.01, 0.0), 0.012)
	GunModel.sights(k, g, -0.13, 0.040)
