extends Node
## The range on Pier 42 with every gun, seen from both views, and a few moments of shooting: build/shots/gun_*.png.
##   godot --path . res://tools/shots/guns.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const H := Cmd.H
## name -> [feet, yaw, pitch, night, {gun, first, buttons, hands, stance, move, wheel, health}, frames]; hands held from half way
const WEST := PI * 0.5
const SPOTS := {
	"gun_table": [Vector3(-247.6, 3.8, 0), WEST, -0.12, false, {"gun": "harbor_9"}, 30],
	"gun_club": [Vector3(-241.0, 3.8, 3.5), WEST - 0.22, -0.02, false, {"gun": "harbor_9"}, 30],
	"gun_club_night": [Vector3(-243.5, 3.8, -3.0), WEST - 0.15, -0.02, true, {"gun": "harbor_9"}, 30],
	"gun_lanes": [Vector3(-262.0, 3.8, -4.0), WEST, -0.03, false, {"gun": "harbor_9"}, 30],
	"gun_carry": [Vector3(-252.5, 3.8, 1), 0.6, -0.05, false, {"gun": "foundry_15"}, 40],
	"gun_aim": [Vector3(-252.5, 3.8, -3), WEST, -0.03, false, {"gun": "foundry_15", "buttons": Cmd.B.AIM}, 40],
	"gun_fire": [Vector3(-252.5, 3.8, -3), WEST, -0.03, true, {"gun": "foundry_15", "buttons": Cmd.B.AIM, "hands": H.FIRE}, 12],
	"gun_first": [Vector3(-252.5, 3.8, 0), WEST, -0.02, false, {"gun": "wasp", "first": true}, 40],
	"gun_sights": [Vector3(-252.5, 3.8, -3), WEST, -0.02, false, {"gun": "harbor_9", "first": true, "buttons": Cmd.B.AIM}, 50],
	"gun_shotgun": [Vector3(-252.5, 3.8, -5), WEST + 0.1, -0.05, false, {"gun": "breakwater", "buttons": Cmd.B.AIM, "hands": H.FIRE}, 12],
	"gun_scope": [Vector3(-252.5, 3.8, 0), WEST, 0.0, false, {"gun": "timberline", "buttons": Cmd.B.AIM}, 60],
	"gun_reload": [Vector3(-252.5, 3.8, 1), WEST - 1.0, -0.05, false, {"gun": "wasp", "hands": H.RELOAD, "spent": true}, 60],
	"gun_wheel": [Vector3(-252.5, 3.8, 1), WEST, -0.05, false, {"gun": "tillicum_six", "wheel": true, "health": 40.0}, 30],
	"gun_falling": [Vector3(-258.5, 3.8, -4.5), WEST, -0.12, false, {"gun": "breakwater", "buttons": Cmd.B.AIM, "down": 3}, 30],
	"gun_lying": [Vector3(-258.5, 3.8, -4.5), WEST, -0.12, false, {"gun": "breakwater", "buttons": Cmd.B.AIM, "down": 14}, 30],
	"gun_knocked": [Vector3(-256, 3.8, 0), WEST + 0.7, -0.2, false, {"gun": "wasp", "knock": 9}, 30],
	"gun_wall": [Vector3(43.4, 13.3, 118), 1.2, 0.02, false, {"gun": "wasp", "buttons": Cmd.B.AIM, "hands": H.FIRE}, 40]}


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
	for s: String in SPOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SPOTS[s]
		var o: Dictionary = d[4]
		var me = play.players.mine()
		me.velocity = Vector3.ZERO
		me.yaw = d[1]
		for g: String in ["harbor_9", "tillicum_six", "breakwater", "wasp", "pry_bar"]:
			me.arms.take(g)
		play.controls.slot = me.arms.take(o.gun)[0]
		if o.has("spent"):
			me.arms.carried[play.controls.slot].mag = 5
		play.controls.yaw = d[1]
		play.controls.pitch = d[2]
		play.controls.first_person = o.get("first", false)
		play.weather.hold(1.0 if d[3] else 13.0)
		me.put(d[0])
		play.players.read_input = func() -> Cmd: return Cmd.new()
		get_viewport().disable_3d = true
		await get_tree().create_timer(0.8).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		me.put(d[0])
		var n := [0]
		play.combat.wounds[play.players.id_of(1)].health = o.get("health", 100.0)
		play.players.read_input = func() -> Cmd:
			var c: Cmd = play.controls.command()
			n[0] += 1
			c.move = o.get("move", Vector2.ZERO)
			c.buttons = int(o.get("buttons", 0)) | (Cmd.B.FIRST if o.get("first", false) else 0)
			c.stance = o.get("stance", 0)
			c.hands = int(o.get("hands", 0)) if int(n[0]) > 40 else 0
			return c
		get_viewport().disable_3d = false
		if o.get("wheel", false):
			Input.action_press(&"p_wheel")
		for i in int(d[5]):
			await get_tree().process_frame
		var me_id: int = play.players.id_of(1)
		if o.has("down"):
			for id: int in play.combat.range_.dummies:
				play.combat._land(me_id, id, id % 3, play.combat.range_.dummies[id].at + Vector3.UP, 130.0, true, false)
				await get_tree().process_frame
		if o.has("knock"):
			play.combat._land(me_id, me_id, 1, me.at() + Vector3(0, 1, 0), 70.0, true, false)
		for i in int(o.get("down", 0)) + int(o.get("knock", 0)):
			await get_tree().process_frame
		if int(o.get("hands", 0)) == H.FIRE:
			var c0: int = me.arms.count
			for i in 90:
				await get_tree().process_frame
				if me.arms.count != c0:
					break
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		Input.action_release(&"p_wheel")
		var p: Vector3 = me.at()
		print("shot %s, %d draws, at %.1f %.2f %.1f, %s %s, aims at %s" % [s, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), p.x, p.y, p.z, me.arms.gun(), me.arms.carried[me.arms.cur], play.controls.target])
	Game.close_world()
	get_tree().quit()
