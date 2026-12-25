extends RefCounted
## Where people walk: a line down every sidewalk, crossings at every junction, and a way in to each front door and bench.
## Made from the road graph and the baked map's places.json, the same on every machine. World coordinates.

const Graph := preload("res://src/roads/graph.gd")
const LIFT := 0.14                 # m the paving is above the road
const ALONG := 0.61                # how far across the sidewalk the line runs, from the curb: between the lamps and the tables of the cafes
const DEEP := 0.55                 # m behind its front that a doorway swallows someone
const FRONT := 1.9                 # m from the houses where there is no sidewalk
const ELBOW := 0.42                # m past something, from its edge to the line
const ROUND := {"lamp": 0.2, "bench": 0.35, "hydrant": 0.2, "bin": 0.32, "newsbox": 0.32, "mailbox": 0.36, "table": 0.42, "chair": 0.3, "shelter": 0.62, "plant": 0.4, "signal": 0.2, "powerpole": 0.24, "powerpole_can": 0.24, "stop": 0.1,
	"meter": 0.08, "dumpster": 0.8, "barrel": 0.4, "crate": 0.45, "pallet": 0.7,
	"payphone": 0.32, "vending": 0.45, "icebox_big": 0.45, "gascage": 0.4, "bikerack": 0.15, "aboard": 0.32, "utility": 0.3, "bollard": 0.12, "drum": 0.3, "cart": 0.45, "mattress": 0.8,
	"couch": 0.45, "oldtv": 0.36, "tires": 0.36, "milkcrate": 0.2, "bucket": 0.15, "cinder": 0.24, "cardbed": 0.6, "tent": 0.95, "firebarrel": 0.34, "wheelie_blue": 0.36, "wheelie_green": 0.36,
	"toilet_box": 0.62, "foodcart": 0.45, "flowers": 0.42, "produce": 0.45, "umbrella": 0.25, "kiosk": 0.6, "genset": 0.45, "worklight": 0.28, "fencing": 0.15, "sandpile": 0.7, "ladder": 0.3,
	"gumball": 0.18, "shoebox": 0.4, "stool_out": 0.2, "ashcan": 0.16, "mannequin": 0.2, "bag": 0.25, "box": 0.25, "cart_dog": 0.4, "cart_coffee": 0.4, "cart_taco": 0.4}
const LONG := {"bench": 0.6, "shelter": 1.25, "icebox_big": 0.45, "gascage": 0.4, "bikerack": 0.65, "couch": 0.55, "foodcart": 0.4, "flowers": 0.4, "produce": 0.4, "kiosk": 0.6, "fencing": 1.05, "cart_dog": 0.6, "cart_coffee": 0.6, "cart_taco": 0.6}
const BLOCK := 170.0
const REACH := 32.0                # m from a sidewalk that a bench may be

class Link:
	var a := 0                     # points
	var b := 0
	var edge := -1                 # a crossing: the arm it goes over
	var node := -1                 #   at this junction

var graph: Graph
var at := PackedVector3Array()     # every point
var doors: Array = []              # as in places.json
var seats: Array = []
var door_at: PackedInt32Array = []     # door -> the point on the sidewalk in front of it, -1 = none
var seat_at: PackedInt32Array = []
var cross: Dictionary = {}         # Vector2i(lower point, higher point) -> Link
var corners := 0                   # the points below this are street corners
var _star := AStar3D.new()
var _by_block: Dictionary = {}     # squares of BLOCK m -> the corners in them
var _corner: Dictionary = {}       # Vector3i(node, edge, side) -> point; side 1 = on the right going away from the node


