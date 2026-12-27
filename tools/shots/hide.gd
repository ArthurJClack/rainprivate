extends Node
## Places to hide in (src/crime/hideouts.gd): build/shots/hide_*.png, each from before it and from inside. Names after -- take just those:
##   godot --path . res://tools/shots/hide.tscn -- wardrobe bed sheeted dumpster lockers laundry_cart

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	var want := Array(OS.get_cmdline_user_args())
	var map := "halloway" if want.has("halloway") else "waterfront"
	Game.to_play(map)
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 20.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var hide: Node = play.hideouts
	var kinds := want.filter(func(x: String) -> bool: return x != map)
	if kinds.is_empty():
		kinds = ["wardrobe", "bed", "sheeted", "dumpster"]
	for kind: String in kinds:
		var i := -1
		if kind == "dumpster":
			i = 28000 + 5
			var x: Dictionary = hide.row(i)
			me.put((x.outs[0] as Vector3) + Vector3.UP * 0.1)
			Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
			await _load()
		else:
			for r: Rooms.Room in play.interiors.all:
				if r.of.is_empty() or not (preload("res://src/interiors/plan.gd").make(r.of).models as Array).any(func(m: Array) -> bool: return m[0] == kind):
					continue
				me.put(r.spot([float(r.of.door), 1.4]) + Vector3.UP * 0.3)
				for k in 900:
					await get_tree().process_frame
					if r.ready and k > 20:
						break
				for n: int in hide._in.get(r, []):
					var x: Dictionary = hide.row(n)
					if x.what == kind and absf(float(x.y) - r.at.y) < 0.3:
						i = n
				if i >= 0:
					break
		if i < 0:
			print("no %s" % kind)
			continue
		var x: Dictionary = hide.row(i)
		me.put((x.outs[0] as Vector3) + Vector3.UP * 0.05)
		await _load()
		me.put((x.outs[0] as Vector3) + Vector3.UP * 0.05)
		play.controls.yaw = float(x.yaw) + PI
		play.controls.pitch = -0.15
		play.police.me.heat = 1
		await _wait(0.6)
		play.police.me.heat = 1
		await _wait(0.05)
		await _take("hide_%s_out" % kind)
		cmd.buttons = Cmd.B.COVER
		await _wait(0.15)
		cmd.buttons = 0
		play.controls.yaw = float(x.yaw)
		play.controls.pitch = 0.0
		await _wait(1.5)
		print("%s: hidden %s" % [kind, me.hidden()])
		await _take("hide_%s_in" % kind)
		cmd.buttons = Cmd.B.USE
		await _wait(0.2)
		cmd.buttons = 0
	Game.quit(0)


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


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
