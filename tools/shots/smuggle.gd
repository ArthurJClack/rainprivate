extends Node
## Smuggling as the player sees it: build/shots/smuggle_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/smuggle.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const SHOTS := ["smuggle_pier", "smuggle_trunk", "smuggle_bed", "smuggle_buyer", "smuggle_stop"]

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
	Game.to_play("waterfront")
	Game.state.police.clear()
	Game.state.smuggling.clear()
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	var pier := Vector3(-238.0, 3.76, 284.5)
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		for r: Dictionary in play.runs.runs.duplicate():
			play.runs._drop(r, "over")
		play.runs._restock(true)
		var on_pier := s in ["smuggle_pier", "smuggle_trunk", "smuggle_bed"]
		me.put(pier + Vector3(-3.4, 0.2, 2.0) if on_pier else Vector3(-64.5, 5.2, 20))
		await _load()
		if on_pier:
			play.runs._state["offers"] = [["smokes", 4, 280, 0], ["geoduck", 3, 455, 2], ["pistols", 2, 700, 4]]
			var c: Runs.Contact = play.runs.skipper()
			if s == "smuggle_pier":
				await _aim(_yaw(me.at(), c.at))
				await _wait(1.0)
				play.runs.ask(c.id, -1)
				play._talk = c.id
			else:
				var r := await _car("marquess" if s == "smuggle_trunk" else "timberline", pier, -PI * 0.5)
				play.runs._take(1, play.runs._state.offers[0])
				_fill(r, "smokes", 3)
				me.put(r.xf() * (Loads.behind(r.model) + Vector3(-1.0, 0.1, 0.1)))
				await _aim(_yaw(me.at(), r.xf() * Vector3(0.1, 0, 1.6)), -0.52)
				play.loads.open_lid(r.id, 60.0)
			await _wait(1.2)
		elif s == "smuggle_buyer":
			play.runs._state["offers"] = [["smokes", 4, 280, 0]]
			play.runs._take(1, play.runs._state.offers[0])
			var r: Dictionary = play.runs.runs[-1]
			var van: Cars.Row = play.cars.rows[int(r.van)]
			me.put(van.xf() * Vector3(-0.9, 0.2, 5.4))
			await _load()
			_fill(van, "smokes", 2)
			play.loads.open_lid(van.id, 60.0)
			var c: Runs.Contact = play.runs.contacts[Runs.id_of(int(r.id))]
			await _aim(_yaw(me.at(), van.xf() * Vector3(0.6, 0, 2.0)), -0.2)
			play.runs.ask(c.id, -1)
			await _wait(1.4)
		else:
			var r := await _car("plover", Vector3(-67, 5.05, 8.0), 0.0)
			_fill(r, "geoduck", 3)
			var p := await _car("patrol", Vector3(-66.8, 5.05, 18.5), 0.0)
			p.npc = true
			var u: Object = play.police.units[0]
			play.police._lose(u)
			play.police._man(u, p)
			me.put(r.xf() * Vector3(-1.45, 0.1, 0))
			await _wait(0.4)
			cmd.buttons = Cmd.B.ENTER
			await _wait(0.2)
			cmd.buttons = 0
			await _wait(2.5)
			play.police.stops.begin(u, 1, r, "speeding")
			await _aim(PI * 0.9)
			for i in 400:
				await _wait(0.05)
				if u.stop != null and u.stop.looks:
					break
			await _wait(1.0)
		play.job_hud._left = 0.0
		play.job_hud.queue_redraw()
		await _take(s)
	Game.close_world()
	get_tree().quit()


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
	print("%s: %s" % [s, JSON.stringify(play.runs.job)])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
