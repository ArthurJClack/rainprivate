extends RefCounted
## The road network: nodes (junctions, ends) and edges (stretches of road), each edge with lanes. Meshes, traffic, police
## and navigation all read this one model. Static once finish() has run; what can change during play (closures) is kept
## apart in `closed`, owned by the host and saved.
##
## node: {pos, edges: [edge index], dead_end: bool (marked on purpose), signs: true for stop signs where there would be lights, lights: true for lights where only three roads meet, signal: {} or {groups: {edge: 0 or 1}, offset}}
## edge: {a, b, cls, name, width, speed (m/s), surface, juris, deck, points: PackedVector3Array (a to b), length, lanes: [lane index]}
## Optional on an edge: oneway (lanes run a to b only), walk (sidewalk width, m), trim_a / trim_b (m the road mesh stops short of the node).
## deck: "" on the ground, bridge, pier (lies on something built), tunnel, portal (off the edge of the map and back: no mesh)
## lane: {edge, dir (1 = a to b), offset (m right of the center line, seen along dir), from, to, next: PackedInt32Array}

const Router := preload("res://src/roads/router.gd")
const CLASSES := "res://data/road_classes.json"
const HIDDEN := ["tunnel", "portal"]      # decks nothing is drawn for
const CONTROLS := "res://data/traffic/controls.json"

enum Light { RED, YELLOW, GREEN, FLASH_RED, FLASH_YELLOW, DARK }
enum Out { WORKS, FLASH, DARK, COP }       # what is wrong with a crossing's lights: all red blinking, nothing, a person instead

static var _classes: Dictionary = {}

var nodes: Array[Dictionary] = []
var edges: Array[Dictionary] = []
var lanes: Array[Dictionary] = []
var closed: Dictionary = {}        # edge -> true
var out: Dictionary = {}           # node -> Out, where the lights don't work: src/traffic/control.gd
var night := false                 # small crossings only blink
static var _plans: Dictionary = {}
const NEAR := 64.0                 # m, the squares near() sorts the roads into
var near_box := Rect2i()
var _near: Dictionary = {}         # square -> [[edge, piece of its line, m along it where that begins]]
var _routers: Dictionary = {}      # profile name -> Router


static func classes() -> Dictionary:
	if _classes.is_empty():
		_classes = JSON.parse_string(FileAccess.get_file_as_string(CLASSES))
		_classes.erase("_schema")
	return _classes


func add_node(pos: Vector3, dead_end: bool = false) -> int:
	nodes.append({"pos": pos, "edges": [], "dead_end": dead_end, "signal": {}})
	return nodes.size() - 1


func add_edge(a: int, b: int, cls: String, points: PackedVector3Array, more: Dictionary = {}) -> int:
	assert(points.size() >= 2 and classes().has(cls))
	var c: Dictionary = classes()[cls]
	var e := {"a": a, "b": b, "cls": cls, "name": "", "width": 8.0, "speed": float(c.speed) / 3.6, "surface": String(c.surface),
		"juris": "", "deck": "", "points": points, "length": length_of(points), "lanes": []}
	e.merge(more, true)
	edges.append(e)
	var i := edges.size() - 1
	(nodes[a].edges as Array).append(i)
	if b != a:
		(nodes[b].edges as Array).append(i)
	return i


## Cuts an edge in two at a point on segment `seg` and returns the new node. Only before finish().
func split_edge(i: int, seg: int, at: Vector3) -> int:
	var e := edges[i]
	var pts: PackedVector3Array = e.points
	var n := add_node(at)
	var first := pts.slice(0, seg + 1)
	first.append(at)
	var rest := PackedVector3Array([at])
	rest.append_array(pts.slice(seg + 1))
	var b := int(e.b)
	var more := {"name": e.name, "width": e.width, "juris": e.juris, "deck": e.deck, "speed": e.speed, "surface": e.surface}
	for k: String in ["oneway", "walk"]:
		if e.has(k):
			more[k] = e[k]
	e.points = first
	e.length = length_of(first)
	e.b = n
	(nodes[n].edges as Array).append(i)
	if b != int(e.a):
		(nodes[b].edges as Array).erase(i)
	add_edge(n, b, String(e.cls), rest, more)
	return n


