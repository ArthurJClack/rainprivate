extends "res://tools/tests/test_base.gd"
## A friend who loads a city answers nothing for as long as that takes, and then the whole world is sent at once. One packet
## of that gets lost here, on purpose, in a relay between the two: it has to come again soon, or nothing the host says
## arrives until it does. The client is a process of its own.

const PORT := 27581
const RELAY := 27582
const OUT := "user://tests/stall.json"
const COUNT := 300
const LOADS := 9000                # ms

var relay := UDPServer.new()
var lines: Array = []              # [the client's side, the host's side]
var lose := 0                      # so many of the big ones to the client get lost
var lost := 0
var got: Array = []                # client: numbers, as they come
var late := 0                      # client: ms from the first to the last


func _ready() -> void:
	Game.follow_host = false
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	Net.calls.on(&"test_n", func(_from: int, x: Array) -> void: got.append(int(x[0])))
	Net.calls.on(&"test_hello", func(_from: int, _x: Variant) -> void: pass, true)
	if OS.get_cmdline_user_args().has("joins"):
		await _client()
	else:
		await _host()
		done("STALL")


func _process(_delta: float) -> void:
	if not relay.is_listening():
		return
	relay.poll()
	while relay.is_connection_available():
		var there := PacketPeerUDP.new()
		there.connect_to_host("127.0.0.1", PORT)
		lines.append([relay.take_connection(), there])
	for l: Array in lines:
		var near: PacketPeerUDP = l[0]
		var far: PacketPeerUDP = l[1]
		while near.get_available_packet_count() > 0:
			far.put_packet(near.get_packet())
		while far.get_available_packet_count() > 0:
			var b := far.get_packet()
			if lose > 0 and b.size() > 800:
				lose -= 1
				lost += 1
			else:
				near.put_packet(b)


func _host() -> void:
	DirAccess.remove_absolute(OUT)
	check(relay.listen(RELAY, "127.0.0.1") == OK, "the relay listens")
	check(Net.host({"world": "test", "seed": 1, "map": "", "map_key": ""}, PORT) == OK, "hosting")
	Net.player_ready.connect(func(_n: int) -> void:
		lose = 1
		for k in COUNT:
			Net.calls.send(&"test_n", [k, "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"]))
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/stall_test.tscn", "--", "joins"])
	await _until(func() -> bool: return Net.players.has(2), 30.0)
	for k in 6:                        # the world goes on while they load
		await get_tree().create_timer(1.0).timeout
		Net.calls.send(&"test_n", [-1])
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 60.0)
	await get_tree().create_timer(0.3).timeout
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the client reports back")
		return
	check(lost == 1, "a packet of the first ones got lost")
	check(int(x.n) == COUNT and bool(x.sorted), "all of it arrives, in order (%d of %d)" % [x.n, COUNT])
	check(int(x.live) < 1500, "the world is there %d ms after the city is" % int(x.live))
	check(int(x.ms) < 2500, "a lost packet holds it up for %d ms" % int(x.ms))
	Net.leave()


func _client() -> void:
	var at := [0, 0]
	Net.welcomed.connect(func(_i: Dictionary) -> void:
		OS.delay_msec(LOADS)
		at[0] = Time.get_ticks_msec()
		Net.ready_up())
	Net.live.connect(func() -> void: at[1] = Time.get_ticks_msec())
	Net.join("127.0.0.1:%d" % RELAY)
	await _until(func() -> bool: return got.has(COUNT - 1), 50.0)
	late = Time.get_ticks_msec() - int(at[1])
	var all := got.filter(func(n: int) -> bool: return n >= 0)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify({"n": all.size(), "sorted": all == range(COUNT), "live": int(at[1]) - int(at[0]), "ms": late}))
	f.close()
	await get_tree().create_timer(20.0).timeout
	get_tree().quit()


func _until(f: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0 and not f.call():
		await get_tree().process_frame
