extends Node
## Whose the cars at the curbs are, what happens when somebody works on one, and what the owner does about it.
## docs/systems/security.md. The rules of the locks are in lock.gd, the hands in src/actors/body.gd (Mode.BREAK).
##
## Host only, apart from the keys: every machine knows its own player's. A car nobody has touched costs nothing here,
## except for the few with a dog in them.

const Lock := preload("res://src/vehicles/security/lock.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Minds := preload("res://src/pop/minds.gd")
const Residents := preload("res://src/pop/residents.gd")
const Senses := preload("res://src/pop/senses.gd")
const Folk := preload("res://src/pop/folk.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const M := Residents.M
const EVERY := 6                   # ticks
const GONE := 12.0                 # m from where it stood: stolen
const NEAR := 450.0                # m between an owner's doors and their car, at most
const CARES := 160.0               # m from which an owner comes running
const SMELLS := 2.6                # m, a dog
const BITE := 14.0
const Dossier := preload("res://src/police/dossier.gd")      # for the plate
const LEARN := 0.06                # how much better we get with every lock

signal barked(row: Cars.Row)                       # every machine
signal stolen(row: Cars.Row, by: int)               # host
signal noted(text: String)                         # every machine: for our own player

class Watch:                       # a car somebody has worked on
	var row: Cars.Row
	var at := Vector3.ZERO         # where it stood
	var by := 0                    # who, a person id
	var alarm := 0.0               # s left of it
	var dies := -1.0               # s until the hidden switch cuts in
	var shouted := false           # the owner has seen them at it
	var idle := 0.0

var cars: Cars
var minds: Minds
var residents: Residents
var players: Players
var watched: Dictionary = {}       # car -> Watch
var dogs: Array[int] = []          # cars with one
var coming: Array = []             # [Life, car]: owners on their way out
var _woof: Dictionary = {}         # car -> tick it may bark again
var _thefts: Array                 # part of the save: [{due (game s), x, y, z, desc, car, owner}]
var _owned: Dictionary = {}        # slot -> car
var _told: Dictionary = {}         # car -> true: that it was stolen is on its way to the police
var _dice: RandomNumberGenerator


func setup(p_cars: Cars, p_minds: Minds) -> void:
	cars = p_cars
	minds = p_minds
	residents = minds.residents
	players = cars.players


func _ready() -> void:
	Net.calls.on(&"keys", _told_keys)
	Net.calls.on(&"bark", func(_from: int, id: int) -> void:
		if cars.rows.has(id):
			barked.emit(cars.rows[id]))
	Net.calls.on(&"lock_note", func(_from: int, t: String) -> void: noted.emit(t))
	if not Net.is_host():
		return
	_dice = Game.state.rng.stream("security")
	_thefts = Game.state.police.get_or_add("thefts", [])
	for r: Cars.Row in cars.rows.values():
		r.sec &= ~Lock.ALARM               # nobody would switch it off
		if r.owner >= 0:
			_owned[r.owner] = r.id
		if r.sec & Lock.DOG:
			dogs.append(r.id)
	for r: Cars.Row in cars.rows.values():
		if r.whose:
			_give_owner(r)
	cars.parked.connect(_give_owner)
	cars.touched.connect(_touched)
	minds.said_to.connect(_asked)
	players.entered.connect(_welcome)
	for peer: int in players.bodies:
		_welcome(peer)
	residents.moved_in.connect(_left_behind)
	Net.player_ready.connect(_welcome)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"keys", &"bark", &"lock_note"]:
		Net.calls.off(n)


# --------------------------------------------------------------------------------------------------------------- whose it is
## Somebody who lives or works close by and drives that model, or any car, or nobody from here.
func _give_owner(r: Cars.Row) -> void:
	r.whose = false
	r.owner = -1
	var best: Folk.One = null
	var least := INF
	for l in residents.lives:
		var o := l.one
		if o.car == "" or _owned.has(o.slot) or l.mode == M.GONE:
			continue
		var d := INF
		for door: int in [o.home, o.work]:
			if door >= 0:
				d = minf(d, residents.walks.door(door).distance_to(r.at))
		if d < NEAR and d + (0.0 if o.car == r.model else 1000.0) < least:
			least = d + (0.0 if o.car == r.model else 1000.0)
			best = o
	r.theft.pay = float(best.pay) if best != null else -1.0
	if best != null:
		r.owner = best.slot
		_owned[best.slot] = r.id
	r.sec = Lock.roll(r.model, _dice.randf(), float(best.pay) if best != null else 700.0, _dice)
	if r.sec & Lock.DOG:
		dogs.append(r.id)
	cars._keep(r)


## Somebody new lives there now, and the car outside was never theirs.
func _left_behind(l: Life) -> void:
	var r: Cars.Row = cars.rows.get(int(_owned.get(l.one.slot, 0)))
	_owned.erase(l.one.slot)
	if r != null and r.owner == l.one.slot:
		r.owner = -1


## Their life, or null: nobody from here.
func owner_of(r: Cars.Row) -> Life:
	return residents.lives[r.owner] if r.owner >= 0 and r.owner < residents.lives.size() and _owned.get(r.owner, 0) == r.id else null


# -------------------------------------------------------------------------------------------------------------------- keys
func _keys_of(peer: int) -> Array:
	return (Game.state.people.get_or_add("keys", {}) as Dictionary).get_or_add(Wallet.key_of(peer), [])


func _skill_of(peer: int) -> float:
	return float((Game.state.people.get_or_add("knack", {}) as Dictionary).get(Wallet.key_of(peer), 0.0))


func _welcome(peer: int) -> void:
	if players.bodies.has(peer):
		_tell_keys(peer)


func _tell_keys(peer: int) -> void:
	var list := _keys_of(peer).filter(func(id: int) -> bool: return cars.rows.has(id))
	_hand(players.bodies[peer], list, _skill_of(peer))
	if peer != Net.my_peer() and Net.is_ready(peer):
		Net.calls.send(&"keys", [list, _skill_of(peer)], peer)


func _told_keys(_from: int, x: Array) -> void:
	if players.mine() != null:
		_hand(players.mine(), x[0], float(x[1]))


static func _hand(b: Body, list: Array, knack: float) -> void:
	b.keys.clear()
	for id: int in list:
		b.keys[id] = true
	b.knack = knack


func give_key(peer: int, id: int) -> void:
	if not _keys_of(peer).has(id):
		_keys_of(peer).append(id)
	if players.bodies.has(peer):
		_tell_keys(peer)


## Taken away again, whoever holds it.
func take_key(key: String, id: int) -> void:
	((Game.state.people.get_or_add("keys", {}) as Dictionary).get(key, []) as Array).erase(id)
	for peer: int in players.bodies:
		if Wallet.key_of(peer) == key:
			_tell_keys(peer)


## The one that belongs to that life, or null.
func car_of(slot: int) -> Cars.Row:
	return cars.rows.get(int(_owned.get(slot, 0)))


## Someone with their hands up is told to hand it over.
func _asked(peer: int, l: Life, what: String) -> void:
	if what != "threaten" or l.gesture != Residents.HANDS or not _owned.has(l.one.slot):
		return
	var r: Cars.Row = cars.rows.get(int(_owned[l.one.slot]))
	if r == null or r.sec & Lock.COLD == 0 or _keys_of(peer).has(r.id):
		return
	give_key(peer, r.id)
	_say.call_deferred(l, "take_key")
	var to := r.at - l.at
	var way: String = ["NORTH", "NORTHEAST", "EAST", "SOUTHEAST", "SOUTH", "SOUTHWEST", "WEST", "NORTHWEST"][posmod(roundi(atan2(to.x, -to.z) / (PI / 4.0)), 8)]
	Net.calls.send(&"lock_note", "KEY: %s, %d FT %s" % [String(Models.row(r.model).name).to_upper(), roundi(to.length() * 3.281 / 10.0) * 10, way], peer)


func _say(l: Life, what: String) -> void:
	if not is_inside_tree():           # it comes a moment later, and we may have left by then
		return
	minds.say(l, minds.talk.line(l.one.slot, what))


# ------------------------------------------------------------------------------------------------------------ what is done
func _touched(r: Cars.Row, what: String, b: Body) -> void:
	var peer := _peer_of(b)
	if peer == 0 or b.keys.has(r.id) and what != "start":
		return
	var w: Watch = watched.get(r.id)
	if w == null:
		w = Watch.new()
		w.row = r
		w.at = r.at
		watched[r.id] = w
	w.by = Players.id_of(peer)
	w.idle = 0.0
	var table := Lock.table()
	match what:
		"slim": minds.deed("car_break_in", w.by, b.at())
		"stuck": Net.calls.send(&"lock_note", "NOTHING IN THERE TO PULL ON: A NEWER LOCK", peer)
		"open":
			(Game.state.people.get_or_add("knack", {}) as Dictionary)[Wallet.key_of(peer)] = minf(_skill_of(peer) + LEARN, 1.0)
			_tell_keys(peer)
			_bite(r, b)
		"smash":
			minds.deed("car_break_in", w.by, b.at(), float(table.smash_loud))
			_sound(w)
			_bite(r, b)
		"immobilizer", "tow": _sound(w)     # it feels being tilted too
		"start":
			if b.keys.has(r.id):
				w.alarm = minf(w.alarm, 0.0)
			elif r.sec & Lock.HOT and r.sec & Lock.KILL:
				w.dies = Lock.DIES
	cars._keep(r)


func _peer_of(b: Body) -> int:
	for peer: int in players.bodies:
		if players.bodies[peer] == b:
			return peer
	return 0


func _bite(r: Cars.Row, b: Body) -> void:
	if r.sec & Lock.DOG == 0:
		return
	r.sec &= ~Lock.DOG                 # out past us and away
	dogs.erase(r.id)
	Net.calls.send(&"bark", r.id)
	minds.combat.bite(Players.id_of(_peer_of(b)), BITE)


## Horn and lights, for half a minute.
func _sound(w: Watch) -> void:
	if not Lock.alarmed(w.row.sec) or w.alarm > 0.0:
		return
	w.alarm = float(Lock.table().alarm_for)
	w.row.sec |= Lock.ALARM
	minds.deed("car_break_in", w.by, w.at, float(Lock.table().alarm_loud))
	_call_owner(w)


func _call_owner(w: Watch) -> void:
	var l := owner_of(w.row)
	if l == null or coming.any(func(c: Array) -> bool: return c[0] == l):
		return
	if (l.at if l.mode != M.IN else residents.walks.door(l.plan[l.k].place)).distance_to(w.at) > CARES:
		return
	var to := w.at + (w.row.xf().basis.x * Vector3(1, 0, 1)).normalized() * (3.0 if w.row.xf().basis.x.dot(residents.walks.at[residents.walks.nearest(w.at)] - w.at) > 0.0 else -3.0)
	if l.mode == M.IN and residents.call_out(l, to) or l.mode == M.OUT or l.mode == M.WALK:
		coming.append([l, w])


# ----------------------------------------------------------------------------------------------------------------- a tick
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 0 or Game.state == null:
		return
	var t0 := Cost.begin()
	var dt := EVERY * Clock.DT
	for id: int in dogs:
		_sniff(id)
	for id: int in watched.keys():
		if not _watch(watched[id], dt):
			watched.erase(id)
	for i in range(coming.size() - 1, -1, -1):
		if not _comes(coming[i][0], coming[i][1]):
			coming.remove_at(i)
	if Clock.tick_count % (EVERY * 10) == 0:
		_due()
	Cost.end(&"security", t0)


func _sniff(id: int) -> void:
	var r: Cars.Row = cars.rows.get(id)
	if r == null or r.sec & Lock.COLD == 0 or Clock.tick_count < int(_woof.get(id, 0)):
		return
	for b: Body in players.bodies.values():
		if b.at().distance_to(r.at) < SMELLS + 1.0 and b.health > 0.0 and b.mode != Body.Mode.RIDE:
			_woof[id] = Clock.tick_count + 26
			Net.calls.send(&"bark", id)
			for l: Life in residents.out.values():
				if l.mode != M.BODY and l.at.distance_to(r.at) < 26.0:
					l.gaze = r.at
					l.gaze_t = maxf(l.gaze_t, 1.5)
			return


## false: nobody has to look at it any more.
func _watch(w: Watch, dt: float) -> bool:
	var r := w.row
	if not cars.rows.has(r.id):
		return false
	if r.sec & Lock.ALARM:
		w.alarm -= dt
		var on := w.alarm > 0.0
		var beat := fmod(w.alarm, 1.0) < 0.5
		r.signals = Cars.F.LEFT | Cars.F.RIGHT if on and beat else 0
		if on and beat:
			r.honk = maxf(r.honk, 0.25)
		if not on:
			r.sec &= ~Lock.ALARM
		elif int(w.alarm / dt) % 25 == 0:
			for l: Life in residents.out.values():
				if l.mode != M.BODY and l.at.distance_to(r.at) < float(Lock.table().alarm_loud):
					l.gaze = r.at
					l.gaze_t = maxf(l.gaze_t, 2.0)
	if w.dies > 0.0 and r.riders.has(0):
		w.dies -= dt
		if w.dies <= 0.0 and r.sec & Lock.KILL:
			r.sec |= Lock.COLD         # whoever drives it: src/vehicles/cars.gd _drive()
	var l := owner_of(r)
	var b: Body = players.bodies.get(Players.peer_of(w.by))
	if l != null and b != null and not w.shouted and l.mode != M.IN and l.mode != M.GONE and l.at.distance_to(b.at()) < 40.0 and (b.mode == Body.Mode.BREAK or b.mode == Body.Mode.RIDE and b.ride == r.id) and minds.sees(l, b) > 0.05:
		_caught(w, l, b)
	if r.at.distance_to(w.at) > GONE and r.riders.has(0):
		_stolen(w)
		return r.sec & Lock.ALARM != 0 or r.riders.has(0) and w.dies > 0.0
	w.idle += dt
	return w.idle < 60.0 or r.sec & Lock.ALARM != 0


## The owner sees them at it.
func _caught(w: Watch, l: Life, b: Body) -> void:
	w.shouted = true
	_say(l, "my_car")
	residents.halt(l, 4.0, b.at())
	var peer := Players.peer_of(w.by)
	minds.call_in(l, _crime(w, minds.deed_seen("car_theft", l, peer, maxf(minds.sees(l, b, true), 0.3)), l))


## An owner on the way out: what do they find?
func _comes(l: Life, w: Watch) -> bool:
	if l.mode == M.GONE or l.mode == M.BODY or l.scared > 0.0:
		return false
	if l.at.distance_to(w.at) > 9.0:
		return l.mode == M.WALK
	if not cars.rows.has(w.row.id) or w.row.at.distance_to(w.at) > GONE:
		_say(l, "no_car")
		_hurry(w.row.id, l)
	residents.halt(l, 7.0, w.at)
	w.alarm = minf(w.alarm, 3.0)           # they have the button for it
	return false


## What is said about it on the phone.
func _crime(w: Watch, rec: Dictionary, l: Life) -> Dictionary:
	var c := rec.duplicate(true)
	c.merge({"what": "car_theft", "by": w.by, "witness": l.one.id if l != null else 0, "x": w.at.x, "y": w.at.y, "z": w.at.z, "at": Clock.game_s, "case": 0, "by_ear": false, "sure": float(rec.get("sure", 0.5)),
		"car": {"model": w.row.model, "color": w.row.color}, "plates": [Dossier.plate(w.row.id)]}, true)
	return c


# ----------------------------------------------------------------------------------------------------------------- it's gone
func _stolen(w: Watch) -> void:
	if _told.has(w.row.id):
		return
	_told[w.row.id] = true
	stolen.emit(w.row, w.by)
	var r := w.row
	var l := owner_of(r)
	Events.post(&"car_stolen", [r.id, w.by, l.one.id if l != null else 0])
	if r.owner >= 0:
		_owned.erase(r.owner)
	r.owner = -1
	minds.deed("car_theft", w.by, w.at)
	if w.shouted:
		return
	var desc := {}
	if r.sec & Lock.CAM:                   # it is all on film, somewhere the owner can get at it
		desc = Senses.made_out(Minds.worn(w.by), 1.0)
	_thefts.append({"due": _needs(l), "x": w.at.x, "y": w.at.y, "z": w.at.z, "desc": desc, "car": {"model": r.model, "color": r.color}, "owner": l.one.slot if l != null else -1, "row": r.id})


## When they next go somewhere: that's when they notice. Nobody from here: some time today.
func _needs(l: Life) -> float:
	var now := Clock.game_s
	if l != null:
		for k in range(l.k + 1, l.plan.size()):
			if l.plan[k].at > now + 300.0 and l.plan[k].place != l.plan[l.k].place:
				return l.plan[k].at
	return now + _dice.randf_range(2.0, 9.0) * 3600.0


## They have seen it by now, whatever the plan was.
func _hurry(car: int, l: Life) -> void:
	for t: Dictionary in _thefts:
		if int(t.row) == car:
			t.due = Clock.game_s + 120.0
			t.owner = l.one.slot


func _due() -> void:
	for i in range(_thefts.size() - 1, -1, -1):
		var t: Dictionary = _thefts[i]
		if Clock.game_s < float(t.due):
			continue
		_thefts.remove_at(i)
		var l: Life = residents.lives[int(t.owner)] if int(t.owner) >= 0 else null
		if l != null and residents.out.has(l.one.id) and l.mode != M.BODY:
			_say(l, "no_car")
		Events.post(&"crime_reported", [{"what": "car_theft", "who": "", "desc": t.desc, "car": t.car, "plates": [Dossier.plate(int(t.row))], "by_ear": false, "x": t.x, "y": t.y, "z": t.z, "at": Clock.game_s, "sure": 0.6, "case": 0, "by": 0, "witness": l.one.id if l != null else 0}])
