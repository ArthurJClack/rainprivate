extends CanvasLayer
## F3: frame time, ms per system, streaming, draw calls, memory, clock, net. Costs nothing while hidden.

const VFont := preload("res://src/ui/vfont.gd")
const Cost := preload("res://src/core/cost.gd")
const H := 9.0
const LINE := 14.0

var _panel: Control
var _frames := PackedFloat32Array()
var _at := 0


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_frames.resize(120)
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_panel)
	add_child(_panel)
	visible = false


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.is_pressed() and not e.is_echo() and (e as InputEventKey).keycode == KEY_F3:
		visible = not visible


func _process(delta: float) -> void:
	_frames[_at] = delta * 1000.0
	_at = (_at + 1) % _frames.size()
	if visible:
		_panel.queue_redraw()


func lines() -> PackedStringArray:
	var worst := 0.0
	var sum := 0.0
	for f: float in _frames:
		worst = maxf(worst, f)
		sum += f
	var out := PackedStringArray()
	out.append("FPS %d  FRAME %.1f MS  WORST %.1f" % [Engine.get_frames_per_second(), sum / _frames.size(), worst])
	out.append("DRAWS %d  TRIS %dK  MEM %d MB  VRAM %d MB" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])
	for s: StringName in Cost.systems():
		out.append("%s %.2f MS  PEAK %.2f" % [s, Cost.avg(s), Cost.peak(s)])
	if Streamer.running():
		var c := Streamer.counts()
		out.append("CELLS FULL %d  LOW %d  LOADING %d  TILES %d" % [c.full, c.low, c.loading, c.tiles])
		out.append("QUEUE %d  BUILDING %d  BUILD %.1f MS" % [Streamer.stats.queued, Streamer.stats.building, Streamer.stats.load_ms])
	if Game.state != null:
		out.append("%s  TICK %d  DROPPED %d  ENTITIES %d" % [Clock.text(), Clock.tick_count, Clock.dropped, Game.state.entities.size()])
	out.append("NET %s" % Net.status().to_upper())
	if Net.active:
		out.append_array(Net.meter_lines())
	return out


func _draw_panel() -> void:
	var rows := lines()
	var w := 0.0
	for r: String in rows:
		w = maxf(w, VFont.width(r, H))
	_panel.draw_rect(Rect2(12, 12, w + 20, rows.size() * LINE + 14), Color(0, 0, 0, 0.6))
	for i in rows.size():
		VFont.draw(_panel, Vector2(22, 20 + i * LINE), rows[i], H, Color(0.78, 0.9, 0.86))
