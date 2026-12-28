extends "res://tools/tests/traffic_rules_test.gd"
## Street races (src/races/): the courses, who waits where, what it costs, one of them round a whole lap by itself, a race with the
## pot, one for the cars, one against the clock, giving up, somebody taking a car at the line, and a guest in one.

const Races := preload("res://src/races/races.gd")
const Course := preload("res://src/races/course.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Racer := preload("res://src/races/racer.gd")
const Pilot := preload("res://src/vehicles/pilot.gd")
const HEARD_IT := "user://tests/races.json"
const ID := "front"

var races: Races
var ends: Array = []


func _name_() -> String:
	return "RACES"


func _parts() -> Array:
	races = play.races
	races.ended.connect(func(peer: int, id: String, place: int, s: float) -> void: ends.append([peer, id, place, s]))
	Wallet.change(1, 1000 - Wallet.has(1), &"test")
	return [["course", _course], ["meet", _meet], ["lap", _lap], ["start", _starts], ["clear", _clear], ["apart", _apart], ["pot", _pot], ["pinks", _pinks], ["clock", _alone_], ["quit", _quit], ["tame", _tame], ["steal", _steal_one], ["guest", _guest_races]]


func _meeting() -> Races.Meet:
	return races.meets[ID]


## Us in a car of our own on the line, k places back.
func _at_line(model := "sleet", s := 40.0) -> Cars.Row:
	var c := _meeting().course
	if me.mode == Body.Mode.RIDE:
		await _hop_out()
		await _wait(0.3)
	await _go_to(c.at(s) + c.dir(s).cross(Vector3.UP) * -8.0)
	for r: Cars.Row in play.cars.rows.values():
		if not r.npc and (r.at.distance_to(c.at(s)) < 5.0 or r.at.distance_to(c.at(s)) < 80.0 and not r.whose and r.riders.is_empty()):      # what the parts before left on the road, too
			play.cars.remove(r.id)
	var d := c.dir(s)
	var r: Cars.Row = play.cars.add(model, 3, c.at(s), atan2(-d.x, -d.z))
	r.used = Clock.game_s
	me._get_in(r.id, 0)
	await _when(func() -> bool: return me.way_t >= 1.0 and r.car != null and play.cars.mine() == r, 6.0)
	await _wait(0.5)
	return r


## Stopped first: over the line it still does 100 km/h, and jumping out of that kills in some runs.
func _hop_out() -> void:
	play.cars.read_drive = Callable()
	var r: Cars.Row = play.cars.mine()
	if r != null and r.vel.length() > 1.0:
		play.cars.put(r, r.at, r.q)
		await _wait(0.2)
	await _press(Cmd.B.ENTER)
	await _when(func() -> bool: return me.mode != Body.Mode.RIDE, 3.0)


func _clean() -> void:
	var m := _meeting()
	for o in m.wait + m.ones:
		if o.peer == 0:
			play.cars.remove(o.car)
	m.wait.clear()
	m.ones.clear()
	for x: Array in races._gone:
		play.cars.remove(x[0].car)
	races._gone.clear()
	races._be(m, Races.S.EMPTY)
	races.run = {}
	ends.clear()
	play.police._clean(Players.id_of(1))      # one is wanted after a race through town, and nobody races with police about


func _course() -> void:
	check(races.meets.size() == 1, "this map has the roads of one of them")
	var c := _meeting().course
	check(c.loop and c.laps == 2 and c.gates.size() > 5, "%d gates round %d m" % [c.gates.size(), int(c.length)])
	var t0 := Time.get_ticks_msec()
	c.refine()
	check(c.line.size() == c.way.size(), "a fast line all the way round, in %d ms" % (Time.get_ticks_msec() - t0))
	var most := 0.0
	for i in c.way.size():
		most = maxf(most, c.line[i].distance_to(c.at(c.near(c.line[i], i * Course.STEP))) - c.room[i])
	check(most < 0.6, "it stays on the road (%.1f)" % most)
	var n := 0
	var last := c.at(Course.GRID - 10.0)
	var s := Course.GRID - 10.0
	while n < c.count() and s < c.total() + 200.0:
		s += 1.3
		var here := c.at(s)
		n += int(Course.passes(c.gate(n), last, here))
		last = here
	check(n == c.count() and absf(s - Course.GRID - c.total()) < 6.0, "driving it passes %d gates in order (%d m)" % [n, int(s)])
	check(not Course.passes(c.gate(0), c.gate(0).at + c.gate(0).dir * 2.0, c.gate(0).at - c.gate(0).dir * 2.0), "not backwards")
	check(c.still(0, c.start()) > c.still(1, c.gate(0).at) and c.still(c.gates.size(), c.gate(0).at) > c.still(c.count() - 1, c.gate(0).at), "less and less to go")
	check(c.near(c.at(c.length + 90.0), c.length + 70.0) > c.length + 85.0, "a second lap goes on where the first ended")
	for id: String in Races.table().courses:
		var row: Dictionary = Races.table().courses[id]
		check((row.field as Array).all(func(x: String) -> bool: return Cars.Models.rows.has(x)) and int(row.stake) > 0 and (row.map as Array).has("halloway"), "%s: cars that exist, on the big map" % id)


func _meet() -> void:
	races.fill(ID)
	var m := _meeting()
	check(m.state == Races.S.WAIT and m.wait.size() >= 2, "%d of them wait" % m.wait.size())
	var c := m.course
	var fine := m.wait.all(func(o: Races.One) -> bool:
		var r: Cars.Row = play.cars.rows[o.car]
		return r.npc and r.at.distance_to(c.start()) < 45.0)
	check(fine, "behind the line, somebody in each")
	var r := await _at_line("wren", 20.0)
	check(races.grid(r) == ID, "we stand there too")
	var list := races.offers(ID, me)
	check(list.map(func(x: Array) -> String: return x[0]) == ["pot", "alone"], "for money or against the clock (%s)" % [list])
	await _wait(1.0)
	note("on screen: %s" % [play.hud.prompts.shown()])
	var had := Wallet.has(1)
	Wallet.change(1, 50 - had, &"test")
	races.ask(ID, "pot")
	await _wait(0.2)
	check(m.state == Races.S.WAIT and Wallet.has(1) == 50, "not without the money")
	Wallet.change(1, 950, &"test")
	races.ask(ID, "pot")
	await _wait(0.2)
	check(m.state == Races.S.SOON and Wallet.has(1) == 1000 - int(c.row.stake) and races.until() < 9.0, "in, %.1f s to go" % races.until())
	await _hop_out()
	await _when(func() -> bool: return m.state == Races.S.WAIT, 3.0)
	check(m.state == Races.S.WAIT and Wallet.has(1) == 1000, "out again before it starts: the money is back")
	_clean()


## One of them by itself, against its own ideas of how fast it should be.
func _lap() -> void:
	var c := _meeting().course
	if c.line.is_empty():
		c.refine()
	await _go_to(c.at(80.0) + c.dir(80.0).cross(Vector3.UP) * -9.0)
	_no_cars_of_ours(c)
	for model: String in ["wren", "sleet", "vandal"] if OS.get_environment("MODEL") == "" else [OS.get_environment("MODEL")]:
		var x := c.slot(0, 4.0)
		var r: Cars.Row = play.cars.add(model, 1, x.origin, atan2(-c.dir(40.0).x, -c.dir(40.0).z))
		r.npc = true
		r.keep = true
		var p := Racer.new()
		p.setup(c, play.cars, r, 0.95, Game.state.rng.stream("test"))
		p._next = 999.0
		r.pilot = p
		await _wait(1.0)
		var wet := float(OS.get_environment("WET")) if OS.get_environment("WET") != "" else 0.45
		Underfoot.wetness = wet
		p.go()
		var most := 0.0
		var sum := 0.0
		var n := 0
		var fast := 0.0
		var cut := {}
		var t := 0.0
		while p.s < (c.length + Course.GRID if OS.get_environment("TRACE") == "" else 790.0) and t < 130.0 and p.stuck < 5.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			play.weather.wet = wet
			Underfoot.wetness = wet
			most = maxf(most, p.off)
			sum += p.off
			n += 1
			fast = maxf(fast, r.vel.length())
			for i in 4:                # a tire that goes: where, and from how hard a knock
				var w: Object = r.car.wheels[i] if r.car != null else null
				if w != null and (w.leak > 0.0 or w.flat) and not cut.has(i):
					cut[i] = true
					note("%s tire %d goes: leak %.1f, struck %.1f, at %s, s %d, off %.1f, %.0f m/s, on %s, parts %s" % [model, i, w.leak, w.struck, r.at.snapped(Vector3.ONE * 0.1), p.s, p.off, r.vel.length(), w.surface, "".join(range(12).map(func(q: int) -> String: return str(r.shape.part(q)))) if r.shape != null else "-"])
			if p.stuck > 1.0 and n % 60 == 0:
				note("%s stuck %.1f at %s (s %d, off %.1f, tires %s): touches %s, near %s" % [model, p.stuck, r.at.round(), p.s, p.off, r.car.wheels.map(func(w: Object) -> bool: return w.flat), r.car.get_colliding_bodies().map(func(b: Node) -> String: return "%s %s %s" % [b.name, b.global_position.round(), b.get_meta(&"prop", -1)]), play.cars.rows.values().filter(func(q: Cars.Row) -> bool: return q != r and q.at.distance_to(r.at) < 14.0).map(func(q: Cars.Row) -> String: return "%s %s v %.0f npc %s" % [q.model, q.at.round(), q.vel.length(), q.npc])])
			if n % 480 == 0 or OS.get_environment("TRACE") != "" and n % 12 == 0 and p.s > 700.0 and p.s < 790.0:
				note("%s s %d v %.0f of %.0f, off %.1f, want %.1f limit %.0f, thr %.1f br %.1f st %.2f fwd %.0f rpm %.0f g %d x %.1f z %.1f yaw %.0f slip %.1f aside %.1f room %.1f" % [model, p.s, r.vel.length(), p._v(p.s), p.off, p._want, p._limit, r.car.throttle_input, r.car.brake_input, r.car.steer_input, r.car.speed, r.car.rpm(), r.car.gear_now(), r.at.x, r.at.z, rad_to_deg(r.q.get_euler().y), r.vel.dot(r.xf().basis.x), p._aside(p.s), c.room_at(p.s)])
		check(p.s >= c.length + Course.GRID, "%s: a lap in %.1f s, up to %.0f m/s, %.1f m off its line on average, %.1f at most, stuck %.1f" % [model, t, fast, sum / maxf(n, 1.0), most, p.stuck])
		check(sum / maxf(n, 1.0) < 1.2 and most < 6.0, "and on the road")
		p = null
		play.cars.remove(r.id)
		await _wait(0.2)


## Those the tests before left standing in the road.
func _no_cars_of_ours(c: Course) -> void:
	for r: Cars.Row in play.cars.rows.values():
		if not r.npc and r.at.distance_to(c.at(40.0)) < 70.0 and absf((r.at - c.at(40.0)).dot(c.dir(40.0).cross(Vector3.UP))) < 3.5:
			play.cars.remove(r.id)


## Several of them off the line at once, again and again: nobody ends up in the scenery.
func _starts() -> void:
	var c := _meeting().course
	c.refine()
	await _go_to(c.at(80.0) + c.dir(80.0).cross(Vector3.UP) * -9.0)
	var row: Dictionary = c.row
	row.day = 4
	_no_cars_of_ours(c)
	for n in 6:
		races.fill(ID)
		await _wait(1.2)
		var m := _meeting()
		var worst := 1.0
		var off := 0.0
		for o in m.wait:
			var r: Cars.Row = play.cars.rows[o.car]
			o.pilot = Racer.new()
			o.pilot.setup(c, play.cars, r, 0.95, Game.state.rng.stream("test"))
			o.pilot.go()
			r.pilot = o.pilot
		var t := 0.0
		while t < 6.0:
			await _wait(0.1)
			t += 0.1
			for o in m.wait:
				var r: Cars.Row = play.cars.rows[o.car]
				worst = minf(worst, r.xf().basis.y.y)
				off = maxf(off, o.pilot.off)
				if r.xf().basis.y.y < 0.9 or OS.get_environment("TRACE") == str(n):
					note("%d %.1f %s at %s v %s up %.2f off %.1f st %.2f thr %.1f want %.1f lim %.0f" % [n, t, r.model, r.at, r.vel.round(), r.xf().basis.y.y, o.pilot.off, r.car.steer_input, r.car.throttle_input, o.pilot._want, o.pilot._limit])
		var got := m.wait.map(func(o: Races.One) -> int: return int(o.pilot.s))
		if got.min() < 50:
			for o in m.wait:
				var r: Cars.Row = play.cars.rows[o.car]
				note("%s at %s: %s" % [r.model, r.at.round(), play.cars.rows.values().filter(func(q: Cars.Row) -> bool: return q != r and q.at.distance_to(r.at) < 14.0).map(func(q: Cars.Row) -> String: return "%s %s npc %s car %s" % [q.model, q.at.round(), q.npc, q.car != null])])
		check(worst > 0.95 and off < 7.0 and got.min() > 50, "%d of them get away: at %s after 6 s, %.1f m off at most" % [m.wait.size(), got, off])
		_clean()
	row.day = 2


## We drive like they do, only better or worse.
func _drives_us(r: Cars.Row, skill: float) -> void:
	var p := Racer.new()
	p.setup(_meeting().course, play.cars, r, skill, Game.state.rng.stream("test"))
	p._next = 999.0
	p.go()
	_ours = p
	_wheel = Wheelman.new()
	_wheel.process_physics_priority = -7     # after the keys, before the car
	_wheel.turn = func() -> void:
		if races.racing() and r.car != null and play.cars.mine() == r:
			p.drive(r.car, 1.0 / 60.0)
	add_child(_wheel)


var _wheel: Wheelman = null
var _ours: Racer = null

class Wheelman extends Node:
	var turn: Callable
	func _physics_process(_dt: float) -> void:
		turn.call()


var _seen_at: Dictionary = {}
var _flung := 0


func _sane() -> void:
	if _flung >= 1000:
		return
	var near: Dictionary = play.people.crowd.near
	for id: int in near:
		var p = near[id]
		for i: int in p._at.size():
			if not (p._at[i] as Vector3).is_finite() or not (p._g[i] as Basis).is_finite():
				_flung += 1000
				note("BROKEN %d bone %d at %s g %s sway %s swayv %s went %s pull %s spun %s t %s v %s hips %s off %s doll %s" % [id, i, p._at, p._g[i], p._sway, p._swayv, p._went, p._pull, p._spun, p.transform, p._v, p._hips, p._off, p.doll])
				var row = play.cars.rows.values().filter(func(q: Cars.Row) -> bool: return q.at.distance_to(p.global_position) < 4.0).map(func(q: Cars.Row) -> String: return "%s v %s spin %s steer %s" % [q.model, q.vel, q.spin, q.car.steer_input if q.car != null else 0.0])
				note("BROKEN near %s" % [row])
				return


func _watch() -> void:
	_sane()
	for x: Cars.Row in play.cars.rows.values():
		if x.car == null or x.at.distance_to(_meeting().course.start()) > 80.0:
			continue
		var was: Array = _seen_at.get(x.id, [])
		_seen_at[x.id] = [x.car.global_position, x.car.linear_velocity, x.car.freeze, x.car.asleep, x.q]
		if was.is_empty() or _flung > 12 or x.car.linear_velocity.distance_to(was[1]) < 25.0:
			continue
		_flung += 1
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.4, 2.0, 5.2)
		q.shape = box
		q.transform = Transform3D(Basis(was[4] as Quaternion), (was[0] as Vector3) + Vector3.UP * 0.5)
		q.collision_mask = 0xffffffff
		var near: Array = x.car.get_world_3d().direct_space_state.intersect_shape(q, 20).map(func(h: Dictionary) -> String: return "%s %s" % [h.collider, (h.collider as Node3D).global_position if h.collider is Node3D else null])
		note("FLUNG %s %s was %s now v %s frozen %s near %s" % [Clock.tick_count, x.model, was, x.car.linear_velocity, x.car.freeze, near])


