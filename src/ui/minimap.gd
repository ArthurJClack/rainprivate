extends Control
## The small map, bottom left. On foot a plain one that is there while it has something to say: a way to follow, or people
## after us. At the wheel it is the car's GPS (data/gps.json, which one: data/dashes.json): its case, the map in its own colors, the
## next turn as an arrow with how far it is, how much is left, and the sign of the road. docs/systems/dash.md

const Look := preload("res://src/ui/look.gd")
const Chart := preload("res://src/ui/chart.gd")
const Sheet := preload("res://src/ui/map_sheet.gd")
const Guide := preload("res://src/roads/guide.gd")
const Face := preload("res://src/ui/dash/face.gd")
const Paint := preload("res://src/ui/dash/paint.gd")
const Icons := preload("res://src/ui/dash/icons.gd")
const Cost := preload("res://src/core/cost.gd")
const SIZE := Vector2(190, 134)
const EDGE := Vector2(20, 14)      # from the left and the bottom
const ON_FOOT := 1.45              # px per m
const FAST := 0.62
const STAYS := 5.0                 # s it stays on foot after there was a reason to
const PICK := 2.6                  # s the four places are up after the button
const BOOT := 1.3                  # s a unit takes to come up
const ROOMY := 170.0               # units a screen has to be wide for the minutes
const OVER := 1.12                 # times the limit from which the sign turns red
const FINE := 2.0

var sheet := Sheet.new()
var marks: Array = []
var device := ""                   # a row of data/gps.json, "" = on foot, or nothing there
var night := false
var next: Dictionary = {}          # src/roads/guide.gd next()
var left := 0.0                    # m to go, 0 = no way
var takes := 0.0                   # s that will be
var limit := 0.0                   # m/s
var needed := false                # on foot: there is a reason to show it
var picked := -1                   # which place the button is on
var _case := SubViewport.new()
var _face := Face.new()
var _body := Control.new()
var _frame := Control.new()        # cuts off what is outside
var _top := Control.new()
var _show := 0.0
var _stay := 0.0
var _pick_t := 0.0
var _boot := 0.0
var _zoom := ON_FOOT
var _at := Vector2.ZERO
var _yaw := 0.0
var _v := 0.0
var _full := 0.0                   # m the way was when it was new
var _shows: Array = []
var _screen := Rect2(Vector2.ZERO, SIZE)
var _size := SIZE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_case.transparent_bg = true
	_case.disable_3d = true
	_case.gui_disable_input = true
	_case.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_case)
	_case.add_child(_face)
	_frame.clip_contents = true
	for c: Control in [_body, _frame, _top]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	add_child(_frame)
	_frame.add_child(sheet)
	_frame.add_child(_top)
	_body.draw.connect(_draw_case)
	_top.draw.connect(_over)


## Where it is on the screen, px; nothing while it isn't shown.
func rect() -> Rect2:
	var k := Look.k(self)
	return Rect2(Vector2(EDGE.x * k, size.y - (EDGE.y + _size.y) * k).round(), (_size * k).round()) if _show > 0.02 and visible else Rect2()


