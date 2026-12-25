extends "res://tools/tests/test_base.gd"
## The armored truck (src/economy/rounds.gd): it comes to a machine and fills it, the guard warns, shoots or gives up, the back
## opens to a drill, a charge or the guard's keys, a stolen one tells where it is, and a guest sees it. `-- only <part ...>`.

const Baker := preload("res://src/bake/baker.gd")
const Cash := preload("res://src/economy/cash.gd")
const Rounds := preload("res://src/economy/rounds.gd")
const Works := preload("res://src/traffic/works.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Gear := preload("res://src/vehicles/security/gear.gd")
const Book := preload("res://src/police/book.gd")
const Players := preload("res://src/actors/players.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/rounds.json"

var play: Node
var rounds: Rounds
var me: Body
var cmd := Cmd.new()
var a: Cash.Atm                    # the machine all of it happens at
var robbed: Array = []


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	rounds = play.rounds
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
	play.dye.luck = 0.0                # every dollar is counted here: jeweler_test.gd has the packs
	rounds._wait = 1.0e9
	play.town.set_busy(0.0)
	Events.van_robbed.connect(func(car: int, by: int, blown: bool) -> void: robbed.append([car, by, blown]))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 14.0)
	a = _machine()
	check(a != null, "a machine a truck can stop at")
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["round", _round], ["fight", _fight], ["gives", _gives], ["drill", _drills], ["blast", _blast], ["stolen", _stolen], ["guest", _guest_sees]]:
		if parts.is_empty() or parts.has(p[0]):
			note("--- %s" % p[0])
			await _clean()
			robbed.clear()
			await (p[1] as Callable).call()
	note("rounds %.3f ms a frame now, %.3f at most" % [Cost.avg(&"rounds"), Cost.peak(&"rounds")])
	check(Cost.avg(&"rounds") < 0.12, "cheap enough")
	Game.to_menu()
	await get_tree().process_frame
	done("ROUNDS")


# ------------------------------------------------------------------------------------------------------------------- help
func _out() -> Vector3:
	return Vector3(sin(a.yaw), 0, cos(a.yaw))


func _machine() -> Cash.Atm:
	var j := Works.Job.new()
	j.kind = "cash"
	for x: Cash.Atm in play.cash.all:
		j.at = x.at
		var s: Array = play.town.works._stop_at(j)
		if not s.is_empty() and (s[0].at(s[1])[0] as Vector3).distance_to(x.at) < 14.0:
			return x
	return null


func _clean() -> void:
	play.police.amnesty()
	cmd.buttons = 0
	cmd.hands = 0
	cmd.slot = 0
	cmd.move = Vector2.ZERO
	me.arms.let_go()
	me.put(a.at + _out() * 1.4 + _out().cross(Vector3.UP) * 9.0 + Vector3.UP * 0.3)
	for p: Works.Person in play.town.works.people.duplicate():
		play.town.works._end(p, false)
	for s: RefCounted in play.players.strays.keys().map(func(id: int) -> RefCounted: return _stray(id)):
		if s != null:
			play.strays._drop(play.strays.list.find(s))
	for r: Cars.Row in play.cars.rows.values():
		if r.model == "bulwark" and r.trip != null:      # the last one, driving on
			play.town.traffic.remove(r.trip)
		elif r.at.distance_to(a.at) < 60.0 and r.trip == null:
			play.cars.remove(r.id)
	for l: Object in play.loads.all.values():
		if l.goods == "sack":
			play.loads.destroy(l, "test")
	rounds.job = null
	rounds.guard = null
	rounds.work.clear()
	rounds._have.clear()
	rounds._keyed = false
	rounds._trace.clear()
	rounds._book().rest = 0.0
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 14.0)
	await _wait(0.4)


func _stray(id: int) -> RefCounted:
	for s: RefCounted in play.strays.list:
		if s.id == id:
			return s
	return null


## A truck at the curb, shut and full.
func _truck(where: Vector3 = Vector3.INF) -> Cars.Row:
	var at := a.at + _out() * 5.0 + _out().cross(Vector3.UP) * 1.0 if where == Vector3.INF else where
	at.y = a.at.y + 0.1
	var r: Cars.Row = play.cars.add("bulwark", 0, at, a.yaw + PI * 0.5)
	rounds._stock(r)
	await _wait(0.8)
	return r


