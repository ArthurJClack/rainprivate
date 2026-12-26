extends "res://src/view/bike_mesh.gd"
## Boats built from their row in data/boats.json: one shell, its lines from src/vehicles/boat/boat.gd (plan() and rail()), so
## what is seen is what floats. Cut into what moves by itself: body, glass, outboard, propeller, oar, fenders. Same materials as
## the cars' (car_mesh.gd). docs/systems/skiffs.md
##
## Worked out in m above the keel, minus z forward. t runs along the hull, 0 the bow .. 1 the stern.

const Boat := preload("res://src/vehicles/boat/boat.gd")
const Fitted := preload("res://src/render/kit_models.gd")      # assets/helm: what it is fitted out with, close by
const Lander := preload("res://src/view/lander_mesh.gd")
const WOOD := Color(0.16, 0.075, 0.03)
const WORN := Color(0.23, 0.13, 0.065)
const GEL := Color(0.44, 0.44, 0.41)
const TIN := Color(0.33, 0.34, 0.34)
const TREAD := Color(0.17, 0.175, 0.175)
const HIDE := Color(0.36, 0.33, 0.28)
const ROPE := Color(0.32, 0.27, 0.17)
const GREEN := Color(0.01, 0.35, 0.08)
const INBOARD := 0.46                # m of an oar inside the lock
const OUTBOARD := 1.72               #   and outside

static var _boats_: Dictionary = {}
static var _girths: Dictionary = {}
static var _small_boats: Dictionary = {}

var o: Dictionary                    # the row's `boat`
var r_: Dictionary
var n0 := -2.0                       # z of the bow
var n1 := 2.0                        #   and of the stern
var deck_t := 0.0                    # as far back as the foredeck goes
var wood := false
var fitted: Array = []               # [id in assets/helm, which one, where]
var skin := 0.05                     # m the side is thick at the rail


## {body, glass, outboard, prop, oar, fenders (each or none), fitted: [[id in assets/helm, which one, where]], beside: where fenders hang, rim, motors: [where], shaft: the propeller from there,
## locks: [left, right], ramp: from its hinge, posts: where its cables come from, size}; points in the boat's own space.
static func boat_of(id_: String) -> Dictionary:
	if not _boats_.has(id_):
		_boats_[id_] = new()._make_boat(id_)
	return _boats_[id_]


static func far_boat(id_: String) -> ArrayMesh:
	if not _small_boats.has(id_):
		var m := new()
		m.low = true
		var p: Dictionary = m._make_boat(id_)
		var all: SurfaceTool = m._new_tool()
		all.append_from(p.body, 0, Transform3D())
		if p.has("glass"):
			all.append_from(p.glass, 0, Transform3D())
		if p.has("ramp"):
			all.append_from(p.ramp, 0, Transform3D(Basis(Vector3.RIGHT, Boat.SHUT), Vector3(0, float(m.o.floor) - m.ride, float(m.o.deck.z[0]))))
		for at: Vector3 in p.motors:
			all.append_from(p.outboard, 0, Transform3D(Basis(), at))
		if p.has("oar"):
			for i in 2:
				all.append_from(p.oar, 0, Transform3D(Basis(Vector3.UP, PI * (1 - i)), p.locks[i]))
		_small_boats[id_] = all.commit()
	return _small_boats[id_]


## How wide the hull is halfway up to the waterline and at it, as a share of the rail's: for the hole in the sea.
static func girth(id_: String) -> Vector2:
	if not _girths.has(id_):
		var m := new()
		m._lines(id_)
		var sec: Array = m._section(0.6)
		var y := m._keel_at(0.6)
		_girths[id_] = Vector2(m._out_at(sec, y + m.ride * 0.5), m._out_at(sec, y + m.ride)) / m._w(0.6)
	return _girths[id_]


## m from the middle to the side at t along it and y above the keel.
static func beam(id_: String, t: float, y: float) -> float:
	var m := new()
	m._lines(id_)
	return m._out_at(m._section(t), y)


