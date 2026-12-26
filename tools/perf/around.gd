extends Node
## What the rules and the view cost the main thread while one stands in a place in the city, in ms a frame by system. No graphics card
## needed:  godot --headless --path . res://tools/perf/around.tscn -- [place ...] [secs=20]
## Compare two builds one after the other on a quiet machine: it says what a change costs where nobody looks at it.

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Cost := preload("res://src/core/cost.gd")
const PLACES := {"northgate": Vector3(182, 11.4, -2700), "downtown": Vector3(281, 30.2, -96), "hill": Vector3(909, 34.3, 60)}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 12.5 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	var secs := 20.0
	var want: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("secs="):
			secs = float(a.trim_prefix("secs="))
		else:
			want.append(a)
	for s: String in (want if not want.is_empty() else ["northgate"]):
		var me: Body = play.players.mine()
		me.put(PLACES[s])
		await get_tree().create_timer(2.0).timeout
		var t0 := Time.get_ticks_msec()
		while not Streamer.idle() and Time.get_ticks_msec() - t0 < 60_000:
			await get_tree().process_frame
		await get_tree().create_timer(8.0).timeout
		var sums := {}
		var n := 0
		t0 = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < secs * 1000.0:
			await get_tree().process_frame
			n += 1
			for x: StringName in Cost.systems():
				sums[x] = float(sums.get(x, 0.0)) + Cost.last(x)
			sums[&"= _process"] = float(sums.get(&"= _process", 0.0)) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			sums[&"= _physics_process"] = float(sums.get(&"= _physics_process", 0.0)) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		var keys := sums.keys()
		keys.sort_custom(func(a: StringName, b: StringName) -> bool: return sums[a] > sums[b])
		print("%s: %d frames, %d cars about, %d of them real, %d of those moving" % [s, n, play.cars.about.size(), play.cars.near_.size(), play.cars.near_.filter(func(r: Object) -> bool: return r.vel != Vector3.ZERO).size()])
		for x: StringName in keys:
			if float(sums[x]) / n >= 0.01:
				print("  %-20s %.3f" % [x, float(sums[x]) / n])
	Game.close_world()
	get_tree().quit()
