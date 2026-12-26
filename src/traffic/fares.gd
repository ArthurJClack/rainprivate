extends Node
## Riding along: on the bus, and in cabs that one waves down. A row of data/cars.json with works bus or cab takes passengers in
## every seat but the driver's while somebody drives it (Cars.fare). Getting out while it rolls rings the bell instead.
## A cab goes where the map of whoever sits in it points, with a meter, and the button takes one there at once.
## Numbers and what drivers say: data/traffic/fares.json. docs/systems/traffic.md
##
## The host drives them. `cab` and `busy` are what everybody else knows.

const Town := preload("res://src/traffic/town.gd")
const Traffic := Town.Traffic
const Ways := Traffic.Ways
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Streets := preload("res://src/roads/streets.gd")
const TABLE := "res://data/traffic/fares.json"
const SLOWS := 2.4                 # m/s2 one stops with when asked to
const LAST := 26.0                 # m before the end of the map where everybody gets out
const CLOSE := 45.0                # m left when a ride was skipped
const DARK := 0.5                  # s until it is dark enough to jump
const FASTEST := 21.0              # m/s: nobody gets in or out on a faster road
const CONE := 0.86                 # how far off the middle of the picture a cab may be

enum S { COMES, WAITS, ASKS, DRIVES, STOPS, THERE }

class Ride:
	var id := 0                    # the cab
	var state := S.COMES
	var by := 0                    # peer who waved
	var phoned := false            # or rang for it: it comes from further off and waits longer
	var t := 0.0                   # s in this state
	var to := Vector3.INF
	var end: Array = []            # [lane, m along it]
	var m := 0.0                   # driven for this fare
	var last := 0                  # $ the meter showed when they last heard of it
	var skips := 0.0               # s until it jumps
	var ask := 0.0                 # s until it looks for another way
	var haste := false             # asked to step on it
	var tips := 0                  # $ on top: one who is tipped doesn't mind a little trouble
	var told: Array = []           # what they have talked about on this ride
	var quiet := 0.0               # s until they say something again

signal said(peer: int, what: String)      # host only

var _cabs: Array = []              # rows of all cabs about, looked up now and then
var _cabs_due := 0
var players: Players
var cars: Cars
var town: Town
var police: Node = null
var minds: Node = null
var phone: Node = null             # src/phone/phone.gd: what the town talks about
var weather: Node = null
var rides: Dictionary = {}         # host: cab -> Ride
var busy: Dictionary = {}          # cab -> peer it is for, everywhere
var cab: Array = []                # [car, state, $ on the meter, share of the way done], ours; [] = we are in none
var dark := 0.0                    # s left of the picture being dark, here
var _aboard: Dictionary = {}       # host: peer -> car
var _bells: Dictionary = {}        # host: car -> true
var _held: Dictionary = {}         # host: bus -> s it has waited at this stop
var _dice: RandomNumberGenerator
var _sent := Vector3.INF           # where we told the driver to go
var _heat: Dictionary = {}         # peer -> s with a gun out in there
static var _table: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


func _ready() -> void:
	Net.calls.on(&"cab", func(_from: int, x: Array) -> void: cab = x)
	Net.calls.on(&"cab_busy", func(_from: int, x: Dictionary) -> void: busy = x)
	Net.calls.on(&"cab_dark", func(_from: int, s: float) -> void: dark = s)
	Net.calls.on(&"cab_wave", _waved, true)
	Net.calls.on(&"cab_to", _told, true)
	Net.calls.on(&"cab_skip", _skip, true)
	Net.calls.on(&"cab_say", _spoken_to, true)
	if not Net.is_host() or Game.state == null:
		return
	_dice = Game.state.rng.stream("fares")
	cars.touched.connect(func(r: Cars.Row, what: String, _b: Body) -> void:
		if what == "bell" and Models.fare(r.model) != "":
			_bells[r.id] = true)
	players.left.connect(func(peer: int) -> void: _aboard.erase(peer))
	Net.player_ready.connect(_welcome)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"cab", &"cab_busy", &"cab_dark", &"cab_wave", &"cab_to", &"cab_skip", &"cab_say"]:
		Net.calls.off(n)
	if Net.player_ready.is_connected(_welcome):
		Net.player_ready.disconnect(_welcome)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


