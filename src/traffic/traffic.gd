extends RefCounted
## Everyone who drives about town: where they are on which piece of road, and what they do there. Plain numbers, no cars and
## no physics: src/traffic/town.gd gives each a car. Runs on the host alone, and just as well without any player.
##
## Keeping distance is the intelligent driver model. A junction is entered only once a turn through it has been given, and
## nobody gets one that crosses somebody else's, so two of these never touch.

const Ways := preload("res://src/traffic/ways.gd")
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
const FEW := 10                    # steps a second for those nobody is near

class Trip:
	var id := 0
	var model := ""
	var color := 0
	var length := 4.4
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
	var duty := 0                  # 1 the police on patrol, 2 with lights: src/police/police.gd's
	var path := PackedInt32Array() # lanes it takes, for those who know where they are going
	var goal := -1.0               # m along the last of them where it stops, -1: it drives on
	var round_ := 0.0              # s it still goes round something its own way, with lights
	var gives := 0.0               # s it keeps right for a bike that comes past between the lanes
	var pulled := 0.0              # s it stays over to the right for someone with lights
	var told: Array = []           # [tick, at, velocity, heading, turn rate, flags]: src/traffic/town.gd's

class Thing:                       # what isn't traffic and can be in the way
	var id := 0
	var at := Vector3.ZERO
	var vel := Vector3.ZERO
	var r := 0.5
	var person := false
	var bike := false              # with someone on it who would like to get by

signal came(t: Trip)
signal left(t: Trip)
signal honked(t: Trip)
signal arrived(t: Trip)              # it stands at its goal

var ways: Ways
var rng: RandomNumberGenerator
var trips: Array[Trip] = []
var things: Array[Thing] = []
var want := 0
var pace := 1.0                    # times that in this weather
var time := 0.0                    # s, what the lights go by
var eyes := PackedVector3Array()   # where players are
var _on: Dictionary = {}           # piece -> its trips, the first in front
var _held: Dictionary = {}         # turn -> how many have it
var _next_id := 1
var _bag: Array = []
var keeps := Callable()            # (Trip) -> bool: somebody still needs that one
var on_call: Array[Trip] = []       # those with lights on
var _round: Array[Trip] = []       # those over the center line
var _spawn := 0.0
var _beat := 0
var big := false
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
		_on[p] = [] as Array[Trip]
	for p in ways.turns:
		_on[p] = [] as Array[Trip]
		_held[p] = 0
	big = sum > BIG
	var models: Dictionary = Ways.table().models
	for id: String in models:
		for n in roundi(float(models[id]) * 2.0):
			_bag.append(id)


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
	if (i > 0 and list[i - 1].s - s < 12.0) or (i < list.size() and s - list[i].s < 14.0 + list[i].v * 1.5):
		return null
	var t := Trip.new()
	t.id = _next_id
	_next_id += 1
	t.model = _bag[rng.randi() % _bag.size()] if model == "" else model
	t.color = rng.randi() % (Models.row(t.model).colors as Array).size() if color < 0 else color
	var shape: Dictionary = Models.row(t.model).shape
	t.length = float(shape.back) - float(shape.nose)
	t.mood = rng.randf_range(0.82, 1.12)
	t.piece = p
	t.s = s
	t.v = p.speed * 0.7
	_choose(t)
	_place(t, 0.0)
	list.insert(i, t)
	trips.append(t)
	came.emit(t)
	return t


func _choose(t: Trip) -> void:
	t.turn = null
	t.cleared = false
	t.stopped = 0.0
	var k := t.path.find(t.piece.lane) if not t.path.is_empty() else -1
	if k >= 0 and k + 1 < t.path.size():
		for n in t.piece.next:
			if n.to.lane == t.path[k + 1]:
				t.turn = n
				return
	var sum := 0.0
	for n in t.piece.next:
		sum += _like(n)
	var x := rng.randf() * sum
	for n in t.piece.next:
		x -= _like(n)
		t.turn = n
		if x <= 0.0:
			break


