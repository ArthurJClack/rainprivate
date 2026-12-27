extends RefCounted
## Builds the plants and stones of data/world/undergrowth.json out of plain triangles. Every one stands on its origin.
## What the corners carry: src/render/undergrowth.gdshader. Plants are lit as part of the ground they cover, not as the flat things they are.

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _w := PackedVector2Array()
var _i := PackedInt32Array()
var _r := RandomNumberGenerator.new()
var _dries := 1.0


static func make(id: String, row: Dictionary) -> ArrayMesh:
	var m := new()
	m._r.seed = hash(id)
	var a := _rgb(row.color)
	var b := _rgb(row.tip)
	match String(row.shape):
		"blades": m._blades(row, a, b)
		"fronds": m._fronds(row, a, b)
		"canes": m._canes(row, a, b)
		"mound": m._mound(row, a, b)
		"stalks": m._stalks(row, a, b)
		"reeds": m._reeds(row, a, b)
		"stones": m._stones(row, a, b)
		_: push_error("undergrowth: no shape %s" % row.shape)
	return m._done()


static func _rgb(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2])).srgb_to_linear()


func _done() -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _u
	a[Mesh.ARRAY_TEX_UV2] = _w
	a[Mesh.ARRAY_INDEX] = _i
	var mesh := ArrayMesh.new()
	if not _v.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh


## One more corner of a triangle nobody shares.
func _corner(p: Vector3, n: Vector3, c: Color, give: float, up: float, stone := 0.0) -> void:
	_i.append(_v.size())
	_point(p, n, c, give, up, stone)


func _point(p: Vector3, n: Vector3, c: Color, give: float, up: float, stone := 0.0) -> void:
	_v.append(p)
	_n.append(n)
	_c.append(c)
	_u.append(Vector2(give, up))
	_w.append(Vector2(_dries, stone))


func _between(pair: Array) -> float:
	return _r.randf_range(float(pair[0]), float(pair[1]))


func _way() -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, _r.randf() * TAU)


func _spot(spread: float) -> Vector3:
	return _way() * sqrt(_r.randf()) * spread


## One bent blade from `foot` up: three triangles.
func _blade(foot: Vector3, high: float, wide: float, lean: Vector3, a: Color, b: Color) -> void:
	var side := lean.cross(Vector3.UP).normalized()
	if side.length() < 0.5:
		side = _way()
	side = side.rotated(Vector3.UP, _r.randf_range(-1.2, 1.2)) * wide * 0.5
	var mid := foot + Vector3.UP * high * 0.55 + lean * high * 0.28
	var top := foot + Vector3.UP * high * sqrt(maxf(1.0 - lean.length_squared() * 0.6, 0.2)) + lean * high
	var n := (Vector3.UP * 1.6 + lean + side.normalized() * _r.randf_range(-0.4, 0.4)).normalized()
	var c := a.lerp(b, 0.5)
	var low := foot - Vector3.UP * 0.05
	var first := _v.size()
	for p: Array in [[low - side, a, 0.0], [low + side, a, 0.0], [mid + side * 0.8, c, 0.55], [mid - side * 0.8, c, 0.55], [top, b, 1.0]]:
		var up: float = p[2]
		_point(p[0], n, p[1], up * up * high, up)
	for k: int in [0, 1, 2, 0, 2, 3, 3, 2, 4]:
		_i.append(first + k)


func _leaf(at: Vector3, out: Vector3, n: Vector3, long: float, wide: float, a: Color, b: Color, give: float, up: float) -> void:
	var side := out.cross(n).normalized() * wide * 0.5
	var mid := at + out * long * 0.45 - n * long * 0.06
	var tip := at + out * long - n * long * 0.12
	for p: Array in [[at, a], [mid + side, b], [tip, b], [at, a], [tip, b], [mid - side, b]]:
		_corner(p[0], n, p[1], give, up)


