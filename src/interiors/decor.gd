extends RefCounted
## What hangs on the walls, lies in the corners and stands on the counter of the rooms src/interiors/plan.gd made: rows of
## data/interiors/decor.json. Only boxes to look at: nothing here is in the way, so what can be reached stays reachable.
## Its own dice, from the address: the furniture doesn't move when a row is added. Pure numbers, safe on any thread.

const Rng := preload("res://src/core/rng.gd")
const Kit := preload("res://src/render/kit_models.gd")
const TABLE := "res://data/interiors/decor.json"
const WALL := 0.12
const EYE := 1.6

static var _d: Dictionary = {}

var _r := RandomNumberGenerator.new()
var _out: Dictionary
var _color: Callable               # (name, goods) -> [r, g, b], of the room
var _goods: Array
var _seen: Array = []
var _hung: Array = []              # [x, y, z, half] of what is already up
var _in: Array = []                # [x0, x1, z0, z1] of what is being decorated


static func prepare() -> void:
	if _d.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		for g: String in d.many:
			for k: String in d[g]:
				d[g][k]["id"] = k
		_d = d


static func add(out: Dictionary, seed_: int, color: Callable, goods: Array) -> void:
	var d: RefCounted = (load("res://src/interiors/decor.gd") as GDScript).new()
	d.call(&"_add", out, seed_, color, goods)


func _add(out: Dictionary, seed_: int, color: Callable, goods: Array) -> void:
	_out = out
	_color = color
	_goods = goods
	_r.seed = Rng.mix(seed_, "decor")
	_in = out.get("at", [float(out.size[0]) * -0.5, float(out.size[0]) * 0.5, 0.0, -float(out.size[2])])
	var area := (float(_in[1]) - float(_in[0])) * (float(_in[2]) - float(_in[3]))
	var many := {}
	for g: String in _d.many:
		var m: Array = _d.many[g]
		many[g] = clampi(roundi(area * float(m[0]) * _r.randf_range(0.7, 1.3)), int(m[1]), int(m[2]))
	var faces := _faces()
	for k in int(many.wall):
		_hang(faces)
	for k in int(many.floor):
		_drop(faces)
	for k in int(many.ceiling):
		_ceiling()
	if out.has("register"):
		_counter(int(many.top))


## A row of that group that fits this kind of room, {} = none.
func _pick(group: String) -> Dictionary:
	var fits: Array = []
	var sum := 0.0
	for k: String in _d[group]:
		var row: Dictionary = _d[group][k]
		var use := String(row.get("use", ""))
		if use == "any" or (use == "shop" and _out.kind != "home") or (row.has("kinds") and _out.kind in row.kinds):
			fits.append(row)
			sum += float(row.often)
	var x := _r.randf() * sum
	for row: Dictionary in fits:
		x -= float(row.often)
		if x < 0.0:
			return row
	return {}


func _put(row: Dictionary, at: Vector3, turn: float) -> void:
	if row.has("radio"):               # src/view/car_radio.gd plays it
		_out.radio = [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)]
	var b := Basis(Vector3.UP, turn)
	var swap := absf(sin(turn)) > 0.7
	var model := Kit.piece(row.id, row, hash([row.id, snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)]), at, turn)
	if not model.is_empty():
		_out.models.append(model)
		return
	for x: Array in row.boxes:
		var size := Vector3(x[1][0], x[1][1], x[1][2])
		if swap:
			size = Vector3(size.z, size.y, size.x)
		var mid := at + b * Vector3(x[2][0], x[2][1], x[2][2])
		_out.boxes.append([x[0], [size.x, size.y, size.z], [snappedf(mid.x, 0.001), snappedf(mid.y, 0.001), snappedf(mid.z, 0.001)], _color.call(x[3], _goods), float(x[4]) if x.size() > 4 else 0.0])


## Both sides of every wall as [middle on the ground, half its length, turn], without those that look outside.
func _faces() -> Array:
	var out: Array = []
	for b: Array in _out.boxes:
		if b[0] != "inner" or float(b[1][1]) < 2.0:
			continue
		var thin_x := absf(float(b[1][0]) - WALL) < 0.001
		if not thin_x and absf(float(b[1][2]) - WALL) > 0.001:
			continue
		var long := float(b[1][2]) if thin_x else float(b[1][0])
		if long < 0.6:
			continue
		for side: float in [-1.0, 1.0]:
			var n := Vector3(side, 0, 0) if thin_x else Vector3(0, 0, side)
			var at := Vector3(b[2][0], 0, b[2][2]) + n * WALL * 0.5
			var inside := at + n * 0.3
			if inside.x > float(_in[0]) + WALL and inside.x < float(_in[1]) - WALL and inside.z < float(_in[2]) and inside.z > float(_in[3]) + WALL:
				out.append([at, long * 0.5, atan2(n.x, n.z)])
	return out


## Nothing solid within that box? Walls it lies on don't count.
func _free(lo: Vector3, hi: Vector3) -> bool:
	for s: Array in _out.solids:
		var h := Vector3(s[0][0], s[0][1], s[0][2]) * 0.5
		var c := Vector3(s[1][0], s[1][1], s[1][2])
		if c.x - h.x < hi.x and c.x + h.x > lo.x and c.y - h.y < hi.y and c.y + h.y > lo.y and c.z - h.z < hi.z and c.z + h.z > lo.z:
			return false
	return true


