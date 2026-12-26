extends RefCounted
## Collects everything static in one cell and merges it: one mesh per detail class with one surface per material, and
## a MultiMesh for anything repeated. Coordinates are relative to the cell's corner. Commit gives a list of parts that
## src/world/cell_data.gd stores and place() turns into nodes.
## (The approach is gunfighter's city_mesh.gd; it runs offline here instead of at level load.)

enum Class { PROPS, BUILDINGS, ALWAYS }

const REACH := [170.0, 480.0, 0.0]     # m; how far each class is drawn, 0 = as long as its cell is
const MARGIN := [20.0, 40.0, 0.0]
const REPEAT_MIN := 6                  # fewer copies than this are merged instead
const PLANTS_MIN := 3                  # the same for plants: their leaves are too many points to write down twice

var _slots: Dictionary = {}            # class -> material -> arrays
var _copies: Dictionary = {}           # class -> key -> {parts, xforms}
var blocks := PackedVector3Array()     # triangles that stop things but aren't drawn
var block_kinds := PackedByteArray()   # what each of them is made of


func slot(material: StringName, cls: int) -> Dictionary:
	if not _slots.has(cls):
		_slots[cls] = {}
	var by: Dictionary = _slots[cls]
	if not by.has(material):
		by[material] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(),
			"u": PackedVector2Array(), "w": PackedVector2Array(), "i": PackedInt32Array()}
	return by[material]


