extends "res://tools/tests/test_base.gd"
## Traffic without any cars or players: the pieces of road it uses, that nobody drives into anybody, that it keeps moving
## for an hour, waits for people and goes round what stands in the way, and what it costs.

const Waterfront := preload("res://src/bake/waterfront.gd")
const Graph := preload("res://src/roads/graph.gd")
const Ways := preload("res://src/traffic/ways.gd")
const Habits := preload("res://src/traffic/habits.gd")
const Traffic := preload("res://src/traffic/traffic.gd")
const Models := preload("res://src/vehicles/models.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")

var ways: Ways


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var made: Graph = Waterfront.make("waterfront").graph
	var g: Graph = Graph.from_data(JSON.parse_string(JSON.stringify(made.to_data())))
	check(g.lanes.size() == made.lanes.size() and g.nodes.size() == made.nodes.size(), "the road graph survives being written down")
	var same := true
	for l in g.lanes.size():
		same = same and g.lanes[l].next == made.lanes[l].next and (g.lane_point(l, 5.0)[0] as Vector3).distance_to(made.lane_point(l, 5.0)[0]) < 0.01
	check(same, "lane by lane")
	ways = Ways.new(g)
	_roads()
	_hour()
	_trailers()
	_people()
	_block()
	ways.close()
	done("TRAFFIC")


func _fresh(n: int, p_seed: int) -> Traffic:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var t := Traffic.new(ways, rng)
	t.want = n
	return t


func _roads() -> void:
	var length := 0.0
	var lights := 0
	var stops := 0
	for p in ways.lanes:
		length += p.length
		lights += int(p.rule == Ways.Rule.SIGNAL)
		stops += int(p.rule == Ways.Rule.STOP)
	note("%d lanes, %.1f km, %d turns, %d arms with lights, %d with stop signs, %d ways in" % [ways.lanes.size(), length / 1000.0, ways.turns.size(), lights, stops, ways.mouths.size()])
	check(length > 15000.0 and lights > 50 and stops > 30 and ways.mouths.size() >= 4, "there is a town to drive in")
	var kinks := 0
	for t in ways.turns:
		var a: Vector3 = t.from.at(t.from.length)[0]
		var b: Vector3 = t.to.at(0.0)[0]
		kinks += int(t.pts[0].distance_to(a) > 0.01 or t.pts[t.pts.size() - 1].distance_to(b) > 0.01)
		for k in range(1, t.pts.size() - 1):
			var bad := (t.pts[k] - t.pts[k - 1]).angle_to(t.pts[k + 1] - t.pts[k]) > 0.85
			kinks += int(bad)
	check(kinks == 0, "every turn joins its two lanes smoothly (%d don't)" % kinks)


## An hour. Nobody inside anybody, nobody stands for long, and it comes and goes.
func _hour() -> void:
	var t := _fresh(150, 5)
	t.fill()
	check(t.trips.size() > 120, "%d cars to begin with" % t.trips.size())
	var steps := 3600 * 15
	var touched := 0
	var first := ""
	var longest := 0.0
	var stood: Dictionary = {}
	var run := 0
	var gone := [0]
	var speeds := 0.0
	var count := 0
	t.left.connect(func(_x: Traffic.Trip) -> void: gone[0] += 1)
	var red: Dictionary = {}
	var t0 := Time.get_ticks_msec()
	for n in steps:
		t.step(1.0 / 15.0)
		if n % 8 == 0:
			var grid: Dictionary = {}
			for c in t.trips:
				speeds += c.v
				count += 1
				if c.v < 0.2:
					stood[c.id] = float(stood.get(c.id, 0.0)) + 8.0 / 15.0
					if float(stood[c.id]) > longest:
						longest = stood[c.id]
				else:
					stood.erase(c.id)
				if c.piece.turn and c.piece.from.rule == Ways.Rule.SIGNAL and not red.has(c.id):
					red[c.id] = true
				elif not c.piece.turn:
					red.erase(c.id)
				var key := Vector2i(floori(c.at.x / 8.0), floori(c.at.z / 8.0))
				for dx in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						for o: Traffic.Trip in grid.get(key + Vector2i(dx, dz), []):
							if absf(o.at.y - c.at.y) < 2.0 and _inside(o, c):
								touched += 1
								if first == "":
									first = "%.0f s at %s: %s and %s" % [t.time, c.at, _tell(c), _tell(o)]
				grid.get_or_add(key, []).append(c)
		run += 1
	var took := Time.get_ticks_msec() - t0
	note("an hour in %.0f s: %d left the map, %.1f m/s on average, longest stand %.0f s" % [took / 1000.0, gone[0], speeds / count, longest])
	check(touched == 0, "nobody drove into anybody (%d times; %s)" % [touched, first])
	check(longest < 180.0, "no gridlock: the longest anyone stood is %.0f s" % longest)
	check(speeds / count > 4.0, "it flows")
	check(t.trips.size() > 125 and gone[0] > 150, "cars come and go (%d there, %d left)" % [t.trips.size(), gone[0]])
	# What it costs with a player in the middle of it.
	t.eyes = PackedVector3Array([Vector3(-70, 5, 0)])
	var cost: Array = []
	for n in 900:
		var u := Time.get_ticks_usec()
		t.step(1.0 / 30.0)
		cost.append((Time.get_ticks_usec() - u) / 1000.0)
	cost.sort()
	note("%d cars: %.2f ms a step usually, p95 %.2f" % [t.trips.size(), cost[450], cost[855]])
	check(float(cost[450]) < 3.0, "%.2f ms" % float(cost[450]))


