extends Node
## Gun stores: guns, rounds, a plate carrier and the plates in it, over the counter; and a bench for the gunsmith
## (src/combat/smith.gd). Also whose plates are whose: a set stays with its owner whether the carrier is on or not, stops
## bullets only while it is, and is worn down by them (src/combat/plates.gd). The host decides, everybody hears what is
## left of the plates, because every machine flies its bullets by itself.

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Arms := preload("res://src/combat/arms.gd")
const Combat := preload("res://src/combat/combat.gd")
const Guns := preload("res://src/combat/guns.gd")
const Plates := preload("res://src/combat/plates.gd")
const Smith := preload("res://src/combat/smith.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Interiors := preload("res://src/interiors/interiors.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const REST := 3                    # ticks between two things bought
const SAY := 4                     # ticks between two words about the same set

signal changed(id: int)            # somebody's plates; ours may have been hit
signal sold(what: String)          # to us
signal refused

static var worn: Dictionary = {}   # person -> set of plates (src/combat/plates.gd), players' whether they wear the carrier or not

var combat: Combat
var players: Players
var clothes: Clothes
var interiors: Interiors = null
var _all: Dictionary = {}          # character -> [n, percent, ...]
var _fine: Dictionary = {}         # host: person -> percents with what is behind the point
var _new: Dictionary = {}          # host: who has to be told about
var _last: Dictionary = {}


func setup(p_combat: Combat, p_clothes: Clothes, p_interiors: Interiors, smith: Smith) -> void:
	Plates.prepare()
	combat = p_combat
	players = combat.players
	clothes = p_clothes
	interiors = p_interiors
	smith.rooms = func(at: Vector3) -> bool: return store(at) != null


func _ready() -> void:
	worn = {}
	Net.calls.on(&"gun_buy", _asked, true)
	Net.calls.on(&"gun_sold", func(_from: int, what: String) -> void:
		if what == "":
			refused.emit()
		else:
			sold.emit(what))
	Net.calls.on(&"plated", func(_from: int, x: Array) -> void: _hear(int(x[0]), x[1]))
	combat.plates = _meet
	Clock.tick.connect(_tick)
	if Net.is_host():
		_all = Game.state.people.get_or_add("plates", {})
		players.entered.connect(_enter)
		players.left.connect(func(peer: int) -> void:
			worn.erase(Players.id_of(peer))
			_fine.erase(Players.id_of(peer))
			_last.erase(peer))
		for peer: int in players.bodies:
			_enter(peer)
		Net.player_ready.connect(func(peer: int) -> void:
			if peer != Net.my_peer():
				for id: int in worn:
					Net.calls.send(&"plated", [id, worn[id]], peer))


func _exit_tree() -> void:
	Clock.tick.disconnect(_tick)
	combat.plates = Callable()
	for n: StringName in [&"gun_buy", &"gun_sold", &"plated"]:
		Net.calls.off(n)
	worn = {}


# ------------------------------------------------------------------------------------------------------------- plates
static func carries(id: int) -> bool:
	var w := Clothes.wear(id)
	return not w.is_empty() and bool(Outfit.at(w, Outfit.ARMOR).get("plates", false))


## What is in their carrier. Those the city dresses in one have what is `issued`.
static func set_of(id: int) -> PackedByteArray:
	if worn.has(id):
		return worn[id]
	return Plates.of(Plates.table.issued) if Players.peer_of(id) <= 0 else Plates.none()


func _enter(peer: int) -> void:
	var id := Players.id_of(peer)
	var b := PackedByteArray()
	for v: float in _all.get(Wallet.key_of(peer), []):
		b.append(clampi(int(v), 0, 255))
	put(id, Plates.clean(b))


## Host: these are in their carrier now.
func put(id: int, set_: PackedByteArray) -> void:
	_fine[id] = [float(set_[1]), float(set_[3]), float(set_[5]), float(set_[7])]
	_hear(id, set_)
	_new[id] = true
	var peer := Players.peer_of(id)
	if peer > 0:
		_all[Wallet.key_of(peer)] = Array(set_)


func _hear(id: int, set_: PackedByteArray) -> void:
	worn[id] = Plates.clean(set_)
	changed.emit(id)


## Every machine: a bullet arrives at somebody. {} when there is no plate in its way.
func _meet(id: int, zone: int, way: Vector3, b: Combat.Ballistics.Bullet, real: bool) -> Dictionary:
	if not carries(id):
		return {}
	var face := Plates.face(zone, way)
	var set_ := set_of(id)
	if face < 0 or set_[face * 2] == 0 or set_[face * 2 + 1] == 0:
		return {}
	var p: Dictionary = Plates.by_n[int(set_[face * 2])]
	var fine: Array = _fine.get(id, [])
	var have: float = fine[face] if real and not fine.is_empty() else float(set_[face * 2 + 1])
	var m := Plates.meet(p, have, b.energy(), b.area, Plates.small(face))
	if real:
		if fine.is_empty():
			fine = [float(set_[1]), float(set_[3]), float(set_[5]), float(set_[7])]
			_fine[id] = fine
		fine[face] = m[2]
		var now := set_.duplicate()
		now[face * 2 + 1] = ceili(float(m[2]))
		if now[face * 2 + 1] == 0:
			now[face * 2] = 0          # nothing but crumbs
		_hear(id, now)
		_new[id] = true
		var peer := Players.peer_of(id)
		if peer > 0:
			_all[Wallet.key_of(peer)] = Array(now)
	return {"left": m[0], "harm": m[1], "material": p.material, "face": face}


func _tick(_dt: float) -> void:
	for peer: int in players.bodies:
		var id := Players.id_of(peer)
		(players.bodies[peer] as Body).laden = Plates.weight(worn.get(id, PackedByteArray())) if carries(id) else 0.0
	if Net.is_host() and not _new.is_empty() and Clock.tick_count % SAY == 0:
		for id: int in _new:
			for p: int in players.bodies:
				if p != Net.my_peer() and Net.is_ready(p):
					Net.calls.send(&"plated", [id, worn.get(id, Plates.none())], p)
		_new.clear()


# ------------------------------------------------------------------------------------------------------------- the counter
## The open gun store somebody stands in, or null.
func store(at: Vector3) -> Rooms.Room:
	var r := interiors.at(at) if interiors != null else null
	return r if r != null and Rooms.kit(r).get("guns", false) and interiors.is_open(r) and not r.behind(at) else null


## The gun whose rounds are asked for: [price, how many], [0, 0] when there is no room for more.
static func box(a: Arms, slot: int) -> Array:
	var c: Dictionary = a.carried[slot] if slot > 0 and slot < Arms.SLOTS else {}
	var g := Guns.row(String(c.get("gun", "")), c.get("kit", PackedByteArray()))
	if not g.has("caliber") or g.caliber == null:
		return [0, 0]
	var n := mini(int(g.mag), int(g.spare) * Arms.SPARE_MAX - int(c.spare))
	return [ceili(n * float(Plates.table.rounds[g.caliber])), n] if n > 0 else [0, 0]


static func piece(color: String) -> Array:
	var p: Dictionary = Outfit.pieces[Plates.table.sold.piece]
	return [int(p.n), int(Outfit.colors[color][0]), 0]


## what: gun (an id), rounds (a slot), carrier (a color), plate ([id, [face, ...]]; id "" sells what is in there).
func ask(what: String, x: Variant) -> void:
	Net.calls.send(&"gun_buy", [what, x], 1)


func _asked(from: int, x: Variant) -> void:
	if not Net.is_host() or not x is Array or (x as Array).size() != 2 or not x[0] is String or not players.bodies.has(from):
		return
	var b: Body = players.bodies[from]
	if Clock.tick_count - int(_last.get(from, -99)) < REST or b.health <= 0.0 or store(b.at()) == null:
		return
	_last[from] = Clock.tick_count
	Net.calls.send(&"gun_sold", x[0] if _sell(from, b, x[0], x[1]) else "", from)


func _sell(peer: int, b: Body, what: String, x: Variant) -> bool:
	var id := Players.id_of(peer)
	match what:
		"gun":
			if not x is String or not Plates.table.guns.has(x) or b.arms.has(x) > 0 or not Wallet.pay(peer, int(Plates.table.guns[x]), &"guns"):
				return false
			combat._give(b, {}, b.arms.take(x, -1, 0)[1])
		"rounds":
			if not x is int:
				return false
			var deal := box(b.arms, x)
			if int(deal[1]) == 0 or not Wallet.pay(peer, int(deal[0]), &"guns"):
				return false
			b.arms.carried[x].spare = int(b.arms.carried[x].spare) + int(deal[1])
		"carrier":
			if not x is String or not Plates.table.sold.colors.has(x) or not clothes.room_for(peer) or not Wallet.pay(peer, int(Outfit.pieces[Plates.table.sold.piece].price), &"guns"):
				return false
			clothes.dress(peer, piece(x))
		"plate":
			if not x is Array or (x as Array).size() != 2 or not x[0] is String or not x[1] is Array or not carries(id) or x[0] != "" and not Plates.table.plates.has(x[0]):
				return false
			var set_ := set_of(id).duplicate()
			var cost := 0
			for f: Variant in x[1]:
				if not f is int or int(f) < 0 or int(f) >= Plates.FACES:
					return false
				var i := int(f) * 2
				cost += Plates.price(set_, f, x[0]) if x[0] != "" else -Plates.worth(set_, f)
				set_[i] = int(Plates.table.plates[x[0]].n) if x[0] != "" else 0
				set_[i + 1] = 100 if x[0] != "" else 0
			if set_ == set_of(id) or cost > Wallet.has(peer):
				return false
			Wallet.change(peer, -cost, &"guns")
			put(id, set_)
		_:
			return false
	return true
