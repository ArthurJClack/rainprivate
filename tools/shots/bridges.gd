extends Node
## The bridges to the port open for a ship: build/shots/bridge_*.png.
##   godot --path . res://tools/shots/bridges.tscn

const Cmd := preload("res://src/actors/cmd.gd")
const Days := preload("res://src/pop/days.gd")
const Bridges := preload("res://src/world/drawbridge.gd")
const Textures := preload("res://src/render/texture_sets.gd")


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 16.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	var s: Bridges.Span = play.bridges.spans[0]
	var d := s.dir()
	var side := Vector3(-d.z, 0, d.x)
	play.players.mine().put(s.mid - d * 40.0 + side * 6.8 + Vector3.UP * 0.6)
	var cam := Camera3D.new()
	cam.fov = 62
	cam.far = 7000.0
	play.world.add_child(cam)
	await get_tree().create_timer(1.0).timeout
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame
	await _shot(play, cam, "down", s.mid - d * 34.0 - side * 9.0 + Vector3.UP * 5.0, s.mid + d * 6.0)
	play.bridges.open(0)
	await get_tree().create_timer(11.0).timeout
	await _shot(play, cam, "arms", s.mid - d * 46.0 + side * 1.0 + Vector3.UP * 2.6, s.mid + Vector3.UP * 1.0)
	while s.passage() < 0.12:
		await get_tree().process_frame
	await _shot(play, cam, "rising", s.mid - d * 34.0 - side * 12.0 + Vector3.UP * 4.0, s.mid + Vector3.UP * 4.0)
	while s.passage() < 0.47:
		await get_tree().process_frame
	await _shot(play, cam, "ship", s.mid - d * 30.0 + side * 52.0 + Vector3.UP * 4.0, s.mid)
	await _shot(play, cam, "road", s.mid - d * 48.0 + side * 6.6 + Vector3.UP * 2.0, s.mid + Vector3.UP * 5.0)
	get_tree().quit()


func _shot(play: Node, cam: Camera3D, n: String, from: Vector3, to: Vector3) -> void:
	get_viewport().disable_3d = false
	for i in 4:
		cam.look_at_from_position(play.world.from_world(from.x, from.y, from.z), play.world.from_world(to.x, to.y, to.z))
		cam.make_current()
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/bridge_%s.png" % n)
	get_viewport().disable_3d = true