## blocks: [x, z, radius] of what stands about and doesn't move by itself.
func _init(g: Graph, p_doors: Array, p_seats: Array, blocks: Array = []) -> void:
	graph = g
	doors = p_doors
	seats = p_seats
	var lines: Array = []              # [point a, point b, [[t, point], ...]]
	for n in graph.nodes.size():
		_corners_of(n)
	corners = at.size()
	var by: Dictionary = {}            # 32 m squares -> the blocks in them
	for b: Array in blocks:
		var c := Vector2i(floori(float(b[0]) / 32.0), floori(float(b[1]) / 32.0))
		if not by.has(c):
			by[c] = []
		(by[c] as Array).append(b)
	for n in graph.nodes.size():
		var c := Vector2i(floori(graph.nodes[n].pos.x / 32.0), floori(graph.nodes[n].pos.z / 32.0))
		var near: Array = []
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				near.append_array(by.get(c + Vector2i(dx, dz), []))
		_to_the_paint(n, lines, near)
		_over(n)
	for e in graph.edges.size():
		if not _walked(e):
			continue
		var a := int(graph.edges[e].a)
		var b := int(graph.edges[e].b)
		for side: int in [-1, 1]:
			var from: int = _corner.get(Vector3i(a, e, side), -1)
			var to: int = _corner.get(Vector3i(b, e, -side), -1)
			if from >= 0 and to >= 0 and from != to:
				lines.append([from, to, _heights(e, from, to)])
	_around(lines, blocks)
	corners_by(Vector3.ZERO)           # sorted now: later several threads ask at once
	door_at = _join(lines, doors, 14.0, true)
	_rows(lines)
	seat_at = _join(lines, seats, REACH, false)
	for l: Array in lines:
		var list: Array = l[2]
		list.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
		var last := int(l[0])
		for s: Array in list:
			_tie(last, int(s[1]))
			last = int(s[1])
		_tie(last, int(l[1]))


func _walked(e: int) -> bool:
	return float(graph.edges[e].get("walk", 0.0)) > 0.0


func _add(p: Vector3) -> int:
	at.append(p)
	_star.add_point(at.size() - 1, p)
	return at.size() - 1


func _tie(a: int, b: int) -> void:
	if a != b:
		_star.connect_points(a, b)


## m from the middle of a road to the line people walk.
func _off(e: int) -> float:
	return float(graph.edges[e].width) * 0.5 + float(graph.edges[e].walk) * ALONG


func _corners_of(n: int) -> void:
	var arms: Array = (graph.nodes[n].edges as Array).filter(_walked)
	if arms.is_empty():
		return
	var pos: Vector3 = graph.nodes[n].pos + Vector3.UP * LIFT
	var way: Dictionary = {}
	for e: int in arms:
		way[e] = (graph.heading(e, n) * Vector3(1, 0, 1)).normalized()
	arms.sort_custom(func(x: int, y: int) -> bool: return atan2(way[x].z, way[x].x) < atan2(way[y].z, way[y].x))
	if arms.size() == 1:
		for side: int in [-1, 1]:
			_corner[Vector3i(n, arms[0], side)] = _add(pos + _right(way[arms[0]]) * side * _off(arms[0]))
		return
	for k in arms.size():
		var e: int = arms[k]
		var f: int = arms[(k + 1) % arms.size()]
		# Between two arms: where their lines meet. Seen from above angles grow to the right (x east, z south).
		var a: Vector3 = way[e]
		var b: Vector3 = way[f]
		var turn := fposmod(atan2(b.z, b.x) - atan2(a.z, a.x), TAU)
		var p := pos + _right(a) * _off(e)
		if absf(sin(turn)) > 0.4:
			p = pos + (a * _off(f) + b * _off(e)) / sin(turn)
		var i := _add(p)
		_corner[Vector3i(n, e, 1)] = i
		_corner[Vector3i(n, f, -1)] = i


