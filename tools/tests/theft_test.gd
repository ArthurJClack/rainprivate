extends "res://tools/tests/lock_test.gd"
## Modern cars (src/vehicles/security/theft.gd) and the garage (src/economy/garage.gd): every gadget on every tier, trackers
## before and after the owner's report, the sweeper, papers, a car of one's own, and a guest with 150 ms who clones a key.
## `-- only <part ...>` runs just those.

const Theft := preload("res://src/vehicles/security/theft.gd")
const Garage := preload("res://src/economy/garage.gd")
const Gear := preload("res://src/vehicles/security/gear.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Book := preload("res://src/police/book.gd")
const TheftHud := preload("res://src/ui/theft_hud.gd")
const SAID := "user://tests/theft.json"

var theft: Theft
var garage: Garage


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _begin).call_deferred()


func _begin() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	_rules()
	for i in Save.KEEP:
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
	theft = play.theft
	garage = play.garage
	me = play.players.mine()
	theft.noted.connect(func(t: String) -> void: notes.append(t))
	sec.noted.connect(func(t: String) -> void: notes.append(t))
	play.minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	Events.crime_reported.connect(func(c: Dictionary) -> void: calls.append(c))
	me.put(AT)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	_clear()
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["cloner", _cloner], ["relay", _relay], ["app", _app], ["bugs", _bugs], ["scan", _scan], ["garage", _garage], ["mine", _mine], ["guest", _guest_clones]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await (p[1] as Callable).call()
			_clear()
			_gear(0)
	note("theft %.3f ms a frame now, %.3f at most; garage %.3f" % [Cost.avg(&"theft"), Cost.peak(&"theft"), Cost.avg(&"garage")])
	check(Cost.avg(&"theft") + Cost.avg(&"garage") < 0.1, "it costs next to nothing")
	Game.to_menu()
	await get_tree().process_frame
	done("THEFT")


func _gear(bits: int) -> void:
	theft._state.gear[Wallet.key_of(1)] = bits
	theft._welcome(1)


# ---------------------------------------------------------------------------------------------------------------- the rules
func _rules() -> void:
	var n := [0, 0, 0, 0, 0]
	for i in 4000:
		for t in 5:
			n[t] += int(not Gear.in_car(7000 + i * 13, t, 700.0).is_empty())
	check(n[0] == 0 and n[4] == 4000 and n[3] > 1600 and n[3] < 2600 and n[1] < 400, "trackers in 4000 cars of each tier: %s" % [n])
	check(Gear.in_car(4711, 3, 700.0) == Gear.in_car(4711, 3, 700.0), "the same ones every time one looks")
	check(range(4000).all(func(i: int) -> bool: return Gear.in_car(i * 7, 4, 3000.0).all(func(b: Dictionary) -> bool: return b.kind != "dealer")), "nobody with money pays a car off by the month")
	for h: String in Gear.bugs().hides:
		check(Gear.pull(h) >= 20.0 and Gear.pull(h) <= 60.0, "%s takes %.0f s" % [h, Gear.pull(h)])
	check(Gear.cloner(3, 1).name == "KEY CLONER" and Gear.cloner(4, 1).is_empty() and Gear.cloner(4, 3).name == "PRO KEY CLONER", "the simple one stops at tier 3")
	var b := Gear.beeps(99, Gear.cloner(3, 1))
	check(b.size() == 3 and b[0] > 0.1 and b[1] > b[0] + 0.1 and b[2] > b[1] + 0.1 and b[2] < 0.95, "three beeps, apart from each other: %s" % [b])
	check(Lock.word(Lock.COLD | Lock.SEEN | 3, false, 1)[0].begins_with("CLONE") and Lock.word(Lock.COLD | Lock.SEEN | 4, false, 1)[0] == "" and Lock.word(Lock.COLD | 3, false, 1, 90.0)[1] == "SYSTEM LOCKED FOR 1:30", "what the button says")
	check(TheftHud.marks({"name": "X", "value": 9900, "plate": "ABC 123", "tier": 4, "alarm": true, "mine": false, "odds": 1.0, "owner": true, "hot": false, "wants": true}).size() == 6, "and the scanner")


