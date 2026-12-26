extends Node
## The little safe in the manager's office, behind a picture: money that is in nobody's books, and sometimes the books that say
## so. Offices upstairs, in the basement or behind the back room of a shop have such a picture (`stash` among the loot of
## src/interiors/plan.gd, one a house), and most of them hide something.
##
##   the numbers: on a note in some desk of the house, out of the mouth of whoever works up there, or found by feel
##   or a drill, which half the block hears
##   whoever takes the other books gets a text from the manager, and money for a while
##
## What is in it follows from the address and how often it was filled again (`n`), so only what changed is sent. Body asks through
## store_security.gd, whose needle turns the dial. docs/systems/store_security.md

const Vault := preload("res://src/crime/store_security.gd")
const Rules := preload("res://src/crime/store_rules.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Residents := preload("res://src/pop/residents.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Bank := preload("res://src/economy/bank.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/crime/strongbox.json"
const KIND := "stash"              # what plan.gd calls the picture
const REACH := 1.2
const EVERY := 6
const DT := EVERY / 30.0
const DAY := 86400.0
const HOUR := 3600.0
const BOOKS := 1 << 8              # in Box.gone

signal moved(b: Box)               # every machine: the picture, or the door

class Box:
	var p: Vault.Place
	var n := 0                     # how often it was filled again
	var aside := false             # the picture
	var open := false
	var drilled := false
	var got := 0                   # numbers found by feel
	var gone := 0                  # bits: the things that are out of it, and BOOKS
	var paid := 0                  # $ that are
	var at := 0.0                  # game s of the first touch

static var _t: Dictionary = {}

var vault: Vault
var phone: Node = null             # src/phone/phone.gd
var boxes: Dictionary = {}         # number in vault.all -> Box, those somebody has touched
var count := {"opened": 0, "told": 0, "notes": 0, "hush": 0}
var _work: Dictionary = {}         # host: peer -> [Box, "turn" or "drill", s, where they stood]
var _state: Dictionary = {}        # Game.state.stores.strong: {at: {id: ...}, hush: [[key, slot, name, $, next, left, shop, asked], ...]}


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func setup(p_vault: Vault) -> void:
	table()
	vault = p_vault
	vault.strong = self


func _ready() -> void:
	Net.calls.on(&"strong", _told)
	if not Net.is_host() or Game.state == null:
		return
	_state = Game.state.stores.get_or_add("strong", {"at": {}, "hush": []})
	for p in vault.all:
		if _state.at.has(p.id):
			var x: Dictionary = _state.at[p.id]
			var b := _box(p)
			b.n = int(x.n)
			b.aside = bool(x.aside)
			b.open = bool(x.open)
			b.drilled = bool(x.drilled)
			b.got = int(x.got)
			b.gone = int(x.gone)
			b.paid = int(x.paid)
			b.at = float(x.at)
	Net.player_ready.connect(func(peer: int) -> void:
		for i: int in boxes:
			Net.calls.send(&"strong", _word_of(boxes[i]), peer))
	vault.players.left.connect(func(peer: int) -> void: _work.erase(peer))
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"strong")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


# ------------------------------------------------------------------------------------------------------------ what there is
static func _part(id: String, n: int, what: String) -> float:
	return float(absi(hash(["strong", id, n, what])) % 10000) / 10000.0


## Is there anything behind the picture of that shop?
static func real(id: String) -> bool:
	return _part(id, 0, "real") < float(table().real)


## {money, things: [[name, $], ...], books} of a full one. The same on every machine.
static func holds(id: String, kind: String, tier: int, n: int) -> Dictionary:
	var m: Array = table().money[clampi(tier, 0, 2)]
	var money := lerpf(float(m[0]), float(m[1]), pow(_part(id, n, "money"), 1.6)) * float((table().kind as Dictionary).get(kind, 1.0))
	var sum := 0.0
	for t: Array in table().things:
		sum += float(t[0])
	var things: Array = []
	for k in roundi(lerpf(float(table().many[0]) - 0.4, float(table().many[1]) + 0.4, _part(id, n, "many"))):
		var roll := _part(id, n, "thing%d" % k) * sum
		for t: Array in table().things:
			roll -= float(t[0])
			if roll < 0.0:
				things.append([String(t[1]), roundi(lerpf(float(t[2]), float(t[3]), _part(id, n, "worth%d" % k)) / 10.0) * 10])
				break
	return {"money": roundi(money / 10.0) * 10, "things": things, "books": _part(id, n, "books") < float(table().books)}


