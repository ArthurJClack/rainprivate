extends Node
## Guns through our own eyes on the Pier 42 range: hands, sights, scopes, reloads. build/shots/eyes_*.png.
##   godot --path . res://tools/shots/eyes.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Kit := preload("res://src/combat/kit.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const H := Cmd.H
const AIM := Cmd.B.AIM
const WEST := PI * 0.5
## name -> [gun, ready-made kit, {aim, hands, from (frame hands begin), night, move, mag, turn (steps of the scope), part: {slot: id}, slide: {what: notch}, z}, frames]
const SPOTS := {
	"pistol_hip": ["harbor_9", "", {}, 40], "pistol_aim": ["harbor_9", "", {"aim": true}, 45], "pistol_dot": ["harbor_9", "close", {"aim": true}, 45], "pistol_fire": ["harbor_9", "", {"aim": true, "hands": H.FIRE, "from": 44}, 46],
	"pistol_reload": ["harbor_9", "", {"hands": H.RELOAD, "from": 20, "mag": 0}, 55], "six_hip": ["tillicum_six", "", {}, 40], "six_aim": ["tillicum_six", "", {"aim": true}, 45],
	"shot_hip": ["breakwater", "", {}, 40], "shot_aim": ["breakwater", "", {"aim": true}, 50], "shot_pump": ["breakwater", "", {"aim": true, "hands": H.FIRE, "from": 44}, 58], "shot_ghost": ["breakwater", "far", {"aim": true}, 50],
	"wasp_hip": ["wasp", "", {}, 40], "wasp_aim": ["wasp", "", {"aim": true}, 50], "wasp_near": ["wasp", "", {"aim": true, "slide": {"front": 14}}, 50], "wasp_holo": ["wasp", "close", {"aim": true, "night": true, "lit": true}, 50],
	"rifle_hip": ["foundry_15", "", {}, 40], "rifle_aim": ["foundry_15", "", {"aim": true}, 50], "rifle_ahead": ["foundry_15", "", {"aim": true, "slide": {"sight": 14}}, 50], "rifle_reload": ["foundry_15", "", {"hands": H.RELOAD, "from": 20}, 55],
	"rifle_lpvo": ["foundry_15", "far", {"aim": true, "turn": 3}, 55], "rifle_lpvo1": ["foundry_15", "far", {"aim": true}, 55], "rifle_prism": ["foundry_15", "", {"aim": true, "part": {"sight": "prism_3"}}, 55],
	"bolt_hip": ["timberline", "", {}, 40], "bolt_aim": ["timberline", "", {"aim": true}, 60], "bolt_12": ["timberline", "far", {"aim": true, "turn": 3}, 60], "bolt_work": ["timberline", "", {"hands": H.FIRE, "from": 30}, 50], "run": ["foundry_15", "", {"move": Vector2(0, 1), "run": true}, 45]}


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
	var me = play.players.mine()
	var spot := Vector3(-252.5, 3.8, -3)
	var first := true
	for s: String in SPOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SPOTS[s]
		var o: Dictionary = d[2]
		var kit := Kit.named(d[0], d[1])
		for k: String in o.get("part", {}):
			kit = Kit.with(d[0], kit, k, o.part[k])
		for k: String in o.get("slide", {}):
			kit = Kit.slid(d[0], kit, k, int(o.slide[k]))
		for i in range(1, me.arms.SLOTS):
			me.arms.carried[i] = {}
		var slot := int(me.arms.take(d[0], int(o.get("mag", -1)), -1, kit)[0])
		play.controls.slot = slot
		play.controls.yaw = WEST
		play.controls.pitch = -0.02
		play.controls.first_person = true
		play.weather.hold(1.0 if o.get("night", false) else 13.0)
		me.velocity = Vector3.ZERO
		me.yaw = WEST
		me.put(spot)
		me.arms.lit = o.get("lit", false)
		play.players.read_input = func() -> Cmd: return Cmd.new()
		if first:
			first = false
			get_viewport().disable_3d = true
			var t0 := Time.get_ticks_msec()
			await get_tree().create_timer(0.8).timeout
			while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
				await get_tree().process_frame
			me.put(spot)
			get_viewport().disable_3d = false
		var n := [0]
		play.players.read_input = func() -> Cmd:
			var c: Cmd = play.controls.command()
			n[0] += 1
			c.slot = slot
			c.move = o.get("move", Vector2.ZERO)
			c.buttons = Cmd.B.FIRST | (AIM if o.get("aim", false) else 0) | (Cmd.B.SPRINT if o.get("run", false) else 0)
			c.hands = int(o.get("hands", 0)) if int(n[0]) >= int(o.get("from", 0)) * 2 else 0
			return c
		# The picture is only drawn at the end: two physics steps to a frame.
		get_viewport().disable_3d = true
		while int(n[0]) < int(d[3]) * 2 - 6:
			await get_tree().process_frame
		if play.people.own().rig != null:
			play.people.own().rig.magnify = 0
			play.people.own().rig.turn(int(o.get("turn", 0)))
		get_viewport().disable_3d = false
		while int(n[0]) < int(d[3]) * 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/eyes_%s.png" % s)
		print("shot %s ads %.2f loaded %.2f mag %s off %s" % [s, me.arms.ads, me.arms.loaded(), me.arms.carried[slot].mag, play.feel.off])
	Game.close_world()
	get_tree().quit()
