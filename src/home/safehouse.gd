extends Node
## The room one starts from: a bed to get well in and save the game, and a locker of one's own for guns and cash. Every player
## has the same room and a locker nobody else can open. What is in it stays with the world, by character.
##
## E at the locker puts away what is in the hands; with empty hands it hands back what went in last, then the cash.
## docs/systems/safehouse.md

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Arms := preload("res://src/combat/arms.gd")
const Combat := preload("res://src/combat/combat.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const KIND := "safehouse"
const REACH := 1.5                 # m
const MOST := 12                   # guns in a locker
const REST := 4.0                  # s between two naps

enum { NONE, BED, GUNS, CASH }

signal rested(peer: int)           # host
signal noted(what: String, sum: int)      # our own player: rested, left, took

var players: Players
var combat: Combat
var police: Node = null
var room: Rooms.Room = null
var mine := {"guns": [], "cash": 0}       # our own locker, on every machine
var _all: Dictionary = {}          # host: Game.state.lockers, character -> the same
var _rested: Dictionary = {}       # peer -> ms


static func find(rooms: Array[Rooms.Room]) -> Rooms.Room:
	for r in rooms:
		if r.kind == KIND:
			return r
	return null


## Where one wakes up, as in places.json `spawns`.
static func start(r: Rooms.Room) -> Dictionary:
	var at := r.spot(r.row.start.at)
	return {"name": KIND, "x": at.x, "y": at.y, "z": at.z, "yaw": wrapf(r.yaw_of(r.row.start), -PI, PI)}


func setup(p_players: Players, p_combat: Combat, p_room: Rooms.Room) -> void:
	players = p_players
	combat = p_combat
	room = p_room


func _ready() -> void:
	Net.calls.on(&"locker", func(_from: int, x: Dictionary) -> void: mine = x)
	Net.calls.on(&"home_note", func(_from: int, x: Array) -> void: noted.emit(String(x[0]), int(x[1])))
	players.entered.connect(_enter)
	for peer: int in players.bodies:
		_enter(peer)
	if Net.is_host():
		_all = Game.state.lockers
		Net.player_ready.connect(_tell)
		_tell(Net.my_peer())


func _exit_tree() -> void:
	Net.calls.off(&"locker")
	Net.calls.off(&"home_note")


func _enter(peer: int) -> void:
	(players.bodies[peer] as Body).home = self


func _tell(peer: int) -> void:
	Net.calls.send(&"locker", _of(peer).duplicate(true), peer)


func _peer(b: Body) -> int:
	var k: Variant = players.bodies.find_key(b)
	return int(k) if k != null else 0


func _of(peer: int) -> Dictionary:
	if not Net.is_host():
		return mine
	return _all.get_or_add(Wallet.key_of(peer), {"guns": [], "cash": 0})


# ------------------------------------------------------------------------------------------------ asked by the body, anywhere
func near(b: Body) -> int:
	if room == null or b.mode != Body.Mode.GROUND or b.holds != 0 or b.stun > 0.0 or not room.holds(b.at()):
		return NONE
	if _off(room.spot(room.row.bed), b) < REACH:
		return BED
	if _off(room.spot(room.row.locker), b) < REACH:
		var l := _of(_peer(b))
		return GUNS if b.arms.cur != Arms.Slot.FISTS or not (l.guns as Array).is_empty() else CASH
	return NONE


static func _off(at: Vector3, b: Body) -> float:
	var to := (at - b.at()) * Vector3(1, 0, 1)
	return to.length() if to.normalized().dot(Vector3(-sin(b.look_yaw), 0, -cos(b.look_yaw))) > 0.1 else INF


func word(b: Body, n: int) -> String:
	if n == BED:
		return "REST AND SAVE"
	var l := _of(_peer(b))
	if n == CASH:
		return "TAKE $%d" % int(l.cash) if int(l.cash) > 0 else "LEAVE YOUR CASH"
	if b.arms.cur != Arms.Slot.FISTS:
		return "PUT AWAY " + String(b.arms.row().name)
	return "TAKE " + String(Arms.Guns.row(String((l.guns as Array)[-1].gun)).name)


func handle(n: int) -> Vector3:
	return room.spot(room.row.bed if n == BED else room.row.locker)


## The host's: whoever pressed E hears how their hands and pockets changed.
func use(b: Body, n: int) -> void:
	if not Net.is_host():
		return
	var peer := _peer(b)
	if peer == 0:
		return
	var l := _of(peer)
	var guns: Array = l.guns
	match n:
		GUNS:
			if b.arms.cur != Arms.Slot.FISTS:
				if guns.size() < MOST:
					guns.append(b.arms.let_go())
			elif not guns.is_empty():
				var g: Dictionary = guns.pop_back()
				var old: Dictionary = b.arms.take(String(g.gun), int(g.get("mag", -1)), int(g.get("spare", -1)), g.get("kit", PackedByteArray()))[1]
				if not old.is_empty():
					guns.push_front(old)       # swapped for what was in its place
			_tell(peer)
		CASH:
			var sum := int(l.cash)
			if sum > 0:
				l.cash = 0
				Wallet.change(peer, sum, &"locker")
				Net.calls.send(&"home_note", ["took", sum], peer)
			else:
				sum = Wallet.has(peer)
				if sum <= 0:
					return
				l.cash = sum
				Wallet.change(peer, -sum, &"locker")
				Net.calls.send(&"home_note", ["left", sum], peer)
			_tell(peer)
		BED:
			if Clock.play_s - float(_rested.get(peer, -100.0)) < REST:
				return
			_rested[peer] = Clock.play_s
			if police != null and int(police.call(&"heat_of", peer)) > 0:
				Net.calls.send(&"home_note", ["wanted", 0], peer)
				return
			combat.nurse(Players.id_of(peer))
			Game.autosave()
			Net.calls.send(&"home_note", ["rested", 0], peer)
			rested.emit(peer)
