extends Node
## The storm drains under some avenues (places.json `sewers`, worked out by src/bake/sewers.gd): one long tunnel each, with a
## manhole in every block and a chamber under every crossing. The same on every machine; nothing about them is sent or saved.
## How high the water runs follows from how wet the streets are. Looks: src/view/sewer_view.gd. docs/systems/sewers.md

const Origin := preload("res://src/world/origin.gd")
const Outfall := preload("res://src/world/outfall.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const DEEP := 3.5                  # m from the street down to the walkways
const HALF := 1.6                  # m from the middle to a wall
const HIGH := 2.3                  # m over the walkways, in the middle
const SPRING := 1.45               # m up where the wall turns into the vault
const GUTTER := 0.62               # m half the channel
const LOW := 0.34                  # m the channel is lower than the walkways
const WALL := 0.2
const STUB := 2.0                  # m half a chamber is long
const ARM := 4.4                   # m from the middle to the bars in a chamber's arms
const LAMPS := 21.0                # m from lamp to lamp
const PIECE := 40.0                # m a view piece is long
const GAP := 1.16                  # m wide, a door into a basement (`doors` of a row),
const LINTEL := 2.12               #   and how high
const PUSH := 2.4                  # m/s the water takes one along at its highest

static var hold := NAN             # tests and pictures: how full the streets' puddles are taken to be, 0 to 1

var world: Origin
var weather: Object = null         # src/world/weather.gd
var list: Array = []               # rows of places.json: name, x, y (the walkway), street (its height), stops [[z, name], ...], lids [[z, side], ...],
                                   #   doors [{z, side, long: m of the passage behind it, id: whose basement, knob}, ...],
                                   #   mouth {z, top} where it opens on the sea (src/world/outfall.gd)
var _bodies: Array[StaticBody3D] = []


func setup(p_world: Origin, rows: Array) -> void:
	world = p_world
	list = rows


func _ready() -> void:
	for r: Dictionary in list:
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		b.set_meta(&"material", "concrete")
		b.set_meta(&"surface", "concrete")
		for x: Array in solids(r):
			var c := CollisionShape3D.new()
			var s := BoxShape3D.new()
			s.size = x[0]
			c.shape = s
			c.position = x[1]
			b.add_child(c)
		_bodies.append(b)
		world.add_child(b)
	_place()
	world.shifted.connect(func(_by: Vector3) -> void: _place())


func _place() -> void:
	for i in list.size():
		_bodies[i].position = world.from_world(float(list[i].x), float(list[i].y), mid(list[i]))


static func z0(r: Dictionary) -> float:
	return float(r.stops[0][0]) - STUB


static func z1(r: Dictionary) -> float:
	return float(r.mouth.z) if r.has("mouth") else float(r.stops[-1][0]) + STUB


static func mid(r: Dictionary) -> float:
	return (z0(r) + z1(r)) * 0.5


## [size, place] of everything one can run into, from the middle of the tunnel at the height of its walkways.
static func solids(r: Dictionary) -> Array:
	var out: Array = []
	var o := mid(r)
	var span := func(a: float, b: float, x0: float, x1: float, y0: float, y1: float) -> void:
		out.append([Vector3(x1 - x0, y1 - y0, b - a), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (a + b) * 0.5 - o)])
	var stops: Array = r.stops
	for k in stops.size() + int(r.has("mouth")):
		var out_ := k == stops.size()      # on to the opening
		var z := float(stops[k][0]) if not out_ else z1(r) + STUB
		var parts: Array = [[z - STUB, z + STUB, true]] if not out_ else []
		if k > 0:
			# Long boxes make bad neighbors for small feet: pieces of a hundred meters.
			var a := float(stops[k - 1][0]) + STUB
			var n := ceili((z - STUB - a) / 100.0)
			var from := a
			for i in n:
				var to := lerpf(a, z - STUB, float(i + 1) / n)
				if i < n - 1:
					for d: Dictionary in r.get("doors", []):      # not in the middle of a door
						if absf(float(d.z) - to) < GAP:
							to = float(d.z) + GAP
				parts.append([from, to, false])
				from = to
		for p: Array in parts:
			var wide := ARM if p[2] else HALF
			span.call(p[0], p[1], -GUTTER, GUTTER, -LOW - 0.2, -LOW)
			span.call(p[0], p[1], -wide - WALL, wide + WALL, HIGH, HIGH + 0.25)
			for side: float in [-1.0, 1.0]:
				span.call(p[0], p[1], minf(side * GUTTER, side * wide), maxf(side * GUTTER, side * wide), -LOW - 0.2, 0.0)
				var x0 := minf(side * wide, side * (wide + WALL))
				var x1 := maxf(side * wide, side * (wide + WALL))
				var from: float = p[0]
				for d: Dictionary in doors_in(r, p[0], p[1], side) if not p[2] else []:
					span.call(from, float(d.z) - GAP * 0.5, x0, x1, -LOW - 0.2, HIGH)
					from = float(d.z) + GAP * 0.5
					span.call(float(d.z) - GAP * 0.5, from, x0, x1, -LOW - 0.2, 0.0)
					span.call(float(d.z) - GAP * 0.5, from, x0, x1, LINTEL, HIGH)
				span.call(from, p[1], x0, x1, -LOW - 0.2, HIGH)
				if p[2]:
					for end: float in [-1.0, 1.0]:
						span.call(z + end * STUB - WALL * 0.5, z + end * STUB + WALL * 0.5, minf(side * HALF, side * ARM), maxf(side * HALF, side * ARM), -0.1, HIGH)
	for end: float in [z0(r), z1(r)] if not r.has("mouth") else [z0(r)]:
		span.call(end - WALL * 0.5, end + WALL * 0.5, -HALF, HALF, -LOW - 0.2, HIGH)
	return out


