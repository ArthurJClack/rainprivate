extends RefCounted
## Keeps a world on disk so that a crash costs a second or two. The state is cut into small pieces; about once a second
## every piece that is different from last time goes to a log, spread over the ticks. A thread does the writing, keeps a
## copy of all pieces, and now and then turns the copy into a snapshot and starts a new log. The game never waits for a disk.
##
##   world.<n>.snap    everything, as it was when n began
##   world.<n>.log     what changed since, one frame a round
##
## Loading takes the newest snapshot that is whole and every log from there on. A frame that broke off in the middle is
## where it ends. Moving to another machine = copying the folder.

const Save := preload("res://src/core/save.gd")
const WorldState := preload("res://src/core/world_state.gd")
const MAGIC := 0x4a525352          # "RSRJ"
const FORMAT := 1
const KEEP := 3                    # snapshots, with the logs that belong to them
const META := "meta"
const ENTITIES := "entities"

var dir := ""
var state: WorldState
var budget_us := 1200              # a tick
var pause := 30                    # ticks from the start of one round to the next, at least
var rounds := 0
var changed := 0                   # pieces written so far
var peak_us := 0                   # the longest one step() took
var problems: Array[String] = []   # what went wrong with the disk, for the console
var given := 0                     # frames handed to the thread
var written := 0                   # frames that are on disk; the thread counts
var snaps := 0
var _sums: Dictionary = {}         # path -> hash of what was last written
var _seen: Dictionary = {}         # this round: path -> true
var _todo: Array = []              # this round: [path, Callable or value]
var _at := 0
var _frame: Dictionary = {}        # path -> bytes, null = gone
var _next := 0                     # tick of the next round
var _n := 0                        # the thread's: number of the log it writes
var _copy: Dictionary = {}         # the thread's: path -> bytes
var _log: FileAccess = null
var _thread: Thread = null
var _lock := Mutex.new()
var _bell := Semaphore.new()
var _jobs: Array = []


func _init(p_dir: String) -> void:
	dir = p_dir
	DirAccess.make_dir_recursive_absolute(dir)


func _path(n: int, what: String) -> String:
	return "%s/world.%d.%s" % [dir, n, what]


static func numbers(p_dir: String, what: String) -> Array[int]:
	var out: Array[int] = []
	for f in DirAccess.get_files_at(p_dir):
		var p := f.split(".")
		if p.size() == 3 and p[0] == "world" and p[2] == what and p[1].is_valid_int():
			out.append(int(p[1]))
	out.sort()
	return out


# ------------------------------------------------------------------------------------------------------------- back from disk
## Puts what is on disk into `s`. OK, ERR_FILE_NOT_FOUND = a new world, or ERR_FILE_CORRUPT: nothing here can be read.
func load_into(s: WorldState) -> int:
	state = s
	_copy = {}
	var snaps_ := numbers(dir, "snap")
	var logs := numbers(dir, "log")
	var from := -1
	for i in range(snaps_.size() - 1, -1, -1):
		if _read(_path(snaps_[i], "snap")) == OK:
			from = snaps_[i]
			break
		problems.append("snapshot %d is damaged, taking the one before" % snaps_[i])
		_copy = {}
	if from < 0 and not (logs.has(0) and (snaps_.is_empty() or logs[0] == 0)):
		_n = 0
		return ERR_FILE_NOT_FOUND if snaps_.is_empty() and logs.is_empty() else ERR_FILE_CORRUPT
	for n in logs:
		if n >= maxi(from, 0) and _read(_path(n, "log")) != OK:
			problems.append("log %d breaks off in the middle, as after a crash" % n)       # the next one began with what could be read
	_n = maxi(snaps_.max() if not snaps_.is_empty() else 0, logs.max() if not logs.is_empty() else 0)
	if _copy.is_empty():
		return ERR_FILE_NOT_FOUND
	for p: Array in _copy:
		_sums[p] = hash(_copy[p])
	_restore()
	return OK


