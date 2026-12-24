extends RefCounted
## What is behind a front door: the same lot always gives the same rooms, on every machine and in the baker. Pure numbers,
## safe on any thread. Furniture: data/interiors/pieces.json, how rooms are furnished: data/interiors/kits.json.
##
## make() gives a row like those of data/interiors.json (m from the middle of the front, x to the right seen from the street,
## z out to the street), with these on top:
##   solids  [[size, middle], ...] what one bumps into, floor and ceiling included
##   beds    like browse: where they sleep. In a home, browse is where they sit
##   lamps   boxes like the others, but they can be switched off
##   loot    [[x, y, z, row of data/interiors/loot.json], ...]
##   panel   [x, y, z, face] of the alarm
##   look    a number that tells two layouts apart
##
## Shops: an aisle along the front, from it one down every gap between the shelves and one behind the counter, which leads on
## to the back room. Homes: the living room at the front, a hall from there to the back, rooms on both sides of it. So
## everything can be reached by construction; interiors_test walks through all of them anyway.

const PIECES := "res://data/interiors/pieces.json"
const KITS := "res://data/interiors/kits.json"
const WALL := 0.12
const FRONT := 1.7                 # m deep, the aisle behind the front
const LANE := 1.0                  # behind the counter
const AISLE := 1.2
const DEEP := 13.0                 # no room goes further back
const WIDE := 22.0
const HALL := 1.3
const LOOT := 9                    # places worth a look, more or less
const LEAF := 1.16                 # an opening for data/doors.json `staff_door`, `room_door`

static var _pieces: Dictionary = {}
static var _kits: Dictionary = {}

var _r := RandomNumberGenerator.new()
var _m := 1.0                      # -1: mirrored
var _w := 0.0
var _d := 0.0
var _h := 0.0
var _pal: Array
var _paper: Array                  # [color, pattern] of the walls
var _kit: Dictionary
var _out: Dictionary
var _look := 17
var _way: Array = []               # [u, z] from the door to the room being furnished


## Before the first make(), on the main thread.
static func prepare() -> void:
	if _kits.is_empty():
		_pieces = JSON.parse_string(FileAccess.get_file_as_string(PIECES))
		_kits = JSON.parse_string(FileAccess.get_file_as_string(KITS))


## What kind of place that is, by its sign.
static func kind_of(use: String, name: String) -> String:
	prepare()
	var rest := ""
	for k: String in _kits.kinds:
		var row: Dictionary = _kits.kinds[k]
		if not use in row.use:
			continue
		if not row.has("words"):
			rest = k if rest == "" else rest
			continue
		for w: String in row.words:
			if name.to_upper().contains(w):
				return k
	return rest


static func kit(kind: String) -> Dictionary:
	prepare()
	return _kits.kinds.get(kind, {})


## The front: where its door and its windows are, for a wall w m wide. door: middle x and width.
static func front(w: float, door_at: float, door_wide: float, sill: float, most: int = 99) -> Dictionary:
	var panes: Array = []
	for side: float in [-1.0, 1.0]:
		var from := door_at + side * (door_wide * 0.5 + 0.35)
		var room := w * 0.5 - 0.4 - from * side
		var n := mini(floori((room + 0.17) / 1.75), most)
		for k in n:
			panes.append(snappedf(from + side * (0.79 + 1.75 * k + (room - n * 1.75 + 0.17) * 0.5), 0.01))
	panes.sort()
	return {"door": [door_at, door_wide, 2.12], "panes": panes, "sill": sill}


## of: {seed, use, name, w, deep, h, door (x)}
static func make(of: Dictionary) -> Dictionary:
	var p: RefCounted = (load("res://src/interiors/plan.gd") as GDScript).new()
	return p.call(&"_make", of)