## Where the outboards hang, in m from the middle: left to right.
static func hangs(n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append((i - (n - 1) * 0.5) * 0.66)
	return out


## One of the models of assets/helm, at a point in m above the keel. False: not there, or too far off to bother; draw it by hand.
func _fit(what: String, n: int, at: Vector3, turn: Basis = Basis()) -> bool:
	if low or Fitted.count("helm", what) == 0:
		return false
	fitted.append([what, n % Fitted.count("helm", what), Transform3D(turn, at - Vector3(0, ride, 0))])
	return true


func _lines(id_: String) -> void:
	id = id_
	r_ = Models.row(id)
	s = r_.shape
	o = r_.boat
	kind = String(r_.kind)
	ride = float(s.ride)
	half = float(s.width) * 0.5
	n0 = float(s.nose)
	n1 = float(s.back)
	wood = String(o.push) == "oars"
	skin = 0.035 if kind == "skiff" else 0.12
	deck_t = {"sculpin": 0.07, "mudhen": 0.15, "kittiwake": 0.11, "nocturne": 0.52, "shearwater": 0.30}.get(id, 0.12)


func _make_boat(id_: String) -> Dictionary:
	_lines(id_)
	var t := _new_tool()
	if kind == "lander":
		Lander.hull(self, t)
		Lander.fittings(self, t)
	else:
		_shell(t)
		_foredeck(t)
		_fittings(t)
	var g := _new_tool()
	var glazed := true
	match kind:
		"runabout": _runabout(t, g)
		"gofast": _gofast(t, g)
		"patrol": _patrol(t, g)
		"lander": Lander.helm(self, t, g)
		_:
			glazed = not wood
			if wood:
				_rower(t)
			else:
				_workboat(t, g)
	var out := {"body": _made(t), "motors": [], "size": 1.0}
	if glazed:
		out.glass = _made(g)
	if wood:
		out.oar = _oar()
		out.locks = [_oarlock(-1.0) - Vector3(0, ride, 0), _oarlock(1.0) - Vector3(0, ride, 0)]
	else:
		var each := float(o.hp) / maxf(float(o.engines), 1.0)
		var big := lerpf(0.78, 1.18, clampf((each - 40.0) / 260.0, 0.0, 1.0))
		out.size = big
		out.shaft = Vector3(0, -0.70 * big - 0.04, 0.33 * big)
		out.outboard = _outboard(big)
		out.prop = _prop(big)
		for x: float in hangs(int(o.engines)):
			out.motors.append(Vector3(x, minf(float(s.belt) - 0.06 - ride, 0.72 * big - ride + 0.06), n1 + 0.03))      # the screw just under the keel
		var rim := Models.rim(id)
		out.rim = {"mesh": _rim(float(rim[2])), "at": rim[0], "tilt": rim[1]}
	if kind == "lander":
		out.ramp = Lander.ramp(self)
		out.posts = [Lander.post(self, -1.0) - Vector3(0, ride, 0), Lander.post(self, 1.0) - Vector3(0, ride, 0)]
	if not low:
		out.fenders = _fenders_out()
		out.beside = _beside()
		out.fitted = fitted
	return out


# ------------------------------------------------------------------------------------------------------------- the hull
func _z(t: float) -> float:
	return lerpf(n0, n1, t)


func _t_at(z: float) -> float:
	return clampf((z - n0) / (n1 - n0), 0.0, 1.0)


func _w(t: float) -> float:
	return maxf(half * Boat.plan(t, kind == "lander"), 0.018)


func _top_at(t: float) -> float:
	return Boat.rail(r_, t)


func _keel_at(t: float) -> float:
	return Boat.rake(r_, t)


## Half a section, from the keel to the rail: Vector2(m out, m up).
func _section(t: float) -> Array:
	if kind == "lander":
		return Lander.section(self, t)
	var w := _w(t)
	var y0 := _keel_at(t)
	var y1 := _top_at(t)
	var chine := minf(y0 + ride * (0.45 if kind != "gofast" else 0.62), y1 - 0.12)
	var out: Array = [Vector2(0.0, y0)]
	if wood:                             # planks that lap over each other
		var n := 5
		for i in n:
			var a := float(i) / n
			var b := float(i + 1) / n
			var x := func(k: float) -> float: return w * pow(sin(clampf(k * 1.06, 0.0, 1.0) * PI * 0.5), 0.72)
			if i > 0:
				out.append(Vector2(x.call(a) + 0.013, lerpf(y0, y1, pow(a, 1.35))))
			out.append(Vector2(x.call(b), lerpf(y0, y1, pow(b, 1.35))))
		return out
	var vee := 0.30 + 0.12 * (1.0 - t)
	out.append(Vector2(w * 0.45, lerpf(y0, chine, vee + 0.12)))
	out.append(Vector2(w * 0.455 + 0.012, lerpf(y0, chine, vee + 0.10)))      # a strake
	out.append(Vector2(w * 0.84, chine))
	out.append(Vector2(w * 0.90, chine + 0.012))
	out.append(Vector2(w * 0.955, lerpf(chine, y1, 0.42)))
	out.append(Vector2(w * 0.985, lerpf(chine, y1, 0.72)))
	out.append(Vector2(w, y1))
	return out


## What a stretch between two points of the section is made of: [color, material, roughness].
func _coat_of(i: int) -> Array:
	if wood:
		return [Color.WHITE, PAINT, 0.5] if i > 1 else [Color(0.05, 0.09, 0.07), PLAIN, 0.8]
	match kind:
		"skiff":
			return [Color.WHITE, PAINT, 0.5] if i >= 4 else [TIN, METAL, 0.55]
		"runabout":
			return [[Color(0.03, 0.03, 0.032), PLAIN, 0.7], [GEL, PLAIN, 0.3], [GEL, PLAIN, 0.3], [GEL, PLAIN, 0.3], [Color.WHITE, PAINT, 0.3], [Color.WHITE, PAINT, 0.3], [GEL, PLAIN, 0.3]][mini(i, 6)]
	return [[Color(0.012, 0.012, 0.013), PLAIN, 0.6], [Color(0.012, 0.012, 0.013), PLAIN, 0.6], [Color(0.012, 0.012, 0.013), PLAIN, 0.6], [CHROME * 0.35, METAL, 0.4], [Color.WHITE, PAINT, 0.3], [CHROME * 0.45, METAL, 0.35], [Color.WHITE, PAINT, 0.3]][mini(i, 6)]


## m from the middle to the outside of the hull at that height.
func _out_at(sec: Array, y: float) -> float:
	for i in sec.size() - 1:
		var a: Vector2 = sec[i]
		var b: Vector2 = sec[i + 1]
		if y <= b.y and b.y > a.y:
			return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0))
	return (sec[-1] as Vector2).x


## [x at the rail, y of the rail, x at the floor, y of the floor] of the inside at t.
func _well(t: float) -> Array:
	var sec := _section(t)
	var y1 := _top_at(t)
	var y := clampf(maxf(float(o.floor), _keel_at(t) + 0.05), 0.0, y1 - 0.08)
	var x1 := maxf(_w(t) - skin, 0.008)
	return [x1, y1, clampf(_out_at(sec, y) - 0.03, 0.006, x1), y]


