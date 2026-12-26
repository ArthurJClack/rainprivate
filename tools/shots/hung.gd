extends Node
## Things of one kind where the bake put them: godot --path . res://tools/shots/hung.tscn -- trade_sign engine_out [hour] -> build/shots/hung_*.png

const MOST := 6                    # of each


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Game.to_play("waterfront")
	var hour := 11.0
	var want: Array[String] = []
	for a: String in OS.get_cmdline_user_args():
		if a.is_valid_float():
			hour = float(a)
		else:
			want.append(a)
	Clock.game_s = hour * 3600.0
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	var me: Node = play.players.mine()
	var cam := Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	for kind in want:
		var seen: Dictionary = {}
		var all := 0
		for i: int in play.props.list.size():
			var id := String(play.props.list[i][0])
			if not id.begins_with(kind):
				continue
			all += 1
			if seen.has(id) or seen.size() >= MOST:
				continue
			seen[id] = true
			var home: Transform3D = play.props.home[i]
			var out := -home.basis.z
			var side := home.basis.x
			var from := home.origin + out * (3.6 if id.begins_with("trade_sign") else 1.9) + side * (3.4 if id.begins_with("trade_sign") else 1.6) + Vector3.UP * (1.7 if not id.begins_with("trade_sign") else -0.4)
			me.put(Vector3(home.origin.x + out.x * 5.5, home.origin.y + (0.3 if not id.begins_with("trade_sign") else -3.1), home.origin.z + out.z * 5.5) - side * 2.5)
			for k in 150:
				var at: Vector3 = play.world.from_world(from.x, from.y, from.z)
				var to: Vector3 = play.world.from_world(home.origin.x + out.x * 0.5, home.origin.y + 0.6, home.origin.z + out.z * 0.5)
				cam.look_at_from_position(at, to)
				cam.make_current()
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/shots/hung_%s.png" % id)
		print("%s: %d of them, %s" % [kind, all, seen.keys()])
	get_tree().quit()
