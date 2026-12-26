extends Node
## Roofs from above, street lamps, traffic lights and lit windows: build/shots/roofs_*.png, lights_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/roofs.tscn --fixed-fps 60 -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## name -> [hour, where the player stands, from where, looking at]
const SHOTS := {
	"roofs_downtown": [12.5, Vector3(84, 18, -350), Vector3(160, 92, -240), Vector3(60, 24, -385)],
	"roofs_flat": [12.5, Vector3(-37, 5.4, -350), Vector3(-6, 38, -352), Vector3(-38, 18, -385)],
	"roofs_wet": [12.5, Vector3(-37, 5.4, -350), Vector3(-6, 38, -352), Vector3(-38, 18, -385)],
	"roofs_strip": [15.0, Vector3(-60, 6, -3090), Vector3(-120, 32, -3110), Vector3(-20, 8, -3080)],
	"roofs_houses": [15.0, Vector3(909, 34.3, 60), Vector3(925, 46.0, 20), Vector3(955, 34.0, 70)],
	"roofs_shingles": [15.0, Vector3(909, 34.3, 60), Vector3(914, 48.0, 32), Vector3(890, 38.0, 20)],
	"roofs_close": [15.0, Vector3(-37, 5.4, -350), Vector3(-20, 27, -366), Vector3(-36, 21, -385)],
	"lights_lamp": [16.0, Vector3(182, 11.4, -2700), Vector3(181, 15.0, -2690), Vector3(174, 18.5, -2706)],
	"lights_signal": [15.0, Vector3(-210, 4, -415), Vector3(-208, 6.5, -414), Vector3(-205, 8.5, -427)],
	"lights_dusk": [18.6, Vector3(182, 11.4, -2700), Vector3(182, 17.0, -2640), Vector3(182, 12.0, -2760)],
	"lights_ped": [22.0, Vector3(-206, 4, -420), Vector3(-211.5, 6.3, -423.6), Vector3(-203.5, 6.6, -426.5)],
	"lights_street": [22.0, Vector3(182, 11.4, -2700), Vector3(182, 15.0, -2660), Vector3(182, 12.0, -2760)],
	"lights_evening": [20.5, Vector3(84, 18, -350), Vector3(-120, 60, -180), Vector3(130, 45, -350)],
	"lights_late": [3.0, Vector3(84, 18, -350), Vector3(-120, 60, -180), Vector3(130, 45, -350)],
}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	RenderingServer.render_loop_enabled = false      # only the frames that are kept get drawn; needs --fixed-fps 60
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 12.5 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	var cam := Camera3D.new()
	cam.fov = 60
	cam.far = 12000.0
	play.world.add_child(cam)
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = SHOTS[s]
		Clock.game_s = 9.0 * Days.DAY + float(o[0]) * Days.H
		play.weather.turn("rain" if s.ends_with("_wet") else "clear", true)
		play.weather.hold(float(o[0]))
		var me: Body = play.players.mine()
		me.put(o[1])
		await get_tree().create_timer(1.0).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		await get_tree().create_timer(6.0).timeout
		RenderingServer.render_loop_enabled = true
		Engine.time_scale = 0.02
		for i in 6:
			cam.look_at_from_position(play.world.from_world(o[2].x, o[2].y, o[2].z), play.world.from_world(o[3].x, o[3].y, o[3].z))
			cam.make_current()
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		Engine.time_scale = 1.0
		RenderingServer.render_loop_enabled = false
		print("%s: %d cars on the road, %d people about" % [s, play.town.traffic.trips.size(), play.residents.out.size()])
	Game.close_world()
	get_tree().quit()
