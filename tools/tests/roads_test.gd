extends "res://tools/tests/test_base.gd"
## The road graph: lanes, reachability, routes, signals, closures. On a made-up 1,000-junction city and on Skerrow.

const Graph := preload("res://src/roads/graph.gd")
const MapSource := preload("res://src/bake/map_source.gd")
const Grid := preload("res://src/bake/ground_grid.gd")
const Roads := preload("res://src/bake/road_bake.gd")
const Cells := preload("res://src/world/cells.gd")


func _ready() -> void:
	var city := _city(40, 25)
	_whole(city, "city")
	_routes(city)
	_signals(city)
	var src: MapSource = MapSource.from_layout("skerrow", "res://assets/maps/skerrow/layout.json")
	_whole(src.graph, "Skerrow")
	_ground(src)
	done("ROADS")


func _city(w: int, d: int) -> Graph:
	var g := Graph.new()
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for z in d:
		for x in w:
			g.add_node(Vector3(x * 100.0 + r.randf_range(-20, 20), 0.0, z * 90.0 + r.randf_range(-20, 20)))
	var cut: Dictionary = {}           # some streets are missing, but never two at one junction
	for z in d:
		for x in w:
			var n := z * w + x
			for to: int in [n + 1 if x < w - 1 else -1, n + w if z < d - 1 else -1]:
				if to < 0:
					continue
				if r.randf() < 0.1 and x > 0 and z > 0 and x < w - 2 and z < d - 2 and not cut.has(n) and not cut.has(to):
					cut[n] = true
					cut[to] = true
					continue
				var a: Vector3 = g.nodes[n].pos
				var b: Vector3 = g.nodes[to].pos
				g.add_edge(n, to, "main" if z % 5 == 0 and to == n + 1 or x % 5 == 0 and to == n + w else "street", PackedVector3Array([a, a.lerp(b, 0.5) + Vector3(0, 0, 3), b]))
	g.finish()
	return g


## Every lane leads somewhere and all of them can be reached from any one; ends are only where they are marked.
func _whole(g: Graph, what: String) -> void:
	var stuck := 0
	for l: Dictionary in g.lanes:
		stuck += int((l.next as PackedInt32Array).is_empty())
	check(stuck == 0, "%s: every lane leads on (%d don't)" % [what, stuck])
	var unmarked := 0
	for n: Dictionary in g.nodes:
		unmarked += int((n.edges as Array).size() == 1 and not bool(n.dead_end))
	check(unmarked == 0, "%s: no unmarked dead ends (%d)" % [what, unmarked])
	var seen := {0: true}
	var todo: Array = [0]
	while not todo.is_empty():
		for m: int in g.lanes[int(todo.pop_back())].next as PackedInt32Array:
			if not seen.has(m):
				seen[m] = true
				todo.append(m)
	note("%s: %d junctions, %d roads, %d lanes, %d reachable" % [what, g.nodes.size(), g.edges.size(), g.lanes.size(), seen.size()])
	check(seen.size() == g.lanes.size(), "%s: every lane is reachable (%d of %d)" % [what, seen.size(), g.lanes.size()])


func _routes(g: Graph) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	g.route(0, 1)                      # builds the router once
	var ms := PackedFloat32Array()
	var broken := 0
	for k in 300:
		var a := r.randi() % g.lanes.size()
		var b := r.randi() % g.lanes.size()
		var t := Time.get_ticks_usec()
		var way := g.route(a, b)
		ms.append((Time.get_ticks_usec() - t) / 1000.0)
		broken += int(way.is_empty() or way[0] != a or way[way.size() - 1] != b)
		for i in way.size() - 1:
			broken += int(int(g.lanes[way[i]].to) != int(g.lanes[way[i + 1]].from))
	var sorted := ms.duplicate()
	sorted.sort()
	note("A* on %d junctions: median %.2f ms, p95 %.2f, worst %.2f" % [g.nodes.size(), sorted[150], p95(ms), sorted[299]])
	check(broken == 0, "every route is unbroken (%d faults)" % broken)
	check(p95(ms) < 2.0, "a route takes under 2 ms (p95 %.2f)" % p95(ms))

	# Exact: compare with a plain Dijkstra over junctions for a few pairs.
	var off := 0
	for k in 12:
		var a := r.randi() % g.lanes.size()
		var b := r.randi() % g.lanes.size()
		if g.lanes[a].edge == g.lanes[b].edge:
			continue
		off += int(absf(_time(g, g.route(a, b)) - _dijkstra(g, a, b)) > 0.01)
	check(off == 0, "routes are the fastest there are (%d weren't)" % off)

	var from := 0
	var to := g.lanes.size() - 1
	var way := g.route(from, to)
	var shut := int(g.lanes[way[way.size() / 2]].edge)
	g.set_closed(shut, true)
	var other := Graph.new()
	other.restore(bytes_to_var(var_to_bytes(g.snapshot())))
	check(other.closed.has(shut), "closures travel in the snapshot")
	var around := g.route(from, to)
	var uses := false
	for l: int in around:
		uses = uses or int(g.lanes[l].edge) == shut
	check(not around.is_empty() and not uses, "a closed road is driven round")
	g.set_closed(shut, false)
	check(g.route(from, to) == way, "and used again when it opens")
	var quiet := g.route(from, to, &"quiet", {"avoid": {"main": 6.0}})
	check(_share(g, quiet, "main") < _share(g, way, "main"), "a driver who avoids main roads gets other streets (%.2f, %.2f)" % [_share(g, quiet, "main"), _share(g, way, "main")])