func _welcome(peer: int) -> void:
	Net.calls.send(&"cab_busy", busy, peer)


# ------------------------------------------------------------------------------------------------- what our own screen asks
## A free cab in front of us that we could wave down, 0 = none. look: where the picture looks.
func in_sight(at: Vector3, look: Vector3) -> int:
	var best := 0
	var most := 0.0
	var now := Clock.tick_count
	if now >= _cabs_due or now < _cabs_due - 8:              # going through every car there is each frame took longer than all the rest of this
		_cabs_due = now + 8
		_cabs = cars.about.values().filter(func(r: Cars.Row) -> bool: return Models.fare(r.model) == "cab")
	for r: Cars.Row in _cabs:
		if not cars.about.has(r.id) or not r.npc or not r.riders.is_empty() or busy.has(r.id):
			continue
		var to := r.at + Vector3.UP - at
		var d := to.length()
		var how := to.normalized().dot(look)
		if d > 5.0 and d < float(table().cab.hail) and how > CONE and how - d * 0.002 > most:
			most = how - d * 0.002
			best = r.id
	return best


func wave(car: int) -> void:
	Net.calls.send(&"cab_wave", car, 1)


## Every frame while we sit in one: goal = what our map points at, INF for nothing.
func head_for(goal: Vector3) -> void:
	if cab.is_empty():
		_sent = Vector3.INF
	elif goal != Vector3.INF and (_sent == Vector3.INF or goal.distance_to(_sent) > 6.0):
		_sent = goal
		Net.calls.send(&"cab_to", goal, 1)


func skip() -> void:
	Net.calls.send(&"cab_skip", 0, 1)


## What one can say to the driver: [[what, word on the button], ...].
func says() -> Array:
	if cab.is_empty():
		return []
	var some := "$%d" % int(table().talk.tip)
	var out: Array = [["chat", "CHAT"], ["tip", "TIP " + some]]
	if int(cab[1]) == S.DRIVES:
		out.append(["easy", "TAKE IT EASY"] if bool(cab[5]) else ["hurry", "HURRY " + some])
	return out


func speak(what: String) -> void:
	Net.calls.send(&"cab_say", what, 1)


func can_skip() -> bool:
	return not cab.is_empty() and int(cab[1]) == S.DRIVES and int(cab[4]) > int(table().cab.skip)


# ------------------------------------------------------------------------------------------------------------ the host
func _waved(peer: int, x: Variant) -> void:
	var b: Body = players.bodies.get(peer)
	if not x is int or b == null or b.health <= 0.0 or b.mode != Body.Mode.GROUND or rides.has(x) or police != null and int(police.heat_of(peer)) > 0:
		return
	var r: Cars.Row = cars.rows.get(x)
	if r == null or r.trip == null or not r.npc or not r.riders.is_empty() or Models.fare(r.model) != "cab" or r.at.distance_to(b.at()) > float(table().cab.hail) * 1.3:
		return
	for id: int in rides:              # one each
		if (rides[id] as Ride).by == peer and (rides[id] as Ride).state <= S.WAITS:
			_free(rides[id])
	var one := Ride.new()
	one.id = r.id
	one.by = peer
	rides[r.id] = one
	if _fetch(one, r, b.at()):
		(cars.rows[r.id] as Cars.Row).honk = 0.18
		_tell_busy()
	else:
		rides.erase(r.id)


## Host: rings for a cab, to where they stand. "" = one is on its way, else why not: a line of data/phone/curbline.json.
func order(peer: int) -> String:
	var b: Body = players.bodies.get(peer)
	if b == null or b.health <= 0.0 or b.mode == Body.Mode.RIDE:
		return "busy"
	if police != null and int(police.heat_of(peer)) > 0:
		return "heat"
	if ordered(peer) != null:
		return ""
	var c: Dictionary = table().phone
	var end := town.ways().closest(b.at(), null, FASTEST)
	if end.is_empty() or ((end[0] as Ways.Piece).at(float(end[1]))[0] as Vector3).distance_to(b.at()) > float(c.street):
		return "road"
	var free: Array = town.traffic.trips.filter(func(t: Traffic.Trip) -> bool: return Models.fare(t.model) == "cab" and _is_free(cars.rows.get(t.id)) and t.at.distance_to(b.at()) < float(c.near))
	free.sort_custom(func(x: Traffic.Trip, y: Traffic.Trip) -> bool: return x.at.distance_squared_to(b.at()) < y.at.distance_squared_to(b.at()))
	for t: Traffic.Trip in free.slice(0, 3):
		if _phoned(peer, cars.rows[t.id], b.at()):
			return ""
	var r := _from_afar(b.at(), end[0])
	return "" if r != null and _phoned(peer, r, b.at()) else "none"