## A car whose numbers came apart has a new body where it was, and nothing else caught it.
func _apart() -> void:
	var c := _meeting().course
	await _go_to(c.at(80.0) + c.dir(80.0).cross(Vector3.UP) * -9.0)
	var d := c.dir(70.0)
	var r: Cars.Row = play.cars.add("sleet", 2, c.at(70.0), atan2(-d.x, -d.z))
	await _when(func() -> bool: return r.car != null, 5.0)
	await _wait(1.5)
	r.car.wake()
	await _wait(0.1)
	var stood := r.at
	var was := r.car
	r.car.linear_velocity = Vector3(NAN, 0.0, 0.0)
	await _wait(1.0)
	check(r.car != null and r.car != was and r.car.global_position.is_finite() and r.at.is_finite() and r.at.distance_to(stood) < 0.5, "a car that came apart is whole again where it stood")
	play.cars.remove(r.id)


## Whoever waits at the curb leaves room for a bus to go by.
func _clear() -> void:
	for id: String in races.meets:
		var c: Course = races.meets[id].course
		var least := INF
		var width := 0.0
		for k in 5:
			var x := c.slot(k, c.edge_at(play.town.graph, Course.GRID) - 1.0 - 0.35)
			width = c.edge_at(play.town.graph, Course.GRID) * 2.0
			for p in play.town.traffic.ways.lanes:
				var s: float = p.nearest(x.origin)
				var q: Vector3 = p.at(s)[0]
				if absf(q.y - x.origin.y) < 3.0:
					least = minf(least, Vector2(q.x - x.origin.x, q.z - x.origin.z).length())
		note("%s: road %.1f wide, nearest lane %.2f m from the middle of a waiting car, so %.2f m between it and a bus" % [id, width, least, least - 1.0 - 1.22])


