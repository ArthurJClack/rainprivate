extends "res://tools/tests/test_base.gd"
## The residents in the real game notice, remember and answer (src/pop/minds.gd). Then a guest with 150 ms and 2% loss talks
## to one of them and is nobody they know.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Minds := preload("res://src/pop/minds.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/minds.json"
const AT := Vector3(-200, 4.05, 20)            # open quay
const M := Residents.M

var play: Node
var folk: Residents
var minds: Minds
var cmd := Cmd.new()
var lines: Array = []              # [id, text]
var seen: Array = []
var calls: Array = []


func _ready() -> void:
	(_go if OS.get_cmdline_user_args().is_empty() else _guest).call_deferred()


func _start() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")


## One of them, standing where we want them for as long as we want.
func _stage(slot: int, at: Vector3, yaw: float, traits: Dictionary) -> Residents.Life:
	var l := folk.lives[slot]
	folk._vanish(l)
	folk._work(l, -1)
	folk._leave_seat(l)
	minds.hush(l)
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
	l.gaze_t = 0.0
	folk._arrive(l)
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.at = at
	l.yaw = yaw
	l.look = yaw
	for t: String in ["social", "calm", "brave", "honest", "greedy", "restless"]:
		l.one.traits[t] = float(traits.get(t, 0.5))
	folk._rank(l)
	minds._mood.erase(l)
	return l


func _clear(keep: bool = false) -> void:
	for l: Residents.Life in folk.out.values():
		if l.at.distance_to(AT) < 170.0:
			folk._vanish(l)
			l.mode = M.IN
			l.plan = [l.plan[-1]] as Array[Days.Step]
			l.plan[0].until = Clock.game_s + Days.DAY * 20.0
			l.k = 0
	if not keep:
		for slot: int in minds.memory.store.keys():
			minds.memory.forget(slot)
		minds._recent.clear()
		minds._calls.clear()
	lines.clear()
	seen.clear()
	calls.clear()


func _last(id: int) -> String:
	for i in range(lines.size() - 1, -1, -1):
		if lines[i][0] == id:
			return lines[i][1]
	return ""


## One of those lines, in whatever way they put it.
func _is(said: String, what: String) -> bool:
	return (minds.talk._table[what] as Array).any(func(l: String) -> bool: return maxf(l.similarity(said), l.similarity(said.left(l.length()))) > 0.6)    # some add a few words of their own


func _go() -> void:
	_start()
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	Game.state.people.clear()
	Game.state.cash.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 5.0)
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.players.read_input = func() -> Cmd: return cmd
	folk = play.residents
	minds = play.minds
	minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	Events.crime_seen.connect(func(c: Dictionary) -> void: seen.append(c))
	Events.crime_reported.connect(func(c: Dictionary) -> void: calls.append(c))
	var me: Body = play.players.mine()
	me.put(AT)
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(0.5)
	await _talks(me)
	await _dogs(me)
	await _witnesses(me)
	await _gunpoint(me)
	await _hushed(me)
	await _next_day(me)
	note("minds %.3f ms a frame now, %.3f at most" % [Cost.avg(&"minds"), Cost.peak(&"minds")])
	check(Cost.avg(&"minds") < 0.3, "it costs next to nothing")
	await _guest_talks(me)
	Game.to_menu()
	await get_tree().process_frame
	done("MINDS")


func _say(l: Residents.Life, what: String) -> String:
	await _wait(0.7)
	lines.clear()
	minds.speak(l.one.id, what)
	await _wait(0.1)
	return _last(l.one.id)


