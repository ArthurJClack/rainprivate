extends "res://tools/tests/test_base.gd"
## The first whole run (src/smuggling/): take a job on the pier, carry the cases to a car, drive them to the buyer, get
## paid. Then with a traffic stop: a clean car gets a ticket, a full one is searched, and one that drives off is chased.
## Then a guest who does the carrying. `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Police := preload("res://src/police/police.gd")
const Stops := preload("res://src/police/stops.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Pilot := preload("res://src/vehicles/pilot.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const OUT := "user://tests/smuggle.json"
const PIER := Vector3(-238.0, 3.76, 284.5)     # where our car waits, nose to the street
const S := Police.S

var play: Node
var loads: Loads
var runs: Runs
var police: Police
var me: Body
var cmd := Cmd.new()
var notes: Array = []
var lines: Array = []
var seized := 0


func _ready() -> void:
	(_guest if OS.get_cmdline_user_args().has("joins") else _go).call_deferred()


func _start() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tests")


func _find() -> void:
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	loads = play.loads
	runs = play.runs
	police = play.police
	me = play.players.mine()


func _go() -> void:
	_start()
	DirAccess.remove_absolute(OUT)
	if not Baker.up_to_date("waterfront"):
		check(Baker.new().run("waterfront") == OK, "the waterfront bakes")
	Game.to_play("waterfront")
	for d: Dictionary in [Game.state.people, Game.state.cash, Game.state.police, Game.state.smuggling]:
		d.clear()
	for id: int in Game.state.entities.of_kind(Ids.Kind.LOAD):
		Game.state.entities.remove(id)
	Clock.game_s = (floorf(Clock.game_s / Days.DAY) + 1.0) * Days.DAY + 12.0 * Days.H
	await _until(func() -> bool: return _scene() == "Play", 8.0)
	_find()
	play.town.set_busy(0.0)
	runs.noted.connect(func(what: String, sum: int) -> void: notes.append([what, sum]))
	police.noted.connect(func(what: String, sum: int) -> void: notes.append([what, sum]))
	play.minds.said.connect(func(id: int, text: String, _s: float) -> void: lines.append([id, text]))
	Events.load_seized.connect(func(_l: int, _by: int) -> void: seized += 1)
	me.put(PIER + Vector3(-3, 0.2, 5))
	await _until(func() -> bool: return Streamer.running() and play.players._stands(me), 25.0)
	await _wait(0.5)
	_goods()
	var parts := OS.get_cmdline_user_args().slice(1)
	for p: Array in [["run", _run], ["ticket", _ticket], ["found", _found], ["flee", _flee], ["guest", _guest_carries]]:
		if parts.is_empty() or parts.has(p[0]):
			await (p[1] as Callable).call()
	note("smuggling %.3f ms a frame now, %.3f at most" % [Cost.avg(&"smuggling"), Cost.peak(&"smuggling")])
	Game.to_menu()
	await get_tree().process_frame
	done("SMUGGLE_V0")


# ------------------------------------------------------------------------------------------------------------------ help
func _goods() -> void:
	for g: String in Runs.table.pickup.goods + Runs.table.suppliers.dell.goods:
		var n := loads.all.values().filter(func(l: Loads.Load) -> bool: return l.goods == g and bool(l.rec.stock)).size()
		check(n == int(Loads.rows[g].stock), "%s stand on their pier (%d)" % [g, n])
	var r := {"role": true, "taker": Wallet.key_of(1)}
	check(Runs.share(301, [1], r) == {1: 301}, "alone we get all of it")
	r.role = false
	var even := Runs.share(301, [1, 2], r)
	check(int(even[1]) + int(even[2]) == 301 and absi(int(even[1]) - int(even[2])) == 1, "even is even, to the dollar")


func _walk(to: Vector3, near := 0.35, s := 14.0) -> bool:
	var t0 := Clock.tick_count
	while (Clock.tick_count - t0) * Clock.DT < s:
		var d := (to - me.at()) * Vector3(1, 0, 1)
		if d.length() < near:
			break
		cmd.yaw = atan2(-d.x, -d.z)
		cmd.aim_yaw = cmd.yaw
		cmd.move = Vector2(0, 1)
		await get_tree().physics_frame
	cmd.move = Vector2.ZERO
	return ((to - me.at()) * Vector3(1, 0, 1)).length() < near + 0.3


func _face(to: Vector3) -> void:
	var d := to - me.at()
	cmd.yaw = atan2(-d.x, -d.z)
	cmd.aim_yaw = cmd.yaw
	await _wait(0.25)


func _press(b: int) -> void:
	cmd.buttons = b
	await _wait(0.15)
	cmd.buttons = 0
	await _wait(0.35)


func _car(model: String, at: Vector3 = PIER, yaw: float = -PI * 0.5) -> Cars.Row:
	for id: int in play.cars.rows.keys():
		if (play.cars.rows[id] as Cars.Row).at.distance_to(at) < 7.0:
			play.cars.remove(id)
	var r: Cars.Row = play.cars.add(model, 1, at, yaw)
	await _until(func() -> bool: return r.car != null, 5.0)
	return r


func _sit(r: Cars.Row) -> void:
	me.put(r.xf() * Vector3(-1.45, 0.1, 0.0))
	await _wait(0.4)
	for k in 3:                        # a first press can come too early
		if me.mode == Body.Mode.RIDE:
			break
		await _press(Cmd.B.ENTER)
		await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 5.0)
	check(me.mode == Body.Mode.RIDE and me.spot == 0, "we sit at the wheel")


