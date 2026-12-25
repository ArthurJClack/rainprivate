extends Node
## Gas stations, chargers, the car wash, the impound lot, and what sticks to cars: build/shots/life_*.png.
##   godot --path . res://tools/shots/carlife.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const SHOTS := ["gas", "gas_night", "gas_lot", "pump", "charge", "plug", "wash", "impound", "yard", "plate", "tint", "mud", "wheel", "lean", "lumen"]

var play: Node
var me: Body
var cmd := Cmd.new()
var life: Node


func _ready() -> void:
	OS.set_environment("RAINSHADOW_STILL", "1")
	_go.call_deferred()


func _site(kind: String) -> Dictionary:
	return life.sites.filter(func(s: Dictionary) -> bool: return s.kind == kind)[0]


func _v(d: Dictionary, up: float = 0.0) -> Vector3:
	return Vector3(float(d.x), float(d.y) + up, float(d.z))


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	life = play.life
	me = play.players.mine()
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd:
		cmd.yaw = play.controls.yaw
		cmd.pitch = play.controls.pitch
		return cmd
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if want.is_empty() or want.has(s):
			cmd = Cmd.new()
			play.controls.first_person = false
			play.weather.hold(13.0)
			await _shot(s)
	get_tree().quit()


func _car(model: String, at: Vector3, yaw: float, color: int = 1) -> Object:
	for old: Object in play.cars.rows.values():
		if (old.at as Vector3).distance_to(at) < 5.0:
			play.cars.remove(old.id)
	var r: Object = play.cars.add(model, color, at, yaw)
	r.sec = 0
	return r


func _look(at: Vector3, eye: Vector3) -> void:
	me.put(eye)
	var d := at - eye - Vector3.UP * 1.6
	play.controls.yaw = atan2(-d.x, -d.z)
	play.controls.pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _out(r: Object, seat: int) -> void:
	me.put((play.cars.place(r.id, seat, 0.0).at as Vector3) + Vector3.UP * 0.05)


