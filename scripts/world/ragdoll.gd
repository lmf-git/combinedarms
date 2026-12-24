class_name Ragdoll
extends Node3D
## A jointed rigid-body pilot. Used when the aircraft is destroyed: the crew
## tumbles clear instead of vanishing with the wreck.

const LIMBS := [
	# name, size, offset from the pelvis, mass
	["pelvis", Vector3(0.34, 0.26, 0.22), Vector3(0, 0.00, 0), 14.0],
	["torso", Vector3(0.40, 0.52, 0.24), Vector3(0, 0.42, 0), 26.0],
	["head", Vector3(0.26, 0.28, 0.27), Vector3(0, 0.86, 0), 6.0],
	["arm_l", Vector3(0.12, 0.56, 0.12), Vector3(-0.28, 0.42, 0), 4.0],
	["arm_r", Vector3(0.12, 0.56, 0.12), Vector3(0.28, 0.42, 0), 4.0],
	["leg_l", Vector3(0.16, 0.84, 0.16), Vector3(-0.12, -0.50, 0), 9.0],
	["leg_r", Vector3(0.16, 0.84, 0.16), Vector3(0.12, -0.50, 0), 9.0],
]
const JOINTS := [
	["pelvis", "torso", Vector3(0, 0.21, 0), 0.7, 0.5],
	["torso", "head", Vector3(0, 0.70, 0), 0.6, 0.4],
	["torso", "arm_l", Vector3(-0.28, 0.66, 0), 1.4, 0.9],
	["torso", "arm_r", Vector3(0.28, 0.66, 0), 1.4, 0.9],
	["pelvis", "leg_l", Vector3(-0.12, -0.13, 0), 1.1, 0.5],
	["pelvis", "leg_r", Vector3(0.12, -0.13, 0), 1.1, 0.5],
]

## One physics material for every limb of every body: they were a new one per
## limb per death, all with the same two numbers in them.
static var _grip: PhysicsMaterial = null

## Each body lies on a floor of its own, on a collision layer nobody else's
## limbs look at. The floors were all on the shared layer, a hundred and sixty
## metres across, so every limb in the street was tested against every body's
## floor -- forty men down was six thousand pairs -- and on a slope a man killed
## beside another started with his boots inside the other's floor, which the
## solver answered by throwing him thirty metres. Bits 9 to 32, handed out in
## turn; the first twenty-four bodies alive at once never share one.
const FLOOR_BITS := 24
static var _floor_next := 0
var _floor_bit := 0

var bodies := {}
var life := 26.0
## A man who has been shot falls down. The tumble below is for crew thrown
## out of an aeroplane that has just come apart, and on someone standing in a
## street it is a body that spins on the spot like a dropped firework.
var calm := false
## Limbs he no longer has: "head", "arm_l", "arm_r", "leg_l", "leg_r".
var lost: Array = []

## What is left of a man who has just been killed, and where it goes.
##
## What did it decides. A shell, a grenade or a tank track leaves nothing to
## fall over. A round through the head takes the head. A round low down takes
## a leg and one higher up an arm, when it was heavy enough to or some of the
## time when it was not. Otherwise he falls whole. The player and the AI both
## come through here, so the same thing happens to either.
static func fall(world: Node, feet: Transform3D, velocity: Vector3, suit: Color, helmet: Color,
		amount: float, head: bool, low: bool, from_dir: Vector3, lasts := 16.0,
		fig: Pilot = null, shot := false) -> void:
	if world == null or not world.is_inside_tree():
		return
	var _pr := Sim.prof_at()
	_fall(world, feet, velocity, suit, helmet, amount, head, low, from_dir, lasts, fig, shot)
	Sim.prof_end(&"fx.death", _pr)

static func _fall(world: Node, feet: Transform3D, velocity: Vector3, suit: Color, helmet: Color,
		amount: float, head: bool, low: bool, from_dir: Vector3, lasts: float,
		fig: Pilot, shot: bool) -> void:
	var at: Vector3 = feet.origin
	var right: Vector3 = feet.basis.orthonormalized().x
	if shot:
		# A round kills a man; it does not take him apart. Heads and limbs
		# came off rifle rounds -- a third of the time from any of them -- and
		# a heavy one left nothing but pieces.
		var rs := Ragdoll.new()
		rs.set_meta("suit", suit)
		rs.set_meta("helmet", helmet)
		rs.life = lasts
		if is_instance_valid(fig):
			rs.dress_as(fig)
			# where he went, for an X-ray of him still on the screen to follow
			# (`WoundView`): the figure is gone at the end of this frame
			fig.set_meta(&"ragdoll", rs)
		Effects.gore_burst(world, at + Vector3(0, 1.55 if head else (0.7 if low else 1.2), 0),
			from_dir, 3, 3.0)
		Effects.blood_pool(world, at, randf_range(0.8, 1.3))
		rs.hit = [("shin_l" if randf() < 0.5 else "shin_r") if low else ("head" if head else "torso"),
			_shove(from_dir, amount)]
		# A heavy round -- a .50, a cannon -- does take a limb off, or the head:
		# the part it went into.
		if is_instance_valid(fig) and amount >= SEVER_ROUND:
			var off: String = _sever_key(fig.last_part)
			if off != "" and (off != "head" or amount >= SEVER_ROUND * 1.3):
				rs.lost = [off]
				var j: Node3D = Wounds.joint_of(fig, fig.last_part)[0]
				var c: Vector3 = j.global_position if is_instance_valid(j) else at + Vector3(0, 1.2, 0)
				Effects.chunk(world, c, from_dir * 5.0 + Vector3(0, 2.5, 0),
					Vector3(0.16, 0.28, 0.16) if off != "head" else Vector3(0.2, 0.22, 0.2), suit, 30.0)
				Effects.gore_burst(world, c, from_dir + Vector3.UP * 0.3, 12, 5.0)
		if not rs._posed.is_empty():
			rs.spawn_from(Transform3D(Basis(), at), velocity)
		else:
			rs.spawn_standing(feet, velocity * 0.7 + from_dir * 1.5)
		world.add_child(rs)
		return
	# Run down: thrown whole, at the speed of what hit him. Not in pieces --
	# a car is not a shell -- and not a limb off as a round takes one; and
	# not held to the speed a round's shove is held to (`_tame`), or a man
	# hit at a hundred kilometres an hour dropped where he stood.
	if KillFeed.cause == "roadkill":
		var rr := Ragdoll.new()
		rr.set_meta("suit", suit)
		rr.set_meta("helmet", helmet)
		rr.life = lasts
		if is_instance_valid(fig):
			rr.dress_as(fig)
		Effects.gore_burst(world, at + Vector3(0, 1.0, 0), from_dir, 3, 3.0)
		Effects.blood_pool(world, at, randf_range(0.8, 1.3))
		if not rr._posed.is_empty():
			rr.spawn_from(Transform3D(Basis(), at), velocity)
		else:
			rr.spawn_standing(feet, velocity)
		world.add_child(rr)
		return
	if amount >= 120.0 and not head:
		Effects.gib(world, at, velocity + from_dir * 4.0, suit)
		return
	var rd := Ragdoll.new()
	rd.set_meta("suit", suit)
	rd.set_meta("helmet", helmet)
	rd.life = lasts
	if is_instance_valid(fig):
		rd.dress_as(fig)
	if head:
		rd.lost = ["head"]
		Effects.chunk(world, at + Vector3(0, 1.75, 0), from_dir * 5.0 + Vector3(0, 3.5, 0),
			Vector3(0.26, 0.28, 0.27), helmet, 30.0)
		Effects.gore_burst(world, at + Vector3(0, 1.6, 0), from_dir + Vector3.UP, 8, 5.0)
	elif amount >= 40.0 or randf() < 0.3:
		var sgn: float = -1.0 if randf() < 0.5 else 1.0
		var leg: bool = low or randf() < 0.25
		var limb: String = ("leg" if leg else "arm") + ("_l" if sgn < 0.0 else "_r")
		rd.lost = [limb]
		var stump: Vector3 = at + right * sgn * (0.12 if leg else 0.28) \
			+ Vector3(0, 0.8 if leg else 1.35, 0)
		Effects.chunk(world, stump, from_dir * 3.0 + right * sgn * 2.5 + Vector3(0, 2.5, 0),
			Vector3(0.16, 0.84, 0.16) if leg else Vector3(0.12, 0.56, 0.12), suit, 30.0)
		Effects.gore_burst(world, stump, from_dir + right * sgn, 6, 4.0)
	else:
		Effects.gore_burst(world, at + Vector3(0, 1.2, 0), from_dir, 4, 3.5)
	Effects.blood_pool(world, at, randf_range(0.8, 1.3))
	# What hit him pushes the part of him it hit: a round in the chest folds
	# him back the way it was going, one in the legs takes them from under
	# him. A rifle round's worth is a shove, not a throw.
	var where := "torso"
	if head:
		where = "torso"
	elif low:
		where = "shin_l" if not rd.lost.has("leg_l") else "shin_r"
	rd.hit = [where, _shove(from_dir, amount)]
	if not rd._posed.is_empty():
		rd.spawn_from(Transform3D(Basis(), at), velocity)
	else:
		rd.spawn_standing(feet, velocity * 0.7 + from_dir * 1.5)
	world.add_child(rd)

