extends RefCounted
## A car ferry on its timetable (docs/systems/ferry.md): two boats that go back and forth between two landings and pass each
## other on the way. Like the water taxis nothing about them is sent: the tick alone says where they are and whether a span
## is down. src/world/boats.gd moves them and whoever is aboard; which cars come along is src/traffic/crossing.gd's.
##
## A boat never turns round: it has two bows. In its own space -z points from the first landing to the second one, y 0 is the water.

const Sea := preload("res://src/world/sea.gd")
const PATH := "res://data/water/ferries.json"
const THICK := 0.45                # m, the span
const OVER := 0.8                  # m its end lies on the boat's
const FREE := 1.1                  # m it hangs over where the deck will come to lie, while no boat is there
const LIFTS := 3.5                 # s it takes up or down
const ARM := 1.05                  # m over the road, a barrier that is shut
const CABIN := Vector3(9.2, 2.65, 17.0)      # for the passengers, upstairs
const DOOR := 0.85                 # m, half as wide as the way in at both ends of it
const STAIR := 7.0                 # m along, from one deck to the other
const STAIR_WIDE := 1.7
const TABLES: Array[Vector3] = [Vector3(-2.2, 0, -4.6), Vector3(2.2, 0, -4.6), Vector3(-2.2, 0, 4.6), Vector3(2.2, 0, 4.6)]
const MACHINE := Vector3(0.95, 1.85, 0.7)      # with cans, inside beside each door
const PART := 14.0                 # m from the middle where the deck above ends

class Landing:
	var name := ""
	var hinge := Vector3.ZERO      # world: middle of the end of the pier, on the road
	var out := Vector3.RIGHT       # from there to the water
	var node := -1                 # of the road graph
	var down := 0.0                # 0 .. 1, the span
	var tip := 0.0                 # world y of its end
	var span: AnimatableBody3D
	var arm: AnimatableBody3D      # across the road where the pier ends
	var xf := Transform3D.IDENTITY # world, of the span: lies along -z from its hinge

	func right() -> Vector3:
		return out.cross(Vector3.UP)

static var _row: Dictionary = {}

var name := ""
var ends: Array[Landing] = []
var along := Vector3.RIGHT         # from the first landing to the second one
var side := Vector3.BACK           # to its right
var from := Vector3.ZERO           # world, y 0: the middle of a boat at the first landing
var long := 0.0                    # m from there to where it lies at the second one, along it
var aside := 0.0                   # and to the right
var slot := 1.0                    # s from one departure to the next
var goes := 1.0                    # s under way


static func row() -> Dictionary:
	if _row.is_empty():
		_row = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _row


func _init(r: Dictionary = {}) -> void:
	if r.is_empty():
		return
	name = r.name
	for e: Dictionary in r.ends:
		var l := Landing.new()
		l.name = e.name
		l.hinge = Vector3(float(e.x), float(e.y), float(e.z))
		l.out = Vector3(float(e.way), 0.0, 0.0)
		l.node = int(e.node)
		ends.append(l)
	along = ends[0].out
	side = along.cross(Vector3.UP)
	var reach := float(row().span[0]) - OVER + float(row().half[1])
	from = (ends[0].hinge + ends[0].out * reach) * Vector3(1, 0, 1)
	var on := (ends[1].hinge + ends[1].out * reach) * Vector3(1, 0, 1) - from
	long = on.dot(along)
	aside = on.dot(side)
	var top := float(row().top)
	goes = long / top + top / float(row().pull)
	slot = float(row().wait) + goes


