extends Node
## The police as the player sees them: build/shots/police_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/police.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const AT := Vector3(-68.5, 5.2, 70)
const SHOTS := ["police_car", "police_stop", "police_guns", "police_night", "police_station"]

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var id := Players.id_of(1)
		for c in play.police.cases():
			play.police._end(c, false)
		play.combat.wounds[id].mend()
		cmd.slot = 0
		cmd.buttons = 0
		play.controls.slot = 0
		if s == "police_station":
			var out := Vector3(sin(play.police.forces[0].door_yaw), 0, cos(play.police.forces[0].door_yaw))
			me.put(play.police.forces[0].door + out * 9.0 + Vector3.UP * 0.2)
			await _aim(cmd, play.police.forces[0].door_yaw)
			await _load()
			await _take(s)
			continue
		me.put(AT)
		if s == "police_night":
			play.weather.hold(1.0)
		if s == "police_car":
			me.put(AT + Vector3(-3.0, 0, -5.5))
		await _load()
		# One of them, parked up the street, with the lights on.
		var r: Cars.Row = play.cars.add("patrol", 0, AT + Vector3(1.6, -0.2, -13.0), 0.75)
		r.windows |= 96
		await _aim(cmd, 0.02 if s != "police_car" else -0.75)
		if s != "police_car":
			var u: Object = play.police.units[0]
			play.police._lose(u)
			r.npc = true
			play.police._man(u, r)
			play.police._witness(u.force, "killing" if s != "police_stop" else "threat", id, me, me.at(), 0, 0.9)
			play.police._assign(u, play.police.book.cases[0])
			await _wait(0.4)
			play.police._get_out(u)
			if s == "police_guns":
				me.arms.take("harbor_9", 10, 20)
				play.controls.slot = me.arms.has("harbor_9")
				cmd.slot = play.controls.slot
				cmd.buttons = Cmd.B.AIM
			await _wait(1.3 if s != "police_guns" else 1.5)
		else:
			await _wait(1.5)
		await _take(s)
		play.cars.remove(r.id)
		play.weather.hold(13.0)
	Game.close_world()
	get_tree().quit()


func _aim(cmd: Cmd, yaw: float) -> void:
	play.controls.yaw = yaw
	play.controls.pitch = -0.05
	cmd.yaw = yaw
	cmd.aim_yaw = yaw
	await _wait(0.3)


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _take(s: String) -> void:
	get_viewport().disable_3d = false
	Engine.time_scale = 0.05
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
	Engine.time_scale = 1.0
	get_viewport().disable_3d = true
	print("%s: heat %d" % [s, int(play.police.me.heat)])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