func _shell(t: SurfaceTool) -> void:
	var n := 9 if low else 22
	var at: Array = []
	for i in n + 1:                      # closer together where the bow rounds
		at.append(pow(float(i) / n, 1.45))
	var lining := [WOOD * 1.25, PLAIN, 0.65] if wood else ([TIN * 0.9, METAL, 0.6] if kind == "skiff" else [GEL * 0.92, PLAIN, 0.45])
	var sole := [WORN, PLAIN, 0.85] if wood else ([TREAD, PLAIN, 0.7] if kind == "skiff" else ([GEL * 0.62, PLAIN, 0.8] if kind == "runabout" else [Color(0.05, 0.052, 0.055), PLAIN, 0.85]))
	var edge := [WOOD * 1.7, PLAIN, 0.4] if wood else ([TIN, METAL, 0.45] if kind == "skiff" else ([GEL, PLAIN, 0.3] if kind == "runabout" else [Color.WHITE, PAINT, 0.3]))
	for k: float in [-1.0, 1.0]:
		var count := _section(0.5).size() - 1
		for i in count:
			if low and (i == 1 or i == 3) and not wood:
				continue
			if low and wood and i % 2 == 1:      # the laps
				continue
			var c := _coat_of(i if not wood else int(i * 0.5) + 1)
			_soft()
			for j in n:
				var a := _section(at[j])
				var b := _section(at[j + 1])
				var i1 := i + 1
				var i0 := i if not low or i == 0 else i - (0 if (i != 2 and i != 4 or wood) else 1)
				var mid := Vector3(k * 0.7, -0.55 if i < 2 else 0.05, -0.5 * (1.0 - smoothstep(0.0, 0.5, float(at[j]))))
				_quad(t, _pt(a[i0], k, at[j]), _pt(a[i1], k, at[j]), _pt(b[i1], k, at[j + 1]), _pt(b[i0], k, at[j + 1]), mid, c[0], c[1], c[2])
		for j in n:
			var t0 := float(at[j])
			var t1 := float(at[j + 1])
			if t1 <= deck_t:
				continue
			t0 = maxf(t0, deck_t)
			var a := _well(t0)
			var b := _well(t1)
			var z0 := _z(t0)
			var z1 := _z(t1)
			_soft()                      # the rail, the inside, the floor
			_quad(t, Vector3(k * _w(t0), a[1], z0), Vector3(k * float(a[0]), a[1], z0), Vector3(k * float(b[0]), b[1], z1), Vector3(k * _w(t1), b[1], z1), Vector3.UP, edge[0], edge[1], edge[2])
			_soft()
			_quad(t, Vector3(k * float(a[0]), a[1], z0), Vector3(k * float(a[2]), a[3], z0), Vector3(k * float(b[2]), b[3], z1), Vector3(k * float(b[0]), b[1], z1), Vector3(-k, 0.3, 0), lining[0], lining[1], lining[2])
			_soft()
			_quad(t, Vector3(0, a[3], z0), Vector3(k * float(a[2]), a[3], z0), Vector3(k * float(b[2]), b[3], z1), Vector3(0, b[3], z1), Vector3.UP, sole[0], sole[1], sole[2])
		# The transom, outside and in.
		var last := _section(1.0)
		_soft()
		for i in last.size() - 1:
			var p := _pt(last[i], k, 1.0)
			var q := _pt(last[i + 1], k, 1.0)
			_quad(t, p, q, Vector3(0, q.y, n1), Vector3(0, p.y, n1), Vector3.BACK, WOOD * 1.5 if wood else (TIN if kind == "skiff" else (GEL if kind == "runabout" else Color.WHITE)), PLAIN if wood or kind == "runabout" else (METAL if kind == "skiff" else PAINT), 0.4)
		var e := _well(1.0)
		var in_ := n1 - maxf(skin, 0.05)
		_soft()
		_quad(t, Vector3(0, e[1], in_), Vector3(k * float(e[0]), e[1], in_), Vector3(k * float(e[2]), e[3], in_), Vector3(0, e[3], in_), Vector3.FORWARD, lining[0], lining[1], lining[2])
		_soft()
		_quad(t, Vector3(0, e[1], in_), Vector3(k * float(e[0]), e[1], in_), Vector3(k * float(e[0]), e[1], n1), Vector3(0, e[1], n1), Vector3.UP, edge[0], edge[1], edge[2])
		if low:
			continue
		var rub: Array = []              # what takes the knocks from docks
		for j in range(0, n + 1):
			rub.append(Vector3(k * (_w(at[j]) + 0.006), _top_at(at[j]) - 0.035, _z(at[j])))
		_bar(t, rub, 0.022 if kind == "skiff" else 0.03, WOOD * 1.9 if wood else BLACK, PLAIN, 0.7)
	if wood and not low:                 # ribs, and a keelson down the middle
		for i in 11:
			var u := lerpf(0.14, 0.95, i / 10.0)
			var w := _well(u)
			for k: float in [-1.0, 1.0]:
				_bar(t, [Vector3(k * (float(w[0]) - 0.006), float(w[1]) - 0.01, _z(u)), Vector3(k * (float(w[2]) - 0.004), float(w[3]) + 0.01, _z(u))], 0.012, WOOD * 1.5, PLAIN, 0.6)
			_box(t, Vector3(float(w[2]) * 1.9, 0.014, 0.022), Vector3(0, float(w[3]) + 0.006, _z(u)), WOOD * 1.5, PLAIN, 0.6)
		_box(t, Vector3(0.09, 0.022, (n1 - n0) * 0.78), Vector3(0, float(o.floor) + 0.018, _z(0.56)), WORN * 0.8, PLAIN, 0.8)
	elif kind == "skiff" and not low:    # pressed ribs in the floor
		for i in 13:
			var u := lerpf(0.24, 0.94, i / 12.0)
			_box(t, Vector3(float(_well(u)[2]) * 1.86, 0.012, 0.035), Vector3(0, float(o.floor) + 0.004, _z(u)), TREAD * 1.35, METAL, 0.6)


func _pt(p: Vector2, k: float, t: float) -> Vector3:
	return Vector3(k * p.x, p.y, _z(t))


## Over the bow, a little arched; the bulkhead under where it ends.
func _foredeck(t: SurfaceTool) -> void:
	var n := (2 if low else 5) if deck_t < 0.3 else (4 if low else 12)
	var c := [WOOD * 1.7, PLAIN, 0.4] if wood else ([TIN, METAL, 0.5] if kind == "skiff" else ([GEL, PLAIN, 0.3] if kind == "runabout" else [Color.WHITE, PAINT, 0.28]))
	var high := 0.02 if deck_t < 0.3 else 0.11
	_soft()
	for i in n:
		var a := pow(float(i) / n, 1.3) * deck_t
		var b := pow(float(i + 1) / n, 1.3) * deck_t
		var m := 2 if low else 6
		for j in m:
			var u0 := float(j) / m * 2.0 - 1.0
			var u1 := float(j + 1) / m * 2.0 - 1.0
			var y := func(u: float, q: float) -> float: return _top_at(q) + high * (1.0 - u * u) * smoothstep(0.0, 0.3, q / deck_t)
			_quad(t, Vector3(u0 * _w(a), y.call(u0, a), _z(a)), Vector3(u1 * _w(a), y.call(u1, a), _z(a)), Vector3(u1 * _w(b), y.call(u1, b), _z(b)), Vector3(u0 * _w(b), y.call(u0, b), _z(b)), Vector3.UP, c[0], c[1], c[2])
	var e := _well(deck_t)
	_soft()
	for k: float in [-1.0, 1.0]:
		_quad(t, Vector3(0, float(e[1]) + high, _z(deck_t)), Vector3(k * float(e[0]), e[1], _z(deck_t)), Vector3(k * float(e[2]), e[3], _z(deck_t)), Vector3(0, e[3], _z(deck_t)), Vector3.BACK, (c[0] as Color) * 0.75, c[1] if c[1] != PAINT else PLAIN, 0.5)


## Cleats, a ring in the stem, lamps at bow and stern, numbers on the side.
func _fittings(t: SurfaceTool) -> void:
	var eye := Vector3(0, _keel_at(0.02) + (_top_at(0.0) - _keel_at(0.02)) * 0.55, n0 - 0.005)
	if not low:
		_ring(t, 0.0, 0.034, 0.020, CHROME, eye + Vector3(0, 0, -0.03))
		for u: float in [0.2, 0.93]:
			for k: float in [-1.0, 1.0]:
				var at := Vector3(k * (_w(u) - skin * 0.5), _top_at(u), _z(u))
				if _fit("cleat", 0, at):
					continue
				_bar(t, [at + Vector3(0, 0.032, -0.08), at + Vector3(0, 0.036, 0.0), at + Vector3(0, 0.032, 0.08)], 0.010, CHROME, METAL, 0.25)
				for z: float in [-0.028, 0.028]:
					_bar(t, [at + Vector3(0, 0.0, z), at + Vector3(0, 0.034, z)], 0.009, CHROME, METAL, 0.25)
		var coil := Vector3(0.0, _top_at(deck_t * 0.8) + 0.03, _z(deck_t * 0.82)) if deck_t < 0.3 and not wood else Vector3(0.12, float(o.floor) + 0.03, _z(0.22))
		for i in 3 if not _fit("line", 1 if kind == "skiff" else 0, coil - Vector3(0, 0.022, 0)) else 0:      # the line for the dock, coiled up
			var loop: Array = []
			for j in 13:
				var a := TAU * j / 12.0 + i
				loop.append(coil + Vector3(cos(a) * (0.11 - i * 0.012), i * 0.016, sin(a) * (0.09 - i * 0.01)))
			_bar(t, loop, 0.009, ROPE, PLAIN, 0.95)
	if wood:
		return
	var bow := Vector3(0, _top_at(0.03) + 0.03, _z(0.045))
	_box(t, Vector3(0.05, 0.04, 0.09), bow, CHROME, METAL, 0.3, Basis(), 0.4)
	_box(t, Vector3(0.025, 0.028, 0.06), bow + Vector3(-0.026, 0.002, -0.012), RED, TAIL, 0.2, Basis(), 0.3)
	_box(t, Vector3(0.025, 0.028, 0.06), bow + Vector3(0.026, 0.002, -0.012), GREEN, TAIL, 0.2, Basis(), 0.3)
	var pole := Vector3(-half * 0.72, _top_at(0.96), _z(0.965))
	var up := 0.75 if kind == "skiff" else 0.95
	_bar(t, [pole, pole + Vector3(0, up, 0)], 0.009, CHROME, METAL, 0.3)
	_box(t, Vector3(0.05, 0.06, 0.05), pole + Vector3(0, up + 0.02, 0), LAMP, HEAD, 0.2, Basis(), 0.4)


