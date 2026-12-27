extends "res://tools/tests/test_base.gd"
## The phone (src/phone): every app and every page of it opens, the keys go through it while we walk, ways differ by style, the
## bank, haggling, buying, picking up and selling on Swapline, texts, calls and 911, the feed after a crime, ScanCat with and
## without Pro, and a friend who texts, calls and gets money. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const Phone := preload("res://src/phone/phone.gd")
const Shell := preload("res://src/phone/shell.gd")
const Bank := preload("res://src/economy/bank.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Players := preload("res://src/actors/players.gd")
const Controls := preload("res://src/view/controls.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Residents := preload("res://src/pop/residents.gd")
const Memory := preload("res://src/pop/memory.gd")
const Streets := preload("res://src/roads/streets.gd")
const Cost := preload("res://src/core/cost.gd")
const Days := preload("res://src/pop/days.gd")
const OUT := "user://tests/phone.json"

var play: Node
var phone: Phone
var shell: Shell
var hud: Control
var me: Body


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _find() -> void:
	play = get_tree().current_scene
	phone = play.phone
	hud = play.hud.phone
	shell = hud.shell
	me = play.players.mine()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.stores, Game.state.props, Game.state.doors, Game.state.burgled]:
		d.clear()
	Game.state.cash["?"] = 5000
	Clock.game_s = 8.0 * Days.DAY + 12.0 * Days.H      # a Tuesday
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	var parts := OS.get_cmdline_user_args().slice(1)
	await _wait(1.5)
	for p: Array in [["pages", _pages], ["hands", _hands], ["way", _way], ["bank", _bank], ["swap", _swap], ["sell", _sell], ["texts", _texts], ["feed", _feed], ["scan", _scan], ["ride", _ride], ["guest", _guest_calls], ["pages", _pages]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
	note("phone %.3f ms a frame for the rules, %.3f at most; drawing it %.3f, %.3f at most" % [Cost.avg(&"phone"), Cost.peak(&"phone"), Cost.avg(&"phone_view"), Cost.peak(&"phone_view")])
	check(Cost.avg(&"phone") < 0.1, "the rules cost next to nothing")
	Game.to_menu()
	await get_tree().process_frame
	done("PHONE")


# ----------------------------------------------------------------------------------------------------------------- the pages
func _pages() -> void:
	check(phone.apps.size() == 12, "twelve apps")
	hud.take()
	var n := 0
	for id: String in phone.apps:
		shell.open(id)
		await get_tree().process_frame
		for p: Array in phone.apps[id].pages():
			var page: Dictionary = phone.apps[id].page(p[0], p[1])
			if page.is_empty() or String(page.get("title", "")) == "":
				check(false, "%s has a page %s %s" % [id, p[0], p[1]])
				continue
			var odd := (page.get("rows", []) as Array).filter(func(r: Dictionary) -> bool: return r.values().any(func(v: Variant) -> bool: return v is String and (v.contains("{") or v.contains("<null>"))) or hud.screen.tall(r) <= 20.0)
			check(odd.is_empty(), "%s %s has nothing half said on it: %s" % [id, p[0], odd])
			shell.run(["go", p[0], p[1]], id)
			await get_tree().process_frame
			check(shell.app == id and shell.stack[-1][0] == p[0], "%s %s opens (%s %s)" % [id, p[0], shell.app, shell.stack])
			# Everything that can be pressed leads somewhere.
			for i: int in shell.live():
				var go: Array = shell.page.rows[i].go
				if String(go[0]) == "go":
					var next: Dictionary = phone.apps[id].page(String(go[1]), go[2] if go.size() > 2 else null)
					check(not next.is_empty(), "%s %s leads to %s" % [id, p[0], go])
			for i in shell.live().size() + 2:
				shell.move(0, 1)
			await get_tree().process_frame
			n += 1
			check(shell.back(), "and back out of it")
		check(shell.back() == (shell.app != "") or shell.app == "", "%s closes" % id)
	note("%d pages" % n)
	check(n >= 34, "that was all of them (%d)" % n)
	hud.put_away()
	await _wait(0.3)


# ------------------------------------------------------------------------------------------------------------------ in the hand
func _hands() -> void:
	me.arms.take("harbor_9", 12, 24)
	shell.pick = 0
	await _wait(0.4)
	play.controls.slot = me.arms.carried.find_custom(func(c: Dictionary) -> bool: return String(c.get("gun", "")) != "" and String(c.gun) != "fists")
	await _until(func() -> bool: return me.arms.armed(), 3.0)
	check(me.arms.armed(), "a gun in the hand")
	await _key(KEY_P)
	await _wait(0.7)
	check(hud.on() and me.gesture == 14 and not me.arms.armed(), "P: the phone is in the hand, the gun isn't (gesture %d)" % me.gesture)
	var own: Node = play.people.own()
	check(own._phone != null and own._phone.visible, "and one sees it")
	check(Players.looks(me)[5] & 15 == 14, "others too")
	check(shell.app == "" and shell.pick == 0, "on the first page")
	await _key(KEY_RIGHT)
	check(shell.pick == 1, "the arrows go through the icons")
	await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
	check(shell.pick == 2, "the wheel does too")
	await _key(KEY_ENTER)
	check(shell.app == phone.apps.keys()[2], "enter opens one")
	await _wheel(MOUSE_BUTTON_RIGHT)
	check(shell.app == "", "the right button goes back")
	var mag: int = me.arms.carried[play.controls.slot].mag
	var from := me.at()
	await _press(KEY_W, true)
	await _wheel(MOUSE_BUTTON_LEFT)
	await _wait(0.8)
	await _press(KEY_W, false)
	check(me.at().distance_to(from) > 0.8, "we walk on meanwhile (%.1f m)" % me.at().distance_to(from))
	check(shell.app != "" and me.arms.carried[play.controls.slot].mag == mag, "the left button presses, and doesn't shoot")
	shell.open("puddle")
	await _key(KEY_ENTER)
	check(hud.writing(), "write something")
	for k: Array in [[KEY_W, "w"], [KEY_P, "p"], [KEY_E, "e"], [KEY_T, "t"]]:
		await _key(k[0], k[1])
	await _key(KEY_BACKSPACE)
	from = me.at()
	for b: int in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT]:
		for down: bool in [true, false]:
			var e := InputEventJoypadButton.new()
			e.button_index = b as JoyButton
			e.pressed = down
			Input.parse_input_event(e)
			await get_tree().process_frame
	check(shell.typing.text == "wpef", "a controller writes too, a letter at a time (%s)" % shell.typing.get("text", ""))
	shell.rub_out()
	check(shell.typing.text == "wpe" and hud.on(), "letters are letters while writing: %s" % shell.typing.get("text", ""))
	await _key(KEY_ESCAPE)
	check(not hud.writing() and hud.on() and not play.hud.pause.visible, "escape forgets it")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	check(not hud.on() and not play.hud.pause.visible, "and puts the phone away")
	check(me.gesture == 0 and me.arms.armed(), "the gun is back in the hand")
	check(InputMap.action_get_events(&"p_throttle").any(func(e: InputEvent) -> bool: return e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_UP), "and the arrows drive again")
	phone.buzz(1, "burnr", "Wren", "Hey", ["go", "people"])
	await get_tree().process_frame
	check(not shell.fresh().is_empty(), "a text comes in")
	await _key(KEY_P)
	check(shell.app == "burnr" and shell.stack[-1][0] == "people", "taking the phone out opens it")
	await _key(KEY_P)
	check(not hud.on(), "P puts it away again")
	play.controls.slot = 0


# --------------------------------------------------------------------------------------------------------------------- the way
func _way() -> void:
	var g: Object = play.town.graph
	var app: Object = phone.apps.waypoint
	var doors: Array = phone.residents.walks.doors
	var far_ := 0
	for i in doors.size():
		if String(doors[i].get("name", "")) != "" and (phone.residents.walks.door(i) as Vector3).distance_to(me.at()) > (phone.residents.walks.door(far_) as Vector3).distance_to(me.at()):
			far_ = i
	for k: String in ["hospital", "jail"]:
		check((app.page("list", k).rows as Array).size() == 1, "the %s is on the map" % k)
	var carts: Array = app.page("carts", null).rows
	check(carts.size() >= 2 and (carts[0].go as Array)[0] == "route", "%d food carts: %s, %s" % [carts.size(), carts[0].text, carts[0].sub])
	Settings.put("map/route", "fast")
	shell.open("waypoint", "place", far_)
	shell.run(["route", phone.residents.walks.door(far_)], "waypoint")
	await _until(func() -> bool: return play.lookout.way.size() > 1, 3.0)
	check(play.lookout.way.size() > 1 and play.lookout.left > 100.0, "a way of %d m to %s" % [play.lookout.left, doors[far_].name])
	check(shell.app == "waypoint" and String(shell.page.rows[0].text).ends_with("to go"), "the map says so: %s, %s" % [shell.page.rows[0].text, shell.page.rows[0].sub])
	var next: Array = play.lookout.next_turn()
	check(not next.is_empty() and float(next[0]) > 0.0 and String(next[2]) != "", "and where to turn first: %s" % [next])
	var corners := Streets.turns(g, Streets.way(g, Vector3(-67, 5, -60), Vector3(48, 4, 100)))
	check(corners.map(func(t: Array) -> String: return "%s %s" % [t[1], t[2]]) == ["LEFT Hemlock Street", "RIGHT 2nd Avenue"], "down 1st Avenue, left, then right: %s" % [corners])
	# Over many pairs of streets of the big city, where there is something to pick from: each style is good at what it says.
	if Baker.up_to_date("halloway"):
		g = Streets.Graph.from_data((JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("halloway") + "/places.json")) as Dictionary).roads)
	else:
		note("the city isn't baked: only the small map")
	var sums := {"fast": Vector2.ZERO, "short": Vector2.ZERO, "streets": Vector2.ZERO, "quiet": Vector2.ZERO}
	var styles: Dictionary = app.row.styles
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for n in 14:
		var a: Vector3 = g.edges[dice.randi() % g.edges.size()].points[0]
		var b: Vector3 = g.edges[dice.randi() % g.edges.size()].points[0]
		for k: String in sums:
			var w := Streets.way(g, a, b, Vector3.ZERO, &"car" if k == "fast" else StringName("map_" + k), {} if k == "fast" else styles[k])
			var main := 0.0
			for i in range(1, w.size()):
				var at := Streets.nearest(g, (w[i] + w[i - 1]) * 0.5)
				if not at.is_empty() and String(g.edges[int(at.edge)].cls) in ["main", "freeway"]:
					main += w[i].distance_to(w[i - 1])
			sums[k] += Vector2(Streets.Graph.length_of(w), main)
	note("m, m on main roads: %s" % sums)
	check(sums.short.x <= sums.fast.x + 1.0 and sums.short.x <= sums.quiet.x + 1.0, "the shortest is the shortest")
	check(sums.quiet.y < sums.fast.y * 0.8, "back streets have less of the main roads (%d m, %d m)" % [sums.quiet.y, sums.fast.y])
	app.did("search", ["zzz"])
	check((app.page("results", "zzz").rows as Array).is_empty() and (app.page("results", String(doors[far_].name).left(4)).rows as Array).size() > 0, "it finds places by name")
	app.did("unmark", null)
	await _wait(0.8)
	check(play.lookout.way.is_empty() or play.crew.own() == Vector3.INF, "the mark is gone")


