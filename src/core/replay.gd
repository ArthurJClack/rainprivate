extends Node
## A session as what went in: the world it began with, then every button, every packet from the others and every tick, in
## the order the machine that hosted saw them. Played back, the same rules make the same world again. Host only: a client
## has nothing to decide.
##
##   Replay.now                 the one that runs, or null: that check is all a normal session pays
##   Replay.record(path)        before the world opens; Game.to_play() does it
##   Replay.open(path)          then Game.play_back(it)
##
## Every REC_MARK s it writes down where we are and a hash of the world. In playback `splits` says where the two differ.
## `strict`: squares of the map appear when they are asked for, not when a thread is done, so two runs with
## --fixed-fps 60 are equal to the last bit. Bots and tests record like that. A recording of somebody's game isn't
## strict: there the marks also put our body back where it was (`pulls`), so the buttons keep meaning something.

const Save := preload("res://src/core/save.gd")
const Me := preload("res://src/core/replay.gd")

enum Mode { RECORD, PLAY }
enum K { CMD = 1, DRIVE = 2, FRAME = 3, VERB = 4, ACT = 5, PACKET = 6, LINK = 7, UNLINK = 8, MARK = 9, HOST = 10, STAND = 11, END = 12 }

const MAGIC := 0x52505352          # "RSPR"
const FORMAT := 2
const REC_MARK := 60               # steps between two marks
const REC_ALL := 10                # every so many marks everything is looked at, not just who is where
const FLUSH := 300                 # steps between writing to disk
const FAR := 0.6                   # m off its mark at which a loose playback puts us back
const VERBS := {&"say": true, &"job_do": true, &"story_do": true, &"mark": true, &"debug_world": true}      # what only the view asks for, wherever it does
const DRIVE := ["steer", "throttle", "brake", "handbrake", "clutch", "reach"]
const FLAGS := ["horn", "start", "keys", "hop"]
const DROVE := 13                  # bytes of both

static var now: Me = null
static var strict := false

var mode := Mode.RECORD
var path := ""
var head: Dictionary = {}
var step := 0                      # physics steps since the world came up
var live := false                  # the world stands; the Clock waits for it
var over := false                  # playback: nothing left
var splits: Array = []             # playback: [step, [what differs]]
var pulls := 0
var marks := 0
var world_hash := Callable()       # (all: bool) -> {part: hash}
var spot := Callable()             # () -> Vector3, ours
var put := Callable()              # (Vector3) -> void
var _f: FileAccess = null
var _buf := StreamPeerBuffer.new()
var _data := StreamPeerBuffer.new()        # playback: what is left to read
var _next: Dictionary = {}         # playback: the record that waits for its step
var _cmd := PackedByteArray()
var _drive := PackedByteArray()
var _stands := false
var saying := false                # a request is being answered, and what it sets off belongs to it
var _cars: Object = null
var _late: Array = []              # playback: what its moment went by for


static func record(p_path: String, p_head: Dictionary) -> Me:
	stop()
	var r := Me.new()
	r.path = p_path
	r.head = p_head
	DirAccess.make_dir_recursive_absolute(p_path.get_base_dir())
	r._f = FileAccess.open(p_path, FileAccess.WRITE)
	if r._f == null:
		push_warning("no replay: %s" % error_string(FileAccess.get_open_error()))
		r.free()
		return null
	r._f.store_32(MAGIC)
	r._f.store_32(FORMAT)
	var h := var_to_bytes(p_head).compress(FileAccess.COMPRESSION_ZSTD)
	r._f.store_32(var_to_bytes(p_head).size())
	r._f.store_32(h.size())
	r._f.store_buffer(h)
	now = r
	return r


## null when it can't be read.
static func open(p_path: String) -> Me:
	var f := FileAccess.open(p_path, FileAccess.READ)
	if f == null or f.get_32() != MAGIC or f.get_32() != FORMAT:
		return null
	var raw := f.get_32()
	var size := f.get_32()
	var h: Variant = bytes_to_var(f.get_buffer(size).decompress(raw, FileAccess.COMPRESSION_ZSTD))
	if not h is Dictionary:
		return null
	var r := Me.new()
	r.mode = Mode.PLAY
	r.path = p_path
	r.head = h
	while f.get_position() + 8 <= f.get_length():      # one that broke off in the middle plays as far as it goes
		var n := f.get_32()
		var m := f.get_32()
		var b := f.get_buffer(m)
		if b.size() != m:
			break
		r._data.put_data(b.decompress(n, FileAccess.COMPRESSION_ZSTD))
	r._data.seek(0)
	return r


## Everything up to this moment is on disk.
func save_now() -> void:
	if mode == Mode.RECORD:
		_flush()


