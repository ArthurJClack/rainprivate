extends RefCounted
## One officer on foot: a body like everyone's (src/actors/body.gd) and a mind that gives it commands. What to do comes from
## the unit and the case (src/police/police.gd); how to get there, when to draw, shoot, tackle or cuff is decided here.

const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Ids := preload("res://src/core/ids.gd")
const Drains := preload("res://src/police/drains.gd")
const FIRST := 0x1000000           # person numbers from here to twice that: the car's number and the seat say who
const DT := 1.0 / 60.0
const REACH := 1.45                # m at which hands get hold of someone

enum Job { FOLLOW, GO, ASK, BACK, STAND }

var police: Node                   # src/police/police.gd
var unit: RefCounted
var id := 0
var seat := 0
var body: Body = null              # null: in the car
var dead := false
var job := Job.STAND
var goal := Vector3.INF
var sees := 0                      # the suspect they have in sight, 0 = nobody
var seen_for := 0.0                # s without a break
var said: Array = []
var wait := 0.0
var way := PackedVector3Array()    # how to get to the goal
var _way_to := Vector3.INF
var _turn := 0.0                   # s until they feel for a way again
var _yaw := 0.0
var _fire := 0.0                   # s until the next burst
var _burst := 0
var _ready_for := 0.0              # s they have had a reason to shoot
var _off := Vector2.ZERO           # degrees the aim is off
var _pull := false
var _still := 0.0                  # s without getting on
var _was := Vector3.ZERO
var _hop := 0.0
var _grab := 0.0                   # s until the next tackle
var _by_car := 0.0                 # s beside a car that stands, with someone in it
var _aside := 0.0
var below := false                 # they look for somebody who went into a storm drain
var room: RefCounted = null        # the building they are in, and
var goal_room: RefCounted = null   #   the one they want to get to: src/police/indoors.gd
var room_for := Vector3.INF
var steps := PackedVector3Array()  # the way through it, in its own meters
var steps_to := Vector3.INF
var steps_t := 0.0
var step_i := 0
var stuck := 0.0
var around := 0.0
var knock := 0.0                   # s at a locked door
var kick := 0.0                    #   and until the next kick
var face := Vector3.INF            # what they keep an eye on while they wait
var sky: RefCounted = null         # the room whose roof window they are about to look out of: src/crime/skylights.gd
var peek := 0                      # the hiding place they are about to look into: src/crime/hideouts.gd
var sweep := 0.0                   # which way along a storm drain they look, 0 = not made up their mind


static func is_one(person: int) -> bool:
	var n := Ids.number_of(person)
	return Ids.kind_of(person) == Ids.Kind.PERSON and n >= FIRST and n < FIRST * 2


static func id_of(car: int, p_seat: int) -> int:
	return (Ids.Kind.PERSON << Ids.SHIFT) | (FIRST + (Ids.number_of(car) * 2 + p_seat) % FIRST)


## The car they came in.
static func car_of(person: int) -> int:
	return (Ids.Kind.CAR << Ids.SHIFT) | (Ids.number_of(person) - FIRST) / 2


func eye() -> Vector3:
	return body.at() + Vector3.UP * body.eye()


## One step's worth of what they want their body to do.
func think() -> Cmd:
	var c := Cmd.new()
	c.yaw = body.look_yaw
	c.aim_yaw = c.yaw
	if body.mode in [Body.Mode.DOWN, Body.Mode.RISE, Body.Mode.REEL]:
		return c
	_grab -= DT
	_fire -= DT
	wait -= DT
	var at := body.at()
	var t: Dictionary = police.target_of(self)      # {id, body, at, level, armed, shoot} or {}
	if not t.is_empty():
		_after(c, t, at)
	elif job == Job.STAND or goal == Vector3.INF or wait > 0.0:
		_put_away(c)
		_look_round(c, at)
	else:
		_put_away(c)
		_walk_to(c, at, goal, job == Job.FOLLOW or job == Job.BACK)
	body.arms.lit = Drains.dark(self) or police.rooms != null and police.rooms.dark(self)
	if body.arms.lit and c.slot == 0:
		c.slot = body.arms.has(String(police.row_of(self).sidearm))
	return c


## Standing in a room: all of it. Behind a building: at the door they watch.
func _look_round(c: Cmd, at: Vector3) -> void:
	if face != Vector3.INF and face.distance_to(at) < 8.0:
		var to := face - at
		c.yaw = lerp_angle(body.look_yaw, atan2(-to.x, -to.z), 0.12)
	elif room != null:
		c.yaw = body.look_yaw + DT * (2.6 if id & 1 else -2.6)
	c.aim_yaw = c.yaw


func _put_away(c: Cmd) -> void:
	c.slot = body.arms.cur if police.on_edge(self) and body.arms.armed() else 0


## Behind their car, across the road.
func posted() -> bool:
	return unit.state == police.S.HOLD and body != null


