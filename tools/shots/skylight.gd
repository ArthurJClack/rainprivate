extends Node
## Roof windows of attics (src/crime/skylights.gd): build/shots/sky_*.png, from under it, from out on the roof and from behind the house.
##   godot --path . res://tools/shots/skylight.tscn -- side barn

const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Plan := preload("res://src/interiors/plan.gd")

var play: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	var want := Array(OS.get_cmdline_user_args())
	Game.to_play("waterfront")
	Clock.game_s = 9.0 * Days.DAY + 17.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	var me: Body = play.players.mine()
	for form: String in want if not want.is_empty() else ["side", "barn"]:
		for r: Rooms.Room in play.interiors.all:
			if r.of.is_empty() or not r.of.has("loft") or r.of.loft.form != form or play.skylights.of_room(r.of, Plan.make(r.of)).is_empty():
				continue
			me.put(r.spot([float(r.of.door), 0.1, 1.5]))
			while not play.skylights.rows.has(r):
				await get_tree().process_frame
			await _load()
			var x: Dictionary = play.skylights.rows[r]
			var out := Basis(Vector3.UP, x.yaw) * Vector3.BACK      # down the slope
			var side := Basis(Vector3.UP, x.yaw) * Vector3.RIGHT
			play.hud.visible = false
			me.put(x.in - out * 0.0)
			await _load()
			await _look("sky_%s_in" % form, (x.in as Vector3) - out * 1.6 + side * 0.9 + Vector3.UP * 1.45, x.mid)
			play.skylights._turn(r, "open")
			me.put(x.out)
			await _wait(1.2)
			await _look("sky_%s_out" % form, (x.out as Vector3) + out * 0.6 + side * 2.6 + Vector3.UP * 1.9, (x.mid as Vector3) + Vector3.UP * 0.6)
			await _look("sky_%s_far" % form, (x.mid as Vector3) + out * 13.0 + side * 5.0 + Vector3.UP * 2.5, x.mid)
			play.skylights._turn(r, "shut")
			Clock.game_s = 9.0 * Days.DAY + 21.0 * Days.H
			await _wait(1.5)
			await _look("sky_%s_night" % form, (x.mid as Vector3) + out * 9.0 + side * 4.0 + Vector3.UP * 3.0, x.mid)
			Clock.game_s = 9.0 * Days.DAY + 17.0 * Days.H
			print("%s: %s" % [form, r.id])
			break
	Game.quit(0)


func _look(name_: String, from: Vector3, to: Vector3) -> void:
	var cam := Camera3D.new()
	play.world.add_child(cam)
	cam.fov = 70.0
	cam.near = 0.05
	cam.look_at_from_position(play.world.from_world(from.x, from.y, from.z), play.world.from_world(to.x, to.y, to.z))
	cam.make_current()
	await _wait(0.6)
	cam.make_current()
	get_viewport().disable_3d = false
	Engine.time_scale = 0.05
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % name_)
	Engine.time_scale = 1.0
	get_viewport().disable_3d = true
	cam.queue_free()


func _load() -> void:
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
