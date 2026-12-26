class_name Walker
extends Node3D
## The player on foot. Moves over the analytic terrain (the world has no
## collision mesh), looks with the mouse, fights with what he is carrying, and
## can climb into any jet in the "boardable" group.
##
## One body and one rig in both views: first person puts the eye in the head and
## hides the head, third person pulls the camera back over the right shoulder.
## The weapon is where `Pilot.animate` puts it either way, so what you see in
## your hands is what anyone else sees you holding.

## See `WalkerArms`.
var arms := WalkerArms.new(self)

## See `WalkerClimb`.
var climb := WalkerClimb.new(self)
var cover := WalkerCover.new(self)

signal board_requested(jet)
## At the helm of the aircraft he is walking about in: into the seat.
signal seat_requested(jet)
signal station_requested(jet)
signal died(where)

const EYE := 1.62
const EYE_CROUCH := 1.02
const WALK := 4.0
const RUN := 7.4
const CROUCH := 2.1
const GRAV := 18.0
## Swimming: how far below the surface his feet hang when he floats (head
## and shoulders out), and how fast he goes, and flat out.
const SWIM_FEET := 1.35
const SWIM := 1.4
const SWIM_FAST := 2.2
const JUMP := 6.6
const MAG := 30
const BASE_FOV := 74.0
## Shoulder width, near enough, for deciding what he fits through.
const BODY_R := 0.42

## What he is carrying is `Firearm.KIT`: one entry per weapon, each with its
## own magazine and its own spare rounds.
var kit_idx := 0
## What is actually on him: two long guns and a sidearm, as indices into the
## kit. Anything else has to be picked up off the road, and takes the place of
## whatever is in his hands when he does.
var slots: Array = [0, 1, 4]
## A can on the muzzle of everything that takes one. Quieter, no flash, and
## nobody three streets away turns round; a little off the muzzle velocity.
var suppressed := false

## Whether the weapon in his hands has one on it. Each weapon of a class is
## fitted on its own; anything picked up off the road, and the sidearm, goes
## by `suppressed`.
func is_quiet() -> bool:
	var g: Dictionary = gun_spec()
	return bool(g.get("quiet", suppressed)) and Firearm.can_suppress(g)

## What to carry: two long guns by name, and whether they are suppressed.
func set_loadout(primary: String, second: String, quiet: bool) -> void:
	var a: int = Firearm.index_of(primary)
	var b: int = Firearm.index_of(second)
	if b == a:
		b = (a + 1) % 4
	_mods = {}
	slots = [a, b, Firearm.index_of("pistol")]
	suppressed = quiet
	slot = 0
	rearm()
	_take_up(a, false)
var slot := 0
var _rounds: Array = []
var _spare: Array = []
var grenades := 2
## His equipment (`Charge`): which, and how many he still has to set down.
var equip := "claymore"
var equip_n := 2
## The sights' adjustment on each weapon, by kit index: elevation up and
## windage right, in milliradians. A round leaves the bore so as to cross the
## line of sight at the weapon's zero, and these move where it goes from there
## -- a tenth of a mil a click on an optic, half a mil on irons.
var elev_mil := {}
## How far each slot's variable scope is wound in: 1 is its widest field,
## `zoom_max` its closest. Kept per weapon, like the turrets.
var scope_mag := {}
var wind_mil := {}
## For a harness: the zero to use instead of the weapon's own, in metres.
var zero_override := -1.0
## A ballistic vest's worth of protection left: half of every hit goes into it
## instead of into him until it is used up. See `SupplyCrate`.
var armour := 0.0
## How much of each hit the armour takes: half for a vest, most of it for the
## juggernaut's suit.
var armour_k := 0.5
## In the JUGGERNAUT suit: no sprinting, slower everywhere, the minigun.
var juggernaut := false

## Where a weapon is sighted in: the range at which the round crosses the line
## of sight. A battle zero for irons and dots, further out for a scope.
func zero_of(g: Dictionary) -> float:
	if zero_override > 0.0:
		return zero_override
	return float(g.get("zero", 300.0 if g.get("scope", false) else 100.0))

## A bore direction moved by what is dialled on weapon `i`: elevation about
## the line of sight's across axis, windage about up.
func turrets(aim: Vector3, look: Vector3, i: int) -> Vector3:
	var across: Vector3 = look.cross(Vector3.UP)
	if across.length() > 0.01:
		aim = aim.rotated(across.normalized(), float(elev_mil.get(i, 0.0)) * 0.001)
	return aim.rotated(Vector3.UP, -float(wind_mil.get(i, 0.0)) * 0.001).normalized()

## Where weapon `g` sends a round fired from `from` while the eye at `start`
## looks along `look`: across the line of sight at its zero, then the turrets.
func zeroed_aim(g: Dictionary, i: int, from: Vector3, start: Vector3, look: Vector3) -> Vector3:
	var lay_at: Vector3 = start + look * zero_of(g)
	var aim: Vector3 = arms._lay(from, lay_at, float(g["muzzle"]), 9.81, false, Firearm.drag_of(g))
	return turrets(aim, look, i)

## The size of one click on this weapon's sights, in mils.
func click_of(g: Dictionary) -> float:
	return 0.1 if (g.get("scope", false) or g.get("dot", false)) else 0.5

## Into the JUGGERNAUT suit: the plate, and the minigun in his hands in place of
## his long gun.
const JUGG_ARMOUR := 500.0
func suit_up() -> void:
	juggernaut = true
	armour = JUGG_ARMOUR
	armour_k = 0.8
	var mg: int = Firearm.index_of("minigun")
	_rounds[kit_idx] = ammo
	_spare[kit_idx] = spare
	var into: int = 0
	for i in slots.size():
		if not bool(Firearm.KIT[int(slots[i])].get("hand", false)):
			into = i
			break
	slots[into] = mg
	slot = into
	_rounds[mg] = int(Firearm.KIT[mg]["mag"])
	_spare[mg] = 0
	_take_up(mg)

## The modes a weapon's selector has, best first.
static func modes_of(g: Dictionary) -> Array:
	if g.has("modes"):
		return g["modes"]
	if not bool(g.get("auto", false)) or g.has("launcher"):
		return ["semi"]
	match String(g.get("id", "")):
		"lmg", "minigun", "aa20":
			return ["auto"]
		"glock":
			return ["auto", "semi"]
	return ["auto", "burst", "semi"]

## What each is called to him.
static func mode_name(m: String) -> String:
	return {"top": "TOP ATTACK", "direct": "DIRECT"}.get(m, m.to_upper())

func mode_now() -> String:
	var m: Array = modes_of(gun_spec())
	var cur := String(fire_mode.get(kit_idx, m[0]))
	return cur if m.has(cur) else String(m[0])

## How far the sights wander at rest with this weapon, in radians: a long
## scoped rifle most, a pistol held out at arm's length next, a carbine least.
static func sway_of(g: Dictionary) -> float:
	if g.has("sway"):
		return float(g["sway"])
	if g.get("scope", false):
		return 0.0060
	if g.get("hand", false):
		return 0.0035
	if g.has("launcher"):
		return 0.0040
	return 0.0025

const BREATH_HOLD := 4.0       # seconds of it
const BREATH_BACK := 5.0       # seconds to get it all back

## A tick of the sights wandering, of holding a breath, and of whether the
## weapon is rested on something.
func _steady(delta: float) -> void:
	var g: Dictionary = gun_spec()
	mounted = _rested(g)
	steadying = _ads > 0.5 and Sim.held(&"throttle_up") and not _gasp and breath > 0.0
	if steadying:
		breath = maxf(breath - delta / BREATH_HOLD, 0.0)
		if breath <= 0.0:
			_gasp = true
	else:
		breath = minf(breath + delta / BREATH_BACK, 1.0)
		if _gasp and breath > 0.35:
			_gasp = false
	var amp: float = sway_of(g)
	amp *= 0.45 if prone else (0.7 if crouching else 1.0)
	# out of wind, and under fire, it wanders more
	amp *= 1.0 + (1.0 - stamina) * 1.6 + suppression * 1.5
	if _gasp:
		amp *= 1.8
	if mounted:
		amp *= 0.15
	if steadying:
		amp *= 0.12
	# only on the sights: from the hip the spread is the wander
	amp *= clampf(_ads, 0.0, 1.0)
	_sway_t += delta
	var t: float = _sway_t
	var want := Vector2(sin(t * 0.83) * 0.85 + sin(t * 2.17 + 1.3) * 0.30,
		sin(t * 1.21 + 0.7) * 0.65 + sin(t * 3.05) * 0.22) * amp
	sway = sway.lerp(want, clampf(delta * 6.0, 0.0, 1.0))

## Whether the weapon is resting on something: lying down with a long gun,
## or on the sights with a ledge, a sill or a wall top just under the
## fore-end -- the right height to put it on.
func _rested(g: Dictionary) -> bool:
	if g.get("hand", false) or g.has("launcher") or _ads < 0.5:
		return false
	if prone:
		return true
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var eye: Vector3 = body.eye_pos()
	for reach in [0.45, 0.65]:
		var fore: Vector3 = eye + fwd * float(reach) + Vector3(0.0, -0.16, 0.0)
		var top: float = Obstacles.top_at(fore.x, fore.z)
		var gap: float = fore.y - top
		if gap > -0.08 and gap < 0.22:
			return true
	return false

func _through_armour(amount: float) -> float:
	if armour <= 0.0:
		return amount
	var taken: float = minf(amount * armour_k, armour)
	armour -= taken
	if armour <= 0.0:
		Sim.report("armour spent" if juggernaut else "vest spent", Sim.Ev.BAD)
	return amount - taken
## What else he has to throw, on a key of its own (`Grenade.LOBS`), and how many.
var lob := "flash"
var lobs := 2
## When he can see again, by the clock, and how long he was blinded for, for
## the picture to fade back by.
var _flash_until := 0.0
var flash_span := 1.0

## How suppressed he is, 0 to 1: rounds going close past, or into what he is
## behind. The weapon wanders, the sights come up slower, the edges of the
## world close in and his wounds do not start to mend until it stops. Lying
## down or kneeling he takes less of it.
var suppression := 0.0
var _supp_quiet := 9.0

func suppress(amount: float, _from: Vector3) -> void:
	if not is_alive():
		return
	var low: float = 0.55 if prone else (0.8 if crouching else 1.0)
	suppression = minf(suppression + amount * low, 1.0)
	_supp_quiet = 0.0
	# a flinch, the way a hit is one
	_recoil += randf_range(0.004, 0.010) * amount * 3.0

## A stun grenade went off where he could see it.
func blind(secs: float) -> void:
	if secs > flash_left():
		_flash_until = Time.get_ticks_msec() * 0.001 + secs
		flash_span = secs

## Seconds of not being able to see that he has left.
func flash_left() -> float:
	return maxf(_flash_until - Time.get_ticks_msec() * 0.001, 0.0)
## Which side he is on. Not called `team`: everything that hunts by `team`
## expects a vehicle on the other end of it.
var side := 0
## The match he is fighting in, if any -- told about noise and deaths.
var arena: Node = null
## Wounds close up when nobody has hit him for a while.
var regen := false

## Weapons as he has them fitted: sight, grip, magazine. Anything not in
## here is as it comes out of the table.
var _mods: Dictionary = {}

func spec_of(i: int) -> Dictionary:
	return _mods.get(i, Firearm.KIT[i % Firearm.KIT.size()])

func gun_spec() -> Dictionary:
	return spec_of(kit_idx)

## Deploy as a class: its two weapons, set up the way its owner left them.
func apply_class(c: Dictionary) -> void:
	var a: int = Firearm.index_of(String(c["primary"]))
	var b: int = Firearm.index_of(String(c["second"]))
	if b == a:
		b = (a + 1) % 4
	# each as its owner left that weapon, not both as he left the class
	equip = Charge.of(c)
	equip_n = int(Charge.CARRY.get(equip, 2))
	lob = Grenade.of(c)
	var fit_a: Dictionary = Firearm.setup_for(c, String(c["primary"]))
	_mods = {a: Firearm.fitted(String(c["primary"]), fit_a),
		b: Firearm.fitted(String(c["second"]), Firearm.setup_for(c, String(c["second"])))}
	# and the sidearm the class carries, as it was left on the bench
	var side_id: String = Firearm.sidearm_of(c)
	var sd: int = Firearm.index_of(side_id)
	if sd != a and sd != b:
		_mods[sd] = Firearm.fitted(side_id, Firearm.setup_for(c, side_id))
	slots = [a, b, sd]
	# (which way his missile goes, as the bench left it and not as he last had it)
	fire_mode.erase(Firearm.index_of("javelin"))
	suppressed = bool(fit_a.get("quiet", false))
	slot = 0
	rearm()
	_take_up(a, false)

## An aircraft the launcher is looking at, and how long it has been.
var lock_target: Node3D = null
var lock_t := 0.0
const LOCK_TIME := 1.3
## Half the angle the seeker sees, in degrees: what the ring in the sight is.
const SEEK_CONE := 7.0

func lock_time() -> float:
	return float(gun_spec().get("lock", LOCK_TIME))

## The same for what he has in his hands: the Javelin's is a gate in the middle of a
## picture that he can bring closer, and goes by how close it is.
func seek_cone() -> float:
	return clampf(look_fov * 0.15, 0.8, 4.0) if _atgm() else SEEK_CONE

func _atgm() -> bool:
	return String(gun_spec().get("launcher", "")) == "atgm"

## His face in the Javelin's launch unit: its picture is what he sees
## (`FootHud._draw_unit`), and none of himself.
func on_unit() -> bool:
	return not third and _ads > 0.85 and not dead and _atgm()

var cam: Camera3D
## Where the view would be with nobody looking round: what the rounds, the
## glasses and the throw go along. Holding ALT in third person swings the
## camera round him (`_free_yaw`, `_free_pitch`) without turning him, so
## shooting has to be taken from here and not from the camera.
var _aim_xf := Transform3D.IDENTITY
var _free_yaw := 0.0
var _unturn_t := 0.0
var _free_pitch := 0.0
var _freeing := false
var body: Pilot
var weapon: Node3D
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var third := false
var on_floor := true
## In water too deep to stand in: afloat at the surface, slow, and nothing
## that needs a floor -- no jumping, crouching, going prone or sprinting.
var swimming := false
var crouching := false
## The aircraft or the vehicle he is standing at. (Null once that has gone: one removed
## beside him was asked what it was, every frame, by the line that offers him a seat.)
var target_jet: Node = null:
	get:
		return target_jet if is_instance_valid(target_jet) else null
var ammo := MAG
var spare := 0
var reloading := 0.0
var health := 100.0
var dead := false
## Putting things up (`BuildMode`): the weapon is down and nothing is picked up.
var building := false
var last_attacker: Node = null
## True while the deploy screen is up. He is already standing at the start
## line behind it, and the match only took him off the infantry's list: the
## armour, the aircraft and every shell and stray round could still find him,
## so a player could be killed while still choosing a class.
var sheltered := false

