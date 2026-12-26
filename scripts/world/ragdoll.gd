class_name Ragdoll
extends Node3D
## Somebody who has fallen: what he looked like, hung on the limbs of a body that falls,
## is thrown about and lies as a body does.
##
## How it falls is worked out natively (`Fallen`, `native/src/limp.rs`), and why is told
## there. The dead were the engine's own rigid bodies, and two things were wrong with
## them that could not be put right from here: they went up over the roofs whenever the
## clock was slowed down under them, and down through every wall, car and floor but the
## sixty-four nearest to whoever was looking on.
##
## Here is who he was, what is left of him, what hits him, and how he is drawn: once a
## frame, all of him at one and the same moment between two ticks. (His skin went by where
## the tick had left his limbs, and his boots and his pouches by where they were between
## it and the last, up to four centimetres off it as he fell.)

## His limbs, in the order `Fallen` has them, and which each of them hangs from.
const LIMBS: Array[String] = ["pelvis", "torso", "head", "arm_l", "arm_r", "fore_l", "fore_r",
	"leg_l", "leg_r", "shin_l", "shin_r", "foot_l", "foot_r"]
const HANGS := {"torso": "pelvis", "head": "torso", "arm_l": "torso", "arm_r": "torso", "fore_l": "arm_l",
	"fore_r": "arm_r", "leg_l": "pelvis", "leg_r": "pelvis", "shin_l": "leg_l", "shin_r": "leg_r",
	"foot_l": "shin_l", "foot_r": "shin_r"}

## One limb of him: somewhere to hang what he looks like. Where it is, it is told
## (`Fallen.draw`); how it is getting on, it asks.
class Limb extends Node3D:
	var him: Object = null
	var which := 0
	var linear_velocity: Vector3:
		get:
			return him.velocity(which)
	var angular_velocity: Vector3:
		get:
			return him.spin(which)
	var sleeping: bool:
		get:
			return not him.is_awake()

## The body itself (`Fallen`); each limb he still has, by name; and how big he is.
var him: Object = null
var bodies := {}
var _size := 1.0
var life := 26.0
## Limbs he no longer has -- "head", "arm_l", "shin_r" -- each with what hangs from it;
## or, for something that came off somebody, all there is of it.
var lost: Array = []
var only: Array = []

## What is left of a man who has just been killed, and where it goes.
##
## What did it decides. A shell or a tank's track leaves nothing to fall over. Whoever is
## caught by the edge of a blast may lose an arm or a leg by it, or his head. A round
## kills a man and does not take him apart, unless it is a .50's. Otherwise he falls
## whole. The player and the AI both come through here, so the same thing happens to
## either.
static func fall(world: Node, feet: Transform3D, velocity: Vector3, suit: Color, helmet: Color,
		amount: float, head: bool, low: bool, from_dir: Vector3, lasts := 16.0,
		fig: Pilot = null, shot := false) -> void:
	if world == null or not world.is_inside_tree():
		return
	var _pr := Sim.prof_at()
	_fall(world, feet, velocity, suit, helmet, amount, head, low, from_dir, lasts, fig, shot)
	Sim.prof_end(&"fx.death", _pr)

## What kills somebody and leaves him in one piece, however hard: he is not to be in ten
## for having fallen off a roof.
const IN_ONE_PIECE := ["roadkill", "fall", "knife", "dogs", "emp"]

static func _fall(world: Node, feet: Transform3D, velocity: Vector3, suit: Color, helmet: Color,
		amount: float, head: bool, low: bool, from_dir: Vector3, lasts: float,
		fig: Pilot, shot: bool) -> void:
	var at: Vector3 = feet.origin
	var by: String = KillFeed.cause
	# the burst that did it, if one did
	var burst: Array = caught(at) if not shot and not by in IN_ONE_PIECE else []
	if not shot and amount >= 120.0 and not head and not by in IN_ONE_PIECE:
		_in_pieces(world, feet, velocity + from_dir * 4.0, suit, from_dir, fig, burst)
		return
	var nobody: Pilot = null
	if not is_instance_valid(fig):
		nobody = _somebody(world, feet, suit, helmet)
		fig = nobody
	var rd := Ragdoll.new()
	rd.life = lasts
	if shot:
		rd._blow = _blow_of(fig, amount, head, low, from_dir)
		if amount >= SEVER_ROUND:
			var off: String = _sever_key(fig.last_part)
			if off != "" and (off != "head" or amount >= SEVER_ROUND * 1.3):
				rd.lost = [off]
		# He folds up. Hit in the head he is gone, there and then; otherwise there is a
		# moment left in him, and one knee goes before the other.
		rd._tone = 0.0 if head else 0.6
		var first: int = 9 + randi() % 2
		rd._knees = [[first, randf_range(4.0, 7.0)]]
		if randf() < 0.6:
			rd._knees.append([19 - first, randf_range(2.0, 5.0)])
		Effects.gore_burst(world, at + Vector3(0, 1.55 if head else (0.7 if low else 1.2), 0), from_dir, 3, 3.0)
	elif not burst.is_empty():
		rd._gust = burst
		rd._tone = 0.0
		if head:
			rd.lost = ["head"]
		elif amount >= 40.0 or randf() < 0.3:
			rd.lost = [("leg" if low or randf() < 0.25 else "arm") + ("_l" if randf() < 0.5 else "_r")]
		else:
			Effects.gore_burst(world, at + Vector3(0, 1.2, 0), from_dir, 4, 3.5)
	else:
		rd._tone = 0.2
		Effects.gore_burst(world, at + Vector3(0, 1.0, 0), from_dir, 3, 3.0)
	# Run down, he goes as fast as what hit him; knocked down by anything else, no faster
	# than a man is ever knocked: the pellets of a shotgun each add to how fast he goes.
	rd._going = velocity
	if by != "roadkill":
		rd._going = Vector3(velocity.x, 0.0, velocity.z).limit_length(5.0) + Vector3(0.0, clampf(velocity.y, -30.0, 3.0), 0.0)
	rd.dress_as(fig)
	# where he went, for an X-ray of him still on the screen to follow (`WoundView`): the
	# figure is gone at the end of this frame
	fig.set_meta(&"ragdoll", rd)
	Effects.blood_pool(world, at, randf_range(0.8, 1.3))
	for bit: Ragdoll in rd._come_off(from_dir):
		world.add_child(bit)
		Effects.gore_burst(world, bit.global_position, from_dir + Vector3.UP * 0.3, 8, 4.5)
	world.add_child(rd)
	if nobody != null:
		nobody.queue_free()

