extends Node
## Street races: who waits at the start lines, who is in, who is ahead, who gets the money. Where they go is data/races/courses.json,
## laid out by course.gd; how the others drive is racer.gd. docs/systems/races.md
##
## The host runs them. `word` is what everybody knows of every start line, `run` is our own race, `mine` what we have done so far.

const Course := preload("res://src/races/course.gd")
const Racer := preload("res://src/races/racer.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/races/courses.json"
const COMES := 300.0               # m from the line where the others are put there
const GOES := 420.0                # and where they are gone again
const LIGHTS := 3.0                # s of red before it is green
const COOL := 90.0                 # s after a race before anybody waits there again
const LONGEST := 900.0             # s until it is over whatever happens
const LOST := 9.0                  # s one of them is stuck before it is helped, or gives up
const TELL := 10                   # ticks between two words to those in it
const APART := 60.0                # m from the line that still count as being there

enum S { EMPTY, WAIT, SOON, RUN, OVER }

class One:                         # in a race
	var peer := 0                  # 0: one of the others
	var car := 0
	var pilot: Racer = null
	var gate := 0                  # the next one
	var last := Vector3.INF        # where it was a tick ago
	var time := -1.0               # s it took, -1: not there yet
	var place := 0
	var out := false
	var away := 0.0                # s out of the car
	var still := 0.0               # m to go
	var paid := 0
	var slip := false              # its car is somebody else's as soon as it stands
	var helped := 0                # times it was set back on the road
	var rests := 0.0               # s it has stood behind the finish

class Meet:
	var course: Course
	var state := S.EMPTY
	var t := 0.0                   # s in it
	var go := 0                    # tick it starts
	var how := "pot"               # or pinks, or alone
	var wait: Array[One] = []      # who stands there, or drove off
	var ones: Array[One] = []      # who is in this race
	var first := -1.0              # s the first one took
	var held := false              # the street is kept free at the line
	var deed := 0.0                # s until somebody rings the police, 0 = nobody does
	var task := -1                 # the thread that works out the fast line

signal ended(peer: int, course: String, place: int, s: float)      # host

var players: Players
var cars: Cars
var town: Node
var police: Node = null
var minds: Node = null
var theft: Node = null
var security: Node = null
var weather: Node = null
var phone: Node = null
var auto := true                   # the others come by themselves
var meets: Dictionary = {}         # id -> Meet; the courses are there on every machine
var word: Dictionary = {}          # id -> [S, go, how, cars of the others, peers in it]
var run: Dictionary = {}           # ours: {id, gate, place, of, time, left, order}, {} = none
var done: Array = []               # how our last one ended: [id, place, of, s, best before, $, why, tick]
var mine: Dictionary = {}          # {best: {id: s}, wins: {id: n}, owed: car}
var _dice: RandomNumberGenerator
var _state: Dictionary = {}
var _feet: Array = []
var _gone: Array = []              # [One, s]: over for them, they still roll out
var _feet_t := -1
static var _table: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


## Nobody parks where a race starts. Before anybody is given a curb.
static func keep_free(places: Dictionary, map: String) -> void:
	if not places.has("parking"):
		return
	for id: String in table().courses:
		var row: Dictionary = table().courses[id]
		if not (row.map as Array).has(map):
			continue
		var on: Array = row.points if row.has("points") else row.via
		var a := Vector2(float(on[0][0]), float(on[0][1]))
		var d := (Vector2(float(on[1][0]), float(on[1][1])) - a).normalized()
		places.parking = (places.parking as Array).filter(func(p: Dictionary) -> bool:
			var to := Vector2(float(p.x), float(p.z)) - a
			return to.dot(d) < -4.0 or to.dot(d) > Course.GRID + 6.0 or absf(to.cross(d)) > 9.0)


func _ready() -> void:
	for id: String in table().courses:
		var row: Dictionary = table().courses[id]
		if (row.map as Array).has(Game.map):
			var c: Course = Course.make(town.graph, id, row)
			if c != null:
				var m := Meet.new()
				m.course = c
				meets[id] = m
	Net.calls.on(&"race_word", func(_from: int, x: Dictionary) -> void: word = x)
	Net.calls.on(&"race_run", func(_from: int, x: Dictionary) -> void: run = x)
	Net.calls.on(&"race_done", func(_from: int, x: Array) -> void:
		done = x
		run = {})
	Net.calls.on(&"race_mine", func(_from: int, x: Dictionary) -> void: mine = x)
	Net.calls.on(&"race_ask", _asked, true)
	if not Net.is_host() or Game.state == null:
		return
	auto = OS.get_environment("RAINSHADOW_STILL") == ""
	_dice = Game.state.rng.stream("races")
	_state = Game.state.people.get_or_add("races", {})
	for k: String in ["best", "wins", "owed"]:
		_state.get_or_add(k, {})
	for m: Meet in meets.values():
		_clear_curb(m.course)
	Net.player_ready.connect(_welcome)
	players.left.connect(_left)
	Clock.tick.connect(_tick)
	_tell()
	_welcome(Net.my_peer())


func _exit_tree() -> void:
	for n: StringName in [&"race_word", &"race_run", &"race_done", &"race_mine", &"race_ask"]:
		Net.calls.off(n)
	if Net.player_ready.is_connected(_welcome):
		Net.player_ready.disconnect(_welcome)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	for m: Meet in meets.values():
		if m.task >= 0:
			WorkerThreadPool.wait_for_task_completion(m.task)
			m.task = -1
		for o in m.wait + m.ones:
			o.pilot = null


# ------------------------------------------------------------------------------------------------- what our own screen asks
## The start line somebody at that wheel stands at, "" = none.
func grid(r: Cars.Row) -> String:
	if r == null or r.vel.length() > 3.0 or not _races(r.model):
		return ""
	for id: String in meets:
		if stands(id, r):
			return id
	return ""


static func _races(model: String) -> bool:
	return not (Models.boat(model) or Models.trailer(model) or Models.pedal(model))


## m from the middle of the road there to its curb.
func half_at(c: Course, s: float) -> float:
	return c.edge_at(town.graph, s)


## Behind the line, on the road, facing the right way.
func stands(id: String, r: Cars.Row) -> bool:
	var c: Course = (meets[id] as Meet).course
	if r.at.distance_squared_to(c.start()) > APART * APART:
		return false
	var s := c.near(r.at, Course.GRID - 20.0, 80.0)
	var d := c.dir(s)
	var off := r.at - c.at(s)
	return s > Course.GRID - 43.0 and s < Course.GRID + 1.0 and absf(off.y) < 4.0 and absf(off.dot(d.cross(Vector3.UP))) < c.room_at(s) + 3.0 and -Basis(r.q).z.dot(d) > 0.6


## What one can do there: [[what, words], ...].
func offers(id: String, me: Body) -> Array:
	var w: Array = word.get(id, [])
	if w.is_empty() or not run.is_empty() or (w[4] as Array).has(Net.my_peer()) or int(mine.get("owed", 0)) != 0:
		return []
	var c: Course = (meets[id] as Meet).course
	var out: Array = []
	if int(w[0]) == S.WAIT or int(w[0]) == S.SOON and w[2] == "pot":
		out.append(["pot", "RACE FOR $%d" % int(c.row.stake)])
		if c.row.get("pinks", false) and int(w[0]) == S.WAIT and theft != null and int(theft.my_car) == me.ride:
			out.append(["pinks", "RACE FOR THE CARS"])
	if int(w[0]) in [S.EMPTY, S.WAIT, S.OVER] or int(w[0]) == S.SOON and w[2] == "alone":
		out.append(["alone", "RACE THE CLOCK"])
	return out


func ask(id: String, what: String) -> void:
	Net.calls.send(&"race_ask", [id, what], 1)


## We are in one that hasn't begun: s until it does, INF = in none.
func until() -> float:
	for id: String in word:
		if int(word[id][0]) == S.SOON and (word[id][4] as Array).has(Net.my_peer()):
			return (int(word[id][1]) - Clock.tick_count - Clock.alpha()) * Clock.DT
	return INF


## Everybody stands still now.
func holds() -> bool:
	return until() < LIGHTS


func racing() -> bool:
	return not run.is_empty()


## The course of the race we are in, or null.
func course() -> Course:
	return (meets[run.id] as Meet).course if not run.is_empty() else null


## s our race has taken.
func clock() -> float:
	return maxf((Clock.tick_count + Clock.alpha() - int(run.go)) * Clock.DT, 0.0) if not run.is_empty() else 0.0


# ------------------------------------------------------------------------------------------------------------ the host
func _welcome(peer: int) -> void:
	Net.calls.send(&"race_word", word, peer)
	var key := Wallet.key_of(peer)
	Net.calls.send(&"race_mine", {"best": (_state.best as Dictionary).get(key, {}), "wins": (_state.wins as Dictionary).get(key, {}), "owed": int((_state.owed as Dictionary).get(key, 0))}, peer)


func _left(peer: int) -> void:
	for m: Meet in meets.values():
		for o in m.ones:
			if o.peer == peer:
				o.out = true


func _tell() -> void:
	var x: Dictionary = {}
	for id: String in meets:
		var m: Meet = meets[id]
		x[id] = [m.state, m.go, m.how, m.wait.filter(func(o: One) -> bool: return not o.out).map(func(o: One) -> int: return o.car), m.ones.filter(func(o: One) -> bool: return o.peer != 0 and not o.out).map(func(o: One) -> int: return o.peer)]
	Net.calls.send(&"race_word", x)


func _be(m: Meet, state: S) -> void:
	m.state = state
	m.t = 0.0
	if state == S.SOON:
		_hold_traffic(m, true)
	elif state != S.RUN:
		_hold_traffic(m, false)
	_tell()


## Nobody drives between them while they stand at the line: a truck has a hand's width there, and no eyes for it.
func _hold_traffic(m: Meet, on: bool) -> void:
	if m.held != on:
		m.held = on
		var at := m.course.at(Course.GRID - 20.0)
		town.traffic.close(at, 34.0, on)
		if on:                         # nobody waits at a red light in front of a line of racers
			town.traffic.clear_off(at, 90.0, 14.0)


## A row at the wheel of which that player sits.
func _driven(peer: int) -> Cars.Row:
	var b: Body = players.bodies.get(peer)
	return cars.rows.get(b.ride) if b != null and b.health > 0.0 and b.mode == Body.Mode.RIDE and b.spot == 0 and b.way_t >= 1.0 else null


func in_race(peer: int) -> Meet:
	for m: Meet in meets.values():
		if m.ones.any(func(o: One) -> bool: return o.peer == peer and not o.out and o.time < 0.0):
			return m
	return null


func _asked(peer: int, x: Variant) -> void:
	if not x is Array or (x as Array).size() != 2 or not x[0] is String or not x[1] is String:
		return
	var what: String = x[1]
	if what == "out":
		var at := in_race(peer)
		for o in (at.ones if at != null else [] as Array[One]):
			if o.peer == peer:
				_drop(at, o, "out")
		return
	var m: Meet = meets.get(x[0])
	var r := _driven(peer)
	if m == null or r == null or in_race(peer) != null or (_state.owed as Dictionary).has(Wallet.key_of(peer)) or not _races(r.model) or r.vel.length() > 4.0 or not stands(x[0], r):
		return
	if police != null and int(police.heat_of(peer)) > 0:
		Net.calls.send(&"notice", "NOT WITH POLICE BEHIND YOU", peer)
		return
	var row := m.course.row
	match what:
		"pot":
			if not (m.state == S.WAIT or m.state == S.SOON and m.how == "pot"):
				return
			if not Wallet.pay(peer, int(row.stake), &"race"):
				Net.calls.send(&"notice", "NOT ENOUGH CASH", peer)
				return
		"pinks":
			if m.state != S.WAIT or not row.get("pinks", false) or theft == null or int(theft.own(peer)) != r.id:
				return
		"alone":
			if not (m.state in [S.EMPTY, S.WAIT, S.OVER] or m.state == S.SOON and m.how == "alone"):
				return
		_: return
	var o := One.new()
	o.peer = peer
	o.car = r.id
	o.paid = int(row.stake) if what == "pot" else 0
	if m.state != S.SOON:
		m.how = what
		m.ones.clear()
	m.ones.append(o)
	var near := 0                      # others who might want to come along
	for p: int in players.bodies:
		near += int(in_race(p) == null and _driven(p) != null and _driven(p).at.distance_to(m.course.start()) < APART)
	var soon := LIGHTS + float(table().crowd if near > 0 and what != "pinks" else table().ready)
	var go := Clock.tick_count + int(soon * Clock.TICK_HZ)
	m.go = go if m.state != S.SOON or near == 0 else m.go
	if what != "alone" and not m.wait.is_empty():
		_say(m.wait[_dice.randi() % m.wait.size()].car, "pinks" if what == "pinks" else "in")
	_be(m, S.SOON)


func _say(car: int, what: String) -> void:
	var list: Array = table().says[what]
	var text := String(list[_dice.randi() % list.size()])
	Net.calls.send(&"line", [car, text, 1.6 + text.length() * 0.055])


func _tick(dt: float) -> void:
	if Game.state == null:
		return
	var t0 := Cost.begin()
	for id: String in meets:
		var m: Meet = meets[id]
		m.t += dt
		match m.state:
			S.EMPTY:
				if auto and Clock.tick_count % 15 == 0:
					_fill(m)
			S.WAIT: _wait(m)
			S.SOON: _soon(m)
			S.RUN: _run(m, dt)
			S.OVER:
				if m.t > COOL:
					_be(m, S.WAIT if not m.wait.is_empty() else S.EMPTY)
	_roll_out(dt)
	if Clock.tick_count % 30 == 0:
		_collect()
	Cost.end(&"races", t0)


func _nearest(at: Vector3) -> float:
	var d := INF
	for b: Body in players.bodies.values():
		d = minf(d, b.at().distance_to(at))
	return d


func _late() -> bool:
	var h := fmod(Clock.game_s / 3600.0, 24.0)
	return h >= float(table().night[0]) or h < float(table().night[1])


## The others, while nobody looks.
func _fill(m: Meet) -> void:
	var d := _nearest(m.course.start())
	if d > COMES or d < 30.0:
		return
	if theft != null and not (theft._unseen(m.course.start() + Vector3.UP) and theft._unseen(m.course.at(6.0) + Vector3.UP)):
		return
	fill(m.course.id)


## Too close to stand there. One that drives by in its lane is not: it used to cost the race a rival.
static func _in_the_way(r: Cars.Row, x: Transform3D) -> bool:
	var to := r.at - x.origin
	if to.length_squared() > 32.0:
		return false
	if r.trip != null and r.vel.length() > 2.0:
		return absf(to.dot(x.basis.x)) < 2.3
	return to.length_squared() < 22.0


func fill(id: String) -> void:
	var m: Meet = meets[id]
	var c := m.course
	if c.line.is_empty() and m.task < 0:
		m.task = WorkerThreadPool.add_task(c.refine)
	_clear_curb(c)
	var bag: Array = (c.row.field as Array).duplicate()
	for k in int(c.row.night if _late() else c.row.day):
		if bag.is_empty():
			bag = (c.row.field as Array).duplicate()
		var model: String = bag.pop_at(_dice.randi() % bag.size())
		var x := c.slot(k, c.edge_at(town.graph, Course.GRID) - float(Models.row(model).shape.width) * 0.5 - 0.35)
		if cars.rows.values().any(func(r: Cars.Row) -> bool: return _in_the_way(r, x)):
			continue
		var r := Cars.Row.new()
		r.id = Game.state.ids.mint(Ids.Kind.CAR)
		r.model = model
		r.color = _dice.randi() % (Models.row(model).colors as Array).size()
		r.npc = true
		r.keep = true
		r.at = x.origin + Vector3.UP * (float(Models.row(model).shape.ride) + 0.03)
		r.q = x.basis.get_rotation_quaternion()
		cars.bring(r)
		var o := One.new()
		o.car = r.id
		m.wait.append(o)
	_be(m, S.WAIT if not m.wait.is_empty() else S.EMPTY)


## Cars that stood at that curb from the beginning, from before it was kept free.
func _clear_curb(c: Course) -> void:
	for r: Cars.Row in cars.rows.values():
		if not r.whose or r.used >= 0.0 or r.owner >= 0 or r.npc or r.at.distance_squared_to(c.start()) > APART * APART:
			continue
		var s := c.near(r.at, Course.GRID - 20.0, 80.0)
		if s > 0.5 and s < Course.GRID + 5.0 and r.at.distance_to(c.at(s)) < 9.0 and (theft == null or theft._unseen(r.at)):
			cars.remove(r.id)


func _wait(m: Meet) -> void:
	if Clock.tick_count % 15 != 0:
		return
	_who_is_left(m)
	if m.wait.is_empty():
		_be(m, S.OVER)
		return
	var at := m.course.start()
	if _nearest(at) > GOES:
		for o in m.wait:
			cars.remove(o.car)
		m.wait.clear()
		_be(m, S.EMPTY)
		return
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if police != null and int(police.heat_of(peer)) > 0 and b.at().distance_to(at) < 90.0:
			_scatter(m)
			return
	if m.t > 6.0 and _nearest(at) < 14.0:
		m.t = -40.0                    # not all the time
		_say(m.wait[_dice.randi() % m.wait.size()].car, "wait")


## Somebody took one of their cars, or it is a wreck. The rest don't wait for the next.
func _who_is_left(m: Meet) -> void:
	for o in m.wait.duplicate():
		var r: Cars.Row = cars.rows.get(o.car)
		if r == null or not r.npc:
			m.wait.erase(o)
			if r != null:
				r.keep = false
			if m.state == S.WAIT and r != null:
				_scatter(m)
				return


func _scatter(m: Meet) -> void:
	if not m.wait.is_empty():
		_say(m.wait[0].car, "cops")
	for o in m.wait:
		_let_go(o)
	m.wait.clear()
	_be(m, S.OVER)


## Back to being a car like any other.
func _let_go(o: One) -> void:
	var r: Cars.Row = cars.rows.get(o.car)
	o.pilot = null
	if r != null and r.npc:
		r.keep = false
		town.set_off(r)


func _soon(m: Meet) -> void:
	_who_is_left(m)
	var left := (m.go - Clock.tick_count) * Clock.DT
	for o in m.ones.duplicate():
		var r := _driven(o.peer)
		if o.out or r == null or r.id != o.car or left > LIGHTS and r.at.distance_to(m.course.start()) > APART or m.how != "alone" and m.wait.is_empty():
			if o.paid > 0 and players.bodies.has(o.peer):
				Wallet.change(o.peer, o.paid, &"race")
			m.ones.erase(o)
			_tell()
	if m.ones.is_empty():
		_be(m, S.WAIT if not m.wait.is_empty() else S.EMPTY)
	elif left <= 0.0:
		_start(m)


func _start(m: Meet) -> void:
	var c := m.course
	if m.how != "alone":
		if m.task >= 0:
			WorkerThreadPool.wait_for_task_completion(m.task)
			m.task = -1
		if c.line.is_empty():
			c.refine()
		var wins := 0
		for o in m.ones:
			wins = maxi(wins, int((_state.wins as Dictionary).get(Wallet.key_of(o.peer), {}).get(c.id, 0)))
		var best := lerpf(float(c.row.skill[0]), float(c.row.skill[1]), clampf(wins / 6.0, 0.0, 1.0))
		for k in m.wait.size():
			var o := m.wait[k]
			var r: Cars.Row = cars.rows[o.car]
			o.pilot = Racer.new()
			o.pilot.setup(c, cars, r, best - 0.022 * k + _dice.randf_range(-0.01, 0.01), _dice)
			o.pilot.walkers = _on_foot
			o.pilot.go()
			o.pilot.late = 0.15 + _dice.randf() * 0.5
			r.pilot = o.pilot
			m.ones.append(o)
		m.wait.clear()
	m.first = -1.0
	m.deed = _dice.randf_range(8.0, 25.0) if m.how != "alone" and _dice.randf() < float(c.row.heat) else 0.0
	for o in m.ones:
		o.last = cars.rows[o.car].at
		o.still = c.still(0, o.last)
	_rank(m)
	_be(m, S.RUN)
	for o in m.ones:
		if o.peer != 0:
			_word(m, o)
	Events.post(&"race_started", [c.id, m.how, m.ones.size()])


## Once a tick at most, however many of them ask.
func _on_foot() -> Array:
	if _feet_t != Clock.tick_count:
		_feet_t = Clock.tick_count
		_feet = []
		for b: Body in players.everyone().values():
			if b.mode != Body.Mode.RIDE:
				_feet.append(b.at())
	return _feet


func _run(m: Meet, dt: float) -> void:
	var c := m.course
	if m.held and m.t > 7.0:
		_hold_traffic(m, false)
	var busy := false                  # a player is still at it
	var lead := INF
	for o in m.ones:
		if o.out or o.time >= 0.0:
			continue
		var r: Cars.Row = cars.rows.get(o.car)
		if o.peer == 0 and (r == null or not r.npc or r.pilot != o.pilot):
			o.out = true
			if r != null:
				r.keep = false
			continue
		if o.peer != 0:
			if r == null or not players.bodies.has(o.peer) or (players.bodies[o.peer] as Body).health <= 0.0:
				_drop(m, o, "out")
				continue
			var at_wheel := _driven(o.peer) == r
			o.away = 0.0 if at_wheel else o.away + dt
			if o.away > float(table().gone) or Clock.tick_count % 30 == 0 and c.astray(o.gate, r.at) > float(table().far):
				_drop(m, o, "out")
				continue
			busy = true
		if o.gate < c.count() and Course.passes(c.gate(o.gate), o.last, r.at):
			var x := c.gate(o.gate)
			o.gate += 1
			if o.gate == c.count():
				var was := (o.last - x.at).dot(x.dir)
				var now := (r.at - x.at).dot(x.dir)
				_finish(m, o, m.t - dt * now / maxf(now - was, 0.001))
				if o.peer != 0:
					busy = m.ones.any(func(q: One) -> bool: return q.peer != 0 and not q.out and q.time < 0.0)
				continue
			if o.peer != 0:
				_word(m, o)
		o.last = r.at
		o.still = c.still(o.gate, r.at)
		if o.peer != 0:
			lead = minf(lead, o.still)
	_rank(m)
	for o in m.ones:
		if o.peer != 0 or o.out or o.time >= 0.0:
			continue
		if lead < INF:                 # a race is close. The further apart the more
			o.pilot.haste = 1.0 + clampf((o.still - lead) / 260.0, -1.0, 1.0) * 0.07
		if o.pilot.stuck > LOST:
			_help(m, o)
	if m.deed > 0.0:
		m.deed -= dt
		if m.deed <= 0.0 and minds != null:
			for o in m.ones:
				if o.peer != 0 and not o.out:
					minds.deed("street_race", Players.id_of(o.peer), cars.rows[o.car].at)
	if Clock.tick_count % TELL == 0:
		for o in m.ones:
			if o.peer != 0 and not o.out and o.time < 0.0:
				_word(m, o)
	if not busy or m.t > LONGEST or m.first >= 0.0 and m.t > m.first + float(table().over):
		for o in m.ones:
			if o.peer != 0 and not o.out and o.time < 0.0:
				_drop(m, o, "late")
		for o in m.ones:
			if o.peer == 0 and not o.out:
				if o.pilot != null:
					o.pilot.job = Racer.Do.STOP
				_gone.append([o, 0.0])
		m.ones.clear()
		if m.how == "alone":
			_be(m, S.WAIT if not m.wait.is_empty() else S.EMPTY)
		else:
			_be(m, S.OVER)


func _rank(m: Meet) -> void:
	var list := m.ones.filter(func(o: One) -> bool: return not o.out)
	list.sort_custom(func(a: One, b: One) -> bool:
		if a.time >= 0.0 and b.time >= 0.0:
			return a.time < b.time
		if a.time >= 0.0 or b.time >= 0.0:
			return a.time >= 0.0
		return a.still < b.still)
	for k in list.size():
		(list[k] as One).place = k + 1


func _word(m: Meet, o: One) -> void:
	var list := m.ones.filter(func(q: One) -> bool: return not q.out)
	list.sort_custom(func(a: One, b: One) -> bool: return a.place < b.place)
	Net.calls.send(&"race_run", {"id": m.course.id, "go": m.go, "gate": o.gate, "place": maxi(o.place, 1), "of": m.ones.size(), "alone": m.how == "alone",
		"left": m.first + float(table().over) - m.t if m.first >= 0.0 else -1.0, "cars": list.filter(func(q: One) -> bool: return q != o and q.time < 0.0).map(func(q: One) -> int: return q.car)}, o.peer)


func _finish(m: Meet, o: One, s: float) -> void:
	var c := m.course
	o.time = s
	o.still = 0.0
	if m.first < 0.0:
		m.first = s
	_rank(m)
	if o.peer == 0:
		o.pilot.job = Racer.Do.STOP
		return
	var n := m.ones.size()
	var key := Wallet.key_of(o.peer)
	var best: Dictionary = (_state.best as Dictionary).get_or_add(key, {})
	var before := float(best.get(c.id, 0.0))
	if before == 0.0 or s < before:
		best[c.id] = snappedf(s, 0.01)
	var prize := 0
	if m.how == "pot":
		var shares: Array = table().split.get(str(clampi(n, 2, 6)), [1.0])
		if o.place <= shares.size():
			prize = roundi(float(shares[o.place - 1]) * int(c.row.stake) * n / 10.0) * 10
	if m.how != "alone" and o.place == 1:
		var wins: Dictionary = (_state.wins as Dictionary).get_or_add(key, {})
		wins[c.id] = int(wins.get(c.id, 0)) + 1
	if prize > 0:
		Wallet.change(o.peer, prize, &"race")
	Net.calls.send(&"race_done", [c.id, o.place, n, s, before, prize, m.how, Clock.tick_count], o.peer)
	var them := m.ones.filter(func(q: One) -> bool: return q.peer == 0 and not q.out)
	if m.how == "pinks":
		if o.place == 1:
			for q: One in them:
				q.slip = true
				q.paid = o.peer        # whose it is now
				q.pilot.job = Racer.Do.STOP if q.time >= 0.0 else q.pilot.job
			Net.calls.send(&"notice", "THEIR CAR IS YOURS", o.peer)
		else:
			_lose_car(o.peer)
	if not them.is_empty():
		_say((them[_dice.randi() % them.size()] as One).car, "won" if o.place > 1 else ("slip" if m.how == "pinks" else "lost"))
	_welcome(o.peer)
	ended.emit(o.peer, c.id, o.place, s)
	Events.post(&"race_ended", [Players.id_of(o.peer), c.id, o.place, s, prize])


## Out of it: gave up, too far off, out of the car, or too late.
func _drop(m: Meet, o: One, why: String) -> void:
	if o.out:
		return
	o.out = true
	if m.state != S.RUN:
		return
	if m.how == "pinks" and players.bodies.has(o.peer):
		_lose_car(o.peer)
	Net.calls.send(&"race_done", [m.course.id, 0, m.ones.size(), 0.0, 0.0, 0, why, Clock.tick_count], o.peer)
	ended.emit(o.peer, m.course.id, 0, 0.0)


## They raced for it. It stays with whoever sits in it until they get out, but no race starts for them before that.
func _lose_car(peer: int) -> void:
	var key := Wallet.key_of(peer)
	var id := int(theft.own(peer))
	if id == 0:
		return
	theft.give_up(key)
	_state.owed[key] = id
	Net.calls.send(&"notice", "YOUR CAR IS THEIRS", peer)
	_welcome(peer)


## Cars that were lost are fetched once nobody looks.
func _collect() -> void:
	for key: String in (_state.owed as Dictionary).keys():
		var r: Cars.Row = cars.rows.get(int(_state.owed[key]))
		if r != null and (not r.riders.is_empty() or not theft._unseen(r.at)):
			continue
		if r != null:
			security.take_key(key, r.id)
			cars.remove(r.id)
		(_state.owed as Dictionary).erase(key)
		for peer: int in players.bodies:
			if Wallet.key_of(peer) == key:
				_welcome(peer)


## Upside down, or wedged in somewhere: back on the road if nobody sees it, else that was it.
func _help(m: Meet, o: One) -> void:
	var r: Cars.Row = cars.rows[o.car]
	var dead := o.helped > 3 or r.car != null and (not r.car.drivetrain.running or r.car.wheels.filter(func(w: Object) -> bool: return w.flat).size() > 2)    # its race is over
	for back: float in [8.0, -10.0, 24.0, -26.0] if not dead and (theft == null or theft._unseen(r.at)) else []:
		var s := maxf(o.pilot.s - back, 2.0)
		var at := m.course.at(s)
		if _nearest(at) < 60.0 or cars.about.values().any(func(q: Cars.Row) -> bool: return q != r and q.at.distance_squared_to(at) < 40.0):
			continue
		cars.put(r, at + Vector3.UP * (float(Models.row(r.model).shape.ride) + 0.15), Basis.looking_at(m.course.dir(s)).get_rotation_quaternion())
		o.pilot.stuck = 0.0
		o.pilot.s = s
		o.helped += 1
		return
	if o.pilot.stuck > LOST * 2.5 or dead:
		o.out = true
		_let_go(o)


## Behind the finish: they stop, and drive home. Or get out and walk.
func _roll_out(dt: float) -> void:
	for x: Array in _gone.duplicate():
		var o: One = x[0]
		x[1] = float(x[1]) + dt
		var r: Cars.Row = cars.rows.get(o.car)
		if r == null or not r.npc:
			_gone.erase(x)
			if r != null:
				r.keep = false
			continue
		if r.vel.length() > 0.7 and float(x[1]) < 25.0:
			continue
		o.rests += dt
		if o.rests < 0.8:
			continue
		_gone.erase(x)
		if not o.slip:
			_let_go(o)
			continue
		o.pilot = null
		r.keep = false
		r.used = Clock.game_s
		r.owner = -1
		r.whose = false
		cars.bail(r)
		cars.adopt(r)
		if players.bodies.has(o.paid):
			security.give_key(o.paid, r.id)