## Out of the fight until DEPLOY is pressed: nothing can pick him as a target
## and nothing that lands near him does any harm.
func shelter(on: bool) -> void:
	sheltered = on
	if on:
		remove_from_group("hittable")
	elif not dead and not is_in_group("hittable"):
		add_to_group("hittable")

## Sights held up without the button, for the harness to photograph.
var hold_ads := false
## Sights latched up: ALT and the right button put them up and leave them
## there, so a long watch down a street is not a finger held on a button. The
## same again takes them down, and so does breaking into a run. The right
## button on its own is still held to aim, as it always was.
var ads_latched := false
## How far into the sights he is, 0 hip and 1 shouldered.
var _ads := 0.0
## How far he is keeping it up through a reload, with the aim held (`Pilot.in_kept`).
var _kept := 0.0
## How far the view is magnified for aiming: the camera's own field, or on a
## glass sight the field the scope's picture is worked to (`ScopeView`).
var look_fov := BASE_FOV
var scope_view: ScopeView = null
## Where the first-person view is in his own frame (the camera is this, put out
## into the world). See `_view`.
var view_local := Transform3D()
## Field glasses, on B: the bomb bay lever in a cockpit and nothing at all out
## here. Up to the eyes they are eight power, and they come down again for
## anything the hands are wanted for -- the trigger, the sights, a reload, a run.
const BINO_FOV := 9.0
var binos := false
var _bino := 0.0
var _glass_rng := -1.0
var _glass_t := 0.0

## True while looking through the glasses.
func glassing() -> bool:
	return _bino > 0.9 and not dead

## How far off the ground under the cross is, or -1 for sky. Asked a few times
## a second, not every frame.
func glass_range() -> float:
	return _glass_rng

func _range_glass() -> void:
	var from: Vector3 = _aim_xf.origin
	var dir: Vector3 = -_aim_xf.basis.z
	var at: Vector3 = Sim.ground_along(from, dir, 12000.0, 4.0, 2.0, 0.03)
	_glass_rng = from.distance_to(at) if at != Vector3.INF else -1.0
	var wall: float = Obstacles.segment(from, from + dir * 600.0)
	if wall < 1.0 and (_glass_rng < 0.0 or wall * 600.0 < _glass_rng):
		_glass_rng = wall * 600.0
## 1 with the weapon lifted clear of a wall it would otherwise be stuck into.
var _block := 0.0
var _lean := 0.0
var _eye := EYE
var _shot_cd := 0.0
var _recoil := 0.0
var _bloom := 0.0
## The sights wandering on their own -- heartbeat, breathing, arms that are
## not a tripod -- as an offset on where he is looking, yaw and pitch.
var sway := Vector2.ZERO
var _sway_t := 0.0
## Holding his breath to steady it: how much breath is left, 0 to 1, and
## whether he has run out and is shaking until he has some back.
var breath := 1.0
var _gasp := false
var steadying := false
## The weapon rested on something -- a sill, a wall top, the ground prone.
var mounted := false
## Fire select, by kit index: "auto", "burst" or "semi".
var fire_mode := {}
var _fall_peak := 0.0
var _trigger_was := false
var _reload_span := 1.0
var _pump_in := 0.0
## The pump being worked after a shot, 0 to 1, or -1: what the hands show.
var _pump_t := -1.0
var _sprint := false
var _steps_seen := 0
var _since_hit := 99.0
var _yaw_was := 0.0
var _pitch_was := 0.0
## Wind. A sprint spends it and standing gets it back.
var stamina := 1.0
var _winded := false
var _sprint_s := 0.0
## Sliding out of a sprint: seconds left, and which way.
var _slide := 0.0
var _slide_dir := Vector3.ZERO
## Going over or up something: "vault" or "climb", and the path it takes.
var _trav := ""
## Picking something up: how far through, and what.
var _grab_t := -1.0
var _grab_item: Node3D = null
var _near_drop: Node3D = null
## 0 standing, 1 crouched, 2 prone. Toggled, not held: on a Mac a click with
## CTRL down arrives as the *right* button, so a crouch that had to be held
## turned every shot fired from it into nothing at all.
var stance := 0

## His body, from above a step to the top of his head, inside a bridge deck.
func _in_deck(at: Vector3) -> bool:
	var top: float = [1.75, 1.0, 0.8][clampi(stance, 0, 2)]
	return Sim.roads.deck_overlaps(at, BODY_R, Sim.roads.BRIDGE_STEP + 0.1, top)
var prone := false
## On a wall: which structure, the face he is on, and the view he had before.
var _wall := -1
var near_ladder: Array = []
## The harness holding W for him on a wall.
var test_climb := 0.0
const VAULT_MAX := 1.3            # higher than this is a climb
const CLIMB_MAX := 2.85           # higher than this is a wall
## What the HUD draws: how wide the weapon is wandering, and what just happened.
var spread_now := 0.0
var hit_t := 0.0
var hit_head := false
var kill_t := 0.0
var hurt_t := 0.0
var hurt_from := Vector3.ZERO

## Under canopy after an ejection. The pilot settles at a steady sink rate,
## steers the drift, and arrives without breaking anything.
var chute := false
const CHUTE_FALL := -6.0
const CHUTE_DRIFT := 7.0
## What it costs to meet something hard. On his feet it goes by how far he has come down: a storey is nothing,
## two are half of him and three are the end. Against a wall it is the whole of him that meets it, and it goes by
## how fast: under a canopy held back on its brakes nothing, left to fly by itself half of him, and run on at
## full tilt he is dead. (It took six storeys to kill anybody, and he slid down whatever he flew into
## without a scratch.)
const DROP_SAFE := 3.4
const DROP_DEAD := 9.0
const KNOCK_SAFE := 3.5
const KNOCK_DEAD := 9.0
## As fast as he can be carried along the ground, or at a wall he has jumped at, and still have his feet and his hands
## out in front of him.
const CARRIED := 11.0
## What a canopy left to itself comes down at (some 17 m/s, what with his weight on it) he can land with. Run on, or
## in a hard turn, it is more, and every metre a second more than this costs him `HARD`.
const SOFT_LANDING := 18.0
const HARD := 12.0
var _canopy: MeshInstance3D = null
var _chute_turn := 0.0
var _chute_sink := -6.0
## Throwing: how far through, or negative.
var _throw_t := -1.0
# When standing inside an aircraft the walker becomes a child of that hold and
# all of its movement is solved in the hold's local frame. Riding the parent
# transform is what keeps occupants stable no matter what the jet does.
var frame: Node3D = null
## Carried: crouched in the door of something flying, at `ride_at` in its
## frame. He can look about and nothing else -- a scripted ride in (see
## `InsertionHelo`). Null on his feet.
var ride: Node3D = null
var ride_at := Vector3.ZERO
## On a fast rope: sliding straight down it, from wherever he is to the first
## floor under the line through `rope`, then on his feet. INF off it.
var rope := Vector3.INF
## How fast a man comes down a fast rope, at most, and how he brakes for the
## last few metres.
const RAPPEL := 7.0
signal roped_down()
var frame_half := Vector3.ZERO
var frame_owner: Node = null:
	get:
		return frame_owner if is_instance_valid(frame_owner) else null

func _ready() -> void:
	body = Pilot.new()
	body.build(Pilot.SUIT, Pilot.HELMET, Color(0, 0, 0, 0), Look.mine())
	add_child(body)
	for i in Firearm.KIT.size():
		_rounds.append(0)
		_spare.append(0)
	rearm()
	_take_up(int(slots[0]), false)
	cam = Camera3D.new()
	cam.far = 45000.0
	# A centimetre. On the sights the receiver and the stock run back under
	# the eye to the cheek, and at three the near plane sliced them open: a
	# hard-edged hole in the bottom of every sight picture, worst on the short
	# guns. The depth buffer is reversed, so the far ground does not pay for it.
	cam.near = 0.01
	# and `Planet.follow`, which sets every frame's planes, keeps it
	cam.set_meta(&"near_need", 0.01)
	cam.fov = BASE_FOV
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	scope_view = ScopeView.new(self)
	add_child(scope_view)
	add_to_group("hittable")
	# what a ship under way carries with her when he is aboard (`CargoShip`)
	add_to_group("walkers")
	# The weapon is placed relative to the eye every tick. With the body
	# interpolated and the camera not, the two were a tick apart and the rifle
	# shivered in the hands whenever the view moved.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## A full load again: what a man has when he walks back out of the armoury.
func rearm() -> void:
	for i in Firearm.KIT.size():
		var g: Dictionary = spec_of(i)
		var carried: bool = slots.has(i)
		_rounds[i] = int(g["mag"]) if carried else 0
		_spare[i] = 0
		if carried:
			_spare[i] = int(g["mag"]) * int(g["spare"]) if not g.get("shells", false) \
				else int(g["spare"])
	grenades = 2
	lobs = int(Grenade.CARRY.get(lob, 2))
	equip_n = int(Charge.CARRY.get(equip, 2))
	suppression = 0.0
	_flash_until = 0.0
	ammo = int(_rounds[kit_idx])
	spare = int(_spare[kit_idx])
	reloading = 0.0

## The next thing that he is short of, out of a box of ammunition (`Charge`): a magazine for what
## is in his hands, then for the rest of what he carries, and then what he throws and what he
## puts down. How long he waits for another; 0 when he has all that he can carry.
func top_up() -> float:
	_rounds[kit_idx] = ammo
	_spare[kit_idx] = spare
	for i: int in [kit_idx] + slots:
		var g: Dictionary = spec_of(i)
		var shells: bool = g.get("shells", false)
		var full: int = int(g["spare"]) * (1 if shells else int(g["mag"]))
		if int(_spare[i]) >= full:
			continue
		_spare[i] = mini(int(_spare[i]) + (6 if shells else maxi(int(g["mag"]), 1)), full)
		spare = int(_spare[kit_idx])
		Sfx.play_ui(get_tree().current_scene, "mag_in", -10.0)
		return 9.0 if g.has("launcher") else 2.2
	if grenades < 2:
		grenades += 1
	elif lobs < int(Grenade.CARRY.get(lob, 2)):
		lobs += 1
	elif equip == "repair" and equip_n < 100:
		equip_n = mini(equip_n + 25, 100)
	elif equip == "quad" and equip_n <= 0 and quad == null:
		equip_n = 100
	elif not equip in Charge.KITS and equip != "quad" and equip_n < int(Charge.CARRY.get(equip, 2)):
		equip_n += 1
	else:
		return 0.0
	Sfx.play_ui(get_tree().current_scene, "cloth", -10.0)
	return 7.0

func _take_up(i: int, noisy := true) -> void:
	arms._pack_tube()
	kit_idx = i
	body.equip(gun_spec(), is_quiet())
	weapon = body.gun_node
	ammo = int(_rounds[kit_idx])
	spare = int(_spare[kit_idx])
	reloading = 0.0
	_shot_cd = 0.38                     # bringing it up takes a moment
	_bloom = 0.0
	_pump_in = 0.0
	if noisy and is_inside_tree():
		Sfx.play_ui(get_tree().current_scene, "cloth", -10.0, randf_range(0.9, 1.1))

## Going up out of an aeroplane in his seat (`Crew.eject`): how long until it
## lets go of him and his canopy opens, or negative; and the seat, if there was
## one to bring.
var _seat_t := -1.0
var _seat: Node3D = null
## Long enough to be well over the fin when the air takes hold of him.
const SEAT_FOR := 0.7

## Away in `seat` -- out of the aeroplane, and still in its own measurements,
## his hips in it at `hips` -- at whatever speed he has been given.
func ride_seat(seat: Node3D, hips: Vector3) -> void:
	_seat_t = SEAT_FOR
	on_floor = false
	var world: Node = get_tree().current_scene
	var under: Vector3 = Vector3.UP * Pilot.SEAT_HIP * Pilot.STATURE
	Effects.muzzle_flash(world, global_position, Vector3.DOWN, 2.4, self)
	Sfx.play_at(world, "launch", global_position, 4.0, 1.7, 900.0)
	_seat = seat
	if seat == null:
		return
	add_child(seat)
	seat.transform = Transform3D(Basis.IDENTITY, under - hips)
	# the rocket under it, burning for the way up the rails and a little over
	var smoke: Puffs = Effects.trail_particles(Color(0.93, 0.92, 0.90), 1.3, 260)
	smoke.lifetime = 2.2
	smoke.direction = Vector3.DOWN
	smoke.speed = Vector2(4.0, 12.0)
	smoke.position = hips - Vector3.UP * 0.2
	smoke.emitting = true
	seat.add_child(smoke)
	get_tree().create_timer(SEAT_FOR * 0.6, false, true).timeout.connect(Effects.leave_smoke.bind(smoke, smoke.lifetime))

func _tick_seat(delta: float) -> void:
	_seat_t -= delta
	if _seat_t > 0.0:
		return
	_seat_t = -1.0
	_canopy_out()
	if not is_instance_valid(_seat):
		return
	# let go of, and down from under him on its own
	var xf: Transform3D = _seat.global_transform
	remove_child(_seat)
	AirframeDebris.throw(get_tree().current_scene, _seat, xf, global_position + Vector3.UP * 3.0, vel,
		Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0)), 5.0, false)
	_seat = null

## A drop of `metres` on to his feet, in points of health. The AI's men go by it as well.
static func fall_hurts(metres: float) -> float:
	return maxf(metres - DROP_SAFE, 0.0) / (DROP_DEAD - DROP_SAFE) * 100.0

## And being carried into something at `speed`.
static func knock_hurts(speed: float) -> float:
	return maxf(speed - KNOCK_SAFE, 0.0) / (KNOCK_DEAD - KNOCK_SAFE) * 100.0

## Hurt by his own weight, and by nobody else: `how` is what the kill feed calls it. A vest is no help with that.
func _smashed(amount: float, how: String) -> void:
	Sfx.play_at(get_tree().current_scene, "thump", global_position,
		lerpf(-12.0, -1.0, clampf(amount / 80.0, 0.0, 1.0)), 1.25)
	var vest: float = armour
	armour = 0.0
	var was: String = KillFeed.cause
	KillFeed.cause = how
	take_hit(amount, self)
	KillFeed.cause = was
	armour = vest

## Slow enough yet to catch hold of something on the way down.
func _can_catch() -> bool:
	return vel.y * vel.y < 2.0 * GRAV * DROP_SAFE

## In the way of him in the air, from `was`: the face of `id` that he meets. Something no higher than his shins he only
## catches his feet on.
func _met(id: int, was: Vector3) -> void:
	if id < 0 or Vector2(vel.x, vel.z).length() < KNOCK_SAFE:
		return
	var way: Vector3 = Obstacles.face_of(id, was)["n"]
	way.y = 0.0
	if way.length() < 0.5:
		return
	var to: Vector3 = global_position
	global_position = Vector3(was.x, to.y, was.z)
	_runs_into(way.normalized(), clampf((Obstacles.top_of(id) - was.y) / 1.2, 0.3, 1.0))
	if not dead:
		global_position = to

