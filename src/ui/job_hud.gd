extends Control
## The smuggling job we are on: what and how much, where it goes, how far that is, a mark at the place itself, and what
## came of it. Redraws on change.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Cost := preload("res://src/core/cost.gd")
const INK := Color(0.92, 0.94, 0.92)
const GO := Color(1.0, 0.72, 0.28)
const LOW := Color(1.0, 0.45, 0.25)
const DARK := Color(0.02, 0.03, 0.03, 0.55)
const FEET := 3.28084
const WORDS := {"broke": "MONEY DOWN FIRST", "over": "JOB'S OFF", "van": "THE VAN IS GONE. JOB'S OFF", "dead": "NOBODY LEFT TO PAY YOU", "rested": "GOOD AS NEW. GAME SAVED", "wanted": "NOT WHILE THEY ARE LOOKING FOR YOU", "left": "PUT IN THE LOCKER"}

var runs: Runs = null
var _now: Array = []
var _note := ""
var _good := false
var _left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func note(what: String, sum: int) -> void:
	_good = what in ["paid", "took"]
	_note = "$%d" % sum if _good else String(WORDS.get(what, ""))
	_left = 4.0
	queue_redraw()


## Feet, then miles.
static func far(m: float) -> String:
	var ft := m * FEET
	return "%d FT" % (roundi(ft / 10.0) * 10) if ft < 1000.0 else "%.1f MI" % (ft / 5280.0)


## Where to now, world: the pier while there are cases left there, else the buyer.
static func goal(job: Dictionary) -> Vector3:
	var here := int(job.left) - int(job.aboard)
	return Vector3(float(job.px), float(job.py) + 1.0, float(job.pz)) if here > 0 and int(job.done) == 0 else Vector3(float(job.x), float(job.y) + 1.6, float(job.z))


## at: ours, world. mark: the goal on screen, or INF when it is behind us.
func tell(delta: float, at: Vector3, mark: Vector2) -> void:
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			queue_redraw()
	var now: Array = []
	if runs != null and not runs.job.is_empty():
		var j := runs.job
		var to := goal(j)
		now = [String(Loads.rows[j.goods].name), int(j.n), int(j.done), int(j.aboard), int(j.due), int(j.pay), String(Runs.table.drops[int(j.drop)].name), far(at.distance_to(to)), mark.round() if at.distance_to(to) > 6.0 else Vector2.INF, float(j.state), int(j.left)]
	if now != _now:
		_now = now
		queue_redraw()


func _draw() -> void:
	var t0 := Cost.begin()
	var k := Look.k(self)
	if not _now.is_empty():
		var x := 28.0 * k
		var y := 34.0 * k
		VFont.draw(self, Vector2(x, y), "%s TO %s" % [_now[0], _now[6]], 12 * k, INK, 1.5 * k)
		var w := 15.0 * k
		for i in int(_now[1]):             # a box each: sold, in a car, still about, gone
			var sold := i < int(_now[2])
			var car := i < int(_now[2]) + int(_now[3])
			var gone := i >= int(_now[2]) + int(_now[10])
			var r := Rect2(x + i * (w + 5 * k), y + 24 * k, w, 10 * k)
			draw_rect(r, INK if sold else (GO if car else DARK))
			draw_rect(r, Color(LOW, 0.7) if gone else INK, false, maxf(1.0, k))
		var t := "$%d SO FAR" % int(_now[4]) if int(_now[2]) > 0 else "PAYS $%d" % int(_now[5])
		VFont.draw(self, Vector2(x + int(_now[1]) * (w + 5 * k) + 8 * k, y + 24 * k), t, 10 * k, INK, 1.3 * k)
		if float(_now[9]) < 0.8 and int(_now[10]) > 0:
			VFont.draw(self, Vector2(x, y + 44 * k), "WORST CASE IS WORTH %d%% NOW" % roundi(float(_now[9]) * 100.0), 9 * k, LOW, 1.2 * k)
		var m: Vector2 = _now[8]
		if m != Vector2.INF:
			var r := 7.0 * k
			draw_colored_polygon(PackedVector2Array([m + Vector2(0, -r), m + Vector2(r, 0), m + Vector2(0, r), m + Vector2(-r, 0)]), GO)
			var d := String(_now[7])
			VFont.draw(self, m + Vector2(-VFont.width(d, 9 * k) * 0.5, 13 * k), d, 9 * k, INK, 1.3 * k)
	if _left > 0.0 and _note != "":
		var h := (34.0 if _good else 20.0) * k
		VFont.draw(self, Vector2((size.x - VFont.width(_note, h)) * 0.5, size.y * 0.24), _note, h, GO if _good else LOW, 2.6 * k)
	Cost.end(&"hud", t0)
