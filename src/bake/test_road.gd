extends RefCounted
## The proving ground: 10 km of winding two-lane road over made-up hills, with villages, woods and side roads along it.
## For the performance gate and for driving tests. Always the same, because everything comes from one seed.

const MapSource := preload("res://src/bake/map_source.gd")
const HALF := 5000.0               # the road runs from -HALF to HALF along x
const WIDE := 760.0
const CELL := 8.0
const SEED := 1210


static func make(name: String) -> MapSource:
	var s := MapSource.new()
	s.name = name
	s.cell = CELL
	s.x0 = -HALF - 120.0
	s.z0 = -WIDE
	s.nx = int((HALF + 120.0) * 2.0 / CELL) + 1
	s.nz = int(WIDE * 2.0 / CELL) + 1
	s.outside = 0.0
	var hills := FastNoiseLite.new()
	hills.seed = SEED
	hills.frequency = 0.0011
	hills.fractal_octaves = 4
	s.heights.resize(s.nx * s.nz)
	for j in s.nz:
		for i in s.nx:
			s.heights[j * s.nx + i] = 45.0 + 60.0 * hills.get_noise_2d(s.x0 + i * CELL, s.z0 + j * CELL)
	var r := RandomNumberGenerator.new()
	r.seed = SEED
	var road := _line(s)
	var g := s.graph
	var step := 100                # points per edge: a junction with a side road every kilometer or so
	var from := g.add_node(road[0], true)
	var k := 0
	while k < road.size() - 1:
		var last := mini(k + step, road.size() - 1)
		if road.size() - 1 - last < step / 2:
			last = road.size() - 1
		var to := g.add_node(road[last], last == road.size() - 1)
		g.add_edge(from, to, "main", road.slice(k, last + 1), {"name": "Proving Ground Road", "width": 8.5, "speed": 100.0 / 3.6})
		if last < road.size() - 1:
			_side_road(s, to, road[last], 1.0 if (last / step) % 2 == 0 else -1.0)
		_houses(s, road, k, last, r)
		from = to
		k = last
	g.finish()
	for n in 9000:
		var x := r.randf_range(-HALF, HALF)
		var z := r.randf_range(-WIDE + 30.0, WIDE - 30.0)
		if absf(z - _z(x)) > 16.0 and hills.get_noise_2d(x * 3.0, z * 3.0 + 900.0) > -0.05:
			s.trees.append([x, s.height(x, z), z, r.randf_range(0.8, 1.4), int(r.randf() < 0.2)])
	return s


static func _z(x: float) -> float:
	return 230.0 * sin(x / 410.0) + 90.0 * sin(x / 151.0 + 1.3) + 25.0 * sin(x / 67.0)


## A point about every 10 m, with the hills smoothed out along the way.
static func _line(s: MapSource) -> PackedVector3Array:
	var raw := PackedVector3Array()
	var x := -HALF
	while x <= HALF:
		var z := _z(x)
		raw.append(Vector3(x, s.height(x, z), z))
		var slope := (_z(x + 1.0) - z)
		x += 10.0 / sqrt(1.0 + slope * slope)
	var out := raw.duplicate()
	for pass_ in 3:
		for i in raw.size():
			var sum := 0.0
			var n := 0
			for d in range(-8, 9):
				if i + d >= 0 and i + d < raw.size():
					sum += out[i + d].y
					n += 1
			out[i].y = sum / n
	return out


static func _side_road(s: MapSource, node: int, at: Vector3, side: float) -> void:
	var pts := PackedVector3Array([at])
	for k in range(1, 21):
		var z := at.z + side * k * 10.0
		var x := at.x + 12.0 * sin(k * 0.3)
		pts.append(Vector3(x, lerpf(at.y, s.height(x, z), smoothstep(0.0, 8.0, k)), z))
	s.graph.add_edge(node, s.graph.add_node(pts[pts.size() - 1], true), "dirt", pts, {"width": 5.5})


static func _houses(s: MapSource, road: PackedVector3Array, a: int, b: int, r: RandomNumberGenerator) -> void:
	var town := (a / 100) % 3 == 1
	var i := a + 4
	while i < b - 4:
		for side: float in [-1.0, 1.0]:
			if r.randf() < (0.9 if town else 0.12):
				var d := (road[i + 1] - road[i - 1]).normalized()
				var w := r.randf_range(9.0, 15.0)
				var deep := r.randf_range(8.0, 12.0)
				var p := road[i] + Vector3(-d.z, 0, d.x) * side * (12.0 + deep * 0.5)
				s.buildings.append({"type": ["house", "brick", "shopflat", "row", "cabin"][r.randi() % 5], "x": p.x, "y": s.height(p.x, p.z), "z": p.z,
					"w": w, "d": deep, "h": r.randf_range(4.0, 9.5), "rot": atan2(-d.z, d.x)})
		i += 2
