extends RefCounted
## Who pulls or carries whom. The physics of it is in pull.gd and trailer.gd, how much of what in data/vehicles/towing.json.
##
##   BALL    a trailer on the hitch: Jolt holds the two together, its brakes follow the pedal of the car in front
##   STRAP   from the ball of one car to either end of another: it only pulls, it can snap
##   RAIL    a trailer behind a car that is on rails itself: no physics, its wheels follow the hitch. BALL as soon as that
##           car comes off them (src/traffic/hauls.gd)
##   DECK    winched up on a flat bed: no physics of its own any more, it stands where the truck is and weighs on it. The same
##           for a boat on a cradle, which goes on and off where there is water
##   FERRY   on the car deck of a ferry, for as long as it sails: src/traffic/crossing.gd. by: minus its number in Boats.fleet, from 1
##
## A train of them belongs to whoever drives the first one: that machine works all of it out (cars.gd ours(), driver()).
## The host keeps the list of links and says every change of it; everybody knows them all.

const Models := preload("res://src/vehicles/models.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Trailer := preload("res://src/vehicles/towing/trailer.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Cost := preload("res://src/core/cost.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Boats := preload("res://src/world/boats.gd")
const Sea := preload("res://src/world/sea.gd")

enum { BALL, STRAP, DECK, RAIL, FERRY }
enum Do { HITCH = 40, UNHITCH, TIE, UNTIE, WINCH, LOWER, STOW }

const REACH := 1.15                # m to the spot where hands do it
const MOST := 4                    # links in a row

class Link:
	var kind := BALL
	var by := 0                    # who pulls
	var what := 0                  # what is pulled
	var end := -1.0                # STRAP: which end of it, -1 the front
	var long := 4.0                # STRAP: m
	var from := Transform3D()      # DECK, all in the truck's space: where the winch took it,
	var foot := Transform3D()      #   the bottom of the deck,
	var seat := Transform3D()      #   where it ends up
	var t := 1.0                   # DECK: 0 .. 1 of the way
	var way := 0.0                 #   up, down or neither
	var joint := RID()
	var pull := 0.0                # N in it, for whoever draws or hears it
	var over := 0                  # steps it has been too much
	var heel := Vector3.INF        # RAIL: world, on the road under its axles
	var guarded: Array = []        # [the two bodies that don't collide with each other]

	func pack() -> Array:
		return [what, kind, by, end, long, from, foot, seat, t, way]

	static func of(x: Array) -> Link:
		var l := Link.new()
		l.what = x[0]
		l.kind = x[1]
		l.by = x[2]
		l.end = x[3]
		l.long = x[4]
		l.from = x[5]
		l.foot = x[6]
		l.seat = x[7]
		l.t = x[8]
		l.way = x[9]
		return l

signal linked(link: Link)                                  # everywhere
signal parted(link: Link, why: String)                     # everywhere. why: "" by hand, snap, roll, knock, gone

var cars                           # src/vehicles/cars.gd
var links: Dictionary = {}         # what is pulled -> Link
var last: Dictionary = {}          # player -> the car they last drove
var help_back := true              # the stick steers the trailer when it goes backward: option driving/trailer
var full := Callable()             # (car) -> is there something in its bed already: src/props/ties.gd, loads.gd
var _asked: Dictionary = {}        # guest: what -> s since we said it came off
var _springs: Dictionary = {}      # truck's body -> its rear springs and inertia as they were


func setup(p_cars: Node) -> void:
	cars = p_cars
	Net.calls.on(&"tow", func(_from: int, x: Array) -> void:
		var l := Link.of(x)
		var was: Link = links.get(l.what)
		if was != null and was.by == l.by and (was.kind == BALL and l.kind == RAIL or was.kind == RAIL and l.kind == BALL):
			_change(was, l.kind)       # it was on that ball all the time
		else:
			_add(l))
	Net.calls.on(&"tow_cut", func(_from: int, x: Array) -> void: _cut(int(x[0]), String(x[1])))
	Net.calls.on(&"tow_off", _claimed, true)
	Net.calls.on(&"tow_on", func(from: int, x: Array) -> void:
		var r = cars.rows.get(x[0]) if Net.is_host() and x.size() == 1 and x[0] is int else null
		if r != null and driver(r) == from and seat_word(r) == "HITCH":
			_couple(r, _cup_near(r)), true)
	Net.player_ready.connect(_welcome)
	cars.hit.connect(func(r: Object, dv: float, _at: Vector3) -> void: _knocked(r, dv))
	cars.vanished.connect(func(r: Object) -> void:
		for l: Link in links.values():
			if l.what == r.id or l.by == r.id:
				_let(l))


func close() -> void:
	for m: StringName in [&"tow", &"tow_cut", &"tow_off", &"tow_on"]:
		Net.calls.off(m)
	if Net.player_ready.is_connected(_welcome):
		Net.player_ready.disconnect(_welcome)
	for l: Link in links.values():
		_let(l)
	links.clear()


func _welcome(peer: int) -> void:
	if Net.is_host():
		for l: Link in links.values():
			Net.calls.send(&"tow", l.pack(), peer)


# ----------------------------------------------------------------------------------------------------- the save
func save_of(id: int) -> Array:
	return (links[id] as Link).pack() if links.has(id) else []


## Host, once every car is there.
func open(saved: Dictionary) -> void:
	for id: int in saved:
		var x: Array = saved[id]
		if x.size() == 10 and int(x[0]) == id and cars.rows.has(id) and (cars.rows.has(int(x[2])) or int(x[1]) == FERRY):
			var l := Link.of(x)
			if l.kind == DECK:
				l.t = 1.0 if l.way >= 0.0 else 0.0
			_add(l)


# --------------------------------------------------------------------------------------------------------- the list
func _add(l: Link) -> void:
	if links.has(l.what):
		_let(links[l.what])
	links[l.what] = l
	_mark(l)
	linked.emit(l)


func _mark(l: Link) -> void:
	var a = cars.rows.get(l.by)
	var b = cars.rows.get(l.what)
	if b != null:
		b.pulled = l
	if a != null:
		if l.kind == DECK:
			a.decked = l.what
		else:
			a.tows = l.what


func _cut(what: int, why: String) -> void:
	var l: Link = links.get(what)
	if l == null:
		return
	_let(l)
	links.erase(what)
	_asked.erase(what)
	var a = cars.rows.get(l.by)
	var b = cars.rows.get(what)
	if a != null:
		if l.kind == DECK:
			a.decked = 0
			a.ramp = false
		else:
			a.tows = 0
	if b != null:
		b.pulled = null
		b.signals = 0
		if b.car != null:
			b.car.rolls = false
			b.car.driven = b.riders.has(0)
			b.car.brake_input = 0.0
			b.car.handbrake_input = 0.0
			b.car.wake()
	parted.emit(l, why)


## Takes hands off the bodies; the link itself stays. They come back in the next step if both are there.
func _let(l: Link) -> void:
	if l.joint.is_valid():
		PhysicsServer3D.free_rid(l.joint)
		l.joint = RID()
	if not l.guarded.is_empty():
		if is_instance_valid(l.guarded[0]) and is_instance_valid(l.guarded[1]):
			(l.guarded[0] as PhysicsBody3D).remove_collision_exception_with(l.guarded[1])
		l.guarded = []
	var a = cars.rows.get(l.by)
	var b = cars.rows.get(l.what)
	if a != null and a.car != null:
		a.car.trailing = 0.0
		a.car.rig = Vector3.ZERO
		if l.kind == DECK and not a.car is Boat:
			_burden(a.car, 0.0, Vector3.ZERO, Vector3.ZERO)
	if b != null and b.car is Trailer:
		(b.car as Trailer).stand(true)
		b.car.driven = false


## The same two, on other terms: from the rails to the road or back.
func _change(l: Link, kind: int) -> void:
	if l.joint.is_valid():
		PhysicsServer3D.free_rid(l.joint)
		l.joint = RID()
	l.kind = kind
	l.heel = Vector3.INF


## Host: the car in front was hit or its driver is gone, or it found the lane again. True: something changed.
func on_terms(l: Link, a: Object) -> bool:
	var kind := RAIL if a.trip != null or sails(a) else BALL
	if l.kind == kind or l.kind != RAIL and l.kind != BALL:
		return false
	_change(l, kind)
	if a.car != null:
		a.car.trailing = 0.0
		a.car.rig = Vector3.ZERO
	if cars.rows.has(l.what):
		cars._keep(cars.rows[l.what])
	_tell(&"tow", l.pack())
	return true


## Host: somebody ran into that trailer. Off the rails with whoever pulls it, and it has its weight at once.
func struck(b: Object) -> void:
	var a = cars.rows.get(b.pulled.by) if b.pulled != null and b.pulled.kind == RAIL else null
	if a != null and a.trip != null:
		cars.hurt.emit(a)
		on_terms(b.pulled, a)


## Without any physics of its own: it is where whatever has it is.
static func rides(r: Object) -> bool:
	return r.pulled != null and (r.pulled.kind == DECK or r.pulled.kind == RAIL or r.pulled.kind == FERRY)


static func sails(r: Object) -> bool:
	return r.pulled != null and r.pulled.kind == FERRY


## Does it go where something on rails goes, however many of them are in between?
func railed(r: Object) -> bool:
	for n in MOST:
		if r == null or r.trip != null:
			return r != null
		if r.pulled == null:
			return false
		r = cars.rows.get(r.pulled.by)
	return false


## Host: hook it up and tell everybody.
func link(l: Link) -> void:
	_add(l)
	cars._keep(cars.rows[l.what])
	_tell(&"tow", l.pack())


func cut(what: int, why: String = "") -> void:
	if not links.has(what):
		return
	_cut(what, why)
	if cars.rows.has(what):
		cars._keep(cars.rows[what])
	_tell(&"tow_cut", [what, why])


func _tell(m: StringName, x: Array) -> void:
	for peer: int in Net.players:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(m, x, peer)


## It tore off where it is worked out. A guest asks, the host does it.
func _off(l: Link, why: String) -> void:
	if Net.is_host():
		cut(l.what, why)
	elif not _asked.has(l.what):
		_asked[l.what] = 0.0
		Net.calls.send(&"tow_off", [l.what, why])


func _claimed(from: int, x: Array) -> void:
	if not Net.is_host() or x.size() != 2 or not x[0] is int or not x[1] is String or not links.has(x[0]):
		return
	var l: Link = links[x[0]]
	if String(x[1]) in ["snap", "roll", "knock", "seat"] and (driver(cars.rows.get(l.by)) == from or driver(cars.rows.get(l.what)) == from):
		cut(l.what, x[1])


# ------------------------------------------------------------------------------------------------------- whose it is
## The one in front that takes this one along. A car on a strap with somebody at its own wheel goes its own way.
func head(r: Object) -> Object:
	for n in MOST:
		if r == null or r.pulled == null or r.pulled.kind == STRAP and int(r.riders.get(0, 0)) != 0:
			break
		var a = cars.rows.get(r.pulled.by)
		if a == null:
			break
		r = a
	return r


## The player whose machine works it out, 0 = nobody's: the host's.
func driver(r: Object) -> int:
	var h := head(r)
	return int(h.riders.get(0, 0)) if h != null else 0


## Everything behind it that has physics of its own.
func train(r: Object) -> Array:
	var out: Array = []
	for n in MOST:
		var b = cars.rows.get(r.tows) if r.tows != 0 else null
		if b == null or head(b) != head(r):
			break
		out.append(b)
		r = b
	return out


## m that what it pulls sticks out behind it.
func tail(r: Object) -> float:
	var m := 0.0
	for b: Object in train(r):
		var s: Dictionary = Models.row(b.model).shape
		m += float(s.back) - float(s.nose) + (0.0 if b.pulled.kind == BALL else b.pulled.long)
	return m


## kg on wheels behind it.
func weight(r: Object) -> float:
	var kg := 0.0
	for n in MOST:
		var b = cars.rows.get(r.tows) if r.tows != 0 else null
		if b == null or b.car == null:
			break
		kg += b.car.mass
		r = b
	return kg


# ----------------------------------------------------------------------------------------------------------- each step
func step(dt: float) -> void:
	for peer: int in cars.players.bodies:
		var b: Body = cars.players.bodies[peer]
		if b.mode == Body.Mode.RIDE and b.spot == 0:
			last[peer] = b.ride
	if links.is_empty():
		return
	var t0 := Cost.begin()
	for what: int in _asked.keys():
		_asked[what] += dt
		if float(_asked[what]) > 1.0:
			_asked.erase(what)
	for l: Link in links.values():
		var a = cars.rows.get(l.by)
		var b = cars.rows.get(l.what)
		if l.kind == FERRY and b != null:
			if b.pulled != l:
				_mark(l)
			_on_ferry(l, b)
			continue
		if a == null or b == null:
			if Net.is_host():
				cut(l.what, "gone")
			continue
		if b.pulled != l:              # a row that has just come to this machine
			_mark(l)
		if Net.is_host() and b.trip != null:      # a tow truck has it now
			cut(l.what, "gone")
			continue
		if Net.is_host() and on_terms(l, a):
			continue
		match l.kind:
			BALL: _on_ball(l, a, b)
			RAIL: follow(l, a, b, dt)
			STRAP: _on_strap(l, a, b, dt)
			DECK: _on_deck(l, a, b, dt)
	Cost.end(&"towing", t0)


func _both(l: Link, a: Object, b: Object) -> bool:
	return a.car != null and b.car != null and cars.ours(a) and cars.ours(b) and not a.car.freeze and not b.car.freeze


func _on_ball(l: Link, a: Object, b: Object) -> void:
	if Net.is_host() and head(a) == a:
		if b.far != a.far:
			b.far = a.far
	var t: Trailer = b.car as Trailer
	if t == null or a.car == null:
		return
	if not t.jack.disabled:
		t.stand(false)
	if not _both(l, a, b):
		if l.joint.is_valid():
			PhysicsServer3D.free_rid(l.joint)
			l.joint = RID()
		if a.car.freeze and t.freeze:  # both only shown here, each a little late in its own way: on the ball all the same
			var gap: Vector3 = a.car.transform * Pull.hook(Models.row(a.model).shape, 1.0) - t.transform * t.cup()
			if gap.length() < 3.0:
				t.position += gap
		return
	var hook := Pull.hook(Models.row(a.model).shape, 1.0)
	if not l.joint.is_valid():
		if (a.car.transform * hook).distance_to(t.transform * t.cup()) > 1.0:      # they were left apart: it goes to the ball
			_seat(a, b)
		l.joint = Pull.ball(a.car, hook, t, t.cup())
	b.signals = a.signals
	t.light_mode = a.car.light_mode
	t.driven = a.car.driven
	t.abs_on = true
	t.handbrake_input = a.car.handbrake_input if a.car.driven else 0.0
	t.brake_input = Pull.pedal(a.car)
	if t.asleep and not a.car.asleep and a.vel.length() > 0.05:
		t.wake()
	a.car.trailing = weight(a)
	var axle: float = (a.car.wheels[2] as Node3D).position.z
	var own: float = ((t.wheels[0] as Node3D).position.z + (t.wheels[2] as Node3D).position.z) * 0.5
	a.car.rig = Vector3(hook.z - axle, own - t.cup().z, t.transform.basis.z.signed_angle_to(a.car.transform.basis.z, Vector3.UP)) if a.car.driven and help_back else Vector3.ZERO
	if a.car.transform.basis.y.angle_to(t.transform.basis.y) > float(Pull.table().roll):
		_off(l, "roll")


## Where the axles are once the hitch is at `ahead`, `long` m of drawbar behind it, given where they were. back: away from the car.
static func heel_after(heel: Vector3, ahead: Vector3, back: Vector3, long: float) -> Vector3:
	if heel == Vector3.INF or heel.distance_to(ahead) > long * 2.0 or (ahead - heel).dot(back) > 0.0:
		return ahead + back * long
	return ahead + (heel - ahead).normalized() * long


## Behind a car on rails: the axles are pulled after the hitch and never go sideways, which is all a trailer does at this
## pace. Every machine works that out from where it has the car in front.
func follow(l: Link, a: Object, b: Object, dt: float) -> void:
	var sa: Dictionary = Models.row(a.model).shape
	var on: Transform3D = a.xf()
	if a.car != null and a.loose <= 0.0:
		var p: Array = cars.world.to_world(a.car.position)
		on = Transform3D(a.car.transform.basis, Vector3(p[0], p[1], p[2]))
	elif a.trip != null:
		on.origin += a.vel * a.moved
	var hook := Pull.hook(sa, 1.0)
	var ahead := on * Vector3(0, -float(sa.ride), hook.z)
	var long := absf(Trailer.cup_of(Models.row(b.model)).z)
	if l.heel == Vector3.INF and dt > 0.0:
		l.heel = b.at - Basis(b.q).y * float(Models.row(b.model).shape.ride)
	l.heel = heel_after(l.heel, ahead, on.basis.z, long)
	var way := (ahead - l.heel) / long
	var basis := Basis.looking_at(way)
	var turn := (-on.basis.z).signed_angle_to(way, Vector3.UP)
	b.at = l.heel + basis.y * float(Models.row(b.model).shape.ride)
	b.q = basis.get_rotation_quaternion()
	b.vel = way * a.vel.dot(way)
	b.spin = Vector3.UP * a.vel.length() * -sin(turn) / long
	b.moved = 0.0
	b.far = false
	b.signals = a.signals
	var lamps: int = a.look[16] & (3 | cars.F.BRAKE | cars.F.LEFT | cars.F.RIGHT)
	if b.look[16] != lamps:
		b.look[16] = lamps
	var t: Trailer = b.car as Trailer
	if t == null:
		return
	if not t.jack.disabled:
		t.stand(false)
	var at := Transform3D(basis, cars.world.from_world(b.at.x, b.at.y, b.at.z))
	if b.loose > 0.0:                  # hit here, and its own machine hasn't said so yet
		cars._steer_to(b, t, at.origin, b.q, b.vel, dt)
		return
	if not t.freeze:
		t.freeze = true
		t.set_physics_process(false)
		t.driven = false
	t.transform = at
	t.light_mode = lamps & 3
	t.speed = b.vel.dot(way)
	t.follow(dt)


func _on_strap(l: Link, a: Object, b: Object, dt: float) -> void:
	l.pull = 0.0
	if a.car == null or b.car == null:
		return
	var lone: bool = int(b.riders.get(0, 0)) == 0
	if Net.is_host() and lone and b.far != a.far:
		b.far = a.far
	var on_a: bool = cars.ours(a) and not a.car.freeze
	var on_b: bool = cars.ours(b) and not b.car.freeze
	if not on_a and not on_b:
		return
	for r: Object in [a, b]:           # the one another machine drives: where it is now, or the strap pulls at the past
		if not cars.ours(r):
			r.close = minf(r.close + dt * 6.0, 1.0)
	var ha := Pull.hook(Models.row(a.model).shape, 1.0)
	var hb := Pull.hook(Models.row(b.model).shape, l.end)
	var va: Vector3 = a.car.linear_velocity if on_a else a.vel
	var vb: Vector3 = b.car.linear_velocity if on_b else b.vel
	l.pull = Pull.strap(a.car, ha, b.car, hb, va, vb, l.long, on_a, on_b)
	var pa: Vector3 = a.car.transform * ha
	var pb: Vector3 = b.car.transform * hb
	var gap := pa.distance_to(pb)
	if on_a:
		a.car.trailing = weight(a) * smoothstep(100.0, 1500.0, l.pull)
	if on_b and lone:
		b.car.rolls = l.pull > 300.0 or va.length() > 0.25 or vb.length() > 0.25
		if b.car.rolls:
			Pull.follow(b.car, hb, pa, gap, (vb - va).dot((pa - pb).normalized()), Pull.pedal(a.car) if a.car.driven else 0.0)
		b.signals = 12 if a.car.driven else 0      # hazards: F.LEFT | F.RIGHT
	l.over = l.over + 1 if l.pull > float(Pull.table().strap.holds) else 0
	if l.over > 1 or gap > l.long + 5.0:
		_off(l, "snap")


## Where on the deck it is after `t` of its way, in the truck's space: along the ground to the foot of it, then up.
static func place(l: Link, hop: float = 0.0, tip: float = 0.14) -> Transform3D:
	var first := maxf(l.from.origin.distance_to(l.foot.origin), 0.05)
	var then := maxf(l.foot.origin.distance_to(l.seat.origin), 0.1)
	var m := l.t * (first + then)
	if m < first:
		return l.from.interpolate_with(l.foot, m / first)
	var k := minf((m - first) / then, 1.0)
	var at := l.foot.interpolate_with(l.seat, k)
	at.basis = Basis(Vector3.RIGHT, tip * sin(k * PI)) * at.basis
	at.origin.y += hop * sin(k * PI)   # over the tailgate
	return at


func _on_deck(l: Link, a: Object, b: Object, dt: float) -> void:
	if l.way != 0.0:
		var m := maxf(l.from.origin.distance_to(l.foot.origin) + l.foot.origin.distance_to(l.seat.origin), 0.5)
		l.t = clampf(l.t + l.way * dt * float(Pull.table().winch.speed) / m, 0.0, 1.0)
	a.ramp = l.way < 0.0 or l.t < 1.0
	var on_water := Models.boat(b.model)
	var at := place(l, 0.35 if not Models.row(a.model).shape.has("flat") and not on_water else 0.0, 0.04 if on_water else 0.14)
	var on: Transform3D = a.xf() * at
	b.at = on.origin
	b.q = on.basis.get_rotation_quaternion()
	b.vel = a.vel + a.spin.cross(on.origin - a.at)
	b.spin = a.spin
	b.moved = 0.0
	b.far = false
	if a.car != null and not a.car is Boat:      # what a boat carries, it counts itself: src/vehicles/boat/decks.gd
		var up := smoothstep(0.0, 1.0, (at.origin.y - l.foot.origin.y) / maxf(l.seat.origin.y - l.foot.origin.y, 0.1)) if not on_water else smoothstep(0.4, 1.0, l.t)      # the water carries it until then
		_burden(a.car, (b.car.mass if b.car != null else 1400.0) * up, at.origin + Vector3.UP * 0.15, (b.car.inertia if b.car != null else Vector3(1800, 2000, 450)) * up)
	if a.car != null and b.car != null:
		if not b.car.freeze:
			b.car.freeze = true
			b.car.set_physics_process(false)
		if l.guarded.is_empty() or l.guarded[0] != a.car or l.guarded[1] != b.car:
			l.guarded = [a.car, b.car]
			a.car.add_collision_exception_with(b.car)
		b.car.transform = a.car.transform * at
		b.car.speed = 0.0
		b.car.follow(0.0)
	if on_water and b.car != null:
		_ashore(b, dt)
	if Net.is_host() and (l.way < 0.0 and l.t <= 0.0 or on_water and l.t >= 1.0 and _swims(b)):
		cut(l.what)


## Its speed is none, as the wheels see it: who gets out steps onto a deck that goes along (src/world/boats.gd).
func _on_ferry(l: Link, b: Object) -> void:
	var f := Boats.of(-l.by)
	if f == null or f.line == null:
		if Net.is_host():
			cut(l.what, "gone")
		return
	var on := f.xf * l.seat
	b.at = on.origin
	b.q = on.basis.get_rotation_quaternion()
	b.vel = Vector3.ZERO
	b.spin = Vector3.ZERO
	b.moved = 0.0
	b.far = false
	if b.car != null:
		if not b.car.freeze:
			b.car.freeze = true
			b.car.set_physics_process(false)
		b.car.transform = f.hull.transform * l.seat
		b.car.speed = 0.0
		b.car.follow(0.0)


## A boat on a trailer: nothing of it runs, and what water there is in it goes out through the plug.
func _ashore(b: Object, dt: float) -> void:
	var c: Boat = b.car as Boat
	c.tied = false
	c.adrift = 0.0
	c.driven = false
	c.drivetrain.running = false
	c.screw = 0.0
	c.under = 0.0
	c.planing = 0.0
	if Net.is_host():
		c.fill = maxf(c.fill - dt / 25.0, 0.0)


## The trailer went down under it, truck and all: then it swims.
func _swims(b: Object) -> bool:
	return Sea.height(b.at.x, b.at.z) > b.at.y + 0.7


## m of water over the ground at the tail of that trailer. The ground is where its wheels say it is: no map knows the ramps.
func _water(a: Object, behind: float = 0.0) -> float:
	var s: Dictionary = Models.row(a.model).shape
	var p: Vector3 = a.xf() * Vector3(0, -float(s.ride), float(s.back) + behind)
	return Sea.height(p.x, p.z) - p.y


func _deep_enough(a: Object, b: Object) -> bool:
	return b.car is Boat and _water(a) > (b.car as Boat).draws() * float(Pull.table().boat.deep)


## Where it is once it swims, `out` m behind the trailer's tail, in the trailer's space.
func _afloat(a: Object, b: Object, out: float) -> Transform3D:
	var s: Dictionary = Models.row(a.model).shape
	var own: Dictionary = Models.row(b.model).shape
	var way := Basis(Vector3.UP, atan2(Basis(a.q).z.x, Basis(a.q).z.z))
	var p: Vector3 = a.xf() * Vector3(0, 0, float(s.back) + out - float(own.nose))
	var low: float = (b.car as Boat).draws() if b.car is Boat else float(own.ride)
	p.y = Sea.height(p.x, p.z) + float(own.ride) - low
	return a.xf().affine_inverse() * Transform3D(way, p)


## The weight of what stands on it, how hard that is to turn (own: by itself, kg m2), and springs that were made for it.
func _burden(c: Object, kg: float, at: Vector3, own: Vector3) -> void:
	if absf(c.deck_kg - kg) > 5.0 or c.asleep and absf(c.deck_kg - kg) > 0.01:
		c._mass_t = 0.0
		c.wake()
	c.deck_kg = kg
	c.deck_at = at
	if not _springs.has(c):
		if kg <= 0.0:
			return
		_springs[c] = [c.wheels[2].spring_k, c.wheels[3].spring_k, c.inertia]
	var d: Vector3 = at - c._com
	var both: float = kg * c._dry_mass / (kg + c._dry_mass)
	var want: Vector3 = (_springs[c][2] as Vector3) + own + Vector3(d.y * d.y + d.z * d.z, d.x * d.x + d.z * d.z, d.x * d.x + d.y * d.y) * both
	if not c.inertia.is_equal_approx(want):
		c.inertia = want
	for i in 2 if not c is Trailer else 0:
		c.wheels[2 + i].spring_k = float(_springs[c][i]) * (1.0 + kg / 1300.0)
	if kg <= 0.0:
		_springs.erase(c)


## Host or whoever has it: the trailer goes to where its cup is over the ball.
func _seat(a: Object, b: Object) -> void:
	var to: Vector3 = a.car.transform * Pull.hook(Models.row(a.model).shape, 1.0) - b.car.transform.basis * Trailer.cup_of(Models.row(b.model))
	b.car.put(Transform3D(b.car.transform.basis, to))


func _knocked(r: Object, dv: float) -> void:
	if dv < float(Pull.table().knock) or links.is_empty():
		return
	for l: Link in links.values():
		if l.kind == BALL and (l.what == r.id or l.by == r.id) and cars.ours(r):
			_off(l, "knock")


# --------------------------------------------------------------------------------------------- what hands find to do
func _still(r: Object) -> bool:
	return r.car != null and r.trip == null and not r.npc and r.vel.length() < 0.5


func _name(r: Object) -> String:
	return String(Models.row(r.model).name).get_slice(" ", 1).to_upper()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## What somebody on foot with empty hands could do here: {do, car, text, at, s} or {}, as src/vehicles/life/life.gd has it.
func offer(b: Body) -> Dictionary:
	if b.holds != 0 or b.stance == Body.Stance.CROUCH:
		return {}
	var at := b.at()
	var work: Dictionary = Pull.table().work
	var best := [REACH, {}]
	var try := func(what: int, id: int, p: Vector3, text: String, s: float) -> void:
		var d := _flat(p, at)
		if d < float(best[0]) and absf(p.y - at.y) < 1.8:
			best[0] = d
			best[1] = {"do": what, "car": id, "text": text, "at": p, "s": s}
	for r in cars.near_:
		var boat := Models.boat(r.model)
		if r.at.distance_squared_to(at) > (90.0 if not boat else 500.0) or not _still(r):
			continue
		var shape: Dictionary = Models.row(r.model).shape
		var l: Link = r.pulled
		if l != null:
			var a = cars.rows.get(l.by)
			if a == null or a.vel.length() > 0.5 or l.kind == DECK and Models.boat(a.model):
				continue
			match l.kind:
				BALL: try.call(Do.UNHITCH, r.id, r.xf() * Trailer.cup_of(Models.row(r.model)), "UNHITCH IT", float(work.unhitch))
				STRAP:
					for p: Vector3 in [r.xf() * Pull.hook(shape, l.end), a.xf() * Pull.hook(Models.row(a.model).shape, 1.0)]:
						try.call(Do.UNTIE, r.id, p, "TAKE THE STRAP OFF", float(work.unstrap))
				DECK:
					if boat and l.way >= 0.0 and l.t >= 1.0:
						var deep := _deep_enough(a, r)
						for p: Vector3 in _spots(a):
							try.call(Do.LOWER, r.id, p, "LET IT FLOAT" if deep else "TOO SHALLOW", float(work.lower) if deep else 0.0)
					elif l.way >= 0.0 and l.t >= 1.0:
						var room := _clear(a, r, l)
						for p: Vector3 in _spots(a):
							try.call(Do.LOWER, r.id, p, "LET IT DOWN" if room else "NO ROOM BEHIND IT", float(work.lower) if room else 0.0)
			continue
		if Models.trailer(r.model):
			var cup: Vector3 = r.xf() * Trailer.cup_of(Models.row(r.model))
			if _flat(cup, at) < REACH:
				var a = _ball_near(r, cup)
				if a == null:
					try.call(Do.HITCH, r.id, cup, "BACK A TRUCK UP TO IT", 0.0)
				elif r.car.mass > Pull.rating(a.model, String(Models.row(a.model)["class"])):
					try.call(Do.HITCH, r.id, cup, "TOO HEAVY FOR THE " + _name(a), 0.0)
				else:
					try.call(Do.HITCH, r.id, cup, "HITCH IT TO THE " + _name(a), float(work.hitch))
			continue
		if not r.riders.is_empty():
			continue
		if boat:
			var under = _cradle_near(r)
			if under != null:
				var ready := _water(under) > 0.12
				for p: Vector3 in _spots(under):
					try.call(Do.WINCH, r.id, p, "WINCH THE %s UP" % _name(r) if ready else "TOO SHALLOW", float(work.winch) if ready else 0.0)
			continue
		if Models.bike(r.model):
			if _bed_near(r) != null:
				try.call(Do.WINCH, r.id, r.at, "LOAD IT UP", float(work.load))
			continue
		var truck = _deck_near(r)
		if truck != null:
			for e: float in [-1.0, 1.0]:
				try.call(Do.WINCH, r.id, r.xf() * Pull.hook(shape, e), "WINCH IT UP", float(work.winch))
			for p: Vector3 in _spots(truck):
				try.call(Do.WINCH, r.id, p, "WINCH THE %s UP" % _name(r), float(work.winch))
			continue
		var tie := _tie_near(r, b)
		if not tie.is_empty():
			try.call(Do.TIE, r.id, tie.at, "STRAP IT TO THE " + _name(tie.by), float(work.strap))
	if b.loose != null and b.loose.get(&"ties") != null:
		var heavy: Array = b.loose.ties.heavy_near(at)
		if not heavy.is_empty():
			try.call(Do.STOW, int(heavy[1]), b.loose.middle(int(heavy[0]) + 1), "LOAD IT UP", float(work.stow))
	return best[1]


## The ball a trailer's cup could go on.
func _ball_near(t: Object, cup: Vector3) -> Object:
	var best: Object = null
	var least := float(Pull.table().reach)
	for a in cars.near_:
		if a == t or not _still(a) or a.tows != 0 or Models.bare(a.model) or Pull.rating(a.model, String(Models.row(a.model)["class"])) <= 0.0 or a.decked != 0 and Models.trailer(a.model):
			continue
		var d := _flat(a.xf() * Pull.hook(Models.row(a.model).shape, 1.0), cup)
		if d < least and Basis(a.q).z.dot(Basis(t.q).z) > 0.3 and absf(a.at.y - t.at.y) < 1.5:
			least = d
			best = a
	return best


## The flat bed that car stands behind.
func _deck_near(r: Object) -> Object:
	var own: Dictionary = Models.row(r.model).shape
	var half := (float(own.back) - float(own.nose)) * 0.5
	var t: Dictionary = Pull.table().winch
	for a in cars.near_:
		var s: Dictionary = Models.row(a.model).shape
		if a == r or not s.has("flat") or a.decked != 0 or not _still(a) or _full(a) or not a.pulled == null and a.pulled.kind != BALL or half * 2.0 > float(s.bed[1]) - float(s.bed[0]) + 1.4:
			continue
		var l: Vector3 = a.xf().affine_inverse() * r.at
		var back := l.z - half - float(s.back)
		if back > -0.6 and back < float(t.reach) and absf(l.x) < float(t.aside) and absf(l.y) < 1.6 and absf(Basis(a.q).z.dot(Basis(r.q).z)) > cos(float(t.rad)):
			return a
	return null


## The trailer that boat lies behind, if it is one for boats as long and as heavy as that.
func _cradle_near(r: Object) -> Object:
	var own: Dictionary = Models.row(r.model).shape
	var t: Dictionary = Pull.table().boat
	var best: Object = null
	var least := float(t.reach)
	for a in cars.near_:
		var s: Dictionary = Models.row(a.model).shape
		if not s.has("cradle") or a.decked != 0 or not _still(a) or float(own.back) - float(own.nose) > float(s.cradle.longest):
			continue
		var row: Dictionary = Models.row(a.model).trailer
		if r.car.mass > float(row.gross) - float(row.mass):
			continue
		var l: Vector3 = a.xf().affine_inverse() * r.at
		var way: Vector3 = Basis(a.q).inverse() * Basis(r.q).z
		var gap := l.z - float(s.back) - lerpf(float(own.width) * 0.5, -float(own.nose), absf(way.z))
		if gap > -3.0 and gap < least and absf(l.x) < float(t.aside):
			least = gap
			best = a
	return best


## The pickup or trailer that bike stands behind or beside the tail of.
func _bed_near(r: Object) -> Object:
	var own: Dictionary = Models.row(r.model).shape
	var long := float(own.back) - float(own.nose)
	var best: Object = null
	var least := float(Pull.table().load.reach)
	for a in cars.near_:
		var s: Dictionary = Models.row(a.model).shape
		if a == r or not s.has("bed") or Models.boat(a.model) or a.decked != 0 or not _still(a) or _full(a) or a.pulled != null and a.pulled.kind != BALL:
			continue
		if long > float(s.back) - float(s.bed[0]) + float(Pull.table().load.over) or Basis(a.q).y.y < 0.9:
			continue
		var d := _flat(a.xf() * Vector3(0, 0, float(s.back) + 0.8), r.at)
		if d < least and absf(a.at.y - r.at.y) < 1.5:
			least = d
			best = a
	return best


func _full(a: Object) -> bool:
	return full.is_valid() and bool(full.call(a.id))


# ------------------------------------------------------------------------------------------------------- from the seat
## What the one at the wheel can do about what hangs on the ball without getting out: "UNHITCH", "HITCH" or "".
func seat_word(r: Object) -> String:
	if r == null or r.car == null or r.vel.length() > 0.6 or Models.bare(r.model):
		return ""
	if r.tows != 0:
		return "UNHITCH"
	var t = _cup_near(r)
	return "HITCH" if t != null else ""


## The trailer whose cup sits right over that car's ball.
func _cup_near(r: Object) -> Object:
	var rated := Pull.rating(r.model, String(Models.row(r.model)["class"]))
	if rated <= 0.0:
		return null
	var ball: Vector3 = r.xf() * Pull.hook(Models.row(r.model).shape, 1.0)
	for t in cars.near_:
		if Models.trailer(t.model) and t.pulled == null and _still(t) and t.car.mass <= rated:
			var cup: Vector3 = t.xf() * Trailer.cup_of(Models.row(t.model))
			if _flat(cup, ball) < float(Pull.table().seat) and _ball_near(t, cup) == r:
				return t
	return null


## The driver's button. A guest asks the host.
func from_seat(r: Object) -> void:
	match seat_word(r):
		"UNHITCH": _off(links[r.tows], "seat")
		"HITCH":
			if Net.is_host():
				_couple(r, _cup_near(r))
			else:
				Net.calls.send(&"tow_on", [r.id])


## Host: that trailer goes onto that ball.
func _couple(a: Object, t: Object) -> void:
	if a == null or t == null or links.has(t.id):
		return
	cars.put(t, a.xf() * Pull.hook(Models.row(a.model).shape, 1.0) - Basis(t.q) * Trailer.cup_of(Models.row(t.model)), t.q)
	var l := Link.new()
	l.what = t.id
	l.kind = BALL
	l.by = a.id
	link(l)


## m above the road of the floor something stands on.
static func floor_of(s: Dictionary) -> float:
	return float(s.get("flat", 0.58 if s.has("trailer") else 0.78))


## Beside the deck and behind it: where the levers are.
func _spots(a: Object) -> Array:
	var s: Dictionary = Models.row(a.model).shape
	var out: Array = []
	if s.has("cradle"):                # the winch at the front, where one's feet stay nearly dry
		for k: float in [-1.0, 1.0]:
			out.append(a.xf() * Vector3(k * 0.75, 0.9 - float(s.ride), float(s.cradle.post)))
		return out
	for k: float in [-1.0, 1.0]:
		out.append(a.xf() * Vector3(k * (float(s.width) * 0.5 + 0.25), 0.9 - float(s.ride), lerpf(float(s.bed[0]), float(s.bed[1]), 0.6)))
	out.append(a.xf() * Vector3(0, 0.9 - float(s.ride), float(s.back) + 0.35))
	return out


## Is there room for it behind what it stands on?
func clear_behind(r: Object) -> bool:
	var a = cars.rows.get(r.pulled.by)
	return a != null and _clear(a, r, r.pulled)


func _clear(a: Object, r: Object, l: Link) -> bool:
	var foot: Vector3 = (a.xf() * l.foot).origin
	for o in cars.near_:
		if o != a and o != r and o.at.distance_to(foot) < 3.6:
			return false
	return true


## The car we came in, if this one's nose or tail is near enough to its ball: {by, end, at, gap}.
func _tie_near(r: Object, b: Body) -> Dictionary:
	var a = cars.rows.get(int(last.get(cars.players.bodies.find_key(b), 0)))
	if a == null or a == r or a.car == null or not _still(a) or a.tows != 0 or Models.bare(a.model) or head(a) == r or r.tows == a.id:
		return {}
	var ball: Vector3 = a.xf() * Pull.hook(Models.row(a.model).shape, 1.0)
	var out := {}
	var least := float(Pull.table().strap.reach)
	for e: float in [-1.0, 1.0]:
		var p: Vector3 = r.xf() * Pull.hook(Models.row(r.model).shape, e)
		if p.distance_to(ball) < least:
			least = p.distance_to(ball)
			out = {"by": a, "end": e, "at": p, "gap": least}
	return out if out.is_empty() or _flat(out.at, b.at()) < _flat(ball, b.at()) else {}


## The same while hands are on it, {} when it can't be any more.
func at_work(b: Body, what: int, id: int) -> Dictionary:
	var r = cars.rows.get(id)
	if r == null or not _still(r):
		return {}
	var now := offer(b)
	if now.is_empty() or int(now.do) != what or int(now.car) != id or float(now.s) <= 0.0:
		return {}
	now.text = {Do.HITCH: "HITCHING IT", Do.UNHITCH: "UNHITCHING IT", Do.TIE: "HOOKING IT UP", Do.UNTIE: "UNHOOKING IT", Do.WINCH: "HOOKING IT UP", Do.LOWER: "LETTING IT DOWN", Do.STOW: "LOADING IT"}[what]
	if what == Do.WINCH and Models.bike(r.model):
		now.text = "LOADING IT"
	return now


## Host: hands are done. Returns whether somebody who sees it would think it is theft.
func done(b: Body, what: int, id: int) -> bool:
	var r = cars.rows.get(id)
	if r == null or r.car == null:
		return false
	if what == Do.STOW:
		var heavy: Array = b.loose.ties.heavy_near(b.at())
		if not heavy.is_empty():
			b.loose.ties.tie(int(heavy[0]), int(heavy[1]))
		return false
	var l := Link.new()
	l.what = id
	match what:
		Do.UNHITCH, Do.UNTIE:
			cut(id)
		Do.HITCH:
			var a = _ball_near(r, r.xf() * Trailer.cup_of(Models.row(r.model)))
			if a == null or links.has(id):
				return false
			_couple(a, r)
		Do.TIE:
			var tie := _tie_near(r, b)
			if tie.is_empty() or links.has(id):
				return false
			var s: Array = Pull.table().strap.long
			l.kind = STRAP
			l.by = tie.by.id
			l.end = tie.end
			l.long = clampf(float(tie.gap) + 0.2, float(s[0]), float(s[1]))
			link(l)
			cars.touched.emit(r, "tow", b)
			return not Models.row(tie.by.model).has("works")
		Do.WINCH:
			var a = _bed_near(r) if Models.bike(r.model) else _cradle_near(r) if Models.boat(r.model) else _deck_near(r)
			if a == null or links.has(id):
				return false
			_load(l, a, r)
			link(l)
			cars.touched.emit(r, "tow", b)
			return not Models.row(a.model).has("works")      # a tow truck looks like it is doing its job
		Do.LOWER:
			if links.has(id) and (links[id] as Link).kind == DECK:
				lower(id)
				return false
	return false


## It has always stood there: `r` on the deck or in the bed of `a`.
func seat_on(l: Link, a: Object, r: Object) -> void:
	r.at = a.at
	r.q = a.q
	_load(l, a, r)
	l.from = l.foot
	l.t = 1.0


func _load(l: Link, a: Object, r: Object) -> void:
	var s: Dictionary = Models.row(a.model).shape
	var own: Dictionary = Models.row(r.model).shape
	l.kind = DECK
	l.by = a.id
	l.from = a.xf().affine_inverse() * r.xf()
	if Models.boat(r.model):           # bow first, always: whoever holds the rope turns it round
		l.foot = _afloat(a, r, -1.2)
		l.seat = rest_on(a.model, r.model)
		l.t = 0.0
		l.way = 1.0
		return
	var turned: bool = l.from.basis.z.z < 0.0
	var way := Basis(Vector3.UP, PI) if turned else Basis()
	var mid := (float(own.nose) + float(own.back)) * 0.5 * (-1.0 if turned else 1.0)
	var half := (float(own.back) - float(own.nose)) * 0.5
	l.foot = Transform3D(way, Vector3(0, float(own.ride) - float(s.ride), float(s.back) + half + 0.4 - mid))
	l.seat = Transform3D(way, Vector3(0, floor_of(s) + float(own.ride) - float(s.ride), maxf((float(s.bed[0]) + float(s.bed[1])) * 0.5, float(s.bed[0]) + half) - mid))
	l.t = 0.0
	l.way = 1.0


## Where a boat rests on a cradle, in the trailer's space: its weight a little ahead of the wheels.
static func rest_on(trailer: String, boat: String) -> Transform3D:
	var s: Dictionary = Models.row(trailer).shape
	var own: Dictionary = Models.row(boat).shape
	return Transform3D(Basis(), Vector3(0, float(s.cradle.high) + float(own.ride) - float(s.ride), maxf(float(s.cradle.post) + 0.25 - float(own.nose), -0.95)))


## Host: down it comes again, straight behind.
func lower(id: int) -> void:
	var l: Link = links[id]
	var a = cars.rows.get(l.by)
	var b = cars.rows.get(id)
	if a != null and b != null and Models.boat(b.model):      # the tide isn't where it was
		l.foot = _afloat(a, b, -1.2)
		l.from = _afloat(a, b, 1.0)
	else:
		l.from = l.foot
		l.from.origin.z += 0.6
	l.t = 1.0
	l.way = -1.0
	link(l)