# --------------------------------------------------------------------------------------------------------------------- the bank
func _bank() -> void:
	var app: Object = phone.apps.cedar
	if app._branches.is_empty():
		for i in phone.residents.walks.doors.size():
			if phone.residents.walks.doors[i].use == "offices":
				app._branches.append(i)
				break
	check(not app._branches.is_empty(), "there is a branch in town")
	var was := Bank.has(1)
	check(was == int(app.row.start) and app.sum == was, "an account to begin with: $%d" % was)
	var cash := Wallet.has(1)
	phone.ask("cedar", "cash", 100)
	await _wait(0.4)
	check(Bank.has(1) == was and Wallet.has(1) == cash, "no cash goes in from the street")
	me.put(phone.residents.walks.door(app._branches[0]) + Vector3.UP * 0.1)
	await _wait(0.5)
	shell.open("cedar", "counter", 1)
	phone.ask("cedar", "cash", 100)
	await _wait(0.4)
	check(Bank.has(1) == was + 100 and Wallet.has(1) == cash - 100, "at the branch it does ($%d, $%d)" % [Bank.has(1), Wallet.has(1)])
	check(app.sum == was + 100 and int(app.log_[0][2]) == 100, "and the phone says so")
	phone.ask("cedar", "cash", -999999)
	await _wait(0.4)
	check(Bank.has(1) == was + 100, "nobody takes out more than they have")
	phone.ask("cedar", "cash", "1000")
	phone.ask("cedar", "cash", [1])
	await _wait(0.3)
	var noon := Clock.game_s
	Clock.game_s += 9.0 * 3600.0
	phone.ask("cedar", "cash", -100)
	await _wait(0.4)
	check(Bank.has(1) == was + 100, "at nine in the evening it is closed")
	Clock.game_s = noon
	phone.ask("cedar", "cash", -100)
	await _wait(0.4)
	check(Bank.has(1) == was and Wallet.has(1) == cash, "and out again")


