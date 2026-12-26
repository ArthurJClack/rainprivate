extends "res://tools/perf/places.gd"
## What the picture is made of, counted instead of timed, so it means the same on any machine: draw calls and triangles at every
## spot of places.gd, all round, and how many of them each part of the view adds.
##   godot --path . res://tools/perf/count.tscn [-- halloway] [parts] [things] [at=mill]
## things: every list of the street things around, its triangles and how many stand in it.


func _measure(play: Node, cmd: Cmd, yaw: float, name_: String, out: Dictionary) -> void:
	var only := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a.begins_with("at="))
	if not only.is_empty() and not "at=" + name_ in only:
		return
	RenderingServer.render_loop_enabled = false        # nobody looks yet
	await get_tree().create_timer(2.0).timeout
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	RenderingServer.render_loop_enabled = true
	var all := await _count(play, cmd, yaw)
	out[name_] = {"draws": roundi(all.x), "tris": roundi(all.y)}
	print("%s %s" % [name_, JSON.stringify(out[name_])])
	if OS.get_cmdline_user_args().has("things"):
		_things(play.things)
	if not OS.get_cmdline_user_args().has("parts"):
		return
	var rows: Array = []
	all = await _count(play, cmd, yaw, 2)
	for n: Node in play.get_children() + play.world.get_children():
		if not n is Node3D or n == play.world or not (n as Node3D).visible or n is Camera3D or not n.find_children("*", "VisualInstance3D", true, false).any(func(v: Node) -> bool: return (v as Node3D).is_visible_in_tree()) and not n is VisualInstance3D:
			continue
		var s: Script = n.get_script()
		(n as Node3D).visible = false
		var less := await _count(play, cmd, yaw, 2)
		(n as Node3D).visible = true
		rows.append([roundi(all.x - less.x), roundi(all.y - less.y), s.resource_path.get_file() if s != null else String(n.name)])
		print("    %-24s %5d %8d" % [rows[-1][2], rows[-1][0], rows[-1][1]])
	out[name_].parts = rows


func _things(things: Node) -> void:
	for k: Object in things.kinds:
		var lists: Array = k.many
		for n in lists.size():
			for mm: MultiMesh in lists[n]:
				if mm.visible_instance_count > 0:
					var node: GeometryInstance3D = things._node[mm]
					print("  %s level %d of look %d: %d x %d, shadow %s" % [k.id, n % 3, n / 3, mm.visible_instance_count, mm.mesh.surface_get_array_index_len(0) / 3, node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF])


func _exit_tree() -> void:
	RenderingServer.render_loop_enabled = true


## Draw calls and triangles, over so many ways to look.
func _count(play: Node, cmd: Cmd, yaw: float, ways: int = 4) -> Vector2:
	var sum := Vector2.ZERO
	for k in ways:
		cmd.yaw = yaw + TAU * k / ways
		cmd.aim_yaw = cmd.yaw
		play.controls.yaw = cmd.yaw
		for i in 2:
			await get_tree().process_frame
		sum += Vector2(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	return sum / ways
