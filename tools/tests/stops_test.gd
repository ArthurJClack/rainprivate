extends "res://tools/tests/test_base.gd"
## Traffic stops and pursuits: two hundred stops through the window's rules (src/police/window.gd), one for real, and a
## chase that ends by each of the ways there are (src/police/pursuit.gd). `-- only <part ...>` runs just those.

const Baker := preload("res://src/bake/baker.gd")
const Save := preload("res://src/core/save.gd")
const AtWindow := preload("res://src/police/window.gd")
const Stops := preload("res://src/police/stops.gd")
const Police := preload("res://src/police/police.gd")
const Book := preload("res://src/police/book.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Pilot := preload("res://src/vehicles/pilot.gd")
const Ways := preload("res://src/traffic/ways.gd")
const Days := preload("res://src/pop/days.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const S := Police.S

var play: Node
var police: Police
var me: Body
var cmd := Cmd.new()
var notes: Array = []
var pilot: Pilot = null
var lines: Array = []


var _again := 0


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	var parts := OS.get_cmdline_user_args().slice(1)
	var want := func(p: String) -> bool: return parts.is_empty() or parts.has(p)
	if want.call("rules"):
		_rules()
	if not Baker.up_to_date("halloway"):
		check(Baker.new().run("halloway") == OK, "the city bakes")
	_clean()
	Game.to_play("halloway")
	Clock.game_s = 8.0 * Days.DAY + 12.4 * Days.H
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == &"Play" and get_tree().current_scene.players != null, 20.0)
	await _wait(1.0)
	play = get_tree().current_scene
	police = play.police
	play.combat.hit.connect(func(id: int, zone: int, _at: Vector3, by: int, amount: float, health: float, _sure: bool) -> void:
		if id == Players.id_of(1):
			note("we are hurt: %.0f, %.0f left (zone %d, by %d)" % [amount, health, zone, by]))
	police.noted.connect(func(what: String, _sum: int) -> void:
		notes.append(what)
		note("told: " + what))
	play.minds.said.connect(func(_id: int, text: String, _s: float) -> void: lines.append(text))
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	police.stops.spared.clear()
	for p: Array in [["red", _red], ["window", _window], ["box", _box], ["spikes", _spikes], ["block", _block], ["pit", _pit], ["off", _off], ["air", _air], ["dog", _dog]]:
		if want.call(p[0]):
			await (p[1] as Callable).call()
	note("used: %s; police %.3f ms a frame, %.3f at most" % [police.pursuit.used, Cost.avg(&"police"), Cost.peak(&"police")])
	Game.to_menu()
	await get_tree().process_frame
	_clean()
	done("STOPS")


func _clean() -> void:
	for i in Save.KEEP:
		DirAccess.remove_absolute(Save.older(Save.autosave_path("halloway"), i))


# ------------------------------------------------------------------------------------------------------------- the rules
## [how it ended, was the trunk looked at, s, crime]. says: what the driver answers at each question.
func _stop(dice: RandomNumberGenerator, x: Dictionary, says: Dictionary) -> Array:
	var w := AtWindow.new()
	w.begin(x, dice)
	var looked := false
	var t := 0.0
	while w.end == "" and t < 90.0:
		t += 0.1
		w.pass_time(0.1)
		if w.t < 2.0:
			continue
		if w.step == AtWindow.Step.SEARCH:
			looked = true
			if w.t > 6.0:
				w.searched()
		elif not w.options(1000).is_empty():
			var a := String(says.get("LOOK" if w.step == AtWindow.Step.LOOK else ("again" if w.talked else "PAPERS"), "papers"))
			if a != "":
				w.answer(a)
	return [w.end, looked, t, w.crime]


func _many(n: int, x: Dictionary, says: Dictionary, key: int = 4) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = key
	var out := {"looked": 0, "long": 0.0, "all": []}
	for i in n:
		var r := _stop(dice, x, says)
		out[r[0]] = int(out.get(r[0], 0)) + 1
		out.looked = int(out.looked) + int(r[1])
		out.long = maxf(float(out.long), float(r[2]))
		(out.all as Array).append(r)
	return out


func _rules() -> void:
	var polite := {"PAPERS": "papers", "LOOK": "let"}
	var clean := _many(200, {"why": "speeding", "corrupt": 0.35, "search": 0.08}, polite)
	check(int(clean.get("arrest", 0)) == 0 and int(clean.looked) < 34, "200 with nothing in the car: %d searched, %d tickets, %d warnings" % [clean.looked, clean.get("ticket", 0), clean.get("warning", 0)])
	check(float(clean.long) < 16.0, "and none takes longer than %.0f s at the window" % float(clean.long))
	check(clean.all == _many(200, {"why": "speeding", "corrupt": 0.35, "search": 0.08}, polite).all, "the same dice, the same stops")
	var smells := _many(200, {"why": "speeding", "smell": 0.8, "loaded": true}, polite)
	check(int(smells.looked) > 150 and int(smells.arrest) == int(smells.looked), "a load that smells: %d of 200 searched, all of those arrested" % smells.looked)
	var quiet := _many(200, {"why": "speeding", "smell": 0.05, "loaded": true, "search": 0.08}, polite)
	check(int(quiet.looked) < 50, "one that doesn't: %d" % quiet.looked)
	var bed := _many(60, {"why": "cargo", "smell": 1.0, "loaded": true, "open": true}, {"PAPERS": "papers", "LOOK": "refuse"})
	check(int(bed.looked) == 60, "one in plain view: always")
	var no := _many(200, {"why": "cargo", "loaded": false, "dog": false}, {"PAPERS": "papers", "LOOK": "refuse"})
	check(int(no.looked) == 0, "without a reason a no is a no")
	var nose := _many(200, {"why": "cargo", "loaded": true, "dog": true}, {"PAPERS": "papers", "LOOK": "refuse"})
	check(int(nose.looked) > 25 and int(nose.looked) < 150, "unless they have a dog with them (%d of 200)" % nose.looked)
	var bill := {"PAPERS": "bribe"}
	var city := _many(200, {"why": "cargo", "loaded": true, "corrupt": 0.35}, bill)
	var state := _many(200, {"why": "cargo", "loaded": true, "corrupt": 0.05}, bill)
	check(int(city.paid) > 50 and int(state.get("paid", 0)) < 30 and String(city.all.filter(func(r: Array) -> bool: return r[0] == "arrest")[0][3]) == "bribery", "a bill between the papers: works %d times in the city, %d with the state" % [city.paid, state.get("paid", 0)])
	var rude := _many(200, {"why": "speeding", "search": 0.08}, {"PAPERS": "silent", "LOOK": "let"})
	check(int(rude.looked) > int(clean.looked), "saying nothing makes them curious (%d)" % rude.looked)
	var none := _many(20, {"why": "lights", "search": 0.0}, {"PAPERS": "", "LOOK": ""})
	check(not none.has("") and float(none.long) < 40.0, "and somebody who doesn't answer at all isn't stuck (%.0f s)" % float(none.long))
	check(int(_many(50, {"why": "speeding", "hot": true}, polite).arrest) == 50 and int(_many(50, {"why": "speeding", "wanted": true}, polite).arrest) == 50, "a stolen car, or a warrant: out of the car")
	var talk := _many(200, {"why": "speeding", "search": 0.0}, {"PAPERS": "talk", "again": "papers", "LOOK": "let"})
	check(int(talk.warning) > int(clean.warning) - 25 and int(talk.warning) > 20, "talking gets some out of the ticket (%d warnings)" % talk.warning)
	var rows := AtWindow.rows()
	for k: String in ["papers", "talk", "bribe", "silent", "let", "refuse"]:
		check((rows.says as Dictionary).has(k), "")
	for w: String in rows.start:
		check((rows.lines as Dictionary).has("license_" + w), "")


# ---------------------------------------------------------------------------------------------------------------- help
## No cases, no traffic, every patrol car but the first `n` of its agency's off the map. They are ours to place.
func _calm(at: Vector3, f: Police.Force, n: int) -> Array:
	await _until(func() -> bool: return police._jail.is_empty(), 30.0)      # done with the last arrest
	cmd = Cmd.new()
	pilot = null
	play.cars.read_drive = play.drive.read
	if play.combat.is_down(Players.id_of(1)):      # it ended badly for us: once we are out of the hospital
		note("down, after the last one")
		await _until(func() -> bool: return not play.combat.is_down(Players.id_of(1)), 30.0)
		await _wait(1.0)
	(play.combat.wounds[Players.id_of(1)] as Object).mend()
	police.amnesty()
	police.pursuit.heli = {}
	police.pursuit.dog = {}
	police.stops._rest.clear()
	if me.mode == Body.Mode.RIDE:
		me._step_down()
	if me.mode == Body.Mode.DOWN:
		me.rise()
	me.velocity = Vector3.ZERO
	me.put(at)
	play.town.set_busy(0.0)
	for u in police.units:
		u.ask = 1e9                    # nobody new from the station
		if u.row != null:
			for o in u.crew:
				police._take_away(o)
			var id := u.id
			police._lose(u)
			play.town.wrecks.erase(play.cars.rows.get(id))
			play.cars.remove(id)
		u.force.lost.clear()
		u.ask = 1e9
	notes.clear()
	lines.clear()
	await _until(func() -> bool: return play.players._stands(me), 25.0)
	return police.units.filter(func(u: Police.Unit) -> bool: return u.force == f and u.post.is_empty()).slice(0, n)


func _sit(model: String, at: Vector3, yaw: float) -> Cars.Row:
	for o: Cars.Row in play.cars.rows.values():
		if o.at.distance_to(at) < 40.0:
			play.cars.remove(o.id)
	var r: Cars.Row = play.cars.add(model, 1, at + Vector3.UP * 0.1, yaw)
	me.put(r.xf() * Vector3(-1.5, 0.3, 0.0))
	await _until(func() -> bool: return r.car != null, 6.0)
	await _wait(0.4)
	for k in 4:
		if me.mode == Body.Mode.RIDE:
			break
		cmd.buttons = Cmd.B.ENTER
		await _wait(0.2)
		cmd.buttons = 0
		await _until(func() -> bool: return me.mode == Body.Mode.RIDE and me.way_t >= 1.0, 4.0)
	check(me.mode == Body.Mode.RIDE and me.spot == 0, "")
	return r


## One of them, so far from a place along a road.
func _put_unit(u: Police.Unit, at: Vector3, yaw: float) -> void:
	var p: Cars.Row = play.cars.add("patrol", int(u.force.row.color), at + Vector3.UP * 0.15, yaw)
	p.npc = true
	police._man(u, p)
	u.ask = 0.0


## One of them on the rails, on its way somewhere.
func _send_unit(u: Police.Unit, at: Vector3) -> void:
	var on: Array = police._lane_near(at, false)
	check(police._man(u, play.town.send_out("patrol", on[0], float(on[1]), 0.0, int(u.force.row.color))), "")
	u.ask = 0.0


## The lane from here on, straight on at crossings, so far.
func _way(at: Vector3, dir: Vector3, far: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var ways: Ways = play.town.ways()
	var p: Ways.Piece = null
	var least := INF
	for l: Ways.Piece in ways.lanes:
		if l.pts[0].distance_to(at) > l.length + 20.0:
			continue
		for s in range(0, int(l.length), 6):
			var x: Array = l.at(float(s))
			var d := (x[0] as Vector3).distance_to(at) + (0.0 if (x[1] as Vector3).dot(dir) > 0.7 else 500.0)
			if d < least:
				least = d
				p = l
	var s := 0.0
	least = INF
	for k in range(0, int(p.length), 3):
		var d := (p.at(float(k))[0] as Vector3).distance_to(at)
		if d < least:
			least = d
			s = float(k)
	while far > 0.0 and p != null:
		while s < p.length and far > 0.0:
			out.append(p.at(s)[0])
			s += 6.0
			far -= 6.0
		s = 0.0
		var next: Ways.Piece = null
		var most := 0.5
		for o: Ways.Piece in p.next:
			var end: Vector3 = p.at(p.length)[1]
			var then: Vector3 = o.at(o.length)[1]
			if end.dot(then) > most:
				most = end.dot(then)
				next = o
		p = next
	return out


func _drive(r: Cars.Row, way: PackedVector3Array, top: float) -> void:
	pilot = Pilot.new()
	pilot.world = play.world
	pilot.top = top
	pilot.side = 5.0
	pilot.points = way
	pilot.at = 1
	play.cars.read_drive = func(c: Object) -> Dictionary:
		if pilot == null:
			return {"steer": 0.0, "throttle": 0.0, "brake": 0.8 if c.speed > 0.5 else 0.0, "handbrake": 1.0 if c.speed < 1.5 else 0.0, "clutch": 1.0, "keys": false}
		pilot.drive(c, 1.0 / 60.0)
		return {"steer": c.steer_input, "throttle": c.throttle_input, "brake": c.brake_input, "handbrake": 0.0, "clutch": 0.0, "keys": false}
	if r.car.asleep:
		r.car.wake()


## They all know it was us, and how bad.
func _after(f: Police.Force, level: int, list: Array, r: Cars.Row) -> Book.Case:
	var c := f.book.report({"what": "robbery", "level": level, "x": me.at().x, "y": me.at().y, "z": me.at().z, "desc": {}, "car": {"model": r.model, "color": r.color} if r != null else {}}, police.now())
	c.here = police.now()
	police._spot(c, Players.id_of(1), me, 0.8, 10.0)
	for u: Police.Unit in list:
		police._assign(u, c)
	return c


## What everybody is doing, for when it goes wrong.
func _where(r: Cars.Row, c: Book.Case) -> String:
	return "%.0f s: us %s %.0f m/s; %s level %d %s; %s" % [police.now(), r.at.round(), r.vel.length(), Book.State.keys()[c.state], c.level, c.why,
		", ".join(police.units.filter(func(u: Police.Unit) -> bool: return u.row != null).map(func(u: Police.Unit) -> String: return "%s%s %s%d (%.0f, %.0f) %.0f m/s to %.0f%s" % [S.keys()[u.state], " " + String(u.hold.what) if not u.hold.is_empty() else "", u.chaser.job if u.chaser != null else "-", u.chaser.slot if u.chaser != null else -1, (r.xf().affine_inverse() * u.row.at).x, -(r.xf().affine_inverse() * u.row.at).z, u.row.vel.length(), u.chaser.pilot.top if u.chaser != null else 0.0, " blind" if u.chaser != null and u.chaser.lead == Vector3.INF else ""]))]


func _yaw(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


# ------------------------------------------------------------------------------------------------------------- a stop
func _red() -> void:
	var g: Object = play.town.graph
	var hit := -1
	for n: int in g.nodes.size():
		if not (g.nodes[n].signal as Dictionary).is_empty() and (g.nodes[n].edges as Array).size() == 4 and g.nodes[n].pos.distance_to(Vector3(50, 13, 0)) < 400.0:
			hit = n
			break
	check(hit >= 0, "there is a light")
	var e: int = g.nodes[hit].edges[0]
	var r := Cars.Row.new()
	var dir: Vector3 = -g.heading(e, hit)
	for want: int in [g.Light.RED, g.Light.GREEN]:
		await _until(func() -> bool: return g.light(hit, e, police.now()) == want and g.light(hit, e, police.now() + 3.0) == want, 60.0)
		police.stops._red.clear()
		var caught := false
		for k in 12:
			r.at = (g.nodes[hit].pos as Vector3) - dir * (26.0 - k * 2.2)
			r.vel = dir * 11.0
			caught = caught or police.stops._ran_red(1, r)
		check(caught == (want == g.Light.RED), "over the line at %s: %s" % ["red" if want == g.Light.RED else "green", "they saw that" if caught else "nothing"])


## The real thing, from the siren to "drive safe", and what we can say in between.
func _window() -> void:
	var f := police.forces[0]
	f.row.stops.search = 0.0
	police.stops.mood = 0.0
	var at := Vector3(-67, 5.05, 90)
	var list: Array = await _calm(at + Vector3(5, 0.2, 0), f, 1)
	var u: Police.Unit = list[0]
	var r := await _sit("plover", at, 0.0)
	_put_unit(u, at + Vector3(0, 0, 24), 0.0)
	await _until(func() -> bool: return u.row.car != null, 4.0)
	Wallet.change(1, 300, &"test")
	var had := Wallet.has(1)
	_drive(r, _way(at, Vector3(0, 0, -1), 500.0), 11.0)
	police.stops.begin(u, 1, r, "speeding")
	var t0 := Clock.tick_count
	await _wait(3.0)
	pilot = null
	await _until(func() -> bool: return not police.window.is_empty(), 40.0)
	check(not police.window.is_empty() and police.window[0] == ["papers", "talk", "bribe", "silent"], "asked for our papers, we have four answers (%s)" % [police.window])
	check(lines.size() == 1, "'%s'" % [lines[0] if not lines.is_empty() else ""])
	Net.calls.send(&"window_say", "fly away")
	Net.calls.send(&"window_say", "let")
	await _wait(0.2)
	check(u.stop != null and u.stop.win.step == AtWindow.Step.PAPERS, "nonsense isn't one")
	Net.calls.send(&"window_say", "papers")
	await _until(func() -> bool: return u.stop == null, 10.0)
	var took := (Clock.tick_count - t0) * Clock.DT
	check(Wallet.has(1) == had - 45 and notes.has("ticket"), "a $%d ticket" % (had - Wallet.has(1)))
	check(police.window.is_empty() and police.heat_of(1) == 0, "and that was it")
	check(took < 45.0, "%.0f s in all" % took)
	# The next one can be bought, and isn't sorry.
	await _until(func() -> bool: return u.state == S.BEAT, 25.0)
	f.row.stops.corrupt = 0.0
	police.stops._rest.clear()
	police.amnesty()
	police._lose(u)
	_put_unit(u, r.at + r.xf().basis.z * 12.0, r.xf().basis.get_euler().y)
	await _until(func() -> bool: return u.row.car != null, 4.0)
	police.stops.begin(u, 1, r, "lamp")
	await _until(func() -> bool: return not police.window.is_empty(), 40.0)
	Net.calls.send(&"window_say", "bribe")
	await _until(func() -> bool: return police.heat_of(1) > 0, 5.0)
	check(police.heat_of(1) > 0 and police.about(1)[0][3] == "trying to buy an officer", "the wrong officer to offer money (%s)" % [police.about(1)])
	f.row.stops.corrupt = 0.35
	f.row.stops.search = 0.08
	police.stops.mood = -1.0


# -------------------------------------------------------------------------------------------------------- how it ends
func _street(f: Police.Force, n: int, z: float) -> Array:
	var at := Vector3(-67, 5.05, z)
	var list := await _calm(at + Vector3(5, 0.2, 0), f, n)
	var r := await _sit("plover", at, 0.0)
	return [list, r, _way(at, Vector3(0, 0, -1), 1500.0)]


func _box() -> void:
	var f := police.forces[0]
	var x := await _street(f, 3, 620.0)
	var r: Cars.Row = x[1]
	for i in 3:
		_put_unit(x[0][i], r.at + Vector3([0.0, 3.4, -3.4][i], 0, 16.0 + i * 7.0), 0.0)
	await _until(func() -> bool: return (x[0] as Array).all(func(u: Police.Unit) -> bool: return u.row.car != null), 5.0)
	_drive(r, x[2], 13.0)
	await _until(func() -> bool: return r.vel.length() > 6.0, 8.0)
	var c := _after(f, 2, x[0], r)
	var t0 := Clock.tick_count
	await _until(func() -> bool:
		if Engine.get_process_frames() % 100 == 0:
			note(_where(r, c))
		return r.vel.length() < 1.5 and (Clock.tick_count - t0) > 150 or c.state == Book.State.CLOSED, 60.0)
	check(int(police.pursuit.used.get("box", 0)) > 0, "two of them come alongside")
	check(r.vel.length() < 1.5 or c.why == "caught", "boxed in: we stand after %.0f s, %s" % [(Clock.tick_count - t0) * Clock.DT, r.at.round()])
	await _until(func() -> bool:
		if Engine.get_process_frames() % 100 == 0:
			note(_where(r, c))
		return notes.has("arrested"), 40.0)
	check(notes.has("arrested"), "and that's an arrest")


## Now and then the ones behind us put us into a wall before we get to the strip: then once more.
func _spikes() -> void:
	for k in 4:
		if await _strip():
			return
	check(false, "we never got as far as the strip")


func _strip() -> bool:
	var f := police.forces[0]
	var x := await _street(f, 2, 680.0)
	var r: Cars.Row = x[1]
	_put_unit(x[0][0], r.at + Vector3(0, 0, 42.0), 0.0)
	_send_unit(x[0][1], Vector3(r.at.x, r.at.y, r.at.z - 330.0))
	await _until(func() -> bool: return x[0][0].row.car != null, 5.0)
	_drive(r, x[2], 16.0)
	await _until(func() -> bool: return r.vel.length() > 10.0, 10.0)
	var c := _after(f, 3, [x[0][0]], r)
	police.pursuit._wait[c] = 0.0      # somebody thinks of it before the other one has turned round
	var most := [0]
	await _until(func() -> bool:
		if Engine.get_process_frames() % 100 == 0:
			note(_where(r, c))
		most[0] = maxi(most[0], police.pursuit.strips.size())
		if _now_and_then() and c.state != Book.State.CLOSED and r.car != null:
			police._spot(c, Players.id_of(1), me, 0.8, 10.0)      # somebody on a corner sees us go by
		return r.car == null or r.car.wheels.any(func(w: Object) -> bool: return w.leak > 0.0) or c.state == Book.State.CLOSED, 60.0)
	if int(most[0]) > 0 and not police.pursuit.strips.is_empty() and float(police.pursuit.strips.values()[0][0].z) < r.at.z - 12.0:
		return false
	if r.car == null or c.state == Book.State.CLOSED:
		note("they had us before the strip")
		return false
	if int(most[0]) == 0:
		note("it came too late")
		return false
	if police.pursuit.strips.is_empty() and not r.car.wheels.any(func(w: Object) -> bool: return w.leak > 0.0):
		note("they had packed up again")
		return false
	check(int(most[0]) > 0, "a strip across the road ahead")
	check(r.car.wheels.any(func(w: Object) -> bool: return w.leak > 0.0), "and we are over it, at %s" % r.at.round())
	await _wait(9.0)
	var flat: int = r.car.wheels.filter(func(w: Object) -> bool: return w.flat).size()
	check(flat >= 2, "%d flat tires" % flat)
	check(police.pursuit.strips.is_empty(), "it is pulled in behind us")
	pilot = null
	await _until(func() -> bool:
		if Engine.get_process_frames() % 100 == 0:
			note(_where(r, c) + " mode %s" % me.mode)
		if _now_and_then() and c.state != Book.State.CLOSED and r.car != null:
			police._spot(c, Players.id_of(1), me, 0.8, 10.0)
		return notes.has("arrested"), 45.0)
	check(notes.has("arrested"), "we give up: arrested")
	return true


func _block() -> void:
	var f := police.forces[0]
	f.row.ladder[2] = ["dog"]          # no strips this time
	var there := false
	for k in 3:
		there = there or await _across()
	check(there, "one of them gets there in time")
	f.row.ladder[2] = ["spikes", "dog"]


func _across() -> bool:
	var f := police.forces[0]
	var x := await _street(f, 2, 680.0)
	var r: Cars.Row = x[1]
	_put_unit(x[0][0], r.at + Vector3(0, 0, 30.0), 0.0)
	_send_unit(x[0][1], Vector3(r.at.x, r.at.y, r.at.z - 330.0))
	await _until(func() -> bool: return x[0][0].row.car != null, 5.0)
	_drive(r, x[2], 16.0)
	await _until(func() -> bool: return r.vel.length() > 10.0, 10.0)
	police.pursuit._wait[_after(f, 4, [x[0][0]], r)] = 0.0
	var u: Police.Unit = x[0][1]
	await _until(func() -> bool: return u.state == S.HOLD and float(u.hold.set) >= 0.0, 40.0)
	if u.state != S.HOLD or float(u.hold.set) < 0.0:
		note("it came too late, at %s for %s" % [u.row.at.round() if u.row != null else Vector3.INF, u.hold.get("at", "")])
		return false                   # it had to go round: happens to the best
	await _wait(1.8)
	var across := absf(u.row.xf().basis.z.dot(u.hold.dir)) if u.state == S.HOLD else 1.0
	check(u.state == S.HOLD and across < 0.35 and String(u.hold.what) == "block", "a car stands across the road ahead (%s, %.2f)" % [S.keys()[u.state], across])
	var d := [999.0]
	await _until(func() -> bool:
		d[0] = minf(d[0], r.at.distance_to(u.row.at)) if u.row != null else d[0]
		if float(d[0]) < 45.0:
			pilot = null               # we see it, and brake
		return pilot == null and r.vel.length() < 0.5, 40.0)
	check(r.vel.length() < 0.5, "we stop in front of it (%.0f m)" % float(d[0]))
	await _until(func() -> bool: return u.crew.any(func(o: Police.Officer) -> bool: return o.body != null), 4.0)
	note("crew %s %s hold %s" % [S.keys()[u.state], u.crew.map(func(o: Police.Officer) -> Array: return [o.body != null, o.dead, o.job]), u.hold])
	check(int(police.pursuit.used.get("manned", 0)) > 0 and u.crew.any(func(o: Police.Officer) -> bool: return o.body != null), "and its crew stands behind it")
	await _until(func() -> bool: return notes.has("arrested"), 45.0)
	check(notes.has("arrested"), "with nowhere to go: arrested")
	return true


func _pit() -> void:
	var f: Police.Force = police.forces.filter(func(x: Police.Force) -> bool: return x.key == "csp")[0]
	var way := _way(Vector3(1406, 8, 1600), Vector3(0, 0, -1), 2600.0)
	check(way.size() > 200, "a long piece of freeway, from %s" % way[0].round())
	var dir := (way[1] - way[0]).normalized()
	var list := await _calm(way[0] + Vector3(3, 0.4, 0), f, 1)
	var r := await _sit("marquess", way[0], _yaw(dir))
	_put_unit(list[0], way[0] - dir * 18.0, _yaw(dir))
	await _until(func() -> bool: return list[0].row.car != null, 5.0)
	f.row.ladder[2] = ["pit"]
	_drive(r, way, 21.0)
	await _until(func() -> bool: return r.vel.length() > 12.0, 12.0)
	var c := _after(f, 3, list, r)
	var turned := [0.0]
	var trace: Array = []
	await _until(func() -> bool:
		if Engine.get_process_frames() % 100 == 0:
			note(_where(r, c))
		if r.vel.length() > 3.0:
			if list[0].chaser != null and list[0].chaser._lean > 0.0 and Engine.get_process_frames() % 6 == 0:
				var l: Vector3 = r.xf().affine_inverse() * list[0].row.at
				trace.append("%.1f,%.1f" % [l.x, -l.z])
			turned[0] = maxf(turned[0], absf(r.vel.normalized().signed_angle_to(-r.xf().basis.z, Vector3.UP)))
		return float(turned[0]) > 0.9 or notes.has("arrested"), 70.0)
	note("leaning: %s" % " ".join(trace))
	check(int(police.pursuit.used.get("pit", 0)) > 0 and list[0].chaser != null and list[0].chaser.rams > 0, "they go for our rear corner")
	check(float(turned[0]) > 0.9, "and turn us round (%.0f degrees)" % rad_to_deg(float(turned[0])))
	f.row.ladder[2] = ["pit", "spikes"]


func _off() -> void:
	var f := police.forces[0]
	var x := await _street(f, 1, 620.0)
	var r: Cars.Row = x[1]
	_put_unit(x[0][0], r.at + Vector3(0, 0, 25.0), 0.0)
	await _until(func() -> bool: return x[0][0].row.car != null, 5.0)
	_drive(r, x[2], 13.0)
	await _until(func() -> bool: return r.vel.length() > 8.0, 8.0)
	var was: float = play.weather.values.rain
	play.weather.values.rain = 0.9
	var c := _after(f, 2, x[0], r)
	await _until(func() -> bool:
		play.weather.values.rain = 0.9
		return c.state == Book.State.CLOSED, 25.0)
	check(c.why == "off" and police.radio.said.any(func(l: Array) -> bool: return String(l[1]).to_lower().contains("off")), "pouring rain and only a robbery: they call it off (%s)" % c.why)
	check(not f.book.on_file({}, {"model": r.model, "color": r.color}, police.plate(r.id)).is_empty(), "but write down the plate")
	play.weather.values.rain = was


func _air() -> void:
	var f := police.forces[0]
	var at := Vector3(-67, 5.2, 60)
	await _calm(at, f, 0)
	var c := _after(f, 4, [], null)
	police.pursuit.call_heli(c)
	check(not police.pursuit.heli.is_empty(), "eyes from above")
	await _until(func() -> bool: return bool(police.pursuit.heli.get("sees", false)), 60.0)
	check(bool(police.pursuit.heli.get("sees", false)), "it finds us in the open, from %s" % [(police.pursuit.heli.at as Vector3).round()])
	check(not police.pursuit.air.is_empty(), "and everybody is told where it is")
	var t0 := police.now()
	await _wait(6.0)
	check(c.seen > t0 + 4.0 and c.state == Book.State.CHASE, "nobody else is there, and still they don't lose us")
	# Under the viaduct, out of its sight.
	me.put(Vector3(-150, 4.2, 60))
	await _wait(1.5)
	var roof := Vector3.INF
	for k in 40:
		var p := me.at() + Vector3(-100 + k * 2.5, 0, 0)
		var h: Dictionary = play.combat._wall(p + Vector3.UP * 1.5, p + Vector3.UP * 60.0)
		var ground: Dictionary = play.combat._wall(p + Vector3.UP * 1.5, p + Vector3.DOWN * 6.0)
		if not h.is_empty() and not ground.is_empty() and (roof == Vector3.INF or absf(float(h.at.y) - 14.0) < 8.0):
			roof = ground.at
	check(roof != Vector3.INF, "there is something to stand under (%s)" % roof.round())
	if roof != Vector3.INF:
		me.put(roof + Vector3.UP * 0.1)
		await _wait(5.0)
		var seen := 0
		for k in 40:
			seen += int(police.pursuit.heli.get("sees", false))
			await _wait(0.1)
		check(seen < 12, "from there it sees us %d times in 40" % seen)
	police.pursuit.heli.left = 0.0
	await _wait(0.3)
	check(bool(police.pursuit.heli.get("away", true)), "out of fuel: it leaves")


func _dog() -> void:
	var f := police.forces[0]
	var at := Vector3(-67, 5.2, 60)
	var list := await _calm(at, f, 1)
	var u: Police.Unit = list[0]
	_put_unit(u, at + Vector3(3, 0, 16), 0.0)
	await _until(func() -> bool: return u.row.car != null, 4.0)
	var c := _after(f, 3, [u], null)
	await _until(func() -> bool: return u.state == S.OUT, 10.0)
	cmd.yaw = 0.0
	cmd.move = Vector2(0, 1)
	cmd.buttons = Cmd.B.SPRINT
	await _until(func() -> bool: return not police.pursuit.dog.is_empty(), 15.0)
	check(not police.pursuit.dog.is_empty(), "we run, and the dog is out (%s, %.1f m/s)" % [S.keys()[u.state], me.velocity.length()])
	await _until(func() -> bool: return me.mode == Body.Mode.DOWN, 20.0)
	check(me.mode == Body.Mode.DOWN, "it is faster than us")
	cmd = Cmd.new()
	check(c.state != Book.State.CLOSED or c.why == "caught", "")


## True twice a second, whatever the frame rate.
func _now_and_then() -> bool:
	if Time.get_ticks_msec() < _again:
		return false
	_again = Time.get_ticks_msec() + 500
	return true


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(ok: Callable, s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame
