extends Node
## Dogs out for a walk: petted, and barking. build/shots/dogs_*.png.
##   godot --path . res://tools/shots/dogs.tscn

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")

var play: Node
var folk: Residents
var cam := Camera3D.new()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = 9.0 * Days.DAY + 11.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return Cmd.new()
	play.controls.first_person = false
	folk = play.residents
	cam.fov = 42
	play.world.add_child(cam)
	var me: Body = play.players.mine()
	var door := folk.walks.doors.size() / 2
	for i in folk.walks.doors.size():
		if String(folk.walks.doors[i].use) == "cafe":
			door = i
			break
	var at := folk.walks.before(door, 2.0)
	var yaw := float(folk.walks.doors[door].yaw)
	var side := Basis(Vector3.UP, yaw)
	me.put(at + Vector3.UP * 0.2)
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll()) and Time.get_ticks_msec() - t0 < 40_000:
		await get_tree().process_frame
	var a := _walker(11, at + side * Vector3(1.9, 0, 0.1), yaw + PI * 0.5)
	me.yaw = yaw - PI * 0.5
	await _wait(1.0)
	me.yaw = yaw - PI * 0.5
	play.people.dogs.pet(a.one.id, Players.id_of(1), 60.0)
	await _wait(1.8)
	await _shot("pet", at + side * Vector3(0.6, 1.4, 3.4), at + side * Vector3(0.8, 0.7, 0))
	play.people.dogs._petted.clear()
	me.put(at + side * Vector3(-7.0, 0.2, 0))
	var b := _walker(12, at + side * Vector3(-1.6, 0, 0.2), yaw - PI * 0.5)
	await _wait(1.0)
	for l: Residents.Life in [a, b]:
		if play.people.dogs.all.has(l.one.id):
			play.people.dogs.all[l.one.id].wild = 0.9
	await _wait(1.3)
	await _shot("bark", at + side * Vector3(0.4, 1.3, 3.8), at + side * Vector3(0.1, 0.7, 0))
	Game.close_world()
	get_tree().quit()


func _walker(slot: int, at: Vector3, yaw: float) -> Residents.Life:
	var l := folk.lives[slot]
	folk._vanish(l)
	folk._leave_seat(l)
	var home := Days.Step.new()
	home.act = Days.Act.HOME
	home.place = l.one.home
	var s := Days.Step.new()
	s.act = Days.Act.STROLL
	s.place = folk.walks.nearest(at)
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.plan = [home, s, l.plan[-1]]
	l.k = 1
	l.fled = false
	l.one.mind = (l.one.mind as Dictionary).merged({"pet": "dog"}, true)
	folk._arrive(l)
	l.at = at
	l.yaw = yaw
	l.look = yaw
	folk.halt(l, 60.0, at + Basis(Vector3.UP, yaw) * Vector3.FORWARD * 3.0)
	folk._rank(l)
	return l


func _shot(what: String, from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(play.world.from_world(from.x, from.y, from.z), play.world.from_world(to.x, to.y, to.z))
	cam.make_current()
	await _wait(0.2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/dogs_%s.png" % what)
	print(what)


func _wait(s: float) -> void:
	for i in ceili(s * 60.0):
		await get_tree().physics_frame
