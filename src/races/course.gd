extends RefCounted
## One race course on the ground: a row of data/races/courses.json laid over the road graph. The way, the line where it starts, the
## gates along it, and the line a fast driver takes. The same on every machine, so nobody has to be told where a gate is.
## A course only knows places on the map, never numbers of roads: on another map it is another row.

const Graph := preload("res://src/roads/graph.gd")
const Streets := preload("res://src/roads/streets.gd")
const Humps := preload("res://src/roads/humps.gd")
const STEP := 4.0                  # m between two points of the way
const HUMP := 13.0                 # m/s over a speed hump: they fly a little, and hold on
const RUN := 110.0                 # m of road behind the finish of a sprint, to slow down on
const GRID := 46.0                 # m from its first point to the line: that is where everybody stands before it starts
const GATE := 300.0                # m between two gates, at most
const WIDE := 15.0                 # m from the middle of one that still count
const BEND := 0.55                 # rad within BENDS m that make a corner
const BENDS := 5                   # points
const SMOOTH := 260                # rounds of straightening the line
const PARKED := 3.2                # m at each side of a street where cars stand, and half of our own
const BARE := 1.6                  # the same where nobody parks

class Gate:
	var at := Vector3.ZERO
	var dir := Vector3.FORWARD     # the way one drives through it
	var next := Vector3.FORWARD    # and on from there
	var s := 0.0                   # m along the way

var id := ""
var row: Dictionary = {}
var loop := false
var laps := 1
var way := PackedVector3Array()    # the middle of the road, STEP m apart, from the first car of the grid on. A loop ends where it began
var room := PackedFloat32Array()   # m to each side of it a car's middle may go
var humps := PackedInt32Array()    # points of the way with a speed hump
var length := 0.0                  # of one lap, or all of it
var gates: Array[Gate] = []        # in order; the last one of a loop is the line, of a sprint the finish
var line := PackedVector3Array()   # the fast way round. Empty until refine()


## null: this map doesn't have those roads.
static func make(g: Graph, id_: String, row_: Dictionary) -> RefCounted:
	var c := new()
	c.id = id_
	c.row = row_
	c.loop = String(row_.kind) == "circuit"
	c.laps = int(row_.get("laps", 1))
	return c if c._lay(g) else null


func _lay(g: Graph) -> bool:
	var via: Array = (row.get("via", []) as Array).duplicate()
	if loop and not via.is_empty():
		via.append(via[0])
	var raw := PackedVector3Array()
	var heading := Vector3.ZERO
	for q: Array in row.get("points", []):      # drawn by hand, or taken from a real road
		raw.append(Vector3(float(q[0]), float(q[2]), float(q[1])))
	for i in via.size() - 1 if raw.is_empty() else 0:
		var a := _ground(g, via[i])
		var b := _ground(g, via[i + 1])
		if a == Vector3.INF or b == Vector3.INF:
			return false
		var part := Streets.way(g, a, b, heading)
		if part.size() < 2 or Graph.length_of(part) > a.distance_to(b) * 2.5 + 60.0:
			return false
		for p in part:
			if raw.is_empty() or raw[-1].distance_to(p) > 0.5:
				raw.append(p)
		heading = (raw[-1] - raw[-2]) * Vector3(1, 0, 1) if raw.size() > 1 else Vector3.ZERO
	way = _even(raw, loop)
	if way.size() < 30:
		return false
	length = (way.size() - (0 if loop else 1)) * STEP
	for p in way:
		var on := Streets.nearest(g, p)
		if on.is_empty():
			return false
		var e := g.edges[int(on.edge)]
		var one: bool = e.get("oneway", false)
		for h: float in e.get("humps", []):
			if (Humps.spot(e, h)[0] as Vector3).distance_squared_to(p) < STEP * STEP * 0.6:
				humps.append(room.size())
		room.append(maxf(float(e.width) * 0.5 - (BARE if one or String(e.deck) != "" else PARKED), 0.6))
	_set_gates()
	return true


