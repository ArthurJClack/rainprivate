extends Node
## The corner store as the player sees it: build/shots/store_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/store.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const SHOTS := ["store_front", "store_inside", "store_hands", "store_fill", "store_bag", "store_night"]
const Residents := preload("res://src/pop/residents.gd")
const Holdup := preload("res://src/crime/holdup.gd")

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
	play.town.set_busy(0.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	var store: Holdup.Store = play.holdup.stores[0]
	var r := store.room
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		play.weather.hold(1.0 if s == "store_night" else 13.0)
		cmd.slot = 0
		cmd.buttons = 0
		play.controls.slot = 0
		me.put(r.spot([4.0, 0.2, 9.0] if s in ["store_front", "store_night"] else ([2.0, 0.1, -1.6] if s == "store_inside" else [-3.0, 0.1, -3.4])))
		await _load()
		if play.residents.lives[5].nook.is_empty():
			_put(5, Days.Act.WORK)
			_put(6, Days.Act.SHOP)
			_put(8, Days.Act.SHOP)
		var c: Vector3 = r.spot(r.row.clerk.at)
		if s in ["store_front", "store_night"]:
			await _aim(cmd, r.yaw + 0.25)
		elif s == "store_inside":
			await _aim(cmd, r.yaw + 0.5)
		else:
			await _aim(cmd, atan2(me.at().x - c.x, me.at().z - c.z))
			me.arms.take("harbor_9", 10, 20)
			play.controls.slot = me.arms.has("harbor_9")
			cmd.slot = play.controls.slot
			cmd.buttons = Cmd.B.AIM
			await _wait(1.2)
			store.how = Holdup.How.COMPLY
			if s != "store_hands":
				for i in 200:
					await _wait(0.05)
					if store.phase == (Holdup.P.FILL if s == "store_fill" else Holdup.P.BAG):
						break
				await _wait(1.5)
		await _wait(0.5)
		await _take(s)
		play.holdup._over(store)
	Game.close_world()
	get_tree().quit()


func _put(slot: int, act: int) -> void:
	var folk: Residents = play.residents
	var l := folk.lives[slot]
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	var s := Days.Step.new()
	s.act = act
	s.place = play.holdup.stores[0].room.door
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.plan = [s, l.plan[-1]] as Array[Days.Step]
	l.k = 0
	folk._arrive(l)
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.one.traits.brave = 0.45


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
