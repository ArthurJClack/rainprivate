extends Node
## Into the city, back to the menu, out of the game, with a line before each step: where a crash on closing happens.
##   godot --path . res://tools/perf/leave.tscn -- [straight]            straight = closed out of the city, without the menu

func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Game.to_play("halloway")
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	print("in the city")
	await get_tree().create_timer(20.0).timeout
	if not OS.get_cmdline_user_args().has("straight"):
		print("to the menu")
		Game.to_menu()
		for i in 5:
			await get_tree().create_timer(2.0).timeout
			print("in the menu for %d s" % (2 * i + 2))
	print("out")
	Game.quit()
	tree_exiting.connect(func() -> void: print("the tree goes"))
