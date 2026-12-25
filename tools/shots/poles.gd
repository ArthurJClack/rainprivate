extends Node
## Pictures of posts that were driven into: godot --path . res://tools/shots/poles.tscn -- [names]

const Textures := preload("res://src/render/texture_sets.gd")
const AT := Vector3(49.6, 13.4, 118.0)
## name -> [kind, m/s, hour, steps after the car has started, eye (m: beside the car's way, up, along it), model]
const SHOTS := {"poles_lamp": ["lamp", 9.0, 14.0, 70, Vector3(7.5, 1.9, 1.0), "overlook"], "poles_lamp_off": ["lamp", 17.0, 14.0, 26, Vector3(9.5, 2.2, 1.0), "overlook"],
	"poles_night": ["lamp", 5.0, 23.0, 80, Vector3(8.0, 1.9, 1.5), "overlook"], "poles_stop": ["stop", 8.0, 14.0, 22, Vector3(4.6, 1.6, 1.0), "overlook"],
	"poles_flat": ["stop", 8.0, 14.0, 80, Vector3(2.6, 1.8, 3.6), "overlook"], "poles_signal": ["signal", 9.0, 14.0, 80, Vector3(8.0, 2.4, -6.0), "overlook"],
	"poles_meter": ["meter", 6.0, 14.0, 90, Vector3(3.6, 1.6, 2.6), "overlook"]}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 30
	Game.to_play("waterfront")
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
		get_viewport().disable_3d = true
		play.weather.turn("clear", true)
		play.weather.hold(w[2])
		var best := INF
		var i := -1
		for n in play.props.list.size():
			var d: float = play.props.home[n].origin.distance_to(AT)
			if play.props.list[n][0] == w[0] and d < best and not used.has(n):
				best = d
				i = n
		used[i] = true
		var at: Vector3 = play.props.home[i].origin
		# Along the street and a little toward the sidewalk, the way people leave the road.
		var arm: Vector3 = play.props.home[i].basis.z
		var go := (arm.cross(Vector3.UP) * 0.93 + arm * (0.36 if w[0] in ["lamp", "meter"] else 0.0)).normalized()
		var side := go.cross(Vector3.UP)
		if side.dot(arm) > 0.0 and w[0] != "stop":
			side = -side
		me.put(at + go * -9.0 + side * 6.0 + Vector3.UP * 0.2)
		var t0 := Time.get_ticks_msec()
		await get_tree().create_timer(1.0).timeout
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		for o in play.cars.rows.values():      # nobody parked in the way
			if o.at.distance_to(at) < 16.0:
				play.cars.remove(o.id)
		var r = play.cars.add(w[5], 2, at + go * -4.6 + Vector3.UP * 0.4, atan2(-go.x, -go.z))
		while r.car == null:
			await get_tree().physics_frame
		await get_tree().create_timer(0.4).timeout
		r.car.wake()
		r.car.linear_velocity = go * float(w[1])
		for n in int(w[3]):
			await get_tree().physics_frame
		var e: Vector3 = w[4]
		var eye: Vector3 = at + side * e.x + Vector3.UP * e.y + go * -e.z
		for k: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:      # from where nothing is in the way
			eye = at + side * e.x * k.x + Vector3.UP * e.y + go * -e.z * k.y
			var a: Vector3 = play.world.from_world(eye.x, eye.y, eye.z)
			var b: Vector3 = play.world.from_world(at.x, at.y + 1.6, at.z)
			var space: PhysicsDirectSpaceState3D = play.world.get_world_3d().direct_space_state
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(b + (a - b).normalized() * 0.5, a + (a - b).normalized() * 0.5, 1)).is_empty() \
					and space.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP * 40.0, a, 1)).is_empty():
				break
		cam.position = play.world.from_world(eye.x, eye.y, eye.z)
		var to: Vector3 = play.world.from_world(at.x, at.y + (2.0 if w[0] in ["lamp", "signal"] else 0.6), at.z)
		cam.look_at(to)
		cam.make_current()
		get_viewport().disable_3d = false
		for n in 12 if int(w[3]) > 60 else 3:
			cam.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		print("shot %s, %s leans %.0f degrees, flags %d, %d crooked" % [s, w[0], rad_to_deg(play.props.lean(i)), play.props.flags(i), play.things.crooked.size()])
		play.cars.remove(r.id)
	Game.close_world()
	get_tree().quit()
