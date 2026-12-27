extends RefCounted
## What people leave in front of and behind buildings: rows of data/scenes.json, put down as props once the buildings stand, clear
## of doors, posts, ladders and each other. The bake calls run() last, so nothing here moves anything else.

const MapSource := preload("res://src/bake/map_source.gd")
const Rng := preload("res://src/core/rng.gd")
const Graph := preload("res://src/roads/graph.gd")
const Trades := preload("res://src/core/trades.gd")
const TABLE := "res://data/scenes.json"
const CELL := 4.0
const PAD_CELL := 64.0
const DOOR_ROOM := 1.7             # m to either side of a door that stay empty

static var _d: Dictionary = {}

var src: MapSource
var _taken: Dictionary = {}        # CELL square -> [[x, z, half room], ...]
var _roads: Dictionary = {}        # as in places.json, once somebody asks
var _pads: Dictionary = {}         # PAD_CELL square -> [pad, ...]


static func table() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _d


func _init(source: MapSource) -> void:
	src = source
	for p: Dictionary in src.pads:
		var xs: Array = p.xs
		for i in range(floori(float(xs[0]) / PAD_CELL), floori(float(xs[-1]) / PAD_CELL) + 1):
			for j in range(floori(float(p.z0) / PAD_CELL), floori(float(p.z1) / PAD_CELL) + 1):
				var k := Vector2i(i, j)
				if not _pads.has(k):
					_pads[k] = []
				(_pads[k] as Array).append(p)


## The paving here, or NAN.
func ground(x: float, z: float) -> float:
	for p: Dictionary in _pads.get(Vector2i(floori(x / PAD_CELL), floori(z / PAD_CELL)), []):
		if z < float(p.z0) or z > float(p.z1):
			continue
		var xs: Array = p.xs
		for i in xs.size() - 1:
			if x >= float(xs[i]) and x <= float(xs[i + 1]):
				return lerpf(p.ys[i], p.ys[i + 1], (x - float(xs[i])) / maxf(float(xs[i + 1]) - float(xs[i]), 0.001))
	return NAN


func _take(x: float, z: float, room: float) -> void:
	var k := Vector2i(floori(x / CELL), floori(z / CELL))
	if not _taken.has(k):
		_taken[k] = []
	(_taken[k] as Array).append([x, z, room])


func _free(x: float, z: float, room: float) -> bool:
	var a := floori(x / CELL)
	var b := floori(z / CELL)
	for i in range(a - 1, a + 2):
		for j in range(b - 1, b + 2):
			for t: Array in _taken.get(Vector2i(i, j), []):
				var r := room + float(t[2])
				if absf(float(t[0]) - x) < r and absf(float(t[1]) - z) < r:
					return false
	return true


## lots: [{p, house, front (world, middle of the front on the ground), n, w (half), deep, name}, ...] as src/bake/buildings.gd built them.
func run(lots: Array) -> void:
	for p: Array in src.places.props:
		_take(float(p[1]), float(p[3]), 0.45)
	for b: Array in src.places.blocks:
		_take(float(b[0]), float(b[1]), float(b[2]))
	for d: Dictionary in src.places.doors:
		_take(float(d.x), float(d.z), DOOR_ROOM)
	for g: Dictionary in src.places.gates:
		_take(float(g.x), float(g.z), DOOR_ROOM)
	for l: Dictionary in src.ladders:
		_take(float(l.x), float(l.z), 0.9)
	for q: Dictionary in src.places.parking:
		_take(float(q.x), float(q.z), 1.3)
	for q: Dictionary in src.places.seats:
		_take(float(q.x), float(q.z), 0.8)
	var by := {"front": [], "rear": [], "curb": []}
	for id: String in table().scenes:
		var s: Dictionary = table().scenes[id]
		(by[s.on] as Array).append(s)
	for lot: Dictionary in lots:
		if lot.house:                  # yards of houses: src/bake/city.gd
			continue
		var r := RandomNumberGenerator.new()
		r.seed = Rng.mix(int(lot.p.seed), "scenes")
		for on: String in ["front", "curb", "rear"]:
			_along(lot, on, by[on], r)


