extends RefCounted
## Gas stations, charging lots, car washes and the impound lot, on lots that would be parking otherwise (`lots` in the map's
## json: use = gas, charge, wash or impound). Boxes for the cell, and in places.json `service` where everything in them is:
## {kind, id, brand, x0, x1, z0, z1, y, ...}; a spot is {x, y, z, yaw}.
##   gas       pumps: where one stands at a hose, desk: where one pays inside, lamps: [x, y, z] under the roof
##   charge    posts: a charger each, and `car`: how one stands at it
##   wash      bay: the middle of the tunnel, desk
##   impound   desk, gate, cars: how they stand in there, out: in front of the gate

const Signs := preload("res://src/bake/sign_kit.gd")
const USES := ["gas", "charge", "wash", "impound"]
const STEEL := Color(0.30, 0.31, 0.31)
const DARK := Color(0.045, 0.05, 0.05)
const PALE := Color(0.52, 0.52, 0.49)
const LAMP := Color(0.95, 0.93, 0.82)
const YELLOW := Color(0.62, 0.40, 0.03)
const GRADES := [["REG", "4.19"], ["PLUS", "4.49"], ["DSL", "4.89"]]

var b: Object                      # src/bake/buildings.gd
var front := Vector3.ZERO          # the middle of the lot's street side, in the cell
var n := Vector3.ZERO              # to the street
var right := Vector3.ZERO
var turn := Basis()
var w := 0.0                       # half its width
var deep := 0.0
var color := Color.WHITE
var out: Dictionary = {}


static func make(p_b: Object, p: Dictionary, p_front: Vector3, p_n: Vector3) -> void:
	var s := new()
	s.b = p_b
	s.front = p_front
	s.n = p_n
	s.right = Vector3.UP.cross(p_n)
	s.turn = Basis(s.right, Vector3.UP, p_n)
	s.w = (float(p.z1) - float(p.z0)) * 0.5
	s.deep = float(p.x1) - float(p.x0)
	var brand: Dictionary = p_b._brands.get(p.brand, {"text": String(p.use).to_upper(), "color": "ffffff"})
	s.color = p_b._lin(String(brand.color))
	s.out = {"kind": p.use, "id": p.id, "brand": brand.text, "x0": p.x0, "x1": p.x1, "z0": p.z0, "z1": p.z1, "y": p.y}
	s.call("_" + String(p.use), p)
	p_b.src.places.get_or_add("service", []).append(s.out)


## u to the right as seen from the lot, d away from the street, h over the ground there.
func _at(u: float, d: float, h: float = 0.0) -> Vector3:
	var q := front - n * d + right * u
	q.y = b._ground(q.x + b._o.x, q.z + b._o.z) + h
	return q


## A place to stand, in the world. to: which way it looks, in the lot (x right, z to the street).
func _spot(u: float, d: float, to: Vector3) -> Dictionary:
	var q := _at(u, d) + (b._o as Vector3)
	var f := turn * to
	return {"x": snappedf(q.x, 0.001), "y": snappedf(q.y, 0.001), "z": snappedf(q.z, 0.001), "yaw": snappedf(atan2(-f.x, -f.z), 0.0001)}


func _block(size: Vector3, u: float, d: float, h: float, c: Color, far: bool = false) -> void:
	b._paint(size, Transform3D(turn, _at(u, d, h)), c, b.C.BUILDINGS if far else b.C.PROPS)


func _shine(size: Vector3, u: float, d: float, h: float, c: Color, power: float) -> void:
	b._glow(size, Transform3D(turn, _at(u, d, h)), c, power, b.C.BUILDINGS)


## The letters of the shop signs, standing at `at` in the cell and read from where `to` points.
func _write(at: Vector3, to: Vector3, text: String, size: float, c: Color, power: float) -> void:
	Signs.load_all()
	var s := Signs.new(b._m, to)
	s.fill(Signs.letters(text, size, Signs.SMALL), at, c, power, b.C.BUILDINGS)


