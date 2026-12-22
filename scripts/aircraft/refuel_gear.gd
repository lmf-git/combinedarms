class_name RefuelGear
extends RefCounted
## What air-to-air refuelling is done with, drawn: a tanker's flying boom and
## its hoses and drogues, and a receiver's receptacle or probe. Built once with
## the airframe (`JetFactory.build`); `AirRefuel` moves all of it.

## The boom: the fixed tube, and how far the inner one slides out of it.
const BOOM_TUBE := 8.2
const BOOM_STOW := deg_to_rad(-17.0)     # up along the underside of the tail
const HOSE_LINKS := 10

static func build(root: Node3D, out: Dictionary, spec: Dictionary, mats: Dictionary) -> void:
	var aar: Dictionary = spec.get("aar", {})
	if not aar.is_empty():
		if String(aar["kind"]) == "boom":
			_receptacle(root, out, spec, mats)
		else:
			_probe(root, out, spec, mats)
	var rigs: Array = []
	for s in spec.get("aar_stations", []):
		rigs.append(_boom(root, s, mats) if String(s["kind"]) == "boom" else _hose(root, s, mats))
	if not rigs.is_empty():
		out["aar_rigs"] = rigs
		out["aar_lamps"] = _director_lights(root, spec)

# ---------------------------------------------------------------- the skin
static var _skin := {}

## How high the skin stands at `x`, `z` on the airframe as it is drawn, asked
## once for each type: every airframe's shape is its own, and a flying wing
## has no fuselage sections to work it out from.
static func skin_top(root: Node3D, id: String, x: float, z: float) -> float:
	var key := "%s:%.2f:%.2f" % [id, x, z]
	if not _skin.has(key):
		_skin[key] = _drop(root, Transform3D.IDENTITY, x, z)
	return _skin[key]

static func _drop(n: Node3D, xf: Transform3D, x: float, z: float) -> float:
	var best := -INF
	var m := n as MeshInstance3D
	if m != null and m.mesh != null and m.visible:
		var box: AABB = xf * m.get_aabb()
		if x >= box.position.x and x <= box.end.x and z >= box.position.z and z <= box.end.z:
			var f: PackedVector3Array = m.mesh.get_faces()
			for i in range(0, f.size() - 2, 3):
				var a: Vector3 = xf * f[i]
				var b: Vector3 = xf * f[i + 1]
				var c: Vector3 = xf * f[i + 2]
				var d: float = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
				if absf(d) < 1e-7:
					continue
				var u: float = ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / d
				var v: float = ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / d
				if u >= 0.0 and v >= 0.0 and u + v <= 1.0:
					best = maxf(best, u * a.y + v * b.y + (1.0 - u - v) * c.y)
	for ch in n.get_children():
		var k := ch as Node3D
		if k != null and k.visible:
			best = maxf(best, _drop(k, xf * k.transform, x, z))
	return best

# ------------------------------------------------------------- receivers
## The receptacle: two doors flush in the skin that fold up and out of the
## way, the well under them with its lamps, and the painted lead-in the boom
## operator aims down.
static func _receptacle(root: Node3D, out: Dictionary, spec: Dictionary, mats: Dictionary) -> void:
	var at: Vector2 = spec["aar"]["at"]
	var id := String(spec.get("id", ""))
	var y: float = skin_top(root, id, at.x, at.y)
	if y == -INF:
		y = 1.0
	var y_f: float = skin_top(root, id, at.x, at.y - 0.6)
	var y_a: float = skin_top(root, id, at.x, at.y + 0.6)
	var slope := 0.0
	if y_f > -INF and y_a > -INF:
		slope = clampf(atan2(y_f - y_a, 1.2), -0.5, 0.5)
	var n := Node3D.new()
	n.name = "Receptacle"
	n.position = Vector3(at.x, y, at.y)
	n.rotation.x = slope
	root.add_child(n)
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(0.46, 0.05, 1.10), Vector3(0, 0.0, 0))
	n.add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.03, 0.03, 0.035), 0.8, 0.1)), "Well"))
	var rim := MeshKit.begin()
	MeshKit.box(rim, Vector3(0.05, 0.07, 1.20), Vector3(-0.26, 0.0, 0))
	MeshKit.box(rim, Vector3(0.05, 0.07, 1.20), Vector3(0.26, 0.0, 0))
	MeshKit.box(rim, Vector3(0.56, 0.07, 0.05), Vector3(0, 0.0, -0.58))
	MeshKit.cone(rim, 0.11, 0.11, -0.02, 0.06, Vector3(0, 0.035, -0.30), 10)
	n.add_child(MeshKit.mi(MeshKit.finish(rim, MeshKit.mat(Color(0.42, 0.43, 0.44), 0.4, 0.6)), "Rim"))
	# the lead-in lines, down the skin behind it -- none on a nose, where
	# behind it is his windscreen
	if at.y > float(spec["shape"]["canopy"]["z0"]):
		var ln := MeshKit.begin()
		for s in [-1.0, 1.0]:
			MeshKit.box(ln, Vector3(0.045, 0.02, 0.9), Vector3(s * 0.26, 0.022, 1.05))
		n.add_child(MeshKit.mi(MeshKit.finish(ln, MeshKit.mat(Color(0.88, 0.89, 0.86), 0.7, 0.0)), "LeadIn"))
	var lamp := MeshKit.begin()
	for s in [-1.0, 1.0]:
		MeshKit.box(lamp, Vector3(0.035, 0.03, 0.55), Vector3(s * 0.18, 0.035, 0.1))
	var lamp_n := MeshKit.mi(MeshKit.finish(lamp,
		MeshKit.mat(Color(0.95, 0.9, 0.7), 0.4, 0.0, Color(1.0, 0.85, 0.5))), "SlotLamps")
	lamp_n.visible = false
	n.add_child(lamp_n)
	var doors: Array = []
	for s in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "AarDoor"
		hinge.position = Vector3(s * 0.235, 0.045, 0)
		var dst := MeshKit.begin()
		MeshKit.box(dst, Vector3(0.232, 0.022, 1.12), Vector3(-s * 0.117, 0.0, 0))
		hinge.add_child(MeshKit.mi(MeshKit.finish(dst, mats["paint"]), "Door"))
		hinge.set_meta("side", s)
		n.add_child(hinge)
		doors.append(hinge)
	out["aar"] = {"kind": "boom", "doors": doors, "lamps": lamp_n,
		"tip": n.transform * Vector3(0, 0.05, -0.28)}

