extends RefCounted
## Cars that run into each other when one of them is worked out on another machine.
##
## Each machine works out the crash with its own car in it at once, so nobody waits for the network to feel a hit:
##   1. Someone else's car that is about to touch one of ours comes `loose` here: it gets its weight and its wheels back and
##      Jolt works out the crash. Without that it would be a wall.
##   2. Afterwards it is led back, softly, to where its own machine says it went.
##   3. What our car did to theirs goes to whoever drives it, through the host, who checks that it can be true. They add
##      only what their own machine hasn't already given them. So both get the harder of the two hits, never both.

const Models := preload("res://src/vehicles/models.gd")
const NEAR := 32.0                 # m from one of ours within which others are shown where they are now
const HOLD := 0.35                 # s loose without anything happening
const BACK := 0.9                  # s from the last touch until it is all the other machine's again
const SAME := 0.9                  # s within which two hits between the same cars are one
const TELL := 4                    # steps of a hit gathered before it is told
const LEAST := 0.4                 # m/s; less isn't worth a message

class Knock:
	var dv := Vector3.ZERO         # what the car got here
	var spin := Vector3.ZERO
	var age := 0.0
	var steps := 0
	var told := false

var cars                           # src/vehicles/cars.gd
var told := 0                      # hits sent, for tests
var taken := 0                     # hits that added something
var refused := 0                   # host
var _knocks: Dictionary = {}       # [id of the car that got it, id of the other] -> Knock
var _was: Dictionary = {}          # id -> [velocity, spin] a step ago


func setup(p_cars: Node) -> void:
	cars = p_cars
	Net.calls.on(&"car_hit", _told, true)


func close() -> void:
	Net.calls.off(&"car_hit")


## Before the cars get their turn: who comes loose, and what the last step did.
func step(dt: float) -> void:
	for key: Array in _knocks.keys():
		var k: Knock = _knocks[key]
		k.age += dt
		if k.age > SAME:
			_knocks.erase(key)
	var theirs: Array = []
	for r in cars.near_:
		if r.pulled != null and (r.pulled.kind == 2 or r.pulled.kind == 4):      # Towing.DECK, FERRY: part of the truck, or of the boat
			continue
		if not cars.ours(r):
			r.close = move_toward(r.close, 0.0, dt * 2.0)
			theirs.append(r)
	if theirs.is_empty():
		_was.clear()
		return
	# Who could be hit or do the hitting here. Those that stand asleep come after, for cars that aren't on rails: traffic
	# keeps to its lanes and never runs into something parked.
	var awake: Array = []
	var still: Array = []
	for o in cars.near_:
		if cars.ours(o) or o.loose > 0.0:
			(still if o.car.asleep and cars.ours(o) else awake).append(o)
	for t in theirs:
		t.loose = maxf(t.loose - dt, 0.0)
		t.struck += dt
		var here: Vector3 = t.car.position
		var v: Vector3 = t.vel
		for list: Array in ([awake] if (t.trip != null or cars.towing.railed(t)) and t.loose <= 0.0 else [awake, still]):
			for o in list:
				if o == t:
					continue
				var d: float = here.distance_squared_to(o.car.position)
				if d > NEAR * NEAR:
					continue
				var by: float = v.distance_to(o.vel)
				if by > 0.3 and cars.ours(o):
					t.close = minf(t.close + dt * 4.0, 1.0)
				if d < (6.5 + by * 0.07) * (6.5 + by * 0.07) and _about_to(t, o):
					t.loose = HOLD
	for t in theirs:
		if t.loose > 0.0 and not t.car.freeze:
			_judge(t, dt)
	_was.clear()
	for r in cars.near_:
		if not r.car.freeze:
			_was[r.id] = [r.car.linear_velocity, r.car.angular_velocity]


## Do the two boxes, seen from above, meet within a few steps?
static func _about_to(a, b) -> bool:
	var by: Vector3 = b.vel - a.vel
	if by.length() < 0.25:
		return false
	var gap := 0.12
	var ahead := by * 0.06
	var xa: Transform3D = a.car.transform
	var xb: Transform3D = b.car.transform
	var sa: Dictionary = Models.row(a.model).shape
	var sb: Dictionary = Models.row(b.model).shape
	if absf(xa.origin.y - xb.origin.y) > 2.2:
		return false
	var ha := Vector2(float(sa.width) * 0.5, (float(sa.back) - float(sa.nose)) * 0.5)
	var hb := Vector2(float(sb.width) * 0.5, (float(sb.back) - float(sb.nose)) * 0.5)
	var ca := xa * Vector3(0, 0, (float(sa.back) + float(sa.nose)) * 0.5)
	var cb := xb * Vector3(0, 0, (float(sb.back) + float(sb.nose)) * 0.5)
	for axis: Vector3 in [xa.basis.x, xa.basis.z, xb.basis.x, xb.basis.z]:
		var n := Vector3(axis.x, 0, axis.z).normalized()
		var reach := absf(n.dot(xa.basis.x)) * ha.x + absf(n.dot(xa.basis.z)) * ha.y + absf(n.dot(xb.basis.x)) * hb.x + absf(n.dot(xb.basis.z)) * hb.y + gap
		var d := n.dot(cb - ca)
		var e := d + n.dot(ahead)
		if minf(absf(d), absf(e)) > reach and signf(d) == signf(e):
			return false
	return true


