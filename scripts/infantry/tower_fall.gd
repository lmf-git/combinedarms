class_name TowerFall
extends Node3D
## A tower on its way down, a storey at a time.
##
## Whichever way it goes, it goes by storeys. Its foot falls the height of the one that failed and
## hits what is under it: the floors still standing there, each smashed in its turn, and then the
## ground, where the lowest storey of what is falling bursts (`Breakage`) and the rest of it falls
## the height of that. The first of those blows are well apart and take half the way off it; then
## it gathers speed, and they run together into one long roar. Coming straight down, it gives way
## further up as well, where the first of the shock reaches, and closes up in two or three places
## at once. With the most of one side gone from under it, it leans over that way all the while, by
## jerks, its back breaks as it goes, and what meets the street flat bursts along its length from
## the foot to the end, each storey where it lands.
##
## It was one stiff box, turned about its foot and let down through the ground, what was under the
## ground cut off it in the drawing: a tower slid into the earth as a lift goes down its shaft.
## And what it came down on threw it back, for it was put back to where it had met it whenever it
## had been met a little late. Now what meets something bursts there, and the rest goes on: down,
## or stays where it is, and never back.
##
## Nothing in it that counts is chosen at random. Which way it goes and how far over comes from
## which walls are gone, what it meets from where that stands, and all of it is stepped a tick at
## a time: so it falls the same way on every machine in a match, onto the same buildings.
##
## What it is, as it is reckoned: a row of lengths one on the end of another, all in the one
## upright plane it falls in. `x` is along the ground from the foot of the side it goes over to,
## `y` the height over the ground there, and a length leans by `th` from upright, 0, to flat, a
## quarter turn.

const G := 9.81
## How much of its weight pulls it down between one blow and the next: the walls take the rest.
const WEIGHT := 0.9
## A blow leaves it 1 - TAKES / (1 + EASES * how many it has had) of its speed.
const TAKES := 0.6
const EASES := 0.22
## How fast it bursts along itself, lying in the street: metres a second.
const RUN := 52.0
## The most lengths it breaks into, and the fewest storeys that go on as a length.
const LENGTHS := 7
const STUMP := 3
## How far past the edges of what lands the walls and floors round it are broken too: a tower
## coming down tears out the bays beside where it hits, on every side, not a clean cut the width
## of itself.
const SPLASH := 5.0
## Longer than this on its way, whatever is left of it goes where it is.
const LONGEST := 26.0
## How long it waits, once it is down, for its heap to be laid.
const FADE := 2.4

## A length of it: storeys `i0` up to but not including `i1`.
class Length:
	var node: Node3D = null
	var from := 0.0          # how far up the tower the foot of its drawing is
	var i0 := 0
	var i1 := 0
	var th := 0.0            # how far over it is, and how fast it goes
	var w := 0.0
	var x := 0.0             # its foot, and how fast that is coming down
	var y := 0.0
	var v := 0.0
	var on: Length = null    # the one before, while it stands on the end of that
	var off := 0.0           # and how far past the end of it
	var tx := 0.0            # its far end, and how fast that is coming down
	var ty := 0.0
	var tv := 0.0
	var first := false
	var eat := 0             # how many more of its storeys burst at its foot
	var hits := 0
	var kick := 0.0          # what the next blow adds to `w`
	var rest := 0.0          # how long it has been still
	var air := 0.0           # or how long nothing has held it up
	var wave := -1.0         # lying down: how far the bursting has got past `i0`
	var laid := 0.0          # how far along the street its slabs have been laid
	var loose := 0           # storeys gone at its foot since a slab was laid for them
	var edge := 0.0          # gone over the edge of something: how far back what holds it is
	var gone := false
	var dust := -10.0
	var closed: Array[ClosedRun] = []
	var under: Node3D = null
	var over: Node3D = null

## Storeys of the block that were never opened, drawn as the block is, in one box, and cut
## shorter from either end as they go.
class ClosedRun:
	var mmi: MultiMeshInstance3D = null
	var mat: ShaderMaterial = null
	var size := Vector2.ONE
	var a := 0               # from which storey up to which, as it was made
	var b := 0

	## `whole`, the height of all the block that was closed: its windows are where they were.
	static func make(half: Vector2, whole: float, sty: Color, roof: Color) -> ClosedRun:
		var r := ClosedRun.new()
		r.size = half * 2.0
		r.mmi = BuildingShell.block_drawn(Vector3(half.x * 2.0, whole, half.y * 2.0), sty)
		r.mat = Facade.falling_material(roof)
		r.mat.set_shader_parameter("tall_u", whole)
		r.mat.set_shader_parameter("lit_u", 0.0)
		r.mmi.material_override = r.mat
		# (how long it is changes at a stroke, where its length only moves)
		r.mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		return r

	## From `lo` up to `hi` of the whole of it left, the foot of the whole being at `at`.
	func cut(lo: float, hi: float, at: Vector3) -> void:
		mmi.visible = hi - lo > 0.05
		if not mmi.visible:
			return
		mmi.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(size.x, hi - lo, size.y)), Vector3.ZERO))
		mmi.position = at + Vector3(0.0, lo, 0.0)
		mat.set_shader_parameter("foot_u", lo)

## Something standing along the line it falls: from `near` to `far` out, `top` high. Once it is
## struck it goes down under what has come down on it.
class Stop:
	var id := -1
	var shell: BuildingShell = null
	var near := 0.0
	var far := 0.0
	var foot := 0.0
	var top := 0.0
	var side := 0.0          # how far off to one side of the line it stands, -1 to 1
	var at := -1.0           # when it was struck
	var secs := 1.0

	func height(now: float) -> float:
		if at < 0.0:
			return top
		var e: float = clampf((now - at) / secs, 0.0, 1.0)
		return foot + (top - foot) * (1.0 - e * e)

