extends Control
## What is on the phone's glass, drawn from src/phone/shell.gd: icons, or the rows of a page. It lies in a viewport of its own
## (src/ui/phone_hud.gd), so the same picture is in the corner of the screen and on the phone in our character's hand. Knows
## kinds of rows, no apps. Everything is in units of a glass 250 wide, times `k`.

const Shell := preload("res://src/phone/shell.gd")
const Phone := preload("res://src/phone/phone.gd")
const App := preload("res://src/phone/app.gd")
const VFont := preload("res://src/ui/vfont.gd")
const Chart := preload("res://src/ui/chart.gd")
const Sheet := preload("res://src/ui/map_sheet.gd")
const Cost := preload("res://src/core/cost.gd")
const Controls := preload("res://src/view/controls.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const WIDE := 250.0
const TALL := 500.0
const ICONS := 124.0               # where the apps begin, and from one row to the next
const ICON_ROW := 82.0
const TOP := 62.0                  # where the rows begin
const MAP := 190.0
const EDGE := 12.0
const BACK := Color(0.055, 0.065, 0.075)
const CARD := Color(0.115, 0.13, 0.145)
const INK := Color(0.94, 0.95, 0.96)
const DIM := Color(0.60, 0.64, 0.68)
const NAMES := {"clear": "Clear", "overcast": "Overcast", "drizzle": "Drizzle", "rain": "Rain", "downpour": "Downpour", "fog": "Fog", "windstorm": "Wind", "snow": "Snow"}

var shell: Shell
var k := 1.0
var marks: Array = []              # src/view/lookout.gd
var pins: Array = []
var center := Vector2.ZERO         # world, of the map
var way := PackedVector2Array()
var sheet := Sheet.new()
var plain: Font
var bold := FontVariation.new()
var _map := Control.new()
var _over := Control.new()
var _wave := 0.0                   # s into one ring of a phone
var _slide := 0.0                  # units the rows have gone up
var _goal := 0.0
var _of := ""                      # the page `_slide` belongs to
var _tall := 0.0                   # of all rows


func _init() -> void:
	plain = ThemeDB.fallback_font
	bold.base_font = plain
	bold.variation_embolden = 0.75
	_map.clip_contents = true
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map)
	_map.add_child(sheet)
	_map.add_child(_over)
	_over.draw.connect(_draw_marks)


func accent() -> Color:
	return Color(String(Phone.table()[shell.app].color)) if shell.app != "" else Color(0.3, 0.55, 0.6)


## True as long as something still moves.
func step(delta: float) -> bool:
	var has_map := bool(shell.page.get("map", false)) and shell.app != ""
	_map.visible = has_map
	if has_map:
		_map.position = Vector2(0, TOP * k)
		_map.size = Vector2(WIDE, MAP) * k
		_over.size = _map.size
		sheet.show_at(center, 0.0, 0.42 * k, _map.size * 0.5)
		if sheet.way.points != way:
			sheet.way.points = way
			sheet.way.queue_redraw()
		_over.queue_redraw()
	var here := "%s %s" % [shell.app, shell.stack[-1] if not shell.stack.is_empty() else ""]
	if here != _of:
		_of = here
		_goal = 0.0
		_place()
		_slide = _goal
	else:
		_place()
	var was := _slide
	_slide = lerpf(_slide, _goal, 1.0 - exp(-16.0 * delta))
	if absf(_slide - _goal) < 0.4:
		_slide = _goal
	if was != _slide:
		queue_redraw()
	var rings: bool = shell.app != "" and (shell.page.get("rows", []) as Array).any(func(r: Dictionary) -> bool: return bool(r.get("rings", false)))
	if rings:
		_wave = fmod(_wave + delta, 1.6)
		queue_redraw()
	return was != _slide or has_map or rings


func _from() -> float:
	return TOP + (MAP + 6.0 if bool(shell.page.get("map", false)) else 0.0) + (28.0 if not (shell.page.get("tabs", []) as Array).is_empty() else 0.0)


