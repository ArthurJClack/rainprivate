extends RefCounted
## A car in the water: it floats for a while, fills up, goes down nose first, and whoever is still in it had better get
## out. Runs on the machine that does the car's physics; who is under water every machine sees for itself.

const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Sea := preload("res://src/world/sea.gd")
const Afloat := preload("res://src/world/afloat.gd")
const Body := preload("res://src/actors/body.gd")
const FILLS := 34.0                # s with everything shut
const OPEN := 3.0                  # times faster for every open window or door
const LIFT := Vector2(2.7, 0.4)    # against its weight: sealed, and full
const SINKS := 0.3                 # a trailer without walls: steel and tires
const G := 9.8

var full: Dictionary = {}          # car -> 0 dry .. 1 full


func step(r: Cars.Row, offset_x: float, offset_z: float, dt: float, bodies: Dictionary) -> void:
	if not Afloat.maybe(r.at.y - 1.0):
		if full.has(r.id):
			full[r.id] = float(full[r.id]) - dt / 20.0        # it runs out again
			if float(full[r.id]) <= 0.0:
				full.erase(r.id)
		for p: int in r.riders.values():
			if bodies.has(p):
				(bodies[p] as Body).drowned = false
		return
	var top := Sea.height(r.at.x, r.at.z)
	for p: int in r.riders.values():
		if bodies.has(p):
			(bodies[p] as Body).drowned = top > r.at.y + 0.85
	var c := r.car
	if c == null or c.freeze or top < r.at.y - 0.3:
		return
	var s: Dictionary = Models.row(r.model).shape
	var had := float(full.get(r.id, 0.0))
	var lift := lerpf(LIFT.x, LIFT.y, had) if not Models.trailer(r.model) or s.has("cargo") else SINKS
	var under := 0.0
	c.wake()
	for k in 4:
		var place := Vector3(float(s.width) * (0.36 if k & 1 else -0.36), 0.22, float(s.nose if k & 2 else s.back) * 0.72)
		var arm := c.global_basis * place
		var at := c.global_position + arm
		var w := clampf((Sea.height(at.x + offset_x, at.z + offset_z) - at.y + 0.5) / 1.0, 0.0, 1.0)
		if w <= 0.0:
			continue
		under += w * 0.25
		# The front goes down first: that is where the engine is, and where it comes in.
		var share := 0.25 * (1.0 - (0.22 if k & 2 else -0.22) * smoothstep(0.1, 0.8, had))
		c.apply_force(Vector3.UP * c.mass * G * lift * w * share, arm)
	if under <= 0.0:
		return
	if under > 0.45 and c.drivetrain.running and c.damage != null:
		c.damage._hydrolock()
	var flow := Sea.current(r.at.x, r.at.z)
	var off := Vector3(flow.x, 0.0, flow.y) - c.linear_velocity
	c.apply_central_force(off * c.mass * minf((0.7 + 0.35 * off.length()) * under, 0.4 / dt))
	c.angular_velocity *= maxf(1.0 - 1.6 * under * dt, 0.0)
	var holes := 1.0 + OPEN * _bits(r.windows)
	full[r.id] = minf(had + dt / FILLS * holes * smoothstep(0.1, 0.7, under), 1.0)


static func _bits(n: int) -> int:
	var k := 0
	while n != 0:
		k += n & 1
		n >>= 1
	return k
