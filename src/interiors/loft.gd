extends RefCounted
## The top floor of a house, for src/interiors/plan.gd: under the roof as it really is (`loft` of a room, from src/bake/homes.gd), with ceilings
## that slope down to low walls, or a whole third floor where the house has three. One comes up into the landing beside the stairs;
## a room or two, sometimes three, lie past it. What they are for: `loft` in data/interiors/kits.json.
##
## Everything is measured from the edge of the roof inward: `high(d)` is how far the ceiling is over the floor d m in from there. Offsets
## u and z are plan.gd's.

const Suite := preload("res://src/interiors/suite.gd")
const Lights := preload("res://src/interiors/lights.gd")
const Walls := preload("res://src/interiors/walls.gd")
const WALL := 0.12
const IN := 0.24
const KNEE := 1.1                  # m, the low walls under the slopes
const HEAD := 1.95                 # m one needs over the stairs
const EDGE := 0.15                 # m between the outer face of the house and the rooms
const STEP := 0.3                  # m: walls that end at a slope are cut into pieces this long
const LEAF := 1.16
const HALL := 1.3
const LEAST := 2.6                 # m, no room is narrower

var _p: RefCounted
var of: Dictionary                 # {form, w, half, pitch, base, stack}: half the width and depth of the house, m its walls are high over the floor at the bottom
var lift := 0.0                    # m this floor lies up
var full := false                  # no slopes: a third floor
var cap := 2.6                     # m, the flat part of the ceiling
var raw := false                   # bare boards and rafters


func _init(p_loft: Dictionary, p_lift: float, p_plan: RefCounted = null) -> void:
	of = p_loft
	lift = p_lift
	_p = p_plan
	full = of.form == "full"
	cap = minf(cap, _ridge() - 0.02)


# ------------------------------------------------------------------------------------------------------------- its shape
## Between the roof one sees and the ceiling: rafters and boards, straight up.
func _thick() -> float:
	var steep := 1.75 if of.form == "barn" else float(of.pitch)
	return 0.2 * sqrt(1.0 + steep * steep) + 0.06


## m from the floor to the ceiling, d m in from the edge of a slope.
func high(d: float) -> float:
	if full:
		return cap
	var up := d * float(of.pitch)
	if of.form == "barn":
		var bend := float(of.w) * 0.34
		up = d * 1.75 if d < bend else bend * 1.75 + (d - bend) * float(of.pitch)
	return float(of.base) - lift + up - _thick()


## The other way round: where it is that high.
func inward(h: float) -> float:
	if full:
		return 0.0
	var a := 0.0
	var b := _span()
	if high(b) < h:
		return b
	for k in 24:
		var m := (a + b) * 0.5
		if high(m) < h:
			a = m
		else:
			b = m
	return b


## m from the edge to the ridge.
func _span() -> float:
	match String(of.form):
		"side": return of.half
		"hip": return minf(of.w, of.half)
	return of.w


func _ridge() -> float:
	return INF if full else high(_span())


func _by_u() -> bool:
	return of.form in ["front", "barn", "hip"]


func _by_z() -> bool:
	return of.form in ["side", "hip"]


## m in from the closest edge that has a slope.
func _in(u: float, z: float) -> float:
	var d := INF
	if _by_u():
		d = float(of.w) - absf(u)
	if _by_z():
		d = minf(d, minf(-z, float(of.half) * 2.0 + z))
	return d


func over(u: float, z: float) -> float:
	return cap if full else minf(cap, high(_in(u, z)))


