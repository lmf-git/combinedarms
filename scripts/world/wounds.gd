class_name Wounds
extends RefCounted
## What rounds and blasts leave on a body. Every round that finds him leaves
## a mark where it went in -- small and dark for a pistol or a rifle, wider
## for anything heavy -- and, if it went on through him, a bigger, ragged one
## where it came out. Heavy rounds, a shotgun up close and blasts do more:
## they take flesh away (`Pilot.holes`), carved out of his sculpted body
## (`BodySculpt`) with the red of what is under it on the walls.
##
## The marks are decals on the joint they are on, so they move with him and
## go with him into the ragdoll; a few on each man and a few hundred in all,
## the oldest going first, and none drawn further off than they can be seen.

const EACH := 16
const ALL := 240
const FADE_FROM := 18.0

static var _all: Array = []
static var _tex: Dictionary = {}

## Which joint of `fig` a part (`Pilot.last_part`) is, and its bone's name.
static func joint_of(fig: Pilot, part: String) -> Array:
	match part:
		"head":
			return [fig.head, "head"]
		"torso":
			return [fig.torso, "torso"]
		"hips":
			return [fig.hips, "hips"]
		"arm_l":
			return [fig.arm_l, "arm_l"]
		"arm_r":
			return [fig.arm_r, "arm_r"]
		"fore_l":
			return [fig.fore_l, "fore_l"]
		"fore_r":
			return [fig.fore_r, "fore_r"]
		"thigh_l":
			return [fig.leg_l, "leg_l"]
		"thigh_r":
			return [fig.leg_r, "leg_r"]
		"shin_l":
			return [fig.shin_l, "shin_l"]
		"shin_r":
			return [fig.shin_r, "shin_r"]
	return [fig.torso, "torso"]

## A round into `fig` at `at` going `dir`: `power` its damage, `pellet` a
## shotgun's, `through` if it went on out of him, `near` how close it was
## fired from (metres).
static func shot(fig: Pilot, at: Vector3, dir: Vector3, power: float, pellet: bool, through: bool, near: float,
		ball := 0.0) -> void:
	if not is_instance_valid(fig) or fig.last_part == "":
		return
	var jb: Array = joint_of(fig, fig.last_part)
	var j: Node3D = jb[0]
	if not is_instance_valid(j):
		return
	# where it met his surface (`Pilot.bullet_hit`), not the point on the
	# middle of the part it passed nearest -- carved from there the hole ran
	# on inside him from his middle, and the skin over it was never broken
	var entry: Vector3 = fig.last_entry
	if entry != Vector3.ZERO and entry.distance_to(at) < 0.4:
		at = entry
	shot_on(fig, j, j.global_transform, String(jb[1]), fig.last_part, at, dir, power, pellet, through, near,
		fig.global_basis.get_scale().y, ball)

## The same, on anything that keeps `marks` and `holes` and can be sculpted
## again and opened up (`Pilot`, `Ragdoll`): the round into part `part`
## (`Pilot.last_part`), on node `j` whose frame as a joint is `jxf`, the bone
## `bone`; `sc` how big he is drawn.
static func shot_on(who: Object, j: Node3D, jxf: Transform3D, bone: String, part: String, at: Vector3, dir: Vector3,
		power: float, pellet: bool, through: bool, near: float, sc: float, ball := 0.0) -> void:
	var d: Vector3 = dir.normalized()
	var depth: float = 0.16 if part == "head" else (0.24 if part in ["torso", "hips"] else 0.11)
	var exit_at: Vector3 = at + d * depth * sc
	if pellet:
		_pellet(who, j, jxf, bone, at, d, near, ball if ball > 0.0 else 0.0084)
		return
	var heavy: float = clampf((power - 34.0) / 100.0, 0.0, 1.0)
	# and past a rifle's, on up to a .50's (240, and heavy: 600): the scale
	# stopped at a battle rifle's, and a .50 left the hole a 7.62 did
	var big: float = clampf((power - 150.0) / 400.0, 0.0, 1.0)
	mark(who, j, at, d, lerpf(0.032, 0.07, heavy) + big * 0.05, "entry")
	if through:
		mark(who, j, exit_at, -d, lerpf(0.06, 0.16, heavy) + big * 0.14, "exit")
	# A rifle round leaves a hole: small going in, bigger coming out; a heavy
	# one a great deal bigger, and a .50 a crater you could put a fist in,
	# right through the part. A pistol's, a hole too small to sculpt.
	if power >= 20.0:
		var r: float = lerpf(0.0055, 0.034, heavy)
		add_hole(who, jxf, bone, at, d, r * 0.5 + big * 0.022, depth * (0.5 + big * 0.4))
		if through:
			add_hole(who, jxf, bone, exit_at - d * depth * 0.45, d, r * (1.0 if heavy > 0.0 else 1.5) + big * 0.05,
				depth * (0.6 + big * 0.5))