static func numbers(id: String, n: int) -> String:
	var out: Array = []
	for k in int(table().dial):
		out.append("%02d" % (1 + int(_part(id, n, "number%d" % k) * 98.0)))
	return " ".join(out)


func inside(p: Vault.Place) -> Dictionary:
	return holds(p.id, p.kind, p.tier, box(p).n if box(p) != null else 0)


## What is still in there: {money, things: [[name, $, bit], ...], books}.
func left(p: Vault.Place) -> Dictionary:
	var out := inside(p)
	var b := box(p)
	var things: Array = []
	for k in (out.things as Array).size():
		if b == null or b.gone & (1 << k) == 0:
			things.append([out.things[k][0], out.things[k][1], 1 << k])
	out.things = things
	if b != null:
		out.money = maxi(int(out.money) - b.paid, 0)
		out.books = bool(out.books) and b.gone & BOOKS == 0
	return out


func empty(p: Vault.Place) -> bool:
	var l := left(p)
	return int(l.money) == 0 and (l.things as Array).is_empty() and not bool(l.books)


## Its row in the loot of the room, [] = that house has no such picture.
static func spot(r: Rooms.Room) -> Array:
	for l: Array in r.row.get("loot", []):
		if l[3] == KIND:
			return l
	return []


func box(p: Vault.Place) -> Box:
	return boxes.get(p.i)


func _box(p: Vault.Place) -> Box:
	if not boxes.has(p.i):
		var b := Box.new()
		b.p = p
		b.at = Clock.game_s
		boxes[p.i] = b
	return boxes[p.i]


# --------------------------------------------------------------------------------------------------- by hand: Body asks here
## Is it in front of them, with something left to do?
func near(b: Body, p: Vault.Place) -> bool:
	var s := spot(p.room)
	if s.is_empty() or Holdup._off(p.room.spot(s), b) > REACH:
		return false
	var x := box(p)
	return x == null or not x.aside or real(p.id) and (not x.open or not empty(p))


func where(p: Vault.Place) -> Vector3:
	var s := spot(p.room)
	return p.room.spot(s) if not s.is_empty() else p.room.at


func word(p: Vault.Place) -> String:
	var x := box(p)
	if x == null or not x.aside:
		return "LOOK BEHIND THE PICTURE"
	if x.open:
		return "TAKE WHAT IS IN THERE"
	if (vault.notes.get(p.id, {}) as Dictionary).has("box"):
		return "DIAL THE NUMBERS"
	return "HOLD TO TURN THE DIAL: NUMBER %d OF %d" % [x.got + 1, int(table().dial)]


## The keys 1 and 2, from store_security.gd more().
func more(b: Body, p: Vault.Place) -> Array:
	var x := box(p)
	if x == null or not x.aside or x.open or not Vault._has_drill(b, vault.burglary.mine if vault.burglary != null else []):
		return []
	return [["drill", "DRILL IT OPEN"]]


func use(peer: int, b: Body, p: Vault.Place) -> void:
	if _work.has(peer) or not near(b, p):
		return
	var x := _box(p)
	if not x.aside:
		x.aside = true
		if not real(p.id):
			vault.note(peer, "JUST A PICTURE")
		_say(x)
	elif x.open:
		_empty(peer, b, x)
	elif vault.knows(peer, p, "box"):
		_work[peer] = [x, "turn", 0.0, b.at()]
	else:
		vault._begin(peer, p, "box", -1)


func ask(peer: int, b: Body, p: Vault.Place, what: String) -> void:
	var x := box(p)
	if what != "drill" or x == null or not x.aside or x.open or _work.has(peer) or not Vault._has_drill(b, vault.burglary._swag(peer) if vault.burglary != null else []):
		return
	_work[peer] = [x, "drill", 0.0, b.at()]
	vault.holdup.minds.deed("burglary", Players.id_of(peer), b.at())


## store_security.gd: the needle stopped. hit: on the green, close: next to it.
func turned(peer: int, p: Vault.Place, hit: bool, close: bool) -> void:
	var x := _box(p)
	if x.open:
		return
	if hit:
		x.got += 1
		if x.got >= int(table().dial):
			_open(peer, x)
			return
		vault.note(peer, "THAT'S ONE. %d TO GO" % (int(table().dial) - x.got))
	elif not close:
		x.got = maxi(x.got - int(table().slip), 0)
		vault.note(peer, "LOST IT" if x.got == 0 else "TOO FAR. BACK TO NUMBER %d" % (x.got + 1))
	_say(x)


