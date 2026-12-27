extends RefCounted
## How a chase is driven, above what one car does by itself (src/police/chaser.gd): who follows, who goes beside, who is sent
## ahead with spikes or to stand across the road, when they call it off, the helicopter and the dog. What an agency may use at
## which heat is its `ladder` in data/police/agencies.json:
##
##   follow     behind them, and a nudge
##   box        beside and in front, slower and slower
##   pit        into a rear corner, so that they turn round: only where the policy says it is safe
##   spikes     a strip across the road ahead, pulled back once they are over it
##   block      cars across the road ahead
##   perimeter  once they are out of sight: cars at the corners round the place
##   dog        after somebody who runs
##   heli       eyes from above; a roof, a bridge or bad weather is all that helps
##
## Host only, but for the strips: a tire goes flat on the machine that has the car's physics, so every machine knows them.

const Book := preload("res://src/police/book.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Players := preload("res://src/actors/players.gd")
const Streets := preload("res://src/roads/streets.gd")
const Ways := preload("res://src/traffic/ways.gd")
const Memory := preload("res://src/pop/memory.gd")
const Case := Book.Case
const EVERY := 8                   # ticks between two thoughts
const AHEAD := [190.0, 280.0, 390.0, 520.0, 680.0]      # m up the road for a strip or a roadblock: the nearest that somebody makes
const STRIP := 40.0                # s one lies there at most
const SWING := 1.5                 # s a car takes to stand across
const CUT := 5.0                   # psi/s
const FLIES := 46.0                # m/s
const HIGH := 74.0                 # m above the street
const EYES := 190.0                # m it can make somebody out from
const FUEL := 260.0                # s
const RUNS := 8.6                  # m/s, a dog
const BITES := 1.3                 # m

var police: Node
var strips: Dictionary = {}        # on every machine: number -> [at, yaw, half its width]
var heli: Dictionary = {}          # {at, vel, look, case, force, left: s of fuel, away}, or empty
var dog: Dictionary = {}           # {at, id: whom it is after, unit, rest: s, still}, or empty
var air: Dictionary = {}           # on every machine, for the view: {at, look, vel, fresh: tick it was said}, or empty
var hound: Dictionary = {}         # the same: {at, yaw, runs, fresh}
var used: Dictionary = {}          # for tests: tactic -> how often
var _next := 1
var _said: Dictionary = {}         # what went over the radio -> when
var _wait: Dictionary = {}         # case -> s until the next strip or block may be laid
var _since: Dictionary = {}        # case -> s of chase, without a break of more than a few seconds


func ladder(c: Case) -> Array:
	var all: Array = police.forces[c.force].row.get("ladder", [["follow"]])
	var out: Array = []
	for i in mini(c.level, all.size()):
		out.append_array(all[i])
	return out


## At any heat.
func has(f: RefCounted, what: String) -> bool:
	return (f.row.get("ladder", []) as Array).any(func(l: Array) -> bool: return l.has(what))


func may(c: Case, what: String) -> bool:
	return ladder(c).has(what)


func _use(what: String) -> void:
	used[what] = int(used.get(what, 0)) + 1


## The game is over.
func leave() -> void:
	police = null
	heli = {}
	dog = {}
	strips = {}
	_wait.clear()
	_since.clear()


## A unit is no more.
func gone(u: RefCounted) -> void:
	if int(u.hold.get("strip", 0)) != 0:
		_pull_in(int(u.hold.strip))
	u.hold = {}
	if not dog.is_empty() and dog.unit == u:
		dog = {}
		_tell_dog()


# ---------------------------------------------------------------------------------------------------------- every tick
func tick(dt: float) -> void:
	_fly(dt)
	_hunt(dt)
	if Clock.tick_count % EVERY != 0:
		return
	var now: float = police.now()
	var span := EVERY * Clock.DT
	for c: Case in police.cases():
		_wait[c] = float(_wait.get(c, 4.0)) - span
		if c.state == Book.State.CHASE:
			_since[c] = float(_since.get(c, 0.0)) + span
			if _call_off(c):
				continue
			var r := _car_of(c)
			if r != null:
				_roles(c, r)
				if float(_wait[c]) <= 0.0 and r.vel.length() > 9.0 and now - c.seen < 2.0:
					_wait[c] = 9.0
					_ahead_of(c, r)
			if may(c, "heli") and heli.is_empty() and float(_since[c]) > 12.0:
				call_heli(c)
			if r == null and may(c, "dog") and dog.is_empty():
				_let_go(c)
		elif c.state == Book.State.SEARCH:
			_since[c] = maxf(float(_since.get(c, 0.0)) - span, 0.0)
			if may(c, "perimeter"):
				_close_off(c)
	for d: Dictionary in [_wait, _since]:
		for c: Case in d.keys():
			if c.state == Book.State.CLOSED:
				d.erase(c)


## The car the worst wanted of a case sits in, if they were in sight just now.
func _car_of(c: Case) -> Cars.Row:
	for id: int in c.suspects:
		var b: Body = police._body(id)
		if b != null and b.mode == Body.Mode.RIDE and police.cars.rows.has(b.ride):
			return police.cars.rows[b.ride]
	return null


## Not worth somebody's life: chases over little things end when it pours, or when they get too fast for the streets.
func _call_off(c: Case) -> bool:
	var p: Dictionary = police.forces[c.force].row.get("policy", {})
	if float(_since[c]) < 10.0:
		return false
	var rain: float = police.minds.weather.values.rain if police.minds.weather != null else 0.0
	var r := _car_of(c)
	var fast := r != null and r.vel.length() > float(p.get("too_fast", 99.0)) and not _freeway(r.at)
	if r != null and (c.level <= int(p.get("rain_off", 0)) and rain > 0.5 or c.level <= int(p.get("fast_off", 0)) and fast):
		c.why = "off"
		_use("off")
		police.radio._say(c, "", "radio_off")
		police._end(c, true)
		return true
	return false


## Over the radio, and not the same thing again right away.
func _call(c: Case, u: RefCounted, what: String, at: Vector3 = Vector3.INF) -> void:
	var key := "%d %s" % [c.id, what]
	if police.now() - float(_said.get(key, -99.0)) > 25.0:
		_said[key] = police.now()
		police.radio._say(c, police.radio._name(u) if u != null else "AIR 1", "radio_" + what, {"at": police.radio.place(at if at != Vector3.INF else c.last)})


func _freeway(at: Vector3) -> bool:
	var on := Streets.nearest(police.town.graph, at)
	return not on.is_empty() and String(police.town.graph.edges[int(on.edge)].cls) == "freeway"


# ------------------------------------------------------------------------------------------------------ behind, beside
## Who does what of those behind them: the nearest pushes, the others get beside and in front.
func _roles(c: Case, r: Cars.Row) -> void:
	var list: Array = c.units.filter(func(u: RefCounted) -> bool: return u.row != null and u.state == police.S.CHASE and u.chaser != null)
	list.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.row.at.distance_squared_to(r.at) < b.row.at.distance_squared_to(r.at))
	var v := r.vel.length()
	var pit: Array = (police.forces[c.force].row.get("policy", {}) as Dictionary).get("pit", [])
	var free := _freeway(r.at)
	if v < 3.0 and not list.any(func(u: RefCounted) -> bool: return u.chaser.job == "box" and u.chaser.in_front):
		for u: RefCounted in list:
			u.chaser.job = "follow"
			u.chaser.room = 0.0
		return
	# Whoever has a part keeps it. The others take what is free, the closest first.
	var parts := {}
	for u: RefCounted in list:
		var x: RefCounted = u.chaser
		if x.slot >= 0 and (parts.has(x.slot) or u.row.at.distance_to(r.at) > 60.0):
			x.slot = -1
		if x.slot >= 0:
			parts[x.slot] = x
	for u: RefCounted in list:
		for k in 4:
			if u.chaser.slot < 0 and not parts.has(k):
				u.chaser.slot = k
				parts[k] = u.chaser
	var nose := -r.xf().basis.z
	var led: bool = not parts.has(1) or bool(parts[1].in_front)
	if not led:                        # the one who has got furthest goes in front, the others let it through
		var first := 1
		for k: int in [1, 2, 3]:
			if parts.has(k) and (list.filter(func(u: RefCounted) -> bool: return u.chaser == parts[k])[0].row.at - r.at).dot(nose) > (list.filter(func(u: RefCounted) -> bool: return u.chaser == parts[first])[0].row.at - r.at).dot(nose) + 1.0:
				first = k
		if first != 1:
			parts[1].slot = first
			parts[first].slot = 1
	for i in list.size():
		var x: RefCounted = list[i].chaser
		var was: String = x.job
		x.job = "follow"
		x.room = 3.0 if x.slot == 0 and (list.size() > 1 and may(c, "box") or may(c, "pit") and v > 7.0) else 0.0
		x.ahead = nose
		if x.slot == 0 and may(c, "pit") and not pit.is_empty() and v > float(pit[0]) and v < float(pit[2 if free else 1]) and float(_since[c]) > 8.0:
			x.job = "pit"
		elif x.slot > 0 and may(c, "box"):
			x.job = "box"
			x.place = [Vector2.ZERO, Vector2(0.0, 7.5), Vector2(-2.5, 1.0 if led else -13.0), Vector2(2.5, 1.0 if led else -19.0)][x.slot]
		if x.job != was and x.job != "follow":
			_use(x.job)
			if x.job == "pit" or x.slot == 1:
				_call(c, list[i], x.job)


