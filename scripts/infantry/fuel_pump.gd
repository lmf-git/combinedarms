class_name FuelPump
extends ExplosiveBarrel
## A petrol pump, or the cage of gas bottles by a petrol station's door.
##
## A drum of fuel in all that matters (`ExplosiveBarrel`): shot, rammed or
## caught by a blast it goes up, hurts who is about and is said to everybody
## else by the same few words, the place it stands in and its number there. What
## is in the pipe runs out after it, and burns: over the forecourt, under the
## car beside it, and to the next pump if it gets that far.

## "pump" or "gas", and whose colours it is in (`WaysideMeshes.brand`).
var what := "pump"
var who := ""

## How big each is: the box it stops a man and a round with.
const SIZES := {"pump": Vector3(0.94, 1.80, 0.54), "gas": Vector3(2.30, 1.86, 1.0)}
const HP := {"pump": 90.0, "gas": 120.0}
## How far off the next pump is that goes up after it: the one across the lane,
## not the one along the row.
const PUMP_CHAIN := 7.5
## How much runs out, litres: a pool three metres across.
const LITRES := 42.0

func size() -> Vector3:
	return SIZES[what]

func _ready() -> void:
	add_to_group("hittable")
	add_to_group("barrels")
	add_to_group("no_lock")
	hp = HP[what]
	chain = PUMP_CHAIN
	var mi := MeshKit.mi(WaysideMeshes.piece(what, who), "Body")
	mi.position = Vector3(0.0, -size().y * 0.5, 0.0)
	mi.visibility_range_end = 900.0
	add_child(mi)

func hit_radius() -> float:
	return size().length() * 0.5 + 0.04

func _shape() -> AABB:
	return AABB(-size() * 0.5, size()).grow(0.05)

func _burst(hurt: bool, by: Node) -> void:
	var world := get_tree().current_scene
	var at := Vector3(global_position.x, global_position.y - size().y * 0.5, global_position.z)
	super._burst(hurt, by)
	if what != "pump":
		return
	# out from under it, to either side, where the cars stand
	for side: float in [-1.0, 1.0]:
		var p: Vector3 = at + global_transform.basis.z * side * 1.5
		p.y = Sim.height_at(p.x, p.z)
		var sp: Node = Effects.TANKER_LOAD.Spill.put(world, p)
		sp.litres = LITRES
		sp.light(by if is_instance_valid(by) else null, hurt)