## How hard a round must hit to take off the limb it went into: a .50's,
## not a rifle's.
const SEVER_ROUND := 150.0

## What comes off for a round into part `part` (`Pilot.last_part`): the
## forearm or the whole arm, the shin or the whole leg, the head.
static func _sever_key(part: String) -> String:
	if part.begins_with("thigh_"):
		return "leg_" + part.substr(6)
	if part.begins_with("arm_") or part.begins_with("fore_") or part.begins_with("shin_") or part == "head":
		return part
	return ""

## How hard what hit him pushes him, and which way, in newton seconds.
static func _shove(from_dir: Vector3, amount: float) -> Vector3:
	var push: float = clampf(8.0 + amount * 0.6, 10.0, 60.0)
	var dir := Vector3(from_dir.x, 0.0, from_dir.z)
	if dir.length() < 0.1:
		# nothing to say which way: he goes down where he stands, a little off
		# true so that he does not balance on his own legs
		dir = Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1))
		push = 6.0
	return dir.normalized() * push

## The limbs of a man who falls as he stood: each segment of the figure, from
## the joint it turns about, with its own parts on it. Which it hangs from,
## its collision box (size and centre, from the joint, at full stature), its
## mass, and how far it swings and twists from where it started.
const POSED := [
	["pelvis", "", Vector3(0.32, 0.24, 0.22), Vector3(0, 0.04, 0), 14.0, 0.0, 0.0],
	["torso", "pelvis", Vector3(0.38, 0.48, 0.24), Vector3(0, 0.25, 0), 26.0, 0.6, 0.4],
	["head", "torso", Vector3(0.24, 0.26, 0.26), Vector3(0, 0.12, 0), 6.0, 0.6, 0.5],
	["arm_l", "torso", Vector3(0.11, 0.30, 0.11), Vector3(0, -0.15, 0), 2.2, 1.4, 0.8],
	["arm_r", "torso", Vector3(0.11, 0.30, 0.11), Vector3(0, -0.15, 0), 2.2, 1.4, 0.8],
	["fore_l", "arm_l", Vector3(0.10, 0.34, 0.10), Vector3(0, -0.16, 0), 1.8, 1.2, 0.3],
	["fore_r", "arm_r", Vector3(0.10, 0.34, 0.10), Vector3(0, -0.16, 0), 1.8, 1.2, 0.3],
	["leg_l", "pelvis", Vector3(0.15, 0.44, 0.15), Vector3(0, -0.22, 0), 5.5, 1.0, 0.4],
	["leg_r", "pelvis", Vector3(0.15, 0.44, 0.15), Vector3(0, -0.22, 0), 5.5, 1.0, 0.4],
	["shin_l", "leg_l", Vector3(0.13, 0.50, 0.13), Vector3(0, -0.24, 0), 3.5, 1.2, 0.2],
	["shin_r", "leg_r", Vector3(0.13, 0.50, 0.13), Vector3(0, -0.24, 0), 3.5, 1.2, 0.2],
]

## The figure as it was when he fell, by segment: where its joint was
## ("xf", square), how big he is drawn ("s"), and copies of everything hung on
## it with where each was ("looks"). Empty, and he falls as boxes in his
## colours laid out standing -- crew thrown from a wreck, who have no figure.
##
## Taken from the figure's pose as it stands, not a standing one: a man shot
## while aiming went down with his arms hanging at his sides, and his rifle
## arm drawn sticking out of a box that hung beside it.
var _posed := {}
## The limb the shot struck and the push it gave it, in newton seconds.
var hit: Array = []

## Take the pose and the look of `fig`, as it is now. The weapon is not
## taken: it is dropped on the ground as a pick-up.
func dress_as(fig: Pilot) -> void:
	var segs := {"pelvis": fig.hips, "torso": fig.torso, "head": fig.head,
		"arm_l": fig.arm_l, "arm_r": fig.arm_r, "fore_l": fig.fore_l, "fore_r": fig.fore_r,
		"leg_l": fig.leg_l, "leg_r": fig.leg_r, "shin_l": fig.shin_l, "shin_r": fig.shin_r}
	for k in segs:
		if not is_instance_valid(segs[k]) or not (segs[k] as Node3D).is_inside_tree():
			return
	var joints: Array = segs.values()
	_ts = Organs.trunk_scale(fig.civilian_look)
	_hs = Organs.hips_scale(fig.civilian_look)
	_opened = fig.has_insides
	inner_damage = fig.inner_damage.duplicate(true)
	# Drawn as his sculpted body: the body comes with him, holes and all, its
	# bones following the limbs they belong to; his separate parts, hidden
	# while it was drawn, stay hidden.
	var sculpted: bool = fig._skinned and is_instance_valid(fig._skel) and fig._skel.get_child_count() > 0 \
		and not fig._skin_joints.is_empty()
	if sculpted:
		_take_skin(fig, segs)
	elif fig._far_on:
		_take_far(fig, segs)
		return
	# a player's own head is hidden in first person; his body is not headless
	var was: Array = []
	for m in fig._head_meshes:
		was.append(is_instance_valid(m) and (m as Node3D).visible)
		if is_instance_valid(m):
			(m as Node3D).visible = true
	for k in segs:
		var src: Node3D = segs[k]
		var gx: Transform3D = src.global_transform
		var looks: Array = []
		for c in src.get_children():
			if c is Node3D and not joints.has(c):
				if sculpted and not (c as Node3D).visible:
					continue
				var where: Transform3D = (c as Node3D).global_transform
				var copy: Node3D = c if fig.leaving else c.duplicate()
				if fig.leaving:
					src.remove_child(copy)
				looks.append([copy, where])
				# his insides, with something done to them that was not drawn yet
				if copy.has_meta(&"inside_due"):
					copy.remove_meta(&"inside_due")
					Insides.redraw(copy, inner_damage.get(String(copy.get_meta(&"inside_key")), []))
		_posed[k] = {"xf": gx.orthonormalized(), "s": gx.basis.get_scale().y, "looks": looks}
	# (one who is leaving has given his head away: it is the body's now, and shown)
	if not fig.leaving:
		for i in was.size():
			if is_instance_valid(fig._head_meshes[i]):
				(fig._head_meshes[i] as Node3D).visible = was[i]

