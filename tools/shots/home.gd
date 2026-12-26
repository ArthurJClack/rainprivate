extends Node
## The safehouse as the player sees it, and the State Patrol's curb: build/shots/home_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/home.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Police := preload("res://src/police/police.gd")
# name, where one stands in the room, what one looks at
const SHOTS := {
	"home_wake": [[2.6, 0.1, -5.4], [-3.0, 0.8, -7.0]],
	"home_bed": [[-3.2, 0.1, -5.6], [-4.6, 0.6, -7.4]],
	"home_locker": [[-1.6, 0.1, -6.4], [-1.6, 1.1, -8.0]],
	"home_sofa": [[0.6, 0.1, -4.6], [-4.4, 0.9, -2.2]],
	"home_bench": [[1.9, 0.1, -5.6], [0.9, 1.5, -8.4]],
	"home_kitchen": [[1.4, 0.1, -2.2], [5.4, 0.8, -5.2]],
	"home_door": [[-0.6, 0.1, -5.6], [0.4, 0.8, 0.0]],
	"home_front": [[5.0, 0.1, 9.0], [0.0, 1.5, 0.0]],
	"home_csp": [],
}

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var room: Rooms.Room = play.home.room
	var want := OS.get_cmdline_user_args()
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		play.weather.hold(13.0)
		var at := Vector3(-199.5, 3.9, 412.0)
		var to := Vector3.ZERO
		if s == "home_csp":
			for u: Police.Unit in play.police.units:
				if not u.post.is_empty():
					to = u.row.at
					at = to + Vector3(4.2, 0.2, 7.0)
		else:
			at = room.spot(SHOTS[s][0])
			to = room.spot(SHOTS[s][1])
		me.put(at)
		await _load()
		await _aim(cmd, atan2(at.x - to.x, at.z - to.z))
		await _wait(0.8)
		await _take(s)
	Game.close_world()
	get_tree().quit()


func _aim(cmd: Cmd, yaw: float) -> void:
	play.controls.yaw = yaw
	play.controls.pitch = -0.05
	cmd.yaw = yaw
	cmd.aim_yaw = yaw
	await _wait(0.3)


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _take(s: String) -> void:
	get_viewport().disable_3d = false
	Engine.time_scale = 0.05
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
	Engine.time_scale = 1.0
	get_viewport().disable_3d = true
	print(s)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