## Does one get up there with a straight back, wherever the dice put the stairs? w, deep: of the rooms.
func fits(w: float, deep: float, climb: float) -> bool:
	if full:
		return true
	if cap < 2.15:
		return false
	var each := ceili(climb / 0.19 / 2.0)
	var out := w * 0.5 - WALL          # where the outer lane begins
	for a: float in [clampf(deep * 0.34, 3.5, minf(5.2, deep - 4.84)), clampf(deep * 0.42, 3.5, minf(5.2, deep - 4.84))]:
		var ze := -a - WALL - 1.3
		var zl := ze - (each - 1) * 0.26
		if over(out - 1.4, ze + 0.6) < HEAD or over(out - 1.4, ze) < HEAD or over(out - 2.9, ze + 0.6) < HEAD:
			return false
		if over(out - 1.4, zl) + climb * 0.5 < HEAD or over(out - 0.3, zl) + climb * 0.5 < HEAD or over(out - 0.3, zl - 0.7) + climb * 0.5 < HEAD or over(out - 0.3, ze) + climb < HEAD:
			return false
	return true


# ------------------------------------------------------------------------------------------------------------ building it
## name_: "up" or "up2", way: from the front door to the landing, as in plan.gd. low: the room it belongs to.
func build(name_: String, low: Dictionary, seed_: int, way: Array) -> void:
	var h: Dictionary = _p._halls
	var hole: Array = h.hole
	var w: float = _p._w
	var d: float = _p._d
	var kits: Dictionary = _p._kits
	raw = not full and _p._r.randf() < 0.45
	var plain := Walls.pick("over", seed_)
	_p._paper = [_p._pal[0], plain]
	_p._lid = Walls.above("home", seed_)
	_p._open_floor(full)
	if not full:                       # what plan.gd put up there reaches through the roof
		var n := 0
		for i in range(_p._out.boxes.size() - 1, -1, -1):
			var b: Array = _p._out.boxes[i]
			if float(b[2][1]) > 0.0:
				_p._out.boxes.remove_at(i)
				n += 1
		_p._out.solids = (_p._out.solids as Array).filter(func(s: Array) -> bool: return float(s[1][1]) <= 0.0)
		_p._out.faces = []
		_p._halls.windows = [0.0] if of.form in ["front", "barn"] else []
	_p._slant = self
	_p._out.kind = "loft"
	var knee := maxf(inward(KNEE), EDGE + 0.02)
	var left := -w * 0.5 + WALL
	var right := w * 0.5 - WALL
	var front := -IN - WALL
	var back := -d + WALL
	if not full:
		_ceiling(w * 0.5, d)
		_outer(w, d)
		if _by_u():
			left = maxf(left, -float(of.w) + knee)
			right = minf(right, float(of.w) - knee)
		if _by_z():
			front = minf(front, -knee)
			back = maxf(back, -float(of.half) * 2.0 + knee)
		_knees([left, right, front, back], hole, w, d)
	var well: float = h.well
	var hall: float = h.hall
	var side := -well                  # the rooms lie on the other side of the hall
	var suite := Suite.new(_p, kits)
	suite.low = "z0" if full else ""
	# Everything past the hall, one room or cut into several.
	var a := hall + side * HALL * 0.5
	var room: Array = [a + WALL, right, front, back] if side > 0.0 else [left, a - WALL, front, back]
	var wide := float(room[1]) - float(room[0])
	var walls := wide >= LEAST
	if walls:
		var at := clampf(float(hole[2]) + 0.6, back + 0.8, front - 0.8)
		if high(0.0) < 2.2 and _by_z():      # its door where one can stand
			at = clampf(at, -float(of.half) * 2.0 + inward(2.05) + 0.6, -inward(2.05) - 0.6)
		var n := clampi(roundi(wide * (front - back) / _p._r.randf_range(15.0, 30.0)), 1, 3)
		if _by_z():
			n = mini(n, 1 if wide < 6.8 else 2)
		_p._along(a + side * WALL * 0.5, front, back, [[at, LEAF, "room_door"]])
		_split(suite, room, ["u0" if side > 0.0 else "u1", at, LEAF], n)
	# In front of the stairs, over the living room: a room of its own where it is deep enough, or a corner of the landing.
	var in_: Array = [left, a if walls else right, front, -float(h.a)] if side > 0.0 else [a if walls else left, right, front, -float(h.a)]
	var deep := front - (-float(h.a))
	if deep >= LEAST and float(in_[1]) - float(in_[0]) >= LEAST and not _by_z():
		_p._across(-float(h.a) - WALL * 0.5, in_[0], in_[1], [[hall, LEAF, "room_door"]])
		suite.cells.append({"r": in_, "doors": [["z1", hall, LEAF]], "name": ""})
	elif deep > 1.5 and (not _by_z() or float(h.a) - inward(1.85) > 1.7):
		suite.cells.append({"r": in_, "doors": [["z1", hall, HALL]], "name": "nook"})
	_rails(hole, well, hall, back)
	_stack(hole, hall)
	for c: Dictionary in suite.cells:
		_window(c)
	_p._settle(suite, name_, low, kits.loft["raw" if raw else "done"], "home", seed_, lift, hole, way)
	_p._slant = null