func _is_free(r: Cars.Row) -> bool:
	return r != null and r.npc and r.trip != null and r.riders.is_empty() and not rides.has(r.id)


func _phoned(peer: int, r: Cars.Row, at: Vector3) -> bool:
	var one := Ride.new()
	one.id = r.id
	one.by = peer
	one.phoned = true
	rides[r.id] = one
	if not _fetch(one, r, at, float(table().phone.comes)):
		rides.erase(r.id)
		return false
	_tell_busy()
	return true


## None about: one turns up some streets away, where nobody looks.
func _from_afar(at: Vector3, to: Ways.Piece) -> Cars.Row:
	var c: Dictionary = table().phone
	var ways := town.ways()
	var good: Array = ways.lanes.filter(func(p: Ways.Piece) -> bool:
		if p.ends or p.length < 50.0 or p.speed > FASTEST:
			return false
		var d := (p.at(p.length * 0.4)[0] as Vector3).distance_to(at)
		return d > float(c.from[0]) and d < float(c.from[1]))
	for n in mini(good.size(), 12):
		var k := _dice.randi() % good.size()
		var p: Ways.Piece = good[k]
		good.remove_at(k)
		if ways.way(p, to.lane).is_empty():
			continue
		var r := town.send_out("fareway", p, p.length * 0.4, float(c.from[0]) * 0.8, 0)
		if r != null:
			return r
	return null


## The cab on its way to them, or waiting: null = none.
func ordered(peer: int) -> Ride:
	for one: Ride in rides.values():
		if one.by == peer and one.phoned and one.state <= S.WAITS:
			return one
	return null


func cancel(peer: int) -> void:
	var one := ordered(peer)
	if one != null:
		_free(one)


## m it still has to drive to them.
func still(one: Ride) -> float:
	var r: Cars.Row = cars.rows.get(one.id)
	return town.traffic.still(r.trip, float(one.end[1])) if r != null and r.trip != null and one.state == S.COMES and not one.end.is_empty() else 0.0


## To whoever waved. most: m it may be.
func _fetch(one: Ride, r: Cars.Row, at: Vector3, most: float = float(table().cab.comes)) -> bool:
	if not _send(one, r.trip, at):
		return false
	if town.traffic.still(r.trip, float(one.end[1])) > most:
		_let_drive(r.trip)
		return false
	one.state = S.COMES
	one.t = 0.0
	return true


func _told(peer: int, x: Variant) -> void:
	var one: Ride = rides.get(_aboard.get(peer, 0))
	if one == null or not x is Vector3 or not (x as Vector3).is_finite() or _trouble(one, peer):
		return
	var r: Cars.Row = cars.rows.get(one.id)
	if r == null or r.trip == null or (x as Vector3).distance_to(r.at) < 40.0:
		return
	one.by = peer
	if _send(one, r.trip, x):
		if one.state != S.DRIVES:
			one.m = 0.0 if one.state == S.THERE else one.m
			_say(one.id, "go")
		_be(one, S.DRIVES)


## Police behind them. A driver who got a tip looks the other way as long as it isn't much.
func _trouble(one: Ride, peer: int) -> bool:
	return police != null and int(police.heat_of(peer)) > (int(table().talk.blind) if one.tips > 0 else 0)


