extends SceneTree
## Which script functions eat the time: plays the editor's part for a game started with --remote-debug, has it count, and prints the list.
##   godot --headless --path . -s res://tools/perf/listen.gd -- [seconds to wait=60] [seconds to count=10] [port=6017]
##   godot --path . --remote-debug tcp://127.0.0.1:6017 res://tools/perf/session.tscn

var _server := TCPServer.new()
var _peer: PacketPeerStream
var _wait := 60.0
var _count := 10.0
var _names := {}
var _frames := 0
var _ms := 0.0
var _state := 0
var _t := 0.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_wait = float(a[0]) if a.size() > 0 else _wait
	_count = float(a[1]) if a.size() > 1 else _count
	print("listening: %s" % error_string(_server.listen(int(a[2]) if a.size() > 2 else 6017, "127.0.0.1")))


func _send(what: String, data: Array) -> void:
	_peer.put_var([what, 1, data])


func _process(delta: float) -> bool:
	if _peer == null:
		if _server.is_connection_available():
			_peer = PacketPeerStream.new()
			_peer.input_buffer_max_size = 1 << 25
			_peer.stream_peer = _server.take_connection()
			print("connected")
		return false
	while _peer.get_available_packet_count() > 0:
		var m: Variant = _peer.get_var()
		if m is Array and (m as Array).size() >= 2:
			_got(String(m[0]), (m as Array)[-1])
	_t += delta
	if _state == 0 and _t > _wait:
		_state = 1
		_t = 0.0
		_send("profiler:servers", [true, [2048, false]])
	elif _state == 1 and _t > _count:
		_state = 2
		_send("profiler:servers", [false, []])
	return _state == 3 or _state == 2 and _t > _count + 30.0


func _got(what: String, d: Array) -> void:
	match what:
		"servers:function_signature":
			_names[int(d[1])] = String(d[0])
		"servers:profile_frame":
			_frames += 1
			_ms += float(d[1]) * 1000.0
		"servers:profile_total":
			_list(d)
			_state = 3
		"debug_enter":
			_send("continue", [])


## [frame, frame time, process, physics, physics frame, script time, how many servers, [name, how many, ...] ..., how many functions x 5, [id, calls, self, all, inside the engine] ...]
func _list(d: Array) -> void:
	print("%d frames of %.1f ms" % [_frames, _ms / maxi(_frames, 1)])
	var i := 7
	for s in int(d[6]):
		i += 2 + int(d[i + 1])
	var rows: Array = []
	for k in range(i + 1, d.size() - 4, 5):
		rows.append([_names.get(int(d[k]), "?"), int(d[k + 1]), float(d[k + 2]) * 1000.0, float(d[k + 3]) * 1000.0, float(d[k + 4]) * 1000.0])
	for by: int in [2, 3]:
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[by] > b[by])
		print("--- by %s: ms a frame alone, with what it calls, in the engine, calls a frame" % ["", "", "its own time", "all of it"][by])
		for r: Array in rows.slice(0, 70):
			print("%7.2f %7.2f %7.2f %8.1f  %s" % [r[2] / _frames, r[3] / _frames, r[4] / _frames, float(r[1]) / _frames, r[0]])
