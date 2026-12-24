extends Node
## A bandana over nose and mouth, up or down (K). While it is up nobody can tell the face or a beard, only what they wear. The
## host keeps who has one up, everyone is told. More kinds, helmets and what people think of them come with 2.12.

const Players := preload("res://src/actors/players.gd")
const HIDES := ["face", "beard"]
const REST := 8                    # ticks between two changes

static var on: Dictionary = {}     # person id -> true, on every machine

signal changed(id: int)

var players: Players
var _last: Dictionary = {}


func _init() -> void:
	on = {}


func _ready() -> void:
	Net.calls.on(&"mask", _asked, true)
	Net.calls.on(&"masked", func(_from: int, x: Array) -> void: _put(int(x[0]), bool(x[1])))
	if Net.is_host():
		players.left.connect(func(peer: int) -> void: _put(Players.id_of(peer), false))
		Net.player_ready.connect(func(peer: int) -> void:
			for id: int in on:
				if peer != Net.my_peer():
					Net.calls.send(&"masked", [id, true], peer))


func _exit_tree() -> void:
	Net.calls.off(&"mask")
	Net.calls.off(&"masked")
	on = {}


## Our own, up or down.
func turn() -> void:
	Net.calls.send(&"mask", not on.has(Players.id_of(Net.my_peer())), 1)


func _asked(from: int, x: Variant) -> void:
	if not Net.is_host() or not x is bool or not players.bodies.has(from) or Clock.tick_count - int(_last.get(from, -99)) < REST or players.bodies[from].health <= 0.0:
		return
	_last[from] = Clock.tick_count
	put(Players.id_of(from), x)


## Host.
func put(id: int, up: bool) -> void:
	_put(id, up)
	for peer: int in players.bodies:
		if peer != Net.my_peer():
			Net.calls.send(&"masked", [id, up], peer)


func _put(id: int, up: bool) -> void:
	if up == on.has(id):
		return
	if up:
		on[id] = true
	else:
		on.erase(id)
	changed.emit(id)