## Every stretch of road there: [[x, z], ...].
func _drive(r: Cars.Row, way: Array, top: float, s: float, stop: Callable = Callable()) -> bool:
	var p := Pilot.new()
	p.world = play.world
	p.top = top
	p.points.append(r.at)
	for q: Array in way:
		p.points.append(Vector3(q[0], 0, q[1]))
	p.at = 1
	play.cars.read_drive = func(c: Object) -> Dictionary:
		if stop.is_valid() and bool(stop.call()):
			return {"steer": 0.0, "throttle": 0.0, "brake": 0.7, "handbrake": 0.0, "clutch": 1.0, "keys": false}
		p.drive(c, 1.0 / 60.0)
		return {"steer": c.steer_input, "throttle": c.throttle_input, "brake": c.brake_input, "handbrake": 0.0, "clutch": 0.0, "keys": false}
	await _until(func() -> bool: return (p.done or stop.is_valid() and bool(stop.call())) and r.vel.length() < 0.3 or me.mode != Body.Mode.RIDE, s)
	return p.done


## Take the job, whatever the skipper would have offered.
func _job(goods: String, n: int, pay: int, drop: int = 0) -> void:
	await _until(func() -> bool: return runs.skipper() != null and runs.skipper().body != null, 5.0)
	runs._state["offers"] = [[goods, n, pay, drop]]
	await _walk(runs.skipper().body.at() + Vector3(1.4, 0, 0), 0.4)
	await _until(func() -> bool: return runs.offers.size() == 1, 2.0)
	check(runs.options(Runs.id_of(0)).size() == 1, "the skipper has a job for us")
	runs.ask(Runs.id_of(0), 0)
	await _until(func() -> bool: return not runs.job.is_empty(), 2.0)
	check(not runs.job.is_empty() and int(runs.job.left) == n, "and we have it (%s)" % JSON.stringify(runs.job))


## One of the job's cases that isn't in a car, into that one, by hand.
func _load(r: Cars.Row) -> bool:
	var back := r.xf() * Loads.behind(r.model)
	var list: Array = loads.all.values().filter(func(l: Loads.Load) -> bool: return int(l.rec.car) == 0 and int(l.rec.run) != 0)
	list.sort_custom(func(a: Loads.Load, b: Loads.Load) -> bool: return loads.place(a).y > loads.place(b).y + 0.1 or absf(loads.place(a).y - loads.place(b).y) < 0.1 and loads.place(a).distance_to(back) < loads.place(b).distance_to(back))
	if list.is_empty():
		return false
	var l: Loads.Load = list[0]
	var at := loads.place(l)
	await _walk(at + Vector3(0, 0, -0.85), 0.2)
	await _face(at)
	await _press(Cmd.B.USE)
	if me.holds == 0:
		note("couldn't pick up at %s from %s: %s" % [at, me.at(), me.prompt()])
		return false
	return await _stow(r, l)


