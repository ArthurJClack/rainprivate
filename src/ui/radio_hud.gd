extends Control
## What comes over the police radio. A symbol in status.gd says that they are talking; the words only with hud/radio_words on:
## who, and what they say, two at a time.

const Look := preload("res://src/ui/look.gd")
const Status := preload("res://src/ui/status.gd")
const Subtitle := preload("res://src/ui/subtitle.gd")
const Cost := preload("res://src/core/cost.gd")
const MOST := 2

var status: Status = null
var above := 0.0                   # px at the bottom that the car's dash takes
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
	status.put("radio", "radio", -1.0, Look.BLUE, not lines.is_empty(), not lines.is_empty(), 0.0)
	for i in range(lines.size() - 1, -1, -1):
		lines[i][2] = float(lines[i][2]) - delta
		if float(lines[i][2]) <= 0.0:
			lines.remove_at(i)
			queue_redraw()


func _draw() -> void:
	if lines.is_empty() or not bool(Settings.value("hud/radio_words")):
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var y := size.y - maxf(above + 14.0 * k, 40.0 * k)
	for i in range(lines.size() - 1, -1, -1):
		y -= Subtitle.draw(self, String(lines[i][0]), String(lines[i][1]), y, Look.BLUE, k) + 6.0 * k
	Cost.end(&"hud", t0)
