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
const GUARD := 0.82                 # x the tire's radius: the highest step it gets up


static func build(car: Node3D, boxes: Array, wheelbase: float) -> void:
	var low := INF
	for c: Dictionary in boxes:
		low = minf(low, float(c.offset[1]) - float(c.size[1]) * 0.5)
	var made: Array = []
	for c: Dictionary in boxes:
		var size := Vector3(float(c.size[0]), float(c.size[1]), float(c.size[2]) * SHELL_TUCK)
		var at := Vector3(float(c.offset[0]), float(c.offset[1]) + SHELL_LIFT, float(c.offset[2]))
		var cs := CollisionShape3D.new()
		var lower := at.y - size.y * 0.5 - SHELL_LIFT < low + 0.1
		cs.shape = shell_hull(size, at, wheelbase) if lower else cabin_hull(size)
		made.append("sheet_metal" if lower else "glass")
		cs.position = at
		cs.set_meta(&"new", (cs.shape as ConvexPolygonShape3D).points)
		car.add_child(cs)
	car.set_meta(&"shapes", made)       # what a bullet finds


## What a tire can't climb it runs into. The wheels are rays, and rays step onto a 45 cm block in no time, which threw
## trucks over; so in front of each front tire and behind each rear one sits a bar that reaches down to what a tire gets up.
static func guards(car: Node3D, spec: Dictionary) -> void:
	var made: Array = car.get_meta(&"shapes")
	var low := INF
	var wide := INF
	for c: Dictionary in spec.boxes:
		wide = float(c.size[0]) if float(c.offset[1]) - float(c.size[1]) * 0.5 < low else wide
		low = minf(low, float(c.offset[1]) - float(c.size[1]) * 0.5)
	for s: Dictionary in [spec.front, spec.rear]:
		var r := float(s.radius)
		var ground := float(s.position[1]) - (float(s.max_length) - float(s.comp0)) - r
		var bottom := ground + r * GUARD
		var top := low + SHELL_LIFT + 0.08
		if top - bottom < 0.06:
			continue
		var way := signf(float(s.position[2]))
		var box := BoxShape3D.new()
		box.size = Vector3(minf(absf(float(s.position[0])) * 2.0 + float(s.width), wide) * 0.92, top - bottom, r * 0.3)
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = Vector3(0, (top + bottom) * 0.5, float(s.position[2]) + way * r * 0.85)
		car.add_child(cs)
		made.append("sheet_metal")
		if not car.has_meta(&"guards"):
			car.set_meta(&"guards", [])
		(car.get_meta(&"guards") as Array).append(cs)


## A copy of somebody else's car goes where its driver says it is, whatever stands there: the bars would only hold it back.
static func guard(car: Node3D, on: bool) -> void:
	for cs: CollisionShape3D in car.get_meta(&"guards", []):
		cs.disabled = not on


## The hulls as a crash left them. moved(point) -> how far it was pushed; none: as new.
static func bend(car: Node3D, moved: Callable) -> void:
	for cs: Node in car.get_children():
		if not cs is CollisionShape3D or not cs.has_meta(&"new"):
			continue
		var at: Vector3 = (cs as CollisionShape3D).position
		var pts: PackedVector3Array = cs.get_meta(&"new")
		var most := 0.0
		var now := pts.duplicate()
		for i in pts.size():
			var d: Vector3 = moved.call(pts[i] + at) if moved.is_valid() else Vector3.ZERO
			now[i] += d
			most = maxf(most, d.length())
		if most < 0.03 and not cs.has_meta(&"bent"):
			continue
		cs.set_meta(&"bent", true)
		var hull := ConvexPolygonShape3D.new()
		hull.points = now
		(cs as CollisionShape3D).shape = hull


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
