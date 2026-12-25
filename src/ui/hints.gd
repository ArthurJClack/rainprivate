extends Node
## Help when something is done for the first time: data/hints.json. What someone is doing comes in as a set of names (watch),
## and a hint starts when its name shows up, never because time went by. On screen it is only buttons, next to the other
## prompts (prompts.gd `help`), and maybe a symbol (`symbol`); the whole text stands on its page in the pause menu. Each is
## shown a few times at most and not again once the buttons in it were used. How often is this player's own: user://hints.cfg.

const Prompts := preload("res://src/ui/prompts.gd")
const Controls := preload("res://src/view/controls.gd")
const TABLE := "res://data/hints.json"
const PATH := "user://hints.cfg"
const LEAST := 2.5                 # s a line stays, whatever happens
const MOST := 3                    # times, whatever the table says
const REST := 1.0                  # s between two

signal shown(what: String)
signal symbol(icon: String)

static var hints: Dictionary = {}
static var pages: Dictionary = {}

var now := ""                      # the one on screen
var counts: Dictionary = {}        # name -> times shown
var known: Dictionary = {}         # name -> true: they used it
var _file := ConfigFile.new()
var _keeps := true
var _was: Dictionary = {}
var _queue: Array[String] = []
var _t := 0.0
var _long := 0.0
var _quiet := 0.0


static func prepare() -> void:
	if hints.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		hints = d.hints
		pages = d.pages


func _ready() -> void:
	prepare()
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


## The buttons on screen for it: [[act, label], ...]
func rows() -> Array:
	return buttons(now) if now != "" else []


static func buttons(what: String) -> Array:
	var h: Dictionary = hints[what]
	if h.has("show"):
		return h.show
	# Out of the text: each button and what stands behind it, up to the next stop.
	var out: Array = []
	for bit in String(h.text).split("{").slice(1):
		var cut := bit.split("}", true, 1)
		var says := cut[1].strip_edges()
		for stop: String in [",", ".", ":", " AND "]:
			says = says.get_slice(stop, 0)
		says = " ".join(says.split(" ", false).slice(0, 3))
		if says != "":
			out.append([cut[0], says])
	return out


## The texts of a page's hints that have come up, with the buttons of now in them.
func lines(page: String) -> Array:
	var out: Array = []
	for h: String in hints:
		if String(hints[h].page) == page and int(counts.get(h, 0)) > 0:
			out.append(spell(String(hints[h].text)))
	return out


static func spell(text: String) -> String:
	var out := ""
	for bit in text.split("{"):
		var cut := bit.split("}", true, 1)
		if cut.size() == 2:
			var c := Prompts.cap(cut[0], Controls.pad)
			out += "[" + (c if c != "" else Prompts.cap(cut[0], false)).to_upper() + "]" + cut[1]
		else:
			out += bit
	return out


func _begin(what: String) -> void:
	now = what
	counts[what] = int(counts.get(what, 0)) + 1
	_t = 0.0
	_long = 4.5 + rows().size() * 1.2
	_write()
	shown.emit(what)
	if (hints[what] as Dictionary).has("icon"):
		symbol.emit(String(hints[what].icon))


func _write() -> void:
	if not _keeps:
		return
	for h: String in counts:
		_file.set_value("shown", h, counts[h])
	for h: String in known:
		_file.set_value("known", h, true)
	_file.save(PATH)
