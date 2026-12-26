extends Node
## Rain on glass, metal, stone, wood and leaves, from close by: build/shots/rain_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/rain.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const CAR := Vector3(-67.0, 5.05, 96.0)
## name: [weather, hour, where we stand, camera, what it looks at]. No camera: from our own eyes, at the wheel; then: m/s, yaw, pitch.
const SHOTS := {
	"puddle": ["downpour", 13.0, Vector3(-79, 5.3, 200), Vector3(-73.5, 6.4, 196), Vector3(-70.0, 4.9, 191)],
	"walk": ["downpour", 13.0, Vector3(-79, 5.3, 206), Vector3(-78.6, 6.6, 200), Vector3(-77.6, 5.0, 194)],
	"awning": ["rain", 13.0, Vector3(-79, 5.3, 150), Vector3(-76.0, 7.4, 152), Vector3(-80.0, 5.2, 141)],
	"wall": ["downpour", 13.0, Vector3(-79, 5.3, 206), Vector3(-77.8, 6.7, 199.5), Vector3(-82.0, 6.6, 195)],
	"street": ["downpour", 13.0, Vector3(-79, 5.3, 206), Vector3(-72.0, 6.8, 200), Vector3(-67.0, 6.0, 120)],
	"pier": ["downpour", 13.0, Vector3(-226, 3.9, 96), Vector3(-224, 5.4, 97), Vector3(-230, 3.7, 93)],
	"hood": ["downpour", 13.0, Vector3(-79, 5.3, 206), Vector3(-65.0, 6.7, 92.6), Vector3(-67.0, 5.8, 95.0)],
	"door": ["downpour", 13.0, Vector3(-79, 5.3, 206), Vector3(-64.6, 6.5, 97.2), Vector3(-67.0, 6.0, 96.2)],
	"shop": ["downpour", 13.0, Vector3(-79, 5.3, 206), Vector3(-62.6, 6.7, 191), Vector3(-57.0, 6.5, 188.0)],
	"shop_night": ["downpour", 22.5, Vector3(-79, 5.3, 206), Vector3(-62.6, 6.7, 191), Vector3(-57.0, 6.5, 188.0)],
	"night": ["downpour", 22.5, Vector3(-79, 5.3, 206), Vector3(-72.0, 6.8, 200), Vector3(-67.0, 6.4, 120)],
	"night_door": ["downpour", 22.5, Vector3(-79, 5.3, 206), Vector3(-64.6, 6.5, 97.2), Vector3(-67.0, 6.0, 96.2)],
	"sit": ["downpour", 13.0, CAR, null, 0.0, 0.0, 0.0],
	"side": ["downpour", 13.0, CAR, null, 0.0, 1.2, -0.05],
	"sit_night": ["downpour", 22.5, CAR, null, 0.0, 0.0, 0.0],
	"fast": ["downpour", 13.0, CAR, null, 22.0, 0.0, 0.0]}

var play: Node
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	OS.set_environment("RAINSHADOW_STILL", "1")
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 12000.0
	play.world.add_child(cam)
	var car: Object = play.cars.add("marquess", 1, CAR, 0.0)
	var want := OS.get_cmdline_user_args()
	var seated := false
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SHOTS[s]
		play.weather.turn(d[0], true)
		play.weather.hold(d[1])
		if d[3] == null and not seated:
			seated = true
			me.put(car.xf() * Vector3(-1.45, 0.1, 0))
			await _wait(1.6)
			cmd.buttons = Cmd.B.ENTER
			await _wait(0.2)
			cmd.buttons = 0
			await _wait(2.5)
			play.controls.first_person = true
			cam.clear_current(true)
		elif d[3] != null:
			me.put(d[2])
			_look(cam, d)              # rain.gd maps the roofs round the camera, so it has to be there while we wait
		await _wait(1.5)
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
			await get_tree().process_frame
		if d[3] == null and float(d[4]) > 0.0:
			var t := 0.0
			play.cars.read_drive = func(_c: Object) -> Dictionary:
				return {"steer": 0.0, "throttle": 1.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": true}
			while car.vel.length() < float(d[4]) and t < 14.0:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
		get_viewport().disable_3d = false
		for i in 10:
			if d[3] == null:
				play.controls.yaw = d[5]
				play.controls.pitch = d[6]
			else:
				_look(cam, d)
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/rain_%s.png" % s)
		get_viewport().disable_3d = true
		print("  rain_%s, %.0f m/s" % [s, car.vel.length()])
	play.weather.kept.clear()
	get_tree().quit()


func _look(cam: Camera3D, d: Array) -> void:
	cam.look_at_from_position(play.world.from_world(d[3].x, d[3].y, d[3].z), play.world.from_world(d[4].x, d[4].y, d[4].z))
	cam.make_current()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
