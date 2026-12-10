extends RefCounted
## AH-64E Apache Guardian: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return JetSpec._attack_heli({
		"faction": "usa", "name": "AH-64E Apache Guardian",
		"blurb": "Tandem cockpit, chin gun and a mast full of trouble. Heavy for a helicopter\nbut it hauls a full rack and holds a hover in the weeds.",
		"mass": 8000.0, "span": 5.2, "rotor_radius": 7.32, "tail_rotor": [Vector3(-0.9, 2.05, 7.9), 1.46],
		"gun_pos": Vector3(0.0, -1.05, -3.6),
		"paint": Color(0.24, 0.26, 0.24), "dark": Color(0.11, 0.12, 0.11), "glass": Color(0.30, 0.35, 0.34)})
