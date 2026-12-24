extends Node
## Talking to people, holding someone up, a witness on the phone, as the player sees it: build/shots/minds_*.png.
##   godot --path . res://tools/shots/minds.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const AT := Vector3(-200, 4.05, 20)
const SHOTS := ["minds_talk", "minds_hands", "minds_phone", "minds_tempers"]

var play: Node
var folk: Residents


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	folk = play.residents
	var me: Body = play.players.mine()
	me.put(AT)
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame
	var want := OS.get_cmdline_user_args()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	play.controls.yaw = 0.35
	play.controls.pitch = -0.08
	cmd.yaw = 0.35
	cmd.aim_yaw = 0.35
	var front := Vector3(-sin(0.35), 0, -cos(0.35))
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		play.minds._calls.clear()
		var l := _stage(3 + SHOTS.find(s), me.at() + front * (2.3 if s == "minds_talk" else 4.6) + Vector3(cos(0.35), 0, -sin(0.35)) * (0.55 if s != "minds_hands" else 0.3), 0.35 + PI)
		match s:
			"minds_talk":
				await _wait(0.6)
				play._talk = l.one.id
				play.minds.speak(l.one.id, "greet")
				await _wait(0.8)
				play.minds.speak(l.one.id, "way")
				await _wait(0.8)
			"minds_hands":
				me.arms.take("harbor_9", 10, 20)
				play.controls.slot = me.arms.has("harbor_9")
				cmd.slot = play.controls.slot
				await _wait(1.0)
				cmd.buttons = Cmd.B.AIM
				await _wait(1.2)
			"minds_phone":
				cmd.buttons = 0
				cmd.slot = 0
				play.controls.slot = 0
				await _wait(1.0)
				play.minds.deed("carjacking", Players.id_of(1), me.at())
				for n in 900:
					if play.minds.calling(l):
						break
					await get_tree().physics_frame
				await _wait(1.0)
			"minds_tempers":               # what they do when it goes wrong, side by side
				cmd.buttons = 0
				cmd.slot = 0
				play.controls.slot = 0
				var side := Vector3(cos(0.35), 0, -sin(0.35))
				var cast := [l]
				for k in 3:
					cast.append(_stage(20 + k, me.at() + front * 1.6 + side * [0.4, 1.35, 2.2][k], 0.35 + PI))
				l.at = me.at() + front * 1.6 - side * 1.0
				for k in 4:
					folk.steady[cast[k]] = Clock.tick_count + 3000
					folk.halt(cast[k], 60.0, me.at())
					cast[k].gesture = [Residents.FISTS, Residents.FILM, Residents.COWER, Residents.POINT][k]
				await _wait(1.0)
				play.minds.say(l, "I said back OFF!")
				await _wait(0.5)
		get_viewport().disable_3d = false
		Engine.time_scale = 0.05
		for i in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		Engine.time_scale = 1.0
		get_viewport().disable_3d = true
		print("%s: gesture %d, %s" % [s, l.gesture, play.speech.text_of(l.one.id)])
		folk._vanish(l)
		l.mode = Residents.M.IN
	Game.close_world()
	get_tree().quit()


## One of them right there.
func _stage(slot: int, at: Vector3, yaw: float) -> Residents.Life:
	var l := folk.lives[slot]
	folk._vanish(l)
	folk._leave_seat(l)
	var s := Days.Step.new()
	s.act = Days.Act.STROLL
	s.place = folk.walks.nearest(at)
	s.at = Clock.game_s
	l.plan = [s, l.plan[-1]]
	l.k = 0
	folk._arrive(l)
	s.until = Clock.game_s + Days.DAY
	l.at = at
	l.yaw = yaw
	l.look = yaw
	l.one.traits.brave = 0.6
	l.one.traits.honest = 1.0
	return l


func _wait(s: float) -> void:
	for i in ceili(s * 60.0):
		await get_tree().physics_frame
