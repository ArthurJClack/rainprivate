extends RefCounted
## What lies between the street and buildings that stand far back from it: planted strips, rows of parking with a tree or a lamp every
## few places, lawns with benches (rows of data/forecourts.json, by district). Beds and stripes go into the map, the rest are props.

const PATH := "res://data/forecourts.json"
const Rng := preload("res://src/core/rng.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const PLACE := 2.9                 # m of a row that one car takes
const LONG := 4.8                  # and how far back it reaches
const CURB := 0.12


## city: src/bake/city.gd with the district in use that `r` lies in. r: the paving, its west side at the sidewalk of the street.
static func dress(city: Object, row: Dictionary, r: Rect2, id: String) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = Rng.mix(int(city.d.seed), "forecourt " + id)
	var gates: Array = (row.gates as Array).map(func(g: float) -> float: return r.position.y + r.size.y * g)
	for b: Array in row.beds:
		_bed(city, row, b, r, gates, dice)
	for k in (row.rows as Array).size():
		_row(city, row, row.rows[k], r, gates, dice, k)
	for g: Array in row.things:
		var z := r.position.y + r.size.y * float(g[0])
		for t: Array in g[1]:
			var x := r.position.x + float(t[1])
			var at := Vector3(x, _y(city, x) + float(t[4]), z + float(t[2]))
			if t[0] == "bench":
				city._seat(at, deg_to_rad(float(t[3])))
			else:
				city._prop(String(t[0]), at, deg_to_rad(float(t[3])))


static func _y(city: Object, x: float) -> float:
	return city.street_y(x) + city.LIFT


## A strip of grass with a curb, open where one drives in.
static func _bed(city: Object, row: Dictionary, b: Array, r: Rect2, gates: Array, dice: RandomNumberGenerator) -> void:
	var from := r.position.y + 1.0
	for g: float in gates + [r.end.y - 1.0 + float(row.gate) * 0.5]:
		var to := g - float(row.gate) * 0.5
		if to - from > 3.0:
			var x0 := r.position.x + float(b[0])
			var x1 := r.position.x + float(b[1])
			grass(city, x0, x1, from, to)
			var z := from + dice.randf_range(2.0, 5.0)
			while z < to - 2.0:
				var x := dice.randf_range(minf(x0 + 1.5, (x0 + x1) * 0.5), maxf(x1 - 1.5, (x0 + x1) * 0.5))
				if not _taken(row, r, x, z):
					city.s.street_trees.append([x, _y(city, x) + CURB, z, dice.randf_range(0.6, 0.95), true])
				z += float(b[2]) * dice.randf_range(0.7, 1.3)
		from = g + float(row.gate) * 0.5


static func _taken(row: Dictionary, r: Rect2, x: float, z: float) -> bool:
	for g: Array in row.things:
		var mid := r.position.y + r.size.y * float(g[0])
		if (g[1] as Array).any(func(t: Array) -> bool: return Vector2(r.position.x + float(t[1]) - x, mid + float(t[2]) - z).length() < 2.6):
			return true
	return false


## Cars side by side, nose to the west (turn 1) or the east (-1), with a bed at both ends and after every few.
static func _row(city: Object, row: Dictionary, l: Array, r: Rect2, gates: Array, dice: RandomNumberGenerator, islands: int) -> void:
	var x := r.position.x + float(l[0])
	var y := _y(city, x)
	var n := int((r.size.y - 14.0) / PLACE)
	var z := r.position.y + (r.size.y - (n - 1) * PLACE) * 0.5
	for i in n:
		var here := z + i * PLACE
		if gates.any(func(g: float) -> bool: return absf(here - g) < float(row.gate) * 0.5 + 0.5):
			continue
		if i % int(row.every) == 0 or i == n - 1:
			grass(city, x - LONG * 0.5, x + LONG * 0.5, here - 1.1, here + 1.1)
			if islands % 3 == 1:
				city._prop("lamp", Vector3(x, y + CURB, here), -PI * 0.5)
			else:
				city.s.street_trees.append([x + dice.randf_range(-0.8, 0.8), y + CURB, here, dice.randf_range(0.5, 0.75), true])
			islands += 1
			continue
		if (i + 1) % int(row.every) != 0:
			city._box("glow", Vector3(LONG, 0.02, 0.1), Vector3(x, y + 0.012, here + PLACE * 0.5), Color(0.4, 0.4, 0.38), Basis(), Merge.Class.PROPS)
		if dice.randf() < float(row.full):
			city.s.places.parking.append({"x": x, "y": y, "z": here, "yaw": PI * 0.5 * float(l[1])})


## Grass with a curb round it, on top of the paving.
static func grass(city: Object, x0: float, x1: float, z0: float, z1: float) -> void:
	var y := _y(city, (x0 + x1) * 0.5) + CURB
	city.s.pads.append({"xs": [x0, x1], "ys": [y, y], "z0": z0, "z1": z1, "mat": "lawn"})
	var mid := Vector3((x0 + x1) * 0.5, y - 0.1, (z0 + z1) * 0.5)
	for k: float in [-1.0, 1.0]:
		city._box("concrete", Vector3(x1 - x0 + 0.3, 0.24, 0.15), Vector3(mid.x, mid.y, mid.z + k * ((z1 - z0) * 0.5 + 0.075)), Color(0.78, 0.78, 0.74))
		city._box("concrete", Vector3(0.15, 0.24, z1 - z0), Vector3(mid.x + k * ((x1 - x0) * 0.5 + 0.075), mid.y, mid.z), Color(0.78, 0.78, 0.74))
