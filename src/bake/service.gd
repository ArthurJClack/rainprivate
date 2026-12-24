extends RefCounted
## Gas stations, charging lots, car washes and the impound lot, on lots that would be parking otherwise (`lots` in the map's
## json: use = gas, charge, wash or impound). Boxes for the cell, and in places.json `service` where everything in them is:
## {kind, id, brand, x0, x1, z0, z1, y, ...}; a spot is {x, y, z, yaw}.
##   gas       pumps: where one stands at a hose, desk: where one pays inside
##   charge    posts: a charger each, and `car`: how one stands at it
##   wash      bay: the middle of the tunnel, desk
##   impound   desk, gate, cars: how they stand in there, out: in front of the gate

const USES := ["gas", "charge", "wash", "impound"]
const STEEL := Color(0.30, 0.31, 0.31)
const DARK := Color(0.045, 0.05, 0.05)
const PALE := Color(0.52, 0.52, 0.49)
const LAMP := Color(0.95, 0.93, 0.82)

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


## Its name on a pole at the corner, readable from both ways along the street, and a line of small print.
func _pole(text: String, more: String) -> void:
	var u := w - 1.3
	_block(Vector3(0.28, 7.0, 0.28), u, 1.0, 3.5, STEEL, true)
	var wide := maxf(b._text_width(text, 0.62) + 0.5, 2.6)
	var mid := _at(u, 1.0 + wide * 0.5 - 0.9, 6.4)
	b._paint(Vector3(0.26, 1.2, wide), Transform3D(turn, mid), color * 0.35, b.C.BUILDINGS)
	b._paint(Vector3(0.24, 0.8, wide), Transform3D(turn, mid + Vector3.DOWN * 1.1), DARK, b.C.BUILDINGS)
	for e: float in [-1.0, 1.0]:
		b._text(mid + right * e * 0.15, right * e, text, 0.62, Color(1, 1, 1), 2.2, b.C.BUILDINGS)
		b._text(mid + Vector3.DOWN * 1.1 + right * e * 0.14, right * e, more, 0.42, Color(1.0, 0.82, 0.4), 2.4, b.C.BUILDINGS)


## A little house with a window somebody sits behind. open: the side of the window, in the lot.
func _booth(u: float, d: float, size: Vector3, open: Vector3) -> Dictionary:
	var side := Vector3.UP.cross(open)
	_block(Vector3(size.x, size.y, size.z), u, d, size.y * 0.5, PALE * 0.8, true)
	_block(Vector3(size.x + 0.5, 0.22, size.z + 0.5), u, d, size.y + 0.1, color * 0.4, true)
	var out_ := absf(open.x) * size.x * 0.5 + absf(open.z) * size.z * 0.5
	var wide := (absf(side.x) * size.x + absf(side.z) * size.z) * 0.7
	var pane := side.abs() * wide + Vector3.UP * 1.05 + open.abs() * 0.04
	var at := Vector2(u, d) + Vector2(open.x, -open.z) * (out_ + 0.02)
	_shine(pane, at.x, at.y, 1.6, Color(0.30, 0.27, 0.19), 2.4)
	at += Vector2(open.x, -open.z) * 0.16
	_block(side.abs() * (wide + 0.2) + Vector3.UP * 0.06 + open.abs() * 0.4, at.x, at.y, 1.02, STEEL)
	at += Vector2(open.x, -open.z) * 0.6
	return _spot(at.x, at.y, -open)


