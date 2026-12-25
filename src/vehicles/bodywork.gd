extends RefCounted
## Who hears about which dent. The rules of what a blow does are in dents.gd.
##
## Whoever works out a car's physics feels its crashes, gathers one over a tenth of a second and makes a blow of it. A
## driver at another machine bends their own car at once and tells the host; the host checks it and gives every blow its
## number. Blows are applied in the host's order everywhere. Row.look carries the number of the last one, so whoever
## missed some (they just joined, or the car was far away) notices and asks for the whole thing.

const Dents := preload("res://src/vehicles/dents.gd")
const Models := preload("res://src/vehicles/models.gd")
const Hull := preload("res://src/vehicles/car/hull.gd")
const GATHER := 0.12               # s one crash lasts
const LEAST := 2.2                 # m/s; less leaves no mark
const HEARD := 420.0               # m from a car within which a player is told at once
const WAIT := 0.6                  # s of being behind before asking
const WIND_HOOD := 31.0            # m/s at which a loose hood flies up
const BARE := 0.17                 # m, the brake disc a car without a wheel stands on

signal bent(row: Object, blow: PackedByteArray)            # after it was applied. An empty blow: everything may differ
signal lost(row: Object, part: int, blow: PackedByteArray) # host: a part came off

class Crash:
	var dv := Vector3.ZERO         # in the car's own space
	var sum := Vector3.ZERO
	var points := PackedVector3Array()
	var weight := 0.0
	var t := 0.0

var cars                           # src/vehicles/cars.gd
var refused := 0
var asked := 0
var _open: Dictionary = {}         # car -> Crash
var _sure: Dictionary = {}         # client: car -> Dents as the host has it, while blows of ours are on their way
var _sent: Dictionary = {}         # client: car -> [blows]
var _since: Dictionary = {}        # client: car -> s it has been behind
var _fast: Dictionary = {}         # car -> s the wind has had at its hood
var _last: Dictionary = {}         # host: car -> ms of the last blow a player reported
var _turn := 0
var _rapped: Dictionary = {}       # host: (car, pane) -> blows it has had


func setup(p_cars: Node) -> void:
	cars = p_cars
	Net.calls.on(&"dent_mine", _claimed, true)
	Net.calls.on(&"dents_of", _wanted, true)
	Net.calls.on(&"dent", _told)
	Net.calls.on(&"dents", _all_told)


func close() -> void:
	for m: StringName in [&"dent_mine", &"dents_of", &"dent", &"dents"]:
		Net.calls.off(m)


func step(dt: float) -> void:
	for id: int in _open.keys():
		var c: Crash = _open[id]
		c.t += dt
		if c.t >= GATHER:
			_open.erase(id)
			var r = cars.rows.get(id)
			if r != null and r.car != null:
				_finish(r, c)
	for r in cars.near_:
		if cars.ours(r) and r.shape != null and not r.car.asleep:
			_wear(r, dt)
	if not Net.is_host() and not cars.near_.is_empty():
		_turn = (_turn + 1) % cars.near_.size()
		_behind(cars.near_[_turn], dt * cars.near_.size())


## Things that go on breaking by themselves.
func _wear(r, dt: float) -> void:
	var s: Dents = r.shape
	if s.part(Dents.Part.HOOD) == Dents.Hang.LOOSE:
		var t := float(_fast.get(r.id, 0.0)) + dt if -r.vel.dot(r.car.basis.z) > WIND_HOOD else 0.0
		_fast[r.id] = t
		if t > 1.2:
			_fast.erase(r.id)
			deal(r, Dents.lose(r.model, Dents.Part.HOOD, Dents.Hang.OFF))


