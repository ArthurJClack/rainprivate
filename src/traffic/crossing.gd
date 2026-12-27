extends RefCounted
## Cars on the ferries (src/world/ferry.gd). Host only. Traffic that has turned into the road to a landing waits there in line,
## drives aboard once those from over there are off, stands in one of the rows on deck, and drives on at the other side.
## Whatever stands on deck when it leaves is lashed: a FERRY link (src/vehicles/towing/towing.gd), so the network and the save
## know it. Also what players drove there; they pay once a crossing.
##
## The way of one of them is counted in q: m past the hinge of the landing it is at (Ferry.way_on()), on the deck too.

const Ferry := preload("res://src/world/ferry.gd")
const Boats := preload("res://src/world/boats.gd")
const Traffic := preload("res://src/traffic/traffic.gd")
const Ways := preload("res://src/traffic/ways.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const Models := preload("res://src/vehicles/models.gd")
const Body := preload("res://src/actors/body.gd")
const Ids := preload("res://src/core/ids.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const FAST := 5.0                  # m/s on the span
const WALK := 3.0                  # and on deck
const SETTLE := 0.6                # s a car stands still before it is lashed
const UNSEEN := 260.0              # m from everybody, where some may turn up on deck
const NEAR := 900.0                # m from the way of a boat somebody has to be, or it sails empty
const KEEP := 2.3                  # m between the middles of two that pass side by side

enum Is { ON, STANDS, OFF }

class Ride:
	var id := 0                    # its row
	var trip: Traffic.Trip
	var boat := 0                  # its number in Boats.fleet
	var to := 0                    # the landing it wants to
	var state := Is.ON
	var q := 0.0
	var x := 0.0                   # m right of the middle, seen by whoever drives aboard here
	var from_x := 0.0
	var goal := 0.0                # q where it stops
	var row_x := 0.0
	var waits := 0.0               # s until it starts off

signal paid(peer: int, amount: int)

var town
var cars: Cars
var rides: Array[Ride] = []
var lanes: Array = []              # line -> landing -> [lane to it, lane from it]
var _stood: Dictionary = {}        # car -> s it has stood on a deck
var _led: Dictionary = {}          # lane to a boat -> those that lead to nothing else
var _legs: Dictionary = {}         # boat -> the leg it was on when last seen, and whether it lay
var _rng: RandomNumberGenerator


func setup(p_town: Node) -> void:
	town = p_town
	cars = town.cars
	_rng = Game.state.rng.stream("ferry")
	for f in Boats.lines:
		var both: Array = []
		for l in f.ends:
			var to: Ways.Piece = null
			var away: Ways.Piece = null
			for p: Ways.Piece in town.traffic.ways.lanes:
				if p.node == l.node:
					to = p
				elif p.pts[0].distance_to(l.hinge) < 6.0:
					away = p
			both.append([to, away])
			town.traffic.quays[to] = 0
		lanes.append(both)
	town.traffic.sails = _boards


func close() -> void:
	town.traffic.sails = Callable()
	town = null
	cars = null
	rides.clear()


## Everybody off the boats: the streets are empty from now on.
func clear() -> void:
	for r in rides:
		_drop(r)
	rides.clear()


func _drop(r: Ride) -> void:
	var row: Cars.Row = cars.rows.get(r.id)
	if row != null and row.npc and row.riders.is_empty() and (row.trip == r.trip or Towing.sails(row)):
		if row.pulled != null:
			cars.towing.cut(r.id, "gone")
		cars.remove(r.id)


static func table() -> Dictionary:
	return Ferry.row()


# ------------------------------------------------------------------------------------------------------------ every tick
func step(dt: float) -> void:
	var now := float(Clock.tick_count)
	for n in Boats.lines.size():
		for end in 2:
			_wait_at(n, end, now)
	for b: Boats.Boat in Boats.fleet:
		if b.line != null:
			_calls(b, now)
			_lash(b, now, dt)
	for k in range(rides.size() - 1, -1, -1):
		var r := rides[k]
		if not _drive(r, now, dt):
			rides.remove_at(k)


## The line in front of a landing: shut until the boat is empty, and nobody else turns in once it is long.
func _wait_at(n: int, end: int, now: float) -> void:
	var traffic: Traffic = town.traffic
	var p: Ways.Piece = lanes[n][end][0]
	var f: Ferry = Boats.lines[n]
	var free := f.boards(end, now) and not rides.any(func(r: Ride) -> bool: return r.state == Is.OFF and Boats.fleet[r.boat].line == f and _lies_at(r.boat, now) == end)
	if free:
		traffic.shut.erase(p)
	else:
		traffic.shut[p] = p.length - 2.5
	if Clock.tick_count % 10 != 0:
		return
	var queue := 0
	for t in traffic.trips:
		if t.piece == p or t.turn != null and t.turn.to == p or t.piece.turn and t.piece.to == p:
			queue += 1
		elif t.turn != null and not t.turn.to.next.is_empty() and t.turn.to.next[0].to == p or t.piece.next.size() == 1 and t.piece.next[0].to == p:
			queue += 1
	var most := ceili(float(table().queue) * _busy())
	for q: Ways.Piece in [p] + _before(p):
		traffic.quays[q] = most - queue


## The lanes that lead to nothing but that one.
func _before(p: Ways.Piece) -> Array:
	if not _led.has(p):
		_led[p] = town.traffic.ways.lanes.filter(func(q: Ways.Piece) -> bool: return q.next.size() == 1 and q.next[0].to == p)
	return _led[p]


static func _busy() -> float:
	return float((table().busy as Array)[Clock.hour() % 24])


static func _lies_at(boat: int, now: float) -> int:
	var c := Boats.course(boat, now)
	return int(c.leg) if float(c.s) == 0.0 else -1


## A boat comes and goes: whoever got where they wanted starts off, one after the other, those in front first.
func _calls(b: Boats.Boat, now: float) -> void:
	var c := Boats.course(b.k, now)
	var is_: Array = [int(c.leg), float(c.s) == 0.0]
	var was: Array = _legs.get(b.k, [])
	_legs[b.k] = is_
	if was == is_ or was.is_empty() and is_[1]:
		return
	if not is_[1]:
		_stock(b, int(c.leg), was.is_empty())
		_take_tolls(b, int(c.leg))
		return
	var end: int = is_[0]
	var off := rides.filter(func(r: Ride) -> bool: return r.boat == b.k and r.state == Is.STANDS and r.to == end)
	if off.is_empty():
		return
	if _seen_from(b.xf.origin) > NEAR:
		for r: Ride in off:
			_drop(r)
			rides.erase(r)
		return
	for r: Ride in off:
		var at := b.line.on_way(end, _on(b, r))
		r.q = at.x
		r.x = at.y
	off.sort_custom(func(p: Ride, q: Ride) -> bool: return p.q < q.q)
	for i in off.size():
		var r: Ride = off[i]
		r.state = Is.OFF
		r.row_x = r.x
		r.waits = float(table().opens) + 0.6 + i * 1.1 + _rng.randf() * 0.5


## It sails with nobody aboard, and nobody saw who got on over there: some did.
func _stock(b: Boats.Boat, leg: int, first: bool) -> void:
	var here := b.xf.origin
	if rides.any(func(r: Ride) -> bool: return r.boat == b.k) or town.busy <= 0.0 or _seen_from(here) < UNSEEN and not first:
		return
	var way := b.line.from + b.line.along * b.line.long * 0.5
	if _seen_from(way) > b.line.long * 0.5 + NEAR or _seen_from(here) < 60.0:
		return
	var motors: Array = town.traffic._motors
	for n in roundi(float(table().most) * _busy() * _rng.randf_range(0.5, 1.0)):
		var model: String = motors[_rng.randi() % motors.size()]
		if not _fits(model):
			continue
		var t := Traffic.Trip.new()
		t.model = model
		var s: Dictionary = Models.row(model).shape
		t.length = float(s.back) - float(s.nose)
		t.color = _rng.randi() % (Models.row(model).colors as Array).size()
		t.habits = town.traffic._driver(model)
		t.mood = t.habits.speed
		t.piece = lanes[Boats.lines.find(b.line)][leg][0]
		var r := Ride.new()
		r.trip = t
		if not _place_for(r, b, leg):
			return
		r.q = r.goal
		r.x = r.row_x
		_put(r, b, leg, 0.0)
		town._came(t)
		r.id = t.id
		rides.append(r)
		_lash_down(cars.rows[r.id], b)
		r.state = Is.STANDS


## m to whoever is closest.
func _seen_from(at: Vector3) -> float:
	return town._away(at)


static func _fits(model: String) -> bool:
	var s: Dictionary = Models.row(model).shape
	return float(s.back) - float(s.nose) < 6.5 and not Models.pedal(model) and Models.fare(model) == ""


## Traffic says that one has come to the end of the pier.
func _boards(t: Traffic.Trip) -> bool:
	for n in lanes.size():
		for end in 2:
			if lanes[n][end][0] != t.piece:
				continue
			var f: Ferry = Boats.lines[n]
			var k := f.lies(end, float(Clock.tick_count))
			if k < 0 or not f.boards(end, float(Clock.tick_count)) or town.traffic.shut.has(t.piece) or not cars.rows.has(t.id):
				return false
			for b: Boats.Boat in Boats.fleet:
				if b.line != f or b.nth != k:
					continue
				var r := Ride.new()
				r.id = t.id
				r.trip = t
				if rides.filter(func(o: Ride) -> bool: return o.boat == b.k).size() >= int(table().most) or not _place_for(r, b, end):
					return false
				r.x = (t.at - f.ends[end].hinge).dot(f.ends[end].right())
				r.from_x = r.x
				r.q = (t.at - f.ends[end].hinge).dot(f.ends[end].out)
				town.traffic.lift(t)
				rides.append(r)
				return true
	return false


## The place furthest forward in the row with most room. A row that a player's car stands in is as good as any behind it.
func _place_for(r: Ride, b: Boats.Boat, end: int) -> bool:
	var f := b.line
	var reach := float(table().span[0]) - Ferry.OVER + 1.8
	var front := reach + b.half.y * 2.0 - 3.6 - 1.2      # q of the furthest bumper
	var best := -INF
	for lane: float in table().lanes:
		var x := lane * (1.0 if end == 0 else -1.0)
		var free := front
		for o in _on_board(b, end):
			if absf(float(o[1]) - x) < 1.9:
				free = minf(free, float(o[0]) - float(o[2]) * 0.5 - float(table().gap))
		free -= r.trip.length * 0.5
		if free - r.trip.length * 0.5 > reach + 1.0 and free > best + 0.5:
			best = free
			r.goal = free
			r.row_x = x
	if best == -INF:
		return false
	r.boat = b.k
	r.to = 1 - end
	r.state = Is.ON
	return true


## Every car on it, or on its way: [q, x, m long].
func _on_board(b: Boats.Boat, end: int) -> Array:
	var out: Array = []
	var mine: Dictionary = {}
	for r in rides:
		if r.boat == b.k:
			mine[r.id] = true
			if r.state == Is.ON:
				out.append([r.goal, r.row_x, r.trip.length])
			else:
				var at := b.line.on_way(end, _on(b, r)) if r.state == Is.STANDS else Vector2(r.q, r.x)
				out.append([at.x, at.y, r.trip.length])
	for r: Cars.Row in cars.near_:
		if mine.has(r.id):
			continue
		var p: Vector3 = b.xf.affine_inverse() * r.at
		if b.bears(p):
			var s: Dictionary = Models.row(r.model).shape
			var at := b.line.on_way(end, p)
			out.append([at.x, at.y, float(s.back) - float(s.nose)])
	return out


## Where it stands, in the boat's space.
func _on(b: Boats.Boat, r: Ride) -> Vector3:
	var row: Cars.Row = cars.rows.get(r.id)
	return row.pulled.seat.origin if row != null and Towing.sails(row) else b.xf.affine_inverse() * r.trip.at


# ----------------------------------------------------------------------------------------------------------- on their way
## False: it is no longer ours.
func _drive(r: Ride, now: float, dt: float) -> bool:
	var row: Cars.Row = cars.rows.get(r.id)
	if row == null:
		return false
	if r.state == Is.STANDS:
		if not row.npc or not Towing.sails(row):      # somebody threw them out, or drove off with it
			return false
		var c := Boats.course(r.boat, now)
		if _seen_from(row.at) > NEAR + 400.0 and float(c.s) > 0.0:
			_drop(r)
			return false
		return true
	var b := Boats.fleet[r.boat]
	var end := _lies_at(r.boat, now)
	if r.state == Is.OFF and r.waits > 0.0:
		r.waits -= dt
		if end != r.to:
			r.state = Is.STANDS
			r.to = 1 - end if end >= 0 else r.to
		elif r.waits <= 0.0:
			cars.towing.cut(r.id)
			row.trip = r.trip
			r.trip.told = []
		if not row.npc:
			return false
		return true
	if row.trip != r.trip:                 # it was hit, or stolen: an ordinary car from now on
		return false
	if end < 0:
		if r.q < float(table().span[0]) + r.trip.length * 0.5:      # still on the span: that isn't there any more
			town.derail(row)
			return false
		_lash_down(row, b)             # too late: it stays where it is, and gets off the next time
		r.state = Is.STANDS
		return true
	var t := r.trip
	var on := r.state == Is.ON
	var top := (FAST if r.q < float(table().span[0]) else WALK) * clampf(t.mood, 0.8, 1.15)
	var acc := Traffic.PULL * (1.0 - pow(t.v / top, 4.0)) if t.v <= top else -Traffic.EASE
	var left_ := r.goal - r.q if on else INF
	if on:
		acc = minf(acc, Traffic._follow(t.v, 0.0, maxf(left_ + Traffic.GAP - 0.1, 0.05), Traffic.GAP, 0.7))
	var free := _ahead(r, b, end, on)
	if free < 30.0:
		acc = minf(acc, Traffic._follow(t.v, 0.0, maxf(free, 0.05), 0.9, 0.6))
	var v := t.v
	t.a = clampf(acc, -Traffic.HARD, Traffic.PULL)
	t.v = maxf(v + t.a * dt, 0.0)
	r.q += (v + t.v) * 0.5 * dt * (1.0 if on else -1.0)
	_put(r, b, end, dt)
	town._dress(row, t)
	row.q = _slant(t).get_rotation_quaternion()
	row.moved = 0.0
	town._share(row, t)
	if on and left_ < 0.6 and t.v < 0.12:
		t.v = 0.0
		_lash_down(row, b)
		r.state = Is.STANDS
	elif not on and r.q < -1.2:
		var p: Ways.Piece = lanes[Boats.lines.find(b.line)][end][1]
		if town.traffic.land(t, p, clampf(p.nearest(t.at), 0.1, p.length - 1.0)):
			return false
		r.q = -1.2
		t.v = minf(t.v, 0.5)
	return true


## Where the car is by its q, and where it points: over the end of the span it turns into its row, or out of it.
func _put(r: Ride, b: Boats.Boat, end: int, _dt: float) -> void:
	var t := r.trip
	var way := 1.0 if r.state != Is.OFF else -1.0
	var nose := _way(r, b, end, r.q + way * 1.3)
	var tail := _way(r, b, end, r.q - way * 1.3)
	t.at = (nose + tail) * 0.5
	r.x = _across(r, r.q)
	t.dir = (nose - tail).normalized()
	t.bend = 0.0
	t.signals = 0
	t.close = _seen_from(t.at) < 90.0


func _way(r: Ride, b: Boats.Boat, end: int, q: float) -> Vector3:
	return b.line.way_on(end, b.xf, q, _across(r, q))


## m right of the middle there: the lane on the pier, its row on the boat.
func _across(r: Ride, q: float) -> float:
	var reach := float(table().span[0])
	var lane := 2.0 if r.state != Is.OFF else -2.0
	return lerpf(lane if r.from_x == 0.0 else r.from_x, r.row_x, smoothstep(4.0, reach + 7.0, q))


static func _slant(t: Traffic.Trip) -> Basis:
	return Basis.looking_at(t.dir)


## m until something is in its way: others that drive or stand here, whoever walks, cars of players.
func _ahead(r: Ride, b: Boats.Boat, end: int, on: bool) -> float:
	var least := INF
	var way := 1.0 if on else -1.0
	var half := r.trip.length * 0.5
	for o in rides:
		if o == r or o.boat != r.boat or o.state == Is.STANDS and on:
			continue
		var at := b.line.on_way(end, _on(b, o)) if o.state == Is.STANDS or o.waits > 0.0 else Vector2(o.q, o.x)
		var m := (at.x - r.q) * way
		if m > 0.0 and (absf(at.y - _across(r, at.x)) < KEEP - 0.4 or at.x < float(table().span[0]) + 4.0 and o.state == r.state):
			least = minf(least, m - half - o.trip.length * 0.5)
	if not r.trip.close:
		return least
	var l := b.line.ends[end]
	for body: Body in cars.players.bodies.values():
		if body.mode != Body.Mode.RIDE:
			least = minf(least, _until(r, b, end, body.at(), way) - half - 0.6)
	for row: Cars.Row in cars.near_:
		if row.id == r.id or row.trip != null or row.npc and Towing.sails(row) or row.at.distance_squared_to(l.hinge) > 10000.0:
			continue
		var s: Dictionary = Models.row(row.model).shape
		var long := (float(s.back) - float(s.nose)) * 0.5
		for m: float in [-long + 0.6, 0.0, long - 0.6]:
			least = minf(least, _until(r, b, end, row.xf() * Vector3(0, 0, m), way) - half - 1.0)
	return least


## m along its way to a spot in the world, if that lies in it.
func _until(r: Ride, b: Boats.Boat, end: int, at: Vector3, way: float) -> float:
	var l := b.line.ends[end]
	var q := (at - l.hinge).dot(l.out)
	var x := (at - l.hinge).dot(l.right())
	if (q - r.q) * way < 0.5 or absf(at.y - r.trip.at.y) > 2.5 or absf(x - _across(r, q)) > 1.7:
		return INF
	return (q - r.q) * way


# ----------------------------------------------------------------------------------------------------------- what is aboard
func _lash_down(row: Cars.Row, b: Boats.Boat) -> void:
	row.trip = null
	row.vel = Vector3.ZERO
	var l := Towing.Link.new()
	l.what = row.id
	l.kind = Towing.FERRY
	l.by = -(b.k + 1)
	l.seat = b.xf.affine_inverse() * row.xf()
	cars.towing.link(l)


## What players brought. It is lashed once it stands with nobody at the wheel, or when the boat leaves; whoever sits at the wheel
## once the span is down can drive.
func _lash(b: Boats.Boat, now: float, dt: float) -> void:
	if _seen_from(b.xf.origin) > 90.0:
		return
	var c := Boats.course(b.k, now)
	var end := int(c.leg) if float(c.s) == 0.0 else -1
	var goes := end < 0 or float(c.wait) < 1.0
	var open := end >= 0 and float(c.wait) > 1.0 + Ferry.LIFTS and b.line.lowered(end, now) > 0.95
	var into := b.xf.affine_inverse()
	for r: Cars.Row in cars.near_:
		if Towing.sails(r):
			if r.pulled.by == -(b.k + 1) and open and int(r.riders.get(0, 0)) != 0 and not r.npc:
				cars.towing.cut(r.id)
			continue
		if r.trip != null or r.pulled != null or Models.boat(r.model) or not b.bears(into * r.at):
			_stood.erase(r.id)
			continue
		if not goes:
			if int(r.riders.get(0, 0)) != 0 or r.vel.length() > 0.3:
				_stood.erase(r.id)
				continue
			_stood[r.id] = float(_stood.get(r.id, 0.0)) + dt
			if float(_stood[r.id]) < SETTLE:
				continue
		_stood.erase(r.id)
		_lash_down(r, b)


## $ for every car a player drove aboard, when it sails. Who has less gives what there is.
func _take_tolls(b: Boats.Boat, leg: int) -> void:
	for r: Cars.Row in cars.near_:
		if r.npc or r.trip != null or not b.bears(b.xf.affine_inverse() * r.at):
			continue
		for peer: int in cars.towing.last:
			if int(cars.towing.last[peer]) != r.id or not cars.players.bodies.has(peer) or not b.bears(b.xf.affine_inverse() * (cars.players.bodies[peer] as Body).at()):
				continue
			var some := mini(int(table().toll), Wallet.has(peer))
			if some > 0 and Wallet.pay(peer, some, &"ferry"):
				paid.emit(peer, some)
