extends RefCounted
## The rooms one sees through windows: pictures with depth of furnished rooms, in assets/windows (tools/windows makes them out of
## data/interiors/window_rooms.json), as one texture array. The shaders look into them with window_rooms.gdshaderinc, the bake
## says which room is behind which window. docs/systems/windows.md
##   program() what is behind the windows of a building, code_*() how that is written into a wall, pane() into a shop window

const Trades := preload("res://src/core/trades.gd")
const TABLE := "res://data/interiors/window_rooms.json"
const INDEX := "res://data/interiors/window_index.json"
const KITS := "res://data/interiors/kits.json"
const SOURCE := "res://assets/windows/"
const VERSION := 1
const SMALL := 2                   # mips left out at first
const W := 1024                    # px, a layer: 2 x 2 wide rooms, each of them two narrow ones or four shops
const H := 512
const SIZES := ["wide", "narrow", "shop"]
const MODES := ["homes", "floors", "rooms"]
const ONE := 31                    # the program of a wall that says itself which room it is
const HALF := 8                    # windows to each side of the middle such a wall has at most

static var _t: Dictionary = {}
static var _ids: Dictionary = {}   # set -> its number
static var _like: Dictionary = {}  # a set without pictures of its own -> whose it shows
static var _users: Array[ShaderMaterial] = []
static var _array: Texture2DArray = null
static var _out := -1              # mips left out of it
static var _job := -1
static var _made: Texture2DArray = null
static var _aim := -1
static var _key := ""
static var _lock := Mutex.new()


static func table() -> Dictionary:
	_lock.lock()
	if _t.is_empty():
		var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		var kits: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(KITS)) as Dictionary).kinds
		for id: String in t.rooms:
			_ids[id] = _ids.size()
		for id: String in kits:
			if not kits[id].has("seen"):
				_ids["shop_" + id] = _ids.size()
		for id: String in kits:
			if kits[id].has("seen"):   # shows the pictures of another kind
				_like["shop_" + id] = "shop_" + String(kits[id].seen)
		_t = t
	_lock.unlock()
	return _t


# ------------------------------------------------------------------------------------------------------------ for the bake
static func id_of(set_: String) -> int:
	table()
	return int(_ids.get(_like.get(set_, set_), -1))


## The number of the program for a lot: how it is used, what its sign says, whether it is an old hall with big windows.
static func program(use: String, name: String, loft: bool) -> int:
	var rows: Dictionary = table().programs.rows
	var says := Trades.words(name).to_upper()
	var i := 0
	if loft and use == "apartments":
		return rows.keys().find("lofts")
	for k: String in rows:
		var row: Dictionary = rows[k]
		if use in row.use:
			if not row.has("words"):
				return i
			for w: String in row.words:
				if says.contains(w):
					return i
		i += 1
	return 0


## What goes on top of UV2.x of a wall: the program and how many windows it is wide.
static func code(program_: int, windows: int) -> float:
	return 8.0 * program_ + 256.0 * mini(windows, 127)


## The same for a piece of wall with one room behind it, from window `from` on (counted from the middle, -HALF at least), `n` windows wide.
static func code_one(set_: int, from: int, n: int) -> float:
	return 8.0 * ONE + 256.0 * (set_ + 128 * (from + HALF) + 2048 * (n - 1))


## UV2.y of a shop window: which kind of shop, in which colors (Plan's palette), and whether its counter is on the other side.
static func pane(set_: int, look: int, mirrored: bool) -> float:
	return 1.0 + set_ + 128.0 * look + (1024.0 if mirrored else 0.0)


# ---------------------------------------------------------------------------------------------------------------- packing
static func _path() -> String:
	return "res://baked/materials/windows.set"


static func key() -> String:
	if _key == "":
		var c := HashingContext.new()
		c.start(HashingContext.HASH_SHA256)
		c.update(("windows v%d" % VERSION).to_utf8_buffer())
		var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		for s in int(index.sheets):
			c.update(FileAccess.get_file_as_bytes("%ssheet_%02d.webp" % [SOURCE, s]))
		_key = c.finish().hex_encode().left(16)
	return _key


static func packed() -> bool:
	if OS.has_feature("template"):
		return FileAccess.file_exists(_path())
	return FileAccess.file_exists(_path()) and FileAccess.get_file_as_string(_path() + ".key") == key()