## Nothing left of him to fall over: what a shell leaves, a mine or a heavy grenade at his
## feet, each part of him going its own way. (They were boxes in his colours, and are where
## nobody can tell, or when there is too much of it lying about already.)
static func _in_pieces(world: Node, feet: Transform3D, going: Vector3, suit: Color, from_dir: Vector3, fig: Pilot,
		burst: Array) -> void:
	var whole: bool = is_instance_valid(fig) and live.size() < 40 and Effects.px(feet.origin, 1.8) > 30.0
	Effects.gib(world, feet.origin, going, suit, not whole)
	if not whole:
		return
	var rd := Ragdoll.new()
	rd.lost = ["head", "arm_l", "arm_r", "leg_l", "leg_r"]
	rd.life = 30.0
	rd._gust = burst
	rd._tone = 0.0
	rd._going = going * 0.5 + Vector3.UP * 2.0
	rd.dress_as(fig)
	fig.set_meta(&"ragdoll", rd)
	for bit: Ragdoll in rd._come_off(from_dir):
		bit._going = going * 0.5 + Vector3(randf_range(-5.0, 5.0), randf_range(2.5, 7.0), randf_range(-5.0, 5.0))
		world.add_child(bit)
	world.add_child(rd)

## Somebody to fall, where there was nobody but his colours.
static func _somebody(world: Node, feet: Transform3D, suit: Color, helmet: Color) -> Pilot:
	var fig := Pilot.new()
	fig.build(suit, helmet)
	fig.leaving = true
	world.add_child(fig)
	fig.global_transform = Transform3D(feet.basis.orthonormalized() * Basis.from_scale(fig.scale), feet.origin)
	return fig

## One of a crew, thrown clear as what he sat in comes apart: at `seat`, `going` so, and
## turning over as he goes.
static func thrown_clear(world: Node, seat: Transform3D, going: Vector3) -> void:
	if world == null or not world.is_inside_tree() or Effects.px(seat.origin, 1.8) < 4.0:
		return
	var fig: Pilot = _somebody(world, seat, Pilot.SUIT, Pilot.HELMET)
	fig.global_position -= fig.global_basis.y * 0.92
	fig.pose_seated()
	var rd := Ragdoll.new()
	rd._going = going
	rd._turning = Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-1.0, 1.0)) * 5.0
	rd._tone = 0.3
	rd.dress_as(fig)
	world.add_child(rd)
	fig.queue_free()

# ------------------------------------------------------------ what killed him
## How fast he was going, and turning; how much was left in him (`limp::Body.tone`); the
## round that killed him ([limb, where it went in, which way it was going, how hard it
## was]), or the burst ([when, where, how far it reaches]); and which knees give, how fast.
var _going := Vector3.ZERO
var _turning := Vector3.ZERO
var _tone := 0.3
var _blow: Array = []
var _gust: Array = []
var _knees: Array = []

## Which limb each part a round can find is (`Pilot.last_part`).
const OF_PART := {"head": "head", "torso": "torso", "hips": "pelvis", "arm_l": "arm_l", "arm_r": "arm_r",
	"fore_l": "fore_l", "fore_r": "fore_r", "thigh_l": "leg_l", "thigh_r": "leg_r", "shin_l": "shin_l",
	"shin_r": "shin_r"}

## The round that killed him, from what the figure knows of it: where it went in, and the
## way it was going. (It was taken to have come from where whoever fired it stood by then,
## into the middle of his chest.)
static func _blow_of(fig: Pilot, amount: float, head: bool, low: bool, from_dir: Vector3) -> Array:
	if fig.last_part != "" and fig.last_dir != Vector3.ZERO:
		# (what he was hurt by was worked up by where it hit him: the round is no heavier)
		return [String(OF_PART.get(fig.last_part, "torso")), fig.last_entry, fig.last_dir,
			amount / clampf(Organs.harm(fig.last_part, fig.last_path), 0.6, 2.4)]
	var k: String = "head" if head else (("shin_l" if randf() < 0.5 else "shin_r") if low else "torso")
	return [k, Vector3.INF, from_dir, amount]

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