var shell: BuildingShell = null
var lens: Array[Length] = []
## What it leaves lying in the street.
var fallen: FallenRubble = null
var _half := Vector2.ONE
var _hp := Vector3.ZERO          # the foot of the side it goes over to, in the building's frame
var _base := Basis()
var _g0 := Vector3.ZERO          # the ground under that
var _dir0 := Vector3.RIGHT
var _dir := Vector3.RIGHT
var _axis := Vector3.BACK
var _sgn := 1.0
var _across := 1.0               # half its breadth across the way it falls
var _depth := 1.0                # and its depth along it
var _up := PackedFloat32Array()  # how far up it the foot of each storey is, and its top
var _floors: Array = []          # the drawings of those that were opened; null for the rest
var _closed_from := 0
var _sty := Color()
var _roof := Color()
var _torn: Mesh = null
## The floors still standing under it, by storey, the next to go last; and what it stands on.
var _stand: Array[int] = []
var _level := 0.0
var _stops: Array[Stop] = []
var _jobs: Array = []
var _fronts: Array[float] = []
var _straight := false
var _broken := false
var _tip := 1.0
var _big := 1.0                  # its dust, against a house's (`CollapseDust.burst`)
var _psi := 0.0
var _psi_v := 0.0
var _t := 0.0
var _ticks := 0
var _eaten := 0
var _hurt := 0.0
var _thumped := -10.0
var _bits: Breakage = null
var _heap: Scenery.Rubble = null
var _heap_xf := Transform3D.IDENTITY     # where that goes, whatever has become of the building
var _spill: MultiMeshInstance3D = null
var _spilled: Array[Transform3D] = []
var _peak := 1.0
var _grown := 0.03
var _done := -1.0

# ------------------------------------------------------------------- it goes
## Storey `k` of `sh` has given way, and everything over it comes down: over towards `face` (one of
## the four ways the building looks, in its frame), `lop` of the way from straight down, 0, to
## clean over, 1.
static func start(sh: BuildingShell, k: int, face: Vector3, lop: float) -> TowerFall:
	var f := TowerFall.new()
	f.name = "FallingTower"
	f.shell = sh
	sh.get_tree().current_scene.add_child(f)
	f._begin(k, face, clampf(lop, 0.0, 1.0))
	return f

func _begin(k: int, face: Vector3, lop: float) -> void:
	var fr: Transform3D = shell.frame
	_half = shell.half
	_base = fr.basis.orthonormalized()
	_sty = shell.style if shell.style != Color() else Facade.style_of(shell.block_at.x, shell.block_at.z)
	if Scenery.current != null and is_instance_valid(Scenery.current):
		_roof = Scenery.current.block_roof(shell.block_at)
	var on_x: bool = absf(face.x) > 0.5
	_hp = Vector3(face.x * _half.x, shell._floor_y(k), face.z * _half.y)
	var foot: Vector3 = fr * Vector3(_hp.x, shell._gfy, _hp.z)
	_g0 = Vector3(foot.x, Sim.height_at(foot.x, foot.z), foot.z)
	_dir0 = (_base * face).normalized()
	_dir = _dir0
	_across = _half.y if on_x else _half.x
	_depth = 2.0 * (_half.x if on_x else _half.y)
	# a turn about z takes up towards -x; about x, towards +z
	_axis = Vector3(0, 0, 1) if on_x else Vector3(1, 0, 0)
	_sgn = -face.x if on_x else face.z
	_level = (fr * _hp).y - _g0.y if k > 0 else 0.0
	for j in k:
		_stand.append(j)
	_storeys(k)
	var n: int = _up.size() - 1
	var tall: float = _up[n]
	_torn = shell._torn_base()
	fallen = FallenRubble.make(shell.town if is_instance_valid(shell.town) else get_parent(), shell.town)
	_bits = Breakage.open(get_parent(), n + k, _half, _sty)
	var c: Vector3 = shell._block_c
	_heap_xf = Transform3D(Basis(Vector3.UP, fr.basis.get_euler().y), Vector3(c.x, Sim.height_at(c.x, c.z), c.z))
	_peak = maxf((shell._plan_base + shell._block_h - _heap_xf.origin.y) * Scenery.BLOCK_HEAP - 0.4, 1.0)
	_straight = lop < 0.35
	# square on, it goes down where it stands; lopsided, over
	_tip = lerpf(0.2, 1.0, clampf(lop * 2.0, 0.0, 1.0))
	_big = clampf(tall / 55.0, 1.0, 1.9)
	if _straight:
		_fronts.assign([0.36, 0.68] if n >= 30 else ([0.5] if n >= 14 else []))
	var l := Length.new()
	l.first = true
	l.i1 = n
	l.eat = n if _straight else ceili(n * (0.25 + 0.45 * (1.0 - lop)))
	l.y = (fr * _hp).y - _g0.y
	l.th = 0.02 + 0.05 * lop
	# the taller it is the longer it takes to get going
	l.w = (0.04 + 0.3 * lop) * clampf(sqrt(25.0 / tall), 0.3, 1.0)
	l.node = _section()
	lens.append(l)
	_dress(l)
	_place()
	# what was left of the storey that failed goes with a crack, and it is on its way
	_eat(l, 3.0)
	_trim(l)
	_place()
	l.node.reset_physics_interpolation()
	_end_of(l, 0.0)
	_look_ahead()

## Its storeys, from the one that failed up: the opened ones as they are, over them the block, cut
## into storeys of its own.
func _storeys(k: int) -> void:
	var open_n: int = shell.storeys.size()
	var y0: float = _hp.y
	var top: float = shell._plan_base + shell._block_h - shell.frame.origin.y
	if shell.upper:
		top = shell._floor_y(open_n - 1) + float((shell.storeys[open_n - 1] as Dictionary)["h"])
	_up.append(0.0)
	for j in range(k, open_n):
		var y1: float = shell._floor_y(j + 1) if j + 1 < open_n else (top if shell.upper else shell._built_top)
		_up.append(maxf(y1 - y0, _up[-1] + 0.5))
		var mv: Variant = (shell.storeys[j] as Dictionary)["mesh"]
		_floors.append(mv if j > k and is_instance_valid(mv) else null)
	_closed_from = _floors.size()
	if shell.upper:
		return
	var foot: float = _up[-1]
	var left: float = maxf(top - y0 - foot, 1.0)
	var n: int = maxi(1, roundi(left / shell._plan_sh))
	for i in n:
		_up.append(foot + left * float(i + 1) / float(n))
		_floors.append(null)

func _section() -> Node3D:
	var node := Node3D.new()
	node.name = "Section"
	add_child(node)
	return node

## The drawing of a length: the floors that were opened, moved over to it as they stood, holes and
## cracks and all; the closed ones as the block they were; and at either end of it that is not the
## tower's own, what it broke off at.
func _dress(l: Length) -> void:
	for i in range(l.i0, l.i1):
		var mv: Variant = _floors[i]
		if not is_instance_valid(mv):
			continue
		var mi: Node3D = mv
		mi.reparent(l.node, false)
		mi.transform = Transform3D(Basis(), Vector3(-_hp.x, -_hp.y - l.from, -_hp.z))
		mi.reset_physics_interpolation()
	# the glass goes with it, but is nothing a round can find any more
	Glass.let_go(l.node)
	var n: int = _up.size() - 1
	if l.i1 > _closed_from:
		var r := ClosedRun.make(_half, _up[n] - _up[_closed_from], Facade.raised(_sty), _roof)
		r.a = maxi(l.i0, _closed_from)
		r.b = l.i1
		l.closed.append(r)
		_cut(l, r)
		l.node.add_child(r.mmi)
	l.under = MeshKit.mi(_torn, "Torn")
	l.node.add_child(l.under)
	if l.i1 < n:
		_cap(l)
	_trim(l)

