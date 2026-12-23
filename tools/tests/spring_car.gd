extends RigidBody3D
## A box on four raycast springs, held at a set speed. Only here to feel what a real car's suspension would.

const REST := 0.6
const STIFF := 45_000.0
const DAMP := 4_500.0
const CORNERS := [Vector3(1.4, 0.0, 0.8), Vector3(1.4, 0.0, -0.8), Vector3(-1.4, 0.0, 0.8), Vector3(-1.4, 0.0, -0.8)]

var drive := 0.0                   # target speed along x
var contacts := 0


func _init() -> void:
	mass = 1200.0
	can_sleep = false
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(4.0, 0.5, 1.8)
	cs.shape = s
	cs.position.y = 0.3
	add_child(cs)


func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	contacts = 0
	for c: Vector3 in CORNERS:
		var at := st.transform * c
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * REST, 1, [get_rid()])
		var hit := st.get_space_state().intersect_ray(q)
		if hit.is_empty():
			continue
		contacts += 1
		var arm := at - st.transform.origin
		var squash := REST - (at.y - (hit.position as Vector3).y)
		var v := st.get_velocity_at_local_position(arm)
		st.apply_force(Vector3.UP * maxf(squash * STIFF - v.y * DAMP, 0.0), arm)
		# Grip: hold the drive speed along x and stay put across it.
		st.apply_force(Vector3((drive - v.x) * 3000.0, 0.0, -v.z * 3000.0), Vector3(arm.x, 0.0, arm.z))
