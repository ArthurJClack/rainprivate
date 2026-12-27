extends RefCounted
## Cuts a floor up into rooms and furnishes them, for whatever src/interiors/plan.gd has besides the shop itself: upstairs, a
## basement, rooms behind the back room. No two need to look alike: there are five ways to cut it (`cut`), each with its own
## dice for where the walls and doors go, and what a room is for comes from data/interiors/kits.json `rooms`.
##
## Every wall gets a door as it is drawn, so everything is connected; then each room is walked through (`_open`) and
## loses furniture until one gets from door to door. Numbers are plan.gd's: u from side to side, z back from the front.

const Lights := preload("res://src/interiors/lights.gd")
const S := 0.2                     # m, the squares it is walked in
const SHOULDER := 0.31
const LEAF := 1.16
const WALL := 0.12
const HALL := 1.36                 # m wide
const LEAST := 3.3                 # m, no room is narrower
const SEAT := 0.85                 # m kept free to both sides of the middle of a door

var _p: RefCounted                 # the plan: its _box, _put, _across ... go into the floor being made
var _r: RandomNumberGenerator
var _kits: Dictionary
var cells: Array = []              # [{r: [u0, u1, z0, z1], doors: [[side, middle, wide], ...], name}, ...]
var seats: Array = []              # [u, z, faces] of the desks somebody works at
var games: Array = []              # [u, z] of the card tables, after `ways` also their four chairs like the desks above
var post: Array = []               # [x, z, face, way] of whoever minds the money in a room that is `watched`, after `ways`. In meters of the room, not u
var _units: Array = []             # what `_fill` put into the room: [0 it needs that / 1 in the middle / 2 the rest, piece, [[piece, u, z, faces], ...] with its chairs, seat, game]
var strict := false                # gaps have to be wider: see `refurnish`
var low := ""                      # that side has windows: nothing tall there


func _init(plan: RefCounted, kits: Dictionary) -> void:
	_p = plan
	_r = plan._r
	_kits = kits


