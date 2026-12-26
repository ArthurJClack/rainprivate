extends RefCounted
## The mesh of one bent post (src/props/bend.gd). What a kind looks like is cut once into triangles that end at every step of
## the bend; bending it is then only moving points.

const Bend := preload("res://src/props/bend.gd")

class Part:
	var low := PackedVector3Array()      # where it curves, three points a triangle
	var low_n := PackedVector3Array()
	var high := PackedVector3Array()     # what stays as it is
	var high_n := PackedVector3Array()
	var arrays: Array = []               # colors and the like: low, then high


## turn: the mesh against the post it is.
static func cut(mesh: Mesh, turn: Basis = Basis()) -> Part:
	var a := mesh.surface_get_arrays(0)
	var about := Transform3D(turn, Vector3.ZERO)
	var v: PackedVector3Array = about * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var given: Variant = a[Mesh.ARRAY_INDEX]
	var idx: PackedInt32Array = given if given != null else PackedInt32Array(range(v.size()))
	var low: Array = []                  # [triangle, weights of its corners]
	var high: Array = []
	for t in range(0, idx.size(), 3):
		var ys := Vector3(v[idx[t]].y, v[idx[t + 1]].y, v[idx[t + 2]].y)
		var left := PackedVector3Array([Vector3.RIGHT, Vector3.UP, Vector3.BACK])
		for n in Bend.STEPS + 1:
			var y := n * Bend.STEP
			var under := _side(left, ys, y, -1.0)
			for k in range(1, under.size() - 1):
				for w: Vector3 in [under[0], under[k], under[k + 1]]:
					low.append([t, w])
			left = _side(left, ys, y, 1.0)
			if left.size() < 3:
				break
		for k in range(1, left.size() - 1):
			for w: Vector3 in [left[0], left[k], left[k + 1]]:
				high.append([t, w])
	var p := Part.new()
	var n_: PackedVector3Array = about * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	for c: Array in low:
		p.low.append(_mix3(v, idx, c))
		p.low_n.append(_mix3(n_, idx, c).normalized())
	for c: Array in high:
		p.high.append(_mix3(v, idx, c))
		p.high_n.append(_mix3(n_, idx, c).normalized())
	p.arrays.resize(Mesh.ARRAY_MAX)
	var all := low + high
	if a[Mesh.ARRAY_COLOR] != null:
		var from: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var to := PackedColorArray()
		for c: Array in all:
			to.append(from[idx[c[0]]])
		p.arrays[Mesh.ARRAY_COLOR] = to
	for what: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if a[what] != null:
			var from: PackedVector2Array = a[what]
			var to := PackedVector2Array()
			for c: Array in all:
				var w: Vector3 = c[1]
				to.append(from[idx[c[0]]] * w.x + from[idx[c[0] + 1]] * w.y + from[idx[c[0] + 2]] * w.z)
			p.arrays[what] = to
	return p


static func _mix3(from: PackedVector3Array, idx: PackedInt32Array, c: Array) -> Vector3:
	var w: Vector3 = c[1]
	return from[idx[c[0]]] * w.x + from[idx[c[0] + 1]] * w.y + from[idx[c[0] + 2]] * w.z


## What of a piece of a triangle is over (1) or under (-1) a height. Its corners are weights.
static func _side(p: PackedVector3Array, ys: Vector3, y: float, way: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in p.size():
		var a := p[k]
		var b := p[(k + 1) % p.size()]
		var da := (a.dot(ys) - y) * way
		var db := (b.dot(ys) - y) * way
		if da >= -0.00001:
			out.append(a)
		if da > 0.00001 and db < -0.00001 or da < -0.00001 and db > 0.00001:
			out.append(a.lerp(b, da / (da - db)))
	return out if out.size() > 2 and _spans(out, ys, y, way) else PackedVector3Array()


## A sliver lying in the cut itself belongs to one side only; one that is all at that height goes under.
static func _spans(p: PackedVector3Array, ys: Vector3, y: float, way: float) -> bool:
	var most := 0.0
	for w: Vector3 in p:
		most = maxf(most, absf(w.dot(ys) - y))
	return most > 0.00002 or way < 0.0


static func bend(p: Part, l: Bend.Line, into: ArrayMesh) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	v.resize(p.low.size())
	n.resize(p.low.size())
	for k in p.low.size():
		var from := p.low[k]
		var at := Bend.spot(l, from)
		v[k] = at.origin
		n[k] = at.basis * p.low_n[k]
	var up := Bend.upper(l)
	v.append_array(up * p.high)
	n.append_array(Transform3D(up.basis, Vector3.ZERO) * p.high_n)
	p.arrays[Mesh.ARRAY_VERTEX] = v
	p.arrays[Mesh.ARRAY_NORMAL] = n
	into.clear_surfaces()
	into.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p.arrays)
