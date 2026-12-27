extends Node
## Boats on a timetable. The water taxis (data/water/taxis.json): two that go from dock to dock and back all day and night. The car
## ferries, where a map has a crossing: src/world/ferry.gd says where they are. Nothing about any of them is sent: that comes from
## the tick alone, so they lie in the same place on every machine. What is said here about taxis holds for both, but where `line` is asked.
##
## Whoever is on one goes along (carry). Their speed is then measured against the deck, and what the host and a client tell each
## other about them is a place on the boat (Body.snapshot), or they would never agree while it moves. What others see of
## somebody on board is a moment old, and the boat isn't: brought() puts that right. docs/systems/water.md

const Sea := preload("res://src/world/sea.gd")
const Origin := preload("res://src/world/origin.gd")
const Docks := preload("res://src/world/docks.gd")
const Ferry := preload("res://src/world/ferry.gd")
const Cost := preload("res://src/core/cost.gd")
const PATH := "res://data/water/taxis.json"
const HALF := Vector2(3.4, 11.0)   # m, of the hull: half its beam, half its length
const DECK := 1.0                  # m over the water
const CABIN := Vector3(4.0, 2.4, 9.0)
const DOOR := 0.8                  # m either way of the middle: the gap in the rail
const RAMP := 1.75                 # m long
const UP := PI * 0.5 - 0.04
const LOWERS := 3.0                # s
const RAISES := 4.0
const STEP := 1.0 / 60.0

class Boat:
	var k := 0
	var name := ""
	var y := 0.0                   # of the water under it, smoothed
	var tilt := Vector2.ZERO       # radians: nose up, right side up
	var xf := Transform3D.IDENTITY # world; y 0 of the boat is the water
	var flat := Transform3D.IDENTITY   # the same without the waves
	var vel := Vector3.ZERO        # m/s
	var spin := 0.0                # rad/s
	var hull: StaticBody3D
	var ramps: Array[StaticBody3D] = []      # left, right; of a ferry the bars across its ends, the one toward the second landing first
	var line: Ferry = null         # a car ferry, and which of the two it is
	var nth := 0
	var half := HALF

	func bodies() -> Array:
		return [hull] + ramps

	## Is that place, in its own space, on it?
	func bears(at: Vector3) -> bool:
		if line != null:
			return Ferry.holds(at)
		return absf(at.x) < half.x + 0.1 and absf(at.z) < half.y + 0.1 and at.y > 0.35 and at.y < 8.5

	## m/s of the deck at a place in the world.
	func vel_at(p: Vector3) -> Vector3:
		var r := p - xf.origin
		return vel + Vector3(r.z, 0.0, -r.x) * spin

static var fleet: Array[Boat] = [] # the taxis first; empty: none on this map
static var lines: Array[Ferry] = []
static var row: Dictionary = {}
static var _legs: Array = []       # [z from, z to, x of the lane, m long]
static var _slot := 1.0            # s from one departure to the next

var world: Origin
var docks: Docks
var players: Node                  # src/actors/players.gd
var clock := 0.0                   # ticks, smooth: Clock counts them in bunches
var _wake := 0
var _across: Array[AnimatableBody3D] = []      # the spans at the landings and the arms in front of them
var _still := false                # the bodies stand still for physics until they have their new places


func setup(p_world: Origin, p_docks: Docks, p_players: Node) -> void:
	world = p_world
	docks = p_docks
	players = p_players
	fleet = []
	lines = []
	plan()
	var calls := (row.stops as Array).all(func(z: float) -> bool: return dock(z) != null)
	for k in (row.names as Array).size() if calls else 0:
		var b := Boat.new()
		b.k = k
		b.name = row.names[k]
		b.hull = _body(solid())
		b.ramps.append(_body([ramp()]))
		b.ramps.append(_body([ramp()]))
		fleet.append(b)
	for r: Dictionary in players.spots.data.get("crossings", []) if players != null else []:
		_line(Ferry.new(r), r.vessels)


