extends Node
## The dash and the GPS of cars as one drives them: build/shots/dash_*.png. Names after -- take just those, `night` them all
## in the dark, `sheet` only every dash side by side (dash_sheet.png, no world needed).
##   godot --path . res://tools/shots/dashes.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Dash := preload("res://src/ui/dash/dash.gd")
const Face := preload("res://src/ui/dash/face.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const AT := Vector3(-67.0, 5.05, 60.0)
const TO := Vector3(170, 21.5, -250)
## name -> {car, first, night, pick (the row of places), big (text)}
const SHOTS := {
	"dash_plover": {"car": "plover"}, "dash_marquess": {"car": "marquess"}, "dash_wren": {"car": "wren", "night": true}, "dash_sleet": {"car": "sleet"}, "dash_timberline": {"car": "timberline"},
	"dash_raijin": {"car": "raijin", "night": true}, "dash_rally": {"car": "sorano160"}, "dash_patrol": {"car": "patrol", "night": true}, "dash_lumen": {"car": "lumen"},
	"dash_bus": {"car": "longliner"}, "dash_shrike": {"car": "shrike6"}, "dash_bicycle": {"car": "rainline"}, "dash_big": {"car": "estate22", "big": true},
	"dash_pick": {"car": "vandal", "pick": true}, "dash_cockpit": {"car": "overlook", "first": true}, "dash_cockpit_night": {"car": "sleet", "first": true, "night": true}}

var play: Node
var me: Body
var cmd := Cmd.new()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var want := Array(OS.get_cmdline_user_args())
	var all_night := want.has("night")
	want.erase("night")
	if want.has("sheet"):
		await _sheet(all_night)
		return
	get_tree().current_scene = null
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("halloway")
	Game.state.police.clear()
	Game.state.smuggling.clear()
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	play.cars.read_drive = func(_c: Object) -> Dictionary: return {"steer": 0.0, "throttle": 0.5, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": true}
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Dictionary = SHOTS[s]
		play.weather.hold(22.5 if all_night or o.has("night") else 13.0)
		Settings.put("hud/size", 1.6 if o.has("big") else 1.0)
		for id: int in play.cars.rows.keys():
			if (play.cars.rows[id] as Cars.Row).at.distance_to(AT) < 60.0:
				play.cars.remove(id)
		var r: Cars.Row = play.cars.add(String(o.car), 0, AT, 0.0)
		r.keep = true
		me.put(AT + Vector3(-1.6, 0.2, 0.3))
		await _load()
		me.put(r.xf() * Vector3(-1.45, 0.1, 0))
		play.controls.yaw = 0.0
		play.controls.first_person = o.has("first")
		cmd.buttons = Cmd.B.ENTER
		await _wait(0.2)
		cmd.buttons = 0
		play.crew.put(TO)
		await _wait(2.2)
		if all_night or o.has("night"):
			play.cars.act("lights")
		if r.car != null and r.car.manual():
			play.cars.act("gear_up")
		await _wait(4.0)
		if r.car != null and r.car.manual():
			play.cars.act("gear_up")
		await _wait(1.0)
		if o.has("pick"):
			play._quick(me.at())
		play.cars.act("signal_left")
		await _wait(0.4)
		get_viewport().disable_3d = false
		for i in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		get_viewport().disable_3d = true
		print("%s: riding %s, %.0f mph, %s, left %.0f, says %s" % [s, me.ride == r.id, r.vel.length() * 2.237, play.lookout.guide.next(play.lookout.left), play.lookout.left, play.gps_voice.said])
		cmd.buttons = Cmd.B.ENTER
		r.vel = Vector3.ZERO
		await _wait(0.2)
		cmd.buttons = 0
		await _wait(1.5)
	Settings.put("hud/size", 1.0)
	Game.close_world()
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _load() -> void:
	await _wait(0.6)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _sheet(night: bool) -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = Vector2i(1800, 1040)
	RenderingServer.set_default_clear_color(Color(0.10, 0.11, 0.12) if night else Color(0.45, 0.5, 0.52))
	await get_tree().process_frame
	var at := Vector2(8, 24)
	var high := 0.0
	for id: String in Face.rows():
		var d := Dash.new()
		add_child(d)
		d.model = id
		var s: Dictionary = Models.spec(id)
		d.reads.on = true
		d.reads.red = minf(float(s.drive.redline), float(s.drive.rev_limit)) if s.has("drive") else 6500.0
		d._needles = {"speed": 47.0, "revs": d.reads.red * 0.62, "fuel": 0.66, "temp": 0.5, "oil": 0.6, "volts": 0.7, "boost": 9.0, "power": 0.5, "air": 0.85, "odo": 84213.4, "trip": 12.6, "clock": 15.7 * 3600.0,
			"gear": "3" if Models.manual(id) else "D", "cog": 3, "range": 143.0, "pct": 66.0}
		d.reads.lamps = {"left": true, "low": true}
		d._things.dress(int(at.x * 7.0 + at.y), id, Face.rows()[id] if not Models.bike(id) else {})
		d.show_as(1.0, Models.color(id, 0).linear_to_srgb(), night, night, 0, 5, (s.engine.gears as Array).size() if s.has("engine") else 1)
		if at.x + d.size.x > get_window().size.x:
			at = Vector2(8, at.y + high + 24)
			high = 0.0
		d.position = at
		at.x += d.size.x + 14
		high = maxf(high, d.size.y)
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/dash_sheet.png")
	get_tree().quit()