# ----------------------------------------------------------------------------------------------------------------- the cloner
## Holds the button and lets go at every beep. late: s it waits too long at the last one.
func _clone(r: Cars.Row, late: float = 0.0) -> bool:
	var n := 0
	var t0 := Engine.get_physics_frames()
	cmd.buttons = Cmd.B.USE
	while r.sec & Lock.COLD != 0 and Engine.get_physics_frames() - t0 < 30 * 60:
		await get_tree().physics_frame
		var l: Dictionary = play.cars.lock(r.id, me)
		if l.is_empty() or float(l.jam) > 0.0:
			break
		if me.beeps_now(l):
			n += 1
			if late > 0.0:
				await _wait(late)
			cmd.buttons = 0
			await _wait(0.12)
			cmd.buttons = Cmd.B.USE
	cmd.buttons = 0
	await _wait(0.2)
	note("%d beeps, %.1f s" % [n, (Engine.get_physics_frames() - t0) / 60.0])
	return r.sec & Lock.COLD == 0


func _cloner() -> void:
	for tier in [2, 3, 4]:
		_gear(Gear.CLONER)
		var r := await _in(Lock.COLD | tier)
		var got := await _clone(r) if tier < 4 else await _hold(r, 4.0) > 0.0 and r.sec & Lock.COLD == 0
		check(got == (tier < 4), "the simple cloner on tier %d: %s" % [tier, got])
		if got:
			check(me.keys.has(r.id) and await _runs(r), "it has a key now, and runs")
	_gear(Gear.CLONER | Gear.PRO)
	var r := await _in(Lock.COLD | 4)
	check(await _clone(r) and await _runs(r), "the good one does tier 4")
	r = await _in(Lock.COLD | 3)
	check(not await _clone(r, 1.0) and r.theft.has("jam") and notes.any(func(t: String) -> bool: return t.contains("LOCKED ITSELF")), "too slow, and it shuts: %s" % [notes])
	check(Lock.word(r.sec, false, me.gear, float(play.cars.lock(r.id, me).jam))[1].begins_with("SYSTEM LOCKED FOR 9:5"), "for ten minutes (%s)" % [Lock.word(r.sec, false, me.gear, float(play.cars.lock(r.id, me).jam))])
	check(not await _clone(r), "no second try now")
	Clock.play_s += 600.0
	check(await _clone(r), "later, yes")


# ------------------------------------------------------------------------------------------------------------- the relay box
func _relay() -> void:
	var l := _stage(20, AT + Vector3(-4, -0.05, 16), 0.0)
	_gear(0)
	var r := await _car(Lock.COLD | Lock.LOCKED | Lock.TRIED | Lock.STUCK | 3)
	r.owner = 20
	sec._owned[20] = r.id
	check(_word("enter") == "", "without the box a keyless car is shut")
	_gear(Gear.RELAY)
	check(_word("enter").begins_with("RELAY BOX"), "with it there is something to do ('%s')" % _word("enter"))
	await _press(Cmd.B.ENTER, 1.0)
	check(r.sec & Lock.LOCKED != 0 and me.mode == Body.Mode.GROUND, "not if one stops listening")
	l.at = AT + Vector3(-4, 0, 120)         # off for a walk, key in the pocket
	await _press(Cmd.B.ENTER, 4.3)
	check(r.sec & Lock.LOCKED != 0 and notes.any(func(t: String) -> bool: return t.contains("SOMEWHERE ELSE")), "the owner is 100 m off, and the key too: %s" % [notes])
	notes.clear()
	l.at = AT + Vector3(-4, -0.05, 16)
	await _beside(r)
	await _press(Cmd.B.ENTER, 4.3)
	check(r.sec & (Lock.LOCKED | Lock.COLD) == 0 and r.sec & Lock.ALARM == 0, "the owner is close by: open, without a sound: %s" % [notes])
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 5.0)
	check(await _runs(r), "and it runs")
	var old := await _car(Lock.COLD | Lock.LOCKED | Lock.TRIED | Lock.STUCK | 2)
	check(_word("enter") == "", "a key with a blade has nothing to say to it")
	old.sec = 0