# ------------------------------------------------------------------------------------------------------------------- swapline
func _swap() -> void:
	var app: Object = phone.apps.swapline
	var list: Array = app._list()
	check(list.size() >= int(app.row.ads) - 2 and app.ads.size() == list.size(), "%d ads, all of them on the phone" % list.size())
	check(app.ads.all(func(a: Dictionary) -> bool: return not a.has("least")), "the phone doesn't know how low they'd go")
	check(list.any(func(a: Dictionary) -> bool: return a.kind == "car") and list.any(func(a: Dictionary) -> bool: return a.kind == "clothes"), "cars and clothes")
	Bank.change(1, 60000, "Test")
	var i := list.find_custom(func(a: Dictionary) -> bool: return a.kind == "clothes" and int(a.ask) >= 10)
	var a: Dictionary = list[i]
	a.least = ceili(float(a.ask) * 0.7)
	phone.ask("swapline", "offer", [int(a.n), 20])
	await _wait(0.4)
	check(not (phone.rec(1, "swapline").get("deals", {}) as Dictionary).has(int(a.n)), "a fifth of the price is no offer")
	phone.ask("swapline", "offer", [int(a.n), 75])
	await _wait(0.4)
	var sum := int(phone.rec(1, "swapline").get("deals", {}).get(int(a.n), 0))
	check(sum == roundi(float(a.ask) * 0.75), "three quarters is one ($%d of $%d)" % [sum, a.ask])
	check(phone.apps.burnr.threads.has("r:%d" % int(a.person)), "the seller texts")
	var had := Bank.has(1)
	phone.ask("swapline", "buy", int(a.n))
	await _wait(0.4)
	var picks: Array = phone.rec(1, "swapline").get("picks", [])
	check(Bank.has(1) == had - sum and picks.size() == 1 and not app.ads.any(func(x: Dictionary) -> bool: return int(x.n) == int(a.n)), "bought, and the ad is gone")
	if picks.size() == 1:
		var closet: int = (phone.clothes.mine.closet as Array).size()
		me.put(Vector3(float(picks[0].at[0]), float(picks[0].at[1]) + 0.1, float(picks[0].at[2])))
		await _until(func() -> bool: return (phone.rec(1, "swapline").picks as Array).is_empty(), 4.0)
		await _wait(0.3)
		check((phone.clothes.mine.closet as Array).size() == closet + 1, "at their door it is ours")
	i = app._list().find_custom(func(x: Dictionary) -> bool: return x.kind == "car" and bool(x.title))
	if i < 0:
		note("no car with papers right now")
		return
	a = app._list()[i]
	phone.ask("swapline", "buy", int(a.n))
	await _wait(0.5)
	var mine := int(phone.theft.own(1))
	check(mine != 0 and phone.theft.cars.rows[mine].model == a.model, "a %s, with our name on it" % a.model)
	check(not shell.fresh().is_empty() and String(shell.fresh().go[0]) == "route", "and the phone knows where it stands")


