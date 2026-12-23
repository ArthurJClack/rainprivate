extends "res://tools/tests/test_base.gd"
## Two players on the real waterfront, in two processes, 150 ms apart with 2% loss. The guest sprints, vaults the quay
## railing, falls in the water and swims, on its own word at once; the host plays the same buttons back, far from where it
## is itself. Both have to agree on where the guest is, and neither may see the other jump.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const OUT := "user://tests/players.json"

var _n := 0
var _going := false


func _ready() -> void:
	(_host if OS.get_cmdline_user_args().is_empty() else _guest).call_deferred()


func _host() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	await _until(func() -> bool: return _scene() == "Play", 5.0)
	var play := get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd:
		var c := Cmd.new()             # walks in circles, so there is something to see
		_n += 1
		c.move = Vector2(0, 1)
		c.yaw = _n * 0.02
		return c
	check(Game.host() == OK, "the district can be hosted")
	# The guest starts where the host says players start; the host is 330 m away from there.
	var me: Body = play.players.mine()
	me.put(Vector3(-226, 3.9, 450))
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/players_test.tscn", "--", "guest"])
	await _until(func() -> bool: return play.players.bodies.has(2), 20.0)
	check(play.players.bodies.has(2), "the guest has a body here")
	if not play.players.bodies.has(2):
		OS.kill(pid)
		done("PLAYERS")
		return
	var b: Body = play.players.bodies[2]
	check(b.at().distance_to(Vector3(-226, 3.9, 118)) < 4.0, "at the start, not at the host")
	var modes: Dictionary = {}
	var fall := false
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 40_000:
		await get_tree().physics_frame
		modes[b.mode] = true
		fall = fall or b.at().y < -12.0
	check(modes.has(Body.Mode.CLIMB) and modes.has(Body.Mode.SWIM), "the host sees it vault and swim, with ground it streams for nobody else")
	check(not fall, "it never fell through the world")
	await get_tree().create_timer(0.3).timeout
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	if d is Dictionary:
		var there := Vector3(d.x, d.y, d.z)
		note("guest: %s" % JSON.stringify(d))
		check(b.at().distance_to(there) < 0.05, "both agree where the guest ended up (%.3f m apart)" % b.at().distance_to(there))
		check(int(d.steps) > 500, "the guest moved the moment it pressed something (%d steps)" % int(d.steps))
		check(int(d.corrections) <= 3 and float(d.worst) < 0.2, "and was right almost every time (%d corrections, worst %.2f m)" % [int(d.corrections), float(d.worst)])
		check(float(d.rtt) > 0.14, "with the lag on (%.0f ms)" % (float(d.rtt) * 1000.0))
		check(float(d.pushed) > 0.5 and float(d.after_push) < 0.05, "when the host moves the guest, the guest ends up there too (%.2f m, then %.3f)" % [float(d.pushed), float(d.after_push)])
		check(int(d.others) == 1, "the guest draws the host")
	else:
		check(false, "the guest reports back")
	await _until(func() -> bool: return not OS.is_process_running(pid), 8.0)
	if OS.is_process_running(pid):
		OS.kill(pid)
	Game.to_menu()
	await get_tree().process_frame
	done("PLAYERS")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	var play := get_tree().current_scene
	var players: Players = play.players
	var me := players.mine()
	var steps := [0]
	players.read_input = func() -> Cmd:
		var c := Cmd.new()
		c.yaw = PI * 0.5               # west, to the water
		if not _going:
			return c
		steps[0] = int(steps[0]) + 1
		var n: int = steps[0]
		if n < 240:                    # clear of the ferry pier first
			c.yaw = 0.0
			c.move = Vector2(0, 1)
			c.buttons = Cmd.B.SPRINT
		elif n < 420:
			c.move = Vector2(0, 1)
			c.buttons = Cmd.B.SPRINT | (Cmd.B.JUMP if n % 12 == 0 else 0)
		elif n < 560:
			c.move = Vector2(-0.6, 0.6)
			c.stance = 1 if n > 480 else 0
		return c
	await _until(func() -> bool: return Streamer.running() and players._stands(me) and Net.clock.synced, 15.0)
	await get_tree().create_timer(1.0).timeout
	players.corrections = 0
	players.worst = 0.0
	_going = true
	await _until(func() -> bool: return int(steps[0]) > 640, 20.0)
	await get_tree().create_timer(0.5).timeout
	var out := {"steps": steps[0], "corrections": players.corrections, "worst": players.worst, "rtt": Net.clock.rtt, "others": play.people.crowd.everyone.keys().filter(func(id: int) -> bool: return not Players.is_city(id)).size() - 1}
	# A wrong guess on purpose: put ourselves somewhere else and see the host pull us back.
	var was := me.at()
	me.put(was + Vector3(0.8, 0, 0))
	out.pushed = me.at().distance_to(was)
	await get_tree().create_timer(1.0).timeout
	out.after_push = Vector2(me.at().x - was.x, me.at().z - was.z).length()
	out.merge({"x": me.at().x, "y": me.at().y, "z": me.at().z})
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(1.5).timeout
	get_tree().quit()


func _scene() -> String:
	var s := get_tree().current_scene
	return String(s.name) if s != null else ""


func _until(what: Callable, seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t0 < seconds * 1000.0:
		await get_tree().process_frame
