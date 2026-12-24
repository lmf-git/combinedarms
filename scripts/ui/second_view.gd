class_name SecondView
extends SubViewport
## The world from a second place, small, for a corner of the screen: down the gun of what
## he is driving, or out over its tail (`DriverPanels`).
##
## It is drawn only while somebody asks for its picture, and then so many times a second
## and no more: it is the whole of the world over again. A second after nobody has asked
## it is gone.
##
## The sun is not among its lights. The engine draws all there is into the sun's shadows
## once more for every view that has the sun in it, which was the most of what this one
## cost, for shadows nobody makes out in a picture the size of a postcard. The world has
## it on a layer of its own (`SUN_LAYER`) that every other camera sees, and what it would
## have lit is lit evenly here (`_air`).

const SHAPE := Vector2i(384, 256)
## Pictures a second.
const RATE := 24.0
## Where the sun is, among the layers a camera can leave out.
const SUN_LAYER := 1 << 14

## Where from: called for a Transform3D each time it is about to be drawn.
var place := Callable()
var _cam: Camera3D
var _asked := 0
var _last := -1000
static var _plain: Environment = null
static var _lit := PackedVector3Array()

func _init(from: Callable, fov: float) -> void:
	place = from
	size = SHAPE
	own_world_3d = false
	handle_input_locally = false
	gui_disable_input = true
	screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	mesh_lod_threshold = 2.0
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	# after whatever it is looking from has been put where it is this frame
	process_priority = 1000
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.fov = fov
	_cam.cull_mask &= ~(WoundView.XRAY_LAYER | ScopeView.LOCK_LAYER | SUN_LAYER)
	add_child(_cam)
	_cam.current = true
	Effects.zoom_views.append(self)
	_asked = Engine.get_process_frames()

func picture() -> Texture2D:
	_asked = Engine.get_process_frames()
	return get_texture()

func _process(_delta: float) -> void:
	var now: int = Engine.get_process_frames()
	if now - _asked > 3 or not place.is_valid():
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		if now - _asked > 60:
			queue_free()
		return
	var ms: int = Time.get_ticks_msec()
	if ms - _last < 1000.0 / RATE:
		return
	_last = ms
	# as far as the view's own camera sees, for the sky is carried round that at a part
	# of its far plane (`SensorPod.place_now`)
	var view: Camera3D = get_parent().get_viewport().get_camera_3d()
	if view != null and not view.has_meta(&"ride_planes"):
		_cam.far = view.far
	_cam.near = maxf(0.1, _cam.far / Planet.FAR_OVER_NEAR)
	_cam.global_transform = place.call()
	_cam.environment = _air()
	render_target_update_mode = SubViewport.UPDATE_ONCE

## The world's light, with the sun's share of it from all round, and the colour of its sky
## behind everything. (Not the world's sky itself: that is worked out again whenever the
## lights in a view are not those of the view before.)
func _air() -> Environment:
	var world: Node = get_tree().current_scene
	var wx: Weather = world.get("weather")
	var env: Environment = world.get("_env")
	if wx == null or env == null or wx._light_told.size() < 5:
		return _plain
	if _plain == null:
		_plain = Environment.new()
		_plain.background_mode = Environment.BG_COLOR
		_plain.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_plain.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		_plain.ambient_light_energy = 1.0
	if wx._light_told == _lit and _plain.tonemap_exposure == env.tonemap_exposure:
		return _plain
	_lit = wx._light_told
	_plain.tonemap_mode = env.tonemap_mode
	_plain.tonemap_white = env.tonemap_white
	_plain.tonemap_exposure = env.tonemap_exposure
	_plain.background_color = wx.sky_horizon
	var all: Vector3 = _lit[4] + _lit[1] * (0.30 + 0.62 * maxf(_lit[0].y, 0.0))
	var most: float = maxf(maxf(all.x, all.y), maxf(all.z, 0.001))
	all /= most
	_plain.ambient_light_color = Color(all.x, all.y, all.z).linear_to_srgb()
	_plain.ambient_light_energy = most
	return _plain