## Rooms one behind the other along the hall, or side by side where the roof runs that way.
func _split(suite: RefCounted, r: Array, door: Array, n: int) -> void:
	if n < 2:
		suite.cells.append({"r": r, "doors": [door], "name": ""})
		return
	if _by_z() and not _by_u():        # the second one at the far end, under its gable
		var from_left: bool = door[0] == "u0"
		var mid := lerpf(r[0], r[1], _p._r.randf_range(0.44, 0.56))
		var at := -float(of.half)
		_p._along(mid, r[2], r[3], [[at, LEAF, "room_door"]])
		var a := [r[0], mid - WALL * 0.5, r[2], r[3]]
		var b := [mid + WALL * 0.5, r[1], r[2], r[3]]
		suite.cells.append({"r": a if from_left else b, "doors": [door, ["u1" if from_left else "u0", at, LEAF]], "name": ""})
		suite.cells.append({"r": b if from_left else a, "doors": [["u0" if from_left else "u1", at, LEAF]], "name": ""})
		return
	suite._split(r, [door], n, false)


## The ceiling: slopes from the outer walls up to a flat part.
func _ceiling(hw: float, d: float) -> void:
	var steps: Array[Vector2] = [Vector2(EDGE, high(EDGE))]
	if of.form == "barn" and high(float(of.w) * 0.34) < cap:
		steps.append(Vector2(float(of.w) * 0.34, high(float(of.w) * 0.34)))
	steps.append(Vector2(inward(cap), cap))
	var w: float = of.w
	var deep := float(of.half) * 2.0
	var u_ := _by_u()
	var z_ := _by_z()
	for k in steps.size() - 1:
		var a := steps[k]
		var b := steps[k + 1]
		for s: float in [-1.0, 1.0]:
			if u_:
				var z0 := [-a.x if z_ else 0.0, -b.x if z_ else 0.0]
				var z1 := [-deep + a.x if z_ else -d, -deep + b.x if z_ else -d]
				_sheet([Vector3(s * (w - a.x), a.y, z0[0]), Vector3(s * (w - b.x), b.y, z0[1]), Vector3(s * (w - b.x), b.y, z1[1]), Vector3(s * (w - a.x), a.y, z1[0])], Vector3.DOWN)
			if z_:
				var ua := w - a.x if u_ else hw
				var ub := w - b.x if u_ else hw
				var za := -a.x if s > 0.0 else -deep + a.x
				var zb := -b.x if s > 0.0 else -deep + b.x
				_sheet([Vector3(-ua, a.y, za), Vector3(ua, a.y, za), Vector3(ub, b.y, zb), Vector3(-ub, b.y, zb)], Vector3.DOWN)
	var c := steps[-1].x
	var lu := w - c if u_ else hw
	var l0 := -c if z_ else 0.0
	var l1 := -deep + c if z_ else -d
	if lu > 0.02 and l0 - l1 > 0.02:
		_sheet([Vector3(-lu, cap, l0), Vector3(lu, cap, l0), Vector3(lu, cap, l1), Vector3(-lu, cap, l1)], Vector3.DOWN)
	# What one's head runs into, in steps.
	var at := EDGE
	while high(at) < 2.05 and at < _span():
		var y := high(at + 0.12)
		for s: float in [-1.0, 1.0]:
			if u_:
				_p._out.solids.append([[0.25, 0.5, d], [snappedf(s * (w - at - 0.125), 0.001), y + 0.25, -d * 0.5]])
			if z_:
				_p._out.solids.append([[hw * 2.0, 0.5, 0.25], [0.0, y + 0.25, -at - 0.125 if s > 0.0 else -deep + at + 0.125]])
		at += 0.25
	if raw and not (u_ and z_):
		_rafters(steps, hw, d)


