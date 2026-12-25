extends RefCounted
## People and the bus. Whoever is on foot near a stop with a long way to go waits there when one comes, gets on and turns up
## at the stop nearest to where they are going. Whoever is out of sight and going somewhere near the stop gets off. So nobody
## is made up for it: they are residents on their way, and the bus is quicker. Host only, src/pop/residents.gd runs it.
## docs/systems/residents.md

const Town := preload("res://src/traffic/town.gd")
const Traffic := Town.Traffic
const Body := preload("res://src/actors/body.gd")
const Days := preload("res://src/pop/days.gd")
const SEEN := 95.0                 # m from a player where it is worth it
const HIDDEN := 75.0               # m from any player where somebody can come and go unseen
const WALKS := 34.0                # m they walk back to a stop
const WORTH := 130.0               # m still to go, for the bus to be worth it
const MOST := 3                    # get on at one stop, and get off
const APART := 1.1                 # s between two of them
const HOLDS := 11.0                # s a driver waits for somebody who is nearly there
const DOOR := Vector3(1.75, 0, -3.71)      # of the bus, seen from its middle: the curb in front of its door

class Halt:
	var trip: Traffic.Trip
	var door := Vector3.ZERO
	var dir := Vector3.FORWARD
	var on: Array = []             # Life, on their way to the door
	var to: Dictionary = {}        # Life -> the stop they want
	var off := 0                   # still to get off
	var t := 0.6                   # s until the next one goes through it
	var held := 0.0

var residents: Node
var stats := {"on": 0, "off": 0}
var _halts: Dictionary = {}        # Trip -> Halt
var _waits: Dictionary = {}        # Life -> Halt


func _init(p_residents: Node) -> void:
	residents = p_residents


## Somebody who has come to where they were going: is that a stop? Then they stand there.
func waits(l: RefCounted) -> bool:
	if not _waits.has(l):
		return false
	if not l.fled or l.scared > 0.0:
		_forget(l)
		return false
	var h: Halt = _waits[l]
	l.vel = Vector3.ZERO
	l.yaw = lerp_angle(l.yaw, atan2(h.dir.x, h.dir.z) if h.trip.rest <= 0.0 else atan2(l.at.x - h.trip.at.x, l.at.z - h.trip.at.z), 0.12)      # looking down the street
	l.look = l.yaw
	return true


func step(dt: float) -> void:
	var traffic: Traffic = residents.town.traffic
	for p: Traffic.Ways.Piece in traffic.bus_stops:
		for t: Traffic.Trip in traffic._on[p]:
			if not _halts.has(t) and t.errand.get("kind", "") == "bus" and not t.gone:
				_open(t)
	for t: Traffic.Trip in _halts.keys():
		var h: Halt = _halts[t]
		if t.gone or t.errand.get("kind", "") != "bus":
			for l: RefCounted in h.on.duplicate():       # it left without them: on foot, then
				_forget(l)
			_halts.erase(t)
		elif t.rest > 0.0:
			_doors(h, dt)


func _forget(l: RefCounted) -> void:
	(_waits[l] as Halt).on.erase(l)
	_waits.erase(l)


func _away(at: Vector3) -> float:
	var out := 9999.0
	for b: Body in residents.players.bodies.values():
		out = minf(out, b.at().distance_to(at))
	return out