## Lanes, turns and signals from the nodes and edges. Call once, after the last edge.
func finish() -> void:
	_near.clear()
	lanes.clear()
	for i in edges.size():
		var e := edges[i]
		var c: Dictionary = classes()[e.cls]
		var ids: Array = []
		var per := int(c.lanes)
		var one: bool = e.get("oneway", false)
		var lane_w := float(e.width) * (1.0 if one else 0.5) / maxi(per, 1)
		for dir: int in ([1] if one else [1, -1]):
			for k in per:
				ids.append(lanes.size())
				lanes.append({"edge": i, "dir": dir, "offset": (k + 0.5) * lane_w - (float(e.width) * 0.5 if one else 0.0), "from": int(e.a) if dir > 0 else int(e.b),
					"to": int(e.b) if dir > 0 else int(e.a), "next": PackedInt32Array()})
		e.lanes = ids
	var out_of: Dictionary = {}    # node -> lanes that leave it
	for l in lanes.size():
		var from := int(lanes[l].from)
		if not out_of.has(from):
			out_of[from] = []
		(out_of[from] as Array).append(l)
	for l in lanes.size():
		var turns := PackedInt32Array()
		var back := PackedInt32Array()
		for m: int in out_of.get(int(lanes[l].to), []):
			if int(lanes[m].edge) == int(lanes[l].edge) and int(lanes[m].dir) != int(lanes[l].dir):
				back.append(m)
			else:
				turns.append(m)
		# Turning round is only a move where there is nowhere else to go.
		lanes[l].next = turns if not turns.is_empty() else back
	for n in nodes.size():
		_signal(n)
	_routers.clear()


## Which pieces of road lie in which square, sorted out the first time somebody asks.
func near() -> Dictionary:
	if not _near.is_empty() or edges.is_empty():
		return _near
	for i in edges.size():
		var p: PackedVector3Array = edges[i].points
		var run := 0.0
		for k in p.size() - 1:
			var t := [i, k, run]
			run += p[k].distance_to(p[k + 1])
			var a := Vector2i(floori(minf(p[k].x, p[k + 1].x) / NEAR), floori(minf(p[k].z, p[k + 1].z) / NEAR))
			var b := Vector2i(floori(maxf(p[k].x, p[k + 1].x) / NEAR), floori(maxf(p[k].z, p[k + 1].z) / NEAR))
			near_box = Rect2i(a, b - a) if _near.is_empty() else near_box.expand(a).expand(b)
			for x in range(a.x, b.x + 1):
				for z in range(a.y, b.y + 1):
					(_near.get_or_add(Vector2i(x, z), []) as Array).append(t)
	return _near


func drivable(edge: int) -> bool:
	return not (edges[edge].lanes as Array).is_empty()


