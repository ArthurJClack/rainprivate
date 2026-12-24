extends RefCounted
## An officer at the wheel of a car that is off the traffic's rails: follows where the one they chase was seen to drive, goes
## for them once close, backs out when stuck, or just stops. Give it to a row's `pilot` (src/vehicles/cars.gd).

const Pilot := preload("res://src/vehicles/pilot.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const FAST := 34.0                 # m/s at most

var pilot := Pilot.new()
var halt := false                  # stand on the brakes
var lead := Vector3.INF            # where they are now, INF = out of sight
var lead_v := Vector3.ZERO
var fast := FAST                   # m/s, this one
var stuck := 0.0                   # s it has been going nowhere
var tries := 0
var _back := 0.0                   # s it still reverses
var _side := 1.0


func setup(world: Node3D) -> void:
	pilot.world = world
	pilot.top = FAST
	pilot.side = 6.0


## The way they went, from the point nearest to us on.
func follow(trail: PackedVector3Array, from: Vector3) -> void:
	var k := 0
	var least := INF
	for i in trail.size():
		var d := trail[i].distance_squared_to(from)
		if d <= least + 1.0:
			least = d
			k = i
	var p := PackedVector3Array([from])
	var last := from
	for i in range(k + 1, trail.size()):
		if trail[i].distance_to(last) > 3.5:
			p.append(trail[i])
			last = trail[i]
	if p.size() < 2 and not trail.is_empty() and trail[-1].distance_to(from) > 3.5:
		p.append(trail[-1])            # past all of it but the end
	pilot.points = p
	pilot.at = 1
	pilot.done = p.size() < 2


func drive(c: Car, dt: float) -> void:
	c.driven = true
	c.handbrake_input = 0.0
	if not c.drivetrain.running:
		c.drivetrain.crank()
	if halt:
		_stand(c, dt)
		return
	if _back > 0.0:
		_back -= dt
		if not c.manual():
			c.select(Car.Sel.REVERSE)
		c.throttle_input = 0.55
		c.brake_input = 0.0
		c.steer_input = _side
		if _back <= 0.0:
			c.brake_input = 1.0
			c.select(Car.Sel.DRIVE)
		return
	var p := c.global_position
	var at := Vector3(p.x + pilot.world.offset_x, p.y, p.z + pilot.world.offset_z)
	var close := lead != Vector3.INF and at.distance_to(lead) < 26.0
	if close:
		# Right at them, a little ahead of where they are: beside or into their rear corner.
		var to := lead + lead_v * clampf(at.distance_to(lead) / 30.0, 0.1, 0.8)
		if at.distance_to(to) > 3.0:
			pilot.points = PackedVector3Array([at, to, to + (to - at).normalized() * 14.0])
			pilot.at = 1
			pilot.done = false
		pilot.top = minf(lead_v.length() + 5.0, fast)
	else:
		pilot.top = fast
	pilot.drive(c, dt)
	if not close and pilot.done:
		_stand(c, dt)
	elif c.throttle_input > 0.0 and c.speed < pilot.top - 3.0 and absf(c.steer_input) < 0.25:
		c.throttle_input = maxf(c.throttle_input, 0.95)
	stuck = stuck + dt if absf(c.speed) < 0.6 and c.throttle_input > 0.2 else maxf(stuck - dt, 0.0)
	if stuck > 1.4:
		stuck = 0.0
		tries += 1
		_back = 1.3
		_side = -signf(c.steer_input) if absf(c.steer_input) > 0.1 else -_side


func _stand(c: Car, dt: float) -> void:
	c.throttle_input = 0.0
	c.brake_input = 0.95
	c.steer_input = move_toward(c.steer_input, 0.0, dt * 2.0)
