extends RefCounted
## Every car there is (data/cars.json) and its physics (data/car_specs/), and where its seats and doors are. The number
## of a model is its place in the file: it goes over the network, so rows are only ever appended.
##
## Points are in the car's own space: x right, y up, minus z forward, zero in the middle of the wheelbase, `ride` above
## the road.

const BURNT := 255                 # the color of a car that was on fire
const PATH := "res://data/cars.json"
const HIP := 0.24                  # m from the floor to the hips of someone sitting
const CLEAR := {"pickup": 0.42, "suv": 0.36, "van": 0.30}      # m under the sills

static var rows: Dictionary = {}
static var _ids: PackedStringArray = []
static var _specs: Dictionary = {}
static var _seats: Dictionary = {}


static func prepare() -> void:
	if not rows.is_empty():
		return
	rows = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	rows.erase("_schema")
	_ids = PackedStringArray(rows.keys())


static func ids() -> PackedStringArray:
	prepare()
	return _ids


static func number(id: String) -> int:
	return ids().find(id)


static func id_of(n: int) -> String:
	return _ids[n] if n >= 0 and n < ids().size() else _ids[0]


static func row(id: String) -> Dictionary:
	prepare()
	return rows[id]


static func spec(id: String) -> Dictionary:
	if not _specs.has(id):
		_specs[id] = JSON.parse_string(FileAccess.get_file_as_string("res://data/car_specs/%s.json" % id))
	return _specs[id]


static func color(id: String, n: int) -> Color:
	if n == BURNT:
		return Color(0.021, 0.018, 0.017)
	var c: Array = row(id).colors
	return Color(String(c[n % c.size()])).srgb_to_linear()


## Nothing changes a car's gearbox: these two are what it left the factory with.
static func manual(id: String) -> bool:
	return String(row(id).gearbox) in ["manual", "sequential"]


static func clear(id: String) -> float:
	return float(CLEAR.get(String(row(id)["class"]), 0.21))


## m above the road.
static func floor_of(id: String) -> float:
	return clear(id) + 0.09


## The doors: {side: -1 left / 1 right, z0, z1}, all of the left side first, front to back.
static func doors(id: String) -> Array:
	var out: Array = []
	var d: Array = row(id).shape.doors
	for side: int in [-1, 1]:
		for i in d.size() - 1:
			out.append({"side": side, "z0": float(d[i]), "z1": float(d[i + 1])})
	return out


## The seats, the driver's first: {at: where the feet of someone sitting there would be if they stood, out: where they
## stand to get in, door}.
static func seats(id: String) -> Array:
	if _seats.has(id):
		return _seats[id]
	var r := row(id)
	var s: Dictionary = r.shape
	var d: Array = s.doors
	var y := floor_of(id) - float(s.ride)
	var half := float(s.width) * 0.5
	var two := d.size() == 3
	var z := lerpf(float(d[0]), float(d[1]), 0.72 if two else 0.56)
	var out: Array = []
	var places := [[-1, z, 0], [1, z, 0]]
	if int(r.seats) >= 4:
		var back := z + (0.86 if two else 0.74)
		places.append([-1, back, 1 if two else 0])
		places.append([1, back, 1 if two else 0])
	for p: Array in places:
		var side := int(p[0])
		var door := int(p[2]) + (d.size() - 1 if side > 0 else 0)
		var stand := lerpf(float(d[int(p[2])]), float(d[int(p[2]) + 1]), 0.6)
		out.append({"at": Vector3(side * half * 0.43, y, float(p[1])), "out": Vector3(side * (half + 0.45), -float(s.ride), stand), "door": door, "side": side})
	_seats[id] = out
	return out


## Where the driver's hands go: [center, tilt back from upright, radius].
static func rim(id: String) -> Array:
	var at: Vector3 = (seats(id)[0] as Dictionary).at
	return [at + Vector3(0, HIP + 0.36, -0.44), 0.42, 0.185]
