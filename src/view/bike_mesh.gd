extends "res://src/view/car_mesh.gd"
## Two-wheelers built from their row in data/bikes.json: tubes, lofts and lathed wheels. Cut into what moves by itself:
## body, front (turns about the steering axis), arm (the rear one, hinged at its pivot), wheels, cranks. Same materials as
## the cars' (car_mesh.gd), so the same shader lights, paints and dirties them.
##
## Worked out in m above the road, minus z forward, like the cars. Anything on one side has a `k`: -1 left, 1 right.

const RUBBER := Color(0.014, 0.014, 0.014)
const STEEL := Color(0.30, 0.30, 0.31)
const ALLOY := Color(0.42, 0.43, 0.44)
const DARK := Color(0.03, 0.03, 0.032)
const VINYL := Color(0.022, 0.021, 0.021)
const SMOKE := Color(0.02, 0.024, 0.027)
const BROWN := Color(0.10, 0.045, 0.02)
const ORANGE := Color(0.62, 0.20, 0.01)
const DIRTY := ["dirt", "trials"]
const WIRES := ["cafe", "dirt", "trials", "moped", "adv", "road", "mtb", "full", "bmx", "cargo"]

static var _whole: Dictionary = {}
static var _small: Dictionary = {}

var look := ""
var b: Dictionary                  # the row's `bike`
var wb := 1.4
var wf := 0.3
var wr := 0.3
var tilt := 0.4                    # rad, the steering axis from upright
var axis := Vector3.UP
var foot := 0.0                    # z where the axis meets the road
var head := Vector3.ZERO           # where the front turns
var pivot := Vector3.ZERO
var crank := Vector3.ZERO
var tuck_ := 0.0


## {body, front, arm, wheels: [front, rear], cranks (or none), head, axis, pivot, crank, axle: [front, rear]}; points in the
## bike's own space.
static func parts_of(id_: String) -> Dictionary:
	if not _whole.has(id_):
		_whole[id_] = new()._make_bike(id_)
	return _whole[id_]


## In one piece for further off. ridden: with somebody on it, for the traffic nobody is near enough to see into.
static func far_bike(id_: String, ridden: bool) -> ArrayMesh:
	var key := id_ + ("+" if ridden else "")
	if not _small.has(key):
		var m := new()
		m.low = true
		var p: Dictionary = m._make_bike(id_)
		var all: SurfaceTool = m._new_tool()
		all.append_from(p.body, 0, Transform3D())
		all.append_from(p.front, 0, Transform3D(Basis(), p.head))
		all.append_from(p.arm, 0, Transform3D(Basis(), p.pivot))
		for i in 2:
			all.append_from(p.wheels[i], 0, Transform3D(Basis(), p.axle[i]))
		if ridden:
			var t: SurfaceTool = m._new_tool()
			m._somebody(t)
			all.append_from(_made(t), 0, Transform3D())
		_small[key] = all.commit()
	return _small[key]


func _make_bike(id_: String) -> Dictionary:
	id = id_
	var row := Models.row(id)
	s = row.shape
	b = row.bike
	look = String(s.look)
	ride = float(s.ride)
	half = float(s.width) * 0.5
	wb = float(b.wheelbase)
	wf = float(b.wheels[0])
	wr = float(b.wheels[1])
	tilt = deg_to_rad(float(b.rake))
	axis = Vector3(0, cos(tilt), sin(tilt))
	foot = -wb * 0.5 - float(b.trail)
	tuck_ = float(s.tuck)
	head = _on_axis(minf(float(s.bars[1]) - 0.05, 0.98))
	crank = Vector3(0, float(s.pegs[1]), float(s.pegs[0]))
	var legs := String(b.push) == "legs"
	pivot = Vector3(0, wr + 0.04, 0.13) if not legs else crank + Vector3(0, 0.06, 0.04)
	if look == "scooter":
		pivot = Vector3(0, wr + 0.05, 0.22)
	if look == "kick":
		pivot = Vector3(0, 0.15, 0.2)
	var out := {"wheels": [_round(wf, float(b.tires[0]), true), _round(wr, float(b.tires[1]), false)]}
	var body := _new_tool()
	match look:
		"road", "mtb", "full", "bmx", "cargo": _pedal_frame(body)
		"kick": _deck_board(body)
		"scooter", "moped": _step_through(body)
		_: _motor(body)
	out.body = _made(body)
	_off = head
	var front := _new_tool()
	_fork(front)
	out.front = _made(front)
	_off = pivot
	var arm := _new_tool()
	_rear(arm)
	out.arm = _made(arm)
	if legs and not low:
		_off = crank
		var c := _new_tool()
		_cranks(c)
		out.cranks = _made(c)
	_off = Vector3.ZERO
	var down := Vector3(0, ride, 0)
	out.merge({"head": head - down, "axis": axis, "pivot": pivot - down, "crank": crank - down, "axle": [Vector3(0, wf, -wb * 0.5) - down, Vector3(0, wr, wb * 0.5) - down], "tilt": tilt})
	return out


func _on_axis(y: float) -> Vector3:
	return Vector3(0, y, foot + y * tan(tilt))


# ------------------------------------------------------------------------------------------------------------- shapes
## A round bar along a line of points.
func _bar(t: SurfaceTool, pts: Array, r: float, color: Color, what: float = METAL, rough: float = 0.4, r1: float = -1.0) -> void:
	var n := (4 if r < 0.03 else 5) if low else (7 if r < 0.02 else 10)
	if low and r < 0.009:
		return
	var rings: Array = []
	for i in pts.size():
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var c: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var d := (c - a).normalized()
		var u := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
		var v := d.cross(u)
		var here := r if r1 < 0.0 else lerpf(r, r1, float(i) / (pts.size() - 1))
		var ring: Array = []
		for k in n:
			var w := TAU * k / n
			ring.append((pts[i] as Vector3) + (u * cos(w) + v * sin(w)) * here)
		rings.append(ring)
	_skin(t, rings, color, what, rough)


## Between rings of points; closed at both ends.
func _skin(t: SurfaceTool, rings: Array, color: Color, what: float, rough: float) -> void:
	_soft()
	var mids: Array = []
	for ring: Array in rings:
		var m := Vector3.ZERO
		for p: Vector3 in ring:
			m += p
		mids.append(m / ring.size())
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var c: Array = rings[i + 1]
		var mid: Vector3 = (mids[i] + mids[i + 1]) * 0.5
		for k in a.size():
			var l := (k + 1) % a.size()
			var at: Vector3 = (a[k] + a[l] + c[k] + c[l]) * 0.25
			_quad(t, a[k], a[l], c[l], c[k], at - mid, color, what, rough)
	for e: Array in [[0, 1], [rings.size() - 1, rings.size() - 2]]:
		_soft()
		var ring: Array = rings[e[0]]
		var out: Vector3 = mids[e[0]] - mids[e[1]]
		for k in ring.size():
			_quad(t, mids[e[0]], ring[k], ring[(k + 1) % ring.size()], mids[e[0]], out, color, what, rough)


## A body along z: rings of [z, y, half width, half height, square 0 .. 1]. at: moved by that.
func _loft(t: SurfaceTool, list: Array, color: Color, what: float = PAINT, rough: float = 0.3, at: Vector3 = Vector3.ZERO) -> void:
	var n := 6 if low else 14
	var rings: Array = []
	for r: Array in list:
		var ring: Array = []
		var p := 1.0 - 0.6 * (float(r[4]) if r.size() > 4 else 0.25)
		for k in n:
			var w := TAU * (k + 0.5) / n
			var c := cos(w)
			var u := sin(w)
			ring.append(at + Vector3(signf(c) * pow(absf(c), p) * float(r[2]), float(r[1]) + signf(u) * pow(absf(u), p) * float(r[3]), float(r[0])))
		rings.append(ring)
	_skin(t, rings, color, what, rough)


## A strip that follows a wheel. a0, a1: rad from straight up, + toward the back.
func _fender(t: SurfaceTool, at: Vector3, r: float, w: float, a0: float, a1: float, color: Color, what: float = PAINT) -> void:
	var n := 4 if low else 9
	_soft()
	for i in n:
		var u := lerpf(a0, a1, float(i) / n)
		var v := lerpf(a0, a1, float(i + 1) / n)
		for c: Array in [[-0.5, -0.32, 0.86, 1.0], [-0.32, 0.32, 1.0, 1.0], [0.32, 0.5, 1.0, 0.86]]:
			var p := func(a: float, x: float, k: float) -> Vector3: return at + Vector3(x * w, cos(a) * (r + (k - 1.0) * 0.16), sin(a) * (r + (k - 1.0) * 0.16))
			var mid := (u + v) * 0.5
			var up := Vector3((float(c[0]) + float(c[1])) * 0.7, cos(mid), sin(mid))
			var q := [p.call(u, c[0], c[2]), p.call(u, c[1], c[3]), p.call(v, c[1], c[3]), p.call(v, c[0], c[2])]
			_quad(t, q[0], q[1], q[2], q[3], up, color, what, 0.35)
			if not low:                # from below
				var d := up.normalized() * -0.004
				_quad(t, q[0] + d, q[1] + d, q[2] + d, q[3] + d, -up, DARK, PLAIN, 0.8)


