extends "res://tools/shots/sewers.gd"
## The storm drain that opens on the ship canal: build/shots/outfall_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/outfall.tscn -- [name ...]

const Outfall := preload("res://src/world/outfall.gd")
const Sea := preload("res://src/world/sea.gd")
const Models := preload("res://src/vehicles/models.gd")
## name -> [the eye, from the middle of the opening, on its walkways, what it looks at, how wet the streets are, h of the day, m the tide stands at, a boat at the float]
const VIEWS := {
	"outfall_boat": [Vector3(26.0, 0.6, 24.0), Vector3(-1.0, 0.5, 0.0), 0.4, 14.0, 0.4, true],
	"outfall_front": [Vector3(3.5, 1.6, 12.0), Vector3(-0.8, 0.6, 0.0), 0.4, 14.0, 0.2, true],
	"outfall_flood": [Vector3(-7.0, 1.7, 10.0), Vector3(0.0, -0.4, 1.0), 1.0, 15.0, -0.4, false],
	"outfall_out": [Vector3(-0.9, 1.6, -9.0), Vector3(0.6, 1.0, 4.0), 0.4, 14.0, 0.4, true],
	"outfall_stairs": [Vector3(-23.0, 5.6, -4.0), Vector3(-8.0, 1.0, 2.5), 0.4, 11.0, 0.4, true],
	"outfall_low": [Vector3(20.0, 1.2, 11.0), Vector3(8.0, -1.0, 1.0), 0.4, 14.0, -1.7, true],
	"outfall_night": [Vector3(5.0, 1.0, 13.0), Vector3(-1.5, 0.6, 0.0), 0.6, 22.5, 0.4, true],
	"outfall_deck": [Vector3(4.5, 1.7, 1.2), Vector3(16.0, -2.0, 2.4), 0.4, 14.0, 0.6, true],
	"outfall_far": [Vector3(-60.0, 7.0, 70.0), Vector3(0.0, 0.0, 0.0), 0.4, 14.0, 0.4, true],
}


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("halloway")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.3)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	var r: Dictionary = play.sewers.list.filter(func(x: Dictionary) -> bool: return x.has("mouth"))[0]
	var at := Vector3(float(r.x), float(r.y), float(r.mouth.z))
	var cam := Camera3D.new()
	play.world.add_child(cam)
	me.put(at + Vector3(-9.0, 0.1, 1.1))
	await _until(func() -> bool: return Streamer.idle(), 30.0)
	var mid := Outfall.middle(r)
	var model := "kittiwake"
	var wide := float(Models.row(model).shape.width)
	var boat: Object = play.cars.add(model, 1, mid + Vector3(0.0, 0.6 - float(Models.row(model).shape.ride), Outfall.FLOAT.size.y * 0.5 + 0.2 + wide * 0.5), -PI * 0.5)
	for s: String in VIEWS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = VIEWS[s]
		get_viewport().disable_3d = true
		play.weather.hold(o[3])
		Sewers.hold = o[2]
		Sea.hold = o[4]
		me.put(at + (Vector3(-9.0, 0.1, 1.1) if s != "outfall_deck" else Vector3(-4.0, 0.1, 1.1)))
		cam.global_position = play.world.from_world(at.x + o[0].x, at.y + o[0].y, at.z + o[0].z)
		cam.look_at(play.world.from_world(at.x + o[1].x, at.y + o[1].y, at.z + o[1].z))
		cam.fov = 62.0
		cam.make_current()
		await _frames(150)
		get_viewport().disable_3d = false
		await _frames(16)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		print("  ", s, " me ", me.at(), " boat ", boat.at, " sea ", Sea.level)
	get_tree().quit()