## A four-sided stick.
func _stem(a: Vector3, b: Vector3, wide: float, ca: Color, cb: Color, give: Vector2, up: Vector2) -> void:
	var way := (b - a).normalized()
	var x := way.cross(Vector3(0.31, 0.2, 0.93)).normalized() * wide * 0.5
	var z := way.cross(x).normalized() * wide * 0.5
	for k in 3:
		var p := x * cos(k * TAU / 3.0) + z * sin(k * TAU / 3.0)
		var q := x * cos((k + 1) * TAU / 3.0) + z * sin((k + 1) * TAU / 3.0)
		var n := ((p + q).normalized() * 0.5 + Vector3.UP).normalized()
		for c: Array in [[a + p, 0], [a + q, 0], [b + q * 0.7, 1], [a + p, 0], [b + q * 0.7, 1], [b + p * 0.7, 1]]:
			_corner(c[0], n, ca if c[1] == 0 else cb, give.x if c[1] == 0 else give.y, up.x if c[1] == 0 else up.y)


func _blades(row: Dictionary, a: Color, b: Color) -> void:
	var spread := float(row.spread)
	var tuft := int(row.get("tuft", 1))
	var mid := Vector3.ZERO
	var tall := 1.0
	for i in int(row.n):
		if i % tuft == 0:                  # they come up in tufts that fan out
			mid = _spot(spread)
			tall = _r.randf_range(0.65, 1.1)
		var off := _spot(1.0)
		var foot := mid + off * 0.07 * float(tuft > 1)
		var high := _between(row.high) * lerpf(1.0, 0.75, mid.length() / spread) * tall
		var lean := (_way() * 0.5 + (off if tuft > 1 else foot / spread) * 0.8) * float(row.lean) * _r.randf_range(0.5, 1.25)
		var c := b.lerp(a, _r.randf() * 0.5)
		_blade(foot, high, float(row.wide) * _r.randf_range(0.75, 1.35), lean, a, c)
		if row.has("head") and i % 4 == 0:         # gone to seed
			var hue := _rgb(row.head)
			var top := foot + Vector3.UP * high * 1.25 + lean * high * 0.8
			_stem(foot, top, 0.006, a, hue, Vector2(0.0, high), Vector2(0.0, 1.0))
			_blade(top - Vector3.UP * high * 0.10, high * 0.30, 0.026, lean, hue, hue * 1.15)
			for k in range(_u.size() - 5, _u.size()):
				_u[k] = Vector2(high, 1.0)


## Every frond is a rib that arches over, with a row of leaflets on both sides that get shorter to the tip.
func _fronds(row: Dictionary, a: Color, b: Color) -> void:
	_dries = 0.0
	var n := int(row.n)
	for i in n:
		var long := _between(row.long)
		var out := Vector3.RIGHT.rotated(Vector3.UP, (i + _r.randf_range(-0.3, 0.3)) * TAU / n)
		var steep := _r.randf_range(0.85, 1.35) if i % 3 else 1.45
		var side := out.cross(Vector3.UP)
		var p := Vector3.ZERO
		var steps := 9
		var c := b.lerp(a, _r.randf() * 0.4)
		if _r.randf() < 0.12:              # last year's hangs down brown
			steep = 0.25
			c = Color(0.23, 0.15, 0.07).srgb_to_linear()
		for k in steps:
			var t := float(k) / steps
			var pitch := steep - t * 1.75
			var way := out * cos(pitch) + Vector3.UP * sin(pitch)
			var q := p + way * long / steps
			q.y = maxf(q.y, 0.03)
			var up := (way.cross(side) * -1.0).normalized()
			if up.y < 0.0:
				up = -up
			var give := t * t * long * 0.6
			var tall := clampf(0.25 + t, 0.0, 1.0)
			var half := float(row.wide) * (1.0 - pow(t, 2.2)) * (0.55 + minf(t * 3.0, 0.45))
			var shade := a.lerp(c, 0.35 + 0.65 * t)
			var lit := (up + Vector3.UP * 0.7).normalized()
			for s: float in [-1.0, 1.0]:
				# two leaflets a step
				for h in 2:
					var root := p.lerp(q, h * 0.5)
					var tip := root + side * s * half + way * half * 0.35 - up * half * 0.18
					_corner(root, lit, shade * 0.75, give, tall)
					_corner(root + way * long / steps * 0.42, lit, shade * 0.75, give, tall)
					_corner(tip, lit, shade * 1.1, give, tall)
			p = q