func _drum(t: SurfaceTool, at: Vector3, r: float, w: float, color: Color, what: float = METAL, rough: float = 0.4) -> void:
	var n := 6 if low else 16
	_soft()
	for i in n:
		var a := TAU * i / n
		var c := TAU * (i + 1) / n
		var mid := (a + c) * 0.5
		_quad(t, at + _spin(-w * 0.5, r, a), at + _spin(-w * 0.5, r, c), at + _spin(w * 0.5, r, c), at + _spin(w * 0.5, r, a), Vector3(0, cos(mid), sin(mid)), color, what, rough)
	for k: float in [-0.5, 0.5]:
		_soft()
		for i in n:
			_quad(t, at + Vector3(w * k, 0, 0), at + _spin(w * k, r, TAU * i / n), at + _spin(w * k, r, TAU * (i + 1) / n), at + Vector3(w * k, 0, 0), Vector3(k, 0, 0), color, what, rough)


## Something round that shines forward or back.
func _lamp(t: SurfaceTool, at: Vector3, r: float, way: float, what: float, deep: float = 0.09, shell: Color = CHROME, coat: float = METAL) -> void:
	_loft(t, [[at.z - way * deep, at.y, r * 0.55, r * 0.55, 0], [at.z - way * deep * 0.5, at.y, r * 0.95, r * 0.95, 0], [at.z, at.y, r * 1.06, r * 1.06, 0]], shell, coat, 0.25, Vector3(at.x, 0, 0))
	_loft(t, [[at.z, at.y, r * 0.96, r * 0.96, 0], [at.z + way * r * 0.18, at.y, r * 0.75, r * 0.75, 0]], LAMP if what == HEAD else RED, what, 0.1, Vector3(at.x, 0, 0))


func _signals(t: SurfaceTool, at: Vector3, x: float, long: float = 0.05) -> void:
	for k: float in [-1.0, 1.0]:
		_bar(t, [Vector3(k * x, at.y, at.z), Vector3(k * (x + long), at.y, at.z)], 0.006, DARK, PLAIN, 0.7)
		_box(t, Vector3(0.05, 0.035, 0.04), Vector3(k * (x + long + 0.02), at.y, at.z), AMBER, LEFT if k < 0.0 else RIGHT, 0.25, Basis(), 0.35)


# ------------------------------------------------------------------------------------------------------------- wheels
func _round(r: float, w: float, front: bool) -> ArrayMesh:
	var t := _new_tool()
	_off = Vector3(0.0, 0.0, 0.00001)
	var n := 12 if low else 30
	var bicycle := String(b.push) == "legs"
	var knobs := look in ["dirt", "mtb", "full", "trials"] and not bool(s.get("fender", false))
	var tall := maxf(w * (0.85 if not bicycle else 0.95), 0.02)
	var rim := r - tall * (0.82 if r > 0.2 else 0.45)
	var h := w * 0.5
	# Round across, as it has to be for leaning over.
	var ring := [[-h * 0.62, rim], [-h * 0.98, r - tall * 0.52], [-h * 0.72, r - tall * 0.17], [-h * 0.3, r - tall * 0.02], [h * 0.3, r - tall * 0.02], [h * 0.72, r - tall * 0.17], [h * 0.98, r - tall * 0.52], [h * 0.62, rim]]
	if low:
		ring = [[-h, rim], [-h * 0.7, r - tall * 0.1], [h * 0.7, r - tall * 0.1], [h, rim]]
	_soft()
	for i in n:
		var a := TAU * i / n
		var c := TAU * (i + 1) / n
		for k in ring.size() - 1:
			var p: Array = ring[k]
			var q: Array = ring[k + 1]
			var out := Vector3((float(p[0]) + float(q[0])) / maxf(w, 0.02), cos((a + c) * 0.5), sin((a + c) * 0.5))
			_quad(t, _spin(p[0], p[1], a), _spin(p[0], p[1], c), _spin(q[0], q[1], c), _spin(q[0], q[1], a), out, RUBBER, PLAIN, 0.92)
	if knobs and not low:
		for i in 36:
			for k: float in ([-0.55, 0.0, 0.55] if i % 2 == 0 else [-0.8, -0.27, 0.27, 0.8]):
				var a := TAU * i / 36.0
				_box(t, Vector3(w * 0.2, 0.016, r * 0.085), _spin(k * h, r - tall * 0.17 * absf(k) * 1.3 + 0.002, a), RUBBER, PLAIN, 0.95, Basis(Vector3.RIGHT, a) * Basis(Vector3.BACK, -k * 0.7), 0.1)
	var wires := WIRES.has(look)
	var metal := ALLOY if wires else (Color(0.05, 0.05, 0.053) if look != "cruiser" else CHROME)
	if look in ["road", "bmx"] and wires:
		metal = Color(0.06, 0.06, 0.062)
	_soft()
	for i in n:
		var a := TAU * i / n
		var c := TAU * (i + 1) / n
		var mid := (a + c) * 0.5
		var deep := rim - (0.022 if not bicycle else 0.018)
		for k: float in [-1.0, 1.0]:
			_quad(t, _spin(h * 0.64 * k, rim + 0.004, a), _spin(h * 0.64 * k, rim + 0.004, c), _spin(h * 0.34 * k, deep, c), _spin(h * 0.34 * k, deep, a), Vector3(k, 0, 0), metal, METAL, 0.35)
		_quad(t, _spin(-h * 0.34, deep, a), _spin(-h * 0.34, deep, c), _spin(h * 0.34, deep, c), _spin(h * 0.34, deep, a), Vector3(0, -cos(mid), -sin(mid)), metal, METAL, 0.4)
		if low and not wires:
			_quad(t, Vector3.ZERO, _spin(0, rim, a), _spin(0, rim, c), Vector3.ZERO, Vector3.RIGHT if i % 2 == 0 else Vector3.LEFT, metal, METAL, 0.5)
	var hub := (0.045 if not bicycle else 0.018)
	var hub_w := (0.10 if front else 0.13) if not bicycle else 0.075
	_drum(t, Vector3.ZERO, hub, hub_w, metal if not bicycle else ALLOY)
	if not low:
		if wires:
			var many := 18 if bicycle else 20
			for i in many * 2:
				var a := TAU * i / (many * 2.0)
				var k := 1.0 if i % 2 == 0 else -1.0
				var on := a + 0.32 * (1.0 if i % 4 < 2 else -1.0)
				_needle(t, _spin(k * hub_w * 0.42, hub, on), _spin(0.0, rim - 0.018, a), 0.0011 if bicycle else 0.0017)
		else:
			var many: int = {"super": 5, "naked": 5, "cruiser": 9, "scooter": 5, "police": 6, "volt": 7, "kick": 3}.get(look, 5)
			for i in many:
				var turn := Basis(Vector3.RIGHT, TAU * i / many)
				_box(t, Vector3(w * 0.22, rim * 0.94, rim * (0.10 if many > 6 else 0.15)), turn * Vector3(0, rim * 0.5, 0), metal, METAL, 0.35, turn, 0.3)
		if not bicycle and look != "kick" and look != "moped":
			for k: float in ([-1.0, 1.0] if front and look in ["super", "naked", "adv", "police", "volt", "cafe"] else [1.0 if not front else -1.0]):
				var disc := rim * (0.80 if front else 0.58)
				_ring(t, k * (hub_w * 0.5 + 0.004), disc, disc * 0.70, STEEL)
				for i in 5:
					var turn := Basis(Vector3.RIGHT, TAU * i / 5.0)
					_box(t, Vector3(0.004, disc * 0.75, 0.022), turn * Vector3(k * (hub_w * 0.5 + 0.002), disc * 0.375, 0), DARK, METAL, 0.4, turn)
		elif look in ["mtb", "full", "cargo"]:
			_ring(t, -hub_w * 0.5, 0.09, 0.062, STEEL)
		if not front and look != "kick":
			var teeth := 0.09 if not bicycle else 0.045
			_ring(t, (-1.0 if not bicycle else 1.0) * (hub_w * 0.5 + 0.012), teeth, teeth * 0.55, STEEL)
	_off = Vector3.ZERO
	return _made(t)


func _needle(t: SurfaceTool, a: Vector3, c: Vector3, r: float) -> void:
	var d := (c - a).normalized()
	var u := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized() * r
	var v := d.cross(u).normalized() * r
	_soft()
	_quad(t, a - u, a + u, c + u, c - u, v, ALLOY, METAL, 0.3)
	_quad(t, a - v, a + v, c + v, c - v, u, ALLOY, METAL, 0.3)


func _ring(t: SurfaceTool, x: float, r1: float, r0: float, color: Color, at: Vector3 = Vector3.ZERO) -> void:
	var n := 22
	for side: float in [-1.0, 1.0]:
		_soft()
		for i in n:
			var a := TAU * i / n
			var c := TAU * (i + 1) / n
			var o := x + side * 0.0022
			_quad(t, at + _spin(o, r0, a), at + _spin(o, r0, c), at + _spin(o, r1, c), at + _spin(o, r1, a), Vector3(side, 0, 0), color, METAL, 0.3)


