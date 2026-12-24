class_name CaptureZone
extends Node3D
## A contested ground objective: mast, ring marker, garrison assets and capture
## state. Used by every battle mode.

signal captured(zone, team)

const NEUTRAL := -1

var label := "A"
var radius := 220.0
var owner_team := NEUTRAL
var progress := 0.0          # -1 = fully hostile, +1 = fully friendly
var contested := false
## Whose men are turning it, just now: 1 ours, -1 theirs, 0 nobody's.
var taking := 0
var locked := false          # Rush / Warlords gate zones until they are live
var assets: Array = []
var _flag: MeshInstance3D
var _ring: MeshInstance3D
var _mat_flag: StandardMaterial3D
var _mat_ring: StandardMaterial3D

## What the sector is called on the map, when it stands on something.
var place := ""
## Command points a minute this sector pays whoever holds it.
var income := 30.0
## One in a street, for men to stand in (`CqbMatch.by_points`), rather than one out in
## the country for armour: a pole and a ring they can see across, and it changes hands
## as they do it in a town. It is whoever's it was until it has been taken down to
## nothing, and left alone it goes back up for them.
var street := false
## How fast it goes one way or the other, for each of up to so many standing in it.
const PACE := 0.22
const PACE_STREET := 0.11
const HEADS_STREET := 3
const BACK_UP := 0.05
## Garrisons are built when the sector matters, not when the match starts.
## Twenty sectors laid out at once meant a hundred and twenty crewed assets
## standing in fields nobody had flown over yet.
var _wants_garrison := false
var _has_garrison := false

func build(nm: String, at: Vector3, r: float, team: int, garrison := true) -> void:
	label = nm
	radius = r
	owner_team = team
	progress = 1.0 if team == 0 else (-1.0 if team == 1 else 0.0)
	position = Vector3(at.x, Sim.height_at(at.x, at.z), at.z)
	_build_mast()
	_build_ring()
	_wants_garrison = garrison
	add_to_group("zones")

## Stand the garrison up, once. Called when the sector goes live or when
## somebody gets near enough to see that it is empty.
func ensure_garrison() -> void:
	if _has_garrison or not _wants_garrison:
		return
	_has_garrison = true
	_build_garrison()

func has_garrison() -> bool:
	return _has_garrison

func _build_mast() -> void:
	var st := MeshKit.begin()
	var f := MeshKit.begin()
	if street:
		MeshKit.rod(st, Vector3.ZERO, Vector3(0, TALL, 0), 0.06, 0.045, 8)
		MeshKit.rod(st, Vector3.ZERO, Vector3(0, 0.25, 0), 0.16, 0.12, 8)
		MeshKit.box(f, Vector3(0.03, 1.1, 1.8), Vector3(0, TALL - 0.6, 0.95))
	else:
		MeshKit.box(st, Vector3(6.0, 1.0, 6.0), Vector3(0, 0.5, 0))
		MeshKit.rod(st, Vector3.ZERO, Vector3(0, 18.0, 0), 0.30, 0.22, 6)
		MeshKit.box(f, Vector3(0.12, 2.4, 4.0), Vector3(0, 15.4, 2.1))
	add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.55, 0.55, 0.52), 0.9, 0.2)), "Mast"))
	_mat_flag = MeshKit.mat(Color(0.6, 0.6, 0.6), 0.9, 0.0)
	_flag = MeshKit.mi(MeshKit.finish(f, _mat_flag), "Flag")
	add_child(_flag)

## How tall the pole in a street is.
const TALL := 7.0

## How high the ring lies at `x`, `z` from the middle, from the middle's own height: on
## the street, a kerb or a step up from it, but not up on a car.
func _lie(x: float, z: float) -> float:
	var g: float = Sim.height_at(global_position.x + x, global_position.z + z)
	if not street:
		return g - global_position.y + 0.5
	return maxf(g, Obstacles.floor_under(global_position.x + x, global_position.z + z, g + 0.4)) \
		- global_position.y + 0.05

func _build_ring() -> void:
	var st := MeshKit.begin()
	var seg := 48
	var wide: float = 0.35 if street else 4.0
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		for pair in [[radius - wide, radius]]:
			var r0: float = pair[0]
			var r1: float = pair[1]
			var p := [
				Vector3(cos(a0) * r0, 0, sin(a0) * r0), Vector3(cos(a0) * r1, 0, sin(a0) * r1),
				Vector3(cos(a1) * r1, 0, sin(a1) * r1), Vector3(cos(a1) * r0, 0, sin(a1) * r0)]
			for v in [p[0], p[1], p[2], p[0], p[2], p[3]]:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(v.x, _lie(v.x, v.z), v.z))
	_mat_ring = MeshKit.mat(Color.BLACK, 0.6, 0.0, Color(0.6, 0.6, 0.6))
	_mat_ring.emission_energy_multiplier = 2.5
	_ring = MeshKit.mi(MeshKit.finish(st, _mat_ring), "Ring")
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

## One thing a frame, not all nine in one.
##
## A garrison is three vehicles and six emplacements, each of them a few dozen
## nodes and a handful of meshes built from nothing, and all of it was made in
## the frame somebody first came within reach of the sector: three hundred and
## thirty nodes arriving at once and a frame of twenty-seven milliseconds to
## pay for them, every time you flew toward a new objective. Laid out over nine
## frames it is the same garrison, in the same order with the same slot
## numbers, and nobody is close enough to watch it arrive.
func _settle() -> bool:
	if not is_inside_tree():
		return false
	await get_tree().process_frame
	return is_inside_tree()