## The top of a length, where what was over it broke off.
func _cap(l: Length) -> void:
	l.over = MeshKit.mi(_torn, "Torn")
	l.over.basis = Basis(Vector3.RIGHT, PI)
	l.node.add_child(l.over)

func _cut(l: Length, r: ClosedRun) -> void:
	var foot: float = _up[_closed_from]
	var a: int = clampi(l.i0, r.a, r.b)
	var b: int = clampi(l.i1, r.a, r.b)
	r.cut(_up[a] - foot, _up[b] - foot, Vector3(-_hp.x, foot - l.from, -_hp.z))

## Some of it gone from one end or the other: what is drawn of it, down to what is left.
func _trim(l: Length) -> void:
	for r in l.closed:
		_cut(l, r)
	if is_instance_valid(l.under):
		l.under.position = Vector3(-_hp.x, _up[l.i0] - l.from, -_hp.z)
	if is_instance_valid(l.over):
		l.over.position = Vector3(-_hp.x, _up[l.i1] - l.from, -_hp.z)

func _tall(l: Length) -> float:
	return _up[l.i1] - _up[l.i0]

## Where the end of a length is now.
func _end_of(l: Length, delta: float) -> void:
	var run: float = _tall(l)
	var was: float = l.ty
	l.tx = l.x + sin(l.th) * run
	l.ty = l.y + cos(l.th) * run
	l.tv = (was - l.ty) / delta if delta > 0.0 else 0.0

# ------------------------------------------------------------------- a tick
func _physics_process(delta: float) -> void:
	if _done >= 0.0:
		_lie_down(delta)
		return
	if not is_instance_valid(shell):
		queue_free()
		return
	var _pf := Sim.prof_at()
	_step(delta)
	Sim.prof_end(&"town.topple", _pf)

func _step(delta: float) -> void:
	_t += delta
	_ticks += 1
	if _ticks % 45 == 0:
		_look_ahead()
	shell.leave_next()
	# (its heap a few ticks in, with nothing of it to be seen yet, and what spills from it before that)
	if _ticks == 6:
		_grow_spill()
	elif _ticks == 12:
		_grow_heap()
	# held off to one side, it slides off that side: turned away from it
	_psi_v *= 1.0 - minf(delta * 0.8, 1.0)
	_psi = clampf(_psi + _psi_v * delta, -0.9, 0.9)
	_dir = Basis(Vector3.UP, _psi) * _dir0
	var k := 0
	# (one of them may break in two on the way, and what comes off it is next)
	while k < lens.size():
		var l: Length = lens[k]
		if not l.gone:
			_stand_on(l, delta)
		if not l.gone:
			if l.wave >= 0.0:
				_go_along(l, delta)
			else:
				_turn(l, delta)
			_end_of(l, delta)
		k += 1
	_press(false)
	_place()
	SteelFrame.under(self, delta)
	# Whoever it is on now, where it is: in the street, on a roof it has reached, on a floor it is
	# coming down through.
	if _ticks % 4 == 0:
		shell._crush_who(func(p: Vector3) -> bool: return holds(p, 0.5))
	if _t < LONGEST and lens.any(func(q: Length) -> bool: return not q.gone):
		return
	for l in lens:
		if not l.gone:
			_all_of(l, 4.0)
	_press(true)
	_down()

## Its foot, falling, and what that comes down on.
func _stand_on(l: Length, delta: float) -> void:
	var sy: float
	var sv := 0.0
	if l.on != null and l.on.gone:
		# what it stood on has gone from under it: it is on its own foot now
		l.on = null
		l.eat = maxi(l.eat, ceili((l.i1 - l.i0) * 0.3))
	if l.on != null:
		l.x = l.on.tx + l.off
		sy = l.on.ty
		sv = l.on.tv
		if l.th < l.on.th:
			# it lags behind, and hangs on by its back
			l.x += _depth * (cos(l.th) - cos(l.on.th))
			sy += _depth * (sin(l.on.th) - sin(l.th))
	else:
		sy = _floor_at(l.x - l.edge, l.y)
		if l.first:
			sy = maxf(sy, _level)
	l.v += WEIGHT * G * delta
	l.y -= l.v * delta
	if l.y > sy:
		l.rest = 0.0
		l.air += delta
		return
	l.air = 0.0
	var hard: float = l.v - sv
	l.y = sy
	l.w += l.kick
	l.kick = 0.0
	if hard < 1.5 or l.wave >= 0.0:
		l.v = sv
		_at_rest(l, delta)
		return
	l.hits += 1
	l.v = sv + hard * (1.0 - TAKES / (1.0 + EASES * float(l.hits)))
	var at: Vector3 = _g0 + _dir * l.x + Vector3.UP * l.y
	if l.first and not _stand.is_empty():
		_smash_under(hard)
	elif l.eat > 0 or _tall(l) < _depth * 0.8:
		_eat(l, hard)
	_thump(at, clampf(1.0 + hard * 0.7, 2.0, 9.0), 2600.0)
	_shake(at, hard)
	if l.first:
		_give_way()

## Still, on what it stands on. What is too short to go over is crushed where it is, and what
## leans on something, a storey now and then.
func _at_rest(l: Length, delta: float) -> void:
	if l.wave >= 0.0:
		return
	l.rest += delta
	var short: bool = _tall(l) < _depth * 0.8
	if l.rest > (0.3 if short else 1.4) and (short or absf(l.w) < 0.05):
		_eat(l, 4.0)
		l.v = 1.0

## The storey standing under it goes, and it falls the height of that.
func _smash_under(hard: float) -> void:
	var j: int = _stand.pop_back()
	var y: float = shell._floor_y(j)
	var h: float = _level - ((shell.frame * Vector3(0.0, y, 0.0)).y - _g0.y)
	_level = (shell.frame * Vector3(0.0, y, 0.0)).y - _g0.y if j > 0 else 0.0
	if _bits != null:
		_bits.storey(shell.frame * Transform3D(Basis(), Vector3(0.0, y, 0.0)), _half, h, Breakage.CRUSHED, hard)
	shell._smash_storey(j)
	_cloud(Transform3D(_base, shell.frame * Vector3(0.0, y, 0.0)), -1.0, h * 1.4, 0.7)