func _pot() -> void:
	var laps := _meeting().course
	if OS.get_environment("LAPS") == "":              # one is enough here: it takes minutes
		var short: Dictionary = laps.row.duplicate()
		short.laps = 1
		_meeting().course = Course.make(play.town.graph, ID, short)
	races.fill(ID)
	var m := _meeting()
	var n := m.wait.size()
	var r := await _at_line(OS.get_environment("MODEL") if OS.get_environment("MODEL") != "" else "sleet", 41.0)
	Wallet.change(1, 1000 - Wallet.has(1), &"test")
	_drives_us(r, 0.97)
	var w := Wheelman.new()
	w.process_physics_priority = 100
	w.turn = _watch
	add_child(w)
	races.ask(ID, "pot")
	var stood := r.at
	var got: bool = await _when(func() -> bool: return races.racing(), 14.0)
	check(got and m.state == Races.S.RUN and r.at.distance_to(stood) < 0.6, "green, and nobody moved before that (%.2f m)" % r.at.distance_to(stood))
	check(int(races.run.of) == n + 1, "%d in it" % int(races.run.of))
	var places: Dictionary = {}
	var t := 0.0
	while races.racing() and t < 260.0:
		await _wait(0.5)
		t += 0.5
		if OS.get_environment("TRACE") != "" and t > float(OS.get_environment("TRACE")):
			for q in m.ones:
				var x: Cars.Row = play.cars.rows[q.car]
				var d: Racer = q.pilot if q.pilot != null else _ours
				note("%.1f %s s %d v %.0f/%.0f off %.1f sh %.1f want %.1f lim %.0f thr %.1f br %.1f st %.2f still %.1f back %.1f x %.0f z %.0f yaw %.0f up %.1f" % [t, x.model, d.s, x.vel.length(), d._v(d.s), d.off, d._shift, d._want, d._limit, x.car.throttle_input, x.car.brake_input, x.car.steer_input, d._still, d._back, x.at.x, x.at.z, rad_to_deg(x.q.get_euler().y), x.xf().basis.y.y])
		if _ours.stuck > 9.0:          # we can't get out and push either
			var s := maxf(_ours.s - 8.0, 2.0)
			play.cars.put(r, m.course.at(s) + Vector3.UP * 0.6, Basis.looking_at(m.course.dir(s)).get_rotation_quaternion())
			_ours.stuck = 0.0
			_ours.s = s
			note("%.0f set back on the road" % t)
		if races.racing():
			places[int(races.run.place)] = true
			for q in m.ones:
				var x: Cars.Row = play.cars.rows.get(q.car)
				var d: Racer = q.pilot if q.pilot != null else _ours
				if x != null and d != null and d.stuck > 1.0 and fmod(t, 2.0) == 0.0:
					note("%.0f STUCK %s s %d v %.1f off %.1f lim %.0f thr %.1f br %.1f g %d st %.2f still %.1f back %.1f at %s yaw %.0f up %.1f sel %d run %s rpm %.0f fuel %.0f no %s hand %s near %s" % [t, x.model, d.s, x.car.speed, d.off, d._limit, x.car.throttle_input, x.car.brake_input, x.car.gear_now(), x.car.steer_input, d._still, d._back, x.at.round(), rad_to_deg(x.q.get_euler().y), x.xf().basis.y.y, x.car.selector, x.car.drivetrain.running, x.car.rpm(), x.car.fuel_l, x.car.drivetrain.no_start, [x.car.handbrake_input, x.car.clamped, x.car.cold, x.car.freeze, x.car.driven], play.cars.about.values().filter(func(o: Cars.Row) -> bool: return o != x and o.at.distance_to(x.at) < 9.0).map(func(o: Cars.Row) -> String: return "%s %s %s" % [o.model, o.at.round(), o.npc])])
			if int(t) % 15 == 0 and t == floorf(t):
				note("%.0f s: gate %d place %d of %d, v %.0f; %s" % [t, int(races.run.gate), int(races.run.place), int(races.run.of), r.vel.length(), m.ones.map(func(o: Races.One) -> String: return "%d/%d%s" % [o.gate, int(o.still), " stuck %.0f" % o.pilot.stuck if o.pilot != null and o.pilot.stuck > 1.0 else ""])])
	_wheel.queue_free()
	w.queue_free()
	check(_flung == 0, "no car was thrown about, and nobody's body came apart")
	check(ends.size() == 1 and int(ends[0][2]) > 0, "over the line (%s), places on the way %s" % [ends, places.keys()])
	if ends.is_empty():
		return
	var shares: Array = Races.table().split[str(n + 1)]
	var place := int(ends[0][2])
	var due := roundi(float(shares[place - 1]) * 200 * (n + 1) / 10.0) * 10 if place <= shares.size() else 0
	check(Wallet.has(1) == 800 + due, "place %d pays $%d" % [place, due])
	check(float(races.mine.best[ID]) > 30.0 and int(races.mine.wins.get(ID, 0)) == int(place == 1), "it is written down (%s)" % [races.mine])
	check(m.state == Races.S.OVER, "over for everybody")
	got = await _when(func() -> bool: return races._gone.is_empty(), 40.0)
	check(got, "the others drive off")
	_clean()
	m.course = laps


