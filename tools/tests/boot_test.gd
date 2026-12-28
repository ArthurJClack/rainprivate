extends "res://tools/tests/test_base.gd"
## The project boots, the menu opens, its pages and settings work, and it closes.

const Cost := preload("res://src/core/cost.gd")
const Options := preload("res://src/ui/options.gd")
const Controls := preload("res://src/view/controls.gd")
const Menu := preload("res://src/ui/menu.gd")


func _ready() -> void:
	for n: String in ["Events", "Settings", "Clock", "Net", "PS2", "Retro", "Streamer", "Game"]:
		check(get_node_or_null("/root/" + n) != null, "autoload %s is missing" % n)
	check(Net.is_host() and Net.player_count() == 1 and Net.status() == "offline, 1 player", "Net starts offline with one player")
	for key: String in Settings.defaults:
		check(Settings.value(key) != null, "setting %s has no value" % key)

	var t0 := Time.get_ticks_msec()
	var menu: Menu = (load(Game.MENU) as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	check(Time.get_ticks_msec() - t0 < 2000, "the menu opens in under 2 s")
	check(menu.size.x >= 1280.0 and menu._back.size == menu.size, "the menu and its backdrop fill the screen (%s)" % menu.size)
	var seen := {}
	for p: Array in Options.PAGES:
		menu.open(StringName(String(p[0])))
		for i in menu.rows().size():
			menu.pick = i
			var key := String((menu.rows()[i] as Array)[0])
			if key.contains("/"):
				seen[key] = true
				var before: Variant = Settings.value(key)
				menu.change(-1)
				check(Settings.value(key) != before, "left changes %s" % key)
				Settings.put(key, before)
			if key.contains("/") or key.begins_with("key:"):
				check(Menu.value_text(key) != "", "%s shows a value" % key)
		menu.choose()
		check(menu.page == &"options", "BACK goes back from %s" % p[1])
	check(seen.size() > 20, "%d options" % seen.size())
	_keys()
	menu.open(&"options")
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
	await _leaves()
	done("BOOT")


## LEAVE in the pause menu takes the whole scene out of the tree in the middle of its own key press. A finished build doesn't
## survive a call to a viewport that is gone.
func _leaves() -> void:
	var scene := Node.new()
	var pause: Control = (load("res://src/ui/pause.gd") as GDScript).new()
	scene.add_child(pause)
	add_child(scene)
	pause.connect(&"leave", func() -> void: remove_child(scene))
	pause.call(&"open")
	pause.set(&"pick", (pause.call(&"rows") as Array).size() - 1)
	var e := InputEventAction.new()
	e.action = &"ui_accept"
	e.pressed = true
	get_viewport().push_input(e)
	check(not scene.is_inside_tree() and get_viewport().is_input_handled(), "LEAVE takes the scene away and the key is done with")
	scene.free()


## A key goes somewhere else and comes back.
func _keys() -> void:
	Controls.prepare()
	var e := InputEventKey.new()
	e.physical_keycode = KEY_KP_5
	e.pressed = true
	check(Options.take("key:jump", e) and Controls.name_of("jump") == "KP 5", "jump goes on another key (%s)" % Controls.name_of("jump"))
	check(e.is_action(&"p_jump"), "and that key jumps")
	e = InputEventKey.new()
	e.physical_keycode = KEY_BACKSPACE
	e.pressed = true
	check(Options.take("key:jump", e) and Controls.name_of("jump") == "SPACE", "backspace gives the old one back")
