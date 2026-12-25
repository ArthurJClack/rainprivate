extends Node
## Pictures of power poles and their wires: godot --path . --fixed-fps 60 res://tools/shots/wires.tscn -- [names]

const Textures := preload("res://src/render/texture_sets.gd")
## name -> [what stands there, m/s of the car (0: none), hour, steps after it has started, eye (m: toward the road, up, along it), what it looks at (m up)]
const SHOTS := {"wires_street": ["powerpole_can", 0.0, 14.0, 0, Vector3(7.0, 1.8, 17.0), 5.5], "wires_top": ["powerpole_can", 0.0, 14.0, 0, Vector3(2.6, 7.0, 3.4), 8.2],
	"wires_askew": ["powerpole", 7.0, 14.0, 90, Vector3(7.5, 1.8, -8.0), 3.4], "wires_down": ["powerpole_can", 25.0, 14.0, 260, Vector3(8.0, 2.4, -9.0), 1.6],
	"wires_night": ["powerpole_can", 25.0, 22.5, 150, Vector3(8.5, 2.2, -12.0), 1.8]}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Game.to_play("halloway")
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.town.set_busy(0.0)
	for n: int in play.props.moved.keys():      # what the last run left
		play.props.put_back(n)
	var me = play.players.mine()
	var cam := Camera3D.new()
	cam.fov = 60.0
	play.world.add_child(cam)
	var used := {}
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var w: Array = SHOTS[s]
		RenderingServer.render_loop_enabled = false      # needs --fixed-fps 60
		play.weather.turn("clear", true)
		play.weather.hold(w[2])
		# The first of its kind with neighbors on both sides and a lamp close by.
		var i := -1
		for n: int in play.power._by:
			if play.props.list[n][0] != w[0] or used.has(n) or (play.power._by[n] as Array).size() < 2:
				continue
			var near: Array = play.props.about(play.props.home[n].origin, 24.0).filter(func(k: int) -> bool:
				return play.props.list[k][0] == "lamp" and play.props.home[k].origin.distance_to(play.props.home[n].origin) < 24.0)
			if not near.is_empty():
				i = n
				break
		used[i] = true
		for k: int in play.power._by:          # not the next one of the same line
			if play.props.home[k].origin.distance_to(play.props.home[i].origin) < 120.0:
				used[k] = true
		var at: Vector3 = play.props.home[i].origin
		var lane: Array = play.town.ways().closest(at)
		var road := 1.0 if (lane[0].at(lane[1])[0] as Vector3).x > at.x else -1.0
		me.put(at + Vector3(road * 3.0, 0.3, 24.0))
		var t0 := Time.get_ticks_msec()
		await get_tree().create_timer(1.0).timeout
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
			await get_tree().process_frame
		for o in play.cars.rows.values():
			if o.at.distance_to(at) < 30.0:
				play.cars.remove(o.id)
		var r = null
		if float(w[1]) > 0.0:
			var go := Vector3(-road * 0.42, 0, 0.91).normalized()
			r = play.cars.add("overlook", 2, at + go * -6.5 + Vector3.UP * 0.4, atan2(-go.x, -go.z))
			while r.car == null:
				await get_tree().physics_frame
			await get_tree().create_timer(0.4).timeout
			r.car.wake()
			r.car.linear_velocity = go * float(w[1])
			for n in int(w[3]):
				await get_tree().physics_frame
		var e: Vector3 = w[4]
		cam.position = play.world.from_world(at.x + road * e.x, at.y + e.y, at.z + e.z)
		cam.look_at(play.world.from_world(at.x, at.y + float(w[5]), at.z))
		cam.make_current()
		RenderingServer.render_loop_enabled = true
		if int(w[2]) == 22 and not play.power._near.is_empty():
			for x in play.power._near:
				if x.sparks > 0.0:
					play.power._flash(x)
		for n in 6:
			cam.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		print("shot %s at %s, leans %.0f degrees, flags %d, is %s up %.2f, %d spans near, %d lamps out" % [s, at, rad_to_deg(play.props.lean(i)), play.props.flags(i), play.props.place(i).origin - at, play.props.place(i).basis.y.y, play.power._near.size(), play.things.dark.size()])
		if r != null:
			play.cars.remove(r.id)
	Game.close_world()
	get_tree().quit()
