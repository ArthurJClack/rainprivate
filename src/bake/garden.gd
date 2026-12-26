extends RefCounted
## What is around a house on its own lawn: a path to the door, a hedge or a fence along the sidewalk, bushes under the windows,
## a mailbox, and things in the back yard (rows of data/props.json, models of tools/blender/models/yards.py). Only for lots with `lawn` in the parts of the city with houses, and only from what
## the lot's own seed says, so nothing else in the bake moves. Service.gd's way of measuring: u to the right as seen from the
## lot, d away from the street, h over the ground there.

const Merge := preload("res://src/bake/cell_merge.gd")
const Structures := preload("res://src/bake/structure_bake.gd")
const C := Merge.Class
const LEAF := Color(0.115, 0.190, 0.065)
const DEEP := Color(0.070, 0.130, 0.055)
const CEDAR := Color(0.17, 0.105, 0.060)
const GRAYED := Color(0.18, 0.165, 0.145)
const PICKET := Color(0.56, 0.55, 0.51)
const STONE := Color(0.26, 0.25, 0.235)
const BLOOM := [Color(0.42, 0.07, 0.20), Color(0.55, 0.50, 0.50), Color(0.30, 0.13, 0.42), Color(0.52, 0.20, 0.07)]
## What else stands behind a house: a row of data/props.json, half the room it takes in m.
const MORE := [["fire_pit", 1.75], ["trampoline", 1.65], ["kiddie_pool", 1.1], ["lawn_chair", 1.0], ["birdbath", 0.4], ["compost", 0.9], ["lawn_mower", 0.7], ["grill", 0.8], ["garden_gnome", 0.3], ["dog_house", 0.8], ["wheelbarrow", 0.8]]
const PATH := 0.62                 # half of it, m

static var _parts: Dictionary = {}

var b: Object                      # src/bake/buildings.gd
var front := Vector3.ZERO          # the middle of the house's street side, in the cell
var n := Vector3.ZERO
var right := Vector3.ZERO
var turn := Basis()
var r := RandomNumberGenerator.new()
var porch: Array = []              # m it reaches from the house, [from, to] along it: src/bake/homes.gd


## at: the middle of the house front. door: how far right of that the door is. w: half the house.
static func make(p_b: Object, p: Dictionary, at: Vector3, p_n: Vector3, w: float, door: float, porch: Array = [0.0, 0.0, 0.0]) -> void:
	var s := new()
	s.b = p_b
	s.front = at
	s.n = p_n
	s.right = Vector3.UP.cross(p_n)
	s.turn = Basis(s.right, Vector3.UP, p_n)
	s.r.seed = int(p.seed) ^ 0x2d9b
	s.porch = porch
	s._make(p, w, door)


## d counts from the house front here, minus is toward the street.
func _at(u: float, d: float, h: float = 0.0) -> Vector3:
	var q := front - n * d + right * u
	q.y = b._ground(q.x + b._o.x, q.z + b._o.z) + h
	return q


func _make(p: Dictionary, w: float, door: float) -> void:
	var o: Vector3 = b._o
	var street := absf((float(p.x1) if n.x > 0.0 else float(p.x0)) - (front.x + o.x))
	var deep := float(p.x1) - float(p.x0) - street
	# The lot's sides, to the right and to the left of the middle of the house.
	var mid := (float(p.z0) + float(p.z1)) * 0.5 - (front.z + o.z)
	var half := (float(p.z1) - float(p.z0)) * 0.5
	var off := mid * right.z
	var lo := off - half + 0.25
	var hi := off + half - 0.25
	if street < 2.6 or street > 14.0:
		return
	var drive := INF
	if p.has("drive"):
		drive = (float(p.drive) - (front.z + o.z)) * right.z
	_path(door, street)
	var box := door + (1.25 if door < 0.0 else -1.25)       # the mailbox stands in the gap too
	var gaps: Array = [[minf(door - 1.0, box - 0.45), maxf(door + 1.0, box + 0.45)]]
	if drive != INF:
		gaps.append([drive - 1.9, drive + 1.9])
	var kind := r.randf()
	var tint: Color = CEDAR if r.randf() < 0.5 else GRAYED
	if kind < 0.26:
		_hedge(lo, hi, -(street - 0.55), gaps, r.randf_range(0.75, 1.25))
	elif kind < 0.48:
		_pickets(lo, hi, -(street - 0.35), gaps, PICKET if r.randf() < 0.6 else tint)
	elif kind < 0.60:
		_low_wall(lo, hi, -(street - 0.4), gaps)
	elif kind < 0.72:
		_rail(lo, hi, -(street - 0.4), gaps, tint)
	_beds(w, door, drive)
	_mailbox(box, -(street - 0.5))
	var house := float(p.get("deep", 13.0))
	var wall := house
	if p.has("home"):
		wall = float(p.home.deep)
		house = maxf(wall, float(p.garage.d) + 5.6 - street) if p.has("garage") else wall
	if deep - house > 5.0 and not p.get("through", false):
		_back(lo, hi, house, deep, tint, wall)


