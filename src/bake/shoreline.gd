extends RefCounted
## Dresses the quay where the city has no piers: grass with trees, paths, a railing, and scenes of things that stand about
## (rows of data/shoreline.json). Paving and railings go into the map, everything else is a prop one can move or break.

const PATH := "res://data/shoreline.json"
const Rng := preload("res://src/core/rng.gd")
const BLOCK := 40.0                # m from one path to the next
const PATHWAY := 5.0               # m wide
const LADDER := 50.0               # m from where the quay begins, and again every 96 m: a ladder comes up (city.gd's _quay_wall)


## city: src/bake/city.gd. x = the quay's edge, back = where the sidewalk of the street begins, y = how high it all lies.
static func dress(city: Object, x: float, back: float, y: float, z0: float, z1: float) -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var done := z0
	for s: Dictionary in rows.stretches:
		var a := maxf(z0, float(s.z[0]))
		var b := minf(z1, float(s.z[1]))
		if b - a < BLOCK:
			continue
		var r := RandomNumberGenerator.new()
		r.seed = Rng.mix(int(city.d.seed), "shore %d" % int(a))
		var z := a
		while z < b - 0.01:
			var end := minf(z + BLOCK, b)
			_block(city, s, rows[s.as], r, x, back, y, z, end)
			z = end
		if s.rail:
			_rail(city, x, y, a, b, z0)
		done += b - a
	if done < z1 - 0.01:
		push_error("shoreline: no row covers all of %.0f .. %.0f" % [z0, z1])


static func _pad(city: Object, x0: float, x1: float, y: float, z0: float, z1: float, lawn := false) -> void:
	var p := {"xs": [x0, x1], "ys": [y, y], "z0": z0, "z1": z1}
	if lawn:
		p.mat = "lawn"
	city.s.pads.append(p)


static func _block(city: Object, s: Dictionary, scenes: Array, r: RandomNumberGenerator, x: float, back: float, y: float, z0: float, z1: float) -> void:
	var from := x + float(s.lawn[0])
	var to := x + float(s.lawn[1])
	var grass := maxf(z1 - PATHWAY, z0)
	_pad(city, x + 0.6, from, y, z0, z1)
	_pad(city, to, back, y, z0, z1)
	_pad(city, from, to, y, z0, grass, true)
	_pad(city, from, to, y, grass, z1)
	var mid := (z0 + grass) * 0.5
	_scene(city, _pick(scenes, "walk", r), x, y, mid + r.randf_range(-5.0, 5.0))
	_scene(city, _pick(scenes, "grass", r), (from + to) * 0.5, y, mid + r.randf_range(-3.0, 3.0))
	_scene(city, _pick(scenes, "path", r), x, y, (grass + z1) * 0.5)
	if int(floorf(z0 / BLOCK)) % int(s.lamps) == 0:
		city._prop("lamp", Vector3(from + 0.4, y, z1 + 0.45), -PI * 0.5)
		var lamp: Array = city.s.places.props[-1]
		lamp[5] = 0.0                  # the quay is flat, whatever the hill behind it does
		lamp[6] = 0.0
	if float(s.trees) > 0.0:
		var z := z0 + r.randf_range(1.5, 4.0)
		while z < grass - 1.0:
			var at := r.randf_range(from + 1.4, to - 1.4)
			if city._free(at, z, 2.4):
				city.s.street_trees.append([at, y, z, r.randf_range(0.6, 0.95), true])
			z += float(s.trees) * r.randf_range(0.6, 1.3)


static func _pick(scenes: Array, where: String, r: RandomNumberGenerator) -> Dictionary:
	var sum := 0.0
	for c: Dictionary in scenes:
		if c.where == where:
			sum += float(c.often)
	var n := r.randf() * sum
	for c: Dictionary in scenes:
		if c.where == where:
			n -= float(c.often)
			if n < 0.0:
				return c
	return {}


static func _scene(city: Object, c: Dictionary, x: float, y: float, z: float) -> void:
	for t: Array in c.get("things", []):
		var at := Vector3(x + float(t[1]), y + float(t[4]), z + float(t[2]))
		if t[0] == "bench":
			city._seat(at, deg_to_rad(float(t[3])))
		else:
			city._prop(String(t[0]), at, deg_to_rad(float(t[3])))


static func _rail(city: Object, x: float, y: float, a: float, b: float, wall: float) -> void:
	var z := a + 1.5
	while z < b - 1.4:
		if absf(fposmod(z - wall, 96.0) - LADDER) > 2.4:
			city._copy("rail", Vector3(x + 0.35, y, z), 0.0)
		z += 3.0