## Is limb `k` gone? A forearm goes with its arm, and a boot with its leg.
func _gone(k: String) -> bool:
	if not only.is_empty():
		return not only.has(k)
	while k != "":
		if lost.has(k):
			return true
		k = HANGS.get(k, "")
	return false

## The limb he still has that `k`, which he may not, hung from.
func _kept(k: String) -> String:
	while k != "" and _gone(k):
		k = HANGS.get(k, "")
	return k

## What came off him, each as a body of its own to fall: an arm is an arm, with its
## sleeve and its hand. (They were boxes, in the colour of what he wore.)
func _come_off(from_dir: Vector3) -> Array[Ragdoll]:
	var out: Array[Ragdoll] = []
	for root: String in lost:
		var bit := Ragdoll.new()
		for k: String in LIMBS:
			if _posed.has(k) and (k == root or _hangs_from(k, root)):
				bit.only.append(k)
				bit._posed[k] = _posed[k]
				_posed[k] = {"xf": _posed[k]["xf"], "looks": []}
				if _hung.has(k):
					bit._hung[k] = _hung[k]
					_hung.erase(k)
		if bit.only.is_empty():
			bit.free()
			continue
		bit.life = life
		bit._size = _size
		bit._tone = 0.0
		var away: Vector3 = (_posed[root]["xf"] as Transform3D).origin - (_posed["torso"]["xf"] as Transform3D).origin
		bit._going = _going + from_dir * 3.0 + Vector3(away.x, 0.0, away.z).normalized() * 1.5 + Vector3.UP * 2.0
		bit._turning = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 7.0
		out.append(bit)
	return out

static func _hangs_from(k: String, root: String) -> bool:
	while HANGS.has(k):
		k = HANGS[k]
		if k == root:
			return true
	return false

# ------------------------------------------------------------ what he looked like
## How he was when he fell, limb by limb: where its joint was ("xf", square), and all
## that hung on it, copied, each with where on it it was ("looks"). His pose as he stood
## and not a standing one: a man shot while aiming went down with his arms hanging at his
## sides, and his rifle arm drawn sticking out of a box that hung beside it.
var _posed := {}

static func _segments(fig: Pilot) -> Dictionary:
	return {"pelvis": fig.hips, "torso": fig.torso, "head": fig.head, "arm_l": fig.arm_l, "arm_r": fig.arm_r,
		"fore_l": fig.fore_l, "fore_r": fig.fore_r, "leg_l": fig.leg_l, "leg_r": fig.leg_r,
		"shin_l": fig.shin_l, "shin_r": fig.shin_r, "foot_l": fig.foot_l, "foot_r": fig.foot_r}

## Take the pose and the look of `fig`, as it is now. The weapon is not
## taken: it is dropped on the ground as a pick-up.
func dress_as(fig: Pilot) -> void:
	var segs: Dictionary = _segments(fig)
	for k: String in segs:
		if not is_instance_valid(segs[k]) or not (segs[k] as Node3D).is_inside_tree():
			return
	var joints: Array = segs.values()
	_size = fig.torso.global_basis.get_scale().y
	_ts = Organs.trunk_scale(fig.civilian_look)
	_hs = Organs.hips_scale(fig.civilian_look)
	_built = fig.far_key
	inner_damage = fig.inner_damage.duplicate(true)
	for k: String in segs:
		_posed[k] = {"xf": (segs[k] as Node3D).global_transform.orthonormalized(), "looks": []}
	if fig._far_on:
		_take_far(fig, segs)
		return
	# Drawn as his sculpted body: the body comes with him, holes and all, its
	# bones following the limbs they belong to; his separate parts, hidden
	# while it was drawn, stay hidden.
	var sculpted: bool = fig._skinned and is_instance_valid(fig._skel) and fig._skel.get_child_count() > 0 \
		and not fig._skin_joints.is_empty()
	var bared: Array[Node3D] = []
	if sculpted:
		if not lost.is_empty():
			bared = _bare(fig, segs)
		_take_skin(fig, segs)
	# a player's own head is hidden in first person; his body is not headless
	var was: Array = []
	for m in fig._head_meshes:
		was.append(is_instance_valid(m) and (m as Node3D).visible)
		if is_instance_valid(m):
			(m as Node3D).visible = true
	var big := Transform3D(Basis.from_scale(Vector3.ONE * _size), Vector3.ZERO)
	for k: String in segs:
		var src: Node3D = segs[k]
		var looks: Array = _posed[k]["looks"]
		for c in src.get_children():
			if c is Node3D and not joints.has(c):
				if sculpted and not (c as Node3D).visible:
					continue
				var where: Transform3D = big * (c as Node3D).transform
				var copy: Node3D = c if fig.leaving else c.duplicate()
				if fig.leaving:
					src.remove_child(copy)
				looks.append([copy, where])
				# his insides, with something done to them that was not drawn yet
				if copy.has_meta(&"inside_due"):
					copy.remove_meta(&"inside_due")
					Insides.redraw(copy, inner_damage.get(String(copy.get_meta(&"inside_key")), []))
	# (one who is leaving has given his head away: it is the body's now, and shown)
	if not fig.leaving:
		for i in was.size():
			if is_instance_valid(fig._head_meshes[i]):
				(fig._head_meshes[i] as Node3D).visible = was[i]
		for n in bared:
			n.visible = false