func _canes(row: Dictionary, a: Color, b: Color) -> void:
	_dries = 0.15
	var leaf := float(row.leaf)
	for i in int(row.n):
		var long := _between(row.long)
		var out := _way()
		var p := _spot(0.35)
		var pitch := _r.randf_range(0.8, 1.4)
		for k in 6:
			var t := (k + 1) / 6.0
			var way := out * cos(pitch) + Vector3.UP * sin(pitch)
			var q := p + way * long / 6.0
			q.y = maxf(q.y, 0.06)
			_stem(p, q, 0.012, a, a, Vector2(t * 0.12, t * 0.16), Vector2(0.3, clampf(0.3 + q.y, 0.0, 1.0)))
			# Leaves in threes along the cane.
			for j in 3:
				var at := p.lerp(q, _r.randf())
				var side := (_way() + Vector3.UP * _r.randf_range(-0.2, 0.5)).normalized()
				var c := b * _r.randf_range(0.65, 1.3)
				if _r.randf() < 0.08:
					c = Color(0.45, 0.16, 0.08).srgb_to_linear()
				var up := clampf(0.35 + at.y * 0.8, 0.0, 1.0)
				var n := (Vector3.UP + at.normalized() * 0.7 + _way() * 0.3).normalized()
				for turn: float in [-0.9, 0.0, 0.9]:
					var way2 := side.rotated(Vector3.UP, turn)
					_leaf(at, (way2 - n * way2.dot(n) * 0.7).normalized(), n, leaf * _r.randf_range(0.8, 1.15), leaf * 0.72, c * 0.8, c, t * 0.14, up)
			if t > 0.4 and _r.randf() < 0.35:
				var berry := _rgb(row.berry) if _r.randf() < 0.65 else Color(0.42, 0.06, 0.06).srgb_to_linear()
				for j in 4:
					_lump(q + _spot(0.05) + Vector3.UP * _r.randf_range(-0.03, 0.03), 0.014, berry, t * 0.14)
			p = q
			pitch -= _r.randf_range(0.30, 0.58)


func _lump(at: Vector3, r: float, c: Color, give: float) -> void:
	var top := at + Vector3.UP * r
	var low := at - Vector3.UP * r
	for k in 4:
		var p := at + Vector3(cos(k * TAU / 4.0), 0.0, sin(k * TAU / 4.0)) * r
		var q := at + Vector3(cos((k + 1) * TAU / 4.0), 0.0, sin((k + 1) * TAU / 4.0)) * r
		for v: Vector3 in [p, q, top, q, p, low]:
			_corner(v, (v - at).normalized(), c, give, 1.0)


func _mound(row: Dictionary, a: Color, b: Color) -> void:
	_dries = 0.0
	var high := float(row.high)
	var leaf := float(row.leaf)
	for i in int(row.n):
		var f := sqrt((i + 0.5) / int(row.n))
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * 2.39996)
		var deep := _r.randf_range(0.62, 1.05)
		var at := way * f * float(row.wide) * deep + Vector3.UP * high * sqrt(maxf(1.0 - f * f * 0.93, 0.0)) * deep
		var n := (way * f + Vector3.UP * 0.9 + _way() * 0.45).normalized()
		var out := (way + _way() * 0.9 + Vector3.UP * 0.1)
		out = (out - n * out.dot(n)).normalized()
		var c := a.lerp(b, clampf((deep - 0.6) * 2.2, 0.0, 1.0)) * _r.randf_range(0.8, 1.2)
		_leaf(at, out, n, leaf * _r.randf_range(0.8, 1.35), leaf * 0.62, c * 0.8, c, 0.05 * at.y / high, clampf(0.15 + at.y / high * 0.8 * deep, 0.0, 1.0))