## Rafters every 0.8 m, with the ties between them where it goes flat.
func _rafters(steps: Array[Vector2], hw: float, d: float) -> void:
	var long := d if _by_u() else hw * 2.0
	var n := floori(long / 0.8)
	var brown: Array = [0.36, 0.25, 0.15]
	var tall := 0.13
	var spot := func(along: float, in_: float, y: float, s: float) -> Vector3:
		if _by_u():
			return Vector3(s * (float(of.w) - in_), y, along)
		return Vector3(along, y, -in_ if s > 0.0 else -float(of.half) * 2.0 + in_)
	for i in n:
		var mid := (-d + (i + 0.5) * long / n) if _by_u() else (-hw + (i + 0.5) * long / n)
		for s: float in [-1.0, 1.0]:
			for k in steps.size() - 1:
				var a := steps[k]
				var b := steps[k + 1]
				var p: Array = []
				for e: float in [-0.03, 0.03]:
					p.append([spot.call(mid + e, a.x, a.y, s), spot.call(mid + e, b.x, b.y, s)])
				var down := Vector3.DOWN * tall
				_sheet([p[0][0] + down, p[0][1] + down, p[1][1] + down, p[1][0] + down], Vector3.DOWN, brown)
				for e in 2:
					var out: Vector3 = (p[e][0] as Vector3) - (p[1 - e][0] as Vector3)
					_sheet([p[e][0], p[e][1], p[e][1] + down, p[e][0] + down], out, brown)
		var flat := (float(of.w if _by_u() else of.half) - steps[-1].x) * 2.0
		if flat > 0.1:
			var at := Vector3(0, cap - tall * 0.5, mid) if _by_u() else Vector3(mid, cap - tall * 0.5, -float(of.half))
			_p._box("planks", Vector3(flat, tall, 0.06) if _by_u() else Vector3(0.06, tall, flat), at, brown)


## The outer walls, up to the slopes.
func _outer(w: float, d: float) -> void:
	for k: float in [-1.0, 1.0]:
		wall(Vector3(WALL, cap, d), Vector3((w * 0.5 - 0.06) * k, cap * 0.5, -d * 0.5))
		wall(Vector3(w, cap, WALL), Vector3(0, cap * 0.5, -IN - WALL * 0.5 if k > 0.0 else -d + 0.06))


## The low walls r = [left, right, front, back], open where the stairs need the room behind them.
func _knees(r: Array, hole: Array, w: float, d: float) -> void:
	if _by_u():
		for s: float in [-1.0, 1.0]:
			var u: float = r[0] if s < 0.0 else r[1]
			if absf(u) > w * 0.5 - WALL - 0.02:
				continue
			var x := u + s * WALL * 0.5
			if float(hole[0]) < x and float(hole[1]) > x:
				_knee_z(x, r[2], hole[2])
				_knee_z(x, hole[3], r[3])
				for z: float in [float(hole[2]) + WALL * 0.5, float(hole[3]) - WALL * 0.5]:
					wall(Vector3(w * 0.5 - absf(u), KNEE + 0.9, WALL), Vector3(s * (w * 0.5 + absf(u)) * 0.5, (KNEE + 0.9) * 0.5, z))
			else:
				_knee_z(x, r[2], r[3])
	if _by_z():
		for s: float in [1.0, -1.0]:
			var z: float = r[2] if s > 0.0 else r[3]
			var y := z + s * WALL * 0.5
			if s > 0.0 and z > -IN - WALL - 0.02 or s < 0.0 and z < -d + WALL + 0.02:
				continue
			if float(hole[2]) > y and float(hole[3]) < y:
				_knee_u(y, r[0], hole[0])
				_knee_u(y, hole[1], r[1])
				for u: float in [float(hole[0]) - WALL * 0.5, float(hole[1]) + WALL * 0.5]:
					wall(Vector3(WALL, KNEE + 0.9, z + d), Vector3(u, (KNEE + 0.9) * 0.5, (z - d) * 0.5))
			else:
				_knee_u(y, r[0], r[1])


