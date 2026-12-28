extends RefCounted
## Everyone who drives about town: where they are on which piece of road, and what they do there. Plain numbers, no cars and
## no physics: src/traffic/town.gd gives each a car. Runs on the host alone, and just as well without any player.
##
## Keeping distance is the intelligent driver model, changing lanes is MOBIL, both with the numbers of whoever drives
## (src/traffic/habits.gd). A junction is entered only once a turn through it has been given, and nobody gets one that
## crosses somebody else's, so two of these never touch. The exception is `wild`: somebody who didn't know there was a sign.

const Ways := preload("res://src/traffic/ways.gd")
const Habits := preload("res://src/traffic/habits.gd")
const Signs := preload("res://src/traffic/control.gd")
const Light := Ways.Graph.Light
const Models := preload("res://src/vehicles/models.gd")
const PULL := 1.9                  # m/s2
const EASE := 2.4                  # m/s2 they like to brake at
const HARD := 7.5                  # and can
const HEADWAY := 1.25              # s behind the one in front
const GAP := 2.0                   # m when standing
const GONE := 4.0                  # m the tail has to be past a turn before the next one gets it
const ROUND_US := 800.0            # m round every player that has traffic, in a town too big to fill
const HIDDEN := 300.0              # and new ones start beyond this
const BIG := 90000.0               # m of lanes from which a town is
const MOST := 420
const DENSE := 1.4                 # the blocks are longer out there, so the same number looks like less
const BUS := "longliner"
const FEW := 10                    # steps a second for those nobody is near

const LEGS := Vector2(4.4, 7.4)    # m/s somebody pedals, the slowest and the fastest
const HUG := -0.95                 # m left of the lane's line a bicycle rides: by the parked cars
const PAST := 1.15                 # and a car that goes past one
const PASSING := 0.7               # m out: past enough not to be behind it any more
const TIGHT := 3.6                 # m/s: a turn too narrow for a trailer
const SLOW := 14.5                 # m/s: where bicycles go

class Trip:
	var id := 0
	var model := ""
	var color := 0
	var length := 4.4
	var trail := 0.0               # m of a trailer behind that
	var piece: Ways.Piece
	var s := 0.0                   # m along it, the car's middle
	var v := 0.0
	var a := 0.0                   # m/s2
	var turn: Ways.Piece = null    # the one it takes next
	var cleared := false           # and it has been given
	var holds: Array[Ways.Piece] = []
	var stopped := 0.0             # s it has stood at the line
	var mood := 1.0                # times the speed limit
	var side := 0.0                # m left of its line, going round something
	var aside := 0.0               # where it wants to be
	var stuck := 0.0               # s something stood in its way
	var by := 0                    # what that is
	var horn := -9.0               # s it still sounds; below 0: how long ago
	var scared := 0.0              # s left of getting away from here
	var close := false             # someone is near: every tick, and it looks out for them
	var owed := 0.0                # s not stepped yet
	var at := Vector3.ZERO         # world, on the road
	var dir := Vector3.FORWARD
	var bend := 0.0                # 1/m, left positive
	var signals := 0               # -1 left, 1 right
	var gone := false
	var siren := false             # an ambulance or a fire engine on its way: red lights don't count and everyone moves over
	var duty := 0                  # 1 the police on patrol, 2 with lights: src/police/police.gd's
	var path := PackedInt32Array() # lanes it takes, for those who know where they are going
	var goal := -1.0               # m along the last of them where it stops, -1: it drives on
	var round_ := 0.0              # s it still goes round something its own way, with lights
	var legs := 0.0                # m/s at most, on a bicycle; 0 = it has an engine
	var hug := 0.0                 # m left of its line, so minus: bicycles, by the parked cars
	var past := 0.0                # s left of going past a bicycle
	var gives := 0.0               # s it keeps right for a bike that comes past between the lanes
	var leaves := 0.0              # until then it makes off, over a red light too once nobody is in the crossing
	var pulled := 0.0              # s it stays over to the right for someone with lights
	var habits: Habits = null      # who drives
	var hold := 0.0                # s since it turned green
	var jam := false               # it could go but for the cars beyond the crossing
	var blind := false             # it doesn't know that it should stop here
	var saw := false               # and has it looked to the left as well?
	var wild := -1.0               # when it went in like that
	var blink := 0                 # changing lanes to that side
	var errand: Dictionary = {}    # {kind, piece, s, side, for}: where it is going to stop, and why
	var rest := 0.0                # s it still stands there
	var blocks: Array[Thing] = []  # and what the others have to go round
	var anger := 0.0               # 1: they get out
	var rider := 0.0               # s somebody was last on its hood or its roof, 0 = nobody
	var ridden := 0.0              # s since they landed there
	var shakes := false            # and the driver wants them off, rather than stop
	var told: Array = []           # [tick, at, velocity, heading, turn rate, flags]: src/traffic/town.gd's

class Thing:                       # what isn't traffic and can be in the way
	var id := 0
	var at := Vector3.ZERO
	var vel := Vector3.ZERO
	var r := 0.5
	var person := false
	var player := false            # one of ours, or a car one of us drives
	var bike := false              # with someone on it who would like to get by

signal came(t: Trip)
signal left(t: Trip)
signal honked(t: Trip)
signal arrived(t: Trip)              # it stands at its goal
signal halted(t: Trip)               # it stopped for its errand
signal resumed(t: Trip)              # and is done
signal crashed(a: Trip, b: Trip)     # one of them went in blind
signal boarded(t: Trip)              # somebody landed on it
signal raged(t: Trip, at: int)       # they have had enough of that thing

var ways: Ways
var rng: RandomNumberGenerator
var trips: Array[Trip] = []
var things: Array[Thing] = []
var want := 0
var pace := 1.0                    # times that in this weather
var time := 0.0                    # s, what the lights go by
var eyes := PackedVector3Array()   # where players are
var _on: Dictionary = {}           # piece -> its trips, the first in front
var shut: Dictionary = {}          # piece -> m along it where a bridge is up: nobody past that
var quays: Dictionary = {}          # piece that ends at a ferry -> how many more may turn into it: src/traffic/crossing.gd
var sails := Callable()            # (Trip) -> bool: at the end of one of those, does it drive aboard?
var _held: Dictionary = {}         # turn -> how many have it
var _next_id := 1
var _bag: Array = []
var _motors: Array = []            # the same without bicycles
var keeps := Callable()            # (Trip) -> bool: somebody still needs that one
var on_call: Array[Trip] = []       # those with lights on
var _round: Array[Trip] = []       # those over the center line
var _spawn := 0.0
var _beat := 0
var big := false
var control: Signs = null         # null: every sign stands
var who := Callable()               # () -> {slot, age, traits, knows}: somebody who could be driving
var spots := Callable()             # (Trip, piece) -> a free place at the curb: x m along it, y m left of its line; x < 0 = none
var hour := 12.0
var wet := 0.0                      # 0 .. 1, longer distances
var bus_stops: Dictionary = {}      # piece -> [m along it]
var bus_bays: Dictionary = {}       # [piece, m along it] -> how far it pulls over there, m left of its line
var wrecks := PackedVector3Array()  # what people slow down for
var halts: Array[Trip] = []         # those that stand in the street with something to do
var trouble: Array[Trip] = []       # the wild ones that are in a crossing now
var buses := 0
var crashes := 0
var _into: Dictionary = {}          # node -> the lanes that lead to it
var _here: Array[Ways.Piece] = []  # big: the lanes round the players
var _here_m := 0.0                 # m of them
var _was := PackedVector3Array()   # where the players were when that was looked up
var _look_t := 0.0
var _mids := PackedVector3Array()


