extends Node
## Holes, blood and soot for somebody who wasn't there. Every machine makes its own marks out of what it sees happen (impacts.gd), so
## whoever joins or comes round the corner later would find clean walls. The host watches who gets close to whom: when somebody comes to where another
## player is, that one's marks go over to them. The host hands them on, whoever they are from, and never looks inside.

const Marks := preload("res://src/view/marks.gd")
const Players := preload("res://src/actors/players.gd")
const Impacts := preload("res://src/view/impacts.gd")
const Cost := preload("res://src/core/cost.gd")
const NEAR := 60.0                 # m between two players: here they compare
const APART := 130.0               # and from here on they may see different things again
const REACH := 90.0                # m around the one who comes
const MOST := 400
const SETTLED := 3.0               # s after somebody joined

var world: Node3D
var players: Players
var impacts: Impacts
var came := 0                      # marks we were given, for tests
var _met: Dictionary = {}          # host: [one, other] -> s they have been close; -1 = they have compared
var _asked: Dictionary = {}        # host: [who has them, who gets them] -> where


func _ready() -> void:
	Net.calls.on(&"scars", _on_scars, true)
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"scars")
	Clock.tick.disconnect(_tick)


func _tick(_n: int) -> void:
	if not Net.is_host() or Clock.tick_count % 30 != 11 or players.bodies.size() < 2:
		return
	var t0 := Cost.begin()
	var all := players.bodies.keys()
	for pair: Vector2i in _met.keys():
		if not players.bodies.has(pair.x) or not players.bodies.has(pair.y):
			_met.erase(pair)
	for i in all.size():
		for k in range(i + 1, all.size()):
			var a: int = all[i]
			var b: int = all[k]
			var pair := Vector2i(mini(a, b), maxi(a, b))
			var d: float = players.bodies[a].at().distance_to(players.bodies[b].at())
			if d > APART:
				_met.erase(pair)
			elif d < NEAR and _here(a) and _here(b) and float(_met.get(pair, 0.0)) >= 0.0:
				_met[pair] = float(_met.get(pair, 0.0)) + 1.0
				if float(_met[pair]) >= SETTLED:
					_met[pair] = -1.0
					_ask(a, b)
					_ask(b, a)
	Cost.end(&"scars", t0)


func _here(peer: int) -> bool:
	return peer == Net.my_peer() or Net.is_ready(peer)


## Host: what `from` sees around `to` goes to `to`.
func _ask(from: int, to: int) -> void:
	var at: Vector3 = players.bodies[to].at()
	_asked[Vector2i(from, to)] = at
	if from == Net.my_peer():
		_hand(from, to, _mine(at))
	else:
		Net.calls.send(&"scars", [to, at], from)


func _mine(at: Vector3) -> PackedByteArray:
	return impacts.marks.pack(_local(at), REACH, MOST)


func _local(at: Vector3) -> Vector3:
	return world.from_world(at.x, at.y, at.z) - impacts.guns.position


## Host: only what we asked for, and once.
func _hand(from: int, to: int, b: PackedByteArray) -> void:
	var at: Vector3 = _asked.get(Vector2i(from, to), Vector3.INF)
	if not _asked.erase(Vector2i(from, to)) or b.is_empty() or b.size() > MOST * Marks.ROW:
		return
	if to == Net.my_peer():
		_take(at, b)
	elif Net.is_ready(to):
		Net.calls.send(&"scars", [at, b], to)


func _take(at: Vector3, b: PackedByteArray) -> void:
	came += impacts.marks.unpack(b, _local(at), Impacts.bloody())


func _on_scars(from: int, x: Variant) -> void:
	if not x is Array or (x as Array).size() != 2:
		return
	if Net.is_host():
		if x[0] is int and x[1] is PackedByteArray:
			_hand(from, x[0], x[1])
	elif x[0] is Vector3:
		_take(x[0], x[1])
	else:
		Net.calls.send(&"scars", [x[0], _mine(x[1])])