func _line(f: Ferry, names: Array) -> void:
	lines.append(f)
	for n in 2:
		var b := Boat.new()
		b.k = fleet.size()
		b.name = names[n]
		b.line = f
		b.nth = n
		b.half = Vector2(float(Ferry.row().half[0]), float(Ferry.row().half[1]))
		b.hull = _body(Ferry.solid())
		b.ramps.append(_body([Ferry.bar()]))
		b.ramps.append(_body([Ferry.bar()]))
		fleet.append(b)
	for l in f.ends:
		l.span = _body(Ferry.deck_of())
		l.arm = _body([[Vector3(float(Ferry.row().span[1]), 0.5, 0.16), Vector3.ZERO]])
		_across.append_array([l.span, l.arm])


## Just the taxis.
static func taxis() -> Array[Boat]:
	return fleet.filter(func(b: Boat) -> bool: return b.line == null)


static func plan() -> void:
	row = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_legs = []
	var stops: Array = row.stops
	var longest := 0.0
	for i in (stops.size() - 1) * 2:
		var on := i < stops.size() - 1
		var a := float(stops[i if on else (stops.size() - 1) * 2 - i]) + float(row.side) * _off()
		var b := float(stops[i + 1 if on else (stops.size() - 1) * 2 - i - 1]) + float(row.side) * _off()
		var x := float((row.lanes as Array)[0 if b < a else 1])
		var bend := float(row.bend)
		var long := 2.0 * (float(row.berth) - x - bend) + PI * bend + absf(b - a) - 2.0 * bend
		_legs.append([a, b, x, long])
		longest = maxf(longest, long)
	_slot = float(row.wait) + longest / float(row.top) + float(row.top) / float(row.pull)


## From the middle of the float to the middle of the boat, z.
static func _off() -> float:
	return 1.5 + 1.45 + HALF.x


## The dock at this z, or null.
func dock(z: float) -> Docks.Dock:
	for d in docks.list:
		if absf(d.mid.z - z) < 0.1:
			return d
	return null


# --------------------------------------------------------------------------------------------------------- the timetable
## Where boat k is by the timetable: {leg, t (s since it came to the dock), s (m from there), v, wait (s it still lies there)}.
static func course(k: int, tick: float) -> Dictionary:
	if k < fleet.size() and fleet[k].line != null:
		return fleet[k].line.course(fleet[k].nth, tick)
	var t := tick * Clock.DT + k * _slot
	var leg := int(floorf(t / _slot)) % _legs.size()
	t = fposmod(t, _slot)
	var long: float = _legs[leg][3]
	var top := float(row.top)
	var pull := float(row.pull)
	var goes := long / top + top / pull
	var out := {"leg": leg, "t": t, "s": 0.0, "v": 0.0, "wait": maxf(float(row.wait) - t, 0.0)}
	var on := t - float(row.wait)
	if on <= 0.0:
		return out
	if on >= goes:                     # there already
		out.s = long
		out.wait = _slot - t + float(row.wait)
	elif on < top / pull:
		out.s = 0.5 * pull * on * on
		out.v = pull * on
	elif on > goes - top / pull:
		out.s = long - 0.5 * pull * (goes - on) * (goes - on)
		out.v = pull * (goes - on)
	else:
		out.s = top * (on - 0.5 * top / pull)
		out.v = top
	return out


## s until a boat lies at the dock at z next, 0 = one does.
static func due(z: float, tick: float) -> float:
	var best := INF
	for b in taxis():
		var c := course(b.k, tick)
		var leg: int = c.leg
		if absf(_stop_z(leg) - z) < 0.1 and float(c.wait) > 0.0 and float(c.s) == 0.0:
			return 0.0
		for i in _legs.size():
			if absf(_stop_z((leg + i + 1) % _legs.size()) - z) < 0.1:
				var there: float = _legs[(leg + i) % _legs.size()][3]
				var goes := there / float(row.top) + float(row.top) / float(row.pull) + float(row.wait)
				best = minf(best, maxf(i * _slot + goes - float(c.t), 0.0))
				break
	return best


static func _stop_z(leg: int) -> float:
	return float(_legs[leg][0]) - float(row.side) * _off()


