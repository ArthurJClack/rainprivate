extends "res://src/view/bike_mesh.gd"
## Trailers built from their row in data/trailers.json: frame, drawbar, deck or box, fenders, lamps. Cut into what moves by
## itself: body, wheels, the jack. Same materials as the cars' (car_mesh.gd). Worked out in m above the road, minus z forward.

const PLANK := Color(0.16, 0.115, 0.075)
const RAMP := 1.2                  # m
const GREASE := Color(0.06, 0.058, 0.055)

static var _built: Dictionary = {}
static var _tiny: Dictionary = {}

var tr: Dictionary                 # the row's `trailer`
var z0 := 0.0                      # the body, front and back
var z1 := 0.0
var deck := 0.6                    # its floor
var tall := 0.0                    # its walls


## {body, wheel, jack, ramps (or none): {mesh, at}, lift: m the jack goes up}; points in the trailer's own space.
static func trailer_of(id_: String) -> Dictionary:
	if not _built.has(id_):
		_built[id_] = new()._make_trailer(id_)
	return _built[id_]


static func far_trailer(id_: String) -> ArrayMesh:
	if not _tiny.has(id_):
		var m := new()
		m.low = true
		var p: Dictionary = m._make_trailer(id_)
		var all: SurfaceTool = m._new_tool()
		all.append_from(p.body, 0, Transform3D())
		if p.has("ramps"):
			all.append_from(p.ramps.mesh, 0, Transform3D(Basis(), p.ramps.at))
		for i in 4:
			if i < 2 or int(m.tr.axles) > 1:
				all.append_from(p.wheel, 0, wheel_at(Models.spec(id_), i, 0.0))
		_tiny[id_] = all.commit()
	return _tiny[id_]


func _make_trailer(id_: String) -> Dictionary:
	id = id_
	var row := Models.row(id)
	s = row.shape
	tr = row.trailer
	kind = String(row.kind)
	ride = float(s.ride)
	half = float(s.width) * 0.5
	z0 = float(tr.box[0])
	z1 = float(tr.box[1])
	deck = float(tr.box[2])
	tall = float(tr.box[3])
	var t := _new_tool()
	_drawbar(t)
	_frame(t)
	match kind:
		"hauler": _hauler(t)
		"utility": _utility(t)
		"box": _box_body(t)
		"cradle": _cradle(t)
	_fenders(t)
	_lights(t)
	var cup: Array = tr.coupler
	var out := {"body": _made(t), "wheel": _wheel(float(tr.wheel[0]), float(tr.wheel[1])), "jack": _piece_of(Vector3(0.16, float(cup[1]), float(cup[0]) + 0.45), _jack), "lift": 0.34}
	if kind == "hauler":
		out.ramps = _piece_of(Vector3(0, deck, z1), _ramps)
	return out


# ------------------------------------------------------------------------------------------------------------ underneath
## Two rails run together to the coupler, chains hang under it.
func _drawbar(t: SurfaceTool) -> void:
	var c := float(tr.coupler[0])
	var y := float(tr.coupler[1])
	for k: float in [-1.0, 1.0]:
		var a := Vector3(k * 0.06, y, c + 0.24)
		var b := Vector3(k * half * (0.62 if kind != "cradle" else 0.5), deck - 0.1, z0 + 0.04)
		var d := b - a
		var turn := Basis.looking_at(d.normalized())
		_box(t, Vector3(0.055, 0.11, d.length()), (a + b) * 0.5, BLACK, PAINT if kind != "box" else PLAIN, 0.45, turn)
	_box(t, Vector3(0.11, 0.07, 0.3), Vector3(0, y + 0.015, c + 0.16), GREASE, METAL, 0.5)
	_bar(t, [Vector3(0, y + 0.03, c - 0.045), Vector3(0, y + 0.03, c + 0.06)], 0.045, GREASE, METAL, 0.45)      # the cup
	_box(t, Vector3(0.03, 0.025, 0.12), Vector3(0, y + 0.075, c + 0.07), CHROME * 0.7, METAL, 0.4, Basis(Vector3.RIGHT, 0.25))
	if low:
		return
	for k: float in [-1.0, 1.0]:       # chains, in loops
		var pts: Array = []
		for i in 9:
			var f := i / 8.0
			pts.append(Vector3(k * lerpf(0.09, 0.05, f), y - 0.05 - 0.16 * sin(f * PI), lerpf(c + 0.3, c + 0.02, f)))
		_bar(t, pts, 0.0095, CHROME * 0.55, METAL, 0.5)
	_bar(t, [Vector3(0.03, y + 0.07, c + 0.34), Vector3(0.05, y + 0.10, c + 0.18), Vector3(0.05, y + 0.06, c - 0.02)], 0.007, BLACK, PLAIN, 0.8)      # the cable for the lamps
	if kind == "hauler":               # a box for the winch and its battery
		_box(t, Vector3(0.62, 0.3, 0.34), Vector3(0, deck + 0.02, z0 - 0.24), Color(0.045, 0.046, 0.05), PLAIN, 0.5)
		_box(t, Vector3(0.64, 0.025, 0.36), Vector3(0, deck + 0.18, z0 - 0.24), CHROME * 0.35, METAL, 0.45)


