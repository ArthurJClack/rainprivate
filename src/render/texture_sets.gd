extends RefCounted
## The tiling material textures, as one texture array per set (data/materials/world.json). pack() compresses the PNGs
## once into baked/materials/. After that a set first shows its small mips, which load in a moment, and full() brings the
## sharp ones in on a worker thread when the first near cell arrives. Everything that uses a set gets the swap.

const Windows := preload("res://src/render/window_rooms.gd")
const TABLE := "res://data/materials/world.json"
const SOURCE := "res://assets/materials/"
const VERSION := 4
const FLAT := ["inside"]           # sets whose normals carry nothing else: two channels, a quarter of the memory
const SMALL := 3                   # mips left out at first: 512 px become 64

static var _rows: Dictionary = {}
static var _users: Dictionary = {} # set -> [[ShaderMaterial, what it calls the colors], ...]
static var _arrays: Dictionary = {}# set -> [color, normal, mips left out]
static var _job := -1
static var _made: Dictionary = {}  # what the worker made: set -> [color, normal]
static var _key := ""
static var _aim := -1              # mips left out by the job that runs


## id -> row, without the notes.
static func rows() -> Dictionary:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		for k: String in _rows.keys():
			if k.begins_with("_"):
				_rows.erase(k)
	return _rows


static func sets() -> Dictionary:
	var out: Dictionary = {}
	for id: String in rows():
		var r: Dictionary = rows()[id]
		if not out.has(r.set):
			out[r.set] = []
		var list: Array = out[r.set]
		while list.size() <= int(r.layer):
			list.append("")
		list[int(r.layer)] = id
	return out


# ----------------------------------------------------------------------------------------------------------- packing
static func dir() -> String:
	return "res://baked/materials"


static func key() -> String:
	if _key != "":
		return _key
	var c := HashingContext.new()
	c.start(HashingContext.HASH_SHA256)
	c.update(("materials v%d" % VERSION).to_utf8_buffer())
	c.update(FileAccess.get_file_as_bytes(TABLE))
	for id: String in rows():
		for part: String in ["_c", "_n"]:
			c.update(FileAccess.get_file_as_bytes(SOURCE + String(rows()[id].get("of", id)) + part + ".png"))
	_key = c.finish().hex_encode().left(16)
	return _key


static func packed() -> bool:
	if OS.has_feature("template"):          # an exported game can't compress textures, so it comes with the packed ones
		return FileAccess.file_exists(dir() + "/key")
	return Windows.packed() and FileAccess.file_exists(dir() + "/key") and FileAccess.get_file_as_string(dir() + "/key") == key()