# --------------------------------------------------------------------------------------------------------- the timetable
## Where boat k (0 or 1) is: {leg (0 = from the first landing), t (s since it came to a landing), s (m from there), v, wait (s
## it still lies there; under way: until it leaves the next one)}.
func course(k: int, tick: float) -> Dictionary:
	var t := tick * Clock.DT + k * slot
	var leg := posmod(int(floorf(t / slot)), 2)
	t = fposmod(t, slot)
	var top := float(row().top)
	var pull := float(row().pull)
	var wait := float(row().wait)
	var on := t - wait
	var out := {"leg": leg, "t": t, "s": 0.0, "v": 0.0, "wait": maxf(-on, 0.0)}
	if on <= 0.0:
		return out
	out.wait = slot - t + wait
	if on < top / pull:
		out.s = 0.5 * pull * on * on
		out.v = pull * on
	elif on > goes - top / pull:
		out.s = long - 0.5 * pull * (goes - on) * (goes - on)
		out.v = pull * (goes - on)
	else:
		out.s = top * (on - 0.5 * top / pull)
		out.v = top
	return out


## Level, at a tick, and its speed and turn: [Transform3D, m/s, rad/s].
func pose(k: int, tick: float) -> Array:
	var c := course(k, tick)
	var s := float(c.s)
	var first := int(c.leg) == 0
	var way := 1.0 if first else -1.0
	var a := _at(s, first)
	var turn := _lean(s, first)
	var dir := (along * way + side * turn).normalized()
	var ahead := dir * way                 # where its -z points
	var yaw := atan2(-ahead.x, -ahead.z)
	var spin := -way * (_lean(minf(s + 0.5, long), first) - _lean(maxf(s - 0.5, 0.0), first)) / (1.0 + turn * turn) * float(c.v)
	return [Transform3D(Basis(Vector3.UP, yaw), a), dir * float(c.v), spin]


## s m from where it set out: straight out of the landing, over to the right, past the other one and in again.
func _at(s: float, first: bool) -> Vector3:
	var w := s / long if first else 1.0 - s / long
	return from + along * (w * long) + side * (aside * _ease(w) + _bulge(w) * (1.0 if first else -1.0))


## m to its side for each m along.
func _lean(s: float, first: bool) -> float:
	return (_at(minf(s + 1.0, long), first) - _at(maxf(s - 1.0, 0.0), first)).dot(side) / maxf(minf(s + 1.0, long) - maxf(s - 1.0, 0.0), 0.01)


