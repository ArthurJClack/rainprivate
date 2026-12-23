extends RefCounted
## Road surfaces, junction patches, curbs, sidewalks and bridge decks from the graph, written into each cell's merger.
## Paint, cracks, patches, potholes and puddles are drawn by src/render/road.gdshader from the coordinates put here:
##   UV  = (m right of the center line, m along the road)      UV2 = (half width, look: see LOOK)
## A tunnel is only kept in the graph: it needs holes in the terrain first.

const Graph := preload("res://src/roads/graph.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Cells := preload("res://src/world/cells.gd")
const LOOK := {"painted": 0.0, "plain": 1.0, "broken": 2.0, "loose": 3.0, "junction": 4.0}
const SHOULDER := 1.6
const DROP := 0.75
const CURB := 0.14
const WALK := 1.9
const DECK := 0.9

var graph: Graph
var towns: Callable                # (x, z) -> bool: does this road get sidewalks here
var _cells: Dictionary             # cell -> Merge
var _trims: Dictionary = {}        # Vector2i(edge, 0 at a / 1 at b) -> m cut off for the junction


func _init(g: Graph, cells: Dictionary, in_town: Callable) -> void:
	graph = g
	_cells = cells
	towns = in_town


func bake() -> void:
	for n in graph.nodes.size():
		_plan_junction(n)
	for i in graph.edges.size():
		if graph.drivable(i) and graph.edges[i].deck != "tunnel":
			_edge(i)
	for n in graph.nodes.size():
		_junction(n)


func _merger(at: Vector3) -> Merge:
	var id := Cells.at(at.x, at.z)
	if not _cells.has(id):
		_cells[id] = Merge.new()
	return _cells[id]


static func _corner(at: Vector3) -> Vector3:
	return Vector3(floorf(at.x / Cells.SIZE) * Cells.SIZE, 0.0, floorf(at.z / Cells.SIZE) * Cells.SIZE)


## Edges that meet at a node on the surface, sorted by heading.
func _arms(n: int) -> Array:
	var out: Array = []
	for i: int in graph.nodes[n].edges:
		var e := graph.edges[i]
		if not graph.drivable(i) or e.deck == "tunnel":
			continue
		for side in 2:
			if int(e.a if side == 0 else e.b) == n:
				var p: PackedVector3Array = e.points
				# Heading over a few meters, so a kink in the last segment doesn't twist the junction.
				var far := along(p, minf(8.0, float(e.length) * 0.4), side == 1)
				var d := far - (graph.nodes[n].pos as Vector3)
				out.append({"edge": i, "side": side, "angle": atan2(d.z, d.x), "half": float(e.width) * 0.5})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.angle < b.angle)
	return out


static func along(p: PackedVector3Array, s: float, from_end: bool) -> Vector3:
	var n := p.size()
	for k in n - 1:
		var a := p[n - 1 - k] if from_end else p[k]
		var b := p[n - 2 - k] if from_end else p[k + 1]
		var d := a.distance_to(b)
		if s <= d or k == n - 2:
			return a.lerp(b, clampf(s / maxf(d, 0.001), 0.0, 1.0))
		s -= d
	return p[0]


## How far each arm stops short: where its edge line meets the neighbor's, plus room for the corner to turn.
func _plan_junction(n: int) -> void:
	var arms := _arms(n)
	if arms.size() < 2:
		return
	for k in arms.size():
		var me: Dictionary = arms[k]
		var cut := 0.5
		for other: Dictionary in [arms[(k + 1) % arms.size()], arms[k - 1]]:
			if other == me:
				continue
			var turn := absf(angle_difference(float(me.angle), float(other.angle)))
			if turn > 2.75:
				continue               # nearly straight through
			cut = maxf(cut, (float(other.half) + float(me.half) * cos(turn)) / maxf(sin(turn), 0.35) + 1.5)
		_trims[Vector2i(int(me.edge), int(me.side))] = clampf(cut, 0.5, float(graph.edges[int(me.edge)].length) * 0.4)


## The road's points between its two trims.
func _trimmed(i: int) -> PackedVector3Array:
	var e := graph.edges[i]
	var pts: PackedVector3Array = e.points
	var s0: float = _trims.get(Vector2i(i, 0), 0.0)
	var s1 := float(e.length) - float(_trims.get(Vector2i(i, 1), 0.0))
	var out := PackedVector3Array([along(pts, s0, false)])
	var s := 0.0
	for k in range(1, pts.size() - 1):
		s += pts[k - 1].distance_to(pts[k])
		if s > s0 + 0.5 and s < s1 - 0.5:
			out.append(pts[k])
	out.append(along(pts, s1, false))
	return out


