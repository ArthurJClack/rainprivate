extends Control
## The smuggling job we are on, top left for a moment whenever it changed: a symbol for the goods, a box for each case and
## what it pays. A mark at the place itself, while the job is news and once we are close; until then the map has it. Holding
## the wheel button (`peek`) shows it all. Redraws on change.

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const Notices := preload("res://src/ui/notices.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Chart := preload("res://src/ui/chart.gd")
const Cost := preload("res://src/core/cost.gd")
const FEET := 3.28084
const STAYS := 8.0                 # s
const CLOSE := 70.0                # m

var runs: Runs = null
var notices: Notices = null
var peek := false
var _job: Array = []               # what there is to say: [icon, cases, sold, aboard, due, pay, worth, left, till]
var _mark := Vector2.INF
var _left := 0.0
var _show := 0.0
var _mark_show := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func note(what: String, sum: int) -> void:
	notices.event(what, sum)


## Feet, then miles.
static func far(m: float) -> String:
	var ft := m * FEET
	return "%d FT" % (roundi(ft / 10.0) * 10) if ft < 1000.0 else "%.1f MI" % (ft / 5280.0)


## Where to now, world: the pier while there are cases left there, else the buyer.
static func goal(job: Dictionary) -> Vector3:
	var here := int(job.left) - int(job.aboard) if not bool(job.get("own", false)) else int(job.goods != "" and int(job.aboard) == 0)
	return Vector3(float(job.px), float(job.py) + 1.0, float(job.pz)) if here > 0 and int(job.done) == 0 else Vector3(float(job.x), float(job.y) + 1.6, float(job.z))


## at: ours, world. mark: the goal on screen, or INF when it is behind us.
func tell(delta: float, at: Vector3, mark: Vector2) -> void:
	var on := runs != null and not runs.job.is_empty()
	var far_ := INF
	if on:
		var j := runs.job
		var now := [String((Loads.rows.get(j.goods, {}) as Dictionary).get("icon", "box")), int(j.n), int(j.done), int(j.aboard), int(j.due), int(j.pay), float(j.state) < 0.8 and int(j.left) > 0, int(j.left), float(j.get("till", 0.0))]
		if now != _job:
			_job = now
			_left = STAYS
			queue_redraw()
		far_ = at.distance_to(goal(j))
	_left = maxf(_left - delta, 0.0) if on else 0.0
	var news := on and (_left > 0.0 or peek)
	var show := Look.fade(_show, news, delta)
	var there := Look.fade(_mark_show, mark != Vector2.INF and far_ > 6.0 and (news or far_ < CLOSE), delta)
	var to := mark.round() if mark != Vector2.INF else _mark
	if show != _show or there != _mark_show or there > 0.0 and to != _mark:
		queue_redraw()
	_show = show
	_mark_show = there
	_mark = to


func _draw() -> void:
	var t0 := Cost.begin()
	var k := Look.k(self)
	if _show > 0.0 and not _job.is_empty():
		var x := (Look.EDGE + 11.0) * k
		var y := (Look.EDGE + 52.0) * k
		Icons.draw(self, _job[0], Vector2(x, y), 11.0 * k, Color(Look.LOW if bool(_job[6]) else Look.INK, _show))
		x += 20.0 * k
		for i in int(_job[1]):             # a box each: sold, in a car, still about, gone
			var sold := i < int(_job[2])
			var car := i < int(_job[2]) + int(_job[3])
			var gone := i >= int(_job[2]) + int(_job[7])
			var r := Rect2(x, y - 5.0 * k, 10.0 * k, 10.0 * k)
			draw_rect(r.grow(1.0 * k), Color(0, 0, 0, 0.4 * _show))
			if sold or car:
				draw_rect(r, Color(Look.INK if sold else Look.GO, _show))
			else:
				draw_rect(r, Color(Look.LOW if gone else Look.INK, 0.7 * _show), false, 1.6 * k)
			x += 15.0 * k
		var sum := "$%d" % (int(_job[4]) if int(_job[2]) > 0 else int(_job[5]))
		Look.write(self, sum, Vector2(x + 6.0 * k, y + 6.5 * k), 19.0 * k, Color(Look.INK, _show))
		if float(_job[8]) != 0.0:          # by when: a clock, and that hour
			var late := float(_job[8]) < Clock.game_s
			x += (22.0 + sum.length() * 11.0) * k
			Icons.draw(self, "clock", Vector2(x, y), 8.0 * k, Color(Look.LOW if late else Look.INK, _show))
			if not late:
				Look.write(self, Chart.clock(float(_job[8])).get_slice(" ", 1), Vector2(x + 13.0 * k, y + 6.0 * k), 16.0 * k, Color(Look.INK, _show))
	if _mark_show > 0.0:
		diamond(self, _mark, k, _mark_show)
	Cost.end(&"hud", t0)


## Where to go, out there.
static func diamond(c: CanvasItem, at: Vector2, k: float, a: float) -> void:
	for q: Array in [[8.0, Color(0, 0, 0, 0.4 * a)], [6.0, Color(Look.GO, a)]]:
		var r: float = q[0] * k
		c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), q[1])
