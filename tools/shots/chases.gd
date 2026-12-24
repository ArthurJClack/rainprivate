extends Node
## Pictures of traffic stops and chases: godot --path . res://tools/shots/chases.tscn [-- name ...], saved to build/shots/.

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Players := preload("res://src/actors/players.gd")
const Police := preload("res://src/police/police.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const AT := Vector3(-67, 5.05, 90)
const SHOTS := ["chases_window", "chases_spikes", "chases_heli", "chases_beam", "chases_dog"]

var play: Node
var police: Police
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
	Clock.game_s = 9.0 * Days.DAY + (22.5 if want.has("chases_beam") else 12.0) * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	police = play.police
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	for s: String in SHOTS:
		if want.is_empty() or want.has(s):
			police.amnesty()
			await call(s.trim_prefix("chases"))
			await _take(s)
	Game.close_world()
	get_tree().quit()


func _unit(at: Vector3, yaw: float) -> Police.Unit:
	var u := police.units[0]
	var old := u.id
	police._lose(u)
	play.cars.remove(old)
	var r: Cars.Row = play.cars.add("patrol", 0, at, yaw)
	r.npc = true
	police._man(u, r)
	return u


func _sit() -> Cars.Row:
	me.put(AT + Vector3(-4, 0.2, 0))
	await _load()
	for o: Cars.Row in play.cars.rows.values():
		if o.at.distance_to(AT) < 30.0:
			play.cars.remove(o.id)
	var r: Cars.Row = play.cars.add("marquess", 2, AT, 0.0)
	me.put(r.xf() * Vector3(-1.5, 0.3, 0.0))
	await _wait(1.0)
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.3)
	cmd.buttons = 0
	await _wait(3.0)
	return r


func _window() -> void:
	var r := await _sit()
	var u := _unit(AT + Vector3(0.3, 0, 9.5), 0.0)
	await _wait(0.6)
	police.stops.begin(u, 1, r, "red_light")
	for k in 1500:
		await get_tree().process_frame
		if not police.window.is_empty():
			break
	_aim(-0.75, -0.12)
	await _wait(1.6)


func _spikes() -> void:
	me.put(AT + Vector3(-4, 0.2, 0))
	_aim(-0.6, -0.35)
	await _load()
	police.pursuit.lay(AT + Vector3(0, -0.03, -5.0), 0.0, 6.0)
	_unit(AT + Vector3(2.5, 0, -11.0), 1.2).row.windows |= 96
	await _wait(1.0)
	print(police.pursuit.strips, play.chases._strips, play.chases._strips.values().map(func(n: Node3D) -> Array: return [n.global_position, n.visible]), me.global_position)
	await _wait(1.0)


func _heli() -> void:
	me.put(AT + Vector3(-5, 0.2, 0))
	_aim(0.0, 0.42)
	await _load()
	await _air(me.at() + Vector3(4, 19, -34), me.at() + Vector3(0, 0, -8), -1.0)


func _beam() -> void:
	me.put(AT + Vector3(-5, 0.2, 0))
	_aim(0.0, 0.16)
	await _load()
	await _air(me.at() + Vector3(5, 34, -58), me.at() + Vector3(2, 0, -14), -1.0)
	await _wait(1.5)


func _air(at: Vector3, look: Vector3, _x: float) -> void:
	var b := PackedByteArray()
	b.resize(24)
	for i in 3:
		b.encode_float(i * 4, at[i])
		b.encode_float(12 + i * 4, look[i])
	Clock.tick.connect(func(_dt: float) -> void: police.pursuit.see_air(1, b))
	await _wait(1.5)


func _dog() -> void:
	me.put(AT + Vector3(-5, 0.2, 0))
	_aim(0.0, -0.1)
	await _load()
	var b := PackedByteArray()
	b.resize(17)
	var at := me.at() + Vector3(0.9, 0, -3.2)
	for i in 3:
		b.encode_float(i * 4, at[i])
	b.encode_float(12, 2.2)
	b[16] = 1
	Clock.tick.connect(func(_dt: float) -> void: police.pursuit.see_dog(1, b))
	await _wait(1.0)


func _aim(yaw: float, pitch: float) -> void:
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