## at: ours, x and z. speed in m/s, below 0 on foot.
func tell(delta: float, at: Vector2, yaw: float, speed: float) -> void:
	var driving := speed >= 0.0
	var row: Dictionary = (Guide.table().devices as Dictionary).get(device, {}) if driving else {}
	_stay = STAYS if needed or driving else maxf(_stay - delta, 0.0)
	_show = move_toward(_show, 1.0 if _stay > 0.0 and (not driving or not row.is_empty() or needed) else 0.0, delta * 3.0)
	_pick_t = maxf(_pick_t - delta, 0.0)
	modulate.a = _show
	_v = maxf(speed, 0.0)
	_full = maxf(_full, left) if left > 0.0 else 0.0
	var k := Look.k(self)
	var now := [device if driving else "", night, k, size]
	_boot = maxf(_boot - delta, 0.0)
	if now != _shows:
		if now[0] != "" and (_shows.is_empty() or _shows[0] != now[0]):
			_boot = BOOT
		_shows = now
		_dress(row, k)
	if _show <= 0.0:
		return
	var want := ON_FOOT if not driving else lerpf(1.15, FAST, clampf(speed / 28.0, 0.0, 1.0))
	if driving and not next.is_empty() and float(next.far) < 90.0 and left > 0.0:
		want = maxf(want, 1.1)         # closer for the corner
	_zoom = lerpf(_zoom, want, 1.0 - exp(-2.0 * delta))
	_yaw = 0.0 if bool(Settings.value("hud/north_up")) else snappedf(yaw, 0.005)
	_at = at
	var r := Rect2(Vector2(EDGE.x * k, size.y - (EDGE.y + _size.y) * k + (1.0 - _show) * 24.0 * k).round(), _size * k)
	_body.position = r.position
	_frame.position = (r.position + _screen.position * k).round()
	sheet.show_at(_at, _yaw, _px(), _mid())
	_top.queue_redraw()


## Another car, another case; day and night are other colors.
func _dress(row: Dictionary, k: float) -> void:
	_face.design = {}
	_size = SIZE
	_screen = Rect2(Vector2.ZERO, SIZE)
	if not row.is_empty():
		_size = Vector2(float(row.size[0]), float(row.size[1]))
		_screen = Rect2(float(row.screen[0]), float(row.screen[1]), float(row.screen[2]), float(row.screen[3]))
		_face.design = row
		_face.dark = night
		_face.scale = Vector2(k, k) * FINE
		_case.size = Vector2i((_size * k * FINE).ceil())
		_case.render_target_update_mode = SubViewport.UPDATE_ONCE
		_face.queue_redraw()
	sheet.hues = row.get("night" if night else "day", {})
	_frame.size = (_screen.size * k).round()
	_top.size = _frame.size
	_body.queue_redraw()


func _draw_case() -> void:
	var k := Look.k(self)
	if not _face.design.is_empty():
		_body.draw_texture_rect(_case.get_texture(), Rect2(Vector2.ZERO, Vector2(_case.size) / FINE), false)
	else:
		_body.draw_rect(Rect2(Vector2.ZERO, _size * k).grow(1.5 * k), Color(0.02, 0.03, 0.03, 0.75))


## The button was pressed: shows the places for a moment, `i` lit.
func pick(i: int) -> void:
	picked = i
	_pick_t = PICK


## Is the row of places still up? Then the next press goes on from there.
func picking() -> bool:
	return _pick_t > 0.0


func _px() -> float:
	return _zoom * Look.k(self)


## We stand below the middle when the map turns: more to see ahead.
func _mid() -> Vector2:
	return _frame.size * Vector2(0.5, 0.5 if bool(Settings.value("hud/north_up")) else 0.68)


func to_map(p: Vector2) -> Vector2:
	return _mid() + ((p - _at) * _px()).rotated(_yaw)


func _of(what: String, other: Color) -> Color:
	return Color(String(sheet.hues[what])) if sheet.hues.has(what) else other