## For each of `joints` the limb it follows, and where it sits on it.
static func _on_limbs(joints: Array, segs: Dictionary) -> Array:
	var out: Array = []
	var by_joint := {}
	for k in segs:
		by_joint[segs[k]] = k
	for j in joints:
		var n: Node = j
		while n != null and not by_joint.has(n):
			n = n.get_parent()
		if n == null:
			out.append(["", Transform3D.IDENTITY])
			continue
		var seg: Node3D = n
		var off: Transform3D = seg.global_transform.orthonormalized().affine_inverse() * (j as Node3D).global_transform
		out.append([by_joint[seg], off])
	return out

# ------------------------------------------------------------- from far off
## Whoever fell a street away was one mesh when he did (`FarMan`), and goes on as
## it, following his limbs. What he is made of was copied onto them for nobody to
## see, half a hundred things to a body; it is written down instead, limb by limb
## -- [where, mesh, paint, how far off it is drawn, its shadow], or [where,
## picture, size] for a wound -- and hung on them if anybody does come near.
var _far: FarMan = null
var _far_map: Array = []
var _hung := {}
var _far_look := 0

func _take_far(fig: Pilot, segs: Dictionary) -> void:
	var joints: Array = segs.values()
	for k in segs:
		var gx: Transform3D = (segs[k] as Node3D).global_transform
		var s: float = gx.basis.get_scale().y
		_posed[k] = {"xf": gx.orthonormalized(), "s": s, "looks": []}
		_hung[k] = []
		_write_down(segs[k], Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), joints, fig, _hung[k])
	_far = fig.give_far()
	_far_map = _on_limbs(_far._joints, segs)
	_far.give(self)

static func _write_down(n: Node3D, xf: Transform3D, joints: Array, fig: Pilot, out: Array) -> void:
	for c in n.get_children():
		var d := c as Node3D
		# (his own head is hidden from a player; his body is not headless. His
		# insides are put in him again if he is looked at: `open_up`)
		if d == null or joints.has(d) or fig._head_sculpt.has(d) or d.has_meta(&"inside_key") \
				or not (d.visible or fig._head_meshes.has(d)):
			continue
		var at: Transform3D = xf * d.transform
		var mi := d as MeshInstance3D
		if mi != null and mi.mesh != null:
			out.append([at, mi.mesh, mi.material_override, mi.visibility_range_end, mi.cast_shadow])
		elif d is Decal:
			out.append([at, (d as Decal).texture_albedo, (d as Decal).size])
		_write_down(d, at, joints, fig, out)

func _far_tick(still: bool) -> void:
	_far_look -= 1
	if _far_look <= 0 or FarModel.racked_up():
		_far_look = 12 + (get_instance_id() % 7)
		var cam: Camera3D = get_viewport().get_camera_3d()
		var core: Variant = bodies.get("pelvis", bodies.get("torso"))
		if cam != null and is_instance_valid(core) \
				and Pilot.looks_off(self, (core as Node3D).global_position, cam) < Pilot.SKIN_NEAR:
			_come_near()
			return
	elif still and _laid:
		return
	_far.pose_fallen(bodies, _far_map)

## Whether every limb of him has come to rest.
func _at_rest() -> bool:
	for b in bodies.values():
		if is_instance_valid(b) and not (b as RigidBody3D).sleeping:
			return false
	return true

func _come_near() -> void:
	for k in _hung:
		var b: Variant = bodies.get(k)
		if not is_instance_valid(b):
			continue
		for e: Array in _hung[k]:
			if e.size() == 3:
				Wounds.put(self, b, e[1], e[2]).transform = e[0]
				continue
			var mi := MeshKit.mi(e[1], "Bit")
			mi.material_override = e[2]
			mi.transform = e[0]
			mi.visibility_range_end = e[3]
			mi.cast_shadow = e[4]
			(b as Node3D).add_child(mi)
	_hung.clear()
	if _opened:
		_opened = false
		open_up()
	_far.leave()
	_far = null

## His sculpted body, taken from him (`dress_as`), and for each bone the limb
## it follows and where it sits on it.
var _sk: Skeleton3D = null
var _sk_map: Array = []

func _take_skin(fig: Pilot, segs: Dictionary) -> void:
	var gx: Transform3D = fig._skel.global_transform
	_sk_map = _on_limbs(fig._skin_joints, segs)
	_sk = fig._skel
	fig._skel = null
	fig._skinned = false
	holes = fig.holes.duplicate(true)
	_sitting = fig._sitting
	fig._sitting = null
	fig._hands_sculpted = false
	if _sitting != null:
		_sitting.holes = holes
		# a hole not yet carved when he fell (the round that killed him, most
		# likely): carved now, into the body he fell with
		if fig._resculpt:
			resculpt()
	_sk.get_parent().remove_child(_sk)
	_sk.top_level = true
	_sk.transform = gx
	add_child(_sk)

## What he is sculpted from, his from when he was on his feet (`Pilot`); and whether
## he is wanted again once what is under way is done (rounds came while it ran).
var _sitting: Sitting = null
var _sculpt_again := false

## The holes in him (`Wounds`), as `Pilot.holes`; and the marks on him.
var holes: Array = []
var marks: Array = []
## How his trunk is widened (`Organs.trunk_scale`); whether his insides are
## in him to be seen.
var _ts := Vector3.ONE
var _hs := Vector3.ONE
var _opened := false
## What rounds did inside him, by joint (`Insides.damage`).
var inner_damage := {}

func refresh_insides(key: String) -> void:
	if _opened:
		Insides.redraw(Insides.find(self, key), inner_damage.get(key, []))

## Sculpted again, with the holes in him now.
func resculpt() -> void:
	_sculpt_again = sculpting()
	if _sitting != null and not _sculpt_again:
		_sitting.begin()

## Whether some of him is being sculpted now.
func sculpting() -> bool:
	return _sitting != null and _sitting.busy()

## What has been carved in him since, in place of what he fell with. Not his hands:
## no hole is carved in them.
func _put_on(made: Array) -> void:
	if is_instance_valid(_sk) and made[Sitting.BODY] != null:
		BodySculpt.hang(_sk, Sitting.NAMES[Sitting.BODY], made[Sitting.BODY])
	# and his head, where it lies now
	if made[Sitting.FACE] != null:
		for n in find_children("Sculpt*", "MeshInstance3D", true, false):
			var i: int = Sitting.NAMES.find(String(n.name))
			if i >= 0 and made[i] != null:
				(n as MeshInstance3D).mesh = made[i]
	if _sculpt_again:
		resculpt()