## Its name on two legs at the corner, readable from both ways along the street, and lines of small print: [left, right] or
## one word.
func _pole(text: String, more: Array) -> void:
	var u := -w + 1.3                  # not by the other edge: the P of a lot next door would stand in front of the prices
	var wide := maxf(b._text_width(text, 0.62) + 0.5, 2.6)
	var d := 0.1 + wide * 0.5
	for e: float in [-1.0, 1.0]:
		_block(Vector3(0.14, 6.6, 0.2), u, d + e * (wide * 0.5 - 0.35), 3.3, STEEL, true)
	var mid := _at(u, d, 6.4)
	var low := more.size() * 0.62 + 0.16
	var under := mid + Vector3.DOWN * (0.64 + low * 0.5)
	b._paint(Vector3(0.30, 1.28, wide + 0.08), Transform3D(turn, mid), PALE, b.C.BUILDINGS)
	b._paint(Vector3(0.26, low, wide), Transform3D(turn, under), DARK, b.C.BUILDINGS)
	for e: float in [-1.0, 1.0]:
		var to := right * e
		b._glow(Vector3(0.02, 1.12, wide - 0.08), Transform3D(turn, mid + to * 0.15), color * 0.42, 1.0, b.C.BUILDINGS)
		_write(mid + to * 0.17, to, text, 0.62, Color(1, 1, 1), 2.2)
		var along := Vector3.UP.cross(to)
		for k in more.size():
			var at := mid + to * 0.14 + Vector3.DOWN * (0.64 + 0.39 + k * 0.62)
			if more[k] is Array:
				_write(at - along * (wide * 0.5 - 0.62), to, more[k][0], 0.32, Color(0.9, 0.9, 0.86), 1.4)
				_write(at + along * (wide * 0.5 - 0.72), to, more[k][1], 0.46, Color(1.0, 0.72, 0.25), 2.6)
			else:
				_write(at, to, more[k], 0.42, Color(1.0, 0.82, 0.4), 2.4)


## A little house with a window somebody sits behind. open: the side of the window, in the lot.
func _booth(u: float, d: float, size: Vector3, open: Vector3) -> Dictionary:
	var side := Vector3.UP.cross(open)
	_block(Vector3(size.x, size.y, size.z), u, d, size.y * 0.5, PALE * 0.8, true)
	_block(Vector3(size.x + 0.08, 0.5, size.z + 0.08), u, d, 0.1, STEEL * 0.6, true)
	_block(Vector3(size.x + 0.5, 0.36, size.z + 0.5), u, d, size.y + 0.1, PALE, true)
	b._glow(Vector3(size.x + 0.54, 0.16, size.z + 0.54), Transform3D(turn, _at(u, d, size.y + 0.12)), color * 0.45, 0.9, b.C.BUILDINGS)
	_block(Vector3(0.95, 0.5, 0.75), u + 0.5, d + 0.3, size.y + 0.5, STEEL * 1.5, true)
	var out_ := absf(open.x) * size.x * 0.5 + absf(open.z) * size.z * 0.5
	var wide := (absf(side.x) * size.x + absf(side.z) * size.z) * 0.7
	var to := turn * open
	var along := turn * side
	var at := Vector2(u, d) + Vector2(open.x, -open.z) * (out_ + 0.02)
	var wall := _at(at.x, at.y)
	b._pane(side.abs() * wide + Vector3.UP * 1.05 + open.abs() * 0.04, Transform3D(turn, wall + Vector3.UP * 1.6), true, "shop_grocer", 0, Vector2(3.0, 2.7), Vector2(0.0, 1.6))
	for e: float in [-1.0, 0.0, 1.0]:
		b._paint(side.abs() * 0.07 + Vector3.UP * 1.13 + open.abs() * 0.1, Transform3D(turn, wall + Vector3.UP * 1.6 + along * e * wide * 0.5), DARK)
	b._paint(side.abs() * (wide + 0.07) + Vector3.UP * 0.07 + open.abs() * 0.1, Transform3D(turn, wall + Vector3.UP * 2.14), DARK)
	_write(wall + to * 0.03 + Vector3.UP * (size.y - 0.38), to, "PAY HERE", 0.2, color * 0.35, 0.5)
	b._wash(Transform3D(Basis(Vector3.UP.cross(to), Vector3.UP, to), wall + to * 0.02), size.y - 0.1, 1.9, Color(1.0, 0.82, 0.58))
	# The way in for who works there, on the side.
	var half := absf(side.x) * size.x * 0.5 + absf(side.z) * size.z * 0.5
	var door := _at(u, d) + along * (half + 0.02)
	b._paint(open.abs() * 0.98 + Vector3.UP * 2.1 + side.abs() * 0.05, Transform3D(turn, door + Vector3.UP * 1.05), DARK * 1.5)
	b._paint(open.abs() * 0.86 + Vector3.UP * 2.0 + side.abs() * 0.07, Transform3D(turn, door + Vector3.UP * 1.0), color * 0.22 + PALE * 0.12)
	b._paint(open.abs() * 0.04 + Vector3.UP * 0.16 + side.abs() * 0.14, Transform3D(turn, door + Vector3.UP * 1.0 + to * 0.33), STEEL * 2.0)
	at += Vector2(open.x, -open.z) * 0.16
	_block(side.abs() * (wide + 0.2) + Vector3.UP * 0.06 + open.abs() * 0.4, at.x, at.y, 1.02, STEEL)
	at += Vector2(open.x, -open.z) * 0.6
	return _spot(at.x, at.y, -open)