func _frame(t: SurfaceTool) -> void:
	var y := deck - 0.1
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(0.06, 0.13, z1 - z0), Vector3(k * half * 0.7, y, (z0 + z1) * 0.5), BLACK, PLAIN, 0.6)
	if low:
		return
	var n := ceili((z1 - z0) / 0.6)
	for i in n + 1:
		_box(t, Vector3(half * 1.36, 0.06, 0.045), Vector3(0, y + 0.02, lerpf(z0 + 0.03, z1 - 0.03, float(i) / n)), BLACK, PLAIN, 0.7)
	for a in int(tr.axles):
		var z := 0.0 if int(tr.axles) == 1 else (a - 0.5) * float(tr.gap)
		_bar(t, [Vector3(-float(tr.track) * 0.5, float(tr.wheel[0]), z), Vector3(float(tr.track) * 0.5, float(tr.wheel[0]), z)], 0.038, GREASE, METAL, 0.7)
		for k: float in [-1.0, 1.0]:   # leaf springs
			_box(t, Vector3(0.05, 0.035, 0.62 if int(tr.axles) == 1 else 0.7), Vector3(k * half * 0.7, float(tr.wheel[0]) + 0.055, z), GREASE, METAL, 0.8)


func _jack(t: SurfaceTool) -> void:
	var y := float(tr.coupler[1])
	var z := float(tr.coupler[0]) + 0.45
	_bar(t, [Vector3(0.16, y + 0.16, z), Vector3(0.16, 0.09, z)], 0.024, CHROME * 0.5, METAL, 0.45)
	_box(t, Vector3(0.13, 0.02, 0.13), Vector3(0.16, 0.012, z), GREASE, METAL, 0.7)
	_bar(t, [Vector3(0.16, 0.10, z), Vector3(0.16, 0.012, z)], 0.017, CHROME * 0.65, METAL, 0.35)
	_bar(t, [Vector3(0.16, y + 0.17, z), Vector3(0.26, y + 0.19, z), Vector3(0.27, y + 0.26, z)], 0.009, CHROME * 0.6, METAL, 0.4)


# ---------------------------------------------------------------------------------------------------------- what is on it
func _planks(t: SurfaceTool, from: float, to: float) -> void:
	var n := 1 if low else ceili(half * 2.0 / 0.19)
	for i in n:
		var w := half * 1.62 / n
		var shade := 0.82 + 0.36 * fposmod(sin(i * 12.99 + from) * 43758.5, 1.0)
		_box(t, Vector3(w - (0.0 if low else 0.008), 0.04, to - from), Vector3((i - (n - 1) * 0.5) * w, deck - 0.02, (from + to) * 0.5), PLANK * shade, PLAIN, 0.9)