func _make(of: Dictionary) -> Dictionary:
	var kind := kind_of(String(of.use), String(of.name))
	_kit = _kits.kinds[kind]
	_r.seed = int(of.seed)
	_w = float(of.w)
	_d = float(of.deep)
	_h = float(of.h)
	var door := float(of.door)
	_m = signf(door) if absf(door) > 0.6 else (1.0 if _r.randf() < 0.5 else -1.0)      # the counter goes to the far side
	var which := _r.randi() % (_kits.palettes as Array).size()
	_pal = _kits.palettes[which]
	_paper = [_pal[0], float(_kit.get("walls", _r.randi() % 3))]
	_look = hash([kind, which, _paper[1], _m, snappedf(_w, 0.5), snappedf(_d, 0.5)])
	_out = {"kind": kind, "size": [_w, _h, _d], "boxes": [], "solids": [], "doors": [], "lights": [], "browse": [], "loot": [], "beds": [], "lamps": []}
	if _kit.get("dim", false):
		_out.dim = true
	_shell()
	if kind == "home":
		_home(door * _m)
	else:
		_shop()
	_out.look = _look
	if kind != "home":                 # there they sit on things
		_out.browse = (_out.browse as Array).filter(func(b: Dictionary) -> bool: return _clear(b.at[0], b.at[1]))
	if kind == "warehouse":            # stacks of crates can wall one in
		_out.loot = _reached(door * _m)
	var bulbs: Array = []
	for i in range((_out.lamps as Array).size() - 1, -1, -1):
		bulbs.append(_out.boxes[_out.lamps[i]])
		_out.boxes.remove_at(_out.lamps[i])
	_out.lamps = bulbs
	var drop := func(l: Array) -> bool: return l[3] in ["crate", "table", "files", "desk", "drawer"]
	while _out.loot.size() > LOOT and (_out.loot as Array).any(drop):          # nobody searches forty boxes
		var k := _r.randi() % (_out.loot as Array).size()
		if drop.call(_out.loot[k]):
			_out.loot.remove_at(k)
	return _out


## The things to take one can walk up to, from the door on.
func _reached(door: float) -> Array:
	const STEP := 0.2
	var seen := {}
	var todo: Array[Vector2i] = [Vector2i(roundi(door * _m / STEP), -3)]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if seen.has(c) or c.y > -2 or c.y * STEP < -_d + 0.3 or absf(c.x * STEP) > _w * 0.5 - 0.3 or not _clear(c.x * STEP, c.y * STEP):
			continue
		seen[c] = true
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			todo.append(c + d)
	return (_out.loot as Array).filter(func(l: Array) -> bool:
		var m := Vector2i(roundi(float(l[0]) / STEP), roundi(float(l[2]) / STEP))
		for x in range(-4, 5):
			for y in range(-4, 5):
				if x * x + y * y < 20 and seen.has(m + Vector2i(x, y)):
					return true
		return false)


## Room for somebody's shoulders there?
func _clear(x: float, z: float, wide: float = 0.31) -> bool:
	for s: Array in _out.solids:
		if float(s[1][1]) - float(s[0][1]) * 0.5 < 1.8 and float(s[1][1]) + float(s[0][1]) * 0.5 > 0.3 and absf(float(s[1][0]) - x) < float(s[0][0]) * 0.5 + wide and absf(float(s[1][2]) - z) < float(s[0][2]) * 0.5 + wide:
			return false
	return true


# --------------------------------------------------------------------------------------------------------- small helpers
func _box(mat: String, size: Vector3, at: Vector3, c: Array, shine: float = 0.0, solid: bool = false) -> void:
	var mid := [snappedf(at.x * _m, 0.001), at.y, at.z]
	_out.boxes.append([mat, [size.x, size.y, size.z], mid, c, shine])
	if solid:
		_out.solids.append([[size.x, size.y, size.z], mid])


