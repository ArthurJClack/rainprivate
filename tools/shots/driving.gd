extends Node
## Gets into cars in the waterfront, drives them for a few seconds and saves what the camera sees: build/shots/drive_*.png.
##   godot --path . res://tools/shots/driving.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Controls := preload("res://src/view/controls.gd")
const AT := Vector3(49.6, 13.4, 118.0)
## name -> {car, night, first, back (looking behind), turn (camera), pitch, way (0..1: stop halfway in), steer, throttle, s}
const SHOTS := {
	"drive_prompt": {"car": "wren", "way": 0.0, "turn": -1.2, "pitch": -0.25},
	"drive_menu": {"car": "marquess", "throttle": 0.4, "s": 2.5, "pad": true, "hold": "p_wheel"},
	"drive_door": {"car": "plover", "way": 0.62, "turn": 2.3, "pitch": -0.12},
	"drive_get_in": {"car": "kite", "way": 0.38, "turn": 0.9, "pitch": -0.1},
	"drive_chase": {"car": "sleet", "throttle": 0.7, "s": 4.0},
	"drive_side": {"car": "timberline", "throttle": 0.3, "s": 2.0, "turn": 1.4, "pitch": -0.05},
	"drive_cockpit": {"car": "wren", "throttle": 0.6, "s": 3.0, "first": true},
	"drive_wheel": {"car": "vandal", "throttle": 0.4, "s": 2.5, "first": true, "pitch": -0.42, "steer": 0.25},
	"drive_night": {"car": "sorano160", "throttle": 0.6, "s": 4.5, "night": true},
	"drive_night_in": {"car": "packmule", "throttle": 0.5, "s": 3.0, "night": true, "first": true}}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 30
	Game.to_play("waterfront")
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	play.town.set_busy(0.0)
	var want := OS.get_cmdline_user_args()
	get_viewport().disable_3d = true
	var press := [0]
	play.players.read_input = func() -> Cmd:
		var c := Cmd.new()
		c.buttons = int(press[0])
		c.yaw = play.controls.yaw
		c.pitch = play.controls.pitch
		return c
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Dictionary = SHOTS[s]
		var me = play.players.mine()
		press[0] = 0
		me.put(AT + Vector3(-1.5, 0.1, 0.5))
		play.weather.hold(1.0 if o.get("night", false) else 13.0)
		var t0 := Time.get_ticks_msec()
		await get_tree().create_timer(0.8).timeout
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		for other: int in play.cars.rows.keys():        # whatever is parked there by now
			if other != play.cars.mine() and (play.cars.rows[other].at as Vector3).distance_to(AT) < 9.0:
				play.cars.remove(other)
		var row = play.cars.add(o.car, 0, AT, 0.0)
		me.put(AT + Vector3(-1.5 if s != "drive_prompt" else 1.5, 0.1, 0.5))
		await get_tree().create_timer(0.6).timeout
		play.controls.first_person = o.get("first", false)
		play.controls.yaw = 0.0
		play.cars.read_drive = func(_c: Object) -> Dictionary:
			return {"steer": o.get("steer", 0.0), "throttle": o.get("throttle", 0.0), "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": true}
		press[0] = Cmd.B.ENTER if s != "drive_prompt" else 0
		var until := float(o.get("way", 1.0))
		for i in 400:
			await get_tree().physics_frame
			if me.mode == 9 and me.way_t >= until or i > 5 and press[0] == 0:
				break
		press[0] = 0
		if o.has("way"):
			get_tree().paused = true
		else:
			for i in 10:
				await get_tree().physics_frame
			if o.get("night", false):
				play.cars.act("lights")
			var top := 0
			for i in int(float(o.get("s", 1.0)) * 60.0):
				await get_tree().physics_frame
				if row.car.manual() and (top == 0 and i > 30 or row.car.rpm() > 5500.0 and row.car.gear_now() == top):
					top += 1
					play.cars.act("gear_up")
		if o.has("turn"):
			play.controls.yaw = float(o.turn)
		if o.has("pitch"):
			play.controls.pitch = float(o.pitch)
		get_viewport().disable_3d = false
		if o.has("way"):
			play.process_mode = Node.PROCESS_MODE_ALWAYS
			play.cars.process_mode = Node.PROCESS_MODE_PAUSABLE
			play.players.process_mode = Node.PROCESS_MODE_PAUSABLE
		Controls.pad = o.get("pad", false)
		if o.has("hold"):
			Input.action_press(o.hold)
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		print("shot %s, %d draws, mode %d way %.2f, %.1f m/s, gear %d" % [s, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), me.mode, me.way_t, row.vel.length(), row.car.gear_now()])
		if OS.has_environment("SAY"):
			print("spot %s high %s ride %s row %s vac %s; mine %s ours %s frozen %s asleep %s running %s rpm %d sel %d thr %.2f fps %d" % [me.spot, me.way_high, me.ride, row.id, row.riders, play.cars.mine(), play.cars.ours(row), row.car.freeze, row.car.asleep, row.car.drivetrain.running, row.car.rpm(), row.car.selector, row.car.throttle_input, Engine.get_frames_per_second()])
		if o.has("hold"):
			Input.action_release(o.hold)
		get_tree().paused = false
		get_viewport().disable_3d = true
		play.cars.remove(row.id)
		for i in 5:
			await get_tree().physics_frame
	Game.close_world()
	get_tree().quit()
