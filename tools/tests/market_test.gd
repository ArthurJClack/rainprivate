extends "res://tools/tests/test_base.gd"
## Prices that move, suppliers and runs of one's own (src/smuggling/market.gd, runs.gd). First a month of prices by themselves,
## then on the pier: two runs until the skipper sells to us, cases of our own, a buyer called by phone, an order in time and one
## too late, and a friend who sees the same prices. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Market := preload("res://src/smuggling/market.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Ids := preload("res://src/core/ids.gd")
const Moving := preload("res://src/world/moving.gd")
const WorldState := preload("res://src/core/world_state.gd")
const OUT := "user://tests/market.json"
const AWAY := Vector3(-64.5, 5.2, 20.0)
const HOUR := 3600.0

var play: Node
var loads: Loads
var runs: Runs
var me: Body
var notes: Array = []
var buzzes: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	Runs.prepare()
	Loads.prepare()
	Loads.Bags.prepare()
	var parts := Array(OS.get_cmdline_user_args().slice(1))
	var on := func(p: String) -> bool: return parts.is_empty() or parts.has(p)
	if on.call("month"):
		_rows()
		_month()
	if on.call("numbers"):
		_numbers()
	if parts.is_empty() or parts.any(func(p: String) -> bool: return not p in ["month", "numbers"]):
		await _enter()
		for p: Array in [["trust", _trusted], ["buy", _buys], ["sale", _sale], ["order", _ordered], ["bust", _bust], ["phone", _phone], ["guest", _friend]]:
			if on.call(p[0]):
				await (p[1] as Callable).call()
		Game.to_menu()
		await get_tree().process_frame
	done("MARKET")


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame


# ------------------------------------------------------------------------------------------------------------------ by itself
## Every row points at something that is there.
func _rows() -> void:
	var regions: Dictionary = Market.table.regions
	var all: Dictionary = {}
	for sid: String in (Runs.table.suppliers as Dictionary).keys() + ["skipper"]:
		var p: Dictionary = Runs.table.pickup if sid == "skipper" else Runs.table.suppliers[sid]
		check((p.goods as Array).all(func(g: String) -> bool: return Loads.rows.has(g)), "%s has goods there are" % sid)
		for g: String in p.goods:
			all[g] = true
		check(sid == "skipper" or p.after == "skipper" or (Runs.table.suppliers as Dictionary).has(p.after), "somebody knows %s" % sid)
		var room := 0
		for g: String in p.goods:
			room += ceili(int(Loads.rows[g].stock) / 2.0)
		check((p.stock as Array).size() >= room or sid == "skipper", "a place for every case of %s" % sid)
	check(all.size() == Loads.rows.size(), "somebody has each of the %d goods" % all.size())
	check((Runs.table.drops as Array).all(func(d: Dictionary) -> bool: return regions.has(d["in"])), "every buyer stands in a neighborhood with prices")
	for r: String in regions:
		check((regions[r].taste as Dictionary).keys().all(func(g: String) -> bool: return Loads.rows.has(g)), "%s likes goods there are" % r)
	for n: Dictionary in Market.table.news.rows:
		check((n.goods as Array).all(func(g: String) -> bool: return Loads.rows.has(g)) and (n.where as Array).all(func(r: String) -> bool: return regions.has(r)), "news about something real: %s" % String(n.text).left(30))


func _market() -> Market:
	var m := Market.new()
	for g: String in Loads.rows:
		m.from[g] = Vector2(-244, 286)
	for r: String in Market.table.regions:
		var d: Dictionary = (Runs.table.drops as Array).filter(func(x: Dictionary) -> bool: return x["in"] == r)[0]
		m.where[r] = Vector2(float(d.x), float(d.z))
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	m.open({}, dice)
	return m