func _init(p_ways: Ways, p_rng: RandomNumberGenerator) -> void:
	ways = p_ways
	rng = p_rng
	var sum := 0.0
	for p in ways.lanes:
		sum += p.length
		_mids.append(p.at(p.length * 0.5)[0])
		(_into.get_or_add(p.node, []) as Array).append(p)
		_on[p] = [] as Array[Trip]
	for p in ways.turns:
		_on[p] = [] as Array[Trip]
		_held[p] = 0
	big = sum > BIG
	var models: Dictionary = Ways.table().models
	for id: String in models:
		for n in roundi(float(models[id]) * 2.0):
			_bag.append(id)
			if not Models.pedal(id):
				_motors.append(id)


## Cars all over the map, as if they had been driving for a while.
func fill() -> void:
	if big:
		_look_t = 0.0
		_surround(0.0)
		return
	for n in want * 6:
		if trips.size() >= want:
			return
		var p: Ways.Piece = ways.lanes[rng.randi() % ways.lanes.size()]
		if rng.randf() * 160.0 > p.length:
			continue
		_start(p, rng.randf_range(5.0, maxf(p.length - 5.0, 5.5)), 60.0)


## How many there should be: as many a kilometer as in a small town that is full.
func _due() -> int:
	return mini(roundi(want * DENSE * _here_m / float(Ways.table().lanes_m)), MOST)


func _near_start(away: float) -> void:
	if _here.is_empty():
		return
	var p: Ways.Piece = _here[rng.randi() % _here.size()]
	if rng.randf() * 160.0 < p.length:
		_start(p, rng.randf_range(5.0, maxf(p.length - 5.0, 5.5)), away)


## A big town only has traffic where somebody is. Which lanes those are, and off with who is left behind.
func _surround(dt: float) -> void:
	_look_t -= dt
	if _look_t > 0.0:
		return
	_look_t = 1.0
	var jumped := _was.size() != eyes.size()
	for k in mini(_was.size(), eyes.size()):
		jumped = jumped or _was[k].distance_squared_to(eyes[k]) > 250.0 * 250.0
	_was = eyes.duplicate()
	_here.clear()
	_here_m = 0.0
	for k in ways.lanes.size():
		if _off(_mids[k]) < ROUND_US:
			_here.append(ways.lanes[k])
			_here_m += ways.lanes[k].length
	for t: Trip in trips.duplicate():
		if t.duty == 0 and _off(t.at) > ROUND_US + 250.0 and not (keeps.is_valid() and bool(keeps.call(t))):
			remove(t)
	if jumped:                         # somebody new, or somewhere else at once: it was always there
		var due := _due()
		for n in due * 6:
			if trips.size() >= due:
				break
			_near_start(60.0)


func _off(at: Vector3) -> float:
	var d := INF
	for e in eyes:
		d = minf(d, Vector2(e.x - at.x, e.z - at.z).length_squared())
	return sqrt(d)


## model: "" = any.
func _start(p: Ways.Piece, s: float, away: float, model: String = "", color: int = -1) -> Trip:
	var here: Vector3 = p.at(s)[0]
	for e in eyes:
		if Vector2(e.x - here.x, e.z - here.z).length() < away:
			return null
	var list: Array[Trip] = _on[p]
	var i := 0
	while i < list.size() and list[i].s > s:
		i += 1
	if (i > 0 and list[i - 1].s - list[i - 1].trail - s < 12.0) or (i < list.size() and s - list[i].s < 14.0 + list[i].v * 1.5):
		return null
	var t := Trip.new()
	t.id = _next_id
	_next_id += 1
	if model == "" and not bus_stops.is_empty() and bus_stops.has(p) and p.length > 60.0 and buses * int(Habits.rules().bus) < trips.size():
		model = BUS
	t.model = _bag[rng.randi() % _bag.size()] if model == "" else model
	if model == "" and Models.pedal(t.model) and (p.speed > SLOW or p.right != null or wet > 0.5):
		t.model = _motors[rng.randi() % _motors.size()]
	if Models.pedal(t.model):
		t.legs = rng.randf_range(LEGS.x, LEGS.y)
		t.hug = HUG
	buses += int(t.model == BUS)
	t.color = rng.randi() % (Models.row(t.model).colors as Array).size() if color < 0 else color
	var shape: Dictionary = Models.row(t.model).shape
	t.length = float(shape.back) - float(shape.nose)
	t.habits = _driver(t.model)
	t.mood = t.habits.speed
	t.piece = p
	t.s = s
	t.v = p.speed * 0.7 if t.legs == 0.0 else t.legs * 0.8
	_choose(t)
	_place(t, 0.0)
	list.insert(i, t)
	trips.append(t)
	came.emit(t)
	return t


func _driver(model: String) -> Habits:
	if Models.fare(model) != "" or bool((Models.row(model).shape as Dictionary).get("police", false)):
		var h: Habits = Habits.of("normal" if model != BUS else "cautious", rng)
		h.knows_all = true
		return h
	var one: Dictionary = {}
	if who.is_valid() and rng.randf() > float(Habits.rules().visitors):
		one = who.call()
	return Habits.roll(rng, hour, one)


## Something to stop for on this lane?
func _plan(t: Trip) -> void:
	var p := t.piece
	if t.duty != 0 or p.turn or t.legs > 0.0 or t.trail > 0.0 or not t.errand.is_empty() or not t.path.is_empty():
		return
	var r: Dictionary = Habits.rules()
	if t.model == BUS:
		for s: float in bus_stops.get(p, []):
			if s > t.s + 25.0 and s < p.length - 12.0:
				t.errand = {"kind": "bus", "piece": p, "s": s, "side": float(bus_bays.get([p, s], 0.0)), "for": rng.randf_range(float(r.bus_for[0]), float(r.bus_for[1]))}
				return
		return
	if p.length < 110.0 or p.across <= 0.0 or halts.any(func(o: Trip) -> bool: return o.piece == p or o.piece == p.other) or (_on[p] as Array[Trip]).any(func(o: Trip) -> bool: return not o.errand.is_empty()):
		return
	if t.model == "packmule" and rng.randf() < float(r.deliver) * 0.35:
		var s := rng.randf_range(maxf(t.s + 30.0, 36.0), p.length - 52.0)
		if s > t.s + 29.0:
			t.errand = {"kind": "drop", "piece": p, "s": s, "side": -0.5, "for": rng.randf_range(float(r.deliver_for[0]), float(r.deliver_for[1]))}
	elif spots.is_valid() and rng.randf() < float(r.park) * 0.5:
		var to: Vector2 = spots.call(t, p)
		if to.x > t.s + 30.0 and to.x < p.length - 15.0:
			t.errand = {"kind": "park", "piece": p, "s": to.x, "side": to.y, "for": float(r.for_door)}


