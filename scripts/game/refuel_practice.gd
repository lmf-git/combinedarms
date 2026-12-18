class_name RefuelPractice
extends Node
## AIR REFUEL: a tanker on its racetrack and you a mile and a half behind it,
## the tanks a third full. Fly it in by hand if you like (`AirRefuel.receive`);
## come within ASSIST of its tail, a little faster than it at most, and the
## refuelling autopilot takes over and plugs you in. Full, it backs you off and
## hands back; go out past RESET and the tanks are drained for another go.

const BEHIND := 1500.0           # where you start, astern of it
const ASSIST := 350.0            # this close behind it, the autopilot has it
const ASSIST_DV := 40.0          # and closing no faster than this, m/s
const RESET := 1500.0
const START_FUEL := 0.35

var world: World = null
var _armed := true               # cleared when the assist takes it, set again out past RESET
var _full := false

func begin(w: World) -> void:
	world = w
	place(world.player)
	Sim.report("AIR REFUEL — the tanker is ahead. Close on its tail and the autopilot plugs you in.",
		Sim.Ev.INFO)
	Sim.report("Or fly it in yourself: stay under the boom or behind the basket, slow and steady.",
		Sim.Ev.INFO)

## You behind it, at its height and a touch quicker, and a tanker if there is none.
func place(p: Aircraft) -> void:
	if not is_instance_valid(p):
		return
	var yaw := deg_to_rad(-4.0)
	var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var t: Aircraft = p.refuel.nearest_tanker()
	var at := Vector3(-600.0, AirRefuel.TANKER_ALT - 60.0, 7000.0)
	if t != null:
		# a respawn: in behind the one already up
		var tv := AirRefuel.velocity_of(t)
		dir = Vector3(tv.x, 0.0, tv.z).normalized()
		yaw = atan2(-dir.x, -dir.z)
		at = t.global_position - dir * BEHIND + Vector3(0, -60.0, 0)
	p.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	p.linear_velocity = dir * world._entry_speed(AirRefuel.TANKER_SPEED + 15.0)
	p.gear_down = false
	p.gear_anim = 0.0
	p.throttle = 0.55
	p.power = 0.55
	p.fuel = float(p.spec["fuel"]) * START_FUEL
	p._refresh_mass()
	world._reset_interp(p)
	_armed = true
	_full = false
	if t == null:
		# it goes up clear of the hills, which may be above where you were put
		t = world.missions.call_tanker(p, BEHIND)
		if t != null and t.global_position.y - 60.0 > p.global_position.y:
			p.global_position.y = t.global_position.y - 60.0
			world._reset_interp(p)

func _physics_process(_delta: float) -> void:
	var p: Aircraft = world.player if world != null else null
	if not is_instance_valid(p) or not p.alive or world.on_foot or not p.refuel.can_receive():
		return
	var t: Aircraft = p.refuel.nearest_tanker()
	if t == null:
		return
	var rel: Vector3 = t.global_transform.affine_inverse() * p.global_position
	var dist: float = rel.length()
	var cap: float = float(p.spec["fuel"])
	if p.fuel >= cap - 0.5:
		_full = true
	if dist > RESET:
		if _full:
			p.fuel = cap * START_FUEL
			p._refresh_mass()
			Sim.report("tanks drained — back in for another go", Sim.Ev.INFO)
		_full = false
		_armed = true
		return
	if not _armed or _full or p.ap_mode == "fuel" or p.refuelling:
		return
	var dv: float = (AirRefuel.velocity_of(p) - AirRefuel.velocity_of(t)).length()
	if rel.z > 0.0 and dist < ASSIST and dv < ASSIST_DV:
		_armed = false
		p.set_autopilot("fuel")

func shut() -> void:
	set_physics_process(false)
