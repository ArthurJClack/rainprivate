extends RigidBody3D
## A plain test car: four sprung wheels on rays, tires with a friction limit, rear drive. It is here to load the test
## road the way a car does and to try roads out. The real car simulation is package 1.4.
## Controls: throttle, brake 0..1, steer -1..1 (right is positive).

const REST := 0.42                 # m of ray below the wheel's mount, wheel radius included
const RADIUS := 0.32
const SPRING := 38000.0            # N/m a corner
const DAMP := 3600.0
const GRIP := 1.05
const POWER := 130000.0            # W
const TOP_FORCE := 6500.0          # N the drivetrain can push
const BRAKE_FORCE := 11000.0
const LOCK := 0.6                  # rad of steering
const WHEELS := [Vector3(-0.76, 0.0, -1.3), Vector3(0.76, 0.0, -1.3), Vector3(-0.76, 0.0, 1.3), Vector3(0.76, 0.0, 1.3)]

var throttle := 0.0
var brake := 0.0
var steer := 0.0
var grounded := 0                  # wheels touching
var _angle := 0.0
var _query := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	mass = 1250.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.05, 0)
	can_sleep = false
	collision_layer = 1 << 4       # vehicles
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.72, 0.9, 4.2)
	shape.shape = box
	shape.position.y = 0.55
	add_child(shape)
	_part(Vector3(1.72, 0.55, 4.2), Vector3(0, 0.4, 0), Color(0.42, 0.12, 0.10))
	_part(Vector3(1.45, 0.5, 2.0), Vector3(0, 0.92, 0.25), Color(0.05, 0.06, 0.07))
	_query.collision_mask = 1


func _part(size: Vector3, at: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.35
	b.material = mat
	m.mesh = b
	m.position = at
	add_child(m)


func speed() -> float:
	return -linear_velocity.dot(global_basis.z)


func _physics_process(delta: float) -> void:
	_angle = move_toward(_angle, clampf(steer, -1.0, 1.0) * LOCK, delta * 1.6)
	var space := get_world_3d().direct_space_state
	var up := global_basis.y
	var v := speed()
	grounded = 0
	for i in 4:
		var mount := global_transform * (WHEELS[i] as Vector3)
		_query.from = mount + up * 0.3
		_query.to = mount - up * REST
		var hit := space.intersect_ray(_query)
		if hit.is_empty():
			continue
		grounded += 1
		var at: Vector3 = hit.position
		var n: Vector3 = hit.normal
		var arm := at - global_position
		var pv := linear_velocity + angular_velocity.cross(at - to_global(center_of_mass))
		var squash := REST - (mount - at).dot(up)
		var load_n := maxf(squash * SPRING - pv.dot(up) * DAMP, 0.0)
		var fwd := -global_basis.z
		if i < 2:
			fwd = fwd.rotated(up, -_angle)
		fwd = (fwd - n * fwd.dot(n)).normalized()
		var side := fwd.cross(n)
		var push := 0.0
		if i >= 2:
			push += throttle * minf(TOP_FORCE, POWER / maxf(v, 4.0)) * 0.5
		var roll := pv.dot(fwd)
		push -= clampf(roll * 400.0, -1.0, 1.0) * brake * BRAKE_FORCE * (0.32 if i < 2 else 0.18)
		# Sideways: enough to stop the slide in a few steps, up to what the tire can hold together with the push.
		var slide := -pv.dot(side) * mass * 0.25 * 9.0
		var f := Vector2(push, slide)
		f = f.limit_length(load_n * GRIP)
		apply_force(n * load_n + fwd * f.x + side * f.y, arm)
	apply_central_force(-linear_velocity * linear_velocity.length() * 0.42)