## Has it stop there, whatever it had in mind. side: m left of its line, minus is toward the curb.
func order(t: Trip, kind: String, p: Ways.Piece, s: float, side: float, long: float) -> void:
	if t.rest > 0.0:
		_done(t)
	t.errand = {"kind": kind, "piece": p, "s": s, "side": side, "for": long}


## What it came for is done.
func _done(t: Trip) -> void:
	t.rest = 0.0
	t.errand = {}
	t.aside = 0.0
	t.blocks.clear()
	halts.erase(t)
	resumed.emit(t)


## Is somebody just going round it?
func _passed_by(t: Trip) -> bool:
	for o: Trip in _on[t.piece]:
		if o == t or o.side < 0.6 and o.aside < 0.6 or o.v < 0.2 and o.stuck > 6.0:      # stuck half way: it waits for us, then
			continue
		var apart := absf(o.s - t.s) - (o.length + t.length) * 0.5
		if apart < 7.0 and o.v > 0.3 or apart < 0.5 and o.side < 1.9:
			return true
	return false


## For its errand: the brakes it needs, and what happens once it stands.
func _stop_for(t: Trip, v: float, dt: float) -> float:
	var e := t.errand
	if t.rest > 0.0:
		t.rest -= dt
		if t.rest <= 0.0:
			if _passed_by(t):
				t.rest = 0.8
			else:
				_done(t)
				return PULL
		return -HARD
	if e.piece != t.piece:
		if not t.piece.turn and t.path.is_empty():
			t.errand = {}              # missed it
			return PULL
		# It may be just round the corner, too close to begin with the brakes there.
		var before := INF
		if t.piece.turn and t.piece.to == e.piece:
			before = t.piece.length - t.s
		elif t.turn != null and t.turn.to == e.piece:
			before = t.piece.length - t.s + t.turn.length
		return _follow(v, 0.0, before + float(e.s) + GAP - 0.4) if before + float(e.s) < 90.0 else PULL
	var left_: float = float(e.s) - t.s
	if t.side > 0.6 and left_ < 4.0 and e.kind in ["tow", "fix", "cop"] and int(e.get("on", 0)) < 3 and float(e.s) + 3.0 < t.piece.length - 9.0:
		e.on = int(e.get("on", 0)) + 1     # still coming back from going round something: a few meters further, then
		e.s = float(e.s) + 3.0
		left_ += 3.0
	if left_ < -2.0 or t.side > 0.6 and (left_ < 2.5 or not e.kind in ["tow", "fix", "cop"]):
		t.errand = {}
		t.aside = 0.0
		return PULL
	if left_ < (13.0 if e.kind != "bus" else 17.0) and (t.side <= 0.6 or not _beside(t, things)):      # not back into what it is just going round
		t.aside = float(e.side)
	# One that comes to work and has something parked in front of it is there: a winch and a pair of legs reach the last few meters.
	var close_by: bool = left_ < 6.0 and t.stuck > 2.0 and t.side <= 0.6 and e.kind in ["tow", "fix", "cop"]
	if v < 0.25 and (left_ < 1.2 or close_by):
		t.rest = float(e["for"])
		halts.append(t)
		var half := 1.0
		var n := maxi(ceili((t.length - 2.0) / 1.3), 1)
		for k in n + 1:
			var o := Thing.new()
			o.id = t.id
			o.at = t.at + t.dir * lerpf(t.length * 0.5 - half, -t.length * 0.5 + half, float(k) / n)
			o.r = half
			t.blocks.append(o)
		halted.emit(t)
	return _follow(v, 0.0, maxf(left_ + GAP - 0.4, 0.05))


func _choose(t: Trip) -> void:
	t.turn = null
	t.cleared = false
	t.stopped = 0.0
	t.hold = 0.0
	t.jam = false
	t.blind = false
	var k := t.path.find(t.piece.lane) if not t.path.is_empty() else -1
	if k >= 0 and k + 1 < t.path.size():
		for n in t.piece.next:
			if n.to.lane == t.path[k + 1]:
				t.turn = n
				return
	if t.model == BUS:               # it keeps to its street
		for n in t.piece.next:
			if n.way == 0 and not quays.has(n.to):
				t.turn = n
				return
	var sum := 0.0
	for n in t.piece.next:
		sum += _like(n, t)
	var x := rng.randf() * sum
	for n in t.piece.next:
		x -= _like(n, t)
		t.turn = n
		if x <= 0.0:
			break


func _like(n: Ways.Piece, t: Trip) -> float:
	if quays.has(n.to) and (int(quays[n.to]) <= 0 or t.length > 6.5 or t.trail > 0.0 or t.legs > 0.0 or t.duty != 0 or Models.fare(t.model) != ""):
		return 0.00001
	return (0.001 if t.legs > 0.0 and n.to.speed > SLOW or t.trail > 0.0 and n.speed < TIGHT else 1.0) * n.to.mind * (3.0 if n.way == 0 else 1.0) * (0.0001 if ways.graph.closed.has(n.to.edge) else 1.0)


## Host: lights on or off, and where to. path: lanes from the one it is on; goal: m along the last, -1 to keep driving.
func send(t: Trip, duty: int, path: PackedInt32Array, goal: float = -1.0) -> void:
	t.duty = duty
	t.path = path
	t.goal = goal
	if t.rest > 0.0 and duty != 0:
		_done(t)
	if duty == 2 and not on_call.has(t):
		on_call.append(t)
	elif duty != 2 and not t.siren:
		on_call.erase(t)
	if not t.cleared and not t.piece.turn:
		_choose(t)


## Host: an ambulance or a fire engine that is in a hurry. It drives like the traffic does, but nobody and no light holds it up.
func rushes(t: Trip, on: bool) -> void:
	t.siren = on
	if on and not on_call.has(t):
		on_call.append(t)
	elif not on and t.duty != 2:
		on_call.erase(t)


## m of lanes still before it, to s on the last one of its way.
func still(t: Trip, s: float) -> float:
	var lane: int = t.piece.lane if not t.piece.turn else t.piece.to.lane
	var k := t.path.find(lane)
	if k < 0:
		return 0.0
	var out := s - (t.s if not t.piece.turn else 0.0)
	for i in range(k, t.path.size() - 1):
		out += (ways.by_lane[t.path[i]] as Ways.Piece).length if ways.by_lane.has(t.path[i]) else 0.0
	return maxf(out, 0.0)


## At once somewhere further on, for whoever would rather not sit through it. False = somebody is there.
func leap(t: Trip, p: Ways.Piece, s: float) -> bool:
	var list: Array[Trip] = _on[p]
	for o in list:
		if o != t and absf(o.s - s) < 9.0 + (o.length + t.length) * 0.5:
			return false
	(_on[t.piece] as Array[Trip]).erase(t)
	for h in t.holds:
		_held[h] -= 1
	t.holds.clear()
	trouble.erase(t)
	_round.erase(t)
	t.wild = -1.0
	t.side = 0.0
	t.aside = 0.0
	t.past = 0.0
	t.pulled = 0.0
	t.leaves = 0.0
	t.piece = p
	t.s = s
	t.v = p.speed * 0.5
	t.told = []
	var i := 0
	while i < list.size() and list[i].s > s:
		i += 1
	list.insert(i, t)
	_choose(t)
	_place(t, 0.0)
	return true