func _sell() -> void:
	var app: Object = phone.apps.swapline
	phone.clothes.give(1, _piece("tee"))
	await _wait(0.4)
	var closet: Array = (phone.clothes.mine.closet as Array).duplicate(true)
	var had := Bank.has(1)
	phone.ask("swapline", "sell", [closet.size() - 1, "gone"])
	await _wait(0.4)
	var own: Array = app._list().filter(func(a: Dictionary) -> bool: return a.key == Wallet.key_of(1))
	check(own.size() == 1 and (phone.clothes.mine.closet as Array).size() == closet.size() - 1, "out of the closet, into an ad")
	if own.size() != 1:
		return
	phone.ask("swapline", "take_back", int(own[0].n))
	await _wait(0.4)
	check((phone.clothes.mine.closet as Array).size() == closet.size(), "and back again")
	phone.ask("swapline", "sell", [closet.size() - 1, "gone"])
	await _wait(0.4)
	own = app._list().filter(func(a: Dictionary) -> bool: return a.key == Wallet.key_of(1))
	Clock.game_s += 8.0 * 3600.0
	await _until(func() -> bool: return Bank.has(1) != had, 8.0)
	check(Bank.has(1) == had + int(own[0].ask), "somebody buys it ($%d)" % (Bank.has(1) - had))
	Clock.game_s -= 8.0 * 3600.0
	app._was = Clock.game_s


