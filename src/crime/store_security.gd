extends Node
## What keeps a shop's money where it is, and the ways around it: back doors with real locks, the alarm company and its
## wires, recorders, three kinds of safe, a guard, and customers' eyes. docs/systems/store_security.md. How well guarded a
## shop is comes from its address (store_rules.gd, data/crime/store_security.json) and is the same for everybody.
##
##   quiet: look around while it is open, pick the back door, cut the wires or type the code, find the numbers, clear the tape
##   loud:  hold the clerk up (holdup.gd), drill, or put a charge on the safe and lose some of what is in it
##
## Whatever somebody leaves behind (a wrecked safe, cut wires, an empty shelf) is found when the shop opens, and whatever the
## recorder still has goes to the police then. The host decides everything; a needle runs on the machine of whoever turns the
## dial (`mine`), as in src/crime/pockets.gd. Body asks through holdup.gd: a shop's register and its safe are one row there.

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Residents := preload("res://src/pop/residents.gd")
const Minds := preload("res://src/pop/minds.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Rules := preload("res://src/crime/store_rules.gd")
const Plan := preload("res://src/interiors/plan.gd")
const Pockets := preload("res://src/crime/pockets.gd")
const Senses := preload("res://src/pop/senses.gd")
const Police := preload("res://src/police/police.gd")
const Cameras := preload("res://src/police/cameras.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cash := preload("res://src/economy/cash.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const M := Residents.M
const EVERY := 3                   # ticks between two looks
const DT := EVERY / 30.0
const HOUR := 3600.0
const REACH := 1.25                # m to a safe, a box, a shelf
const DESK := 1.75                 # m over the counter, to pay
const LAG := 0.35                  # s the needle on their machine may be off
const PATIENCE := 5.0              # s until somebody who was told to leave is shown out
const GUARD_GUN := "harbor_9"
const NEAR := 45.0                 # m from a player within which a shop is looked after

enum S { SHUT, OPEN, BLOWN }
enum What { REGISTER, SAFE, WIRES, PAY, BOARD, BOOKS, JAIL, BOX, SHELF = 8 }        # what near() says: 8 and up are shelves

signal noted(text: String)                      # our own player
signal beeped(i: int)                           # every machine: the gate at its door
signal blown(i: int)
signal changed(i: int)

class Place:
	var i := 0                     # its number in holdup.stores
	var id := ""
	var kind := ""
	var room: Rooms.Room
	var tier := 0
	var row: Dictionary
	var safe_row: Dictionary
	# What everybody knows:
	var safe := S.SHUT
	var got := 0                   # numbers found so far
	var wait := 0.0                # s its time lock still wants, after the last number
	var stay := 0.0                # s it can be opened for then
	var full := true               # is there anything in it
	var drill := -1.0              # 0 .. 1, -1 = none on it
	var jam := false
	var fuse := -1.0               # s
	var cut := false
	var gone: Dictionary = {}      # shelf -> true
	var said: Array = []
	# The host's own:
	var since := 0.0               # game s somebody emptied the safe
	var mended := 0.0              # game s the wires are whole again
	var n := 0                     # how often the code was changed
	var call := -1.0               # s until the alarm company calls
	var line := -1.0               # s until they send somebody to look at a dead line
	var trace: Dictionary = {}     # what somebody will find: what -> game s
	var due := 0.0                 # game s they do
	var drills := 0                # peer who put it there
	var bites := 0.0               # s until it jams
	var who := 0                   # peer the charge is from
	var again := 0.0               # game s the shelves are full again
	var told: Dictionary = {}      # peer -> s they have been where only staff goes

class Basket:
	var i := 0                     # of the shop
	var list: Array = []           # [what, $, shelf]
	var eyes: Dictionary = {}      # Life -> how well they saw it

static var _none: Array = []

var holdup: Holdup
var burglary: Node = null          # src/interiors/burglary.gd: alarms
var cameras: Cameras = null
var police: Police = null
var pockets: Node = null
var theft: Node = null             # gadgets
var liquids: Node = null
var loads: Node = null
var tempers: Node = null
var dye: Node = null               # src/economy/dye.gd
var strong: Node = null            # src/crime/strongbox.gd: the little safe behind a picture
var cases: Node = null             # src/crime/cases.gd: glass cases
var jail: Node = null              # src/pop/jail.gd: the desk in the jail
var ward: Node = null              # src/pop/ward.gd: the desk in a hospital
var inn: Node = null               # src/economy/inn.gd: rooms for the night
var cards: Node = null             # src/economy/cards.gd: money that lies on a card table
var counting: Node = null          # src/crime/counting.gd: who minds the money over a bar
var board: Node = null             # src/crime/board.gd: pictures of thieves by the till
var workwear: Node = null          # src/crime/workwear.gd: clothes one is taken for staff in
var washers: Node = null           # src/economy/washers.gd: the machines in a laundry
var firms: Node = null             # src/economy/firms.gd: whose shop it is
var minds: Minds
var residents: Residents
var players: Players
var all: Array[Place] = []         # the same numbers as holdup.stores
var of_room: Dictionary = {}       # Room -> Place
var mine: Dictionary = {}          # our own dial: {what, i, k, n, mid, wide, s, t, loose}
var busy: Array = ["", 0.0]        # our own hands
var basket: Array = []             # our own: [[what, $], ...]
var fresh := 0.0                   # s: we have just learned something about a shop
var notes: Dictionary = {}         # our own: place id -> what we know (note())
var leaves: Dictionary = {}        # number of a door with a real lock -> Place
var dice: RandomNumberGenerator
var _state: Dictionary = {}
var _dials: Dictionary = {}        # peer -> the same as `mine`, and `from`
var _work: Dictionary = {}         # peer -> [Place, what, s, of, where they stood, word]
var _baskets: Dictionary = {}      # peer -> Basket
var _seen_of: Place = null         # what there is to see at the shop somebody last stood at,
var _seen_list: Dictionary = {}    #   worked out anew every five seconds
var _seen_at := 0
var _looks: Dictionary = {}        # peer -> {what: s}
var _spent: Dictionary = {}        # peer -> true: has to let go of the button first


func setup(p_holdup: Holdup) -> void:
	Rules.prepare()
	holdup = p_holdup
	minds = holdup.minds
	residents = holdup.residents
	players = holdup.players
	loads = holdup.loads
	for i in holdup.stores.size():
		var r: Rooms.Room = holdup.stores[i].room
		var p := Place.new()
		p.i = i
		p.id = r.id
		p.room = r
		p.kind = Plan.kind_of(String(r.of.use), String(r.of.name)) if not r.of.is_empty() else r.kind
		p.tier = int(r.of.get("tier", 0)) if not r.of.is_empty() else int(r.row.get("tier", Rules.T.MEDIUM))
		p.row = Rules.row(p.tier)
		p.safe_row = Rules.safe(p.tier)
		all.append(p)
		of_room[r] = p
		for leaf: int in [r.rear] if r.of.is_empty() else [r.leaf, r.rear]:
			if leaf >= 0:
				leaves[leaf] = p
	holdup.vault = self
	if holdup.doors != null:
		for leaf: int in leaves:
			holdup.doors.tough[leaf] = true
			if leaf == leaves[leaf].room.rear:
				holdup.doors.fronts[leaf] = leaves[leaf].room


func _ready() -> void:
	Net.calls.on(&"vault", _told)
	Net.calls.on(&"vault_me", func(_from: int, x: Array) -> void: busy = [String(x[0]), float(x[1])])
	Net.calls.on(&"vault_note", func(_from: int, t: String) -> void: noted.emit(t))
	Net.calls.on(&"vault_know", func(_from: int, x: Dictionary) -> void:
		notes.merge(x, true)
		fresh = 6.0 if x.size() == 1 else fresh)
	Net.calls.on(&"vault_has", func(_from: int, x: Array) -> void: basket = x)
	Net.calls.on(&"vault_beep", func(_from: int, x: Array) -> void:
		if int(x[0]) < all.size():
			(beeped if int(x[1]) == 0 else blown).emit(int(x[0])))
	Net.calls.on(&"vault_dial", func(_from: int, x: Dictionary) -> void:
		mine = x
		if not mine.is_empty():
			mine.t = 0.0)
	Net.calls.on(&"vault_let", _let_go, true)
	Net.calls.on(&"vault_do", _asked, true)
	if not Net.is_host() or Game.state == null:
		Clock.tick.connect(_run_dial)
		return
	dice = Game.state.rng.stream("store_security")
	_state = Game.state.stores.get_or_add("vaults", {})
	_state.get_or_add("know", {})
	var places: Dictionary = _state.get_or_add("at", {})
	for p in all:
		if places.has(p.id):
			_load(p, places[p.id])
	residents.opened.connect(_opened)
	minds.said_to.connect(_said)
	Net.player_ready.connect(_welcome)
	players.entered.connect(_welcome)
	players.left.connect(func(peer: int) -> void:
		for d: Dictionary in [_dials, _work, _baskets, _looks, _spent]:
			d.erase(peer))
	for peer: int in players.bodies:
		_welcome(peer)
	if police != null:
		police.freed.connect(func(id: int) -> void:
			_baskets.erase(Players.peer_of(id))
			_tell_basket(Players.peer_of(id)))
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"vault", &"vault_me", &"vault_note", &"vault_know", &"vault_has", &"vault_beep", &"vault_dial", &"vault_let", &"vault_do"]:
		Net.calls.off(n)
	for f: Callable in [_tick, _run_dial]:
		if Clock.tick.is_connected(f):
			Clock.tick.disconnect(f)


func _welcome(peer: int) -> void:
	if not players.bodies.has(peer) or peer != Net.my_peer() and not Net.is_ready(peer):
		return
	Net.calls.send(&"vault_know", _known(peer), peer)
	_tell_basket(peer)
	if peer != Net.my_peer():
		for p in all:
			if not p.said.is_empty():
				Net.calls.send(&"vault", p.said, peer)


# ------------------------------------------------------------------------------------------------------------ what is saved
func _load(p: Place, x: Dictionary) -> void:
	p.safe = int(x.get("safe", 0)) as S
	p.since = float(x.get("since", 0.0))
	p.mended = float(x.get("mended", 0.0))
	p.n = int(x.get("n", 0))
	p.trace = x.get("trace", {})
	p.due = float(x.get("due", 0.0))
	p.cut = p.mended > Clock.game_s
	p.full = p.since == 0.0 or p.safe == S.SHUT
	p.said = _word_of(p)


func _keep(p: Place) -> void:
	_state.at[p.id] = {"safe": p.safe, "since": p.since, "mended": p.mended, "n": p.n, "trace": p.trace, "due": p.due}


# --------------------------------------------------------------------------------------------------------------- hours, money
func is_open(p: Place) -> bool:
	return residents.open.has(p.room.door)


## Somebody stands behind its counter and nobody is being robbed. Any machine.
func staffed(p: Place) -> bool:
	return holdup._staffed(holdup.stores[p.i])


## [from, to] it is open on that day of the week, [] = not at all.
func hours(p: Place, day: int) -> Array:
	var folk := residents.folk
	if folk == null or not folk.staff.has(p.room.door):
		return []
	var job: Dictionary = folk.all[int(folk.staff[p.room.door][0])].job
	var h: Vector2 = folk.hours[p.room.door]
	return [h.x, h.y] if (job.days as Array).has(float(day)) else []


## The next time after `from` that somebody opens up.
func opens_next(p: Place, from: float) -> float:
	var day := int(from / 86400.0)
	for k in 8:
		var h := hours(p, posmod(day + k, 7))
		if not h.is_empty():
			var at := (day + k) * 86400.0 + float(h[0]) * HOUR
			if at > from:
				return at
	return from + 86400.0


## What is in the safe now.
func sum(p: Place) -> int:
	return Rules.takings(p.id, p.tier, Clock.game_s, p.since, func(day: int) -> Array: return hours(p, day)) if p.full or p.safe == S.SHUT else 0


func code(p: Place) -> String:
	return Rules.code(p.id, p.tier, p.n)


## Is there anything on the wires outside its back door?
func wired(p: Place) -> bool:
	return not p.room.back.is_empty() and not p.room.of.is_empty() and Rules.has(p.id, p.tier, "alarm")


func alarmed(r: Rooms.Room) -> bool:
	var p: Place = of_room.get(r)
	return p != null and not p.cut and Rules.has(p.id, p.tier, "alarm")


# ----------------------------------------------------------------------------------------------------------------- the tick
func _tick(dt: float) -> void:
	_run_dial(dt)
	if Clock.tick_count % EVERY != 1:
		return
	var t0 := Cost.begin()
	for peer: int in _dials.keys():
		_check_dial(peer)
	for peer: int in _work.keys():
		_go_on(peer)
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.pins < 0:
			_spent.erase(peer)
		elif not _dials.has(peer) and not _spent.has(peer) and leaves.has(b.pins):
			_begin(peer, leaves[b.pins], "door", b.pins)
	for i in holdup.active:
		var p := all[i]
		if _off(p) < NEAR:
			_run(p)
	if Clock.tick_count % 6 == 1:
		_customers()
		_case()
	if Clock.tick_count % 30 == 4:
		_later()
	Cost.end(&"vault", t0)


func _off(p: Place) -> float:
	var d := INF
	for b: Body in players.bodies.values():
		d = minf(d, p.room.off(b.at()))
	return d


func _run(p: Place) -> void:
	if p.wait > 0.0:
		p.wait -= DT
		if p.wait <= 0.0:
			p.stay = float(p.safe_row.stays)
			_near_note(p, "THE TIME LOCK IS OFF. %d SECONDS" % int(p.stay))
	elif p.stay > 0.0:
		p.stay -= DT
		if p.stay <= 0.0:
			p.got = 0                  # it wants all of it again
			_near_note(p, "THE SAFE HAS LOCKED ITSELF AGAIN")
	if p.drill >= 0.0:
		_drill(p)
	if p.fuse >= 0.0:
		p.fuse -= DT
		if p.fuse < 0.0:
			_blow(p)
	_staff_only(p)
	if Clock.tick_count % 6 == 1:
		_say(p)


## Once a second, near or not: calls that are on their way, wires that get mended, what is found in the morning.
func _later() -> void:
	for p in all:
		if p.call >= 0.0:
			p.call -= 1.0
			if p.call < 0.0:
				_call(p, "break_in")
		if p.line >= 0.0:
			p.line -= 1.0
			if p.line < 0.0:
				_call(p, "line_down")
		if p.cut and Clock.game_s > p.mended:
			p.cut = false
			if burglary != null:
				burglary.rearm(p.room)
			_say(p)
		if not p.trace.is_empty() and Clock.game_s >= p.due:
			_found(p)
		if not p.gone.is_empty() and Clock.game_s > p.again:
			p.gone.clear()
			_say(p)


func _call(p: Place, what: String) -> void:
	p.call = -1.0
	p.line = -1.0
	if police != null:
		police.alarm(what, p.room.at)


## Somebody will see that, at the latest when they open up.
func leave(p: Place, what: String) -> void:
	if p.trace.is_empty():
		p.due = Clock.game_s + 150.0 * _rate() if is_open(p) else opens_next(p, Clock.game_s) + float(Rules.table().found) * _rate()
	p.trace[what] = Clock.game_s
	_keep(p)


static func _rate() -> float:
	return 86400.0 / (48.0 * 60.0)


## They open up and see it. What the recorder has goes with the call; if it has nothing, neither have they.
func _found(p: Place) -> void:
	var clerk: Life = holdup.stores[p.i].clerk
	if clerk != null:
		minds.say(clerk, minds.talk.line(clerk.one.slot, "robbed"))
	var since := INF
	for w: String in p.trace:
		since = minf(since, float(p.trace[w]))
	var sent := false
	for c: Cameras.Cam in tapes(p):
		for t: Dictionary in c.tape:
			if int(t.get("place", -1)) == p.i and police != null and not sent and not ((t.desc as Dictionary).is_empty() and (t.car as Dictionary).is_empty()):
				sent = true
				if board != null:
					board.put(p, "burglary", int(t.get("by", 0)), t.desc, 0, true)
				var f := police.agencies.whose(p.room.at)
				var case := f.book.report({"what": "burglary", "x": p.room.at.x, "y": p.room.at.y, "z": p.room.at.z, "case": 0, "desc": t.desc, "car": t.car, "plates": t.plates}, Police.now())
				police.radio._say(case, "", "radio_tape")
				police._take(case, 2.0)
		c.tape = c.tape.filter(func(t: Dictionary) -> bool: return int(t.get("place", -1)) != p.i)
	if not sent and police != null:
		police.alarm("burglary", p.room.at)
	Events.post(&"store_found", [p.id, p.trace.keys(), sent])
	if p.trace.has("wires") or p.trace.has("code"):
		p.n += 1                       # a new code
		for key: String in _state.know:
			if (_state.know[key] as Dictionary).has(p.id):
				_state.know[key][p.id].erase("code")
	if p.trace.has("wires"):
		p.mended = minf(p.mended, Clock.game_s + 2.0 * HOUR)
	p.trace = {}
	if burglary != null and not p.cut:
		burglary.rearm(p.room)
	if p.safe != S.SHUT or p.got > 0:
		p.safe = S.SHUT
		p.got = 0
		p.full = true
	_keep(p)
	_say(p)


func _near_note(p: Place, t: String) -> void:
	for peer: int in players.bodies:
		if (players.bodies[peer] as Body).at().distance_to(safe_at(p)) < 9.0:
			note(peer, t)


func note(peer: int, t: String) -> void:
	Net.calls.send(&"vault_note", t, peer)


# -------------------------------------------------------------------------------------------------------- what there is to touch
func safe_at(p: Place) -> Vector3:
	return p.room.spot(p.room.row.safe) if p.room.row.has("safe") else p.room.at


func wires_at(p: Place) -> Vector3:
	if p.room.back.is_empty():
		return Vector3.INF
	var w := Plan.wires(p.room.back)
	return p.room.spot([w[0], w[1], w[2]])


## From holdup.near(): what of this shop is within reach, 0 = nothing.
func near(b: Body, p: Place) -> int:
	var theirs := owned(b, p)          # nobody breaks into their own safe
	if not theirs and not p.cut and wired(p) and Holdup._off(wires_at(p), b) < REACH:
		return What.WIRES
	if not p.room.ready and p.room.kind == "plan" or not p.room.row.has("safe"):
		return 0
	if not theirs and Holdup._off(safe_at(p), b) < REACH and (p.safe == S.SHUT or p.full) and p.fuse < 0.0:
		return What.SAFE
	var own := b == players.mine()
	if own and board != null and board.owe.has(p.i) and board.near(b, p):      # nobody sells them anything before that
		return What.BOARD
	var has := not basket.is_empty() if own else _baskets.values().any(func(x: Basket) -> bool: return x.i == p.i)
	if has and holdup._staffed(holdup.stores[p.i]) and Holdup._off(p.room.spot(p.room.row.register), b) < DESK:
		return What.PAY
	if not theirs and board != null and board.near(b, p):
		return What.BOARD
	if theirs and int(firms.near(b, p)) != 0:
		return What.BOOKS
	var stay: int = inn.near(b, p) if inn != null and p.kind == inn.KIND else 0
	if stay != 0:
		return stay
	var case: int = cases.near(b, p) if cases != null else 0
	if case != 0:
		return case
	if jail != null and p.kind == "jail" and jail.near(b, p):
		return What.JAIL
	var desk: int = ward.near(b, p) if ward != null else 0
	if desk != 0:
		return desk
	var drum: int = washers.near(b, p) if washers != null else 0
	if drum != 0:
		return drum
	var pot: int = cards.near(b, p) if cards != null else 0
	if pot != 0:
		return pot
	if strong != null and not theirs and strong.near(b, p):
		return What.BOX
	var set_: int = workwear.near(b, p) if workwear != null else 0
	if set_ != 0:
		return set_
	var best := 0
	var least := 1.15
	var list: Array = p.room.row.get("shelves", _none)
	for k in list.size():
		if not p.gone.has(k):
			var d := Holdup._off(p.room.spot(list[k]), b)
			if d < least:
				least = d
				best = What.SHELF + k
	return best


## Is it that player's own?
func owned(b: Body, p: Place) -> bool:
	return firms != null and firms.owns(b, p)


func handle(p: Place, w: int) -> Vector3:
	if workwear != null and w == workwear.HOOK:
		return workwear.where(p)
	match w:
		What.SAFE: return safe_at(p)
		What.WIRES: return wires_at(p)
		What.JAIL: return jail.where(players.mine())
		What.BOX: return strong.where(p)
		What.BOARD: return board.handle(p)
		What.PAY, What.BOOKS: return p.room.spot(p.room.row.register)
	if inn != null and w >= inn.FIRST and p.kind == inn.KIND:
		return inn.where(p, w)
	if ward != null and w == ward.DESK and p.kind == ward.KIND:
		return ward.where(p)
	if washers != null and w >= washers.FIRST and p.kind == "laundry":
		return washers.where(p, w - int(washers.FIRST)) if w - int(washers.FIRST) < (washers.of(p) as Array).size() else p.room.at
	if cards != null and w >= cards.FIRST and not (p.room.row.get("tables", _none) as Array).is_empty():
		return cards.where(p, w - int(cards.FIRST))
	if cases != null and w >= cases.FIRST:
		return cases.where(p, w - int(cases.FIRST)) if w - int(cases.FIRST) < (cases.of(p) as Array).size() else p.room.at
	return p.room.spot(p.room.row.shelves[w - What.SHELF]) if w - What.SHELF < (p.room.row.get("shelves", _none) as Array).size() else p.room.at


func word(b: Body, p: Place, w: int) -> String:
	if workwear != null and w == workwear.HOOK:
		return workwear.word(p)
	if inn != null and w >= inn.FIRST and p.kind == inn.KIND:
		return inn.word(p, w)
	if ward != null and w == ward.DESK and p.kind == ward.KIND:
		return ward.word(b, p)
	if washers != null and w >= washers.FIRST and p.kind == "laundry":
		return washers.word(b, p, w - int(washers.FIRST))
	if cards != null and w >= cards.FIRST and not (p.room.row.get("tables", _none) as Array).is_empty():
		return cards.word(p, w - int(cards.FIRST))
	if cases != null and w >= cases.FIRST:
		return cases.word(b, p, w - int(cases.FIRST))
	if b == players.mine() and not mine.is_empty():
		return "LET GO ON THE GREEN"
	if b == players.mine() and String(busy[0]) != "":
		return "%s %d%%" % [busy[0], roundi(float(busy[1]) * 100.0)]
	match w:
		What.WIRES: return "CUT THE ALARM AND PHONE WIRES"
		What.BOARD: return board.word(p)
		What.BOOKS: return firms.word(b, p)
		What.JAIL: return jail.word(b)
		What.BOX: return strong.word(p)
		What.PAY:
			var owed := 0
			for x: Array in basket:
				owed += int(x[1])
			return "PAY $%d" % owed
		What.SAFE:
			var name_ := String(p.safe_row.name)
			if p.safe != S.SHUT:
				return "TAKE WHAT IS IN THE SAFE"
			if p.drill >= 0.0:
				return "FREE THE DRILL" if p.jam else "DRILLING %d%%" % roundi(p.drill * 100.0)
			if p.wait > 0.0:
				return "TIME LOCK: %d:%02d" % [int(p.wait) / 60, int(p.wait) % 60]
			if p.stay > 0.0:
				return "OPEN THE SAFE (%d S)" % ceili(p.stay)
			if int(p.safe_row.dial) == 0:
				return "PRY THE %s OPEN" % name_
			return "HOLD TO TURN THE DIAL: NUMBER %d OF %d" % [p.got + 1, int(p.safe_row.dial)]
	var g := goods(p, w - What.SHELF)
	return "TAKE THE %s" % g[0] if owned(b, p) else "TAKE THE %s, $%d" % [g[0], int(g[1])]


func goods(p: Place, k: int) -> Array:
	return Rules.goods(p.id, p.kind, k, Clock.day())


## What else our own player could do with the safe in front of them: [[what, text], ...] for the keys 1 and 2.
func more() -> Array:
	var b := players.mine()
	if b == null or String(busy[0]) != "" or not mine.is_empty():
		return []
	var n := int(holdup.near(b))
	if n != 0 and (n - 1) % Holdup.WHATS == What.BOX:
		return strong.more(b, all[(n - 1) / Holdup.WHATS])
	if n == 0 or (n - 1) % Holdup.WHATS != What.SAFE:
		return []
	var p := all[(n - 1) / Holdup.WHATS]
	if p.safe != S.SHUT or p.drill >= 0.0 or p.fuse >= 0.0 or p.stay > 0.0:
		return []
	var out: Array = []
	if _has_drill(b, burglary.mine if burglary != null else []):
		out.append(["drill", "PUT THE DRILL ON IT"])
	if b.gear & Pockets.Lock.Gear.CHARGE:
		out.append(["charge", "SET THE CHARGE"])
	return out


func ask(what: String) -> void:
	Net.calls.send(&"vault_do", what, 1)


## The one from the garage, or one somebody sells for hanging pictures.
static func _has_drill(b: Body, swag: Array) -> bool:
	return b.gear & Pockets.Lock.Gear.DRILL != 0 or swag.any(func(t: Array) -> bool: return String(t[0]) == "POWER DRILL")


## Host: the button, at that place.
func use(b: Body, p: Place, w: int) -> void:
	var found: Variant = players.bodies.find_key(b)
	if found == null or not Net.is_host() or b.again:
		return
	var peer := int(found)
	if _work.has(peer) or _dials.has(peer):
		return
	if workwear != null and w == workwear.HOOK:
		workwear.use(peer, b, p)
		return
	if ward != null and w == ward.DESK and p.kind == ward.KIND:
		ward.use(peer, b, p)
		return
	if inn != null and w >= inn.FIRST and p.kind == inn.KIND:
		inn.use(peer, b, p, w)
		return
	if washers != null and w >= washers.FIRST and p.kind == "laundry":
		washers.use(peer, b, p, w - int(washers.FIRST))
		return
	if cards != null and w >= cards.FIRST and not (p.room.row.get("tables", _none) as Array).is_empty():
		cards.use(peer, b, p, w - int(cards.FIRST))
		return
	if cases != null and w >= cases.FIRST:
		cases.use(peer, b, p, w - int(cases.FIRST))
		return
	match w:
		What.WIRES:
			_work[peer] = [p, "wires", 0.0, float(p.row.cut), b.at(), "CUTTING THE WIRES"]
			minds.deed("tampering", Players.id_of(peer), b.at())
		What.PAY: _pay(peer, p)
		What.BOARD: board.use(peer, b, p)
		What.BOOKS: firms.use(peer, b, p)
		What.JAIL: jail.use(peer, b, p)
		What.BOX: strong.use(peer, b, p)
		What.SAFE: _at_safe(peer, p, b)
		_: _grab(peer, p, w - What.SHELF, b)


func _at_safe(peer: int, p: Place, b: Body) -> void:
	if p.safe != S.SHUT:
		_empty(peer, p, b)
	elif p.drill >= 0.0:
		if p.jam:
			p.jam = false
			p.bites = dice.randf_range(7.0, 16.0)
	elif p.wait > 0.0:
		return
	elif p.stay > 0.0:
		_open(p, peer)
	elif int(p.safe_row.dial) == 0:
		_work[peer] = [p, "pry", 0.0, float(p.safe_row.pry), b.at(), "PRYING IT OPEN"]
	else:
		_begin(peer, p, "safe", -1)


func _asked(peer: int, x: Variant) -> void:
	var b: Body = players.bodies.get(peer)
	if not x is String or b == null or b.health <= 0.0:
		return
	var n := int(holdup.near(b))
	if n != 0 and (n - 1) % Holdup.WHATS == What.BOX:
		strong.ask(peer, b, all[(n - 1) / Holdup.WHATS], String(x))
		return
	if n == 0 or (n - 1) % Holdup.WHATS != What.SAFE:
		return
	var p := all[(n - 1) / Holdup.WHATS]
	if p.safe != S.SHUT or p.drill >= 0.0 or p.fuse >= 0.0:
		return
	if x == "drill" and _has_drill(b, burglary._swag(peer) if burglary != null else []):
		p.drill = 0.0
		p.jam = false
		p.drills = peer
		p.bites = dice.randf_range(6.0, 14.0)
		leave(p, "safe")
		minds.deed("burglary", Players.id_of(peer), b.at())
	elif x == "charge" and b.gear & Pockets.Lock.Gear.CHARGE and theft != null:
		theft.spend(peer, "charge")
		p.fuse = float(Rules.table().charge.fuse)
		p.who = peer
		leave(p, "safe")
		_near_note(p, "THE FUSE IS LIT. GET AWAY FROM IT")
	_say(p)


# ------------------------------------------------------------------------------------------------------ hands that take a while
func _go_on(peer: int) -> void:
	var w: Array = _work[peer]
	var b: Body = players.bodies.get(peer)
	var p: Place = w[0]
	if b == null or b.health <= 0.0 or b.stun > 0.0 or b.mode != Body.Mode.GROUND or b.at().distance_to(w[4]) > 0.7:
		_stop(peer)
		return
	w[2] = float(w[2]) + DT
	if w[1] == "pry":
		_loud(p, float(p.safe_row.loud) * DT)
	if float(w[2]) < float(w[3]):
		Net.calls.send(&"vault_me", [w[5], float(w[2]) / float(w[3])], peer)
		return
	_stop(peer)
	match String(w[1]):
		"wires": _cut(p, peer)
		"pry": _open(p, peer)


func _stop(peer: int) -> void:
	_work.erase(peer)
	Net.calls.send(&"vault_me", ["", 0.0], peer)


## Alarm, phone and whatever sends pictures out of the shop.
func _cut(p: Place, peer: int) -> void:
	p.cut = true
	p.mended = Clock.game_s + 14.0 * HOUR
	p.call = -1.0
	if p.row.line != null:
		p.line = float(p.row.line)
	leave(p, "wires")
	if bool(p.row.cloud) and cameras != null:
		for c: Cameras.Cam in tapes(p):
			cameras.turn(c, Cameras.St.LOOPED, 14.0)
	if burglary != null:
		burglary.silence(p.room)
	note(peer, "ALARM AND PHONE ARE DEAD" if p.row.line == null else "DEAD. THE ALARM COMPANY WILL SEND SOMEBODY IN %d MINUTES" % roundi(p.line / 60.0))
	_say(p)


func _open(p: Place, peer: int) -> void:
	p.safe = S.OPEN
	p.full = _sum_shut(p) > 0 or _trays(p)
	p.stay = 0.0
	p.wait = 0.0
	p.got = 0
	p.drill = -1.0
	leave(p, "safe")
	Events.post(&"safe_open", [p.id, Players.id_of(peer), false])
	if not p.full:
		note(peer, "EMPTY. THEY WERE AT THE BANK")
	_say(p)


## A jeweler's best things spend the night in there.
func _trays(p: Place) -> bool:
	return cases != null and not cases.in_safe(p).is_empty()


func _sum_shut(p: Place) -> int:
	return Rules.takings(p.id, p.tier, Clock.game_s, p.since, func(day: int) -> Array: return hours(p, day))


## Into a sack, which somebody has to carry out of there.
func _empty(peer: int, p: Place, b: Body) -> void:
	if not p.full:
		return
	var money := _sum_shut(p)
	if p.safe == S.BLOWN:
		money = int(money * float(p.trace.get("left", 0.5)))
	var trays: int = cases.empty_safe(peer, p, b) if cases != null else 0
	p.full = _trays(p)                 # what didn't fit into their pockets
	p.since = Clock.game_s
	_keep(p)
	minds.deed("burglary", Players.id_of(peer), b.at())
	if money > 0:
		Events.post(&"shop_robbed", [p.id, peer, money])
	if money <= 0:
		note(peer, "THE BEST OF IT: %d TRAYS" % trays if trays > 0 else ("YOU CAN'T CARRY ANY MORE" if b.slung != 0 or b.holds != 0 else "POCKETS FULL. BRING A BAG"))
		_say(p)
		return
	var l: RefCounted = loads.make("sack", b.at() + b.forward() * 0.45 + Vector3.UP * 0.5, b.yaw) if loads != null else null
	if l != null:
		l.rec.by = "store"
		var bad := int(money * float(Cash.table().marked)) if String(Rules.row(p.tier).safe) == "timed" else 0
		loads.bags.put_in(l, "marked", bad)
		loads.bags.put_in(l, "cash", money - bad)
		if dye != null and p.safe != S.BLOWN:
			dye.safe(l, p)
	else:
		Wallet.change(peer, money, &"burglary")
	note(peer, "$%d%s" % [money, ", SOME OF IT BURNED" if p.safe == S.BLOWN else ""])
	_say(p)


## What the neighbors, and whoever is in there, hear of it.
func _loud(p: Place, how: float) -> void:
	if burglary != null:
		burglary.noise(p.room, how)
	var s := holdup.stores[p.i]
	if s.clerk != null and how > 0.05 and not minds.busy.has(s.clerk) and s.clerk.at.distance_to(safe_at(p)) < 14.0 and dice.randf() < how * 2.0:
		residents.halt(s.clerk, 3.0, safe_at(p))
		if minds._may(s.clerk, "racket", 12.0):
			minds.say(s.clerk, minds.talk.line(s.clerk.one.slot, "racket"))


# ------------------------------------------------------------------------------------------------------------- drill and charge
func _drill(p: Place) -> void:
	var by: Body = players.bodies.get(p.drills)
	if p.jam or by == null:
		return
	p.bites -= DT
	if p.bites <= 0.0 and p.drill < 0.93:
		p.jam = true                   # somebody has to be there for that
		_near_note(p, "THE DRILL IS STUCK")
		return
	p.drill += DT / float(p.safe_row.drill)
	_loud(p, float(p.safe_row.loud) * DT)
	if p.drill >= 1.0:
		_open(p, p.drills)


func _blow(p: Place) -> void:
	var at := safe_at(p)
	var left: Array = p.safe_row.blast
	p.safe = S.BLOWN
	p.got = 0
	p.wait = 0.0
	p.stay = 0.0
	p.full = _sum_shut(p) > 0 or _trays(p)
	leave(p, "safe")
	p.trace.left = dice.randf_range(float(left[0]), float(left[1]))
	_keep(p)
	if liquids != null:
		liquids.blast(at + p.room.spot([0, 0, 0.35]) - p.room.at, float(Rules.table().charge.power), Players.id_of(p.who))
	_loud(p, 6.0)
	Events.post(&"safe_open", [p.id, Players.id_of(p.who), true])
	Net.calls.send(&"vault_beep", [p.i, 1])
	_say(p)


# ---------------------------------------------------------------------------------------------------------------- the needle
## A pin of a lock or a number of a dial: hold, let go on the green.
func _begin(peer: int, p: Place, what: String, leaf: int) -> void:
	var row: Dictionary = p.row if what == "door" else (strong.table() if what == "box" else p.safe_row)
	var k: int = p.got if what == "safe" else int(strong.box(p).got) if what == "box" else int((_state.get_or_add("pins", {}) as Dictionary).get("%d %d" % [peer, leaf], 0))
	var n := int(p.row.pins) if what == "door" else int(row.dial)
	var wide := float(row.wide)
	var b: Body = players.bodies[peer]
	_dials[peer] = {"what": what, "i": p.i, "k": k, "n": n, "leaf": leaf, "s": float(row.s), "wide": wide, "mid": Rules.green(p.id, "%s%d" % [what, leaf], k, wide), "loose": false, "t": 0.0, "from": b.at()}
	Net.calls.send(&"vault_dial", _dials[peer], peer)


func _check_dial(peer: int) -> void:
	var d: Dictionary = _dials[peer]
	var b: Body = players.bodies.get(peer)
	d.t = float(d.t) + DT
	if b == null or b.health <= 0.0 or b.stun > 0.0 or b.mode != Body.Mode.GROUND or b.at().distance_to(d.from) > 0.6 or float(d.t) > 25.0:
		_end(peer)


func _end(peer: int) -> void:
	_spent[peer] = true
	_dials.erase(peer)
	Net.calls.send(&"vault_dial", {}, peer)


func _run_dial(dt: float) -> void:
	fresh = maxf(fresh - dt, 0.0)
	if not mine.is_empty():
		mine.t = float(mine.t) + dt


## Our own player let go of the button.
func finish() -> void:
	if not mine.is_empty():
		Net.calls.send(&"vault_let", Pockets.needle(float(mine.t), float(mine.s)) if float(mine.t) > 0.15 else -1.0, 1)
		mine = {}


func _let_go(peer: int, x: Variant) -> void:
	var d: Dictionary = _dials.get(peer, {})
	if not x is float or d.is_empty():
		return
	_end(peer)
	var at := float(x)
	if at < 0.0:                       # only touched it
		return
	var ours := false
	var t := maxf(float(d.t) - LAG, 0.0)
	while t < float(d.t) + 0.2 and not ours:
		ours = absf(Pockets.needle(t, float(d.s)) - at) < 0.07
		t += 0.03
	if not ours:
		at = Pockets.needle(float(d.t), float(d.s))
	var p := all[int(d.i)]
	var off := absf(at - float(d.mid)) - float(d.wide) * 0.5
	var hit := off <= 0.0
	var close := off <= float(Pockets.table().close) * 0.6
	if d.what == "safe":
		if hit:
			p.got += 1
			if p.got >= int(d.n):
				if int(p.safe_row.wait) > 0:
					p.wait = float(p.safe_row.wait)
					note(peer, "THAT'S ALL OF THEM. THE TIME LOCK WANTS %d MINUTES" % ceili(p.wait / 60.0))
				else:
					_open(p, peer)
			else:
				note(peer, "THAT'S ONE. %d TO GO" % (int(d.n) - p.got))
		elif not close:
			p.got = maxi(p.got - int(p.safe_row.slip), 0)
			note(peer, "LOST IT" if p.got == 0 else "TOO FAR. BACK TO NUMBER %d" % (p.got + 1))
	elif d.what == "box":
		strong.turned(peer, p, hit, close)
	else:
		var key := "%d %d" % [peer, int(d.leaf)]
		var pins: Dictionary = _state.pins
		if hit:
			pins[key] = int(d.k) + 1
			if int(pins[key]) >= int(d.n):
				pins.erase(key)
				holdup.doors.picked(int(d.leaf))
				note(peer, "IT'S OPEN")
			else:
				note(peer, "%d OF %d PINS" % [int(pins[key]), int(d.n)])
		elif not close:
			pins.erase(key)
			if int(d.k) > 0:
				note(peer, "THE PINS FELL BACK")
	_say(p)


# --------------------------------------------------------------------------------------------------------- the alarm company
## burglary.gd: the panel has counted down. How long until somebody hears of it; INF = only the neighbors.
func tripped(r: Rooms.Room) -> bool:
	var p: Place = of_room.get(r)
	if p == null:
		return false
	var s := Rules.call_after(p.tier, r.beat, dice.randf())
	p.call = s if s < INF else -1.0
	return true


func siren(r: Rooms.Room) -> bool:
	var p: Place = of_room.get(r)
	return p == null or bool(p.row.siren)


## s the panel gives and s it takes to type there. {} = it wants a code nobody has told them.
func panel(peer: int, r: Rooms.Room) -> Dictionary:
	var p: Place = of_room.get(r)
	if p == null:
		return {}
	return {"s": 2.0 if code(p) != "" and knows(peer, p, "code") else float(p.row.panel), "ok": code(p) == "" or knows(peer, p, "code"), "code": code(p)}


## The panel was typed at with the right code.
func quiet(r: Rooms.Room) -> void:
	var p: Place = of_room.get(r)
	if p != null:
		p.call = -1.0


# ------------------------------------------------------------------------------------------------------------- the recorder
func tapes(p: Place) -> Array:
	return cameras.inside.get(p.room.door, []) if cameras != null else []


## Somebody who has no business in there walks through the picture.
## Returns what could be made out of them.
func filmed(peer: int, r: Rooms.Room, what: String = "burglary") -> Dictionary:
	var p: Place = of_room.get(r)
	var b: Body = players.bodies.get(peer)
	var out := {}
	if p == null or b == null:
		return out
	for c: Cameras.Cam in tapes(p):
		var how := cameras.sees(c, b)
		if how > 0.0:
			var x := cameras._shows(c, Players.id_of(peer), b, how)
			x.place = p.i
			cameras._record(c, {"id": Players.id_of(peer), "case": -90000 - p.i * 64 - peer, "what": what, "at": b.at(), "t": Police.now()}, x)
			out.merge(x.desc)
	return out


# -------------------------------------------------------------------------------------------------------------- customers
## Something off a shelf. Nobody minds until it leaves the shop.
func _grab(peer: int, p: Place, k: int, b: Body) -> void:
	if k < 0 or k >= (p.room.row.get("shelves", _none) as Array).size() or p.gone.has(k):
		return
	var g := goods(p, k)
	var theirs := owned(b, p)
	if theirs or not is_open(p):
		if burglary == null or burglary._swag(peer).size() >= burglary._room_for(b):
			note(peer, "YOU CAN'T CARRY ANY MORE")
			return
		p.gone[k] = true
		p.again = Clock.game_s + 20.0 * HOUR
		burglary._swag(peer).append([g[0], int(g[1])])
		burglary._tell_swag(peer)
		if theirs:
			firms.took(peer, p, int(g[1]))
			_say(p)
			return
		leave(p, "shelf")
		minds.deed("burglary", Players.id_of(peer), b.at())
		_say(p)
		return
	var x: Basket = _baskets.get(peer)
	if x == null or x.i != p.i:
		x = Basket.new()
		x.i = p.i
		_baskets[peer] = x
	if x.list.size() >= int(Rules.table().carry):
		note(peer, "YOUR HANDS ARE FULL")
		return
	p.gone[k] = true
	p.again = Clock.game_s + 20.0 * HOUR
	x.list.append([g[0], int(g[1]), k])
	for l: Life in residents.close.values():
		if not l.nook.is_empty() and int(l.nook[0]) == p.room.door and l.mode == M.OUT:
			var how := minds.sees(l, b)
			if how > 0.05:
				x.eyes[l] = maxf(float(x.eyes.get(l, 0.0)), how)
	_tell_basket(peer)
	_say(p)


func _tell_basket(peer: int) -> void:
	if peer != 0 and (peer == Net.my_peer() or Net.is_ready(peer)):
		var x: Basket = _baskets.get(peer)
		Net.calls.send(&"vault_has", x.list.map(func(g: Array) -> Array: return [g[0], g[1]]) if x != null else [], peer)


func _pay(peer: int, p: Place) -> void:
	var x: Basket = _baskets.get(peer)
	if x == null or x.i != p.i:
		return
	var owed := 0
	for g: Array in x.list:
		owed += int(g[1])
	if not Wallet.pay(peer, owed, &"shop"):
		note(peer, "YOU ONLY HAVE $%d" % Wallet.has(peer))
		return
	_pocket(peer, x)
	var s := holdup.stores[p.i]
	if s.clerk != null:
		minds.say(s.clerk, minds.talk.line(s.clerk.one.slot, "sold"))
		minds.deed_seen("met", s.clerk, peer, 0.9)
	var kept: Dictionary = holdup._state.get(p.id, {})
	if not kept.is_empty():
		kept.sum = float(kept.sum) + owed


func _pocket(peer: int, x: Basket) -> void:
	_baskets.erase(peer)
	if burglary != null:
		for g: Array in x.list:
			burglary._swag(peer).append([g[0], int(g[1])])
		burglary._tell_swag(peer)
	_tell_basket(peer)


func _customers() -> void:
	for peer: int in _baskets.keys():
		var x: Basket = _baskets[peer]
		var p := all[x.i]
		var b: Body = players.bodies.get(peer)
		if b == null:
			_baskets.erase(peer)
			continue
		var l := Basis(Vector3.UP, -p.room.yaw) * (b.at() - p.room.at)
		if p.room.holds(b.at()):
			# On the way to the door with their hands full: somebody who saw it says so once.
			if l.z > -1.4 and holdup._off(p.room.spot(p.room.row.register), b) > DESK:
				for w: Life in x.eyes:
					if _staff(w, p) and float(x.eyes[w]) > float(Rules.table().seen) and minds._may(w, "pay", 20.0):
						minds.say(w, minds.talk.line(w.one.slot, "pay_first"))
			continue
		_walk_out(peer, p, x, b)


## Works there: behind the counter, or in uniform.
func _staff(l: Life, p: Place) -> bool:
	return not l.nook.is_empty() and int(l.nook[0]) == p.room.door and (int(l.nook[1]) < 0 or int(l.nook[1]) >= Residents.DESKS and int(l.nook[1]) < Residents.BEDS)


## Out of the door, and not paid for.
func _walk_out(peer: int, p: Place, x: Basket, b: Body) -> void:
	var worth := 0
	var most := 0
	for g: Array in x.list:
		worth += int(g[1])
		most = maxi(most, int(g[1]))
	_pocket(peer, x)
	filmed(peer, p.room, "shoplifting")
	var tagged := int(p.row.tags) > 0 and most >= int(p.row.tags)
	if tagged:
		Net.calls.send(&"vault_beep", [p.i, 0])
	var after: Array = []
	for l: Life in residents.close.values():
		if l.nook.is_empty() or int(l.nook[0]) != p.room.door or l.mode != M.OUT:
			continue
		var how := float(x.eyes.get(l, 0.0))
		if tagged and _staff(l, p):
			how = maxf(how, 0.55)
		if how > float(Rules.table().seen) and (_staff(l, p) or float(l.one.traits.honest) > 0.72):
			after.append([l, how])
	if after.is_empty():
		var film := filmed(peer, p.room, "shoplifting") if worth >= int(Rules.table().taped) else {}      # somebody goes through the tape for that
		if board != null and film.has("top"):
			board.put(p, "shoplifting", peer, film, worth, true)
			note(peer, "THE CAMERA SAW THAT")
			return
		note(peer, "NOBODY SAW A THING")
		return
	var id := Players.id_of(peer)
	minds.deed("shoplifting", id, b.at())
	if board != null:
		for a: Array in after:
			if _staff(a[0], p):
				var film := filmed(peer, p.room, "shoplifting")
				var said := Senses.made_out(Minds.worn(id), maxf(float(a[1]), 0.7))      # they stood in front of them long enough
				said.merge(film)
				board.put(p, "shoplifting", peer, said, worth, not film.is_empty())
				break
	var told_ := false
	for a: Array in after:
		var l: Life = a[0]
		minds.say(l, minds.talk.line(l.one.slot, "thief"))
		var rec := minds.deed_seen("shoplifting", l, peer, float(a[1]))
		var chases := Residents.guards(l) or float(l.one.traits.brave) > float(Rules.table().runs) and worth >= 20
		if chases and tempers != null and tempers.chase(l, id):
			continue
		if not told_ and worth >= 40 and not rec.is_empty() and _staff(l, p):
			told_ = true
			var crime := rec.duplicate(true)
			crime.merge({"by": id, "witness": l.one.id, "y": b.at().y}, true)
			minds.call_in(l, crime)
	note(peer, "SOMEBODY SAW THAT")


## While it is open: the back is no place for customers, and where there is a guard, nor is the front for a drawn gun.
func _staff_only(p: Place) -> void:
	if not is_open(p) or holdup.stores[p.i].phase != Holdup.P.QUIET:
		p.told.clear()
		return
	var guard: Life = null
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if not p.room.holds(b.at()):
			p.told.erase(peer)
			continue
		if guard == null and b.arms.armed():
			guard = _guard(p)
		var back: bool = p.room.behind(b.at()) and not (cards != null and cards.lets_in(peer, p))
		var armed := guard != null and b.arms.armed()
		if b.health <= 0.0 or not back and not armed or owned(b, p):
			p.told.erase(peer)
			continue
		var who: Life = null
		for w: Life in residents.close.values():
			if _staff(w, p) and not Residents.heavy(w) and w.mode == M.OUT and (w == guard or not armed or back) and minds.sees(w, b, p.told.has(peer)) > 0.12 and (who == null or w == guard):
				who = w
		if who == null:
			continue
		if back and not p.told.has(peer) and workwear != null and workwear.lets(peer, who, p, DT):
			continue
		var t := float(p.told.get(peer, 0.0))
		p.told[peer] = t + DT
		residents.halt(who, 1.0, b.at())
		if t == 0.0:
			minds.say(who, minds.talk.line(who.one.slot, "staff_only" if back else "put_away"))
		elif t < PATIENCE and t + DT >= PATIENCE:
			_shown_out(p, peer, who, b, armed)


## They were told, and are still there.
func _shown_out(p: Place, peer: int, who: Life, b: Body, armed: bool) -> void:
	var id := Players.id_of(peer)
	if armed and Residents.guards(who):
		minds.say(who, minds.talk.line(who.one.slot, "drop_it"))
		if holdup.fight(who, peer, GUARD_GUN):
			return
	var what := "gun_out" if armed and not p.room.behind(b.at()) else "trespass"
	minds.deed(what, id, b.at())
	filmed(peer, p.room, what)
	var rec := minds.deed_seen(what, who, peer, 0.7)
	if Residents.guards(who) and tempers != null and tempers.chase(who, id):
		return
	if not rec.is_empty():
		var crime := rec.duplicate(true)
		crime.merge({"by": id, "witness": who.one.id, "y": b.at().y}, true)
		minds.call_in(who, crime)


# ---------------------------------------------------------------------------------------------------------- looking around
func _known(peer: int) -> Dictionary:
	return (_state.know as Dictionary).get_or_add(Wallet.key_of(peer), {})


func knows(peer: int, p: Place, what: String) -> bool:
	return (_known(peer).get(p.id, {}) as Dictionary).has(what)


## They know that of a shop from now on: for the panel, and in the Jotter on their phone.
func learn(peer: int, p: Place, what: String, says: String) -> bool:
	var k: Dictionary = _known(peer).get_or_add(p.id, {})
	if k.get(what, "") == says:
		return false
	k[what] = says
	k.at = Clock.game_s
	Net.calls.send(&"vault_know", {p.id: k}, peer)
	note(peer, "NOTED: " + says)
	return true


## That isn't so any more, whoever knew it.
func forget(p: Place, what: String) -> void:
	for key: String in _state.know:
		if (_state.know[key] as Dictionary).has(p.id):
			_state.know[key][p.id].erase(what)
	for peer: int in players.bodies:
		if _known(peer).has(p.id) and (peer == Net.my_peer() or Net.is_ready(peer)):
			Net.calls.send(&"vault_know", {p.id: _known(peer)[p.id]}, peer)


## What one can learn of a place by looking: {what: [where, the note]}.
func sights(p: Place) -> Dictionary:
	var r := p.room
	var out := {}
	if not r.row.has("safe"):
		return out
	var cams := tapes(p)
	if not cams.is_empty():
		out.camera = [(cams[0] as Cameras.Cam).at, "A CAMERA THAT SENDS ITS PICTURES AWAY" if bool(p.row.cloud) else "A CAMERA, WITH A TAPE SOMEWHERE"]
		if (cams[0] as Cameras.Cam).box != Vector3.INF:
			out.recorder = [(cams[0] as Cameras.Cam).box, "THE ROUTER OF THE CAMERAS" if bool(p.row.cloud) else "THE RECORDER OF THE CAMERA"]
	if r.row.has("panel") and Rules.has(p.id, p.tier, "alarm"):
		var c: Variant = p.row.call
		out.alarm = [r.spot((r.row.panel as Array).slice(0, 3)), "ALARM WITH A SWITCH" if int(p.row.code) == 0 else ("ALARM, %d DIGITS, A SIREN" if bool(p.row.siren) else "SILENT ALARM, %d DIGITS, WATCHED LINE") % int(p.row.code)]
		if c == null:
			out.alarm[1] = "A BELL AND A SWITCH, NOBODY CALLS"
	out.safe = [safe_at(p), "%s%s" % [p.safe_row.name, "" if int(p.safe_row.dial) == 0 else ", %d NUMBERS" % int(p.safe_row.dial) + (", THEN %d MINUTES" % (int(p.safe_row.wait) / 60) if int(p.safe_row.wait) > 0 else "")]]
	if not r.back.is_empty():
		out.back = [holdup.doors.handle(r.rear) if holdup.doors != null else r.spot([r.back[0], float(r.back[3]) + 1.0, r.back[2]]), "BACK DOOR, %d PIN%s" % [int(p.row.pins), "S" if int(p.row.pins) > 1 else ""]]
		if wired(p):
			out.wires = [wires_at(p), "THE ALARM WIRES, OUT BACK"]
	out.till = [r.spot(r.row.register), "THE TILL. BANK RUN %s MORNING" % Clock.DAY_NAMES[int(Rules.bank(p.id, Clock.game_s) / 86400.0) % 7]]
	var g: Life = _guard(p)
	if g != null:
		out.guard = [g.at + Vector3.UP * 1.3, "A GUARD, ARMED"]
	var heavy: Life = counting.watches[p.i].l if counting != null and counting.watches.has(p.i) else null
	if heavy != null and Residents.heavy(heavy) and heavy.mode == M.OUT:
		out.heavy = [heavy.at + Vector3.UP * 1.3, "SOMEBODY MINDS THE MONEY ON THE TOP FLOOR"]
	return out


func _guard(p: Place) -> Life:
	for l: Life in residents.close.values():
		if Residents.guards(l) and not l.nook.is_empty() and int(l.nook[0]) == p.room.door and l.mode == M.OUT:
			return l
	return null


## Everybody's eyes, five times a second: what somebody looks at long enough, they know.
func _case() -> void:
	var far := float(Rules.table().case[0])
	var need := float(Rules.table().case[1])
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.health <= 0.0 or b.mode == Body.Mode.RIDE:
			continue
		var p := _place_near(b.at())
		if p == null:
			_looks.erase(peer)
			continue
		var seen: Dictionary = _looks.get_or_add(peer, {})
		if p.room.holds(b.at()) and not knows(peer, p, "hours"):
			learn(peer, p, "hours", _hours_text(p))
		var way := p.room.mouth(b.at())
		if not way.is_empty() and not knows(peer, p, "tunnel"):
			learn(peer, p, "tunnel", "THE BASEMENT LEADS TO %s" % _name_of(String(way.to)))
		if not knows(peer, p, "drain") and p.room.culvert(b.at()):
			learn(peer, p, "drain", "THE BASEMENT LEADS TO A DRAIN")
		var eye := b.at() + Vector3.UP * (1.6 if b.stance == Body.Stance.STAND else 1.0)
		var dir := b.aim_dir()
		if _seen_of != p or Clock.tick_count - _seen_at > 150:
			_seen_of = p
			_seen_at = Clock.tick_count
			_seen_list = sights(p)
		var list := _seen_list
		for w: String in list:
			if knows(peer, p, w):
				continue
			var to: Vector3 = (list[w][0] as Vector3) - eye
			var d := to.length()
			if d > far or d > 0.8 and to.normalized().dot(dir) < 0.975 or not minds.combat._wall(eye, eye + to * maxf(1.0 - 0.45 / maxf(d, 0.5), 0.0)).is_empty():
				seen.erase(w)
				continue
			seen[w] = float(seen.get(w, 0.0)) + 6.0 / 30.0
			if float(seen[w]) >= need:
				seen.erase(w)
				learn(peer, p, w, String(list[w][1]))


func _place_near(at: Vector3) -> Place:
	var best: Place = null
	var least := 14.0
	for i in holdup.active:
		var p := all[i]
		if p.room.holds(at):
			return p
		var d := p.room.off(at)
		if d < least:
			least = d
			best = p
	return best


func _name_of(id: String) -> String:
	for p in all:
		if p.id == id:
			return String(p.room.of.get("name", ""))
	return "THE HOUSE NEXT DOOR"


func _hours_text(p: Place) -> String:
	var h := hours(p, Clock.day() % 7)
	if not h.is_empty() and float(h[1]) - float(h[0]) >= 23.9:
		return "OPEN DAY AND NIGHT"
	return "CLOSED TODAY" if h.is_empty() else "OPEN %s TO %s" % [Pockets._hour(h[0]), Pockets._hour(h[1])]


## Opening up and locking up they type the code. Whoever stands close enough and looks sees their fingers.
func _opened(door: int, _on: bool) -> void:
	for p in all:
		if p.room.door != door or code(p) == "" or not p.room.row.has("panel"):
			continue
		var at := p.room.spot((p.room.row.panel as Array).slice(0, 3))
		for peer: int in players.bodies:
			var b: Body = players.bodies[peer]
			var eye := b.at() + Vector3.UP * 1.6
			var to := at - eye
			if to.length() < float(Rules.table().watch) * 4.0 and to.normalized().dot(b.aim_dir()) > 0.8 and minds.combat._wall(eye, eye + to * 0.93).is_empty():
				learn(peer, p, "code", "THE CODE IS %s" % code(p))


## Somebody who works there and is scared enough gives it away.
func _said(peer: int, l: Life, what: String) -> void:
	if what == "threaten" and inn != null and (l.gesture == Residents.HANDS or minds.busy.has(l)) and inn.maids.asked(peer, l):
		return
	if what == "threaten" and strong != null and not l.nook.is_empty() and int(l.nook[1]) >= Residents.DESKS and (l.gesture == Residents.HANDS or minds.busy.has(l)):
		for p in all:
			if p.room.door == int(l.nook[0]) and strong.asked(peer, l, p):
				return
	if what != "threaten" or l.nook.is_empty() or int(l.nook[1]) >= 0 or l.gesture != Residents.HANDS and not minds.busy.has(l):
		return
	for p in all:
		if p.room.door != int(l.nook[0]) or code(p) == "" or knows(peer, p, "code"):
			continue
		if float(l.one.traits.brave) > 0.85:
			minds.say(l, minds.talk.line(l.one.slot, "till_no"))
			return
		minds.say(l, minds.talk.line(l.one.slot, "code", {"code": " ".join(code(p).split(""))}))
		learn(peer, p, "code", "THE CODE IS %s" % code(p))


## pockets.gd: what the keys of somebody who works in a shop open, and whether their phone has the code in it.
func keys_of(slot: int) -> Dictionary:
	for p in all:
		if (residents.folk.staff.get(p.room.door, _none) as Array).has(slot):
			return {"leaves": [p.room.leaf, p.room.rear].filter(func(x: int) -> bool: return x >= 0), "place": p}
	return {}


# --------------------------------------------------------------------------------------------------------------- the network
func _word_of(p: Place) -> Array:
	return [p.i, p.safe, p.got, ceili(p.wait), ceili(p.stay), p.full, roundi(p.drill * 50.0) if p.drill >= 0.0 else -1, p.jam, ceili(p.fuse) if p.fuse >= 0.0 else -1, p.cut, p.gone.keys()]


func _say(p: Place) -> void:
	var now := _word_of(p)
	if now == p.said:
		return
	p.said = now
	changed.emit(p.i)
	for peer: int in players.bodies:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"vault", now, peer)


func _told(_from: int, x: Array) -> void:
	if Net.is_host() or int(x[0]) >= all.size():
		return
	var p := all[int(x[0])]
	p.safe = int(x[1]) as S
	p.got = int(x[2])
	p.wait = float(x[3])
	p.stay = float(x[4])
	p.full = bool(x[5])
	p.drill = float(x[6]) / 50.0 if int(x[6]) >= 0 else -1.0
	p.jam = bool(x[7])
	p.fuse = float(x[8])
	p.cut = bool(x[9])
	p.gone = {}
	for k: int in x[10]:
		p.gone[k] = true
	changed.emit(p.i)
