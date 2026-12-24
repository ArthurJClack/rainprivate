extends "res://tools/tests/minds_test.gd"
## Tempers in the real game (src/pop/tempers.gd): how far somebody goes when they are bumped into and called names, fists
## and guns that come out, those who chase and those who film, running that catches, and what friends tell each other.

const Tempers := preload("res://src/pop/tempers.gd")
const Memory := preload("res://src/pop/memory.gd")

var tempers: Tempers
var me: Body
var rungs: Array = []              # [slot, id]
var filmed: Array = []


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	_start()
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Clock.game_s = 8.0 * Days.DAY + 12.4 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play" and get_tree().current_scene.players != null, 20.0)
	await _pause(1.0)
	play = get_tree().current_scene
	folk = play.residents
	minds = play.minds
	tempers = play.tempers
	tempers.spats = false
	me = play.players.mine()
	play.players.read_input = func() -> Cmd: return cmd
	minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	tempers.rung.connect(func(l: Residents.Life, id: String, _foe: int) -> void: rungs.append([l.one.slot, id]))
	tempers.filmed.connect(func(l: Residents.Life, c: Dictionary) -> void: filmed.append([l.one.slot, c]))
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["ladder", _ladder], ["fists", _fists], ["armed", _armed], ["crime", _crime], ["panic", _panic], ["gossip", _tell], ["spat", _spat]]:
		if parts.is_empty() or parts.has(p[0]):
			_fresh()
			await (p[1] as Callable).call()
	note("used %s; tempers %.3f ms, %.3f at most" % [tempers.used, Cost.avg(&"tempers"), Cost.peak(&"tempers")])
	check(Cost.avg(&"tempers") < 0.25, "it costs next to nothing (%.3f ms)" % Cost.avg(&"tempers"))
	Game.to_menu()
	await get_tree().process_frame
	done("TEMPERS")


func _pause(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, most: float) -> void:
	var t := 0.0
	while not what.call() and t < most:
		await get_tree().process_frame
		t += get_process_delta_time()


func _fresh() -> void:
	for i in range(play.strays.list.size() - 1, -1, -1):
		play.strays._drop(i)
	tempers.rows.clear()
	tempers.films.clear()
	tempers._chosen.clear()
	folk.steady.clear()
	folk._fear.clear()
	for l: Residents.Life in folk.close.values():
		l.nerve = -1.0
	minds._calls.clear()
	rungs.clear()
	filmed.clear()
	lines.clear()
	_clear()
	cmd = Cmd.new()
	play.combat.nurse(1)
	play.combat.nurse(Players.id_of(1))
	me.put(AT)


func _rungs(l: Residents.Life) -> Array:
	return rungs.filter(func(r: Array) -> bool: return r[0] == l.one.slot).map(func(r: Array) -> String: return r[1])


## Called names again and again, to their face.
func _ladder() -> void:
	var far: Dictionary = {}
	for who: Array in [["a coward", {"brave": 0.1, "calm": 0.3}, ""], ["somebody average", {"brave": 0.5, "calm": 0.3}, ""], ["a brave one", {"brave": 0.7, "calm": 0.3}, ""]]:
		_fresh()
		var l := _stage(20, AT + Vector3(0, 0, -1.4), PI, who[1])
		l.one.gun = who[2]
		for n in 5:
			minds.said_to.emit(1, l, "insult")
			await _pause(1.2)
			if l.mode == M.BODY or l.fled:
				break
		await _pause(0.5)
		far[who[0]] = _rungs(l)
		note("%s: %s" % [who[0], _rungs(l)])
	check(not far["a coward"].has("shout") and far["a coward"].has("glare"), "a coward glares and that's it")
	check(far["somebody average"].has("shove") and not far["somebody average"].has("swing"), "somebody average gets as far as a shove")
	check(far["a brave one"].has("swing") and not far["a brave one"].has("weapon"), "a brave one swings")
	var order := ["glare", "shout", "shove", "swing"]
	check(far.values().all(func(a: Array) -> bool:
		var first := order.filter(func(x: String) -> bool: return a.has(x)).map(func(x: String) -> int: return a.find(x))
		return first == range(first.size()).map(func(i: int) -> int: return first[i]) and first == _sorted(first)), "one rung after the other")
	# Walking off, or a kind word, is enough.
	_fresh()
	var a := _stage(21, AT + Vector3(0, 0, -1.4), PI, {"brave": 0.7, "calm": 0.4})
	minds.said_to.emit(1, a, "insult")
	await _pause(0.4)
	var was: float = tempers.rows[a].anger
	minds.said_to.emit(1, a, "greet")
	check(not tempers.rows.has(a) or tempers.rows[a].anger < was - 0.2, "a kind word takes the edge off")
	minds.said_to.emit(1, a, "insult")
	me.put(AT + Vector3(0, 0, 14))
	await _until(func() -> bool: return not tempers.rows.has(a), 9.0)
	check(not tempers.rows.has(a) and a.mode != M.BODY, "and walking away ends it")
	# Walking into people.
	_fresh()
	var b := _stage(22, AT + Vector3(0, 0, -2.4), PI, {"brave": 0.7, "calm": 0.2})
	b.held = 60.0
	cmd.yaw = 0.0
	cmd.move = Vector2(0, 1)
	await _until(func() -> bool: return tempers.rows.has(b), 4.0)
	cmd.move = Vector2.ZERO
	check(tempers.rows.has(b) and int(tempers.used.get("bump", 0)) + int(tempers.used.get("barge", 0)) > 0, "walking into somebody makes them mad")


