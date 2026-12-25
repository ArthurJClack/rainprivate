extends "res://tools/tests/test_base.gd"
## Other people's pockets in the real district (src/crime/pockets.gd): the needle, what comes out and what it opens, when it
## is missed, papers, and a guest with 150 ms who lifts a wallet. `-- only <part ...>` runs just those.

const Save := preload("res://src/core/save.gd")
const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Security := preload("res://src/vehicles/security/security.gd")
const Pockets := preload("res://src/crime/pockets.gd")
const Aliases := preload("res://src/identity/aliases.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Bank := preload("res://src/economy/bank.gd")
const Models := preload("res://src/vehicles/models.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/pockets.json"
const AT := Vector3(-200, 4.05, 20)            # open quay
const M := Residents.M

var play: Node
var folk: Residents
var sec: Security
var pock: Pockets
var me: Body
var cmd := Cmd.new()
var notes: Array = []
var lines: Array = []
var calls: Array = []
var taken: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	for i in Save.KEEP:                # not the one another test has driven half the cars out of
		DirAccess.remove_absolute(Save.older(Save.autosave_path("waterfront"), i))
	Game.to_play("waterfront")
	Game.state.people.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _up(), 10.0)
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return cmd
	folk = play.residents
	sec = play.security
	me = play.players.mine()
	pock = play.pockets
	pock.noted.connect(func(t: String) -> void: notes.append(t))
	Events.pocket_picked.connect(func(by: int, of: int, what: String) -> void: taken.append([by, of, what]))
	play.minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	Events.crime_reported.connect(func(c: Dictionary) -> void: calls.append(c))
	me.put(AT)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	_clear()
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["rules", _rules], ["dial", _dial], ["keys", _keys], ["home", _home], ["missed", _missed], ["caught", _caught], ["valet", _valet], ["papers", _papers], ["back", _back], ["easy", _easy], ["guest", _guest_lifts]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
			_clear()
	note("pockets %.3f ms a frame now, %.3f at most" % [Cost.avg(&"pockets"), Cost.peak(&"pockets")])
	check(Cost.avg(&"pockets") < 0.05, "it costs nothing")
	Game.to_menu()
	await get_tree().process_frame
	done("POCKETS")


func _rules() -> void:
	var b := me
	var at := b.at()
	var say := func(x: float, z: float, gone: int = 0) -> String: return Pockets.in_reach(b, at - Vector3(x, 0, z), 0.0, gone)
	check(say.call(0.0, 0.7) == "wallet" and say.call(-0.45, 0.6) == "keys" and say.call(0.45, 0.6) == "phone", "wallet in the middle, keys on their left, phone on their right")
	check(say.call(0.0, -0.7) == "" and say.call(0.0, 1.6) == "", "only from behind, and close")
	check(say.call(0.0, 0.7, 1) != "wallet" and say.call(0.0, 0.7, 7) == "", "what is gone is gone")
	check(is_equal_approx(Pockets.needle(0.5, 1.0), 0.5) and is_equal_approx(Pockets.needle(1.25, 1.0), 0.75), "the needle runs to and fro")


# ---------------------------------------------------------------------------------------------------------------- the hand
## Somebody on the quay with their back to us, minding nothing.
func _mark(slot: int, traits: Dictionary = {}) -> Residents.Life:
	var l := _stage(slot, AT + Vector3(0, -0.05, -0.75), 0.0, traits)
	l.held = 600.0
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 6.0)
	me.put(AT)
	cmd = Cmd.new()
	cmd.yaw = 0.0
	await _wait(0.5)
	l.at = AT + Vector3(0, -0.05, -0.75)
	l.yaw = 0.0
	l.look = 0.0
	await _wait(0.2)
	return l


## With the button down, as a player would.
func _hold(id: int, what: String) -> void:
	Input.action_press(&"p_use")
	pock.begin(id, what)


