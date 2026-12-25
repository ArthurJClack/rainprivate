extends Node
## Modern cars: key cloners, the relay box, trackers and who listens to them, the owner's phone, the scanner, and a car of
## one's own. docs/systems/theft.md. The numbers are in gear.gd, the hands in src/actors/body.gd, the garage in
## src/economy/garage.gd.
##
## Host only, apart from what everybody may know: Row.facts, which gadgets our own player has, and what a scan or the
## sweeper says. A car nobody touched has nothing stored: what is in it follows from its number (Gear.in_car).

const Gear := preload("res://src/vehicles/security/gear.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Security := preload("res://src/vehicles/security/security.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Residents := preload("res://src/pop/residents.gd")
const Aliases := preload("res://src/identity/aliases.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Book := preload("res://src/police/book.gd")
const Police := preload("res://src/police/police.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const EVERY := 6                   # ticks
const SWEEPS := 0.9                # m from a tracker at which the sweeper has it
const HIDDEN := 70.0               # m from everyone where a car may come from nowhere
const BLIND := 28.0                # and with a wall in between
const FOUND := 40.0                # m: no use calling it over from here

signal noted(text: String)         # our own player
signal scanned(what: Dictionary)   # our own player: {id, name, value, tier, alarm, odds, owner, plate, hot, wants}
signal swept(close: float)         # our own player's sweeper, 0 .. 1, a few times a second near one
signal pinged(car: int)            # host: a tracker told the police

var cars: Cars
var police: Police
var security: Security
var players: Players
var parking: Array = []
var wants := Callable()            # (model) -> bool: is there a buyer for it. src/economy/garage.gd
var calling: Dictionary = {}       # car -> s until it says where it is again
var coming: Dictionary = {}        # peer -> [car, s]: called, on its way
var _state: Dictionary             # part of the save: {gear: {}, sold: {}, own: {}, lost: {}}, by Wallet.key_of
var _sweep: Dictionary = {}        # peer -> s they have been right at it
var _asked_at: Dictionary = {}     # peer -> tick
var my_car := 0                    # our own player's, for the map
var my_at := Vector3.INF           # and where it was last
var _early: Dictionary = {}        # guest: car we haven't got yet -> [facts, jam, when]
var _dice: RandomNumberGenerator


func setup(p_security: Security, p_police: Police, p_parking: Array) -> void:
	security = p_security
	cars = security.cars
	players = cars.players
	police = p_police
	parking = p_parking


func _ready() -> void:
	Net.calls.on(&"gear", func(_from: int, x: Array) -> void:
		if players.mine() != null:
			players.mine().gear = int(x[0])
		my_car = int(x[1])
		my_at = x[2])
	Net.calls.on(&"facts", func(_from: int, x: Array) -> void: _know(int(x[0]), x[1], float(x[2])))
	Net.calls.on(&"theft_note", func(_from: int, t: String) -> void: noted.emit(t))
	Net.calls.on(&"scan", func(_from: int, x: Dictionary) -> void: scanned.emit(x))
	Net.calls.on(&"sweep", func(_from: int, x: float) -> void: swept.emit(x))
	Net.calls.on(&"scan_it", _scan, true)
	Net.calls.on(&"call_car", func(from: int, _x: Variant) -> void: call_car(from), true)
	if not Net.is_host():
		cars.appeared.connect(_appeared)
		return
	_dice = Game.state.rng.stream("theft")
	_state = Game.state.people.get_or_add("theft", {})
	for k: String in ["gear", "sold", "own", "lost"]:
		_state.get_or_add(k, {})
	for r: Cars.Row in cars.rows.values():
		if r.theft.has("told"):
			calling[r.id] = 5.0
		if r.theft.has("mine"):
			r.keep = true
		_tell_facts(r)
	cars.touched.connect(_touched)
	Events.crime_reported.connect(_reported)
	players.entered.connect(_welcome)
	Net.player_ready.connect(_welcome)
	for peer: int in players.bodies:
		_welcome(peer)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"gear", &"facts", &"theft_note", &"scan", &"sweep", &"scan_it", &"call_car"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	if Events.crime_reported.is_connected(_reported):
		Events.crime_reported.disconnect(_reported)
	wants = Callable()


# ------------------------------------------------------------------------------------------------------------- who has what
func gear_of(peer: int) -> int:
	return int((_state.gear as Dictionary).get(Wallet.key_of(peer), 0))


func give(peer: int, what: String) -> void:
	_state.gear[Wallet.key_of(peer)] = gear_of(peer) | int(Gear.row(what).bit)
	_welcome(peer)


## Used up.
func spend(peer: int, what: String) -> void:
	_state.gear[Wallet.key_of(peer)] = gear_of(peer) & ~int(Gear.row(what).bit)
	_welcome(peer)


func sold(peer: int) -> int:
	return int((_state.sold as Dictionary).get(Wallet.key_of(peer), 0))


func brought_one(peer: int) -> void:
	_state.sold[Wallet.key_of(peer)] = sold(peer) + 1


func _welcome(peer: int) -> void:
	if not players.bodies.has(peer):
		return
	(players.bodies[peer] as Body).gear = gear_of(peer)
	_tell_own(peer)
	if peer != Net.my_peer() and Net.is_ready(peer):
		for r: Cars.Row in cars.rows.values():
			if not r.facts.is_empty():
				Net.calls.send(&"facts", _facts(r), peer)


func _tell_own(peer: int) -> void:
	if peer == Net.my_peer() or Net.is_ready(peer):
		var r: Cars.Row = cars.rows.get(own(peer))
		Net.calls.send(&"gear", [gear_of(peer), 0 if r == null else r.id, Vector3.INF if r == null else r.at], peer)


func note(peer: int, text: String) -> void:
	Net.calls.send(&"theft_note", text, peer)


# ------------------------------------------------------------------------------------------------------ what is in a car
## What sits in it, pulled ones not among them.
func bugs(r: Cars.Row) -> Array:
	if r.theft.has("bugs"):
		return r.theft.bugs
	if r.sec == 0 and not r.theft.has("pay"):
		return []                      # out of the traffic, or somebody's from the story
	return Gear.in_car(r.id, _tier(r), float(r.theft.get("pay", 700.0 if r.owner >= 0 else -1.0)))


## The lock it left the works with: one that was left open has none any more, its tracker doesn't know.
func _tier(r: Cars.Row) -> int:
	return maxi(r.sec & Lock.TIER, int(r.theft.get("tier", 0)))


func _own_up(r: Cars.Row) -> Array:
	if not r.theft.has("bugs"):
		r.theft.bugs = bugs(r).duplicate(true)
		r.theft.tier = _tier(r)
	return r.theft.bugs


## Tier 4 answers to its owner's phone until somebody sees to that.
func _app(r: Cars.Row) -> bool:
	return _tier(r) == 4 and not bool(r.theft.get("cut", false)) and not r.theft.has("mine")


func _facts(r: Cars.Row) -> Array:
	return [r.id, {"app": r.facts.get("app", false), "found": r.facts.get("found", [])}, maxf(float(r.facts.get("jam", 0.0)) - Clock.play_s, 0.0)]


func _know(id: int, x: Dictionary, jam: float) -> void:
	var r: Cars.Row = cars.rows.get(id)
	if r == null:                      # the news may be here before the car is
		_early[id] = [x, jam, Clock.play_s]
		return
	r.facts = x.duplicate(true)
	if jam > 0.0:
		r.facts.jam = Clock.play_s + jam


func _appeared(r: Cars.Row) -> void:
	if _early.has(r.id):
		var e: Array = _early[r.id]
		_early.erase(r.id)
		_know(r.id, e[0], float(e[1]) - (Clock.play_s - float(e[2])))


## Host: what may be known of it now, to everybody.
func _tell_facts(r: Cars.Row) -> void:
	var found: Array = []
	for b: Dictionary in r.theft.get("bugs", []):
		if bool(b.get("found", false)):
			found.append([b.hide, int(b.left)])
	var jam := float(r.theft.get("jam", 0.0)) - Clock.play_s
	var now := {}
	if not found.is_empty() or jam > 0.0 or r.theft.has("app"):
		now = {"app": bool(r.theft.get("app", false)) and _app(r), "found": found}
	if now.is_empty() and r.facts.is_empty():
		return
	r.facts = now
	if jam > 0.0:
		r.facts.jam = Clock.play_s + jam
	for peer: int in players.bodies:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"facts", _facts(r), peer)


# --------------------------------------------------------------------------------------------------------- what hands did
func _touched(r: Cars.Row, what: String, b: Body) -> void:
	var peer := security._peer_of(b)
	if peer == 0:
		return
	match what:
		"missed":
			if b.keys.has(r.id) or Lock.clones(r.sec, b.gear).is_empty():
				return
			r.theft.jam = Clock.play_s + float(Gear.tools().jam)
			_tell_facts(r)
			note(peer, "MISSED IT. THE CAR LOCKED ITSELF")
		"cloned":
			r.theft.tier = _tier(r)
			security.give_key(peer, r.id)
			note(peer, "IT TAKES YOUR KEY NOW")
		"relay": _relay(r, peer)
		"app":
			r.theft.cut = true
			_tell_facts(r)
			note(peer, "THE OWNER'S PHONE CAN'T FIND IT ANY MORE")
		"pull": _pull(r, b, peer)
	if what in ["cloned", "start", "relay"] and r.sec & Lock.COLD == 0 and _app(r) and not r.theft.has("app"):
		r.theft.app = true
		_tell_facts(r)
	cars._keep(r)


## The key lies on a shelf by the door, or sits in the owner's pocket. Is that close enough?
func _relay(r: Cars.Row, peer: int) -> void:
	var row := Gear.row("relay")
	if gear_of(peer) & Gear.RELAY == 0 or r.sec & Lock.TIER < int(row.from) or r.sec & Lock.COLD == 0:
		return
	var l := security.owner_of(r)
	if l == null:
		note(peer, "NOTHING. ITS KEY ISN'T IN THIS PART OF TOWN")
		return
	if fob(l).distance_to(r.at) > float(row.reach):
		note(peer, "NOTHING. THE OWNER HAS THE KEY WITH THEM, SOMEWHERE ELSE")
		return
	r.theft.tier = _tier(r)
	r.sec &= Lock.TIER | Lock.CAM | Lock.CLAMP
	note(peer, "GOT IT. IT THINKS YOU HAVE THE KEY")


static func fob_at(l: Residents.Life, residents: Residents) -> Vector3:
	return l.at if l.mode != Residents.M.IN else residents.walks.door(l.plan[l.k].place)


func fob(l: Residents.Life) -> Vector3:
	return fob_at(l, security.residents)


func _pull(r: Cars.Row, b: Body, peer: int) -> void:
	var found := _own_up(r).filter(func(x: Dictionary) -> bool: return bool(x.get("found", false)))
	if b.spot < 0 or b.spot >= found.size() or not r.riders.is_empty():
		return
	var bug: Dictionary = found[b.spot]
	bug.left = int(bug.left) - 1
	if int(bug.left) <= 0:
		_drop(r, bug)
		note(peer, "%s, OUT. %s" % [String(Gear.bugs().kinds[bug.kind].name), "THAT WAS THE LAST ONE" if bugs(r).is_empty() else "THERE IS ANOTHER ONE"])
	_tell_facts(r)


func _drop(r: Cars.Row, bug: Dictionary) -> void:
	(r.theft.bugs as Array).erase(bug)
	Events.post(&"tracker_pulled", [r.id, String(bug.kind)])


## All of them, by somebody who does this for a living. How many there were.
func clean(r: Cars.Row) -> int:
	var n := _own_up(r).size()
	r.theft.bugs = []
	r.theft.cut = true
	calling.erase(r.id)
	_tell_facts(r)
	cars._keep(r)
	return n


# ---------------------------------------------------------------------------------------------------- the owner reports it
## Somebody told the police about a stolen car: from here on its trackers do too.
func _reported(crime: Dictionary) -> void:
	if not String(crime.get("what", "")) in ["car_theft", "carjacking"]:
		return
	for p: String in crime.get("plates", []):
		for r: Cars.Row in cars.rows.values():
			if Dossier.plate(r.id) == p and r.trip == null and not r.theft.has("told") and not r.theft.has("mine"):
				r.theft.told = Clock.game_s
				_own_up(r)
				calling[r.id] = 4.0
				cars._keep(r)


## Reported, and nobody has given it another plate since.
func hot(r: Cars.Row) -> bool:
	return r.theft.has("told")


func _calls(id: int, dt: float) -> void:
	var r: Cars.Row = cars.rows.get(id)
	if r == null:
		calling.erase(id)
		return
	if _app(r) and r.vel.length() < 3.0 and r.sec & Lock.COLD == 0:
		# From the sofa: no engine, no key that helps.
		r.sec |= Lock.COLD | Lock.SEEN
		r.theft.jam = Clock.play_s + float(Gear.tools().jam)
		_tell_facts(r)
		for peer: int in r.riders.values():
			if players.bodies.has(peer):
				(players.bodies[peer] as Body).keys.erase(id)
				_forget_key(peer, id)
				note(peer, "THE OWNER SHUT IT DOWN FROM THEIR PHONE")
	calling[id] = float(calling[id]) - dt
	if float(calling[id]) > 0.0:
		return
	calling[id] = float(Gear.bugs().every)
	if bugs(r).is_empty():
		if not _app(r):
			calling.erase(id)          # nothing left in it that talks
		return
	_ping(r)
	if r.riders.is_empty() and Clock.game_s - float(r.theft.told) > float(Gear.bugs().forgotten) * 3600.0 and Clock.game_s - r.used > 3600.0 and _off(r.at) > 85.0:
		calling.erase(id)              # somebody came for it with a truck
		cars.remove(id)


func _forget_key(peer: int, id: int) -> void:
	security._keys_of(peer).erase(id)


## It says where it is: to whoever looks for it already, or else that is a new call.
func _ping(r: Cars.Row) -> void:
	pinged.emit(r.id)
	var tag := Dossier.plate(r.id)
	var now := Police.now()
	var c: Book.Case = null
	for o: Book.Case in police.cases():
		if o.plates.has(tag) and o.state != Book.State.CLOSED:
			c = o
			break
	if c == null:
		c = police.agencies.whose(r.at).book.report({"what": "car_theft", "x": r.at.x, "y": r.at.y, "z": r.at.z, "desc": {}, "car": {"model": r.model, "color": r.color}, "plates": [tag]}, now)
	elif c.state == Book.State.CHASE:
		return                         # they can see it themselves
	c.last = r.at
	c.vel = r.vel
	if c.seen >= 0.0:
		c.seen = maxf(c.seen, now - police.forces[c.force].book.by_level("lose", c.level) * 0.5)
	c.here = maxf(c.here, now - 20.0) if c.here >= 0.0 else c.here
	police.radio._say(c, "", "radio_tracker")
	if c.units.is_empty():
		police._take(c, 1.0)


# --------------------------------------------------------------------------------------------------------- the phone's eye
func value(r: Cars.Row) -> float:
	return float((Lock.table().cars as Dictionary).get(r.model, {"price": 4000}).price)


## Somebody held their phone on it.
func _scan(from: int, x: Variant) -> void:
	if not x is int or not players.bodies.has(from) or Clock.tick_count - int(_asked_at.get(from, -99)) < 12:
		return
	_asked_at[from] = Clock.tick_count
	var r: Cars.Row = cars.rows.get(x)
	if r == null or r.at.distance_to((players.bodies[from] as Body).at()) > float(Gear.tools().scan.reach) + 4.0:
		return
	var l := security.owner_of(r)
	var tier := _tier(r)
	Net.calls.send(&"scan", {"id": r.id, "name": String(Models.row(r.model).name).to_upper(), "value": roundi(value(r) / 100.0) * 100, "tier": tier, "alarm": Lock.alarmed(r.sec), "odds": Gear.odds(tier) if r.theft.get("bugs", [0]) != [] else 0.0,
		"owner": l != null and fob(l).distance_to(r.at) < float(Gear.row("relay").reach), "plate": Dossier.plate(r.id), "hot": hot(r), "mine": String(r.theft.get("mine", "")) == Wallet.key_of(from), "wants": wants.is_valid() and bool(wants.call(r.model))}, from)


# ------------------------------------------------------------------------------------------------------------ a car of one's own
func own(peer: int) -> int:
	return int((_state.own as Dictionary).get(Wallet.key_of(peer), 0))


## It has papers with their name on them. One each: the last one is anybody's again.
func make_own(peer: int, r: Cars.Row) -> void:
	var key := Wallet.key_of(peer)
	var old: Cars.Row = cars.rows.get(own(peer))
	if old != null and old != r:
		old.theft.erase("mine")
		old.keep = false
		cars._keep(old)
	_state.own[key] = r.id
	(_state.lost as Dictionary).erase(key)
	r.theft.mine = key
	r.theft.reg = int(Aliases.of(key).use)      # whose name is on the papers
	r.theft.erase("app")
	r.theft.tier = _tier(r)
	r.owner = -1
	r.whose = false
	r.keep = true
	r.used = Clock.game_s
	r.sec = maxi(_tier(r), 1)
	security.give_key(peer, r.id)
	_tell_own(peer)
	_tell_facts(r)
	cars._keep(r)


## It isn't theirs any more: sold.
func give_up(key: String) -> void:
	var r: Cars.Row = cars.rows.get(int((_state.own as Dictionary).get(key, 0)))
	(_state.own as Dictionary).erase(key)
	(_state.lost as Dictionary).erase(key)
	if r != null:
		r.theft.erase("mine")
		cars._keep(r)
	for peer: int in players.bodies:
		if Wallet.key_of(peer) == key:
			_tell_own(peer)


func call_car(peer: int) -> void:
	if not Net.is_host() or not players.bodies.has(peer):
		return
	var id := own(peer)
	var r: Cars.Row = cars.rows.get(id)
	var at := (players.bodies[peer] as Body).at()
	if r == null:
		note(peer, "YOUR CAR IS GONE. LOWTIDE AUTO MIGHT FIND IT" if (_state.lost as Dictionary).has(Wallet.key_of(peer)) else "YOU DON'T HAVE A CAR OF YOUR OWN. LOWTIDE AUTO DOES THE PAPERS")
	elif coming.has(peer):
		note(peer, "IT'S ON ITS WAY")
	elif not r.riders.is_empty():
		note(peer, "SOMEBODY IS IN IT")
	elif r.at.distance_to(at) < FOUND:
		r.honk = 0.3
		note(peer, "IT'S RIGHT HERE, %s" % _way(at, r.at))
	elif r.shape != null and r.shape.lost_wheels() > 0:
		note(peer, "IT ISN'T GOING ANYWHERE LIKE THAT")
	else:
		var c: Dictionary = Gear.tools().call
		coming[peer] = [id, clampf(float(c.s) + r.at.distance_to(at) / float(c.speed), float(c.s), float(c.most))]
		note(peer, "IT'S ON ITS WAY")


static func _way(from: Vector3, to: Vector3) -> String:
	var d := to - from
	return "%d FT %s" % [roundi(d.length() * 3.281 / 10.0) * 10, ["NORTH", "NORTHEAST", "EAST", "SOUTHEAST", "SOUTH", "SOUTHWEST", "WEST", "NORTHWEST"][posmod(roundi(atan2(d.x, -d.z) / (PI / 4.0)), 8)]]


## The closest curb nobody can see at this moment.
func curb(near: Vector3) -> Dictionary:
	var best := {}
	var least := 500.0
	for s: Dictionary in parking:
		var at := Vector3(float(s.x), float(s.y), float(s.z))
		var d := at.distance_to(near)
		if d >= least or not _unseen(at) or cars.rows.values().any(func(o: Cars.Row) -> bool: return o.at.distance_squared_to(at) < 36.0):
			continue
		least = d
		best = s
	return best


func _unseen(at: Vector3) -> bool:
	for b: Body in players.bodies.values():
		var d := b.at().distance_to(at)
		if d < BLIND:
			return false
		for up: float in ([] if d >= HIDDEN else [0.4, 1.2, 2.0]):      # behind a wall, not a low one
			if not _wall(b.at() + Vector3.UP * 1.6, at + Vector3.UP * up):
				return false
	return true


## Only what stays where it is: a truck in between drives off again.
func _wall(from: Vector3, to: Vector3) -> bool:
	var w := police.combat.world
	return not w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(w.from_world(from.x, from.y, from.z), w.from_world(to.x, to.y, to.z), 1)).is_empty()


func _arrives(peer: int) -> void:
	var r: Cars.Row = cars.rows.get(int(coming[peer][0]))
	if r == null or not r.riders.is_empty() or not players.bodies.has(peer):
		coming.erase(peer)
		return
	if not _unseen(r.at):              # somebody would see it go
		return
	var at := (players.bodies[peer] as Body).at()
	var s := curb(at)
	if s.is_empty():
		return
	coming.erase(peer)
	park(r, s)
	_tell_own(peer)
	note(peer, "YOUR CAR: %s" % _way(at, r.at))


func park(r: Cars.Row, s: Dictionary) -> void:
	if r.car != null and r.car.drivetrain.running:
		r.car.drivetrain.running = false
	cars.put(r, Vector3(float(s.x), float(s.y) + float(Models.row(r.model).shape.ride) + 0.03, float(s.z)), Quaternion(Vector3.UP, float(s.yaw)))
	r.sec |= Lock.LOCKED | Lock.COLD
	cars._keep(r)


## Got out, engine off: it locks itself. Left running it stands open, and that is what happens to open cars.
func _mind_own(hour: bool) -> void:
	for key: String in (_state.own as Dictionary).keys():
		var r: Cars.Row = cars.rows.get(int(_state.own[key]))
		if r == null:
			if int(_state.own[key]) != 0 and not (_state.lost as Dictionary).has(key):
				_state.lost[key] = {"model": "marquess", "color": 0}      # at the bottom of the bay, or worse
			continue
		if not r.riders.is_empty():
			r.theft.left = Clock.game_s
			continue
		var on := r.car != null and r.car.drivetrain.running or r.car == null and bool(r.kept.get("running", false))
		if not on and r.sec & Lock.LOCKED == 0 and _off(r.at) > 3.5:
			r.sec |= Lock.LOCKED | Lock.COLD
			r.signals = Cars.F.LEFT | Cars.F.RIGHT
			get_tree().create_timer(0.35).timeout.connect(func() -> void: r.signals = 0)
			cars._keep(r)
		if hour and r.sec & Lock.LOCKED == 0 and Clock.game_s - float(r.theft.get("left", Clock.game_s)) > float(Gear.tools().locked_away) * 3600.0 and _off(r.at) > 90.0 and _dice.randf() < float(Gear.tools().risk):
			lose(key, r)


## Somebody took it.
func lose(key: String, r: Cars.Row) -> void:
	_state.lost[key] = {"model": r.model, "color": r.color, "dents": r.shape.bytes() if r.shape != null else PackedByteArray(), "sec": maxi(_tier(r), 1), "vin": int(r.theft.get("vin", r.id))}
	for peer: int in players.bodies:
		if Wallet.key_of(peer) == key:
			note(peer, "SOMEBODY TOOK YOUR %s. YOU LEFT IT RUNNING" % String(Models.row(r.model).name).to_upper())
	Events.post(&"car_stolen", [r.id, 0, 0])
	cars.remove(r.id)
	for peer: int in players.bodies:
		if Wallet.key_of(peer) == key:
			_tell_own(peer)


func lost(peer: int) -> Dictionary:
	return (_state.lost as Dictionary).get(Wallet.key_of(peer), {})


## The garage found it. s: a curb, as in places.json.
func bring_back(peer: int, s: Dictionary) -> Cars.Row:
	var x := lost(peer)
	var r := cars.add(String(x.model), int(x.color), Vector3(float(s.x), float(s.y) + 0.03, float(s.z)), float(s.yaw))
	r.theft = {"bugs": [], "cut": true, "vin": int(x.get("vin", r.id)), "tier": int(x.get("sec", 1))}
	Dossier.other[r.id] = int(r.theft.vin)
	make_own(peer, r)
	r.sec |= Lock.LOCKED | Lock.COLD
	return r


# ----------------------------------------------------------------------------------------------------------------- a tick
func _off(at: Vector3) -> float:
	var d := INF
	for b: Body in players.bodies.values():
		d = minf(d, b.at().distance_to(at))
	return d


func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 2 or Game.state == null:
		return
	var t0 := Cost.begin()
	var dt := EVERY * Clock.DT
	for id: int in calling.keys():
		_calls(id, dt)
	for peer: int in players.bodies:
		if gear_of(peer) & Gear.SWEEPER:
			_listen(peer, dt)
	for peer: int in coming.keys():
		coming[peer][1] = float(coming[peer][1]) - dt
		if float(coming[peer][1]) <= 0.0 and Clock.tick_count % (EVERY * 5) == 2:
			_arrives(peer)
	if Clock.tick_count % (EVERY * 5) == 2:
		var h := int(Clock.game_s / 3600.0)
		_mind_own(h != int(_state.get("hour", h)))
		_state["hour"] = h
	Cost.end(&"theft", t0)


## The sweeper in their pocket beeps, faster the closer. Right at it, that's where it is.
func _listen(peer: int, dt: float) -> void:
	var b: Body = players.bodies[peer]
	if b.mode != Body.Mode.GROUND or b.velocity.length() > 5.0:
		return
	var at := b.at()
	var least := float(Gear.row("sweeper").reach)
	var car: Cars.Row = null
	var bug := {}
	for r: Cars.Row in cars.near_:
		if r.at.distance_squared_to(at) > 100.0 or r.trip != null or r.npc or r.vel.length() > 0.5:
			continue
		for x: Dictionary in bugs(r):
			if bool(x.get("found", false)):
				continue
			var p := r.xf() * Gear.spot(String(x.hide), Models.row(r.model).shape)
			var d := Vector2(p.x - at.x, p.z - at.z).length()
			if d < least:
				least = d
				car = r
				bug = x
	if car == null:
		_sweep.erase(peer)
		return
	Net.calls.send(&"sweep", clampf(1.0 - (least - 0.5) / float(Gear.row("sweeper").reach), 0.05, 1.0), peer)
	_sweep[peer] = float(_sweep.get(peer, 0.0)) + dt if least < SWEEPS else 0.0
	if float(_sweep[peer]) < float(Gear.row("sweeper").s):
		return
	_sweep.erase(peer)
	for x: Dictionary in _own_up(car):
		if x.hide == bug.hide:
			x.found = true
	_tell_facts(car)
	cars._keep(car)
	note(peer, "%s %s" % [Gear.bugs().kinds[bug.kind].name, Gear.bugs().hides[bug.hide].name])
