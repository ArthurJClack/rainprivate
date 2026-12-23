extends Node3D
## The streaming test city: a free camera over placeholder blocks, with the streamer and the floating origin running.
## WASD fly, Q / E down and up, Shift fast, mouse looks, Esc back to the menu.

const Origin := preload("res://src/world/origin.gd")
const Placeholder := preload("res://src/world/placeholder_source.gd")

var world: Origin
var cam: Camera3D
var _yaw := 0.0
var _pitch := -0.15
var _last := PackedFloat64Array()


func _ready() -> void:
	world = Origin.new()
	add_child(world)
	cam = Camera3D.new()
	cam.position = Vector3(6.0, 40.0, 6.0)
	cam.far = 7000.0
	cam.near = 0.2
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(cam)
	cam.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_energy = 0.9
	sun.light_color = Color(0.93, 0.95, 1.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.61, 0.65)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.68, 0.75)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.61, 0.65)
	env.fog_density = 0.00045
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_last = world.to_world(cam.position)
	Streamer.start(world, Placeholder.new(Game.state.rng.world_seed if Game.state != null else 1))
	Streamer.set_viewer(Net.my_peer(), _last[0], _last[2])
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	cam.rotation = Vector3(_pitch, _yaw, 0.0)
	var dir := Vector3(_axis(KEY_A, KEY_D), _axis(KEY_Q, KEY_E), _axis(KEY_W, KEY_S))
	cam.position += cam.basis * dir * (160.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 40.0) * delta
	cam.position.y = maxf(cam.position.y, 1.7)
	var p := world.to_world(cam.position)
	var dt := maxf(delta, 0.001)
	Streamer.set_viewer(Net.my_peer(), p[0], p[2], (p[0] - _last[0]) / dt, (p[2] - _last[2]) / dt)
	_last = p


static func _axis(minus: Key, plus: Key) -> float:
	return float(Input.is_physical_key_pressed(plus)) - float(Input.is_physical_key_pressed(minus))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= (e as InputEventMouseMotion).relative.x * 0.0025
		_pitch = clampf(_pitch - (e as InputEventMouseMotion).relative.y * 0.0025, -1.5, 1.5)
	elif e.is_action_pressed(&"ui_cancel"):
		Game.to_menu()