# ----------------------------------------------------------------------------------------------- what turns with the bars
func _fork(t: SurfaceTool) -> void:
	var axle := Vector3(0, wf, -wb * 0.5)
	var lean_ := axis                  # along the legs
	var bicycle := String(b.push) == "legs"
	var apart := float(b.tires[0]) * 0.5 + (0.055 if not bicycle else 0.022)
	var top := head - Vector3(0, 0, 0)
	var ahead := (axle - _on_axis(wf)) - axis * (axle - _on_axis(wf)).dot(axis)      # from the axis to the legs
	if look == "kick":
		_bar(t, [_on_axis(wf + 0.09), _on_axis(float(s.bars[1]))], 0.02, DARK, METAL, 0.45)
		_bar(t, [axle + Vector3(0.045, 0, 0), axle + Vector3(0.045, 0.1, 0.02), _on_axis(wf + 0.1)], 0.012, DARK)
		_bar(t, [axle + Vector3(-0.045, 0, 0), axle + Vector3(-0.045, 0.1, 0.02), _on_axis(wf + 0.1)], 0.012, DARK)
		_fender(t, axle, wf + 0.02, 0.07, -0.9, 0.8, DARK, PLAIN)
		_box(t, Vector3(0.05, 0.03, 0.03), _on_axis(float(s.bars[1]) - 0.06) + Vector3(0, 0, -0.03), LAMP, HEAD, 0.1)
		_handles(t, 0.016)
		return
	var up := head.y - axle.y
	var legs := axle + lean_ * (up / cos(tilt))
	if bicycle:
		var crown := axle + lean_ * ((wf + 0.055) / cos(tilt) * 0.98)
		var thick := 0.011 if look in ["road", "bmx", "cargo"] else 0.017
		for k: float in [-1.0, 1.0]:
			var x := Vector3(k * apart, 0, 0)
			_bar(t, [axle + x, axle.lerp(crown, 0.55) + x, crown + x * 0.9], thick, Color(0.02, 0.02, 0.022) if look in ["mtb", "full"] else Color.WHITE, METAL if look in ["mtb", "full"] else PAINT, 0.35)
		_bar(t, [crown + Vector3(-apart, 0, 0), crown + Vector3(0, 0.02, 0), crown + Vector3(apart, 0, 0)], thick * 1.25, Color.WHITE if not look in ["mtb", "full"] else DARK, PAINT if not look in ["mtb", "full"] else METAL)
		_bar(t, [_on_axis(crown.y), _on_axis(float(s.bars[1]) - 0.02)], 0.015, DARK, METAL, 0.4)
		if look == "cargo":
			_fender(t, axle, wf + 0.02, 0.075, -0.7, 1.7, DARK, PLAIN)
			_loft(t, [[-0.93, 0.80, 0.17, 0.02, 1.0], [-0.60, 0.80, 0.19, 0.02, 1.0]], DARK, PLAIN, 0.8)
			for x: float in [-0.16, 0.16]:
				_bar(t, [Vector3(x, 0.8, -0.92), Vector3(x, 0.96, -0.92), Vector3(x, 0.96, -0.6), Vector3(x, 0.8, -0.6)], 0.007, DARK, PLAIN, 0.6)
		_handles(t, 0.0125)
		if look != "bmx":
			_lamp(t, Vector3(0, float(s.bars[1]) - 0.03, float(s.bars[0]) - 0.05), 0.02, -1.0, HEAD, 0.05, DARK, PLAIN)
		return
	var fat: float = {"super": 0.026, "naked": 0.026, "cruiser": 0.027, "police": 0.027, "dirt": 0.026, "moped": 0.017, "scooter": 0.02}.get(look, 0.024)
	var up_side := look in ["super", "naked", "dirt", "volt"]      # the thick part on top
	for k: float in [-1.0, 1.0]:
		var x := Vector3(k * apart, 0, 0)
		var mid := axle.lerp(legs, 0.42)
		if look == "scooter":
			_bar(t, [axle + x * 0.9, axle + x + lean_ * 0.2, _on_axis(wf + 0.17) + x * 0.5], fat, DARK, METAL, 0.45)
			continue
		_bar(t, [axle + x, mid + x], fat * (0.72 if up_side else 1.12), CHROME if up_side else (STEEL if look != "cruiser" else CHROME), METAL, 0.25)
		_bar(t, [mid + x, legs + x], fat * (1.05 if up_side else 0.85), Color(0.20, 0.12, 0.03) if look == "super" else (DARK if up_side else CHROME), METAL, 0.3)
		if look in ["cafe"]:
			_bar(t, [mid + x, mid + x + lean_ * 0.12], fat * 1.2, DARK, PLAIN, 0.8)
		if not low and look != "moped":
			var disc := maxf(wf - 0.13, 0.08)
			_box(t, Vector3(0.035, 0.11, 0.06), axle + x * 0.92 + Vector3(0, disc * 0.55, disc * 0.72), DARK if look != "super" else ORANGE, METAL, 0.4, Basis(Vector3.RIGHT, 0.6))
	if look != "scooter":
		for y: float in [0.0, 0.16]:
			var at := legs - lean_ * y
			_box(t, Vector3(apart * 2.0 + 0.06, 0.028, 0.085), at + Vector3(0, 0.0, 0.0) - ahead * 0.5, ALLOY if look in ["cafe", "cruiser"] else DARK, METAL, 0.4, Basis(Vector3.RIGHT, tilt))
	else:
		_bar(t, [_on_axis(wf + 0.17), _on_axis(float(s.bars[1]) - 0.06)], 0.026, DARK, METAL)
	# Over the wheel.
	match look:
		"dirt", "trials":
			var high := wf + (0.17 if look == "dirt" else 0.07)
			_fender(t, axle + Vector3(0, high - wf, 0.02), wf, 0.13, -0.95, 0.35, Color.WHITE)
		"cruiser": _fender(t, axle, wf + 0.025, float(b.tires[0]) + 0.055, -0.85, 1.55, Color.WHITE)
		"police": _fender(t, axle, wf + 0.025, float(b.tires[0]) + 0.05, -1.0, 1.35, Color.WHITE)
		"scooter", "moped": _fender(t, axle, wf + 0.03, float(b.tires[0]) + 0.05, -1.0, 1.1, Color.WHITE)
		"cafe": _fender(t, axle, wf + 0.02, float(b.tires[0]) + 0.03, -0.45, 0.9, CHROME * 0.8, METAL)
		"adv":
			_fender(t, axle, wf + 0.03, float(b.tires[0]) + 0.03, -0.4, 0.9, DARK, PLAIN)
		_: _fender(t, axle, wf + 0.022, float(b.tires[0]) + 0.03, -0.75, 0.95, Color.WHITE if look != "volt" else DARK, PAINT if look != "volt" else PLAIN)
	_handles(t, 0.0125 if look != "cruiser" else 0.015)
	var bz := float(s.bars[0])
	var by := float(s.bars[1])
	var nose := legs + ahead * 0.6
	match look:
		"naked":
			_loft(t, [[nose.z - 0.17, 0.885, 0.05, 0.045, 0.5], [nose.z - 0.10, 0.89, 0.10, 0.085, 0.5], [nose.z + 0.03, 0.90, 0.11, 0.055, 0.5]], Color.WHITE, PAINT)
			_box(t, Vector3(0.13, 0.07, 0.03), Vector3(0, 0.885, nose.z - 0.155), LAMP, HEAD, 0.1, Basis(Vector3.RIGHT, -0.3), 0.35)
		"cafe", "cruiser", "moped":
			_lamp(t, Vector3(0, minf(by - 0.13, 0.92), nose.z - 0.13), {"cafe": 0.088, "cruiser": 0.1, "moped": 0.065}[look], -1.0, HEAD, 0.12, CHROME if look != "moped" else Color.WHITE, METAL if look != "moped" else PAINT)
			_signals(t, Vector3(0, minf(by - 0.13, 0.92) - 0.02, nose.z - 0.05), 0.09, 0.06)
		"dirt", "trials":
			_quad(t, Vector3(-0.09, 0.98, nose.z - 0.06), Vector3(0.09, 0.98, nose.z - 0.06), Vector3(0.11, 0.78, nose.z - 0.10), Vector3(-0.11, 0.78, nose.z - 0.10), Vector3.FORWARD, Color.WHITE, PAINT, 0.4)
			_box(t, Vector3(0.11, 0.07, 0.03), Vector3(0, 0.90, nose.z - 0.095), LAMP, HEAD, 0.1)
		"volt":
			_box(t, Vector3(0.21, 0.035, 0.05), Vector3(0, 0.86, nose.z - 0.10), LAMP, HEAD, 0.05, Basis(), 0.4)
			_loft(t, [[nose.z - 0.10, 0.90, 0.10, 0.03, 0.6], [nose.z + 0.02, 0.95, 0.08, 0.04, 0.5]], Color.WHITE, PAINT)
	if look in ["naked", "cafe", "cruiser", "volt", "moped", "dirt"]:
		_dash(t, Vector3(0, by + (0.015 if look == "naked" else -0.02), bz - 0.12), 0.06 if look != "cafe" else 0.075, 0.45)