## And its guard, on their way, without waiting for traffic.
func _with_guard(r: Cars.Row, brave: float) -> bool:
	var j := Works.Job.new()
	j.kind = "cash"
	j.at = a.at
	j.truck = r
	j.state = 2
	j.still = func() -> bool: return true
	j.board = func(_t: Variant) -> void: pass
	rounds._at = a
	r.npc = true
	j.worker = play.town.works.step_out(r, rounds._steps(j), func(back: bool) -> void:
		j.worker = null
		play.town.works.jobs.erase(j)
		rounds._over(back))
	if j.worker == null:
		return false
	j.worker.tough = true
	play.town.works.jobs.append(j)
	rounds.job = j
	await _until(func() -> bool: return rounds.guard != null, 2.0)
	if rounds.guard != null:
		rounds.guard.brave = brave
	return rounds.guard != null


func _look_at(at: Vector3) -> void:
	var to := at - me.barrel()
	cmd.yaw = atan2(-to.x, -to.z)
	cmd.aim_yaw = cmd.yaw
	cmd.aim_pitch = atan2(to.y, Vector2(to.x, to.z).length())
	cmd.pitch = cmd.aim_pitch


func _armed() -> void:
	me.arms.take("harbor_9", 15, 45)
	cmd.slot = me.arms.has("harbor_9")
	await _wait(0.5)


func _behind(r: Cars.Row) -> void:
	me.put(Rounds.rear(r) + Vector3.UP * 0.25)
	_look_at(r.at + Vector3.UP * 0.6)
	await _until(func() -> bool: return play.players._stands(me) and r.vel.length() < 0.3 and me.prompt() != "", 6.0)
	await _wait(0.3)


func _tap() -> void:
	cmd.buttons = Cmd.B.USE
	await _wait(0.12)
	cmd.buttons = 0
	await _wait(0.2)


func _sacks() -> Array:
	return play.loads.all.values().filter(func(l: Object) -> bool: return l.goods == "sack")


func _money(l: Object) -> int:
	return play.loads.bags.count(l.rec.stacks, "cash") + play.loads.bags.count(l.rec.stacks, "marked")


func _case() -> Book.Case:
	for c: Book.Case in play.police.cases():
		if c.what == "armored":
			return c
	return null


# ------------------------------------------------------------------------------------------------------------------ parts
## The real thing, from round the corner.
func _round() -> void:
	a.spent = 6900
	a.filled = Clock.game_s
	check(play.cash.holds(a) == 100, "the machine is nearly empty")
	check(rounds.go(a), "one is sent")
	await _until(func() -> bool: return rounds.job == null or rounds.job.truck != null, 12.0)
	var r: Cars.Row = rounds.job.truck if rounds.job != null else null
	check(r != null and r.model == "bulwark" and r.windows & 96 == 0, "a truck comes, without a siren")
	if r == null:
		return
	await _wait(0.3)
	check(Rounds.sealed(r) and _sacks().size() == 3 and play.loads.bags_in(r.id).size() == 3, "with three sacks behind a locked door")
	await _until(func() -> bool: return rounds.guard != null or rounds.job == null, 100.0)
	check(rounds.guard != null, "it stops, somebody gets out")
	if rounds.guard == null:
		return
	var id := rounds.guard.id
	await _until(func() -> bool: return rounds.guard == null or rounds.guard.carries > 0, 30.0)
	check(rounds.guard != null and rounds.guard.carries == 3800, "they take a bag out of the back")
	var near := 99.0
	var t := Time.get_ticks_msec()
	while rounds.guard != null and rounds.guard.carries > 0 and Time.get_ticks_msec() - t < 40000:
		near = minf(near, rounds.guard.body.at().distance_to(a.at))
		await get_tree().process_frame
	check(near < 1.6 and play.cash.holds(a) == 7000, "and fill the machine up (%.1f m, $%d)" % [near, play.cash.holds(a)])
	await _until(func() -> bool: return rounds.guard == null, 40.0)
	check(not play.players.strays.has(id) and r.trip != null and r.npc and Rounds.sealed(r), "then they drive on, still shut")
	check(play.police.cases().is_empty(), "and nobody calls anybody")