## Open: two steel tracks with a gap, a rail round it, ramps standing at the end.
func _hauler(t: SurfaceTool) -> void:
	_planks(t, z0, z1 - 0.7)
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(0.07, 0.12, z1 - z0), Vector3(k * half * 0.83, deck - 0.05, (z0 + z1) * 0.5), Color.WHITE, PAINT, 0.35)
		_box(t, Vector3(0.52, 0.02, 0.7), Vector3(k * half * 0.52, deck - 0.01, z1 - 0.36), CHROME * 0.28, METAL, 0.55)
		if low:
			continue
		for i in 4:                    # stake pockets and rings
			var z := lerpf(z0 + 0.4, z1 - 0.9, i / 3.0)
			_box(t, Vector3(0.05, 0.10, 0.09), Vector3(k * (half * 0.83 + 0.05), deck - 0.05, z), Color.WHITE, PAINT, 0.4)
			_bar(t, [Vector3(k * half * 0.7, deck + 0.004, z - 0.05), Vector3(k * half * 0.7, deck + 0.055, z), Vector3(k * half * 0.7, deck + 0.004, z + 0.05)], 0.008, CHROME * 0.6, METAL, 0.4)
	_box(t, Vector3(half * 1.7, 0.16, 0.08), Vector3(0, deck + 0.04, z0 + 0.04), Color.WHITE, PAINT, 0.4)
	if not low:
		_bar(t, [Vector3(-0.17, deck + 0.14, z0 + 0.16), Vector3(0.17, deck + 0.14, z0 + 0.16)], 0.065, CHROME * 0.5, METAL, 0.45)      # the winch drum
		for k: float in [-1.0, 1.0]:
			_box(t, Vector3(0.05, 0.2, 0.2), Vector3(k * 0.21, deck + 0.10, z0 + 0.16), Color(0.32, 0.06, 0.03), PLAIN, 0.4)


## The two ramps as they stand folded up: bars across two rails. They turn about the end of the deck.
func _ramps(t: SurfaceTool) -> void:
	for k: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			_box(t, Vector3(0.04, RAMP, 0.05), Vector3(k * half * 0.52 + e * 0.17, deck + RAMP * 0.5, z1), BLACK, PLAIN, 0.5)
		for i in 7:
			_box(t, Vector3(0.36, 0.05, 0.03), Vector3(k * half * 0.52, deck + 0.07 + i * 0.17, z1), BLACK, PLAIN, 0.6)


## Rails on posts, a mesh gate at the back.
func _utility(t: SurfaceTool) -> void:
	_planks(t, z0, z1)
	var x := half * 0.8
	var top := deck + tall
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(0.045, 0.045, z1 - z0), Vector3(k * x, top, (z0 + z1) * 0.5), Color.WHITE, PAINT, 0.4)
		_box(t, Vector3(0.04, 0.07, z1 - z0), Vector3(k * x, deck, (z0 + z1) * 0.5), Color.WHITE, PAINT, 0.4)
		if not low:
			_box(t, Vector3(0.03, 0.03, z1 - z0), Vector3(k * x, deck + tall * 0.5, (z0 + z1) * 0.5), Color.WHITE, PAINT, 0.4)
		for i in 4:
			_box(t, Vector3(0.045, tall, 0.045), Vector3(k * x, deck + tall * 0.5, lerpf(z0 + 0.03, z1 - 0.03, i / 3.0)), Color.WHITE, PAINT, 0.4)
	_box(t, Vector3(x * 2.0, 0.045, 0.045), Vector3(0, top, z0 + 0.02), Color.WHITE, PAINT, 0.4)
	if low:
		return
	_box(t, Vector3(x * 2.0, 0.03, 0.03), Vector3(0, deck + tall * 0.5, z0 + 0.02), Color.WHITE, PAINT, 0.4)
	var lean := Basis(Vector3.RIGHT, -0.05)
	for i in 9:
		_box(t, Vector3(0.012 if i % 8 != 0 else 0.035, 0.98, 0.012 if i % 8 != 0 else 0.035), Vector3(lerpf(-x + 0.03, x - 0.03, i / 8.0), deck + 0.5, z1 + 0.02), BLACK, PLAIN, 0.5, lean)
	for i in 8:
		_box(t, Vector3(x * 1.95, 0.012 if i % 7 != 0 else 0.035, 0.012 if i % 7 != 0 else 0.035), Vector3(0, deck + 0.03 + i * 0.138, z1 + 0.045 - i * 0.007), BLACK, PLAIN, 0.5)