func _gas(_p: Dictionary) -> void:
	var half := minf(w - 3.2, 9.5)
	var pumps: Array = []
	var mid := 12.5
	var top := front - n * mid
	top.y = maxf(_at(0, mid - 5.0).y, _at(0, mid + 5.0).y) + 4.9
	b._paint(Vector3(half * 2.0, 0.7, 11.0), Transform3D(turn, top), PALE, b.C.BUILDINGS)
	b._paint(Vector3(half * 2.0 + 0.06, 0.34, 11.06), Transform3D(turn, top + Vector3.UP * 0.1), color * 0.5, b.C.BUILDINGS)
	b._text(top + n * 5.58 + Vector3.UP * 0.1, n, String(out.brand), 0.5, Color(1, 1, 1), 2.2, b.C.BUILDINGS)
	for k: float in [-1.0, 1.0]:
		var u := k * half * 0.5
		for j: float in [-1.0, 1.0]:
			b._glow(Vector3(1.5, 0.05, 1.5), Transform3D(turn, top + right * u + n * j * 2.8 + Vector3.DOWN * 0.37), LAMP, 5.0, b.C.BUILDINGS)
			var post := _at(u, mid + j * 4.6)
			var h := top.y - post.y
			b._paint(Vector3(0.3, h, 0.3), Transform3D(turn, post + Vector3.UP * h * 0.5), STEEL * 1.2, b.C.BUILDINGS)
			var d := mid + j * 2.6
			_block(Vector3(1.0, 0.34, 2.6), u, d, 0.0, Color(0.5, 0.5, 0.47))
			_block(Vector3(0.52, 1.75, 0.95), u, d, 1.0, PALE * 0.9)
			_block(Vector3(0.56, 0.4, 0.99), u, d, 1.72, color * 0.45)
			for e: float in [-1.0, 1.0]:
				_shine(Vector3(0.02, 0.24, 0.5), u + e * 0.27, d, 1.36, Color(0.12, 0.2, 0.15), 3.0)
				_block(Vector3(0.09, 0.26, 0.1), u + e * 0.3, d - 0.3, 0.98, DARK)
				pumps.append(_spot(u + e * 0.95, d, Vector3(-e, 0, 0)))
	out.pumps = pumps
	out.desk = _booth(-w + 3.6, 21.6, Vector3(4.6, 2.7, 3.0), Vector3(0, 0, 1))
	_pole(String(out.brand), "GAS 4.19")
	for k in 2:                        # somewhere to leave a car that isn't at a pump
		b.src.places.parking.append(_spot(w - 3.0 - k * 3.1, 22.5, Vector3(0, 0, 1)))
	_back(_p)


func _charge(_p: Dictionary) -> void:
	var posts: Array = []
	var d := 6.0
	while d < minf(deep - 5.0, 20.0):
		for e: float in [-1.0, 1.0]:
			var u := e * (w - 1.0)
			_block(Vector3(0.36, 1.9, 0.62), u, d, 0.95, PALE)
			_block(Vector3(0.38, 0.12, 0.64), u, d, 1.84, color * 0.6)
			_shine(Vector3(0.02, 0.34, 0.24), u - e * 0.19, d, 1.4, color * 0.3, 3.0)
			_block(Vector3(0.12, 0.3, 0.12), u - e * 0.2, d - 0.2, 0.95, DARK)
			b._glow(Vector3(5.0, 0.02, 0.1), Transform3D(turn, _at(u - e * 3.4, d - 1.75, 0.02)), Color(0.05, 0.25, 0.12), 0.0, b.C.PROPS)
			var one := _spot(u - e * 0.75, d + 0.9, Vector3(e, 0, 0))
			one.car = _spot(u - e * 3.7, d, Vector3(e, 0, 0))
			one.screen = _spot(u - e * 0.2, d, Vector3(e, 0, 0))
			posts.append(one)
			b.src.places.get_or_add("chargers", []).append(one.car)
		d += 3.6
	out.posts = posts
	_pole(String(out.brand), "CHARGING")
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
	b._text(top + n * 0.38 + Vector3.UP * 0.3, n, "CAR WASH", 0.55, Color(1, 1, 1), 2.4, b.C.BUILDINGS)
	for k in 3:
		_shine(Vector3(0.1, 0.1, 2.2), u - 2.2, a + 2.2 + k * 4.2, 3.0, LAMP, 5.0)
		_shine(Vector3(0.1, 0.1, 2.2), u + 2.2, a + 2.2 + k * 4.2, 3.0, LAMP, 5.0)
	out.bay = _spot(u, a + long * 0.5, Vector3(0, 0, -1))
	out.long = long
	out.desk = _booth(w - 3.4, 12.0, Vector3(3.6, 2.7, 3.6), Vector3(-1, 0, 0))
	_pole(String(out.brand), "WASH TINT")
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
	var over := _at(post + 2.6, 0.7, 3.25)
	b._text(over, n, "IMPOUND", 0.5, Color(1.0, 0.8, 0.35), 2.4, b.C.BUILDINGS)
	_back(p)


func _back(p: Dictionary) -> void:
	b._fence(_at(0, deep - 0.25), n, w, int(p.seed))
