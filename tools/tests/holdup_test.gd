extends "res://tools/tests/test_base.gd"
## The corner store and robbing it (src/crime/holdup.gd): the room can be walked into, clerk and customers stand in it, 100
## seeded holdups go the way the clerks' natures say, then one of each kind for real: gives in, freezes, fights back, and
## nobody there. A guest sees the same and takes the bag. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Minds := preload("res://src/pop/minds.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/holdup.json"
const M := Residents.M

var play: Node
var folk: Residents
var minds: Minds
var holdup: Holdup
var store: Holdup.Store
var me: Body
var cmd := Cmd.new()
var notes: Array = []
var lines: Array = []
var calls: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _start() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	folk = play.residents
	minds = play.minds
	holdup = play.holdup
	store = holdup.stores[0]
	me = play.players.mine()


func _go() -> void:
	_start()
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.stores, Game.state.props, Game.state.doors]:
		d.clear()
	Clock.game_s = (floorf(Clock.game_s / Days.DAY / 7.0) + 1.0) * 7.0 * Days.DAY + Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	check(play_has_store(), "there is a store")
	_find()
	play.dye.luck = 0.0                # every dollar is counted here: jeweler_test.gd has the packs
	play.town.set_busy(0.0)
	holdup.noted.connect(func(what: String, sum: int) -> void: notes.append([what, sum]))
	minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	Events.crime_reported.connect(func(c: Dictionary) -> void: calls.append(c))
	me.put(store.room.spot([2.0, 0.1, 2.5]))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(1.0)
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["room", _room], ["hundred", _hundred], ["gives", _gives], ["freezes", _freezes], ["fights", _fights], ["alone", _alone], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			await (p[1] as Callable).call()
	note("holdup %.3f ms a frame now, %.3f at most" % [Cost.avg(&"holdup"), Cost.peak(&"holdup")])
	Game.to_menu()
	await get_tree().process_frame
	done("HOLDUP")


func play_has_store() -> bool:
	var p := get_tree().current_scene
	return p.holdup != null and p.holdup.stores.size() >= 1


# ------------------------------------------------------------------------------------------------------------------ help
## Puts someone into the store as if their day had brought them there.
func _put(slot: int, act: int, traits: Dictionary) -> Residents.Life:
	while slot != 5 and Residents.guards(folk.lives[slot]):      # not somebody who does that for a living
		slot += 3
	var l := folk.lives[slot]
	folk._vanish(l)
	folk._leave_seat(l)
	folk._work(l, -1)
	minds.hush(l)
	minds.busy.erase(l)
	minds._mood.erase(l)
	var s := Days.Step.new()
	s.act = act
	s.place = store.room.door
	s.at = Clock.game_s
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.plan = [s, l.plan[-1]] as Array[Days.Step]
	l.k = 0
	l.fled = false
	l.scared = 0.0
	l.nerve = -1.0
	l.held = 0.0
	folk._arrive(l)
	s.until = Clock.game_s + 5.0 * Days.DAY
	for t: String in ["social", "calm", "brave", "honest", "greedy", "restless", "thirsty"]:
		l.one.traits[t] = float(traits.get(t, 0.5))
	return l


func _clear() -> void:
	cmd = Cmd.new()
	for c in play.police.cases():
		play.police._end(c, false)
	play.police.amnesty()
	minds._recent.clear()
	minds._calls.clear()
	minds._callers.clear()
	if store.clerk != null:
		holdup._over(store)
	for l: Residents.Life in folk.lives:
		if l.one.work == store.room.door or not l.nook.is_empty() or l.mode == M.BODY and l.at.distance_to(store.room.at) < 60.0:
			var id := l.one.id
			for k in range(play.strays.list.size() - 1, -1, -1):
				if play.strays.list[k].id == id:       # shot by the part before
					play.strays.list[k].lent = false
					play.strays._drop(k)
			folk._vanish(l)
			folk._leave_seat(l)
			folk._work(l, -1)
			l.mode = M.IN
			l.plan = [l.plan[-1]] as Array[Days.Step]
			l.plan[0].until = Clock.game_s + 20.0 * Days.DAY
			l.k = 0
	for id: int in minds.memory.store.keys():
		minds.memory.forget(id)
	store.clerk = null
	store.phase = Holdup.P.QUIET
	Game.state.stores.clear()
	(play.combat.wounds[Players.id_of(1)] as Object).mend()
	if me.mode == Body.Mode.DOWN:
		await _wait(6.0)
	me.put(store.room.spot([-3.6, 0.1, -2.7]))
	me.arms.take("harbor_9", 10, 20)
	cmd.slot = 0
	notes.clear()
	lines.clear()
	calls.clear()
	await _until(func() -> bool: return play.players._stands(me), 15.0)
	await _wait(0.4)