# -------------------------------------------------------------------------------------------------------------- ahead
## So far up the road they are on, straight on at every crossing: [where, which way it goes there, edge], or [].
func up_the_road(r: Cars.Row, far: float) -> Array:
	var g: RefCounted = police.town.graph
	var on := Streets.nearest(g, r.at)
	if on.is_empty() or r.vel.length() < 1.0:
		return []
	var edge: int = on.edge
	var way := r.vel.normalized()
	var e: Dictionary = g.edges[edge]
	var forth: bool = way.dot(g.heading(edge, int(e.a))) > 0.0      # from a to b
	var s := float(on.s) if forth else float(e.length) - float(on.s)
	var left := far
	for n in 14:
		e = g.edges[edge]
		if s + left < float(e.length) - 6.0:
			var m := s + left
			var p := _along(e.points, m if forth else float(e.length) - m)
			return [p[0], (p[1] if forth else -(p[1] as Vector3)), edge]
		left -= float(e.length) - s
		s = 0.0
		var node: int = int(e.b) if forth else int(e.a)
		var out: Vector3 = -g.heading(edge, node)
		var best := -1
		var most := 0.35
		for o: int in g.nodes[node].edges:
			if o == edge or not g.drivable(o) or String(g.edges[o].cls) == "alley" or bool(g.edges[o].get("oneway", false)) and int(g.edges[o].a) != node:
				continue
			var turn: float = out.dot(g.heading(o, node))
			if turn > most:
				most = turn
				best = o
		if best < 0:
			return []
		edge = best
		forth = int(g.edges[edge].a) == node
		left = maxf(left, 7.0)
	return []


