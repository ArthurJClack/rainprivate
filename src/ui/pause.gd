extends Control
## Esc: messages, how things work, and the way out. The world goes on meanwhile, it belongs to everyone in it.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Hints := preload("res://src/ui/hints.gd")
const Options := preload("res://src/ui/options.gd")
const Notices := preload("res://src/ui/notices.gd")
const StoryHud := preload("res://src/ui/story_hud.gd")
const Cost := preload("res://src/core/cost.gd")
const ROW := 32.0
const MOST := 13                   # rows at once; longer pages scroll

signal skip()
signal leave()

var hints: Hints
var notices: Notices               # what the symbols at the top stood for
var story: StoryHud
var messages: Array = []           # [who, text]
var skips := false                 # still in the first hour
var page := "main"
var pick := 0
var _asks := ""                    # the action that waits for its new key


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open() -> void:
	visible = true
	_go("main")


func shut() -> void:
	visible = false


func _go(p: String, at: int = 0) -> void:
	page = p
	pick = at
	queue_redraw()


## [[id, text], ...]
func rows() -> Array:
	var out: Array = []
	match page:
		"main":
			out = [["on", "GO ON"], ["messages", "MESSAGES (%d)" % messages.size()], ["lately", "LATELY"], ["how", "HOW DOES THIS WORK"], ["options", "OPTIONS"]]
			if skips:
				out.append(["skip", "SKIP THE BEGINNING"])
			out.append(["leave", "LEAVE TO THE MENU"])
		"how":
			for p: String in hints.met():
				out.append([p, String(Hints.pages[p].title)])
			out.append(["back", "BACK"])
		"sure":
			out = [["yes", "YES, STRAIGHT TO THE ROOM"], ["back", "NO"]]
		_:
			out = Options.rows(page) if page == "options" or Options.has(page) else [["back", "BACK"]]
	return out


func choose() -> void:
	var id := String(rows()[pick][0])
	if id.contains("/"):
		Options.change(id, 1)
		return
	if id.begins_with("key:"):
		_asks = id
		return
	match id:
		"key_reset": Options.reset_keys()
		"on": shut()
		"messages", "lately", "how": _go(id)
		"skip": _go("sure", 1)
		"yes":
			shut()
			skip.emit()
		"leave":
			shut()
			leave.emit()
		"back": back()
		_: _go(id)


func back() -> void:
	if page == "main":
		shut()
	elif Hints.pages.has(page):
		_go("how", maxi(hints.met().find(page), 0))
	elif Options.has(page):
		_go("options", maxi(Options.PAGES.map(func(p: Array) -> String: return p[0]).find(page), 0))
	else:
		_go("main", {"messages": 1, "lately": 2, "how": 3, "options": 4, "sure": 5}.get(page, 0))


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if _asks != "":
		if Options.take(_asks, e):
			_asks = ""
	elif e.is_action_pressed(&"ui_cancel"):
		back()
	elif e is InputEventJoypadButton and e.is_pressed() and (e as InputEventJoypadButton).button_index == JOY_BUTTON_START:
		shut()
	elif e.is_action_pressed(&"ui_right", true):
		Options.change(String(rows()[pick][0]), 1)
	elif e.is_action_pressed(&"ui_left", true):
		Options.change(String(rows()[pick][0]), -1)
	elif e.is_action_pressed(&"ui_down", true):
		pick = posmod(pick + 1, rows().size())
	elif e.is_action_pressed(&"ui_up", true):
		pick = posmod(pick - 1, rows().size())
	elif e.is_action_pressed(&"ui_accept"):
		choose()
	elif e is InputEventMouseMotion and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or e is InputEventMouseButton and e.is_pressed():
		var i := floori(((e as InputEventMouse).position.y - _top() + 8 * _k()) / (ROW * _k())) + _first()
		if i >= 0 and i < rows().size():
			pick = i
			if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				choose()
	else:
		return
	get_viewport().set_input_as_handled()
	queue_redraw()


## The row on top.
func _first() -> int:
	return clampi(pick - MOST / 2, 0, maxi(rows().size() - MOST, 0))


func _k() -> float:
	return size.y / 720.0


func _text() -> Array:
	if page == "main" and story.goal != "" and skips:
		return [["", story.goal]]
	if page == "lately":
		return notices.lately.map(func(t: String) -> Array: return ["", t]) if not notices.lately.is_empty() else [["", "Nothing yet."]]
	if page == "messages":
		var out: Array = []
		for m: Array in messages:
			out.append([m[0], m[1]])
		return out if not out.is_empty() else [["", "Nothing yet."]]
	if page == "how" and hints.met().is_empty():
		return [["", "Nothing yet. A page turns up here for everything you try."]]
	if page == "sure":
		return [["", "You wake up in the room on Front Street with the city open to you."]]
	if Hints.pages.has(page):
		var out: Array = []
		for l: String in hints.lines(page) + (Hints.pages[page].lines as Array).map(Hints.spell):
			out.append(["", l])
		return out
	return []


func _wrapped() -> Array:
	var out: Array = []
	for t: Array in _text():
		if String(t[0]) != "":
			out.append([String(t[0]), true])
		for l in VFont.wrap(String(t[1]), 13 * _k(), minf(size.x * 0.62, 760 * _k())):
			out.append([l, false])
		out.append(["", false])
	return out


func _top() -> float:
	return (190.0 + _wrapped().size() * 21.0) * _k()


func _draw() -> void:
	var t0 := Cost.begin()
	var k := _k()
	var x := 96.0 * k
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.025, 0.028, 0.80))
	var title := "RAINSHADOW"
	if page == "messages":
		title = "MESSAGES"
	elif page == "lately":
		title = "LATELY"
	elif page in ["how", "sure"]:
		title = "HOW DOES THIS WORK" if page == "how" else "SKIP THE BEGINNING"
	elif page == "options" or Options.has(page):
		title = Options.title(page)
	elif Hints.pages.has(page):
		title = String(Hints.pages[page].title)
	VFont.draw(self, Vector2(x, 110 * k), title, 30 * k, Look.INK, 3 * k, 3 * k)
	var y := 180.0 * k
	for l: Array in _wrapped():
		VFont.draw(self, Vector2(x, y), String(l[0]), 13 * k, Look.GO if bool(l[1]) else Look.INK, 1.5 * k)
		y += 21.0 * k
	var list := rows()
	for i in range(_first(), mini(_first() + MOST, list.size())):
		var hot := i == pick
		var at := _top() + (i - _first()) * ROW * k
		VFont.draw(self, Vector2(x + (12 * k if hot else 0.0), at), String(list[i][1]), 17 * k, Look.GO if hot else Look.INK, 2 * k)
		var id := String(list[i][0])
		if id.contains("/") or id.begins_with("key:"):
			VFont.draw(self, Vector2(x + 380 * k, at), Options.value_text(id) if _asks != id else "PRESS A KEY", 17 * k, Look.GO if hot else Color(Look.INK, 0.65), 2 * k)
	VFont.draw(self, Vector2(x, size.y - 48 * k), Options.hint(String(list[pick][0])), 10 * k, Color(Look.INK, 0.6), 1.2 * k)
	if page == "main":
		VFont.draw(self, Vector2(x, size.y - 48 * k), "THE CITY GOES ON WHILE YOU ARE IN HERE.", 10 * k, Color(Look.INK, 0.6), 1.2 * k)
	Cost.end(&"menu", t0)
