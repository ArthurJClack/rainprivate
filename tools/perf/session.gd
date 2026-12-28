extends Node
## The game as somebody really plays it: whole city, traffic, people, their own settings. Every few seconds the frame rate, what the
## main thread and the graphics card needed, memory and whether sound comes out; then the same with one thing at a time taken away.
##   godot --path . res://tools/perf/session.tscn -- [minutes=4]            (as big as the screen, no vsync)

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cost := preload("res://src/core/cost.gd")
const Days := preload("res://src/pop/days.gd")
const STOPS := {"start": Vector3.INF, "downtown": Vector3(281, 30.2, -96), "houses": Vector3(909, 34.3, 60), "northgate": Vector3(182, 11.4, -2700)}
const EVERY := 5.0                 # s between two lines
var _view: RID


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	var minutes := 4.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("minutes="):
			minutes = float(a.trim_prefix("minutes="))
	Settings.put("video/ps2_filter", true)
	Settings.put("video/fullscreen", true)
	print("audio: driver %s, device %s, all %s, %d Hz, latency %.3f" % [AudioServer.get_driver_name(), AudioServer.output_device, AudioServer.get_output_device_list(), roundi(AudioServer.get_mix_rate()), AudioServer.get_output_latency()])
	print("picture: %s, %s, sbr_native %s" % [RenderingServer.get_video_adapter_name(), get_window().size, ClassDB.class_exists(&"SbrNative")])
	var t0 := Time.get_ticks_msec()
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_view = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_view, true)
	print("in the city after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var play := get_tree().current_scene
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var me: Body = play.players.mine()
	for s: String in STOPS:
		if STOPS[s] != Vector3.INF:
			me.put(STOPS[s])
		var end := Time.get_ticks_msec() + minutes * 60_000.0 / STOPS.size()
		while Time.get_ticks_msec() < end:
			await _line(play, cmd, s, EVERY)
		await _without(play, cmd, s)
	Game.close_world()
	Game.quit()


func _line(play: Node, cmd: Cmd, name_: String, seconds: float) -> void:
	var ms := PackedFloat32Array()
	var gpu := 0.0
	var cpu := 0.0
	var loud := -200.0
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