## Corners go clockwise seen from the front, starting anywhere.
func quad(material: StringName, cls: int, p: Array[Vector3], uv: Array[Vector2], color: Color, uv2: Vector2 = Vector2.ZERO) -> void:
	var s := slot(material, cls)
	var at := (s.v as PackedVector3Array).size()
	var n := (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	for k in 4:
		s.v.append(p[k])
		s.n.append(n)
		s.c.append(color)
		s.u.append(uv[k])
		s.w.append(uv2)
	s.i.append_array([at, at + 1, at + 2, at, at + 2, at + 3])


func tri(material: StringName, cls: int, p: Array[Vector3], uv: Array[Vector2], color: Color, uv2: Vector2 = Vector2.ZERO) -> void:
	var s := slot(material, cls)
	var at := (s.v as PackedVector3Array).size()
	var n := (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	for k in 3:
		s.v.append(p[k])
		s.n.append(n)
		s.c.append(color)
		s.u.append(uv[k])
		s.w.append(uv2)
	s.i.append_array([at, at + 1, at + 2])


## One surface of any mesh, moved into place.
func add(material: StringName, cls: int, arrays: Array, xf: Transform3D) -> void:
	var s := slot(material, cls)
	var at := (s.v as PackedVector3Array).size()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	s.v.append_array(xf * v)
	var turn := xf.basis.inverse().transposed()
	var given_n: Variant = arrays[Mesh.ARRAY_NORMAL]
	for k in v.size():
		s.n.append((turn * (given_n as PackedVector3Array)[k]).normalized() if given_n != null else Vector3.UP)
	s.c.append_array(_or_fill_color(arrays[Mesh.ARRAY_COLOR], v.size()))
	s.u.append_array(_or_fill_uv(arrays[Mesh.ARRAY_TEX_UV], v.size()))
	s.w.append_array(_or_fill_uv(arrays[Mesh.ARRAY_TEX_UV2], v.size()))
	var given: Variant = arrays[Mesh.ARRAY_INDEX]
	var idx: PackedInt32Array = given if given != null else PackedInt32Array(range(v.size()))
	var flip := xf.basis.determinant() < 0.0
	for k in range(0, idx.size(), 3):
		s.i.append(at + idx[k])
		s.i.append(at + idx[k + (2 if flip else 1)])
		s.i.append(at + idx[k + (1 if flip else 2)])


## A repeated prop. `parts` is [[material, arrays], ...] and has to be the same for every copy with this key.
func copy(key: StringName, cls: int, parts: Array, xf: Transform3D) -> void:
	if not _copies.has(cls):
		_copies[cls] = {}
	var by: Dictionary = _copies[cls]
	if not by.has(key):
		by[key] = {"parts": parts, "xforms": []}
	(by[key].xforms as Array).append(xf)


## [{surfaces: [[material, arrays], ...], reach, margin, multi: PackedFloat32Array (empty = a plain mesh)}].
## Plain arrays, no Mesh objects: reading a mesh back on a worker thread waits for the main thread, which may be waiting
## for the worker.
func commit() -> Array:
	var out: Array = []
	for cls: int in _copies:
		for key: StringName in _copies[cls]:
			var c: Dictionary = _copies[cls][key]
			var xforms: Array = c.xforms
			if xforms.size() < (PLANTS_MIN if c.parts[0][0] == &"foliage" else REPEAT_MIN):
				for xf: Transform3D in xforms:
					for part: Array in c.parts:
						add(part[0], cls, part[1], xf)
						if part[0] == &"foliage":
							_own_seed(cls, (part[1][Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), xf.origin)
				continue
			var buf := PackedFloat32Array()
			for xf: Transform3D in xforms:
				var b := xf.basis
				buf.append_array([b.x.x, b.y.x, b.z.x, xf.origin.x, b.x.y, b.y.y, b.z.y, xf.origin.y, b.x.z, b.y.z, b.z.z, xf.origin.z])
			out.append({"surfaces": c.parts, "reach": REACH[cls], "margin": MARGIN[cls], "multi": buf})
	for cls: int in _slots:
		var surfaces: Array = []
		for material: StringName in _slots[cls]:
			if not (_slots[cls][material].i as PackedInt32Array).is_empty():
				surfaces.append([material, arrays_of(_slots[cls][material])])
		if not surfaces.is_empty():
			out.append({"surfaces": surfaces, "reach": REACH[cls], "margin": MARGIN[cls], "multi": PackedFloat32Array()})
	return out


## A plant that is merged loses the place it stands at, and with it what makes it unlike the next one: UV2.y keeps it.
func _own_seed(cls: int, n: int, at: Vector3) -> void:
	var w: PackedVector2Array = _slots[cls][&"foliage"].w
	var salt := 0.01 + 0.98 * fposmod(sin(at.x * 12.9898 + at.z * 78.233) * 437.585, 1.0)
	for i in range(w.size() - n, w.size()):
		w[i].y = salt
	_slots[cls][&"foliage"].w = w


## Everything collected so far, into a checksum. A repeated thing counts by its name: its shape is code (Baker.VERSION).
func sum_up(ctx: HashingContext) -> void:
	for cls: int in _slots:
		for mat: StringName in _slots[cls]:
			ctx.update(("%d %s" % [cls, mat]).to_utf8_buffer())
			var s: Dictionary = _slots[cls][mat]
			for k: String in ["v", "n", "c", "u", "w", "i"]:
				var bytes: PackedByteArray = s[k].to_byte_array()
				if not bytes.is_empty():
					ctx.update(bytes)
	for cls: int in _copies:
		for key: StringName in _copies[cls]:
			ctx.update(("%d %s" % [cls, key]).to_utf8_buffer())
			ctx.update(var_to_bytes(_copies[cls][key].xforms))
	if not blocks.is_empty():
		ctx.update(blocks.to_byte_array())
		ctx.update(block_kinds)


static func arrays_of(s: Dictionary) -> Array:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = s.v
	a[Mesh.ARRAY_NORMAL] = s.n
	a[Mesh.ARRAY_COLOR] = s.c
	a[Mesh.ARRAY_TEX_UV] = s.u
	a[Mesh.ARRAY_TEX_UV2] = s.w
	a[Mesh.ARRAY_INDEX] = s.i
	return a


## One part of commit() as something to draw. Fine on a worker thread.
static func mesh_of(part: Dictionary) -> ArrayMesh:
	var m := ArrayMesh.new()
	for s: Array in part.surfaces:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
		m.surface_set_name(m.get_surface_count() - 1, s[0])
	return m


const SIDES: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]


## A closed box, `size` across, centered on the transform's origin. sides: only these of it, for what sits against a wall. on: its picture starts that far along.
func box(material: StringName, cls: int, size: Vector3, xf: Transform3D, color: Color, uv2: Vector2 = Vector2.ZERO, sides: Array[Vector3] = SIDES, on: Vector2 = Vector2.ZERO) -> void:
	var h := size * 0.5
	# A post or a beam: the grain runs along it, and no two show the same piece of wood.
	var grain := Vector3.ZERO
	var piece := Vector2.ZERO
	if material == &"planks":
		var most := size[size.max_axis_index()]
		var middle := size.x + size.y + size.z - most - size[size.min_axis_index()]
		if middle < most * 0.45:
			grain[size.max_axis_index()] = 1.0
			piece = Vector2(fposmod(xf.origin.x * 1.37 + xf.origin.y * 0.71, 7.0), fposmod(xf.origin.z * 2.13 + xf.origin.x * 0.59, 5.0))
	for n: Vector3 in sides:
		var u := Vector3.UP if n.y == 0.0 else Vector3.FORWARD
		var r := u.cross(n)
		var mid := n * h
		var w := absf(r.dot(h))
		var t := absf(u.dot(h))
		var p: Array[Vector3] = [xf * (mid - r * w - u * t), xf * (mid - r * w + u * t), xf * (mid + r * w + u * t), xf * (mid + r * w - u * t)]
		var uv: Array[Vector2] = [Vector2(-w, -t), Vector2(-w, t), Vector2(w, t), Vector2(w, -t)]
		if grain != Vector3.ZERO:
			for i in 4:
				uv[i] = (Vector2(uv[i].y, uv[i].x) if absf(u.dot(grain)) > 0.5 else uv[i]) + piece
		if on != Vector2.ZERO and n.y == 0.0:
			for i in 4:
				uv[i] += Vector2(on.x if n.z > 0.0 else 0.0, on.y)
		quad(material, cls, p, uv, color, uv2)


## An invisible box to bump into, for things drawn as copies.
func block(size: Vector3, xf: Transform3D, kind: int = Kind.SHEET_METAL) -> void:
	var h := size * 0.5
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var u := Vector3.UP if n.y == 0.0 else Vector3.FORWARD
		var r := u.cross(n)
		var mid := n * h
		var w := r * absf(r.dot(h))
		var t := u * absf(u.dot(h))
		blocks.append_array([xf * (mid - w - t), xf * (mid - w + t), xf * (mid + w + t), xf * (mid - w - t), xf * (mid + w + t), xf * (mid + w - t)])
		block_kinds.append_array([kind, kind])


## Adds the triangles of one material to a collider, and for each what it is made of (`faces` in data/materials.json).
func faces(material: StringName, out: PackedVector3Array, kinds: PackedByteArray) -> void:
	for cls: int in _slots:
		var s: Dictionary = (_slots[cls] as Dictionary).get(material, {})
		if s.is_empty():
			continue
		var v: PackedVector3Array = s.v
		var info: PackedVector2Array = s.w
		var idx: PackedInt32Array = s.i
		for k in range(0, idx.size(), 3):
			if material == &"glow" and info[idx[k]].y < 1.0:
				continue               # signs, awnings and light: only the shop windows among them stop anything
			for i in 3:
				out.append(v[idx[k + i]])
			kinds.append(_kind(material, info[idx[k]]))


## The order of `faces` in data/materials.json.
enum Kind { CONCRETE, ASPHALT, DIRT, WOOD, SHEET_METAL, SIDING, BRICK, DRYWALL, GLASS, RUMBLE }
const WALLS := [Kind.SIDING, Kind.BRICK, Kind.CONCRETE, Kind.SHEET_METAL, Kind.WOOD, Kind.GLASS, Kind.WOOD]     # styles of facade.gdshader


static func _kind(material: StringName, info: Vector2) -> int:
	match material:
		&"road": return Kind.RUMBLE if info.y > 8.5 else Kind.ASPHALT
		&"tarmac": return Kind.ASPHALT
		&"verge", &"ground": return Kind.DIRT
		&"planks": return Kind.WOOD
		&"inner": return Kind.WOOD if floori(info.x) in [10, 11] else Kind.CONCRETE      # its floors of boards
		&"roof": return [Kind.CONCRETE, Kind.CONCRETE, Kind.CONCRETE, Kind.CONCRETE, Kind.WOOD, Kind.SHEET_METAL][clampi(floori(info.x), 0, 5)]
		&"facade": return WALLS[clampi(floori(info.x) % 8, 0, WALLS.size() - 1)]
		&"paint", &"glow": return Kind.GLASS if info.y >= 1.0 else Kind.SHEET_METAL
	return Kind.CONCRETE


static func _or_fill_color(a: Variant, n: int) -> PackedColorArray:
	if a != null:
		return a
	var out := PackedColorArray()
	out.resize(n)
	out.fill(Color.WHITE)
	return out


static func _or_fill_uv(a: Variant, n: int) -> PackedVector2Array:
	if a != null:
		return a
	var out := PackedVector2Array()
	out.resize(n)
	return out
