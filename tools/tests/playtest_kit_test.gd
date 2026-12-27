extends "res://tools/tests/test_base.gd"
## Replays (src/core/replay.gd), bots, telemetry and the debug keys. `-- only <part ...>` runs just those.
## The sessions run in processes of their own, like they would for a bug report.

const Baker := preload("res://src/bake/baker.gd")
const Replay := preload("res://src/core/replay.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Residents := preload("res://src/pop/residents.gd")
const Players := preload("res://src/actors/players.gd")
const Telemetry := preload("res://src/telemetry/telemetry.gd")
const Heat := preload("res://src/debug/heat.gd")
const Tools := preload("res://src/debug/tools.gd")
const DIR := "user://tests/kit"

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute(DIR)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["session", _session], ["errands", _errands], ["friends", _friends], ["keys", _keys], ["telemetry", _telemetry]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	done("PLAYTEST_KIT")


## Two minutes of a bot, then the recording in another process: the same world.
func _session() -> void:
	var r := await _bot("session", ["7", "2", _file("session"), "walk,drive"])
	check(not r.is_empty() and r.errors.is_empty(), "two minutes of a bot without an error %s" % [r.get("errors", "no report")])
	check(r.get("stuck", [0]).is_empty(), "and it never got stuck %s" % [r.get("stuck", "")])
	note("%.0f kB" % (FileAccess.get_file_as_bytes(DIR + "/session.replay").size() / 1024.0))
	await _again("session", 118.0)


## Phone, cab, jacket, mask: what menus ask for is in the recording. Played back on a machine whose threads are slow.
func _errands() -> void:
	var r := await _bot("errands", ["1", "0.3", _file("errands"), "errands,walk"])
	check(r.get("errors", [0]).is_empty() and not r.goals.is_empty() and r.goals[0][2] == "ok", "a bot that writes, orders and dresses %s" % [r.get("goals", "no report")])
	OS.set_environment("RAINSHADOW_LATE", "150")
	await _again("errands", 17.0)
	OS.set_environment("RAINSHADOW_LATE", "")


## Someone else in it, on a connection that drops things: their packets are in the replay, so it still makes the same world.
func _friends() -> void:
	var guest := _start("res://tools/bots/run.tscn", ["12", "0.8", _file("guest"), "walk,drive", "join"], false)
	var r := await _bot("host", ["11", "1.5", _file("host"), "walk", "host"])
	check(int(r.get("guests", 0)) == 1, "a bot came in from another machine")
	check(r.get("errors", [0]).is_empty(), "the host without an error %s" % [r.get("errors", "no report")])
	await _until(func() -> bool: return not OS.is_process_running(guest), 30.0)
	if OS.is_process_running(guest):
		OS.kill(guest)
	var g: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/guest.json"))
	check(g is Dictionary and g["in"] and g.errors.is_empty() and float(g.s) > 40.0, "and it walked about there %s" % [g])
	await _again("host", 88.0)


func _keys() -> void:
	Game.to_play("waterfront")
	await _until(func() -> bool: return _up() and get_tree().current_scene.residents != null, 10.0)
	play = get_tree().current_scene
	await _until(func() -> bool: return not play.residents.out.is_empty(), 20.0)
	check(play.tools == null, "nothing of it is there before the first key")
	_key(KEY_F4)
	await _frames(2)
	check(play.tools != null and play.tools.inspect, "F4 looks inside")
	var t: Tools = play.tools
	var l: Residents.Life = play.residents.out.values()[0]
	var said := "\n".join(t.about(l.one.id))
	check(said.contains(l.one.name.to_upper()) and said.contains("TIER") and said.contains("NOW"), "a resident: name, tier, what they do\n" + said)
	var r: Cars.Row = play.cars.add("overlook", 1, Vector3(-200, 4.2, 20), 0.0)
	said = "\n".join(t.about(r.id))
	check(said.contains("OVERLOOK") and said.contains("NET OURS"), "a car: model and whose it is\n" + said)
	check(t.about(0).size() == 1 and "\n".join(t.about(Players.id_of(1))).contains("HEAT"), "nobody, and a player")
	_key(KEY_F4)
	_key(KEY_F5)
	await _frames(2)
	check(t.world and not t.inspect, "F5 has the world")
	var was := Clock.game_s
	_key(KEY_RIGHT)
	await _frames(2)
	check(absf(Clock.game_s - was - 3600.0) < 60.0, "an hour on")
	var kind: String = play.weather.kind
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	await _frames(2)
	check(play.weather.kind != kind, "other weather: %s" % play.weather.kind)
	_key(KEY_F5)
	for i in 3:
		_key(KEY_F6)
	check(play.hud.small.sheet.heat == Heat.now and play.hud.big.sheet.heat_kind == "money", "F6 lays the third kind over the maps")
	Events.post(&"money_changed", [1, &"cash", 50, &"test"])
	await _frames(3)
	check(Heat.now.cells.has("money"), "and money that changed hands is on it")
	_key(KEY_F6)
	_key(KEY_F6)
	check(play.hud.small.sheet.heat == null, "and off again")
	check(t.report() == "NOTHING IS BEING RECORDED", "F8 without a recording says so")
	Game.to_menu()
	await _frames(3)


func _telemetry() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "/tel")
	for f in DirAccess.get_files_at(DIR + "/tel"):
		DirAccess.remove_absolute(DIR + "/tel/" + f)
	check(not bool(Settings.value("game/telemetry")), "off unless somebody turns it on")
	Game.to_play("waterfront")
	await _until(func() -> bool: return _up(), 10.0)
	play = get_tree().current_scene
	check(play.telemetry == null, "and then there is none")
	var t := Telemetry.new()
	play.add_child(t)
	t.setup(play, DIR + "/tel")
	await _frames(20)
	play.hud.big.open(Vector2.ZERO)
	await _frames(40)
	play.hud.big.shut()
	await _frames(40)
	Game.to_menu()
	await _frames(3)
	var what: Array = []
	for line in FileAccess.get_file_as_string(t_path()).split("\n", false):
		var d: Dictionary = JSON.parse_string(line)
		what.append(d.what)
		if d.what == "menu":
			check(d.which == "map" and d.quick, "a map shut at once counts as that")
	check(what[0] == "start" and what.has("menu") and what[-1] == "quit", "start, the menu, quit: %s" % [what])