static func _piece(id: String) -> Array:
	var w := Outfit.empty()
	Outfit.put(w, id)
	for i in range(0, w.size(), 3):
		if w[i] != 0:
			return [w[i], w[i + 1], w[i + 2]]
	return []


# ---------------------------------------------------------------------------------------------------------------------- texts
func _texts() -> void:
	var app: Object = phone.apps.burnr
	app.once(1, "s:wren", "Wren", "Good work.")
	app.once(1, "s:wren", "Wren", "Good work.")
	await _wait(0.3)
	check(app.threads["s:wren"].list.size() == 1 and app.badge() >= 1, "the story writes once")
	shell.open("burnr", "thread", "s:wren")
	check(int(app.threads["s:wren"].new) == 0, "read is read")
	# 911: somebody sends a car, and there is a case.
	var before: int = phone.police.cases().size()
	hud.take()
	shell.run(["call", "911"], "burnr")
	check(shell.stack[-1][0] == "call" and String(shell.page.rows[0].sub) == "Ringing", "911 rings")
	await _wait(0.4)
	check(me.gesture == 8, "with the phone at the ear")
	await _until(func() -> bool: return not (app.line_.get("options", []) as Array).is_empty(), 9.0)
	check(app.line_.options.size() >= 3, "somebody asks what is going on")
	phone.ask("burnr", "choose", "shots")
	await _until(func() -> bool: return bool(app.line_.get("over", false)), 3.0)
	check(bool(app.line_.get("over", false)) and phone.police.cases().size() > before, "shots fired: they come (%d calls)" % phone.police.cases().size())
	shell.back()
	hud.put_away()
	# A resident who likes us gives us a number.
	var l: Residents.Life = null
	for x: Residents.Life in phone.residents.lives:
		if not Residents.sleeps(x) and x.scared <= 0.0:
			l = x
			break
	for i in 12:
		phone.minds.deed_seen("met", l, 1, 1.0)
		phone.minds.deed_seen("chat", l, 1, 1.0)
	var likes: float = phone.minds.memory.opinion(l.one.slot, phone.minds.who(Players.id_of(1)), Clock.game_s)
	note("opinion %.2f" % likes)
	app._of(1).erase("r:%d" % l.one.id)
	app._chatted(1, l, "chat")
	check(not app._of(1).has("r:%d" % l.one.id), "nobody gives a number to somebody they met once")
	for i in 3:
		app._chatted(1, l, "chat")
	if likes >= float(app.row.friend):
		await _until(func() -> bool: return app.threads.has("r:%d" % l.one.id), 9.0)
		check(app.threads.has("r:%d" % l.one.id), "a friend gives us a number: %s" % app.threads.get("r:%d" % l.one.id, {}))
	else:
		check(not app._of(1).has("r:%d" % l.one.id), "strangers don't give a number")
	for who: String in app.row.people:
		if bool(app.row.people[who].have) and who != "911":
			shell.open("burnr")
			await _wait(0.3)
			shell.run(["call", who], "burnr")
			await _until(func() -> bool: return not (app.line_.get("options", []) as Array).is_empty() or bool(app.line_.get("over", false)), 10.0)
			for o: Array in (app.line_.options as Array).slice(0, 1):
				phone.ask("burnr", "choose", o[0])
				await _until(func() -> bool: return bool(app.line_.get("over", false)), 3.0)
			check(bool(app.line_.over) and not String(app.line_.says[-1]).contains("{"), "%s: %s" % [who, app.line_.says])
	phone.ask("burnr", "text", ["hello", "p:nobody"])
	phone.ask("burnr", "text", [5, {}])
	phone.ask("burnr", "call", 7)
	await _wait(0.4)
	check(not app._of(1).has("p:nobody"), "nobody writes to somebody who isn't there")


