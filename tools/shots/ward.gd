extends Node
## The hospital: its front, the ward, somebody we put there, the desk, waking up outside: build/shots/ward_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/ward.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Residents := preload("res://src/pop/residents.gd")
const Ward := preload("res://src/pop/ward.gd")
const Players := preload("res://src/actors/players.gd")
## name -> hour
const SHOTS := {"ward_front": 21.0, "ward_room": 14.0, "ward_back": 14.0, "ward_bed": 14.0, "ward_desk": 14.0}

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
	var ward: Ward = play.ward
	var p := ward.places[0]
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
		for k: int in play.residents.folk.staff[r.door]:       # whoever is on the way there would take the place at the desk
			play.residents._vanish(play.residents.lives[k])
			play.residents.lives[k].nook = []
		_put(r, Days.Act.WORK, play.residents.folk.staff[r.door][0])
		for i in 600:
			await get_tree().process_frame
			if ward.beds.size() >= int(Ward.table().ill):
				break
		var spot := r.spot([door + 5.0, 13.0])
		var at := r.spot([door, 0.0]) + Vector3.UP * 2.4
		if s == "ward_room":
			spot = r.spot([door, -1.0])
			at = r.spot([-door * 0.6, float(r.row.size[2]) * -0.6]) + Vector3.UP * 0.8
		elif s == "ward_back":
			spot = r.spot([float(r.row.clerk.at[0]) * 0.55, float(r.row.back_at) + 3.4])
			at = r.spot([-float(r.row.clerk.at[0]) * 0.8, -3.0]) + Vector3.UP * 0.8
		elif s == "ward_bed":
			var l: Residents.Life = ward.beds.keys()[0]
			ward._save[l.one.slot].by = Ward.Wallet.key_of(1)
			at = l.at + Vector3.UP * 0.2
			spot = Vector3(l.at.x, r.at.y, l.at.z) - Basis(Vector3.UP, l.yaw).z * 2.0 + Basis(Vector3.UP, l.yaw).x * 0.7
		elif s == "ward_desk":
			at = ward.where(p)
			for i in 600:              # until somebody stands behind it
				if play.vault.staffed(p):
					break
				await get_tree().process_frame
			spot = r.spot([float(r.row.register[0]) - signf(float(r.row.clerk.at[0])) * 1.05, float(r.row.register[2]) - 0.1])
			play.combat.wounds[Players.id_of(1)].health = 55.0
		var to := at - spot - Vector3.UP * 1.6
		play.controls.pitch = 0.0
		tilt = atan2(to.y, Vector2(to.x, to.z).length())
		me.put(spot)
		await _load()
		await _aim(cmd, atan2(-to.x, -to.z))
		await _wait(0.8)
		for l: Residents.Life in ward.beds if s == "ward_bed" else {}:
			if String(ward._save[l.one.slot].by) != "":
				play.speech.say(l.one.id, "You. You did this to me.", 60.0)
		await _wait(0.3)
		if s == "ward_desk":
			play.combat.wounds[Players.id_of(1)].health = 55.0
			await _wait(1.6)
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