func _knee_z(u: float, z0: float, z1: float) -> void:
	if z0 - z1 > 0.03:
		wall(Vector3(WALL, KNEE + 0.1, z0 - z1), Vector3(u, (KNEE + 0.1) * 0.5, (z0 + z1) * 0.5))


func _knee_u(z: float, u0: float, u1: float) -> void:
	if u1 - u0 > 0.03:
		wall(Vector3(u1 - u0, KNEE + 0.1, WALL), Vector3((u0 + u1) * 0.5, (KNEE + 0.1) * 0.5, z))


## Around the hole, but for the lane one comes up on; and a wall where there is a room past the stairs downstairs.
func _rails(hole: Array, well: float, hall: float, back: float) -> void:
	var white: Array = [0.62, 0.6, 0.55]
	var u0: float = hole[0]
	var u1: float = hole[1]
	var far := u0 if well < 0.0 else u1
	var near := u1 if well < 0.0 else u0
	var lane := (u1 - u0) * 0.5
	var put := func(size: Vector3, at: Vector3) -> void:      # as far as the ceiling is higher than that
		var by_u := size.x > size.z
		var a := -maxf(size.x, size.z) * 0.5
		var b := -a
		var way := Vector3(1, 0, 0) if by_u else Vector3(0, 0, 1)
		while a < b and over(at.x + way.x * a, at.z + way.z * a) < size.y + 0.05:
			a += 0.05
		while a < b and over(at.x + way.x * b, at.z + way.z * b) < size.y + 0.05:
			b -= 0.05
		if b - a > 0.05:
			_p._box("paint", Vector3(b - a, size.y, size.z) if by_u else Vector3(size.x, size.y, b - a), at + way * (a + b) * 0.5, white, 0.0, true)
	put.call(Vector3(lane + 0.03, 0.95, 0.06), Vector3(far - well * lane * 0.5, 0.475, float(hole[2]) - 0.03))
	put.call(Vector3(0.06, 0.95, float(hole[2]) - float(hole[3])), Vector3(near - well * 0.03, 0.475, (float(hole[2]) + float(hole[3])) * 0.5))
	if float(hole[3]) > back + 0.05:
		put.call(Vector3(u1 - u0, 0.95, 0.06), Vector3((u0 + u1) * 0.5, 0.475, float(hole[3]) + 0.03))
	var edge := float(_p._w) * 0.5 - WALL
	if absf(far) < edge - 0.05:
		wall(Vector3(WALL, _p._h, float(hole[2]) + _p._d - WALL + 1.3), Vector3(far + well * WALL * 0.5, float(_p._h) * 0.5, (float(hole[2]) + 1.3 - _p._d + WALL) * 0.5))