## off: how far from the middle to let go, in half widths of the green.
func _lift(l: Residents.Life, what: String, off: float = 0.0) -> void:
	_hold(l.one.id, what)
	await _until(func() -> bool: return not pock.mine.is_empty(), 1.0)
	if pock.mine.is_empty():
		note("no hand goes in: %s %s %s mode %d, %s" % [l.at - me.at(), Body.Mode.keys()[me.mode], me.health, l.mode, notes])
		return
	var x := clampf(float(pock.mine.mid) + float(pock.mine.wide) * 0.5 * off, 0.02, 0.98)
	if off > 5.0:
		x = 0.03 if float(pock.mine.mid) > 0.5 else 0.97
	var green := "%.2f wide at %.2f" % [pock.mine.wide, pock.mine.mid]
	await _until(func() -> bool: return pock.mine.is_empty() or absf(Pockets.needle(float(pock.mine.t), float(pock.mine.s)) - x) < 0.035 and float(pock.mine.t) > 0.15, 8.0)
	pock.finish()                      # at once: a frame can be long on a busy machine
	if off == 0.0:
		note("%s, %s" % [green, lines.slice(-2)])
	Input.action_release(&"p_use")
	await _until(func() -> bool: return pock.mine.is_empty(), 1.0)
	await _wait(0.25)


func _slot(ok: Callable) -> int:
	for l in folk.lives:
		if l != null and bool(ok.call(l)):
			return l.one.slot
	return -1


func _dial() -> void:
	var l := await _mark(20, {"calm": 0.8, "brave": 0.1})
	var easy_ := pock.mind(l, me, 1, "wallet")
	l.gesture = Residents.FILM
	check(pock.mind(l, me, 1, "wallet") < easy_ - 0.15, "easier while they stare at their phone")
	l.gesture = 0
	check(pock.mind(l, me, 1, "keys") > easy_, "keys are harder than a wallet")
	l.one.cash = 64
	var had := Wallet.has(1)
	_hold(l.one.id, "wallet")
	await _wait(0.2)
	check(me.dip and play.players.doing(me) == Players.DIP, "others see the hand go out")
	pock.leave()
	Input.action_release(&"p_use")
	await _wait(0.2)
	check(not me.dip and pock.items.is_empty(), "one can think better of it")
	await _lift(l, "wallet")
	check(Wallet.has(1) == had + 64 and l.one.cash == 0, "on the green it is ours, $%d" % (Wallet.has(1) - had))
	check(pock.items.size() == 1 and pock.items[0].name == l.one.name and bool(pock.items[0].id), "with an ID in it")
	check(taken.size() == 1 and calls.is_empty() and not lines.any(func(s: Array) -> bool: return s[0] == l.one.id), "and they never knew")
	check((play.burglary.swag_of(me) as Array).size() == 1, "cards for the pawn shop")
	_hold(l.one.id, "wallet")
	await _wait(0.2)
	Input.action_release(&"p_use")
	check(pock.mine.is_empty(), "there is only one wallet in there")
	await _lift(l, "phone", 1.35)
	check(pock.items.size() == 1 and lines.any(func(s: Array) -> bool: return s[0] == l.one.id), "just past it they feel something (%s)" % [lines])
	check(pock.mind(l, me, 1, "phone") > easy_ + 0.3, "and keep a hand on it")


