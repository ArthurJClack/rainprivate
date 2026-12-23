extends "res://tools/tests/test_base.gd"
## The project boots, the menu opens, its pages and settings work, and it closes.

const Cost := preload("res://src/core/cost.gd")
const Menu := preload("res://src/ui/menu.gd")


func _ready() -> void:
	for n: String in ["Events", "Settings", "Clock", "Net", "PS2", "Retro", "Streamer", "Game"]:
		check(get_node_or_null("/root/" + n) != null, "autoload %s is missing" % n)
	check(Net.is_host() and Net.player_count() == 1 and Net.status() == "offline, 1 player", "the Net stub is offline with one player")
	for key: String in Settings.defaults:
		check(Settings.value(key) != null, "setting %s has no value" % key)

	var t0 := Time.get_ticks_msec()
	var menu: Menu = (load(Game.MENU) as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	check(Time.get_ticks_msec() - t0 < 2000, "the menu opens in under 2 s")
	check(menu.size.x >= 1280.0 and menu._back.size == menu.size, "the menu and its backdrop fill the screen (%s)" % menu.size)
	menu.open(&"options")
	for i in menu.rows().size():
		menu.pick = i
		var key := String((menu.rows()[i] as Array)[0])
		if key.contains("/"):
			var before: Variant = Settings.value(key)
			menu.change(-1)
			check(Settings.value(key) != before, "left changes %s" % key)
			Settings.put(key, before)
			check(Menu.value_text(key) != "", "%s shows a value" % key)
	menu.pick = menu.rows().size() - 1
	menu.choose()
	check(menu.page == &"main", "BACK goes back")

	Settings.put("video/resolution", "classic")
	check(get_window().content_scale_size == Vector2i(854, 480), "classic renders at 854x480")
	Settings.put("video/resolution", "720p")
	check(get_window().content_scale_size == Vector2i(1280, 720), "720p renders at 1280x720")

	var mat := StandardMaterial3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.material_override = mat
	add_child(mi)
	Settings.put("video/ps2_filter", true)
	check(PS2._rect.visible and mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, "the PS2 look turns on")
	Settings.put("video/ps2_filter", false)
	check(not PS2._rect.visible and mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "the PS2 look turns off again")

	Cost.reset()
	for i in 60:
		menu.queue_redraw()
		await get_tree().process_frame
	note("menu script %.3f ms a frame while redrawing" % Cost.avg(&"menu"))
	check(Cost.avg(&"menu") > 0.0 and Cost.avg(&"menu") <= 0.5, "the menu stays under 0.5 ms (%.3f)" % Cost.avg(&"menu"))
	Game.overlay.visible = true
	check(Game.overlay.lines().size() >= 3, "the F3 overlay has lines")
	await get_tree().process_frame
	Game.overlay.visible = false
	menu.queue_free()
	await get_tree().process_frame
	check(not is_instance_valid(menu), "the menu closes")
	done("BOOT")
