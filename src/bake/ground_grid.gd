extends RefCounted
## The finished ground of a map: heights every 4 m and surfaces every 2 m, cut to whole 512 m tiles, with the roads
## pressed into it. Every terrain mesh, collider and lookup is read from here, so they can't disagree.

const Cells := preload("res://src/world/cells.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const Roads := preload("res://src/bake/road_bake.gd")
const MapSource := preload("res://src/bake/map_source.gd")
const STEP := 4.0
const SURF := 2.0
const STRAY := 14.0                # m an edge between two kinds of wild ground may be off, at most
const SINK := 0.35                 # the ground lies this far under a road, so it can't poke through
const PIT := 0.5                   # and this far under a floor
const APRON := 3.4                 # full depth reaches this far past the road's edge (a bit over half a step's diagonal)
const BLEND := 11.0                # then this far back up or down to the natural ground

var src: MapSource
var tile0 := Vector2i.ZERO         # first tile
var tiles := Vector2i.ZERO         # how many
var x0 := 0.0
var z0 := 0.0
var nx := 0                        # height samples, one more than there are steps
var nz := 0
var h := PackedFloat32Array()
var sx := 0                        # surface samples
var sz := 0
var surf := PackedByteArray()


func _init(source: MapSource) -> void:
	src = source
	var a := Vector2i(floori(src.x0 / Cells.TILE), floori(src.z0 / Cells.TILE))
	var b := Vector2i(ceili((src.x0 + (src.nx - 1) * src.cell) / Cells.TILE), ceili((src.z0 + (src.nz - 1) * src.cell) / Cells.TILE))
	tile0 = a
	tiles = b - a
	x0 = a.x * Cells.TILE
	z0 = a.y * Cells.TILE
	nx = int(tiles.x * Cells.TILE / STEP) + 1
	nz = int(tiles.y * Cells.TILE / STEP) + 1
	sx = int(tiles.x * Cells.TILE / SURF)
	sz = int(tiles.y * Cells.TILE / SURF)
	_sample()
	_press_roads()
	_dig()
	_paint()


func _sample() -> void:
	h.resize(nx * nz)
	if src.cell == STEP and src.x0 == x0 and src.z0 == z0 and src.nx == nx and src.nz == nz:
		h = src.heights.duplicate()    # already what is asked for
		return
	var rows := _on_threads(nz, func(j: int) -> PackedFloat32Array:
		var row := PackedFloat32Array()
		row.resize(nx)
		for i in nx:
			row[i] = src.height(x0 + i * STEP, z0 + j * STEP)
		return row)
	h = PackedFloat32Array()
	for row: PackedFloat32Array in rows:
		h.append_array(row)


## Runs fn(i) for 0..n-1 on worker threads and returns the results in order.
static func _on_threads(n: int, fn: Callable) -> Array:
	var out: Array = []
	out.resize(n)
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: out[i] = fn.call(i), n, -1, true, "bake")
	WorkerThreadPool.wait_for_group_task_completion(task)
	return out


## Height between samples, on the same two triangles the meshes use.
func height(x: float, z: float) -> float:
	var u := clampf((x - x0) / STEP, 0.0, nx - 1.001)
	var v := clampf((z - z0) / STEP, 0.0, nz - 1.001)
	var i := int(u)
	var j := int(v)
	return on_triangle(h[j * nx + i], h[j * nx + i + 1], h[(j + 1) * nx + i], h[(j + 1) * nx + i + 1], u - i, v - j)


## One quad, split from (1, 0) to (0, 1).
static func on_triangle(h00: float, h10: float, h01: float, h11: float, u: float, v: float) -> float:
	if u + v <= 1.0:
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)


func normal(i: int, j: int) -> Vector3:
	var l := h[j * nx + maxi(i - 1, 0)]
	var r := h[j * nx + mini(i + 1, nx - 1)]
	var u := h[maxi(j - 1, 0) * nx + i]
	var d := h[mini(j + 1, nz - 1) * nx + i]
	return Vector3(l - r, 2.0 * STEP, u - d).normalized()