func _color(n: Variant, goods: Array) -> Array:
	if n is Array:
		return n
	match String(n):
		"a": return _pal[1]
		"b": return _pal[2]
		"cloth": return _pal[3]
		"wood": return _pal[4]
		"g": return goods[_r.randi() % goods.size()]
	return _kits.colors[n]


## Walls and the like: inside, so any building may stand around it.
func _shell() -> void:
	var floor_: Array = _kit.floor
	_box(floor_[0], Vector3(_w, 0.3, _d), Vector3(0, -0.145, -_d * 0.5), floor_[1], 0.0, true)
	_box("inner", Vector3(_w, WALL, _d), Vector3(0, _h + 0.06, -_d * 0.5), [0.7, 0.69, 0.65], 0.0, true)
	for k: float in [-1.0, 1.0]:
		_wall(Vector3(WALL, _h, _d), Vector3((_w * 0.5 - 0.06) * k, _h * 0.5, -_d * 0.5))
	_wall(Vector3(_w, _h, WALL), Vector3(0, _h * 0.5, -_d + 0.06))


func _wall(size: Vector3, at: Vector3) -> void:
	if size.x > 0.01 and size.y > 0.01 and size.z > 0.01:
		_box("inner", size, at, _paper[0], _paper[1], true)


## A wall from side to side at z, from u0 to u1, with openings: [middle, wide, kind of door or ""].
func _across(z: float, u0: float, u1: float, gaps: Array) -> void:
	var u := u0
	for g: Array in gaps:
		var a := float(g[0]) - float(g[1]) * 0.5
		var b := a + float(g[1])
		_wall(Vector3(a - u, _h, WALL), Vector3((u + a) * 0.5, _h * 0.5, z))
		_wall(Vector3(b - a, _h - 2.12, WALL), Vector3((a + b) * 0.5, _h * 0.5 + 1.06, z))
		if String(g[2]) != "":
			_out.doors.append([g[2], snappedf(a if _m > 0.0 else -b, 0.001) + 0.01, z, 0.0])
		u = b
	_wall(Vector3(u1 - u, _h, WALL), Vector3((u + u1) * 0.5, _h * 0.5, z))


## The same from the front to the back at u, z0 > z1.
func _along(u: float, z0: float, z1: float, gaps: Array) -> void:
	var z := z0
	for g: Array in gaps:
		var a := float(g[0]) + float(g[1]) * 0.5
		var b := a - float(g[1])
		_wall(Vector3(WALL, _h, z - a), Vector3(u, _h * 0.5, (z + a) * 0.5))
		_wall(Vector3(WALL, _h - 2.12, a - b), Vector3(u, _h * 0.5 + 1.06, (a + b) * 0.5))
		if String(g[2]) != "":
			_out.doors.append([g[2], snappedf(u * _m, 0.001), a - 0.01, PI * 0.5])
		z = b
	_wall(Vector3(WALL, _h, z - z1), Vector3(u, _h * 0.5, (z + z1) * 0.5))


static func _size(piece: String) -> Vector3:
	var s: Array = _pieces[piece].size
	return Vector3(s[0], s[1], s[2])