func _stow(r: Cars.Row, l: Loads.Load) -> bool:
	await _walk(r.xf() * (Loads.behind(r.model) + Vector3(0, 0, 0.3)), 0.25)
	await _face(r.at)
	if not me.prompt().begins_with("PUT IN"):
		note("at the trunk: '%s', %s from %s" % [me.prompt(), me.at(), r.xf() * Loads.behind(r.model)])
	await _press(Cmd.B.USE)
	return int(l.rec.car) == r.id


func _clear() -> void:
	cmd = Cmd.new()
	play.cars.read_drive = play.drive.read
	for r: Dictionary in runs.runs.duplicate():
		runs._drop(r, "over")
	for c in police.cases():
		police._end(c, false)
	police.amnesty()
	police.stops._rest.clear()
	for u in police.units:
		if u.row == null or u.state == S.BEAT:
			continue
		for o in u.crew:
			police._take_away(o)
		var id := u.id as int
		police._lose(u)
		play.town.wrecks.erase(play.cars.rows.get(id))
		play.cars.remove(id)
	if me.mode == Body.Mode.RIDE:
		me._step_down()
	(play.combat.wounds[Players.id_of(1)] as Object).mend()
	notes.clear()
	lines.clear()
	seized = 0


# ------------------------------------------------------------------------------------------------------------------ parts
## The whole thing with nobody in the way.
func _run() -> void:
	_clear()
	me.put(PIER + Vector3(-3, 0.2, 4))
	var r := await _car("marquess")
	await _wait(1.0)
	var empty: float = r.car.mass
	await _job("smokes", 4, 280)
	check(loads.all.values().filter(func(l: Loads.Load) -> bool: return int(l.rec.run) == int(runs.runs[0].id)).size() == 4, "four of the cases are ours to take")
	for i in 4:
		check(await _load(r), "case %d goes in the trunk" % (i + 1))
	check(loads.aboard(r.id).size() == 4 and loads.manifest.get(r.id, []).size() == 4, "four in the trunk")
	await _until(func() -> bool: return r.windows & Cars.BOOT == 0, 4.0)
	check(r.windows & Cars.BOOT == 0, "the lid comes down again")
	await _until(func() -> bool: return int(runs.job.get("aboard", 0)) == 4, 2.0)
	check(int(runs.job.get("aboard", 0)) == 4, "our job says so")
	await _until(func() -> bool: return int(runs.runs[0].van) != 0, 10.0)
	check(int(runs.runs[0].van) != 0, "the buyer's van is on its way to %s" % [Vector3(runs.job.x, runs.job.y, runs.job.z).round()])
	await _sit(r)
	await _wait(1.5)
	check(r.car.mass > empty + 20.0, "the car is heavier (%.0f -> %.0f kg)" % [empty, r.car.mass])
	var van: Cars.Row = play.cars.rows[int(runs.runs[0].van)]
	for id: int in play.cars.rows.keys():      # what earlier runs of the tests left standing on the way
		var o: Cars.Row = play.cars.rows[id]
		var hill := o.at.x > -74.0 and o.at.x < -60.0 and o.at.z < 0.0 and o.at.z > van.at.z - 5.0
		var front := o.at.x > -211.5 and o.at.x < -202.0 and o.at.z > 0.0 and o.at.z < 290.0
		if o != van and o != r and o.trip == null and (hill or front):
			play.cars.remove(id)
	var stop_z := van.at.z + 17.0
	var there := await _drive(r, [[-226, 284.5], [-214, 282], [-207, 270], [-207, 20], [-204, 8], [-196, 3], [-84, 3], [-73, 0], [-67, -8], [-67, stop_z + 20], [-67, stop_z]], 14.0, 110.0)
	note("we are at %s, the van at %s" % [r.at.round(), van.at.round()])
	if not there:
		for o: Cars.Row in play.cars.rows.values():
			if o != r and o.at.distance_to(r.at) < 14.0:
				note("in the way? a %s at %s, trip %s, npc %s, speed %.1f" % [o.model, o.at.round(), o.trip != null, o.npc, o.vel.length()])
	check(there and r.at.distance_to(van.at) < 25.0, "we get there")
	check(loads.aboard(r.id).size() == 4, "with four cases (worst %.2f)" % loads.aboard(r.id).map(func(l: Loads.Load) -> float: return Loads.quality(l)).min())
	await _press(Cmd.B.ENTER)
	await _until(func() -> bool: return me.mode == Body.Mode.GROUND, 5.0)
	var had := Wallet.has(1)
	var c: Object = runs.contacts.get(Runs.id_of(int(runs.runs[0].id)))
	await _until(func() -> bool: return c != null and c.body != null, 5.0)
	check(c != null and c.body != null, "the buyer stands by the van")
	for i in 4:
		me.put(r.xf() * (Loads.behind(r.model) + Vector3(0, 0.1, 0.25)))
		await _wait(0.4)
		await _face(r.at)
		await _press(Cmd.B.USE)
		check(me.holds != 0, "case %d comes out ('%s')" % [i + 1, me.prompt()])
		if me.holds == 0:
			break
		var l: Loads.Load = loads.held(1)
		me.put(van.xf() * (Loads.behind(van.model) + Vector3(0, 0.1, 0.25)))
		await _wait(0.4)
		await _face(van.at)
		await _press(Cmd.B.USE)
		check(me.holds == 0 and (int(l.rec.car) == van.id), "and into the van")
	await _wait(1.0)
	check(Wallet.has(1) - had > 220 and Wallet.has(1) - had <= 280, "paid $%d" % (Wallet.has(1) - had))
	check(runs.job.is_empty() and notes.any(func(x: Array) -> bool: return x[0] == "paid"), "and that's the job done")
	me.put(van.xf() * Vector3(9, 0.2, 14))
	await _until(func() -> bool: return c.body == null and van.npc or not play.cars.rows.has(van.id), 25.0)
	check(c.body == null, "the buyer gets in and leaves")
	note("they said: %s" % " / ".join(lines.map(func(x: Array) -> String: return x[1])))


