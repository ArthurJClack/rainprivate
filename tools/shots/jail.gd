extends Node
## The jail: its front, the cells by day and by night, somebody behind the bars, bail at the desk: build/shots/jail_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/jail.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Residents := preload("res://src/pop/residents.gd")
const Jail := preload("res://src/pop/jail.gd")
const Players := preload("res://src/actors/players.gd")
## name -> hour
const SHOTS := {"jail_front": 21.0, "jail_room": 14.0, "jail_row": 14.0, "jail_cell": 14.0, "jail_bail": 14.0, "jail_night": 3.0, "jail_keys": 14.0, "jail_open": 14.0}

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
	var jail: Jail = play.jail
	var p := jail.place
	var r := p.room
	var door := float(r.of.door)
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		play.weather.hold(float(SHOTS[s]))
		Clock.game_s = 9.0 * Days.DAY + float(SHOTS[s]) * Days.H
		me.put(r.spot([door, 3.0]) + Vector3.UP * 0.3)
		for i in 300:
			await get_tree().process_frame
			if r.ready and i > 20:
				break
		_put(r, Days.Act.WORK, play.residents.folk.staff[r.door][0])
		for i in 600:
			await get_tree().process_frame
			if jail.cells.size() >= int(Jail.table().held):
				break
		await _wait(1.0)
		var spot := r.spot([door + 5.0, 13.0])
		var at := r.spot([door, 0.0]) + Vector3.UP * 2.4
		var talks: Residents.Life = null
		if s == "jail_room" or s == "jail_night":
			spot = r.spot([door, -1.0])
			at = r.spot([-door * 0.6, float(r.row.size[2]) * -0.6]) + Vector3.UP * 0.8
		elif s == "jail_row":
			spot = r.spot([float(r.row.clerk.at[0]) * 0.3, float(r.row.back_at) + 1.6])
			at = r.spot([-float(r.row.clerk.at[0]), -3.5]) + Vector3.UP * 1.0
		elif s == "jail_cell" or s in ["jail_keys", "jail_open"] or s == "jail_bail":
			for l: Residents.Life in jail.cells:
				if l.pose == 0:
					talks = l
			talks = talks if talks != null else jail.cells.keys()[0]
			jail._save.in[talks.one.slot] = "swing"
			jail._said_to(1, talks, "greet")
		if s == "jail_keys":
			jail._keys = 1
		if s in ["jail_cell", "jail_keys", "jail_open"]:
			var cell: Dictionary = r.row.beds[int(jail.cells[talks])]
			var out := Basis(Vector3.UP, r.yaw_of(cell)) * Vector3(0, 0, -1.0)
			at = talks.at + Vector3.UP * 1.1
			spot = r.spot(cell.up) + out * (1.4 if s == "jail_keys" else 2.6) + out.cross(Vector3.UP) * (0.0 if s == "jail_keys" else 0.8)
		elif s == "jail_bail":
			at = r.spot(r.row.register) + Vector3.UP * 0.3
			spot = r.spot([float(r.row.register[0]) - signf(float(r.row.clerk.at[0])) * 1.05, float(r.row.register[2]) - 0.1])
		var to := at - spot - Vector3.UP * 1.6
		play.controls.pitch = 0.0
		tilt = atan2(to.y, Vector2(to.x, to.z).length())
		me.put(spot + Vector3.UP * 0.1)
		await _load()
		await _aim(cmd, atan2(-to.x, -to.z))
		await _wait(0.8)
		if s == "jail_cell":
			play.speech.say(talks.one.id, "The desk takes $320 for me. I'd remember that.", 60.0)
		if s == "jail_open":
			jail._open(1, me, int(jail.cells[talks]))
			await _wait(0.4)
		await _wait(0.5)
		await _take(s)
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
