extends RefCounted
## One file, one section per system. Each system registers how to write, read and upgrade its own section and never
## sees another's. A damaged or unknown section is skipped and reported; the rest still loads.
##
## File: magic, format, header length, header md5, header, then each section's compressed bytes. The header holds the
## caller's meta (seed, game time, play time...) and the section table {name, version, raw, size, md5}.
## The same class writes world saves (host) and each player's personal save; they are just two instances.

const SettingsScript := preload("res://src/autoload/settings.gd")
const MAGIC := 0x56415352          # "RSAV"
const FORMAT := 1
const MAX_RAW := 512 * 1024 * 1024 # a table that claims more than this is damage, not data
const KEEP := 3                    # world.sav plus the two before it
const SLOTS := 15

signal finished(path: String, error: int)

var report: Array[String] = []     # what the last load skipped, in plain words
var _sections: Dictionary = {}     # name -> {version, write, read, upgrade}
var _task := -1
var _task_out: Dictionary = {}     # filled on the worker: {error, ms}
var _task_path := ""


## write() -> Variant (plain data, no objects; it must be a copy, because it is encoded on a worker thread)
## read(data)
## upgrade(from_version, data) -> data one version newer; called repeatedly until it is current
func register_section(name: String, version: int, write: Callable, read: Callable, upgrade: Callable = Callable()) -> void:
	assert(not _sections.has(name), "section %s registered twice" % name)
	_sections[name] = {"version": version, "write": write, "read": read, "upgrade": upgrade}


