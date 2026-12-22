class_name FlightControls
extends Node3D
## The pilot's end of an aeroplane, as `CarCockpit` is the driver's: a stick, a
## side stick or a yoke that goes where the flying puts it, thrust levers or a
## collective, pedals, the gear and flap levers, the instruments (`FlightScreens`)
## -- and, from his own eyes, the player's own body in the seat with his hands
## and feet on all of it (`Pilot.pose_flying`), the hand off the throttle going
## to the gear or the flaps when they are worked.
##
## They follow what is asked of the aeroplane (`in_pitch`, `throttle`...), not
## the keys, so an autopilot is seen flying it. Made the first time there is an
## eye near enough to see them, and still when there is not.

const NEAR := 9.0
## What each is flown with; the rest have a stick between the knees.
const SIDE := ["f16", "f22", "f35", "rafale", "a320"]
const YOKE := ["c130", "ac130", "kc135", "e3", "dash8", "c172"]
const DIALS := ["c172", "bell206"]
const SHIRTS := ["a320", "dash8", "c172", "bell206"]
const REACH_T := 0.95        # hand over, the lever across, and back

var jet: Aircraft
var at: Dictionary
var id := ""
var deck := false
var rotary := false
var screens: FlightScreens
var me: Pilot = null
## How far the hands and feet were from what they are put on, last frame.
var error := Vector4.ZERO

var _sticks: Array = []      # {node, kind, rest} a seat
var _levers: Array = []
var _pedals: Array = []      # [node, side, rest]
var _gear: Node3D
var _flap: Node3D
var _coll: Node3D
var _s := Vector3.ZERO       # roll, pitch, yaw as drawn
var _thr := 0.0
var _gear_k := 1.0
var _flap_k := 0.0
var _reach := REACH_T
var _reach_for := "gear"
var _was_gear := true
var _was_flap := 0.0
var _lamp: OmniLight3D
## How far his other hand has come onto the controls (`_wants_both`), and how
## long since the power was moved.
var _both := 0.0
var _both_hold := 0.0
var _thr_still := 9.0
var _thr_was := 0.0
## For looking at it (`--cockpitfly`).
var always_both := false
var _black: Material
var _metal: Material

static func make(j: Aircraft, info: Dictionary) -> FlightControls:
	var c := FlightControls.new()
	c.name = "FlightControls"
	c.jet = j
	c.at = info
	c.id = String(j.spec.get("id", ""))
	c.deck = bool(info["deck"])
	c.rotary = bool(j.spec.get("rotary", false))
	c._black = MeshKit.mat(Color(0.05, 0.05, 0.055), 0.7, 0.05)
	c._metal = MeshKit.mat(Color(0.50, 0.52, 0.55), 0.4, 0.7)
	c._build()
	return c

func _node(parent: Node3D, where: Vector3, parts: Array) -> Node3D:
	var n := Node3D.new()
	n.position = where
	for mat: Material in [_black, _metal]:
		var st := MeshKit.begin()
		var any := false
		for p: Array in parts:
			if (p[0] == "m") != (mat == _metal):
				continue
			any = true
			if p[1] == "box":
				MeshKit.box(st, p[2], p[3])
			else:
				FlightDeck._tube(st, p[2], p[3], float(p[4]), float(p[5]), 10)
		if any:
			var mi := MeshKit.mi(MeshKit.finish(st, mat), "M")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi)
	parent.add_child(n)
	return n