## Twenty minutes in which one in five pulls the longest trailer there is: it folds round the corners without running into
## anybody, and nobody waits for ever.
func _trailers() -> void:
	var t := _fresh(150, 9)
	const LONG := 4.35
	const BACK := 2.55
	const HALF := 2.2 + 0.1            # a pickup from its middle to the ball
	var heels: Dictionary = {}         # trip -> where the axles are
	var n_ := [0, 0]
	t.came.connect(func(c: Traffic.Trip) -> void:
		n_[0] += 1
		if n_[0] % 5 == 0 and c.length < 6.0 and c.legs == 0.0:
			n_[1] += 1
			c.length = 5.0
			c.trail = LONG + BACK + 0.1
			heels[c] = Vector3.INF)
	t.left.connect(func(c: Traffic.Trip) -> void: heels.erase(c))
	t.fill()
	var touched := 0
	var first := ""
	var stood: Dictionary = {}
	var longest := 0.0
	var speeds := 0.0
	var count := 0
	var off := 0.0                     # m the axles cut a corner
	var tight := 0
	var slowest := INF
	for n in 20 * 60 * 15:
		t.step(1.0 / 15.0)
		for c: Traffic.Trip in heels:
			if c.owed == 0.0:
				heels[c] = Towing.heel_after(heels[c], c.at - c.dir * (HALF + 0.3), -c.dir, LONG)
				if c.piece.turn:
					tight += int(c.piece.speed < Traffic.TIGHT)
					slowest = minf(slowest, c.piece.speed)
					var on: Vector3 = c.piece.at(c.piece.nearest(heels[c]))[0]
					if c.s > LONG + HALF:
						off = maxf(off, Vector2(on.x - heels[c].x, on.z - heels[c].z).length())
		if n % 8 != 0:
			continue
		for c in t.trips:
			speeds += c.v
			count += 1
			if c.v < 0.2:
				stood[c.id] = float(stood.get(c.id, 0.0)) + 8.0 / 15.0
				longest = maxf(longest, stood[c.id])
			else:
				stood.erase(c.id)
		for c: Traffic.Trip in heels:
			if heels[c] == Vector3.INF:
				continue
			var box := Traffic.Trip.new()
			box.dir = (c.at - c.dir * (HALF + 0.3) - heels[c]).normalized()
			box.length = 5.7
			box.at = heels[c] - box.dir * (BACK - 5.7 * 0.5)
			for o in t.trips:
				if o != c and absf(o.at.y - c.at.y) < 2.0 and _inside(box, o):
					touched += 1
					if first == "":
						first = "%.0f s at %s: %s and %s" % [t.time, c.at, _tell(c), _tell(o)]
	note("%d with a trailer: %.1f m/s on average, longest stand %.0f s, the axles cut a corner by %.1f m at most, slowest turn %.1f m/s, %d steps in narrow ones" % [n_[1], speeds / count, longest, off, slowest, tight])
	check(n_[1] > 25, "plenty of them")
	check(touched == 0, "no trailer drove into anybody (%d times; %s)" % [touched, first])
	check(longest < 180.0, "no gridlock with them (%.0f s)" % longest)


static func _tell(c: Traffic.Trip) -> String:
	return "%d on %s %d at %.1f of %.1f, %.1f m/s" % [c.id, "turn" if c.piece.turn else "lane", c.piece.id, c.s, c.piece.length, c.v]