static func _ease(w: float) -> float:
	var x := clampf((w - 0.1) / 0.8, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


static func _bulge(w: float) -> float:
	var x := clampf((w - 0.08) / 0.84, 0.0, 1.0)
	return float(row()["pass"]) * pow(sin(PI * x), 2.0) if x > 0.0 and x < 1.0 else 0.0


## s until a boat leaves that landing next, and whether one lies there: [s, bool].
func due(end: int, tick: float) -> Array:
	var best := INF
	for k in 2:
		var c := course(k, tick)
		if float(c.s) == 0.0 and float(c.v) == 0.0 and int(c.leg) == end:
			return [float(c.wait), true]
		if int(c.leg) != end:
			best = minf(best, float(c.wait) if float(c.s) > 0.0 else float(c.wait) + slot)
	return [best, false]


## Which boat lies at that landing now, -1 = none.
func lies(end: int, tick: float) -> int:
	for k in 2:
		var c := course(k, tick)
		if int(c.leg) == end and float(c.t) <= float(row().wait):
			return k
	return -1


## How far the span is down there, 0 .. 1.
func lowered(end: int, tick: float) -> float:
	var k := lies(end, tick)
	if k < 0:
		return 0.0
	var c := course(k, tick)
	return minf(smoothstep(0.8, float(row().opens), float(c.t)), smoothstep(1.2, 1.2 + LIFTS, float(c.wait)))


## Is it open for whoever wants to get on? shut a little before it leaves; one gets off as long as the span lies.
func boards(end: int, tick: float) -> bool:
	var k := lies(end, tick)
	return k >= 0 and lowered(end, tick) >= 1.0 and float(course(k, tick).wait) > float(row().shuts)


# --------------------------------------------------------------------------------------------------------- what it is made of
## Is that place (in the boat's space) on it?
static func holds(at: Vector3) -> bool:
	var h: Array = row().half
	return absf(at.x) < float(h[0]) + 0.1 and absf(at.z) < float(h[1]) - 0.05 and at.y > float(row().deck) - 0.6 and at.y < 16.0


## [size, place, turn about x, about y] of what one bumps into.
static func solid() -> Array:
	var t := row()
	var x := float(t.half[0])
	var z := float(t.half[1])
	var y := float(t.deck)
	var up := y + float(t.upper)
	var clear := float(t.clear)
	var body := z - float(t.taper)
	var out: Array = [[Vector3(x * 2.0, y + 2.4, body * 2.0), Vector3(0, (y - 2.4) * 0.5, 0)]]
	for e: float in [-1.0, 1.0]:
		out.append([Vector3(float(t.end) * 2.0, 2.6, float(t.taper) + 0.2), Vector3(0, y - 1.3, e * (z - float(t.taper) * 0.5 - 0.1))])
		for n in 3:                    # the shoulders, in steps
			var w := lerpf(x, float(t.end), (n + 0.7) / 3.0)
			out.append([Vector3(w * 2.0, 1.4, float(t.taper) / 3.0), Vector3(0, y - 0.7, e * (body + (n + 0.5) * float(t.taper) / 3.0))])
	# The sides that carry the deck above, and the deck.
	for s: float in [-1.0, 1.0]:
		out.append([Vector3(x - clear, float(t.upper), PART * 2.0), Vector3(s * (x + clear) * 0.5, y + float(t.upper) * 0.5, 0)])
		out.append([Vector3(0.14, 1.1, body - PART), Vector3(s * (x - 0.1), y + 0.55, (body + PART) * 0.5)])
		out.append([Vector3(0.14, 1.1, body - PART), Vector3(s * (x - 0.1), y + 0.55, -(body + PART) * 0.5)])
		for e: float in [-1.0, 1.0]:   # round to the ends
			var a := Vector3(s * (x - 0.1), y + 0.55, e * body)
			var b := Vector3(s * (float(t.end) - 0.1), y + 0.55, e * (z - 0.4))
			out.append([Vector3(0.14, 1.1, a.distance_to(b)), (a + b) * 0.5, 0.0, atan2(b.x - a.x, b.z - a.z)])
		out.append([Vector3(0.12, 1.1, PART * 2.0), Vector3(s * (x - 0.1), up + 0.55, 0)])
	out.append([Vector3(x * 2.0, 0.3, PART * 2.0), Vector3(0, up - 0.15, 0)])
	# Stairs at two corners, across from each other: up toward the middle.
	for e: float in [-1.0, 1.0]:
		var rise := float(t.upper)
		var slope := atan2(rise, STAIR)
		out.append([Vector3(STAIR_WIDE, 0.2, Vector2(STAIR, rise).length()), Vector3(e * stair_x(), y + rise * 0.5 - 0.1, e * (PART + STAIR * 0.5)), e * slope, 0.0])
		out.append([Vector3(0.1, 1.0, Vector2(STAIR, rise).length()), Vector3(e * (stair_x() - STAIR_WIDE * 0.5 - 0.05), y + rise * 0.5 + 0.5, e * (PART + STAIR * 0.5)), e * slope, 0.0])
		var w := x + stair_x() - STAIR_WIDE * 0.5      # the rail across, up to the head of the stairs
		out.append([Vector3(w, 1.1, 0.12), Vector3(e * (stair_x() - STAIR_WIDE * 0.5 - w * 0.5), up + 0.55, e * (PART - 0.06))])
	# The cabin: walls, a door at both ends, a roof one could stand on, and on it the wheelhouse and the funnels.
	for s: float in [-1.0, 1.0]:
		out.append([Vector3(0.12, CABIN.y, CABIN.z), Vector3(s * (CABIN.x * 0.5 - 0.06), up + CABIN.y * 0.5, 0)])
		for k: float in [-1.0, 1.0]:
			var w := CABIN.x * 0.5 - DOOR
			out.append([Vector3(w, CABIN.y, 0.12), Vector3(k * (DOOR + w * 0.5), up + CABIN.y * 0.5, s * (CABIN.z * 0.5 - 0.06))])
		out.append([Vector3(0.62, 0.46, CABIN.z - 5.0), Vector3(s * (CABIN.x * 0.5 - 0.5), up + 0.23, 0)])      # benches under the windows
		out.append([Vector3(3.6, 2.5, 3.0), Vector3(0, up + CABIN.y + 1.35, s * 5.6)])
		out.append([MACHINE, Vector3(s * 2.3, up + MACHINE.y * 0.5, s * (CABIN.z * 0.5 - 0.5))])
	for at in TABLES:
		out.append([Vector3(1.3, 0.76, 0.7), at + Vector3.UP * (up + 0.38)])
		for s: float in [-1.0, 1.0]:
			out.append([Vector3(1.3, 0.46, 0.46), at + Vector3(0, up + 0.23, s * 0.78)])
	out.append([Vector3(1.9, 1.08, 2.6), Vector3(0, up + 0.54, 0)])       # the counter with the coffee
	out.append([Vector3(CABIN.x + 0.8, 0.16, CABIN.z + 1.0), Vector3(0, up + CABIN.y + 0.08, 0)])
	return out


## m from its middle to the middle of the stairs.
static func stair_x() -> float:
	return float(row().half[0]) - 0.2 - STAIR_WIDE * 0.5


## The bar across an end of the boat, in its own space: its middle lies at 0.
static func bar() -> Array:
	return [Vector3(float(row().end) * 2.0 - 0.4, 0.9, 0.16), Vector3(0, 0.55, 0)]


## A span: along -z from its hinge, y 0 = what one drives on.
static func deck_of() -> Array:
	var l := float(row().span[0])
	var w := float(row().span[1])
	var out: Array = [[Vector3(w, THICK, l), Vector3(0, -THICK * 0.5, -l * 0.5)]]
	for k: float in [-1.0, 1.0]:
		out.append([Vector3(0.14, 1.1, l - 1.2), Vector3(k * (w * 0.5 - 0.07), 0.55, -(l - 1.2) * 0.5)])
	return out


# ---------------------------------------------------------------------------------------------------------------- cars
## A place on the way onto a boat at that landing: q m past the hinge (less than 0 = still on the pier), x m to the right of the
## middle for whoever drives aboard. World.
func way_on(end: int, boat: Transform3D, q: float, x: float) -> Vector3:
	var l := ends[end]
	if q <= 0.0:
		return l.hinge + l.out * q + l.right() * x
	var reach := float(row().span[0]) - OVER
	if q < reach:
		return l.xf * Vector3(x, 0.0, -q)
	var s := 1.0 if end == 0 else -1.0      # aboard at the first landing one drives toward -z
	return boat * Vector3(s * x, float(row().deck), s * (float(row().half[1]) - (q - reach)))


## The other way round: where that place on the boat is, on the way aboard at this landing: Vector2(q, x).
func on_way(end: int, at: Vector3) -> Vector2:
	var s := 1.0 if end == 0 else -1.0
	return Vector2(float(row().span[0]) - OVER + float(row().half[1]) - s * at.z, s * at.x)


# --------------------------------------------------------------------------------------------------------- every step
## The spans, for whoever moves them (src/world/boats.gd). y: of the water under the boat that lies there; NAN = none does.
func hang(end: int, tick: float, y: float, tip: float) -> void:
	var l := ends[end]
	l.down = lowered(end, tick)
	var reach := float(row().span[0])
	var free := maxf(Sea.level + float(row().deck) + FREE, l.hinge.y - 1.0)
	l.tip = lerpf(free, (tip if not is_nan(tip) else y + float(row().deck)) + 0.03, l.down) if not is_nan(y) else free
	var slope := asin(clampf((l.tip - l.hinge.y) / reach, -0.5, 0.5))
	l.xf = Transform3D(Basis.looking_at(l.out) * Basis(Vector3.RIGHT, slope), l.hinge)