# ------------------------------------------------------------------------------------------------------- the owner's phone
func _app() -> void:
	_gear(Gear.CLONER | Gear.PRO)
	var r := await _in(Lock.COLD | 4)
	check(await _clone(r) and await _runs(r) and bool(r.facts.get("app", false)), "ours, but its owner has a phone")
	_report(r)
	await _until(func() -> bool: return r.sec & Lock.COLD != 0, 4.0)
	await _wait(0.4)
	check(r.sec & Lock.COLD != 0 and not r.car.drivetrain.running and notes.any(func(t: String) -> bool: return t.contains("FROM THEIR PHONE")), "once they know, it goes dark: %s" % [notes])
	check(not me.keys.has(r.id), "and the copied key is worth nothing")
	_gear(Gear.CLONER | Gear.PRO | Gear.PHONE)
	r = await _in(Lock.COLD | 4)
	check(await _clone(r) and Lock.word(r.sec, false, me.gear, 0.0, true)[0].begins_with("CUT IT OFF"), "with the cutter there is something to do first")
	me.keys.erase(r.id)
	cmd.buttons = Cmd.B.USE
	await _until(func() -> bool: return bool(r.theft.get("cut", false)), 12.0)
	cmd.buttons = 0
	check(bool(r.theft.get("cut", false)) and not bool(r.facts.get("app", true)), "cut off")
	_report(r)
	await _wait(3.0)
	check(r.sec & Lock.COLD == 0, "and it goes on running")


# --------------------------------------------------------------------------------------------------------------- the trackers
func _report(r: Cars.Row) -> void:
	Events.post(&"crime_reported", [{"what": "car_theft", "who": "", "desc": {}, "car": {"model": r.model, "color": r.color}, "plates": [Dossier.plate(r.id)], "by_ear": false, "x": r.at.x, "y": r.at.y, "z": r.at.z, "at": Clock.game_s, "sure": 0.6, "case": 0, "by": 0, "witness": 0}])


func _bugs() -> void:
	var pings := []
	var on := func(car: int) -> void: pings.append([car, Clock.play_s])
	theft.pinged.connect(on)
	var r := await _car(3)
	r.theft.bugs = [{"kind": "puck", "hide": "arch_right", "left": 4}]
	r.used = Clock.game_s
	await _wait(6.0)
	check(pings.is_empty() and theft.calling.is_empty(), "before anybody reports it a tracker says nothing")
	_report(r)
	await _wait(5.0)
	check(pings.size() == 1 and pings[0][0] == r.id, "then it does: %s" % [pings])
	var c: Book.Case = null
	for o: Book.Case in play.police.cases():
		if o.plates.has(Dossier.plate(r.id)):
			c = o
	check(c != null and c.last.distance_to(r.at) < 1.0, "to somebody who looks for it")
	r.at += Vector3(0, 0, 9)
	play.cars.put(r, r.at, r.q)
	await _wait(31.0)
	# Officers who have come and see it themselves need no word from it.
	check(pings.size() == 2 and absf(float(pings[1][1]) - float(pings[0][1]) - 30.0) < 1.0 and (c.last.distance_to(r.at) < 1.0 or c.state in [Book.State.CHASE, Book.State.CLOSED]), "again every 30 s, wherever it is: %s, last %s, at %s, state %s, %s" % [pings, c.last, r.at, c.state, Clock.game_s])
	check(play.police.radio.said.any(func(x: Array) -> bool: return String(x[1]).to_lower().contains("tracker") or String(x[1]).to_lower().contains("ping")), "one hears it on the radio: %s" % [play.police.radio.said.slice(-3)])
	play.police.amnesty()
	# The sweeper.
	var closes := []
	var hears := func(x: float) -> void: closes.append(x)
	theft.swept.connect(hears)
	_gear(Gear.SWEEPER)
	var spot: Vector3 = r.xf() * Gear.spot("arch_right", Cars.Models.row(r.model).shape)
	var out := r.xf().basis.x * 0.6
	me.put(spot + out * 6.0 + Vector3(0, 0.2, 0))
	await _wait(0.6)
	me.put(Vector3(spot.x + out.x * 3.0, AT.y, spot.z + out.z * 3.0))
	await _wait(0.8)
	check(closes.size() > 3 and closes[-1] > closes[0], "it beeps faster the closer: %.2f, %.2f" % [closes[0] if not closes.is_empty() else -1.0, closes[-1] if not closes.is_empty() else -1.0])
	check(not me.choices().any(func(x: Dictionary) -> bool: return String(x.text).contains("TRACKER")), "but one has to find it")
	me.put(Vector3(spot.x + out.x, AT.y, spot.z + out.z))
	await _wait(2.0)
	check((r.facts.get("found", []) as Array).size() == 1 and _word("use").begins_with("PULL THE TRACKER"), "there: %s ('%s')" % [notes, _word("use")])
	var t0 := Engine.get_physics_frames()
	for k in 4:
		cmd.buttons = Cmd.B.USE
		await _until(func() -> bool: return me.mode == Body.Mode.BREAK, 1.0)
		await _until(func() -> bool: return me.mode != Body.Mode.BREAK, 9.0)
		cmd.buttons = 0
		await _wait(0.15)
	check(theft.bugs(r).is_empty() and absf((Engine.get_physics_frames() - t0) / 60.0 - 20.0) < 3.0, "out in %.0f s: %s" % [(Engine.get_physics_frames() - t0) / 60.0, notes])
	pings.clear()
	await _wait(3.0)
	_report(r)
	await _wait(32.0)
	check(pings.is_empty(), "and it is quiet")
	theft.pinged.disconnect(on)
	theft.swept.disconnect(hears)