# ---------------------------------------------------------------------------------------------------------- what is in it
func _plank(t: SurfaceTool, z: float, y: float, deep: float, thick: float, color: Color) -> void:
	var w := float(_well(_t_at(z))[0])
	_box(t, Vector3(w * 2.0, thick, deep), Vector3(0, y - thick * 0.5, z), color, PLAIN, 0.6, Basis(), 0.2)


func _rower(t: SurfaceTool) -> void:
	for p: Array in o.seats:
		_plank(t, float(p[1]), float(p[2]), 0.25, 0.028, WOOD * 1.7)
		if not low:
			_box(t, Vector3(0.05, float(p[2]) - float(o.floor), 0.05), Vector3(0, (float(p[2]) + float(o.floor)) * 0.5, float(p[1])), WOOD * 1.4, PLAIN, 0.7)
	_plank(t, _z(0.2), 0.52, 0.22, 0.028, WOOD * 1.7)
	if low:
		return
	for k: float in [-1.0, 1.0]:
		var at := _oarlock(k)
		if _fit("oarlock", 0, at, Basis(Vector3.UP, 0.0 if k > 0.0 else PI)):
			continue
		_box(t, Vector3(0.05, 0.03, 0.17), at + Vector3(-k * 0.01, -0.045, 0), WOOD * 1.9, PLAIN, 0.5)
		_bar(t, [at + Vector3(0, -0.04, 0), at + Vector3(0, -0.02, 0)], 0.009, CHROME * 0.6, METAL, 0.4)
		_bar(t, [at + Vector3(0, 0.035, -0.035), at + Vector3(0, -0.02, -0.028), at + Vector3(0, -0.03, 0), at + Vector3(0, -0.02, 0.028), at + Vector3(0, 0.035, 0.035)], 0.007, CHROME * 0.6, METAL, 0.4)
	if not _fit("bailer", 0, Vector3(-0.22, float(o.floor) + 0.012, _z(0.88))):
		_drum(t, Vector3(-0.22, float(o.floor) + 0.10, _z(0.88)), 0.085, 0.11, Color(0.50, 0.17, 0.015), PLAIN, 0.6)      # what one bails with
	_box(t, Vector3(0.30, 0.02, 0.05), Vector3(0, float(o.floor) + 0.03, float(o.seats[0][1]) - 0.62), WOOD, PLAIN, 0.7)      # to brace the feet on


func _oarlock(k: float) -> Vector3:
	var z := float(o.helm[2]) + 0.02
	return Vector3(k * (_w(_t_at(z)) - 0.012), _top_at(_t_at(z)) + 0.05, z)