## A patrol car 25 m behind us on 1st Avenue.
func _behind(r: Cars.Row) -> Object:
	var u: Object = police.units[0]
	for o in u.crew:
		police._take_away(o)
	var old: int = u.id
	police._lose(u)
	play.cars.remove(old)
	var p: Cars.Row = play.cars.add("patrol", 0, r.at + Basis(r.q) * Vector3(0, 0.1, 24), Basis(r.q).get_euler().y)
	p.npc = true
	police._man(u, p)
	await _until(func() -> bool: return p.car != null, 4.0)
	return u


func _on_first(model: String) -> Cars.Row:
	me.put(Vector3(-62, 5.2, 80))
	await _until(func() -> bool: return play.players._stands(me), 20.0)
	for id: int in play.cars.rows.keys():
		var o: Cars.Row = play.cars.rows[id]
		if absf(o.at.x + 67.0) < 2.2 and absf(o.at.z) < 140.0:
			play.cars.remove(id)
	var r := await _car(model, Vector3(-67, 5.05, 90), 0.0)
	await _sit(r)
	return r


func _pull(r: Cars.Row, why: String) -> Object:
	var u := await _behind(r)
	police.stops.begin(u, 1, r, why)
	await _drive(r, [[-67, 60], [-67, -100]], 11.0, 45.0, func() -> bool: return police.me != null and notes.any(func(x: Array) -> bool: return x[0] == "pull") and Clock.tick_count > 0)
	return u


## Says that at the window, if it is one of the things to say just now.
func _answer(what: String) -> void:
	if not police.window.is_empty() and (police.window[0] as Array).has(what):
		Net.calls.send(&"window_say", what)


