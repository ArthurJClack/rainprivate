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
var _round: Array = []             # the cars this round looks at, and what it has found so far
var _left: Array = []
var _idle := 0
var _sunk: Array[int] = []
var _boats := {}                   # model -> how many of them are afloat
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


## A round takes EVERY ticks: a few cars each, and in the last one it is decided. All of them at once was a frame one could feel.
func _tick(_dt: float) -> void:
	if Game.state == null:             # the world is closing round us
		return
	var t0 := Cost.begin()
	var k := posmod(Clock.tick_count - 1, EVERY)
	if k == 0:
		_begin()
	if _round.is_empty():              # came in the middle of one
		return
	var share := ceili(_round.size() / float(EVERY - 1))
	for n in range(k * share, mini((k + 1) * share, _round.size())):
		if cars.rows.get(_round[n].id) == _round[n]:
			_look_at(_round[n])
	if k == EVERY - 1:
		_decide()
	Cost.end(&"tow", t0)


func _off(at: Vector3) -> float:
	var least := INF
	for b: Object in players.bodies.values():
		least = minf(least, (b.at() as Vector3).distance_to(at))
	return least


func _alone(at: Vector3) -> bool:
	return _off(at) >= FAR


func look() -> void:
	if Game.state == null:
		return
	_begin()
	for r: Cars.Row in _round:
		_look_at(r)
	_decide()


func _begin() -> void:
	_round = cars.rows.values()
	_left = []
	_idle = 0
	_sunk = []
	_boats = {}


func _look_at(r: Cars.Row) -> void:
	if Cars.Models.boat(r.model):
		if r.npc or r.pilot != null or r.pulled != null and r.used < 0.0:   # somebody else's, and only passing by
			return
		if r.riders.has(0) and int(r.riders[0]) != Cars.NPC:
			cars.adopt(r)
		if r.riders.is_empty() and float(r.kept.get("fill", 0.0)) > 0.95 and _off(r.at) > 25.0:
			_sunk.append(r.id)
		else:
			_boats[r.model] = int(_boats.get(r.model, 0)) + 1
		return
	if Cars.Models.trailer(r.model) and r.at.y > Sea.level - 3.0:
		return                   # it stands wherever it was left
	if r.at.y < Sea.level - 3.0 and r.riders.is_empty() and _off(r.at) > 25.0:
		_sunk.append(r.id)              # to the bottom of the bay
	if not r.riders.is_empty() and r.riders.values().any(func(p: int) -> bool: return p != Cars.NPC):
		r.used = Clock.game_s
		if r.riders.has(0) and not r.npc:
			cars.adopt(r)
	elif r.used >= 0.0:
		if r.trip == null and not r.keep and not r.npc and r.pulled == null and r.tows == 0 and r.decked == 0 and (home == Vector3.INF or r.at.distance_to(home) > OURS) and not (spare.is_valid() and bool(spare.call(r.id))) and (loads == null or (loads.manifest.get(r.id, []) as Array).is_empty()):
			_left.append(r)
	elif r.trip == null and not r.keep and r.pilot == null:
		_idle += 1


func _decide() -> void:
	if not _counted:                   # the city as it was put down, chargers and all
		_counted = true
		_want = maxi(_want, _idle)
	for id in _sunk:
		if cars.rows.has(id):
			cars.remove(id)
	_left.sort_custom(func(a: Cars.Row, b: Cars.Row) -> bool: return a.used < b.used)
	for k in _left.size():
		var r: Cars.Row = _left[k]
		if cars.rows.get(r.id) != r:
			continue
		if Clock.game_s - r.used > (SOON if _left.size() - k > MOST or wreck(r) else AFTER) and _alone(r.at):
			cars.remove(r.id)
			towed += 1
			break                          # one at a time
	if _idle < roundi(_want * 0.9):
		_bring()
	_launch(_boats)


## For every boat that went down another one lies at the docks, once nobody is there to see it come.
func _launch(have: Dictionary) -> void:
	for id: String in Cars.Models.boats():
		if int(have.get(id, 0)) >= int(Cars.Models.row(id).boat.stands) + Cars.Decks.landings(Game.map).filter(func(p: Dictionary) -> bool: return p.boat == id).size():
			continue
		var dice := Game.state.rng.stream("boats")
		var all := Cars.Berths.all(players.spots.data.get("docks", [])).filter(func(b: Dictionary) -> bool: return Cars.Berths.fits(id, b))
		if all.is_empty():
			return
		var b: Dictionary = all[dice.randi() % all.size()]
		var at: Vector3 = Cars.Berths.lay(b, Cars.Models.row(id).shape)[0]
		if _alone(at) and cars.rows.values().all(func(r: Cars.Row) -> bool: return not Cars.Models.boat(r.model) or Vector2(r.at.x - at.x, r.at.z - at.z).length() > 7.0):
			cars.moor(id, b, dice)
			brought += 1
		return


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