# ------------------------------------------------------------------------------------------------------------- the walls
## r: [u0, u1, z0 (front), z1]. into: the side one comes in from, "z0" or "z1". Draws every wall but the outer ones, and
## returns the openings in that side for plan.gd `_across`. style: "row" = side by side, each with a door to where one comes
## from; "lobby" = the same behind a corridor of their own; "split" = one behind the other; "hall" = off a corridor; "open" = as
## few walls as possible, with wide ways through. only: the one door there is in that side, if it is there already.
func cut(r: Array, into: String, style: String, only: float = INF) -> Array:
	var wide := float(r[1]) - float(r[0])
	var deep := float(r[2]) - float(r[3])
	if style == "hall" and (wide < LEAST + HALL + WALL * 2.0 or deep < LEAST + 1.0):
		style = "split"
	if style == "lobby":
		if wide < LEAST * 2.0 + WALL or deep < LEAST + HALL + WALL:
			style = "split"
		else:
			var end := float(r[2]) - HALL if into == "z0" else float(r[3]) + HALL
			cells.append({"r": [r[0], r[1], r[2], end] if into == "z0" else [r[0], r[1], end, r[3]], "doors": [[into, only, LEAF]], "name": "corridor"})
			var lobby: Dictionary = cells[-1]
			var ways_ := cut([r[0], r[1], end - WALL, r[3]] if into == "z0" else [r[0], r[1], r[2], end + WALL], into, "row")
			_p._across(end + (-WALL if into == "z0" else WALL) * 0.5, r[0], r[1], ways_)
			for g: Array in ways_:
				(lobby.doors as Array).append(["z1" if into == "z0" else "z0", g[0], g[1]])
			return []
	if style == "row" and wide < LEAST * 2.0 + WALL:
		style = "split"
	var gaps: Array = []
	match style:
		"row":
			var n := clampi(roundi(wide / _r.randf_range(4.2, 6.4)), 2, mini(4, floori((wide + WALL) / (LEAST + WALL))))
			var from := float(r[0])
			for i in n:
				var left := n - i
				var to := float(r[1])
				if left > 1:
					var even := (float(r[1]) - from) / left
					to = from + clampf(even * _r.randf_range(0.72, 1.3), LEAST, float(r[1]) - from - (left - 1) * (LEAST + WALL))
				var at := _place(from, to, [])
				gaps.append([at, LEAF, "room_door"])
				if left > 1:
					_p._along(to + WALL * 0.5, r[2], r[3], [])
				var c := [from, to, r[2], r[3]]
				_split(c, [[into, at, LEAF]], 2 if _area(c) > 34.0 and _r.randf() < 0.75 else 1, false)
				from = to + WALL
		"split", "open":
			var arch := style == "open"
			var at := _place(r[0], r[1], []) if only == INF else only
			var big := minf(wide - 1.2, 3.4) if arch and only == INF else LEAF
			if arch and only == INF:
				at = clampf(at, float(r[0]) + big * 0.5 + 0.5, float(r[1]) - big * 0.5 - 0.5)
			gaps.append([at, big, "" if arch and only == INF else "room_door"])
			var doors: Array = [[into, at, big]]
			if wide > 11.0 and only == INF and _r.randf() < 0.6:      # a second way in, further over
				for k in 8:
					var also := _place(r[0], r[1], [])
					if absf(also - at) > big * 0.5 + 2.4:
						gaps.append([also, LEAF, "room_door"])
						doors.append([into, also, LEAF])
						break
			_split(r, doors, clampi(roundi(_area(r) / (34.0 if arch else 22.0)), 1, 3 if arch else 6), arch)
		"hall":
			# Down the middle, or along one side where there is no room for two rows.
			var c0 := float(r[0]) + (0.0 if _r.randf() < 0.5 else wide - HALL)
			if wide > LEAST * 2.0 + HALL + WALL * 2.0:
				c0 = float(r[0]) + LEAST + WALL + _r.randf() * (wide - LEAST * 2.0 - HALL - WALL * 2.0)
			if only != INF:
				c0 = clampf(only - HALL * 0.5, r[0], float(r[1]) - HALL)
				if c0 - float(r[0]) < 0.4:
					c0 = float(r[0])
				elif float(r[1]) - c0 - HALL < 0.4:
					c0 = float(r[1]) - HALL
			var c1 := c0 + HALL
			gaps.append([(c0 + c1) * 0.5, LEAF, "room_door" if _r.randf() < 0.5 else ""])
			cells.append({"r": [c0, c1, r[2], r[3]], "doors": [[into, (c0 + c1) * 0.5, LEAF]], "name": "corridor"})
			var hall: Dictionary = cells[-1]
			for side in 2:
				var a := float(r[0]) if side == 0 else c1 + WALL
				var b := c0 - WALL if side == 0 else float(r[1])
				if b - a < LEAST - 0.01:
					continue
				var n := clampi(roundi(deep / _r.randf_range(3.6, 5.4)), 1, maxi(floori((deep + WALL) / (LEAST + WALL)), 1))
				var from := float(r[2])
				var holes: Array = []
				for i in n:
					var left := n - i
					var to := float(r[3])
					if left > 1:
						to = from - clampf((from - float(r[3])) / left * _r.randf_range(0.75, 1.3), LEAST, from - float(r[3]) - (left - 1) * (LEAST + WALL))
					var at := _place(to, from, [])
					holes.append([at, LEAF, "room_door" if _r.randf() < 0.85 else ""])
					(hall.doors as Array).append(["u0" if side == 0 else "u1", at, LEAF])
					if left > 1:
						_p._across(to - WALL * 0.5, a, b, [])
					_split([a, b, from, to], [["u1" if side == 0 else "u0", at, LEAF]], 2 if (b - a) * (from - to) > 40.0 and _r.randf() < 0.6 else 1, false)
					from = to - WALL
				_p._along(c0 - WALL * 0.5 if side == 0 else c1 + WALL * 0.5, r[2], r[3], holes)
	gaps.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return gaps


static func _area(r: Array) -> float:
	return (float(r[1]) - float(r[0])) * (float(r[2]) - float(r[3]))


## Somewhere between a and b for a door, not in a corner, and not where a wall ends at one of `away`.
func _place(a: float, b: float, away: Array) -> float:
	var out := (a + b) * 0.5
	for k in 8:
		out = lerpf(a + 1.0, b - 1.0, _r.randf()) if b - a > 2.4 else (a + b) * 0.5
		if away.all(func(x: float) -> bool: return absf(x - out) > 1.1):
			break
	return snappedf(out, 0.01)


## Into n rooms, one wall at a time, each with a way through it. arch: wide openings instead of doors.
func _split(r: Array, doors: Array, n: int, arch: bool) -> void:
	var wide := float(r[1]) - float(r[0])
	var deep := float(r[2]) - float(r[3])
	if n > 1:
		var by_u := wide > deep if absf(wide - deep) > 1.5 else _r.randf() < 0.5
		for turn in 2:
			var a := float(r[0]) if by_u else float(r[3])
			var b := float(r[1]) if by_u else float(r[2])
			if b - a >= LEAST * 2.0 + WALL:
				for tries in 10:
					var at := snappedf(lerpf(a + LEAST + WALL * 0.5, b - LEAST - WALL * 0.5, _r.randf()), 0.01)
					# Not into the middle of a door that is there already.
					if doors.any(func(d: Array) -> bool: return String(d[0]).begins_with("z" if by_u else "u") and absf(float(d[1]) - at) < float(d[2]) * 0.5 + 0.5):
						continue
					_wall(r, doors, n, arch, by_u, at)
					return
			by_u = not by_u
	cells.append({"r": r, "doors": doors, "name": ""})