## Which one somebody stands in, -1 = none. World coordinates, feet or eyes.
func at(p: Vector3) -> int:
	for i in list.size():
		var r: Dictionary = list[i]
		if p.y > float(r.y) - 0.7 and p.y < float(r.y) + HIGH + 0.2 and absf(p.x - float(r.x)) < ARM and p.z > z0(r) and p.z < z1(r):
			return i
	return -1


## On whose stairs, ledge or float somebody stands, where it comes out over the water, -1 = none.
func outside(p: Vector3) -> int:
	for i in list.size():
		if Outfall.on(list[i], p):
			return i
	return -1


## The doors into basements between two places along it, on one side, in order.
static func doors_in(r: Dictionary, a: float, b: float, side: float) -> Array:
	var out: Array = (r.get("doors", []) as Array).filter(func(d: Dictionary) -> bool: return float(d.side) * side > 0.0 and float(d.z) >= a and float(d.z) < b)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.z < y.z)
	return out


## Which one the passage somebody stands in leads to, -1 = they stand in none.
func beside(p: Vector3) -> int:
	for i in list.size():
		var r: Dictionary = list[i]
		if p.y < float(r.y) - 0.5 or p.y > float(r.y) + 3.4 or absf(p.x - float(r.x)) > 22.0:
			continue
		for d: Dictionary in r.get("doors", []):
			var past := (p.x - float(r.x)) * float(d.side) - HALF
			if absf(p.z - float(d.z)) < 0.75 and past > -0.1 and past < float(d.long):
				return i
	return -1


## The manhole within `reach` of a point on the street: [row, number of the lid], [] = none.
func lid(p: Vector3, reach: float) -> Array:
	for i in list.size():
		var r: Dictionary = list[i]
		if absf(p.x - float(r.x)) > reach + HALF:
			continue
		for k in (r.lids as Array).size():
			if hole(r, k).distance_to(Vector3(p.x, float(r.street), p.z)) < reach:
				return [i, k]
	return []


## The middle of a manhole, on the street.
static func hole(r: Dictionary, k: int) -> Vector3:
	return Vector3(float(r.x) + float(r.lids[k][1]) * (HALF - 0.45), float(r.street), float(r.lids[k][0]))


## Where one stands down there with that manhole's ladder in reach.
static func foot(r: Dictionary, k: int) -> Vector3:
	return Vector3(float(r.x) + float(r.lids[k][1]) * (HALF - 0.45), float(r.y), float(r.lids[k][0]))


