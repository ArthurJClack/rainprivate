extends "res://tools/tests/slips_test.gd"
## The launch ramp and boats on trailers: build/shots/slips_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/slips.tscn -- [name ...]

## name: [weather, hour, sea m, trailer, boat, x of the trailer's tail, truck, what happens, camera, looks at]
const SHOTS := {
	"ramp": ["clear", 16.0, -0.6, "", "", 0.0, "", "", Vector3(-226.0, 9.0, 468.0), Vector3(-262.0, 0.0, 483.0)],
	"ramp_low": ["overcast", 13.0, -1.7, "", "", 0.0, "", "", Vector3(-292.0, 3.4, 470.0), Vector3(-250.0, 0.6, 482.0)],
	"left": ["clear", 16.0, 0.0, "", "", 0.0, "", "", Vector3(-231.5, 6.2, 487.0), Vector3(-224.5, 4.3, 495.0)],
	"dry": ["clear", 16.0, 0.0, "slipway", "kittiwake", -262.0, "timberline", "", Vector3(-264.5, 4.6, 473.6), Vector3(-257.0, 2.0, 482.0)],
	"wet": ["clear", 16.0, 0.0, "slipway", "kittiwake", -272.5, "timberline", "", Vector3(-277.0, 3.2, 474.0), Vector3(-266.0, 1.2, 482.0)],
	"off": ["clear", 16.0, 0.0, "slipway", "kittiwake", -272.5, "timberline", "off", Vector3(-281.0, 3.6, 471.5), Vector3(-272.0, 0.8, 482.0)],
	"long": ["overcast", 14.0, 0.0, "longslip", "nocturne", -262.0, "timberline", "", Vector3(-262.0, 5.6, 469.5), Vector3(-254.0, 2.2, 482.0)],
	"winch": ["clear", 16.0, 0.0, "slipway", "mudhen", -256.0, "timberline", "", Vector3(-250.9, 3.8, 484.6), Vector3(-252.6, 3.1, 482.0)]}


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront" if OS.get_environment("MAP") == "" else OS.get_environment("MAP"))
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 20.0)
	_find()
	play.town.set_busy(0.0)
	play.hud.visible = false
	me.put(Vector3(-232.0, 3.9, float(ramp.z) + 6.0))
	await _until(func() -> bool: return Streamer.idle(), 30.0)
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 52.0
	eye.far = 12000.0
	Sea.still = false
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SHOTS[s]
		play.weather.turn(d[0], true)
		play.weather.hold(d[1])
		Sea.hold = d[2]
		get_viewport().disable_3d = true
		await _clean()
		var rig: Array = []
		if d[3] != "":
			rig = await _rig(d[3], d[4], d[5], d[6])
			(rig[2] as Cars.Row).color = 1
			if d[7] == "off":
				cars.towing.lower((rig[2] as Cars.Row).id)
				await _until(func() -> bool: return rig[2].pulled == null, 14.0)
		if s != "ramp":
			me.put(Vector3(-246.0, 3.5, float(ramp.z) - 1.9))
		get_viewport().disable_3d = false
		var end := Time.get_ticks_msec() + 3500
		while Time.get_ticks_msec() < end:
			var at: Vector3 = d[8]
			var to: Vector3 = d[9]
			eye.look_at_from_position(play.world.from_world(at.x, at.y, at.z), play.world.from_world(to.x, to.y, to.z))
			eye.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/slips_%s.png" % s)
		print("  slips_%s" % s)
	await _clean()
	play.weather.kept.clear()
	Sea.hold = NAN
	get_tree().quit()
