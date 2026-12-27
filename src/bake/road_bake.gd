extends RefCounted
## Road surfaces, junction patches, curbs, sidewalks and bridge decks from the graph, written into each cell's merger.
## Paint, cracks, patches, potholes and puddles are drawn by src/render/road.gdshader from the coordinates put here:
##   UV  = (m right of the center line, m along the road)      UV2 = (half width, look: see LOOK)
## A tunnel is only kept in the graph: it needs holes in the terrain first.

const Graph := preload("res://src/roads/graph.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Cells := preload("res://src/world/cells.gd")
const Humps := preload("res://src/roads/humps.gd")
const LOOK := {"painted": 0.0, "plain": 1.0, "broken": 2.0, "loose": 3.0, "junction": 4.0, "stripe": 5.0, "oneway": 6.0, "smooth": 7.0, "joint": 8.0, "rumble": 9.0}
const SHOULDER := 1.6
const DROP := 0.75
const PAVED := {1.0: 2.4, -1.0: 1.2}      # m of asphalt beside a freeway's lanes: to stop on the right, to be frightened on the left
const RUMBLE := [0.1, 0.5]          # m from the lanes' edge: from where to where the rumble strip is milled
const FALL := 0.03                 # m the outer edge of that lies lower, so that ramps win where the two overlap
const CURB := 0.14
const WALK := 1.9
const DECK := 0.9
const CAP := 0.15                  # m the curb is wide: these four and src/render/walk.gdshader belong together
const PANEL := 1.8                 # m of sidewalk between two joints
const RAMP := [0.3, 1.05, 2.55, 3.3]   # m from where the sidewalk begins: a crossing's ramp slopes in, is down, slopes out
const RAMP_DEEP := 1.55            # m from the curb to the top of it
const LIP := 0.012                 # m a ramp ends above the gutter
const STYLES := [0, 0, 1, 0, 3]    # how a street's sidewalks were made, by its name: 0 a grid, 1 big slabs, 3 brick along the curb

var graph: Graph
var holes: Array = []              # MapSource.holes: passages go through under a sidewalk
var ground := Callable()           # (x, z) -> m: low bridges get walls down to it (ramps)
var _corners: Dictionary = {}      # Merge -> the corner of its cell
var fine := false                  # near enough for ramps and slabs that stick up
var towns: Callable                # (x, z) -> bool: does this road get sidewalks here
var _cells: Dictionary             # cell -> Merge
var _trees: Dictionary = {}        # 4 m squares -> places of street trees
var _trims: Dictionary = {}        # Vector2i(edge, 0 at a / 1 at b) -> m cut off for the junction


func _init(g: Graph, cells: Dictionary, in_town: Callable) -> void:
	graph = g
	_cells = cells
	towns = in_town


## What roots will lift the sidewalk: [x, y, z, ...] each.
func plant(trees: Array) -> void:
	for t: Array in trees:
		var c := Vector2i(floori(float(t[0]) / 4.0), floori(float(t[2]) / 4.0))
		if not _trees.has(c):
			_trees[c] = []
		(_trees[c] as Array).append(Vector2(float(t[0]), float(t[2])))


func _near_tree(p: Vector3, reach: float) -> bool:
	for i in 9:
		for t: Vector2 in _trees.get(Vector2i(floori(p.x / 4.0) + i % 3 - 1, floori(p.z / 4.0) + i / 3 - 1), []):
			if t.distance_to(Vector2(p.x, p.z)) < reach:
				return true
	return false


## Does a freeway have shoulders here? Its ramps and its bridges are too narrow for them.
static func shoulder(e: Dictionary, side: float) -> float:
	return float(PAVED[side]) if e.cls == "freeway" and e.deck == "" and e.get("oneway", false) and float(e.width) > 8.0 else 0.0


## The shoulder of a freeway: asphalt with a rumble strip in it, then the slope down.
func _shoulder(m: Merge, a: Vector3, ra: Vector3, b: Vector3, rb: Vector3, side: float, half: float, wide: float, s: float, s2: float, color: Color) -> void:
	var steps: Array = [[0.0, RUMBLE[0], LOOK.oneway], [RUMBLE[0], RUMBLE[1], LOOK.rumble], [RUMBLE[1], wide, LOOK.oneway]]
	for p: Array in steps:
		_side(m, &"road", a, ra, b, rb, side, half + float(p[0]), -FALL * float(p[0]) / wide, half + float(p[1]), -FALL * float(p[1]) / wide, s, s2, Vector2(half, p[2]), color)
	_side(m, &"verge", a, ra, b, rb, side, half + wide, -FALL, half + wide + SHOULDER, -DROP, s, s2, Vector2(half + wide, SHOULDER))


## What the shaders know about a street besides its shape: src/render/road.gdshader and src/render/walk.gdshader. Two blocks of a
## street were paved by the same people in the same year, and named after the same tree.
static func _number(e: Dictionary) -> float:
	return float(hash("paved " + String(e.name)) % 240) / 255.0


static func _walk_color(e: Dictionary) -> Color:
	var n := _number(e)
	return Color(float(STYLES[hash("walk " + String(e.name)) % STYLES.size()]) / 8.0, fposmod(n * 7.31, 1.0), n)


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
	_corners[_cells[id]] = _corner(at)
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
	var ramps: Array = []              # m along where a crossing's ramp starts
	if fine:
		if _crossed(int(e.a)) and half >= 4.0:
			ramps.append(s + float(RAMP[0]))
		if _crossed(int(e.b)) and half >= 4.0:
			ramps.append(float(e.length) - float(_trims.get(Vector2i(i, 1), 0.0)) - float(RAMP[3]))
	s += float(e.get("from", 0.0))     # joints and dashes go on where the last piece of the same freeway ended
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
		var walks: bool = c.walks and e.deck == "" and bool(towns.call(mid.x, mid.z))
		var made := Color(0.0 if walks else (0.75 if bridge and e.cls == "freeway" else 1.0), 0.0 if e.surface == "tarmac_slabs" or e.get("poured", false) else 1.0, _number(e))
		_strip(m, &"road", a, right[k], b, right[k + 1], -half, 0.0, half, 0.0, s, s2, info, made)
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
				if e.cls == "freeway":     # its foot slopes out, so that a wheel climbs it before the door does
					_side(m, &"concrete", a, right[k], b, right[k + 1], side, edge - 0.20, 0.07, edge, 0.32, s, s2)
					_side(m, &"concrete", a, right[k], b, right[k + 1], side, edge - 0.20, 0.0, edge - 0.20, 0.07, s, s2)
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, edge, 0.0, edge, top, s, s2)          # parapet, inside
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, edge, top, edge + 0.3, top, s, s2)
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, edge + 0.3, top, edge + 0.3, -_skirt(mid), s, s2)
			elif e.deck == "pier":
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half, 0.0, half + 0.2, -0.12, s, s2)
			elif walks:
				_walk(m, e, a, right[k], b, right[k + 1], side, half, wide, s, s2, ramps)
				_side(m, &"concrete", a, right[k], b, right[k + 1], side, half + wide, CURB, half + wide + 0.5, -0.4 if _over_hole(p[k] + right[k] * side * (half + wide + 0.2), p[k + 1] + right[k + 1] * side * (half + wide + 0.2)) else -DROP, s, s2)
			elif shoulder(e, side) > 0.0:
				_shoulder(m, a, right[k], b, right[k + 1], side, half, shoulder(e, side), s, s2, made)
			else:
				_side(m, &"verge", a, right[k], b, right[k + 1], side, half, 0.0, half + SHOULDER, -DROP, s, s2, Vector2(half, SHOULDER))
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
static func _strip(m: Merge, mat: StringName, a: Vector3, ra: Vector3, b: Vector3, rb: Vector3, x0: float, y0: float, x1: float, y1: float, s: float, s2: float, info: Vector2, color: Color = Color.WHITE) -> void:
	var p: Array[Vector3] = [a + ra * x0 + Vector3.UP * y0, b + rb * x0 + Vector3.UP * y0, b + rb * x1 + Vector3.UP * y1, a + ra * x1 + Vector3.UP * y1]
	var across := x1 if absf(x1 - x0) > 0.02 else x0 + absf(y1 - y0)       # upright faces measure their height
	var uv: Array[Vector2] = [Vector2(x0, s), Vector2(x0, s2), Vector2(across, s2), Vector2(across, s)]
	m.quad(mat, Merge.Class.ALWAYS, p, uv, color, info)