func _along(lot: Dictionary, on: String, rows: Array, r: RandomNumberGenerator) -> void:
	var n: Vector3 = lot.n
	var w := float(lot.w)
	var base: Vector3 = lot.front
	var out := n
	if on == "rear":
		base -= n * float(lot.deep)
		out = -n
	elif on == "curb":                 # the lamps' line: their post is 0.55 m from the curb
		base += n * (float(lot.set_back) + float(lot.walk) - 0.6)
		out = -n
	var right := Vector3.UP.cross(out)
	var says := Trades.words(String(lot.name))
	var fits := rows.filter(func(s: Dictionary) -> bool:
		return (not s.has("use") or lot.p.use in s.use) and (not s.has("words") or (s.words as Array).any(func(x: String) -> bool: return says.contains(x))))
	var sum := 0.0
	for s: Dictionary in fits:
		sum += float(s.often)
	if sum <= 0.0:
		return
	var each := float(table().room_for[on])
	for k in maxi(int(w * 2.0 / each + r.randf()), 0):
		if r.randf() > float(table().chance[on]):
			continue
		var x := r.randf() * sum
		var pick: Dictionary = fits[0]
		for s: Dictionary in fits:
			x -= float(s.often)
			if x < 0.0:
				pick = s
				break
		if float(pick.wide) > w * 2.0 - 0.6:
			continue
		if on == "rear" and float(pick.deep) > float(lot.yard) + 0.7:
			continue                   # it would stand in the alley
		for tries in 4:
			var along := r.randf_range(-w + float(pick.wide) * 0.5 + 0.2, w - float(pick.wide) * 0.5 - 0.2)
			if _put(pick, base + right * along, right, out, on, r):
				break


func _put(s: Dictionary, at: Vector3, right: Vector3, out: Vector3, on: String, r: RandomNumberGenerator) -> bool:
	if on == "curb" and (s.props as Array).any(func(p: Array) -> bool: return p[0] == "foodcart"):      # nobody buys anything on a square off the streets
		if _roads.is_empty():
			_roads = src.graph.to_data()
		if not Graph.on_sidewalk(Vector2(at.x, at.z), _roads):
			return false
	var half := float(s.wide) * 0.5
	var from := 0.0 if on != "curb" else -float(s.deep) * 0.5
	var steps := maxi(ceili(half * 2.0 / 0.8), 1)
	for i in steps + 1:                # room for all of it?
		for e: float in [from + 0.3, from + float(s.deep) - 0.2]:
			var q := at + right * lerpf(-half, half, float(i) / steps) + out * e
			if not _free(q.x, q.z, 0.28):
				return false
			var y := ground(q.x, q.z)
			if on == "rear" and (is_nan(y) or absf(y - at.y) > 5.0):
				return false
	for p: Array in s.props:
		var chance := float(p[4]) if p.size() > 4 else 1.0
		var lie := r.randf_range(-4.0, 4.0)
		if r.randf() > chance:
			continue
		var q := at + right * float(p[1]) + out * float(p[2])
		var y := ground(q.x, q.z)
		if is_nan(y):
			y = at.y
		var yaw := atan2(-out.x, -out.z) + deg_to_rad(float(p[3]) + lie)
		var row: Array = [p[0], snappedf(q.x, 0.01), snappedf(y + (float(p[5]) if p.size() > 5 else 0.0), 0.001), snappedf(q.z, 0.01), snappedf(yaw, 0.001)]
		if p[0] in ["firebarrel", "worklight"]:
			row.append_array([0.0, 0.0])
		src.places.props.append(row)
		_take(q.x, q.z, 0.4)
	return true
