extends Control
## How we are, top left: a symbol each with a ring as full as the thing is. Each is there while it matters and a moment
## after it changed; holding the wheel button (`peek`) shows them all.

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const Cost := preload("res://src/core/cost.gd")
const ORDER := ["health", "stamina", "breath", "load", "radio"]
const R := 15.0
const STEP := 38.0

var peek := false
var _items: Dictionary = {}        # name -> {icon, fill, col, must, left, show, on}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## fill: 0 .. 1, below 0: no ring. must: there for as long as this holds. on: false when there is no such thing now.
## s: how long it stays after a change.
func put(name_: String, icon: String, fill: float, col: Color, must: bool, on := true, s := Look.STAYS) -> void:
	fill = snappedf(fill, 0.01)
	if not _items.has(name_):
		if not on:
			return
		_items[name_] = {"icon": icon, "fill": fill, "col": col, "must": must, "left": s, "show": 0.0, "on": true}
		return
	var i: Dictionary = _items[name_]
	if on and (not i.on or i.icon != icon or i.col != col or absf(float(i.fill) - fill) > 0.005):
		i.left = s
		i.icon = icon
		i.fill = fill
		i.col = col
		queue_redraw()
	i.must = must
	i.on = on


## Is it on screen, or about to be?
func shows(name_: String) -> bool:
	return _items.has(name_) and bool(_items[name_].on) and (bool(_items[name_].must) or peek or float(_items[name_].left) > 0.0)


func _process(delta: float) -> void:
	for name_: String in _items:
		var i: Dictionary = _items[name_]
		var to := Look.fade(i.show, shows(name_), delta)
		i.left = maxf(float(i.left) - delta, 0.0)
		if to != float(i.show):
			i.show = to
			queue_redraw()


func _draw() -> void:
	var t0 := Cost.begin()
	var k := Look.k(self)
	var x := (Look.EDGE + R) * k
	for name_: String in ORDER:
		if not _items.has(name_) or float(_items[name_].show) <= 0.0:
			continue
		var i: Dictionary = _items[name_]
		var a := smoothstep(0.0, 1.0, float(i.show))
		Icons.ring(self, i.icon, Vector2(x, (Look.EDGE + R) * k), R * k, Color(i.col as Color, a), float(i.fill))
		x += STEP * k * a
	Cost.end(&"hud", t0)
