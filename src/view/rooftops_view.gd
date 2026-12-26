extends Node3D
## Draws what stands on roofs (data/rooftops.json, placed by src/bake/roofs.gd): one draw per kind of thing and material, of those
## close enough. The nearest ones are models (assets/roofs, tools/blender/models/roofs.py) if one looks at them from not much below;
## what turns and what shines in them is still the row's. Nothing here moves by itself: fans and vanes turn in src/render/painted.gdshader. Child of the floating origin. Looks only.

const Origin := preload("res://src/world/origin.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Mats := preload("res://src/view/materials.gd")
const Roofs := preload("res://src/bake/roofs.gd")
const Cost := preload("res://src/core/cost.gd")
const Kit := preload("res://src/render/kit_models.gd")
const CELL := 64.0
const STEP := 20.0                 # m the eye moves until the list is gone through again
const SIDES := 10                  # of a drum
const CLOSE := 100.0               # m: from there on only the big parts of it
const NEAR := Vector2(18.0, 46.0)  # m: where a model gives way to its second level, and that to the boxes
const UNDER := 5.0                 # m one may stand lower than the thing and still see more of it than its edge
const NEAR_STEP := 7.0             # m the eye moves until those are gone through again
const MOST := 64                   # models of one kind and look at once
const LIVELY := [-3.0, -6.0]       # how the shader draws a fan and the head of a turbine
const SMALL := 0.3                 # m: what has two sides shorter than this is not a big part

class Kind:
	var reach := 100.0
	var cells: Dictionary = {}     # Vector2i -> [Transform3D, world]
	var many: Array[MultiMesh] = []
	var away: Array[MultiMesh] = []       # the same, simpler, for the far ones
	var near: Array = []           # looks x 2 levels of detail lists of MultiMesh: models
	var alive: Array[MultiMesh] = []      # the parts of the row that turn or shine, with those
	var draws: Dictionary = {}     # MultiMesh of `near` and `alive` -> what draws it
	var close := false             # some of them are drawn as models
	var nodes: Array[MultiMeshInstance3D] = []
	var far_nodes: Array[MultiMeshInstance3D] = []
	var size := 1.0                # m from its middle to the farthest corner

var world: Origin
var kinds: Array[Kind] = []
var _from := Vector3.INF           # world: where the eye was then
var _eye := Vector3.INF            # world, for the near ones
var _models: Array[Kind] = []      # kinds with models
var _due: Array[Kind] = []         # those with some to be drawn closer or simpler
var _next := 0                     # kinds still to be gone through


func setup(p_world: Origin, places: Array) -> void:
	world = p_world
	Roofs.prepare()
	Mats.prepare()
	var by: Dictionary = {}
	var count: Dictionary = {}
	for p: Array in places:
		var id := String(p[0])
		if not Roofs.table.has(id):
			continue
		if not by.has(id):
			var k := Kind.new()
			k.reach = float(Roofs.table[id].reach)
			by[id] = k
			kinds.append(k)
		var at := Vector3(float(p[1]), float(p[2]), float(p[3]))
		((by[id] as Kind).cells.get_or_add(Vector2i(floori(at.x / CELL), floori(at.z / CELL)), []) as Array).append(Transform3D(Basis(Vector3.UP, float(p[4])), at))
		count[id] = int(count.get(id, 0)) + 1
	for id: String in by:
		for part: Array in pieces_of(Roofs.table[id]):
			(by[id] as Kind).many.append(_many(part[0], int(count[id]), part[1]))
			(by[id] as Kind).nodes.append(get_child(-1))
			var box := (part[0] as Mesh).get_aabb()
			(by[id] as Kind).size = maxf((by[id] as Kind).size, box.position.abs().max(box.end.abs()).length())
		for part: Array in pieces_of(Roofs.table[id], true):
			(by[id] as Kind).away.append(_many(part[0], int(count[id]), part[1]))
			(by[id] as Kind).far_nodes.append(get_child(-1))
			(get_child(-1) as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_model(by[id], id, int(count[id]))


## Few are ever that close: 64 of a kind is more than fit in a circle of 46 m.
func _model(k: Kind, id: String, count: int) -> void:
	var looks := Kit.count("roofs", id)
	if looks == 0:
		return
	_models.append(k)
	var most := mini(count, MOST)
	for look in looks:
		var b := Kit.box("roofs", id, look)
		k.size = maxf(k.size, maxf(b.position.length(), b.end.length()) + 0.5)
		var levels := Kit.meshes("roofs", id, look)
		for lod in 2:
			var list: Array[MultiMesh] = []
			for x: Array in levels[lod]:
				list.append(_many(x[0], most, ""))
				var node: MultiMeshInstance3D = get_child(-1)
				node.material_override = Kit.material(x[1], Color.WHITE, true)
				if x[1] == "glass" or x[1] == "ink":
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				k.draws[list[-1]] = node
			k.near.append(list)
	var row: Dictionary = (Roofs.table[id] as Dictionary).duplicate()
	row.parts = (row.parts as Array).filter(func(p: Array) -> bool: return String(p[0]) == "glow" or float(p[4]) in LIVELY)
	row.drums = (row.get("drums", []) as Array).filter(func(d: Array) -> bool: return float(d[4]) in LIVELY)
	for part: Array in pieces_of(row):
		k.alive.append(_many(part[0], most, part[1]))
		k.draws[k.alive[-1]] = get_child(-1)
	for mm: MultiMesh in k.draws:
		(k.draws[mm] as Node3D).visible = false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for k in kinds:                # all at once, or they stand somewhere else for a moment
			_put(k)
		_next = kinds.size())


## A row of data/rooftops.json as meshes: [[mesh, material], ...]. far: without its small parts.
static func pieces_of(row: Dictionary, far: bool = false) -> Array:
	var m := Merge.new()
	for p: Array in row.parts:
		if far and String(p[0]) != "glow" and _slight(_vec(p[1])):
			continue
		var c: Array = p[3]
		m.box(StringName(p[0]), 0, _vec(p[1]), Transform3D(Basis(Vector3.RIGHT, float(p[6])), _vec(p[2])), Color(float(c[0]), float(c[1]), float(c[2])), Vector2(float(p[5]), float(p[4])))
	for d: Array in row.get("drums", []):
		if far and _slight(Vector3(maxf(float(d[1][0]), float(d[1][1])) * 2.0, maxf(float(d[1][0]), float(d[1][1])) * 2.0, float(d[1][2]))):
			continue
		_drum(m, StringName(d[0]), _vec(d[1]), _vec(d[2]), d[3], float(d[4]))
	var out: Array = []
	for part: Dictionary in m.commit():
		for s: Array in part.surfaces:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
			out.append([mesh, s[0]])
	return out


static func _slight(size: Vector3) -> bool:
	return int(size.x < SMALL) + int(size.y < SMALL) + int(size.z < SMALL) > 1


## shape: radius below, radius above, height.
static func _drum(m: Merge, mat: StringName, shape: Vector3, foot: Vector3, c: Array, mode: float) -> void:
	var color := Color(float(c[0]), float(c[1]), float(c[2]))
	var up := Vector3.UP * shape.z
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in SIDES + 1:
		var a := TAU * k / SIDES
		var d := Vector3(cos(a), 0, sin(a))
		v.append_array([foot + d * shape.x, foot + up + d * shape.y])
		var out := Vector3(d.x * shape.z, shape.x - shape.y, d.z * shape.z).normalized()
		n.append_array([out, out])
		if k < SIDES:
			idx.append_array([k * 2, k * 2 + 2, k * 2 + 1, k * 2 + 1, k * 2 + 2, k * 2 + 3])
	var at := v.size()
	for k in SIDES:
		var a := TAU * k / SIDES
		v.append(foot + up + Vector3(cos(a), 0, sin(a)) * shape.y)
		n.append(Vector3.UP)
		if k > 1:
			idx.append_array([at, at + k - 1, at + k])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = idx
	var colors := PackedColorArray()
	colors.resize(v.size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	var uv := PackedVector2Array()
	uv.resize(v.size())
	for i in v.size():
		uv[i] = Vector2(atan2(v[i].x - foot.x, v[i].z - foot.z) * shape.x, v[i].y - foot.y)
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var w := PackedVector2Array()
	w.resize(v.size())
	w.fill(Vector2(0.0, mode))
	arrays[Mesh.ARRAY_TEX_UV2] = w
	m.add(mat, 0, arrays, Transform3D.IDENTITY)


static func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _many(mesh: Mesh, n: int, mat: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.custom_aabb = AABB(Vector3(-9000, -100, -9000), Vector3(18000, 900, 18000))      # the nodes have the tight ones
	mm.instance_count = n
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = Mats.named(mat) if mat != "" else null
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mat == "glow" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(node)
	return mm


## eye: local.
func update(eye: Vector3) -> void:
	var t0 := Cost.begin()
	var at := Vector3(eye.x + world.offset_x, 0, eye.z + world.offset_z)
	var up := Vector3(at.x, eye.y, at.z)      # the origin never moves up or down
	if _eye == Vector3.INF or up.distance_to(_eye) > NEAR_STEP:
		_eye = up
		for k in _models:
			if not _due.has(k) and (k.close or _near_one(k)):
				_due.append(k)
	if not _due.is_empty():            # one kind a frame here too
		_put(_due.pop_back())
	if at.distance_to(_from) > STEP or _from == Vector3.INF:
		var first := _from == Vector3.INF
		_from = at
		_next = 0
		if first:
			for k in kinds:
				_put(k)
			_next = kinds.size()
	if _next < kinds.size():           # one kind a frame
		_put(kinds[_next])
		_next += 1
	Cost.end(&"rooftops", t0)


func _put(k: Kind) -> void:
	if _from == Vector3.INF:
		return
	var n := 0
	var away := 0
	var filled := PackedInt32Array()
	filled.resize(k.near.size())
	var alive := 0
	var bounds: Array[AABB] = []
	bounds.resize(k.near.size())
	var whole := AABB()
	var far := k.reach + STEP
	var here := Vector2(_from.x, _from.z)
	var low := Vector3.INF             # boxes round what is drawn: whoever looks the other way doesn't pay for it
	var high := -Vector3.INF
	var far_low := Vector3.INF
	var far_high := -Vector3.INF
	for x in range(floori((here.x - far) / CELL), floori((here.x + far) / CELL) + 1):
		for z in range(floori((here.y - far) / CELL), floori((here.y + far) / CELL) + 1):
			for t: Transform3D in k.cells.get(Vector2i(x, z), []):
				var d := Vector2(t.origin.x, t.origin.z).distance_squared_to(here)
				if d > far * far:
					continue
				var xf := Transform3D(t.basis, world.from_world(t.origin.x, t.origin.y, t.origin.z))
				if d < (NEAR.y + STEP) * (NEAR.y + STEP) and not k.near.is_empty() and t.origin.y < _eye.y + UNDER:
					var off := Vector2(t.origin.x, t.origin.z).distance_to(Vector2(_eye.x, _eye.z))
					var list := (absi(hash(t.origin)) % (k.near.size() / 2)) * 2 + int(off > NEAR.x)
					if off < NEAR.y and filled[list] < MOST and alive < MOST:
						for mm: MultiMesh in k.near[list]:
							mm.set_instance_transform(filled[list], xf)
						for mm in k.alive:
							mm.set_instance_transform(alive, xf)
						bounds[list] = AABB(xf.origin, Vector3.ZERO) if filled[list] == 0 else bounds[list].expand(xf.origin)
						whole = AABB(xf.origin, Vector3.ZERO) if alive == 0 else whole.expand(xf.origin)
						filled[list] += 1
						alive += 1
						continue
				if d > CLOSE * CLOSE:
					for mm in k.away:
						mm.set_instance_transform(away, xf)
					away += 1
					far_low = far_low.min(xf.origin)
					far_high = far_high.max(xf.origin)
					continue
				for mm in k.many:
					mm.set_instance_transform(n, xf)
				n += 1
				low = low.min(xf.origin)
				high = high.max(xf.origin)
	for mm in k.many:
		mm.visible_instance_count = n
	for mm in k.away:
		mm.visible_instance_count = away
	if n > 0:
		for node in k.nodes:
			node.custom_aabb = AABB(low, high - low).grow(k.size)
	if away > 0:
		for node in k.far_nodes:
			node.custom_aabb = AABB(far_low, far_high - far_low).grow(k.size)
	k.close = alive > 0
	for list in k.near.size():
		for mm: MultiMesh in k.near[list]:
			_show(k, mm, filled[list], bounds[list])
	for mm in k.alive:
		_show(k, mm, alive, whole)


func _show(k: Kind, mm: MultiMesh, n: int, where: AABB) -> void:
	var node: MultiMeshInstance3D = k.draws[mm]
	mm.visible_instance_count = n
	node.visible = n > 0
	if n > 0:
		node.custom_aabb = where.grow(k.size)


## Is there one close enough to be drawn as a model?
func _near_one(k: Kind) -> bool:
	for x in range(floori((_eye.x - NEAR.y) / CELL), floori((_eye.x + NEAR.y) / CELL) + 1):
		for z in range(floori((_eye.z - NEAR.y) / CELL), floori((_eye.z + NEAR.y) / CELL) + 1):
			for t: Transform3D in k.cells.get(Vector2i(x, z), []):
				if t.origin.y < _eye.y + UNDER and Vector2(t.origin.x - _eye.x, t.origin.z - _eye.z).length_squared() < NEAR.y * NEAR.y:
					return true
	return false