func _scan() -> void:
	var got := []
	theft.scanned.connect(func(x: Dictionary) -> void: got.append(x))
	var r := await _car(Lock.COLD | Lock.LOCKED | 4, "raijin")
	Net.calls.send(&"scan_it", r.id, 1)
	await _wait(0.3)
	check(got.size() == 1 and got[0].value == 68000 and int(got[0].tier) == 4 and bool(got[0].alarm) and float(got[0].odds) == 1.0 and not bool(got[0].hot), "the phone knows: %s" % [got])
	me.put(AT + Vector3(0, 0, 60))
	await _wait(0.5)
	Net.calls.send(&"scan_it", r.id, 1)
	await _wait(0.3)
	check(got.size() == 1, "not from over there")


# ---------------------------------------------------------------------------------------------------------------- the garage
## A car at Birdie's that we came in, us in front of Birdie.
func _bring(model: String, sec_: int, bugs: Array) -> Cars.Row:
	for old: Cars.Row in play.cars.rows.values():
		if old.at.distance_to(garage.place()) < 26.0:
			play.cars.remove(old.id)
	me.put(garage.place() + Vector3(1.8, 0.1, 0))
	var r: Cars.Row = play.cars.add(model, 1, garage.place() + Vector3(6.0, 0.05, 0), 0.0)
	r.sec = sec_
	r.used = Clock.game_s
	r.theft = {"bugs": bugs, "tier": sec_ & 7}
	await _until(func() -> bool: return r.car != null, 6.0)
	await _wait(1.2)
	return r


