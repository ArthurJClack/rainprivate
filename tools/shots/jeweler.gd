extends Node
## The jeweler, and what a dye pack does: build/shots/jeweler_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/jeweler.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Cases := preload("res://src/crime/cases.gd")
const Players := preload("res://src/actors/players.gd")
## name -> hour
const SHOTS := {"jeweler_front": 15.0, "jeweler_night": 22.5, "jeweler_shop": 14.0, "jeweler_guard": 14.0, "jeweler_case": 14.0, "jeweler_wall": 14.0, "jeweler_smashed": 14.0, "jeweler_pop": 14.0, "jeweler_smoke": 14.0, "jeweler_red": 14.0, "jeweler_after": 14.0}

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
	var p: Vault.Place = play.vault.all.filter(func(q: Vault.Place) -> bool: return q.kind == "jeweler")[0]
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
		for slot: int in play.residents.folk.staff[r.door]:
			_put(r, Days.Act.WORK, slot)
		play.cases.shops.erase(p.i)
		var spot := r.spot([door + 3.0, 9.0])
		var at := r.spot([door, 0.0]) + Vector3.UP * 2.4
		match s:
			"jeweler_shop":
				spot = r.spot([door, -1.2])
				at = r.spot([0.0, float(r.row.size[2]) * -0.7]) + Vector3.UP * 0.9
			"jeweler_guard":
				spot = r.spot([door * 0.3, float(r.row.size[2]) * -0.6])
				at = r.spot([door, -0.9]) + Vector3.UP * 1.2
			"jeweler_case", "jeweler_smashed":
				at = Cases.where(p, 1)
				spot = _off(p, 1, 0.95)
			"jeweler_wall":
				at = Cases.where(p, 8)
				spot = _off(p, 8, 2.2)
			"jeweler_pop", "jeweler_smoke", "jeweler_red", "jeweler_after":
				spot = r.spot([door, 11.0])
				at = r.spot([door + 9.0, 11.0]) + Vector3.UP * 1.4
		if s == "jeweler_smashed":
			play.cases._smash(p, 1, 0)
			play.cases._smash(p, 0, 0)
			play.cases._shop(p).gone[1] = int(play.cases._shop(p).gone[1]) | 5
			play.cases._say(play.cases._shop(p), -1)
		var to := at - spot - Vector3.UP * 1.6
		play.controls.pitch = 0.0
		tilt = atan2(to.y, Vector2(to.x, to.z).length())
		me.put(spot)
		await _load()
		await _aim(cmd, atan2(-to.x, -to.z))
		await _wait(0.8)
		if s in ["jeweler_pop", "jeweler_smoke", "jeweler_red", "jeweler_after"]:
			var l: Object = play.loads.make("sack", me.at() + me.forward() * 0.6 + Vector3.UP * 0.5, 0.0)
			play.loads.bags.put_in(l, "cash", 2000)
			await _wait(0.4)
			me.holds = l.n + 1
			await _wait(0.4)
			var pack: Object = play.dye.plant(l, null)
			play.dye._pop(pack, play.dye._where(pack, 1), 1)
			await _wait({"jeweler_pop": 0.25, "jeweler_smoke": 1.6, "jeweler_red": 9.0, "jeweler_after": 9.0}[s])
			if s == "jeweler_after":
				var turn := me.yaw + PI * 0.85
				await _aim(cmd, turn)
				await _wait(0.6)
		await _take(s)
		for l: Object in play.loads.all.values():
			play.loads.destroy(l, "shot")
		play.clothes.rested(1)
	Game.close_world()
	get_tree().quit()


## In front of a case, on the side where there is room.
func _off(p: Vault.Place, k: int, d: float) -> Vector3:
	var at := Cases.where(p, k)
	var out := Basis(Vector3.UP, p.room.yaw + float(Cases.of(p)[k][3])).z
	var mid := p.room.spot([0.0, float(p.room.row.size[2]) * -0.45])
	return Vector3(at.x, p.room.at.y + 0.1, at.z) + out * d * (1.0 if out.dot(mid - at) > 0.0 else -1.0)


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
