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
var prey: Object = null            # the row of their car: closer to now than what was said last
var fast := FAST                   # m/s, this one
var stuck := 0.0                   # s it has been going nowhere
var tries := 0
var job := "follow"                # or box, pit: src/police/pursuit.gd
var ahead := Vector3.FORWARD       # the way their car points
var place := Vector2.ZERO          # box: m to their right, m in front of them
var slot := -1                     # its part in it: behind them, in front, left, right
var in_front := false
var room := 0.0                    # m it leaves between them
var rams := 0                      # how often it went for their rear corner
var walkers := Callable()          # -> [where people on foot are]: nobody gets run over on purpose
var _lean := 0.0                   # s it still leans on them
var _there := 0.0                  # s it has had its place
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
	if prey != null and lead != Vector3.INF:
		lead = prey.at
		lead_v = prey.vel
		ahead = -prey.xf().basis.z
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
	var right := ahead.cross(Vector3.UP)
	if _lean > 0.0:
		_lean -= dt
		c.throttle_input = 1.0 if c.speed < lead_v.length() + 0.4 else 0.2      # stay beside the rear wheel: further up it only shoves
		c.brake_input = 0.0
		c.steer_input = -_side * 0.45
		return
	if lead != Vector3.INF and job == "box" and at.distance_to(lead) < 45.0:
		# Alongside, then closer and slower: they have nowhere to go but down to nothing.
		var to := lead + right * place.x + ahead * place.y
		var past := (at - lead).dot(ahead)
		in_front = past > (3.2 if in_front else 6.0)
		if place.y > 4.0 and not in_front:           # in front of them means round them first
			_side = signf((at - lead).dot(right)) if absf((at - lead).dot(right)) > 1.2 else -1.0
			to = lead + right * _side * 2.9 + ahead * (maxf(past, 0.0) + 9.0)
		var off := at.distance_to(to)
		_there = _there + dt if (off < 5.0 and place.y < 4.0 or in_front and absf((at - lead).dot(right)) < 1.6) else maxf(_there - dt, 0.0)
		var squeeze := clampf(_there / 4.0, 0.0, 1.0)
		to -= right * place.x * 0.25 * squeeze
		# Over to that side at once, and forward from there: there are others in between.
		var line := to - ahead * (to - lead).dot(ahead)
		pilot.points = PackedVector3Array([at, line + ahead * (past + 7.0), line + ahead * (past + 45.0)])
		pilot.at = 1
		pilot.done = false
		var gap := (to - at).dot(ahead)
		pilot.top = clampf(lead_v.length() + clampf(gap * 0.55, -8.0, 8.0) * (1.0 - squeeze * float(in_front)) - 4.5 * squeeze * float(place.y > 4.0), 0.0, fast)
		if in_front and place.y > 4.0 and lead_v.length() < 4.5:
			pilot.top = 0.0
			c.handbrake_input = 1.0
	elif lead != Vector3.INF and job == "pit" and close:
		# The front bumper beside their rear wheel, then the wheel over.
		var lat := (at - lead).dot(right)
		var past := (at - lead).dot(ahead)
		if absf(lat) > 1.4:
			_side = signf(lat)
		var line := lead + right * _side * 2.3
		pilot.points = PackedVector3Array([at, line + ahead * (past + 13.0), line + ahead * (past + 60.0)])
		pilot.at = 1
		pilot.done = false
		# Out from behind them first, then up beside: bumper to bumper there is no getting round.
		var goal := -3.6 if lat * _side > 1.95 else -8.5
		pilot.top = minf(lead_v.length() + clampf((goal - past) * 0.8, -5.0, 6.0) + 0.3, fast)
		if absf(past + 3.6) < 0.6 and lat * _side < 2.9 and lat * _side > 1.7 and absf(lead_v.length() - c.speed) < 4.0:
			_lean = 1.2
			rams += 1
	elif close:
		# Right at them, a little ahead of where they are: beside or into their rear corner.
		var to := lead + lead_v * clampf(at.distance_to(lead) / 30.0, 0.1, 0.8)
		if at.distance_to(to) > 3.0:
			pilot.points = PackedVector3Array([at, to, to + (to - at).normalized() * 14.0])
			pilot.at = 1
			pilot.done = false
		pilot.top = minf(lead_v.length() + 5.0, fast)
		if room > 0.0:                             # the others are getting beside them: stay off their bumper
			pilot.top = clampf(lead_v.length() + (at.distance_to(lead) - 4.7 - room) * 0.7, 0.0, fast)
	else:
		pilot.top = fast if lead == Vector3.INF else minf(lead_v.length() + clampf(at.distance_to(lead) * 0.3, 6.0, 16.0), fast)
	pilot.drive(c, dt)
	if job == "box" and in_front and pilot.top == 0.0:
		_stand(c, dt)                  # and that is where it ends
	elif c.speed > pilot.top + 1.5:
		c.brake_input = maxf(c.brake_input, clampf((c.speed - pilot.top) * 0.16, 0.25, 0.4 if job == "pit" else 0.9))
	if not close and pilot.done:
		_stand(c, dt)
	elif c.throttle_input > 0.0 and c.speed < pilot.top - 3.0 and absf(c.steer_input) < 0.25:
		c.throttle_input = maxf(c.throttle_input, 0.95)
	if c.speed > 1.0 and _in_the_way(at, c):
		c.throttle_input = 0.0
		c.brake_input = 1.0
		return
	stuck = stuck + dt if absf(c.speed) < 0.6 and c.throttle_input > 0.2 else maxf(stuck - dt, 0.0)
	if stuck > 1.4:
		stuck = 0.0
		tries += 1
		_back = 1.3
		_side = -signf(c.steer_input) if absf(c.steer_input) > 0.1 else -_side


## Somebody on foot, as close ahead as it takes to stop.
func _in_the_way(at: Vector3, c: Car) -> bool:
	if not walkers.is_valid():
		return false
	var on := -c.global_basis.z
	var side := c.global_basis.x
	var far := 4.5 + c.speed * c.speed / 13.0
	for w: Vector3 in walkers.call():
		var to := w - at
		var d := to.dot(on)
		if d > 0.0 and d < far and absf(to.dot(side)) < 1.5 and absf(to.y) < 2.5:
			return true
	return false


func _stand(c: Car, dt: float) -> void:
	c.throttle_input = 0.0
	c.brake_input = 0.95
	c.steer_input = move_toward(c.steer_input, 0.0, dt * 2.0)
