extends Control
## What just happened, as a symbol at the top in the middle, with a number where there is one. A line without a symbol
## (data/ui.json has none that fits) is shown in words. The words of all of them are in the pause menu, LATELY.

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const Symbols := preload("res://src/ui/symbols.gd")
const Cost := preload("res://src/core/cost.gd")
const STAYS := 2.6                 # s
const BIG := 4.0
const MOST := 3                    # at once, next to each other
const KEPT := 12                   # in the pause menu
const COLORS := {"plain": Look.INK, "good": Look.GO, "bad": Look.LOW}

var lately: Array = []             # words, the newest first
var _up: Array = []                # {icon, tone, label, big, left, show}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(text: String) -> void:
	if text == "":
		return
	var n := Symbols.notice(text)
	if n.is_empty():
		n = {"icon": "", "tone": "plain", "label": Look.words(text), "big": false}
	_add(n, text)


func event(what: String, sum: int) -> void:
	var n := Symbols.event(what, sum)
	if not n.is_empty():
		_add(n, n.text)


## Only into LATELY.
func remember(what: String, sum: int) -> void:
	var n := Symbols.event(what, sum)
	if not n.is_empty():
		_note(n.text)


func icon(name_: String, tone := "plain") -> void:
	_add({"icon": name_, "tone": tone, "label": "", "big": false}, "")


func shown() -> Array:
	return _up


func _add(n: Dictionary, text: String) -> void:
	_note(text)
	for o: Dictionary in _up:              # the same again: it only stays longer
		if o.icon == n.icon and n.icon != "":
			o.label = n.label
			o.tone = n.tone
			o.left = BIG if n.big else STAYS
			queue_redraw()
			return
	n.left = BIG if n.big else (STAYS if n.icon != "" else 2.0 + String(n.label).length() * 0.05)
	n.show = 0.0
	_up.append(n)
	if _up.size() > MOST:
		_up.pop_front()


func _note(text: String) -> void:
	if text != "" and (lately.is_empty() or lately[0] != text):
		lately.push_front(text)
		lately.resize(mini(lately.size(), KEPT))


func _process(delta: float) -> void:
	for i in range(_up.size() - 1, -1, -1):
		var n: Dictionary = _up[i]
		n.left = float(n.left) - delta
		var to := Look.fade(n.show, float(n.left) > 0.0, delta)
		if to != float(n.show):
			n.show = to
			queue_redraw()
		if to <= 0.0 and float(n.left) <= 0.0:
			_up.remove_at(i)
			queue_redraw()


func _draw() -> void:
	if _up.is_empty():
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var wide := 0.0
	for n: Dictionary in _up:
		wide += _wide(n, k) * float(n.show)
	var x := (size.x - wide) * 0.5
	for n: Dictionary in _up:
		var a := smoothstep(0.0, 1.0, float(n.show))
		var r := (27.0 if n.big else 18.0) * k
		var col := Color(COLORS[n.tone] as Color, a)
		var y := size.y * 0.13
		var w := _wide(n, k)
		var left := x + 9.0 * k
		if n.icon != "":
			Icons.ring(self, n.icon, Vector2(left + r, y), r * (1.35 - 0.35 * a), col, -1.0)
			left += r * 2.0 + 9.0 * k
		var h := (34.0 if n.big else 20.0) * k
		Look.write(self, n.label, Vector2(left, y + h * 0.35), h, Color(Look.INK if n.tone == "plain" else COLORS[n.tone], a))
		x += w * float(n.show)
	Cost.end(&"hud", t0)


func _wide(n: Dictionary, k: float) -> float:
	var w := 18.0 * k + ((54.0 if n.big else 36.0) * k if n.icon != "" else 0.0)
	return w + (Look.wide(n.label, (34.0 if n.big else 20.0) * k) + 9.0 * k if n.label != "" else 0.0)
