extends Node
## Shops players own. A quarter of the ordinary ones are for sale: which, and for how much, follows from the address, so nothing
## is saved or sent for those. One signs in the shop while somebody is behind the counter (Swapline has the papers). From then on
## it makes money while it is open, and at closing time that goes into the account. docs/systems/firms.md
##
## A shop of one's own also takes marked bills over its own counter, as many a day as a shop like that could have earned. When the
## police read the account (`bank_pulled`), what lies in those books is gone. Whoever robs the place takes the day's money.
##
## The host counts; everybody knows which are taken, and an owner knows how theirs is doing (`mine`).

const Vault := preload("res://src/crime/store_security.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Rules := preload("res://src/crime/store_rules.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Residents := preload("res://src/pop/residents.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Bank := preload("res://src/economy/bank.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const TABLE := "res://data/economy/firms.json"
const DESK := 5                    # what near() in store_security.gd says for the counter of one's own shop
const DAY := 86400.0
const HOUR := 3600.0
const KEEPS := 7                   # days it remembers

signal noted(text: String)         # our own player
signal changed                     # any machine: who has what

static var _t: Dictionary = {}

var vault: Vault
var burglary: Node = null          # src/interiors/burglary.gd: what is in their pockets
var pockets: Node = null           # src/crime/pockets.gd: keys
var phone: Node = null
var taken: Dictionary = {}         # shop's number -> name of whoever has it, on every machine
var mine: Dictionary = {}          # our own: shop's number -> what the host says about it
var fresh: Dictionary = {}         # door -> true: it changed hands lately, on every machine
var _rows: Dictionary = {}         # host: place id -> {key, name, price, since, day, today, dirty, open, was, ups, more, till, shut, seen, log, ask, next}
var _of: Dictionary = {}           # place id -> Vault.Place
var _dice: RandomNumberGenerator
var _said: Dictionary = {}         # peer -> the last thing sent
var _in: Dictionary = {}           # peer -> number of the own shop they are in


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func _ready() -> void:
	table()
	vault.firms = self
	for p in vault.all:
		_of[p.id] = p
	Net.calls.on(&"firms", _told)
	Net.calls.on(&"firm_note", func(_from: int, x: String) -> void: noted.emit(x))
	if not Net.is_host() or Game.state == null:
		return
	_rows = (Game.state.stores.get_or_add("firms", {}) as Dictionary).get_or_add(String(Game.map), {})
	_dice = Game.state.rng.stream("firms")
	Clock.tick.connect(_tick)
	Net.player_ready.connect(_welcome)
	Net.player_left.connect(_left)
	Events.shop_robbed.connect(_robbed)
	Events.bank_pulled.connect(_pulled)
	_count()
	if not bool(Net.info.get("dedicated", false)):
		_welcome(Net.my_peer())


func _exit_tree() -> void:
	vault.firms = null
	for n: StringName in [&"firms", &"firm_note"]:
		Net.calls.off(n)
	if not Clock.tick.is_connected(_tick):
		return
	Clock.tick.disconnect(_tick)
	Net.player_ready.disconnect(_welcome)
	Net.player_left.disconnect(_left)
	Events.shop_robbed.disconnect(_robbed)
	Events.bank_pulled.disconnect(_pulled)


# --------------------------------------------------------------------------------------------------- what follows from the address
static func can_own(p: Vault.Place) -> bool:
	return (table().kinds as Dictionary).has(p.kind) and p.room.door >= 0


## Has whoever has it now put it up?
func for_sale(p: Vault.Place) -> bool:
	return can_own(p) and not taken.has(p.i) and Rules.share(p.id, "for_sale") < float(table().share)


static func price(p: Vault.Place) -> int:
	var s: Array = table().spread
	return roundi(day_of(p) * float(table().price) * lerpf(float(s[0]), float(s[1]), Rules.share(p.id, "price")) / 100.0) * 100


## $ on a normal day.
static func day_of(p: Vault.Place) -> float:
	return float(table().kinds[p.kind].day)


static func cost(p: Vault.Place, days: float) -> int:
	return roundi(day_of(p) * days / 10.0) * 10


static func books(p: Vault.Place) -> int:
	return int(table().kinds[p.kind].books)


static func name_of(p: Vault.Place) -> String:
	return String(p.room.of.get("name", "?")).capitalize()


## What the paper in its window says, "" = there is none.
func paper(door: int) -> String:
	if fresh.has(door):
		return "NEW\nOWNER"
	return "FOR\nSALE" if _sales().has(door) else ""


var _doors: Dictionary = {}
var _doors_for := -1

func _sales() -> Dictionary:
	if _doors_for != taken.size():
		_doors_for = taken.size()
		_doors.clear()
		for p in vault.all:
			if for_sale(p):
				_doors[p.room.door] = true
	return _doors


# -------------------------------------------------------------------------------------------------------------------- whose
## Is that shop theirs? Our own player on any machine, everybody on the host.
func owns(b: Body, p: Vault.Place) -> bool:
	if b == null or not taken.has(p.i):
		return false
	if b == vault.players.mine():
		return mine.has(p.i)
	if not Net.is_host():
		return false
	var peer: Variant = vault.players.bodies.find_key(b)
	return peer != null and has(int(peer), p)


## Host.
func has(peer: int, p: Vault.Place) -> bool:
	return _rows.has(p.id) and String(_rows[p.id].key) == Wallet.key_of(peer)


## The doors one has keys to, on the host: src/crime/pockets.gd.
func leaves(peer: int) -> Array:
	var out: Array = []
	for id: String in _rows:
		var p: Vault.Place = _of.get(id)
		if p != null and has(peer, p):
			out.append_array([p.room.leaf, p.room.rear].filter(func(x: int) -> bool: return x >= 0))
	return out


func _peer_of(key: String) -> int:
	for peer: int in vault.players.bodies:
		if Wallet.key_of(peer) == key:
			return peer
	return 0


## Works behind its counter, whether they are there right now or not.
func clerk_of(p: Vault.Place) -> String:
	var staff: Array = vault.residents.folk.staff.get(p.room.door, [])
	return vault.residents.folk.all[int(staff[0])].name if not staff.is_empty() else "Somebody"


func note(peer: int, text: String) -> void:
	Net.calls.send(&"firm_note", text, peer)


func buzz(key: String, p: Vault.Place, title: String, text: String, route: bool = false) -> void:
	var peer := _peer_of(key)
	if peer != 0 and phone != null:
		phone.buzz(peer, "swapline", title, text, ["route", p.room.at] if route else ["go", "shop", p.i])


# -------------------------------------------------------------------------------------------------------------- bought and sold
## "" = it is theirs, or what is wrong.
func buy(peer: int, p: Vault.Place) -> String:
	var b: Body = vault.players.bodies.get(peer)
	if b == null or not for_sale(p):
		return "Somebody else was faster"
	if not p.room.holds(b.at()) or not vault.staffed(p):
		return "You have to sign in the shop, while it is open"
	if _rows.values().filter(func(r: Dictionary) -> bool: return r.key == Wallet.key_of(peer)).size() >= int(table().most):
		return "Three shops are as many as one person can look after"
	var sum := price(p)
	if not Bank.pay(peer, sum, name_of(p)):
		return "Not enough in the bank for that"
	_rows[p.id] = {"key": Wallet.key_of(peer), "name": phone.name_of(peer) if phone != null else "", "price": sum, "since": Clock.game_s,
		"day": int(Clock.game_s / DAY), "today": 0.0, "dirty": 0, "open": vault.is_open(p), "was": Clock.game_s, "luck": 1.0, "ups": {}, "more": 1.0, "till": 0.0,
		"shut": 0.0, "seen": Clock.game_s, "log": [], "ask": -1, "asked": 0.0, "next": Clock.game_s + _between(table().ask) * DAY}
	_changed()
	pockets.call(&"_tell", peer)
	var l: Life = vault.holdup.stores[p.i].clerk
	if l != null:
		vault.minds.say(l, vault.minds.talk.line(l.one.slot, "boss_new"))
		vault.minds.deed_seen("favor", l, peer, 0.95)
	return ""


## What one gets for it.
static func worth(r: Dictionary, p: Vault.Place) -> int:
	var sum := float(r.price) * float(table().back)
	for u: String in r.ups:
		if bool(table().ups[u].once):
			sum += cost(p, float(table().ups[u].cost)) * float(table().ups_back)
	return roundi(sum / 10.0) * 10


func sell(peer: int, p: Vault.Place) -> bool:
	if not has(peer, p):
		return false
	_settle(p, _rows[p.id])
	_give_up(p)
	pockets.call(&"_tell", peer)
	return true


func _give_up(p: Vault.Place) -> void:
	var r: Dictionary = _rows[p.id]
	_pay(String(r.key), worth(r, p), "Sold: %s" % name_of(p))
	_rows.erase(p.id)
	_changed()


## Into an account, whether they are here or not.
func _pay(key: String, sum: int, what: String) -> void:
	var peer := _peer_of(key)
	if peer != 0:
		Bank.change(peer, sum, what)
	else:
		Bank.book(key, sum, what)


func improve(peer: int, p: Vault.Place, what: String) -> bool:
	if not has(peer, p) or not (table().ups as Dictionary).has(what):
		return false
	var r: Dictionary = _rows[p.id]
	var u: Dictionary = table().ups[what]
	if (r.ups as Dictionary).has(what) and (float(r.ups[what]) == 0.0 or float(r.ups[what]) > Clock.game_s) or not Bank.pay(peer, cost(p, float(u.cost)), "%s: %s" % [name_of(p), u.name]):
		return false
	r.ups[what] = Clock.game_s + float(u.days) * DAY if float(u.days) > 0.0 else 0.0
	_tell(peer)
	return true


## yes or no to what whoever works there wants to know.
func answer(peer: int, p: Vault.Place, yes: bool) -> bool:
	if not has(peer, p) or int(_rows[p.id].ask) < 0:
		return false
	var r: Dictionary = _rows[p.id]
	var a: Dictionary = table().asks[int(r.ask)]["yes" if yes else "no"]
	var sum := cost(p, float(a.get("cost", 0.0)))
	if sum > 0 and not Bank.pay(peer, sum, "%s: %s" % [name_of(p), a.say]):
		return false
	if sum < 0:
		_pay(String(r.key), -sum, "%s: %s" % [name_of(p), a.say])
	_decide(r, a)
	_tell(peer)
	return true


func _decide(r: Dictionary, a: Dictionary) -> void:
	r.ask = -1
	r.next = Clock.game_s + _between(table().ask) * DAY
	if float(a.get("days", 0.0)) > 0.0:
		r.more = float(a.more)
		r.till = Clock.game_s + float(a.days) * DAY


func _between(x: Array) -> float:
	return _dice.randf_range(float(x[0]), float(x[1]))


# -------------------------------------------------------------------------------------------------------------- over the counter
## $ of marked bills in their pockets.
static func marked(swag: Array) -> int:
	var sum := 0
	for t: Array in swag:
		if String(t[0]).contains("MARKED"):
			sum += int(t[1])
	return sum


## $ more its books can take today.
func left(b: Body, p: Vault.Place) -> int:
	var r: Dictionary = mine.get(p.i, {}) if b == vault.players.mine() and not Net.is_host() else _rows.get(p.id, {})
	return 0 if r.is_empty() or float(r.shut) > Clock.game_s else maxi(books(p) - int(r.dirty), 0)


func near(b: Body, p: Vault.Place) -> int:
	return DESK if owns(b, p) and p.room.row.has("register") and vault.staffed(p) and Holdup._off(p.room.spot(p.room.row.register), b) < Vault.DESK and marked(burglary.swag_of(b)) > 0 and left(b, p) > 0 else 0


func word(b: Body, p: Vault.Place) -> String:
	return "$%d THROUGH THE BOOKS" % mini(marked(burglary.swag_of(b)), left(b, p))


func use(peer: int, b: Body, p: Vault.Place) -> void:
	if near(b, p) == 0:
		return
	var swag: Array = burglary._swag(peer)
	var sum := mini(marked(swag), left(b, p))
	var rest := sum
	for i in range(swag.size() - 1, -1, -1):
		if rest > 0 and String(swag[i][0]).contains("MARKED"):
			var some := mini(int(swag[i][1]), rest)
			rest -= some
			if some == int(swag[i][1]):
				swag.remove_at(i)
			else:
				swag[i] = [swag[i][0], int(swag[i][1]) - some]
	burglary._tell_swag(peer)
	_rows[p.id].dirty = int(_rows[p.id].dirty) + sum
	note(peer, "$%d IN YOUR BOOKS" % sum)
	_tell(peer)


## Something off one's own shelf: nobody asks for money, but nobody can sell it any more either.
func took(peer: int, p: Vault.Place, sum: int) -> void:
	_rows[p.id].today = float(_rows[p.id].today) - sum * 0.6
	_tell(peer)


# ------------------------------------------------------------------------------------------------------------------ a day there
func _tick(_dt: float) -> void:
	if Clock.tick_count % 30 != 17 or _rows.is_empty():
		return
	var t0 := Cost.begin()
	for id: String in _rows.keys():
		if _of.has(id):
			_run(_of[id], _rows[id])
	for peer: int in vault.players.bodies:
		_greet(peer)
		if Clock.tick_count % 150 == 17:
			_tell(peer)
	Cost.end(&"firms", t0)


func _run(p: Vault.Place, r: Dictionary) -> void:
	var key := String(r.key)
	var h := clampf(Clock.game_s - float(r.was), 0.0, 2.0 * HOUR) / HOUR
	r.was = Clock.game_s
	var today := int(Clock.game_s / DAY)
	var on := vault.is_open(p)
	if on and float(r.shut) <= Clock.game_s:
		r.today = float(r.today) + rate(p, r) * h
	if not on and bool(r.open) or today != int(r.day) and not on:
		_settle(p, r)
	r.open = on
	if today != int(r.day):
		if on:                         # one that never shuts counts at midnight
			_settle(p, r)
		r.day = today
		r.luck = _between(table().busy)
	var peer := _peer_of(key)
	if peer != 0:
		r.seen = Clock.game_s
	elif Clock.game_s - float(r.seen) > float(table().away) * DAY:
		_give_up(p)
		return
	if int(r.ask) >= 0:
		if Clock.game_s - float(r.asked) > float(table().wait) * DAY:
			_decide(r, table().asks[int(r.ask)].no)
	elif peer != 0 and on and Clock.game_s > float(r.next):
		_wonder(p, r)
	if fresh.has(p.room.door) and Clock.game_s - float(r.since) > float(table().fresh) * DAY:
		_changed()


## $ an hour while it is open.
func rate(p: Vault.Place, r: Dictionary) -> float:
	var h := vault.hours(p, posmod(int(Clock.game_s / DAY), 7))
	var long := float(h[1]) - float(h[0]) if not h.is_empty() else 12.0
	var out := day_of(p) * float(r.luck) / maxf(long, 4.0)
	for u: String in r.ups:
		if float(r.ups[u]) == 0.0 or float(r.ups[u]) > Clock.game_s:
			out *= float(table().ups[u].more)
	return out * float(r.more) if float(r.till) > Clock.game_s else out


## They count the till, and it goes to the bank.
func _settle(p: Vault.Place, r: Dictionary) -> void:
	var sum := maxi(roundi(float(r.today)), 0)
	var clean := roundi(int(r.dirty) * (1.0 - float(table().tax)))
	if sum + clean > 0:
		_pay(String(r.key), sum + clean, name_of(p))
		buzz(String(r.key), p, name_of(p), "$%d today" % (sum + clean))
		(r.log as Array).push_front(sum + clean)
		(r.log as Array).resize(mini((r.log as Array).size(), KEEPS))
	r.today = 0.0
	r.dirty = 0


func _wonder(p: Vault.Place, r: Dictionary) -> void:
	var may: Array = range((table().asks as Array).size()).filter(func(i: int) -> bool:
		var k: Array = table().asks[i].kinds
		return (k.is_empty() or k.has(p.kind)) and i != int(r.get("last", -1)))
	r.ask = may[_dice.randi() % may.size()]
	r.last = r.ask
	r.asked = Clock.game_s
	buzz(String(r.key), p, clerk_of(p), String(table().asks[int(r.ask)].text))


## Whoever works there says hello to the boss, once a visit.
func _greet(peer: int) -> void:
	var b: Body = vault.players.bodies[peer]
	var i := int(_in.get(peer, -1))
	if i >= 0 and vault.all[i].room.off(b.at()) < 6.0:
		return
	_in.erase(peer)
	for id: String in _rows:
		var p: Vault.Place = _of.get(id)
		if p == null or not has(peer, p) or not p.room.holds(b.at()):
			continue
		var l: Life = vault.holdup.stores[p.i].clerk
		if l != null and b.arms.raised <= 0.0:
			_in[peer] = p.i
			vault.minds.say(l, vault.minds.talk.line(l.one.slot, "boss"))


# ------------------------------------------------------------------------------------------------------------------------ trouble
## sum: what they got, 0 = it has only begun.
func _robbed(id: String, by: int, sum: int) -> void:
	var r: Dictionary = _rows.get(id, {})
	if r.is_empty():
		return
	var p: Vault.Place = _of[id]
	var own := by != 0 and String(r.key) == Wallet.key_of(by)
	if sum == 0:
		if not own:
			buzz(String(r.key), p, clerk_of(p), "Somebody has a gun in here. Come quick", true)
		return
	var lost := maxi(roundi(float(r.today)), 0) + int(r.dirty)
	r.today = 0.0
	r.dirty = 0
	var back := 0
	if (r.ups as Dictionary).has("insured") and not own:      # they want to see the tape, and it is always their own customer on it
		back = roundi((lost + sum) * float(table().ups.insured.saves))
		r.ups.erase("insured")
		_pay(String(r.key), back, "Insurance: %s" % name_of(p))
	if not own:
		buzz(String(r.key), p, name_of(p), ("They took $%d. The insurance pays $%d" % [lost + sum, back]) if back > 0 else "They took $%d" % (lost + sum), true)
	var peer := _peer_of(String(r.key))
	if peer != 0:
		_tell(peer)


## The police have read somebody's account.
func _pulled(person: int, _agency: int, _uses: int, _flags: int) -> void:
	for peer: int in vault.players.bodies:
		if Players.id_of(peer) != person:
			continue
		var sum := 0
		for id: String in _rows:
			var r: Dictionary = _rows[id]
			if _of.has(id) and has(peer, _of[id]) and int(r.dirty) > 0:
				sum += int(r.dirty) + int(r.today)
				r.dirty = 0
				r.today = 0.0
				r.shut = Clock.game_s + float(table().shut) * DAY
		if sum > 0:
			note(peer, "$%d IN YOUR BOOKS IS FROZEN" % sum)
			_tell(peer)


# ------------------------------------------------------------------------------------------------------------------- the network
func _count() -> void:
	taken.clear()
	fresh.clear()
	for id: String in _rows:
		if _of.has(id):
			var p: Vault.Place = _of[id]
			taken[p.i] = String(_rows[id].name)
			if Clock.game_s - float(_rows[id].since) < float(table().fresh) * DAY:
				fresh[p.room.door] = true
	_doors_for = -1


func _changed() -> void:
	_count()
	for peer: int in vault.players.bodies:
		if peer == Net.my_peer() or Net.is_ready(peer):
			_said.erase(peer)
			_tell(peer)
	changed.emit()


func _welcome(peer: int) -> void:
	_said.erase(peer)
	_tell(peer)
	if pockets != null and vault.players.bodies.has(peer):
		pockets.call(&"_tell", peer)


func _left(peer: int) -> void:
	_said.erase(peer)
	_in.erase(peer)


## What everybody may know, and what only they do.
func _tell(peer: int) -> void:
	if peer != Net.my_peer() and not Net.is_ready(peer):
		return
	var own := {}
	for id: String in _rows:
		if _of.has(id) and has(peer, _of[id]):
			var r: Dictionary = (_rows[id] as Dictionary).duplicate(true)
			for k: String in ["key", "was", "luck", "seen", "next"]:
				r.erase(k)
			r.today = maxi(int(float(r.today) / 5.0) * 5, 0)
			own[(_of[id] as Vault.Place).i] = r
	var now := [taken, fresh, own]
	var text := str(now)
	if _said.get(peer, "") != text:
		_said[peer] = text
		Net.calls.send(&"firms", now, peer)


func _told(_from: int, x: Array) -> void:
	if not Net.is_host():
		taken = x[0]
		fresh = x[1]
		_doors_for = -1
	mine = x[2]
	changed.emit()
