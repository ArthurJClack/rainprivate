extends RefCounted
## What the bakes read: raw heights, a surface splat, roads, buildings, trees, water. One loader per kind of source;
## everything after this is the same for the test island, a 16-bit heightmap or the real state.

const Graph := preload("res://src/roads/graph.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const SNAP_ROAD := 9.0             # a loose road end this close to another road joins it

var name := ""
var x0 := 0.0                      # world position of sample (0, 0)
var z0 := 0.0
var cell := 6.0                    # m between samples
var nx := 0
var nz := 0
var heights := PackedFloat32Array()
var splat := PackedByteArray()     # one surface row per sample; empty = worked out from height and slope
var outside := -30.0               # height past the edge of the data
var graph := Graph.new()
var buildings: Array = []          # {type, x, y, z, w, d, h, rot, district}
var trees: Array = []              # [x, y, z, scale, kind]
var creeks: Array = []             # [PackedVector3Array]
var ponds: Array = []              # {x, z, y, rx, rz}
var piers: Array = []              # {a: [x, z], b: [x, z], hw: half width, y: deck height}
var towns: Array = []              # {x, z, id, agency}
# What a built city has on top of that (src/bake/waterfront.gd fills these, src/bake/buildings.gd draws them):
var parcels: Array = []            # {id, x0, x1, z0, z1, y, face: Vector2 to the street, style, use, floors, brand, name, coarse, corner, seed, juris, beat}
var pads: Array = []               # {xs, ys, z0, z1, mat}: paving, straight along z; mat = "lawn" for a lawn
var halls: Array = []              # {id, x0, x1, z0, z1, y, h, wall, sign, market, seed}: long gabled halls
var boxes: Array = []              # {mat, size, xf (world), color, cls, info}
var copies: Array = []             # {key, at, yaw}: street furniture
var ladders: Array = []            # {x, y, z, top, yaw}: the way you face climbing it
var highway: RefCounted = null      # src/bake/highway.gd: what stands along the freeways
var signs: Array = []              # {text, at, n: the way it faces, h, color}: big letters on something
var street_trees: Array = []       # [x, y, z, scale, true: in the grass, without a plate round it]
var holes: Array = []              # where rooms go below the paving: [[Rect2 in x and z, floor y], ...]
var places := {"doors": [], "ladders": [], "seats": [], "parcels": [], "spawns": [], "parking": [], "props": [], "gates": [], "blocks": [], "rooms": [], "land": [], "signs": []}    # what the game needs to find again


## Smooth (Catmull-Rom) height at a world point.
func height(x: float, z: float) -> float:
	var u := (x - x0) / cell
	var v := (z - z0) / cell
	var i := floori(u)
	var j := floori(v)
	if i < 0 or j < 0 or i >= nx - 1 or j >= nz - 1:
		return outside
	u -= i
	v -= j
	var r := PackedFloat32Array([0, 0, 0, 0])
	for k in 4:
		var row := clampi(j + k - 1, 0, nz - 1) * nx
		r[k] = cubic_interpolate(heights[row + i], heights[row + i + 1], heights[row + maxi(i - 1, 0)], heights[row + mini(i + 2, nx - 1)], u)
	return cubic_interpolate(r[1], r[2], r[0], r[3], v)


func splat_at(x: float, z: float) -> int:
	var i := clampi(roundi((x - x0) / cell), 0, nx - 1)
	var j := clampi(roundi((z - z0) / cell), 0, nz - 1)
	return splat[j * nx + i]


## A square 16-bit little-endian .r16 heightmap, 0..65535 mapped to low..high m, centered on the world origin,
## with an optional splat of one byte per sample.
static func from_r16(p_name: String, path: String, p_cell: float, low: float, high: float, splat_path: String = "") -> RefCounted:
	var s := new()
	var raw := FileAccess.get_file_as_bytes(path)
	var n := int(sqrt(raw.size() / 2.0))
	if n * n * 2 != raw.size() or n < 2:
		push_error("map: %s is not a square 16-bit heightmap" % path)
		return null
	s.name = p_name
	s.nx = n
	s.nz = n
	s.cell = p_cell
	s.x0 = -(n - 1) * p_cell * 0.5
	s.z0 = s.x0
	s.heights.resize(n * n)
	for i in n * n:
		s.heights[i] = lerpf(low, high, raw.decode_u16(i * 2) / 65535.0)
	if splat_path != "":
		s.splat = FileAccess.get_file_as_bytes(splat_path)
		if s.splat.size() != n * n:
			push_error("map: %s doesn't match its heightmap" % splat_path)
			return null
	s.graph.finish()
	return s


## The Skerrow test island's layout export (docs/systems/terrain.md).
static func from_layout(p_name: String, path: String) -> RefCounted:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("map: %s doesn't parse" % path)
		return null
	var d: Dictionary = parsed
	var s := new()
	s.name = p_name
	var g: Dictionary = d.grid
	s.x0 = float(g.x0)
	s.z0 = float(g.z0)
	s.cell = float(g.cell)
	s.nx = int(g.nx)
	s.nz = int(g.nz)
	s.heights = PackedFloat32Array(d.heights as Array)
	s.buildings = d.buildings
	s.trees = d.trees
	s.ponds = d.ponds
	s.piers = d.piers
	for c: Array in d.creeks:
		s.creeks.append(_points(c))
	for t: Dictionary in d.districts:
		s.towns.append({"x": float(t.x), "z": float(t.z), "id": String(t.id), "agency": String(t.agency)})
	s._roads(d.roads)
	return s


static func _points(list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Array in list:
		out.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
	return out


## The district whose center is nearest: enough for jurisdiction and "is this a town" on the test island.
func district(x: float, z: float) -> Dictionary:
	var best: Dictionary = {"id": "", "agency": "county"}
	var bd := INF
	for t: Dictionary in towns:
		var dd := Vector2(x - float(t.x), z - float(t.z)).length_squared()
		if dd < bd:
			bd = dd
			best = t
	return best


func _roads(list: Array) -> void:
	var named: Dictionary = {}
	for r: Dictionary in list:
		var pts := _points(r.points)
		if pts.size() < 2:
			continue
		var ends: Array[int] = [-1, -1]
		for k in 2:
			var key: Variant = r["from" if k == 0 else "to"]
			var at := pts[0] if k == 0 else pts[pts.size() - 1]
			if key != null:
				if not named.has(key):
					named[key] = graph.add_node(at)
				ends[k] = named[key]
		if ends[0] < 0:
			ends[0] = graph.add_node(pts[0])
		if ends[1] < 0:
			ends[1] = graph.add_node(pts[pts.size() - 1])
		var mid := pts[pts.size() / 2]
		var town := district(mid.x, mid.z)
		graph.add_edge(ends[0], ends[1], String(r["class"]), pts, {"name": String(r.name) if r.name != null else "", "width": float(r.width),
			"juris": String(town.agency), "deck": String(r.deck) if r.deck != null else ""})
	_join_loose_ends()
	graph.finish()


## Lanes, dirt roads and trails in the layout often just stop against another road. Join them there: onto a node if one
## is close, else by cutting the other road. What is left over is a real dead end and gets marked.
func _join_loose_ends() -> void:
	for n in graph.nodes.size():
		var node := graph.nodes[n]
		if (node.edges as Array).size() != 1:
			continue
		var mine := int((node.edges as Array)[0])
		var at: Vector3 = node.pos
		var car: bool = graph.edges[mine].cls != "trail"
		var best := SNAP_ROAD
		var hit: Array = []
		for i in graph.edges.size():
			var e := graph.edges[i]
			if i == mine or (car and e.cls == "trail") or e.deck == "tunnel":
				continue
			var pts: PackedVector3Array = e.points
			var reach := float(e.width) * 0.5
			for k in pts.size() - 1:
				if absf(pts[k].x - at.x) > 40.0 or absf(pts[k].z - at.z) > 40.0:
					continue
				var q := Geometry3D.get_closest_point_to_segment(at, pts[k], pts[k + 1])
				var d := Vector2(q.x - at.x, q.z - at.z).length() - reach
				if d < best and absf(q.y - at.y) < (8.0 if e.deck == "" else 4.0):
					best = d
					hit = [i, k, q]
		if hit.is_empty():
			node.dead_end = true
			continue
		var e := graph.edges[int(hit[0])]
		var q: Vector3 = hit[2]
		var onto := -1
		for side: int in [int(e.a), int(e.b)]:
			if (graph.nodes[side].pos as Vector3).distance_to(q) < 12.0:
				onto = side
		if onto < 0:
			onto = graph.split_edge(int(hit[0]), int(hit[1]), q)
		if onto != n:
			_move_end(mine, n, onto)


func _move_end(edge: int, from: int, to: int) -> void:
	var e := graph.edges[edge]
	var pts: PackedVector3Array = e.points
	var p: Vector3 = graph.nodes[to].pos
	if int(e.a) == from:
		e.a = to
		pts.insert(0, p)
	else:
		e.b = to
		pts.append(p)
	e.points = _ramp(pts, int(e.a) == to)
	e.length = Graph.length_of(e.points)
	(graph.nodes[from].edges as Array).clear()
	if not (graph.nodes[to].edges as Array).has(edge):
		(graph.nodes[to].edges as Array).append(edge)


## Eases a road up or down to the height of the junction it was just joined to, at one in eight.
static func _ramp(pts: PackedVector3Array, at_start: bool) -> PackedVector3Array:
	if at_start:
		pts.reverse()
	var n := pts.size()
	var lift := pts[n - 1].y - pts[n - 2].y
	var reach := absf(lift) * 8.0
	var gone := pts[n - 1].distance_to(pts[n - 2])
	for k in range(n - 2, 0, -1):
		if gone >= reach:
			break
		pts[k].y += lift * (1.0 - gone / reach)
		gone += pts[k].distance_to(pts[k - 1])
	if at_start:
		pts.reverse()
	return pts