func _read(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8 or f.get_32() != MAGIC or f.get_32() != FORMAT:
		return ERR_FILE_CORRUPT
	while f.get_position() < f.get_length():
		if f.get_length() - f.get_position() < 28:
			return ERR_FILE_CORRUPT
		var size := f.get_64()
		var raw := f.get_32()
		var sum := f.get_buffer(16)
		if size <= 0 or size > f.get_length() - f.get_position():
			return ERR_FILE_CORRUPT
		var b := f.get_buffer(size)
		if Save._md5(b) != sum:
			return ERR_FILE_CORRUPT
		_apply(bytes_to_var(b.decompress(raw, FileAccess.COMPRESSION_ZSTD)))
	return OK


func _apply(frame: Dictionary) -> void:
	for p: Array in frame:
		if frame[p] == null:
			_copy.erase(p)
		else:
			_copy[p] = frame[p]


## Pieces to sections. The short paths first: they are what the longer ones go into.
func _restore() -> void:
	var out: Dictionary = {}
	var meta: Dictionary = bytes_to_var(_copy[[META]]) if _copy.has([META]) else {}
	var ents: Dictionary = {}
	for deep in [1, 2, 3]:
		for p: Array in _copy:
			if p.size() != deep or String(p[0]) == META:
				continue
			var v: Variant = bytes_to_var(_copy[p])
			if String(p[0]) == ENTITIES:
				ents[p[1]] = v
			elif deep == 1:
				out[p[0]] = v
			elif deep == 2:
				(out.get_or_add(p[0], {}) as Dictionary)[p[1]] = v
			else:
				((out.get_or_add(p[0], {}) as Dictionary).get_or_add(p[1], {}) as Dictionary)[p[2]] = v
	out[ENTITIES] = _columns(ents)
	var versions: Dictionary = meta.get("versions", {})
	state.save.report = []
	for name: String in out:
		state.save.take_in(name, int(versions.get(name, 1)), out[name])


## As src/core/entities.gd wants them.
static func _columns(ents: Dictionary) -> Dictionary:
	var ids := PackedInt64Array()
	var cells := PackedInt64Array()
	var owners := PackedInt32Array()
	var flags := PackedInt32Array()
	var sections := {}
	for id: int in ents:
		var e: Array = ents[id]
		ids.append(id)
		cells.append(int(e[0]))
		owners.append(int(e[1]))
		flags.append(int(e[2]))
		if not (e[3] as Dictionary).is_empty():
			sections[id] = e[3]
	return {"ids": ids, "cells": cells, "owners": owners, "flags": flags, "sections": sections}


# --------------------------------------------------------------------------------------------------------------- every tick
func start() -> void:
	_thread = Thread.new()
	_thread.start(_work)
	snapshot()                             # what was just loaded, whole again


## The next few pieces. A new round begins when the last one is done and `pause` ticks have gone by.
func step(tick: int) -> void:
	var t0 := Time.get_ticks_usec()
	if _todo.is_empty():
		if tick < _next:
			return
		_next = tick + pause
		_begin()
	while _at < _todo.size():
		var x: Array = _todo[_at]
		_at += 1
		_look(x[0], x[1])
		if Time.get_ticks_usec() - t0 > budget_us:
			break
	if _at >= _todo.size():
		_end()
	peak_us = maxi(peak_us, Time.get_ticks_usec() - t0)


## Everything there is right now, in one go: on the way out.
func round_now() -> void:
	if _todo.is_empty():
		_begin()
	else:                                  # finish that one, then a whole one
		while _at < _todo.size():
			_look(_todo[_at][0], _todo[_at][1])
			_at += 1
		_end()
		_begin()
	while _at < _todo.size():
		_look(_todo[_at][0], _todo[_at][1])
		_at += 1
	_end()


func _begin() -> void:
	_seen.clear()
	_todo.clear()
	_at = 0
	var versions := {}
	for name: String in state.save.sections():
		versions[name] = state.save.version_of(name)
		if name == ENTITIES:
			for id: int in state.entities.all():
				_todo.append([[ENTITIES, id], null])
			continue
		var d: Variant = state.get(name)
		if not d is Dictionary:
			_todo.append([[name], state.save.writer_of(name)])
			continue
		for k: Variant in d:
			var v: Variant = d[k]
			if v is Dictionary and not (v as Dictionary).is_empty():
				_todo.append([[name, k], {}])       # so it is a dictionary even when nothing is left in it
				for k2: Variant in v:
					_todo.append([[name, k, k2], v])
			else:
				_todo.append([[name, k], d])
	_todo.append([[META], {"versions": versions, "about": state.meta()}])


func _look(p: Array, from: Variant) -> void:
	var v: Variant
	if p.size() == 2 and String(p[0]) == ENTITIES:
		var e := state.entities.fetch(p[1])
		if e.is_empty():
			return                         # gone since the round began
		v = [e.cell, e.owner_peer, e.flags, e.sections]
	elif from is Callable:
		v = (from as Callable).call()
	elif p.size() == 1 or (from as Dictionary).is_empty():
		v = from
	elif (from as Dictionary).has(p[-1]):
		v = from[p[-1]]
	else:
		return
	var b := var_to_bytes(v)
	var sum := hash(b)
	_seen[p] = true
	if _sums.get(p) != sum:
		_sums[p] = sum
		_frame[p] = b


func _end() -> void:
	for p: Array in _sums.keys():
		if not _seen.has(p):
			_sums.erase(p)
			_frame[p] = null
	_todo = []
	_at = 0
	rounds += 1
	changed += _frame.size()
	if not _frame.is_empty():
		given += 1
		_give(["frame", _frame])
		_frame = {}


func snapshot() -> void:
	_give(["snap"])


## Until everything handed over is on disk.
func close() -> void:
	if _thread == null:
		return
	_give(["quit"])
	_thread.wait_to_finish()
	_thread = null


func _give(job: Array) -> void:
	_lock.lock()
	_jobs.append(job)
	_lock.unlock()
	_bell.post()


# -------------------------------------------------------------------------------------------------------------- the thread
func _work() -> void:
	while true:
		_bell.wait()
		_lock.lock()
		var job: Array = _jobs.pop_front()
		_lock.unlock()
		match String(job[0]):
			"frame":
				_apply(job[1])
				if _log != null and _put(_log, job[1]) == OK:
					written += 1
				else:
					_wrong("the log can't be written")
			"snap": _snap()
			"quit":
				if _log != null:
					_log.close()
					_log = null
				return


func _wrong(why: String) -> void:
	_lock.lock()
	if problems.size() < 50 and (problems.is_empty() or problems[-1] != why):
		problems.append(why)
	_lock.unlock()


static func _put(f: FileAccess, frame: Dictionary) -> int:
	var raw := var_to_bytes(frame)
	var b := raw.compress(FileAccess.COMPRESSION_ZSTD)
	f.store_64(b.size())
	f.store_32(raw.size())
	f.store_buffer(Save._md5(b))
	f.store_buffer(b)
	f.flush()
	return f.get_error()


static func _fresh(path: String) -> FileAccess:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_32(MAGIC)
		f.store_32(FORMAT)
		f.flush()
	return f


## The copy, whole, under the next number, and a new log. If that fails the old pair goes on as if nothing had happened.
func _snap() -> void:
	var n := _n + 1
	var tmp := _path(n, "tmp")
	var f := _fresh(tmp)
	var err := FileAccess.get_open_error() if f == null else _put(f, _copy)
	if f != null:
		f.close()
	if err == OK:
		err = DirAccess.rename_absolute(tmp, _path(n, "snap"))
	var log_ := _fresh(_path(n, "log")) if err == OK else null
	if log_ == null:
		_wrong("snapshot %d didn't work (%s), the log goes on" % [n, error_string(err)])
		DirAccess.remove_absolute(tmp)
		if _log == null:                   # the very first: at least a log to go with what there was
			_log = _fresh(_path(n, "log"))
			_n = n
		return
	if _log != null:
		_log.close()
	_log = log_
	_n = n
	snaps += 1
	for what: String in ["snap", "log"]:
		for old in numbers(dir, what):
			if old <= n - KEEP:
				DirAccess.remove_absolute(_path(old, what))