## How close together, and how soon after one another (physics frames: a
## shell's balls are all fired in one, and land within a frame or two), the
## balls of one shot are to be one wound. Not milliseconds: carving him again
## for the first ball can take longer than a frame's worth.
const CHARGE_GAP := 0.05
const CHARGE_MS := 3

## A ball of shot, `ball` across, into him, fired from `near` metres. Each
## ball its own small wound, where the pattern put it -- but the balls of one
## shell that land together, close up before the pattern has opened, are one
## wound: the hole they make grows with each, a fist-sized crater from a
## charge of buckshot at a metre, a ragged one from birdshot. Birdshot at a
## range peppers him: one spread of little marks for the whole pattern, not a
## mark a ball. A ball too small to carve leaves only its mark.
static func _pellet(who: Object, j: Node3D, jxf: Transform3D, bone: String, at: Vector3, d: Vector3, near: float,
		ball: float) -> void:
	var now: int = Engine.get_physics_frames()
	var holes: Array = who.get("holes")
	var small: bool = ball < 0.004
	# the mark: a ball's own -- or, for birdshot, one peppering for all the
	# balls of a shot on one part of him
	var peppered: Dictionary = who.get_meta(&"pellet_marks", {})
	var jn: String = String(j.name) if is_instance_valid(j) else ""
	if small:
		if now - int(peppered.get(jn, -100000)) >= CHARGE_MS:
			mark(who, j, at, d, clampf(near * 0.035, 0.05, 0.30), "pepper")
			peppered[jn] = now
			who.set_meta(&"pellet_marks", peppered)
	else:
		# a charge close up is one wound: one mark, grown
		var cm: Array = who.get_meta(&"pellet_mark", [])
		if cm.is_empty() or now - int(cm[0]) >= CHARGE_MS or (cm[1] as Vector3).distance_to(at) > CHARGE_GAP * 2.0:
			mark(who, j, at, d, ball * 2.6, "entry")
			who.set_meta(&"pellet_mark", [now, at])
	# the hole: grown into one of this charge's if this ball landed in it
	var r_ball: float = ball * 1.2
	var depth: float = 0.03 + 0.09 * clampf(ball / 0.0084, 0.0, 1.0)
	var charge: Array = who.get_meta(&"pellet_charge", [])
	if charge.is_empty() or now - int(charge[0]) >= CHARGE_MS:
		charge = [now]
		who.set_meta(&"pellet_charge", charge)
	# up close the charge has hardly opened, whatever the gun's pattern says:
	# within three metres the balls of it are the one wound
	var gap: float = CHARGE_GAP + 0.07 * clampf((3.0 - near) / 2.0, 0.0, 1.0)
	for ci in range(1, charge.size()):
		var hi: int = (charge[ci] as Array)[0]
		if hi >= holes.size():
			continue
		var h: Array = holes[hi]
		if ((charge[ci] as Array)[1] as Vector3).distance_to(at) < gap + float(h[3]):
			# by area, and a little more: balls together tear more than apart
			h[3] = minf(sqrt(float(h[3]) * float(h[3]) + r_ball * r_ball * 1.6), 0.09)
			h[4] = maxf(float(h[4]), depth + 0.10)
			who.call(&"resculpt")
			return
	if r_ball < 0.004 and near > 2.0:
		return
	var n0: int = holes.size()
	add_hole(who, jxf, bone, at, d, maxf(r_ball, 0.004), depth)
	if holes.size() > n0:
		charge.append([n0, at])

