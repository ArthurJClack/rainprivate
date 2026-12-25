extends Node
## The two bridges to the port open for ships (places.json `bridges`). Now and then a bell rings, the arms come down, the cars
## wait, and both halves of the deck swing up until the ship is through. Whoever is still on them slides, whoever is fast enough
## flies. The host says when, everybody works out the rest from the clock, so a deck stands the same on every screen.
##
##   Net.calls: &"bridge"  host to all  [which, what (Is), the tick it began]

const Origin := preload("res://src/world/origin.gd")
const Cost := preload("res://src/core/cost.gd")
const HALF := 16.0                 # m from the hinge to the middle: src/bake/city.gd cuts this much out of the road
const STEEP := 1.19                # rad, all the way up
const WARN := 13.0                 # s from the bell to the first movement, if nobody is on it
const LIFT_FOR := 15.0
const HOLD := 40.0
const DROP := 16.0
const ARMS := 4.0                  # s they take
const GATE := 24.0                 # m from the middle: where the arms are and one waits
const EVERY := [260.0, 520.0]      # s between two ships

signal changed(s: Span)             # it closes to the road, or opens again

enum Is { DOWN, WARNS, UP }

class Span:
	var name := ""
	var mid := Vector3.ZERO        # world, on the road
	var a := Vector3.ZERO          # the hinges
	var b := Vector3.ZERO
	var half := 6.0                # of the road's width
	var walk := 1.9
	var state := Is.DOWN
	var since := 0                 # tick
	var next := 120.0              # host: s until the next ship
	var tilt := 0.0                # rad, now
	var arms := 0.0                # 0 up, 1 across the road
	var leaves: Array[AnimatableBody3D] = []

	func dir() -> Vector3:
		return ((b - a) * Vector3(1, 0, 1)).normalized()

	## s since the halves began to move.
	func t() -> float:
		return (Clock.tick_count - since) * Clock.DT

	func shut() -> bool:
		return state != Is.DOWN

	## 0 .. 1 of the ship's way through, while the bridge is up.
	func passage() -> float:
		return t() / (LIFT_FOR + HOLD + DROP) if state == Is.UP else -1.0

var world: Origin
var spans: Array[Span] = []
var busy := Callable()             # (Span) -> bool: is somebody on it. src/world/district.gd
var _dice: RandomNumberGenerator


func setup(p_world: Origin, rows: Array) -> void:
	world = p_world
	for r: Dictionary in rows:
		var s := Span.new()
		s.name = r.name
		s.mid = Vector3(float(r.mid[0]), float(r.mid[1]), float(r.mid[2]))
		s.a = Vector3(float(r.a[0]), float(r.a[1]), float(r.a[2]))
		s.b = Vector3(float(r.b[0]), float(r.b[1]), float(r.b[2]))
		s.half = float(r.half)
		s.walk = float(r.walk)
		for k in 2:
			s.leaves.append(_leaf(s))
		spans.append(s)


## Lies along -z from its hinge.
static func _leaf(s: Span) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.set_meta(&"material", "asphalt")
	for x: Array in shape(s):
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = x[0]
		c.shape = box
		c.position = x[1]
		b.add_child(c)
	return b


## [size, place] of what one half is made of: the road, two sidewalks, two rails.
static func shape(s: Span) -> Array:
	var long := s.a.distance_to(s.mid)
	var out: Array = [[Vector3(s.half * 2.0, 0.7, long), Vector3(0, -0.35, -long * 0.5)]]
	for k: float in [-1.0, 1.0]:
		out.append([Vector3(s.walk, 0.84, long), Vector3(k * (s.half + s.walk * 0.5), -0.28, -long * 0.5)])
		out.append([Vector3(0.3, 1.04, long), Vector3(k * (s.half + s.walk + 0.15), 0.52, -long * 0.5)])
	return out


