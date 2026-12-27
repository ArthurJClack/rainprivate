extends RefCounted
## Which lamps hang in a room: data/interiors/lights.json. Pure numbers, safe on any thread once prepare() ran.

const Walls := preload("res://src/interiors/walls.gd")
const TABLE := "res://data/interiors/lights.json"
const GRID := 0.6                  # m, a square of the ceiling they lie in

static var _t: Dictionary = {}


static func prepare() -> void:
	if _t.is_empty():
		_t = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


## A row of `fixtures`. place: a kind of room, or over, below, rear. lid: the style of its ceiling, h: m high.
static func pick(place: String, lid: float, h: float, seed_: int) -> Dictionary:
	var list: Array = _t.places.get(place, _t.places._any)
	var from := absi(hash([seed_, place, "lights"]))
	for k in list.size():
		var row: Dictionary = _t.fixtures[list[(from + k) % list.size()]]
		if h >= float(row.get("tall", 0.0)) and (not row.has("on") or Walls.number(row.on) == lid):
			return row
	return _t.fixtures.dome


## Where they go between those walls: [[u, z, turned], ...]. mirror: which way u runs in the room.
static func rows(of: Dictionary, u0: float, u1: float, z0: float, z1: float, mirror: float) -> Array:
	var w := u1 - u0
	var d := z0 - z1
	var turned := w < float(of.size[0]) + 0.3 and d > w
	var a := float(of.every[1 if turned else 0])
	var b := float(of.every[0 if turned else 1])
	var nx := clampi(roundi(w / a), 1, 4)
	var nz := clampi(roundi(d / b), 1, 5)
	var out: Array = []
	for i in nx:
		for j in nz:
			var u := lerpf(u0, u1, (i + 0.5) / nx)
			var z := lerpf(z0, z1, (j + 0.5) / nz)
			if of.has("on"):           # 1.2 m long, 0.6 deep: from line to line
				var x := snappedf(u * mirror, GRID) if not turned else snappedf(u * mirror - GRID * 0.5, GRID) + GRID * 0.5
				u = x * mirror
				z = snappedf(z - GRID * 0.5, GRID) + GRID * 0.5 if not turned else snappedf(z, GRID)
			out.append([u, z, turned])
	return out


## Does it fit in there at all?
static func fits(of: Dictionary, w: float, d: float) -> bool:
	return maxf(w, d) > float(of.size[0]) + 0.3 and minf(w, d) > float(of.size[1]) + 0.2


## Looks of the lamps on its walls, [] = it has none.
static func sconces(place: String) -> Array:
	return _t.sconces.get(place, [])


static func named(fixture: String) -> Dictionary:
	return _t.fixtures[fixture]


static func dome() -> Dictionary:
	return _t.fixtures.dome
