extends Node
## Which screen is up, the current world's state, and the frame's bookkeeping. No game rules in here.

const WorldState := preload("res://src/core/world_state.gd")
const Moving := preload("res://src/world/moving.gd")
const Save := preload("res://src/core/save.gd")
const Cost := preload("res://src/core/cost.gd")
const Baker := preload("res://src/bake/baker.gd")
const Movers := preload("res://src/net/movers.gd")
const Intro := preload("res://src/story/intro.gd")
const Overlay := preload("res://src/ui/debug_overlay.gd")
const Replay := preload("res://src/core/replay.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Voices := preload("res://src/view/voices.gd")
const ASK_EVERY := 4.0             # s between two tries at a server that restarts or is full
const COME_BACK := 600.0           # s until we stop
const REPLAYS := "user://replays"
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
var record_to := ""                 # where the next session's replay goes; empty = none
var arms: Array = []               # [[gun, rounds in it, spare], ...] to start with: bots and tests
var hour := -1.0                   # what time a session that gets recorded begins at; below 0 = whatever it is
var _last := ""                    # the address we joined last
var _on_server := false
var follow_host := true            # tests that only want the connection turn this off
var back_to := ""                  # a server that said to come again: its address, until we are in or give up
var line := 0                      # our place in front of a full server, 0 = not waiting
var _again_in := 0.0
var _give_up := 0.0
var _autosave_in := 0.0
var _quitting := false


func _exit_tree() -> void:
	Textures.finish()


func _ready() -> void:
	process_priority = 1000        # last: closes the frame's cost meter
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false                 # quit() does it
	overlay = Overlay.new()
	add_child(overlay)
	Net.sections.add_movers(flyers)
	Net.sections.add_movers(people)
	Net.sections.add_movers(cars)
	Net.sections.add_movers(props)
	Net.welcomed.connect(_welcomed)
	Net.player_left.connect(func(peer: int) -> void: Streamer.drop_viewer(peer))
	Net.ended.connect(func(why: String) -> void:
		if state != null and state.remote:
			to_menu()
			Net.last_error = why
		_line_gone(why))


## Opens a world: makes its state, loads its save if there is one. The caller puts the scene up.
func open_world(world: String, world_seed: int) -> void:
	close_world()
	Clock.reset()
	Events.clear()
	_open(WorldState.new(world, world_seed))
	var err := state.save.load_newest(Save.autosave_path(world))
	if err == ERR_FILE_NOT_FOUND and Moving.BEFORE.has(world):         # the town they played in is a part of this one now
		err = state.save.load_newest(Save.autosave_path(Moving.BEFORE[world]))
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_warning("world '%s' didn't load: %s" % [world, error_string(err)])
	for line: String in state.save.report:
		push_warning("save: " + line)
	_restart_autosave()


func _open(s: WorldState) -> void:
	state = s
	state.entities.spawned.connect(func(id: int) -> void: Events.post(&"entity_spawned", [id]))
	state.entities.removed.connect(func(id: int) -> void: Events.post(&"entity_removed", [id]))
	state.save.finished.connect(_saved)


## Saves and lets go of the world.
func close_world() -> void:
	if state == null:
		return
	state.save.wait()
	if state.remote or state.scratch:
		state = null
		return
	var err := state.save.save(Save.autosave_path(state.name), state.meta(), true)
	if err != OK:
		push_error("world '%s' didn't save: %s" % [state.name, error_string(err)])
	state = null


## The timer calls this, and so will safehouse sleep.
func autosave() -> void:
	if state != null and Net.is_host() and not state.scratch:
		state.save.save_async(Save.autosave_path(state.name), state.meta(), true)
	_restart_autosave()


## The way out of the game, instead of get_tree().quit(). The engine throws our sound library away before it stops its sound thread,
## which then still mixes voices that are gone: now and then a crash after everything was done. So they go first, and the
## sound thread gets a moment to let go of them.
func quit(code: int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	Voices.hush(get_tree())
	get_tree().paused = true
	var from := Time.get_ticks_msec()
	var frames := 0
	while frames < 6 or Time.get_ticks_msec() - from < 120:
		await get_tree().process_frame
		frames += 1
	get_tree().quit(code)


func to_menu() -> void:
	Replay.stop()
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
	Replay.stop()
	open_world(map, 1)
	if hour >= 0.0:
		Clock.game_s = floorf(Clock.game_s / Clock.DAY_S) * Clock.DAY_S + hour * 3600.0
	if record_to == "" and bool(Settings.value("game/replays")) and not Settings.is_test_run():
		_make_room()
		record_to = REPLAYS + "/last.replay"
	if record_to != "":
		var r := Replay.record(record_to, _head())
		if r != null:
			add_child(r)
		record_to = ""
	get_tree().change_scene_to_file(PLAY)


## The last session and two before it.
func _make_room() -> void:
	for i in [1, 0]:
		var from := REPLAYS + ("/last.replay" if i == 0 else "/last.%d.replay" % i)
		if FileAccess.file_exists(from):
			DirAccess.rename_absolute(from, REPLAYS + "/last.%d.replay" % (i + 1))


## What has to be the same for the same buttons to do the same things.
func _head() -> Dictionary:
	var own := {}
	for key: String in Settings.defaults:
		if key.begins_with("game/") or key.begins_with("driving/") or key.begins_with("aim/"):
			own[key] = Settings.value(key)
	return {"version": Net.version(), "map": map, "map_key": Baker.key_of(map), "seed": state.rng.world_seed, "strict": Replay.strict, "settings": own,
		"still": OS.get_environment("RAINSHADOW_STILL"), "intro": Intro.on, "arms": arms, "at": int(Time.get_unix_time_from_system()), "world": Save.encode(state.save.capture(state.meta()))}


## A server's world: src/server/server.gd puts itself up. OK, ERR_FILE_NOT_FOUND = a new one, or why it can't be read.
func open_server(p_map: String, journal: Object) -> int:
	map = p_map
	on_foot = true
	Replay.stop()
	close_world()
	Clock.reset()
	Events.clear()
	_open(WorldState.new(p_map, 1))
	state.scratch = true
	return journal.load_into(state)


## Runs a recording. "" or why not.
func play_back(r: Replay) -> String:
	if not Baker.MAPS.has(String(r.head.map)) or not Baker.up_to_date(String(r.head.map)):
		return "the map isn't built here"
	if String(r.head.map_key) != Baker.key_of(String(r.head.map)):
		push_warning("replay: made on another version of the map")
	Replay.stop()
	close_world()
	Net.leave()
	map = String(r.head.map)
	on_foot = true
	for key: String in r.head.settings:
		Settings.lend(key, r.head.settings[key])
	OS.set_environment("RAINSHADOW_STILL", String(r.head.still))
	Intro.on = bool(r.head.intro)
	arms = r.head.get("arms", [])
	Replay.strict = bool(r.head.strict)
	Clock.reset()
	Events.clear()
	_open(WorldState.new("replay", int(r.head.seed)))
	state.scratch = true
	state.save.load_bytes(r.head.world)
	Replay.now = r
	add_child(r)
	get_tree().change_scene_to_file(PLAY)
	return ""


## Opens the world on screen to others. Returns an Error; Net.last_error says it in words.
func host() -> int:
	return Net.host(shared_world())


func shared_world() -> Dictionary:
	return {"world": state.name, "seed": state.rng.world_seed, "map": map, "on_foot": on_foot, "map_key": Baker.key_of(map) if map != "" else ""}


## The way into somebody else's world.
func join(address: String) -> int:
	back_to = ""
	line = 0
	_last = address
	return Net.join(address)


func stop_waiting() -> void:
	back_to = ""
	line = 0


## A server that restarts, or is full, wants us to try again, and we do.
func _line_gone(why: String) -> void:
	var server := _on_server
	_on_server = false
	if why.begins_with("RESTART") or server and why == "the host is gone":
		back_to = _last
		line = 0
		_give_up = COME_BACK
	elif why.begins_with("QUEUE "):
		back_to = _last
		line = int(why.trim_prefix("QUEUE "))
		_give_up = COME_BACK
	elif back_to != "" and not why.begins_with("couldn't reach"):
		stop_waiting()                 # it answered, with something else
	_again_in = ASK_EVERY


func _wait_for_it(delta: float) -> void:
	if back_to == "" or Net.active:
		return
	_give_up -= delta
	_again_in -= delta
	if _give_up <= 0.0:
		stop_waiting()
	elif _again_in <= 0.0:
		_again_in = ASK_EVERY
		Net.join(back_to)


## A host let us in.
func _welcomed(info: Dictionary) -> void:
	stop_waiting()
	_on_server = bool(info.get("dedicated", false))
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
	if state != null and not state.remote and not Net.dedicated:
		state.save.poll()
		_autosave_in -= delta / maxf(Engine.time_scale, 0.01)
		if _autosave_in <= 0.0:
			autosave()
	_wait_for_it(delta)
	Cost.frame_end()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_world()
		quit()


func _restart_autosave() -> void:
	_autosave_in = float(Settings.value("game/autosave_minutes")) * 60.0


func _saved(path: String, error: int) -> void:
	if error != OK:
		push_error("save to %s failed: %s" % [path, error_string(error)])