func _wall(r: Array, doors: Array, n: int, arch: bool, by_u: bool, at: float) -> void:
	var a := float(r[3]) if by_u else float(r[0])
	var b := float(r[2]) if by_u else float(r[1])
	var wide := minf(_r.randf_range(1.8, 3.6), b - a - 1.0) if arch else LEAF
	var way := _place(a, b, [])
	way = clampf(way, a + wide * 0.5 + 0.35, b - wide * 0.5 - 0.35)
	var gap: Array = [[way, wide, "" if arch or _r.randf() < 0.18 else "room_door"]]
	var one: Array
	var two: Array
	if by_u:
		_p._along(at, r[2], r[3], gap)
		one = [r[0], at - WALL * 0.5, r[2], r[3]]
		two = [at + WALL * 0.5, r[1], r[2], r[3]]
	else:
		_p._across(at, r[0], r[1], gap)
		one = [r[0], r[1], at - WALL * 0.5, r[3]]
		two = [r[0], r[1], r[2], at + WALL * 0.5]
	var share := clampi(roundi(n * _area(one) / (_area(one) + _area(two))), 1, n - 1)
	for k in 2:
		var part: Array = one if k == 0 else two
		var its: Array = [[("u1" if k == 0 else "u0") if by_u else ("z0" if k == 0 else "z1"), way, wide]]
		for d: Array in doors:
			if String(d[0]).begins_with("z"):
				if by_u and (float(d[1]) < at) != (k == 0) or not by_u and String(d[0]) != ("z1" if k == 0 else "z0"):
					continue
			elif not by_u and (float(d[1]) < at) != (k == 0) or by_u and String(d[0]) != ("u0" if k == 0 else "u1"):
				continue
			its.append(d)
		_split(part, its, share if k == 0 else n - share, arch)


# ----------------------------------------------------------------------------------------------------------- the furniture
## What each room is for: names in the order one would like to have them, the biggest rooms first where that matters.
func name_them(names: Array) -> void:
	var left := names.duplicate()
	var by_size := cells.duplicate()
	by_size.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _area(x.r) > _area(y.r))
	for c: Dictionary in by_size:
		if c.name != "":
			continue
		if left.is_empty():
			left = names.duplicate()
		var fits := left.filter(func(n: String) -> bool:
			var a: Array = (_kits.rooms[n] as Dictionary).get("area", [0.0, 999.0])
			return _area(c.r) >= float(a[0]) and _area(c.r) <= float(a[1]))
		if fits.is_empty():
			fits = names.filter(func(n: String) -> bool: return not _kits.rooms[n].has("area"))
		c.name = String(fits[_r.randi() % mini(fits.size(), 3)])
		left.erase(c.name)


func furnish() -> void:
	for c: Dictionary in cells:
		_lamps_in(c)
		if c.name == "corridor":
			continue
		var row: Dictionary = _low_enough(_kits.rooms[c.name])
		var had := _marks()
		_units.clear()
		_fill(c, row)
		if not _open(c, int(had.solids), int(had.loot)):      # one after the other then, without those that are in the way
			_back_to(had)
			var todo := _units.duplicate()
			todo.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
			for u: Array in todo:
				_try(c, had, u)
		_more(c, row, had)


## Puts that down if one still gets everywhere in the room. unit: see `_units`.
func _try(c: Dictionary, had: Dictionary, unit: Array) -> bool:
	var before := _marks()
	for x: Array in unit[2]:
		_p._put(x[0], x[1], x[2], x[3])
	if not (unit[3] as Array).is_empty():
		seats.append((unit[3] as Array).duplicate())
	if not (unit[4] as Array).is_empty():
		games.append((unit[4] as Array).duplicate())
	if _open(c, int(had.solids), int(had.loot)):
		return true
	_back_to(before)
	return false


