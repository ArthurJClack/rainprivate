extends RefCounted
## Bullets as physics: they slow down, drop, go through what they can and skip off what they can't. Plain numbers and a
## callable that looks for walls, so a test can shoot without a world. What a bullet does to a person is wounds.gd.

const G := 9.81
const FACES_MASK := 255
const MIN_SPEED := 60.0            # m/s below which it is only falling lead
const LIFE := 4.0                  # s
const PATH := "res://data/materials.json"

static var materials: Dictionary = {}      # id -> row
static var faces: Array = []               # what the numbers in a cell's collider mean
static var _drags: Dictionary = {}


class Bullet:
	var at := Vector3.ZERO         # world
	var vel := Vector3.ZERO
	var mass := 0.008              # kg
	var area := 0.6                # cm2
	var drag := 0.1                # 1/m
	var age := 0.0
	var shooter := 0
	var gun := ""
	var harm := 1.0                # of what the round does in somebody, times
	var pellet := 0
	var seed_ := 0
	var skips := 0
	var walls := 0                 # gone through
	var fresh := true              # hasn't hurt anyone yet

	func energy() -> float:
		return 0.5 * mass * vel.length_squared()


static func prepare() -> void:
	if materials.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		materials = d.rows
		faces = d.faces


static func face_name(code: int) -> String:
	return String(faces[code]) if code >= 0 and code < faces.size() else "concrete"


## caliber: a row of data/guns.json.
static func bullet(caliber: Dictionary, from: Vector3, dir: Vector3, v0: float) -> Bullet:
	prepare()
	var b := Bullet.new()
	b.at = from
	b.vel = dir * v0
	b.mass = float(caliber.mass) / 1000.0
	b.area = float(caliber.area)
	b.drag = -log(1.0 - float(caliber.drag)) / 100.0
	return b


## Where it would be after dt, with drag along the way and gravity. Exact for drag in a straight line, whatever dt is.
static func fly(b: Bullet, dt: float) -> Vector3:
	var v := b.vel.length()
	if v < 0.001:
		return b.at
	var slow := 1.0 + b.drag * v * dt
	var gone := log(slow) / b.drag
	var to := b.at + b.vel / v * gone + Vector3.DOWN * 0.5 * G * dt * dt
	b.vel = b.vel / slow + Vector3.DOWN * G * dt
	return to


## Moves a bullet by dt. wall(from, to) -> {} or {at, normal, material}. Calls hit(b, at, normal, material, "in", "out" or
## "skip") for every surface. visit(b, from, to) -> bool looks for people on each clear stretch and says if it stopped there.
## Returns false when it is spent; b.at is where.
static func step(b: Bullet, dt: float, wall: Callable, hit: Callable, visit: Callable) -> bool:
	b.age += dt
	var to := fly(b, dt)
	for n in 8:
		var h: Dictionary = wall.call(b.at, to)
		var end: Vector3 = to if h.is_empty() else h.at
		if bool(visit.call(b, b.at, end)):
			return false
		if h.is_empty():
			b.at = to
			return b.vel.length() > MIN_SPEED and b.age < LIFE
		var m: Dictionary = materials[h.material]
		var normal: Vector3 = h.normal
		var dir := b.vel.normalized()
		var left := end.distance_to(to)
		if dir.dot(normal) >= 0.0:     # coming out of something: the way in was paid for
			b.at = end + dir * 0.004
			to = b.at + dir * left
			continue
		var graze := rad_to_deg(asin(clampf(-dir.dot(normal), 0.0, 1.0)))
		if graze < float(m.skip) and b.skips < 2:
			hit.call(b, end, normal, String(h.material), "skip")
			b.skips += 1
			var out := dir.bounce(normal)
			out = (out + _scatter(b, 0.06) + normal * 0.03).normalized()
			b.vel = out * b.vel.length() * sqrt(float(m.keep))
			b.at = end + normal * 0.01
			to = b.at + out * left * 0.6
			continue
		hit.call(b, end, normal, String(h.material), "in")
		var cost := through(m, b.area, maxf(sin(deg_to_rad(graze)), 0.25))
		var e := b.energy()
		if cost < 0.0 or cost >= e:
			b.at = end
			return false
		b.walls += 1
		b.vel = (dir + _scatter(b, 0.05 * cost / e)).normalized() * sqrt(2.0 * (e - cost) / b.mass)
		var far := end + dir * float(m.thick) / 100.0
		hit.call(b, far, dir, String(h.material), "out")
		b.at = far + dir * 0.004
		to = b.at + b.vel.normalized() * maxf(left - float(m.thick) / 100.0, 0.0) * 0.9
	return false


## Joules to get through a row of materials.json, or -1 when nothing gets out the other side.
static func through(m: Dictionary, area: float, slant: float = 1.0) -> float:
	return float(m.resist) * float(m.thick) * area / slant if float(m.thick) > 0.0 else -1.0


## A small push sideways, the same one on every machine.
static func _scatter(b: Bullet, size: float) -> Vector3:
	b.seed_ = hash(b.seed_ * 31 + 7)
	return Vector3(float(b.seed_ & 1023) / 511.5 - 1.0, float(b.seed_ >> 10 & 1023) / 511.5 - 1.0, float(b.seed_ >> 20 & 1023) / 511.5 - 1.0) * size