# --------------------------------------------------------------------------------------------------------------------- keys
func _keys() -> void:
	var slot := _slot(func(l: Residents.Life) -> bool: return sec.car_of(l.one.slot) != null and not l.one.title in Pockets.table().valet.titles)
	check(slot >= 0, "somebody here owns a car")
	if slot < 0:
		return
	var r := sec.car_of(slot)
	r.sec |= Lock.LOCKED | Lock.COLD
	var l := await _mark(slot)
	await _lift(l, "keys")
	check(pock.items.size() == 1 and pock.items[0].cars == [r.id], "their keys: %s" % [notes])
	var fits: Array = play.cars.rows.values().filter(func(c: Cars.Row) -> bool: return me.keys.has(c.id)).map(func(c: Cars.Row) -> int: return c.id)
	check(fits == [r.id], "for that car and no other %s" % [fits])
	# Two cars side by side: theirs and one just like it.
	for old: Cars.Row in play.cars.rows.values():
		if old != r and old.at.distance_to(AT) < 40.0:
			play.cars.remove(old.id)
	var twin: Cars.Row = play.cars.add(r.model, 1, AT + Vector3(9, -0.2, 0), 0.0)
	twin.sec = Lock.LOCKED | Lock.COLD | 1
	folk._vanish(l)
	me.put(AT + Vector3(6, 0, 4))
	await _until(func() -> bool: return twin.car != null, 8.0)
	await _beside(twin)
	await _press(Cmd.B.ENTER)
	await _wait(1.0)
	check(me.mode != Body.Mode.RIDE and twin.sec & Lock.LOCKED != 0, "the one next to it stays locked")
	play.cars.remove(twin.id)
	await _wait(0.5)
	play.cars.put(r, Vector3(AT.x + 9.0, 4.05 + float(Models.row(r.model).shape.ride), AT.z), Quaternion.IDENTITY)
	await _until(func() -> bool: return r.car != null and r.at.distance_to(AT) < 12.0, 8.0)
	await _wait(0.8)
	await _beside(r)
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 5.0)
	check(me.mode == Body.Mode.RIDE and r.sec & Lock.HOT == 0, "theirs opens (%s %s at %s, us %s %s)" % [_word("enter"), r.model, r.at, me.at(), Body.Mode.keys()[me.mode]])
	await _until(func() -> bool: return r.car != null and (r.car.drivetrain.running), 4.0)
	check(r.car != null and (r.car.drivetrain.running), "and starts with the key")


func _home() -> void:
	var room: Rooms.Room = null
	var slot := -1
	for x: Rooms.Room in play.burglary.inside.all:
		slot = _slot(func(l: Residents.Life) -> bool: return l.one.home == x.door)
		if slot >= 0 and x.of.use == "apartments":
			room = x
			break
	check(room != null, "somebody lives behind a door")
	if room == null:
		return
	var l := await _mark(slot)
	await _lift(l, "keys")
	check(me.latch.keys() == [room.leaf], "their key is for that door %s" % [me.latch.keys()])
	Clock.game_s = floorf(Clock.game_s / Days.DAY) * Days.DAY + 26.0 * Days.H
	folk._vanish(l)
	for o: Residents.Life in folk.out.values():
		if o.at.distance_to(room.at) < 60.0:
			folk._vanish(o)
	me.put(room.spot([float(room.of.door), 0.15, 0.75]))
	await _until(func() -> bool: return room.ready and Streamer.running() and play.players._stands(me), 12.0)
	await _wait(0.5)
	for o: Residents.Life in folk.lives:         # and nobody comes home just now
		if o.one.home == room.door and o.mode != Residents.M.GONE:
			folk.send_away(o, "hospital", Clock.game_s + 6.0 * Days.H)
	var doors: Object = play.burglary.inside.doors
	if absf(doors.list[room.leaf].goal) > 0.3:       # whoever left last
		doors._say(room.leaf, 0.0, 2.0, doors.list[room.leaf].flags, "shut")
	await _until(func() -> bool: return doors.locked(room.leaf), 12.0)
	note("the door: %s, goal %.2f, open %s" % [doors.locked(room.leaf), doors.list[room.leaf].goal, play.burglary.inside.is_open(room)])
	var to: Vector3 = doors.handle(room.leaf) - me.at()
	cmd.yaw = atan2(-to.x, -to.z)
	cmd.aim_yaw = cmd.yaw
	await _wait(0.4)
	check(_word("use") == "UNLOCK IT", "the prompt says so: %s" % _word("use"))
	var heard: Array = []
	var hear := func(i: int, how: String, _at: Vector3) -> void:
		if i == room.leaf:
			heard.append(how)
	doors.went.connect(hear)
	await _press(Cmd.B.USE)
	await _wait(0.6)
	doors.went.disconnect(hear)
	check(not doors.locked(room.leaf) and not heard.has("kick"), "it opens without a kick %s" % [heard])


