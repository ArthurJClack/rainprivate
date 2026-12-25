extends RefCounted
## The side view of a gun as one flat shape, taken from its model, so a new gun or a new part on one needs no drawing.

const GunMesh := preload("res://src/view/gun_mesh.gd")

static var _made: Dictionary = {}      # gun -> [mesh, size: 1 wide]


## In the middle of at, `wide` px long at most and no higher than half of that. The muzzle is on the left.
static func draw(c: CanvasItem, id: String, at: Vector2, wide: float, col: Color) -> void:
	var g := _of(id)
	if g.is_empty() or col.a <= 0.004:
		return
	var s := wide * minf(1.0, 0.5 / maxf((g[1] as Vector2).y, 0.01))
	for shade: bool in [true, false]:
		c.draw_mesh(g[0], null, Transform2D(0.0, Vector2(s, s), 0.0, at + Vector2(0, 1.5 if shade else 0.0)), Color(0, 0, 0, 0.5 * col.a) if shade else col)


## How wide it gets when asked for `wide`.
static func width(id: String, wide: float) -> float:
	var g := _of(id)
	return wide * minf(1.0, 0.5 / maxf((g[1] as Vector2).y, 0.01)) if not g.is_empty() else 0.0


static func _of(id: String) -> Array:
	if _made.has(id):
		return _made[id]
	var from := GunMesh.of(id)
	var flat := PackedVector2Array()
	for i in from.get_surface_count():
		var a := from.surface_get_arrays(i)
		if a.is_empty():
			continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for n in range(0, order.size() - 2, 3):
			var t := [Vector2(v[order[n]].z, -v[order[n]].y), Vector2(v[order[n + 1]].z, -v[order[n + 1]].y), Vector2(v[order[n + 2]].z, -v[order[n + 2]].y)]
			if absf((t[1] - t[0]).cross(t[2] - t[0])) > 1e-7:
				flat.append_array(PackedVector2Array(t))
	_made[id] = []
	if flat.is_empty():
		return _made[id]
	var box := Rect2(flat[0], Vector2.ZERO)
	for p in flat:
		box = box.expand(p)
	if box.size.y > box.size.x * 1.3:      # held upright: laid down
		for i in flat.size():
			flat[i] = Vector2(flat[i].y, -flat[i].x)
		box = Rect2(box.position.y, -box.end.x, box.size.y, box.size.x)
	for i in flat.size():
		flat[i] = (flat[i] - box.get_center()) / box.size.x
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = flat
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_made[id] = [m, box.size / box.size.x]
	return _made[id]
