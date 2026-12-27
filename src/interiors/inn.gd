extends RefCounted
## The guest rooms of a hotel, over its lobby: side by side along the front, each with a door to the corridor by the stairs, a bath
## beside the way in, a bed or two and a window. src/interiors/plan.gd (`_inn`) makes the floor and hands over its tools; who sleeps
## in them, keys and suitcases are src/economy/inn.gd's. Numbers are plan.gd's: u from side to side, z back from the front.

const WALL := 0.12
const LEAF := 1.16
const CARPETS := [[0.20, 0.05, 0.05], [0.05, 0.11, 0.17], [0.07, 0.14, 0.09], [0.26, 0.19, 0.11]]
const BATH := 2.3                  # m deep,
const BATH_W := 1.9                #   and wide at least
const LANE := 1.42                 # m, the way in beside it
const LEAST := BATH_W + WALL + LANE + 0.1
const MOST := 6

var _p: RefCounted                 # the plan
var _r: RandomNumberGenerator
var _from := 201                   # the number of the first one
var rooms: Array = []              # [{no, u: [u0, u1], z: [front, back], door: u, bed: number in the plan's beds, looks: picture for its window}]


func _init(plan: RefCounted, from: int) -> void:
	_from = from
	_p = plan
	_r = plan._r


## r: [u0, u1, z0 (front), z1 (the corridor)]. way: from the street to the top of the stairs, for whoever sleeps here. walk: z in the
## middle of the corridor, lift: how far up. Returns the openings in the corridor's wall for plan.gd `_across`.
func cut(r: Array, way: Array, walk: float, lift: float) -> Array:
	var wide := float(r[1]) - float(r[0])
	var n := clampi(roundi(wide / _r.randf_range(3.9, 5.2)), 1, mini(MOST, floori((wide + WALL) / (LEAST + WALL))))
	var gaps: Array = []
	var from := float(r[0])
	for i in n:
		var left := n - i
		var to := float(r[1])
		if left > 1:
			to = from + clampf((float(r[1]) - from) / left * _r.randf_range(0.82, 1.25), LEAST, float(r[1]) - from - (left - 1) * (LEAST + WALL))
			_p._along(to + WALL * 0.5, r[2], r[3], [])
		gaps.append([_room(from, to, r[2], r[3], way, walk, lift), LEAF, "guest_door"])
		from = to + WALL
	var order := rooms.duplicate()     # counted from the left, seen from the street
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.door) * _p._m < float(b.door) * _p._m)
	for i in order.size():
		order[i].no = _from + i
	return gaps


## The same in all of its rooms and halls.
func carpet() -> Array:
	return CARPETS[absi(hash([_p._out.colors, _p._w, _p._d, "carpet"])) % CARPETS.size()]


## One of them. Returns where its door is.
func _room(a: float, b: float, z0: float, z1: float, way: Array, walk: float, lift: float) -> float:
	var s := -1.0 if _r.randf() < 0.5 else 1.0                 # the bath is on that side, and the beds
	var big := b - a > 4.7
	var bw := clampf(b - a - LANE - WALL - 0.1, BATH_W, 2.36)
	var far := a if s < 0.0 else b
	var in_ := far - s * bw                                    # its wall to the way in
	var at := snappedf((in_ - s * WALL + (b if s < 0.0 else a)) * 0.5, 0.01)
	var zb := z1 + BATH
	_p._tile_floor(a, b, z0, zb + WALL, ["woven", carpet()])
	_p._across(zb + WALL * 0.5, minf(far, in_ - s * WALL), maxf(far, in_ - s * WALL), [])
	_p._along(in_ - s * WALL * 0.5, zb, z1, [[z1 + BATH * 0.52, LEAF, "room_door"]])
	_p._bath(minf(far, in_), maxf(far, in_), zb, z1, s, z1 + BATH * 0.52)
	if bw <= 2.3:
		_p._put("basin", far - s * 0.95, zb - 0.23, "b")
	# The beds stand with their heads against the wall of the bath's side, what one looks at from there on the other.
	var twin := not big and _r.randf() < 0.4
	var free := far - s * (2.05 + 0.55)                        # along the feet of the beds
	var had: int = _p._out.beds.size()
	_p._way = way + [[at, walk, lift], [at, z1 + 0.6, lift], [at, zb + 0.35, lift], [free, zb + 0.7, lift]]
	var list: Array = ["wardrobe"] if _r.randf() < 0.7 else []
	list += ["nightstand", "bed_single", "nightstand", "bed_single"] if twin else ["nightstand", "bed", "nightstand"]
	for p: String in _some(["armchair", "lamp_floor", "plant", "bookcase_low", "sofa"], 3 if big else 2):
		list.append(p)
	_p._line(list, zb + WALL + 0.05, z0 - 0.45, far, "r" if s < 0.0 else "l")
	list = _some(["dresser", "tv", "suitcase"], 3) + _some(["table_small", "armchair", "plant", "stereo", "lamp_floor", "magazines"], 2)
	_p._line(list, zb - 0.1, z0 - 0.45, b if s < 0.0 else a, "l" if s < 0.0 else "r")
	if big:                            # room enough to sit down
		var u := (free + (b if s < 0.0 else a)) * 0.5
		_p._put("coffee_table", clampf(u, a + 0.8, b - 0.8), z0 - 1.5, "b")
	(_p._out.beds as Array).resize(mini(_p._out.beds.size(), had + 1))
	if _p._out.beds.size() > had:
		var bed: Dictionary = _p._out.beds[had]
		(bed.way as Array).append([snappedf(free * _p._m, 0.01), lift, bed.at[1]])
	_r.randi_range(1, 3)               # as it always was: the dice after it stay the same
	_p._put("rug_inn", free, zb + 2.6, "r")
	_p._lamps(a, b, z0, zb, 1)
	rooms.append({"no": 0, "u": [a, b], "z": [z0, z1], "door": at, "bed": had, "bath": [in_ - s * -0.55, z1 + BATH * 0.52], "looks": "hotel_suite" if big else ("hotel_twin" if twin else "hotel_room")})
	return at


func _some(from: Array, n: int) -> Array:
	var left := from.duplicate()
	var out: Array = []
	while out.size() < n and not left.is_empty():
		out.append(left.pop_at(_r.randi() % left.size()))
	return out
