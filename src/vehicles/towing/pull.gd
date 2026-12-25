extends RefCounted
## What one car does to another through a strap or a ball. No list, no network: src/vehicles/towing/towing.gd has those.

const Car := preload("res://src/vehicles/car/car.gd")
const PATH := "res://data/vehicles/towing.json"

static var _table: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _table


## The hook at that end of a car, its own space. end: -1 the front, 1 the back (where the ball is).
static func hook(shape: Dictionary, end: float) -> Vector3:
	var ball: Array = table().ball
	var z := float(shape.nose) if end < 0.0 else float(shape.back) + float(ball[1])
	return Vector3(0, float(ball[0]) - float(shape.ride), z)


## kg that model is made to pull, 0 = no ball on it.
static func rating(model: String, kind: String) -> float:
	var t := table()
	return float((t.cars as Dictionary).get(model, (t.hitch as Dictionary).get(kind, 0)))


## A ball and a cup, held by Jolt. a, b: where it sits in either body.
static func ball(a: PhysicsBody3D, at_a: Vector3, b: PhysicsBody3D, at_b: Vector3) -> RID:
	var j := PhysicsServer3D.joint_create()
	PhysicsServer3D.joint_make_pin(j, a.get_rid(), at_a, b.get_rid(), at_b)
	PhysicsServer3D.joint_disable_collisions_between_bodies(j, false)      # it folds until they touch
	return j


## One step of a strap: N in it, the way it pulls `b` (toward a). Pushes only what `on_a`, `on_b` say is worked out here.
static func strap(a: Car, at_a: Vector3, b: Car, at_b: Vector3, vel_a: Vector3, vel_b: Vector3, long: float, on_a: bool, on_b: bool) -> float:
	var pa := a.global_transform * at_a
	var pb := b.global_transform * at_b
	var to := pa - pb
	var d := to.length()
	if d <= long or d < 0.01:
		return 0.0
	to /= d
	var t: Dictionary = table().strap
	var apart := (vel_a - vel_b).dot(to)
	var n := maxf((d - long) * float(t.k) + apart * float(t.c), 0.0)
	for c: Car in [a, b]:
		if n > 300.0 and c.asleep and (on_a if c == a else on_b):
			c.wake()
	if on_a:
		a.apply_force(-to * n, pa - a.global_position)
	if on_b:
		b.apply_force(to * n, pb - b.global_position)
	return n


## What the front wheels of a car on a strap do: they turn toward the pull, and somebody has a foot over the brake.
## closing: m/s it gains on the car in front, lights: how hard that one brakes.
static func follow(b: Car, at_b: Vector3, toward: Vector3, gap: float, closing: float, lights: float) -> void:
	var l := b.global_transform.affine_inverse() * toward - at_b
	var end := -signf(at_b.z)          # pulled by its tail the wheels do nothing useful
	b.steer_input = clampf(atan2(l.x, maxf(-l.z, 0.3)) / 0.6, -1.0, 1.0) if end > 0.0 else 0.0
	# As much as it takes to be no faster than the car in front before there is a meter left.
	var need := closing * closing / (2.0 * maxf(gap - 1.0, 0.15)) if closing > 0.0 else 0.0
	b.brake_input = clampf(maxf(need / 5.0 if need > 0.8 else 0.0, lights if closing > -0.3 else 0.0), 0.0, 1.0)
	b.handbrake_input = clampf(b.brake_input * 1.5 - 0.5, 0.0, 0.7)      # its engine is off, and with it the help for the pedal


## Trailer brakes: what the pedal of the car in front asks for.
static func pedal(c: Car) -> float:
	if c.auto_reverse and not c.manual() and c.selector == Car.Sel.REVERSE:
		return c.throttle_input
	return c.brake_input
