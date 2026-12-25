extends Node
## Every kind of weather and the hours of a day: build/shots/weather_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/weather.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const STREET := Vector3(-79.0, 5.3, 200.0)
const PIER := Vector3(-226.0, 3.9, 96.0)
## name: [weather, hour, where, yaw, pitch, in a car]
const SHOTS := {
	"clear": ["clear", 13.0, STREET, 0.3, 0.02], "overcast": ["overcast", 13.0, STREET, 0.3, 0.02],
	"drizzle": ["drizzle", 11.0, STREET, 0.3, 0.02], "downpour": ["downpour", 13.0, STREET, 0.3, -0.12],
	"fog": ["fog", 9.0, STREET, 0.3, 0.02], "windstorm": ["windstorm", 14.0, STREET, 0.3, 0.05],
	"dawn": ["clear", 7.0, STREET, -1.4, 0.05], "dusk": ["clear", 18.9, Vector3(-226, 3.9, 96), 1.45, 0.05],
	"night": ["clear", 23.0, STREET, 0.3, 0.10], "night_rain": ["downpour", 23.0, STREET, 0.3, -0.05],
	"night_fog": ["fog", 23.0, STREET, 0.3, 0.02], 
	"lamp": ["clear", 23.0, Vector3.ZERO, 0.6, -0.05], "lamp_rain": ["downpour", 23.0, Vector3.ZERO, 0.6, -0.05],
	"road_rain": ["downpour", 23.0, Vector3(-67.0, 5.3, 150.0), 0.0, -0.08], "road_wet": ["overcast", 23.0, Vector3(-67.0, 5.3, 150.0), 0.0, -0.08],
	"road_cars": ["downpour", 22.0, Vector3(-76.0, 5.3, 122.0), 0.0, -0.08],
	"snow": ["snow", 12.0, STREET, 0.3, 0.02],
	"sky_clear": ["clear", 15.0, PIER, 1.7, 0.45], "sky_gray": ["overcast", 15.0, PIER, 1.7, 0.45], "sky_dusk": ["clear", 18.6, PIER, 1.5, 0.35],
	"sky_dawn": ["overcast", 7.1, PIER, -2.6, 0.35], "sky_storm": ["windstorm", 15.0, PIER, 1.7, 0.45], "sky_night": ["clear", 23.0, PIER, 2.4, 0.45],
	"in_car": ["downpour", 13.0, Vector3(-67.0, 5.05, 96.0), 0.0, 0.0, true]}          # last: nobody gets out again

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
	var want := OS.get_cmdline_user_args()
	var last := Vector3.INF
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SHOTS[s]
		play.weather.turn(d[0], true)
		if s == "snow":                # as it would be high up: the street has no such height
			play.weather.values.cold = -50.0
			play.weather.snow_line = -50.0
		play.weather.hold(d[1])
		if d.size() > 5:
			var r: Object = play.cars.add("marquess", 1, d[2], d[3])
			await _wait(1.0)
			me.put(r.xf() * Vector3(-1.45, 0.1, 0))
			await _wait(0.6)
			cmd.buttons = Cmd.B.ENTER
			await _wait(0.2)
			cmd.buttons = 0
			await _wait(2.5)
			play.controls.first_person = true
		elif last != d[2]:
			last = d[2]
			me.put(d[2] if d[2] != Vector3.ZERO else _lamp())
		get_viewport().disable_3d = true
		await _load()
		get_viewport().disable_3d = false
		var end := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < end:
			play.controls.yaw = d[3]
			play.controls.pitch = d[4]
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/weather_%s.png" % s)
		print("  weather_%s" % s)
	play.weather.kept.clear()
	get_tree().quit()


## In the light of the street lamp nearest to STREET.
func _lamp() -> Vector3:
	var best := Vector3.INF
	for i: int in play.things.by_id["lamp"].all:
		var at: Vector3 = play.props.home[i] * Vector3(0.6, 0.2, -0.9)
		if at.distance_to(STREET) < best.distance_to(STREET):
			best = at
	return best


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