## Bare walls get more of what belongs there, wherever there is room for it and to stand in front of it.
func _more(c: Dictionary, row: Dictionary, had: Dictionary) -> void:
	const STEP := 0.3
	var r: Array = c.r
	var left := 7                      # so many more at most
	var before := _marks()
	var added: Array = []
	var used := {}
	for x: Array in _units:
		for y: Array in x[2]:
			used[y[0]] = int(used.get(y[0], 0)) + 1
	var sides: Array = ["u0", "u1", "z0", "z1"]
	var from := _r.randi() % 4
	for k in 4:
		var s: String = sides[(from + k) % 4]
		var list: Array = (row.get("front", ["bookcase_low", "chairs_row"]) if s == low else (row.get("walls", []) + row.get("set", []))).duplicate()
		list = list.filter(func(p: String) -> bool: return not (s == low and _p._size(p).y > 1.25))
		var keep := _doors_at(c, s)
		var by_u := s[0] == "z"
		var a := float(r[0] if by_u else r[3]) + 0.08
		var b := float(r[1] if by_u else r[2]) - 0.08
		var at := a + _r.randf_range(0.0, 0.5)
		while at < b - 0.5 and left > 0:
			var best := ""
			var few := INF
			for p: String in list:     # the one there are the fewest of, that fits here
				var n := float(used.get(p, 0)) + _r.randf() * 0.9
				if n < few and at + _p._size(p).x <= b and int(used.get(p, 0)) < (1 if _p._pieces[p].get("one", false) else (4 if _p._size(p).x > 0.9 else 2)) and _room_for(p, s, at, r, keep, int(had.solids)):
					best = p
					few = n
			if best == "":
				at += STEP
				continue
			var size: Vector3 = _p._size(best)
			var mid := at + size.x * 0.5
			var off := size.z * 0.5 + 0.02
			var put: Array
			match s:
				"u0": put = [best, float(r[0]) + off, mid, "r"]
				"u1": put = [best, float(r[1]) - off, mid, "l"]
				"z0": put = [best, mid, float(r[2]) - off, "b"]
				_: put = [best, mid, float(r[3]) + off, "f"]
			_p._put(put[0], put[1], put[2], put[3])
			added.append([2, best, [put], [], []])
			used[best] = int(used.get(best, 0)) + 1
			left -= 1
			at += size.x + (_r.randf_range(0.06, 0.2) if _r.randf() < 0.6 else _r.randf_range(0.5, 1.3))
	if not added.is_empty() and not _open(c, int(had.solids), int(had.loot)):      # one of them is in the way
		_back_to(before)
		for u: Array in added:
			_try(c, had, u)
	# A rug, where there is room for one: under whatever stands in the middle.
	var rugs: Array = row.get("rugs", [])
	if not rugs.is_empty():
		var rug: String = rugs[_r.randi() % rugs.size()]
		var s: Vector3 = _p._size(rug)
		var wide := float(r[1]) - float(r[0])
		var deep := float(r[2]) - float(r[3])
		if maxf(wide, deep) > s.x + 1.2 and minf(wide, deep) > s.z + 0.8:
			_p._put(rug, (float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5, "f" if wide > deep else "r")


## Is that stretch of wall free, and half a step in front of it?
func _room_for(p: String, s: String, at: float, r: Array, keep: Array, from: int) -> bool:
	var size: Vector3 = _p._size(p)
	for k: Array in keep:
		if at < float(k[1]) and at + size.x > float(k[0]):
			return false
	var out := size.z + 0.55
	var u0 := at
	var u1 := at + size.x
	var z0 := at + size.x
	var z1 := at
	match s:
		"u0": u0 = r[0]; u1 = float(r[0]) + out
		"u1": u1 = r[1]; u0 = float(r[1]) - out
		"z0": z0 = r[2]; z1 = float(r[2]) - out
		_: z1 = r[3]; z0 = float(r[3]) + out
	var all: Array = _p._out.solids
	for k in range(from, all.size()):
		var a: Array = all[k][0]
		var c: Array = all[k][1]
		var u: float = float(c[0]) * _p._m
		if absf(u - (u0 + u1) * 0.5) < (float(a[0]) + u1 - u0) * 0.5 + 0.03 and absf(float(c[2]) - (z0 + z1) * 0.5) < (float(a[2]) + z0 - z1) * 0.5 + 0.03:
			return false
	return true


## A basement is low: without what doesn't fit under its ceiling.
func _low_enough(of: Dictionary) -> Dictionary:
	var row := of.duplicate()
	for k: String in ["set", "front", "walls", "middle"]:
		if row.has(k):
			row[k] = (row[k] as Array).filter(func(p: String) -> bool: return _p._size(p).y < _p._h)
	return row


## For src/interiors/decor.gd: [[x0, x1, front, back], what may hang there: the room itself and the kind of place it is like].
func zones(floor_: String) -> Array:
	var out: Array = []
	for c: Dictionary in cells:
		if c.name != "corridor":
			var x0: float = float(c.r[0]) * _p._m
			var x1: float = float(c.r[1]) * _p._m
			out.append([[minf(x0, x1), maxf(x0, x1), c.r[2], c.r[3]], [c.name, _kits.rooms[c.name].get("like", "offices")]])
	var way := "passage_low" if floor_ == "down" else "passage"
	out.append([[], [way, _kits.rooms[way].get("like", "offices")]])      # whatever is left
	return out


func _marks() -> Dictionary:
	var out := {"seats": seats.size(), "games": games.size(), "low": (_p._low as Array).size()}
	for k: String in ["boxes", "lamps", "solids", "loot", "browse", "beds", "shelves", "cases", "drums", "models"]:
		out[k] = (_p._out[k] as Array).size()
	return out


func _back_to(had: Dictionary) -> void:
	for k: String in had:
		(seats if k == "seats" else games if k == "games" else _p._low if k == "low" else _p._out[k] as Array).resize(int(had[k]))


func _lamps_in(c: Dictionary) -> void:
	var r: Array = c.r
	var had: Dictionary = _p._light
	var own := String((_kits.rooms.get(c.name, {}) as Dictionary).get("light", ""))
	if own != "":
		_p._light = Lights.named(own)
	_p._lamps(r[0], r[1], r[2], r[3], 2 if _area(r) > 45.0 and cells.size() < 5 else 1)
	_p._light = had


func _fill(c: Dictionary, row: Dictionary) -> void:
	var r: Array = c.r
	var mid: Array = _middle(row, r)
	var sides: Array = ["u0", "u1", "z0", "z1"]
	var lists := {}
	var room := {}
	for s: String in sides:
		lists[s] = []
		room[s] = (float(r[2]) - float(r[3]) if s[0] == "u" else float(r[1]) - float(r[0])) - 0.1
		for d: Array in c.doors:
			if d[0] == s:
				room[s] = float(room[s]) - maxf(float(d[2]) + 0.5, SEAT * 2.0)
	var set_: Array = row.get("set", [])
	var first := _r.randi() % 4
	for k in set_.size():
		var p: String = set_[k]
		var long: float = _p._size(p).x + 0.06
		var tall: bool = _p._size(p).y > 1.25
		for i in 4:
			var s: String = sides[(first + k + i) % 4]
			if float(room[s]) >= long and not (tall and s == low):
				lists[s].append(p)
				room[s] = float(room[s]) - long
				break
	var full := _r.randf_range(0.55, 1.0)
	for s: String in sides:
		var from: Array = row.get("front", ["bookcase_low", "chairs_row"]) if s == low else row.walls
		if not from.is_empty() and float(room[s]) > 0.7:
			lists[s].append_array(_p._mix(from, [], float(room[s]) * full - 1.0))
	# The two long sides first; the others between what stands there.
	var deep := {"u0": 0.0, "u1": 0.0}
	for s: String in ["u0", "u1"]:
		_side(c, s, lists[s], float(r[3]) + 0.06, float(r[2]) - 0.06)
		for p: String in lists[s]:
			deep[s] = maxf(float(deep[s]), _p._size(p).z)
	for s: String in ["z0", "z1"]:
		_side(c, s, lists[s], float(r[0]) + float(deep.u0) + 0.1, float(r[1]) - float(deep.u1) - 0.1)
	if mid.is_empty():
		return
	var dz := [0.0, 0.0]
	for k in 2:
		for p: String in lists[["z0", "z1"][k]]:
			dz[k] = maxf(float(dz[k]), _p._size(p).z)
	_stand(c, row, mid, [float(r[0]) + float(deep.u0), float(r[1]) - float(deep.u1), float(r[2]) - float(dz[0]), float(r[3]) + float(dz[1])])


func _side(c: Dictionary, s: String, list: Array, a: float, b: float) -> void:
	var r: Array = c.r
	var from: int = (_p._told as Array).size()
	_p._line(list, a, b, r[{"u0": 0, "u1": 1, "z0": 2, "z1": 3}[s]], {"u0": "r", "u1": "l", "z0": "b", "z1": "f"}[s], _doors_at(c, s))
	var set_: Array = _kits.rooms[c.name].get("set", [])
	for x: Array in (_p._told as Array).slice(from):
		_units.append([0 if set_.has(x[0]) else 2, x[0], [x], [], []])


## The stretches of that wall that have to stay free because of the doors: [[from, to], ...].
func _doors_at(c: Dictionary, s: String) -> Array:
	var r: Array = c.r
	var keep: Array = []
	for d: Array in c.doors:
		var half := maxf(float(d[2]) * 0.5 + 0.25, SEAT)
		if d[0] == s:
			keep.append([float(d[1]) - half, float(d[1]) + half])
		elif String(d[0])[0] != s[0]:  # round the corner: one has to get past the door that stands open
			var edge := float(r[{"u0": 0, "u1": 1, "z0": 2, "z1": 3}[s]])
			if absf(float(d[1]) - edge) < half + 0.45:
				match String(d[0]):
					"u0": keep.append([float(r[0]) - 1.0, float(r[0]) + 1.3])
					"u1": keep.append([float(r[1]) - 1.3, float(r[1]) + 1.0])
					"z0": keep.append([float(r[2]) - 1.3, float(r[2]) + 1.0])
					"z1": keep.append([float(r[3]) - 1.0, float(r[3]) + 1.3])
	keep.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return keep


## Pieces that may stand in the middle of a room that size.
func _middle(row: Dictionary, r: Array) -> Array:
	return (row.get("middle", []) as Array).filter(func(p: String) -> bool: return _p._size(p).z + 2.0 < float(r[1]) - float(r[0]) and _p._size(p).x + 2.0 < float(r[2]) - float(r[3]))


## As many of them as fit in [u0, u1, z0, z1], with a way round each.
func _stand(c: Dictionary, row: Dictionary, list: Array, r: Array) -> void:
	const PAST := 0.85
	var p := String(list[_r.randi() % list.size()])
	var s: Vector3 = _p._size(p)
	var round_: Array = _p.ROUND.get(p, [0.0, 0.0, 0.0])
	var across := s.z + float(round_[0]) + float(round_[1])
	var along := s.x + float(round_[2]) * 2.0
	var gap := float(row.get("gap", 0.9))
	var a := float(r[0]) + PAST
	var b := float(r[1]) - PAST
	var z0 := float(r[2]) - PAST
	var z1 := float(r[3]) + PAST
	for d: Array in c.doors:           # the leaf that stands open, and a way past it
		if d[0] == "z1":
			z1 = maxf(z1, float((c.r as Array)[3]) + 1.55)
		elif d[0] == "z0":
			z0 = minf(z0, float((c.r as Array)[2]) - 1.55)
		elif d[0] == "u0":
			a = maxf(a, float((c.r as Array)[0]) + 1.55)
		else:
			b = minf(b, float((c.r as Array)[1]) - 1.55)
	var cols := mini(floori((b - a + PAST) / (across + PAST)), int(row.get("cols", 4)))
	var rows := mini(floori((z0 - z1 + gap) / (along + gap)), int(row.get("most", 4)))
	if cols < 1 or rows < 1:
		return
	var left := (b - a) - (cols * (across + PAST) - PAST)
	var over := (z0 - z1) - (rows * (along + gap) - gap)
	var du := a + left * _r.randf_range(0.2, 0.8)
	var dz := z0 - over * _r.randf_range(0.2, 0.8)
	for i in cols:
		for j in rows:
			var u := du + i * (across + PAST) + float(round_[0]) + s.z * 0.5
			var z := dz - along * 0.5 - j * (along + gap)
			var from: int = (_p._told as Array).size()
			_p._put(p, u, z, "r")
			_p._seats(p, u, z)
			var unit: Array = [1, p, (_p._told as Array).slice(from), [], []]
			if p == "desk" and row.get("staffed", false) and seats.size() < 6:
				unit[3] = [u + s.z * 0.5 + 0.2, z, "l"]
				seats.append((unit[3] as Array).duplicate())
			elif p == "card_table":
				unit[4] = [u, z]
				games.append([u, z])
			_units.append(unit)


# --------------------------------------------------------------------------------------------------- is there a way through
## A map of r in squares: 1 = nobody fits there. Solids from number `from` on.
func _grid(r: Array, from: int, grow: float) -> Dictionary:
	var m: float = _p._m
	var x0 := minf(float(r[0]) * m, float(r[1]) * m)
	var nx := maxi(ceili((float(r[1]) - float(r[0])) / S), 1)
	var nz := maxi(ceili((float(r[2]) - float(r[3])) / S), 1)
	var g := PackedByteArray()
	g.resize(nx * nz)
	var all: Array = _p._out.solids
	for k in range(from, all.size()):
		var a: Array = all[k][0]
		var c: Array = all[k][1]
		if float(c[1]) + float(a[1]) * 0.5 < 0.3 or float(c[1]) - float(a[1]) * 0.5 > 1.8:
			continue
		var i0 := maxi(ceili((float(c[0]) - float(a[0]) * 0.5 - grow - x0) / S - 0.5), 0)
		var i1 := mini(floori((float(c[0]) + float(a[0]) * 0.5 + grow - x0) / S - 0.5), nx - 1)
		var j0 := maxi(ceili((float(r[2]) - float(c[2]) - float(a[2]) * 0.5 - grow) / S - 0.5), 0)
		var j1 := mini(floori((float(r[2]) - float(c[2]) + float(a[2]) * 0.5 + grow) / S - 0.5), nz - 1)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				g[j * nx + i] = 1
	return {"g": g, "nx": nx, "nz": nz, "x0": x0, "z0": float(r[2])}


## Steps from there to every square, -1 = no way.
static func _flood(m: Dictionary, x: float, z: float) -> PackedInt32Array:
	var g: PackedByteArray = m.g
	var nx: int = m.nx
	var nz: int = m.nz
	var out := PackedInt32Array()
	out.resize(nx * nz)
	out.fill(-1)
	var start := _square(m, x, z)
	if start < 0 or g[start] != 0:
		return out
	out[start] = 0
	var todo := PackedInt32Array([start])
	var k := 0
	while k < todo.size():
		var c := todo[k]
		k += 1
		var i := c % nx
		var n := out[c] + 1
		if i > 0 and g[c - 1] == 0 and out[c - 1] < 0:
			out[c - 1] = n
			todo.append(c - 1)
		if i < nx - 1 and g[c + 1] == 0 and out[c + 1] < 0:
			out[c + 1] = n
			todo.append(c + 1)
		if c >= nx and g[c - nx] == 0 and out[c - nx] < 0:
			out[c - nx] = n
			todo.append(c - nx)
		if c < nx * (nz - 1) and g[c + nx] == 0 and out[c + nx] < 0:
			out[c + nx] = n
			todo.append(c + nx)
	return out


static func _square(m: Dictionary, x: float, z: float) -> int:
	var i := floori((x - float(m.x0)) / S)
	var j := floori((float(m.z0) - z) / S)
	return j * int(m.nx) + i if i >= 0 and j >= 0 and i < int(m.nx) and j < int(m.nz) else -1


static func _spot(m: Dictionary, c: int) -> Vector2:
	return Vector2(float(m.x0) + (c % int(m.nx) + 0.5) * S, float(m.z0) - (c / int(m.nx) + 0.5) * S)


## The square with the fewest steps to it within `reach` m, -1 = none.
static func _nearest(m: Dictionary, far: PackedInt32Array, x: float, z: float, reach: float) -> int:
	var best := -1
	var least := INF
	var k := ceili(reach / S)
	for dj in range(-k, k + 1):
		for di in range(-k, k + 1):
			var c := _square(m, x + di * S, z + dj * S)
			if c >= 0 and far[c] >= 0:
				var d := _spot(m, c).distance_to(Vector2(x, z))
				if d <= reach and d < least:
					least = d
					best = c
	return best


## From door to door, to every desk, and to whatever can be taken in there (from number `loot` on).
func _open(c: Dictionary, from: int, loot: int) -> bool:
	var r: Array = c.r
	var m := _grid(r, from, SHOULDER + (S * 0.5 if strict else 0.0))
	var ends: Array = []
	for d: Array in c.doors:
		var at: Vector2
		match String(d[0]):
			"u0": at = Vector2(float(r[0]) + 0.45, d[1])
			"u1": at = Vector2(float(r[1]) - 0.45, d[1])
			"z0": at = Vector2(d[1], float(r[2]) - 0.45)
			_: at = Vector2(d[1], float(r[3]) + 0.45)
		ends.append(at)
	var far := _flood(m, (ends[0] as Vector2).x * _p._m, (ends[0] as Vector2).y)
	for e: Vector2 in ends:
		var q := _square(m, e.x * _p._m, e.y)
		if q < 0 or far[q] < 0:
			return false
	for s: Array in seats:
		if float(s[0]) > float(r[0]) and float(s[0]) < float(r[1]) and float(s[1]) < float(r[2]) and float(s[1]) > float(r[3]) and _nearest(m, far, float(s[0]) * _p._m, float(s[1]), 0.75) < 0:
			return false
	for l: Array in (_p._out.loot as Array).slice(loot):
		if _nearest(m, far, float(l[0]), float(l[2]), 0.9) < 0:
			return false
	return true


# ------------------------------------------------------------------------------------------------------- the ways through it
## How many rooms have no way to any of their doors.
func _lost(m: Dictionary, far: PackedInt32Array) -> int:
	var lost := 0
	for c: Dictionary in cells:
		var got := false
		for d: Array in c.doors:
			var at := Vector2(d[1], float((c.r as Array)[2]) - 0.45 if d[0] == "z0" else float((c.r as Array)[3]) + 0.45) if String(d[0])[0] == "z" else Vector2(float((c.r as Array)[0]) + 0.45 if d[0] == "u0" else float((c.r as Array)[1]) - 0.45, d[1])
			got = got or _nearest(m, far, at.x * _p._m, at.y, 0.3) >= 0
		lost += int(not got)
	return lost


## A room is walked through in squares of its own, the whole floor in others, so a gap one just fits through can be open in the first and shut in
## the second. Then the floor is furnished once more, from the state `had` marks, with half a square more in every gap. The few floors
## it happens to are the only ones that change.
func refurnish(r: Array, from: Vector2, had: Dictionary) -> void:
	var m := _grid(r, 0, SHOULDER)
	if _lost(m, _flood(m, from.x * _p._m, from.y)) == 0:
		return
	_back_to(had)
	strict = true
	furnish()


## Once the whole floor is there: r = all of it, from = where one comes in, both as u and z. Things nobody gets to are
## left out, and every desk gets its way: [[x, z], ...] in plan.gd's `seats_`. Returns how many rooms can't be reached.
func ways(r: Array, from: Vector2) -> int:
	var m := _grid(r, 0, SHOULDER)
	var far := _flood(m, from.x * _p._m, from.y)
	_p._out.loot = (_p._out.loot as Array).filter(func(l: Array) -> bool: return _nearest(m, far, l[0], l[2], 0.88) >= 0)
	var lost := _lost(m, far)
	for s: Array in seats.duplicate():
		var c := _nearest(m, far, float(s[0]) * _p._m, float(s[1]), 0.8)
		if c < 0:
			seats.erase(s)
			continue
		s.append(_path(m, far, c))
	for g: Array in games.duplicate():
		var chairs: Array = _p.chairs_of(g[0], g[1])
		for s: Array in chairs:
			var c := _nearest(m, far, float(s[0]) * _p._m, float(s[1]), 0.8)
			if c >= 0:
				s.append(_path(m, far, c))
		if chairs.all(func(s: Array) -> bool: return s.size() == 4):
			g.append(chairs)
		else:
			games.erase(g)
	post = _post(m, far)
	return lost


## Inside the door of the first room that is `watched`: a step or two from it, beside the way in, eyes on it. [] = there is no such room.
func _post(m: Dictionary, far: PackedInt32Array) -> Array:
	for c: Dictionary in cells:
		if not (_kits.rooms.get(c.name, {}) as Dictionary).get("watched", false) or (c.doors as Array).is_empty():
			continue
		var d: Array = c.doors[0]
		var r: Array = c.r
		var side := String(d[0])[0] == "u"
		var door := Vector2((float(r[0]) if d[0] == "u0" else float(r[1])) if side else float(d[1]), float(d[1]) if side else (float(r[2]) if d[0] == "z0" else float(r[3])))
		door.x *= _p._m
		var a := minf(float(r[0]) * _p._m, float(r[1]) * _p._m) + 0.3
		var b := maxf(float(r[0]) * _p._m, float(r[1]) * _p._m) - 0.3
		var best := -1
		var least := INF
		for q in far.size():
			var at := _spot(m, q)
			if far[q] < 0 or at.x < a or at.x > b or at.y > float(r[2]) - 0.3 or at.y < float(r[3]) + 0.3:
				continue
			var off := absf(at.y - door.y) if side else absf(at.x - door.x)
			var how := absf(at.distance_to(door) - 1.7) + (0.0 if off > 0.65 else 2.0)
			if how < least:
				least = how
				best = q
		if best >= 0:
			var at := _spot(m, best)
			return [at.x, at.y, atan2(at.x - door.x, at.y - door.y), _path(m, far, best)]
	return []


## Back from square c to where it began, turned round, with only the corners left.
func _path(m: Dictionary, far: PackedInt32Array, c: int) -> Array:
	var nx: int = m.nx
	var all: Array[Vector2] = [_spot(m, c)]
	while far[c] > 0:
		for q: int in [c - 1, c + 1, c - nx, c + nx]:
			if q >= 0 and q < far.size() and far[q] == far[c] - 1 and (absi(q - c) > 1 or q / nx == c / nx):
				c = q
				break
		all.append(_spot(m, c))
	all.reverse()
	var out: Array = [all[0]]
	var k := 0
	while k < all.size() - 1:
		var to := k + 1
		for j in range(mini(k + 60, all.size() - 1), k + 1, -1):
			if _straight(m, all[k], all[j]):
				to = j
				break
		k = to
		out.append(all[k])
	return out


static func _straight(m: Dictionary, a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / (S * 0.5))
	for i in n + 1:
		var p := a.lerp(b, float(i) / maxi(n, 1))
		var c := _square(m, p.x, p.y)
		if c < 0 or (m.g as PackedByteArray)[c] != 0:
			return false
	return true
