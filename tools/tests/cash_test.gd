extends "res://tools/tests/test_base.gd"
## Money (src/economy/cash.gd, crew.gd): what pockets hold, cash machines and their limits, what the police and dying cost,
## money on the ground, hot goods and the fence, the crew's account, a stake, the bank's books in a case. `-- only <part ...>`.

const Baker := preload("res://src/bake/baker.gd")
const Cash := preload("res://src/economy/cash.gd")
const Crew := preload("res://src/economy/crew.gd")
const Bank := preload("res://src/economy/bank.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Burglary := preload("res://src/interiors/burglary.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Police := preload("res://src/police/police.gd")
const Book := preload("res://src/police/book.gd")
const Players := preload("res://src/actors/players.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Cost := preload("res://src/core/cost.gd")
const Save := preload("res://src/core/save.gd")
const OUT := "user://tests/cash.json"

var play: Node
var cash: Cash
var me: Body
var cmd := Cmd.new()
var notes: Array = []
var pulls: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	cash = play.cash
	me = play.players.mine()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.stores, Game.state.props, Game.state.left, Game.state.smuggling]:
		d.clear()
	Clock.game_s = 8.0 * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	cash.noted.connect(func(t: String) -> void:
		notes.append(t)
		note("told: " + t))
	play.burglary.noted.connect(func(t: String) -> void:
		notes.append(t)
		note("told: " + t))
	Events.bank_pulled.connect(func(id: int, agency: int, uses: int, flags: int) -> void: pulls.append([id, agency, uses, flags]))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 14.0)
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["where", _where], ["atm", _atm], ["pockets", _pockets], ["busted", _busted], ["wasted", _wasted], ["fence", _fence], ["crew", _crew], ["stake", _stake], ["pull", _pull], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			notes.clear()
			play.police.amnesty()
			await (p[1] as Callable).call()
	note("cash %.3f ms a frame now, %.3f at most; drawing %.3f" % [Cost.avg(&"cash"), Cost.peak(&"cash"), Cost.avg(&"atm_view")])
	check(Cost.avg(&"cash") < 0.12, "cheap enough")
	Game.to_menu()
	await get_tree().process_frame
	done("CASH")


# ------------------------------------------------------------------------------------------------------------------- help
func _give(sum: int) -> void:
	Game.state.cash[Wallet.key_of(1)] = 0
	Wallet.change(1, sum, &"test")


func _account(sum: int) -> void:
	Game.state.people.erase("bank")
	Bank.account(1).sum = sum


## In front of that machine, looking at it.
func _stand_at(a: Cash.Atm) -> void:
	me.put(a.at + Vector3(sin(a.yaw), 0, cos(a.yaw)) * 0.85 + Vector3.UP * 0.25)
	cmd.move = Vector2.ZERO
	cmd.yaw = a.yaw
	cmd.aim_yaw = a.yaw
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me) and a.body != null, 14.0)
	await _wait(0.4)


func _tap() -> void:
	cmd.buttons = Cmd.B.USE
	await _wait(0.1)
	cmd.buttons = 0
	await _wait(0.15)


func _say(what: String) -> void:
	cash.ask(what)
	await _wait(0.15)


func _bags() -> Array:
	return play.loads.all.values().filter(func(l: Object) -> bool: return l.goods == "sack")


func _in(l: Object, item: String = "cash") -> int:
	return play.loads.bags.count(l.rec.stacks, item)


# ------------------------------------------------------------------------------------------------------------------ parts
func _where() -> void:
	var branches := cash.all.filter(func(a: Cash.Atm) -> bool: return a.branch)
	note("%d cash machines, %d at the bank itself" % [cash.all.size(), branches.size()])
	check(cash.all.size() > 15 and cash.all.size() < 90 and branches.size() >= 5, "enough of them, and not at every door")
	var bad: Array = []
	for k in range(0, cash.all.size(), maxi(cash.all.size() / 8, 1)):
		var a := cash.all[k]
		await _stand_at(a)
		var from: Vector3 = play.world.from_world(a.at.x, a.at.y + 1.0, a.at.z)
		var dir := Vector3(sin(a.yaw), 0, cos(a.yaw))
		var space: PhysicsDirectSpaceState3D = play.world.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from + dir * 0.4, from - dir * 0.9)
		q.exclude = [a.body.get_rid()]
		if space.intersect_ray(q).is_empty():
			bad.append([a.place, "no wall behind it"])
		if cash.near(me) != a.n + 1 or me.prompt() != "CASH MACHINE":
			bad.append([a.place, "out of reach", me.prompt(), me.at() - a.at])
	check(bad.is_empty(), "each stands against a wall and can be used: %s" % [bad.slice(0, 4)])