## A blast at `from` that reached him, `k` 1 on top of it: scorched and torn
## on the side toward it, and close up, flesh taken away.
static func blast(fig: Pilot, from: Vector3, k: float) -> void:
	if not is_instance_valid(fig) or not is_instance_valid(fig.torso):
		return
	# the side of him toward it: the trunk, or the legs if it was low
	var low: bool = from.y < fig.hips.global_position.y
	var j: Node3D = fig.leg_l if low else fig.torso
	var bone: String = "leg_l" if low else "torso"
	if low and from.distance_to(fig.leg_r.global_position) < from.distance_to(fig.leg_l.global_position):
		j = fig.leg_r
		bone = "leg_r"
	var c: Vector3 = j.global_position + j.global_basis.y.normalized() * (-0.2 if low else 0.25)
	var d: Vector3 = (c - from).normalized()
	var at: Vector3 = c - d * (0.12 if not low else 0.07)
	mark(fig, j, at, d, lerpf(0.18, 0.4, k), "blast")
	if k > 0.45:
		add_hole(fig, j.global_transform, bone, at, d, lerpf(0.03, 0.085, k), lerpf(0.05, 0.12, k))

## A hole in `who` (`Pilot` or `Ragdoll`), in the bone `bone` whose joint's
## frame is `jxf` (world).
static func add_hole(who: Object, jxf: Transform3D, bone: String, at: Vector3, d: Vector3, r: float, depth: float) -> void:
	var holes: Array = who.get("holes")
	# from a little outside where the round met him, on in along its line: the
	# hit is asked of a rounder shape than he is drawn
	depth += 0.10
	var inv: Transform3D = jxf.affine_inverse()
	var lc: Vector3 = inv * (at - d * 0.02)
	var ld: Vector3 = (inv.basis * d).normalized()
	if holes.size() >= 20:
		# No more holes to carve: the nearest on this part grows instead. Two
		# shells of buckshot used to fill him, and every round after that,
		# a .50's too, went in and left nothing.
		var best: int = -1
		var best_d := INF
		for i in holes.size():
			var h: Array = holes[i]
			if String(h[0]) == bone and (h[1] as Vector3).distance_to(lc) < best_d:
				best_d = (h[1] as Vector3).distance_to(lc)
				best = i
		if best < 0:
			return
		var hb: Array = holes[best]
		hb[3] = minf(sqrt(float(hb[3]) * float(hb[3]) + r * r), 0.09)
		hb[4] = maxf(float(hb[4]), depth)
		who.call(&"resculpt")
		return
	holes.append([bone, lc, ld, r, depth])
	who.call(&"resculpt")
	# opened up: what is inside him is there to be seen
	who.call(&"open_up")

## A mark on `fig`, on joint `j`, at `at` facing back along `d`: "entry",
## "exit" or "blast", `size` across.
static func mark(who: Object, j: Node3D, at: Vector3, d: Vector3, size: float, kind: String) -> void:
	# deep enough to reach his skin from where the round was taken to meet him
	# (the hit is asked of a rounder shape than he is drawn), and only on what
	# faces it: not through to his back
	var dc := put(who, j, texture(kind, randi() % 3), Vector3(size, 0.36 if kind != "blast" else 0.5, size))
	# projected along the round's way into him: its -Y down the line
	var y: Vector3 = -d
	var x: Vector3 = y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y).normalized()
	var b := Basis(x, y, z).rotated(y, randf() * TAU)
	dc.global_transform = Transform3D(b, at + d * 0.10)