func _aim(on: bool) -> void:
	cmd.slot = me.arms.has("harbor_9") if on else 0
	cmd.buttons = Cmd.B.AIM if on else 0


func _look_at(at: Vector3) -> void:
	var to := at - (me.at() + Vector3.UP * 1.45)
	cmd.yaw = atan2(-to.x, -to.z)
	cmd.aim_yaw = cmd.yaw
	cmd.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	cmd.aim_pitch = cmd.pitch


func _state_of(l: Residents.Life) -> String:
	return "%s after %.1f s (how %d, gone %.1f, aimed %.1f), clerk there %s, they are %s at %s in %s, held %.1f, busy %s, me %s mode %d health %.0f, armed %s aiming %s, said: %s" % [
		Holdup.P.keys()[store.phase], store.t, store.how, store.gone, store.aimed, store.clerk != null, M.keys()[l.mode], store.room.spot([0, 0, 0]) - l.at, l.nook, l.held,
		minds.busy.has(l), me.at() - store.room.at, me.mode, me.health, me.arms.armed(), me.aiming, _said()]


func _said() -> String:
	return " / ".join(lines.map(func(x: Array) -> String: return x[1]))


# ------------------------------------------------------------------------------------------------------------------ parts
func _room() -> void:
	var r := store.room
	check(r.door >= 0 and r.doors.size() == 3, "a front door, one for staff and one out the back (%d)" % r.doors.size())
	var staff: Array = folk.folk.staff.get(r.door, [])
	check(not staff.is_empty(), "%d people work there" % staff.size())
	# In through the door on foot, to the counter, round it and into the back.
	me.put(r.spot([2.0, 0.1, 2.0]))
	await _wait(0.5)
	for q: Array in [[2.0, -1.5], [-2.9, -1.8], [-3.0, -5.9], [-6.5, -8.6], [-6.5, -11.4], [-1.2, -11.6]]:
		var to: Vector3 = r.spot(q)
		var t0 := Clock.tick_count
		while ((to - me.at()) * Vector3(1, 0, 1)).length() > 0.45 and (Clock.tick_count - t0) * Clock.DT < 9.0:
			var d := to - me.at()
			cmd.yaw = atan2(-d.x, -d.z)
			cmd.move = Vector2(0, 1)
			await get_tree().physics_frame
		cmd.move = Vector2.ZERO
		check(((to - me.at()) * Vector3(1, 0, 1)).length() < 0.6, "we get to %s (at %s)" % [q, (Basis(Vector3.UP, -r.yaw) * (me.at() - r.at)).snappedf(0.1)])
	check(r.holds(me.at()) and me.at().y > r.at.y - 0.1, "on its floor")
	cmd.yaw = r.yaw
	await _wait(0.3)
	check(me.prompt().contains("DIAL"), "the safe is locked ('%s')" % me.prompt())
	# Somebody on their way to work ends up behind the counter, on foot.
	await _clear()
	me.put(r.spot([2.0, 0.1, 6.0]))
	var l := _put(int(staff[0]), Days.Act.WORK, {})
	check(l.mode == M.OUT and l.at.distance_to(r.spot(r.row.clerk.at)) < 0.1, "someone stands behind the counter")
	await _wait(0.5)
	check(store.clerk == l, "that's the clerk")
	var was := l.plan[0]
	was.until = Clock.game_s
	var out := Days.Step.new()
	out.act = Days.Act.FRONT
	out.place = r.door
	out.at = Clock.game_s
	out.until = Clock.game_s + 900.0
	var back := Days.Step.new()
	back.act = Days.Act.WORK
	back.place = r.door
	back.at = out.until
	back.until = Clock.game_s + 4.0 * Days.DAY
	l.plan = [was, out, back, l.plan[-1]] as Array[Days.Step]
	var most := 0.0
	var saw_out := false
	var opened := false
	var t1 := Clock.tick_count
	while (Clock.tick_count - t1) * Clock.DT < 75.0:
		var before := l.at
		await get_tree().physics_frame
		most = maxf(most, l.at.distance_to(before))
		saw_out = saw_out or not r.holds(l.at) and l.mode == M.OUT
		opened = opened or absf(play.doors.list[r.doors[0]].angle) > 0.5
		if saw_out and l.mode == M.OUT and r.holds(l.at):
			break
	check(saw_out, "they go out front for a smoke")
	check(r.holds(l.at) and l.mode == M.OUT, "and come back behind the counter")
	check(opened, "the door opens for them")
	check(most < 1.0, "without jumping (%.2f m)" % most)