## The probe: hinged at its after end and swung up and out into the clean air
## beside the nose. Folded, it lies inside the skin. `fixed` ones stay out.
static func _probe(root: Node3D, out: Dictionary, spec: Dictionary, mats: Dictionary) -> void:
	var at: Vector2 = spec["aar"]["at"]
	var side: float = signf(at.x) if at.x != 0.0 else 1.0
	var y: float = skin_top(root, String(spec.get("id", "")), at.x, at.y)
	if y == -INF:
		y = 0.5
	var arm := Node3D.new()
	arm.name = "ProbeArm"
	arm.position = Vector3(at.x, y - 0.10, at.y)
	root.add_child(arm)
	var elbow := Vector3(side * 0.42, 0.34, -0.75)
	var nose := Vector3(side * 0.46, 0.38, -2.15)
	var st := MeshKit.begin()
	_tube(st, Vector3.ZERO, elbow, 0.085, 0.07)
	_tube(st, elbow, nose, 0.07, 0.05)
	arm.add_child(MeshKit.mi(MeshKit.finish(st, mats["paint"]), "Probe"))
	var tip := nose + Vector3(0, 0, -0.26)
	var ts := MeshKit.begin()
	_tube(ts, nose, nose + Vector3(0, 0, -0.10), 0.075, 0.075)
	_tube(ts, nose + Vector3(0, 0, -0.10), tip, 0.055, 0.03)
	arm.add_child(MeshKit.mi(MeshKit.finish(ts, MeshKit.mat(Color(0.62, 0.63, 0.65), 0.3, 0.8)), "ProbeTip"))
	var fixed: bool = bool(spec["aar"].get("fixed", false))
	arm.visible = fixed
	out["aar"] = {"kind": "probe", "arm": arm, "fixed": fixed, "side": side,
		"tip": arm.position + tip}

# --------------------------------------------------------------- tankers
## A straight tube from `a` to `b`.
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, seg := 10) -> void:
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z)
	x = Vector3.RIGHT if x.length() < 0.01 else x.normalized()
	var y := z.cross(x)
	var r_a := PackedVector3Array()
	var r_b := PackedVector3Array()
	for i in seg:
		var t := TAU * float(i) / float(seg)
		var o: Vector3 = x * cos(t) + y * sin(t)
		r_a.append(a + o * r0)
		r_b.append(b + o * r1)
	MeshKit.loft(st, [r_a, r_b], (a + b) * 0.5)