## Carried into something: under a canopy, in the seat, or thrown. What counts is as much of his speed as goes into
## it, `way` being where its face looks, and that much of it he has lost. `much` is how much of him it meets.
func _runs_into(way: Vector3, much := 1.0) -> void:
	var into: float = -(vel.x * way.x + vel.z * way.z)
	if into < (KNOCK_SAFE if chute else CARRIED):
		return
	vel.x += way.x * into
	vel.z += way.z * into
	_smashed(knock_hurts(into) * much, "crash")

## He meets what is under him, `along` being what he was doing over the ground. Under a canopy it goes by what it was
## sinking at, and on a hillside that faces him by the flying as well.
func _comes_down(along: float) -> void:
	var here: Vector3 = global_position
	var into: float = -_fall_peak
	var hurt := 0.0
	if chute:
		into = -vel.y
		hurt = maxf(into - SOFT_LANDING, 0.0) * HARD
		if absf(here.y - Sim.height_at(here.x, here.z)) < 0.6:
			var up: Vector3 = Sim.normal_at(here.x, here.z)
			hurt += knock_hurts(-(vel.x * up.x + vel.z * up.z))
	else:
		hurt = fall_hurts(into * into / (2.0 * GRAV))
	hurt += maxf(along - CARRIED, 0.0) * 4.0
	if hurt > 0.0:
		_smashed(hurt, "fall")
	elif into > 3.0:
		Sfx.play_at(get_tree().current_scene, "land", here,
			clampf(-16.0 + into * 1.2, -16.0, -4.0), randf_range(0.9, 1.1), 50.0)
		_recoil -= 0.03
	if chute and not dead:
		set_chute(false)
		if hurt < 1.0:
			Sim.report("down safe — canopy cut", Sim.Ev.GOOD)
		else:
			Sim.report("down hard — canopy cut", Sim.Ev.BAD)

func _canopy_out() -> void:
	set_chute(true)
	Sim.report("canopy — %s brakes it. Hit nothing at full tilt" % Sim.keys.label(&"pitch_up", "S"), Sim.Ev.GOOD)

## Nobody under it any more: it comes down after him and folds up on itself. (It hung in the sky where he had been.)
func _canopy_loose() -> void:
	set_chute(false)
	if _canopy == null or get_parent() == null:
		return
	var c := MeshInstance3D.new()
	c.mesh = canopy()
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_parent().add_child(c)
	c.global_transform = _canopy.global_transform
	var under: float = Firearm.floor_for(global_position)
	var takes: float = clampf((c.global_position.y - under) / 5.0, 0.8, 14.0)
	var t := c.create_tween()
	t.tween_property(c, "global_position:y", under + 0.15, takes)
	t.parallel().tween_property(c, "scale", Vector3(1.1, 0.14, 1.1), minf(takes, 2.2))
	t.tween_interval(6.0)
	t.tween_callback(Effects.over.bind(c))

## Put the canopy up or cut it away. The mesh is made the first time it is
## needed, so a pilot who never ejects never carries one.
func set_chute(on: bool) -> void:
	chute = on
	if on and _canopy == null:
		_canopy = MeshInstance3D.new()
		_canopy.name = "Canopy"
		_canopy.mesh = canopy()
		_canopy.position = Vector3(0.0, 4.6, 0.0)
		add_child(_canopy)
	if _canopy != null:
		_canopy.visible = on
	if on and _rigging == null:
		_rigging = MeshInstance3D.new()
		_rigging.name = "Rigging"
		_rigging.mesh = ImmediateMesh.new()
		_rigging.top_level = true
		_rigging.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rigging.material_override = MeshKit.once(&"rigging", func() -> Material:
			var lm := StandardMaterial3D.new()
			lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			lm.albedo_color = Color(0.82, 0.80, 0.74)
			return lm)
		add_child(_rigging)
	if _rigging != null:
		_rigging.visible = on
		if not on:
			(_rigging.mesh as ImmediateMesh).clear_surfaces()

static func canopy() -> Mesh:
	return MeshKit.once(&"canopy", func() -> Mesh:
		var dome := SphereMesh.new()
		dome.radius = 3.2
		dome.height = 3.2
		dome.is_hemisphere = true
		dome.radial_segments = 20
		dome.rings = 8
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.86, 0.53, 0.20)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.9
		dome.material = mat
		return dome)

## The rigging under the canopy: the suspension lines fanned down from the
## skirt to a riser each side, and the risers down through his hands to the
## harness at his shoulders. The canopy hung over him with nothing joining the
## two, so he was a man falling slowly under an orange dome.
var _rigging: MeshInstance3D = null
const RIG_LINES := 14
func _rig_lines() -> void:
	if not chute or _rigging == null or not is_instance_valid(_canopy) \
			or body.risers.size() < 2:
		return
	_rigging.global_transform = Transform3D.IDENTITY
	var im := _rigging.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var cxf: Transform3D = _canopy.global_transform
	var up: Vector3 = global_transform.basis.y
	for sgn in [-1.0, 1.0]:
		var hand: Vector3 = body.risers[0 if sgn < 0.0 else 1]
		# the confluence links, a hand's span over the grip
		var link: Vector3 = hand + up * 0.45
		var sh: Node3D = body.arm_l if sgn < 0.0 else body.arm_r
		# riser: harness at the shoulder, up through the hand to the link
		im.surface_add_vertex(sh.global_position)
		im.surface_add_vertex(hand)
		im.surface_add_vertex(hand)
		im.surface_add_vertex(link)
		# this side's half of the skirt
		for i in RIG_LINES:
			var a: float = PI * (float(i) + 0.5) / float(RIG_LINES)
			# x across the canopy: the left lines go to the left riser
			var rim := Vector3(sgn * sin(a) * 3.15, 0.0, cos(a) * 3.15)
			im.surface_add_vertex(link)
			im.surface_add_vertex(cxf * rim)
	im.surface_end()

func activate() -> void:
	cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if Sim.menu_open:
		return
	if not cam.current or dead:
		return
	# On the sights the arrow keys are the turrets: up and down elevation,
	# left and right windage, a click at a time.
	if e is InputEventKey and (e as InputEventKey).pressed and _ads > 0.5 \
			and not gun_spec().has("launcher"):
		var kc: Key = (e as InputEventKey).keycode
		var click: float = click_of(gun_spec())
		var de := 0.0
		var dw := 0.0
		match kc:
			KEY_UP:
				de = click
			KEY_DOWN:
				de = -click
			KEY_RIGHT:
				dw = click
			KEY_LEFT:
				dw = -click
			KEY_HOME:
				# back to the zero, both turrets
				if float(elev_mil.get(kit_idx, 0.0)) != 0.0 or float(wind_mil.get(kit_idx, 0.0)) != 0.0:
					elev_mil[kit_idx] = 0.0
					wind_mil[kit_idx] = 0.0
					Sfx.play_ui(get_tree().current_scene, "clink", -14.0, 1.2)
				get_viewport().set_input_as_handled()
				return
		if de != 0.0 or dw != 0.0:
			elev_mil[kit_idx] = clampf(float(elev_mil.get(kit_idx, 0.0)) + de, -20.0, 40.0)
			wind_mil[kit_idx] = clampf(float(wind_mil.get(kit_idx, 0.0)) + dw, -20.0, 20.0)
			Sfx.play_ui(get_tree().current_scene, "clink", -16.0, 1.6)
			get_viewport().set_input_as_handled()
			return
	# On a variable scope the wheel winds the power up and down.
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and _ads > 0.5:
		var bi: MouseButton = (e as InputEventMouseButton).button_index
		var top: float = float(gun_spec().get("zoom_max", 1.0))
		if top > 1.0 and (bi == MOUSE_BUTTON_WHEEL_UP or bi == MOUSE_BUTTON_WHEEL_DOWN):
			var m: float = float(scope_mag.get(kit_idx, 1.0))
			m = clampf(m * (1.2 if bi == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), 1.0, top)
			# land on the ends exactly rather than a hair off them
			if absf(m - top) < 0.02:
				m = top
			elif absf(m - 1.0) < 0.02:
				m = 1.0
			scope_mag[kit_idx] = m
			Sfx.play_ui(get_tree().current_scene, "clink", -20.0, 2.2)
			get_viewport().set_input_as_handled()
			return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := Sim.mouse_rel(e as InputEventMouseMotion)
		if _freeing:
			_free_yaw = clampf(_free_yaw - mm.x * 0.0042, -PI, PI)
			_free_pitch = clampf(_free_pitch - mm.y * 0.0042, -1.1, 1.1)
			return
		# slower through the sights, in proportion to how far they magnify
		var k: float = 0.0032 * lerpf(1.0, look_fov / BASE_FOV, maxf(_ads, _bino))
		yaw -= mm.x * k
		pitch = clampf(pitch - mm.y * k, -1.4, 1.35)

## Carried along by something he is standing on that moves -- a ship under
## way and turning (`CargoShip`): `xf` takes where he was to where he is now.
## He goes with it, turned with it, and so does his way on and every place he
## is holding on to in the world -- the rope he is on, the edge he is climbing.
func frame_shift(xf: Transform3D) -> void:
	global_position = xf * global_position
	var turn: float = atan2(-xf.basis.x.z, xf.basis.x.x)
	yaw += turn
	vel = xf.basis * vel
	if rope != Vector3.INF:
		rope = xf * rope
	climb._trav_a = xf * climb._trav_a
	climb._trav_b = xf * climb._trav_b
	climb._trav_grip = xf * climb._trav_grip

## Step into an aircraft hold: reparent, keep the world pose, zero the velocity.
func enter_frame(hold: Node3D, jet: Node) -> void:
	if hold == null or not is_instance_valid(hold):
		return
	var world_xf := global_transform
	get_parent().remove_child(self)
	hold.add_child(self)
	# Where he was, but standing square to the floor: keeping his world
	# orientation kept the bank the aircraft had as he stepped in, and with
	# only his heading set from then on he leaned with it for the whole ride.
	var local: Transform3D = hold.global_transform.affine_inverse() * world_xf
	var face: Vector3 = -local.basis.z
	var local_yaw: float = atan2(-face.x, -face.z) if Vector2(face.x, face.z).length() > 0.01 else 0.0
	transform = Transform3D(Basis(Vector3.UP, local_yaw), local.origin)
	frame = hold
	frame_owner = jet
	frame_half = hold.get_meta("half", Vector3(2.0, 2.2, 6.0))
	vel = Vector3.ZERO
	position.y = maxf(position.y, 0.0)
	yaw = local_yaw
	# riding something that is itself interpolated
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	Sim.report("aboard — the bridge is forward, up the stairs" if jet is Starship \
		else "aboard — walk aft off the ramp to jump", Sim.Ev.INFO)

## How far an open ramp comes down: see `JetFactory` and `Aircraft._animate`.
const RAMP_ANGLE := deg_to_rad(22.0)
var _boarding_ramp := false
## Standing on a transport's ramp from outside (see `_ramp_floor`).
var _on_ramp := false

## How far either side of the middle of `hold`'s ramp a man can stand, a
## fraction `t` of the way down it: the deck narrows to the tail
## (`JetFactory`), and he was held up over the air beside the narrow end.
static func _ramp_half(hold: Node, t: float, fallback: float) -> float:
	var r: Node = hold.get_node_or_null("Ramp") if hold != null else null
	if r == null or not r.has_meta("deck_w"):
		return fallback
	var w: PackedFloat32Array = r.get_meta("deck_w")
	var f: float = clampf(t, 0.0, 1.0) * float(w.size() - 1)
	var i: int = mini(int(f), w.size() - 2)
	return lerpf(w[i], w[i + 1], f - float(i)) - 0.3

## The ramp of a transport standing open with its hold behind it: a floor up
## into the aircraft. It had nothing under it, and the hold had no way in but
## a key pressed somewhere near the tail -- the ramp was a picture you walked
## through. Walked up, it puts him in the hold at the top. Another player's
## transport too, when its ramp is down on every screen.
## How far down the ramp of `hold` is tipped, part way open: from lying along
## the belly, shut (rising, so negative), to `RAMP_ANGLE` open. The same as the
## aircraft turns the ramp it draws.
static func _ramp_tilt(hold: Node, anim: float) -> float:
	var r: Node = hold.get_node_or_null("Ramp") if hold != null else null
	var shut: float = float(r.get_meta("shut_angle", 0.0)) if r != null else 0.0
	return lerpf(-shut, RAMP_ANGLE, anim)

func _ramp_floor(feet: Vector3) -> float:
	var best := -1e9
	_stairs_owner = null
	for n in get_tree().get_nodes_in_group("boardable"):
		if not is_instance_valid(n) or not n.has_method("has_hold") or not n.has_hold() \
				or not n.get("ramp_open"):
			continue
		var reach: float = float(n.get("board_reach")) if "board_reach" in n else 40.0
		if (n as Node3D).global_position.distance_squared_to(feet) > reach * reach:
			continue
		var hold: Node3D = n.hold_node()
		if hold == null:
			continue
		var half: Vector3 = hold.get_meta("half", Vector3(2.0, 2.2, 6.0))
		var local: Vector3 = hold.global_transform.affine_inverse() * feet
		var run: float = float(hold.get_meta("ramp_len", half.z * 0.62))
		if local.z < half.z - 0.6 or local.z > half.z + run + 0.3:
			continue
		if absf(local.x) > _ramp_half(hold, (local.z - half.z) / run, half.x * 0.85):
			continue
		var ang: float = _ramp_tilt(hold, float(n.get("ramp_anim")))
		var along: float = clampf(local.z - half.z, 0.0, run)
		var y: float = (hold.global_transform * Vector3(local.x, -along * tan(ang), local.z)).y
		# about at it, coming up from the ground or along it, not under it
		if feet.y > y + 1.0 or feet.y < y - 1.4:
			continue
		best = maxf(best, y)
		# at the top of it: aboard
		if local.z < half.z + 0.3 and not _boarding_ramp and frame == null:
			_boarding_ramp = true
			_step_aboard.call_deferred(hold, n)
	# And an airliner's stair truck, while it stands at the door: up it, and
	# at the top into the cabin.
	_cabin_cd = maxf(_cabin_cd - get_physics_process_delta_time(), 0.0)
	for n in get_tree().get_nodes_in_group("boardable"):
		if not is_instance_valid(n) or not n.has_method("stairs_info"):
			continue
		if (n as Node3D).global_position.distance_squared_to(feet) > 2500.0:
			continue
		var si: Dictionary = n.stairs_info()
		if si.is_empty():
			continue
		var top: Vector3 = si["top"]
		var foot: Vector3 = si["foot"]
		var flat := Vector3(top.x - foot.x, 0.0, top.z - foot.z)
		var run: float = flat.length()
		if run < 0.1:
			continue
		var dir: Vector3 = flat / run
		var rel := Vector3(feet.x - foot.x, 0.0, feet.z - foot.z)
		var t: float = rel.dot(dir) / run
		var off_side: float = (rel - dir * rel.dot(dir)).length()
		if t < -0.05 or t > 1.06 or off_side > float(si["half_w"]):
			continue
		var y: float = lerpf(foot.y, top.y, clampf(t, 0.0, 1.0))
		if feet.y > y + 1.0 or feet.y < y - 1.3:
			continue
		best = maxf(best, y)
		_stairs_owner = n
		if t > 0.96 and frame == null and not _boarding_ramp and _cabin_cd <= 0.0 and bool(si["open"]) \
				and Vector3(vel.x, 0.0, vel.z).dot(dir) > 0.4 and is_instance_valid(si["frame"]):
			_boarding_ramp = true
			_step_into_cabin.call_deferred(si["frame"], n)
	return best

