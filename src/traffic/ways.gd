extends RefCounted
## Where traffic drives, worked out once from the road graph: a piece per lane from one stop line to the next, and a piece
## per turn through a junction. Which turns cross each other and who gives way are known beforehand.

const Graph := preload("res://src/roads/graph.gd")
const Humps := preload("res://src/roads/humps.gd")
const TABLE := "res://data/traffic.json"
const STEP := 2.0                  # m between the points of a turn
const SIDE := 2.2                  # m/s2 a driver takes bends at
const FAST := 30.0                 # m/s nobody is allowed to go
const WIDE := 2.5                  # m between two paths that don't touch
const RANKS := {"freeway": 4.0, "main": 3.0, "street": 2.0, "lane": 1.0, "alley": 0.0, "dirt": 0.0}

enum Rule { FREE, SIGNAL, STOP, YIELD }

class Piece:
	var id := 0
	var pts := PackedVector3Array()
	var cum := PackedFloat32Array()    # m from the start to each point
	var length := 0.0
	var speed := 12.0                  # m/s
	var next: Array[Piece] = []
	var turn := false                  # through a junction
	# A lane:
	var lane := -1
	var edge := -1
	var node := -1                     # the junction it leads to; a turn: the one it is in
	var rule := Rule.FREE              # at its end
	var stops_all := false             # and so do all the others
	var mouth := false                 # cars come into the map here
	var ends := false                  # and leave here
	var mind := 1.0
	var across := 0.0                  # m from here to the middle of the lane that comes the other way, 0 = there is none
	var other: Piece = null            # that lane
	var left: Piece = null             # the lanes beside it that go the same way
	var right: Piece = null
	var beside := 0.0                  # m to them
	var humps := PackedFloat32Array()  # m along, speed humps
	var slow := 5.0                    # m/s over them
	# A turn:
	var from: Piece = null
	var to: Piece = null
	var way := 0                       # -1 left, 0 straight on, 1 right
	var crosses: Array[Piece] = []
	var yields: Array[Piece] = []      # those of them that go first

	## [where, direction] at s m along.
	func at(s: float) -> Array:
		var i := clampi(cum.bsearch(s, false) - 1, 0, pts.size() - 2)
		var d := maxf(cum[i + 1] - cum[i], 0.001)
		var dir := (pts[i + 1] - pts[i]) / d
		return [pts[i] + dir * (s - cum[i]), dir]

	## m along it where it comes closest to a spot.
	func nearest(to_: Vector3) -> float:
		var least := INF
		var s := 0.0
		for k in pts.size() - 1:
			var on := Geometry3D.get_closest_point_to_segment(to_, pts[k], pts[k + 1])
			var d := on.distance_squared_to(to_)
			if d < least:
				least = d
				s = cum[k] + on.distance_to(pts[k])
		return s

var graph: Graph
var lanes: Array[Piece] = []
var turns: Array[Piece] = []
var mouths: Array[Piece] = []
var by_lane: Dictionary = {}
var at_node: Dictionary = {}           # node -> its turns
var _grid: Dictionary = {}             # 3 m squares -> points of the ways in them
var _net: AStar3D = null
var _shut := false                     # some of it was closed when we last looked
static var _table: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


func _init(g: Graph) -> void:
	graph = g
	for l in g.lanes.size():
		_lane(l)
	_side_by_side()
	for p in lanes:
		_turns_of(p)
	for p in lanes:
		p.ends = p.next.is_empty()
		p.rule = _rule(p)
	var free: Dictionary = {}          # crossings somebody may drive through
	for p in lanes:
		if p.rule != Rule.STOP:
			free[p.node] = true
	for p in lanes:
		p.stops_all = not free.has(p.node)
	for n: int in at_node:
		_crossings(at_node[n])