static func _ground(g: Graph, at: Array) -> Vector3:
	var on := Streets.nearest(g, Vector3(float(at[0]), float(at[2]) if at.size() > 2 else 0.0, float(at[1])))
	return on.at if not on.is_empty() and Vector2(on.at.x - float(at[0]), on.at.z - float(at[1])).length() < 12.0 else Vector3.INF


static func _even(raw: PackedVector3Array, loop_: bool) -> PackedVector3Array:
	var total := Graph.length_of(raw)
	var n := maxi(roundi(total / STEP), 1)
	var out := PackedVector3Array()
	var k := 0
	var run := 0.0
	for i in n + (0 if loop_ else 1):
		var s := minf(i * total / n, total - 0.001)
		while k < raw.size() - 2 and run + raw[k].distance_to(raw[k + 1]) < s:
			run += raw[k].distance_to(raw[k + 1])
			k += 1
		out.append(raw[k].lerp(raw[k + 1], clampf((s - run) / maxf(raw[k].distance_to(raw[k + 1]), 0.001), 0.0, 1.0)))
	return out


## Behind every corner, on long stretches in between, and at the line.
func _set_gates() -> void:
	var n := way.size()
	var last := GRID
	var end := length + GRID if loop else length - RUN
	var i := int(GRID / STEP) + BENDS
	while i * STEP < end - 45.0:
		if absf(_turn(i, BENDS)) > BEND:
			while (i + 1) * STEP < end and absf(_turn(i + 1, BENDS)) >= absf(_turn(i, BENDS)):
				i += 1
			var s := (i + 5) * STEP
			if s < end - 45.0:
				_put_between(last, s)
				last = s
			i += BENDS + 5
		i += 1
	_put_between(last, end)
	for k in gates.size():
		var to := gates[(k + 1) % gates.size()]
		gates[k].next = ((to.at - gates[k].at) * Vector3(1, 0, 1)).normalized() if k < gates.size() - 1 or loop else gates[k].dir
	assert(n > 0)


func _put_between(from: float, to: float) -> void:
	var n := maxi(ceili((to - from) / GATE), 1)
	for k in n:
		var x := Gate.new()
		x.s = from + (to - from) * (k + 1) / n
		x.at = at(x.s)
		x.dir = dir(x.s)
		gates.append(x)


## rad it turns within k points of the i-th, + to the left.
func _turn(i: int, k: int) -> float:
	var a := _p(i) - _p(i - k)
	var b := _p(i + k) - _p(i)
	return Vector2(a.x, -a.z).angle_to(Vector2(b.x, -b.z))


func _p(i: int) -> Vector3:
	return way[posmod(i, way.size())] if loop else way[clampi(i, 0, way.size() - 1)]


func at(s: float) -> Vector3:
	return along(way, s)


## A point of the way, or of the fast line, s m along the way.
func along(list: PackedVector3Array, s: float) -> Vector3:
	var x := s / STEP
	var i := floori(x)
	if loop:
		return list[posmod(i, list.size())].lerp(list[posmod(i + 1, list.size())], x - i)
	i = clampi(i, 0, list.size() - 2)
	return list[i].lerp(list[i + 1], clampf(x - i, 0.0, 1.0))


func dir(s: float) -> Vector3:
	return ((at(s + 2.0) - at(s - 2.0)) * Vector3(1, 0, 1)).normalized() if loop or s > 2.0 and s < length - 2.0 else ((at(clampf(s, 3.0, length - 3.0) + 2.0) - at(clampf(s, 3.0, length - 3.0) - 2.0)) * Vector3(1, 0, 1)).normalized()


## m to each side of the middle there is room for.
func room_at(s: float) -> float:
	var i := roundi(s / STEP)
	return room[posmod(i, room.size()) if loop else clampi(i, 0, room.size() - 1)]