## Grips where the rider's hands go, levers, mirrors.
func _handles(t: SurfaceTool, r: float) -> void:
	var z := float(s.bars[0])
	var y := float(s.bars[1])
	var x := float(s.bars[2])
	var mid := _on_axis(minf(y - 0.03, head.y + 0.03))
	var bicycle := String(b.push) == "legs"
	for k: float in [-1.0, 1.0]:
		var grip := Vector3(k * (x - 0.055), y, z)
		var pts: Array = [mid, Vector3(k * x * 0.3, lerpf(mid.y, y, 0.75), lerpf(mid.z, z, 0.35)), grip]
		match look:
			"super": pts = [head + Vector3(k * 0.10, -0.06, 0.0), head + Vector3(k * 0.14, -0.05, 0.0), grip]
			"road": pts = [mid, Vector3(k * x * 0.92, y - 0.01, mid.z - 0.03), Vector3(k * x, y - 0.015, mid.z - 0.12), grip + Vector3(k * 0.055, 0, -0.03), Vector3(k * x, y - 0.12, z - 0.05), Vector3(k * x, y - 0.13, z + 0.06)] if not bool(s.get("fixed", false)) else [mid, Vector3(k * x * 0.6, y, mid.z - 0.02), grip]
			"bmx": pts = [mid, Vector3(k * 0.10, mid.y + 0.02, mid.z - 0.02), Vector3(k * 0.19, y - 0.01, z), grip]
			"cruiser": pts = [mid, Vector3(k * 0.14, y + 0.05, mid.z + 0.02), Vector3(k * x * 0.75, y + 0.04, lerpf(mid.z, z, 0.5)), grip]
			"scooter": pts = [mid, Vector3(k * 0.12, y - 0.02, mid.z), grip]
			"kick": pts = [_on_axis(y), grip]
		_bar(t, pts, r, CHROME * 0.6 if look in ["cruiser", "cafe", "moped"] else DARK, METAL, 0.35)
		if look == "bmx" and k > 0.0:
			_bar(t, [Vector3(-0.155, lerpf(mid.y, y, 0.62), lerpf(mid.z, z, 0.6)), Vector3(0.155, lerpf(mid.y, y, 0.62), lerpf(mid.z, z, 0.6))], r * 0.8, DARK)
		if look != "road" or bool(s.get("fixed", false)):
			_bar(t, [grip - Vector3(k * 0.055, 0, 0), grip + Vector3(k * 0.06, 0, 0.004)], r * 1.4, VINYL if look != "cafe" else BROWN, PLAIN, 0.9)
		if low:
			continue
		if not bool(s.get("fixed", false)):
			_bar(t, [grip + Vector3(-k * 0.06, 0, -0.012), grip + Vector3(-k * 0.045, -0.008, -0.055), grip + Vector3(k * 0.045, -0.01, -0.05)], 0.0045, ALLOY)
		if not bicycle and look != "kick" and look != "super" and not look in DIRTY and not (look == "police"):
			_bar(t, [grip + Vector3(-k * 0.08, 0.01, 0), grip + Vector3(-k * 0.05, 0.13, -0.03)], 0.005, DARK)
			_loft(t, [[grip.z - 0.05, grip.y + 0.17, 0.035, 0.022, 0.3], [grip.z - 0.028, grip.y + 0.17, 0.055, 0.035, 0.3]], DARK, PLAIN, 0.4, Vector3(grip.x - k * 0.03, 0, 0))
			_box(t, Vector3(0.10, 0.062, 0.004), Vector3(grip.x - k * 0.03, grip.y + 0.17, grip.z - 0.024), CHROME, MIRROR, 0.03, Basis(), 0.4)
		if look == "adv" or look == "dirt" and not bool(s.get("fender", false)):
			_box(t, Vector3(0.14, 0.09, 0.02), grip + Vector3(0, -0.005, -0.075), DARK, PLAIN, 0.6, Basis(Vector3.UP, -k * 0.2), 0.4)


func _dash(t: SurfaceTool, at: Vector3, r: float, back: float) -> void:
	if low:
		return
	var turn := Basis(Vector3.RIGHT, -back - 0.35)
	_box(t, Vector3(r * 3.9, r * 2.1, 0.035), at + turn * Vector3(0, 0, -0.02), DARK, PLAIN, 0.6, turn, 0.4)
	_soft()
	var u := turn.x * r * 1.9
	var v := turn.y * r * 0.95
	var o := at + turn.z * 0.0
	_quad(t, o - u + v, o + u + v, o + u - v, o - u - v, turn.z, Color.BLACK, DIALS, 0.2, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])


# ----------------------------------------------------------------------------------------------------------- the rear end
func _rear(t: SurfaceTool) -> void:
	var axle := Vector3(0, wr, wb * 0.5)
	var apart := float(b.tires[1]) * 0.5 + (0.035 if String(b.push) != "legs" else 0.022)
	match look:
		"road", "bmx", "cargo", "mtb":
			for k: float in [-1.0, 1.0]:
				_bar(t, [pivot + Vector3(k * 0.02, -0.05, 0), axle + Vector3(k * apart * 1.5, 0, 0)], 0.009, Color.WHITE, PAINT, 0.3)
		"full":
			for k: float in [-1.0, 1.0]:
				_bar(t, [pivot + Vector3(k * 0.035, 0, 0), axle + Vector3(k * 0.045, 0.01, 0)], 0.015, Color.WHITE, PAINT, 0.3)
				_bar(t, [axle + Vector3(k * 0.045, 0.02, -0.02), pivot + Vector3(k * 0.03, 0.26, 0.06)], 0.012, Color.WHITE, PAINT, 0.3)
		"kick":
			_fender(t, axle, wr + 0.02, 0.07, -0.6, 1.5, DARK, PLAIN)
			_lamp(t, axle + Vector3(0, wr + 0.03, 0.09), 0.018, 1.0, TAIL, 0.03, DARK, PLAIN)
		"scooter":
			_loft(t, [[pivot.z - 0.12, wr + 0.03, 0.07, 0.08, 0.6], [pivot.z + 0.05, wr + 0.02, 0.07, 0.10, 0.6], [axle.z, wr, 0.05, 0.075, 0.6]], Color(0.1, 0.1, 0.105), METAL, 0.5, Vector3(-apart - 0.05, 0, 0))
		_:
			var one := look in ["super"]
			for k: float in [-1.0, 1.0]:
				var x := k * (apart + 0.012)
				_bar(t, [pivot + Vector3(k * 0.075, 0, 0), pivot.lerp(axle, 0.45) + Vector3(x, 0.03 if one else 0.0, 0), axle + Vector3(x, 0, 0)], 0.024 if look != "moped" else 0.014, ALLOY if look in ["super", "dirt", "trials", "naked"] else DARK, METAL, 0.4)
				if look in ["cruiser", "cafe", "moped", "police"]:
					_shock(t, axle + Vector3(x, 0.03, -0.05), Vector3(x, float(s.seat[1]) - 0.10, axle.z - 0.17))
			_box(t, Vector3(0.10, 0.05, 0.05), pivot + Vector3(0, 0, 0.12), DARK, METAL)
			# The chain, along the left.
			for y: float in [-0.05, 0.05]:
				_bar(t, [pivot + Vector3(-0.085, y * 0.8, -0.06), axle + Vector3(-0.085, y * 1.6, 0)], 0.006, STEEL * 0.5, METAL, 0.6)
			if not low and look in ["super", "naked", "volt"]:
				_fender(t, axle, wr + 0.02, float(b.tires[1]) * 0.9, -1.1, 0.25, DARK, PLAIN)
	if String(b.push) == "legs" and not low:
		for y: float in [-1.0, 1.0]:
			_bar(t, [crank + Vector3(0.045, y * 0.075, 0), axle + Vector3(0.045, y * 0.038, 0)], 0.003, STEEL * 0.5, METAL, 0.6)


func _shock(t: SurfaceTool, a: Vector3, c: Vector3) -> void:
	_bar(t, [a, c], 0.012, CHROME, METAL, 0.25)
	if low:
		return
	for i in 8:
		var p := a.lerp(c, 0.18 + 0.08 * i)
		_drum(t, p, 0.024, 0.004, CHROME * 0.8)
		_bar(t, [p, p + (c - a).normalized() * 0.012], 0.023, DARK if look != "cruiser" else CHROME, METAL, 0.35)


## Both crank arms, pointing down and up, turning about x.
func _cranks(t: SurfaceTool) -> void:
	_ring(t, 0.045, 0.085 if look != "bmx" else 0.062, 0.05, STEEL * 0.6, crank)
	_drum(t, crank, 0.02, 0.10, DARK)
	for i in 5:
		var a := TAU * i / 5.0
		_bar(t, [crank + Vector3(0.045, 0, 0), crank + _spin(0.045, 0.07, a)], 0.005, DARK)
	for k: float in [-1.0, 1.0]:
		var end := crank + Vector3(k * 0.07, -k * 0.17, 0)
		_bar(t, [crank + Vector3(k * 0.055, 0, 0), end], 0.009, DARK, METAL, 0.35)
		_box(t, Vector3(0.09, 0.018, 0.075), end + Vector3(k * 0.055, 0, 0), DARK, PLAIN, 0.6)


# ------------------------------------------------------------------------------------------------------ with an engine
func _motor(t: SurfaceTool) -> void:
	var sz := float(s.seat[0])
	var sy := float(s.seat[1])
	var hz := head.z
	var paint := Color.WHITE
	var tube := 0.016 if look in ["cruiser", "cafe", "dirt", "trials"] else 0.024
	var frame := DARK if not look in ["super", "dirt"] else ALLOY * 0.8
	if look == "trials":
		frame = Color(0.35, 0.02, 0.015)
	# The frame: from the head round the engine to the pivot, and up to the seat.
	for k: float in [-1.0, 1.0]:
		var x := k * 0.10
		_bar(t, [head + Vector3(k * 0.02, -0.06, 0.03), Vector3(x * 1.15, sy - 0.16, hz + 0.32), Vector3(x, 0.48, 0.12), pivot + Vector3(x * 0.8, 0, 0)], tube * 1.3, frame, METAL, 0.45)
		_bar(t, [head + Vector3(k * 0.015, -0.16, 0.0), Vector3(x * 0.8, 0.28, hz + 0.28), Vector3(x * 0.8, 0.2, -0.02), pivot + Vector3(x * 0.8, -0.12, 0)], tube, frame, METAL, 0.45)
		_bar(t, [Vector3(x, sy - 0.18, 0.05), Vector3(x * 0.8, sy - 0.08, minf(sz + 0.32, wb * 0.5))], tube * 0.8, frame, METAL, 0.45)
		_foot(t, k)
	if low:
		_box(t, Vector3(0.28, 0.34, 0.42), Vector3(0, 0.42, -0.06), DARK, METAL, 0.5)
	elif look == "volt":
		_loft(t, [[-0.30, 0.46, 0.13, 0.20, 0.8], [-0.05, 0.42, 0.15, 0.24, 0.8], [0.12, 0.44, 0.13, 0.20, 0.8]], Color(0.09, 0.092, 0.098), METAL, 0.45)
		for i in 6:
			_box(t, Vector3(0.31, 0.012, 0.32), Vector3(0, 0.30 + 0.05 * i, -0.09), DARK, METAL, 0.5)
		_drum(t, Vector3(0, 0.40, 0.17), 0.10, 0.27, ALLOY * 0.7)
	else:
		_engine_block(t)
	_rows_of_pipes(t)
	match look:
		"super": _super(t, paint)
		"naked", "volt": _naked(t, paint)
		"cruiser", "police": _cruiser(t, paint)
		"cafe": _cafe(t, paint)
		"adv": _adventure(t, paint)
		_: _dirt(t, paint)


