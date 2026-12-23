extends "res://tools/tests/test_base.gd"
## The real flow: menu, into the test world, back to the menu, and in again, with the world's state kept.

const Ids := preload("res://src/core/ids.gd")
const Save := preload("res://src/core/save.gd")


func _ready() -> void:
	# Scene changes free the current scene, so this test steps out of that role first.
	_play.call_deferred()


func _play() -> void:
	get_tree().current_scene = null
	_wipe()
	Game.to_menu()
	await _scene("Menu")
	Game.to_test_world()
	await _scene("TestWorld")
	check(Streamer.running() and Game.state != null, "the world runs and streams")
	var heard: Array = []
	Events.entity_spawned.connect(func(id: int) -> void: heard.append(id))
	var car := Game.state.ids.mint(Ids.Kind.CAR)
	Game.state.entities.add(car, 5)
	var ticks := Clock.tick_count
	await get_tree().create_timer(0.5).timeout
	check(Clock.tick_count - ticks >= 10, "the clock ticks by itself (%d in half a second)" % (Clock.tick_count - ticks))
	check(heard == [car], "a new entity is announced on the next tick")
	Game.autosave()
	await get_tree().create_timer(0.3).timeout
	check(int(Save.peek(Save.autosave_path("test")).get("seed", -1)) == 1, "autosave writes the world")
	var at := Clock.game_s
	Game.to_menu()
	await _scene("Menu")
	check(not Streamer.running() and Game.state == null, "leaving stops the streaming and lets the world go")
	Game.to_test_world()
	await _scene("TestWorld")
	check(Game.state.entities.has(car) and Clock.game_s >= at, "coming back finds the car and the time of day")
	check(Game.state.ids.mint(Ids.Kind.CAR) > car, "and new ids carry on after the old ones")
	Game.to_menu()
	await _scene("Menu")
	_wipe()
	done("GAME")


func _scene(want: String) -> void:
	for i in 120:
		await get_tree().process_frame
		var s := get_tree().current_scene
		if s != null and s.name == want:
			await get_tree().process_frame
			return
	check(false, "the %s scene comes up" % want)


func _wipe() -> void:
	var dir := Save.world_dir("test")
	if DirAccess.dir_exists_absolute(dir):
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + f)