func _open(peer: int, x: Box, drilled: bool = false) -> void:
	x.open = true
	x.drilled = drilled
	x.got = 0
	count.opened += 1
	if empty(x.p):
		vault.note(peer, "NOTHING IN THERE")
	_say(x)


func _empty(peer: int, b: Body, x: Box) -> void:
	var has := left(x.p)
	var got: Array = []
	var sum := mini(int(has.money), Wallet.room(peer))
	if sum > 0:
		Wallet.change(peer, sum, &"burglary")
		x.paid += sum
		got.append("$%d" % sum)
	for t: Array in has.things:
		if vault.burglary != null and vault.burglary._swag(peer).size() < vault.burglary._room_for(b):
			vault.burglary._swag(peer).append([t[0], t[1]])
			x.gone |= int(t[2])
			got.append(String(t[0]))
	if vault.burglary != null and got.size() > int(sum > 0):
		vault.burglary._tell_swag(peer)
	if bool(has.books):
		x.gone |= BOOKS
		_finds_books(peer, x)
	if got.is_empty() and not bool(has.books):
		vault.note(peer, "YOU CAN'T CARRY ANY MORE" if b.slung != 0 or b.holds != 0 else "POCKETS FULL. BRING A BAG")
		return
	if not got.is_empty():
		vault.note(peer, "BEHIND THE PICTURE: " + ", ".join(got))
	vault.holdup.minds.deed("burglary", Players.id_of(peer), b.at())
	if not bool(inside(x.p).books):    # whoever keeps such books doesn't call the police about them
		vault.leave(x.p, "box")
	_say(x)


# ------------------------------------------------------------------------------------------------------------ the numbers
## Which of the desks and cabinets of that house has the note in it, -1 = none.
static func paper(r: Rooms.Room, n: int) -> int:
	if spot(r).is_empty() or not real(r.id) or _part(r.id, n, "note") >= float(table().note):
		return -1
	var list: Array = r.row.loot
	var fits: Array = range(list.size()).filter(func(k: int) -> bool: return list[k][3] in ["desk", "files"])
	return fits[int(_part(r.id, n, "desk") * fits.size())] if not fits.is_empty() else -1


## burglary.gd: somebody has searched thing k of that room.
func searched(peer: int, p: Vault.Place, k: int) -> void:
	var n := box(p).n if box(p) != null else 0
	if k == paper(p.room, n) and _tell(peer, p):
		count.notes += 1


func _tell(peer: int, p: Vault.Place) -> bool:
	return vault.learn(peer, p, "box", "%s, BEHIND THE PICTURE" % numbers(p.id, box(p).n if box(p) != null else 0))


## store_security.gd: somebody who works there was threatened. Those at the desks know the numbers, unless they are braver than that.
func asked(peer: int, l: Residents.Life, p: Vault.Place) -> bool:
	if spot(p.room).is_empty() or not real(p.id) or vault.knows(peer, p, "box") or box(p) != null and box(p).open:
		return false
	var minds: Node = vault.holdup.minds
	if float(l.one.traits.brave) > 0.85:
		minds.say(l, minds.talk.line(l.one.slot, "till_no"))
		return true
	minds.say(l, minds.talk.line(l.one.slot, "box_numbers", {"numbers": numbers(p.id, box(p).n if box(p) != null else 0)}))
	count.told += 1
	_tell(peer, p)
	return true


# --------------------------------------------------------------------------------------------------------- the other books
func _finds_books(peer: int, x: Box) -> void:
	vault.note(peer, "THEIR OTHER BOOKS. SOMEBODY WILL MISS THOSE")
	var staff: Array = vault.residents.folk.staff.get(x.p.room.door, [])
	if staff.is_empty():
		return
	var l: Residents.Life = vault.residents.lives[int(staff[staff.size() - 1])]
	var h: Dictionary = table().hush
	var m: Array = table().money[clampi(x.p.tier, 0, 2)]
	var sum := roundi((float(m[0]) + float(m[1])) * 0.5 * float(h.share) / 10.0) * 10
	var after := lerpf(float(h.after[0]), float(h.after[1]), _part(x.p.id, x.n, "after")) * HOUR
	(_state.hush as Array).append([Wallet.key_of(peer), l.one.slot, l.one.name, sum, Clock.game_s + after, int(h.times), String(x.p.room.of.name), false])