func _pinks() -> void:
	var row: Dictionary = _meeting().course.row
	row.pinks = true
	row.day = 1
	for win: bool in [true, false]:
		races.fill(ID)
		var r := await _at_line("sleet", 41.0)
		play.theft.make_own(1, r)
		await _wait(0.3)
		check(races.offers(ID, me).any(func(x: Array) -> bool: return x[0] == "pinks"), "our own car: we can put it up")
		var m := _meeting()
		var theirs: int = m.wait[0].car
		races.ask(ID, "pinks")
		await _wait(0.3)
		check(m.state == Races.S.SOON and m.how == "pinks", "keys on the hood")
		play.cars.read_drive = Callable()
		await _when(func() -> bool: return races.racing(), 10.0)
		var me_: Races.One = m.ones.filter(func(o: Races.One) -> bool: return o.peer == 1)[0]
		var them: Races.One = m.ones.filter(func(o: Races.One) -> bool: return o.peer == 0)[0]
		if win:
			races._finish(m, me_, 60.0)
			var got: bool = await _when(func() -> bool: return play.cars.rows.has(theirs) and not (play.cars.rows[theirs] as Cars.Row).npc, 40.0)
			var x: Cars.Row = play.cars.rows[theirs]
			check(got and me.keys.has(theirs) and x.owner == -1 and Game.state.entities.has(theirs), "they get out, the key is ours")
			check(int(play.theft.own(1)) == r.id, "ours still is")
			play.cars.remove(theirs)
		else:
			them.time = 50.0
			races._finish(m, me_, 60.0)
			check(int(play.theft.own(1)) == 0 and int(races.mine.owed) == r.id and races.offers(ID, me).is_empty(), "lost: not ours any more, and no race before it is handed over")
			await _hop_out()
			await _wait(0.5)
			await _go_to(_meeting().course.at(600.0) + Vector3(0, 0, 6))
			var got: bool = await _when(func() -> bool: return not play.cars.rows.has(r.id), 8.0)
			check(got and int(races.mine.owed) == 0, "it is fetched once we are gone")
		_clean()
	row.erase("pinks")
	row.day = 2


