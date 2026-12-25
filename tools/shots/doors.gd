extends Node
## Every kind of door in data/doors.json as it hangs in the city, some of them open: build/shots/door_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/doors.tscn -- [front_red ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Doors := preload("res://src/doors/doors.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const OPEN := ["front_oak", "room_door", "back_door", "glass_door"]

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
	var doors: Doors = play.players.mine().gates
	var want := OS.get_cmdline_user_args()
	var seen: Dictionary = {}
	for i in doors.list.size():
		var d: Doors.Door = doors.list[i]
		var id := String(Doors.rows.find_key(d.row))
		if seen.get(id, 0) >= 2 or not want.is_empty() and not want.has(id) or i % 7 != 0 and seen.size() < 9 and id != "steel_gate" and id != "yard_gate":
			continue
		var n: int = seen.get(id, 0)
		seen[id] = n + 1
		play.weather.hold(13.0)
		var b := Basis(Vector3.UP, d.yaw)
		var wide := float(d.row.size[0])
		var mid := d.at + b * Vector3(wide * 0.5, 0.0, 0.0)
		var at := mid + b * Vector3(-0.9, 0.05, 1.9 * maxf(wide / 1.6, 1.0))
		me.put(at)
		play.controls.first_person = true
		var yaw := atan2(at.x - mid.x, at.z - mid.z)
		play.controls.yaw = yaw
		play.controls.pitch = -0.22
		cmd.yaw = yaw
		cmd.aim_yaw = yaw
		await _load()
		if n == 1 and id in OPEN:
			doors.list[i].flags = 0
			doors.let(i, at)
			await _wait(0.9)
		await _wait(0.8)
		for k in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/door_%s_%d.png" % [id, n])
		print(id)
	Game.close_world()
	get_tree().quit()


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