static func _along(p: PackedVector3Array, s: float) -> Array:
	for i in p.size() - 1:
		var d := p[i].distance_to(p[i + 1])
		if s <= d or i == p.size() - 2:
			var dir := (p[i + 1] - p[i]).normalized()
			return [p[i] + dir * minf(s, d), dir]
		s -= d
	return [p[0], Vector3.FORWARD]


## Somebody who can be there first is sent up the road.
func _ahead_of(c: Case, r: Cars.Row) -> void:
	var how := ladder(c)
	var ways: Array = ["spikes", "block"].filter(func(w: String) -> bool: return how.has(w))
	if ways.is_empty() or c.units.any(func(u: RefCounted) -> bool: return u.state == police.S.HOLD):
		return
	var v := r.vel.length()
	var what: String = ways[police.dice.randi() % ways.size()]
	var able: Array = police.units.filter(func(u: RefCounted) -> bool:
		return u.force.n == c.force and u.row != null and u.row.trip != null and (police._free(u) or u.case == c and u.state == police.S.RESPOND) and u.row.at.distance_to(r.at) > 60.0 and u.row.at.distance_to(r.at) < 1300.0)
	for far: float in AHEAD:
		var spot := up_the_road(r, far)
		if spot.is_empty() or able.is_empty():
			return
		var best: RefCounted = null
		var least := far / v - 1.5     # it has to be there first
		for u: RefCounted in able:
			var t: float = police._seconds(u, spot[0])
			if t < least:
				least = t
				best = u
		if best != null:
			send(best, c, what, spot)
			return