## The lowest storey of a length bursts, and it falls the height of that. The last few of it go
## together.
func _eat(l: Length, hard: float) -> void:
	l.rest = 0.0
	if l.i1 - l.i0 <= STUMP:
		_all_of(l, hard)
		return
	var h: float = _up[l.i0 + 1] - _up[l.i0]
	_burst(l, l.i0, Breakage.CRUSHED, hard)
	_go_up(l, h)
	l.eat -= 1
	_eaten += 1
	if l.on == null and l.x > 6.0:
		# out past its own heap, it leaves what it was in the street
		l.loose += 1
		if l.loose >= 3:
			l.loose = 0
			_slab(l.x - 3.0, 6.4, l.y + h)

## What is `h` up it is its foot now.
func _go_up(l: Length, h: float) -> void:
	l.i0 += 1
	if l.on == null:
		l.x += h * sin(l.th)
	else:
		l.off += h * sin(l.th)
	l.y += h * cos(l.th)
	_trim(l)

## All that is left of a length, where it is.
func _all_of(l: Length, hard: float) -> void:
	var upright: bool = l.th < 0.8
	for i in range(l.i0, l.i1):
		_burst(l, i, Breakage.CRUSHED if upright and i < l.i1 - 1 else Breakage.OPEN, hard)
	_eaten += l.i1 - l.i0
	if l.wave >= 0.0:
		_lay(l, l.x + sin(l.th) * _tall(l), true)
	elif l.on == null and l.x > 6.0:
		_slab(l.x, 6.4, l.y + 3.0)
	_end_of(l, 0.0)
	l.gone = true
	l.node.visible = false

## Straight down, the shock of the first blows goes up it, and it gives way there too; over, its
## back breaks as it goes.
func _give_way() -> void:
	if _fronts.is_empty():
		return
	var top: Length = lens[-1]
	var at: int = roundi((_up.size() - 1) * float(_fronts.pop_front()))
	if top.gone or at - top.i0 < 4 or top.i1 - at < 5 or lens.size() >= LENGTHS:
		return
	var u := _split(top, at, at + 1, top.w * 0.9, 5.0)
	u.on = top
	u.eat = u.i1 - u.i0
	u.v = top.v

# --------------------------------------------------------------- it goes over
## How far over a length is after this tick, and what it meets on the way.
func _turn(l: Length, delta: float) -> void:
	var run: float = _tall(l)
	# as a rod does about its foot; a short one hardly
	var acc: float = 1.5 * G / maxf(run, 8.0) * sin(l.th) * _tip * clampf(run / _depth * 0.9, 0.0, 1.0)
	if l.on == null and l.air > 0.9:
		# thrown clear of everything, it goes on turning as it was
		acc = 0.0
	# half of it by jerks, as its foot comes down on something
	var falling: bool = l.v > 1.5
	l.w += acc * delta * (0.5 if falling else 1.0)
	if falling:
		l.kick += acc * delta * 0.5
	if not _straight and not _broken and l.first and l.th > 0.42 and run > 45.0:
		_broken = true
		var at: int = l.i0 + roundi((l.i1 - l.i0) * 0.56)
		var u := _split(l, at, at + 1, l.w * 0.72, 6.0)
		u.on = l
		u.eat = 2
		run = _tall(l)
	var want: float = l.th + l.w * delta
	# flat on the ground; or, up on something, down till the end of it is
	var deep: float = (_ground(l.x + run) - l.y) / run
	var lim: float = acos(clampf(deep, -1.0, 0.7))
	var by: Stop = null
	for st in _stops:
		var top: float = st.height(_t)
		if top - st.foot < 1.0:
			continue
		# its face lies on the near edge of the top of it, or on the far one
		for edge: float in [st.near, st.far]:
			var dx: float = edge - l.x
			if dx < 0.5:
				continue
			var on: float = Vector2(dx, top - l.y).length()
			if on > run + 1.0:
				continue
			var a: float = atan2(dx, top - l.y)
			if a >= lim or (st.at < 0.0 and want < a):
				continue
			if st.at < 0.0:
				_strike(l, st, on)
				return
			lim = a
			by = st
	if want < lim - 0.002 or (by == null and deep <= -1.0):
		l.th = want
		return
	# Resting on it: no faster than that gives way under it. And had it gone into it, it stays as
	# far in as it is: what is there bursts, and nothing turns back.
	var was: float = l.w
	l.w = clampf((lim - l.th) / maxf(delta, 1e-4), 0.0, was)
	l.th = maxf(lim, l.th)
	if by != null:
		_psi_v -= by.side * 0.35 * delta * (1.0 if lens.size() == 1 else 0.15)
		if l.x > by.near - 1.0 and l.th > 1.2:
			_begin_wave(l)
	elif l.y - _floor_at(l.x - l.edge, l.y) < 1.2 and l.th > 1.1:
		_begin_wave(l)
	elif l.i1 - l.i0 <= STUMP + 1:
		_all_of(l, 8.0)
	else:
		# its end in the street and its foot still up on something: it goes from that end
		_end_off(l, l.i1 - 1, 9.0)
		l.w = was * 0.9
		l.v *= 0.94

## It has come down on something: which goes down under it (`_bring_down`), and takes some of the
## way off it, the more the taller that is and the nearer the foot. It breaks across there, and
## what is past the break goes on over; if that is only the end of it, the end goes to pieces.
func _strike(l: Length, st: Stop, on: float) -> void:
	var tall: float = _up[-1]
	st.at = _t
	st.secs = _sink_time(st.top - st.foot)
	var r: float = clampf((st.top - st.foot) / tall, 0.0, 1.0) * clampf(1.2 - st.near / tall, 0.3, 1.0)
	var was: float = l.w
	var hard: float = maxf(was * on, 3.0)
	l.w *= clampf(1.0 - r * 1.8, 0.05, 0.8)
	_psi_v -= st.side * (0.12 + 0.5 * r) * (1.0 if lens.size() == 1 else 0.15)
	_bring_down(st, l)
	var j: int = l.i0
	while j < l.i1 - 1 and _up[j + 1] - _up[l.i0] < on:
		j += 1
	var past: int = l.i1 - j - 1
	if j - l.i0 < 2:
		# at its foot: it goes through that
		_eat(l, hard)
	elif past < STUMP + 1:
		_end_off(l, maxi(j - 1, l.i0 + 1), hard)
		l.w = was * 0.85
	elif l.th > 0.25 and was > 0.05 and lens.size() < LENGTHS and st.top - l.y > 5.0:
		var u := _split(l, j, j + 2, was * 0.9, hard)
		u.eat = 2
		u.v = hard * sin(l.th)
		l.eat = 0
	_thump(_g0 + _dir * st.near + Vector3.UP * st.top, 8.0, 2600.0)