## A piece with the middle of its foot at (u, z). faces: "f" the street, "b" the back, "r" and "l" along u.
func _put(piece: String, u: float, z: float, faces: String) -> void:
	var row: Dictionary = _pieces[piece]
	var turn: float = {"f": 0.0, "r": PI * 0.5, "b": PI, "l": -PI * 0.5}[faces]
	var b := Basis(Vector3.UP, turn)
	var goods: Array = _kits.goods[row.get("goods", "mixed")]
	var swap := faces == "r" or faces == "l"
	for x: Array in row.boxes:
		var size := Vector3(x[1][0], x[1][1], x[1][2])
		var at := b * Vector3(x[2][0], x[2][1], x[2][2])
		if swap:
			size = Vector3(size.z, size.y, size.x)
		_box(x[0], size, Vector3(u + at.x, at.y, z + at.z), _color(x[3], goods), float(x[4]) if x.size() > 4 else 0.0)
	var s := _size(piece)
	if s.y > 0.3:
		var tall := 0.56 if row.has("sleep") else s.y          # what one lies on, not the board behind it
		_out.solids.append([[s.z if swap else s.x, tall, s.x if swap else s.z], [snappedf(u * _m, 0.001), tall * 0.5, z]])
	for l: Array in row.get("loot", []):
		var at := b * Vector3(l[0], l[1], l[2])
		_out.loot.append([snappedf((u + at.x) * _m, 0.01), l[1], snappedf(z + at.z, 0.01), l[3]])
	for k: String in ["sit", "sleep"] if _out.kind == "home" else []:
		if row.has(k):
			var at := b * Vector3(row[k][0], 0.0, row[k][1])
			var way: Array = []
			for p: Array in _way:
				way.append([snappedf(float(p[0]) * _m, 0.01), snappedf(float(p[1]), 0.01)])
			_out["browse" if k == "sit" else "beds"].append({"at": [snappedf((u + at.x) * _m, 0.01), snappedf(z + at.z, 0.01)], "face": _face(faces), "way": way})
	_look = hash([_look, piece, snappedf(u, 0.1), snappedf(z, 0.1)])


## Which way someone looks, as Body.yaw on top of the room's.
func _face(to: String) -> float:
	return {"b": 0.0, "f": PI, "l": PI * 0.5 * _m, "r": -PI * 0.5 * _m}[to]


## Pieces in a line against a wall. from .. to: where along it. at: where the wall is. Nothing goes into `keep` [a, b].
func _line(list: Array, from: float, to: float, at: float, faces: String, keep: Array = []) -> void:
	var u := minf(from, to)
	var end := maxf(from, to)
	for piece: String in list:
		var s := _size(piece)
		var long := s.z if piece == "booth" else s.x
		var out := s.x if piece == "booth" else s.z
		for k: Array in keep:
			if u < float(k[1]) and u + long > float(k[0]):
				u = float(k[1])
		if u + long > end + 0.001:
			continue
		var mid := u + long * 0.5
		match faces:
			"f": _put(piece, mid, at + out * 0.5 + 0.02, "f")
			"b": _put(piece, mid, at - out * 0.5 - 0.02, "b")
			"r": _put(piece, at + out * 0.5 + 0.02, mid, "f" if piece == "booth" else "r")
			"l": _put(piece, at - out * 0.5 - 0.02, mid, "f" if piece == "booth" else "l")
		u += long + 0.06


func _pick(from: Array) -> String:
	return from[_r.randi() % from.size()]


## Enough to fill a wall, with every one of `once` among them.
func _mix(from: Array, once: Array, long: float) -> Array:
	var out: Array = []
	var first := _pick(from)
	var l := 0.0
	while l < long + 1.0:
		var p := first if _r.randf() < 0.55 else _pick(from)
		out.append(p)
		l += _size(p).x
	for p: String in once:
		if _r.randf() < 0.6:
			out.insert(_r.randi() % (out.size() + 1), p)
	return out


## Lamps in rows, and the light they give. Never more than four of those: a mesh takes eight in all.
func _lamps(u0: float, u1: float, z0: float, z1: float, most: int) -> void:
	var nx := 2 if u1 - u0 > 6.5 and most > 1 else 1
	var nz := 2 if z0 - z1 > 6.5 and most >= nx * 2 else 1
	for i in nx:
		for j in nz:
			var u := lerpf(u0, u1, (i + 0.5) / nx)
			var z := lerpf(z0, z1, (j + 0.5) / nz)
			var dim: bool = _kit.get("dim", false)
			_out.lamps.append(_out.boxes.size())
			_box("glow", Vector3(0.5, 0.12, 0.5) if dim or _out.kind == "home" else Vector3(minf(2.2, u1 - u0 - 0.4), 0.05, 0.26), Vector3(u, _h - 0.05, z), [1.0, 0.72, 0.42] if dim or _out.kind == "home" else [1.0, 0.97, 0.88], 1.6 if dim else 3.0)
			_out.lights.append([snappedf(u * _m, 0.01), _h - 0.6, snappedf(z, 0.01)])