## Stopped with nothing in the car.
func _ticket() -> void:
	_clear()
	var r := await _on_first("plover")
	Wallet.change(1, 100, &"test")
	var had := Wallet.has(1)
	(police.agency.stops as Dictionary)["search"] = 0.0
	var u := await _behind(r)
	# Fast enough that they see it for themselves.
	var way := [[-67, 60], [-67, -40], [-67, -300]]
	_drive(r, way, 26.0, 70.0, func() -> bool: return notes.any(func(x: Array) -> bool: return x[0] == "pull"))
	r.car.linear_velocity = Vector3(0, 0, -24)
	u.row.car.linear_velocity = Vector3(0, 0, -20)
	await _until(func() -> bool: return notes.has(["pull", 0]), 12.0)
	check(notes.has(["pull", 0]), "too fast in front of them: pull over (%.0f m/s)" % r.vel.length())
	if u.stop == null:
		police.stops.begin(u, 1, r, "speeding")
	await _until(func() -> bool: return u.stop != null and u.stop.phase == Stops.Phase.ASK, 50.0)
	check(u.stop != null and u.stop.phase == Stops.Phase.ASK, "someone comes to the window (%s)" % ["" if u.stop == null else Stops.Phase.keys()[u.stop.phase]])
	police.stops.mood = 0.0
	await _until(func() -> bool:
		if u.stop != null and u.stop.win != null:
			u.stop.win.mood = 0.0             # manners would get one off now and then
		_answer("papers")
		return u.stop == null, 15.0)
	police.stops.mood = -1.0
	check(Wallet.has(1) == had - 45, "a ticket, $%d" % (had - Wallet.has(1)))
	check(police.heat_of(1) == 0, "and nothing more")
	await _until(func() -> bool: return u.state == S.BEAT, 25.0)
	check(u.state == S.BEAT, "they get back in and carry on (%s)" % S.keys()[u.state])
	note("they said: %s" % " / ".join(lines.map(func(x: Array) -> String: return x[1])))
	(police.agency.stops as Dictionary)["search"] = 0.08


func _fill(r: Cars.Row, goods: String, n: int) -> void:
	for i in n:
		var l := loads.make(goods, r.at + Vector3(4, 0.5, 0), 0.0)
		if l != null:
			loads.put_in(l, r.id)


## Stopped with a trunk full of clams.
func _found() -> void:
	_clear()
	var r := await _on_first("plover")
	_fill(r, "geoduck", 3)
	check(loads.aboard(r.id).size() == 3 and police.stops.notices(r) > 0.75, "three coolers can be smelled (%.2f)" % police.stops.notices(r))
	(police.agency.stops as Dictionary)["search"] = 1.0
	var u := await _pull(r, "speeding")
	var lid := [false]
	await _until(func() -> bool:
		_answer("papers")
		_answer("let")
		lid[0] = lid[0] or r.windows & Cars.BOOT != 0
		return seized > 0, 60.0)
	(police.agency.stops as Dictionary)["search"] = 0.08
	check(lid[0], "they open the trunk")
	check(seized == 3 and loads.aboard(r.id).is_empty(), "and take what is in there (%d)" % seized)
	await _until(func() -> bool: return police.heat_of(1) >= 1, 2.0)
	check(police.heat_of(1) >= 1, "we are wanted (%d)" % police.heat_of(1))
	check(u.crew.any(func(o: Object) -> bool: return o.body != null), "with them standing right there")
	await _until(func() -> bool: return notes.any(func(x: Array) -> bool: return x[0] == "arrested"), 40.0)
	check(notes.any(func(x: Array) -> bool: return x[0] == "arrested"), "we sit still: arrested")
	note("they said: %s" % " / ".join(lines.map(func(x: Array) -> String: return x[1])))
	await _until(func() -> bool: return notes.any(func(x: Array) -> bool: return x[0] == "out"), 12.0)
	await _wait(2.0)