## Somebody brave: a word, then shots. What they carried lies there.
func _fight() -> void:
	var r := await _truck()
	check(await _with_guard(r, 0.95), "a guard at work")
	if rounds.guard == null:
		return
	await _until(func() -> bool: return rounds.guard == null or rounds.guard.carries > 0, 40.0)
	var g := rounds.guard
	me.put(g.body.at() + _out() * 9.0 + Vector3.UP * 0.2)
	await _armed()
	var had: float = me.health
	var was: int = rounds.count.shots
	cmd.buttons = Cmd.B.AIM
	var t := Time.get_ticks_msec()
	while rounds.count.shots == was and Time.get_ticks_msec() - t < 9000:
		_look_at(g.body.at() + Vector3.UP * 1.1)
		await get_tree().process_frame
	check(g.foe == 1 and rounds.count.shots > was, "a gun in their face: they shout, then shoot after %.1f s" % ((Time.get_ticks_msec() - t) * 0.001))
	check(_case() != null, "the police hear of it at once")
	var loose := _sacks().filter(func(l: Object) -> bool: return int(l.rec.car) == 0)
	check(loose.size() == 1 and _money(loose[0]) == 3800, "the bag they had lies in the street")
	await _until(func() -> bool: return me.health < had or play.combat.wounds.has(Players.id_of(1)), 12.0)
	note("health %.0f of %.0f" % [me.health, had])
	play.combat.nurse(Players.id_of(1))
	play.combat._land(Players.id_of(1), g.id, 1, g.body.at() + Vector3.UP * 1.3, 400.0, true, false)
	await _until(func() -> bool: return rounds.keys_at != Vector3.INF, 5.0)
	check(rounds.keys_at != Vector3.INF, "down: their keys can be had")
	cmd.buttons = 0
	cmd.slot = 0
	me.put(rounds.keys_at + _out() * 0.9 + Vector3.UP * 0.2)
	_look_at(rounds.keys_at)
	await _wait(0.8)
	check(me.prompt().contains("KEYS"), "take them: %s" % me.prompt())
	await _tap()
	check(rounds._have.has(1) and rounds._keyed and rounds.keys_at == Vector3.INF, "taken")
	await _behind(r)
	check(me.prompt() == "UNLOCK THE TRUCK", "they fit: %s" % me.prompt())
	await _tap()
	check(rounds.state.has(r.id) and me.prompt().contains("TIME LOCK"), "but there is a time lock: %s" % me.prompt())
	check(play.loads.near(me) == 0, "nothing comes out before that")
	rounds.work[r.id].t = 0.6
	await _wait(1.2)
	check(not Rounds.sealed(r) and robbed == [[r.id, Players.id_of(1), false]], "open %s" % [robbed])
	check(me.prompt().contains("TAKE OUT"), "and the money can be taken: %s" % me.prompt())
	await _tap()
	await _wait(0.3)
	check(me.holds != 0 and play.loads.bags_in(r.id).size() == 2, "one in hand, two to go")
	me.holds = 0
	check(not rounds._book().is_empty() and float(rounds._book().rest) > Clock.game_s, "no round for a day")


## Somebody who isn't paid enough.
func _gives() -> void:
	var r := await _truck()
	check(await _with_guard(r, 0.05), "another guard")
	var g := rounds.guard
	if g == null:
		return
	await _wait(1.5)
	me.put(g.body.at() + _out() * 4.0 + Vector3.UP * 0.2)
	await _armed()
	cmd.buttons = Cmd.B.AIM
	var t := Time.get_ticks_msec()
	while not g.gave and Time.get_ticks_msec() - t < 6000:
		_look_at(g.body.at() + Vector3.UP * 1.1)
		await get_tree().process_frame
	check(g.gave and rounds.count.shots >= 0, "hands up, from close by")
	await _wait(0.5)
	check(_stray(g.id) != null and int(_stray(g.id).pose) == 9 and not g.body.arms.armed(), "and no gun in them")
	check(rounds.keys_at != Vector3.INF and _case() != null, "the keys are ours to take, the button was pressed")
	g.held = 100.0
	await _wait(0.6)
	check(rounds.guard == null or rounds.guard.p.over, "after a while they run")
	check(r.keep and Rounds.sealed(r), "the truck stays, still shut")


