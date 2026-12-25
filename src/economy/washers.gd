extends Node
## Laundries that wash what one brings: a jacket with blood on it, or bills a dye pack has been at. Any machine that isn't
## doing somebody else's wash takes one load, runs for a while, and gives it back to whoever opens it first.
##
## And the other kind of washing: a laundry with somebody in the back (Cash.is_fence) takes marked bills, puts them through its
## books and pays them into an account, an eighth of it an hour, as long as nobody reads those books. docs/systems/cash.md
##
## Where the machines stand comes out of src/interiors/plan.gd (`row.drums`). store_security.gd asks here, as Body asks it.

const Holdup := preload("res://src/crime/holdup.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Burglary := preload("res://src/interiors/burglary.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Cash := preload("res://src/economy/cash.gd")
const Bank := preload("res://src/economy/bank.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/economy/washers.json"
const FIRST := 40                  # what near() says for machine 0. A laundry has no glass cases: cases.gd starts there too
const MOST := 60                   # as in plan.gd
const RED := "STAINED BILLS"
const HOUR := 3600.0
enum Load { BILLS, COAT }

signal noted(text: String)         # our own screen
signal rang(at: Vector3)           # every machine: that one is done

class Drum:
	var what := Load.BILLS
	var sum := 0                   # $ in red bills
	var coat: Array = []           # as in a wardrobe's `off`
	var t := 0.0                   # s left, below 0: done for that long
	var how := 0.0                 # how red its water is

static var _t: Dictionary = {}

var vault: Vault
var burglary: Burglary
var clothes: Clothes
var drums: Dictionary = {}         # shop's number * 64 + machine -> Drum
var _books: Array = []             # Game.state.stores.books: [{key, shop, name, left, part, next}, ...]
var _kept: Dictionary = {}         # Game.state.stores.drums


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func _ready() -> void:
	table()
	vault.washers = self
	burglary.washers = self
	Net.calls.on(&"drum", _told)
	Net.calls.on(&"drum_note", func(_from: int, x: String) -> void: noted.emit(x))
	if not Net.is_host() or Game.state == null:
		return
	_books = Game.state.stores.get_or_add("books", [])
	_kept = Game.state.stores.get_or_add("drums", {})
	for p in vault.all:
		var row: Dictionary = _kept.get(p.id, {})
		for k: String in row:
			if int(k) < of(p).size():
				var d := Drum.new()
				d.what = int(row[k].what) as Load
				d.sum = int(row[k].sum)
				d.coat = row[k].coat
				d.t = float(row[k].t)
				d.how = float(row[k].how)
				drums[p.i * 64 + int(k)] = d
	Net.player_ready.connect(func(peer: int) -> void:
		for n: int in drums:
			Net.calls.send(&"drum", _word_of(n), peer))
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"drum", &"drum_note"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


# ------------------------------------------------------------------------------------------------------------- the machines
static func of(p: Vault.Place) -> Array:
	return p.room.row.get("drums", []) if p.kind == "laundry" else []


## The middle of its door, world.
static func where(p: Vault.Place, k: int) -> Vector3:
	var d: Array = of(p)[k]
	return p.room.spot([d[0], d[1], d[2]])


## Somebody else's wash goes round in there: which ones changes every now and then, the same for everybody.
func busy(p: Vault.Place, k: int) -> bool:
	return vault.is_open(p) and float(absi(hash(["wash", p.id, k, int(Clock.game_s / (float(table().turn) * 60.0) + k * 0.37)])) % 1000) < float(table().busy) * 1000.0


static func _reds(swag: Array) -> int:
	var sum := 0
	for t: Array in swag:
		if String(t[0]) == RED:
			sum += int(t[1])
	return sum


## Is the jacket they have on one for the wash?
static func _dirty(id: int) -> bool:
	var w: PackedByteArray = Clothes.sets.get(id, PackedByteArray())
	if w.is_empty() or w[Clothes.Outfit.OUTER * 3] == 0:
		return false
	return maxf(maxf(Clothes.soil_of(id, Clothes.DIRT), Clothes.soil_of(id, Clothes.BLOOD)), Clothes.soil_of(id, Clothes.DYE)) > float(table().dirty)


## FIRST + a machine they could do something with, 0 = none.
func near(b: Body, p: Vault.Place) -> int:
	var list := of(p)
	if list.is_empty() or not p.room.holds(b.at()):
		return 0
	var best := 0
	var least := INF
	var brings := -1
	for k in mini(list.size(), MOST):
		var off := Holdup._off(where(p, k), b)
		if off > float(table().reach) or off >= least:
			continue
		if not drums.has(p.i * 64 + k):
			if busy(p, k):
				continue
			if brings < 0:
				brings = int(_reds(burglary.swag_of(b)) > 0 or _dirty(_id(b)))
			if brings == 0:
				continue
		least = off
		best = FIRST + k
	return best


func _id(b: Body) -> int:
	var peer: Variant = vault.players.bodies.find_key(b)
	return Players.id_of(int(peer)) if peer != null else 0


func word(b: Body, p: Vault.Place, k: int) -> String:
	var d: Drum = drums.get(p.i * 64 + k)
	if d == null:
		var red := _reds(burglary.swag_of(b))
		return "WASH $%d, $%d" % [mini(red, int(table().load)), int(table().cost)] if red > 0 else "WASH THE JACKET, $%d" % int(table().cost)
	if d.t > 0.0:
		return "%d SECONDS LEFT" % ceili(d.t)
	return "TAKE THE JACKET OUT" if d.what == Load.COAT else "TAKE THE BILLS OUT"


# --------------------------------------------------------------------------------------------------------------- host: in, out
func use(peer: int, b: Body, p: Vault.Place, k: int) -> void:
	if k < 0 or k >= of(p).size():
		return
	var n := p.i * 64 + k
	if drums.has(n):
		if (drums[n] as Drum).t <= 0.0:
			_out(peer, p, n)
		return
	var swag := burglary._swag(peer)
	var red := mini(_reds(swag), int(table().load))
	var id := Players.id_of(peer)
	if busy(p, k) or red == 0 and not _dirty(id):
		return
	if not Wallet.pay(peer, int(table().cost), &"wash"):
		note(peer, "NO CHANGE FOR THE MACHINE")
		return
	var d := Drum.new()
	d.t = float(table().run)
	if red > 0:
		d.sum = red
		d.how = 1.0
		_take_reds(swag, red)
		burglary._tell_swag(peer)
		if not (vault.is_open(p) and Cash.is_fence(p.room)):
			vault.minds.deed("dyed", id, b.at())       # whoever stands around sees what goes in there
	else:
		d.what = Load.COAT
		d.how = clampf(Clothes.soil_of(id, Clothes.BLOOD) + Clothes.soil_of(id, Clothes.DYE), 0.0, 1.0)
		d.coat = clothes.coat_off(peer)
	drums[n] = d
	_keep(p)
	_say(n)


static func _take_reds(swag: Array, sum: int) -> void:
	for i in range(swag.size() - 1, -1, -1):
		if String(swag[i][0]) == RED and sum > 0:
			var some := mini(int(swag[i][1]), sum)
			sum -= some
			if some == int(swag[i][1]):
				swag.remove_at(i)
			else:
				swag[i] = [RED, int(swag[i][1]) - some]


func _out(peer: int, p: Vault.Place, n: int) -> void:
	var d: Drum = drums[n]
	if d.what == Load.COAT:
		clothes.coat_back(peer, d.coat)
	else:
		var clean := roundi(d.sum * float(table().clean))
		var red := roundi(d.sum * float(table().red))
		if red > 0:
			burglary._swag(peer).append([RED, red])
			burglary._tell_swag(peer)
		Wallet.change(peer, clean, &"washed")
		note(peer, "$%d CAME CLEAN" % clean)
	drums.erase(n)
	_keep(p)
	_say(n)


func note(peer: int, text: String) -> void:
	Net.calls.send(&"drum_note", text, peer)


# --------------------------------------------------------------------------------------------------------- host: the other kind
## Does that place put bills through its books?
static func keeps_books(r: Rooms.Room) -> bool:
	return Cash.is_fence(r) and Cash.Plan.kind_of(String(r.of.use), String(r.of.get("name", ""))) == "laundry"


## They leave marked bills there. What will come of it, $.
func book(peer: int, r: Rooms.Room, sum: int, heat: int) -> int:
	var row: Dictionary = table().books
	var gives := roundi(sum * maxf(float(row.share) - float(row.heat) * heat, 0.3))
	var part := maxi(ceili(gives * float(row.part)), int(row.least))
	var x := {"key": Wallet.key_of(peer), "shop": r.id, "name": String(r.of.name).capitalize(), "left": gives, "part": part, "next": Clock.game_s + float(row.every) * HOUR}
	for b: Dictionary in _books:
		if b.key == x.key and b.shop == x.shop:
			b.left = int(b.left) + gives
			b.part = maxi(int(b.part), part)
			return gives
	_books.append(x)
	return gives


## What is still on its way to them.
func coming(peer: int) -> int:
	var sum := 0
	for b: Dictionary in _books:
		if b.key == Wallet.key_of(peer):
			sum += int(b.left)
	return sum


## Somebody has read their account: whatever a laundry still has of theirs stays where it is.
func frozen(peer: int) -> int:
	var sum := coming(peer)
	var key := Wallet.key_of(peer)
	for i in range(_books.size() - 1, -1, -1):
		if _books[i].key == key:
			_books.remove_at(i)
	if sum > 0:
		note(peer, "$%d AT THE LAUNDRY IS FROZEN" % sum)
	return sum


func _pay_out() -> void:
	for i in range(_books.size() - 1, -1, -1):
		var b: Dictionary = _books[i]
		if Clock.game_s < float(b.next):
			continue
		b.next = Clock.game_s + float(table().books.every) * HOUR
		var shop: Array = vault.all.filter(func(p: Vault.Place) -> bool: return p.id == String(b.shop))
		if not shop.is_empty() and not vault.is_open(shop[0]):
			continue                   # the till is shut
		var some := mini(int(b.part), int(b.left))
		b.left = int(b.left) - some
		Bank.book(String(b.key), some, String(b.name))
		if int(b.left) <= 0:
			_books.remove_at(i)
			for peer: int in vault.players.bodies:
				if Wallet.key_of(peer) == String(b.key):
					note(peer, "THE LAST OF IT IS CLEAN")


# ----------------------------------------------------------------------------------------------------------------- a tick
func _tick(dt: float) -> void:
	var t0 := Cost.begin()
	for n: int in drums.keys():
		var d: Drum = drums[n]
		var was := d.t
		d.t -= dt
		if was > 0.0 and d.t <= 0.0:
			d.t = 0.0
			_keep(vault.all[n / 64])
			_say(n)
		elif d.t < -float(table().wait) and vault.is_open(vault.all[n / 64]):
			drums.erase(n)             # whoever works there needed the machine
			_keep(vault.all[n / 64])
			_say(n)
	if Clock.tick_count % 60 == 7 and not _books.is_empty():
		_pay_out()
	Cost.end(&"washers", t0)


# ------------------------------------------------------------------------------------------------------- kept, and the network
func _keep(p: Vault.Place) -> void:
	var row := {}
	for k in of(p).size():
		var d: Drum = drums.get(p.i * 64 + k)
		if d != null:
			row[str(k)] = {"what": d.what, "sum": d.sum, "coat": d.coat, "t": d.t, "how": d.how}
	if row.is_empty():
		_kept.erase(p.id)
	else:
		_kept[p.id] = row


func _word_of(n: int) -> Array:
	var d: Drum = drums.get(n)
	return [n] if d == null else [n, d.what, d.sum, snappedf(d.t, 0.1), snappedf(d.how, 0.01)]


func _say(n: int) -> void:
	var d: Drum = drums.get(n)
	if d != null and d.t == 0.0:
		rang.emit(where(vault.all[n / 64], n % 64))
	for peer: int in vault.players.bodies:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"drum", _word_of(n), peer)


func _told(_from: int, x: Array) -> void:
	var n := int(x[0])
	if Net.is_host() or n / 64 >= vault.all.size():
		return
	if x.size() == 1:
		drums.erase(n)
		return
	var d := Drum.new()
	d.what = int(x[1]) as Load
	d.sum = int(x[2])
	d.t = float(x[3])
	d.how = float(x[4])
	drums[n] = d
	if d.t == 0.0 and n % 64 < of(vault.all[n / 64]).size():
		rang.emit(where(vault.all[n / 64], n % 64))


## A guest's own clock for them, for the seconds on the button.
func _process(delta: float) -> void:
	if not Net.is_host():
		for d: Drum in drums.values():
			if d.t > 0.0:
				d.t = maxf(d.t - delta, 0.01)