# ------------------------------------------------------------ shot, lying
## What each limb is, as `Organs` and `Wounds` know the joints: [kind, side,
## bone, part].
const SEG := {
	"pelvis": ["hips", 0, "hips", "hips"], "torso": ["torso", 0, "torso", "torso"], "head": ["head", 0, "head", "head"],
	"arm_l": ["arm", -1, "arm_l", "arm_l"], "arm_r": ["arm", 1, "arm_r", "arm_r"],
	"fore_l": ["fore", -1, "fore_l", "fore_l"], "fore_r": ["fore", 1, "fore_r", "fore_r"],
	"leg_l": ["thigh", -1, "leg_l", "thigh_l"], "leg_r": ["thigh", 1, "leg_r", "thigh_r"],
	"shin_l": ["shin", -1, "shin_l", "shin_l"], "shin_r": ["shin", 1, "shin_r", "shin_r"]}

## The frame of limb `k` as the joint it was: its body, at the size he was
## drawn.
func joint_xf(k: String, shown := false) -> Transform3D:
	var b: RigidBody3D = bodies.get(k, null)
	if b == null or not is_instance_valid(b):
		return Transform3D.IDENTITY
	var sc: float = float((_posed.get(k, {}) as Dictionary).get("s", 1.0))
	var bx: Transform3D = b.get_global_transform_interpolated() if shown else b.global_transform
	return bx * Transform3D(Basis.from_scale(Vector3.ONE * sc), Vector3.ZERO)

## The frames his insides are in (`Organs.frames`), as he lies; `shown` as
## drawn this frame, between physics ticks.
func frames(shown := false) -> Array:
	var out: Array = []
	for k in bodies:
		if not SEG.has(k) or not is_instance_valid(bodies[k]):
			continue
		var sg: Array = SEG[k]
		out.append([sg[0], Organs.frame_of(joint_xf(k, shown), String(sg[0]), _ts, _hs), int(sg[1]), "%s%d" % [sg[0], sg[1]]])
	return out

## A round into limb `k` at `at` going `dir`, as into a live man (`Wounds`):
## marks, holes, and what it went through inside him, which is returned
## (`Organs.trace_in`). `power` its damage, `pellet` a shotgun's.
func wound(k: String, at: Vector3, dir: Vector3, power: float, pellet: bool, through: bool, near: float,
		ball := 0.0) -> Array:
	var b: RigidBody3D = bodies.get(k, null)
	if b == null or not is_instance_valid(b) or not SEG.has(k):
		return []
	var sg: Array = SEG[k]
	var d: Vector3 = dir.normalized()
	var sc: float = float((_posed.get(k, {}) as Dictionary).get("s", 1.0))
	# where it meets him, not the box round the limb: on along the line to
	# the nearest of his insides, or a little in
	var path: Array = Organs.trace_in(frames(), at - d * 0.05, at + d * 0.75 * sc)
	Wounds.shot_on(self, b, joint_xf(k), String(sg[2]), String(sg[3]), at, d, power, pellet, through, near, sc, ball)
	Insides.damage(self, path, power)
	return path

## Where a round going `dir`, and taken to be into him at `at`, breaks his skin, as he
## lies there (`Pilot.skin_met`).
func skin_met(at: Vector3, dir: Vector3) -> Vector3:
	if _sitting == null or _sk_map.size() != _sitting.rest.size():
		return at
	var now: Array = []
	for e: Array in _sk_map:
		var b: Variant = bodies.get(e[0])
		# (a limb he no longer has, out of the way)
		now.append((b as Node3D).global_transform * (e[1] as Transform3D) if is_instance_valid(b)
			else Transform3D(Basis(), at + Vector3(0, 1000, 0)))
	return _sitting.skin_met(now, at - dir * 0.25, at + dir * 0.6)

## Opened up: his insides put in, on each limb, at his size.
func open_up() -> void:
	if _opened:
		return
	_opened = true
	for k in bodies:
		if not SEG.has(k) or not is_instance_valid(bodies[k]):
			continue
		var sg: Array = SEG[k]
		var hold := Node3D.new()
		hold.name = "Insides"
		var sc: float = float((_posed.get(k, {}) as Dictionary).get("s", 1.0))
		hold.scale = Vector3.ONE * sc
		(bodies[k] as Node3D).add_child(hold)
		Insides.put(hold, String(sg[0]), int(sg[1]), _hs if sg[0] == "hips" else _ts, inner_damage.get("%s%d" % [sg[0], sg[1]], []))

## The sculpted body's bones to where the limbs are.
func _pose_skin() -> void:
	if _sk == null or not is_instance_valid(_sk):
		return
	var inv: Transform3D = _sk.global_transform.affine_inverse()
	for i in _sk_map.size():
		var e: Array = _sk_map[i]
		var b: RigidBody3D = bodies.get(e[0], null) if e[0] != "" else null
		if b == null or not is_instance_valid(b):
			# a limb he no longer has: what it carried shrinks to nothing
			_sk.set_bone_pose_scale(i, Vector3.ONE * 0.001)
			continue
		var xf: Transform3D = inv * (b.global_transform * (e[1] as Transform3D))
		_sk.set_bone_pose_position(i, xf.origin)
		_sk.set_bone_pose_rotation(i, xf.basis.get_rotation_quaternion())
		_sk.set_bone_pose_scale(i, xf.basis.get_scale())

func _process(_delta: float) -> void:
	var upto: int = Obstacles.edit_base + Obstacles.edits.size()
	if _seen != upto:
		_look_under(upto)
	if sculpting():
		var made: Array = _sitting.take()
		if not made.is_empty():
			_put_on(made)
	if _far == null and _sk == null:
		return
	# (once more when he has come to rest, and then not until he stirs)
	var still: bool = _at_rest()
	if _far != null:
		_far_tick(still)
	elif not (still and _laid):
		_pose_skin()
	_laid = still

var _laid := false

## Is limb `k` gone? A forearm goes with its arm and a shin with its leg.
func _gone(k: String) -> bool:
	if lost.has(k):
		return true
	if k.begins_with("fore_"):
		return lost.has("arm_" + k.substr(5))
	if k.begins_with("shin_"):
		return lost.has("leg_" + k.substr(5))
	return false

func _new_limb(nm: String, mass: float) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.name = nm
	# No limb less than a sixth of the heaviest. A forearm of under two kilos
	# hung by soft joints off a chest of twenty-six is more than the solver
	# can hold: as he landed, or as a blast set him down, it was flung round
	# the elbow at twenty turns a second.
	b.mass = clampf(mass, 3.0, 18.0)
	# and slow to turn about every axis, its own length too: a forearm ten
	# centimetres thick has almost nothing to stop it spinning along itself,
	# and that spin was the whirling arm
	b.inertia = Vector3.ONE * maxf(0.06, b.mass * 0.02)
	b.can_sleep = true
	# Continuous collision only costs anything while a limb is moving
	# fast, which is exactly when it is needed: crew thrown clear of a
	# wreck, or a limb kicked loose when two bodies fall together.
	b.continuous_cd = true
	# buildings and other bodies on 4, and this body's own floor
	b.collision_layer = 4
	b.collision_mask = 4 | _floor_bit
	if _grip == null:
		_grip = PhysicsMaterial.new()
		_grip.friction = 0.9
		_grip.bounce = 0.05
	b.physics_material_override = _grip
	return b

## One body's limbs never push each other. Posed, they start where the
## figure had them -- a rifle arm across the chest, a knee under a crouch --
## and two boxes started inside one another were forced apart in a single
## step, which threw the whole body into the air.
func _no_self_collision() -> void:
	var all: Array = bodies.values()
	for i in all.size():
		for j in range(i + 1, all.size()):
			(all[i] as RigidBody3D).add_collision_exception_with(all[j])