static func _like(n: Ways.Piece) -> float:
	return n.to.mind * (3.0 if n.way == 0 else 1.0)


## Host: lights on or off, and where to. path: lanes from the one it is on; goal: m along the last, -1 to keep driving.
func send(t: Trip, duty: int, path: PackedInt32Array, goal: float = -1.0) -> void:
	t.duty = duty
	t.path = path
	t.goal = goal
	if duty == 2 and not on_call.has(t):
		on_call.append(t)
	elif duty != 2:
		on_call.erase(t)
	if not t.cleared and not t.piece.turn:
		_choose(t)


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
	on_call.erase(t)
	_round.erase(t)
	left.emit(t)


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
		if o.duty != 2 and o.s > t.s - 4.0 - (999.0 if t.piece.turn else 0.0) and o.s < t.s + 60.0:
			o.pulled = 1.2
	if p.other != null and not t.piece.turn:
		var from := p.length - t.s
		for o: Trip in _on[p.other]:
			if o.duty != 2 and o.s > from - 50.0 and o.s < from + 5.0:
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


func _move(t: Trip, dt: float) -> void:
	var p := t.piece
	var v := t.v
	var rush := 1.35 if t.scared > 0.0 else 1.0
	t.scared -= dt
	t.horn -= dt
	var on_way := t.duty == 2
	var top := p.speed * t.mood * rush * pace
	if on_way:
		top = p.speed * (1.3 if p.turn else 1.75)
		t.round_ -= dt
		if t.round_ <= 0.0:
			t.aside = _middle(t)
	elif t.pulled > 0.0:
		t.pulled -= dt
		if not p.turn and t.aside <= 0.0:
			t.aside = -0.45 if t.pulled > 0.0 else 0.0
			top = minf(top, 2.2)
	elif t.gives > 0.0:
		t.gives -= dt
		if not p.turn and t.aside <= 0.0:
			t.aside = -0.42 if t.gives > 0.0 else 0.0
	# Slower for the turn that comes.
	var left_ := p.length - t.s
	if not p.turn and t.turn != null and t.turn.speed < top:
		top = minf(top, sqrt(t.turn.speed * t.turn.speed * (rush if not on_way else 1.7) + 2.0 * (1.8 if not on_way else 3.4) * maxf(left_, 0.0)))
	var acc := PULL * (1.0 - pow(v / maxf(top, 0.5), 4.0)) if v <= top else -minf((v - top) * 1.5, EASE)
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
	if not p.turn and t.turn != null:
		var line := left_ - t.length * 0.5 - 0.3
		if not t.cleared and line < v * v / (2.0 * EASE) + (28.0 if on_way else 10.0):
			t.cleared = _may_enter(t, line, dt)
			if t.cleared:
				t.holds.append(t.turn)
				_held[t.turn] += 1
		if not t.cleared:
			acc = minf(acc, _follow(v, 0.0, maxf(line + GAP - 0.2, 0.05)))
	if t.close and not things.is_empty() or t.side != 0.0 or t.aside != 0.0:
		acc = minf(acc, _look_out(t, v, dt))
	elif t.stuck > 0.0:
		t.stuck = 0.0
	acc = clampf(acc, -HARD, PULL * (rush if not on_way else 2.1))
	t.a = acc
	t.v = maxf(v + acc * dt, 0.0)
	t.s += (v + t.v) * 0.5 * dt
	while t.s >= t.piece.length:
		if not _go_on(t):
			return
	_let_go(t)
	_place(t, dt)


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
	if i > 0:
		var o := list[i - 1]
		return _follow(v, o.v, o.s - t.s - (o.length + t.length) * 0.5)
	var way := p.length - t.s
	var worst := PULL
	for o in _round:                   # coming at us on our side, round something
		if p.other != null and o.piece == p.other and p.length - o.s > t.s:
			worst = minf(worst, _follow(v, 0.0, p.length - o.s - t.s - (o.length + t.length) * 0.5 - 3.0))
	if way > 60.0:
		return worst
	if not p.turn:
		# Whoever left this lane just now for another turn still has their tail here.
		for n in p.next:
			var on: Array[Trip] = _on[n]
			if not on.is_empty():
				var o := on[on.size() - 1]
				if n == t.turn or o.s < o.length + 2.0:
					worst = minf(worst, _follow(v, o.v, way + o.s - (o.length + t.length) * 0.5))
	var to: Ways.Piece = p.to if p.turn else (t.turn.to if t.turn != null else null)
	if to != null:
		var on: Array[Trip] = _on[to]
		if not on.is_empty():
			var o := on[on.size() - 1]
			worst = minf(worst, _follow(v, o.v, way + (0.0 if p.turn else t.turn.length) + o.s - (o.length + t.length) * 0.5))
	return worst