func _foot(t: SurfaceTool, k: float) -> void:
	var p := Vector3(k * float(s.pegs[2]), float(s.pegs[1]) - 0.03, float(s.pegs[0]))
	if look == "police" or look == "cruiser" and not low:
		_box(t, Vector3(0.11, 0.018, 0.27), p + Vector3(0, -0.01, -0.02), DARK, PLAIN, 0.8, Basis(Vector3.RIGHT, 0.12))
	_bar(t, [Vector3(k * 0.10, p.y + 0.02, p.z), p + Vector3(k * 0.03, 0, 0)], 0.010, ALLOY if look != "dirt" else STEEL)
	if not low:
		_bar(t, [Vector3(k * 0.13, p.y - 0.01, p.z + 0.02), Vector3(k * 0.15, p.y + 0.03 * k, p.z - 0.15)], 0.006, ALLOY)


func _engine_block(t: SurfaceTool) -> void:
	var case := Color(0.16, 0.16, 0.165) if look != "cruiser" else CHROME * 0.7
	_loft(t, [[-0.20, 0.36, 0.13, 0.09, 0.6], [-0.08, 0.33, 0.17, 0.13, 0.6], [0.10, 0.36, 0.16, 0.12, 0.6], [0.18, 0.38, 0.11, 0.08, 0.6]], case, METAL, 0.42)
	for k: float in [-1.0, 1.0]:
		_drum(t, Vector3(k * 0.155, 0.345, -0.05), 0.085, 0.05, case * 1.2, METAL, 0.3)
		_drum(t, Vector3(k * 0.145, 0.375, 0.09), 0.06, 0.05, case * 1.1, METAL, 0.35)
	var many := 1
	if look in ["super", "naked"]:
		many = 4 if look == "super" else 2
	elif look in ["cafe", "adv"]:
		many = 2
	if look in ["cruiser", "police"]:       # a big V
		for a: float in [-0.42, 0.40]:
			_finned(t, Vector3(0, 0.42, -0.04), a, 0.085, 0.27)
		_drum(t, Vector3(0.12, 0.52, -0.03), 0.07, 0.07, CHROME, METAL, 0.15)
		return
	var wide := 0.075 if many == 1 else (0.13 if many == 2 else 0.17)
	var turn := Basis(Vector3.RIGHT, 0.38 if look in ["super", "naked"] else 0.12)
	var foot_ := Vector3(0, 0.44, -0.08)
	for i in 7:
		_box(t, Vector3(wide * 2.0 + (0.03 if i % 2 == 0 else 0.0), 0.022, 0.19), foot_ + turn * Vector3(0, 0.02 + 0.025 * i, 0), case, METAL, 0.45, turn, 0.2)
	_box(t, Vector3(wide * 2.0 + 0.02, 0.085, 0.20), foot_ + turn * Vector3(0, 0.23, 0), case * 1.25, METAL, 0.35, turn, 0.3)


func _finned(t: SurfaceTool, at: Vector3, a: float, r: float, long: float) -> void:
	var turn := Basis(Vector3.RIGHT, -a)
	for i in 10:
		var y := 0.05 + i * long * 0.075
		_bar(t, [at + turn * Vector3(0, y, 0), at + turn * Vector3(0, y + 0.010, 0)], r * 1.12, CHROME * 0.55, METAL, 0.35)
	_bar(t, [at, at + turn * Vector3(0, long * 0.8, 0)], r * 0.8, DARK, METAL, 0.5)
	_box(t, Vector3(r * 1.9, 0.07, r * 2.1), at + turn * Vector3(0, long * 0.92, 0), CHROME, METAL, 0.18, turn, 0.4)


func _rows_of_pipes(t: SurfaceTool) -> void:
	var dull := Color(0.26, 0.23, 0.20)
	match look:
		"volt": return
		"super", "naked":
			for x: float in ([-0.10, -0.035, 0.035, 0.10] if look == "super" else [-0.05, 0.05]):
				_bar(t, [Vector3(x, 0.60, -0.23), Vector3(x, 0.48, -0.31), Vector3(x * 0.8, 0.24, -0.24), Vector3(x * 0.3, 0.17, -0.02)], 0.018, dull, METAL, 0.35)
			_bar(t, [Vector3(0, 0.17, -0.02), Vector3(0.08, 0.20, 0.22), Vector3(0.15, 0.31, 0.38)], 0.027, dull, METAL, 0.35)
			_bar(t, [Vector3(0.15, 0.31, 0.38), Vector3(0.175, 0.47, 0.72)], 0.05, DARK if look == "naked" else ALLOY * 0.7, METAL, 0.3, 0.056)
		"cruiser", "police":
			for y: float in [0.27, 0.36]:
				_bar(t, [Vector3(0.10, 0.58, -0.16 if y > 0.3 else 0.08), Vector3(0.17, y + 0.10, -0.24 if y > 0.3 else 0.02), Vector3(0.18, y, 0.0 if y > 0.3 else 0.12), Vector3(0.18, y, 0.42)], 0.023, CHROME, METAL, 0.12)
				_bar(t, [Vector3(0.18, y, 0.40), Vector3(0.185, y + 0.02, 1.0)], 0.041, CHROME, METAL, 0.12, 0.047)
		"cafe":
			for k: float in [-1.0, 1.0]:
				_bar(t, [Vector3(k * 0.07, 0.60, -0.2), Vector3(k * 0.10, 0.50, -0.31), Vector3(k * 0.15, 0.30, -0.24), Vector3(k * 0.17, 0.24, 0.0), Vector3(k * 0.175, 0.26, 0.28)], 0.02, CHROME, METAL, 0.14)
				_bar(t, [Vector3(k * 0.175, 0.26, 0.26), Vector3(k * 0.18, 0.28, 0.42), Vector3(k * 0.185, 0.31, 0.86)], 0.036, CHROME, METAL, 0.14, 0.05)
		_:
			var y1 := float(s.seat[1]) - 0.14
			_bar(t, [Vector3(0.03, 0.60, -0.19), Vector3(0.05, 0.50, -0.28), Vector3(0.14, 0.44, -0.20), Vector3(0.155, 0.56, 0.08), Vector3(0.15, y1, 0.32)], 0.021, dull, METAL, 0.35)
			_bar(t, [Vector3(0.15, y1, 0.32), Vector3(0.145, y1 + 0.09, 0.74)], 0.043, ALLOY * 0.8, METAL, 0.35)


## A tank and what one sits on. tank: from z0 to z1, its top at y.
func _tank(t: SurfaceTool, z0: float, z1: float, y: float, w: float, h: float, paint: Color) -> void:
	var l := z1 - z0
	_loft(t, [[z0, y - h * 0.62, w * 0.5, h * 0.36, 0.4], [z0 + l * 0.12, y - h * 0.5, w * 0.86, h * 0.48, 0.45], [z0 + l * 0.42, y - h * 0.48, w, h * 0.5, 0.45], [z0 + l * 0.75, y - h * 0.58, w * 0.72, h * 0.42, 0.4], [z1, y - h * 0.76, w * 0.46, h * 0.24, 0.4]], paint, PAINT, 0.25)
	if not low:
		_drum(t, Vector3(0, y - 0.005, z0 + l * 0.36), 0.001, 0.001, STEEL)
		_bar(t, [Vector3(0, y - 0.01, z0 + l * 0.36), Vector3(0, y + 0.006, z0 + l * 0.36)], 0.028, CHROME, METAL, 0.2)


func _tail(t: SurfaceTool, at: Vector3, plate: Vector3) -> void:
	_box(t, Vector3(0.11, 0.035, 0.03), at, RED, TAIL, 0.2, Basis(), 0.4)
	if low:
		return
	_box(t, Vector3(0.18, 0.12, 0.006), plate, Color(0.55, 0.56, 0.55), PLAIN, 0.5, Basis(Vector3.RIGHT, -0.35))
	_bar(t, [at + Vector3(0, -0.03, -0.04), plate], 0.008, DARK, PLAIN)
	_signals(t, plate + Vector3(0, 0.10, -0.02), 0.05, 0.06)


