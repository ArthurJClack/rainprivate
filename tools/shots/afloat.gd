extends Node
## Everybody else on the water: build/shots/afloat_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/afloat.tscn -- [name ...]

const Sea := preload("res://src/world/sea.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Players := preload("res://src/actors/players.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const HERE := Vector3(-560.0, 0.0, 230.0)
## name: [weather, hour, s, camera, looks at (both on the boat it is about, heading only)]
const SHOTS := {
	"fishing": ["clear", 17.6, 9.0, Vector3(4.4, 1.7, -4.0), Vector3(0, 0.5, 0.8)],
	"rowing": ["clear", 8.4, 7.0, Vector3(3.6, 1.5, 3.4), Vector3(0, 0.4, 0)],
	"tour": ["clear", 15.0, 9.0, Vector3(7.0, 2.2, -5.6), Vector3(0, 0.5, 0)],
	"patrol": ["clear", 15.5, 9.0, Vector3(8.5, 2.6, -8.0), Vector3(0, 0.8, 0)],
	"stop": ["overcast", 14.0, 16.0, Vector3(7.4, 3.4, -5.4), Vector3(-1.2, 0.7, 0)],
	"chase": ["clear", 22.3, 9.0, Vector3(3.0, 3.2, 12.0), Vector3(0.0, 0.7, -3.0)],
	"swimmer": ["overcast", 13.0, 12.0, Vector3(5.0, 2.4, -6.4), Vector3(0.8, 0.3, 0)]}

var play: Node
var drive := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
var cmd := Cmd.new()
var own: Cars.Row = null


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
	play.afloat.most = 0
	play.police.stops.mood = 0.9
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 50.0
	eye.far = 12000.0
	Sea.still = false
	Sea.hold = 0.1
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SHOTS[s]
		play.weather.turn(d[0], true)
		play.weather.hold(d[1])
		get_viewport().disable_3d = true
		play.police.amnesty()
		for r: Cars.Row in play.cars.rows.values():
			if Models.boat(r.model) and r.at.x < -330.0:
				play.cars.remove(r.id)
		play.players.mine().put(HERE + Vector3(14, -1.2, 0))
		var t0 := Time.get_ticks_msec()
		await get_tree().create_timer(0.6).timeout
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 25_000:
			await get_tree().process_frame
		var r: Cars.Row = await _stage(s)
		t0 = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < float(d[2]) * 1000.0:
			_hold(s, r)
			await get_tree().physics_frame
		get_viewport().disable_3d = false
		var end := Time.get_ticks_msec() + 3500
		while Time.get_ticks_msec() < end:
			_hold(s, r)
			var xf: Transform3D = play.fleet.drawn(r.id)
			var flat := Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), Vector3(xf.origin.x, 0.1, xf.origin.z))
			eye.look_at_from_position(flat * (d[3] as Vector3), flat * (d[4] as Vector3))
			eye.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/afloat_%s.png" % s)
		print("  afloat_%s  %.1f m/s" % [s, r.vel.length()])
		if play.players.mine().mode == Body.Mode.RIDE:
			play.players.mine().put(HERE)
	Game.to_menu()
	await get_tree().process_frame
	get_tree().quit()


func _unit() -> Object:
	for u: Object in play.police.units:
		if u.force.afloat():
			u.ask = 9999.0
			return u
	return null


func _patrol(at: Vector3) -> Object:
	var u := _unit()
	play.police._man(u, play.afloat.boat("shearwater", at, 0.0, 0))
	return u


func _own(model: String) -> void:
	own = play.cars.add(model, 1, HERE - Vector3.UP * float(Models.row(model).shape.ride), 0.0)
	own.sec = 0
	var me: Body = play.players.mine()
	while own.car == null:
		await get_tree().physics_frame
	me.put(own.xf() * (Models.seats(model)[0].out as Vector3) + Vector3.DOWN * 0.7)
	await get_tree().create_timer(1.6).timeout
	cmd.buttons = Cmd.B.ENTER
	await get_tree().create_timer(0.2).timeout
	cmd.buttons = 0
	while me.mode != Body.Mode.RIDE or me.way_t < 1.0:
		await get_tree().physics_frame


func _stage(s: String) -> Cars.Row:
	drive.throttle = 0.0
	match s:
		"fishing":
			var b: Object = play.afloat.launch(HERE, "fish", "mudhen")
			b.row.mate = true
			b.helm.stay = true
			b.t = 999.0
			b.row.vel = Vector3.ZERO
			return b.row
		"rowing", "tour":
			var b: Object = play.afloat.launch(HERE, "row" if s == "rowing" else "tour", "sculpin" if s == "rowing" else "kittiwake")
			b.row.mate = true
			b.helm.to = HERE + Vector3(-60, 0, -300)
			return b.row
		"patrol":
			var u := _patrol(HERE)
			await get_tree().create_timer(0.5).timeout
			play.police.flotilla._head(u, HERE + Vector3(-60, 0, -400), 20.0)
			u.ask = 9999.0
			return u.row
	if s == "swimmer":
		var u := _patrol(HERE + Vector3(50, 0, 30))
		var me: Body = play.players.mine()
		me.put(HERE + Vector3(0, -1.2, 0))
		await get_tree().create_timer(1.0).timeout
		play.police._assign(u, play.police._witness(u.force, "contraband", Players.id_of(1), me, me.at(), 0, 0.8))
		return u.row
	await _own("mudhen" if s == "stop" else "nocturne")
	var u := _patrol(HERE + Vector3(26, 0, 24))
	await get_tree().create_timer(0.5).timeout
	if s == "stop":
		play.police.stops.begin(u, 1, own, "check")
		return own
	play.police._assign(u, play.police._witness(u.force, "evading", Players.id_of(1), play.players.mine(), own.at, 0, 0.9))
	return u.row


func _hold(s: String, r: Cars.Row) -> void:
	for id: int in play.police._cuff:      # nobody is taken away in the middle of a picture
		play.police._cuff[id] = minf(float(play.police._cuff[id]), 1.0)
	if s == "chase" and own != null and own.car != null:
		var d := r.at.distance_to(own.at)
		drive.throttle = 0.5 if d > 16.0 else 0.8
		own.car.light_mode = 1