## what: spikes, block or edge.
func send(u: RefCounted, c: Case, what: String, spot: Array) -> void:
	if u.case != c:
		if u.case != null:
			u.case.units.erase(u)
		u.case = c
		c.units.append(u)
	u.hold = {"what": what, "at": spot[0], "dir": spot[1], "edge": spot[2], "set": -1.0, "strip": 0}
	police._go(u, police.S.HOLD)
	_use(what)


## A unit that was sent somewhere: on its way there, then there.
func hold(u: RefCounted, dt: float) -> void:
	var h: Dictionary = u.hold
	var c: Case = u.case
	var now: float = police.now()
	if c == null:
		done(u)
		return
	var at: Vector3 = h.at
	var d: float = Vector2(u.row.at.x - at.x, u.row.at.z - at.z).length()
	if float(h.set) < 0.0:
		var t: RefCounted = u.row.trip
		if d < 16.0 or u.there:
			_set_up(u, h, now)
		elif t == null:
			police._off_rails(u)
		elif u.ask <= 0.0:
			u.ask = 3.0
			if u.to == Vector3.INF and not police._route(u, at, 2):
				done(u)
		if u.t > 45.0 and u.state == police.S.HOLD and float(h.set) < 0.0:
			done(u)
		return
	if h.has("swing"):
		_swing(u, h, dt)
	elif String(h.what) == "block":
		_man(u, h, c)
		if u.state != police.S.HOLD:
			return
	if int(h.strip) != 0 and strips.has(int(h.strip)):
		# Once they are past it is pulled back, before anybody else drives over it.
		var r := _car_of(c)
		if r != null and (r.at - at).dot(h.dir) > 4.0 and r.at.distance_to(at) < 90.0:
			_pull_in(int(h.strip))
	if String(h.what) == "edge":
		if c.state != Book.State.SEARCH:
			done(u)
	elif c.state == Book.State.CHASE:
		var r := _car_of(c)
		if r == null or (r.at - at).dot(h.dir) > 14.0 or r.at.distance_to(at) > 900.0 or now - float(h.set) > STRIP:
			done(u)
	elif now - float(h.set) > 12.0:
		done(u)


func _set_up(u: RefCounted, h: Dictionary, now: float) -> void:
	h.set = now
	var dir: Vector3 = h.dir
	var g: RefCounted = police.town.graph
	var wide := float(g.edges[int(h.edge)].width) * 0.5
	police.town.release(u.row)
	police.town.wrecks.erase(u.row)
	if String(h.what) != "edge":
		# Across the road, or beside the strip.
		var side := Vector3(-dir.z, 0, dir.x)
		var to: Vector3 = (h.at as Vector3) + (side * (wide + 0.6) if String(h.what) == "spikes" else Vector3.ZERO)
		var q := Quaternion(Vector3.UP, atan2(-dir.x, -dir.z) + (PI * 0.5 if String(h.what) == "block" else 0.0))
		to += Vector3.UP * (float(police.Models.row(u.row.model).shape.ride) + 0.1)
		if police._off(u.row.at) > 70.0:      # nobody is near enough to see it turn
			police.cars.put(u.row, to, q)
		else:
			if absf(q.dot(u.row.q)) < 0.7:     # whichever end is closer to the front
				q = q * Quaternion(Vector3.UP, PI)
			h.swing = [u.row.at, u.row.q, to, q, 0.0]
	police._chaser(u).halt = true
	_call(u.case, u, String(h.what), h.at)
	if String(h.what) == "spikes":
		h.strip = lay((h.at as Vector3), atan2(dir.x, dir.z), wide)


