extends RefCounted
## Boxes with their edges taken off, as arrays for a mesh: what bags, cushions, barrels and wheels in data/props.json are made of.

const ALONG := {"x": Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP), "y": Basis(Vector3.RIGHT, Vector3.UP, Vector3.BACK), "z": Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)}
const FACES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]


## how: m the edges are rounded, all of them; or [axis, m]: just the ones along "x", "y" or "z", half its width makes it round.
## A third number is how wide it still is at the far end of that axis: 0 a point, 1 as wide as here.
## rough: for far away, with as few sides as still look round.
static func arrays(size: Vector3, color: Color, shine: float, how: Variant, rough: bool = false) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	if how is Array:
		_rolled(size, String(how[0]), float(how[1]), float(how[2]) if (how as Array).size() > 2 else 1.0, rough, v, n, idx)
	else:
		_pillow(size * 0.5, 0.0 if rough else float(how), v, n, idx)
	var c := PackedColorArray()
	c.resize(v.size())
	c.fill(color)
	var w := PackedVector2Array()
	w.resize(v.size())
	w.fill(Vector2(shine, 0.0))
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV2] = w
	a[Mesh.ARRAY_INDEX] = idx
	return a


static func _pillow(h: Vector3, r_: float, v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> void:
	var r := minf(r_, minf(h.x, minf(h.y, h.z)))
	var core := h - Vector3.ONE * r
	for f: Vector3 in FACES:
		var up := Vector3.UP if f.y == 0.0 else Vector3.BACK
		var side := up.cross(f)
		var hu := absf(h.dot(up))
		var hs := absf(h.dot(side))
		var at := v.size()
		var us := _rows(hu, r)
		var ss := _rows(hs, r)
		for u: float in us:
			for s: float in ss:
				var p := f * absf(h.dot(f)) + up * u + side * s
				var q := p.clamp(-core, core)
				var out := (p - q).normalized()
				v.append(q + out * r)
				n.append(out)
		var wide := ss.size()
		for i in us.size() - 1:
			for j in wide - 1:
				var k := at + i * wide + j
				idx.append_array([k, k + wide, k + 1, k + 1, k + wide, k + wide + 1])


## Where a face is cut across: its two edges in steps, finer on what is big, and no empty strip between edges that meet.
static func _rows(half: float, r: float) -> Array[float]:
	var out: Array[float] = [-half]
	if r >= 0.09:
		out.append(-half + r * 0.42)
	out.append(-half + r)
	if half - r > 0.002:
		out.append(half - r)
	if r >= 0.09:
		out.append(half - r * 0.42)
	out.append(half)
	return out


static func _rolled(size: Vector3, axis: String, r_: float, taper: float, rough: bool, v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> void:
	var turn: Basis = ALONG[axis]      # its y runs along the axis
	var h := Vector3(absf(size.dot(turn.x)), absf(size.dot(turn.y)), absf(size.dot(turn.z))) * 0.5
	var r := minf(r_, minf(h.x, h.z))
	var steps := 1 if rough else 2 if r < 0.05 else (3 if r < 0.13 else 4)      # nobody counts the sides of a pole
	var tilt := (1.0 - taper) * minf(h.x, h.z) / maxf(h.y * 2.0, 0.001)
	var rim: Array[Vector3] = []
	var out: Array[Vector3] = []
	for corner in 4:
		var mid := Vector3([1, -1, -1, 1][corner] * (h.x - r), 0, [1, 1, -1, -1][corner] * (h.z - r))
		for k in steps + 1:
			var a := (corner + float(k) / steps) * PI * 0.5
			var d := Vector3(cos(a), 0, sin(a))
			out.append(d)
			rim.append(mid + d * r)
	var m := rim.size()
	for y: float in [-h.y, h.y]:
		for k in m:
			v.append(turn * (rim[k] * (taper if y > 0.0 else 1.0) + Vector3(0, y, 0)))
			n.append(turn * (out[k] + Vector3(0, tilt, 0)).normalized())
	for k in m:
		var l := (k + 1) % m
		idx.append_array([k, l, m + k, m + k, l, m + l])
	for y: float in [-h.y, h.y]:
		var at := v.size()
		for k in m:
			v.append(turn * (rim[k] * (taper if y > 0.0 else 1.0) + Vector3(0, y, 0)))
			n.append(turn * Vector3(0, signf(y), 0))
		for k in range(1, m - 1):
			idx.append_array([at, at + k, at + k + 1] if y > 0.0 else [at, at + k + 1, at + k])
