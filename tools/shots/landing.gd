extends "res://tools/tests/landing_test.gd"
## The landing craft and what it carries: build/shots/landing_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/landing.tscn -- [name ...]     MAP=halloway for the ones on the lake

## name: [weather, hour, sea m, x of its middle, car on its deck, what happens, camera, looks at (both on the boat)]
const SHOTS := {
	"shore": ["clear", 16.5, 0.0, SHORE, "", "", Vector3(-7.4, 4.2, -9.5), Vector3(0.2, 0.4, -1.5)],
	"loaded": ["clear", 16.5, 0.0, SHORE, "timberline", "", Vector3(-6.4, 3.6, -8.6), Vector3(0.2, 0.7, -1.5)],
	"deck": ["overcast", 13.0, 0.0, SHORE, "", "", Vector3(0.0, 2.6, -7.2), Vector3(0.0, 0.8, 0.5)],
	"stern": ["clear", 15.0, 0.0, -300.0, "marquess", "", Vector3(6.6, 4.4, 8.6), Vector3(0.0, 0.8, 0.0)],
	"above": ["overcast", 13.0, 0.0, -300.0, "wren", "", Vector3(-4.5, 7.5, 1.5), Vector3(0.0, 0.2, -1.0)],
	"straps": ["clear", 16.5, 0.0, SHORE, "wren", "", Vector3(-1.35, 1.7, -5.3), Vector3(0.4, 0.5, -3.0)],
	"drives": ["clear", 16.5, 0.0, SHORE, "", "drives", Vector3(-5.2, 2.4, -9.2), Vector3(0.2, 0.7, -5.0)],
	"runs": ["clear", 17.0, 0.2, -420.0, "vandal", "runs", Vector3(-8.6, 3.4, -9.4), Vector3(0.0, 0.8, 0.0)],
	"own": ["clear", 16.0, 0.2, -420.0, "vandal", "own", Vector3.ZERO, Vector3.ZERO],
	"chase": ["overcast", 14.0, 0.2, -420.0, "timberline", "chase", Vector3.ZERO, Vector3.ZERO],
	"low": ["overcast", 9.0, -1.4, SHORE, "", "", Vector3(-8.0, 3.0, -4.0), Vector3(0.0, 0.2, -1.0)],
	"west": ["clear", 17.0, 0.0, 1893.6, "", "lake", Vector3(13.0, 7.0, 14.0), Vector3(0.0, 1.0, -14.0)],
	"east": ["clear", 10.0, 0.0, 3344.0, "marquess", "lake", Vector3(-12.0, 6.0, 11.0), Vector3(0.0, 1.0, -14.0)],
	"night": ["clear", 22.0, 0.0, SHORE, "wren", "", Vector3(-7.0, 3.6, -8.6), Vector3(0.2, 0.7, -1.5)]}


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
	play.afloat.most = 0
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
		if not want.is_empty() and not want.has(s) or (SHOTS[s][5] == "lake") != (Game.map == "halloway"):
			continue
		var d: Array = SHOTS[s]
		play.weather.turn(d[0], true)
		play.weather.hold(d[1])
		Sea.hold = d[2]
		get_viewport().disable_3d = true
		await _clean()
		if d[5] == "lake":               # on the big map: the ramps on both sides
			for p: Dictionary in play.players.spots.data.ramps:
				if absf(float(p.x) - float(d[3])) < 100.0:
					ramp = p
			me.put(Vector3(float(ramp.x) - 6.0 * float(ramp.way), float(ramp.high) + 0.5, float(ramp.z)))
			await _wait(1.0)
			await _until(func() -> bool: return Streamer.idle(), 40.0)
		elif float(d[3]) < -310.0:
			me.put(Vector3(float(d[3]) + 3.0, 0.4, float(ramp.z)))
			await _wait(1.0)
			await _until(func() -> bool: return Streamer.idle(), 20.0)
		var b: Cars.Row = null
		if s == "west":
			b = cars.rows.values().filter(func(r: Cars.Row) -> bool: return r.model == "guillemot" and r.at.x > 0.0)[0]
			await _wait(4.0)
		else:
			b = await _craft(d[3])
		b.color = 0
		var c: Cars.Row = null
		if d[4] != "":
			c = await _load_up(b, d[4])
		if d[5] == "drives":
			c = await _car("sorano160", -262.6)
			cars.put(c, Vector3(-265.2, _on(-265.2) + 0.42, float(ramp.z)) + Vector3.UP * float(Models.row("sorano160").shape.ride), (Basis(Vector3.BACK, 0.02) * Basis(Vector3.UP, PI * 0.5)).get_rotation_quaternion())
			c.color = 2
			await _wait(6.0)
		if d[5] in ["runs", "own", "chase"]:
			await _into(b)
			play.controls.first_person = d[5] == "own"
			drive.throttle = 1.0
			drive.steer = 1.0
			await _wait(4.0)
			drive.steer = 0.0
			await _wait(6.0)
		elif d[5] in ["", "lake"]:
			me.put(b.xf() * Vector3(1.2, 1.1, 3.9))
			await _wait(3.0)
		get_viewport().disable_3d = false
		var end := Time.get_ticks_msec() + 4500
		while Time.get_ticks_msec() < end:
			if d[6] is Vector3 and d[6] != Vector3.ZERO:
				var xf: Transform3D = play.fleet.drawn(b.id)
				var flat := Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin)
				eye.look_at_from_position(flat * (d[6] as Vector3), flat * (d[7] as Vector3))
				eye.make_current()
			else:
				eye.current = false
				play.cam.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/landing_%s.png" % s)
		print("  landing_%s  %s" % [s, b.at])
	Sea.hold = NAN
	get_tree().quit()