func _super(t: SurfaceTool, paint: Color) -> void:
	_tank(t, -0.24, 0.16, 0.88, 0.17, 0.27, paint)
	# The nose, the bubble and the sides down to the belly.
	_loft(t, [[-0.80, 0.80, 0.045, 0.035, 0.4], [-0.70, 0.83, 0.13, 0.09, 0.5], [-0.55, 0.85, 0.19, 0.12, 0.5], [-0.38, 0.84, 0.21, 0.13, 0.4], [-0.24, 0.80, 0.19, 0.08, 0.4]], paint, PAINT, 0.22)
	_loft(t, [[-0.66, 0.93, 0.07, 0.012, 0.2], [-0.52, 1.0, 0.13, 0.05, 0.2], [-0.40, 1.03, 0.15, 0.055, 0.2]], SMOKE, PLAIN, 0.06)
	for k: float in [-1.0, 1.0]:
		var x := func(u: float) -> float: return k * u
		_soft()
		var rows := [[-0.64, 0.80, 0.68, 0.18, 0.15], [-0.52, 0.80, 0.50, 0.215, 0.17], [-0.36, 0.79, 0.36, 0.245, 0.16], [-0.18, 0.72, 0.40, 0.24, 0.17], [0.02, 0.62, 0.48, 0.21, 0.17], [0.16, 0.54, 0.52, 0.18, 0.165]]
		for i in rows.size() - 1:
			var a: Array = rows[i]
			var c: Array = rows[i + 1]
			for h: Array in [[0.0, 0.5], [0.5, 1.0]]:
				var p := func(r: Array, u: float) -> Vector3: return Vector3(x.call(lerpf(r[3], r[4], u * u)), lerpf(r[1], r[2], u), r[0])
				var out := Vector3(k, -0.2 if float(h[0]) > 0.0 else 0.1, -0.15 if i == 0 else 0.0)
				_quad(t, p.call(a, h[0]), p.call(a, h[1]), p.call(c, h[1]), p.call(c, h[0]), out, paint, PAINT if float(h[0]) == 0.0 else STRIPE, 0.22)
		if not low:
			_box(t, Vector3(0.085, 0.032, 0.03), Vector3(k * 0.075, 0.815, -0.745), LAMP, HEAD, 0.08, Basis(Vector3.UP, k * -0.45) * Basis(Vector3.RIGHT, -0.4), 0.4)
			_bar(t, [Vector3(k * 0.15, 0.95, -0.52), Vector3(k * 0.25, 1.02, -0.55)], 0.008, DARK, PLAIN)
			_box(t, Vector3(0.11, 0.06, 0.03), Vector3(k * 0.30, 1.03, -0.55), DARK, PLAIN, 0.4, Basis(), 0.4)
			_box(t, Vector3(0.095, 0.05, 0.004), Vector3(k * 0.30, 1.03, -0.532), CHROME, MIRROR, 0.03)
	if low:
		_box(t, Vector3(0.16, 0.05, 0.03), Vector3(0, 0.815, -0.75), LAMP, HEAD, 0.08)
	_loft(t, [[-0.40, 0.25, 0.10, 0.05, 0.6], [-0.26, 0.22, 0.155, 0.085, 0.6], [0.05, 0.20, 0.15, 0.065, 0.6], [0.24, 0.20, 0.09, 0.03, 0.5]], paint, PAINT, 0.22)
	_loft(t, [[0.10, 0.785, 0.10, 0.035, 0.4], [0.26, 0.80, 0.14, 0.035, 0.5], [0.42, 0.83, 0.12, 0.035, 0.5]], VINYL, PLAIN, 0.75)
	_loft(t, [[0.12, 0.72, 0.12, 0.05, 0.4], [0.40, 0.80, 0.13, 0.065, 0.5], [0.66, 0.89, 0.09, 0.05, 0.5], [0.86, 0.95, 0.035, 0.018, 0.5]], paint, PAINT, 0.22)
	_loft(t, [[0.44, 0.885, 0.09, 0.022, 0.4], [0.62, 0.945, 0.07, 0.018, 0.4]], VINYL, PLAIN, 0.75)
	_tail(t, Vector3(0, 0.915, 0.85), Vector3(0, 0.70, 0.93))
	_dash(t, Vector3(0, 0.93, -0.50), 0.06, 0.5)


func _naked(t: SurfaceTool, paint: Color) -> void:
	var sy := float(s.seat[1])
	_tank(t, -0.30, 0.12, sy + 0.17, 0.18, 0.28, paint)
	for k: float in [-1.0, 1.0]:       # scoops beside the radiator
		_loft(t, [[-0.42, 0.74, 0.03, 0.09, 0.5], [-0.24, 0.72, 0.045, 0.12, 0.5], [-0.02, 0.70, 0.02, 0.07, 0.5]], paint if look == "naked" else DARK, PAINT if look == "naked" else PLAIN, 0.3, Vector3(k * 0.17, 0, 0))
	_box(t, Vector3(0.30, 0.26, 0.04), Vector3(0, 0.56, -0.36), DARK, PLAIN, 0.7, Basis(Vector3.RIGHT, 0.2))
	_loft(t, [[0.04, sy - 0.03, 0.11, 0.04, 0.5], [0.24, sy - 0.025, 0.15, 0.045, 0.5], [0.45, sy + 0.01, 0.12, 0.045, 0.5], [0.68, sy + 0.07, 0.08, 0.035, 0.5]], VINYL, PLAIN, 0.8)
	_loft(t, [[0.16, sy - 0.10, 0.11, 0.05, 0.5], [0.48, sy - 0.05, 0.12, 0.05, 0.5], [0.78, sy + 0.035, 0.05, 0.03, 0.5]], paint, PAINT, 0.25)
	_tail(t, Vector3(0, sy + 0.03, 0.795), Vector3(0, sy - 0.12, 0.88))


func _cruiser(t: SurfaceTool, paint: Color) -> void:
	var sy := float(s.seat[1])
	var sz := float(s.seat[0])
	_tank(t, head.z + 0.10, sz - 0.14, sy + 0.23, 0.17, 0.24, paint)
	_loft(t, [[sz - 0.20, sy + 0.0, 0.10, 0.05, 0.5], [sz, sy - 0.03, 0.19, 0.05, 0.5], [sz + 0.16, sy + 0.02, 0.17, 0.06, 0.5]], VINYL, PLAIN, 0.8)
	_loft(t, [[sz + 0.15, sy + 0.03, 0.11, 0.04, 0.5], [sz + 0.42, sy + 0.06, 0.12, 0.04, 0.5]], VINYL, PLAIN, 0.8)
	var axle := Vector3(0, wr, wb * 0.5)
	_fender(t, axle, wr + 0.05, float(b.tires[1]) + 0.07, -0.9, 1.35, paint)
	_loft(t, [[0.02, 0.56, 0.02, 0.10, 0.5], [0.20, 0.58, 0.03, 0.12, 0.5], [0.34, 0.58, 0.01, 0.08, 0.5]], paint, PAINT, 0.25, Vector3(-0.15, 0, 0))
	_tail(t, axle + Vector3(0, 0.30, wr + 0.0), axle + Vector3(0, 0.17, wr + 0.10))
	if look != "police":
		if not low:
			for k: float in [-1.0, 1.0]:
				_bar(t, [Vector3(k * 0.13, sy - 0.02, sz + 0.2), Vector3(k * 0.13, sy + 0.10, axle.z + 0.12), Vector3(k * 0.10, sy + 0.38, axle.z + 0.2), Vector3(0, sy + 0.40, axle.z + 0.2)], 0.009, CHROME, METAL, 0.15)
			_box(t, Vector3(0.24, 0.18, 0.05), Vector3(0, sy + 0.24, axle.z + 0.15), VINYL, PLAIN, 0.8, Basis(Vector3.RIGHT, 0.2), 0.4)
		return
	# A fairing with a screen, crash bars, bags and the box with the radio.
	_loft(t, [[-0.86, 0.94, 0.20, 0.10, 0.5], [-0.72, 0.98, 0.33, 0.17, 0.5], [-0.60, 0.98, 0.36, 0.17, 0.5]], paint, PAINT, 0.25)
	_lamp(t, Vector3(0, 0.95, -0.88), 0.09, -1.0, HEAD, 0.08)
	_quad(t, Vector3(-0.26, 1.12, -0.74), Vector3(0.26, 1.12, -0.74), Vector3(0.20, 1.42, -0.58), Vector3(-0.20, 1.42, -0.58), Vector3(0, 0.4, -1), SMOKE, PLAIN, 0.05)
	_dash(t, Vector3(0, 1.08, -0.58), 0.08, 0.3)
	for k: float in [-1.0, 1.0]:
		_loft(t, [[0.56, 0.62, 0.09, 0.13, 0.8], [0.70, 0.62, 0.115, 0.17, 0.8], [1.14, 0.62, 0.115, 0.17, 0.8], [1.22, 0.62, 0.09, 0.14, 0.8]], paint, STRIPE, 0.25, Vector3(k * 0.33, 0, 0))
		_bar(t, [Vector3(k * 0.10, 0.62, -0.42), Vector3(k * 0.40, 0.55, -0.44), Vector3(k * 0.40, 0.32, -0.40), Vector3(k * 0.10, 0.26, -0.34)], 0.016, CHROME, METAL, 0.15)
		_box(t, Vector3(0.06, 0.045, 0.05), Vector3(k * 0.30, 0.86, -0.80), Color(0.5, 0.01, 0.01) if k < 0.0 else Color(0.01, 0.03, 0.5), PLAIN, 0.2, Basis(), 0.4)
	_loft(t, [[0.80, 0.92, 0.16, 0.09, 0.8], [1.20, 0.92, 0.16, 0.09, 0.8]], paint, PAINT, 0.25)
	_bar(t, [Vector3(0.15, 0.9, 1.15), Vector3(0.15, 1.34, 1.15)], 0.012, DARK, PLAIN)


