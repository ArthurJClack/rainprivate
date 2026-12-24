extends Node
## Pictures of the cameras, what they look at, and a bandana: godot --path . res://tools/shots/cameras.tscn [-- name ...], saved to build/shots/.

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Players := preload("res://src/actors/players.gd")
const Police := preload("res://src/police/police.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Cameras := preload("res://src/police/cameras.gd")
const AT := Vector3(-67, 5.05, 90)
const SHOTS := ["cameras_dome", "cameras_shop", "cameras_reader", "cameras_mask"]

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
	Clock.game_s = 9.0 * Days.DAY + (22.5 if want.has("cameras_night") else 12.0) * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	police = play.police
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	for s: String in SHOTS:
		if want.is_empty() or want.has(s):
			police.amnesty()
			await call(s.trim_prefix("cameras"))
			await _take(s)
	Game.close_world()
	get_tree().quit()


## The one of a kind closest to a place.
func _near(kind: int, at: Vector3) -> Cameras.Cam:
	var best: Cameras.Cam = null
	for c: Cameras.Cam in play.cameras.list:
		if c.kind == kind and not c.id.ends_with("_in") and (best == null or c.at.distance_to(at) < best.at.distance_to(at)):
			best = c
	return best


## Us so far from it, looking at it, with everybody's fields drawn.
func _before(c: Cameras.Cam, off: Vector3, pitch: float) -> void:
	var p := c.foot * Vector3(1, 0, 1) + Vector3.UP * (c.foot.y - (2.4 if c.kind == Cameras.K.SHOP else 0.0) + 0.3) + off
	me.put(p)
	var to := c.at - p
	_aim(atan2(-to.x, -to.z), pitch)
	await _load()
	Input.action_press(&"p_focus")
	await _wait(3.0)


func _dome() -> void:
	var c := _near(Cameras.K.CLOUD, AT)
	await _before(c, Basis(Vector3.UP, c.turn) * Vector3(4.0, 0, 13.0), 0.08)


func _shop() -> void:
	var c := _near(Cameras.K.SHOP, AT)
	await _before(c, Basis(Vector3.UP, c.turn) * Vector3(1.0, 0, 5.5), 0.05)


func _reader() -> void:
	var c := _near(Cameras.K.READER, AT)
	await _before(c, Basis(Vector3.UP, c.turn) * Vector3(1.0, 0, 13.0), 0.1)


func _mask() -> void:
	Input.action_release(&"p_focus")
	me.put(AT + Vector3(-4, 0.2, 0))
	_aim(0.4, 0.0)
	cmd.yaw = 0.4 + PI + 0.5
	cmd.aim_yaw = cmd.yaw
	await _load()
	if not play.masks.on.has(Players.id_of(1)):
		play.masks.turn()
	me.yaw = cmd.yaw
	me.look_yaw = cmd.yaw
	play.cam.fov = 30.0
	await _wait(1.5)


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