## It breaks across: storeys `a` up to `b` of a length go, and what is over them is a length of its
## own from now on. Which stands on nothing yet, and turns at `w`.
func _split(l: Length, a: int, b: int, w: float, hard: float) -> Length:
	for i in range(a, b):
		_burst(l, i, Breakage.OPEN, hard)
	var u := Length.new()
	u.i0 = b
	u.i1 = l.i1
	u.from = _up[b]
	u.th = l.th
	u.w = w
	u.x = l.x + sin(l.th) * (_up[b] - _up[l.i0])
	u.y = l.y + cos(l.th) * (_up[b] - _up[l.i0])
	u.off = sin(l.th) * (_up[b] - _up[a])
	u.node = _section()
	l.i1 = a
	if is_instance_valid(l.over):
		l.over.reparent(u.node, false)
		u.over = l.over
		l.over = null
	_dress(u)
	_cap(l)
	_trim(l)
	lens.insert(lens.find(l) + 1, u)
	_end_of(l, 0.0)
	_end_of(u, 0.0)
	u.node.global_transform = _pose(u)
	u.node.reset_physics_interpolation()
	_hurt += 0.25
	return u

## The end of a length, from storey `a` up, gone to pieces on what it has hit.
func _end_off(l: Length, a: int, hard: float) -> void:
	for i in range(a, l.i1):
		_burst(l, i, Breakage.OPEN, hard)
	_eaten += l.i1 - a
	l.i1 = a
	if not is_instance_valid(l.over):
		_cap(l)
	_trim(l)

# ------------------------------------------------------ lying in the street
func _begin_wave(l: Length) -> void:
	l.wave = 0.0
	l.laid = l.x
	l.on = null
	_shake(_g0 + _dir * l.x, 14.0)

## Down, it bursts along itself from the foot, and what each storey comes to is laid where it was.
func _go_along(l: Length, delta: float) -> void:
	l.wave += RUN * delta
	while l.i0 < l.i1:
		var h: float = _up[l.i0 + 1] - _up[l.i0]
		if l.wave < h:
			break
		l.wave -= h
		_burst(l, l.i0, Breakage.OPEN, 6.0)
		_go_up(l, h)
		_eaten += 1
		_lay(l, l.x, false)
		if l.i1 - l.i0 > STUMP and l.y - _floor_at(l.x, l.y) > 7.0:
			# past the edge of what it came down on, with nothing under the rest of it
			_lay(l, l.x, true)
			l.wave = -1.0
			l.w = maxf(l.w, 0.3)
			l.edge = 3.0
			return
	if l.i0 >= l.i1:
		_lay(l, l.x, true)
		l.gone = true
		l.node.visible = false

## The street under it, as far as it has burst along that: whatever stood there, and its slabs.
func _lay(l: Length, to: float, last: bool) -> void:
	while to - l.laid > 0.5:
		# two storeys of it to a slab, or three
		var seg: float = 6.4 if _hash(l.laid) < 0.55 else 9.6
		if to - l.laid < seg:
			if not last:
				return
			seg = to - l.laid
		if seg > 2.0:
			_slab(l.laid + seg * 0.5, seg, l.y + _depth * 0.35)
		l.laid += seg

func _hash(x: float) -> float:
	return fmod(absf(x) * 0.618034 + float(shell.block_id) * 0.1379, 1.0)

## A length of it lying in the street, `seg` along: two slabs across if it is broad, flattened to a
## third of its depth, each laid on whatever is under it. Worked out from where it lay, so it lies
## the same on every machine. Seen to drop there from `y`.
func _slab(x: float, seg: float, y: float) -> void:
	var at: Vector3 = _g0 + _dir * x
	var side := Vector3(_dir.z, 0.0, -_dir.x)
	for s: float in [-0.7, 0.0, 0.7]:
		var q: Vector3 = at + side * _across * s
		TownSet.crush(Vector3(q.x, Sim.height_at(q.x, q.z), q.z), seg * 0.6 + 1.0, _dir * 4.0)
	shell._crush_at(Vector3(at.x, Sim.height_at(at.x, at.z), at.z), maxf(_across, seg * 0.5) + 1.0)
	if not is_instance_valid(fallen):
		return
	var m: int = 2 if _across * 2.0 > 22.0 else 1
	var one: float = _across * 2.0 / float(m)
	for j in m:
		var hsh: float = _hash(x * 1.7 + float(j) * 3.1)
		var thick: float = minf(clampf(_depth * (0.28 + 0.14 * hsh), 3.0, 12.0), minf(one, seg) * 0.68)
		fallen.add_piece(at + side * ((float(j) + 0.5) * one - _across), Vector3(one * 0.94, thick, seg * 0.94),
			atan2(_dir.x, _dir.z) + (hsh - 0.5) * 0.14, _sty, _g0.y + y)

# ------------------------------------------------------------ what is seen of it
## Where a length is: its foot over the street, turned the way the whole of it has turned, and
## over by as much as it is.
func _pose(l: Length) -> Transform3D:
	var b: Basis = Basis(Vector3.UP, _psi) * _base * Basis(_axis, _sgn * l.th)
	var foot: Vector3 = _g0 + _dir * l.x + Vector3.UP * l.y
	return Transform3D(b, foot - b.y * (_up[l.i0] - l.from))

func _place() -> void:
	var hurt: float = clampf(_hurt + _t * 0.06, 0.0, 1.0)
	for l in lens:
		if l.gone:
			continue
		l.node.global_transform = _pose(l)
		for r in l.closed:
			r.mat.set_shader_parameter("broken", clampf(hurt + l.th * 0.3, 0.0, 1.0))
	_heap_up(maxf(float(_eaten) / maxf(float(_up.size() - 1) * 0.7, 1.0), lens[0].th / 1.1))

## Storey `i` of a length bursts where it is.
func _burst(l: Length, i: int, how: int, hard: float) -> void:
	var xf: Transform3D = _pose(l) * Transform3D(Basis(), Vector3(-_hp.x, _up[i] - l.from, -_hp.z))
	var h: float = _up[i + 1] - _up[i]
	if _bits != null:
		_bits.storey(xf, _half, h, how, hard, _dir * hard * 0.35 * sin(l.th))
	var mv: Variant = _floors[i]
	if is_instance_valid(mv):
		(mv as Node3D).visible = false
	if _t - l.dust > 0.16:
		l.dust = _t
		if l.th < 1.0:
			_cloud(Transform3D(Basis(Vector3.UP, _psi) * _base, xf.origin), -1.5, h * 1.5, clampf(0.25 + hard * 0.05, 0.3, 0.8), _dir * hard * 0.4 * sin(l.th))
		else:
			_cloud_along(l.x, l.y)

