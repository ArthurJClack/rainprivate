extends Node
## Pictures of what stands about and what happens to it: godot --path . res://tools/shots/props.tscn -- [names]

const Cmd := preload("res://src/actors/cmd.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const AT := Vector3(49.6, 13.4, 118.0)


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 30
	Game.to_play("waterfront")
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.town.set_busy(0.0)
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd:
		cmd.yaw = play.controls.yaw
		cmd.pitch = play.controls.pitch
		return cmd
	var me = play.players.mine()
	var want := OS.get_cmdline_user_args()
	for s: String in ["props_street", "props_shelter", "props_heap", "props_carry", "props_crash", "props_after"]:
		if not want.is_empty() and not want.has(s):
			continue
		get_viewport().disable_3d = true
		var find := {"props_street": "newsbox", "props_shelter": "shelter", "props_heap": "crate", "props_carry": "crate", "props_crash": "hydrant", "props_after": "hydrant"}
		var i := 0
		for n in play.props.list.size():
			if play.props.list[n][0] == find[s] and play.props.home[n].origin.distance_to(AT) < play.props.home[i].origin.distance_to(AT) or play.props.list[i][0] != find[s]:
				i = n
		var at: Vector3 = play.props.home[i].origin
		me.put(at + Vector3(0.0 if s != "props_carry" else 0.0, 0.2, 4.0 if s != "props_carry" else 1.1))
		play.controls.yaw = 0.3
		play.controls.pitch = -0.12
		var t0 := Time.get_ticks_msec()
		await get_tree().create_timer(1.0).timeout
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		if s == "props_carry":
			play.controls.yaw = 0.0
			me.yaw = 0.0
			cmd.buttons = Cmd.B.USE
			await get_tree().create_timer(0.2).timeout
			cmd.buttons = 0
			await get_tree().create_timer(1.0).timeout
			play.controls.yaw = 2.3
		if s in ["props_crash", "props_after"]:
			var side := signf(50.0 - at.x)
			me.put(at + Vector3(side * 4.5, 0.2, 5.0))
			play.controls.yaw = side * 0.75
			var r = play.cars.add("overlook", 1, at + Vector3(0, 0.3, 14.0), 0.0)
			while r.car == null:
				await get_tree().physics_frame
			await get_tree().create_timer(0.3).timeout
			r.car.wake()
			r.car.linear_velocity = Vector3(0, 0, -17)
			for n in (48 if s == "props_crash" else 130):
				await get_tree().physics_frame
		get_viewport().disable_3d = false
		for n in 12 if s != "props_crash" else 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		print("shot %s, %d draws, %d live, %d moved, holds %d" % [s, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), play.props.live.size(), play.props.moved.size(), me.holds])
	Game.close_world()
	get_tree().quit()