func _build() -> void:
	var fl: float = at["floor"]
	var seats: Array = at["seats"]
	var kind: String = "side" if id in SIDE else ("yoke" if id in YOKE else "stick")
	for i in seats.size():
		var h: Vector3 = seats[i]
		var out: float = -1.0 if deck and i == 0 else 1.0      # which side his side stick is
		var n: Node3D
		var hold: Vector3
		if kind == "yoke":
			# a column out of the floor -- the panel, in a light aeroplane --
			# and a wheel on it with two horns
			var pv := Vector3(h.x, fl + 0.05, h.z - 0.54)
			var top := Vector3(0.0, h.y + 0.30 - pv.y, 0.12)
			if id != "c172":
				n = _node(self, pv, [["m", "tube", Vector3.ZERO, top, 0.030, 0.022]])
			else:
				n = _node(self, Vector3(h.x, h.y + 0.25, h.z - 0.48), [["m", "tube", Vector3.ZERO, Vector3(0, 0, -0.26), 0.014, 0.014]])
				top = Vector3.ZERO
			var w: Node3D = _node(n, top, [["b", "box", Vector3(0.10, 0.07, 0.04), Vector3.ZERO],
				["b", "tube", Vector3(-0.16, -0.03, 0), Vector3(0.16, -0.03, 0), 0.016, 0.016],
				["b", "tube", Vector3(-0.16, -0.03, 0), Vector3(-0.175, 0.11, 0.01), 0.017, 0.015],
				["b", "tube", Vector3(0.16, -0.03, 0), Vector3(0.175, 0.11, 0.01), 0.017, 0.015]])
			w.name = "Wheel"
			hold = Vector3(-0.168 if out < 0.0 else 0.168, 0.05, 0.005)
			_sticks.append({"node": n, "wheel": w, "hold": hold, "z": n.position.z, "axis": Vector3.UP})
			continue
		if kind == "side":
			var x: float = h.x + out * _console()
			n = _node(self, Vector3(x, h.y + 0.10, h.z - 0.26), [["b", "tube", Vector3.ZERO, Vector3(0, 0.05, 0), 0.030, 0.022],
				["b", "tube", Vector3(0, 0.05, 0), Vector3(0, 0.16, 0.0), 0.019, 0.022], ["b", "box", Vector3(0.05, 0.03, 0.05), Vector3(0, 0.165, -0.005)]])
			hold = Vector3(0, 0.105, 0)
		else:
			var up: float = h.y + 0.21 - (fl + 0.03)
			n = _node(self, Vector3(h.x, fl + 0.03, h.z - 0.45), [["m", "tube", Vector3.ZERO, Vector3(0, up - 0.06, 0.02), 0.022, 0.016],
				["b", "tube", Vector3(0, up - 0.16, 0.02), Vector3(0, up + 0.06, 0.0), 0.019, 0.022],
				["b", "box", Vector3(0.055, 0.035, 0.055), Vector3(0, up + 0.065, -0.005)]])
			hold = Vector3(0, up, 0.01)
		_sticks.append({"node": n, "hold": hold})
	for i in seats.size():
		var h: Vector3 = seats[i]
		for sd: float in [-1.0, 1.0]:
			var p := Vector3(h.x + sd * 0.11, fl + 0.13, h.z - (0.44 if deck else 0.62))
			_pedals.append([_node(self, p, [["m", "box", Vector3(0.09, 0.15, 0.02), Vector3.ZERO], ["b", "tube", Vector3(0, -0.02, -0.01), Vector3(0, 0.03, -0.10), 0.012, 0.012]]), sd, p.z])
	var me_at: Vector3 = seats[0]
	if deck:
		# levers on the pedestal between the seats, within his reach
		var pz: float = maxf(me_at.z - 0.21, float(at["panel_z"]) + 0.32)
		var n_eng: int = clampi(_engines(), 1, 4)
		for k in n_eng:
			var x: float = (float(k) - float(n_eng - 1) * 0.5) * (0.10 if n_eng < 3 else 0.055)
			_levers.append(_node(self, Vector3(x, fl + 0.56, pz), [["m", "box", Vector3(0.022, 0.19, 0.03), Vector3(0, 0.095, 0)],
				["b", "tube", Vector3(-0.024 if n_eng > 2 else -0.04, 0.195, 0), Vector3(0.024 if n_eng > 2 else 0.04, 0.195, 0), 0.018, 0.018]]))
		_flap = _node(self, Vector3(0.13, fl + 0.56, pz + 0.06), [["m", "box", Vector3(0.018, 0.13, 0.02), Vector3(0, 0.065, 0)],
			["b", "box", Vector3(0.05, 0.025, 0.05), Vector3(0, 0.135, 0)]])
		_gear = _node(self, Vector3(-0.15, fl + 0.58, pz - 0.10), [["m", "box", Vector3(0.018, 0.14, 0.02), Vector3(0, 0.07, 0)],
			["b", "tube", Vector3(-0.022, 0.15, 0), Vector3(0.022, 0.15, 0), 0.028, 0.028]])
	else:
		var cx: float = _console()
		# the consoles either side of the seat
		for sd: float in [-1.0, 1.0]:
			_node(self, Vector3(me_at.x + sd * cx, 0, me_at.z), [["b", "box", Vector3(0.13, 0.30, 0.66), Vector3(0, me_at.y - 0.06, -0.20)]])
		if rotary:
			_coll = _node(self, Vector3(me_at.x - cx + 0.10, me_at.y - 0.10, me_at.z + 0.10), [["m", "tube", Vector3.ZERO, Vector3(0, 0, -0.34), 0.016, 0.014],
				["b", "tube", Vector3(0, 0, -0.33), Vector3(0, 0, -0.47), 0.020, 0.020]])
		else:
			_levers.append(_node(self, Vector3(me_at.x - cx, me_at.y + 0.09, me_at.z - 0.24), [["m", "box", Vector3(0.02, 0.07, 0.03), Vector3(0, 0.035, 0)],
				["b", "tube", Vector3(-0.035, 0.08, 0), Vector3(0.045, 0.08, 0), 0.024, 0.022]]))
		_gear = _node(self, Vector3(me_at.x - cx + 0.03, me_at.y + 0.12, me_at.z - 0.48), [["m", "box", Vector3(0.015, 0.02, 0.10), Vector3(0, 0, 0.05)],
			["b", "tube", Vector3(-0.018, 0, 0.11), Vector3(0.018, 0, 0.11), 0.028, 0.028]])
		_flap = _node(self, Vector3(me_at.x - cx - 0.03, me_at.y + 0.10, me_at.z - 0.08), [["m", "box", Vector3(0.015, 0.05, 0.02), Vector3(0, 0.025, 0)],
			["b", "box", Vector3(0.035, 0.018, 0.035), Vector3(0, 0.055, 0)]])
	_build_screens()
	# the flood lamp over the panel: under a canopy in shade the controls and
	# his hands on them were black on black
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.86, 0.92, 1.0)
	_lamp.light_energy = 0.35
	_lamp.omni_range = 1.5
	_lamp.light_specular = 0.2
	_lamp.position = (me_at + Vector3(0, 0.62, -0.28))
	_lamp.visible = false
	add_child(_lamp)
	_was_gear = jet.gear_down
	_was_flap = jet.flaps
	_gear_k = 1.0 if jet.gear_down else 0.0
	_flap_k = jet.flaps
	_thr = jet.throttle