func _hundred() -> void:
	await _clear()
	var l := _put(5, Days.Act.WORK, {})
	await _wait(0.3)
	store.clerk = l
	var got := [0, 0, 0]
	var want := [0.0, 0.0, 0.0]
	var vary := 0.0
	var brave := [0, 0]
	var meek := [0, 0]
	holdup.dice.seed = 77
	for k in 100:
		var t: Dictionary = folk.folk.all[(k * 7) % folk.folk.all.size()].traits.duplicate()
		if k * 7 % folk.folk.all.size() == 5:
			t = {"brave": 0.5, "calm": 0.5, "greedy": 0.5, "honest": 0.5, "social": 0.5, "restless": 0.5, "thirsty": 0.5}
		l.one.traits = t
		var o := Holdup.odds(t)
		check(absf(float(o[0]) + float(o[1]) + float(o[2]) - 1.0) < 0.001 and o.min() >= 0.0, "") if k == 0 else null
		holdup._start(0, 1)
		got[store.how] += 1
		for j in 3:
			want[j] += float(o[j])
		vary += float(o[2]) * (1.0 - float(o[2]))
		var g: Array = brave if float(t.brave) > 0.7 else meek
		g[0] += 1
		g[1] += int(store.how == Holdup.How.RESIST)
		holdup._over(store)
	note("100 holdups: gave in %d (%.0f expected), froze %d (%.0f), fought %d (%.0f)" % [got[0], want[0], got[1], want[1], got[2], want[2]])
	for j in 3:
		check(absf(got[j] - want[j]) < 3.0 * 4.6 and got[j] > 0, "reaction %d as their natures say" % j)
	check(absf(got[2] - want[2]) < 3.0 * sqrt(vary) + 1.0, "as many fight as should")
	check(brave[0] > 3 and float(brave[1]) / brave[0] > 2.0 * float(meek[1]) / maxi(meek[0], 1), "the brave ones do it more often (%d of %d, %d of %d)" % [brave[1], brave[0], meek[1], meek[0]])


