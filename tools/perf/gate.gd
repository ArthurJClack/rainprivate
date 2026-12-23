extends "res://tools/tests/test_base.gd"
## The performance gate: the same flight over Skerrow and the same drive down the 10 km test road every time.
##
##   godot --path . res://tools/perf/gate.tscn                  2 km of the road (about 1.5 minutes)
##   ... -- full                                                all 10 km: the Phase 0 gate
##   ... -- baseline                                            remember this run as what later ones have to match
##
## It writes build/perf/<run>.json and compares with the baseline of this machine (kept in user://perf). With a graphics
## card it wants 60 fps. Headless or on a software renderer it can only judge the game's own work, and says so.

const Origin := preload("res://src/world/origin.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Baker := preload("res://src/bake/baker.gd")
const Cost := preload("res://src/core/cost.gd")
const Car := preload("res://src/vehicles/proving_car.gd")
const Driver := preload("res://src/vehicles/road_driver.gd")
const Cells := preload("res://src/world/cells.gd")
const Fly := preload("res://src/view/fly.gd")
const HITCH := 33.0
const FRAME := 1000.0 / 60.0

var gpu := false
var _ms := PackedFloat32Array()
var _draws := PackedFloat32Array()
var _mem := 0.0
var _vram := 0.0
var _last := 0
var _sys: Dictionary = {}          # system -> Array of ms


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var full := args.has("full")
	var card := RenderingServer.get_video_adapter_name()
	gpu = DisplayServer.get_name() != "headless" and card != "" and not card.to_lower().contains("llvmpipe") and not card.to_lower().contains("software")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0 if gpu else 60
	var machine := "%s, %s" % [OS.get_processor_name(), card if gpu else "no graphics card"]
	note(machine)
	for map: String in ["skerrow", "proving"]:
		if not Baker.up_to_date(map):
			var baker := Baker.new()
			var t := Thread.new()
			t.start(baker.run.bind(map))
			while t.is_alive():
				await get_tree().process_frame
			check(int(t.wait_to_finish()) == OK, "%s bakes" % map)
	var out := {"machine": machine, "gpu": gpu, "full": full, "fly": await _fly(), "drive": await _drive(10_000.0 if full else 2000.0)}
	_judge(out, full)
	DirAccess.make_dir_recursive_absolute("res://build/perf")
	_write("res://build/perf/%s.json" % ("full" if full else "short"), out)
	_compare(out, args.has("baseline"))
	done("GATE")


# ------------------------------------------------------------------------------------------------------------- runs
func _fly() -> Dictionary:
	Game.map = "skerrow"
	var fly: Fly = (load(Game.FLY) as PackedScene).instantiate()
	add_child(fly)
	await _settle()
	_start()
	var t := 0.0
	while t < 20.0:
		var a := t / 20.0 * TAU
		fly.look_from(Vector3(700.0 * cos(a), 70.0 + 40.0 * sin(a * 3.0), 100.0 + 420.0 * sin(a)), -a + 0.4, -0.2)
		t += await _frame()
	var r := _stop()
	fly.queue_free()
	await get_tree().process_frame
	return r


func _drive(meters: float) -> Dictionary:
	Game.map = "proving"
	var fly: Fly = (load(Game.FLY) as PackedScene).instantiate()
	add_child(fly)
	var world: Origin = fly.world
	var graph := Baker.source_of("proving").graph
	var main: Array = []
	for i in graph.edges.size():
		if graph.edges[i].cls == "main":
			main.append(i)
	var way := graph.route(int((graph.edges[main[0]].lanes as Array)[0]), int((graph.edges[main[main.size() - 1]].lanes as Array)[0]))
	var driver := Driver.new(graph, way, 45.0)
	var from := maxf((driver.length - meters) * 0.5, 0.0) if meters < driver.length else 0.0
	driver.s = from
	var p := driver.point(from)
	fly.look_from(p + Vector3(0, 4, 0), 0.0, 0.0)
	await get_tree().physics_frame
	await _settle()
	var ahead := driver.point(from + 5.0)
	var car := Car.new()
	world.add_child(car)
	car.position = world.from_world(p.x, p.y + 0.6, p.z)
	car.look_at(world.from_world(ahead.x, p.y + 0.6, ahead.z))
	car.reset_physics_interpolation()
	fly.set_process(false)
	_start()
	var t := 0.0
	var worst_off := 0.0
	var cells: Dictionary = {}
	var on := {"tick": func() -> void: driver.drive(car, world)}
	get_tree().physics_frame.connect(on.tick)
	while driver.s - from < meters and not driver.done and t < 60.0 + meters / 12.0:
		t += await _frame()
		var x := car.get_global_transform_interpolated()
		var back := x.basis.z
		back.y = 0.0
		fly.cam.global_position = x.origin + back.normalized() * 7.0 + Vector3.UP * 2.6
		fly.cam.look_at(x.origin + Vector3.UP)
		var w := world.to_world(car.position)
		var v := car.linear_velocity
		Streamer.set_viewer(1, w[0], w[2], v.x, v.z)
		cells[Cells.at(w[0], w[2])] = true
		worst_off = maxf(worst_off, driver.off)
		if w[1] < -20.0 or driver.off > 25.0:
			break
	get_tree().physics_frame.disconnect(on.tick)
	var r := _stop()
	var gone := driver.s - from
	r.meters = gone
	r.cells = cells.size()
	r.off = worst_off
	note("drove %.0f m in %.0f s (%.0f km/h) through %d cells, never more than %.1f m off the lane" % [gone, t, gone / t * 3.6, cells.size(), worst_off])
	check(gone >= minf(meters, driver.length) - 40.0, "the car gets there (%.0f of %.0f m)" % [gone, meters])
	check(worst_off < 3.5, "and stays on the road (%.1f m off)" % worst_off)
	fly.queue_free()
	await get_tree().process_frame
	return r


func _settle() -> void:
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or Time.get_ticks_msec() - t0 < 500) and Time.get_ticks_msec() - t0 < 40_000:
		await get_tree().process_frame


