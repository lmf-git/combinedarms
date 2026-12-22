class_name CarPanels
extends Node3D
## A driven car's doors and headlamps, and what each part of it takes.
##
## The doors hang on their front edges (`StreetCars.door_geom`), each with its
## window in it, and are shut until somebody opens one: a man gets in by
## opening a door first, and out through the driver's, which he leaves open.
## Rounds, blows and blasts wear a door's hinges and in the end it comes off.
## The headlamps light the road at night, or when the driver puts them on (L),
## and a round, a blow or a blast near one puts it out.
##
## Where a blow lands on the car decides what it does (`melee`): into the
## front it is the engine and the radiator; on a door, the door; on a window,
## the glass; on a lamp, the lamp; at the back, the boot.
##
## It sits under the car's body mesh, beside its `CarLids`, so its frame is
## the body's: noses down -z.

var tank: Tank
var style := "saloon"
## [{piv, side, rear, ang, want, hp, z0, z1, glass}] each.
var doors: Array = []
## [{lens, spot, at, broken}] each.
var lamps: Array = []
var lights_on := false
## Set by hand (L): the night no longer decides.
var _lights_set := false
var _think := 0.0
var _shut_in := -1.0
## The bounds of the parts: where the bonnet ends and the cabin begins, and
## where the cabin ends, along z; the B pillar.
var _bonnet_z := 0.0
var _tail_z := 0.0
var _bz := 0.0
var _hw := 0.9

const DOOR_OPEN := 1.15
const DOOR_HP := 320.0
const DOOR_RATE := 3.2
## How much of a blow the car itself takes, by where it lands.
const ENGINE_K := 0.55
const SIDE_K := 0.10
const BACK_K := 0.18
## Headlamps lit anywhere at once, every car together.
const SPOTS_MAX := 6
static var spots := 0
static var all: Array = []

static func of(t: Node) -> CarPanels:
	if t == null or not is_instance_valid(t):
		return null
	return t.get_node_or_null("Chassis/Panels") as CarPanels

static func attach(body: MeshInstance3D, t: Tank, car_style: String, paint: Color) -> CarPanels:
	var cp := CarPanels.new()
	cp.name = "Panels"
	cp.tank = t
	cp.style = car_style
	body.add_child(cp)
	cp._build(paint)
	return cp

func _enter_tree() -> void:
	all.append(self)

func _exit_tree() -> void:
	all.erase(self)
	_lamps_lit(false)

func _build(paint: Color) -> void:
	var d: Dictionary = StreetCars.dims("saloon" if style == "police" else style)
	_hw = float(d["w"]) * 0.5
	_bonnet_z = float(d["ws0"])
	_tail_z = float(d["rs0"]) if not bool(d["cargo"]) else float(d["len"]) * 0.5 - 0.5
	_bz = lerpf(float(d["ws1"]), float(d["rs1"]), 0.42)
	for g in StreetCars.door_geom(style):
		var piv := Node3D.new()
		piv.name = "Door"
		piv.position = g["hinge"]
		add_child(piv)
		var m := MeshInstance3D.new()
		m.mesh = StreetCars.door_mesh(style, paint, g)
		piv.add_child(m)
		var glass: MeshInstance3D = null
		var q: Array = g["pane"]
		if q.size() == 4:
			var h: Vector3 = g["hinge"]
			glass = MeshInstance3D.new()
			glass.name = "Glass"
			glass.mesh = StreetCars.pane_mesh("%s|door|%s|%s" % [style, str(g["side"]), str(g["rear"])],
				[(q[0] as Vector3) - h, (q[1] as Vector3) - h, (q[2] as Vector3) - h, (q[3] as Vector3) - h])
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piv.add_child(glass)
		doors.append({"piv": piv, "side": float(g["side"]), "rear": bool(g["rear"]), "ang": 0.0,
			"want": 0.0, "hp": DOOR_HP, "z0": float(g["z0"]), "z1": float(g["z1"]), "glass": glass})
	# the headlamps: a lens over each of the body's lamps, and a light
	var belt: float = d["belt"]
	var front: float = -float(d["len"]) * 0.5
	for sx in [-1.0, 1.0]:
		var at := Vector3(sx * (_hw - 0.26), float(d.get("lamp_y", belt - 0.27)), front + 0.005)
		var st := MeshKit.begin()
		MeshKit.box(st, Vector3(0.34, 0.10, 0.012), Vector3.ZERO)
		var lens := MeshKit.mi(MeshKit.finish(st, _lens_mat(false, false)), "Lamp")
		lens.position = at
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lens)
		lamps.append({"lens": lens, "spot": null, "at": at, "broken": false})

