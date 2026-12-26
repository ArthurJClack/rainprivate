extends "res://tools/tests/store_test.gd"
## Card games in bars (src/economy/cards.gd), on the waterfront: what hands are worth, side pots, locals who come and play,
## money that never gets lost, a player who sits down, bets, hides a card and is caught, a gun that empties the table, saves,
## and a guest at the same table. `-- only <part ...>`.

const Cards := preload("res://src/economy/cards.gd")
const Poker := preload("res://src/economy/poker.gd")
const Players := preload("res://src/actors/players.gd")
const Spots := preload("res://src/actors/spots.gd")

var cards: Cards


func _title() -> String:
	return "CARDS"


func _cheap() -> void:
	check(Cost.avg(&"cards") < 0.15, "the games cost %.3f ms a frame, %.3f at most" % [Cost.avg(&"cards"), Cost.peak(&"cards")])


func _parts() -> Array:
	cards = play.cards
	cards.noted.connect(func(t: String) -> void:
		notes.append(t)
		note("told: " + t))
	return [["hands", _hands], ["where", _where], ["locals", _locals], ["sits", _sits], ["cheats", _cheats], ["gun", _gun], ["saved", _saved], ["guest", _guest_sees]]


# ------------------------------------------------------------------------------------------------------------------- help
static func _c(text: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for w in text.split(" "):
		out.append(Poker.RANKS.find(w.left(-1)) * 4 + "shcd".find(w.right(1)))
	return out


## A house with a table somebody plays at today, `over`: not in the shop itself.
func _house(over: bool) -> Vault.Place:
	for d in 12:
		for p in vault.all:
			if int(p.room.of.get("tables", 0)) > 0 and Cards.on(p.id, p.kind != "cardroom", 0, Clock.day()) and (p.kind != "cardroom") == over:
				return p
		Clock.game_s += Days.DAY
	return null


## In a chair, or beside the table (-1), with people at it.
func _at_table(p: Vault.Place, chair: int, cash: int = 1000) -> Cards.Table:
	_hour(20.0)
	if me.mode == Body.Mode.REST:      # still in the chair of the last part
		await _tap()
		await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 3.0)
	me.put(p.room.spot([float(p.room.of.door), 7.0]) + Vector3.UP * 0.3)      # they are there before we come in
	await _until(func() -> bool: return p.room.ready and Streamer.running() and play.players._stands(me), 14.0)
	_staff(p, true)
	(cards._state.shut as Dictionary).clear()
	(cards._state.banned as Dictionary).clear()
	await _until(func() -> bool: return vault.is_open(p) and cards.tables.has(p.i * 16), 6.0)
	play.police.amnesty()
	notes.clear()
	lines.clear()
	Game.state.cash[Wallet.key_of(1)] = cash
	var t: Cards.Table = cards.tables.get(p.i * 16)
	if t == null:
		return null
	await _until(func() -> bool: return t.taken() == 0, 5.0)      # who sat there last time was sent home just now
	await _until(func() -> bool: return t.taken() >= 2, 120.0)      # some were asked in the last part and still have 100 m to walk
	if chair >= 0:
		await _sit(t, me, cmd)
	else:
		me.put(p.room.spot(t.row().sits[0].way[-1]) + Vector3.UP * 0.05)
	return t


func _sit(t: Cards.Table, b: Body, c: RefCounted) -> void:
	var free := range(Cards.SEATS).filter(func(i: int) -> bool: return t.seats[i].who == 0)
	if free.is_empty():
		return
	b.put(t.p.room.spot(t.row().sits[free[0]].way[-1]) + Vector3.UP * 0.05)
	await _wait(0.5)
	if c != null:
		check(b.prompt() == "SIT DOWN", "beside a free chair: \"%s\"" % b.prompt())
		await _tap()
		await _wait(0.4)


func _tap() -> void:
	cmd.buttons = Cmd.B.USE
	await _wait(0.12)
	cmd.buttons = 0
	await _wait(0.15)


## All there is on that table, $.
static func _sum(t: Cards.Table) -> int:
	var out := t.pot + t.loose
	for s in t.seats:
		out += s.stack
	return out


func _mine(t: Cards.Table) -> Cards.Seat:
	for s in t.seats:
		if s.peer == 1:
			return s
	return Cards.Seat.new()


func _may(what: String) -> bool:
	return cards.choices().any(func(c: Array) -> bool: return c[1] == what)


