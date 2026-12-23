extends Node3D
## A free camera over a streamed map (Game.map), or the placeholder test city if that is empty.
## WASD fly, Q / E down and up, Shift fast, mouse looks, N day or night, Esc back to the menu.

const Origin := preload("res://src/world/origin.gd")
const Placeholder := preload("res://src/world/placeholder_source.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Baker := preload("res://src/bake/baker.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Mats := preload("res://src/view/materials.gd")
const Flyers := preload("res://src/view/flyers.gd")
const STARTS := {"skerrow": [Vector3(-60.0, 34.0, 520.0), -0.2, -0.14]}     # position, yaw, pitch

var world: Origin
var cam: Camera3D
var source: RefCounted
var night := false
var _yaw := 0.0
var _pitch := -0.15
var _last := PackedFloat64Array()
var _sun: DirectionalLight3D
var _env: Environment
var _sky: ProceduralSkyMaterial
var _sea: MeshInstance3D


func _ready() -> void:
	Mats.prepare()
	world = Origin.new()
	add_child(world)
	cam = Camera3D.new()
	cam.position = Vector3(6.0, 40.0, 6.0)
	cam.far = 12000.0
	cam.near = 0.2
	cam.fov = 65.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(cam)
	cam.make_current()
	_light()
	if Game.map == "":
		source = Placeholder.new(1)
	else:
		source = Baked.new(Baker.dir_of(Game.map))
		if STARTS.has(Game.map):
			var s: Array = STARTS[Game.map]
			look_from(s[0], float(s[1]), float(s[2]))
		_sea = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(30000.0, 30000.0)
		_sea.mesh = plane
		_sea.material_override = Mats.named("water")
		_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sea.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_sea)
	if not Net.is_host():
		look_from(Vector3(float(Net.info.x) + 4.0, float(Net.info.y) + 1.0, float(Net.info.z) + 4.0), _yaw, _pitch)
	var others := Flyers.new()
	others.world = world
	world.add_child(others)
	_last = world.to_world(cam.position)
	Streamer.start(world, source)
	Streamer.set_viewer(Net.my_peer(), _last[0], _last[2])
	Net.set_view(_last[0], _last[1], _last[2])
	set_night(false)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func look_from(at: Vector3, yaw: float, pitch: float) -> void:
	cam.position = world.from_world(at.x, at.y, at.z)
	_yaw = yaw
	_pitch = pitch


func _light() -> void:
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42, 40, 0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 220.0
	_sun.shadow_bias = 0.12
	_sun.shadow_normal_bias = 3.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(_sun)
	_sky = ProceduralSkyMaterial.new()
	_sky.sun_angle_max = 6.0
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)


## A plain switch until weather and the day cycle arrive (1.15).
func set_night(on: bool) -> void:
	night = on
	_sun.light_energy = 0.6 if on else 1.25
	_sun.light_color = Color(0.55, 0.68, 1.0) if on else Color(1.0, 0.94, 0.85)
	_sky.sky_top_color = Color(0.05, 0.07, 0.11) if on else Color(0.34, 0.45, 0.56)
	_sky.sky_horizon_color = Color(0.17, 0.18, 0.21) if on else Color(0.68, 0.73, 0.76)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = _sky.sky_horizon_color
	_env.fog_light_color = _sky.sky_horizon_color
	_env.fog_density = 0.0004 if on else 0.00022
	_env.ambient_light_energy = 3.0 if on else 1.9
	_env.tonemap_exposure = 1.6 if on else 1.45
	(Mats.named("facade") as ShaderMaterial).set_shader_parameter("night", 1.0 if on else 0.0)


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if Streamer.stats.swaps > 0:
		Textures.full()
	Textures.poll()
	cam.rotation = Vector3(_pitch, _yaw, 0.0)
	var dir := Vector3(_axis(KEY_A, KEY_D), _axis(KEY_Q, KEY_E), _axis(KEY_W, KEY_S))
	cam.position += cam.basis * dir * (160.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 40.0) * delta
	cam.position.y = maxf(cam.position.y, 1.7)
	if _sea != null:
		_sea.position = Vector3(cam.position.x, 0.0, cam.position.z)
	var p := world.to_world(cam.position)
	var dt := maxf(delta, 0.001)
	Streamer.set_viewer(Net.my_peer(), p[0], p[2], (p[0] - _last[0]) / dt, (p[2] - _last[2]) / dt)
	Net.set_view(p[0], p[1], p[2])
	_last = p


static func _axis(minus: Key, plus: Key) -> float:
	return float(Input.is_physical_key_pressed(plus)) - float(Input.is_physical_key_pressed(minus))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= (e as InputEventMouseMotion).relative.x * 0.0025
		_pitch = clampf(_pitch - (e as InputEventMouseMotion).relative.y * 0.0025, -1.5, 1.5)
	elif e.is_action_pressed(&"ui_cancel"):
		Game.to_menu()
	elif e is InputEventKey and e.is_pressed() and not e.is_echo() and (e as InputEventKey).physical_keycode == KEY_N:
		set_night(not night)
