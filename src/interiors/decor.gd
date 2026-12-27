extends RefCounted
## What hangs on the walls, lies in the corners and stands on the counter of the rooms src/interiors/plan.gd made: rows of
## data/interiors/decor.json. Only boxes to look at: nothing here is in the way, so what can be reached stays reachable.
## Its own dice, from the address: the furniture doesn't move when a row is added. Pure numbers, safe on any thread.

const Rng := preload("res://src/core/rng.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Lights := preload("res://src/interiors/lights.gd")
const TABLE := "res://data/interiors/decor.json"
const WALL := 0.12
const EYE := 1.6

static var _d: Dictionary = {}

var _r := RandomNumberGenerator.new()
var _out: Dictionary
var _color: Callable               # (name, goods) -> [r, g, b], of the room
var _goods: Array
var _as: Array = []                # on a floor with several rooms: which one it is, and what it is like
var _seen: Array = []
var _los := PackedVector3Array()   # both ends of everything solid
var _his := PackedVector3Array()
var _had: Dictionary = {}          # [model, which one of them] that are in here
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
	_hung = out.get("panes", [])
	out.erase("panes")
	_measure([])
	for m: Array in out.models:
		_had[[m[0], int(m[1])]] = true
	_wall_lamps(faces)
	for z: Array in out.get("zones", []):
		_zone(z, faces)
	_as = []
	_measure([])
	if out.has("zones"):
		many.wall = 0
		many.floor = 0
	for k in int(many.wall):
		_hang(faces)
	for k in int(many.floor):
		_drop(faces)
	for k in int(many.ceiling) if not out.has("faces") else 0:
		_ceiling()
	if out.has("register"):
		_counter(int(many.top))
	for w: Dictionary in out.get("wet", []):
		_seen.clear()
		for k in int(many.wet):
			_hang(w.faces, "wet")
		for k in int(many.wet_floor):
			_drop(w.faces, "wet_floor")
	out.erase("wet")
	out.erase("zones")


## One room of a floor that has several: what hangs there is what such a room has, as much as its walls are long.
## zone: [[x0, x1, front, back] or [] = whatever no other zone has, [the room, the kind of place it is like]].
func _zone(zone: Array, faces: Array) -> void:
	_as = zone[1]
	_seen.clear()
	var here := _within(faces, zone[0])
	var long := 0.0
	for f: Array in here:
		long += float(f[1]) * 2.0
	if here.is_empty():
		return
	_measure(zone[0])
	for k in clampi(roundi(long * _r.randf_range(0.36, 0.58)), 2, 11):
		_hang(here)
	for k in clampi(roundi(long * _r.randf_range(0.14, 0.26)), 2, 5):
		_drop(here)


## What of those walls is in that room, or in none of them ([]): the outer ones go past several.
func _within(faces: Array, room: Array) -> Array:
	var out: Array = []
	for f: Array in faces:
		var at: Vector3 = f[0]
		var b := Basis(Vector3.UP, float(f[2]))
		var by_x := absf(b.x.x) > 0.5
		var in_: Vector3 = at + b.z * 0.3
		var mid := at.x if by_x else at.z
		var cuts: Array = []           # from where to where it is in a room
		for z: Array in _out.zones:
			var r: Array = z[0]
			if r.is_empty() or not room.is_empty() and r != room:
				continue
			if by_x and in_.z < float(r[2]) and in_.z > float(r[3]):
				cuts.append([float(r[0]), float(r[1])])
			elif not by_x and in_.x > float(r[0]) and in_.x < float(r[1]):
				cuts.append([float(r[3]), float(r[2])])
		var left: Array = [[mid - float(f[1]), mid + float(f[1])]]
		if room.is_empty():
			for c: Array in cuts:
				var rest: Array = []
				for l: Array in left:
					rest.append([l[0], minf(l[1], c[0])])
					rest.append([maxf(l[0], c[1]), l[1]])
				left = rest
		elif cuts.is_empty():
			continue
		else:
			left = [[maxf(left[0][0], cuts[0][0]), minf(left[0][1], cuts[0][1])]]
		for l: Array in left:
			if float(l[1]) - float(l[0]) > 0.6:
				var half := (float(l[1]) + float(l[0])) * 0.5
				out.append([Vector3(half, at.y, at.z) if by_x else Vector3(at.x, at.y, half), (float(l[1]) - float(l[0])) * 0.5, f[2]])
	return out


## In a bathroom hangs only what belongs there.
func _damp(at: Vector3) -> bool:
	return (_out.get("wet", []) as Array).any(func(w: Dictionary) -> bool:
		return at.x > float(w.at[0]) and at.x < float(w.at[1]) and at.z < float(w.at[2]) and at.z > float(w.at[3]))


## A row of that group that fits this kind of room, {} = none.
func _pick(group: String) -> Dictionary:
	var fits: Array = []
	var sum := 0.0
	for k: String in _d[group]:
		var row: Dictionary = _d[group][k]
		var use := String(row.get("use", ""))
		if row.get("till", false) and not _as.is_empty():      # that's for where the customers are
			continue
		if use == "any" or (use == "shop" and _out.kind not in ["home", "loft"]) or (row.has("kinds") and (_out.kind in row.kinds if _as.is_empty() else _as.any(func(k: String) -> bool: return k in row.kinds))):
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
	var dice := absi(hash([_r.seed, row.id, snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)]))
	var model := Kit.piece(row.id, row, dice, at, turn)
	for k in 6:                        # not the same picture twice, as long as there are others
		if model.is_empty() or not _had.has([model[0], int(model[1])]):
			break
		dice += 1
		model = Kit.piece(row.id, row, dice, at, turn)
	if not model.is_empty():
		_out.models.append(model)
		_had[[model[0], int(model[1])]] = true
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
	for f: Array in _out.get("faces", []):       # under a roof: the parts of a wall that are high enough
		var by_x := float(f[0][0]) > float(f[0][1])
		for side: float in [-1.0, 1.0]:
			var n := Vector3(0, 0, side) if by_x else Vector3(side, 0, 0)
			var at := Vector3(f[1][0], 0, f[1][1]) + n * WALL * 0.5
			var inside := at + n * 0.3
			if inside.x > float(_in[0]) + WALL and inside.x < float(_in[1]) - WALL and inside.z < float(_in[2]) - WALL * 3.0 and inside.z > float(_in[3]) + WALL:
				out.append([at, float(f[2]) * 0.5, atan2(n.x, n.z)])
	return out


