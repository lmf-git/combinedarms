class_name AirDefence
extends RefCounted
## How far everything that shoots at aircraft can reach, in one place, for the
## circles drawn on the radar, the minimap and the map. The numbers are the
## ones each of them goes by when it decides to fire, against the aircraft
## asking: a battery does not hold a B-2 as far out as it holds an airliner.

## A ring is drawn for a radar only where it sees well past what it can shoot.
const RADAR_MARGIN := 1.05

## `n`'s reach against `who` (null: an ordinary target), metres: x what it can
## hit, y how far its radar sees. Zero for anything that is not air defence.
static func reach_of(n: Node3D, who: Node3D) -> Vector2:
	if n is GroundTarget:
		match (n as GroundTarget).kind:
			"sam":
				var r: float = Sim.radar_reach(GroundTarget.SAM_REACH, who)
				return Vector2(r, r)
			"manpads":
				return Vector2(Sim.ir_reach(GroundTarget.MANPADS_REACH, who), 0.0)
		return Vector2.ZERO
	if n is Tank:
		var t := n as Tank
		if not t.is_air_defence():
			return Vector2.ZERO
		var kd: Dictionary = VehicleSpec.KINDS[t.kind]
		var hit: float = float(kd.get("reach", 0.0))
		if t.vclass() == "sam":
			# as `TankLaunchers.fire_sam` has it: what the round can fly, and no
			# further than its radar can hold this target
			var ws: Dictionary = WeaponSpec.get_spec(String(kd.get("missile", "sam_med")))
			hit = minf(hit, float(ws.get("range", hit)))
			if String(ws.get("kind", "")) == "radar":
				hit = Sim.radar_reach(hit, who)
		elif t.sam_left > 0:
			hit = maxf(hit, minf(float(kd.get("sam_reach", 0.0)),
				float(WeaponSpec.get_spec(String(kd.get("sam_missile", "manpads"))).get("range", 5000.0))))
		return Vector2(hit, t.radar_range())
	if n is Ship:
		var kd2: Dictionary = Ship.KINDS[(n as Ship).kind]
		if int(kd2.get("vls", 0)) > 0 and String(kd2.get("class", "")) == "warship":
			return Vector2(Ship.AIR_ENGAGE, 0.0)
	return Vector2.ZERO

## Every live one within `within` metres of `who`, its envelope included, the
## nearest envelope first: [{n, at, hit, radar, hostile, name}].
static func around(who: Node3D, team: int, within: float) -> Array:
	var out: Array = []
	var tree := who.get_tree()
	for grp in ["ground_targets", "vehicles", "ships"]:
		for v in tree.get_nodes_in_group(grp):
			var n := v as Node3D
			if n == null or n == who or (n.has_method("is_alive") and not n.is_alive()):
				continue
			var r := reach_of(n, who if who is Aircraft else null)
			if r.x <= 0.0:
				continue
			var d: float = who.global_position.distance_to(n.global_position) - maxf(r.x, r.y)
			if d > within:
				continue
			out.append({"n": n, "at": n.global_position, "hit": r.x, "radar": r.y,
				"hostile": int(n.get("team")) != team, "name": label(n), "near": d})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["near"]) < float(b["near"]))
	return out

static func label(n: Node3D) -> String:
	if n is GroundTarget:
		return "MANPADS" if (n as GroundTarget).kind == "manpads" else "SAM"
	return String(n.call("display_name")).to_upper() if n.has_method("display_name") else String(n.name)

## A reach as it is at `up` metres above or below the thing: the circle to stay
## out of at the height you are flying, not the one on the ground. 0 if the
## whole of it is under you.
static func at_height(reach: float, up: float) -> float:
	return sqrt(maxf(reach * reach - up * up, 0.0))
