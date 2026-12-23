extends RefCounted
## The rows of data/guns.json. A gun is its id everywhere; `number()` is its place in the file, for the wire.

const PATH := "res://data/guns.json"

static var rows: Dictionary = {}
static var calibers: Dictionary = {}
static var ids: Array = []


static func prepare() -> void:
	if ids.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		calibers = d.calibers
		rows = d.guns
		ids = rows.keys()


static func row(id: String) -> Dictionary:
	prepare()
	return rows.get(id, {})


static func number(id: String) -> int:
	prepare()
	return ids.find(id)


static func id_of(n: int) -> String:
	prepare()
	return String(ids[n]) if n >= 0 and n < ids.size() else ""


static func vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## Where the bullets of one shot go: the cone is the hands' (radians), the pellets' own spread comes on top. The luck is
## worked out from the seed and not drawn from the world's dice, because the shooter's screen needs the same answer
## before the host has one.
static func rays(g: Dictionary, dir: Vector3, cone: float, seed_: int) -> PackedVector3Array:
	var cal: Dictionary = calibers[g.caliber]
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	var side := dir.cross(up).normalized()
	up = side.cross(dir)
	# The sights are set so that the bullet falls back to the line at `zero`.
	var v0 := float(g.v0)
	var mid := (dir + up * (4.905 * float(g.zero) / (v0 * v0)) + _in_circle(seed_, side, up) * tan(cone)).normalized()
	var out := PackedVector3Array()
	var wide := tan(deg_to_rad(float(cal.spread_deg)))
	for i in int(cal.pellets):
		out.append((mid + _in_circle(seed_ * 31 + i + 1, side, up) * wide).normalized() if wide > 0.0 else mid)
	return out


static func _in_circle(s: int, side: Vector3, up: Vector3) -> Vector3:
	var h := hash(s)
	var a := float(h & 0xffff) / 65536.0 * TAU
	var r := sqrt(float(h >> 16 & 0x7fff) / 32768.0)
	return side * cos(a) * r + up * sin(a) * r
