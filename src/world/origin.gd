extends Node3D
## The root of everything placed in the world, and the floating origin. Nodes use local coordinates; the world position
## of a node is offset + its local position. When the camera gets SHIFT_AT away from local zero, every child moves back
## in one physics step, before physics runs, and the offset takes up the difference.
##
## Rules: put world nodes under this one, store and send world coordinates (to_world), never raw node positions.
## Anything that remembers a local position across frames listens to `shifted` (or Events.origin_shifted).

const Underfoot := preload("res://src/world/underfoot.gd")
const SHIFT_AT := 2000.0
const SNAP := 128.0                # whole cells, so the offset is exact in 32-bit floats too

signal shifted(delta: Vector3)

var offset_x := 0.0                # 64-bit
var offset_z := 0.0
var focus: Node3D = null           # what to stay close to; null = the current camera


func _ready() -> void:
	process_physics_priority = -100
	_tell()


func _physics_process(_delta: float) -> void:
	var f := focus if is_instance_valid(focus) else get_viewport().get_camera_3d()
	if f != null:
		recenter(f.global_position)


## Shifts if `local` is too far out. Height never shifts: the map is only a few hundred meters tall.
func recenter(local: Vector3, at: float = SHIFT_AT) -> bool:
	if maxf(absf(local.x), absf(local.z)) < at:
		return false
	var by := Vector3(roundf(local.x / SNAP) * SNAP, 0.0, roundf(local.z / SNAP) * SNAP)
	if by == Vector3.ZERO:
		return false
	offset_x += by.x
	offset_z += by.z
	_tell()
	for c: Node in get_children():
		if c is Node3D:
			(c as Node3D).position -= by
			c.reset_physics_interpolation()
	shifted.emit(-by)
	Events.origin_shifted.emit(-by)
	return true


## Puddles and potholes are worked out from world coordinates, by the wheels and by the road shader.
func _tell() -> void:
	Underfoot.offset = Vector2(offset_x, offset_z)
	RenderingServer.global_shader_parameter_set(&"world_offset", Underfoot.offset)


## [x, y, z] in 64-bit world coordinates.
func to_world(local: Vector3) -> PackedFloat64Array:
	return PackedFloat64Array([offset_x + local.x, local.y, offset_z + local.z])


func from_world(x: float, y: float, z: float) -> Vector3:
	return Vector3(x - offset_x, y, z - offset_z)
