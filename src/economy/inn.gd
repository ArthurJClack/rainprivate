extends Node
## Hotels with rooms upstairs: a key at the desk, a bed to get well in, a bath that takes off what shouldn't be seen, a door that
## locks behind one. Whoever lives in the house or visits the town has a room there too, with a suitcase in it while they stay.
##
##   other people's rooms: pick the lock, kick it in, their own key out of their pocket, or the card behind the desk
##   src/interiors/burglary.gd has the suitcases and who wakes up; this says whose room is whose
##
## The host decides. Which rooms are taken is sent with every change. docs/systems/inn.md

const Vault := preload("res://src/crime/store_security.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Residents := preload("res://src/pop/residents.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const TABLE := "res://data/economy/inn.json"
const KIND := "hotel"
const FIRST := 110                 # what near() says: behind everything else in store_security.gd
enum W { DESK = FIRST, BED, BATH, CARD, FOOD, KNOCK, ORDER, DINE }
const EVERY := 15
const LEAF := 1.16                 # m, a door with its frame
const DAY := 86400.0
const HOUR := 3600.0

signal changed(door: int)          # every machine: who has which room

static var _t: Dictionary = {}

var vault: Vault
var pockets: Node = null           # src/crime/pockets.gd: hands out what one has keys for
var clothes: Node = null
var combat: Node = null
var maids: Node = null             # src/economy/maids.gd
var breakfast: Node = null         # src/economy/breakfast.gd
var supper: Node = null            # src/economy/supper.gd
var full: Dictionary = {}          # door of a hotel -> [bits of rooms somebody stays in, {room: name of the player's character who has it}, bits with those too, the room the maid's cart stands at or -1]
var _sent: Dictionary = {}         # host: door -> the same, as last told
var _state: Dictionary = {}        # Game.state.stores.inn: {rent: {place id: {room: [key, until]}}, cards: {key: [place id, until]}}
var _shut: Dictionary = {}         # host: number of a door that isn't locked -> tick it was last open
var _ranks: Dictionary = {}        # host: door -> [slots that live there]
var _ranked := -1                  # tick of that


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func setup(p_vault: Vault) -> void:
	table()
	vault = p_vault
	vault.inn = self
	vault.burglary.inn = self
	vault.residents.inn = self


func _ready() -> void:
	Net.calls.on(&"inn", _told)
	var inside: Node = vault.burglary.inside
	inside.came.connect(_came)
	inside.went.connect(_went)
	for r: Rooms.Room in inside.live:
		_came(r)
	if not Net.is_host() or Game.state == null:
		return
	_state = Game.state.stores.get_or_add("inn", {"rent": {}, "cards": {}})
	Net.player_ready.connect(func(peer: int) -> void:
		for door: int in _sent:
			Net.calls.send(&"inn", [door, _sent[door]], peer))
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"inn")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


func _came(r: Rooms.Room) -> void:
	for k in rooms(r).size():
		vault.holdup.doors.knobs[leaf(r, k)] = 1.0
		if Net.is_host():
			vault.holdup.doors.turn_key(leaf(r, k), true)


func _went(r: Rooms.Room) -> void:
	for k in rooms(r).size():
		vault.holdup.doors.knobs.erase(leaf(r, k))


# ------------------------------------------------------------------------------------------------------------ the rooms
static func rooms(r: Rooms.Room) -> Array:
	return r.row.get("inn", [])


## The number of that room's door in src/doors/doors.gd.
static func leaf(r: Rooms.Room, k: int) -> int:
	return r.doors[1 + int(rooms(r)[k].door)]


## Which guest room somebody stands in, -1 = none.
static func room_at(r: Rooms.Room, at: Vector3) -> int:
	var all := rooms(r)
	if all.is_empty() or at.y - r.at.y < float(r.row.size[1]) - 0.5:
		return -1
	var l := Basis(Vector3.UP, -r.yaw) * (at - r.at)
	for k in all.size():
		var q: Array = all[k].at
		if absf(l.y - float(all[k].y) - 0.8) < 1.4 and l.x > float(q[0]) and l.x < float(q[1]) and l.z < float(q[2]) and l.z > float(q[3]):
			return k
	return -1


## Host: the room that person sleeps in, -1 = none one can walk into. The first who live there have the first rooms.
func room_of(l: Life) -> int:
	if _ranked != Clock.tick_count:
		_ranked = Clock.tick_count
		_ranks.clear()
	var door: int = l.one.home
	if not _ranks.has(door):
		var list: Array = []
		for o: Life in vault.residents.lives:
			if o.one.home == door:
				list.append(o.one.slot)
		_ranks[door] = list
	return (_ranks[door] as Array).find(l.one.slot)


