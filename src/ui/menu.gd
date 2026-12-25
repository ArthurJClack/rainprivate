extends Control
## The main menu: the stroke font over a rainy harbor. Only redraws when something changes.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Hud := preload("res://src/ui/hud.gd")
const Cost := preload("res://src/core/cost.gd")
const Baker := preload("res://src/bake/baker.gd")
const BuildCheck := preload("res://src/ui/build_check.gd")
const Server := preload("res://src/server/server.gd")
const Intro := preload("res://src/story/intro.gd")
const INK := Color(0.86, 0.90, 0.90)
const DIM := Color(0.52, 0.59, 0.61)
const HOT := Color(1.0, 0.70, 0.34)
const X := 0.075                   # of the width
const ROW := 34.0

const MAIN := [["halloway", "PORT HALLOWAY"], ["skerrow", "SKERROW ISLAND"], ["test", "TEST CITY"], ["multi", "MULTIPLAYER"], ["options", "OPTIONS"], ["quit", "QUIT"]]
const OPTIONS := [["video/resolution", "RESOLUTION"], ["video/textures", "TEXTURES"], ["video/ps2_filter", "PS2 LOOK"], ["video/fullscreen", "FULLSCREEN"],
	["audio/master", "VOLUME"], ["audio/music", "MUSIC"], ["audio/sfx", "EFFECTS"], ["driving/handling", "HANDLING"], ["driving/auto_clutch", "AUTO CLUTCH"], ["driving/rumble", "RUMBLE"], ["hud/show", "HUD"], ["hud/size", "TEXT SIZE"], ["hud/north_up", "MAP NORTH UP"], ["hud/cams", "CAMERA PICTURES"], ["hud/radio_words", "RADIO IN WORDS"], ["back", "BACK"]]
const MULTI := [["host_port", "HOST PORT HALLOWAY"], ["host", "HOST SKERROW"], ["host_test", "HOST TEST CITY"], ["net/address", "JOIN"], ["net/password", "PASSWORD"], ["net/character", "CHARACTER"], ["back", "BACK"]]
const TYPED := ["net/address", "net/password"]
const HINTS := {
	"hud/show": "EVERYTHING SHOWS UP WHEN IT MATTERS AND GOES AGAIN. LESS: NO MAP, CARGO OR RADIO. NONE: NOTHING. U CHANGES IT IN THE GAME.",
	"hud/size": "HOW BIG THE TEXT, THE MAP AND THE PROMPTS ARE DRAWN.",
	"hud/radio_words": "ON: WHAT THE POLICE SAY ON THE RADIO IS WRITTEN OUT, NOT ONLY A SYMBOL.",
	"hud/north_up": "OFF: THE WAY YOU LOOK IS UP ON THE SMALL MAP.",
	"hud/cams": "A SMALL PICTURE FROM EVERY CAMERA THAT SEES YOU.",
	"driving/handling": "ARCADE HELPS YOU CATCH A SLIDE. SIM LEAVES IT TO YOU. THE GEARBOX IS THE CAR'S OWN EITHER WAY.",
	"driving/auto_clutch": "WORKS THE PEDAL IN CARS WITH A STICK SHIFT. PICKING GEARS STAYS YOURS: E UP, Q DOWN.",
	"driving/rumble": "TIRES, BUMPS AND GEARS THROUGH THE CONTROLLER WHILE YOU DRIVE.",
	"halloway": "THE WHOLE CITY, ON FOOT OR BY CAR. WASD, SHIFT, SPACE OVER THINGS, C, Q COVER, E USE, F CARS, V FIRST PERSON, MOUSE SHOOTS, R RELOAD, 1-5 OR TAB GUNS, G DROP, 7-0 GESTURES, N NIGHT, M MAP, U HUD.",
	"host_port": "THE WATERFRONT WITH UP TO 8 PLAYERS. PORT 27490, AS BELOW.",
	"host": "UP TO 8 PLAYERS. OTHERS ON YOUR NETWORK JOIN WITH YOUR ADDRESS. OVER THE INTERNET, PORT 27490 HAS TO BE OPEN.",
	"net/address": "TYPE THE ADDRESS OF A FRIEND'S GAME OR OF A SERVER, THEN ENTER.",
	"net/password": "TYPE IT IF THE SERVER WANTS ONE.",
	"net/character": "ON A SERVER YOU HAVE ROOM FOR TWO PEOPLE. EACH STAYS WHERE YOU LEFT THEM.",
	"skerrow": "FLY OVER THE TEST ISLAND. THE FIRST TIME, IT GETS BUILT FROM ITS MAP DATA, WHICH TAKES A MOMENT.",
	"test": "FLY OVER THE STREAMING TEST CITY. PLACEHOLDER BLOCKS, NOT THE REAL MAP."}

