extends Node
## The little safes behind pictures in offices: build/shots/box_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/strongbox.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Strongbox := preload("res://src/crime/strongbox.gd")
const Plan := preload("res://src/interiors/plan.gd")
## name -> [which house, shut / aside / open / none, one with other books in it, from close up]
const SHOTS := {"box_shut": [0, "shut", false, false], "box_aside": [1, "aside", false, true], "box_open": [0, "open", true, true], "box_none": [2, "none", false, true], "box_more": [1, "open", true, true], "box_room": [3, "shut", false, false], "box_dial": [4, "aside", false, false]}

var play: Node
var tilt := 0.0


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	var strong: Strongbox = play.strongbox
	var list: Array = play.vault.all.filter(func(q: Vault.Place) -> bool: return not q.room.of.is_empty() and Strongbox.real(q.id) and (Plan.make(q.room.of).loot as Array).any(func(l: Array) -> bool: return l[3] == Strongbox.KIND))
	play.weather.hold(20.0)
	Clock.game_s = 9.0 * Days.DAY + 15.0 * Days.H
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = SHOTS[s]
		var fits := list.filter(func(q: Vault.Place) -> bool: return not o[2] or Strongbox.holds(q.id, q.kind, q.tier, 0).books and Strongbox.holds(q.id, q.kind, q.tier, 0).things.size() > 0)
		var p: Vault.Place = fits[int(o[0]) % fits.size()]
		me.put(p.room.spot([float(p.room.of.door), 7.0]) + Vector3.UP * 0.3)
		for i in 600:
			await get_tree().process_frame
			if p.room.ready and i > 20:
				break
		var g := Strongbox.spot(p.room)
		var out := Basis(Vector3.UP, p.room.yaw + float(g[4]))
		me.put(p.room.spot(g) + out * Vector3(0.0, 0, 0.5) + Vector3.DOWN * 1.45)
		var x := strong._box(p)
		x.aside = o[1] != "shut"
		x.open = o[1] in ["open", "none"]
		x.drilled = o[1] == "none"
		x.gone = 0xFFF if o[1] == "none" else 0
		x.paid = 99999 if o[1] == "none" else 0
		print("%s: %s, %s, %s" % [s, p.room.of.name, p.id, strong.left(p)])
		tilt = -0.1
		await _load()
		await _aim(cmd, p.room.yaw + float(g[4]))
		var cam: Camera3D = null
		if o[3]:
			me.put(p.room.spot(g) + out * Vector3(0.0, 0, 1.6) + Vector3.DOWN * 1.45)      # not in the way
			cam = Camera3D.new()
			cam.fov = 45.0
			play.add_child(cam)
			var at := p.room.spot(g) + out * Vector3(0.35, 0.12, 0.75)
			var to := p.room.spot(g) + out * Vector3(-0.08, 0.0, -0.1)
			cam.look_at_from_position(play.world.from_world(at.x, at.y, at.z), play.world.from_world(to.x, to.y, to.z))
			cam.make_current()
		await _wait(1.0)
		await _take(s)
		if cam != null:
			cam.queue_free()
	Game.close_world()
	get_tree().quit()


## Somebody who belongs there.
func _put(r: Rooms.Room, act: int, slot: int = 5) -> void:
	var folk: Node = play.residents
	var l: Object = folk.lives[slot]
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	l.nook = []
	var s := Days.Step.new()
	s.act = act
	s.place = r.door
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.plan = [s, l.plan[-1]] as Array[Days.Step]
	l.k = 0
	folk._arrive(l)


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


func _aim(cmd: Cmd, yaw: float) -> void:
	cmd.yaw = yaw
	cmd.aim_yaw = yaw
	play.controls.yaw = yaw
	play.controls.pitch = tilt
	cmd.aim_pitch = tilt
	await _wait(0.4)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