# ----------------------------------------------------------------------------------------------------------------------- the feed
func _feed() -> void:
	var app: Object = phone.apps.puddle
	check(app.feed.size() >= 4, "%d posts to begin with" % app.feed.size())
	for p: Array in app.feed.slice(0, 5):
		note("%s %s: %s" % [p[1], p[2], p[3]])
	var before: Array = app._posts().duplicate()
	for i in 60:
		app._nothing_much(12.0 * 3600.0)
	var texts: Array = app._posts().slice(0, 40).map(func(p: Array) -> String: return p[3])
	var near := 0
	for i in texts.size():
		near += int(texts.find(texts[i], i + 1) in range(i + 1, i + 9))
	check(texts.size() == 40 and near == 0, "forty posts on one noon, the same one %d times within eight" % near)
	for t: String in texts.slice(0, 12):
		note(t)
	check(not texts.any(func(t: String) -> bool: return t.contains("{")), "every name is filled in")
	app._posts().assign(before)
	var got := 0
	for i in 12:
		var l: Residents.Life = phone.residents.lives[i * 7 % phone.residents.lives.size()]
		app._wrote.clear()
		Events.post(&"crime_seen", [{"what": "shots", "witness": l.one.id, "case": 1000 + i, "x": me.at().x, "z": me.at().z, "desc": {"top": "olive", "coat": "rain jacket"}, "car": {}}])
	await _wait(0.3)
	got = app._later.size()
	check(got > 0, "witnesses write about it (%d of 12)" % got)
	var n := int(app.feed[0][0]) if not app.feed.is_empty() else 0
	n = int(app.feed[0][0])
	for x: Array in app._later:
		x[0] = 0.0
	await _until(func() -> bool: return int(app.feed[0][0]) > n, 3.0)
	note("%s: %s" % [app.feed[0][1], app.feed[0][3]])
	check(int(app.feed[0][0]) > n and not (app.feed[0][7] as Array).is_empty(), "it is in the feed, with a place")
	phone.ask("puddle", "write", ["first!", null])
	await _wait(0.5)
	check(app.feed.any(func(p: Array) -> bool: return p[3] == "first!"), "we post something")
	var mine: Array = app.feed.filter(func(p: Array) -> bool: return p[3] == "first!")[0]
	phone.ask("puddle", "like", int(mine[0]))
	await _wait(0.4)
	check(int(mine[6]) == 1 and app.liked.has(int(mine[0])), "a like")
	phone.ask("puddle", "like", int(mine[0]))
	await _wait(0.4)
	check(int(mine[6]) == 0, "and not any more")
	phone.ask("puddle", "write", ["again", null])
	await _wait(0.4)
	check(not app.feed.any(func(p: Array) -> bool: return p[3] == "again"), "not twice in a moment")


# ------------------------------------------------------------------------------------------------------------------------ scancat
func _scan() -> void:
	var app: Object = phone.apps.scancat
	app.log_.clear()
	app._late.clear()
	phone.police.amnesty()
	var at := me.at()
	for i in phone.residents.walks.doors.size():       # somewhere the city police look after
		if phone.police.agencies.whose(phone.residents.walks.door(i)).n == 0:
			at = phone.residents.walks.door(i)
			break
	play.town.set_busy(1.0)                            # patrols come out of the traffic
	await _until(func() -> bool: return phone.police.units.any(func(u: Object) -> bool: return u.force.n == 0 and u.row != null), 60.0)
	phone.police.alarm("robbery", at)
	await _until(func() -> bool: return not app._late.is_empty() or not app.log_.is_empty(), 45.0)
	check(app.log_.is_empty() and not app._late.is_empty(), "free runs behind (%s, %s, radio %s, %s)" % [app.log_, app._late, phone.police.radio.said.slice(-3), phone.police.units.map(func(u: Object) -> Array: return [u.force.key, u.state, u.case != null, u.off])])
	for x: Array in app._late:
		x[0] = 0.0
	await _until(func() -> bool: return not app.log_.is_empty(), 3.0)
	check(not app.log_.is_empty() and (app.log_[0][3] as Array).is_empty(), "then it says what, not where: %s" % [app.log_.slice(0, 1)])
	Bank.change(1, 500, "Test")
	var had := Bank.has(1)
	phone.ask("scancat", "pay")
	await _wait(0.4)
	check(Bank.has(1) == had - int(app.row.price) and Clock.game_s < app.until, "Pro costs $%d" % (had - Bank.has(1)))
	phone.ask("scancat", "alerts", true)
	await _wait(0.4)
	check(app.alerts, "alerts on")
	app.log_.clear()
	phone.police.amnesty()
	phone.police.alarm("shots", me.at() + Vector3(20, 0, 20))
	await _until(func() -> bool: return not app.log_.is_empty(), 15.0)
	check(not app.log_.is_empty() and (app.log_[0][3] as Array).size() == 3, "live, and where: %s" % [app.log_.slice(0, 1)])


