extends RefCounted
## Z-10 Thunderbolt: the airframe, its flight model and its shape, as `JetSpec` serves
## it and `JetFactory` draws it.
##
## What only this aeroplane has -- parts the shared shapes cannot make -- goes
## in `static func details(root: Node3D, out: Dictionary, mats: Dictionary)`,
## which `JetFactory.build` calls once the common airframe is drawn.

static func spec() -> Dictionary:
	return JetSpec._attack_heli({
		"faction": "china", "name": "Z-10 Thunderbolt",
		"blurb": "Narrow, light and agile. Less armour than the others but it points fast and\nsits behind a ridge line very happily.",
		"mass": 5540.0, "span": 4.8, "rotor_radius": 6.3, "tail_rotor": [Vector3(-0.9, 2.05, 7.9), 1.26],
		"gun_pos": Vector3(0.0, -1.00, -3.4),
		"paint": Color(0.22, 0.24, 0.23), "dark": Color(0.10, 0.11, 0.10), "glass": Color(0.26, 0.31, 0.30)})
