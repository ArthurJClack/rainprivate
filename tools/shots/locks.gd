extends Node
## Locked cars as the player sees them: build/shots/lock_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/locks.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
## name: [model, lock, how: slim, smash, wire, look, seat]
const SHOTS := {
	"lock_slim": ["estate22", Lock.COLD | Lock.LOCKED | Lock.TRIED | 1, "slim"],
	"lock_smash": ["overlook", Lock.COLD | Lock.LOCKED | Lock.TRIED | 2, "smash"],
	"lock_wire": ["marquess", Lock.COLD | Lock.BAR | 1, "wire"],
	"lock_visor": ["marquess", Lock.COLD | Lock.VISOR, "seat"],
	"lock_immobilizer": ["overlook", Lock.COLD | Lock.SEEN | Lock.CAM | 3, "seat"],
	"lock_dog": ["overlook", Lock.COLD | Lock.LOCKED | Lock.DOG | Lock.CLAMP | Lock.BAR | Lock.CAM | 2, "look"]}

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
	var quay := Vector3(-195, 3.85, 20)
	me.put(quay + Vector3(-5, 0.2, 0))
	await _load()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var how: String = SHOTS[s][2]
		if me.mode == Body.Mode.RIDE:
			me.fall(Vector3.ZERO, 0.1)
			await _wait(2.0)
		var r := await _car(SHOTS[s][0], quay, PI * 0.25)
		r.sec = SHOTS[s][1]
		me.put((play.cars.place(r.id, 0, 0.0).at as Vector3) + Vector3.UP * 0.05)
		var yaw := _yaw(me.at(), r.at)
		await _aim(yaw)
		await _wait(0.4)
		match how:
			"slim":
				cmd.buttons = Cmd.B.ENTER
				await _wait(2.2)
				await _aim(yaw + 0.9, -0.15)
			"smash":
				cmd.buttons = Cmd.B.USE
				await _wait(0.1)
				cmd.buttons = 0
				await _aim(yaw + 0.9, -0.15)
				await _wait(0.5)
			"look":
				await _aim(yaw - 0.5, -0.25)
				await _wait(1.0)
			_:
				cmd.buttons = Cmd.B.ENTER
				await _wait(0.1)
				cmd.buttons = 0
				await _wait(3.0)
				if how == "wire":
					cmd.buttons = Cmd.B.USE
					await _wait(3.0)
		await _take(s)
		cmd.buttons = 0
		await _wait(0.5)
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