## They write first, and then they pay, whether whoever has the books is here or not.
func _hush() -> void:
	var list: Array = _state.hush
	for i in range(list.size() - 1, -1, -1):
		var o: Array = list[i]
		if Clock.game_s < float(o[4]):
			continue
		var l: Residents.Life = vault.residents.lives[int(o[1])]
		if l.one.name != String(o[2]):
			list.remove_at(i)              # somebody else has the place now, and nothing to hide
			continue
		var peer := 0
		for q: int in vault.players.bodies:
			if Wallet.key_of(q) == String(o[0]):
				peer = q
		if not bool(o[7]):
			if peer == 0 or phone == null:
				continue                   # they wait until somebody reads it
			o[7] = true
			o[4] = Clock.game_s + 2.0 * HOUR
			_write(peer, l, "box_books", o)
			continue
		if peer != 0:
			Bank.change(peer, int(o[3]), "From %s" % o[2])
		else:
			Bank.book(String(o[0]), int(o[3]), "From %s" % o[2])
		count.hush += 1
		o[5] = int(o[5]) - 1
		o[4] = Clock.game_s + float(table().hush.days) * DAY
		if peer != 0 and phone != null:
			_write(peer, l, "box_pays" if int(o[5]) > 0 else "box_last", o)
		if int(o[5]) <= 0:
			list.remove_at(i)


func _write(peer: int, l: Residents.Life, what: String, o: Array) -> void:
	phone.apps.burnr.call(&"say_to", peer, "r:%d" % l.one.id, l.one.name, vault.holdup.minds.talk.line(l.one.slot, what, {"sum": "$%d" % int(o[3]), "shop": o[6]}))


# ----------------------------------------------------------------------------------------------------------------- a tick
func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 4:
		return
	var t0 := Cost.begin()
	for peer: int in _work.keys():
		_go_on(peer)
	if Clock.tick_count % 90 == 4:
		_hush()
		for i: int in boxes.keys():
			var x: Box = boxes[i]
			if Clock.game_s - x.at > float(table().mend) * DAY and vault.is_open(x.p):
				_mend(x)
	Cost.end(&"strongbox", t0)


func _go_on(peer: int) -> void:
	var w: Array = _work[peer]
	var x: Box = w[0]
	var b: Body = vault.players.bodies.get(peer)
	if b == null or b.health <= 0.0 or b.stun > 0.0 or b.mode != Body.Mode.GROUND or b.at().distance_to(w[3]) > 0.7 or x.open:
		_stop(peer)
		return
	w[2] = float(w[2]) + DT
	var need := float(table()[w[1]])
	if w[1] == "drill":
		vault._loud(x.p, float(table().loud) * DT)
	if float(w[2]) < need:
		Net.calls.send(&"vault_me", ["DRILLING" if w[1] == "drill" else "DIALING", float(w[2]) / need], peer)
		return
	_stop(peer)
	_open(peer, x, w[1] == "drill")


func _stop(peer: int) -> void:
	_work.erase(peer)
	Net.calls.send(&"vault_me", ["", 0.0], peer)


## Hung back, filled again, and other numbers: whatever anybody knew of it is worth nothing now.
func _mend(x: Box) -> void:
	var again := x.open or x.gone != 0 or x.paid > 0
	x.n += int(again)
	x.aside = false
	x.open = false
	x.drilled = false
	x.got = 0
	x.gone = 0
	x.paid = 0
	x.at = Clock.game_s
	if again:
		vault.forget(x.p, "box")
	_say(x)
	if x.n == 0:
		boxes.erase(x.p.i)
		_state.at.erase(x.p.id)


# ------------------------------------------------------------------------------------------------------- kept, and the network
func _word_of(x: Box) -> Array:
	return [x.p.i, x.n, x.aside, x.open, x.drilled, x.got, x.gone, x.paid]


func _say(x: Box) -> void:
	_state.at[x.p.id] = {"n": x.n, "aside": x.aside, "open": x.open, "drilled": x.drilled, "got": x.got, "gone": x.gone, "paid": x.paid, "at": x.at}
	for peer: int in vault.players.bodies:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"strong", _word_of(x), peer)
	moved.emit(x)


func _told(_from: int, w: Array) -> void:
	if Net.is_host() or int(w[0]) >= vault.all.size():
		return
	var x := _box(vault.all[int(w[0])])
	x.n = int(w[1])
	x.aside = bool(w[2])
	x.open = bool(w[3])
	x.drilled = bool(w[4])
	x.got = int(w[5])
	x.gone = int(w[6])
	x.paid = int(w[7])
	moved.emit(x)
