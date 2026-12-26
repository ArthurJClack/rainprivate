extends RefCounted
## Every car there is (data/cars.json) and its physics (data/car_specs/), everything on two wheels (data/bikes.json, whose
## physics src/vehicles/bike/spec.gd makes), trailers (data/trailers.json, src/vehicles/towing/spec.gd), boats (data/boats.json,
## src/vehicles/boat/), and where seats and doors are. The number of a model is its place in the file, bikes count from 100,
## trailers from 180, boats from 210: it goes over the network, so rows are only ever appended.
##
## Points are in the car's own space: x right, y up, minus z forward, zero in the middle of the wheelbase, `ride` above
## the road.

const BURNT := 255                 # the color of a car that was on fire
const PATH := "res://data/cars.json"
const BIKES := "res://data/bikes.json"
const BikeSpec := preload("res://src/vehicles/bike/spec.gd")
const TOWED := "res://data/trailers.json"
const TrailerSpec := preload("res://src/vehicles/towing/spec.gd")
const FLOATS := "res://data/boats.json"
const BoatSpec := preload("res://src/vehicles/boat/spec.gd")
const TWO := 100                    # the number of the first bike
const BEHIND := 180                 # and of the first trailer
const WET := 210                    # and of the first boat
const HIP := 0.24                  # m from the floor to the hips of someone sitting
const CLEAR := {"pickup": 0.42, "suv": 0.36, "van": 0.30}      # m under the sills

enum K { CAR, BIKE, TRAILER, BOAT }

static var rows: Dictionary = {}
static var _ids: PackedStringArray = []
static var _bikes: PackedStringArray = []
static var _trailers: PackedStringArray = []
static var _boats: PackedStringArray = []
static var _kind: Dictionary = {}      # model -> what it is, since everybody asks that of every car, every frame
static var _door: Dictionary = {}
static var _specs: Dictionary = {}
static var _seats: Dictionary = {}


static func prepare() -> void:
	if not rows.is_empty():
		return
	rows = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	rows.erase("_schema")
	_ids = PackedStringArray(rows.keys())
	var two: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIKES))
	two.erase("_schema")
	_bikes = PackedStringArray(two.keys())
	for id: String in two:             # what they don't have, for whoever asks every model for it
		var s: Dictionary = two[id].shape
		s.merge({"doors": [], "cowl": [float(s.bars[0]), s.belt], "deck": [float(s.seat[0]), s.belt], "roof": [float(s.bars[0]), float(s.seat[0])]})
	rows.merge(two)
	var towed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TOWED))
	towed.erase("_schema")
	_trailers = PackedStringArray(towed.keys())
	rows.merge(towed)
	var wet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FLOATS))
	wet.erase("_schema")
	_boats = PackedStringArray(wet.keys())
	rows.merge(wet)
	for id: String in rows:
		_kind[id] = K.BOAT if wet.has(id) else K.TRAILER if towed.has(id) else K.BIKE if two.has(id) else K.CAR


static func _kind_of(id: String) -> int:
	if _kind.is_empty():
		prepare()
	return _kind.get(id, K.CAR)


## The cars.
static func ids() -> PackedStringArray:
	prepare()
	return _ids


static func bikes() -> PackedStringArray:
	prepare()
	return _bikes


static func bike(id: String) -> bool:
	return _kind_of(id) == K.BIKE


static func trailers() -> PackedStringArray:
	prepare()
	return _trailers


static func trailer(id: String) -> bool:
	return _kind_of(id) == K.TRAILER


static func boats() -> PackedStringArray:
	prepare()
	return _boats


static func boat(id: String) -> bool:
	return _kind_of(id) == K.BOAT


## Has none of a car's doors, glass, dents and lids: a bike, a trailer or a boat.
static func bare(id: String) -> bool:
	return _kind_of(id) != K.CAR


## Whoever sits there sits outside: nothing between them and the rain, or a bullet.
static func open(id: String) -> bool:
	var k := _kind_of(id)
	return k == K.BIKE or k == K.BOAT


## One that is pedaled, or as good as: no key, no engine.
static func pedal(id: String) -> bool:
	return bike(id) and int(row(id).bike.get("plate", 1)) == 0 or boat(id) and String(row(id).boat.push) == "oars"


## "bus" or "cab": one rides along in it while its driver drives. "": no such thing.
static func fare(id: String) -> String:
	var w := String(row(id).get("works", ""))
	return w if w == "bus" or w == "cab" else ""


static func number(id: String) -> int:
	if boat(id):
		return WET + _boats.find(id)
	if trailer(id):
		return BEHIND + _trailers.find(id)
	return TWO + _bikes.find(id) if bike(id) else ids().find(id)