func _spoken_to(peer: int, x: Variant) -> void:
	var one: Ride = rides.get(_aboard.get(peer, 0))
	if one == null or not x is String or one.quiet > 0.0:
		return
	var r: Cars.Row = cars.rows.get(one.id)
	if r == null or not r.npc:
		return
	var c: Dictionary = table().talk
	var price := int(c.tip)
	match String(x):
		"chat":
			var it := _topic(one, r)
			_line(one.id, it[1])
			one.told.append(it[0])
			said.emit(one.id, "chat")
		"tip", "hurry":
			if x == "hurry" and (one.state != S.DRIVES or one.haste):
				return
			if Wallet.has(peer) < price:
				_say(one.id, "broke")
			else:
				Wallet.pay(peer, price, &"cab")
				one.tips += price
				if x == "hurry":
					one.haste = true
					_pace(one, r.trip)
				_say(one.id, String(x))
				_meter(one)
		"easy":
			if not one.haste:
				return
			one.haste = false
			_pace(one, r.trip)
			_say(one.id, "easy")
			_meter(one)
		_: return
	one.quiet = float(c.quiet)


func _pace(one: Ride, t: Traffic.Trip) -> void:
	if t != null:
		t.mood = maxf(t.habits.speed, float(table().talk.haste if one.haste else table().cab.hurry))


## What is on their mind: [what about, what they say]. What they know first, and nothing twice in a ride.
func _topic(one: Ride, r: Cars.Row) -> Array:
	var c: Dictionary = table().talk
	var list: Array = []
	var cop := _patrol(r)
	if cop != "" and not one.told.has("cops"):
		list.append(["cops", _one_of(c.cops).format({"at": cop})])
	if phone != null:
		var news: Array = (phone.shared("puddle").get("posts", []) as Array).filter(func(p: Array) -> bool:
			return not (p[7] as Array).is_empty() and Clock.game_s - float(p[4]) < float(c.fresh) and String(p[3]).length() < int(c.longest) and not one.told.has(p[3]))
		if not news.is_empty():
			var p: Array = news[_dice.randi() % news.size()]
			list.append([p[3], _one_of(c.news).format({"news": p[3]})])
	if not list.is_empty() and _dice.randf() < float(c.knows):
		return list[_dice.randi() % list.size()]
	var sky := ""
	if weather != null:
		sky = "night" if weather.dark else ("wet" if float(weather.wet) > 0.5 else "")
	if sky != "" and not one.told.has(sky):
		return [sky, _one_of(c[sky])]
	var left_: Array = (c.life as Array).filter(func(s: String) -> bool: return not one.told.has(s))
	var s := _one_of(left_ if not left_.is_empty() else c.life)
	return [s, s]


## The street of a police car close by, "" = none.
func _patrol(r: Cars.Row) -> String:
	var best := ""
	var least := float(table().talk.sees)
	for o: Cars.Row in cars.rows.values():
		if o.npc and o.at.distance_to(r.at) < least and bool((Models.row(o.model).shape as Dictionary).get("police", false)):
			var at := Streets.street(town.graph, o.at)
			if at != "":
				least = o.at.distance_to(r.at)
				best = at.capitalize()
	return best


func _one_of(list: Array) -> String:
	return String(list[_dice.randi() % list.size()])


func _skip(peer: int, _x: Variant) -> void:
	var one: Ride = rides.get(_aboard.get(peer, 0))
	if one != null and one.state == S.DRIVES and one.skips <= 0.0:
		one.skips = DARK
		for p: int in _aboard:
			if _aboard[p] == one.id:
				Net.calls.send(&"cab_dark", DARK + 1.2, p)


## Has it drive to the curb closest to there and stop. False = there is no way.
func _send(one: Ride, t: Traffic.Trip, at: Vector3) -> bool:
	var ways := town.ways()
	var head := PackedInt32Array()
	var from: Ways.Piece = t.piece
	if t.piece.turn:
		from = t.piece.to
	elif t.cleared and t.turn != null:
		head.append(t.piece.lane)
		from = t.turn.to
	if from == null:
		return false
	var end := ways.closest(at, null, FASTEST)
	for n in 2:
		if end.is_empty():
			return false
		var p: Ways.Piece = end[0]
		var s := clampf(float(end[1]), minf(8.0, p.length * 0.5), maxf(p.length - 13.0, p.length * 0.5))
		if p == t.piece and head.is_empty():
			var least := t.s + t.v * t.v / (2.0 * SLOWS) + 5.0
			if s < least and least < p.length - 8.0 and least - s < 25.0:
				s = least              # it can't stop that quickly: a few steps for them
			if s < least:
				end = ways.closest(at, p, FASTEST)       # behind us: from the other side
				continue
		var way := ways.way(from, p.lane)
		if way.is_empty() and p == from:
			way = PackedInt32Array([p.lane])
		if not way.is_empty():
			head.append_array(way)
			one.to = at
			one.end = [p, s]
			_pace(one, t)
			town.traffic.send(t, 0, head)
			town.traffic.order(t, "cab", p, s, float(table().cab.side), 1.0e9)
			return true
		end = ways.closest(at, p, FASTEST)
	return false


