extends RefCounted
## What of a car somebody can lie on or be thrown over, from the same numbers its body is drawn from (data/cars.json,
## shape). Nothing here is a collider: bodies that fall and ragdolls ask.

const Models := preload("res://src/vehicles/models.gd")
const WIDE := 0.22                 # m past the sides that still count
const LONG := 0.18
const REACH := 1.25                # m more than that up at once is a wall, not a ramp
const LOW := 0.34                  # m: whoever lies lower goes under it


static var here: Array = []         # rows of the cars that have a body right now: src/vehicles/cars.gd


## m above the road of the top of the car, z m behind the middle of its wheelbase.
static func top(s: Dictionary, z: float) -> float:
	var cowl: Array = s.cowl
	var roof: Array = s.roof
	var deck: Array = s.deck
	var high := float(s.height)
	if s.has("trailer"):               # a tongue, then a deck or a box
		return 0.55 if z < float(deck[0]) else (high if s.has("cargo") else float(s.get("flat", 0.58)))
	if z < float(cowl[0]):
		return lerpf(float(s.hood[0]), float(s.hood[1]), clampf(inverse_lerp(float(s.nose), float(cowl[0]), z), 0.0, 1.0))
	if z < float(roof[0]):
		return lerpf(float(cowl[1]), high, inverse_lerp(float(cowl[0]), float(roof[0]), z))
	if z < float(roof[1]):
		return high
	if s.has("bed") and z > float(s.bed[0]):
		return float(s.get("flat", 0.78))
	if z < float(deck[0]):
		return lerpf(high, float(deck[1]), inverse_lerp(float(roof[1]), float(deck[0]), z))
	return lerpf(float(deck[1]), float(s.tail), clampf(inverse_lerp(float(deck[0]), float(s.back), z), 0.0, 1.0))


## The car somebody with their feet at `at` (world) lies on or against: {row, vel, up: m from them to the top of it, side: the
## way to its nearer edge} or {row, vel, out: the way out of it}; {} = none.
## over: m above it that still count.
static func under(rows: Array, at: Vector3, over: float = 0.06) -> Dictionary:
	for r: Object in rows:
		if (r.at as Vector3).distance_squared_to(at) > 49.0 or Models.bike(r.model):
			continue
		var s: Dictionary = Models.row(r.model).shape
		var xf: Transform3D = r.xf()
		if xf.basis.y.y < 0.5:
			continue                   # on its side or its roof: another matter
		var p := xf.affine_inverse() * at
		var wide := float(s.width) * 0.5 + WIDE
		if absf(p.x) > wide or p.z < float(s.nose) - LONG or p.z > float(s.back) + LONG:
			continue
		var h := p.y + float(s.ride)
		var high := top(s, clampf(p.z, float(s.nose), float(s.back)))
		var vel: Vector3 = (r.vel as Vector3) + (r.spin as Vector3).cross(at - (r.at as Vector3))
		var rising := h > LOW
		if h > high + over or h < -1.0 or not rising:
			continue
		if high - h > REACH:
			var nose := p.z - (float(s.nose) - LONG)
			var tail := float(s.back) + LONG - p.z
			var side := wide - absf(p.x)
			var out := Vector3(signf(p.x), 0, 0)
			if nose < side and nose < tail:
				out = Vector3(0, 0, -1)
			elif tail < side:
				out = Vector3(0, 0, 1)
			return {"row": r, "vel": vel, "out": xf.basis * out}
		return {"row": r, "vel": vel, "up": high - h, "side": xf.basis * Vector3(signf(p.x) if absf(p.x) > 0.02 else 1.0, 0, 0)}
	return {}


## How high the hood of the car starts that is nearest to a place, 0 = none near.
static func nose(rows: Array, at: Vector3) -> float:
	var best := 0.0
	var least := 36.0
	for r: Object in rows:
		var d := (r.at as Vector3).distance_squared_to(at)
		if d < least and not Models.bike(r.model) and (r.vel as Vector3).length() > 1.0:
			least = d
			best = float(Models.row(r.model).shape.hood[0])
	return best


## The same for a point of a ragdoll: moved out of the car by the shortest way, r m clear of it. boxes: from boxes().
static func push_out(boxes: Array, p: Vector3, r: float) -> Vector3:
	for x: Array in boxes:
		var q := (x[1] as Transform3D) * p
		var s: Dictionary = x[2]
		var wide := float(s.width) * 0.5 + r
		if absf(q.x) >= wide or q.z <= float(s.nose) - r or q.z >= float(s.back) + r:
			continue
		var h := q.y + float(s.ride)
		var up := top(s, clampf(q.z, float(s.nose), float(s.back))) + r - h
		if up <= 0.0 or h < 0.16:
			continue
		var side := wide - absf(q.x)
		var nose := q.z - float(s.nose) + r
		var tail := float(s.back) + r - q.z
		var least := minf(minf(up, side), minf(nose, tail))
		if least == up:
			q.y += up
		elif least == side:
			q.x += side * signf(q.x)
		elif least == nose:
			q.z -= nose
		else:
			q.z += tail
		return (x[0] as Transform3D) * q
	return p


## [to the space physics runs in, back, shape, m/s] for the cars within `far` of a place.
static func boxes(rows: Array, at: Vector3, offset: Vector3, far: float = 7.0) -> Array:
	var out: Array = []
	for r: Object in rows:
		if (r.at as Vector3).distance_squared_to(at) < far * far and not Models.bike(r.model):
			var xf: Transform3D = r.xf()
			if xf.basis.y.y > 0.5:
				xf.origin -= offset
				out.append([xf, xf.affine_inverse(), Models.row(r.model).shape, r.vel])
	return out
