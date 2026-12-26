extends RefCounted
## Somebody at the helm who isn't a player. Knows where to go or whom to stay beside, and gives a boat what a hand on the
## wheel and one on the throttle would: src/vehicles/cars.gd calls drive() for whoever is a row's `pilot`. Keeps out of the
## way of everybody else, off the land and away from the docks. Host only. docs/systems/afloat.md

const Car := preload("res://src/vehicles/car/car.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Sea := preload("res://src/world/sea.gd")
const EAST := -318.0               # x: from here on it is piers and docks
const WEST := -1000.0              # and nobody goes out further than this
const DEEP := -2.2                 # m: ground higher than that is no place for a boat
const THINKS := 6                  # steps between two looks around
const SIDES := [0.0, 0.4, 0.8, 1.2, 1.7, 2.3]      # rad, what it tries when the way ahead is no good
const LINE := 11.0                 # m a rope is thrown
const BRAKES := 1.1                # m/s2 it counts on to stop
const ROOM := 5.0                  # m it leaves to other boats

var to := Vector3.INF              # where to
var speed := 8.0                   # m/s it would like
var reach := 14.0                  # m from there that count as there
var stay := false                  # stops: engine at idle, bow where it is
var prey: Cars.Row = null          # somebody to get alongside of
var shove := false                 # and to lean on
var others := Callable()           # -> [[at, vel, how big, id], ...]
var id := 0                        # of its own boat
var there := false
var beside := false                # alongside, and going as fast as they do
var line := false                  # a rope over to them
var _k := 0
var _side := 0.0                   # of the prey: 1 its right
var _off := 0.0                    # rad it goes round something
var _slow := 1.0
var _by := 1.0                     # round which side of the land it goes: it sticks to one
var _steer := 0.0


## Is that a place where a boat can be?
static func wet(x: float, z: float) -> bool:
	if x > EAST or x < WEST:
		return false
	if Sea.floor_.is_empty():
		return true
	return z > Sea.fz0 + 60.0 and z < Sea.fz0 + (Sea.fh - 1) * Sea.fcell - 60.0 and Sea.ground(x, z) < DEEP


## Nothing but water from one to the other?
static func open_way(a: Vector3, b: Vector3) -> bool:
	var n := ceili(Vector2(b.x - a.x, b.z - a.z).length() / 25.0)
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if not wet(p.x, p.z):
			return false
	return true


func drive(c: Car, dt: float) -> void:
	var b := c as Boat
	c.driven = true
	if b.oars() == false and not c.drivetrain.running and c.drivetrain._starter <= 0.0:
		c.drivetrain.crank()
	var at := c.position + b.offset
	var f := -c.global_transform.basis.z
	var ahead := Vector3(f.x, 0.0, f.z).normalized()
	var vel := Vector3(c.linear_velocity.x, 0.0, c.linear_velocity.z)
	var way := Vector3.ZERO
	var want := 0.0
	beside = false
	if prey != null:
		var s := _alongside(b, at, ahead, vel)
		way = s[0]
		want = s[1]
	elif to != Vector3.INF and not stay:
		way = (to - at) * Vector3(1, 0, 1)
		there = way.length() < reach
		want = 0.0 if there and reach < 9.0 else minf(speed, maxf(sqrt(2.0 * BRAKES * way.length()), 1.6) if reach < 9.0 or way.length() > 30.0 else speed)
	if way.length() < 0.05:
		way = ahead
	way = way.normalized()
	_k -= 1
	if _k <= 0:
		_k = THINKS
		_look_out(at, way, vel, b)
	way = way.rotated(Vector3.UP, -_off)
	want *= _slow
	var off := atan2(-ahead.cross(way).y, ahead.dot(way))      # + = to the right
	want *= lerpf(1.0, 0.45, smoothstep(0.5, 2.2, absf(off)))
	if prey == null and reach < 5.0 and (to - at).length() < 24.0:
		want = minf(want, lerpf(want, 0.4, smoothstep(0.35, 1.0, absf(off))))      # turns on the spot, or it goes round and round it
	var turn := clampf(off * 1.7 + c.angular_velocity.y * 0.7, -1.0, 1.0) if want > 0.3 else 0.0
	_steer = move_toward(_steer, turn, dt * 3.5)
	c.steer_input = _steer
	var v := vel.dot(ahead)
	var e := want - v
	var hold := pow(clampf(want / float(b.boat.top), 0.0, 1.0), 0.8) * 0.85
	c.throttle_input = clampf(hold + e * 0.28, 0.0, 1.0) if want > 0.3 else 0.0
	c.brake_input = clampf(-e * 0.3 - 0.15, 0.0, 1.0) if e < -0.6 and v > 0.4 else 0.0
	if c.brake_input > 0.0:
		c.throttle_input = 0.0
	if v < 5.0 and want > 0.3 and not b.oars():      # slowly it hardly answers the wheel: a bit ahead, a bit astern, and round it goes
		b.apply_torque(Vector3.UP * (clampf(-off, -0.8, 0.8) * 0.75 - b.angular_velocity.y) * b.inertia.y * 1.6 * (1.0 - absf(v) / 5.0))
	if line and prey != null and prey.at.distance_to(at) < LINE:
		_make_fast(b, at, vel)


## [which way, how fast] to come up beside the prey and stay there.
func _alongside(b: Boat, at: Vector3, ahead: Vector3, vel: Vector3) -> Array:
	var pv := prey.vel * Vector3(1, 0, 1)
	var pf := -prey.xf().basis.z * Vector3(1, 0, 1)
	pf = pv.normalized() if pv.length() > 2.0 else pf.normalized()
	var right := pf.cross(Vector3.UP)
	var from := (at - prey.at) * Vector3(1, 0, 1)
	var d := from.length()
	var lat := from.dot(right)
	if _side == 0.0 or d > 40.0 or lat * _side < -3.0:
		_side = 1.0 if lat >= 0.0 else -1.0
		if not wet(prey.at.x + right.x * _side * 5.0, prey.at.z + right.z * _side * 5.0):
			_side = -_side
	var gap := _gap(b)
	var slot := prey.at + right * _side * (gap if not shove else gap * 0.35)
	var off := (slot - at) * Vector3(1, 0, 1)
	var top := float(b.boat.top)
	beside = d < gap + 4.5 and vel.distance_to(pv) < 2.6
	if d > 30.0:                       # where they will be
		var lead := clampf(d / maxf(top - pv.length() * 0.4, 6.0), 0.0, 5.0)
		return [off + pv * lead, minf(pv.length() + sqrt(2.0 * BRAKES * (d - 14.0)) + 1.0, top)]
	if pv.length() < 2.5:
		if off.length() < 1.6:
			return [pf if ahead.dot(pf) >= 0.0 else -pf, 0.0]
		return [off, clampf(off.length() * 0.4, 0.9, 7.0)]
	return [off + pf * (9.0 + pv.length() * 0.9), clampf(pv.length() + clampf(off.dot(pf) * 0.6, -6.0, 9.0), 0.0, top)]


func _gap(b: Boat) -> float:
	return (float(b.row.shape.width) + float(Models.row(prey.model).shape.width)) * 0.5 + 0.55


## A line fore and aft: the sea moves both of them as one.
func _make_fast(b: Boat, at: Vector3, vel: Vector3) -> void:
	var pf := (-prey.xf().basis.z * Vector3(1, 0, 1)).normalized()
	var slot := prey.at + pf.cross(Vector3.UP) * _side * _gap(b)
	var f := -b.global_transform.basis.z
	var on := pf if pf.dot(f) >= 0.0 else -pf
	b.apply_central_force((((slot - at) * Vector3(1, 0, 1)).limit_length(3.0) * 0.55 - (vel - prey.vel * Vector3(1, 0, 1)) * 0.9) * b.mass)
	b.apply_torque(Vector3.UP * (Vector3(f.x, 0, f.z).normalized().cross(on).y * 0.9 - b.angular_velocity.y * 0.9) * b.inertia.y)


## What is in the way: land and docks first, then everybody else.
func _look_out(at: Vector3, way: Vector3, vel: Vector3, b: Boat) -> void:
	_off = 0.0
	_slow = 1.0
	var v := vel.length()
	var near := prey != null and (prey.at - at).length() < 30.0
	if not near:
		var far := 18.0 + v * 4.0
		if to != Vector3.INF and prey == null:
			far = minf(far, maxf((to - at).length(), 6.0))
		var ok := false
		for k in SIDES.size() * 2 - 1:
			var a: float = SIDES[(k + 1) / 2] * (_by if k % 2 == 1 else -_by)
			if _clear(at, way.rotated(Vector3.UP, -a), far):
				_off = a
				_by = signf(a) if a != 0.0 else _by
				_slow = lerpf(1.0, 0.55, clampf(absf(a), 0.0, 1.0))
				ok = true
				break
		if not ok:                     # in a corner: slowly, to wherever it is deepest
			_slow = 0.35
			var best := INF
			for i in 8:
				var w := Vector3.FORWARD.rotated(Vector3.UP, i * PI * 0.25)
				var g := Sea.ground(at.x + w.x * 16.0, at.z + w.z * 16.0) + maxf(at.x + w.x * 16.0 - EAST, 0.0)
				if g < best:
					best = g
					_off = atan2(-way.cross(w).y, way.dot(w))
	if not others.is_valid():
		return
	var line_ := way.rotated(Vector3.UP, -_off)
	var right := line_.cross(Vector3.UP)
	var go := line_ * maxf(v, 2.0)
	var most := 0.0
	for o: Array in others.call():
		if int(o[3]) == id or prey != null and int(o[3]) == prey.id:
			continue
		if prey == null and reach < 5.0 and int(o[3]) == 0 and ((o[0] as Vector3) - to).length() < 4.0:
			continue                   # that is who they came for
		var p := ((o[0] as Vector3) - at) * Vector3(1, 0, 1)
		var d := p.length()
		var room := float(o[2]) + float(b.row.shape.width) * 0.5 + ROOM
		if d > 90.0 or d < 0.1:
			continue
		var rel := (o[1] as Vector3) * Vector3(1, 0, 1) - go
		var t := clampf(-p.dot(rel) / maxf(rel.length_squared(), 0.01), 0.0, 9.0)
		var miss := p + rel * t
		if miss.length() > room:
			continue
		var k := (1.0 - d / 95.0) * (1.0 - t / 12.0)
		if k <= most:
			continue
		most = k
		var by := miss.dot(right)
		# Head on both go to starboard, as everybody at sea does. Otherwise behind them.
		var turn := 1.0 if absf(by) < 2.0 else -signf(by)
		_off += turn * lerpf(0.25, 1.25, k)
		if d < room + 6.0 and p.dot(line_) > 0.0:
			_slow = 0.3


func _clear(at: Vector3, w: Vector3, far: float) -> bool:
	var n := ceili(far / 9.0)
	for i in range(1, n + 1):
		if not wet(at.x + w.x * far * i / n, at.z + w.z * far * i / n):
			return false
	return true