## Any thread. Returns an Error.
static func pack() -> int:
	DirAccess.make_dir_recursive_absolute(dir())
	var list := sets()
	for s: String in list:
		var out := {"color": [], "normal": []}
		for id: String in list[s]:
			for part: String in ["color", "normal"]:
				var img := Image.new()
				var err := img.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCE + String(rows()[id].get("of", id)) + ("_c" if part == "color" else "_n") + ".png"))
				if err != OK:
					push_error("materials: %s has no usable %s map" % [id, part])
					return err
				img.convert(Image.FORMAT_RGBA8)
				img.generate_mipmaps()
				# Color goes to a quarter. Normals keep every bit: four unrelated channels don't survive that.
				if part == "color":
					img.compress_from_channels(Image.COMPRESS_S3TC, Image.USED_CHANNELS_RGBA)      # all alike, or they make no array
				elif s in FLAT:
					img.compress_from_channels(Image.COMPRESS_S3TC, Image.USED_CHANNELS_RG)
				(out[part] as Array).append([img.get_width(), img.get_format(), img.get_data()])
		# Under another name first: a second game starting now must never read half a file.
		var part_name := "%s/%s.%d" % [dir(), s, OS.get_process_id()]
		var f := FileAccess.open_compressed(part_name, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		if f == null:
			return FileAccess.get_open_error()
		f.store_var(out)
		f.close()
		DirAccess.rename_absolute(part_name, dir() + "/" + s + ".set")
	var k := FileAccess.open(dir() + "/key", FileAccess.WRITE)
	k.store_string(key())
	k.close()
	return OK if Windows.packed() else Windows.pack()


# ----------------------------------------------------------------------------------------------------------- showing
## Main thread. From here on `m` wears the set.
static func wear(m: ShaderMaterial, set_name: String, as_: String = "tex_c") -> void:
	if not _users.has(set_name):
		_users[set_name] = []
	(_users[set_name] as Array).append([m, as_])
	if _arrays.has(set_name):
		_dress([m, as_], _arrays[set_name])


## Main thread: the small mips, now. Packs first if nobody did.
static func start() -> void:
	if not _arrays.is_empty():
		return
	if not packed() and pack() != OK:
		return
	for s: String in sets():
		_show(s, _load(s, SMALL), SMALL)
	Windows.start()


## What the setting asks for: how many mips stay out.
static func wanted() -> int:
	return 0 if String(Settings.value("video/textures")) == "high" else 1


## Main thread, any time: brings in the sharp mips in the background. Call poll() every frame.
static func full() -> void:
	var want := wanted()
	Windows.full(want)
	if _job >= 0 or _arrays.is_empty() or int((_arrays.values()[0] as Array)[2]) == want:
		return
	_aim = want
	_job = WorkerThreadPool.add_task(func() -> void:
		for s: String in sets():
			_made[s] = _load(s, want), false, "sharp textures")


## One set a frame, so the swap never piles up. True once everything asked for is in.
static func poll() -> bool:
	if _job < 0:
		return Windows.poll()
	if _made.is_empty():
		if WorkerThreadPool.is_task_completed(_job):
			WorkerThreadPool.wait_for_task_completion(_job)
			_job = -1
		return _job < 0
	if not WorkerThreadPool.is_task_completed(_job):
		return false
	var s: String = _made.keys()[0]
	_show(s, _made[s], _aim)
	_made.erase(s)
	return false


## The game is closing: a job nobody waited for would outlive the engine and crash it on the way out.
static func finish() -> void:
	Windows.finish()
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
	_made.clear()


static func left_out() -> int:
	return int((_arrays.values()[0] as Array)[2]) if not _arrays.is_empty() else -1


static func bytes() -> int:
	var n := 0
	for a: Array in _arrays.values():
		for t: Texture2DArray in [a[0], a[1]]:
			n += int(t.get_width() * t.get_height() * t.get_layers() * (1.0 if t.get_format() in [Image.FORMAT_DXT5, Image.FORMAT_RGTC_RG] else 4.0) * 4.0 / 3.0)
	return n


static func _show(set_name: String, pair: Array, out: int) -> void:
	_arrays[set_name] = [pair[0], pair[1], out]
	for u: Array in _users.get(set_name, []):
		_dress(u, _arrays[set_name])


static func _dress(u: Array, a: Array) -> void:
	var m: ShaderMaterial = u[0]
	m.set_shader_parameter(String(u[1]), a[0])
	if u[1] == "tex_c":
		m.set_shader_parameter("tex_n", a[1])


## [color array, normal array] without the `out` biggest mips.
static func _load(set_name: String, out: int) -> Array:
	var f := FileAccess.open_compressed(dir() + "/" + set_name + ".set", FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var d: Dictionary = f.get_var()
	var pair: Array = []
	for part: String in ["color", "normal"]:
		var layers: Array[Image] = []
		for l: Array in d[part]:
			var size: int = l[0]
			var img := Image.create_from_data(size, size, true, l[1], l[2])
			if out > 0:
				var at := img.get_mipmap_offset(out)
				img = Image.create_from_data(size >> out, size >> out, true, l[1], (l[2] as PackedByteArray).slice(at))
			if img.is_compressed() and not RenderingServer.has_os_feature("s3tc"):
				img.decompress()
			layers.append(img)
		var t := Texture2DArray.new()
		t.create_from_images(layers)
		pair.append(t)
	return pair
