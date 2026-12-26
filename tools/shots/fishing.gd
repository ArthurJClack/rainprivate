extends Node
## Fishing, gas at the docks and cases in the water: build/shots/fishing_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/fishing.tscn -- [name ...]

const Sea := preload("res://src/world/sea.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Fishing := preload("res://src/world/fishing.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const S := Fishing.S
## name: [hour, where: dock, boat or stand, what is on, state, camera and what it looks at (from us: x right, y up, z back; "game" =
## the game's own camera with its HUD)]
const SHOTS := {
	"stand": [15.0, "stand", "", -1, Vector3(-1.6, 1.9, 1.4), Vector3(0.5, 0.7, -1.0)],
	"wait": [18.5, "dock", "", S.WAIT, Vector3(1.9, 1.7, 1.6), Vector3(0.0, 1.1, -2.5)],
	"fight": [16.0, "dock", "coho", S.FIGHT, Vector3(1.8, 1.5, -1.0), Vector3(0.1, 1.3, -0.3)],
	"coho": [16.0, "dock", "coho", S.UP, Vector3(1.6, 1.5, -1.9), Vector3(0.0, 1.5, -0.8)],
	"rockfish": [12.0, "dock", "rockfish", S.UP, Vector3(1.0, 1.7, -1.7), Vector3(0.0, 1.8, -1.0)],
	"flounder": [12.0, "dock", "flounder", S.UP, Vector3(1.0, 1.7, -1.7), Vector3(0.0, 1.8, -1.0)],
	"kelp": [12.0, "dock", "kelp", S.UP, Vector3(1.0, 1.7, -1.7), Vector3(0.0, 1.8, -1.0)],
	"boot": [12.0, "dock", "boot", S.UP, Vector3(1.0, 1.7, -1.7), Vector3(0.0, 1.8, -1.0)],
	"boat": [17.5, "boat", "lingcod", S.UP, Vector3(3.0, 1.9, -2.6), Vector3(0.0, 0.9, -0.3)],
	"game": [17.0, "dock", "chinook", S.FIGHT, "game", Vector3.ZERO],
	"own": [17.0, "dock", "chinook", S.FIGHT, "own", Vector3.ZERO],
	"cases": [15.0, "cases", "", -1, Vector3(3.6, 2.4, 3.2), Vector3(1.2, 0.0, 0.4)],
	"edge": [15.0, "pump", "", -1, Vector3(-5.5, 1.5, -5.5), Vector3(0.0, -0.1, 0.0)],
	"gangway": [15.0, "pump", "", -1, Vector3(-9.0, 2.2, 0.6), Vector3(-22.0, 1.6, 1.4)],
	"float": [11.0, "pump", "", -1, Vector3(-16.0, 5.0, 12.0), Vector3(0.0, 0.0, 2.0)],
	"pump": [15.0, "pump", "", -1, Vector3(-1.8, 1.9, -1.2), Vector3(0.4, 0.8, 0.8)]}
const OUT_THERE := Vector3(-520.0, 0.0, 230.0)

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
	play.players.read_input = func() -> Cmd: return cmd
	play.cars.read_drive = func(_c: Object) -> Dictionary: return {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
	me = play.players.mine()
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 52.0
	eye.far = 12000.0
	Sea.still = false
	Sea.hold = 0.1
	var f: Fishing = play.fishing
	f._of(1).rod = true
	f._tell(1)
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SHOTS[s]
		play.weather.turn("clear", true)
		play.weather.hold(d[0])
		get_viewport().disable_3d = true
		var r := await _place(d[1])
		var yaw := cmd.yaw
		play.controls.yaw = yaw
		play.controls.pitch = -0.12
		play.controls.first_person = d[4] is String and d[4] == "own"
		play.hud.visible = d[4] is String
		var l: Fishing.Line = null
		if int(d[3]) >= 0:
			f.take(1)
			f._use(1, yaw)
			await _wait(1.0)
			l = f.lines.get(1)
			if l == null:
				print("  no line at %s" % me.at())
				continue
			l.fish = d[2]
			l.lb = float(Fishing.table.fish[d[2]].lb[1]) * 0.8 if d[2] != "" else 0.0
			l.s = d[3]
			l.t = 9999.0
		get_viewport().disable_3d = false
		var end := Time.get_ticks_msec() + 4000
		while Time.get_ticks_msec() < end:
			if l != null and l.s == S.FIGHT:
				l.pull = 0.66
				l.far = 9.0
				l.turn = 9.0
				l.runs = true
				l.held = false
			var on: Vector3 = play.world.from_world(me.at().x, me.at().y, me.at().z)
			var turn := Basis(Vector3.UP, yaw)
			if r != null:
				var xf: Transform3D = play.fleet.drawn(r.id)
				on = xf.origin
				turn = Basis(Vector3.UP, xf.basis.get_euler().y)
			if d[4] is Vector3:
				eye.look_at_from_position(on + turn * (d[4] as Vector3), on + turn * (d[5] as Vector3))
				eye.make_current()
			else:
				play.controls.yaw = yaw
				eye.current = false
				play.cam.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/fishing_%s.png" % s)
		print("  fishing_%s  %s" % [s, me.at()])
		f._off(1)
		if r != null:
			me.put(Vector3(-262.0, 1.3, 70.0))
			play.cars.remove(r.id)
	Sea.hold = NAN
	play.weather.kept.clear()
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _place(where: String) -> Cars.Row:
	var d: Dictionary = play.fishing.docks[0]
	var at := Vector3(float(d.x), 1.2, float(d.z))
	var r: Cars.Row = null
	cmd.yaw = PI
	match where:
		"stand":
			var c: Dictionary = Fishing.stands([d])[0]
			at = Vector3(float(c.x), 1.2, float(c.z))
		"pump":
			var c: Dictionary = Cars.Berths.pumps([d])[0]
			at = Vector3(float(c.x), 1.2, float(c.z))
		"dock":
			for k in 24:               # wherever there is room between the boats
				var e := 1.0 if k % 2 == 0 else -1.0
				me.put(at + Vector3((k / 2 - 5.5) * 0.078 * float(d.long), 0.0, e * (float(d.wide) * 0.5 - 0.5)))
				await _wait(0.4)
				cmd.yaw = PI if e > 0.0 else 0.0
				if play.fishing.at_stand(me) < 0 and play.fishing.spot(me, cmd.yaw) != Vector3.INF:
					break
			at = me.at()
		"boat", "cases":
			at = OUT_THERE
			r = play.cars.add("mudhen", 1, at - Vector3.UP * float(Models.row("mudhen").shape.ride), 0.6)
			r.sec = 0
			me.put(at + Vector3(4, -1, 0))
	if r == null:
		me.put(at)
	var t0 := Time.get_ticks_msec()
	await _wait(1.0)
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 25_000:
		await get_tree().process_frame
	if r != null:
		me.put(r.xf() * (Models.seats(r.model)[0].out as Vector3) + Vector3.DOWN * 0.7)
		await _wait(1.0)
		cmd.buttons = Cmd.B.ENTER
		await _wait(0.2)
		cmd.buttons = 0
		await _wait(3.0)
		cmd.yaw = 0.6
		if where == "cases":
			for g: String in ["geoduck", "pistols", "smokes"]:
				play.loads.put_in(play.loads.make(g, me.at(), 0.0), r.id)
			cmd.yaw = 0.6 - PI * 0.5
			for i in 2:
				Net.calls.send(&"overboard", 0, 1)
				await _wait(1.0)
	return r
