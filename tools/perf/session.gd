extends Node
## The game as somebody really plays it: whole city, traffic, people, their own settings. Every few seconds the frame rate, what the
## main thread and the graphics card needed, memory and whether sound comes out; then the same with one thing at a time taken away.
##   godot --path . res://tools/perf/session.tscn -- [minutes=4] [at=downtown] [plain|sync] [res=1080p] [edges=4x] [corners=off]     (as big as the screen, no vsync)
## plain = nothing taken away. sync = every way to wait for the screen, one after the other, twice. For the functions behind it: listen.gd.

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cost := preload("res://src/core/cost.gd")
const Days := preload("res://src/pop/days.gd")
const STOPS := {"start": Vector3.INF, "downtown": Vector3(281, 30.2, -96), "houses": Vector3(909, 34.3, 60), "northgate": Vector3(182, 11.4, -2700)}
const EVERY := 5.0                 # s between two lines
var _view: RID
var _spent := [0, 0]               # us between the first and the last node of a frame, of its physics steps

class Edge extends Node:
	var sum: Array
	var last := false
	static var at := [0, 0]

	func _init(p_sum: Array, p_last: bool) -> void:
		sum = p_sum
		last = p_last
		process_priority = 1 << 20 if last else -(1 << 20)
		process_physics_priority = process_priority

	func _process(_dt: float) -> void:
		_mark(0)

	func _physics_process(_dt: float) -> void:
		_mark(1)

	func _mark(k: int) -> void:
		if last:
			sum[k] += Time.get_ticks_usec() - int(at[k])
		else:
			at[k] = Time.get_ticks_usec()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	var minutes := 4.0
	var only := ""
	add_child(Edge.new(_spent, false))
	add_child(Edge.new(_spent, true))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("minutes="):
			minutes = float(a.trim_prefix("minutes="))
		if a.begins_with("at="):
			only = a.trim_prefix("at=")
		if a.begins_with("res="):
			Settings.put("video/resolution", a.trim_prefix("res="))
		if a == "corners=off":
			Settings.put("video/corners", false)
		if a.begins_with("edges="):
			Settings.put("video/edges", a.trim_prefix("edges="))
	Settings.put("video/ps2_filter", true)
	Settings.put("video/fullscreen", true)
	print("audio: driver %s, device %s, all %s, %d Hz, latency %.3f" % [AudioServer.get_driver_name(), AudioServer.output_device, AudioServer.get_output_device_list(), roundi(AudioServer.get_mix_rate()), AudioServer.get_output_latency()])
	print("picture: %s, %s, sbr_native %s" % [RenderingServer.get_video_adapter_name(), get_window().size, ClassDB.class_exists(&"SbrNative")])
	var t0 := Time.get_ticks_msec()
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	Settings.put("video/vsync", false)
	_view = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_view, true)
	print("in the city after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var play := get_tree().current_scene
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var me: Body = play.players.mine()
	for s: String in STOPS:
		if only != "" and s != only:
			continue
		if STOPS[s] != Vector3.INF:
			me.put(STOPS[s])
		var end := Time.get_ticks_msec() + minutes * 60_000.0 / (STOPS.size() if only == "" else 1)
		while Time.get_ticks_msec() < end:
			await _line(play, cmd, s, EVERY)
		if OS.get_cmdline_user_args().has("sync"):
			await _syncs(play, cmd)
		elif not OS.get_cmdline_user_args().has("plain"):
			await _without(play, cmd, s)
	Game.close_world()
	Game.quit()


func _line(play: Node, cmd: Cmd, name_: String, seconds: float) -> void:
	var ms := PackedFloat32Array()
	var gpu := 0.0
	var cpu := 0.0
	var loud := -200.0
	var steps := Engine.get_physics_frames()
	var ticks := Clock.tick_count
	_spent.fill(0)
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < seconds * 1e6:
		cmd.yaw += 0.4 * (ms[-1] / 1000.0 if ms.size() > 0 else 0.0)
		cmd.aim_yaw = cmd.yaw
		play.controls.yaw = cmd.yaw
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(_view)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(_view) + RenderingServer.get_frame_setup_time_cpu()
		loud = maxf(loud, AudioServer.get_bus_peak_volume_left_db(0, 0))
	var n := ms.size()
	ms.sort()
	var list: Array = Cost.systems()
	list.sort_custom(func(a: StringName, b: StringName) -> bool: return Cost.avg(a) > Cost.avg(b))
	print("%s: %.0f fps, median %.1f ms, p99 %.1f, worst %.1f | card %.1f, drawing on the cpu %.1f, process %.1f, physics %.1f | %.2f M tris, %d draws | %d MB, video %d MB, %d objects, %d nodes, %d orphans | sound %.0f dB" % [name_, n / seconds, ms[n / 2], ms[mini(n * 99 / 100, n - 1)], ms[-1], gpu / n, cpu / n,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		OS.get_static_memory_usage() / 1048576, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), loud])
	print("    all _process %.1f ms a frame, all _physics_process %.1f in %.1f steps, %.1f ticks, %.1f in no script at all" % [_spent[0] / 1000.0 / n, _spent[1] / 1000.0 / n, float(Engine.get_physics_frames() - steps) / n, float(Clock.tick_count - ticks) / n, (last - start - _spent[0] - _spent[1]) / 1000.0 / n])
	print("    " + ", ".join(list.slice(0, 12).map(func(s: StringName) -> String: return "%s %.2f" % [s, Cost.avg(s)])))


## What each thing alone costs here: taken away for a few seconds.
func _without(play: Node, cmd: Cmd, name_: String) -> void:
	for k: String in ["undergrowth", "things", "people"]:
		var o: Object = play.get(k)
		if o is Node3D:
			(o as Node3D).visible = false
			await _line(play, cmd, "%s without %s" % [name_, k], 3.0)
			(o as Node3D).visible = true
	var suns: Array = play.find_children("*", "DirectionalLight3D", true, false).filter(func(l: DirectionalLight3D) -> bool: return l.shadow_enabled)
	for l: DirectionalLight3D in suns:
		l.shadow_enabled = false
	await _line(play, cmd, "%s without shadows" % name_, 3.0)
	for l: DirectionalLight3D in suns:
		l.shadow_enabled = true
	Settings.put("video/ps2_filter", false)
	await _line(play, cmd, "%s without the filter" % name_, 3.0)
	Settings.put("video/ps2_filter", true)
	get_viewport().disable_3d = true
	await _line(play, cmd, "%s without any 3D" % name_, 3.0)
	get_viewport().disable_3d = false


func _syncs(play: Node, cmd: Cmd) -> void:
	var hz := DisplayServer.screen_get_refresh_rate()
	print("the screen: %.1f Hz" % hz)
	for turn in 2:
		for mode: Window.Mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN, Window.MODE_WINDOWED]:
			get_window().mode = mode
			for way: Array in [["off", DisplayServer.VSYNC_DISABLED, 0], ["on", DisplayServer.VSYNC_ENABLED, 0], ["adaptive", DisplayServer.VSYNC_ADAPTIVE, 0], ["off, capped", DisplayServer.VSYNC_DISABLED, floori(hz)], ["on, capped at 60", DisplayServer.VSYNC_ENABLED, 60]]:
				DisplayServer.window_set_vsync_mode(way[1])
				Engine.max_fps = way[2]
				await get_tree().create_timer(1.0).timeout
				await _line(play, cmd, "%s, vsync %s (is %d)" % [["window", "", "", "full screen", "exclusive"][mode], way[0], DisplayServer.window_get_vsync_mode()], 4.0)
	Engine.max_fps = 0
