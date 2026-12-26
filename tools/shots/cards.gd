extends Node
## Card games in bars, from beside the table and from a chair at it: build/shots/cards_*.png. Names after -- take just those.
##   godot --path . res://tools/shots/cards.tscn -- [name ...]

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Cards := preload("res://src/economy/cards.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Players := preload("res://src/actors/players.gd")
## name -> [from a chair or beside it, which house, the least the game has come to (Cards.P), radians: where one stands or how far one looks aside]
const SHOTS := {"cards_look": ["by", 0, 3, 0.6], "cards_deal": ["by", 1, 2, 2.2], "cards_sit": ["sit", 0, 2, 0.0], "cards_sleeve": ["sit", 1, 3, 0.3], "cards_show": ["by", 2, 5, 3.6], "cards_loose": ["by", 3, 2, 0.9]}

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
	var cards: Cards = play.cards
	Cards.table().merge({"on": {"over": [1.0, 1.0, 1.0, 1.0], "room": [1.0, 1.0, 1.0, 1.0]}, "think": [0.3, 0.6], "turn": 400.0}, true)
	for s: String in SHOTS:
		if not want.is_empty() and not want.has(s):
			continue
		var o: Array = SHOTS[s]
		var list: Array = play.vault.all.filter(func(q: Vault.Place) -> bool: return int(q.room.of.get("tables", 0)) > 0)
		var p: Vault.Place = list[int(o[1]) % list.size()]
		var r := p.room
		play.weather.hold(20.0)
		Clock.game_s = 9.0 * Days.DAY + 20.0 * Days.H
		(cards._state.shut as Dictionary).clear()
		me.put(r.spot([float(r.of.door), 7.0]) + Vector3.UP * 0.3)
		for i in 600:
			await get_tree().process_frame
			if r.ready and i > 20:
				break
		for slot: int in play.residents.folk.staff[r.door]:
			_put(r, Days.Act.WORK, slot)
		for i in 2400:
			await get_tree().process_frame
			if cards.tables.has(p.i * 16) and (cards.tables[p.i * 16] as Cards.Table).taken() >= 3:
				break
		var t: Cards.Table = cards.tables[p.i * 16]
		print("%s: %s, %d sit there, tier %d" % [s, r.of.name, t.taken(), p.tier])
		Game.state.cash[Wallet.key_of(1)] = 2000
		play.controls.pitch = 0.0
		if o[0] == "sit":
			var k: int = range(4).filter(func(i: int) -> bool: return t.seats[i].who == 0)[0]
			me.put(r.spot(t.row().sits[k].way[-1]) + Vector3.UP * 0.05)
			await _wait(0.5)
			cmd.buttons = Cmd.B.USE
			await _wait(0.15)
			cmd.buttons = 0
			await _wait(0.4)
			cards.ask("buy")
			for i in 4000:
				await get_tree().process_frame
				if t.phase >= int(o[2]) and not cards.choices().is_empty():
					break
				if t.phase < int(o[2]) and cards.choices().any(func(c: Array) -> bool: return c[1] == "call"):
					cards.ask("call")
			tilt = -0.35
			await _load()
			await _aim(cmd, r.yaw_of(t.row().sits[k]) + float(o[3]))
			if s == "cards_sleeve":
				cards.sleeve = 49
				cards.watched = true
		else:
			var spot := t.at() + Vector3(cos(float(o[3])), 0.0, sin(float(o[3]))) * 1.9
			me.put(spot + Vector3.UP * 0.05)
			for i in 3000:
				await get_tree().process_frame
				if t.phase == int(o[2]):
					break
			var to := t.at() + Vector3.UP * 0.8 - me.at() - Vector3.UP * 1.6
			tilt = atan2(to.y, Vector2(to.x, to.z).length())
			if s == "cards_loose":
				cards._break(t)
			await _aim(cmd, atan2(-to.x, -to.z))
		await _wait(0.3)
		await _take(s)
		me.put(r.spot([float(r.of.door), 90.0]) + Vector3.UP * 0.3)
		await _wait(1.0)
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
