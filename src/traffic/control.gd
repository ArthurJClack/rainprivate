extends RefCounted
## What drivers go by: which stop signs still stand and which lights still work. The lights themselves are a function of
## time (src/roads/graph.gd); this keeps what has happened to them. Signs and posts are props, so every machine knows by
## itself when one is down; a crossing that was shot dark or has somebody directing traffic is the host's word.

const Graph := preload("res://src/roads/graph.gd")
const Ways := preload("res://src/traffic/ways.gd")
const Props := preload("res://src/props/props.gd")
const Poles := preload("res://src/props/poles.gd")
const Habits := preload("res://src/traffic/habits.gd")
const FAR := 13.0                  # m from its stop line a sign may stand
const FLAT := 0.80                 # leaning more than that, nobody can read it

signal changed(node: int)

var graph: Graph
var props: Props
var posts: Dictionary = {}         # prop -> [node, edge], the traffic lights
var by_node: Dictionary = {}       # node -> its posts
var signs: Dictionary = {}         # edge * 2 + (it ends at edge.b) -> prop, the stop signs
var stops: Dictionary = {}         # prop -> key in signs, -1: it stands for nobody
var wooden: Dictionary = {}        # prop -> true, the power poles: nobody drives by them, but crews put them up again
var shots: Dictionary = {}         # node -> bullets it has taken
var _down: Dictionary = {}         # prop -> true, as of the last look
var _keep: Dictionary = {}         # node -> state, the host's word


func setup(p_graph: Graph, p_props: Props, ways: Ways = null) -> void:
	graph = p_graph
	props = p_props
	graph.out.clear()
	for i in props.list.size():
		match String(props.list[i][0]):
			"signal":
				var arm := arm_of(graph, props.home[i])
				if not arm.is_empty():
					posts[i] = arm
					(by_node.get_or_add(int(arm[0]), []) as Array).append(i)
			"stop":
				stops[i] = -1
			"powerpole", "powerpole_can":
				wooden[i] = true
	if ways != null:
		_match(ways)


## Whose light a post is: [node, edge]. The lamps look at the traffic that comes in by that edge.
static func arm_of(g: Graph, home: Transform3D) -> Array:
	var best := 24.0
	var n := -1
	for k in g.nodes.size():
		var d := (g.nodes[k].pos as Vector3).distance_to(home.origin)
		if d < best and not (g.nodes[k].signal as Dictionary).is_empty():
			best = d
			n = k
	if n < 0:
		return []
	for e: int in g.nodes[n].edges:
		if g.heading(e, n).dot(home.basis.z) > 0.9:
			return [n, e]
	return []


static func key(p: Ways.Piece, g: Graph) -> int:
	return p.edge * 2 + int(int(g.edges[p.edge].b) == p.node)


## Which sign belongs to which way in: the nearest one beside its line, on the right.
func _match(ways: Ways) -> void:
	for p in ways.lanes:
		if p.rule != Ways.Rule.STOP or signs.has(key(p, graph)):
			continue
		var end := p.at(p.length)
		var at: Vector3 = end[0]
		var dir: Vector3 = end[1]
		var best := FAR
		var who := -1
		for i: int in stops:
			var off := props.home[i].origin - at
			var d := Vector2(off.x, off.z).length()
			if d < best and int(stops[i]) < 0 and off.dot(Vector3(-dir.z, 0, dir.x)) > 0.0 and absf(off.y) < 3.0:
				best = d
				who = i
		if who >= 0:
			signs[key(p, graph)] = who
			stops[who] = key(p, graph)


## Lying about, gone, or bent over.
func down(i: int) -> bool:
	if not props.moved.has(i) and not Game.props.has(i + 1):
		return false
	if props.broken(i):
		return true
	var at := props.place(i)
	return props.lean(i) > Poles.DARK or at.basis.y.y < FLAT or at.origin.distance_to(props.home[i].origin) > 1.2


## Does the sign at the end of this lane stand? Lanes that never had one count as marked on the road.
func stands(p: Ways.Piece) -> bool:
	return not _down.has(int(signs.get(key(p, graph), -1)))


## A few times a second, on every machine: what has been knocked over since?
func look() -> void:
	graph.night = _night()
	for list: Dictionary in [posts, stops, wooden]:
		for i: int in list:
			var is_down := (props.moved.has(i) or Game.props.has(i + 1)) and down(i)
			if is_down == _down.has(i):
				continue
			if is_down:
				_down[i] = true
			else:
				_down.erase(i)
			if posts.has(i):
				_work_out(int(posts[i][0]))


static func _night() -> bool:
	var n: Array = Habits.rules().night
	var h := Clock.hour() % 24
	return h >= int(n[0]) or h < int(n[1])


func _work_out(n: int) -> void:
	var was := int(graph.out.get(n, Graph.Out.WORKS))
	var now := int(_keep.get(n, Graph.Out.WORKS))
	if now == Graph.Out.WORKS and (by_node.get(n, []) as Array).any(func(i: int) -> bool: return _down.has(i)):
		now = Graph.Out.FLASH           # the box notices, and the lamps that are left blink red
	if now == Graph.Out.WORKS:
		graph.out.erase(n)
	else:
		graph.out[n] = now
	if was != now:
		changed.emit(n)


## The host's word: dark, somebody directing traffic, or working again.
func say(n: int, state: int) -> void:
	if state == Graph.Out.WORKS:
		_keep.erase(n)
		shots.erase(n)
	else:
		_keep[n] = state
	_work_out(n)


func said() -> Dictionary:
	return _keep


## A bullet or a blow hit it. True: that was one too many.
func hurt(i: int) -> bool:
	if not posts.has(i):
		return false
	var n := int(posts[i][0])
	shots[n] = int(shots.get(n, 0)) + 1
	return int(shots[n]) == int(Habits.rules().shots) and int(_keep.get(n, 0)) == 0


## Everything that is down: props of either kind.
func fallen() -> Array:
	return _down.keys()