func _atm() -> void:
	_account(3000)
	_give(1000)
	var far := cash.all.filter(func(a: Cash.Atm) -> bool: return not a.branch)
	var a: Cash.Atm = far[0]
	await _stand_at(a)
	await _tap()
	check(not cash.board.is_empty() and String(cash.board.title).contains("3000") and (cash.board.list as Array).size() <= 5, "it asks what we want: %s" % [cash.board])
	check(cash.busy.has(a.n), "and nobody else can use it")
	var uses: Array = Bank.account(1).uses
	check(uses.size() == 1 and (uses[0].desc as Dictionary).size() > 0 and absf(float(uses[0].t) - Clock.game_s) < 120.0, "the camera has us: %s" % [uses])
	await _say("out")
	await _say("out 400")
	check(Wallet.has(1) == 1400 and Bank.has(1) == 2597, "$400 out, and the fee ($%d, $%d)" % [Wallet.has(1), Bank.has(1)])
	await _say("out 100")
	await _say("out 400")
	check(Wallet.has(1) == 1500 and notes[-1].contains("LIMIT"), "the day's limit holds: %s" % notes[-1])
	await _say("out 123")
	check(Wallet.has(1) == 1500, "only what is on the keys")
	await _say("in")
	await _say("in all")
	check(Wallet.has(1) == 0 and Bank.has(1) == 2597 - 103 + 1500, "all of it in ($%d)" % Bank.has(1))
	_give(5000)
	await _say("in all")
	check(Wallet.has(1) == 2500 and Bank.account(1).flags == 1, "until the machine takes no more, and that much is written down")
	check((Bank.account(1).log as Array)[0][1].begins_with("Cash machine, "), "the books say where: %s" % [Bank.account(1).log[0]])
	Clock.game_s += Days.DAY
	check(cash.may_take(1) == 800 and cash.may_put(1) == 4000, "a new day, new limits")
	Clock.game_s -= Days.DAY
	me.put(me.at() + Vector3(sin(a.yaw), 0, cos(a.yaw)) * 4.0)
	await _wait(0.6)
	check(cash.board.is_empty() and not cash.busy.has(a.n), "walking off ends it")
	var b: Cash.Atm = cash.all.filter(func(o: Cash.Atm) -> bool: return o.branch)[0]
	await _stand_at(b)
	await _tap()
	var had := Bank.has(1)
	Bank.account(1).atm_out = 0
	await _say("out 40")
	check(Bank.has(1) == had - 40, "no fee at the bank's own")
	await _say("x")
	check(cash.board.is_empty(), "the card comes back")


func _pockets() -> void:
	for l: Object in _bags():
		play.loads.destroy(l, "test")
	me.slung = 0
	_give(0)
	await _wait(0.2)
	Wallet.change(1, 9000, &"test")
	await _wait(0.5)
	var bags := _bags()
	check(Wallet.has(1) == Wallet.pocket() and bags.size() == 1 and _in(bags[0]) == 9000 - Wallet.pocket(), "pockets hold $%d, the rest is in a bag" % Wallet.pocket())
	check(play.loads.place(bags[0]).distance_to(me.at()) < 2.5, "at our feet")
	# Nothing more goes in, and it stays in the bag.
	var had := _in(bags[0])
	me.holds = int(bags[0].n) + 1
	play.loads.bags.take_out(me)
	check(_in(bags[0]) == had and Wallet.has(1) == Wallet.pocket(), "full is full")
	Game.state.cash[Wallet.key_of(1)] = 5000
	play.loads.bags.take_out(me)
	check(_in(bags[0]) == had - 1000 and Wallet.has(1) == 6000, "as much as fits comes out")
	play.loads.bags.put_in(bags[0], "marked", 700)
	play.loads.bags.take_out(me)
	check(play.burglary.mine.any(func(t: Array) -> bool: return t[0] == "MARKED BILLS" and int(t[1]) == 700) and Wallet.has(1) == 6000, "marked bills are no money")
	me.holds = 0
	play.burglary.lose(1)
	# With a bag on the back it goes in there.
	me.slung = int(bags[0].n) + 1
	had = _in(bags[0])
	Wallet.change(1, 500, &"test")
	await _wait(0.3)
	check(_in(bags[0]) == had + 500 and Wallet.has(1) == 6000, "what is too much goes into the bag on our back")
	me.slung = 0
	play.loads.destroy(bags[0], "test")