## Crosswalks are painted a few meters up each arm (src/bake/road_bake.gd): from the corner along the curb to there.
func _to_the_paint(n: int, lines: Array, blocks: Array) -> void:
	var arms: Array = (graph.nodes[n].edges as Array).filter(_walked)
	if arms.size() < 3:
		return
	var mid: Vector3 = graph.nodes[n].pos
	var near := blocks.filter(func(b: Array) -> bool: return absf(float(b[0]) - mid.x) < 32.0 and absf(float(b[1]) - mid.z) < 32.0)
	for e: int in arms:
		var road := graph.edges[e]
		if float(road.width) < 8.0:
			continue
		var out := (graph.heading(e, n) * Vector3(1, 0, 1)).normalized()
		var far := _painted(e, n)
		var pts: PackedVector3Array = road.points
		if int(road.b) == n:
			pts = pts.duplicate()
			pts.reverse()
		for side: int in [-1, 1]:
			var i: int = _corner[Vector3i(n, e, side)]
			var on := (at[i] - (graph.nodes[n].pos as Vector3)).dot(out)
			if far - on < 0.6:
				continue
			var p := at[i] + out * (far - on)
			# Anywhere on the bars, but not where a tree stands on the curb.
			var best := 0.0
			var least := INF
			for o: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.1, -1.1]:
				var cost := absf(o) * 0.1
				for b: Array in near:
					cost += maxf(float(b[2]) + 0.42 - Vector2(float(b[0]) - p.x - out.x * o, float(b[1]) - p.z - out.z * o).length(), 0.0) * 10.0
				if cost < least:
					least = cost
					best = o
			p += out * best
			p.y = _up(pts, far + best) + LIFT
			var j := _add(p)
			lines.append([i, j, []])
			_corner[Vector3i(n, e, side)] = j


## m from the junction to the middle of the bars.
func _painted(e: int, n: int) -> float:
	var me := graph.heading(e, n)
	var road := graph.edges[e]
	var cut := 0.5
	for o: int in graph.nodes[n].edges:
		var turn := me.angle_to(graph.heading(o, n))
		if o != e and turn < 2.75:
			cut = maxf(cut, (float(graph.edges[o].width) * 0.5 + float(road.width) * 0.5 * cos(turn)) / maxf(sin(turn), 0.35) + maxf(float(graph.edges[o].get("walk", 0.0)), 1.5))
	return clampf(float(road.get("trim_a" if int(road.a) == n else "trim_b", cut)), 0.5, float(road.length) * 0.4) + 1.8


static func _up(pts: PackedVector3Array, m: float) -> float:
	for k in range(1, pts.size()):
		var d := pts[k].distance_to(pts[k - 1])
		if m <= d or k == pts.size() - 1:
			return lerpf(pts[k - 1].y, pts[k].y, clampf(m / maxf(d, 0.001), 0.0, 1.0))
		m -= d
	return pts[0].y


func _over(n: int) -> void:
	var arms: Array = (graph.nodes[n].edges as Array).filter(_walked)
	if arms.size() < 2:
		return
	for e: int in arms:
		var i: int = _corner[Vector3i(n, e, -1)]
		var j: int = _corner[Vector3i(n, e, 1)]
		if i == j or cross.has(Vector2i(mini(i, j), maxi(i, j))):
			continue
		var l := Link.new()
		l.a = i
		l.b = j
		l.edge = e
		l.node = n
		cross[Vector2i(mini(i, j), maxi(i, j))] = l
		_star.connect_points(i, j)


