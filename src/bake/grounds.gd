extends RefCounted
## What lies behind the buildings of a campus or a strip of shops, up to the alley: parking, lawns with paths, courts, gardens, and
## yards full of pallets (data/grounds.json). Buildings only fill the first part of such a block, the rest was bare asphalt.

const PATH := "res://data/grounds.json"
const Rng := preload("res://src/core/rng.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Forecourt := preload("res://src/bake/forecourt.gd")
const CURB := Forecourt.CURB
const PLACE := Forecourt.PLACE
const LONG := Forecourt.LONG
const SHORT := 24.0                # m: less than this between two parking lots stays as it is
const GAP := 1.6                   # m from the last grass to a wall: one walks there, and doors open
const GRAY := Color(0.78, 0.78, 0.74)

var city: Object
var row: Dictionary
var scenes: Dictionary
var dice := RandomNumberGenerator.new()
var _from := 0.0                   # x at the alley, and which way the building is
var _way := 1.0
var _wide := 0.0
var _last := ""
var free := func(_x: float, _z: float) -> bool: return true


## All the blocks of the district in use. block: the start of its lots' ids. yards: the uses of lots that fill their ground themselves.
static func dress(of: Object, all: Dictionary, block: String, col: int, yards: Array) -> void:
	for side: String in ["w", "e"]:
		var here: Dictionary = (all.grounds as Dictionary).get(of.d.id, {}).get("%d%s" % [col, side], {})
		if here.is_empty():
			continue
		var spans: Array = []          # [z0, z1, x of the alley, x of the back wall] of what stands side by side
		for lot: Dictionary in of.s.parcels:
			if not String(lot.id).begins_with(block + "_") or (float((lot.face as Vector2).x) > 0.0) != (side == "e"):
				continue
			if absf((lot.face as Vector2).x) < 0.5 or String(lot.use) in yards or not lot.has("back") or not lot.has("deep"):
				continue
			var way := 1.0 if side == "e" else -1.0
			var alley := float(lot.x0) if side == "e" else float(lot.x1)
			var front := float(lot.x1) if side == "e" else float(lot.x0)
			var wall := front - way * (float(lot.back) + float(lot.deep))
			if not spans.is_empty() and absf(float(spans[-1][1]) - float(lot.z0)) < 3.0:
				spans[-1][1] = float(lot.z1)
			else:
				spans.append([float(lot.z0), float(lot.z1), alley, wall])
		for k in spans.size():
			if float(spans[k][1]) - float(spans[k][0]) < SHORT:
				continue
			var g := new()
			g.city = of
			g.row = here
			g.scenes = all.scenes
			g.dice.seed = Rng.mix(int(of.d.seed), "grounds %s %s %d" % [block, side, k])
			g._from = float(spans[k][2])
			g._way = signf(float(spans[k][3]) - float(spans[k][2]))
			g._wide = absf(float(spans[k][3]) - float(spans[k][2])) - GAP
			g._span(float(spans[k][0]) + 1.5, float(spans[k][1]) - 1.5)


## Between Front Street and the houses, under the viaduct: a planted strip, a bike path, and cars under the deck. spans: [z0, z1] from
## street to street. free(x, z) = nothing drives there: the ramps come down here.
static func strip(of: Object, all: Dictionary, spans: Array, free: Callable) -> void:
	for span: Array in spans:
		var g := new()
		g.city = of
		g.row = all.strip
		g.scenes = all.scenes
		g.free = free
		g.dice.seed = Rng.mix(int(of.d.seed), "strip %d" % int(span[0]))
		g._from = float(all.strip.from)
		g._wide = float(all.strip.to) - g._from
		var z0 := float(span[0]) + float(all.strip.keep)
		var z1 := float(span[1]) - float(all.strip.keep)
		if z1 - z0 > SHORT:
			g._span(z0, z1)


## A public parking lot: cars along its sides, where Buildings._parking paints the lines, and double rows down its middle.
static func lot(of: Object, p: Dictionary) -> void:
	var g := new()
	g.city = of
	g.dice.seed = Rng.mix(int(p.seed), "lot")
	g._way = -float((p.face as Vector2).x)
	g._from = float(p.x0) if g._way > 0.0 else float(p.x1)
	g._lot(float(p.x1) - float(p.x0), float(p.z0), float(p.z1))


func _lot(deep: float, z0: float, z1: float) -> void:
	var k := 0
	while 4.0 + (k + 1) * 2.8 < deep - 2.0:
		var x := _x(5.4 + k * 2.8)
		for side: float in [0.0, 1.0]:
			city.s.places.parking.append({"x": x, "y": _y(x) + 0.02, "z": z0 + 3.1 if side < 0.5 else z1 - 3.1, "yaw": 0.0 if side < 0.5 else PI})
		k += 1
	var n := int((z1 - z0 - 5.6 * 2.0 - 6.0) / 16.4)
	var each := (z1 - z0 - 5.6 * 2.0 - n * 10.4) / (n + 1)      # m of an aisle
	for i in n:
		var z := z0 + 5.6 + each + 5.2 + i * (each + 10.4)
		var places := int((deep - 17.0) / PLACE)
		for j in places:
			var a := 8.5 + j * PLACE
			var x := _x(a)
			var y := _y(x)
			if j % 9 == 0 or j == places - 1:
				_grass(a - 1.1, a + 1.1, z - 5.0, z + 5.0)
				if j % 18 == 9:
					city._prop("lamp", Vector3(x, y + CURB, z), 0.0)
				else:
					for end: float in [-2.6, 2.6]:
						city.s.street_trees.append([x, y + CURB, z + end + dice.randf_range(-0.6, 0.6), dice.randf_range(0.5, 0.75), true])
				continue
			if (j + 1) % 9 != 0 and j < places - 2:
				var at := _x(a + PLACE * 0.5)
				city._box("glow", Vector3(0.1, 0.02, 10.0), Vector3(at, _y(at) + 0.012, z), Color(0.4, 0.4, 0.38), _tilt(at), Merge.Class.PROPS)
			for end: float in [-1.0, 1.0]:
				city.s.places.parking.append({"x": x, "y": y, "z": z + end * 2.5, "yaw": 0.0 if end > 0.0 else PI})


func _x(across: float) -> float:
	return _from + _way * across


func _y(x: float) -> float:
	return city.street_y(x) + city.LIFT


## How the ground tilts there.
func _tilt(x: float) -> Basis:
	return Basis(Vector3.BACK, atan2(_y(x + 2.0) - _y(x - 2.0), 4.0))


func _span(z0: float, z1: float) -> void:
	var gate := float(row.gate)
	var n := maxi(1, roundi((z1 - z0) / float(row.gates)))
	var gates: Array = []
	for i in n:
		gates.append(z0 + (z1 - z0) * (i + 0.5) / n)
	for k in (row.rows as Array).size():
		var l: Array = row.rows[k]
		if float(l[0]) + LONG * 0.5 < _wide:
			_cars(float(l[0]), float(l[1]), z0, z1, gates, k)
	for w: Array in row.walks:
		if float(w[1]) < _wide + GAP:
			_slab((float(w[0]) + float(w[1])) * 0.5, (z0 + z1) * 0.5, float(w[1]) - float(w[0]), z1 - z0, Color(0.72, 0.72, 0.68), 0.015)
	if row.has("path"):
		_bike_path(row.path, z0, z1)
	for b: Array in row.beds:
		var to := minf(float(b[1]), _wide)
		if to - float(b[0]) < 1.6:
			continue
		var from := z0
		for g: float in gates + [z1 + gate * 0.5]:
			if g - gate * 0.5 - from > 5.0 and _clear(float(b[0]), to, from, g - gate * 0.5):
				_bed(float(b[0]), to, from, g - gate * 0.5, b)
			from = g + gate * 0.5
		if float(b[3]) > 0.0:
			for g: float in gates:     # a path through it
				if not _clear(float(b[0]), to, g - 2.0, g + 2.0):
					continue
				_slab((float(b[0]) + to) * 0.5, g, to - float(b[0]) + 0.6, 2.4, Color(0.72, 0.72, 0.68), 0.015)
	if row.has("yard"):
		var y: Array = row.yard
		var z := z0 + dice.randf_range(1.0, 6.0)
		while true:
			var s := _pick(y[2], float(y[1]), z1 - z)
			if s.is_empty():
				break
			var mid := minf(float(y[0]), _wide - float(s.wide) * 0.5)
			if mid - float(s.wide) * 0.5 > 0.0:
				_scene(s, mid, z + float(s.long) * 0.5, 0.0)
			z += float(s.long) + dice.randf_range(2.0, 10.0)


## One of these that fits, another than the last where there is one.
func _pick(names: Array, wide: float, long: float) -> Dictionary:
	var fit := names.filter(func(k: String) -> bool: return float(scenes[k].wide) <= wide and float(scenes[k].long) <= long)
	if fit.size() > 1:
		fit.erase(_last)
	if fit.is_empty():
		return {}
	_last = fit[dice.randi() % fit.size()]
	return scenes[_last]


func _clear(a0: float, a1: float, z0: float, z1: float) -> bool:
	var z := z0
	while z <= z1:
		for a: float in [a0, (a0 + a1) * 0.5, a1]:
			if not bool(free.call(_x(a), z)):
				return false
		z += 2.0
	return true


## Two ways, green where it begins, a dashed line down its middle.
func _bike_path(p: Array, z0: float, z1: float) -> void:
	var mid := (float(p[0]) + float(p[1])) * 0.5
	var wide := float(p[1]) - float(p[0])
	_slab(mid, (z0 + z1) * 0.5, wide, z1 - z0, Color(0.36, 0.36, 0.37), 0.012)
	for k: float in [-1.0, 1.0]:
		var end := z1 - 3.0 if k > 0.0 else z0 + 3.0
		_slab(mid, end, wide, 6.0, Color(0.1, 0.36, 0.2), 0.016)
		_slab(mid + k * (wide * 0.5 - 0.1), (z0 + z1) * 0.5, 0.08, z1 - z0, Color(0.55, 0.55, 0.53), 0.02, "glow", Merge.Class.PROPS)
	var z := z0 + 7.0
	while z < z1 - 7.0:
		_slab(mid, z, 0.09, 1.4, Color(0.6, 0.42, 0.06), 0.02, "glow", Merge.Class.PROPS)
		z += 3.6


func _cars(across: float, turn: float, z0: float, z1: float, gates: Array, k: int) -> void:
	var x := _x(across)
	var y := _y(x)
	var n := int((z1 - z0 - 6.0) / PLACE)
	var z := (z0 + z1) * 0.5 - (n - 1) * PLACE * 0.5
	var beds := k
	for i in n:
		var here := z + i * PLACE
		if gates.any(func(g: float) -> bool: return absf(here - g) < float(row.gate) * 0.5 + 0.5):
			continue
		if not _clear(across - 3.6, across + 3.6, here - 1.6, here + 1.6):
			continue
		if row.get("bare", false) and i % int(row.every) == 0:
			continue
		if not row.get("bare", false) and (i % int(row.every) == 0 or i == n - 1):
			_grass(across - LONG * 0.5, across + LONG * 0.5, here - 1.1, here + 1.1)
			if beds % 3 == 1:
				city._prop("lamp", Vector3(x, y + CURB, here), PI * 0.5 * (-1.0 if _way * turn > 0.0 else 1.0))
			else:
				city.s.street_trees.append([x + dice.randf_range(-0.8, 0.8), y + CURB, here, dice.randf_range(0.5, 0.75), true])
			beds += 1
			continue
		if (i + 1) % int(row.every) != 0:
			city._box("glow", Vector3(LONG, 0.02, 0.1), Vector3(x, y + 0.012, here + PLACE * 0.5), Color(0.4, 0.4, 0.38), _tilt(x), Merge.Class.PROPS)
		if dice.randf() < float(row.full):
			city.s.places.parking.append({"x": x, "y": y, "z": here, "yaw": PI * 0.5 * turn * _way})


func _bed(a0: float, a1: float, z0: float, z1: float, b: Array) -> void:
	_grass(a0, a1, z0, z1)
	var taken: Array = []              # Rect2 across and along
	if dice.randf() < float(b[3]):
		var s := _pick(b[4], a1 - a0, z1 - z0)
		if not s.is_empty():
			var wide := float(s.wide)
			var long := float(s.long)
			var across := dice.randf_range(a0 + wide * 0.5, a1 - wide * 0.5)
			var z := dice.randf_range(z0 + long * 0.5, z1 - long * 0.5)
			_scene(s, across, z, CURB)
			taken.append(Rect2(across - wide * 0.5, z - long * 0.5, wide, long).grow(0.8))
	var step := float(b[2])
	var z := z0 + dice.randf_range(1.5, step * 0.6)
	while z < z1 - 1.2:                # a row where it is narrow, a grove where there is room
		var a := a0 + 1.2 + dice.randf() * minf(step, a1 - a0 - 2.4)
		while a < a1 - 1.0:
			var at := Vector2(a, z + dice.randf_range(-1.0, 1.0) * minf(step * 0.3, 2.0))
			at.y = clampf(at.y, z0 + 1.0, z1 - 1.0)
			if not taken.any(func(r: Rect2) -> bool: return r.has_point(at)):
				var x := _x(at.x)
				if dice.randf() < 0.72:
					city.s.street_trees.append([x, _y(x) + CURB, at.y, dice.randf_range(0.55, 1.0), true])
				else:
					city._prop(["bush", "bush__rhododendron", "boulder__small", "bush__hedge"][dice.randi() % 4], Vector3(x, _y(x) + CURB, at.y), dice.randf() * TAU)
			a += step * dice.randf_range(0.8, 1.3)
		z += step * dice.randf_range(0.8, 1.2)


func _scene(s: Dictionary, across: float, z: float, up: float) -> void:
	if s.get("court", false):
		_court(across, z, up)
	for f: Array in s.get("floors", []):
		_slab(across + float(f[0]), z + float(f[1]), float(f[2]), float(f[3]), Color(String(f[4])), up + float(f[5]))
	for t: Array in s.things:
		var x := _x(across + float(t[1]))
		var at := Vector3(x, _y(x) + up + float(t[4]), z + float(t[2]))
		var yaw := deg_to_rad(float(t[3])) * _way
		if t[0] == "bench":
			city._seat(at, yaw)
		else:
			city._prop(String(t[0]), at, yaw)


## Half blue, half green, with its lines: 11 by 22 m, long along the alley.
func _court(across: float, z: float, up: float) -> void:
	_slab(across, z, 11.8, 23.0, Color(0.2, 0.36, 0.3), up + 0.02)
	_slab(across, z, 9.6, 20.6, Color(0.17, 0.29, 0.44), up + 0.026)
	var white := Color(0.62, 0.62, 0.6)
	var line := func(a: float, b: float, wide: float, long: float) -> void:
		_slab(across + a, z + b, wide, long, white, up + 0.032, "glow", Merge.Class.PROPS)
	for k: float in [-1.0, 1.0]:
		line.call(k * 4.8, 0.0, 0.07, 20.6)
		line.call(0.0, k * 10.3, 9.6, 0.07)
		line.call(-1.8, k * 7.7, 0.07, 5.2)
		line.call(1.8, k * 7.7, 0.07, 5.2)
		line.call(0.0, k * 5.1, 3.6, 0.07)
	line.call(0.0, 0.0, 9.6, 0.07)
	for k in 16:                       # the circle in the middle
		var a := TAU * k / 16.0
		var x := _x(across + 1.8 * cos(a))
		city._box("glow", Vector3(0.07, 0.02, 0.72), Vector3(x, _y(x) + up + 0.022, z + 1.8 * sin(a)), white, _tilt(x) * Basis(Vector3.UP, -a * _way), Merge.Class.PROPS)


## Something flat whose top is `up` above the paving.
func _slab(across: float, z: float, wide: float, long: float, color: Color, up: float, mat: String = "concrete", cls: int = Merge.Class.ALWAYS) -> void:
	var x := _x(across)
	var thick := 0.02 if mat == "glow" else 0.12
	city._box(mat, Vector3(wide, thick, long), Vector3(x, _y(x) + up - thick * 0.5, z), color, _tilt(x), cls)


## Grass with a curb round it that follows the slope.
func _grass(a0: float, a1: float, z0: float, z1: float) -> void:
	var x0 := minf(_x(a0), _x(a1))
	var x1 := maxf(_x(a0), _x(a1))
	var n: int = city.s.pads.size()
	city._pave(x0, x1, z0, z1)
	for k in range(n, city.s.pads.size()):
		var p: Dictionary = city.s.pads[k]
		p.mat = "lawn"
		p.ys = (p.ys as Array).map(func(y: float) -> float: return y + CURB)
	var mid := (x0 + x1) * 0.5
	for k: float in [-1.0, 1.0]:
		city._box("concrete", Vector3(x1 - x0 + 0.3, 0.24, 0.15), Vector3(mid, _y(mid) + CURB - 0.1, (z0 + z1) * 0.5 + k * ((z1 - z0) * 0.5 + 0.075)), GRAY, _tilt(mid))
		var x := mid + k * ((x1 - x0) * 0.5 + 0.075)
		city._box("concrete", Vector3(0.15, 0.24, z1 - z0), Vector3(x, _y(x) + CURB - 0.1, (z0 + z1) * 0.5), GRAY)