# ------------------------------------------------------------------------------------------------------- measuring
func _start() -> void:
	Cost.reset()
	_ms.clear()
	_draws.clear()
	_mem = 0.0
	_vram = 0.0
	_sys = {}
	_last = Time.get_ticks_usec()


## One frame. Returns its length in s.
func _frame() -> float:
	await get_tree().process_frame
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	_ms.append(ms)
	_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_mem = maxf(_mem, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	_vram = maxf(_vram, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	for s: StringName in Cost.systems():
		_note_ms(s, Cost.last(s))
	_note_ms(&"physics", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	return ms / 1000.0


func _note_ms(system: StringName, ms: float) -> void:
	if not _sys.has(system):
		_sys[system] = []
	(_sys[system] as Array).append(ms)


func _stop() -> Dictionary:
	var ms := _ms
	check(ms.size() > 100, "the run was measured (%d frames)" % ms.size())
	var over := 0
	for v: float in ms:
		over += int(v > HITCH)
	var out := {"frames": ms.size(), "p50": _rank(ms, 0.5), "p95": _rank(ms, 0.95), "p99": _rank(ms, 0.99), "worst": _rank(ms, 1.0), "hitches": over,
		"draws": _rank(_draws, 0.95), "mem_mb": _mem, "vram_mb": _vram, "systems": {}}
	for s: StringName in _sys:
		out.systems[String(s)] = [_rank(_sys[s], 0.5), _rank(_sys[s], 0.95), _rank(_sys[s], 0.99)]
	return out


static func _rank(v: Array, share: float) -> float:
	if v.is_empty():
		return 0.0
	var s := v.duplicate()
	s.sort()
	return snappedf(s[int((s.size() - 1) * share)], 0.001)


# --------------------------------------------------------------------------------------------------------- judging
func _judge(out: Dictionary, full: bool) -> void:
	for run: String in ["fly", "drive"]:
		var r: Dictionary = out[run]
		note("%s: frame p50 %.2f, p95 %.2f, p99 %.2f, worst %.1f ms; %d hitches; %.0f draws; %.0f MB, video %.0f MB" % [
			run, r.p50, r.p95, r.p99, r.worst, r.hitches, r.draws, r.mem_mb, r.vram_mb])
		for s: String in r.systems:
			note("  %-10s p50 %.2f  p95 %.2f  p99 %.2f ms" % [s, r.systems[s][0], r.systems[s][1], r.systems[s][2]])
		if DisplayServer.get_name() == "headless" or gpu:
			check(int(r.hitches) == 0, "%s: no frame over 33 ms (%d, worst %.1f)" % [run, r.hitches, r.worst])
		if gpu:
			check(float(r.vram_mb) < (3000.0 if String(Settings.value("video/textures")) == "high" else 1500.0), "%s: video memory in budget (%.0f MB)" % [run, r.vram_mb])
			check(float(r.p95) <= FRAME, "%s: 60 fps (p95 %.2f ms)" % [run, r.p95])
	if not gpu:
		note("NO GRAPHICS CARD: frame rate and draws weren't judged, only the game's own work")
	if full:
		check(int(out.drive.cells) >= 80, "the road crosses at least 80 cells (%d)" % int(out.drive.cells))


## 5% worse than the baseline fails, with a floor so noise on tiny numbers doesn't. Without a card the machine is
## usually a shared one, so times get more room there.
func _compare(out: Dictionary, remember: bool) -> void:
	DirAccess.make_dir_recursive_absolute("user://perf")
	var path := "user://perf/%s_%s.json" % [String(out.machine).md5_text().left(8), "full" if out.full else "short"]
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if remember or not old is Dictionary:
		_write(path, out)
		note("this run is the baseline now")
		return
	var slack := 1.05 if gpu else 1.5
	for run: String in ["fly", "drive"]:
		var a: Dictionary = old[run]
		var b: Dictionary = out[run]
		_no_worse(run + " draws", a.draws, b.draws, 1.05, 5.0)
		_no_worse(run + " memory", a.mem_mb, b.mem_mb, 1.05, 4.0)
		if gpu:
			_no_worse(run + " p50", a.p50, b.p50, slack, 0.2)
			_no_worse(run + " p95", a.p95, b.p95, slack, 0.4)
		for s: String in b.systems:
			if (a.systems as Dictionary).has(s):
				_no_worse("%s %s p95" % [run, s], a.systems[s][1], b.systems[s][1], slack, 0.3)


func _no_worse(what: String, before: float, now: float, slack: float, floor_: float) -> void:
	check(now <= maxf(before * slack, before + floor_), "%s got worse: %.2f, was %.2f" % [what, now, before])


static func _write(path: String, d: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