## Main thread: collects every section. Cheap; the slow part is encode().
func capture(meta: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for name: String in _sections:
		var s: Dictionary = _sections[name]
		out[name] = {"version": s.version, "data": (s.write as Callable).call()}
	return {"meta": meta, "sections": out}


## Any thread: the captured state as file bytes.
static func encode(captured: Dictionary) -> PackedByteArray:
	var table: Array = []
	var body := PackedByteArray()
	var sections: Dictionary = captured.sections
	for name: String in sections:
		var s: Dictionary = sections[name]
		var raw := var_to_bytes(s.data)
		var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
		table.append({"name": name, "version": s.version, "raw": raw.size(), "size": packed.size(), "md5": _md5(packed)})
		body.append_array(packed)
	var header := var_to_bytes({"meta": captured.meta, "table": table})
	var out := PackedByteArray()
	out.resize(12)
	out.encode_u32(0, MAGIC)
	out.encode_u32(4, FORMAT)
	out.encode_u32(8, header.size())
	out.append_array(_md5(header))
	out.append_array(header)
	out.append_array(body)
	return out


## Saves now, on this thread. Returns an Error.
func save(path: String, meta: Dictionary, rotate: bool = false) -> int:
	return _write(path, encode(capture(meta)), rotate)


## Captures now, encodes and writes on a worker. `finished` fires from poll(). ERR_BUSY while one is running.
func save_async(path: String, meta: Dictionary, rotate: bool = false) -> int:
	if _task >= 0:
		return ERR_BUSY
	var captured := capture(meta)
	_task_path = path
	_task_out = {}
	var out := _task_out
	_task = WorkerThreadPool.add_task(func() -> void:
		var t0 := Time.get_ticks_usec()
		out.error = _write(path, encode(captured), rotate)
		out.ms = (Time.get_ticks_usec() - t0) / 1000.0, false, "save")
	return OK


## Call every frame. True while a save is still running.
func poll() -> bool:
	if _task < 0:
		return false
	if not WorkerThreadPool.is_task_completed(_task):
		return true
	_finish()
	return false


## Blocks until a running save is on disk (quitting, tests). Returns how long the worker took in ms.
func wait() -> float:
	if _task >= 0:
		_finish()
	return float(_task_out.get("ms", 0.0))


func _finish() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	finished.emit(_task_path, int(_task_out.error))


## Loads every section it can. Returns OK even if some were skipped (see `report`), an Error if the file is unusable,
## in which case no section was touched.
func load_file(path: String) -> int:
	report = []
	var bytes := FileAccess.get_file_as_bytes(path)
	return load_bytes(bytes, path) if not bytes.is_empty() else ERR_FILE_NOT_FOUND


func load_bytes(bytes: PackedByteArray, path: String = "") -> int:
	var head := _header(bytes)
	if head.is_empty():
		report.append("%s: the header is damaged" % path.get_file())
		return ERR_FILE_CORRUPT
	var at: int = int(head.body)
	var seen: Dictionary = {}
	for row: Dictionary in head.table:
		var size := int(row.size)
		var name := String(row.name)
		seen[name] = true
		var packed := bytes.slice(at, at + size)
		at += size
		if not _sections.has(name):
			report.append("%s: no system reads this section" % name)
			continue
		if packed.size() != size or _md5(packed) != (row.md5 as PackedByteArray) or int(row.raw) > MAX_RAW:
			report.append("%s: damaged, skipped" % name)
			continue
		take_in(name, int(row.version), bytes_to_var(packed.decompress(int(row.raw), FileAccess.COMPRESSION_ZSTD)))
	for name: String in _sections:
		if not seen.has(name):
			report.append("%s: not in this save, starts fresh" % name)
	return OK


## One section from outside, brought up to date first.
func take_in(name: String, v: int, data: Variant) -> void:
	if not _sections.has(name):
		report.append("%s: no system reads this section" % name)
		return
	var s: Dictionary = _sections[name]
	if v > int(s.version):
		report.append("%s: written by a newer build (v%d), skipped" % [name, v])
		return
	if v < int(s.version) and not (s.upgrade as Callable).is_valid():
		report.append("%s: no upgrade from v%d, skipped" % [name, v])
		return
	while v < int(s.version):
		data = (s.upgrade as Callable).call(v, data)
		v += 1
	(s.read as Callable).call(data)


func sections() -> Array:
	return _sections.keys()


func version_of(name: String) -> int:
	return _sections[name].version


func writer_of(name: String) -> Callable:
	return _sections[name].write


## The newest file of a rotated save that still opens: path, then path's older copies. OK if one loaded.
func load_newest(path: String) -> int:
	var err := ERR_FILE_NOT_FOUND
	for i in KEEP:
		var e := load_file(older(path, i))
		if e == OK:
			return OK
		if e != ERR_FILE_NOT_FOUND:
			err = e
	return err


## Just the meta, for save lists. Empty if the file is missing or damaged.
static func peek(path: String) -> Dictionary:
	var h := _header(FileAccess.get_file_as_bytes(path))
	return {} if h.is_empty() else h.meta


## Test runs keep their saves away from the player's.
static func world_dir(world: String) -> String:
	return ("user://tests/saves/" if SettingsScript.is_test_run() else "user://saves/") + world.validate_filename()


## The autosave: world.sav, with world.1.sav and world.2.sav before it.
static func autosave_path(world: String) -> String:
	return world_dir(world) + "/world.sav"


static func slot_path(world: String, slot: int) -> String:
	assert(slot >= 1 and slot <= SLOTS)
	return "%s/slot_%02d.sav" % [world_dir(world), slot]


static func older(path: String, n: int) -> String:
	return path if n == 0 else "%s.%d.%s" % [path.get_basename(), n, path.get_extension()]


## Temp file first, then swap, so a crash leaves either the old save or the new one.
static func _write(path: String, bytes: PackedByteArray, rotate: bool) -> int:
	var dir := path.get_base_dir()
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		return err
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(bytes)
	err = f.get_error()
	f.close()
	if err != OK:
		DirAccess.remove_absolute(tmp)
		return err
	if rotate:
		for i in range(KEEP - 1, 0, -1):
			if FileAccess.file_exists(older(path, i - 1)):
				DirAccess.rename_absolute(older(path, i - 1), older(path, i))
	return DirAccess.rename_absolute(tmp, path)


static func _header(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 28 or bytes.decode_u32(0) != MAGIC or bytes.decode_u32(4) != FORMAT:
		return {}
	var n := bytes.decode_u32(8)
	var raw := bytes.slice(28, 28 + n)
	if raw.size() != n or _md5(raw) != bytes.slice(12, 28):
		return {}
	var h: Dictionary = bytes_to_var(raw)
	h["body"] = 28 + n
	return h


static func _md5(b: PackedByteArray) -> PackedByteArray:
	var c := HashingContext.new()
	c.start(HashingContext.HASH_MD5)
	if not b.is_empty():
		c.update(b)
	return c.finish()