# ---------------------------------------------------------------------------------------------------------------- shops
## u: from the wall behind the counter over to the other side; the door is nearer to that one.
func _shop() -> void:
	var left := -_w * 0.5 + WALL
	var right := _w * 0.5 - WALL
	var store := 2.6 if _d >= 8.5 else 0.0
	var back := -(_d - WALL - store)
	var behind := String(_kit.behind)
	var bd := _size(behind).z
	var counter := String(_kit.counter)
	var cs := _size(counter)
	if _w < bd + LANE + cs.z + AISLE + 1.0:                    # a hole in the wall: nothing behind the counter
		behind = ""
		bd = 0.0
	var lane := left + bd + LANE * 0.5
	var cu := left + bd + LANE + cs.z * 0.5
	var long := cs.x
	_put(counter, cu, -FRONT - cs.x * 0.5, "r")
	if -FRONT - cs.x * 2.0 - 0.9 > back and _r.randf() < 0.6 and cs.x < 3.0:
		_put(counter, cu, -FRONT - cs.x * 1.5, "r")
		long = cs.x * 2.0
	if behind != "":
		_line(_mix([behind], [], long), -FRONT - long, -FRONT, left, "r")
	var mid := -FRONT - cs.x * 0.5
	_out.clerk = {"at": [snappedf(lane * _m, 0.01), mid], "face": _face("r"), "way": [[snappedf(lane * _m, 0.01), -0.9]]}
	if _kit.has("till"):
		var top := cs.y
		_box("paint", Vector3(0.42, 0.16, 0.44), Vector3(cu, top + 0.08, mid), _kits.colors.dark)
		_box("paint", Vector3(0.08, 0.26, 0.34), Vector3(cu + 0.05, top + 0.27, mid), _kits.colors.dark)
		_box("glow", Vector3(0.02, 0.12, 0.24), Vector3(cu, top + 0.31, mid), [0.2, 0.9, 0.4], 1.6)
		_out.register = [snappedf(cu * _m, 0.01), top + 0.08, mid]
		_out.bag = [snappedf((cu + 0.1) * _m, 0.01), top + 0.03, mid - 0.6]
		_out.gun = "harbor_9"
		_out.till = {"most": _kit.till[0], "least": _kit.till[1], "hour": _kit.till[2]}
	# The far wall, and the one at the back.
	var things: Array = _kit.wall
	var far := _mix(things, _kit.more, _d)
	var fd := 0.0
	for p: String in far:
		fd = maxf(fd, _size(p).x if p == "booth" else _size(p).z)
	if cu + cs.z * 0.5 + AISLE + fd > right:                   # no room for both
		var thin: Array = far.filter(func(p: String) -> bool: return p != "booth" and cu + cs.z * 0.5 + AISLE + _size(p).z <= right)
		far = thin
		fd = 0.0
		for p: String in far:
			fd = maxf(fd, _size(p).z)
	_line(far, back + 0.05, -FRONT, right, "l")
	var bend := 0.0
	var first := lane + LEAF * 0.5 + 0.45
	var rear: Array = _mix(things, [], right - fd - first).filter(func(p: String) -> bool: return p != "booth")
	if back < -FRONT - long - AISLE - 0.9:
		for p: String in rear:
			bend = maxf(bend, _size(p).z)
		_line(rear, first, right - fd - 0.05, back, "f")
	_islands(cu + cs.z * 0.5 + AISLE, right - fd - AISLE, back + bend + AISLE)
	# Where customers stand: before the far wall, and in the gaps.
	var u := right - fd - 0.62
	var z := -FRONT - 0.7
	while z > back + bend + 0.6 and _out.browse.size() < 7:
		_out.browse.append({"at": [snappedf(u * _m, 0.01), z], "face": _face("r"), "way": [[snappedf(u * _m, 0.01), -0.9]]})
		z -= 2.3
	u = cu + cs.z * 0.5 + 0.55
	_out.browse.append({"at": [snappedf(u * _m, 0.01), mid], "face": _face("l"), "way": [[snappedf(u * _m, 0.01), -0.9]]})
	_lamps(left, right, 0.0, back, 3)
	_out.panel = [snappedf((lane + LEAF * 0.5 + 0.22) * _m, 0.01), 1.45, back + 0.03, 0.0]
	if store > 0.0:
		_across(back - WALL * 0.5, left, right, [[lane, LEAF, "staff_door"]])
		var stuff: Array = ["safe"] if _kit.has("till") else ["file_cabinet"]
		stuff.append_array(_mix(["cartons", "shelf_wall", "crates", "file_cabinet"], ["workbench", "washer"], _w))
		_line(stuff, left + (0.0 if _r.randf() < 0.5 else 1.2), right, -_d + WALL, "f")
		_lamps(left, right, back, -_d, 1)
	elif _kit.has("till"):             # under the counter
		_out.loot.append([snappedf(lane * _m, 0.01), 0.5, mid + 0.4, "safe"])
	if _out.boxes.size() > 0:
		_box("paint", Vector3(0.2, 0.28, 0.05), Vector3(lane + LEAF * 0.5 + 0.22, 1.45, back + 0.03), _kits.colors.white)