func _gas(_p: Dictionary) -> void:
	var half := minf(w - 3.2, 9.5)
	var pumps: Array = []
	var lamps: Array = []              # [x, y, z] in the world, for whoever walks under them
	var mid := 12.5
	var top := front - n * mid
	top.y = maxf(_at(0, mid - 5.0).y, _at(0, mid + 5.0).y) + 4.9
	b._paint(Vector3(half * 2.0, 0.7, 11.0), Transform3D(turn, top), PALE, b.C.BUILDINGS)
	b._glow(Vector3(half * 2.0 + 0.06, 0.4, 11.06), Transform3D(turn, top + Vector3.UP * 0.1), color * 0.42, 0.9, b.C.BUILDINGS)
	b._glow(Vector3(half * 2.0 + 0.08, 0.05, 11.08), Transform3D(turn, top + Vector3.DOWN * 0.22), LAMP, 2.4, b.C.BUILDINGS)
	b._glow(Vector3(half * 2.0 - 0.3, 0.02, 10.7), Transform3D(turn, top + Vector3.DOWN * 0.355), PALE, 0.3, b.C.BUILDINGS)
	_write(top + n * 5.55 + Vector3.UP * 0.1, n, String(out.brand), 0.36, Color(1, 1, 1), 2.2)
	for e: float in [-1.0, 1.0]:
		_write(top + right * e * (half + 0.05) + Vector3.UP * 0.1, right * e, String(out.brand), 0.36, Color(1, 1, 1), 2.2)
	for k: float in [-1.0, 0.0, 1.0]:
		for j: float in [-1.0, 1.0]:
			b._glow(Vector3(1.1, 0.05, 1.1), Transform3D(turn, top + right * k * half * 0.72 + n * j * 2.8 + Vector3.DOWN * 0.37), LAMP, 5.0, b.C.BUILDINGS)
			var lamp: Vector3 = (top + right * k * half * 0.72 + n * j * 2.8 + Vector3.DOWN * 0.45 + (b._o as Vector3)).snappedf(0.01)
			lamps.append([lamp.x, lamp.y, lamp.z])
			b._pool(_at(k * half * 0.72, mid - j * 2.8) + (b._o as Vector3), 0.0, [0.0, 6.5, Color(0.78, 0.80, 0.72)])
	for k: float in [-1.0, 1.0]:
		var u := k * half * 0.5
		for j: float in [-1.0, 1.0]:
			var post := _at(u, mid + j * 4.6)
			var h := top.y - post.y
			b._paint(Vector3(0.3, h, 0.3), Transform3D(turn, post + Vector3.UP * h * 0.5), STEEL * 1.2, b.C.BUILDINGS)
			b._paint(Vector3(0.38, 1.1, 0.38), Transform3D(turn, post + Vector3.UP * 0.55), color * 0.3, b.C.BUILDINGS)
			var d := mid + j * 2.6
			_island(u, d)
			for e: float in [-1.0, 1.0]:
				pumps.append(_spot(u + e * 0.95, d, Vector3(-e, 0, 0)))
				_side(u, d, e, pumps.size())
			b._glow(Vector3(0.1, 0.02, 5.0), Transform3D(turn, _at(u - 3.3, d, 0.02)), YELLOW, 0.0, b.C.PROPS)
			b._glow(Vector3(0.1, 0.02, 5.0), Transform3D(turn, _at(u + 3.3, d, 0.02)), YELLOW, 0.0, b.C.PROPS)
	out.pumps = pumps
	out.lamps = lamps
	out.desk = _booth(-w + 3.6, 21.6, Vector3(4.6, 2.7, 3.0), Vector3(0, 0, 1))
	# Ice, and gas in bottles.
	var ice := -w + 3.6 + 2.3 + 0.95
	_block(Vector3(1.3, 1.6, 0.8), ice, 21.0, 0.85, Color(0.55, 0.57, 0.58))
	_block(Vector3(0.6, 0.95, 0.03), ice - 0.31, 20.59, 1.0, Color(0.24, 0.32, 0.38))
	_block(Vector3(0.6, 0.95, 0.03), ice + 0.31, 20.59, 1.0, Color(0.24, 0.32, 0.38))
	_write(_at(ice, 20.57, 1.02), n, "ICE", 0.34, Color(0.75, 0.9, 1.0), 0.6)
	_block(Vector3(1.2, 0.08, 0.7), ice + 1.6, 21.0, 0.08, STEEL)
	_block(Vector3(1.2, 0.05, 0.7), ice + 1.6, 21.0, 1.55, STEEL)
	for x in 5:
		_block(Vector3(0.03, 1.5, 0.03), ice + 1.02 + x * 0.29, 20.66, 0.8, STEEL)
	for x in 3:
		for y in 2:
			_block(Vector3(0.28, 0.42, 0.28), ice + 1.24 + x * 0.36, 21.0, 0.36 + y * 0.72, Color(0.60, 0.61, 0.58))
			_block(Vector3(0.12, 0.1, 0.12), ice + 1.24 + x * 0.36, 21.0, 0.62 + y * 0.72, STEEL)
	_pole(String(out.brand), GRADES)
	for k in 2:                        # somewhere to leave a car that isn't at a pump
		b.src.places.parking.append(_spot(w - 3.0 - k * 3.1, 22.5, Vector3(0, 0, 1)))
	_back(_p)


