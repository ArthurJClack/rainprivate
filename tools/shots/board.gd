extends Node
## Pictures of thieves by the till: build/shots/board_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/board.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Board := preload("res://src/crime/board.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## name -> [kind of shop, number of it, m from the picture, m beside it, m over it]
const SHOTS := {"board_near": ["clothes", 0, 0.55, 0.12, 0.22], "board_till": ["books", 0, 1.3, 0.35, 0.5], "board_records": ["records", 0, 1.5, -0.5, 0.55], "board_staff": ["tools", 0, 2.3, 0.7, 0.75]}

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _look(top: String, pants: String, hat: String, covered: bool, taped: bool) -> Array:
	return [Color(top).to_rgba32(), Color(pants).to_rgba32(), Color(hat).to_rgba32(), covered, taped]


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.police, Game.state.stores]:
		d.clear()
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.weather.hold(20.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	var board: Board = play.board
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = SHOTS[s]
		var list: Array = play.vault.all.filter(func(q: Vault.Place) -> bool: return q.kind == o[0] and not q.room.of.is_empty())
		if list.is_empty():
			print("no %s here, but %s" % [o[0], play.vault.all.map(func(q: Vault.Place) -> String: return q.kind)])
			continue
		var p: Vault.Place = list[int(o[1])]
		Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
		get_viewport().disable_3d = true
		me.put(p.room.spot([float(p.room.of.door), -1.3]) + Vector3.UP * 0.3)
		board.shown[p.i] = [_look("7a7d82", "2c3448", "2b2b2e", true, false), _look("a32626", "33496e", "20304a", false, true)]
		for i in 900:
			await get_tree().process_frame
			if p.room.ready and i > 20:
				break
		_put(p.room.door)
		await _load()
		var at: Array = Board.where(p, 0)
		var f := Basis(Vector3.UP, float(at[1]))
		var foot: Vector3 = at[0]
		var eye := foot + f * Vector3(float(o[3]), float(o[4]), float(o[2]))
		var cam := Camera3D.new()
		play.world.add_child(cam)
		cam.fov = 55.0
		cam.near = 0.05
		cam.make_current()
		cam.look_at_from_position(play.world.from_world(eye.x, eye.y, eye.z), play.world.from_world(foot.x, foot.y + 0.1, foot.z))
		me.put(p.room.spot([float(p.room.of.door), -0.9]) + Vector3.UP * 0.1)
		play.hud.visible = false
		cam.make_current()
		await _wait(1.5)
		cam.make_current()
		await _take(s)
		print("%s: %s" % [s, p.room.of.name])
		board.shown.erase(p.i)
		cam.queue_free()
	Game.quit(0)


## Somebody behind the counter.
func _put(door: int) -> void:
	var folk: Node = play.residents
	var l: Object = folk.lives[5]
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	l.nook = []
	var s := Days.Step.new()
	s.act = Days.Act.WORK
	s.place = door
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.plan = [s, l.plan[-1]] as Array[Days.Step]
	l.k = 0
	folk._arrive(l)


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