## The panel with the dials and what it stands in. face: the middle of the dials.
func _cluster_at(t: SurfaceTool, hub: Vector3, shell: Color, what: float) -> Vector3:
	var face := hub + Vector3(0, 0.12, -0.17)
	var lean := Basis(Vector3.RIGHT, -0.5)
	_box(t, Vector3(0.44, 0.20, 0.06), face + lean * Vector3(0, 0, -0.035), shell, what, 0.5, lean, 0.2)
	_soft()
	var p := func(x: float, y: float) -> Vector3: return face + lean * Vector3(x, y, 0.0)
	_quad(t, p.call(-0.178, -0.07), p.call(0.178, -0.07), p.call(0.178, 0.07), p.call(-0.178, 0.07), Vector3.BACK, Color.WHITE, DIALS, 0.5, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	return face


func _throttle(t: SurfaceTool, at: Vector3, n: int) -> void:
	if _fit("throttle", n - 1, at):
		return
	_box(t, Vector3(0.05 + 0.05 * n, 0.07, 0.13), at, BLACK, PLAIN, 0.4, Basis(), 0.3)
	for i in n:
		var x := (i - (n - 1) * 0.5) * 0.045
		_bar(t, [at + Vector3(x, 0.03, 0), at + Vector3(x, 0.17, -0.05)], 0.009, CHROME, METAL, 0.25)
		_box(t, Vector3(0.036, 0.04, 0.05), at + Vector3(x, 0.18, -0.054), RED if n > 1 else BLACK, PLAIN, 0.35, Basis(), 0.4)


func _pad(t: SurfaceTool, at: Vector3, wide: float, floor_: float, cover: Color, back: float = 0.42) -> void:
	if _fit("bench", 0, at) if wide > 1.0 else _fit("seat", {"runabout": 0, "gofast": 1}.get(kind, 2), at):
		return
	_box(t, Vector3(wide * 0.8, at.y - floor_ - 0.08, 0.36), Vector3(at.x, (at.y + floor_) * 0.5 - 0.04, at.z), GEL * 0.8 if kind != "gofast" else BLACK, PLAIN, 0.5)
	_box(t, Vector3(wide, 0.11, 0.46), at + Vector3(0, -0.055, -0.01), cover, PLAIN, 0.6, Basis(Vector3.RIGHT, 0.06), 0.3)
	if back > 0.0:
		_box(t, Vector3(wide, back, 0.10), at + Vector3(0, back * 0.5, 0.25), cover, PLAIN, 0.6, Basis(Vector3.RIGHT, 0.16), 0.3)
		if not low:                      # piping
			_box(t, Vector3(wide * 0.94, 0.02, 0.02), at + Vector3(0, back * 0.72, 0.208), cover * 0.45, PLAIN, 0.6, Basis(Vector3.RIGHT, 0.16))


func _workboat(t: SurfaceTool, g: SurfaceTool) -> void:
	var f := float(o.floor)
	for p: Array in [o.seats[0], o.seats[2]]:
		_plank(t, float(p[1]), float(p[2]), 0.32, 0.05, TIN * 0.85)
		for k: float in [-1.0, 1.0]:
			if _fit("thwart", 0, Vector3(k * 0.40, float(p[2]), float(p[1])), Basis(Vector3.UP, 0.0 if k * float(p[1]) > 0.0 else PI)):
				continue
			_box(t, Vector3(0.45, 0.04, 0.30), Vector3(k * 0.40, float(p[2]) + 0.0, float(p[1])), Color(0.05, 0.065, 0.055), PLAIN, 0.85, Basis(), 0.3)
	var hub := Vector3(float(o.helm[0]), float(o.helm[1]), float(o.helm[2]))
	_box(t, Vector3(0.52, hub.y - f - 0.04, 0.30), Vector3(hub.x, (hub.y + f) * 0.5 - 0.02, hub.z - 0.32), Color.WHITE, PAINT, 0.5, Basis(), 0.08)
	_box(t, Vector3(0.56, 0.05, 0.38), Vector3(hub.x, hub.y - 0.03, hub.z - 0.31), TIN, METAL, 0.5)
	_cluster_at(t, hub, BLACK, PLAIN)
	var base := hub + Vector3(0, 0.18, -0.36)
	_soft()
	_pane(g, base + Vector3(-0.27, -0.18, 0), base + Vector3(0.27, -0.18, 0), base + Vector3(0.24, 0.16, 0.10), base + Vector3(-0.24, 0.16, 0.10), Vector3(0, 0.3, -1), 0, Vector2(0, 1), Vector2(1, 0))
	_bar(t, [base + Vector3(-0.27, -0.18, 0), base + Vector3(-0.24, 0.165, 0.10), base + Vector3(0.24, 0.165, 0.10), base + Vector3(0.27, -0.18, 0)], 0.011, TIN, METAL, 0.4)
	_throttle(t, hub + Vector3(0.22, -0.02, -0.02), 1)
	if low:
		return
	# A gas tank with its hose, a net, a crab trap lashed down up front.
	if not _fit("gas_tank", hash(id), Vector3(-0.42, f + 0.012, n1 - 0.30)):
		_box(t, Vector3(0.52, 0.24, 0.30), Vector3(-0.42, f + 0.13, n1 - 0.30), Color(0.42, 0.02, 0.012), PLAIN, 0.45, Basis(), 0.25)
		_drum(t, Vector3(-0.42, f + 0.27, n1 - 0.30), 0.028, 0.05, BLACK, PLAIN, 0.5)
	_bar(t, [Vector3(-0.30, f + 0.26, n1 - 0.28), Vector3(-0.1, f + 0.10, n1 - 0.20), Vector3(0.0, f + 0.35, n1 - 0.09), Vector3(0, float(s.belt), n1 - 0.02)], 0.010, BLACK, PLAIN, 0.7)
	var pot := Vector3(0, f + 0.19, _z(0.25))
	if _fit("crab_pot", 1, pot - Vector3(0, 0.03, 0), Basis(Vector3.UP, 0.5)):
		return
	for y: float in [-0.13, 0.0, 0.13]:
		var loop: Array = []
		for j in 11:
			var a := TAU * j / 10.0
			loop.append(pot + Vector3(cos(a) * 0.33, y, sin(a) * 0.33))
		_bar(t, loop, 0.008, Color(0.10, 0.06, 0.04), METAL, 0.8)
	for j in 10:
		var a := TAU * j / 10.0
		var e := Vector3(cos(a) * 0.33, 0, sin(a) * 0.33)
		_bar(t, [pot + e + Vector3(0, -0.13, 0), pot + e + Vector3(0, 0.13, 0), pot + e * 0.25 + Vector3(0, 0.13, 0)], 0.004, Color(0.10, 0.06, 0.04), METAL, 0.8)
	_drum(t, pot + Vector3(0.0, 0.20, 0.02), 0.075, 0.24, Color(0.55, 0.15, 0.01), PLAIN, 0.7)      # its float


## Two consoles with a gap to walk through, glass all the way over, a bench across the stern.
func _runabout(t: SurfaceTool, g: SurfaceTool) -> void:
	var f := float(o.floor)
	var hub := Vector3(float(o.helm[0]), float(o.helm[1]), float(o.helm[2]))
	var z := hub.z - 0.42
	var y := _top_at(_t_at(z))
	var w := _w(_t_at(z)) - 0.08
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(w - 0.24, y - f, 0.34), Vector3(k * (w * 0.5 + 0.12), (y + f) * 0.5, z), GEL * 0.85, PLAIN, 0.4, Basis(), 0.06)
		_box(t, Vector3(w - 0.22, 0.05, 0.50), Vector3(k * (w * 0.5 + 0.11), y + 0.01, z + 0.05), BLACK * 2.0, PLAIN, 0.7)
		var a := Vector3(k * 0.24, y + 0.03, z - 0.14)
		var b := Vector3(k * w, y + 0.03, z - 0.02)
		var c := Vector3(k * (w + 0.02), y + 0.02, z + 0.62)
		var up := Vector3(0, 0.40, 0.24)
		_soft()
		_pane(g, a, b, b + up * Vector3(1, 1, 1) + Vector3(-k * 0.05, 0, 0), a + up, Vector3(0, 0.4, -1), 0, Vector2(0, 1), Vector2(1, 0))
		_soft()
		_pane(g, b, c, c + Vector3(-k * 0.05, 0.20, 0), b + up + Vector3(-k * 0.05, 0, 0), Vector3(k, 0.2, 0), 0, Vector2(0, 1), Vector2(1, 0))
		_bar(t, [a, a + up, b + up + Vector3(-k * 0.05, 0, 0), c + Vector3(-k * 0.05, 0.20, 0), c], 0.011, CHROME, METAL, 0.25)
		_bar(t, [b, b + up + Vector3(-k * 0.05, 0, 0)], 0.010, CHROME, METAL, 0.25)
		# A bench round the bow.
		if not low:
			for i in 4:
				var u1 := lerpf(0.13, 0.37, i / 4.0)
				var u2 := lerpf(0.13, 0.37, (i + 1) / 4.0)
				var high := f + 0.36
				var from := Vector3(k * (_out_at(_section(u1), high) - 0.22), high, _z(u1))
				var to := Vector3(k * (_out_at(_section(u2), high) - 0.22), high, _z(u2))
				var turn := Basis(Vector3.UP, atan2(to.x - from.x, to.z - from.z))
				var long := from.distance_to(to)
				_box(t, Vector3(0.36, 0.36, long + 0.05), (from + to) * 0.5 + Vector3(0, -0.18, 0), GEL * 0.85, PLAIN, 0.45, turn, 0.05)
				_box(t, Vector3(0.40, 0.08, long + 0.03), (from + to) * 0.5 + Vector3(0, 0.03, 0), HIDE, PLAIN, 0.65, turn, 0.25)
			_bar(t, [Vector3(k * (_w(0.10) - 0.05), _top_at(0.10), _z(0.10)), Vector3(k * (_w(0.13) - 0.05), _top_at(0.13) + 0.13, _z(0.13)), Vector3(k * (_w(0.24) - 0.05), _top_at(0.24) + 0.14, _z(0.24)), Vector3(k * (_w(0.34) - 0.05), _top_at(0.34) + 0.11, _z(0.34)), Vector3(k * (_w(0.36) - 0.05), _top_at(0.36), _z(0.36))], 0.012, CHROME, METAL, 0.22)
	_soft()
	_pane(g, Vector3(-0.23, y + 0.03, z - 0.14), Vector3(0.23, y + 0.03, z - 0.14), Vector3(0.23, y + 0.43, z + 0.10), Vector3(-0.23, y + 0.43, z + 0.10), Vector3(0, 0.4, -1), 0, Vector2(0, 1), Vector2(1, 0))
	_cluster_at(t, hub, BLACK, PLAIN)
	_throttle(t, Vector3(w - 0.06, hub.y - 0.10, hub.z + 0.10), 1)
	for i in 2:
		var p: Array = o.seats[i]
		_pad(t, Vector3(p[0], p[2], p[1]), 0.50, f, HIDE)
	var q: Array = o.seats[2]
	_pad(t, Vector3(0, q[2], q[1]), 1.70, f, HIDE, 0.38)
	if low:
		return
	if not _fit("swim_step", 0, Vector3(0, ride + 0.14, n1 + 0.17)):
		_box(t, Vector3(1.0, 0.03, 0.36), Vector3(0, ride + 0.14, n1 + 0.14), GEL * 0.8, PLAIN, 0.6)      # a step to climb out of the water on
	_box(t, Vector3(0.42, 0.012, 0.9), Vector3(0, f + 0.008, 0.2), Color(0.06, 0.09, 0.12), PLAIN, 0.95)


