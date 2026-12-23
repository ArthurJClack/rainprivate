extends Node3D
## On foot in a baked map: the world, everyone in it, a camera and the HUD. The rules are in src/actors/.
## Keys: data/controls.json. Esc goes back to the menu.

const Origin := preload("res://src/world/origin.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Baker := preload("res://src/bake/baker.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const SkyView := preload("res://src/view/sky.gd")
const Spots := preload("res://src/actors/spots.gd")
const Players := preload("res://src/actors/players.gd")
const People := preload("res://src/view/people.gd")
const Controls := preload("res://src/view/controls.gd")
const Eyes := preload("res://src/view/eyes.gd")
const Hud := preload("res://src/ui/foot_hud.gd")

var world: Origin
var sky: SkyView
var players: Players
var people: People
var controls := Controls.new()
var cam := Eyes.new()
var hud := Hud.new()
var _use_key := ""


func _ready() -> void:
	Controls.prepare()
	_use_key = Controls.key_of("use")
	sky = SkyView.new()
	add_child(sky)
	world = Origin.new()
	add_child(world)
	world.add_child(cam)
	cam.make_current()
	var source := Baked.new(Baker.dir_of(Game.map))
	Streamer.start(world, source)
	players = Players.new()
	players.setup(world, Spots.load_map(Baker.dir_of(Game.map)), source)
	players.read_input = controls.command
	if not Net.is_host():
		# Next to the host, wherever they are.
		players.spawns = [{"x": float(Net.info.x), "y": float(Net.info.y), "z": float(Net.info.z), "yaw": 0.0}]
	add_child(players)
	controls.yaw = players.mine().yaw
	people = People.new()
	people.world = world
	people.players = players
	world.add_child(people)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	_tell_where(0.016)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if Streamer.stats.swaps > 0:
		Textures.full()
	Textures.poll()
	var me := players.mine()
	if me == null:
		return
	controls.update(delta)
	if Controls.hit("night"):
		sky.set_night(not sky.night)
	people.update(delta)
	var own := people.own()
	cam.shoulder = controls.shoulder
	cam.follow(delta, me, own.position, controls.yaw, controls.pitch, controls.first_person)
	own.show_head(cam.blend < 0.6)
	sky.follow(cam.position)
	var p := me.at()
	hud.tell(_use_key, me.prompt(), me.stamina, me.breath, me.aiming or controls.first_person, Streamer.state_of(Streamer.Cells.at(p.x, p.z)) != Streamer.State.FULL)
	_tell_where(delta)


func _tell_where(_delta: float) -> void:
	var me := players.mine()
	var p := me.at()
	Streamer.set_viewer(Net.my_peer(), p.x, p.z, me.velocity.x, me.velocity.z)
	Net.set_view(p.x, p.y, p.z)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		controls.mouse((e as InputEventMouseMotion).relative, cam.fov / Eyes.FOV)
	elif e.is_action_pressed(&"ui_cancel"):
		Game.to_menu()
