extends RefCounted
## data/vehicles/car_life.json, and what can be read off a car without asking anybody.

const Models := preload("res://src/vehicles/models.gd")
const PATH := "res://data/vehicles/car_life.json"
const GALLON := 3.785              # l

static var rows: Dictionary = {}


static func of(what: String) -> Variant:
	if rows.is_empty():
		rows = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return rows[what]


static func tint(n: int) -> Dictionary:
	var list: Array = of("tint")
	return list[clampi(n, 0, list.size() - 1)]


## It runs on a battery, or there is no engine in it at all.
static func electric(model: String) -> bool:
	var r := Models.row(model)
	return r.has("electric") or r.has("bike") and String(r.bike.push) in ["electric", "legs"]


## 0 .. 1: always the same for this car and that question.
static func chance(id: int, what: String) -> float:
	var h := hash("%s %d" % [what, id])
	h = (h ^ (h >> 15)) * 0x2c1b3c6d & 0xffffffff      # neighbors would come out alike otherwise
	h = (h ^ (h >> 12)) * 0x297a2d39 & 0xffffffff
	return ((h ^ (h >> 15)) & 0xffff) / 65535.0


## Where its fuel goes in: the left side, just behind the back wheel's middle.
static func filler(model: String) -> Vector3:
	var s: Dictionary = Models.row(model).shape
	if Models.bike(model):
		return Vector3(0.0, float(s.belt) - float(s.ride), 0.0)
	return Vector3(-float(s.width) * 0.5, float(s.belt) * 0.82 - float(s.ride), float(s.back) - 0.95)


## The middle of the plate on the back, and of the hood's front edge.
static func tail(model: String) -> Vector3:
	var s: Dictionary = Models.row(model).shape
	return Vector3(0.0, 0.62 - float(s.ride) if not Models.bike(model) else 0.5 - float(s.ride), float(s.back) if not Models.bike(model) else float(s.get("back", 1.0)))


static func nose(model: String) -> Vector3:
	var s: Dictionary = Models.row(model).shape
	return Vector3(0.0, float(s.belt) * 0.85 - float(s.ride), float(s.nose))


static func dollars(liters: float, kwh: bool = false) -> float:
	var f: Dictionary = of("fuel")
	return liters * float(f.power) if kwh else liters / GALLON * float(f.gas)


static func amount(liters: float) -> String:
	return "%.1f GAL" % (liters / GALLON)
