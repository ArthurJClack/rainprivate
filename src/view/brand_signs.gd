extends Node3D
## Signs of the shops nearby in full detail. What src/bake/sign_kit.gd put into the map is flat and simple; within OWN m it hides
## (painted.gdshader, `signs_near`) and the same sign with round tubes, bolts, moldings and lamps is drawn here, made by some other
## thread when one comes near. Brands with a model in assets/signs show that instead, from MODEL m on, at three levels of detail.
## Child of the floating origin.

const Origin := preload("res://src/world/origin.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Signs := preload("res://src/bake/sign_kit.gd")
const Mats := preload("res://src/view/materials.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Trades := preload("res://src/core/trades.gd")
const Firms := preload("res://src/economy/firms.gd")
const Cost := preload("res://src/core/cost.gd")
const OWN := 42.0                  # m, on the ground
const MODEL := 130.0
const EARLY := 25.0                # m before that it is made
const CELL := 64.0
const JOBS := 2                    # made at once
const LEVELS := Vector2(16, 45)    # m, where a model gets simpler

var world: Origin
var firms: Firms = null            # a shop with a sign of its owner's shows that one: src/view/own_signs.gd
var rows: Array = []
var up: Dictionary = {}            # which row -> its node
var _by: Dictionary = {}           # square -> [rows]
var _jobs: Dictionary = {}         # row -> [task, where the mesh will be]
var _seen := Vector2.INF
var _near := PackedInt32Array()


func setup(p_rows: Array) -> void:
	rows = p_rows
	for i in rows.size():
		(_by.get_or_add(Vector2i(floori(float(rows[i].x) / CELL), floori(float(rows[i].z) / CELL)), []) as Array).append(i)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Signs.load_all()
	Trades.prepare()
	world.shifted.connect(func(_by_: Vector3) -> void:
		position = Vector3.ZERO
		for i: int in up:
			_place(i))


func _exit_tree() -> void:
	for i: int in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[i][0])
	_jobs.clear()
	RenderingServer.global_shader_parameter_set(&"signs_near", Vector4.ZERO)


## `eye` as drawn, after the camera has moved.
func update(eye: Vector3) -> void:
	var t0 := Cost.begin()
	var w := world.to_world(eye)
	var at := Vector2(w[0], w[2])
	if at.distance_squared_to(_seen) > 9.0 or not _jobs.is_empty():
		_seen = at
		_look(at)
	for i: int in up:
		(up[i] as Node3D).visible = _far(i, at) < _reach(i) and not _taken(i)
	RenderingServer.global_shader_parameter_set(&"signs_near", Vector4(eye.x, eye.z, OWN, MODEL))
	Cost.end(&"brand_signs", t0)


func _far(i: int, at: Vector2) -> float:
	return Vector2(float(rows[i].x), float(rows[i].z)).distance_to(at)


func _reach(i: int) -> float:
	return MODEL if _model(i) else OWN


func _model(i: int) -> bool:
	return Kit.count("signs", String(rows[i].brand)) > 0


func _taken(i: int) -> bool:
	if firms == null or firms.signs.is_empty():
		return false
	return firms.signs.keys().any(func(k: int) -> bool: return String(firms.vault.all[k].id) == String(rows[i].id))


func _look(at: Vector2) -> void:
	for i: int in up.keys():
		if _far(i, at) > _reach(i) + EARLY * 1.6:
			(up[i] as Node).queue_free()
			up.erase(i)
	for i: int in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[i][0]):
			WorkerThreadPool.wait_for_task_completion(_jobs[i][0])
			var got: Array = _jobs[i][1]
			_jobs.erase(i)
			if _far(i, at) < _reach(i) + EARLY * 1.6:
				_show(i, got)
				break                  # one a frame
	var most := MODEL + EARLY
	var want: Array = []
	for cx in range(floori((at.x - most) / CELL), floori((at.x + most) / CELL) + 1):
		for cz in range(floori((at.y - most) / CELL), floori((at.y + most) / CELL) + 1):
			for i: int in _by.get(Vector2i(cx, cz), []):
				if not up.has(i) and not _jobs.has(i) and _far(i, at) < _reach(i) + EARLY:
					want.append(i)
	want.sort_custom(func(a: int, b: int) -> bool: return _far(a, at) - _reach(a) < _far(b, at) - _reach(b))
	for i: int in want:
		if _jobs.size() >= JOBS:
			break
		var out: Array = []
		if _model(i):
			_jobs[i] = [WorkerThreadPool.add_task(_read.bind(String(rows[i].brand)), false, "sign"), out]
		else:
			_jobs[i] = [WorkerThreadPool.add_task(_make.bind(rows[i], out), false, "sign"), out]