## Shelves, racks and tables between the aisles, long side to them.
func _islands(u0: float, u1: float, z1: float) -> void:
	var list: Array = _kit.rows
	if list.is_empty() or u1 - u0 < 0.3:
		return
	var u := u0
	var cols: Array = []
	var deep := 0.0
	while cols.size() < int(_kit.get("cols", 99)):
		var p := _pick(list)
		var s := _size(p)
		if u + s.z > u1:
			p = ""
			for q: String in list:
				if u + _size(q).z <= u1:
					p = q
			if p == "":
				break
			s = _size(p)
		cols.append([p, u, s])
		u += s.z + AISLE
		deep = s.z
	if cols.is_empty():
		return
	var spare := (u1 - (float(cols[-1][1]) + deep)) / cols.size()
	for k in cols.size():
		var p: String = cols[k][0]
		var s: Vector3 = cols[k][2]
		var at: float = float(cols[k][1]) + spare * (k + 0.5) + s.z * 0.5
		var seats := p in ["table_small", "desk"]
		var step := s.x + (1.7 if seats else (0.9 if p == "pool_table" else float(_kit.get("gap", 0.04))))
		var z := -FRONT - 0.35 - (0.5 if seats else 0.0)
		while z - s.x > z1:
			_put(p, at, z - s.x * 0.5, "r")
			if seats:
				var chair := "stool" if _out.kind == "bar" else "chair"
				if p == "table_small":
					_put(chair, at, z + 0.24, "b")
					_put(chair, at, z - s.x - 0.24, "f")
				else:
					_put(chair, at + s.z * 0.5 + 0.2, z - s.x * 0.5, "l")
			z -= step
		if k > 0:
			var gap := at - s.z * 0.5 - AISLE * 0.5 - spare * 0.5
			if -FRONT - 1.8 > z1 and _out.browse.size() < 10 and p != "desk" and cols[k - 1][0] != "desk":
				_out.browse.append({"at": [snappedf(gap * _m, 0.01), -FRONT - 1.4], "face": _face("r" if _r.randf() < 0.5 else "l"), "way": [[snappedf(gap * _m, 0.01), -0.9]]})


