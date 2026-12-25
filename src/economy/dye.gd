extends Node
## Dye packs: a bundle in stolen money that isn't money. It sleeps until it is some way from the door it lay behind, ticks
## for some seconds, and then the bills, whoever holds them and everybody close by are red.
##
##   a clerk with nerves, a safe, the armored truck -> plant()
##   in the hands for a moment -> it feels wrong -> the button that empties the bag pulls it out
##   money pocketed before that -> it goes into the pocket too
##   red bills: only a fence takes them, for little. Red clothes: everybody knows what that is (src/pop/minds.gd)
##
## The host decides. Everyone is told what ticks where (`packs`) and where one went off. docs/systems/jewelers.md

const Loads := preload("res://src/smuggling/loads.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Rules := preload("res://src/crime/store_rules.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Combat := preload("res://src/combat/combat.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Residents := preload("res://src/pop/residents.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/economy/dye.json"
const EVERY := 3
const DT := EVERY / 30.0

signal noted(text: String)                     # our own player
signal popped(at: Vector3, car: int)           # every machine

class Pack:
	var key := 0                   # what everybody calls it
	var l: Loads.Load = null       # the bag it is in,
	var peer := 0                  #   or whose pocket,
	var at := Vector3.INF          #   or where it lies
	var room: Rooms.Room = null    # what it has to get away from,
	var truck := 0                 #   or which truck
	var sum := 0                   # in a pocket: the bills around it
	var t := -1.0                  # s left, -1 = asleep
	var held := 0.0                # s somebody has had it in their hands
	var said: Array = []

static var _t: Dictionary = {}

var loads: Loads
var players: Players
var cars: Cars
var holdup: Holdup
var vault: Vault
var rounds: Node = null
var cash: Node = null
var burglary: Node = null
var clothes: Clothes = null
var combat: Combat
var minds: Node = null
var residents: Residents = null
var luck := 1.0                    # times every chance: tests want to know
var all: Array[Pack] = []          # host
var packs: Dictionary = {}         # every machine: key -> [bag's number or -1, peer, car, x, y, z, s left when it was said, play s it was]
var odd: Dictionary = {}           # every machine: number of a bag -> true, its holder has noticed
var _dice: RandomNumberGenerator
var _next := 1


static func table() -> Dictionary:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _t


func _ready() -> void:
	table()
	loads.bags.dye = self
	Net.calls.on(&"dye", func(_from: int, x: Array) -> void:
		if x.size() == 1:
			packs.erase(int(x[0]))
		else:
			packs[int(x[0])] = x.slice(1) + [Clock.play_s])
	Net.calls.on(&"dye_pop", func(_from: int, x: Array) -> void: popped.emit(Vector3(x[0], x[1], x[2]), int(x[3])))
	Net.calls.on(&"dye_odd", func(_from: int, x: Array) -> void:
		if bool(x[1]):
			odd[int(x[0])] = true
		else:
			odd.erase(int(x[0])))
	Net.calls.on(&"dye_note", func(_from: int, x: String) -> void: noted.emit(x))
	if not Net.is_host() or Game.state == null:
		return
	_dice = Game.state.rng.stream("dye")
	holdup.dye = self
	vault.dye = self
	if rounds != null:
		rounds.dye = self
	for l: Loads.Load in loads.all.values():
		if l.rec.has("dye"):
			var p := _new(l)
			p.t = float(l.rec.dye.t)
			p.truck = int(l.rec.dye.truck)
			for s in holdup.stores:
				if s.room.id == String(l.rec.dye.room):
					p.room = s.room
	loads.lost.connect(func(l: Loads.Load, _why: String) -> void:
		for p: Pack in all.duplicate():
			if p.l == l:
				_forget(p))
	players.left.connect(func(peer: int) -> void:
		for p: Pack in all.duplicate():
			if p.peer == peer:
				_forget(p))
	Net.player_ready.connect(func(peer: int) -> void:
		for p in all:
			if not p.said.is_empty():
				Net.calls.send(&"dye", p.said, peer)
			if p.l != null and p.held >= float(table().feel):
				Net.calls.send(&"dye_odd", [p.l.n, true], peer))
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	for n: StringName in [&"dye", &"dye_pop", &"dye_odd", &"dye_note"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


# ------------------------------------------------------------------------------------------------------- how one gets in there
func _new(l: Loads.Load) -> Pack:
	var p := Pack.new()
	p.key = _next
	_next += 1
	p.l = l
	all.append(p)
	return p


## Host. room or truck: what it has to get away from before anything happens.
func plant(l: Loads.Load, room: Rooms.Room, truck: int = 0) -> Pack:
	var p := _new(l)
	p.room = room
	p.truck = truck
	_keep(p)
	return p


func _keep(p: Pack) -> void:
	if p.l != null:
		p.l.rec.dye = {"t": p.t, "truck": p.truck, "room": p.room.id if p.room != null else ""}


## The clerk has filled it.
func till(l: Loads.Load, i: int) -> void:
	var s := holdup.stores[i]
	if _dice.randf() < float(table().till[vault.all[i].tier]) * float(table().mood[s.how]) * luck:
		plant(l, s.room)


## Out of a safe.
func safe(l: Loads.Load, p: Vault.Place) -> void:
	if _dice.randf() < float((table().safe as Dictionary).get(String(p.row.safe), 0.0)) * luck:
		plant(l, p.room)


func truck(l: Loads.Load, car: int) -> void:
	if _dice.randf() < float(table().truck) * luck:
		plant(l, null, car)


func _of(l: RefCounted) -> Pack:
	for p in all:
		if p.l == l:
			return p
	return null


# ------------------------------------------------------------------------------------------------------- the bag's button
## Would the button for the bag pull it out? Any machine.
func shows(id: int) -> bool:
	return odd.has(id - 1)


## Host: somebody opens that bag. true: what came out was the pack.
func opened(b: Body, peer: int, bag: RefCounted) -> bool:
	var p := _of(bag)
	if p == null:
		return false
	if p.held >= float(table().feel):
		_out(p)
		note(peer, "A DYE PACK. NOT IN THERE ANY MORE")
		if p.t < 0.0:
			_forget(p)                 # it stays asleep where it was dropped
		else:
			p.at = b.at() + _throw(b)
			p.t = maxf(p.t, float(table().loose))
			_say(p)
		return true
	var s: Array = bag.rec.stacks[-1]
	if String(s[0]) in ["cash", "marked"]:     # it goes with the money
		_out(p)
		p.peer = peer
		p.sum = mini(int(s[1]), Wallet.room(peer))
		if p.t >= 0.0:
			_say(p)
	return false


## Ahead, or wherever else there is the most room: nobody throws it at the wall in front of them.
func _throw(b: Body) -> Vector3:
	var from := b.at() + Vector3.UP
	var best := Vector3.ZERO
	for turn: float in [0.0, 0.7, -0.7, 1.5, -1.5, 2.4, -2.4, PI]:
		var to := b.forward().rotated(Vector3.UP, turn)
		var wall := combat._wall(from, from + to * 5.0)
		var far := 4.0 if wall.is_empty() else clampf(from.distance_to(wall.at) - 0.6, 0.3, 4.0)
		if far > best.length() + 0.1:
			best = to * far
		if far >= 4.0:
			break
	return best


func _out(p: Pack) -> void:
	p.l.rec.erase("dye")
	_tell(&"dye_odd", [p.l.n, false])
	p.l = null


func _forget(p: Pack) -> void:
	all.erase(p)
	if p.l != null:
		p.l.rec.erase("dye")
		_tell(&"dye_odd", [p.l.n, false])
	if not p.said.is_empty():
		_tell(&"dye", [p.key])


func note(peer: int, text: String) -> void:
	Net.calls.send(&"dye_note", text, peer)


# ----------------------------------------------------------------------------------------------------------------- a tick
## Who has it in the hands or on the back, 0 = nobody.
func _holder(p: Pack) -> int:
	if p.l == null:
		return p.peer
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.holds - 1 == p.l.n or b.slung - 1 == p.l.n:
			return peer
	return 0


func _where(p: Pack, peer: int) -> Vector3:
	if peer != 0:
		return (players.bodies[peer] as Body).at() + Vector3.UP * 0.8
	return loads.place(p.l) if p.l != null else p.at


func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 0 or all.is_empty():
		return
	var t0 := Cost.begin()
	for p: Pack in all.duplicate():
		_run(p)
	Cost.end(&"dye", t0)


func _run(p: Pack) -> void:
	var peer := _holder(p)
	if p.peer != 0 and not players.bodies.has(p.peer):
		_forget(p)
		return
	var at := _where(p, peer)
	if p.l != null and peer != 0 and (players.bodies[peer] as Body).holds - 1 == p.l.n and p.held < float(table().feel):
		p.held += DT
		if p.held >= float(table().feel):
			_tell(&"dye_odd", [p.l.n, true])
	if p.t < 0.0:
		if _away(p, at):
			p.t = _dice.randf_range(float(table().fuse[0]), float(table().fuse[1]))
			_keep(p)
			_say(p)
		return
	p.t -= DT
	if p.t <= 0.0:
		_pop(p, at, peer)
	elif Clock.tick_count % 30 == 0:
		_keep(p)
		_say(p)


func _away(p: Pack, at: Vector3) -> bool:
	var far := float(table().away)
	if p.truck != 0:
		var r: Cars.Row = cars.rows.get(p.truck)
		return (p.l == null or int(p.l.rec.car) != p.truck) and (r == null or r.at.distance_to(at) > far)
	return p.room == null or not p.room.holds(at) and p.room.off(at) > far


## There it goes.
func _pop(p: Pack, at: Vector3, peer: int) -> void:
	var row := table()
	var car := int(p.l.rec.car) if p.l != null else 0
	if peer != 0 and (players.bodies[peer] as Body).ride != 0:
		car = (players.bodies[peer] as Body).ride
	if p.l != null:
		_ruin(p.l)
	elif p.peer != 0:
		var red := mini(int(p.sum * float(row.share)), Wallet.has(p.peer))
		if red > 0:
			Wallet.change(p.peer, -red, &"dyed")
			_swag(p.peer, red)
		note(p.peer, "THERE WAS A DYE PACK IN IT")
	if p.l != null and peer != 0:
		note(peer, "THERE WAS A DYE PACK IN IT")
	_forget(p)
	for q: int in players.bodies:
		var b: Body = players.bodies[q]
		var id := Players.id_of(q)
		if q == peer:
			_paint(id, float(row.clothes))
			if b.ride == 0:
				combat.stagger(id, b.forward() * -1.2, float(row.stagger))
		elif car != 0 and b.ride == car:
			_paint(id, float(row.car))
		elif car == 0 and b.ride == 0 and b.at().distance_to(at) < float(row.reach):
			_paint(id, float(row.near) if peer != 0 or p.l != null else float(row.clothes))
	if residents != null and car == 0:
		for l: Residents.Life in residents.close.values():
			if l.mode == Residents.M.OUT or l.mode == Residents.M.WALK:
				if l.at.distance_to(at) < float(row.reach) + 1.5 and minds != null:
					_paint(l.one.id, float(row.near))
					minds.say(l, minds.talk.line(l.one.slot, "dye_near"))
	if minds != null and peer != 0:
		minds.deed("dyed", Players.id_of(peer), at)
	_tell(&"dye_pop", [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), car])
	Events.post(&"dye_popped", [Players.id_of(peer) if peer != 0 else 0, car])


## Most of the bills in that bag.
func _ruin(l: Loads.Load) -> void:
	var red := 0
	for s: Array in (l.rec.stacks as Array).duplicate():
		if String(s[0]) in ["cash", "marked"]:
			var n := int(int(s[1]) * float(table().share))
			s[1] = int(s[1]) - n
			red += n
			if int(s[1]) <= 0:
				(l.rec.stacks as Array).erase(s)
	if red > 0:
		l.rec.stacks.append(["stained", red, 0])
	loads.bags.weigh(l)


func _swag(peer: int, sum: int) -> void:
	if burglary != null:
		burglary._swag(peer).append(["STAINED BILLS", sum])
		burglary._tell_swag(peer)


func _paint(id: int, how: float) -> void:
	if clothes != null:
		clothes.paint(id, how)


# ------------------------------------------------------------------------------------------------------------ the network
func _say(p: Pack) -> void:
	var peer := _holder(p)
	var at := _where(p, peer)
	p.said = [p.key, p.l.n if p.l != null else -1, peer, int(p.l.rec.car) if p.l != null else 0, snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1), snappedf(p.t, 0.1)]
	_tell(&"dye", p.said)


func _tell(what: StringName, x: Array) -> void:
	for peer: int in players.bodies:
		if peer == Net.my_peer() or Net.is_ready(peer):
			Net.calls.send(what, x, peer)