## The same strip on one side of the road, wound so it faces up and out on both.
static func _side(m: Merge, mat: StringName, a: Vector3, ra: Vector3, b: Vector3, rb: Vector3, side: float, x0: float, y0: float, x1: float, y1: float, s: float, s2: float, info: Vector2 = Vector2.ZERO, color: Color = Color.WHITE) -> void:
	if side > 0.0:
		_strip(m, mat, a, ra, b, rb, x0, y0, x1, y1, s, s2, info, color)
	else:
		_strip(m, mat, a, ra, b, rb, -x1, y1, -x0, y0, s, s2, info, color)


## Do people cross here on painted bars?
func _crossed(n: int) -> bool:
	return _arms(n).filter(func(a: Dictionary) -> bool: return float(a.walk) > 0.0).size() >= 3


## The sidewalk on one side of a piece of road, with its curb. ramps: where one goes down, if that falls within this piece.
func _walk(m: Merge, e: Dictionary, a: Vector3, ra: Vector3, b: Vector3, rb: Vector3, side: float, half: float, wide: float, s: float, s2: float, ramps: Array) -> void:
	var color := _walk_color(e)
	var info := Vector2(half, wide)
	var cuts: Array = ramps.filter(func(r: float) -> bool: return r >= s - 0.01 and r + 3.0 <= s2 + 0.01 and wide > RAMP_DEEP)
	cuts.sort()
	var at := func(x: float) -> float: return (x - s) / maxf(s2 - s, 0.001)
	var flat := func(from: float, to: float) -> void:
		if to - from < 0.02:
			return
		var t0: float = at.call(from)
		var t1: float = at.call(to)
		var p := a.lerp(b, t0)
		var q := a.lerp(b, t1)
		var rp := ra.lerp(rb, t0)
		var rq := ra.lerp(rb, t1)
		_curb(m, p, rp, q, rq, side, half, CURB, CURB, from, to, wide, color)
		_side(m, &"walk", p, rp, q, rq, side, half, CURB, half + wide, CURB, from, to, info, color)
		if fine:
			_roots(m, p, rp, q, rq, side, half, wide, from, to, color)
	var done := s
	for r: float in cuts:
		if r < done - 0.01:
			continue
		flat.call(done, r)
		var top: Array[float] = [CURB, LIP, LIP, CURB]
		for k in 3:
			var from := r + float(RAMP[k]) - float(RAMP[0])
			var to := r + float(RAMP[k + 1]) - float(RAMP[0])
			var t0: float = at.call(from)
			var t1: float = at.call(to)
			var p := a.lerp(b, t0)
			var q := a.lerp(b, t1)
			var rp := ra.lerp(rb, t0) * side
			var rq := ra.lerp(rb, t1) * side
			_curb(m, p, rp * side, q, rq * side, side, half, top[k], top[k + 1], from, to, wide, color)
			var c: Array[Vector3] = [p + rp * half + Vector3.UP * top[k], q + rq * half + Vector3.UP * top[k + 1], q + rq * (half + RAMP_DEEP) + Vector3.UP * CURB, p + rp * (half + RAMP_DEEP) + Vector3.UP * CURB]
			var v0 := from - r - 1.5
			var v1 := to - r - 1.5
			var uv: Array[Vector2] = [Vector2(0, v0), Vector2(0, v1), Vector2(RAMP_DEEP, v1), Vector2(RAMP_DEEP, v0)]
			if side < 0.0:
				c.reverse()
				uv.reverse()
			m.quad(&"walk", Merge.Class.ALWAYS, c, uv, color, Vector2(-1.0, wide))
		var t2: float = at.call(r)
		var t3: float = at.call(r + 3.0)
		_side(m, &"walk", a.lerp(b, t2), ra.lerp(rb, t2), a.lerp(b, t3), ra.lerp(rb, t3), side, half + RAMP_DEEP, CURB, half + wide, CURB, r, r + 3.0, info, color)
		done = r + 3.0
	flat.call(done, s2)