## What a pump stands on, with a hoop at each end that takes the bumpers, a bin and a bucket for the windshield.
func _island(u: float, d: float) -> void:
	_block(Vector3(1.0, 0.34, 2.9), u, d, 0.0, Color(0.5, 0.5, 0.47))
	for j: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			_block(Vector3(0.09, 0.85, 0.09), u + e * 0.36, d + j * 1.3, 0.55, YELLOW)
		_block(Vector3(0.81, 0.09, 0.09), u, d + j * 1.3, 0.98, YELLOW)
	_block(Vector3(0.36, 0.78, 0.36), u, d + 0.95, 0.56, DARK * 1.6)
	_block(Vector3(0.40, 0.08, 0.40), u, d + 0.95, 0.98, color * 0.3)
	_block(Vector3(0.24, 0.3, 0.24), u, d - 0.85, 0.32, Color(0.04, 0.10, 0.28))
	_block(Vector3(0.03, 0.55, 0.03), u + 0.05, d - 0.85, 0.6, STEEL * 1.5)
	_block(Vector3(0.52, 0.14, 0.96), u, d, 0.2, DARK)
	_block(Vector3(0.44, 1.0, 0.9), u, d, 0.72, PALE * 0.95)
	_block(Vector3(0.5, 0.62, 0.96), u, d, 1.5, color * 0.22 + DARK * 0.5)
	_shine(Vector3(0.54, 0.24, 1.0), u, d, 1.94, color * 0.45, 1.4)