## Thirty days, looked at every quarter of an hour.
func _month() -> void:
	var was := Clock.game_s
	var m := _market()
	var least := INF
	var most := 0.0
	var worth := 0                     # hours with something that pays a third more than usual somewhere
	var places := {}
	var events := 0
	for q in 30 * 96:
		Clock.game_s += HOUR / 4.0
		events += int(m.step())
		var top := 0.0
		for r: String in m.where:
			for g: String in m.from:
				var f: float = m.now[r][g]
				least = minf(least, f)
				most = maxf(most, f)
				top = maxf(top, m.swing(r, g))
		worth += int(top > 0.33)
		places[m.best("smokes")[0]] = true
	note("a month: %.2f to %.2f, %d things happened, a good reason to go somewhere %.0f %% of the time, smokes were best in %s" % [least, most, events, worth * 100.0 / (30 * 96), places.keys()])
	check(least >= float(Market.table.least) and most <= float(Market.table.most), "prices stay in their range")
	check(events > 60 and events < 250, "something goes on two to eight times a day (%d)" % events)
	check(worth > 30 * 96 * 0.6, "most of the time some place pays a third more than usual")
	check(places.size() >= 3, "and it isn't always the same one")
	m.news.clear()
	m._state.next = INF
	m._state.glut = {}
	m._state.rare = {}
	m.reckon()
	var before := m.price("downtown", "smokes")
	var alone := m.price("old_mill", "smokes")
	for i in 6:
		m.sold("downtown", "smokes")
	var after := m.price("downtown", "smokes")
	check(after < before * 0.82 and after > before * 0.6, "six cases in one place: $%d becomes $%d" % [before, after])
	check(m.price("old_mill", "smokes") == alone, "and nowhere else")
	var glut := float(m._state.glut.downtown.smokes)
	Clock.game_s += float(Market.table.half) * HOUR
	m.step()
	check(absf(float(m._state.glut.downtown.smokes) - glut * 0.5) < 0.01, "half forgotten after %d hours" % int(Market.table.half))
	var rare := m.price("old_mill", "pistols")
	for i in 5:
		m.seized("pistols")
	m.reckon()
	check(m.price("old_mill", "pistols") > rare * 1.25, "five cases taken by the police: $%d becomes $%d" % [rare, m.price("old_mill", "pistols")])
	check(m.cost("smokes", 3) < m.cost("smokes", 1), "a friend pays less")
	var n := _market()
	n.unpack(m.pack())
	check(m.where.keys().all(func(r: String) -> bool: return m.from.keys().all(func(g: String) -> bool: return m.price(r, g) == n.price(r, g))), "the message has the same prices to the dollar")
	for g: String in Loads.rows:           # nobody loses money on a usual day in the best place
		check(m.best(g)[1] > m.cost(g, 1) * 1.5, "%s: $%d from the supplier, $%d in %s" % [g, m.cost(g, 1), m.best(g)[1], m.best(g)[0]])
	Clock.game_s = was


## A saved world from before there were more goods: its cases and bags get numbers of their own kind.
func _numbers() -> void:
	var s := WorldState.new("test", 1)
	var first := 1000
	var ids: Array = []
	for x: Array in [["smokes", 1003], ["pistols", 1032], [String(Loads.Bags.rows.keys()[0]), 1048], [String(Loads.Bags.rows.keys()[1]), 1072 + 5]]:
		var id: int = s.ids.mint(Ids.Kind.LOAD)
		s.entities.add(id, 0)
		s.entities.section(id, &"load").merge({"goods": x[0], "n": x[1]}, true)
		(s.props.get_or_add("moved", {}) as Dictionary)[x[1]] = [x[1]]
		ids.append(id)
	Loads.renumber(s, first)
	var got := ids.map(func(id: int) -> int: return int(s.entities.section(id, &"load").n))
	var bags := first + Loads.rows.size() * Loads.EACH
	check(got[0] == 1003 and got[1] == 1032, "cases that were right stay (%s)" % [got])
	check(got[2] >= bags and got[2] < bags + Loads.Bags.EACH and got[3] >= bags + Loads.Bags.EACH and got[3] < bags + 2 * Loads.Bags.EACH, "bags move behind the new goods")
	check(s.props.moved[got[2]] == [1048] and s.props.moved[got[3]] == [1077] and not s.props.moved.has(1048), "and lie where they lay")


# --------------------------------------------------------------------------------------------------------------- on the pier
func _enter() -> void:
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.smuggling]:
		d.clear()
	for id: int in Game.state.entities.of_kind(Ids.Kind.LOAD):
		Game.state.entities.remove(id)
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 10.0)
	_find()
	play.town.set_busy(0.0)
	runs.noted.connect(func(what: String, sum: int) -> void: notes.append([what, sum]))
	play.phone.buzzed.connect(func(app: String, t: String, text: String, _go_: Array) -> void: buzzes.append([app, t, text]))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	runs.market._state.next = INF
	runs.market.news.clear()
	Wallet.change(1, 3000, &"test")


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	loads = play.loads
	runs = play.runs
	me = play.players.mine()


func _to(sid: String) -> void:
	var p: Dictionary = runs.suppliers[sid]
	me.put(Vector3(float(p.x), float(p.y) + 0.2, float(p.z)) + Basis(Vector3.UP, float(p.yaw)) * Vector3(0, 0, -1.6))
	await _until(func() -> bool: return play.players._stands(me) and runs.supplier(sid) != null and runs.supplier(sid).body != null, 16.0)
	await _wait(0.7)