## Out of the traffic: it was hit, stolen or has left the map.
func remove(t: Trip) -> void:
	if t.gone:
		return
	t.gone = true
	(_on[t.piece] as Array[Trip]).erase(t)
	for h in t.holds:
		_held[h] -= 1
	t.holds.clear()
	trips.erase(t)
	halts.erase(t)
	trouble.erase(t)
	buses -= int(t.model == BUS)
	on_call.erase(t)
	_round.erase(t)
	left.emit(t)


## Out of the lanes, but still on rails: somebody else says where it is until land().
func lift(t: Trip) -> void:
	(_on[t.piece] as Array[Trip]).erase(t)
	for h in t.holds:
		_held[h] -= 1
	t.holds.clear()
	trips.erase(t)
	halts.erase(t)
	trouble.erase(t)
	_round.erase(t)
	t.errand = {}
	t.side = 0.0
	t.aside = 0.0


## And back into them. False = somebody is too close.
func land(t: Trip, p: Ways.Piece, s: float) -> bool:
	var list: Array[Trip] = _on[p]
	var i := 0
	while i < list.size() and list[i].s > s:
		i += 1
	if i > 0 and list[i - 1].s - list[i - 1].trail - s < (list[i - 1].length + t.length) * 0.5 + 2.0 or i < list.size() and s - list[i].s < (list[i].length + t.length) * 0.5 + 2.0:
		return false
	t.piece = p
	t.s = s
	_choose(t)
	list.insert(i, t)
	trips.append(t)
	return true


## Back into it, from somewhere on a lane. False = there is no room.
func rejoin(p: Ways.Piece, s: float, model: String, color: int, v: float) -> Trip:
	var t := _start(p, s, 0.0, model, color)
	if t != null:
		t.v = v
	return t


## A shot or a crash: those near get away from it.
func scare(at: Vector3, reach: float) -> void:
	for t in trips:
		if t.at.distance_squared_to(at) < reach * reach:
			t.scared = rng.randf_range(6.0, 14.0)


# ------------------------------------------------------------------------------------------------------------ a step
func step(dt: float) -> void:
	time += dt
	_beat += 1
	_spawn -= dt
	if _spawn <= 0.0:
		_spawn = 0.4
		if big:
			for n in clampi((_due() - trips.size()) / 12, 0, 6):
				_near_start(HIDDEN)
		elif trips.size() < want and not ways.mouths.is_empty():
			_start(ways.mouths[rng.randi() % ways.mouths.size()], 3.0, 90.0)
	if big:
		_surround(dt)
	for t in on_call:
		_part(t)
	var skip := maxi(roundi(1.0 / dt / FEW), 1)
	for n in range(trips.size() - 1, -1, -1):
		var t := trips[n]
		t.owed += dt
		if (_beat + t.id) % 15 == 0 or t.close:
			_notice(t)
		if t.close or (_beat + t.id) % skip == 0:
			var d := t.owed
			t.owed = 0.0
			_move(t, d)


## Everyone ahead of someone with lights moves over, on both sides of the street.
func _part(t: Trip) -> void:
	var p := t.piece.to if t.piece.turn else t.piece
	for o: Trip in _on[p]:
		if o != t and o.duty != 2 and not o.siren and o.s > t.s - 4.0 - (999.0 if t.piece.turn else 0.0) and o.s < t.s + 60.0:
			o.pulled = 1.2
	if p.other != null and not t.piece.turn:
		var from := p.length - t.s
		for o: Trip in _on[p.other]:
			if o.duty != 2 and not o.siren and o.s > from - 50.0 and o.s < from + 5.0:
				o.pulled = 1.2


## Down the middle of the street, between those who moved over; not when someone else with lights comes toward it.
func _middle(t: Trip) -> float:
	var p := t.piece
	if p.turn:
		return t.aside
	if p.across <= 0.0 or t.goal >= 0.0 and t.path.size() > 0 and t.path[-1] == p.lane and t.goal - t.s < 24.0:
		return 0.0
	for o in on_call:
		if o != t and o.piece == p.other and p.length - o.s > t.s and p.length - o.s < t.s + 55.0:
			return 0.0
	return p.across * 0.5


## Is someone near enough to matter?
func _notice(t: Trip) -> void:
	t.close = t.duty == 2
	for e in eyes:
		if absf(e.x - t.at.x) < 70.0 and absf(e.z - t.at.z) < 70.0:
			t.close = true
			return
	for h in halts:                    # something to go round, whether anyone sees it or not
		if h.piece == t.piece and h != t:
			t.close = true
			return
	if not trouble.is_empty():
		t.close = true


