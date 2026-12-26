extends Node
## Breakfast in the lobby of a hotel: those who stay there come down one after the other, fill a plate, sit down with it, and go back
## up. Their rooms are locked and empty meanwhile, and what they have on them can be had at the table.
##
##   who comes: whoever is upstairs and doesn't have to be anywhere, once a day. Some already sit there when somebody walks in
##   players: a plate for whoever has a room, everybody else pays
##
## The host decides. `row.buffet` and `row.meals` of a room (src/interiors/plan.gd) are where things stand. docs/systems/inn.md

const Inn := preload("res://src/economy/inn.gd")
const Maids := preload("res://src/economy/maids.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Residents := preload("res://src/pop/residents.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const EVERY := 15
const STEP := 0.5                  # s between two looks
const EAT := 15 | 11 << 4          # gestures: src/view/person.gd
const DRINK := 15 | 12 << 4
enum P { RISE, BUFFET, TABLE, BACK }

## Somebody on their way to a plate, or with one.
class Meal:
	var l: Life
	var r: Rooms.Room
	var k := 0                     # their room
	var sit := 0                   # which chair
	var p := P.RISE
	var t := 0.0                   # s at it
	var stays := 0.0               # s they take to eat

var inn: Inn
var vault: Vault
var meals: Array[Meal] = []
var _been: Dictionary = {}         # slot -> day they have had it
var _next: Dictionary = {}         # door -> tick the next one may come down
var _dice: RandomNumberGenerator


func setup(p_inn: Inn) -> void:
	inn = p_inn
	vault = p_inn.vault
	inn.breakfast = self


func _ready() -> void:
	Net.calls.on(&"inn_meal", _served)
	vault.burglary.inside.went.connect(_went)
	if Net.is_host() and Game.state != null:
		_dice = Game.state.rng.stream("breakfast")
		Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"inn_meal")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


static func numbers() -> Dictionary:
	return Inn.table().breakfast


## Every machine: is there any, now?
static func served(r: Rooms.Room) -> bool:
	var h := fposmod(Clock.game_s, Inn.DAY) / Inn.HOUR
	return r.row.has("buffet") and h >= float(numbers().from) and h < float(numbers().to)


func of(l: Life) -> Meal:
	for m in meals:
		if m.l == l:
			return m
	return null


## Host, src/pop/residents.gd: where they are at it. `sits`: on a chair.
func place(l: Life) -> Dictionary:
	var m := of(l)
	return _spot(m, m.p) if m != null else {}


func _spot(m: Meal, p: int) -> Dictionary:
	match p:
		P.BUFFET: return m.r.row.buffet
		P.TABLE:
			var at: Dictionary = (m.r.row.meals[m.sit] as Dictionary).duplicate()
			at.sits = true
			return at
	return Maids._spot(m.r, m.k, Maids.P.BED)


## By way of the front of the lobby: from there the way to everything is free.
func _go(m: Meal, p: int) -> void:
	var from := _spot(m, m.p)
	var to := _spot(m, p)
	var a: Array = (from.way as Array).duplicate()
	a.append(from.at)
	var b: Array = (to.way as Array).duplicate()
	b.append(to.at)
	a.reverse()
	var pts := PackedVector3Array((a + b).map(func(q: Array) -> Vector3: return m.r.spot(q)))
	pts[0] = m.l.at
	m.p = p as P
	m.t = 0.0
	vault.residents.clean_on(m.l, pts)


# ------------------------------------------------------------------------------------------------------------ the host
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 12:
		return
	var t0 := Cost.begin()
	for r: Rooms.Room in vault.burglary.inside.live:
		if Inn.rooms(r).is_empty() or not r.row.has("meals") or not served(r) or not vault.of_room.has(r) or not vault.is_open(vault.of_room[r]):
			continue
		if not _next.has(r.door):      # some have been at it for a while
			_next[r.door] = Clock.tick_count + 8 * Clock.TICK_HZ
			if _nobody(r):
				for k in _dice.randi_range(1, 2):
					_come(r, true)
		elif Clock.tick_count >= int(_next[r.door]):
			_next[r.door] = Clock.tick_count + int(_dice.randf_range(0.7, 1.4) * float(numbers().every) * Clock.TICK_HZ)
			_come(r, false)
	for m: Meal in meals.duplicate():
		_eat(m)
	Cost.end(&"breakfast", t0)