func _over() -> void:
	var t0 := Cost.begin()
	var k := Look.k(self)
	var all := Rect2(Vector2.ZERO, _top.size)
	var ink := _of("ink", Look.INK)
	var bar := _of("bar", Color(0.02, 0.03, 0.03))
	var on_bar := _of("barink", ink)
	if _boot > 0.0 and not _face.design.is_empty():
		_wake(all, k, bar, on_bar)
		Cost.end(&"hud", t0)
		return
	var top := 0.0
	var turning := not next.is_empty() and left > 0.0
	if turning:
		top = 27.0 * k
	Chart.paint(_top, marks, to_map, _px(), _yaw, Rect2(0, top, all.size.x, all.size.y - top), k)
	if turning:
		_top.draw_rect(Rect2(0, 0, all.size.x, top), Color(bar, 0.93))
		var kind := String(next.kind)
		_turn(kind, Vector2(16, 13.5) * k, 9.0 * k, on_bar)
		if kind != "back" and float(next.far) > 9.0:
			_words(Guide.written(float(next.far)), Vector2(32, 13.5) * k, 10.5 * k, on_bar)
		if String(next.then) != "" and next.then != "arrive":
			_turn(String(next.then), Vector2(all.size.x - 14 * k, 13.5 * k), 6.0 * k, Color(on_bar, 0.6))
		# How far we have got, along the bottom, and what is left of it.
		var y := all.size.y - 3.0 * k
		_top.draw_rect(Rect2(0, y, all.size.x, 3.0 * k), Color(bar, 0.8))
		_top.draw_rect(Rect2(0, y, all.size.x * clampf(1.0 - left / maxf(_full, 1.0), 0.0, 1.0), 3.0 * k), _of("way", Look.GO))
		if kind != "arrive":
			var t := Guide.written(left)
			var w := Paint.wide(t, 7.0 * k) + 21.0 * k
			_top.draw_rect(Rect2(0, y - 15.0 * k, w, 15.0 * k), Color(bar, 0.85))
			Icons.draw(_top, "flag", Vector2(9.0 * k, y - 7.5 * k), 4.2 * k, on_bar)
			_words(t, Vector2(17.0 * k, y - 7.5 * k), 7.0 * k, on_bar)
			if takes > 0.0 and _screen.size.x >= ROOMY and device != "":
				var least := "%d MIN" % maxi(ceili(takes / 60.0), 1)
				var x := w + 3.0 * k
				_top.draw_rect(Rect2(x, y - 15.0 * k, Paint.wide(least, 7.0 * k) + 8.0 * k, 15.0 * k), Color(bar, 0.85))
				_words(least, Vector2(x + 4.0 * k, y - 7.5 * k), 7.0 * k, on_bar)
	if limit > 0.0 and device != "":
		_sign(Vector2(all.size.x - 15.0 * k, all.size.y - 21.0 * k), k)
	if _pick_t > 0.0:
		var list: Array = Guide.table().quick
		var a := clampf(_pick_t * 3.0, 0.0, 1.0)
		var w := all.size.x / list.size()
		var y := all.size.y * 0.5
		_top.draw_rect(Rect2(0, y - 17 * k, all.size.x, 34 * k), Color(bar, 0.9 * a))
		for i in list.size():
			var at := Vector2(w * (i + 0.5), y)
			if i == picked:
				_top.draw_rect(Rect2(at - Vector2(w * 0.42, 14 * k), Vector2(w * 0.84, 28 * k)), Color(_of("way", Look.GO), a))
			Icons.draw(_top, String(list[i][0]), at, 8.5 * k, Color(on_bar if i != picked else bar, a * (1.0 if i == picked else 0.75)))
	if _face.design.is_empty():
		_top.draw_rect(all, Color(Look.INK, 0.3), false, maxf(1.0, 1.4 * k))
	else:                              # glass
		_top.draw_colored_polygon(PackedVector2Array([Vector2(all.size.x * 0.62, 0), Vector2(all.size.x * 0.86, 0), Vector2(all.size.x * 0.5, all.size.y), Vector2(all.size.x * 0.26, all.size.y)]), Color(1, 1, 1, 0.035))
	Cost.end(&"hud", t0)


