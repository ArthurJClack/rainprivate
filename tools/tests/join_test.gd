extends "res://tools/tests/test_base.gd"
## Joining for real, as the menu does it: this process flies over the test city and hosts, a second one joins, lands in
## the same world next to the host, and each sees the other move. Then the host goes away.

const Flyers := preload("res://src/view/flyers.gd")
const Ids := preload("res://src/core/ids.gd")
const Save := preload("res://src/core/save.gd")
const OUT := "user://tests/join.json"


func _ready() -> void:
	(_play if OS.get_cmdline_user_args().is_empty() else _guest).call_deferred()


func _play() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	Game.to_fly("")
	await _until(func() -> bool: return _scene() == "Fly", 5.0)
	var fly := get_tree().current_scene
	fly.look_from(Vector3(500, 40, -300), 0.0, 0.0)
	check(Game.host() == OK and Net.is_host(), "the world on screen can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/join_test.tscn", "--", "guest"])
	await _until(func() -> bool: return Net.is_ready(2), 15.0)
	check(Net.is_ready(2), "the guest gets in")
	await _until(func() -> bool: return Game.flyers.has(Flyers.id_of(2)), 5.0)
	for i in 120:
		fly.cam.position.x += 0.2
		await get_tree().process_frame
	check(Streamer.full_cells(2).size() > 9, "the host keeps a ring around the guest")
	var g: Dictionary = Net.players.get(2, {})
	check(not g.is_empty() and Vector3(float(g.x) - 520.0, 0, float(g.z) + 300.0).length() < 60.0, "the guest starts next to the host")
	var lamps := fly.find_children("*", "Label3D", true, false)
	check(lamps.size() == 1 and (lamps[0] as Label3D).text == "PLAYER", "the host sees the guest, by name")
	Game.to_menu()
	await _until(func() -> bool: return not OS.is_process_running(pid), 10.0)
	check(not Net.active and Game.state == null, "leaving closes the session")
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	if d is Dictionary:
		note("guest: %s" % JSON.stringify(d))
		check(bool(d.remote) and not bool(d.minted), "the guest's copy isn't its own: no saves, no new ids")
		check(int(d.lamps) == 1 and float(d.moved) > 5.0, "the guest sees the host move (%.1f m)" % float(d.moved))
		check(int(d.cells) > 9, "the guest's world streams in")
		check(String(d.end_scene) == "Menu" and String(d.why).contains("host"), "and when the host leaves, the guest is back in the menu and told why (%s)" % d.why)
	else:
		check(false, "the guest reports back")
	if OS.is_process_running(pid):
		OS.kill(pid)
	done("JOIN")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	var out := {"why": ""}
	Net.ended.connect(func(why: String) -> void: out.why = why)
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Fly" and Game.flyers.has(Flyers.id_of(1)), 12.0)
	await _until(func() -> bool: return Streamer.running() and Streamer.counts().full > 9, 5.0)
	var id := Flyers.id_of(1)
	out.remote = Game.state != null and Game.state.remote
	out.minted = Game.state != null and Game.state.ids.can_mint
	out.cells = Streamer.counts().full
	if Game.flyers.has(id):
		var a := Game.flyers.position(id, Clock.tick_count)
		await get_tree().create_timer(1.0).timeout
		var b := Game.flyers.position(id, Clock.tick_count)
		out.moved = absf(b[0] - a[0])
	out.lamps = get_tree().current_scene.find_children("*", "Label3D", true, false).size()
	await _until(func() -> bool: return _scene() == "Menu", 12.0)
	out.end_scene = _scene()
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	get_tree().quit()


func _scene() -> String:
	var s := get_tree().current_scene
	return String(s.name) if s != null else ""


func _until(what: Callable, seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t0 < seconds * 1000.0:
		await get_tree().process_frame