# ----------------------------------------------------------------------------------------------------------------- they notice
func _missed() -> void:
	var slot := _slot(func(l: Residents.Life) -> bool: return sec.car_of(l.one.slot) != null)
	var r := sec.car_of(slot)
	var l := await _mark(slot)
	await _lift(l, "keys")
	await _lift(l, "wallet")
	check(pock.items.size() == 2, "keys and a wallet")
	var g: Dictionary = pock._state.gone[l.one.id]
	check(float(g.due.wallet) > Clock.game_s + 1.9 * Days.H, "hours go by before they reach for it")
	await _wait(2.5)
	check(calls.is_empty(), "nobody knows yet")
	pock._missing(l.one.id, 0.0)
	await _wait(2.5)
	check(calls.size() >= 1 and calls[0].what == "pickpocket" and not (calls[0].desc as Dictionary).is_empty(), "then they report it: %s" % [calls[0].get("desc") if not calls.is_empty() else {}])
	check(calls.size() >= 1 and calls[0].who == "", "without a name")
	check(lines.any(func(s: Array) -> bool: return s[0] == l.one.id), "and say so (%s)" % [lines])
	check(pock.items.all(func(i: Dictionary) -> bool: return bool(i.told)), "our list says reported")
	check(me.keys.has(r.id), "the keys still turn")
	g.locks = Clock.game_s - 1.0
	await _wait(2.5)
	check(not me.keys.has(r.id) and pock.items.size() == 1, "until the locksmith was there")
	Clock.game_s += 31.0 * Days.H
	g.due.clear()
	await _wait(2.5)
	check(not pock.bare.has(l.one.id) or pock.bare[l.one.id] == 0, "a day later they carry a new one")


func _caught() -> void:
	var l := await _mark(24, {"calm": 0.1, "brave": 0.3, "honest": 0.9})
	var o := _stage(25, AT + Vector3(3, -0.05, -2), 0.6, {"honest": 0.9, "brave": 0.6})
	o.held = 60.0
	l.gesture = 0
	await _lift(l, "wallet", 9.0)
	check(pock.items.is_empty() and notes.any(func(t: String) -> bool: return t.contains("WRIST")), "well off the green they have us (%s)" % [notes])
	check(lines.any(func(s: Array) -> bool: return s[0] == l.one.id), "and shout")
	await _wait(1.5)
	check(play.minds.memory.opinion(l.one.slot, play.minds.who(Players.id_of(1)), Clock.game_s) < 0.0, "they won't forget it")
	await _until(func() -> bool: return not calls.is_empty(), 25.0)
	check(calls.any(func(c: Dictionary) -> bool: return c.what == "pickpocket"), "somebody calls it in")
	# An arrest empties our pockets of theirs.
	folk._vanish(l)
	folk._vanish(o)
	var m := await _mark(26, {"calm": 0.9})
	await _lift(m, "keys")
	check(pock.items.size() == 1, "another one (%s, %s, %.2f)" % [notes, Body.Mode.keys()[me.mode], me.stun])
	play.police.freed.emit(Players.id_of(1))
	await _wait(0.2)
	check(pock.items.is_empty() and me.latch.is_empty(), "the police keep what isn't ours")