## The upright face of a curb, y0 m high at one end and y1 at the other.
func _curb(m: Merge, a: Vector3, ra: Vector3, b: Vector3, rb: Vector3, side: float, half: float, y0: float, y1: float, s: float, s2: float, wide: float, color: Color) -> void:
	var p := a + ra * half * side
	var q := b + rb * half * side
	var c: Array[Vector3] = [p, q, q + Vector3.UP * y1, p + Vector3.UP * y0]
	var uv: Array[Vector2] = [Vector2(half * side, s), Vector2(half * side, s2), Vector2((half + y1) * side, s2), Vector2((half + y0) * side, s)]
	if side < 0.0:
		c.reverse()
		uv.reverse()
	m.quad(&"walk", Merge.Class.ALWAYS, c, uv, color, Vector2(half, -wide))


## Tree roots grow where the air gets in, under the joints, and lift two slabs into a roof. Now and then the frost does it.
func _roots(m: Merge, a: Vector3, ra: Vector3, b: Vector3, rb: Vector3, side: float, half: float, wide: float, s: float, s2: float, color: Color) -> void:
	var cols := roundf((wide - CAP) / 0.6)
	if cols < 5.0 or int(color.r * 8.0 + 0.5) == 1:
		return
	var from := half + CAP + floorf(cols * 0.5) * (wide - CAP) / cols
	var to := half + wide
	for n in range(ceili((s + PANEL) / (PANEL * 2.0)), floori((s2 - PANEL) / (PANEL * 2.0)) + 1):
		var mid := n * PANEL * 2.0
		var t := (mid - s) / (s2 - s)
		var here := a.lerp(b, t) + ra.lerp(rb, t) * side * from
		var world := here + _of(m)
		var r := RandomNumberGenerator.new()
		r.seed = hash("root %d %d" % [roundi(world.x * 4.0), roundi(world.z * 4.0)])
		if r.randf() > (0.8 if _near_tree(world, 2.6) else 0.02):
			continue
		var up: Array[float] = [r.randf_range(0.018, 0.045), 0.0]
		up[1] = maxf(up[0] - r.randf_range(0.006, 0.022), 0.006)
		var info := Vector2(half, wide)
		for k in 2:
			var end := mid + (PANEL if k == 1 else -PANEL)
			var t1 := (end - s) / (s2 - s)
			var put := func(x: float, y: float, u: float) -> Vector3: return a.lerp(b, u) + ra.lerp(rb, u) * side * x + Vector3.UP * (CURB + y)
			var c: Array[Vector3] = [put.call(from, 0.001, t1), put.call(from, up[k], t), put.call(to, up[k], t), put.call(to, 0.001, t1)]
			var uv: Array[Vector2] = [Vector2(from * side, end), Vector2(from * side, mid), Vector2(to * side, mid), Vector2(to * side, end)]
			if (c[2] - c[0]).cross(c[1] - c[0]).y < 0.0:
				c.reverse()
				uv.reverse()
			m.quad(&"walk", Merge.Class.ALWAYS, c, uv, color, info)
			# The edge that came up with it, on the side one sees.
			var e: Array[Vector3] = [put.call(from, 0.0, t1), put.call(from, up[k], t), put.call(from, 0.0, t)]
			if (e[2] - e[0]).cross(e[1] - e[0]).dot(ra * side) > 0.0:
				e.reverse()
			m.tri(&"concrete", Merge.Class.PROPS, e, [Vector2(0, 0), Vector2(1.8, 0.02), Vector2(1.8, 0)] as Array[Vector2], Color(0.5, 0.5, 0.48))
		var low := minf(up[0], up[1])
		var high := maxf(up[0], up[1])
		var f: Array[Vector3] = []
		for q: Array in [[from, low], [from, high], [to, high], [to, low]]:
			f.append(a.lerp(b, t) + ra.lerp(rb, t) * side * float(q[0]) + Vector3.UP * (CURB + float(q[1])))
		if (f[2] - f[0]).cross(f[1] - f[0]).dot((b - a) * (1.0 if up[0] > up[1] else -1.0)) < 0.0:
			f.reverse()
		m.quad(&"concrete", Merge.Class.PROPS, f, [Vector2(0, 0), Vector2(0, 0.02), Vector2(1.7, 0.02), Vector2(1.7, 0)] as Array[Vector2], Color(0.42, 0.42, 0.40))


