extends Node
## The main menu, its pages and the pause menu: build/shots/menus_*.png. Names after -- take just those.

const SHOTS := {"main": [&"main", 0], "multi": [&"multi", 3], "options": [&"options", 2], "picture": [&"picture", 5], "keys": [&"keys", 14], "play": [&"play", 1]}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/shots"))
	Game.to_menu()
	await get_tree().create_timer(1.0).timeout
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if want.is_empty() or want.has(s):
			get_tree().current_scene.open(SHOTS[s][0])
			get_tree().current_scene.pick = SHOTS[s][1]
			for i in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/shots/menus_%s.png" % s)
			print("menus_", s)
	get_tree().quit()
