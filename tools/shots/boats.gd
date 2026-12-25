extends Node
## The water taxis: build/shots/boats_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/boats.tscn -- [name ...]

const Sea := preload("res://src/world/sea.gd")
const Days := preload("res://src/pop/days.gd")
const Boats := preload("res://src/world/boats.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## name: [weather, hour, s since it came to the dock, camera, looks at (both on the boat; "own" = through our own eyes)]
const SHOTS := {
	"dock": ["clear", 16.5, 8.0, Vector3(14.0, 5.4, 9.0), Vector3(0, 1.6, 0)],
	"ramp": ["clear", 16.5, 8.0, Vector3(7.4, 2.3, 4.2), Vector3(2.6, 1.2, 0)],
	"sails": ["clear", 17.3, 60.0, Vector3(19.0, 6.0, -17.0), Vector3(0, 1.0, 1.0)],
	"above": ["clear", 13.0, 75.0, Vector3(16.0, 22.0, 46.0), Vector3(0, 0, 6.0)],
	"inside": ["overcast", 14.0, 60.0, Vector3(4.6, 2.7, -4.0), Vector3(-0.4, 1.7, 0.4)],
	"deck": ["clear", 17.3, 62.0, "own", Vector3.ZERO],
	"night": ["clear", 22.0, 60.0, Vector3(-17.0, 4.5, 14.0), Vector3(0, 1.6, 0)],
	"board": ["clear", 13.0, 50.0, "quay", Vector3.ZERO]}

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
	play.players.read_input = func() -> Cmd:
		var c := Cmd.new()
		c.yaw = play.controls.yaw
		c.pitch = play.controls.pitch
		return c
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 58.0
	eye.far = 12000.0
	Sea.still = false
	Sea.hold = 0.3
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SHOTS[s]
		play.weather.turn(d[0], true)
		play.weather.hold(d[1])
		var b := _boat(float(d[2]) - 6.0)
		get_viewport().disable_3d = true
		await get_tree().create_timer(0.3).timeout
		var me: Variant = play.players.mine()
		me.put(b.xf * Vector3(0.0, 1.1, -8.3))
		me.aboard = b.k + 1
		play.controls.yaw = b.xf.basis.get_euler().y + (2.7 if s == "deck" else 0.3)
		play.controls.pitch = -0.08
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 25_000:
			await get_tree().process_frame
		get_viewport().disable_3d = false
		var end := Time.get_ticks_msec() + 3000
		while Time.get_ticks_msec() < end:
			if d[3] is Vector3:
				var xf: Transform3D = b.hull.get_global_transform_interpolated()
				eye.look_at_from_position(xf * (d[3] as Vector3), xf * (d[4] as Vector3))
				eye.make_current()
			elif d[3] == "quay":
				eye.look_at_from_position(play.world.from_world(-234.5, 5.5, 64.5), play.world.from_world(-243.0, 5.2, 70.0))
				eye.make_current()
			else:
				eye.current = false
				play.cam.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/boats_%s.png" % s)
		print("  boats_%s" % s)
	play.weather.kept.clear()
	Sea.hold = NAN
	get_tree().quit()


## The timetable moved on until one of them came to Pier 40's dock that long ago.
func _boat(after: float) -> Boats.Boat:
	for i in 40000:
		for b in Boats.fleet:
			var c := Boats.course(b.k, Clock.tick_count + i * 3)
			if absf(Boats._stop_z(c.leg) - 70.0) < 0.1 and absf(float(c.t) - after) < 0.11:
				Clock.jump(i * 3)
				return b
	return Boats.fleet[0]
