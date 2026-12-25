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
const SHOTS := ["cameras_dome", "cameras_shop", "cameras_reader", "cameras_mask", "cameras_seen", "cameras_solar", "cameras_wall", "cameras_first", "cameras_mate", "cameras_big", "cameras_far", "cameras_drive", "cameras_blank"]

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
	Settings.put("hud/cams", false)      # a slow machine has enough to do until the picture is taken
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
		if c.kind == kind and not c.wall and not c.solar and not c.id.ends_with("_in") and (best == null or c.at.distance_to(at) < best.at.distance_to(at)):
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


## Us on the street with the picture of whoever sees us.
func _seen() -> void:
	Input.action_release(&"p_focus")
	var c := _near(Cameras.K.CLOUD, AT)
	me.put(c.foot + Basis(Vector3.UP, c.turn) * Vector3(-3.0, 0.3, 9.0))
	_aim(c.turn + 0.3, 0.1)
	await _load()
	await _wait(3.0)


func _small(what: String) -> Cameras.Cam:
	var best: Cameras.Cam = null
	for c: Cameras.Cam in play.cameras.list:
		if c.get(what) and (best == null or c.at.distance_to(AT) < best.at.distance_to(AT)):
			best = c
	return best


func _solar() -> void:
	Input.action_release(&"p_focus")
	var c := _small("solar")
	me.put(c.foot + Basis(Vector3.UP, c.turn) * Vector3(-1.5, 0.3, -5.0))
	_aim(c.turn + PI + 0.25, 0.28)
	await _load()
	await _wait(2.0)


func _wall() -> void:
	var c := _small("wall")
	me.put(c.foot + Vector3.DOWN * 2.2 + Basis(Vector3.UP, c.turn) * Vector3(1.0, 0, 4.5))
	_aim(c.turn, 0.1)
	await _load()
	await _wait(3.0)


func _first() -> void:
	play.controls.first_person = true
	await _seen()


func _mate() -> void:
	play.controls.first_person = false
	play.feeds.ride.watching = 1       # through our own, for want of a friend
	play.feeds.ride._wait = 1e9
	await _seen()


func _big() -> void:
	play.feeds.big = true
	await _wait(2.0)


## As it looks from the other end of the city: packed small, sent to the host and back.
func _far() -> void:
	play.feeds.big = false
	var app: Object = play.phone.apps.ridealong
	app.watching = 1
	app._wait = 1e9
	app._eyes = {1: [1, true]}
	app.wanted = true
	app.row.near = 0.0
	await _seen()
	print("stills %d, the last one %d bytes" % [app.stills, app.still.size()])


func _drive() -> void:
	play.phone.apps.ridealong.wanted = false
	play.feeds.big = false
	play.feeds.ride.watching = 0
	var c := _near(Cameras.K.READER, AT)
	await _pass(c, 40.0, 14.0)


func _blank() -> void:
	var c := _near(Cameras.K.READER, AT)
	await _pass(c, 25.0, 10.0, true)


func _pass(c: Cameras.Cam, back: float, v: float, bare: bool = false) -> void:
	var dir := -Basis(Vector3.UP, c.turn).z
	var at := c.foot - Basis(Vector3.UP, c.turn).x * 3.5 - dir * back
	me.put(at + Vector3.UP)
	await _load()
	for o: Cars.Row in play.cars.rows.values():
		if o.at.distance_to(at) < 60.0:
			play.cars.remove(o.id)
	var r: Cars.Row = play.cars.add("plover", 2, at + Vector3.UP * 0.2, c.turn)
	r.life.p = 0
	if bare:
		r.life.h = 1
		play.life.tell(r)
	me.put(r.xf() * Vector3(-1.5, 0.3, 0.0))
	await _wait(1.0)
	cmd.buttons = Cmd.B.ENTER
	await _wait(0.3)
	cmd.buttons = 0
	await _wait(4.0)
	_aim(c.turn, -0.12)
	r.car.global_position += at - r.at + Vector3.UP * 0.1
	var t := 0.0
	while t < (back - 4.0) / v:
		r.car.linear_velocity = dir * v
		await get_tree().physics_frame
		t += 1.0 / 60.0
	for i in 12:
		await get_tree().process_frame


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
	Settings.put("hud/cams", true)
	get_viewport().disable_3d = false
	Engine.time_scale = 0.3
	for i in 24 if s != "cameras_far" else 90:
		await get_tree().process_frame
	Engine.time_scale = 0.05
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
	Engine.time_scale = 1.0
	get_viewport().disable_3d = true
	Settings.put("hud/cams", false)
	print(s, " ", play.phone.apps.ridealong.stills, " stills, ", play.phone.apps.ridealong.still.size(), " bytes")


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
