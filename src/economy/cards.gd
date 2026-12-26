extends Node
## Card games: hold'em with fixed bets, at the tables of card rooms and upstairs over bars. Locals who are free sit down and
## play the way they are (brave ones bluff, nervous ones show it), players take any empty chair and buy in. The money on the
## table is real: whoever scares everybody off can take it. docs/systems/cards.md
##
## Where the tables stand comes out of src/interiors/plan.gd (`row.tables`), so any house with one has a game. The host deals;
## everybody near is told what lies on the table, and each player only what is in their own hand.

const Vault := preload("res://src/crime/store_security.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Spots := preload("res://src/actors/spots.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Poker := preload("res://src/economy/poker.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const M := Residents.M
const TABLE := "res://data/economy/cards.json"
const FIRST := 40                  # what near() says for the money on table 0, as in washers.gd: such a house has no machines
const SEATS := 4
const NEAR := 40.0                 # m from which one is told
const RUNS := 4                    # hands somebody plays out in their head in a tick,
const ENOUGH := 90                 #   and altogether
const HOUR := 3600.0
const LIE := 0.82                  # m, the felt
enum P { WAIT, HOLE, FLOP, TURN, RIVER, SHOW }
enum G { TABLE = 15 | 20 << 4, PEEK = 15 | 21 << 4, NECK = 15 | 22 << 4, DRUM = 15 | 23 << 4, BET = 15 | 24 << 4, KNOCK = 15 | 25 << 4 }      # src/view/person.gd
const TELLS := [G.NECK, G.DRUM, G.PEEK]      # what gives them away: each has their own
const EMPTY: Array = []

signal noted(text: String)         # our own screen
signal moved(t: Table)             # every machine: somebody did something, or cards were dealt (`t.last`)

class Seat:
	var who := 0                   # person, 0 = empty
	var stack := 0                 # $ in front of them
	var bet := 0                   # $ put in this round,
	var put := 0                   #   and in this hand
	var folded := true             # not in this hand (any more)
	var show := PackedInt32Array() # what everybody can see of theirs
	var won := 0                   # $ of the last pot
	# Host:
	var peer := 0
	var life: Life = null
	var cards := PackedInt32Array()
	var acted := false
	var sleeve := -1               # the card up there
	var barred := false            # was caught
	var bluff := false             # what this one is played as
	var sum := 0.0                 # odds so far,
	var runs := 0                  #   out of that many
	var looks := 0                 # which seat they look at, SEATS = the cards on the table, SEATS + 1 = their own
	var look_t := 0.0
	var does := 0                  # a gesture,
	var does_t := 0.0              #   for so long
	var gone_by := 0.0             # game time they leave

	func playing() -> bool:
		return who != 0 and not folded

class Table:
	var n := 0                     # place * 16 + which one there
	var p: Vault.Place
	var k := 0
	var of: Dictionary = {}        # {at, sits} in the plan of the room
	var unit := 10
	var seats: Array[Seat] = []
	var phase := P.WAIT
	var board := PackedInt32Array()
	var pot := 0
	var dealer := 0
	var turn := -1
	var t := 0.0                   # s until something happens
	var high := 0                  # what one has to have in this round
	var raises := 0
	var loose := 0                 # $ lying about since everybody ran
	var last: Array = [-1, "", 0]  # who did what, and how many things were done
	# Host:
	var deck: Array[int] = []
	var hand := 0
	var next := 0.0                # s until somebody else might sit down
	var told: Dictionary = {}      # peer -> true
	var dirty := true

	func at() -> Vector3:
		return p.room.spot(row().at)

	func row() -> Dictionary:
		return of

	func taken() -> int:
		return seats.filter(func(s: Seat) -> bool: return s.who != 0).size()

	func live() -> int:
		return seats.filter(func(s: Seat) -> bool: return s.playing()).size()

	func size() -> int:            # $ of a bet now
		return unit * (2 if phase >= P.TURN else 1)

	func dealt() -> bool:
		return phase != P.WAIT and phase != P.SHOW

static var _t: Dictionary = {}

var vault: Vault
var tables: Dictionary = {}        # n -> Table, those in rooms that are there
var hand := PackedInt32Array()     # every machine: our own cards,
var sleeve := -1                   #   the one up our sleeve,
var watched := false               #   and does anybody look at us
var count := {"hands": 0, "folds": 0, "bets": 0, "caught": 0}      # for tests
var _dice: RandomNumberGenerator
var _state: Dictionary = {}        # Game.state.stores.cards: {owed: {player: $}, banned: {player and house: until}, shut: {house: until}}
var _back: Dictionary = {}         # what lay on tables when the world was saved
var _said: Dictionary = {}         # peer -> what they were told last about their own hand
var _greeted: Dictionary = {}      # house -> day


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


## Do they play at that house on that day, at its table k? The same on every machine.
static func on(id: String, over: bool, k: int, day: int) -> bool:
	return absi(hash(["cards", id, k, day])) % 1000 < float(table().on["over" if over else "room"][k]) * 1000.0


## Is there a game in that room today? of: its row in places.rooms, the bake counted the tables. The same on every machine.
static func plays(of: Dictionary, day: int) -> bool:
	return int(of.get("tables", 0)) > 0 and on(String(of.id), Plan.kind_of(String(of.use), String(of.get("name", ""))) != "cardroom", 0, day)


func _ready() -> void:
	table()
	vault.cards = self
	Net.calls.on(&"cards", _told)
	Net.calls.on(&"cards_own", _told_own)
	Net.calls.on(&"cards_note", func(_from: int, x: String) -> void: noted.emit(x))
	Net.calls.on(&"cards_do", _asked, true)
	Clock.tick.connect(_tick)
	if not Net.is_host() or Game.state == null:
		return
	_dice = Game.state.rng.stream("cards")
	_state = Game.state.stores.get_or_add("cards", {"owed": {}, "banned": {}, "shut": {}})
	_back = (_state.owed as Dictionary).duplicate()


func _exit_tree() -> void:
	for n: StringName in [&"cards", &"cards_own", &"cards_note", &"cards_do"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


func note(peer: int, text: String) -> void:
	Net.calls.send(&"cards_note", text, peer)


# ------------------------------------------------------------------------------------------------------- tables and chairs
## Which tables are there now. Every machine.
func _look() -> void:
	var there: Dictionary = {}
	for i in vault.holdup.active:
		var p := vault.all[i]
		if not p.room.ready:
			continue
		var list: Array = p.room.row.get("tables", EMPTY)
		for k in list.size():
			var n := i * 16 + k
			there[n] = true
			if not tables.has(n):
				_open(n, p, k)
	for n: int in tables.keys():
		if not there.has(n):
			_close(tables[n])


func _open(n: int, p: Vault.Place, k: int) -> void:
	var t := Table.new()
	t.n = n
	t.p = p
	t.k = k
	t.of = p.room.row.tables[k]
	t.unit = int(table().unit[clampi(p.tier, 0, 2)])
	var spots: Spots = vault.players.spots
	for s in SEATS:
		t.seats.append(Seat.new())
		var sit: Dictionary = t.row().sits[s]
		var at := p.room.spot(sit.at)
		var up := p.room.spot(sit.way[-1])
		spots.chairs[_chair(t, s)] = {"x": at.x, "y": at.y, "z": at.z, "yaw": p.room.yaw_of(sit), "up": up + Vector3.UP * 0.05, "busy": false}
	t.t = float(table().next)
	tables[n] = t


## Its number among the seats: src/actors/spots.gd.
static func _chair(t: Table, i: int) -> int:
	return Spots.CHAIR + (t.p.i * Plan.TABLES + t.k) * SEATS + i


func _close(t: Table) -> void:
	if Net.is_host():
		for s in t.seats:
			if s.peer != 0:
				_leave(t, s)
	for s in SEATS:
		vault.players.spots.chairs.erase(_chair(t, s))
	tables.erase(t.n)


## Where somebody is who does something there: [table, seat], [] = nowhere.
func seat_of(who: int) -> Array:
	for t: Table in tables.values():
		for i in SEATS:
			if t.seats[i].who == who:
				return [t, i]
	return EMPTY


## Is there a game that player may come up for? Then the way there is no place for staff only.
func lets_in(peer: int, p: Vault.Place) -> bool:
	for k in Plan.TABLES:
		var t: Table = tables.get(p.i * 16 + k)
		if t != null and t.taken() > 0 and t.loose == 0:
			return float((_state.banned as Dictionary).get(_ban(peer, p), 0.0)) < Clock.game_s
	return false


static func _ban(peer: int, p: Vault.Place) -> String:
	return "%s@%s" % [Wallet.key_of(peer), p.id]


# ---------------------------------------------------------------------------------------------------------- what one can do
## Any machine: what our own player could do at the table: [[number of the button, what, text], ...].
func choices() -> Array:
	var mine := seat_of(Players.id_of(Net.my_peer()))
	if mine.is_empty():
		return EMPTY
	var t: Table = mine[0]
	var s: Seat = t.seats[mine[1]]
	var out: Array = []
	if s.folded and s.stack < t.unit:
		return [[1, "buy", "BUY IN WITH $%d" % (int(table().buy) * t.unit)]]
	if not s.playing() or not t.dealt():
		return out
	if t.turn == int(mine[1]):
		var owes := mini(t.high - s.bet, s.stack)
		out.append([1, "fold", "FOLD"])
		out.append([2, "call", "CALL $%d" % owes if owes > 0 else "CHECK"])
		if t.raises < int(table().raises) and s.stack > owes:
			var more := mini(t.high - s.bet + t.size(), s.stack)
			out.append([3, "raise", ("RAISE, $%d" if t.high > 0 else "BET $%d") % more])
		if sleeve < 0 and hand.size() == 2:
			out.append([4, "hide", "FOLD, KEEP THE %s" % called(maxi(hand[0], hand[1]))])
	if sleeve >= 0 and hand.size() == 2:
		out.append([4, "swap", "SWAP IN THE %s" % called(sleeve)])
	return out


static func called(c: int) -> String:
	return String({"J": "JACK", "Q": "QUEEN", "K": "KING", "A": "ACE"}.get(Poker.RANKS[c >> 2], Poker.RANKS[c >> 2]))


func ask(what: String) -> void:
	Net.calls.send(&"cards_do", what, 1)


## Host.
func _asked(peer: int, what: Variant) -> void:
	if not what is String or not Net.is_host():
		return
	var mine := seat_of(Players.id_of(peer))
	if mine.is_empty():
		return
	var t: Table = mine[0]
	var i: int = mine[1]
	var s := t.seats[i]
	if s.peer != peer or s.barred:
		return
	match String(what):
		"buy": _buy(t, s)
		"fold", "call", "raise":
			if t.dealt() and t.turn == i:
				_act(t, i, String(what))
		"hide":
			if t.dealt() and t.turn == i and s.sleeve < 0 and s.cards.size() == 2 and not _seen(t, i, 0.5):
				s.sleeve = maxi(s.cards[0], s.cards[1])
				_act(t, i, "fold")
		"swap":
			if t.dealt() and s.playing() and s.sleeve >= 0 and s.cards.size() == 2 and not _seen(t, i, 1.0):
				_swap(t, s)
				_tell_own(t, i)


func _buy(t: Table, s: Seat) -> void:
	if s.stack >= t.unit or s.playing():
		return
	if float((_state.banned as Dictionary).get(_ban(s.peer, t.p), 0.0)) > Clock.game_s:
		note(s.peer, "NOT WITH YOU")
		return
	var sum := mini(int(table().buy) * t.unit, Wallet.has(s.peer))
	if sum < int(table().least) * t.unit or not Wallet.pay(s.peer, sum, &"cards"):
		note(s.peer, "BRING $%d TO SIT DOWN" % (int(table().least) * t.unit))
		return
	s.stack += sum
	_keep(s)
	_did(t, t.seats.find(s), "sits")


## What of theirs lies on the table goes into the save, so that nobody loses it when the world stops.
func _keep(s: Seat, left: bool = false) -> void:
	if s.peer == 0:
		return
	var key := Wallet.key_of(s.peer)
	if left or s.stack + s.put <= 0:
		_state.owed.erase(key)
	else:
		_state.owed[key] = s.stack + s.put


# ------------------------------------------------------------------------------------------------------ host: who sits there
func _tick(dt: float) -> void:
	var t0 := Cost.begin()
	if Clock.tick_count % 12 == 3:
		_look()
	if not _back.is_empty() and Net.is_host() and Clock.tick_count % 30 == 7:
		_give_back()
	if Net.is_host() and _dice != null and not tables.is_empty():
		_sitting()
		for t: Table in tables.values():
			_run(t, dt)
	elif not Net.is_host():
		for t: Table in tables.values():
			t.t = maxf(t.t - dt, 0.0)
	if not tables.is_empty():
		for t: Table in tables.values():
			for i in SEATS:
				(vault.players.spots.chairs[_chair(t, i)] as Dictionary).busy = t.seats[i].who != 0
	Cost.end(&"cards", t0)


## What somebody had on a table when the world stopped, or their line went dead, is on them again.
func _give_back() -> void:
	for peer: int in vault.players.bodies:
		var key := Wallet.key_of(peer)
		if _back.has(key) and (peer == Net.my_peer() or Net.is_ready(peer)):
			Wallet.change(peer, int(_back[key]), &"cards")
			_state.owed.erase(key)
			_back.erase(key)


## Players who took a chair, or got up.
func _sitting() -> void:
	var on_: Dictionary = {}           # chair -> peer
	for peer: int in vault.players.bodies:
		var b: Body = vault.players.bodies[peer]
		if b.mode == Body.Mode.REST and b.spot >= Spots.CHAIR and b.health > 0.0 and not on_.has(b.spot):
			on_[b.spot] = peer
	for t: Table in tables.values():
		for i in SEATS:
			var s := t.seats[i]
			var peer := int(on_.get(_chair(t, i), 0))
			if s.peer != 0 and s.peer != peer:
				_leave(t, s)
			if peer != 0 and s.who == 0:
				t.seats[i] = Seat.new()
				t.seats[i].peer = peer
				t.seats[i].who = Players.id_of(peer)
				t.dirty = true
				_tell_own(t, i)


## Off with what is theirs.
func _leave(t: Table, s: Seat) -> void:
	var i := t.seats.find(s)
	var peer := s.peer
	if t.dealt() and s.playing():
		_act(t, i, "fold", true)
	if s.stack > 0 and vault.players.bodies.has(peer):
		Wallet.change(peer, s.stack, &"cards")
		s.stack = 0
		s.put = 0
		_keep(s, true)
	# Somebody whose line went dead finds it on them when they are back: `_state.owed`.
	elif s.stack > 0:
		_back[Wallet.key_of(peer)] = s.stack
	t.seats[i] = _empty_of(s)
	t.dirty = true
	_said.erase(peer)
	if vault.players.bodies.has(peer):
		Net.calls.send(&"cards_own", EMPTY, peer)


## An empty chair, but what its last one put into this hand still counts.
static func _empty_of(s: Seat) -> Seat:
	var out := Seat.new()
	out.put = s.put
	return out


## Is there somebody on that floor of the house, or right at the door, who would see a chair fill up out of nothing?
func _eyes_on(t: Table) -> bool:
	for b: Body in vault.players.bodies.values():
		if b.at().distance_to(t.at()) < 45.0 and t.p.room.holds(b.at()) and absf(b.at().y - t.at().y) < 2.0:
			return true
	return false


func _fill(t: Table) -> void:
	var over := t.p.kind != "cardroom"
	if not vault.is_open(t.p) or not on(t.p.id, over, t.k, Clock.day()) or float((_state.shut as Dictionary).get(t.p.id, 0.0)) > Clock.game_s:
		return
	var here := 0                      # players who may want a chair
	for b: Body in vault.players.bodies.values():
		here += int(t.p.room.holds(b.at()))
	var most := SEATS - clampi(here, 1, 3)
	var coming: Array[Life] = []
	for l in vault.residents.lives:
		if not l.booked.is_empty() and Residents.keeps(l) and int(l.booked[0]) == t.p.room.door and (int(l.booked[1]) - Residents.TABLES) / SEATS == t.k and l.mode != M.BODY and l.mode != M.GONE and l.scared <= 0.0:
			coming.append(l)
	if coming.size() >= most:
		if coming.size() > most and here > 1 and t.phase == P.WAIT:      # makes room for a friend of ours
			var who: Life = coming[0]
			for i in SEATS:
				if t.seats[i].life == who:
					_goes(t, i)
		return
	var free := range(SEATS).filter(func(i: int) -> bool: return t.seats[i].who == 0 and not coming.any(func(l: Life) -> bool: return (int(l.booked[1]) - Residents.TABLES) % SEATS == i))
	if free.is_empty():
		return
	var unseen := not _eyes_on(t)
	var i: int = free[_dice.randi() % free.size()]
	var until := Clock.game_s + _dice.randf_range(float(table().stay[0]), float(table().stay[1])) * 60.0
	var may: Array = []                # [score, who]
	for l in vault.residents.lives:
		if not l.mode in [M.IN, M.WALK] or not l.booked.is_empty() or l.fled or Residents.guards(l) or l.one.age < 21 or l.away != "" or l.plan.is_empty() or l.plan[l.k].act == Days.Act.WORK:
			continue
		var d := l.at.distance_to(t.p.room.at)
		if not unseen and d > 260.0:
			continue
		# Whoever likes company and a risk, and doesn't live at the other end of town; with us at the table, whoever is close.
		may.append([d * (0.004 if unseen else 0.03) - float(l.one.traits.social) - float(l.one.traits.brave) * 0.6 + float(absi(hash([l.one.slot, t.p.id])) % 100) * 0.012, l])
	may.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for x: Array in may.slice(0, 12):  # some have to be at work soon
		if vault.residents.deal_in(x[1], t.p.room.door, t.k * SEATS + i, until, unseen):
			return
	t.next = 6.0                       # nobody has the time


## The locals: who sat down, who isn't there any more. false: nobody plays on.
func _locals(t: Table) -> bool:
	for l: Life in vault.residents.close.values() if Clock.tick_count % 6 == 0 else EMPTY:
		if l.booked.is_empty() or int(l.booked[0]) != t.p.room.door or l.mode != M.OUT or l.nook != l.booked or (int(l.booked[1]) - Residents.TABLES) / SEATS != t.k:
			continue
		var i := (int(l.booked[1]) - Residents.TABLES) % SEATS
		if t.seats[i].who == 0:
			var s := Seat.new()
			s.life = l
			s.who = l.one.id
			s.stack = _dice.randi_range(int(table().brings[0]), int(table().brings[1])) * t.unit
			s.gone_by = l.plan[l.k].until
			t.seats[i] = s
			t.dirty = true
		elif t.seats[i].life != l:     # a player was quicker
			l.booked = []
			l.plan[l.k].until = Clock.game_s
	for i in SEATS:
		var s := t.seats[i]
		if s.life == null:
			continue
		var l := s.life
		if l.scared > 0.0 or l.nerve >= 0.0 or l.gesture in [Residents.HANDS, Residents.COWER] or l.mode == M.BODY or l.fled:
			_break(t)
			return false
		if l.mode != M.OUT or l.nook.is_empty() or int(l.nook[0]) != t.p.room.door or l.one.id != s.who:
			if t.dealt() and s.playing():
				_act(t, i, "fold", true)
			l.booked = []
			t.seats[i] = _empty_of(s)
			t.dirty = true
	return true


## They have had enough: up, and out.
func _goes(t: Table, i: int) -> void:
	var s := t.seats[i]
	if s.life != null:
		s.life.booked = []
		if s.life.mode == M.OUT and not s.life.plan.is_empty():
			s.life.plan[s.life.k].until = Clock.game_s
			s.life.gesture = 0
	t.seats[i] = _empty_of(s)
	t.dirty = true


## Everybody up: a gun, a shot, a fight. What was on the table stays there, but for what players grab of their own.
func _break(t: Table) -> void:
	t.loose = t.pot
	for i in SEATS:
		var s := t.seats[i]
		if s.life != null:
			t.loose += s.stack
			var l := s.life
			l.booked = []
			if l.mode == M.OUT and l.scared <= 0.0 and l.nerve < 0.0 and not l.gesture in [Residents.HANDS, Residents.COWER]:
				l.gesture = 0
				l.nerve = 0.2 + 0.4 * _dice.randf()
				l.fright = t.at()
			t.seats[i] = Seat.new()
		elif s.peer != 0:
			s.put = 0
			s.folded = true
			s.cards = PackedInt32Array()
			_keep(s)
			_tell_own(t, i)
	t.pot = 0
	t.board = PackedInt32Array()
	t.phase = P.WAIT
	t.turn = -1
	t.t = float(table().loose)
	_state.shut[t.p.id] = Clock.game_s + float(table().shut) * HOUR
	_did(t, -1, "run")


# ------------------------------------------------------------------------------------------------------------ host: a hand
func _run(t: Table, dt: float) -> void:
	if t.loose > 0:
		t.t -= dt
		if t.t <= 0.0:
			t.loose = 0
			t.dirty = true
		_share(t)
		return
	if not _locals(t):
		_share(t)
		return
	t.next -= dt
	if t.next <= 0.0:
		t.next = 0.5 if not _eyes_on(t) else 9.0
		_fill(t)
	t.t -= dt
	match t.phase:
		P.WAIT:
			if t.t <= 0.0:
				_deal(t)
		P.SHOW:
			if t.t <= 0.0:
				_clear(t)
		_:
			if t.turn < 0:
				if t.t <= 0.0:
					_street(t)
			else:
				_asks(t)
	for i in SEATS:
		if t.seats[i].life != null:
			_sits(t, i, dt)
	_share(t)


func _deal(t: Table) -> void:
	t.t = 1.0
	for i in SEATS:                    # who gets up, or puts something on the table again
		var s := t.seats[i]
		if s.life != null and (s.stack < t.unit or Clock.game_s > s.gone_by or not vault.is_open(t.p)):
			if s.stack < t.unit:
				_says(s, "cards_broke", 1.0)
			_goes(t, i)
	var in_ := range(SEATS).filter(func(i: int) -> bool: return t.seats[i].who != 0 and t.seats[i].stack >= t.unit and not t.seats[i].barred)
	if in_.size() < 2:
		return
	t.hand += 1
	count.hands += 1
	var hidden: Array[int] = []
	for s in t.seats:
		if s.sleeve >= 0:
			hidden.append(s.sleeve)
	t.deck = Poker.deck(hidden)
	t.board = PackedInt32Array()
	t.pot = 0
	t.high = 0
	t.raises = 0
	t.phase = P.HOLE
	for i in SEATS:
		var s := t.seats[i]
		s.put = 0
		s.bet = 0
		s.won = 0
		s.show = PackedInt32Array()
		s.folded = not in_.has(i)
		s.cards = PackedInt32Array()
		if s.folded:
			continue
		s.cards = Poker.draw(t.deck, 2, _dice)
		s.acted = false
		s.sum = 0.0
		s.runs = 0
		if s.life != null:
			s.bluff = _dice.randf() < float(table().bluff.base) + float(table().bluff.brave) * float(s.life.one.traits.brave)
			s.does = G.PEEK
			s.does_t = _dice.randf_range(1.2, 2.4)
			s.looks = SEATS + 1
			s.look_t = s.does_t
		_put(t, s, t.unit / 2)
		s.bet = 0                      # what it costs to be dealt in isn't a bet
	t.dealer = _after(t, t.dealer)
	t.turn = -1
	t.t = float(table().deal) + 0.8
	_did(t, -1, "deal")
	for i in SEATS:
		_tell_own(t, i)
	_open_round(t)


## The next seat round the table that is in this hand.
func _after(t: Table, i: int) -> int:
	for k in range(1, SEATS + 1):
		if t.seats[(ROUND[(ROUND.find(i) + k) % SEATS])].playing():
			return ROUND[(ROUND.find(i) + k) % SEATS]
	return i

const ROUND := [0, 1, 3, 2]        # the chairs as one goes round the table


func _put(t: Table, s: Seat, sum: int) -> void:
	var x := mini(sum, s.stack)
	s.stack -= x
	s.bet += x
	s.put += x
	t.pot += x


func _open_round(t: Table) -> void:
	t.high = 0
	t.raises = 0
	for s in t.seats:
		s.bet = 0
		s.acted = false
		s.sum = 0.0
		s.runs = 0
	# Nobody left who could bet against anybody: the rest of the cards, and that's it.
	if t.seats.filter(func(s: Seat) -> bool: return s.playing() and s.stack > 0).size() < 2:
		return
	_ask(t, _after(t, t.dealer))


func _ask(t: Table, i: int) -> void:
	for k in SEATS:                    # whoever has nothing left just sits there
		if t.seats[i].stack > 0:
			break
		i = _after(t, i)
	var s := t.seats[i]
	t.turn = i
	t.t = float(table().turn)
	if s.life != null:
		var hard := 1.0 if t.high == s.bet else 1.35
		t.t = _dice.randf_range(float(table().think[0]), float(table().think[1])) * hard
		var gives_away := _dice.randf() < (float(table().tell.calm) * (1.0 - float(s.life.one.traits.calm)) + 0.1 if s.bluff else float(table().tell["false"]))
		s.does = tell_of(s.who) if gives_away else 0
		s.does_t = t.t * 0.8 if gives_away else 0.0
	t.dirty = true


## What somebody does with their hands when the cards are bad and they want us to think they are good.
static func tell_of(who: int) -> int:
	return TELLS[absi(hash([who, "tell"])) % TELLS.size()]


## Whose turn it is takes their time.
func _asks(t: Table) -> void:
	var i := t.turn
	var s := t.seats[i]
	if s.life == null:
		if t.t <= 0.0:                 # asleep
			_act(t, i, "call" if t.high == s.bet else "fold")
		return
	if s.runs < ENOUGH:
		s.sum += Poker.odds(s.cards, t.board, t.live() - 1, RUNS, _dice) * RUNS
		s.runs += RUNS
	if t.t <= 0.0:
		_act(t, i, _thinks(t, s))


func _thinks(t: Table, s: Seat) -> String:
	var brave := float(s.life.one.traits.brave)
	var calm := float(s.life.one.traits.calm)
	var e := s.sum / maxi(s.runs, 1) + _dice.randfn(0.0, 0.03 + 0.05 * (1.0 - calm))
	var fair := 1.0 / t.live()
	var owes := mini(t.high - s.bet, s.stack)
	var may := t.raises < int(table().raises) and s.stack > owes
	if owes <= 0:
		if may and (e > fair * (1.45 - 0.25 * brave) and _dice.randf() < 0.85 or s.bluff and _dice.randf() < 0.6):
			return "raise"
		return "call"
	if may and (e > fair * (1.9 - 0.3 * brave) and _dice.randf() < 0.7 or s.bluff and e > fair * 0.4 and _dice.randf() < 0.22):
		return "raise"
	e *= 1.0 - 0.11 * t.raises - (0.08 if t.phase >= P.TURN else 0.0)      # whoever pays that much has something
	var needs := float(owes) / (t.pot + owes)      # what a call has to win to pay
	return "call" if e > needs * (1.12 - 0.2 * (1.0 - calm)) or s.bluff and _dice.randf() < 0.35 else "fold"


## quiet: they aren't there to do it themselves.
func _act(t: Table, i: int, what: String, quiet: bool = false) -> void:
	var s := t.seats[i]
	var mine := t.turn == i
	var did := what
	match what:
		"fold":
			s.folded = true
			s.cards = PackedInt32Array()
			count.folds += 1
		"call":
			did = "call" if t.high > s.bet else "check"
			_put(t, s, t.high - s.bet)
		"raise":
			if t.raises >= int(table().raises) or s.stack <= t.high - s.bet:
				_act(t, i, "call")
				return
			_put(t, s, t.high - s.bet + t.size())
			t.high = maxi(t.high, s.bet)
			t.raises += 1
			count.bets += 1
			for o in t.seats:
				o.acted = false
	s.acted = true
	if s.peer != 0:
		_keep(s)
		_tell_own(t, i)
	if not quiet and s.life != null:
		s.does = {"check": G.KNOCK, "fold": G.BET, "call": G.BET, "raise": G.BET}[did]
		s.does_t = 0.8
		if did == "raise" and t.raises > 1 or did == "fold" and s.put > t.unit * 2:
			_says(s, "cards_raise" if did == "raise" else "cards_fold", 0.35)
	_did(t, i, did)
	if t.live() == 1:
		_win(t)
		return
	if not mine:
		return
	for k in range(1, SEATS + 1):
		var n: int = ROUND[(ROUND.find(i) + k) % SEATS]
		var o := t.seats[n]
		if o.playing() and o.stack > 0 and (not o.acted or o.bet < t.high):
			if t.high > o.bet or t.seats.any(func(q: Seat) -> bool: return q != o and q.playing() and q.stack > 0):
				_ask(t, n)
				return
	t.turn = -1
	t.t = float(table().deal)


func _street(t: Table) -> void:
	if t.phase == P.RIVER:
		_win(t)
		return
	t.phase = (t.phase + 1) as P
	t.board.append_array(Poker.draw(t.deck, 3 if t.phase == P.FLOP else 1, _dice))
	t.t = float(table().deal)
	_did(t, -1, "card")
	for i in SEATS:
		var s := t.seats[i]
		if s.life != null and _dice.randf() < 0.6:
			s.looks = SEATS
			s.look_t = 1.2
	_open_round(t)


func _win(t: Table) -> void:
	var open_ := t.live() > 1
	var put: Array[int] = []
	var worth: Array[int] = []
	for s in t.seats:
		put.append(s.put)
		worth.append((Poker.value(s.cards + t.board) if open_ else 1) if s.playing() else -1)
	var gets := Poker.shares(put, worth)
	var best := 0
	for i in SEATS:
		var s := t.seats[i]
		s.won = gets[i]
		s.stack += gets[i]
		if open_ and s.playing():
			s.show = s.cards
		if gets[i] > gets[best]:
			best = i
	for i in SEATS:
		var s := t.seats[i]
		if s.life != null and s.put > 0:
			var lost := s.put - gets[i]
			if i == best:
				_says(s, "cards_win", 0.4)
			elif lost >= int(table().sore.bets) * t.unit and float(s.life.one.traits.calm) < float(table().sore.calm):
				_says(s, "cards_lose", 1.0)
				if t.seats[best].peer != 0 and vault.tempers != null:
					vault.tempers.provoke(s.life, t.seats[best].who, "taunt")
			elif lost > t.unit * 3:
				_says(s, "cards_lose", 0.3)
		s.put = 0
		s.bet = 0
		if s.peer != 0:
			_keep(s)
	t.pot = 0
	t.turn = -1
	t.phase = P.SHOW
	t.t = float(table().show) * (1.0 if open_ else 0.45)
	_did(t, best, "win")


func _clear(t: Table) -> void:
	t.phase = P.WAIT
	t.board = PackedInt32Array()
	t.t = float(table().next)
	for i in SEATS:
		var s := t.seats[i]
		s.folded = true
		s.cards = PackedInt32Array()
		s.show = PackedInt32Array()
		s.won = 0
		if s.peer != 0:
			_tell_own(t, i)
	_did(t, -1, "clear")


# ------------------------------------------------------------------------------------------------ host: what they look like
func _sits(t: Table, i: int, dt: float) -> void:
	var s := t.seats[i]
	var l := s.life
	if l.held > 0.0 or l.gesture == Residents.HANDS:
		return
	s.does_t -= dt
	s.look_t -= dt
	l.yaw = t.p.room.yaw_of(t.row().sits[i])
	l.gesture = s.does if s.does_t > 0.0 and s.does != 0 else (G.TABLE if s.playing() else 0)
	if s.look_t <= 0.0:
		s.look_t = _dice.randf_range(float(table().looks[0]), float(table().looks[1]))
		var x := _dice.randf()
		if t.turn >= 0 and t.turn != i and x < 0.45:
			s.looks = t.turn
		elif x < 0.62:
			s.looks = SEATS
		elif x < 0.78:
			s.looks = SEATS + 1
		else:
			s.looks = _dice.randi() % SEATS
			if s.looks == i or t.seats[s.looks].who == 0:
				s.looks = SEATS
		if t.turn == i and s.looks < SEATS and _dice.randf() < 0.6:
			s.looks = SEATS + 1
	l.gaze = t.p.room.spot(t.row().sits[s.looks].at) if s.looks < SEATS else (t.at() if s.looks == SEATS else l.at.lerp(t.at(), 0.5))
	l.gaze_t = 0.3


func _says(s: Seat, what: String, how: float) -> void:
	if s.life != null and _dice.randf() < how:
		vault.minds.say(s.life, vault.minds.talk.line(s.life.one.slot, what))


# ----------------------------------------------------------------------------------------------------------- host: cheating
func _looked_at(t: Table, i: int) -> bool:
	return t.seats.any(func(s: Seat) -> bool: return s.life != null and s.looks == i)


## A trick: does anybody at the table see it? Then that was that.
func _seen(t: Table, i: int, ease_: float) -> bool:
	for s in t.seats:
		if s.life == null or _dice.randf() >= (float(table().watched) if s.looks == i else float(table().missed)) * ease_:
			continue
		var c := t.seats[i]
		count.caught += 1
		_says(s, "cards_caught", 1.0)
		vault.minds.deed("cheating", c.who, vault.players.bodies[c.peer].at())
		_state.banned[_ban(c.peer, t.p)] = Clock.game_s + float(table().banned) * HOUR
		for o in t.seats:
			if o.life != null and vault.tempers != null:
				vault.tempers.provoke(o.life, c.who, "provoke" if o == s else "taunt")
		t.pot += c.stack               # whoever wins this one has that too
		c.put += c.stack
		c.stack = 0
		c.sleeve = -1
		c.barred = true
		_keep(c, true)
		note(c.peer, "CAUGHT CHEATING")
		var was := t.turn
		_act(t, i, "fold")
		if was != i:
			t.dirty = true
		return true
	return false


## The one from up there for the one that makes the better hand that way.
func _swap(t: Table, s: Seat) -> void:
	var best := -1
	var out := 0
	for k in 2:
		var x := PackedInt32Array([s.cards[1 - k], s.sleeve])
		var v := Poker.value(x + t.board) * 64 + (x[0] >> 2) + (x[1] >> 2)
		if v > best:
			best = v
			out = k
	var was := s.cards[out]
	s.cards[out] = s.sleeve
	s.sleeve = was


# ---------------------------------------------------------------------------------------------------- the money that lies about
## From store_security.gd near(): FIRST + the table whose money is within reach, 0 = none.
func near(b: Body, p: Vault.Place) -> int:
	for k in Plan.TABLES:
		var t: Table = tables.get(p.i * 16 + k)
		if t != null and t.loose > 0 and Vector2(b.at().x - t.at().x, b.at().z - t.at().z).length() < 1.75 and absf(b.at().y - t.at().y) < 1.2:
			return FIRST + k
	return 0


func where(p: Vault.Place, k: int) -> Vector3:
	var t: Table = tables.get(p.i * 16 + k)
	return t.at() + Vector3.UP * LIE if t != null else p.room.at


func word(p: Vault.Place, k: int) -> String:
	var t: Table = tables.get(p.i * 16 + k)
	return "TAKE THE $%d" % t.loose if t != null else ""


func use(peer: int, b: Body, p: Vault.Place, k: int) -> void:
	var t: Table = tables.get(p.i * 16 + k)
	if t == null or t.loose <= 0:
		return
	var sum := mini(t.loose, Wallet.room(peer))
	if sum <= 0:
		note(peer, "POCKETS FULL. BRING A BAG")
		return
	t.loose -= sum
	Wallet.change(peer, sum, &"robbery")
	vault.minds.deed("robbery", Players.id_of(peer), b.at())
	_did(t, -1, "took")


# ------------------------------------------------------------------------------------------------------------ the network
func _did(t: Table, i: int, what: String) -> void:
	t.last = [i, what, int(t.last[2]) + 1]
	t.dirty = true
	moved.emit(t)


func _word_of(t: Table) -> Array:
	var seats_: Array = []
	for s in t.seats:
		seats_.append([s.who, s.stack, s.bet, s.folded, s.show, s.won])
	return [t.n, t.phase, t.board, t.pot, t.dealer, t.turn, snappedf(t.t, 0.1), t.high, t.raises, t.loose, t.last, seats_]


## To everybody near, when something changed, and to whoever comes near.
func _share(t: Table) -> void:
	for peer: int in vault.players.bodies:
		if peer == Net.my_peer():
			_eyes(t, peer)
			continue
		var b: Body = vault.players.bodies[peer]
		if not Net.is_ready(peer) or b.at().distance_to(t.at()) > NEAR:
			t.told.erase(peer)
			continue
		if t.dirty or not t.told.has(peer):
			t.told[peer] = true
			Net.calls.send(&"cards", _word_of(t), peer)
		_eyes(t, peer)
	t.dirty = false


## Does that player's hand need another word: who looks at them has changed.
func _eyes(t: Table, peer: int) -> void:
	for i in SEATS:
		if t.seats[i].peer == peer and (_said.get(peer, EMPTY) as Array).size() == 3 and bool(_said[peer][2]) != _looked_at(t, i):
			_tell_own(t, i)


func _tell_own(t: Table, i: int) -> void:
	var s := t.seats[i]
	if s.peer == 0:
		return
	_said[s.peer] = [s.cards, s.sleeve, _looked_at(t, i)]
	Net.calls.send(&"cards_own", _said[s.peer], s.peer)


func _told_own(_from: int, x: Array) -> void:
	hand = x[0] if x.size() == 3 else PackedInt32Array()
	sleeve = int(x[1]) if x.size() == 3 else -1
	watched = x.size() == 3 and bool(x[2])


func _told(_from: int, x: Array) -> void:
	if Net.is_host():
		return
	var t: Table = tables.get(int(x[0]))
	if t == null:                      # our room isn't furnished yet
		_look()
		t = tables.get(int(x[0]))
		if t == null:
			return
	t.phase = int(x[1]) as P
	t.board = x[2]
	t.pot = int(x[3])
	t.dealer = int(x[4])
	t.turn = int(x[5])
	t.t = float(x[6])
	t.high = int(x[7])
	t.raises = int(x[8])
	t.loose = int(x[9])
	var news: bool = int(x[10][2]) != int(t.last[2])
	t.last = x[10]
	for i in SEATS:
		var s := t.seats[i]
		var y: Array = x[11][i]
		s.who = int(y[0])
		s.stack = int(y[1])
		s.bet = int(y[2])
		s.folded = bool(y[3])
		s.show = y[4]
		s.won = int(y[5])
	if news:
		moved.emit(t)