func _away() -> void:
	me.put(AWAY)
	await _until(func() -> bool: return play.players._stands(me), 16.0)
	await _wait(0.4)


## Which of the options has that in it, -1 none.
func _find_option(sid: String, word: String) -> int:
	var list := runs.options(Runs.id_of(Runs.number_of(sid)))
	for i in list.size():
		if String(list[i]).contains(word):
			return i
	return -1


func _pick(sid: String, word: String) -> void:
	var i := _find_option(sid, word)
	check(i >= 0, "%s can be told '%s' (%s)" % [sid, word, runs.options(Runs.id_of(Runs.number_of(sid)))])
	if i >= 0:
		runs.ask(Runs.id_of(Runs.number_of(sid)), i)
	await _wait(0.8)


## Put it in the van as somebody would, less the walking. Which cases: by a filter.
func _deliver(ok: Callable, most := 99) -> int:
	var r: Dictionary = runs._of(Wallet.key_of(1))
	await _away()
	await _until(func() -> bool: return int(r.van) != 0, 12.0)
	check(int(r.van) != 0, "a van is there")
	var n := 0
	for l: Loads.Load in loads.all.values().filter(ok):
		if n < most and play.cars.rows.has(int(r.van)):
			n += 1
			l.rec.by = Wallet.key_of(1)
			loads.put_in(l, int(r.van), 1)
			await get_tree().process_frame
	await _wait(0.8)
	return n


## Until the buyer is gone and takes no more.
func _over() -> void:
	for r: Dictionary in runs.runs.duplicate():
		runs._drop(r, "over")
	notes.clear()
	buzzes.clear()
	await _wait(0.6)


func _job() -> void:
	await _to("skipper")
	runs._refill("skipper", true)
	await _wait(0.8)
	await _pick("skipper", "UNTAXED SMOKES TO")
	var r: Dictionary = runs._of(Wallet.key_of(1))
	check(not r.is_empty() and r.from == "skipper", "we have a job of the skipper's")
	var had := Wallet.has(1)
	await _deliver(func(l: Loads.Load) -> bool: return int(l.rec.run) == int(r.id))
	check(Wallet.has(1) > had and notes.any(func(x: Array) -> bool: return x[0] == "paid"), "paid $%d" % (Wallet.has(1) - had))


## Two runs, and there is more to talk about.
func _trusted() -> void:
	runs._state.erase("trust")
	await _to("dell")
	check(runs.options(Runs.id_of(Runs.number_of("dell"))).is_empty(), "Dell has nothing to say to a stranger")
	await _job()
	check(runs.level_of("?", "skipper") == 0 and (runs._orders("?").open as Dictionary).is_empty(), "one run isn't enough")
	await _to("skipper")
	check(_find_option("skipper", "BUY") < 0, "and he sells us nothing")
	await _job()
	check(runs.level_of("?", "skipper") == 1, "after two he trusts us")
	check(notes.any(func(x: Array) -> bool: return x[0] == "trust"), "and we see that")
	check(runs.trust.has("dell"), "we know Dell now")
	check(not runs.order.is_empty(), "and a buyer wants something: %s" % [runs.order])
	await _until(func() -> bool: return buzzes.any(func(x: Array) -> bool: return x[1] == "Dell Amsler"), 25.0)
	check(buzzes.any(func(x: Array) -> bool: return x[1] == "Dell Amsler"), "Dell writes")
	check(buzzes.any(func(x: Array) -> bool: return x[0] == "slackwater"), "and so does the buyer (%s)" % [buzzes])
	await _to("dell")
	check(_find_option("dell", "MOONSHINE") >= 0 and _find_option("dell", "BUY") < 0, "Dell has work: %s" % [runs.options(Runs.id_of(Runs.number_of("dell")))])
	await _over()


func _know(points := 2.0) -> void:
	runs._state["trust"] = {"?": {"skipper": points, "dell": points}}