## Is this flying for both hands: running for take-off, coming in to land,
## fast, or pulling hard? Not a helicopter, whose other lever is flown all the
## time, nor an airliner's side stick, on the far side of him from that hand.
func _wants_both() -> bool:
	if rotary or (deck and id in SIDE):
		return false
	if always_both:
		return true
	if jet.ap_mode != "" and jet.ap_mode != "land":
		return false
	if jet.on_ground:
		return jet.linear_velocity.length() > 15.0
	var limit: float = float(jet.spec["g_limit"])
	return (jet.gear_down and jet.agl < 300.0) or jet.agl < 60.0 \
		or jet.ias * 1.94384 > float(jet.spec["vne"]) * 0.75 \
		or jet.g_load > maxf(limit * 0.4, 1.6) or jet.g_load < -0.5

## How far out from the middle of his seat the console's middle is.
func _console() -> float:
	if deck:
		# the outboard console is already there: the stick is on it
		var h: Vector3 = at["seats"][0]
		return minf(absf(h.x) + 0.58, float(at["half"]) - 0.17) - 0.04 - absf(h.x)
	return clampf(float(at["half"]) - 0.09 - 0.065, 0.28, 0.36)

func _engines() -> int:
	var sh: Dictionary = jet.spec["shape"]
	if not (sh.get("pods", []) as Array).is_empty():
		return (sh["pods"] as Array).size() * 2
	if not (sh.get("props", []) as Array).is_empty():
		return _both_sides(sh["props"])
	return maxi((sh.get("nozzles", []) as Array).size(), 1)