## For a boat: a frame that is mostly gaps, bunks with carpet on them, rollers under the keel, a winch on a post, and two
## white poles at the back to steer by once the rest of it is under water.
func _cradle(t: SurfaceTool) -> void:
	var c: Dictionary = s.cradle
	var high := float(c.high)
	var x := half * 0.5
	var steel := CHROME * 0.55
	for k: float in [-1.0, 1.0]:
		_box(t, Vector3(0.07, 0.13, z1 - z0), Vector3(k * x, deck - 0.1, (z0 + z1) * 0.5), Color.WHITE, PAINT, 0.4)
		var from := z0 + 0.9
		var lean := Basis(Vector3.BACK, k * 0.42)
		_box(t, Vector3(0.17, 0.05, z1 - from), Vector3(k * x * 1.02, high + 0.075, (from + z1) * 0.5), Color(0.10, 0.11, 0.13), PLAIN, 1.0, lean)      # carpet
		var n := 1 if low else 4
		for i in n + 1:
			var z := lerpf(from + 0.15, z1 - 0.15, float(i) / n)
			_box(t, Vector3(0.05, high - deck + 0.12, 0.06), Vector3(k * x, (high + deck) * 0.5 - 0.01, z), steel, METAL, 0.45)
		_box(t, Vector3(0.06, 0.06, 0.5), Vector3(k * half * 0.82, deck - 0.08, z1 - 0.3), steel, METAL, 0.45)
		_box(t, Vector3(half * 0.4, 0.07, 0.07), Vector3(k * half * 0.68, deck - 0.1, z1 - 0.1), steel, METAL, 0.45)
		_bar(t, [Vector3(k * half * 0.88, deck - 0.1, z1 - 0.1), Vector3(k * half * 0.88, deck + 1.35, z1 - 0.1)], 0.03, Color(0.82, 0.82, 0.79), PLAIN, 0.5)
		if not low:
			_bar(t, [Vector3(k * half * 0.88, deck + 1.36, z1 - 0.1), Vector3(k * half * 0.88, deck + 1.42, z1 - 0.1)], 0.034, RED, PLAIN, 0.4)
			for z in [z0 + 0.6, 0.0]:      # reflectors
				_box(t, Vector3(0.012, 0.05, 0.09), Vector3(k * (x + 0.042), deck - 0.1, z), AMBER, PLAIN, 0.2)
	var m := 2 if low else 5
	for i in m:
		var z := lerpf(z0 + 0.5, z1 - 0.35, float(i) / (m - 1))
		_box(t, Vector3(x * 2.0, 0.08, 0.06), Vector3(0, deck - 0.12, z), Color.WHITE, PAINT, 0.45)
		if not low:                    # the rollers in the middle
			for k: float in [-1.0, 1.0]:
				_box(t, Vector3(0.012, high - deck + 0.13, 0.09), Vector3(k * 0.075, (high + deck) * 0.5 - 0.06, z), steel, METAL, 0.45)
			_bar(t, [Vector3(-0.065, high - 0.045, z), Vector3(0.065, high - 0.045, z)], 0.045, Color(0.05, 0.05, 0.055), PLAIN, 0.8)
	var p := float(c.post)
	var foot := float(tr.coupler[1])
	var top := high + 0.46
	_box(t, Vector3(0.09, top - foot, 0.09), Vector3(0, (top + foot) * 0.5, p), Color.WHITE, PAINT, 0.4)
	_box(t, Vector3(0.05, 0.05, 0.62), Vector3(0, (top + foot) * 0.5 - 0.02, p - 0.22), steel, METAL, 0.45, Basis(Vector3.RIGHT, -0.85))
	_box(t, Vector3(0.05, 0.13, 0.2), Vector3(0, top - 0.02, p + 0.12), steel, METAL, 0.45)
	_bar(t, [Vector3(-0.055, top - 0.16, p + 0.2), Vector3(0.055, top - 0.16, p + 0.2)], 0.05, Color(0.05, 0.05, 0.055), PLAIN, 0.8)      # what the bow leans on
	if low:
		return
	for k: float in [-1.0, 1.0]:       # the winch: two cheeks, a drum with yellow strap, a crank
		_box(t, Vector3(0.012, 0.15, 0.16), Vector3(k * 0.06, top + 0.05, p), steel, METAL, 0.4)
	_bar(t, [Vector3(-0.052, top + 0.06, p), Vector3(0.052, top + 0.06, p)], 0.05, Color(0.75, 0.42, 0.05), PLAIN, 0.8)
	_bar(t, [Vector3(0.066, top + 0.06, p), Vector3(0.11, top + 0.06, p), Vector3(0.12, top + 0.2, p - 0.1), Vector3(0.2, top + 0.2, p - 0.1)], 0.009, CHROME * 0.7, METAL, 0.35)