func _cafe(t: SurfaceTool, paint: Color) -> void:
	var sy := float(s.seat[1])
	_tank(t, -0.33, 0.13, sy + 0.17, 0.145, 0.24, paint)
	_loft(t, [[0.10, sy - 0.035, 0.10, 0.035, 0.6], [0.30, sy - 0.03, 0.125, 0.04, 0.6], [0.50, sy - 0.02, 0.12, 0.045, 0.6]], BROWN, PLAIN, 0.75)
	_loft(t, [[0.42, sy - 0.01, 0.12, 0.07, 0.4], [0.58, sy + 0.02, 0.115, 0.085, 0.3], [0.72, sy + 0.01, 0.06, 0.05, 0.2]], paint, PAINT, 0.25)
	for k: float in [-1.0, 1.0]:
		_loft(t, [[0.04, 0.60, 0.012, 0.07, 0.4], [0.16, 0.60, 0.02, 0.10, 0.4], [0.28, 0.61, 0.012, 0.06, 0.4]], paint, PAINT, 0.25, Vector3(k * 0.135, 0, 0))
	_fender(t, Vector3(0, wr, wb * 0.5), wr + 0.035, float(b.tires[1]) + 0.03, -0.3, 1.0, CHROME * 0.8, METAL)
	_lamp(t, Vector3(0, sy + 0.0, 0.74), 0.034, 1.0, TAIL, 0.04)
	if not low:
		_box(t, Vector3(0.18, 0.12, 0.006), Vector3(0, wr + 0.32, 0.98), Color(0.55, 0.56, 0.55), PLAIN, 0.5, Basis(Vector3.RIGHT, -0.5))
		_signals(t, Vector3(0, sy - 0.06, 0.70), 0.06, 0.06)


func _adventure(t: SurfaceTool, paint: Color) -> void:
	var sy := float(s.seat[1])
	_tank(t, -0.34, 0.10, sy + 0.20, 0.21, 0.36, paint)
	_loft(t, [[-0.98, 0.93, 0.025, 0.012, 0.4], [-0.78, 0.95, 0.09, 0.02, 0.4], [-0.58, 0.97, 0.12, 0.04, 0.4]], paint, PAINT, 0.3)      # the beak
	_loft(t, [[-0.70, 1.06, 0.08, 0.07, 0.6], [-0.60, 1.08, 0.13, 0.10, 0.6], [-0.44, 1.05, 0.14, 0.09, 0.5]], DARK, PLAIN, 0.5)
	for k: float in [-1.0, 1.0]:
		_lamp(t, Vector3(k * 0.055, 1.06, -0.70), 0.042, -1.0, HEAD, 0.05, DARK, PLAIN)
		_bar(t, [Vector3(k * 0.12, 0.74, -0.40), Vector3(k * 0.27, 0.62, -0.38), Vector3(k * 0.26, 0.36, -0.30), Vector3(k * 0.10, 0.24, -0.20)], 0.013, STEEL, METAL)
		if not low:
			_box(t, Vector3(0.22, 0.30, 0.42), Vector3(k * 0.30, 0.74, 0.66), ALLOY * 0.8, METAL, 0.45, Basis(), 0.12)
			_box(t, Vector3(0.225, 0.02, 0.425), Vector3(k * 0.30, 0.85, 0.66), DARK, PLAIN, 0.6)
	if low:
		_box(t, Vector3(0.80, 0.30, 0.42), Vector3(0, 0.74, 0.66), ALLOY * 0.8, METAL, 0.45)
	_quad(t, Vector3(-0.14, 1.14, -0.62), Vector3(0.14, 1.14, -0.62), Vector3(0.11, 1.42, -0.48), Vector3(-0.11, 1.42, -0.48), Vector3(0, 0.4, -1), SMOKE, PLAIN, 0.05)
	_dash(t, Vector3(0, 1.10, -0.44), 0.06, 0.2)
	_loft(t, [[-0.02, sy - 0.03, 0.12, 0.045, 0.5], [0.20, sy - 0.02, 0.17, 0.05, 0.5], [0.40, sy + 0.03, 0.15, 0.06, 0.5], [0.66, sy + 0.05, 0.12, 0.05, 0.5]], VINYL, PLAIN, 0.8)
	_box(t, Vector3(0.24, 0.018, 0.26), Vector3(0, sy + 0.04, 0.80), DARK, PLAIN, 0.7)
	_tail(t, Vector3(0, sy - 0.02, 0.93), Vector3(0, sy - 0.18, 0.99))


func _dirt(t: SurfaceTool, paint: Color) -> void:
	var sy := float(s.seat[1])
	if look == "trials":               # hardly anything on it
		_loft(t, [[-0.28, 0.86, 0.05, 0.05, 0.4], [-0.05, 0.76, 0.07, 0.05, 0.4], [0.22, 0.68, 0.06, 0.03, 0.4], [0.52, 0.72, 0.07, 0.015, 0.4], [0.80, 0.80, 0.06, 0.008, 0.4]], paint, PAINT, 0.3)
		_box(t, Vector3(0.06, 0.03, 0.02), Vector3(0, 0.78, 0.80), RED, TAIL, 0.2)
		return
	_tank(t, -0.26, 0.02, sy + 0.10, 0.12, 0.22, paint)
	for k: float in [-1.0, 1.0]:       # shrouds and side plates
		_soft()
		_quad(t, Vector3(k * 0.13, sy + 0.05, -0.26), Vector3(k * 0.22, sy - 0.02, -0.42), Vector3(k * 0.20, sy - 0.30, -0.26), Vector3(k * 0.12, sy - 0.20, 0.02), Vector3(k, 0.1, 0), paint, PAINT, 0.3)
		_quad(t, Vector3(k * 0.11, sy - 0.04, 0.18), Vector3(k * 0.13, sy - 0.24, 0.20), Vector3(k * 0.10, sy - 0.10, 0.62), Vector3(k * 0.07, sy - 0.02, 0.60), Vector3(k, 0, 0), Color(0.55, 0.55, 0.53), PLAIN, 0.4)
	_loft(t, [[-0.16, sy + 0.05, 0.075, 0.04, 0.6], [0.10, sy - 0.015, 0.10, 0.045, 0.6], [0.40, sy - 0.0, 0.10, 0.045, 0.6], [0.62, sy + 0.04, 0.07, 0.03, 0.6]], VINYL, PLAIN, 0.85)
	_loft(t, [[0.40, sy - 0.05, 0.08, 0.016, 0.5], [0.70, sy + 0.01, 0.10, 0.012, 0.5], [0.98, sy + 0.05, 0.075, 0.008, 0.5]], paint, PAINT, 0.3)
	_tail(t, Vector3(0, sy + 0.015, 0.90), Vector3(0, sy - 0.14, 0.94))


# ------------------------------------------------------------------------------------------- where the feet stand in front
func _step_through(t: SurfaceTool) -> void:
	var sy := float(s.seat[1])
	var sz := float(s.seat[0])
	var paint := Color.WHITE
	if look == "scooter":
		# Shield, floor, and the body over the engine.
		var low_y := 0.31
		_loft(t, [[-0.52, 0.72, 0.19, 0.26, 0.7], [-0.47, 0.70, 0.21, 0.29, 0.7], [-0.41, 0.68, 0.19, 0.26, 0.7]], paint, PAINT, 0.25)
		_box(t, Vector3(0.34, 0.05, 0.42), Vector3(0, low_y, -0.20), DARK, PLAIN, 0.8, Basis(), 0.3)
		_loft(t, [[-0.44, 0.34, 0.19, 0.06, 0.6], [-0.20, 0.28, 0.17, 0.045, 0.6], [0.02, 0.30, 0.15, 0.06, 0.6]], paint, PAINT, 0.25)
		_loft(t, [[-0.01, 0.50, 0.12, 0.19, 0.5], [0.12, 0.54, 0.17, 0.20, 0.5], [0.40, 0.58, 0.19, 0.17, 0.5], [0.68, 0.63, 0.13, 0.12, 0.4], [0.82, 0.67, 0.05, 0.05, 0.3]], paint, PAINT, 0.25)
		_loft(t, [[-0.02, sy - 0.03, 0.12, 0.045, 0.5], [sz, sy - 0.03, 0.17, 0.05, 0.5], [0.52, sy + 0.0, 0.15, 0.05, 0.5], [0.70, sy + 0.01, 0.10, 0.035, 0.5]], VINYL, PLAIN, 0.8)
		_loft(t, [[-0.62, 0.99, 0.08, 0.05, 0.5], [-0.50, 1.01, 0.15, 0.07, 0.5], [-0.38, 1.0, 0.12, 0.05, 0.5]], paint, PAINT, 0.25)
		_lamp(t, Vector3(0, 0.99, -0.61), 0.055, -1.0, HEAD, 0.05)
		_dash(t, Vector3(0, 1.06, -0.42), 0.05, 0.4)
		_signals(t, Vector3(0, 0.80, -0.53), 0.10, 0.0)
		_bar(t, [Vector3(0.14, 0.27, 0.30), Vector3(0.19, 0.30, 0.42)], 0.02, DARK)
		_bar(t, [Vector3(0.19, 0.30, 0.42), Vector3(0.20, 0.36, 0.80)], 0.05, DARK, METAL, 0.5)
		_shock(t, Vector3(-0.13, wr + 0.05, wb * 0.5 - 0.03), Vector3(-0.13, 0.55, 0.52))
		_tail(t, Vector3(0, 0.67, 0.835), Vector3(0, 0.50, 0.90))
		_bar(t, [Vector3(-0.13, sy + 0.0, 0.60), Vector3(-0.12, sy + 0.05, 0.80), Vector3(0.12, sy + 0.05, 0.80), Vector3(0.13, sy + 0.0, 0.60)], 0.010, CHROME, METAL, 0.2)
		return
	# The moped: one fat tube, an engine the size of a loaf, pedals nobody uses.
	_bar(t, [head + Vector3(0, -0.10, 0.02), Vector3(0, 0.52, -0.18), Vector3(0, 0.45, 0.10), Vector3(0, 0.62, 0.30)], 0.05, paint, PAINT, 0.3)
	_loft(t, [[-0.32, 0.66, 0.05, 0.05, 0.3], [-0.16, 0.60, 0.085, 0.10, 0.4], [0.06, 0.54, 0.06, 0.07, 0.3]], paint, PAINT, 0.3)
	_loft(t, [[-0.12, 0.33, 0.07, 0.06, 0.6], [0.02, 0.31, 0.09, 0.08, 0.6], [0.14, 0.33, 0.06, 0.06, 0.6]], Color(0.2, 0.2, 0.205), METAL, 0.4)
	for i in (0 if low else 6):
		_box(t, Vector3(0.12, 0.10, 0.010), Vector3(0, 0.33, -0.15 - 0.018 * i), Color(0.24, 0.24, 0.245), METAL, 0.4)
	_bar(t, [Vector3(0.03, 0.27, -0.16), Vector3(0.09, 0.20, -0.04), Vector3(0.11, 0.22, 0.24)], 0.013, CHROME, METAL, 0.2)
	_bar(t, [Vector3(0.11, 0.22, 0.24), Vector3(0.12, 0.25, 0.64)], 0.028, CHROME, METAL, 0.2)
	_bar(t, [Vector3(0, 0.55, 0.26), Vector3(0, sy - 0.05, sz + 0.02)], 0.016, CHROME, METAL, 0.2)
	_loft(t, [[sz - 0.17, sy - 0.0, 0.035, 0.03, 0.3], [sz - 0.02, sy - 0.01, 0.10, 0.04, 0.4], [sz + 0.10, sy + 0.0, 0.13, 0.045, 0.4]], VINYL, PLAIN, 0.8)
	_fender(t, Vector3(0, wr, wb * 0.5), wr + 0.03, float(b.tires[1]) + 0.04, -1.0, 1.3, paint)
	for k: float in [-1.0, 1.0]:
		_bar(t, [Vector3(k * 0.07, 0.50, 0.22), Vector3(k * 0.09, 0.62, 0.42), Vector3(k * 0.09, 0.66, 0.78)], 0.011, CHROME * 0.7, METAL, 0.3)
		_bar(t, [Vector3(k * 0.06, 0.30, -0.04), Vector3(k * 0.17, 0.30, -0.04)], 0.009, STEEL)
		_box(t, Vector3(0.08, 0.025, 0.09), Vector3(k * 0.18, 0.295, -0.04), VINYL, PLAIN, 0.9)
	_box(t, Vector3(0.18, 0.014, 0.28), Vector3(0, 0.675, 0.64), CHROME * 0.6, METAL, 0.3)
	_tail(t, Vector3(0, wr + 0.27, 0.93), Vector3(0, wr + 0.14, 0.95))