# ---------------------------------------------------------------------------------------------------------------- homes
func _home(door: float) -> void:
	var left := -_w * 0.5 + WALL
	var right := _w * 0.5 - WALL
	var a := clampf(_d * _r.randf_range(0.34, 0.42), 3.5, 5.2)
	if _d - a < 3.0:                                           # one room and a corner to cook
		a = _d
	_way = [[door, -1.0]]
	_living(left, right, -a + (WALL if a == _d else 0.0), door, a == _d)
	_box("paint", Vector3(0.2, 0.28, 0.05), Vector3(clampf(door + 0.85, left + 0.2, right - 0.2), 1.45, -0.06), _kits.colors.white)
	_out.panel = [snappedf(clampf(door + 0.85, left + 0.2, right - 0.2) * _m, 0.01), 1.45, -0.06, PI]
	if a == _d:
		return
	var back := -_d + WALL
	var room := right - left
	var hall := left + HALL * 0.5                              # its middle
	var two := room - HALL >= 5.0
	if two:
		hall = left + _r.randf_range(2.45, room - HALL - 2.45) + HALL * 0.5
	elif _r.randf() < 0.5:
		hall = right - HALL * 0.5
	_across(-a - WALL * 0.5, left, right, [[hall, HALL, ""]])
	_box("glow", Vector3(HALL - 0.5, 0.006, _d - a - 0.8), Vector3(hall, 0.008, (-a + back) * 0.5), _pal[3])
	var kinds: Array = ["bed", "bath", "kitchen", "bed"]
	if _r.randf() < 0.5:
		kinds = ["kitchen", "bed", "bed", "bath"]
	for side: float in [-1.0, 1.0]:
		var u := hall + side * HALL * 0.5
		var w := (u - left if side < 0.0 else right - u) - WALL
		if w < 2.2:
			continue
		var mine: Array = (kinds.slice(0, 2) if side < 0.0 else kinds.slice(2, 4)) if two else ["kitchen", "bath", "bed"]
		var z0 := -a - WALL
		var free := z0 - back
		if two and free < 5.6:
			mine = ["kitchen" if "kitchen" in mine else "bed"]
		elif not two and free < 7.6:
			mine = ["kitchen", "bed"] if free >= 5.6 else ["bed"]
		var need := {"kitchen": 2.75, "bath": 2.2, "bed": 3.0}
		var sum := 0.0
		for k: String in mine:
			sum += float(need[k])
		var more := (free - WALL * (mine.size() - 1) - sum) / mine.size()
		var gaps: Array = []
		var z := z0
		for i in mine.size():
			var k: String = mine[i]
			var z1 := z - float(need[k]) - more if i < mine.size() - 1 else back
			gaps.append([z - 0.72, LEAF if k != "kitchen" else 1.2, "room_door" if k != "kitchen" else ""])
			var u0 := u - WALL - w if side < 0.0 else u + WALL
			_way = [[door, -1.0], [hall, -a + 0.6], [hall, z - 0.72], [u + side * 0.8, z - 0.72]]
			call(&"_" + k, u0, u0 + w, z, z1, side)
			if i < mine.size() - 1:
				_across(z1 - WALL * 0.5, u0, u0 + w, [])
			z = z1 - WALL
		_along(u + side * WALL * 0.5, -a - WALL, back, gaps)
	if _out.lights.size() < 4:
		_lamps(hall - 0.6, hall + 0.6, -a, back, 1)