## The manhole closest to a point along the tunnel.
static func near(r: Dictionary, z: float) -> int:
	var best := 0
	for k in (r.lids as Array).size():
		if absf(float(r.lids[k][0]) - z) < absf(float(r.lids[best][0]) - z):
			best = k
	return best


## m/s the water takes along whoever stands in the channel. A trickle doesn't; after hours of rain it runs with them.
## v: how fast they move. It throws whoever it brings along out over the ledge at the shore, but one can walk across there.
func push(p: Vector3, v: Vector3 = Vector3.ZERO) -> Vector3:
	if list.is_empty() or p.y > 60.0:
		return Vector3.ZERO
	var d := depth()
	if d < 0.12:
		return Vector3.ZERO
	var i := at(p)
	if i < 0:                          # through the ledge at the shore, and over its edge
		i = outside(p)
		if i >= 0 and (p.z > float(list[i].mouth.z) + Outfall.OUT + 0.5 or v.z < 1.2):
			return Vector3.ZERO
	if i < 0 or p.y > float(list[i].y) - 0.1 or absf(p.x - float(list[i].x)) > GUTTER:
		return Vector3.ZERO
	return Vector3(0, 0, PUSH * smoothstep(0.12, LOW, d))


## Where a lamp hangs, in the world: high on one wall, after a while on the other.
static func lamp(r: Dictionary, k: int) -> Vector3:
	return Vector3(float(r.x) + (1.0 if k / 4 % 2 == 0 else -1.0) * 1.18, float(r.y) + 1.82, z0(r) + 6.0 + k * LAMPS)


## 0 .. 1 like Senses.lit(), -1 where no drain is: close to a lamp that works, or in the dark between two dead ones.
func light(p: Vector3) -> float:
	var i := at(p)
	if i < 0:
		return -1.0
	var r: Dictionary = list[i]
	var d := absf(float(r.stops[stop(r, p.z)][0]) - p.z)
	if r.has("mouth"):                 # by day light comes in from there
		d = minf(d, float(r.mouth.z) - p.z + 9.0 * (1.0 - (float(weather.bright) if weather != null else 1.0)))
	var k0 := roundi((p.z - 6.0 - z0(r)) / LAMPS)
	for k in range(maxi(k0 - 1, 0), k0 + 2):
		if burns(r, k) and lamp(r, k).z < z1(r):
			d = minf(d, absf(lamp(r, k).z - p.z))
	return maxf(0.03, 0.75 * (1.0 - smoothstep(4.0, 13.0, d)))


## m the water stands over the bottom of the channel: a trickle, or up to the walkways and over them after hours of rain.
static func depth() -> float:
	return lerpf(0.07, LOW + 0.05, smoothstep(0.25, 1.0, Underfoot.pools if is_nan(hold) else hold))


## Where in the block of that manhole a brick is loose: [side, z], [] = nowhere. src/items/stashes.gd
static func brick(r: Dictionary, k: int) -> Array:
	var h := hash([int(float(r.x) * 10.0), k, "brick"])
	return [] if h % 2 == 0 else [1.0 if h / 2 % 2 == 0 else -1.0, float(r.lids[k][0]) + float(h / 4 % 34) - 17.0]


## Is this lamp one that still works? Every machine says the same.
static func burns(r: Dictionary, k: int) -> bool:
	return posmod(hash([int(float(r.x) * 10.0), k]), 10) < 6


## Does somebody have a bed in this chamber? In which of its arms: -1 or 1, 0 = no. Every machine says the same.
static func camp(r: Dictionary, k: int) -> int:
	var h := hash([int(float(r.x) * 10.0), k, "camp"])
	var side := 1 if h / 16 % 2 == 0 else -1
	return side if h % 16 < 3 or k == (r.stops as Array).size() / 2 else 0


## The chamber closest to a point: its number in `stops`.
static func stop(r: Dictionary, z: float) -> int:
	var best := 0
	for k in (r.stops as Array).size():
		if absf(float(r.stops[k][0]) - z) < absf(float(r.stops[best][0]) - z):
			best = k
	return best