## Built from the figure's own pose (`_posed`).
func _build_posed(vel: Vector3) -> void:
	var low := INF
	for l in POSED:
		var k: String = l[0]
		var pz: Dictionary = _posed[k]
		if _gone(k):
			for pair in pz["looks"]:
				(pair[0] as Node).free()
			continue
		var sc: float = float(pz["s"])
		var b := _new_limb(k, float(l[4]))
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (l[2] as Vector3) * sc
		cs.shape = box
		cs.position = (l[3] as Vector3) * sc
		b.add_child(cs)
		add_child(b)
		b.global_transform = pz["xf"]
		for pair in pz["looks"]:
			var n: Node3D = pair[0]
			b.add_child(n)
			n.visible = true
			n.global_transform = pair[1]
		b.linear_velocity = vel
		b.angular_damp = REST_DAMP
		b.linear_damp = 0.15
		bodies[k] = b
		# the lowest corner of it, for the floor
		var bx: Transform3D = b.global_transform * Transform3D(Basis(), cs.position)
		for c in 8:
			var h: Vector3 = box.size * 0.5
			var corner := Vector3(h.x if c & 1 else -h.x, h.y if c & 2 else -h.y, h.z if c & 4 else -h.z)
			low = minf(low, (bx * corner).y)
	_no_self_collision()
	for l in POSED:
		var k: String = l[0]
		var up: String = l[1]
		if up == "" or not bodies.has(up):
			continue
		var at: Transform3D = _posed[k]["xf"]
		if not bodies.has(k):
			# the raw end of it, on whatever it used to be joined to
			var cap := _limb(Vector3(0.15, 0.07, 0.15) if k != "head"
				else Vector3(0.16, 0.06, 0.16), Color(0.40, 0.03, 0.03), "Stump")
			(bodies[up] as Node3D).add_child(cap)
			cap.global_position = at.origin
			continue
		var joint := ConeTwistJoint3D.new()
		add_child(joint)
		# The twist axis is the joint's own x: turned to lie along the limb,
		# which runs up the torso and neck and down everything else. As he
		# is now is where each joint rests, so nothing starts strained.
		var along: float = PI * 0.5 if k in ["torso", "head"] else -PI * 0.5
		joint.global_transform = Transform3D(at.basis * Basis(Vector3.BACK, along), at.origin)
		joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, float(l[5]))
		joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, float(l[6]))
		joint.set_param(ConeTwistJoint3D.PARAM_SOFTNESS, 0.7)
		joint.set_param(ConeTwistJoint3D.PARAM_RELAXATION, 0.9)
		joint.node_a = bodies[up].get_path()
		joint.node_b = bodies[k].get_path()
	_ground_patch(global_position, low - 0.01)
	_push()

## The shot's push. Half of it on the limb it struck, through its middle; the
## rest through the whole of him by weight, because he is one body and not a
## chest with things hung off it. All of it high on the chest spun twenty-six
## kilos at twelve turns a second and whipped his forearms up over his head.
func _push() -> void:
	if hit.size() < 2:
		return
	var k: String = hit[0]
	if not bodies.has(k):
		k = "torso" if bodies.has("torso") else "pelvis"
	if not bodies.has(k):
		return
	var j: Vector3 = hit[1]
	var total := 0.0
	for n in bodies:
		total += (bodies[n] as RigidBody3D).mass
	# As velocities, not impulses: a body only takes its mass on at its first
	# step, and an impulse handed it before then was divided by one kilogram
	# -- a rifle round put the chest through the air at eleven metres a second.
	for n in bodies:
		var b: RigidBody3D = bodies[n]
		b.linear_velocity += j * 0.7 / total
	# and a little more on the part hit, capped: half the push on a shin of
	# three and a half kilos alone sent it off at nine metres a second with
	# the rest of him still, and the joints snapped it back and forth
	var hb: RigidBody3D = bodies[k]
	hb.linear_velocity += (j * 0.5 / hb.mass).limit_length(1.8)
	_settle(0.8, false)

## For a figure whose origin is at its feet. `spawn_from` wants the pelvis:
## handed the feet, the legs start a metre underground and the solver throws
## the whole thing into the air getting them out.
func spawn_standing(feet: Transform3D, velocity: Vector3) -> void:
	calm = true
	var xf := feet
	xf.basis = xf.basis.orthonormalized()
	xf.origin += xf.basis.y * 0.96
	spawn_from(xf, velocity)

func spawn_from(xf: Transform3D, velocity: Vector3) -> void:
	set_meta("spawn_xf", xf)
	set_meta("spawn_vel", velocity)

func _ready() -> void:
	add_to_group("ragdolls")
	# on while he falls, so his floor follows him; off of itself once he lies
	# still (`_physics_process`)
	set_physics_process(true)
	var xf: Transform3D = get_meta("spawn_xf", Transform3D.IDENTITY)
	var vel: Vector3 = get_meta("spawn_vel", Vector3.ZERO)
	global_transform = Transform3D(Basis(), xf.origin)
	_floor_bit = 1 << (8 + _floor_next % FLOOR_BITS)
	_floor_next += 1
	if not _posed.is_empty():
		_build_posed(vel)
	else:
		_build_boxes(xf, vel)
	_unstick_all()
	var core: Variant = bodies.get("pelvis", bodies.get("torso"))
	if core != null:
		(core as RigidBody3D).sleeping_state_changed.connect(_stirred.bind(core))
	# drawn from where the limbs were put, not slid there from wherever they
	# were made: an X-ray following him (`WoundView`) snapped with them
	reset_physics_interpolation()
	if _far != null:
		_far.pose_fallen(bodies, _far_map)

## Carried by a ship under way, lying on her deck: every limb with her, and
## the floor under him.
func frame_shift(xf: Transform3D) -> void:
	for b in bodies.values():
		if is_instance_valid(b):
			(b as Node3D).global_transform = xf * (b as Node3D).global_transform
	if is_instance_valid(_patch):
		_patch.global_transform = xf * _patch.global_transform
	_laid = false