func _living(left: float, right: float, back: float, door: float, cooks: bool) -> void:
	# The sofa stands at the far wall from the door, whatever else there is along the others.
	var side := -1.0 if door > (left + right) * 0.5 else 1.0
	var wall := left if side < 0.0 else right
	var faces := "r" if side < 0.0 else "l"
	var z := back * 0.5 - 0.15
	_put("sofa", wall - side * 0.45, z, faces)
	if (right - left) > 4.6:
		_put("coffee_table", wall - side * 1.45, z, faces)
	_box("glow", Vector3(2.2, 0.006, 2.4), Vector3(wall - side * 1.5, 0.007, z), _pal[_r.randi_range(1, 3)])
	if -back > 4.4:
		_put(_pick(["plant", "lamp_floor"]), wall - side * 0.35, z + 1.3, faces)
	# The other side, clear of the door.
	var things: Array = [_pick(["tv", "tv", "stereo"]), _pick(["bookcase", "dresser", "bookcase_low", "fish_tank"]), "armchair", _pick(["plant", "lamp_floor", "stereo", "guitars"])]
	if cooks:
		things = ["kitchen", "fridge", "tv"]
	_line(things, back + 0.1, -FRONT, right if side < 0.0 else left, "l" if side < 0.0 else "r")
	if cooks:
		_line(["bed_single", "wardrobe"], left + 0.9 if side < 0.0 else left + 1.3, right - 1.3 if side < 0.0 else right - 0.9, back, "f")
	_lamps(left, right, 0.0, back, 1)


## A room off the hall: u0 < u1, z0 > z1, side = -1 when the hall is to its right. Its door is at its front end.
func _bed(u0: float, u1: float, z0: float, z1: float, side: float) -> void:
	var piece := "bed" if u1 - u0 > 2.5 else "bed_single"
	var b := _size(piece)
	var far := u0 if side < 0.0 else u1
	_put(piece, far - side * (b.x * 0.5 + 0.03), z1 + b.z * 0.5 + 0.02, "f")
	_put("nightstand", far - side * (b.x + 0.32), z1 + 0.24, "f")
	# Along the front wall, away from the door.
	var list: Array = [_pick(["dresser", "wardrobe"])]
	if u1 - u0 > 3.9:
		list.append(_pick(["bookcase_low", "chair", "stereo", "plant"]))
	var from := u0 + 0.03 if side < 0.0 else u0 + 1.0
	var to := u1 - 1.0 if side < 0.0 else u1 - 0.03
	if side > 0.0:
		var long := 0.0
		for p: String in list:
			long += _size(p).x + 0.06
		from = maxf(from, to - long)
	if z0 - z1 - b.z > 0.62 + 0.75:
		_line(list, from, to, z0, "b")
	if _r.randf() < 0.6:
		_lamps(u0, u1, z0, z1, 1)


func _bath(u0: float, u1: float, z0: float, z1: float, side: float) -> void:
	var far := u0 if side < 0.0 else u1
	_box("inner", Vector3(0.02, 1.35, z0 - z1), Vector3(far - side * 0.01, 0.675, (z0 + z1) * 0.5), [0.6, 0.63, 0.6], 3.0)
	_box("inner", Vector3(u1 - u0, 1.35, 0.02), Vector3((u0 + u1) * 0.5, 0.675, z1 + 0.01), [0.6, 0.63, 0.6], 3.0)
	_put("bath", far - side * 0.86, z1 + 0.4, "f")
	_put("toilet", far - side * 0.26, z0 - 0.36, "b")
	if u1 - u0 > 2.3:
		_put("basin", far - side * 0.85, z0 - 0.23, "b")


func _kitchen(u0: float, u1: float, z0: float, z1: float, side: float) -> void:
	var far := u0 if side < 0.0 else u1
	_line(["kitchen", "fridge"] if z0 - z1 >= 3.2 else ["kitchen"], z1 + 0.03, z0, far, "r" if side < 0.0 else "l")
	if z0 - z1 < 3.2 and u1 - u0 > 2.6:
		_put("fridge", far - side * 1.05, z1 + 0.37, "f")
	if u1 - u0 > 3.3 and z0 - z1 > 3.4:
		var at := far - side * (0.65 + 1.0 + 0.4)
		_put("table_small", at, z1 + 1.1, "f")
		_put("chair", at, z1 + 0.45, "f")
	_lamps(u0, u1, z0, z1, 1)