## Two boxes, 1.7 m wide, or 0.7 with somebody pedaling.
static func _inside(a: Traffic.Trip, b: Traffic.Trip) -> bool:
	var d := (b.at - a.at) * Vector3(1, 0, 1)
	for axis: Vector3 in [a.dir, Vector3(-a.dir.z, 0, a.dir.x), b.dir, Vector3(-b.dir.z, 0, b.dir.x)]:
		var reach := 0.0
		for c: Traffic.Trip in [a, b]:
			reach += absf(axis.dot(c.dir)) * c.length * 0.5 + absf(axis.dot(Vector3(-c.dir.z, 0, c.dir.x))) * (0.85 if c.legs == 0.0 else 0.35)
		if absf(axis.dot(d)) >= reach:
			return false
	return true


func _lane(from: Vector3) -> Ways.Piece:
	var best: Ways.Piece = null
	for p in ways.lanes:
		if p.length > 80.0 and p.other != null and (best == null or p.pts[0].distance_to(from) < best.pts[0].distance_to(from)):
			best = p
	return best


## Someone stands in the road: it stops short of them, honks, and drives on when they leave.
func _people() -> void:
	var t := _fresh(0, 2)
	var p := _lane(Vector3(50, 13, 100))
	var c := t._start(p, 6.0, 0.0)
	c.habits = Habits.of("normal", t.rng)      # a cautious one waits longer before the horn
	var who := Traffic.Thing.new()
	who.person = true
	who.at = p.at(60.0)[0]
	who.r = 0.35
	t.things = [who]
	t.eyes = PackedVector3Array([who.at])
	var honks := [0]
	t.honked.connect(func(_x: Traffic.Trip) -> void: honks[0] += 1)
	var nearest := INF
	var hard := 0.0
	for n in 30 * 12:
		t.step(1.0 / 30.0)
		nearest = minf(nearest, c.at.distance_to(who.at) - c.length * 0.5)
		hard = minf(hard, c.a)
	check(c.v < 0.1 and nearest > 0.8 and nearest < 6.0, "it stops for someone in the road, %.1f m short" % nearest)
	check(hard > -6.0, "without standing on its nose (%.1f m/s2)" % hard)
	check(honks[0] > 0, "and honks")
	who.at += Vector3(5, 0, 0)
	for n in 30 * 4:
		t.step(1.0 / 30.0)
	check(c.v > 3.0, "and drives on once they're gone")
	# Straight out in front of it: does what it can.
	who.at = c.at + c.dir * 7.0
	var v := c.v
	t.step(1.0 / 30.0)
	t.step(1.0 / 30.0)
	check(c.a < -5.0 and v > 3.0, "it stands on the brakes for someone who jumps out")


## A car left standing in the lane: they go round it, and whoever comes the other way waits.
func _block() -> void:
	var t := _fresh(0, 3)
	var p := _lane(Vector3(50, 13, 100))
	var list: Array = []
	for m: float in [-1.5, 0.0, 1.5]:
		var o := Traffic.Thing.new()
		o.id = 7
		o.at = (p.at(50.0 + m)[0] as Vector3)
		o.r = 0.95
		list.append(o)
	for o: Traffic.Thing in list:
		t.things.append(o)
	t.eyes = PackedVector3Array([p.at(50.0)[0]])
	var a := t._start(p, 26.0, 0.0)
	var b := t._start(p, 6.0, 0.0)
	var c := t._start(p.other, 4.0, 0.0)
	var touched := 0
	var scraped := 0
	var passed := {}
	for n in 30 * 60:
		t.step(1.0 / 30.0)
		for x: Traffic.Trip in [a, b, c]:
			if x.gone:
				continue
			for y: Traffic.Trip in [a, b, c]:
				touched += int(x != y and not y.gone and _inside(x, y))
			for o in t.things:
				var off := o.at - x.at
				scraped += int(absf(off.dot(x.dir)) < x.length * 0.5 and absf(off.dot(Vector3(-x.dir.z, 0, x.dir.x))) < 0.85 + 0.8)
			if x.piece != p and x.piece != p.other:
				passed[x.id] = true
	check(passed.size() == 3, "all three get past a car left in the road (%d)" % passed.size())
	check(touched == 0 and scraped == 0, "without touching it or each other (%d, %d)" % [scraped, touched])
