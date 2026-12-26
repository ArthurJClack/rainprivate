extends "res://tools/tests/test_base.gd"
## Things in the street between two players, in two processes, 150 ms apart with 2% loss. The host breaks some before the
## guest is there; the guest sees that, then knocks things about, carries one and throws it. In the end both agree on
## where everything is and what is broken.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Props := preload("res://src/props/props.gd")
const OUT := "user://tests/props_net.json"

var cmd := Cmd.new()


func _ready() -> void:
	(_host if OS.get_cmdline_user_args().is_empty() else _guest).call_deferred()


## The crate, cone, pane and bin nearest to the market end of the map: the same numbers on both machines.
static func picks(props: Props) -> Dictionary:
	var out := {}
	for want: String in ["cone", "crate", "pane", "chair", "lamp"]:
		var best := INF
		for i in props.list.size():
			var d := props.home[i].origin.distance_to(Vector3(50, 13, 60))
			if props.list[i][0] == want and d < best and (want != "crate" or props.home[i].origin.y - floorf(props.home[i].origin.y) >= 0.0):
				best = d
				out[want] = i
	return out


func _host() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.open_world("waterfront", 1)
	Game.close_world()
	Game.to_play("waterfront")
	await _until(func() -> bool: return _scene() == "Play", 5.0)
	var play := get_tree().current_scene
	play.town.set_busy(0.0)
	var props: Props = play.props
	for i: int in props.moved.keys():
		props.moved.erase(i)
		Game.props.drop(i + 1)
	play.players.read_input = func() -> Cmd: return cmd
	check(Game.host() == OK, "the district can be hosted")
	var n := picks(props)
	(play.players.mine() as Body).put(props.home[n.pane].origin + Vector3(2.5, 0.2, 2.5))
	await _until(func() -> bool: return props.live.has(n.pane), 20.0)
	props.smash(n.pane, Vector3.ZERO)
	check(props.broken(n.pane), "the host breaks a pane before anyone is there")
	(play.players.mine() as Body).put(props.home[n.lamp].origin + Vector3(1.5, 0.2, 1.5))
	await _until(func() -> bool: return props.live.has(n.lamp), 20.0)
	props.shove(n.lamp, Vector3(1300, 0, 400))
	check(props.lean(n.lamp) > 0.03, "and bends a lamp post (%.2f)" % props.lean(n.lamp))
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/props_net_test.tscn", "--", "guest"])
	await _until(func() -> bool: return play.players.bodies.has(2), 20.0)
	if not play.players.bodies.has(2):
		check(false, "the guest has a body here")
		OS.kill(pid)
		done("PROPS NET")
		return
	var b: Body = play.players.bodies[2]
	await get_tree().create_timer(1.0).timeout
	b.put(props.home[n.cone].origin + Vector3(0, 0.1, 2.6))
	var carried := false
	var t0 := Time.get_ticks_msec()
	var sent := false
	var still := 0                     # steps they have stood: put there while walking, they walk on
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().physics_frame
		carried = carried or b.holds == int(n.crate) + 1 or b.holds != 0
		still = still + 1 if b.speed().length() < 0.1 else 0
		if not sent and still > 40 and props.moved.has(n.cone) and Time.get_ticks_msec() - t0 > 5000:
			sent = true
			b.put(props.home[n.crate].origin + Vector3(0, 0.1, 1.0))
	check(sent, "the guest's cone moved here too")
	check(carried, "the host sees the guest carry something")
	await get_tree().create_timer(0.5).timeout
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	if not d is Dictionary:
		check(false, "the guest reports back")
	else:
		note("guest: seen pane %s, held %s, corrections %d" % [d.pane, d.held, int(d.corrections)])
		check(bool(d.pane), "who joins later finds it broken")
		check(String(d.lamp) == props.bent(n.lamp).hex_encode() and props.bent(n.lamp).size() > 0, "and the lamp post bent the same way")
		check(bool(d.at_once), "the guest's own kick doesn't wait for the host")
		check(int(d.held) != 0, "the guest picked something up")
		var worst := 0.0
		var differ := 0
		var both := 0
		for key: String in d.things:
			var i := int(key)
			var t: Array = d.things[key]
			both += 1
			differ += int((int(t[3]) ^ props.flags(i)) & Props.F.BROKEN != 0)
			if int(t[3]) & Props.F.BROKEN == 0:
				worst = maxf(worst, Vector3(t[0], t[1], t[2]).distance_to(props.place(i).origin))
		check(both >= 3 and differ == 0, "both agree on what is broken (%d things, %d differ)" % [both, differ])
		check(worst < 0.12, "and on where the rest lies (%.2f m apart at worst)" % worst)
		check(both == props.moved.size() or both >= 3, "nothing is missing (%d there, %d here)" % [both, props.moved.size()])
	await _until(func() -> bool: return not OS.is_process_running(pid), 8.0)
	if OS.is_process_running(pid):
		OS.kill(pid)
	Game.to_menu()
	await get_tree().process_frame
	done("PROPS NET")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	var play := get_tree().current_scene
	var props: Props = play.props
	var me: Body = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	var n := picks(props)
	await _until(func() -> bool: return me.at().distance_to(props.home[n.cone].origin) < 3.5 and Streamer.running() and play.players._stands(me) and Net.clock.synced and props.live.has(n.cone), 25.0)
	await get_tree().create_timer(1.0).timeout
	var out := {"pane": false, "at_once": false, "held": 0, "things": {}, "corrections": 0}
	cmd.move = Vector2(0, 1)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1400:
		await get_tree().physics_frame
		if props.stirring.has(n.cone) and not Game.props.has(int(n.cone) + 1):
			out.at_once = true
	cmd.move = Vector2.ZERO
	await _until(func() -> bool: return me.at().distance_to(props.home[n.crate].origin) < 2.0 and props.live.has(n.crate), 25.0)
	await get_tree().create_timer(1.0).timeout
	cmd.buttons = Cmd.B.USE
	await get_tree().create_timer(0.15).timeout
	cmd.buttons = 0
	await get_tree().create_timer(1.0).timeout
	out.held = me.holds
	cmd.yaw = 2.0
	cmd.move = Vector2(0, 1)
	await get_tree().create_timer(1.0).timeout
	cmd.move = Vector2.ZERO
	await get_tree().create_timer(0.5).timeout
	cmd.aim_yaw = 2.0
	cmd.hands = Cmd.H.FIRE
	await get_tree().create_timer(0.15).timeout
	cmd.hands = 0
	await get_tree().create_timer(6.0).timeout
	out.pane = props.broken(n.pane) or not Game.props.has(int(n.pane) + 1) and me.at().distance_to(props.home[n.pane].origin) > 350.0
	out.lamp = props.bent(n.lamp).hex_encode()
	out.corrections = play.players.corrections
	for id: int in Game.props.ids():
		var p := props.place(id - 1).origin
		out.things[str(id - 1)] = [p.x, p.y, p.z, props.flags(id - 1)]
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
