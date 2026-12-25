extends Node
## People who have a body of their own though nobody plays them: for now, drivers pulled out of their cars. Host only.
## They have src/actors/body.gd like everyone, get commands from here instead of a keyboard, and others see them through
## Game.people like any player. Residents (residents.gd) are lent one while something happens to them.

const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Players := preload("res://src/actors/players.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Origin := preload("res://src/world/origin.gd")
const Ids := preload("res://src/core/ids.gd")
const Persist := preload("res://src/core/persist.gd")
const Cost := preload("res://src/core/cost.gd")
const FIRST := 0x800000            # person numbers from here to twice that are drivers: the car's number says who
const MOST := 24
const WEAK := 27.0                 # health with which nobody gets further than all fours
const CRAWLS := 6.0                # s they try anyway
const DOWN_FOR := 1.6              # s on the ground
const FAR := 75.0                  # m from every player where nobody misses them
const LIE_FOR := 180.0             # s the dead stay at least, where nobody keeps a list
const BACK := 62.0                 # m from a player where the dead on the list are there again
const DT := 1.0 / 60.0

signal calm(id: int, at: Vector3)      # a resident has got over it, and the body is gone
signal ended(id: int)                  # or never will
signal laid(id: int)                   # they are dead and lie still: from now on that is in the save

class Stray:
	var lent := false              # a resident: goes back to their day
	var id := 0
	var body: Body
	var from := Vector3.ZERO       # what they run from
	var way := 0.0                 # yaw
	var age := 0.0
	var crawled := 0.0             # s on hands and knees
	var held := 0.0                # s without getting anywhere, `shun` is the way that led there
	var shun := 0.0
	var shun_for := 0.0
	var look := 0.0                # s until they look where they are going again
	var said: Array = []
	var lead := Callable()         # body -> Cmd: somebody else thinks for them
	var fires := Callable()
	var n := 0                     # their number in persist.gd, once dead
	var hot := 0.0                 # s their clothes have been on fire
	var cool := false              # not afraid: they walk off, and are back in their day at once
	var pose := 0                  # a gesture nobody can ask for, while somebody else thinks for them

var world: Origin
var players: Players
var cars: Cars
var list: Array[Stray] = []
var left: Persist = null
var ablaze := Callable()            # (id, where) -> 0, 1 their clothes burn, 2 and so does the ground: src/world/liquids.gd
var nerve := Callable()             # (Stray, Cmd) -> Cmd or null: what being shot at leaves of a plan, src/combat/intent.gd


## Is this somebody the city sent out, not a player?
static func is_one(id: int) -> bool:
	var n := Ids.number_of(id)
	return Ids.kind_of(id) == Ids.Kind.PERSON and n >= FIRST and n < FIRST * 2


## Whose driver they were: they keep the looks they had at the wheel.
static func car_of(id: int) -> int:
	return (Ids.Kind.CAR << Ids.SHIFT) | (Ids.number_of(id) - FIRST)


static func id_of(car: int) -> int:
	return (Ids.Kind.PERSON << Ids.SHIFT) | (FIRST + Ids.number_of(car) % FIRST)


func setup(p_world: Origin, p_players: Players, p_cars: Cars) -> void:
	world = p_world
	players = p_players
	cars = p_cars


func _ready() -> void:
	process_physics_priority = -10
	if Net.is_host():
		cars.dragged.connect(_dragged)
		Clock.tick.connect(_share)
		if left != null:
			left.went.connect(_cleared)


func _exit_tree() -> void:
	for s in list:
		players.strays.erase(s.id)
		s.body.queue_free()
	list.clear()


func _dragged(r: Cars.Row, by: int) -> void:
	var seat: Dictionary = Cars.Models.seats(r.model)[0]
	var out := Basis(r.q) * Vector3(float(seat.side), 0, 0.35)
	var at := (r.xf() if not Cars.Models.bare(r.model) else Cars.flat(r)) * (seat.out as Vector3) + out * 0.5 + Vector3.UP * 0.35
	var id := id_of(r.id)
	var thief: Body = players.bodies.get(by)
	if by != 0:
		Events.post(&"car_taken", [r.id, Players.id_of(by), id])
	if players.strays.has(id):
		return
	while list.size() >= MOST:
		_drop(0)
	var s := Stray.new()
	s.id = id
	s.from = thief.at() if thief != null else r.at
	var b := Body.new()
	s.body = b
	b.world = world
	b.spots = players.spots
	world.add_child(b)
	b.put(at)
	b.yaw = atan2(-out.x, -out.z)
	b.velocity = r.vel
	b.fall(out * 2.6 + Vector3.UP * 0.8 if not Cars.Models.bare(r.model) or by != 0 else Vector3.ZERO, DOWN_FOR)
	list.append(s)
	players.strays[id] = b
	_tell(s)                           # now, or they are nowhere for a moment


func _drop(i: int) -> void:
	var s := list[i]
	var dead := s.body.stun >= Body.OUT
	players.strays.erase(s.id)
	if not s.lent or dead:
		Game.people.drop(s.id)
	s.body.queue_free()
	list.remove_at(i)
	if s.lent:
		if dead:
			ended.emit(s.id)
		else:
			calm.emit(s.id, s.body.at())


## A body for a resident who needs one now, running from `from` once they can.
func lend(id: int, at: Vector3, yaw: float, vel: Vector3, from: Vector3) -> Body:
	if players.strays.has(id):
		return players.strays[id]
	while list.size() >= MOST:
		_drop(0)
	var s := Stray.new()
	s.id = id
	s.lent = true
	s.from = from
	s.way = yaw
	var b := Body.new()
	s.body = b
	b.world = world
	b.spots = players.spots
	world.add_child(b)
	b.put(at + Vector3.UP * 0.05)
	b.yaw = yaw
	b.velocity = vel
	list.append(s)
	players.strays[id] = b
	_tell(s)
	return b


## Somebody of the city's with a body and somebody else's plans: a driver who gets out, whoever works in the street.
func step_out(id: int, at: Vector3, yaw: float, mind: Callable, fires: Callable) -> Stray:
	if players.strays.has(id) or list.size() >= MOST:
		return null
	var s := Stray.new()
	s.id = id
	s.from = at
	s.way = yaw
	s.lead = mind
	s.fires = fires
	var b := Body.new()
	s.body = b
	b.world = world
	b.spots = players.spots
	world.add_child(b)
	b.put(at)
	b.yaw = yaw
	list.append(s)
	players.strays[id] = b
	_tell(s)
	return s


## And away with them: into their car, through a door.
func send_off(id: int) -> void:
	for i in list.size():
		if list[i].id == id and list[i].body.stun < Body.OUT:
			_drop(i)
			return


func _physics_process(_delta: float) -> void:
	if left != null and Net.is_host() and Engine.get_physics_frames() % 20 == 0:
		_lay_out()
	if list.is_empty():
		return
	var t0 := Cost.begin()
	for i in range(list.size() - 1, -1, -1):
		var s := list[i]
		var at := s.body.at()
		s.age += DT
		var near := INF
		for b: Body in players.bodies.values():
			near = minf(near, b.at().distance_to(at))
		var dead := s.body.stun >= Body.OUT
		if s.lent and not dead and s.age > 7.0 and s.body.mode == Body.Mode.GROUND and s.from.distance_to(at) > 25.0:
			_drop(i)
			continue
		if s.lent and s.cool and not dead and not s.lead.is_valid() and s.body.mode == Body.Mode.GROUND and s.body.is_on_floor():
			_drop(i)
			continue
		if s.lent and not dead and s.age > 45.0 and not s.lead.is_valid() and s.body.mode == Body.Mode.GROUND and s.body.is_on_floor():
			_drop(i)                   # caught in some corner: they walk home from there
			continue
		if near > FAR and (not dead or s.age > LIE_FOR or s.n != 0) or at.y < -40.0:
			_drop(i)
			continue
		if players.solids != null and not players.solids.want(at.x, at.z):
			continue                   # no ground under them yet
		if dead and s.body.is_on_floor() and s.body.velocity.length() < 0.05:
			_rest(s, at)
			continue
		var own: Cmd = s.lead.call(s.body) if s.lead.is_valid() and not dead and s.body.mode == Body.Mode.GROUND else null
		if own != null and nerve.is_valid() and not s.cool:
			var plan := s.lead
			own = nerve.call(s, own)
			if own == null and s.lead != plan and s.lead.is_valid():      # it has other plans now
				own = Cmd.new()
				own.yaw = s.body.look_yaw
		var fire := int(ablaze.call(s.id, at)) if ablaze.is_valid() and not dead else 0
		if fire > 0:
			var c := _on_fire(s, at, fire == 2)
			s.body.step(c)
			s.pose = 0
			continue
		s.hot = 0.0
		if own == null and s.lead.is_valid() and s.body.mode == Body.Mode.GROUND:
			s.lead = Callable()        # done with that: from here on like anyone
		s.body.step(own if own != null else _mind(s, at))
		if own == null:
			s.pose = 0
		elif s.pose != 0:
			s.body.gesture = s.pose
		if own != null and s.body.shot != null:
			s.fires.call(s.body)
	Cost.end(&"strays", t0)


## Dead, and not moving any more: whoever comes by later finds them right here.
func _rest(s: Stray, at: Vector3) -> void:
	if left == null:
		return
	if s.n == 0:
		s.n = left.put("body", at, s.body.yaw, {"id": s.id})
		laid.emit(s.id)
	elif (left.things[s.n].at as Vector3).distance_to(at) > 0.3:
		left.move(s.n, at, s.body.yaw)


## The dead near players get their bodies back.
func _lay_out() -> void:
	for b: Body in players.bodies.values():
		for n in left.near(b.at(), BACK, "body"):
			var t: Dictionary = left.things[n]
			var id := int(t.id)
			if t.has("trunk") or players.strays.has(id) or list.size() >= MOST or players.solids != null and not players.solids.ready_at((t.at as Vector3).x, (t.at as Vector3).z):
				continue
			_lay(n)


func _lay(n: int) -> Body:
	var t: Dictionary = left.things[n]
	var s := Stray.new()
	s.id = int(t.id)
	s.n = n
	s.from = t.at
	s.body = Body.new()
	s.body.world = world
	s.body.spots = players.spots
	world.add_child(s.body)
	s.body.put((t.at as Vector3) + Vector3.UP * 0.05)
	s.body.yaw = float(t.yaw)
	s.body.fall()
	list.append(s)
	players.strays[s.id] = s.body
	_tell(s)
	return s.body


## Somebody dead goes into a trunk, or (car -1) into the ground: only a row from now on, which it answers with. 0: that
## isn't somebody dead.
func pack(id: int, car: int) -> int:
	for i in list.size():
		var s := list[i]
		if s.id != id or s.body.stun < Body.OUT or left == null:
			continue
		_rest(s, s.body.at())
		var n := s.n
		if n != 0:
			left.change(n, {"trunk": car})
			s.n = 0                    # the row stays, the body goes
			_drop(i)
		return n
	return 0


## And out again.
func unpack(n: int, at: Vector3, yaw: float) -> Body:
	while list.size() >= MOST:
		_drop(0)
	(left.things[n] as Dictionary).erase("trunk")
	left.move(n, at, yaw)
	return _lay(n)


## Somebody took care of them.
func _cleared(n: int, t: Dictionary, _why: String) -> void:
	if t.k == "body":
		for i in list.size():
			if list[i].n == n:
				_drop(i)
				return


## Somebody else decides what one of them does, step by step, until `mind(body)` gives null. fires(body): they shot.
## Does somebody else think for them right now?
func led(id: int) -> bool:
	return list.any(func(s: Stray) -> bool: return s.id == id and s.lead.is_valid())


func lead(id: int, mind: Callable, fires: Callable) -> bool:
	for s in list:
		if s.id == id:
			s.lead = mind
			s.cool = false
			s.fires = fires
			return true
	return false


func _weak(s: Stray) -> bool:
	return s.lent and s.body.health > 0.0 and s.body.health < WEAK and s.crawled <= CRAWLS


## Some run about first, some know at once: down, and over and over until it is out.
func _on_fire(s: Stray, at: Vector3, here: bool) -> Cmd:
	s.hot += DT
	var c := _mind(s, at)
	if s.body.mode != Body.Mode.GROUND or _weak(s):
		return c
	if here or s.hot < 0.4 + (s.id % 5) * 0.5:
		c.yaw += sin(s.age * 5.0 + s.id) * 0.8
		c.buttons = Cmd.B.SPRINT
		c.stance = 0
		return c
	c.stance = Body.Stance.PRONE
	c.move = Vector2.ZERO
	c.buttons = 0
	return c


## Away from whoever did it, along whatever is open.
func _mind(s: Stray, at: Vector3) -> Cmd:
	var c := Cmd.new()
	c.yaw = s.way
	if s.body.mode == Body.Mode.DOWN or s.body.mode == Body.Mode.RISE:
		if s.id % 3 != 0:              # on a car: not everybody has the presence of mind to hang on
			c.buttons = Cmd.B.USE
		c.stance = Body.Stance.PRONE if _weak(s) else 0
		return c
	if _weak(s):                       # away from there, on what is left of them, a pull at a time
		s.crawled += DT
		s.cool = s.crawled > CRAWLS
		var off := (at - s.from) * Vector3(1, 0, 1)
		c.stance = Body.Stance.PRONE
		c.yaw = lerp_angle(s.body.yaw, atan2(-off.x, -off.z), 0.3) if off.length() > 0.1 else s.way
		c.move = Vector2(0, clampf(0.55 + 0.7 * sin(s.age * 3.4), 0.0, 1.0)) if s.crawled < CRAWLS - 0.6 else Vector2.ZERO
		return c
	for b: Body in players.bodies.values():
		if b.at().distance_to(at) < s.from.distance_to(at) and b.mode != Body.Mode.RIDE:
			s.from = b.at()
	# Something lower than the eyes in the way, a planter or a rail: over it, or else another way.
	s.held = s.held + DT if Vector2(s.body.velocity.x, s.body.velocity.z).length() < 0.4 and s.age > 0.5 else maxf(s.held - DT, 0.0)
	if s.held > 1.0:
		s.held = 0.0
		s.shun = s.way
		s.shun_for = 2.5
		s.look = 0.0
	s.shun_for -= DT
	s.look -= DT
	if s.look <= 0.0:
		s.look = 0.35
		var away := (at - s.from) * Vector3(1, 0, 1)
		var best := -INF
		for k in 12:
			var yaw := TAU * k / 12.0
			var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
			var eye := at + Vector3.UP * 1.0
			var wall := s.body._ray(eye, eye + dir * 6.0)
			var free: float = 6.0 if wall.is_empty() else ((wall.position as Vector3) - eye).length()
			var ground := s.body._ray(eye + dir * minf(free * 0.6, 2.5), eye + dir * minf(free * 0.6, 2.5) + Vector3.DOWN * 2.6)
			var good := minf(free, 6.0) * 0.4 + dir.dot(away.normalized()) * 2.0 + cos(yaw - s.way) * 0.9 - (6.0 if ground.is_empty() else 0.0) - (4.0 * maxf(cos(yaw - s.shun), 0.0) if s.shun_for > 0.0 else 0.0)
			if good > best:
				best = good
				s.way = yaw
	c.yaw = s.way
	c.move = Vector2(0, 1)
	var scared := s.from.distance_to(at) < 32.0
	c.buttons = Cmd.B.SPRINT if scared and not s.cool else (0 if s.age < 40.0 else Cmd.B.WALK)
	if s.held > 0.35 and s.held < 0.5:
		c.buttons |= Cmd.B.JUMP
	return c


func _share(_dt: float) -> void:
	if Clock.tick_count % 2 != 0:
		return
	for s in list:
		_tell(s)


## Not when nothing changed since. Unless they were still moving then: everybody would see them go on for ever.
func _tell(s: Stray) -> void:
	var b := s.body
	var at := b.at()
	var x := Players.looks(b)
	if Game.people.has(s.id) and not s.said.is_empty() and s.said[1] == x and (s.said[0] as Vector3).distance_to(at) < 0.03 and b.velocity.length() < 0.15 and Game.people.velocity(s.id).length() < 0.05:
		return
	s.said = [at, x]
	Game.people.set_motion(s.id, at.x, at.y, at.z, b.velocity if b.velocity.length() > 0.15 else Vector3.ZERO, x, 10.0)