## The aircraft whose stair truck he is on, if he is on one: his feet go on
## its treads (`_stairs_feet`).
var _stairs_owner: Node = null

func _stairs_feet(p: Vector3) -> float:
	if not is_instance_valid(_stairs_owner):
		return NAN
	return _stairs_owner.stair_tread(p)

## Under a foot inside an aircraft: the deck there, or the tread of the
## stairs up to the flight deck. Nowhere he could stand, his own level --
## never the ground, which may be a few thousand metres down.
func _frame_feet(p: Vector3) -> float:
	if frame == null:
		return NAN
	var xf: Transform3D = frame.global_transform
	var lp: Vector3 = xf.affine_inverse() * p
	var best := -INF
	for flight in frame.get_meta("treads", []):
		best = maxf(best, FlightDeck.tread_y(flight[0], flight[1], float(flight[2]), lp, float(flight[3]), 0.0))
	if best == -INF:
		for zd in frame.get_meta("walk"):
			var z: Dictionary = zd
			if lp.x < float(z["x0"]) or lp.x > float(z["x1"]) or lp.z < float(z["z0"]) or lp.z > float(z["z1"]):
				continue
			var span: float = maxf(float(z["z1"]) - float(z["z0"]), 0.001)
			var f: float = lerpf(float(z["y0"]), float(z["y1"]), (lp.z - float(z["z0"])) / span)
			if absf(f - position.y) < 0.6:
				best = maxf(best, f)
	if best == -INF:
		best = position.y
	return (xf * Vector3(lp.x, best, lp.z)).y

## Off the stairs into the cabin at the top of them: just inside the door.
func _step_into_cabin(cabin: Node3D, jet: Node) -> void:
	_boarding_ramp = false
	if frame != null or not is_instance_valid(cabin) or not is_instance_valid(jet):
		return
	enter_frame(cabin, jet)
	var ex: Dictionary = cabin.get_meta("exit")
	var half: Vector3 = cabin.get_meta("half")
	position = Vector3(-half.x + 0.45, 0.0, (float(ex["z0"]) + float(ex["z1"])) * 0.5)
	yaw = -PI * 0.5
	Sim.report("aboard — the cockpit is forward; U at the captain's seat to fly", Sim.Ev.INFO)

## Not straight back in off the top step having just come out.
var _cabin_cd := 0.0

func _step_aboard(hold: Node3D, jet: Node) -> void:
	_boarding_ramp = false
	if frame == null and is_instance_valid(hold) and is_instance_valid(jet):
		enter_frame(hold, jet)

## Step back out into the world, inheriting the aircraft velocity.
func exit_frame(scene: Node) -> void:
	if frame == null:
		return
	var world_xf := global_transform
	var carry := Vector3.ZERO
	if is_instance_valid(frame_owner) and "linear_velocity" in frame_owner:
		carry = frame_owner.linear_velocity
	# Walking off the ramp of an aeroplane at height is a parachute jump, and
	# it was simply a fall: you inherited the transport's velocity and hit the
	# ground at whatever that came to. A canopy above about fifty metres, which
	# is the height below which one would not open anyway.
	var agl: float = world_xf.origin.y - maxf(
		Sim.height_at(world_xf.origin.x, world_xf.origin.z), Sim.sea_at(world_xf.origin.x, world_xf.origin.z))
	var jump: bool = agl > 50.0
	frame.remove_child(self)
	scene.add_child(self)
	# upright in the world again, facing the way he was
	var face: Vector3 = -world_xf.basis.z
	var wy: float = atan2(-face.x, -face.z) if Vector2(face.x, face.z).length() > 0.01 else yaw
	global_transform = Transform3D(Basis(Vector3.UP, wy), world_xf.origin)
	yaw = wy
	vel = carry
	frame = null
	frame_owner = null
	on_floor = false
	_cabin_cd = 1.0
	body.in_stoop = 0.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if jump:
		# a moment of freefall first, so it reads as stepping out rather than
		# being suspended from the tailgate
		_chute_at = agl - 40.0
		Sim.report("out the ramp — %d m, canopy on the way" % int(agl), Sim.Ev.INFO)

## Height at which the canopy opens after stepping off a ramp. Negative means
## there is no jump in progress.
var _chute_at := -1.0

func _physics_process(delta: float) -> void:
	var _pt := Sim.prof_at()
	_tick_walk_p(delta)
	Sim.prof_end(&"walk.tick", _pt)

## What the legs are being asked to do, in his own frame: x right, z forward.
func _wish() -> Vector3:
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var wish := Vector3.ZERO
	var ahead: float = Sim.strength(&"pitch_down") - Sim.strength(&"pitch_up")
	var strafe: float = Sim.strength(&"roll_right") - Sim.strength(&"roll_left")
	# on the sights the arrows are the turrets, and only WASD walks
	if _ads > 0.5:
		ahead = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)) \
			+ Input.get_joy_axis(0, JOY_AXIS_LEFT_Y) * -1.0
		strafe = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)) \
			+ Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		ahead = clampf(ahead if absf(ahead) > 0.15 else 0.0, -1.0, 1.0)
		strafe = clampf(strafe if absf(strafe) > 0.15 else 0.0, -1.0, 1.0)
	wish += fwd * ahead
	wish += right * strafe
	if wish.length() > 1.0:
		wish = wish.normalized()
	return wish

## The view is away on a round he has fired. He stands where he was; but his hands go on
## with the bolt, or the magazine, and R still means R: all of it stood still until the view
## came back to him, and he had the whole of it to do then.
func _tick_away(delta: float) -> void:
	var v := get_viewport().get_camera_3d() as ChaseCamera
	if v == null or not v.riding() or _trav != "" or _wall >= 0 or chute or _seat_t > 0.0 \
			or is_instance_valid(ride) or post != null or rope != Vector3.INF or building:
		return
	arms.go_on(delta)
	_animate(delta, Vector3.ZERO, frame == null and (not _on_ramp or is_instance_valid(_stairs_owner)))

func _tick_walk_p(delta: float) -> void:
	if not cam.current or dead:
		if flying():
			_tick_flying(delta)
		elif not dead:
			_tick_away(delta)
		return
	if _stood >= 0:
		# his own eyes again: the way he stood before he took to the sticks
		stance = _stood
		_stood = -1
	if frame != null:
		if not is_instance_valid(frame):
			frame = null
		else:
			swimming = false
			_step_in_frame(delta)
			return
	# pointing something out to the others, and sending his men (`Marks`)
	Marks.key(cam, global_position, delta)
	if is_instance_valid(ride):
		_tick_ride(delta)
		return
	if post != null:
		if is_instance_valid(post):
			_tick_post(delta)
			return
		leave_post()
	if rope != Vector3.INF:
		_tick_rope(delta)
		return
	if _seat_t > 0.0:
		_tick_seat(delta)
	# Falling out of a transport: a few seconds of freefall, then the canopy.
	if _chute_at >= 0.0:
		var agl2: float = global_position.y - maxf(
			Sim.height_at(global_position.x, global_position.z), Sim.sea_at(global_position.x, global_position.z))
		if agl2 <= _chute_at or agl2 < 60.0:
			_chute_at = -1.0
			_canopy_out()
	if Sim.tapped(&"camera"):
		third = not third
	if Sim.tapped(&"bay"):
		binos = not binos
	# Halfway over a wall there is nothing to decide: the move finishes.
	if _trav != "":
		climb._traverse(delta)
		return
	if _wall >= 0:
		climb._on_wall(delta)
		return
	var wish := _wish()
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	# Afloat where the water is over his head, and not still falling into it
	# from above. He walked about on the seabed, with the sea forty metres
	# over him, because nothing knew water was anything but a picture.
	var sea_y: float = Sim.sea_surface(global_position.x, global_position.z)
	var float_y: float = sea_y - SWIM_FEET
	swimming = not chute and float_y > Sim.height_under(global_position.x, global_position.y, global_position.z) \
		and global_position.y < float_y + 0.6
	if swimming:
		stance = 0
		_slide = 0.0
	var crouch_tap: bool = Sim.tapped(&"crouch") and not swimming
	# Dropping out of a sprint is a slide: the legs go out from under him and
	# he keeps the speed for a couple of paces, low, with the weapon coming up.
	if crouch_tap and _sprint and on_floor and _slide <= 0.0:
		_slide = 0.85
		_slide_dir = Vector3(vel.x, 0, vel.z).normalized()
		stance = 1
		Sfx.play_at(get_tree().current_scene, "land", global_position, -12.0, 0.8, 40.0)
	elif crouch_tap:
		stance = 0 if stance == 1 else 1
	if Sim.tapped(&"prone") and on_floor and _grab_t < 0.0 and not swimming:
		stance = 1 if stance == 2 else 2
		Sfx.play_at(get_tree().current_scene, "cloth", global_position, -9.0, 0.7, 40.0)
	# running is done standing up
	if stance > 0 and Sim.held(&"throttle_up") and wish.dot(fwd) > 0.5 and _slide <= 0.0:
		stance = 0
	_slide = maxf(_slide - delta, 0.0)
	if _slide > 0.0 and not on_floor:
		_slide = 0.0
	# into cover and out (`WalkerCover`): in it, along the wall and no further
	if Sim.tapped(&"cover"):
		if cover.active:
			cover.leave()
		elif not cover.enter():
			Sim.report("no cover within reach", Sim.Ev.INFO)
	wish = cover.tick(wish, delta)
	var want_crouch: bool = stance > 0
	prone = stance == 2 and on_floor
	crouching = want_crouch or _slide > 0.0
	# A sprint is forwards, upright and with the weapon down. Pulling the
	# trigger or bringing the sights up ends it, and so does running out of
	# wind -- after which he has to get some back before he can go again.
	if stamina <= 0.0:
		_winded = true
	elif stamina > 0.3:
		_winded = false
	# (on the sights SHIFT is holding his breath, not running)
	_sprint = Sim.held(&"throttle_up") and not crouching and on_floor and not _winded \
		and wish.dot(fwd) > 0.5 and not Sim.held(&"ads") and not _trigger() \
		and _grab_t < 0.0 and _ads < 0.5 and not hold_ads and not ads_latched
	stamina = clampf(stamina + delta * (-1.0 / 8.0 if _sprint else
		(1.0 / 4.5 if wish.length() < 0.1 else 1.0 / 7.0)), 0.0, 1.0)
	_sprint_s = lerpf(_sprint_s, 1.0 if _sprint else 0.0, clampf(delta * 6.0, 0.0, 1.0))
	var g: Dictionary = gun_spec()
	if juggernaut:
		_sprint = false           # a hundredweight of plate does not sprint
	var speed: float = CROUCH if crouching else (RUN if _sprint else WALK)
	speed *= float(g["move"]) * lerpf(1.0, 0.62, _ads)
	if juggernaut:
		speed *= 0.75
	if prone:
		speed = 0.95
	# getting down or getting up, he is not also going anywhere
	var down_s: float = body.prone_amount() if is_instance_valid(body) else 0.0
	if down_s > 0.02 and down_s < 0.98:
		speed = minf(speed, 0.6)
	if _grab_t >= 0.0:
		speed *= 0.15
	if chute:
		speed = CHUTE_DRIFT          # under canopy you steer a drift, not a run
	if swimming:
		_sprint = false
		var hard: bool = Sim.held(&"throttle_up") and not _winded
		speed = SWIM_FAST if hard else SWIM
		if hard and wish.length() > 0.1:
			stamina = clampf(stamina - delta / 6.0, 0.0, 1.0)
	var flat := Vector3(vel.x, 0, vel.z)
	if chute:
		# A canopy flies. It goes forward the way he is facing whether he
		# likes it or not, turns with the risers, and trades height for
		# distance: W lets it run and sink, S brakes it and holds it up.
		# It was a hover that drifted the way the keys said -- sideways and
		# backwards as readily as forwards -- which is a balloon.
		var ahead_in: float = Sim.strength(&"pitch_down") - Sim.strength(&"pitch_up")
		var turn_in: float = Sim.strength(&"roll_right") - Sim.strength(&"roll_left")
		_chute_turn = lerpf(_chute_turn, turn_in, clampf(delta * 3.0, 0.0, 1.0))
		yaw -= _chute_turn * 1.1 * delta
		var glide: float = 6.5 + ahead_in * 3.5
		flat = flat.lerp(Vector3(-sin(yaw), 0, -cos(yaw)) * glide, clampf(delta * 1.8, 0.0, 1.0))
		_chute_sink = CHUTE_FALL * (1.0 + ahead_in * 0.45) * (1.0 + absf(_chute_turn) * 0.35)
	elif _seat_t > 0.0:
		# strapped in, and still going as fast as the aeroplane was
		flat *= 1.0 - 0.5 * delta
	elif _slide > 0.0:
		# carried, not walked: the speed bleeds off and he can barely steer it
		var k: float = _slide / 0.85
		flat = (_slide_dir + wish * 0.12).normalized() * lerpf(CROUCH, RUN * 1.12, k * k)
	else:
		flat = flat.lerp(wish * speed, clampf(delta * (13.0 if on_floor else 2.2), 0.0, 1.0))
	vel.x = flat.x
	vel.z = flat.z
	if swimming:
		# The water takes whatever he came in with and floats him back up to
		# the surface: off the side of a ship he goes under, then comes up.
		vel.y = lerpf(vel.y, (float_y - global_position.y) * 2.5, clampf(delta * 3.0, 0.0, 1.0))
		_fall_peak = 0.0
	else:
		vel.y -= GRAV * delta
	if chute:
		# A canopy is a terminal velocity, not a force to fight: whatever the
		# seat threw you out with bleeds away and you settle to a steady sink.
		vel.y = lerpf(vel.y, _chute_sink, clampf(delta * 1.6, 0.0, 1.0))
	# A ladder within reach: walk onto it, or jump at it.
	near_ladder = TownSet.ladder_at(global_position)
	if not near_ladder.is_empty() and on_floor and _grab_t < 0.0 \
			and (Sim.tapped(&"interact") or (wish.dot(-(near_ladder[1] as Vector3)) > 0.6
				and Sim.held(&"jump"))):
		climb._take_ladder(near_ladder)
		return
	# Jump at something and he goes over it or up it rather than into it.
	if on_floor and Sim.tapped(&"jump") and _grab_t < 0.0 and not swimming:
		if stance > 0:
			# getting up comes first
			stance -= 1
		elif climb._begin_traverse(wish if wish.length() > 0.3 else fwd, false):
			return
		else:
			_slide = 0.0
			vel.y = JUMP
			on_floor = false
	var was := global_position
	global_position += vel * delta

	# Buildings are solid. Try the move; if it puts you inside a wall, keep
	# whichever axis of it is clear, so you slide along the face instead of
	# sticking to it. Anything low enough to get a foot on top of is not a
	# wall, which is what lets a barricade be jumped.
	# A shut door is pushed open by walking into it, and flung open by
	# running into it.
	var door_id: int = Obstacles.blocks(global_position, BODY_R)
	if door_id >= 0 and Vector2(vel.x, vel.z).length() > 0.3:
		Door.ran_into(door_id, self, vel, _sprint or _slide > 0.0)
	var held_by: int = Obstacles.blocks(was, BODY_R)
	if held_by >= 0 and Obstacles.blocks(global_position, BODY_R) >= 0:
		# Already inside something's margin before he moved -- set down a hand's
		# breadth too close to a wall by a climb, say. Every step from there is
		# "into a wall", so he could not take one. Let him walk out: any move
		# that takes him further from what is holding him is allowed.
		var away: Vector3 = was - Obstacles.centre_of(held_by)
		away.y = 0.0
		if away.dot(Vector3(vel.x, 0.0, vel.z)) <= 0.0:
			var out: Vector3 = (Obstacles.face_of(held_by, was)["n"] as Vector3)
			global_position = Vector3(was.x, global_position.y, was.z) + out * delta * 1.5
	elif Obstacles.blocks(global_position, BODY_R) >= 0:
		if not on_floor:
			_met(Obstacles.blocks(global_position, BODY_R), was)
			if dead:
				return
		global_position = _slide_past(was, global_position)
		# flat out into something waist high: he does not stop and think
		if (_sprint or _slide > 0.0) and on_floor and wish.dot(fwd) > 0.5 \
				and climb._begin_traverse(fwd, true):
			return
		# and jumped at a wall, he catches it: from no further up than he could have landed from on his feet
		if not on_floor and _can_catch() and Sim.held(&"jump") and wish.dot(fwd) > 0.3 and not chute \
				and climb._begin_traverse(fwd, false):
			return
	# A bridge's deck, where it comes down low enough to walk into or jump up
	# under: not in the obstacle field, so asked here. Already in one -- put
	# down there -- he is let walk out of it.
	if _in_deck(global_position) and not _in_deck(was):
		var dx := Vector3(global_position.x, global_position.y, was.z)
		var dz := Vector3(was.x, global_position.y, global_position.z)
		if not _in_deck(dx) and Obstacles.blocks(dx, BODY_R) < 0:
			global_position = dx
		elif not _in_deck(dz) and Obstacles.blocks(dz, BODY_R) < 0:
			global_position = dz
		else:
			global_position = was
			if not on_floor and Vector2(vel.x, vel.z).length() > KNOCK_SAFE:
				_runs_into(-Vector3(vel.x, 0.0, vel.z).normalized())
				if dead:
					return
			# a head against the girder stops the jump
			vel.y = minf(vel.y, 0.0)

	# ground contact, with a landing that can hurt
	_fall_peak = minf(_fall_peak, vel.y)
	# A roof is a floor. `top_at` only answers for a point actually over a
	# footprint, and you cannot walk into the side of one, so this only ever
	# catches you coming down onto it.
	# On the ground as it is drawn, not as it is sampled: see
	# `Terrain.drawn_ground`. The roads are laid on the same drawn ground, so
	# on a road he is on the road.
	var gx: float = global_position.x
	var gz: float = global_position.z
	# ...and whatever is within a step of his feet on top of it: see
	# `Terrain.foot_ground`.
	var ground: float = Terrain.foot_ground(gx, gz, global_position.y,
		cam.global_position if is_instance_valid(cam) else global_position)
	# and the ramp of a transport standing open, which is a floor to walk up
	var ramp_y: float = _ramp_floor(global_position)
	_on_ramp = ramp_y > ground and ramp_y > -1e8
	ground = maxf(ground, ramp_y)
	if swimming and global_position.y > ground:
		# afloat: no landing, and no fall to be hurt by
		on_floor = true
		_fall_peak = 0.0
	elif global_position.y <= ground:
		global_position.y = ground
		if not on_floor or chute:
			_comes_down(flat.length())
		vel.y = 0.0
		on_floor = true
		_fall_peak = 0.0
	elif on_floor and vel.y <= 0.0 and global_position.y - ground < 0.45 \
			and Obstacles.ramp_floor(gx, gz, global_position.y) > -1e8:
		# down a flight of stairs he keeps his feet on them, rather than
		# stepping off each one into the air
		global_position.y = ground
		vel.y = 0.0
	else:
		on_floor = global_position.y - ground < 0.05
	if dead:
		return
	# in cover his back stays to the wall and only the view (the aim) turns;
	# out of it he comes round to it again over a moment
	if cover.active:
		rotation.y = cover.face(delta)
		_unturn_t = 0.3
	elif _unturn_t > 0.0:
		_unturn_t -= delta
		rotation.y = yaw if _unturn_t <= 0.0 else lerp_angle(rotation.y, yaw, clampf(delta * 14.0, 0.0, 1.0))
	else:
		rotation.y = yaw
	body.in_aim_yaw = wrapf(yaw - rotation.y, -PI, PI)

	# building (`BuildMode`): the hands are full of that, not of the weapon
	if building:
		_fight_idle(delta)
	else:
		_reach_for(delta)
		arms._fight(delta)
	# On a ramp the feet stand on the ramp. Left reaching for the ground, they
	# went down through it to the grass underneath on the way up; on the way
	# down, inside the hold's frame, they never reach for anything.
	body.floor_fn = Callable(self, "_stairs_feet") if is_instance_valid(_stairs_owner) else Callable()
	_animate(delta, flat, not _on_ramp or is_instance_valid(_stairs_owner))
	_view(delta, Basis.IDENTITY)

	_scan()
	# A lift: called from its door, ridden from inside it.
	_lift_here = Lift.near(global_position) if frame == null and not Lift.all.is_empty() else []
	# A heavy machine gun of his side, free and within reach: U gets on it.
	_post_near = GunPost.near(global_position, side) if frame == null and on_floor else null
	if _post_near != null and Sim.tapped(&"interact"):
		man_post(_post_near)
		return
	if not _lift_here.is_empty() and Sim.tapped(&"interact"):
		(_lift_here[0] as Lift).call_to(int(_lift_here[1]))
		return
	# Into the cockpit. A hold is not got into with a key: up the open ramp
	# on foot, or not at all (`_ramp_floor`).
	if target_jet and Sim.tapped(&"interact"):
		# a car: a door opened first, the bonnet or the boot lid up or down
		if CarPanels.use_by(self, target_jet):
			return
		board_requested.emit(target_jet)