static func stop() -> void:
	if now == null:
		return
	var r := now
	now = null
	if r.mode == Mode.RECORD:
		r._rec(K.END)
		r._flush()
		r._f.close()
	r.queue_free()


static func playing() -> bool:
	return now != null and now.mode == Mode.PLAY


static func recording() -> bool:
	return now != null and now.mode == Mode.RECORD


func _ready() -> void:
	process_priority = -1000           # before the Clock
	process_physics_priority = -1000
	process_mode = Node.PROCESS_MODE_ALWAYS


## The scene is up: from here on it counts.
func begin(p_hash: Callable, p_spot: Callable, p_put: Callable) -> void:
	world_hash = p_hash
	spot = p_spot
	put = p_put
	live = true
	if strict:
		seed(int(head.seed))           # the few plain randi() that only choose words


# -------------------------------------------------------------------------------------------------------- the file
func _rec(kind: K) -> void:
	_buf.put_u8(kind)
	_buf.put_u32(step)


func _flush() -> void:
	if _buf.get_size() == 0:
		return
	var raw := _buf.data_array
	var b := raw.compress(FileAccess.COMPRESSION_ZSTD)
	_f.store_32(raw.size())
	_f.store_32(b.size())
	_f.store_buffer(b)
	_f.flush()
	_buf = StreamPeerBuffer.new()


## The next record if it is one of `kinds` and its step has come, else {}.
func _take(kinds: Array) -> Dictionary:
	if _next.is_empty():
		if _data.get_position() + 5 > _data.get_size():
			over = true
			return {}
		_next = {"kind": _data.get_u8(), "step": _data.get_u32()}
		match int(_next.kind):
			K.CMD: _next.bytes = _data.get_data(13)[1]
			K.DRIVE: _next.bytes = _data.get_data(DROVE)[1]
			K.FRAME:
				_next.n = _data.get_u8()
				_next.owed = _data.get_double()
			K.VERB, K.MARK: _next.data = _data.get_var()
			K.ACT: _next.what = _data.get_string()
			K.PACKET:
				_next.link = _data.get_64()
				_next.bytes = _data.get_data(_data.get_u32())[1]
			K.LINK, K.UNLINK: _next.link = _data.get_64()
			K.STAND: _next.on = _data.get_u8() == 1
			K.END: over = true
	if int(_next.step) > step or not live or not kinds.has(int(_next.kind)):
		return {}
	var r := _next
	_next = {}
	return r


func _was(kinds: Array) -> Dictionary:
	for i in _late.size():
		if kinds.has(int(_late[i].kind)):
			return _late.pop_at(i)
	return _take(kinds)


# ------------------------------------------------------------------------------------------- what the others call
## Players, before our own body moves: is there ground under us?
func stands(yes: bool) -> bool:
	if not live:
		return yes
	if mode == Mode.RECORD:
		if yes != _stands:
			_stands = yes
			_rec(K.STAND)
			_buf.put_u8(int(yes))
		return yes
	var r := _take([K.STAND])
	if not r.is_empty():
		_stands = r.on
	return _stands and (yes or not strict)


## Players: the buttons of this step.
func cmd(b: PackedByteArray) -> PackedByteArray:
	if mode == Mode.RECORD:
		if b != _cmd:
			_cmd = b
			_rec(K.CMD)
			_buf.put_data(b)
		return b
	var r := _take([K.CMD])
	if not r.is_empty():
		_cmd = r.bytes
	return _cmd


## Cars: pedals and wheel of this step. They come back from the bytes in both directions, so both get equal numbers.
func drive(raw: Dictionary) -> Dictionary:
	if mode == Mode.RECORD:
		var b := PackedByteArray()
		b.resize(DROVE)
		for i in DRIVE.size():
			b.encode_s16(i * 2, clampi(roundi(float(raw.get(DRIVE[i], 0.0)) * 32767.0), -32767, 32767))
		for i in FLAGS.size():
			b[DROVE - 1] |= int(bool(raw.get(FLAGS[i], false))) << i
		if b != _drive:
			_drive = b
			_rec(K.DRIVE)
			_buf.put_data(b)
	else:
		var r := _take([K.DRIVE])
		if not r.is_empty():
			_drive = r.bytes
	var out := {}
	for i in DRIVE.size():
		out[DRIVE[i]] = _drive.decode_s16(i * 2) / 32767.0 if _drive.size() == DROVE else 0.0
	for i in FLAGS.size():
		out[FLAGS[i]] = _drive.size() == DROVE and _drive[DROVE - 1] >> i & 1 == 1
	return out