func _move(t: Trip, dt: float) -> void:
	var p := t.piece
	var v := t.v
	var rush := 1.35 if t.scared > 0.0 else 1.0
	t.scared -= dt
	t.horn -= dt
	var on_way := t.duty == 2
	var top := p.speed * t.mood * rush * pace * (1.3 if t.siren and not p.turn else 1.0)
	var h := t.habits
	for w in wrecks:                   # what happened there?
		if absf(w.x - t.at.x) < 40.0 and absf(w.z - t.at.z) < 40.0 and w.distance_to(t.at) < float(Habits.rules().slow_look):
			top *= float(Habits.rules().slow_to)
			break
	if on_way:
		top = p.speed * (1.3 if p.turn else 1.75)
		t.round_ -= dt
		if t.round_ <= 0.0:
			t.aside = _middle(t)
	elif not t.errand.is_empty() and (t.rest > 0.0 or t.aside == float(t.errand.side)):
		pass
	elif t.past > 0.0 and t.pulled <= 0.0:
		t.past -= dt
		t.aside = PAST if t.past > 0.0 and not p.turn else 0.0
	elif t.pulled > 0.0:
		t.pulled -= dt
		if not p.turn and t.aside <= 0.0:
			t.aside = -0.45 if t.pulled > 0.0 else 0.0
			top = minf(top, 2.2)
	elif t.gives > 0.0:
		t.gives -= dt
		if not p.turn and t.aside <= 0.0:
			t.aside = -0.42 if t.gives > 0.0 else 0.0
	if t.legs > 0.0:
		top = minf(top, t.legs * rush)
		t.hug = move_toward(t.hug, HUG if not p.turn else HUG * 0.4, 0.8 * dt)
	elif not p.turn and t.duty == 0 and t.errand.is_empty() and t.length < 6.5:
		_pass(t)
	# Slower for the turn that comes.
	var left_ := p.length - t.s
	if not p.turn and not on_way:
		if h.lost and left_ < 38.0:    # is this the one?
			top = minf(top, p.speed * 0.5)
		if t.blind:
			top = minf(top, maxf(p.speed * 0.55, 4.0))
	if not p.turn and t.turn != null and t.turn.speed < top:
		top = minf(top, sqrt(t.turn.speed * t.turn.speed * (rush if not on_way else 1.7) + 2.0 * (1.8 if not on_way else 3.4) * maxf(left_, 0.0)))
	for u in p.humps:                  # and over a hump
		var to_go := u - t.s - 2.0
		if to_go > -4.5:
			var gently := p.slow * (t.mood * rush if not on_way else 1.8)
			top = minf(top, sqrt(gently * gently + 2.0 * (1.5 if not on_way else 3.0) * maxf(to_go, 0.0)))
			break
	var acc := (h.pull if t.legs == 0.0 else 0.9) * (1.0 - pow(v / maxf(top, 0.5), 4.0)) if v <= top else -minf((v - top) * 1.5, EASE)
	if on_way:
		acc *= 2.1
	acc = minf(acc, _behind(t, v))
	if t.goal >= 0.0 and not t.path.is_empty() and t.path[-1] == p.lane:
		acc = minf(acc, _follow(v, 0.0, maxf(t.goal - t.s + GAP, 0.16)))
		if v < 0.3 and t.goal - t.s < 3.0:
			t.goal = -2.0
			arrived.emit(t)
	if t.goal == -2.0:
		acc = -HARD
	if not shut.is_empty() and shut.has(p) and t.s < float(shut[p]) - t.length * 0.5 + 1.5:
		acc = minf(acc, _follow(v, 0.0, maxf(float(shut[p]) - t.s - t.length * 0.5 + GAP, 0.05)))
	if not t.errand.is_empty():
		acc = minf(acc, _stop_for(t, v, dt))
	if not trouble.is_empty() and t.wild < 0.0:
		acc = minf(acc, _dodge(t, v))
		if t.gone:
			return
	if p.beside > 0.0 and t.duty == 0 and t.legs == 0.0 and t.side == 0.0 and t.aside == 0.0 and t.errand.is_empty() and (_beat + t.id) % 16 == 0:
		_change_lanes(t, acc)
		p = t.piece
		left_ = p.length - t.s
	if not p.turn and t.turn != null:
		var line := left_ - t.length * 0.5 - 0.3
		if not t.cleared and line < v * v / (2.0 * EASE) + (28.0 if on_way or t.siren else 10.0):
			t.cleared = _may_enter(t, line, dt)
			if t.cleared:
				t.holds.append(t.turn)
				_held[t.turn] += 1
		if not t.cleared:
			acc = minf(acc, _follow(v, 0.0, maxf(line + GAP - 0.2, 0.05)))
	if t.close and t.rest <= 0.0 and not (things.is_empty() and halts.is_empty()) or t.side != 0.0 or t.aside != 0.0:
		acc = minf(acc, _look_out(t, v, dt))
	elif t.stuck > 0.0:
		t.stuck = 0.0
	if t.rider > 0.0:
		acc = _shake(t, v, acc, dt)
		rush *= 1.6
	acc = clampf(acc, -HARD, h.pull * rush if not on_way else PULL * 2.1)
	t.a = acc
	t.v = maxf(v + acc * dt, 0.0)
	t.s += (v + t.v) * 0.5 * dt
	if (not halts.is_empty() or not _round.is_empty() or t.side > PASSING) and not t.piece.turn:
		_overtake(t)
	while t.s >= t.piece.length:
		if not _go_on(t):
			return
	_let_go(t)
	_place(t, dt)


## A bicycle in front, and enough street left before the next corner: wide round it. They ride by the parked cars, so there
## is room without going over the center line.
func _pass(t: Trip) -> void:
	for o: Trip in _on[t.piece]:
		if o.legs == 0.0:
			continue
		var ahead := o.s - t.s
		var room := (o.length + t.length) * 0.5
		if ahead < -room - 2.0 - t.trail or ahead > room + 8.0 + maxf(t.v - o.v, 0.0) * 2.2:
			continue
		if t.past <= 0.0:              # is there time to get by before the corner?
			var fast := minf(t.piece.speed * t.mood * pace, t.v + 3.0)
			if ahead < room or fast < o.v + 1.0 or t.s + (ahead + room + 3.0) / (fast - o.v) * fast > t.piece.length - 20.0:
				continue
		t.past = 0.7
		return


## Somebody lies on the hood. Most stand on the brakes; the others go, and brake, and go, until whoever it is is gone.
func _shake(t: Trip, v: float, acc: float, dt: float) -> float:
	if t.ridden == 0.0:
		t.shakes = t.duty == 0 and rng.randf() < 0.2 + 0.5 * t.habits.rage
		boarded.emit(t)
	t.rider -= dt
	t.ridden += dt
	if t.horn < -1.1:
		t.horn = 0.4
		honked.emit(t)
	if t.rider <= 0.0:                 # off: and away from here
		t.ridden = 0.0
		t.rider = 0.0
		t.scared = maxf(t.scared, 7.0)
		return acc
	if t.ridden < 0.35 + t.habits.react * 0.5:
		return acc
	if not t.shakes or t.ridden > 14.0:
		return -HARD
	t.scared = maxf(t.scared, 1.0)
	return -HARD if fmod(t.ridden, 2.3) > 1.55 and v > 5.0 else (acc + 1.6 if acc > 0.0 else acc)