## Where a merger's own zero lies in the world.
func _of(m: Merge) -> Vector3:
	return _corners.get(m, Vector3.ZERO)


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
	var through := _through(arms)
	if not through.is_empty():
		_split(n, through)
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
		if through.is_empty():
			m.tri(&"road", Merge.Class.ALWAYS, tri, uv, Color.WHITE, Vector2(50.0, look))
		if k % 2 == 1 and _finish_side(m, arms, k / 2, a, b, o):
			continue
		if k % 2 == 1 and not through.is_empty() and graph.edges[int(arms[k / 2].edge)].deck == "":
			continue                   # _split() has done it
		if k % 2 == 1:                 # an open side between two arms
			var out := Vector3(b.z - a.z, 0.0, a.x - b.x).normalized() * SHOULDER + Vector3.DOWN * DROP
			var q: Array[Vector3] = [a - o, a + out - o, b + out - o, b - o]
			var quv: Array[Vector2] = [Vector2.ZERO, Vector2(SHOULDER, 0), Vector2(SHOULDER, 4), Vector2(0, 4)]
			m.quad(&"verge", Merge.Class.ALWAYS, q, quv, Color.WHITE)


## Where a ramp leaves a freeway or comes onto it: [the arm traffic comes in on, the one it goes on by, the ramp]. Else nothing.
func _through(arms: Array) -> Array:
	if arms.size() != 3:
		return []
	var out: Array = [null, null, null]
	for arm: Dictionary in arms:
		var e := graph.edges[int(arm.edge)]
		if e.cls != "freeway" or not e.get("oneway", false):
			return []
		out[(0 if int(arm.side) == 1 else 1) if float(e.width) > 8.0 else 2] = arm
	return out if not null in out else []


