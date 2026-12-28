extends Node
## Who wears what, and what the day does to it. The host keeps every player's clothes, closet and six saved outfits with
## the world, and says what somebody has on when it changes (a set, 36 bytes). Residents dress themselves: which kit and
## for what weather is one byte each. How wet, dirty, bloody and torn people are goes out once a second.
##
##   rain -> wet -> cold -> breath comes back slower. A dry layer, a roof and time help.
##   O takes the outer layer off and puts it on again. In front of the wardrobe, at one's own car's trunk and in a clothes
##   shop it opens src/ui/wardrobe.gd instead.
##   A long gun on the back shows unless what is worn hides it.
##
## Everyone who has to know what a person looks like asks says() or look() here. docs/systems/clothing.md

const Outfit := preload("res://src/clothing/outfit.gd")
const Masks := preload("res://src/clothing/masks.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Residents := preload("res://src/pop/residents.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Safehouse := preload("res://src/home/safehouse.gd")
const Interiors := preload("res://src/interiors/interiors.gd")
const Combat := preload("res://src/combat/combat.gd")
const Weather := preload("res://src/world/weather.gd")
const Theft := preload("res://src/vehicles/security/theft.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Guns := preload("res://src/combat/guns.gd")
const Arms := preload("res://src/combat/arms.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cost := preload("res://src/core/cost.gd")
const Trades := preload("res://src/core/trades.gd")
const KITS := ["street", "dock", "smart", "counter", "old", "student", "broke", "guard", "scrubs", "doctor", "jailer", "maid"]      # the byte of a resident: only append
const SOAK := 55.0                 # s of a downpour until somebody in a t-shirt is wet through
const DRIES := 150.0               # s under a roof, three times that outside
const CHILL := 45.0                # s until the cold is felt, and until it is gone
const WALL := 1.6                  # m to the wardrobe
const TRUNK := 1.7
const SHOWS := 0.35                # that much blood is seen
const REST := 6                    # ticks between two changes

enum Place { NONE, HOME, TRUNK, SHOP }
enum { WET, DIRT, BLOOD, TORN, DYE }

signal changed(id: int)            # somebody looks different
signal refitted(id: int, before: PackedByteArray)      # host: a player wears something else
signal noted(text: String)         # for our own player

static var sets: Dictionary = {}   # person id -> what they have on (Outfit), players
static var kits: Dictionary = {}   # resident id -> kit | cold << 4 | wet << 6 | Gen.bits_of() << 8
static var soiled: Dictionary = {} # person id -> PackedFloat32Array [wet, dirt, blood, torn, dye], 0 .. 1; who is clean isn't in it
static var _looks: Dictionary = {} # person id -> [set, look]

var players: Players
var combat: Combat
var weather: Weather = null
var residents: Residents = null
var interiors: Interiors = null
var den: Rooms.Room = null
var theft: Theft = null
var mine := {"closet": [], "saved": [], "off": []}      # our own, on every machine
var chill: Dictionary = {}         # host: peer -> 0 .. 1
var _all: Dictionary = {}          # host: Game.state.people.wardrobe, character -> {wear, closet, saved, off, soil}
var _said: Dictionary = {}         # host: id -> bytes last sent of `soiled`
var _last: Dictionary = {}         # host: peer -> tick of their last change
var _round := 0


func _init() -> void:
	Outfit.prepare()
	sets = {}
	kits = {}
	soiled = {}
	_looks = {}
	Masks.wear = wear


func setup(p_players: Players, p_combat: Combat, p_den: Rooms.Room) -> void:
	players = p_players
	combat = p_combat
	den = p_den


func _ready() -> void:
	Net.calls.on(&"dress", _asked, true)
	Net.calls.on(&"worn", func(_from: int, x: Array) -> void: _wear(int(x[0]), x[1]))
	Net.calls.on(&"kits", func(_from: int, x: PackedInt64Array) -> void:
		for i in range(0, x.size(), 2):
			_kit(x[i], x[i + 1]))
	Net.calls.on(&"soil", func(_from: int, x: Array) -> void: _soil(int(x[0]), x[1], float(x[2])))
	Net.calls.on(&"closet", func(_from: int, x: Dictionary) -> void:
		mine = x
		changed.emit(Players.id_of(Net.my_peer())))
	Net.calls.on(&"dress_note", func(_from: int, x: String) -> void: noted.emit(x))
	Clock.tick.connect(_tick)
	if Net.is_host():
		_all = Game.state.people.get_or_add("wardrobe", {})
		players.entered.connect(_enter)
		players.left.connect(_left)
		for peer: int in players.bodies:
			_enter(peer)
		Net.player_ready.connect(_welcome)
		combat.hit.connect(_hurt)
		combat.armor = stops
		combat.helmet = _crash
		if residents != null:
			_dress_them()
			residents.settled.connect(func(l: Residents.Life) -> void:
				if _hangs_up(l):
					_dress_one(l, 0))
			residents.steps_out.connect(func(l: Residents.Life) -> void: _dress_one(l, _asks()))


func _exit_tree() -> void:
	Clock.tick.disconnect(_tick)
	for n: StringName in [&"dress", &"worn", &"kits", &"soil", &"closet", &"dress_note"]:
		Net.calls.off(n)
	sets = {}
	kits = {}
	soiled = {}
	_looks = {}


# ------------------------------------------------------------------------------------------------------ asked from anywhere
## What that person has on, or an empty array when nobody was told: then it is what their number says (Outfit.of).
static func wear(id: int) -> PackedByteArray:
	if sets.has(id):
		return sets[id]
	if kits.has(id):
		var k := int(kits[id])
		return Outfit.dressed(Outfit.number_of(id), KITS[k & 15], k >> 4 & 3, k >> 6 & 1 == 1)
	return PackedByteArray()


## Outfit.look() of them.
static func look(id: int) -> Dictionary:
	if not sets.has(id) and not kits.has(id):
		return Outfit.of(Outfit.number_of(id))
	if not _looks.has(id):
		if _looks.size() > 600:
			_looks.clear()
		_looks[id] = Outfit.look(Outfit.number_of(id), wear(id))
	return _looks[id]


## What can be told by looking at them. The caller may change it.
static func says(id: int) -> Dictionary:
	var out: Dictionary = (look(id).says as Dictionary).duplicate()
	if soil_of(id, BLOOD) >= SHOWS:
		out.blood = "blood on it"
	if soil_of(id, DYE) >= SHOWS:
		out.dye = "red dye all over"
	Masks.hide(id, out)
	return out


static func soil_of(id: int, what: int) -> float:
	return (soiled[id] as PackedFloat32Array)[what] if soiled.has(id) else 0.0


## The long gun somebody carries on the back for all to see, "" = none, or their coat covers it.
static func on_back(b: Body, id: int) -> String:
	var all := all_on_back(b, id)
	return all[0] if not all.is_empty() else ""


## Both, the longer one first.
static func all_on_back(b: Body, id: int) -> Array[String]:
	var out: Array[String] = []
	for slot: int in [Arms.Slot.LONG_A, Arms.Slot.LONG_B]:
		var g := String((b.arms.carried[slot] as Dictionary).get("gun", ""))
		if g != "" and slot != b.arms.cur and float(Guns.row(g).get("cm", 90.0)) > _hides(id):
			out.append(g)
	if out.size() == 2 and float(Guns.row(out[1]).get("cm", 90.0)) > float(Guns.row(out[0]).get("cm", 90.0)):
		out.reverse()
	return out


static func _hides(id: int) -> float:
	var w := wear(id)
	return Outfit.hides(w if not w.is_empty() else Outfit.dressed(Outfit.number_of(id)))


## Does a pistol at the belt show under what they wear?
static func on_hip(b: Body, id: int) -> bool:
	for slot: int in [Arms.Slot.HAND_A, Arms.Slot.HAND_B]:
		var g := String((b.arms.carried[slot] as Dictionary).get("gun", ""))
		if g != "" and slot != b.arms.cur and float(Guns.row(g).get("cm", 20.0)) > _hides(id):
			return true
	return false


## 0 mild, 1 cool, 2 cold: how warm people dress.
static func cold(w: Weather) -> int:
	if w == null:
		return 1
	if float(w.values.cold) < 300.0:
		return 2
	return 0 if float(w.values.cloud) < 0.3 and w.daylight > 0.5 else 1


# ----------------------------------------------------------------------------------------------------------- where one can change
func _shop(r: Rooms.Room) -> bool:
	return r != null and not row_of(r).is_empty() and interiors.is_open(r)


## Where somebody stands: at the wardrobe, at their car's trunk or in a clothes shop.
func place(b: Body, peer: int = 0) -> Place:
	if b == null or b.mode != Body.Mode.GROUND or b.holds != 0 or b.health <= 0.0 or b.stun > 0.0:
		return Place.NONE
	var at := b.at()
	if den != null and den.row.has("wardrobe") and den.holds(at) and _off(den.spot(den.row.wardrobe), at) < WALL:
		return Place.HOME
	if interiors != null and _shop(interiors.at(at)):
		return Place.SHOP
	if theft != null:
		var r: Cars.Row = theft.cars.rows.get(theft.own(peer) if peer != 0 and Net.is_host() else theft.my_car)
		if r != null and r.vel.length() < 0.5 and _off(behind(r), at) < TRUNK:
			return Place.TRUNK
	return Place.NONE


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() + maxf(absf(a.y - b.y) - 1.8, 0.0) * 4.0


static func behind(r: Cars.Row) -> Vector3:
	return r.at + r.q * Vector3(0, 0, float(Cars.Models.row(r.model).shape.back) + 0.35)


## Where the word for it goes, world.
func handle(p: Place, b: Body) -> Vector3:
	match p:
		Place.HOME: return den.spot(den.row.wardrobe)
		Place.TRUNK: return behind(theft.cars.rows[theft.my_car]) + Vector3.UP * 0.4
	return Vector3.INF if b == null else b.at() + Vector3.UP * 1.1


## Its row in data/clothing/shops.json, {} = no clothes in there.
static func row_of(r: Rooms.Room) -> Dictionary:
	Outfit.prepare()
	if String(r.of.get("use", "")) == "shop":
		for k: String in Outfit.shops:
			if Outfit.shops[k] is Dictionary and (Outfit.shops[k].names as Array).any(func(n: String) -> bool: return Trades.words(String(r.of.name)).contains(n)):
				return Outfit.shops[k]
	return {}


## What hangs in that shop today: [[[piece, color, pattern], dollars], ...]. The same on every machine.
static func stock(r: Rooms.Room) -> Array:
	Outfit.prepare()
	var row := row_of(r)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("clothes %d %d" % [int(r.of.seed), int(Clock.game_s / 86400.0)])
	var ids: Array = Outfit.pieces.keys().filter(func(id: String) -> bool:
		return (not row.has("slots") or Outfit.pieces[id].slot in row.slots) and (Outfit.pieces[id].tags as Array).any(func(t: String) -> bool: return t in row.tags))
	var out: Array = []
	var had: Dictionary = {}
	if ids.is_empty():
		return []
	for n in int(Outfit.shops.stock) * 3:
		if out.size() >= int(Outfit.shops.stock):
			break
		var id: String = ids[n % ids.size()] if n < ids.size() else ids[dice.randi() % ids.size()]      # one of each first
		var p: Dictionary = Outfit.pieces[id]
		var x := [int(p.n), int(Outfit.colors[p.colors[dice.randi() % (p.colors as Array).size()]][0]), Outfit.PATTERNS.find(p.pats[dice.randi() % (p.pats as Array).size()])]
		if not had.has(x):
			had[x] = true
			out.append([x, maxi(roundi(float(p.price) * float(row.k)), 1)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0][0]) * 1000 + int(a[0][1]) < int(b[0][0]) * 1000 + int(b[0][1]))
	return out


# ------------------------------------------------------------------------------------------------------------- the host's part
func _of(peer: int) -> Dictionary:
	var key := Wallet.key_of(peer)
	if not _all.has(key):
		var id := Players.id_of(peer)
		var have: Array = []           # one starts with little, but with something else to put on
		for s: Array in [["hoodie", "black"], ["rain_shell", "olive"], ["jeans", "black"], ["cap", "navy"], ["beanie", "gray"], ["work_gloves", "brown"], ["bandana", "red"]]:
			var p: Dictionary = Outfit.pieces[s[0]]
			var c := String(s[1]) if (p.colors as Array).has(s[1]) else String(p.colors[0])
			have.append([int(p.n), int(Outfit.colors[c][0]), Outfit.PATTERNS.find(p.pats[0])])
		var s := []
		s.resize(int(Outfit.shops.saved))
		s.fill([])
		_all[key] = {"wear": Array(Outfit.dressed(Outfit.number_of(id))), "closet": have, "saved": s, "off": [], "soil": [0.0, 0.0, 0.0, 0.0, 0.0]}
	return _all[key]


## A save's numbers come back as floats, and nothing in it is to be believed.
static func _whole(d: Dictionary) -> void:
	var w := PackedByteArray(d.wear)
	w.resize(Outfit.BYTES)
	d.wear = Array(_checked(w))
	d.closet = (d.closet as Array).map(func(x: Array) -> Array: return x.map(func(v: float) -> int: return int(v))).filter(Outfit.real)
	d.off = (d.off as Array).map(func(v: float) -> int: return int(v))
	d.saved = (d.saved as Array).map(func(x: Array) -> Array:
		var s := x.map(func(v: float) -> int: return int(v))
		while not s.is_empty() and s.size() < Outfit.BYTES:      # from before there were masks
			s.append(0)
		return s)


static func _checked(w: PackedByteArray) -> PackedByteArray:
	for i in Outfit.SLOTS.size():
		var x := [int(w[i * 3]), int(w[i * 3 + 1]), int(w[i * 3 + 2])]
		if x[0] != 0 and (not Outfit.real(x) or String(Outfit.by_n[x[0]].slot) != Outfit.SLOTS[i]):
			Outfit.take_off(w, i)
	return w


func _enter(peer: int) -> void:
	var d := _of(peer)
	_whole(d)
	var id := Players.id_of(peer)
	var soil := PackedFloat32Array(d.soil)
	soil.resize(5)                     # out of a save from before there was dye
	soiled[id] = soil
	_tell(peer)


func _left(peer: int) -> void:
	var id := Players.id_of(peer)
	for d: Dictionary in [sets, soiled, _said, _looks]:
		d.erase(id)
	chill.erase(peer)
	_last.erase(peer)


func _welcome(peer: int) -> void:
	if peer == Net.my_peer():
		return
	for id: int in sets:
		Net.calls.send(&"worn", [id, sets[id]], peer)
	var list := PackedInt64Array()
	for id: int in kits:
		list.append_array([id, kits[id]])
	Net.calls.send(&"kits", list, peer)
	for id: int in _said:
		Net.calls.send(&"soil", [id, _said[id], 0.0], peer)
	Net.calls.send(&"closet", _of(peer).duplicate(true), peer)


## What they have on now, to all; what hangs at home, to them.
func _tell(peer: int) -> void:
	var d := _of(peer)
	var id := Players.id_of(peer)
	var w := PackedByteArray(d.wear)
	if sets.get(id) != w:
		var before: PackedByteArray = sets.get(id, PackedByteArray())
		_wear(id, w)
		refitted.emit(id, before)
		for p: int in players.bodies:
			if p != Net.my_peer() and Net.is_ready(p):
				Net.calls.send(&"worn", [id, w], p)
	if peer == Net.my_peer() or Net.is_ready(peer):
		Net.calls.send(&"closet", d.duplicate(true), peer)


func _wear(id: int, w: PackedByteArray) -> void:
	if w.size() != Outfit.BYTES:
		return
	sets[id] = _checked(w)
	_looks.erase(id)
	var b: Body = players.bodies.get(Players.peer_of(id))
	if b != null:
		b.grip = Outfit.number(w, Outfit.FEET, "grip", 0.92)
		b.quiet = Outfit.number(w, Outfit.FEET, "quiet", 0.7)      # barefoot is quieter still
	changed.emit(id)


func _kit(id: int, k: int) -> void:
	if kits.get(id, -1) != k and k & 15 < KITS.size():
		kits[id] = k
		Outfit.Gen.told[Outfit.number_of(id)] = k >> 8
		_looks.erase(id)
		changed.emit(id)


func _soil(id: int, b: PackedByteArray, cold_: float) -> void:
	if b.size() == 5:
		soiled[id] = PackedFloat32Array([b[0] / 100.0, b[1] / 100.0, b[2] / 100.0, b[3] / 100.0, b[4] / 100.0])
		if id == Players.id_of(Net.my_peer()) and players.mine() != null:
			players.mine().chill = cold_


func note(peer: int, text: String) -> void:
	Net.calls.send(&"dress_note", text, peer)


## ["outer"], ["put", number in the closet], ["strip", slot], ["buy", number in the stock], ["save", 0..5], ["wear", 0..5]
func ask(what: String, n: int = 0) -> void:
	Net.calls.send(&"dress", [what, n], 1)


func _asked(from: int, x: Variant) -> void:
	if not Net.is_host() or not x is Array or (x as Array).size() != 2 or not x[0] is String or not x[1] is int or not players.bodies.has(from):
		return
	var b: Body = players.bodies[from]
	if Clock.tick_count - int(_last.get(from, -99)) < REST or b.health <= 0.0:
		return
	_last[from] = Clock.tick_count
	var n := int(x[1])
	var d := _of(from)
	var w := PackedByteArray(d.wear)
	var closet: Array = d.closet
	var id := Players.id_of(from)
	if x[0] == "outer":
		if not b.mode in [Body.Mode.GROUND, Body.Mode.REST, Body.Mode.COVER]:
			return
		_outer(d, w, id, from)
		_tell(from)
		return
	var where := place(b, from)
	if where == Place.NONE:
		return
	match String(x[0]):
		"put":
			if where == Place.TRUNK or n < 0 or n >= closet.size():
				return
			var no := Outfit.clash(w, closet[n])
			if no != "":
				note(from, no)
				return
			var p: Array = closet.pop_at(n)
			_swap(d, w, p)
		"strip":
			if where == Place.TRUNK or n < 0 or n >= Outfit.SLOTS.size() or w[n * 3] == 0 or closet.size() >= int(Outfit.shops.closet):
				return
			closet.append(Outfit.take_off(w, n))
		"buy":
			if where != Place.SHOP:
				return
			var list := stock(interiors.at(b.at()))
			if n < 0 or n >= list.size():
				return
			if closet.size() >= int(Outfit.shops.closet):
				note(from, "YOUR WARDROBE IS FULL")
				return
			if not Wallet.pay(from, int(list[n][1]), &"clothes"):
				note(from, "THAT IS $%d, AND YOU HAVE $%d" % [int(list[n][1]), Wallet.has(from)])
				return
			if Outfit.clash(w, list[n][0]) == "":
				_swap(d, w, list[n][0])
			else:                          # it goes home in a bag
				closet.append((list[n][0] as Array).duplicate())
		"save":
			if where != Place.HOME or n < 0 or n >= (d.saved as Array).size():
				return
			d.saved[n] = Array(w)
		"wear":
			if where == Place.SHOP or n < 0 or n >= (d.saved as Array).size() or (d.saved[n] as Array).is_empty():
				return
			_change_into(d, w, PackedByteArray(d.saved[n]))
			_wash(id, [0.0, 0.0, 0.0, 0.0, 0.0])
		_:
			return
	if x[0] == "put" or x[0] == "strip":
		if where == Place.HOME:
			_wash(id, [0.0, 0.0, 0.0, 0.0, 0.0])
	d.wear = Array(w)
	_tell(from)


## On goes that, what was there hangs in its place.
func _swap(d: Dictionary, w: PackedByteArray, p: Array) -> void:
	var slot := Outfit.SLOTS.find(String(Outfit.by_n[p[0]].slot))
	if w[slot * 3] != 0:
		(d.closet as Array).append(Outfit.take_off(w, slot))
	if slot == Outfit.OUTER and not (d.off as Array).is_empty():      # and what was over the arm goes home as well
		(d.closet as Array).append((d.off as Array).slice(0, 3))
		d.off = []
	Outfit.put_raw(w, p)


## As much of a saved outfit as there is: what was sold or never bought back stays out.
func _change_into(d: Dictionary, w: PackedByteArray, want: PackedByteArray) -> void:
	var closet: Array = d.closet
	for i in Outfit.SLOTS.size():
		if w[i * 3] != 0:
			closet.append(Outfit.take_off(w, i))
	if not (d.off as Array).is_empty():
		closet.append((d.off as Array).slice(0, 3))
		d.off = []
	for i in Outfit.SLOTS.size():
		var k := closet.find([int(want[i * 3]), int(want[i * 3 + 1]), int(want[i * 3 + 2])])
		if k >= 0 and Outfit.clash(w, closet[k]) == "":
			Outfit.put_raw(w, closet.pop_at(k))


## For the phone: a piece into the closet, and one out of it.
func room_for(peer: int) -> bool:
	return (_of(peer).closet as Array).size() < int(Outfit.shops.closet)


func give(peer: int, x: Array) -> void:
	(_of(peer).closet as Array).append(x.duplicate())
	_tell(peer)


## Host: they put that on, there and then; what was in its place goes home.
func dress(peer: int, x: Array) -> void:
	var d := _of(peer)
	var w := PackedByteArray(d.wear)
	_swap(d, w, x.duplicate())
	d.wear = Array(w)
	_tell(peer)


## Host: a whole set of work clothes at once. A jacket that would hide it goes over the arm.
func change(peer: int, list: Array) -> void:
	var d := _of(peer)
	var w := PackedByteArray(d.wear)
	if w[Outfit.OUTER * 3] != 0 and not list.any(func(x: Array) -> bool: return String(Outfit.by_n[x[0]].slot) == "outer"):
		if not (d.off as Array).is_empty():
			(d.closet as Array).append((d.off as Array).slice(0, 3))
			d.off = []
		_outer(d, w, Players.id_of(peer), peer)
	for x: Array in list:
		if Outfit.clash(w, x) == "":
			_swap(d, w, x.duplicate())
	d.wear = Array(w)
	_tell(peer)


func give_to(key: String, x: Array) -> void:
	if _all.has(key):
		(_all[key].closet as Array).append(x.duplicate())


func take(peer: int, i: int) -> Array:
	var closet: Array = _of(peer).closet
	if i < 0 or i >= closet.size():
		return []
	var x: Array = closet.pop_at(i)
	_tell(peer)
	return x


func tell(peer: int) -> void:
	_tell(peer)


## The jacket over the arm, or on again. What it caught goes with it, and comes back with it.
func _outer(d: Dictionary, w: PackedByteArray, id: int, peer: int) -> void:
	var s: PackedFloat32Array = soiled.get(id, PackedFloat32Array([0, 0, 0, 0, 0]))
	if (d.off as Array).is_empty():
		if w[Outfit.OUTER * 3] == 0:
			note(peer, "NOTHING OVER IT TO TAKE OFF")
			return
		var k := 1.0 - 0.25 * float(bool(Outfit.at(w, Outfit.OUTER).get("open", false)))
		d.off = Outfit.take_off(w, Outfit.OUTER) + [s[DIRT] * k * 100.0, s[BLOOD] * k * 100.0, s[DYE] * k * 100.0]
		_wash(id, [s[WET], s[DIRT] * (1.0 - k), s[BLOOD] * (1.0 - k), s[TORN], s[DYE] * (1.0 - k)])
	else:
		var off: Array = d.off
		if w[Outfit.OUTER * 3] != 0:
			(d.closet as Array).append(Outfit.take_off(w, Outfit.OUTER))
		Outfit.put_raw(w, off)
		if off.size() >= 5:
			_wash(id, [s[WET], maxf(s[DIRT], float(off[3]) / 100.0), maxf(s[BLOOD], float(off[4]) / 100.0), s[TORN], maxf(s[DYE], float(off[5]) / 100.0 if off.size() > 5 else 0.0)])
		d.off = []
	d.wear = Array(w)


## Host: the jacket they have on goes somewhere else, with what is on it. As in `off`: [piece, color, pattern, dirt, blood, dye].
func coat_off(peer: int) -> Array:
	var d := _of(peer)
	var w := PackedByteArray(d.wear)
	var id := Players.id_of(peer)
	if w[Outfit.OUTER * 3] == 0:
		return []
	var arm: Array = d.off
	d.off = []
	_outer(d, w, id, peer)
	var coat: Array = d.off
	d.off = arm
	_tell(peer)
	return coat


## And back out of the machine, onto their back if there is nothing there.
func coat_back(peer: int, coat: Array) -> void:
	if coat.size() < 6:
		return
	var left: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/economy/washers.json")) as Dictionary).coat
	var x := coat.duplicate()
	for i in 3:
		x[3 + i] = float(coat[3 + i]) * float(left[i])
	var d := _of(peer)
	var w := PackedByteArray(d.wear)
	if w[Outfit.OUTER * 3] != 0:
		(d.closet as Array).append(x.slice(0, 3))
	else:
		var arm: Array = d.off
		d.off = x
		_outer(d, w, Players.id_of(peer), peer)
		d.off = arm
	_tell(peer)


func _wash(id: int, to: Array) -> void:
	soiled[id] = PackedFloat32Array(to)
	_share(id)


## Slept in the room: everything is clean and mended.
func rested(peer: int) -> void:
	_wash(Players.id_of(peer), [0.0, 0.0, 0.0, 0.0, 0.0])


## Host: washed, in a bath. What is torn stays torn.
func scrub(peer: int) -> void:
	var s: PackedFloat32Array = soiled.get(Players.id_of(peer), PackedFloat32Array([0, 0, 0, 0, 0]))
	_wash(Players.id_of(peer), range(5).map(func(k: int) -> float: return s[k] if k == TORN else 0.0))


# --------------------------------------------------------------------------------------------------------------- what the day does
func _hurt(id: int, _zone: int, at: Vector3, by: int, took: float, _health: float, sure: bool) -> void:
	if not sure or took <= 0.0 or Players.is_city(id) and residents != null and not residents.has(id):
		return
	_add(id, BLOOD, took * 0.012)
	_add(id, TORN, took * 0.006)
	var b: Body = players.bodies.get(Players.peer_of(by)) if by != id else null
	if b != null and b.at().distance_to(at) < 2.2:      # that close it gets on you too
		_add(by, BLOOD, took * 0.007)


## Host: red, from a dye pack (src/economy/dye.gd).
func paint(id: int, how: float) -> void:
	_add(id, DYE, maxf(how - soil_of(id, DYE), 0.0))
	_share(id)


func _add(id: int, what: int, by: float) -> void:
	var s: PackedFloat32Array = soiled.get(id, PackedFloat32Array([0, 0, 0, 0, 0]))
	s[what] = clampf(s[what] + by, 0.0, 1.0)
	soiled[id] = s


func _tick(_dt: float) -> void:
	if Net.is_host() and residents != null:
		var t1 := Cost.begin()
		var k := Clock.tick_count % Clock.TICK_HZ      # a few of the 3,000 a tick: once a second for each
		_dress_some(k * residents.lives.size() / Clock.TICK_HZ, (k + 1) * residents.lives.size() / Clock.TICK_HZ)
		if Clock.tick_count % 300 == 17:
			_undress()
		Cost.end(&"clothes", t1)
	if Clock.tick_count % 6 == 2:
		for peer: int in players.bodies:
			if Net.is_host() or peer == Net.my_peer():
				var b: Body = players.bodies[peer]
				var all := all_on_back(b, Players.id_of(peer))
				b.back = all[0] if not all.is_empty() else ""
				b.back_two = all[1] if all.size() > 1 else ""
				b.hip = on_hip(b, Players.id_of(peer))
	if not Net.is_host() or Clock.tick_count % Clock.TICK_HZ != 11:
		return
	var t0 := Cost.begin()
	for peer: int in players.bodies:
		_weather(peer, players.bodies[peer])
	for id: int in soiled:
		_share(id)
	Cost.end(&"clothes", t0)


## Once a second.
func _weather(peer: int, b: Body) -> void:
	var id := Players.id_of(peer)
	var w: PackedByteArray = sets.get(id, PackedByteArray())
	if w.is_empty():
		return
	var s: PackedFloat32Array = soiled.get(id, PackedFloat32Array([0, 0, 0, 0, 0]))
	var at := b.at()
	var rain := float(weather.values.rain) if weather != null else 0.0
	var roof := b.mode == Body.Mode.RIDE or rain > 0.02 and not combat._wall(at + Vector3.UP * 1.9, at + Vector3.UP * 40.0).is_empty() or den != null and den.holds(at) or interiors != null and interiors.at(at) != null
	var keeps := Outfit.dry(w) * (1.0 - 0.4 * s[TORN])
	if b.mode == Body.Mode.SWIM:
		s[WET] = 1.0
		s[DIRT] = maxf(s[DIRT] - 0.06, 0.0)
		s[BLOOD] = maxf(s[BLOOD] - 0.04, 0.0)
		s[DYE] = maxf(s[DYE] - 0.006, 0.0)      # that stuff is made to stay
	elif rain > 0.02 and not roof:
		s[WET] = minf(s[WET] + rain * (1.0 - keeps) / SOAK, 1.0) if s[WET] < 1.0 - keeps * 0.7 else s[WET]
		s[DIRT] = maxf(s[DIRT] - 0.004 * rain, 0.0)
		s[BLOOD] = maxf(s[BLOOD] - 0.003 * rain, 0.0)
	else:
		s[WET] = maxf(s[WET] - 1.0 / (DRIES if roof else DRIES * 3.0), 0.0)
	var low := b.stance == Body.Stance.PRONE and b.mode == Body.Mode.GROUND or b.mode == Body.Mode.DOWN
	if low and not roof:
		s[DIRT] = minf(s[DIRT] + (0.05 if Vector2(b.velocity.x, b.velocity.z).length() > 0.2 else 0.012) * (1.0 + (weather.wet if weather != null else 0.0)), 1.0)
	soiled[id] = s
	# Wet clothes warm a third of what dry ones do.
	var need := float(Outfit.kits.need[cold(weather)]) if not roof else 2.0
	var warm := Outfit.warmth(w) * (1.0 - 0.65 * s[WET])
	var is_cold := clampf((need - 1.0 - warm) / 6.0, 0.0, 1.0) + (0.4 if b.mode == Body.Mode.SWIM else 0.0)
	chill[peer] = move_toward(float(chill.get(peer, 0.0)), minf(is_cold, 1.0), 1.0 / CHILL)
	b.chill = snappedf(float(chill[peer]), 0.05)
	_of(peer).soil = Array(s)


## The share of a hit that armor and a hard hat take.
func stops(id: int, zone: int) -> float:
	var w: PackedByteArray = sets.get(id, PackedByteArray())
	if w.is_empty():
		return 0.0
	match zone:
		Combat.Targets.Zone.HEAD:
			var bits := int(Masks.on.get(id, 0))
			return maxf(Outfit.number(w, Outfit.HEAD, "stops", 0.0), maxf(Outfit.number(w, Outfit.HELMET, "stops", 0.0) if bits & Masks.HELMET else 0.0, Outfit.number(w, Outfit.FACE, "stops", 0.0) if bits & Masks.MASK else 0.0))
		Combat.Targets.Zone.CHEST, Combat.Targets.Zone.BELLY: return Outfit.number(w, Outfit.ARMOR, "stops", 0.0)
	return 0.0


## The share of a fall their helmet takes. Whoever the city puts on a bike has one.
func _crash(id: int) -> float:
	var w: PackedByteArray = sets.get(id, PackedByteArray())
	if w.is_empty():
		return 0.7 if Players.is_city(id) else 0.0
	return Outfit.number(w, Outfit.HELMET, "crash", 0.0) if int(Masks.on.get(id, 0)) & Masks.HELMET else 0.0


## To everyone, when it is worth it.
func _share(id: int) -> void:
	var s: PackedFloat32Array = soiled[id]
	var peer := Players.peer_of(id) if not Players.is_city(id) else 0
	var b := PackedByteArray([roundi(s[0] * 100.0), roundi(s[1] * 100.0), roundi(s[2] * 100.0), roundi(s[3] * 100.0), roundi(s[4] * 100.0)])
	var was: PackedByteArray = _said.get(id, PackedByteArray([0, 0, 0, 0, 0]))
	var c := snappedf(float(chill.get(peer, 0.0)), 0.05)
	if range(5).all(func(i: int) -> bool: return absi(b[i] - was[i]) < 3 and (b[i] == 0) == (was[i] == 0)) and is_equal_approx(c, float(_last.get("c%d" % peer, 0.0))):
		return
	_said[id] = b
	_last["c%d" % peer] = c
	for p: int in players.bodies:
		if p != Net.my_peer() and Net.is_ready(p):
			Net.calls.send(&"soil", [id, b, c], p)


## What the weather asks for, as it stands in `kits`.
func _asks() -> int:
	return cold(weather) << 4 | int(weather != null and float(weather.values.rain) > 0.1) << 6


func _kit_for(l: Residents.Life, now: int) -> int:
	var use := String(residents.walks.doors[l.one.work].use) if l.one.work >= 0 else ""
	var kit := "maid" if not l.booked.is_empty() and int(l.booked[1]) == Residents.MAID else Outfit.kit_of(l.one.title, use, l.one.pay)
	if not l.booked.is_empty() and int(l.booked[1]) in [Residents.PORTER, Residents.HEAVY]:
		kit = "smart"
	return KITS.find(kit) | now | Outfit.Gen.bits_of(l.one.age, l.one.salt) << 8


## Somewhere they stay: the coat comes off. In a shop it stays on.
static func _hangs_up(l: Residents.Life) -> bool:
	return not l.nook.is_empty() and not l.plan.is_empty() and l.plan[l.k].act in [Residents.Days.Act.HOME, Residents.Days.Act.WORK, Residents.Days.Act.CAFE, Residents.Days.Act.BAR]


## A coat goes on or off. now: 0 = none needed, or _asks().
func _dress_one(l: Residents.Life, now: int) -> void:
	var id := l.one.id
	if not kits.has(id):
		return
	var k := _kit_for(l, now)
	if int(kits[id]) & 0x7f == k & 0x7f:
		return
	_kit(id, k)
	for p: int in players.bodies:
		if p != Net.my_peer() and Net.is_ready(p):
			Net.calls.send(&"kits", PackedInt64Array([id, k]), p)


## Whoever is indoors and out of everybody's sight puts on what the weather asks for.
func _dress_them() -> void:
	_dress_some(0, residents.lives.size())
	_undress()


func _dress_some(from: int, upto: int) -> void:
	var news := PackedInt64Array()
	var now := _asks()
	for n in range(from, upto):
		var l: Residents.Life = residents.lives[n]
		var id := l.one.id
		if kits.has(id) and (residents.out.has(id) and (l.tier != Residents.Tier.ABSTRACT or l.mode != Residents.M.IN) or int(kits[id]) & 0x70 == now):
			continue
		var k := _kit_for(l, 0 if residents.out.has(id) and _hangs_up(l) else now)
		_kit(id, k)
		news.append_array([id, k])
	if not news.is_empty():
		for p: int in players.bodies:
			if p != Net.my_peer() and Net.is_ready(p):
				Net.calls.send(&"kits", news, p)


## Whoever is gone for good takes along what we knew of their clothes.
func _undress() -> void:
	var there: Dictionary = {}
	for l: Residents.Life in residents.lives:
		there[l.one.id] = true
	for id: int in kits.keys():
		if not there.has(id):
			kits.erase(id)
			Outfit.Gen.told.erase(Outfit.number_of(id))
			soiled.erase(id)
