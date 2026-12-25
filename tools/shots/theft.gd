extends Node
## Newer cars as the player sees them: build/shots/theft_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/theft.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Gear := preload("res://src/vehicles/security/gear.gd")
const SHOTS := ["theft_scan", "theft_cloner", "theft_sweeper", "theft_garage", "theft_shop", "theft_shop_night", "theft_map"]
const QUAY := Vector3(-195, 3.85, 20)

var play: Node
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().disable_3d = true
	var want := OS.get_cmdline_user_args()
	Game.to_play("halloway")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	me.put(QUAY + Vector3(-5, 0.2, 0))
	await _load()
	for s: String in SHOTS:
		if want.is_empty() or want.has(s):
			play.police.amnesty()
			await call(s.trim_prefix("theft"))
			await _take(s)
			cmd.buttons = 0
			await _wait(0.4)
	Game.close_world()
	get_tree().quit()


func _car(model: String, sec: int, at: Vector3, yaw: float) -> Cars.Row:
	for r: Cars.Row in play.cars.rows.values():
		if r.at.distance_to(at) < 9.0:
			play.cars.remove(r.id)
	var r: Cars.Row = play.cars.add(model, 1, at, yaw)
	r.sec = sec
	await _wait(1.5)
	return r


func _gear(bits: int) -> void:
	play.theft._state.gear[play.theft.Wallet.key_of(1)] = bits
	play.theft._welcome(1)


func _yaw(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _scan() -> void:
	var r := await _car("raijin", Lock.COLD | Lock.LOCKED | 4, QUAY, 0.6)
	me.put(QUAY + Vector3(-4.5, 0.2, 5.0))
	_aim(_yaw(me.at(), r.at))
	await _wait(1.0)
	Input.action_press(&"p_focus")
	await _wait(2.0)


func _cloner() -> void:
	Input.action_release(&"p_focus")
	_gear(Gear.CLONER)
	var r := await _car("overlook", Lock.COLD | Lock.SEEN | 3, QUAY, 0.6)
	me.put((play.cars.place(r.id, 0, 0.0).at as Vector3) + Vector3.UP * 0.05)
	_aim(_yaw(me.at(), r.at))
	await _wait(0.5)
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.1)
	cmd.buttons = 0
	await _wait(3.0)
	cmd.buttons = Cmd.B.USE
	var t0 := Time.get_ticks_msec()
	while not me.beeps_now(play.cars.lock(r.id, me)) and Time.get_ticks_msec() - t0 < 12000:
		await get_tree().physics_frame


func _sweeper() -> void:
	if me.mode == Body.Mode.RIDE:
		me.fall(Vector3.ZERO, 0.1)
		await _wait(2.0)
	_gear(Gear.SWEEPER)
	var r := await _car("overlook", Lock.COLD | Lock.LOCKED | 3, QUAY, 0.6)
	r.theft.bugs = [{"kind": "puck", "hide": "arch_right", "left": 3}]
	var spot: Vector3 = r.xf() * Gear.spot("arch_right", Cars.Models.row(r.model).shape)
	var out := r.xf().basis.x * 0.65
	me.put(Vector3(spot.x + out.x, QUAY.y + 0.1, spot.z + out.z))
	_aim(_yaw(me.at(), r.at) - 0.5, -0.2)
	await _wait(3.0)


func _garage() -> void:
	var g: Node = play.garage
	Game.state.cash[play.theft.Wallet.key_of(1)] = 5000
	me.put(g.place() + Vector3(2.0, 0.1, 0.4))
	var r := await _car("overlook", 2, g.place() + Vector3(5.5, 0.05, 3.0), 0.0)
	r.used = Clock.game_s
	r.theft = {"bugs": [], "tier": 2}
	_aim(_yaw(me.at(), g.place()) + 0.25)
	await _load()
	await _wait(1.5)
	play._talk = g.id()
	g.page = ""
	g.ask("hello")
	await _wait(1.0)


func _shop() -> void:
	play._talk = 0
	me.put(play.garage.place() + Vector3(1.4, 0.1, 4.6))
	_aim(-0.42)
	await _load()
	await _wait(1.0)


func _shop_night() -> void:
	play.weather.turn("clear", true)
	play.weather.hold(23.0)
	await _shop()


func _map() -> void:
	play.weather.hold(13.0)
	var g: Node = play.garage
	me.put(g.place() + Vector3(14.0, 0.2, 0.4))
	var r := await _car("overlook", 2, g.place() + Vector3(5.5, 0.05, 3.0), 0.0)
	play.theft.make_own(1, r)
	play.hud.big.open(Vector2(me.at().x, me.at().z))
	play.hud.big.zoom = 2.6
	await _wait(1.5)


func _aim(yaw: float, pitch: float = -0.12) -> void:
	play.controls.yaw = yaw
	play.controls.pitch = pitch
	cmd.yaw = yaw
	cmd.aim_yaw = yaw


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
