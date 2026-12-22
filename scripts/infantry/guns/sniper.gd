extends RefCounted
## The M2010, as `GunModel.build` draws it: its finish and its shape.
## Weapon space and the parts kit are `GunModel`'s; the helpers it draws with
## (`slab`, `blk`, `tube`, `sights` ...) are there too.

## The knob on the end of the bolt handle, turned down.
const BOLT_KNOB := Vector3(0.064, -0.004, 0.091)

static func build(k: GunModel.Kit, g: Dictionary) -> void:
	k.mats["furn"] = MeshKit.mat(GunModel.COYOTE, 0.8, 0.03)
	var m := k.at("metal")
	var f := k.at("furn")
	var ln: float = g["len"]
	var sk: float = g["stock"]
	# a round bolt action sat in a chassis, the bolt handle out to the right
	GunModel.bolt_receiver(m, 0.020, Vector2(-14.0, 62.0))
	# -- a part of its own, turning about the bore: lifted, drawn back, pushed
	# home and turned down again with every round (`Pilot._bolt_worked`)
	var bt := k.at("bolt")
	k.pivots["bolt"] = Vector3(0, 0.004, 0)
	k.mats["bolt"] = MeshKit.mat(Color(0.52, 0.52, 0.54), 0.30, 0.75)
	GunModel.tube(bt, 0.0135, 0.0135, 0.083, -0.088, Vector3(0, 0.004, 0), 12)
	GunModel.blk(bt, Vector3(0.003, 0.005, 0.060), Vector3(0.0130, 0.006, -0.056))
	GunModel.tube(bt, 0.0150, 0.0140, 0.122, 0.084, Vector3(0, 0.004, 0), 12)
	GunModel.blk(bt, Vector3(0.050, 0.009, 0.010), Vector3(0.036, 0.002, 0.091))
	GunModel.blk(bt, Vector3(0.018, 0.018, 0.018), BOLT_KNOB)
	GunModel.rail(m, 0.075, -0.125, 0.024, 0.010)
	GunModel.slab(f, GunModel._p([0.090, -0.012, -0.156, -0.012, -0.156, -0.050, -0.042, -0.050, -0.036, -0.060,
		0.090, -0.054]), 0.026)
	GunModel.tube(f, 0.028, 0.028, -0.13, -0.47, Vector3(0, 0.004, 0), 8)
	GunModel.rail(m, -0.135, -0.46, 0.032, 0.010)
	GunModel.pistol_grip(f, 1.0, 0.017)
	GunModel.trigger_guard(m, -0.06)
	GunModel.tube(m, 0.0105, 0.0105, -0.47, -ln + 0.07, Vector3(0, 0.004, 0), 8)
	GunModel.tube(m, 0.017, 0.017, -ln + 0.07, -ln - 0.02, Vector3(0, 0.004, 0), 10)
	# the folding stock with its cheek riser, and the monopod under the butt
	var b: float = 0.09 + sk
	GunModel.slab(f, GunModel._p([0.090, -0.012, 0.206, -0.012, 0.216, 0.036, b - 0.035, 0.036, b, 0.030,
		b, -0.112, b - 0.034, -0.112, b - 0.05, -0.052, 0.120, -0.042, 0.090, -0.042]), 0.021)
	GunModel.blk(m, Vector3(0.012, 0.050, 0.012), Vector3(0, -0.082, b - 0.06))
	GunModel.blk(m, Vector3(0.046, 0.146, 0.012), Vector3(0, -0.040, b - 0.004))
	GunModel.box_mag(k.at("mag"), "sniper", -0.150, -0.040, -0.050, float(g["mag_len"]) + 0.022, 0.0125)
	GunModel.sights(k, g, -0.40, 0.034)