# ------------------------------------------------------------------------------------------------------------------------ a friend
func _guest_calls() -> void:
	Bank.change(1, 1000, "Test")
	check(Game.host() == OK, "we host")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", ProjectSettings.globalize_path("user://tests/phone.guest.log"), "res://tools/tests/phone_test.tscn", "--", "joins"])
	await _until(func() -> bool: return Net.players.size() > 1 and Net.is_ready(Net.players.keys().max()), 60.0)
	var peer: int = Net.players.keys().max()
	check(peer != 1, "a friend is here")
	var app: Object = phone.apps.burnr
	var key := "p:" + Wallet.key_of(peer)
	await _wait(3.0)
	check(app._contacts().any(func(c: Array) -> bool: return c[0] == key), "their number is in the phone")
	phone.ask("burnr", "text", ["meet me at the pier", key])
	await _wait(0.4)
	phone.ask("cedar", "send", [peer, 100])
	await _wait(0.4)
	hud.take()
	app.page("call", key)
	phone.ask("burnr", "call", key)
	await _until(func() -> bool: return not (app.line_.get("options", []) as Array).is_empty(), 10.0)
	phone.ask("burnr", "choose", "come")
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	if not FileAccess.file_exists(OUT):
		check(false, "the friend reports back")
		OS.kill(pid)
		return
	var x: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	note("friend: %s" % JSON.stringify(x))
	check((x.texts as Array).has("meet me at the pier") and int(x.texts.size()) >= 2, "they got the text and the call")
	check(int(x.money) == int(phone.apps.cedar.row.start) + 100, "and the money ($%d)" % int(x.money))
	check(bool(x.route), "where to come to")
	check(int(x.ads) == phone.apps.swapline.ads.size() and int(x.posts) > 3, "the same ads and feed (%d, %d)" % [int(x.ads), int(x.posts)])
	check(int(x.pages) > 35 and int(x.hours) == phone.apps.waypoint.hours.size() and int(x.hours) > 0 and int(x.bad) == 0, "every page opens there too (%d, %d bad)" % [int(x.pages), int(x.bad)])
	check(int(x.hand) in [8, 14], "phones in hands cross the net (%d)" % int(x.hand))
	check(app.threads.get(key, {"list": []}).list.any(func(t: Array) -> bool: return t[1] == "on my way"), "their answer is here")
	# Their cam: they let everybody, we look, and what they send comes through the host's hands.
	var ride: Object = phone.apps.ridealong
	check(await _until(func() -> bool: return ride.can.has(peer), 5.0), "they let us look through their cam")
	ride.watch(peer)
	await _until(func() -> bool: return ride.watching == peer, 3.0)
	var t0 := Time.get_ticks_msec()
	while ride.stills < 3 and Time.get_ticks_msec() - t0 < 8000:
		ride.mind(get_process_delta_time(), true)
		await get_tree().process_frame
	check(ride.stills >= 3 and ride.still.size() == 900, "and get their stills (%d of %d bytes)" % [ride.stills, ride.still.size()])
	check(await _until(func() -> bool: return not ride.can.has(peer), 10.0) and ride.watching == 0, "until they take it back")
	OS.kill(pid)