func _alone_() -> void:
	var r := await _at_line("raijin", 41.0)
	check(races.offers(ID, me).map(func(x: Array) -> String: return x[0]) == ["alone"], "nobody there: only the clock")
	var had := Wallet.has(1)
	races.ask(ID, "alone")
	await _when(func() -> bool: return races.racing(), 12.0)
	var c := _meeting().course
	check(races.racing() and bool(races.run.alone), "against the clock")
	await _wait(0.6)
	check(play.lookout.way.size() > 20 and play.lookout.left > 800.0, "the way is on the map (%d m)" % int(play.lookout.left))
	var line := c.at(Course.GRID)
	for n in c.count():                # carried round it
		var x := c.gate(n)
		play.cars.put(r, x.at - x.dir * 3.0 + Vector3.UP * 0.5, Basis.looking_at(x.dir).get_rotation_quaternion())
		await _wait(0.12)
		r.car.linear_velocity = x.dir * 25.0
		await _wait(0.3)
	check(ends.size() == 1 and int(ends[0][2]) == 1 and Wallet.has(1) == had, "round it, for nothing but the time (%s)" % [ends])
	check(line.distance_to(r.at) < 80.0, "back at the line")
	_clean()


func _quit() -> void:
	races.fill(ID)
	var r := await _at_line("sleet", 41.0)
	races.ask(ID, "pot")
	await _when(func() -> bool: return races.racing(), 14.0)
	note("quit: racing %s, state %d, wait %d, cash %d, driven %s, stands %s, v %.1f, in %s, heat %s" % [races.racing(), _meeting().state, _meeting().wait.size(), Wallet.has(1), races._driven(1) != null, races.stands(ID, r), r.vel.length(), races.in_race(1), play.police.heat_of(1)])
	races.ask(ID, "out")
	await _wait(0.3)
	check(not races.racing() and ends.size() == 1 and int(ends[0][2]) == 0, "we can give up (racing %s, %s)" % [races.racing(), ends])
	_clean()
	await _at_line("sleet", 41.0)
	races.ask(ID, "alone")
	await _when(func() -> bool: return races.racing(), 14.0)
	await _hop_out()
	var got: bool = await _when(func() -> bool: return not races.racing(), 16.0)
	check(got and int(ends[0][2]) == 0, "or just walk away")
	_clean()
	check(r != null, "")