func _busted() -> void:
	_give(2300)
	_account(900)
	play.burglary._swag(1).append(["GOLD RING", 300])
	play.police._arrest(Players.id_of(1), me, play.police.forces[0])
	check(Wallet.has(1) == 0 and play.burglary._swag(1).is_empty(), "busted: what we had on us is evidence")
	check(Bank.has(1) == 900, "the bank is safe")
	await _until(func() -> bool: return me.stun <= 0.0 and me.health > 0.0 and play.players._stands(me) and not play.police._jail.has(Players.id_of(1)), 25.0)


func _wasted() -> void:
	_give(1700)
	play.burglary._swag(1).append(["PEARLS", 240])
	var at := me.at()
	await _wait(0.2)
	play.combat._land(0, Players.id_of(1), 0, at + Vector3.UP, 500.0, true, false)
	await _wait(0.6)
	var lying: Array = play.left.near(at, 6.0, "money")
	var screen: Object = play.hud.busted
	check(screen.on() and screen._kind == "died" and screen._sum == 1700, "LIGHTS OUT, and what it cost ($%d)" % screen._sum)
	check(Wallet.has(1) == 0 and lying.size() == 1 and int(play.left.things[lying[0]].sum) == 1700, "wasted: $1700 lie where we fell %s" % [lying])
	if lying.is_empty():
		return
	var t: Dictionary = play.left.things[lying[0]]
	check(not play.left.open_part(t).has("_goods"), "nobody is told what else")
	check(absf((float(t.till) - Clock.game_s) / 30.0 - 300.0) < 25.0, "for five minutes (%.0f s)" % ((float(t.till) - Clock.game_s) / 30.0))
	await _until(func() -> bool: return me.health > 50.0 and me.stun <= 0.0 and me.mode == Body.Mode.GROUND and me.at().distance_to(at) > 8.0, 30.0)
	await _until(func() -> bool: return not screen.visible, 9.0)
	check(not screen.visible, "and light again where we wake up")
	me.put((t.at as Vector3) + Vector3(0.6, 0.2, 0))
	await _until(func() -> bool: return play.players._stands(me), 14.0)
	await _wait(0.4)
	check(me.prompt() == "TAKE $1700", "it can be taken back (%s)" % me.prompt())
	await _tap()
	check(Wallet.has(1) == 1700 and play.left.near(at, 6.0, "money").is_empty() and play.burglary._swag(1).size() == 1, "all of it")
	# Somebody else is faster.
	var n: int = play.left.put("money", me.at(), 0.0, {"sum": 90, "things": 0, "_goods": []})
	var l: Object = play.residents.lives[4]
	l.at = me.at() + Vector3(2, 0, 0)
	var was := float(l.one.traits.honest)
	l.one.traits.honest = 0.9
	play.residents.close[-4] = l
	cash._found(n)
	check(play.left.things.has(n), "the honest ones leave it") if play.residents.close.size() == 1 else null
	l.one.traits.honest = 0.1
	var had := int(l.one.cash)
	cash._found(n)
	check(not play.left.things.has(n), "the others don't")
	note("and has $%d now, not %d" % [l.one.cash, had])
	l.one.traits.honest = was
	play.residents.close.erase(-4)
	play.burglary.lose(1)


func _fence() -> void:
	var fences: Array = cash.inside.filter(func(r: Rooms.Room) -> bool: return Cash.is_fence(r))
	var plain: Array = cash.inside.filter(func(r: Rooms.Room) -> bool: return not r.of.is_empty() and Rooms.kit(r).get("buys", false) and not Cash.is_fence(r))
	note("fences: %s, pawn shops without one: %s" % [fences.map(func(r: Rooms.Room) -> String: return r.of.name), plain.map(func(r: Rooms.Room) -> String: return r.of.name)])
	check(not fences.is_empty(), "somebody has a back room")
	check(Burglary.offer(fences[0], ["WATCH", 400], 0) == 200 and Burglary.offer(fences[0], ["WATCH", 400], 3) == 116, "half of it, less with heat on you")
	check(Burglary.offer(fences[0], ["MARKED BILLS", 1000], 0) == 650, "marked bills are worth more")
	check(Cash.offer("WATCH", 400, 9) == 60, "but never nothing")
	check(Burglary.offer(fences[0], ["RADIOS", 100], 0) == 45, "the rest goes for what a pawn shop pays")
	_give(0)
	var swag: Array = play.burglary._swag(1)
	swag.assign([["WATCH", 400], ["RADIOS", 100]])
	if not plain.is_empty():
		check(Burglary.offer(plain[0], ["WATCH", 400], 0) == 0, "others don't touch it")
		play.burglary._sell(1, plain[0])
		check(Wallet.has(1) == 45 and play.burglary._swag(1) == [["WATCH", 400]] and notes.any(func(t: String) -> bool: return t.contains("ASK AT")), "they take the radios and say who might: %s" % [notes.slice(-1)])
	play.burglary._swag(1).assign([["WATCH", 400]])
	_give(0)
	play.burglary._sell(1, fences[0])
	check(Wallet.has(1) == 200 and play.burglary._swag(1).is_empty(), "sold ($%d)" % Wallet.has(1))