static func _sorted(a: Array) -> Array:
	var b := a.duplicate()
	b.sort()
	return b


## Whoever is hit and brave enough hits back, until one has had enough.
func _fists() -> void:
	var l := _stage(24, AT + Vector3(0, 0, -1.0), PI, {"brave": 0.75, "calm": 0.4})
	var health := me.health
	play.combat._land(Players.id_of(1), l.one.id, 0, l.at + Vector3.UP * 1.2, 11.0, true, false)
	await _until(func() -> bool: return me.health < health, 10.0)
	check(l.mode == M.BODY and me.health < health, "they hit back (%.0f left)" % me.health)
	check(me.health > 40.0, "a fist isn't a car")
	for n in 5:
		play.combat._land(Players.id_of(1), l.one.id, 2, _place_of(l) + Vector3.UP * 1.0, 12.0, true, false)
	await _until(func() -> bool: return not tempers.rows.has(l), 6.0)
	check(not tempers.rows.has(l), "enough is enough")
	_fresh()
	var c := _stage(25, AT + Vector3(0, 0, -1.0), PI, {"brave": 0.2, "calm": 0.4})
	play.combat._land(Players.id_of(1), c.one.id, 0, c.at + Vector3.UP * 1.2, 11.0, true, false)
	await _pause(1.0)
	check(not tempers.rows.has(c) and c.mode == M.BODY, "a timid one only runs")


func _place_of(l: Residents.Life) -> Vector3:
	return minds._where(l)


## A gun of their own: out when somebody shoots at people, and quiet when that somebody puts theirs away.
func _armed() -> void:
	var l := _stage(26, AT + Vector3(0, 0, -11), PI, {"brave": 0.85, "calm": 0.6, "honest": 0.8})
	l.one.gun = "harbor_9"
	var v := _stage(27, AT + Vector3(4, 0, -6), PI, {"brave": 0.3})
	me.arms.take("harbor_9", 15, 15)
	cmd.slot = me.arms.has("harbor_9")
	await _pause(0.6)
	minds.deed("assault", Players.id_of(1), v.at)
	await _until(func() -> bool: return play.players.strays.has(l.one.id) and play.players.strays[l.one.id].arms.armed(), 5.0)
	var b: Body = play.players.strays.get(l.one.id)
	check(b != null and b.arms.armed(), "somebody with a gun draws it")
	await _pause(1.2)
	check(int(tempers.used.get("shots", 0)) == 0, "a word first")
	cmd.buttons = Cmd.B.AIM
	await _until(func() -> bool: return int(tempers.used.get("shots", 0)) > 0, 7.0)
	check(int(tempers.used.get("shots", 0)) > 0, "and shoots at whoever keeps aiming")
	cmd.buttons = 0
	cmd.slot = 0
	var health := me.health
	await _until(func() -> bool: return not tempers.rows.has(l), 16.0)
	check(not tempers.rows.has(l) and me.health > 0.0, "with the gun put away they let you go (%.0f, %.0f health)" % [health, me.health])


func _crime() -> void:
	var film := _stage(28, AT + Vector3(0, 0, -15), PI, {"brave": 0.4, "calm": 0.8, "social": 0.9})
	var hero := _stage(29, AT + Vector3(-9, 0, -7), PI, {"brave": 0.9, "calm": 0.6, "honest": 0.8, "social": 0.1})
	hero.one.gun = ""
	var v := _stage(30, AT + Vector3(1, 0, -1.5), PI, {"brave": 0.1})
	minds.deed("robbery", Players.id_of(1), v.at)
	await _until(func() -> bool: return film.gesture == Residents.FILM, 5.0)
	check(film.gesture == Residents.FILM, "one holds a phone up")
	check(int(tempers.used.get("chases", 0)) > 0, "one comes after us")
	await _until(func() -> bool: return int(tempers.used.get("tackles", 0)) > 0, 9.0)
	check(int(tempers.used.get("tackles", 0)) > 0 and me.mode in [Body.Mode.DOWN, Body.Mode.RISE], "and brings us down")
	await _until(func() -> bool: return not filmed.is_empty(), 18.0)
	check(not filmed.is_empty() and (filmed[0][1].desc as Dictionary).size() >= 4, "the video shows %s" % (Memory.words(filmed[0][1].desc) if not filmed.is_empty() else "nothing"))
	check(minds._calls.any(func(c: Object) -> bool: return c.l == film), "and they call it in")
	await _wait(0.5)
	for w: Array in play.phone.apps.puddle._later:      # they take a minute or so to type
		w[0] = 0.0
	await _until(func() -> bool: return play.phone.apps.puddle._posts().any(func(p: Array) -> bool: return String(p[3]).begins_with("[video]")), 45.0)
	check(play.phone.apps.puddle._posts().any(func(p: Array) -> bool: return String(p[3]).begins_with("[video]")), "it's on Puddle")