## m along the way of whoever stands there, close to s: a loop that crosses itself has two answers. from the start: s = GRID.
## On a loop it goes on growing, lap after lap. list: the way or the fast line, whose points are numbered alike.
func near(from: Vector3, s: float, most := 48.0, list := way) -> float:
	var best := s
	var least := INF
	var k := roundi(s / STEP)
	for i in range(k - int(most * 0.5 / STEP), k + int(most / STEP)):
		if not loop and (i < 0 or i >= way.size() - 1):
			continue
		var a := list[posmod(i, list.size())]
		var b := list[posmod(i + 1, list.size())]
		var u := Vector2(b.x - a.x, b.z - a.z)
		var t := clampf(Vector2(from.x - a.x, from.z - a.z).dot(u) / maxf(u.length_squared(), 0.001), 0.0, 1.0)
		var d := Vector2(a.x + u.x * t - from.x, a.z + u.y * t - from.z).length_squared()
		if d < least:
			least = d
			best = (i + t) * STEP
	return best


## m somebody is off the way, where gate n is the next: from the gate before it on.
func astray(n: int, from: Vector3) -> float:
	var k := n % gates.size()
	var a := gates[k - 1].s if k > 0 else (0.0 if n == 0 or not loop else GRID)
	var least := INF
	var s := a - 40.0
	while s < gates[k].s + 40.0:
		least = minf(least, at(s).distance_squared_to(from))
		s += STEP * 3.0
	return sqrt(least)


## The point m further along the fast line than s, and which way that runs there.
func ahead_on(s: float, m: float) -> Array:
	var i := floori(s / STEP)
	var at_ := along(line, s)
	for k in 40:
		var b := _l(i + 1 + k)
		var d := at_.distance_to(b)
		if d >= m and d > 0.01 or not loop and i + 1 + k >= line.size() - 1:
			return [at_.lerp(b, minf(m / maxf(d, 0.01), 1.0)), ((_l(i + 2 + k) - _l(i + k)) * Vector3(1, 0, 1)).normalized(), (i + 1 + k) * STEP]
		m -= d
		at_ = b
	return [at_, dir(s), s]


func _l(i: int) -> Vector3:
	return line[posmod(i, line.size())] if loop else line[clampi(i, 0, line.size() - 1)]


## The line everybody starts at.
func start() -> Vector3:
	return at(GRID)


## Where the k-th of the others stands before the start: at the curb on the right, the first right behind the line.
func slot(k: int, edge: float) -> Transform3D:
	var s := GRID - 4.0 - k * 8.0
	var d := dir(s)
	return Transform3D(Basis.looking_at(d), at(s) + d.cross(Vector3.UP) * edge)


## Half the road at the line.
func edge_at(g: Graph, s: float) -> float:
	return float(g.edges[int(Streets.nearest(g, at(s)).edge)].width) * 0.5


## m all of it takes.
func total() -> float:
	return length * laps if loop else gates[-1].s - GRID


## Gates to pass until it is over.
func count() -> int:
	return gates.size() * laps


func gate(n: int) -> Gate:
	return gates[n % gates.size()]


## Did whoever went from a to b go through it? Backwards doesn't count.
static func passes(x: Gate, a: Vector3, b: Vector3) -> bool:
	var was := (a - x.at).dot(x.dir)
	var now := (b - x.at).dot(x.dir)
	if was > 0.0 or now <= 0.0 or now - was > 40.0:
		return false
	var off := a.lerp(b, -was / maxf(now - was, 0.001)) - x.at
	return Vector2(off.x, off.z).length() < WIDE and absf(off.y) < 6.0


## m still to go for somebody whose next gate is number n: who is ahead goes by that.
func still(n: int, from: Vector3) -> float:
	if n >= count():
		return 0.0
	var x := gate(n)
	var after := 0.0
	var k := n % gates.size()
	after = gates[-1].s - gates[k].s + (count() - 1 - n) / gates.size() * length
	return after + Vector2(from.x - x.at.x, from.z - x.at.z).length()