## What comes off him is not of the one piece he is drawn as: it is the parts he was put
## together from before that, shown again.
func _bare(fig: Pilot, segs: Dictionary) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Variant in fig._skin_parts + fig._jballs:
		if not is_instance_valid(n) or (n as Node3D).visible:
			continue
		var on: Variant = n
		while on is Node3D and segs.find_key(on) == null:
			on = (on as Node3D).get_parent()
		if on is Node3D and _gone(segs.find_key(on)):
			(n as Node3D).visible = true
			out.append(n)
	# (a mitten for a hand drawn far off, fingers for one near)
	for h: Dictionary in [fig._hand_l, fig._hand_r]:
		if not h.is_empty() and is_instance_valid(h.get("mitt")) and bool(h["live"]):
			(h["mitt"] as Node3D).visible = false
	return out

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

## What follows him bone by bone, `on` being [limb, where it sits on it] for each: the
## same for `Fallen`. What was on a limb he no longer has comes to nothing, at the stump.
## (Left where it came off, his sleeve was drawn out to there: a spike a metre and a half
## long, standing up out of him.)
func _hang_on(on: Array, which: PackedInt32Array, off: Array[Transform3D]) -> PackedInt32Array:
	for e: Array in on:
		var k: String = e[0]
		var at: Transform3D = e[1]
		var kept: String = _kept(k)
		if kept != k or k == "":
			at = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO)
			if kept != "":
				at.origin = _raw_end(k)
			else:
				kept = bodies.keys()[0]
		which.append(LIMBS.find(kept))
		off.append(at)
	return which

## Where on what he has left the limb that `k` went with came off.
func _raw_end(k: String) -> Vector3:
	while _gone(HANGS[k]):
		k = HANGS[k]
	return (_posed[HANGS[k]]["xf"] as Transform3D).affine_inverse() * (_posed[k]["xf"] as Transform3D).origin

## How far what he has on goes out before and behind him, of his hips and of his chest,
## and how big his head is with it, at full stature: a man in a carrier with his pouches
## full lies higher off the road than one in his shirt. Kept for those built alike.
static var _girths := {}

func _girth(key: String) -> PackedFloat32Array:
	if key != "" and _girths.has(key):
		return _girths[key]
	var out := PackedFloat32Array([0.105, 0.115, 0.125, 0.125, 0.105])
	for e: Array in [["pelvis", 0], ["torso", 2], ["head", 4]]:
		var box := AABB()
		for l: Array in _posed[e[0]]["looks"]:
			box = _box_round(l[0], l[1], box)
		for h: Array in _hung.get(e[0], []):
			if h.size() > 3:
				box = box.merge((h[0] as Transform3D) * (h[1] as Mesh).get_aabb())
		var i: int = e[1]
		if i == 4:
			out[4] = clampf(box.size.z / _size * 0.42, 0.105, 0.135)
		else:
			out[i] = clampf(-box.position.z / _size, out[i], 0.21)
			out[i + 1] = clampf(box.end.z / _size, out[i + 1], 0.21)
	if key != "":
		_girths[key] = out
	return out

static func _box_round(n: Node3D, at: Transform3D, box: AABB) -> AABB:
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh != null and mi.visible and not mi.has_meta(&"inside_key"):
		box = box.merge(at * mi.mesh.get_aabb())
	for c in n.get_children():
		if c is Node3D:
			box = _box_round(c, at * (c as Node3D).transform, box)
	return box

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
	var big := Transform3D(Basis.from_scale(Vector3.ONE * _size), Vector3.ZERO)
	for k: String in segs:
		_hung[k] = []
		_write_down(segs[k], big, joints, fig, _hung[k])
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

## Whether somebody has come near enough to him for that not to do: asked a few times a
## second.
func _somebody_near() -> bool:
	_far_look -= 1
	if _far_look > 0 and not FarModel.racked_up():
		return false
	_far_look = 12 + (get_instance_id() % 7)
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam != null and Pilot.looks_off(self, him.middle(), cam) < Pilot.SKIN_NEAR

func _come_near() -> void:
	_hang_up()
	him.from_afar(null, RID(), PackedInt32Array(), _none())
	_far.leave()
	_far = null
	open_up()

func _hang_up() -> void:
	for k: String in _hung:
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

static func _none() -> Array[Transform3D]:
	return []

# ------------------------------------------------------------------ sculpted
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
## How his trunk is widened (`Organs.trunk_scale`); and what is in him to be seen where
## he is open (`Insides.laid_open`), by its key ("arm-1").
var _ts := Vector3.ONE
var _hs := Vector3.ONE
var insides := {}
## What rounds did inside him, by joint (`Insides.damage`).
var inner_damage := {}