## How many of something there are, from the ones listed for one side.
func _both_sides(of: Array) -> int:
	var n := 0
	for p: Dictionary in of:
		n += 1 if absf((p["pos"] as Vector3).x) < 0.1 else 2
	return n

func _build_screens() -> void:
	screens = FlightScreens.make(jet, id in DIALS)
	add_child(screens)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_texture = screens.get_texture()
	glow.disable_fog = true
	glow.texture_repeat = false
	var faces := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frames: Array = []
	var put := func(kind: String, c: Vector3, s: float, tilt: float) -> void:
		var b := Basis(Vector3.RIGHT, -tilt)
		var uv: Rect2 = FlightScreens.uv_of(kind)
		var q: Array = [[-0.5, 0.5, 0.0, 0.0], [0.5, 0.5, 1.0, 0.0], [0.5, -0.5, 1.0, 1.0], [-0.5, -0.5, 0.0, 1.0]]
		for k in [0, 1, 2, 0, 2, 3]:
			faces.set_normal(b.z)
			faces.set_uv(uv.position + uv.size * Vector2(q[k][2], q[k][3]))
			faces.add_vertex(c + b * Vector3(float(q[k][0]) * s, float(q[k][1]) * s, 0.0))
		frames.append([c, s, b])
	var pz: float = at["panel_z"]
	if deck:
		var y: float = float(at["glare"]) - FlightDeck.SCREENS
		for sd: float in [-1.0, 1.0]:
			put.call("pfd", Vector3(sd * 0.86, y, pz + 0.026), 0.235, 0.0)
			put.call("nav", Vector3(sd * 0.56, y, pz + 0.026), 0.235, 0.0)
		put.call("eng", Vector3(-0.135, y, pz + 0.026), 0.235, 0.0)
		put.call("sys", Vector3(0.135, y, pz + 0.026), 0.235, 0.0)
		frames.clear()        # `FlightDeck.build_deck` has the bezels
	else:
		var r: Rect2 = at["panel"]
		var s: float = minf((r.size.x - 0.03) / 3.0 - 0.012, 0.215)
		var tilt := 0.22
		# (under the line from his eye past the lip of the glareshield)
		var y: float = r.end.y - s * 0.5 - 0.045
		for k in 3:
			put.call(["sys", "pfd", "nav"][k], Vector3(float(k - 1) * (s + 0.012), y, pz + 0.030), s, tilt)
		# the fourth on the slope below, down toward his feet
		var fall: float = r.position.y - float(at["floor"])
		var ey: float = y - s - 0.02
		var lean: float = atan2(float(at["well_z"]) - pz, fall)
		put.call("eng", Vector3(0, ey, maxf(lerpf(pz, float(at["well_z"]), (r.position.y - ey) / fall), pz) + 0.05), s * 0.92, maxf(lean, tilt))
	var mi := MeshInstance3D.new()
	mi.name = "Faces"
	mi.mesh = faces.commit()
	mi.material_override = glow
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for f in frames:
		var bez: Node3D = _node(self, f[0], [["b", "box", Vector3(float(f[1]) + 0.014, float(f[1]) + 0.014, 0.02), Vector3(0, 0, -0.012)]])
		bez.basis = f[2]