## Where everything lies, and how far up it has to go for what is picked to be seen.
func _place() -> void:
	if shell.app == "":
		_goal = 0.0
		return
	var room := TALL - _from() - 14.0
	var y := 0.0
	var rows: Array = shell.page.get("rows", [])
	var hot := shell.picked()
	var at := 0.0
	var h := 0.0
	for i in rows.size():
		var t := tall(rows[i])
		if i == hot:
			at = y
			h = t
		y += t + 4.0
	_tall = y
	var low := maxf(at + h + 26.0 - room, 0.0)
	var high := maxf(at - 26.0, 0.0)
	if hot >= 0:
		_goal = clampf(_goal, minf(low, high), maxf(high, low)) if h < room else high
		if hot == shell.live()[0] and at < room * 0.5:
			_goal = 0.0
	_goal = clampf(_goal + shell.slide * 46.0, 0.0, maxf(y - room, 0.0))
	shell.slide = 0


# ------------------------------------------------------------------------------------------------------------------- text
func _lines(t: String, f: Font, px: int, wide: float) -> PackedStringArray:
	var out := PackedStringArray()
	var now := ""
	for w in t.split(" ", false):
		var next := w if now == "" else now + " " + w
		if now != "" and f.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide * k:
			out.append(now)
			now = w
		else:
			now = next
	if now != "":
		out.append(now)
	return out


func _px(units: float) -> int:
	return maxi(roundi(units * k), 7)


