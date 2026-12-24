extends Node
## The first hour: the ferry, its scenes, the pause menu: build/shots/story_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/story.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Intro := preload("res://src/story/intro.gd")
# name: [step or "", where we stand, what we look at, s to wait, camera or null for ours]
const SHOTS := {
	"ferry": ["deck", Vector3(-481, 3.9, 136.5), Vector3(-450, 5, 136.0), 1.0, [Vector3(-360, 15, 40), Vector3(-455, 6, 140)]],
	"stern": ["deck", Vector3(-481, 3.9, 136.5), Vector3(-450, 5, 136.0), 1.0, [Vector3(-528, 12, 118), Vector3(-470, 7, 141)]],
	"wake": ["deck", Vector3(-481, 3.9, 136.5), Vector3(-452, 4.6, 135.0), 1.5, null],
	"found": ["found", Vector3(-460.5, 3.9, 134.0), Vector3(-455.0, 5.0, 134.0), 6.0, null],
	"ike": ["ashore", Vector3(-229.5, 3.9, 121.5), Vector3(-217.6, 4.6, 119.0), 4.0, null],
	"shout": ["shout", Vector3.ZERO, Vector3.ZERO, 5.0, null],
	"phone": ["over", Vector3(-219.0, 3.9, 128.0), Vector3(-226.0, 5.0, 160.0), 2.0, null],
	"pause": ["deck", Vector3(-481, 3.9, 136.5), Vector3(-452, 4.6, 135.0), 1.0, null],
	"page": ["deck", Vector3(-481, 3.9, 136.5), Vector3(-452, 4.6, 135.0), 1.0, null]}

var play: Node


func _ready() -> void:
	OS.set_environment("RAINSHADOW_STILL", "1")
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Intro.on = true
	Game.to_play("waterfront")
	Game.state.story.clear()
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.weather.turn("drizzle", true)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 55.0
	eye.far = 16000.0
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var d: Array = SHOTS[s]
		play.weather.hold(13.0)
		var g: Intro.Group = play.story.group_of("?")
		if g != null:
			play.story._to(g, d[0])
		var at: Vector3 = d[1]
		var to: Vector3 = d[2]
		if s == "shout":
			at = play.home.room.spot([2.2, 0.1, -0.4])
			to = play.home.room.spot([1.9, 1.0, -3.0])
		me.put(at)
		get_viewport().disable_3d = true
		await get_tree().create_timer(1.0).timeout
		var t0 := Time.get_ticks_msec()
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
			await get_tree().process_frame
		if g != null and s != "phone":
			play.story._to(g, d[0])
		var yaw := atan2(at.x - to.x, at.z - to.z)
		play.controls.yaw = yaw
		play.controls.pitch = -0.05
		cmd.yaw = yaw
		cmd.aim_yaw = yaw
		get_viewport().disable_3d = false
		if d[4] != null:
			eye.position = play.world.from_world(d[4][0].x, d[4][0].y, d[4][0].z)
			eye.look_at(play.world.from_world(d[4][1].x, d[4][1].y, d[4][1].z))
			eye.make_current()
		else:
			play.cam.make_current()
		if s in ["pause", "page"]:
			play.hud.hints.counts = {"walk": 1, "drive": 1, "wanted": 1, "bag": 1, "swim": 1, "home": 1}
			play.hud.pause.open()
			if s == "page":
				play.hud.pause._go("police")
		await get_tree().create_timer(float(d[3])).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/story_%s.png" % s)
		print("  story_", s)
		play.hud.pause.shut()
	Game.close_world()
	get_tree().quit()