## A closed box: skins, corner trim, two doors with their rods, a side door, a vent.
func _box_body(t: SurfaceTool) -> void:
	var w := half * 0.86
	var top := deck + tall
	var mid := (z0 + z1) * 0.5
	_box(t, Vector3(w * 2.0, tall, z1 - z0), Vector3(0, deck + tall * 0.5, mid), Color.WHITE, PAINT, 0.35, Basis(), 0.03)
	# The nose comes to a blunt wedge.
	_box(t, Vector3(w * 1.6, tall * 0.94, 0.2), Vector3(0, deck + tall * 0.49, z0 - 0.06), Color.WHITE, PAINT, 0.35, Basis(), 0.45)
	_box(t, Vector3(w * 1.62, 0.55, 0.02), Vector3(0, deck + 0.3, z0 - 0.165), CHROME * 0.5, METAL, 0.5)
	if low:
		return
	for k: float in [-1.0, 1.0]:
		for e: Array in [[z0 + 0.02, 0.07], [z1 - 0.02, 0.07]]:
			_box(t, Vector3(0.03, tall, float(e[1])), Vector3(k * w, deck + tall * 0.5, e[0]), CHROME * 0.55, METAL, 0.4)
		_box(t, Vector3(0.035, 0.07, z1 - z0), Vector3(k * w, top - 0.02, mid), CHROME * 0.55, METAL, 0.4)
		_box(t, Vector3(0.035, 0.1, z1 - z0), Vector3(k * w, deck + 0.03, mid), BLACK, PLAIN, 0.6)
		var n := ceili((z1 - z0) / 0.4)
		for i in range(1, n):          # the seams of the skin
			_box(t, Vector3(0.006, tall - 0.12, 0.012), Vector3(k * (w + 0.001), deck + tall * 0.5, lerpf(z0, z1, float(i) / n)), Color.WHITE, PAINT, 0.5)
	# The side door, on the curb's side.
	var dz := z0 + 0.62
	var dh := minf(tall - 0.16, 1.72)
	for e: Array in [[Vector3(0.012, dh, 0.03), Vector3(0, dh * 0.5, -0.36)], [Vector3(0.012, dh, 0.03), Vector3(0, dh * 0.5, 0.36)], [Vector3(0.012, 0.03, 0.75), Vector3(0, dh, 0)]]:
		_box(t, e[0], Vector3(w + 0.008, deck + 0.08, dz) + (e[1] as Vector3), BLACK, PLAIN, 0.6)
	_box(t, Vector3(0.04, 0.05, 0.13), Vector3(w + 0.025, deck + dh * 0.5, dz + 0.28), CHROME * 0.7, METAL, 0.35)
	# The two at the back.
	_box(t, Vector3(0.018, tall - 0.12, 0.014), Vector3(0, deck + tall * 0.5, z1 + 0.004), BLACK, PLAIN, 0.7)
	for k: float in [-1.0, 1.0]:
		_bar(t, [Vector3(k * 0.13, deck + 0.05, z1 + 0.03), Vector3(k * 0.13, top - 0.05, z1 + 0.03)], 0.013, CHROME * 0.65, METAL, 0.35)
		_box(t, Vector3(0.24, 0.03, 0.02), Vector3(k * 0.25, deck + tall * 0.42, z1 + 0.045), CHROME * 0.6, METAL, 0.35)
		for i in 3:
			_box(t, Vector3(0.09, 0.07, 0.03), Vector3(k * (w - 0.05), deck + tall * (0.15 + 0.35 * i), z1 + 0.012), CHROME * 0.5, METAL, 0.45)
	_box(t, Vector3(0.4, 0.09, 0.4), Vector3(0, top + 0.03, mid), Color(0.5, 0.5, 0.48), PLAIN, 0.6)
	_box(t, Vector3(w * 1.9, 0.07, 0.1), Vector3(0, deck - 0.07, z1 + 0.03), BLACK, PLAIN, 0.6)