# ------------------------------------------------------------------------------------------------------------- a crash
## A car of ours changed speed by `l` (its own space) in one step.
func felt(r, l: Vector3) -> void:
	if r.car == null or not cars.ours(r) or Models.bare(r.model):      # it was put away in the middle of a step
		return
	var st := PhysicsServer3D.body_get_direct_state(r.car.get_rid())
	var back: Transform3D = r.car.transform.affine_inverse()
	var c: Crash = _open.get(r.id)
	var n := 0
	for i in st.get_contact_count():
		var p := back * st.get_contact_local_position(i)
		var normal := back.basis * st.get_contact_local_normal(i)
		if normal.y > 0.6:             # it came down on its belly
			continue
		if c == null:
			c = Crash.new()
			_open[r.id] = c
		c.points.append(p)
		n += 1
	if n == 0:                         # wheels and springs, or only the ground
		return
	c.dv += l
	c.weight += l.length()


## A post that gave way (src/props/poles.gd) held it at `at` and took `l` off its speed, both in the car's own space.
func pressed(r, l: Vector3, at: Vector3) -> void:
	if r.car == null or not cars.ours(r) or Models.bare(r.model):
		return
	var c := Crash.new()
	c.dv = l
	c.points.append(at)
	_finish(r, c)


## The same for a hit another machine worked out: nothing touches here.
func told_of(r, l: Vector3) -> void:
	if Models.bare(r.model):
		return
	var c: Crash = _open.get(r.id)
	if c == null:
		c = Crash.new()
		_open[r.id] = c
	c.dv += l
	c.weight += l.length()


func _finish(r, c: Crash) -> void:
	var dv := c.dv.length()
	if dv < LEAST:
		return
	if cars.ours(r):
		cars.crashed(r, c.dv)
	var way := c.dv / dv
	var box := Dents.box_of(r.model)
	var at := Vector3.ZERO
	var wide := 0.7
	if c.points.is_empty():
		at = box.get_center() + _to_side(box, -way)
	else:
		for p in c.points:
			at += p
		at /= c.points.size()
		wide = 0.0
		for p in c.points:
			var off := p - at
			wide = maxf(wide, (off - way * off.dot(way)).length())
		# The hull is shorter than the car: out to the bodywork.
		var rel := at - box.get_center()
		var a := 2 if absf(way.z) > absf(way.x) and absf(way.z) > absf(way.y) else (0 if absf(way.x) > absf(way.y) else 1)
		rel[a] = -signf(way[a]) * box.size[a] * 0.5
		at = box.get_center() + rel
	deal(r, Dents.crash(r.model, at.clamp(box.position, box.end), way, dv, clampf(wide, 0.08, 1.6)))


## From the middle of a box to its outside.
static func _to_side(box: AABB, way: Vector3) -> Vector3:
	var k := INF
	for a in 3:
		if absf(way[a]) > 0.001:
			k = minf(k, box.size[a] * 0.5 / absf(way[a]))
	return way * k


# -------------------------------------------------------------------------------------------------------------- bullets
## Host: something fast landed at `at` (world).
func shot(at: Vector3, vel: Vector3) -> void:
	if not Net.is_host():
		return
	for r in cars.near_:
		if Models.boat(r.model) and r.at.distance_squared_to(at) < 49.0:
			var in_: Vector3 = (r.xf() as Transform3D).affine_inverse() * at
			if r.car != null and r.car.body_box().grow(0.15).has_point(in_):
				cars.hole(r, in_)
				return
		if r.at.distance_squared_to(at) > 16.0 or Models.bare(r.model):
			continue
		var back: Transform3D = r.xf().affine_inverse()
		var p := back * at
		if not Dents.box_of(r.model).grow(0.12).has_point(p):
			continue
		var way := (back.basis * vel).normalized()
		var s: Dents = shape(r)
		var g := s.pane_at(p, way)
		if g < 0 or g == Dents.WIND or s.pane(g) != Dents.Pane.GONE:
			deal(r, Dents.shot(r.model, p, way, g if g >= 0 else 255))
		return