var page := &"main"
var pick := 0
var _back: ColorRect
var _baker: Baker = null           # while a map is being built
var _thread: Thread = null
var _error := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_back = ColorRect.new()
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/menu_rain.gdshader")
	_back.material = m
	add_child(_back)
	resized.connect(_fit)
	Net.ended.connect(_net_said)
	_error = words(Net.last_error) if Net.last_error != "" else ""
	Net.last_error = ""
	_fit()
	if Server.wanted():
		get_tree().change_scene_to_file.call_deferred("res://scenes/server.tscn")
		return
	if BuildCheck.wanted() and not get_tree().root.has_node("BuildCheck"):
		var c := BuildCheck.new()
		c.name = "BuildCheck"
		get_tree().root.add_child.call_deferred(c)
		fly_map.call_deferred(BuildCheck.MAP, false, true)


func _fit() -> void:
	(_back.material as ShaderMaterial).set_shader_parameter("size", size)
	queue_redraw()


func rows() -> Array:
	return {&"main": MAIN, &"multi": MULTI, &"options": OPTIONS}[page]


func open(p: StringName) -> void:
	page = p
	pick = 0
	queue_redraw()


func _k() -> float:
	return size.y / 720.0          # the 480p setting shrinks everything with the picture


func _row_y(i: int) -> float:
	return (330.0 + i * _gap()) * _k()


## Long pages stand closer together.
func _gap() -> float:
	return minf(ROW, 312.0 / rows().size())


func _draw() -> void:
	var t0 := Cost.begin()
	var k := _k()
	var x := size.x * X
	VFont.draw(self, Vector2(x, 150 * k), "RAINSHADOW", 72 * k, INK, maxf(1.0, 5 * k), 8 * k)
	VFont.draw(self, Vector2(x, 246 * k), "STATE OF CASCARA", 14 * k, DIM, 1.0, 6 * k)
	var r := rows()
	for i in r.size():
		var row: Array = r[i]
		var hot := i == pick
		VFont.draw(self, Vector2(x + (14 * k if hot else 0.0), _row_y(i)), String(row[1]), 18 * k, HOT if hot else INK, maxf(1.0, 2 * k))
		if String(row[0]).contains("/"):
			VFont.draw(self, Vector2(x + 260 * k, _row_y(i)), value_text(String(row[0])), 18 * k, HOT if hot else DIM, maxf(1.0, 2 * k))
	if _baker != null or _error != "":
		var line := _error if _baker == null else "%s  %d%%" % [_baker.stage, roundi(_baker.progress * 100.0)]
		VFont.draw(self, Vector2(x, 292 * k), line, 12 * k, HOT)
	var hint := String(HINTS.get(String((r[pick] as Array)[0]), ""))
	VFont.draw(self, Vector2(x, size.y - 62 * k), hint, 10 * k, DIM)
	VFont.draw(self, Vector2(x, size.y - 38 * k), "%s   F3 STATS   F11 FULLSCREEN" % version_text(), 10 * k, DIM)
	Cost.end(&"menu", t0)


## The release workflow fills in the build number, so a copy run from the project has none.
static func version_text() -> String:
	var build := int(ProjectSettings.get_setting("application/config/build", 0))
	return "V%s%s" % [String(ProjectSettings.get_setting("application/config/version")), " BUILD %d" % build if build > 0 else ""]


static func value_text(key: String) -> String:
	var v: Variant = Settings.value(key)
	if v is bool:
		return "ON" if v else "OFF"
	if key == "net/character":
		return str(int(v))
	if v is float:
		return "%d%%" % roundi(float(v) * 100.0)
	return String(v).to_upper()


func _unhandled_input(e: InputEvent) -> void:
	if _baker != null:
		return
	if Game.back_to != "" and e.is_action_pressed(&"ui_cancel"):
		Game.stop_waiting()
		_error = ""
		queue_redraw()
		return
	if String((rows()[pick] as Array)[0]) in TYPED and _type(e):
		return
	if e.is_action_pressed(&"ui_down", true):
		_move(1)
	elif e.is_action_pressed(&"ui_up", true):
		_move(-1)
	elif e.is_action_pressed(&"ui_right", true):
		change(1)
	elif e.is_action_pressed(&"ui_left", true):
		change(-1)
	elif e.is_action_pressed(&"ui_accept"):
		choose()
	elif e.is_action_pressed(&"ui_cancel") and page != &"main":
		open(&"main")


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse and _baker == null:
		var i := floori(((e as InputEventMouse).position.y - _row_y(0) + 8 * _k()) / (_gap() * _k()))
		if i < 0 or i >= rows().size() or (e as InputEventMouse).position.x > size.x * 0.55:
			return
		if i != pick:
			pick = i
			queue_redraw()
		if e is InputEventMouseButton and e.is_pressed() and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			choose()


func _move(by: int) -> void:
	pick = posmod(pick + by, rows().size())
	queue_redraw()