## Stopped, and we would rather not.
func _flee() -> void:
	_clear()
	var r := await _on_first("marquess")
	_fill(r, "smokes", 2)
	var u := await _behind(r)
	police.stops.begin(u, 1, r, "lights")
	_drive(r, [[-67, 60], [-67, -118], [-60, -138], [30, -138], [48, -130], [48, 110], [40, 138], [-50, 138]], 17.0, 60.0)
	await _until(func() -> bool: return u.stop == null, 25.0)
	check(notes.has(["ran", 0]), "we don't stop, and they notice")
	await _until(func() -> bool: return police.heat_of(1) >= 1, 2.0)
	check(police.heat_of(1) >= 1, "that's a case of its own (heat %d)" % police.heat_of(1))
	await _until(func() -> bool: return u.state == S.CHASE, 5.0)
	check(u.state == S.CHASE, "and they come after us")
	check(loads.aboard(r.id).size() == 2, "with the goods still ours")
	await _wait(3.0)


## The host drives nothing here: a guest takes the case, carries it to a car, and both see the same.
func _guest_carries() -> void:
	_clear()
	me.put(PIER + Vector3(3, 0.2, 9))
	var r := await _car("marquess")
	await _wait(1.0)
	runs._restock(true)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/smuggle_v0_test.tscn", "--", "joins"])
	await _until(func() -> bool: return play.players.bodies.has(2), 25.0)
	if not play.players.bodies.has(2):
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	(play.players.bodies[2] as Body).put(PIER + Vector3(-5, 0.2, 2.5))
	runs._state["offers"] = [["smokes", 2, 140, 0]]
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(OUT) and Time.get_ticks_msec() - t0 < 100_000:
		await get_tree().physics_frame
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	var aboard := loads.aboard(r.id).size()
	OS.kill(pid)
	if not x is Dictionary:
		check(false, "the guest reports back")
		return
	note("guest: %s" % JSON.stringify(x))
	check(int(x.offers) == 1 and bool(x.job), "the guest is offered the job and takes it")
	check(int(x.put) == 2 and int(x.manifest) == 2, "carries two cases over, and sees them in the trunk")
	check(aboard == 2, "the host has them there too (%d)" % aboard)
	check(int(x.aboard) == 2, "and the guest's job says so")
	check(runs.job.is_empty(), "the host's own list is empty: it isn't their job")


func _guest() -> void:
	_start()
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _scene() == "Play", 45.0)
	_find()
	var x := {"offers": 0, "job": false, "put": 0, "manifest": 0, "aboard": 0}
	await _until(func() -> bool: return me.at().distance_to(PIER) < 8.0 and play.players._stands(me) and Game.people.has(Runs.id_of(0)) and runs.offers.size() == 1, 40.0)
	await _wait(1.5)
	x.offers = runs.offers.size()
	runs.ask(Runs.id_of(0), 0)
	await _until(func() -> bool: return not runs.job.is_empty(), 4.0)
	x.job = not runs.job.is_empty()
	var r: Cars.Row = null
	for o: Cars.Row in play.cars.rows.values():
		if o.at.distance_to(PIER) < 3.0:
			r = o
	var from: int = loads.props.spares + Loads.rows.keys().find("smokes") * Loads.EACH
	for k in 2:
		var best := Vector3.INF            # the nearest case on top
		for i in range(from, from + Loads.EACH):
			if loads.props.broken(i):
				continue
			var p := loads.props.place(i).origin
			if p.distance_to(PIER) < 14.0 and (best == Vector3.INF or p.y > best.y + 0.1 or absf(p.y - best.y) < 0.1 and p.distance_to(me.at()) < best.distance_to(me.at())):
				best = p
		await _walk(best + Vector3(0, 0, -0.85), 0.2)
		await _face(best)
		await _press(Cmd.B.USE)
		await _walk(r.xf() * (Loads.behind(r.model) + Vector3(0, 0, 0.3)), 0.25)
		await _face(r.at)
		var held := me.holds != 0
		await _press(Cmd.B.USE)
		x.put = int(x.put) + int(held and me.holds == 0)
	await _until(func() -> bool: return int(runs.job.get("aboard", 0)) == 2, 4.0)
	x.aboard = int(runs.job.get("aboard", 0))
	x.manifest = (loads.manifest.get(r.id, []) as Array).size()
	var f := FileAccess.open(OUT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	DirAccess.rename_absolute(OUT + ".tmp", OUT)
	await get_tree().create_timer(20.0).timeout
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _scene() -> String:
	return String(get_tree().current_scene.name) if get_tree().current_scene != null else ""


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