## Level, at a tick, and its speed and turn: [Transform3D, m/s, rad/s]. It has two bows and never turns round at a dock:
## out of it goes first what came in last.
static func pose(k: int, tick: float) -> Array:
	if k < fleet.size() and fleet[k].line != null:
		return fleet[k].line.pose(fleet[k].nth, tick)
	var c := course(k, tick)
	var l: Array = _legs[c.leg]
	var s := float(c.s)
	var bend := float(row.bend)
	var berth := float(row.berth)
	var x: float = l[2]
	var way := signf(float(l[1]) - float(l[0]))
	var out := berth - x - bend        # m straight out of the dock
	var arc := PI * 0.5 * bend
	var mid := absf(float(l[1]) - float(l[0])) - 2.0 * bend
	var at := Vector3.ZERO
	var a := 0.0                       # turned from west toward the way, 0 .. PI
	var spin := 0.0
	if s < out:
		at = Vector3(berth - s, 0.0, l[0])
	elif s < out + arc:
		a = (s - out) / bend
		spin = float(c.v) / bend
		at = Vector3(x + bend - sin(a) * bend, 0.0, float(l[0]) + way * bend * (1.0 - cos(a)))
	elif s < out + arc + mid:
		a = PI * 0.5
		at = Vector3(x, 0.0, float(l[0]) + way * (bend + s - out - arc))
	elif s < out + arc * 2.0 + mid:
		var u := (s - out - arc - mid) / bend
		a = PI * 0.5 + u
		spin = float(c.v) / bend
		at = Vector3(x + bend - cos(u) * bend, 0.0, float(l[1]) - way * bend * (1.0 - sin(u)))
	else:
		a = PI
		at = Vector3(x + bend + (s - out - arc * 2.0 - mid), 0.0, l[1])
	var dir := Vector3(-cos(a), 0.0, sin(a) * way)
	var yaw := atan2(-dir.x, -dir.z) + (PI if int(c.leg) % 2 == 1 else 0.0)
	return [Transform3D(Basis(Vector3.UP, yaw), at), dir * float(c.v), -spin * way]


## How far the ramp is down, 0 .. 1.
static func lowered(k: int, tick: float) -> float:
	var c := course(k, tick)
	if float(c.s) > 0.0:
		return 0.0
	return minf(smoothstep(0.5, LOWERS, float(c.t)), smoothstep(1.0, RAISES, float(c.wait)))


# ------------------------------------------------------------------------------------------------------------- on board
## [size, place] of what one bumps into. The nose is at -z, and so is the other one at +z.
static func solid() -> Array:
	var x := HALF.x
	var z := HALF.y
	var out: Array = [[Vector3(x * 2.0, 1.9, 16.0), Vector3(0, DECK - 0.95, 0)],
		[Vector3(CABIN.x, CABIN.y, CABIN.z), Vector3(0, DECK + CABIN.y * 0.5, 0)],
		[Vector3(CABIN.x + 0.7, 0.14, CABIN.z + 0.9), Vector3(0, DECK + CABIN.y + 0.07, 0)],
		[Vector3(2.6, 1.9, 2.8), Vector3(0, DECK + CABIN.y + 1.08, 0)]]
	for k: float in [-1.0, 1.0]:
		out.append([Vector3(4.6, 1.7, 3.2), Vector3(0, DECK - 0.85, k * (z - 1.6))])
		for e: float in [-1.0, 1.0]:   # rails beside the gaps, round the bows, and a bench each
			var long := 8.0 - DOOR
			out.append([Vector3(0.12, 1.05, long), Vector3(k * (x - 0.08), DECK + 0.52, e * (DOOR + long * 0.5))])
			out.append([Vector3(0.12, 1.05, 3.4), Vector3(k * 2.72, DECK + 0.52, e * (z - 1.55)), -k * e * 0.4])
			out.append([Vector3(1.9, 1.7, 2.6), Vector3(k * 2.1, DECK - 0.85, e * (z - 1.9)), -k * e * 0.4])
		out.append([Vector3(4.3, 1.05, 0.12), Vector3(0, DECK + 0.52, k * (z - 0.1))])
		out.append([Vector3(3.0, 0.46, 0.5), Vector3(0, DECK + 0.23, k * (CABIN.z * 0.5 + 0.42))])
	return out