## The way from the gate before number n on to the end of the lap, for the map.
func ahead(n: int, from: Vector3) -> PackedVector3Array:
	if n >= count():
		return PackedVector3Array()
	var k := n % gates.size()
	var s := gates[k].s - from.distance_to(gates[k].at) if k > 0 else maxf(gates[0].s - from.distance_to(gates[0].at), GRID)
	var out := PackedVector3Array([from])
	s = maxf(s, 0.0) + STEP * 2.0
	while s < gates[-1].s:
		out.append(at(s))
		s += STEP * 3.0
	out.append(gates[-1].at)
	return out


# ------------------------------------------------------------------------------------------------------------- the fast line
## Works out `line`. Takes a moment and touches nothing but this, so any thread may do it.
func refine() -> void:
	var n := way.size()
	var flat := PackedVector2Array()
	for p in way:
		flat.append(Vector2(p.x, p.z))
	var move := PackedByteArray()          # only near corners is there anything to gain
	move.resize(n)
	for i in n:
		if absf(_turn(i, 3)) > 0.04:
			for k in range(-14, 15):
				if loop or i + k > 1 and i + k < n - 2:
					move[posmod(i + k, n)] = 1
	var who := PackedInt32Array()
	for i in n:
		if move[i] == 1:
			who.append(i)
	var x := flat.duplicate()
	for turn in SMOOTH:
		var bends := turn > 30         # first a short way, then a round one
		for odd in 2:
			for i in who:
				if i % 2 != odd:
					continue
				var a := x[posmod(i - 1, n)]
				var b := x[posmod(i + 1, n)]
				var to := (a + b) * 0.5
				if bends:
					to = to + (to - (x[posmod(i - 2, n)] + x[posmod(i + 2, n)]) * 0.5) / 3.0
				to = x[i] + (to - x[i]) * 0.9
				# Never closer to a curb than there is room for.
				var least := INF
				var on := to
				for k in range(-3, 3):
					var q := Geometry2D.get_closest_point_to_segment(to, flat[posmod(i + k, n)], flat[posmod(i + k + 1, n)])
					var d := q.distance_squared_to(to)
					if d < least:
						least = d
						on = q
				if least > room[i] * room[i]:
					to = on + (to - on).normalized() * room[i]
				x[i] = to
	var out := PackedVector3Array()
	for i in n:
		out.append(Vector3(x[i].x, way[i].y, x[i].y))
	line = out


## m/s one can go at every point of the line: grip = m/s2 sideways, stop = m/s2 on the brakes.
func pace(grip: float, stop: float, top: float) -> PackedFloat32Array:
	var n := line.size()
	var v := PackedFloat32Array()
	v.resize(n)
	var bends := PackedFloat32Array()
	bends.resize(n)
	for i in n:
		var a := line[posmod(i - 2, n)] if loop else line[maxi(i - 2, 0)]
		var b := line[i]
		var c := line[posmod(i + 2, n)] if loop else line[mini(i + 2, n - 1)]
		var u := Vector2(b.x - a.x, b.z - a.z)
		var w := Vector2(c.x - b.x, c.z - b.z)
		var bend := absf(u.angle_to(w)) / maxf((u.length() + w.length()) * 0.5, 0.5) if u.length() > 0.1 and w.length() > 0.1 else 0.0
		bends[i] = bend
		v[i] = minf(sqrt(grip / maxf(bend, 0.0001)), top)
	for h in humps:
		v[h] = minf(v[h], HUMP)
	for turn in 2 if loop else 1:
		for k in range(n - 1, -1, -1):
			var j := (k + 1) % n
			if loop or k < n - 1:
				# What the tires do sideways they can't do for the brakes.
				var share := minf(v[j] * v[j] * maxf(bends[j], bends[k]) / grip, 0.96)
				v[k] = minf(v[k], sqrt(v[j] * v[j] + 2.0 * stop * sqrt(1.0 - share * share) * STEP))
	return v
