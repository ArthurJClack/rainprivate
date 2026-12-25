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
const Loads := preload("res://src/smuggling/loads.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const Folk := preload("res://src/pop/folk.gd")
const TABLE := "res://data/economy/firms.json"
const DESK := 5                    # what near() in store_security.gd says for the counter of one's own shop
const DAY := 86400.0
const HOUR := 3600.0
const KEEPS := 7                   # days it remembers

signal noted(text: String)         # our own player
signal changed                     # any machine: who has what

static var _t: Dictionary = {}

static var _called: Dictionary = {}        # place id -> the name its owner gave it

var vault: Vault
var burglary: Node = null          # src/interiors/burglary.gd: what is in their pockets
var pockets: Node = null           # src/crime/pockets.gd: keys
var phone: Node = null
var loads: Loads = null
var police: Node = null
var taken: Dictionary = {}         # shop's number -> name of whoever has it, on every machine
var mine: Dictionary = {}          # our own: shop's number -> what the host says about it
var signs: Dictionary = {}         # shop's number -> [what its owner had written over it, lettering, colors], on every machine
var fresh: Dictionary = {}         # door -> true: it changed hands lately, on every machine
var willing: Array = []            # our own: who said they would work for us, [slot, name, what they are like, $ in advance]
var _willing: Dictionary = {}      # host: peer -> slots of those, the last one first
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
	vault.minds.offers = _offered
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
	vault.minds.offers = Callable()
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
	return String(_called.get(p.id, p.room.of.get("name", "?"))).capitalize()


static func letters() -> Array:
	return table().sign.letters


static func boards() -> Array:
	return table().sign.boards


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


## Host: theirs, or a part of it.
func has(peer: int, p: Vault.Place) -> bool:
	return _rows.has(p.id) and Wallet.key_of(peer) in _keys(_rows[p.id])


## Host: whose name is on the deed.
func heads(peer: int, p: Vault.Place) -> bool:
	return _rows.has(p.id) and String(_rows[p.id].key) == Wallet.key_of(peer)


## The owner first, then their partners.
static func _keys(r: Dictionary) -> Array:
	return [String(r.key)] + (r.get("crew", []) as Array).map(func(c: Array) -> String: return String(c[0]))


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
	if not Net.is_host():
		var there: Array = (mine.get(p.i, {}) as Dictionary).get("staff", [])
		return there[0][1] if not there.is_empty() else "Somebody"
	var staff := _staff(p)
	return staff[0].name if not staff.is_empty() else "Somebody"


## Host: everybody at its counter. Whoever guards the door is sent by somebody else.
func _staff(p: Vault.Place) -> Array[Folk.One]:
	var out: Array[Folk.One] = []
	var folk := vault.residents.folk
	for slot: int in folk.staff.get(p.room.door, []):
		if not folk.all[slot].job.get("guard", false):
			out.append(folk.all[slot])
	return out


# --------------------------------------------------------------------------------------------------------------- who works there
## What anybody can see of them. That somebody helps themselves to the till comes out later.
static func like(o: Folk.One) -> String:
	var out: Array[String] = ["%d" % o.age]
	for t: String in table().staff.like:
		var x: Array = table().staff.like[t]
		var v := float(o.traits[t])
		if v > 0.6:
			out.append(String(x[0]))
		elif v < 0.4:
			out.append(String(x[1]))
	return ", ".join(out)


## Times the takings, for how they are with people.
func charm(p: Vault.Place) -> float:
	var staff := _staff(p)
	if staff.is_empty():
		return 1.0
	var sum := 0.0
	for o in staff:
		sum += float(o.traits.social)
	return lerpf(float(table().staff.friendly[0]), float(table().staff.friendly[1]), sum / staff.size())


## $ they want to see before they start.
func advance(o: Folk.One) -> int:
	return maxi(roundi(vault.residents.folk.table().jobs[0].pay[0] * float(table().staff.advance) * lerpf(0.8, 1.5, float(o.traits.greedy)) / 10.0) * 10, 10)


## A player offers work to somebody on the street: what they say to that.
func _offered(peer: int, l: Life, liked: float) -> String:
	var line := "job_yes"
	var row: String = l.one.title
	if not _rows.values().any(func(r: Dictionary) -> bool: return Wallet.key_of(peer) in _keys(r)):
		return ""
	if l.one.work >= 0:
		line = "job_has"
	elif liked < -0.25:
		line = "job_no"
	elif l.one.slot >= vault.residents.folk.locals:
		line = "job_new"
	elif row == "retired":
		line = "job_old"
	else:
		var list: Array = _willing.get_or_add(peer, [])
		list.erase(l.one.slot)
		list.push_front(l.one.slot)
		list.resize(mini(list.size(), int(table().staff.list)))
		_tell(peer)
		if phone != null:
			phone.buzz(peer, "swapline", l.one.name, "Would work for you", ["go", "shop_staff", _own_of(peer)])
	return vault.minds.talk.line(l.one.slot, line)


## The shop of theirs closest to them.
func _own_of(peer: int) -> int:
	var best := -1
	var least := INF
	for id: String in _rows:
		var p: Vault.Place = _of.get(id)
		if p != null and has(peer, p):
			var d := p.room.at.distance_squared_to((vault.players.bodies[peer] as Body).at())
			if d < least:
				least = d
				best = p.i
	return best


## One of those who would takes the place of somebody who works there.
func hire(peer: int, p: Vault.Place, new: int, old: int) -> bool:
	var folk := vault.residents.folk
	if not has(peer, p) or not (_willing.get(peer, []) as Array).has(new) or folk.all[new].work >= 0 or not _staff(p).any(func(o: Folk.One) -> bool: return o.slot == old):
		return false
	var a := vault.residents.lives[new]
	var b := vault.residents.lives[old]
	if a.mode in [Residents.M.GONE, Residents.M.BODY] or not Bank.pay(peer, advance(a.one), "%s: %s" % [name_of(p), a.one.name]):
		return false
	vault.residents.trade(a, b)
	for list: Array in _willing.values():
		list.erase(new)
	((_rows[p.id] as Dictionary).get("short", {}) as Dictionary).erase(old)
	vault.minds.say(a, vault.minds.talk.line(new, "job_start"))
	vault.minds.say(b, vault.minds.talk.line(old, "fired"))
	vault.minds.deed_seen("favor", a, peer, 0.95)
	vault.minds.deed_seen("fired", b, peer, 0.95)
	buzz_all(p, name_of(p), "%s works here now, %s doesn't" % [a.one.name, b.one.name])
	for other: int in vault.players.bodies:
		_tell(other)
	return true


## What went from the till into a pocket. They remember who; the owner only sees who was there.
func _skim(p: Vault.Place, r: Dictionary, sum: int) -> int:
	var t: Dictionary = table().staff
	var out := 0
	for o in _staff(p):
		if float(o.traits.honest) < float(t.steals) and _dice.randf() < float(t.odds):
			var some := roundi(sum * _between(t.takes))
			if some > 0:
				out += some
				o.cash += some
				var short: Dictionary = r.get_or_add("short", {})
				short[o.slot] = int(short.get(o.slot, 0)) + 1
	return mini(out, sum)


func note(peer: int, text: String) -> void:
	Net.calls.send(&"firm_note", text, peer)


func buzz(key: String, p: Vault.Place, title: String, text: String, route: bool = false) -> void:
	var peer := _peer_of(key)
	if peer != 0 and phone != null:
		phone.buzz(peer, "swapline", title, text, ["route", p.room.at] if route else ["go", "shop", p.i])


## The same for everybody who has a part of it.
func buzz_all(p: Vault.Place, title: String, text: String, route: bool = false) -> void:
	for key: String in _keys(_rows[p.id]):
		buzz(key, p, title, text, route)


## Everybody gets as much.
func _pay_all(p: Vault.Place, sum: int, what: String) -> void:
	var keys := _keys(_rows[p.id])
	for key: String in keys:
		_pay(key, sum / keys.size(), what)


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
	if not heads(peer, p):
		return false
	_settle(p, _rows[p.id])
	var were := _keys(_rows[p.id])
	_give_up(p)
	for key: String in were:
		if _peer_of(key) != 0:
			pockets.call(&"_tell", _peer_of(key))
	return true


func _give_up(p: Vault.Place) -> void:
	var r: Dictionary = _rows[p.id]
	_pay(String(r.key), worth(r, p), "Sold: %s" % name_of(p))
	_rows.erase(p.id)
	_changed()


## A new sign, for everybody to see. "" = the old one is back.
func write(peer: int, p: Vault.Place, text: String) -> bool:
	if not heads(peer, p):
		return false
	var says := ""
	for ch in text.to_upper().left(int(table().sign.long)):
		if ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 &'.,-!$+#":
			says += ch
	says = says.strip_edges()
	var r: Dictionary = _rows[p.id]
	if says == "":
		r.erase("sign")
	elif not Bank.pay(peer, cost(p, float(table().sign.cost)), "%s: a sign" % name_of(p)):
		return false
	else:
		r.sign = [says] + ((r.sign as Array).slice(1) if r.has("sign") else [0, absi(p.id.hash()) % boards().size()])
	_changed()
	return true


## The next lettering (1) or the next colors (2): that's a pot of paint.
func paint(peer: int, p: Vault.Place, what: int) -> bool:
	if not heads(peer, p) or not (_rows[p.id] as Dictionary).has("sign") or not what in [1, 2]:
		return false
	var s: Array = _rows[p.id].sign
	s[what] = (int(s[what]) + 1) % (letters() if what == 1 else boards()).size()
	_changed()
	return true


## Somebody else gets the keys and as much of the takings.
func share(peer: int, p: Vault.Place, with: int) -> bool:
	if not heads(peer, p) or has(with, p) or not vault.players.bodies.has(with):
		return false
	var crew: Array = (_rows[p.id] as Dictionary).get_or_add("crew", [])
	if crew.size() >= int(table().partners):
		return false
	crew.append([Wallet.key_of(with), phone.name_of(with)])
	_changed()
	pockets.call(&"_tell", with)
	buzz(Wallet.key_of(with), p, name_of(p), "%s made you a partner" % phone.name_of(peer))
	return true


## The owner shows one of them out, or they walk: k = which of them.
func part(peer: int, p: Vault.Place, k: int) -> bool:
	if not has(peer, p):
		return false
	var crew: Array = (_rows[p.id] as Dictionary).get("crew", [])
	if k < 0 or k >= crew.size() or not heads(peer, p) and String(crew[k][0]) != Wallet.key_of(peer):
		return false
	var key := String(crew[k][0])
	buzz(key, p, name_of(p), "You are no partner there any more")
	crew.remove_at(k)
	_changed()
	if _peer_of(key) != 0:
		pockets.call(&"_tell", _peer_of(key))
	return true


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


# ------------------------------------------------------------------------------------------------------------- under the counter
## The shop of theirs at whose counter they stand while somebody works there, or null. Any machine.
func counter(b: Body) -> Vault.Place:
	for i: int in taken:
		var p := vault.all[i]
		if p.room.at.distance_squared_to(b.at()) < 900.0 and p.room.row.has("register") and p.room.row.has("clerk") and owns(b, p) \
				and Holdup._off(p.room.spot(p.room.row.register), b) < Vault.DESK + 0.3 and vault.staffed(p):
			return p
	return null


func till() -> Vector3:
	var p := counter(vault.players.mine())
	return p.room.spot(p.room.row.register) + Vector3.UP * 0.3 if p != null else Vector3.INF


## Will it be gone from our hands? What a guest believes until the host has spoken.
func takes(b: Body) -> bool:
	var p := counter(b)
	return p != null and bool((mine.get(p.i, {}) as Dictionary).get("takes", false))


## Host: whoever works there would do that, and there is room.
func _would(p: Vault.Place, r: Dictionary) -> bool:
	var l: Life = vault.holdup.stores[p.i].clerk
	return l != null and float(l.one.traits.honest) < float(table().under.honest) and (r.get("under", []) as Array).size() < int(table().under.most) and float(r.get("tip", 0.0)) == 0.0


## Host: a case is handed over the counter.
func leave(b: Body, l: Loads.Load) -> void:
	var p := counter(b)
	if p == null:
		return
	var r: Dictionary = _rows[p.id]
	var who: Life = vault.holdup.stores[p.i].clerk
	if not _would(p, r):
		if who != null:
			vault.minds.say(who, vault.minds.talk.line(who.one.slot, "counter_no" if float(who.one.traits.honest) >= float(table().under.honest) else "counter_full"))
		return
	var under: Array = r.get_or_add("under", [])
	var used := under.map(func(x: Array) -> int: return int(x[2]))
	var k := 0
	while used.has(k):
		k += 1
	b.holds = 0
	b.toss = 0.0
	loads.props.take_away(l.n)
	loads._hands[loads._peer_of(b)] = -1              # given, not dropped: nobody sweeps in there
	l.rec.erase("till")
	loads.props.lay(l.n, _slot(p, k), p.room.yaw_of(p.room.row.clerk))
	under.append([l.id, roundf(float(Loads.row_of(l.goods).pay) * Loads.quality(l) * float(table().under.price)), k])
	vault.minds.say(who, vault.minds.talk.line(who.one.slot, "counter_yes"))
	_tell_all(p)


## To the left and the right of their feet, then on top of those.
static func _slot(p: Vault.Place, k: int) -> Vector3:
	var c: Array = p.room.row.clerk.at
	var t: Array = p.room.row.register
	var away := Vector2(float(c[0]) - float(t[0]), float(c[-1]) - float(t[2])).normalized()
	var side := Vector2(-away.y, away.x) * (0.8 if k % 2 == 0 else -0.8) - away * 0.12
	return p.room.spot([float(c[0]) + side.x, float(c[-1]) + side.y]) + Vector3.UP * (0.02 + 0.46 * (k / 2))


func _tell_all(p: Vault.Place) -> void:
	for key: String in _keys(_rows[p.id]):
		if _peer_of(key) != 0:
			_tell(_peer_of(key))


## h hours of selling: one case after the other, no more a day than the books can take. Now and then somebody talks.
func _deal(p: Vault.Place, r: Dictionary, h: float, on: bool) -> void:
	var under: Array = r.under
	for k in range(under.size() - 1, -1, -1):      # somebody took it, or broke it
		var l: Loads.Load = loads.all.get(int(under[k][0]))
		if l == null or int(l.rec.car) != 0 or Loads.hidden(l) or loads._hands.values().has(l.n) or loads.props.place(l.n).origin.distance_to(p.room.spot((p.room.row.clerk as Dictionary).at)) > 3.0:
			under.remove_at(k)
	var u: Dictionary = table().under
	if float(r.get("tip", 0.0)) > 0.0:
		if Clock.game_s > float(r.tip):
			_looked(p, r)
		return
	if under.is_empty() or not on or float(r.shut) > Clock.game_s:
		return
	var smell := 0.0
	for x: Array in under:
		var row: Dictionary = Loads.row_of((loads.all[int(x[0])] as Loads.Load).goods)
		smell += float(row.smell) * float(u.smell) + float(row.level) * float(u.level)
	var first: Array = under[0]
	var full := float(Loads.row_of((loads.all[int(first[0])] as Loads.Load).goods).pay) * float(u.price)
	var some := minf(minf(full * h / float(u.hours), float(first[1])), float(books(p) - int(r.dirty)))
	if some > 0.0:
		first[1] = float(first[1]) - some
		r.loose = float(r.get("loose", 0.0)) + some * (1.0 - float(u.cut))
		r.dirty = int(r.dirty) + int(r.loose)
		r.loose = fposmod(float(r.loose), 1.0)
	if float(first[1]) < 0.5:
		under.pop_front()
		loads.destroy(loads.all[int(first[0])], "sold")
		if under.is_empty():
			buzz_all(p, clerk_of(p), "All sold. Bring me more of that")
	if _dice.randf() < smell * h:
		r.tip = Clock.game_s + float(u.warned) * HOUR
		buzz_all(p, clerk_of(p), "Somebody talked. Police are coming to look under the counter", true)
		if police != null:
			police.alarm("contraband", p.room.at)
		_tell_all(p)


## They go through everything behind the counter.
func _looked(p: Vault.Place, r: Dictionary) -> void:
	r.erase("tip")
	var under: Array = r.under
	if under.is_empty():
		buzz_all(p, clerk_of(p), "They looked everywhere and found gum")
	else:
		for x: Array in under:
			loads.destroy(loads.all[int(x[0])], "seized")
		under.clear()
		r.dirty = 0
		r.shut = Clock.game_s + float(table().shut) * DAY
		buzz_all(p, clerk_of(p), "They found it. We're shut until tomorrow")
	_tell_all(p)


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
	if loads != null and r.has("under") and (not (r.under as Array).is_empty() or r.has("tip")) and p.room.row.has("clerk"):
		_deal(p, r, h, on)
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
	out *= charm(p)
	return out * float(r.more) if float(r.till) > Clock.game_s else out


## They count the till, and it goes to the bank.
func _settle(p: Vault.Place, r: Dictionary) -> void:
	var sum := maxi(roundi(float(r.today)), 0)
	var gone := _skim(p, r, sum)
	sum -= gone
	var clean := roundi(int(r.dirty) * (1.0 - float(table().tax)))
	if sum + clean > 0:
		var each := (sum + clean) / _keys(r).size()
		_pay_all(p, sum + clean, name_of(p))
		buzz_all(p, name_of(p), "$%d today" % each if each == sum + clean else "$%d today, $%d of it yours" % [sum + clean, each])
		if gone > 0:
			buzz_all(p, name_of(p), "The till is $%d short" % gone)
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
	buzz_all(p, clerk_of(p), String(table().asks[int(r.ask)].text))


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
	var own := by != 0 and Wallet.key_of(by) in _keys(r)
	if sum == 0:
		if not own:
			buzz_all(p, clerk_of(p), "Somebody has a gun in here. Come quick", true)
		return
	var lost := maxi(roundi(float(r.today)), 0) + int(r.dirty)
	r.today = 0.0
	r.dirty = 0
	var back := 0
	if (r.ups as Dictionary).has("insured") and not own:      # they want to see the tape, and it is always their own customer on it
		back = roundi((lost + sum) * float(table().ups.insured.saves))
		r.ups.erase("insured")
		_pay_all(p, back, "Insurance: %s" % name_of(p))
	if not own:
		buzz_all(p, name_of(p), ("They took $%d. The insurance pays $%d" % [lost + sum, back]) if back > 0 else "They took $%d" % (lost + sum), true)
	for key: String in _keys(r):
		if _peer_of(key) != 0:
			_tell(_peer_of(key))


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
	signs.clear()
	for id: String in _rows:
		if _of.has(id):
			var p: Vault.Place = _of[id]
			taken[p.i] = String(_rows[id].name)
			if (_rows[id] as Dictionary).has("sign"):
				signs[p.i] = (_rows[id].sign as Array).duplicate()
			if Clock.game_s - float(_rows[id].since) < float(table().fresh) * DAY:
				fresh[p.room.door] = true
	_doors_for = -1
	_rename()


## Its new name wherever somebody looks a place up.
func _rename() -> void:
	_called.clear()
	for p in vault.all:
		if p.room.door < 0:
			continue
		var d: Dictionary = vault.residents.walks.doors[p.room.door]
		if signs.has(p.i):
			_called[p.id] = String(signs[p.i][0])
			d.called = _called[p.id]
		else:
			d.erase("called")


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
	_willing.erase(peer)


## What everybody may know, and what only they do.
func _tell(peer: int) -> void:
	if peer != Net.my_peer() and not Net.is_ready(peer):
		return
	var own := {}
	for id: String in _rows:
		if _of.has(id) and has(peer, _of[id]):
			var r: Dictionary = (_rows[id] as Dictionary).duplicate(true)
			for k: String in ["key", "was", "luck", "seen", "next", "loose"]:
				r.erase(k)
			r.takes = _would(_of[id], _rows[id])
			r.under = (r.get("under", []) as Array).map(func(x: Array) -> Array: return [(loads.all[int(x[0])] as Loads.Load).goods if loads != null and loads.all.has(int(x[0])) else "", int(float(x[1]) / 10.0) * 10])
			r.head = heads(peer, _of[id])
			r.crew = (r.get("crew", []) as Array).map(func(c: Array) -> Array: return [c[1], String(c[0]) == Wallet.key_of(peer)])
			r.today = maxi(int(float(r.today) / 5.0) * 5, 0)
			var short: Dictionary = r.get("short", {})
			r.staff = _staff(_of[id]).map(func(o: Folk.One) -> Array: return [o.slot, o.name, like(o), int(short.get(o.slot, 0)), o.shift.x, o.shift.y])
			own[(_of[id] as Vault.Place).i] = r
	var may: Array = (_willing.get(peer, []) as Array).map(func(slot: int) -> Array:
		var o := vault.residents.folk.all[slot]
		return [slot, o.name, like(o), advance(o)])
	var now := [taken, fresh, own, signs, may]
	var text := str(now)
	if _said.get(peer, "") != text:
		_said[peer] = text
		Net.calls.send(&"firms", now, peer)


func _told(_from: int, x: Array) -> void:
	if not Net.is_host():
		taken = x[0]
		fresh = x[1]
		signs = x[3]
		_rename()
		_doors_for = -1
	mine = x[2]
	willing = x[4]
	changed.emit()