## Who may look through whose cam. The rules alone, with a second player who is only a number.
func _ride() -> void:
	var app: Object = phone.apps.ridealong
	Settings.put("cams/share", false)
	Net.players[7] = {"name": "Sal", "link": 0, "ready": false}
	await _wait(1.0)
	check(not app.lets(1, 7) and not app.lets(7, 1), "nobody sees anybody's to begin with")
	app.asked(7, "watch", [1, true])
	check(not app._eyes.has(7), "and can't just look")
	app.asked(1, "let", [7, true])
	check(app.lets(1, 7) and not app.lets(7, 1), "one lets the other, not the other way round")
	app.asked(7, "watch", [1, true])
	check(app._eyes.get(7) == [1, true] and app.watchers == [7] and app.wanted, "now they look, and we are told")
	app.asked(7, "watch", [7, true])
	check(not app._eyes.has(7), "not through their own")
	app.asked(7, "watch", [1, false])
	check(app.watchers == [7] and not app.wanted, "from close by nothing goes over the line")
	app.asked(1, "let", [7, false])
	check(not app._eyes.has(7) and app.watchers.is_empty(), "taken back, it ends at once")
	for junk: Array in [["let", 5], ["let", ["a", 1]], ["let", [99, true]], ["watch", []], ["watch", [1.5, 2]], ["all", "yes"], ["what", null]]:
		app.asked(7, junk[0], junk[1])
	check(not bool(app._lets[7].all) and (app._lets[7].to as Dictionary).is_empty(), "nonsense does nothing")
	app.asked(7, "all", true)
	check(app.can.has(7), "they let everybody")
	app.next()
	await _wait(0.3)
	check(app.watching == 7, "the key takes the next one who does")
	app._still(1, PackedByteArray([7, 0, 0, 0, 1, 2, 3]))
	check(app.still.size() == 3 and app.stills == 1, "a picture of theirs comes in")
	app._still(1, PackedByteArray([9, 0, 0, 0, 1, 2, 3]))
	check(app.stills == 1, "one of somebody else doesn't")
	await _wait(0.3)
	app.next()
	await _wait(0.3)
	check(app.watching == 0, "and after the last one it is off")
	Net.players.erase(7)
	app._gone(7)


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	var app: Object = phone.apps.burnr
	var who := func() -> Dictionary:
		for w: String in app.threads:
			if w.begins_with("p:"):
				return {"who": w, "list": app.threads[w].list}
		return {"who": "", "list": []}
	await _until(func() -> bool: return (who.call().list as Array).size() >= 2, 30.0)
	phone.ask("burnr", "text", ["on my way", who.call().who])
	await _wait(1.0)
	var pages := 0
	var bad := 0
	for id: String in phone.apps:
		for p: Array in phone.apps[id].pages():
			pages += 1
			bad += int((phone.apps[id].page(p[0], p[1]) as Dictionary).is_empty())
	var route := shell.notes.any(func(n: Dictionary) -> bool: return not (n.go as Array).is_empty() and n.go[0] == "route")
	var hand := 0
	var host := Players.id_of(1)
	if Game.people.has(host):
		hand = Game.people.extra(host)[5] & 15
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"texts": (who.call().list as Array).map(func(t: Array) -> String: return t[1]), "money": phone.apps.cedar.sum, "route": route, "ads": phone.apps.swapline.ads.size(), "posts": phone.apps.puddle.feed.size(), "pages": pages, "hours": phone.apps.waypoint.hours.size(), "bad": bad, "hand": hand}))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	var ride: Object = phone.apps.ridealong
	Settings.put("cams/share", true)
	var small := PackedByteArray()
	small.resize(900)
	var sent := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25_000:
		ride.mind(0.1, false)
		if ride.wanted:
			ride.send(small)
			sent += 1
			if sent > 25:
				Settings.put("cams/share", false)
		await _wait(0.1)
	get_tree().quit()


# --------------------------------------------------------------------------------------------------------------------------- hands
func _press(k: Key, down: bool, letter: String = "") -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.unicode = letter.unicode_at(0) if letter != "" else 0
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _key(k: Key, letter: String = "") -> void:
	await _press(k, true, letter)
	await _press(k, false)


func _wheel(b: MouseButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> bool:
	var t0 := Time.get_ticks_msec()
	var p0 := Clock.play_s
	while _left(t0, p0, s):
		if ok.call():
			return true
		await get_tree().process_frame
	return ok.call()


## Seconds of the game, not of the wall: on a busy machine the game runs slower, and so does what we wait for.
func _left(t0: int, p0: float, s: float) -> bool:
	var wall := (Time.get_ticks_msec() - t0) / 1000.0
	return wall < s or (Clock.play_s - p0 < s and Clock.play_s != p0 and wall < s * 4.0)