# ------------------------------------------------------------------------------------------------------------------ parts
func _hands() -> void:
	var up := ["As Kd 9h 7c 5s 3d 2h", "2s 2d 9h 7c 5s 3d Kh", "2s 2d 9h 9c 5s 3d Kh", "4s 4d 4h 9c Js 2d Kh", "As 2d 3h 4c 5s 9d Kh", "2s 3s 4s 5d 6s 7d 8h", "2s 9s 4s Ks 6s 7d 8h", "4s 4d 4h 9c 9s 2d Kh", "4s 4d 4h 4c 9s 2d Kh", "5h 6h 7h 8h 9h 9d 9s"]
	var last := -1
	for i in up.size():
		var v := Poker.value(_c(up[i]))
		check(v > last, "%s beats what came before it (%d)" % [up[i], v >> 20])
		last = v
	check(Poker.value(_c("As Kd Qh Jc 9s 3d 2h")) == Poker.value(_c("Ah Kc Qs Jd 9c 4d 2s")), "the sixth card doesn't count")
	check(Poker.shares([100, 100, 40], [5, 9, 9]) == [0, 160, 80] or Poker.shares([100, 100, 40], [5, 9, 9]) == [0, 180, 60], "a split with somebody who ran out of money: %s" % [Poker.shares([100, 100, 40], [5, 9, 9])])
	check(Poker.shares([100, 100, 40], [5, 6, 9]) == [0, 120, 120], "who ran out wins only what they matched: %s" % [Poker.shares([100, 100, 40], [5, 6, 9])])
	check(Poker.shares([50, 100, 0], [3, -1, -1]) == [150, 0, 0], "whoever folds leaves it there")
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var aces := Poker.odds(_c("As Ad"), PackedInt32Array(), 1, 1500, dice)
	var bad := Poker.odds(_c("7s 2d"), PackedInt32Array(), 1, 1500, dice)
	check(absf(aces - 0.85) < 0.04 and absf(bad - 0.35) < 0.05, "two aces win %.2f, a seven and a two %.2f" % [aces, bad])


func _where() -> void:
	var with := vault.all.filter(func(p: Vault.Place) -> bool: return int(p.room.of.get("tables", 0)) > 0)
	var today := with.filter(func(p: Vault.Place) -> bool: return Cards.plays(p.room.of, Clock.day()))
	check(with.size() >= 3 and not today.is_empty(), "%d houses with card tables, %d play today" % [with.size(), today.size()])
	var p := _house(true)
	check(p != null, "one of them is in no card room")
	if p == null:
		return
	_hour(15.0)
	me.put(p.room.spot([float(p.room.of.door), 2.0]) + Vector3.UP * 0.3)
	await _until(func() -> bool: return p.room.ready, 14.0)
	var list: Array = p.room.row.tables
	check(list.size() == int(p.room.of.tables), "the bake counted right: %d" % list.size())
	for t: Dictionary in list:
		check((t.sits as Array).size() == 4 and (t.sits as Array).all(func(s: Dictionary) -> bool: return (s.way as Array).size() >= 2), "four chairs, and a way to each")


func _locals() -> void:
	var p := _house(true)
	var t := await _at_table(p, -1)
	check(t != null and t.taken() >= 2, "%s: %d sit there" % [p.room.of.name, t.taken() if t != null else 0])
	if t == null:
		return
	var had := cards.count.duplicate()
	var sum := _sum(t)
	var bad := 0
	var hands := t.hand
	var was: Dictionary = Cards.table().duplicate()
	Cards.table().merge({"think": [0.2, 0.5], "deal": 0.2, "show": 0.6, "next": 0.3}, true)
	var stop := Time.get_ticks_msec() + 45_000
	var who := t.seats.map(func(s: Cards.Seat) -> int: return s.who)
	while t.hand < hands + 12 and Time.get_ticks_msec() < stop:
		await get_tree().physics_frame
		var now := t.seats.map(func(s: Cards.Seat) -> int: return s.who)
		if now == who:
			bad += int(_sum(t) != sum)
		who = now
		sum = _sum(t)
	check(t.hand >= hands + 8, "%d hands played, %d bets, %d folds" % [t.hand - hands, int(cards.count.bets) - int(had.bets), int(cards.count.folds) - int(had.folds)])
	Cards.table().merge(was, true)
	check(bad == 0, "not a dollar gets lost or made (%d)" % bad)
	note("%d hands, %d bets, %d folds" % [t.hand - hands, int(cards.count.bets) - int(had.bets), int(cards.count.folds) - int(had.folds)])
	check(int(cards.count.bets) > int(had.bets) and int(cards.count.folds) > int(had.folds), "they bet, and they fold")
	for s in t.seats:
		if s.life != null:
			check(s.life.pose == 1 and s.life.at.distance_to(t.at()) < 1.6, "%s sits at the table" % s.life.one.name)
			break
	check(not p.told.has(1) or float(p.told[1]) < 1.0, "nobody tells us this is staff only")