## Presses every road into the ground. Where two roads overlap, the lower one wins, so the ground never
## pokes through either; between roads a sample follows the nearest.
func _press_roads() -> void:
	var gap := PackedFloat32Array()     # distance past the nearest road's edge
	var want := PackedFloat32Array()
	gap.resize(h.size())
	want.resize(h.size())
	gap.fill(INF)
	for e: Dictionary in src.graph.edges:
		if e.deck != "":
			continue
		var trail: bool = e.cls == "trail"
		var half := float(e.width) * 0.5 + Roads.shoulder(e, 1.0)
		var reach := half + (APRON + BLEND if not trail else STEP)
		var pts: PackedVector3Array = e.points
		for k in pts.size() - 1:
			var a := pts[k]
			var b := pts[k + 1]
			var ab := Vector2(b.x - a.x, b.z - a.z)
			var len2 := maxf(ab.length_squared(), 0.0001)
			for j in range(maxi(ceili((minf(a.z, b.z) - reach - z0) / STEP), 0), mini(floori((maxf(a.z, b.z) + reach - z0) / STEP), nz - 1) + 1):
				for i in range(maxi(ceili((minf(a.x, b.x) - reach - x0) / STEP), 0), mini(floori((maxf(a.x, b.x) + reach - x0) / STEP), nx - 1) + 1):
					var p := Vector2(x0 + i * STEP - a.x, z0 + j * STEP - a.z)
					var t := clampf(p.dot(ab) / len2, 0.0, 1.0)
					var d := (p - ab * t).length() - half
					if trail:
						d += BLEND       # a trail only smooths the ground under it, and never wins from a road
					var at := j * nx + i
					var y := lerpf(a.y, b.y, t) - (SINK if not trail else 0.0)
					if d < APRON and gap[at] < APRON:
						want[at] = minf(want[at], y)
						gap[at] = minf(gap[at], d)
					elif d < gap[at]:
						gap[at] = d
						want[at] = y
	for at in h.size():
		if gap[at] < APRON + BLEND:
			h[at] = lerpf(want[at], h[at], smoothstep(APRON, APRON + BLEND, gap[at]))


## Out of the rooms that lie deeper than the street at their back. The paving hides the slope of the pit around them.
func _dig() -> void:
	for p: Array in src.holes:
		var r: Rect2 = p[0]
		var y := float(p[1]) - PIT
		for j in range(maxi(floori((r.position.y - z0) / STEP), 0), mini(ceili((r.end.y - z0) / STEP), nz - 1) + 1):
			for i in range(maxi(floori((r.position.x - x0) / STEP), 0), mini(ceili((r.end.x - x0) / STEP), nx - 1) + 1):
				h[j * nx + i] = minf(h[j * nx + i], y)


func _paint() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var ids := {}
	for id: String in ["grass", "sand", "rock", "mud", "forest_floor", "gravel"]:
		ids[id] = Surfaces.index(id)
	var wild: Array = [ids.grass, ids.forest_floor, ids.sand, ids.mud]
	var stray := FastNoiseLite.new()
	stray.frequency = 0.045
	# Woods: count trees per 16 m square, and call it forest floor where they stand close.
	var woods: Dictionary = {}
	for t: Array in src.trees:
		var key := Vector2i(floori(float(t[0]) / 16.0), floori(float(t[2]) / 16.0))
		woods[key] = int(woods.get(key, 0)) + 1
	var rows := _on_threads(sz, func(j: int) -> PackedByteArray:
		var row := PackedByteArray()
		row.resize(sx)
		var z := z0 + (j + 0.5) * SURF
		for i in sx:
			var x := x0 + (i + 0.5) * SURF
			if not src.splat.is_empty():
				row[i] = src.splat_at(x, z)
				if row[i] in wild:
					# The land is drawn in coarse squares: where grass turns into woods or beach the edge wanders instead.
					var near := src.splat_at(x + stray.get_noise_2d(x, z) * STRAY, z + stray.get_noise_2d(x + 517.0, z - 311.0) * STRAY)
					if near in wild:
						row[i] = near
				continue
			var y := height(x, z)
			var slope := absf(height(x + 2.0, z) - height(x - 2.0, z)) + absf(height(x, z + 2.0) - height(x, z - 2.0))
			var wob := noise.get_noise_2d(x, z)
			var id: int = ids.grass
			if slope > 3.4 + wob:
				id = ids.rock
			elif y < 1.6 + wob * 1.2:
				id = ids.sand if y > -1.5 else ids.mud
			elif int(woods.get(Vector2i(floori(x / 16.0), floori(z / 16.0)), 0)) >= 2:
				id = ids.forest_floor
			row[i] = id
		return row)
	surf = PackedByteArray()
	for row: PackedByteArray in rows:
		surf.append_array(row)
	# Roads over everything, small ones first so a main road wins where they cross.
	var order: Array = range(src.graph.edges.size())
	order.sort_custom(func(a: int, b: int) -> bool: return float(src.graph.edges[a].width) < float(src.graph.edges[b].width))
	for e: int in order:
		if src.graph.edges[e].deck in ["", "bridge"] and not src.graph.edges[e].has("frames"):
			_paint_road(src.graph.edges[e])


func _paint_road(e: Dictionary) -> void:
	var id := Surfaces.index(String(e.surface))
	var half := float(e.width) * 0.5
	var pts: PackedVector3Array = e.points
	for k in pts.size() - 1:
		var a := Vector2(pts[k].x, pts[k].z)
		var b := Vector2(pts[k + 1].x, pts[k + 1].z)
		var lo := a.min(b) - Vector2(half, half) - Vector2(x0, z0)
		var hi := a.max(b) + Vector2(half, half) - Vector2(x0, z0)
		for j in range(maxi(int(lo.y / SURF), 0), mini(int(hi.y / SURF), sz - 1) + 1):
			for i in range(maxi(int(lo.x / SURF), 0), mini(int(hi.x / SURF), sx - 1) + 1):
				var p := Vector2(x0 + (i + 0.5) * SURF, z0 + (j + 0.5) * SURF)
				if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= half:
					surf[j * sx + i] = id
