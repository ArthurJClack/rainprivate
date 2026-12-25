extends Node
## The jail one can walk into: a row of cells with whoever the police brought in (lifecycle.gd `locked`), and some who are in for
## forty parking tickets. Through the bars one talks to them; whoever one talked to last is the one the desk offers to let out, for
## bail. They don't forget that, and the honest ones pay it back. Numbers: data/pop/jail.json. docs/systems/lifecycle.md
##
## It is also where players come out after an arrest: the police take what guns they had on them, and the desk has them for some
## days, unless the case was so bad that they are evidence.
##
## Or one takes the keys: they hang behind the desk, for whoever got the clerk's hands up or away from there. With them any cell
## opens. Whoever comes out runs, the police look for the two of them, and those nobody could bail pay for it. Residents who like a
## player and get locked up write to them.
##
## The host decides. A player's machine knows what the desk would do for them (`me`).

const Residents := preload("res://src/pop/residents.gd")
const Lifecycle := preload("res://src/pop/lifecycle.gd")
const Minds := preload("res://src/pop/minds.gd")
const Senses := preload("res://src/pop/senses.gd")
const Days := preload("res://src/pop/days.gd")
const Police := preload("res://src/police/police.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Players := preload("res://src/actors/players.gd")
const Memory := preload("res://src/pop/memory.gd")
const Body := preload("res://src/actors/body.gd")
const Arms := preload("res://src/combat/arms.gd")
const Guns := preload("res://src/combat/guns.gd")
const Bank := preload("res://src/economy/bank.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Life := Residents.Life
const M := Residents.M
const TABLE := "res://data/pop/jail.json"
const KIND := "jail"
const EVERY := 10                  # ticks

signal noted(text: String)         # our own screen
signal opened(k: int)              # any machine: the door of that cell

static var _t: Dictionary = {}
static var _prices: Dictionary = {}

var residents: Residents
var lifecycle: Lifecycle
var minds: Minds
var police: Police
var players: Players
var vault: Vault
var phone: Node = null
var place: Vault.Place = null      # null: this map has none
var cells: Dictionary = {}         # Life -> which cell, those who are to be seen
var me: Dictionary = {}            # our own: {name, bail, things, hook, keys, full}
var count := {"bailed": 0, "back": 0, "known": 0, "repaid": 0, "out": 0, "wrote": 0}      # for tests
var _save: Dictionary = {}         # in: slot -> what for; things: key -> {guns, cost, until}; owed: [[key, slot, name, $, when], ...]
var _pick: Dictionary = {}         # peer -> the Life they talked to last
var _seen: Dictionary = {}         # peer -> s somebody at the desk has been looking at them
var _said: Dictionary = {}         # peer -> what they were told last
var _keys := 0                      # peer who has them, 0 = they are where they belong
var _runs: Dictionary = {}         # Life -> what they were in for: out of their cell, not on their way yet
var _alarm := -1.0                 # s until somebody has raised it
var _dice: RandomNumberGenerator


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		_prices = JSON.parse_string(FileAccess.get_file_as_string("res://data/gun_store.json")).guns
	return _t


func _ready() -> void:
	table()
	vault.jail = self
	for p in vault.all:
		if p.kind == KIND and p.room.door >= 0 and place == null:
			place = p
	Net.calls.on(&"jail_note", func(_from: int, x: String) -> void: noted.emit(x))
	Net.calls.on(&"jail_door", func(_from: int, x: int) -> void: opened.emit(x))
	Net.calls.on(&"jail", func(_from: int, x: Dictionary) -> void: me = x)
	if not Net.is_host() or Game.state == null:
		return
	_save = Game.state.people.get_or_add("jail", {})
	for k: String in ["in", "things"]:
		_save.get_or_add(k, {})
	_save.get_or_add("owed", [])
	_save.get_or_add("wrote", {})
	_dice = Game.state.rng.stream("jail")
	lifecycle.locked.connect(func(l: Life, what: String) -> void: _save.in[l.one.slot] = what)
	residents.returned.connect(func(l: Life, _why: String) -> void: _forget(l))
	minds.said_to.connect(_said_to)
	police.searched.connect(_searched)
	police.freed.connect(_freed)
	Net.player_ready.connect(_welcome)
	Net.player_left.connect(_left)
	Clock.tick.connect(_tick)
	if not bool(Net.info.get("dedicated", false)):
		_tell(Net.my_peer())


func _exit_tree() -> void:
	vault.jail = null
	for n: StringName in [&"jail", &"jail_note", &"jail_door"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
		Net.player_ready.disconnect(_welcome)
		Net.player_left.disconnect(_left)


func note(peer: int, text: String) -> void:
	Net.calls.send(&"jail_note", text, peer)


# ---------------------------------------------------------------------------------------------------------------- who sits there
func _forget(l: Life) -> void:
	_save.in.erase(l.one.slot)
	_save.wrote.erase(l.one.slot)
	_out_of(l)


func _out_of(l: Life) -> void:
	if cells.erase(l):
		minds.busy.erase(l)
	for peer: int in _pick.keys():
		if _pick[peer] == l:
			_pick.erase(peer)
			_tell(peer)


func _what_for() -> String:
	var all := 0
	for k: String in table()["for"]:
		all += int(table()["for"][k])
	var x := _dice.randi() % all
	for k: String in table()["for"]:
		x -= int(table()["for"][k])
		if x < 0:
			return k
	return "petty"


func _fill() -> void:
	var door := place.room.door
	var size: int = (place.room.row.get("beds", []) as Array).size()
	if size == 0 or not residents.rooms.has(door):
		return
	var here: int = (_save.in as Dictionary).size()
	var tries := 0
	while here < mini(int(table().held), size) and tries < 200:      # nobody was here to see them come
		tries += 1
		var l := residents.anybody(_dice)
		if l.mode != M.IN or l.post >= 0 or l.away != "" or l.plan.is_empty() or l.plan[l.k].act != Days.Act.HOME or l.one.home == door or residents._away(l.at) < Residents.UNSEEN:
			continue
		residents.send_away(l, "jail", (Clock.day() + _dice.randi_range(int(table().stay[0]), int(table().stay[1]))) * Days.DAY + (9.0 + 3.0 * _dice.randf()) * Days.H)
		_save.in[l.one.slot] = _what_for()
		here += 1
	var free := range(size)
	for l: Life in cells:
		free.erase(int(cells[l]))
	for slot: int in _save.in.keys():
		var l := residents.lives[slot]
		if l.away != "jail":
			_save.in.erase(slot)
			continue
		if free.is_empty() or cells.has(l) or l.mode != M.GONE or Clock.game_s >= l.back:
			continue
		var k: int = free[absi(hash(slot)) % free.size()]
		residents.lay(l, door, k, not Residents.sleeps(l) and absi(hash([slot, Clock.day()])) % 100 >= int(float(table().lies) * 100.0))
		if l.mode == M.OUT:
			free.erase(k)
			cells[l] = k
			minds.busy[l] = true


# ----------------------------------------------------------------------------------------------------------------------- a tick
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 7:
		return
	var t0 := Cost.begin()
	for l: Life in cells.keys():
		if l.away == "" or l.mode != M.OUT:        # out again, or nobody is near any more
			_out_of(l)
	if place != null and place.room.ready and residents.rooms.has(place.room.door):
		if Clock.tick_count % (EVERY * 6) == 7:
			_fill()
		_look(EVERY * Clock.DT)
		for peer: int in players.bodies:
			if place.room.holds((players.bodies[peer] as Body).at()):
				_tell(peer)
	_run(EVERY * Clock.DT)
	if Clock.tick_count % (EVERY * 18) == 7:
		_repay()
	if Clock.tick_count % (EVERY * 30) == 17:
		_write()
	Cost.end(&"jail", t0)


## Walking into a jail with one's face on the wall.
func _look(dt: float) -> void:
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.health <= 0.0 or not place.room.holds(b.at()) or int(police.heat_of(peer)) == 0:
			_seen.erase(peer)
			continue
		var who := _clerk()
		if who == null:
			continue
		var how := minds.sees(who, b, true)
		if how < 0.1 or not Senses.made_out(Minds.worn(Players.id_of(peer)), how).has("face"):
			continue
		var was := float(_seen.get(peer, 0.0))
		_seen[peer] = was + dt
		if was < float(table().known) and was + dt >= float(table().known):
			count.known += 1
			minds.say(who, minds.talk.line(who.one.slot, "jail_known"))
			police.alarm("visitor", b.at())


func _clerk() -> Life:
	return vault.holdup.stores[place.i].clerk


# ------------------------------------------------------------------------------------------------------------------ breaking out
func _run(dt: float) -> void:
	if _keys != 0:
		var b: Body = players.bodies.get(_keys)
		if b == null or b.health <= 0.0 or b.at().distance_to(place.room.at) > float(table().out.far):
			_hang()
	if _alarm > 0.0:
		_alarm -= dt
		if _alarm <= 0.0:
			police.alarm("breakout", place.room.at)
	for l: Life in _runs.keys():
		if l.away != "" and l.mode != M.BODY:
			continue
		if l.mode == M.WALK:
			var o := Lifecycle.Offence.new()
			o.l = l
			o.at = Clock.game_s
			o.what = "swing" if _runs[l] == "petty" else String(_runs[l])
			lifecycle.offences[l] = o
			l.fright = place.room.spot([float(place.room.of.door), float(place.room.row.back_at)])
			l.scared = 1.0                 # no time to cower
			residents._flee(l)
		elif l.mode == M.OUT:
			continue
		_runs.erase(l)


func _hang() -> void:
	var peer := _keys
	_keys = 0
	if players.bodies.has(peer):
		_tell(peer)


## With them in hand: the cell in front of us, -1 = none with anybody in it.
func _cell(b: Body) -> int:
	var x := _of(b)
	if not x.has("keys") or not place.room.holds(b.at()):
		return -1
	var beds: Array = place.room.row.get("beds", [])
	var best := -1
	var least := float(table().out.reach)
	for k: int in x.full:
		var d := Holdup._off(place.room.spot(beds[k].up), b) if k < beds.size() else INF
		if d < least:
			least = d
			best = k
	return best


func _open(peer: int, b: Body, k: int) -> void:
	var l: Life = cells.find_key(k)
	if l == null:
		return
	var why := String(_save.in.get(l.one.slot, "petty"))
	count.out += 1
	minds.deed("breakout", Players.id_of(peer), b.at())
	if _alarm <= 0.0:
		_alarm = float(table().out.alarm[0 if _clerk() != null else 1])
	minds.deed_seen("bailed", l, peer, 1.0)
	minds.say(l, minds.talk.line(l.one.slot, "cell_out"))
	var sum := reward(why)
	if bail(why) == 0 or float(l.one.traits.honest) > float(table().owes):
		_save.owed.append([Wallet.key_of(peer), l.one.slot, l.one.name, sum, Clock.game_s + _between(table().after) * Days.H, "out"])
	_runs[l] = why
	_step_out(l)


## What somebody pays who got out like that.
static func reward(what: String) -> int:
	return int(table().out.pays.get(what, 0))


## Those who like somebody and have nobody else.
func _write() -> void:
	for slot: int in _save.in:
		var l := residents.lives[slot]
		if _save.wrote.has(slot) or l.away != "jail" or cells.has(l):
			continue
		var why := String(_save.in[slot])
		for peer: int in players.bodies:
			if minds.memory.opinion(slot, Minds.who(Players.id_of(peer)), Clock.game_s) < float(table().writes):
				continue
			_save.wrote[slot] = true
			count.wrote += 1
			var text := minds.talk.line(slot, "cell_letter" if bail(why) > 0 else "cell_letter_long")
			phone.apps.burnr.call(&"say_to", peer, "r:%d" % l.one.id, l.one.name, text % (bail(why) if bail(why) > 0 else reward(why)))
			break


# --------------------------------------------------------------------------------------------------------------- through the bars
static func bail(what: String) -> int:
	return int(table().bail.get(what, 0))


func _said_to(peer: int, l: Life, what: String) -> void:
	if not cells.has(l):
		return
	var why := String(_save.in.get(l.one.slot, "petty"))
	var sum := bail(why)
	if what in ["threaten", "insult", "provoke"]:
		minds.say(l, minds.talk.line(l.one.slot, "cell_threat"))
		return
	# First what happened, then what it would take.
	if _pick.get(peer) == l:
		minds.say(l, minds.talk.line(l.one.slot, "cell_bail" if sum > 0 else "cell_deal") % (sum if sum > 0 else reward(why)))
	else:
		minds.say(l, minds.talk.line(l.one.slot, "cell_" + why))
	_pick[peer] = l
	_tell(peer)


# -------------------------------------------------------------------------------------------------------------------- the desk
func near(b: Body, p: Vault.Place) -> bool:
	if p != place or b.health <= 0.0 or not p.room.row.has("register"):
		return false
	var x := _of(b)
	if x.is_empty():
		return false
	if _cell(b) >= 0:
		return true
	if not (x.has("hook") or x.has("things") or x.has("bail")) or Holdup._off(p.room.spot(p.room.row.register), b) >= float(table().reach):
		return false
	return x.has("hook") or vault.staffed(p)


## What the desk would do for them.
func _of(b: Body) -> Dictionary:
	if b == players.mine():
		return me
	var peer: Variant = players.bodies.find_key(b)
	return _offer(int(peer)) if peer != null and Net.is_host() else {}


func _offer(peer: int) -> Dictionary:
	var out := {}
	if _keys == peer:
		out.keys = true
		out.full = cells.values()
		out.full.sort()
	elif _keys == 0 and _free_hook():
		out.hook = true
	var t: Dictionary = _save.things.get(Wallet.key_of(peer), {})
	if not t.is_empty() and float(t.until) > Clock.game_s:
		out.things = int(t.cost)
	var l: Life = _pick.get(peer)
	if l != null and cells.has(l):
		var sum := bail(String(_save.in.get(l.one.slot, "petty")))
		if sum > 0:
			out.name = l.one.name.get_slice(" ", 0)
			out.bail = sum
	return out


## Nobody there to say no.
func _free_hook() -> bool:
	if place == null or cells.is_empty():
		return false
	var s := vault.holdup.stores[place.i]
	return s.clerk == null or not s.phase in [Holdup.P.QUIET, Holdup.P.REFUSE]


## The keys before the till.
func hooks(b: Body, p: Vault.Place) -> bool:
	return p == place and _of(b).has("hook")


## Where the hand goes: for the screen.
func where(b: Body) -> Vector3:
	var k := _cell(b)
	return place.room.spot(place.room.row.beds[k].up) + Vector3.UP * 1.1 if k >= 0 else place.room.spot(place.room.row.register)


func word(b: Body) -> String:
	var x := _of(b)
	if _cell(b) >= 0:
		return "OPEN THE CELL"
	if x.has("hook"):
		return "TAKE THE KEYS TO THE CELLS"
	return "GET YOUR THINGS BACK, $%d" % int(x.things) if x.has("things") else "BAIL %s, $%d" % [String(x.get("name", "")).to_upper(), int(x.get("bail", 0))]


## Host.
func use(peer: int, b: Body, p: Vault.Place) -> void:
	if not near(b, p):
		return
	var x := _offer(peer)
	var k := _cell(b)
	if k >= 0:
		_open(peer, b, k)
		_tell(peer)
		return
	if x.has("hook"):
		_keys = peer
		minds.deed("tampering", Players.id_of(peer), b.at())
		note(peer, "KEYS TO THE CELLS")
		_tell(peer)
		return
	var sum := int(x.get("things", x.get("bail", 0)))
	if Wallet.has(peer) >= sum:
		Wallet.pay(peer, sum, &"jail")
	elif not Bank.pay(peer, sum, "Halloway City Jail"):
		note(peer, "THAT COSTS $%d" % sum)
		return
	if x.has("things"):
		_give_back(peer, b)
	else:
		_let_go(peer, sum)
	_tell(peer)


func _clerk_says(what: String) -> void:
	var l := _clerk()
	if l != null:
		minds.say(l, minds.talk.line(l.one.slot, what))


func _let_go(peer: int, sum: int) -> void:
	var l: Life = _pick[peer]
	count.bailed += 1
	_clerk_says("jail_bail")
	note(peer, "%s IS OUT, $%d" % [l.one.name.to_upper(), sum])
	minds.deed_seen("bailed", l, peer, 1.0)
	minds.say(l, minds.talk.line(l.one.slot, "cell_free"))
	if float(l.one.traits.honest) > float(table().owes):
		_save.owed.append([Wallet.key_of(peer), l.one.slot, l.one.name, roundi(sum * _between(table().back) / 5.0) * 5, Clock.game_s + _between(table().after) * Days.H, "bail"])
	_step_out(l)


## The door is open: in front of it, and from there on their own.
func _step_out(l: Life) -> void:
	Net.calls.send(&"jail_door", int(cells[l]))
	var cell: Dictionary = place.room.row.beds[int(cells[l])]
	var out := Basis(Vector3.UP, place.room.yaw_of(cell)) * Vector3(0, 0, -1.0)
	l.at = Vector3(l.at.x, place.room.at.y, l.at.z) + out * (1.0 if l.pose == 0 else 1.9)
	l.pose = 0
	l.back = Clock.game_s
	_out_of(l)


func _between(x: Array) -> float:
	return _dice.randf_range(float(x[0]), float(x[1]))


## The honest ones.
func _repay() -> void:
	for i in range((_save.owed as Array).size() - 1, -1, -1):
		var o: Array = _save.owed[i]
		if Clock.game_s < float(o[4]):
			continue
		_save.owed.remove_at(i)
		if residents.lives[int(o[1])].one.name != String(o[2]):
			continue                   # they didn't live to
		count.repaid += 1
		var peer := 0
		for q: int in players.bodies:
			if Wallet.key_of(q) == String(o[0]):
				peer = q
		if peer == 0:
			Bank.book(String(o[0]), int(o[3]), "From %s" % o[2])
		else:
			Bank.change(peer, int(o[3]), "From %s" % o[2])
			phone.apps.burnr.call(&"say_to", peer, "r:%d" % residents.lives[int(o[1])].one.id, String(o[2]), ("That's $%d for the bail. I said I was good for it." if o.size() < 6 or o[5] == "bail" else "$%d, like I said. We never met.") % int(o[3]))


# ------------------------------------------------------------------------------------------------------------- what they had on them
func _searched(id: int, guns: Array, level: int) -> void:
	var peer := Players.peer_of(id)
	if peer <= 0 or place == null:
		return
	if _keys == peer:
		_hang()
	var key := Wallet.key_of(peer)
	_save.things.erase(key)
	if guns.is_empty() or level >= int(table().things.level):
		return
	var cost := float(table().things.base)
	for g: Dictionary in guns:
		cost += float(_prices.get(String(g.gun), table().things.gun)) * float(table().things.share)
	_save.things[key] = {"guns": guns, "cost": roundi(cost / 5.0) * 5, "until": Clock.game_s + float(table().things.keeps) * Days.DAY}


func _freed(id: int) -> void:
	var peer := Players.peer_of(id)
	if peer > 0:
		_tell(peer)
		if _offer(peer).has("things"):
			note(peer, "YOUR THINGS ARE AT THE DESK")


## What there is no room for stays there.
func _give_back(peer: int, b: Body) -> void:
	var t: Dictionary = _save.things[Wallet.key_of(peer)]
	var rest: Array = []
	for g: Dictionary in t.guns:
		var slots: Array = Arms.FIT.get(String(Guns.row(String(g.gun)).slot), [])
		var free: Array = slots.filter(func(s: int) -> bool: return (b.arms.carried[s] as Dictionary).is_empty())
		if free.is_empty():
			rest.append(g)
		else:
			b.arms.carried[int(free[0])] = g.duplicate(true)
	if rest.is_empty():
		_save.things.erase(Wallet.key_of(peer))
	else:
		t.guns = rest
		t.cost = 0
	count.back += 1
	_clerk_says("jail_things")
	note(peer, "YOUR THINGS ARE BACK, $%d" % int(t.cost) if rest.is_empty() else "NO ROOM FOR ALL OF IT")


# ------------------------------------------------------------------------------------------------------------------- the network
func _welcome(peer: int) -> void:
	_said.erase(peer)
	_tell(peer)


func _left(peer: int) -> void:
	if _keys == peer:
		_keys = 0
	_pick.erase(peer)
	_seen.erase(peer)
	_said.erase(peer)


func _tell(peer: int) -> void:
	if peer != Net.my_peer() and not Net.is_ready(peer):
		return
	var x := _offer(peer)
	if _said.get(peer) != x:
		_said[peer] = x
		Net.calls.send(&"jail", x, peer)