## The flying boom: a gimbal under the tail, the outer tube, the two ruddervators
## that fly it, and the inner tube that slides out to the receiver. The boom
## operator's window is in the fairing just ahead of it.
static func _boom(root: Node3D, s: Dictionary, mats: Dictionary) -> Dictionary:
	var at: Vector3 = s["at"]
	var fair := MeshKit.begin()
	MeshKit.loft(fair, [MeshKit.ring(0.25, 0.12, 0.35, -3.4, 2.2, 14), MeshKit.ring(0.75, 0.42, 0.22, -2.0, 2.4, 14),
		MeshKit.ring(0.72, 0.44, 0.20, -0.7, 2.4, 14), MeshKit.ring(0.30, 0.22, 0.30, 0.5, 2.2, 14)], Vector3.ZERO)
	var fm := MeshKit.mi(MeshKit.finish(fair, mats["paint"]), "BoomPod")
	fm.position = at
	root.add_child(fm)
	var win := MeshKit.begin()
	MeshKit.box(win, Vector3(0.80, 0.26, 0.05), Vector3(0, 0.02, 0.02))
	var wm := MeshKit.mi(MeshKit.finish(win, mats["glass"]), "BoomWindow")
	wm.position = at + Vector3(0, -0.10, -0.50)
	wm.rotation.x = deg_to_rad(38.0)
	root.add_child(wm)
	var piv := Node3D.new()
	piv.name = "BoomPivot"
	piv.position = at
	piv.rotation.x = -BOOM_STOW
	root.add_child(piv)
	var st := MeshKit.begin()
	MeshKit.cone(st, 0.26, 0.20, -0.2, 1.2, Vector3.ZERO, 12)
	MeshKit.cone(st, 0.19, 0.17, 1.2, BOOM_TUBE, Vector3.ZERO, 12)
	piv.add_child(MeshKit.mi(MeshKit.finish(st, mats["paint"]), "BoomTube"))
	var fins := MeshKit.begin()
	for side in [-1.0, 1.0]:
		var d := Vector3(side * 0.78, 0.62, 0.0)
		MeshKit.prism(fins, PackedVector2Array([Vector2(0.10, 5.7), Vector2(1.75, 6.5), Vector2(1.75, 7.1), Vector2(0.10, 7.0)]),
			d, Vector3(0, 0, 1), Vector3(-d.y, d.x, 0.0).normalized(), PackedFloat32Array([0.10, 0.05, 0.05, 0.10]))
	piv.add_child(MeshKit.mi(MeshKit.finish(fins, mats["paint"]), "Ruddervators"))
	var slide := Node3D.new()
	slide.name = "BoomSlide"
	piv.add_child(slide)
	# drawn with its nozzle at the origin, so where the slide is is where it
	# meets the receptacle
	var inner := MeshKit.begin()
	MeshKit.cone(inner, 0.11, 0.11, -9.0, -0.55, Vector3.ZERO, 12)
	slide.add_child(MeshKit.mi(MeshKit.finish(inner, MeshKit.mat(Color(0.70, 0.71, 0.73), 0.28, 0.8)), "BoomProbe"))
	var noz := MeshKit.begin()
	MeshKit.cone(noz, 0.15, 0.15, -0.95, -0.42, Vector3.ZERO, 12)
	MeshKit.cone(noz, 0.13, 0.07, -0.42, 0.0, Vector3.ZERO, 12)
	slide.add_child(MeshKit.mi(MeshKit.finish(noz, MeshKit.mat(Color(0.95, 0.72, 0.08), 0.5, 0.2)), "BoomNozzle"))
	slide.position.z = BOOM_TUBE + 0.4
	return {"kind": "boom", "pivot": piv, "slide": slide}