func _cloud(xf: Transform3D, lo: float, hi: float, strength: float, push := Vector3.ZERO) -> void:
	CollapseDust.burst(get_parent(), xf, _half, lo, hi, strength, push, _big)

## The dust of a storey of it bursting in the street, thrown on ahead of the rest.
func _cloud_along(x: float, y: float) -> void:
	var at: Vector3 = _g0 + _dir * (x + 2.0)
	CollapseDust.burst(get_parent(), Transform3D(Basis(Vector3.UP, atan2(_dir.x, _dir.z)),
		Vector3(at.x, _g0.y + y, at.z)), Vector2(_across, 4.0), 0.0, _depth * 0.7, 0.45, _dir * 7.0, _big)

func _thump(at: Vector3, db: float, reach: float) -> void:
	if _t - _thumped < 0.13:
		return
	_thumped = _t
	Sfx.play_at(get_parent(), "thump", at, db, randf_range(0.36, 0.52), reach)

## The ground jumps under whoever stands near enough.
func _shake(at: Vector3, hard: float) -> void:
	var w: Variant = get_parent().get("walker")
	if is_instance_valid(w) and w is Walker:
		(w as Walker).shaken(clampf(hard * 0.035, 0.05, 0.4) * clampf(1.0 - (w as Walker).global_position.distance_to(at) / 220.0, 0.0, 1.0))

## Where it stood, how tall all of it was, and who brought it down.
func stood_at() -> Vector3:
	return _g0

func how_tall() -> float:
	return _up[-1]

func brought_by() -> Node:
	return shell._crusher if is_instance_valid(shell) and is_instance_valid(shell._crusher) else null

## What is left of a length, in the frame of its node.
func box_of(l: Length) -> AABB:
	return AABB(Vector3(-_hp.x - _half.x, _up[l.i0] - l.from, -_hp.z - _half.y),
		Vector3(_half.x * 2.0, _up[l.i1] - _up[l.i0], _half.y * 2.0))

## Is `p` in what is falling?
func holds(p: Vector3, pad := 0.0) -> bool:
	for l in lens:
		if l.gone:
			continue
		var q: Vector3 = l.node.global_transform.affine_inverse() * p
		if absf(q.x + _hp.x) < _half.x + pad and absf(q.z + _hp.z) < _half.y + pad \
				and q.y > _up[l.i0] - l.from and q.y < _up[l.i1] - l.from + pad:
			return true
	return false

# -------------------------------------------------------- what it comes down on
func _ground(x: float) -> float:
	var p: Vector3 = _g0 + _dir * x
	return Sim.height_at(p.x, p.z) - _g0.y

## How high what there is to stand on is, `x` along, for something `from` high: the ground, its own
## heap, as much of it as has gone into that, or the top of something it has come down on, which is
## still going down under it. (Not one it is in already, below the top of that.)
func _floor_at(x: float, from: float) -> float:
	var y: float = _ground(x)
	if x < 8.0:
		y = maxf(y, _peak * 0.55 * float(_eaten) / float(_up.size()) * (1.0 - maxf(x, 0.0) / 8.0))
	for st in _stops:
		if st.at < 0.0 or x < st.near - 0.5 or x > st.far + 0.5:
			continue
		var top: float = st.height(_t)
		if top < from + 1.0:
			y = maxf(y, top)
	return y

## How long something `h` high takes to go down under a tower lying on it.
static func _sink_time(h: float) -> float:
	return clampf(sqrt(maxf(h, 1.0)) * 0.55, 1.2, 5.0)

## Everything standing along the line it is falling, looked for a couple of times a second: other
## things come down meanwhile, and it turns. What it has struck already is as it was.
func _look_ahead() -> void:
	var had := {}
	var keep: Array[Stop] = []
	for st in _stops:
		if st.at >= 0.0:
			keep.append(st)
			had[st.id] = true
	_stops = keep
	var long: float = _up[-1] + 12.0
	var end: Vector3 = _g0 + _dir * long
	for tv in TownSet.live:
		if not is_instance_valid(tv):
			continue
		for h in (tv as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]) or h[6] == shell:
				continue
			var o: BuildingShell = h[6]
			if had.has(o.block_id) or Obstacles.gone(o.block_id) or Obstacles.is_rubble(o.block_id):
				continue
			_stands(o.block_id, o, o.frame.origin, o.half, o.frame.basis.get_euler().y, o._plan_base + o._block_h, long)
	var pad: float = _across + 20.0
	for id in Obstacles.ids_in(Vector2(minf(_g0.x, end.x) - pad, minf(_g0.z, end.z) - pad),
			Vector2(maxf(_g0.x, end.x) + pad, maxf(_g0.z, end.z) + pad)):
		if not Obstacles._squash.has(id) or had.has(id) or id == shell.block_id or Obstacles._shelled.has(id) \
				or Obstacles.gone(id) or Obstacles.is_rubble(id):
			continue
		var hv: Vector2 = Obstacles.half_of(id)
		if hv.x < 2.0 or hv.y < 2.0:
			continue
		_stands(id, null, Obstacles.centre_of(id), hv, Obstacles.yaw_of(id), Obstacles.top_of(id), long)