## It comes right at them, or past them: aim, and out of the way if it doesn't stop.
func _hold_the_road(c: Cmd, b: Body, at: Vector3, d: float, shoot: bool) -> void:
	# Somebody who brakes for them has understood. They fire at a gun, or at a car that means to go through them.
	var v := b.velocity * Vector3(1, 0, 1)
	var to_me := (at - b.at()) * Vector3(1, 0, 1)
	shoot = shoot and (b.aiming or b.arms.raised > 0.0 or v.length() > 9.0 and d < 34.0 and v.normalized().dot(to_me.normalized()) > 0.94)
	if shoot:
		_shoot(c, b, at, d)
	else:
		c.slot = body.arms.has(String(police.row_of(self).sidearm))
		c.buttons |= Cmd.B.AIM
		var to := b.at() + Vector3.UP - body.barrel()
		c.yaw = atan2(-to.x, -to.z)
		c.aim_yaw = c.yaw
		c.aim_pitch = atan2(to.y, Vector2(to.x, to.z).length())
	c.stance = Body.Stance.CROUCH if d > 12.0 and not shoot else Body.Stance.STAND
	if v.length() < 5.0 or d > v.length() * 1.3:
		return
	var way := v.normalized()
	var off := to_me - way * to_me.dot(way)
	if to_me.dot(way) > 0.0 and off.length() < 4.0:
		var run := off.normalized() if off.length() > 0.2 else way.cross(Vector3.UP)
		c.stance = Body.Stance.STAND
		c.hands = 0
		c.buttons = Cmd.B.SPRINT
		c.yaw = atan2(-run.x, -run.z)
		c.aim_yaw = c.yaw
		c.move = Vector2(0, 1)


# ------------------------------------------------------------------------------------------------------- someone to catch
func _after(c: Cmd, t: Dictionary, at: Vector3) -> void:
	var b: Body = t.body
	var them: Vector3 = b.at()
	var to: Vector3 = (them - at) * Vector3(1, 0, 1)
	var d := to.length()
	var clear := sees == int(t.id)
	_ready_for = _ready_for + DT if bool(t.shoot) and clear else 0.0
	c.slot = body.arms.has(String(police.row_of(self).sidearm)) if int(t.level) >= 2 else 0
	var under := int(police.intent.officer(self)) if police.intent != null else 0
	if under > 0 and int(t.level) >= 2:      # bullets that close: down first
		_ready_for = 0.0
		c = police.intent.duck(c, body, police.intent.from_of(id), under == 2)
		return
	if posted():
		if clear:
			_hold_the_road(c, b, at, d, bool(t.shoot))
		return
	if bool(t.shoot) and clear and d < 48.0:
		_shoot(c, b, at, d)
		# Close enough to hit, far enough to live: they come on, and step aside now and then.
		if d > 17.0:
			_steer(c, at, them, false, 0.75)
		elif d < 6.0 and b.arms.armed():
			c.move = Vector2(0.0, -0.7)
		else:
			_aside -= DT
			if _aside < -1.6:
				_aside = police.dice.randf_range(0.0, 0.7)
				_still = 0.0
			c.move = Vector2((0.8 if (id & 1) == (Clock.tick_count / 90) % 2 else -0.8) if _aside > 0.0 else 0.0, 0.0)
		return
	c.yaw = atan2(-to.x, -to.z)
	if b.mode == Body.Mode.RIDE:
		# To their door, and out with them.
		# Up against a wall or another police car: after a while over the hood, through a window.
		_by_car = _by_car + DT if d < 7.0 and b.velocity.length() < 1.0 else 0.0
		if d > 2.6 + clampf((_by_car - 4.0) * 0.4, 0.0, 3.0):
			_steer(c, at, them, true)
		else:
			police.at_door(self, t, DT)
		return
	if d < REACH and absf(them.y - at.y) < 1.2:
		if b.mode != Body.Mode.DOWN and Vector2(b.velocity.x, b.velocity.z).length() > 3.2 and _grab <= 0.0:
			_grab = 3.5
			police.tackle(self, t)
			c.move = Vector2(0, 1)
			return
		police.hold(self, t, DT)
		return
	if police.skylights != null and police.skylights.lead(self, c, at, them, true):
		return
	if room != null and d > 1.8 and sees != 0:
		_walk_to(c, at, them, true)
	elif clear and d < 14.0 and absf(them.y - at.y) < 1.5:
		_steer(c, at, them, true)
	else:
		_walk_to(c, at, police.trail_end(self, t), true)


