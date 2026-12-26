extends RefCounted
## The furniture of a room, drawn in few pieces: what stands close together is one mesh per level of detail, with the colors of
## the room already in it. Only right next to it is each thing drawn on its own, with all there is to it. One of these for a
## room or a floor of it. Whoever owns it calls look() now and then. docs/systems/models.md

const Kit := preload("res://src/render/kit_models.gd")
const PATCH := 3.6                 # m, how big a part of the floor is one of them
const NEAR := [2.6, 3.6]           # m to a patch: from here on everything there is, until there
const MID := [9.0, 10.5]           # and the level in between
const SMALL := 0.45                # m: smaller things aren't in the last level

class Patch:
	var box := AABB()
	var rows: Array = []           # of the plan: [id, look, [x, y, z], turn, folder, scale]
	var raw: Array = [[], []]      # [[role, arrays], ...] of the middle and of the last level, until they are meshes
	var nodes: Array = [null, null, null]
	var level := -1

var patches: Array[Patch] = []
var whole := Patch.new()           # all of it, for when we are nowhere near
var _far := false
var _colors: Dictionary
var _parent: Node3D


## Any thread. rows as in `models` of src/interiors/plan.gd, colors: role -> Color.
static func plan(rows: Array, colors: Dictionary) -> RefCounted:
	var out: RefCounted = new()
	out._read(rows, colors)
	return out


func _read(rows: Array, colors: Dictionary) -> void:
	_colors = colors
	var at := {}
	for m: Array in rows:
		var k := Vector2i(floori(float(m[2][0]) / PATCH), floori(float(m[2][2]) / PATCH))
		if not at.has(k):
			at[k] = Patch.new()
			patches.append(at[k])
		var p: Patch = at[k]
		var here := where(m) * Kit.box(m[4], m[0], int(m[1]))
		p.box = here if p.rows.is_empty() else p.box.merge(here)
		p.rows.append(m)
	if patches.size() > 1:
		for p in patches:
			whole.box = p.box if whole.box.size == Vector3.ZERO else whole.box.merge(p.box)
		whole.raw[1] = _merged(rows, 2)
	for p in patches:
		for l in 2:
			p.raw[l] = _merged(p.rows, l + 1)


static func where(m: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(m[3])).scaled(Vector3.ONE * float(m[5])), Vector3(m[2][0], m[2][1], m[2][2]))


## All of them at one level, as one surface for what is solid and one each for glass and ink.
func _merged(rows: Array, level: int) -> Array:
	var all := {}
	for m: Array in rows:
		if level == 2 and Kit.box(m[4], m[0], int(m[1])).size.length() * float(m[5]) < SMALL:
			continue
		var xf := where(m)
		for s: Array in Kit.simple(m[4], m[0], int(m[1]))[level - 1]:
			var role: String = s[0]
			var solid := role != "glass" and role != "ink"
			if role == "ink" and level == 2:      # nobody reads it from there
				continue
			var a: Array = s[1]
			var to: Array = all.get_or_add("" if solid else role, [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()])
			var first := (to[0] as PackedVector3Array).size()
			var pos: PackedVector3Array = to[0]
			pos.append_array(xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			var normal: PackedVector3Array = to[1]
			normal.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			var uv: PackedVector2Array = to[2]
			uv.append_array(a[Mesh.ARRAY_TEX_UV])
			var uv2: PackedVector2Array = to[3]
			uv2.append_array(a[Mesh.ARRAY_TEX_UV2])
			var dye: PackedColorArray = a[Mesh.ARRAY_COLOR]
			if solid and _colors.has(role):
				dye = dye.duplicate()
				var c := (_colors[role] as Color).linear_to_srgb()      # as Kit.material() hands it to the shader
				for i in dye.size():
					var o := dye[i]
					dye[i] = Color(o.r * c.r, o.g * c.g, o.b * c.b, o.a)
			var col: PackedColorArray = to[4]
			col.append_array(dye)
			var idx: PackedInt32Array = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
			for i in idx.size():
				idx[i] += first
			var tri: PackedInt32Array = to[5]
			tri.append_array(idx)
			all["" if solid else role] = [pos, normal, uv, uv2, col, tri]
	var out: Array = []
	for role: String in all:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		for k: Array in [[Mesh.ARRAY_VERTEX, 0], [Mesh.ARRAY_NORMAL, 1], [Mesh.ARRAY_TEX_UV, 2], [Mesh.ARRAY_TEX_UV2, 3], [Mesh.ARRAY_COLOR, 4], [Mesh.ARRAY_INDEX, 5]]:
			arrays[k[0]] = all[role][k[1]]
		out.append([role, arrays])
	return out


## Main thread: from here on it hangs on `parent`.
func hang(parent: Node3D) -> void:
	_parent = parent


## Main thread, a few times a second. eye: where from, in the space of the parent. Makes at most one new thing a call; true if
## there is more to do.
func look(eye: Vector3) -> bool:
	if patches.size() > 1:
		var off := eye.distance_to(eye.clamp(whole.box.position, whole.box.end))
		if off > MID[0 if _far else 1]:
			if whole.nodes[2] == null:
				whole.nodes[2] = _made(whole, 2)
				_parent.add_child(whole.nodes[2])
			if not _far:
				_far = true
				(whole.nodes[2] as Node3D).visible = true
				for p in patches:
					p.level = -1
					for l in 3:
						if p.nodes[l] != null:
							(p.nodes[l] as Node3D).visible = false
			return false
	var made := false
	var more := false
	for p in patches:
		var d := eye.distance_to(eye.clamp(p.box.position, p.box.end))
		var want := 0 if d < NEAR[0 if p.level != 0 else 1] else 1 if d < MID[0 if p.level != 1 else 1] else 2
		if want == p.level:
			continue
		if p.nodes[want] == null:
			if want == 0 and not _here(p):
				more = true
				want = 1               # until its files are read
				if p.level == 1:
					continue
			if p.nodes[want] == null:
				if made:
					more = true
					continue
				made = true
				p.nodes[want] = _apart(p) if want == 0 else _made(p, want)
				_parent.add_child(p.nodes[want])
		if want != 0 and p.nodes[0] != null:
			(p.nodes[0] as Node).queue_free()
			p.nodes[0] = null
		p.level = want
		for l in 3:
			if p.nodes[l] != null:
				(p.nodes[l] as Node3D).visible = l == want
	if _far and not patches.any(func(p: Patch) -> bool: return p.level < 0):      # all of them are there: now it can go
		_far = false
		(whole.nodes[2] as Node3D).visible = false
	return more


func _here(p: Patch) -> bool:
	var yes := true
	for m: Array in p.rows:
		yes = Kit.has(m[4], m[0], int(m[1])) and yes
	return yes


func _made(p: Patch, level: int) -> Node3D:
	var mesh := ArrayMesh.new()
	for s: Array in p.raw[level - 1]:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1], [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Kit.material(s[0]))
	p.raw[level - 1] = []
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # the boxes they stand for do that
	return n


func _apart(p: Patch) -> Node3D:
	var out := Node3D.new()
	for m: Array in p.rows:
		for s: Array in Kit.meshes(m[4], m[0], int(m[1]))[0]:
			var n := MeshInstance3D.new()
			n.mesh = s[0]
			n.transform = where(m)
			n.material_override = Kit.material(s[1], _colors.get(s[1], Color.WHITE))
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			out.add_child(n)
	return out
