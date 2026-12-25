extends Node
## Food carts and street musicians. build/shots/stands_*.png. Names after -- draw only those: dog coffee guitar drums taco.
##   godot --path . res://tools/shots/stands.tscn

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Residents := preload("res://src/pop/residents.gd")
const Stands := preload("res://src/world/stands.gd")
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
	Game.state.props.clear()
	Clock.game_s = 9.0 * Days.DAY + 13.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.4)
	play.players.read_input = func() -> Cmd: return Cmd.new()
	play.controls.first_person = false
	folk = play.residents
	cam.fov = 46
	play.world.add_child(cam)
	var names := OS.get_cmdline_user_args()
	for kind: String in ["dog", "coffee", "guitar", "drums", "taco"]:
		if names.is_empty() or names.has(kind):
			await _stand(kind)
	Game.close_world()
	get_tree().quit()


func _stand(kind: String) -> void:
	if kind == "taco":
		Clock.game_s = 9.0 * Days.DAY + 21.5 * Days.H
	var s: Stands.Stand = null
	for x: Stands.Stand in play.stands.all:
		if x.kind == kind:
			s = x
			break
	var me: Body = play.players.mine()
	var turn := Basis(Vector3.UP, s.yaw)
	me.put(s.front() + turn * Vector3(-0.35, 0.2, 0.1 if s.row.has("prop") else 0.9))
	me.yaw = s.yaw
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()
	while (not Streamer.idle() or not Textures.poll() or s.life == null) and Time.get_ticks_msec() - t0 < 40_000:
		await get_tree().process_frame
	if s.life == null:
		print("nobody for ", kind)
		return
	if s.life.mode == Residents.M.WALK:
		while s.life.due != 0:
			await get_tree().process_frame
		folk._advance(s.life, 9999.0)
	t0 = Time.get_ticks_msec()
	while s.who == 0 and Time.get_ticks_msec() - t0 < 6000:
		await get_tree().process_frame
	if not s.row.has("prop"):
		play.stands._tip(s, 13)
		for k in 3:
			var l := _walker(20 + k, s.front() + turn * Vector3(-1.7 + 0.8 * k, 0, 0.55 + 0.4 * float(k % 2)), s.yaw)
			folk.halt(l, 60.0, s.at)
			if k == 2:
				l.gesture = Residents.FILM
	await _wait(0.6)
	if s.row.has("prop"):
		play.stands.buy(s)
		await _wait(1.0)
	me.yaw = s.yaw
	play.things._all = true
	await _wait(0.1)
	await _shot(kind, s.at + turn * Vector3(2.9 * s.side, 1.7, 2.3), s.at + turn * Vector3(0.0, 0.95, 0.4))
	if not s.row.has("prop"):
		await _shot(kind + "_near", s.at + turn * Vector3(1.3, 1.3, 2.3), s.at + turn * Vector3(0, 0.75, 0.2))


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
	l.one.mind = (l.one.mind as Dictionary).merged({"pet": ""}, true)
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
	get_viewport().get_texture().get_image().save_png("res://build/shots/stands_%s.png" % what)
	print(what)


func _wait(s: float) -> void:
	for i in ceili(s * 60.0):
		await get_tree().physics_frame