## Nothing solid within that box? Walls it lies on don't count.
func _free(lo: Vector3, hi: Vector3) -> bool:
	for k in _los.size():
		var a := _los[k]
		var b := _his[k]
		if a.x < hi.x and b.x > lo.x and a.z < hi.z and b.z > lo.z and a.y < hi.y and b.y > lo.y:
			return false
	return true


## What stands in here, or only what stands in that part of it: [x0, x1, front, back].
func _measure(part: Array) -> void:
	_los.clear()
	_his.clear()
	for s: Array in _out.solids:
		var h := Vector3(s[0][0], s[0][1], s[0][2]) * 0.5
		var c := Vector3(s[1][0], s[1][1], s[1][2])
		if part.is_empty() or (c.x + h.x > float(part[0]) and c.x - h.x < float(part[1]) and c.z - h.z < float(part[2]) and c.z + h.z > float(part[3])):
			_los.append(c - h)
			_his.append(c + h)


func _hang(faces: Array, group: String = "wall") -> void:
	var row := _pick(group)
	for k in 4:                        # something not in here yet
		if _seen.count(row) >= int(row.get("again", 1)):
			row = _pick(group)
	if row.is_empty() or faces.is_empty() or _seen.count(row) >= int(row.get("again", 1)):
		return
	var tall := float(row.get("tall", 0.84)) * 0.5
	var half := float(row.wide) * 0.5
	for tries in 14:
		var f: Array = faces[_r.randi() % faces.size()]
		var room := float(f[1]) - half - 0.08
		if room < 0.0:
			continue
		var turn := float(f[2])
		var b := Basis(Vector3.UP, turn)
		var top := float(_out.size[1])
		var y := top - 0.45 if row.get("high", false) else float(row.get("up", EYE)) + _r.randf_range(-0.05, 0.12)
		var at: Vector3 = (f[0] as Vector3) + b.x * _r.randf_range(-room, room) + Vector3.UP * y
		if group == "wall" and _damp(at + b.z * 0.3):
			continue
		if not row.get("high", false) and not row.get("low", false) and not _open(at, b, half, tall):
			if tries < 5:              # a bare piece of wall is better than one over the shelves
				continue
			if top > 2.95 and tall < 0.5:
				at.y = top - 0.52
		if not _open(at, b, half, tall) or not _apart(at, half):
			continue
		_hung.append([at.x, at.y, at.z, half])
		_seen.append(row)
		_put(row, at, turn)
		return