## Host: a fist, an elbow or a bat on a window. A side window goes at the second blow; a windshield only laughs.
func punched(at: Vector3, vel: Vector3) -> void:
	if not Net.is_host():
		return
	for r in cars.near_:
		if r.at.distance_squared_to(at) > 16.0 or Models.bare(r.model):
			continue
		var back: Transform3D = r.xf().affine_inverse()
		var p := back * at
		var way := (back.basis * vel).normalized()
		if not Dents.box_of(r.model).grow(0.12).has_point(p):
			continue
		var g := shape(r).pane_at(p, way)
		if g <= Dents.BACK or r.shape.pane(g) == Dents.Pane.GONE:
			return
		var key := Vector2i(r.id & 0x7fffffff, g)
		_rapped[key] = int(_rapped.get(key, 0)) + 1
		if int(_rapped[key]) >= 2:
			_rapped.erase(key)
			deal(r, Dents.shot(r.model, p, way, g))
		return


# ----------------------------------------------------------------------------------------------------------- the blows
func shape(r) -> Dents:
	if r.shape == null:
		r.shape = Dents.new(r.model)
	return r.shape


## A blow to a car that is ours to judge.
func deal(r, b: PackedByteArray) -> void:
	if Models.bare(r.model):           # nothing on it to bend: it lies there or it rides
		return
	if Net.is_host():
		_rule(r, b)
		return
	if not _sure.has(r.id):
		_sure[r.id] = shape(r).copy()
		_sent[r.id] = []
	(_sent[r.id] as Array).append(b)
	_do(r, b)
	Net.calls.send(&"dent_mine", [r.id, b])


## Host: this happened. Everybody near hears of it.
func _rule(r, b: PackedByteArray) -> void:
	var was := shape(r).parts
	if not _do(r, b):
		return
	for peer: int in Net.players:
		if peer == Net.my_peer() or not Net.is_ready(peer):
			continue
		var to := Net.interest_of(peer)
		if to != null and to.distance(r.at.x, r.at.z) < HEARD or int(r.riders.get(0, 0)) == peer:
			Net.calls.send(&"dent", [r.id, r.shape.number, b], peer)
	for p in 12:
		if was >> (p * 2) & 3 != Dents.Hang.OFF and r.shape.part(p) == Dents.Hang.OFF:
			lost.emit(r, p, b)


func _do(r, b: PackedByteArray) -> bool:
	if not shape(r).apply(b):
		return false
	_feel(r, b)
	fit(r)
	if b[0] == Dents.Kind.FIX and r.car != null:
		r.car.damage.mend()
	bent.emit(r, b)
	return true


## What a bullet or a crash does to more than the looks, on the machine that has the physics.
func _feel(r, b: PackedByteArray) -> void:
	if r.car == null or not cars.ours(r) or b[0] != Dents.Kind.SHOT or b[10] != 255:
		return
	var p: Vector3 = r.shape.where(b)
	for i in 4:
		var w = r.car.wheels[i]
		var hub := Vector3(w.position.x, w.position.y - w.susp_length, w.position.z)
		if absf(p.x - hub.x) < 0.4 and Vector2(p.y - hub.y, p.z - hub.z).length() < w.radius + 0.03:
			w.leak = maxf(w.leak, 7.0)
			r.car.wake()
			return
	if p.z < float(Models.row(r.model).shape.nose) + 0.45 and r.car.fluids.breaks:
		r.car.fluids.radiator_leak = maxf(r.car.fluids.radiator_leak, 1.2)


## A player says what happened to the car they drive.
func _claimed(from: int, d: Array) -> void:
	if d.size() != 2 or not d[0] is int or not d[1] is PackedByteArray or not Net.is_host():
		return
	var r = cars.rows.get(d[0])
	var b: PackedByteArray = d[1]
	if r == null or Models.bare(r.model):
		return
	var now := Clock.play_s
	var kind := b[0] if b.size() == Dents.BLOW else 255
	var may: bool = int(r.riders.get(0, 0)) == from and kind in [Dents.Kind.CRASH, Dents.Kind.PART] and now - float(_last.get(r.id, -1.0)) > 0.06
	# Nobody loses more speed than they and the other one had.
	if not may or kind == Dents.Kind.CRASH and Dents.speed_of(b) > 6.0 + r.fastest * 2.2 + _fastest_by(r):
		refused += 1
		Net.calls.send(&"dents", [r.id, shape(r).bytes()], from)
		return
	_last[r.id] = now
	_rule(r, b)


