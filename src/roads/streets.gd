extends RefCounted
## Finding one's way over the road graph: what street is this, and the way to somewhere. Works on any machine, keeps nothing.

const Graph := preload("res://src/roads/graph.gd")
const CORNER := 24.0               # m from a junction that is still "at the corner"
const TURN_BACK := 70.0            # m a way that starts against where we are heading counts as longer


## The closest road: {edge, s: m along it from a, at, off: m away}, or {} with no roads. up counts three times, so that the
## viaduct isn't the street under it.
static func nearest(g: Graph, at: Vector3, drivable: bool = true, named: bool = false) -> Dictionary:
	var best := {}
	var least := INF
	var mid := Vector2i(floori(at.x / Graph.NEAR), floori(at.z / Graph.NEAR))
	var near := g.near()
	var from := maxi(maxi(g.near_box.position.x - mid.x, mid.x - g.near_box.end.x), maxi(maxi(g.near_box.position.y - mid.y, mid.y - g.near_box.end.y), 0))
	var most := from + g.near_box.size.x + g.near_box.size.y + 2
	for ring in range(from, most):     # squares further and further out, until nothing closer can come
		if (ring - 1) * Graph.NEAR > least:
			break
		for x in range(-ring, ring + 1):
			for z: int in (range(-ring, ring + 1) if absi(x) == ring else [-ring, ring] if ring > 0 else [0]):
				for t: Array in near.get(mid + Vector2i(x, z), []):
					var i: int = t[0]
					var e := g.edges[i]
					if drivable and not g.drivable(i) or named and String(e.name) == "" or String(e.deck) in Graph.HIDDEN:
						continue
					var p: PackedVector3Array = e.points
					var k: int = t[1]
					var q := Geometry3D.get_closest_point_to_segment(at, p[k], p[k + 1])
					var d := ((q - at) * Vector3(1, 3, 1)).length()
					if d < least or d == least and not best.is_empty() and i < int(best.edge):
						least = d
						best = {"edge": i, "s": float(t[2]) + p[k].distance_to(q), "at": q, "off": (q - at).length()}
	return best


## The street someone stands in, "" when it has no name.
static func street(g: Graph, at: Vector3) -> String:
	var n := nearest(g, at, false, true)
	return String(g.edges[int(n.edge)].name) if not n.is_empty() and float(n.off) < 90.0 else ""


## For a dispatcher: "1st Avenue and Cedar Street", "1st Avenue near Cedar Street".
static func place(g: Graph, at: Vector3) -> String:
	var n := nearest(g, at, false, true)
	if n.is_empty():
		return ""
	var e := g.edges[int(n.edge)]
	var own := String(e.name)
	var first := float(n.s) < float(e.length) * 0.5
	for node: int in [int(e.a) if first else int(e.b), int(e.b) if first else int(e.a)]:
		for i: int in g.nodes[node].edges:
			var other := String(g.edges[i].name)
			if other != "" and other != own:
				var near := (g.nodes[node].pos as Vector3).distance_to(at) < CORNER + float(e.width)
				return "%s %s %s" % [own, "and" if near else "near", other]
	return own


## The way by road, empty if there is none. heading: which way we are going, or zero.
static func way(g: Graph, from: Vector3, to: Vector3, heading: Vector3 = Vector3.ZERO) -> PackedVector3Array:
	var a := nearest(g, from)
	var b := nearest(g, to)
	if a.is_empty() or b.is_empty():
		return PackedVector3Array()
	var ea := g.edges[int(a.edge)]
	var eb := g.edges[int(b.edge)]
	var best := PackedVector3Array()
	var least := INF
	for l: int in _sides(g, ea):
		var dir := int(g.lanes[l].dir)
		var cost := 0.0
		if heading != Vector3.ZERO and _along(ea.points, float(a.s)).dot(heading) * dir < -0.3:
			cost = TURN_BACK
		if a.edge == b.edge and (float(b.s) - float(a.s)) * dir >= 0.0:
			var cut := _cut(ea.points, float(a.s), float(b.s))
			if absf(float(b.s) - float(a.s)) + cost < least:
				least = absf(float(b.s) - float(a.s)) + cost
				best = cut
			continue
		for m: int in _sides(g, eb):
			var lanes := g.route(l, m)
			if lanes.size() < 2:
				continue
			var pts := _cut(ea.points, float(a.s), float(ea.length) if dir > 0 else 0.0)
			for i in range(1, lanes.size() - 1):
				var e := g.edges[int(g.lanes[lanes[i]].edge)]
				pts.append_array(_cut(e.points, 0.0, float(e.length)) if int(g.lanes[lanes[i]].dir) > 0 else _cut(e.points, float(e.length), 0.0))
			pts.append_array(_cut(eb.points, 0.0 if int(g.lanes[m].dir) > 0 else float(eb.length), float(b.s)))
			var long := Graph.length_of(pts) + cost
			if long < least:
				least = long
				best = pts
	return best


## m from the way, and how much of it is left from there.
static func progress(pts: PackedVector3Array, at: Vector3) -> Vector2:
	var least := INF
	var left := 0.0
	var run := 0.0
	for i in range(pts.size() - 1, 0, -1):
		var q := Geometry3D.get_closest_point_to_segment(at, pts[i], pts[i - 1])
		var d := Vector2(q.x - at.x, q.z - at.z).length()
		if d < least:
			least = d
			left = run + pts[i].distance_to(q)
		run += pts[i].distance_to(pts[i - 1])
	return Vector2(least, left)


## One lane for each way an edge can be driven.
static func _sides(g: Graph, e: Dictionary) -> Array:
	var out := {}
	for l: int in e.lanes:
		out[int(g.lanes[l].dir)] = l
	return out.values()


static func _along(p: PackedVector3Array, s: float) -> Vector3:
	for i in p.size() - 1:
		s -= p[i].distance_to(p[i + 1])
		if s <= 0.0:
			return (p[i + 1] - p[i]).normalized()
	return (p[-1] - p[-2]).normalized()


## The part between two places on a line, backwards if b comes first.
static func _cut(p: PackedVector3Array, a: float, b: float) -> PackedVector3Array:
	if a > b:
		var back := _cut(p, b, a)
		back.reverse()
		return back
	var out := PackedVector3Array()
	var run := 0.0
	for i in p.size() - 1:
		var d := p[i].distance_to(p[i + 1])
		if d < 0.001:
			continue
		if run + d >= a and run <= b:
			if out.is_empty():
				out.append(p[i].lerp(p[i + 1], clampf((a - run) / d, 0.0, 1.0)))
			out.append(p[i].lerp(p[i + 1], clampf((b - run) / d, 0.0, 1.0)))
		run += d
	return out