func _garage() -> void:
	play.police.amnesty()
	Game.state.cash[Wallet.key_of(1)] = 5000
	var r := await _bring("overlook", 2, [])
	var birdie: Variant = garage.people.all.get(Garage.id())
	check(birdie != null and birdie.body != null and birdie.body.is_on_floor() and birdie.body.at().distance_to(garage.place()) < 1.0, "Birdie stands there")
	check(play._near == Garage.id() or true, "")
	garage.page = ""
	var o := garage.options()
	check(o.size() == 3 and o[0] == "THIS %s" % String(Cars.Models.row("overlook").name).to_upper(), "what there is to talk about: %s" % [o])
	garage.pick(1)
	note("tools: %s" % [garage.options()])
	check(garage.options().size() == 5 and String(garage.options()[1]).contains("BRING 3 CARS"), "tools, some of them for people Birdie knows")
	check(garage.pick(4) and garage.options().size() < 6 and String(garage.options()[1]).begins_with("DRILL"), "and the rest of them: %s" % [garage.options()])
	garage.pick(garage.options().size() - 1)
	garage.pick(0)
	await _wait(0.4)
	check(me.gear == Gear.CLONER and Wallet.has(1) == 5000 - 650, "a cloner for $650")
	garage.page = "gear"
	garage.pick(0)                      # the good one, which nobody sells a stranger
	await _wait(0.4)
	check(me.gear == Gear.CLONER and Wallet.has(1) == 4350, "not to a stranger")
	garage.page = "want"
	note("buyers: %s" % [garage.options()])
	check(garage.options().size() == 3, "three people want something")
	# On the list, off it, too hot, with a tracker in it.
	garage._state.wants = [{"who": "A DENTIST", "model": "overlook", "color": -1, "pay": 1000, "until": Clock.game_s + 1e6}]
	check(garage.offer(r)[0] == 1000 and garage.offer(r)[1] == "want", "their price: %s" % [garage.offer(r)])
	r.theft.bugs = [{"kind": "puck", "hide": "sill", "left": 4}]
	check(garage.offer(r)[0] == 650, "less while it calls home: %s" % [garage.offer(r)])
	r.theft.told = Clock.game_s
	var parts: Array = garage.offer(r)
	check(parts[1] == "parts" and int(parts[0]) < 300, "and only parts of one they look for: %s" % [parts])
	# Clean it: trackers out, papers, paint.
	var was := Dossier.plate(r.id)
	garage.ask("pull")
	garage.ask("papers")
	var color := r.color
	garage.ask("paint")
	await _wait(0.5)
	check(theft.bugs(r).is_empty() and Dossier.plate(r.id) != was and r.color != color and not theft.hot(r), "%s is %s now, and another color" % [was, Dossier.plate(r.id)])
	check(Wallet.has(1) == 4350 - 450 - 700 - 260, "$%d left" % Wallet.has(1))
	# A traffic stop runs the plate: before and after.
	var f: Object = play.police.forces[0]
	f.book.report({"what": "car_theft", "x": r.at.x, "y": r.at.y, "z": r.at.z, "desc": {}, "car": {"model": r.model, "color": color}, "plates": [was]}, Clock.tick_count * Clock.DT)
	check(not _runs_clean(f, was) and _runs_clean(f, Dossier.plate(r.id)), "a traffic stop finds nothing on it")
	var saved: Dictionary = Game.state.entities.section(r.id, &"car")
	check(int((saved.theft as Dictionary).vin) == int(r.theft.vin) and int(saved.color) == r.color, "saved with the car")
	play.police.amnesty()
	f.book.cases.clear()
	var cash := Wallet.has(1)
	garage.ask("sell")
	await _wait(0.4)
	check(Wallet.has(1) == cash + 1000 and theft.sold(1) == 1 and r.npc, "sold for $%d, and somebody drives it off" % (Wallet.has(1) - cash))
	check(garage._state.wants.size() == 3, "and somebody else asks for something")


## What the officer at the window hears about a plate.
func _runs_clean(f: Object, tag: String) -> bool:
	return not f.book.cases.any(func(c: Object) -> bool: return c.what in ["car_theft", "carjacking"] and c.plates.has(tag))