## [from, to] without the gaps, in pieces no longer than `long`.
static func _runs(lo: float, hi: float, gaps: Array, long: float) -> Array:
	var out: Array = []
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	sorted.append([hi, hi])
	var from := lo
	for g: Array in sorted:
		var to := minf(float(g[0]), hi)
		if to - from > 0.6:
			var k := ceili((to - from) / long)
			for i in k:
				out.append([lerpf(from, to, float(i) / k), lerpf(from, to, float(i + 1) / k)])
		from = maxf(from, float(g[1]))
	return out


func _path(door: float, street: float) -> void:
	var from := 1.65 + maxf(float(porch[0]) - 0.61, 0.0)       # the bottom step
	var k := maxi(roundi((street - from) / 0.95), 1)
	var step := (street - from) / k
	var tone := Color(0.74, 0.73, 0.69) * r.randf_range(0.85, 1.05)
	for i in k:
		var d := from + (i + 0.5) * step
		var p0 := _at(door, -(d - step * 0.5))
		var p1 := _at(door, -(d + step * 0.5))
		var tilt := Basis(Vector3.RIGHT, atan2(p0.y - p1.y, step))
		b._m.box(&"concrete", C.PROPS, Vector3(PATH * 2.0, 0.12, step - 0.05), Transform3D(turn * tilt, (p0 + p1) * 0.5 + Vector3.DOWN * 0.025), tone)


func _hedge(lo: float, hi: float, d: float, gaps: Array, tall: float) -> void:
	for q: Array in _runs(lo, hi, gaps, 1.1):
		var u := (float(q[0]) + float(q[1])) * 0.5
		var long := float(q[1]) - float(q[0])
		var at := _at(u, d)
		b._m.copy(&"hedge", C.BUILDINGS, _kit("hedge"), Transform3D(turn * Basis.from_scale(Vector3(long * 1.04, tall * r.randf_range(0.95, 1.05), 1.0)), at))
		b._m.block(Vector3(long, tall, 0.5), Transform3D(turn, at + Vector3.UP * tall * 0.5), Merge.Kind.DIRT)


func _pickets(lo: float, hi: float, d: float, gaps: Array, c: Color) -> void:
	for q: Array in _runs(lo, hi, gaps, 1.8):
		var long := float(q[1]) - float(q[0])
		var at := _at((float(q[0]) + float(q[1])) * 0.5, d)
		for y: float in [0.28, 0.72]:
			b._paint(Vector3(long, 0.07, 0.03), Transform3D(turn, at + Vector3.UP * y), c * 0.9)
		var many := maxi(roundi(long / 0.18), 1)
		for i in many:
			b._m.box(&"glow", C.PROPS, Vector3(0.085, 0.92, 0.022), Transform3D(turn, at + right * ((i + 0.5) / many - 0.5) * long + Vector3.UP * 0.5 + n * 0.026), c)
		b._paint(Vector3(0.1, 1.06, 0.1), Transform3D(turn, at - right * long * 0.5 + Vector3.UP * 0.5), c * 0.95)


func _low_wall(lo: float, hi: float, d: float, gaps: Array) -> void:
	for q: Array in _runs(lo, hi, gaps, 2.4):
		var long := float(q[1]) - float(q[0])
		var at := _at((float(q[0]) + float(q[1])) * 0.5, d)
		b._trim(Vector3(long, 0.75, 0.32), Transform3D(turn, at + Vector3.UP * 0.2), STONE, 5.0, C.BUILDINGS)
		b._trim(Vector3(long, 0.07, 0.42), Transform3D(turn, at + Vector3.UP * 0.61), STONE * 1.7, 5.0, C.BUILDINGS)


