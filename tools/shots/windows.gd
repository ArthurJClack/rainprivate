extends Node
## What one sees through windows from the street (docs/systems/windows.md): build/shots/windows_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/windows.tscn --fixed-fps 60 -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## name -> [hour, the parcel, m along its front, m before it, m over the street, m along and up on the wall one looks at]
const SHOTS := {
	"windows_hotel": [21.0, "2_1_w_4", 0.0, 14.0, 1.7, 1.0, 9.0],
	"windows_hotel_close": [21.0, "2_1_w_4", 0.0, 5.0, 10.0, 1.5, 9.5],
	"windows_offices_close": [20.0, "3_0_w_1", 7.0, 5.0, 6.6, 5.0, 7.0],
	"windows_offices": [20.0, "3_0_w_1", -3.0, 14.0, 1.7, 2.0, 7.0],
	"windows_offices_day": [13.0, "3_0_w_1", -3.0, 14.0, 1.7, 2.0, 7.0],
	"windows_flats": [20.5, "4_0_w_3", -3.0, 11.0, 1.7, 1.0, 5.5],
	"windows_flats_day": [13.0, "4_0_w_3", -3.0, 11.0, 1.7, 1.0, 5.5],
	"windows_flats_close": [20.5, "4_0_w_3", -5.0, 3.2, 5.0, -5.0, 5.6],
	"windows_lofts": [20.5, "1_1_w_2", 0.0, 9.0, 1.7, 1.0, 6.0],
	"windows_street": [20.5, "2_0_w_3", 12.0, 10.0, 1.7, -30.0, 9.0],
	"windows_shops": [20.5, "1_1_e_0", 0.0, 29.0, 1.7, 0.0, 3.0],
	"windows_home": [20.5, "4_0_w_4", 0.0, 13.0, 1.7, 0.0, 3.0],
	"windows_far": [20.5, "2_0_w_3", 0.0, 120.0, 45.0, 0.0, 12.0],
}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	RenderingServer.render_loop_enabled = false      # only the frames that are kept get drawn; needs --fixed-fps 60
	Game.to_play("waterfront")
	Clock.game_s = 9.0 * Days.DAY + 12.5 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	var parcels := {}
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://baked/waterfront/places.json"))
	for p: Dictionary in places.parcels:
		parcels[p.id] = p
	var cam := Camera3D.new()
	cam.fov = 55
	cam.far = 6000.0
	play.world.add_child(cam)
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = SHOTS[s]
		var p: Dictionary = parcels[o[1]]
		var east: bool = String(p.id).contains("_e_")
		var out_ := 1.0 if east else -1.0
		var front: float = p.x1 if east else p.x0
		var middle: float = (float(p.z0) + float(p.z1)) * 0.5
		var y: float = p.y
		var from := Vector3(front + out_ * float(o[3]), y + float(o[4]), middle + float(o[2]))
		var at := Vector3(front, y + float(o[6]), middle + float(o[5]))
		Clock.game_s = 9.0 * Days.DAY + float(o[0]) * Days.H
		play.weather.turn("clear", true)
		play.weather.hold(float(o[0]))
		var me: Body = play.players.mine()
		me.put(Vector3(front + out_ * 12.0, y + 0.3, middle + 22.0))
		await get_tree().create_timer(1.0).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		RenderingServer.render_loop_enabled = true
		Engine.time_scale = 0.02
		for i in 6:
			cam.look_at_from_position(play.world.from_world(from.x, from.y, from.z), play.world.from_world(at.x, at.y, at.z))
			cam.make_current()
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		Engine.time_scale = 1.0
		RenderingServer.render_loop_enabled = false
		print(s)
	Game.close_world()
	get_tree().quit()
