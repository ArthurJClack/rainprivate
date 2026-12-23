extends Node
## Climbing, squeezing, kicking gates and pulling people out of cars, from the outside: build/shots/moves_*.png.
##   godot --path . res://tools/shots/moves.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const ROAD := Vector3(49.6, 13.4, 118.0)
const M := Body.Mode
## name -> {at, yaw, do: [[buttons, move, s] ...], till: what to stop at, more s, eye (from the player), look, car}
const SHOTS := {
	"moves_fence": {"gate": true, "eye": Vector3(6.5, 2.4, 4.5), "look": Vector3(-2, 1, 0)},
	"moves_kick": {"gate": true, "yaw": PI * 0.5, "do": [[0, Vector2(0, 1), 0.5], [Cmd.B.USE, Vector2.ZERO, 0.1]], "more": 0.03, "eye": Vector3(1.6, 1.5, 3.0), "look": Vector3(-0.6, 1.0, 0)},
	"moves_open": {"gate": true, "yaw": PI * 0.5, "do": [[0, Vector2(0, 1), 0.5], [Cmd.B.USE, Vector2.ZERO, 0.1], [0, Vector2.ZERO, 1.4], [Cmd.B.USE, Vector2.ZERO, 0.1], [0, Vector2.ZERO, 1.4], [Cmd.B.USE, Vector2.ZERO, 0.1]], "more": 1.5, "eye": Vector3(4.0, 2.0, 2.6), "look": Vector3(-1.5, 1.0, 0)},
	"moves_hang": {"wall": true, "do": [[0, Vector2(0, 1), 0.7], [Cmd.B.JUMP, Vector2(0, 1), 0.12], [0, Vector2(0, 1), 0.3]], "till": M.HANG, "more": 0.4, "eye": Vector3(2.6, 1.6, 2.6), "look": Vector3(0, 1.4, 0)},
	"moves_shimmy": {"wall": true, "do": [[0, Vector2(0, 1), 0.7], [Cmd.B.JUMP, Vector2(0, 1), 0.12], [0, Vector2(0, 1), 0.3], [0, Vector2.ZERO, 0.6], [0, Vector2(-1, 0), 0.9]], "eye": Vector3(-0.8, 1.2, 3.6), "look": Vector3(0, 1.4, 0)},
	"moves_squeeze": {"gap": true, "do": [[0, Vector2(0, 1), 1.7]], "eye": Vector3(0.3, 1.7, 3.4), "look": Vector3(0, 1.0, -1)},
	"moves_reach": {"car": true, "do": [[Cmd.B.ENTER, Vector2.ZERO, 0.1]], "tug": 0.4, "eye": Vector3(-2.8, 1.7, 2.4), "look": Vector3(0.6, 0.9, -0.2)},
	"moves_pull": {"car": true, "do": [[Cmd.B.ENTER, Vector2.ZERO, 0.1]], "tug": 0.62, "eye": Vector3(-3.4, 1.7, 1.2), "look": Vector3(0.6, 0.9, -0.2)},
	"moves_low_roof": {"car": "kite", "do": [], "tug": 0.1, "eye": Vector3(-1.6, 1.4, 1.5), "look": Vector3(0.9, 0.95, -0.2)},
	"moves_out": {"car": true, "do": [[Cmd.B.ENTER, Vector2.ZERO, 0.1]], "tug": 0.72, "eye": Vector3(-3.0, 1.7, 3.0), "look": Vector3(0.2, 0.6, 0)},
	"moves_down": {"car": true, "do": [[Cmd.B.ENTER, Vector2.ZERO, 0.1]], "tug": 0.88, "eye": Vector3(-3.0, 1.7, 3.0), "look": Vector3(0.2, 0.6, 0)},
	"moves_thrown": {"car": true, "do": [[Cmd.B.ENTER, Vector2.ZERO, 0.1]], "tug": 1.4, "eye": Vector3(-3.6, 1.9, 3.4), "look": Vector3(0.2, 0.6, 0)},
	"moves_run": {"car": true, "do": [[Cmd.B.ENTER, Vector2.ZERO, 0.1]], "tug": 5.0, "eye": Vector3(4.6, 2.2, 3.6), "look": Vector3(-3, 0.8, 0)}}