## Host: the bed they lie in tonight, -1: somewhere nobody can look.
func bed_for(l: Life, r: Rooms.Room) -> int:
	var k := room_of(l) if l.one.home == r.door else -1
	return int(rooms(r)[k].bed) if k >= 0 and k < rooms(r).size() and _renter(r, k) == "" else -1


## Does somebody of the town stay in that room?
func taken(r: Rooms.Room, k: int) -> bool:
	return full.has(r.door) and int(full[r.door][0]) & (1 << k) != 0


## The character of the player who has it, "" = none.
func _renter(r: Rooms.Room, k: int) -> String:
	var x: Array = ((_state.get("rent", {}) as Dictionary).get(r.id, {}) as Dictionary).get(k, [])
	return String(x[0]) if not x.is_empty() and float(x[1]) > Clock.game_s else ""


## The room a player has in that house, -1 = none.
func own(peer: int, r: Rooms.Room) -> int:
	var key := Wallet.key_of(peer)
	if full.has(r.door):
		var rented: Dictionary = full[r.door][1]
		for k: int in rented:
			if rented[k] == key:
				return k
	return -1


## Is that player where only somebody else should be? A friend of whoever has the room may come in with them.
func intrudes(peer: int, r: Rooms.Room) -> bool:
	var b: Body = vault.players.bodies.get(peer)
	var k := room_at(r, b.at()) if b != null else -1
	return k >= 0 and taken(r, k) and not (supper != null and supper.lets(peer, r, k))


## Something to take in there? Only where somebody has unpacked.
func has_bags(r: Rooms.Room, at: Vector3) -> bool:
	var k := room_at(r, at)
	return k >= 0 and taken(r, k)


## Does this person hear what goes on around those players? Doors are thick.
func hears(l: Life, r: Rooms.Room, peers: Array) -> bool:
	var k := room_at(r, l.at)
	var there := peers.map(func(p: int) -> int: return room_at(r, (vault.players.bodies[p] as Body).at()))
	if k < 0 and (maids != null and maids.of(l) != null or supper != null and supper.of(l) != null):      # out in the corridor: only where a door stands open
		return there.any(func(o: int) -> bool: return o < 0 or absf(vault.holdup.doors.list[leaf(r, o)].goal) > 0.3 and vault.holdup.doors.handle(leaf(r, o)).distance_to(l.at) < 5.0)
	if k < 0:                          # nor do they hear through a floor
		return peers.any(func(p: int) -> bool: return absf((vault.players.bodies[p] as Body).at().y - l.at.y) < 1.8)
	return there.has(k)


func price(r: Rooms.Room, k: int) -> int:
	var q: Array = rooms(r)[k].at
	var big := float(q[1]) - float(q[0]) > 4.7
	return roundi(float(table().night[clampi(int(r.of.get("tier", 0)), 0, 2)]) * (float(table().suite) if big else 1.0) / 5.0) * 5


## The best room there is for that money, -1 = none.
func vacant(r: Rooms.Room, cash: int) -> int:
	var best := -1
	for k in rooms(r).size():
		if not taken(r, k) and not (full.get(r.door, [0, {}])[1] as Dictionary).has(k) and price(r, k) <= cash and (best < 0 or price(r, k) > price(r, best)):
			best = k
	return best


## When a room taken now has to be left.
static func until() -> float:
	var h := fposmod(Clock.game_s, DAY) / HOUR
	return (Clock.day() + int(h >= float(table().late))) * DAY + float(table().out) * HOUR


## The doors that player has keys for: src/crime/pockets.gd.
func leaves(peer: int) -> Array:
	var out: Array = []
	var key := Wallet.key_of(peer)
	for r: Rooms.Room in vault.burglary.inside.live:
		var card: Array = (_state.cards as Dictionary).get(key, [])
		var all: bool = not card.is_empty() and card[0] == r.id and float(card[1]) > Clock.game_s
		for k in rooms(r).size():
			if all or _renter(r, k) == key:
				out.append(leaf(r, k))
				if not out.has(r.leaf):
					out.append(r.leaf)
	return out