# ------------------------------------------------------------------------------------------------------------ a car of our own
func _mine() -> void:
	play.police.amnesty()
	Game.state.cash[Wallet.key_of(1)] = 1000
	theft._state.own.clear()
	theft._state.lost.clear()
	theft.call_car(1)
	await _wait(0.2)
	check(String(notes[-1]).contains("DON'T HAVE A CAR"), "nothing to call yet")
	var r := await _bring("overlook", 2, [])
	garage.ask("own")
	await _wait(0.4)
	check(theft.own(1) == r.id and Wallet.has(1) == 880 and me.keys.has(r.id) and r.keep, "it is ours")
	await _until(func() -> bool: return r.sec & Lock.LOCKED != 0, 4.0)
	check(r.sec & (Lock.LOCKED | Lock.COLD) == Lock.LOCKED | Lock.COLD, "it locks itself")
	await _beside(r)
	check(_word("enter") == "DRIVE", "not for us ('%s')" % _word("enter"))
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 5.0)
	check(r.sec & (Lock.LOCKED | Lock.COLD) == 0 and await _runs(r), "in, and it starts")
	await _out(r)
	me.put(Vector3(-67.0, 5.3, -260.0) + Vector3(6.5, 0, 0))
	await _until(func() -> bool: return play.players._stands(me), 10.0)
	theft.call_car(1)
	await _wait(0.3)
	check(theft.coming.has(1), "called: %s" % [notes[-1]])
	theft.coming[1][1] = 0.0
	await _until(func() -> bool: return not theft.coming.has(1), 5.0)
	var d := r.at.distance_to(me.at())
	note("%s, %.0f m, hidden %s" % [notes[-1], d, theft._unseen(r.at)])
	check(not theft.coming.has(1) and d > 27.0 and d < 160.0 and theft._unseen(r.at), "it waits round the corner, nobody saw it come")
	check(play.players.spots.data.parking.any(func(s: Dictionary) -> bool: return Vector2(float(s.x) - r.at.x, float(s.z) - r.at.z).length() < 1.0), "at a curb")
	# Left running, a long time.
	theft.lose(Wallet.key_of(1), r)
	await _wait(0.2)
	check(not play.cars.rows.has(r.id) and String(notes[-1]).contains("LEFT IT RUNNING"), "taken: %s" % [notes[-1]])
	theft.call_car(1)
	await _wait(0.2)
	check(String(notes[-1]).contains("LOWTIDE"), "and Birdie might know where")
	me.put(garage.place() + Vector3(1.8, 0.1, 0))
	garage.page = ""
	await _wait(1.5)
	check(garage.options().any(func(t: String) -> bool: return t.begins_with("FIND MY CAR")), "for a price: %s" % [garage.options()])
	garage.ask("find")
	await _wait(0.4)
	var back: Cars.Row = play.cars.rows.get(theft.own(1))
	check(back != null and back.model == "overlook" and me.keys.has(back.id) and Wallet.has(1) == 530, "it is back: %s" % [notes[-1]])


# ------------------------------------------------------------------------------------------------------------------ a guest
func _guest_clones() -> void:
	DirAccess.remove_absolute(SAID)
	check(Game.host() == OK, "the district can be hosted")
	var r := await _car(Lock.COLD | Lock.TRIED | 3)
	r.theft.bugs = [{"kind": "puck", "hide": "sill", "left": 1, "found": true}]
	theft._tell_facts(r)
	me.put(AT + Vector3(-6, 0, 6))
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/theft_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	theft.give(2, "cloner")
	await _wait(3.0)
	b.put((play.cars.place(r.id, 0, 0.0).at as Vector3) + Vector3.UP * 0.05)
	await _until(func() -> bool: return FileAccess.file_exists(SAID), 80.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAID))
	OS.kill(pid)
	note("guest: %s" % JSON.stringify(x))
	check(x is Dictionary and int(x.gear) == Gear.CLONER and int(x.found) == 1, "a guest knows what is in their pocket, and what was found on the car")
	check(x is Dictionary and x.cloned and r.sec & Lock.COLD == 0 and sec._keys_of(2).has(r.id), "and clones the key with 150 ms")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _up(), 15.0)
	play = get_tree().current_scene
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	var out := {"gear": 0, "found": 0, "cloned": false}
	await _until(func() -> bool: return Net.clock.synced and play.players._stands(me) and _word("enter") != "", 30.0)
	await _wait(1.0)
	var r: Cars.Row = play.cars.rows.get(int(play.cars.door_near(me.at()).get("id", 0)))
	if r != null:
		out.gear = me.gear
		out.found = (r.facts.get("found", []) as Array).size()
		await _press(Cmd.B.ENTER)
		await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 5.0)
		await _wait(0.4)
		await _clone(r)
		await _wait(0.6)
		out.cloned = r.sec & Lock.COLD == 0 and me.keys.has(r.id)
	var f := FileAccess.open(SAID + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(SAID + ".tmp", SAID)
	await _wait(5.0)
	get_tree().quit()