## Back to what every other cab does.
func _let_drive(t: Traffic.Trip) -> void:
	if t == null:
		return
	t.mood = t.habits.speed
	town.traffic.send(t, 0, PackedInt32Array())
	if t.rest > 0.0:
		t.rest = 0.05                  # once there is a gap
	elif not t.errand.is_empty():
		t.errand = {}
		t.aside = 0.0


func _free(one: Ride) -> void:
	rides.erase(one.id)
	var r: Cars.Row = cars.rows.get(one.id)
	if r != null and r.trip != null:
		_let_drive(r.trip)
	_tell_busy()


func _tell_busy() -> void:
	var x: Dictionary = {}
	for id: int in rides:
		x[id] = (rides[id] as Ride).by
	Net.calls.send(&"cab_busy", x)


func _be(one: Ride, state: S) -> void:
	one.state = state
	one.t = 0.0
	_meter(one)


func _due(one: Ride) -> int:
	return int(table().cab.base) + int(one.m / 1000.0 * float(table().cab.km))


func _meter(one: Ride) -> void:
	var left_ := 0.0
	var r: Cars.Row = cars.rows.get(one.id)
	if one.state == S.DRIVES and r != null and r.trip != null:
		left_ = town.traffic.still(r.trip, float(one.end[1]))
	one.last = _due(one)
	for p: int in _aboard:
		if _aboard[p] == one.id:
			Net.calls.send(&"cab", [one.id, one.state, one.last if one.state != S.THERE else 0, one.m / maxf(one.m + left_, 1.0), int(left_), one.haste], p)


func _say(car: int, what: String) -> void:
	_line(car, _one_of(table().lines[what]))
	said.emit(car, what)


func _line(car: int, text: String) -> void:
	Net.calls.send(&"line", [car, text, 1.6 + text.length() * 0.055])


func _tick(dt: float) -> void:
	if Game.state == null:
		return
	var t0 := Cost.begin()
	_who_sits(dt)
	for id: int in rides.keys():
		_drive(rides[id], dt)
	_buses(dt)
	Cost.end(&"fares", t0)


## Who got on, and who got off.
func _who_sits(dt: float) -> void:
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		var r: Cars.Row = cars.rows.get(b.ride) if b.mode == Body.Mode.RIDE and b.way_t >= 1.0 and not b.way_high else null
		var now := r.id if r != null and Cars.fare(r, b.spot) else 0
		var was := int(_aboard.get(peer, 0))
		if now != was:
			if was != 0:
				_aboard.erase(peer)
				_heat.erase(peer)
				_got_out(peer, was)
			if now != 0:
				_aboard[peer] = now
				_got_in(peer, r)
		if now != 0:
			_heat[peer] = float(_heat.get(peer, 0.0)) + dt if b.aiming and b.arms.armed() else 0.0
			if float(_heat[peer]) > 0.7:       # nobody is paid enough for that
				_heat[peer] = 0.0
				_say(now, "gun")
				if minds != null:
					minds.deed("carjacking", Players.id_of(peer), r.at)
				cars.bail(r)


func _got_in(peer: int, r: Cars.Row) -> void:
	if Models.fare(r.model) == "bus":
		var paid := mini(int(table().bus), Wallet.has(peer))
		if paid > 0:
			Wallet.pay(peer, paid, &"bus")
		if _dice.randf() < 0.5:
			_say(r.id, "bus")
		return
	var one: Ride = rides.get(r.id)
	if one == null:                    # got in at a light
		one = Ride.new()
		one.id = r.id
		one.by = peer
		one.state = S.STOPS
		rides[r.id] = one
		_tell_busy()
	if one.state in [S.COMES, S.WAITS]:
		one.m = 0.0
		_be(one, S.ASKS)
	_meter(one)