## Lies along +x from its hinge.
static func ramp() -> Array:
	return [Vector3(RAMP, 0.08, DOOR * 2.0 - 0.04), Vector3(RAMP * 0.5, -0.04, 0)]


static func _body(boxes: Array) -> StaticBody3D:
	var b := AnimatableBody3D.new()      # whose speed the physics know at every point, so what lies on it goes along
	b.sync_to_physics = false
	b.set_meta(&"material", "sheet_metal")
	for x: Array in boxes:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = x[0]
		c.shape = s
		c.position = x[1]
		if x.size() > 2:
			c.rotation = Vector3(0, x[2], 0) if x.size() == 3 else Vector3(x[2], x[3], 0)
		b.add_child(c)
	return b


static func holds(at: Vector3) -> bool:
	return absf(at.x) < HALF.x + 0.1 and absf(at.z) < HALF.y + 0.1 and at.y > 0.35 and at.y < 8.5


## The middle of the nearest float: for whoever leaves the game on board, and comes back when it has long sailed.
func ashore(p: Vector3) -> Vector3:
	var out := p
	var least := INF
	for z: float in row.stops:
		var d := dock(z)
		if d != null and p.distance_to(d.mid) < least:
			least = p.distance_to(d.mid)
			out = Vector3(d.mid.x, d.y + 0.1, d.mid.z)
	for f in lines:
		for l in f.ends:
			if p.distance_to(l.hinge) < least:
				least = p.distance_to(l.hinge)
				out = l.hinge - l.out * 14.0 - l.right() * 6.0 + Vector3.UP * 0.25
	return out


## The boat somebody is on, by its number, or null.
static func of(aboard: int) -> Boat:
	return fleet[aboard - 1] if aboard > 0 and aboard <= fleet.size() else null


## Somebody was seen at p at that tick. If that was on a boat: the same place on it as it lies now.
static func brought(p: Vector3, tick: float) -> Vector3:
	var on := deck_at(p, tick)
	if on.is_empty():
		return p
	var b: Boat = on[0]
	var at := b.flat * (on[1] as Vector3)
	return Vector3(at.x, p.y, at.z)


## [the boat that had p on it at that tick, where on it], or [].
static func deck_at(p: Vector3, tick: float) -> Array:
	for b in fleet:
		if Vector2(p.x - b.flat.origin.x, p.z - b.flat.origin.z).length_squared() > pow(b.half.y + 29.0, 2.0):
			continue
		var at := (pose(b.k, tick)[0] as Transform3D).affine_inverse() * p - Vector3.UP * b.y
		if b.bears(at):
			return [b, at]
	return []


## Which one has p on it now, or null.
static func under(p: Vector3) -> Boat:
	for b in fleet:
		if absf(p.x - b.xf.origin.x) < b.half.y + 3.0 and absf(p.z - b.xf.origin.z) < b.half.y + 3.0 and b.bears(b.xf.affine_inverse() * p):
			return b
	return null


# ------------------------------------------------------------------------------------------------------------- every step
func _ready() -> void:
	process_physics_priority = -20     # before whoever stands on them
	if fleet.is_empty():
		set_physics_process(false)
		return
	clock = Clock.tick_count
	world.shifted.connect(_jumped)
	for b in fleet:
		for s: StaticBody3D in b.bodies():
			world.add_child(s)
		_move(b, 1.0)
		for s: StaticBody3D in b.bodies():
			s.reset_physics_interpolation()
	for s in _across:
		world.add_child(s)
	_hang()
	for s in _across:
		s.reset_physics_interpolation()


func _exit_tree() -> void:
	fleet = []
	lines = []


