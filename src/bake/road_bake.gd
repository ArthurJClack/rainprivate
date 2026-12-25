extends RefCounted
## Road surfaces, junction patches, curbs, sidewalks and bridge decks from the graph, written into each cell's merger.
## Paint, cracks, patches, potholes and puddles are drawn by src/render/road.gdshader from the coordinates put here:
##   UV  = (m right of the center line, m along the road)      UV2 = (half width, look: see LOOK)
## A tunnel is only kept in the graph: it needs holes in the terrain first.

const Graph := preload("res://src/roads/graph.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Cells := preload("res://src/world/cells.gd")
const Humps := preload("res://src/roads/humps.gd")
const LOOK := {"painted": 0.0, "plain": 1.0, "broken": 2.0, "loose": 3.0, "junction": 4.0, "stripe": 5.0, "oneway": 6.0, "smooth": 7.0, "joint": 8.0}
const SHOULDER := 1.6
const DROP := 0.75
const CURB := 0.14
const WALK := 1.9
const DECK := 0.9

var graph: Graph
var ground := Callable()           # (x, z) -> m: low bridges get walls down to it (ramps)
var towns: Callable                # (x, z) -> bool: does this road get sidewalks here
var _cells: Dictionary             # cell -> Merge
var _trims: Dictionary = {}        # Vector2i(edge, 0 at a / 1 at b) -> m cut off for the junction


func _init(g: Graph, cells: Dictionary, in_town: Callable) -> void:
	graph = g
	_cells = cells
	towns = in_town


func bake() -> void:
	Humps.mark(graph, towns)
	for n in graph.nodes.size():
		_plan_junction(n)
	for i in graph.edges.size():
		if graph.drivable(i) and not graph.edges[i].deck in Graph.HIDDEN:
			_edge(i)
			for at: float in graph.edges[i].get("humps", []):
				_hump(graph.edges[i], at)
	for n in graph.nodes.size():
		_junction(n)
		_crosswalks(n)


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
		if not graph.drivable(i) or e.deck in Graph.HIDDEN:
			continue
		for side in 2:
			if int(e.a if side == 0 else e.b) == n:
				var p: PackedVector3Array = e.points
				# Heading over a few meters, so a kink in the last segment doesn't twist the junction.
				var far := along(p, minf(8.0, float(e.length) * 0.4), side == 1)
				var d := far - (graph.nodes[n].pos as Vector3)
				out.append({"edge": i, "side": side, "angle": atan2(d.z, d.x), "half": float(e.width) * 0.5, "walk": float(e.get("walk", 0.0))})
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
			cut = maxf(cut, (float(other.half) + float(me.half) * cos(turn)) / maxf(sin(turn), 0.35) + maxf(float(other.walk), 1.5))
		var e := graph.edges[int(me.edge)]
		cut = float(e.get("trim_a" if int(me.side) == 0 else "trim_b", cut))
		_trims[Vector2i(int(me.edge), int(me.side))] = clampf(cut, 0.5, float(e.length) * 0.4)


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
	if e.get("oneway", false) and c.paint:
		look = LOOK.oneway
	elif c.paint and e.surface == "tarmac":
		look = LOOK.smooth
	var wide := float(e.get("walk", WALK))
	var s: float = _trims.get(Vector2i(i, 0), 0.0)
	for k in p.size() - 1:
		var mid := (p[k] + p[k + 1]) * 0.5
		if e.has("span") and Vector2(mid.x - float(e.span[0]), mid.z - float(e.span[1])).length() < float(e.span[2]):
			s += p[k].distance_to(p[k + 1])        # this piece moves: src/world/drawbridge.gd
			continue
		var o := _corner(mid)
		var m := _merger(mid)
		var a := p[k] - o
		var b := p[k + 1] - o
		var s2 := s + p[k].distance_to(p[k + 1])
		var info := Vector2(half, look)
		_strip(m, &"road", a, right[k], b, right[k + 1], -half, 0.0, half, 0.0, s, s2, info)
		var walks: bool = c.walks and e.deck == "" and bool(towns.call(mid.x, mid.z))
		var foot := maxf(float(e.get("walk", 0.0)), 0.0) if bridge else 0.0        # a sidewalk on the deck
		var edge := half + foot
		var top := 0.9 + (CURB if foot > 0.0 else 0.0)
		for side: float in [-1.0, 1.0]:
			if bridge:
				if foot > 0.0:
					_side(m, &"concrete", a, right[k], b, right[k + 1], side, half, 0.0, half, CURB, s, s2)
					_side(m, &"concrete", a, right[k], b, right[k + 1], side, half, CURB, edge, CURB, s, s2)
				elif side < 0.0 and (e.get("fork", "") == "a" and k == 0 or e.get("fork", "") == "b" and k == p.size() - 2):
					continue           # two halves are still one road here
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, edge, 0.0, edge, top, s, s2)          # parapet, inside
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, edge, top, edge + 0.3, top, s, s2)
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, edge + 0.3, top, edge + 0.3, -_skirt(mid), s, s2)
			elif e.deck == "pier":
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half, 0.0, half + 0.2, -0.12, s, s2)
			elif walks:
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half, 0.0, half, CURB, s, s2)
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half, CURB, half + wide, CURB, s, s2)
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half + wide, CURB, half + wide + 0.5, -DROP, s, s2)
			else:
				_side(m, &"verge", a, right[k], b, right[k + 1], side, half, 0.0, half + SHOULDER, -DROP, s, s2)
		if bridge:
			_strip(m, &"concrete", a, right[k], b, right[k + 1], edge + 0.3, -DECK, -edge - 0.3, -DECK, s, s2, info)
			if k % 4 == 2 and not e.has("frames"):
				_pillar(m, a, half)
		s = s2