func _sits() -> void:
	var p := _house(true)
	var t := await _at_table(p, 0)
	check(me.mode == Body.Mode.REST and _mine(t).who != 0, "we sit")
	await _until(func() -> bool: return _may("buy"), 3.0)
	check(_may("buy"), "and can buy in: %s" % [cards.choices()])
	cards.ask("buy")
	await _until(func() -> bool: return _mine(t).stack > 0, 2.0)
	var put := int(Cards.table().buy) * t.unit
	check(_mine(t).stack == put and Wallet.has(1) == 1000 - put, "$%d on the table, $%d in the pocket" % [_mine(t).stack, Wallet.has(1)])
	await _until(func() -> bool: return cards.hand.size() == 2, 60.0)
	check(cards.hand.size() == 2 and cards.hand == _mine(t).cards, "two cards")
	await _until(func() -> bool: return _may("call"), 30.0)
	check(_may("fold") and _may("call"), "our turn: %s" % [cards.choices().map(func(c: Array) -> String: return c[2])])
	var bet := _mine(t).put
	if _may("raise"):
		cards.ask("raise")
	else:
		cards.ask("call")
	await _wait(0.3)
	check(_mine(t).put > bet or t.high == 0, "$%d of ours in the pot" % _mine(t).put)
	# On to the end of the hand, always calling.
	var hand := t.hand
	var stop := Time.get_ticks_msec() + 60_000
	while t.hand == hand and t.phase != Cards.P.SHOW and t.phase != Cards.P.WAIT and Time.get_ticks_msec() < stop:
		if _may("call"):
			cards.ask("call")
		await _wait(0.2)
	check(t.phase == Cards.P.SHOW, "somebody wins it")
	var mine := _mine(t).stack
	var pocket := Wallet.has(1)
	cmd.buttons = Cmd.B.USE
	await _wait(0.12)
	cmd.buttons = 0
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 3.0)
	await _wait(0.3)
	check(Wallet.has(1) == pocket + mine, "up again, and the $%d come along" % mine)
	check(cards.hand.is_empty() and cards.choices().is_empty(), "nothing more to do there")
	check(p.room.holds(me.at()) and play.players._stands(me), "we stand beside the chair")


func _cheats() -> void:
	var p := _house(true)
	var t := await _at_table(p, 0)
	await _until(func() -> bool: return _may("buy"), 3.0)
	cards.ask("buy")
	await _until(func() -> bool: return _may("hide"), 60.0)
	check(_may("hide"), "a card could go up the sleeve: %s" % [cards.choices().map(func(c: Array) -> String: return c[2])])
	var was: Dictionary = Cards.table().duplicate()
	Cards.table().watched = 0.0
	Cards.table().missed = 0.0
	cards.ask("hide")
	await _wait(0.3)
	check(_mine(t).sleeve >= 0 and cards.sleeve == _mine(t).sleeve and _mine(t).folded, "there it is, the rest is folded")
	await _until(func() -> bool: return _may("swap"), 60.0)
	check(not t.deck.has(cards.sleeve), "it isn't in the deck any more")
	Cards.table().watched = 1.0
	Cards.table().missed = 1.0
	var pocket := Wallet.has(1)
	cards.ask("swap")
	await _wait(0.4)
	Cards.table().watched = was.watched
	Cards.table().missed = was.missed
	check(notes.has("CAUGHT CHEATING") and _mine(t).stack == 0, "with everybody looking it goes wrong")
	check(Wallet.has(1) == pocket, "what was on the table is theirs")
	me.put(p.room.spot(t.row().sits[0].way[-1]))
	await _wait(0.3)
	check(not cards.lets_in(1, p), "not in this house for a while")


