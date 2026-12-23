extends Node
## Which screen is up, the current world's state, and the frame's bookkeeping. No game rules in here.

const WorldState := preload("res://src/core/world_state.gd")
const Save := preload("res://src/core/save.gd")
const Cost := preload("res://src/core/cost.gd")
const Baker := preload("res://src/bake/baker.gd")
const Movers := preload("res://src/net/movers.gd")
const Overlay := preload("res://src/ui/debug_overlay.gd")
const MENU := "res://scenes/menu.tscn"
const FLY := "res://scenes/fly.tscn"
const PLAY := "res://scenes/play.tscn"

var state: WorldState = null       # null in the menu
var map := ""                      # the baked map to stream; empty = the placeholder test city
var overlay: Overlay
var flyers := Movers.new("flyers") # everyone's camera, in the free-camera maps
var people := Movers.new("people") # everyone's body (src/actors/players.gd)
var cars := Movers.new("cars")     # every car (src/vehicles/cars.gd)
var props := Movers.new("props")   # what was moved in the street (src/props/props.gd)
var on_foot := false               # the world on screen is played, not flown over
var wanted := ""                   # a host's map that has to be built here before we can go in; the menu does that
var follow_host := true            # tests that only want the connection turn this off
var _autosave_in := 0.0


func _ready() -> void:
	process_priority = 1000        # last: closes the frame's cost meter
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay = Overlay.new()
	add_child(overlay)
	Net.sections.add_movers(flyers)
	Net.sections.add_movers(people)
	Net.sections.add_movers(cars)
	Net.sections.add_movers(props)
	Net.welcomed.connect(_welcomed)
	Net.player_left.connect(func(peer: int) -> void: Streamer.drop_viewer(peer))
	Net.ended.connect(func(_why: String) -> void:
		if state != null and state.remote:
			to_menu())


## Opens a world: makes its state, loads its save if there is one. The caller puts the scene up.
func open_world(world: String, world_seed: int) -> void:
	close_world()
	Clock.reset()
	Events.clear()
	state = WorldState.new(world, world_seed)
	state.entities.spawned.connect(func(id: int) -> void: Events.post(&"entity_spawned", [id]))
	state.entities.removed.connect(func(id: int) -> void: Events.post(&"entity_removed", [id]))
	state.save.finished.connect(_saved)
	var err := state.save.load_newest(Save.autosave_path(world))
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_warning("world '%s' didn't load: %s" % [world, error_string(err)])
	for line: String in state.save.report:
		push_warning("save: " + line)
	_restart_autosave()


## Saves and lets go of the world.
func close_world() -> void:
	if state == null:
		return
	state.save.wait()
	if state.remote:
		state = null
		return
	var err := state.save.save(Save.autosave_path(state.name), state.meta(), true)
	if err != OK:
		push_error("world '%s' didn't save: %s" % [state.name, error_string(err)])
	state = null


## The timer calls this, and so will safehouse sleep.
func autosave() -> void:
	if state != null and Net.is_host():
		state.save.save_async(Save.autosave_path(state.name), state.meta(), true)
	_restart_autosave()


func to_menu() -> void:
	close_world()
	Net.leave()
	wanted = ""
	get_tree().change_scene_to_file(MENU)


## A free camera over a map. A real map has to be baked first (src/bake/baker.gd; the menu does that).
func to_fly(p_map: String) -> void:
	map = p_map
	on_foot = false
	open_world("fly_" + (map if map != "" else "test"), 1)
	get_tree().change_scene_to_file(FLY)


## On foot in a map, wherever it says players start.
func to_play(p_map: String) -> void:
	map = p_map
	on_foot = true
	open_world(map, 1)
	get_tree().change_scene_to_file(PLAY)


## Opens the world on screen to others. Returns an Error; Net.last_error says it in words.
func host() -> int:
	return Net.host(shared_world())


func shared_world() -> Dictionary:
	return {"world": state.name, "seed": state.rng.world_seed, "map": map, "on_foot": on_foot, "map_key": Baker.key_of(map) if map != "" else ""}


## A host let us in.
func _welcomed(info: Dictionary) -> void:
	if not follow_host:
		return
	var m := String(info.map)
	if m != "" and (not Baker.MAPS.has(m) or Baker.key_of(m) != String(info.map_key)):
		Net.leave()
		Net.last_error = "the host's map is different from yours"
		Net.ended.emit(Net.last_error)
		return
	if m == "" or Baker.up_to_date(m):
		enter_shared()
		return
	wanted = m
	var s := get_tree().current_scene
	if s == null or s.scene_file_path != MENU:
		close_world()
		get_tree().change_scene_to_file(MENU)


## Into the host's world: nothing gets loaded or saved here, everything comes from the host.
func enter_shared() -> void:
	wanted = ""
	close_world()
	Events.clear()
	map = String(Net.info.map)
	on_foot = bool(Net.info.get("on_foot", false))
	state = WorldState.new(String(Net.info.world), int(Net.info.seed), true)
	get_tree().change_scene_to_file(PLAY if on_foot else FLY)
	Net.ready_up()


func _process(delta: float) -> void:
	if Net.active and Net.is_host() and Streamer.running():
		for n: int in Net.players:
			if n != 1 and Net.is_ready(n):
				var p: Dictionary = Net.players[n]
				Streamer.set_viewer(n, p.x, p.z)
	if state != null and not state.remote:
		state.save.poll()
		_autosave_in -= delta / maxf(Engine.time_scale, 0.01)
		if _autosave_in <= 0.0:
			autosave()
	Cost.frame_end()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_world()


func _restart_autosave() -> void:
	_autosave_in = float(Settings.value("game/autosave_minutes")) * 60.0


func _saved(path: String, error: int) -> void:
	if error != OK:
		push_error("save to %s failed: %s" % [path, error_string(error)])
