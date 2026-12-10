extends RefCounted
## Eurocopter Tiger HAD: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return JetSpec._attack_heli({
		"faction": "france", "name": "Eurocopter Tiger HAD",
		"blurb": "The lightest gunship in the set. Composite, twin engined and quick on the\ncontrols; flown by France and, in this theatre, by NATO partners.",
		"mass": 6100.0, "span": 4.6, "rotor_radius": 6.51, "tail_rotor": [Vector3(0.9, 2.05, 7.9), 1.30],
		"gun_pos": Vector3(0.0, -0.95, -3.2),
		"paint": Color(0.25, 0.27, 0.29), "dark": Color(0.11, 0.12, 0.13), "glass": Color(0.29, 0.34, 0.35)})