func _open(at: Vector3, b: Basis, half: float, tall: float = 0.42) -> bool:
	var p := at + b.x * half + b.z * 0.02 + Vector3.UP * tall
	var q := at - b.x * half + b.z * 0.4 - Vector3.UP * tall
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


## Pairs of lamps on the longer walls, where the place is one for that: lights.json, sconces.
func _wall_lamps(faces: Array) -> void:
	var looks: Array = Lights.sconces(_out.kind)
	if looks.is_empty():
		return
	var look: int = looks[_r.randi() % looks.size()]
	var left := 4
	for f: Array in faces:
		if float(f[1]) < 1.3 or left <= 0 or _r.randf() < 0.3:
			continue
		var b := Basis(Vector3.UP, float(f[2]))
		var off := minf(float(f[1]) * 0.5, 2.2)
		for side: float in [-1.0, 1.0]:
			var at: Vector3 = (f[0] as Vector3) + b.x * off * side + Vector3.UP * 1.78
			if _damp(at + b.z * 0.3) or not _open(at, b, 0.15, 0.25) or not _apart(at, 0.12):
				continue
			left -= 1
			_hung.append([at.x, at.y, at.z, 0.15])
			_out.lamps.append((_out.boxes as Array).size())
			_out.boxes.append(["glow", [0.16, 0.2, 0.16], [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)], [1.0, 0.86, 0.66], 2.0, look, float(f[2])])


func _drop(faces: Array, group: String = "floor") -> void:
	var row := _pick(group)
	if row.is_empty() or faces.is_empty():
		return
	var room := float(row.room)
	for tries in 8:
		var f: Array = faces[_r.randi() % faces.size()]
		if float(f[1]) < room:
			continue
		var b := Basis(Vector3.UP, float(f[2]))
		var at: Vector3 = (f[0] as Vector3) + b.x * _r.randf_range(-1.0, 1.0) * (float(f[1]) - room) + b.z * (room + 0.04 + _r.randf() * 0.25)
		if row.has("tall"):            # stands with its back to it
			at = (f[0] as Vector3) + b.x * _r.randf_range(-1.0, 1.0) * (float(f[1]) - room) + b.z * float(row.get("off", 0.02))
		if group == "floor" and _damp(at):
			continue
		if not _free(at - Vector3(room, -0.02, room), at + Vector3(room, float(row.get("tall", 0.4)), room)) or not _apart(at, room) or at.z > float(_in[2]) - room - 0.3:
			continue
		var on_way: bool = (_out.doors as Array).any(func(d: Array) -> bool: return Vector2(float(d[1]) - at.x, float(d[2]) - at.z).length() < 1.5)
		if on_way:
			continue
		_hung.append([at.x, at.y, at.z, room])
		_put(row, at, [0.0, PI * 0.5, PI, -PI * 0.5][_r.randi() % 4] if not row.has("tall") else float(f[2]))
		return


func _ceiling() -> void:
	if _out.has("zones"):
		_as = [_out.kind]
	var row := _pick("ceiling")
	if row.is_empty():
		return
	var top := float(_out.size[1])
	for tries in 6:
		var at := Vector3(lerpf(_in[0], _in[1], _r.randf_range(0.15, 0.85)), top, lerpf(_in[2], _in[3], _r.randf_range(0.2, 0.8)))
		var clear: bool = not _damp(at) and _free(at + Vector3(-0.7, -0.6, -1.65), at + Vector3(0.7, -0.05, 1.65)) and _apart(at, 1.2)
		for l: Array in _out.lights:
			clear = clear and Vector2(float(l[0]) - at.x, float(l[2]) - at.z).length() > 1.3
		for k: int in _out.lamps:      # what hangs there
			var l: Array = _out.boxes[k]
			clear = clear and Vector2(maxf(absf(float(l[2][0]) - at.x) - float(l[1][0]) * 0.5, 0.0), maxf(absf(float(l[2][2]) - at.z) - float(l[1][2]) * 0.5, 0.0)).length() > float(row.get("room", 0.75))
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
