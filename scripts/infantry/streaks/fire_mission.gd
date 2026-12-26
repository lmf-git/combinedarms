class_name FireMission
extends CalledIn
## The FIRE MISSION when it is one of the men who has sent for it: a launcher out of town, behind
## his own end of it, that is laid on the mark and lets go -- a real one, so its rounds take as
## long to come as they take and come from where it is. The player's is
## `StreetFight.cqb_fire_mission`, and is laid and fired the same way (`lay_and_fire`).

const BACK := 2700.0
const ASIDE := 350.0
## Time enough to raise it and lay it, and from the first round for all of them to land.
const LASTS := 45.0
const RIPPLE := 22.0

var mark := Vector3.ZERO
var tel: Tank = null:
	get:
		return tel if is_instance_valid(tel) else null
var _left := LASTS
var _fired := false

func _ready() -> void:
	var back: float = 1.0 if NetLink.local_team(team) == 0 else -1.0
	# on dry land, if there is any about there
	var at := Vector3(mark.x + ASIDE, 0.0, mark.z + BACK * back)
	for k in 9:
		var x: float = mark.x + ASIDE + 450.0 * ceilf(k * 0.5) * (1.0 if k % 2 == 1 else -1.0)
		if Sim.height_at(x, at.z) > Sim.sea_at(x, at.z) + 2.0:
			at.x = x
			break
	tel = arena.world._spawn_tank(at, 0.0 if back > 0.0 else PI, team,
		"m270" if Killstreaks._western(team) else "tel_kalibr")
	tel.name = "Fire support"
	tel.set_meta("streak", "missile")
	tel.set_meta(&"streak_by", owner_node)
	tel.map_target = mark
	# what it fires is seen on every screen
	if Sim.net != null:
		Sim.net.launches.watch(tel)

func _physics_process(delta: float) -> void:
	_left -= delta
	if tel == null or _left <= 0.0:
		if tel != null:
			tel.queue_free()
		queue_free()
	elif FireMission.lay_and_fire(tel, get_tree().current_scene) and not _fired:
		_fired = true
		_left = minf(_left, RIPPLE)

## Nobody is sitting in it to lay the tubes, so the mission does: the bearing to its mark
## (`Tank.map_target`) and the elevation that carries that far. True as each round goes.
static func lay_and_fire(t: Tank, world: Node) -> bool:
	if t.vclass() != "tel" and t.map_target != Vector3.INF:
		var mk: Vector3 = t.map_target
		t.turret_yaw = atan2(mk.x - t.global_position.x, -(mk.z - t.global_position.z))
		var sol: Dictionary = t.fire_solution(mk, float(VehicleSpec.KINDS[t.kind]["muzzle"]))
		if not sol.is_empty():
			t.turret_pitch = float(sol["elev"])
			t.turret_yaw = float(sol.get("yaw", t.turret_yaw))
	return t.lay_error() < 0.04 and t.fire_main(world)