## The room doors that go with somebody's keys, [] = none.
func leaf_of(l: Life) -> Array:
	var x: Object = maids.of(l) if maids != null else null
	if x != null:
		return range(rooms(x.r).size()).map(func(k: int) -> int: return leaf(x.r, k))
	for r: Rooms.Room in vault.burglary.inside.live:
		if r.door == l.one.home and not rooms(r).is_empty():
			var k := room_of(l)
			return [leaf(r, k)] if k >= 0 and k < rooms(r).size() else []
	return []


# ----------------------------------------------------------------------------------------------- asked by store_security.gd
func near(b: Body, p: Vault.Place) -> int:
	var r := p.room
	if rooms(r).is_empty() or not full.has(r.door):
		return 0
	var peer := int(vault.players.bodies.find_key(b))
	var k := own(peer, r)
	if breakfast != null and breakfast.served(r) and b.eats <= Clock.tick_count and Holdup._off(r.spot(r.row.buffet.top), b) < float(table().reach):
		return W.FOOD
	if k < 0:
		if vault.holdup._staffed(vault.holdup.stores[p.i]):
			return W.DESK if Holdup._off(r.spot(r.row.register), b) < Vault.DESK and vacant(r, 1 << 30) >= 0 and not _behind(b, r) else 0
		return W.CARD if _behind(b, r) and Holdup._off(where(p, W.CARD), b) < 1.3 else 0
	if room_at(r, b.at()) != k:
		var at_desk: bool = supper != null and supper.served() and vault.holdup._staffed(vault.holdup.stores[p.i]) and Holdup._off(r.spot(r.row.register), b) < Vault.DESK
		return W.ORDER if at_desk and not _behind(b, r) else 0
	if supper != null and b.eats <= Clock.tick_count and supper.dish(b, r, k) >= 0:
		return W.DINE
	for w: int in [W.BED, W.BATH]:
		if Holdup._off(where(p, w, k), b) < float(table().reach):
			return w
	return 0


## On the clerk's side of the desk?
static func _behind(b: Body, r: Rooms.Room) -> bool:
	return b.at().distance_to(r.spot(r.row.clerk.at)) < 1.6 and (Basis(Vector3.UP, -r.yaw) * (b.at() - r.at)).x * signf(float(r.row.register[0])) > absf(float(r.row.register[0])) - 0.1


## k: the room, for a bed or a bath.
func where(p: Vault.Place, w: int, k: int = -1) -> Vector3:
	var r := p.room
	if k < 0:
		k = own(int(Net.my_peer()), r)
	match w:
		W.FOOD: return r.spot(r.row.buffet.top)
		W.KNOCK, W.DINE: return supper.where(r, w == W.KNOCK, k)
		W.CARD: return r.spot([float(r.row.clerk.at[0]) + signf(float(r.row.register[0])) * 0.55, 1.2, r.row.clerk.at[1]])
		W.BED when k >= 0:
			var at: Array = r.row.beds[int(rooms(r)[k].bed)].at
			return r.spot([at[0], float(at[1]) + 0.6, at[2]])
		W.BATH when k >= 0:
			var at: Array = rooms(r)[k].bath
			return r.spot([at[0], float(rooms(r)[k].y) + 1.1, at[1]])
	return r.spot(r.row.register)


func word(p: Vault.Place, w: int) -> String:
	match w:
		W.BED: return "REST AND SAVE"
		W.BATH: return "WASH UP"
		W.CARD: return "TAKE THE KEY CARD"
		W.KNOCK: return "KNOCK"
		W.DINE: return "HAVE DINNER"
		W.ORDER: return "DINNER TO THE ROOM FOR $%d" % supper.price(p.room)
		W.FOOD:
			var due: int = breakfast.price(int(Net.my_peer()), p.room)
			return "BREAKFAST FOR $%d" % due if due > 0 else "HAVE BREAKFAST"
	var k := vacant(p.room, Wallet.has(int(Net.my_peer())))
	return "A ROOM FOR $%d" % price(p.room, k if k >= 0 else vacant(p.room, 1 << 30))