## Lanes that go through a place are closed there, `back` m before it, or open again.
func close(at: Vector3, back: float, on: bool) -> void:
	for p in ways.lanes:
		if p.turn or p.pts.is_empty():
			continue
		for k in p.pts.size() - 1:
			var a := p.pts[k]
			var ab := p.pts[k + 1] - a
			var t := clampf((at - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			var off := a + ab * t - at
			if absf(off.y) < 4.0 and Vector2(off.x, off.z).length() < 9.0:
				if on:
					shut[p] = maxf(p.cum[k] + ab.length() * t - back, 0.0)
				else:
					shut.erase(p)
				break


## Whoever is past the point where these lanes were just closed there makes off, for s seconds.
func clear_off(at: Vector3, ahead: float, s: float) -> void:
	for t in trips:
		if t.duty == 0 and shut.has(t.piece) and t.s > float(shut[t.piece]) - 2.0 and t.at.distance_to(at) < ahead:
			t.leaves = time + s


## The lists are in order of who is in front: past somebody who stands there means past them in the list too.
func _overtake(t: Trip) -> void:
	var list: Array[Trip] = _on[t.piece]
	var i := list.find(t)
	while i > 0 and list[i - 1].s < t.s and (list[i - 1].rest > 0.0 or t.side > 0.6 or list[i - 1].side > 0.6):
		list[i] = list[i - 1]
		list[i - 1] = t
		i -= 1


## MOBIL: is it better over there, and what does it cost whoever is behind us then? Must: this lane goes nowhere.
func _change_lanes(t: Trip, now: float) -> void:
	var p := t.piece
	var must := p.next.is_empty()
	if t.s < 12.0 or p.length - t.s < (40.0 if not must else 14.0) or t.v < 3.0:
		return
	var best: Ways.Piece = null
	var most := 0.25
	var at := 0
	for to: Ways.Piece in [p.left, p.right]:
		if to == null or to.next.is_empty() and not must:
			continue
		var s := t.s * to.length / p.length
		var list: Array[Trip] = _on[to]
		var i := 0
		while i < list.size() and list[i].s > s:
			i += 1
		var then := t.habits.pull
		if i > 0:
			var o := list[i - 1]
			var free := o.s - o.trail - s - (o.length + t.length) * 0.5
			if free < 5.0 or o.rest > 0.0:
				continue
			then = _keep(t, t.v, o.v, free)
		var cost := 0.0
		if i < list.size():
			var o := list[i]
			var free := s - t.trail - o.s - (o.length + t.length) * 0.5
			if free < 6.0:
				continue
			var theirs := _keep(o, o.v, t.v, free)
			if theirs < -2.2:
				continue               # nobody has to stand on the brakes for us
			cost = maxf(o.a - theirs, 0.0)
		var gain := then - now - t.habits.polite * cost + (4.0 if must and not to.next.is_empty() else 0.0) + (0.15 if to == p.right else 0.0)
		if gain > most:
			most = gain
			best = to
			at = i
	if best == null:
		return
	t.s = t.s * best.length / p.length
	(_on[p] as Array[Trip]).erase(t)
	(_on[best] as Array[Trip]).insert(at, t)
	t.side = -p.beside if best == p.left else p.beside      # still over there, and on its way
	t.blink = -1 if best == p.left else 1
	t.piece = best
	_choose(t)


## The way this one keeps its distance.
func _keep(t: Trip, v: float, u: float, gap: float) -> float:
	var h := t.habits
	var tight := 0.45 if t.anger > 0.5 else 1.0
	return _follow(v, u, gap, h.gap, h.headway * tight * (1.0 + 0.5 * wet), h.pull, h.ease)


## Somebody came out of a side street as if there was no sign. Seen after a moment; then it is up to the brakes.
func _dodge(t: Trip, v: float) -> float:
	var acc := PULL
	for w in trouble:
		var to := (w.at - t.at) * Vector3(1, 0, 1)
		if to.length_squared() > 60.0 * 60.0 or absf(w.at.y - t.at.y) > 2.0:
			continue
		if _boxes(t, w):
			crashes += 1
			crashed.emit(t, w)
			if t.gone:
				return acc
			w.wild = -1.0
			trouble.erase(w)
			return -HARD
		var on := t.turn if not t.piece.turn else t.piece
		if on == null or w.holds.is_empty() or not (on == w.holds[0] or on.crosses.has(w.holds[0])):
			continue
		if time - w.wild < t.habits.react:
			continue
		var ahead := to.dot(t.dir)
		var aside_ := to.dot(Vector3(t.dir.z, 0, -t.dir.x))
		var going := w.dir.dot(Vector3(t.dir.z, 0, -t.dir.x)) * w.v
		if ahead < 1.0 or absf(aside_) > 3.2 and aside_ * going > 0.0:
			continue
		acc = minf(acc, _follow(v, 0.0, maxf(ahead - t.length * 0.5 - 1.4, 0.05)))
	return acc


## Do these two touch? 1.8 m wide.
static func _boxes(a: Trip, b: Trip) -> bool:
	var d := (b.at - a.at) * Vector3(1, 0, 1)
	if d.length_squared() > (a.length + b.length) * (a.length + b.length):
		return false
	for axis: Vector3 in [a.dir, Vector3(-a.dir.z, 0, a.dir.x), b.dir, Vector3(-b.dir.z, 0, b.dir.x)]:
		var reach := 0.0
		for c: Trip in [a, b]:
			reach += absf(axis.dot(c.dir)) * c.length * 0.5 + absf(axis.dot(Vector3(-c.dir.z, 0, c.dir.x))) * 0.9
		if absf(axis.dot(d)) >= reach:
			return false
	return true


## The one in front, on this piece or the next two.
func _behind(t: Trip, v: float) -> float:
	var p := t.piece
	if t.duty == 2 and (t.side > 1.3 or p.turn and t.aside > 0.0):       # between them: only who else is out here
		var least := PULL * 2.1
		for o in on_call:
			if o != t and o.piece == p and o.s > t.s:
				least = minf(least, _follow(v, o.v, o.s - t.s - (o.length + t.length) * 0.5))
		for o in _round:
			if o.piece == p and o.s > t.s:
				least = minf(least, _follow(v, o.v, o.s - t.s - (o.length + t.length) * 0.5))
			elif p.other != null and o.piece == p.other and p.length - o.s > t.s:
				least = minf(least, _follow(v, 0.0, p.length - o.s - t.s - (o.length + t.length) * 0.5 - 3.0))
		return least
	var list: Array[Trip] = _on[p]
	var i := list.find(t)
	while i > 0 and (list[i - 1].legs > 0.0 and t.side > PASSING and p.length - t.s > 16.0 or t.legs > 0.0 and list[i - 1].side > PASSING and list[i - 1].v > v + 1.0 or list[i - 1].rest > 0.0 and t.close or list[i - 1].side > 1.9 and list[i - 1].v < 0.5 and t.side < 0.6):
		i -= 1                         # that one stands: _look_out() goes round it
	var way := p.length - t.s
	var worst := PULL
	for o in _round:                   # coming at us on our side, round something
		if p.other != null and o.piece == p.other and (o.side > 0.6 or o.aside > 0.6) and p.length - o.s > t.s:
			worst = minf(worst, _follow(v, 0.0, p.length - o.s - t.s - (o.length + t.length) * 0.5 - 3.0))
	if i > 0:
		var o := list[i - 1]
		return minf(worst, _keep(t, v, o.v, o.s - o.trail - t.s - (o.length + t.length) * 0.5))
	if t.side > 1.2 and p.other != null and not p.turn:       # out there ourselves, and somebody comes
		for o: Trip in _on[p.other]:
			var free := p.length - o.s - t.s - (o.length + t.length) * 0.5
			if free > -2.0 and free < 45.0:
				worst = minf(worst, _follow(v, 0.0, maxf(free, 0.05)))
	if p.turn:                         # those who turn off elsewhere are still in front at first
		for n in p.from.next:
			if n != p:
				for o: Trip in _on[n]:
					if o.s > t.s and o.s - o.trail - o.length * 0.5 < 11.0:
						worst = minf(worst, _keep(t, v, o.v, o.s - o.trail - t.s - (o.length + t.length) * 0.5))
	if way > 60.0:
		return worst
	if not p.turn:
		# Whoever left this lane just now for another turn still has their tail here.
		for n in p.next:
			var on: Array[Trip] = _on[n]
			if not on.is_empty():
				var o := on[on.size() - 1]
				if n == t.turn or o.s - o.trail - o.length * 0.5 < 11.0:      # as long as it is in front once we are on ours
					worst = minf(worst, _keep(t, v, o.v, way + o.s - o.trail - (o.length + t.length) * 0.5))
	var to: Ways.Piece = p.to if p.turn else (t.turn.to if t.turn != null else null)
	if to != null:
		var on: Array[Trip] = _on[to]
		if not on.is_empty():
			var o := on[on.size() - 1]
			worst = minf(worst, _keep(t, v, o.v, way + (0.0 if p.turn else t.turn.length) + o.s - o.trail - (o.length + t.length) * 0.5))
	return worst


## m/s2 toward something `gap` m ahead that does `u` m/s.
static func _follow(v: float, u: float, gap: float, least: float = GAP, headway: float = HEADWAY, pull: float = PULL, ease_: float = EASE) -> float:
	if gap < 0.15:
		return -HARD if v > 0.05 else 0.0
	var s := least + maxf(v * headway + v * (v - u) / (2.0 * sqrt(pull * ease_)), 0.0)
	return pull * (1.0 - (s / gap) * (s / gap))


## Through the junction now? line: m to it.
func _may_enter(t: Trip, line: float, dt: float) -> bool:
	var p := t.piece
	var turn := t.turn
	if t.duty == 2 or t.siren or t.leaves > time:      # lights and signs don't count, cars already in there do
		for n in p.next:
			if n != turn and int(_held[n]) > 0:
				return false
		return turn.crosses.all(func(c: Ways.Piece) -> bool: return int(_held[c]) == 0)
	for o in on_call:
		for h in o.holds:
			if p.next.has(h):
				return false
	# Not before the one in front has a turn too: what it can't get to use, it would keep from everyone else.
	var row: Array[Trip] = _on[p]
	var i := row.find(t)
	if i > 0 and not row[i - 1].cleared:
		return false
	if t.v < 0.5 and line < 3.5:
		t.stopped += dt
	var h := t.habits
	var all_way := false
	var blinks := false                # red for us, yellow for them
	match p.rule:
		Ways.Rule.SIGNAL:
			match ways.graph.light(p.node, p.edge, time):
				Light.RED:
					t.hold = 0.0
					return false
				Light.YELLOW:
					if t.v * t.v / (2.0 * h.yellow) < line:
						return false
				Light.GREEN:
					t.hold += dt
					if t.stopped > 1.0 and t.hold < h.react * 0.7:
						return false       # wasn't looking
				Light.FLASH_RED:
					all_way = true
					blinks = not ways.graph.out.has(p.node)
				Light.DARK:
					all_way = true
			if all_way and t.stopped < h.halt * 0.6 and t.scared <= 0.0:
				return false
		Ways.Rule.STOP:
			if control != null and not control.stands(p) and not h.at_home(ways.graph.nodes[p.node].pos):
				if not t.blind:
					t.blind = true
					t.saw = rng.randf() < h.look
				return _roll_through(t, line)
			t.blind = false
			if t.stopped < h.halt and t.scared <= 0.0:
				return false
			all_way = p.stops_all
	# Never into a junction it couldn't get out of.
	t.jam = false
	if not _room_beyond(t):
		t.jam = true
		return false
	for c in turn.crosses:
		if int(_held[c]) > 0:
			return false
	if all_way and not _our_go(t):
		return false
	var gap := 4.5 if t.stopped < 15.0 else 2.6
	for c in turn.yields:
		if not _clear(c, gap):
			return false
	if blinks:
		for c in turn.crosses:
			if ways.graph.light(p.node, c.from.edge, time) == Light.FLASH_YELLOW and not _clear(c, gap):
				return false
	return true


func _room_beyond(t: Trip) -> bool:
	var on: Array[Trip] = _on[t.turn.to]
	if on.is_empty():
		return true
	var o := on[on.size() - 1]
	return o.s - o.trail - o.length * 0.5 + o.v * o.v / (2.0 * EASE) >= t.length + t.trail + GAP + GONE


## Everybody has to stop here: whoever did so first goes first. Some don't see it that way.
func _our_go(t: Trip) -> bool:
	if t.stopped > 24.0 or t.habits.turn < 0.5 and t.stopped > 0.8:
		return true
	for q: Ways.Piece in _into.get(t.piece.node, []):
		if q == t.piece:
			continue
		var on: Array[Trip] = _on[q]
		if on.is_empty():
			continue
		var o := on[0]
		if o.cleared or o.jam or o.turn == null or o.stopped <= t.stopped and not (o.stopped == t.stopped and o.id < t.id) or not t.turn.crosses.has(o.turn):
			continue
		return false
	return true


## No sign, and no idea that there should be one: slowly in, with an eye on whoever comes from the right, and maybe on the left.
func _roll_through(t: Trip, line: float) -> bool:
	if line > 5.0 + t.v * 0.5:
		return false
	if not _room_beyond(t):
		return false
	var right := Vector3(-t.dir.z, 0, t.dir.x)
	for c in t.turn.crosses:
		if int(_held[c]) > 0 and not (_on[c] as Array[Trip]).is_empty():
			return false               # somebody is in there right now
		var on: Array[Trip] = _on[c.from]
		if on.is_empty() or on[0].turn != c:
			continue
		var o := on[0]
		var s := (c.from.length - o.s) / maxf(o.v, 3.0)
		var from_right := (o.at - t.at).dot(right) > 0.0
		if s < 2.6 and (from_right or t.saw) and o.stopped <= 0.0:
			return false
	t.wild = time
	if not trouble.has(t):
		trouble.append(t)
	return true


## Nobody who goes first is about to take this turn.
func _clear(c: Ways.Piece, seconds: float) -> bool:
	var on: Array[Trip] = _on[c.from]
	if on.is_empty():
		return true
	var o := on[0]
	if o.turn != c or o.stopped > 0.0:
		return true
	if c.from.rule == Ways.Rule.SIGNAL and ways.graph.light(c.from.node, c.from.edge, time) == Light.RED:
		return true
	return c.from.length - o.s > maxf(o.v, 3.0) * seconds


func _go_on(t: Trip) -> bool:
	var p := t.piece
	var n: Ways.Piece = t.turn if not p.turn else p.to
	if n == null:
		if quays.has(p):               # to the ferry, or it waits here for the next one
			if not bool(sails.call(t)):
				t.s = p.length - 0.01
				t.v = 0.0
				_place(t, 0.0)
			return false
		remove(t)
		return false
	(_on[p] as Array[Trip]).erase(t)
	t.s -= p.length
	t.piece = n
	(_on[n] as Array[Trip]).append(t)
	if n.turn:
		if t.duty != 2:
			t.aside = 0.0
	else:
		_choose(t)
		_plan(t)
	return true


## The turn is free again once the tail is out of it.
func _let_go(t: Trip) -> void:
	while not t.holds.is_empty():
		var h := t.holds[0]
		if t.piece == h or t.piece == h.from or (t.piece == h.to and t.s < t.length * 0.5 + t.trail + GONE):
			return
		_held[h] -= 1
		t.holds.pop_front()
	if t.wild >= 0.0 and t.piece != null and (not t.piece.turn and not t.cleared):
		t.wild = -1.0
		trouble.erase(t)


func _place(t: Trip, dt: float) -> void:
	var here := t.piece.at(t.s)
	var dir: Vector3 = here[1]
	# On two ends of itself: that is how a car goes round a bend.
	var nose := _ahead(t, 1.3)
	var tail := t.piece.at(maxf(t.s - 1.3, 0.0))
	dir = ((nose[0] as Vector3) - (tail[0] as Vector3)).normalized() if t.s > 1.3 else dir.lerp(nose[1], 0.5).normalized()
	t.at = here[0]
	if t.side != t.aside:
		var was := t.side
		var steep := 0.75
		if t.length > 6.0 and t.aside > maxf(t.side, 0.0):      # its tail swings the other way, over whoever is parked there
			steep = minf(steep, (maxf(t.side, 0.0) + 0.6) / (t.length * 0.5))
		t.side = move_toward(t.side, t.aside, minf(maxf(t.v * steep, 0.5 if t.aside < t.side else 0.0), 2.2) * dt)
		if t.v > 0.2 and dt > 0.0:
			dir = (dir + Vector3(dir.z, 0, -dir.x) * (t.side - was) / (t.v * dt)).normalized()
	elif t.side == 0.0 and not _round.is_empty():
		_round.erase(t)
	if t.side != 0.0 or t.hug != 0.0:
		t.at += Vector3(dir.z, 0, -dir.x) * (t.side + t.hug)
	elif t.blink != 0 and t.aside == 0.0:
		t.blink = 0
	if t.habits.sway > 0.0 and not t.piece.turn:
		t.at += Vector3(dir.z, 0, -dir.x) * sin(time * 0.7 + t.id) * t.habits.sway * clampf(t.v * 0.15, 0.0, 1.0)
	if dt > 0.0 and t.v > 0.3:
		t.bend = lerpf(t.bend, Vector2(dir.x, dir.z).angle_to(Vector2(t.dir.x, t.dir.z)) / (t.v * dt), 0.4)
	t.dir = dir
	var w := t.piece.way if t.piece.turn else (t.turn.way if t.turn != null and t.piece.length - t.s < 38.0 else 0)
	t.signals = w if t.side == 0.0 and t.aside == 0.0 else (-1 if t.aside != 0.0 else 1)
	if not t.errand.is_empty() and (t.rest > 0.0 or t.aside == float(t.errand.side)):
		t.signals = 1 if t.errand.kind in ["bus", "park", "cab"] else 2
	elif t.blink != 0:
		t.signals = t.blink


## `m` further on along its way, over the end of the piece if it has to.
func _ahead(t: Trip, m: float) -> Array:
	var p := t.piece
	var s := t.s + m
	var next := t.turn
	for k in 2:
		if s <= p.length:
			break
		var n: Ways.Piece = p.to if p.turn else next
		if n == null:
			break
		s -= p.length
		p = n
	return p.at(minf(s, p.length + 2.0))


# ---------------------------------------------------------------------------------------------------- what is in the way
## People and cars that aren't traffic. Slows for them, honks, and after a while goes round.
func _look_out(t: Trip, v: float, dt: float) -> float:
	var far := v * v / (2.0 * 3.0) + 9.0 + t.length * 0.5
	var near: Array[Thing] = []
	for h in halts:
		if h != t and h.piece == t.piece:
			for o in h.blocks:
				if absf(o.at.x - t.at.x) < far + 6.0 and absf(o.at.z - t.at.z) < far + 6.0:
					near.append(o)
	for o in things:
		if absf(o.at.x - t.at.x) < far + 6.0 and absf(o.at.z - t.at.z) < far + 6.0 and absf(o.at.y - t.at.y) < 2.5:
			near.append(o)
	for o in near:
		if o.bike and t.gives < 0.6 and _splits(t, o):
			t.gives = 1.6
	var hit := _first(t, near, t.aside, far) if not near.is_empty() else []
	if hit.is_empty():
		t.stuck = maxf(t.stuck - dt * 2.0, 0.0)
		if t.aside != 0.0 and t.errand.is_empty() and t.duty != 2 and t.pulled <= 0.0 and t.gives <= 0.0 and t.past <= 0.0 and _first(t, near, 0.0, 16.0).is_empty() and not _beside(t, near) and _lane_free(t):
			t.aside = 0.0
		return PULL
	var o: Thing = hit[1]
	var u := maxf(o.vel.dot(t.dir), 0.0)
	var still := not o.person or near.any(func(x: Thing) -> bool: return not x.person and x.vel.length_squared() < 0.25 and x.at.distance_squared_to(o.at) < 16.0)
	var gap: float = float(hit[0]) - t.length * 0.5 - o.r - (2.6 + maxf(t.length - 4.8, 0.0) * 1.3 if still and u < 0.5 and t.aside == 0.0 else 0.0)      # room to steer out
	if o.player and t.duty == 0 and gap < 14.0 and v < t.piece.speed * 0.6:
		t.anger = minf(t.anger + dt * t.habits.rage * 0.075, 1.2)
		if t.anger > 1.0 and v < 0.5 and u < 0.5 and gap < 9.0:
			t.anger = -1.0
			raged.emit(t, o.id)
	if v < 0.6 and u < 0.6:
		t.stuck += dt
		if t.stuck > t.habits.wait * (0.65 if o.person else 1.0) * (0.4 if t.anger > 0.5 else 1.0) and t.horn < (-6.0 if t.anger < 0.5 else -2.5):
			t.horn = 0.5
			honked.emit(t)
		if t.stuck > (5.0 if t.duty != 2 else 1.2):
			_go_round(t, near)
	return _keep(t, v, u, gap)


## A bike coming up from behind, faster than we are, on the side of the center line.
static func _splits(t: Trip, o: Thing) -> bool:
	var off := o.at - t.at
	var along := off.dot(t.dir)
	var left_ := off.x * t.dir.z - off.z * t.dir.x
	return along < t.length * 0.5 and along > -28.0 and left_ > 0.7 and left_ < 3.6 and o.vel.dot(t.dir) > t.v + 1.0


## The first thing on its path, `side` m left of the line: [m ahead, thing] or [].
func _first(t: Trip, near: Array[Thing], side: float, far: float) -> Array:
	var half := 1.0 if t.legs == 0.0 else 0.45
	var m := 0.0
	while m <= far:
		var p := _ahead(t, m)
		var d: Vector3 = p[1]
		var at: Vector3 = (p[0] as Vector3) + Vector3(d.z, 0, -d.x) * (move_toward(t.side, side, maxf(m - 1.5, 0.0) * 0.75) + t.hug)
		for o in near:
			var off := o.at + o.vel * minf(m / maxf(t.v, 4.0), 1.2) - at
			var along := off.dot(d)
			if absf(along) <= 1.0 and absf(off.x * d.z - off.z * d.x) < half + o.r + 0.2:
				return [m + along, o]
		m += 2.0
	return []


## Nobody of the traffic where it would go back to?
func _lane_free(t: Trip) -> bool:
	if t.side > 0.6:
		for o: Trip in _on[t.piece]:
			if o != t and o.side < 0.6 and absf(o.s - t.s) < t.trail + (o.length + t.length) * 0.5 + 1.5:
				return false
	return true


## Something still next to it, where it would go back to?
func _beside(t: Trip, near: Array[Thing]) -> bool:
	for o in near:
		var off := o.at - t.at
		var on := off.dot(t.dir)
		if on < t.length * 0.5 + o.r + 1.5 and on > -t.length * 0.5 - t.trail - o.r - 1.5 and absf(off.x * t.dir.z - off.z * t.dir.x) < 6.0 and absf(off.y) < 2.5:
			return true
	return false


## Over the center line if nothing comes the other way, or right of it when there is room.
func _go_round(t: Trip, near: Array[Thing]) -> void:
	var p := t.piece
	if p.turn or p.length - t.s < 14.0:
		return
	for to: float in ([p.across * 0.85, -1.3] if t.duty != 2 else [p.across * 0.85, -1.3, 0.0001]):
		if to == 0.0 or not _first(t, near, to, 16.0).is_empty():
			continue
		if to > t.side and _passed_by(t):      # somebody is going round us right now
			continue
		if to > 0.0 and p.other != null:
			var from := p.other.length - t.s
			var free := true
			for o: Trip in _on[p.other]:
				free = free and not (o.s > from - (45.0 if halts.is_empty() else 75.0) and o.s < from + 10.0)
			if not free:
				continue
		t.aside = to
		t.round_ = 4.0
		if to > 0.0 and not _round.has(t):
			_round.append(t)
		t.stuck = 0.0
		t.v = maxf(t.v, 0.4)
		return