## What the last step did to a loose car and to those of ours that touch it.
func _judge(t, _dt: float) -> void:
	var st := PhysicsServer3D.body_get_direct_state(t.car.get_rid())
	var touching: Dictionary = {}
	for i in st.get_contact_count():
		var o := st.get_contact_collider_object(i) as Node
		if o != null and o.has_meta(&"car"):
			touching[int(o.get_meta(&"car"))] = true
	for id: int in touching:
		var o = cars.rows.get(id)
		if o == null or o.car == null:
			continue
		t.struck = 0.0
		t.loose = HOLD
		if not cars.ours(o):
			continue
		if Net.is_host():
			if t.trip != null:
				cars.hurt.emit(t)          # no longer on its rails: ours from the next step on
			else:
				cars.towing.struck(t)
		_count(t, id)
		_count(o, t.id)
	for key: Array in _knocks:
		var k: Knock = _knocks[key]
		if int(key[0]) != t.id or k.told or not cars.ours(cars.rows.get(key[1])):
			continue
		k.steps += 1
		if k.steps >= TELL:
			k.told = true
			if k.dv.length() > LEAST:
				_tell(t, int(key[1]), k)


func _count(r, by: int) -> void:
	if not _was.has(r.id):
		return
	var key := [r.id, by]
	var k: Knock = _knocks.get(key)
	if k == null:
		k = Knock.new()
		_knocks[key] = k
	k.dv += r.car.linear_velocity - (_was[r.id][0] as Vector3)
	k.spin += r.car.angular_velocity - (_was[r.id][1] as Vector3)


## [the car that was hit, by which, dv, spin]
func _tell(t, by: int, k: Knock) -> void:
	told += 1
	var word := [t.id, by, k.dv, k.spin]
	if Net.is_host():
		var who := int(t.riders.get(0, 0))
		if who != 0 and who != Net.my_peer():
			Net.calls.send(&"car_hit", word, who)
	else:
		Net.calls.send(&"car_hit", word)


func _told(from: int, d: Array) -> void:
	if d.size() != 4 or not d[0] is int or not d[1] is int or not d[2] is Vector3 or not d[3] is Vector3:
		return
	var r = cars.rows.get(d[0])
	var o = cars.rows.get(d[1])
	if r == null or o == null or r == o:
		return
	var dv: Vector3 = d[2]
	var spin: Vector3 = d[3]
	if Net.is_host():
		if not _likely(from, r, o, dv, spin):
			refused += 1
			return
		var who := int(r.riders.get(0, 0))
		if r.far and who != 0 and who != from:
			Net.calls.send(&"car_hit", d, who)
			return
	if r.trip != null:
		cars.hurt.emit(r)
	elif Net.is_host():
		cars.towing.struck(r)
	if cars.ours(r):
		_take(r, int(d[1]), dv, spin)


## Host: can this be? The one who says it drives the other car, the two are side by side, and nobody gets more out of a
## crash than went into it.
func _likely(from: int, r, o, dv: Vector3, spin: Vector3) -> bool:
	if int(o.riders.get(0, 0)) != from or not dv.is_finite() or not spin.is_finite() or spin.length() > 20.0:
		return false
	return r.at.distance_to(o.at) < 9.0 + (r.vel - o.vel).length() * 0.4 and dv.length() < 3.0 + 1.5 * maxf((r.vel - o.vel).length(), maxf(o.fastest, r.fastest) * 1.3)


func _take(r, by: int, dv: Vector3, spin: Vector3) -> void:
	if r.car == null:
		return
	var way := dv.normalized()
	var key := [r.id, by]
	var k: Knock = _knocks.get(key)
	var got := clampf(k.dv.dot(way), 0.0, dv.length()) if k != null else 0.0
	var rest := dv.length() - got
	if k == null:
		k = Knock.new()
		_knocks[key] = k
	k.dv += way * rest
	k.told = true
	if rest < LEAST:
		return
	taken += 1
	if r.car.freeze:
		cars._let_loose(r)
	r.car.wake()
	r.car.linear_velocity += way * rest
	r.car.angular_velocity += spin * (rest / dv.length())
	cars.bodywork.told_of(r, r.car.basis.inverse() * (way * rest))


## A loose car's own step: Jolt has it, and it is led to where its machine says it is the more the longer the hit is ago.
## to, q: there, now. Local.
func lead(r, to: Vector3, q: Quaternion, vel: Vector3, dt: float) -> void:
	var c = r.car
	var k := smoothstep(0.25, BACK, r.struck)
	if c.position.distance_to(to) > 5.0:
		c.position = to
		c.linear_velocity = vel
		return
	k = maxf(k, 0.1)
	var want: Vector3 = vel + (to - c.position) * 5.0
	var a: Vector3 = (want - c.linear_velocity) * minf(9.0 * k * dt, 1.0)
	c.linear_velocity += Vector3(a.x, a.y * 0.3, a.z)
	c._prev_velocity = c.linear_velocity          # being led isn't being hit
	var off: Quaternion = (q * c.quaternion.inverse()).normalized()
	if off.w < 0.0:
		off = -off
	var turn: Vector3 = off.get_axis() * off.get_angle() if off.get_angle() > 0.001 else Vector3.ZERO
	c.angular_velocity += (r.spin + turn * 5.0 - c.angular_velocity) * minf(9.0 * k * dt, 1.0)