## Signals stand where a main road or bigger meets at least three others, or two where the map says so. Edges pair up by heading into two groups.
func _signal(n: int) -> void:
	var arms: Array = []
	var big := 0
	for i: int in nodes[n].edges:
		if drivable(i):
			arms.append(i)
			big += int(String(edges[i].cls) in ["main", "freeway"])
	if arms.size() < (3 if bool(nodes[n].get("lights", false)) else 4) or big < 2 or bool(nodes[n].get("signs", false)):
		return
	if _plans.is_empty():
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONTROLS))
		_plans = all.plans
		_plans.cop = float(all.cop_green)
	var axis := heading(arms[0], n)
	var groups: Dictionary = {}
	var top := [0, 0]
	var lead: Dictionary = {}          # edge -> 0 or 1, which of the two in its group goes first in even rounds
	var seen := [0, 0]
	for i: int in arms:
		groups[i] = 0 if absf(heading(i, n).dot(axis)) > 0.7 else 1
		var k: int = groups[i]
		lead[i] = seen[k]
		seen[k] += 1
		top[k] = maxi(top[k], int(String(edges[i].cls) in ["main", "freeway"]))
	var plan: Dictionary = _plans["main" if top[0] == top[1] else "side"]
	nodes[n].signal = {"groups": groups, "offset": float(n * 7 % 20), "lead": lead, "head": float(plan.lead) if seen[0] == 2 and seen[1] == 2 else 0.0,
		"green": float(plan.green), "yellow": float(plan.yellow), "all": float(plan.green) + float(plan.yellow) + float(plan.all_red), "big": 0 if top[0] > top[1] else (1 if top[1] > top[0] else -1)}


## Flat unit vector along an edge, leaving node n.
func heading(edge: int, n: int) -> Vector3:
	var p: PackedVector3Array = edges[edge].points
	var d := p[1] - p[0] if int(edges[edge].a) == n else p[p.size() - 2] - p[p.size() - 1]
	d.y = 0.0
	return d.normalized()


## A pure function of time (and of what is broken), so host and clients agree without sending anything.
func light(n: int, edge: int, time_s: float) -> Light:
	var s: Dictionary = nodes[n].signal
	if s.is_empty():
		return Light.GREEN
	var group := int((s.groups as Dictionary)[edge])
	if not out.is_empty() and out.has(n):
		match int(out[n]):
			Out.FLASH: return Light.FLASH_RED
			Out.DARK: return Light.DARK
			Out.COP:                   # one side, then the other, with a moment in between
				var each: float = _plans.cop
				var u := fposmod(time_s, each * 2.0) - each * group
				return Light.GREEN if u >= 2.0 and u < each - 3.0 else (Light.YELLOW if u >= each - 3.0 and u < each else Light.RED)
	if night and int(s.big) >= 0:
		return Light.FLASH_YELLOW if group == int(s.big) else Light.FLASH_RED
	var phase: float = s.all
	var round_ := time_s + float(s.offset)
	var t := fposmod(round_, phase * 2.0) - phase * group
	if t < 0.0 or t >= float(s.green) + float(s.yellow):
		return Light.RED
	if t < float(s.head) and int(s.lead[edge]) != posmod(floori(round_ / (phase * 2.0)), 2):
		return Light.RED               # those across go first, and may turn left
	return Light.GREEN if t < float(s.green) else Light.YELLOW


## Green, and nobody comes the other way: a left turn is safe.
func arrow(n: int, edge: int, time_s: float) -> bool:
	var s: Dictionary = nodes[n].signal
	if s.is_empty() or float(s.head) <= 0.0 or out.has(n) or night and int(s.big) >= 0:
		return false
	var round_ := time_s + float(s.offset)
	var t := fposmod(round_, float(s.all) * 2.0) - float(s.all) * int((s.groups as Dictionary)[edge])
	return t >= 0.0 and t < float(s.head) - 0.5 and int(s.lead[edge]) == posmod(floori(round_ / (float(s.all) * 2.0)), 2)


## Do lights tell people on foot when to go? Not where they only blink.
func phased(n: int) -> bool:
	var s: Dictionary = nodes[n].signal
	return not s.is_empty() and (not out.has(n) and not (night and int(s.big) >= 0) or int(out.get(n, 0)) == Out.COP)


## The fastest way from the end of one lane to the end of another, as lanes, both included. Empty = no way.
## profile: {avoid: {class: factor}} multiplies the time of a class; the same dictionary must keep the same name.
func route(from_lane: int, to_lane: int, profile_name: StringName = &"car", profile: Dictionary = {}) -> PackedInt32Array:
	if from_lane == to_lane:
		return PackedInt32Array([from_lane])
	var r: Router = _routers.get(profile_name)
	if r == null:
		r = Router.new()
		r.setup(self, profile)
		_routers[profile_name] = r
	return r.route(from_lane, to_lane)