## Any thread: every sheet into four compressed layers. Returns an Error.
static func pack() -> int:
	DirAccess.make_dir_recursive_absolute(_path().get_base_dir())
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	var layers: Array = []
	layers.resize(int(index.sheets) * 4)
	var bad := [OK]
	var task := WorkerThreadPool.add_group_task(func(s: int) -> void:
		var sheet := Image.new()
		var err := sheet.load_webp_from_buffer(FileAccess.get_file_as_bytes("%ssheet_%02d.webp" % [SOURCE, s]))
		if err != OK:
			bad[0] = err
			return
		sheet.convert(Image.FORMAT_RGBA8)
		for k in 4:
			var img := sheet.get_region(Rect2i(0, k * H, W, H))
			img.generate_mipmaps()
			img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB)
			layers[s * 4 + k] = [img.get_format(), img.get_data()], int(index.sheets), -1, true, "window rooms")
	WorkerThreadPool.wait_for_group_task_completion(task)
	if bad[0] != OK:
		push_error("windows: a sheet in assets/windows can't be read")
		return bad[0]
	var part_name := "%s.%d" % [_path(), OS.get_process_id()]
	var f := FileAccess.open_compressed(part_name, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return FileAccess.get_open_error()
	f.store_var(layers.slice(0, int(index.layers)))
	f.close()
	DirAccess.rename_absolute(part_name, _path())
	var k := FileAccess.open(_path() + ".key", FileAccess.WRITE)
	k.store_string(key())
	k.close()
	return OK


# ---------------------------------------------------------------------------------------------------------------- showing
## Main thread: from here on `m` can look into the rooms.
static func wear(m: ShaderMaterial) -> void:
	_users.append(m)
	var t := table()
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	var sets := PackedVector4Array()
	var shine := PackedVector4Array()
	for id: String in _ids:
		var at: Array = index.sets.get(id, ["shop", 0, 1])
		var row: Dictionary = t.rooms.get(id, {})
		sets.append(Vector4(SIZES.find(at[0]), at[1], at[2], float(row.size[2]) if row.has("size") else (4.6 if id == "shop_home" else 8.4)))
		var s: Array = row.get("shine", [1.0, 1.0, 1.0, 0.0])
		shine.append(Vector4(s[0], s[1], s[2], s[3]))
	var programs := PackedVector4Array()
	for k: String in t.programs.rows:      # five of them each: what it is, then up to 16 sets
		var row: Dictionary = t.programs.rows[k]
		var list: Array = row.get("odd", row.get("floors", []))
		var small: Array = row.get("small", [row.get("one", ""), row.get("two", ""), row.get("suite", row.get("two", ""))])
		programs.append(Vector4(MODES.find(row.mode), list.size(), small.size(), 1.0 if row.get("own", false) else 0.0))
		for i in 3:
			programs.append(Vector4(_nth(list, i * 4), _nth(list, i * 4 + 1), _nth(list, i * 4 + 2), _nth(list, i * 4 + 3)))
		programs.append(Vector4(_nth(list, 12), _nth(list, 13), _nth(list, 14), _nth(list, 15)))
		programs.append(Vector4(_nth(small, 0), _nth(small, 1), _nth(small, 2), _nth(small, 3)))
	m.set_shader_parameter("room_sets", sets)
	m.set_shader_parameter("room_shine", shine)
	m.set_shader_parameter("room_programs", programs)
	if _array != null:
		m.set_shader_parameter("rooms", _array)


static func _nth(list: Array, i: int) -> float:
	return float(id_of(String(list[i % list.size()]))) if not list.is_empty() else 0.0


## Main thread: the small mips, now. Packs first if nobody did.
static func start() -> void:
	if _array != null or DisplayServer.get_name() == "headless":
		return
	if not packed() and pack() != OK:
		return
	_show(_load(SMALL), SMALL)


static func full(want: int) -> void:
	if _job >= 0 or _array == null or _out == want:
		return
	_aim = want
	_job = WorkerThreadPool.add_task(func() -> void: _made = _load(want), false, "sharp window rooms")


## Main thread, every frame. True once everything asked for is in.
static func poll() -> bool:
	if _job < 0:
		return true
	if not WorkerThreadPool.is_task_completed(_job):
		return false
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	_show(_made, _aim)
	_made = null
	return true


static func finish() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
	_made = null


static func _show(t: Texture2DArray, out: int) -> void:
	_array = t
	_out = out
	for m in _users:
		m.set_shader_parameter("rooms", t)


static func _load(out: int) -> Texture2DArray:
	var f := FileAccess.open_compressed(_path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var raw: Array = f.get_var()
	var layers: Array[Image] = []
	for l: Array in raw:
		var img := Image.create_from_data(W, H, true, l[0], l[1])
		if out > 0:
			var at := img.get_mipmap_offset(out)
			img = Image.create_from_data(W >> out, H >> out, true, l[0], (l[1] as PackedByteArray).slice(at))
		if img.is_compressed() and not RenderingServer.has_os_feature("s3tc"):
			img.decompress()
		layers.append(img)
	var t := Texture2DArray.new()
	t.create_from_images(layers)
	return t