## The usual: hands up, till, bag, call.
func _gives() -> void:
	await _clear()
	var l := _put(5, Days.Act.WORK, {"brave": 0.2, "calm": 0.95, "greedy": 0.3, "honest": 0.7})
	var c := _put(6, Days.Act.SHOP, {"brave": 0.8, "calm": 0.8, "honest": 0.3})
	var d := _put(7, Days.Act.SHOP, {"brave": 0.1, "calm": 0.2, "honest": 0.9})
	c.one.gun = ""                     # some would draw their own instead
	check(c.nook != d.nook and store.room.holds(c.at) and store.room.holds(d.at), "two customers at the shelves")
	await _wait(0.6)
	var sum := holdup.till(0)
	_look_at(l.at + Vector3.UP * 1.2)
	await _wait(0.3)
	check(store.phase == Holdup.P.QUIET, "nothing happens without a gun")
	_aim(true)
	await _until(func() -> bool: return store.phase != Holdup.P.QUIET, 4.0)
	check(store.phase != Holdup.P.QUIET and l.gesture == Residents.HANDS or store.phase == Holdup.P.SHOCK, "a gun, and it is a robbery")
	if store.how != Holdup.How.COMPLY:
		store.how = Holdup.How.COMPLY
	await _until(func() -> bool: return store.phase == Holdup.P.FILL, 4.0)
	if store.phase != Holdup.P.FILL:
		note(_state_of(l))
	await _wait(1.0)
	check(l.gesture == Residents.BAGGING and store.filled > 0.0, "they fill a bag")
	check(c.gesture == Residents.HANDS, "one customer has their hands up (%d, %s, %s)" % [c.gesture, M.keys()[c.mode], c.fled])
	check(d.fled or d.mode == M.WALK or d.gesture == Residents.COWER, "the other one runs, or cowers first")
	_aim(false)
	await _wait(3.2)
	var part := store.filled
	await _wait(0.8)
	check(store.filled == part and store.phase == Holdup.P.FILL, "nobody works without being covered (%.2f)" % part)
	_aim(true)
	await _until(func() -> bool: return store.phase == Holdup.P.BAG, 12.0)
	check(store.phase == Holdup.P.BAG and _sacks().size() == 1, "the bag is on the counter")
	_aim(false)
	await _wait(0.4)
	var had := Wallet.has(1)
	_look_at(store.room.spot(store.room.row.bag))
	await _wait(0.4)
	var says := me.prompt()
	cmd.buttons = Cmd.B.USE
	await _wait(0.15)
	cmd.buttons = 0
	await _until(func() -> bool: return me.holds != 0, 2.0)
	await _wait(0.3)
	check(Wallet.has(1) == had and me.choices().any(func(c: Dictionary) -> bool: return String(c.text).begins_with("POCKET $")), "it is in our hand, money and all")
	cmd.hands = Cmd.H.RELOAD
	await _wait(0.1)
	cmd.hands = 0
	await _until(func() -> bool: return Wallet.has(1) > had, 2.0)
	check(absi(Wallet.has(1) - had - sum) < 12 and notes.has(["paid", Wallet.has(1) - had]), "we take it: $%d of $%d ('%s')" % [Wallet.has(1) - had, sum, says])
	check(_sacks().is_empty() and holdup.till(0) < 5, "and the till is empty")
	check(calls.is_empty(), "nobody has called yet")
	me.put(store.room.spot([20.0, 0.1, 5.0]))
	await _until(func() -> bool: return store.phase == Holdup.P.QUIET, 12.0)
	check(store.phase == Holdup.P.QUIET and l.gesture != Residents.HANDS, "we are gone, the hands come down")
	await _until(func() -> bool: return not calls.is_empty(), 30.0)
	check(not calls.is_empty() and String(calls[0].what) in ["robbery", "threat"], "and somebody calls the police (%s)" % ("" if calls.is_empty() else String(calls[0].what)))
	check(play.police.book.cases.any(func(x: Object) -> bool: return x.what == "robbery" or x.level >= 1), "who open a case")
	note("they said: %s" % _said())


func _freezes() -> void:
	await _clear()
	var l := _put(5, Days.Act.WORK, {"brave": 0.3, "calm": 0.05})
	await _wait(0.4)
	_look_at(l.at + Vector3.UP * 1.2)
	_aim(true)
	await _until(func() -> bool: return store.phase == Holdup.P.SHOCK, 4.0)
	if store.phase != Holdup.P.SHOCK:
		note(_state_of(l))
	store.how = Holdup.How.FREEZE
	await _until(func() -> bool: return store.phase == Holdup.P.FROZEN, 4.0)
	if store.phase != Holdup.P.FROZEN:
		note(_state_of(l))
	await _wait(1.5)
	check(store.phase == Holdup.P.FROZEN and store.long > 8.0 and store.filled == 0.0, "they freeze (for %.0f s)" % store.long)
	minds.speak(l.one.id, "threaten")
	await _until(func() -> bool: return store.phase == Holdup.P.FILL, 2.0)
	check(store.phase == Holdup.P.FILL, "shouting helps")


func _fights() -> void:
	await _clear()
	var l := _put(5, Days.Act.WORK, {"brave": 0.95, "calm": 0.8})
	await _wait(0.4)
	_look_at(l.at + Vector3.UP * 1.2)
	_aim(true)
	await _until(func() -> bool: return store.phase == Holdup.P.SHOCK, 4.0)
	store.how = Holdup.How.RESIST
	var shots := [0]
	var id := l.one.id
	var on_shot := func(who: int, _g: String, _f: Vector3, _r: PackedVector3Array, _m: bool) -> void: shots[0] += int(who == id)
	play.combat.shot.connect(on_shot)
	await _until(func() -> bool: return store.button, 4.0)
	check(store.button and play.police.book.cases.any(func(x: Object) -> bool: return x.what == "robbery"), "they say no, and press the button")
	await _until(func() -> bool: return store.fights, 5.0)
	check(store.fights, "out comes the gun")
	var w: Object = play.combat.wounds[Players.id_of(1)]
	await _until(func() -> bool: return shots[0] >= 3, 9.0)
	check(shots[0] >= 3, "they shoot (%d)" % shots[0])
	check(w.health < 100.0 or shots[0] < 5, "and can hit (%.0f)" % w.health)
	play.combat.shot.disconnect(on_shot)
	w.mend()
	play.combat._land(Players.id_of(1), id, 1, l.at + Vector3.UP * 1.2, 400.0, true, false)
	await _wait(1.0)
	check(store.phase == Holdup.P.QUIET and store.clerk == null, "until they are shot")
	note("they said: %s" % _said())


