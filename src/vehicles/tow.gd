extends Node
## Keeps a world that never ends from filling up with cars, and its curbs from running empty. Host only.
##
## A car somebody drove and left is towed after a day, once nobody is near, unless it stands by the safehouse or has cases
## in it. More than MOST of them, and the oldest goes sooner. For every curb that lost its car another one turns up.

const Cars := preload("res://src/vehicles/cars.gd")
const Players := preload("res://src/actors/players.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Sea := preload("res://src/world/sea.gd")
const Cost := preload("res://src/core/cost.gd")
const EVERY := 60                  # ticks
const AFTER := 24.0 * 3600.0       # game s
const SOON := 2.0 * 3600.0         # when there are too many, and for a wreck: nobody waits a day for that
const MOST := 40
const FAR := 160.0                 # m from everyone
const OURS := 40.0                 # m round the safehouse: what is left there stays

var cars: Cars
var players: Players
var loads: Loads = null
var home := Vector3.INF
var spare := Callable()            # (car id) -> true: leave it where it is
var towed := 0                     # for tests
var brought := 0
var _want := 0
var _counted := false                     # cars at the curbs


func setup(p_cars: Cars, p_players: Players) -> void:
	cars = p_cars
	players = p_players


func _ready() -> void:
	if not Net.is_host():
		return
	_want = roundi((players.spots.data.get("parking", []) as Array).size() * float(players.spots.data.get("parked", Cars.PARKED)))
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY != 0:
		return
	var t0 := Cost.begin()
	look()
	Cost.end(&"tow", t0)


func _off(at: Vector3) -> float:
	var least := INF
	for b: Object in players.bodies.values():
		least = minf(least, (b.at() as Vector3).distance_to(at))
	return least


func _alone(at: Vector3) -> bool:
	return _off(at) >= FAR


func look() -> void:
	var left: Array = []
	var idle := 0
	var sunk: Array[int] = []
	for r: Cars.Row in cars.rows.values():
		if Cars.Models.trailer(r.model) and r.at.y > Sea.level - 3.0:
			continue                   # it stands wherever it was left
		if r.at.y < Sea.level - 3.0 and r.riders.is_empty() and _off(r.at) > 25.0:
			sunk.append(r.id)              # to the bottom of the bay
		if not r.riders.is_empty() and r.riders.values().any(func(p: int) -> bool: return p != Cars.NPC):
			r.used = Clock.game_s
			if r.riders.has(0) and not r.npc:
				cars.adopt(r)
		elif r.used >= 0.0:
			if r.trip == null and not r.keep and not r.npc and r.pulled == null and r.tows == 0 and r.decked == 0 and (home == Vector3.INF or r.at.distance_to(home) > OURS) and not (spare.is_valid() and bool(spare.call(r.id))) and (loads == null or (loads.manifest.get(r.id, []) as Array).is_empty()):
				left.append(r)
		elif r.trip == null and not r.keep and r.pilot == null:
			idle += 1
	if not _counted:                   # the city as it was put down, chargers and all
		_counted = true
		_want = maxi(_want, idle)
	for id in sunk:
		cars.remove(id)
	left.sort_custom(func(a: Cars.Row, b: Cars.Row) -> bool: return a.used < b.used)
	for k in left.size():
		var r: Cars.Row = left[k]
		if sunk.has(r.id):
			continue
		if Clock.game_s - r.used > (SOON if left.size() - k > MOST or wreck(r) else AFTER) and _alone(r.at):
			cars.remove(r.id)
			towed += 1
			break                          # one at a time
	if idle < roundi(_want * 0.9):
		_bring()


## On its roof, without a wheel or with an engine that is done.
static func wreck(r: Cars.Row) -> bool:
	if Basis(r.q).y.y < 0.4 or r.color == Cars.Models.BURNT:
		return true
	if r.shape != null and r.shape.lost_wheels() > 0:
		return true
	return float((r.kept.get("fluids", {}) as Dictionary).get("wear", 0.0)) >= 1.0


func _bring() -> void:
	var spots: Array = players.spots.data.parking
	var dice := Game.state.rng.stream("tow")
	for n in 6:
		var p: Dictionary = spots[dice.randi() % spots.size()]
		var at := Vector3(float(p.x), float(p.y), float(p.z))
		if _alone(at) and cars.rows.values().all(func(r: Cars.Row) -> bool: return r.at.distance_squared_to(at) > 30.0):
			cars.park_at(p, dice)
			brought += 1
			return