## One side of it: what one owes, three grades, a card slot, the nozzle in its holster and its hose.
func _side(u: float, d: float, e: float, number: int) -> void:
	var to := right * e
	_block(Vector3(0.02, 0.36, 0.64), u + e * 0.25, d, 1.36, DARK * 0.6)
	_shine(Vector3(0.02, 0.24, 0.5), u + e * 0.265, d, 1.36, Color(0.12, 0.2, 0.15), 3.0)
	_write(_at(u, d, 1.94) + to * 0.285, to, str(number), 0.19, Color(1, 1, 1), 1.8)
	for g in 3:
		_shine(Vector3(0.02, 0.08, 0.11), u + e * 0.225, d - 0.08 + g * 0.15, 1.08, [Color(0.75, 0.75, 0.7), Color(0.75, 0.45, 0.05), Color(0.05, 0.4, 0.14)][g], 1.4)
	_block(Vector3(0.05, 0.2, 0.14), u + e * 0.225, d + 0.12, 0.84, DARK * 1.4)
	_shine(Vector3(0.02, 0.02, 0.09), u + e * 0.255, d + 0.12, 0.88, Color(0.2, 0.7, 0.3), 2.0)
	_block(Vector3(0.05, 0.4, 0.18), u + e * 0.225, d - 0.32, 0.98, DARK)
	_block(Vector3(0.09, 0.24, 0.07), u + e * 0.28, d - 0.32, 1.0, DARK * 2.0 if number % 2 == 0 else Color(0.03, 0.12, 0.05))
	_block(Vector3(0.05, 0.05, 0.16), u + e * 0.29, d - 0.27, 1.1, STEEL)
	var was := Vector2(-0.42, 1.62)    # d and h of the hose, out of the head and up into the nozzle
	for q: Vector2 in [Vector2(-0.47, 1.1), Vector2(-0.48, 0.6), Vector2(-0.42, 0.42), Vector2(-0.34, 0.5), Vector2(-0.32, 0.9)]:
		var line := q - was
		var m := (q + was) * 0.5
		b._paint(Vector3(0.035, line.length() + 0.02, 0.035), Transform3D(turn * Basis(Vector3.RIGHT, atan2(-line.x, line.y)), _at(u + e * 0.285, d + m.x, m.y)), DARK, b.C.PROPS)
		was = q


## The front of a charger, toward e: a screen, how fast it is, a card slot, a plug in its holster and the cable that hangs from it.
func _charger(u: float, d: float, e: float) -> void:
	var to := right * e
	_block(Vector3(0.62, 0.1, 0.9), u, d, 0.05, Color(0.4, 0.4, 0.38))
	_block(Vector3(0.02, 1.5, 0.5), u + e * 0.185, d, 0.98, DARK * 1.3)
	_block(Vector3(0.02, 0.44, 0.42), u + e * 0.196, d, 1.44, DARK * 0.6)
	_shine(Vector3(0.02, 0.38, 0.36), u + e * 0.2, d, 1.44, color * 0.12, 1.6)
	_write(_at(u, d, 1.5) + to * 0.214, to, "150", 0.13, Color(0.85, 1.0, 0.9), 2.0)
	_write(_at(u, d, 1.34) + to * 0.214, to, "KW", 0.07, Color(0.85, 1.0, 0.9), 1.4)
	_block(Vector3(0.02, 0.09, 0.14), u + e * 0.198, d + 0.13, 1.08, PALE * 0.5)
	_shine(Vector3(0.02, 0.015, 0.1), u + e * 0.204, d + 0.13, 1.08, Color(0.2, 0.9, 0.4), 2.0)
	_block(Vector3(0.08, 0.26, 0.13), u + e * 0.22, d - 0.13, 1.02, DARK * 0.7)
	_block(Vector3(0.1, 0.2, 0.08), u + e * 0.27, d - 0.13, 1.04, DARK * 2.0)
	_block(Vector3(0.05, 0.05, 0.1), u + e * 0.31, d - 0.13, 1.1, color * 0.4)
	var was := Vector2(-0.13, 0.94)    # d and h of the cable, out of the plug and back in near the ground
	for q: Vector2 in [Vector2(-0.17, 0.5), Vector2(-0.1, 0.24), Vector2(0.03, 0.18), Vector2(0.14, 0.28), Vector2(0.17, 0.5)]:
		var line := q - was
		var m := (q + was) * 0.5
		b._paint(Vector3(0.045, line.length() + 0.03, 0.045), Transform3D(turn * Basis(Vector3.RIGHT, atan2(-line.x, line.y)), _at(u + e * 0.27, d + m.x, m.y)), DARK, b.C.PROPS)
		was = q