static var _lens_cache := {}

static func _lens_mat(lit: bool, broken: bool) -> Material:
	var k := "%s%s" % [lit, broken]
	if not _lens_cache.has(k):
		var m: StandardMaterial3D
		if broken:
			m = MeshKit.mat(Color(0.08, 0.08, 0.08), 0.9, 0.2)
		elif lit:
			m = MeshKit.mat(Color(1.0, 0.97, 0.86), 0.2, 0.0, Color(5.0, 4.8, 4.2))
		else:
			m = MeshKit.mat(Color(0.85, 0.86, 0.82), 0.1, 0.3)
		_lens_cache[k] = m
	return _lens_cache[k]

# --------------------------------------------------------------- the parts
## Which part a man standing at `lp` (this frame) has his hands on: "bonnet",
## "boot", or "door" with its index.
func part_at(lp: Vector3) -> Array:
	var lids := _lids()
	if lp.z < _bonnet_z - 0.15 and lids != null and not lids.lid("bonnet").is_empty():
		return ["bonnet", -1]
	if lp.z > _tail_z + 0.25 and lids != null:
		for k in ["boot", "tailgate"]:
			if not lids.lid(k).is_empty():
				return [k, -1]
	var sx: float = 1.0 if lp.x >= 0.0 else -1.0
	var best := -1
	var bd := INF
	for i in doors.size():
		var dr: Dictionary = doors[i]
		if float(dr["side"]) != sx:
			continue
		var dz: float = maxf(maxf(float(dr["z0"]) - lp.z, lp.z - float(dr["z1"])), 0.0)
		if dz < bd:
			bd = dz
			best = i
	return ["door", best]

## A door is open, or gone: the way in.
func door_open(i: int) -> bool:
	if i < 0 or i >= doors.size():
		return true
	var dr: Dictionary = doors[i]
	return not is_instance_valid(dr["piv"]) or absf(float(dr["want"])) > 0.1

func open_door(i: int, open := true) -> void:
	if i < 0 or i >= doors.size() or not is_instance_valid(doors[i]["piv"]):
		return
	var dr: Dictionary = doors[i]
	var want: float = float(dr["side"]) * DOOR_OPEN if open else 0.0
	if is_equal_approx(float(dr["want"]), want):
		return
	dr["want"] = want
	if is_inside_tree():
		Sfx.play_at(get_tree().current_scene, "clink", (dr["piv"] as Node3D).global_position, -8.0,
			0.8 if open else 0.6, 20.0)
	set_physics_process(true)

## He is in: the doors that are open come to, a moment later.
func got_in() -> void:
	_shut_in = 0.7
	set_physics_process(true)
	if not _lights_set:
		lights_on = StreetLamps.night > 0.5
		_lamps_lit(lights_on)

## He got out on the `sx` side: the front door there is left open.
func got_out(sx: float) -> void:
	_shut_in = -1.0
	for i in doors.size():
		if float(doors[i]["side"]) == sx and not bool(doors[i]["rear"]):
			open_door(i, true)

func toggle_lights() -> void:
	_lights_set = true
	lights_on = not lights_on
	_lamps_lit(lights_on)

func _lids() -> CarLids:
	return get_parent().get_node_or_null("Lids") as CarLids if get_parent() != null else null

func _physics_process(delta: float) -> void:
	if _shut_in >= 0.0:
		_shut_in -= delta
		if _shut_in < 0.0:
			for i in doors.size():
				open_door(i, false)
	var moving := _shut_in >= 0.0
	for dr in doors:
		if not is_instance_valid(dr["piv"]):
			continue
		var piv: Node3D = dr["piv"]
		var a: float = dr["ang"]
		var want: float = dr["want"]
		# hinges half gone: it will not shut any more, it hangs off them
		if float(dr["hp"]) < DOOR_HP * 0.35 and absf(want) < 0.05:
			want = float(dr["side"]) * 0.12
		if absf(a - want) > 0.001:
			a = move_toward(a, want, DOOR_RATE * delta)
			dr["ang"] = a
			piv.basis = Basis(Vector3.UP, a)
			moving = true
	if not moving:
		set_physics_process(false)