func _fastest_by(r) -> float:
	var most := 0.0
	for o in cars.near_:
		if o != r and o.at.distance_squared_to(r.at) < 400.0:
			most = maxf(most, o.fastest)
	return most * 1.5


func _told(_from: int, d: Array) -> void:
	if Net.is_host():
		return
	var r = cars.rows.get(d[0])
	if r == null:
		return
	var b: PackedByteArray = d[2]
	var s: Dents = _sure.get(r.id, shape(r))
	if s.number % 255 + 1 != int(d[1]):
		_ask(r)
		return
	if not _sure.has(r.id):
		_do(r, b)
		return
	s.apply(b)
	var mine: Array = _sent[r.id]
	var at := mine.find(b)
	var next: bool = at == 0
	if at >= 0:
		mine.remove_at(at)
	if not next or mine.is_empty():
		var now: Dents = s if mine.is_empty() else s.copy()
		for m: PackedByteArray in mine:
			now.apply(m)
		r.shape = now
		fit(r)
		bent.emit(r, PackedByteArray())
	if mine.is_empty():
		_sure.erase(r.id)
		_sent.erase(r.id)


## The whole of it: this car as the host has it.
func _all_told(_from: int, d: Array) -> void:
	var r = cars.rows.get(d[0])
	if r == null or Net.is_host():
		return
	_sure.erase(r.id)
	_sent.erase(r.id)
	_since.erase(r.id)
	r.shape = null
	if (d[1] as PackedByteArray).is_empty() or not shape(r).restore(d[1]):
		r.shape = null
	fit(r)
	bent.emit(r, PackedByteArray())


func _wanted(from: int, d: Array) -> void:
	var r = cars.rows.get(d[0]) if d.size() == 1 and d[0] is int else null
	if r != null and Net.is_host():
		Net.calls.send(&"dents", [r.id, r.shape.bytes() if r.shape != null else PackedByteArray()], from)


## Client: do we have what the host has?
func _behind(r, dt: float) -> void:
	if not Game.cars.has(r.id):
		return
	var x := Game.cars.extra(r.id)
	if x.size() != cars.LOOK:
		return
	var s: Dents = _sure.get(r.id, r.shape)
	if x[22] == (s.number if s != null else 0):
		_since.erase(r.id)
		return
	var t := float(_since.get(r.id, 0.0 if _sure.has(r.id) else WAIT)) + dt
	_since[r.id] = t
	if t > WAIT:
		_ask(r)


func _ask(r) -> void:
	_since[r.id] = -1.0
	asked += 1
	Net.calls.send(&"dents_of", [r.id])


## The simulated car follows its bodywork: what can touch things is as short as it looks, and a missing wheel is missed.
func fit(r) -> void:
	if r.car == null or Models.bare(r.model):
		return
	var s: Dents = r.shape
	var c = r.car
	Hull.bend(c, s.moved if s != null else Callable())
	for i in 4:
		var w = c.wheels[i]
		var how: int = s.part(Dents.Part.WHEEL0 + i) if s != null else 0
		if how == Dents.Hang.LOOSE and c.damage.arm[i] < 0.7:
			c.damage.arm[i] = 0.7
			c.damage._apply_arm(i)
		var bare: bool = how == Dents.Hang.OFF
		if bare != w.has_meta(&"bare"):
			if bare:
				w.set_meta(&"bare", [w.radius, w.grip_scale])
				w.radius = BARE
				w.grip_scale *= 0.45
				w.psi_cold = 4.0
				w.leak = 0.0
				w.flat = true
				c.damage.shaft[i] = 0.0
			else:
				w.radius = w.get_meta(&"bare")[0]
				w.grip_scale = w.get_meta(&"bare")[1]
				w.remove_meta(&"bare")
				w.flat = false
				w.psi_cold = 32.0
				c.damage.shaft[i] = 1.0
			c.damage._apply_shafts()
			c.wake()


func forget(id: int) -> void:
	for d: Dictionary in [_open, _sure, _sent, _since, _fast, _last]:
		d.erase(id)