static func id_of(n: int) -> String:
	if n >= WET and n < WET + boats().size():
		return _boats[n - WET]
	if n >= BEHIND and n < BEHIND + trailers().size():
		return _trailers[n - BEHIND]
	if n >= TWO and n < TWO + bikes().size():
		return _bikes[n - TWO]
	return _ids[n] if n >= 0 and n < ids().size() else _ids[0]


static func row(id: String) -> Dictionary:
	prepare()
	return rows[id]


static func spec(id: String) -> Dictionary:
	if not _specs.has(id):
		_specs[id] = BikeSpec.build(row(id)) if bike(id) else TrailerSpec.build(row(id)) if trailer(id) else BoatSpec.build(row(id)) if boat(id) else JSON.parse_string(FileAccess.get_file_as_string("res://data/car_specs/%s.json" % String(row(id).get("spec", id))))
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
	if _door.has(id):
		return _door[id]
	var out: Array = []
	var d: Array = row(id).shape.doors
	for side: int in [-1, 1]:
		for i in d.size() - 1:
			out.append({"side": side, "z0": float(d[i]), "z1": float(d[i + 1])})
	_door[id] = out
	return out


## The seats, the driver's first: {at: where the feet of someone sitting there would be if they stood, out: where they
## stand to get in, door}.
static func seats(id: String) -> Array:
	if _seats.has(id):
		return _seats[id]
	var r := row(id)
	var s: Dictionary = r.shape
	if bike(id):
		_seats[id] = _saddle(r)
		return _seats[id]
	if trailer(id):                    # nobody ever sits there: where one would stand to hitch it
		_seats[id] = [{"at": Vector3.ZERO, "out": Vector3(-0.9, -float(s.ride), float(s.nose)), "door": 0, "side": -1}]
		return _seats[id]
	if boat(id):
		_seats[id] = _thwarts(r)
		return _seats[id]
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
	for b: Array in s.get("benches", []):      # a bus: everybody in by the front door on the right and down the aisle
		var by: Dictionary = out[1]
		var at := Vector3(float(b[0]), y, float(b[1]))
		var walk := PackedVector3Array([by.out, Vector3(half * 0.55, y, (by.out as Vector3).z), Vector3(0, y, (by.out as Vector3).z + 0.45), Vector3(0, y, at.z), at])
		out.append({"at": at, "out": by.out, "door": by.door, "side": 1, "walk": walk})
	if s.has("benches"):
		out.remove_at(1)
	_seats[id] = out
	return out


## The rider gets on from the left. The one behind them, or an empty place, from the right.
static func _saddle(r: Dictionary) -> Array:
	var s: Dictionary = r.shape
	var ride := float(s.ride)
	var stands := bool(s.get("stand", false))
	var at := Vector3(0, (float(s.pegs[1]) if stands else float(s.seat[1]) - HIP) - ride, float(s.seat[0]) - (0.0 if stands else 0.05))
	var beside := Vector3(float(s.width) * 0.3 + 0.42, -ride, float(s.seat[0]))
	var out: Array = [{"at": at, "out": beside * Vector3(-1, 1, 1), "door": 0, "side": -1}]
	if int(r.seats) > 1:
		out.append({"at": at + Vector3(0, 0.05, 0.31), "out": beside + Vector3(0, 0, 0.3), "door": 0, "side": 1})
	return out


## A boat's: over the side, from the dock or out of the water. perch: m the cushion is higher than a car's, so the legs hang.
static func _thwarts(r: Dictionary) -> Array:
	var s: Dictionary = r.shape
	var out: Array = []
	for p: Array in r.boat.seats:
		var side := -1 if float(p[0]) < 0.0 or float(p[0]) == 0.0 and out.is_empty() else 1
		var at := Vector3(float(p[0]), float(p[2]) - HIP - float(s.ride), float(p[1]))
		var stand := float(r.boat.get("stand", r.boat.floor))
		var beside := Vector3(side * (float(s.width) * 0.5 + 0.5), 0.45, float(p[1])) if not r.boat.has("deck") else Vector3(side * 1.22, stand - float(s.ride), float(p[1]))
		out.append({"at": at, "out": beside, "door": 0, "side": side, "perch": float(p[2]) - HIP - stand})
	return out


## Where the driver's hands go: [center, tilt back from upright, radius].
static func rim(id: String) -> Array:
	if boat(id):
		var h: Array = row(id).boat.helm
		return [Vector3(float(h[0]), float(h[1]) - float(row(id).shape.ride), float(h[2])), float(h[4]), float(h[3])]
	var at: Vector3 = (seats(id)[0] as Dictionary).at
	return [at + Vector3(0, HIP + 0.36, -0.44), 0.42, 0.185]
