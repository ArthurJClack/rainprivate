extends Node
## Plays a scene from buttons and pedals and films it, sound and all, to see how things move and not just how they look:
##   godot --path . --write-movie build/film/walk.avi --fixed-fps 30 res://tools/shots/film.tscn -- walk
## Frames before the line "film from <n>" are the world loading. tools/film.py runs it and cuts the film into a sheet.

const Cmd := preload("res://src/actors/cmd.gd")
const Models := preload("res://src/vehicles/models.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Trailer := preload("res://src/vehicles/towing/trailer.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const B := Cmd.B
const STREET := Vector3(49.6, 13.4, 118.0)
## name -> {at, yaw, pitch, car, night, weather, acts: [[s, what is held], ...]}. On foot: move, b (buttons), stance, yaw (turned
## to over the act), first. In a car: gas, brake, steer, hand. `pulls` is a trailer behind the car, `load` what gets winched onto
## it; `tow` in an act: "load" starts the winch, "snap" tears the trailer off.
const SCENES := {
	"walk": {"at": Vector3(43.4, 13.3, 118), "yaw": 0.0, "pitch": -0.12, "acts": [[0.8, {}], [1.5, {"move": Vector2(0, 1), "b": B.WALK}], [1.4, {"move": Vector2(0, 1)}], [1.2, {"move": Vector2(0, 1), "b": B.SPRINT}], [0.7, {}],
		[0.8, {"move": Vector2(0, -1)}], [0.8, {"move": Vector2(1, 0)}], [0.8, {"move": Vector2(-1, 0)}], [0.6, {}], [0.2, {"b": B.JUMP}], [1.0, {}]]},
	"turn": {"at": Vector3(49.6, 13.4, 118), "yaw": 0.0, "pitch": -0.15, "cam": 0.9, "acts": [[0.5, {"b": B.AIM}], [1.0, {"b": B.AIM, "yaw": 1.6}], [0.4, {"b": B.AIM}], [1.0, {"b": B.AIM, "yaw": 0.0}], [2.5, {}]]},
	"first": {"at": Vector3(43.4, 13.3, 118), "yaw": 0.0, "pitch": -0.1, "acts": [[0.4, {"first": true}], [1.4, {"first": true, "move": Vector2(0, 1), "b": B.WALK}], [1.4, {"first": true, "move": Vector2(0, 1)}], [1.4, {"first": true, "move": Vector2(0, 1), "b": B.SPRINT}], [0.2, {"first": true, "b": B.JUMP}], [1.0, {"first": true}]]},
	"skid": {"at": STREET, "yaw": 0.0, "pitch": -0.3, "car": "kite", "dry": true, "acts": [[0.3, {}], [3.4, {"gas": 1.0}], [0.9, {"steer": 0.5, "hand": 1.0}], [1.5, {"hand": 1.0}], [1.6, {}]]},
	"hydrant": {"at": Vector3(54.0, 13.4, 118.0), "yaw": -0.35, "pitch": -0.17, "car": "plover", "dry": true, "acts": [[0.3, {}], [5.0, {"gas": 0.6}], [1.5, {}]]},
	"rain": {"at": STREET, "yaw": 0.0, "pitch": -0.17, "car": "wren", "weather": "downpour", "first": true, "acts": [[0.4, {}], [4.0, {"gas": 0.7}], [1.4, {"brake": 0.8}]]},
	"tow": {"at": STREET, "yaw": 0.0, "pitch": -0.2, "car": "timberline", "pulls": "landing", "dry": true, "acts": [[0.5, {}], [5.0, {"gas": 0.6}], [1.2, {"brake": 0.6}], [1.5, {"gas": 0.7}], [0.1, {"tow": "snap"}], [1.5, {}]]},
	"winch": {"at": STREET, "yaw": 0.0, "pitch": -0.2, "car": "timberline", "pulls": "dovetail", "load": "wren", "dry": true, "acts": [[0.5, {}], [0.1, {"tow": "load"}], [7.0, {}]]},
	"street": {"at": Vector3(43.4, 13.3, 118), "yaw": 0.25, "pitch": -0.04, "busy": 1.0, "acts": [[8.0, {}]]}}

var _hold: Dictionary = {}
var _yaw := 0.0


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	var name_ := OS.get_cmdline_user_args()[0]
	var s: Dictionary = SCENES[name_]
	Game.to_play("waterfront")
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	var play := get_tree().current_scene
	if not s.has("busy"):
		play.town.set_busy(0.0)
	var me = play.players.mine()
	# Without a graphics card a picture takes a second: smaller, and only the frames that end up in the sheet.
	var step := maxi(int(OS.get_environment("FILM_STEP")), 1)
	if step > 1:
		get_window().content_scale_size = Vector2i(768, 432)
	get_viewport().disable_3d = true
	play.weather.hold(1.0 if s.get("night", false) else 13.0)
	if s.has("dry"):
		play.weather.turn("clear", true)
		play.weather.wet = 0.0
		play.weather.pools = 0.0
	if s.has("weather"):
		play.weather.turn(String(s.weather), true)
	var enter := [false]
	play.players.read_input = func() -> Cmd:
		var c := Cmd.new()
		c.move = _hold.get("move", Vector2.ZERO)
		c.buttons = int(_hold.get("b", 0)) | (B.FIRST if play.controls.first_person else 0) | (B.ENTER if enter[0] else 0)
		c.stance = int(_hold.get("stance", 0))
		c.gesture = int(_hold.get("gesture", 0))
		c.yaw = _yaw
		c.pitch = play.controls.pitch
		c.aim_yaw = _yaw
		c.aim_pitch = c.pitch
		return c
	play.cars.read_drive = func(_c: Object) -> Dictionary:
		return {"steer": _hold.get("steer", 0.0), "throttle": _hold.get("gas", 0.0), "brake": _hold.get("brake", 0.0), "handbrake": _hold.get("hand", 0.0), "clutch": 0.0, "keys": true}
	me.put(s.at)
	_yaw = float(s.yaw)
	me.yaw = _yaw
	play.controls.yaw = _yaw
	play.controls.pitch = float(s.pitch)
	var t0 := Time.get_ticks_msec()
	for i in 20:
		await get_tree().process_frame
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		me.put(s.at)
		await get_tree().process_frame
	var row: Object = null
	var bed: Object = null
	var load_: Object = null
	if s.has("car"):
		if s.has("pulls"):                 # what the last film left standing there
			for old in play.cars.rows.values():
				if old.at.distance_to(s.at) < 60.0:
					play.cars.remove(old.id)
		row = play.cars.add(s.car, 0, s.at, _yaw)
		if s.has("pulls"):
			var turned := Basis(Vector3.UP, _yaw)
			bed = play.cars.add(s.pulls, 0, (s.at as Vector3) + turned * (Pull.hook(Models.row(s.car).shape, 1.0) - Trailer.cup_of(Models.row(s.pulls))), _yaw)
			var l := Towing.Link.new()
			l.kind = Towing.BALL
			l.by = row.id
			l.what = bed.id
			play.cars.towing.link(l)
			if s.has("load"):
				load_ = play.cars.add(s.load, 2, bed.at + turned * Vector3(0, 0, float(Models.row(s.pulls).shape.back) + 3.5), _yaw)
		me.put(s.at + Vector3(-1.5, 0.1, 0.5))
		for i in 20:
			await get_tree().process_frame
		for i in 200:
			enter[0] = i % 40 < 20
			await get_tree().process_frame
			if me.mode == 9 and me.way_t >= 1.0:
				break
		enter[0] = false
	play.controls.first_person = bool(s.get("first", false))
	get_viewport().disable_3d = false
	for i in 8:
		await get_tree().process_frame
	var start := Engine.get_process_frames()
	print("film from %d" % start)
	for a: Array in s.acts:
		_hold = a[1]
		if _hold.has("first"):
			play.controls.first_person = bool(_hold.first)
		if _hold.get("tow", "") == "snap":
			play.cars.towing.cut(bed.id, "snap")
		elif _hold.get("tow", "") == "load":
			var l := Towing.Link.new()
			l.what = load_.id
			play.cars.towing._load(l, bed, load_)
			play.cars.towing.link(l)
		var from := _yaw
		var n := int(float(a[0]) * 30.0)
		var shifted := -99
		for i in n:
			if _hold.has("yaw"):
				_yaw = lerp_angle(from, float(_hold.yaw), float(i + 1) / n)
			if row == null:
				play.controls.yaw = _yaw + float(s.get("cam", 0.0))
			elif row.car.manual() and i - shifted > 24 and (row.car.rpm() > 5500.0 or row.car.gear_now() == 0):
				play.cars.act("gear_up")
				shifted = i
			get_viewport().disable_3d = (Engine.get_process_frames() - start) % step != 0
			await get_tree().process_frame
	print("film to %d" % Engine.get_process_frames())
	Game.close_world()
	get_tree().quit()