## Does traffic drive within `r` m of here? r up to 3.
func near(at: Vector3, r: float) -> bool:
	if _grid.is_empty():
		for list: Array in [lanes, turns]:
			for p: Piece in list:
				var s := 0.0
				while s < p.length:
					var q: Vector3 = p.at(s)[0]
					var key := Vector2i(floori(q.x / 3.0), floori(q.z / 3.0))
					if not _grid.has(key):
						_grid[key] = []
					(_grid[key] as Array).append(q)      # not a packed one: `as` makes a copy of those
					s += 1.5
	var c := Vector2i(floori(at.x / 3.0), floori(at.z / 3.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for q: Vector3 in _grid.get(c + Vector2i(dx, dz), []):
				if absf(q.y - at.y) < 2.5 and Vector2(q.x - at.x, q.z - at.z).length_squared() < r * r:
					return true
	return false


## [lane, m along it] of the one closest to a spot, not on a bridge above it. most: m/s, no faster road than that.
func closest(at: Vector3, but: Piece = null, most: float = INF) -> Array:
	var best: Array = []
	var least := INF
	for p in lanes:
		if p == but or p.ends or p.speed > most or p.pts[0].distance_to(at) > p.length + 90.0:
			continue
		var s := clampf(p.nearest(at), minf(6.0, p.length * 0.4), maxf(p.length - 9.0, p.length * 0.6))
		var on: Vector3 = p.at(s)[0]
		var d := on.distance_to(at) + absf(on.y - at.y) * 4.0
		if d < least:
			least = d
			best = [p, s]
	return best


## The lanes from the end of one to the end of another, both included, by turns there are: the map's own way may change lanes in
## a crossing or turn round on the spot, which nothing on the rails can do. Empty = there is none.
func way(from: Piece, to: int) -> PackedInt32Array:
	if not by_lane.has(to):
		return PackedInt32Array()
	if _net == null:
		_net = AStar3D.new()           # a lane is a point where it ends, and weighs more the slower it is
		for p in lanes:
			_net.add_point(p.id, p.pts[-1], maxf(FAST / p.speed, 1.0))
		for p in lanes:
			for n in p.next:
				_net.connect_points(p.id, n.to.id, false)
	if not graph.closed.is_empty() or _shut:
		_shut = not graph.closed.is_empty()
		for p in lanes:
			_net.set_point_disabled(p.id, graph.closed.has(p.edge))
		_net.set_point_disabled(from.id, false)
	var out := PackedInt32Array()
	for id in _net.get_id_path(from.id, (by_lane[to] as Piece).id):
		out.append(lanes[id].lane)
	return out


## Pieces point at each other, so they have to be let go by hand.
func close() -> void:
	for list: Array in [lanes, turns]:
		for p: Piece in list:
			p.next.clear()
			p.crosses.clear()
			p.yields.clear()
			p.from = null
			p.to = null
			p.other = null
			p.left = null
			p.right = null


## Lanes one can change to.
func _side_by_side() -> void:
	for p in lanes:
		var mine := (graph.edges[p.edge].lanes as Array).filter(func(l: int) -> bool: return int(graph.lanes[l].dir) == int(graph.lanes[p.lane].dir))
		var k := mine.find(p.lane)
		if k > 0:
			p.left = by_lane.get(mine[k - 1])
		if k < mine.size() - 1:
			p.right = by_lane.get(mine[k + 1])
		if mine.size() > 1:
			p.beside = absf(float(graph.lanes[mine[1]].offset) - float(graph.lanes[mine[0]].offset))


func _uses(edge: int) -> bool:
	var e := graph.edges[edge]
	return (table().classes as Dictionary).has(String(e.cls)) and String(e.deck) != "portal" and graph.drivable(edge) and not graph.closed.has(edge)


func _arms(n: int) -> Array:
	return (graph.nodes[n].edges as Array).filter(_uses)


## m between a junction's middle and the stop line of one of its arms, the way src/bake/road_bake.gd cuts and paints them.
func _back(edge: int, n: int, stops: bool) -> float:
	var e := graph.edges[edge]
	var key := "trim_a" if int(e.a) == n else "trim_b"
	if e.has(key):
		return float(e[key])
	var me := graph.heading(edge, n)
	var cut := 0.5
	var walks := 0
	for o: int in graph.nodes[n].edges:
		if not graph.drivable(o):
			continue
		walks += int(float(graph.edges[o].get("walk", 0.0)) > 0.0)
		if o == edge:
			continue
		var turn := me.angle_to(graph.heading(o, n))
		if turn < 2.75:
			cut = maxf(cut, (float(graph.edges[o].width) * 0.5 + float(e.width) * 0.5 * cos(turn)) / maxf(sin(turn), 0.35) + maxf(float(graph.edges[o].get("walk", 0.0)), 1.5))
	cut = clampf(cut, 0.5, float(e.length) * 0.4)
	if walks >= 3 and float(e.get("walk", 0.0)) > 0.0:
		cut += 5.0 if stops else 2.0
	return minf(cut, float(e.length) * 0.45)


func _lane(l: int) -> void:
	var lane := graph.lanes[l]
	var i := int(lane.edge)
	if not _uses(i):
		return
	var e := graph.edges[i]
	var row: Dictionary = table().classes[e.cls]
	var p := Piece.new()
	p.lane = l
	p.edge = i
	p.node = int(lane.to)
	p.mind = float(row.mind)
	var off := float(lane.offset)
	var two := not bool(e.get("oneway", false))
	if two and float(row.keep) > 0.0:
		off = minf(off, float(row.keep))
	p.across = off * 2.0 if two else 0.0
	var line: PackedVector3Array = (e.points as PackedVector3Array).duplicate()
	if int(lane.dir) < 0:
		line.reverse()
	line = _cut(line, _back(i, int(lane.from), false), _back(i, int(lane.to), true))
	for k in line.size():
		var a := line[maxi(k - 1, 0)]
		var b := line[mini(k + 1, line.size() - 1)]
		var d := ((b - a) * Vector3(1, 0, 1)).normalized()
		p.pts.append(line[k] + Vector3(-d.z, 0, d.x) * off)
	_measure(p)
	p.speed = minf(float(e.speed), _bend(p.pts))
	for s: float in e.get("humps", []):
		p.humps.append(p.nearest(Humps.spot(e, s)[0]))
		p.slow = float(Humps.rows()[e.cls].slow)
	p.humps.sort()
	p.id = lanes.size()
	p.mouth = _arms(int(lane.from)).size() < 2
	lanes.append(p)
	by_lane[l] = p
	if p.mouth:
		mouths.append(p)
	if two:
		for o: int in e.lanes:
			if by_lane.has(o) and int(graph.lanes[o].dir) != int(lane.dir):
				p.other = by_lane[o]
				p.other.other = p


static func _cut(line: PackedVector3Array, a: float, b: float) -> PackedVector3Array:
	for side in 2:
		var left := a if side == 0 else b
		while line.size() > 2 and line[0].distance_to(line[1]) <= left:
			left -= line[0].distance_to(line[1])
			line.remove_at(0)
		line[0] = line[0].move_toward(line[1], minf(left, line[0].distance_to(line[1]) * 0.9))
		line.reverse()
	return line


static func _measure(p: Piece) -> void:
	p.cum.clear()
	p.length = 0.0
	for k in p.pts.size():
		if k > 0:
			p.length += p.pts[k].distance_to(p.pts[k - 1])
		p.cum.append(p.length)


## m/s through the tightest bend of a line.
static func _bend(pts: PackedVector3Array) -> float:
	var v := 60.0
	for k in range(1, pts.size() - 1):
		var a := (pts[k] - pts[k - 1]) * Vector3(1, 0, 1)
		var b := (pts[k + 1] - pts[k]) * Vector3(1, 0, 1)
		var angle := a.angle_to(b)
		if angle > 0.01:
			v = minf(v, sqrt(SIDE * (a.length() + b.length()) * 0.5 / angle))
	return maxf(v, 3.5)


func _turns_of(p: Piece) -> void:
	var from := graph.lanes[p.lane]
	var e := graph.edges[p.edge]
	var mine := (e.lanes as Array).filter(func(l: int) -> bool: return int(graph.lanes[l].dir) == int(from.dir))
	var k := mine.find(p.lane)
	for m: int in from.next:
		var to: Piece = by_lane.get(m)
		if to == null or to.edge == p.edge:
			continue
		var theirs := (graph.edges[to.edge].lanes as Array).filter(func(l: int) -> bool: return int(graph.lanes[l].dir) == int(graph.lanes[m].dir))
		var j := theirs.find(m)
		# Lanes side by side go on side by side; from fewer to more and back it is the rightmost one.
		if (mine.size() == theirs.size() and j != k) or (mine.size() != theirs.size() and (k != mine.size() - 1 or j != theirs.size() - 1)):
			continue
		var t := Piece.new()
		t.turn = true
		t.node = p.node
		t.from = p
		t.to = to
		var a := p.pts[p.pts.size() - 1]
		var b := to.pts[0]
		var da := (p.pts[p.pts.size() - 1] - p.pts[p.pts.size() - 2]).normalized()
		var db := (to.pts[1] - to.pts[0]).normalized()
		var angle := Vector2(da.x, da.z).angle_to(Vector2(db.x, db.z))
		if absf(angle) > 2.6:
			continue
		t.way = 0 if absf(angle) < 0.5 else int(signf(angle))
		var reach := a.distance_to(b) * (0.36 if t.way == 0 else 0.40 + 0.12 * absf(angle) / 1.57)
		var n := maxi(ceili(a.distance_to(b) * 1.15 / STEP), 2)
		for i in n + 1:
			t.pts.append(a.bezier_interpolate(a + da * reach, b - db * reach, b, float(i) / n))
		_measure(t)
		t.speed = minf(minf(p.speed, to.speed) * 1.05, _bend(t.pts))
		t.id = turns.size()
		turns.append(t)
		p.next.append(t)
		t.next.append(to)
		if not at_node.has(p.node):
			at_node[p.node] = []
		(at_node[p.node] as Array).append(t)


func _rank(edge: int) -> float:
	var e := graph.edges[edge]
	return float(RANKS.get(String(e.cls), 0.0)) - (0.5 if e.has("trim_b") and float(e.width) < 6.0 or e.has("trim_a") and float(e.width) < 6.0 else 0.0)


func _rule(p: Piece) -> Rule:
	var n := graph.nodes[p.node]
	if not (n.signal as Dictionary).is_empty():
		return Rule.SIGNAL
	var arms := _arms(p.node)
	if arms.size() < 3:
		return Rule.FREE
	var most := 0.0
	var equal := 0
	for i: int in arms:
		most = maxf(most, _rank(i))
	for i: int in arms:
		equal += int(_rank(i) == most)
	if _rank(p.edge) < most:
		return Rule.YIELD if String(graph.edges[p.edge].cls) == "freeway" and most >= 4.0 else Rule.STOP
	if equal >= 4:
		return Rule.STOP
	# The stem of a T.
	return Rule.FREE if p.next.any(func(t: Piece) -> bool: return t.way == 0) or equal < 3 else Rule.STOP


func _crossings(list: Array) -> void:
	for a: Piece in list:
		for b: Piece in list:
			if a == b or a.from == b.from:
				continue
			if a.to == b.to or _touch(a.pts, b.pts):
				a.crosses.append(b)
				var first := false
				if a.from.rule == Rule.SIGNAL:
					first = a.way < 0 and b.way >= 0 and _facing(a, b)
				elif a.from.rule != Rule.FREE and b.from.rule == Rule.FREE:
					first = true
				elif a.from.rule == b.from.rule:
					first = a.way < 0 and b.way >= 0 and _facing(a, b)
				if first:
					a.yields.append(b)


static func _facing(a: Piece, b: Piece) -> bool:
	return (a.pts[1] - a.pts[0]).normalized().dot((b.pts[1] - b.pts[0]).normalized()) < -0.7


static func _touch(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	for p in a:
		for q in b:
			if Vector2(p.x - q.x, p.z - q.z).length_squared() < WIDE * WIDE:
				return true
	return false