func _drills() -> void:
	var r := await _truck()
	await _behind(r)
	check(me.prompt() == "THE BACK IS LOCKED", "with bare hands: %s" % me.prompt())
	me.gear |= Gear.DRILL
	check(me.prompt() == "PUT THE DRILL ON IT", "with a drill: %s" % me.prompt())
	await _tap()
	var w: Rounds.Work = rounds.work.get(r.id)
	check(w != null and w.kind == Rounds.Do.DRILL and me.prompt().begins_with("DRILLING"), "it runs")
	if w == null:
		return
	w.bites = 0.05
	await _wait(0.4)
	check(w.jam and me.prompt() == "FREE THE DRILL", "it sticks: %s" % me.prompt())
	var at := w.t
	await _wait(0.5)
	check(w.t == at, "and stands still")
	await _tap()
	check(not w.jam, "until somebody frees it")
	w.t = 0.97
	await _until(func() -> bool: return not Rounds.sealed(r), 4.0)
	check(not Rounds.sealed(r) and _sacks().size() == 3, "through")
	var sums := _sacks().map(_money)
	check(sums.all(func(s: int) -> bool: return s >= 2580 and s <= 5400), "all of the money is there: %s" % [sums])
	me.gear &= ~Gear.DRILL


func _blast() -> void:
	var r := await _truck()
	var before := 0
	for l: Object in _sacks():
		before += _money(l)
	me.gear |= Gear.CHARGE
	play.theft._state.gear[play.theft.Wallet.key_of(1)] = Gear.CHARGE
	await _behind(r)
	check(me.prompt() == "SET THE CHARGE", "with a charge: %s" % me.prompt())
	await _tap()
	check(rounds.work.has(r.id) and me.gear & Gear.CHARGE == 0, "the fuse burns, and it is gone from our pocket")
	me.put(a.at + _out() * 1.4 + _out().cross(Vector3.UP) * 16.0 + Vector3.UP * 0.3)
	var had: int = play.liquids.used.booms
	await _until(func() -> bool: return not Rounds.sealed(r), 10.0)
	await _wait(0.3)
	var after := 0
	for l: Object in _sacks():
		after += _money(l)
	check(play.liquids.used.booms == had + 1 and robbed.size() == 1 and bool(robbed[0][2]), "bang %d %d %s" % [had, play.liquids.used.booms, robbed])
	check(after > before * 0.3 and after < before * 0.7, "part of the money burned ($%d of $%d)" % [after, before])
	check(int(r.life.seal) == Rounds.Seal.BLOWN, "the doors are off")


## Behind the wheel: it says where it is.
func _stolen() -> void:
	var r := await _truck()
	rounds._taken(r.id, Players.id_of(1), 0)
	check(rounds._trace.has(r.id) and _case() != null, "the truck calls for help itself")
	var c := _case()
	play.cars.put(r, r.at + _out() * 25.0, r.q)
	rounds._trace[r.id][1] = 0.0
	await _wait(0.4)
	check(c != null and c.last.distance_to(r.at) < 3.0, "and tells them where it went")
	r.sec &= ~8
	await _behind(r)
	rounds._open(r, 1, false)
	await _wait(0.3)
	check(not rounds._trace.has(r.id), "until the back is open")


func _guest_sees() -> void:
	var r := await _truck()
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/rounds_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 40.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	me.put(me.at() + _out() * 4.0)
	play.theft._state.gear[play.theft.Wallet.key_of(2)] = Gear.DRILL
	play.theft._welcome(2)
	var b: Body = play.players.bodies[2]
	b.put(Rounds.rear(r) + Vector3.UP * 0.2)
	await _until(func() -> bool: return rounds.work.has(r.id), 40.0)
	check(rounds.work.has(r.id) and rounds.work[r.id].by == 2, "a guest puts their drill on it")
	if rounds.work.has(r.id):
		rounds.work[r.id].bites = 99.0
		rounds.work[r.id].t = 0.85
	await _until(func() -> bool: return FileAccess.file_exists(OUT), 40.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(String(x.first) == "PUT THE DRILL ON IT" and String(x.then).begins_with("DRILLING"), "and sees how far it is")
	check(String(x.last).contains("TAKE OUT") and bool(x.open), "and that it is open")


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	var x := {"first": "", "then": "", "last": "", "open": false}
	rounds.opened.connect(func(_c: int, _b: bool) -> void: x.open = true)
	await _until(func() -> bool: return rounds.near(me) >= Rounds.BACK, 30.0)
	await _wait(1.0)
	x.first = me.prompt()
	await _tap()
	await _until(func() -> bool: return not rounds.state.is_empty(), 5.0)
	await _wait(0.5)
	x.then = me.prompt()
	await _until(func() -> bool: return bool(x.open), 20.0)
	await _wait(0.8)
	x.last = me.prompt()
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await _wait(20.0)
	get_tree().quit()


# ------------------------------------------------------------------------------------------------------------------- waits
func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(f: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0 and not f.call():
		await get_tree().process_frame
