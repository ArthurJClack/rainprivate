extends Control
## The main menu: what there is to do, over a rainy harbor. Only redraws when something changes.

const Rows := preload("res://src/ui/menu_rows.gd")
const Look := preload("res://src/ui/look.gd")
const Options := preload("res://src/ui/options.gd")
const Cost := preload("res://src/core/cost.gd")
const Baker := preload("res://src/bake/baker.gd")
const BuildCheck := preload("res://src/ui/build_check.gd")
const Server := preload("res://src/server/server.gd")
const Intro := preload("res://src/story/intro.gd")
const DIM := Color(0.80, 0.85, 0.86, 0.62)
const X := 0.075                   # of the width
const ROW := 34.0
const MOST := 13                   # rows at once

const MAIN := [["halloway", "PORT HALLOWAY"], ["skerrow", "SKERROW ISLAND"], ["test", "TEST CITY"], ["multi", "MULTIPLAYER"], ["options", "OPTIONS"], ["quit", "QUIT"]]
const MULTI := [["host_port", "HOST PORT HALLOWAY"], ["host", "HOST SKERROW"], ["host_test", "HOST TEST CITY"], ["net/address", "JOIN"], ["net/password", "PASSWORD"], ["net/character", "CHARACTER"], ["back", "BACK"]]
const TYPED := ["net/address", "net/password"]
const HINTS := {
	"halloway": "The whole city, on foot or at the wheel. The keys are under Options.",
	"host_port": "The city with up to 8 players. Friends on your network join with your address. Over the internet, port 27490 has to be open.",
	"host": "The test island with up to 8 players, on port 27490.",
	"host_test": "The streaming test city with up to 8 players, on port 27490.",
	"net/address": "Type the address of a friend's game or of a server, then Enter.",
	"net/password": "Type it if the server wants one.",
	"net/character": "On a server you have room for two people. Each stays where you left them.",
	"skerrow": "Fly over the test island. The first time it gets built from its map data, which takes a moment.",
	"test": "Fly over the streaming test city. Placeholder blocks, not the real map."}

var page := &"main"
var pick := 0
var _back: ColorRect
var _baker: Baker = null           # while a map is being built
var _thread: Thread = null
var _error := ""
var _asks := ""                    # the action that waits for its new key
var _held := ""                    # the slider the mouse has hold of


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
	return {&"main": MAIN, &"multi": MULTI}[page] if page in [&"main", &"multi"] else Options.rows(page)


func open(p: StringName) -> void:
	page = p
	pick = 0
	queue_redraw()


func back() -> void:
	var at := Options.PAGES.map(func(p: Array) -> StringName: return StringName(String(p[0]))).find(page)
	open(&"options" if at >= 0 else &"main")
	pick = maxi(at, 0)


func _k() -> float:
	return size.y / 720.0          # the 480p setting shrinks everything with the picture


func _row_y(i: int) -> float:
	return (338.0 + (i - _first()) * _gap()) * _k()


## Long pages stand closer together, and past that they scroll.
func _gap() -> float:
	return minf(ROW, 296.0 / mini(rows().size(), MOST))


## The row on top.
func _first() -> int:
	return clampi(pick - MOST / 2, 0, maxi(rows().size() - MOST, 0))


## Where the values stand.
func _values() -> float:
	return size.x * X + (200.0 if page == &"multi" else 330.0) * _k()