## The chimney comes up through here: all the way from the floor, or boxed in where the stairs and doors are.
func _stack(hole: Array, hall: float) -> void:
	if full or not of.has("stack"):
		return
	var u: float = float(of.stack[0]) * _p._m
	var z: float = of.stack[1]
	var top := over(u, z)
	var brick: Array = of.stack[2]
	var free := absf(u - hall) > HALL * 0.5 + 0.6 and not (u > float(hole[0]) - 0.6 and u < float(hole[1]) + 0.6 and z < float(hole[2]) + 1.6)
	for x: Array in _p._out.doors:
		free = free and Vector2(float(x[1]) - u * _p._m, float(x[2]) - z).length() > 1.7
	for s: Array in _p._out.solids:    # nor in a wall
		if float(s[1][1]) > 0.0 and float(s[1][1]) - float(s[0][1]) * 0.5 < 0.2 and absf(float(s[1][0]) - u * _p._m) < float(s[0][0]) * 0.5 + 0.45 and absf(float(s[1][2]) - z) < float(s[0][2]) * 0.5 + 0.4:
			free = free and minf(float(s[0][0]), float(s[0][2])) > WALL + 0.01
	var low := 0.0 if free else maxf(top - 0.55, 2.05)      # above the heads
	if low > top - 0.08:
		return
	var high_ := top + 0.4
	var mid := (low + high_) * 0.5
	for s: float in [-1.0, 1.0]:
		var x := u + s * 0.4
		_sheet([Vector3(x, low, z - 0.32), Vector3(x, low, z + 0.32), Vector3(x, high_, z + 0.32), Vector3(x, high_, z - 0.32)], Vector3(s, 0, 0), [], [mid, high_ - low, 0.64, -0.32, 0.32], brick)
		var y := z + s * 0.32
		_sheet([Vector3(u - 0.4, low, y), Vector3(u + 0.4, low, y), Vector3(u + 0.4, high_, y), Vector3(u - 0.4, high_, y)], Vector3(0, 0, s), [], [mid, high_ - low, 0.8, -0.4, 0.4], brick)
	if free:
		_p._out.solids.append([[0.8, high_, 0.64], [snappedf(u * _p._m, 0.001), high_ * 0.5, z]])
	else:
		_sheet([Vector3(u - 0.4, low, z - 0.32), Vector3(u + 0.4, low, z - 0.32), Vector3(u + 0.4, low, z + 0.32), Vector3(u - 0.4, low, z + 0.32)], Vector3.DOWN, [0.3, 0.2, 0.12])


## A window in the gable, with its curtains. c: the cell it may belong to.
func _window(c: Dictionary) -> void:
	if full or of.form == "hip":
		return
	var r: Array = c.r
	var cloth: Array = _p._pal[2]
	if of.form == "side":
		var z := -float(of.half)
		if z > float(r[2]) - 0.7 or z < float(r[3]) + 0.7:
			return
		for s: float in [-1.0, 1.0]:
			var u := s * (float(_p._w) * 0.5 - WALL)
			if absf(float(r[0 if s < 0.0 else 1]) - u) < 0.05:
				_glass(func(size: Vector3, a: float, y: float, out: float) -> Array: return [Vector3(size.z, size.y, size.x), Vector3(u - s * out, y, z + a)], cloth)
	elif float(r[2]) > -IN - WALL - 0.05 and float(r[0]) < -0.6 and float(r[1]) > 0.6:
		_glass(func(size: Vector3, a: float, y: float, out: float) -> Array: return [size, Vector3(a, y, -IN - WALL - out)], cloth)