static func _rights(p: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in p.size():
		var d := p[mini(k + 1, p.size() - 1)] - p[maxi(k - 1, 0)]
		out.append(Vector3(-d.z, 0.0, d.x).normalized())
	return out


func _edge(i: int) -> void:
	var e := graph.edges[i]
	var c: Dictionary = Graph.classes()[e.cls]
	var p := _trimmed(i)
	var right := _rights(p)
	var half := float(e.width) * 0.5
	var look: float = LOOK.painted if c.paint else (LOOK.loose if e.surface in ["gravel", "dirt"] else (LOOK.broken if e.surface == "tarmac_broken" else LOOK.plain))
	var bridge: bool = e.deck == "bridge"
	var s: float = _trims.get(Vector2i(i, 0), 0.0)
	for k in p.size() - 1:
		var mid := (p[k] + p[k + 1]) * 0.5
		var o := _corner(mid)
		var m := _merger(mid)
		var a := p[k] - o
		var b := p[k + 1] - o
		var s2 := s + p[k].distance_to(p[k + 1])
		var info := Vector2(half, look)
		_strip(m, &"road", a, right[k], b, right[k + 1], -half, 0.0, half, 0.0, s, s2, info)
		var walks: bool = c.walks and not bridge and bool(towns.call(mid.x, mid.z))
		for side: float in [-1.0, 1.0]:
			if bridge:
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half, 0.0, half, 0.9, s, s2)          # parapet, inside
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half, 0.9, half + 0.3, 0.9, s, s2)
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half + 0.3, 0.9, half + 0.3, -DECK, s, s2)
			elif walks:
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half, 0.0, half, CURB, s, s2)
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half, CURB, half + WALK, CURB, s, s2)
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half + WALK, CURB, half + WALK + 0.5, -DROP, s, s2)
			else:
				_side(m, &"verge", a, right[k], b, right[k + 1], side, half, 0.0, half + SHOULDER, -DROP, s, s2)
		if bridge:
			_strip(m, &"concrete", a, right[k], b, right[k + 1], half + 0.3, -DECK, -half - 0.3, -DECK, s, s2, info)
			if k % 4 == 2:
				_pillar(m, a, half)
		s = s2


## A strip between two cross-section points (offset right, height), from one road point to the next. Faces up when the
## first offset is left of the second.
static func _strip(m: Merge, mat: StringName, a: Vector3, ra: Vector3, b: Vector3, rb: Vector3, x0: float, y0: float, x1: float, y1: float, s: float, s2: float, info: Vector2) -> void:
	var p: Array[Vector3] = [a + ra * x0 + Vector3.UP * y0, b + rb * x0 + Vector3.UP * y0, b + rb * x1 + Vector3.UP * y1, a + ra * x1 + Vector3.UP * y1]
	var uv: Array[Vector2] = [Vector2(x0, s), Vector2(x0, s2), Vector2(x1, s2), Vector2(x1, s)]
	m.quad(mat, Merge.Class.ALWAYS, p, uv, Color.WHITE, info)


## The same strip on one side of the road, wound so it faces up and out on both.
static func _side(m: Merge, mat: StringName, a: Vector3, ra: Vector3, b: Vector3, rb: Vector3, side: float, x0: float, y0: float, x1: float, y1: float, s: float, s2: float) -> void:
	if side > 0.0:
		_strip(m, mat, a, ra, b, rb, x0, y0, x1, y1, s, s2, Vector2.ZERO)
	else:
		_strip(m, mat, a, ra, b, rb, -x1, y1, -x0, y0, s, s2, Vector2.ZERO)


static func _pillar(m: Merge, at: Vector3, half: float) -> void:
	m.box(&"concrete", Merge.Class.ALWAYS, Vector3(half * 1.2, 40.0, 1.4), Transform3D(Basis(), at + Vector3.DOWN * (20.0 + DECK * 0.5)), Color.WHITE)


## One patch from the arms' trimmed ends, fanned from the middle, with the verge closed round it.
func _junction(n: int) -> void:
	var arms := _arms(n)
	if arms.size() < 2:
		return
	var rim: Array[Vector3] = []       # going round by heading: each arm's left corner, then its right, seen from the node
	var y := 0.0
	var loose := 0
	for arm: Dictionary in arms:
		var p := _trimmed(int(arm.edge))
		var r := _rights(p)
		var last := p.size() - 1
		var at := p[0] if int(arm.side) == 0 else p[last]
		var right := r[0] if int(arm.side) == 0 else -r[last]
		rim.append(at - right * float(arm.half))
		rim.append(at + right * float(arm.half))
		y += at.y
		loose += int(graph.edges[int(arm.edge)].surface in ["gravel", "dirt"])
	var middle: Vector3 = graph.nodes[n].pos
	middle.y = y / arms.size()
	var o := _corner(middle)
	var m := _merger(middle)
	var look: float = LOOK.loose if loose == arms.size() else LOOK.junction
	for k in rim.size():
		var a := rim[k]
		var b := rim[(k + 1) % rim.size()]
		if a.distance_to(b) < 0.05:
			continue
		# Skip slivers that run backwards round the middle (two arms almost on top of each other).
		if (a - middle).cross(b - middle).y > -0.01:
			continue
		var tri: Array[Vector3] = [middle - o, a - o, b - o]
		var uv: Array[Vector2] = [Vector2(middle.x, middle.z), Vector2(a.x, a.z), Vector2(b.x, b.z)]
		m.tri(&"road", Merge.Class.ALWAYS, tri, uv, Color.WHITE, Vector2(50.0, look))
		if k % 2 == 1:                 # an open side between two arms
			var out := Vector3(b.z - a.z, 0.0, a.x - b.x).normalized() * SHOULDER + Vector3.DOWN * DROP
			var q: Array[Vector3] = [a - o, a + out - o, b + out - o, b - o]
			var quv: Array[Vector2] = [Vector2.ZERO, Vector2(SHOULDER, 0), Vector2(SHOULDER, 4), Vector2(0, 4)]
			m.quad(&"verge", Merge.Class.ALWAYS, q, quv, Color.WHITE)