var cmd := Cmd.new()
var play: Node


func _ready() -> void:
	_go.call_deferred()


func _box(at: Vector3, size: Vector3) -> Node3D:
	var s := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	c.shape = shape
	s.add_child(c)
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	s.add_child(m)
	s.position = play.world.from_world(at.x, at.y, at.z)
	play.world.add_child(s)
	return s


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	Game.to_play("waterfront")
	Game.state.doors.clear()
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	var cam := Camera3D.new()
	cam.fov = 50
	play.world.add_child(cam)
	play.controls.first_person = false
	var gate := ROAD
	var best := INF
	for i: int in play.doors.list.size():
		var d = play.doors.list[i]
		if absf(d.at.x + 13.55) < 0.1 and play.doors.locked(i) and absf(d.at.z) < best:
			best = absf(d.at.z)
			gate = play.doors.handle(i)
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Dictionary = SHOTS[s]
		var me: Body = play.players.mine()
		var at := Vector3(-12.0, 9.2, gate.z) if o.has("gate") else ROAD
		if o.has("car"):
			at += Vector3(-1.7, 0.1, 0.3)
		get_viewport().disable_3d = true
		me.put(at + Vector3.UP * 0.2)
		cmd = Cmd.new()
		cmd.yaw = float(o.get("yaw", -PI * 0.5 if o.has("car") else 0.0))
		var t0 := Time.get_ticks_msec()
		await _wait(0.8)
		while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
			await get_tree().process_frame
		var made: Array[Node3D] = []
		var g := me.at()
		if o.has("wall"):
			made.append(_box(g + Vector3(0, 1.45, -3.5), Vector3(5, 2.9, 3)))
		if o.has("gap"):
			made.append(_box(g + Vector3(-1.73, 1.5, -2.6), Vector3(3, 3, 3)))
			made.append(_box(g + Vector3(1.73, 1.5, -2.6), Vector3(3, 3, 3)))
		var row = null
		if o.has("car"):
			row = play.cars.add(o.car if o.car is String else "plover", 1, ROAD, 0.0)
			row.npc = true
		await _wait(0.5)
		for step: Array in o.get("do", []):
			if OS.has_environment("SAY"):
				print("  %s %s %.2f gate %d locked %s" % [me.at(), M.keys()[me.mode], me.strike, me._gate(), me.prompt()])
			cmd.buttons = step[0]
			cmd.move = step[1]
			await _wait(step[2])
		cmd.buttons = 0
		if o.has("tug"):
			await _wait(float(o.tug))
		if o.has("more"):
			cmd.move = Vector2.ZERO
			await _wait(o.more)
		get_viewport().disable_3d = false
		Engine.time_scale = 0.02
		for i in 4:
			var here: Vector3 = play.world.from_world(me.at().x, me.at().y, me.at().z)
			if o.has("tug"):
				here = play.world.from_world(ROAD.x - 1.5, g.y, ROAD.z)
			cam.look_at_from_position(here + (o.eye as Vector3), here + (o.look as Vector3))
			cam.make_current()
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % s)
		if OS.has_environment("SAY"):
			for x in play.strays.list:
				print("  thrown %s %s age %.2f drawn %s people %s" % [x.body.at(), M.keys()[x.body.mode], x.age, play.people._at.get(x.id), Game.people.has(x.id)])
		Engine.time_scale = 1.0
		print("%s: %s way %.2f at %s, thrown out %d, kick %.2f" % [s, M.keys()[me.mode], me.way_t, me.at(), play.strays.list.size(), me.strike])
		for n in made:
			n.queue_free()
		if row != null:
			play.cars.remove(row.id)
			while not play.strays.list.is_empty():
				play.strays._drop(0)
		await _wait(0.1)
	Game.close_world()
	get_tree().quit()


func _wait(s: float) -> void:
	for i in ceili(s * 60.0):
		await get_tree().physics_frame