func _got_out(peer: int, car: int) -> void:
	Net.calls.send(&"cab", [], peer)
	var one: Ride = rides.get(car)
	if one != null and one.state in [S.DRIVES, S.STOPS] and not _aboard.values().has(car):
		_charge(one, [peer])


## One of them pays what the meter says, or all they have.
func _charge(one: Ride, who: Array) -> void:
	var due := _due(one)
	for peer: int in who:
		var some := mini(due, Wallet.has(peer))
		if some > 0:
			Wallet.pay(peer, some, &"cab")
			due -= some
	one.m = 0.0
	if due > 0:
		_say(one.id, "short")


func _in(car: int) -> Array:
	return _aboard.keys().filter(func(p: int) -> bool: return _aboard[p] == car)


func _drive(one: Ride, dt: float) -> void:
	var r: Cars.Row = cars.rows.get(one.id)
	if r == null or not r.npc:         # gone, or somebody else's now
		rides.erase(one.id)
		_bells.erase(one.id)
		for p: int in _in(one.id):
			Net.calls.send(&"cab", [], p)
		_tell_busy()
		return
	var t: Traffic.Trip = r.trip
	one.t += dt
	one.ask -= dt
	one.quiet -= dt
	if t == null:                      # hit by something: its driver finds back to the road alone
		one.ask = 1.0
		if one.phoned and one.state <= S.WAITS and one.t > 60.0:
			_free(one)
		return
	var who := _in(one.id)
	var stands := t.rest > 0.0
	match one.state:
		S.COMES:
			var b: Body = players.bodies.get(one.by)
			var off := b.at().distance_to(one.to) if b != null else INF
			if one.phoned and off < INF and off > 45.0 and one.ask <= 0.0 and not t.piece.turn and not stands:
				one.ask = 5.0              # they walked on: after them
				if _send(one, t, b.at()):
					off = 0.0
			if b == null or off > (70.0 if not one.phoned else 160.0) or one.t > (120.0 if not one.phoned else 300.0) or one.phoned and b.mode == Body.Mode.RIDE and b.ride != one.id or police != null and int(police.heat_of(one.by)) > 0:
				_free(one)
			elif stands:
				r.honk = 0.15
				_be(one, S.WAITS)
			else:
				_keep_on(one, t)
		S.WAITS:
			var b: Body = players.bodies.get(one.by)
			if b == null or one.t > float((table().phone if one.phoned else table().cab).waits) and not (b.mode == Body.Mode.RIDE and b.ride == one.id):
				_free(one)
		S.ASKS:
			if who.is_empty():
				_free(one)
			elif one.t - dt < 0.7 and one.t >= 0.7:
				_say(one.id, "ask")
		S.DRIVES:
			one.m += r.vel.length() * dt
			if who.is_empty():
				_free(one)
			elif _hot(one, who) or _bells.has(one.id):
				_say(one.id, "out" if _bells.has(one.id) else "heat")
				_be(one, S.STOPS)
			elif stands:
				_arrive(one, who, "there")
			elif one.skips > 0.0:
				one.skips -= dt
				if one.skips <= 0.0:
					_leap(one, t)
			else:
				_keep_on(one, t)
			if Clock.tick_count % 15 == 0 and _due(one) != one.last or Clock.tick_count % 60 == 0:
				_meter(one)
		S.STOPS:
			one.m += r.vel.length() * dt
			if stands and t.errand.get("s", -1.0) == one.end[1]:
				_arrive(one, who, "")
			elif who.is_empty() and one.t > 1.0:
				_free(one)
			else:
				_pull_over(one, t)
		S.THERE:
			if who.is_empty() and one.t > 1.5:
				_free(one)
	_bells.erase(one.id)


func _hot(one: Ride, who: Array) -> bool:
	return who.any(func(p: int) -> bool: return _trouble(one, p))


func _arrive(one: Ride, who: Array, line: String) -> void:
	if one.m > 1.0:
		_charge(one, who)
	if line != "":
		_say(one.id, line)
	_be(one, S.THERE)