## Left / right on an option.
func change(by: int) -> void:
	var key := String((rows()[pick] as Array)[0])
	if not key.contains("/"):
		return
	var v: Variant = Settings.value(key)
	if v is bool:
		Settings.put(key, not bool(v))
	elif key == "hud/size":
		Settings.put(key, clampf(snappedf(float(v) + by * 0.1, 0.1), Look.LEAST, Look.MOST))
	elif key == "hud/show":
		Settings.put(key, Hud.SHOW[posmod(Hud.SHOW.find(String(v)) + by, Hud.SHOW.size())])
	elif key == "net/character":
		Settings.put(key, 3.0 - float(v))
	elif v is float:
		Settings.put(key, clampf(snappedf(float(v) + by * 0.1, 0.1), 0.0, 1.0))
	elif key == "video/textures":
		Settings.put(key, "low" if String(v) == "high" else "high")
	elif key == "driving/handling":
		Settings.put(key, "sim" if String(v) == "arcade" else "arcade")
	elif key == "video/resolution":
		var names: Array = Settings.RESOLUTIONS.keys()
		Settings.put(key, names[posmod(names.find(String(v)) + by, names.size())])
	queue_redraw()


func choose() -> void:
	match String((rows()[pick] as Array)[0]):
		"halloway": fly_map("halloway", false, true)
		"host_port": fly_map("halloway", true, true)
		"test": fly_map("")
		"skerrow": fly_map("skerrow")
		"options": open(&"options")
		"multi": open(&"multi")
		"host": fly_map("skerrow", true)
		"host_test": fly_map("", true)
		"net/address", "net/password": _join()
		"back": open(&"main")
		"quit": _quit()
		_: change(1)


## Builds the map first if it isn't there or its data changed.
func fly_map(map: String, share: bool = false, on_foot: bool = false) -> void:
	if Baker.up_to_date(map) or await _build(map):
		_open(map, share, on_foot)


func _build(map: String) -> bool:
	_error = ""
	_baker = Baker.new()
	_thread = Thread.new()
	_thread.start(_baker.run.bind(map))
	while _thread.is_alive():
		queue_redraw()
		await get_tree().process_frame
	var err := int(_thread.wait_to_finish())
	_thread = null
	_baker = null
	if err == OK and Baker.up_to_date(map):
		return true
	_error = "THE MAP DIDN'T BUILD: %s" % error_string(err)
	queue_redraw()
	return false


func _open(map: String, share: bool, on_foot: bool) -> void:
	if on_foot:
		Intro.on = true
		Game.to_play(map)
	else:
		Game.to_fly(map)
	if share and Game.host() != OK:
		Game.to_menu()


func _join() -> void:
	_error = "CONNECTING"
	queue_redraw()
	if Game.join(String(Settings.value("net/address"))) != OK:
		_net_said(Net.last_error)


func _net_said(why: String) -> void:
	_error = words(why)
	Net.last_error = ""
	queue_redraw()


## Why the line went, or what we are waiting for.
static func words(why: String) -> String:
	if why.begins_with("RESTART") or Game.back_to != "" and Game.line == 0:
		return "THE WORLD IS RESTARTING. YOU GO BACK IN BY YOURSELF, ESC STOPS THAT"
	if why.begins_with("QUEUE") or Game.line > 0:
		return "THE WORLD IS FULL. YOU ARE NUMBER %d IN LINE, ESC GETS OUT OF IT" % maxi(Game.line, int(why))
	if why.begins_with("PASSWORD"):
		return "THIS WORLD WANTS A PASSWORD. TYPE IT ABOVE"
	return why.to_upper()


## A host's map that isn't built here yet.
func _process(_delta: float) -> void:
	if Game.wanted == "" or _baker != null or not Net.active:
		return
	if await _build(Game.wanted) and Net.active:
		Game.enter_shared()


## Typing on the JOIN rows. True if the key was text.
func _type(e: InputEvent) -> bool:
	var k := e as InputEventKey
	if k == null or not k.is_pressed():
		return false
	var key := String((rows()[pick] as Array)[0])
	var s := String(Settings.value(key))
	if k.keycode == KEY_BACKSPACE:
		s = s.left(-1)
	elif key == "net/password" and k.unicode > 32 and k.unicode < 127 and s.length() < 40:
		s += char(k.unicode)
	elif key == "net/address" and k.unicode > 32 and (char(k.unicode).is_valid_int() or char(k.unicode).to_lower() in "abcdefghijklmnopqrstuvwxyz.:-") and s.length() < 60:
		s += char(k.unicode)
	else:
		return false
	Settings.put(key, s)
	queue_redraw()
	return true


## Closing the game mid-build has to wait for the thread.
func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


func _quit() -> void:
	Game.close_world()
	get_tree().quit()
