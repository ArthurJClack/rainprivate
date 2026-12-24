extends Node
## Plays the waterfront on foot for a few seconds at several spots and saves what the camera sees: build/shots/foot_*.png.
##   godot --path . res://tools/shots/onfoot.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Textures := preload("res://src/render/texture_sets.gd")
## name -> [feet, camera yaw, pitch, night, {move, buttons, stance, first}, frames to run]
const SPOTS := {
	"foot_quay": [Vector3(-226, 3.9, 96), 0.35, -0.08, false, {}, 40],
	"foot_run": [Vector3(-79.6, 5.3, 100), 0.0, -0.1, false, {"move": Vector2(0, 1), "buttons": 1}, 50],
	"foot_neon": [Vector3(43.4, 13.3, 118), 0.25, -0.02, true, {"move": Vector2(0, 1), "buttons": 32}, 40],
	"foot_first": [Vector3(43.4, 13.3, 118), 0.1, -0.05, true, {"first": true}, 40],
	"foot_face": [Vector3(-226, 3.9, 96), 2.6, -0.05, false, {"gesture": 1}, 40],
	"foot_market": [Vector3(-250, 3.9, -140), 1.57, -0.05, false, {}, 40],
	"foot_under": [Vector3(-172, 3.9, 60), 0.05, -0.02, false, {"stance": 1}, 40]}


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
	var want := OS.get_cmdline_user_args()
	for s: String in SPOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SPOTS[s]
		var o: Dictionary = d[4]
		var me = play.players.mine()
		var hold: Vector3 = d[0]
		me.put(hold)
		me.velocity = Vector3.ZERO
		if s != "foot_face":
			me.yaw = d[1]
		play.controls.yaw = d[1]
		play.controls.pitch = d[2]
		play.controls.first_person = o.get("first", false)
		play.weather.hold(1.0 if d[3] else 13.0)
		play.players.read_input = func() -> Cmd: return Cmd.new()
		get_viewport().disable_3d = true
		await get_tree().create_timer(0.8).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		me.put(hold)
		play.players.read_input = func() -> Cmd:
			var c := Cmd.new()
			c.move = o.get("move", Vector2.ZERO)
			c.buttons = int(o.get("buttons", 0)) | (Cmd.B.FIRST if o.get("first", false) else 0)
			c.stance = o.get("stance", 0)
			c.gesture = o.get("gesture", 0)
			c.yaw = d[1]
			c.pitch = d[2]
			return c
		for i in int(d[5]):
			await get_tree().process_frame
		get_viewport().disable_3d = false
		for i in 12:                   # the sky's light takes a few frames to follow
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		var p: Vector3 = me.at()
		print("shot %s, %d draws, mode %d at %.1f %.2f %.1f" % [s, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), me.mode, p.x, p.y, p.z])
	Game.close_world()
	get_tree().quit()