func _charge(_p: Dictionary) -> void:
	var posts: Array = []
	var d := 6.0
	while d < minf(deep - 5.0, 20.0):
		for e: float in [-1.0, 1.0]:
			var u := e * (w - 1.0)
			_block(Vector3(0.36, 1.9, 0.62), u, d, 0.95, PALE)
			_block(Vector3(0.38, 0.12, 0.64), u, d, 1.84, color * 0.6)
			_charger(u, d, -e)
			b._glow(Vector3(5.0, 0.02, 0.1), Transform3D(turn, _at(u - e * 3.4, d - 1.75, 0.02)), Color(0.05, 0.25, 0.12), 0.0, b.C.PROPS)
			var one := _spot(u - e * 0.75, d + 0.9, Vector3(e, 0, 0))
			one.car = _spot(u - e * 3.7, d, Vector3(e, 0, 0))
			one.screen = _spot(u - e * 0.2, d, Vector3(e, 0, 0))
			posts.append(one)
			b.src.places.get_or_add("chargers", []).append(one.car)
		d += 3.6
	out.posts = posts
	_pole(String(out.brand), ["CHARGING"])
	_back(_p)


func _wash(_p: Dictionary) -> void:
	var u := -w + 3.6
	var a := 7.0
	var long := 13.0
	for e: float in [-1.0, 1.0]:
		for k in 3:                    # walls that go down with the ground
			_block(Vector3(0.24, 4.3, long / 3.0 + 0.02), u + e * 2.5, a + long * (k + 0.5) / 3.0, 1.75, PALE if e < 0.0 else color * 0.5, true)
	var top := _at(u, a)
	top.y = maxf(top.y, _at(u, a + long).y) + 3.75
	b._paint(Vector3(5.6, 0.3, long + 0.6), Transform3D(turn, top - n * long * 0.5), PALE, b.C.BUILDINGS)
	b._paint(Vector3(5.6, 0.9, 0.3), Transform3D(turn, top + n * 0.2 + Vector3.UP * 0.3), color * 0.4, b.C.BUILDINGS)
	_write(top + n * 0.38 + Vector3.UP * 0.3, n, "CAR WASH", 0.6, Color(1, 1, 1), 2.4)
	b._glow(Vector3(5.62, 0.06, 0.32), Transform3D(turn, top + n * 0.2 + Vector3.DOWN * 0.1), LAMP, 2.4, b.C.BUILDINGS)
	for e: float in [-1.0, 1.0]:       # stripes for bad drivers, brushes for the car: no brush stops anything
		for k in 6:
			_block(Vector3(0.3, 0.26, 0.1), u + e * 2.5, a - 0.03, 0.2 + k * 0.28, YELLOW if k % 2 == 0 else DARK)
		for d: float in [a + 3.6, a + 9.2]:
			for h in 5:
				b._drum(&"glow", _at(u + e * 1.95, d, 0.3 + h * 0.5), 0.42, 0.34, 0.5, color * (0.30 if h % 2 == 0 else 0.42))
			_block(Vector3(0.08, 3.0, 0.08), u + e * 2.3, d, 1.5, STEEL)
	for d: float in [a + 1.6, a + 11.4]:       # strips of felt that hang from the roof
		for k in 12:
			b._glow(Vector3(0.22, 1.3, 0.05), Transform3D(turn, _at(u - 1.93 + k * 0.35, d + (k % 2) * 0.1, 0.0) + Vector3.UP * (top.y - _at(u, d).y - 0.8)), (color * 0.35 if k % 3 != 0 else PALE * 0.7), 0.0, b.C.PROPS)
	for k in 3:
		_shine(Vector3(0.1, 0.1, 2.2), u - 2.2, a + 2.2 + k * 4.2, 3.0, LAMP, 5.0)
		_shine(Vector3(0.1, 0.1, 2.2), u + 2.2, a + 2.2 + k * 4.2, 3.0, LAMP, 5.0)
	out.bay = _spot(u, a + long * 0.5, Vector3(0, 0, -1))
	out.long = long
	out.desk = _booth(w - 3.4, 12.0, Vector3(3.6, 2.7, 3.6), Vector3(-1, 0, 0))
	_pole(String(out.brand), ["WASH TINT"])
	_back(_p)


