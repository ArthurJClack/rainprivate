extends RefCounted
## What of a car can touch things: two hulls cut from its stated boxes. Shorter and a little higher than the bodywork,
## with ramped ends and rounded pillars, so it neither grounds its nose on every dip nor stands on its roof edge.

const SHELL_TUCK := 0.88
const SHELL_LIFT := 0.035
const SHELL_RAMP_DEG := 11.0
const SHELL_RAMP_MAX := 0.45
const SHELL_BEVEL := 0.05
const CABIN_TAPER_X := 0.9
const CABIN_TAPER_Z := 0.78
const CABIN_BEVEL := 0.12


static func build(car: Node3D, boxes: Array, wheelbase: float) -> void:
	var low := INF
	for c: Dictionary in boxes:
		low = minf(low, float(c.offset[1]) - float(c.size[1]) * 0.5)
	for c: Dictionary in boxes:
		var size := Vector3(float(c.size[0]), float(c.size[1]), float(c.size[2]) * SHELL_TUCK)
		var at := Vector3(float(c.offset[0]), float(c.offset[1]) + SHELL_LIFT, float(c.offset[2]))
		var cs := CollisionShape3D.new()
		cs.shape = shell_hull(size, at, wheelbase) if at.y - size.y * 0.5 - SHELL_LIFT < low + 0.1 else cabin_hull(size)
		cs.position = at
		car.add_child(cs)


## The lower shell as a convex hull: the stated box (`size` at `off`, body space, front is -z), with
## the bottom flat only between the axles, rising to the ends at SHELL_RAMP_DEG, and its bottom side
## edges bevelled. Under hard braking the nose dives several inches; a square box put its front
## corners - right ahead of the front tires - on the road.
static func shell_hull(size: Vector3, off: Vector3, wheelbase: float) -> ConvexPolygonShape3D:
	var h := size * 0.5
	var bev := minf(SHELL_BEVEL, minf(h.x, h.y) * 0.25)
	var y0 := -h.y
	var z_front := -h.z
	var z_rear := h.z
	# Axle lines in the box's own space, kept inside it (a box shorter than the wheelbase has none).
	var zf := clampf(-wheelbase * 0.5 - off.z, z_front, z_rear)
	var zr := clampf(wheelbase * 0.5 - off.z, z_front, z_rear)
	var k := tan(deg_to_rad(SHELL_RAMP_DEG))
	var lift_f := minf((zf - z_front) * k, size.y * SHELL_RAMP_MAX)
	var lift_r := minf((z_rear - zr) * k, size.y * SHELL_RAMP_MAX)
	var pts := PackedVector3Array()
	for sx in [-1.0, 1.0]:
		for z in [z_front, z_rear]:
			pts.append(Vector3(sx * h.x, h.y, z))
		for e in [[zf, 0.0], [zr, 0.0], [z_front, lift_f], [z_rear, lift_r]]:
			var z: float = e[0]
			var y: float = y0 + float(e[1])
			pts.append(Vector3(sx * (h.x - bev), y, z))
			pts.append(Vector3(sx * h.x, y + bev, z))
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	return hull


static func cabin_hull(size: Vector3) -> ConvexPolygonShape3D:
	var h := size * 0.5
	var c := minf(CABIN_BEVEL, size.y * 0.25)
	var rx := h.x * CABIN_TAPER_X
	var pts := PackedVector3Array()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			pts.append(Vector3(sx * h.x, -h.y, sz * h.z))
			pts.append(Vector3(sx * rx, h.y - c, sz * h.z * lerpf(1.0, CABIN_TAPER_Z, 1.0 - c / size.y)))
			pts.append(Vector3(sx * (rx - c), h.y, sz * h.z * CABIN_TAPER_Z))
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	return hull