## No player in there who would see them appear?
func _nobody(r: Rooms.Room) -> bool:
	for b: Body in vault.players.bodies.values():
		if r.holds(b.at()):
			return false
	return true


func _come(r: Rooms.Room, sits: bool) -> void:
	var free: Array = range((r.row.meals as Array).size())
	for m in meals:
		if m.r == r:
			free.erase(m.sit)
			if m.p < P.TABLE and not sits:
				return                 # one at a time at the buffet
	if free.is_empty():
		return
	for l: Life in vault.residents.lives:
		if l.one.home != r.door or int(_been.get(l.one.slot, -1)) == Clock.day() or not l.booked.is_empty():
			continue
		var k := inn.room_of(l)
		if k < 0 or k >= Inn.rooms(r).size() or inn._renter(r, k) != "" or _watched(r, k):
			continue
		var m := Meal.new()
		m.l = l
		m.r = r
		m.k = k
		m.sit = free[_dice.randi() % free.size()]
		m.p = P.TABLE if sits else P.RISE
		m.stays = _dice.randf_range(0.8, 1.25) * float(numbers().stays) * (0.6 if sits else 1.0)
		meals.append(m)
		if vault.residents.come_down(l, r.door, Clock.game_s + 5400.0):
			_been[l.one.slot] = Clock.day()
			return
		meals.erase(m)


## Somebody stands in that room and would see them come out of thin air.
func _watched(r: Rooms.Room, k: int) -> bool:
	return vault.players.bodies.values().any(func(b: Body) -> bool: return Inn.room_at(r, b.at()) == k)


func _eat(m: Meal) -> void:
	var l := m.l
	if l.mode in [Residents.M.BODY, Residents.M.GONE] or l.scared > 0.0 or l.fled or not Residents.keeps(l) or l.nook.is_empty() or int(l.nook[1]) != Residents.GUEST:
		meals.erase(m)
		if l.mode != Residents.M.BODY and l.mode != Residents.M.GONE:
			vault.residents.done(l)
		return
	var doors: Node = vault.holdup.doors
	var leaf := Inn.leaf(m.r, m.k)
	if l.mode == Residents.M.WALK and m.p in [P.BUFFET, P.BACK] and doors.handle(leaf).distance_to(l.at + Vector3.UP) < 1.5:
		doors.let(leaf, l.at)
	if l.mode != Residents.M.OUT or l.held > 0.0 or vault.minds.busy.has(l):
		return
	m.t += STEP
	match m.p:
		P.RISE:
			if m.t >= 2.0:
				_go(m, P.BUFFET)
		P.BUFFET:
			l.gesture = Residents.BAGGING
			if m.t >= float(numbers().fills):
				_go(m, P.TABLE)
		P.TABLE:
			l.gesture = DRINK if fmod(m.t, 16.0) > 11.0 else EAT
			if m.t >= m.stays:
				_go(m, P.BACK)
		P.BACK:
			if not _watched(m.r, m.k):     # behind a door that is shut: src/pop/residents.gd shows nobody who is awake up there
				meals.erase(m)
				vault.residents.gone_up(l)


func _went(r: Rooms.Room) -> void:
	_next.erase(r.door)
	for m: Meal in meals.duplicate():
		if m.r == r:
			meals.erase(m)
			vault.residents.done(m.l)


# ------------------------------------------------------------------------------------------------------------ players
func price(peer: int, r: Rooms.Room) -> int:
	return 0 if inn.own(peer, r) >= 0 else int((numbers().price as Array)[clampi(int(r.of.get("tier", 0)), 0, 2)])


## Host.
func serve(peer: int, r: Rooms.Room) -> void:
	var b: Body = vault.players.bodies[peer]
	if b.eats > Clock.tick_count:
		return
	var due := price(peer, r)
	if due > 0 and not Wallet.pay(peer, due, &"food"):
		vault.note(peer, "NOT ENOUGH CASH")
		return
	Net.calls.send(&"inn_meal", peer)


func _served(_from: int, peer: int) -> void:
	var b: Body = vault.players.bodies.get(peer)
	if b != null:
		b.eats = Clock.tick_count + int(float(numbers().bites) * Clock.TICK_HZ)
		b.meal = 1
		b.awake = Clock.tick_count + int(float(numbers().wakes) * Clock.TICK_HZ)