# -------------------------------------------------------------------------------------------------- fenders and lamps
func _fenders(t: SurfaceTool) -> void:
	var r := float(tr.wheel[0])
	var two := int(tr.axles) > 1
	var reach := r + 0.1 + (float(tr.gap) * 0.5 if two else 0.0)
	var top := r * 2.0 + 0.09
	var w := float(tr.wheel[1]) + 0.05
	for k: float in [-1.0, 1.0]:
		var x := k * float(tr.track) * 0.5
		var pts := [Vector2(-reach, r * 1.05), Vector2(-reach + 0.12, top - 0.03), Vector2(-reach + 0.24, top), Vector2(reach - 0.24, top), Vector2(reach - 0.12, top - 0.03), Vector2(reach, r * 1.05)]
		_soft()
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var out := Vector3(0, b.x - a.x, a.y - b.y).normalized()
			var p := [Vector3(x - w * 0.5, a.y, a.x), Vector3(x + w * 0.5, a.y, a.x), Vector3(x + w * 0.5, b.y, b.x), Vector3(x - w * 0.5, b.y, b.x)]
			_quad(t, p[0], p[1], p[2], p[3], out, CHROME * 0.32 if kind in ["hauler", "cradle"] else BLACK, METAL if kind in ["hauler", "cradle"] else PLAIN, 0.5)
			_quad(t, p[0], p[1], p[2], p[3], -out, BLACK, PLAIN, 0.9)
		if not low:
			_box(t, Vector3(0.05, 0.03, 0.14), Vector3(x + k * w * 0.5, top - 0.05, 0), AMBER, HEAD, 0.2)


func _lights(t: SurfaceTool) -> void:
	var y := deck - 0.06
	var z := z1 + (0.09 if kind == "box" else 0.03)
	for k: float in [-1.0, 1.0]:
		var x := k * half * 0.74
		_box(t, Vector3(0.24, 0.11, 0.05), Vector3(x, y, z - 0.02), BLACK, PLAIN, 0.6)
		_flat_lamp(t, Vector3(x + k * 0.055, y, z + 0.008), Vector2(0.10, 0.085), RED, TAIL)
		_flat_lamp(t, Vector3(x - k * 0.055, y, z + 0.008), Vector2(0.09, 0.085), AMBER, LEFT if k < 0.0 else RIGHT)
	if kind == "box":
		for i in 3:
			_flat_lamp(t, Vector3((i - 1) * 0.16, deck + tall - 0.03, z1 + 0.012), Vector2(0.07, 0.025), RED, TAIL)


func _flat_lamp(t: SurfaceTool, at: Vector3, size: Vector2, color: Color, what: float) -> void:
	_soft()
	var u := Vector3(size.x * 0.5, 0, 0)
	var v := Vector3(0, size.y * 0.5, 0)
	_quad(t, at - u - v, at + u - v, at + u + v, at - u + v, Vector3.BACK, color, what, 0.15)
