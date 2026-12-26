extends Node
## Every supplier with their cases, all over the city, and Slackwater on the phone: build/shots/supplier_*.png. Names after --
## take just those (dell, tove, ruben, pim, phone, van).
##   godot --path . res://tools/shots/suppliers.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Textures := preload("res://src/render/texture_sets.gd")

var play: Node
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().disable_3d = true
	Game.to_play("halloway")
	for d: Dictionary in [Game.state.police, Game.state.smuggling, Game.state.people]:
		d.clear()
	Game.state.smuggling["trust"] = {"?": {"skipper": 6.0, "dell": 3.0, "tove": 2.0, "ruben": 2.0}}
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.weather.hold(13.0)
	play.town.set_busy(0.0)
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	var runs: Runs = play.runs
	for sid: String in runs.suppliers:
		if not want.is_empty() and not want.has(sid) or sid == "skipper":
			continue
		var p: Dictionary = runs.suppliers[sid]
		var at := Vector3(float(p.x), float(p.y), float(p.z))
		me.put(at + Basis(Vector3.UP, float(p.yaw)) * Vector3(1.0, 0.3, -2.4))
		await _load()
		var c := runs.supplier(sid)
		var yaw := atan2(me.at().x - at.x, me.at().z - at.z)
		play.controls.yaw = yaw
		play.controls.pitch = -0.16
		cmd.yaw = yaw
		cmd.aim_yaw = yaw
		await _wait(1.2)
		runs.ask(c.id, -1)
		play._talk = c.id
		await _wait(0.8)
		print("%s: stands at %s, wants %s, %d cases, %s" % [sid, c.body.at() if c.body != null else null, at, runs._stock(p.goods[0]).size(), runs.options(c.id)])
		await _take("supplier_" + sid)
		play._talk = 0
	if want.is_empty() or want.has("phone"):
		runs._want(1)
		runs.market._state.next = 0.0
		await _wait(3.0)
		var shell: RefCounted = play.hud.phone.shell
		shell._time += 20.0
		play.hud.phone.take()
		for x: Array in [["", null], ["home", null], ["people", null], ["good", "smokes"], ["sell", "northgate"], ["order", null]]:
			if x[0] != "":
				shell.open("slackwater", x[0], x[1])
			await _wait(0.8)
			await _take("supplier_phone_" + (x[0] if x[0] != "" else "icons"))
	Game.close_world()
	get_tree().quit()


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


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
