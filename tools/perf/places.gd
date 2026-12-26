extends Node
## Frame rate where the models are: indoors and on a shop street, uncapped, once round on the spot at each.
##   godot --path . res://tools/perf/places.tscn         writes build/perf/places.json
##   ... -- halloway                                     among the houses and trees of the whole city instead

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Plan := preload("res://src/interiors/plan.gd")
## [name, kind of place, which one, from the front door along x and z; positive z = out on the street]
const PLACES := [["street", "grocer", 1, 0.0, 6.0], ["street2", "books", 0, 0.0, 7.0], ["grocer", "grocer", 1, 0.0, -1.2], ["books", "books", 0, 0.0, -1.2], ["bar", "bar", 0, 0.0, -1.2], ["home", "home", 3, 0.0, -1.2]]
const OUTSIDE := {"freeway": Vector3(1377, 13.6, -1500), "houses": Vector3(909, 34.3, 60), "northgate": Vector3(182, 11.4, -2700), "woods": Vector3(416.6, 39.2, 100), "mill": Vector3(-57, 5.4, -1010)}
var _blind := String(get_script().resource_path).ends_with("count.gd")
const TURN := 6.0                  # s for once around


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/perf")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var city := OS.get_cmdline_user_args().has("halloway")
	RenderingServer.render_loop_enabled = not _blind
	Game.to_play("halloway" if city else "waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.town.set_busy(0.0)
	play.weather.hold(14.0)
	play.controls.first_person = true
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var out := {}
	for name_: String in OUTSIDE if city else {}:
		me.put(OUTSIDE[name_])
		await _measure(play, cmd, 0.0, name_, out)
	for p: Array in [] if city else PLACES:
		var kind: Array = play.interiors.all.filter(func(r: Rooms.Room) -> bool: return Plan.kind_of(r.of.use, r.of.name) == p[1])
		if kind.is_empty():
			print("no %s among %d rooms" % [p[1], play.interiors.all.size()])
			continue
		var r: Rooms.Room = kind[int(p[2]) % kind.size()]
		var way := Basis(Vector3.UP, r.yaw)
		me.put(r.at + way.z * 3.0 + Vector3.UP * 0.3)
		for i in 400:
			await get_tree().process_frame
			if r.ready and i > 20:
				break
		me.put(r.spot([float(r.of.door) + float(p[3]), 0.1, p[4]]))
		await _measure(play, cmd, r.yaw, p[0], out)
	var f := FileAccess.open("res://build/perf/places.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	Game.close_world()
	get_tree().quit()


func _measure(play: Node, cmd: Cmd, yaw: float, name_: String, out: Dictionary) -> void:
	await get_tree().create_timer(1.0).timeout
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	var ms := PackedFloat32Array()
	var draws := 0.0
	var tris := 0.0
	var cpu := 0.0                     # ms the renderer needs before anything is drawn, also right where there is no graphics card
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < TURN * 1e6:
		cmd.yaw = yaw + TAU * (last - start) / (TURN * 1e6)
		play.controls.yaw = cmd.yaw
		cmd.aim_yaw = cmd.yaw
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu()
		tris += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var n := ms.size()
	ms.sort()
	out[name_] = {"fps": snappedf(n / TURN, 0.1), "median_ms": snappedf(ms[n / 2], 0.01), "p99_ms": snappedf(ms[mini(n * 99 / 100, n - 1)], 0.01), "cpu_ms": snappedf(cpu / n, 0.01), "draws": roundi(draws / n), "tris": roundi(tris / n), "vram_mb": roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)}
	print("%s %s" % [name_, JSON.stringify(out[name_])])
	print("    " + _heavy(play.things))


## The street things with the most triangles on the picture right now, without their shadows.
func _heavy(things: Node) -> String:
	var rows: Array = []
	for k: Object in things.kinds:
		var n := 0
		var sum := 0
		for list: Array in k.many:
			for mm: MultiMesh in list:
				n = maxi(n, mm.visible_instance_count)
				for s in mm.mesh.get_surface_count():
					var a: PackedInt32Array = mm.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
					sum += a.size() / 3 * mm.visible_instance_count
		rows.append([sum, k.id])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return ", ".join(rows.slice(0, 14).map(func(r: Array) -> String: return "%s %dk" % [r[1], roundi(r[0] / 1000.0)]))