## A speed hump, `s` m along: rises out of the road and goes back into it, with bars of paint up both slopes.
func _hump(e: Dictionary, s: float) -> void:
	var row: Dictionary = Humps.rows()[e.cls]
	var spot := Humps.spot(e, s)
	var at: Vector3 = spot[0]
	var dir: Vector3 = spot[1]
	var right := Vector3(-dir.z, 0.0, dir.x).normalized()
	var wide := Humps.half(e)
	var long := float(row.long)
	var look: float = LOOK.painted if Graph.classes()[e.cls].paint else LOOK.broken
	var m := _merger(at)
	at -= _corner(at)
	var across := [-wide, -wide + float(row.side), wide - float(row.side), wide]
	var put := func(x: float, a: float, up: float) -> Vector3:
		return at + right * x + dir * a + Vector3.UP * (Humps.shape(row, wide, a, x) + up)
	const STEPS := 10
	for k in STEPS:
		var a := (float(k) / STEPS - 0.5) * long
		var b := (float(k + 1) / STEPS - 0.5) * long
		for c in 3:
			var x0: float = across[c]
			var x1: float = across[c + 1]
			var p: Array[Vector3] = [put.call(x0, a, 0.0), put.call(x0, b, 0.0), put.call(x1, b, 0.0), put.call(x1, a, 0.0)]
			m.quad(&"road", Merge.Class.ALWAYS, p, [Vector2(x0, s + a), Vector2(x0, s + b), Vector2(x1, s + b), Vector2(x1, s + a)] as Array[Vector2], Color.WHITE, Vector2(float(e.width) * 0.5, look))
		if not bool(row.marks) or k in [0, 4, 5, STEPS - 1]:
			continue
		var x := -wide + float(row.side) + 0.1
		while x + 0.4 < wide - float(row.side):
			var q: Array[Vector3] = [put.call(x, a, 0.012), put.call(x, b, 0.012), put.call(x + 0.4, b, 0.012), put.call(x + 0.4, a, 0.012)]
			m.quad(&"stripe", Merge.Class.PROPS, q, [Vector2(q[0].x, q[0].z), Vector2(q[1].x, q[1].z), Vector2(q[2].x, q[2].z), Vector2(q[3].x, q[3].z)] as Array[Vector2], Color.WHITE, Vector2(50.0, LOOK.stripe))
			x += 0.9