## Carried in the door of an aircraft: where it puts him, nothing else. The
## weapon stays down -- nobody shoots out of a cabin full of his own squad.
var _ride_of: Node3D = null
var _ride_face := 0.0

## The heavy machine gun he is on (`GunPost`), while he is, and the one within
## reach of getting on, for the prompt.
var post: GunPost = null
var _post_near: GunPost = null
## The drone he has up, if he has (`Quadcopter`).
var quad: Quadcopter = null:
	get:
		return quad if is_instance_valid(quad) and quad.alive else null
## One of theirs can see him from where it is, for so much longer.
var watched := 0.0

## His eyes are the drone's.
func flying() -> bool:
	return quad != null and quad.looking

## It is back in his hands, with so much of its battery left. It fills up again in his pack.
func drone_back(share: float) -> void:
	quad = null
	if equip == "quad":
		equip_n = clampi(roundi(share * 100.0), 1, 100)

## Down on a knee where he put it up from, his weapon low and his hands on the sticks, and nothing
## that is pressed is for him; until he is hit, or the floor goes from under him.
var _stood := -1
func _tick_flying(delta: float) -> void:
	if _stood < 0:
		_stood = stance
	vel = Vector3.ZERO
	stance = maxi(stance, 1)
	prone = stance == 2
	crouching = true
	_sprint = false
	binos = false
	hold_ads = false
	ads_latched = false
	arms._settle(delta)
	_animate(delta, Vector3.ZERO, true)
	if global_position.y - Firearm.floor_for(global_position + Vector3(0.0, 0.3, 0.0)) > 0.6:
		quad.give_back()
## 0 to 1: down onto its sights, on the right button.
var _post_zoom := 0.0

## Onto a heavy machine gun: the rifle goes on his back, and he stands behind
## the grips with the gun laid the way it is.
func man_post(p: GunPost) -> void:
	if cover.active:
		cover.leave()
	arms._pack_tube()
	binos = false
	hold_ads = false
	ads_latched = false
	post = p
	p.gunner = self
	p.steady(true)
	yaw = p.clamp_yaw(p._yaw)
	pitch = clampf(pitch, GunPost.PITCH_MIN, GunPost.PITCH_MAX)
	stance = 0
	if is_instance_valid(body) and is_instance_valid(body.gun_node):
		body.gun_node.visible = false
	Sfx.play_ui(get_tree().current_scene, "clink", -8.0, 0.8)
	Sim.report("on the %s — %d rounds; U to get off" % [String(p.gun_spec()["name"]), p.rounds],
		Sim.Ev.INFO)

## Off it again, the rifle back in his hands.
func leave_post() -> void:
	if is_instance_valid(post) and post.gunner == self:
		post.gunner = null
		post.steady(false)
	post = null
	_post_zoom = 0.0
	if is_instance_valid(body) and is_instance_valid(body.gun_node):
		body.gun_node.visible = true
	_shot_cd = maxf(_shot_cd, 0.38)

## A round off the gun: it shoves the view a little, up and to one side.
func post_kick() -> void:
	_recoil += 0.0045
	yaw += randf_range(-0.0018, 0.0018)

## Stood behind a heavy machine gun: the mouse lays it, the trigger fires it,
## U or SPACE gets him off. He swings round behind it as it traverses.
func _tick_post(delta: float) -> void:
	var p: GunPost = post
	if not p.alive or Sim.tapped(&"interact") or Sim.tapped(&"jump"):
		leave_post()
		return
	if Sim.tapped(&"camera"):
		third = not third
	yaw = p.clamp_yaw(yaw)
	pitch = clampf(pitch, GunPost.PITCH_MIN, GunPost.PITCH_MAX)
	global_position = p.seat(yaw)
	vel = Vector3.ZERO
	on_floor = true
	stance = 0
	crouching = false
	prone = false
	_sprint = false
	_slide = 0.0
	_fall_peak = 0.0
	hold_ads = false
	ads_latched = false
	binos = false
	rotation.y = yaw
	body.in_aim_yaw = 0.0
	body.floor_fn = Callable()
	_animate(delta, Vector3.ZERO, true)
	# the sights are the gun's, not his rifle's: see below
	_ads = 0.0
	body.in_ads = 0.0
	_post_zoom = move_toward(_post_zoom, 1.0 if Sim.held(&"ads") else 0.0, delta * 6.0)
	look_fov = lerpf(BASE_FOV, 44.0, _post_zoom * _post_zoom * (3.0 - 2.0 * _post_zoom))
	if is_instance_valid(cam):
		cam.fov = look_fov
		cam.set_meta(&"look_fov", look_fov)
	_view(delta, Basis.IDENTITY)
	# In first person his eye comes down behind the gun's own sights, and stays
	# there as it traverses and kicks. Over his shoulder it only closes in.
	if not third and _post_zoom > 0.0 and is_instance_valid(cam):
		p.lay(self)
		var up_k: float = _post_zoom * _post_zoom * (3.0 - 2.0 * _post_zoom)
		cam.global_transform = cam.global_transform.interpolate_with(p.sight_view(), up_k)
		_aim_xf = cam.global_transform
	_fight_idle(delta)
	if regen and _since_hit > 5.0 and suppression < 0.25 and health < 100.0:
		health = minf(health + delta * 22.0, 100.0)
	p.work(self, _trigger())

func _tick_ride(delta: float) -> void:
	global_position = ride.global_transform * ride_at
	# Sat facing the way he was put in, out of the door, whatever it does;
	# he looks about from there, the body only turning with it so far.
	var ride_x: Vector3 = ride.global_transform.basis.x
	var ride_yaw: float = atan2(-ride_x.z, ride_x.x)
	if _ride_of != ride:
		_ride_of = ride
		_ride_face = wrapf(yaw - ride_yaw, -PI, PI)
	vel = Vector3.ZERO
	on_floor = true
	stance = 1
	crouching = false
	_sprint = false
	_fall_peak = 0.0
	rotation.y = ride_yaw + _ride_face + clampf(wrapf(yaw - ride_yaw - _ride_face, -PI, PI), -0.5, 0.5)
	body.in_aim_yaw = wrapf(yaw - rotation.y, -PI, PI)
	body.floor_fn = Callable()
	_animate(delta, Vector3.ZERO, false)
	_view(delta, Basis.IDENTITY)

## Down the rope: hand over hand at first, then braking, onto the first floor
## under it -- a deck, a roof, the ground. He can look about as he goes.
func _tick_rope(delta: float) -> void:
	var p: Vector3 = global_position
	p.x = move_toward(p.x, rope.x, delta * 1.5)
	p.z = move_toward(p.z, rope.z, delta * 1.5)
	var ground: float = Terrain.foot_ground(p.x, p.z, p.y,
		cam.global_position if is_instance_valid(cam) else p)
	ground = maxf(ground, Sim.sea_surface(p.x, p.z) - SWIM_FEET)
	var left: float = p.y - ground
	var spd: float = clampf(left * 1.4, 2.2, RAPPEL)
	vel = Vector3(0.0, -spd, 0.0)
	p.y -= spd * delta
	on_floor = false
	stance = 0
	crouching = false
	_fall_peak = 0.0
	if p.y <= ground:
		p.y = ground
		rope = Vector3.INF
		on_floor = true
		vel = Vector3.ZERO
		Sfx.play_at(get_tree().current_scene, "land", p, -8.0, 0.9, 40.0)
		roped_down.emit()
	global_position = p
	rotation.y = yaw
	body.in_aim_yaw = 0.0
	body.floor_fn = Callable()
	_animate(delta, Vector3.ZERO, false)
	_view(delta, Basis.IDENTITY)

## Standing just inside a cabin's side door.
func _near_door() -> bool:
	if frame == null or not frame.has_meta("exit"):
		return false
	var ex: Dictionary = frame.get_meta("exit")
	var half: Vector3 = frame.get_meta("half", Vector3.ONE)
	var at := Vector3(-half.x + 0.45, position.y, (float(ex["z0"]) + float(ex["z1"])) * 0.5)
	return position.distance_to(at) < 1.1

