extends "res://tools/tests/test_base.gd"
## Saves: round trip, upgrades, damage, unknown sections, rotation, slots, and the time for 10,000 entities.

const Save := preload("res://src/core/save.gd")
const WorldState := preload("res://src/core/world_state.gd")
const Ids := preload("res://src/core/ids.gd")
const WORLD := "_save_test"

var got: Dictionary = {}


func _ready() -> void:
	_wipe()
	var path := Save.slot_path(WORLD, 1)
	var data := {"money": {"cash": 1250, "dirty": 300}, "stash": [1, 2, 3], "police": {"heat": PackedByteArray([0, 3, 5])}}
	var a := _saver(data, 1)
	check(a.save(path, {"seed": 9}) == OK, "it saves")
	check(int(Save.peek(path).seed) == 9, "the header reads without loading")

	var b := _saver({}, 1)
	check(b.load_file(path) == OK and got == data, "three sections come back the same")
	check(b.report.is_empty(), "with nothing to report (%s)" % [b.report])

	got = {}
	var c := _saver({}, 2)
	check(c.load_file(path) == OK and int((got.money as Dictionary).get("bank", -1)) == 0, "a v1 section upgrades to v2")
	got = {}
	check(c.save(path, {}) == OK and _saver({}, 1).load_file(path) == OK and not got.has("money"), "a section from a newer build is skipped")

	# Flip one byte in the last section: only that one is lost.
	a.save(path, {})
	var bytes := FileAccess.get_file_as_bytes(path)
	bytes[bytes.size() - 3] ^= 0xFF
	_put(path, bytes)
	got = {}
	check(b.load_file(path) == OK and got.has("money") and got.has("stash") and not got.has("police"), "a damaged section is skipped, the rest load")
	check(b.report.size() == 1 and b.report[0].begins_with("police"), "and it is reported (%s)" % [b.report])
	_put(path, bytes.slice(0, bytes.size() - 20))
	got = {}
	check(b.load_file(path) == OK and got.size() == 2, "a cut-off file loads what is whole")
	bytes[40] ^= 0xFF
	_put(path, bytes)
	got = {}
	check(b.load_file(path) == ERR_FILE_CORRUPT and got.is_empty(), "a damaged header touches nothing")
	_put(path, PackedByteArray([1, 2, 3]))
	check(b.load_file(path) == ERR_FILE_CORRUPT, "a file that isn't a save is refused")
	check(b.load_file(Save.slot_path(WORLD, 15)) == ERR_FILE_NOT_FOUND, "an empty slot says so")

	var auto := Save.autosave_path(WORLD)
	for i in 5:
		_saver({"money": {"cash": i}}, 1).save(auto, {"n": i}, true)
	check(int(Save.peek(auto).n) == 4 and int(Save.peek(Save.older(auto, 1)).n) == 3 and int(Save.peek(Save.older(auto, 2)).n) == 2, "autosave keeps the last 3")
	check(not FileAccess.file_exists(Save.older(auto, 3)), "and no more")
	_put(auto, PackedByteArray([0]))
	got = {}
	check(b.load_newest(auto) == OK and int((got.money as Dictionary).cash) == 3, "a broken autosave falls back to the one before")

	_ten_thousand()
	_wipe()
	done("SAVE")


func _saver(data: Dictionary, money_version: int) -> Save:
	var s := Save.new()
	for name: String in ["money", "stash", "police"]:
		s.register_section(name, money_version if name == "money" else 1,
			func() -> Variant: return data.get(name),
			func(d: Variant) -> void: got[name] = d,
			_upgrade if name == "money" else Callable())
	return s


func _upgrade(from: int, d: Variant) -> Variant:
	check(from == 1, "upgrades start from the saved version")
	var m: Dictionary = d
	m["bank"] = 0
	return m


func _ten_thousand() -> void:
	var w := WorldState.new(WORLD, 77)
	for i in 10_000:
		var id := w.ids.mint(Ids.Kind.CAR if i % 4 == 0 else Ids.Kind.ITEM)
		w.entities.add(id, i % 900)
		w.entities.section(id, &"thing")["wear"] = i * 0.01
	var path := Save.slot_path(WORLD, 2)
	var t := Time.get_ticks_usec()
	check(w.save.save_async(path, w.meta()) == OK, "an async save starts")
	var main_ms := (Time.get_ticks_usec() - t) / 1000.0
	check(w.save.save_async(path, w.meta()) == ERR_BUSY, "a second one waits its turn")
	# The save must be a picture of this moment, whatever happens to the world while the worker writes.
	w.entities.clear()
	var worker_ms := w.save.wait()
	note("10,000 entities: %.1f ms on the main thread, %.1f ms on the worker, %d KB" % [main_ms, worker_ms, FileAccess.get_file_as_bytes(path).size() / 1024])
	check(worker_ms > 0.0 and worker_ms < 200.0, "10,000 entities save in under 200 ms (%.1f)" % worker_ms)
	var back := WorldState.new(WORLD, 0)
	check(back.save.load_file(path) == OK and back.entities.size() == 10_000 and back.rng.world_seed == 77, "and load back")


func _put(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _wipe() -> void:
	var dir := Save.world_dir(WORLD)
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
