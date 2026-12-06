class_name CarArms
extends Node3D
## A man's two arms in a car seat, always: shoulder to elbow to hand, worked
## out each frame (two bones each) to wherever his hands are meant to be. Sat,
## that is the wheel and the gear lever (`CarCockpit.hand_targets`) or his
## lap; shooting, it is the grip and the fore-end of the weapon he has out --
## through the windscreen, or leaning out of the window with it. One rig and
## different targets, blended, not a sat figure swapped for a shooting one.
##
## Hung off the car (`CarGuns`), in the car's frame, so it is drawn from his
## own seat when his figure is not: the player sees his hands on the wheel and
## his weapon coming up from the inside.

## Upper arm and forearm, at the figure's own scale.
const UPPER := 0.29
const FORE := 0.28
const SHOULDER := Vector3(0.20, 0.47, 0.06)
const ARM_R := 0.048
## How far a shoulder comes forward for a reach.
const PROTRACT := 0.16

var weapon: Node3D = null
var muzzle: Node3D = null
var gun: Dictionary = {}
var _bones: Array = []       # [upper, fore, hand] a side, left then right
var kick := 0.0
var _sleeve: Material
var _glove: Material

func setup(sleeve: Material, glove: Material) -> void:
	name = "CarArms"
	_sleeve = sleeve
	_glove = glove
	for side in [-1.0, 1.0]:
		var set_b: Array = []
		for k in 2:
			var cm := CylinderMesh.new()
			cm.top_radius = ARM_R * (0.82 if k == 1 else 1.0)
			cm.bottom_radius = ARM_R * (0.75 if k == 1 else 0.88)
			cm.height = 1.0
			cm.radial_segments = 8
			cm.rings = 1
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.material_override = sleeve
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			set_b.append(mi)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.075, 0.05, 0.10)
		var h := MeshInstance3D.new()
		h.mesh = bm
		h.material_override = glove
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(h)
		set_b.append(h)
		_bones.append(set_b)

## The weapon he has out, built once for each kind.
func hold(g: Dictionary) -> void:
	if weapon != null and String(gun.get("id", "")) == String(g.get("id", "")) \
			and gun.get("name", "") == g.get("name", ""):
		return
	if weapon != null:
		weapon.queue_free()
	gun = g
	weapon = Firearm.build(g)
	weapon.name = "Weapon"
	add_child(weapon)
	muzzle = weapon.get_node_or_null("Muzzle") as Node3D
	for c in weapon.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weapon.visible = false

func one_handed() -> bool:
	return bool(gun.get("hand", false))

## Where a hand goes on the weapon at `gun_xf` (the car's frame): the grip
## (`trigger`) or the other one -- the fore-end, or cupped round the first
## on a pistol.
func grip_at(gun_xf: Transform3D, trigger: bool, side: float) -> Vector3:
	if trigger:
		return gun_xf * Firearm.GRIP_R
	if not one_handed():
		return gun_xf * Vector3(gun.get("grip_l", Vector3(0.0, -0.05, -0.22)))
	return gun_xf * (Firearm.GRIP_R + Vector3(0.035 * side, -0.01, 0.01))

## Each frame: shoulders from `fig` (his figure, a child of the car, drawn or
## not) -- or `shoulders` [left, right], from his eyes in first person --
## hands to `hands` [left, right] in the car's frame, and the weapon at
## `gun_xf` if `weapon_up`.
func pose(fig: Node3D, hands: Array, gun_xf: Transform3D, weapon_up: bool,
		shoulders: Array = []) -> void:
	if weapon != null:
		weapon.visible = weapon_up
		if weapon_up:
			var g_xf: Transform3D = gun_xf
			if kick > 0.0:
				# the round going off: back and up, and down again
				g_xf.origin += g_xf.basis * Vector3(0.0, 0.015, 0.06) * kick
				g_xf.basis = g_xf.basis * Basis(Vector3.RIGHT, 0.25 * kick)
			weapon.transform = g_xf
	# from his shoulders where his upper body is, leaning or not
	var fx: Transform3D = fig.transform * (fig.get_meta("upper", Transform3D.IDENTITY) as Transform3D)
	var sc: float = fx.basis.get_scale().x
	for k in 2:
		var side: float = -1.0 if k == 0 else 1.0
		var sh: Vector3 = shoulders[k] if shoulders.size() == 2 \
			else fx * Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z)
		_arm(_bones[k], sh, hands[k], side, fx.basis, sc)

## One arm from shoulder `s` to hand `h`: the elbow out to his side and down,
## as an arm bends.
func _arm(b: Array, s: Vector3, h: Vector3, side: float, fb: Basis, sc: float) -> void:
	var l1: float = UPPER * sc
	var l2: float = FORE * sc
	# out of reach: the shoulder comes forward to it, as a man leans in to a
	# wheel set a little far from his seat
	var gap: float = s.distance_to(h) - (l1 + l2) * 0.97
	if gap > 0.0:
		s += (h - s).normalized() * minf(gap, PROTRACT * sc)
	var to: Vector3 = h - s
	var d: float = clampf(to.length(), 0.05, (l1 + l2) * 0.999)
	var dir: Vector3 = to.normalized() if to.length() > 1e-4 else Vector3.DOWN
	# as far as the arm reaches, if the hold is further
	h = s + dir * d
	var a: float = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var hh: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
	var pole: Vector3 = (fb.orthonormalized() * Vector3(side * 0.6, -1.0, 0.2)).normalized()
	pole = pole - dir * pole.dot(dir)
	if pole.length() < 1e-3:
		pole = Vector3.DOWN
	pole = pole.normalized()
	var elbow: Vector3 = s + dir * a + pole * hh
	_bone(b[0] as MeshInstance3D, s, elbow)
	_bone(b[1] as MeshInstance3D, elbow, h)
	var fwd: Vector3 = (h - elbow).normalized()
	(b[2] as MeshInstance3D).transform = Transform3D(_along(fwd, false), h + fwd * 0.03)

func _bone(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var v: Vector3 = b - a
	var l: float = maxf(v.length(), 0.01)
	mi.transform = Transform3D(_along(v / l, true).scaled_local(Vector3(1.0, l, 1.0)), (a + b) * 0.5)

## A basis with its y (a bone) or its z (a hand) along `d`.
func _along(d: Vector3, bone: bool) -> Basis:
	var ref: Vector3 = Vector3.FORWARD if absf(d.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var x: Vector3 = ref.cross(d).normalized()
	if bone:
		return Basis(x, d, x.cross(d).normalized())
	return Basis(x, d.cross(x).normalized(), d)

func _process(delta: float) -> void:
	kick = move_toward(kick, 0.0, delta * 7.0)

## Where its rounds come out, in the world, while it is out.
func muzzle_world() -> Vector3:
	if weapon != null and weapon.visible and visible and muzzle != null:
		return muzzle.global_position
	return Vector3.INF