func _hang(faces: Array) -> void:
	var row := _pick("wall")
	if _seen.has(row):                 # once more, for something not in here yet
		row = _pick("wall")
	if row.is_empty() or faces.is_empty() or _seen.has(row):
		return
	var half := float(row.wide) * 0.5
	for tries in 10:
		var f: Array = faces[_r.randi() % faces.size()]
		var room := float(f[1]) - half - 0.08
		if room < 0.0:
			continue
		var turn := float(f[2])
		var b := Basis(Vector3.UP, turn)
		var top := float(_out.size[1])
		var y := top - 0.45 if row.get("high", false) else EYE + _r.randf_range(-0.05, 0.12)
		var at: Vector3 = (f[0] as Vector3) + b.x * _r.randf_range(-room, room) + Vector3.UP * y
		if not row.get("high", false) and not row.get("low", false) and not _open(at, b, half) and top > 2.95:
			at.y = top - 0.52          # over the shelves then
		if not _open(at, b, half) or not _apart(at, half):
			continue
		_hung.append([at.x, at.y, at.z, half])
		_seen.append(row)
		_put(row, at, turn)
		return


func _open(at: Vector3, b: Basis, half: float) -> bool:
	var p := at + b.x * half + b.z * 0.02 + Vector3.UP * 0.42
	var q := at - b.x * half + b.z * 0.4 - Vector3.UP * 0.42
	return _free(p.min(q), p.max(q) - Vector3(0, 0.02, 0))


func _apart(at: Vector3, half: float) -> bool:
	for h: Array in _hung:
		if absf(float(h[1]) - at.y) < 0.95 and Vector2(float(h[0]) - at.x, float(h[2]) - at.z).length() < half + float(h[3]) + 0.12:
			return false
	for k: String in ["panel"]:        # the alarm has to stay in sight
		if _out.has(k) and Vector3(_out[k][0], _out[k][1], _out[k][2]).distance_to(at) < half + 0.35:
			return false
	if _out.has("camera") and Vector3(_out.camera.at[0], _out.camera.at[1], _out.camera.at[2]).distance_to(at) < half + 0.5:
		return false
	return true


func _drop(faces: Array) -> void:
	var row := _pick("floor")
	if row.is_empty() or faces.is_empty():
		return
	var room := float(row.room)
	for tries in 8:
		var f: Array = faces[_r.randi() % faces.size()]
		if float(f[1]) < room:
			continue
		var b := Basis(Vector3.UP, float(f[2]))
		var at: Vector3 = (f[0] as Vector3) + b.x * _r.randf_range(-1.0, 1.0) * (float(f[1]) - room) + b.z * (room + 0.04 + _r.randf() * 0.25)
		if not _free(at - Vector3(room, -0.02, room), at + Vector3(room, 0.4, room)) or not _apart(at, room) or at.z > float(_in[2]) - room - 0.3:
			continue
		var on_way: bool = (_out.doors as Array).any(func(d: Array) -> bool: return Vector2(float(d[1]) - at.x, float(d[2]) - at.z).length() < 1.5)
		if on_way:
			continue
		_hung.append([at.x, at.y, at.z, room])
		_put(row, at, [0.0, PI * 0.5, PI, -PI * 0.5][_r.randi() % 4])
		return


func _ceiling() -> void:
	var row := _pick("ceiling")
	if row.is_empty():
		return
	var top := float(_out.size[1])
	for tries in 6:
		var at := Vector3(lerpf(_in[0], _in[1], _r.randf_range(0.15, 0.85)), top, lerpf(_in[2], _in[3], _r.randf_range(0.2, 0.8)))
		var clear: bool = _free(at + Vector3(-0.7, -0.6, -1.65), at + Vector3(0.7, -0.05, 1.65)) and _apart(at, 1.2)
		for l: Array in _out.lights:
			clear = clear and Vector2(float(l[0]) - at.x, float(l[2]) - at.z).length() > 1.3
		if clear:
			_hung.append([at.x, at.y, at.z, 1.2])
			_put(row, at, 0.0)
			return


## Next to the till. The room may be mirrored: the customers are on the side the clerk isn't.
func _counter(many: int) -> void:
	var till: Array = _out.register
	var to := signf(float(till[0]) - float(_out.clerk.at[0]))
	var under := Vector3(till[0], float(till[1]) - 0.08, till[2])
	var z := under.z + 0.42
	for k in many:
		var row := _pick("top")
		if row.is_empty():
			return
		if k == 2:
			z = under.z - 1.05         # leave room for the money
		z += float(row.wide) * 0.5 * (1.0 if k < 2 else -1.0)
		var at := Vector3(under.x - to * 0.02, under.y, z)
		if _free(at + Vector3(-0.05, -0.04, -0.05), at + Vector3(0.05, 0.0, 0.05)):       # past the end of the counter
			return
		_put(row, at, 0.0 if to > 0.0 else PI)
		z += (float(row.wide) * 0.5 + 0.05) * (1.0 if k < 2 else -1.0)