static func _read(brand: String) -> void:
	for k in Kit.count("signs", brand):
		Kit.read_("signs", brand, k)


## Any thread: the sign round its own middle, its front to +z.
static func _make(row: Dictionary, out: Array) -> void:
	var m := Merge.new()
	var kit := Signs.new(m, Vector3.BACK)
	kit.fine = true
	kit.hang(Vector3.ZERO, float(row.w), float(row.gh), float(row.h), String(row.ground), String(row.brand), row.b, String(row.use), int(row.seed), bool(row.flat))
	# All of it wears one material: one draw.
	var all := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array(), "w": PackedVector2Array(), "i": PackedInt32Array()}
	for part: Dictionary in m.commit():
		for s: Array in part.surfaces:
			var a: Array = s[1]
			var from := (all.v as PackedVector3Array).size()
			all.v.append_array(a[Mesh.ARRAY_VERTEX])
			all.n.append_array(a[Mesh.ARRAY_NORMAL])
			all.c.append_array(a[Mesh.ARRAY_COLOR])
			all.u.append_array(a[Mesh.ARRAY_TEX_UV])
			all.w.append_array(a[Mesh.ARRAY_TEX_UV2])
			for k: int in a[Mesh.ARRAY_INDEX]:
				all.i.append(from + k)
	out.append(Merge.arrays_of(all))


func _show(i: int, got: Array) -> void:
	var row: Dictionary = rows[i]
	var n := Node3D.new()
	if _model(i):
		var brand := String(row.brand)
		var box := Kit.box("signs", brand, 0)
		var front := Kit.node("signs", brand, 0, {}, true, LEVELS, 0.0, false)
		var k := clampf(minf(float(row.w) * 0.8 / box.size.x, 1.5 / box.size.y), 1.0, 1.4)          # a wide front gets a bigger one
		k = minf(k, (float(row.w) * 2.0 - 0.5) / box.size.x)
		k = minf(k * 1.12, 1.12) if String(row.ground) == "dock" else k
		var y := float(row.gh) - 0.72 if String(row.ground) in ["shop", "lobby"] else minf(float(row.gh) + 0.55, float(row.h) - 1.3)
		front.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3(0, y, 0.03))
		n.add_child(front)
		if (row.out as Array).size() == 2 and Kit.count("signs", brand) > 1:
			var blade := Kit.box("signs", brand, 1)
			var hangs := Kit.node("signs", brand, 1, {}, true, LEVELS, 0.0, false)
			hangs.position = Vector3(float(row.out[0]), float(row.out[1]) - blade.position.y, 0.0)
			n.add_child(hangs)
	else:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, got[0])
		var one := MeshInstance3D.new()
		one.mesh = mesh
		one.material_override = Mats.named("paint")
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(one)
	n.visible = false
	add_child(n)
	up[i] = n
	_place(i)


func _place(i: int) -> void:
	var r: Dictionary = rows[i]
	(up[i] as Node3D).transform = Transform3D(Basis(Vector3.UP, float(r.yaw)), world.from_world(float(r.x), float(r.y), float(r.z)))