## Laid out as boxes in his colours, standing as he stood: crew thrown from a
## wreck, who have no figure to take the pose of.
func _build_boxes(xf: Transform3D, vel: Vector3) -> void:
	# never under the storey he fell on: given only where he stood, this
	# found the ground, and a man killed upstairs went through the building
	_ground_patch(xf.origin, xf.origin.y - 0.55)
	var tumble := Vector3(randf_range(-1.5, 1.5), randf_range(-0.6, 0.6), randf_range(-1.5, 1.5))
	for l in LIMBS:
		if lost.has(l[0]):
			continue
		var b := _new_limb(str(l[0]), float(l[3]))
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = l[1]
		cs.shape = box
		b.add_child(cs)
		# dressed as whoever fell: a figure that changed uniform as it went
		# down read as a different man
		var col: Color = get_meta("suit", Pilot.SUIT)
		if l[0] == "head":
			col = get_meta("helmet", Pilot.HELMET)
		b.add_child(_limb(l[1], col, "M"))
		add_child(b)
		# Facing the way the figure faced. Placed by position alone, every
		# limb was square to the world whatever way he had been standing.
		b.global_transform = Transform3D(xf.basis.orthonormalized(),
			xf.origin + xf.basis * (l[2] as Vector3))
		if calm:
			b.linear_velocity = vel + Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
			b.angular_velocity = Vector3(randf_range(-0.8, 0.8), randf_range(-0.4, 0.4),
				randf_range(-0.8, 0.8))
			b.angular_damp = REST_DAMP
			b.linear_damp = 0.15
		else:
			# one tumble for all of him, not a spin of its own for every limb:
			# seven limbs each turning six radians a second its own way tore
			# at every joint from the first step
			b.linear_velocity = vel + Vector3(randf_range(-0.8, 0.8), randf_range(0, 1.2), randf_range(-0.8, 0.8))
			b.angular_velocity = tumble
		bodies[l[0]] = b
	for j in JOINTS:
		if bodies.has(j[0]) and not bodies.has(j[1]):
			# the raw end of it, on whatever it used to be joined to
			var owner_body: RigidBody3D = bodies[j[0]]
			var cap := _limb(Vector3(0.15, 0.07, 0.15) if j[1] != "head"
				else Vector3(0.16, 0.06, 0.16), Color(0.40, 0.03, 0.03), "Stump")
			owner_body.add_child(cap)
			cap.global_position = xf.origin + xf.basis * (j[2] as Vector3)
		if not bodies.has(j[0]) or not bodies.has(j[1]):
			continue
		var joint := ConeTwistJoint3D.new()
		# Turned with the body. The anchors were laid out for a figure facing
		# north and left there, so anyone facing another way had his shoulders
		# and hips pinned to points in space beside him: the limbs were dragged
		# to them on the first step and the figure folded up.
		joint.transform = Transform3D(xf.basis.orthonormalized(), xf.basis * (j[2] as Vector3))
		joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, float(j[3]))
		joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, float(j[4]))
		joint.set_param(ConeTwistJoint3D.PARAM_SOFTNESS, 0.7)
		joint.set_param(ConeTwistJoint3D.PARAM_RELAXATION, 0.9)
		add_child(joint)
		joint.node_a = bodies[j[0]].get_path()
		joint.node_b = bodies[j[1]].get_path()

# ------------------------------------------------------------ never thrown out
## Nothing that a limb starts inside pushes it out. The solver's answer to a
## box inside another is to have it out in one step, at whatever speed that
## takes -- which was a body flung into the air with nothing gone off near it:
## a man killed crouched against a car, his arm in its box, or lying in a
## hedge when the box for it was put down as the player came near
## (`Obstacles.follow`), or killed standing on another body.
## (A test's: `--ragpop=base`, to see it without.)
static var no_unstick := false

func _unstick_all() -> void:
	if no_unstick:
		return
	_unstick_from(Obstacles.bodies_near(global_position, 3.0))
	# the other dead, where his limbs start inside theirs
	var mids := {}
	for x in live:
		if x == self or not is_instance_valid(x):
			continue
		var o: Ragdoll = x
		var oc: Node3D = o.bodies.get("pelvis", o.bodies.get("torso", null))
		if oc == null or not is_instance_valid(oc) or oc.global_position.distance_to(global_position) > 3.0:
			continue
		if mids.is_empty():
			mids = _mids()
		var theirs: Dictionary = o._mids()
		for b: RigidBody3D in mids:
			for b2: RigidBody3D in theirs:
				if (mids[b] as Vector3).distance_to(theirs[b2]) < 0.5:
					b.add_collision_exception_with(b2)

## Where the middle of limb `b`'s box is.
static func _mid(b: RigidBody3D) -> Vector3:
	var box: AABB = _box_of(b)
	return b.global_transform * box.get_center()

## The middles of his limbs, by limb.
func _mids() -> Dictionary:
	var out := {}
	for b: Variant in bodies.values():
		if is_instance_valid(b):
			out[b] = _mid(b)
	return out

## The boxes he is let through: some of him was inside them when they were put up.
var _through: Array = []
## No limb of him is further than this from the middle of him, in metres.
const SPREAD := 2.0

## `pool`: bodies that stand for boxes, any of which may have stood for another
## before.
func _unstick_from(pool: Array) -> void:
	var mids := {}
	var mid := Vector3.ZERO
	for sb in pool:
		if not is_instance_valid(sb):
			continue
		var st: StaticBody3D = sb
		if mids.is_empty():
			mids = _mids()
			if mids.is_empty():
				return
			mid = mids.values()[0]
		if _through.has(st):
			_through.erase(st)
			for b: RigidBody3D in mids:
				b.remove_collision_exception_with(st)
		if st.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		var cs := st.get_child(0) as CollisionShape3D
		var h: Vector3 = (cs.shape as BoxShape3D).size * 0.5 + Vector3.ONE * 0.04
		var inv: Transform3D = (st.transform * Transform3D(Basis(), cs.position)).affine_inverse()
		var m: Vector3 = (inv * mid).abs() - h
		if maxf(m.x, maxf(m.y, m.z)) > SPREAD:
			continue
		for b: RigidBody3D in mids:
			var l: Vector3 = (inv * (mids[b] as Vector3)).abs()
			if l.x < h.x and l.y < h.y and l.z < h.z:
				b.add_collision_exception_with(st)
				if not _through.has(st):
					_through.append(st)

## Bodies that stand for boxes have been put up, moved or put away (`Obstacles.
## follow`): everybody lying there is let through any that came down round him, and
## stops against the rest.
static func unstick(pool: Array) -> void:
	if no_unstick:
		return
	for x in live:
		if is_instance_valid(x) and (x as Node).is_inside_tree():
			(x as Ragdoll)._unstick_from(pool)

## A limb: the shared unit cube at the limb's size, in the shared material for
## its colour. Each was a mesh and a material built for the one body.
func _limb(size: Vector3, col: Color, nm: String) -> MeshInstance3D:
	var mi := MeshKit.mi(Effects.unit_box(), nm)
	mi.material_override = Effects.bit_mat(col)
	mi.scale = size
	return mi

## The world has no collision mesh, so drop a patch of ground under the ragdoll.
## Only this body's limbs can touch it: see `FLOOR_BITS`.
func _ground_patch(at: Vector3, under := INF) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = _floor_bit
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Deep, not a sheet. A limb knocked more than half way into a slab four
	# metres thick is nearer the bottom face than the top, and the solver
	# pushes it out the way that is shortest -- down, through the floor, for
	# ever. Forty metres deep, the shortest way out is always up.
	box.size = Vector3(160, 40, 160)
	cs.shape = box
	sb.add_child(cs)
	add_child(sb)
	_patch = sb
	# The floor he was standing on -- a storey, a roof, a heap -- and never
	# above the lowest part of him. A crouching man's knee is below where his
	# feet were sampled on a slope, and a floor that started above it pushed
	# him out of it upwards, off the ground.
	var top: float = maxf(Sim.height_under(at.x, at.y, at.z), Sim.sea_at(at.x, at.z))
	if under < INF:
		top = maxf(top, Obstacles.floor_under(at.x, at.z, at.y + 0.3))
		top = minf(top, under)
	sb.global_position = Vector3(at.x, top - 20.0, at.z)

## The pool where he has come to rest, not where he was hit, and then gone
## when his time is up. Two timers: this was a frame callback for every body
## for the whole of its life, to do two things once each.
func _enter_tree() -> void:
	if not live.has(self):
		live.append(self)
	if is_inside_tree() and not has_meta("timed"):
		set_meta("timed", true)
		get_tree().create_timer(2.2, false).timeout.connect(_bleed)
		get_tree().create_timer(maxf(life, 0.05), false, true).timeout.connect(queue_free)

func _exit_tree() -> void:
	live.erase(self)