## m/s2 toward something `gap` m ahead that does `u` m/s.
static func _follow(v: float, u: float, gap: float) -> float:
	if gap < 0.15:
		return -HARD if v > 0.05 else 0.0
	var s := GAP + maxf(v * HEADWAY + v * (v - u) / (2.0 * sqrt(PULL * EASE)), 0.0)
	return PULL * (1.0 - (s / gap) * (s / gap))


## Through the junction now? line: m to it.
func _may_enter(t: Trip, line: float, dt: float) -> bool:
	var p := t.piece
	var turn := t.turn
	if t.duty == 2:                    # lights and signs don't count, cars already in there do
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
	match p.rule:
		Ways.Rule.SIGNAL:
			var light := ways.graph.light(p.node, p.edge, time)
			if light == Ways.Graph.Light.RED or (light == Ways.Graph.Light.YELLOW and t.v * t.v / (2.0 * 3.4) < line):
				return false
		Ways.Rule.STOP:
			if t.stopped < 0.5 and t.scared <= 0.0:
				return false
	# Never into a junction it couldn't get out of.
	var on: Array[Trip] = _on[turn.to]
	if not on.is_empty():
		var o := on[on.size() - 1]
		if o.s - o.length * 0.5 + o.v * o.v / (2.0 * EASE) < t.length + GAP + GONE:
			return false
	for c in turn.crosses:
		if int(_held[c]) > 0:
			return false
	var gap := 4.5 if t.stopped < 15.0 else 2.6
	for c in turn.yields:
		if not _clear(c, gap):
			return false
	return true


## Nobody who goes first is about to take this turn.
func _clear(c: Ways.Piece, seconds: float) -> bool:
	var on: Array[Trip] = _on[c.from]
	if on.is_empty():
		return true
	var o := on[0]
	if o.turn != c or o.stopped > 0.0:
		return true
	if c.from.rule == Ways.Rule.SIGNAL and ways.graph.light(c.from.node, c.from.edge, time) == Ways.Graph.Light.RED:
		return true
	return c.from.length - o.s > maxf(o.v, 3.0) * seconds


func _go_on(t: Trip) -> bool:
	var p := t.piece
	var n: Ways.Piece = t.turn if not p.turn else p.to
	if n == null:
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
	return true