## x and y in units, y the middle of the line.
func _text(t: String, x: float, y: float, units: float, col: Color, f: Font = null, wide: float = -1.0, side: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := f if f != null else plain
	var px := _px(units)
	var base := y * k + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	if side != HORIZONTAL_ALIGNMENT_LEFT:
		x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / k * (1.0 if side == HORIZONTAL_ALIGNMENT_RIGHT else 0.5)
	elif wide > 0.0 and font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide * k:
		while t.length() > 1 and font.get_string_size(t + "..", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide * k:
			t = t.left(-1)
		t = t.strip_edges() + ".."
	draw_string(font, Vector2(roundf(x * k), roundf(base)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _box(r: Rect2, col: Color, round_: float = 7.0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(roundi(round_ * k))
	s.anti_aliasing = true
	draw_style_box(s, Rect2(r.position * k, r.size * k))


func tall(r: Dictionary) -> float:
	match String(r.t):
		"line": return 40.0 if String(r.sub) != "" else 31.0
		"head": return 24.0
		"big": return 34.0 + (18.0 if String(r.sub) != "" else 0.0)
		"caller": return 176.0
		"words": return _lines(r.text, plain, _px(12.0), WIDE - EDGE * 2.0).size() * 16.0 + 6.0
		"button": return 31.0
		"bubble": return _lines(r.text, plain, _px(12.5), 172.0).size() * 16.0 + 12.0
		"post": return _lines(r.text, plain, _px(12.5), WIDE - EDGE * 2.0 - 16.0).size() * 16.0 + (42.0 if String(r.foot) != "" else 28.0)
	return 20.0


## "Noor Holm" -> "NH"; a number stays one.
static func _letters(name_: String) -> String:
	if name_.is_valid_int():
		return name_.left(3)
	var out := ""
	for w in name_.split(" ", false):
		if out.length() < 2:
			out += w.left(1).to_upper()
	return out


func _row(r: Dictionary, y: float, hot: bool) -> void:
	var h := tall(r)
	var w := WIDE - EDGE * 2.0
	match String(r.t):
		"line":
			var live := not (r.go as Array).is_empty()
			if live or hot:
				_box(Rect2(EDGE, y, w, h), CARD if not hot else CARD.lerp(accent(), 0.45))
			var left := EDGE + 9.0
			if bool(r.dot):
				draw_circle(Vector2(EDGE + 9.0, y + (13.0 if String(r.sub) != "" else h * 0.5)) * k, 3.0 * k, accent())
				left += 9.0
			var right := String(r.right)
			var used := plain.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(12.0)).x / k if right != "" else 0.0
			_text(right, EDGE + w - 9.0, y + h * 0.5, 12.0, DIM if not hot else INK, null, -1.0, HORIZONTAL_ALIGNMENT_RIGHT)
			_text(String(r.text), left, y + (13.0 if String(r.sub) != "" else h * 0.5), 13.0, INK, bold, EDGE + w - 18.0 - used - left)
			if String(r.sub) != "":
				_text(String(r.sub), EDGE + 9.0, y + 28.0, 11.0, DIM if not hot else INK, null, w - 24.0 - used)
		"head":
			_text(String(r.text), EDGE + 2.0, y + 14.0, 11.0, accent().lightened(0.25), bold)
		"big":
			_text(String(r.text), WIDE * 0.5, y + 18.0, 22.0 if String(r.text).length() < 17 else 15.0, INK, bold, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
			var sub := String(r.sub)
			_text(sub, WIDE * 0.5, y + 40.0, 11.5 if plain.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(11.5)).x < w * k else 9.5, DIM, null, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
		"caller":
			var mid := Vector2(WIDE * 0.5, y + 70.0)
			if bool(r.rings):
				for i in 3:
					var far := fmod(_wave / 1.6 + i / 3.0, 1.0)
					draw_arc(mid * k, (36.0 + 34.0 * far) * k, 0.0, TAU, 48, Color(accent().lightened(0.25), 0.5 * (1.0 - far)), 2.0 * k, true)
			draw_circle(mid * k, 36.0 * k, accent().darkened(0.1), true, -1.0, true)
			_text(_letters(String(r.text)), mid.x, mid.y, 26.0 if _letters(String(r.text)).length() < 3 else 19.0, INK, bold, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
			_text(String(r.text), mid.x, y + 134.0, 20.0 if String(r.text).length() < 17 else 15.0, INK, bold, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
			_text(String(r.sub), mid.x, y + 156.0, 12.0, DIM, null, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
		"words":
			var n := 0
			for t in _lines(r.text, plain, _px(12.0), w):
				_text(t, EDGE + 2.0, y + 10.0 + n * 16.0, 12.0, DIM.lightened(0.2))
				n += 1
		"button":
			var off := bool(r.off)
			var fill := accent() if not bool(r.get("ends", false)) else Color(0.78, 0.13, 0.11)
			_box(Rect2(EDGE, y, w, h), fill if hot else fill.lerp(CARD, 0.72 if not off else 1.0))
			_text(String(r.text), WIDE * 0.5, y + h * 0.5, 13.0, INK if not off else DIM.darkened(0.3), bold, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
		"bubble":
			var list := _lines(r.text, plain, _px(12.5), 172.0)
			var wide := 0.0
			for t in list:
				wide = maxf(wide, plain.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(12.5)).x / k)
			var x := WIDE - EDGE - wide - 18.0 if bool(r.mine) else EDGE
			_box(Rect2(x, y, wide + 18.0, h), accent().darkened(0.15) if bool(r.mine) else CARD.lightened(0.06), 9.0)
			for i in list.size():
				_text(list[i], x + 9.0, y + 14.0 + i * 16.0, 12.5, INK)
		"post":
			_box(Rect2(EDGE, y, w, h), CARD if not hot else CARD.lerp(accent(), 0.35))
			_text(String(r.right), EDGE + w - 8.0, y + 13.0, 10.5, DIM, null, -1.0, HORIZONTAL_ALIGNMENT_RIGHT)
			_text(String(r.who), EDGE + 8.0, y + 13.0, 12.0, INK, bold, 104.0 if String(r.handle) != "" else 160.0)
			if String(r.handle) != "":
				var from := EDGE + 14.0 + minf(bold.get_string_size(String(r.who), HORIZONTAL_ALIGNMENT_LEFT, -1, _px(12.0)).x / k, 104.0)
				_text(String(r.handle), from, y + 13.0, 10.5, DIM, null, EDGE + w - 46.0 - from)
			var n := 0
			for t in _lines(r.text, plain, _px(12.5), w - 16.0):
				_text(t, EDGE + 8.0, y + 30.0 + n * 16.0, 12.5, INK)
				n += 1
			if String(r.foot) != "":
				_text(String(r.foot), EDGE + 8.0, y + h - 9.0, 10.5, accent().lightened(0.3))


# ------------------------------------------------------------------------------------------------------------------ the glass
func _draw() -> void:
	if shell == null or shell.phone == null:
		return                         # none in this game
	var t0 := Cost.begin()
	draw_rect(Rect2(Vector2.ZERO, Vector2(WIDE, TALL) * k), BACK)
	if shell == null or not is_instance_valid(shell.phone):      # gone with the world it was in
		return
	if shell.app == "":
		_first_page()
	else:
		var y := _from() - _slide
		var rows: Array = shell.page.get("rows", [])
		var hot := shell.picked()
		for i in rows.size():
			var h := tall(rows[i])
			if y + h > TOP and y < TALL:
				_row(rows[i], y, i == hot)
			y += h + 4.0
		var none := String(shell.page.get("empty", "")) if rows.is_empty() else String(shell.page.get("foot", ""))
		_text(none, WIDE * 0.5, maxf(y, _from()) + 26.0, 12.0, DIM, null, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
		_head()
	_bar()
	var n := shell.fresh()
	if not n.is_empty() and shell.on:
		var list := _lines(String(n.text), plain, _px(11.5), WIDE - 36.0).slice(0, 3)
		_box(Rect2(6.0, 24.0, WIDE - 12.0, 27.0 + list.size() * 15.0), Color(0.2, 0.225, 0.25, 0.98), 10.0)
		draw_circle(Vector2(18.0, 37.0) * k, 4.0 * k, Color(String(Phone.table()[n.app].color)))
		_text(String(n.title), 28.0, 37.0, 12.0, INK, bold, WIDE - 50.0)
		for i in list.size():
			_text(list[i], 16.0, 54.0 + i * 15.0, 11.5, INK)
	if not shell.typing.is_empty():
		_paper()
	Cost.end(&"phone_view", t0)


## The time, the weather, and that there is a signal.
func _bar() -> void:
	draw_rect(Rect2(0, 0, WIDE * k, 21.0 * k), BACK)
	_text(Chart.clock(Clock.game_s).get_slice(" ", 1) + " " + Chart.clock(Clock.game_s).get_slice(" ", 2), EDGE, 12.0, 11.0, INK, bold)
	if shell.phone.weather != null:
		_text(String(NAMES.get(shell.phone.weather.kind, "")), WIDE * 0.5, 12.0, 10.5, DIM, null, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 4:
		draw_rect(Rect2(Vector2(WIDE - 34.0 + i * 5.0, 16.0 - 2.4 * (i + 1)) * k, Vector2(3.4, 2.4 * (i + 1)) * k), INK)


func _head() -> void:
	draw_rect(Rect2(0, 21.0 * k, WIDE * k, (TOP - 25.0) * k), BACK.lerp(accent(), 0.34))
	_text(String(shell.page.get("title", "")), WIDE * 0.5, 39.0, 14.0, INK, bold, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
	draw_polyline(PackedVector2Array([Vector2(18, 33) * k, Vector2(12, 39) * k, Vector2(18, 45) * k]), INK, 1.8 * k, true)
	var tabs: Array = shell.page.get("tabs", [])
	if tabs.is_empty():
		return
	var y := _from() - 28.0
	draw_rect(Rect2(0, (y - 3.0) * k, WIDE * k, 27.0 * k), BACK)
	var w := WIDE / tabs.size()
	for i in tabs.size():
		var on: bool = tabs[i][0] == shell.stack[-1][0]
		_text(String(tabs[i][1]), w * (i + 0.5), y + 9.0, 12.0, INK if on else DIM, bold if on else null, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
		if on:
			draw_rect(Rect2(Vector2(w * i + 14.0, y + 20.0) * k, Vector2(w - 28.0, 2.0) * k), accent().lightened(0.2))


func _first_page() -> void:
	var clock := Chart.clock(Clock.game_s)
	_text(clock.get_slice(" ", 1), WIDE * 0.5, 66.0, 38.0, INK, plain, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
	var days := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
	_text(days[Clock.weekday()], WIDE * 0.5, 98.0, 13.0, DIM, null, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
	var ids: Array = Phone.table().keys()
	for i in ids.size():
		var r: Dictionary = Phone.table()[ids[i]]
		var at := Vector2(24.0 + (i % Shell.ACROSS) * 74.0, ICONS + floorf(float(i) / Shell.ACROSS) * ICON_ROW)
		var hot := i == shell.pick
		var col := Color(String(r.color))
		if hot:
			_box(Rect2(at - Vector2(5, 5), Vector2(64, 64)), INK, 17.0)
		_box(Rect2(at - Vector2(2, 2), Vector2(58, 58)), BACK, 15.0)
		_box(Rect2(at, Vector2(54, 54)), col, 13.0)
		for stroke in String(r.icon).split("|"):
			var pts := PackedVector2Array()
			for p in stroke.split(" ", false):
				pts.append((at + Vector2(9.0, 9.0) + Vector2(int(p[0]), int(p[1])) * 4.0) * k)
			draw_polyline(pts, Color.WHITE, 2.4 * k, true)
		_text(String(r.name), at.x + 27.0, at.y + 67.0, 10.5, INK if hot else DIM, bold if hot else null, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
		var n := int(shell.phone.apps[ids[i]].call(&"badge"))
		if n > 0:
			draw_circle((at + Vector2(52, 3)) * k, 8.5 * k, Color(0.86, 0.22, 0.2))
			_text(str(mini(n, 99)), at.x + 52.0, at.y + 3.5, 10.5, Color.WHITE, bold, -1.0, HORIZONTAL_ALIGNMENT_CENTER)
	var y := maxf(ICONS + ceilf(float(ids.size()) / Shell.ACROSS) * ICON_ROW + 2.0, 330.0)      # under the apps, however many there are
	for n: Dictionary in shell.notes.slice(0, 3):
		if y + 44.0 > TALL - 14.0:
			break
		_box(Rect2(EDGE, y, WIDE - EDGE * 2.0, 44.0), CARD)
		draw_circle(Vector2(EDGE + 11.0, y + 14.0) * k, 4.0 * k, Color(String(Phone.table()[n.app].color)))
		_text(String(n.title), EDGE + 21.0, y + 14.0, 11.5, INK, bold, 190.0)
		_text(String(n.text), EDGE + 9.0, y + 30.0, 11.0, DIM, null, 208.0)
		y += 49.0


## Writing something.
func _paper() -> void:
	var text := String(shell.typing.text)
	var list := _lines(text + "_", plain, _px(13.0), WIDE - 44.0)
	var h := 78.0 + maxf(list.size(), 2.0) * 17.0
	draw_rect(Rect2(0, 0, WIDE * k, TALL * k), Color(0, 0, 0, 0.55))
	_box(Rect2(8.0, 120.0, WIDE - 16.0, h), Color(0.17, 0.19, 0.21), 10.0)
	_text(String(shell.typing.hint), 20.0, 138.0, 12.0, DIM, bold, WIDE - 40.0)
	for i in list.size():
		_text(list[i], 20.0, 162.0 + i * 17.0, 13.0, INK)
	_text("ENTER sends, ESC doesn't" if not Controls.pad else "%s sends   up, down: letter   right: next" % ("cross" if Prompts._sony else "A"), WIDE * 0.5, 120.0 + h - 14.0, 10.5, DIM, null, -1.0, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_marks() -> void:
	var to := func(p: Vector2) -> Vector2: return _map.size * 0.5 + (p - center) * 0.42 * k
	for p: Array in pins:
		_over.draw_circle(to.call(p[0]), 4.0 * k, p[1])
	Chart.paint(_over, marks, to, 0.42 * k, 0.0, Rect2(Vector2.ZERO, _map.size), k * 0.9)