## Doors that look out on open ground instead of a sidewalk: people walk along the front of the houses, and from the ends of
## each row over to the street.
func _rows(lines: Array) -> void:
	var left: Array = range(doors.size()).filter(func(i: int) -> bool: return door_at[i] < 0)
	left.sort_custom(func(a: int, b: int) -> bool: return float(doors[a].z) < float(doors[b].z))
	while not left.is_empty():
		var row: Array = [left.pop_front()]
		for i: int in left.duplicate():
			var last := door(row[-1])
			var step := door(i) - last
			if absf(float(doors[i].yaw) - float(doors[row[0]].yaw)) < 0.1 and absf(step.dot(before(i, 1.0) - door(i))) < 1.0 and step.length() < 60.0 and not _street_between(lines, last, door(i)):
				row.append(i)
				left.erase(i)
		var ends: Array = []
		for i: int in row:
			door_at[i] = _add(before(i, FRONT))
		for k in range(1, row.size()):
			_tie(door_at[row[k - 1]], door_at[row[k]])
		for i: int in ([row[0], row[-1]] if row.size() > 1 else [row[0]]):
			var p := at[door_at[i]]
			ends.append({"x": p.x, "y": p.y, "z": p.z, "yaw": doors[i].yaw})
		var to := _join(lines, ends, 48.0, false)
		for k in ends.size():
			if to[k] >= 0 and at[to[k]].distance_to(door(row[0] if k == 0 else row[-1])) < 170.0:
				_tie(door_at[row[0] if k == 0 else row[-1]], to[k])


func _street_between(lines: Array, a: Vector3, b: Vector3) -> bool:
	for l: Array in lines:
		var p := at[int(l[0])]
		var q := at[int(l[1])]
		if Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(p.x, p.z), Vector2(q.x, q.z)) != null:
			return true
	return false


static func _right(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0.0, d.x)


## Points where the slope of a street changes, so nobody walks through the ground.
func _heights(e: int, from: int, to: int) -> Array:
	var out: Array = []
	var a := at[from]
	var b := at[to]
	var way := (b - a) * Vector3(1, 0, 1)
	var long := way.length()
	way /= long
	var pts: PackedVector3Array = graph.edges[e].points
	var last := INF
	for i in range(1, pts.size() - 1):
		var t := (pts[i] - a).dot(way)
		if t < 1.0 or t > long - 1.0:
			continue
		var up := pts[i].y - pts[i - 1].y
		var on := pts[i + 1].y - pts[i].y
		if absf(up / maxf(pts[i].distance_to(pts[i - 1]), 0.1) - on / maxf(pts[i + 1].distance_to(pts[i]), 0.1)) > 0.004 or absf(t - last) > 60.0:
			var p := a + way * t
			p.y = pts[i].y + LIFT
			out.append([t, _add(p)])
			last = t
	return out


## A street corner between `near` and `far` m from there, -1 = none came up.
func corner_by(here: Vector3, near: float, far: float, r: RandomNumberGenerator) -> int:
	var some := corners_by(here)
	for tries in 12 if not some.is_empty() else 0:
		var i := some[r.randi() % some.size()]
		var m := at[i].distance_to(here)
		if m > near and m < far:
			return i
	return -1


## What people walk round, from the baked map's list of props and blocks: [x, z, radius].
static func blocks_of(places: Dictionary) -> Array:
	var out: Array = (places.get("blocks", []) as Array).duplicate()
	for p: Array in places.get("props", []):
		var r := float(ROUND.get(String(p[0]), 0.0))
		if r <= 0.0:
			continue
		var wide := float(LONG.get(String(p[0]), 0.0))
		var yaw := float(p[4])
		for k: float in ([-1.0, 0.0, 1.0] if wide > 0.0 else [0.0]):
			out.append([float(p[1]) + cos(yaw) * wide * k, float(p[3]) - sin(yaw) * wide * k, r])
	return out