## The turn is free again once the tail is out of it.
func _let_go(t: Trip) -> void:
	while not t.holds.is_empty():
		var h := t.holds[0]
		if t.piece == h or t.piece == h.from or (t.piece == h.to and t.s < t.length * 0.5 + GONE):
			return
		_held[h] -= 1
		t.holds.pop_front()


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
		t.side = move_toward(t.side, t.aside, minf(t.v * 0.75, 2.2) * dt)
		if t.v > 0.2 and dt > 0.0:
			dir = (dir + Vector3(dir.z, 0, -dir.x) * (t.side - was) / (t.v * dt)).normalized()
	elif t.side == 0.0 and not _round.is_empty():
		_round.erase(t)
	if t.side != 0.0:
		t.at += Vector3(dir.z, 0, -dir.x) * t.side
	if dt > 0.0 and t.v > 0.3:
		t.bend = lerpf(t.bend, Vector2(dir.x, dir.z).angle_to(Vector2(t.dir.x, t.dir.z)) / (t.v * dt), 0.4)
	t.dir = dir
	var w := t.piece.way if t.piece.turn else (t.turn.way if t.turn != null and t.piece.length - t.s < 38.0 else 0)
	t.signals = w if t.side == 0.0 and t.aside == 0.0 else (-1 if t.aside != 0.0 else 1)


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
	for o in things:
		if absf(o.at.x - t.at.x) < far + 6.0 and absf(o.at.z - t.at.z) < far + 6.0 and absf(o.at.y - t.at.y) < 2.5:
			near.append(o)
	for o in near:
		if o.bike and t.gives < 0.6 and _splits(t, o):
			t.gives = 1.6
	var hit := _first(t, near, t.aside, far) if not near.is_empty() else []
	if hit.is_empty():
		t.stuck = maxf(t.stuck - dt * 2.0, 0.0)
		if t.aside != 0.0 and t.duty != 2 and t.pulled <= 0.0 and t.gives <= 0.0 and _first(t, near, 0.0, 16.0).is_empty() and not _beside(t, near):
			t.aside = 0.0
		return PULL
	var o: Thing = hit[1]
	var u := maxf(o.vel.dot(t.dir), 0.0)
	var gap: float = float(hit[0]) - t.length * 0.5 - o.r - (2.6 if not o.person and u < 0.5 and t.aside == 0.0 else 0.0)      # room to steer out
	if v < 0.6 and u < 0.6:
		t.stuck += dt
		if t.stuck > (2.2 if o.person else 3.5) and t.horn < -6.0:
			t.horn = 0.5
			honked.emit(t)
		if t.stuck > (5.0 if t.duty != 2 else 1.2):
			_go_round(t, near)
	return _follow(v, u, gap)


## A bike coming up from behind, faster than we are, on the side of the center line.
static func _splits(t: Trip, o: Thing) -> bool:
	var off := o.at - t.at
	var along := off.dot(t.dir)
	var left_ := off.x * t.dir.z - off.z * t.dir.x
	return along < t.length * 0.5 and along > -28.0 and left_ > 0.7 and left_ < 3.6 and o.vel.dot(t.dir) > t.v + 1.0


## The first thing on its path, `side` m left of the line: [m ahead, thing] or [].
func _first(t: Trip, near: Array[Thing], side: float, far: float) -> Array:
	var half := 1.0
	var m := 0.0
	while m <= far:
		var p := _ahead(t, m)
		var d: Vector3 = p[1]
		var at: Vector3 = (p[0] as Vector3) + Vector3(d.z, 0, -d.x) * move_toward(t.side, side, maxf(m - 1.5, 0.0) * 0.75)
		for o in near:
			var off := o.at + o.vel * minf(m / maxf(t.v, 4.0), 1.2) - at
			var along := off.dot(d)
			if absf(along) <= 1.0 and absf(off.x * d.z - off.z * d.x) < half + o.r + 0.2:
				return [m + along, o]
		m += 2.0
	return []


## Something still next to it, where it would go back to?
func _beside(t: Trip, near: Array[Thing]) -> bool:
	for o in near:
		var off := o.at - t.at
		if absf(off.dot(t.dir)) < t.length * 0.5 + o.r + 1.5:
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
		if to > 0.0 and p.other != null:
			var from := p.other.length - t.s
			var free := true
			for o: Trip in _on[p.other]:
				free = free and not (o.s > from - 45.0 and o.s < from + 10.0)
			if not free:
				continue
		t.aside = to
		t.round_ = 4.0
		if to > 0.0 and not _round.has(t):
			_round.append(t)
		t.stuck = 0.0
		t.v = maxf(t.v, 0.4)
		return