## Somebody out with the dog: it barks at a gun, and doesn't mind a hand on its back.
func _dogs(me: Body) -> void:
	_clear()
	var l := _stage(3, me.at() + Vector3(0, 0, -2.0), 0.0, {"social": 0.6, "brave": 0.9, "calm": 0.9})
	var home := Days.Step.new()
	home.act = Days.Act.HOME
	home.place = l.one.home
	home.until = Clock.game_s - 1.0
	l.plan = [home, l.plan[0], l.plan[-1]]
	l.k = 1
	var had: Dictionary = l.one.mind
	l.one.mind = had.merged({"pet": "dog", "called": "Biscuit"}, true)
	check(folk.with_dog(l), "out with the dog")
	await _wait(0.8)
	var dogs: Node3D = play.people.dogs
	check(dogs.all.has(l.one.id), "there it is")
	if not dogs.all.has(l.one.id):
		return
	var d: RefCounted = dogs.all[l.one.id]
	d.wild = 0.6
	await _wait(0.8)
	var quiet: int = dogs.barked
	await _wait(1.0)
	check(dogs.barked == quiet, "nothing to bark at")
	var says := await _say(l, "pet")
	check(says.contains("Biscuit"), "they tell us its name (%s)" % says)
	check(dogs.pets(Players.id_of(1)) and minds.memory.about(l.one.slot, minds.who(Players.id_of(1)), Clock.game_s).any(func(r: Dictionary) -> bool: return r.what == "pet"), "and like us for it")
	await _wait(1.5)
	var gap := (d.at as Vector3).distance_to(play.world.from_world(me.at().x, me.at().y, me.at().z))
	check(gap < 1.2, "it comes over (%.1f m)" % gap)
	await _wait(3.0)
	check(not dogs.pets(Players.id_of(1)), "for a while")
	dogs.barked = 0
	for k in 20:                       # somebody runs by
		dogs.folk[77] = [d.at + Vector3(3, 0, 0), 6.0, false]
		await get_tree().process_frame
	await _wait(1.0)
	check(dogs.barked > 0, "a runner is something to bark at (%d times)" % dogs.barked)
	l.one.mind = had


func _talks(me: Body) -> void:
	_clear()
	var l := _stage(3, me.at() + Vector3(0, 0, -2.0), 0.0, {"social": 0.6, "brave": 0.3})
	var hi := await _say(l, "greet")
	check(hi != "" and l.gesture == Residents.TALK, "they say hi (%s)" % hi)
	await _wait(0.6)
	check(absf(angle_difference(l.yaw, PI)) < 0.4, "and turn to us")
	var again := await _say(l, "greet")
	check(_is(again, "again"), "and know us from then on (%s)" % again)
	var way := await _say(l, "way")
	check(way.contains("block") or way.contains("corner") or way.contains("walk"), "they know the way (%s)" % way)
	var chat := await _say(l, "chat")
	check(chat != "", "they chat (%s)" % chat)
	var key := Wallet.key_of(1)
	var was := minds.memory.opinion(3, key, Clock.game_s)
	var huh := await _say(l, "insult")
	check(_is(huh, "insult_hurt") and minds.memory.opinion(3, key, Clock.game_s) < was - 0.2, "an insult hurts (%s)" % huh)
	var tough := _stage(4, me.at() + Vector3(1.6, 0, 0), 0.0, {"brave": 0.9})
	huh = await _say(tough, "insult")
	check(_is(huh, "insult_back"), "not everybody (%s)" % huh)
	var far := _stage(5, me.at() + Vector3(0, 0, -9.0), 0.0, {})
	check(await _say(far, "greet") == "", "nobody hears us from 9 m")
	await _say(l, "threaten")
	await _wait(1.6)
	check(l.scared > 0.0 and l.at.distance_to(me.at()) > 3.0, "a threat makes the first one run")


