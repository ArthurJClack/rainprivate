extends Node
## Buying a shop and running it: build/shots/firms_*.png. godot --path . res://tools/shots/firms.tscn

const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Firms := preload("res://src/economy/firms.gd")
const Bank := preload("res://src/economy/bank.gd")
const Players := preload("res://src/actors/players.gd")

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
	Game.state.stores.erase("firms")
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var firms: Firms = play.firms
	if OS.get_cmdline_user_args().has("hire"):
		await _hire(cmd, me, firms)
		Game.close_world()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("under"):
		await _under(cmd, me, firms)
		Game.close_world()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("hung"):
		await _hung(cmd, me, firms)
		Game.close_world()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("signs"):
		await _signs(cmd, me, firms)
		Game.close_world()
		get_tree().quit()
		return
	var p: Vault.Place = play.vault.all.filter(func(q: Vault.Place) -> bool: return firms.for_sale(q) and q.kind in ["laundry", "bakery", "diner", "records", "clothes"])[0]
	var r := p.room
	var door := float(r.of.door)
	play.weather.hold(17.5)
	me.put(r.spot([door + 0.9, 2.6]) + Vector3.UP * 0.3)
	for i in 300:
		await get_tree().process_frame
		if r.ready and i > 20:
			break
	for slot: int in play.residents.folk.staff[r.door]:
		_put(r, Days.Act.WORK, slot)
	Bank.change(1, 30_000, "Test")
	await _look_at(cmd, me, r.spot([door + 1.6, 2.2]), r.spot([door, 0.0]) + Vector3.UP * 1.5)
	await _take("firms_front")
	var shell: RefCounted = play.hud.phone.shell
	play.hud.phone.take()
	shell.open("swapline", "shops")
	await _wait(0.8)
	await _take("firms_list")
	var desk: Array = r.row.register
	await _look_at(cmd, me, r.spot([float(desk[0]) + 0.4, float(desk[2]) + 1.4]), r.spot(desk))
	shell.open("swapline", "shop", p.i)
	await _wait(0.8)
	await _take("firms_offer")
	print("bought: ", firms.buy(1, p))
	var row: Dictionary = firms._rows[p.id]
	row.today = 412.0
	row.dirty = 600
	row.log = [688, 540, 731]
	row.ups = {"paint": 0.0}
	row.ask = 4
	row.asked = Clock.game_s
	firms._tell(1)
	await _wait(3.0)
	shell.open("swapline", "shop", p.i)
	await _wait(0.8)
	await _take("firms_own")
	play.hud.phone.put_away()
	play.burglary._swag(1).append(["MARKED BILLS", 900])
	play.burglary._tell_swag(1)
	await _wait(1.5)
	await _take("firms_books")
	me.put(r.spot([door + 0.9, 2.6]) + Vector3.UP * 0.1)
	await _look_at(cmd, me, r.spot([door + 1.6, 2.2]), r.spot([door, 0.0]) + Vector3.UP * 1.5)
	await _take("firms_after")
	play.hud.big.open(Vector2(me.at().x, me.at().z))
	await _wait(1.0)
	await _take("firms_map")
	Game.close_world()
	get_tree().quit()


## Offering somebody a job in front of the shop, and what the phone says about who works there.
func _hire(cmd: Cmd, me: Body, firms: Firms) -> void:
	var p: Vault.Place = play.vault.all.filter(func(q: Vault.Place) -> bool: return firms.for_sale(q) and q.kind in ["bakery", "diner", "records", "clothes"])[0]
	firms._rows[p.id] = {"key": Firms.Wallet.key_of(1), "name": "", "price": 5000, "since": Clock.game_s - 9.0 * Days.DAY, "day": 9, "today": 412.0, "dirty": 0, "open": true, "was": Clock.game_s,
		"luck": 1.0, "ups": {}, "more": 1.0, "till": 0.0, "shut": 0.0, "seen": Clock.game_s, "log": [688, 540], "ask": -1, "asked": 0.0, "next": INF}
	firms._changed()
	Bank.change(1, 30_000, "Test")
	var folk: Node = play.residents
	var at: Vector3 = p.room.spot([1.0, 3.2])
	me.put(at + Vector3.UP * 0.3)
	await _wait(3.0)
	var some: Array = folk.lives.filter(func(x: Object) -> bool: return x.one.title == "between jobs" and x.one.slot < folk.folk.locals and x.mode in [1, 2, 0])
	for k in 3:
		firms._willing.get_or_add(1, []).append(some[k + 1].one.slot)
	var l: Object = some[0]
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	l.nook = []
	var s := Days.Step.new()
	s.act = Days.Act.VIGIL
	s.place = folk.walks.nearest(at)
	s.to = at
	s.face = p.room.spot([-1.0, 4.0])
	s.at = Clock.game_s
	s.until = Clock.game_s + Days.DAY
	l.plan = [s, l.plan[-1]] as Array[Days.Step]
	l.k = 0
	folk._arrive(l)
	await _look_at(cmd, me, p.room.spot([-1.0, 4.0]), at + Vector3.UP * 1.3)
	play.controls.yaw = me.yaw
	play._talk = l.one.id
	play.minds.speak(l.one.id, "greet")
	await _wait(0.6)
	print("talking to ", play._near, " of ", l.one.id, " may hire: ", play._may_hire())
	await _take("firms_job")
	await _wait(1.0)
	play.minds.speak(l.one.id, "job")
	await _wait(1.0)
	var shell: RefCounted = play.hud.phone.shell
	play.hud.phone.take()
	for x: Array in [["shop", p.i], ["shop_staff", p.i], ["shop_post", [p.i, firms.mine[p.i].staff[0][0]]]]:
		shell.open("swapline", x[0], x[1])
		await _wait(0.8)
		await _take("firms_" + x[0])


