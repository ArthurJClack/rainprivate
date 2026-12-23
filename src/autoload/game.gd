extends Node
## Which screen is up, the current world's state, and the frame's bookkeeping. No game rules in here.

const WorldState := preload("res://src/core/world_state.gd")
const Save := preload("res://src/core/save.gd")
const Cost := preload("res://src/core/cost.gd")
const Overlay := preload("res://src/ui/debug_overlay.gd")
const MENU := "res://scenes/menu.tscn"
const FLY := "res://scenes/fly.tscn"

var state: WorldState = null       # null in the menu
var map := ""                      # the baked map to stream; empty = the placeholder test city
var overlay: Overlay
var _autosave_in := 0.0


func _ready() -> void:
	process_priority = 1000        # last: closes the frame's cost meter
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay = Overlay.new()
	add_child(overlay)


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
	get_tree().change_scene_to_file(MENU)


## A free camera over a map. A real map has to be baked first (src/bake/baker.gd; the menu does that).
func to_fly(p_map: String) -> void:
	map = p_map
	open_world("fly_" + (map if map != "" else "test"), 1)
	get_tree().change_scene_to_file(FLY)


func _process(delta: float) -> void:
	if state != null:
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
