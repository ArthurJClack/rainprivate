extends Node
## Pictures of the traffic: godot --path . res://tools/shots/traffic.tscn -- [names]

const Cmd := preload("res://src/actors/cmd.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## where we stand, yaw, s to wait, night
const SHOTS := {"traffic_post": [Vector3(50.0, 13.3, 143.0), 0.0, 1.0, false], "traffic_lights": [Vector3(57.2, 13.4, 158.0), 0.25, 14.0, false], "traffic_street": [Vector3(56.8, 13.4, 60.0), 0.35, 20.0, false],
	"traffic_night": [Vector3(57.2, 13.4, 158.0), 0.25, 30.0, true], "traffic_wait": [Vector3(52.0, 13.3, 100.0), 3.3, 22.0, false], "traffic_crash": [Vector3(44.0, 13.4, 70.0), -0.6, 8.0, false]}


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
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd:
		cmd.yaw = play.controls.yaw
		cmd.pitch = play.controls.pitch
		return cmd
	var me = play.players.mine()
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var shot: Array = SHOTS[s]
		get_viewport().disable_3d = true
		me.put((shot[0] as Vector3) + Vector3.UP * 0.2)
		play.controls.yaw = shot[1]
		play.controls.pitch = -0.08
		play.weather.hold(1.0 if shot[3] else 13.0)
		var t0 := Time.get_ticks_msec()
		await get_tree().create_timer(1.0).timeout
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		await get_tree().create_timer(float(shot[2])).timeout
		if s == "traffic_crash":
			var best = null
			for t in play.town.traffic.trips:
				var r = play.cars.rows[t.id]
				if r.car != null and (best == null or r.at.distance_to(me.at()) < best.at.distance_to(me.at())):
					best = r
			var from: Vector3 = best.at + best.vel * 0.7 + Vector3(6.0, 0.2, 0.0)
			var ram = play.cars.add("overlook", 1, from, PI * 0.5)
			while ram.car == null:
				await get_tree().physics_frame
			ram.car.wake()
			ram.car.freeze = false
			ram.car.linear_velocity = Vector3(-15, 0, 0)
			for n in 70:
				await get_tree().physics_frame
			var stand: Vector3 = Vector3(56.8 if best.at.x < 60.0 and best.at.x > 40.0 else best.at.x + 7.0, best.at.y, best.at.z + 6.0)
			me.put(stand)
			play.controls.yaw = atan2(stand.x - best.at.x, stand.z - best.at.z)
			await get_tree().create_timer(0.4).timeout
		get_viewport().disable_3d = false
		for n in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		var near := 0
		for r in play.cars.near_:
			near += int(r.npc)
		if false: print(play.signals.posts.size(), " ", play.signals.posts.slice(0, 3), play.signals.multimesh.get_instance_transform(0), play.signals.global_position)
		print("shot %s, %d draws, %d driving, %d of them near, %d wrecks, traffic %s ms, cars %s ms" % [s, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), play.town.traffic.trips.size(), near, play.town.wrecks.size(), _ms("traffic"), _ms("cars")])
	Game.close_world()
	get_tree().quit()


func _ms(what: String) -> String:
	return "%.2f" % float(preload("res://src/core/cost.gd").avg(StringName(what)))