## A car across the road with nobody in it: they stand behind it, guns out. Once whoever it is for stops, they are who gets there.
func _man(u: RefCounted, h: Dictionary, c: Case) -> void:
	if not h.has("man"):
		if police._off(u.row.at) > police.NEAR or u.crew.all(func(o: RefCounted) -> bool: return o.dead):
			return
		h.man = true
		u.row.pilot = null
		if u.row.car != null:
			u.row.car.park()
			u.row.car.driven = false
		police._doors(u)
		_use("manned")
		for o: RefCounted in u.crew:
			if o.body != null:
				var side := u.row.xf().basis.z as Vector3
				o.goal = u.row.at + (h.dir as Vector3) * 2.0 + side * (1.3 if o.seat == 0 else -1.5)
				o.job = police.Officer.Job.FOLLOW
				o.wait = 0.3
		return
	for o: RefCounted in u.crew:
		if o.body != null and o.job == police.Officer.Job.FOLLOW and (((o.goal - o.body.at()) as Vector3) * Vector3(1, 0, 1)).length() < 0.9 or u.t > 45.0:
			o.job = police.Officer.Job.STAND
	var b: Object = police._nearest_suspect(u)
	if b != null and b.at().distance_to(u.row.at) < 45.0 and (b.velocity as Vector3).length() < 1.2 and c.state == Book.State.CHASE:
		h.still = float(h.get("still", 0.0)) + 1.0 / Clock.TICK_HZ
		if float(h.still) > 1.0:
			u.hold = {}
			police._go(u, police.S.OUT)
	else:
		h.still = 0.0


## Round in one go, tires and all.
func _swing(u: RefCounted, h: Dictionary, dt: float) -> void:
	var s: Array = h.swing
	s[4] = minf(float(s[4]) + dt / SWING, 1.0)
	var k := smoothstep(0.0, 1.0, float(s[4]))
	police.cars.put(u.row, (s[0] as Vector3).lerp(s[2], k), (s[1] as Quaternion).slerp(s[3], k))
	if float(s[4]) >= 1.0:
		h.erase("swing")


func done(u: RefCounted) -> void:
	if int(u.hold.get("strip", 0)) != 0:
		_pull_in(int(u.hold.strip))
	u.hold = {}
	if u.crew.any(func(o: RefCounted) -> bool: return o.body != null):
		police._go(u, police.S.BACK)       # into the car first
	else:
		police._drive_on(u)


func lay(at: Vector3, yaw: float, half: float) -> int:
	var n := _next
	_next += 1
	strips[n] = [at, yaw, half]
	_show()
	return n


func _pull_in(n: int) -> void:
	if strips.erase(n):
		_show()


func _show() -> void:
	Net.calls.send(&"strips", strips)


## Any machine, every physics step: do the wheels of the cars that are ours to work out go over one?
func bite() -> void:
	if strips.is_empty():
		return
	for r: Cars.Row in police.cars.near_:
		if r.car == null or not police.cars.ours(r):
			continue
		for s: Array in strips.values():
			var to := r.at - (s[0] as Vector3)
			if to.length_squared() > float(s[2]) * float(s[2]) + 36.0:
				continue
			var yaw := float(s[1])
			for w: Object in r.car.wheels:
				if w.flat or w.leak > 0.0:
					continue
				var p: PackedFloat64Array = police.players.world.to_world(w.global_position)
				var l := Basis(Vector3.UP, -yaw) * (Vector3(p[0], p[1], p[2]) - (s[0] as Vector3))
				if absf(l.z) < 0.35 + r.vel.length() * 0.02 and absf(l.x) < float(s[2]) and absf(l.y) < 1.2:
					w.leak = CUT
					r.car.wake()


# --------------------------------------------------------------------------------------------------------- out of sight
## Cars at the corners round where they were last.
func _close_off(c: Case) -> void:
	if float(_wait[c]) > 0.0:
		return
	_wait[c] = 3.0
	var have: Array = c.units.filter(func(u: RefCounted) -> bool: return u.state == police.S.HOLD)
	var free: Array = police.units.filter(func(u: RefCounted) -> bool:
		return u.force.n == c.force and (police._free(u) or u.case == c and u.state in [police.S.RESPOND, police.S.CHASE]) and u.row.at.distance_to(c.last) < 900.0)
	if have.size() >= mini(c.level - 1, 4) or free.is_empty() or c.units.size() - have.size() < 1:
		return
	var g: RefCounted = police.town.graph
	var r: float = police.forces[c.force].book.by_level("search", c.level)
	var best := -1
	var most := -INF
	for n: int in g.nodes.size():
		var at: Vector3 = g.nodes[n].pos
		var d := at.distance_to(c.last)
		if d < r * 0.5 or d > r * 1.3 or (g.nodes[n].edges as Array).size() < 3:
			continue
		var good := -absf(d - r * 0.9)
		for u: RefCounted in have:
			good -= maxf(120.0 - at.distance_to(u.hold.at), 0.0) * 3.0      # not two at one corner
		good += (at - c.last).normalized().dot(c.vel.normalized()) * 40.0
		if good > most:
			most = good
			best = n
	if best < 0:
		return
	free.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.row.at.distance_squared_to(g.nodes[best].pos) < b.row.at.distance_squared_to(g.nodes[best].pos))
	send(free[0], c, "edge", [g.nodes[best].pos, Vector3.FORWARD, int(g.nodes[best].edges[0])])