func _witnesses(me: Body) -> void:
	await _wait(1.0)
	_clear()
	var here := me.at()
	var close := _stage(10, here + Vector3(0, 0, -7.0), PI, {"honest": 1.0, "brave": 0.6})
	var far := _stage(11, here + Vector3(0, 0, 38.0), PI, {"honest": 0.0, "brave": 0.0})     # with their back to us
	var gone := _stage(12, here + Vector3(0, 0, 75.0), PI, {"honest": 0.0})
	minds.deed("break_in", Players.id_of(1), here, 0.0)     # without a sound
	await _wait(0.4)
	check(seen.size() == 1 and seen[0].witness == close.one.id, "only who looks sees a quiet thing (%d)" % seen.size())
	seen.clear()
	play.players.fired.emit(1, _a_shot(), 0.0)
	await _wait(1.6)
	var worn := Minds.worn(Players.id_of(1))
	var by := {}
	for c: Dictionary in seen:
		by[int(c.witness)] = c
	check(by.has(close.one.id) and by.has(far.one.id), "a shot turns heads (%d saw or heard it)" % seen.size())
	if by.has(close.one.id) and by.has(far.one.id):
		check(by[close.one.id].desc.get("face") == worn.face and by[close.one.id].who == Wallet.key_of(1), "the close one knows the face")
		check(by[far.one.id].desc.get("top") == worn.top and not (by[far.one.id].desc as Dictionary).has("face"), "the far one the jacket (%s)" % Minds.Memory.words(by[far.one.id].desc))
	check(not by.has(gone.one.id) or bool(by[gone.one.id].by_ear) or not (by[gone.one.id].desc as Dictionary).has("hair"), "from 75 m next to nothing")
	check(close.scared > 0.0 and far.scared > 0.0, "and they run")
	await _until(func() -> bool: return not calls.is_empty(), 45.0)
	check(not calls.is_empty() and calls[0].witness == close.one.id and calls[0].desc.top == worn.top, "once safe, the honest one calls it in")


func _a_shot() -> Object:
	var s: Object = play.Arms.Shot.new()
	s.gun = "harbor_9"
	s.cone = 0.5
	return s


func _gunpoint(me: Body) -> void:
	await _wait(1.0)
	_clear()
	var here := me.at()
	me.arms.take("harbor_9", 10, 20)
	cmd.slot = 2 if String((me.arms.carried[2] as Dictionary).get("gun", "")) == "harbor_9" else 1
	for i in play.Arms.SLOTS:
		if String((me.arms.carried[i] as Dictionary).get("gun", "")) == "harbor_9":
			cmd.slot = i
	await _wait(1.0)
	var l := _stage(20, here + Vector3(0, 0, -6.0), PI, {"brave": 0.4, "honest": 1.0})
	var brave := _stage(21, here + Vector3(6.0, 0, 0.0), PI * 0.5, {"brave": 1.0, "honest": 0.0})
	cmd.yaw = 0.0
	cmd.aim_yaw = 0.0
	cmd.buttons = Cmd.B.AIM
	await _until(func() -> bool: return l.gesture == Residents.HANDS, 3.0)
	check(l.gesture == Residents.HANDS and _is(_last(l.one.id), "hands"), "at gunpoint the hands go up (%s)" % _last(l.one.id))
	var stood := l.at
	await _wait(2.0)
	check(l.gesture == Residents.HANDS and l.at.distance_to(stood) < 0.3, "and stay up")
	cmd.yaw = -PI * 0.5
	cmd.aim_yaw = cmd.yaw
	await _wait(2.2)
	check(l.gesture != Residents.HANDS and l.scared > 0.0, "until it points somewhere else, then they run")
	check(brave.scared <= 0.0 and brave.gesture == 0 and _is(_last(brave.one.id), "hands_brave"), "the brave one doesn't care (%s)" % _last(brave.one.id))
	check(seen.any(func(c: Dictionary) -> bool: return c.what == "threat" and c.witness == brave.one.id), "but saw it")
	cmd.buttons = 0
	cmd.slot = 0
	cmd.yaw = 0.0
	cmd.aim_yaw = 0.0
	await _wait(0.6)


