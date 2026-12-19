class_name GoodShot
extends RefCounted
## Is a round he has just fired worth watching? Flown ahead once, as it leaves
## the muzzle, the same way it will fly (`Ballistics.step`), against every
## enemy who is anywhere near its line -- each stepped along at the speed he is
## walking -- until it meets one, the ground or something built.
##
## Worth it is a headshot, a hit further out than `long_m`, or, with `kills`,
## any hit that will put him down. The answer is what to call it on the screen,
## or "" for an ordinary round. It is a forecast: a man who stops or turns can
## still be missed, and then the camera has watched a near thing.

const STEP := 1.0 / 120.0
const MAX_T := 3.0

static func judge(t: Tracer, kills: bool, long_m: float) -> String:
	if not is_instance_valid(t) or not t.is_inside_tree():
		return ""
	var p0: Vector3 = t.global_position
	var v: Vector3 = t.vel
	var spd: float = v.length()
	if spd < 1.0:
		return ""
	var dir: Vector3 = v / spd
	# only those close enough to the line to be in it, with room for the drop
	var men: Array = []
	for n in t.get_tree().get_nodes_in_group("infantry"):
		if not is_instance_valid(n) or n == t.shooter or not (n is Node3D):
			continue
		if "team" in n and int(n.get("team")) == t.team:
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var c: Vector3 = (n as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
		var along: float = (c - p0).dot(dir)
		if along < 0.0 or along > spd * MAX_T:
			continue
		if ((c - p0) - dir * along).length() > 2.5 + along * along * 2e-5:
			continue
		men.append(n)
	if men.is_empty():
		return ""
	var p := p0
	var flown := 0.0
	var tt := 0.0
	var life: float = minf(t.life, MAX_T)
	while tt < life:
		var nv: Vector3 = Ballistics.step(p, v, t.drag, STEP, flown)
		var q: Vector3 = p + (v + nv) * 0.5 * STEP
		tt += STEP
		if q.y < Sim.height_under(q.x, q.y, q.z):
			return ""
		var best: Node3D = null
		var best_k := 0.0
		var best_at := 2.0
		for n in men:
			var feet: Vector3 = (n as Node3D).global_position
			if "vel" in n:
				feet += (n.get("vel") as Vector3) * tt
			var crouched: bool = bool(n.get("crouching")) if "crouching" in n else false
			var r: Vector2 = Firearm.body_hit(feet, crouched, p, q)
			if r.x > 0.0 and r.y < best_at:
				best = n
				best_k = r.x
				best_at = r.y
		if best != null:
			var hit: Vector3 = p.lerp(q, best_at)
			if Obstacles.segment(p0, hit) < 1.0:
				return ""
			var dist: float = p0.distance_to(hit)
			var head: bool = best_k > 2.0
			var tags: Array = []
			if head:
				tags.append("HEADSHOT")
			if dist >= long_m:
				tags.append("LONG SHOT")
			if kills and tags.is_empty() and _kills(best, t.dmg * best_k):
				tags.append("KILL")
			if tags.is_empty():
				return ""
			return "%s  %d m" % [" + ".join(tags), int(dist)]
		flown += p.distance_to(q)
		p = q
		v = nv
	return ""

## Will this much put him down, through his armour as `Soldier.take_hit` takes it?
static func _kills(n: Node, amount: float) -> bool:
	if not ("health" in n):
		return false
	var armour: float = float(n.get("armour")) if "armour" in n else 0.0
	amount -= minf(amount * 0.5, armour)
	return amount >= float(n.get("health"))
