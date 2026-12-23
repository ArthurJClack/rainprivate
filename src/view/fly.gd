extends Node3D
## A free camera over a streamed map (Game.map), or the placeholder test city if that is empty.
## WASD fly, Q / E down and up, Shift fast, mouse looks, N day or night, Esc back to the menu.

const Origin := preload("res://src/world/origin.gd")
const Placeholder := preload("res://src/world/placeholder_source.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Baker := preload("res://src/bake/baker.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Mats := preload("res://src/view/materials.gd")
const SkyView := preload("res://src/view/sky.gd")
const Flyers := preload("res://src/view/flyers.gd")
const STARTS := {"skerrow": [Vector3(-60.0, 34.0, 520.0), -0.2, -0.14]}     # position, yaw, pitch

var world: Origin
var cam: Camera3D
var source: RefCounted
var sky: SkyView
var _yaw := 0.0
var _pitch := -0.15
var _last := PackedFloat64Array()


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
	sky = SkyView.new(Game.map != "")
	add_child(sky)
	if Game.map == "":
		source = Placeholder.new(1)
	else:
		source = Baked.new(Baker.dir_of(Game.map))
		if STARTS.has(Game.map):
			var s: Array = STARTS[Game.map]
			look_from(s[0], float(s[1]), float(s[2]))
	if not Net.is_host():
		look_from(Vector3(float(Net.info.x) + 4.0, float(Net.info.y) + 1.0, float(Net.info.z) + 4.0), _yaw, _pitch)
	var others := Flyers.new()
	others.world = world
	world.add_child(others)
	_last = world.to_world(cam.position)
	Streamer.start(world, source)
	Streamer.set_viewer(Net.my_peer(), _last[0], _last[2])
	Net.set_view(_last[0], _last[1], _last[2])
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func look_from(at: Vector3, yaw: float, pitch: float) -> void:
	cam.position = world.from_world(at.x, at.y, at.z)
	_yaw = yaw
	_pitch = pitch


func set_night(on: bool) -> void:
	sky.set_night(on)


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
	sky.follow(cam.position)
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
		set_night(not sky.night)