## Each frame that there is an eye near: everything to where it is, and, with
## `first`, his own body on it.
func update(delta: float, first: bool) -> void:
	var k: float = 1.0 - exp(-14.0 * delta)
	_s = _s.lerp(Vector3(clampf(jet.in_roll, -1.0, 1.0), clampf(jet.in_pitch, -1.0, 1.0), clampf(jet.in_yaw, -1.0, 1.0)), k)
	_thr = lerpf(_thr, jet.throttle, k)
	if jet.gear_down != _was_gear:
		_was_gear = jet.gear_down
		_reach_for = "gear"
		_reach = 0.0
	elif absf(jet.flaps - _was_flap) > 0.01:
		_was_flap = jet.flaps
		_reach_for = "flap"
		_reach = 0.0
	_reach = minf(_reach + delta, REACH_T)
	# the other hand: on the controls while the flying wants it, back on the
	# power for as long as that is being moved
	_thr_still = 0.0 if absf(jet.throttle - _thr_was) > 0.0005 else _thr_still + delta
	_thr_was = jet.throttle
	_both_hold = 1.2 if _wants_both() else _both_hold - delta
	var on: bool = _both_hold > 0.0 and _reach >= REACH_T and _thr_still > 0.5
	_both = move_toward(_both, 1.0 if on else 0.0, delta * 3.0)
	# the lever goes across once the hand is on it
	if _reach > 0.32:
		_gear_k = move_toward(_gear_k, 1.0 if jet.gear_down else 0.0, delta * 4.5)
		_flap_k = move_toward(_flap_k, clampf(jet.flaps, 0.0, 1.0), delta * 4.5)
	for s: Dictionary in _sticks:
		var n: Node3D = s["node"]
		if s.has("wheel"):
			if id == "c172":
				n.position.z = float(s["z"]) + _s.y * 0.05
			else:
				n.basis = Basis(Vector3.RIGHT, _s.y * 0.13)
			(s["wheel"] as Node3D).basis = Basis(Vector3.BACK, -_s.x * 0.95)
		else:
			# back is nose up; a long stick swings less than a short one
			var most: float = 0.24 if id in SIDE else 0.20
			n.basis = Basis(Vector3.RIGHT, _s.y * most) * Basis(Vector3.BACK, -_s.x * most)
	for l: Node3D in _levers:
		if deck:
			l.basis = Basis(Vector3.RIGHT, lerpf(0.45, -0.40, _thr))
		else:
			l.position.z = (at["seats"][0] as Vector3).z + lerpf(-0.14, -0.36, _thr)
	if _coll != null:
		_coll.basis = Basis(Vector3.RIGHT, lerpf(0.12, 0.62, _thr))
	for p: Array in _pedals:
		(p[0] as Node3D).position.z = float(p[2]) - float(p[1]) * _s.z * 0.055
	if deck:
		_gear.basis = Basis(Vector3.RIGHT, lerpf(-0.45, 0.45, _gear_k))
		_flap.basis = Basis(Vector3.RIGHT, lerpf(-0.5, 0.6, _flap_k))
	else:
		_gear.basis = Basis(Vector3.RIGHT, lerpf(-0.45, 0.40, _gear_k))
		_flap.basis = Basis(Vector3.RIGHT, lerpf(-0.5, 0.6, _flap_k))
	screens.tick(delta)
	_lamp.visible = first
	_body(first)

