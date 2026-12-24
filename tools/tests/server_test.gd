extends "res://tools/tests/test_base.gd"
## The always-on server (src/server/): what the journal keeps and what a broken file costs, who gets in, a real server killed in
## the middle of things, and a daily restart with eight players on it. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const WorldState := preload("res://src/core/world_state.gd")
const Ids := preload("res://src/core/ids.gd")
const Journal := preload("res://src/server/journal.gd")
const Roll := preload("res://src/server/roll.gd")
const Players := preload("res://src/actors/players.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const DIR := "user://tests/server"

var play: Node
var me: Body
var cmd := Cmd.new()
var _pid := 0


func _ready() -> void:
	(_light if OS.get_cmdline_user_args().has("light") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	_wipe(DIR)
	DirAccess.make_dir_recursive_absolute(DIR)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["journal", _journal], ["broken", _broken], ["roll", _roll], ["kill", _kill], ["daily", _daily]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	if _pid != 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	done("SERVER")


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	for f in DirAccess.get_directories_at(dir):
		_wipe(dir + "/" + f)
		DirAccess.remove_absolute(dir + "/" + f)


# ---------------------------------------------------------------------------------------------------------------- the journal
func _some(n: int) -> WorldState:
	var s := WorldState.new("t", 5)
	for i in n:
		var id := s.ids.mint(Ids.Kind.CAR)
		s.entities.add(id, i % 40)
		s.entities.section(id, &"car").merge({"x": i * 1.5, "model": "plover", "state": PackedByteArray([1, 2, i & 255])})
	s.people["minds"] = {3: {"a": [1, 2]}, 9: {"b": "c"}}
	s.people["turns"] = {}
	s.cash["c2"] = 240
	s.police["files"] = [{"what": "theft", "at": Vector3(1, 2, 3)}]
	return s


func _same(a: WorldState, b: WorldState) -> bool:
	var ok := a.people == b.people and a.cash == b.cash and a.police == b.police and a.props == b.props and a.characters == b.characters and a.entities.size() == b.entities.size()
	for id: int in a.entities.all():
		ok = ok and a.entities.fetch(id) == b.entities.fetch(id)
	return ok and a.ids.snapshot() == b.ids.snapshot() and a.rng.snapshot() == b.rng.snapshot()


func _read(dir: String) -> Array:
	var s := WorldState.new("t", 1)
	var j := Journal.new(dir)
	return [j.load_into(s), s, j]


func _journal() -> void:
	var s := _some(2000)
	var j := Journal.new(DIR + "/a")
	check(j.load_into(s) == ERR_FILE_NOT_FOUND, "an empty folder is a new world")
	j.start()
	var t := 0
	while j.rounds < 1:
		t += 1
		j.step(t)
	check(t < 45, "2,000 cars are looked through in %d ticks" % t)
	var first := j.changed
	while j.rounds < 2:
		t += 1
		j.step(t)
	check(j.changed - first <= 1, "nothing new, nothing written: %d" % (j.changed - first))
	var ids := s.entities.all()
	s.entities.section(ids[7], &"car").x = 99.0
	s.entities.remove(ids[8])
	s.cash["c2"] = 10
	(s.people.minds as Dictionary).erase(3)
	(s.people.minds as Dictionary)[9].b = "d"
	(s.people.turns as Dictionary)[4] = 1
	s.characters[2] = {"at": Vector3(1, 2, 3), "arms": [{}, {"gun": "harbor_9", "mag": 3}]}
	s.rng.stream("x").randi()
	first = j.changed
	j.round_now()
	check(j.changed - first <= 12, "then only what changed: %d pieces" % (j.changed - first))
	note("longest look %.2f ms" % (j.peak_us / 1000.0))
	# Killed here: nobody closes anything.
	while j.written < j.given:
		await get_tree().process_frame
	var r := _read(DIR + "/a")
	check(r[0] == OK and _same(s, r[1]), "it all comes back: %s" % [(r[1] as WorldState).save.report])
	check((r[1] as WorldState).save.report.is_empty() and (r[2] as Journal).problems.is_empty(), "with nothing to say about it")
	(s.people.minds as Dictionary).erase(9)
	j.round_now()
	j.snapshot()
	s.cash["c2"] = 11
	j.round_now()
	j.close()
	r = _read(DIR + "/a")
	check(r[0] == OK and _same(s, r[1]) and (r[1] as WorldState).people.minds == {}, "after a snapshot too, and what is empty is still there")


func _broken() -> void:
	var dir := DIR + "/b"
	var s := _some(50)
	var j := Journal.new(dir)
	j.load_into(s)
	j.start()
	j.round_now()
	j.snapshot()
	s.cash["c2"] = 1
	j.round_now()
	s.cash["c2"] = 2
	j.round_now()
	j.close()
	var log_ := "%s/world.%d.log" % [dir, Journal.numbers(dir, "log").max()]
	var b := FileAccess.get_file_as_bytes(log_)
	var f := FileAccess.open(log_, FileAccess.WRITE)
	f.store_buffer(b.slice(0, b.size() - 9))
	f.close()
	var r := _read(dir)
	check(r[0] == OK and int((r[1] as WorldState).cash.c2) == 1 and (r[2] as Journal).problems.size() == 1, "a log that breaks off costs its last frame: %s" % [(r[2] as Journal).problems])
	# A server that goes on from there, and dies again.
	j = r[2]
	j.start()
	(r[1] as WorldState).cash["c2"] = 5
	j.round_now()
	j.close()
	check(int((_read(dir)[1] as WorldState).cash.c2) == 5, "and the world goes on from there")
	# The newest snapshot is rubbish.
	var snap := "%s/world.%d.snap" % [dir, Journal.numbers(dir, "snap").max()]
	b = FileAccess.get_file_as_bytes(snap)
	b[b.size() / 2] ^= 255
	f = FileAccess.open(snap, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()
	r = _read(dir)
	check(r[0] == OK and int((r[1] as WorldState).cash.c2) == 5 and (r[1] as WorldState).entities.size() == 50, "a rotten snapshot: the one before and its logs do it: %s" % [(r[2] as Journal).problems])
	# A snapshot that can't be written.
	j = r[2]
	j.start()
	j.round_now()
	j.close()
	var n: int = Journal.numbers(dir, "snap").max()
	var before := FileAccess.get_md5("%s/world.%d.snap" % [dir, n])
	DirAccess.make_dir_absolute("%s/world.%d.tmp" % [dir, n + 2])
	r = _read(dir)
	j = r[2]
	j.start()                                 # n + 1
	j.round_now()
	j.snapshot()                              # n + 2: there is a folder in the way
	(r[1] as WorldState).cash["c2"] = 6
	j.round_now()
	j.close()
	check(j.problems.size() >= 1 and FileAccess.get_md5("%s/world.%d.snap" % [dir, n]) == before and not FileAccess.file_exists("%s/world.%d.snap" % [dir, n + 2]), "a snapshot that fails leaves the old ones alone: %s" % [j.problems])
	r = _read(dir)
	check(r[0] == OK and int((r[1] as WorldState).cash.c2) == 6, "and the log went on")
	for x in DirAccess.get_files_at(dir):
		if x.ends_with(".snap") or x.ends_with(".log"):
			f = FileAccess.open(dir + "/" + x, FileAccess.WRITE)
			f.store_string("no")
			f.close()
	check(_read(dir)[0] == ERR_FILE_CORRUPT, "a folder of rubbish isn't taken for a new world")


# --------------------------------------------------------------------------------------------------------------- who gets in
func _hello(who: String, character: int = 0, password: String = "") -> Dictionary:
	return {"name": who, "secret": "the secret of " + who, "character": character, "password": password}


func _roll() -> void:
	Game.state = WorldState.new("t", 1)
	Game.state.scratch = true
	var here: Array = []
	var r := Roll.new()
	r.most = 2
	r.here = func() -> Array: return here
	var a := r.admit(_hello("ann"), 0)
	var b := r.admit(_hello("bo"), 0)
	check(a == {"n": 2, "name": "ann"} and int(b.n) == 3, "everybody gets a number: %s %s" % [a, b])
	here.append_array([2, 3])
	check(r.admit(_hello("ann"), 0).n == 2, "whose line broke comes back as the same")
	check(r.admit(_hello("cy"), 0).refuse == "QUEUE 1" and r.admit(_hello("di"), 100).refuse == "QUEUE 2", "a full world has a line")
	here.erase(3)
	check(r.admit(_hello("di"), 4000).refuse == "QUEUE 2" and int(r.admit(_hello("cy"), 4100).n) == 4, "first come, first in")
	check(r.admit(_hello("ann", 1), 4200).refuse.contains("other character"), "one body at a time")
	here.assign([])
	check(int(r.admit(_hello("ann", 1), 60000).n) == 5 and int(r.admit(_hello("ann"), 60000).n) == 2, "two people each")
	r.banned.append(Roll.hash_of("the secret of bo"))
	check(r.admit(_hello("bo"), 60000).has("refuse"), "banned is banned")
	r.password = "pier"
	check(r.admit(_hello("cy"), 60000).refuse.begins_with("PASSWORD") and int(r.admit(_hello("cy", 0, "pier"), 60000).n) == 4, "the password")
	check(not str(Game.state.accounts).contains("the secret of"), "no secrets are kept")
	Game.state = null


# ------------------------------------------------------------------------------------------------------------- a real server
func _port() -> int:
	return Net.default_port() + 3


func _serve(more: String = "") -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "/s")
	var f := FileAccess.open(DIR + "/s/server.cfg", FileAccess.WRITE)
	f.store_string("[server]\nport=%d\nconsole_port=%d\nlinger=2.0\nrestart=\"\"\ntown=\"waterfront\"\n%s" % [_port(), _port() + 1, more])
	f.close()
	_pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", ProjectSettings.globalize_path(DIR + "/server.log"), "res://scenes/server.tscn", "--", "--world", ProjectSettings.globalize_path(DIR + "/s")])
	for i in 60:
		if (await _order("stats")).contains("players"):
			return
		await _wait(0.5)
	check(false, "the server comes up")


## One order to its console, and the answer.
func _order(line: String) -> String:
	var c := StreamPeerTCP.new()
	if c.connect_to_host("127.0.0.1", _port() + 1) != OK:
		return ""
	var t0 := Time.get_ticks_msec()
	var out := ""
	var asked := false
	while Time.get_ticks_msec() - t0 < 4000:
		c.poll()
		if c.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			if not asked:
				asked = true
				c.put_data((line + "\n").to_utf8_buffer())
			if c.get_available_bytes() > 0:
				out += (c.get_data(c.get_available_bytes())[1] as PackedByteArray).get_string_from_utf8()
			if out.ends_with("\n.\n"):
				break
		elif c.get_status() != StreamPeerTCP.STATUS_CONNECTING:
			break
		await get_tree().process_frame
	c.disconnect_from_host()
	return out


func _in_there() -> bool:
	await _until(func() -> bool: return _up() and Net.active and Net.clock.synced and get_tree().current_scene.players.mine() != null and get_tree().current_scene.players._stands(get_tree().current_scene.players.mine()), 40.0)
	if not _up():
		return false
	play = get_tree().current_scene
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	return me != null


func _kill() -> void:
	await _serve()
	Net.secret = "somebody who tests servers"
	Net.player_name = "TESS"
	Game.join("127.0.0.1:%d" % _port())
	check(await _in_there(), "a player gets in")
	if me == null:
		return
	var n := Net.my_peer()
	check(n == 2 and not play.players.bodies.has(1) and Net.players.size() == 1, "as number %d, and nobody plays the server" % n)
	await _order("send %d home" % n)
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND and me.velocity.length() < 0.1, 10.0)
	await _wait(1.0)
	var from := me.at()
	# Out of the room is a longer story; a few steps in it will do, then money, a gun and the plug.
	cmd.move = Vector2(0, 1)
	cmd.yaw = me.yaw
	await _wait(1.0)
	cmd.move = Vector2.ZERO
	await _wait(3.0)
	var at := me.at()
	var money: int = play.minds.money
	check(at.distance_to(from) > 0.3, "who walks a bit (%.1f m)" % at.distance_to(from))
	var stats := await _order("stats")
	note(stats.replace("\n", "\n    "))
	OS.kill(_pid)                      # waits for it to be gone
	var t0 := Time.get_ticks_msec()
	await _serve()
	note("killed and back up in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	check(Time.get_ticks_msec() - t0 < 60_000, "that takes less than a minute")
	await _until(func() -> bool: return not _up(), 40.0)
	check(Game.back_to != "" or Net.active, "the game notices, and wants back in")
	check(await _in_there(), "by itself")
	check(me != null and Net.my_peer() == n and me.at().distance_to(at) < 0.5, "to the same spot (%.2f m off)" % (me.at().distance_to(at) if me != null else -1.0))
	await _wait(1.0)
	check(int(play.minds.money) == money, "with the same money")
	Net.leave()
	Game.to_menu()
	await _wait(1.0)
	check((await _order("who")).contains("away"), "gone, and the body still stands there")
	await _wait(2.5)
	check((await _order("who")).begins_with("0 of"), "then it doesn't")
	await _order("stop")
	await _until(func() -> bool: return not OS.is_process_running(_pid), 10.0)
	check(not OS.is_process_running(_pid) and OS.get_process_exit_code(_pid) == 0, "it can be stopped")


## Eight at once, a restart, and everybody stands where they stood.
func _daily() -> void:
	await _serve("slots=8\n")
	var pids: Array = []
	for i in 8:
		DirAccess.remove_absolute(DIR + "/light%d.json" % i)
		pids.append(OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/server_test.tscn", "--", "light", str(i), str(_port())]))
	var full := func() -> bool: return (await _order("who")).count("here") >= 8
	for i in 60:
		if await full.call():
			break
		await _wait(0.5)
	check(await full.call(), "eight are in")
	await _wait(12.0)
	var stats := await _order("stats")
	note(stats.replace("\n", "\n    "))
	var before := _spots(await _order("who"))
	var was := _pid
	await _order("restart")
	await _until(func() -> bool: return not OS.is_process_running(was), 15.0)
	check(OS.get_process_exit_code(was) == 75, "it asks to be started again (%d)" % OS.get_process_exit_code(was))
	await _serve("slots=8\n")
	for i in 60:
		if await full.call():
			break
		await _wait(0.5)
	check(await full.call(), "all eight come back by themselves")
	var after := _spots(await _order("who"))
	var far := 0.0
	for k: String in before:
		far = maxf(far, (before[k] as Vector3).distance_to(after.get(k, Vector3.INF)))
	check(before.size() == 8 and far < 1.8, "and stand where they stood (%.2f m at most) %s" % [far, after if far >= 1.8 else ""])
	for p: int in pids:
		OS.kill(p)
	await _order("stop")
	await _until(func() -> bool: return not OS.is_process_running(_pid), 10.0)


func _spots(who: String) -> Dictionary:
	var out := {}
	for line in who.split("\n"):
		var p := line.split("  ")
		if p.size() > 4:
			out[p[0]] = str_to_var("Vector3" + p[3])
	return out


## A player without a picture or a world of their own: walks up and down for ten seconds, then stands.
func _light() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 30
	var args := OS.get_cmdline_user_args()
	Net.secret = "somebody who is number %s here" % args[1]
	Net.player_name = "BOT " + args[1]
	Game.follow_host = false
	for n: StringName in [&"you", &"cmds"]:
		Net.quick.on(n, func(_f: int, _b: PackedByteArray) -> void: pass)
	Net.welcomed.connect(func(_i: Dictionary) -> void: Net.ready_up())
	Game.join("127.0.0.1:" + args[2])
	var seq := 1
	var t := 0.0
	var next := 0.0
	while t < 240.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		if not Net.active or not Net.clock.synced:
			seq = 1
			if not Net.active and Game.back_to == "" and t > next:
				next = t + 2.0
				Game.join("127.0.0.1:" + args[2])
			continue
		var c := Cmd.new()
		c.yaw = int(args[1]) * 0.7
		c.move.y = sin(t * 2.0) if t < 10.0 else 0.0
		var b := PackedByteArray([0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0])
		b.encode_u32(0, seq)
		b.encode_double(5, float(Clock.tick_count))
		for i in 2:
			b.append_array(c.pack())
			b.append(0)
		seq += 2
		Net.quick.send(&"cmds", b)
	get_tree().quit()


# ---------------------------------------------------------------------------------------------------------------------- tools
func _up() -> bool:
	return get_tree().current_scene != null and get_tree().current_scene.name == "Play"


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
