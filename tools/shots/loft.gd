extends Node
## Attics and third floors: build/shots/loft_*.png, a picture from the door of every room up there. Names after -- take just those:
##   godot --path . res://tools/shots/loft.tscn -- side@0 side@3 barn@0 full@0 [hour]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	var want := Array(OS.get_cmdline_user_args())
	var map := "halloway" if want.has("halloway") else "waterfront"
	Game.to_play(map)
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 20.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	want = want.filter(func(x: String) -> bool: return x.contains("@"))
	if want.is_empty():
		want = ["side@0", "side@1", "barn@0", "full@0"]
	for s: String in want:
		var form := s.get_slice("@", 0)
		var list: Array = play.interiors.all.filter(func(r: Rooms.Room) -> bool: return r.of.has("loft") and r.of.loft.form == form)
		if list.size() <= int(s.get_slice("@", 1)):
			print("only %d of %s" % [list.size(), form])
			continue
		var r: Rooms.Room = list[int(s.get_slice("@", 1))]
		Clock.game_s = 9.0 * Days.DAY + 20.0 * Days.H
		me.put(r.spot([float(r.of.door), 1.4]) + Vector3.UP * 0.3)
		for i in 900:
			await get_tree().process_frame
			if r.ready and i > 20:
				break
		var part: Dictionary = r.row.more[-1]
		var end: Array = r.row.ways[part.name][-1]
		me.put(r.spot([end[0], float(end[1]) + 0.05, end[2]]))
		await _load()
		var views: Array = [["stairs", Vector3(end[0], end[1], end[2]), Vector3((float(part.hole[0]) + float(part.hole[1])) * 0.5, float(end[1]), float(part.hole[3]))]]
		for k in (part.rooms as Array).size():
			var c: Array = part.rooms[k][1]
			var mid := Vector3((float(c[0]) + float(c[1])) * 0.5, end[1], (float(c[2]) + float(c[3])) * 0.5)
			var from := Vector3(clampf(end[0], float(c[0]) + 0.35, float(c[1]) - 0.35), end[1], clampf(end[2], float(c[3]) + 0.35, float(c[2]) - 0.35))
			views.append(["%d_%s" % [k, part.rooms[k][0]], from, mid + (mid - from) * 0.6])
		for v: Array in views:
			var eye := r.spot([v[1].x, v[1].y + 1.62, v[1].z])
			var to := r.spot([v[2].x, v[2].y + 0.85, v[2].z])
			var cam := Camera3D.new()
			play.world.add_child(cam)
			cam.fov = 78.0
			cam.near = 0.05
			cam.look_at_from_position(play.world.from_world(eye.x, eye.y, eye.z), play.world.from_world(to.x, to.y, to.z))
			cam.make_current()
			play.hud.visible = false
			await _wait(0.8)
			cam.make_current()
			await _take("loft_%s_%s" % [s.replace("@", ""), v[0]])
			cam.queue_free()
		print("%s: %s, %s" % [s, r.id, r.of.loft])
	Game.quit(0)


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _take(s: String) -> void:
	get_viewport().disable_3d = false
	Engine.time_scale = 0.05
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
	Engine.time_scale = 1.0
	get_viewport().disable_3d = true


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