## Cars: a press at the wheel.
func act(what: String) -> void:
	if mode == Mode.RECORD and live:
		_rec(K.ACT)
		_buf.put_string(what)


## Net.calls: one of ours to the host, which is us. `theirs`: a message a friend could send too. What the rules send comes
## again by itself in playback; what a menu, the phone or a key asks for has to be written down.
func asked(name: StringName, theirs: bool) -> bool:
	return live and not saying and (VERBS.has(name) or theirs and not Engine.is_in_physics_frame() and not Clock.ticking)


func verb(name: StringName, data: Variant) -> void:
	if mode == Mode.RECORD:
		_rec(K.VERB)
		_buf.put_var([String(name), data])


## Net: `kind` K.LINK, K.UNLINK or K.PACKET.
func wire(kind: K, link: int, bytes := PackedByteArray()) -> void:
	if mode == Mode.RECORD and live:
		_rec(kind)
		_buf.put_64(link)
		if kind == K.PACKET:
			_buf.put_u32(bytes.size())
			_buf.put_data(bytes)


func hosted() -> void:
	if mode == Mode.RECORD and live:
		_rec(K.HOST)


## Clock: how many ticks this frame, and what is left over. Playback answers with the recording's, [] = no more for now.
func frame(n: int, owed: float) -> Array:
	if mode == Mode.RECORD:
		_rec(K.FRAME)
		_buf.put_u8(n)
		_buf.put_double(owed)
		return [n, owed]
	before()
	var r := _was([K.FRAME])
	return [] if r.is_empty() else [int(r.n), float(r.owed)]


## Playback: what came in and what was clicked up to the ticks that are next. What was written down after some ticks
## happens after them, or somebody who joins has been here a tick longer than in the recording.
func before() -> void:
	while true:
		var kind := int(_next.get("kind", 0))
		var at := _data.get_position()
		_wires()
		_asks()
		if int(_next.get("kind", 0)) == kind and _data.get_position() == at:
			return


## The scene, at the start of its frame: what the view asked for.
func asks(cars: Object) -> void:
	_cars = cars
	if mode == Mode.PLAY:
		_asks()


func _asks() -> void:
	while _cars != null:
		var r := _was([K.VERB, K.ACT])
		if r.is_empty():
			break
		if int(r.kind) == K.ACT:
			_cars.call(&"act", r.what)
		elif Net.calls.has(StringName(r.data[0])):
			saying = true
			Net.calls.send(StringName(r.data[0]), r.data[1])
			saying = false


func _wires() -> void:
	while true:
		var r := _was([K.LINK, K.UNLINK, K.PACKET, K.HOST])
		if r.is_empty():
			return
		match int(r.kind):
			K.HOST: Net.pretend(Game.shared_world())
			K.LINK: Net._connected(r.link)
			K.UNLINK: Net._disconnected(r.link)
			K.PACKET: Net._arrived(r.link, r.bytes)


func _process(_delta: float) -> void:
	if mode == Mode.PLAY:
		_wires()


func _physics_process(_delta: float) -> void:
	if not live:
		return
	step += 1
	if mode == Mode.RECORD:
		if step % REC_MARK == 0:
			_rec(K.MARK)
			_buf.put_var([spot.call(), world_hash.call(step % (REC_MARK * REC_ALL) == 0)])
			marks += 1
		if step % FLUSH == 0:
			_flush()
		return
	while not over and not _next.is_empty() and int(_next.step) < step - 1:
		_catch_up()
	var r := _take([K.MARK])
	if r.is_empty():
		return
	marks += 1
	var here: Dictionary = world_hash.call(step % (REC_MARK * REC_ALL) == 0)
	var off: Array = []
	for part: String in here:
		if here[part] != (r.data[1] as Dictionary).get(part):
			off.append(part)
	if not off.is_empty():
		splits.append([step, off])
	var at: Vector3 = r.data[0]
	if not bool(head.get("strict", false)) and at != Vector3.INF and (spot.call() as Vector3).distance_to(at) > FAR:
		pulls += 1
		put.call(at)


## A record nobody asked for in time: it happens only when a loose playback has gone its own way.
func _catch_up() -> void:
	var r := _take(K.values())
	match int(r.get("kind", 0)):
		K.CMD: _cmd = r.bytes
		K.DRIVE: _drive = r.bytes
		K.STAND: _stands = r.on
		_: _late.append(r)


## "same to the last bit", or where it first wasn't.
func verdict() -> String:
	if splits.is_empty():
		return "the same world at all %d marks" % marks
	return "differs from %.0f s on (%s), %d of %d marks, put back %d times" % [int(splits[0][0]) / 60.0, ", ".join(splits[0][1]), splits.size(), marks, pulls]
