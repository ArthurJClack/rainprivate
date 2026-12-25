extends Node
## Player settings in user://settings.cfg over data/settings_defaults.json, plus the audio buses and the window.
## Test scenes (anything under res://tools/) always run on the defaults and never touch the player's file.

const DEFAULTS_PATH := "res://data/settings_defaults.json"
const PATH := "user://settings.cfg"
const RESOLUTIONS := {"720p": Vector2i(1280, 720), "classic": Vector2i(854, 480), "1080p": Vector2i(1920, 1080)}

signal changed(key: String)

var defaults: Dictionary = {}
var _cfg := ConfigFile.new()
var _persist := true


func _ready() -> void:
	for a: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:      # Godot leaves both off the pad: no menu could be used with one
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = a[1]
		if not InputMap.action_has_event(a[0], e):
			InputMap.action_add_event(a[0], e)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFAULTS_PATH))
	if parsed is Dictionary:
		defaults = parsed
		defaults.erase("_schema")
	else:
		push_error("settings: %s doesn't parse" % DEFAULTS_PATH)
	_persist = not is_test_run()
	if _persist:
		_cfg.load(PATH)
	for bus: String in ["Music", "SFX", "City", "Steps"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "SFX" if bus == "Steps" else "Master")
	_apply()


static func is_test_run() -> bool:
	for a: String in OS.get_cmdline_args():
		if a.begins_with("res://tools/"):
			return true
	return false


func value(key: String) -> Variant:
	var p := key.split("/")
	return _cfg.get_value(p[0], p[1], defaults.get(key))


## Another value for as long as this program runs: a replay brings the settings it was made with.
func lend(key: String, v: Variant) -> void:
	if value(key) == v:
		return
	_persist = false
	put(key, v)


func put(key: String, v: Variant) -> void:
	assert(defaults.has(key), "unknown setting %s" % key)
	var p := key.split("/")
	_cfg.set_value(p[0], p[1], v)
	if _persist:
		_cfg.save(PATH)
	_apply()
	changed.emit(key)


## A key the player moved somewhere else: "k" and its physical code, "m" and a mouse button, "" = as it comes.
func key(action: String) -> String:
	return String(_cfg.get_value("keys", action, ""))


func put_key(action: String, to: String) -> void:
	_cfg.set_value("keys", action, to if to != "" else null)
	if _persist:
		_cfg.save(PATH)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.is_pressed() and not e.is_echo() and (e as InputEventKey).keycode == KEY_F11:
		put("video/fullscreen", not bool(value("video/fullscreen")))


func _apply() -> void:
	_volume("Master", float(value("audio/master")))
	_volume("Music", float(value("audio/music")))
	_volume("SFX", float(value("audio/sfx")))
	_volume("City", float(value("audio/city")))
	_volume("Steps", float(value("audio/steps")) * 1.25)
	var res: Vector2i = RESOLUTIONS.get(String(value("video/resolution")), RESOLUTIONS["720p"])
	if get_window().content_scale_size != res:
		get_window().content_scale_size = res
	if DisplayServer.get_name() == "headless":
		return
	var edges: Viewport.MSAA = {"2x": Viewport.MSAA_2X, "4x": Viewport.MSAA_4X}.get(String(value("video/edges")), Viewport.MSAA_DISABLED)
	if get_viewport().msaa_3d != edges:
		get_viewport().msaa_3d = edges
	var sync := DisplayServer.VSYNC_ENABLED if bool(value("video/vsync")) else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != sync:
		DisplayServer.window_set_vsync_mode(sync)
	var want := Window.MODE_FULLSCREEN if bool(value("video/fullscreen")) else Window.MODE_WINDOWED
	if get_window().mode != want:
		get_window().mode = want


func _volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)