func _stalks(row: Dictionary, a: Color, b: Color) -> void:
	_dries = 0.5
	var bloom := _rgb(row.bloom)
	for i in int(row.n):
		var foot := _spot(float(row.spread))
		var high := _between(row.high)
		var top := foot + Vector3.UP * high + _way() * high * 0.12
		_stem(foot, top, 0.009, a, b, Vector2(0.0, high * 0.6), Vector2(0.0, 1.0))
		var form := String(row.form)
		var leaves := 9 if form == "spike" else 4
		for k in leaves:                   # up the stem, shorter as they go
			var t := (k + 0.5) / leaves * (0.72 if form == "spike" else 0.6)
			var out := (Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + i) + Vector3.UP * 0.55).normalized()
			_leaf(foot.lerp(top, t), out, Vector3.UP, high * 0.13 * (1.2 - t), high * 0.028, b, b, t * t * high * 0.6, 0.2 + 0.8 * t)
		if form == "spike":
			for k in 16:
				var t := 0.70 + 0.30 * k / 16.0
				var out := (Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) + Vector3.UP * 0.25).normalized()
				var size := 0.045 * (1.35 - t)  * 1.9
				_leaf(foot.lerp(top, t), out, (Vector3.UP + out).normalized(), size, size * 0.9, bloom * 0.7, bloom * _r.randf_range(0.8, 1.2), t * t * high * 0.6, 1.0)
		elif form == "daisy":
			var n := (Vector3.UP + _way() * 0.4).normalized()
			var x := n.cross(Vector3(0.2, 0.1, 1.0)).normalized()
			for k in 7:
				_leaf(top, x.rotated(n, k * TAU / 7.0), n, 0.034, 0.021, bloom * 0.85, bloom, high * 0.6, 1.0)
			_lump(top + n * 0.004, 0.0085, Color(0.75, 0.52, 0.08).srgb_to_linear(), high * 0.6)
		else:
			for k in 9:
				var at := top + _spot(0.055) + Vector3.UP * _r.randf_range(0.0, 0.02)
				_lump(at, 0.012, bloom * _r.randf_range(0.8, 1.15), high * 0.6)


func _reeds(row: Dictionary, a: Color, b: Color) -> void:
	for i in int(row.n):
		var foot := _spot(float(row.spread))
		var high := _between(row.high)
		for k in 3:
			_blade(foot, high * _r.randf_range(0.7, 1.1), 0.02, _way() * _r.randf_range(0.05, 0.3), a, b)
		if i % 2 == 0:
			var top := foot + Vector3.UP * high * 0.95
			_stem(foot, top, 0.009, a, b, Vector2(0.0, high * 0.5), Vector2(0.0, 1.0))
			var brown := Color(0.27, 0.16, 0.09).srgb_to_linear()
			_stem(top - Vector3.UP * 0.24, top - Vector3.UP * 0.06, 0.034, brown, brown, Vector2(high * 0.4, high * 0.5), Vector2(0.8, 1.0))


func _stones(row: Dictionary, a: Color, b: Color) -> void:
	_dries = 0.0
	for i in int(row.n):
		var at := _spot(float(row.spread)) if i else Vector3.ZERO
		var r := _between(row.size_of) * (1.0 if i == 0 else 0.6)
		var size := Vector3(r * _r.randf_range(0.8, 1.3), r * _r.randf_range(0.45, 0.8), r)
		var turn := Basis(Vector3.UP, _r.randf() * TAU)
		var c := a.lerp(b, _r.randf())
		var rings: Array = []
		for y in 3:
			var ring: Array[Vector3] = []
			for k in 7:
				var t := k * TAU / 7.0 + y * 0.4
				var wide: float = [1.0, 0.92, 0.55][y]
				ring.append(at + turn * (Vector3(cos(t) * wide, [-0.35, 0.45, 0.88][y], sin(t) * wide) * size * _r.randf_range(0.85, 1.1)))
			rings.append(ring)
		var top := at + Vector3.UP * size.y * 0.97
		for k in 7:
			var j := (k + 1) % 7
			for y in 2:
				_face(rings[y][k], rings[y][j], rings[y + 1][j], c)
				_face(rings[y][k], rings[y + 1][j], rings[y + 1][k], c)
			_face(rings[2][k], rings[2][j], top, c)


func _face(a: Vector3, b: Vector3, c: Vector3, hue: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < -0.05:
		n = -n
	for p: Vector3 in [a, c, b]:
		_corner(p, -n if n.y < -0.05 else n, hue, 0.0, clampf(0.4 + p.y * 6.0, 0.4, 1.0), 1.0)
