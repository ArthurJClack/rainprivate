extends Node
## Renders the screens to build/shots/*.png for review. Needs a display (or xvfb-run).
##   godot --path . res://tools/shots/shots.tscn

const TestWorld := preload("res://src/view/test_world.gd")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var menu: Control = (load(Game.MENU) as PackedScene).instantiate()
	add_child(menu)
	await _shot("menu", 20)
	if OS.get_environment("RS_SHOTS") == "menu":
		get_tree().quit()
		return
	Settings.put("video/resolution", "classic")
	Settings.put("video/ps2_filter", true)
	await _shot("menu_classic_ps2", 20)
	Settings.put("video/resolution", "720p")
	Settings.put("video/ps2_filter", false)
	menu.queue_free()
	var w: TestWorld = (load(Game.TEST_WORLD) as PackedScene).instantiate()
	add_child(w)
	var t0 := Time.get_ticks_msec()
	await get_tree().create_timer(1.0).timeout
	while not Streamer.idle() and Time.get_ticks_msec() - t0 < 90_000:
		await get_tree().process_frame
	Game.overlay.visible = true
	await _shot("test_world", 5)
	get_tree().quit()


func _shot(file: String, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % file)
	print("shot ", file)