func _draw() -> void:
	var t0 := Cost.begin()
	var k := _k()
	var x := size.x * X
	Look.put(self, "RAINSHADOW", Vector2(x - 4 * k, 142 * k), 78 * k, Look.INK, 0.10)
	draw_rect(Rect2(x, 238 * k, 44 * k, 3 * k), Look.GO)
	Look.put(self, "STATE OF CASCARA", Vector2(x + 58 * k, 233 * k), 13 * k, DIM, 0.34)
	var r := rows()
	var cap := minf(16.0, _gap() * 0.52) * k
	for i in range(_first(), mini(_first() + MOST, r.size())):
		var id := String((r[i] as Array)[0])
		var hot := i == pick
		var y := _row_y(i)
		if hot:
			var wide := (_values() - x + (Rows.WIDE + 90.0) * k) if id.contains("/") or id.begins_with("key:") else 330.0 * k
			Rows.bar(self, Rect2(x - 16 * k, y + cap * 0.5 - _gap() * 0.5 * k, wide, _gap() * k), k)
		Look.put(self, Look.words(String((r[i] as Array)[1])), Vector2(x, y), cap, Look.GO if hot else Look.INK)
		if id.contains("/") or id.begins_with("key:"):
			Rows.value(self, id, Vector2(_values(), y), cap, hot, k, _asks == id)
	if r.size() > MOST:                # how far down the page one is
		var tall := MOST * _gap() * k
		var top := _row_y(_first()) - 8 * k
		draw_rect(Rect2(x - 24 * k, top, 2 * k, tall), Color(1, 1, 1, 0.10))
		draw_rect(Rect2(x - 24 * k, top + tall * _first() / r.size(), 2 * k, tall * MOST / r.size()), Color(1, 1, 1, 0.45))
	if _baker != null or _error != "":
		var line := _error if _baker == null else Look.words(String(_baker.stage))
		Look.put(self, line, Vector2(x, 282 * k), 13 * k, Look.GO)
		if _baker != null:
			draw_rect(Rect2(x, 304 * k, 330 * k, 4 * k), Color(1, 1, 1, 0.16))
			draw_rect(Rect2(x, 304 * k, 330 * k * _baker.progress, 4 * k), Look.GO)
	var hint := String(HINTS.get(String((r[pick] as Array)[0]), Options.hint(String((r[pick] as Array)[0]))))
	Look.put(self, hint, Vector2(x, size.y - 72 * k), 12 * k, Color(Look.INK, 0.85))
	Look.put(self, "%s     F3 Stats     F11 Fullscreen" % version_text(), Vector2(x, size.y - 40 * k), 10 * k, DIM)
	Cost.end(&"menu", t0)


## The release workflow fills in the build number, so a copy run from the project has none.
static func version_text() -> String:
	var build := int(ProjectSettings.get_setting("application/config/build", 0))
	return "Version %s%s" % [String(ProjectSettings.get_setting("application/config/version")), ", build %d" % build if build > 0 else ""]


static func value_text(key: String) -> String:
	return Options.value_text(key)


func _input(e: InputEvent) -> void:
	if _asks != "" and Options.take(_asks, e):
		_asks = ""
		queue_redraw()
	elif _asks == "":
		return
	get_viewport().set_input_as_handled()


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
		back()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse and _baker == null:
		var i := floori(((e as InputEventMouse).position.y - _row_y(_first()) + 8 * _k()) / (_gap() * _k())) + _first()
		if _held == "" and (i < 0 or i >= rows().size()) or (e as InputEventMouse).position.x > size.x * 0.55:
			return
		if i != pick and _held == "":
			pick = i
			queue_redraw()
		var id := String((rows()[pick] as Array)[0])
		if e is InputEventMouseButton and not e.is_pressed():
			_held = ""
		elif _held == id and Rows.slide(id, (e as InputEventMouse).position.x, _values(), _k()):
			queue_redraw()
		elif e is InputEventMouseButton and e.is_pressed() and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and Rows.slide(id, (e as InputEventMouse).position.x, _values(), _k()):
			_held = id
			queue_redraw()
		elif e is InputEventMouseButton and e.is_pressed() and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			choose()


func _move(by: int) -> void:
	pick = posmod(pick + by, rows().size())
	queue_redraw()


## Left / right on an option.
func change(by: int) -> void:
	var key := String((rows()[pick] as Array)[0])
	if not key.contains("/"):
		return
	Options.change(key, by)
	queue_redraw()


func choose() -> void:
	var id := String((rows()[pick] as Array)[0])
	if id.begins_with("key:"):
		_asks = id
		queue_redraw()
		return
	match id:
		"picture", "sound", "controls", "keys", "play": open(StringName(id))
		"key_reset":
			Options.reset_keys()
			queue_redraw()
		"halloway": fly_map("halloway", false, true)
		"host_port": fly_map("halloway", true, true)
		"test": fly_map("")
		"skerrow": fly_map("skerrow")
		"options": open(&"options")
		"multi": open(&"multi")
		"host": fly_map("skerrow", true)
		"host_test": fly_map("", true)
		"net/address", "net/password": _join()
		"back": back()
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
	_error = "The map didn't build: %s" % error_string(err)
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
	_error = "Connecting"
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
		return "The world is restarting. You go back in by yourself, Esc stops that."
	if why.begins_with("QUEUE") or Game.line > 0:
		return "The world is full. You are number %d in line, Esc gets you out of it." % maxi(Game.line, int(why))
	if why.begins_with("PASSWORD"):
		return "This world wants a password. Type it below."
	return Look.words(why)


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