func _buys() -> void:
	_know()
	await _to("skipper")
	runs._refill("skipper", true)
	await _wait(0.8)
	await _pick("skipper", "BUY SOME")
	check(runs.page == "buy" and _find_option("skipper", "BACK") >= 0, "a page with what he sells: %s" % [runs.options(Runs.id_of(0))])
	var had := Wallet.has(1)
	var asks := int(runs._shelf("?", "skipper").filter(func(x: Array) -> bool: return x[0] == "smokes")[0][2])
	await _pick("skipper", "UNTAXED SMOKES FOR")
	var mine := loads.all.values().filter(func(l: Loads.Load) -> bool: return l.goods == "smokes" and l.rec.by == "?" and not bool(l.rec.stock))
	check(had - Wallet.has(1) == asks and mine.size() == int(Loads.rows.smokes.job[0]), "%d cases for $%d" % [mine.size(), had - Wallet.has(1)])
	had = Wallet.has(1)
	Net.calls.send(&"job_do", [Runs.id_of(0), ["buy", "chips"]])
	Net.calls.send(&"job_do", [Runs.id_of(0), ["buy", 4]])
	Net.calls.send(&"job_do", [Runs.id_of(0), ["buy"]])
	await _wait(0.5)
	check(Wallet.has(1) == had, "nobody can ask for what he hasn't got")
	await _pick("skipper", "BACK")
	check(runs.page == "", "and back")


## What we have, sold where we like.
func _sale() -> void:
	_know()
	await _over()
	await _away()
	runs.market._state.glut = {}
	runs.market.reckon()
	for l: Loads.Load in loads.all.values():
		if not bool(l.rec.stock):
			loads.destroy(l, "test")
	var car: Cars.Row = play.cars.add("marquess", 1, AWAY + Vector3(6, 0.3, 0), 0.0)
	for g: String in ["smokes", "smokes", "smokes", "geoduck"]:
		var l := loads.make(g, AWAY + Vector3(3, 0.5, 0), 0.0)
		loads.put_in(l, car.id, 1)
		l.rec.by = "?"
	play.phone.ask("slackwater", "meet", "downtown")
	await _until(func() -> bool: return not runs.job.is_empty() and int(runs.job.aboard) == 4, 3.0)
	check(not runs.job.is_empty() and int(runs.job.aboard) == 4 and int(runs.job.pay) > 0, "a buyer downtown, four cases worth $%d" % int(runs.job.get("pay", 0)))
	check(play.job_hud.goal(runs.job).distance_to(Vector3(float(runs.job.x), float(runs.job.y) + 1.6, float(runs.job.z))) < 1.0, "the mark is at the van")
	var before := runs.market.price("downtown", "smokes")
	var sum := int(runs.job.pay)
	var n := await _deliver(func(l: Loads.Load) -> bool: return int(l.rec.car) == car.id)
	check(n == 4 and runs.runs.size() == 1, "four go in, and they wait for more")
	check(runs.market.price("downtown", "smokes") < before, "the price went down: $%d to $%d" % [before, runs.market.price("downtown", "smokes")])
	var r: Dictionary = runs.runs[0]
	var c: Runs.Contact = runs.contacts[Runs.id_of(int(r.id))]
	me.put(c.at + Vector3(0.0, 0.2, 1.4))
	await _until(func() -> bool: return c.body != null and me.at().distance_to(c.body.at()) < Runs.NEAR, 15.0)
	await _wait(0.6)
	var had := Wallet.has(1)
	var list := runs.options(c.id)
	check(list.size() == 1, "we can say that's all: %s" % [list])
	runs.ask(c.id, 0)
	await _wait(0.6)
	check(Wallet.has(1) - had > sum * 0.8 and Wallet.has(1) - had <= sum, "paid $%d of $%d" % [Wallet.has(1) - had, sum])
	check(runs.job.is_empty(), "and that's that")
	play.cars.remove(car.id)


func _order(hours: float) -> int:
	_know()
	runs._orders("?").open = {"goods": "geoduck", "n": 2, "pay": 400, "drop": 2, "till": Clock.game_s + 6.0 * HOUR, "streak": 0}
	await _away()
	play.phone.ask("slackwater", "order")
	await _until(func() -> bool: return not runs.job.is_empty(), 3.0)
	check(not runs.job.is_empty() and bool(runs.job.own), "we said yes")
	check(play.job_hud.goal(runs.job).distance_to(Vector3(float(runs.table.pickup.x), float(runs.table.pickup.y) + 1.0, float(runs.table.pickup.z))) < 1.0, "first to the skipper: he has those")
	if runs.job.is_empty():
		return 0
	for i in 2:
		var l := loads.make("geoduck", AWAY + Vector3(3, 0.5, i), 0.0)
		l.rec.run = -7
		l.rec.by = "?"
	(runs.runs[0] as Dictionary).till = Clock.game_s + hours * HOUR
	var had := Wallet.has(1)
	await _deliver(func(l: Loads.Load) -> bool: return int(l.rec.run) == -7)
	return Wallet.has(1) - had


