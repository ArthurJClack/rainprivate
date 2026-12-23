extends "res://tools/tests/test_base.gd"
## A raycast-sprung car drives 20 km out and 20 km back under the floating origin. Shifts must not disturb the
## suspension or the camera, and a parked car, a sleeping crate and the ground must be where they were.
## The car is a stand-in (a box on four springs) until the real car sim arrives in 1.5.

const Origin := preload("res://src/world/origin.gd")
const Car := preload("res://tools/tests/spring_car.gd")
const FAR_M := 20_000.0
const SPEED := 100.0
const SLAB := 128.0

var world: Origin
var car: Car
var cam: Node3D
var slabs: Dictionary = {}
var shifts := 0
var _shifted_now := false


func _ready() -> void:
	process_physics_priority = 100
	world = Origin.new()
	add_child(world)
	world.shifted.connect(func(_d: Vector3) -> void:
		shifts += 1
		_shifted_now = true)
	_precision()
	_slab(0)
	_slab(1)
	var parked := Car.new()
	parked.position = Vector3(20.0, 1.0, 6.0)
	world.add_child(parked)
	var crate := RigidBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	crate.add_child(cs)
	crate.position = Vector3(26.0, 0.6, 6.0)
	world.add_child(crate)
	car = Car.new()
	car.position = Vector3(10.0, 1.0, 0.0)
	world.add_child(car)
	cam = Node3D.new()
	world.add_child(cam)
	world.focus = cam
	for i in 180:
		await get_tree().physics_frame
	var parked_at := world.to_world(parked.global_position)
	var crate_at := world.to_world(crate.global_position)
	var rest := car.position.y
	check(rest > 0.4 and rest < 1.0, "the car stands on its springs (%.2f)" % rest)

	await _drive(1.0, rest)
	check(world.offset_x > FAR_M - Origin.SHIFT_AT - 200.0, "the origin followed the car (%.0f)" % world.offset_x)
	await _drive(-1.0, rest)
	for i in 120:
		await get_tree().physics_frame
	note("%d shifts" % shifts)
	check(shifts >= 16, "the origin shifted all the way out and back (%d)" % shifts)
	check(_dist(world.to_world(parked.global_position), parked_at) < 0.02, "the parked car didn't move (%.4f m)" % _dist(world.to_world(parked.global_position), parked_at))
	check(_dist(world.to_world(crate.global_position), crate_at) < 0.02, "the crate didn't move (%.4f m)" % _dist(world.to_world(crate.global_position), crate_at))
	done("ORIGIN")


## Drives to the far end (dir 1) or back to the start (dir -1), comparing steps with a shift to steps without.
func _drive(dir: float, rest: float) -> void:
	var worst_wheel := 0.0
	var worst_shift := 0.0
	var worst_cam := 0.0
	var worst_step := 0.0
	var air := 0
	var goal := FAR_M if dir > 0.0 else 40.0
	var prev := world.to_world(car.global_position)
	var speed := 0.0
	var i := 0
	while (goal - prev[0]) * dir > 0.0 and i < 40_000:
		speed = minf(speed + 0.25, SPEED)
		car.drive = dir * speed
		_ground(prev[0])
		_shifted_now = false
		await get_tree().physics_frame
		i += 1
		# The camera hangs behind the car, placed from the car's position each step like a chase camera.
		cam.position = car.position + Vector3(-6.0 * dir, 2.0, 0.0)
		var at := world.to_world(car.global_position)
		var step := absf(at[0] - prev[0])
		if speed >= SPEED and i > 500:
			var wobble := absf(car.position.y - rest)
			if _shifted_now:
				worst_shift = maxf(worst_shift, wobble)
			else:
				worst_wheel = maxf(worst_wheel, wobble)
			worst_step = maxf(worst_step, absf(step - SPEED / 60.0))
			worst_cam = maxf(worst_cam, absf(cam.global_position.distance_to(car.global_position) - sqrt(40.0)))
			air += 4 - car.contacts
		prev = at
	car.drive = 0.0
	note("%s: ride height off by %.4f m, %.4f on shift steps; travel per step off by %.4f m; camera off by %.5f m" % [
		"out" if dir > 0.0 else "back", worst_wheel, worst_shift, worst_step, worst_cam])
	check(i < 40_000, "the car gets there")
	check(air == 0, "no wheel ever loses the ground (%d)" % air)
	check(worst_shift < 0.01 and worst_wheel < 0.01, "the ride stays smooth through shifts")
	check(worst_step < 0.05, "the car never jumps (%.4f m)" % worst_step)
	check(worst_cam < 0.005, "the camera doesn't shake (%.5f m)" % worst_cam)


func _precision() -> void:
	world.offset_x = 11_904.0
	var w := world.to_world(Vector3(1.0 / 1024.0, 2.0, 0.0))
	check(w[0] == 11_904.0 + 1.0 / 1024.0 and world.from_world(w[0], w[1], w[2]) == Vector3(1.0 / 1024.0, 2.0, 0.0), "world coordinates keep a millimeter at 12 km")
	world.offset_x = 0.0


## Ground slabs under the car. The two at the start stay for the parked car and the crate.
func _ground(x: float) -> void:
	var here := floori(x / SLAB)
	for k in range(here - 2, here + 4):
		if not slabs.has(k):
			_slab(k)
	for k: int in slabs.keys():
		if absi(k - here) > 5 and k > 1:
			(slabs[k] as Node).free()
			slabs.erase(k)


func _slab(k: int) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(SLAB, 1.0, 40.0)
	cs.shape = s
	b.add_child(cs)
	b.position = world.from_world((k + 0.5) * SLAB, -0.5, 0.0)
	world.add_child(b)
	slabs[k] = b


static func _dist(a: PackedFloat64Array, b: PackedFloat64Array) -> float:
	return sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)
