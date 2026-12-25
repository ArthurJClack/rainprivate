extends RefCounted
## The rules of the gadgets for modern cars and of the trackers in them: numbers only, the same on every machine.
## data/vehicles/theft_tools.json, data/vehicles/trackers.json. Who has what: src/vehicles/security/theft.gd.

const CLONER := 1
const PRO := 2
const RELAY := 4
const SWEEPER := 8
const PHONE := 16
const DRILL := 32                  # for safes: src/crime/store_security.gd
const CHARGE := 64
const FLIPPER := 128               # turns a plate away from the driver's seat: src/vehicles/life/life.gd
const QUARTERS := 4                # a tracker comes out in that many pulls
const SLACK := 0.08                # s: the host and the player's machine may differ that much

static var _tools: Dictionary = {}
static var _bugs: Dictionary = {}


static func tools() -> Dictionary:
	if _tools.is_empty():
		_tools = JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicles/theft_tools.json"))
	return _tools


static func bugs() -> Dictionary:
	if _bugs.is_empty():
		_bugs = JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicles/trackers.json"))
	return _bugs


static func row(what: String) -> Dictionary:
	return tools().gear[what]


## Which of the cloners somebody has does this lock: its row, or {}. The simple one where it is enough: it has fewer beeps.
static func cloner(tier: int, gear: int) -> Dictionary:
	for what: String in ["cloner", "cloner_pro"]:
		var r := row(what)
		if gear & int(r.bit) and tier <= int(r.to):
			return r
	return {}


## When it beeps, 0 .. 1 of the way: other places for every car.
static func beeps(car: int, r: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := int(r.beeps)
	for i in n:
		var g := fposmod(sin(float(car & 0xffffff) * 4.137 + i * 37.7) * 9173.31, 1.0)
		out.append((i + 0.45 + g * 0.45) / (n + 0.25))
	return out


## Half a beep, as a share of the way.
static func half(r: Dictionary, s: float) -> float:
	return float(r.window) * 0.5 / s


## Which ones sit in a car: [{kind, hide, left (pulls)}, ...], always the same for one car. pay: its owner's $ a week, < 0: nobody from here.
static func in_car(car: int, tier: int, pay: float) -> Array:
	var out: Array = []
	var k := 0
	for kind: String in bugs().kinds:
		var r: Dictionary = bugs().kinds[kind]
		k += 1
		var odds := float(r.odds[clampi(tier, 0, 4)])
		if r.has("under") and (pay < 0.0 or pay >= float(r.under)):
			odds = 0.0
		if _grain(car, 10 + k) < odds:
			var hides: Array = (r.hides as Array).filter(func(h: String) -> bool: return not out.any(func(o: Dictionary) -> bool: return o.hide == h))
			out.append({"kind": kind, "hide": hides[int(_grain(car, 20 + k) * hides.size()) % hides.size()], "left": QUARTERS})
	return out


static func _grain(car: int, what: int) -> float:
	return fposmod(sin(float(car & 0xffffff) * 12.9898 + what * 78.233) * 43758.5453, 1.0)


## The chance there is any in a car of that tier: what the scanner says.
static func odds(tier: int) -> float:
	var none := 1.0
	for kind: String in bugs().kinds:
		none *= 1.0 - float(bugs().kinds[kind].odds[clampi(tier, 0, 4)])
	return 1.0 - none


## Where it sits, in the car's own space. shape: of data/cars.json.
static func spot(hide: String, shape: Dictionary) -> Vector3:
	var at: Array = bugs().hides[hide].at
	return Vector3(float(at[0]) * float(shape.width) * 0.5, lerpf(0.25, float(shape.belt), float(at[1])) - float(shape.ride), lerpf(float(shape.nose), float(shape.back), float(at[2])))


static func pull(hide: String) -> float:
	return float(bugs().hides[hide].s)
