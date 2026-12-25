extends Node
## The sea by tide and weather, over and under: build/shots/water_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/water.tscn -- [name ...]

const Sea := preload("res://src/world/sea.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## name: [weather, hour, tide m, camera, looks at]
const SHOTS := {
	"calm": ["clear", 10.0, 0.4, Vector3(-236, 5.6, 60), Vector3(-300, 0, 110)],
	"high": ["overcast", 13.0, 1.7, Vector3(-243, 3.2, 128), Vector3(-262, 0.5, 96)],
	"low": ["overcast", 13.0, -1.6, Vector3(-243, 3.2, 128), Vector3(-262, 0.5, 96)],
	"dock": ["clear", 16.0, -0.8, Vector3(-246, 3.6, 78), Vector3(-262, 0, 95)],
	"storm": ["windstorm", 14.0, 0.8, Vector3(-300, 2.6, 60), Vector3(-420, 0, 20)],
	"street": ["downpour", 13.0, 0.2, Vector3(-72.5, 6.0, 150), Vector3(-75, 5.0, 157)],
	"awning": ["downpour", 13.0, 0.2, Vector3(-77.4, 6.1, 172), Vector3(-78.6, 6.9, 180)],
	"dusk": ["clear", 18.6, 0.2, Vector3(-243, 4.6, 100), Vector3(-300, 1, 103)],
	"night": ["clear", 23.0, 0.2, Vector3(-300, 2.6, 60), Vector3(-200, 4, 100)],
	"rain": ["downpour", 13.0, 0.2, Vector3(-262, 1.4, 108), Vector3(-275, 0, 114)],
	"split": ["clear", 13.0, 0.6, Vector3(-268, 0.62, 104), Vector3(-256, 0.3, 92)],
	"up": ["clear", 13.0, 0.6, Vector3(-275, -1.6, 104), Vector3(-262, 6, 92)],
	"marina": ["clear", 10.0, 0.4, Vector3(-257, 5.4, 92), Vector3(-284, 0.4, 72)],
	"aboard": ["overcast", 13.0, 0.2, Vector3(-262, 2.3, 70.6), Vector3(-290, 0.9, 70.5)],
	"crabbers": ["overcast", 11.0, 0.8, Vector3(-312, 5.5, -100), Vector3(-340, 2.0, -114)],
	"tug": ["clear", 17.0, 0.4, Vector3(-318, 5.0, 244), Vector3(-341, 2.4, 262)],
	"wreck": ["overcast", 13.0, -1.2, Vector3(-243, 3.6, -212), Vector3(-256, 0.2, -230)],
	"under": ["clear", 13.0, 0.6, Vector3(-275, -0.9, 104), Vector3(-256, -1.2, 90)]}

var play: Node


func _ready() -> void:
	OS.set_environment("RAINSHADOW_STILL", "1")
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 60.0
	eye.near = 0.05
	eye.far = 16000.0
	Sea.still = false
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SHOTS[s]
		play.weather.turn(d[0], true)
		play.weather.hold(d[1])
		Sea.hold = d[2]
		play.players.mine().put(Vector3(-226, 3.9, 60))
		get_viewport().disable_3d = true
		await get_tree().create_timer(3.0).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
			await get_tree().process_frame
		get_viewport().disable_3d = false
		var end := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < end:
			var at: Vector3 = play.world.from_world(d[3].x, d[3].y, d[3].z)
			eye.look_at_from_position(at, play.world.from_world(d[4].x, d[4].y, d[4].z))
			eye.make_current()
			if s in ["awning", "rain"]:      # as many looks up as a real machine has frames for
				for i in 12:
					play._shower(0.016, play.players.mine(), false, false)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/water_%s.png" % s)
		print("  water_%s, drips from %d places" % [s, play.rain._edges.size()])
	play.weather.kept.clear()
	get_tree().quit()