func _build_garrison() -> void:
	# Only a sector that actually belongs to someone gets a crewed garrison. An
	# unclaimed sector with hostile armour parked in it flips to them the moment
	# the match starts, which is not what "neutral" means.
	# Armour, and a patrol vehicle with it. A sector held by nothing but two
	# main battle tanks reads as a tank park; what actually sits on an objective
	# is a mixed detachment, and the light 4x4 is the half of it that moves.
	for i in (3 if owner_team != NEUTRAL else 0):
		var a := TAU * (float(i) / 3.0) + 1.1
		var off := Vector3(cos(a), 0, sin(a)) * (radius * 0.35)
		var side: int = 1 if owner_team != 0 else 0
		# Both ends pick from the same list with the same seed, so the garrison
		# comes out identical without anyone having to be told what is in it.
		var vk: String = Tank.pick_kind("lav", side, label.hash() + i) if i == 2 \
			else Tank.pick_kind("mbt", side, label.hash() + i)
		var t := Tank.new()
		t.setup(side, vk)
		t.ai = true
		t.name = "%s %s %d" % [label, "patrol" if i == 2 else "armour", i + 1]
		add_child(t)
		# Both ends build the same garrison in the same order, so the sector
		# label plus the slot number is a key neither side has to be told.
		t.set_meta("zone_asset", [label, assets.size()])
		t.global_transform = Tank.ground_pose(global_position + off, a, t.rest_height())
		assets.append(t)
		if not await _settle():
			return
	# A battery cannot hold anything down in the clutter, so it pushes you low —
	# and this is what is waiting when you get there. The pair works: neither
	# altitude is safe from both.
	var kinds := ["sam", "radar", "fuel", "hangar", "manpads", "manpads"]
	for i in kinds.size():
		var a := TAU * float(i) / float(kinds.size()) + 0.4
		var off := Vector3(cos(a), 0, sin(a)) * (radius * 0.55)
		var g := GroundTarget.new()
		g.team = 1 if owner_team != 0 else 0
		g.setup(kinds[i])
		add_child(g)
		g.position = Vector3(off.x, Sim.height_at(global_position.x + off.x,
			global_position.z + off.z) - global_position.y, off.z)
		g.name = "%s %s" % [label, kinds[i]]
		g.set_meta("zone_asset", [label, assets.size()])
		assets.append(g)
		if i < kinds.size() - 1 and not await _settle():
			return

func alive_assets() -> int:
	var n := 0
	for a in assets:
		if is_instance_valid(a) and a.is_alive():
			n += 1
	return n

## Advance capture from whoever is standing in the ring.
##
## `holders` is the list of everything that can hold ground, gathered once for
## the whole match rather than once per sector: this used to walk the entire
## `hittable` group itself, which with five sectors was five passes a frame and
## with twenty would have been twenty.
func tick(delta: float, holders: Array) -> void:
	if locked:
		return
	var friendly := 0
	var hostile := 0
	var r2 := radius * radius
	for h in holders:
		var p: Vector3 = h[0]
		var dx: float = p.x - global_position.x
		var dz: float = p.z - global_position.z
		if dx * dx + dz * dz > r2:
			continue
		if int(h[1]) == 0:
			friendly += 1
		else:
			hostile += 1
	# losing the garrison flips a point on its own
	var wrecked := _has_garrison and assets.size() > 0 and alive_assets() == 0
	contested = friendly > 0 and hostile > 0
	var rate := 0.0
	if wrecked and owner_team != 0:
		rate = 0.45
	elif street and not contested:
		var heads: int = mini(maxi(friendly, hostile), HEADS_STREET)
		if heads > 0:
			rate = PACE_STREET * heads * (1.0 if friendly > 0 else -1.0)
		elif owner_team != NEUTRAL:
			rate = BACK_UP * (1.0 if owner_team == 0 else -1.0)
	elif not contested:
		rate = (PACE * friendly) if friendly > 0 else (-PACE * hostile)
	taking = 0 if rate == 0.0 or friendly + hostile == 0 else int(signf(rate))
	if rate != 0.0:
		var was := owner_team
		progress = clampf(progress + rate * delta, -1.0, 1.0)
		if progress >= 1.0:
			owner_team = 0
		elif progress <= -1.0:
			owner_team = 1
		elif street:
			if (owner_team == 0 and progress <= 0.0) or (owner_team == 1 and progress >= 0.0):
				owner_team = NEUTRAL
		elif absf(progress) < 0.999:
			owner_team = NEUTRAL
		if owner_team != was and owner_team != NEUTRAL:
			captured.emit(self, owner_team)
	_paint()

func _paint() -> void:
	var c := Color(0.85, 0.85, 0.85)
	if owner_team == 0:
		c = Color(0.30, 0.75, 1.0)
	elif owner_team == 1:
		c = Color(1.0, 0.32, 0.26)
	if contested:
		c = Color(1.0, 0.80, 0.20)
	if locked:
		c = Color(0.35, 0.35, 0.38)
	_mat_flag.albedo_color = c
	_mat_ring.emission = c
	if _flag and street:
		# up as far as whoever it is, or is becoming, has got it
		_flag.position.y = -(TALL - 1.6) * (1.0 - absf(progress))
	elif _flag:
		_flag.position.y = lerpf(-14.0, 0.0, (progress + 1.0) * 0.5) if owner_team == CaptureZone.NEUTRAL else 0.0
