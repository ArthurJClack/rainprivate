extends Node
## Other people's pockets as the player sees them: build/shots/pocket_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/pockets.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Residents := preload("res://src/pop/residents.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const M := Residents.M

var play: Node
var me: Body
var folk: Residents
var cmd := Cmd.new()
var want: PackedStringArray
var at := Vector3(-195, 4.05, 20)


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Game.state.police.clear()
	Game.state.smuggling.clear()
	Clock.game_s = 9.0 * Days.DAY + 12.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	folk = play.residents
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	want = OS.get_cmdline_user_args()
	me.put(at)
	await _load()
	var slot := -1
	for l in folk.lives:
		if l != null and play.security.car_of(l.one.slot) != null:
			slot = l.one.slot
			break
	var l := _stage(slot, at + Vector3(0, -0.05, -0.75), 0.0)
	_stage(41, at + Vector3(1.6, -0.05, -2.6), PI * 0.8)
	_stage(43, at + Vector3(0.4, -0.05, -3.2), -PI * 0.7)
	await _aim(0.35, -0.16)
	await _wait(0.6)
	await _shot("pocket_prompt")
	await _aim(0.5, -0.2)
	for what: String in ["wallet", "keys"]:
		Input.action_press(&"p_use")
		play.pockets.begin(l.one.id, what)
		await _wait(0.7)
		if what == "wallet":
			await _shot("pocket_dial")
		for i in 400:
			var m: Dictionary = play.pockets.mine
			if m.is_empty() or absf(play.pockets.needle(float(m.t), float(m.s)) - float(m.mid)) < 0.03:
				break
			await get_tree().process_frame
		Input.action_release(&"p_use")
		await _wait(0.5)
	await _shot("pocket_got")
	me.put(at + Vector3(0, 0, 4))
	play.pockets.show()
	await _wait(0.4)
	await _shot("pocket_list")
	play.pockets.ask("look%d" % (play.pockets.items.size() - 1))
	await _wait(0.4)
	await _shot("pocket_keys")
	play.pockets.page = 0
	await _wait(0.4)
	await _shot("pocket_wallet")
	Game.close_world()
	get_tree().quit()


func _shot(s: String) -> void:
	if want.is_empty() or want.has(s):
		await _take(s)


func _stage(slot: int, at: Vector3, yaw: float, traits: Dictionary = {}) -> Residents.Life:
	var l := folk.lives[slot]
	folk._vanish(l)
	folk._work(l, -1)
	folk._leave_seat(l)
	play.minds.hush(l)
	var s := Days.Step.new()
	s.act = Days.Act.STROLL
	s.place = folk.walks.nearest(at)
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.plan = [s, l.plan[-1]]
	l.k = 0
	l.fled = false
	l.scared = 0.0
	l.nerve = -1.0
	l.held = 0.0
	l.gesture = 0
	folk._arrive(l)
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.at = at
	l.yaw = yaw
	l.look = yaw
	for t: String in ["social", "calm", "brave", "honest", "greedy", "restless"]:
		l.one.traits[t] = float(traits.get(t, 0.5))
	l.held = 900.0
	folk._rank(l)
	return l


func _yaw(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _aim(yaw: float, pitch: float = -0.12) -> void:
	play.controls.yaw = yaw
	play.controls.pitch = pitch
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
	print("%s: %s %s" % [s, play._dip, play.pockets.mine])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