## Four fronts with a sign of somebody's own.
func _signs(cmd: Cmd, me: Body, firms: Firms) -> void:
	var says := ["The Rusty Gull", "Fog & Sons", "Second Tide", "Low Water Social Club"]
	var list: Array = play.vault.all.filter(func(q: Vault.Place) -> bool: return firms.for_sale(q))
	for k in 4:
		var q: Vault.Place = list[k * 5 % list.size()]
		firms.signs[q.i] = [(says[k] as String).to_upper(), k * 2 + 1, k]
		play.weather.hold(14.0 if k < 3 else 21.5)
		me.put(q.room.spot([0.0, 9.0]) + Vector3.UP * 0.3)
		await _wait(2.0)
		await _look_at(cmd, me, q.room.spot([-3.0, 9.0]), q.room.spot([0.0, 0.0]) + Vector3.UP * 2.6)
		await _take("firms_sign_%d" % k)


## The old name over the sidewalk and on the roof, before and after.
func _hung(cmd: Cmd, me: Body, firms: Firms) -> void:
	for kind: String in ["blade", "arrow", "roof"]:
		var n := 0
		for q: Vault.Place in play.vault.all:
			var h: Dictionary = q.room.of.get("hung", {})
			if not firms.for_sale(q) or not h.has("roof" if kind == "roof" else "blade") or kind != "roof" and int(h.blade[3]) != int(kind == "arrow"):
				continue
			var x := 0.0 if kind == "roof" else float(h.blade[0])
			var y := float(h.roof[0]) if kind == "roof" else float(h.blade[1]) + float(h.blade[2]) * 0.5
			var side := -signf(x) if x != 0.0 else 1.0
			play.weather.hold(14.0 if n == 0 else 21.5)
			me.put(q.room.spot([0.0, 9.0]) + Vector3.UP * 0.3)
			await _wait(2.0)
			for own: bool in [false, true]:
				if own:
					firms.signs[q.i] = [["FOG & SONS", "THE LOW WATER CLUB"][n % 2], n * 2 + 1, n + (3 if kind == "roof" else 0)]
				await _look_at(cmd, me, q.room.spot([x + side * (7.0 if kind != "roof" else 3.0), 6.0 if kind != "roof" else 15.0]), q.room.spot([x, 0.7]) + Vector3.UP * y)
				await _take("hung_%s_%d_%s" % [kind, n, "new" if own else "old"])
			n += 1
			if n == 2:
				break


func _look_at(cmd: Cmd, me: Body, spot: Vector3, at: Vector3) -> void:
	var to := at - spot - Vector3.UP * 1.6
	tilt = atan2(to.y, Vector2(to.x, to.z).length())
	me.put(spot + Vector3.UP * 0.05)
	await _load()
	await _aim(cmd, atan2(-to.x, -to.z))
	await _wait(0.8)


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


## Smuggled cases under the counter: handing one over, where they lie, and the phone.
func _under(cmd: Cmd, me: Body, firms: Firms) -> void:
	var p: Vault.Place = play.vault.all.filter(func(q: Vault.Place) -> bool: return firms.for_sale(q) and q.kind in ["bakery", "diner", "records", "clothes"])[0]
	var r := p.room
	play.weather.hold(14.0)
	me.put(r.spot([float(r.of.door), -1.5]) + Vector3.UP * 0.3)
	for i in 300:
		await get_tree().process_frame
		if r.ready and i > 20:
			break
	for slot: int in play.residents.folk.staff[r.door]:
		_put(r, Days.Act.WORK, slot)
	Bank.change(1, 30_000, "Test")
	print("bought: ", firms.buy(1, p))
	var row: Dictionary = firms._rows[p.id]
	await _wait(1.5)
	for l: Object in play.residents.lives:
		if l.one.slot in play.residents.folk.staff[r.door]:
			l.one.traits.honest = 0.1
	var desk: Array = r.row.register
	var stand: Array = r.row.clerk.at
	var out := Vector2(float(desk[0]) - float(stand[0]), float(desk[2]) - float(stand[-1])).normalized()
	await _look_at(cmd, me, r.spot([float(desk[0]) + out.x * 1.1, float(desk[2]) + out.y * 1.1]), r.spot(desk))
	for goods: String in ["smokes", "pistols", "cooler_", "geoduck"]:
		if not play.loads.rows.has(goods):
			continue
		var l: Object = play.loads.make(goods, me.at() + Vector3.UP, 0.0)
		play.loads.props.lay(l.n, me.at() + me.forward() * 0.5 + Vector3.UP * 0.9, me.yaw, me)
		await _wait(1.0)
		if goods == "geoduck":
			await _take("firms_counter")
		cmd.buttons = Cmd.B.USE
		await _wait(0.2)
		cmd.buttons = 0
		await _wait(0.5)
	print("under: ", row.get("under"))
	await _wait(1.0)
	var side := Vector2(-out.y, out.x)
	await _look_at(cmd, me, r.spot([float(stand[0]) + side.x * 2.0, float(stand[-1]) + side.y * 2.0]), r.spot([float(stand[0]) + out.x * 0.2, float(stand[-1]) + out.y * 0.2]) + Vector3.UP * 0.3)
	await _take("firms_under")
	var shell: RefCounted = play.hud.phone.shell
	play.hud.phone.take()
	shell.open("swapline", "shop", p.i)
	await _wait(0.8)
	await _take("firms_under_phone")
