extends Node
## What people carry, and taking it off them: a wallet with cash, cards and an ID, the keys to the very car and home that
## are theirs, a phone. docs/systems/pockets.md, numbers in data/pockets.json.
##
## From behind, hold use: a needle runs to and fro, let go while it is on the green. How wide the green is depends on where
## their mind is. Past it by a little they feel something, past it by more they have you by the wrist. Whoever lies there
## or has their hands up is only a matter of time.
##
## The host decides, the dial runs on the machine of whoever picks (its clock is checked). Nobody's pockets are stored until
## something is gone from them: `gone` and `loot` are part of the save, under people.pockets.

const Residents := preload("res://src/pop/residents.gd")
const Folk := preload("res://src/pop/folk.gd")
const Minds := preload("res://src/pop/minds.gd")
const Senses := preload("res://src/pop/senses.gd")
const Tempers := preload("res://src/pop/tempers.gd")
const Security := preload("res://src/vehicles/security/security.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Models := preload("res://src/vehicles/models.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Burglary := preload("res://src/interiors/burglary.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Rules := preload("res://src/crime/store_rules.gd")
const Aliases := preload("res://src/identity/aliases.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const M := Residents.M
const TABLE := "res://data/pockets.json"
const WHAT := ["wallet", "phone", "keys"]
const HOUR := 3600.0
const MOST := 12                   # things of other people's one can keep track of
const LAG := 0.45                  # s a dial may be off from ours

signal noted(text: String)         # our own player
signal lifted(peer: int, id: int, what: String)      # host

## A hand in somebody's pocket.
class Try:
	var l: Life
	var what := ""
	var t := 0.0                   # s
	var s := 1.0                   # s from end to end
	var mid := 0.5
	var wide := 0.2
	var loose := false             # nobody to notice: just s to wait

static var _table: Dictionary = {}
var players: Players
var residents: Residents
var minds: Minds
var tempers: Tempers
var security: Security
var burglary: Burglary = null
var vault: Node = null             # src/crime/store_security.gd: the keys of a shop
var firms: Node = null             # src/economy/firms.gd: and of one's own
var police: Node = null
var weather: Node = null
var tries: Dictionary = {}         # host: peer -> Try
var wary: Dictionary = {}          # host: person id -> game time until which they keep a hand on it
var mine: Dictionary = {}          # our own dial: {id, what, s, mid, wide, loose, t}
var bare: Dictionary = {}          # every machine: person id -> bits of WHAT that are gone
var items: Array = []              # our own player's: {k, name, of, told, home, car, card, day}
var page := -1                     # which of them we look at, -1 = the list
var open := false
var _state: Dictionary
var _dice: RandomNumberGenerator


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


func _ready() -> void:
	Net.calls.on(&"dip", _asked, true)
	Net.calls.on(&"dip_do", _do, true)
	Net.calls.on(&"dip_me", func(_from: int, x: Dictionary) -> void:
		mine = x
		if not mine.is_empty():
			mine.t = 0.0)
	Net.calls.on(&"dip_note", func(_from: int, t: String) -> void: noted.emit(t))
	Net.calls.on(&"dip_bare", func(_from: int, x: Array) -> void: bare[int(x[0])] = int(x[1]))
	Net.calls.on(&"dip_loot", func(_from: int, x: Array) -> void:
		items = x[0]
		if players.mine() != null:
			_hand(players.mine(), x[1])
		if page >= items.size():
			page = -1)
	if not Net.is_host():
		Clock.tick.connect(_run_dial)
		return
	_dice = Game.state.rng.stream("pockets")
	_state = Game.state.people.get_or_add("pockets", {})
	for k: String in ["gone", "loot", "skill"]:
		_state.get_or_add(k, {})
	for id: int in _state.gone:
		bare[id] = int(_state.gone[id].bits)
	players.entered.connect(_welcome)
	Net.player_ready.connect(_welcome)
	for peer: int in players.bodies:
		_welcome(peer)
	if police != null:
		police.freed.connect(func(id: int) -> void: lose(Players.peer_of(id)))
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"dip", &"dip_do", &"dip_me", &"dip_note", &"dip_bare", &"dip_loot"]:
		Net.calls.off(n)
	for f: Callable in [_tick, _run_dial]:
		if Clock.tick.is_connected(f):
			Clock.tick.disconnect(f)


# ------------------------------------------------------------------------------------------------------- any machine: asking
## What a hand would find from here, "" = nothing. at, yaw: theirs.
static func in_reach(b: Body, at: Vector3, yaw: float, gone: int) -> String:
	if b.mode != Body.Mode.GROUND or b.holds != 0 or b.stun > 0.0 or b.arms.raised > 0.0 or b.aiming:
		return ""
	var to := Basis(Vector3.UP, -yaw) * (b.at() - at)
	var flat := Vector2(to.x, to.z)
	if absf(to.y) > 0.8 or flat.length() > float(table().reach) or flat.length() > 0.05 and flat.normalized().y < float(table().behind):
		return ""
	var side := 0 if absf(to.x) < 0.22 else int(signf(to.x))
	var best := ""
	var least := 9
	for i in WHAT.size():
		if gone & (1 << i) == 0 and absi(int(table().pockets[WHAT[i]].side) - side) < least:
			least = absi(int(table().pockets[WHAT[i]].side) - side)
			best = WHAT[i]
	return best


## Where the needle is after t seconds, 0 .. 1.
static func needle(t: float, s: float) -> float:
	return pingpong(t / s, 1.0)


func begin(id: int, what: String) -> void:
	Net.calls.send(&"dip", [id, what, 0.0], 1)


func finish() -> void:
	if mine.is_empty():
		return
	Net.calls.send(&"dip", [int(mine.id), "", needle(float(mine.t), float(mine.s))], 1)
	mine = {}


func leave() -> void:
	if not mine.is_empty():
		Net.calls.send(&"dip", [0, "", -1.0], 1)
		mine = {}


func _run_dial(dt: float) -> void:
	if not mine.is_empty():
		mine.t = float(mine.t) + dt
	var b := players.mine()
	if b != null:
		b.dip = not mine.is_empty()


static func _hand(b: Body, homes: Array) -> void:
	b.latch.clear()
	for i: int in homes:
		b.latch[i] = true


# ------------------------------------------------------------------------------------------------------------ host: the hand
func _welcome(peer: int) -> void:
	if not players.bodies.has(peer):
		return
	_tell(peer)
	if peer != Net.my_peer() and Net.is_ready(peer):
		for id: int in bare:
			Net.calls.send(&"dip_bare", [id, bare[id]], peer)


func skill(peer: int) -> float:
	return float((_state.skill as Dictionary).get(Wallet.key_of(peer), 0.0))


func loot(peer: int) -> Array:
	return (_state.loot as Dictionary).get_or_add(Wallet.key_of(peer), [])


func note(peer: int, t: String) -> void:
	Net.calls.send(&"dip_note", t, peer)


func _asked(peer: int, x: Variant) -> void:
	if not x is Array or (x as Array).size() != 3 or not x[0] is int or not x[1] is String or not x[2] is float or not players.bodies.has(peer):
		return
	if x[1] == "":
		_let_go(peer, float(x[2]))
		return
	var l: Life = residents.out.get(int(x[0]))
	var b: Body = players.bodies[peer]
	if l == null or not x[1] in WHAT or tries.has(peer) or b.health <= 0.0 or b.mode != Body.Mode.GROUND or l.mode == M.IN or l.mode == M.GONE:
		return
	var loose := easy(l)
	var bits := int(bare.get(l.one.id, 0))
	if loose:
		if l.at.distance_to(b.at()) > 2.0 or bits == (1 << WHAT.size()) - 1:
			return
	elif l.seat >= 0 or in_reach(b, l.at, l.yaw, bits) == "" and l.at.distance_to(b.at()) > float(table().reach) + 0.5 or bits & (1 << WHAT.find(x[1])) != 0:
		note(peer, "NOTHING IN THERE")
		return
	if loot(peer).size() >= MOST:
		note(peer, "YOUR POCKETS ARE FULL OF OTHER PEOPLE'S THINGS")
		return
	var y := Try.new()
	y.l = l
	y.what = x[1]
	y.loose = loose
	y.s = float(table().body) if loose else float(table().needle)
	if not loose:
		y.wide = lerpf(float(table().wide[0]), float(table().wide[1]), mind(l, b, peer, y.what))
		y.mid = _dice.randf_range(0.30 + y.wide * 0.5, 0.97 - y.wide * 0.5)
	tries[peer] = y
	Net.calls.send(&"dip_me", {"id": l.one.id, "what": y.what, "s": y.s, "mid": y.mid, "wide": y.wide, "loose": y.loose}, peer)


## Nobody who would notice: on the ground, or with their hands up.
func easy(l: Life) -> bool:
	return l.mode == M.BODY or l.gesture == Residents.HANDS


## 0 miles away .. 1 a hand on their wallet.
func mind(l: Life, b: Body, peer: int, what: String) -> float:
	var w: Dictionary = table().mind
	var x := float(w.base) + float(w.calm) * float(l.one.traits.calm) + float(table().pockets[what].more)
	if l.vel.length() < 0.2:
		x += float(w.stands)
	if minds.calling(l) or l.gesture == Residents.FILM:
		x += float(w.phone)
	elif l.gesture != 0:
		x += float(w.busy)
	var others := 0
	for o: Life in residents.close.values():
		others += int(o != l and o.at.distance_to(l.at) < 5.0)
	x += float(w.crowd) * mini(others, 3)
	if minds._light(l.at) < 0.35:
		x += float(w.dark)
	if weather != null and float(weather.values.get("rain", 0.0)) > 0.2:
		x += float(w.rain)
	if minds.sees(l, b) > 0.1:
		x += float(w.seen)
	if Clock.game_s < float(wary.get(l.one.id, 0.0)):
		x += float(w.wary)
	if minds.memory.opinion(l.one.slot, Minds.who(Players.id_of(peer)), Clock.game_s) < -0.2:
		x += float(w.knows)
	return clampf(x + float(w.skill) * skill(peer), 0.0, 1.0)


func _tick(dt: float) -> void:
	var t0 := Cost.begin()
	_run_dial(dt)
	for peer: int in tries.keys():
		var y: Try = tries[peer]
		var b: Body = players.bodies.get(peer)
		y.t += dt
		if b == null or b.health <= 0.0 or b.mode != Body.Mode.GROUND or y.l.mode in [M.IN, M.GONE] or y.loose != easy(y.l):
			_end(peer)
		elif y.l.at.distance_to(b.at()) > (2.2 if y.loose else float(table().reach) + 0.45):
			_end(peer)
			note(peer, "TOO FAR AWAY NOW")
		elif y.loose and y.t >= y.s:
			_end(peer)
			for i in WHAT.size():
				if int(bare.get(y.l.one.id, 0)) & (1 << i) == 0:
					_take(peer, y.l, WHAT[i])
			_watched(peer, y.l, "robbery" if y.l.mode != M.BODY else "pickpocket")
			if y.l.mode != M.BODY:
				minds.deed_seen("robbery", y.l, peer, 0.9)
		b = players.bodies.get(peer)
		if b != null:
			b.dip = tries.has(peer)
	if Clock.tick_count % 60 == 7:
		_missed()
	Cost.end(&"pockets", t0)


func _end(peer: int) -> void:
	tries.erase(peer)
	if players.bodies.has(peer):
		(players.bodies[peer] as Body).dip = false
	Net.calls.send(&"dip_me", {}, peer)


## x: where their needle stood, -1 = walked off.
func _let_go(peer: int, x: float) -> void:
	var y: Try = tries.get(peer)
	if y == null:
		return
	_end(peer)
	if x < 0.0 or y.loose or y.t < 0.12:
		return
	var ours := false                  # could theirs have stood there just now?
	var t := maxf(y.t - LAG, 0.0)
	while t < y.t + 0.15 and not ours:
		ours = absf(needle(t, y.s) - x) < 0.06
		t += 0.03
	if not ours:
		x = needle(y.t, y.s)
	var off := absf(x - y.mid) - y.wide * 0.5
	if off <= 0.0:
		_take(peer, y.l, y.what)
		_state.skill[Wallet.key_of(peer)] = minf(skill(peer) + float(table().learn), 1.0)
		_watched(peer, y.l, "pickpocket")
	elif off <= float(table().close):
		_felt(peer, y.l)
	else:
		_caught(peer, y.l)


func _felt(peer: int, l: Life) -> void:
	wary[l.one.id] = Clock.game_s + 3.0 * HOUR
	var b: Body = players.bodies[peer]
	minds.say(l, minds.talk.line(l.one.slot, "felt"))
	residents.halt(l, 3.0, b.at())
	minds.deed_seen("bump", l, peer, 0.5)


func _caught(peer: int, l: Life) -> void:
	wary[l.one.id] = Clock.game_s + 24.0 * HOUR
	var b: Body = players.bodies[peer]
	var id := Players.id_of(peer)
	note(peer, "THEY'VE GOT YOU BY THE WRIST")
	minds.say(l, minds.talk.line(l.one.slot, "pickpocket"))
	residents.halt(l, 4.0, b.at())
	minds.deed("pickpocket", id, b.at(), 9.0)
	_call(peer, l, l, 0.95)
	if tempers != null and float(l.one.traits.brave) > 0.45:
		tempers.provoke(l, id, "hit")


## Whoever stands there and looks may see a hand where it has no business. Not everybody knows what they are looking at.
func _watched(peer: int, l: Life, what: String) -> void:
	var b: Body = players.bodies[peer]
	for o: Life in residents.close.values():
		if o == l or o.mode == M.BODY or o.at.distance_to(b.at()) > 14.0:
			continue
		var how := minds.sees(o, b)
		if how > 0.45 and _dice.randf() < (how - 0.3) * (0.55 if what == "pickpocket" and l.mode != M.BODY else 1.2) * (1.0 - 0.5 * skill(peer)):
			minds.say(o, minds.talk.line(o.one.slot, "sees_hand"))
			_call(peer, o, l, how, what)
			if l.mode != M.BODY and not easy(l):
				residents.halt(l, 3.0, b.at())
				_missing(l.one.id, 0.05)     # now they check
			return


func _call(peer: int, by: Life, _of: Life, how: float, what: String = "pickpocket") -> void:
	var rec := minds.deed_seen(what, by, peer, how)
	if rec.is_empty():
		return
	var crime := rec.duplicate(true)
	crime.merge({"by": Players.id_of(peer), "witness": by.one.id, "y": by.at.y}, true)
	minds.call_in(by, crime)


# ------------------------------------------------------------------------------------------------------- what is in there
static func _first(name_: String) -> String:
	return name_.get_slice(" ", 0).to_upper()


func _worth(o: Folk.One, what: String) -> int:
	return roundi(lerpf(float(table()[what][0]), float(table()[what][1]), clampf(o.pay / 2400.0, 0.0, 1.0)) / 5.0) * 5


func _take(peer: int, l: Life, what: String) -> void:
	var o := l.one
	var bits := int(bare.get(o.id, 0)) | 1 << WHAT.find(what)
	bare[o.id] = bits
	Net.calls.send(&"dip_bare", [o.id, bits])
	var g: Dictionary = (_state.gone as Dictionary).get_or_add(o.id, {"bits": 0, "at": Clock.game_s, "due": {}, "told": false, "desc": {}, "x": l.at.x, "y": l.at.y, "z": l.at.z})
	g.bits = bits
	var row: Dictionary = table().pockets[what]
	if l.mode != M.BODY:
		g.due[what] = Clock.game_s + (_dice.randf_range(float(row.notice[0]), float(row.notice[1])) if not easy(l) else 0.1) * HOUR
	g.desc = Senses.made_out(Minds.worn(Players.id_of(peer)), 0.2 if not easy(l) else 0.7)      # somebody stood behind me ...
	var it := {"k": what, "name": o.name, "of": o.id, "told": false}
	match what:
		"wallet":
			var cash := o.cash
			o.cash = 0
			Wallet.change(peer, cash, &"pickpocket")
			var n := 1 + int(o.pay > 700) + int(o.pay > 1300)
			it.id = true
			var sum := _worth(o, "cards")
			_swag(peer, "%s'S CARDS" % _first(o.name), sum)
			note(peer, "$%d, %d CARD%s AND AN ID: %s" % [cash, n, "S" if n > 1 else "", o.name.to_upper()])
		"phone":
			_swag(peer, "%s'S PHONE" % _first(o.name), _worth(o, "phone"))
			it.day = _day_of(o)
			var shop: Dictionary = vault.keys_of(o.slot) if vault != null else {}
			if not shop.is_empty() and vault.code(shop.place) != "" and Rules.share(shop.place.id, "phone%d" % o.id) < 0.5:
				it.day.append("A NOTE: ALARM %s" % vault.code(shop.place))
				vault.learn(peer, shop.place, "code", "THE CODE IS %s" % vault.code(shop.place))
			note(peer, "%s'S PHONE" % _first(o.name))
		"keys":
			var said: Array = []
			var cars_: Array = []
			var r := security.car_of(o.slot)
			if r != null:
				cars_.append(r)
			if o.title in table().valet.titles and o.work >= 0:
				cars_.append_array(_valet(residents.walks.door(o.work), r))
			it.cars = []
			for c: Cars.Row in cars_:
				security.give_key(peer, c.id)
				it.cars.append(c.id)
				said.append("%s, %s" % [String(Models.row(c.model).name).to_upper(), _way(l.at, c.at)])
			it.home = o.home
			it.leaf = _leaf(o.home)
			var shop: Dictionary = vault.keys_of(o.slot) if vault != null else {}
			if not shop.is_empty():
				it.leaves = shop.leaves
				said.append("THE SHOP: " + minds.talk.place(o.work).to_upper())
			if vault != null and vault.inn != null:
				it.leaves = (it.get("leaves", []) as Array) + vault.inn.leaf_of(l)
				var round_: Object = vault.inn.maids.of(l)
				if round_ != null:
					said.push_front("EVERY ROOM: " + minds.talk.place(round_.r.door).to_upper())
			if o.home >= 0:
				said.append("HOME: " + minds.talk.place(o.home).to_upper())
			it.day = said
			note(peer, "KEYS. " + (said[0] if not said.is_empty() else "NO TELLING WHAT FOR"))
	loot(peer).append(it)
	_tell(peer)
	lifted.emit(peer, o.id, what)
	Events.post(&"pocket_picked", [Players.id_of(peer), o.id, what])


func _swag(peer: int, name_: String, worth: int) -> void:
	if burglary != null:
		burglary._swag(peer).append([name_, worth])
		burglary._tell_swag(peer)


static func _way(from: Vector3, to: Vector3) -> String:
	var d := to - from
	return "%d FT %s" % [roundi(d.length() * 3.281 / 10.0) * 10, ["NORTH", "NORTHEAST", "EAST", "SOUTHEAST", "SOUTH", "SOUTHWEST", "WEST", "NORTHWEST"][posmod(roundi(atan2(d.x, -d.z) / (PI / 4.0)), 8)]]


## The board behind the porter's desk: cars parked close to the door that belong to somebody else.
func _valet(door: Vector3, own: Cars.Row) -> Array:
	var list := security.cars.rows.values().filter(func(r: Cars.Row) -> bool:
		return r != own and r.trip == null and r.riders.is_empty() and r.sec & Lock.COLD != 0 and not r.theft.has("mine") and not Models.bike(r.model) and r.at.distance_to(door) < float(table().valet.far))
	list.sort_custom(func(a: Cars.Row, b: Cars.Row) -> bool: return a.at.distance_squared_to(door) < b.at.distance_squared_to(door))
	return list.slice(0, int(table().valet.cars))


## The front door somebody lives behind, its number in src/doors/doors.gd. -1 = none one can open.
func _leaf(home: int) -> int:
	if burglary != null and home >= 0:
		for r: Rooms.Room in burglary.inside.all:
			if r.door == home:
				return r.leaf
	return -1


## What a locked phone still says: the calendar.
func _day_of(o: Folk.One) -> Array:
	var out: Array = []
	if o.work >= 0:
		out.append("%s TO %s: %s" % [_hour(o.shift.x), _hour(o.shift.y), minds.talk.place(o.work).to_upper()])
	else:
		out.append("NOTHING ON ALL DAY")
	if o.home >= 0:
		out.append("HOME: " + minds.talk.place(o.home).to_upper())
	if o.partner >= 0:
		out.append("LAST CALL: %s" % residents.folk.all[o.partner].name.to_upper())
	return out


static func _hour(h: float) -> String:
	var n := int(fposmod(h, 24.0))
	return "%d %s" % [12 if n % 12 == 0 else n % 12, "AM" if n < 12 else "PM"]


func _tell(peer: int) -> void:
	var homes: Array = []
	for i: Dictionary in loot(peer):
		if i.k == "keys":
			homes.append_array(([i.leaf] if int(i.get("leaf", -1)) >= 0 else []) + (i.get("leaves", []) as Array))
	if firms != null:
		homes.append_array(firms.leaves(peer))
	if vault != null and vault.inn != null:
		homes.append_array(vault.inn.leaves(peer))
	if players.bodies.has(peer):
		_hand(players.bodies[peer], homes)
	if peer == Net.my_peer() or Net.is_ready(peer):
		Net.calls.send(&"dip_loot", [loot(peer).duplicate(true), homes], peer)


# ------------------------------------------------------------------------------------------------------------ they miss it
func _missing(id: int, hours: float) -> void:
	var g: Dictionary = (_state.gone as Dictionary).get(id, {})
	for k: String in g.get("due", {}):
		g.due[k] = minf(float(g.due[k]), Clock.game_s + hours * HOUR)


func _missed() -> void:
	var now := Clock.game_s
	for id: int in (_state.gone as Dictionary).keys():
		var g: Dictionary = _state.gone[id]
		var slot := Folk.slot_of(id)
		var l: Life = residents.lives[slot] if slot >= 0 and slot < residents.lives.size() else null
		var here := l != null and l.one.id == id and l.mode != M.GONE
		if here and l.mode != M.BODY:
			for k: String in (g.due as Dictionary).keys():
				if now < float(g.due[k]):
					continue
				g.due.erase(k)
				_report(id, l, k, g)
				if k == "keys":
					g.locks = now + float(table().locks) * HOUR
		if g.has("locks") and now > float(g.locks):
			g.erase("locks")
			_new_locks(id)
		if now - float(g.at) > float(table().full) * HOUR and (g.due as Dictionary).is_empty() and not g.has("locks"):
			_state.gone.erase(id)
			bare.erase(id)
			Net.calls.send(&"dip_bare", [id, 0])
			if here:
				residents.folk._money(l.one)


func _report(id: int, l: Life, what: String, g: Dictionary) -> void:
	if residents.out.has(id):
		minds.say(l, minds.talk.line(l.one.slot, "no_" + what))
	if not bool(g.told) or what == "wallet":
		Events.post(&"crime_reported", [{"what": "pickpocket", "who": "", "desc": g.desc, "car": {}, "plates": [], "by_ear": false, "x": g.x, "y": g.y, "z": g.z, "at": Clock.game_s, "sure": 0.4, "case": 0, "by": 0, "witness": id}])
	g.told = true
	for key: String in _state.loot:
		for i: Dictionary in _state.loot[key]:
			if int(i.of) == id and i.k == what:
				i.told = true
				_cheaper(key, String(i.name), what)
		_tell_key(key)
	if what == "wallet":
		for key: String in Game.state.people.get("aliases", {}):
			for a: Dictionary in Aliases.of(key).list:
				if int(a.get("of", 0)) == id:
					a.told = true


## A blocked phone and dead cards still have somebody who buys them.
func _cheaper(key: String, name_: String, what: String) -> void:
	var tag := "%s'S %s" % [_first(name_), {"wallet": "CARDS", "phone": "PHONE"}.get(what, "-")]
	for t: Array in (Game.state.people.get("swag", {}) as Dictionary).get(key, []):
		if t[0] == tag:
			t[1] = maxi(int(int(t[1]) * float(table().told)), 2)
			for peer: int in players.bodies:
				if Wallet.key_of(peer) == key and burglary != null:
					burglary._tell_swag(peer)
			return


func _tell_key(key: String) -> void:
	for peer: int in players.bodies:
		if Wallet.key_of(peer) == key:
			_tell(peer)


## A locksmith was there.
func _new_locks(id: int) -> void:
	for key: String in _state.loot:
		for i: Dictionary in (_state.loot[key] as Array).duplicate():
			if int(i.of) == id and i.k == "keys":
				_drop(key, i)
				for peer: int in players.bodies:
					if Wallet.key_of(peer) == key:
						note(peer, "%s HAS NEW LOCKS. THOSE KEYS ARE SCRAP" % _first(String(i.name)))
		_tell_key(key)


func _drop(key: String, i: Dictionary) -> void:
	(_state.loot[key] as Array).erase(i)
	for car: int in i.get("cars", []):
		var r: Cars.Row = security.cars.rows.get(car)
		if r == null or not r.theft.has("mine"):
			security.take_key(key, car)


## Caught: whatever they had on them goes into bags with numbers.
func lose(peer: int) -> void:
	var key := Wallet.key_of(peer)
	if loot(peer).is_empty():
		return
	for i: Dictionary in loot(peer).duplicate():
		_drop(key, i)
		var g: Dictionary = (_state.gone as Dictionary).get(int(i.of), {})
		if not g.is_empty():
			(g.due as Dictionary).erase(i.k)
	_tell(peer)


# ------------------------------------------------------------------------------------------------- our own: going through them
const NAMES := {"wallet": "WALLET", "phone": "PHONE", "keys": "KEYS"}


## {title, list: [[what, text]]} for the prompts, {} when they are put away.
func board() -> Dictionary:
	if not open:
		return {}
	if items.is_empty():
		return {"title": "NOTHING BUT YOUR OWN THINGS", "list": []}
	if page < 0:
		return {"title": "OTHER PEOPLE'S THINGS", "list": items.slice(-5).map(func(i: Dictionary) -> Array: return ["look%d" % items.find(i), "%s'S %s%s" % [_first(String(i.name)), NAMES[i.k], " (REPORTED)" if bool(i.told) else ""]])}
	var i: Dictionary = items[page]
	var list: Array = []
	for t: String in i.get("day", []):
		list.append(["", t])
	if bool(i.get("id", false)):
		list.append(["papers", "YOUR PHOTO ON THE ID, $%d" % int(Aliases.tier("photo").price)])
	list.append(["back" if _owner_near(int(i.of)) else "bin", "GIVE IT BACK" if _owner_near(int(i.of)) else "DROP IT"])
	return {"title": "%s'S %s" % [String(i.name).to_upper(), NAMES[i.k]], "list": list}


func _owner_near(id: int) -> bool:
	if not Game.people.has(id) or players.mine() == null:
		return false
	var p := Game.people.position(id, players.view_tick())
	return Vector3(p[0], p[1], p[2]).distance_to(players.mine().at()) < 3.2


func show() -> void:
	open = not open or page >= 0
	page = -1


func ask(what: String) -> void:
	if what.begins_with("look"):
		page = int(what.trim_prefix("look"))
	elif page >= 0:
		Net.calls.send(&"dip_do", [page, what], 1)
		page = -1


func _do(peer: int, x: Variant) -> void:
	if not x is Array or (x as Array).size() != 2 or not x[0] is int or not x[1] is String or int(x[0]) < 0 or int(x[0]) >= loot(peer).size() or not players.bodies.has(peer):
		return
	var i: Dictionary = loot(peer)[int(x[0])]
	var key := Wallet.key_of(peer)
	match String(x[1]):
		"papers":
			if not bool(i.get("id", false)):
				return
			var why := Aliases.order(key, peer, "photo", Clock.game_s, _dice, {}, i)
			if why != "":
				note(peer, why.to_upper())
				return
			i.erase("id")
			note(peer, "%s, WITH YOUR FACE. READY IN %d HOURS, IN YOUR PHONE UNDER NOBODY" % [String(i.name).to_upper(), int(Aliases.tier("photo").hours)])
		"bin": _drop(key, i)
		"back":
			var l: Life = residents.out.get(int(i.of))
			var b: Body = players.bodies[peer]
			if l == null or l.at.distance_to(b.at()) > 4.0 or l.mode == M.BODY:
				return
			_drop(key, i)
			var g: Dictionary = _state.gone.get(int(i.of), {})
			if not g.is_empty():
				g.due.erase(i.k)
				g.bits = int(g.bits) & ~(1 << WHAT.find(i.k))
				bare[int(i.of)] = g.bits
				Net.calls.send(&"dip_bare", [int(i.of), g.bits])
			residents.halt(l, 4.0, b.at())
			minds.deed_seen("favor", l, peer, 0.95)
			minds.say(l, minds.talk.line(l.one.slot, "gets_back"))
	_tell(peer)