func refresh_insides(key: String) -> void:
	Insides.redraw(insides.get(key), inner_damage.get(key, []))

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
## bone, part]. There is nothing in there to know of a foot: that is the shin.
const SEG := {
	"pelvis": ["hips", 0, "hips", "hips"], "torso": ["torso", 0, "torso", "torso"], "head": ["head", 0, "head", "head"],
	"arm_l": ["arm", -1, "arm_l", "arm_l"], "arm_r": ["arm", 1, "arm_r", "arm_r"],
	"fore_l": ["fore", -1, "fore_l", "fore_l"], "fore_r": ["fore", 1, "fore_r", "fore_r"],
	"leg_l": ["thigh", -1, "leg_l", "thigh_l"], "leg_r": ["thigh", 1, "leg_r", "thigh_r"],
	"shin_l": ["shin", -1, "shin_l", "shin_l"], "shin_r": ["shin", 1, "shin_r", "shin_r"]}

static func _known(k: String) -> String:
	return "shin" + k.substr(4) if k.begins_with("foot") else k

## What part of him limb `k` is (`Pilot.last_part`).
static func part_of(k: String) -> String:
	return String((SEG.get(_known(k), ["", 0, "", "torso"]) as Array)[3])

## The frame of limb `k` as the joint it was: at the size he was drawn. `shown` as he is
## drawn this frame, between physics ticks.
func joint_xf(k: String, shown := false) -> Transform3D:
	if not bodies.has(k):
		return Transform3D.IDENTITY
	return (him.limb(LIMBS.find(k), Engine.get_physics_interpolation_fraction() if shown else 1.0) as Transform3D) \
		* Transform3D(Basis.from_scale(Vector3.ONE * _size), Vector3.ZERO)

## The frames his insides are in (`Organs.frames`), as he lies; `shown` as
## drawn this frame, between physics ticks.
func frames(shown := false) -> Array:
	var out: Array = []
	for k: String in bodies:
		if SEG.has(k):
			var sg: Array = SEG[k]
			out.append([sg[0], Organs.frame_of(joint_xf(k, shown), String(sg[0]), _ts, _hs), int(sg[1]),
				"%s%d" % [sg[0], sg[1]]])
	return out

## A round into limb `k` at `at` going `dir`, as into a live man (`Wounds`):
## marks, holes, and what it went through inside him, which is returned
## (`Organs.trace_in`). `power` its damage, `pellet` a shotgun's.
func wound(k: String, at: Vector3, dir: Vector3, power: float, pellet: bool, through: bool, near: float,
		ball := 0.0) -> Array:
	k = _known(k)
	if not bodies.has(k):
		return []
	var sg: Array = SEG[k]
	var d: Vector3 = dir.normalized()
	# (where this limb is, not where it was last drawn)
	(bodies[k] as Node3D).global_transform = him.limb(LIMBS.find(k), 1.0)
	_laid = false
	# where it meets him, not the box round the limb: on along the line to
	# the nearest of his insides, or a little in
	var path: Array = Organs.trace_in(frames(), at - d * 0.05, at + d * 0.75 * _size)
	Wounds.shot_on(self, bodies[k], joint_xf(k), String(sg[2]), String(sg[3]), at, d, power, pellet, through, near, _size, ball)
	Insides.damage(self, path, power)
	return path

## Where a round going `dir`, and taken to be into him at `at`, breaks his skin, as he
## lies there (`Pilot.skin_met`).
func skin_met(at: Vector3, dir: Vector3) -> Vector3:
	if _sitting == null or _sk_map.size() != _sitting.rest.size():
		return at
	var now: Array = []
	for e: Array in _sk_map:
		# (a limb he no longer has, out of the way)
		now.append((him.limb(LIMBS.find(e[0]), 1.0) as Transform3D) * (e[1] as Transform3D) if bodies.has(e[0])
			else Transform3D(Basis(), at + Vector3(0, 1000, 0)))
	return _sitting.skin_met(now, at - dir * 0.25, at + dir * 0.6)

## Opened up: his insides put in where there is a way to see them, on each limb, at his
## size; near to (`_come_near`).
func open_up() -> void:
	if _far != null:
		return
	var open: Dictionary = Insides.laid_open(holes, lost)
	for k: String in bodies:
		if not SEG.has(k):
			continue
		var sg: Array = SEG[k]
		var key := "%s%d" % [sg[0], sg[1]]
		if insides.has(key) or not open.has(key):
			continue
		var hold := Node3D.new()
		hold.name = "Insides"
		hold.scale = Vector3.ONE * _size
		(bodies[k] as Node3D).add_child(hold)
		insides[key] = Insides.put(hold, String(sg[0]), int(sg[1]), _hs if sg[0] == "hips" else _ts,
			inner_damage.get(key, []))

