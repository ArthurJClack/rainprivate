extends Node
## Renders screens to build/shots/*.png for review. Needs a display (or xvfb-run), and a baked map for the island ones.
##   godot --path . res://tools/shots/shots.tscn               everything
##   godot --path . res://tools/shots/shots.tscn -- menu town   only these
##   ... -- at=waterfront,-60,9,4,-1.57,0.05                     from anywhere: map, x, y, z, yaw, pitch(, night): at_0.png, at_1.png ...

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
	"woods": ["skerrow", Vector3(-820, 95, -300), 0.7, -0.2, false],
	"port_air": ["waterfront", Vector3(-620, 210, 420), -0.95, -0.32, false],
	"port_front": ["waterfront", Vector3(-222, 5.5, 60), 0.0, 0.0, false],
	"port_piers": ["waterfront", Vector3(-520, 40, 120), -1.4, -0.12, false],
	"port_street": ["waterfront", Vector3(-80, 9, 4), -1.57, 0.05, false],
	"port_avenue": ["waterfront", Vector3(43.5, 14.9, 122), 0.0, 0.06, false],
	"port_roofs": ["waterfront", Vector3(100, 75, 330), 0.5, -0.3, false],
	"port_viaduct": ["waterfront", Vector3(-150, 30, 260), 0.25, -0.2, false],
	"port_night": ["waterfront", Vector3(43.5, 14.9, 122), 0.12, 0.08, true],
	"port_night_air": ["waterfront", Vector3(-520, 90, 300), -1.0, -0.2, true],
	"city_west": ["halloway", Vector3(-1000, 420, 300), -1.45, -0.28, false],
	"city_north": ["halloway", Vector3(100, 260, -3300), 3.14, -0.2, false],
	"city_mill": ["halloway", Vector3(-30, 60, -780), 0.15, -0.2, false],
	"city_campus": ["halloway", Vector3(-150, 80, -1560), -0.6, -0.12, false],
	"city_northgate": ["halloway", Vector3(420, 60, -2400), 0.3, -0.25, false],
	"city_stadiums": ["halloway", Vector3(-120, 130, 1460), -0.7, -0.3, false],
	"city_port": ["halloway", Vector3(-560, 110, 1560), -2.4, -0.22, false],
	"city_hill": ["halloway", Vector3(700, 110, 350), -1.0, -0.22, false],
	"city_i7": ["halloway", Vector3(1400, 50, 330), 0.0, -0.18, false],
	"city_lake": ["halloway", Vector3(1700, 70, 160), -1.3, -0.12, false],
	"city_greenvale": ["halloway", Vector3(3450, 120, 420), -1.0, -0.22, false],
	"city_skyline": ["halloway", Vector3(3500, 14, 40), 1.5, 0.03, false],
	"city_night": ["halloway", Vector3(1900, 60, 100), 1.3, 0.02, true]}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var want: Array = Array(OS.get_cmdline_user_args())
	if want.is_empty() or want.has("menu"):
		var menu: Control = (load(Game.MENU) as PackedScene).instantiate()
		add_child(menu)
		await _shot("menu", 20)
		menu.queue_free()
	var fly: Fly = null
	var views := VIEWS.duplicate()
	for a: String in want.duplicate():
		if a.begins_with("at="):
			var f := a.substr(3).split(",")
			var key := "at_%d" % (views.size() - VIEWS.size())
			views[key] = [f[0], Vector3(float(f[1]), float(f[2]), float(f[3])), float(f[4]), float(f[5]), f.size() > 6]
			want.append(key)
	for v: String in views:
		if not want.is_empty() and not want.has(v):
			continue
		var d: Array = views[v]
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