func _process(delta: float) -> void:
	_think -= delta
	if _think > 0.0:
		return
	_think = 0.5
	# whoever drives it puts them on at night: a car with nobody in it is dark
	var manned: bool = tank.occupied or tank.ai or tank.driven
	if not manned and lights_on:
		lights_on = false
		_lights_set = false
		_lamps_lit(false)
	elif manned and not _lights_set and lights_on != (StreetLamps.night > 0.5):
		lights_on = StreetLamps.night > 0.5
		_lamps_lit(lights_on)

## The lamps that are whole, lit or not: a light for each, while there are
## lights to spare.
func _lamps_lit(on: bool) -> void:
	for l in lamps:
		var lens: MeshInstance3D = l["lens"]
		var spot: SpotLight3D = l["spot"]
		var lit: bool = on and not bool(l["broken"])
		if is_instance_valid(lens):
			lens.material_override = _lens_mat(lit, bool(l["broken"]))
		if lit and spot == null and spots < SPOTS_MAX and is_inside_tree():
			spot = SpotLight3D.new()
			spot.light_color = Color(1.0, 0.96, 0.86)
			spot.light_energy = 6.0
			spot.spot_range = 45.0
			spot.spot_angle = 28.0
			spot.spot_attenuation = 0.8
			spot.shadow_enabled = false
			spot.distance_fade_enabled = true
			spot.distance_fade_begin = 90.0
			spot.distance_fade_length = 30.0
			spot.position = (l["at"] as Vector3) + Vector3(0, 0, -0.03)
			spot.rotation = Vector3(deg_to_rad(-4.0), 0, 0)
			add_child(spot)
			l["spot"] = spot
			spots += 1
		elif not lit and spot != null:
			if is_instance_valid(spot):
				spot.queue_free()
			l["spot"] = null
			spots -= 1

# ------------------------------------------------------------------ damage
## A round into the car at `at` (world), `dmg` of it: the lamp, the door or
## the lid it went into.
func round_at(at: Vector3, dmg: float) -> void:
	var lp: Vector3 = to_local(at)
	for l in lamps:
		if not bool(l["broken"]) and (l["at"] as Vector3).distance_to(lp) < 0.2:
			_break_lamp(l)
			return
	var di: int = _door_under(lp)
	if di >= 0:
		_door_hit(di, dmg * 1.4, at - to_global(Vector3(0, lp.y, (float(doors[di]["z0"]) + float(doors[di]["z1"])) * 0.5)))
	var lids := _lids()
	if lids != null:
		lids.kick(at, dmg)
	var parts := CarParts.of(tank)
	if parts != null:
		parts.round_at(at, dmg)

## The door whose panel `lp` is on, or -1.
func _door_under(lp: Vector3) -> int:
	if absf(lp.x) < _hw - 0.25:
		return -1
	var sx: float = signf(lp.x)
	for i in doors.size():
		var dr: Dictionary = doors[i]
		if float(dr["side"]) == sx and lp.z >= float(dr["z0"]) - 0.05 and lp.z <= float(dr["z1"]) + 0.05 \
				and is_instance_valid(dr["piv"]):
			return i
	return -1

## A blow on the car at `at` (world), along `dir`, `amount` hard, by `from`:
## what it lands on takes it, and the car takes some of it by where.
func melee(at: Vector3, dir: Vector3, amount: float, from: Node) -> void:
	var lp: Vector3 = to_local(at)
	var world := get_tree().current_scene
	Sfx.play_at(world, "impact_hard", at, -8.0, randf_range(0.7, 0.9), 40.0)
	if tank.damage_fx != null:
		tank.damage_fx.dent(at, dir, 2.5 + amount * 0.05)
	for l in lamps:
		if not bool(l["broken"]) and (l["at"] as Vector3).distance_to(lp) < 0.35:
			_break_lamp(l)
	var k: float = SIDE_K
	if lp.z < _bonnet_z:
		# the engine, the radiator behind the grille
		k = ENGINE_K
	elif lp.z > _tail_z:
		k = BACK_K
	else:
		# the side: a door, and the window over it if it is at that height
		var di: int = _door_under(lp)
		if di >= 0:
			_door_hit(di, amount * 1.6, dir)
		var belt: float = StreetCars.dims("saloon" if style == "police" else style)["belt"]
		if lp.y > belt - 0.1 and tank.damage_fx != null and randf() < 0.3:
			tank.damage_fx.shatter_nearest(tank.to_local(at))
	var lids := _lids()
	if lids != null and k != SIDE_K:
		lids.kick(at, amount)
	tank.take_hit(amount * k, from)