## A car that the physics shoots off goes on as if nothing had been.
func _tame() -> void:
	var r := await _at_line("sleet", 41.0)
	var d := _meeting().course.dir(41.0)
	r.car.linear_velocity = d * 20.0
	await _wait(0.2)
	var body := r.car
	var at := r.at
	var v := r.vel.length()
	note("tame: about %s" % [play.cars.rows.values().filter(func(q: Cars.Row) -> bool: return q != r and q.at.distance_to(r.at) < 14.0).map(func(q: Cars.Row) -> String: return "%s %s used %s whose %s npc %s" % [q.model, (q.at - r.at).round(), q.used, q.whose, q.npc])])
	r.car.linear_velocity = Vector3(-12312.0, 242.0, 12716.0)
	await _wait(0.2)
	check(r.car == body and r.at.distance_to(at) < 8.0 and absf(r.vel.length() - v) < 5.0, "shot off, and still in its lane (%.1f m on, %.1f m/s, before that %.1f)" % [r.at.distance_to(at), r.vel.length(), v])
	note("tame: %.1f m on, %.1f m/s, before that %.1f" % [r.at.distance_to(at), r.vel.length(), v])
	for k in 8:                        # it can't be helped
		if r.car != null:
			r.car.linear_velocity = Vector3(0.0, 9000.0, 0.0)
		await get_tree().physics_frame
	await _wait(1.0)
	check(r.car != null and r.at.distance_to(at) < 40.0 and r.vel.length() < 25.0, "again and again: it stays here all the same (%.1f m)" % r.at.distance_to(at))
	_clean()


