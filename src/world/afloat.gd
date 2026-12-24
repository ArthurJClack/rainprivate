extends RefCounted
## What water does to a rigid body in it. Called once a physics step by whoever owns the body.

const Sea := preload("res://src/world/sea.gd")
const G := 9.8


## Could anything at this height be wet?
static func maybe(y: float) -> bool:
	return y < Sea.level + Sea.rough + 0.6


## lift = how much the water carries when all of it is under, against its weight: over 1 floats. half = m from the middle
## of the body to its top and bottom, offset = local place of that middle. Returns how much of it is under, 0 .. 1.
static func push(b: RigidBody3D, offset_x: float, offset_z: float, middle: Vector3, half: float, lift: float, dt: float) -> float:
	var arm := b.global_basis * middle
	var at := b.global_position + arm
	var x := at.x + offset_x
	var z := at.z + offset_z
	var top := Sea.height(x, z)
	var under := clampf((top - at.y + half) / (2.0 * half), 0.0, 1.0)
	if under <= 0.0:
		return 0.0
	b.sleeping = false
	var flow := Sea.current(x, z)
	var v := b.linear_velocity
	var kg := b.mass
	b.apply_central_force(Vector3.UP * kg * G * lift * under)
	# Drag, toward the water's own speed. Never more in a step than it takes to get there.
	var slow := minf((1.1 + 0.5 * v.length()) * under, 0.5 / dt)
	b.apply_central_force((Vector3(flow.x, 0.0, flow.y) - v) * kg * slow)
	b.angular_velocity *= maxf(1.0 - 2.2 * under * dt, 0.0)
	if lift > 1.0:                     # and it lies the way the water does
		var up := b.global_basis.y
		b.angular_velocity += up.cross(Sea.normal(x, z)) * 3.0 * under * dt
	return under