## Bends the lines round what stands in them.
func _around(lines: Array, blocks: Array) -> void:
	var grid: Dictionary = {}
	for b: Array in blocks:
		var c := Vector2i(floori(float(b[0]) / 16.0), floori(float(b[1]) / 16.0))
		if not grid.has(c):
			grid[c] = []
		(grid[c] as Array).append(b)
	for l: Array in lines:
		var a := at[int(l[0])]
		var b := at[int(l[1])]
		var way := (b - a) * Vector3(1, 0, 1)
		var long := way.length()
		way /= long
		var side := _right(way)
		var hit: Array = []            # [from, to, low, high]: what it takes up along and across
		var seen: Dictionary = {}
		for s in range(0, int(long) + 9, 8):
			var p := a + way * minf(s, long)
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var c := Vector2i(floori(p.x / 16.0) + dx, floori(p.z / 16.0) + dz)
					if seen.has(c):
						continue
					seen[c] = true
					for k: Array in grid.get(c, []):
						var to := Vector3(float(k[0]) - a.x, 0, float(k[1]) - a.z)
						var t := to.dot(way)
						var o := to.dot(side)
						var r := float(k[2]) + ELBOW
						if t > 0.5 and t < long - 0.5 and absf(o) < 2.4:
							hit.append([t - r, t + r, o - r, o + r])
		hit.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
		var bends: Array = []          # [from, to, offset]
		var i := 0
		while i < hit.size():
			var till := float(hit[i][1])
			var j := i + 1
			while j < hit.size() and float(hit[j][0]) < till + 1.0:
				till = maxf(till, float(hit[j][1]))
				j += 1
			var best := 0.0
			var least := INF
			for n in 27:
				var o := (n - 13) * 0.1
				var into := 0.0        # squeezing past is better than nothing
				for k in range(i, j):
					into += maxf(minf(o - float(hit[k][2]), float(hit[k][3]) - o), 0.0)
				var cost := absf(o) + into * 40.0
				if cost < least:
					least = cost
					best = o
			if absf(best) > 0.05:
				bends.append([maxf(float(hit[i][0]), 0.6), minf(till, long - 0.6), best])
			i = j
		var fresh: Array = []
		for k: Array in bends:
			for s: Array in l[2]:
				if float(s[0]) > float(k[0]) and float(s[0]) < float(k[1]):
					at[int(s[1])] += side * float(k[2])
					_star.set_point_position(int(s[1]), at[int(s[1])])
			for t: float in [float(k[0]), float(k[1])]:
				var p := a + way * t + side * float(k[2])
				p.y = _on(l, t).y
				fresh.append([t, p])
			# Straight again before and after.
			for t: float in [float(k[0]) - 1.4, float(k[1]) + 1.4]:
				if t > 0.3 and t < long - 0.3 and not bends.any(func(o: Array) -> bool: return t > float(o[0]) - 1.0 and t < float(o[1]) + 1.0):
					var p := a + way * t
					p.y = _on(l, t).y
					fresh.append([t, p])
		for f: Array in fresh:
			(l[2] as Array).append([f[0], _add(f[1])])