func _steal_one() -> void:
	races.fill(ID)
	var m := _meeting()
	var n := m.wait.size()
	var theirs: Cars.Row = play.cars.rows[m.wait[0].car]
	var out_ := theirs.xf() * (Cars.Models.seats(theirs.model)[0].out as Vector3)
	await _go_to(out_)
	play.cars.bail(theirs)
	var got: bool = await _when(func() -> bool: return m.wait.is_empty(), 3.0)
	check(got and m.state == Races.S.OVER and n > 1, "one of them loses the car: the others don't stay")
	_clean()
	play.cars.remove(theirs.id)        # it stands where one of the next will


## A friend at our place in the race: the same lights, their own place, and nobody rolls before it is green.
func _guest_races() -> void:
	DirAccess.remove_absolute(HEARD_IT)
	check(Game.host() == OK, "the district can be hosted")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tools/tests/races_test.tscn", "--", "joins"])
	var got: bool = await _when(func() -> bool: return play.players.bodies.has(2), 40.0)
	if not got:
		OS.kill(pid)
		check(false, "the guest gets in")
		return
	races.fill(ID)
	Wallet.change(1, 1000 - Wallet.has(1), &"test")
	Wallet.change(2, 1000 - Wallet.has(2), &"test")
	var ours := await _at_line("sleet", 24.0)
	var c := _meeting().course
	var d := c.dir(40.0)
	var r: Cars.Row = play.cars.add("raijin", 2, c.at(40.0), atan2(-d.x, -d.z))
	r.used = Clock.game_s
	var b: Body = play.players.bodies[2]
	b.put(c.at(40.0) + d.cross(Vector3.UP) * -4.0 + Vector3.UP * 0.2)
	await _wait(1.0)
	b._get_in(r.id, 0)
	var m := _meeting()
	got = await _when(func() -> bool: return m.ones.any(func(o: Races.One) -> bool: return o.peer == 2), 25.0)
	check(got and Wallet.has(2) == 800, "the guest puts the money down")
	check(races.until() == INF and races.offers(ID, me).size() == 1, "and we can come along")
	races.ask(ID, "pot")
	await _wait(0.3)
	check(races.until() < 20.0 and m.ones.size() == 2, "%.0f s to go for both" % races.until())
	await _when(func() -> bool: return m.state == Races.S.RUN, 30.0)
	var early := r.at.distance_to(c.at(40.0))
	check(early < 1.5, "the guest's foot is down, the car stands (%.2f m)" % early)
	check(int(races.run.get("of", 0)) == m.ones.size() and m.ones.size() >= 4, "%d in it" % m.ones.size())
	await _until(func() -> bool: return FileAccess.file_exists(HEARD_IT), 50.0)
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(HEARD_IT))
	OS.kill(pid)
	note("guest: %s" % JSON.stringify(x))
	check(x is Dictionary and int(x.gate) >= 1 and int(x.of) == m.ones.size(), "the guest gets through a gate")
	check(x is Dictionary and int(x.cars) >= 2 and float(x.way) > 300.0, "sees who else is in it, and the way")
	check(x is Dictionary and float(x.spread) < 0.35, "green at the same moment (%.2f s)" % float(x.spread) if x is Dictionary else "")
	check(ours != null and x is Dictionary and x.done, "and hears that it is over for them")
	_clean()