## Long and low: everybody stands behind the glass and leans on bolsters.
func _gofast(t: SurfaceTool, g: SurfaceTool) -> void:
	var f := float(o.floor)
	var hub := Vector3(float(o.helm[0]), float(o.helm[1]), float(o.helm[2]))
	var z := hub.z - 0.30
	var y := _top_at(_t_at(z))
	var w := _w(_t_at(z)) - 0.14
	_box(t, Vector3(w * 2.0, 0.06, z + 0.02 - _z(deck_t) + 0.10), Vector3(0, y + 0.05, (z + _z(deck_t)) * 0.5), BLACK * 2.0, PLAIN, 0.75)
	_box(t, Vector3(w * 1.98, 0.42, 0.10), Vector3(0, y - 0.18, z), BLACK * 1.6, PLAIN, 0.7)
	var n := 3 if low else 7               # the glass goes round in a bow
	var foot: Array = []
	var head_: Array = []
	for i in n + 1:
		var a := lerpf(-1.0, 1.0, float(i) / n)
		foot.append(Vector3(a * w, y + 0.10 - 0.03 * absf(a), _z(deck_t) - 0.34 + 0.95 * pow(absf(a), 2.4)))
		head_.append(Vector3(a * w * 0.95, y + 0.40 - 0.10 * absf(a), _z(deck_t) - 0.02 + 0.98 * pow(absf(a), 2.4)))
	for i in n:
		_soft()
		_pane(g, foot[i], foot[i + 1], head_[i + 1], head_[i], (foot[i] as Vector3) * Vector3(0.6, 0, 0) + Vector3(0, 0.6, -1), 0, Vector2(float(i) / n, 1), Vector2(float(i + 1) / n, 0))
	_bar(t, head_, 0.012, BLACK, PLAIN, 0.5)
	_bar(t, foot, 0.012, BLACK, PLAIN, 0.5)
	_cluster_at(t, hub, Color(0.035, 0.036, 0.038), PLAIN)
	if not _fit("plotter", 0, Vector3(-0.02, y + 0.17, z + 0.05), Basis(Vector3.RIGHT, -0.3)):
		_box(t, Vector3(0.36, 0.22, 0.03), Vector3(-0.02, y + 0.12, z + 0.02), BLACK, PLAIN, 0.3, Basis(Vector3.RIGHT, -0.4))      # the chart screen
	_throttle(t, Vector3(hub.x + 0.38, hub.y - 0.06, hub.z - 0.06), 3)
	for i in 4:
		var p: Array = o.seats[i]
		_pad(t, Vector3(p[0], p[2], p[1]), 0.56, f, Color(0.045, 0.045, 0.048), 0.46)
		if not low and Fitted.count("helm", "seat") == 0:
			for k: float in [-1.0, 1.0]:
				_box(t, Vector3(0.07, 0.34, 0.28), Vector3(float(p[0]) + k * 0.27, float(p[2]) + 0.18, float(p[1]) + 0.16), Color(0.03, 0.03, 0.032), PLAIN, 0.6, Basis(Vector3.RIGHT, 0.16), 0.35)
	if low:
		return
	for k: float in [-1.0, 1.0]:         # two hatches in the deck, and a rail aft
		_box(t, Vector3(0.42, 0.02, 0.62), Vector3(k * 0.34, _top_at(0.36) + 0.095, _z(0.36)), Color.WHITE, PAINT, 0.25, Basis(Vector3.BACK, -k * 0.09))
		_box(t, Vector3(0.05, 0.02, 0.08), Vector3(k * 0.34, _top_at(0.36) + 0.108, _z(0.36) + 0.24), CHROME, METAL, 0.3)
		_bar(t, [Vector3(k * (_w(0.80) - 0.05), _top_at(0.80), _z(0.80)), Vector3(k * (_w(0.82) - 0.05), _top_at(0.82) + 0.16, _z(0.82)), Vector3(k * (_w(0.96) - 0.05), _top_at(0.96) + 0.16, _z(0.96)), Vector3(k * (_w(0.98) - 0.05), _top_at(0.98), _z(0.98))], 0.014, CHROME * 0.8, METAL, 0.3)
	_box(t, Vector3(half * 1.5, 0.05, 0.42), Vector3(0, ride + 0.20, n1 + 0.20), Color(0.05, 0.052, 0.055), PLAIN, 0.8)