## It has just been switched on: its maker's pin, and a bar that fills.
func _wake(all: Rect2, k: float, bar: Color, on_bar: Color) -> void:
	var u := 1.0 - _boot / BOOT
	_top.draw_rect(all, bar)
	var c := Color(on_bar, clampf(u * 5.0, 0.0, 1.0))
	var at := all.size * Vector2(0.5, 0.42)
	var s := 13.0 * k
	_top.draw_colored_polygon(PackedVector2Array([at + Vector2(0, s * 1.15), at + Vector2(-s * 0.62, -s * 0.05), at + Vector2(s * 0.62, -s * 0.05)]), c)
	_top.draw_circle(at + Vector2(0, -s * 0.35), s * 0.7, c, true, -1.0, true)
	_top.draw_circle(at + Vector2(0, -s * 0.35), s * 0.28, bar, true, -1.0, true)
	var w := all.size.x * 0.4
	var y := all.size.y * 0.76
	_top.draw_rect(Rect2(all.size.x * 0.3, y, w, 3.0 * k), Color(on_bar, 0.2))
	_top.draw_rect(Rect2(all.size.x * 0.3, y, w * smoothstep(0.1, 0.9, u), 3.0 * k), _of("way", Look.GO))


func _words(t: String, at: Vector2, h: float, c: Color) -> void:
	Paint.text(_top, t, at + Vector2(Paint.wide(t, h) * 0.5, 0), h, c, maxf(h * 0.13, 1.0))


## A speed limit as it stands by the road.
func _sign(at: Vector2, k: float) -> void:
	var over := _v > limit * OVER + 0.5
	var r := Rect2(at - Vector2(10, 13) * k, Vector2(20, 26) * k)
	_top.draw_colored_polygon(Paint.plate(r, [3 * k, 3 * k, 3 * k, 3 * k]), Color(0.08, 0.08, 0.08))
	_top.draw_colored_polygon(Paint.plate(r.grow(-1.2 * k), [2 * k, 2 * k, 2 * k, 2 * k]), Color(0.86, 0.13, 0.08) if over else Color(0.96, 0.96, 0.93))
	Paint.text(_top, str(Guide.sign_of(limit)), at, 10.5 * k, Color.WHITE if over else Color(0.06, 0.06, 0.06), 1.6 * k)


## A turn as an arrow, 2 x s wide.
func _turn(kind: String, at: Vector2, s: float, c: Color) -> void:
	var w := maxf(s * 0.3, 1.5)
	var side := -1.0 if kind.ends_with("left") else 1.0
	var line: Array[Vector2] = []
	var tip := Vector2.UP              # which way the point looks
	match kind:
		"arrive":
			Icons.draw(_top, "flag", at, s * 0.9, c)
			return
		"left", "right":
			line = [Vector2(-0.45 * side, 0.95), Vector2(-0.45 * side, -0.05), Vector2(-0.2 * side, -0.35), Vector2(0.45 * side, -0.35)]
			tip = Vector2(side, 0)
		"sharp_left", "sharp_right":
			line = [Vector2(-0.4 * side, 0.95), Vector2(-0.4 * side, -0.75), Vector2(0.4 * side, 0.2)]
			tip = Vector2(side * 0.65, 0.76)
		"ramp", "exit":                # off to the right; the road goes on beside it
			_top.draw_line(at + Vector2(-0.4, 0.95) * s, at + Vector2(-0.4, -0.95) * s, Color(c, c.a * 0.35), w)
			line = [Vector2(-0.4, 0.95), Vector2(-0.4, 0.35), Vector2(0.4, -0.4)]
			tip = Vector2(0.73, -0.68)
		"back":
			line = [Vector2(0.55, 0.95), Vector2(0.55, -0.3), Vector2(0.35, -0.7), Vector2(0.0, -0.85), Vector2(-0.35, -0.7), Vector2(-0.55, -0.3), Vector2(-0.55, 0.25)]
			tip = Vector2.DOWN
		_:
			line = [Vector2(0, 0.95), Vector2(0, -0.35)]
	var pts := PackedVector2Array()
	for p in line:
		pts.append(at + p * s)
	_top.draw_polyline(pts, c, w, true)
	var e := pts[-1]
	var o := tip.orthogonal() * s * 0.52
	_top.draw_colored_polygon(PackedVector2Array([e + tip * s * 0.62, e + o - tip * s * 0.05, e - o - tip * s * 0.05]), c)