# ------------------------------------------------------------------ on his way
func _ready() -> void:
	add_to_group("ragdolls")
	# (he is put where he is drawn once a frame: nothing is to draw him anywhere else)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not _set_down():
		queue_free()
		return
	var limbs: Array[Node3D] = []
	for i in LIMBS.size():
		var k: String = LIMBS[i]
		if _gone(k):
			limbs.append(null)
			for l: Array in _posed.get(k, {}).get("looks", []):
				(l[0] as Node).free()
			continue
		var b := Limb.new()
		b.name = k
		b.him = him
		b.which = i
		b.top_level = true
		b.transform = _posed[k]["xf"]
		add_child(b)
		for l: Array in _posed[k]["looks"]:
			var n: Node3D = l[0]
			n.transform = l[1]
			b.add_child(n)
			n.visible = true
			if n.has_meta(&"inside_key"):
				insides[String(n.get_meta(&"inside_key"))] = n
		bodies[k] = b
		limbs.append(b)
	if _far == null and not _hung.is_empty():
		_hang_up()
	for k: String in lost:
		if bodies.has(HANGS.get(k, "")):
			_stump(HANGS[k], _raw_end(k), 1.0)
	if not only.is_empty():
		_stump(only[0], Vector3.ZERO, 0.8)
	var off: Array[Transform3D] = []
	him.wear(limbs, _sk, _hang_on(_sk_map, PackedInt32Array(), off), off)
	if _far != null:
		var at: Array[Transform3D] = []
		_far._mi.top_level = true
		him.from_afar(_far._mi, _far._skel, _hang_on(_far_map, PackedInt32Array(), at), at)
	global_position = him.middle()
	him.draw(1.0)
	# (the rest of the pellets that killed him are still to come, this very tick)
	_cores_tick = -1

## Him, as `Fallen` is to have him, and everything that has just been done to him.
func _set_down() -> bool:
	him = ClassDB.instantiate(&"Fallen")
	if him == null or _posed.is_empty():
		return false
	var at: Array[Transform3D] = []
	var gone := PackedByteArray()
	for k in LIMBS:
		at.append(_posed[k]["xf"] if _posed.has(k) else Transform3D.IDENTITY)
		gone.append(1 if _gone(k) or not _posed.has(k) else 0)
	if not him.put_together(at, gone, _size, _girth(_built) if only.is_empty() else PackedFloat32Array(), _going, _tone):
		return false
	if _turning != Vector3.ZERO:
		him.sent(Vector3.ZERO, _turning)
	if _gust.size() == 3:
		var k: float = _thrown(_gust[2])
		him.gust(_gust[1], _gust[2], THROW * k, LIFT * k)
	if _blow.size() == 4:
		var on: String = _kept(_blow[0])
		var i: int = LIMBS.find(on)
		var where: Vector3 = _blow[1]
		if where == Vector3.INF:
			# (nothing to say where: the middle of it)
			where = (him.limb(i, 1.0) as Transform3D) * (Vector3(0, 0.25 if on in ["torso", "head"] else -0.2, 0) * _size)
		him.strike(i, where, _push(_blow[2], _blow[3], false), FIRM[on.get_slice("_", 0)])
	# (on his feet, his knees go from under him; lying down there is nothing for them to do)
	if not _knees.is_empty() and (_posed["torso"]["xf"] as Transform3D).basis.y.y > 0.5:
		for n: Array in _knees:
			if gone[n[0]] == 0:
				him.give(n[0], n[1])
	return true

## The raw end where something came off, on limb `k` at `at`: flesh, and the bone in it.
func _stump(k: String, at: Vector3, big: float) -> void:
	var b: Node3D = bodies[k]
	var up: Vector3 = Vector3.UP if at == Vector3.ZERO else at.normalized()
	var flesh := MeshKit.mi(Effects.unit_lump(), "Stump")
	flesh.material_override = Effects.bit_mat(Pilot.BLOOD)
	flesh.scale = Vector3(0.115, 0.085, 0.115) * big
	flesh.position = at
	b.add_child(flesh)
	var bone := MeshKit.mi(MeshKit.once(&"bone stub", func() -> Mesh:
		var st := MeshKit.begin()
		MeshKit.rod(st, Vector3.ZERO, Vector3(0.0, 0.065, 0.0), 0.017, 0.013, 7)
		return st.commit()), "Stump")
	bone.material_override = Effects.bit_mat(Pilot.BONE)
	bone.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), at)
	b.add_child(bone)

## What he was built as (`Pilot.far_key`), for what is the same for everybody built so.
var _built := ""

## How often he looks about for what is near, in seconds of the game's time.
const LOOKS := 0.066
var _look_t := 0.0

func _physics_process(delta: float) -> void:
	var _pf := Sim.prof_at()
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = LOOKS
		_look_about()
	Obstacles.tell()
	var was: Vector3 = global_position
	if not him.step(delta):
		set_physics_process(false)
	var at: Vector3 = him.middle()
	# through a window as well as against a wall
	if delta > 0.0 and was.distance_squared_to(at) > delta * delta * 6.0:
		Glass.hit(was, at + (at - was).normalized() * 0.5)
	global_position = at
	_laid = false
	Sim.prof_end(&"fx.fallen", _pf)

