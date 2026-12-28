extends RefCounted
## The models in assets/ (built by tools/blender/build.py, listed in data/models.json): how many there are of a thing, and
## their meshes at three levels of detail. Read straight from the packed .glb on whatever thread asks, no import step.
##   read_() any thread, meshes() the main one. docs/systems/models.md

const TABLE := "res://data/models.json"
const Piece := preload("res://src/render/kit_piece.gd")
const ROLES: Array[String] = ["", "a", "b", "cloth", "wood"]      # what is opaque goes into one mesh, UV2.y says which: 16 * this
const Textures := preload("res://src/render/texture_sets.gd")
const KEEP_SIMPLE := 90           # and of how many the arrays of the simpler levels do
const KEEP := 260                  # models whose meshes stay in memory

static var _table: Dictionary = {}
static var _ready_: Dictionary = {}                  # file -> [[ [mesh, role], ... ] per level]
static var _whole: Dictionary = {}                   # file -> [[mesh of all roles, [role, ...]] per level]
static var _raw: Dictionary = {}                     # file -> what read_() gave, until meshes() wants it
static var _simple: Dictionary = {}                  # file -> what simple() gave
static var _asked: Dictionary = {}                   # file -> the task that reads it
static var _lock := Mutex.new()
static var _dressed: Dictionary = {}                 # [role, colors, outside] -> material
static var _night := 0.0
static var _over := false                            # the game is closing


## Whatever is still being read when the game closes: wait for it, let go of everything.
static func _close() -> void:
	_over = true
	for t: int in _asked.values():
		WorkerThreadPool.wait_for_task_completion(t)
	_asked.clear()
	_raw.clear()
	_ready_.clear()
	_whole.clear()
	_simple.clear()
	_dressed.clear()


static func table() -> Dictionary:
	_lock.lock()
	if _table.is_empty():
		var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE)) if FileAccess.file_exists(TABLE) else {}
		t.erase("_schema")
		t["-"] = {}
		_table = t
	_lock.unlock()
	return _table


## How many there are of it to pick from, 0 = none was ever made.
static func count(folder: String, id: String) -> int:
	return ((table().get(folder, {}) as Dictionary).get(id, []) as Array).size()


## Which model a row of props.json is drawn with: [folder, id, degrees it is turned]. Its own id, unless the row says
## "model": [folder, id, degrees].
static func prop(id: String, row: Dictionary) -> Array:
	var m: Array = row.get("model", ["props", id, 0])
	return [String(m[0]), String(m[1]), float(m[2])]


## The model a piece of data/interiors/pieces.json or a row of decor.json is drawn with, standing at `at` and turned by `turn`:
## [id, which one of them, [x, y, z], turn, folder, scale], or [] if there is none. The one in furniture with its own name,
## unless the row says "model": {of: "folder/id", looks: only these, scale, at: [x, y, z] off its middle, turn: degrees}.
static func piece(id: String, row: Dictionary, dice: int, at: Vector3, turn: float) -> Array:
	var m: Dictionary = row.get("model", {})
	var of := String(m.get("of", "furniture/" + id)).split("/")
	var n := count(of[0], of[1])
	if n == 0:
		return []
	var looks: Array = m.get("looks", [])
	var look := absi(dice) % n if looks.is_empty() else int(looks[absi(dice) % looks.size()])
	var off: Array = m.get("at", [0, 0, 0])
	var p := at + Basis(Vector3.UP, turn) * Vector3(off[0], off[1], off[2])
	return [of[1], look, [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)], snappedf(turn + deg_to_rad(float(m.get("turn", 0))), 0.001), of[0], float(m.get("scale", 1))]


## [lowest corner, highest corner]
static func box(folder: String, id: String, n: int) -> AABB:
	var r: Array = table()[folder][id][n]
	var lo := Vector3(r[1][0], r[1][1], r[1][2])
	return AABB(lo, Vector3(r[2][0], r[2][1], r[2][2]) - lo)


static func file(folder: String, id: String, n: int) -> String:
	return "res://assets/%s/%s%s.glb.gz" % [folder, id, "" if n == 0 else "_%d" % (n + 1)]