## s for each lane, for whoever routes under that name. After the first route().
func costs(profile_name: StringName) -> PackedFloat32Array:
	return (_routers[profile_name] as Router).costs


## Roadwork, roadblocks. Host only; clients get it through snapshot().
func set_closed(edge: int, on: bool) -> void:
	if on:
		closed[edge] = true
	else:
		closed.erase(edge)
	_routers.clear()


func snapshot() -> Dictionary:
	return {"closed": PackedInt32Array(closed.keys())}


func restore(d: Dictionary) -> void:
	closed.clear()
	for e: int in d.closed as PackedInt32Array:
		closed[e] = true
	_routers.clear()


## Everything finish() needs, for a baked map's files, and back.
func to_data() -> Dictionary:
	var ns: Array = []
	for n in nodes:
		var p: Vector3 = n.pos
		ns.append([snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001), int(n.dead_end), int(n.get("signs", false)) | int(n.get("lights", false)) << 1])
	var es: Array = []
	for e in edges:
		var o := e.duplicate()
		o.erase("lanes")
		var flat: Array = []
		for p: Vector3 in e.points:
			flat.append_array([snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)])
		o.points = flat
		es.append(o)
	return {"nodes": ns, "edges": es}


static func from_data(d: Dictionary) -> RefCounted:
	var g := new()
	for n: Array in d.nodes:
		var node: Dictionary = g.nodes[g.add_node(Vector3(n[0], n[1], n[2]), bool(n[3]))]
		node.signs = int(n[4]) & 1 != 0
		node.lights = int(n[4]) & 2 != 0
	for e: Dictionary in d.edges:
		var pts := PackedVector3Array()
		for k in range(0, (e.points as Array).size(), 3):
			pts.append(Vector3(e.points[k], e.points[k + 1], e.points[k + 2]))
		var more := e.duplicate()
		more.points = pts
		more.erase("cls")
		g.add_edge(int(e.a), int(e.b), String(e.cls), pts, more)
	g.finish()
	return g


## Position along a lane, `s` meters from its start, and the direction of travel: [Vector3, Vector3].
func lane_point(l: int, s: float) -> Array:
	var lane := lanes[l]
	var e := edges[int(lane.edge)]
	var pts: PackedVector3Array = e.points
	var fwd := int(lane.dir) > 0
	var n := pts.size()
	var left := maxf(s, 0.0)
	for i in n - 1:
		var p := pts[i] if fwd else pts[n - 1 - i]
		var q := pts[i + 1] if fwd else pts[n - 2 - i]
		var d := p.distance_to(q)
		if left <= d or i == n - 2:
			var dir := (q - p) / maxf(d, 0.001)
			var right := Vector3(-dir.z, 0.0, dir.x).normalized()
			return [p + dir * minf(left, d) + right * float(lane.offset), dir]
		left -= d
	return [pts[0], Vector3.FORWARD]


static func length_of(p: PackedVector3Array) -> float:
	var s := 0.0
	for i in p.size() - 1:
		s += p[i].distance_to(p[i + 1])
	return s


## Is that on the sidewalk of a street? roads: as in to_data().
static func on_sidewalk(at: Vector2, roads: Dictionary) -> bool:
	for e: Dictionary in roads.edges:
		var walk := float(e.get("walk", 0.0))
		if walk <= 0.0:
			continue
		var a: Array = roads.nodes[int(e.a)]
		var b: Array = roads.nodes[int(e.b)]
		var off := at.distance_to(Geometry2D.get_closest_point_to_segment(at, Vector2(a[0], a[2]), Vector2(b[0], b[2]))) - float(e.width) * 0.5
		if off > 0.0 and off < walk:
			return true
	return false