## What there is near him that is not in the ground or in `Obstacles`' boxes, which
## `Fallen` finds for itself: what pulls at him and how high the water is, stairs, decks,
## ships and whatever else is built and moves, vehicles, and who else is lying there.
func _look_about() -> void:
	var p: Vector3 = him.middle()
	him.is_where(Sim.gravity_at(p), Sim.sea_at(p.x, p.z), Sim.in_space_frame(p))
	var on: Array[Transform3D] = []
	var anchors := PackedVector3Array()
	for fid: int in Obstacles._frames_near(p, 3.0):
		on.append(Obstacles._frames[fid][0])
		anchors.append(Obstacles._frames[fid][2])
	him.by_frames(on, anchors)
	var lie: Array[Transform3D] = []
	var half := PackedVector3Array()
	var ids := PackedInt32Array()
	for f: Array in Obstacles.flights_near(p, 2.5):
		lie.append(f[0])
		half.append(f[1])
		ids.append(0x40000000 + int(f[2]))
	for i in Sim.decks.size():
		var d: Dictionary = Sim.decks[i]
		var h: Vector2 = d["half"]
		var o: Vector3 = d["origin"]
		var c: Vector2 = Sim.deck_local(d, p.x, p.z)
		if absf(c.x) < h.x + 2.5 and absf(c.y) < h.y + 2.5:
			lie.append(Transform3D(Basis(Vector3(d["cos"], 0.0, -float(d["sin"])), Vector3.UP, Vector3(d["sin"], 0.0, d["cos"])),
				Vector3(o.x, float(d["y"]) - Sim.planet_drop(p.x, p.z) - 0.5, o.z)))
			half.append(Vector3(h.x, 0.5, h.y))
			ids.append(0x50000000 + i)
	him.by_fixed(lie, half, ids)
	_vehicles(p)
	var them := Array([], TYPE_OBJECT, &"Fallen", null)
	for x: Variant in live:
		if is_instance_valid(x) and x != self and (x as Ragdoll).him != null \
				and (x as Ragdoll).global_position.distance_squared_to(p) < 6.0:
			them.append((x as Ragdoll).him)
	him.by_others(them)

## The vehicles near him, box by box (`Tank._body_shapes`). Whoever lies flat goes under
## one, between its wheels: only so much of it as is over that is anything to him.
func _vehicles(p: Vector3) -> void:
	var whole: Array[RigidBody3D] = []
	var on: Array[Node3D] = []
	var parts := PackedVector3Array()
	var ids := PackedInt32Array()
	Sim.hit_scan()
	for i in Sim.hit_nodes.size():
		var n: Variant = Sim.hit_nodes[i]
		if not is_instance_valid(n) or not n is Tank or Sim.hit_pos[i].distance_squared_to(p) > 144.0:
			continue
		var t: Tank = n
		# (one burnt out is a box in the world)
		if t._wreck_box >= 0 or t.hold != null:
			continue
		var id: int = 0x60000000 + (t.get_instance_id() & 0xFFFFF) * 16
		# (in the hull's own frame, which stands so far over the road)
		var clear: float = (0.30 if t.is_civil() else 0.42) - t.rest_height()
		for s: Array in t._body_shapes():
			var lo: Vector3 = s[0]
			var hi: Vector3 = s[1]
			var of: Node3D = t
			if s.size() > 2:
				of = s[2]
			else:
				lo.y = maxf(lo.y, clear)
			if hi.y - lo.y > 0.05:
				whole.append(t)
				on.append(of)
				parts.append((lo + hi) * 0.5)
				parts.append((hi - lo) * 0.5)
				ids.append(id)
				id += 1
	him.by_vehicles(whole, on, parts, ids)

## Something has been done with him: he is on his way again, and looks about him first.
func _stir() -> void:
	_laid = false
	_look_t = 0.0
	set_physics_process(true)

## Drawn where he will be until something is done with him.
var _laid := false
## Up to which of `Obstacles.edits` he has looked whether he still lies on something, and
## how many times the bridges had been cut.
var _seen := -1
var _cuts := 0

func _process(_delta: float) -> void:
	var upto: int = Obstacles.edit_base + Obstacles.edits.size()
	if _seen != upto or _cuts != Sim.roads.cut_gen:
		_look_under(upto)
	if sculpting():
		var made: Array = _sitting.take()
		if not made.is_empty():
			_put_on(made)
	if _far != null and _somebody_near():
		_come_near()
		_laid = false
	if not _laid:
		_laid = him.draw(Engine.get_physics_interpolation_fraction())

## Something has been knocked down or put up somewhere, or a bridge cut. If it was where
## he lies he is let go, and comes down on whatever is under him now: the dead of an
## upper storey hung in the air where its floor had been.
func _look_under(upto: int) -> void:
	var from: int = Obstacles.edits.size() if _seen < 0 else maxi(_seen - Obstacles.edit_base, 0)
	var let_go: bool = _seen >= 0 and _cuts != Sim.roads.cut_gen
	_seen = upto
	_cuts = Sim.roads.cut_gen
	if not let_go and is_physics_processing():
		return                        # (on his way he finds it out for himself)
	var p := Vector2(global_position.x, global_position.z)
	for i in range(from, Obstacles.edits.size()):
		if let_go:
			break
		let_go = (Obstacles.edits[i] as Rect2).grow(1.1).has_point(p)
	if let_go:
		him.wake()
		_stir()

## The ground under him has gone down (a crater: `Craters._settle`).
func ground_dropped(_drop: Callable) -> void:
	him.wake()
	_stir()

## Carried by a ship under way, lying on her deck.
func frame_shift(xf: Transform3D) -> void:
	him.carried(Transform3D.IDENTITY, xf)
	global_position = him.middle()
	_laid = false
	_look_t = 0.0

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
	_cores_tick = -1
	# whoever lay on him comes down
	if him != null:
		for x: Variant in live:
			if is_instance_valid(x) and (x as Ragdoll).him != null \
					and (x as Ragdoll).global_position.distance_squared_to(global_position) < 4.0:
				(x as Ragdoll).him.wake()
				(x as Ragdoll)._stir()

