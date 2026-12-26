extends Node
## What hangs on and stands before the fronts of buildings and in the yards of houses: build/shots/front_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/fronts.tscn -- [porch_hood ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
# row of data/props.json: m to its side, before it, how one looks
const SHOTS := {"porch_hood": [1.6, -3.6, 0.08], "fire_landing": [3.0, -4.0, 0.35], "cafe_set": [1.0, -2.2, -0.25], "dock_door": [2.0, -6.0, 0.05], "dock_door_small": [-1.5, -5.0, 0.05], "lobby_canopy": [2.0, -6.5, 0.18], "back_step": [0.6, -3.0, -0.05], "shop_step": [0.8, -3.2, -0.1],
	"home_mailbox": [0.7, -1.9, -0.25], "garden_shed": [1.8, -4.2, 0.0], "veg_bed": [1.5, -2.6, -0.3], "wash_line": [1.6, -3.8, 0.0], "wood_rack": [1.2, -3.2, -0.12], "grill": [0.8, -2.2, -0.3], "fire_pit": [1.5, -3.0, -0.3],
	"trampoline": [1.6, -4.0, -0.05], "kiddie_pool": [0.9, -2.2, -0.45], "lawn_chair": [0.9, -2.2, -0.35], "garden_gnome": [0.3, -1.3, -0.7], "birdbath": [0.5, -1.7, -0.35], "compost": [0.8, -2.4, -0.3],
	"hose_reel": [0.5, -1.8, -0.4], "lawn_mower": [0.8, -1.9, -0.45], "rain_barrel": [0.6, -2.0, -0.3]}
const COUNT := 4

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	Game.to_play("halloway")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	for kind: String in SHOTS:
		if not want.is_empty() and not want.has(kind):
			continue
		var there: Array = play.props.list.filter(func(p: Array) -> bool: return p[0] == kind)
		for n in COUNT:
			var p: Array = there[(n * 2 + 1) * there.size() / (COUNT * 2)]
			var foot := Vector3(p[1], p[2], p[3])
			var b := Basis(Vector3.UP, float(p[4]))
			var from: Array = SHOTS[kind]
			var at := foot + b * Vector3(from[0], 0.0, from[1])
			if kind == "fire_landing":
				at.y = foot.y + 0.1
				at = foot + b * Vector3(0.9, 0.1, 0.1) if n % 2 == 1 else at + Vector3.DOWN * 3.5
			else:
				at.y += 0.2 if kind != "lobby_canopy" else -2.8
			me.put(at)
			play.weather.hold(13.0)
			play.controls.first_person = true
			var to := foot + Vector3.UP * 1.0 if n % 2 == 0 or kind != "fire_landing" else foot + b * Vector3(-1.0, 0.0, 0.0)
			var yaw := atan2(at.x - to.x, at.z - to.z)
			play.controls.yaw = yaw
			play.controls.pitch = float(from[2]) if kind != "fire_landing" or n % 2 == 0 else -0.3
			cmd.yaw = yaw
			cmd.aim_yaw = yaw
			await _load()
			await _wait(0.8)
			for k in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://build/shots/front_%s_%d.png" % [kind, n])
			var hit: Dictionary = play.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(play.world.from_world(at.x, foot.y + 2.0, at.z), play.world.from_world(at.x, foot.y - 3.0, at.z), 1))
			print(kind, " ", n, " ground against its foot ", hit.position.y - play.world.from_world(foot.x, foot.y, foot.z).y if not hit.is_empty() else NAN)
	Game.close_world()
	get_tree().quit()


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