## By the switch that works the ramp, on a ship that has one inside.
func _near_switch() -> bool:
	return frame != null and frame.has_meta("ramp_switch") and is_instance_valid(frame_owner) \
		and position.distance_to(frame.get_meta("ramp_switch") as Vector3) < 2.2

## What a step costs: how high a floor can be stepped up onto, and how wide
## he is against what stands in his way.
const FRAME_STEP := 0.55
const FRAME_R := 0.22

## The floor at `p` in the frame for a man whose feet are at `y`, or -INF
## where he cannot be: outside every floor, against the side of a step too
## high to take, or inside something standing there. Each floor (`walk`) is
## a box in x and z with its height running from y0 at z0 to y1 at z1.
func _frame_floor(p: Vector3, y: float) -> float:
	return HoldSpace.floor_at(frame, frame_owner, p, y, FRAME_R, FRAME_STEP)

## The step just taken, from `was`, held to the floors: slid along whatever
## stopped it, or not taken. Returns the floor under him.
func _frame_move(was: Vector3) -> float:
	var f: float = _frame_floor(position, was.y)
	if f > -INF:
		return f
	var px := Vector3(position.x, position.y, was.z)
	var fx: float = _frame_floor(px, was.y)
	if fx > -INF:
		position = px
		return fx
	var pz := Vector3(was.x, position.y, position.z)
	var fz: float = _frame_floor(pz, was.y)
	if fz > -INF:
		position = pz
		return fz
	position.x = was.x
	position.z = was.z
	var f0: float = _frame_floor(position, was.y)
	return f0 if f0 > -INF else was.y

## Movement solved entirely in the hold's local space: flat floor at y = 0,
## walls at the hull, and the open ramp as the way out.
func _step_in_frame(delta: float) -> void:
	if Sim.tapped(&"camera"):
		third = not third
	if Sim.tapped(&"bay"):
		binos = not binos
	crouching = Sim.held(&"crouch")
	var wish := _wish()
	# He runs in a hold as anywhere else: it was held to a brisk walk, and a
	# C-17's is forty metres long.
	_sprint = Sim.held(&"throttle_up") and not crouching and on_floor
	var speed: float = CROUCH if crouching else (RUN if _sprint else WALK)
	var flat := Vector3(vel.x, 0, vel.z).lerp(wish * speed, clampf(delta * 14.0, 0.0, 1.0))
	vel.x = flat.x
	vel.z = flat.z
	vel.y -= GRAV * delta
	if on_floor and Sim.tapped(&"jump"):
		vel.y = JUMP * 0.7
		on_floor = false
	var was := position
	position += vel * delta
	var lim := frame_half.x - 0.35
	var floor_y := 0.0
	var zoned: bool = frame.has_meta("walk")
	var on_ramp_now: bool = position.z > frame_half.z and is_instance_valid(frame_owner) \
		and frame_owner.get("ramp_open")
	if zoned and not on_ramp_now:
		# Where the floor is: the hold, the stairs up to the flight deck, the
		# deck itself, a cabin's aisle -- and what stands on them.
		floor_y = _frame_move(was)
	elif not zoned:
		# hull limits
		position.x = clampf(position.x, -lim, lim)
		position.z = maxf(position.z, -frame_half.z + 0.35)
	# The floor, and past the end of it the ramp going down: it was flat to
	# the end of the ramp and then nothing, so a man walked out level into
	# the air and dropped.
	if position.z > frame_half.z and is_instance_valid(frame_owner) and frame_owner.get("ramp_open"):
		floor_y = -(position.z - frame_half.z) * tan(_ramp_tilt(frame, float(frame_owner.get("ramp_anim"))))
		# and the ramp is narrower than the hold, and narrows as it goes
		var rl: float = maxf(_ramp_half(frame, (position.z - frame_half.z) / float(frame.get_meta("ramp_len", frame_half.z * 0.62)),
			lim), 0.2)
		position.x = clampf(position.x, -rl, rl)
	# under something low he bends to it rather than putting his head through
	body.in_stoop = FlightDeck.stoop_at(frame, position, floor_y) if zoned else 0.0
	# down stairs he keeps his feet on them rather than stepping off each one
	if on_floor and position.y > floor_y and position.y < floor_y + 0.35 and vel.y <= 0.0:
		position.y = floor_y
	if position.y <= floor_y:
		position.y = floor_y
		vel.y = 0.0
		on_floor = true
	else:
		on_floor = position.y < floor_y + 0.02
	rotation.y = yaw
	# out of a side door: onto the stairs at it
	if frame.has_meta("exit"):
		var ex: Dictionary = frame.get_meta("exit")
		if position.x < float(ex["x"]) and position.z > float(ex["z0"]) and position.z < float(ex["z1"]):
			exit_frame(get_tree().current_scene)
			return
	# U by the captain's seat: into it, and the controls; at the door: shut
	# it, or open it again. (Asked once: a tap is used up when it is read.)
	var at_helm: bool = frame.has_meta("helm") and is_instance_valid(frame_owner) \
		and position.distance_to(frame.get_meta("helm") as Vector3) < 1.3
	var at_door: bool = _near_door() and is_instance_valid(frame_owner) \
		and frame_owner.has_method("toggle_cabin_door")
	var at_switch: bool = _near_switch()
	if (at_helm or at_door or at_switch) and Sim.tapped(&"interact"):
		if at_switch:
			frame_owner.toggle_ramp()
		elif at_helm:
			seat_requested.emit(frame_owner)
		else:
			frame_owner.toggle_cabin_door()
		return
	# Into something carried in the hold -- a vehicle driven up the ramp, or
	# got out of in here. The scan for what is in reach was never made in a
	# hold, so once out of it there was no way back in.
	_scan()
	if is_instance_valid(target_jet) and (target_jet == frame_owner or target_jet.get("hold") != frame):
		target_jet = null
	if target_jet and Sim.tapped(&"interact"):
		board_requested.emit(target_jet)
		return
	# aft end: step off the open ramp
	var ramp_open: bool = is_instance_valid(frame_owner) and frame_owner.get("ramp_open")
	var aft := frame_half.z + (float(frame.get_meta("ramp_len", frame_half.z * 0.62)) * 0.89 if ramp_open else 0.0)
	if position.z > aft:
		if ramp_open:
			exit_frame(get_tree().current_scene)
			return
		position.z = aft
	arms._fight(delta)
	body.floor_fn = Callable(self, "_frame_feet")
	_animate(delta, flat, true)
	_view(delta, frame.global_transform.basis.orthonormalized())
	# G takes the gun station on a gunship. There is no key out of the hold:
	# down the open ramp and off the end of it, as he came in.
	if Sim.tapped(&"gunner_station") and is_instance_valid(frame_owner) \
			and frame_owner.spec.get("gunship", false):
		station_requested.emit(frame_owner)

## A click on the map, or any other screen with a pointer, is not a pull of
## the trigger -- and nor is the same click still held as that screen closes:
## the button has to come up once before it counts again.
var _ui_click := false

func _trigger() -> bool:
	var down: bool = Sim.held(&"foot_fire") or Sim.held(&"gun")
	if Sim.ui_pointer:
		_ui_click = true
		return false
	if _ui_click:
		_ui_click = down
		return false
	return down

# ------------------------------------------------------- over, up, and down for
## The timers that run whether or not the hands are free.
func _fight_idle(delta: float) -> void:
	_shot_cd = maxf(_shot_cd - delta, 0.0)
	_recoil = lerpf(_recoil, 0.0, clampf(delta * 8.0, 0, 1))
	hit_t = maxf(hit_t - delta, 0.0)
	kill_t = maxf(kill_t - delta, 0.0)
	hurt_t = maxf(hurt_t - delta, 0.0)
	_since_hit += delta
	_trigger_was = _trigger()

## Weapons lying about. Find the nearest in reach; F goes down for it.
func _reach_for(delta: float) -> void:
	if _grab_t >= 0.0:
		_grab_t += delta / 0.75
		if _grab_t >= 0.5 and is_instance_valid(_grab_item):
			_take(_grab_item)
			_grab_item = null
		if _grab_t >= 1.0:
			_grab_t = -1.0
		return
	_near_drop = null
	var best := 2.1
	for n in get_tree().get_nodes_in_group("pickups"):
		if not is_instance_valid(n):
			continue
		var d: float = (n as Node3D).global_position.distance_to(global_position)
		if d < best:
			best = d
			_near_drop = n
	if _near_drop != null and on_floor and reloading <= 0.0 and Sim.tapped(&"pickup"):
		_grab_t = 0.0
		_grab_item = _near_drop
		_shot_cd = 0.8
		Sfx.play_at(get_tree().current_scene, "cloth", global_position, -9.0, 0.9, 40.0)

## It is in his hand now. A weapon he already carries is ammunition for it;
## anything else replaces what he was holding, which goes on the road in turn.
func _take(item: Node3D) -> void:
	# a thing of the world's in a session is the host's to give: asked for,
	# and taken when it says yes (`ZombieLoot.claim`)
	if not ZombieLoot.claim(item, self):
		return
	# a crate is helped from, not picked up
	if item.has_method("resupply"):
		item.call("resupply", self)
		return
	var world := get_tree().current_scene
	var id: int = Firearm.index_of(String(item.get("kit")))
	var g: Dictionary = Firearm.KIT[id]
	var got: int = int(item.get("rounds"))
	_rounds[kit_idx] = ammo
	_spare[kit_idx] = spare
	if slots.has(id):
		_spare[id] = int(_spare[id]) + got
		spare = int(_spare[kit_idx])
		Sim.report("+%d rounds for the %s" % [got, String(g["name"])], Sim.Ev.INFO)
		Sfx.play_ui(world, "mag_in", -8.0)
	else:
		# a sidearm goes where the sidearm is, a long gun where a long gun is
		var into: int = slot
		if bool(g.get("hand", false)) != bool(Firearm.KIT[int(slots[into])].get("hand", false)):
			into = -1
			for i in slots.size():
				if bool(Firearm.KIT[int(slots[i])].get("hand", false)) == bool(g.get("hand", false)):
					into = i
					break
			# Nothing of its kind carried and a hand free -- a man who set
			# out with only a sidearm: it goes on his back beside it.
			if into < 0:
				if slots.size() < 3:
					slots.append(id)
					into = slots.size() - 1
				else:
					into = slot
		if int(slots[into]) != id:
			var old: int = int(slots[into])
			Firearm.drop(world, String(Firearm.KIT[old]["id"]), int(_rounds[old]),
				global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.9,
				body.gun_node if into == slot and body.has_gun() else null)
			_spare[old] = 0
			_rounds[old] = 0
		slots[into] = id
		slot = into
		_rounds[id] = mini(got, int(g["mag"]))
		_spare[id] = int(_spare[id]) + maxi(got - int(g["mag"]), 0) \
			+ (int(g["mag"]) * 2 if not g.get("shells", false) else 10)
		_take_up(id)
		Sim.report("picked up the %s" % String(g["name"]), Sim.Ev.GOOD)
		Sfx.play_ui(world, String(g["work"]), -8.0)
	item.queue_free()

# -------------------------------------------------------------------- weapons
## Crouched on the sights behind something to rest the weapon on, how far he
## has come up off his heels (or sunk down) to put the fore-end on it: metres
## on the eye, smoothed.
var _rest_h := 0.0
## How far a kneeling man comes up for a rest, and gets down for one.
const REST_UP := 0.30
const REST_DOWN := 0.20
## The eye over the top of what it is rested on, with the fore-end lying on it.
const REST_OVER := 0.17 * Pilot.STATURE
## The crouched eye, in the body's frame: `Pilot._eye_target`.
const CROUCH_EYE := 1.34 * Pilot.STATURE

## Behind a sill, a wall top or a sandbag that is not quite where his kneeling
## eye puts the weapon, he kneels up or sinks down to lay it on top. Too high
## to get over at all, he comes as far up as he can, and the bore check in
## `_animate` lifts the muzzle off it: he cannot fire through it.
func _rest_up(delta: float, g: Dictionary, moving: bool) -> void:
	var want := 0.0
	var laid := false
	var aiming: bool = (Sim.held(&"ads") or hold_ads or ads_latched) and reloading <= 0.0
	if crouching and on_floor and not prone and not moving and frame == null and not dead \
			and aiming and not g.get("hand", false) and absf(pitch) < 0.5:
		var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var eye_y: float = global_position.y + CROUCH_EYE
		var top := -INF
		for r in [0.40, 0.55, 0.70]:
			var at: Vector3 = global_position + fwd * float(r)
			var t: float = Obstacles.top_at(at.x, at.z)
			# what he could lay it on: off the floor and not over his head
			if t > global_position.y + 0.25 and t < eye_y + 0.55:
				top = maxf(top, t)
		# lower than he can sink to it is just in front of him, not under the
		# weapon; higher than he can kneel up to, he comes up as far as he can
		var need: float = top + REST_OVER - eye_y if top > -INF else -INF
		if need >= -REST_DOWN:
			want = minf(need, REST_UP)
			laid = true
	# lying down on the sights, the ground is what it is laid on
	if prone and aiming and not dead and frame == null:
		laid = true
	_rest_h = move_toward(_rest_h, want, delta * 0.9)
	# his own frame is drawn at `Pilot.STATURE`: a world height in it is larger
	body.in_rest = _rest_h / Pilot.STATURE
	body.in_mount = laid