## A hose and drogue: the pod with its ram air turbine, the hose in links, and
## the basket on the end of it.
static func _hose(root: Node3D, s: Dictionary, mats: Dictionary) -> Dictionary:
	var at: Vector3 = s["at"]
	var pod := Node3D.new()
	pod.name = "HosePod"
	pod.position = at
	root.add_child(pod)
	# comes off with the wing it hangs from (`JetFactory._hang_on_wings`)
	pod.set_meta("mountable", true)
	var body := MeshKit.begin()
	MeshKit.loft(body, [MeshKit.ring(0.14, 0.14, 0.0, -4.9, 2.0, 14), MeshKit.ring(0.38, 0.38, 0.0, -4.2, 2.0, 14),
		MeshKit.ring(0.44, 0.44, 0.0, -2.6, 2.0, 14), MeshKit.ring(0.42, 0.42, 0.0, -0.7, 2.0, 14),
		MeshKit.ring(0.30, 0.30, 0.0, 0.0, 2.0, 14)], Vector3(0, 0, -2.4))
	var up: float = float(s.get("pylon", 0.5))
	var pyl := MeshKit.begin()
	MeshKit.box(pyl, Vector3(0.18, up + 0.3, 2.0), Vector3(0, 0.3 + up * 0.5, -2.3))
	pod.add_child(MeshKit.mi(MeshKit.finish(body, mats["paint"]), "Pod"))
	if up > 0.0:
		pod.add_child(MeshKit.mi(MeshKit.finish(pyl, mats["paint"]), "PodPylon"))
	var mouth := MeshKit.begin()
	MeshKit.cone(mouth, 0.24, 0.24, -0.02, 0.03, Vector3.ZERO, 14)
	pod.add_child(MeshKit.mi(MeshKit.finish(mouth, mats["dark"]), "PodMouth"))
	var rat := Node3D.new()
	rat.name = "RamTurbine"
	rat.position = Vector3(0, 0, -4.95)
	var bl := MeshKit.begin()
	for i in 4:
		var a := TAU * float(i) / 4.0
		MeshKit.box(bl, Vector3(0.05 + absf(cos(a)) * 0.52, 0.05 + absf(sin(a)) * 0.52, 0.04),
			Vector3(cos(a) * 0.28, sin(a) * 0.28, 0))
	rat.add_child(MeshKit.mi(MeshKit.finish(bl, mats["dark"]), "Blades"))
	pod.add_child(rat)
	var link := MeshKit.begin()
	MeshKit.cone(link, 0.045, 0.045, 0.0, 1.0, Vector3.ZERO, 8, false)
	var at0: Array = []
	for i in HOSE_LINKS:
		at0.append(Transform3D(Basis.from_scale(Vector3(1, 1, 0.001)), Vector3.ZERO))
	var hose := MeshKit.multimesh(MeshKit.finish(link, MeshKit.mat(Color(0.05, 0.05, 0.055), 0.75, 0.0)), at0, "Hose")
	# a batch is culled by where its links were when it was made
	hose.custom_aabb = AABB(Vector3(-9, -12, -1), Vector3(18, 22, 30))
	hose.visible = false
	pod.add_child(hose)
	# the basket: the coupling, the ribs opening out from it and the canopy
	# round their ends. The mouth faces aft, to the probe; the origin is where
	# the probe's tip seats
	var bask := Node3D.new()
	bask.name = "Drogue"
	var cup := MeshKit.begin()
	MeshKit.cone(cup, 0.07, 0.12, -0.42, 0.0, Vector3.ZERO, 12)
	var ribs := 16
	for i in ribs:
		var a := TAU * float(i) / float(ribs)
		var o := Vector3(cos(a), sin(a), 0.0)
		_tube(cup, o * 0.11 + Vector3(0, 0, -0.05), o * 0.36 + Vector3(0, 0, 0.55), 0.014, 0.010, 5)
	bask.add_child(MeshKit.mi(MeshKit.finish(cup, MeshKit.mat(Color(0.30, 0.31, 0.32), 0.4, 0.7)), "Coupling"))
	var can := MeshKit.begin()
	MeshKit.cone(can, 0.35, 0.41, 0.48, 0.68, Vector3.ZERO, 20, false)
	MeshKit.cone_in(can, 0.34, 0.40, 0.48, 0.68, Vector3.ZERO, 20)
	bask.add_child(MeshKit.mi(MeshKit.finish(can, MeshKit.mat(Color(0.90, 0.88, 0.82), 0.85, 0.0)), "Canopy"))
	pod.add_child(bask)
	bask.position = Vector3(0, 0, 0.1)
	return {"kind": "drogue", "pod": pod, "hose": hose, "drogue": bask, "turbine": rat}

## The pilot director lights: two rows under the forward fuselage that the
## receiver formates on, the left for up and down, the right for fore and aft.
## Five lamps a row; the middle one is where he should be.
static func _director_lights(root: Node3D, spec: Dictionary) -> Array:
	var has_boom := false
	for s in spec["aar_stations"]:
		has_boom = has_boom or String(s["kind"]) == "boom"
	if not has_boom:
		return []
	var rows: Array = []
	var stations: Array = spec["shape"]["sections"]
	for side in [-1.0, 1.0]:
		var row: Array = []
		for i in 5:
			var z: float = -9.0 + float(i) * 0.95
			var sec: Array = JetFactory._section_at(stations, z)
			var st := MeshKit.begin()
			MeshKit.box(st, Vector3(0.30, 0.07, 0.62), Vector3.ZERO)
			var col := Color(0.25, 1.0, 0.35) if i == 2 else \
				(Color(1.0, 0.75, 0.2) if i in [1, 3] else Color(1.0, 0.25, 0.18))
			var m := MeshKit.mat(col * 0.35, 0.4, 0.0, col)
			m.emission_energy_multiplier = 0.0
			var lamp := MeshKit.mi(MeshKit.finish(st, m), "DirectorLight")
			lamp.position = Vector3(side * 0.62, float(sec[3]) - float(sec[2]) * 0.975, z)
			root.add_child(lamp)
			row.append(m)
		rows.append(row)
	return rows