# --------------------------------------------------------- shot and blasted
## Every body lying (or falling) in the world. A round or a blast that finds
## one moves it: the dead were scenery, and a man who had fallen took a burst
## and a grenade as if he were not there.
static var live: Array = []

## Where the trunk of each of them is, and whose it is, looked at once a tick:
## every round in the air asks which of them are in its way.
static var _cores := PackedVector3Array()
static var _core_of: Array = []
static var _cores_tick := -1

static func _look_where() -> void:
	var tick := Engine.get_physics_frames()
	if tick == _cores_tick:
		return
	_cores_tick = tick
	_cores.clear()
	_core_of.clear()
	for r in live:
		if not is_instance_valid(r) or not r.is_inside_tree():
			continue
		var core: Variant = r.bodies.get("torso", r.bodies.get("pelvis", null))
		if core != null and is_instance_valid(core):
			_cores.append((core as Node3D).global_position)
			_core_of.append(r)

## Where the trunks of them all are, this tick.
static func cores() -> PackedVector3Array:
	_look_where()
	return _cores

## The first limb of any body on the segment `from`-`to`: [t, body, limb]
## with t along the segment, or [] for none.
static func ray(from: Vector3, to: Vector3) -> Array:
	var best: Array = []
	var best_t := INF
	_look_where()
	for i in Sim.native.within(_cores, PackedInt32Array(), 0, (from + to) * 0.5,
			from.distance_to(to) * 0.5 + 2.5, -1):
		if not is_instance_valid(_core_of[i]):
			continue
		var rd: Ragdoll = _core_of[i]
		for k in rd.bodies:
			var b: RigidBody3D = rd.bodies[k]
			if not is_instance_valid(b):
				continue
			var box: AABB = _box_of(b)
			if box.size == Vector3.ZERO:
				continue
			var inv: Transform3D = b.global_transform.affine_inverse()
			var lf: Vector3 = inv * from
			var lt: Vector3 = inv * to
			var crossed: Variant = box.intersects_segment(lf, lt)
			if crossed == null:
				continue
			var t: float = lf.distance_to(crossed as Vector3) / maxf(lf.distance_to(lt), 1e-6)
			if t < best_t:
				best_t = t
				best = [t, rd, k]
	return best

## The box limb `b` is to a round, about its own middle: kept on it, once it has
## been found.
static func _box_of(b: RigidBody3D) -> AABB:
	if not b.has_meta(&"box"):
		b.set_meta(&"box", _shape_of(b))
	return b.get_meta(&"box")

static func _shape_of(b: RigidBody3D) -> AABB:
	for c in b.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var sz := Vector3.ZERO
		if cs.shape is BoxShape3D:
			sz = (cs.shape as BoxShape3D).size
		elif cs.shape is CapsuleShape3D:
			var cap := cs.shape as CapsuleShape3D
			sz = Vector3(cap.radius * 2.0, cap.height, cap.radius * 2.0)
		elif cs.shape is SphereShape3D:
			sz = Vector3.ONE * (cs.shape as SphereShape3D).radius * 2.0
		return AABB(cs.position - sz * 0.5, sz)
	return AABB()

## A round into limb `k` at `at`, going `dir`, `dmg` its weight.
func struck(k: String, at: Vector3, dir: Vector3, dmg: float) -> void:
	var b: RigidBody3D = bodies.get(k, null)
	if b == null or not is_instance_valid(b):
		return
	# As velocities, and small ones. It was an impulse of up to 130 on the
	# limb hit, off its middle: on a four-kilogram arm that is thirty metres
	# a second and a spin the joints could not hold, and the body flailed and
	# whirled about the ground. A hit is a jolt: the limb a couple of metres
	# a second, the rest of him along with it, a little turn and no more.
	var dv: float = clampf(dmg * 0.05, 0.7, 2.2)
	var push: Vector3 = (dir.normalized() + Vector3(0, 0.25, 0)).normalized()
	# Nearly all of it to the whole of him, and only a little more to the limb
	# hit: one limb sent off much faster than the rest is pulled back by its
	# joint, and a burst of those, each on top of the last, wound the body up
	# into a whirl -- forty radians a second, from fifteen rounds.
	for n in bodies:
		var o: RigidBody3D = bodies[n]
		if not is_instance_valid(o):
			continue
		o.sleeping = false
		# Up to a speed along the round, not on top of whatever it has: a
		# burst added each round to the last, fifteen of them twenty metres a
		# second, and the body went tumbling across the ground. Now the next
		# round only tops up what the last one left.
		var want: float = dv * (0.75 if o == b else 0.4)
		var along: float = o.linear_velocity.dot(push)
		var add: float = clampf(want * 1.6 - along, 0.0, want)
		o.linear_velocity += push * add
	# the turn a blow off the middle gives, small and capped
	var arm: Vector3 = at - b.global_position
	b.angular_velocity += (arm.cross(push) * dv * 1.5).limit_length(1.2)
	# and held in hand for a moment, while the joints take it up
	_settle(TAME_FOR, true)

## How hard a limp body's turning is soaked up: enough that an arm slaps
## down on the ground and stops, rather than whipping round the shoulder.
const REST_DAMP := 1.8

## How long after a round strikes him the body is held in hand.
const TAME_FOR := 0.6
var _tame_t := 0.0

## Held in hand for `t` seconds: no limb past the speed and spin `_tame`
## allows, and with `damp`, its turning soaked up hard. And woken, so the
## floor follows him while he moves (`_refloor`).
func _settle(t: float, damp: bool) -> void:
	_tame_t = maxf(_tame_t, t)
	if damp:
		_damped = true
		for n in bodies:
			var o: RigidBody3D = bodies[n]
			if is_instance_valid(o):
				o.angular_damp = 5.0
	_tame()
	set_physics_process(true)

var _damped := false
var _patch: StaticBody3D = null
var _quiet := 0

func _physics_process(delta: float) -> void:
	if _tame_t > 0.0:
		_tame_t -= delta
		_tame()
		if _tame_t <= 0.0 and _damped:
			# let go: the ordinary limp body again
			_damped = false
			for n in bodies:
				var o: RigidBody3D = bodies[n]
				if is_instance_valid(o):
					o.angular_damp = REST_DAMP
	var moving := false
	for n in bodies:
		var o: RigidBody3D = bodies[n]
		if is_instance_valid(o) and not o.sleeping and o.linear_velocity.length_squared() > 0.01:
			moving = true
			break
	if moving:
		_quiet = 0
		_refloor()
	else:
		_quiet += 1
	# Still, and nothing holding him: put to sleep, all of him, until something
	# wakes him. The engine never did it of itself: his joints are soft, there is
	# always an elbow or an ankle working against one of them, and with a dozen
	# dead in the street nine in ten of the bodies it was working out in the whole
	# world were theirs, for as long as they lay there. (Longer about it when he is
	# up off the floor: he may be on his way over.)
	if _quiet > (30 if _lying() else 120) and _tame_t <= 0.0:
		for n in bodies:
			var o: RigidBody3D = bodies[n]
			if is_instance_valid(o):
				o.sleeping = true
		set_physics_process(false)

## Up to which of `Obstacles.edits` he has looked whether he still lies on something.
var _seen := -1