## A strip between two cross-section points (offset right, height), from one road point to the next. Faces up when the
## first offset is left of the second.
static func _strip(m: Merge, mat: StringName, a: Vector3, ra: Vector3, b: Vector3, rb: Vector3, x0: float, y0: float, x1: float, y1: float, s: float, s2: float, info: Vector2) -> void:
	var p: Array[Vector3] = [a + ra * x0 + Vector3.UP * y0, b + rb * x0 + Vector3.UP * y0, b + rb * x1 + Vector3.UP * y1, a + ra * x1 + Vector3.UP * y1]
	var across := x1 if absf(x1 - x0) > 0.02 else x0 + absf(y1 - y0)       # upright faces measure their height
	var uv: Array[Vector2] = [Vector2(x0, s), Vector2(x0, s2), Vector2(across, s2), Vector2(across, s)]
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
	var even := 0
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
		even += int(graph.edges[int(arm.edge)].surface == "tarmac")
	var middle: Vector3 = graph.nodes[n].pos
	middle.y = y / arms.size()
	var o := _corner(middle)
	var m := _merger(middle)
	var look: float = LOOK.loose if loose == arms.size() else (LOOK.joint if even == arms.size() else LOOK.junction)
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
		if k % 2 == 1 and _finish_side(m, arms, k / 2, a, b, o):
			continue
		if k % 2 == 1:                 # an open side between two arms
			var out := Vector3(b.z - a.z, 0.0, a.x - b.x).normalized() * SHOULDER + Vector3.DOWN * DROP
			var q: Array[Vector3] = [a - o, a + out - o, b + out - o, b - o]
			var quv: Array[Vector2] = [Vector2.ZERO, Vector2(SHOULDER, 0), Vector2(SHOULDER, 4), Vector2(0, 4)]
			m.quad(&"verge", Merge.Class.ALWAYS, q, quv, Color.WHITE)


## How far a bridge's side wall hangs down: just the deck, or to the ground where that is close.
func _skirt(at: Vector3) -> float:
	if not ground.is_valid():
		return DECK
	var up := at.y - float(ground.call(at.x, at.z))
	return up + 0.6 if up < 4.0 else DECK


## The open side between two arms where it isn't bare ground: a sidewalk corner in the city, a parapet on a bridge.
## a = the first arm's right corner, b = the next arm's left. False if neither fits.
func _finish_side(m: Merge, arms: Array, k: int, a: Vector3, b: Vector3, o: Vector3) -> bool:
	var one: Dictionary = arms[k]
	var two: Dictionary = arms[(k + 1) % arms.size()]
	var e1 := graph.edges[int(one.edge)]
	var e2 := graph.edges[int(two.edge)]
	if e1.deck != "" and e2.deck != "":
		var span := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var out := Vector3(span.z, 0.0, -span.x).normalized()
		if span.length() < 2.0 or e1.deck == "pier":
			return true                # the point where a ramp leaves
		var n := maxi(ceili(span.length() / 8.0), 1)
		for i in n:
			var p := a.lerp(b, float(i) / n) - o
			var q := a.lerp(b, float(i + 1) / n) - o
			_wall(m, p, q, 0.9, 0.0)
			_wall(m, q + out * 0.3, p + out * 0.3, 0.9, -DECK)
			var up := Vector3.UP * 0.9
			m.quad(&"concrete", Merge.Class.ALWAYS, [p + up, p + out * 0.3 + up, q + out * 0.3 + up, q + up] as Array[Vector3],
				[Vector2.ZERO, Vector2(0.3, 0), Vector2(0.3, 8), Vector2(0, 8)] as Array[Vector2], Color.WHITE)
		return true
	if float(one.walk) <= 0.0 and float(two.walk) <= 0.0:
		return false
	var a2 := a + _out_of(one, 1.0) * float(one.walk)
	var b2 := b + _out_of(two, -1.0) * float(two.walk)
	var up := Vector3.UP * CURB - o
	var ring: Array[Vector3] = [a + up]
	for p: Vector3 in [a2 + up, b2 + up, b + up]:
		if p.distance_to(ring[ring.size() - 1]) > 0.06:
			ring.append(p)
	_wall(m, b - o, a - o, CURB, 0.0)
	for i in range(1, ring.size() - 1):
		var t: Array[Vector3] = [ring[0], ring[i], ring[i + 1]]
		var uv: Array[Vector2] = []
		for p: Vector3 in t:
			uv.append(Vector2(p.x + o.x, p.z + o.z))
		if (t[2] - t[0]).cross(t[1] - t[0]).y < 0.0:
			t = [t[0], t[2], t[1]]
			uv = [uv[0], uv[2], uv[1]]
		m.tri(&"concrete", Merge.Class.ALWAYS, t, uv, Color.WHITE)
	return true