func _rail(lo: float, hi: float, d: float, gaps: Array, c: Color) -> void:
	for q: Array in _runs(lo, hi, gaps, 2.6):
		var long := float(q[1]) - float(q[0])
		var at := _at((float(q[0]) + float(q[1])) * 0.5, d)
		for y: float in [0.42, 0.82]:
			b._paint(Vector3(long, 0.12, 0.05), Transform3D(turn, at + Vector3.UP * y), c)
		for e: float in [-0.5, 0.5]:
			b._paint(Vector3(0.13, 1.1, 0.13), Transform3D(turn, at + right * long * e + Vector3.UP * 0.5), c * 0.85)


## Earth along the front of the house with bushes in it, some in bloom.
func _beds(w: float, door: float, drive: float) -> void:
	var gaps: Array = [[door - 1.25, door + 1.25]]
	if drive != INF:
		gaps.append([drive - 1.7, drive + 1.7])
	var out := 0.62                    # before the house, or before a porch all along it
	if float(porch[0]) > 1.0:
		if float(porch[2]) - float(porch[1]) > w * 1.8:
			out += float(porch[0])
		else:
			gaps.append([float(porch[1]) - 0.1, float(porch[2]) + 0.1])
	var bloom := r.randi() % 6
	for q: Array in _runs(-w + 0.1, w - 0.1, gaps, 40.0):
		var long := float(q[1]) - float(q[0])
		if long < 1.0:
			continue
		var at := _at((float(q[0]) + float(q[1])) * 0.5, -out)
		b._m.box(&"foliage", C.PROPS, Vector3(long, 0.1, 1.0), Transform3D(turn, at + Vector3.UP * 0.02), Color(0.20, 0.125, 0.08))
		var u := float(q[0]) + r.randf_range(0.35, 0.8)
		while u < float(q[1]) - 0.3:
			var k := r.randf_range(0.55, 1.15)
			var which := "bush" if bloom > 3 or r.randf() < 0.45 else "bloom%d" % bloom
			_bush(which, u, -out + r.randf_range(-0.12, 0.12), k)
			if r.randf() < 0.035:
				b._hang("garden_gnome", _at(u + k * 0.45, -out - 0.4), n)
			u += k * r.randf_range(0.85, 1.5)


func _bush(which: String, u: float, d: float, k: float) -> void:
	b._m.copy(StringName(which), C.BUILDINGS, _kit(which), Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(k, k * r.randf_range(0.8, 1.15), k)), _at(u, d)))


func _mailbox(u: float, d: float) -> void:
	b._hang("home_mailbox", _at(u, d), n)