## A bus means to stop: who takes it, and who is in it?
func _open(t: Traffic.Trip) -> void:
	var p: Traffic.Ways.Piece = t.errand.piece
	var at := p.at(float(t.errand.s))
	if _away(at[0]) > SEEN:
		return
	var h := Halt.new()
	h.trip = t
	h.dir = (at[1] * Vector3(1, 0, 1)).normalized()
	h.door = at[0] + h.dir.cross(Vector3.UP) * -float(t.errand.side) + Basis(h.dir.cross(Vector3.UP), Vector3.UP, -h.dir) * DOOR
	_halts[t] = h
	var dice: RandomNumberGenerator = Game.state.rng.stream("riders")
	h.off = dice.randi_range(0, MOST)
	var right := h.dir.cross(Vector3.UP)
	for l: RefCounted in residents.close.values():
		if h.on.size() >= MOST:
			break
		var gap: Vector3 = l.at - h.door
		# On this sidewalk: no climbing over cars for it.
		if not _walks(l) or gap.length() > WALKS or gap.dot(right) < -0.4 or gap.dot(right) > 4.5 or _to_go(l, l.at) < WORTH:
			continue
		var to := _stop_for(l, h.door)
		if to == Vector3.INF:
			continue
		h.to[l] = to
		h.on.append(l)
		_waits[l] = h
		var spot := h.door + h.dir * (0.9 * (h.on.size() - 1)) + right * 0.5
		residents._follow(l, PackedVector3Array([l.at, Vector3(spot.x, l.at.y, spot.z)]), PackedInt64Array(), PackedVector3Array())
		l.fled = true                  # not to the next step


func _walks(l: RefCounted) -> bool:
	return l.mode == residents.M.WALK and l.due == 0 and not l.fled and l.scared <= 0.0 and l.held <= 0.0 and l.nook.is_empty() and l.pts.size() > 1 \
		and not _waits.has(l) and not residents.with_dog(l) and l.plan[l.k].act != Days.Act.MEET


func _to_go(l: RefCounted, from: Vector3) -> float:
	return from.distance_to(l.pts[-1])


## The stop nearest to where they are going, if that helps and nobody watches them come out of nowhere.
func _stop_for(l: RefCounted, here: Vector3) -> Vector3:
	var out := Vector3.INF
	var least := _to_go(l, here) * 0.6
	var stops: Dictionary = residents.town.traffic.bus_stops
	for p: Traffic.Ways.Piece in stops:
		for s: float in stops[p]:
			var at: Vector3 = p.at(s)[0]
			var d := at.distance_to(l.pts[-1])
			if d < least and _away(at) > HIDDEN:
				least = d
				out = at
	return out


## It stands there. First they get off, then on.
func _doors(h: Halt, dt: float) -> void:
	h.t -= dt
	if h.off > 0 and h.t <= 0.0:
		h.off -= 1
		h.t = APART
		if not _get_off(h):
			h.off = 0
	if h.off > 0:
		h.trip.rest = maxf(h.trip.rest, 1.5)
		return
	for l: RefCounted in h.on.duplicate():
		if not _waits.has(l):
			continue
		if not l.fled or l.scared > 0.0 or l.mode != residents.M.WALK:
			_forget(l)
		elif l.at.distance_to(h.door) < 3.4 and h.t <= 0.0:
			h.t = APART
			_get_on(l, h)
	if not h.on.is_empty() and h.held < HOLDS:
		h.held += dt
		h.trip.rest = maxf(h.trip.rest, 1.0)


func _get_on(l: RefCounted, h: Halt) -> void:
	_forget(l)
	l.fled = false
	stats.on += 1
	_put(l, h.to[l])


## Somebody on their way to near here, out of sight, was on it all along.
func _get_off(h: Halt) -> bool:
	var best: RefCounted = null
	var least := 160.0
	for l: RefCounted in residents.out.values():
		if not residents.close.has(l.one.id) and _walks(l) and _to_go(l, h.door) < least and _to_go(l, l.at) > _to_go(l, h.door) + 30.0 and _away(l.at) > HIDDEN:
			best = l
			least = _to_go(l, h.door)
	if best == null:
		return false
	stats.off += 1
	_put(best, h.door + Vector3.UP * 0.05)
	best.yaw = atan2(-h.dir.cross(Vector3.UP).x, -h.dir.cross(Vector3.UP).z)
	return true


func _put(l: RefCounted, at: Vector3) -> void:
	residents._vanish(l)
	l.at = at
	residents._set_out(l)              # where they were going is in their plan