func _ordered() -> void:
	await _over()
	runs._orders("?").streak = 0
	var paid: int = await _order(6.0)
	check(paid > 380 and paid <= 400, "in time: $%d" % paid)
	check(int(runs._orders("?").streak) == 1 and not (runs._orders("?").open as Dictionary).is_empty(), "one in a row, and the next one: %s" % [runs._orders("?")])
	check(int(runs._orders("?").open.streak) == 1 and runs.table.drops[int(runs._orders("?").open.drop)]["in"] != "downtown", "for more, somewhere else")
	await _over()
	paid = await _order(-1.0)
	check(paid > 250 and paid <= 280, "too late: $%d" % paid)
	check(int(runs._orders("?").streak) == 0, "and we begin again")
	runs._orders("?").open.till = Clock.game_s - 1.0
	await _until(func() -> bool: return (runs._orders("?").open as Dictionary).is_empty(), 5.0)
	check((runs._orders("?").open as Dictionary).is_empty(), "one nobody takes goes away")
	runs._orders("?").next = 0.0
	await _until(func() -> bool: return not (runs._orders("?").open as Dictionary).is_empty(), 5.0)
	check(not (runs._orders("?").open as Dictionary).is_empty(), "and after a while somebody else asks")
	await _over()


## The police take some: rarer for everybody.
func _bust() -> void:
	runs.market._state.rare = {}
	runs.market.reckon()
	var was := runs.market.price("piers", "geoduck")
	var car: Cars.Row = play.cars.add("marquess", 1, me.at() + Vector3(6, 0.3, 0), 0.0)
	for i in 3:
		loads.put_in(loads.make("geoduck", me.at() + Vector3(3, 0.5, 0), 0.0), car.id, 1)
	play.police.stops.seize(car.id)
	await _wait(2.5)
	check(loads.aboard(car.id).is_empty() and runs.market.price("piers", "geoduck") > was, "they took three, now it's $%d instead of $%d" % [runs.market.price("piers", "geoduck"), was])
	play.cars.remove(car.id)


func _phone() -> void:
	_know()
	runs._want(1)
	runs.market._state.next = 0.0
	await _wait(2.6)
	runs.market._state.next = INF
	check(not runs.market.news.is_empty(), "something is going on: %s" % ["" if runs.market.news.is_empty() else Market.words(runs.market.news[0])])
	var app: Object = play.phone.apps.slackwater
	var n := 0
	for p: Array in app.pages():
		var x: Dictionary = app.page(p[0], p[1])
		n += 1
		check(not x.is_empty() and not (x.rows as Array).is_empty(), "%s has something on it" % [p])
	note("%d pages" % n)
	note(" / ".join((app.page("home", null).rows as Array).map(func(r: Dictionary) -> String: return "%s, %s, %s" % [r.get("text", ""), r.get("sub", ""), r.get("right", "")])))
	note(" / ".join((app.page("people", null).rows as Array).map(func(r: Dictionary) -> String: return "%s, %s, %s" % [r.get("text", ""), r.get("sub", ""), r.get("right", "")])))
	await _over()


## A friend who has done nothing yet: the same prices, their own trust.
func _friend() -> void:
	_know()
	await _to("skipper")
	runs._refill("skipper", true)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/market_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 70.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the friend gets in")
		return
	(play.players.bodies[2] as Body).put(me.at() + Vector3(0.6, 0.1, 0.3))
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 60.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the friend reports back")
		return
	note("friend: %s" % JSON.stringify(x))
	var off := 0
	for r: String in runs.market.where:
		for g: String in runs.market.from:
			off = maxi(off, absi(int(x.prices[r][g]) - runs.market.price(r, g)))
	check(off <= 6, "the same prices for both (off by $%d at most)" % off)
	check((x.trust as Dictionary).keys() == ["skipper"] and not bool(x.buy), "nobody knows the friend yet")


func _guest() -> void:
	get_tree().current_scene = null
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play", 45.0)
	_find()
	await _until(func() -> bool: return not runs.market.now.is_empty() and runs.trust.has("skipper") and not runs.offers.is_empty(), 30.0)
	await _wait(2.0)
	var prices := {}
	for r: String in runs.market.where:
		prices[r] = {}
		for g: String in runs.market.from:
			prices[r][g] = runs.market.price(r, g)
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"prices": prices, "trust": runs.trust, "buy": _find_option("skipper", "BUY") >= 0, "offers": runs.offers.size()}))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(20.0).timeout
	get_tree().quit()