## A wheelhouse open at the back, a rubber collar round the rail to go alongside with, everything it takes to be seen.
func _patrol(t: SurfaceTool, g: SurfaceTool) -> void:
	var f := float(o.floor)
	var hub := Vector3(float(o.helm[0]), float(o.helm[1]), float(o.helm[2]))
	var z := hub.z - 0.34
	var y := _top_at(_t_at(z))
	var w := _w(_t_at(z)) - 0.16
	_box(t, Vector3(w * 2.0, y - f + 0.02, 0.50), Vector3(0, (y + f) * 0.5, z - 0.06), BLACK * 1.8, PLAIN, 0.65, Basis(), 0.05)
	_box(t, Vector3(w * 2.04, 0.05, 0.72), Vector3(0, y + 0.03, z - 0.02), BLACK * 2.2, PLAIN, 0.75)
	_cluster_at(t, hub, BLACK, PLAIN)
	_throttle(t, Vector3(hub.x + 0.36, hub.y - 0.06, hub.z - 0.04), 2)
	if not _fit("plotter", 1, Vector3(-0.10, y + 0.20, z + 0.08), Basis(Vector3.RIGHT, -0.2)):
		_box(t, Vector3(0.38, 0.25, 0.04), Vector3(-0.10, y + 0.20, z + 0.06), BLACK, PLAIN, 0.3, Basis(Vector3.RIGHT, -0.35))      # the chart screen
	if not _fit("vhf", 0, Vector3(-0.54, y + 0.10, z + 0.11)):
		_box(t, Vector3(0.22, 0.10, 0.12), Vector3(-0.52, y + 0.10, z + 0.05), BLACK, PLAIN, 0.4)      # and the radio
	# The house: four posts, glass in front and beside, a roof over it.
	var top := float(s.height) - 0.10
	var z0 := float(s.roof[0])
	var z1 := float(s.roof[1])
	var foot := z0 - 0.02
	var n := z0 + 0.30
	for k: float in [-1.0, 1.0]:
		var a := Vector3(k * w, y + 0.05, foot)
		var b := Vector3(k * w * 0.93, top, n)
		var c := Vector3(k * (w + 0.03), y + 0.02, z1 - 0.62)
		var d := Vector3(k * w * 0.93, top, z1 - 0.52)
		_bar(t, [a, b], 0.030, BLACK, PLAIN, 0.4)
		_bar(t, [c, d], 0.030, BLACK, PLAIN, 0.4)
		_soft()
		_pane(g, a, c, d, b, Vector3(k, 0.1, 0), 0, Vector2(0, 1), Vector2(1, 0))
		_bar(t, [a.lerp(c, 0.52), b.lerp(d, 0.52)], 0.016, BLACK, PLAIN, 0.4)
		_bar(t, [Vector3(k * w * 0.80, top + 0.05, z0 + 0.45), Vector3(k * w * 0.80, top + 0.12, z0 + 0.52), Vector3(k * w * 0.80, top + 0.12, z1 - 0.28), Vector3(k * w * 0.80, top + 0.05, z1 - 0.20)], 0.013, CHROME, METAL, 0.3)
	_soft()
	_pane(g, Vector3(-w, y + 0.05, foot), Vector3(w, y + 0.05, foot), Vector3(w * 0.93, top, n), Vector3(-w * 0.93, top, n), Vector3(0, 0.3, -1), 0, Vector2(0, 1), Vector2(1, 0))
	_bar(t, [Vector3(0, y + 0.05, foot - 0.01), Vector3(0, top, n - 0.01)], 0.018, BLACK, PLAIN, 0.4)
	_box(t, Vector3(w * 2.0 + 0.14, 0.08, z1 - z0 + 0.10), Vector3(0, top + 0.02, (z0 + z1) * 0.5 + 0.02), Color.WHITE, PAINT, 0.4, Basis(), 0.18)
	_box(t, Vector3(w * 1.9, 0.02, z1 - z0 - 0.1), Vector3(0, top - 0.03, (z0 + z1) * 0.5), GEL * 0.6, PLAIN, 0.8)
	# On the roof: the bar (what shines is src/view/beacons.gd's), radar, searchlight, aerials.
	var lz := (z0 + z1) * 0.5 - 0.1
	_box(t, Vector3(1.20, 0.035, 0.22), Vector3(0, top + 0.09, lz), BLACK, PLAIN, 0.5)
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(0.44, 0.095, 0.26), Vector3(k * 0.38, top + 0.15, lz), Color(0.30, 0.008, 0.006) if k < 0.0 else Color(0.008, 0.02, 0.34), PLAIN, 0.12)
	if not _fit("radome", 0, Vector3(0, top + 0.07, z1 - 0.42)):
		_drum(t, Vector3(0, top + 0.19, z1 - 0.42), 0.27, 0.20, GEL * 1.25, PLAIN, 0.35)
	if not _fit("searchlight", 0, Vector3(-0.62, top + 0.06, z0 + 0.12)):
		_box(t, Vector3(0.10, 0.10, 0.06), Vector3(-0.62, top + 0.12, z0 + 0.12), BLACK, PLAIN, 0.4)
		_drum(t, Vector3(-0.62, top + 0.23, z0 + 0.12), 0.085, 0.15, CHROME, METAL, 0.25)
	for i in 4:
		var p: Array = o.seats[i]
		_pad(t, Vector3(p[0], p[2], p[1]), 0.54, f, Color(0.03, 0.04, 0.055), 0.52)
	# The collar, and the slashes on the bow that say whose it is.
	for k: float in [-1.0, 1.0]:
		var round_: Array = []
		for i in (6 if low else 15):
			var u := lerpf(0.0, 0.985, pow(float(i) / (5.0 if low else 14.0), 1.35))
			round_.append(Vector3(k * maxf(_w(u) + 0.015, 0.03), _top_at(u) - 0.10, _z(u) - (0.03 if i == 0 else 0.0)))
		_bar(t, round_, 0.095, Color(0.045, 0.05, 0.055), PLAIN, 0.85)
		_slash(t, k, 0.115, 0.055, Color(0.62, 0.10, 0.01))
		_slash(t, k, 0.185, 0.016, Color(0.02, 0.10, 0.17))
	if low:
		return
	for k: float in [-1.0, 1.0]:
		_bar(t, [Vector3(k * w * 0.75, top + 0.05, z1 - 0.12), Vector3(k * w * 0.78, top + 1.35, z1 + 0.06)], 0.007, GEL, PLAIN, 0.4)
		_bar(t, [Vector3(k * (_w(0.05) - 0.03), _top_at(0.05), _z(0.05)), Vector3(k * (_w(0.08) - 0.05), _top_at(0.08) + 0.34, _z(0.08)), Vector3(k * (_w(0.22) - 0.06), _top_at(0.22) + 0.34, _z(0.22)), Vector3(k * (_w(0.34) - 0.05), _top_at(0.34) + 0.20, _z(0.34)), Vector3(k * (_w(0.37) - 0.05), _top_at(0.37), _z(0.37))], 0.015, CHROME, METAL, 0.25)
		_bar(t, [Vector3(k * (_w(0.15) - 0.05), _top_at(0.15), _z(0.15)), Vector3(k * (_w(0.15) - 0.06), _top_at(0.15) + 0.34, _z(0.15))], 0.011, CHROME, METAL, 0.25)
		for i in 7 if not _fit("life_ring", 0, Vector3(k * (w + 0.05), y + 0.36, z1 - 0.56), Basis(Vector3.UP, 0.0 if k > 0.0 else PI)) else 0:      # a life ring on the wheelhouse, one each side
			var a := TAU * i / 7.0
			var b := TAU * (i + 1) / 7.0
			var c := Vector3(k * (w + 0.05), y + 0.36, z1 - 0.56)
			_bar(t, [c + Vector3(0, sin(a), cos(a)) * 0.20, c + Vector3(0, sin(b), cos(b)) * 0.20], 0.040, Color(0.72, 0.13, 0.01) if i % 2 == 0 else GEL * 1.3, PLAIN, 0.7)
	_box(t, Vector3(1.10, 0.38, 0.46), Vector3(0, f + 0.19, 2.12), GEL * 0.75, PLAIN, 0.6, Basis(), 0.12)      # gear
	_box(t, Vector3(1.14, 0.04, 0.50), Vector3(0, f + 0.40, 2.12), BLACK * 2.0, PLAIN, 0.7)
	for k: float in [-1.0, 1.0]:         # to tow with
		_bar(t, [Vector3(k * 0.42, f, n1 - 0.42), Vector3(k * 0.36, f + 1.02, n1 - 0.50), Vector3(0, f + 1.10, n1 - 0.52)], 0.030, CHROME * 0.9, METAL, 0.3)


