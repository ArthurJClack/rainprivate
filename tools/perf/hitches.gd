extends Node
## Which system makes single frames long while one goes through the city. No graphics card needed:
##   godot --headless --path . res://tools/perf/hitches.tscn -- [secs=60] [speed=20] [cap=60]
## For each system the middle, the 99th percentile and the worst frame in ms, then the longest frames with whatever took more than it usually does.

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Cost := preload("res://src/core/cost.gd")
const FROM := Vector3(281, 30.2, -96)      # north along 3rd Avenue and back


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	var secs := 60.0
	var speed := 20.0
	Engine.max_fps = 60
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("secs="):
			secs = float(a.trim_prefix("secs="))
		if a.begins_with("speed="):
			speed = float(a.trim_prefix("speed="))
		if a.begins_with("cap="):
			Engine.max_fps = int(a.trim_prefix("cap="))
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 12.5 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	var me: Body = play.players.mine()
	me.put(FROM)
	await get_tree().create_timer(25.0).timeout
	var rows := {}                          # system -> ms of every frame
	var frames: Array[Dictionary] = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	while last - t0 < secs * 1e6:
		var gone := (last - t0) / 1e6 * speed
		var along := pingpong(gone, 600.0)
		var at := FROM + Vector3(0, 0, -along)
		var here: Vector3 = me.position                    # stays on the street, up and down the hill
		var hit := me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(here + Vector3.UP * 2.0, here + Vector3.DOWN * 12.0, 1))
		at.y = me.at().y + (float((hit.position as Vector3).y) - here.y + 0.1 if not hit.is_empty() else 0.0)
		me.put(at)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var f := {}
		for x: StringName in Cost.systems():
			f[x] = Cost.last(x)
			if not rows.has(x):
				rows[x] = []
			(rows[x] as Array).append(Cost.last(x))
		frames.append({"ms": (now - last) / 1000.0, "s": (now - t0) / 1e6, "of": f})
		last = now
	var mid := {}
	var list: Array = []
	for x: StringName in rows:
		var ms: Array = rows[x]
		ms.sort()
		mid[x] = ms[ms.size() / 2]
		list.append([x, ms[ms.size() / 2], ms[ms.size() * 99 / 100], ms[-1]])
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) - float(a[1]) > float(b[2]) - float(b[1]))
	print("%d frames in %.0f s\n  %-20s %7s %7s %7s" % [frames.size(), secs, "system", "middle", "p99", "worst"])
	for r: Array in list.slice(0, 25):
		print("  %-20s %7.2f %7.2f %7.2f" % r)
	frames.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.ms) > float(b.ms))
	for f: Dictionary in frames.slice(0, 25):
		var of: Dictionary = f.of
		var more := of.keys()
		more.sort_custom(func(a: StringName, b: StringName) -> bool: return float(of[a]) - float(mid[a]) > float(of[b]) - float(mid[b]))
		print("  %6.1f ms at %5.1f s: %s" % [f.ms, f.s, ", ".join(more.slice(0, 5).map(func(x: StringName) -> String: return "%s +%.1f" % [x, of[x] - mid[x]]))])
	Game.close_world()
	Game.quit()