func _time(g: Graph, way: PackedInt32Array) -> float:
	var t := 0.0
	for i in range(1, way.size() - 1):
		var e := g.edges[int(g.lanes[way[i]].edge)]
		t += float(e.length) / float(e.speed)
	return t


func _dijkstra(g: Graph, a: int, b: int) -> float:
	var dist := {int(g.lanes[a].to): 0.0}
	var open := {int(g.lanes[a].to): 0.0}
	var out_of := {}
	for l in g.lanes.size():
		if int(g.lanes[l].edge) in [int(g.lanes[a].edge), int(g.lanes[b].edge)]:
			continue
		if not out_of.has(int(g.lanes[l].from)):
			out_of[int(g.lanes[l].from)] = []
		(out_of[int(g.lanes[l].from)] as Array).append(l)
	while not open.is_empty():
		var best := -1
		for n: int in open:
			if best < 0 or float(open[n]) < float(open[best]):
				best = n
		var d: float = open[best]
		open.erase(best)
		if best == int(g.lanes[b].from):
			return d
		for l: int in out_of.get(best, []):
			var e := g.edges[int(g.lanes[l].edge)]
			var nd := d + float(e.length) / float(e.speed)
			var to := int(g.lanes[l].to)
			if nd < float(dist.get(to, INF)):
				dist[to] = nd
				open[to] = nd
	return INF


func _share(g: Graph, way: PackedInt32Array, cls: String) -> float:
	var n := 0
	for l: int in way:
		n += int(g.edges[int(g.lanes[l].edge)].cls == cls)
	return float(n) / maxi(way.size(), 1)


func _signals(g: Graph) -> void:
	var lit := 0
	var clash := 0
	var dark := 0
	for n in g.nodes.size():
		var s: Dictionary = g.nodes[n].signal
		if s.is_empty():
			continue
		lit += 1
		var had: Dictionary = {}
		for t in 60:
			var groups: Dictionary = {}
			for e: int in s.groups:
				if g.light(n, e, t) != Graph.Light.RED:
					groups[int(s.groups[e])] = true
				if g.light(n, e, t) == Graph.Light.GREEN:
					had[e] = true
			clash += int(groups.size() > 1)
		dark += int(had.size() != (s.groups as Dictionary).size())
	check(lit > 10, "big junctions have signals (%d)" % lit)
	check(clash == 0, "crossing roads never both go (%d times)" % clash)
	check(dark == 0, "everyone gets a green within a minute (%d didn't)" % dark)


## On Skerrow: the ground never pokes through a road, and doesn't leave it hanging either.
func _ground(src: MapSource) -> void:
	var grid := Grid.new(src)
	var over := 0
	var n := 0
	var worst := -INF
	for e: Dictionary in src.graph.edges:
		if (e.lanes as Array).is_empty() or e.deck != "":
			continue
		var pts: PackedVector3Array = e.points
		for k in range(1, pts.size() - 1):
			var d := (pts[k + 1] - pts[k - 1]).normalized()
			var right := Vector3(-d.z, 0, d.x)
			for side: float in [-0.95, -0.5, 0.0, 0.5, 0.95]:
				var p := pts[k] + right * side * float(e.width) * 0.5
				var rise := grid.height(p.x, p.z) - pts[k].y
				if rise > maxf(worst, 0.2):
					note("  %s at %s: %.2f m" % [e.cls, p.round(), rise])
				worst = maxf(worst, rise)
				over += int(rise > -0.02)
				n += 1
	note("Skerrow: ground above the road at %d of %d spots, worst %.2f m" % [over, n, worst])
	check(over < n * 0.002 and worst < 0.5, "the ground stays under the roads (%d of %d, worst %.2f m)" % [over, n, worst])
	var cells: Dictionary = {}
	Roads.new(src.graph, cells, func(_x: float, _z: float) -> bool: return true).bake()
	var bad := 0
	var tris := 0
	for id: int in cells:
		var f := PackedVector3Array()
		cells[id].faces(&"road", f, PackedByteArray())
		for i in range(0, f.size(), 3):
			var up := (f[i + 2] - f[i]).cross(f[i + 1] - f[i])
			bad += int(up.y < -0.0001)
			tris += 1
	check(tris > 5000 and bad == 0, "every road triangle faces up (%d of %d don't)" % [bad, tris])