func _valet() -> void:
	var at_door := func(l: Residents.Life) -> int:
		return pock._valet(folk.walks.door(l.one.work), null).size() if l.one.work >= 0 else 0
	var slot := _slot(func(l: Residents.Life) -> bool: return l.one.title == "porter" and int(at_door.call(l)) > 0)
	if slot < 0:                       # no hotel on the small map: somebody gets the job
		slot = _slot(func(l: Residents.Life) -> bool: return int(at_door.call(l)) > 1 and sec.car_of(l.one.slot) == null)
		folk.lives[slot].one.title = "porter"
	var l := await _mark(slot)
	await _lift(l, "keys")
	check(pock.items.size() == 1 and (pock.items[0].cars as Array).size() >= 1, "a porter's ring: %s" % [pock.items[0].day if not pock.items.is_empty() else []])
	for id: int in pock.items[0].cars if not pock.items.is_empty() else []:
		check(me.keys.has(id), "opens the %s" % Models.row(play.cars.rows[id].model).name)
	pock.show()
	var b := pock.board()
	check(b.list.size() == 1 and String(b.list[0][1]).contains("KEYS"), "the list shows it %s" % b)
	pock.ask(b.list[0][0])
	b = pock.board()
	check(b.list.any(func(x: Array) -> bool: return String(x[1]).contains(" FT ")), "and where they stand %s" % b)
	pock.show()
	pock.show()
	check(pock.board().is_empty(), "and goes away")


func _papers() -> void:
	var key := Wallet.key_of(1)
	Game.state.people.erase("aliases")
	Bank.change(1, 5000, "test")
	Wallet.change(1, 5000, &"test")
	var l := await _mark(28, {"calm": 0.9})
	await _lift(l, "wallet")
	pock.page = 0
	pock.ask("papers")
	await _wait(0.3)
	var list: Array = Aliases.of(key).list
	check(list.size() == 1 and list[0].name == l.one.name and int(list[0].of) == l.one.id, "their name with our photo %s" % [list])
	if list.is_empty():
		return
	check(not bool(pock.items[0].get("id", false)), "there was only one ID")
	list[0].ready = Clock.game_s
	check(Aliases.use(key, int(list[0].n), Clock.game_s) and Aliases.passes(Aliases.used(key)) > 0.9, "it holds up")
	pock._missing(l.one.id, 0.0)
	await _wait(2.5)
	check(Aliases.passes(Aliases.used(key)) < 0.35, "until they report it")
	Game.state.people.erase("aliases")


func _back() -> void:
	var l := await _mark(30, {"calm": 0.9})
	await _lift(l, "phone")
	check(pock.items.size() == 1 and (pock.items[0].day as Array).size() >= 1, "a phone knows its owner's day %s" % [pock.items[0].get("day") if not pock.items.is_empty() else []])
	pock.open = true
	pock.page = 0
	await _wait(0.2)
	check(pock.board().list.any(func(x: Array) -> bool: return x[0] == "back"), "they stand right there: %s" % pock.board())
	pock.ask("back")
	await _wait(0.4)
	check(pock.items.is_empty() and int(pock.bare[l.one.id]) == 0, "given back")
	check(play.minds.memory.opinion(l.one.slot, play.minds.who(Players.id_of(1)), Clock.game_s) > 0.0, "and they like us for it")


func _easy() -> void:
	var l := await _mark(32)
	l.one.cash = 30
	l.held = 60.0
	var up := func(_dt: float) -> void: l.gesture = Residents.HANDS
	Clock.tick.connect(up)
	await _wait(0.2)
	_hold(l.one.id, "wallet")
	await _wait(0.5)
	check(not pock.mine.is_empty() and bool(pock.mine.loose), "with their hands up it only takes a moment")
	await _until(func() -> bool: return pock.items.size() == 3, 3.0)
	Clock.tick.disconnect(up)
	Input.action_release(&"p_use")
	check(pock.items.size() == 3, "everything (%s)" % [notes])
	check(pock._dice != null and play.minds.memory.opinion(l.one.slot, play.minds.who(Players.id_of(1)), Clock.game_s) < 0.0, "they know what that was")


