extends RefCounted
## Turn by turn along a way: what comes next, when it is time to say so, and what the road allows. Works on any machine and
## keeps nothing but the way it was given. src/view/lookout.gd feeds it, src/ui/minimap.gd shows it, src/view/gps_voice.gd
## says it. The words are data/gps.json's.

const Graph := preload("res://src/roads/graph.gd")
const Streets := preload("res://src/roads/streets.gd")
const PATH := "res://data/gps.json"
const LOOK := 45.0                 # m between two looks at what kind of road the way is on
const SAME := 60.0                 # m within which a ramp and a turn are one and the same
const FAR_S := 15.0                # s before a turn it is said the first time
const FAR_M := 170.0               # m, at least
const NEAR_S := 3.6                # and again
const NEAR_M := 32.0
const THERE := 26.0                # m to the end that count as there
const PACE := 0.72                 # of the limit one keeps to, with lights and corners

static var _table: Dictionary = {}
var steps: Array = []              # {left: m to the end there, kind, street}, the next one first; the last is "arrive"
var speed := 11.0                  # m/s allowed along it, on the average
var back := false                  # it starts behind us
var _said: Dictionary = {}         # step -> 1 the first time, 2 both
var _open := false                 # nothing said about this way yet
var _again := false
var _end := Vector3.INF
var _goal := Vector3.INF           # where we really want to: not on the road
var _along := Vector3.ZERO         # which way it leaves


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_table.erase("_schema")
	return _table


## A new way, or the same goal by another one.
func start(g: Graph, way: PackedVector3Array, heading: Vector3, again: bool) -> void:
	steps = plan(g, way) if way.size() > 1 else []
	_said.clear()
	_open = way.size() > 1
	_again = again
	back = false
	if way.size() < 2:
		return
	_end = way[-1]
	_along = (Streets._spot(way, 9.0) - way[0]) * Vector3(1, 0, 1)
	back = heading.length() > 0.1 and _along.normalized().dot(heading.normalized()) < -0.3
	var s := 0.0
	var n := 0
	for i in range(0, way.size() - 1, maxi(way.size() / 12, 1)):
		var on := Streets.nearest(g, way[i].lerp(way[i + 1], 0.5))
		if not on.is_empty():
			s += float(g.edges[int(on.edge)].speed)
			n += 1
	speed = s / maxi(n, 1)


## Every turn of a way, ramps told apart from corners.
static func plan(g: Graph, way: PackedVector3Array) -> Array:
	var out: Array = []
	for t: Array in Streets.turns(g, way):
		out.append({"left": float(t[0]), "kind": String(t[1]).to_lower().replace(" ", "_"), "street": String(t[2])})
	var total := Graph.length_of(way)
	var was := ""
	var s := 0.0
	while s < total:
		var at := Streets._spot(way, s)
		var on := Streets.nearest(g, at)
		var fast := "" if on.is_empty() else ("freeway" if String(g.edges[int(on.edge)].cls) == "freeway" else "street")
		if was != "" and fast != "" and fast != was:
			var left := total - s
			var kind := "ramp" if fast == "freeway" else "exit"
			var street := Streets.street(g, Streets._spot(way, minf(s + 30.0, total)))
			var same := out.filter(func(x: Dictionary) -> bool: return absf(float(x.left) - left) < SAME)
			if same.is_empty():
				out.append({"left": left, "kind": kind, "street": street})
			elif kind == "ramp":
				same[0].kind = "ramp"
				same[0].street = street
		was = fast if fast != "" else was
		s += LOOK
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.left) > float(b.left))
	out.append({"left": 0.0, "kind": "arrive", "street": ""})
	return out


## What comes next from `left` m before the end: {kind, street, far: m to it, then: the kind right after it or ""}, {} without a way.
func next(left: float) -> Dictionary:
	if back:
		return {"kind": "back", "street": "", "far": 0.0, "then": ""}
	for i in steps.size():
		if float(steps[i].left) < left - 4.0 or i == steps.size() - 1:
			var far := maxf(left - float(steps[i].left), 0.0)
			var close: bool = i + 1 < steps.size() and float(steps[i].left) - float(steps[i + 1].left) < 90.0
			return {"kind": steps[i].kind, "street": steps[i].street, "far": far, "then": steps[i + 1].kind if close else "", "i": i}
	return {}


## Every frame at the wheel. Returns what there is to say now, "" for nothing.
func update(left: float, at: Vector3, heading: Vector3, v: float) -> String:
	if steps.is_empty():
		return ""
	var says: Dictionary = table().says
	if back and heading.length() > 0.1 and _along.normalized().dot(heading.normalized()) > 0.2:
		back = false
	if _open:
		_open = false
		if back:
			return String(says.back)
		if _again:
			return String(says.again)
	if back:
		return ""
	var n := next(left)
	if n.is_empty():
		return ""
	var i := int(n.i)
	var far := float(n.far)
	var told := int(_said.get(i, 0))
	var last: bool = n.kind == "arrive"
	if last and far < THERE and told < 2:
		_said[i] = 2
		return String(says.arrive).format({"side": String((says.sides as Dictionary)[_side(at, heading)])})
	if last:
		return ""
	if far < maxf(NEAR_M, v * NEAR_S) and told < 2:
		_said[i] = 2
		var t := _turn(n)
		if n.then != "" and n.then != "arrive":
			t += String(says.then).format({"turn": String((says.turns as Dictionary)[n.then]).format({"street": ""}).strip_edges()})
		return t.left(1).to_upper() + t.substr(1) + "."
	if far < maxf(FAR_M, v * FAR_S) and told < 1 and far > maxf(NEAR_M, v * NEAR_S) * 1.5:
		_said[i] = 1
		return String(says.far).format({"far": spoken(far), "turn": _turn(n)})
	return ""


func _turn(n: Dictionary) -> String:
	var says: Dictionary = table().says
	return String((says.turns as Dictionary)[n.kind]).format({"street": String(says.onto).format({"street": n.street}) if n.street != "" else ""})


## Which side of the road the end is on, for whoever comes along it.
func _side(at: Vector3, heading: Vector3) -> String:
	var to := (_goal if _goal != Vector3.INF else _end) - at
	var by := heading.normalized().cross(to * Vector3(1, 0, 1)).y
	return "" if heading.length() < 0.1 or absf(by) < 4.0 else ("left" if by > 0.0 else "right")

func aim(goal: Vector3) -> void:
	_goal = goal


## m/s everybody keeps to on the road under us, 0 off it.
static func limit(g: Graph, at: Vector3) -> float:
	var on := Streets.nearest(g, at)
	return float(g.edges[int(on.edge)].speed) if not on.is_empty() and float(on.off) < 14.0 else 0.0


## The figure on the sign: mph, in fives.
static func sign_of(v: float) -> int:
	return roundi(v * 2.236936 / 5.0) * 5


## s it still takes.
func takes(left: float) -> float:
	return left / maxf(speed * PACE, 1.0)


static func spoken(m: float) -> String:
	var feet := m * 3.281
	if feet < 950.0:
		return "%d feet" % (maxi(roundi(feet / 100.0), 1) * 100)
	var miles := m / 1609.344
	return "a quarter mile" if miles < 0.36 else ("half a mile" if miles < 0.7 else ("one mile" if miles < 1.3 else "%d miles" % roundi(miles)))


## On a small screen.
static func written(m: float) -> String:
	var feet := m * 3.281
	return "%d FT" % (roundi(feet / 50.0) * 50) if feet < 950.0 else "%.1f MI" % (m / 1609.344)