func _guest() -> void:
	get_tree().current_scene = null
	Engine.max_fps = 60
	Net.sim_lag = 0.075
	Net.sim_loss = 0.02
	Net.join("127.0.0.1")
	await _until(func() -> bool: return _up(), 25.0)
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return cmd
	me = play.players.mine()
	races = play.races
	var out := {"gate": -1, "of": 0, "cars": 0, "way": 0.0, "spread": 9.0, "done": false}
	await _when(func() -> bool: return play.cars.mine() != null and races.grid(play.cars.mine()) == ID and races.offers(ID, me).size() > 1, 40.0)
	note("guest at the line: ride %d mine %s grid %s word %s" % [me.ride, play.cars.mine() != null, races.grid(play.cars.mine()), races.word])
	play.drive.holds = races.holds
	play.cars.read_drive = func(c: Racer.Car) -> Dictionary:
		var on := races.racing()
		var x := {"steer": 0.0, "throttle": 1.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": true} if on or races.holds() else {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 1.0, "clutch": 0.0, "keys": true}
		if races.holds():
			x.merge(play.drive.held(c, x), true)
		return x
	await _wait(1.0)
	races.ask(ID, "pot")
	await _when(func() -> bool: return races.racing(), 40.0)
	out.spread = absf(Clock.tick_count - int(races.run.get("go", 0))) * Clock.DT
	await _when(func() -> bool: return races.racing() and int(races.run.get("gate", 0)) >= 1, 25.0)
	await get_tree().process_frame
	out.gate = int(races.run.get("gate", -1))
	out.of = int(races.run.get("of", 0))
	out.cars = (races.run.get("cars", []) as Array).size()
	out.way = play.lookout.left
	races.ask(ID, "out")
	await _when(func() -> bool: return not races.racing(), 4.0)
	out.done = not races.racing() and not races.done.is_empty()
	var f := FileAccess.open(HEARD_IT + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	DirAccess.rename_absolute(HEARD_IT + ".tmp", HEARD_IT)
	await _wait(2.0)
	get_tree().quit()