## Boards round the back, open beside the house, and one thing in there.
func _back(lo: float, hi: float, house: float, deep: float, tint: Color, wall: float) -> void:
	var end := deep - 0.4
	if r.randf() < 0.75:
		var tall := r.randf_range(1.5, 1.85)
		var side := hi if r.randf() < 0.5 else lo      # the neighbor has the other one
		var d := house + 0.4
		while d < end - 0.2:
			var to := minf(d + 2.4, end)
			var a := _at(side, d)
			var z := _at(side, to)
			b._paint(Vector3(0.045, tall, to - d - 0.02), Transform3D(turn, (a + z) * 0.5 + Vector3.UP * tall * 0.5), tint * r.randf_range(0.85, 1.12), C.BUILDINGS)
			b._paint(Vector3(0.11, tall + 0.12, 0.11), Transform3D(turn, a + Vector3.UP * tall * 0.5), tint * 0.8)
			d = to
		for q: Array in _runs(lo, hi, [[(lo + hi) * 0.5 - 0.8, (lo + hi) * 0.5 + 0.8]], 2.4):
			var at := _at((float(q[0]) + float(q[1])) * 0.5, end)
			b._paint(Vector3(float(q[1]) - float(q[0]) - 0.02, tall, 0.045), Transform3D(turn, at + Vector3.UP * tall * 0.5), tint * r.randf_range(0.85, 1.12), C.BUILDINGS)
	var room := end - house
	var at_d := house + room * 0.6
	var at_u := lerpf(lo, hi, r.randf_range(0.25, 0.75))
	b._hang("hose_reel" if r.randf() < 0.6 else "rain_barrel", _at(r.randf_range(-3.0, 3.0), wall + 0.55), -n)
	if room < 6.0:
		return
	var taken: Array = _trees(lo, hi, house, end)      # [right, away from the street, half as wide as it is] of what stands there
	for i in 8:                        # not round a trunk
		if not taken.any(func(t: Array) -> bool: return absf(float(t[0]) - at_u) < 2.9 and absf(float(t[1]) - at_d) < 1.7):
			break
		at_u = lerpf(lo, hi, r.randf_range(0.25, 0.75))
		at_d = house + room * r.randf_range(0.4, 0.75)
	match r.randi() % 5:
		0:
			at_u = clampf(at_u, lo + 1.9, hi - 1.9)
			at_d = end - 1.5
			b._hang("garden_shed", _at(at_u, at_d), n)
			taken.append([at_u, at_d, 1.7])
		1:                             # vegetables in boxes
			for k in 3:
				b._hang("veg_bed", _at(at_u - 1.7 + k * 1.7, at_d), n)
				taken.append([at_u - 1.7 + k * 1.7, at_d, 1.35])
		2:
			b._hang("wash_line", _at(at_u, at_d), n)
			for e: float in [-1.4, 0.0, 1.4]:
				taken.append([at_u + e, at_d, 1.1])
		3:                             # a table, and what is cooked for it
			b._hang("picnic_table", _at(at_u, at_d), n)
			b._hang("grill", _at(at_u + 2.0, at_d + 0.5), n)
			taken.append([at_u + 0.5, at_d, 2.2])
		4:
			at_u = clampf(at_u, lo + 1.9, hi - 1.9)
			at_d = end - 0.7
			b._hang("wood_rack", _at(at_u, at_d), n)
			taken.append([at_u, at_d, 1.6])
	for k in r.randi_range(1, 3):
		var x: Array = MORE[r.randi() % MORE.size()]
		var half: float = x[1]
		for i in 6:                    # somewhere on the grass where nothing is yet
			var u := r.randf_range(lo + half + 0.3, hi - half - 0.3)
			var d := r.randf_range(house + half + 1.0, end - half - 0.3)
			if d < house + half + 0.5 or u < lo + half or u > hi - half:
				break
			if taken.any(func(t: Array) -> bool: return Vector2(float(t[0]) - u, float(t[1]) - d).length() < float(t[2]) + half + 0.3):
				continue
			taken.append([u, d, half])
			b._hang(x[0], _at(u, d), n.rotated(Vector3.UP, r.randf_range(-0.7, 0.7)))
			if x[0] == "lawn_chair":   # they come in twos
				b._hang(x[0], _at(u + 0.9, d), n.rotated(Vector3.UP, r.randf_range(-0.5, 0.1)))
			break


## The trunks in this back yard.
func _trees(lo: float, hi: float, house: float, end: float) -> Array:
	var out: Array = []
	if not b.has_meta("trunks"):       # by squares of 16 m
		var by := {}
		for t: Array in b.src.street_trees:
			var k := Vector2i(floori(float(t[0]) / 16.0), floori(float(t[2]) / 16.0))
			if not by.has(k):
				by[k] = []
			(by[k] as Array).append(Vector2(t[0], t[2]))
		b.set_meta("trunks", by)
	var trunks: Dictionary = b.get_meta("trunks")
	var mid := _at((lo + hi) * 0.5, (house + end) * 0.5) + (b._o as Vector3)
	var c := Vector2i(floori(mid.x / 16.0), floori(mid.z / 16.0))
	for i in range(-2, 3):
		for j in range(-2, 3):
			for t: Vector2 in trunks.get(c + Vector2i(i, j), []):
				var q := Vector3(t.x, 0.0, t.y) - (b._o as Vector3) - front
				out.append([q.dot(right), -q.dot(n), 0.5])
	return out