func _stands(id: int, o: BuildingShell, c: Vector3, hv: Vector2, yaw: float, top: float, long: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var side := Vector3(_dir.z, 0.0, -_dir.x)
	# how far it reaches either way of its middle, along the fall and across it
	var ax: float = absf(_dir.dot(b.x)) * hv.x + absf(_dir.dot(b.z)) * hv.y
	var cr: float = absf(side.dot(b.x)) * hv.x + absf(side.dot(b.z)) * hv.y
	var q: Vector3 = c - _g0
	var d: float = q.dot(_dir)
	var s: float = q.dot(side)
	# (what it would only brush past is left alone)
	if d + ax < 1.0 or d - ax > long or absf(s) > _across + cr - 1.5:
		return
	var st := Stop.new()
	st.id = id
	st.shell = o
	st.near = maxf(d - ax, 0.6)
	st.far = d + ax
	st.foot = Sim.height_at(c.x, c.z) - _g0.y
	st.top = top - _g0.y
	st.side = clampf(s / (_across + cr), -1.0, 1.0)
	_stops.append(st)

## What is struck comes down: the walls and floors of an opened building that are under it, from the
## top of them down as it comes (`_press`); one not opened, whole, a storey at a time (`BlockFall`).
## And who is in it, or on its roof.
func _bring_down(st: Stop, l: Length) -> void:
	var g0: Vector3 = _g0
	var dir: Vector3 = _dir
	var side := Vector3(dir.z, 0.0, -dir.x)
	var lo: float = maxf(st.near, l.x) - 1.0
	var hi: float = minf(st.far, l.x + _tall(l)) + 1.0
	var broad: float = _across + 1.0
	if is_instance_valid(st.shell):
		var inside := func(p: Vector3, pad: float) -> bool:
			var q: Vector3 = p - g0
			var d: float = q.dot(dir)
			return d > lo - pad and d < hi + pad and absf(q.dot(side)) < broad + pad
		_jobs.append([st, inside, st.shell.storeys.size()])
	elif not Obstacles.gone(st.id):
		var c: Vector3 = Obstacles.centre_of(st.id)
		var hv: Vector2 = Obstacles.half_of(st.id)
		var turn := Basis(Vector3.UP, Obstacles.yaw_of(st.id)).inverse()
		var top: float = Obstacles.top_of(st.id) + 2.5
		BlockFall.start(get_parent(), st.id, st.secs, dir)
		shell._crush_who(func(p: Vector3) -> bool:
			var q: Vector3 = turn * (p - c)
			return absf(q.x) < hv.x + 0.5 and absf(q.z) < hv.y + 0.5 and p.y < top)
		if st.top - st.foot > 8.0:
			_top_off(st, c, hv)
		if Scenery.current != null and is_instance_valid(Scenery.current):
			Scenery.current.lay_heap(st.id)
	var mid: Vector3 = _g0 + _dir * (lo + hi) * 0.5
	CollapseDust.burst(get_parent(), Transform3D(Basis(Vector3.UP, atan2(_dir.x, _dir.z)),
		Vector3(mid.x, _g0.y + st.foot, mid.z)), Vector2(broad, (hi - lo) * 0.5), 0.0,
		(st.top - st.foot) * 0.9 + 4.0, 0.8, _dir * 8.0, clampf((st.top - st.foot) / 40.0, 1.0, 1.8))

## The top of a block it came down on, broken off and thrown down the way it was struck: slabs that
## lie with its own, on the block's heap and in the street past it.
func _top_off(st: Stop, c: Vector3, hv: Vector2) -> void:
	var broad: float = maxf(hv.x, hv.y)
	var h: float = st.top - st.foot
	var n: int = 2 if broad < 14.0 else 3
	var side := Vector3(_dir.z, 0.0, -_dir.x)
	var sty: Color = Scenery.current.block_style(c) if Scenery.current != null \
		and is_instance_valid(Scenery.current) else Facade.style_of(c.x, c.z)
	for k in n:
		var u: float = (float(k) + 0.5) / float(n) * 2.0 - 1.0
		var size := Vector3(hv.x * 2.0 / float(n) * 0.9, clampf(h * 0.15, 2.0, 6.0), hv.y * 1.2)
		fallen.add_piece(c + _dir * (broad * 0.6 + h * 0.2) + side * u * broad * 0.6, size,
			Obstacles.yaw_of(st.id) + u * 0.15, sty, _g0.y + st.top)

## The opened buildings it is coming down through: a few times a second, everything of them under it
## higher than it has got to; and when it has got to the bottom, all of it there, and the rest of
## the building left to stand or fall as it can.
func _press(all: bool) -> void:
	if _jobs.is_empty() or (not all and _ticks % 10 != 0):
		return
	for jb in _jobs.duplicate():
		var st: Stop = jb[0]
		if not is_instance_valid(st.shell):
			_jobs.erase(jb)
			continue
		var o: BuildingShell = st.shell
		var under: Callable = jb[1]
		if all or _t - st.at >= st.secs:
			o.crushed_under(under, SPLASH)
			_jobs.erase(jb)
			continue
		var y: float = _g0.y + st.height(_t)
		o.crushed_under(under, SPLASH, y)
		# what that was, a storey at a time
		while int(jb[2]) > 1 and int(jb[2]) <= o.storeys.size() \
				and (o.frame * Vector3(0.0, o._floor_y(int(jb[2]) - 1), 0.0)).y > y:
			jb[2] = int(jb[2]) - 1
			var j: int = jb[2]
			Breakage.one(get_parent(), o.frame * Transform3D(Basis(), Vector3(0.0, o._floor_y(j), 0.0)), o.half,
				float((o.storeys[j] as Dictionary)["h"]), o.style, Breakage.OPEN, 6.0, _dir * 3.0,
				func(p: Vector3) -> bool: return under.call(p, 0.0))

# -------------------------------------------------------------------- its heap
## The heap it will leave where it stood (`Scenery.Rubble`), growing round its foot as it goes down
## into it, and the spill of it out past the walls.
func _grow_heap() -> void:
	_heap = Scenery.Rubble.ghost_of(self, _heap_xf, shell._block_half, _peak)
	_raise(_heap)

func _grow_spill() -> void:
	var xf: Transform3D = _heap_xf
	var h2: Vector2 = shell._block_half
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(xf.origin.round())
	var all: Array[Transform3D] = []
	var run: float = (h2.x + h2.y) * 4.0
	for k in clampi(int(run * 1.6), 60, 220):
		var side: int = k % 4
		var u: float = rng.randf_range(-1.05, 1.05)
		var far: float = pow(rng.randf(), 1.8) * Scenery.Rubble.SPILL
		var p := Vector3(u * h2.x, 0.0, (h2.y + far) * (1.0 if side == 0 else -1.0)) if side < 2 \
			else Vector3((h2.x + far) * (1.0 if side == 2 else -1.0), 0.0, u * h2.y)
		var big: float = lerpf(2.6, 0.5, far / Scenery.Rubble.SPILL) * rng.randf_range(0.6, 1.2)
		var w: Vector3 = xf * p
		# (it stays there, and is nothing to stop anybody: no higher than one steps over)
		var thick: float = minf(big * 0.6, 0.45)
		p.y = Sim.height_at(w.x, w.z) - xf.origin.y + thick * 0.25
		all.append(Scenery.Rubble.lump(Basis(Vector3(rng.randf_range(-1, 1), 0.0, 1.0).normalized(),
			rng.randf_range(-1.0, 1.0) * minf(0.5, 0.22 / big)) * Basis(Vector3.UP, rng.randf() * TAU), Vector3(big * 1.3, thick, big), p))
	_spilled = all
	_spill = Scenery.Rubble.lumps("Spill", all)
	_spill.top_level = true
	_spill.transform = xf
	add_child(_spill)
	_raise(_spill)

## How much of the heap has come down, 0 to 1. It never goes back.
func _heap_up(e: float) -> void:
	if e <= _grown:
		return
	_grown = minf(e, 1.0)
	_raise(_heap)
	_raise(_spill)

func _raise(n: Variant) -> void:
	if is_instance_valid(n):
		var b: Basis = (n as Node3D).transform.basis.orthonormalized()
		(n as Node3D).transform.basis = b * Basis.from_scale(Vector3(1.0, _grown, 1.0))

## Down, all of it.
func _down() -> void:
	_done = 0.0
	if _bits != null:
		_bits.close()
	# low, round its own foot: what was over it is lying in the street now
	CollapseDust.burst(get_parent(), shell.frame, _half, 0.0, 14.0, 1.0, _dir * 5.0, _big)
	shell._has_toppled()

## Nothing goes on moving once it is down. The heap the building leaves is laid, the same as this
## one in the same place, and what spilled round it in the street is that one's from now on.
func _lie_down(delta: float) -> void:
	_done += delta
	_heap_up(1.0)
	var at: Vector3 = _heap_xf.origin
	for h: Variant in Scenery.Rubble.live:
		if is_instance_valid(h) and Vector2((h as Node3D).global_position.x - at.x, (h as Node3D).global_position.z - at.z).length() < 2.0:
			if is_instance_valid(_spill):
				(h as Scenery.Rubble).spilled(_spill, _spilled)
			queue_free()
			return
	if _done > FADE:
		queue_free()

# ------------------------------------------------------------------- a block
## A town block nobody has opened, brought down where it can be seen to: a storey at a time, from
## the top, by a tower lying on it and as fast as that comes down through it; or from the foot, as
## a tower goes, by whatever took its legs away. Only to look at: its heap is in the field already.
class BlockFall extends Node3D:
	## The most of them at a time that a bomb has levelled: a nuclear strike levels a town.
	const MOST := 8
	static var _live := 0
	var _half := Vector2.ONE
	var _h := 1.0
	var _sh := 3.1
	var _n := 1
	var _lo := 0             # what is left of it, in storeys
	var _hi := 1
	var _secs := 0.0         # 0, from the foot
	var _t := 0.0
	var _y := 0.0
	var _v := 0.0
	var _hits := 0
	var _push := Vector3.ZERO
	var _sty := Color()
	var _roof := Color()
	var _run: ClosedRun = null
	var _bits: Breakage = null
	var _c := Transform3D.IDENTITY

	## Block `id`, pressed flat in `secs`; or, with none, falling into itself.
	static func start(world: Node, id: int, secs: float, push: Vector3) -> void:
		var c: Vector3 = Obstacles.centre_of(id)
		var here: bool = Scenery.current != null and is_instance_valid(Scenery.current)
		of(world, Transform3D(Basis(Vector3.UP, Obstacles.yaw_of(id)), c), Obstacles.half_of(id), Obstacles.height_of(id), secs, push,
			Scenery.current.block_style(c) if here else Facade.style_of(c.x, c.z), Scenery.current.block_roof(c) if here else Color())

	## A block that a bomb has taken the legs from, `size` across as it was drawn at `at`.
	static func levelled(sc: Scenery, at: Transform3D, size: Vector3, roof: Color) -> void:
		if not Breakage.off and _live < MOST and Effects.px(at.origin, size.y) > 24.0:
			of(sc.get_parent(), Transform3D(at.basis.orthonormalized(), at.origin), Vector2(size.x, size.z) * 0.5, size.y, 0.0,
				Vector3.ZERO, sc.block_style(at.origin), roof)

	static func of(world: Node, xf: Transform3D, half: Vector2, h: float, secs: float, push: Vector3, sty: Color, roof: Color) -> void:
		if Breakage.off or world == null or not world.is_inside_tree() or not Effects.seen(xf.origin, h):
			return
		var f := BlockFall.new()
		f.name = "BlockFalling"
		f._c = xf
		f._half = half
		f._h = h
		f._n = maxi(1, roundi(h / TownSet.STOREY))
		f._sh = h / float(f._n)
		f._hi = f._n
		f._secs = secs
		f._push = Vector3(push.x, 0.0, push.z).limit_length(1.0)
		f._sty = sty
		f._roof = roof
		world.add_child(f)

	func _enter_tree() -> void:
		_live += 1

	func _exit_tree() -> void:
		_live -= 1

	func _ready() -> void:
		top_level = true
		global_transform = _c
		reset_physics_interpolation()
		_run = ClosedRun.make(_half, _h, _sty, _roof)
		_run.mat.set_shader_parameter("broken", 0.6)
		_run.cut(0.0, _h, Vector3.ZERO)
		add_child(_run.mmi)
		_bits = Breakage.open(get_parent(), _n, _half, _sty)

	func _physics_process(delta: float) -> void:
		_t += delta
		if _secs > 0.0:
			# the front of it, where the tower has got to (`Stop.height`)
			var e: float = clampf(_t / _secs, 0.0, 1.0)
			var top: float = _h * (1.0 - e * e)
			while _hi > 0 and top < (float(_hi) - 0.55) * _sh:
				_hi -= 1
				_go(_hi, Breakage.OPEN, 5.0)
			if _hi <= 0:
				_end()
				return
			_run.cut(0.0, float(_hi) * _sh, Vector3.ZERO)
			return
		_v += G * WEIGHT * delta
		_y = maxf(_y - _v * delta, 0.0)
		if _y <= 0.0:
			_hits += 1
			_go(_lo, Breakage.CRUSHED if _hi - _lo > 2 else Breakage.OPEN, _v)
			_v *= 1.0 - TAKES / (1.0 + EASES * float(_hits))
			_lo += 1
			_y = _sh
			if _hi - _lo <= 1:
				while _lo < _hi:
					_go(_lo, Breakage.OPEN, _v)
					_lo += 1
				_end()
				return
		var foot: float = float(_lo) * _sh
		_run.cut(foot, _h, Vector3(0.0, _y - foot, 0.0))

	## Storey `i` of it goes.
	func _go(i: int, how: int, hard: float) -> void:
		var y: float = float(i) * _sh if _secs > 0.0 else 0.0
		var xf: Transform3D = _c * Transform3D(Basis(), Vector3(0.0, y, 0.0))
		if _bits != null:
			_bits.storey(xf, _half, _sh, how, hard, _push * 3.5)
		if i % 2 == 0 or _n < 4:
			CollapseDust.burst(get_parent(), _c, _half, y, y + _sh * 1.5, 0.45, _push * 5.0, clampf(_h / 40.0, 1.0, 1.8))
			Sfx.play_at(get_parent(), "thump", xf.origin, 2.0, randf_range(0.5, 0.7), 1400.0)

	func _end() -> void:
		if _bits != null:
			_bits.close()
		Effects.over(self)
		set_physics_process(false)
