extends Control
## One line of help at a time, when something is done for the first time: data/hints.json. What someone is doing comes in as a
## set of names (watch), and a hint starts when its name shows up, never because time went by. Each is shown a few times at
## most and not again once the buttons in it were used. How often is this player's own business: user://hints.cfg.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const Controls := preload("res://src/view/controls.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/hints.json"
const PATH := "user://hints.cfg"
const LEAST := 2.5                 # s a line stays, whatever happens
const MOST := 3                    # times, whatever the table says
const REST := 1.0                  # s between two

signal shown(what: String)

static var hints: Dictionary = {}
static var pages: Dictionary = {}

var now := ""                      # the one on screen
var counts: Dictionary = {}        # name -> times shown
var known: Dictionary = {}         # name -> true: they used it
var sony := false
var _file := ConfigFile.new()
var _keeps := true
var _was: Dictionary = {}
var _queue: Array[String] = []
var _t := 0.0
var _long := 0.0
var _show := 0.0
var _quiet := 0.0


static func prepare() -> void:
	if hints.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		hints = d.hints
		pages = d.pages


func _ready() -> void:
	prepare()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keeps = not Settings.is_test_run()
	if _keeps and _file.load(PATH) == OK:
		for h: String in hints:
			counts[h] = int(_file.get_value("shown", h, 0))
			if bool(_file.get_value("known", h, false)):
				known[h] = true


## Pages whose hints came up, in the table's order.
func met() -> Array:
	var out: Array = []
	for p: String in pages:
		for h: String in hints:
			if String(hints[h].page) == p and int(counts.get(h, 0)) > 0:
				out.append(p)
				break
	return out


static func _may(what: String, times: int) -> bool:
	return times < mini(int(hints[what].most), MOST)


## Every frame. doing: names of what is going on right now.
func watch(delta: float, doing: Dictionary) -> void:
	for what: String in doing:
		if not _was.has(what) and hints.has(what) and what != now and not _queue.has(what) and not known.has(what) and _may(what, int(counts.get(what, 0))):
			_queue.append(what)
	_was = doing.duplicate()
	_t += delta
	_quiet -= delta
	if now != "":
		var used := false
		for a: String in hints[now].done:
			used = used or Controls.hit(a)
		if used and _t > 0.4 and not known.has(now):
			known[now] = true
			_write()
			_long = minf(_long, maxf(_t + 0.6, LEAST * 0.6))
		if _t > _long or _t > LEAST and not doing.has(now):
			now = ""
			_quiet = REST
	elif _quiet <= 0.0:
		while not _queue.is_empty():
			var next: String = _queue.pop_front()
			if doing.has(next):            # no longer true: another time
				_begin(next)
				break
	var to := 1.0 if now != "" else 0.0
	if _show != to:
		_show = move_toward(_show, to, delta / 0.2)
		queue_redraw()


var _text := ""


func _begin(what: String) -> void:
	now = what
	_text = String(hints[what].text)
	counts[what] = int(counts.get(what, 0)) + 1
	_t = 0.0
	_long = 4.0 + _text.length() * 0.05
	_write()
	shown.emit(what)
	queue_redraw()


func _write() -> void:
	if not _keeps:
		return
	for h: String in counts:
		_file.set_value("shown", h, counts[h])
	for h: String in known:
		_file.set_value("known", h, true)
	_file.save(PATH)


## The line cut into words and buttons: [[text, is it a button], ...].
static func parts(text: String, pad: bool, p_sony: bool) -> Array:
	var out: Array = []
	for bit in text.split("{"):
		var cut := bit.split("}", true, 1)
		if cut.size() == 2:
			var c := Prompts.cap(cut[0], pad, p_sony)
			out.append([c if c != "" else Prompts.cap(cut[0], false), true])
			if cut[1] != "":
				out.append([cut[1], false])
		elif bit != "":
			out.append([bit, false])
	return out


func _draw() -> void:
	if _show <= 0.0 or _text == "":
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var h := 12.0 * k
	var list := parts(_text, Controls.pad, sony)
	var wide := 0.0
	for p: Array in list:
		wide += _wide(p, h, k)
	var room := size.x * 0.86
	if wide > room:                    # a long one on a small screen
		h *= room / wide
		k *= room / wide
		wide = room
	var at := Vector2((size.x - wide) * 0.5, size.y * 0.135)
	draw_rect(Rect2(at - Vector2(12, 9) * k, Vector2(wide + 24 * k, 30 * k)), Color(Look.DARK, 0.72 * _show))
	draw_rect(Rect2(at - Vector2(12, 9) * k, Vector2(3 * k, 30 * k)), Color(Look.GO, _show))
	for p: Array in list:
		if bool(p[1]):
			var w := _wide(p, h, k) - 6 * k
			draw_rect(Rect2(at.x, at.y - 4 * k, w, 20 * k), Color(Look.INK, _show))
			var t := String(p[0])
			var word := t.to_upper() if t.length() > 1 else t
			VFont.draw(self, at + Vector2((w - VFont.width(word, h * 0.8)) * 0.5, 1.5 * k), word, h * 0.8, Color(0.05, 0.07, 0.08, _show), maxf(1.0, 1.5 * k))
		else:
			VFont.draw(self, at + Vector2(0, 0), String(p[0]).strip_edges(true, false) if at.x < 0 else String(p[0]), h, Color(Look.INK, _show), 1.5 * k)
		at.x += _wide(p, h, k)
	Cost.end(&"hud", t0)


static func _wide(p: Array, h: float, k: float) -> float:
	return maxf(VFont.width(String(p[0]).to_upper(), h * 0.8) + 12 * k, 20 * k) + 6 * k if bool(p[1]) else VFont.width(String(p[0]), h) + 4 * k