# ---------------------------------------------------------------------------------------------------------- from above
## Does it fly in this weather?
func flies() -> bool:
	var w: Object = police.minds.weather
	return w == null or float(w.values.fog) < 0.6 and float(w.values.wind) < 15.0 and float(w.values.rain) < 0.9


func call_heli(c: Case) -> void:
	if not flies():
		return
	var a: float = police.dice.randf_range(0.0, TAU)
	heli = {"at": c.last + Vector3(cos(a) * 1300.0, 140.0, sin(a) * 1300.0), "vel": Vector3.ZERO, "look": c.last, "case": c, "force": c.force, "left": FUEL, "away": false, "turn": a, "sees": false}
	_use("heli")
	_call(c, null, "air")


func _fly(dt: float) -> void:
	if heli.is_empty():
		return
	var c: Case = heli.case
	heli.left = float(heli.left) - dt
	if not bool(heli.away) and (c.state == Book.State.CLOSED or float(heli.left) <= 0.0 or not flies()):
		heli.away = true
		if float(heli.left) <= 0.0 or not flies():
			_call(c, null, "home")
	var at: Vector3 = heli.at
	var goal := at + (at - c.last).normalized() * Vector3(1, 0, 1) * 400.0 + Vector3.UP * 20.0
	if not bool(heli.away):
		heli.turn = float(heli.turn) + dt * 0.22
		var over := c.last + c.vel * (1.5 if c.state == Book.State.CHASE else 0.0)
		goal = over + Vector3(cos(float(heli.turn)) * 34.0, HIGH, sin(float(heli.turn)) * 34.0)
	var want := ((goal - at) * 0.6).limit_length(FLIES)
	heli.vel = (heli.vel as Vector3).move_toward(want, 14.0 * dt)
	at += (heli.vel as Vector3) * dt
	heli.at = at
	heli.sees = false
	if bool(heli.away):
		if police._off(at) > 1500.0:
			heli = {}
			_tell_air()
			return
	elif Clock.tick_count % 6 == 0:
		_look_down(c, at)
	# The light: on them, or slowly round where they were.
	var aim := c.last
	if c.state != Book.State.CHASE:
		aim += Vector3(cos(police.now() * 0.5), 0, sin(police.now() * 0.8)) * 26.0
	heli.look = (heli.look as Vector3).lerp(aim, clampf(dt * 2.5, 0.0, 1.0))
	if Clock.tick_count % 3 == 0:
		_tell_air()


func _look_down(c: Case, at: Vector3) -> void:
	for id: int in c.suspects:
		var b: Body = police._body(id)
		if b == null or b.health <= 0.0 or police._jail.has(id):
			continue
		var to := b.at() + Vector3.UP * 1.0
		var lit: float = police.minds._light(to)
		var reach := EYES * (0.75 + 0.25 * lit)
		# Where it has lost them it only sees what is near its light.
		if at.distance_to(to) > reach or c.state != Book.State.CHASE and (heli.look as Vector3).distance_to(to) > 30.0:
			continue
		if _covered(to, at, b):
			continue
		heli.sees = true
		_call(c, null, "see")
		police._spot(c, id, b)


## A roof, a bridge, a tunnel, trees don't count.
func _covered(to: Vector3, from: Vector3, b: Body) -> bool:
	if b.at().y < -1.5:
		return true                    # under water
	var skip: Array[RID] = []
	var r: Cars.Row = police.cars.rows.get(b.ride) if b.mode == Body.Mode.RIDE else null
	if r != null and r.car != null:
		skip.append(r.car.get_rid())
	return not (police.combat._wall(from, to + Vector3.UP * 0.6, skip) as Dictionary).is_empty()


## 24 bytes to everyone who could see or hear it; an empty one when it is gone.
func _tell_air() -> void:
	var b := PackedByteArray()
	if not heli.is_empty():
		b.resize(24)
		var at: Vector3 = heli.at
		var look: Vector3 = heli.look
		for i in 3:
			b.encode_float(i * 4, at[i])
			b.encode_float(12 + i * 4, look[i])
	for peer: int in police.players.bodies:
		Net.quick.send(&"air", b, peer)