## A picture of a wound, `size` of it, on joint or limb `j` of `who`; and the
## oldest there is gone, if there are more than enough.
static func put(who: Object, j: Node3D, tex: Texture2D, size: Vector3) -> Decal:
	var marks: Array = who.get("marks")
	var dc := Decal.new()
	dc.name = "Wound"
	dc.texture_albedo = tex
	dc.size = size
	dc.upper_fade = 0.1
	dc.lower_fade = 0.1
	dc.normal_fade = 0.55
	dc.distance_fade_enabled = true
	dc.distance_fade_begin = FADE_FROM
	dc.distance_fade_length = 8.0
	dc.albedo_mix = 1.0
	j.add_child(dc)
	marks.append(dc)
	_all.append(dc)
	while marks.size() > EACH:
		var o: Variant = marks.pop_front()
		if is_instance_valid(o):
			(o as Node).queue_free()
	while _all.size() > ALL:
		var o2: Variant = _all.pop_front()
		if is_instance_valid(o2):
			(o2 as Node).queue_free()
	return dc

## The picture of a wound, made once: dark at the hole, wet red round it, a
## bruise past that; an exit torn and spattered; a blast black and red.
static func texture(kind: String, v: int) -> ImageTexture:
	var key := "%s%d" % [kind, v]
	if _tex.has(key):
		return _tex[key]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.09
	var spots: Array = []
	if kind == "pepper":
		# a pattern of shot: little dark holes, each with its ring of red,
		# thicker toward the middle
		for i in 40:
			var a: float = rng.randf() * TAU
			var rr: float = sqrt(rng.randf()) * 0.85
			spots.append([Vector2(cos(a), sin(a)) * rr, rng.randf_range(0.025, 0.045)])
	for i in (4 if kind == "entry" else (0 if kind == "pepper" else 14)):
		spots.append([Vector2(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.9, 0.9)), rng.randf_range(0.03, 0.12)])
	for y in n:
		for x in n:
			var p := Vector2((x + 0.5) / n * 2.0 - 1.0, (y + 0.5) / n * 2.0 - 1.0)
			var r: float = p.length() + noise.get_noise_2d(x, y) * (0.12 if kind == "entry" else 0.35)
			var col := Color(0, 0, 0, 0)
			match kind:
				"entry":
					if r < 0.16:
						col = Color(0.05, 0.0, 0.0, 1.0)
					elif r < 0.42:
						col = Color(0.32, 0.02, 0.02, 0.95)
					elif r < 0.75:
						col = Color(0.30, 0.06, 0.09, (0.75 - r) / 0.33 * 0.6)
				"pepper":
					pass
				"exit":
					if r < 0.30:
						col = Color(0.12, 0.0, 0.0, 1.0)
					elif r < 0.62:
						col = Color(0.42, 0.03, 0.03, 0.95)
					elif r < 0.95:
						col = Color(0.36, 0.03, 0.03, (0.95 - r) / 0.33 * 0.8)
				_:
					if r < 0.35:
						col = Color(0.18, 0.02, 0.02, 1.0)
					elif r < 0.85:
						col = Color(0.06, 0.05, 0.04, (0.85 - r) / 0.5 * 0.9).lerp(Color(0.35, 0.03, 0.03, 0.8),
							clampf(noise.get_noise_2d(x * 2.0, y * 2.0) + 0.3, 0.0, 1.0))
			for sp in spots:
				var sd: float = p.distance_to(sp[0])
				if kind == "pepper":
					if sd < float(sp[1]) * 0.5:
						col = Color(0.06, 0.0, 0.0, 1.0)
					elif sd < float(sp[1]) and col.a < 0.9:
						col = Color(0.36, 0.03, 0.03, 0.85)
				elif sd < float(sp[1]):
					col = Color(0.30, 0.02, 0.02, 0.9)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t