func _ready() -> void:
	process_physics_priority = -20     # before whoever stands on them
	if spans.is_empty():
		set_physics_process(false)
		return
	_dice = Game.state.rng.stream("bridges") if Game.state != null else RandomNumberGenerator.new()
	for s in spans:
		s.next = _dice.randf_range(70.0, float(EVERY[0]))
		for k in 2:
			world.add_child(s.leaves[k])
		_put(s)
		for l in s.leaves:
			l.reset_physics_interpolation()
	Net.calls.on(&"bridge", _told)
	Net.player_ready.connect(_welcome)


func _exit_tree() -> void:
	if spans.is_empty():
		return
	Net.calls.off(&"bridge")
	if Net.player_ready.is_connected(_welcome):
		Net.player_ready.disconnect(_welcome)
	busy = Callable()


func _welcome(peer: int) -> void:
	if not Net.is_host() or peer == Net.my_peer():
		return
	for i in spans.size():
		if spans[i].state != Is.DOWN:
			Net.calls.send(&"bridge", [i, spans[i].state, spans[i].since], peer)


func _told(_from: int, x: Array) -> void:
	var s := spans[clampi(int(x[0]), 0, spans.size() - 1)]
	s.state = clampi(int(x[1]), 0, Is.UP) as Is
	s.since = int(x[2])
	changed.emit(s)


func _say(i: int, state: Is) -> void:
	Net.calls.send(&"bridge", [i, state, Clock.tick_count])


## Host: a ship wants through.
func open(i: int) -> void:
	if spans[i].state == Is.DOWN:
		_say(i, Is.WARNS)


func _physics_process(dt: float) -> void:
	var t0 := Cost.begin()
	for i in spans.size():
		var s := spans[i]
		if Net.is_host():
			_lead(i, s, dt)
		var t := s.t()
		var up := 0.0
		if s.state == Is.UP:
			up = smoothstep(0.0, LIFT_FOR, t) - smoothstep(LIFT_FOR + HOLD, LIFT_FOR + HOLD + DROP, t)
		var arms := 1.0 if s.shut() and (s.state == Is.UP or t > 5.0) else 0.0
		s.arms = move_toward(s.arms, arms, dt / ARMS)
		var tilt := up * STEEP
		s.tilt = tilt
		_put(s)
	Cost.end(&"bridges", t0)


func _lead(i: int, s: Span, dt: float) -> void:
	match s.state:
		Is.DOWN:
			s.next -= dt
			if s.next <= 0.0:
				s.next = _dice.randf_range(EVERY[0], EVERY[1])
				open(i)
		Is.WARNS:                      # nobody is thrown into the water on purpose
			if s.t() > WARN and (s.t() > 60.0 or not (busy.is_valid() and bool(busy.call(s)))):
				_say(i, Is.UP)
		Is.UP:
			if s.t() > LIFT_FOR + HOLD + DROP + 1.0:
				_say(i, Is.DOWN)


## Where one half is, in the world: from its hinge toward the middle.
static func place(s: Span, k: int) -> Transform3D:
	var from := s.a if k == 0 else s.b
	var to := s.mid - from
	var yaw := atan2(-to.x, -to.z)
	var slope := atan2(to.y, Vector2(to.x, to.z).length())
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, slope + s.tilt), from)


func _put(s: Span) -> void:
	for k in 2:
		var xf := place(s, k)
		s.leaves[k].transform = Transform3D(xf.basis, world.from_world(xf.origin.x, xf.origin.y, xf.origin.z))


## How far p is from the middle along the road, and beside it: [m, m]. INF for another height.
static func over(s: Span, p: Vector3) -> Vector2:
	var to := p - s.mid
	if absf(to.y) > 7.0:
		return Vector2(INF, INF)
	var d := s.dir()
	return Vector2(to.dot(d), to.dot(Vector3(-d.z, 0, d.x)))


## Is p between the arms?
static func on(s: Span, p: Vector3, more: float = 0.0) -> bool:
	var q := over(s, p)
	return absf(q.x) < GATE + more and absf(q.y) < s.half + s.walk + 0.5