func _door_hit(i: int, amount: float, dir: Vector3) -> void:
	var dr: Dictionary = doors[i]
	if not is_instance_valid(dr["piv"]):
		return
	dr["hp"] = float(dr["hp"]) - amount
	if float(dr["hp"]) <= 0.0:
		_door_off(i, dir)
	else:
		set_physics_process(true)

## Off its hinges: thrown along `push`, a piece of the street.
func _door_off(i: int, push: Vector3) -> void:
	var dr: Dictionary = doors[i]
	if not is_instance_valid(dr["piv"]) or not is_inside_tree():
		return
	var piv: Node3D = dr["piv"]
	var world := get_tree().current_scene
	var xf: Transform3D = piv.global_transform
	var deb := Effects.Debris.new()
	for c in piv.get_children():
		(c as Node).reparent(deb, false)
	var out: Vector3 = global_basis.x * float(dr["side"])
	deb.vel = out * randf_range(1.0, 2.5) + push.normalized() * 2.0 + Vector3(0, randf_range(1.0, 3.0), 0) \
		+ tank.linear_velocity * 0.8
	deb.spin = Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-4, 4))
	deb.rest_offset = 0.05
	deb.life = 60.0
	world.add_child(deb)
	deb.global_transform = xf
	piv.queue_free()
	dr["want"] = float(dr["side"]) * DOOR_OPEN
	CarSync.door_off(tank, i)
	Sfx.play_at(world, "impact_hard", xf.origin, -1.0, 0.7, 70.0)

## The body under them bent (`CarDamage._bend_frame`): the lamps and the
## doors' hinges moved with it.
func carry(warp: Callable) -> void:
	for l in lamps:
		l["at"] = warp.call(l["at"])
		if is_instance_valid(l["lens"]):
			(l["lens"] as Node3D).position = warp.call((l["lens"] as Node3D).position)
		if l["spot"] != null and is_instance_valid(l["spot"]):
			(l["spot"] as Node3D).position = warp.call((l["spot"] as Node3D).position)
	for dr in doors:
		if is_instance_valid(dr["piv"]):
			(dr["piv"] as Node3D).position = warp.call((dr["piv"] as Node3D).position)

func _break_lamp(l: Dictionary) -> void:
	l["broken"] = true
	CarSync.lamp_out(tank, lamps.find(l))
	var lens: MeshInstance3D = l["lens"]
	if is_instance_valid(lens):
		lens.material_override = _lens_mat(false, true)
	var spot: SpotLight3D = l["spot"]
	if spot != null:
		if is_instance_valid(spot):
			spot.queue_free()
		l["spot"] = null
		spots -= 1
	if not is_inside_tree():
		return
	var world := get_tree().current_scene
	var c: Vector3 = to_global(l["at"])
	Sfx.play_at(world, "glass", c, -6.0, randf_range(1.2, 1.4), 50.0)
	for k in 4:
		var st := MeshKit.begin()
		MeshKit.box(st, Vector3(randf_range(0.03, 0.08), randf_range(0.02, 0.05), 0.006), Vector3.ZERO)
		var d := Effects.Debris.new()
		d.add_child(MeshKit.mi(MeshKit.finish(st, TownSet.glass_material()), "Shard"))
		d.vel = -global_basis.z * randf_range(0.5, 2.0) + Vector3(randf_range(-1, 1), randf_range(0.3, 1.5),
			randf_range(-1, 1))
		d.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		d.rest_offset = 0.01
		d.life = 20.0
		world.add_child(d)
		d.global_position = c

## A blast at `at`, `r` across: doors and lamps of every car near it.
static func blast(at: Vector3, r: float) -> void:
	var reach: float = r * 2.0 + 2.0
	for c in all:
		if not is_instance_valid(c):
			continue
		var cp: CarPanels = c
		var d: float = cp.global_position.distance_to(at)
		if d > reach:
			continue
		var k: float = 1.0 - d / reach
		for l in cp.lamps:
			if not bool(l["broken"]) and cp.to_global(l["at"]).distance_to(at) < r * 0.4 + 1.0:
				cp._break_lamp(l)
		for i in cp.doors.size():
			var dp: Vector3 = cp.to_global(Vector3(float(cp.doors[i]["side"]) * cp._hw, 0.6,
				(float(cp.doors[i]["z0"]) + float(cp.doors[i]["z1"])) * 0.5))
			var push: Vector3 = dp - at
			cp._door_hit(i, 260.0 * k * randf_range(0.6, 1.2) * clampf(2.0 / maxf(dp.distance_to(at), 0.5), 0.4, 2.0),
				push)