func t_path() -> String:
	return DIR + "/tel/" + DirAccess.get_files_at(DIR + "/tel")[0]


# ---------------------------------------------------------------------------------------------------------------- tools
func _file(name_: String) -> String:
	return ProjectSettings.globalize_path(DIR + "/" + name_)


func _start(scene: String, args: Array, fixed: bool = true) -> int:
	var all: Array = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", _file(String(args[2] if args.size() > 2 else args[0]).get_file() + ".log")]
	return OS.create_process(OS.get_executable_path(), all + (["--fixed-fps", "60"] if fixed else []) + [scene, "--"] + args)


func _bot(name_: String, args: Array) -> Dictionary:
	DirAccess.remove_absolute(DIR + "/%s.json" % name_)
	var pid := _start("res://tools/bots/run.tscn", args)
	await _until(func() -> bool: return not OS.is_process_running(pid), 500.0)
	var r: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/%s.json" % name_)) if FileAccess.file_exists(DIR + "/%s.json" % name_) else null
	return r if r is Dictionary else {}


func _again(name_: String, least: float) -> void:
	var out := _file(name_ + "_again.json")
	DirAccess.remove_absolute(out)
	var pid := _start("res://tools/bots/replay.tscn", [_file(name_ + ".replay"), out])
	await _until(func() -> bool: return not OS.is_process_running(pid), 500.0)
	var r: Variant = JSON.parse_string(FileAccess.get_file_as_string(out)) if FileAccess.file_exists(out) else {}
	check(not r.is_empty() and r.splits.is_empty() and r.errors.is_empty() and int(r.pulls) == 0 and float(r.s) >= least,
		"played back it is the same world to the end: %s, %.0f s %s" % [r.get("verdict", "it broke off"), r.get("s", 0.0), r.get("splits", []).slice(0, 2)])


func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	get_viewport().push_input(e)


func _up() -> bool:
	return get_tree().current_scene != null and get_tree().current_scene.name == "Play"


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