func _shot(s: String) -> void:
	var g := _site("gas")
	var p := _v(g.pumps[2])
	var turn := Basis(Vector3.UP, float(g.pumps[2].yaw))
	match s:
		"gas", "gas_night":
			if s == "gas_night":
				play.weather.hold(22.5)
			_car("plover", _v(g.pumps[0]) + Basis(Vector3.UP, float(g.pumps[0].yaw)) * Vector3(0, 0, 2.0), float(g.pumps[0].yaw) + PI * 0.5)
			var mid := Vector3((float(g.x0) + float(g.x1)) * 0.5, float(g.y) + 1.0, (float(g.z0) + float(g.z1)) * 0.5)
			_look(mid, Vector3(float(g.x1) + 9.0, float(g.y) + 0.3, float(g.z0) - 6.0))
		"gas_lot":
			play.weather.hold(22.5)
			_car("plover", p + turn * Vector3(0, 0, 2.2), float(g.pumps[2].yaw) + PI * 0.5)
			_look(_v(g.desk, 1.0), Vector3(float(g.x1) - 7.5, float(g.y) + 0.2, (float(g.z0) + float(g.z1)) * 0.5 - 1.0))
		"pump":
			play.controls.first_person = true
			var r := _car("overlook", p + turn * Vector3(0, 0, 2.2), float(g.pumps[2].yaw) + PI * 0.5)
			_look(p + turn * Vector3(0, 1.3, 0.6), p + turn * Vector3(2.3, 0.1, 0.9))
			await _wait(1.0)
			life.hoses[1] = {"site": life.sites.find(g), "pump": 2, "car": r.id, "l": 17.3, "on": true, "at": r.at}
		"charge", "plug":
			var c := _site("charge")
			var i := 0
			while life.broken(life.sites.find(c), i):
				i += 1
			var post: Dictionary = c.posts[i]
			var r := _car("lumen", _v(post.car), float(post.car.yaw), 2)
			await _wait(0.5)
			life._plug(1, life.sites.find(c), i, r.id)
			_look(_v(post.screen, 0.9), _v(post.car, 0.1) + Vector3(5.5, 0.1, 5.0) if s == "charge" else _v(post.screen, 0.1) + Vector3(1.6, 0, 2.2))
		"wash":
			var w := _site("wash")
			_car("timberline", _v(w.bay), float(w.bay.yaw))
			_look(_v(w.bay, 1.4), _v(w.bay) + Basis(Vector3.UP, float(w.bay.yaw)) * Vector3(3.5, 0.2, 12.0))
		"impound", "yard":
			var w := _site("impound")
			for i in (w.cars as Array).size():
				if i % 3 != 1:
					_car(["plover", "vandal", "packmule", "estate22"][i % 4], _v(w.cars[i]), float(w.cars[i].yaw), i)
			_look(_v(w.desk, 1.3), _v(w.gate, 0.2) + Basis(Vector3.UP, float(w.gate.yaw)) * (Vector3(-3.0, 0, 9.0) if s == "impound" else Vector3(0.0, 0, -4.0)))
			if s == "yard":
				_look(_v(w.cars[4], 0.8), _v(w.gate, 0.2) + Basis(Vector3.UP, float(w.gate.yaw)) * Vector3(0.0, 0, -4.0))
		_:
			var at := Vector3(-200, 4.05, 20)
			if s == "lean":
				await _lean(at)
			else:
				var r := _car("lumen" if s == "lumen" else ("plover" if s != "tint" else "raijin"), at + Vector3(4, -0.2, 0), 0.0, 0)
				if s == "tint":
					r.life.t = 3
				if s == "mud":
					r.life.m = 0.85
					r.life.b = 0.9
				await _wait(1.0)
				life.tell(r)
				match s:
					"plate": _look(r.at + Vector3(0, 0.1, 2.2), r.at + Vector3(0.9, -0.3, 4.6))
					"mud": _look(r.at + Vector3(0, 0.1, -2), r.at + Vector3(-1.8, -0.3, -5.0))
					"wheel":
						r.car.wheels[2].leak = 9.0
						r.car.wheels[2].psi_cold = 2.0
						r.car.wheels[2].flat = true
						r.life.f = 4
						r.life.erase("nospare")
						life.tell(r)
						var w: Vector3 = r.xf() * r.car.wheels[2].position
						_look(w, Vector3(w.x - 0.75, r.at.y - 0.3, w.z))
						await _wait(0.5)
						cmd.buttons = Cmd.B.USE
						play.controls.yaw += 0.9
					_: _look(r.at, r.at + Vector3(-3.6, -0.3, -4.2))
	await _wait(1.6 if s != "gas" else 5.0)
	get_viewport().disable_3d = false
	for i in 6:
		await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
		await get_tree().process_frame
	for i in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("res://build/shots/life_%s.png" % s)
	print("life_%s %s %s" % [s, me.prompt(), [me.mode, me.spot, me.aiming, me.leans(), me.look_yaw, me.yaw, me.arms.cur] if s == "lean" else ""])
	get_viewport().disable_3d = true
	for id: int in life.cables.keys():
		life._unplug(id)
	life.hoses.clear()
	life._tell_pump(1)
	if me.mode == Body.Mode.RIDE:
		me._step_down()


func _lean(at: Vector3) -> void:
	var r := _car("marquess", at + Vector3(4, -0.2, 0), 0.0, 1)
	me.arms.take("sidearm" if Body.Arms.Guns.rows.has("sidearm") else String(Body.Arms.Guns.rows.keys()[1]), 9, 20)
	me.put(at)
	await _wait(1.0)
	_out(r, 1)
	await _wait(0.5)
	me.mode = Body.Mode.RIDE
	me.ride = r.id
	me.spot = 1
	me.way_t = 1.0
	r.riders = {1: 1}
	for i in Body.Arms.SLOTS:
		if not (me.arms.carried[i] as Dictionary).is_empty() and i > 0:
			play.controls.slot = i
	cmd.slot = play.controls.slot
	cmd.buttons = Cmd.B.AIM
	play.controls.yaw = -0.35
	play.controls.pitch = 0.0
	cmd.aim_yaw = -0.35


func _wait(s: float) -> void:
	var t0 := Engine.get_physics_frames()
	while Engine.get_physics_frames() - t0 < s * 60.0:
		cmd.aim_yaw = play.controls.yaw
		cmd.aim_pitch = play.controls.pitch
		await get_tree().physics_frame