## A witness on the phone can be stopped, with a gun or with money.
func _hushed(me: Body) -> void:
	_clear()
	var here := me.at()
	var l := _stage(30, here + Vector3(0, 0, -2.5), PI, {"brave": 0.6, "honest": 0.55, "greedy": 1.0})
	minds.deed("carjacking", Players.id_of(1), here)
	await _until(func() -> bool: return minds.calling(l), 12.0)
	check(minds.calling(l) and l.gesture == Residents.PHONE, "a carjacking gets phoned in (%s)" % _last(l.one.id))
	var had := Wallet.has(1)
	var t := await _say(l, "bribe")
	check(_is(t, "bribe_take") and Wallet.has(1) < had and minds.money == Wallet.has(1), "money makes them hang up (%s, $%d)" % [t, had - Wallet.has(1)])
	await _wait(9.0)
	check(calls.is_empty() and minds.memory.about(30, Wallet.key_of(1), Clock.game_s).all(func(r: Dictionary) -> bool: return r.what != "carjacking"), "and forget all about it")
	var good := _stage(31, here + Vector3(0, 0, -2.5), PI, {"brave": 0.6, "honest": 1.0, "greedy": 0.0})
	minds._recent.clear()
	minds.deed("carjacking", Players.id_of(1), here)
	await _wait(1.0)
	t = await _say(good, "bribe")
	check(_is(t, "bribe_no"), "not the honest ones (%s)" % t)
	minds.hush(good)


func _next_day(me: Body) -> void:
	_clear(true)
	Clock.game_s += Days.DAY
	var good := _stage(31, me.at() + Vector3(0, 0, -7.0), PI, {"brave": 0.4, "honest": 1.0})
	await _until(func() -> bool: return good.scared > 0.0, 4.0)
	check(good.scared > 0.0 and _is(_last(good.one.id), "know_you"), "they know us the next day (%s)" % _last(good.one.id))
	var other := _stage(32, me.at() + Vector3(0, 0, -2.4), PI, {"social": 0.9, "brave": 0.9, "calm": 0.9})
	minds.memory.add(32, {"what": "killing", "who": "", "desc": {"top": "olive", "build": "heavyset"}, "car": {}, "by_ear": false, "x": 0.0, "z": 0.0, "at": Clock.game_s - 9000.0, "sure": 0.7})
	var t := await _say(other, "chat")
	check(t.contains("something olive"), "and gossip about others (%s)" % t)


func _guest_talks(me: Body) -> void:
	_clear(true)
	var l := _stage(31, me.at() + Vector3(4.0, 0, -2.0), PI, {"brave": 0.4, "honest": 1.0, "social": 0.6})
	me.put(me.at() + Vector3(0, 0, 60))        # they'd run from us
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/minds_test.tscn", "--", "guest"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if play.players.bodies.has(2):
		(play.players.bodies[2] as Body).put(l.at + Vector3(0, 0.1, 2.2))
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 45_000:
		await get_tree().physics_frame
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(String(x.hello) != "" and not String(x.hello) in minds.talk._table.know_you and l.scared <= 0.0, "a guest is a stranger to them (%s)" % x.hello)
	check(int(x.gesture) == Residents.TALK, "and sees them talk")
	check(int(x.money) == Wallet.has(2) and int(x.money) == Wallet.START - 20, "and pays with their own money ($%d left)" % int(x.money))


func _guest() -> void:
	_start()
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 15.0)
	play = get_tree().current_scene
	minds = play.minds
	minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	play.players.read_input = func() -> Cmd: return cmd
	var me: Body = play.players.mine()
	await _until(func() -> bool: return me.at().distance_to(AT) < 30.0 and play.players._stands(me) and Net.clock.synced, 25.0)
	await _wait(1.5)
	var best := 0
	var least := 9.0
	for id: int in Game.people.ids():
		if Players.is_city(id):
			var p := Game.people.position(id, play.players.view_tick())
			var d := me.at().distance_to(Vector3(p[0], p[1], p[2]))
			if d < least:
				least = d
				best = id
	minds.speak(best, "greet")
	await _wait(1.0)
	var out := {"near": least, "hello": _last(best), "gesture": Game.people.extra(best)[5] & 15 if best != 0 else -1, "money": 0}
	minds.speak(best, "bribe")
	await _wait(1.0)
	out.money = minds.money
	out.bribe = _last(best)
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(30.0).timeout
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