func _animate(delta: float, flat: Vector3, on_ground_ik: bool) -> void:
	var g: Dictionary = gun_spec()
	var moving := flat.length() > 0.4
	var elsewhere: bool = flying()
	# Down the sights while the button is held, and never while reloading or
	# sprinting -- both of which take the weapon off the shoulder.
	# A muzzle that would be inside a wall is not pointed at it: the weapon
	# comes up out of the way, and cannot be fired until there is room.
	_rest_up(delta, g, moving)
	var jam := false
	if frame == null and not dead and not g.get("hand", false):
		var e0: Vector3 = body.eye_pos()
		var ld: Vector3 = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
		var reach: float = float(g["len"]) + 0.35
		jam = Obstacles.segment(e0, e0 + ld * reach) < 1.0
		# and the bore, which is under the sights: an eye just over a wall
		# top with the barrel still behind it saw a clear line and fired
		# through the wall. Lying down the round is lifted onto the line of
		# sight instead (`WalkerArms`), as off a bipod.
		if not jam and not prone:
			var b0: Vector3 = e0 + Vector3(0.0, -float(g.get("sight", 0.08)), 0.0)
			jam = Obstacles.segment(b0, b0 + ld * reach) < 1.0
	# held up over the wall or out round it blind, the weapon is clear of it
	# even though his eyes are not
	if cover.active and (cover.blind_s > 0.2 or cover.tick_wants_blind()):
		jam = false
	_block = move_toward(_block, 1.0 if jam else 0.0, delta * 6.0)
	body.in_block = _block
	if Sim.tapped(&"ads") and Sim.held(&"freelook"):
		ads_latched = not ads_latched
	if _sprint or chute or dead:
		ads_latched = false
	var want_ads: float = 1.0 if ((Sim.held(&"ads") or hold_ads or ads_latched) and not elsewhere
		and reloading <= 0.0 and not _sprint and not chute and _block < 0.3) else 0.0
	if binos and (want_ads > 0.0 or _sprint or chute or reloading > 0.0 or _trav != ""
			or _throw_t >= 0.0 or _melee_t >= 0.0):
		binos = false
	if binos:
		want_ads = 0.0
	_bino = move_toward(_bino, 1.0 if binos else 0.0, delta * 5.0)
	_ads = move_toward(_ads, want_ads, delta * (7.5 if not g.get("scope", false) else 5.0))
	var keeps: bool = reloading > 0.0 and (Sim.held(&"ads") or hold_ads or ads_latched) and not _sprint and not chute
	_kept = move_toward(_kept, 1.0 if keeps else 0.0, delta * 6.0)
	# Leaning out round a corner. Q and E are the rudder in a cockpit and
	# nothing at all on the ground.
	var want_lean: float = 0.0 if (_sprint or not on_floor or prone or elsewhere) else \
		Sim.strength(&"yaw_right") - Sim.strength(&"yaw_left")
	# and out round the end of the wall he is in cover against, on the sights
	want_lean += cover.lean()
	_lean = lerpf(_lean, clampf(want_lean, -1.0, 1.0), clampf(delta * 9.0, 0.0, 1.0))
	body.in_blind = cover.pose
	if is_instance_valid(cam):
		var zoom: float = arms.scope_fov(g)
		if third:
			zoom = maxf(zoom, 44.0)
		# the world opens out a little at a run
		var open: float = BASE_FOV + 6.0 * _sprint_s
		# (loading with the aim held he goes on looking where he was: not all the way back)
		var up_k: float = maxf(_ads * _ads * (3.0 - 2.0 * _ads), 0.25 * _kept)
		look_fov = lerpf(open, zoom, up_k)
		cam.fov = look_fov
		if not third and g.get("scope", false):
			# Through glass the eye stays where it is and the magnifying is
			# done inside the scope (`ScopeView`): the view only closes in
			# far enough for the eyepiece to fill it.
			cam.fov = lerpf(open, ScopeView.EYE_FOV, up_k)
		if _bino > 0.0:
			cam.fov = lerpf(cam.fov, BINO_FOV, _bino * _bino * (3.0 - 2.0 * _bino))
			look_fov = cam.fov
			_glass_t -= delta
			if _glass_t <= 0.0 and _bino > 0.9:
				_glass_t = 0.2
				_range_glass()
		# what is being looked at is this close, whatever the view's own field
		# (`Soldier._pose`, `Aircraft`'s animation rate)
		cam.set_meta(&"look_fov", look_fov)
	# his own frame: x to the right, y forward
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	body.in_move = Vector2(flat.dot(right), flat.dot(fwd))
	body.in_crouch = crouching and on_floor
	body.in_prone = prone and _slide <= 0.0
	body.in_air = 0 if on_floor else (1 if vel.y > 0.0 else -1)
	# the weapon follows the whole of the climb the view takes, or the sights
	# sit below the crosshair while it settles
	body.in_pitch = pitch + _recoil
	body.in_ready = 0.0 if (_sprint and moving) or chute or _grab_t >= 0.0 or elsewhere else 1.0
	body.in_ads = _ads
	body.in_lean = _lean if not chute else _chute_turn
	body.in_sway = sway
	if is_instance_valid(_canopy) and chute:
		# the canopy banks into the turn
		_canopy.rotation = Vector3(0.0, 0.0, -_chute_turn * 0.28)
	body.in_reload = (1.0 - clampf(reloading / _reload_span, 0.0, 1.0)) if reloading > 0.0 else -1.0
	body.in_reload_empty = reloading > 0.0 and arms._reload_empty
	body.in_kept = _kept
	body.in_clip_again = arms.clip_again
	body.in_clip_more = reloading > 0.0 and arms.clip_more(gun_spec())
	body.in_drum = arms.drum_stage if reloading > 0.0 else ""
	# a launcher's round, or the arrow on the string, gone with the shot
	body.in_spent = bool(g.get("warhead", false) or g.get("bow", false)) and ammo <= 0
	body.in_pump = _pump_t
	body.in_rounds = ammo
	body.in_take = mini(maxi(int(g["mag"]) - ammo, 0), spare)
	body.squeezing = _trigger_was and reloading <= 0.0
	if _trav == "":
		if _grab_t >= 0.0:
			body.in_action = "grab"
			body.in_action_t = _grab_t
			if is_instance_valid(_grab_item):
				body.in_point = _grab_item.global_position + Vector3(0, 0.08, 0)
		elif _slide > 0.0:
			body.in_action = "slide"
			body.in_action_t = 1.0 - _slide / 0.85
		elif _seat_t > 0.0:
			# (strapped in: see below)
			body.in_action = "seat"
		elif chute:
			body.in_action = "chute"
		elif is_instance_valid(ride):
			# sat in the door of whatever is carrying him
			body.in_action = "seat"
		elif rope != Vector3.INF:
			# both hands on the rope
			body.in_action = "rope"
			body.in_point = rope
			body.in_action_t = clampf((-vel.y - 2.2) / maxf(RAPPEL - 2.2, 0.1), 0.0, 1.0)
		elif _throw_t >= 0.0:
			body.in_action = "throw"
			body.in_action_t = _throw_t
		elif _melee_t >= 0.0:
			body.in_action = "stab"
			body.in_action_t = _melee_t
		else:
			body.in_action = ""
	body.in_strapped = _seat_t > 0.0
	body.in_turn = Vector2(wrapf(yaw - _yaw_was, -PI, PI), pitch - _pitch_was) / maxf(delta, 0.001)
	body.in_foot_ik = on_ground_ik
	_yaw_was = yaw
	_pitch_was = pitch
	body.position = Vector3.ZERO
	# chest and head with mass, on his own two feet in the open: not in the
	# belly of something doing Mach 1, where the world's boxes are not his
	body.in_physical = frame == null and not is_instance_valid(ride) and not chute and _seat_t <= 0.0 and not dead \
		and not swimming
	body.animate(delta)
	_rig_lines()
	# the view goes down with the body: see `Pilot._prone_s`
	var eye_want: float = lerpf(EYE_CROUCH + 0.25 + _rest_h if crouching else EYE, 0.55,
		body.prone_amount())
	if is_instance_valid(ride):
		# sat on the floor of the cabin
		eye_want = Pilot.SEAT_EYE
	_eye = lerpf(_eye, eye_want, clampf(delta * 9.0, 0, 1))
	# your own boots on the road
	if body.steps != _steps_seen:
		_steps_seen = body.steps
		if on_floor and moving:
			var loud: float = -9.0 if _sprint else (-22.0 if crouching else -15.0)
			Sfx.play_at(get_tree().current_scene, ["step_a", "step_b", "step_c"][randi() % 3],
				global_position, loud, randf_range(0.9, 1.12), 45.0)
			if _sprint and is_instance_valid(arena) and arena.has_method("heard"):
				arena.heard(global_position, side, 14.0)

## Where the camera is. `ref` is the frame the view angles are measured in:
## the world, or the hold of whatever he is riding in.
func _view(delta: float, ref: Basis) -> void:
	# through the glasses there is no rifle in the way, and no shoulder either
	var glass: bool = _bino > 0.5 or on_unit()
	body.visible = not glass
	body.set_head_visible(third and not glass)
	_jolt_step(delta)
	var up: Basis = ref * Basis(Vector3.UP, yaw + sway.x + _jolt.y)
	var look: Basis = up * Basis(Vector3.RIGHT, pitch + _recoil + sway.y + _jolt.x) \
		* Basis(Vector3.BACK, _jolt.z)
	# ALT in third person: the camera goes round him, he keeps facing where he
	# was, and it swings back behind him when let go. Not through the sights,
	# and not while a screen has the pointer.
	_freeing = third and not glass and _ads < 0.5 and Sim.held(&"freelook") \
		and not Sim.ui_pointer and not dead
	if not _freeing:
		var back_k: float = 1.0 - exp(-8.0 * delta)
		_free_yaw = lerpf(_free_yaw, 0.0, back_k)
		_free_pitch = lerpf(_free_pitch, 0.0, back_k)
		if absf(_free_yaw) < 0.001 and absf(_free_pitch) < 0.001:
			_free_yaw = 0.0
			_free_pitch = 0.0
	if third and not glass:
		# Over the right shoulder, close enough to shoot from. A camera four
		# metres back and centred looked at the back of his head: the thing
		# you were aiming at was behind him.
		var pivot: Vector3 = global_position + ref * Vector3(0, _eye - 0.05, 0) \
			+ up * Vector3(_lean * 0.35, 0, 0)
		var boom := Vector3(0.62, 0.22, lerpf(2.6, 1.55, _ads))
		# in cover the view goes round him as it does on ALT, and that is
		# where he aims: further out and centred, so he is in it against the
		# wall whichever way it looks
		if cover.active:
			boom = boom.lerp(Vector3(0.0, 0.30, 2.9), clampf(1.0 - _ads, 0.0, 1.0))
		_aim_xf = Transform3D(look, _boom_end(pivot, look * boom))
		if _free_yaw == 0.0 and _free_pitch == 0.0:
			cam.global_transform = _aim_xf
		else:
			# Round him rather than round the shoulder: a little further out
			# and centred, so looking back shows him and not his ear.
			var free_k: float = clampf((absf(_free_yaw) + absf(_free_pitch)) / 0.4, 0.0, 1.0)
			var fpit: float = clampf(pitch + _free_pitch, -1.35, 1.35)
			var fl: Basis = up * Basis(Vector3.UP, _free_yaw) * Basis(Vector3.RIGHT, fpit)
			var fboom: Vector3 = boom.lerp(Vector3(0.0, 0.25, 2.9), free_k)
			cam.global_transform = Transform3D(fl, _boom_end(pivot, fl * fboom))
	else:
		# One body, one animation set, both views: the eye is in the head,
		# and only the head is hidden. The camera used to sit a hand's breadth
		# back along the line of sight to make the rifle look far enough away,
		# which put it inside the chest -- or behind the back looking down --
		# and the butt of every long gun in the lens. The weapon is now placed
		# out on the shoulder where it belongs (`Pilot.BUTT_ADS`), so the eye
		# can be where the eye is.
		var roll: Basis = look * Basis(Vector3.BACK, -_lean * 0.10)
		# Worked in his own frame and only then put out into the world: the
		# view's place against the body and the weapon in small numbers, for
		# what is drawn a few centimetres from the eye (`ScopeView`).
		var lb: Basis = global_transform.basis.orthonormalized().inverse() * roll
		var eye_l: Vector3 = body.transform * body._eye_s
		view_local = Transform3D(lb, eye_l + lb * Vector3(0.0, 0.0, -_eye_relief_gap(eye_l)))
		cam.global_transform = global_transform * view_local
		_aim_xf = cam.global_transform
	_aim_laser()

## Up to a glass sight the eye goes forward along the line until it is at the
## eyepiece's eye relief (`ScopeView.EYE_RELIEF`). The weapon is placed by its
## butt in the shoulder (`Pilot._place_weapon`), which leaves a scope's
## eyepiece a hand's breadth and more out from the eye -- a small dark ring
## with the picture lost in the middle of it. A man on a scope has his head
## down on the comb and his eye where the picture is.
func _eye_relief_gap(eye_l: Vector3) -> float:
	if third or _ads <= 0.0 or not body.has_gun():
		return 0.0
	var g: Dictionary = body.gun
	if not g.get("scope", false):
		return 0.0
	var ep: Dictionary = GunModel.eyepiece(g)
	# in his own frame, like the eye: see `view_local`
	var gx: Transform3D = body.transform * body.weapon_mount.transform * body.gun_node.transform
	var at: Vector3 = gx * Vector3(0.0, float(g.get("sight", 0.08)), float(ep["z"]))
	var gap: float = (at - eye_l).dot(-gx.basis.z.normalized()) - ScopeView.EYE_RELIEF
	var k: float = _ads * _ads * (3.0 - 2.0 * _ads)
	return clampf(gap, 0.0, 0.30) * k

## The rifle's IR laser (`IrLaser`), on the line of the sights: it leaves the
## muzzle and crosses the line of sight a hundred metres out, so the dot is on
## what the sights are on at any fighting range. L turns it off and on.
var laser: IrLaser = null

func _aim_laser() -> void:
	if laser == null:
		laser = IrLaser.new()
		add_child(laser)
	if Sim.tapped(&"laser"):
		laser.on = not laser.on
		if IrLaser.nvg:
			Sim.report("IR laser %s" % ("on" if laser.on else "off"), Sim.Ev.INFO)
	if dead or not body.has_gun():
		laser.visible = false
		return
	var from: Vector3 = body.muzzle_pos()
	var zero: Vector3 = _aim_xf.origin - _aim_xf.basis.z * 100.0
	var to_zero: Vector3 = (zero - from).normalized()
	# The laser is bolted to the barrel and goes where the barrel goes. Aimed
	# at the sight's zero whatever the gun was doing, a rifle swinging low
	# across the chest at a run threw its beam up to the middle of the screen
	# -- a line out of the camera, not out of the weapon. Only with the gun
	# actually up on the line (within a few degrees of it) does the beam take
	# the zero, so the dot still sits on the sights at any fighting range.
	var dir: Vector3 = to_zero
	if is_instance_valid(body.muzzle):
		var bore: Vector3 = -body.muzzle.global_transform.basis.z.normalized()
		var off: float = bore.angle_to(to_zero)
		dir = to_zero.slerp(bore, smoothstep(deg_to_rad(2.0), deg_to_rad(6.0), off))
	laser.aim(from, dir)

## Where a camera on the end of `arm` from `pivot` can actually go: walls stop
## it, and so does the ground.
func _boom_end(pivot: Vector3, arm: Vector3) -> Vector3:
	var want: Vector3 = pivot + arm
	var clear: float = Obstacles.segment(pivot, want)
	if clear < 1.0:
		want = pivot.lerp(want, maxf(clear - 0.12, 0.08))
	if frame == null:
		want.y = maxf(want.y, Sim.height_under(want.x, global_position.y, want.z) + 0.25)
	elif frame.has_meta("walk"):
		# Inside an aircraft the boom stops at its walls. Two and a half
		# metres back over the shoulder went through the cockpit bulkhead
		# into the cabin, or out through the skin, and the view was a grey
		# wall or the outside of the aeroplane.
		var inv := frame.global_transform.affine_inverse()
		var last: Vector3 = pivot
		for k in range(1, 11):
			var p: Vector3 = pivot.lerp(want, float(k) / 10.0)
			if not Effects._in_walk(frame, inv * p) and not Effects._in_walk(frame, inv * p - Vector3(0, 0.6, 0)):
				return pivot.lerp(last, 0.85) if k > 1 else pivot
			last = p
	return want

