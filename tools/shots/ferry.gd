extends "res://tools/tests/ferry_test.gd"
## The car ferry: build/shots/ferry_*.png. Names after -- take just those.

## name: [weather, hour, landing, s since it came there (more than the wait = under way), traffic, camera, looks at, of: "boat" or "pier"]
const SHOTS := {
	"side": ["clear", 17.0, 0, 110.0, true, Vector3(34.0, 7.0, 26.0), Vector3(0.0, 5.0, -2.0), "boat"],
	"bow": ["clear", 10.0, 0, 90.0, true, Vector3(-15.0, 5.0, -44.0), Vector3(0.0, 5.0, -8.0), "boat"],
	"above": ["overcast", 13.0, 0, 20.0, true, Vector3(26.0, 34.0, 40.0), Vector3(0.0, 3.0, 8.0), "boat"],
	"deck": ["clear", 15.0, 0, 100.0, true, Vector3(1.7, 4.1, 24.5), Vector3(0.0, 3.6, -8.0), "boat"],
	"cabin": ["clear", 15.0, 0, 100.0, true, Vector3(0.6, 9.1, 7.6), Vector3(-0.6, 8.0, -4.0), "boat"],
	"upper": ["clear", 18.0, 0, 120.0, true, Vector3(6.6, 8.9, 13.2), Vector3(4.6, 8.0, -12.0), "boat"],
	"stairs": ["clear", 15.0, 0, 100.0, false, Vector3(1.6, 4.4, 26.0), Vector3(6.6, 4.6, 15.0), "boat"],
	"pier": ["clear", 16.0, 0, 20.0, true, Vector3(5.8, 3.4, -46.0), Vector3(0.0, 2.4, 10.0), "pier"],
	"waits": ["overcast", 9.0, 0, 200.0, true, Vector3(-5.8, 3.0, -38.0), Vector3(1.5, 1.6, 8.0), "pier"],
	"span": ["clear", 16.0, 1, 20.0, true, Vector3(-13.0, 3.5, 6.0), Vector3(0.0, 0.6, 20.0), "pier"],
	"night": ["clear", 22.0, 0, 20.0, true, Vector3(20.0, 9.0, -20.0), Vector3(0.0, 3.0, 30.0), "pier"],
	"nightboat": ["clear", 22.0, 0, 110.0, true, Vector3(34.0, 9.0, -30.0), Vector3(0.0, 5.0, 0.0), "boat"],
	"rain": ["rain", 11.0, 1, 100.0, true, Vector3(-26.0, 6.0, 34.0), Vector3(0.0, 5.0, 0.0), "boat"],
	"east": ["clear", 9.0, 1, 30.0, true, Vector3(18.0, 12.0, -60.0), Vector3(0.0, 0.0, 30.0), "pier"]}


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 20.0)
	_find()
	play.hud.visible = false
	play.town.set_busy(0.0)
	line = Boats.lines[0]
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 55.0
	eye.far = 12000.0
	Sea.still = false
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SHOTS[s]
		play.weather.turn(d[0], true)
		play.weather.hold(d[1])
		get_viewport().disable_3d = true
		await _go_there(_pier(d[2], 12.0, 5.6))
		var after := float(d[3])
		var b: Boats.Boat = null
		play.town.busy = 1.0 if d[4] else 0.0
		if not d[4]:
			play.town.set_busy(0.0)
		if after > 60.0 and d[7] == "boat":        # fill it unseen: as it leaves over there nobody looks
			b = await _to_landing(d[2], 57.4)
			if d[4]:
				await _wait(1.6)
				play.town.crossing.rides.clear()
				play.town.crossing._legs.erase(b.k)
				await _wait(0.5)
				play.town.crossing._stock(b, d[2], true)
			me.put(b.xf * Vector3(6.6, 7.3, 0.0))
			await _wait(1.0)
			for i in 40000:
				if absf(float(line.course(b.nth, Clock.tick_count + i * 3).s) - (after - 58.0) * 7.0) < 1.5:
					Clock.jump(i * 3)
					break
			await _wait(1.0)
			me.put(b.xf * Vector3(6.6, 7.3, 0.0))
		else:
			if d[4]:
				await _queue(d[2])
			b = await _to_landing(d[2], minf(after, 56.0))
			if after > 56.0:
				Clock.jump(int((after - 56.0) * Clock.TICK_HZ))
			if d[4]:
				await _wait(12.0)
		await _until(func() -> bool: return Streamer.idle(), 30.0)
		get_viewport().disable_3d = false
		var end := Time.get_ticks_msec() + 5000
		while Time.get_ticks_msec() < end:
			var xf := Transform3D()
			if d[7] == "boat":
				var h := b.hull.get_global_transform_interpolated()
				xf = Transform3D(Basis(Vector3.UP, h.basis.get_euler().y + (PI if int(d[2]) == 1 else 0.0)), h.origin)
			else:
				var l := line.ends[d[2]]
				xf = Transform3D(Basis(-l.right(), Vector3.UP, l.out), play.world.from_world(l.hinge.x, l.hinge.y, l.hinge.z))
			eye.look_at_from_position(xf * (d[5] as Vector3), xf * (d[6] as Vector3))
			eye.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/ferry_%s.png" % s)
		print("  ferry_%s  %s  %d rides" % [s, b.xf.origin if b != null else Vector3.ZERO, play.town.crossing.rides.size()])
	get_tree().quit()


## Cars on their way to a landing.
func _queue(end: int) -> void:
	var x: Crossing = play.town.crossing
	await _wait(2.0)
	var road: Object = x._before(x.lanes[0][end][0])[0]
	for i in 5:
		play.town.traffic._start(road, float(road.length) - 6.0 - i * 13.0, 0.0, ["marquess", "wren", "vandal", "timberline", "marquess"][i])
	await _wait(9.0)