func _gun() -> void:
	var p := _house(true)
	var t := await _at_table(p, -1)
	await _until(func() -> bool: return t.phase >= Cards.P.FLOP and t.phase <= Cards.P.RIVER, 60.0)
	var sum := _sum(t)
	me.arms.take("wasp", 7, 30)
	cmd.slot = me.arms.has("wasp")
	await _wait(0.8)
	sum = _sum(t)
	cmd.hands = Cmd.H.FIRE
	await _wait(0.1)
	cmd.hands = 0
	await _until(func() -> bool: return t.loose > 0, 5.0)
	cmd.slot = 0
	check(t.loose == sum and t.loose > 0, "everybody runs and leaves $%d" % t.loose)
	var at := t.at()
	me.put(p.room.spot(t.row().sits[0].way[-1]) + Vector3.UP * 0.05)
	await _face(at)
	await _wait(0.3)
	check(me.prompt().begins_with("TAKE THE $"), "for whoever stands there: \"%s\"" % me.prompt())
	var pocket := Wallet.has(1)
	await _tap()
	await _wait(0.2)
	check(Wallet.has(1) > pocket and Wallet.has(1) - pocket + t.loose == sum, "$%d taken" % (Wallet.has(1) - pocket))
	check(float((cards._state.shut as Dictionary).get(p.id, 0.0)) > Clock.game_s, "nobody plays there tonight")
	t.loose = 0                        # pockets are full: the rest is not for the next part


func _saved() -> void:
	cards._state.owed[Wallet.key_of(1)] = 240
	cards._back = (cards._state.owed as Dictionary).duplicate()
	var had := Wallet.has(1)
	var p := _house(true)
	me.put(p.room.spot([float(p.room.of.door), 2.0]) + Vector3.UP * 0.3)
	(cards._state.shut as Dictionary).clear()
	await _until(func() -> bool: return Wallet.has(1) == had + 240, 10.0)
	check(Wallet.has(1) == had + 240 and not (cards._state.owed as Dictionary).has(Wallet.key_of(1)), "what lay on the table when the world stopped is back in the pocket")


func _guest_sees() -> void:
	var p := _house(true)
	check(Game.host() == OK, "the district can be hosted")
	var t := await _at_table(p, 0)
	await _until(func() -> bool: return _may("buy"), 3.0)
	cards.ask("buy")
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(OUT)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/cards_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 30.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	b.put(p.room.spot(t.row().sits[0].way[-1]) + Vector3.UP * 0.05)
	Game.state.cash[Wallet.key_of(2)] = 900
	Wallet.change(2, 0, &"test")
	await _until(func() -> bool: return t.seats.any(func(s: Cards.Seat) -> bool: return s.who == 0), 60.0)
	for i in Cards.SEATS:
		if t.seats[i].who == 0:
			b.put(p.room.spot(t.row().sits[i].way[-1]) + Vector3.UP * 0.05)
	var stop := Time.get_ticks_msec() + 70_000
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() < stop:
		if _may("call"):
			cards.ask("call")
		await _wait(0.2)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(bool(x.sat), "the guest sits down too")
	check(int(x.stack) > 0 and int(x.hand) == 2, "buys in and gets two cards")
	check(int(x.mine) == 0, "and can't see ours")
	check(int(x.acts) > 0, "bets with us")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	_parts()
	var x := {"sat": false, "stack": 0, "hand": 0, "mine": 0, "acts": 0, "chips": 0}
	await _until(func() -> bool: return not cards.tables.is_empty() and me.prompt() == "SIT DOWN", 60.0)
	for i in 10:
		await _tap()
		if me.mode == Body.Mode.REST:
			break
		await _wait(1.0)
	x.sat = me.mode == Body.Mode.REST
	await _until(func() -> bool: return _may("buy"), 10.0)
	cards.ask("buy")
	var id := Players.id_of(Net.my_peer())
	await _until(func() -> bool: return not cards.seat_of(id).is_empty() and (cards.seat_of(id)[0] as Cards.Table).seats[cards.seat_of(id)[1]].stack > 0, 6.0)
	if not cards.seat_of(id).is_empty():
		x.stack = (cards.seat_of(id)[0] as Cards.Table).seats[cards.seat_of(id)[1]].stack
	await _until(func() -> bool: return cards.hand.size() == 2, 45.0)
	x.hand = cards.hand.size()
	for t: Cards.Table in cards.tables.values():
		for s in t.seats:
			x.mine += s.cards.size()
	var stop := Time.get_ticks_msec() + 25_000
	while int(x.acts) < 2 and Time.get_ticks_msec() < stop:
		if _may("call"):
			cards.ask("call")
			x.acts += 1
			await _until(func() -> bool: return not _may("call"), 3.0)
		await _wait(0.2)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()