## A slanted band down the side of the bow. at, wide: along the hull, 0 .. 1.
func _slash(t: SurfaceTool, k: float, at: float, wide: float, c: Color) -> void:
	_soft()
	var m := 3 if low else 6
	for i in m:
		var p: Array = []
		for j: float in [i, i + 1.0]:
			var h := j / m
			var u := at + 0.055 * h
			for v: float in [u, u + wide]:
				var y := lerpf(_top_at(v) - 0.19, _keel_at(v) + (_top_at(v) - _keel_at(v)) * 0.42, h)
				p.append(Vector3(k * (_out_at(_section(v), y) + 0.006), y, _z(v)))
		_quad(t, p[0], p[1], p[3], p[2], Vector3(k, 0.1, -0.3), c, PLAIN, 0.4)


# ------------------------------------------------------------------------------------------------- what moves by itself
## Built round the pin it turns on, at the top of the transom.
func _outboard(k: float) -> ArrayMesh:
	var t := _new_tool()
	_off = Vector3(0.0, 0.0, 0.00001)
	var shade := Color(0.02, 0.021, 0.023)
	_box(t, Vector3(0.20, 0.26, 0.10) * k, Vector3(0, -0.06, 0.0) * k, STEEL * 0.4, METAL, 0.5)
	_loft(t, [[-0.13 * k, 0.33 * k, 0.09 * k, 0.12 * k, 0.6], [-0.07 * k, 0.34 * k, 0.155 * k, 0.20 * k, 0.6], [0.14 * k, 0.36 * k, 0.17 * k, 0.225 * k, 0.6], [0.36 * k, 0.35 * k, 0.16 * k, 0.20 * k, 0.6], [0.48 * k, 0.32 * k, 0.10 * k, 0.13 * k, 0.6]], shade, PLAIN, 0.3)
	_box(t, Vector3(0.345, 0.045, 0.40) * k, Vector3(0, 0.33, 0.16) * k, Color.WHITE, PAINT, 0.3, Basis(), 0.3)
	_loft(t, [[0.0, 0.10 * k, 0.09 * k, 0.05 * k, 0.6], [0.16 * k, 0.10 * k, 0.12 * k, 0.07 * k, 0.6], [0.32 * k, 0.10 * k, 0.09 * k, 0.05 * k, 0.6]], shade * 1.5, PLAIN, 0.5)
	_box(t, Vector3(0.10, 0.56, 0.21) * k, Vector3(0, -0.22, 0.16) * k, shade * 1.3, PLAIN, 0.45, Basis(), 0.3)
	_box(t, Vector3(0.20, 0.016, 0.40) * k, Vector3(0, -0.50, 0.24) * k, shade * 1.3, PLAIN, 0.45)      # the plate that keeps air away from the screw
	_loft(t, [[0.02 * k, -0.70 * k, 0.012 * k, 0.012 * k, 0], [0.10 * k, -0.70 * k, 0.05 * k, 0.055 * k, 0], [0.26 * k, -0.70 * k, 0.05 * k, 0.055 * k, 0], [0.31 * k, -0.70 * k, 0.035 * k, 0.04 * k, 0]], shade * 1.3, PLAIN, 0.4, Vector3(0, -0.04, 0))
	_box(t, Vector3(0.045, 0.22, 0.16) * k, Vector3(0, -0.61, 0.18) * k, shade * 1.3, PLAIN, 0.45, Basis(), 0.3)
	_box(t, Vector3(0.014, 0.20, 0.13) * k, Vector3(0, -0.85, 0.20) * k, shade * 1.3, PLAIN, 0.45)
	_off = Vector3.ZERO
	return _made(t)


## Three blades about z.
func _prop(k: float) -> ArrayMesh:
	var t := _new_tool()
	_off = Vector3(0.0, 0.0, 0.00001)
	_loft(t, [[-0.02 * k, 0.0, 0.035 * k, 0.035 * k, 0], [0.09 * k, 0.0, 0.022 * k, 0.022 * k, 0]], CHROME * 0.6, METAL, 0.3)
	for i in 3:
		var turn := Basis(Vector3.BACK, TAU * i / 3.0)
		_box(t, Vector3(0.10, 0.14, 0.012) * k, turn * (Vector3(0, 0.10, 0.03) * k), CHROME * 0.6, METAL, 0.3, turn * Basis(Vector3.UP, 0.55), 0.3)
	_off = Vector3.ZERO
	return _made(t)


## The right one, round its lock: the grip toward the middle, the blade out over the water.
func _oar() -> ArrayMesh:
	var t := _new_tool()
	_off = Vector3(0.0, 0.0, 0.00001)
	_bar(t, [Vector3(-INBOARD - 0.05, 0, 0), Vector3(-INBOARD + 0.08, 0, 0)], 0.016, WORN * 1.3, PLAIN, 0.8)
	_bar(t, [Vector3(-INBOARD + 0.08, 0, 0), Vector3(OUTBOARD - 0.45, 0, 0)], 0.024, WOOD * 2.2, PLAIN, 0.4, 0.019)
	_bar(t, [Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0)], 0.029, Color(0.07, 0.035, 0.018), PLAIN, 0.8)
	_box(t, Vector3(0.52, 0.15, 0.014), Vector3(OUTBOARD - 0.21, 0, 0), WOOD * 2.0, PLAIN, 0.45, Basis(), 0.35)
	_box(t, Vector3(0.12, 0.152, 0.016), Vector3(OUTBOARD + 0.0, 0, 0), Color.WHITE, PAINT, 0.5, Basis(), 0.35)
	_off = Vector3.ZERO
	return _made(t)


## Where a fender's middle is, its line toward the boat.
func _beside() -> Array:
	var out: Array = []
	for k: float in [-1.0, 1.0]:
		for u: float in [0.40, 0.82]:
			out.append(Transform3D(Basis(Vector3.UP, 0.0 if k > 0.0 else PI), Vector3(k * (_w(u) + 0.062), _top_at(u) - 0.30 - ride, _z(u))))
	return out


## What hangs over the side at a dock.
func _fenders_out() -> ArrayMesh:
	if Fitted.count("helm", "fender") > 0:
		return null
	var t := _new_tool()
	for k: float in [-1.0, 1.0]:
		for u: float in [0.40, 0.82]:
			var at := Vector3(k * (_w(u) + 0.062), _top_at(u) - 0.30, _z(u))
			_bar(t, [at + Vector3(0, 0.19, 0), at + Vector3(0, 0.13, 0), at + Vector3(0, -0.13, 0), at + Vector3(0, -0.18, 0)], 0.058, Color(0.44, 0.44, 0.42) if not wood else Color(0.42, 0.13, 0.02), PLAIN, 0.6)
			_bar(t, [at + Vector3(0, 0.17, 0), Vector3(k * (_w(u) - skin * 0.4), _top_at(u) + 0.01, _z(u))], 0.007, ROPE, PLAIN, 0.9)
	return _made(t)
