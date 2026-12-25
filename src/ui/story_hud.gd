extends Control
## The story on screen: what people say to us, a mark where to go, and what to do in a few words, which go away again; holding
## the wheel button (`peek`) or the pause menu has them. A message is a phone at the top, it can be read in the pause menu.
## Redraws on change. src/story/intro.gd

const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const JobHud := preload("res://src/ui/job_hud.gd")
const Notices := preload("res://src/ui/notices.gd")
const Subtitle := preload("res://src/ui/subtitle.gd")
const STAYS := 6.0                 # s
const CLOSE := 70.0                # m

var notices: Notices = null
var peek := false
var above := 0.0                   # px at the bottom that the car's dash takes
var goal := ""
var _mark := Vector2.INF
var _new := 0.0                    # s the goal has been there
var _show := 0.0
var _mark_show := 0.0
var _line: Array = []              # [who, text, s left]
var _now: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(_id: int, who: String, text: String, s: float) -> void:
	_line = [who, text, s + 0.4]


func said() -> String:
	return String(_line[1]) if not _line.is_empty() else ""


func got(_who: String, _text: String) -> void:
	notices.icon("phone")


func note(text: String) -> void:
	notices.say(text)


## me: Intro.me. at: ours, world. mark: the goal on screen, or INF.
func tell(delta: float, me: Dictionary, at: Vector3, mark: Vector2) -> void:
	var to := String(me.get("goal", ""))
	if to != goal and to != "":
		_new = 0.0
	if to != "" or _show <= 0.0:
		goal = to
	if _line.is_empty():               # not while they are still talking
		_new += delta
	else:
		_line[2] = float(_line[2]) - delta
		if float(_line[2]) <= 0.0:
			_line = []
	var where: Array = me.get("at", [])
	var d := at.distance_to(Vector3(float(where[0]), float(where[1]), float(where[2]))) if to != "" and where.size() == 3 else INF
	var news := to != "" and (_new < STAYS or peek)
	_show = Look.fade(_show, news and _line.is_empty(), delta)
	_mark_show = Look.fade(_mark_show, mark != Vector2.INF and d > 7.0 and (news or d < CLOSE), delta)
	if mark != Vector2.INF:
		_mark = mark.round()
	var now := [goal, _mark if _mark_show > 0.0 else Vector2.INF, _line.slice(0, 2), _show, _mark_show, above]
	if now != _now:
		_now = now
		queue_redraw()


func _draw() -> void:
	var t0 := Cost.begin()
	var k := Look.k(self)
	var y := size.y - maxf(above + 14.0 * k, 46.0 * k)
	if _mark_show > 0.0:
		JobHud.diamond(self, _mark, k, _mark_show)
	if not _line.is_empty():
		Subtitle.draw(self, String(_line[0]), String(_line[1]), y, Look.GO, k)
	elif _show > 0.0:
		Look.write(self, Look.words(goal), Vector2(size.x * 0.5, y - 6.0 * k), 19.0 * k, Color(Look.INK, _show), 0)
	Cost.end(&"hud", t0)