## The lanes go straight on and keep their lines; the ramp's asphalt fans out beside them.
func _split(n: int, arms: Array) -> void:
	var ends: Array = []               # [point, right] at the end of each arm, the way traffic runs
	for arm: Dictionary in arms:
		var p := _trimmed(int(arm.edge))
		var r := _rights(p)
		var k := 0 if int(arm.side) == 0 else p.size() - 1
		ends.append([p[k], r[k]])
	var e := graph.edges[int(arms[0].edge)]
	var ramp := graph.edges[int(arms[2].edge)]
	var half := float(arms[0].half)
	var leaves := int(arms[2].side) == 0
	var deck: bool = e.deck == "bridge"
	var mid: Vector3 = graph.nodes[n].pos
	var points: Array = [ends[0], [mid, ends[0][1]], ends[1]]
	var s := float(e.get("from", 0.0)) + float(e.length) - float(_trims.get(Vector2i(int(arms[0].edge), 1), 0.0))
	var color := Color(0.6, 0.0 if e.get("poured", false) else 1.0, _number(e))      # 0.6: the line on the right is dotted here
	for k in 2:
		var a: Vector3 = points[k][0]
		var b: Vector3 = points[k + 1][0]
		var o := _corner((a + b) * 0.5)
		var m := _merger((a + b) * 0.5)
		var s2 := s + a.distance_to(b)
		_strip(m, &"road", a - o, points[k][1], b - o, points[k + 1][1], -half, 0.0, half, 0.0, s, s2, Vector2(half, LOOK.oneway), color)
		if not deck:
			_shoulder(m, a - o, points[k][1], b - o, points[k + 1][1], -1.0, half, float(PAVED[-1.0]), s, s2, color)
		s = s2
	# The ramp's end, and where the freeway's edge is across from it and at the far end, where the fan is only a point.
	var tip: Array = ends[0] if leaves else ends[1]
	var by: Array = ends[1] if leaves else ends[0]
	var rh := float(ramp.width) * 0.5
	var near: Vector3 = (ends[2][0] as Vector3) - (ends[2][1] as Vector3) * rh
	var far: Vector3 = (ends[2][0] as Vector3) + (ends[2][1] as Vector3) * rh
	var from: Vector3 = (tip[0] as Vector3) + (tip[1] as Vector3) * half
	var edge: Vector3 = (by[0] as Vector3) + (by[1] as Vector3) * half
	var o2 := _corner(mid)
	var m2 := _merger(mid)
	var look := Vector2(50.0, LOOK.joint)
	_flat(m2, &"road", [from, edge, near], o2, look)
	_flat(m2, &"road", [from, near, far], o2, look)
	if not deck:
		var wide := float(PAVED[1.0])
		var out: Vector3 = tip[1]
		var a3 := from + out * wide + Vector3.DOWN * FALL
		_flat(m2, &"road", [from, far, a3], o2, look)
		var b3: Vector3 = far + (ends[2][1] as Vector3) * SHOULDER + Vector3.DOWN * DROP
		var a4 := a3 + out * SHOULDER + Vector3.DOWN * (DROP - FALL)
		_flat(m2, &"verge", [a3, far, b3], o2, Vector2.ZERO)
		_flat(m2, &"verge", [a3, b3, a4], o2, Vector2.ZERO)


## A triangle that faces up, whichever way round it was given.
func _flat(m: Merge, mat: StringName, p: Array, o: Vector3, info: Vector2) -> void:
	var t: Array[Vector3] = [p[0] - o, p[1] - o, p[2] - o]
	if (t[2] - t[0]).cross(t[1] - t[0]).length() < 0.01:
		return
	if (t[2] - t[0]).cross(t[1] - t[0]).y < 0.0:
		t.reverse()
	var uv: Array[Vector2] = []
	for q in t:
		uv.append(Vector2(q.x + o.x, q.z + o.z))
	m.tri(mat, Merge.Class.ALWAYS, t, uv, Color.WHITE, info)