## Aim gets better the longer they have someone in sight, worse the faster those move. No shot past anyone else.
func _shoot(c: Cmd, b: Body, at: Vector3, d: float) -> void:
	c.buttons |= Cmd.B.AIM
	var from := body.barrel()
	var mid := b.at() + Vector3.UP * (1.15 if b.stance == Body.Stance.STAND else (0.7 if b.stance == Body.Stance.CROUCH else 0.25))
	if b.mode == Body.Mode.RIDE:
		mid = b.at() + Vector3.UP * 0.95
	var to := mid + b.velocity * (d / 330.0) - from
	var a: Array = police.row_of(self).aim
	var wide := lerpf(float(a[0]), float(a[1]), clampf(_ready_for / 8.0, 0.0, 1.0)) + minf(b.velocity.length() * 0.22, 2.0)
	c.aim_yaw = atan2(-to.x, -to.z) + deg_to_rad(_off.x * wide)
	c.aim_pitch = atan2(to.y, Vector2(to.x, to.z).length()) + deg_to_rad(_off.y * wide * 0.6)
	c.yaw = c.aim_yaw
	c.pitch = c.aim_pitch
	if body.arms.loading > 0.0 or _ready_for < 1.1:
		return
	var mag := int((body.arms.carried[body.arms.cur] as Dictionary).get("mag", 0))
	if mag == 0:
		c.hands |= Cmd.H.RELOAD
		(body.arms.carried[body.arms.cur] as Dictionary).spare = 60
		return
	if _fire <= 0.0:
		var g: Dictionary = police.row_of(self)
		_burst = police.dice.randi_range(int(g.burst[0]), int(g.burst[1]))
		_fire = police.dice.randf_range(float(g.pause[0]), float(g.pause[1])) + _burst * 0.2
	_pull = not _pull and _burst > 0 and body.arms.cool <= 0.0 and body.arms.ads > 0.6
	if _pull:
		_off = Vector2(police.dice.randfn(0.0, 0.6), police.dice.randfn(0.0, 0.6))
		if police.line_free(self, from, body.aim_dir(), b):
			_burst -= 1
			c.hands |= Cmd.H.FIRE
		else:
			_burst = 0


# --------------------------------------------------------------------------------------------------------- getting there
## Along the sidewalks when it is far, straight on when it isn't.
func _walk_to(c: Cmd, at: Vector3, to: Vector3, fast: bool) -> void:
	if police.rooms != null and police.rooms.lead(self, c, at, to, fast):
		return
	if Drains.lead(self, c, at, to):
		return
	if Drains.dark(self):              # nothing to walk around down there
		way.clear()
		if ((to - at) * Vector3(1, 0, 1)).length() > 1.0:
			_steer(c, at, to, fast)
		return
	_go_along(c, at, to, fast)


func _go_along(c: Cmd, at: Vector3, to: Vector3, fast: bool) -> void:
	var d := ((to - at) * Vector3(1, 0, 1)).length()
	if d < 1.0:
		way.clear()
		return
	if _way_to.distance_to(to) > 6.0 or way.is_empty() and d > 22.0 and _way_to != to:
		_way_to = to
		way = police.path(at, to) if d > 22.0 else PackedVector3Array()
	while not way.is_empty() and ((way[0] - at) * Vector3(1, 0, 1)).length() < 1.6:
		way.remove_at(0)
	_steer(c, at, way[0] if not way.is_empty() else to, fast)


## Toward a point, round whatever stands in between; over it when nothing else helps.
func _steer(c: Cmd, at: Vector3, to: Vector3, fast: bool, how: float = 0.95) -> void:
	var want := (to - at) * Vector3(1, 0, 1)
	_turn -= DT
	_hop -= DT
	_still = _still + DT if body.velocity.length() < 0.8 else maxf(_still - DT * 2.0, 0.0)
	if _turn <= 0.0:
		_turn = 0.18
		var ahead := atan2(-want.x, -want.z)
		var foot := at + Vector3.UP * 0.75
		var best := -INF
		for k: float in [0.0, 0.4, -0.4, 0.85, -0.85, 1.4, -1.4, 2.1, -2.1]:
			var yaw := ahead + k
			var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
			var reach := minf(want.length(), 3.2)
			var hit := body._ray(foot, foot + dir * reach)
			var free: float = reach if hit.is_empty() else ((hit.position as Vector3) - foot).length()
			var good := free / maxf(reach, 0.1) * 2.2 - absf(k) * 0.75 + cos(yaw - _yaw) * 0.35
			if _still > 1.2 and k == 0.0 and _still < 3.0:
				good += 2.0            # up against it: over
			if good > best:
				best = good
				_yaw = yaw
	var dir := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	if c.buttons & Cmd.B.AIM == 0:
		c.yaw = lerp_angle(body.look_yaw, _yaw, 0.35)
	var f := Vector3(-sin(c.yaw), 0.0, -cos(c.yaw))
	var r := Vector3(cos(c.yaw), 0.0, -sin(c.yaw))
	c.move = Vector2(dir.dot(r), dir.dot(f)) * how
	if fast:
		c.buttons |= Cmd.B.SPRINT
	if _still > 0.45 and _hop <= 0.0:
		_hop = 0.8
		c.buttons |= Cmd.B.JUMP