## Any thread: gets the file ready so that meshes() is quick.
static func read_(folder: String, id: String, n: int) -> void:
	var path := file(folder, id, n)
	_lock.lock()
	var have := _ready_.has(path) or _whole.has(path) or _raw.has(path)
	_lock.unlock()
	if have or _over:
		return
	var got := _parse(path).map(_together)
	_lock.lock()
	_raw[path] = got
	_lock.unlock()


## Any thread. The two simpler levels as arrays, to be put together with others (src/render/kit_room.gd): [[[role, arrays], ...], [...]].
static func simple(folder: String, id: String, n: int) -> Array:
	var path := file(folder, id, n)
	_lock.lock()
	var had: Array = _simple.get(path, [])
	_lock.unlock()
	if not had.is_empty():
		return had
	var got: Array = _parse(path).slice(1)
	_lock.lock()
	_simple[path] = got
	while _simple.size() > KEEP_SIMPLE:
		_simple.erase(_simple.keys()[0])
	_lock.unlock()
	return got


## Main thread: this one will be needed before long, some other thread may get it ready.
static func soon(folder: String, id: String, n: int) -> void:
	var path := file(folder, id, n)
	if _over or _asked.has(path) or count(folder, id) <= n:
		return
	if _asked.is_empty():
		var root := (Engine.get_main_loop() as SceneTree).root
		if not root.tree_exiting.is_connected(_close):
			root.tree_exiting.connect(_close)
	_asked[path] = WorkerThreadPool.add_task(read_.bind(folder, id, n), false, "model")


## Main thread: is its file read? If not, some other thread starts on it now.
static func has(folder: String, id: String, n: int) -> bool:
	var path := file(folder, id, n)
	_lock.lock()
	var yes := _ready_.has(path) or _whole.has(path) or _raw.has(path)
	_lock.unlock()
	if not yes:
		soon(folder, id, n)
	return yes


## Main thread. Per level of detail (0 = all of it): [[mesh, role], ...]. role: "" = all that is opaque, glass, ink.
static func meshes(folder: String, id: String, n: int) -> Array:
	return _made(folder, id, n, _ready_, func(level: Array) -> Array:
		return level.map(func(s: Array) -> Array: return [_add(ArrayMesh.new(), s[1]), s[0]]))


## Main thread. Per level: [one mesh with a surface for each role, [role, ...]].
static func whole(folder: String, id: String, n: int) -> Array:
	return _made(folder, id, n, _whole, func(level: Array) -> Array:
		var m := ArrayMesh.new()
		for s: Array in level:
			_add(m, s[1])
		return [m, level.map(func(s: Array) -> String: return s[0])])


static func _add(m: ArrayMesh, arrays: Array) -> ArrayMesh:
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)      # half the memory
	return m


static func _made(folder: String, id: String, n: int, kept: Dictionary, make: Callable) -> Array:
	var path := file(folder, id, n)
	_lock.lock()
	var had: Array = kept.get(path, [])
	if not had.is_empty():         # the ones used last stay longest
		kept.erase(path)
		kept[path] = had
	_lock.unlock()
	if not had.is_empty():
		return had
	if _asked.has(path):
		WorkerThreadPool.wait_for_task_completion(int(_asked[path]))
		_asked.erase(path)
	_lock.lock()
	var raw: Array = _raw.get(path, [])
	_raw.erase(path)
	_lock.unlock()
	if raw.is_empty():
		raw = _parse(path).map(_together)
	var out: Array = raw.map(make)
	_lock.lock()
	kept[path] = out
	while kept.size() > KEEP:
		kept.erase(kept.keys()[0])
	_lock.unlock()
	return out