## Does a passage go through under that line? The paving stays, but its edge has to end above it.
func _over_hole(a: Vector3, b: Vector3) -> bool:
	var line := Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z)).grow(0.01)
	return holes.any(func(h: Array) -> bool: return h.size() > 2 and (h[0] as Rect2).intersects(line))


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
	var up := Vector3.UP * CURB
	var color := _walk_color(e1 if float(one.walk) >= float(two.walk) else e2)
	var line := _rounded(one, two, a, b)
	# The back of the corner, seen from the middle of its curb, then the curb itself.
	var s := 0.0
	var back: Array[Vector3] = []
	for i in line.size():
		var way := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		back.append(line[i] + Vector3(way.z, 0.0, -way.x).normalized() * (CAP if fine else 0.001))
	if back[line.size() / 2].distance_to(a2) + back[line.size() / 2].distance_to(b2) > line[line.size() / 2].distance_to(a2) + line[line.size() / 2].distance_to(b2):
		for i in back.size():
			back[i] = line[i] * 2.0 - back[i]
	for i in line.size() - 1:
		var p := line[i]
		var q := line[i + 1]
		var s2 := s + p.distance_to(q)
		_facing(m, [p - o, q - o, q + up - o, p + up - o], [Vector2(1.0, s), Vector2(1.0, s2), Vector2(1.0 + CURB, s2), Vector2(1.0 + CURB, s)], p - back[i], color, Vector2(1.0, -99.0))
		if fine:
			_facing(m, [p + up - o, q + up - o, back[i + 1] + up - o, back[i] + up - o], [Vector2(1.0, s), Vector2(1.0, s2), Vector2(1.0 + CAP, s2), Vector2(1.0 + CAP, s)], Vector3.UP, color, Vector2(1.0, 99.0))
		s = s2
	var ring: Array[Vector3] = []
	for p: Vector3 in [b2, a2] + back:
		if ring.is_empty() or p.distance_to(ring[ring.size() - 1]) > 0.06:
			ring.append(p)
	for i in range(1, ring.size() - 1):
		var t: Array[Vector3] = [ring[0] + up - o, ring[i] + up - o, ring[i + 1] + up - o]
		var uv: Array[Vector2] = [Vector2(ring[0].x, ring[0].z), Vector2(ring[i].x, ring[i].z), Vector2(ring[i + 1].x, ring[i + 1].z)]
		if (t[2] - t[0]).cross(t[1] - t[0]).y < 0.0:
			t = [t[0], t[2], t[1]]
			uv = [uv[0], uv[2], uv[1]]
		m.tri(&"walk", Merge.Class.ALWAYS, t, uv, color, Vector2(0.0, 99.0))
	return true


## The curb round a corner from a to b: a quarter circle that leaves both streets straight, or a plain line where they don't turn.
func _rounded(one: Dictionary, two: Dictionary, a: Vector3, b: Vector3) -> Array[Vector3]:
	var straight: Array[Vector3] = [a, b]
	var da := _out_of(one, 1.0)
	var db := _out_of(two, -1.0)
	var in_a := Vector2(-da.z, da.x)           # along each arm, toward the junction
	var in_b := Vector2(db.z, -db.x)
	var hit: Variant = Geometry2D.line_intersects_line(Vector2(a.x, a.z), in_a, Vector2(b.x, b.z), in_b)
	if hit == null:
		return straight
	var c := Vector3((hit as Vector2).x, (a.y + b.y) * 0.5, (hit as Vector2).y)
	var fa := (Vector2(c.x - a.x, c.z - a.z)).dot(in_a)
	var fb := (Vector2(c.x - b.x, c.z - b.z)).dot(in_b)
	if fa < 0.8 or fb < 0.8 or fa > 14.0 or fb > 14.0:
		return straight
	var out: Array[Vector3] = []
	var n := 5 if fine else 2
	for i in n + 1:
		out.append(a.bezier_interpolate(a.lerp(c, 0.5523), b.lerp(c, 0.5523), b, float(i) / n))
	return out


## A quad whose front looks the way of `out`, whichever way round its corners were given.
static func _facing(m: Merge, p: Array[Vector3], uv: Array[Vector2], out: Vector3, color: Color, info: Vector2) -> void:
	if (p[2] - p[0]).cross(p[1] - p[0]).dot(out) < 0.0:
		p.reverse()
		uv.reverse()
	m.quad(&"walk", Merge.Class.ALWAYS, p, uv, color, info)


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