## The same few plants everywhere, so the renderer draws them in one go.
static func _kit(which: String) -> Array:
	if _parts.is_empty():
		_parts["hedge"] = _leaves(func(m: Merge) -> void: _long_ball(m, DEEP * 1.15))
		_parts["bush"] = _leaves(func(m: Merge) -> void:
			_ball(m, Vector3(0, 0.32, 0), 0.46, LEAF, 1.0)
			_ball(m, Vector3(0.22, 0.24, 0.14), 0.32, DEEP, 7.0)
			_tufts(m, Vector3(0, 0.32, 0), 0.5, LEAF, 11)
			_tufts(m, Vector3(0.22, 0.24, 0.14), 0.36, LEAF, 7))
		for k in BLOOM.size():
			_parts["bloom%d" % k] = _leaves(func(m: Merge) -> void:
				_ball(m, Vector3(0, 0.34, 0), 0.47, DEEP, 3.0)
				_tufts(m, Vector3(0, 0.32, 0), 0.46, LEAF, 11)
				for i in 11:               # the flowers sit on it
					var a := i * 2.4
					var up := 0.15 + 0.95 * fposmod(i * 0.618, 1.0)
					var out := Vector3(cos(a) * cos(up), sin(up) * 0.9, sin(a) * cos(up))
					_flower(m, Vector3(0, 0.34, 0) + out * (0.53 + 0.05 * fposmod(i * 0.37, 1.0)), out.normalized(), BLOOM[k] * lerpf(0.7, 1.25, fposmod(i * 0.77, 1.0)), 0.048 + 0.022 * fposmod(i * 0.29, 1.0), a))
	return _parts[which]


static func _leaves(fill: Callable) -> Array:
	var m := Merge.new()
	fill.call(m)
	return Structures._parts(m, 0.2)


## A plant in a pot, as big as a box. UV2.x under 0: nothing falls on it in here, and it never turns.
static func potted(m: Merge, at: Vector3, size: Vector3, c: Color) -> void:
	var one := Merge.new()
	var r := maxf(size.x, size.z) * 0.5
	var low := -size.y * 0.25
	_ball(one, Vector3(0, low, 0), r * 0.72, c * 0.9, 3.0 + at.x)
	_tufts(one, Vector3(0, low, 0), r * 1.05, c * 1.5, 13 if r > 0.15 else 6)
	_potted_as(m, one, Transform3D(Basis.from_scale(Vector3(1.0, size.y / maxf(r * 2.0, 0.01), 1.0)), at))


static func _potted_as(m: Merge, one: Merge, xf: Transform3D) -> void:
	for part: Dictionary in one.commit():
		for s: Array in part.surfaces:
			var w: PackedVector2Array = s[1][Mesh.ARRAY_TEX_UV2]
			w.fill(Vector2(-1.0, 0.0))
			s[1][Mesh.ARRAY_TEX_UV2] = w
			m.add(StringName(s[0]), Merge.Class.PROPS, s[1], xf)


## Cut flowers as wide as a box, the middle ones highest.
static func bunch(m: Merge, at: Vector3, size: Vector3, c: Color) -> void:
	var one := Merge.new()
	for i in 12:
		var a := i * 2.39996 + at.x * 7.0 + at.z * 3.0
		var off := sqrt((i + 0.5) / 12.0)
		var here := Vector3(cos(a) * off * size.x * 0.5, (0.35 - off * off * 1.3) * size.y, sin(a) * off * size.z * 0.5)
		_flower(one, here, Vector3(cos(a) * off * 0.8, 1.0, sin(a) * off * 0.8).normalized(), c * lerpf(1.3, 2.0, fposmod(i * 0.618, 1.0)), size.x * lerpf(0.22, 0.29, fposmod(i * 0.37, 1.0)), a)
	_potted_as(m, one, Transform3D(Basis(), at))


## Tufts of leaves that stick out of a ball, all round but not below.
static func _tufts(m: Merge, at: Vector3, size: float, c: Color, n: int) -> void:
	for i in n:
		var up := 1.0 - 1.25 * (i + 0.5) / n
		var a := i * 2.39996 + at.x * 9.0
		var d := Vector3(cos(a) * sqrt(1.0 - up * up), up * 0.9, sin(a) * sqrt(1.0 - up * up))
		var face := (d + Vector3(sin(i * 5.1), sin(i * 3.7), cos(i * 4.3)) * 0.4).normalized()
		var u := face.cross(Vector3(0.1, 1.0, 0.05)).normalized().rotated(face, i * 1.7)
		var v := face.cross(u)
		var p := at + d * size * 0.78
		Structures._card(m, p - v * size * 0.62, p + v * size * 0.62, u * size * 0.62, 0, c * lerpf(0.75, 1.25, (up + 0.25) / 1.25))