## The car blown up: some of its doors go with the bang, the lamps with them.
func wreck(push: Vector3) -> void:
	for l in lamps:
		if not bool(l["broken"]):
			_break_lamp(l)
	for i in doors.size():
		if randf() < 0.5:
			_door_off(i, push + Vector3(0, 4.0, 0))
	var parts := CarParts.of(tank)
	if parts != null:
		parts.wreck(push)

# ------------------------------------------------------------ a man at it
## What U does for `w` at `n` -- a driven car, or one parked in the street --
## done: true if it opened or shut something, false if it is for getting in.
static func use_by(w: Node3D, n: Node) -> bool:
	if n is Tank:
		var cp := of(n)
		if cp == null or not (n as Tank).alive:
			return false
		var part: Array = cp.part_at(cp.to_local(w.global_position))
		if String(part[0]) != "door":
			return cp._lids().toggle(String(part[0]))
		if cp.door_open(int(part[1])):
			return false
		cp.open_door(int(part[1]))
		return true
	if n is MeshInstance3D and n.has_meta("street_car"):
		var mi := n as MeshInstance3D
		var st: String = String((mi.get_meta("street_car") as Array)[0])
		var part2: Array = part_for(st, mi, mi.to_local(w.global_position))
		if String(part2[0]) != "door":
			var lids: CarLids = mi.get_node_or_null("Lids") as CarLids
			return lids != null and lids.toggle(String(part2[0]))
		# its doors are part of the street's mesh: it comes off the street
		# as a car of its own, and the door is opened on that
		var world: Node = w.get_tree().current_scene
		var crew: Variant = world.get("crew") if world != null else null
		if crew == null or not crew.has_method("free_street_car"):
			return false
		var t: Tank = crew.call("free_street_car", mi)
		var cp2 := of(t)
		if cp2 == null:
			return false
		cp2.open_door(int(cp2.part_at(cp2.to_local(w.global_position))[1]))
		return true
	return false

## The part at `lp` of a street car of style `st` (`part_at` for one that
## has no `CarPanels` yet).
static func part_for(st: String, mi: MeshInstance3D, lp: Vector3) -> Array:
	var d: Dictionary = StreetCars.dims("saloon" if st == "police" else st)
	var lids: CarLids = mi.get_node_or_null("Lids") as CarLids
	var tail: float = float(d["rs0"]) if not bool(d["cargo"]) else float(d["len"]) * 0.5 - 0.5
	if lp.z < float(d["ws0"]) - 0.15 and lids != null and not lids.lid("bonnet").is_empty():
		return ["bonnet", -1]
	if lp.z > tail + 0.25 and lids != null:
		for k in ["boot", "tailgate"]:
			if not lids.lid(k).is_empty():
				return [k, -1]
	return ["door", -1]

## The words for U at `n`, or "" when it is not a car.
static func prompt_for(w: Node3D, n: Node) -> String:
	var part: Array = []
	var lids: CarLids = null
	var shut := true
	var of_style := ""
	if n is Tank:
		var cp := of(n)
		if cp == null:
			return ""
		part = cp.part_at(cp.to_local(w.global_position))
		lids = cp._lids()
		of_style = cp.style
		shut = String(part[0]) == "door" and not cp.door_open(int(part[1]))
	elif n is MeshInstance3D and n.has_meta("street_car"):
		var mi := n as MeshInstance3D
		of_style = String((mi.get_meta("street_car") as Array)[0])
		part = part_for(of_style, mi, mi.to_local(w.global_position))
		lids = mi.get_node_or_null("Lids") as CarLids
	else:
		return ""
	var what: String = String(part[0])
	if what != "door":
		var nm: String = what.replace("boot", "boot lid")
		if StreetCars.cab_over(of_style):
			# a cab-over's engine is behind a hatch, and a box has a shutter
			nm = {"bonnet": "engine hatch", "boot": "shutter"}.get(what, nm)
		return "U   %s the %s" % ["shut" if lids != null and lids.is_open(what) else "open", nm]
	return "U   open the door" if shut else "U   get in"
