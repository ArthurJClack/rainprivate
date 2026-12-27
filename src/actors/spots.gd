extends RefCounted
## What a body can find around it that isn't plain ground: ladders and places to sit or lean, from the baked map's
## places.json. The same on every machine. World coordinates; yaw is the way a person there faces.

const CELL := 16.0
const HIDE := 14000                # and from here on places to hide in: src/crime/hideouts.gd
const CHAIR := 1000                # numbers from here on are chairs in rooms that are there just now: src/economy/cards.gd

var data: Dictionary = {}
var ladders: Array = []            # {x, y, z, top, yaw}
var seats: Array = []              # {x, y, z, yaw, kind?: "lean"}
var taken := Callable()            # (seat) -> does someone sit there who isn't a player? From src/view/play.gd
var gone := Callable()             # (number) -> was this thing moved or broken? From src/props/props.gd
var chairs: Dictionary = {}        # number -> {x, y, z, yaw, up: where one stands when getting up, busy}
var hides := Callable()            # (number) -> the row of a place to hide in, {} = gone
var skies: Object = null           # windows of attics one climbs through: src/crime/skylights.gd
var hide_near := Callable()        # (at) -> the number of one within reach, -1 = none
var _near: Dictionary = {}         # Vector2i -> [[is_ladder, index], ...]


static func load_map(dir: String) -> RefCounted:
	var s := new()
	var f := dir + "/places.json"
	if FileAccess.file_exists(f):
		s.fill(JSON.parse_string(FileAccess.get_file_as_string(f)))
	return s


func fill(d: Dictionary) -> void:
	data = d
	_keep_stops_free()
	ladders = d.get("ladders", [])
	seats = d.get("seats", [])
	_near.clear()
	for k in 2:
		var list: Array = ladders if k == 0 else seats
		for i in list.size():
			var c := Vector2i(floori(float(list[i].x) / CELL), floori(float(list[i].z) / CELL))
			if not _near.has(c):
				_near[c] = []
			(_near[c] as Array).append([k == 0, i])


## Nobody parks at a bus stop: room for the bus to pull in, and out again. data.bays: where that was, for the bus.
func _keep_stops_free() -> void:
	var stops: Dictionary = {}         # 24 m squares -> where the shelters are
	for p: Array in data.get("props", []):
		if p[0] == "shelter":
			var at := Vector2(float(p[1]), float(p[3]))
			(stops.get_or_add(Vector2i((at / 24.0).floor()), []) as Array).append(at)
	var free: Array = []
	var bays: Array = []
	for p: Dictionary in data.get("parking", []):
		var at := Vector2(float(p.x), float(p.z))
		var way := Vector2(-sin(float(p.yaw)), -cos(float(p.yaw)))      # the way it faces is the way the lane beside it goes
		var c := Vector2i((at / 24.0).floor())
		var taken_ := false
		for k in 9:
			for s: Vector2 in stops.get(c + Vector2i(k % 3 - 1, k / 3 - 1), []):
				var ahead := (s - at).dot(way)
				taken_ = taken_ or ahead > -9.0 and ahead < 19.0 and absf((s - at).cross(way)) < 4.5
		(bays if taken_ else free).append(p)
	if data.has("parking"):
		data.parking = free
	data.bays = bays


## The ladder within reach of someone standing at p, or -1.
func ladder(p: Vector3, reach: float = 1.0) -> int:
	return _find(p, true, reach)


func seat(p: Vector3, reach: float = 1.3) -> int:
	for i: int in chairs:
		var c: Dictionary = chairs[i]
		if not bool(c.busy) and absf(p.y - float(c.y)) < 0.8 and Vector2(p.x - float(c.x), p.z - float(c.z)).length() < minf(reach, 0.95):
			return _closest(p, reach)
	return _find(p, false, reach)


func _closest(p: Vector3, reach: float) -> int:
	var best := -1
	var least := reach
	for i: int in chairs:
		var c: Dictionary = chairs[i]
		var d := Vector2(p.x - float(c.x), p.z - float(c.z)).length()
		if not bool(c.busy) and absf(p.y - float(c.y)) < 0.8 and d < least:
			least = d
			best = i
	return best


## What is known of that seat, {} when it isn't there (any more).
func row(i: int) -> Dictionary:
	if i >= HIDE:
		return hides.call(i) if hides.is_valid() else {}
	return seats[i] if i >= 0 and i < seats.size() else chairs.get(i, {})


func _find(p: Vector3, is_ladder: bool, reach: float) -> int:
	var best := -1
	var least := reach
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for x in range(c.x - 1, c.x + 2):
		for z in range(c.y - 1, c.y + 2):
			for e: Array in _near.get(Vector2i(x, z), []):
				if bool(e[0]) != is_ladder:
					continue
				if not is_ladder and gone.is_valid() and (seats[int(e[1])] as Dictionary).has("prop") and bool(gone.call(int(seats[int(e[1])].prop))):
					continue           # the bench isn't there any more
				var s: Dictionary = (ladders if is_ladder else seats)[int(e[1])]
				var low := float(s.y) - (0.8 if is_ladder else 1.0)
				var high := float(s.top) + 0.3 if is_ladder else float(s.y) + 1.0
				var d := Vector2(p.x - float(s.x), p.z - float(s.z)).length()
				if d < least and p.y > low and p.y < high and (is_ladder or not taken.is_valid() or not bool(taken.call(int(e[1])))):
					least = d
					best = int(e[1])
	return best