func _bleed() -> void:
	if him != null and only.is_empty() and (not _blow.is_empty() or not lost.is_empty()):
		Effects.blood_pool(get_parent(), global_position, 1.2)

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
	for r: Variant in live:
		if is_instance_valid(r) and (r as Ragdoll).him != null:
			_cores.append((r as Ragdoll).him.middle())
			_core_of.append(r)

## Where the trunks of them all are, this tick.
static func cores() -> PackedVector3Array:
	_look_where()
	return _cores

## The first limb of any body on the segment `from`-`to`: [t, body, limb]
## with t along the segment, or [] for none.
static func ray(from: Vector3, to: Vector3) -> Array:
	var best: Array = []
	_look_where()
	for i in Sim.native.within(_cores, PackedInt32Array(), 0, (from + to) * 0.5,
			from.distance_to(to) * 0.5 + 2.5, -1):
		if is_instance_valid(_core_of[i]):
			var met: Vector2 = (_core_of[i] as Ragdoll).him.met(from, to)
			if met.y >= 0.0 and (best.is_empty() or met.x < float(best[0])):
				best = [met.x, _core_of[i], LIMBS[int(met.y)]]
	return best

## How a round moves whoever it goes into, falling or lying: what it leaves in him, in
## newton seconds. A man of eighty kilos hardly feels a bullet's own weight, and in every
## film there is he is thrown by it; this is between the two, a rifle's as much as a good
## shove. Little of it goes upward -- a burst from below carried him off -- and one fired
## down into somebody lying on the road does not go into the road and nowhere else.
static func _push(dir: Vector3, dmg: float, lying: bool) -> Vector3:
	var way: Vector3 = dir.normalized()
	if way.y > 0.0:
		way.y *= 0.25
	elif lying and way.y < -0.3:
		way.y = 0.12
	if way.length_squared() < 1e-4:
		# (nothing to say which way: a little off true, so that he does not stand there
		# balanced on his own legs)
		return Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * 6.0
	return way.normalized() * 170.0 * (1.0 - exp(-dmg / 95.0))

## How much of it goes to all of him, by where it went in; the limb it went into has the
## rest to itself.
const FIRM := {"pelvis": 0.85, "torso": 0.80, "head": 0.40, "arm": 0.50, "fore": 0.30, "leg": 0.60, "shin": 0.40,
	"foot": 0.40}

## A round into limb `k` at `at`, going `dir`, `dmg` its weight.
func struck(k: String, at: Vector3, dir: Vector3, dmg: float) -> void:
	if not bodies.has(k):
		return
	var tall: Vector2 = him.stands()
	him.strike(LIMBS.find(k), at, _push(dir, dmg, tall.y - tall.x < 0.8), FIRM[k.get_slice("_", 0)])
	_stir()

## What goes off throws whoever lies near it away from it and up, metres a second close
## to; and the bigger it is the harder.
const THROW := 6.0
const LIFT := 2.0
static func _thrown(r: float) -> float:
	return clampf(sqrt(r / 8.5), 1.0, 1.8)

## The last thing that went off: [tick, where, how far it reaches].
static var _burst: Array = []

## The burst whoever is at `at` has just been caught in, or nothing. (In the last three
## quarters of a second: somebody else's machine takes a moment to say that he was.)
static func caught(at: Vector3) -> Array:
	if _burst.is_empty() or Engine.get_physics_frames() - int(_burst[0]) > 90 \
			or (_burst[1] as Vector3).distance_to(at) > float(_burst[2]) + 1.0:
		return []
	return _burst

## A blast at `pos`, `r` its reach: everybody lying inside it thrown by it. What stands
## between takes most of it.
static func blast(pos: Vector3, r: float) -> void:
	_burst = [Engine.get_physics_frames(), pos, r]
	for x: Variant in live:
		if not is_instance_valid(x) or (x as Ragdoll).him == null:
			continue
		var rd: Ragdoll = x
		var mid: Vector3 = rd.him.middle()
		if mid.distance_to(pos) > r + 1.0:
			continue
		var k: float = _thrown(r)
		if Obstacles.segment(pos + Vector3(0.0, 0.4, 0.0), mid + Vector3(0.0, 0.15, 0.0)) < 1.0:
			k *= 0.25
		if rd.him.gust(pos, r, THROW * k, LIFT * k):
			rd._stir()

## `t` is on its way among them, `span` from its middle to either end: whoever lies where
## it is going is woken, to be pushed along by it.
static func driven_into(t: Tank, span: float) -> void:
	for x: Variant in live:
		if not is_instance_valid(x) or (x as Ragdoll).is_physics_processing():
			continue
		var rd: Ragdoll = x
		if rd.global_position.distance_squared_to(t.global_position) > (span + 2.5) * (span + 2.5):
			continue
		var p: Vector3 = t.to_local(rd.global_position)
		if absf(p.x) < 2.8 and absf(p.z) < span + 1.2:
			rd.him.wake()
			rd._stir()