# ---------------------------------------------------------------------------------------------------------- with pedals
func _pedal_frame(t: SurfaceTool) -> void:
	var paint := Color.WHITE
	var sz := float(s.seat[0])
	var sy := float(s.seat[1])
	var r := 0.017 if look in ["road", "bmx"] else 0.021
	var top := _on_axis(head.y - 0.04)
	var low_ := _on_axis(minf(head.y - 0.16, wf * 2.0 + 0.12))
	var post := crank.lerp(Vector3(0, sy, sz), 0.72 if look != "bmx" else 0.62)
	if look in ["mtb", "full"]:
		post = crank.lerp(Vector3(0, sy, sz), 0.60)
	_bar(t, [low_, top], r * 1.35, paint, PAINT, 0.3)
	_bar(t, [low_ + axis * 0.03, crank], r * 1.35, paint, PAINT, 0.3)
	_bar(t, [top - axis * 0.03, post], r * (1.0 if look != "cargo" else 1.4), paint, PAINT, 0.3)
	_bar(t, [crank, post], r, paint, PAINT, 0.3)
	_bar(t, [post - (post - crank).normalized() * 0.02, Vector3(0, sy - 0.05, sz)], r * 0.75, DARK, METAL, 0.3)
	_drum(t, crank, 0.026, 0.075, paint, PAINT, 0.3)
	var axle := Vector3(0, wr, wb * 0.5)
	if look != "full":
		for k: float in [-1.0, 1.0]:
			_bar(t, [post + Vector3(k * 0.012, -0.01, 0), axle + Vector3(k * 0.04, 0, 0)], 0.0085, paint, PAINT, 0.3)
	else:
		_bar(t, [crank.lerp(post, 0.55) + Vector3(0, 0.02, -0.14), crank.lerp(post, 0.60) + Vector3(0, 0.02, 0.06)], 0.022, DARK, METAL, 0.3)
	# The saddle.
	var wide := 0.068 if look in ["road", "bmx", "mtb", "full"] else 0.11
	_loft(t, [[sz - 0.15, sy - 0.012, 0.016, 0.014, 0.3], [sz - 0.03, sy - 0.015, 0.028, 0.017, 0.3], [sz + 0.07, sy - 0.012, wide, 0.022, 0.3], [sz + 0.12, sy - 0.01, wide * 0.9, 0.018, 0.3]], VINYL if look != "cargo" else BROWN, PLAIN, 0.7)
	if look != "bmx":
		_lamp(t, Vector3(0, sy - 0.12, sz + 0.05), 0.017, 1.0, TAIL, 0.025, DARK, PLAIN)
	if look == "cargo":
		_fender(t, axle, wr + 0.025, 0.08, -1.0, 1.5, DARK, PLAIN)
		_loft(t, [[0.36, 0.74, 0.14, 0.018, 0.9], [1.14, 0.74, 0.14, 0.018, 0.9]], Color(0.12, 0.06, 0.025), PLAIN, 0.7)
		for k: float in [-1.0, 1.0]:
			_bar(t, [Vector3(k * 0.13, 0.73, 0.40), axle + Vector3(k * 0.07, 0, 0), Vector3(k * 0.13, 0.73, 1.08)], 0.010, paint, PAINT, 0.3)
			_loft(t, [[0.44, 0.54, 0.06, 0.15, 0.8], [0.58, 0.53, 0.09, 0.17, 0.8], [1.02, 0.53, 0.09, 0.17, 0.8], [1.12, 0.54, 0.06, 0.15, 0.8]], Color(0.05, 0.055, 0.06), PLAIN, 0.85, Vector3(k * 0.22, 0, 0))
		_box(t, Vector3(0.075, 0.11, 0.36), crank.lerp(low_, 0.5) + Vector3(0, 0.09, 0.0), DARK, PLAIN, 0.4, Basis(Vector3.RIGHT, atan2(low_.y - crank.y, crank.z - low_.z)), 0.3)
	elif look == "road" and not low and not bool(s.get("fixed", false)):
		_bar(t, [crank.lerp(low_, 0.35) + Vector3(0, 0.05, 0.02), crank.lerp(low_, 0.62) + Vector3(0, 0.05, 0.02)], 0.034, Color(0.5, 0.5, 0.52), PLAIN, 0.4)


func _deck_board(t: SurfaceTool) -> void:
	var y := float(s.pegs[1])
	_loft(t, [[-0.34, y - 0.02, 0.06, 0.03, 0.8], [-0.24, y - 0.035, 0.085, 0.035, 0.8], [0.26, y - 0.035, 0.085, 0.035, 0.8], [0.36, y - 0.02, 0.05, 0.03, 0.8]], Color.WHITE, PAINT, 0.35)
	_box(t, Vector3(0.15, 0.006, 0.48), Vector3(0, y + 0.003, 0.02), RUBBER, PLAIN, 0.95)
	_bar(t, [Vector3(0, y - 0.02, -0.32), _on_axis(wf + 0.17)], 0.028, DARK, METAL, 0.4)
	for k: float in [-1.0, 1.0]:
		_bar(t, [Vector3(k * 0.045, y - 0.03, 0.32), Vector3(k * 0.045, wr, wb * 0.5)], 0.013, DARK, METAL)


# ------------------------------------------------------------------------------------------------------------ from afar
## A rider for the far mesh: dark jacket, jeans, a helmet. Nobody sees more of them than that from there.
func _somebody(t: SurfaceTool) -> void:
	var stands := bool(s.get("stand", false))
	var a := deg_to_rad(tuck_) * 0.9
	var hips := Vector3(0, float(s.pegs[1]) + 0.86 if stands else float(s.seat[1]) + 0.10, float(s.seat[0]) - 0.02)
	var up := Vector3(0, cos(a), -sin(a))
	var neck := hips + up * 0.52
	var jacket := Color(0.03, 0.032, 0.04)
	var jeans := Color(0.03, 0.045, 0.09)
	_bar(t, [hips - up * 0.05, hips + up * 0.25, neck], 0.15, jacket, PLAIN, 0.8, 0.13)
	_bar(t, [neck + up * 0.02, neck + Vector3(0, 0.12, -0.02), neck + Vector3(0, 0.27, -0.03)], 0.105, Color(0.08, 0.08, 0.085), PLAIN, 0.2, 0.115)
	for k: float in [-1.0, 1.0]:
		var hand := Vector3(k * float(s.bars[2]), float(s.bars[1]), float(s.bars[0]))
		var shoulder := neck + Vector3(k * 0.17, -0.06, 0)
		_bar(t, [shoulder, shoulder.lerp(hand, 0.5) + Vector3(k * 0.06, -0.06, 0.03), hand], 0.05, jacket, PLAIN, 0.8)
		var peg := Vector3(k * float(s.pegs[2]), float(s.pegs[1]), float(s.pegs[0]))
		var hip := hips + Vector3(k * 0.09, 0, 0)
		var knee := hip.lerp(peg, 0.5) + (Vector3(k * 0.06, 0.10, -0.24) if not stands else Vector3(0, 0, -0.02))
		_bar(t, [hip, knee, peg], 0.07, jeans, PLAIN, 0.8)