## A point on the nearest line for each of these. Doors only take a line that is in front of them.
func _join(lines: Array, list: Array, reach: float, front: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	var by: Dictionary = {}            # 64 m squares -> the lines within reach of them, in their order
	for l: Array in lines:
		var a := at[int(l[0])]
		var b := at[int(l[1])]
		for x in range(floori((minf(a.x, b.x) - reach) / 64.0), floori((maxf(a.x, b.x) + reach) / 64.0) + 1):
			for z in range(floori((minf(a.z, b.z) - reach) / 64.0), floori((maxf(a.z, b.z) + reach) / 64.0) + 1):
				if not by.has(Vector2i(x, z)):
					by[Vector2i(x, z)] = []
				(by[Vector2i(x, z)] as Array).append(l)
	for d: Dictionary in list:
		var p := Vector3(float(d.x), float(d.y), float(d.z))
		var best := reach
		var on: Array = []
		var t := 0.0
		for l: Array in by.get(Vector2i(floori(p.x / 64.0), floori(p.z / 64.0)), []):
			var a := at[int(l[0])] * Vector3(1, 0, 1)
			var b := at[int(l[1])] * Vector3(1, 0, 1)
			var q := Geometry3D.get_closest_point_to_segment(p * Vector3(1, 0, 1), a, b)
			var to := q - p * Vector3(1, 0, 1)
			if to.length() >= best or absf(at[int(l[0])].y - p.y) + absf(at[int(l[1])].y - p.y) > 16.0:
				continue
			if front and to.normalized().dot(Vector3(sin(float(d.yaw)), 0, cos(float(d.yaw)))) < 0.7:
				continue
			best = to.length()
			on = l
			t = a.distance_to(q)
		if on.is_empty():
			out.append(-1)
			continue
		var i := _add(_on(on, t))
		(on[2] as Array).append([t, i])
		out.append(i)
	return out


## The line itself, t m along it, bends and slopes and all.
func _on(l: Array, t: float) -> Vector3:
	var a := at[int(l[0])]
	var b := at[int(l[1])]
	var t0 := 0.0
	var t1 := Vector2(a.x - b.x, a.z - b.z).length()
	for s: Array in l[2]:
		var k := float(s[0])
		if k <= t and k >= t0:
			t0 = k
			a = at[int(s[1])]
	for s: Array in l[2]:
		var k := float(s[0])
		if k >= t and k <= t1 and int(s[1]) != -1:
			t1 = k
			b = at[int(s[1])]
	return a.lerp(b, clampf((t - t0) / maxf(t1 - t0, 0.01), 0.0, 1.0))


# ------------------------------------------------------------------------------------------------------------ what people ask
func door(i: int) -> Vector3:
	return Vector3(float(doors[i].x), float(doors[i].y), float(doors[i].z))


## Out of the door, in m: 0 = on the threshold.
func before(i: int, m: float) -> Vector3:
	var yaw := float(doors[i].yaw)
	return door(i) + Vector3(sin(yaw), 0, cos(yaw)) * m


func seat(i: int) -> Vector3:
	return Vector3(float(seats[i].x), float(seats[i].y), float(seats[i].z))


func nearest(p: Vector3) -> int:
	return _star.get_closest_point(p)


## m to the next place where people walk.
func off(p: Vector3) -> float:
	return p.distance_to(_star.get_closest_position_in_segment(p)) if at.size() > 1 else INF


## The points from one to another, both included. Empty: no way.
func route(from: int, to: int) -> PackedInt64Array:
	return _star.get_id_path(from, to)


## The same net once more, for somebody who looks for ways on another thread.
func another_net() -> AStar3D:
	var net := AStar3D.new()
	net.reserve_space(at.size())
	for i in at.size():
		net.add_point(i, at[i])
	for i in at.size():
		for k: int in _star.get_point_connections(i):
			if k > i:
				net.connect_points(i, k)
	return net


## The crossing between two points, or null on a sidewalk.
func crossing(a: int, b: int) -> Link:
	return cross.get(Vector2i(mini(a, b), maxi(a, b)))


## The street corners within a few blocks, and some more.
func corners_by(p: Vector3) -> PackedInt32Array:
	if _by_block.is_empty():
		for i in corners:
			var c := Vector2i(floori(at[i].x / BLOCK), floori(at[i].z / BLOCK))
			if not _by_block.has(c):
				_by_block[c] = PackedInt32Array()
			_by_block[c].append(i)
	var out := PackedInt32Array()
	var c := Vector2i(floori(p.x / BLOCK), floori(p.z / BLOCK))
	for x in range(-1, 2):
		for z in range(-1, 2):
			out.append_array(_by_block.get(c + Vector2i(x, z), PackedInt32Array()))
	return out


func length(ids: PackedInt64Array) -> float:
	var sum := 0.0
	for k in range(1, ids.size()):
		sum += at[ids[k]].distance_to(at[ids[k - 1]])
	return sum


## May someone who needs `s` seconds step off the curb now? With lights: only while the cars there have red, and long enough.
func walk_sign(l: Link, time: float, s: float) -> bool:
	if (graph.nodes[l.node].signal as Dictionary).is_empty():
		return true
	for k: float in [0.0, 0.5, 1.0]:
		if graph.light(l.node, l.edge, time + s * k) != Graph.Light.RED:
			return false
	return true
