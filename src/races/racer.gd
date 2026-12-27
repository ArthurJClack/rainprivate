extends RefCounted
## One of the others in a street race, at the wheel: follows the fast line of its course (course.gd), goes round whatever is on the
## road, slows for people on foot, gets things wrong now and then, and backs out when it is stuck. Give it to a row's `pilot`
## (src/vehicles/cars.gd). What the race is about it doesn't know: races.gd tells it when to go and when it is over.

const Underfoot := preload("res://src/world/underfoot.gd")
const Course := preload("res://src/races/course.gd")
const Handling := preload("res://src/vehicles/handling.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const STOP := 4.7                  # m/s2 on the brakes: rough streets have no more
const TOP := 62.0
const GRIP := 1.3                  # x the tires', a player's help has 1.15: what is left over for a wet corner taken wrong
const WET := 0.36                  # of its grip is gone on a soaked road (data/surfaces.json: tarmac, and the tires)
const SQUEEZE := 17.0              # m/s they pass somebody at who leaves little room
const LAG := 0.32                  # s
const SLIP := 0.014                # rad more lock for every m/s2 the front tires have to push
const LOOK := 6                    # steps between two looks at who is in the way
const SEES := 95.0                 # m
const PASS := 2.35                 # m between the middles of two cars side by side
const WHEELS := 1.1                # s ahead it steers for

enum Do { WAIT, GO, STOP }

var course: Course
var row: Cars.Row
var cars: Cars
var job := Do.WAIT
var skill := 0.9                   # 1 = all the tires have
var haste := 1.0                   # what races.gd makes of it when they are far apart
var late := 0.0                    # s it still sleeps at the green light
var _wet := -1.0                   # how wet the road was when it last thought about its pace
var walkers := Callable()          # () -> [where people on foot are, near a race]
var s := 0.0                       # m along the way
var stuck := 0.0                   # s without getting anywhere, all told
var off := 0.0                     # m from its line, for tests
var _fit: Car = null               # the car it has set up for itself
var _hold := 0.0                   # s until it touches the lever again
var _pace := PackedFloat32Array()
var _grip := 7.0                   # m/s2 sideways its tires hold on a dry road
var _dice: RandomNumberGenerator
var _shift := 0.0                  # m beside its line, now
var _want := 0.0                   # and where it wants to be
var _limit := INF                  # m/s because of somebody in front
var _step := 0
var _back := 0.0                   # s it still reverses
var _side := 1.0
var _still := 0.0
var _slip := 0.0                   # s it still brakes too late, or too early
var _by := 1.0                     # by how much
var _next := 0.0                   # s until it gets something wrong again

static var _grips: Dictionary = {}


func setup(p_course: Course, p_cars: Cars, r: Cars.Row, p_skill: float, dice: RandomNumberGenerator) -> void:
	course = p_course
	cars = p_cars
	row = r
	skill = p_skill
	_dice = dice
	_step = r.id % LOOK
	s = course.near(r.at, Course.GRID)
	_grip = grip_of(r.model)
	_next = dice.randf_range(8.0, 25.0)


## data/races/courses.json: what a bench measured, and something careful for a car nobody has.
static func grip_of(model: String) -> float:
	if _grips.is_empty():
		_grips = (JSON.parse_string(FileAccess.get_file_as_string("res://data/races/courses.json")) as Dictionary).grip
	return float(_grips.get(model, _grips.other))


func go() -> void:
	_plan()
	job = Do.GO


## How fast where, on a road as wet as it is now.
func _plan() -> void:
	_wet = Underfoot.wetness
	_pace = course.pace(_grip * skill * skill * (1.0 - _wet * WET), STOP * skill * (1.0 - _wet * WET), TOP)


func drive(c: Car, dt: float) -> void:
	c.driven = true
	if c != _fit:                      # the same help a player has: src/vehicles/handling.gd
		_fit = c
		Handling.apply(c, "arcade", true, true)
		c.auto_reverse = false
		c.esc = "sport"                # "full" brakes for every wobble of the wheel: a light car never got out of first gear
		c.tc_room = 1.0
		c.grip = GRIP
	c.handbrake_input = 0.0
	c.clutch_input = 0.0
	if not c.drivetrain.running:
		c.drivetrain.crank()
	late -= dt
	if job == Do.WAIT or late > 0.0 or _pace.is_empty():
		_stand(c, dt)
		if c.manual():
			c.clutch_input = 1.0       # in first, and ready
		_gears(c, dt)
		return
	_step += 1
	s = course.near(row.at, s, 48.0, course.line)
	if job == Do.STOP:
		if _step % LOOK == 0:
			_look(c.speed)
		_shift = move_toward(_shift, _want, dt * clampf(c.speed * 0.16, 0.0, 4.2))
		_steer(c, dt)
		_stand(c, 0.0)
		c.brake_input = 0.75
		return
	if _back > 0.0:
		_reverse(c, dt)
		return
	if _step % LOOK == 0:
		_look(c.speed)
		if absf(Underfoot.wetness - _wet) > 0.1:
			_plan()
	_err(dt)
	_shift = move_toward(_shift, _want, dt * clampf(c.speed * 0.16, 1.0, 4.2))
	_steer(c, dt)
	var v := c.speed
	var want := minf(_v(s + v * 0.22) * haste * (_by if _slip > 0.0 else 1.0), _limit)
	if off > 3.5:                      # beside its line: first back to it
		want = minf(want, 17.0)
	if v < want:
		c.throttle_input = clampf((want - v) * 0.6 + 0.15, 0.0, 1.0) * (1.0 - 0.55 * clampf(absf(c.steer_input) * 1.6 - 0.35, 0.0, 1.0))
		c.brake_input = 0.0
	else:
		c.throttle_input = 0.0
		c.brake_input = clampf((v - want - 0.4) * 0.3, 0.0, 0.9)
	_gears(c, dt)
	if v > 1.0 and _in_the_way(c):
		c.throttle_input = 0.0
		c.brake_input = 1.0
	_get_unstuck(c, dt)


func _v(at: float) -> float:
	var i := int(at / Course.STEP)
	return _pace[posmod(i, _pace.size()) if course.loop else clampi(i, 0, _pace.size() - 1)]


## m its line lies right of the middle of the road.
func _aside(at: float) -> float:
	var d := course.along(course.line, at) - course.at(at)
	return d.dot(course.dir(at).cross(Vector3.UP))


func _steer(c: Car, dt: float) -> void:
	var here: Array = course.ahead_on(s, 0.1)
	off = absf((row.at - (here[0] as Vector3)).dot((here[1] as Vector3).cross(Vector3.UP)) - _shift)
	var on: Array = course.ahead_on(s, clampf(absf(c.speed) * 0.62, 6.0, 30.0))
	var wide := course.room_at(on[2]) + 0.6
	var line := _aside(on[2])
	var to: Vector3 = on[0] + (on[1] as Vector3).cross(Vector3.UP) * (clampf(line + _shift, minf(-wide, line), maxf(wide, line)) - line)
	# From where it will be by the time the wheels have turned.
	var turned := Basis(Vector3.UP, clampf(row.spin.y, -1.5, 1.5) * LAG) * Basis(row.q)
	var l := turned.inverse() * ((to - row.at - row.vel * LAG) * Vector3(1, 0, 1))
	var bend := 2.0 * l.x / maxf(l.x * l.x + l.z * l.z, 1.0)
	var pull := clampf(bend * c.speed * c.speed, -11.0, 11.0)      # m/s2 sideways: more lock than that takes only scrubs
	bend = clampf(bend, -absf(pull) / maxf(c.speed * c.speed, 0.01), absf(pull) / maxf(c.speed * c.speed, 0.01))
	var ask := clampf((atan(bend * c.wheelbase) + pull * SLIP) / c._steer_lock, -1.0, 1.0)
	if l.z > 0.0:                      # it faces the wrong way
		ask = signf(l.x) if absf(l.x) > 0.1 else 1.0
	c.steer_input = move_toward(c.steer_input, ask, dt * 5.0)
	# At speed the car's own help turns the stick into a share of what the tires have: src/vehicles/car/steering.gd.
	c.stick = clampf(lerpf(ask, pull / (_grip * 1.12), smoothstep(5.0, 9.0, c.speed)), -1.0, 1.0)


# ----------------------------------------------------------------------------------------------------- who is in the way
## Picks the way past them, or how fast it may go behind them.
func _look(v: float) -> void:
	var here := course.dir(s)
	var list: Array = []               # [m ahead, m right of the middle, m/s along the way]
	var far := clampf(v * 2.6, 24.0, SEES)
	for o: Cars.Row in cars.about.values():
		if o == row:
			continue
		var to := o.at - row.at
		var on := to.dot(here)
		if on < -7.0 or on > far + 30.0 or to.length_squared() > (far + 30.0) * (far + 30.0) or absf(to.y) > 5.0:
			continue
		var at := course.near(o.at, s + maxf(on, 0.0))
		var ahead := at - s
		var side := course.dir(at)
		var right := (o.at - course.at(at)).dot(side.cross(Vector3.UP))
		if absf(right) > course.room_at(at) + 3.4:
			continue
		var speed := o.vel.dot(side)
		if (o.at - course.at(at)).dot(side) > 6.0 or ahead < -7.0:
			continue
		list.append([ahead, right, speed, absf(side.dot(-Basis(o.q).z))])
	_limit = INF
	if list.is_empty():
		_want = 0.0
		return
	var now := _aside(s) + _shift
	var best := now
	var least := INF
	var gap: Array = []
	var step := 1.1
	var wide := course.room_at(s + v * 0.7)
	var line := _aside(s + v * 0.7)
	for k in range(-10, 11):
		var x := line + k * step
		if k != 0 and absf(x) > wide + 0.5:
			continue
		var cost := absf(x - line) * 0.35 + absf(x - now) * 0.25
		var first: Array = []
		for one: Array in list:
			var ahead := float(one[0])
			var closing := v - float(one[2])
			if ahead > 6.0 and closing < 1.5:
				if ahead > 14.0:
					continue           # they pull away
			var need := PASS + (0.0 if float(one[3]) > 0.7 else 1.6)      # one that stands across takes up more
			var gone := absf(float(one[1]) - x)
			if gone >= need:
				continue
			var t := maxf(ahead - 4.5, 0.0) / maxf(closing, 1.0)
			if t > 4.0:
				continue
			if ahead < 5.0 and absf(float(one[1]) - now) < need - 0.3 and ahead > 2.5:
				cost += 4.0
			else:
				cost += (need - gone) * 12.0 / (0.4 + t)
			if ahead > 2.0 and (first.is_empty() or ahead < float(first[0])):
				first = one
		if cost < least:
			least = cost
			best = x
			gap = first
	_want = best - line
	for one: Array in list:            # close by somebody: not much faster than they are
		if float(one[0]) > -3.0 and float(one[0]) < 45.0 and absf(float(one[1]) - best) < PASS + 0.9:
			_limit = minf(_limit, maxf(float(one[2]), 0.0) + SQUEEZE + maxf(float(one[0]) - 8.0, 0.0) * 0.35)
	if not gap.is_empty():             # no way past: as fast as whoever is in front, with some room
		_limit = minf(_limit, maxf(sqrt(maxf(2.0 * 3.4 * (float(gap[0]) - 7.5), 0.0)) + maxf(float(gap[2]), 0.0), 0.0 if float(gap[0]) < 6.0 else 2.0))


## Somebody on foot, as close ahead as it takes to stop.
func _in_the_way(c: Car) -> bool:
	if not walkers.is_valid():
		return false
	var on := -Basis(row.q).z
	var side := Basis(row.q).x
	var far := 4.5 + c.speed * c.speed / 13.0
	for w: Vector3 in walkers.call():
		var to := w - row.at
		var d := to.dot(on)
		if d > 0.0 and d < far and absf(to.dot(side)) < 1.4 and absf(to.y) < 2.5:
			return true
	return false


# ------------------------------------------------------------------------------------------------------- what goes wrong
func _err(dt: float) -> void:
	_slip -= dt
	_next -= dt
	if _next > 0.0:
		return
	_next = _dice.randf_range(12.0, 40.0) * (0.4 + skill)
	_slip = _dice.randf_range(0.8, 2.2)
	_by = _dice.randf_range(0.8, 0.9) if _dice.randf() < 0.6 else _dice.randf_range(1.04, 1.1)


func _get_unstuck(c: Car, dt: float) -> void:
	if off > 16.0:                     # somewhere behind the houses
		stuck += dt * 0.7
	if absf(c.speed) < 0.8 and c.throttle_input > 0.1 or c.basis.y.y < 0.5:
		_still += dt
		stuck += dt
	elif c.speed > 5.0:
		stuck = maxf(stuck - dt * 2.0, 0.0)
		_still = 0.0
	if _limit < 1.0 and c.speed < 0.8:
		stuck += dt
		_still += dt
	if _still > 1.5:
		_still = 0.0
		_back = 1.4
		_side = -signf(c.steer_input) if absf(c.steer_input) > 0.15 else (1.0 if _dice.randf() < 0.5 else -1.0)


func _reverse(c: Car, dt: float) -> void:
	_back -= dt
	stuck += dt
	c.brake_input = 0.0
	c.throttle_input = 0.55
	c.steer_input = _side
	if not c.manual():
		c.select(Car.Sel.REVERSE)
	elif c.gear_now() > -1:
		c.shift_down()
	if _back <= 0.0:
		c.brake_input = 1.0
		c.throttle_input = 0.0
		if not c.manual():
			c.select(Car.Sel.DRIVE)


## The gear that pulls best at this speed. By the road, not by the engine: spinning wheels don't mean the next one.
func _gears(c: Car, dt: float) -> void:
	_hold -= dt
	if not c.manual():
		if c.selector != Car.Sel.DRIVE:
			c.select(Car.Sel.DRIVE)
		return
	var d := c.drivetrain
	if d.is_shifting() or _hold > 0.0:
		return
	var g := d.gear
	var turns := absf(c.speed) / maxf(c.wheels[2].radius, 0.1) * 60.0 / TAU
	if g < 1 or g < d.gears.size() and turns * d.gear_ratio(g) > d.redline * 0.93 and c.brake_input < 0.1:
		c.shift_up()
		_hold = 0.35
	elif g > 1 and turns * d.gear_ratio(g - 1) < d.redline * 0.76:
		c.shift_down()
		_hold = 0.12


func _stand(c: Car, dt: float) -> void:
	c.throttle_input = 0.0
	c.brake_input = 0.95
	c.steer_input = move_toward(c.steer_input, 0.0, dt * 2.0)
