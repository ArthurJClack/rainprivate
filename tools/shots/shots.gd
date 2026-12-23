extends Node
## Renders screens to build/shots/*.png for review. Needs a display (or xvfb-run), and a baked map for the island ones.
##   godot --path . res://tools/shots/shots.tscn               everything
##   godot --path . res://tools/shots/shots.tscn -- menu town   only these

const Textures := preload("res://src/render/texture_sets.gd")
const Fly := preload("res://src/view/fly.gd")
## name -> [map, camera position, yaw, pitch, night]
const VIEWS := {
	"city": ["", Vector3(6, 40, 6), 0.0, -0.15, false],
	"air": ["skerrow", Vector3(-250, 330, 1150), -0.15, -0.38, false],
	"town": ["skerrow", Vector3(-60, 34, 520), -0.2, -0.14, false],
	"street": ["skerrow", Vector3(-30, 7.5, 380), -1.45, -0.05, false],
	"night": ["skerrow", Vector3(-60, 34, 520), -0.2, -0.14, true],
	"cannery": ["skerrow", Vector3(420, 40, 480), -0.6, -0.25, false],
	"junction": ["skerrow", Vector3(80, 40, 330), 0.0, -0.8, false],
	"wall": ["skerrow", Vector3(-24, 6.2, 372), -0.1, 0.02, false],
	"woods": ["skerrow", Vector3(-820, 95, -300), 0.7, -0.2, false]}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var want: Array = Array(OS.get_cmdline_user_args())
	if want.is_empty() or want.has("menu"):
		var menu: Control = (load(Game.MENU) as PackedScene).instantiate()
		add_child(menu)
		await _shot("menu", 20)
		menu.queue_free()
	var fly: Fly = null
	for v: String in VIEWS:
		if not want.is_empty() and not want.has(v):
			continue
		var d: Array = VIEWS[v]
		if fly == null or Game.map != String(d[0]):
			if fly != null:
				fly.free()
			Game.map = String(d[0])
			fly = (load(Game.FLY) as PackedScene).instantiate()
			add_child(fly)
		fly.look_from(d[1], float(d[2]), float(d[3]))
		fly.set_night(bool(d[4]))
		await get_tree().process_frame
		await get_tree().process_frame
		# The view stays off while the world loads: software rendering is slow, streaming isn't.
		get_viewport().disable_3d = true
		await get_tree().create_timer(0.6).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
			await get_tree().process_frame
		get_viewport().disable_3d = false
		Game.overlay.visible = v == "city"
		await _shot(v, 4)
	get_tree().quit()


func _shot(file: String, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % file)
	print("shot %s, %d draws" % [file, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
