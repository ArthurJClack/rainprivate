extends Control
## What comes over the police radio, as subtitles at the bottom: who, and what they say. Two at a time.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const MOST := 2

var beside := 0.0                  # px from the left that other panels take
var lines: Array = []              # [who, text, s left]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func hear(who: String, text: String) -> void:
	lines.append([who, text, 2.4 + text.length() * 0.055])
	if lines.size() > MOST:
		lines.pop_front()
	queue_redraw()


func _process(delta: float) -> void:
	for i in range(lines.size() - 1, -1, -1):
		lines[i][2] = float(lines[i][2]) - delta
		if float(lines[i][2]) <= 0.0:
			lines.remove_at(i)
			queue_redraw()


func _draw() -> void:
	if lines.is_empty():
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var h := 11.0 * k
	var most := minf(size.x * 0.44, 620.0 * k)
	var y := size.y - 84.0 * k
	if (size.x - most) * 0.5 < beside:      # as wide as this it would lie on the cargo
		y = size.y - 134.0 * k
	for i in range(lines.size() - 1, -1, -1):
		var who := String(lines[i][0]) + ":"
		var from := VFont.width(who + " ", h)
		var text := VFont.wrap(String(lines[i][1]), h, most - from)
		var wide := 0.0
		for t in text:
			wide = maxf(wide, from + VFont.width(t, h))
		var tall := text.size() * 17.0 * k
		y -= tall
		var x := (size.x - wide) * 0.5
		draw_rect(Rect2(x - 9 * k, y - 5 * k, wide + 18 * k, tall + 4 * k), Look.DARK)
		VFont.draw(self, Vector2(x, y), who, h, Look.BLUE, 1.5 * k)
		for n in text.size():
			VFont.draw(self, Vector2(x + from, y + n * 17.0 * k), text[n], h, Look.INK, 1.5 * k)
		y -= 9 * k
	Cost.end(&"hud", t0)
