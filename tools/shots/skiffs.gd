extends Node
## Boats one steers: build/shots/skiffs_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/skiffs.tscn -- [name ...]

const Sea := preload("res://src/world/sea.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## name: [weather, hour, boat, s it has been under way, throttle, steer, camera, looks at (both on the boat; "own" = through our
## own eyes, "chase" = the game's camera), sea m]
const SHOTS := {
	"skiff": ["clear", 16.5, "sculpin", 0.0, 0.0, 0.0, Vector3(3.2, 1.9, -3.0), Vector3(0, 0.1, 0), 0.1],
	"work": ["clear", 16.5, "mudhen", 0.0, 0.0, 0.0, Vector3(3.6, 2.4, 4.0), Vector3(0, 0.2, 0), 0.1],
	"work_bow": ["overcast", 13.0, "mudhen", 0.0, 0.0, 0.0, Vector3(3.4, 1.9, -4.4), Vector3(0, 0.2, 0), 0.1],
	"runabout": ["clear", 15.0, "kittiwake", 0.0, 0.0, 0.0, Vector3(4.6, 2.6, -4.6), Vector3(0, 0.3, 0), 0.1],
	"runabout_in": ["clear", 15.0, "kittiwake", 0.0, 0.0, 0.0, Vector3(1.6, 2.9, 3.4), Vector3(0, 0.5, -0.6), 0.1],
	"fast": ["clear", 15.0, "nocturne", 0.0, 0.0, 0.0, Vector3(6.2, 3.0, -6.6), Vector3(0, 0.3, 0), 0.1],
	"fast_in": ["clear", 15.0, "nocturne", 0.0, 0.0, 0.0, Vector3(1.9, 3.4, 5.4), Vector3(0, 0.6, 0.6), 0.1],
	"patrol": ["clear", 15.0, "shearwater", 0.0, 0.0, 0.0, Vector3(6.2, 2.8, -6.4), Vector3(0, 0.6, 0), 0.1],
	"patrol_in": ["overcast", 15.0, "shearwater", 0.0, 0.0, 0.0, Vector3(3.6, 3.4, 6.8), Vector3(0, 0.7, 0), 0.1],
	"patrol_own": ["clear", 16.0, "shearwater", 7.0, 1.0, 0.0, "own", Vector3.ZERO, 0.15],
	"rows": ["clear", 16.5, "sculpin", 6.0, 1.0, 0.0, Vector3(3.0, 1.6, -2.6), Vector3(0, 0.4, 0), 0.15],
	"runs": ["clear", 16.5, "mudhen", 7.0, 1.0, 0.0, Vector3(5.0, 2.4, 4.6), Vector3(0, 0.2, 0), 0.15],
	"flies": ["clear", 17.0, "nocturne", 7.0, 1.0, 0.25, Vector3(9.0, 3.0, 9.0), Vector3(0, 0.4, 0), 0.25],
	"bends": ["clear", 14.0, "kittiwake", 8.0, 1.0, 0.8, Vector3(9.0, 9.0, 14.0), Vector3(0, 0.0, 2.0), 0.15],
	"chase": ["overcast", 14.0, "kittiwake", 7.0, 1.0, 0.0, "chase", Vector3.ZERO, 0.2],
	"own": ["clear", 16.0, "mudhen", 7.0, 1.0, 0.0, "own", Vector3.ZERO, 0.15],
	"own_oars": ["clear", 16.0, "sculpin", 6.3, 1.0, 0.0, "own", Vector3.ZERO, 0.1],
	"own_fast": ["clear", 16.0, "nocturne", 7.0, 1.0, 0.0, "own", Vector3.ZERO, 0.2],
	"docks": ["clear", 16.0, "kittiwake", 0.0, 0.0, 0.0, "dock", Vector3.ZERO, 0.15],
	"night": ["clear", 22.5, "kittiwake", 5.0, 0.6, 0.0, Vector3(5.0, 2.6, -5.4), Vector3(0, 0.3, 0), 0.15]}
const OUT_THERE := Vector3(-520.0, 0.0, 230.0)

var play: Node
var drive := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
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
	play.players.read_input = func() -> Cmd: return cmd
	play.cars.read_drive = func(_c: Object) -> Dictionary: return drive
	play.hud.visible = false
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 52.0
	eye.far = 12000.0
	Sea.still = false
	var want := OS.get_cmdline_user_args()
	var me: Body = play.players.mine()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SHOTS[s]
		play.weather.turn(d[0], true)
		play.weather.hold(d[1])
		Sea.hold = d[8]
		get_viewport().disable_3d = true
		var r: Cars.Row = null
		if d[6] is String and d[6] == "dock":
			me.put(Vector3(-266.0, 1.5, 69.0))
		else:
			r = play.cars.add(d[2], 1, OUT_THERE + Vector3(0, -float(Models.row(d[2]).shape.ride), 0), PI * 0.5 + 0.6)
			r.sec = 0
			me.put(OUT_THERE + Vector3(3, 0.4, 0))
		var t0 := Time.get_ticks_msec()
		await get_tree().create_timer(1.0).timeout
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 25_000:
			await get_tree().process_frame
		if r != null and (float(d[3]) > 0.0):
			await _in(me, r)
			play.controls.first_person = d[6] is String and d[6] == "own"
			drive.throttle = d[4]
			t0 = Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < float(d[3]) * 1000.0:
				drive.steer = float(d[5]) if Time.get_ticks_msec() - t0 > float(d[3]) * 550.0 else 0.0
				await get_tree().physics_frame
			if float(d[1]) > 20.0:
				r.car.light_mode = 1
		get_viewport().disable_3d = false
		var end := Time.get_ticks_msec() + 3500
		while Time.get_ticks_msec() < end:
			if d[6] is Vector3:
				var xf: Transform3D = play.fleet.drawn(r.id)
				var flat := Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin)
				eye.look_at_from_position(flat * (d[6] as Vector3), flat * (d[7] as Vector3))
				eye.make_current()
			elif d[6] == "dock":
				eye.look_at_from_position(play.world.from_world(-262.0, 6.5, 92.0), play.world.from_world(-284.0, 0.5, 74.0))
				eye.make_current()
			else:
				eye.current = false
				play.cam.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/skiffs_%s.png" % s)
		print("  skiffs_%s  %s" % [s, "%.1f m/s, bow %.1f" % [r.vel.length(), rad_to_deg(asin(-r.xf().basis.z.y))] if r != null else ""])
		drive.throttle = 0.0
		drive.steer = 0.0
		if r != null:
			if me.mode == Body.Mode.RIDE:
				cmd.buttons = Cmd.B.ENTER
				await get_tree().create_timer(0.2).timeout
				cmd.buttons = 0
				await get_tree().create_timer(1.2).timeout
			play.cars.remove(r.id)
	play.weather.kept.clear()
	Sea.hold = NAN
	get_tree().quit()


func _in(me: Body, r: Cars.Row) -> void:
	var out: Vector3 = Models.seats(r.model)[0].out
	for go in 4:
		if me.mode == Body.Mode.RIDE:
			break
		me.put(r.xf() * Vector3(out.x, -1.2, out.z))
		await get_tree().create_timer(0.8).timeout
		cmd.buttons = Cmd.B.ENTER
		await get_tree().create_timer(0.3).timeout
		cmd.buttons = 0
		await get_tree().create_timer(0.3).timeout
	var t0 := Time.get_ticks_msec()
	while me.way_t < 1.0 and Time.get_ticks_msec() - t0 < 5000:
		await get_tree().physics_frame