func hit_radius() -> float:
	return 0.9

## Where his head is, for whoever is looking for it: out to the side he is leaning.
func head_at() -> Vector3:
	return global_position + Vector3(cos(yaw), 0.0, -sin(yaw)) * _lean * 0.35 \
		+ Vector3(0.0, EYE_CROUCH if crouching else EYE, 0.0)

func is_alive() -> bool:
	return not dead

## Has he any equipment left in hand, or C4 out that waits for him to set it off?
func has_equipment() -> bool:
	return is_alive() and (equip_n > 0 or quad != null or Charge.out_of(get_tree(), self).any(
		func(c: Charge) -> bool: return c.kind == "c4"))

## Rifle rounds ask this instead of `hit_radius`: a body and a head, not a ball
## at the ankles.
func bullet_hit(from: Vector3, to: Vector3) -> Vector2:
	var r: Vector2 = Firearm.prone_hit(global_position, yaw, from, to) if prone \
		else (body.bullet_hit(from, to) if is_instance_valid(body)
		else Firearm.body_hit(global_position, crouching, from, to))
	if r.x > 0.0:
		# from the figure, by where it went in; the column only has a number
		var part: String = body.last_part if is_instance_valid(body) and not prone else ""
		if part != "":
			_last_head = part == "head"
			_last_low = part.begins_with("thigh") or part.begins_with("shin")
		else:
			_last_head = r.x > 2.0
			_last_low = r.x < 0.9
		_shot_now = true
		_hit_dir = (to - from).normalized()
	return r

## The way the last round to find him was going.
var _hit_dir := Vector3.ZERO
## The view knocked off where he was looking by a hit (pitch, yaw, roll),
## springing back: the aim goes with it, for a moment.
var _jolt := Vector3.ZERO
var _jolt_v := Vector3.ZERO

func _jolt_step(delta: float) -> void:
	if _jolt == Vector3.ZERO and _jolt_v == Vector3.ZERO:
		return
	var n: int = maxi(1, ceili(delta / 0.016))
	var h: float = delta / float(n)
	for i in n:
		_jolt_v += (-170.0 * _jolt - 15.0 * _jolt_v) * h
		_jolt += _jolt_v * h
	if _jolt.length() + _jolt_v.length() * 0.05 < 0.0005:
		_jolt = Vector3.ZERO
		_jolt_v = Vector3.ZERO

## Knocked: the view, the body, and a shove the way it pushed him.
func _knocked(push: Vector3, at_h: float, force: float, shove: float) -> void:
	if dead:
		return
	var l: Vector3 = global_transform.basis.orthonormalized().inverse() * push
	l.y = 0.0
	l = l.normalized() if l.length() > 0.01 else Vector3(0, 0, 1)
	# pushed back, the view goes up; from the side, it turns and rolls away
	_jolt_v += Vector3(l.z * 1.8 + (1.2 if at_h > 1.5 else 0.0), -l.x * 1.4 + randf_range(-0.6, 0.6),
		-l.x * 1.6 + randf_range(-0.4, 0.4)) * force
	if is_instance_valid(body):
		body.flinch(push, at_h, force)
	var flat := Vector3(push.x, 0.0, push.z)
	if flat.length() > 0.01 and not sheltered:
		vel += flat.normalized() * shove

## The ground jumps under him: something very big has come down near by.
func shaken(hard: float) -> void:
	if not dead and hard > 0.0:
		_jolt_v += Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-0.8, 0.8)) * hard

## Stabbed: thrown by it, and the wound (`Melee.strike`).
func melee_hit(push: Vector3, amount: float, from: Node) -> void:
	if dead or sheltered:
		return
	_knocked(push, 1.2, 1.3, 3.0)
	var was: String = KillFeed.cause
	KillFeed.cause = "knife"
	take_hit(amount, from)
	KillFeed.cause = was

## His knife: how far through the stab (-1 not stabbing), and whether it has
## landed yet (`WalkerArms`).
var _melee_t := -1.0
var melee_landed := false


## A blast went off at `at`; `k` 1 on top of it, 0 at the edge of its reach.
func blast_push(at: Vector3, k: float) -> void:
	if dead or sheltered:
		return
	var away: Vector3 = global_position + Vector3(0, 0.9, 0) - at
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else Vector3(0, 0, 1)
	_knocked(away, 1.2, 0.5 + 1.0 * k, 2.0 + 6.0 * k)

## As `Soldier`: the next damage is a round's, and he falls whole from it.
var _shot_now := false
var _last_shot := false

## What the last thing to hit him was, for what is left of him afterwards.
var _last_amount := 0.0
var _last_head := false
var _last_low := false

## What the last thing to hurt him was, for the kill feed.
var last_cause := ""

func take_hit(amount: float, from: Node = null) -> void:
	# nor in the cabin of a scripted ride, where he cannot shoot back
	if dead or sheltered or is_instance_valid(ride):
		return
	last_cause = KillFeed.weapon_of(from)
	_last_shot = _shot_now
	_shot_now = false
	amount = _through_armour(amount)
	health -= amount
	_last_amount = amount
	if flying():
		quad.give_back()
	if amount >= 120.0:
		_last_head = false
	_since_hit = 0.0
	if from != null and is_instance_valid(from):
		# (himself, for what is his own doing: whoever shot him a minute ago had it put down to him)
		last_attacker = from
		if from != self and from is Node3D:
			hurt_from = (from as Node3D).global_position
			hurt_t = 1.1
	if amount > 2.0 and is_inside_tree():
		Sfx.play_ui(get_tree().current_scene, "hurt", -5.0, randf_range(0.9, 1.1))
		_recoil += randf_range(0.01, 0.025)
	if _last_shot and health > 0.0 and _hit_dir != Vector3.ZERO:
		_knocked(_hit_dir, 1.68 if _last_head else (0.5 if _last_low else 1.2),
			clampf(amount / 45.0, 0.3, 1.2), 1.2)
	if health <= 0.0:
		_go_ragdoll(vel)

func _go_ragdoll(v: Vector3) -> void:
	dead = true
	if chute:
		_canopy_loose()
	arms._pack_tube()
	leave_post()
	# The same as anybody else: what killed him decides what is left.
	var from_dir := Vector3.ZERO
	if is_instance_valid(last_attacker) and last_attacker is Node3D and last_attacker != self:
		from_dir = (global_position - (last_attacker as Node3D).global_position).normalized()
	# (nobody looks out of him any more: he falls with his head on, and what is in him)
	body.set_head_visible(true)
	Ragdoll.fall(get_parent(), global_transform, v, Pilot.SUIT, Pilot.HELMET,
		_last_amount, _last_head, _last_low, from_dir, 26.0, body, _last_shot)
	body.visible = false
	# and he sees it: the view goes out over the shoulder as he goes down
	third = true
	if not is_instance_valid(arena):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	died.emit(global_position)

## Closest boardable jet within reach and roughly in front of you.
func _scan() -> void:
	target_jet = null
	# Reach is measured to the hull, not to the origin. Measuring to the origin
	# means a transport parked nearby beats the tank you are standing against,
	# because its centre happens to be closer than the tank's -- and on a big
	# enough aeroplane you can be under the wing and still out of "reach".
	var best := 4.5
	for n in get_tree().get_nodes_in_group("boardable"):
		if not is_instance_valid(n):
			continue
		# somebody else's aircraft: not its cockpit, and its hold is walked
		# into up the ramp, not boarded with a key
		if n.is_in_group("remote"):
			continue
		# the aircraft he is standing in is nearer than anything in it: its
		# seat is got into at the helm, not by being inside it
		if frame != null and n == frame_owner:
			continue
		var d: float = n.hull_distance(global_position) if n.has_method("hull_distance") \
			else global_position.distance_to(n.global_position) - 6.0
		if d < best:
			best = d
			target_jet = n
	# a car parked in the street, nearer than anything else: driven away
	# (`Crew.board` takes it off the street as one that is driven)
	if frame == null and not TownSet.live.is_empty():
		var car: MeshInstance3D = TownSet.car_near(global_position, minf(best, 1.6))
		if car != null:
			target_jet = car

## The lift within reach, and what U does there (`Lift.near`).
var _lift_here: Array = []

func prompt() -> String:
	if is_instance_valid(post):
		# (not across the sights while he is on them)
		return "" if _post_zoom > 0.1 and not third else "U   off the gun        RMB   sights"
	if frame == null and is_instance_valid(_post_near) and _lift_here.is_empty():
		return "U   get on the %s" % String(_post_near.gun_spec()["name"])
	if frame == null and not _lift_here.is_empty():
		return String(_lift_here[2])
	if frame == null and not near_ladder.is_empty() and _wall < 0:
		return "U   climb the ladder   (or SPACE while walking into it)"
	if frame == null and is_instance_valid(_near_drop) and _grab_t < 0.0:
		# A box of rounds or a first aid kit is helped from, not carried
		# (`_take`), and has no weapon to name: reading one as a weapon was
		# `String(null)`, an error every frame spent standing beside it.
		if _near_drop.has_method("resupply"):
			var what: String = String(_near_drop.call("label")) if _near_drop.has_method("label") \
				else "supplies"
			return "F   take the %s" % what.to_lower()
		var id: int = Firearm.index_of(String(_near_drop.get("kit")))
		if slots.has(id):
			return "F   take the rounds from the %s" % String(Firearm.KIT[id]["name"])
		return "F   swap for the %s" % String(Firearm.KIT[id]["name"])
	if frame != null and frame.has_meta("helm") \
			and position.distance_to(frame.get_meta("helm") as Vector3) < 1.3:
		return "U   take the controls"
	if _near_switch():
		return "U   %s the cargo ramp" % ("shut" if bool(frame_owner.get("ramp_open")) else "lower")
	if frame != null and _near_door() and is_instance_valid(frame_owner):
		return "U   %s the door" % ("shut" if bool(frame_owner.get("cabin_door_open")) else "open")
	if frame != null and is_instance_valid(target_jet):
		return "U   climb into %s" % (target_jet.display_name() if target_jet.has_method("display_name")
			else "it")
	if target_jet is Vessel:
		return "U   take the conn of the %s" % String(target_jet.display_name()).to_lower()
	if target_jet is LandingCraft:
		return "U   take the %s" % String(target_jet.display_name()).to_lower()
	if frame != null and frame_owner is Starship:
		return (frame_owner as Starship).way(position)
	# up on a flight deck, the way down to the hold: only by the stairs,
	# through a doorway in the bulkhead to one side, which is easy to miss
	if frame != null and frame.has_meta("treads") and not frame.has_meta("exit") \
			and position.y > 1.5:
		var tr0: Array = (frame.get_meta("treads") as Array)[0]
		var lr: String = "left" if (tr0[0] as Vector3).x < 0.0 else "right"
		return "the stairs down to the hold: aft, through the door on the %s" % lr
	if frame != null and frame.has_meta("exit"):
		var stairs_up: bool = is_instance_valid(frame_owner) and frame_owner.has_method("stairs_info") \
			and not frame_owner.stairs_info().is_empty() and bool(frame_owner.get("cabin_door_open"))
		return "out of the forward door and down the stairs" if stairs_up \
			else "the cockpit is forward — U at the captain's seat"
	if frame != null:
		var way_out: String = "down the ramp to get out" if is_instance_valid(frame_owner) \
			and frame_owner.get("ramp_open") else "ramp shut"
		if is_instance_valid(frame_owner) and frame_owner.spec.get("gunship", false):
			return "G   gun station        %s" % way_out
		return way_out
	if target_jet == null:
		return ""
	var car_says: String = CarPanels.prompt_for(self, target_jet)
	if car_says != "":
		return car_says
	var nm := "aircraft"
	if target_jet.has_method("display_name"):
		nm = target_jet.display_name()
	elif "spec" in target_jet:
		nm = String(target_jet.spec["name"])
	return "U   climb into %s" % nm

func _exit_tree() -> void:
	arms._pack_tube()
	leave_post()

## See `WalkerArms.hit_confirm`.
func hit_confirm(head: bool, killed: bool) -> void:
	arms.hit_confirm(head, killed)

## See `WalkerArms.scope_fov`.
func scope_fov(g: Dictionary) -> float:
	return arms.scope_fov(g)

## See `WalkerArms.scoped`.
func scoped() -> bool:
	return arms.scoped()

## A step from `was` to `to` ran into something: where he gets to instead.
##
## It was the world's x or z of the step, whichever was clear, or nothing.
## Along a wall square to the world that slides; brushing the jamb of a
## doorway, or any wall a building has been turned off square, both halves of
## the step were into it and he stopped dead -- a man the width of most of
## a doorway had to come at it straight to get through. So the step is laid
## along the face he met first, and if that is blocked too and he is at the
## end of the face -- the edge of a jamb -- he is eased round it, toward the
## opening, as a body is.
func _slide_past(was: Vector3, to: Vector3) -> Vector3:
	var step := Vector3(to.x - was.x, 0.0, to.z - was.z)
	var len_s: float = step.length()
	var hit: int = Obstacles.blocks(to, BODY_R)
	if hit >= 0 and len_s > 1e-5:
		var n: Vector3 = Obstacles.face_of(hit, was)["n"]
		n.y = 0.0
		if n.length() > 0.5:
			n = n.normalized()
			var along: Vector3 = step - n * step.dot(n)
			var p1 := Vector3(was.x + along.x, to.y, was.z + along.z)
			if along.length() > 1e-5 and Obstacles.blocks(p1, BODY_R) < 0:
				return p1
			# at the end of the face: round its edge, the nearer way
			var t := Vector3(-n.z, 0.0, n.x)
			var c: Vector3 = Obstacles.centre_of(hit)
			var hv: Vector2 = Obstacles.half_of(hit)
			var off: float = (was - c).dot(t)
			var ext: float = absf(t.dot(Basis(Vector3.UP, Obstacles.yaw_of(hit)) * Vector3(hv.x, 0.0, 0.0))) \
				+ absf(t.dot(Basis(Vector3.UP, Obstacles.yaw_of(hit)) * Vector3(0.0, 0.0, hv.y)))
			if ext - absf(off) < BODY_R + 0.35 and step.dot(-n) > len_s * 0.3:
				var round_it: Vector3 = t * signf(off if absf(off) > 0.01 else 1.0) * len_s * 0.8
				var p2 := Vector3(was.x + round_it.x, to.y, was.z + round_it.z)
				if Obstacles.blocks(p2, BODY_R) < 0:
					return p2
	var try_x := Vector3(to.x, to.y, was.z)
	var try_z := Vector3(was.x, to.y, to.z)
	if Obstacles.blocks(try_x, BODY_R) < 0:
		return try_x
	if Obstacles.blocks(try_z, BODY_R) < 0:
		return try_z
	return Vector3(was.x, to.y, was.z)
