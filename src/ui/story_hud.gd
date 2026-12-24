extends Control
## The story on screen: one line that says what to do, a mark where, what people say to us, and what our phone gets. Redraws
## on change. src/story/intro.gd

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const JobHud := preload("res://src/ui/job_hud.gd")
const MSG := 11.0                  # s a message stays

var below := 0.0                   # units of a 720 line picture the job takes at the top
var _goal := ""
var _far := ""
var _mark := Vector2.INF
var _new := 0.0                    # s the goal has been there
var _line: Array = []              # [who, text, s left]
var _msgs: Array = []              # [who, text]
var _msg := 0.0
var _note := ""
var _note_t := 0.0
var _now: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(_id: int, who: String, text: String, s: float) -> void:
	_line = [who, text, s + 0.4]


func said() -> String:
	return String(_line[1]) if not _line.is_empty() else ""


func got(who: String, text: String) -> void:
	_msgs.append([who, text])


func note(text: String) -> void:
	_note = text
	_note_t = 4.0


## me: Intro.me. at: ours, world. mark: the goal on screen, or INF.
func tell(delta: float, me: Dictionary, at: Vector3, mark: Vector2) -> void:
	var goal := String(me.get("goal", ""))
	if goal != _goal:
		_new = 0.0
	_new += delta
	if not _line.is_empty():
		_line[2] = float(_line[2]) - delta
		if float(_line[2]) <= 0.0:
			_line = []
	_note_t = maxf(_note_t - delta, 0.0)
	if not _msgs.is_empty():
		_msg += delta
		if _msg > MSG:
			_msg = 0.0
			_msgs.pop_front()
	_goal = goal
	var to: Array = me.get("at", [])
	_far = ""
	_mark = Vector2.INF
	if goal != "" and to.size() == 3:
		var d := at.distance_to(Vector3(float(to[0]), float(to[1]), float(to[2])))
		_far = JobHud.far(d)
		if d > 7.0:
			_mark = mark.round()
	var now := [_goal, _far, _mark, _line.slice(0, 2), _msgs.size(), snappedf(minf(_msg, 0.4), 0.05), snappedf(minf(_new, 0.6), 0.05), _note_t > 0.0, below]
	if now != _now:
		_now = now
		queue_redraw()


func _draw() -> void:
	var t0 := Cost.begin()
	var k := Look.k(self)
	if _goal != "":
		var a := clampf(_new / 0.6, 0.0, 1.0)
		var p := Vector2(28.0 * k, (34.0 + below) * k)
		draw_rect(Rect2(p + Vector2(-8, -5) * k, Vector2(3 * k, 21 * k)), Color(Look.GO, a))
		VFont.draw(self, p + Vector2((1.0 - a) * 14 * k, 0), _goal, 13 * k, Color(Look.INK, a), 1.6 * k)
	if _mark != Vector2.INF:
		var r := 7.0 * k
		draw_colored_polygon(PackedVector2Array([_mark + Vector2(0, -r), _mark + Vector2(r, 0), _mark + Vector2(0, r), _mark + Vector2(-r, 0)]), Look.GO)
		VFont.draw(self, _mark + Vector2(-VFont.width(_far, 9 * k) * 0.5, 13 * k), _far, 9 * k, Look.INK, 1.3 * k)
	if not _line.is_empty():
		_subtitle(String(_line[0]) + ":", String(_line[1]), k)
	if not _msgs.is_empty():
		_card(_msgs[0], k)
	if _note_t > 0.0:
		var h := 20.0 * k
		VFont.draw(self, Vector2((size.x - VFont.width(_note, h)) * 0.5, size.y * 0.3), _note, h, Look.LOW, 2.4 * k)
	Cost.end(&"hud", t0)


func _subtitle(who: String, text: String, k: float) -> void:
	var h := 13.0 * k
	var from := VFont.width(who + " ", h)
	var rows := VFont.wrap(text, h, minf(size.x * 0.5, 700.0 * k) - from)
	var wide := 0.0
	for t in rows:
		wide = maxf(wide, from + VFont.width(t, h))
	var at := Vector2((size.x - wide) * 0.5, size.y * 0.80 - rows.size() * 20.0 * k)
	draw_rect(Rect2(at - Vector2(10, 7) * k, Vector2(wide + 20 * k, rows.size() * 20.0 * k + 9 * k)), Look.DARK)
	VFont.draw(self, at, who, h, Look.GO, 1.6 * k)
	for i in rows.size():
		VFont.draw(self, at + Vector2(from, i * 20.0 * k), rows[i], h, Look.INK, 1.6 * k)


## The phone, top right: who, and what they write.
func _card(m: Array, k: float) -> void:
	var h := 10.5 * k
	var wide := 300.0 * k
	var rows := VFont.wrap(String(m[1]), h, wide - 28 * k)
	var tall := 46.0 * k + rows.size() * 17.0 * k
	var a := clampf(_msg / 0.4, 0.0, 1.0)
	var at := Vector2(size.x - (wide + 26 * k) * smoothstep(0.0, 1.0, a), 96.0 * k)
	draw_rect(Rect2(at, Vector2(wide, tall)), Color(0.03, 0.05, 0.055, 0.88))
	draw_rect(Rect2(at, Vector2(wide, 24 * k)), Color(0.10, 0.15, 0.16, 0.95))
	VFont.draw(self, at + Vector2(12, 7) * k, String(m[0]), 10.5 * k, Look.GO, 1.5 * k)
	VFont.draw(self, at + Vector2(wide - 12 * k - VFont.width("NOW", 8.5 * k), 8 * k), "NOW", 8.5 * k, Color(Look.INK, 0.6), 1.2 * k)
	for i in rows.size():
		VFont.draw(self, at + Vector2(14 * k, 34 * k + i * 17.0 * k), rows[i], h, Look.INK, 1.4 * k)