## Nobody at the counter: help yourself.
func _alone() -> void:
	await _clear()
	me.put(store.room.spot([-6.2, 0.1, -2.7]))
	await _wait(0.4)
	_look_at(store.room.spot(store.room.row.register))
	await _wait(0.4)
	for k in 3:
		if me.prompt().begins_with("TAKE"):        # what the last one dropped there
			cmd.buttons = Cmd.B.USE
			await _wait(0.15)
			cmd.buttons = 0
			await _wait(0.4)
	check(me.prompt() == "EMPTY THE REGISTER", "the register is ours ('%s')" % me.prompt())
	var sum := holdup.till(0)
	var had := Wallet.has(1)
	cmd.buttons = Cmd.B.USE
	await _wait(0.15)
	cmd.buttons = 0
	await _wait(1.0)
	check(Wallet.has(1) == had and store.pry > 0.5, "it takes a moment")
	await _until(func() -> bool: return Wallet.has(1) > had, 5.0)
	check(absi(Wallet.has(1) - had - sum) < 12, "$%d" % (Wallet.has(1) - had))
	await _wait(0.5)
	check(me.prompt() != "EMPTY THE REGISTER", "once")


func _guest_sees() -> void:
	await _clear()
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/holdup_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	var b: Body = play.players.bodies[2]
	b.put(store.room.spot([-3.7, 0.1, -3.6]))
	me.put(store.room.spot([-3.6, 0.1, -2.2]))
	var l := _put(5, Days.Act.WORK, {"brave": 0.2, "calm": 0.95})
	await _wait(5.0)
	_look_at(l.at + Vector3.UP * 1.2)
	_aim(true)
	await _until(func() -> bool: return store.phase == Holdup.P.SHOCK, 4.0)
	store.how = Holdup.How.COMPLY
	var had := Wallet.has(2)
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().physics_frame
	note("host: %s, %d%%, bags %s, the guest at %s holds %d" % [Holdup.P.keys()[store.phase], store.filled * 100.0, _sacks(), b.at(), b.holds])
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(bool(x.hands) and bool(x.bagging), "the guest sees the hands go up and the bag being filled")
	check(int(x.paid) > 0 and Wallet.has(2) == had + int(x.paid), "and takes the bag: $%d" % int(x.paid))
	check(notes.is_empty(), "it is theirs, not ours")


## What bags of the store there are, by what is in them.
func _sacks() -> Array:
	return play.loads.bags._all().filter(func(l: Object) -> bool: return l.rec.by == "store").map(func(l: Object) -> Array: return l.rec.stacks)


func _guest() -> void:
	_start()
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	holdup.noted.connect(func(what: String, sum: int) -> void: notes.append([what, sum]))
	var x := {"hands": false, "bagging": false, "paid": 0}
	var t0 := Time.get_ticks_msec()
	while store.phase != Holdup.P.BAG and Time.get_ticks_msec() - t0 < 60_000:
		await get_tree().physics_frame
		for id: int in Game.people.ids():
			var e := Game.people.extra(id)
			if e.size() == Players.LOOKS and Players.is_city(id):
				x.hands = bool(x.hands) or e[5] == Residents.HANDS
				x.bagging = bool(x.bagging) or e[5] == Residents.BAGGING
	await _wait(0.6)
	_look_at(store.room.spot(store.room.row.bag))
	await _wait(0.4)
	cmd.buttons = Cmd.B.USE
	await _wait(0.15)
	cmd.buttons = 0
	await _wait(1.0)
	cmd.hands = Cmd.H.RELOAD
	await _wait(0.15)
	cmd.hands = 0
	await _until(func() -> bool: return not notes.is_empty(), 4.0)
	x.paid = notes[0][1] if not notes.is_empty() else 0
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(15.0).timeout
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