func _crew() -> void:
	_account(2000)
	Game.state.people.erase("crews")
	var mine := Wallet.key_of(1)
	var c := Crew.found(mine, "One")
	check(Crew.join(c, "two", "Two") == "" and Crew.join(c, "two", "Two") != "", "two of us, and nobody twice")
	check(Crew.put(1, 1500) == "" and Bank.has(1) == 500 and int(c.sum) == 1500, "money goes in")
	check(Crew.put(1, 9000) != "" and int(c.sum) == 1500, "not more than there is")
	check(Crew.take("two", 400) == "" and int(c.sum) == 1100 and int(Bank.of("two").sum) == int(Bank.row().start) + 400, "a little comes out just like that")
	check(Crew.take("two", 300) == "?" and int(c.sum) == 1100, "more of it needs a word from somebody else, also bit by bit")
	check(Crew.answer("two", true) == "" and int(c.sum) == 1100 and not (c.ask as Dictionary).is_empty(), "not their own")
	check(Crew.answer(mine, true) == "two" and int(c.sum) == 800, "ours does it")
	check(Crew.take("two", 900) != "" and int(c.sum) == 800, "and never more than is in there")
	check((c.log as Array).size() == 5 and int(c.log[0][2]) == -300, "it is all written down: %s" % [c.log])
	# A save, a load: whoever hosts next has the same.
	var again: Variant = bytes_to_var(var_to_bytes(Game.state.people))
	check(again.crews == Game.state.people.crews, "it survives another host")
	play.phone.apps.cedar.welcome(1)
	await _wait(0.2)
	var app: Object = play.phone.apps.cedar
	check(int(app.crew.sum) == 800 and (app.page("crew", null).rows as Array).size() > 4, "the app shows it")
	app.asked(1, "crew_move", 200)
	check(int(c.sum) == 1000 and Bank.has(1) == 300, "and does it")
	Crew.take("two", 900)
	app.asked(1, "crew_ok", false)
	check((c.ask as Dictionary).is_empty() and int(c.sum) == 1000, "we can say no")
	Crew.leave("two")
	Crew.leave(mine)
	check(Crew.all().is_empty() and Bank.has(1) == 1300, "the last one out takes what is left")
	for p: Array in app.pages():
		check(not (app.page(p[0], p[1]) as Dictionary).is_empty(), "") if p[0] != "crew_move" else null


func _stake() -> void:
	var runs: Runs = play.runs
	check(Runs.stake(400) == 0 and Runs.stake(1000) == 120, "small jobs need none, for $1000 it's $120")
	runs.job = {}
	runs.offers = [["pistols", 3, 1000, 0]]
	check(String(runs.options(Runs.id_of(0))[0]).contains("$120 DOWN"), "it is said before we take it: %s" % [runs.options(Runs.id_of(0))])
	me.put(Vector3(float(Runs.table.pickup.x), float(Runs.table.pickup.y) + 0.2, float(Runs.table.pickup.z)) + Basis(Vector3.UP, float(Runs.table.pickup.yaw)) * Vector3(0, 0, -1.6))
	await _until(func() -> bool: return play.players._stands(me) and runs.skipper() != null and runs.skipper().body != null, 16.0)
	runs.runs.clear()
	runs._state["offers"] = [["smokes", 2, 1000, 0]]
	_give(100)
	runs.ask(Runs.id_of(0), 0)
	await _wait(0.2)
	check(runs.runs.is_empty() and Wallet.has(1) == 100, "without it there is no job")
	_give(300)
	runs.ask(Runs.id_of(0), 0)
	await _wait(0.2)
	check(runs.runs.size() == 1 and Wallet.has(1) == 180, "$120 down ($%d)" % Wallet.has(1))
	if runs.runs.is_empty():
		return
	var r: Dictionary = runs.runs[0]
	r.done = 2
	r.due = 1000.0
	var c := Runs.Contact.new()
	c.run = r
	runs._settle(c, 1)
	check(Wallet.has(1) == 1300, "and back with the pay ($%d)" % Wallet.has(1))