## Sideways off an arm, seen leaving the node: 1 = to its right.
func _out_of(arm: Dictionary, side: float) -> Vector3:
	var p := _trimmed(int(arm.edge))
	var r := _rights(p)
	return (r[0] if int(arm.side) == 0 else -r[r.size() - 1]) * side


## An upright strip from p to q, seen with p on the left... and from the other side too, because a parapet has two.
static func _wall(m: Merge, p: Vector3, q: Vector3, top: float, bottom: float) -> void:
	var c: Array[Vector3] = [p + Vector3.UP * bottom, p + Vector3.UP * top, q + Vector3.UP * top, q + Vector3.UP * bottom]
	var w := p.distance_to(q)
	m.quad(&"concrete", Merge.Class.ALWAYS, c, [Vector2(0, bottom), Vector2(0, top), Vector2(w, top), Vector2(w, bottom)] as Array[Vector2], Color.WHITE)
	c.reverse()
	m.quad(&"concrete", Merge.Class.ALWAYS, c, [Vector2(w, bottom), Vector2(w, top), Vector2(0, top), Vector2(0, bottom)] as Array[Vector2], Color.WHITE)


## White bars across every arm that has sidewalks, where three or more streets meet, and a stop line behind them.
func _crosswalks(n: int) -> void:
	var arms := _arms(n)
	if arms.filter(func(a: Dictionary) -> bool: return float(a.walk) > 0.0).size() < 3:
		return
	for arm: Dictionary in arms:
		if float(arm.walk) <= 0.0 or float(arm.half) < 4.0:
			continue
		var p := _trimmed(int(arm.edge))
		var from_end := int(arm.side) == 1
		var out := _out_of(arm, 1.0)
		var near := along(p, 0.4, from_end)
		var far := along(p, 3.2, from_end)
		var x := -float(arm.half) + 0.6
		while x < float(arm.half) - 0.5:
			_stripe(near + out * x, far + out * x, out * 0.45)
			x += 0.95
		# Traffic coming in keeps to its right, which is our left.
		var bar := along(p, 4.2, from_end)
		_stripe(bar - out * (float(arm.half) - 0.5), bar - out * 0.4, (bar - near).normalized() * 0.4)


func _stripe(a: Vector3, b: Vector3, side: Vector3) -> void:
	var o := _corner(a) - Vector3.UP * 0.02
	var p: Array[Vector3] = [a - o, b - o, b + side - o, a + side - o]
	if (p[2] - p[0]).cross(p[1] - p[0]).y < 0.0:
		p.reverse()
	_merger(a).quad(&"stripe", Merge.Class.PROPS, p, [Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(b.x, b.z) + Vector2(side.x, side.z), Vector2(a.x, a.z) + Vector2(side.x, side.z)] as Array[Vector2],
		Color.WHITE, Vector2(50.0, LOOK.stripe))
