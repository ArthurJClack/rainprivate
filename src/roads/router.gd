extends AStar3D
## A* by travel time over a road graph's nodes, for one kind of driver. Points sit at position / the fastest speed on
## the map, so the engine's own distance estimate is a time that can never be too long and the result is exact.

var _best: Dictionary = {}         # from * _n + to -> [[seconds, lane], ...] fastest first
var _cost: Dictionary = {}         # the same key -> seconds of the one in use; read for every step of a search
var _lane: Dictionary = {}         # ... and its lane
var _of_edge: Dictionary = {}      # edge -> its keys
var _n := 0
var costs := PackedFloat32Array()  # lane -> s for all of it, for this kind of driver
var _lanes: Array = []             # the graph's own list; not the graph, which would keep both alive forever


func setup(graph: RefCounted, profile: Dictionary) -> void:
	_lanes = graph.lanes
	_n = (graph.nodes as Array).size()
	var avoid: Dictionary = profile.get("avoid", {})
	var edges: Dictionary = profile.get("edges", {})      # edge -> times as long
	var short := String(profile.get("by", "time")) == "length"
	var fastest := 1.0
	for e: Dictionary in graph.edges:
		fastest = maxf(fastest, float(e.speed))
	reserve_space(maxi(_n, 1))
	for i in _n:
		add_point(i, (graph.nodes[i].pos as Vector3) / fastest)
	costs.resize((graph.lanes as Array).size())
	for l in (graph.lanes as Array).size():
		var lane: Dictionary = graph.lanes[l]
		var e: Dictionary = graph.edges[int(lane.edge)]
		costs[l] = float(e.length) / (fastest if short else float(e.speed)) * maxf(float(avoid.get(e.cls, 1.0)), 1.0) * maxf(float(edges.get(int(lane.edge), 1.0)), 1.0)
		if (graph.closed as Dictionary).has(int(lane.edge)):
			continue
		var from := int(lane.from)
		var to := int(lane.to)
		if from == to:
			continue
		var key := from * _n + to
		if not _best.has(key):
			_best[key] = []
			connect_points(from, to, false)
		(_best[key] as Array).append([costs[l], l])
		if not _of_edge.has(int(lane.edge)):
			_of_edge[int(lane.edge)] = []
		if not (_of_edge[int(lane.edge)] as Array).has(key):
			(_of_edge[int(lane.edge)] as Array).append(key)
	for key: int in _best:
		(_best[key] as Array).sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		_choose(key, -1, -1)


## The fastest lane for a step that isn't on either of two edges.
func _choose(key: int, not_a: int, not_b: int) -> void:
	_cost[key] = 1e9
	_lane[key] = -1
	for o: Array in _best[key]:
		var e := int(_lanes[int(o[1])].edge)
		if e != not_a and e != not_b:
			_cost[key] = o[0]
			_lane[key] = o[1]
			return


func _compute_cost(from: int, to: int) -> float:
	return _cost[from * _n + to]


func route(from_lane: int, to_lane: int) -> PackedInt32Array:
	var a: Dictionary = _lanes[from_lane]
	var b: Dictionary = _lanes[to_lane]
	# First without turning round in the road; if that is the only way, with it.
	var keys: Array = (_of_edge.get(int(a.edge), []) as Array) + (_of_edge.get(int(b.edge), []) as Array)
	for key: int in keys:
		_choose(key, int(a.edge), int(b.edge))
	var out := _search(from_lane, to_lane, int(a.to), int(b.from))
	for key: int in keys:
		_choose(key, -1, -1)
	if out.is_empty():
		out = _search(from_lane, to_lane, int(a.to), int(b.from))
	return out


func _search(from_lane: int, to_lane: int, start: int, goal: int) -> PackedInt32Array:
	var path := get_id_path(start, goal)
	if path.is_empty():
		return PackedInt32Array()
	var out := PackedInt32Array([from_lane])
	for i in path.size() - 1:
		var l := int(_lane[path[i] * _n + path[i + 1]])
		if l < 0:
			return PackedInt32Array()
		out.append(l)
	out.append(to_lane)
	return out