func _glass(put: Callable, cloth: Array) -> void:
	var y := minf(1.35, cap - 0.75)
	var add := func(mat: String, size: Vector3, a: float, up: float, out: float, c: Array, shine: float) -> void:
		var x: Array = put.call(size, a, up, out)
		_p._box(mat, x[0], x[1], c, shine)
	var here: Vector3 = put.call(Vector3.ONE, 0.0, y, 0.0)[1]
	_p._out.panes = _p._out.get("panes", []) + [[here.x * _p._m, here.y, here.z, 0.8]]
	add.call("paint", Vector3(0.96, 1.2, 0.05), 0.0, y, 0.025, [0.6, 0.58, 0.52], 0.0)
	add.call("glow", Vector3(0.8, 1.04, 0.02), 0.0, y, 0.052, [0.62, 0.66, 0.7], 0.35)
	add.call("paint", Vector3(0.8, 0.04, 0.03), 0.0, y, 0.06, [0.6, 0.58, 0.52], 0.0)
	add.call("paint", Vector3(0.04, 1.04, 0.03), 0.0, y, 0.06, [0.6, 0.58, 0.52], 0.0)
	add.call("paint", Vector3(1.5, 0.04, 0.04), 0.0, y + 0.68, 0.12, [0.2, 0.15, 0.1], 0.0)
	for s: float in [-1.0, 1.0]:
		for j in 2:
			add.call("paint", Vector3(0.17, 1.4, 0.04 + 0.03 * j), s * (0.62 - 0.17 * j), y - 0.03, 0.12 + 0.01 * j, cloth.map(func(x: float) -> float: return x * (0.9 + 0.1 * j)), 0.0)


# ------------------------------------------------------------------------------------------- what plan.gd asks while it is here
## A wall, cut off where the ceiling comes down to it. size, at: as in plan.gd `_wall`.
func wall(size: Vector3, at: Vector3) -> void:
	if size.x < 0.01 or size.y < 0.01 or size.z < 0.01:
		return
	if full:
		_p._box("inner", size, at, _p._paper[0], _p._paper[1], true)
		return
	var by_u := size.x > size.z
	var long := maxf(size.x, size.z)
	var thin := minf(size.x, size.z) * 0.5
	var y0 := at.y - size.y * 0.5
	var y1 := at.y + size.y * 0.5
	var n := maxi(ceili(long / STEP), 1)
	var spot := func(a: float, y: float, s: float) -> Vector3:
		return Vector3(at.x + a, y, at.z + s * thin) if by_u else Vector3(at.x + s * thin, y, at.z + a)
	var top := func(a: float) -> float:
		var q: Vector3 = spot.call(a, 0.0, 0.0)
		return minf(y1, over(q.x, q.z) + 0.07)
	var run := 0.0                     # a stretch high enough to hang something on
	for i in n:
		var a := -long * 0.5 + long * i / n
		var b := a + long / n
		var ha: float = top.call(a)
		var hb: float = top.call(b)
		var good := y0 < 0.05 and minf(ha, hb) > 2.1
		if good:
			run += b - a
		if run > 0.7 and (not good or i == n - 1):
			var mid: Vector3 = spot.call((b if good else a) - run * 0.5, 0.0, 0.0)
			(_p._out.faces as Array).append([[size.x, size.z], [mid.x * _p._m, mid.z], run])
		if not good:
			run = 0.0
		if maxf(ha, hb) <= y0 + 0.01:
			continue
		ha = maxf(ha, y0)
		hb = maxf(hb, y0)
		for s: float in [-1.0, 1.0]:
			_sheet([spot.call(a, y0, s), spot.call(b, y0, s), spot.call(b, hb, s), spot.call(a, ha, s)], Vector3(0, 0, s) if by_u else Vector3(s, 0, 0), [], [at.y, size.y, long, a, b])
			if y0 > 0.05 and s > 0.0:      # over a door
				_sheet([spot.call(a, y0, 1.0), spot.call(b, y0, 1.0), spot.call(b, y0, -1.0), spot.call(a, y0, -1.0)], Vector3.DOWN)
			if i == (0 if s < 0.0 else n - 1):
				var e := long * 0.5 * s
				var he := ha if s < 0.0 else hb
				_sheet([spot.call(e, y0, -1.0), spot.call(e, y0, 1.0), spot.call(e, he, 1.0), spot.call(e, he, -1.0)], (Vector3(s, 0, 0) if by_u else Vector3(0, 0, s)), [], [at.y, size.y, 0.12, -0.06, 0.06])
	var parts := maxi(ceili(long / 0.6), 1)
	for i in parts:
		var a := -long * 0.5 + long * (i + 0.5) / parts
		var tall := float(top.call(a)) - y0
		if tall > 0.03:
			var q: Vector3 = spot.call(a, y0 + tall * 0.5, 0.0)
			_p._out.solids.append([[long / parts, tall, thin * 2.0] if by_u else [thin * 2.0, tall, long / parts], [snappedf(q.x * _p._m, 0.001), q.y, q.z]])