func _impound(p: Dictionary) -> void:
	const GATE := 4.6
	const PANEL := 2.4
	var gate_u := -w + 3.2 + GATE * 0.5
	for side: float in [-1.0, 1.0]:
		var d := 0.3
		while d < deep - 1.0:
			_block(Vector3(0.1, 2.5, 0.1), side * (w - 0.15), d, 1.25, STEEL)
			var long := minf(PANEL, deep - 0.25 - d)      # not into the alley
			_block(Vector3(0.05, 0.08, long), side * (w - 0.15), d + long * 0.5, 2.4, STEEL)
			_block(Vector3(0.03, 2.3, long), side * (w - 0.15), d + long * 0.5, 1.2, DARK * 1.8)
			d += PANEL
	var u := -w + 0.1
	while u < w - 0.1:
		var to := minf(u + PANEL, w)
		if u < gate_u - GATE * 0.5 - 0.05:
			to = minf(to, gate_u - GATE * 0.5)
		elif u < gate_u + GATE * 0.5 - 0.05:
			u = gate_u + GATE * 0.5
			continue
		_block(Vector3(0.12, 2.6, 0.12), u, 0.35, 1.3, STEEL)
		_block(Vector3(to - u, 2.3, 0.03), (u + to) * 0.5, 0.35, 1.25, DARK * 1.8)
		_block(Vector3(to - u, 0.08, 0.05), (u + to) * 0.5, 0.35, 2.42, STEEL)
		u = to
	var post := gate_u + GATE * 0.5
	_block(Vector3(0.2, 2.8, 0.2), gate_u - GATE * 0.5 - 0.1, 0.35, 1.4, STEEL * 1.3)
	_block(Vector3(0.2, 2.8, 0.2), post + 0.1, 0.35, 1.4, STEEL * 1.3)
	var hinge := _at(gate_u - GATE * 0.5 + 0.02, 0.35) + (b._o as Vector3)
	b.src.places.gates.append({"kind": "yard_gate", "x": snappedf(hinge.x, 0.001), "y": snappedf(hinge.y, 0.001), "z": snappedf(hinge.z, 0.001), "yaw": snappedf(atan2(-right.z, right.x), 0.0001), "locked": true})
	out.gate = _spot(gate_u, 0.35, Vector3(0, 0, -1))
	out.out = _spot(gate_u, -1.8, Vector3(0, 0, 1))
	out.out.y = out.gate.y             # the street isn't in this cell's ground
	out.desk = _booth(post + 2.6, 2.4, Vector3(3.6, 2.7, 3.0), Vector3(0, 0, 1))
	var cars: Array = []
	var d := 8.0
	while d < deep - 4.0:
		for e: float in [1.0, -1.0]:
			if w > 11.0 or e > 0.0:
				cars.append(_spot(e * (w - 3.2), d, Vector3(-e, 0, 0)))
		d += 3.2
	out.cars = cars
	_shine(Vector3(0.5, 0.12, 0.3), post + 0.1, 0.35, 2.9, LAMP, 6.0)
	var over := _at(post + 2.6, 0.7, 3.45)
	b._paint(Vector3(3.0, 0.8, 0.12), Transform3D(turn, over), DARK, b.C.BUILDINGS)
	_write(over + n * 0.08, n, "IMPOUND", 0.54, Color(1.0, 0.72, 0.25), 2.4)
	_back(p)


func _back(p: Dictionary) -> void:
	b._fence(_at(0, deep - 0.25), n, w, int(p.seed))
