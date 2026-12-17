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
	var mz: float = GunModel.AA_MAG_Z
	if g.get("drum", false):
		# the drum: a neck into the well, and the round magazine under it
		var rr: float = 0.032 + float(g["mag_len"]) * 0.33
		GunModel.slab(k.at("mag"), GunModel._p([mz + 0.026, -0.03, mz - 0.026, -0.03, mz - 0.026, -0.072,
			mz + 0.026, -0.072]), 0.014)
		var circ := PackedVector2Array()
		for i in 18:
			var a: float = TAU * float(i) / 18.0
			circ.append(Vector2(mz + cos(a) * rr, -0.066 - rr + sin(a) * rr))
		GunModel.slab(k.at("mag"), circ, 0.034)
	else:
		_box(k, g, mz)
	GunModel.sights(k, g, -0.32, 0.046)

## The straight box of eight: a shell long fore and aft and eight shells
## deep, the lips open at the top, a window down each side to count them
## by, and its base plate. Drawn as its walls round the shells
## (`GunModel._shells_in`), not a block over them.
static func _box(k: GunModel.Kit, g: Dictionary, mz: float) -> void:
	var mg := k.at("mag")
	var n: int = int(g.get("mag", 8))
	var top := -0.030
	var bot: float = -0.040 - float(n) * (GunModel.SHELL_R * 2.0 + 0.0006) + GunModel.SHELL_R - 0.004
	var h: float = top - bot
	var zf: float = mz - GunModel.SHELL_LEN * 0.5 - 0.003
	var zb: float = mz + GunModel.SHELL_LEN * 0.5 + 0.003
	var w: float = GunModel.SHELL_R + 0.0025
	# front and back walls, full width
	GunModel.blk(mg, Vector3(w * 2.0, h, 0.003), Vector3(0, (top + bot) * 0.5, zf - 0.0015))
	GunModel.blk(mg, Vector3(w * 2.0, h, 0.003), Vector3(0, (top + bot) * 0.5, zb + 0.0015))
	# the sides: solid fore and aft of the window, a strip over and under it
	for sx in [-1.0, 1.0]:
		var x: float = sx * (w - 0.001)
		GunModel.blk(mg, Vector3(0.002, h, 0.018), Vector3(x, (top + bot) * 0.5, zf + 0.009))
		GunModel.blk(mg, Vector3(0.002, h, 0.018), Vector3(x, (top + bot) * 0.5, zb - 0.009))
		GunModel.blk(mg, Vector3(0.002, 0.010, zb - zf), Vector3(x, top - 0.005, mz))
		GunModel.blk(mg, Vector3(0.002, 0.008, zb - zf), Vector3(x, bot + 0.004, mz))
	# the lips turned in over the top shell, and the base plate
	for sx in [-1.0, 1.0]:
		GunModel.blk(mg, Vector3(0.006, 0.002, zb - zf - 0.01), Vector3(sx * (w - 0.004), top + 0.001, mz))
	GunModel.blk(mg, Vector3(w * 2.0 + 0.004, 0.006, zb - zf + 0.006), Vector3(0, bot - 0.003, mz))