## Is there room for something that big, or does it stick through the ceiling?
func room_for(size: Vector3, u: float, z: float) -> bool:
	for a: float in [-0.5, 0.5]:
		for b: float in [-0.5, 0.5]:
			if over(u + size.x * a, z + size.z * b) < size.y + 0.02:
				return false
	return true


## One lamp in the highest part of a room.
func lamp(u0: float, u1: float, z0: float, z1: float) -> void:
	var u := (u0 + u1) * 0.5
	var z := (z0 + z1) * 0.5
	if _by_u():
		u = clampf(0.0, u0 + 0.5, u1 - 0.5)
	if _by_z():
		z = clampf(-float(of.half), z1 + 0.5, z0 - 0.5)
	var row := Lights.named("bulb_far") if raw else Lights.dome()
	var y := over(u, z)
	if y < 1.9:
		return
	var m: float = _p._m
	_p._out.lights.append([snappedf(u * m, 0.01), snappedf(y * 0.75, 0.01), snappedf(z, 0.01)])
	_p._out.lamps.append((_p._out.boxes as Array).size())
	_p._box("glow", Vector3(row.size[0], 0.05, row.size[1]), Vector3(u, y - (0.13 if raw else 0.0), z), row.tone, 3.0)
	(_p._out.boxes[-1] as Array).append_array([int(row.look), 0.0])
	_p._out.tone = row.tone


## A flat piece with any four corners, seen from the side `out` points to. info: [middle and height of the wall, how long, from, to].
func _sheet(p: Array, out: Vector3, color: Array = [], info: Array = [], brick: Array = []) -> void:
	var m: float = _p._m
	var q: Array[Vector3] = []
	for v: Vector3 in p:
		q.append(Vector3(v.x * m, v.y, v.z))
	var to := Vector3(out.x * m, out.y, out.z)
	var uv: Array = []
	if info.is_empty():
		for v: Vector3 in q:
			uv.append([v.x, v.z])
	else:
		uv = [[info[3], q[0].y - float(info[0])], [info[4], q[1].y - float(info[0])], [info[4], q[2].y - float(info[0])], [info[3], q[3].y - float(info[0])]]
	if (q[2] - q[0]).cross(q[1] - q[0]).dot(to) < 0.0:
		q.reverse()
		uv.reverse()
	var c: Array = color
	var mat := "planks" if not color.is_empty() else "inner"
	var look := 0.0
	if not brick.is_empty():
		c = brick
		look = Walls.number("brick")
	elif c.is_empty():
		c = _p._paper[0] if not info.is_empty() else [0.7, 0.69, 0.65]
		look = _p._paper[1] if not info.is_empty() else (_p._lid if absf((q[2] - q[0]).cross(q[1] - q[0]).normalized().y) > 0.75 else Walls.number("paint"))      # no tiles on the steep part
		if raw:                        # boards all round
			mat = "planks"
			look = 0.0
			c = [0.5, 0.38, 0.25] if info.is_empty() else [0.56, 0.44, 0.3]
	var uv2 := [0.0, 0.0]
	if mat == "inner":
		var i := Walls.info(Vector3(float(info[2]), float(info[1]), 0.12), Vector3(0, float(info[0]), 0), look) if not info.is_empty() else Vector2(floorf(look), 0.005)
		uv2 = [i.x, i.y]
	_p._out.boxes.append(["sheet", [0.0, 0.0, 0.0], [0.0, 0.0, 0.0], c, 0.0])
	(_p._out.boxes[-1] as Array)[1] = [mat, q.map(func(v: Vector3) -> Array: return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]), uv, uv2]