## A deposit shows up when they pull the bank's books.
func _pull() -> void:
	_account(500)
	_give(3300)
	var a: Cash.Atm = cash.all[0]
	await _stand_at(a)
	await _tap()
	await _say("in all")
	await _say("x")
	pulls.clear()
	var id := Players.id_of(1)
	var far := a.at + Vector3(300, 0, 0)
	var f: Police.Force = play.police.forces[0]
	var c: Book.Case = f.book.report({"what": "robbery", "x": far.x, "y": far.y, "z": far.z, "desc": {}, "car": {}, "plates": []}, Police.now())
	c.level = 4
	cash._pull()
	check(pulls.is_empty() and not c.asked.has(&"bank"), "nobody asks about somebody they don't know")
	c.suspects[id] = true
	c.desc["face"] = 1
	c.opened = Police.now() - 80.0
	c.desc.erase("top")
	cash._pull()
	await _wait(0.2)
	check(pulls == [[id, 0, 1, 1]], "the bank sends its books: one visit, one report %s" % [pulls])
	check(c.flagged and c.desc.size() > 1, "every agency hears of it, and what we wore: %s" % [c.desc])
	cash._pull()
	check(cash.pulled == 1, "once is enough")
	# And now the card itself.
	c.state = Book.State.OPEN
	c.last = far
	await _stand_at(a)
	await _tap()
	check(not cash._due.is_empty(), "the bank calls when that card is used")
	cash._due[0][0] = 0.0
	await _wait(0.4)
	check(c.last.distance_to(a.at) < 2.0, "and tells them where")
	await _say("x")
	play.police.amnesty()


func _guest_sees() -> void:
	var a: Cash.Atm = cash.all[1]
	await _stand_at(a)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/cash_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 40.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	me.put(me.at() + Vector3(sin(a.yaw), 0, cos(a.yaw)) * 3.0)
	var b: Body = play.players.bodies[2]
	b.put(a.at + Vector3(sin(a.yaw), 0, cos(a.yaw)) * 0.85 + Vector3.UP * 0.2)
	Bank.account(2).sum = 700
	play.left.put("money", me.at() + Vector3(0.2, 0, 0.2), 0.0, {"sum": 55, "things": 0, "_goods": []})
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 70.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.machines) == cash.all.size() and String(x.title).contains("700"), "the guest has the same machines, and sees their own account")
	check(Bank.has(2) == 700 - 100 - (0 if a.branch else 3) and int(x.out) == 100, "$100 out, by the host's word")
	check(int(x.lying) == 55, "and money on the ground")
	check(String(x.crew) == "in", "and opens a crew account on the phone")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	cash.noted.connect(func(t: String) -> void: notes.append(t))
	var x := {"machines": cash.all.size(), "title": "", "out": 0, "lying": 0, "crew": ""}
	await _until(func() -> bool: return cash.near(me) > 0 or _close() != null and me.at().distance_to(_close().at) < 1.2, 30.0)
	await _wait(1.0)
	var a := _close()
	cmd.yaw = a.yaw
	cmd.aim_yaw = a.yaw
	await _wait(0.6)
	await _tap()
	await _until(func() -> bool: return not cash.board.is_empty(), 3.0)
	x.title = cash.board.get("title", "")
	var had := int(play.phone.money)
	cash.ask("out")
	await _wait(0.6)
	cash.ask("out 100")
	await _wait(1.2)
	x.out = int(play.phone.money) - had
	x.said = notes
	x.board = cash.board.get("title", "")
	for t: Dictionary in play.left.things.values():
		if t.k == "money":
			x.lying = int(t.sum)
	play.phone.ask("cedar", "crew_open", null)
	await _wait(1.0)
	x.crew = "in" if not (play.phone.apps.cedar.crew as Dictionary).is_empty() else ""
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()


func _close() -> Cash.Atm:
	var best: Cash.Atm = null
	for a in cash.all:
		if best == null or a.at.distance_squared_to(me.at()) < best.at.distance_squared_to(me.at()):
			best = a
	return best


# ------------------------------------------------------------------------------------------------------------------- waits
func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(f: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0 and not f.call():
		await get_tree().process_frame