## Host.
func use(peer: int, b: Body, p: Vault.Place, w: int) -> void:
	var r := p.room
	var key := Wallet.key_of(peer)
	match w:
		W.DESK:
			var k := vacant(r, Wallet.has(peer))
			if k < 0:
				vault.note(peer, "NOT ENOUGH CASH")
				return
			if vault.police != null and int(vault.police.heat_of(peer)) > 0:
				vault.note(peer, "NOT WHILE THEY ARE LOOKING FOR YOU")
				return
			Wallet.change(peer, -price(r, k), &"room")
			((_state.rent as Dictionary).get_or_add(r.id, {}) as Dictionary)[k] = [key, until()]
			_say(r)
			_keys(peer)
			vault.note(peer, "ROOM %d, UPSTAIRS" % int(rooms(r)[k].no))
			Events.post(&"room_taken", [Players.id_of(peer), r.id, k])
		W.CARD:
			vault.minds.deed("burglary", Players.id_of(peer), b.at())
			give_card(peer, r)
		W.BED:
			if vault.police != null and int(vault.police.heat_of(peer)) > 0:
				vault.note(peer, "NOT WHILE THEY ARE LOOKING FOR YOU")
				return
			combat.nurse(Players.id_of(peer))
			Game.autosave()
			vault.note(peer, "RESTED")
		W.FOOD:
			breakfast.serve(peer, r)
		W.KNOCK:
			supper.knock(peer, r, supper.door_by(b, r))
		W.ORDER:
			supper.order(peer, r)
		W.DINE:
			supper.dine(peer, r)
		W.BATH:
			if clothes != null:
				clothes.scrub(peer)
			vault.note(peer, "CLEAN AGAIN")


func give_card(peer: int, r: Rooms.Room) -> void:
	(_state.cards as Dictionary)[Wallet.key_of(peer)] = [r.id, Clock.game_s + float(table().card) * HOUR]
	_keys(peer)
	vault.note(peer, "A CARD FOR EVERY ROOM")


func _keys(peer: int) -> void:
	if pockets != null:
		pockets._tell(peer)


# ------------------------------------------------------------------------------------------------------------ the host
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 9:
		return
	var t0 := Cost.begin()
	var late := Clock.tick_count % (EVERY * 20) == 9
	for r: Rooms.Room in vault.burglary.inside.live:
		if rooms(r).is_empty():
			continue
		_say(r)
		for k in rooms(r).size():
			_lock(leaf(r, k))
	if late:
		_expire()
	Cost.end(&"inn", t0)


## A door that fell shut is locked, whoever opened it.
func _lock(i: int) -> void:
	var doors: Node = vault.holdup.doors
	if doors.locked(i):
		_shut.erase(i)
	elif absf(doors.list[i].goal) > 0.1 or not _shut.has(i):      # open, or unlocked just now
		_shut[i] = Clock.tick_count
	elif Clock.tick_count - int(_shut[i]) > float(table().shut) * Clock.TICK_HZ:
		doors.open_till.erase(i)
		doors.turn_key(i, true)


## The nights that are over.
func _expire() -> void:
	var gone: Array = []
	for id: String in (_state.rent as Dictionary).keys():
		for k: int in (_state.rent[id] as Dictionary).keys():
			if float(_state.rent[id][k][1]) <= Clock.game_s:
				gone.append(_state.rent[id][k][0])
				(_state.rent[id] as Dictionary).erase(k)
		if (_state.rent[id] as Dictionary).is_empty():
			(_state.rent as Dictionary).erase(id)
	for key: String in (_state.cards as Dictionary).keys():
		if float(_state.cards[key][1]) <= Clock.game_s:
			gone.append(key)
			(_state.cards as Dictionary).erase(key)
	for peer: int in vault.players.bodies:
		if gone.has(Wallet.key_of(peer)):
			_keys(peer)


func _say(r: Rooms.Room) -> void:
	var bits := 0
	var rented := {}
	for l: Life in vault.residents.lives if Clock.tick_count % (EVERY * 4) == 9 or not _sent.has(r.door) else []:
		if l.one.home == r.door and l.mode != Residents.M.GONE and l.mode != Residents.M.BODY:
			var k := room_of(l)
			if k >= 0 and k < rooms(r).size():
				bits |= 1 << k
	if _sent.has(r.door) and Clock.tick_count % (EVERY * 4) != 9:
		bits = int(_sent[r.door][2])
	var stays := bits
	for k in rooms(r).size():
		var who := _renter(r, k)
		if who != "":
			rented[k] = who
			bits &= ~(1 << k)
	var now := [bits, rented, stays, maids.cart_at(r) if maids != null else -1]
	if _sent.get(r.door, []) != now:
		_sent[r.door] = now
		Net.calls.send(&"inn", [r.door, now])


func _told(_from: int, x: Array) -> void:
	full[int(x[0])] = x[1]
	changed.emit(int(x[0]))