## Something has been knocked down or put up somewhere. If it was what he lay on he
## is let go, and comes down on whatever is under it: the dead of an upper storey
## hung in the air where its floor had been, on the patch laid for each of them.
func _look_under(upto: int) -> void:
	var from: int = Obstacles.edits.size() if _seen < 0 else maxi(_seen - Obstacles.edit_base, 0)
	_seen = upto
	var core: Variant = bodies.get("pelvis", bodies.get("torso"))
	if not is_instance_valid(core) or not is_instance_valid(_patch):
		return
	var p: Vector3 = (core as Node3D).global_position
	for i in range(from, Obstacles.edits.size()):
		if (Obstacles.edits[i] as Rect2).grow(0.3).has_point(Vector2(p.x, p.z)):
			if (_patch.global_position + _patch.global_basis.y * 20.0).y - _under(p.x, p.z, p.y + 0.3) > 0.1:
				_let_fall()
			return

func _let_fall() -> void:
	for b: Variant in bodies.values():
		if is_instance_valid(b):
			(b as RigidBody3D).sleeping = false
	_quiet = 0
	_refloor()
	set_physics_process(true)

## Whether the middle of him is down on what is under him.
func _lying() -> bool:
	var core: Variant = bodies.get("pelvis", bodies.get("torso"))
	if not is_instance_valid(core):
		return true
	var p: Vector3 = (core as Node3D).global_position
	return p.y - _under(p.x, p.z, p.y + 0.3) < 0.5

## Woken: a car into him, or what he lay on gone from under him.
func _stirred(b: RigidBody3D) -> void:
	if is_inside_tree() and not b.sleeping and not is_physics_processing():
		_quiet = 0
		set_physics_process(true)

## What he would lie on at `x`, `z`: the ground, the sea, or the floor of a
## building under `y`.
static func _under(x: float, z: float, y: float) -> float:
	return maxf(maxf(Sim.height_under(x, y, z), Sim.sea_at(x, z)), Obstacles.floor_under(x, z, y))

## His floor, kept under him as he goes. It was a slab put down where he
## fell and left there, flat: thrown up a slope he sank into the hillside,
## and off a ledge he lay in the air on the floor he had left. Now it is
## under the middle of him wherever that goes, on the storey under him or the
## ground, laid to the slope -- and raised only gently, never up through him.
func _refloor() -> void:
	if not is_instance_valid(_patch):
		return
	var core: RigidBody3D = bodies.get("pelvis", bodies.get("torso", null))
	if core == null or not is_instance_valid(core):
		return
	var p: Vector3 = core.global_position
	# The lowest corner of any limb's box, not its origin less a bit: a
	# posed limb's origin is the joint at its top -- a shin's is the knee,
	# half a metre over the sole -- and a floor let up to there went into his
	# boots on a slope or by a step, and the solver threw him into the air.
	var lowest := INF
	for n in bodies:
		var o: RigidBody3D = bodies[n]
		if is_instance_valid(o):
			lowest = minf(lowest, _low_of(o))
	var top: float = _under(p.x, p.z, p.y + 0.3)
	var nrm := Vector3.UP
	if top <= maxf(Sim.height_under(p.x, p.y, p.z), Sim.sea_at(p.x, p.z)) + 0.05:
		# on the ground: its slope, from either side of him
		var e := 0.8
		var hx: float = Sim.height_at(p.x + e, p.z) - Sim.height_at(p.x - e, p.z)
		var hz: float = Sim.height_at(p.x, p.z + e) - Sim.height_at(p.x, p.z - e)
		nrm = Vector3(-hx / (2.0 * e), 1.0, -hz / (2.0 * e)).normalized()
	# its top under him as it lies now, tilted or not
	var now: float = (_patch.global_position + _patch.global_basis.y * 20.0).y
	if top > now:
		# up a slope, or onto a step: a little a step, and not above him
		top = minf(minf(top, now + 0.05), maxf(lowest, now))
	# Turned toward the slope a little a step. Turned at once, a floor
	# tilted under a body a metre long came up through the limbs at its far
	# end -- the head, the boots -- and they were thrown out of it.
	var was: Vector3 = _patch.global_basis.y.normalized()
	var turn: float = was.angle_to(nrm)
	if turn > 0.02 and not no_unstick:
		var ax: Vector3 = was.cross(nrm)
		if ax.length() > 1e-5:
			nrm = was.rotated(ax.normalized(), 0.02)
	var b := Basis(Quaternion(Vector3.UP, nrm))
	_patch.global_transform = Transform3D(b, Vector3(p.x, top, p.z) - nrm * 20.0)

## The height of the lowest corner of limb `b`'s box, as it lies now.
static func _low_of(b: RigidBody3D) -> float:
	var box: AABB = _box_of(b)
	var xf: Transform3D = b.global_transform
	var low := INF
	for c in 8:
		low = minf(low, (xf * box.get_endpoint(c)).y)
	return low if low < INF else xf.origin.y - 0.14

## No limb faster than a body is ever really thrown, nor spinning faster
## than one tumbles: rounds land many to the second, and each added to the
## last until the joints let go.
func _tame() -> void:
	for n in bodies:
		var o: RigidBody3D = bodies[n]
		if is_instance_valid(o):
			o.linear_velocity = o.linear_velocity.limit_length(9.0)
			o.angular_velocity = o.angular_velocity.limit_length(7.0)

## A blast at `pos`, `r` its reach: every body inside it thrown away from it
## and up, harder the nearer.
static func blast(pos: Vector3, r: float) -> void:
	for x in live:
		if not is_instance_valid(x):
			continue
		var rd: Ragdoll = x
		# One turn for the whole of him, about the line across the blast: each
		# limb given a spin of its own at random was the body flung apart at
		# the joints, and every blast after added another.
		var spin := Vector3.ZERO
		var thrown := false
		for k in rd.bodies:
			var b: RigidBody3D = rd.bodies[k]
			if not is_instance_valid(b):
				continue
			var away: Vector3 = b.global_position - pos
			var d: float = away.length()
			if d > r:
				continue
			var f: float = 1.0 - d / r
			away = away / maxf(d, 0.05)
			b.sleeping = false
			# up to the throw, not on top of the last one's
			var v_add: Vector3 = (away * 9.0 + Vector3(0, 5.0, 0)) * f
			var vl: float = v_add.length()
			if vl > 0.01:
				var along: float = b.linear_velocity.dot(v_add / vl)
				b.linear_velocity += v_add / vl * clampf(vl * 1.2 - along, 0.0, vl)
			if spin == Vector3.ZERO:
				var flat := Vector3(away.x, 0.0, away.z)
				spin = Vector3.UP.cross(flat.normalized() if flat.length() > 0.01 else Vector3.RIGHT) * 3.0 * f
			b.angular_velocity = (b.angular_velocity + spin).limit_length(4.0)
			thrown = true
		if thrown:
			rd._settle(1.0, false)

func _bleed() -> void:
	if (calm or not lost.is_empty()) and bodies.has("torso") \
			and is_instance_valid(bodies["torso"]):
		Effects.blood_pool(get_parent(), (bodies["torso"] as Node3D).global_position, 1.2)

## The ground under him has gone down (a crater: `Craters._settle`): his
## patch of floor goes down with it, and he is woken to fall onto it.
func ground_dropped(drop: Callable) -> void:
	for c in get_children():
		if c is StaticBody3D and (c as StaticBody3D).collision_layer == _floor_bit:
			var p: Vector3 = (c as StaticBody3D).global_position
			var d: float = drop.call(p.x, p.z)
			if d < -0.02:
				(c as StaticBody3D).global_position.y += d
	for b in bodies.values():
		if b is RigidBody3D:
			(b as RigidBody3D).sleeping = false
	set_physics_process(true)