## One shot is heard by a few, and more than those run.
func _panic() -> void:
	var line_: Array = []
	for i in 14:
		line_.append(_stage(40 + i, AT + Vector3(-6.0 + (i % 3) * 1.5, 0, -14 - i * 4.0), PI, {"brave": 0.5, "calm": 0.1}))
	var low := _stage(60, AT + Vector3(3, 0, -8), PI, {"brave": 0.05, "calm": 0.1})
	folk.scare(AT, 24.0)
	var first := line_.filter(func(l: Residents.Life) -> bool: return l.nerve >= 0.0).size()
	await _pause(0.9)
	check(low.gesture == Residents.COWER and low.held > 0.0, "one can't move for fear")
	var who: Dictionary = {}
	await _until(func() -> bool:
		for l: Residents.Life in line_:
			if l.fled or l.scared > 0.0:
				who[l] = true
		return who.size() >= first + 5, 6.0)
	var ran := who.size()
	check(first > 0 and ran >= first + 3 and ran <= 14, "running is catching (%d were scared, %d ran)" % [first, ran])
	await _until(func() -> bool: return low.fled, 9.0)
	check(low.fled, "and then runs too")


## What one saw, a friend knows. Less exactly, and no further than the friend of a friend.
func _tell() -> void:
	var a := folk.lives[70]
	var b := folk.lives[71]
	var c := folk.lives[72]
	var d := folk.lives[73]
	for l: Residents.Life in [a, b, c, d]:
		minds.memory.forget(l.one.slot)
		if l.mode == M.GONE or l.mode == M.BODY:
			l.mode = M.IN
	var says := Minds.worn(Players.id_of(1))
	minds.memory.add(a.one.slot, {"what": "killing", "who": "you", "desc": says.duplicate(), "car": {}, "by_ear": false, "x": 0.0, "z": 0.0, "at": Clock.game_s, "sure": 1.0, "case": 912})
	check(tempers.tell(a, b, true) and tempers.tell(b, c, true) and not tempers.tell(c, d, true), "it goes round, and stops after two")
	var r: Dictionary = minds.memory.of(b.one.slot)[0]
	check(not r.desc.has("face") and r.desc.has("top") and r.who == "" and float(r.sure) < 0.7, "without the face, and not as sure")
	check(not tempers.tell(a, b, true), "nobody is told twice")
	note(minds.talk.saw(b.one.slot, r, Clock.game_s))
	check(not minds.memory.recognizes(b.one.slot, says, Clock.game_s).is_empty(), "who hears it knows the jacket")
	says.top = "polka dot"
	says.erase("face")
	check(minds.memory.recognizes(b.one.slot, says, Clock.game_s).is_empty(), "and not another one")
	for l: Residents.Life in [a, b, c, d]:
		minds.memory.forget(l.one.slot)


## Two of them, and none of our business.
func _spat() -> void:
	var a := _stage(80, AT + Vector3(-1, 0, -9), PI * 0.5, {"brave": 0.75, "calm": 0.1})
	var b := _stage(81, AT + Vector3(0.2, 0, -9), -PI * 0.5, {"brave": 0.75, "calm": 0.1})
	a.one.gun = ""
	b.one.gun = ""
	tempers.spat(a, b)
	for n in 6:
		tempers.provoke(a, b.one.id, "bump")
		tempers.provoke(b, a.one.id, "bump")
		await _pause(1.0)
	await _until(func() -> bool: return play.combat.wounds.has(a.one.id) or play.combat.wounds.has(b.one.id), 10.0)
	check(_rungs(a).has("shout") and _rungs(b).has("shout"), "two strangers shout at each other")
	check(play.combat.wounds.has(a.one.id) or play.combat.wounds.has(b.one.id), "and come to blows")
	await _until(func() -> bool: return tempers.fighting() == 0, 30.0)
	check(tempers.fighting() == 0, "until one has had enough")
