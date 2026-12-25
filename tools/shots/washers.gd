extends Node
## A laundry, and what one washes there: build/shots/washers_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/washers.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Washers := preload("res://src/economy/washers.gd")
const Players := preload("res://src/actors/players.gd")
## name -> hour
const SHOTS := {"washers_front": 20.5, "washers_room": 14.0, "washers_bills": 14.0, "washers_done": 14.0, "washers_coat": 14.0}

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
	var p: Vault.Place = play.vault.all.filter(func(q: Vault.Place) -> bool: return q.kind == "laundry")[0]
	var r := p.room
	var door := float(r.of.door)
	var wash: Washers = play.washers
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
		wash.drums.clear()
		play.clothes.rested(1)
		var spot := r.spot([door + 3.0, 9.0])
		var at := r.spot([door, 0.0]) + Vector3.UP * 2.4
		if s == "washers_room":
			spot = r.spot([door, -1.2])
			at = r.spot([0.0, float(r.row.size[2]) * -0.7]) + Vector3.UP * 0.9
		elif s != "washers_front":
			var k: int = range(Washers.of(p).size()).filter(func(i: int) -> bool: return not wash.busy(p, i) and wash.busy(p, i + 1) if i + 1 < Washers.of(p).size() else false)[0]
			at = Washers.where(p, k)
			var turn := Basis(Vector3.UP, r.yaw + float(Washers.of(p)[k][3]))
			spot = Vector3(at.x, r.at.y + 0.1, at.z) + turn.z * 1.3 + turn.x * 1.0
			var d := Washers.Drum.new()
			d.what = Washers.Load.COAT if s == "washers_coat" else Washers.Load.BILLS
			d.sum = 2000
			d.how = 1.0
			d.t = 30.0 if s != "washers_done" else 0.0
			wash.drums[p.i * 64 + k] = d
		var to := at - spot - Vector3.UP * 1.6
		play.controls.pitch = 0.0
		tilt = atan2(to.y, Vector2(to.x, to.z).length())
		me.put(spot)
		await _load()
		await _aim(cmd, atan2(-to.x, -to.z))
		await _wait(0.8)
		for d: Washers.Drum in wash.drums.values():
			d.t = 30.0 if s != "washers_done" else 0.0
		await _wait(0.3)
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