## The opaque parts of a level as one, so that it is one thing to draw. Their roles stay in UV2.y (kit.gdshaderinc).
static func _together(level: Array) -> Array:
	var out: Array = []
	var all: Array = []
	for s: Array in level:
		var role := ROLES.find(s[0])
		if role < 0:
			out.append(s)
			continue
		var a: Array = s[1]
		if role > 0:
			var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
			for i in uv2.size():
				uv2[i].y += 16.0 * role
			a[Mesh.ARRAY_TEX_UV2] = uv2
		if all.is_empty():
			all = a
			out.push_front(["", all])
			continue
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var first := (all[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for i in idx.size():
			idx[i] += first
		a[Mesh.ARRAY_INDEX] = idx
		for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
			all[k] = all[k] + a[k]
	return out


static func _parse(path: String) -> Array:
	var none: Array = [[], [], []]
	var packed_ := FileAccess.get_file_as_bytes(path)
	if packed_.is_empty():
		push_error("no model " + path)
		return none
	var d := packed_.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if d.size() < 28 or d.decode_u32(0) != 0x46546C67:
		push_error("broken model " + path)
		return none
	var long := d.decode_u32(12)
	var doc: Dictionary = JSON.parse_string(d.slice(20, 20 + long).get_string_from_utf8())
	var base := 28 + long
	var get_ := func(i: int) -> PackedByteArray:
		var v: Dictionary = doc.bufferViews[int(doc.accessors[i].bufferView)]
		var at := base + int(v.byteOffset)
		return d.slice(at, at + int(v.byteLength))
	var out: Array = []
	for lod in 3:
		var list: Array = []
		for p: Dictionary in doc.meshes[lod].primitives:
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			var at: Dictionary = p.attributes
			a[Mesh.ARRAY_VERTEX] = (get_.call(int(at.POSITION)) as PackedByteArray).to_vector3_array()
			a[Mesh.ARRAY_NORMAL] = (get_.call(int(at.NORMAL)) as PackedByteArray).to_vector3_array()
			a[Mesh.ARRAY_TEX_UV] = (get_.call(int(at.TEXCOORD_0)) as PackedByteArray).to_vector2_array()
			a[Mesh.ARRAY_TEX_UV2] = (get_.call(int(at.TEXCOORD_1)) as PackedByteArray).to_vector2_array()
			a[Mesh.ARRAY_COLOR] = (get_.call(int(at.COLOR_0)) as PackedByteArray).to_color_array()
			var idx := (get_.call(int(p.indices)) as PackedByteArray).to_int32_array()
			idx.reverse()                  # their front is counterclockwise, ours clockwise
			a[Mesh.ARRAY_INDEX] = idx
			list.append([String(doc.materials[int(p.material)].name).trim_prefix("kit").trim_prefix(":"), a])
		out.append(list)
	return out


## Main thread. What a part of a model wears: colors = {role: color the room has for it}, whether it stands in the rain, held: a gun.
static func material(role: String, colors: Dictionary = {}, outside: bool = false, held: bool = false) -> ShaderMaterial:
	var clear := role == "glass" or role == "ink"
	var key := [role if clear else ""]
	if not clear:
		for r: String in ROLES.slice(1):
			key.append(colors.get(r, Color.WHITE))
		key.append(outside)
		key.append(held)
	if _dressed.has(key):
		return _dressed[key]
	var m := ShaderMaterial.new()
	m.shader = load({"glass": "res://src/render/kit_glass.gdshader", "ink": "res://src/render/kit_ink.gdshader"}.get(role, "res://src/render/kit.gdshader"))
	if role == "ink":
		Textures.wear(m, "prints", "tex_p")
	elif role != "glass":
		for r: String in ROLES.slice(1):
			m.set_shader_parameter("room_" + r, (colors.get(r, Color.WHITE) as Color).linear_to_srgb())
		m.set_shader_parameter("outside", 1.0 if outside else 0.0)
		m.set_shader_parameter("night", _night)
		m.set_shader_parameter("held", 1.0 if held else 0.0)
		Textures.wear(m, "kit")
		Textures.wear(m, "prints", "tex_p")
	_dressed[key] = m
	return m


static func set_night(k: float) -> void:
	if k == _night:
		return
	_night = k
	for key: Array in _dressed:
		if key[0] == "":
			(_dressed[key] as ShaderMaterial).set_shader_parameter("night", k)


## A whole model as one node, simpler further away. near: m, how far away the first and second level give way.
static func node(folder: String, id: String, n: int, colors: Dictionary = {}, outside: bool = false, near: Vector2 = Vector2(7, 20), far: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var m := Piece.new(whole(folder, id, n).map(func(level: Array) -> Array:
		return [level[0], (level[1] as Array).map(func(role: String) -> ShaderMaterial: return material(role, colors, outside))]), near, shadow)
	m.custom_aabb = box(folder, id, n)
	m.visibility_range_end = far
	return m