# -------------------------------------------------------------------------------------------------------------- the dog
## Somebody runs, an officer stands beside the car: out it goes.
func _let_go(c: Case) -> void:
	for u: RefCounted in c.units:
		if u.state != police.S.OUT or u.sat or u.row == null:
			continue
		for id: int in c.suspects:
			var b: Body = police._body(id)
			if b == null or b.mode in [Body.Mode.RIDE, Body.Mode.DOWN] or b.health <= 0.0 or b.velocity.length() < 3.0 or b.at().distance_to(u.row.at) > 60.0 or police.now() - float(police._saw.get(id, -99.0)) > 1.0:
				continue
			dog = {"at": u.row.at + Vector3(0, -0.3, 0), "id": id, "unit": u, "case": c, "rest": 0.0, "still": 0.0, "yaw": 0.0}
			_use("dog")
			_call(c, u, "dog")
			return


## Along the way they ran, which is a way one can run. A wall they climbed is where it stops.
func _hunt(dt: float) -> void:
	if dog.is_empty():
		return
	var c: Case = dog.case
	var b: Body = police._body(int(dog.id))
	dog.rest = float(dog.rest) - dt
	if b == null or b.health <= 0.0 or b.mode == Body.Mode.RIDE or c.state == Book.State.CLOSED or police._jail.has(int(dog.id)) or float(dog.still) > 5.0 or dog.unit.row == null:
		dog = {}
		_tell_dog()
		return
	var at: Vector3 = dog.at
	var to := b.at()
	var trail: PackedVector3Array = c.trails.get(int(dog.id), PackedVector3Array())
	if at.distance_to(to) > 5.0 and trail.size() > 1:
		var k := 0
		var least := INF
		for i in trail.size():
			var d := trail[i].distance_squared_to(at)
			if d <= least:
				least = d
				k = i
		to = trail[mini(k + 2, trail.size() - 1)]
	var d := to - at
	var up := absf(d.y)
	if float(dog.rest) <= 0.0:
		if up > 1.3 and Vector2(d.x, d.z).length() < 1.5:
			dog.still = float(dog.still) + dt
		else:
			var step := d.normalized() * minf(RUNS * dt, d.length())
			if step.length() > 0.001:
				dog.yaw = atan2(-d.x, -d.z)
			dog.at = at + step
			dog.still = float(dog.still) + dt if step.length() < 0.01 and b.at().distance_to(at) > 3.0 else 0.0
		if b.at().distance_to(dog.at) < BITES and b.mode != Body.Mode.DOWN:
			dog.rest = 4.0
			if police.hideouts != null:
				police.hideouts.drag_out(int(dog.id), at)      # it smells them
			police._spot(c, int(dog.id), b)
			police.combat.knock(int(dog.id), ((b.at() - at) * Vector3(1, 0, 1)).normalized() * 2.0 + Vector3.UP * 0.6, 0.9)
	if Clock.tick_count % 3 == 0:
		_tell_dog()


func _tell_dog() -> void:
	var b := PackedByteArray()
	if not dog.is_empty():
		b.resize(17)
		var at: Vector3 = dog.at
		for i in 3:
			b.encode_float(i * 4, at[i])
		b.encode_float(12, float(dog.yaw))
		b[16] = int(float(dog.rest) <= 0.0)
	for peer: int in police.players.bodies:
		Net.quick.send(&"hound", b, peer)


# ------------------------------------------------------------------------------------------------------- what others see
func see_air(_from: int, b: PackedByteArray) -> void:
	if b.size() != 24:
		air = {}
		return
	var at := Vector3(b.decode_float(0), b.decode_float(4), b.decode_float(8))
	air = {"at": at, "look": Vector3(b.decode_float(12), b.decode_float(16), b.decode_float(20)), "fresh": Clock.tick_count}


func see_dog(_from: int, b: PackedByteArray) -> void:
	hound = {"at": Vector3(b.decode_float(0), b.decode_float(4), b.decode_float(8)), "yaw": b.decode_float(12), "runs": b[16] != 0, "fresh": Clock.tick_count} if b.size() == 17 else {}