static func _ball(m: Merge, at: Vector3, size: float, c: Color, salt: float) -> void:
	const SIDES := 7
	const RINGS := 3
	var point := func(i: int, j: int) -> Vector3:
		var up := lerpf(-0.7, PI * 0.5, float(j) / RINGS)
		var a := TAU * (i % SIDES) / SIDES
		var bump := 0.86 + 0.28 * fposmod(sin((i % SIDES) * 12.9 + j * 78.2 + salt) * 43.7, 1.0)
		return at + Vector3(cos(a) * cos(up), sin(up) * 0.9, sin(a) * cos(up)) * size * (bump if j < RINGS else 1.0)
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for j in RINGS:
		var shade := c * lerpf(0.5, 1.25, (j + 0.5) / RINGS)
		for i in SIDES:
			var p: Array[Vector3] = [point.call(i + 1, j), point.call(i + 1, j + 1), point.call(i, j + 1), point.call(i, j)]
			if j == RINGS - 1:
				m.tri(&"foliage", C.ALWAYS, [p[0], p[1], p[3]] as Array[Vector3], none.slice(0, 3), shade)
			else:
				m.quad(&"foliage", C.ALWAYS, p, none, shade)


## Five petals, open to `out`.
static func _flower(m: Merge, at: Vector3, out: Vector3, c: Color, size: float, turn: float) -> void:
	var u := out.cross(Vector3(0.1, 1.0, 0.05)).normalized().rotated(out, turn)
	var v := out.cross(u)
	for i in 5:
		var a := TAU * i / 5.0
		var rim: Array[Vector3] = []
		for s: float in [-0.52, 0.52]:
			rim.append(at + (u * cos(a + s) + v * sin(a + s)) * size + out * size * 0.35)
		m.tri(&"foliage", C.ALWAYS, [at, rim[0], rim[1]] as Array[Vector3], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], c * (1.0 if i % 2 == 0 else 0.86))


## A meter of hedge, a meter high: a box whose shoulders are cut.
static func _long_ball(m: Merge, c: Color) -> void:
	var ring: Array[Vector2] = [Vector2(0.24, 0.0), Vector2(0.29, 0.45), Vector2(0.27, 0.86), Vector2(0.15, 1.0), Vector2(-0.15, 1.0), Vector2(-0.27, 0.86), Vector2(-0.29, 0.45), Vector2(-0.24, 0.0)]
	var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for i in ring.size() - 1:
		var a := ring[i]
		var z := ring[i + 1]
		var shade := c * lerpf(0.55, 1.3, clampf((a.y + z.y) * 0.5, 0.0, 1.0))
		m.quad(&"foliage", C.ALWAYS, [Vector3(-0.5, a.y, a.x), Vector3(0.5, a.y, a.x), Vector3(0.5, z.y, z.x), Vector3(-0.5, z.y, z.x)] as Array[Vector3], none, shade)
	for i in 26:                           # clipped, but still leaves
		var side := [-1.0, 1.0, 0.0][i % 3] as float
		var x := -0.42 + 0.84 * fposmod(i * 0.618, 1.0)
		var at := Vector3(x, 0.98, 0.16 * sin(i * 2.1)) if side == 0.0 else Vector3(x, 0.25 + 0.6 * fposmod(i * 0.41, 1.0), 0.29 * side)
		var out := Vector3(0.25 * sin(i * 3.0), 1.0, 0.2 * cos(i * 5.0)).normalized() if side == 0.0 else Vector3(0.25 * sin(i * 3.0), 0.25, side).normalized()
		var u := out.cross(Vector3(0.3, 0.2, 1.0) if side == 0.0 else Vector3.UP).normalized()
		var v := out.cross(u)
		Structures._card(m, at - v * 0.25, at + v * 0.25, u * 0.27, 0, c * lerpf(0.8, 1.3, at.y))
	for e: float in [-0.5, 0.5]:
		m.quad(&"foliage", C.ALWAYS, [Vector3(e, 0.0, 0.24), Vector3(e, 0.86, 0.27), Vector3(e, 0.86, -0.27), Vector3(e, 0.0, -0.24)] as Array[Vector3], none, c * 0.8)