func _body(on: bool) -> void:
	if on and (me == null or not is_instance_valid(me)):
		me = Pilot.new()
		me.name = "Me"
		var shirt: bool = id in SHIRTS
		me.build(Color(0.36, 0.41, 0.50) if shirt else Pilot.SUIT, Pilot.HELMET, Color(0, 0, 0, 0), Look.mine())
		add_child(me)
		me.set_head_visible(false)
		# sat so that his eyes are where the view is from, a little behind it:
		# what he sees of himself is what he would
		me.pose_seated()
		var eye: Vector3 = me.global_transform.affine_inverse() * (me.head.global_transform * Pilot.EYE_AT)
		me.position = jet.cockpit_offset() + Vector3(0, -0.02, 0.09) - me.transform.basis * eye
	if me == null or not is_instance_valid(me):
		return
	me.visible = on
	if not on:
		return
	var xf: Transform3D = global_transform
	var st: Dictionary = _sticks[0]
	var sn: Node3D = st["wheel"] if st.has("wheel") else st["node"]
	var sx: Transform3D = _in_me(sn)
	var fly: Array = [sx * (st["hold"] as Vector3), sx.basis.y.normalized(), 0.020]
	# the other hand: on the power, or gone to the gear or the flaps
	var pow_g: Array
	if _coll != null:
		pow_g = [_coll.transform * Vector3(0, 0, -0.40), _coll.basis.z.normalized(), 0.021, Vector3(0.35, -0.9, 0.0)]
	elif deck:
		var mid: Vector3 = Vector3.ZERO
		for l: Node3D in _levers:
			mid += l.transform * Vector3(0, 0.195, 0)
		pow_g = [mid / float(_levers.size()) + Vector3(-0.05, 0, 0), Vector3.RIGHT, 0.020, Vector3(0, -0.75, -0.65)]
	else:
		pow_g = [_levers[0].transform * Vector3(0.0, 0.08, 0), Vector3.RIGHT, 0.024, Vector3(0, -0.7, -0.7)]
	var to: Node3D = _gear if _reach_for == "gear" else _flap
	var tip: Vector3 = to.transform * (Vector3(0, 0.15 if _reach_for == "gear" else 0.135, 0) if deck \
		else (Vector3(0, 0, 0.11) if _reach_for == "gear" else Vector3(0, 0.055, 0)))
	var r: float = smoothstep(0.0, 0.30, _reach) * (1.0 - smoothstep(0.62, REACH_T, _reach))
	var grip: Vector3 = (pow_g[0] as Vector3).lerp(tip, r) + Vector3(0, 0.05 * sin(PI * r), 0)
	var left_flies: bool = deck
	var palm := Vector3(0.55 if left_flies else -0.55, 0.0, -0.85)
	# the same hand come across: the wheel's other horn, the stick under the
	# first hand, or over the first hand on a short one at his side
	var b: float = smoothstep(0.0, 1.0, _both)
	if b > 0.0:
		var hold: Vector3 = st["hold"]
		var round_r := 0.020
		if st.has("wheel"):
			hold.x = -hold.x
		elif id in SIDE:
			round_r = 0.045
		else:
			hold.y -= 0.095
		grip = grip.lerp(sx * hold, b) + Vector3(0, 0.06 * sin(PI * b), 0.03 * sin(PI * b))
		pow_g[1] = (pow_g[1] as Vector3).lerp(sx.basis.y.normalized() * (1.0 if deck else -1.0), b).normalized()
		pow_g[2] = lerpf(float(pow_g[2]), round_r, b)
		pow_g[3] = (pow_g[3] as Vector3).lerp(Vector3(-palm.x, 0.0, palm.z), b)
	var fly_w: Array = [xf * (fly[0] as Vector3), xf.basis * (fly[1] as Vector3), fly[2], xf.basis * palm]
	var pow_w: Array = [xf * grip, xf.basis * (pow_g[1] as Vector3), pow_g[2], xf.basis * (pow_g[3] as Vector3)]
	var l_h: Array = fly_w if left_flies else pow_w
	var r_h: Array = pow_w if left_flies else fly_w
	var feet: Array = []
	for i in 2:
		feet.append(xf * ((_pedals[i][0] as Node3D).position + Vector3(0, -0.05, 0.12)))
	var grips: Array = [l_h[0], r_h[0]]
	me.pose_flying(grips, [l_h[1], r_h[1]], [l_h[2], r_h[2]], [l_h[3], r_h[3]], feet, [maxf(-_s.z, 0.0) * 0.3, maxf(_s.z, 0.0) * 0.3],
		# across to the levers between the seats: his shoulder goes with it
		Vector2(0.14 + 0.10 * _thr, 0.34 + (absf((at["seats"][0] as Vector3).x) - 0.55) * 1.4).lerp(Vector2(0.10, 0.0), b) if deck \
			else (Vector2(0.12, -0.42) * b if id in SIDE else Vector2(0.08, 0.0) * b))
	error = me.reach_error(grips, feet)

## `n`'s place in this node's frame, whatever it hangs from.
func _in_me(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != self:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t