## The whole world moves back at once: that is no speed, and nothing on deck may be thrown by it.
func _jumped(_by: Vector3) -> void:
	for b in fleet:
		for s: PhysicsBody3D in b.bodies():
			PhysicsServer3D.body_set_mode(s.get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
	for s in _across:
		PhysicsServer3D.body_set_mode(s.get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
	_still = true


func _physics_process(dt: float) -> void:
	var t0 := Cost.begin()
	if not Clock.paused:
		clock += dt * Clock.TICK_HZ * Clock.rate
	var now := Clock.tick_count + Clock.alpha()
	clock = now if absf(now - clock) > 8.0 else lerpf(clock, now, 0.04)
	var was: Array[Transform3D] = []
	for b in fleet:
		was.append(b.xf)
		_move(b, minf(dt * 2.5, 1.0))
		if _still:
			for s: PhysicsBody3D in b.bodies():
				s.force_update_transform()
				PhysicsServer3D.body_set_mode(s.get_rid(), PhysicsServer3D.BODY_MODE_KINEMATIC)
	_hang()
	if _still:
		for s in _across:
			s.force_update_transform()
			PhysicsServer3D.body_set_mode(s.get_rid(), PhysicsServer3D.BODY_MODE_KINEMATIC)
	_still = false
	if players != null:
		for id: int in players.everyone():
			_carry(players.everyone()[id], was)
	_wake += 1
	if _wake % 15 == 0:
		_stir_up()
	Cost.end(&"boats", t0)


func _move(b: Boat, k: float) -> void:
	var p := pose(b.k, clock)
	b.flat = p[0]
	b.vel = p[1]
	b.spin = p[2]
	if b.line != null:
		_sail(b, k)
		return
	var o := b.flat.origin
	var f := -b.flat.basis.z
	var r := b.flat.basis.x
	var bow := Sea.height(o.x + f.x * 8.0, o.z + f.z * 8.0)
	var stern := Sea.height(o.x - f.x * 8.0, o.z - f.z * 8.0)
	var left := Sea.height(o.x - r.x * 3.0, o.z - r.z * 3.0)
	var right := Sea.height(o.x + r.x * 3.0, o.z + r.z * 3.0)
	b.y = lerpf(b.y, (bow + stern + left + right) * 0.25, k)
	var push := b.vel.dot(f) / float(row.top)      # the nose comes up a little, and it leans into the bend
	b.tilt = b.tilt.lerp(Vector2(clampf((bow - stern) / 16.0, -0.06, 0.06) * 0.7 + 0.012 * push, clampf((right - left) / 6.0, -0.08, 0.08) * 0.4 + b.spin * push * 0.25), k)
	b.xf = Transform3D(b.flat.basis * Basis.from_euler(Vector3(b.tilt.x, 0.0, b.tilt.y)), Vector3(o.x, b.y, o.z))
	b.hull.transform = Transform3D(b.xf.basis, world.from_world(o.x, b.y, o.z))
	var down := lowered(b.k, clock)
	for i in 2:
		var to := UP
		var side := -1.0 if i == 0 else 1.0
		if (b.xf.basis.x * side).z * float(row.side) < 0.0:
			to = lerpf(UP, _slope(b), down)
		var hinge := b.xf * Vector3(side * (HALF.x - 0.06), DECK, 0)
		b.ramps[i].transform = Transform3D(b.xf.basis * Basis(Vector3.UP, PI if i == 0 else 0.0) * Basis(Vector3.BACK, to), world.from_world(hinge.x, hinge.y, hinge.z))


## A big one: small waves run along under it, and only the long ones lift it a little.
func _sail(b: Boat, k: float) -> void:
	var o := b.flat.origin
	var f := -b.flat.basis.z
	var r := b.flat.basis.x
	var bow := (Sea.height(o.x + f.x * 20.0, o.z + f.z * 20.0) + Sea.height(o.x + f.x * 9.0, o.z + f.z * 9.0)) * 0.5
	var stern := (Sea.height(o.x - f.x * 20.0, o.z - f.z * 20.0) + Sea.height(o.x - f.x * 9.0, o.z - f.z * 9.0)) * 0.5
	var left := Sea.height(o.x - r.x * 6.0, o.z - r.z * 6.0)
	var right := Sea.height(o.x + r.x * 6.0, o.z + r.z * 6.0)
	b.y = lerpf(b.y, Sea.level + ((bow + stern) * 0.5 - Sea.level) * 0.45, k * 0.3)
	b.tilt = b.tilt.lerp(Vector2(clampf((bow - stern) / 29.0, -0.02, 0.02) * 0.4, clampf((right - left) / 12.0, -0.04, 0.04) * 0.25 + b.spin * b.vel.dot(f) * 0.02), k * 0.3)
	b.xf = Transform3D(b.flat.basis * Basis.from_euler(Vector3(b.tilt.x, 0.0, b.tilt.y)), Vector3(o.x, b.y, o.z))
	b.hull.transform = Transform3D(b.xf.basis, world.from_world(o.x, b.y, o.z))
	var deck := float(Ferry.row().deck)
	var c := course(b.k, clock)
	for i in 2:                        # the bar at an end goes up once the span lies on it
		var e := -1.0 if i == 0 else 1.0
		var up := b.line.lowered(1 - i, clock) if int(c.leg) == 1 - i and float(c.s) == 0.0 else 0.0
		var at := b.xf * Vector3(0.0, deck + 3.0 * smoothstep(0.75, 1.0, up), e * (b.half.y - 1.1))
		b.ramps[i].transform = Transform3D(b.xf.basis, world.from_world(at.x, at.y, at.z))


## The spans at the landings go up and down with the tide, or lie on the boat that is there.
func _hang() -> void:
	for f in lines:
		for i in 2:
			var k := f.lies(i, clock)
			var l := f.ends[i]
			var y := NAN
			var tip := NAN
			for b in fleet:
				if b.line == f and b.nth == k:
					y = b.y
					tip = (b.xf * Vector3(0, float(Ferry.row().deck), (1.0 if i == 0 else -1.0) * b.half.y)).y
			f.hang(i, clock, y, tip)
			l.span.transform = Transform3D(l.xf.basis, world.from_world(l.hinge.x, l.hinge.y, l.hinge.z))
			var at := l.hinge - l.out * 0.8 + Vector3.UP * (Ferry.ARM + 3.2 * smoothstep(0.7, 1.0, l.down))
			l.arm.transform = Transform3D(Basis.looking_at(l.out), world.from_world(at.x, at.y, at.z))


## rad, from the deck down to the float.
func _slope(b: Boat) -> float:
	var d := dock(_stop_z(int(course(b.k, clock).leg)))
	return asin(clampf((d.y + 0.03 - b.y - DECK) / RAMP, -0.9, 0.9)) if d != null else 0.0


## Moves somebody along with what they stand on, and notes who gets on and off.
func _carry(b: CharacterBody3D, was: Array[Transform3D]) -> void:
	var boat := of(b.aboard)
	if boat != null:
		b.go_along(boat.xf * was[boat.k].affine_inverse())
	var on := under(b.at()) if b.mode != b.Mode.RIDE else null
	if on == boat:
		return
	if boat != null:                   # over the side with its speed
		b.velocity += boat.vel_at(b.at())
		if b.mode == b.Mode.GROUND:
			b.mode = b.Mode.AIR
	if on != null:                     # from the air one lands with one's own
		b.velocity = b.velocity - on.vel_at(b.at()) if on.vel.length() > 0.5 and boat == null and b.velocity.length() > 2.0 else b.velocity
	b.aboard = on.k + 1 if on != null else 0


## Things that lay still on it would be left behind.
func _stir_up() -> void:
	for b in fleet:
		if b.vel.length() < 0.05 or not players.everyone().values().any(func(x: Node3D) -> bool: return x.at().distance_to(b.xf.origin) < 120.0 + b.half.y):
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(b.half.x * 2.0, 3.0 if b.line == null else 8.0, b.half.y * 2.0)
		q.shape = box
		q.transform = b.hull.global_transform * Transform3D(Basis(), Vector3.UP * (DECK + 1.4 if b.line == null else 6.3))
		q.collision_mask = 0xffffffff
		for hit: Dictionary in b.hull.get_world_3d().direct_space_state.intersect_shape(q, 24):
			if hit.collider is RigidBody3D:
				(hit.collider as RigidBody3D).sleeping = false
