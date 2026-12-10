extends RefCounted
## Mi-28N Havoc: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return JetSpec._attack_heli({
		"faction": "russia", "name": "Mi-28N Havoc",
		"blurb": "Armoured, blunt and quick to accelerate. The Russian answer to the Apache,\nwith a heavier nose gun and less patience.",
		"mass": 8600.0, "span": 5.4, "rotor_radius": 8.65, "tail_rotor": [Vector3(0.9, 2.05, 7.9), 1.73],
		"gun_pos": Vector3(0.0, -1.10, -3.8),
		"paint": Color(0.27, 0.30, 0.25), "dark": Color(0.12, 0.13, 0.11), "glass": Color(0.28, 0.33, 0.31)})
