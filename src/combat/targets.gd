extends RefCounted
## Everyone who can be hit, as a few capsules, and where they were over the last moments. A shot is judged against what
## the shooter had on screen: the host winds people back to that tick. World coordinates.

const Body := preload("res://src/actors/body.gd")
const Boats := preload("res://src/world/boats.gd")
const KEEP := 40                   # physics steps of the past
const ASTRAY := 60.0               # m: further than anybody gets in that time, in the fastest car
enum Zone { HEAD, CHEST, BELLY, ARM_L, ARM_R, LEG_L, LEG_R }
const ZONES := ["head", "chest", "belly", "arm_l", "arm_r", "leg_l", "leg_r"]
## zone, from, to, radius; m in body space (faces -z), standing. The head goes first: it wins a tie.
const STAND := [[Zone.HEAD, Vector3(0, 1.62, 0), Vector3(0, 1.72, 0), 0.105], [Zone.CHEST, Vector3(-0.06, 1.32, 0), Vector3(0.06, 1.32, 0), 0.16], [Zone.BELLY, Vector3(-0.04, 1.02, 0), Vector3(0.04, 1.02, 0), 0.155],
	[Zone.ARM_L, Vector3(-0.23, 1.4, 0), Vector3(-0.25, 0.85, -0.05), 0.06], [Zone.ARM_R, Vector3(0.23, 1.4, 0), Vector3(0.25, 0.85, -0.05), 0.06],
	[Zone.LEG_L, Vector3(-0.1, 0.85, 0), Vector3(-0.11, 0.08, 0), 0.085], [Zone.LEG_R, Vector3(0.1, 0.85, 0), Vector3(0.11, 0.08, 0), 0.085]]
const CROUCH := [[Zone.HEAD, Vector3(0, 1.1, -0.2), Vector3(0, 1.2, -0.22), 0.105], [Zone.CHEST, Vector3(-0.06, 0.9, -0.1), Vector3(0.06, 0.9, -0.1), 0.17], [Zone.BELLY, Vector3(-0.04, 0.64, 0.04), Vector3(0.04, 0.64, 0.04), 0.16],
	[Zone.ARM_L, Vector3(-0.23, 0.98, -0.1), Vector3(-0.22, 0.75, -0.36), 0.06], [Zone.ARM_R, Vector3(0.23, 0.98, -0.1), Vector3(0.22, 0.75, -0.36), 0.06],
	[Zone.LEG_L, Vector3(-0.13, 0.45, -0.25), Vector3(-0.13, 0.08, 0), 0.1], [Zone.LEG_R, Vector3(0.13, 0.45, -0.25), Vector3(0.13, 0.08, 0), 0.1]]
const FLAT := [[Zone.HEAD, Vector3(0, 0.32, -0.55), Vector3(0, 0.34, -0.6), 0.105], [Zone.CHEST, Vector3(0, 0.2, -0.3), Vector3(0, 0.18, -0.05), 0.17], [Zone.BELLY, Vector3(0, 0.15, 0.1), Vector3(0, 0.15, 0.35), 0.15],
	[Zone.LEG_L, Vector3(-0.12, 0.1, 0.45), Vector3(-0.15, 0.08, 1.15), 0.085], [Zone.LEG_R, Vector3(0.12, 0.1, 0.45), Vector3(0.15, 0.08, 1.15), 0.085]]

var _past: Dictionary = {}         # id -> [[tick, at, yaw, shape], ...] oldest first; tick in sim ticks, with fractions


static func shape_of(mode: int, stance: int) -> int:
	return 2 if stance == Body.Stance.PRONE or mode == Body.Mode.DOWN else (1 if stance == Body.Stance.CROUCH or mode == Body.Mode.RISE or mode == Body.Mode.RIDE else 0)


func put(id: int, tick: float, at: Vector3, yaw: float, shape: int) -> void:
	if not _past.has(id):
		_past[id] = []
	var p: Array = _past[id]
	if not p.is_empty() and float((p[-1] as Array)[0]) >= tick:
		p.pop_back()
	p.append([tick, at, yaw, shape])
	if p.size() > KEEP:
		p.pop_front()


func drop(id: int) -> void:
	_past.erase(id)


func ids() -> Array:
	return _past.keys()


## [at, yaw, shape] at that tick, as far back as is known.
func when(id: int, tick: float) -> Array:
	var p: Array = _past[id]
	for i in range(p.size() - 1, 0, -1):
		var a: Array = p[i - 1]
		var b: Array = p[i]
		if float(a[0]) <= tick:
			var k := clampf((tick - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
			return [(a[1] as Vector3).lerp(b[1], k), lerp_angle(a[2], b[2], k), b[3] if k > 0.5 else a[3]]
	return [p[0][1], p[0][2], p[0][3]]


## The first person on the way from one point to another, as they were at `tick`: {id, zone, at, d} or {}.
func trace(from: Vector3, to: Vector3, tick: float, but: Dictionary = {}) -> Dictionary:
	var best := {}
	var way := to - from
	var len_ := way.length()
	if len_ < 0.0001:
		return best
	for id: int in _past:
		if but.has(id):
			continue
		var last: Vector3 = _past[id][-1][1]      # working out where somebody was takes far longer than seeing it can't be them
		if last.distance_squared_to(from + way * clampf((last - from).dot(way) / (len_ * len_), 0.0, 1.0)) > ASTRAY * ASTRAY:
			continue
		var w := when(id, tick)
		var at := Boats.brought(w[0], tick)
		# Nobody is further than 1.4 m from the middle of themselves.
		var mid := at + Vector3.UP * 0.9
		var near := from + way * clampf((mid - from).dot(way) / (len_ * len_), 0.0, 1.0)
		if near.distance_squared_to(mid) > 1.96:
			continue
		var turn := Basis(Vector3.UP, float(w[1])).transposed()
		var a := turn * (from - at)
		var d := turn * way / len_
		for c: Array in [STAND, CROUCH, FLAT][int(w[2])]:
			var t := _capsule(a, d, c[1], c[2], float(c[3]))
			if t >= 0.0 and t <= len_ and (best.is_empty() or t < float(best.d) - 0.02):
				best = {"id": id, "zone": int(c[0]), "at": from + way * (t / len_), "d": t}
	return best


## Distance along a ray to a capsule, or -1. Marches the exact distance to the segment: a handful of steps each.
static func _capsule(o: Vector3, d: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var ab := b - a
	var k := maxf(ab.length_squared(), 1e-6)
	var t := maxf((((a + b) * 0.5) - o).dot(d) - ab.length() - r - 0.1, 0.0)
	for i in 24:
		var p := o + d * t
		var near := a + ab * clampf((p - a).dot(ab) / k, 0.0, 1.0)
		var gap := p.distance_to(near) - r
		if gap < 0.002:
			return t
		if (near - p).dot(d) < 0.0:
			return -1.0
		t += gap
	return -1.0
