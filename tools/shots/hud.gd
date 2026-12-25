extends Node
## The HUD in the game: build/shots/hud_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/hud.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Police := preload("res://src/police/police.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const SHOTS := ["hud_walk", "hud_drive", "hud_chase", "hud_map", "hud_map_near", "hud_map_all", "hud_big_text", "hud_menu", "hud_pad", "hud_pad_car"]
const Controls := preload("res://src/view/controls.gd")

var play: Node
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("halloway")
	Game.state.police.clear()
	Game.state.smuggling.clear()
	Clock.game_s = 9.0 * Days.DAY + 17.4 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s) or s == "hud_menu":
			continue
		Settings.put("hud/size", 1.5 if s == "hud_big_text" else 1.0)
		play.crew.put(Vector3.INF)
		var c: Police.Case = null
		if s in ["hud_walk", "hud_pad"]:
			me.put(Vector3(-79.0, 5.3, 200.0))
			await _load()
			await _aim(0.3)
		else:
			var r := await _car("marquess", Vector3(-67.0, 5.05, 96.0), 0.0)
			if s != "hud_chase":
				play.runs._drop(play.runs.runs[0], "over") if not play.runs.runs.is_empty() else null
				play.runs._state["offers"] = [["smokes", 4, 280, 2]]
				play.runs._take(1, play.runs._state.offers[0])
				_fill(r, "smokes", 3)
				_fill(r, "geoduck", 1)
			me.put(r.xf() * Vector3(-1.45, 0.1, 0))
			await _load()
			cmd.buttons = Cmd.B.ENTER
			await _wait(0.2)
			cmd.buttons = 0
			await _wait(2.5)
			await _aim(0.0)
			if s in ["hud_chase", "hud_big_text"]:
				for i in 2:
					var p := await _car("patrol", Vector3(-73.0 + i * 6.0, 5.05, 74.0 + i * 38.0), 0.4)
					p.npc = true
					p.windows |= Cars.BEACON
				var desc: Dictionary = Police.Minds.worn(Players.id_of(1)).duplicate()
				desc.erase("face")
				desc.hat = "blue beanie"
				c = play.police.book.report({"what": "robbery", "x": -80.0, "y": 5.0, "z": 120.0, "desc": desc, "car": {"model": r.model, "color": r.color}}, Police.now())
				c.level = 2
				play.police.book.sighted(c, Players.id_of(1), me.at(), Vector3(0, 0, -9), Police.now())
				await _wait(0.6)
				play.hud.radio.lines.clear()
				play.hud.radio.hear("DISPATCH", "Caller says robbery, 1st Avenue near Cedar Street.")
				play.hud.radio.hear("UNIT 2", "I've got them, 1st Avenue near Madrona Street, heading north!")
			await _wait(0.6)
		if s in ["hud_map", "hud_map_near", "hud_map_all"]:
			play.crew.put(Vector3(170, 21.5, -250))
			await _wait(1.6)
			play.hud.big.open(Vector2(30, -40) if s == "hud_map" else Vector2(-60, 130))
			play.hud.big.zoom = 0.9 if s == "hud_map" else (0.115 if s == "hud_map_all" else 2.6)
			await _wait(0.4)
		if s.begins_with("hud_pad"):
			_lb(true)
			await _wait(0.8)
		await _take(s)
		if s.begins_with("hud_pad"):
			_lb(false)
			Controls.pad = false
		play.hud.big.shut()
		if c != null:
			c.why = "over"
			play.police._end(c, false)
		if me.ride != 0:
			cmd.buttons = Cmd.B.ENTER
			await _wait(0.2)
			cmd.buttons = 0
			await _wait(2.0)
	Settings.put("hud/size", 1.0)
	Game.close_world()
	if want.is_empty() or want.has("hud_menu"):
		Game.to_menu()
		await _wait(1.0)
		get_tree().current_scene.open(&"options")
		get_tree().current_scene.pick = 2
		await _take("hud_menu")
	get_tree().quit()


func _lb(down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_LEFT_SHOULDER
	e.pressed = down
	Input.parse_input_event(e)


func _yaw(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _car(model: String, at: Vector3, yaw: float) -> Cars.Row:
	for id: int in play.cars.rows.keys():
		if (play.cars.rows[id] as Cars.Row).at.distance_to(at) < 7.5:
			play.cars.remove(id)
	var r: Cars.Row = play.cars.add(model, 1, at, yaw)
	await _wait(1.0)
	return r


func _fill(r: Cars.Row, goods: String, n: int) -> void:
	for i in n:
		var l: Loads.Load = play.loads.make(goods, r.at + Vector3(0, 3, 0), 0.0)
		if l != null:
			play.loads.put_in(l, r.id)


func _aim(yaw: float, pitch: float = -0.12) -> void:
	play.controls.yaw = yaw
	play.controls.pitch = pitch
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
	print(s)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