## It lost its way, or somebody stood where it wanted to stop.
func _keep_on(one: Ride, t: Traffic.Trip) -> void:
	if one.ask > 0.0 or t.piece.turn:
		return
	one.ask = 1.5
	if t.errand.is_empty() or t.path.find(t.piece.lane) < 0:
		if not _send(one, t, one.to):
			_be(one, S.STOPS)


## At the curb as soon as there is one.
func _pull_over(one: Ride, t: Traffic.Trip) -> void:
	if one.end.size() == 2 and not t.errand.is_empty() and t.errand.kind == "cab" and one.end[0] == t.piece and one.t > 0.1 and t.path.is_empty():
		return
	var s := _curb(t)
	if s > 0.0:
		one.end = [t.piece, s]
		town.traffic.send(t, 0, PackedInt32Array())
		town.traffic.order(t, "cab", t.piece, s, float(table().cab.side), 1.0e9)


## m along its lane where it could stand soon, -1: not on this one.
func _curb(t: Traffic.Trip) -> float:
	var s := t.s + t.v * t.v / (2.0 * SLOWS) + 4.0
	return s if not t.piece.turn and t.piece.speed < FASTEST and s < t.piece.length - 9.0 - t.length * 0.5 else -1.0


## Skipped: the last bit is still driven.
func _leap(one: Ride, t: Traffic.Trip) -> void:
	var left_ := town.traffic.still(t, float(one.end[1]))
	var p: Ways.Piece = one.end[0]
	var s := float(one.end[1]) - CLOSE
	var k := t.path.size() - 1
	while s < 6.0 and k > 0:
		k -= 1
		p = town.ways().by_lane[t.path[k]]
		s += p.length
	s = clampf(s, 6.0, maxf(p.length - 12.0, 6.0))
	if left_ < CLOSE * 2.0:
		return
	for back: float in [0.0, 14.0, 28.0, -14.0]:
		if s - back > 5.0 and s - back < p.length - 6.0 and town.traffic.leap(t, p, s - back):
			one.m += left_ - CLOSE
			_meter(one)
			return
	one.skips = 0.4                    # somebody is there: again in a moment


# ------------------------------------------------------------------------------------------------------------- the bus
func _buses(dt: float) -> void:
	for t: Traffic.Trip in town.traffic.trips:
		if t.model != Traffic.BUS:
			continue
		var r: Cars.Row = cars.rows.get(t.id)
		if r == null:
			continue
		if t.rest > 0.0:
			_bells.erase(t.id)
			if t.errand.kind == "end":
				if r.riders.is_empty():
					t.rest = minf(t.rest, 2.0)
			elif _wanted(r, float(_held.get(t.id, 0.0))):
				_held[t.id] = float(_held.get(t.id, 0.0)) + dt
				t.rest = maxf(t.rest, 1.2)
			continue
		_held.erase(t.id)
		if r.riders.is_empty() or t.piece.turn:
			continue
		if t.piece.ends or t.turn == null:
			if t.errand.get("kind", "") != "end":      # the end of the line
				var s := clampf(t.s + t.v * t.v / (2.0 * SLOWS) + 3.0, t.piece.length - LAST, t.piece.length - 7.0)
				if t.s > t.piece.length - LAST - 25.0 - t.v * t.v / SLOWS:
					town.traffic.order(t, "end", t.piece, s, 0.0, 1.0e9)
		elif _bells.has(t.id) and t.errand.is_empty():
			var s := _curb(t)
			if s > 0.0:
				town.traffic.order(t, "bell", t.piece, s, -0.4, 6.0)


## Is somebody getting on or off, or running for it?
func _wanted(r: Cars.Row, held: float) -> bool:
	for b: Body in players.bodies.values():
		if b.mode == Body.Mode.RIDE and b.ride == r.id and (b.way_t < 1.0 or b.wire < 0.0):
			return true
		if held < float(table().bus_waits) and b.mode == Body.Mode.GROUND and b.health > 0.0 and not r.riders.values().has(players.bodies.find_key(b)) \
				and b.at().distance_to(r.xf() * (Models.seats(r.model)[1].out as Vector3)) < float(table().bus_reach) and b.velocity.length() > 0.5:
			return true
	return false