# ---------------------------------------------------------------------------------------------------------------- the guest
func _guest_lifts() -> void:
	DirAccess.remove_absolute(OUT)
	check(Game.host() == OK, "the district can be hosted")
	var l := await _mark(34, {"calm": 1.0})
	l.one.cash = 41
	me.put(AT + Vector3(8, 0, 6))
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/pickpocket_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	await _wait(3.0)
	(play.players.bodies[2] as Body).put(AT)
	await _until(func() -> bool:
		l.held = 60.0
		l.at = AT + Vector3(0, -0.05, -0.75)
		l.yaw = 0.0
		return FileAccess.file_exists(OUT), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	note("guest: %s" % JSON.stringify(x))
	check(x is Dictionary and x.what == "wallet" and int(x.items) == 1 and int(x.bare) == 1, "a guest lifts a wallet with 150 ms")
	check(pock.loot(2).size() == 1 and l.one.cash == 0 and pock.items.is_empty(), "it is theirs, not ours")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _up(), 15.0)
	play = get_tree().current_scene
	me = play.players.mine()
	pock = play.pockets
	play.players.read_input = func() -> Cmd: return cmd
	var out := {"what": "", "items": 0, "bare": 0}
	await _until(func() -> bool: return Net.clock.synced and play.players._stands(me) and not play._dip.is_empty(), 40.0)
	await _wait(0.5)
	if not play._dip.is_empty():
		var id := int(play._dip.id)
		out.what = play._dip.what
		for n in 3:
			_hold(id, "wallet")
			await _until(func() -> bool: return not pock.mine.is_empty(), 2.0)
			if not pock.mine.is_empty():
				await _until(func() -> bool: return absf(Pockets.needle(float(pock.mine.t), float(pock.mine.s)) - float(pock.mine.mid)) < 0.04 and float(pock.mine.t) > 0.5, 5.0)
				Input.action_release(&"p_use")
				await _until(func() -> bool: return pock.mine.is_empty(), 1.0)
			await _until(func() -> bool: return not pock.items.is_empty(), 1.5)
			if not pock.items.is_empty():
				break
		out.items = pock.items.size()
		out.bare = int(pock.bare.get(id, 0))
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await _wait(5.0)
	get_tree().quit()


# ---------------------------------------------------------------------------------------------------------------------- tools
func _beside(r: Cars.Row) -> void:
	var p: Dictionary = play.cars.place(r.id, 0, 0.0)
	me.put((p.at as Vector3) + Vector3.UP * 0.05)
	cmd = Cmd.new()
	cmd.yaw = atan2(me.at().x - r.at.x, me.at().z - r.at.z)
	await _wait(0.4)


func _press(b: int, s: float = 0.1) -> void:
	cmd.buttons = b
	await _wait(s)
	cmd.buttons = 0
	await _wait(0.05)


func _word(act: String) -> String:
	for c: Dictionary in me.choices():
		if c.act == act:
			return c.text
	return ""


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
	folk._rank(l)
	return l


func _clear() -> void:
	if me.mode == Body.Mode.RIDE:
		me.fall(Vector3.ZERO, 0.1)
	me.put(AT)
	cmd = Cmd.new()
	for l: Residents.Life in folk.out.values():
		if l.at.distance_to(AT) < 170.0:
			folk._vanish(l)
			l.mode = M.IN
			l.plan = [l.plan[-1]] as Array[Days.Step]
			l.plan[0].until = Clock.game_s + Days.DAY * 20.0
			l.k = 0
	play.minds._calls.clear()
	play.minds._recent.clear()
	for slot: int in play.minds.memory.store.keys():
		play.minds.memory.forget(slot)
	sec.watched.clear()
	sec.coming.clear()
	pock.lose(1)
	pock.wary.clear()
	pock.bare.clear()
	pock._state.gone.clear()
	pock._state.skill.clear()
	(Game.state.people.get("swag", {}) as Dictionary).clear()
	notes.clear()
	lines.clear()
	calls.clear()
	taken.clear()


func _up() -> bool:
	return get_tree().current_scene != null and get_tree().current_scene.name == "Play"


func _wait(s: float) -> void:
	for i in ceili(s * 60.0):
		await get_tree().physics_frame


func _until(ok: Callable, s: float) -> void:
	var t0 := Engine.get_physics_frames()
	while not bool(ok.call()) and Engine.get_physics_frames() - t0 < s * 60.0:
		await get_tree().physics_frame
