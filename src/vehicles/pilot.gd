extends RefCounted
## Drives a car along a line of points: looks ahead by time, slows for bends, and works whatever gearbox the car has the
## way a person would. Give it to a row's `pilot` (src/vehicles/cars.gd) or call drive() yourself.

const Car := preload("res://src/vehicles/car/car.gd")
const Bike := preload("res://src/vehicles/bike/bike.gd")

var points := PackedVector3Array() # world
var world: Node3D                  # src/world/origin.gd, or null when local is world
var top := 13.0                    # m/s on a straight
var side := 3.2                    # m/s2 it takes bends at
var laps := false                  # back to the first point after the last
var done := false
var at := 0                        # the point it is making for
var worst := 0.0                   # m off the line so far
var shifts := 0
var lever := Callable()          # (what: "gear_up" or "gear_down"): someone whose presses count works it, src/vehicles/cars.gd act()
var _wait := 0.0
var _stuck := 0.0


func drive(c: Car, dt: float) -> void:
	c.driven = true
	var p := c.global_position
	if world != null:
		p = Vector3(p.x + world.offset_x, p.y, p.z + world.offset_z)
	var n := points.size()
	if done or n < 2:
		c.throttle_input = 0.0
		c.brake_input = 0.6
		c.steer_input = 0.0
		return
	# Past every point that is behind or close enough.
	var ahead := -c.global_basis.z * Vector3(1, 0, 1)
	while not done and (_flat(points[at] - p).length() < 2.5 or (_flat(points[at] - p).dot(_flat(_next(1) - points[at])) < 0.0)):
		at += 1
		if at >= n:
			at = 0
			done = not laps
	if done:
		return
	var prev := points[at - 1] if at > 0 else (points[n - 1] if laps else p)
	var on := Geometry3D.get_closest_point_to_segment(_flat(p), _flat(prev), _flat(points[at]))
	worst = maxf(worst, on.distance_to(_flat(p)))
	# A point to steer at, so far along the line that it is reached in 0.7 s.
	var left := maxf(absf(c.speed) * 0.7, 5.0)
	var aim := on
	var i := 0
	while left > 0.0 and i < 12:
		var to := _flat(_next(i))
		var d := aim.distance_to(to)
		aim = aim.move_toward(to, left)
		left -= d
		i += 1
	var l := c.global_transform.basis.transposed() * (aim - _flat(p))
	var bend := 2.0 * l.x / maxf(l.length_squared(), 1.0)
	c.steer_input = clampf(atan(bend * c.wheelbase) / c._steer_lock * 1.15, -1.0, 1.0)
	if c is Bike:
		c.steer_input = (c as Bike).stick_for(bend)
	c.stick = c.steer_input
	# As fast as the bends within braking distance allow.
	var want := top
	var way := 0.0
	var a := on
	for k in 14:
		var b := _flat(_next(k))
		var z := _flat(_next(k + 1))
		way += a.distance_to(b)
		if way > 60.0 or b.distance_to(z) < 0.1 or a.distance_to(b) < 0.1:
			break
		var angle := (b - a).angle_to(z - b)
		if angle > 0.05:
			var r := minf(a.distance_to(b), b.distance_to(z)) / (2.0 * tan(angle * 0.5)) + 1.5
			want = minf(want, sqrt(side * r + 2.0 * 3.0 * maxf(way - 4.0, 0.0)))
		a = b
	var v := c.speed
	c.throttle_input = clampf((want - v) * 0.35 + 0.08, 0.0, 0.75) if v < want + 0.3 else 0.0
	c.brake_input = clampf((v - want - 0.8) * 0.25, 0.0, 0.8)
	c.handbrake_input = 0.0
	_gears(c, dt)
	_stuck = _stuck + dt if absf(v) < 0.3 and want > 1.0 else 0.0


func stuck() -> bool:
	return _stuck > 6.0


func _gears(c: Car, dt: float) -> void:
	_wait -= dt
	var d := c.drivetrain
	if not c.manual():
		if c.selector != Car.Sel.DRIVE:
			if lever.is_valid():
				lever.call("gear_up" if c.selector < Car.Sel.DRIVE else "gear_down")
			else:
				c.select(Car.Sel.DRIVE)
		return
	if d.is_shifting() or _wait > 0.0:
		return
	var g := d.gear
	var up := lerpf(2600.0, d.redline * 0.8, c.throttle_input)
	if g < 1 or (g < d.gears.size() and c.rpm() > up and c.throttle_input > 0.05 and c.speed > 2.0):
		_shift(c, 1)
		_wait = 0.6
	elif g > 1 and c.rpm() < 1500.0:
		_shift(c, -1)
		_wait = 0.35


func _shift(c: Car, by: int) -> void:
	shifts += 1
	if lever.is_valid():
		lever.call("gear_up" if by > 0 else "gear_down")
	elif not (c.shift_up() if by > 0 else c.shift_down()):
		shifts -= 1


func _next(k: int) -> Vector3:
	var i := at + k
	return points[posmod(i, points.size()) if laps else mini(i, points.size() - 1)]


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
